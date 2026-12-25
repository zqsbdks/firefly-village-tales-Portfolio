@tool
extends Node2D
## 土崖（2026-11-23 商店街第二版，用户：“直接换正式格式”，要能在编辑器里自己调）。挂在地图的“高台”节点上，代替石崖套件 map_cliff.gd，
## 接口和它一样（data_layer、blocked_cells、queue_rebuild、flush_visual_changes、set_season），根节点不用改。
## - 子节点“高台数据”用 tilesets/earth_cliff_data.tres 涂台子高几级（台1、台2、台3，不涂 = 0 级）。
## - 每列从上往下，上面一格比下面一格高，就在下面两格（E、E+1 行）摆一道朝南的土崖；相邻几列连成一条崖。
## - 摆件（assets/map_shop_street/v2/cliffkit/，cliff_kit.py 从网页样板切的，土崖第十一版）：
##     直崖 S；相邻两列崖沿差一格 → 错台 JD（往东低）/ JU（往东高），占两列；
##     石阶：崖上一格、崖脚一格的地面都是路的几列（石板 → 石阶，泥路 → 木桩台阶），左帮 SLM（占左边一列和第一列石阶）、中间 SM、右帮 SMR；
##     崖的东头挨着水（崖面那两格的东邻是水）→ 河边收头 END。
## - 挡路：崖面两格挡路，石阶那几列不挡。
## - 编辑器里每 0.25 秒比一次高台数据和地面数据，变了就重摆；游戏里由根节点 mark_visual_dirty 置脏。显示件不存进场景文件。
## - 摆好的件存在 baked_files、baked_pos、baked_shadows、baked_blocked 和 baked_hash（当时高台、地面数据的哈希）里跟着场景存：
##   游戏里数据没变就直接摆，不现算（进图预备时不卡帧）。

const KIT := "res://assets/map_shop_street/v2/cliffkit/"
const T := 16.0
const WATER := ["river", "pond", "sea"]
const ROAD := ["dirt", "stone"]

var _blocked := {}
var _queued := false
var _visual_dirty := true
var _last := PackedByteArray()
var _last_ground := PackedByteArray()
var _kit := {}
var _win0 := -2
var _tex := {}
var _layer: Node2D
var _shades: Node2D
var _pieces: Node2D
var _shadow_tex: Texture2D
@export var baked_files := PackedStringArray()
@export var baked_pos := PackedVector2Array()
@export var baked_shadows := PackedVector2Array()
@export var baked_blocked := PackedVector2Array()
@export var baked_hash := 0


func _data_hash() -> int:
	var d := data_layer()
	var g := _ground_layer()
	return hash([d.tile_map_data if d != null else PackedByteArray(), g.tile_map_data if g != null else PackedByteArray()])


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	if not Engine.is_editor_hint() and _use_baked():
		return
	rebuild()


## 数据没变：按存好的件直接摆（游戏里用）。
func _use_baked() -> bool:
	if baked_files.is_empty() or _data_hash() != baked_hash:
		return false
	_queued = false
	_visual_dirty = false
	_last = data_layer().tile_map_data
	var gl := _ground_layer()
	_last_ground = gl.tile_map_data if gl != null else PackedByteArray()
	_blocked.clear()
	for c in baked_blocked: _blocked[Vector2i(c)] = true
	_ensure_layer()
	for box in [_shades, _pieces]:
		for c in box.get_children(): c.queue_free()
	for p in baked_shadows: _shadow_at(p)
	for i in baked_files.size():
		var s := Sprite2D.new()
		s.texture = _texture(baked_files[i])
		s.centered = false
		s.scale = Vector2(0.25, 0.25)
		s.position = baked_pos[i]
		_pieces.add_child(s)
	return true


func _process(_d: float) -> void:
	if Engine.get_process_frames() % 15 != 0:
		return
	var g := _ground_layer()
	if (data_layer() != null and data_layer().tile_map_data != _last) or (g != null and g.tile_map_data != _last_ground):
		rebuild()


func data_layer() -> TileMapLayer:
	for c in get_children():
		if c is TileMapLayer:
			return c
	return null


