extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 挡住 6 张图的关卡（2026-11-07，runtime/clear_world.gd 的 GATES）：倒木、落石、断桥清开前走不到后面的出口、清开后走得到；
## 石门没开进不去；2026-11-09 起倒木要铜斧、落石要铜镐、断桥交木材石头铁矿石和 5000G、石门要先修好宝物殿（World.GATES）；
## 打通后村民日程、钓鱼大会会场、风物志足迹跟着变；存档核对。
const TileMaps = preload("res://runtime/tile_maps.gd")
const Villagers = preload("res://runtime/villagers.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	test_gate_data()
	test_gate_session()
	await test_gate_ui()
	print("Clear farm gates: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_gate_ui() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/gates_ui_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.start_new_game()
	farm._close_modal()
	farm.session._area = "kyokyoku_trail"
	farm.session.set_player_position(Vector2(39.5, 5.5) * 16.0)
	farm._sync_view()
	farm._apply_area()
	check(farm.gate_marks.has("crater_rocks"), "the rockfall is marked on 九曲山道")
	farm.context_action()
	# 2026-11-19 弹窗图形化：说明文字只在悬停提示里，按文字和提示一起查。
	var told := ""
	for child in farm.modal_body.find_children("*", "Control", true, false):
		if child is Label: told += str(child.text)
		told += str(child.tooltip_text)
	check(farm.modal_kind == "gate" and "镐子" in told and "铜" in told, "E by the rocks says a copper pickaxe is needed: " + told)
	var button: Button = null
	for child in farm.modal_body.get_children():
		if child is Button and "敲开" in str(child.text) + str(child.tooltip_text): button = child
	check(button != null and button.disabled, "the button waits for a copper pickaxe")
	farm._close_modal()
	set_tool_level(farm.session, "pickaxe", 1)
	farm._sync_view()
	farm._open_gate("crater_rocks")
	check(farm.state.get("gates", []) == ["crater_rocks"] and farm._walkable(Vector2(39.5, 3.5) * 16.0), "a copper pickaxe clears the rocks and the path is walkable on screen")
	farm.queue_free()
	await process_frame


## 从 start 走得到哪些格（opened：清开的关卡）。
func _reach(area: String, start: Vector2, opened: Array) -> Dictionary:
	var f: Dictionary = TileMaps.facts(area)
	var size: Vector2i = f.size
	var first := Vector2i((start / 16.0).floor())
	var seen := {first: true}
	var todo := [first]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y: continue
			if not World.walkable(area, (Vector2(n) + Vector2(0.5, 0.5)) * 16.0, {}, opened): continue
			seen[n] = true
			todo.append(n)
	return seen


func _exit_to(area: String, target: String) -> Dictionary:
	for e in TileMaps.facts(area).exits:
		if str(World.tile_target(e).get("area", "")) == target: return e
	return {}


func test_gate_data() -> void:
	var opened_maps := World.unlocked_maps(World.GATES.keys())
	opened_maps.sort()
	check(opened_maps == ["aoba_gorge", "cedar_forest", "mirror_lake", "reed_boardwalk", "star_crater", "underground_stream"], "the four gates open the six blocked maps")
	for id in ["cedar_log", "crater_rocks", "aoba_bridge"]:
		var g: Dictionary = World.GATES[id]
		var area := str(g.area)
		var target := str(g.opens[0])
		var e := _exit_to(area, target)
		check(not e.is_empty(), id + " leads to an exit")
		if e.is_empty(): continue
		var cell: Vector2i = e.cells[0]
		var start: Vector2 = TileMaps.facts(area).points.values()[0]
		for p in TileMaps.facts(area).points.values():
			if _reach(area, p, []).size() > _reach(area, start, []).size(): start = p
		var closed := _reach(area, start, [])
		var open := _reach(area, start, [id])
		var blocked_before := true
		for r in g.cells:
			for y in range(r[1], r[1] + r[3]):
				for x in range(r[0], r[0] + r[2]):
					if TileMaps.walkable(area, (Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0): blocked_before = false
		check(blocked_before, id + " cells are blocked on the map")
		check(not closed.has(cell) and open.has(cell), "%s: the exit to %s is reachable only after clearing" % [id, target])
	check(World.gate_for("underground_stream") == "stream_door" and World.gate_for("reed_boardwalk") == "cedar_log" and World.gate_for("misake") == "", "which gate guards which map")
	# 2026-11-09 正式条件：照世界地图规划（铜斧、铜镐、修桥材料、宝物殿的石钥匙），修桥照档案原来的数。
	check(World.GATES.cedar_log.tool == "axe" and int(World.GATES.cedar_log.level) == 1 and World.GATES.crater_rocks.tool == "pickaxe" and str(World.GATES.stream_door.region) == "ruin_08", "the axe, the pickaxe and the treasure-hall key")
	var bridge: Dictionary = World.gate_cost("aoba_bridge")
	check(int(bridge.money) == 5000 and bridge.items == {"wood": 150, "stone": 100, "iron_ore": 10}, "the bridge takes 150 wood, 100 stone, 10 iron ore and 5000G: " + str(bridge))
	for id in World.GATES:
		check(not World.GATES[id].has("needs") or not World.gate_cost(id).items.is_empty(), id + " names resolve to items")


func test_gate_session() -> void:
	var s = new_session()
	var log_spot := Vector2(115.5, 40.5) * 16.0
	goto(s, "cicada_forest", log_spot)
	check(s.player_position == log_spot, "stand by the fallen log")
	check(s._footprints_missing().has("cedar_forest"), "the blocked maps now count as footprints")
	var plain: Dictionary = s.command("gate_open", {"gate_id": "cedar_log"})
	check(not plain.get("ok", false) and str(plain.get("error", "")) == "gate_tool_required", "a plain axe cannot cut the fallen cedar")
	reject(s, "gate_open", {"gate_id": "nowhere"}, "unknown gate")
	set_tool_level(s, "axe", 1)
	goto(s, "cicada_forest", Vector2(60, 60) * 16.0)
	reject(s, "gate_open", {"gate_id": "cedar_log"}, "too far from the log")
	goto(s, "cicada_forest", log_spot)
	var money_before: int = int(s.view().money)
	var r = run(s, "gate_open", {"gate_id": "cedar_log"})
	check(s.view().gates == ["cedar_log"] and int(s.view().money) == money_before and str(r.result.gate.name) == "倒木", "a copper axe clears the log, nothing handed in")
	reject(s, "gate_open", {"gate_id": "cedar_log"}, "already cleared")
	var through := Vector2(116.5, 40.5) * 16.0
	s.set_player_position(through)
	check(s.player_position == through, "the cleared log is walkable")
	var e := _exit_to("cicada_forest", "cedar_forest")
	s.set_player_position(TileMaps.exit_rect(e).get_center())
	var went = s.travel_tile(str(e.name))
	check(went.get("ok", false) and s.current_area() == "cedar_forest", "into 千年杉林")
	check(s._village_facts(int(s.view().day)).unlocked.has("mirror_lake"), "villager plans see 天镜湖 opened")
	var fishing: Array = s._festival_phases("festival.autumn_fishing")
	check(str(fishing[0].center[0]) == "mirror_lake", "the fishing festival moves to 天镜湖 once it is reachable")
	# 断桥：交木材 150、石头 100、铁矿石 10 和 5000G 修好（2026-11-09，照档案原来修桥的数）。
	var bridge_spot := Vector2.ZERO
	for dy in range(-3, 5):
		for dx in range(-3, 6):
			var p := (Vector2(6 + dx, 37 + dy) + Vector2(0.5, 0.5)) * 16.0
			if bridge_spot == Vector2.ZERO and TileMaps.walkable("misake", p) and World.gate_near("misake", p) == "aoba_bridge": bridge_spot = p
	check(bridge_spot != Vector2.ZERO, "somewhere to stand by the broken bridge")
	goto(s, "misake", bridge_spot)
	reject(s, "gate_open", {"gate_id": "aoba_bridge"}, "the bridge waits for materials")
	# 每格最多 99 个，分开放
	fixture_resources(s, 6000, [{"id": "wood", "quantity": 99, "quality": 0}, {"id": "wood", "quantity": 51, "quality": 0}, {"id": "stone", "quantity": 99, "quality": 0}, {"id": "stone", "quantity": 1, "quality": 0}, {"id": "iron_ore", "quantity": 10, "quality": 0}])
	run(s, "gate_open", {"gate_id": "aoba_bridge"})
	check(s.view().gates.has("aoba_bridge") and int(s.view().money) == 1000 and s._quantity("wood") == 0 and s._quantity("iron_ore") == 0, "materials and 5000G mend the bridge")
	patch_game(s, func(g): g.gates = ["cedar_log"])
	# 石门：出口在，关着进不去
	var door := _exit_to("aoba_gorge", "underground_stream")
	check(not door.is_empty(), "the stone door is an exit")
	goto(s, "aoba_gorge", TileMaps.exit_rect(door).get_center())
	var locked = s.travel_tile(str(door.name))
	check(str(locked.get("error", "")) == "gate_locked" and str(locked.get("gate", "")) == "stream_door", "the stone door is locked")
	goto(s, "aoba_gorge", TileMaps.exit_rect(door).get_center() + Vector2(0, 20))
	var keyless: Dictionary = s.command("gate_open", {"gate_id": "stream_door"})
	check(not keyless.get("ok", false) and str(keyless.get("error", "")) == "gate_key_required", "the stone door needs the key from the repaired treasure hall")
	# 修好宝物殿要先修完前七处、试炼之窟 30 层，这里用夹具直接记成石门已开（开门条件上面核对过）。
	patch_game(s, func(g): g.gates = ["cedar_log", "stream_door"])
	s.set_player_position(TileMaps.exit_rect(door).get_center())
	check(s.travel_tile(str(door.name)).get("ok", false) and s.current_area() == "underground_stream", "through the opened stone door")
	var path: String = temp_root + "/gates.json"
	goto(s, "cicada_forest", through)
	check(s.save_game(path).ok, "save standing on the cleared log")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok and loaded.view().gates == ["cedar_log", "stream_door"] and loaded.current_area() == "cicada_forest" and loaded.player_position == through, "gates and the spot on the cleared log survive a reload")
	var bad: String = temp_root + "/gates_bad.json"
	for patch in [func(g): g.gates = ["nowhere"], func(g): g.gates = ["cedar_log", "cedar_log", "stream_door"], func(g): g.gates = "cedar_log"]:
		_write_patched(path, bad, patch)
		check(not loaded.load_game(bad).ok, "bad gate record rejected (unknown, duplicate, not a list)")
	_write_patched(path, bad, func(g): g.gates = ["stream_door"])
	check(loaded.load_game(bad).ok and loaded.player_position != through and loaded.current_area() == "cicada_forest", "standing on a log that is not cleared: moved off it on load")


func _write_patched(source: String, target: String, patch: Callable) -> void:
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(source))
	var payload = JSON.parse_string(envelope.payload)
	patch.call(payload.state.domains.game)
	# 11-18：关口打通日子（gate_days）只留还在名单里的，跟真游戏一致（名单本身不是列表的坏档照样留着去测拒读）
	var g: Dictionary = payload.state.domains.game
	if g.get("gate_days") is Dictionary and g.get("gates") is Array:
		for k in g.gate_days.keys():
			if not k in g.gates: g.gate_days.erase(k)
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var f := FileAccess.open(target, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
