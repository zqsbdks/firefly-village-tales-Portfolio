// 图块版地图的树冠随风摆（抄自原插画版候选，那份后来放在 tools/art/village_c_tilemap/source/ 给转换用，2026-11-15 已删）：按高度横向挪贴图，anchor_line 以下（树干）不动，越往上挪得越多。
// 整棵树按同一个节奏弯（不再按行另加波纹）；挪动不足一个像素时，在左右两个像素之间按比例混合（只在水平方向、预乘透明），
// 不会一行一行跳格子出条纹（用户 2026-11-04：树摇晃时有条纹一样的波动，看得眼花）。
// 相位按树的位置错开，每棵节奏不同；颜色乘顶点颜色（林子深处的压暗、遮挡渐隐靠 modulate）。
// 注意：TEXTURE、TEXTURE_PIXEL_SIZE 这类内置变量只能写在 fragment() 里，写进自定义函数会编译失败（树就不动了）。
shader_type canvas_item;

uniform float amplitude_px = 3.0;  // 树顶最大挪动（源像素）
uniform float anchor_line = 0.72;  // 贴图高度上，这条线以下不动
uniform float speed = 1.0;
// 合批画（2026-11-22，decor_batch.gd）：一个 MultiMesh 画一排树，MODEL_MATRIX 含实例变换，到原来那棵位置的差在实例自带数据里
uniform bool batched = false;
// 风力（项目设置里的全局参数，平时 1，大风天 3：摆得更大更快；用户 2026-11-08）。
global uniform float wind_strength;
varying float phase;
varying vec4 tint;

void vertex() {
	phase = dot(MODEL_MATRIX[3].xy + (batched ? INSTANCE_CUSTOM.xy : vec2(0.0)), vec2(0.047, 0.073));
	tint = COLOR;
}

void fragment() {
	float weight = 1.0 - smoothstep(0.08, anchor_line, UV.y);
	float t = TIME * speed * (0.7 + 0.3 * wind_strength);
	float wave = (sin(t * (1.35 + 0.2 * sin(phase)) + phase) + 0.25 * sin(t * 3.1 + phase * 1.7)) / 1.25;
	float shift = amplitude_px * wind_strength * weight * wave;
	// 本来取的那个像素（和普通取色一样按最近像素），再往左挪 shift 个像素；小数部分在相邻两列之间混合。
	float pw = TEXTURE_PIXEL_SIZE.x;
	float px = floor(UV.x / pw) - shift;
	float x0 = floor(px);
	float u0 = (x0 + 0.5) * pw;
	float u1 = (x0 + 1.5) * pw;
	vec4 a = texture(TEXTURE, vec2(u0, UV.y));
	vec4 b = texture(TEXTURE, vec2(u1, UV.y));
	a = (u0 < 0.0 || u0 > 1.0) ? vec4(0.0) : vec4(a.rgb * a.a, a.a);
	b = (u1 < 0.0 || u1 > 1.0) ? vec4(0.0) : vec4(b.rgb * b.a, b.a);
	vec4 m = mix(a, b, px - x0);
	COLOR = (m.a > 0.0 ? vec4(m.rgb / m.a, m.a) : vec4(0.0)) * tint;
}
