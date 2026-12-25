@tool
extends Node2D
## 高台（崖套件）：读子节点“高台数据”（编辑器里用 tilesets/cliff_data.tres 涂哪些格是高出来的台子顶面），
## 按每格四周有没有台子，自动摆上北沿、东西两侧、南面石壁（顶面最下一格是草沿，下面两格是石壁）、凸角、内凹角。
## 套件图 assets/map_format/cliff_kit/<季节>/cliff_kit.png 由 cliff_kit.gd 切出来，排法见 KIT。
## 挡路：台子四周一圈和石壁两格挡路。台阶的通行由地图“改写·走路”层配置。
## 北沿内凹角和一格宽的台子用补图图集。显示层不存进场景文件。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const PX := 64
const ART := "res://assets/map_format/cliff_kit/spring/cliff_kit.png"
const EXTRA_ART := "res://assets/map_format/cliff_kit/spring/cliff_extra.png"
## 套件图里的件：size 几格，at 在套件图里的位置，flip 左右翻（翻出另一边的内凹角、直段的镜像）。
## 每件从 ChatGPT 画的整块高台上哪里切下来，见 cliff_kit.gd 的 RECTS。
const KIT := {
	"nw": {"size": Vector2i(1, 1), "at": Vector2i(0, 0)},
	"n": {"size": Vector2i(6, 1), "at": Vector2i(1, 0)},
	"n_m": {"size": Vector2i(6, 1), "at": Vector2i(7, 0), "flip": true},
	"ne": {"size": Vector2i(1, 1), "at": Vector2i(13, 0)},
	"e": {"size": Vector2i(1, 1), "at": Vector2i(14, 0)},
	"e_c": {"size": Vector2i(1, 1), "at": Vector2i(15, 0)},
	"w_c": {"size": Vector2i(1, 1), "at": Vector2i(16, 0), "flip": true},
	"sw": {"size": Vector2i(1, 3), "at": Vector2i(0, 1)},
	"s": {"size": Vector2i(6, 3), "at": Vector2i(1, 1)},
	"s_m": {"size": Vector2i(6, 3), "at": Vector2i(7, 1), "flip": true},
	"se": {"size": Vector2i(1, 3), "at": Vector2i(13, 1)},
	"cw": {"size": Vector2i(1, 3), "at": Vector2i(14, 1)},
	"ce": {"size": Vector2i(1, 3), "at": Vector2i(15, 1), "flip": true},
	"w": {"size": Vector2i(1, 2), "at": Vector2i(16, 1)},
}
const KIT_SIZE := Vector2i(17, 4)
const EXTRA_SIZE := Vector2i(8, 3)
const NORTH_INSIDE_NE := Vector2i(0, 0)
const NORTH_INSIDE_NW := Vector2i(1, 0)
const NORTH_INSIDE_BOTH := Vector2i(2, 0)
const NARROW_NORTH := Vector2i(3, 0)
const NARROW_MIDDLE := Vector2i(4, 0)
const NARROW_SOUTH := Vector2i(5, 0)
const NARROW_SINGLE := Vector2i(6, 0)
const STAIR_SOUTH := Vector2i(7, 0)

@export var kit_tex: Texture2D:
	set(v):
		kit_tex = v
		_reset_layer()
@export var south_stairs: Array[Vector2i] = []:
	set(value):
		south_stairs = value
		queue_rebuild()

var _layer: TileMapLayer
var _season := "spring"
var _blocked := {}
var _queued := false
var _visual_dirty := true
var _last := PackedByteArray()


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	rebuild()


## 编辑器里涂数据层不发信号，每 0.25 秒比一次数据，变了就重摆。
func _process(_d: float) -> void:
	if Engine.get_process_frames() % 15 == 0 and data_layer() != null and data_layer().tile_map_data != _last:
		rebuild()


func data_layer() -> TileMapLayer:
	for c in get_children():
		if c is TileMapLayer:
			return c
	return null


## 游戏修改明确置脏；隐藏地图积累到再次显示才重建，编辑器继续轮询。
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


## 高台四周和石壁挡路的格（没进场景树、还没摆过时现算一遍）。
func blocked_cells() -> Dictionary:
	if data_layer() != null and data_layer().tile_map_data != _last:
		rebuild()
	return _blocked


