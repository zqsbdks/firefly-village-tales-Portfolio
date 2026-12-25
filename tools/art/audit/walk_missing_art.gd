extends SceneTree
## 删旧图后的缺图走查（2026-11-14）：开新档，逐张地图传送到地图中间停一会儿，日志里有读不到图的报错会照常打出来
## （跑完在输出里搜 “Failed loading”“Cannot open”“No loader”）；按 shots= 给的地图名各截一张 1080p 图看画面。
## 用法：Godot_console --path . --position -6000,-6000 --script res://tools/art/audit/walk_missing_art.gd -- out=<目录> shots=farm,village_c,...
const TileMaps := preload("res://runtime/tile_maps.gd")
const World := preload("res://runtime/clear_world.gd")
var farm
var out := "res://.test_runs/walk_missing/"
var shots := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("shots="): shots = a.substr(6).split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	call_deferred("_start")


func _start() -> void:
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://walk_missing/"
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(240.0)
	farm._sync_view()
	var n := 0
	for id in TileMaps.MAPS:
		var f: Dictionary = TileMaps.facts(str(id))
		if not f.has("size"): continue
		var size := Vector2(f.size) * 16.0
		var pos := _walkable_near(str(id), size / 2.0)
		farm._close_modal()
		farm.session._area = str(id)
		farm.session.player_position = pos
		farm.player.position = pos
		farm._arrive({"ok": true})
		farm.story_check = false
		farm._update_camera()
		for i in 6: await process_frame
		n += 1
		if str(id) in shots:
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out.path_join(str(id) + ".png")))
	print("WALK 走了 %d 张地图" % n)
	quit()


func _walkable_near(area: String, at: Vector2) -> Vector2:
	if TileMaps.walkable(area, at): return at
	for r in range(1, 14):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := at + Vector2(dx, dy) * 16.0
				if TileMaps.walkable(area, p): return p
	return at
