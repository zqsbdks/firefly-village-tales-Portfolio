// 图块版的水面（map_ground.gd 用，抄自原插画版的 water_tiles.gdshader，那份后来放在 tools/art/village_c_tilemap/source/，2026-11-15 已删）：每块水面图块的不透明度是水的范围，
// 范围里按世界坐标铺流动的水面贴图（两层反向漂移），所以水边和岸图块出自同一张画、严丝合缝。
shader_type canvas_item;

uniform sampler2D water_tex : filter_nearest, repeat_enable;
uniform vec2 flow = vec2(-1.0, 0.0);
uniform float speed = 6.0;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float m = texture(TEXTURE, UV).a;
	vec3 a = texture(water_tex, (world - flow * speed * TIME) / 128.0).rgb;
	vec3 b = texture(water_tex, (world * 0.83 + vec2(37.0, 11.0) - flow * speed * 0.55 * TIME) / 128.0).rgb;
	COLOR = vec4(mix(a, b, 0.35), m);
}
