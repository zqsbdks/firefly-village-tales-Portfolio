extends SceneTree
## Q14 新增座位截图验收（2026-11-18）：
## 1. 梳妆台凳（6处卧室 dresser_stool）
## 2. 钢琴凳（room_kashiwagi piano_stool）
## 3. 片山家牌桌椅（room_katayama 4把牌桌椅）
## 4. 宴席坐垫（shiomi_harbor 夏24海上舟宴 上排朝下、下排朝上）
const Map = preload("res://runtime/clear_farm_map.gd")
var farm
var s
var out_dir := "res://reports/seats_q14_20261118/"


func _initialize() -> void:
	# 300 秒看门狗，超时强杀自身进程防挂死
	create_timer(300.0).timeout.connect(func():
		push_error("capture_seats_q14 watchdog timeout (300s)")
		OS.kill(OS.get_process_id())
	)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await frames(20)
	if is_instance_valid(farm.area_banner):
		farm.area_banner.queue_free()
	if is_instance_valid(farm.tip_panel):
		farm.tip_panel.visible = false
	await frames(2)
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("SHOT ", name, " seat=", s.seat_of("player"), " pose=", farm.player.seat_pose, " face=", farm.player.seat_face)


func _goto_and_sit(area: String, seat: Dictionary, shot_name: String) -> void:
	s._area = area
	farm._apply_area()
	var near: Vector2 = seat.pos + Vector2(0, 14)
	if str(seat.face) == "down":
		near = seat.pos + Vector2(0, -14)
	elif str(seat.face) == "left":
		near = seat.pos + Vector2(14, 0)
	elif str(seat.face) == "right":
		near = seat.pos + Vector2(-14, 0)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p: Vector2 = seat.pos + Vector2(dx * 16.0, dy * 16.0)
			if s.TileMaps.walkable(area, p) and s.Seats.distance(seat, p) <= s.Seats.REACH:
				near = p
				break
	s.set_player_position(near)
	farm.player.position = near
	farm._sync_view()
	var res: Dictionary = s.sit(str(seat.id), "down")
	if not res.get("ok", false):
		push_error("SIT FAILED %s %s: %s" % [area, seat.id, str(res)])
		return
	farm._apply_seat()
	await shot(shot_name)
	farm._stand_up()


func _start() -> void:
	print("[q14] loading clear_farm.tscn...")
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_seats_q14/"
	root.add_child(farm)
	await process_frame
	print("[q14] start_new_game...")
	farm.start_new_game()
	farm._close_modal()
	farm.guide.enabled = false
	farm.story_check = false
	s = farm.session
	print("[q14] new game started, step 1 dresser_stool...")

	# 1. 梳妆台凳（6处）
	for area in ["room_mayor", "room_ranch_2f", "room_grocery_2f", "room_dyework_2f", "room_katayama", "room_nomura_2f"]:
		print("[q14] checking dresser_stool in ", area)
		var list: Array = s.seats(area).filter(func(x): return str(x.art).ends_with("dresser_stool.png"))
		if not list.is_empty():
			await _goto_and_sit(area, list[0], "dresser_stool_%s" % area)

	# 2. 钢琴凳（room_kashiwagi）
	print("[q14] step 2 piano_stool...")
	var pianos: Array = s.seats("room_kashiwagi").filter(func(x): return str(x.art).ends_with("piano_stool.png"))
	if not pianos.is_empty():
		await _goto_and_sit("room_kashiwagi", pianos[0], "piano_stool_room_kashiwagi")

	# 3. 片山家牌桌椅（4把）
	print("[q14] step 3 katayama card chairs...")
	var card_pos: Vector2 = s.TileMaps.facts("room_katayama").get("points", {}).get("牌桌", Vector2.ZERO)
	var card_chairs: Array = s.seats("room_katayama").filter(func(x):
		return str(x.art).find("f04_01_") >= 0 and (x.pos as Vector2).distance_to(card_pos) <= 48.0
	)
	for i in card_chairs.size():
		var c: Dictionary = card_chairs[i]
		await _goto_and_sit("room_katayama", c, "katayama_card_chair_%d_%s" % [i, c.face])

	# 4. 海上舟宴宴席坐垫（直接置时钟到夏 24 日 10:00，避免逐日调用 view() 挂住）
	print("[q14] step 4 shiomi_harbor banquet_cushion...")
	var doc = JSON.parse_string(s.ledger.to_json())
	var clk = JSON.parse_string(doc.state.domains[s.NS]["clock"])
	clk.state.day = 52
	clk.state.minute = 600
	doc.state.domains[s.NS]["clock"] = JSON.stringify(clk)
	var c = s._ledger(); c.load_json(JSON.stringify(doc)); s.ledger = c
	s._clock_dm_ledger = -1
	s._tick_domains = {}
	var banquets: Array = s.seats("shiomi_harbor").filter(func(x): return str(x.id).find(":fest_banquet_table_") >= 0)
	print("[q14] banquets count=", banquets.size())
	if banquets.size() >= 5:
		await _goto_and_sit("shiomi_harbor", banquets[0], "banquet_cushion_top_down")
		await _goto_and_sit("shiomi_harbor", banquets[4], "banquet_cushion_bottom_up")

	print("capture_seats_q14 DONE")
	quit()
