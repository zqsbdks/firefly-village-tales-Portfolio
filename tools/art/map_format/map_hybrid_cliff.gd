@tool
extends Node2D
## 混合地形 1:1 弯曲土石崖与嵌入式阶梯（2026-11-30）：挂在“高台”节点上，接口与 map_earth_cliff.gd / map_cliff.gd 完全一致
## （data_layer、blocked_cells、queue_rebuild、flush_visual_changes、set_season），挡路格算法与 map_earth_cliff.gd 逐格相同。
## - 崖壁不再切块拼接，而是沿高台数据自动生成平滑弯曲的连续崖带网格，着色器里 1:1 取样当季 cliff_face.png 与当季 grass_tex，
##   实现：崖顶草沿与上方草地零色差、无拼缝、错台处自然缓坡过渡、河边收头平滑圆收、四季自动换雪顶土石崖。
## - 路跨过崖沿处自动生成 1:1 石阶（石板路）或原木土阶（泥路），与两侧崖体自然嵌合。

const CLIFF_SHADER := preload("res://tools/art/map_format/hybrid_cliff.gdshader")
const STAIR_SHADER := preload("res://tools/art/map_format/hybrid_stair.gdshader")

const DEFAULT_CLIFF := "res://assets/map_format/hybrid/spring/cliff_face.png"
const DEFAULT_GRASS := "res://assets/map_format/hybrid/spring/tex_grass.png"
const DEFAULT_STONE := "res://assets/map_format/hybrid/spring/tex_plaza.png"
const DEFAULT_DIRT := "res://assets/map_format/hybrid/spring/tex_dirt.png"

const T := 16.0
const RIBBON_TOP_PAD := 8.0    # 草沿向上伸出崖顶的距离（世界单位）
const RIBBON_BOT_PAD := 38.0   # 崖面 32 + 崖脚柔和接地影 6（世界单位）
const SUBDIV := 4              # 每格水平细分数（每 4 世界单位一列顶点，平滑曲线）
const WATER := ["river", "pond", "sea"]
const ROAD := ["dirt", "stone"]

@export var cliff_tex: Texture2D:
	set(v):
		cliff_tex = v
		_sync_materials()
@export var grass_tex: Texture2D:
	set(v):
		grass_tex = v
		_sync_materials()
@export var stone_tex: Texture2D:
	set(v):
		stone_tex = v
		_sync_materials()
@export var dirt_tex: Texture2D:
	set(v):
		dirt_tex = v
		_sync_materials()

## 挡路格缓存（确保 tile_map_facts.bin 与快速启动无需全量重算）
@export var baked_blocked := PackedVector2Array()
@export var baked_hash := 0

var _season := "spring"
var _blocked := {}
var _river_ends := PackedVector2Array()
var _queued := false
var _visual_dirty := true
var _last := PackedByteArray()
var _last_ground := PackedByteArray()
var _layer: Node2D
var _cliff_mat: ShaderMaterial
var _stair_stone_mat: ShaderMaterial
var _stair_log_mat: ShaderMaterial


func _data_hash() -> int:
	var d := data_layer()
	var g := _ground_layer()
	return hash([d.tile_map_data if d != null else PackedByteArray(), g.tile_map_data if g != null else PackedByteArray()])


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	_ensure_defaults()
	rebuild()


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
	if is_visible_in_tree():
		flush_visual_changes()


func flush_visual_changes() -> void:
	if _visual_dirty:
		rebuild()


## 崖面挡路的格（与 map_earth_cliff.gd 完全一致；如果未建过或数据变了先现算）。
func blocked_cells() -> Dictionary:
	if data_layer() != null and data_layer().tile_map_data != _last:
		if not Engine.is_editor_hint() and not baked_blocked.is_empty() and _data_hash() == baked_hash:
			_last = data_layer().tile_map_data
			var gl := _ground_layer()
			_last_ground = gl.tile_map_data if gl != null else PackedByteArray()
			_blocked.clear()
			for c in baked_blocked:
				_blocked[Vector2i(c)] = true
			return _blocked
		rebuild()
	return _blocked


## 返回所有崖沿与水交汇的收头点（世界坐标，供 map_hybrid_banks.gd 在交汇处自动补置护岸石堆）。
func river_end_points() -> PackedVector2Array:
	if data_layer() != null and data_layer().tile_map_data != _last:
		rebuild()
	return _river_ends


