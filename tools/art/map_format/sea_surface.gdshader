// 海面（2026-11-16，map_sea.gd 用）：一整张盖在海图地面上的面片，按“到岸距离”小图画曲折岸线、浅水到深水、
// 一层层推上沙滩再退回的浪、泡沫和湿痕。距离单位是格（16 世界单位），x 为往岸上的距离（水里为负）。
shader_type canvas_item;

uniform sampler2D field : filter_linear, repeat_disable;   // R 到岸距离（水里正）G 石岸 B 海面显不显 A 离海多近
uniform vec2 cells = vec2(1.0);
uniform float tile = 16.0;
uniform sampler2D water_tex : filter_nearest, repeat_enable;
uniform sampler2D foam_dense : filter_nearest, repeat_enable;
uniform sampler2D foam_lace : filter_nearest, repeat_enable;
uniform sampler2D foam_bubbles : filter_nearest, repeat_enable;
uniform sampler2D sand_tex : filter_nearest, repeat_enable;   // 地面的沙（泥路那套），和地面同样按 128 单位一张铺
uniform vec3 sand_tint = vec3(1.0);
uniform float period = 7.0;          // 一道浪的秒数
uniform float foam_scale = 64.0;     // 密泡沫图一张铺多少世界单位
uniform float lace_scale = 96.0;     // 花边、小泡图一张铺多少世界单位
uniform vec3 shallow_col = vec3(0.47, 0.86, 0.80);
uniform vec3 mid_col = vec3(0.21, 0.66, 0.76);
uniform vec3 wet_col = vec3(0.36, 0.25, 0.13);
uniform vec3 foam_col = vec3(1.0, 1.0, 0.98);
uniform vec3 foam_shade = vec3(0.80, 0.92, 0.93);
// 海边礁石底边的椭圆（2026-11-17）：中心 x、y，半宽、半高（世界单位）。overlay 为真时只画盖在石头图上面那层（石脚白沫、湿痕、溅起的水花）。
uniform vec4 rocks[128];
uniform sampler2D rock_idx : filter_nearest, repeat_disable;   // 每格最近的礁石编号 +1（0 没有）
uniform int rock_n = 0;
uniform bool overlay = false;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec4 cubic(float v) {
	vec4 n = vec4(1.0, 2.0, 3.0, 4.0) - v;
	vec4 s = n * n * n;
	float x = s.x;
	float y = s.y - 4.0 * s.x;
	float z = s.z - 4.0 * s.y + 6.0 * s.x;
	return vec4(x, y, z, 6.0 - x - y - z) * (1.0 / 6.0);
}

// 三次 B 样条插值（4 次线性采样）：格子台阶变成平滑曲线。
vec4 smooth_field(vec2 texc) {
	texc -= 0.5;
	vec2 f = fract(texc);
	texc -= f;
	vec4 xc = cubic(f.x);
	vec4 yc = cubic(f.y);
	vec4 c = texc.xxyy + vec2(-0.5, 1.5).xyxy;
	vec4 s = vec4(xc.xz + xc.yw, yc.xz + yc.yw);
	vec4 o = (c + vec4(xc.yw, yc.yw) / s) / cells.xxyy;
	vec4 s0 = texture(field, o.xz);
	vec4 s1 = texture(field, o.yz);
	vec4 s2 = texture(field, o.xw);
	vec4 s3 = texture(field, o.yw);
	float sx = s.x / (s.x + s.y);
	float sy = s.z / (s.z + s.w);
	return mix(mix(s3, s2, sx), mix(s1, s0, sx), sy);
}

const float X0 = -2.4;   // 浪头从这么远的海里过来
const float XB = -0.7;   // 退到水线以下这么多

// 浪头位置（往岸上为正，格）：u 是这一道浪走到哪（0～1），A 是这道浪能冲上沙滩多远。
float front(float u, float A) {
	if (u < 0.32) { return mix(X0, 0.0, u / 0.32); }
	if (u < 0.47) { float t = (u - 0.32) / 0.15; return A * (1.0 - (1.0 - t) * (1.0 - t)); }
	if (u < 0.86) { float t = (u - 0.47) / 0.39; return A - (A - XB) * t * t; }
	return mix(XB, X0, (u - 0.86) / 0.14);
}

