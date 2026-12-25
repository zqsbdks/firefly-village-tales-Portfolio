extends RefCounted
## 全屏钓鱼画面跟天气和时间变（2026-11-15 钓鱼玩法深化第一版，docs/gameplay/钓鱼玩法深化方案.md 第八节；不出新图，程序画，数值暂定）：
## 雨天（rain、storm、hail）水面落雨点、雨点落处一圈圈小涟漪，雷雨偶尔打闪；雪天雪片飘下来落进水里化掉；
## 傍晚整片偏金、上半截水面一道夕阳反光（一串金色亮片一闪一闪）；夜里偏蓝暗，萤火虫少而精（2026-11-15 起同屏最多三四只，从边上飘进飘出，偶尔飞过鱼附近）、一亮一灭（流萤村的特色，
## 冬天、下雨、海上和地下河没有）。地下河（有岩顶）不下雨、不跟时间变。
## 谁画什么：light() 是乘到水、鱼上的天色（fishing_screen.gd 的 Tint 层乘上去，竿、线、水花、水草画的时候也乘它）；
## draw_surface 画水面上的雨圈（鱼线下面），draw_air 画落下来的雨、雪和闪电（竿上面、张力条下面），draw_glow 画叠加发光的夕阳亮片、萤火虫（Glow 层）。
## 设置：“减少动态效果”雨雪少一半、萤火虫飞得慢；“减少闪烁”萤火虫不闪（一直亮着）、闪电只有一成多亮、夕阳亮片不闪。
## 2026-11-15 换画好的图（art_work/fishing_v1_art_20261115/README.md 第二批，assets/minigames/fishing/fx/，按原大的一半画）：
## 雨圈 s_rain_ring（按圈的年纪取帧、按水色染）、雨丝 s_rain（6 种挑一种、按落的方向转）、雪花 s_snow（6 种、慢慢转）、
## 萤火虫 s_firefly（帧＝亮度档×3＋姿势，身子画在 Hud 上：draw_bugs）加柔光 s_firefly_glow（冷暖两帧，加色叠在尾巴上）。图没读到时照旧程序画。

const RAIN_RATE := {"rain": 70.0, "hail": 70.0, "storm": 130.0}   ## 每秒落几滴
const SNOW_RATE := 14.0
const RING_CAP := 70
## 萤火虫少而精（2026-11-15 用户看录像：“这个夏天萤火虫太多了吧，全是萤火虫”）：同屏最多几只、从边上慢慢飘进飘出、间隔多久，
## 都在 config/fishing_feel.json 的 screen.fireflies（下面是表读不到时的兜底，和表一样）。
const FLY_DEFAULT := {"max": {"summer": 4, "spring": 2, "autumn": 2, "winter": 0}, "start": 1, "gap": [2.5, 6.0], "life": [10.0, 20.0], "near_fish": 0.2, "speed": [35.0, 50.0]}
const FLY_FADE := 1.2       ## 飘进来、飘出去时淡入淡出几秒
const NO_FIREFLY_SCENES := ["sea", "cave"]
static var _fly_cfg: Dictionary = {}
const GOLD := Color(1.06, 0.97, 0.84)        ## 傍晚整体乘的颜色（染金交给调色 grade，再加一层暖光，见 draw_glow）
const NIGHT := Color(0.52, 0.6, 0.86)      ## 夜里
const RAINY := Color(0.84, 0.88, 0.94)     ## 雨天白天
const FIREFLY := Color(0.82, 1.0, 0.42)
const FishFx = preload("res://ui/components/fishing_fx.gd")
const FX_PX := 2.0          ## 全屏特效 2 源像素画 1 界面像素
const RAIN_TILT := deg_to_rad(10.0)  ## 雨丝图本身往右上斜约 10 度（下端是雨滴头），转的时候扣掉
const FLY_TAIL := 0.3       ## 萤火虫尾灯在身子中心往下几成（按一帧画布高）

