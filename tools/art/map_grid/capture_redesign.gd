extends SceneTree
## 在正式游戏中固定上午九点、关闭界面，完整显示每层；不替换人物或房间画面。
var farm
var maps: Array = []
var out_dir := "res://.test_runs/interior_redo/baseline_shots/"
## minute= 截图时刻（游戏分钟，默认 540 上午九点；2026-11-22 加，截夜里用 1260）。
var at_minute := 540

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("rooms="): maps = Array(arg.substr(6).split(","))
		if arg.begins_with("out="): out_dir = arg.substr(4)
		if arg.begins_with("minute="): at_minute = int(arg.substr(7))
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "res://.test_runs/interior_redo/capture_save/"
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
	root.size = Vector2i(1600, 1000)
	for tween in get_processed_tweens(): tween.kill()
	for id in maps:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % id))
		var pos := Vector2(d.exits[0].arrive[0], d.exits[0].arrive[1]) * 16.0
		farm.session._area = id
		farm.session.player_position = pos
		farm._apply_area()
		farm.player.position = pos
		farm._update_npcs()
		if farm.room_masks.has(id): farm.room_masks[id].visible = false   # 室内按房间遮黑（2026-11-22）：截整层要关掉
		farm.canvas.hide()
		farm.grid_overlay.hide()
		farm.grid_target.hide()
		var size := Vector2(d.size[0], d.size[1]) * 16.0
		var fit := root.get_visible_rect().size / (size + Vector2(40, 40))
		farm.camera.zoom = Vector2.ONE * minf(4.0, minf(fit.x, fit.y))
		farm.camera.position = size * 0.5 - Vector2(0, 8)
		farm.camera.position_smoothing_enabled = false
		farm.camera.force_update_scroll()
		for i in 20: await process_frame
		await RenderingServer.frame_post_draw
		var path := out_dir.path_join(id + ("_白天.png" if at_minute < 1080 and at_minute >= 330 else "_夜里.png"))
		var error := root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
		print("白天截图 ", id, " 时刻 ", farm.session.view().minute, " 保存 ", error, " ", path)
	quit()
