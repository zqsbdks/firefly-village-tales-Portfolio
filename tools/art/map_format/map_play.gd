extends Node2D
## 图块版地图的试玩外壳（通用）：读一张地图场景，加主角、镜头、落叶、烟、遮挡渐隐、查看模式和改地面按键。
## 主角走路、镜头、落叶、烟、遮挡渐隐的做法来自原插画版候选（那份布局脚本现在是 tools/art/village_c_tilemap/source/village_c_layout.gd，转换用），这里是独立的一份，
## 图在 assets/map_format/（主角走路图、落叶花瓣烟），不再依赖候选版的文件。挡路按地图的 blocked_grid。
## 按键：WASD 走、Shift 跑、Esc 退出；F3 查看模式（属性、区域、标记、点位、触发点、挡路红格，左上角是鼠标所在格的全部属性）；
## 面前一格：1 锄地、2 铺石板地砖、3 铺碎石路、4 恢复原样、5 放下或拿起木箱、6 浇水；7 过一天（湿耕地变干）；
## 8 换季（春→夏→秋→冬）；9 换时间（白天→傍晚→夜里）。改动走 map_root 的玩家改动接口（和存档同一套），这里不存盘。

const MapObject := preload("res://tools/art/map_format/map_object.gd")
const DayNight := preload("res://tools/art/map_format/map_daynight.gd")
const TILE := 16.0
const PPU := 4.0
const WALK_SPEED := 4.7 * TILE
const RUN_SPEED := 7.0 * TILE
## 主角脚底碰撞框（世界单位）。
const FOOT := Vector2(10.0, 4.0)
const ART := "res://assets/map_format/"
## 主角：2 头身行走图，4 行 × 4 列，每帧 WALK_CELL 源像素；行 0 朝下、1 朝上、2 朝左、3 朝右；列 0 站立、1 迈左脚、2 站立、3 迈右脚。
const WALK_SHEET := ART + "player/player_walk.png"
const WALK_CELL := Vector2(96, 120)
const WALK_FOOT_PAD := 4.0
const WALK_STEP := 7.0
const FX_DIR := ART + "fx/"
## 风往右（东）偏，烟、落叶都顺着它飘。
const WIND := Vector2(1.0, 0.0)
const SHADOW_COLOR := Color(0.05, 0.12, 0.08)
const SEASON_NAMES := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}

@export_file("*.tscn") var map_scene := ""
## 主角一开始站在哪（格，脚底）。
@export var start_cell := Vector2(50.5, 46.9)
@export var title := "图块版地图"

var map: Node2D
var W := 0
var H := 0
var blocked := PackedByteArray()
var world: Node2D
var ground_layer: Node2D
var player: Node2D
var camera: Camera2D
var hud: Label
var input_enabled := true
var daynight: Node
var _occluders: Array = []
var _debug := false
var _info: Label
var _flash: Node2D
var _crate: Sprite2D
var _walk_sprite: Sprite2D
var _walk_row := 0
var _walk_col := 0
var _walk_dist := 0.0
var _walk_idle := 0.0
var _walk_last := Vector2.ZERO
var _leaf_sources: Array = []
var _leaves: Array = []
var _leaf_tex := {}
var _leaf_rng := RandomNumberGenerator.new()


func _ready() -> void:
	input_enabled = not OS.get_cmdline_user_args().has("--capture-only")
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 所有东西画到屏幕上时对齐整像素：人和镜头停在半个像素上时每帧取到的像素会变，边缘闪、看着发糊。
	get_viewport().snap_2d_transforms_to_pixel = true
	get_viewport().snap_2d_vertices_to_pixel = true
	map = load(map_scene).instantiate()
	add_child(map)
	W = map.size.x
	H = map.size.y
	refresh_blocked()
	map.map_changed.connect(refresh_blocked)
	world = map.get_node("摆设")
	ground_layer = map.get_node("贴地")
	_leaf_rng.seed = 3
	for o in world.get_children():
		if o.get_script() != MapObject:
			continue
		if _crate == null and o.texture.resource_path.get_file().begins_with("crates"):
			_crate = o
		if o.fade_rect.size != Vector2.ZERO:
			_occluders.append([o, Rect2(o.position + o.fade_rect.position, o.fade_rect.size)])
		if not o.leaves.is_empty():
			_add_leaf_source(o.position, o.texture.get_size() * o.scale, Array(o.leaves), o.leaf_every)
	for p in map.get_node("点位").get_children():
		if p.kind == "烟囱":
			_smoke(p.position)
	_player()
	_hud()
	_flash = Flash.new()
	_flash.z_index = 15
	map.add_child(_flash)
	daynight = DayNight.new()
	add_child(daynight)
	daynight.setup(map, self)


