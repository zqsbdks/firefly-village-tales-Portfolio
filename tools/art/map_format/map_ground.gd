@tool
extends Node2D
## 地面显示：读第一个子节点（数据层 TileMapLayer：每格一块，表示这格是哪种地面，编辑器里直接画），
## 按四角拼接生成几层真图块——显示格比数据格错半格，每块的四个角落在四个数据格的中心，按四个角是什么选图块。
## 纹理按世界坐标铺（ground_tile.gdshader、water_tile.gdshader）。数据层一改就重画：编辑器里画、游戏里直接改格子，
## 编辑器每 0.25 秒比一次数据层；游戏直接改格后调用 map_root.mark_visual_dirty，走地图接口会自动置脏。
## 生成的显示层是内部节点，不存进场景文件。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const GROUND_SHADER := preload("res://tools/art/map_format/ground_tile.gdshader")
const WATER_SHADER := preload("res://tools/art/map_format/water_tile.gdshader")
const Sea := preload("res://tools/art/map_format/map_sea.gd")
const FLOOR_ATLASES := {
	"tile_11_3": "res://assets/items/tile/tile_11_3_edges.png",
}
const FLOOR_NEIGHBORS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## draw 名 → 编号（0 = 这格没有）。
const DRAW := {"base": 1, "lush": 2, "dirt": 3, "stone": 4, "water": 5}

@export var size := Vector2i(110, 86)
## 用哪张类型表：ground 地面（没画的格当草）、floor 玩家地砖、tilled 耕地（没画的格就是没有）。
@export_enum("ground", "floor", "tilled") var table := "ground"
## 海边礁石底边的椭圆（中心 x、y，半宽、半高，世界单位；build_map_art 摆礁石时记，2026-11-17），海面层用来做浪拍石头。
@export var sea_rocks := PackedVector4Array()
@export var grass_tex: Texture2D:
	set(v):
		grass_tex = v
		_update_materials()
@export var dirt_tex: Texture2D:
	set(v):
		dirt_tex = v
		_update_materials()
@export var stone_tex: Texture2D:
	set(v):
		stone_tex = v
		_update_materials()
@export var water_tex: Texture2D:
	set(v):
		water_tex = v
		_update_materials()
## 水面、水岸的 16 块形状图（4×4，每块 64 像素，按四角编号排）：土岸一套、石岸一套（水的种类表里 bank 决定用哪套；
## 没有石岸图时石岸的水也用土岸）。
@export var water_mask: Texture2D:
	set(v):
		water_mask = v
		_set_layer_texture("water", v)
@export var water_edge: Texture2D:
	set(v):
		water_edge = v
		_set_layer_texture("shore", v)
@export var stone_water_mask: Texture2D:
	set(v):
		stone_water_mask = v
		_set_layer_texture("water_stone", v)
@export var stone_water_edge: Texture2D:
	set(v):
		stone_water_edge = v
		_set_layer_texture("shore_stone", v)
## 草地、泥路、石板贴图在地上铺多大（世界单位，贴图重复一次的高；宽另乘 tex_aspect）。默认 128；贴图按每格 64 像素画时设成贴图高 ÷ 4 才一像素对一像素。
@export var tex_world := 128.0:
	set(v):
		tex_world = v
		_update_materials()
## 贴图宽高比（宽÷高，横向铺 tex_world×它）和镜像平铺（边缘接不上的大贴图隔一次翻过来铺，不出直缝）。2026-11-23 商店街第二版的
## 1536×1024 大贴图用 tex_world 256、宽高比 1.5、镜像（和试验图一样一像素对一像素）；默认 1、不镜像。
@export var tex_aspect := 1.0:
	set(v):
		tex_aspect = v
		_update_materials()
## 泥路贴图单独的铺设大小与宽高比（0 = 沿用 tex_world / tex_aspect；2026-11-24 商店街公园小路 256×256 正方形图块用 64、1.0）。
@export var dirt_tex_world := 0.0:
	set(v):
		dirt_tex_world = v
		_update_materials()
@export var dirt_tex_aspect := 0.0:
	set(v):
		dirt_tex_aspect = v
		_update_materials()
