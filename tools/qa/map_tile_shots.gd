extends SceneTree
## 户外图分屏截图（2026-11-22 商店街返工）：正式游戏里固定上午九点，镜头 4 倍按 views= 列的格坐标一屏一屏截 1080p。
## 在正式游戏中固定上午九点、关闭界面，完整显示每层；不替换人物或房间画面。
var farm
var maps: Array = []
var out_dir := "res://.test_runs/map_tile_shots/"
## minute= 截图时刻（游戏分钟，默认 540 上午九点；2026-11-22 加，截夜里用 1260）。
var at_minute := 540
var views: Array = []

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("rooms="): maps = Array(arg.substr(6).split(","))
		if arg.begins_with("out="): out_dir = arg.substr(4)
		if arg.begins_with("minute="): at_minute = int(arg.substr(7))
		if arg.begins_with("views="): views = JSON.parse_string(arg.substr(6))
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "res://.test_runs/map_tile_shots/save/"
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(float(at_minute - farm.session.view().minute), false)
	farm._sync_view()
	load("res://tools/art/map_format/map_env.gd").minute = at_minute   # farm 的 _process 停了，屋里灯和窗光读的环境时钟手动对上
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	for tween in get_processed_tweens(): tween.kill()
	for id in maps:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % id))
		var pos := Vector2(d.exits[0].arrive[0], d.exits[0].arrive[1]) * 16.0
		farm.session._area = id
		farm.session.player_position = pos
		farm._apply_area()
		farm.player.position = pos
		farm._update_npcs()
		farm.canvas.hide()
		farm.grid_overlay.hide()
		farm.grid_target.hide()
		# 地面视角：一格 64 屏幕像素（镜头 4 倍），按 views= 列的格坐标逐张截
		for v in views:
			var c := Vector2(float(v[1]), float(v[2])) * 16.0
			farm.player.position = Vector2(-2000, -2000)
			farm.camera.zoom = Vector2(4, 4)
			farm.camera.position = c
			farm.camera.position_smoothing_enabled = false
			farm.camera.force_update_scroll()
			for i in 20: await process_frame
			await RenderingServer.frame_post_draw
			var path := out_dir.path_join(str(v[0]) + ".png")
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
			print("地面截图 ", v[0], " ", path)
	quit()