func refresh_blocked() -> void:
	blocked = map.blocked_grid()


# ---------- 主角、镜头 ----------

func _player() -> void:
	player = Node2D.new()
	world.add_child(player)
	# 脚下的小影子（人物 10×4 单位、不透明度 0.25）
	var g := Gradient.new()
	g.set_color(0, Color(SHADOW_COLOR, 1.0))
	g.set_color(1, Color(SHADOW_COLOR, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var shadow := Sprite2D.new()
	shadow.texture = gt
	shadow.scale = Vector2(10.0, 4.0) / 64.0
	shadow.position = Vector2(0, -1)
	shadow.modulate.a = 0.25
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	player.add_child(shadow)
	_walk_sprite = Sprite2D.new()
	_walk_sprite.texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(WALK_SHEET)))
	_walk_sprite.region_enabled = true
	_walk_sprite.centered = false
	_walk_sprite.scale = Vector2.ONE / PPU
	_walk_sprite.offset = -Vector2(WALK_CELL.x * 0.5, WALK_CELL.y - WALK_FOOT_PAD)
	player.add_child(_walk_sprite)
	_set_walk_frame()
	player.position = start_cell * TILE
	_walk_last = player.position
	camera = Camera2D.new()
	camera.zoom = Vector2(4, 4)
	var r: Rect2i = map.camera_rect
	camera.limit_left = int(r.position.x * TILE)
	camera.limit_top = int(r.position.y * TILE)
	camera.limit_right = int(r.end.x * TILE)
	camera.limit_bottom = int(r.end.y * TILE)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	player.add_child(camera)


func _hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(12, 8)
	hud.add_theme_font_size_override("font_size", 18)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 5)
	layer.add_child(hud)
	_info = Label.new()
	_info.position = Vector2(12, 36)
	_info.add_theme_font_size_override("font_size", 16)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 5)
	_info.visible = false
	layer.add_child(_info)
	get_window().title = title
	_update_hud()


func _update_hud() -> void:
	hud.text = "%s · %s · %s　WASD 走　Shift 跑　面前一格：1 锄地　2 铺石板　3 铺碎石　4 恢复　5 放/拿木箱　6 浇水　7 过一天　8 换季　9 换时间　F3 查看格子　Esc 退出" % [
		title, SEASON_NAMES.get(map.season, map.season), daynight.phase_name() if daynight != null else "白天"]


## 人物移动和镜头跟随放在同一个节拍（画面帧）里更新：放在物理帧里时，屏幕刷新率更高时人一顿一顿地挪、镜头却平滑地跟，看着发糊。
func _move(delta: float) -> void:
	if input_enabled:
		var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		for k in [[KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_W, Vector2.UP], [KEY_S, Vector2.DOWN]]:
			if Input.is_physical_key_pressed(k[0]):
				dir += k[1]
		var step := dir.limit_length(1.0) * (RUN_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED) * delta
		var p := player.position
		if _free(Vector2(p.x + step.x, p.y)):
			p.x += step.x
		if _free(Vector2(p.x, p.y + step.y)):
			p.y += step.y
		player.position = p
	update_occlusion(delta)


func _free(p: Vector2) -> bool:
	var r := Rect2(p - Vector2(FOOT.x * 0.5, FOOT.y), FOOT)
	for c in [r.position, Vector2(r.end.x - 0.01, r.position.y), Vector2(r.position.x, r.end.y - 0.01), r.end - Vector2(0.01, 0.01)]:
		var x := int(floor(c.x / TILE))
		var y := int(floor(c.y / TILE))
		if x < 0 or y < 0 or x >= W or y >= H or blocked[y * W + x] == 1:
			return false
	return true


