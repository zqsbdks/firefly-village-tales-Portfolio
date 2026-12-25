extends SceneTree
## 门前挡房子的树（2026-11-17 房子重新设计，主管：野村家门前那排装饰树把一楼和门全挡住了）。
## 风铃巷野村家正对着地图下边缘的林子：去掉正对房子的几棵林子树和一丛灌木，最下一行补几丛矮灌木收边（复制旁边灌木的图），
## 第 61、62 行这几格改成草地、去掉“改写·走路”的挡路（第 63 行留灌木、照旧挡）。布局 JSON 一起改，跑完再跑 keep_layout_format.py、重建地图资料缓存。
## Godot_console --headless --path . -s res://tools/qa/walls_hitch/clear_front_trees.gd
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const PATH := "res://tools/art/map_grid/scenes/furinkoji.tscn"
const LAYOUT := "res://tools/art/map_grid/layouts/furinkoji.json"
const REMOVE := ["美术_林子_206", "美术_林子_207", "美术_林子_208", "美术_林子_218", "美术_林子_219", "美术_林子_220", "美术_林子_221", "美术_灌木_335"]
const X0 := 23
const X1 := 32
const SHRUB_X1 := 30  # 最下一行灌木只盖到第 30 列，31、32 列放开
const SHRUB_X := [392.0, 440.0, 488.0]


func _initialize() -> void:
	var m: Node = load(PATH).instantiate()
	var till_before: PackedByteArray = m.till_grid()
	var world: Node = m.get_node("摆设")
	var shrub: Node = world.get_node("美术_灌木_336")
	for nm in REMOVE:
		var n := world.get_node_or_null(nm)
		if n != null:
			world.remove_child(n)
			n.free()
	for i in SHRUB_X.size():
		var s: Node2D = shrub.duplicate()
		s.name = "美术_灌木_门前收边_%d" % i
		s.position = Vector2(SHRUB_X[i], 1018.0)
		world.add_child(s)
		s.owner = m
	var walk: TileMapLayer = m.get_node(m.PROPS + "/改写·走路")
	for y in [61, 62]:
		for x in range(X0, X1 + 1):
			walk.erase_cell(Vector2i(x, y))
	for x in range(SHRUB_X1 + 1, X1 + 1):
		walk.erase_cell(Vector2i(x, 63))
	var lay: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	for y in [61, 62]:
		var row: String = lay.rows[y]
		for x in range(X0, X1 + 1):
			row = row.substr(0, x) + "g" + row.substr(x + 1)
		lay.rows[y] = row
	var row63: String = lay.rows[63]
	for x in range(X0, X1 + 1):
		row63 = row63.substr(0, x) + ("b" if x <= SHRUB_X1 else "g") + row63.substr(x + 1)
	lay.rows[63] = row63
	if m.till_grid() != till_before:
		push_error("能耕格变了，不存")
		quit(1)
		return
	print(Builder.save(m, PATH))
	var f := FileAccess.open(LAYOUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(lay, " ", false) + "\n")
	f.close()
	m.free()
	quit()
