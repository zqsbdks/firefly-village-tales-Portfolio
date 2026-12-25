extends SceneTree
## 生成室内样例地图 interior_demo.tscn：一间 16×10 格的屋子，左右两半各是一个墙纸区、一个地板区，
## 用来试“按区换墙纸、地板”（地图格式第 4、9 节）。墙、地板的图在 assets/map_format/interior/。不用窗口也能跑：
## Godot_console --headless --path . --script res://tools/art/map_format/demo/build_interior_demo.gd

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const OUT := "res://tools/art/map_format/demo/interior_demo.tscn"
const SIZE := Vector2i(16, 10)
const WALL_ROWS := 3


func _initialize() -> void:
	var m: Node2D = Builder.empty_map(SIZE, "interior_demo", "室内样例")
	m.indoor = true
	m.weather = false
	m.allow_place = true
	m.room_styles = {"wall_1": "wallpaper_bamboo", "wall_2": "wallpaper_sea", "floor_1": "floor_darkwood", "floor_2": "floor_tatami"}
	var room := Node2D.new()
	room.name = "室内"
	room.set_script(load("res://tools/art/map_format/map_room.gd"))
	m.add_child(room)
	m.move_child(room, 1)
	var ground: TileMapLayer = m.get_node("地面/地面数据")
	var rooms: TileMapLayer = m.get_node("房间")
	var walk: TileMapLayer = m.get_node("属性/改写·走路")
	for y in SIZE.y:
		for x in SIZE.x:
			var c := Vector2i(x, y)
			var half := 1 if x < SIZE.x / 2 else 2
			ground.set_cell(c, 0, Defs.atlas_coords(Defs.find(Defs.GROUND, "stone")))
			var region := ("wall_%d" if y < WALL_ROWS else "floor_%d") % half
			rooms.set_cell(c, 0, Defs.atlas_coords(Defs.find(Defs.ROOMS, region)))
			if y < WALL_ROWS:
				walk.set_cell(c, 0, Defs.override_coords("block"))
	Builder.point(m, "到达点", "门口", Vector2(SIZE.x / 2.0, SIZE.y - 0.5) * Defs.TILE)
	Builder.trigger(m, "出口", Vector2i(SIZE.x / 2 - 1, SIZE.y - 1), Vector2i(2, 1), "village_center_c", "村务所门口", "")
	print("DEMO ", Builder.save(m, OUT))
	quit()
