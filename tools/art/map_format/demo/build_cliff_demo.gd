extends SceneTree
## 生成崖套件样例地图 cliff_demo.tscn：草地上涂两块高台（“高台/高台数据”层），一块 L 形、一块左右翻过来的 L 形，
## 北沿、东西两侧、南面石壁、凸角、东西两种内凹角都用上；崖套件按四周自动摆（map_cliff.gd）。不用窗口也能跑：
## Godot_console --headless --path . --script res://tools/art/map_format/demo/build_cliff_demo.gd

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const OUT := "res://tools/art/map_format/demo/cliff_demo.tscn"
const SIZE := Vector2i(30, 20)


func _initialize() -> void:
	var m: Node2D = Builder.empty_map(SIZE, "cliff_demo", "崖套件样例")
	m.allow_place = true
	var ground: TileMapLayer = m.get_node("地面/地面数据")
	for y in SIZE.y:
		for x in SIZE.x:
			ground.set_cell(Vector2i(x, y), 0, Defs.atlas_coords(0))
	var high: TileMapLayer = m.get_node("高台/高台数据")
	# L 形：上半块宽、左下块窄（石壁西头顶着左下块的东侧 → 西边的内凹角）
	for r in [Rect2i(2, 2, 11, 3), Rect2i(2, 5, 5, 3)]:
		_fill(high, r)
	# 翻过来的 L：右下块窄（石壁东头顶着右下块的西侧 → 东边的内凹角）
	for r in [Rect2i(16, 3, 11, 3), Rect2i(22, 6, 5, 3)]:
		_fill(high, r)
	Builder.point(m, "到达点", "开场", Vector2(14.5, 15.5) * Defs.TILE)
	print("DEMO ", Builder.save(m, OUT))
	quit()


func _fill(layer: TileMapLayer, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			layer.set_cell(Vector2i(x, y), 0, Defs.atlas_coords(0))
