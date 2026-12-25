extends SceneTree
## 新农场走动录像（正式游戏界面，2026-11-05）：开一个新档，从自己家门口出发逛农场一圈（温室、池塘、田、东边牧场门、
## 畜栏），再从西口走进商店街、走到广场。按地图挡路用 AStarGrid2D 寻路，每帧按跑步速度走；界面面板藏起来只看地图。
## 要窗口：Godot_console --path . --resolution 1920x1080 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/art/farm_tilemap/record_farm_walk.gd
## 再用 ffmpeg 转 MP4（-c:v libx264 -pix_fmt yuv420p -crf 30）。原片很大，放 .test_runs/，不进仓库。

const TileMaps := preload("res://runtime/tile_maps.gd")
const SPEED := 7.0 * 16.0  # 跑步，每秒 7 格
## [地图, 格 x, 格 y]；["出口"] 是走进这张图的出口换图。
const ROUTE := [
	["farm", 40, 15], ["farm", 27, 15], ["farm", 20, 18], ["farm", 12, 23], ["farm", 14, 55], ["farm", 30, 41], ["farm", 50, 46],
	["farm", 66, 33], ["farm", 76, 30], ["farm", 62, 19], ["farm", 55, 19], ["farm", 30, 19], ["farm", 1, 19], ["出口"],
	["village_center_c", 100, 67], ["village_center_c", 60, 66], ["village_center_c", 46, 56], ["village_center_c", 46, 49], ["village_center_c", 43, 46],
]
var farm
var astar := AStarGrid2D.new()
var path := PackedVector2Array()
var leg := -1
var frames := 0


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://record_farm_walk/"
	root.add_child(farm)
	await process_frame
	print("RECORD 开新档 ", farm.start_new_game())
	farm._close_modal()
	farm.canvas.visible = false
	_grid("farm")
	_next_leg()
	process_frame.connect(_step)


## 按这张图的挡路表建寻路网格。
func _grid(map_id: String) -> void:
	var f: Dictionary = TileMaps.facts(map_id)
	var size: Vector2i = f.size
	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, size)
	astar.cell_size = Vector2(16, 16)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in size.y:
		for x in size.x:
			astar.set_point_solid(Vector2i(x, y), f.blocked[y * size.x + x] == 1)


func _next_leg() -> void:
	leg += 1
	if leg >= ROUTE.size():
		print("RECORD 录完，帧数 ", frames)
		quit()
		return
	var stop: Array = ROUTE[leg]
	if stop[0] == "出口":
		var area: String = farm.session.current_area()
		var exit := ""
		for e in TileMaps.facts(area).exits:
			if e.kind == "出口" and TileMaps.exit_rect(e).grow(12).has_point(farm.player.position) and exit == "":
				exit = e.name
		farm._travel_tile(exit)
		print("RECORD 换图 ", exit, " → ", farm.session.current_area())
		_grid(farm.session.current_area())
		_next_leg()
		return
	var from := Vector2i((farm.player.position / 16.0).floor())
	var to := Vector2i(stop[1], stop[2])
	var cells := astar.get_id_path(from, to)
	if cells.is_empty():
		print("RECORD 走不到：", from, " → ", to)
		_next_leg()
		return
	path = PackedVector2Array()
	for c in cells:
		path.append((Vector2(c) + Vector2(0.5, 0.9)) * 16.0)


func _step() -> void:
	frames += 1
	var budget := SPEED / 30.0
	while budget > 0.0 and not path.is_empty():
		var d: Vector2 = path[0] - farm.player.position
		if d.length() <= budget:
			farm.player.position = path[0]
			budget -= d.length()
			path.remove_at(0)
		else:
			farm.player.position += d.normalized() * budget
			budget = 0.0
	farm.session.set_player_position(farm.player.position)
	farm._update_camera()
	if path.is_empty():
		_next_leg()
