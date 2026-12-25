extends SceneTree
## 2026-11-19 新座位（梳妆台凳、钢琴凳、片山家牌桌四把椅、海上舟宴坐垫）验收截图。
## 包含主角坐姿近景图与相关村民按日程就座图，输出至 reports/seat_shots_20261119/。
var farm
var s
var out_dir := "res://reports/seat_shots_20261119/"


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func():
		push_error("capture_seat_shots_20261119 watchdog timeout (300s)")
		OS.kill(OS.get_process_id())
	)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _snap(name: String, focus: Vector2, zoom_scale := 3.5) -> void:
	farm.canvas.hide()
	farm.grid_overlay.hide()
	farm.grid_target.hide()
	if is_instance_valid(farm.area_banner):
		farm.area_banner.queue_free()
	if is_instance_valid(farm.tip_panel):
		farm.tip_panel.visible = false
	farm.camera.zoom = Vector2(zoom_scale, zoom_scale)
	farm.camera.position = focus - Vector2(0, 14)
	farm.camera.position_smoothing_enabled = false
	farm.camera.force_update_scroll()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("SHOT ", name)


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
	for i in 6:
		farm._tick_chairs(0.05)
	await _snap(shot_name, seat.pos)
	farm._stand_up()


func _goto_day_minute(target_day: int, target_minute: int) -> void:
	const ClearMapScript = preload("res://runtime/clear_farm_map.gd")
	while int(s.view().day) < target_day:
		s._area = "farm"
		s.set_player_position(ClearMapScript.SPAWN)
		var r: Dictionary = s.command("sleep")
		if not r.get("ok", false):
			push_error("sleep failed at day %d: %s" % [int(s.view().day), str(r)])
			break
	var cur_min: int = int(s.view().minute)
	if target_minute > cur_min:
		s.advance_time(float(target_minute - cur_min), false)


func _set_clock(day: int, minute: int) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	var clk = JSON.parse_string(doc.state.domains[s.NS]["clock"])
	clk.state.day = day
	clk.state.minute = minute
	doc.state.domains[s.NS]["clock"] = JSON.stringify(clk)
	var c = s._ledger()
	c.load_json(JSON.stringify(doc))
	s.ledger = c
	s._clock_dm_ledger = -1
	s._tick_domains = {}


func _shot_villagers_at(area: String, day: int, minute: int, focus: Vector2, shot_name: String) -> void:
	_goto_day_minute(day, minute)
	print("[shots] clock now day=", s.view().day, " min=", s.view().minute, " weather=", s.view().weather)
	s._area = area
	# 把主角移到角落避免挡住牌桌
	s.set_player_position(Vector2(32, 32))
	farm.player.position = Vector2(32, 32)
	farm._apply_area()
	farm._sync_view()
	farm._update_npcs()
	for i in 100:
		for n in farm.npc_nodes.values():
			n._process(0.02)
		farm._tick_chairs(0.02)
	for tween in get_processed_tweens():
		tween.kill()
	for n in farm.npc_nodes.values():
		n.set_process(false)
	var seated_info := []
	for pid in farm.npc_nodes:
		var n = farm.npc_nodes[pid]
		if str(n.seat_id) != "" and str(n.seat_id).begins_with(area + ":"):
			seated_info.append("%s@%s(%s)" % [pid, n.seat_id, n.face])
	print("VILLAGERS ", shot_name, " seated_in_area=", seated_info)
	await _snap(shot_name, focus, 3.0)
	for n in farm.npc_nodes.values():
		n.set_process(true)


func _start() -> void:
	print("[shots] loading clear_farm.tscn...")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.test_runs/seat_shots_save/"))
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "res://.test_runs/seat_shots_save/"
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

	# 1. 梳妆台凳（6处）
	print("[shots] 1. dresser_stool...")
	for area in ["room_mayor", "room_ranch_2f", "room_grocery_2f", "room_dyework_2f", "room_katayama", "room_nomura_2f"]:
		var list: Array = s.seats(area).filter(func(x): return str(x.art).ends_with("dresser_stool.png"))
		if not list.is_empty():
			await _goto_and_sit(area, list[0], "01_player_dresser_stool_%s" % area)

	# 2. 钢琴凳（room_kashiwagi）
	print("[shots] 2. piano_stool...")
	var pianos: Array = s.seats("room_kashiwagi").filter(func(x): return str(x.art).ends_with("piano_stool.png"))
	if not pianos.is_empty():
		await _goto_and_sit("room_kashiwagi", pianos[0], "02_player_piano_stool_room_kashiwagi")

	# 3. 片山家牌桌椅（4把）
	print("[shots] 3. katayama card chairs...")
	var card_pos: Vector2 = s.TileMaps.facts("room_katayama").get("points", {}).get("牌桌", Vector2.ZERO)
	var card_chairs: Array = s.seats("room_katayama").filter(func(x):
		return str(x.art).find("f04_01_") >= 0 and (x.pos as Vector2).distance_to(card_pos) <= 48.0
	)
	for i in card_chairs.size():
		var c: Dictionary = card_chairs[i]
		await _goto_and_sit("room_katayama", c, "03_player_katayama_chair_%d_%s" % [i, c.face])

	# 4. 相关村民按日程坐片山家牌桌（春 3 日周三 18:30 三人打牌、春 7 日周日 14:30 三人下棋）
	print("[shots] 4. villagers at katayama card table...")
	await _shot_villagers_at("room_katayama", 3, 18 * 60 + 30, card_pos, "05_villagers_katayama_wed_1830")
	await _shot_villagers_at("room_katayama", 7, 14 * 60 + 30, card_pos, "05_villagers_katayama_sun_1430")

	# 5. 海上舟宴宴席坐垫（夏 24 日 10:00）
	print("[shots] 5. banquet_cushion...")
	_set_clock(52, 600)
	var banquets: Array = s.seats("shiomi_harbor").filter(func(x): return str(x.id).find(":fest_banquet_table_") >= 0)
	if banquets.size() >= 5:
		await _goto_and_sit("shiomi_harbor", banquets[0], "04_player_banquet_top_down")
		await _goto_and_sit("shiomi_harbor", banquets[4], "04_player_banquet_bottom_up")

	print("capture_seat_shots_20261119 DONE")
	quit()
