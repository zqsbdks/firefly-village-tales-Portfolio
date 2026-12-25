// 混合地形地面着色器（1:1 原生材质 + 平滑权重图 Splatmap + 清晰边缘 + 低频全局光影）。
// 玩法判定、格子数据、存档指纹完全不动；视觉按世界坐标 1:1（每格 16 世界单位 = 64 源像素）连续取样，无网格锯齿与镜像蝴蝶纹。
shader_type canvas_item;

uniform sampler2D splat_tex : filter_linear, repeat_disable;
uniform sampler2D lightmap_tex : filter_linear, repeat_disable;
uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D stone_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;

uniform vec2 map_world_size = vec2(1536.0, 1216.0);
uniform vec2 grass_px = vec2(1536.0, 1024.0);
uniform vec2 dirt_px = vec2(1536.0, 1024.0);
uniform vec2 stone_px = vec2(1536.0, 1024.0);
uniform vec2 water_px = vec2(512.0, 512.0);

uniform float lush_amount = 1.0;
uniform float winter_amount = 0.0;
uniform vec3 lush_tint = vec3(0.80, 0.90, 0.80);
uniform vec3 dirt_tint = vec3(1.0, 1.0, 1.0);
uniform vec3 kerb_color = vec3(0.85, 0.80, 0.71);
uniform vec3 kerb_winter = vec3(0.84, 0.87, 0.91);
uniform vec3 water_shallow = vec3(0.37, 0.72, 0.76);
uniform vec3 water_deep = vec3(0.14, 0.42, 0.56);
uniform vec3 water_shallow_winter = vec3(0.50, 0.72, 0.82);
uniform vec3 water_deep_winter = vec3(0.19, 0.39, 0.56);
uniform vec2 water_flow = vec2(-1.0, 0.0);
uniform float water_speed = 6.0;
uniform float lightmap_strength = 1.0;

