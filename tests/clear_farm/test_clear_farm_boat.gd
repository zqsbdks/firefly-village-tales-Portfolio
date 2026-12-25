extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 天镜湖的旧船（2026-11-07，runtime/clear_world.gd 的 BOAT）：湖心岛走不过去；天镜湖打通后请浦田岩男修（交 1 个木材，占位），
## 修好后在码头、岛上的小码头按 E 来回坐船；修没修好进存档。
const TileMaps = preload("res://runtime/tile_maps.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	test_boat_data()
	test_boat_session()
	await test_boat_ui()
	print("Clear farm boat: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func reach(area: String, from: Vector2i, to: Vector2i) -> bool:
	var size: Vector2i = TileMaps.facts(area).size
	var seen = {from: true}
	var todo = [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if c == to: return true
		for n in [c + Vector2i(1, 0), c + Vector2i(-1, 0), c + Vector2i(0, 1), c + Vector2i(0, -1)]:
			if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y or seen.has(n): continue
			if not TileMaps.walkable(area, Vector2((n.x + 0.5) * 16.0, (n.y + 0.5) * 16.0)): continue
			seen[n] = true
			todo.append(n)
	return false


func test_boat_data() -> void:
	var area = str(World.BOAT.area)
	for end in ["dock", "island"]:
		check(TileMaps.walkable(area, World.boat_at(end)) and World.boat_end(area, World.boat_at(end)) == end, "the %s end can be stood on" % end)
	var dock = Vector2i(int(World.BOAT.dock[0]), int(World.BOAT.dock[1]))
	var island = Vector2i(int(World.BOAT.island[0]), int(World.BOAT.island[1]))
	check(not reach(area, dock, island), "the island cannot be walked to")
	check(World.boat_end("farm", World.boat_at("dock")) == "", "the boat is only on 天镜湖")


func keeper_available(s) -> Dictionary:
	for i in 100:
		for c in s.live_characters():
			if str(c.id) == str(World.BOAT.keeper) and c.get("available", true) and not c.get("asleep", false): return c
		s.advance_time(10.0, false)
	return {}


func test_boat_session() -> void:
	var s = new_session()
	check(not s.boat_status().repaired, "the old boat is broken at first")
	goto(s, "mirror_lake", World.boat_at("dock"))
	check(str(s.boat_ride().get("error", "")) == "boat_broken", "a broken boat cannot be ridden")
	# 2026-11-09 起修船交木板 30、钉子 20、生漆 2（旧物品表是钢钉 20、麻绳 5）和 1500G 工钱（World.BOAT）。
	var need: Dictionary = World.boat_cost()
	check(int(need.money) == 1500 and int(need.items.get("plank", 0)) == 30 and not need.items.is_empty(), "the boat takes planks, nails, caulking and 1500G: " + str(need))
	var stock := []
	for item in need.items: stock.append({"id": item, "quantity": int(need.items[item]), "quality": 0})
	fixture_resources(s, 2000, stock)
	var keeper = keeper_available(s)
	check(not keeper.is_empty(), "浦田岩男 is about today")
	if keeper.is_empty(): return
	goto(s, str(keeper.area), Vector2(keeper.position[0], keeper.position[1]))
	reject(s, "boat_repair", {}, "the lake must be reachable first")
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game["gates"] = ["cedar_log"]
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "the fallen cedar cleared (fixture)")
	s.ledger = candidate
	keeper = keeper_available(s)
	goto(s, str(keeper.area), Vector2(keeper.position[0], keeper.position[1]))
	run(s, "boat_repair", {})
	check(s.boat_status().repaired and s._quantity("plank") == 0 and int(s.view().money) == 500, "浦田岩男 mends the boat for the materials and 1500G")
	reject(s, "boat_repair", {}, "the boat is mended once")
	goto(s, "mirror_lake", World.boat_at("dock"))
	var there = s.boat_ride()
	check(there.get("ok", false) and str(there.to) == "island" and s.player_position.distance_to(World.boat_at("island")) < 1.0, "the boat takes you to the island")
	var back = s.boat_ride()
	check(back.get("ok", false) and str(back.to) == "dock" and s.player_position.distance_to(World.boat_at("dock")) < 1.0, "and back to the dock")
	goto(s, "mirror_lake", World.boat_at("dock") + Vector2(0, 160))
	check(str(s.boat_ride().get("error", "")) == "boat_out_of_reach", "the boat is boarded at a dock")
	var file = temp_root + "/boat.json"
	check(s.save_game(file).ok, "save with the mended boat")
	var again = Session.new()
	again.configure_map("clear_farm")
	check(again.load_game(file).get("ok", false) and again.boat_status().repaired, "the mended boat survives a reload")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(file))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.boat = "yesterday"
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var bad_file = temp_root + "/boat_bad.json"
	var f = FileAccess.open(bad_file, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
	var bad = Session.new()
	bad.configure_map("clear_farm")
	check(not bad.load_game(bad_file).get("ok", false), "a malformed boat record is refused")


func test_boat_ui() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/boat_ui_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.start_new_game()
	farm._close_modal()
	farm.session._area = "mirror_lake"
	farm.session.set_player_position(World.boat_at("dock"))
	farm._apply_area()
	check(farm.main_marks.size() >= 2, "the boat and the island dock are marked")
	farm.context_action()
	check(farm.modal_kind == "boat", "E at the broken boat says who can mend it")
	farm._close_modal()
	farm.queue_free()
	await process_frame
