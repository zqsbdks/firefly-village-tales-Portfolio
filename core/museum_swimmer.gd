extends RefCounted
## 展柜里一件展品怎么动（2026-11-16，水族馆试点；设计 docs/gameplay/博物馆展区.md 第六节）。
## 只算位置和朝向，不画；地图上的缸和高清特写各用一份（同一个种子，动法一样、尺度不同）。
## 坐标是缸里水面的像素（左上 0,0），length 是这件东西画出来的长度，图都是朝左画的：facing = -1 朝左（原图），1 朝右（水平翻面）。
## 动法：swim 游（左右来回、上下轻摆、转身、偶尔停）、bottom 贴底（大多趴着，隔一阵滑一小段）、crawl 爬（贴底慢挪、身子一伸一缩）、
## hover 悬停（原地漂、慢慢转向）、eel 扭动（慢游，画的时候身子分段波动）、still 不动（以后虫、作物的标本用）。

var motion := "swim"
var size := Vector2(100, 40)
var length := 10.0
var depth := 0.5
var pos := Vector2.ZERO
var facing := -1.0
var turn := 1.0          # 转身进度：1 是转完；0～1 之间横向压扁再展开
var wiggle := 0.0        # 扭动、伸缩的相位
var _rng := RandomNumberGenerator.new()
var _target := 0.0
var _rest := 0.0
var _t := 0.0
var _home := Vector2.ZERO
var _speed := 10.0


func _init(item_id: String, motion_name: String, depth_ratio: float, water_size: Vector2, draw_length: float, seed_extra: int = 0) -> void:
	motion = motion_name
	size = water_size
	length = draw_length
	depth = clampf(depth_ratio, 0.0, 1.0)
	_rng.seed = hash(item_id) + seed_extra
	var margin := length * 0.6
	pos = Vector2(_rng.randf_range(margin, maxf(margin, size.x - margin)), _depth_y())
	_home = pos
	facing = -1.0 if _rng.randf() < 0.5 else 1.0
	_t = _rng.randf() * 10.0
	# 大的慢、小的快（每秒约走自身 0.6～1.4 个身长，暂定）
	_speed = length * _rng.randf_range(0.6, 1.4) * (0.45 if motion in ["eel", "crawl", "bottom"] else 1.0)
	_pick_target()


func _depth_y() -> float:
	var top := length * 0.3
	var bottom := size.y - length * 0.25
	if motion in ["bottom", "crawl"]: return bottom
	return lerpf(top, bottom - length * 0.2, depth)


func _pick_target() -> void:
	var margin := length * 0.55
	var span := size.x - margin * 2.0
	if span <= 1.0:
		_target = size.x * 0.5
		return
	match motion:
		"bottom", "crawl":
			_target = clampf(pos.x + _rng.randf_range(-1.0, 1.0) * length * 1.5, margin, size.x - margin)
		"hover":
			_target = clampf(_home.x + _rng.randf_range(-1.0, 1.0) * length, margin, size.x - margin)
		_:
			_target = margin + _rng.randf() * span


func _rest_time() -> float:
	match motion:
		"bottom": return _rng.randf_range(3.0, 8.0)
		"crawl": return _rng.randf_range(1.5, 4.0)
		"hover": return _rng.randf_range(1.5, 3.5)
		"still": return 999.0
	return _rng.randf_range(0.8, 2.0) if _rng.randf() < 0.3 else 0.0


func step(dt: float) -> void:
	_t += dt
	wiggle += dt * (6.0 if motion == "eel" else 2.5)
	if turn < 1.0: turn = minf(1.0, turn + dt / 0.35)
	if motion == "still": return
	if _rest > 0.0:
		_rest -= dt
		_bob(dt, 0.4)
		return
	var dx := _target - pos.x
	var want := signf(dx) if absf(dx) > 0.5 else facing
	if want != facing and turn >= 1.0:
		facing = want
		turn = 0.0
	if turn < 0.5: return     # 转身的前半段原地掉头
	var sp := _speed * (0.35 if motion == "hover" else 1.0)
	var move := minf(absf(dx), sp * dt)
	pos.x += signf(dx) * move
	_bob(dt, 1.0)
	if absf(_target - pos.x) <= 0.5:
		_rest = _rest_time()
		_pick_target()


func _bob(_dt: float, amount: float) -> void:
	var base := _depth_y()
	if motion in ["bottom", "crawl"]:
		pos.y = base
		return
	var amp := minf(length * 0.18, size.y * 0.06) * amount
	pos.y = clampf(base + sin(_t * 1.3) * amp + sin(_t * 0.37 + 1.0) * amp * 0.8, length * 0.25, size.y - length * 0.2)


## 停一会儿（特写里被点中看卡片时，让它别游走）。
func hold(t: float) -> void:
	_rest = maxf(_rest, t)


## 画的时候横向缩放（含翻面和转身压扁）：-1/1 之间。
func x_scale() -> float:
	var squash := absf(cos(turn * PI)) if turn < 1.0 else 1.0
	var dir := facing if turn >= 0.5 else -facing
	return -dir * maxf(squash, 0.08)   # 原图朝左：朝左时 x 缩放为 +1


## 伸缩、扭动带来的纵向缩放（爬的章鱼一伸一缩）。
func y_scale() -> float:
	return 1.0 + (sin(wiggle) * 0.06 if motion == "crawl" else 0.0)


## 扭动：鳗类身子分段时每段的上下错位（第 i 段，0～1）。
func eel_offset(along: float) -> float:
	if motion != "eel": return 0.0
	return sin(wiggle - along * TAU) * length * 0.018 * along
