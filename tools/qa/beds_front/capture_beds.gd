extends SceneTree
## 正面床换图核对截图。参数：输出目录 [villager|home]。
## villager：浜野家（room_hamano）木床 f_bed，演示村民躺上去；home：玩家家里默认木床旁摆双层床 furn_08_2、被褥 furn_07_5。
## 用法：Godot --path . --script res://tools/qa/beds_front/capture_beds.gd -- <输出目录> [villager|home]
const NpcSprite := preload("res://ui/clear_farm/npc_sprite.gd")
var farm
var camera := Camera2D.new()
var out: String
var mode := "villager"

func _initialize() -> void:
	create_timer(900).timeout.connect(func(): quit(2))
	out = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 1: mode = OS.get_cmdline_user_args()[1]
	DirAccess.make_dir_recursive_absolute(out)
	call_deferred("_capture")

func _capture() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://beds_front_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm.set_process(false)
	farm.guide.enabled = false
	farm.story_check = false
	var s = farm.session
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	root.add_child(camera)
	var center := Vector2.ZERO
	if mode == "home":
		s._area = "home"
		s.set_player_position(Vector2(160, 170))
		var doc = JSON.parse_string(s.ledger.to_json())
		for id in ["furn_08_2", "furn_07_5"]: doc.state.slots.append({"id": id, "quantity": 1, "quality": 0})
		var ledger = s._ledger()
		ledger.load_json(JSON.stringify(doc))
		s.ledger = ledger
		var placed := []
		for id in ["furn_08_2", "furn_07_5"]:
			var done := false
			for y in range(2, 9):
				for x in range(1, 18):
					if done: break
					if s.command("decor_place", {"item_id": id, "x": x, "y": y}).get("ok", false):
						done = true; placed.append([id, x, y])
		print("摆放 ", placed, " 家具 ", s.view().decor.home)
		farm._arrive({"ok": true})
		farm._sync_view(true)
		center = Vector2(8, 5) * 16
	else:
		var area := "room_hamano"
		s._area = area
		var seats: Array = s.seats(area).filter(func(x): return str(x.get("art", "")).find("f_bed") >= 0)
		print("床座位 ", seats.map(func(x): return x.id))
		var seat: Dictionary = seats[0]
		s.set_player_position((seat.pos as Vector2) + Vector2(0, 40))
		farm._arrive({"ok": true})
		farm.player.position = (seat.pos as Vector2) + Vector2(40, 40)
		farm._sync_view(true)
		for node in farm.npc_nodes.values(): node.hide()
		var who := "hamano_konagi"
		var demo = NpcSprite.new()
		demo.setup("npc." + who, Color.WHITE, "", null)
		farm.layer.add_child(demo)
		farm._hold(demo, area)
		farm.npc_nodes["demo." + who] = demo
		demo.area_id = area
		demo.position = seat.pos as Vector2
		demo.visible = true
		s.take_seat("demo." + who, str(seat.id))
		demo.seat_id = str(seat.id)
		demo.seat_bound = true
		demo.seat_pose = str(seat.pose)
		demo.layer_seat = demo.layer_for(s._seat_by_id(str(seat.id)))
		demo.seat_shift = Vector2.ZERO
		demo.chair_pull = Vector2.ZERO
		demo.face = str(seat.face)
		demo.stance = "lie"
		center = (seat.pos as Vector2) + Vector2(24, 8)
	for i in 60: await process_frame
	farm.canvas.hide()
	farm.grid_target.hide()
	farm.grid_overlay.hide()
	camera.make_current()
	camera.position = center
	camera.zoom = Vector2.ONE * 6.0
	camera.force_update_scroll()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(("村民家木床" if mode == "villager" else "玩家家三张床") + ".png"))
	print("CAPTURE ", mode)
	quit()