func set_season(s: String) -> Vector2i:
	_season = s
	_ensure_defaults()
	var res := Vector2i.ZERO
	res += _swap_tex("cliff_tex", DEFAULT_CLIFF, s)
	res += _swap_tex("grass_tex", DEFAULT_GRASS, s)
	res += _swap_tex("stone_tex", DEFAULT_STONE, s)
	res += _swap_tex("dirt_tex", DEFAULT_DIRT, s)
	_sync_materials()
	return res


func _swap_tex(prop: String, fallback_spring: String, s: String) -> Vector2i:
	var cur: Texture2D = get(prop)
	var key := "spring_" + prop
	var base: String = str(get_meta(key)) if has_meta(key) else (cur.resource_path if cur != null else fallback_spring)
	if not base.contains("/spring/"):
		base = fallback_spring
	set_meta(key, base)
	var path := base if s == "spring" else base.replace("/spring/", "/%s/" % s)
	var missing := 0
	if not ResourceLoader.exists(path):
		path = base
		missing = 1
	if cur == null or cur.resource_path != path:
		set(prop, load(path))
	return Vector2i(1 - missing if s != "spring" else 0, missing)


func _ensure_defaults() -> void:
	if cliff_tex == null and ResourceLoader.exists(DEFAULT_CLIFF):
		cliff_tex = load(DEFAULT_CLIFF)
	if grass_tex == null and ResourceLoader.exists(DEFAULT_GRASS):
		grass_tex = load(DEFAULT_GRASS)
	if stone_tex == null and ResourceLoader.exists(DEFAULT_STONE):
		stone_tex = load(DEFAULT_STONE)
	if dirt_tex == null and ResourceLoader.exists(DEFAULT_DIRT):
		dirt_tex = load(DEFAULT_DIRT)


func _ensure_layer() -> void:
	if _layer == null or not is_instance_valid(_layer):
		_layer = Node2D.new()
		_layer.name = "混合崖壁显示"
		add_child(_layer, false, Node.INTERNAL_MODE_FRONT)
	if _cliff_mat == null:
		_cliff_mat = ShaderMaterial.new()
		_cliff_mat.shader = CLIFF_SHADER
	if _stair_stone_mat == null:
		_stair_stone_mat = ShaderMaterial.new()
		_stair_stone_mat.shader = STAIR_SHADER
		_stair_stone_mat.set_shader_parameter("is_log", 0.0)
	if _stair_log_mat == null:
		_stair_log_mat = ShaderMaterial.new()
		_stair_log_mat.shader = STAIR_SHADER
		_stair_log_mat.set_shader_parameter("is_log", 1.0)
	_sync_materials()


func _sync_materials() -> void:
	var winter := 1.0 if _season == "winter" else 0.0
	if _cliff_mat != null:
		if cliff_tex != null:
			_cliff_mat.set_shader_parameter("cliff_tex", cliff_tex)
			_cliff_mat.set_shader_parameter("cliff_px", cliff_tex.get_size())
		if grass_tex != null:
			_cliff_mat.set_shader_parameter("grass_tex", grass_tex)
			_cliff_mat.set_shader_parameter("grass_px", grass_tex.get_size())
		_cliff_mat.set_shader_parameter("winter_amount", winter)
	for sm in [_stair_stone_mat, _stair_log_mat]:
		if sm == null:
			continue
		if stone_tex != null:
			sm.set_shader_parameter("stone_tex", stone_tex)
			sm.set_shader_parameter("stone_px", stone_tex.get_size())
		if dirt_tex != null:
			sm.set_shader_parameter("dirt_tex", dirt_tex)
			sm.set_shader_parameter("dirt_px", dirt_tex.get_size())
		sm.set_shader_parameter("winter_amount", winter)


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


func _stair(x: int, e: int) -> bool:
	return _gid(Vector2i(x, e - 1)) in ROAD and _gid(Vector2i(x, e + 2)) in ROAD


