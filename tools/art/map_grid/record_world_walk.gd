extends SceneTree
## 正式地图接进游戏后的走动检查（2026-11-06）：开新档，在正式游戏界面里从家门口出发逛农场，西口进流萤商店街，
## 去樱坂再回来，北口进风铃巷、上御岳，从惊蛰宫下到蝉时雨森林回农场，再经商店街南下潮风坂、汐见港、潮音滩、田所牧场回农场。按地图挡路用 AStarGrid2D 寻路，每帧按跑步速度走；["截图", 名字] 处存一张截图。
## 截图：Godot_console --path . --resolution 1920x1080 --script res://tools/art/map_grid/record_world_walk.gd -- out=<目录>
## 录像：再加 --write-movie <输出.avi> --fixed-fps 30，用 ffmpeg 转 MP4（-c:v libx264 -pix_fmt yuv420p -crf 30）。原片放 .test_runs/，不进仓库。

const TileMaps := preload("res://runtime/tile_maps.gd")
const SPEED := 7.0 * 16.0  # 跑步，每秒 7 格
## [地图, 格 x, 格 y]；["出口"] 走进身边的出口换图；["截图", 名字] 存一张。
const ROUTE := [
	["截图", "01_农场_开场"], ["farm", 51, 20], ["farm", 30, 22], ["farm", 17, 18], ["截图", "02_农场_旧温室"],
	["farm", 16, 52], ["截图", "03_农场_池塘"], ["farm", 46, 40], ["farm", 78, 44], ["截图", "04_农场_东边小池塘"],
	["farm", 72, 24], ["farm", 30, 30], ["farm", 1, 29], ["出口"], ["截图", "05_商店街_进村"],
	["shop_street", 60, 36], ["shop_street", 45, 44], ["截图", "06_商店街_广场"], ["shop_street", 27, 33], ["截图", "07_商店街_杂货店"],
	["shop_street", 1, 35], ["出口"], ["截图", "08_樱坂_进来"], ["sakurazaka", 55, 46], ["sakurazaka", 38, 50], ["截图", "09_樱坂_公园"],
	["sakurazaka", 78, 45], ["出口"], ["shop_street", 44, 20], ["shop_street", 43, 0], ["出口"], ["截图", "10_风铃巷_进来"],
	["furinkoji", 37, 45], ["截图", "11_风铃巷_水井"], ["furinkoji", 40, 0], ["出口"], ["截图", "12_御岳_鸟居下"],
	["misake", 38, 44], ["截图", "13_御岳_拜殿前"], ["misake", 76, 41], ["misake", 108, 47], ["截图", "14_御岳_惊蛰宫参道"],
	["misake", 95, 47], ["截图", "15_御岳_祭坛"], ["misake", 108, 103], ["出口"], ["截图", "16_蝉时雨森林_进来"],
	["cicada_forest", 52, 44], ["截图", "17_蝉时雨森林_古树"], ["cicada_forest", 40, 95], ["出口"], ["截图", "18_农场_北口"],
	["farm", 30, 30], ["farm", 1, 29], ["出口"], ["shop_street", 44, 71], ["出口"], ["截图", "19_潮风坂_进来"],
	["sea_slope", 54, 37], ["出口"], ["截图", "20_汐见港_进来"], ["shiomi_harbor", 40, 38], ["截图", "21_汐见港_鱼具摊"],
	["shiomi_harbor", 111, 37], ["出口"], ["截图", "22_潮音滩_进来"], ["shionone_beach", 60, 40], ["截图", "23_潮音滩_沙滩"],
	["shionone_beach", 84, 0], ["出口"], ["截图", "24_田所牧场_进来"], ["tadokoro_ranch", 36, 27], ["截图", "25_田所牧场_主屋"],
	["tadokoro_ranch", 0, 31], ["出口"], ["截图", "26_农场_东口"],
]
var farm
var astar := AStarGrid2D.new()
var path := PackedVector2Array()
var leg := -1
var frames := 0
var out_dir := "res://.test_runs/world_walk/"
var waiting := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://record_world_walk/"
	root.add_child(farm)
	await process_frame
	print("RECORD 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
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
		print("RECORD 走完，帧数 ", frames)
		quit()
		return
	var stop: Array = ROUTE[leg]
	if stop[0] == "截图":
		waiting = 8   # 停几帧让画面跟上再截
		return
	if stop[0] == "出口":
		var area: String = farm.session.current_area()
		var exit := ""
		for e in TileMaps.facts(area).exits:
			if e.kind == "出口" and TileMaps.exit_rect(e).grow(12).has_point(farm.player.position) and exit == "":
				exit = e.name
		farm._travel_tile(exit)
		print("RECORD 换图 ", exit, " → ", farm.session.current_area(), " 站在 ", farm.player.position)
		_grid(farm.session.current_area())
		_next_leg()
		return
	if stop[0] != farm.session.current_area():
		print("RECORD 不在 ", stop[0], "，现在在 ", farm.session.current_area())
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
	if waiting > 0:
		waiting -= 1
		if waiting == 0:
			var name: String = ROUTE[leg][1]
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
			print("RECORD 截图 ", name, " 在 ", farm.session.current_area(), " ", farm.player.position)
			_next_leg()
		return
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