// 退浪时浪头退过 x 的那一刻（u）；这道浪没冲到 x 返回 -1。
float pass_u(float x, float A) {
	if (x > A || x < XB) { return -1.0; }
	return 0.47 + 0.39 * sqrt((A - x) / (A - XB));
}

float amp(float cyc, float k) {
	return 0.35 + 0.95 * hash(vec2(cyc * 1.37 + k * 19.1, k * 7.7 + 3.3));
}

float wob_at(vec2 c) {
	return (vnoise(c * 0.55) - 0.5) * 0.65 + (vnoise(c * 1.6 + vec2(3.1, 7.4)) - 0.5) * 0.25;
}

float phase_at(vec2 c) {
	return vnoise(c * 0.09) * 1.7 + vnoise(c * 0.33 + vec2(7.3, 1.9)) * 0.4;
}

float reach_at(vec2 c, float soft) {
	return (0.7 + 0.6 * vnoise(c * 0.16 + vec2(2.0, 5.0))) * soft;
}

// 离这一点最近的礁石：返回椭圆距离（1 是底边轮廓），idx 是第几块。
float nearest_rock(vec2 wp, out int idx) {
	idx = 0;
	ivec2 cc = ivec2(floor(wp / tile));
	if (cc.x < 0 || cc.y < 0 || float(cc.x) >= cells.x || float(cc.y) >= cells.y) { return 99.0; }
	int id = int(texelFetch(rock_idx, cc, 0).r * 255.0 + 0.5);
	if (id <= 0 || id > rock_n) { return 99.0; }
	idx = id - 1;
	vec4 r = rocks[idx];
	return length((wp - r.xy) / r.zw);
}

// 一块礁石此刻的浪：xr 石头中心离水线（往岸上为正，格）；contact 浪漫到石脚多深（0～1）；
// splash 刚拍上去的水花（0～1）、sage 拍上去过了几秒；wetr 退浪后石脚的湿（0～1，慢慢干）。整块石头按中心算，同起同落。
void rock_state(vec4 rc, out float xr, out float contact, out float splash, out float sage, out float wetr) {
	vec2 cr = rc.xy / tile;
	vec4 f = smooth_field(cr);
	float soft = 1.0 - clamp(f.g, 0.0, 1.0);
	xr = -(f.r + (wob_at(cr) - 0.22) * soft);
	float xs = xr - rc.w / tile * 0.8;   // 石脚朝海那边
	float ph = phase_at(cr);
	float rch = reach_at(cr, soft);
	contact = 0.0;
	splash = 0.0;
	sage = 9.0;
	wetr = 0.0;
	for (int k = 0; k < 2; k++) {
		float kf = float(k);
		float T = TIME / period + ph + kf * 0.5;
		float cyc = floor(T);
		float u = T - cyc;
		float A = amp(cyc, kf) * rch * (1.0 - 0.45 * kf);
		float fk = front(u, A);
		contact = max(contact, clamp((fk - xs) / 0.4, 0.0, 1.0) * step(u, 0.86));
		float uc = -1.0;
		if (xs <= 0.0) { uc = xs >= X0 ? 0.32 * (xs - X0) / (-X0) : 0.0; }
		else if (xs < A) { uc = 0.32 + 0.15 * (1.0 - sqrt(1.0 - xs / A)); }
		if (uc >= 0.0 && u >= uc) {
			float age = (u - uc) * period;
			float env = smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.12, 0.9, age));
			float str = clamp((A - xs) * 1.5 + 0.35, 0.0, 1.0);
			if (env * str > splash) { splash = env * str; sage = age; }
		}
		if (xs < A && xs > XB) {
			float ur = pass_u(xs, A);
			if (ur >= 0.0 && u > ur) { wetr = max(wetr, 1.0 - (u - ur) / 0.45); }
			else if (uc >= 0.0 && u >= uc) { wetr = 1.0; }
		}
	}
	if (xs <= XB) { wetr = 1.0; }
	wetr = clamp(wetr, 0.0, 1.0);
}