func rebuild() -> void:
	_queued = false
	_visual_dirty = false
	_ensure_defaults()
	var data := data_layer()
	if data == null:
		return
	_last = data.tile_map_data
	var gl := _ground_layer()
	_last_ground = gl.tile_map_data if gl != null else PackedByteArray()
	_blocked.clear()
	_river_ends = PackedVector2Array()
	_ensure_layer()
	for c in _layer.get_children():
		c.queue_free()

	# 1. 按列扫描所有朝南土崖沿（算法与 map_earth_cliff.gd 完全一致）
	var edges := {} # x -> [E...]
	for c in data.get_used_cells():
		var below := c + Vector2i.DOWN
		if _level(c) > _level(below):
			if _gid(below) in WATER or _gid(below + Vector2i.DOWN) in WATER:
				continue
			if not edges.has(c.x):
				edges[c.x] = []
			edges[c.x].append(below.y)

	# 2. 相邻列连成一条条连续崖线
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

	# 3. 逐条崖线：识别阶梯与挡路格，先生成连续弯曲崖带，再叠放嵌入式阶梯
	var stairs_to_draw: Array = []
	for ln in lines:
		_build_line(ln, stairs_to_draw)
	for st in stairs_to_draw:
		_add_stair_mesh(st.x0, st.x1, st.e, st.kind)

	var bl := PackedVector2Array()
	for c in _blocked:
		bl.append(Vector2(c))
	baked_blocked = bl
	baked_hash = _data_hash()


func _build_line(cols: Array, stairs_to_draw: Array) -> void:
	var n := cols.size()
	if n == 0:
		return
	var is_stair_col := PackedByteArray()
	is_stair_col.resize(n)

	# 第一步：按与 map_earth_cliff.gd 完全一致的规则标出阶梯列与挡路列
	var i := 0
	while i < n:
		var c: Vector2i = cols[i]
		var x := c.x
		var e := c.y
		if i + 1 < n and not _stair(x, e):
			var j := i + 1
			while j < n and (cols[j] as Vector2i).y == e and _stair((cols[j] as Vector2i).x, e):
				j += 1
			var a := i + 1
			var b := j - 1
			if b >= a + 1 and j < n and (cols[j] as Vector2i).y == e:
				var kind := "stone" if _gid(Vector2i((cols[a] as Vector2i).x, e - 1)) == "stone" else "log"
				for k in range(a, b + 1):
					is_stair_col[k] = 1
				stairs_to_draw.append({
					"x0": (cols[a] as Vector2i).x,
					"x1": (cols[b] as Vector2i).x,
					"e": e,
					"kind": kind,
				})
				_block(x, e)
				_block((cols[j] as Vector2i).x, e)
				i = j + 1
				continue
		if i == n - 1 and (_gid(Vector2i(x + 1, e)) in WATER or _gid(Vector2i(x + 1, e + 1)) in WATER):
			_block(x, e)
			i += 1
			continue
		if i + 1 < n and (cols[i + 1] as Vector2i).y != e:
			var e2: int = (cols[i + 1] as Vector2i).y
			_block(x, e)
			_block(x + 1, e2)
			i += 2
			continue
		_block(x, e)
		i += 1

	# 第二步：把非阶梯列切成若干连续弯曲崖段，每段构建平滑网格
	var seg_start := -1
	for k in n + 1:
		var solid := k < n and is_stair_col[k] == 0
		if solid and seg_start < 0:
			seg_start = k
		elif (not solid) and seg_start >= 0:
			var seg_end := k - 1
			var left_stair := seg_start > 0 and is_stair_col[seg_start - 1] == 1
			var right_stair := k < n and is_stair_col[k] == 1
			var c_first: Vector2i = cols[seg_start]
			var c_last: Vector2i = cols[seg_end]
			var left_water := seg_start == 0 and (_gid(Vector2i(c_first.x - 1, c_first.y)) in WATER or _gid(Vector2i(c_first.x - 1, c_first.y + 1)) in WATER)
			var right_water := seg_end == n - 1 and (_gid(Vector2i(c_last.x + 1, c_last.y)) in WATER or _gid(Vector2i(c_last.x + 1, c_last.y + 1)) in WATER)
			if left_water:
				_river_ends.append(Vector2(c_first.x * T, (c_first.y + 1.0) * T))
			if right_water:
				_river_ends.append(Vector2((c_last.x + 1) * T, (c_last.y + 1.0) * T))
			_add_cliff_ribbon(cols.slice(seg_start, seg_end + 1), left_stair, right_stair, left_water, right_water)
			seg_start = -1


