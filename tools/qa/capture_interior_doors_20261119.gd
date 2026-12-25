extends SceneTree
## 室内房门总览截图（2026-11-19）：开新档进每张有门的室内图（真的 clear_farm.tscn，门由 farm.gd 按 config/bedroom_doors.json 装），
## 截整张图（门全关），并数一数摆设层里的门节点和门表对不对得上；再挑几扇门截“关、开”近景看开关。
## 用法：Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --script res://tools/qa/capture_interior_doors_20261119.gd
const Doors = preload("res://runtime/bedroom_doors.gd")
var farm
var s
var out_dir := "res://reports/interior_doors_20261119/"


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func():
		push_error("capture_interior_doors watchdog timeout (300s)")
		OS.kill(OS.get_process_id())
	)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir + "户/"))
	call_deferred("_start")


func _snap(path: String, focus: Vector2, zoom_scale: float) -> void:
	farm.camera.zoom = Vector2(zoom_scale, zoom_scale)
	farm.camera.position = focus
	farm.camera.position_smoothing_enabled = false
	farm.camera.force_update_scroll()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null: img.save_png(ProjectSettings.globalize_path(path))


func _hide_ui() -> void:
	farm.canvas.hide()
	farm.grid_overlay.hide()
	farm.grid_target.hide()
	if is_instance_valid(farm.area_banner): farm.area_banner.queue_free()
	if is_instance_valid(farm.tip_panel): farm.tip_panel.visible = false


func _start() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.test_runs/interior_doors_save/"))
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "res://.test_runs/interior_doors_save/"
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.guide.enabled = false
	farm.story_check = false
	farm.start_new_game()
	farm._close_modal()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	s = farm.session
	var areas := {}
	for a in Doors.config().get("doors", {}): areas[a] = true
	for a in Doors.config().get("free", {}): areas[a] = true
	var names := areas.keys()
	names.sort()
	var bad := 0
	for area in names:
		s._area = area
		farm._apply_area()
		farm.player.position = Vector2(-999, -999)
		farm._sync_view()
		_hide_ui()
		farm.player.visible = false
		var want: int = Doors.doors(area).size() + Doors.free_doors(area).size()
		var views: Array = farm.bedroom_door_views.get(area, [])
		var shown := 0
		for pair in views:
			var n = pair[0]
			if is_instance_valid(n) and n.is_inside_tree() and n.is_visible_in_tree() and n._frames.size() == 3 and n._frames[0] != null: shown += 1
		if shown != want: bad += 1
		print("DOORS ", area, " 门表 ", want, " 显示 ", shown, " (卧室 ", Doors.doors(area).size(), ")")
		var lay = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % area))
		var size := Vector2(lay.size[0], lay.size[1]) * 16.0
		var z := minf(1280.0 / size.x, 720.0 / size.y) * 0.98
		await _snap(out_dir + "户/%s.png" % area, size / 2.0, z)
	# 近景：每种门型各挑一扇，关、开
	var picks := {"panel_front": "", "plank_front": "", "shoji_front": "", "fusuma_front": "", "plank_side": "", "shoji_side": "", "fusuma_side": ""}
	for area in names:
		for pair in farm.bedroom_door_views.get(area, []):
			var k := "%s_%s" % [pair[1].style, pair[1].face]
			if picks.has(k) and picks[k] == "" and not pair[1].has("owners"): picks[k] = area
	for k in picks:
		var area: String = picks[k]
		if area == "": continue
		s._area = area
		farm._apply_area()
		farm._sync_view()
		_hide_ui()
		farm.player.visible = false
		for pair in farm.bedroom_door_views.get(area, []):
			if "%s_%s" % [pair[1].style, pair[1].face] != k or pair[1].has("owners"): continue
			var r: Rect2 = Doors.door_rect(pair[1])
			for f in [0.0, 1.0]:
				pair[0].open = f
				pair[0].queue_redraw()
				await _snap(out_dir + "近景_%s_%s_%s.png" % [k, area, "开" if f > 0 else "关"], r.get_center(), 6.0)
			pair[0].open = 0.0
			break
	print("DONE 不一致的图 ", bad)
	quit(0)
