extends SceneTree
## 比例尺重画：节日座位有人坐着的同位置截图（改前改后各跑一次）。参数：输出目录 [banquet|circus]。
## banquet：夏 24 海上舟宴岸上宴席；circus：春 8 巡回马戏团观众席长凳。
## 用法：Godot --path . --script res://tools/qa/ruler_redraw/capture_banquet.gd -- <输出目录> [banquet|circus]
const Seats := preload("res://runtime/seats.gd")
const NpcSprite := preload("res://ui/clear_farm/npc_sprite.gd")
var farm
var camera := Camera2D.new()
var out: String
var mode := "banquet"
# 场景：第几天、几点、地图、座位编号片段、相机中心（格）、坐哪几个座位
const SCENES := {
	"banquet": [52, 1080, "shiomi_harbor", ":fest_banquet_table_", Vector2(52, 30), [0, 2, 5, 7, 9, 12], "宴席有人坐"],
	"circus": [8, 700, "bus_stop", ":fest_bench_", Vector2(36, 23), [0, 1, 3, 4, 7, 8, 10, 13], "马戏团观众席有人坐"],
}

func _initialize() -> void:
	create_timer(1500).timeout.connect(func(): quit(2))
	out = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 1: mode = OS.get_cmdline_user_args()[1]
	DirAccess.make_dir_recursive_absolute(out)
	call_deferred("_capture")

func _capture() -> void:
	# 先用不带画面的会话推进到夏 24 日海上舟宴、存档，再让农场读档（挂着画面推进太慢）
	var pre = preload("res://tests/support/deterministic_session.gd").new()
	pre.configure_map("clear_farm")
	pre.autosave_path = "user://ruler_banquet_auto.json"
	pre.new_game()
	var sc: Array = SCENES[mode]
	while int(pre.view().day) < int(sc[0]):
		pre.advance_time(1200.0, false)
	var cur: int = int(pre.view().minute)
	if cur < int(sc[1]): pre.advance_time(float(int(sc[1]) - cur), false)
	var save_path := "user://ruler_seat_%s.json" % mode
	pre.save_game(save_path)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://ruler_banquet_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm._load_save(save_path)
	farm._close_modal()
	farm.set_process(false)
	farm.guide.enabled = false
	farm.story_check = false
	var s = farm.session
	print("读档后 第 %d 天 %d 分" % [int(s.view().day), int(s.view().minute)])
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	root.add_child(camera)
	var at: Vector2 = (sc[4] + Vector2(0, 3)) * 16
	s._area = str(sc[2])
	s.set_player_position(at)
	farm._arrive({"ok": true})
	farm.player.position = at
	var seats: Array = s.seats(str(sc[2])).filter(func(x): return str(x.id).find(str(sc[3])) >= 0)
	var who := ["katayama_fumi","hanai_kano","hanai_yu","saegusa_wataru","katayama_tatsuo","nomura_momo","fujino_sohei","hamano_konagi"]
	farm._sync_view(true)
	for node in farm.npc_nodes.values(): node.hide()  # 真村民藏起来，只留演示人物，看得清坐姿
	var k := 0
	for idx in sc[5]:
		if idx >= seats.size() or k >= who.size(): continue
		var seat: Dictionary = seats[idx]
		var demo = NpcSprite.new()
		demo.setup("npc." + who[k], Color.WHITE, "", null)
		farm.layer.add_child(demo)
		farm._hold(demo, str(sc[2]))
		farm.npc_nodes["demo." + who[k]] = demo
		demo.area_id = str(sc[2])
		demo.water_probe = farm._npc_in_water
		demo.position = seat.pos as Vector2
		demo.visible = true
		s.take_seat("demo." + who[k], str(seat.id))
		demo.seat_id = str(seat.id)
		demo.seat_bound = true
		demo.seat_pose = str(seat.pose)
		demo.layer_seat = demo.layer_for(farm.session._seat_by_id(str(seat.id)))  # 同农场给真村民的分层（farm.gd 设 layer_seat 那段）
		demo.seat_shift = (seat.pos as Vector2) - demo.position
		demo.chair_pull = Vector2.ZERO
		demo.face = str(seat.face)
		demo.stance = "sit"
		k += 1
	for i in 60: await process_frame
	farm.canvas.hide()
	farm.grid_target.hide()
	farm.grid_overlay.hide()
	camera.make_current()
	camera.position = (sc[4] as Vector2) * 16
	camera.zoom = Vector2.ONE * 5.0
	camera.force_update_scroll()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(str(sc[6]) + ".png"))
	print("CAPTURE ", mode, " 座位数 ", seats.size(), " 坐下 ", k)
	quit()
