// 云隐温泉另画的地面层（onsen_ground.gd，2026-11-12）：图块的不透明度是范围，范围里按世界坐标铺表面贴图。
// 泉池（ripple > 0）：两层反向漂移、慢慢扭动，再加一道很淡、慢慢移动的亮带，不画闪点；沉积、钙华（ripple = 0）不动。
// wash：往白色里调（钙华用硫磺图调白）。
shader_type canvas_item;

uniform sampler2D surf : source_color, filter_nearest, repeat_enable;
uniform float period = 128.0;
uniform vec2 flow = vec2(0.0);
uniform float ripple = 0.0;
uniform float wash = 0.0;
uniform vec3 tint = vec3(1.0);
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float m = texture(TEXTURE, UV).a;
	vec2 p = world;
	vec3 c;
	if (ripple > 0.0) {
		vec2 w = vec2(sin(p.y * 0.11 + TIME * 0.9), cos(p.x * 0.09 + TIME * 0.7)) * ripple;
		vec3 a = texture(surf, (p + w - flow * TIME) / period).rgb;
		vec3 b = texture(surf, (p * 0.83 + vec2(37.0, 11.0) - w + flow * 0.6 * TIME) / period).rgb;
		c = mix(a, b, 0.35);
		float band = sin(p.x * 0.045 + p.y * 0.07 + TIME * 0.6) * 0.5 + 0.5;
		c += vec3(0.035) * smoothstep(0.8, 1.0, band);
	} else {
		c = texture(surf, p / period).rgb;
	}
	c = mix(c, vec3(0.95, 0.93, 0.87), wash) * tint;
	COLOR = vec4(c, m);
}
