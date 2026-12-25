// 店门口布帘随风摆（2026-11-13，用户：店门口的布帘随风摆）：布帘画在房子图上，没有单独的图，
// 所以在房子图上框出布帘那一块（最多四块，UV 坐标；图上画的风铃签纸也这样摆），框里按“离挂杆多远”往左右挪像素：挂杆那边不动，越往下摆得越多，
// 左右两边贴着框不动、中间鼓起来，像风从布帘中间吹过，不会在框边露出接缝。风力用全局参数 wind_strength。
shader_type canvas_item;

uniform vec4 rect_a = vec4(0.0);  // x, y, 宽, 高（UV）；宽是 0 就不用
uniform vec4 rect_b = vec4(0.0);
uniform vec4 rect_c = vec4(0.0);
uniform vec4 rect_d = vec4(0.0);
uniform float amplitude_px = 5.0;  // 布帘底边最多挪几个源像素（风力 1 时）
global uniform float wind_strength;
varying float phase;

void vertex() {
	phase = dot(MODEL_MATRIX[3].xy, vec2(0.031, 0.057));
}

float shift_in(vec4 r, vec2 uv) {
	if (r.z <= 0.0 || uv.x < r.x || uv.x > r.x + r.z || uv.y < r.y || uv.y > r.y + r.w) return 0.0;
	float u = (uv.x - r.x) / r.z;
	float v = (uv.y - r.y) / r.w;
	float edge = clamp(min(u, 1.0 - u) * 5.0, 0.0, 1.0);
	float t = TIME * (0.9 + 0.35 * wind_strength);
	float wave = sin(t * 1.7 + u * 7.0 + phase) * 0.7 + sin(t * 3.3 - u * 4.0 + phase * 1.3) * 0.3;
	return amplitude_px * wind_strength * pow(v, 1.4) * edge * wave;
}

void fragment() {
	float s = shift_in(rect_a, UV) + shift_in(rect_b, UV) + shift_in(rect_c, UV) + shift_in(rect_d, UV);
	COLOR = texture(TEXTURE, UV - vec2(s * TEXTURE_PIXEL_SIZE.x, 0.0)) * COLOR;
}
