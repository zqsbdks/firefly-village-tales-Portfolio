// 混合地形 1:1 嵌入式石阶 / 木桩台阶着色器（map_hybrid_cliff.gd 用）。
// UV.x ∈ [0..1] 沿台阶横向（含左右两帮护石/护木），UV.y ∈ [0..1] 沿台阶从上到下（约 2 格 = 32 世界单位）。
shader_type canvas_item;

uniform sampler2D stone_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_nearest, repeat_enable;
uniform vec2 stone_px = vec2(1536.0, 1024.0);
uniform vec2 dirt_px = vec2(1536.0, 1024.0);
uniform float is_log = 0.0;        // 0 = 石板阶梯, 1 = 乡间木桩/原木土阶
uniform float steps = 5.0;         // 阶梯级数（2 格高 5 级，每级 ~25 源像素）
uniform float cheek_frac = 0.14;   // 左右护帮占比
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
	vec3 st_col = texture(stone_tex, px / max(stone_px, vec2(1.0))).rgb;
	vec3 dt_col = texture(dirt_tex, px / max(dirt_px, vec2(1.0))).rgb;

	float u = UV.x;
	float v = UV.y;
	float edge_x = min(u, 1.0 - u);
	float cheek_w = clamp(cheek_frac, 0.05, 0.24);
	float in_cheek = 1.0 - smoothstep(cheek_w - 0.015, cheek_w + 0.015, edge_x);

	// 每一级台阶的局部纵向进度 [0..1]：0..0.68 踏面，0.68..1.0 立面踢板
	float sv = v * steps;
	float step_idx = floor(sv);
	float f = fract(sv);
	float tread_lit = 1.0 - smoothstep(0.0, 0.18, f);
	float riser = smoothstep(0.64, 0.72, f);
	float crease = smoothstep(0.90, 0.99, f);
	// 级与级轻微明暗起伏，避免机械重复
	float step_var = 0.96 + 0.08 * hash21(vec2(step_idx, 3.7));

	vec3 col;
	if (is_log < 0.5) {
		// 石板台阶：1:1 原石板纹理 + 清晰踏面受光 + 立体踢板立面 + 清晰外轮廓护石帮
		vec3 base = mix(st_col, vec3(0.87, 0.82, 0.74), 0.24) * step_var;
		// 踏面前沿微亮折角 + 踢板明显压暗 + 级底深沟阴影
		float nosing = smoothstep(0.56, 0.64, f) * (1.0 - smoothstep(0.65, 0.71, f));
		base *= 1.0 + 0.11 * tread_lit + 0.08 * nosing;
		base *= 1.0 - 0.34 * riser - 0.26 * crease;
		// 左右护石帮（厚实浅石条 + 顶面受光 + 清晰内外轮廓线）
		vec3 cheek = mix(st_col, vec3(0.80, 0.76, 0.69), 0.42);
		cheek *= 1.0 + 0.10 * smoothstep(0.025, 0.065, edge_x) * (1.0 - smoothstep(0.08, cheek_w, edge_x));
		float inner_groove = smoothstep(cheek_w - 0.025, cheek_w, edge_x) * (1.0 - smoothstep(cheek_w, cheek_w + 0.025, edge_x));
		float outer_contour = 1.0 - smoothstep(0.015, 0.038, edge_x);
		col = mix(base, cheek, in_cheek);
		col *= 1.0 - 0.34 * inner_groove - 0.30 * outer_contour;
	} else {
		// 木桩/原木土阶：踏面 1:1 泥土 + 前沿厚原木横条（带暖木纹与底影） + 两侧竖木桩护帮
		float wood_grain = noise2(vec2(px.x * 0.08, px.y * 0.35)) * 0.16 - 0.08;
		vec3 log_col = (vec3(0.56, 0.39, 0.24) + wood_grain) * step_var;
		vec3 earth_col = dt_col * (0.94 + 0.06 * step_var);
		float log_bar = smoothstep(0.52, 0.62, f);
		vec3 base = mix(earth_col, log_col, log_bar);
		base *= 1.0 + 0.10 * smoothstep(0.56, 0.64, f) * (1.0 - smoothstep(0.66, 0.76, f));
		base *= 1.0 - 0.34 * smoothstep(0.80, 0.96, f);
		vec3 post_col = (vec3(0.47, 0.32, 0.19) + wood_grain * 0.8);
		float inner_groove = smoothstep(cheek_w - 0.025, cheek_w, edge_x) * (1.0 - smoothstep(cheek_w, cheek_w + 0.025, edge_x));
		float outer_contour = 1.0 - smoothstep(0.015, 0.038, edge_x);
		col = mix(base, post_col, in_cheek);
		col *= 1.0 - 0.30 * inner_groove - 0.28 * outer_contour;
	}

	// 冬天在踏面后沿与护帮顶面落一层薄霜雪
	if (winter_amount > 0.01) {
		float frost = (1.0 - smoothstep(0.05, 0.38, f)) * 0.38 + in_cheek * 0.28;
		frost *= smoothstep(0.30, 0.66, noise2(px * 0.06));
		col = mix(col, vec3(0.90, 0.94, 0.98), frost * winter_amount);
	}

	// 上下端仅留 2px 极短收口，台阶整体实心不发虚
	float v_fade = smoothstep(0.0, 0.03, v) * (1.0 - smoothstep(0.96, 1.0, v));
	float out_alpha = smoothstep(0.0, 0.018, edge_x);
	COLOR = vec4(clamp(col, 0.0, 1.0), v_fade * out_alpha);
}
