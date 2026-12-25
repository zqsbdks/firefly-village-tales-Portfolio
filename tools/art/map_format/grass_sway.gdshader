// 草丛、长草随风轻摆（2026-11-13，用户：草丛和庄稼随风轻摆，人走过时晃一下）：整张图按高度斜一下（底边不动、越往上挪得越多），
// 不在图里挪像素，所以不会切边。风力用全局参数 wind_strength（平时 1、大风天 3、减少动态效果时 0）；
// 人（全局参数 player_pos）站在跟前时往两边让开；踩过时左右晃两下再停（touch_0～3，2026-11-13）。图是 Sprite2D，position 是脚底（同 map_object.gd）。
shader_type canvas_item;

uniform float amplitude_px = 1.2;  // 顶上最多挪几个世界像素（风力 1 时）
uniform float speed = 1.6;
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

void vertex() {
	vec2 foot = MODEL_MATRIX[3].xy;
	float phase = dot(foot, vec2(0.11, 0.07));
	float t = TIME * speed * (0.7 + 0.3 * wind_strength);
	float wave = sin(t + phase) * 0.8 + sin(t * 2.3 + phase * 1.7) * 0.2;
	vec2 d = foot - player_pos;
	float near = (1.0 - smoothstep(4.0, 10.0, abs(d.x))) * (1.0 - smoothstep(3.0, 8.0, abs(d.y)));
	float push = sign(d.x + 0.01) * near * 1.2 + touches(foot);
	float world_shift = (amplitude_px * wind_strength * wave + push) * (1.0 - UV.y);
	VERTEX.x += world_shift / max(length(MODEL_MATRIX[0].xy), 0.0001);
}