var weather := "sun"
var minute := 600
var season := "spring"
var scene := "pond"
var sheltered := false
var calm := false           ## 减少动态效果
var soft_flash := false     ## 减少闪烁
var golden := 0.0           ## 傍晚几成（0～1）
var night := 0.0            ## 夜里几成
var _t := 0.0
var _rain: Array = []       ## {p, v, life, age}（屏幕坐标，不算屏幕晃）
var _rings: Array = []      ## {at, age, dur, r}
var _flakes: Array = []     ## {p, v, age, life, s, ph}
var _flies: Array = []      ## {a, b, c（路的起点、拐点、终点）, p, v, age, life, fade, near, ph, rate, s}
var fly_max := 0            ## 这一场同屏最多几只（表 screen.fireflies.max 按季节；下雨、下雪、海上、地下河、有顶是 0）
var _fly_clock := 0.0
var _view := Vector2.ZERO
var _glints: Array = []     ## {p, len, ph, rate}
var _drop_clock := 0.0
var _flash := 0.0
var _flash_clock := 4.0
var _rng := RandomNumberGenerator.new()
static var _glow_tex: Texture2D = null


func setup(w: String, m: int, s: String, sc: String, roofed: bool, view: Vector2) -> void:
	weather = w
	minute = m
	season = s
	scene = sc
	sheltered = roofed or sc == "cave"
	_rng.seed = hash([w, m, s, sc])
	var mm := float(m % 1440)
	golden = 0.0 if sheltered else smoothstep(990.0, 1050.0, mm) * (1.0 - smoothstep(1110.0, 1170.0, mm))
	night = 0.0 if sheltered else maxf(smoothstep(1110.0, 1200.0, mm), 1.0 - smoothstep(300.0, 360.0, mm))
	if raining(): golden *= 0.4
	_flies.clear()
	var fc := fly_config()
	fly_max = int(fc.max.get(s, 0)) if night > 0.4 and not raining() and weather != "snow" and not sc in NO_FIREFLY_SCENES and not sheltered else 0
	_view = view
	# 开场先有 start 只已经飘在画面里（不然头几秒空着），其余的隔 gap 秒从边上一只只飘进来
	for i in mini(int(fc.start), fly_max): _spawn_fly(view, Vector2.INF, _rng.randf_range(0.3, 0.5))
	_fly_clock = _rng.randf_range(float(fc.gap[0]), float(fc.gap[1])) * 0.5
	_glints.clear()
	if golden > 0.05:
		for i in 30:
			var y := _rng.randf_range(26.0, view.y * 0.46)
			var spread := lerpf(40.0, 150.0, y / (view.y * 0.46))  # 越近越散开（夕阳反光是一条往近处散开的光带）
			_glints.append({"p": Vector2(view.x * 0.6 + _rng.randf_range(-spread, spread), y), "len": _rng.randf_range(14.0, 40.0), "ph": _rng.randf() * TAU, "rate": _rng.randf_range(1.5, 3.5)})


func raining() -> bool:
	return not sheltered and weather in RAIN_RATE


## 乘到水和鱼上的天色（天色层整体乘的那一项；白天晴是白）。
func light() -> Color:
	var c := RAINY if raining() else Color.WHITE
	c = c.lerp(GOLD, golden)
	c = c.lerp(NIGHT, night)
	return c


## 调色（fishing_grade.gdshader）：往亮度去饱和几成、染成什么光色，再乘 light()。傍晚染金、夜里染蓝、雨天灰一点。
func grade() -> Dictionary:
	var amount := 0.15 if raining() else 0.0
	var tone := Color(0.85, 0.9, 1.0)
	if golden > 0.0:
		amount = maxf(amount, 0.42 * golden)
		tone = tone.lerp(Color(1.0, 0.7, 0.4), golden)
	if night > 0.0:
		amount = lerpf(amount, 0.35, night)
		tone = tone.lerp(Color(0.6, 0.72, 1.0), night)
	return {"tone": tone, "amount": amount, "mul": light()}