func _ground() -> Node:
	return get_parent().get_node_or_null("地面") if get_parent() != null else null


func _ground_layer() -> TileMapLayer:
	var g := _ground()
	return g.data_layer() if g != null and g.has_method("data_layer") else null


func queue_rebuild() -> void:
	_visual_dirty = true
	if _queued or not is_inside_tree() or not is_visible_in_tree():
		return
	_queued = true
	_flush_queued.call_deferred()


func _flush_queued() -> void:
	_queued = false
	if is_visible_in_tree(): flush_visual_changes()


func flush_visual_changes() -> void:
	if _visual_dirty: rebuild()


## 崖面挡路的格（没摆过、数据变了先现算一遍）。
func blocked_cells() -> Dictionary:
	if data_layer() != null and data_layer().tile_map_data != _last:
		if Engine.is_editor_hint() or not _use_baked(): rebuild()
	return _blocked


## 没有分季节的土崖图，换季不换；返回 (换了几张, 缺几张)。
func set_season(_season: String) -> Vector2i:
	return Vector2i.ZERO


func _level(c: Vector2i) -> int:
	var d := data_layer()
	if d == null or d.get_cell_source_id(c) < 0:
		return 0
	return d.get_cell_atlas_coords(c).x + 1


func _gid(c: Vector2i) -> String:
	var g := _ground()
	if g == null or not g.has_method("type_at"):
		return ""
	return String(g.type_at(c).get("id", ""))


func _load_kit() -> void:
	if not _kit.is_empty():
		return
	var f := FileAccess.open(KIT + "kit.json", FileAccess.READ)
	if f == null:
		push_warning("土崖：没有 %skit.json" % KIT)
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	_kit = d.get("pieces", {})
	_win0 = int(d.get("win0", -2))


func _texture(fn: String) -> Texture2D:
	if not _tex.has(fn):
		_tex[fn] = load(KIT + fn)
	return _tex[fn]


## 同一种件按列号挑一块（相邻两列不挑同一块）。
func _pick(kind: String, x: int, prev: String) -> String:
	var lst: Array = _kit.get(kind, [])
	if lst.is_empty():
		return ""
	var k := posmod(x * 7 + x / 3, lst.size())
	if lst.size() > 1 and lst[k] == prev:
		k = (k + 1) % lst.size()
	return lst[k]


