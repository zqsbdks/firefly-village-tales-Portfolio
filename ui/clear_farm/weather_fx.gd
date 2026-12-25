extends Control
## 天气画面（用户 2026-11-08：画面上要有各种天气的表现）。屋外画在地图上面、界面下面，屋里不画；只是画面，不改任何规则。
## 雨：斜着落的雨丝，画面稍暗；雷雨：雨更密更斜、更暗，隔几秒打一次闪电（整屏一亮再暗下去）；
## 雪：慢慢飘的雪片；冰雹：快速砸下的白点；大风：横着刮的风线和打着旋的落叶（树摇得更厉害靠全局参数 wind_strength，见 tree_sway.gdshader）；
## 雾的四周白雾照旧画在界面上（farm.gd 的 _draw_hud）。粒子在 640×360 的界面坐标里循环，按现实时间动。
## 雨丝、雪片、落叶都是程序画的占位，做美术时可以换成贴图。

## 画面大小（基准 640×360；非 16:9 窗口往宽或往高扩展，2026-11-22）：每帧按视口更新，雨雪、闪电、暗幕铺满整屏
var W := 640.0
var H := 360.0
const COUNTS := {"rain": 150, "storm": 230, "snow": 110, "hail": 90, "wind": 42}
## 天气贴图（2026-11-08，assets/minigames/weather/，原图和记录在 art_work/minigames_20261108/）：成簇的雨丝、落地水花、
## 雪片、冰雹粒、六种落叶、风的流线。有图时粒子数按 COUNTS_ART（一簇雨丝顶好几根线），图缺了照旧程序画。
const TEX_DIR := "res://assets/minigames/weather/"
const COUNTS_ART := {"rain": 60, "storm": 95, "snow": 80, "hail": 60, "wind": 26}
var _tex := {}
var _splash: Array = []  # 落地水花：[x, y, age]


func _pic(name: String) -> Texture2D:
	if not _tex.has(name):
		var path := TEX_DIR + name + ".png"
		_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _tex[name]


func _pic_at(path: String) -> Texture2D:
	if not _tex.has(path): _tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


func _art() -> bool: return _pic("rain_1") != null


## 画一张天气贴图：左上角在 at，宽 w，可旋转。
func _sprite(name: String, at: Vector2, w: float, alpha: float, angle: float = 0.0) -> void:
	var t := _pic(name)
	if t == null: return
	var size := Vector2(w, w * t.get_height() / t.get_width())
	draw_set_transform(at, angle, Vector2.ONE)
	draw_texture_rect(t, Rect2(-size * 0.5, size), false, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)

## 大风天的落叶（2026-11-15 换成美术画的四季条 assets/map_format/fx/wind_leaf_<季节>.png：6 片 34 方格，中心锚点；
## 春花瓣嫩叶、夏绿叶、秋红黄褐叶、冬枯叶碎草屑。原来四季一律 leaf_1～6）。
const WIND_LEAF := "res://assets/map_format/fx/wind_leaf_%s.png"
func _wind_leaf(cell: int, at: Vector2, w: float, angle: float) -> void:
	var t := _pic_at(WIND_LEAF % season)
	if t == null: return
	var c := float(t.get_height())
	draw_set_transform(at, angle, Vector2.ONE)
	draw_texture_rect_region(t, Rect2(-Vector2(w, w) * 0.5, Vector2(w, w)), Rect2(cell * c, 0, c, c), Color(1, 1, 1, 0.95))
	draw_set_transform(Vector2.ZERO)

var weather := "sun"
var season := "spring"  ## farm 给：大风天落叶按季节取（2026-11-15）
var outdoors := false
var _parts: Array = []   # 每个：[x, y, r1, r2]（r1、r2 是 0～1 的随机数，定快慢、长短）
var _t := 0.0
var _flash := 0.0
## 无障碍“减少闪烁”（2026-11-09）：闪电只微微一亮、不连闪（farm 按设置改这个值）。
var flash_scale := 1.0
var _flash_wait := 3.0
var _rng := RandomNumberGenerator.new()
## 闪电（2026-11-12 用户要求，参考星露谷）：整屏白光很快亮起、稍慢淡去，一半的时候连闪两下；稍后跟着雷声，
## 落点在屏幕里时近（雷声快、响），在外面时远（慢、轻）；落点在屏幕里时画一道从天上劈下来的闪电（几帧，亮一下就没）。
## 闪电图在 assets/minigames/weather/bolt_<形状>_<帧>.png（提示词 art_work/lightning_20261112/），没图先用程序画的折线。
## 屋里（window = true）只有窗外透进来的淡淡一闪，不画闪电；伏流洞（有岩顶、没有窗）什么都没有。
var window := false
var _strike_t := -1.0
var _double := false
var _bolt := {}   # {x, ground, shape, pts: [主干折线], branches: [[折线]…]}
const BOLT_FRAMES := 4
const BOLT_FRAME_T := 0.07


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 20261108


