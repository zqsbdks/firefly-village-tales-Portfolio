shader_type canvas_item;
// 鱼在水里（2026-11-14 钓鱼手感第三轮，docs/gameplay/钓鱼手感方案.md 3.3「鱼在水里」）：全屏钓鱼画面的鱼画在子节点 Fish 上
// （ui/clear_farm/fishing_screen.gd，压在背景水上、水面上的水圈和鱼线下面），这里读身后刚画好的水面（前面的 BackBufferCopy 拷的屏幕）：
// 按远近给鱼叠一层这处水的颜色、再往身后的水色里淡一点（越远越淡越蓝），最后把水面的白水纹提亮到鱼身上——鱼看着是在水下，不是贴在水面上。

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float depth = 0.5;                                // 0 最近、1 最远
uniform vec3 water_tint = vec3(0.14, 0.95, 1.0);          // 这处水的颜色（最亮的分量是 1），乘到鱼身上
uniform float tint_near = 0.2;                            // 最近处叠几成水色
uniform float tint_far = 0.48;                            // 最远处叠几成
uniform float haze = 0.4;                                 // 再往身后的水色里淡（乘上面那个比例）
uniform float sheen = 0.5;                                // 水面白水纹叠到鱼身上多浓
uniform float wet = 1.0;                                  // 还在水里几成（2026-11-15 钓起跃出水面后是 0：不叠水色、不提亮水纹）
// 鱼身弯（2026-11-15 钓鱼玩法深化第一版，不出新图）：画的框比鱼图高 pad 倍（上下留出弯的地方），每一列按它在身长上的位置 u（0 头、1 尾，
// 图鉴图鱼头朝左）往上下挪着取图：摆尾 wave_amp·sin(wave_phase − u·wave_len)·u²，整条卷起 curl（两头往同一边弯，打转时大），
// 尾巴偏一边 bias·u²（被拽时身子弯），都按鱼图高的比例。bend_on 关着（鱼影那套三帧图）照原样取。
uniform bool bend_on = false;
uniform float pad = 1.0;
uniform float wave_amp = 0.0;
uniform float wave_phase = 0.0;
uniform float wave_len = 3.0;
uniform float curl = 0.0;
uniform float bias = 0.0;
uniform float belly = 1.0;                                // 1 正着，-1 翻过来肚皮朝上（装死翻白），中间是翻到一半（压扁）
uniform float pale = 0.0;                                 // 翻白变淡几成
uniform float flash = 0.0;                                // 破绽那一下鱼身一闪（提亮几成）
uniform vec3 flash_tint = vec3(1.0, 0.96, 0.78);

void fragment() {
	vec2 uv = UV;
	float inside = 1.0;
	if (bend_on) {
		float u = UV.x;
		float off = wave_amp * sin(wave_phase - u * wave_len) * u * u + curl * (pow(u * 2.0 - 1.0, 2.0) - 0.33) + bias * u * u;
		float y = ((UV.y - 0.5) * pad - off) / max(abs(belly), 0.06) * sign(belly + 0.0001) + 0.5;
		inside = step(0.0, y) * step(y, 1.0);
		uv = vec2(UV.x, clamp(y, 0.0, 1.0));
	}
	vec4 fish = texture(TEXTURE, uv) * COLOR;
	fish.a *= inside;
	fish.rgb = mix(fish.rgb, vec3(0.93, 0.95, 0.94), pale * 0.5);
	fish.a *= 1.0 - pale * 0.15;
	fish.rgb = mix(fish.rgb, flash_tint, flash);
	vec3 bg = texture(screen_tex, SCREEN_UV).rgb;
	float k = mix(tint_near, tint_far, clamp(depth, 0.0, 1.0)) * wet;
	vec3 col = fish.rgb * mix(vec3(1.0), water_tint, k);
	col = mix(col, bg, k * haze);
	// 白水纹：又亮又不怎么带颜色的地方（水本身是饱和的青蓝，水纹是浅青白）
	float lum = dot(bg, vec3(0.299, 0.587, 0.114));
	float sat = max(bg.r, max(bg.g, bg.b)) - min(bg.r, min(bg.g, bg.b));
	float streak = smoothstep(0.62, 0.84, lum) * (1.0 - smoothstep(0.30, 0.55, sat));
	col = mix(col, max(col, bg), streak * sheen * wet);
	COLOR = vec4(col, fish.a);
}