## 人走到树、会挡人的摆设后面时，它淡到 0.55。
func update_occlusion(delta: float) -> void:
	var body := Rect2(player.position - Vector2(6, 28), Vector2(12, 28))
	for o in _occluders:
		var node: Node2D = o[0]
		var target := 0.55 if (o[1] as Rect2).intersects(body) and player.position.y < node.position.y else 1.0
		node.modulate.a = move_toward(node.modulate.a, target, delta * 3.0)


func _set_walk_frame() -> void:
	_walk_sprite.region_rect = Rect2(Vector2(_walk_col, _walk_row) * WALK_CELL, WALK_CELL)


## 按这一帧实际挪了多少选朝向和帧：横向挪得多就朝左右，否则朝上下；一次挪太远（传送、截图脚本摆位置）不算走路。
func _update_walk(delta: float) -> void:
	var moved := player.position - _walk_last
	_walk_last = player.position
	var d := moved.length()
	if d > 0.01 and d < 24.0:
		if absf(moved.x) > absf(moved.y) + 0.01:
			_walk_row = 2 if moved.x < 0.0 else 3
		else:
			_walk_row = 1 if moved.y < 0.0 else 0
		_walk_idle = 0.0
		_walk_dist += d
		if _walk_dist >= WALK_STEP:
			_walk_dist = fmod(_walk_dist, WALK_STEP)
			_walk_col = (_walk_col + 1) % 4
	else:
		_walk_idle += delta
		if _walk_idle > 0.12:
			_walk_col = 0
			_walk_dist = 0.0
	_set_walk_frame()


func _process(delta: float) -> void:
	_move(delta)
	_update_leaves(delta)
	_update_walk(delta)
	if _debug:
		_info.text = info_text(Vector2i((map.get_local_mouse_position() / TILE).floor()))


# ---------- 烟、落叶 ----------

func _fx_parent() -> Node2D:
	return map.get_node("最前")


## 特效小图按显示宽度预先缩好，粒子再按 1/PPU 画，不在游戏里把大图缩小。
func _fx_tex(id: String, width_px: int) -> Texture2D:
	var img := Image.load_from_file(ProjectSettings.globalize_path(FX_DIR + id + ".png"))
	img.resize(width_px, maxi(1, roundi(img.get_height() * float(width_px) / img.get_width())), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


## 烟：一团团往上飘，越飘越大、越淡，顺风往右偏一点；三种烟团轮流出。
func _smoke(at: Vector2) -> void:
	for k in 3:
		var p := CPUParticles2D.new()
		p.texture = _fx_tex("smoke_%d" % k, [80, 64, 48][k])
		p.position = at
		p.amount = 5
		p.lifetime = 5.0
		p.preprocess = 5.0
		p.randomness = 0.4
		p.local_coords = false
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 1.5
		p.direction = Vector2(0.15, -1.0)
		p.spread = 12.0
		p.gravity = WIND * 2.2
		p.initial_velocity_min = 7.0
		p.initial_velocity_max = 10.0
		p.damping_min = 0.6
		p.damping_max = 1.2
		p.angle_min = -20.0
		p.angle_max = 20.0
		var sc := Curve.new()
		sc.add_point(Vector2(0.0, 0.35))
		sc.add_point(Vector2(1.0, 1.0))
		p.scale_amount_curve = sc
		p.scale_amount_min = 0.9 / PPU
		p.scale_amount_max = 1.15 / PPU
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.0))
		fade.add_point(0.12, Color(1, 1, 1, 0.85))
		fade.add_point(0.6, Color(1, 1, 1, 0.5))
		fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
		p.color_ramp = fade
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_fx_parent().add_child(p)


func _leaf_texture(id: String) -> Texture2D:
	if not _leaf_tex.has(id):
		_leaf_tex[id] = _fx_tex(id, 18 if id == "petal_pink" else 20)
	return _leaf_tex[id]