// 盖在石头图上面那层：石脚一圈白沫、退浪后石脚发暗的湿痕、拍上去溅起的水花。
vec4 rock_fx(vec2 wp) {
	if (rock_n <= 0) { return vec4(0.0); }
	int idx;
	float e = nearest_rock(wp, idx);
	if (e > 3.2) { return vec4(0.0); }
	vec4 rc = rocks[idx];
	float xr; float contact; float splash; float sage; float wetr;
	rock_state(rc, xr, contact, splash, sage, wetr);
	if (xr > 2.5) { return vec4(0.0); }
	vec2 rel = wp - rc.xy;
	vec4 col = vec4(0.0);
	float lower = smoothstep(-0.25, 0.45, rel.y / rc.w);
	// 湿痕：石脚下半圈发暗，浪退后慢慢干
	float aw = 0.38 * wetr * (1.0 - smoothstep(0.80, 1.04, e)) * lower;
	col = vec4(vec3(0.10, 0.13, 0.16), aw);
	// 石脚白沫：浪漫上来时沿底边一圈（盖住石头和水的接缝）
	float band = 1.0 - smoothstep(0.0, 0.10 + 0.08 * contact, abs(e - 0.97));
	if (band * lower * contact > 0.05) {
		vec4 ft = texture(foam_dense, wp / foam_scale * 1.6 + vec2(TIME * 0.03, 0.0));
		if (ft.a > 0.75 - 0.5 * contact * band) { col = vec4(mix(foam_col, ft.rgb, 0.5), 0.92); }
	}
	// 水花：从石头朝海那边往上溅一下，散开落下
	if (splash > 0.02) {
		vec2 q = (rel - vec2(0.0, -rc.w * 2.2)) / vec2(rc.z * 1.25, rc.w * 2.9);
		float r = length(q);
		if (r < 1.0) {
			vec4 bb = texture(foam_bubbles, (wp + vec2(0.0, sage * 26.0)) / 40.0);
			float keep = splash * (1.0 - r * r);
			if (bb.a > 1.0 - keep * 1.1) { col = vec4(mix(foam_col, bb.rgb, 0.35), 0.92); }
		}
	}
	return col;
}