## 天气或屋里屋外变了才重新撒粒子。
func set_weather(value: String, is_outdoors: bool) -> void:
	if value == weather and is_outdoors == outdoors: return
	weather = value
	outdoors = is_outdoors
	_parts.clear()
	_splash.clear()
	var counts: Dictionary = COUNTS_ART if _art() else COUNTS
	for i in int(counts.get(weather, 0)): _parts.append([_rng.randf() * W, _rng.randf() * H, _rng.randf(), _rng.randf()])
	_flash = 0.0
	_flash_wait = _rng.randf_range(2.0, 6.0)
	queue_redraw()


## 镜头跟着人物走时（用户 2026-11-08：天气不能跟着人走），镜头挪多少，粒子和落地水花就反着挪多少，看着是落在地图上；
## 换图、切全图时镜头一下子跳很远，不挪。镜头的世界坐标乘缩放就是界面上的像素。
var _cam := Vector2.INF


func _follow_camera() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var at := cam.get_screen_center_position()
	if _cam != Vector2.INF:
		var d := (at - _cam) * cam.zoom.x
		if d != Vector2.ZERO and d.length() < 200.0:
			for p in _parts:
				p[0] -= d.x
				p[1] -= d.y
			for drop in _splash:
				drop[0] -= d.x
				drop[1] -= d.y
	_cam = at


## 一次闪光的亮度：0.05 秒亮到顶，再按指数慢慢淡去；连闪时 0.2 秒后再来一下（七成亮）。
func _peak(u: float) -> float:
	if u < 0.0: return 0.0
	if u < 0.05: return u / 0.05
	return exp(-(u - 0.05) * 5.5)


func flash_level() -> float:
	if _strike_t < 0.0: return 0.0
	var f := _peak(_strike_t)
	if _double: f = maxf(f, 0.75 * _peak(_strike_t - 0.2))
	return clampf(f, 0.0, 1.0)


## 打一次雷：定连不连闪、落点在不在屏幕里（在屋里不画闪电），按远近排雷声。
func strike() -> void:
	_strike_t = 0.0
	_double = flash_scale >= 1.0 and _rng.randf() < 0.5
	_bolt = {}
	var near := outdoors and _rng.randf() < 0.45
	if near: _bolt = _make_bolt()
	var delay := _rng.randf_range(0.15, 0.5) if near else _rng.randf_range(1.2, 3.0)
	var db := 2.0 if near else (-8.0 if not outdoors else -5.0)
	var audio = get_node_or_null("/root/Audio")
	if audio != null and is_inside_tree(): get_tree().create_timer(delay).timeout.connect(audio.sfx.bind("thunder", db, 0.1))


## 程序画的闪电（图到之前占位）：从画面上沿往下一段段折到落点，主干两三处分出短枝。
func _make_bolt() -> Dictionary:
	var x := _rng.randf_range(80.0, W - 80.0)
	var ground := _rng.randf_range(H * 0.45, H * 0.85)
	var pts := [Vector2(x + _rng.randf_range(-30.0, 30.0), -8.0)]
	var y := -8.0
	while y < ground:
		y = minf(ground, y + _rng.randf_range(14.0, 30.0))
		var t := y / ground
		pts.append(Vector2(lerpf(pts[0].x, x, t) + _rng.randf_range(-12.0, 12.0), y))
	var branches := []
	for k in 2 + _rng.randi_range(0, 1):
		var i := _rng.randi_range(1, maxi(1, pts.size() - 3))
		var b := [pts[i]]
		var dir := -1.0 if _rng.randf() < 0.5 else 1.0
		for s in 3:
			b.append(b[-1] + Vector2(dir * _rng.randf_range(8.0, 18.0), _rng.randf_range(10.0, 20.0)))
		branches.append(b)
	return {"x": x, "ground": ground, "shape": _rng.randi_range(1, 3), "pts": pts, "branches": branches}


