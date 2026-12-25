// 地面过渡平滑层（2026-11-22 商店街，主管验收：土路、沙岸、广场、河岸的边是直角阶梯、河岸看不出厚度）。
// 盖在地面图块上面：只在“圆滑以后的地面种类”和“底下图块画的种类”不一样的地方重画草、土、石板，别处透明（底下的深草、路边阴影照旧）；
// 河岸：水边往水里一条土坡面，朝南的岸（上面是地、下面是水）坡面宽、看得出岸高，朝北的只留一道暗边；广场石板边一圈路缘石。
// 遮罩见 tools/art/map_grid/shop_street_smooth.py；纹理由 art_ground_smooth.gd 从地面节点取（跟着换季）。
shader_type canvas_item;

uniform sampler2D raw_mask : filter_linear;
uniform sampler2D smooth_mask : filter_linear;
uniform sampler2D grass_tex : filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : filter_nearest, repeat_enable;
uniform sampler2D stone_tex : filter_nearest, repeat_enable;
// 整张不重复的广场石板（2026-11-22 第三轮：原来 8 格一循环看得出重复）；镜像铺开，一张约 16 格宽
uniform sampler2D plaza_tex : filter_linear, repeat_enable;
uniform vec2 plaza_world = vec2(256.0, 170.67);
uniform bool has_plaza = false;
uniform vec2 cells = vec2(100.0, 80.0);
uniform vec3 dirt_tint = vec3(1.0);
uniform vec3 kerb_color = vec3(0.80, 0.75, 0.66);
uniform vec3 bank_top = vec3(0.56, 0.43, 0.29);
uniform vec3 bank_low = vec3(0.30, 0.23, 0.17);
// 试做样例（2026-11-22 方法分析方案 C）关掉这一层画的岸坡，只看地面图块自带的 16 态岸块；正式图照旧画
uniform bool draw_bank = true;
uniform bool paint_over_water = true;   // 关掉：水格上不往上盖地面，岸由水岸图块自己画（2026-11-22 北阶试做第三关，默认照旧）

varying vec2 world;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// 0 草、1 土、2 石板、3 水
int kind_of(vec3 m, float n, float water_cut) {
	if (m.b + n * 0.5 > water_cut) return 3;
	if (m.g + n * 0.6 > 0.5) return 2;
	if (m.r + n > 0.5) return 1;
	return 0;
}

void fragment() {
	vec2 c = world / 16.0;
	vec2 uv = c / cells;
	vec4 r = texture(raw_mask, uv);
	if (r.a > 0.5 || (!paint_over_water && r.b > 0.5)) { COLOR = vec4(0.0); }
	else {
		vec3 s = texture(smooth_mask, uv).rgb;
		float n = (noise2(world * 0.07) - 0.5) * 0.22 + (noise2(world * 0.3) - 0.5) * 0.08;
		int under = r.b > 0.5 ? 3 : (r.g > 0.5 ? 2 : (r.r > 0.5 ? 1 : 0));
		int want = kind_of(s, n, 0.5);
		// 河岸：水的等高线往水里一条坡面；看上下哪边是水，朝南的岸宽
		float wb = s.b + n * 0.5;
		float down = texture(smooth_mask, (c + vec2(0.0, 0.35)) / cells).b - texture(smooth_mask, (c - vec2(0.0, 0.35)) / cells).b;
		float face = mix(0.13, 0.32, smoothstep(0.0, 0.25, down));   // 岸坡：每条岸都有一截坡面，朝南的（上面是地）更宽
		vec4 col = vec4(0.0);
		if (draw_bank && wb > 0.5 && wb < 0.5 + face && under >= 0) {
			float t = (wb - 0.5) / face;
			vec3 bank = mix(bank_top, bank_low, t);
			bank *= 0.92 + 0.16 * noise2(world * 0.5);
			if (t > 0.85) bank = mix(bank, vec3(0.22, 0.30, 0.30), (t - 0.85) / 0.15 * 0.6);   // 贴水一道湿边
			col = vec4(bank, 1.0);
		} else if (want != under && want != 3) {
			vec3 g;
			if (want == 0) g = texture(grass_tex, world / 128.0).rgb;
			else if (want == 1) g = texture(dirt_tex, world / 128.0).rgb * dirt_tint;
			else g = texture(stone_tex, world / 128.0).rgb;
			col = vec4(g, 1.0);
		}
		// 石板地一律换成整张广场石板（镜像铺，接缝处对称、不出断缝）
		if (want == 2 && has_plaza) {
			vec2 q = world / plaza_world;
			vec2 f = abs(mod(q, 2.0) - 1.0);
			f = vec2(1.0) - f;
			col = vec4(texture(plaza_tex, f).rgb, 1.0);
		}
		// 广场石板边一圈路缘石（石板一侧 0.5～0.62 等高线之间），和底下图块的路缘石接上
		float sg = s.g + n * 0.6;
		if (want == 2 && sg < 0.6) col = vec4(kerb_color * (0.9 + 0.1 * noise2(world * 0.25)), 1.0);
		COLOR = col;
	}
}
