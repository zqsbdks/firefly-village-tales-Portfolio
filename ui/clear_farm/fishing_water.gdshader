shader_type canvas_item;
// 钓鱼全屏背景水（2026-11-14，docs/gameplay/钓鱼手感方案.md 4.1：背景水动起来）。
// 照地图水面的思路（美术标准 §9：一张纹理两层反向漂移）：几层低频波纹让画面轻轻晃（1280×720 下晃 1.5～3 像素，周期 3～6 秒），
// 画好的白色水纹亮度慢慢流动；河、溪沿水流方向流，池塘、湖慢慢漂，海一阵阵涌，地下河更慢。
// 遮罩（mask_tex，白是水、黑是石头水草）里不动的地方照原图；晃过去的采样点落在石头上也不晃，石头的描边不会被扯进水里。
// 不加摄影式反光、碎光、密集白点（美术标准 §3.2）。参数由 fishing_screen.gd 按水的种类给，时间用小游戏自己的时钟（暂停、停帧时不走）。
uniform sampler2D mask_tex : filter_linear, hint_default_white;
uniform vec2 screen_px = vec2(1280.0, 720.0);
uniform float time_s = 0.0;
uniform vec2 flow = vec2(0.0, 0.0);   // 波纹整体往哪漂、多快（每秒多少个画面高）
uniform float amp_px = 2.0;           // 晃动幅度（屏幕像素）
uniform float period = 4.5;           // 晃一下多少秒
uniform float sheen = 0.10;           // 白色水纹亮度起伏多大
uniform float surge = 0.0;            // 海：一阵阵涌（0～1）
// 片元里的 COLOR 进来时已经乘过一次贴图颜色，不能再乘；顶点色（含上层画面淡入淡出的透明度）在 vertex 里取
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float m = texture(mask_tex, UV).r;
	float w = TAU / max(period, 0.5);
	float t = time_s;
	// 按画面比例算，波纹不被拉扁；整片波纹沿 flow 漂
	vec2 q = UV * vec2(screen_px.x / screen_px.y, 1.0) - flow * t;
	vec2 off = vec2(
		sin(q.y * 9.0 + t * w + sin(q.x * 3.0 + t * 0.37)) + 0.6 * sin((q.x + q.y) * 14.0 - t * w * 1.31) + 0.35 * sin(q.x * 27.0 + q.y * 5.0 + t * w * 1.73),
		cos(q.x * 8.0 - t * w * 0.83 + cos(q.y * 4.0 - t * 0.29)) + 0.6 * cos((q.x - q.y) * 12.0 + t * w * 1.17) + 0.35 * cos(q.y * 25.0 - q.x * 6.0 - t * w * 1.61)
	) / 1.95;
	float swell = 1.0 + surge * 0.7 * sin(t * 0.9 + q.y * 2.0);
	off *= amp_px * swell / screen_px;
	off *= m * texture(mask_tex, UV + off).r;
	vec4 c = texture(TEXTURE, UV + off);
	// 白色水纹（亮、不带颜色的）亮度跟着漂动的图案慢慢起伏，别处不变
	float lo = min(c.r, min(c.g, c.b));
	float hi = max(c.r, max(c.g, c.b));
	float white_line = smoothstep(0.55, 0.85, lo) * (1.0 - smoothstep(0.2, 0.45, hi - lo));
	float drift = sin(q.x * 11.0 + q.y * 3.0 + t * 0.9) * sin(q.y * 7.0 - q.x * 2.0 - t * 0.6);
	c.rgb += white_line * sheen * drift * m;
	COLOR = c * tint;
}