## fish：鱼这一刻在画面上的位置（不算屏幕晃；不在搏鱼时是 INF），偶尔一只萤火虫往那边飞过。
func step(dt: float, view: Vector2, fish: Vector2 = Vector2.INF) -> void:
	_t += dt
	var k := 0.5 if calm else 1.0
	for r in _rings: r.age += dt
	_rings = _rings.filter(func(r): return r.age < r.dur)
	# 雨：斜着落下来的一小道，落到水面那一下冒一圈小涟漪
	if raining():
		_drop_clock -= dt * float(RAIN_RATE[weather]) * k
		while _drop_clock <= 0.0:
			_drop_clock += 1.0
			var land := Vector2(_rng.randf_range(0.0, view.x), _rng.randf_range(10.0, view.y - 10.0))
			var life := _rng.randf_range(0.1, 0.18)
			var v := Vector2(-140.0, 900.0) * _rng.randf_range(0.85, 1.15)
			_rain.append({"p": land - v * life, "v": v, "age": 0.0, "life": life, "land": land, "k": _rng.randi() % 6})
	for d in _rain:
		d.age += dt
		d.p += d.v * dt
		if d.age >= d.life and _rings.size() < RING_CAP:
			_rings.append({"at": d.land, "age": 0.0, "dur": _rng.randf_range(0.45, 0.7), "r": _rng.randf_range(7.0, 13.0), "a": 1.0})
	_rain = _rain.filter(func(d): return d.age < d.life)
	# 雪：慢慢飘、左右摆，落进水里化掉（一小圈）
	if weather == "snow" and not sheltered:
		_drop_clock -= dt * SNOW_RATE * k
		while _drop_clock <= 0.0:
			_drop_clock += 1.0
			_flakes.append({"p": Vector2(_rng.randf_range(0.0, view.x), -8.0), "v": Vector2(_rng.randf_range(-12.0, 8.0), _rng.randf_range(40.0, 70.0)),
				"age": 0.0, "life": _rng.randf_range(3.0, 7.0), "s": _rng.randf_range(2.0, 3.6), "ph": _rng.randf() * TAU, "k": _rng.randi() % 6, "spin": _rng.randf_range(-1.2, 1.2)})
	for f in _flakes:
		f.age += dt
		f.p += (f.v + Vector2(sin(_t * 1.3 + f.ph) * 14.0, 0.0)) * dt
		if f.age >= f.life and _rings.size() < RING_CAP: _rings.append({"at": f.p, "age": 0.0, "dur": 0.5, "r": 6.0, "a": 0.5})  # 雪化的圈淡一点
	_flakes = _flakes.filter(func(f): return f.age < f.life and f.p.y < view.y + 10.0)
	# 雷雨偶尔打闪（一亮、暗一下、再亮一下）
	if weather == "storm" and not sheltered:
		_flash_clock -= dt
		if _flash_clock <= 0.0:
			_flash_clock = _rng.randf_range(5.0, 11.0)
			_flash = 1.0
	_flash = maxf(0.0, _flash - dt * 2.6)
	# 萤火虫：从边上慢慢飘进来，沿一条弯弯的路（偶尔绕到鱼附近）飘过去，再从另一边飘出去；同屏不超过 fly_max 只
	_view = view
	var fc := fly_config()
	if fly_max > 0:
		_fly_clock -= dt
		if _fly_clock <= 0.0:
			_fly_clock = _rng.randf_range(float(fc.gap[0]), float(fc.gap[1]))
			if _flies.size() < fly_max: _spawn_fly(view, fish if _rng.randf() < float(fc.near_fish) else Vector2.INF)
	for f in _flies:
		f.age = float(f.age) + dt * (0.5 if calm else 1.0)
		var u := clampf(float(f.age) / float(f.life), 0.0, 1.0)
		var a: Vector2 = f.a
		var b: Vector2 = f.b
		var c: Vector2 = f.c
		var s: float = f.seed
		var wander := Vector2(sin(_t * 0.9 + s) + 0.5 * sin(_t * 1.7 + s * 1.3), 0.8 * cos(_t * 0.7 + s * 0.6)) * 14.0 * (0.5 if calm else 1.0)
		var p := (1.0 - u) * (1.0 - u) * a + 2.0 * (1.0 - u) * u * b + u * u * c + wander
		f.v = (p - Vector2(f.p)) / maxf(dt, 0.001)
		f.p = p
		f.fade = minf(1.0, float(f.age) / FLY_FADE) * minf(1.0, (float(f.life) - float(f.age)) / FLY_FADE)
	_flies = _flies.filter(func(f): return float(f.age) < float(f.life))