func _storm_tick(delta: float) -> void:
	_flash_wait -= delta
	if _strike_t >= 0.0:
		_strike_t += delta
		if _strike_t > 1.4: _strike_t = -1.0
	if _flash_wait <= 0.0:
		_flash_wait = _rng.randf_range(5.0, 13.0)
		strike()
	_flash = flash_level()


func _process(delta: float) -> void:
	var view := get_viewport_rect().size
	if view.x > 0.0:
		W = view.x
		H = view.y
	if not outdoors or _parts.is_empty():
		# 屋里雷雨天：只有窗外的闪光（rain 粒子不动、不画）
		if not outdoors and window and weather == "storm":
			_storm_tick(delta)
			queue_redraw()
			return
		if _flash > 0.0 or _strike_t >= 0.0:
			_flash = 0.0
			_strike_t = -1.0
			queue_redraw()
		_cam = Vector2.INF
		return
	_follow_camera()
	_t += delta
	for i in _parts.size():
		var p: Array = _parts[i]
		match weather:
			"rain":
				p[1] += (330.0 + 140.0 * p[2]) * delta
				p[0] -= 70.0 * delta
			"storm":
				p[1] += (480.0 + 160.0 * p[2]) * delta
				p[0] -= 150.0 * delta
			"snow":
				p[1] += (22.0 + 26.0 * p[2]) * delta
				p[0] += sin(_t * (0.9 + p[3]) + i) * 14.0 * delta - 6.0 * delta
			"hail":
				p[1] += (290.0 + 120.0 * p[2]) * delta
				p[0] -= 25.0 * delta
			"wind":
				p[0] += (240.0 + 160.0 * p[2]) * delta
				p[1] += sin(_t * 2.0 + i * 1.7) * 18.0 * delta
		if p[1] > H + 12.0: p[1] -= H + 24.0
		if p[1] < -12.0: p[1] += H + 24.0  # 人往下走时镜头下移，粒子会被推出画面上边
		if p[0] < -30.0: p[0] += W + 60.0
		if p[0] > W + 30.0: p[0] -= W + 60.0
	if _art() and weather in ["rain", "storm"]:
		for drop in _splash: drop[2] += delta
		_splash = _splash.filter(func(drop): return drop[2] < 0.32)
		var rate := 26.0 if weather == "rain" else 46.0
		if _rng.randf() < rate * delta: _splash.append([_rng.randf() * W, _rng.randf_range(H * 0.25, H), 0.0])
		if _rng.randf() < rate * delta: _splash.append([_rng.randf() * W, _rng.randf_range(H * 0.25, H), 0.0])
	if weather == "storm": _storm_tick(delta)
	queue_redraw()


## 整屏闪光（屋外白光；屋里是从窗外透进来的淡淡一闪）。
func _draw_flash() -> void:
	if _flash <= 0.0: return
	if outdoors:
		draw_rect(Rect2(0, 0, W, H), Color(0.95, 0.97, 1.0, _flash * 0.6 * flash_scale))
	else:
		draw_rect(Rect2(0, 0, W, H), Color(0.82, 0.88, 1.0, _flash * 0.16 * flash_scale))


## 劈下来的闪电：四帧（刚出现、最亮、闪一下变暗、残影），一帧 0.07 秒，亮一下就没。
func _draw_bolt() -> void:
	if _bolt.is_empty() or _strike_t < 0.0 or _strike_t >= BOLT_FRAMES * BOLT_FRAME_T: return
	var frame := int(_strike_t / BOLT_FRAME_T)
	var scale_a := 1.0 if flash_scale >= 1.0 else 0.35
	var pic := _pic("bolt_%d_%d" % [int(_bolt.shape), frame + 1])
	if pic != null:
		var h: float = float(_bolt.ground) + 8.0
		var w := h * pic.get_width() / pic.get_height()
		draw_texture_rect(pic, Rect2(float(_bolt.x) - w * 0.5, -8.0, w, h), false, Color(1, 1, 1, scale_a))
		return
	var a: float = [0.85, 1.0, 0.55, 0.3][frame] * scale_a
	var widths: Array = [[4.0, 2.0, 1.0], [7.0, 3.0, 1.5], [5.0, 2.0, 1.0], [3.0, 1.5, 1.0]][frame]
	for line in [_bolt.pts] + _bolt.branches:
		var thin: float = 1.0 if line == _bolt.pts else 0.55
		var p := PackedVector2Array(line)
		draw_polyline(p, Color(0.72, 0.68, 1.0, 0.28 * a), widths[0] * thin)
		draw_polyline(p, Color(0.82, 0.9, 1.0, 0.55 * a), widths[1] * thin)
		draw_polyline(p, Color(1, 1, 1, a), widths[2] * thin)


