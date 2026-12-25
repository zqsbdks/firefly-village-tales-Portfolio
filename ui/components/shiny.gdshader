shader_type canvas_item;
// 异色虫（用户 2026-11-01，测试用；正式美术可以另出异色配色）：把原图的色相整体转一个角度，明暗不变。
uniform float hue_turn = 0.4; // 转多少圈（0～1）

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float y = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float i = dot(c.rgb, vec3(0.596, -0.274, -0.322));
	float q = dot(c.rgb, vec3(0.211, -0.523, 0.312));
	float a = hue_turn * 6.2831853;
	float i2 = i * cos(a) - q * sin(a);
	float q2 = i * sin(a) + q * cos(a);
	COLOR = vec4(y + 0.956 * i2 + 0.621 * q2, y - 0.272 * i2 - 0.647 * q2, y - 1.106 * i2 + 1.703 * q2, c.a);
}