func _ensure_layer() -> void:
	if _layer != null and is_instance_valid(_layer):
		return
	_layer = Node2D.new()
	_layer.name = "土崖显示"
	add_child(_layer, false, Node.INTERNAL_MODE_FRONT)
	_shades = Node2D.new()          # 先画崖脚影子，再画崖件（影子压在崖面底边的部分被崖件盖住）
	_shades.name = "崖脚影子"
	_layer.add_child(_shades)
	_pieces = Node2D.new()
	_pieces.name = "崖件"
	_layer.add_child(_pieces)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.08, 0.12, 0.06, 0.30))
	grad.set_color(1, Color(0.08, 0.12, 0.06, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 4
	gt.height = 32
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	_shadow_tex = gt


func rebuild() -> void:
	_queued = false
	_visual_dirty = false
	var data := data_layer()
	if data == null:
		return
	_last = data.tile_map_data
	var gl := _ground_layer()
	_last_ground = gl.tile_map_data if gl != null else PackedByteArray()
	_blocked.clear()
	_load_kit()
	_ensure_layer()
	for box in [_shades, _pieces]:
		for c in box.get_children():
			c.queue_free()
	baked_files = PackedStringArray()
	baked_pos = PackedVector2Array()
	baked_shadows = PackedVector2Array()
	if _kit.is_empty():
		return
	# 每列的崖沿：上面一格比下面一格高的那一行 E（崖面占 E、E+1）；崖面两格是水的不算
	var edges := {}   # x -> [E...]
	for c in data.get_used_cells():
		var below := c + Vector2i.DOWN
		if _level(c) > _level(below):
			if _gid(below) in WATER or _gid(below + Vector2i.DOWN) in WATER:
				continue
			if not edges.has(c.x): edges[c.x] = []
			edges[c.x].append(below.y)
	# 连成一条条崖：从左往右，下一列找崖沿差不超过一格的接上
	var lines: Array = []
	var open: Array = []
	var xs := edges.keys()
	xs.sort()
	for x in xs:
		var nxt: Array = []
		for e in edges[x]:
			var hit: Array = []
			for ln in open:
				var last: Vector2i = ln[ln.size() - 1]
				if last.x == x - 1 and absi(last.y - e) <= 1:
					hit = ln
					break
			if hit.is_empty():
				hit = []
				lines.append(hit)
			else:
				open.erase(hit)
			hit.append(Vector2i(x, e))
			nxt.append(hit)
		open = nxt
	for ln in lines:
		_place_line(ln)
	var bl := PackedVector2Array()
	for c in _blocked: bl.append(Vector2(c))
	baked_blocked = bl
	baked_hash = _data_hash()


func _stair(x: int, e: int) -> bool:
	return _gid(Vector2i(x, e - 1)) in ROAD and _gid(Vector2i(x, e + 2)) in ROAD


func _place_line(cols: Array) -> void:
	var n := cols.size()
	var prev := ""
	var i := 0
	while i < n:
		var c: Vector2i = cols[i]
		var x := c.x
		var e := c.y
		# 石阶：下一列起连着几列都是路、崖沿一样高，左右各有一列崖面当两帮
		if i + 1 < n and not _stair(x, e):
			var j := i + 1
			while j < n and (cols[j] as Vector2i).y == e and _stair((cols[j] as Vector2i).x, e):
				j += 1
			var a := i + 1
			var b := j - 1
			if b >= a + 1 and j < n and (cols[j] as Vector2i).y == e:
				var kind := "stone" if _gid(Vector2i((cols[a] as Vector2i).x, e - 1)) == "stone" else "log"
				_put("SLM_" + kind, x, e, prev)
				for k in range(a + 1, b):
					_put("SM_" + kind, (cols[k] as Vector2i).x, e, "")
				_put("SMR_" + kind, (cols[b] as Vector2i).x, e, "")
				_block(x, e)
				_block((cols[j] as Vector2i).x, e)
				_shadow(x, e)
				_shadow((cols[j] as Vector2i).x, e)
				prev = ""
				i = j + 1
				continue
		# 东头挨着水：河边收头
		if i == n - 1 and (_gid(Vector2i(x + 1, e)) in WATER or _gid(Vector2i(x + 1, e + 1)) in WATER) and _kit.has("END"):
			_put("END", x, e, "")
			_block(x, e)
			_shadow(x, e)
			i += 1
			continue
		# 错台
		if i + 1 < n and (cols[i + 1] as Vector2i).y != e:
			var e2: int = (cols[i + 1] as Vector2i).y
			_put("JD" if e2 > e else "JU", x, e, "")
			_block(x, e)
			_block(x + 1, e2)
			_shadow(x, e)
			_shadow(x + 1, e2)
			prev = ""
			i += 2
			continue
		prev = _put("S", x, e, prev)
		_block(x, e)
		_shadow(x, e)
		i += 1


func _put(kind: String, x: int, e: int, prev: String) -> String:
	var fn := _pick(kind, x, prev)
	if fn == "":
		return ""
	var s := Sprite2D.new()
	s.texture = _texture(fn)
	s.centered = false
	s.scale = Vector2(0.25, 0.25)
	s.position = Vector2(x * T, (e + _win0) * T)
	_pieces.add_child(s)
	baked_files.append(fn)
	baked_pos.append(s.position)
	return fn


func _block(x: int, e: int) -> void:
	_blocked[Vector2i(x, e)] = true
	_blocked[Vector2i(x, e + 1)] = true


## 崖脚一道淡影子（崖件自己画了贴地暗影，这里只压一点，同试验图）。
func _shadow(x: int, e: int) -> void:
	var p := Vector2(x * T, (e + 2) * T)
	baked_shadows.append(p)
	_shadow_at(p)


func _shadow_at(p: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = _shadow_tex
	s.centered = false
	s.scale = Vector2(T / 4.0, 6.0 / 32.0)
	s.position = p
	_shades.add_child(s)
