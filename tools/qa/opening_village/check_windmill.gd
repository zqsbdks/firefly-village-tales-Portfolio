extends SceneTree
## 白天正常地图，镜头拉近候车亭，30 FPS 录 8 秒。开场到站另用 record_arrival.gd。
## 用法同 record_arrival.gd。
var farm


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://rec_windmill/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rec_windmill/"))
	root.add_child(farm)
	await process_frame
	farm.pending_profile = {"name": "小满", "gender": "female", "farm": ""}
	farm.start_new_game()
	farm._close_modal()
	farm.insect_look_due = false
	farm.insect_look_asked = true
	while farm.session.clock_day_minute()[1] < 600:
		if not farm.session.advance_time(10.0).get("ok", false):
			quit(1)
			return
	farm.session._area = "bus_stop"
	farm._apply_area()
	farm.view_zoom = 3.2
	var at := Vector2(384, 221)
	farm.session.set_player_position(at)
	farm.player.position = at
	farm._sync_view(true)
	farm._update_camera()
	for i in 240:
		await process_frame
		root.size = Vector2i(1280, 720)
		farm.focused = false
		farm._update_camera()
	farm.queue_free()
	await process_frame
	quit()
