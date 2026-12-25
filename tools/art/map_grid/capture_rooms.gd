extends SceneTree
## 室内截图自查（2026-11-09）：开新档，在正式游戏界面里把人直接放进每间屋子的进门处，停一会儿截一张 1920×1080。
## 只是看画面用（跳过开门时间），不改存档、不进仓库：图存到 .test_runs/room_shots/（out= 改目录）。
## Godot_console --path . --resolution 1920x1080 --script res://tools/art/map_grid/capture_rooms.gd [-- rooms=room_a,room_b,home at=8,5]
## at= 把人放到某格（格坐标，默认进门处或这张图第一个出口的到达点）。

const TileMaps := preload("res://runtime/tile_maps.gd")
var farm
var queue := []
var current := ""
var waiting := 0
var out_dir := "res://.test_runs/room_shots/"
var at := Vector2(-1, -1)


func _initialize() -> void:
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a.begins_with("rooms="): only = Array(a.substr(6).split(","))
		elif a.begins_with("at="): at = Vector2(float(a.substr(3).get_slice(",", 0)), float(a.substr(3).get_slice(",", 1)))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	# rooms= 也可以写户外地图的编号（2026-11-09 看能砍的树），配 at= 放到某格。
	for id in TileMaps.MAPS:
		if (only.is_empty() and String(id).begins_with("room_")) or id in only: queue.append(id)
	if only.is_empty() or "home" in only: queue.append("home")
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_rooms/"
	root.add_child(farm)
	await process_frame
	print("SHOT 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	_next()
	process_frame.connect(_step)


func _next() -> void:
	if queue.is_empty():
		quit()
		return
	current = queue.pop_front()
	var pos := Vector2(160, 190)
	if current != "home":
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % current))
		pos = Vector2(data.exits[0].arrive[0], data.exits[0].arrive[1]) * 16.0
	if at.x >= 0: pos = (at + Vector2(0.5, 0.9)) * 16.0
	farm.session._area = current
	farm.session.player_position = pos
	farm._arrive({"ok": true, "area": current, "position": pos})
	farm.player.position = pos
	farm._update_camera()
	waiting = 40


func _step() -> void:
	if waiting <= 0: return
	waiting -= 1
	if waiting == 0:
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(current + ".png")))
		print("SHOT ", current, " ", farm.session.current_area(), " ", farm.player.position)
		_next()