@export var tex_mirror := false:
	set(v):
		tex_mirror = v
		_update_materials()
## 泥路颜色倍数。
@export var dirt_tint := Color(1, 1, 1):
	set(v):
		dirt_tint = v
		_update_materials()
## 深草层的浓度（2026-11-15 地图检查 地图-04）：冬天草地纹理换成雪，深草的青色乘上去成了浅蓝方块，
## 冬天由 map_root.set_season 设成 0（雪把深草盖住，和周围雪地连成一片），别的季节 1。不存进场景。
var lush_amount := 1.0:
	set(v):
		lush_amount = v
		_update_materials()
## 耕地的干土、湿土贴图（和正式农场同一套：assets/samples/sample_20261030/soil_*_tile.png）。
@export var soil_dry_tex: Texture2D:
	set(v):
		soil_dry_tex = v
		_update_materials()
@export var soil_wet_tex: Texture2D:
	set(v):
		soil_wet_tex = v
		_update_materials()

var _layers := {}
var _mats := {}
var _queued := false
var _visual_dirty := true
var _last_data := PackedByteArray()
var _poll := 0.0
static var _shape_cache := {}
static var _full_tile: Texture2D


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	rebuild()


func _process(delta: float) -> void:
	_poll += delta
	if _poll < 0.25:
		return
	_poll = 0.0
	var data := data_layer()
	if data != null and data.tile_map_data != _last_data:
		queue_rebuild()


func data_layer() -> TileMapLayer:
	for c in get_children():
		if c is TileMapLayer:
			return c
	return null


func types() -> Array:
	return Defs.GROUND if table == "ground" else (Defs.FLOOR if table == "floor" else Defs.TILLED)


## 这格的类型（表里那一行），没画返回空字典。
func type_at(c: Vector2i) -> Dictionary:
	var data := data_layer()
	if data == null or data.get_cell_source_id(c) < 0:
		return {}
	var i := Defs.index_of(data.get_cell_atlas_coords(c))
	var t := types()
	return t[i] if i >= 0 and i < t.size() else {}


func _has_hybrid_ground() -> bool:
	if table != "ground":
		return false
	var hp := get_node_or_null("手绘底图")
	if hp != null and hp.visible:
		if hp.has_method("is_active"):
			if bool(hp.call("is_active")):
				return true
		else:
			return true
	var h := get_node_or_null("混合地面")
	return h != null and h.visible


## 游戏修改明确置脏；隐藏地图积累到再次显示才重建，编辑器继续轮询。
func queue_rebuild() -> void:
	_visual_dirty = true
	for n in ["混合地面", "混合水岸"]:
		var ch := get_node_or_null(n)
		if ch != null and ch.has_method("queue_rebuild"):
			ch.queue_rebuild()
	if _queued or not is_inside_tree() or not is_visible_in_tree():
		return
	_queued = true
	_flush_queued.call_deferred()

func _flush_queued() -> void:
	_queued = false
	if is_visible_in_tree(): flush_visual_changes()

func flush_visual_changes() -> void:
	if _visual_dirty: rebuild()
	for n in ["混合地面", "混合水岸"]:
		var ch := get_node_or_null(n)
		if ch != null and ch.has_method("flush_visual_changes"):
			ch.flush_visual_changes()