varying vec2 world_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm2(vec2 p) {
	return noise2(p) * 0.65 + noise2(p * 2.13 + vec2(13.7, 7.3)) * 0.35;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 map_uv = clamp(world_pos / max(map_world_size, vec2(1.0)), vec2(0.0), vec2(1.0));
	// Splatmap: R = 泥路/沙滩, G = 石板广场/街道, B = 河/池塘水面(海归 map_sea.gd), A = 深草
	vec4 sp = texture(splat_tex, map_uv);
	// 左上偏移取样，用来画草沿压在泥路、石板上的自然方向影（光源来自左上）
	vec2 ul_uv = clamp((world_pos + vec2(-1.6, -2.0)) / max(map_world_size, vec2(1.0)), vec2(0.0), vec2(1.0));
	vec4 sp_ul = texture(splat_tex, ul_uv);

	// 1:1 源像素坐标（1 格 = 16 世界单位 = 64 源像素）
	vec2 px = world_pos * 4.0;
	vec3 grass_col = texture(grass_tex, px / max(grass_px, vec2(1.0))).rgb;
	vec3 dirt_col = texture(dirt_tex, px / max(dirt_px, vec2(1.0))).rgb * dirt_tint;
	vec3 stone_col = texture(stone_tex, px / max(stone_px, vec2(1.0))).rgb;

	// ---------- 1. 深草自然过渡（冬天雪地自动关闭） ----------
	float lush_noise = (fbm2(world_pos * 0.055) - 0.5) * 0.45;
	float lush_m = smoothstep(0.26, 0.76, sp.a + lush_noise) * lush_amount;
	vec3 base_grass = mix(grass_col, grass_col * lush_tint, lush_m);

	// ---------- 2. 高度调制草叶压泥路边缘（清晰草刃，无模糊羽化） ----------
	// 用草图局部亮叶特征当微高度，亮草叶多探出泥路 2~4 像素
	float grass_h = clamp((grass_col.g - grass_col.r * 0.32) * 1.65 + 0.25, 0.0, 1.0);
	float blade_wave = (noise2(world_pos * 0.55) - 0.5) * 0.11 + (noise2(world_pos * 1.9) - 0.5) * 0.055;
	float d_field = sp.r + blade_wave + (0.5 - grass_h) * 0.13;
	float dirt_mask = smoothstep(0.45, 0.55, d_field);

	// 草沿投在泥路上的左上方向短影
	float overhang_shadow = smoothstep(0.32, 0.62, sp.r) * (1.0 - smoothstep(0.34, 0.52, sp_ul.r));
	vec3 dirt_shaded = dirt_col * (1.0 - 0.17 * overhang_shadow * (1.0 - smoothstep(0.55, 0.85, sp.g)));

	// 草刃外沿微暗轮廓 + 内沿微亮受光（冬天转为淡蓝雪檐影）
	float edge_dark = smoothstep(0.39, 0.48, d_field) * (1.0 - smoothstep(0.47, 0.55, d_field));
	float edge_lit = smoothstep(0.30, 0.40, d_field) * (1.0 - smoothstep(0.40, 0.47, d_field));
	vec3 grass_rim_dark = mix(vec3(0.74, 0.80, 0.68), vec3(0.84, 0.89, 0.96), winter_amount);
	vec3 grass_rim_lit = mix(vec3(1.06, 1.07, 0.99), vec3(1.04, 1.05, 1.06), winter_amount);
	vec3 grass_edged = base_grass * mix(vec3(1.0), grass_rim_dark, edge_dark * 0.65) * mix(vec3(1.0), grass_rim_lit, edge_lit * 0.55);

	vec3 col = mix(grass_edged, dirt_shaded, dirt_mask);

	// ---------- 3. 1:1 石板广场/街道 + 清晰路缘石 + 外侧投影 + 草叶轻压 ----------
	float s_wobble = (noise2(world_pos * 0.85) - 0.5) * 0.028;
	float s_field = sp.g + s_wobble;
	float stone_mask = smoothstep(0.47, 0.53, s_field);

	// 路缘石带：紧贴石板外沿一圈浅色切角石条（宽度约 0.25~0.35 格）
	float curb_band = smoothstep(0.47, 0.51, s_field) * (1.0 - smoothstep(0.62, 0.68, s_field));
	float curb_outer_line = smoothstep(0.46, 0.49, s_field) * (1.0 - smoothstep(0.49, 0.525, s_field));
	float curb_inner_line = smoothstep(0.61, 0.64, s_field) * (1.0 - smoothstep(0.64, 0.675, s_field));
	vec3 curb_tint = mix(kerb_color, kerb_winter, winter_amount);
	vec3 stone_body = mix(stone_col, mix(stone_col, curb_tint, 0.52), curb_band);
	// 路缘石左上受光微提亮
	float curb_ul_lit = curb_band * (1.0 - smoothstep(0.45, 0.62, sp_ul.g));
	stone_body *= 1.0 + 0.08 * curb_ul_lit;
	stone_body *= 1.0 - 0.22 * curb_outer_line - 0.13 * curb_inner_line;

	// 石板外侧投向草地/泥路的浅接地影
	float stone_out_shadow = smoothstep(0.32, 0.49, s_field) * (1.0 - stone_mask);
	col *= 1.0 - 0.16 * stone_out_shadow;
	col = mix(col, stone_body, stone_mask);

	// 草地紧挨石板外沿时，几簇细草叶轻轻盖过路缘石外边 2~3 像素（泥路接石板时不长草）
	float grass_near_curb = (1.0 - smoothstep(0.18, 0.42, sp.r)) * (1.0 - smoothstep(0.15, 0.45, sp.b));
	float tuft_zone = smoothstep(0.47, 0.50, s_field) * (1.0 - smoothstep(0.51, 0.57, s_field));
	float tuft_spike = smoothstep(0.58, 0.74, grass_h * 0.65 + noise2(world_pos * 1.75) * 0.48);
	float tuft_m = grass_near_curb * tuft_zone * tuft_spike * (1.0 - winter_amount * 0.55);
	col = mix(col, base_grass * 0.96, tuft_m * 0.85);

	// ---------- 4. 1:1 流动河水/池塘 + 湿润岸沿 + 浅深水渐变 + 岸边微涟漪 ----------
	float w_wobble = (noise2(world_pos * 0.45) - 0.5) * 0.07 + (noise2(world_pos * 1.4) - 0.5) * 0.03;
	float w_field = sp.b + w_wobble;
	float water_mask = smoothstep(0.47, 0.54, w_field);

	// 水边湿润泥岸暗圈（让岸线自然压实）
	float damp_rim = smoothstep(0.26, 0.50, w_field) * (1.0 - water_mask);
	vec3 damp_tint = mix(vec3(0.76, 0.72, 0.65), vec3(0.80, 0.85, 0.92), winter_amount);
	col = mix(col, col * damp_tint, damp_rim * 0.72);

	if (water_mask > 0.001) {
		vec2 w_px = px;
		vec2 drift_a = (w_px - water_flow * water_speed * 4.0 * TIME) / max(water_px, vec2(1.0));
		vec2 drift_b = (w_px * 0.84 + vec2(148.0, 44.0) - water_flow * water_speed * 2.2 * TIME) / max(water_px, vec2(1.0));
		vec3 wa = texture(water_tex, drift_a).rgb;
		vec3 wb = texture(water_tex, drift_b).rgb;
		vec3 caustic = mix(wa, wb, 0.38);

		float depth = smoothstep(0.48, 0.95, w_field);
		vec3 w_sh = mix(water_shallow, water_shallow_winter, winter_amount);
		vec3 w_dp = mix(water_deep, water_deep_winter, winter_amount);
		vec3 water_base = mix(w_sh, w_dp, depth);
		// 把原水纹贴图的亮斑/纹理与浅深渐变自然叠合，保持 1:1 手绘质感
		vec3 water_col = mix(caustic, water_base * (0.78 + 0.45 * caustic), 0.62);

		// 贴岸微暗水影（岸坡投进水里）
		float shore_ao = 1.0 - smoothstep(0.48, 0.66, w_field);
		water_col *= 1.0 - 0.22 * shore_ao;

		// 岸边柔和流动白涟漪
		float ripple_phase = sin(w_field * 38.0 - TIME * 2.2 + noise2(world_pos * 0.32) * 5.0);
		float ripple_band = smoothstep(0.51, 0.55, w_field) * (1.0 - smoothstep(0.58, 0.69, w_field));
		float ripple = smoothstep(0.68, 0.92, ripple_phase) * ripple_band * (1.0 - winter_amount * 0.4);
		water_col = mix(water_col, vec3(0.92, 0.98, 1.0), ripple * 0.42);

		col = mix(col, water_col, water_mask);
	}

	// ---------- 5. 低频全局光影与接地氛围（Lightmap） ----------
	vec3 lm = texture(lightmap_tex, map_uv).rgb * 2.0;
	col *= mix(vec3(1.0), lm, lightmap_strength);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