## 萤火虫的表（config/fishing_feel.json 的 screen.fireflies；读不到用 FLY_DEFAULT）。
static func fly_config() -> Dictionary:
	if _fly_cfg.is_empty():
		var doc: Dictionary = preload("res://runtime/rule_tables.gd").fishing_feel()
		var got: Variant = doc.get("screen", {}).get("fireflies", {})
		_fly_cfg = FLY_DEFAULT.duplicate(true)
		if got is Dictionary:
			for k in got: _fly_cfg[k] = got[k]
	return _fly_cfg


## 一只萤火虫：从左、右或上边外面进来，经过画面上半截的一点（near 不是 INF 时是鱼附近），从另一边出去；
## 路长按速度定飞多久（夹在 life 之间）。already 是开场就在画面里的，从路上这一成开始。
func _spawn_fly(view: Vector2, near: Vector2, already: float = 0.0) -> void:
	var fc := fly_config()
	# 从左边或右边外面进来，往里飘一段（不到画面中间）再拐出去：多半从同一边出去，有时往上边飘走
	var top := view.y * 0.5
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var edge := func(x_in: float) -> float: return x_in if side < 0.0 else view.x - x_in
	var a := Vector2(edge.call(-30.0), _rng.randf_range(30.0, top))
	var c := Vector2(edge.call(-30.0), _rng.randf_range(30.0, top))
	if _rng.randf() < 0.4: c = Vector2(edge.call(_rng.randf_range(60.0, view.x * 0.35)), -30.0)
	var b := Vector2(edge.call(_rng.randf_range(160.0, view.x * 0.5)), _rng.randf_range(40.0, top))
	if near != Vector2.INF:
		# 偶尔一只绕到鱼附近：路的中点放在鱼上方一点（贝塞尔中点约在 a、c 和 b 的中间，所以 b 往外推一倍）
		var want := near + Vector2(_rng.randf_range(-70.0, 70.0), _rng.randf_range(-70.0, -30.0))
		b = want * 2.0 - (a + c) * 0.5
	var length := a.distance_to(b) + b.distance_to(c)
	var life := clampf(length / _rng.randf_range(float(fc.speed[0]), float(fc.speed[1])), float(fc.life[0]), float(fc.life[1]))
	_flies.append({"a": a, "b": b, "c": c, "p": a, "v": Vector2.ZERO, "age": life * already, "life": life, "fade": 0.0, "near": near != Vector2.INF,
		"ph": _rng.randf() * TAU, "rate": _rng.randf_range(1.6, 3.2), "s": _rng.randf_range(0.85, 1.2), "seed": _rng.randf() * 100.0,
		"warm": _rng.randi() % 2, "flap": _rng.randf() * 10.0})