func rebuild() -> void:
	_queued = false
	_visual_dirty = false
	var data := data_layer()
	if data == null:
		return
	_last_data = data.tile_map_data
	if _has_hybrid_ground():
		for l in _layers.values():
			l.clear()
		var W0 := size.x
		var H0 := size.y
		var t0 := types()
		var water0 := PackedByteArray(); water0.resize(W0 * H0)
		var sea0 := PackedByteArray(); sea0.resize(W0 * H0)
		var hard0 := PackedByteArray(); hard0.resize(W0 * H0)
		for y in H0:
			for x in W0:
				var c := Vector2i(x, y)
				if data.get_cell_source_id(c) >= 0:
					var i := Defs.index_of(data.get_cell_atlas_coords(c))
					if i >= 0 and i < t0.size():
						var dk: String = t0[i].draw
						if dk == "water": water0[y * W0 + x] = 1
						elif dk == "stone": hard0[y * W0 + x] = 1
						if t0[i].id == "sea": sea0[y * W0 + x] = 1
		var sea_r0 := Sea.render_mask(water0, sea0, W0, H0)
		Sea.apply(self, water0, sea_r0, hard0, W0, H0, float(Defs.TILE), water_tex, dirt_tex, dirt_tint, sea_rocks)
		var hp := get_node_or_null("手绘底图")
		if hp != null and hp.has_method("_sync_fallback_visibility"):
			hp._sync_fallback_visibility()
		return
	_ensure_layers()
	for l in _layers.values():
		l.clear()
	if table != "ground":
		_rebuild_patches(data)
		return
	var W := size.x
	var H := size.y
	var t := types()
	var draw := PackedByteArray()
	draw.resize(W * H)
	var bank := PackedByteArray()
	bank.resize(W * H)
	var sea := PackedByteArray()
	sea.resize(W * H)
	var hard := PackedByteArray()
	hard.resize(W * H)
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			var k := 1 if table == "ground" else 0
			if data.get_cell_source_id(c) >= 0:
				var i := Defs.index_of(data.get_cell_atlas_coords(c))
				if i >= 0 and i < t.size():
					k = DRAW[t[i].draw]
					sea[y * W + x] = 1 if t[i].id == "sea" else 0
					hard[y * W + x] = 1 if t[i].draw == "stone" else 0
			draw[y * W + x] = k
			if k == 5:
				var bank_i := 0
				if data.get_cell_source_id(c) >= 0:
					var ti := Defs.index_of(data.get_cell_atlas_coords(c))
					if ti >= 0 and ti < t.size() and t[ti].get("bank", "土") == "石" and _layers.has("water_stone"):
						bank_i = 1
				bank[y * W + x] = bank_i
	# 和河、海连成一片的浅水（池塘种类）是河边的浅水，跟着河画泥岸，交界处不再多出一道岸（2026-11-08）；单独的池塘照旧石岸。
	var seen := PackedByteArray()
	seen.resize(W * H)
	for start in W * H:
		if draw[start] != 5 or seen[start] == 1:
			continue
		var comp: Array[int] = [start]
		seen[start] = 1
		var head := 0
		var muddy := false
		while head < comp.size():
			var i: int = comp[head]
			head += 1
			if bank[i] == 0:
				muddy = true
			var cx := i % W
			var cy := i / W
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = cx + d.x
				var ny: int = cy + d.y
				if nx < 0 or ny < 0 or nx >= W or ny >= H:
					continue
				var j := ny * W + nx
				if draw[j] == 5 and seen[j] == 0:
					seen[j] = 1
					comp.append(j)
		if muddy:
			for i in comp:
				bank[i] = 0
	# 海（2026-11-16）：海和贴着海的水格不画逐格水面、水岸，地面在它下面铺沙（海底），上面盖一整张海面（map_sea.gd）。
	var water := PackedByteArray()
	water.resize(W * H)
	for i in W * H:
		water[i] = 1 if draw[i] == 5 else 0
	var sea_r := Sea.render_mask(water, sea, W, H)
	var land := draw
	if not sea_r.is_empty():
		land = draw.duplicate()
		for i in W * H:
			if sea_r[i] == 1:
				land[i] = 3
	Sea.apply(self, water, sea_r, hard, W, H, float(Defs.TILE), water_tex, dirt_tex, dirt_tint, sea_rocks)
	# 深草层：深草格，加上挨着深草的路面格（深草伸到路面底下，路边起伏时露出来的是深草，不是一道浅色缝）。
	var lush := PackedByteArray()
	lush.resize(W * H)
	for y in H:
		for x in W:
			var v := land[y * W + x]
			var l := v == 2
			if v == 3 or v == 4:
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var nx: int = x + dx
						var ny: int = y + dy
						if nx >= 0 and ny >= 0 and nx < W and ny < H and land[ny * W + nx] == 2:
							l = true
			lush[y * W + x] = 1 if l else 0
	# 深水：四周八格都是水的水格（离岸一格以上）。
	var deep := PackedByteArray()
	deep.resize(W * H)
	for y in H:
		for x in W:
			var d := draw[y * W + x] == 5 and (sea_r.is_empty() or sea_r[y * W + x] == 0)
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if d and _at(draw, x + dx, y + dy) != 5:
						d = false
			deep[y * W + x] = 1 if d else 0
	if _layers.has("base"):
		for y in H:
			for x in W:
				_layers.base.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	for y in H + 1:
		for x in W + 1:
			var cell := Vector2i(x, y)
			var k := [_at(draw, x - 1, y - 1), _at(draw, x, y - 1), _at(draw, x - 1, y), _at(draw, x, y)]
			var kl := k if sea_r.is_empty() else [_at(land, x - 1, y - 1), _at(land, x, y - 1), _at(land, x - 1, y), _at(land, x, y)]
			if _layers.has("lush"):
				var i := _at(lush, x - 1, y - 1) * 8 + _at(lush, x, y - 1) * 4 + _at(lush, x - 1, y) * 2 + _at(lush, x, y)
				if i > 0:
					_layers.lush.set_cell(cell, 0, Vector2i(i % 4, i / 4))
			if _layers.has("dirt"):
				var i := 0
				for v in kl:
					i = i * 3 + (2 if v == 4 else (1 if v == 3 else 0))
				if i > 0:
					_layers.dirt.set_cell(cell, 0, Vector2i(i % 9, i / 9))
			if _layers.has("stone"):
				var i := 0
				for v in kl:
					i = i * 2 + (1 if v == 4 else 0)
				if i > 0:
					_layers.stone.set_cell(cell, 0, Vector2i(i % 4, i / 4))
			if _layers.has("deep"):
				var i := _at(deep, x - 1, y - 1) * 8 + _at(deep, x, y - 1) * 4 + _at(deep, x - 1, y) * 2 + _at(deep, x, y)
				if i > 0:
					_layers.deep.set_cell(cell, 0, Vector2i(i % 4, i / 4))
			# 四个角里没有一个是“不画成海”的水：这块归海面画
			var own_water := sea_r.is_empty()
			if not own_water:
				for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
					var qx := clampi(x + d.x, 0, W - 1)
					var qy := clampi(y + d.y, 0, H - 1)
					if draw[qy * W + qx] == 5 and sea_r[qy * W + qx] == 0:
						own_water = true
			if _layers.has("water") and own_water:
				var b4 := [_at(bank, x - 1, y - 1), _at(bank, x, y - 1), _at(bank, x - 1, y), _at(bank, x, y)]
				for style in [0, 1]:
					var i := 0
					for n in 4:
						i = i * 2 + (1 if k[n] == 5 and b4[n] == style else 0)
					if i > 0:
						var wl: TileMapLayer = _layers.water if style == 0 else _layers.water_stone
						var sl: TileMapLayer = _layers.shore if style == 0 else _layers.shore_stone
						wl.set_cell(cell, 0, Vector2i(i % 4, i / 4))
						if i != 15:
							sl.set_cell(cell, 0, Vector2i(i % 4, i / 4))


