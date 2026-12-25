@tool
extends Node2D
## 混合地形 1:1 自然水岸石堆与河崖收头装饰（2026-11-30）：挂在“地面”节点下（排在“混合地面”之后）。
## - 自动扫描河/池塘岸线（跳过海水区与桥码头覆盖区），沿自然岸线成组摆置 1:1 真实护岸圆石、苔石与水草。
## - 若地图的“高台”节点有崖沿撞河收头点（river_end_points），自动在交汇处加厚 3 块护岸大石自然收尾。
## - 所有节点均为内部节点（INTERNAL_MODE_FRONT），不写进场景文件，不进入“摆设”层，不干扰 decor_rules 与挡路表。
## - 支持 set_season 四季自动换图（含冬雪苔石）。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const Sea := preload("res://tools/art/map_format/map_sea.gd")

const ROCK_PATHS := [
	"res://assets/map_shop_street/spring/boulder_big.png",
	"res://assets/map_world/spring/rock_round.png",
	"res://assets/map_world/spring/rock_flat.png",
	"res://assets/map_world/spring/rock_grass.png",
]
const REED_PATH := "res://assets/map_shop_street/spring/reed_clump.png"

@export var bank_density := 0.55:
	set(v):
		bank_density = v
		if is_inside_tree():
			queue_rebuild()
@export var place_reeds := true:
	set(v):
		place_reeds = v
		if is_inside_tree():
			queue_rebuild()

## 烘焙缓存（每件 5 个 float：x, y, idx(0..3石/4芦苇), scale, flags(bit0=flip, bit1=shadow)），运行时免扫整图
@export var baked_items := PackedFloat32Array()
@export var baked_hash := 0

var _season := "spring"
var _tex_cache := {}
var _shadow_tex: Texture2D
var _container: Node2D
var _sprites: Array = [] # [{sprite: Sprite2D, spring_path: String}]
var _last_data := PackedByteArray()
var _queued := false
var _visual_dirty := true


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	var d := _data()
	if not Engine.is_editor_hint() and not baked_items.is_empty() and d != null and hash(d.tile_map_data) == baked_hash:
		_last_data = d.tile_map_data
		_apply_baked()
		_visual_dirty = false
		return
	rebuild()


func _apply_baked() -> void:
	_ensure_container()
	for c in _container.get_children():
		c.queue_free()
	_sprites.clear()
	for i in range(0, baked_items.size(), 5):
		var pos := Vector2(baked_items[i], baked_items[i + 1])
		var kind := int(baked_items[i + 2])
		var sc := baked_items[i + 3]
		var flags := int(baked_items[i + 4])
		var flip := (flags & 1) != 0
		var add_shadow := (flags & 2) != 0
		var sp_path: String = REED_PATH if kind == 4 else ROCK_PATHS[clampi(kind, 0, ROCK_PATHS.size() - 1)]
		_place_prop(pos, sp_path, sc, flip, add_shadow)
	if _season != "spring":
		set_season(_season)


func _process(_d: float) -> void:
	if Engine.get_process_frames() % 15 != 0:
		return
	var d := _data()
	if d != null and d.tile_map_data != _last_data:
		rebuild()


func _data() -> TileMapLayer:
	var g := get_parent()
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


func set_season(s: String) -> Vector2i:
	_season = s
	var swapped := 0
	var missing := 0
	for entry in _sprites:
		var sp: Sprite2D = entry.sprite
		if not is_instance_valid(sp):
			continue
		var base: String = entry.spring_path
		var path := base if s == "spring" else base.replace("/spring/", "/%s/" % s)
		if not ResourceLoader.exists(path):
			path = base
			if s != "spring":
				missing += 1
		elif s != "spring":
			swapped += 1
		sp.texture = _load_tex(path)
		# 冬天没有独立冬图的大石，给一点冷白雪光微调，让石块与雪地融合
		if s == "winter" and path == base:
			sp.modulate = Color(0.88, 0.93, 1.0, 1.0)
		elif s == "autumn" and path == base:
			sp.modulate = Color(1.03, 0.97, 0.90, 1.0)
		else:
			sp.modulate = Color.WHITE
	return Vector2i(swapped, missing)


func _load_tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