## 水面上的雨圈、雪化的圈（扁的细圈，往外张开、淡掉）。
func draw_surface(on: CanvasItem, off: Vector2, water: Color = Color.WHITE) -> void:
	if _rings.is_empty(): return
	if FishFx.own("s_rain_ring"):
		# 画好的雨圈：按年纪取帧（冒水珠、张开、淡掉都画在帧里），按水色染；r 7～13 对应原大一半的 0.55～1 倍
		var w := FishFx.native_width("s_rain_ring", FX_PX)
		for r in _rings:
			FishFx.draw(on, "s_rain_ring", r.at + off, w * float(r.r) / 13.0, float(r.age) / float(r.dur), false, 0.9 * float(r.get("a", 1.0)), 1.0, water)
		return
	var c := Color(0.92, 0.98, 1.0)
	for r in _rings:
		var u: float = r.age / r.dur
		var rad: float = r.r * (0.25 + 0.75 * sqrt(u))
		var a := 0.7 * (1.0 - u)
		on.draw_set_transform(r.at + off, 0.0, Vector2(1.0, 0.45))
		on.draw_arc(Vector2.ZERO, rad, 0.0, TAU, 20, Color(c, a), 2.2, true)
	on.draw_set_transform(Vector2.ZERO)


## 落下来的雨、雪，闪电那一下整屏亮。
func draw_air(on: CanvasItem, off: Vector2, view: Vector2) -> void:
	var c := Color(0.9, 0.96, 1.0, 0.55)
	if FishFx.own("s_rain"):
		# 画好的雨丝：下端是雨滴头（锚点），尾巴朝落下来的反方向；6 种挑一种
		var rw := FishFx.native_width("s_rain", FX_PX)
		var n := maxi(1, FishFx.frames("s_rain"))
		for d in _rain:
			var rot: float = (-Vector2(d.v)).angle() - (-PI * 0.5 + RAIN_TILT)
			FishFx.draw(on, "s_rain", d.p + off, rw, (float(d.get("k", 0)) + 0.5) / n, false, 0.6, 1.0, Color(c, 1.0), rot)
	else:
		for d in _rain:
			var tail: Vector2 = d.v.normalized() * 26.0
			on.draw_line(d.p + off - tail, d.p + off, c, 2.0, true)
	var snow := FishFx.own("s_snow")
	var sw := FishFx.native_width("s_snow", FX_PX)
	var sn := maxi(1, FishFx.frames("s_snow"))
	for f in _flakes:
		var a := 0.85 * clampf(f.age / 0.3, 0.0, 1.0)
		if snow:  # 画好的雪花：6 种挑一种、慢慢转，按 s（原来程序圆点的半径 2～3.6）缩放
			FishFx.draw(on, "s_snow", f.p + off, sw * float(f.s) / 3.0, (float(f.get("k", 0)) + 0.5) / sn, false, a, 1.0, Color.WHITE, float(f.ph) + _t * float(f.get("spin", 0.0)))
		else:
			on.draw_circle(f.p + off, f.s, Color(1.0, 1.0, 1.0, a))
	if _flash > 0.0:
		var beat := _flash * (0.6 + 0.4 * absf(sin(_flash * 9.0)))
		on.draw_rect(Rect2(Vector2.ZERO, view), Color(0.9, 0.95, 1.0, 0.42 * beat * (0.12 if soft_flash else 1.0)))