func _draw() -> void:
	if not outdoors:
		if window and weather == "storm": _draw_flash()
		return
	if _art():
		_draw_art()
		return
	match weather:
		"rain":
			draw_rect(Rect2(0, 0, W, H), Color(0.08, 0.12, 0.22, 0.13))
			for p in _parts: draw_line(Vector2(p[0], p[1]), Vector2(p[0] - 2.5, p[1] + 7.0 + 4.0 * p[3]), Color(0.78, 0.86, 1.0, 0.45), 1.0)
		"storm":
			draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.06, 0.14, 0.26))
			for p in _parts: draw_line(Vector2(p[0], p[1]), Vector2(p[0] - 4.0, p[1] + 9.0 + 5.0 * p[3]), Color(0.8, 0.86, 1.0, 0.5), 1.0)
			_draw_flash()
			_draw_bolt()
		"snow":
			draw_rect(Rect2(0, 0, W, H), Color(0.9, 0.94, 1.0, 0.07))
			for p in _parts:
				var s := 1.0 + floorf(p[3] * 2.0)
				draw_rect(Rect2(p[0], p[1], s, s), Color(1, 1, 1, 0.85))
		"hail":
			draw_rect(Rect2(0, 0, W, H), Color(0.55, 0.6, 0.68, 0.12))
			for p in _parts:
				draw_rect(Rect2(p[0], p[1], 2, 2), Color(0.93, 0.96, 1.0, 0.9))
				draw_line(Vector2(p[0] + 1, p[1] - 4), Vector2(p[0] + 1, p[1]), Color(0.93, 0.96, 1.0, 0.3), 1.0)
		"wind":
			for i in _parts.size():
				var p: Array = _parts[i]
				if i % 3 == 0:
					# 落叶：小小的一片，转着飞。
					var leaf := Color(0.78, 0.55, 0.22, 0.85) if i % 2 == 0 else Color(0.55, 0.68, 0.28, 0.85)
					var w := 2.0 + absf(sin(_t * 6.0 + i)) * 2.0
					draw_rect(Rect2(p[0], p[1], w, 2), leaf)
				else:
					draw_line(Vector2(p[0], p[1]), Vector2(p[0] - 14.0 - 14.0 * p[3], p[1]), Color(1, 1, 1, 0.22), 1.0)


## 贴图版天气：底色压暗照旧，粒子换成贴图。
func _draw_art() -> void:
	match weather:
		"rain", "storm":
			var storm := weather == "storm"
			draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.06, 0.14, 0.26) if storm else Color(0.08, 0.12, 0.22, 0.13))
			for p in _parts:
				_sprite("rain_%d" % (1 + int(p[3] * 4.0) % 4), Vector2(p[0], p[1]), (30.0 if storm else 24.0) + 12.0 * p[2], 0.5 if storm else 0.42)
			for drop in _splash:
				_sprite("splash_%d" % (1 + mini(3, int(drop[2] / 0.32 * 4.0))), Vector2(drop[0], drop[1]), 14.0, 0.7)
			if storm:
				_draw_flash()
				_draw_bolt()
		"snow":
			draw_rect(Rect2(0, 0, W, H), Color(0.9, 0.94, 1.0, 0.07))
			for i in _parts.size():
				var p: Array = _parts[i]
				_sprite("snow_%d" % (1 + i % 5), Vector2(p[0], p[1]), 4.0 + 6.0 * p[2], 0.9, _t * (0.4 + p[3]) + i)
		"hail":
			draw_rect(Rect2(0, 0, W, H), Color(0.55, 0.6, 0.68, 0.12))
			for i in _parts.size():
				var p: Array = _parts[i]
				_sprite("hail_%d" % (1 + i % 3), Vector2(p[0], p[1]), 3.5 + 3.0 * p[2], 0.95)
		"wind":
			for i in _parts.size():
				var p: Array = _parts[i]
				if i % 3 == 0:
					_wind_leaf(i % 6, Vector2(p[0], p[1]), 7.0 + 3.0 * p[2], _t * (2.0 + 3.0 * p[3]) + i)
				else:
					_sprite("wind_%d" % (1 + i % 4), Vector2(p[0], p[1]), 46.0 + 40.0 * p[3], 0.36)
