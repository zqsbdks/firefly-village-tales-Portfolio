@tool
extends Node2D
## 云隐温泉另画的地面（2026-11-12）：硫磺沉积、钙华池边、四种颜色的源泉，每种一层，按四角拼接——
## 显示格比数据格错半格，每块的四个角是四个数据格（同 map_ground.gd 的水面），形状用水岸那套圆角遮罩，
## 边上叠一层边线图块（tools/art/map_format/make_shore_tiles.py --onsen 生成）。表面贴图、流动扭动见 onsen_tile.gdshader。
## 放在地图根节点、“玩家地砖”层前面（地面之上、人之下；2026-11-15 前在“桥码头”层里，泉池能钓鱼以后挪出来，
## 钓鱼的落点涟漪画在“玩家地砖”前面的水面层，要压在泉池上面）。场景里只存格子和贴图，显示层每次打开现搭，不存进场景文件。

const SHADER := preload("res://tools/art/onsen_v2/onsen_tile.gdshader")
const MASK := preload("res://assets/map_village_c/spring/water_mask.png")
const PX := 64
const TILE := 16.0

@export var size := Vector2i(80, 56)
## 每层一个字典：name、cells（格坐标）、surf（表面贴图）、edge（边线图块，可没有）、flow（流动，单位/秒）、ripple（扭动）、wash（调白）。
@export var layers: Array = []:
	set(v):
		layers = v
		if is_inside_tree(): rebuild()


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for c in get_children(true):
		if String(c.name).begins_with("层_"): c.free()
	for i in layers.size():
		_build(layers[i], i)


func _layer(tex: Texture2D, name_: String, mat: Material) -> TileMapLayer:
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(PX, PX)
	var ts := TileSet.new()
	ts.tile_size = Vector2i(PX, PX)
	ts.add_source(src, 0)
	for i in 16: src.create_tile(Vector2i(i % 4, i / 4))
	var l := TileMapLayer.new()
	l.name = name_
	l.tile_set = ts
	l.scale = Vector2.ONE * (TILE / PX)
	l.position = -Vector2(TILE, TILE) * 0.5
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if mat != null: l.material = mat
	add_child(l, false, Node.INTERNAL_MODE_BACK)
	return l


func _build(d: Dictionary, k: int) -> void:
	var cells := {}
	for c in d.get("cells", PackedVector2Array()): cells[Vector2i(c)] = true
	if cells.is_empty() or d.get("surf") == null: return
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("surf", d.surf)
	mat.set_shader_parameter("flow", d.get("flow", Vector2.ZERO))
	mat.set_shader_parameter("ripple", float(d.get("ripple", 0.0)))
	mat.set_shader_parameter("wash", float(d.get("wash", 0.0)))
	mat.set_shader_parameter("tint", d.get("tint", Vector3.ONE))
	var fill := _layer(MASK, "层_%d_%s" % [k, d.get("name", "")], mat)
	var edge: TileMapLayer = null
	if d.get("edge") != null: edge = _layer(d.edge, "层_%d_%s_边" % [k, d.get("name", "")], null)
	for y in size.y + 1:
		for x in size.x + 1:
			var i := (8 if cells.has(Vector2i(x - 1, y - 1)) else 0) + (4 if cells.has(Vector2i(x, y - 1)) else 0) \
				+ (2 if cells.has(Vector2i(x - 1, y)) else 0) + (1 if cells.has(Vector2i(x, y)) else 0)
			if i == 0: continue
			fill.set_cell(Vector2i(x, y), 0, Vector2i(i % 4, i / 4))
			if edge != null and i != 15: edge.set_cell(Vector2i(x, y), 0, Vector2i(i % 4, i / 4))
