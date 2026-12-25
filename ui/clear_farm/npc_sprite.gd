extends Node2D
## 村民地图精灵（2026-11-08）：assets/characters/<编号>/walk.png、run.png（tools/art/characters/slice_characters.gd 切出），
## 4×4 格，每格 96×128 源像素（世界里 24×32，1080p 下一比一），行依次朝下、朝上、朝左、朝右，脚底在格子底部往上 2 像素。
## farm.gd 每 0.25 秒按日程改 position；这里按位置变化定朝向、播帧，并把跳变补成连续走动（只改画的位置，不改 position）。
## 日程标了赶路（runtime/villagers.gd 的 running，farm.gd 每次刷新时传进来）就播跑步图；还没有美术的村民画色块占位。

const CELL := Vector2(96, 128)
const PIXEL := 0.25  ## 源像素 → 世界单位
const FOOT := 2.0
const TICK := 0.25  ## farm.gd 刷新村民位置的间隔
const FPS := 8.0
const POSE_CELL := Vector2(128, 160)  ## 剧情动作表 poses.png 每格（世界里 32×40），排法见 slice_characters.gd
const CharacterArt = preload("res://ui/clear_farm/character_art.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Layers = preload("res://ui/clear_farm/seat_layers.gd")
const Seats = preload("res://runtime/seats.gd")
const CharacterHeights = preload("res://runtime/character_heights.gd")

var running := false
## 摆剧情动作表里的第几个动作（0～15，-1 不摆）；过场用，摆着时不播走路帧。
var pose := -1:
	set(value):
		if pose != value:
			pose = value
			queue_redraw()
var _poses: Texture2D
## 2026-11-22 补画的通用动作 poses2.png（4×3，每格同 poses.png；只给对照表里用到的人画了）：pose 16 起是这张的格，
## 16 捧、17 举到眼前、18 写字、19 站着干活、20 扫地、21 抹眼泪；24 推车，按朝向取第 8～11 格（朝下、朝上、朝左、朝右）。
const POSES2_BASE := 16
const POSE_CART := 24
var _poses2: Texture2D
var _poses2_has := {}
## 循环的专属动作（art_work/villager_poses_20261122/props_extra.json）：编号 → [起始格, 帧数]，摆起始格时按 PROP_FPS 轮播。
const PROP_LOOPS := {"katagiri_gaku": [1, 4], "morita_maho": [2, 4]}
const PROP_FPS := 6.0
var _prop_loop: Array = []
var _prop_time := 0.0
## farm 给：日程活动配的动作（扫地、写字、站着干活，规则 config/villager_work_poses.json），pose 编号同上；
## 站定、没演过场、没坐没泡、没在闲聊手势、没背对镜头时才画，这人没画这格照旧站着。
var work_pose := -1:
	set(value):
		if work_pose != value:
			work_pose = value
			queue_redraw()
## 闲聊独占这段短计时，不写过场使用的 pose、prop 或 flip。
var _chat_cell := -1
var _chat_flip := false
var _chat_left := 0.0
var _chat_seconds := 0.0
var _chat_bounce := false

func start_chat_gesture(rule: Dictionary, seconds: float, direction: String) -> void:
	end_chat_gesture()
	if pose >= 0 or prop >= 0 or _poses == null or _walk == null or _lag != Vector2.ZERO: return
	if stance not in ["", "sit", "kneel"] or (_held != "" and _held != stance): return
	var side := direction in ["left", "right"] and rule.has("side")
	var cell := int(rule.get("side" if side else "front", -1))
	var src := Rect2i(_chat_region(cell))
	if cell < 0 or cell >= 16 or not Rect2i(Vector2i.ZERO, Vector2i(_poses.get_size())).encloses(src): return
	if not (Layers.metrics([_poses], src).bounds as Rect2i).has_area(): return
	_chat_left = maxf(0, seconds)
	_chat_seconds = _chat_left
	var seated := stance != "" or seat_bound or _reading_now()
	_chat_cell = cell if not seated and direction != "up" and _walk == _walk_spring and cell != 8 else -1
	_chat_flip = side and direction == "left"
	_chat_bounce = not seated and _wade <= 0.0 and rule.get("motion") == "bounce"
	queue_redraw()

func end_chat_gesture() -> void:
	if _chat_left <= 0.0: return
	_chat_left = 0.0
	_chat_cell = -1
	queue_redraw()

func _chat_region(cell: int) -> Rect2:
	return Rect2(Vector2(cell % 4, cell / 4) * POSE_CELL, POSE_CELL)

## 开口时只动一下，收势后还保持手势，直到本轮动作结束。
func _chat_pulse() -> float:
	if _chat_left <= 0.0 or UiMotion.reduced or pose >= 0 or prop >= 0: return 0.0
	var phase := minf((_chat_seconds - _chat_left) / 0.48, 1.0)
	return pow(sin(phase * PI), 2)

## 站着时显示的这一格。人物和描边共用同一套脚底、镜像和缩放。
func _chat_part() -> Array:
	if _chat_left <= 0.0 or pose >= 0 or prop >= 0 or stance != "" or _held != "" or _reading_now(): return []
	var tex := _poses if _chat_cell >= 0 else _walk
	var src := _chat_region(_chat_cell) if _chat_cell >= 0 else Rect2(Vector2(0, _row) * CELL, CELL)
	# 当前两张表的基准站姿都约 116 源像素高，沿用走路图的 PIXEL 和 body_k。
	var size := src.size * PIXEL
	var at := Vector2(0, -1.5 * _chat_pulse() if _chat_bounce else 0.0)
	var xf := Transform2D(0, Vector2(-1 if _chat_cell >= 0 and _chat_flip else 1, 1), 0, at)
	var dest := Rect2(Vector2(-size.x * 0.5, FOOT * PIXEL - size.y), size)
	if _wade > 0.0:
		# 栈桥等沿用地图已有的水位：说话时水面仍遮住腿，描边也取同一截。
		dest.position.y += WADE_DEPTH * _wade
		dest.size.y = -dest.position.y
		src.size.y = dest.size.y / PIXEL
	return [tex, xf, dest, src]
const PROP_CELL := Vector2(192, 192)  ## 专属道具动作 props.png 每格（世界里 48×48），一排，顺序见 slice_characters.gd 的 PROPS
## 摆专属道具动作的第几格（-1 不摆，比 pose 优先）；过场用（2026-11-08）。
var prop := -1:
	set(value):
		if prop != value:
			prop = value
			queue_redraw()
## 朝右画的几格动作（伸手、击掌、前倾）在对方站在左边时左右翻过来。
var flip := false:
	set(value):
		if flip != value:
			flip = value
			queue_redraw()
var _props: Texture2D
## 一楼门厅的日程点在长椅前。只把画面向后移到长椅座面，保留日程点和交互位置。
const MUSEUM_READING_OFFSET := Vector2(0, -13.0)
var museum_reading := false:
	set(value):
		if museum_reading == value: return
		museum_reading = value
		_reading_time = 0.0
		queue_redraw()
var _reading_sheet: Texture2D
var _reading_time := 0.0
## 姿势（villagers.gd 的 stance_of）：sit 坐、soak 泡温泉。2026-11-15 起有姿势图画姿势图，2026-11-16 起带坐下、起身、下水、出水的过程（_draw_posing），
## 没有的才照 11-12 的便宜画法（下沉、截掉腿；泡汤只露上半身）。
var stance := "":
	set(value):
		if stance != value:
			stance = value
			queue_redraw()
const SIT_SINK := 6.0   ## 坐着往下沉多少世界单位（截掉的腿也这么长）
const SOAK_SHOW := 22.0 ## 泡汤时画走路图从格子顶往下多高（头、肩、胸）
var color := Color.WHITE
var title := ""
var font: Font
var near := false:
	set(value):
		if near != value:
			near = value
			queue_redraw()
var _walk: Texture2D
var _run: Texture2D
## 季节（spring/summer/autumn/winter）：有 walk_<季>.png、run_<季>.png 就换上（2026-11-08 四季服装），没有的用春装。
var season := "spring":
	set(value):
		if season != value:
			season = value
			_load_season()
## 今天穿的版本（character_art.gd 的 version()，2026-11-09）：节日当天是 yukata/newyear/hyakki，有 walk_<版本>.png 就换上，
## 没有退回季节版；空字符串只看季节。
var outfit := "":
	set(value):
		if outfit != value:
			outfit = value
			_load_season()
var _dir := ""
## 这套衣服（outfit）的走路图有没有换上：有 walk_<outfit>.png 才算（节日装、浴巾）。
func has_outfit_art() -> bool:
	return outfit != "" and _walk != null and str(_walk.resource_path).ends_with("walk_%s.png" % outfit)
## 从 from 这个位置出现、走着追上现在的位置（村民换好衣服从更衣室那道门出来：藏的那一小会儿里人已经往前走了，
## 不能在离门一格多的地方凭空冒出来）。追的时候走快一些，追上了照常。
var _catch_up := false
func appear_from(from: Vector2) -> void:
	_last = position
	_lag = from - position
	_speed = maxf(_speed, 32.0)
	_catch_up = _lag.length() > 0.2
	_wade = 0.0  # 门口不是水里：别带着池里的水波纹出来
	_wade_to = 0.0
	_wade_asked = Vector2.INF
	if _catch_up and _held == "": _row = (0 if _lag.y < 0 else 1) if absf(_lag.y) > absf(_lag.x) else (2 if _lag.x > 0 else 3)
	queue_redraw()
## farm 给：不演坐下、下水的过程，直接摆好（浴巾走路图没到之前，泡汤的村民直接出现在池里，不演穿着衣服往下蹲）
var instant_pose := false
## 站着不动时朝哪边（节日站位给的，2026-11-09）：down 朝镜头、up 背对、left、right；空字符串照走路最后的方向。
var face := "":
	set(value):
		if face == value: return
		face = value
		if value in FACE_ROWS and _lag == Vector2.ZERO:
			_row = FACE_ROWS[value]
			queue_redraw()
const FACE_ROWS := {"down": 0, "up": 1, "left": 2, "right": 3}
var _walk_spring: Texture2D
var _run_spring: Texture2D
var _row := 0
var _frame := 0.0
var _last := Vector2.INF
var _lag := Vector2.ZERO
var _speed := 0.0


func setup(id: String, npc_color: Color, npc_title: String, ui_font: Font) -> void:
	color = npc_color
	title = npc_title
	font = ui_font
	var dir := "res://assets/characters/%s/" % id.trim_prefix("npc.")
	if ResourceLoader.exists(dir + "walk.png"):
		_walk = load(dir + "walk.png")
	if ResourceLoader.exists(dir + "run.png"):
		_run = load(dir + "run.png")
	if ResourceLoader.exists(dir + "poses.png"):
		_poses = load(dir + "poses.png")
	if ResourceLoader.exists(dir + "props.png"):
		_props = load(dir + "props.png")
	if ResourceLoader.exists(dir + "poses2.png"):
		_poses2 = load(dir + "poses2.png")
	_prop_loop = PROP_LOOPS.get(id.trim_prefix("npc."), [])
	if ResourceLoader.exists(dir + "museum_read.png"):
		_reading_sheet = load(dir + "museum_read.png")
	if ResourceLoader.exists(dir + "pose.png"):
		_pose_sheet = load(dir + "pose.png")
		_pose_anchors = _anchors_of(id.trim_prefix("npc."))
		body_k = CharacterHeights.body_scale(id)
	if ResourceLoader.exists(dir + "chair.png"):
		_sit_sheet = load(dir + "chair.png")
		_sit_anchors = chair_anchors_of(id.trim_prefix("npc."))
	if ResourceLoader.exists(dir + "lie.png"):
		_lie_sheet = load(dir + "lie.png")
		_lie_anchors = _anchors_of(id.trim_prefix("npc."), LIE_ANCHORS)
	_dir = dir
	_walk_spring = _walk
	_run_spring = _run
	_load_season()


func _load_season() -> void:
	if _dir == "":
		return
	# 取图规则和退回顺序在 character_art.gd：节日版 → 季节版（走路、跑步两张都有才换）→ 春装
	var paths := CharacterArt.sprite_paths(_dir, outfit if outfit != "" else season, season, ResourceLoader.exists)
	_walk = _walk_spring if paths[0] == _dir + "walk.png" else load(paths[0])
	_run = _run_spring if paths[1] == _dir + "run.png" else load(paths[1])
	queue_redraw()


## 画的位置比 position 差多少（补间走动时），头顶泡泡跟着画的位置走。
func drawn_offset() -> Vector2:
	if _held == "" or _held == "soak": return _lag
	# 坐着时人画在座位上（左右挪到座位、跟着椅凳收进去）；上下那一截 head_y() 已经算了
	var k := clampf((_pose_amt - TURN_SHARE) / (1.0 - TURN_SHARE), 0.0, 1.0)
	return _lag + (Vector2(seat_shift.x, 0) + chair_offset()) * k


func _process(delta: float) -> void:
	if _chat_left > 0.0:
		if delta >= _chat_left or position != _last or not is_visible_in_tree() or pose >= 0 or prop >= 0:
			end_chat_gesture()
		else:
			_chat_left -= delta
			queue_redraw()
	if _last == Vector2.INF or not is_visible_in_tree():
		_last = position
		_lag = Vector2.ZERO
		_pose_now()
		return
	var step := position - _last
	_last = position
	if step != Vector2.ZERO:
		if step.length() > 48.0:  # 换场景、剧情摆位：直接到位（姿势也不演过程）
			_lag = Vector2.ZERO
			_pose_now()
		else:
			_lag -= step
			_speed = step.length() / TICK
			if _held == "": _row = (0 if step.y > 0 else 1) if absf(step.y) > absf(step.x) else (2 if step.x < 0 else 3)
	# 走进水里（泡汤的点在池子里）：腿没进水里（2026-11-16）。只在走动、或还没沉到位时问 farm 脚下是不是水。
	if water_probe.is_valid() and (_lag != Vector2.ZERO or step != Vector2.ZERO or _wade_asked != position):
		_wade_asked = position if _lag == Vector2.ZERO else Vector2.INF
		_wade_to = 1.0 if water_probe.call(area_id, position + _lag) else 0.0
	if _wade != _wade_to:
		_wade = move_toward(_wade, _wade_to, delta * 3.0)
		queue_redraw()
	# 坐下、起身、下水、出水的过程（2026-11-16 用户：要看到怎么坐上去、怎么下来）：走到点上站定以后才开始坐；
	# 要走了先起身（起身没完 _lag 不往前收，人还在座位上），起身完再走。
	if _pose_ok() and instant_pose:
		_lag = Vector2.ZERO
		if _held != stance or _pose_amt != (1.0 if stance != "" else 0.0): _pose_now()
		if _held != "":
			_idle += delta
			queue_redraw()
			return
	elif _pose_ok():
		var want := stance if stance != "" and _lag == Vector2.ZERO and prop < 0 and pose < 0 else ""
		if want != "" and (_held == "" or _held == want):
			if _held == "":
				if want == "soak": _splash = -float(POSE_IN.soak) * TURN_SHARE  # 转完身、开始往下蹲时水花才起
				_frame = 0.0
				if face in FACE_ROWS: _row = FACE_ROWS[face]  # 先转到该朝的方向（座位朝前、吧台座和教室朝里）再坐
				elif want == "soak" and int(_pose_slot("soak")[0]) == 6: _row = 0  # 泡汤图只有朝前的：下水前先转过来朝前
				_pose_row = _row
			_held = want
			_pose_amt = minf(1.0, _pose_amt + delta / float(POSE_IN.get(want, 0.7)))
		elif _held != "":
			if _held == "soak" and _pose_amt >= 1.0: _splash = 0.0  # 开始出水
			_pose_amt = maxf(0.0, _pose_amt - delta / float(POSE_OUT.get(_held, 0.6)))
			if _pose_amt <= 0.0:
				_held = ""
				if _lag != Vector2.ZERO: _row = (0 if _lag.y < 0 else 1) if absf(_lag.y) > absf(_lag.x) else (2 if _lag.x > 0 else 3)
		_idle = _idle + delta if _pose_amt >= 1.0 else 0.0
		if _splash < SPLASH_FRAME * 4.0: _splash += delta
		if _held != "":
			queue_redraw()
			return
	elif stance == "soak": queue_redraw()  # 热气一直往上飘
	if _reading_now():
		var previous := _reading_frame()
		_reading_time = fposmod(_reading_time + delta, 7.0)
		if _reading_frame() != previous: queue_redraw()
	if _looping():
		var previous := _prop_shown()
		_prop_time += delta
		if _prop_shown() != previous: queue_redraw()
	else:
		_prop_time = 0.0
	if _lag == Vector2.ZERO and _frame == 0.0:
		return
	if _lag.length() > 0.2:
		_lag = _lag.move_toward(Vector2.ZERO, maxf(_speed, 16.0) * (1.6 if _catch_up else 1.0) * delta)
		_frame = fmod(_frame + delta * FPS, 4.0)
		if _catch_up and _lag.length() <= maxf(_speed, 16.0) * TICK: _catch_up = false
	else:
		_catch_up = false
		_lag = Vector2.ZERO
		_frame = 0.0
		if face in FACE_ROWS: _row = FACE_ROWS[face]  # 走到了就转回该朝的方向
	queue_redraw()


## 画一格动作图：脚底贴格子底往上 2 像素；flip 时以脚底中点左右翻。
## s：以脚底为基准的缩放（剧情动作表里的人画得比走路图大，按 story_scale 缩回来）。
func _draw_cell(tex: Texture2D, src: Rect2, size: Vector2, s: float = 1.0) -> void:
	if flip:
		_xf(Vector2(_lag.x, 0), 0, Vector2(-1, 1))
	var origin := Vector2(0.0 if flip else _lag.x, _lag.y)
	draw_texture_rect_region(tex, Rect2(origin + Vector2(-size.x * s * 0.5, (FOOT * PIXEL - size.y) * s), size * s), src)
	if flip:
		_xf(Vector2.ZERO)


## pose 16 起在 poses2.png 里的哪一格；推车按现在朝向取四向那一格。
func _pose2_region(p: int) -> Rect2:
	var cell := 8 + _row if p == POSE_CART else p - POSES2_BASE
	return Rect2(Vector2(cell % 4, cell / 4) * POSE_CELL, POSE_CELL)


## 这人的 poses2.png 有没有画这格（没画的格是空的；每格量一次）。
func has_pose2(p: int) -> bool:
	if _poses2 == null or p < POSES2_BASE: return false
	var key := p if p != POSE_CART else POSE_CART + _row
	if not _poses2_has.has(key):
		var src := Rect2i(_pose2_region(p))
		_poses2_has[key] = Rect2i(Vector2i.ZERO, Vector2i(_poses2.get_size())).encloses(src) and (Layers.metrics([_poses2], src).bounds as Rect2i).has_area()
	return _poses2_has[key]


func _work_now() -> bool:
	return work_pose >= POSES2_BASE and work_pose != POSE_CART and _lag == Vector2.ZERO and _frame == 0.0 and pose < 0 and prop < 0 and stance == "" and _held == "" and _chat_left <= 0.0 and _wade <= 0.0 and _row != 1 and has_pose2(work_pose)


func _looping() -> bool:
	return not _prop_loop.is_empty() and prop == int(_prop_loop[0]) and not UiMotion.reduced and is_visible_in_tree()


## 专属动作这一刻画哪格：循环的按时间轮播，其余就是 prop。
func _prop_shown() -> int:
	if not _looping(): return prop
	return int(_prop_loop[0]) + int(_prop_time * PROP_FPS) % int(_prop_loop[1])


func _reading_now() -> bool:
	return museum_reading and _reading_sheet != null and _lag == Vector2.ZERO and prop < 0 and pose < 0 and _held == ""


func _reading_frame() -> int:
	return int(not UiMotion.reduced and _reading_time >= 6.6)


func _reading_rect() -> Rect2:
	var size := CELL * PIXEL
	return Rect2(MUSEUM_READING_OFFSET + Vector2(-size.x * 0.5, FOOT * PIXEL - size.y), size)


func _reading_region() -> Rect2:
	return Rect2(Vector2(_reading_frame() * CELL.x, 0), CELL)


## 人仍在日程站点。独立的坐姿绘制节点按座面排序，避免北侧站点让课桌盖住人。
var _seat_body: Node2D
var _seat_part := []


func seat_sort_y() -> float:
	return float(layer_seat.sort) + chair_offset().y


func _draw_seat_body() -> void:
	if _seat_part.is_empty(): return
	var xf: Transform2D = _seat_part[1]
	_seat_body.draw_set_transform_matrix(xf.translated(-_seat_body.position))
	_seat_body.draw_texture_rect_region(_seat_part[0], _seat_part[2], _seat_part[3])


func _draw() -> void:
	_base = body_xf()
	draw_set_transform_matrix(_base)
	var tex := _run if _run != null and running and _lag != Vector2.ZERO else _walk
	_seat_part = layer_part()
	if not _seat_part.is_empty():
		if _seat_body == null:
			y_sort_enabled = true
			_seat_body = Node2D.new()
			_seat_body.draw.connect(_draw_seat_body)
			add_child(_seat_body)
		_seat_body.position.y = seat_sort_y() - position.y
		_seat_body.show()
		_seat_body.queue_redraw()
		_draw_name(tex)
		return
	if _seat_body != null: _seat_body.hide()
	if _held != "" and tex != null:
		_draw_posing(tex)
		_draw_name(tex)
		return
	if _reading_now():
		draw_texture_rect_region(_reading_sheet, _reading_rect(), _reading_region())
		_draw_name(tex)
		return
	var posed := stance != "" and _lag == Vector2.ZERO and prop < 0 and pose < 0 and tex != null and not _pose_ok()
	if not (posed and stance == "soak") and _wade <= 0.0:
		_xf(_lag + Vector2(1, -1), 0, Vector2(1, 0.32))
		draw_circle(Vector2.ZERO, 7, Color(0.19, 0.23, 0.10, 0.27))
		_xf(Vector2.ZERO)
	if posed:
		_draw_stance(tex)
		_draw_name(tex)
		return
	if prop >= 0 and _props != null and prop < int(_props.get_width() / PROP_CELL.x):
		_draw_cell(_props, Rect2(Vector2(_prop_shown() * PROP_CELL.x, 0), PROP_CELL), PROP_CELL * PIXEL)
	elif pose >= POSES2_BASE and has_pose2(pose):
		_draw_cell(_poses2, _pose2_region(pose), POSE_CELL * PIXEL, _story_scale())
	elif pose >= 0 and pose < POSES2_BASE and _poses != null:
		_draw_cell(_poses, Rect2(Vector2(pose % 4, pose / 4) * POSE_CELL, POSE_CELL), POSE_CELL * PIXEL, _story_scale())
	elif _chat_left > 0.0 and pose < 0 and prop < 0 and stance == "" and _held == "":
		var part := _chat_part()
		_xf_m(part[1])
		draw_texture_rect_region(part[0], part[2], part[3])
		_xf(Vector2.ZERO)
		if _wade > 0.0: _draw_wake(_lag, _wade)
	elif _work_now():
		_draw_cell(_poses2, _pose2_region(work_pose), POSE_CELL * PIXEL, _story_scale())
	elif tex != null and _wade > 0.0:
		# 在水里走：身子往下沉 WADE_DEPTH、水面以下不画，脚边一圈水纹
		var k := sheet_scale(tex)
		var size := CELL * PIXEL * k
		var d := WADE_DEPTH * _wade
		var shown := size.y - FOOT * PIXEL * k - d
		var src := Rect2(Vector2(floorf(_frame), _row) * CELL, Vector2(CELL.x, shown / PIXEL / k))
		draw_texture_rect_region(tex, Rect2(_lag + Vector2(-size.x * 0.5, FOOT * PIXEL * k - size.y + d), Vector2(size.x, shown)), src)
		_draw_wake(_lag, _wade)
	elif tex != null:
		var k := sheet_scale(tex)
		var size := CELL * PIXEL * k
		var src := Rect2(Vector2(floorf(_frame), _row) * CELL, CELL)
		draw_texture_rect_region(tex, Rect2(_lag + Vector2(-size.x * 0.5, (FOOT * PIXEL) * k - size.y), size), src)
	else:
		draw_rect(Rect2(-5, -17, 10, 13), color)
		draw_rect(Rect2(-4, -4, 3, 4), Color("4a3524"))
		draw_rect(Rect2(1, -4, 3, 4), Color("4a3524"))
		draw_circle(Vector2(0, -21), 4.5, Color("f1c9a0"))
		draw_rect(Rect2(-5, -17, 10, 13), Color("4a3524"), false, 1)
	_draw_name(tex)


## 2026-11-13 用户：人物头顶不显示名字（开场和平时都去掉），名字只在对话框的名牌里出现。
const SHOW_NAME := false
func _draw_name(tex: Texture2D) -> void:
	if SHOW_NAME and near and font != null:
		var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x
		draw_string(font, _lag + Vector2(-width / 2, -34 if tex != null else -28), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color("fff2cc"))


## 正式姿势图（2026-11-15 美术画好 56 位村民的春装 assets/characters/<编号>/pose.png：768×128，8 格每格 96×128，
## 依次 0 坐椅子朝下、1 坐椅子朝上、2 坐椅子侧面、3 躺着、4 跪坐朝下、5 跪坐朝上、6 泡汤、7 空；对位点在 assets/characters/pose_anchors.json，
## 同主角 prop.gd 的 _draw_seated）。坐：脚底线 feet 对着村民站的那一点（脚落地）；侧坐按 faces 记的方向，另一边左右翻；
## 泡汤：水面线 water 对着脚底往上 1（同原来的水面），水波纹、热气照旧程序画（还没有图）；未成年没有泡汤格，坐在池边泡脚用坐椅子朝下那格。
const POSE_SLOT_CELL := Vector2(96, 128)
var _pose_sheet: Texture2D
var _pose_anchors := {}
## “坐椅子”的姿势图（2026-11-16 用户：餐馆的人像蹲在椅子上——pose.png 的坐姿是坐地上、膝盖抱起的矮坐姿）：
## 美术交的 assets/characters/<编号>/chair.png（docs/art/坐椅子姿势_20261116.md）：3 格每格 96×128，0 朝下坐正面、1 朝上坐背面、2 侧面，
## 和走路图同尺寸、同一个脚底基准；对位点 chair_anchors.json 每人一份、三格共用：seat [48, 屁股底边行]、feet 脚底行、side_faces 侧面脸朝哪边
## （里面的 scale 是切图用的比例，图已经和走路图同尺寸，程序按 1 画）。读进来转成 pose_anchors.json 那样三格各一份（chair_anchors_of）。
## 家具上的四向坐姿与床边过渡共用这张图。
const CHAIR_ANCHORS := "res://assets/characters/chair_anchors.json"
## chair_anchors.json 里这个人的对位点，转成三格各一份：{chair_down: {seat, feet}, chair_up: …, chair_side: {…, faces}, scale: 1}；没有返回 {}
static func chair_anchors_of(who: String) -> Dictionary:
	var raw: Dictionary = _anchors_of(who, CHAIR_ANCHORS)
	if not raw.has("seat"): return {}
	var one := {"seat": raw.seat, "feet": raw.get("feet", 126)}
	var side := one.duplicate()
	side["faces"] = str(raw.get("side_faces", "right"))
	return {"chair_down": one, "chair_up": one.duplicate(), "chair_side": side, "scale": 1.0}
var _sit_sheet: Texture2D
var _sit_anchors := {}
## 躺床的姿势图（2026-11-16 用户：只有一个头飘在床上，太诡异了）：assets/characters/<编号>/lie.png，两格对齐画（每格 96×128）：
## 第 0 格整个人躺着（被子盖住的身子也画），第 1 格只画露在被子外面的头、肩、手臂。对位点 lie_anchors.json（每人 lie.head [列, 行]，
## 头的正中对到床位，就是枕头；scale 同 pose_anchors.json）。先画第 0 格，床的被子前挡盖在上面，第 1 格再画在被子上面
## （farm 画被子时接着画 over_parts）。只在躺到床位上时用，图不在照旧用 pose.png 第 3 格。
const LIE_ANCHORS := "res://assets/characters/lie_anchors.json"
var _lie_sheet: Texture2D
var _lie_anchors := {}


func _lie_art() -> bool:
	return seat_bound and _lie_sheet != null and not _lie_anchors.is_empty()


## 露在被子外面的那几件（头、肩、手臂）：[[图, 变换, 画在哪, 取图里哪块, 透明度]]，节点自己的坐标；farm 画在被子前挡上面。
func over_parts() -> Array:
	if not layer_seat.is_empty(): return []
	if _held != "lie" or not _lie_art() or _lie_sheet.get_width() < int(POSE_SLOT_CELL.x) * 2: return []
	var k := clampf((_pose_amt - TURN_SHARE) / (1.0 - TURN_SHARE), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	if k < POSE_CUT: return []
	var o := _lag + seat_shift * k
	var g := _pose_slot_geom(o + Vector2(0, -2.5 * (1.0 - k)), 0.0, false)
	if g.is_empty(): return []
	var src: Rect2 = g[2]
	src.position.x += POSE_SLOT_CELL.x
	return [[_lie_sheet, body_xf() * g[0], g[1], src, 1.0]]


var layer_seat := {}


## farm 给：坐的这件座位是哪类（座位表的 pose：chair 坐椅子、floor 坐矮处、lie 躺）
var seat_pose := ""
static var _all_anchors := {}
static func _anchors_of(who: String, path := "res://assets/characters/pose_anchors.json") -> Dictionary:
	if not _all_anchors.has(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_all_anchors[path] = d if d is Dictionary else {}
	return (_all_anchors[path] as Dictionary).get(who, {})


## 现在画不画“坐椅子”的姿势图
func _chair_sit() -> bool:
	return _held == "sit" and seat_bound and seat_pose == "chair" and _sit_sheet != null and not _sit_anchors.is_empty()


## 这一刻用哪张姿势图、哪份对位点
func _sheet() -> Texture2D:
	if _held == "lie" and _lie_art(): return _lie_sheet
	return _sit_sheet if _chair_sit() else _pose_sheet


## 人物整体缩放（2026-11-19 用户：小孩明显比大人小、成人一样高；config/character_heights.json，runtime/character_heights.gd）。
## 画人的所有路径（站、走、跑、坐、躺、剧情动作、泡汤）以脚底为基准乘这个数：站着、走路以节点原点（加走路滞后）为基准，
## 坐卧以座位点为基准（人还坐在座位上）。
var body_k := 1.0
var _base := Transform2D.IDENTITY


func _body_pivot() -> Vector2:
	if _held == "" or _held == "soak": return _lag
	var k := clampf((_pose_amt - TURN_SHARE) / (1.0 - TURN_SHARE), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	return _lag + (seat_shift + chair_offset()) * k


## 以脚底（或座位点）为基准缩 body_k 的变换；body_k 是 1 时就是单位变换
func body_xf() -> Transform2D:
	var nod := _chat_nod()
	if is_equal_approx(body_k, 1.0) and is_equal_approx(nod, 1.0): return Transform2D.IDENTITY
	var p := _body_pivot()
	var sc := Vector2(body_k, body_k * nod)
	return Transform2D(0.0, sc, 0.0, p - p * sc)

func _chat_nod() -> float:
	return 1.0 - 0.055 * _chat_pulse() if not _chat_bounce else 1.0


func _xf(at: Vector2, rot: float = 0.0, sc: Vector2 = Vector2.ONE) -> void:
	draw_set_transform_matrix(_base * Transform2D(rot, sc, 0.0, at))


func _xf_m(m: Transform2D) -> void:
	draw_set_transform_matrix(_base * m)


## 跑步图里的人画得比走路图大（2026-11-19 回退排查：走着走着一跑就大一圈），按 pose_anchors.json 每人的 sheet_scale
## （tools/art/characters/measure_sheet_scale.py 量的，键是图名：run、run_summer……）以脚底为基准缩回走路图大小；走路图返回 1。
func sheet_scale(tex: Texture2D) -> float:
	if tex == null or tex == _walk or tex.resource_path == "": return 1.0
	return clampf(float(_pose_anchors.get("sheet_scale", {}).get(tex.resource_path.get_file().get_basename(), 1.0)), 0.7, 1.35)


func _anch() -> Dictionary:
	if _held == "lie" and _lie_art(): return _lie_anchors
	return _sit_anchors if _chair_sit() else _pose_anchors


## 坐椅子时脚底比屁股低多少（世界单位，按对位点的 feet 和缩放算；没有 feet 返回 -1）：脚该落在地上，高凳落在脚踏上
func feet_drop() -> float:
	var slot := _pose_slot(_held)
	var a: Dictionary = _anch().get(str(slot[1]), {})
	if not (a.has("feet") and a.has("seat")): return -1.0
	return (float(a.feet) - float(a.seat[1])) * PIXEL * _pose_scale()


const POSE_IN := {"sit": 0.75, "kneel": 0.8, "lie": 1.0, "soak": 1.6}   ## 坐下、跪坐、躺下、下水各用几秒（含开头转身）
const POSE_OUT := {"sit": 0.6, "kneel": 0.65, "lie": 0.9, "soak": 1.3}  ## 起身、出水各用几秒
const TURN_SHARE := 0.25  ## 前这么多是站着转身（朝向已换成要坐的方向）
const SOAK_SWAP := 0.72   ## 下水时身子没到这里换成泡汤图
const POSE_CUT := 0.65    ## 坐下、躺下沉到这里直接换成姿势图（起身倒着放）；不交叉淡化
const WADE_DEPTH := 9.0  ## 在水里走时身子没进水里多深（世界单位，到大腿）
## farm 给：问“这张图的这个位置是不是水”（area_id, 位置）→ bool；不给就不管水
var water_probe := Callable()
var area_id := ""
var _wade := 0.0      ## 0 在岸上，1 腿没在水里
var _wade_to := 0.0
var _wade_asked := Vector2.INF
## farm 给：坐到椅凳物件上时，座位的坐点离人站的点多远（会话 _seat_villagers 给的座位），坐下的过程里画的位置挪过去、起身挪回来
var seat_shift := Vector2.ZERO
## 坐在哪个座位物件上（"" 没有）；seat_bound 时坐姿图的屁股点（对位表 seat）对到坐点，不再按脚底线
var seat_id := ""
var seat_bound := false
## 这件椅凳拉出来往哪边（单位向量，Seats.pull_dir；零是长椅这类不动的）
var chair_pull := Vector2.ZERO
var _held := ""       ## 正在画的姿势（起身时 stance 已经空了，这里还记着）
var _pose_amt := 0.0  ## 0 站着，1 坐好、泡好
var _pose_row := 0    ## 坐下时朝哪边（坐着、起身都按这个画）
var _idle := 0.0      ## 坐好、泡好了多久（算小动作）


## 人是不是在水里（泡着、正在下水出水、趟着水走）：farm 据此把人画在池子图上一层。
func in_bath() -> bool:
	return stance == "soak" or _held == "soak" or _wade > 0.0


## 椅凳现在该在哪（离收好的位置多远，farm 每帧拿去挪椅凳那件东西）：人站定转身的那一小段把椅凳拉出来 CHAIR_PULL，
## 坐下的过程里带着人往里收到 CHAIR_TUCK；起身倒着来，人站起来以后推回去。
func chair_offset() -> Vector2:
	if chair_pull == Vector2.ZERO or _held != "sit": return Vector2.ZERO
	if _pose_amt <= TURN_SHARE: return chair_pull * Seats.CHAIR_PULL * (_pose_amt / TURN_SHARE)
	var k := clampf((_pose_amt - TURN_SHARE) / (1.0 - TURN_SHARE), 0.0, 1.0)
	return chair_pull * lerpf(Seats.CHAIR_PULL, Seats.CHAIR_TUCK, k * k * (3.0 - 2.0 * k))


## 还在坐着、或正在坐下起身（farm 在人完全站起来以前不清座位的信息）。
func posing() -> bool:
	return _held != ""


## 剧情动作表（poses.png；专属动作 props.png 没量过、不缩）比走路图大多少（2026-11-16 用户：村长递信那一下人变大一圈）：
## pose_anchors.json 的 story_scale，tools/art/characters/measure_story_pose_scale.py 按头宽量出。
func _story_scale() -> float:
	return clampf(float(_pose_anchors.get("story_scale", 1.0)), 0.6, 1.0)


func _pose_scale() -> float:
	return clampf(float(_anch().get("scale", 1.0)), 0.5, 1.0)


## 头顶在节点原点上方多高（负数，世界单位）：farm 画表情气泡用。站着是走路图的格子顶；坐着、泡汤时按姿势图那一格
## 不透明部分的顶（每格量一次）和缩放算，坐下、起身的过程里在两者之间过渡。
const STAND_TOP := -31.0
var _slot_tops := {}
func head_y() -> float:
	var part := layer_part()
	if not part.is_empty():
		var used: Rect2i = Layers.metrics([part[0]], Rect2i(part[3])).bounds
		var dest: Rect2 = part[2]
		var k: Vector2 = dest.size / (part[3] as Rect2).size
		var bounds: Rect2 = (part[1] as Transform2D) * Rect2(dest.position + Vector2(used.position)*k, Vector2(used.size)*k)
		return bounds.position.y - drawn_offset().y
	var y := _head_y_raw()
	if not is_equal_approx(body_k, 1.0):
		var p := _body_pivot()
		return p.y + (y - p.y) * body_k
	return y


func _head_y_raw() -> float:
	if _reading_now(): return MUSEUM_READING_OFFSET.y - 24.0
	if _held == "" or _sheet() == null: return STAND_TOP
	var slot := _pose_slot(_held)
	var key := int(slot[0]) + (100 if _chair_sit() else 200 if _held == "lie" and _lie_art() else 0)
	if not _slot_tops.has(key):
		var top := 0.0
		var img := _sheet().get_image()
		if img != null and not img.is_empty():
			if img.is_compressed(): img.decompress()
			var used := img.get_region(Rect2i(int(slot[0]) * int(POSE_SLOT_CELL.x), 0, int(POSE_SLOT_CELL.x), int(POSE_SLOT_CELL.y))).get_used_rect()
			top = float(used.position.y)
		_slot_tops[key] = top
	var a: Dictionary = _anch().get(str(slot[1]), {})
	var base := float(a.get("water", a.get("feet", a.get("ground", 126))))
	var line := FOOT * PIXEL - (1.0 if str(slot[1]) == "bath" else 0.0)
	if seat_bound and a.has("seat") and _held == "sit":
		base = float(a.seat[1])
		line = 0.0
	if seat_bound and a.has("head") and _held == "lie":
		base = float(a.head[1])
		line = 0.0
	var seated := line - (base - float(_slot_tops[key])) * PIXEL * _pose_scale()
	var k := clampf((_pose_amt - TURN_SHARE) / (1.0 - TURN_SHARE), 0.0, 1.0)
	return lerpf(STAND_TOP, seated + (seat_shift.y if _held != "soak" else 0.0), k)


## 不演过程，直接摆成现在该有的样子（刚进这张图、换场景、剧情摆位）：该坐的已经坐好，别的站着。
## 切到已占用的新座位时，同步站点与姿势，避免把上一张图的睡姿画在椅子上。
func arrive_seated() -> void:
	_last = position
	_lag = Vector2.ZERO
	_pose_now()


func _pose_now() -> void:
	_held = stance if _pose_ok() and prop < 0 and pose < 0 else ""
	_pose_amt = 1.0 if _held != "" else 0.0
	if _held != "" and face in FACE_ROWS: _row = FACE_ROWS[face]
	elif _held == "soak" and int(_pose_slot("soak")[0]) == 6: _row = 0
	_pose_row = _row
	queue_redraw()


func _pose_ok() -> bool:
	return _pose_sheet != null and not _pose_anchors.is_empty()


## 这个姿势画姿势图的哪一格：[格, 对位点的键]
func _pose_slot(which: String) -> Array:
	match which:
		"soak":
			if (_pose_anchors.get("bath", {}) as Dictionary).has("water"): return [6, "bath"]
		"kneel":
			return [5, "kneel_up"] if _pose_row == 1 else [4, "kneel_down"]
		"lie":
			return [0 if _lie_art() else 3, "lie"]  # 躺床的新图 lie.png 第 0 格；没有用 pose.png 第 3 格
	if _pose_row == 1: return [1, "chair_up"]
	if _pose_row in [2, 3]: return [2, "chair_side"]
	return [0, "chair_down"]


## 画坐下、起身、下水、出水的过程和坐着的小动作（_pose_amt 0 站着 → 1 坐好）。
## 坐、跪、躺：先站着转身，再站姿往下沉、淡出，姿势图从高一点落下、淡入；坐好后呼吸起伏，隔一会儿转头（左右翻一下）或身子歪一歪。
## 泡汤：站姿一截截没进水里（水面以下不画），水面荡开，没到 SOAK_SWAP 换成泡汤图；泡着一沉一浮。出水、起身倒着放。
func _draw_posing(tex: Texture2D) -> void:
	var k := clampf((_pose_amt - TURN_SHARE) / (1.0 - TURN_SHARE), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var o := _lag + ((seat_shift + chair_offset()) * k if _held != "soak" else Vector2.ZERO)
	var size := CELL * PIXEL
	var foot := FOOT * PIXEL
	var src := Rect2(Vector2(0, _pose_row) * CELL, CELL)
	if _held == "soak" and int(_pose_slot("soak")[0]) == 6:  # 未成年没有泡汤格，照坐椅子画（坐在池边泡脚）
		var sink := clampf(k / SOAK_SWAP, 0.0, 1.0)
		var d := lerpf(WADE_DEPTH * _wade, size.y - SOAK_SHOW, sink)  # 从在水里站着的深度往下蹲
		var shown := size.y - 1.0 - d
		_bath_fx("steam", o, foot - 1.0, sink)  # 热气在人后面
		if k < SOAK_SWAP and shown > 0.5:  # 没到 SOAK_SWAP 是站着往下蹲，到了直接换成泡汤图（不交叉淡化）
			var part := Rect2(src.position, Vector2(CELL.x, shown / PIXEL))
			draw_texture_rect_region(tex, Rect2(o + Vector2(-size.x * 0.5, foot - size.y + d), Vector2(size.x, shown)), part)
		if k >= SOAK_SWAP: _draw_pose_slot(o + Vector2(0, sin(_idle * 1.2) * 0.6), 1.0, 0.0, false)
		_bath_fx("ripple", o, foot - 1.0, maxf(sink, _wade))  # 水波纹在人前面
		if _splash < SPLASH_FRAME * 4.0: _bath_fx("splash", o, foot - 1.0, 1.0, int(_splash / SPLASH_FRAME))
		return
	_xf(o + Vector2(1, -1), 0, Vector2(1, 0.32))
	draw_circle(Vector2.ZERO, 7, Color(0.19, 0.23, 0.10, 0.27))
	_xf(Vector2.ZERO)
	# 站姿先往下沉，沉到 POSE_CUT 直接换成坐姿（不交叉淡化：两张图叠着半透明像重影、两顶帽子，主管 11-16），坐姿再落到位
	if k < POSE_CUT:
		draw_texture_rect_region(tex, Rect2(o + Vector2(-size.x * 0.5, foot - size.y + SIT_SINK * k), size), src)
	else:
		var idle := _sit_idle()
		_draw_pose_slot(o + Vector2(0, -2.5 * (1.0 - k) + float(idle[0])), 1.0, float(idle[1]), bool(idle[2]))


## 坐好后的小动作：呼吸起伏；每 7 秒里有 1.2 秒转头（正面、背面左右翻一下）或歪一歪身子（侧坐）。返回 [上下起伏, 歪多少, 翻不翻]。
func _sit_idle() -> Array:
	var breath := sin(_idle * 1.8) * 0.3 if _pose_amt >= 1.0 else 0.0
	var cycle := fmod(_idle + float(get_instance_id() % 5), 7.0)
	var glance := _pose_amt >= 1.0 and cycle > 4.0 and cycle < 5.2
	var side: bool = int(_pose_slot(_held)[0]) == 2
	var lean := 0.05 * sin((cycle - 4.0) / 1.2 * PI) if glance and side else 0.0
	return [breath, lean, glance and not side]


## 这一刻画的人物图（描边用，ui/components/outline_ring.gd）：每件 [图, 变换, 画在哪, 取图里哪块]。
## 坐着、泡汤时人画在座位上、池里，用的是姿势图那一格，和走路图的位置、形状都不一样——描边要跟着它，
## 不然人坐到凳子上以后，描边还按站姿留在他原来站的那一格，旁边多出一块浅色人形（2026-11-16）。
## 没在姿势里返回空数组，描边组件照走路图算。
func outline_parts() -> Array:
	var layered := layer_part()
	if not layered.is_empty(): return [layered]
	var out := _outline_parts_raw()
	if is_equal_approx(body_k, 1.0) and _chat_left <= 0.0: return out
	var b := body_xf()
	for part in out: part[1] = b * (part[1] as Transform2D)
	return out


func _outline_parts_raw() -> Array:
	if _reading_now():
		return [[_reading_sheet, Transform2D.IDENTITY, _reading_rect(), _reading_region()]]
	var chat := _chat_part()
	if not chat.is_empty(): return [chat]
	if _held == "" or _walk == null or _pose_sheet == null: return []
	var k := clampf((_pose_amt - TURN_SHARE) / (1.0 - TURN_SHARE), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var o := _lag + ((seat_shift + chair_offset()) * k if _held != "soak" else Vector2.ZERO)
	var size := CELL * PIXEL
	var foot := FOOT * PIXEL
	var stand_src := Rect2(Vector2(0, _pose_row) * CELL, CELL)
	if _held == "soak" and int(_pose_slot("soak")[0]) == 6:
		if k >= SOAK_SWAP: return [[_pose_sheet] + _pose_slot_geom(o + Vector2(0, sin(_idle * 1.2) * 0.6), 0.0, false)]
		var d := lerpf(WADE_DEPTH * _wade, size.y - SOAK_SHOW, clampf(k / SOAK_SWAP, 0.0, 1.0))
		var shown := size.y - 1.0 - d
		if shown <= 0.5: return []
		return [[_walk, Transform2D.IDENTITY, Rect2(o + Vector2(-size.x * 0.5, foot - size.y + d), Vector2(size.x, shown)), Rect2(stand_src.position, Vector2(CELL.x, shown / PIXEL))]]
	if k < POSE_CUT:
		return [[_walk, Transform2D.IDENTITY, Rect2(o + Vector2(-size.x * 0.5, foot - size.y + SIT_SINK * k), size), stand_src]]
	var idle := _sit_idle()
	return [[_sheet()] + _pose_slot_geom(o + Vector2(0, -2.5 * (1.0 - k) + float(idle[0])), float(idle[1]), bool(idle[2]))]


## 世界坐标算好后只转回节点坐标一次。走到床边、拉椅、坐下和起身仍走原计时器。
func layer_for(seat: Dictionary) -> Dictionary:
	if seat.get("pose") in ["chair","floor"] and (_sit_sheet == null or _sit_anchors.is_empty()): return {}
	return Layers.bind(seat, _dir.trim_suffix("/").get_file())


func layer_part() -> Array:
	if layer_seat.is_empty() or not seat_bound or _held not in ["sit", "kneel", "lie"]: return []
	var tex := _pose_sheet
	var g := []
	var off := chair_offset() - position
	if _held == "lie":
		if _pose_amt < 0.35 and _walk != null:
			var cell := Rect2(Vector2(0, _pose_row)*CELL, CELL)
			return [_walk, body_xf(), Rect2(_lag + Vector2(-12, -31.5), CELL*PIXEL), cell]
		if _pose_amt < 0.60 and _sit_sheet != null and not _sit_anchors.is_empty():
			# 人刚到原定的床边：单独画人的侧坐格，朝向枕头。
			var look_left := position.x > (layer_seat.point as Vector2).x
			var direction := "left" if look_left else "right"
			tex = _sit_sheet
			g = _chair_geometry({"point": position + Vector2(0, -3)}, direction)
		else:
			g = Layers.sleeping(layer_seat, [tex], body_k)
			off -= (layer_seat.axis as Vector2) * 2.0 * (1.0 - smoothstep(0.60,0.85,_pose_amt))
	else:
		var k := smoothstep(TURN_SHARE, 1.0, _pose_amt)
		if k < POSE_CUT: return []
		var direction := str(Seats.DIRS[_pose_row])
		tex = _sit_sheet
		g = _chair_geometry(layer_seat, direction)
		if not g.is_empty() and _chat_left > 0.0:
			g[0] = (g[0] as Transform2D).scaled_local(Vector2(1, _chat_nod()))
		off += (position + _lag - (layer_seat.point as Vector2)) * (1.0-k)
	if g.is_empty(): return []
	g[0] = (g[0] as Transform2D).translated(off)
	return [tex] + g


func _chair_geometry(layer: Dictionary, direction: String) -> Array:
	var slot := mini(int(FACE_ROWS[direction]), 2)
	var anchor: Dictionary = _sit_anchors[["chair_down", "chair_up", "chair_side"][slot]]
	var hip := Vector2(anchor.seat[0], anchor.seat[1])
	var flip_side := slot == 2 and direction != str(anchor.faces)
	return Layers.seated(layer, direction, [_sit_sheet], Rect2i(slot * 96, 0, 96, 128), hip, PIXEL * body_k, flip_side, true, seat_pose == "floor")


func _draw_pose_slot(o: Vector2, alpha: float, lean: float, turn: bool) -> void:
	var g := _pose_slot_geom(o, lean, turn)
	if g.is_empty(): return
	_xf_m(g[0])
	draw_texture_rect_region(_sheet(), g[1], g[2], Color(1, 1, 1, alpha))
	_xf(Vector2.ZERO)


## 姿势图那一格画在哪：[变换, 画在哪, 取图里哪块]；没有对位点返回空数组。
func _pose_slot_geom(o: Vector2, lean: float, turn: bool) -> Array:
	var slot := _pose_slot(_held)
	var a: Dictionary = _anch().get(str(slot[1]), {})
	if a.is_empty(): return []
	var foot := FOOT * PIXEL
	var at := Vector2(48, float(a.get("feet", a.get("ground", 126))))
	var line := foot
	if seat_bound and a.has("seat") and _held == "sit":
		# 坐在椅凳物件上：屁股点对到座位的坐点（o 已经挪到坐点上）
		at = Vector2(float(a.seat[0]), float(a.seat[1]))
		line = 0.0
	if seat_bound and a.has("head") and _held == "lie":
		# 躺在床上：头的正中对到床位（座位表里躺的坐点就是头的正中；被子是床的前挡，farm 盖在人上面）
		at = Vector2(float(a.head[0]), float(a.head[1]))
		line = 0.0
	if str(slot[1]) == "bath":
		at = Vector2(48, float(a.water))
		line = foot - 1.0
	var flip := str(slot[1]) == "chair_side" and ("left" if _pose_row == 2 else "right") != str(a.get("faces", "right"))
	if turn: flip = not flip
	# 坐姿表里的人比走路图大一圈（坐下那一刻会“变大”）：按每人量出的缩放（pose_anchors.json 的 scale，
	# tools/art/characters/measure_pose_scale.py 量走路图和坐姿图的头宽）以脚底线、水面线为基准缩小
	var sc := _pose_scale()
	return [Transform2D(lean, Vector2(-sc if flip else sc, sc), 0.0, o + Vector2(0, line)), Rect2(-at * PIXEL, POSE_SLOT_CELL * PIXEL), Rect2(Vector2(int(slot[0]) * POSE_SLOT_CELL.x, 0), POSE_SLOT_CELL)]


## 没有姿势图时的便宜画法：只用走路图的站立帧（这一行的第 0 格），按姿势截掉下半截、往下沉；泡汤加水面和热气。
func _draw_stance(tex: Texture2D) -> void:
	var size := CELL * PIXEL
	var src := Rect2(Vector2(0, _row) * CELL, CELL)
	var foot := FOOT * PIXEL
	var top := foot - size.y
	if stance == "soak":
		src.size.y = SOAK_SHOW / PIXEL
		# 只露出头和肩：画走路图上面那一截，下沿落在水面（脚底往上 1 单位）
		var shown := src.size.y * PIXEL
		_bath_fx("steam", Vector2.ZERO, foot - 1.0, 1.0)
		draw_texture_rect_region(tex, Rect2(Vector2(-size.x * 0.5, foot - 1.0 - shown), Vector2(size.x, shown)), src)
		_bath_fx("ripple", Vector2.ZERO, foot - 1.0, 1.0)
		return
	var sink := SIT_SINK if stance == "sit" else 0.0
	src.size.y -= sink / PIXEL
	draw_texture_rect_region(tex, Rect2(Vector2(-size.x * 0.5, top + sink), Vector2(size.x, size.y - sink)), src)


## 泡汤的水波纹、热气、下水出水的水花（2026-11-16 换成美术画的 assets/characters/fx/bath_ripple.png、bath_steam.png、bath_splash.png，
## 说明 bath_fx.json：每条 4 帧、每帧 96×128，和 pose.png 泡汤那格同对位，人在格子正中、水面线 y=112；原来程序画弧线和圆）。
## 热气画在人后面、水波纹画在人前面、循环播；水花在下水、出水那一刻一次放完。在水里走、站时脚边也用水波纹那张。
const BATH_FX := "res://assets/characters/fx/bath_%s.png"
const BATH_CELL := Vector2(96, 128)
const BATH_WATER_Y := 112.0
const BATH_FPS := {"ripple": 5.0, "steam": 4.0}
const SPLASH_FRAME := 0.11  ## 水花每帧几秒
static var _bath_tex := {}
var _splash := INF  ## 水花放到第几秒（INF 没在放）


## name：ripple、steam、splash；o 画的位置偏移；line 水面线在哪（相对节点原点的 y）；frame < 0 按时间循环。
func _bath_fx(name: String, o: Vector2, line: float, alpha: float, frame := -1) -> void:
	if alpha <= 0.01: return
	if not _bath_tex.has(name):
		var path := BATH_FX % name
		_bath_tex[name] = load(path) if ResourceLoader.exists(path) else null
	var tex: Texture2D = _bath_tex[name]
	if tex == null: return
	var n := maxi(1, int(tex.get_width() / BATH_CELL.x))
	if frame < 0: frame = int(float(Time.get_ticks_msec() % 100000) / 1000.0 * float(BATH_FPS.get(name, 4.0)) + get_instance_id() % 4) % n
	if frame >= n: return
	draw_texture_rect_region(tex, Rect2(o + Vector2(-BATH_CELL.x * 0.5 * PIXEL, line - BATH_WATER_Y * PIXEL), BATH_CELL * PIXEL), Rect2(Vector2(frame * BATH_CELL.x, 0), BATH_CELL), Color(1, 1, 1, alpha))


## 在水里走、站时脚边的水波纹。
func _draw_wake(o: Vector2, amount: float) -> void:
	_bath_fx("ripple", o, FOOT * PIXEL, 0.9 * amount)
