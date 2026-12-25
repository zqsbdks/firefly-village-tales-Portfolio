@tool
extends Node2D
## 室内的墙纸和地板：读地图的“房间”层（每格是墙纸区 n 或地板区 n），把每个区当前选的墙纸、地板画出来。
## 墙纸是一格宽的竖条（从上到下三块：墙顶、墙面、带踢脚线的墙脚），按列铺满墙纸区，墙纸区最上一格用墙顶、最下一格用墙脚；
## 地板按世界坐标铺无缝纹理（同地面的 ground_tile.gdshader，每世界单位 4 像素：128 像素的图 2 格一循环）。换墙纸、换地板按区换（map_root.gd 的 set_room_style）。
## 墙纸、地板的种类见 map_defs.gd 的 WALLPAPERS、INDOOR_FLOORS（名字照游戏档案的家具墙纸）。生成的显示层不存进场景文件。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const GROUND_SHADER := preload("res://tools/art/map_format/ground_tile.gdshader")
const ART := "res://assets/map_format/interior/"

## 同一地图同一列只取一次确定的条纹，整列共用同一张三格高的图。
static var _strips := {}

static func column_path(base: String, map_id: String, column: int) -> String:
	if not _strips.has(base):
		var stem := base.get_basename()
		var second := stem + "_v2.png"
		var third := stem + "_v3.png"
		_strips[base] = [base, second, third] if ResourceLoader.exists(second) and ResourceLoader.exists(third) else [base]
	var paths: Array = _strips[base]
	var seed_value := ("%s|%d" % [map_id, column]).sha256_text().left(8).hex_to_int()
	return paths[seed_value % paths.size()]

var _walls: TileMapLayer
var _floors: TileMapLayer
var _source_of := {}
var _queued := false


func _ready() -> void:
	rebuild()


func map_root() -> Node:
	return get_parent()


func queue_rebuild() -> void:
	if _queued:
		return
	_queued = true
	rebuild.call_deferred()


func rebuild() -> void:
	_queued = false
	var root := map_root()
	if root == null or not root.has_node("房间"):
		return
	_ensure_layers()
	_walls.clear()
	_floors.clear()
	var rooms: TileMapLayer = root.get_node("房间")
	var ids := {}
	for c in rooms.get_used_cells():
		ids[c] = root.tile_id(rooms, c)
	for c in ids:
		var region: String = ids[c]
		var style: String = root.room_style(region)
		var wall := region.begins_with("wall")
		if style == "": continue
		var path := ART + style + ".png"
		if wall: path = column_path(path, root.map_id, c.x)
		var source := _source(path, wall)
		if source < 0:
			continue
		if region.begins_with("wall"):
			var above: bool = ids.get(c + Vector2i.UP, "") == region
			var below: bool = ids.get(c + Vector2i.DOWN, "") == region
			var row := 0 if not above else (2 if not below else 1)
			_walls.set_cell(c, source, Vector2i(0, row))
		else:
			_floors.set_cell(c, source, Vector2i.ZERO)


func _ensure_layers() -> void:
	if _walls != null:
		return
	var wts := TileSet.new()
	wts.tile_size = Vector2i(Defs.PX, Defs.PX)
	var fts := TileSet.new()
	fts.tile_size = Vector2i(Defs.PX, Defs.PX)
	_floors = TileMapLayer.new()
	_floors.tile_set = fts
	_floors.scale = Vector2.ONE / Defs.PPU
	_floors.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_floors, false, Node.INTERNAL_MODE_FRONT)
	_walls = TileMapLayer.new()
	_walls.tile_set = wts
	_walls.scale = Vector2.ONE / Defs.PPU
	_walls.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_walls, false, Node.INTERNAL_MODE_FRONT)


## 用到哪种墙纸、地板才读哪张图（2026-11-09：28 间屋子每间都读全部种类太慢），读不到返回 -1。
func _source(path: String, wall: bool) -> int:
	if _source_of.has(path): return _source_of[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	if tex == null:
		_source_of[path] = -1
		return -1
	var sid := _source_of.size()
	var src := TileSetAtlasSource.new()
	src.texture_region_size = Vector2i(Defs.PX, Defs.PX)
	if wall:
		src.texture = tex
		_walls.tile_set.add_source(src, sid)
		for r in 3:
			src.create_tile(Vector2i(0, r))
	else:
		var full := Image.create(Defs.PX, Defs.PX, false, Image.FORMAT_RGBA8)
		full.fill(Color.WHITE)
		src.texture = ImageTexture.create_from_image(full)
		_floors.tile_set.add_source(src, sid)
		src.create_tile(Vector2i.ZERO)
		var m := ShaderMaterial.new()
		m.shader = GROUND_SHADER
		m.set_shader_parameter("mode", 0)
		m.set_shader_parameter("grass_tex", tex)
		m.set_shader_parameter("grass_world", tex.get_width() / Defs.PPU)
		src.get_tile_data(Vector2i.ZERO, 0).material = m
	_source_of[path] = sid
	return sid