## 登记一棵会掉叶的树：feet 树根，size 树图大小（世界单位），every 两片之间隔几秒（最少、最多）。
## 叶子在树冠中上部生成、淡入，左右摇摆着往下飘、顺风略往右，落在树根附近的地上，躺一会儿再淡掉。
func _add_leaf_source(feet: Vector2, size: Vector2, ids: Array, every: Vector2) -> void:
	var canopy := Rect2(feet.x - size.x * 0.3, feet.y - size.y * 0.9, size.x * 0.6, size.y * 0.38)
	_leaf_sources.append({"canopy": canopy, "land": Vector2(feet.y - 4.0, feet.y + 14.0), "ids": ids, "every": every,
		"next": _leaf_rng.randf_range(0.0, every.x), "alive": 0})


func _update_leaves(delta: float) -> void:
	for src in _leaf_sources:
		src.next -= delta
		if src.next <= 0.0:
			src.next = _leaf_rng.randf_range(src.every.x, src.every.y)
			if src.alive < 3:
				_spawn_leaf(src)
	for i in range(_leaves.size() - 1, -1, -1):
		var l: Dictionary = _leaves[i]
		var s: Sprite2D = l.sprite
		l.t += delta
		if l.state == 0:
			var y: float = l.y0 + l.speed * l.t
			var wave := sin(l.freq * l.t + l.phase)
			s.position = Vector2(l.x0 + l.drift * l.t + l.amp * wave, y)
			s.rotation = l.rot + 0.55 * cos(l.freq * l.t + l.phase)
			s.modulate.a = minf(1.0, l.t / 0.4)
			if y >= l.y_land or l.t > 14.0:
				l.state = 1
				l.t = 0.0
				var at := s.global_position
				s.get_parent().remove_child(s)
				ground_layer.add_child(s)  # 落地后画在贴地层，人和东西会盖住它
				s.global_position = at
				s.modulate.a = 1.0
		elif l.t > l.rest:
			s.modulate.a = 1.0 - (l.t - l.rest) / 1.2
			if s.modulate.a <= 0.0:
				s.queue_free()
				l.src.alive -= 1
				_leaves.remove_at(i)


func _spawn_leaf(src: Dictionary) -> void:
	var id: String = src.ids[_leaf_rng.randi() % src.ids.size()]
	var petal := id == "petal_pink"
	var c: Rect2 = src.canopy
	var s := Sprite2D.new()
	s.texture = _leaf_texture(id)
	s.scale = Vector2.ONE / PPU * _leaf_rng.randf_range(0.85, 1.15)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.modulate.a = 0.0
	var x0 := _leaf_rng.randf_range(c.position.x, c.end.x)
	var y0 := _leaf_rng.randf_range(c.position.y, c.end.y)
	s.position = Vector2(x0, y0)
	_fx_parent().add_child(s)
	src.alive += 1
	_leaves.append({"sprite": s, "src": src, "state": 0, "t": 0.0, "x0": x0, "y0": y0,
		"y_land": _leaf_rng.randf_range(src.land.x, src.land.y),
		"speed": _leaf_rng.randf_range(7.0, 10.0) if petal else _leaf_rng.randf_range(9.0, 13.0),
		"drift": _leaf_rng.randf_range(1.5, 3.5) * WIND.x,
		"amp": _leaf_rng.randf_range(5.0, 8.0) if petal else _leaf_rng.randf_range(3.0, 6.0),
		"freq": _leaf_rng.randf_range(1.8, 2.8), "phase": _leaf_rng.randf_range(0.0, TAU),
		"rot": _leaf_rng.randf_range(-0.6, 0.6), "rest": _leaf_rng.randf_range(1.2, 2.5)})


# ---------- 查看模式、改地面 ----------

func set_debug(on: bool) -> void:
	_debug = on
	map.set_debug(on)
	_info.visible = on


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			get_tree().quit()
		KEY_F3:
			set_debug(not _debug)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			edit_ground(event.physical_keycode - KEY_0)
		KEY_7:
			map.dry_all_soil()
		KEY_8:
			var seasons := ["spring", "summer", "autumn", "winter"]
			map.set_season(seasons[(seasons.find(map.season) + 1) % seasons.size()])
			_update_hud()
		KEY_9:
			daynight.next_phase()
			_update_hud()