func rebuild() -> void:
	_queued = false
	_visual_dirty = false
	var data := data_layer()
	if data == null:
		return
	_last = data.tile_map_data
	_blocked.clear()
	var top := {}
	for c in data.get_used_cells():
		top[c] = true
	_ensure_layer()
	if _layer != null:
		_layer.clear()
	for c in top:
		var n := top.has(c + Vector2i.UP)
		var s := top.has(c + Vector2i.DOWN)
		var w := top.has(c + Vector2i.LEFT)
		var e := top.has(c + Vector2i.RIGHT)
		if not (n and s and w and e):
			_blocked[c] = true
		if not s:
			var piece := "sw" if not w else ("se" if not e else ("cw" if top.has(c + Vector2i(-1, 1)) else ("ce" if top.has(c + Vector2i(1, 1)) else "")))
			var col := 0
			if piece == "":
				var k := posmod(c.x, 12)
				piece = "s" if k < 6 else "s_m"
				col = k % 6
			for r in 3:
				_put(c + Vector2i(0, r), piece, Vector2i(col, r))
				_blocked[c + Vector2i(0, r)] = true
		elif not n:
			if not w:
				_put(c, "nw", Vector2i.ZERO)
			elif not e:
				_put(c, "ne", Vector2i.ZERO)
			else:
				var k := posmod(c.x, 12)
				_put(c, "n" if k < 6 else "n_m", Vector2i(k % 6, 0))
		elif not w:
			if top.has(c + Vector2i(-1, -1)):
				_put(c, "w_c", Vector2i.ZERO)
			else:
				_put(c, "w", Vector2i(0, posmod(c.y, 2)))
		elif not e:
			_put(c, "e_c" if top.has(c + Vector2i(1, -1)) else "e", Vector2i.ZERO)

	if _layer != null and _layer.tile_set.has_source(1):
		_draw_extra_pieces(top)


func _draw_extra_pieces(top: Dictionary) -> void:
	for c: Vector2i in top:
		var n := top.has(c + Vector2i.UP)
		var s := top.has(c + Vector2i.DOWN)
		var w := top.has(c + Vector2i.LEFT)
		var e := top.has(c + Vector2i.RIGHT)
		if not w and not e:
			if not s:
				_put_extra_column(c, NARROW_SOUTH if n else NARROW_SINGLE)
			else:
				_layer.set_cell(c, 1, NARROW_MIDDLE if n else NARROW_NORTH)
		elif n and w and e and not s and c in south_stairs:
			_put_extra_column(c, STAIR_SOUTH)
		elif n and s and w and e:
			var ne_open := not top.has(c + Vector2i(1, -1))
			var nw_open := not top.has(c + Vector2i(-1, -1))
			if ne_open or nw_open:
				var piece := NORTH_INSIDE_BOTH if ne_open and nw_open else (NORTH_INSIDE_NE if ne_open else NORTH_INSIDE_NW)
				_layer.set_cell(c, 1, piece)


func _put_extra_column(cell: Vector2i, atlas: Vector2i) -> void:
	for row in 3:
		var offset := Vector2i(0, row)
		_layer.set_cell(cell + offset, 1, atlas + offset)


func _put(c: Vector2i, piece: String, offset: Vector2i) -> void:
	if _layer != null:
		_layer.set_cell(c, 0, KIT[piece].at + offset)


func _ensure_layer() -> void:
	if kit_tex == null and ResourceLoader.exists(ART):
		kit_tex = load(ART)
	if _layer != null or kit_tex == null:
		return
	var ts := TileSet.new()
	ts.tile_size = Vector2i(PX, PX)
	ts.add_source(_atlas(kit_tex, KIT_SIZE), 0)
	var extra := _season_path(EXTRA_ART, _season)
	if ResourceLoader.exists(extra):
		ts.add_source(_atlas(load(extra), EXTRA_SIZE), 1)
	_layer = TileMapLayer.new()
	_layer.tile_set = ts
	_layer.scale = Vector2.ONE / Defs.PPU
	_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_layer, false, Node.INTERNAL_MODE_FRONT)


func _atlas(texture: Texture2D, size: Vector2i) -> TileSetAtlasSource:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(PX, PX)
	for y in size.y:
		for x in size.x:
			atlas.create_tile(Vector2i(x, y))
	return atlas


func _reset_layer() -> void:
	if _layer != null:
		_layer.free()
		_layer = null
		queue_rebuild()


func _season_path(spring_path: String, season: String) -> String:
	var path := spring_path.replace("/spring/", "/%s/" % season)
	return path if ResourceLoader.exists(path) else spring_path


## 换季：套件图换成 cliff_kit/<季节>/ 里的同名图（没有就照用春天的）。返回 (换了, 缺)。
func set_season(season: String) -> Vector2i:
	var path := _season_path(ART, season)
	var changed := _season != season
	_season = season
	if kit_tex == null or kit_tex.resource_path != path:
		kit_tex = load(path) if ResourceLoader.exists(path) else null
	elif changed:
		_reset_layer()
	return Vector2i(1 if path != ART else 0, 1 if season != "spring" and path == ART else 0)