func _add_cliff_ribbon(seg: Array, left_stair: bool, right_stair: bool, left_water: bool, right_water: bool) -> void:
	var m := seg.size()
	if m == 0:
		return
	var samples := m * SUBDIV + 1
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	xs.resize(samples)
	ys.resize(samples)

	var x_origin := float((seg[0] as Vector2i).x) * T
	var x_total := float(m) * T
	for s in samples:
		var t_col := float(s) / float(SUBDIV)
		var ci := clampi(floori(t_col), 0, m - 1)
		xs[s] = x_origin + t_col * T
		ys[s] = float((seg[ci] as Vector2i).y) * T

	# 多次局部平滑把错台折角拉成自然的弧线山坡；紧挨阶梯的端头锁平保证无错缝
	var lock_l := SUBDIV if left_stair else 0
	var lock_r := SUBDIV if right_stair else 0
	for _pass in 5:
		var nxt := ys.duplicate()
		for s in range(1, samples - 1):
			if s <= lock_l or s >= samples - 1 - lock_r:
				continue
			nxt[s] = (ys[s - 1] + ys[s] * 2.0 + ys[s + 1]) * 0.25
		ys = nxt

	# 给平直长崖加上极克制的自然微弯（±2.2 世界单位，端头和阶梯处归零）
	for s in samples:
		var u := float(s) / float(maxi(1, samples - 1))
		var env := sin(u * PI)
		if left_stair and s < SUBDIV * 2:
			env *= float(s) / float(SUBDIV * 2)
		if right_stair and s > samples - 1 - SUBDIV * 2:
			env *= float(samples - 1 - s) / float(SUBDIV * 2)
		var wx := xs[s]
		var gentle := (sin(wx * 0.032 + 0.8) * 1.6 + sin(wx * 0.075 + 2.1) * 0.7) * env
		ys[s] += gentle

	# 构建带端头圆收权重的三角带网格
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	verts.resize(samples * 2)
	uvs.resize(samples * 2)
	colors.resize(samples * 2)

	for s in samples:
		var wx := xs[s]
		var wy := ys[s]
		var dl := wx - x_origin
		var dr := (x_origin + x_total) - wx
		var fade_l := clampf((dl - 6.0) / 10.0, 0.0, 1.0) if left_water else 1.0
		var fade_r := clampf((dr - 6.0) / 10.0, 0.0, 1.0) if right_water else 1.0
		var end_c := Color(fade_l, fade_r, 1.0, 1.0)
		# 河边收头处顺势略向下微倾，自然隐入护岸石堆后面
		var drop := (1.0 - minf(fade_l, fade_r)) * 4.0
		verts[s * 2] = Vector2(wx, wy - RIBBON_TOP_PAD + drop)
		verts[s * 2 + 1] = Vector2(wx, wy + RIBBON_BOT_PAD)
		uvs[s * 2] = Vector2(wx, 0.0)
		uvs[s * 2 + 1] = Vector2(wx, 1.0)
		colors[s * 2] = end_c
		colors[s * 2 + 1] = end_c

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)

	var mi := MeshInstance2D.new()
	mi.mesh = mesh
	mi.material = _cliff_mat
	mi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer.add_child(mi)


func _add_stair_mesh(x0: int, x1: int, e: int, kind: String) -> void:
	var cheek_pad := 5.0 # 护帮伸入左右崖体 5 世界单位，严丝合缝
	var left_x := float(x0) * T - cheek_pad
	var right_x := float(x1 + 1) * T + cheek_pad
	var top_y := float(e) * T - 2.0
	var bot_y := float(e + 2) * T + 3.0

	var verts := PackedVector2Array([
		Vector2(left_x, top_y),
		Vector2(right_x, top_y),
		Vector2(left_x, bot_y),
		Vector2(right_x, bot_y),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(0.0, 1.0),
		Vector2(1.0, 1.0),
	])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)

	var mi := MeshInstance2D.new()
	mi.mesh = mesh
	mi.material = _stair_stone_mat if kind == "stone" else _stair_log_mat
	mi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer.add_child(mi)


func _block(x: int, e: int) -> void:
	_blocked[Vector2i(x, e)] = true
	_blocked[Vector2i(x, e + 1)] = true