void fragment() {
	vec2 wp = (floor(world * 4.0) + 0.5) / 4.0;
	if (overlay) {
		COLOR = rock_fx(wp);
	} else {
	vec2 c = wp / tile;
	vec4 fd = smooth_field(c);
	float hard = clamp(fd.g, 0.0, 1.0);
	float zone = clamp(fd.b, 0.0, 1.0);
	float gate = clamp(fd.a, 0.0, 1.0);
	float soft = 1.0 - hard;
	// 岸线噪声：大小两层起伏，水线往海里让 0.2 格（沙滩格子不被水盖住）；石岸笔直。
	float wob = (vnoise(c * 0.55) - 0.5) * 0.65 + (vnoise(c * 1.6 + vec2(3.1, 7.4)) - 0.5) * 0.25;
	float s = fd.r + (wob - 0.22) * soft;
	float x = -s;
	if (x > 3.5 || gate < 0.01) {
		COLOR = vec4(0.0);
	} else {
		// 往岸上的方向（泡沫图跟着浪头推、退）
		float sx1 = smooth_field(c + vec2(0.5, 0.0)).r - smooth_field(c - vec2(0.5, 0.0)).r;
		float sy1 = smooth_field(c + vec2(0.0, 0.5)).r - smooth_field(c - vec2(0.0, 0.5)).r;
		vec2 inland = -normalize(vec2(sx1, sy1) + vec2(0.0, -1e-4));
		// 沿岸错开：每处的浪到得早晚不同，浪头大小随地方变
		float phase = vnoise(c * 0.09) * 1.7 + vnoise(c * 0.33 + vec2(7.3, 1.9)) * 0.4;
		float reach = (0.7 + 0.6 * vnoise(c * 0.16 + vec2(2.0, 5.0))) * soft;
		float edge_wob = (vnoise(c * 1.3 + vec2(TIME * 0.07, 0.0)) - 0.5) * 0.3;
		// 礁石：石头背后（往岸上那边）浪小一截，浪头绕开石头
		int ri = 0;
		float re = rock_n > 0 ? nearest_rock(wp, ri) : 99.0;
		vec4 rc = rocks[ri];
		vec2 rel = wp - rc.xy;
		if (re < 3.2) {
			float along = dot(rel, inland) / tile;
			float lat = abs(dot(rel, vec2(-inland.y, inland.x))) / rc.z;
			float lee = (1.0 - smoothstep(0.7, 1.4, lat)) * smoothstep(-0.2, 0.6, along) * (1.0 - smoothstep(1.0, 3.0, along));
			reach *= 1.0 - 0.8 * lee;
		}

		float covered = 0.0;  // 浪冲上来的薄水
		float wet = 0.0;      // 湿沙
		float mark = 0.0;     // 冲到最远处的一道湿痕
		float foam = 0.0;
		float shade = 0.0;
		vec3 paint = foam_col;   // 泡沫图自己的颜色（白、浅青）
		for (int k = 0; k < 2; k++) {
			float kf = float(k);
			float T = TIME / period + phase + kf * 0.5;
			float cyc = floor(T);
			float u = T - cyc;
			float A = amp(cyc, kf) * reach * (1.0 - 0.45 * kf);
			float Ap = amp(cyc - 1.0, kf) * reach * (1.0 - 0.45 * kf);
			float f = front(u, A) + edge_wob * (0.4 + A);
			vec2 fw = wp + inland * f * tile;
			vec2 fp = fw / foam_scale + vec2(kf * 0.37, kf * 0.61);
			vec2 lp = fw / lace_scale + vec2(0.13 + kf * 0.5, 0.29);
			// 薄水和湿沙
			if (u > 0.32 && u < 0.86 && x < f && x > 0.0) { covered = max(covered, 1.0 - smoothstep(f - 0.6, f, x) * 0.4); }
			if (x > 0.0) {
				float pu = pass_u(x, A);
				float age = (pu >= 0.0 && u > pu) ? u - pu : -1.0;
				if (age < 0.0) {
					float pp = pass_u(x, Ap);
					if (pp >= 0.0) { age = u + 1.0 - pp; }
				}
				if (age >= 0.0) {
					float w = clamp(1.0 - age / 0.6, 0.0, 1.0);
					w *= w;
					float top = (age > u) ? Ap : A;
					// 越靠冲到最远的地方水越少、干得越快；最远处一道细湿痕
					w *= 0.55 + 0.45 * smoothstep(top, top - 0.5, x);
					wet = max(wet, w);
					mark = max(mark, w * (1.0 - smoothstep(0.0, 0.05, abs(x - top + 0.03))));
				}
			}
			// 泡沫：浪头前沿一道（密泡沫图截出花边），后面拖一片；退浪时留下的花边慢慢散开
			float vis = smoothstep(-1.9, -1.0, f) * (u < 0.86 ? 1.0 : 0.0);
			float wdt = (u < 0.32) ? 0.28 : ((u < 0.47) ? 0.45 : 0.32);
			float back = (f - x) / wdt;
			if (back >= 0.0 && back < 1.0) {
				vec4 fd2 = texture(foam_dense, fp);
				float thr = mix(0.2, 0.92, back);
				if (fd2.a > thr && vis > foam) { foam = vis; shade = back * 0.5; paint = fd2.rgb; }
			}
			if (u > 0.47 && u < 0.98 && x > f && x < A) {
				float age2 = (u - 0.47) / 0.5;
				vec4 lc = texture(foam_lace, lp);
				if (lc.a > 0.45 + age2 * 0.5 + max(0.0, x - f) * 0.12 && foam < 0.9) { foam = 0.9; shade = 0.3; paint = lc.rgb; }
			}
		}
		float ripple = 0.0;
		if (re < 3.2) {
			float xr; float contact; float splash; float sage; float wetr;
			rock_state(rc, xr, contact, splash, sage, wetr);
			if (re < 1.0) { foam = 0.0; covered = 0.0; mark = 0.0; }
			// 浪漫到石脚：石头外面一圈白沫，朝海那边厚
			if (re >= 0.95 && contact > 0.02) {
				float t = (re - 0.95) / (0.18 + 0.45 * contact);
				if (t < 1.0) {
					vec4 rf = texture(foam_dense, wp / foam_scale * 1.7 + vec2(TIME * 0.03, 0.0));
					float sw = max(dot(normalize(rel + vec2(1e-4)), -inland), 0.0);
					float thr = mix(0.15, 0.95, t) + (1.0 - contact) * 0.5 - sw * 0.15;
					if (rf.a > thr) { foam = max(foam, 0.95); shade = t * 0.4; paint = rf.rgb; }
				}
			}
			// 退浪后石头四周的沙湿一圈
			if (x > 0.0) { wet = max(wet, wetr * 0.8 * (1.0 - smoothstep(1.0, 1.7, re))); }
			// 浅水里的石头：一圈圈波纹往外散
			if (xr < 0.3 && re > 1.0) {
				for (int j = 0; j < 2; j++) {
					float rr = 1.0 + fract(TIME * 0.28 + float(ri) * 0.37 + float(j) * 0.5) * 1.4;
					ripple = max(ripple, (1.0 - smoothstep(0.0, 0.07, abs(re - rr))) * (1.0 - (rr - 1.0) / 1.4) * 0.55);
				}
			}
		}
		// 湿沙上零星的小泡沫
		if (wet > 0.35 && x > 0.0) {
			vec4 bb = texture(foam_bubbles, wp / lace_scale);
			if (bb.a > 1.0 - wet * 0.5 && foam < 0.75) { foam = 0.75; shade = 0.2; paint = bb.rgb; }
		}

		vec4 col = vec4(0.0);
		if (s > 0.0) {
			// 水体：近岸透亮露出沙底，往外渐深，深处是手绘水面图
			float depth = s;
			vec3 wa = texture(water_tex, (wp - vec2(-6.0, 0.0) * TIME) / 128.0).rgb;
			vec3 wb = texture(water_tex, (wp * 0.83 + vec2(37.0, 11.0) - vec2(-3.3, 0.0) * TIME) / 128.0).rgb;
			vec3 deep = mix(wa, wb, 0.35) * vec3(0.80, 0.92, 1.0);
			float k1 = smoothstep(0.0, 1.8, depth);
			float k2 = smoothstep(1.6, 5.0, depth);
			vec3 wc = mix(mix(shallow_col, mid_col, k1), deep, k2);
			float lum = dot(wa, vec3(0.3, 0.5, 0.2));
			wc += vec3(0.16) * step(0.78, lum) * (1.0 - k2);   // 浅水里的粼光
			float al = mix(0.30, 1.0, smoothstep(0.0, 3.2, depth));
			al = mix(al, 1.0, step(0.0, -depth));
			// 水底一律是沙（水线可能让进岸边草格零点几格，不能透出草来）
			vec3 bed = texture(sand_tex, wp / 128.0).rgb * sand_tint;
			col = vec4(mix(bed, wc, al), zone * smoothstep(0.01, 0.35, gate));
			col.rgb = mix(col.rgb, foam_col, ripple);
		} else {
			// 沿岸一道宽窄不一的沙滩（底下是草的地方也铺沙，岸边不出格子台阶）；草边一圈淡影
			float bw = (1.4 + 1.8 * vnoise(c * 0.13 + vec2(9.0, 4.0))) * soft * gate + (vnoise(c * 1.9 + vec2(1.0, 8.0)) - 0.5) * 0.3;
			if (x < bw) {
				col = vec4(texture(sand_tex, wp / 128.0).rgb * sand_tint, 1.0);
			} else {
				col = vec4(0.0, 0.0, 0.0, 0.14 * (1.0 - smoothstep(0.0, 0.25, x - bw)) * gate * soft);
			}
			float w = clamp(wet * 0.26 + mark * 0.10 + covered * 0.06, 0.0, 0.5) * gate;
			vec3 wc = wet_col;
			if (covered > 0.0) {
				wc = mix(wet_col, shallow_col, 0.6);
				w = max(w, 0.30 * covered * gate);
			}
			col = vec4(mix(col.a > 0.5 ? col.rgb : wc, wc, w), col.a + w * (1.0 - col.a));
		}
		foam *= gate;
		vec3 fc = mix(paint, foam_shade * paint, shade);
		col.rgb = mix(col.rgb, fc, foam);
		col.a = max(col.a, foam * 0.95);
		COLOR = col;
	}
}
}