## 越界：地面取边上的格（地图边上的形状不缺角），玩家地砖、耕地算空。
func _at(arr: PackedByteArray, x: int, y: int) -> int:
	if table == "ground":
		x = clampi(x, 0, size.x - 1)
		y = clampi(y, 0, size.y - 1)
	elif x < 0 or y < 0 or x >= size.x or y >= size.y:
		return 0
	return arr[y * size.x + x]


func _ensure_layers() -> void:
	if not _layers.is_empty():
		return
	var draws := {}
	for e in types():
		draws[e.draw] = true
	_make_materials()
	# 玩家地砖每种一层。手画收边和数据格对齐，其余照旧按错半格的圆角图块拼。
	if table == "floor":
		for e in Defs.FLOOR:
			if FLOOR_ATLASES.has(e.id):
				_add_layer(e.id, load(FLOOR_ATLASES[e.id]), 4, 16, _floor_material(e), false)
			else:
				_add_layer(e.id, patch_shapes(), 4, 16, _floor_material(e), true)
		return
	if table == "tilled":
		_add_layer("till", soil_shapes(), 9, 81, _mats.till, true)
		return
	if draws.has("base"):
		_add_layer("base", _full(), 1, 1, _mats.base, false)
	if draws.has("lush"):
		_add_layer("lush", shapes(2), 4, 16, _mats.lush, true)
	if draws.has("dirt") or draws.has("stone"):
		_add_layer("dirt", shapes(3), 9, 81, _mats.dirt, true)
	if draws.has("stone"):
		_add_layer("stone", shapes(2), 4, 16, _mats.stone, true)
	if draws.has("water") and water_mask != null and water_edge != null:
		_add_layer("water", water_mask, 4, 16, _mats.water, true)
		if stone_water_mask != null and stone_water_edge != null:
			_add_layer("water_stone", stone_water_mask, 4, 16, _mats.water, true)
		_add_layer("deep", shapes(2), 4, 16, _mats.deep, true)
		_add_layer("shore", water_edge, 4, 16, null, true)
		if stone_water_mask != null and stone_water_edge != null:
			_add_layer("shore_stone", stone_water_edge, 4, 16, null, true)


