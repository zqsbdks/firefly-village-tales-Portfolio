// 农场作物随风轻摆、人走过时让开（2026-11-13）：作物都画在一张画布上（farm.gd 的作物画布），没法一棵一个材质，
// 所以画的时候把“根在哪一行”藏在颜色的红通道里（行号除以 8 的余数，r = 余数 / 8），这里找回根的高度，按离根多高斜着挪顶点；
// 颜色本身不用来上色（作物从来不带色调），只留透明度。根在格子的 (8, 10) 处（farm.gd 的 _draw_crop）。
shader_type canvas_item;

uniform float amplitude_px = 0.9;
uniform float speed = 1.4;
global uniform float wind_strength;
global uniform vec2 player_pos;
global uniform float amb_now;
global uniform vec4 touch_0;
global uniform vec4 touch_1;
global uniform vec4 touch_2;
global uniform vec4 touch_3;

// 人踩过的地方（farm.gd 记最近四个落脚点：x、y、踩下的时刻、力度——跑步大一点）：根在附近的往外倒、左右晃两下再停（约 0.8 秒）。
float touch_wobble(vec2 root, vec4 t) {
	float dt = amb_now - t.z;
	if (dt < 0.0 || dt > 1.3) return 0.0;
	vec2 d = root - t.xy;
	float near = (1.0 - smoothstep(5.0, 13.0, abs(d.x))) * (1.0 - smoothstep(4.0, 10.0, abs(d.y)));
	return sign(d.x + 0.01) * near * t.w * 2.4 * exp(-dt * 3.0) * sin(dt * 15.0 + 0.6);
}

float touches(vec2 root) {
	return touch_wobble(root, touch_0) + touch_wobble(root, touch_1) + touch_wobble(root, touch_2) + touch_wobble(root, touch_3);
}
varying float alpha;

void vertex() {
	alpha = COLOR.a;
	float m = mod(floor(COLOR.r * 8.0 + 0.5), 8.0);
	// 根比这个顶点低 -24～104 像素之间，满足行号余数的那一行就是它的根
	float k0 = ceil((VERTEX.y - 24.0 - 10.0) / 16.0);
	float k = k0 + mod(m - k0, 8.0);
	float root = 16.0 * k + 10.0;
	float h = root - VERTEX.y;
	float weight = clamp(h / 18.0, 0.0, 1.8);
	vec2 g = (MODEL_MATRIX * vec4(VERTEX.x, root, 0.0, 1.0)).xy;
	float phase = g.x * 0.045 + g.y * 0.08;
	float t = TIME * speed * (0.7 + 0.3 * wind_strength);
	float wave = sin(t + phase) * 0.8 + sin(t * 2.1 + phase * 1.3) * 0.2;
	vec2 d = g - player_pos;
	float near = (1.0 - smoothstep(4.0, 11.0, abs(d.x))) * (1.0 - smoothstep(2.0, 8.0, abs(d.y)));
	float push = sign(d.x + 0.01) * near * 1.0 + touches(g);
	VERTEX.x += (amplitude_px * wind_strength * wave + push) * weight;
}

void fragment() {
	COLOR = texture(TEXTURE, UV) * vec4(1.0, 1.0, 1.0, alpha);
}
