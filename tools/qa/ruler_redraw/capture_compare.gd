extends SceneTree
## 比例尺重画改前改后同位置对照（洒水器、诱虫灯、稻草人、腌菜桶、秋收节会场）。参数是截图输出目录。
## 用法：Godot --path . --script res://tools/qa/ruler_redraw/capture_compare.gd -- <输出目录>
const Museum = preload("res://runtime/museum.gd")
const MuseumView = preload("res://ui/clear_farm/museum_view.gd")
const Exhibit = preload("res://core/museum_exhibit.gd")
const SpriteArt = preload("res://ui/components/content_sprite.gd")
var farm
var camera := Camera2D.new()
var out: String

func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	call_deferred("_capture")

func _go(area: String, at: Vector2) -> void:
	farm.session._area = area
	farm.session.set_player_position(at)
	farm._arrive({"ok": true})
	farm.player.position = at
	farm._sync_view(true)
	farm.canvas.hide()
	farm.grid_target.hide()
	farm.grid_overlay.hide()
	for node in farm.npc_nodes.values(): node.hide()

func _shot(label: String, center: Vector2, zoom: float) -> void:
	camera.make_current()
	camera.position = center
	camera.zoom = Vector2.ONE * zoom
	camera.force_update_scroll()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(out.path_join(label + ".png")) != OK: quit(1)
	print("CAPTURE ", label)

func _capture() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://ruler_redraw_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm.set_process(false)
	farm.guide.enabled = false
	farm.story_check = false
	farm.session.advance_time(240.0)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	root.add_child(camera)
	_go("farm", Vector2(480,408))
	farm.state.trees = []
	farm.state.machines = []
	var devices := ["sprinkler","lure_lamp","decor_scarecrow","pickle_jar"]
	for i in devices.size():
		var device: String = devices[i]
		farm.state.machines.append({"plot_id":farm.Map.plot_id(Vector2i(25+i*2,26)), "device":device,"content_id":farm.session.item_content_id(device),"ready":false})
	farm._sync_machines()
	farm.player.position = Vector2(390,424)
	await _shot("农场设备", Vector2(466,400), 6.0)
	_go("shop_street",Vector2(45,48)*16)
	farm._festival_decor_marks({"festival_id":"festival.autumn_harvest","decor_areas":["shop_street"]})
	await _shot("节日会场",Vector2(45,44)*16,4.8)
	quit()
