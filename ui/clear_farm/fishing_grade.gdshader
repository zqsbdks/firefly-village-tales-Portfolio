shader_type canvas_item;
// 全屏钓鱼画面的天色（2026-11-15 钓鱼玩法深化第一版，ui/clear_farm/fishing_scenery.gd 的 grade()）：盖在水、鱼、水草、线、竿、水花、雨上面，
// 张力条、宝箱、提示在它上面不受影响。读身后的画面（前面的 BackBufferCopy 拷的），先往亮度去一点饱和再染成这一刻的光色（tone，amount 几成），
// 最后整体乘 mul：傍晚青绿的水才染得出金色，夜里偏蓝暗，雨天灰一点。乘色、加色都压不出暖色（青绿里没有红），所以用调色。

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 tone = vec3(1.0);
uniform float amount = 0.0;
uniform vec3 mul = vec3(1.0);

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, l * tone * 1.25, amount);
	COLOR = vec4(c * mul, 1.0);
}
