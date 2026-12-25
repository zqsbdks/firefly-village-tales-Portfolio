extends SceneTree
## 在正式游戏里按路线走一圈并录像（2026-11-11，“地图与世界”会话；做法同 tools/art/map_grid/record_world_walk.gd，路线可以换）。
## 默认路线是改版后的农场和流萤商店街：家门口 → 牧棚 → 池塘 → 西口进商店街 → 石桥 → 柳树步道 → 广场神木 → 樱花小公园 →
## 铁匠铺后院、菜园 → 木工坊 → 回广场。按地图挡路找路，每帧按跑步速度走。
## 录像：Godot_console --path . --position -6000,-6000 --resolution 1280x720 --write-movie <输出.avi> --fixed-fps 30
##       --script res://tools/qa/world_audit/record_walk.gd -- [route=<路线.json>] [minutes=<先把时钟拨快多少分钟，默认 240 即上午 10 点>]
## 再用 ffmpeg 转 MP4（-c:v libx264 -pix_fmt yuv420p -crf 28 -c:a aac）。原片很大，放 .test_runs/，不进仓库。
## 路线每项：[地图, 格 x, 格 y] 走到那格；["出口"] 走进身边的出口换图；["停", 帧数] 原地停一会儿。

const TileMaps := preload("res://runtime/tile_maps.gd")
const SPEED := 7.0 * 16.0
const ROUTE := [
	["停", 20], ["farm", 46, 22], ["farm", 59, 23], ["farm", 60, 18], ["farm", 71, 18], ["停", 30], ["farm", 66, 23], ["farm", 59, 23],
	["farm", 46, 30], ["farm", 26, 30], ["farm", 25, 50], ["farm", 27, 56], ["停", 30], ["farm", 25, 40], ["farm", 12, 30], ["farm", 1, 29], ["出口"],
	["shop_street", 86, 35], ["shop_street", 74, 35], ["shop_street", 72, 30], ["shop_street", 72, 14], ["停", 20], ["shop_street", 72, 31],
	["shop_street", 60, 35], ["shop_street", 49, 36], ["shop_street", 49, 40], ["shop_street", 45, 42], ["停", 40], ["shop_street", 41, 40],
	["shop_street", 39, 36], ["shop_street", 30, 35], ["shop_street", 14, 34], ["shop_street", 14, 24], ["shop_street", 12, 14], ["shop_street", 19, 9],
	["shop_street", 20, 16], ["停", 30], ["shop_street", 27, 13], ["shop_street", 41, 12], ["shop_street", 43, 30], ["shop_street", 26, 35],
	["shop_street", 21, 38], ["shop_street", 21, 51], ["shop_street", 14, 53], ["shop_street", 18, 57], ["停", 20], ["shop_street", 43, 58],
	["shop_street", 46, 63], ["shop_street", 60, 64], ["停", 20], ["shop_street", 46, 62], ["shop_street", 45, 53], ["shop_street", 45, 46], ["停", 50],
]

var farm
var astar := AStarGrid2D.new()
var path := PackedVector2Array()
var leg := -1
var waiting := 0
var route: Array = ROUTE
var minutes := 240.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("route="):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(a.substr(6)))
			if d is Array: route = d
		if a.begins_with("minutes="): minutes = float(a.substr(8))
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://world_audit_walk/"
	root.add_child(farm)
	await process_frame
	print("WALK 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	# 把时钟拨到白天（会话里现实 1 秒 = 1 分钟），村民已经出门
	var left := minutes
	while left > 0.0:
		farm.session.advance_time(minf(left, 10.0))
		left -= 10.0
	farm._sync_view()
	_grid("farm")
	_next()
	process_frame.connect(_step)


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


func _next() -> void:
	leg += 1
	if leg >= route.size():
		print("WALK 走完")
		quit()
		return
	var stop: Array = route[leg]
	if str(stop[0]) == "停":
		waiting = int(stop[1])
		return
	if str(stop[0]) == "出口":
		var area: String = farm.session.current_area()
		var exit := ""
		for e in TileMaps.facts(area).exits:
			if e.kind == "出口" and TileMaps.exit_rect(e).grow(12).has_point(farm.player.position) and exit == "": exit = e.name
		farm._travel_tile(exit)
		print("WALK 换图 ", exit, " → ", farm.session.current_area())
		_grid(farm.session.current_area())
		waiting = 12
		return
	if str(stop[0]) != farm.session.current_area():
		print("WALK 不在 ", stop[0], "，现在在 ", farm.session.current_area())
	var from := Vector2i((farm.player.position / 16.0).floor())
	var to := Vector2i(int(stop[1]), int(stop[2]))
	var cells := astar.get_id_path(from, to)
	if cells.is_empty():
		print("WALK 走不到：", from, " → ", to)
		_next()
		return
	path = PackedVector2Array()
	for c in cells: path.append((Vector2(c) + Vector2(0.5, 0.9)) * 16.0)


func _step() -> void:
	if farm.modal_kind != "": farm._close_modal()   # 弹窗弹出来就关掉
	if is_instance_valid(farm.tip_panel): farm.tip_panel.visible = false   # 首周引导的便签提示会挡住画面，录像时不显示
	if waiting > 0:
		waiting -= 1
		if waiting == 0: _next()
		return
	var budget := SPEED / 30.0
	while budget > 0.0 and not path.is_empty():
		var d: Vector2 = path[0] - farm.player.position
		if d.length() <= budget:
			farm.player.position = path[0]
			budget -= d.length()
			path.remove_at(0)
		else:
			farm.player.facing = d.normalized()
			farm.player.position += d.normalized() * budget
			budget = 0.0
	farm.session.set_player_position(farm.player.position)
	farm._update_camera()
	if path.is_empty(): _next()
