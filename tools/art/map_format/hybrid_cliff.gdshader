// 混合地形 1:1 土石崖壁着色器（map_hybrid_cliff.gd 用）。
// UV.x = 世界横向像素位置 / cliff_px.x（按世界坐标 1:1 铺，横向无缝循环）；
// UV.y = 崖带归一化纵向坐标 [0..1]：
//   0.00..0.24 崖顶原生 1:1 草/雪垂沿（直接采样当季 grass_tex，与上方草地 100% 零色差！）
//   0.18..0.88 1:1 土石崖壁（直接采样当季 cliff_face.png，零拉伸模糊）
//   0.85..1.00 崖脚柔和接地阴影（落向下方地面）
// COLOR.r = 左端河岸收头软淡出因子 [0..1]（1 = 正常崖体，0 = 端头平滑圆收）
// COLOR.g = 右端河岸收头软淡出因子 [0..1]
shader_type canvas_item;

uniform sampler2D cliff_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;

uniform vec2 cliff_px = vec2(1024.0, 576.0);
uniform vec2 grass_px = vec2(1536.0, 1024.0);
uniform float cliff_wall_px = 128.0; // 崖面实际高度对应的源像素（2 格 = 128 px）
uniform float winter_amount = 0.0;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 px = world_pos * 4.0;
	float v = UV.y;
	float end_mask = min(COLOR.r, COLOR.g);

	// 1. 崖顶自然起伏草/雪沿（世界坐标 1:1 取样当季 grass_tex）
	float lip_wave = (noise2(vec2(world_pos.x * 0.22, 1.7)) - 0.5) * 0.095
		+ (noise2(vec2(world_pos.x * 0.78, 5.3)) - 0.5) * 0.045;
	float lip_end = 0.24 + lip_wave;
	float top_fade = smoothstep(0.0, 0.09, v);
	float lip_mask = top_fade * (1.0 - smoothstep(lip_end - 0.025, lip_end + 0.025, v));

	vec3 grass_col = texture(grass_tex, px / max(grass_px, vec2(1.0))).rgb;
	// 草沿下边缘微亮受光 + 紧贴崖壁的一条深轮廓线（冬天换冷灰蓝雪沿线）
	float lip_rim = smoothstep(lip_end - 0.055, lip_end - 0.015, v) * lip_mask;
	vec3 lip_outline = mix(vec3(0.46, 0.56, 0.34), vec3(0.68, 0.75, 0.85), winter_amount);
	vec3 lip_col = mix(grass_col * 1.03, grass_col * lip_outline, lip_rim * 0.65);

	// 2. 1:1 原生土石崖壁（水平按世界坐标无缝循环，纵向取最自然的一段土石带）
	float wall_v = clamp((v - 0.16) / 0.72, 0.0, 1.0);
	// 在 576px 高的 cliff_face 里按 1:1 比例取 128px 高度（从 y=22px 避开顶边缘，带轻微横向错位防长崖重复）
	float band_y = (22.0 + wall_v * cliff_wall_px) / max(cliff_px.y, 1.0);
	float band_x = px.x / max(cliff_px.x, 1.0);
	vec3 rock_col = texture(cliff_tex, vec2(band_x, band_y)).rgb;

	// 草沿投在石壁上部的暗影（立体突出草沿！）
	float under_lip_shadow = smoothstep(lip_end - 0.01, lip_end + 0.03, v)
		* (1.0 - smoothstep(lip_end + 0.06, lip_end + 0.19, v));
	rock_col *= 1.0 - 0.34 * under_lip_shadow;

	// 崖壁底部微压暗 AO，让崖脚牢牢扎进地面
	float foot_ao = smoothstep(0.64, 0.88, v);
	rock_col *= 1.0 - 0.22 * foot_ao;

	// 崖脚外轮廓微微起伏（顺着石头底部，不是一把直尺切出来的直线）
	float base_wave = (noise2(vec2(world_pos.x * 0.38, 9.1)) - 0.5) * 0.045;
	float base_edge = 0.86 + base_wave;
	float wall_body = smoothstep(0.14, 0.19, v) * (1.0 - smoothstep(base_edge - 0.02, base_edge + 0.025, v));

	// 3. 崖脚投向下方草地/土路的柔和接地影
	float cast_shadow = smoothstep(base_edge - 0.02, base_edge + 0.02, v) * (1.0 - smoothstep(base_edge + 0.02, 0.99, v));
	vec3 shadow_col = mix(vec3(0.08, 0.12, 0.06), vec3(0.14, 0.19, 0.28), winter_amount);

	// 组合崖壁与草沿
	vec3 surface = mix(rock_col, lip_col, lip_mask);
	float surface_a = max(wall_body, lip_mask);

	// 端头圆收（河边收头处自然向石堆内缩，不露硬直角）
	float end_wobble = end_mask + (noise2(vec2(world_pos.y * 0.45, world_pos.x * 0.15)) - 0.5) * 0.12;
	float end_alpha = smoothstep(0.15, 0.42, end_wobble);

	if (surface_a > 0.01) {
		COLOR = vec4(surface, surface_a * end_alpha);
	} else if (cast_shadow > 0.005) {
		COLOR = vec4(shadow_col, cast_shadow * 0.32 * end_alpha);
	} else {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	}
}