## 玩家地砖、耕地：每个显示格按四个角（四个数据格）选块。地砖每种一层（角上是这种地砖为 1），耕地一层（角上 0 没有、1 干、2 湿）。
func _rebuild_patches(data: TileMapLayer) -> void:
	var W := size.x
	var H := size.y
	var t := types()
	var ids := PackedStringArray()
	ids.resize(W * H)
	for c in data.get_used_cells():
		if c.x >= 0 and c.y >= 0 and c.x < W and c.y < H:
			var i := Defs.index_of(data.get_cell_atlas_coords(c))
			if i >= 0 and i < t.size():
				ids[c.y * W + c.x] = t[i].id
	var at := func(x: int, y: int) -> String:
		return ids[y * W + x] if x >= 0 and y >= 0 and x < W and y < H else ""
	# 2026-11-13 卡顿修复：原来把 (W+1)×(H+1) 个显示格全扫一遍（农场约一万格、每格查四角，锄一下地重建约 20 毫秒）。
	# 显示格四个角都空的跳过，所以只有挨着有数据格的显示格（数据格的右、下、右下）才可能有图块：只扫这些，结果一样。
	var candidates := {}
	for c: Vector2i in data.get_used_cells():
		if c.x >= 0 and c.y >= 0 and c.x < W and c.y < H:
			var id: String = at.call(c.x, c.y)
			if table == "floor" and FLOOR_ATLASES.has(id):
				var mask := 0
				for bit in FLOOR_NEIGHBORS.size():
					var neighbor: Vector2i = c + FLOOR_NEIGHBORS[bit]
					if at.call(neighbor.x, neighbor.y) == id:
						mask |= 1 << bit
				_layers[id].set_cell(c, 0, Vector2i(mask % 4, mask / 4))
				continue
			for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				candidates[c + d] = true
	for cell: Vector2i in candidates:
		var x := cell.x
		var y := cell.y
		var k: Array = [at.call(x - 1, y - 1), at.call(x, y - 1), at.call(x - 1, y), at.call(x, y)]
		if k == ["", "", "", ""]:
			continue
		if table == "floor":
			for e in Defs.FLOOR:
				if FLOOR_ATLASES.has(e.id):
					continue
				var i := 0
				for v in k:
					i = i * 2 + (1 if v == e.id else 0)
				if i > 0:
					_layers[e.id].set_cell(cell, 0, Vector2i(i % 4, i / 4))
		else:
			var i := 0
			for v in k:
				i = i * 3 + (2 if v == "tilled_wet" else (1 if v == "tilled" else 0))
			_layers.till.set_cell(cell, 0, Vector2i(i % 9, i / 9))


