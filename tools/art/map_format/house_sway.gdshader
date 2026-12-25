// 房子上切出来的部件随风动（2026-11-16，用户：灯笼、布帘、晾的衣服都是静止的）。部件图由 tools/art/house_motion/cut_parts.py 切出，
// tools/art/map_format/house_motion.gd 摆上去、每件一个材质。坐标都按部件图自己的源像素。
// mode 0 摆：整件绕挂点（pivot_px）转一个小角度——灯笼、吊灯。
// mode 1 布：挂杆那一行（pivot_px.y）钉住，越往下横着挪得越多，带横向波纹——布帘、暖帘、晾的衣服。
// mode 2 水：水面横着轻轻晃——水钵（冬天结冰 amp = 0 不晃）。
// 风力用全局参数 wind_strength（平时 1，大风 3：摆得更大更快、往下风（右边）偏）；wet 是打湿（雨天 1：幅度剩三成、不往外鼓）；
// motion 是总开关（“减少动态效果”时 0，停住）。
shader_type canvas_item;

uniform int mode = 0;
uniform vec2 pivot_px = vec2(0.0);
uniform float amp = 0.06;      // 摆：弧度；布：底边最多挪几个源像素（风力 1 时）
uniform float cloth_len = 40.0; // 布：从挂杆到底边多长（源像素）
uniform float lift = 0.2;       // 布：下摆被风吹起占布长的比例（风力 1 时）
uniform float phase = 0.0;

uniform float speed = 1.0;     // 快慢倍数
uniform float wet = 0.0;
uniform float motion = 1.0;
// 点着的灯（2026-11-17）：只把亮的像素（灯笼纸、灯火）按夜色倒数提亮，层里带着的墙面不提亮，免得整块框亮成长方形
uniform vec3 lit = vec3(1.0);
global uniform float wind_strength;

// fragment 的 COLOR 已乘原 UV 的纹理。移动采样时只带顶点调制色。
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = UV * size;
	float w = wind_strength;
	float t = TIME;
	float damp = motion * (1.0 - 0.7 * wet);
	vec2 src = px;
	if (mode == 2) {
		src = px + vec2(motion * amp * sin(t * 2.2 + px.y * 0.45 + phase), 0.0);
	} else if (mode == 0) {
		t *= speed;
		float swing = sin(t * (1.5 + 0.3 * w) + phase) * 0.75 + sin(t * 2.7 + phase * 1.7) * 0.25;
		float lean = 0.035 * (w - 1.0) * (1.0 - wet);
		float a = damp * (amp * (0.55 + 0.45 * w) * swing + lean);
		float c = cos(a);
		float s = sin(a);
		vec2 d = px - pivot_px;
		src = pivot_px + vec2(c * d.x - s * d.y, s * d.x + c * d.y);
	} else {
		float v = clamp((px.y - pivot_px.y) / max(cloth_len, 1.0), 0.0, 1.0);
		float u = px.x / size.x;
		float tt = t * (0.9 + 0.35 * w);
		float wave = sin(tt * 1.9 + u * 5.5 + phase) * 0.7 + sin(tt * 3.4 - u * 3.0 + phase * 1.3) * 0.3;
		float lean = 0.6 * (w - 1.0) * (1.0 - wet);
		float gust = 0.55 + 0.45 * w;
		float shift = damp * amp * gust * pow(v, 1.2) * (wave + lean);
		// 下摆被风吹起一截（一阵一阵的），打湿了往下坠
		float flutter = 0.5 + 0.5 * sin(tt * 2.3 + u * 4.0 + phase * 0.7);
		float up = motion * (1.0 - wet) * lift * cloth_len * gust * flutter * pow(v, 1.5);
		float droop = motion * wet * 0.04 * cloth_len * v;
		src = vec2(px.x - shift, px.y + up - droop);
	}
	vec2 uv = src / size;
	vec4 col = (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) ? vec4(0.0) : texture(TEXTURE, uv);
	COLOR = col * tint;
	// 只认暖色的亮像素：亮度够、红明显多于蓝（灯笼纸、灯火），白墙、灰墙红蓝差不多，不提亮
	float lum = dot(col.rgb, vec3(0.3, 0.59, 0.11));
	float warm = clamp((col.r - col.b) * 3.0, 0.0, 1.0);
	COLOR.rgb *= mix(vec3(1.0), lit, smoothstep(0.4, 0.75, lum) * warm);
}