func _ensure_container() -> void:
	if _container == null or not is_instance_valid(_container):
		_container = Node2D.new()
		_container.name = "混合水岸显示"
		_container.y_sort_enabled = true
		add_child(_container, false, Node.INTERNAL_MODE_FRONT)
	if _shadow_tex == null:
		var grad := Gradient.new()
		grad.set_color(0, Color(0.05, 0.14, 0.18, 0.36))
		grad.set_color(1, Color(0.05, 0.14, 0.18, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 32
		gt.height = 18
		_shadow_tex = gt


func _bridge_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var map_root := get_parent().get_parent() if get_parent() != null else null
	if map_root == null:
		return rects
	var dock := map_root.get_node_or_null("桥码头")
	if dock == null:
		return rects
	for c in dock.get_children():
		if c is Sprite2D and c.texture != null:
			var r: Rect2 = c.get_rect()
			rects.append(Rect2(c.position + r.position * c.scale, r.size * c.scale).abs().grow(12.0))
		elif c is Node2D and "length_px" in c and "texture" in c and c.get("texture") != null:
			var tex: Texture2D = c.get("texture")
			var lpx: float = float(c.get("length_px"))
			var vert: bool = bool(c.get("vertical"))
			var bw: float = (tex.get_width() if vert else lpx) * 0.25
			var bh: float = (lpx if vert else tex.get_height()) * 0.25
			rects.append(Rect2(c.position, Vector2(bw, bh)).grow(14.0))
		elif c is Node2D and "size" in c:
			var sz = c.get("size")
			if sz is Vector2:
				rects.append(Rect2(c.position - sz * 0.5, sz).grow(12.0))
	return rects


func _point_in_bridges(p: Vector2, rects: Array[Rect2]) -> bool:
	for r in rects:
		if r.has_point(p):
			return true
	return false


func rebuild() -> void:
	_queued = false
	_visual_dirty = false
	var d := _data()
	var g := get_parent()
	if d == null or g == null:
		return
	_last_data = d.tile_map_data
	_ensure_container()
	for c in _container.get_children():
		c.queue_free()
	_sprites.clear()
	var bake := PackedFloat32Array()

	var sz: Vector2i = g.size if "size" in g else d.get_used_rect().end
	var W := sz.x
	var H := sz.y
	if W <= 0 or H <= 0:
		return

	var t: Array = g.types() if g.has_method("types") else Defs.GROUND
	var is_water := PackedByteArray(); is_water.resize(W * H)
	var is_sea := PackedByteArray(); is_sea.resize(W * H)
	var is_stone := PackedByteArray(); is_stone.resize(W * H)
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			if d.get_cell_source_id(c) < 0:
				continue
			var idx := Defs.index_of(d.get_cell_atlas_coords(c))
			if idx >= 0 and idx < t.size():
				var draw_k: String = t[idx].draw
				if draw_k == "water":
					is_water[y * W + x] = 1
				elif draw_k == "stone":
					is_stone[y * W + x] = 1
				if t[idx].id == "sea":
					is_sea[y * W + x] = 1

	var sea_r := Sea.render_mask(is_water, is_sea, W, H)
	var bridges := _bridge_rects()
	var T := float(Defs.TILE)

	# 1. 崖沿撞河收头点：先在每个交汇点摆 3 块错落大石，把崖端彻底自然藏在护岸石堆后
	var map_root := g.get_parent()
	var cliff := map_root.get_node_or_null("高台") if map_root != null else null
	var placed_pos: Array[Vector2] = []
	if cliff != null and cliff.has_method("river_end_points"):
		var ends: PackedVector2Array = cliff.river_end_points()
		for ep in ends:
			_place_rock(ep + Vector2(-9.0, -4.0), 0, 0.25, false, placed_pos, bake)
			_place_rock(ep + Vector2(2.0, 5.0), 3, 0.24, true, placed_pos, bake)
			_place_rock(ep + Vector2(-11.0, 12.0), 1, 0.21, false, placed_pos, bake)

	# 2. 沿内陆河/池塘自然岸线（跳过海水区、石板码头边缘、桥面）确定性成组摆石与芦苇
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var idx := y * W + x
			if is_water[idx] == 1:
				continue
			# 紧贴石板广场的河岸保持干净石岸，不乱堆野石头
			if is_stone[idx] == 1:
				continue
			# 检查四周是否紧挨内陆河/池塘（非海）
			var dir := Vector2.ZERO
			var w_count := 0
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ni: int = (y + step.y) * W + (x + step.x)
				if is_water[ni] == 1 and (sea_r.is_empty() or sea_r[ni] == 0):
					dir += Vector2(step)
					w_count += 1
			if w_count == 0:
				continue

			var hval := _cell_hash(x, y, 17)
			if hval > bank_density:
				continue
			dir = dir.normalized()
			var jitter := Vector2((_cell_hash(x, y, 31) - 0.5) * 6.0, (_cell_hash(x, y, 47) - 0.5) * 6.0)
			var pos := (Vector2(x, y) + Vector2(0.5, 0.5)) * T + dir * 5.0 + jitter
			if _point_in_bridges(pos, bridges):
				continue
			if _too_close(pos, placed_pos, 15.0):
				continue

			# 80% 护岸石块（含成对大小石），20% 岸边水草芦苇
			var roll := _cell_hash(x, y, 73)
			if place_reeds and roll > 0.78 and ResourceLoader.exists(REED_PATH):
				var rpos := pos + Vector2(0.0, 2.0)
				var rsc := 0.21 + _cell_hash(x, y, 89) * 0.05
				var rflip := _cell_hash(x, y, 97) > 0.5
				_place_prop(rpos, REED_PATH, rsc, rflip, false)
				bake.append_array([rpos.x, rpos.y, 4.0, rsc, float(1 if rflip else 0)])
				placed_pos.append(pos)
			else:
				var rock_i := int(floor(_cell_hash(x, y, 59) * ROCK_PATHS.size())) % ROCK_PATHS.size()
				var sc := 0.17 + _cell_hash(x, y, 61) * 0.08
				var flip := _cell_hash(x, y, 67) > 0.5
				_place_rock(pos, rock_i, sc, flip, placed_pos, bake)
				# 35% 概率在旁边紧贴配一块小伴石，打破单块石头的机械感
				if _cell_hash(x, y, 103) < 0.35:
					var tangent := Vector2(-dir.y, dir.x) * (7.5 if flip else -7.5)
					var sub_pos := pos + tangent + dir * 2.5
					if not _point_in_bridges(sub_pos, bridges):
						_place_rock(sub_pos, (rock_i + 1) % ROCK_PATHS.size(), sc * 0.68, not flip, placed_pos, bake)

	baked_items = bake
	baked_hash = hash(d.tile_map_data)
	if _season != "spring":
		set_season(_season)


func _too_close(p: Vector2, pts: Array[Vector2], min_d: float) -> bool:
	var d2 := min_d * min_d
	for q in pts:
		if p.distance_squared_to(q) < d2:
			return true
	return false


func _place_rock(pos: Vector2, rock_idx: int, sc: float, flip: bool, placed_pos: Array[Vector2], bake: PackedFloat32Array) -> void:
	var k := clampi(rock_idx, 0, ROCK_PATHS.size() - 1)
	var path: String = ROCK_PATHS[k]
	_place_prop(pos, path, sc, flip, true)
	bake.append_array([pos.x, pos.y, float(k), sc, float((1 if flip else 0) | 2)])
	placed_pos.append(pos)


func _place_prop(pos: Vector2, spring_path: String, sc: float, flip: bool, add_shadow: bool) -> void:
	var tex := _load_tex(spring_path)
	if tex == null:
		return
	if add_shadow and _shadow_tex != null:
		var sh := Sprite2D.new()
		sh.texture = _shadow_tex
		sh.position = pos + Vector2(1.0, 2.0)
		var rw := tex.get_width() * sc
		sh.scale = Vector2(maxf(0.4, rw / 26.0), maxf(0.35, rw / 38.0))
		sh.z_index = -1
		_container.add_child(sh)
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = false
	sp.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height() * 0.78)
	sp.scale = Vector2(-sc if flip else sc, sc)
	sp.position = pos
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_container.add_child(sp)
	_sprites.append({"sprite": sp, "spring_path": spring_path})


static func _cell_hash(x: int, y: int, seed_v: int) -> float:
	var h := absi((x * 73856093) ^ (y * 19349663) ^ (seed_v * 83492791))
	return float(h % 10000) / 10000.0