## 圆角方块的形状（和正式农场耕地 soil_hd.gdshader 的 patch_alpha 同一个圆角方块）：点在格内的位置（0～1），
## 返回到方块边的带符号距离（格为单位，方块里面为负）。方块比格子每边收 0.04 格，转角半径 0.14 格。
static func patch_sd(point: Vector2) -> float:
	if point.x < 0.0 or point.y < 0.0 or point.x > 1.0 or point.y > 1.0:
		return 1.0
	var q := (point - Vector2(0.5, 0.5)).abs() - Vector2(0.32, 0.32)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 0.14


## 一格里某点到合并后的方块边的带符号距离（同 soil_hd.gdshader 的 soil_at）：mask 是这格周围有没有同种格
## （上 1、右 2、下 4、左 8、左上 16、右上 32、右下 64、左下 128），挨着的一边接上，四面都接而斜角没有时留一个小缺口。
static func merged_sd(cell: Vector2, mask: int) -> float:
	var left := cell.x < 0.5
	var top := cell.y < 0.5
	var across_x := (mask & (8 if left else 2)) != 0
	var across_y := (mask & (1 if top else 4)) != 0
	var diagonal := (16 if left else 32) if top else (128 if left else 64)
	if across_x and across_y:
		if (mask & diagonal) == 0:
			var corner := (cell - Vector2(0.0 if left else 1.0, 0.0 if top else 1.0)).abs()
			return -patch_sd(Vector2(0.5, 0.5) + corner * 4.5) / 4.5
		return -1.0
	var edge := cell
	if across_x:
		edge.x = 0.5
	if across_y:
		edge.y = 0.5
	return patch_sd(edge)


## 显示格里一个像素落在哪个数据格（0 左上、1 右上、2 左下、3 右下）、在那一格里的位置，以及那一格的 mask（只用到四角里的格）。
static func _quadrant(px: int, py: int, present: Array) -> Array:
	var u := (px + 0.5) / Defs.PX
	var v := (py + 0.5) / Defs.PX
	var q := (0 if u < 0.5 else 1) + (0 if v < 0.5 else 2)
	var cell := Vector2(u + 0.5 if u < 0.5 else u - 0.5, v + 0.5 if v < 0.5 else v - 0.5)
	var tl: bool = present[0]
	var tr: bool = present[1]
	var bl: bool = present[2]
	var br: bool = present[3]
	var mask := 0
	match q:
		0:
			mask = (2 if tr else 0) | (4 if bl else 0) | (64 if br else 0)
		1:
			mask = (8 if tl else 0) | (4 if br else 0) | (128 if bl else 0)
		2:
			mask = (1 if tl else 0) | (2 if br else 0) | (32 if tr else 0)
		3:
			mask = (1 if tr else 0) | (8 if bl else 0) | (16 if tl else 0)
	return [q, cell, mask]


## 地砖形状图块（16 块，4×4）：R = 0.5 + 到方块边的距离 / 16 世界单位（里面为正），着色器按它画路缘石、压边、草影。
static func patch_image() -> Image:
	var px := Defs.PX
	var img := Image.create(4 * px, 4 * px, false, Image.FORMAT_RGBA8)
	for idx in 16:
		var present := [(idx & 8) != 0, (idx & 4) != 0, (idx & 2) != 0, (idx & 1) != 0]
		for py in px:
			for pxx in px:
				var r := 0.0
				var info := _quadrant(pxx, py, present)
				if present[info[0]]:
					r = clampf(0.5 - merged_sd(info[1], info[2]), 0.0, 1.0)
				else:
					r = 0.0
				img.set_pixel((idx % 4) * px + pxx, (idx / 4) * px + py, Color(r, 0.0, 0.0, 1.0))
	return img