## 叠加发光：夕阳在水面的反光亮片、萤火虫（Glow 层，加色混合）。
func draw_glow(on: CanvasItem, view: Vector2 = Vector2.ZERO) -> void:
	if golden > 0.01 and view != Vector2.ZERO:
		# 傍晚：远处（上面）的水染上一层橘金，往近处淡掉（乘色压不出暖色，加一层暖光）
		var top := Color(1.0, 0.5, 0.18, 0.22 * golden)
		var mid := Color(1.0, 0.55, 0.22, 0.07 * golden)
		var clear := Color(1.0, 0.6, 0.3, 0.0)
		var y1 := view.y * 0.45
		on.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(view.x, 0), Vector2(view.x, y1), Vector2(0, y1)]), PackedColorArray([top, top, mid, mid]))
		on.draw_polygon(PackedVector2Array([Vector2(0, y1), Vector2(view.x, y1), Vector2(view.x, view.y), Vector2(0, view.y)]), PackedColorArray([mid, mid, clear, clear]))
	if not _glints.is_empty():
		for g in _glints:
			var tw := 0.7 if soft_flash else 0.35 + 0.65 * pow(maxf(0.0, sin(_t * float(g.rate) + float(g.ph))), 2.0)
			var col := Color(1.0, 0.68, 0.32, 0.55 * tw * golden)
			var p: Vector2 = g.p + Vector2(sin(_t * 0.4 + float(g.ph)) * 6.0, 0.0)
			on.draw_line(p - Vector2(float(g.len) * 0.5, 0.0), p + Vector2(float(g.len) * 0.5, 0.0), col, 2.5, true)
	if _flies.is_empty(): return
	if FishFx.own("s_firefly_glow") and FishFx.own("s_firefly"):
		# 画好的柔光：加色叠在尾灯上（身子中心往下 FLY_TAIL 个画布高），大小、亮度跟 blink 走；冷暖两帧每只固定一种
		var gw := FishFx.native_width("s_firefly_glow", FX_PX)
		var bh := FishFx.native_width("s_firefly", FX_PX)
		for f in _flies:
			var blink := _blink(f)
			var s := float(f.s)
			FishFx.draw(on, "s_firefly_glow", f.p + Vector2(0.0, bh * s * FLY_TAIL), gw * s * (0.7 + 0.4 * blink), (float(f.get("warm", 0)) + 0.5) / 2.0, false, 0.95 * blink * night * float(f.get("fade", 1.0)))
		return
	var tex := glow_tex()
	for f in _flies:
		var blink := _blink(f)
		var sz := 46.0 * float(f.s)
		on.draw_texture_rect(tex, Rect2(f.p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(FIREFLY, 0.9 * blink * night * float(f.get("fade", 1.0))))
		on.draw_circle(f.p, 2.6 * float(f.s), Color(1.0, 1.0, 0.8, blink * night * float(f.get("fade", 1.0))))


## 萤火虫这一刻多亮（0.18～1；“减少闪烁”一直 0.75）。
func _blink(f: Dictionary) -> float:
	return 0.75 if soft_flash else 0.18 + 0.82 * pow(maxf(0.0, sin(_t * float(f.rate) + float(f.ph))), 3.0)


## 萤火虫的身子（画好的 s_firefly，普通混合，fishing_screen.gd 画在 Hud 上、压在柔光上面）：帧＝亮度档×3＋姿势
## （亮度 0 暗、1 半亮、2 最亮跟 blink 走；姿势 0 停着、1 和 2 扇翅膀，飞着时两帧轮换）；乘天色（夜里压暗，不像贴上去的亮块）。
func draw_bugs(on: CanvasItem, off: Vector2 = Vector2.ZERO) -> void:
	if _flies.is_empty() or not FishFx.own("s_firefly") or not FishFx.own("s_firefly_glow"): return
	var bw := FishFx.native_width("s_firefly", FX_PX)
	var n := maxi(1, FishFx.frames("s_firefly"))
	var col := light().lerp(Color.WHITE, 0.25)
	var flap_fps := 7.0 if calm else 14.0
	for f in _flies:
		var blink := _blink(f)
		var level := 0 if blink < 0.35 else (1 if blink < 0.7 else 2)
		var pose := 0 if Vector2(f.v).length() < 6.0 else 1 + int((_t + float(f.get("flap", 0.0))) * flap_fps) % 2
		var frame := level * 3 + pose
		var dir_flip := float(Vector2(f.v).x) < 0.0
		FishFx.draw(on, "s_firefly", f.p + off, bw * float(f.s), (frame + 0.5) / n, dir_flip, clampf(night * 1.3, 0.0, 1.0) * float(f.get("fade", 1.0)), 1.0, col)


## 软圆光点（中间亮、往外淡），第一次用时程序做一张。
static func glow_tex() -> Texture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.3, Color(1, 1, 1, 0.45))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_glow_tex = t
	return _glow_tex