## 主角面前那一格（按走路的朝向：0 下、1 上、2 左、3 右）。
func front_cell() -> Vector2i:
	var at := Vector2i(floori(player.position.x / TILE), floori((player.position.y - 1.0) / TILE))
	return at + [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT][_walk_row]


## 改面前一格：1 锄地、2 铺石板地砖、3 铺碎石路、4 恢复原样、5 放下或拿起木箱、6 浇水。返回改没改成。
## 一格只能有一种铺面（地砖或耕地），要先按 4 恢复才能换；东西是另一层，铺面上也能放（同星露谷）。
func edit_ground(kind: int) -> bool:
	var c := front_cell()
	var ok := false
	match kind:
		1:
			ok = map.till(c, true)
		2:
			ok = map.place_floor(c, "floor_stone", true)
		3:
			ok = map.place_floor(c, "floor_gravel", true)
		4:
			var info: Dictionary = map.cell_info(c)
			ok = info["地砖"] != "" or info["已耕"]
			map.remove_floor(c)
			map.untill(c)
		5:
			var oname := "放置_%d_%d" % [c.x, c.y]
			if map.get_node("摆设/玩家放置").has_node(NodePath(oname)):
				ok = map.remove_object(oname)
			elif _crate != null:
				ok = map.place_object(c, "crate", _crate.texture, -_crate.offset, true) != null
		6:
			ok = map.water_soil(c)
	_flash.show_at(c, ok)
	return ok


## 一格属性的文字（查看模式左上角、检查脚本都用）。
func info_text(c: Vector2i) -> String:
	var i: Dictionary = map.cell_info(c)
	var lines := ["格 %d,%d　%s%s%s" % [c.x, c.y, i["地面"], ("　地砖：" + i["地砖"]) if i["地砖"] != "" else "",
		("　已耕（湿）" if i["已浇水"] else "　已耕") if i["已耕"] else ""]]
	lines.append("能走 %s　能铺路 %s　能耕 %s　能放置 %s　能盖房 %s　能钓鱼 %s%s" % [_yn(i["能走"]), _yn(i["能铺路"]), _yn(i["能耕"]),
		_yn(i["能放置"]), _yn(i["能盖房"]), _yn(i["能钓鱼"]), ("（%s）" % i["水域"]) if i["水域"] != "" else ""])
	lines.append("脚步声 %s　刷新 %s　区域 %s%s%s" % [i["脚步声"], _yn(i["刷新"]), i["区域"] if i["区域"] != "" else "—",
		("　墙纸区 " + i["墙纸区"]) if i["墙纸区"] != "" else "", ("　地板区 " + i["地板区"]) if i["地板区"] != "" else ""])
	if i["标记"] != "":
		lines.append("标记：" + i["标记"])
	if i["墙身"]:
		lines.append("墙身（挡路）")
	for o in i["物件"]:
		lines.append("物件：" + o)
	for t in i["触发"]:
		lines.append("触发：%s %s%s" % [t["种类"], ("→ %s · %s" % [t["去哪张图"], t["到哪个点"]]) if t["去哪张图"] != "" else "", t["文字"]])
	for p in i["点位"]:
		lines.append("点位：" + p)
	return "\n".join(lines)


func _yn(v) -> String:
	return "是" if v else "否"


## 改地面时在那一格闪一下框：白框改成了，红框改不了。
class Flash extends Node2D:
	var cell := Vector2i.ZERO
	var good := true
	var t := 0.0

	func show_at(c: Vector2i, ok: bool) -> void:
		cell = c
		good = ok
		t = 0.45
		queue_redraw()

	func _process(delta: float) -> void:
		if t > 0.0:
			t -= delta
			queue_redraw()

	func _draw() -> void:
		if t <= 0.0:
			return
		var col := Color(1, 1, 1) if good else Color(1, 0.25, 0.2)
		col.a = clampf(t / 0.45, 0.0, 1.0)
		draw_rect(Rect2(Vector2(cell) * 16.0, Vector2(16, 16)).grow(-0.5), col, false, 1.0)