## 耕地形状图块（81 块，9×9，每个角 0 没有、1 干、2 湿）：照正式农场耕地的算法，预先算好每个像素的“角色”——
## R 有没有土（1/0），G 角色（0 土面、0.25 上沿亮边、0.5 两侧暗边、0.75 下沿土壁、1 土埂下的影子），
## B 土壁从上到下的明暗（0～1），A 湿不湿（1 湿、0.5 干；不用 0，免得压缩时丢掉颜色）。干湿只换贴图，不另起边。
static func soil_image() -> Image:
	var px := Defs.PX
	var img := Image.create(9 * px, 9 * px, false, Image.FORMAT_RGBA8)
	var k := 0.16
	for idx in 81:
		var states := []
		var rest := idx
		for n in 4:
			states.push_front(rest % 3)
			rest /= 3
		var present := states.map(func(st): return st > 0)
		for py in px:
			for pxx in px:
				var info := _quadrant(pxx, py, present)
				var q: int = info[0]
				var cell: Vector2 = info[1]
				var mask: int = info[2]
				var col := Color(0.0, 0.0, 0.0, 0.5)
				if present[q]:
					var soil := func(pt: Vector2) -> bool: return merged_sd(pt, mask) < 0.0
					col.a = 1.0 if states[q] == 2 else 0.5
					if soil.call(cell):
						col.r = 1.0
						if not soil.call(cell + Vector2(0.0, k)):
							var t := 0.0
							for i in range(1, 9):
								t += 1.0 if soil.call(cell + Vector2(0.0, k * i / 8.0)) else 0.0
							col.g = 0.75
							col.b = t / 8.0
						elif not soil.call(cell - Vector2(0.0, 0.07)):
							col.g = 0.25
						elif not (soil.call(cell - Vector2(0.05, 0.0)) and soil.call(cell + Vector2(0.05, 0.0))):
							col.g = 0.5
					elif soil.call(cell - Vector2(0.0, k * 0.8)):
						col.g = 1.0
						col.b = 1.0
				img.set_pixel((idx % 9) * px + pxx, (idx / 9) * px + py, col)
	return img


static func patch_shapes() -> Texture2D:
	return _cached_shape("patch_16.res", patch_image)


static func soil_shapes() -> Texture2D:
	return _cached_shape("soil_81.res", soil_image)


static func _cached_shape(file: String, make: Callable) -> Texture2D:
	if _shape_cache.has(file):
		return _shape_cache[file]
	var tex: Texture2D
	if ResourceLoader.exists(Defs.TILESETS + file):
		tex = load(Defs.TILESETS + file)
	else:
		tex = ImageTexture.create_from_image(make.call())
	_shape_cache[file] = tex
	return tex


func _add_layer(id: String, tex: Texture2D, cols: int, count: int, mat: Material, offset: bool) -> void:
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(Defs.PX, Defs.PX)
	var ts := TileSet.new()
	ts.tile_size = Vector2i(Defs.PX, Defs.PX)
	ts.add_source(src, 0)
	for i in count:
		src.create_tile(Vector2i(i % cols, i / cols))
		if mat != null:
			src.get_tile_data(Vector2i(i % cols, i / cols), 0).material = mat
	var layer := TileMapLayer.new()
	layer.name = id
	layer.tile_set = ts
	layer.scale = Vector2.ONE / Defs.PPU
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if mat != null:
		layer.material = mat
	if offset:
		layer.position = -Vector2(Defs.TILE, Defs.TILE) * 0.5
	add_child(layer, false, Node.INTERNAL_MODE_FRONT)
	_layers[id] = layer


func _make_materials() -> void:
	for id in ["base", "lush", "dirt", "stone", "till", "deep"]:
		var m := ShaderMaterial.new()
		m.shader = GROUND_SHADER
		m.set_shader_parameter("mode", ["base", "lush", "dirt", "stone", "till", "deep"].find(id))
		_mats[id] = m
	var w := ShaderMaterial.new()
	w.shader = WATER_SHADER
	_mats["water"] = w
	_update_materials()


func _floor_material(e: Dictionary) -> Material:
	var tex_path: String = str(e.get("tex", ""))
	if tex_path != "" and ResourceLoader.exists(tex_path):
		var m := ShaderMaterial.new()
		m.shader = GROUND_SHADER
		m.set_shader_parameter("mode", 6 if FLOOR_ATLASES.has(e.id) else 3)
		m.set_shader_parameter("stone_tex", load(tex_path))
		m.set_shader_parameter("stone_world", Defs.TILE)
		m.set_shader_parameter("kerb", 0.0)
		return m
	return _mats[e.draw]


