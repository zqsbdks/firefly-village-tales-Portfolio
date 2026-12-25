// 图块版地面的显示层（map_ground.gd 用）。每块图块只记形状：R 是四个角（四个数据格）的双线性值，
// 泥路层的 G 另记“挨着石板的程度”；颜色按世界坐标从纹理里取，所以每种地面 16 块（泥路 81 块）就够，纹理也不会几格一循环。
// 取一半为界、加起伏、路边草影、石板路缘石，算法和原格子版的 tile_ground.gdshader（后来放在 tools/art/village_c_tilemap/source/，2026-11-15 已删）一样，只是拆成了几层图块。
shader_type canvas_item;

// 0 草地底，1 深草，2 泥路（含菜地，石板底下也铺），3 石板，4 耕地（玩家锄的地，画法同正式农场的 soil_hd.gdshader），5 深水，6 手画木板边缘配原版木纹
uniform int mode = 0;
uniform sampler2D soil_dry : source_color, filter_nearest, repeat_enable;
uniform sampler2D soil_wet : source_color, filter_nearest, repeat_enable;
uniform sampler2D grass_tex : filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : filter_nearest, repeat_enable;
uniform sampler2D stone_tex : filter_nearest, repeat_enable;
uniform float grass_world = 128.0;
uniform float dirt_world = 128.0;
uniform float stone_world = 128.0;
// 贴图宽高比（宽÷高）：横向按 世界大小×宽高比 铺，非正方形贴图不被压扁；镜像平铺：每隔一次左右、上下翻过来铺，
// 边缘接不上的大贴图不出直缝（2026-11-23 商店街第二版：1536×1024 的大贴图，试验图就是镜像取样）。默认 1 和不镜像，别的地图不变。
uniform float tex_aspect = 1.0;
uniform float dirt_aspect = 0.0;
uniform bool tex_mirror = false;
uniform vec3 grass_tint = vec3(1.0);
uniform vec3 grass_grade = vec3(1.0);
uniform float grass_pivot = 0.6;
uniform vec3 lush_tint = vec3(0.6, 0.76, 0.74);
uniform float lush_amount = 1.0;
uniform vec3 dirt_tint = vec3(1.0);
uniform vec3 dirt_grade = vec3(1.0);
uniform float dirt_pivot = 0.65;
uniform vec3 stone_tint = vec3(1.0);
uniform vec3 stone_grade = vec3(1.0);
uniform float stone_pivot = 0.6;
// 草地挨着路的一圈压暗多少（路边的草影）。
uniform float rim = 0.14;
// 路缘石：石板沿边一道浅色石条，宽 kerb 世界单位，0 = 不画；开了以后石板边缘不抖。
uniform float kerb = 3.0;
uniform vec3 kerb_color = vec3(0.80, 0.75, 0.66);
// 深水：离岸一格以上的水压暗一层，边缘柔和起伏。
uniform vec3 deep_color = vec3(0.04, 0.18, 0.30);
uniform float deep_amount = 0.4;

varying vec2 world;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

vec3 grade(vec3 c, vec3 tint, vec3 g, float pivot) {
	c *= tint;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, g.y);
	c = (c - pivot) * g.z + pivot;
	return clamp(c * g.x, 0.0, 1.0);
}

vec2 tuv(vec2 p, float w) {
	vec2 uv = p / vec2(w * tex_aspect, w);
	if (tex_mirror) uv = 1.0 - abs(mod(uv, 2.0) - 1.0);
	return uv;
}

