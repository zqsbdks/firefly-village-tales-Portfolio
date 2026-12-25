extends SceneTree
## 固定相机与时钟，使用正式地图、房门和玩家。参数 out=<目录>，controls 只拍对照户。
var farm
var out_dir := "res://.test_runs/interior_sample/"
var controls := false
var areas := PackedStringArray(["room_katayama", "room_grocery", "room_grocery_2f"])

func _initialize() -> void:
	create_timer(300).timeout.connect(func(): OS.kill(OS.get_process_id()))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="): out_dir = arg.substr(4)
		if arg.begins_with("areas="): areas = arg.substr(6).split(",")
		if arg == "controls": controls = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_capture")

func _capture() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "res://.test_runs/interior_sample/save/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.guide.enabled = false
	farm.story_check = false
	farm.start_new_game()
	farm._close_modal()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1600, 1080)
	var camera := Camera2D.new()
	root.add_child(camera)
	camera.make_current()
	for area in (["room_asakura", "room_mayor", "room_repair"] if controls else Array(areas)):
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % area))
		farm.session._area = area
		farm._apply_area()
		farm.player.position = (Vector2(layout.start[0], layout.start[1]) + Vector2(0.5, 0.5)) * 16
		farm._sync_view()
		farm.canvas.hide()
		farm.grid_overlay.hide()
		farm.grid_target.hide()
		if is_instance_valid(farm.area_banner): farm.area_banner.hide()
		if is_instance_valid(farm.tip_panel): farm.tip_panel.hide()
		farm.player.visible = not controls
		for node in farm.npc_nodes.values(): node.hide()
		var bounds := Rect2(Vector2.ZERO, Vector2(layout.size[0], layout.size[1]))
		await _snap(camera, area, bounds)
		if controls: continue
		var rooms := {}
		for room in layout.rooms:
			var r: Array = room.rect
			var part := Rect2(r[0], room.beam, r[2], r[1] + r[3] - room.beam)
			rooms[room.name] = part if not rooms.has(room.name) else (rooms[room.name] as Rect2).merge(part)
		for key in rooms:
			var frame: Rect2 = rooms[key]
			farm.player.position = _room_stand(layout, key, frame.get_center())
			await _snap(camera, area + "_" + key, frame)
	quit()

## 近景把同一个主角放在本间最近的可走格，用作家具的身高参照。
func _room_stand(layout: Dictionary, room_name: String, center: Vector2) -> Vector2:
	var best := Vector2.INF
	for room in layout.rooms:
		if room.name != room_name: continue
		var r: Array = room.rect
		for y in range(int(r[1]), int(r[1] + r[3])):
			for x in range(int(r[0]), int(r[0] + r[2])):
				if not layout.codes[layout.rows[y][x]].walk: continue
				var point := Vector2(x + 0.5, y + 0.5)
				if point.distance_squared_to(center) < best.distance_squared_to(center):
					best = point
	return best * 16.0

func _snap(camera: Camera2D, label: String, bounds: Rect2) -> void:
	var box := bounds.grow(0.7)
	camera.position = box.get_center() * 16
	camera.zoom = Vector2.ONE * minf(root.size.x / (16 * box.size.x), root.size.y / (16 * box.size.y))
	camera.force_update_scroll()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(label + ".png")))
	if err != OK:
		push_error("无法保存 " + label)
		quit(1)
	print("CAPTURE ", label, " ", box, " zoom ", camera.zoom.x)