func _update_materials() -> void:
	if _mats.is_empty():
		return
	for id in ["base", "lush", "dirt", "stone", "till"]:
		var m: ShaderMaterial = _mats[id]
		m.set_shader_parameter("grass_tex", grass_tex)
		m.set_shader_parameter("dirt_tex", dirt_tex)
		m.set_shader_parameter("stone_tex", stone_tex)
		m.set_shader_parameter("dirt_tint", Vector3(dirt_tint.r, dirt_tint.g, dirt_tint.b))
		for k in ["grass_world", "stone_world"]:
			m.set_shader_parameter(k, tex_world)
		m.set_shader_parameter("dirt_world", dirt_tex_world if dirt_tex_world > 0.0 else tex_world)
		m.set_shader_parameter("tex_aspect", tex_aspect)
		m.set_shader_parameter("dirt_aspect", dirt_tex_aspect)
		m.set_shader_parameter("tex_mirror", tex_mirror)
		m.set_shader_parameter("soil_dry", soil_dry_tex)
		m.set_shader_parameter("soil_wet", soil_wet_tex)
	_mats.lush.set_shader_parameter("lush_amount", lush_amount)
	_mats.water.set_shader_parameter("water_tex", water_tex)
	for c in get_children(true):
		if c.name == Sea.NODE or c.name == Sea.NODE_FX:
			c.material.set_shader_parameter("water_tex", water_tex)
			c.material.set_shader_parameter("sand_tex", dirt_tex)


func _set_layer_texture(id: String, tex: Texture2D) -> void:
	if _layers.has(id) and tex != null:
		var ts: TileSet = _layers[id].tile_set
		(ts.get_source(0) as TileSetAtlasSource).texture = tex


func _full() -> Texture2D:
	if _full_tile == null:
		var img := Image.create(Defs.PX, Defs.PX, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_full_tile = ImageTexture.create_from_image(img)
	return _full_tile


## 形状图块：states = 2 时 16 块（4×4，R = 四角是/否的双线性值）；states = 3 时 81 块（9×9，泥路层：
## 每个角 0 没有、1 泥路、2 石板，R = 是路面的双线性值，G = 是石板的双线性值）。先读 build_format_tilesets.gd 存好的，没有就现算。
static func shapes(states: int) -> Texture2D:
	if _shape_cache.has(states):
		return _shape_cache[states]
	var path := Defs.TILESETS + ("shapes_16.res" if states == 2 else "shapes_81.res")
	var tex: Texture2D
	if ResourceLoader.exists(path):
		tex = load(path)
	else:
		tex = ImageTexture.create_from_image(shape_image(states))
	_shape_cache[states] = tex
	return tex


static func shape_image(states: int) -> Image:
	var cols := 4 if states == 2 else 9
	var n := cols * cols
	var px := Defs.PX
	var bytes := PackedByteArray()
	bytes.resize(cols * px * cols * px * 4)
	var w := PackedFloat32Array()
	w.resize(px)
	for i in px:
		w[i] = (i + 0.5) / px
	for idx in n:
		var corners := []
		var rest := idx
		for k in 4:
			corners.push_front(rest % states)
			rest /= states
		var r := []
		var g := []
		for s in corners:
			r.append(1.0 if s > 0 else 0.0)
			g.append(1.0 if s == 2 else 0.0)
		var ox := (idx % cols) * px
		var oy := (idx / cols) * px
		for yy in px:
			var v := w[yy]
			var rt: float = r[0] * (1.0 - v) + r[2] * v
			var rb: float = r[1] * (1.0 - v) + r[3] * v
			var gt: float = g[0] * (1.0 - v) + g[2] * v
			var gb: float = g[1] * (1.0 - v) + g[3] * v
			var row := ((oy + yy) * cols * px + ox) * 4
			for xx in px:
				var u := w[xx]
				var o := row + xx * 4
				bytes[o] = roundi((rt * (1.0 - u) + rb * u) * 255.0)
				bytes[o + 1] = roundi((gt * (1.0 - u) + gb * u) * 255.0)
				bytes[o + 3] = 255
	return Image.create_from_data(cols * px, cols * px, false, Image.FORMAT_RGBA8, bytes)