vec2 tuv_aspect(vec2 p, float w, float asp) {
	vec2 uv = p / vec2(w * asp, w);
	if (tex_mirror) uv = 1.0 - abs(mod(uv, 2.0) - 1.0);
	return uv;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = world;
	vec4 m = texture(TEXTURE, UV);
	// 路边起伏：大起伏照旧，碎的高频起伏减到一半——斜路按格子是台阶状，碎起伏叠在台阶上看着发抖（2026-11-05 自查）。
	float wobble = (noise2(p * 0.45) - 0.5) * 2.6 + (noise2(p * 1.8) - 0.5) * 0.4;
	if (mode == 0) {
		COLOR = vec4(grade(texture(grass_tex, tuv(p, grass_world)).rgb, grass_tint, grass_grade, grass_pivot), 1.0);
	} else if (mode == 1) {
		// 起伏比格子版大一倍、尺度更大：按格子算的深草斑有直角，靠起伏打散，不显出一块块方的（2026-11-05 自查）。
		float lush = smoothstep(0.32, 0.68, m.r + (noise2(p / 20.0) - 0.5) * 0.8 + (noise2(p / 7.0) - 0.5) * 0.2);
		vec3 g = grade(texture(grass_tex, tuv(p, grass_world)).rgb, grass_tint, grass_grade, grass_pivot);
		COLOR = vec4(g * lush_tint, lush * lush_amount);
	} else if (mode == 2) {
		// 离石板越近，泥路边越不起伏：泥路和石板相接处由路缘石分开，泥路不能从广场外沿露出来。
		float d_dirt = (m.r - 0.5) * 16.0 + wobble * (1.0 - smoothstep(0.05, 0.35, m.g));
		float d_stone = (m.g - 0.5) * 16.0 + wobble * 0.4 * step(kerb, 0.0);
		if (d_dirt > 0.0) {
			float d_asp = dirt_aspect > 0.0 ? dirt_aspect : tex_aspect;
			vec3 col = grade(texture(dirt_tex, tuv_aspect(p, dirt_world, d_asp)).rgb, dirt_tint, dirt_grade, dirt_pivot);
			col *= 1.0 - 0.10 * (1.0 - smoothstep(0.0, 3.0, d_dirt));
			COLOR = vec4(col, 1.0);
		} else {
			COLOR = vec4(0.0, 0.0, 0.0, rim * smoothstep(-4.0, 0.0, max(d_dirt, d_stone)));
		}
	} else if (mode == 6) {
		// 图集只提供窄边、板端钉帽和接地影；板面直接按原铺地比例读原图。
		vec2 uv = fract(p / stone_world);
		ivec2 cell = ivec2(floor(UV * 4.0));
		int neighbors = cell.y * 4 + cell.x;
		vec2 lo = uv * 64.0;
		vec2 hi = 64.0 - lo;
		float west = (neighbors & 8) == 0 ? lo.x : 64.0;
		float east = (neighbors & 2) == 0 ? hi.x : 64.0;
		float north = (neighbors & 1) == 0 ? lo.y : 64.0;
		float south = (neighbors & 4) == 0 ? hi.y : 64.0;
		float edge = min(min(west, east), min(north, south));
		// 外露板头把原钉帽内收约两像素，已接合的边沿照原世界坐标连续取样。
		uv.x += (clamp(9.0 - east, 0.0, 6.0) - clamp(9.0 - west, 0.0, 6.0)) / 192.0;
		COLOR = vec4(mix(m.rgb, texture(stone_tex, uv).rgb, smoothstep(2.5, 4.0, edge)), m.a);
	} else if (mode == 4) {
		// 耕地：图块里预先算好了每个像素的角色（见 map_ground.gd 的 soil_image），这里只上色：
		// 凸起的土埂——上沿亮边、下沿土壁（上亮下暗）、两侧暗边，土埂下一道淡影；湿的换湿土贴图、土壁也压暗。
		vec2 tp = fract((floor(p * 4.0) + 0.5) / 512.0);
		float wet = step(0.75, m.a);
		vec3 earth = mix(texture(soil_dry, tp).rgb, texture(soil_wet, tp).rgb, wet);
		if (m.r > 0.5) {
			if (m.g > 0.6) {
				vec3 wall = mix(vec3(0.36, 0.22, 0.13), vec3(0.55, 0.37, 0.22), m.b) * mix(1.0, 0.78, wet);
				earth = wall * (0.92 + 0.16 * fract(sin(dot(floor(p * 4.0), vec2(12.9, 78.2))) * 43758.5));
			} else if (m.g > 0.4) {
				earth *= 0.78;
			} else if (m.g > 0.15) {
				earth = mix(earth, earth * 1.35 + vec3(0.05, 0.035, 0.01), 0.9);
			}
			COLOR = vec4(earth, 1.0);
		} else {
			COLOR = vec4(0.0, 0.0, 0.0, 0.22 * step(0.9, m.g) * m.b);
		}
	} else if (mode == 5) {
		float deep = smoothstep(0.3, 0.75, m.r + (noise2(p / 12.0) - 0.5) * 0.3);
		COLOR = vec4(deep_color, deep * deep_amount);
	} else {
		float d_stone = (m.r - 0.5) * 16.0 + wobble * 0.4 * step(kerb, 0.0);
		if (d_stone <= 0.0) {
			COLOR = vec4(0.0);
		} else {
			vec3 col = grade(texture(stone_tex, tuv(p, stone_world)).rgb, stone_tint, stone_grade, stone_pivot);
			col *= 1.0 - 0.16 * (1.0 - smoothstep(0.0, 2.5, d_stone));
			if (kerb > 0.0 && d_stone < kerb) {
				// 一节约 8 单位长的石条：按格子分节、每节明暗略有不同，节缝和内沿一道细暗线，外沿一道深线。
				vec2 cell = floor(p / 8.0);
				vec3 kc = kerb_color * (0.93 + 0.1 * fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453));
				float seam = step(fract(p.x / 8.0), 0.09) + step(fract(p.y / 8.0), 0.09);
				kc *= 1.0 - 0.18 * min(seam, 1.0);
				kc *= 1.0 - 0.22 * smoothstep(kerb - 0.9, kerb, d_stone);
				col = kc * (1.0 - 0.4 * (1.0 - smoothstep(0.0, 0.8, d_stone)));
			}
			COLOR = vec4(col, 1.0);
		}
	}
}
