extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 流萤村博物馆（2026-11-13，docs/gameplay/博物馆.md）：范围和图鉴一样、七个展厅展柜够摆；同一种只捐一次、变体算基础物品；
## 虫从捕虫笼捐；捐满总数、集齐一个厅给奖励；博物笔记交进去的同时算捐进博物馆；旧档里宝物殿的古物、博物笔记的标本读档时算已捐。
## 馆的室内图是地图会话做的（museum_1f/2f）；多数用例用会话子类假装人站在展柜前，test_closed 用真的点位。
const Museum = preload("res://runtime/museum.gd")
const Cat = preload("res://runtime/item_catalog.gd")
const MuseumView = preload("res://ui/clear_farm/museum_view.gd")


class OpenMuseum extends "res://tests/support/deterministic_session.gd":
	func _museum_built() -> bool: return true
	func _museum_reach(_hall: String) -> bool: return true


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	call_deferred("run_all")


func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_halls()
	test_closed()
	test_donate()
	test_insect_and_naturalist()
	test_old_saves()
	await test_screen()
	print("Clear farm museum: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func open_session():
	var s = OpenMuseum.new()
	s.fixture_seed = "museum#%d" % (serial + 1)
	s.quiet = true
	return new_session(s)


func ids(s) -> Array:
	return [s.FarmFishing.MAP_IDS, s.InsectLife.species().keys()]


func test_halls() -> void:
	var s = new_session()
	var fish: Array = ids(s)[0]
	var bugs: Array = ids(s)[1]
	var sizes := {}
	var fits := true
	for h in Museum.HALLS:
		var n: int = Museum.entries(str(h[0]), fish, bugs).size()
		sizes[h[0]] = n
		# 2026-11-16 鱼改在水族馆的缸里展（参观式展区）：展柜数 0，容量按展区表里这个厅的展品数算
		var room: int = int(h[4]) * int(h[5]) if int(h[4]) > 0 else preload("res://core/museum_exhibit.gd").cases_in(str(h[2])).reduce(func(acc, c): return acc + c.items.size(), 0)
		if room < n: fits = false
	check(sizes == {"fish": 60, "insect": 100, "crop": 105, "forage": 31, "mineral": 76, "relic": 40, "food": 158}, "seven halls hold the codex range: " + str(sizes))
	check(Museum.total(fish, bugs) == 570 and int(Museum.TOTAL_REWARDS[-1][0]) == 570, "570 kinds in all; the last reward is for all of them")
	check(fits, "every hall has enough cases for its kinds")
	check(Museum.hall_of("diamond", fish, bugs) == "mineral" and Museum.hall_of("mutant_turnip", fish, bugs) == "" and Museum.hall_of(Museum.donation_key("mutant_turnip"), fish, bugs) == "crop", "a mutant turnip counts as a turnip")
	check(Museum.HALL_REWARDS.keys().size() == 7 and Museum.HALL_REWARDS.values().all(func(g): return g.keys().all(func(n): return Cat.name_of(str(n)) != "")), "every hall reward is an existing item")
	check(Museum.TOTAL_REWARDS.all(func(row): return row[2].keys().all(func(n): return Cat.name_of(str(n)) != "")), "every total reward is an existing item")


func test_closed() -> void:
	# 2026-11-13 地图会话的室内图（museum_1f/2f）进来后博物馆就开了：在馆外捐不了，博物笔记也不再在家里收。
	var s = new_session()
	check(s._museum_built(), "the museum map is in, so the museum is open")
	check("museum_built" in s._village_facts(1).flags, "the session passes museum readiness to villager schedules")
	fixture_resources(s, 500, [{"id": "diamond", "quantity": 1, "quality": 0}, {"id": "turnip", "quantity": 1, "quality": 0}])
	check(s.command("museum_donate", {"item_id": "diamond"}).get("error", "") == "museum_out_of_reach", "outside the museum nothing can be donated")
	check(s.command("naturalist_donate", {"item_id": "turnip"}).get("error", "") == "museum_out_of_reach", "the naturalist notes are no longer taken at home")
	# 开馆时间（和佐伯史郎的日程对齐）：第 1 天是周一闭馆，早上 6 点从商店街进不去；周二 10 点能进。
	var door := ""
	for e in s.TileMaps.facts("shop_street").exits:
		if str(s.World.tile_target(e).get("area", "")) == "museum_1f": door = str(e.name); goto(s, "shop_street", s.TileMaps.exit_rect(e).get_center()); s.player_position = s.TileMaps.exit_rect(e).get_center()
	var shut = s.travel_tile(door)
	check(shut.get("error", "") == "museum_closed_hours", "on Monday morning the museum door is shut: %s" % str(shut))
	check(s.advance_time(820.0).ok, "advance to Monday evening")
	check(s.live_characters().any(func(n): return n.name == "佐伯史郎" and n.area == "museum_1f" and n.activity == "看书"),
		"the Monday reader can enter outside player hours")
	check(s.travel_tile(door).get("error", "") == "museum_closed_hours", "the night reader does not open the door for the player")
	check(Museum.open_at(600, 1, false) and not Museum.open_at(1020, 1, false) and not Museum.open_at(700, 0, false) and not Museum.open_at(700, 2, true), "open 10:00-17:00, shut on Mondays and festival days")
	var desk: Vector2 = s.TileMaps.facts("museum_1f").points[Museum.DESK_FRONT]
	goto(s, "museum_1f", desk)
	run(s, "naturalist_donate", {"item_id": "turnip"})
	run(s, "museum_donate", {"item_id": "diamond"})
	check(s._snapshot().museum.has("turnip") and s._snapshot().museum.has("diamond"), "at the front desk both work")


func test_donate() -> void:
	var s = open_session()
	var minerals: Array = Museum.entries("mineral", ids(s)[0], ids(s)[1]).slice(0, 10)
	var extra: Array = minerals.map(func(id): return {"id": id, "quantity": 1, "quality": 0})
	extra.append({"id": minerals[0], "quantity": 1, "quality": 0})
	fixture_resources(s, 500, extra)
	var first = run(s, "museum_donate", {"item_id": minerals[0]})
	check(first.result.museum.hall == "mineral" and s._snapshot().museum.has(minerals[0]) and s._quantity(minerals[0]) == 1, "a donation takes one from the bag and goes on show")
	reject(s, "museum_donate", {"item_id": minerals[0]}, "the same kind only once")
	var money := int(s.view().money)
	var last := {}
	for id in minerals.slice(1): last = run(s, "museum_donate", {"item_id": id})
	check(int(last.result.museum.count) == 10 and int(s.view().money) == money + 500, "the tenth donation pays 500G")
	fixture_resources(s, int(s.view().money), [{"id": "wood", "quantity": 1, "quality": 0}])
	reject(s, "museum_donate", {"item_id": "wood"}, "wood is not for the museum")
	# 集齐一个厅：山野采集 30 种全捐给一件主题小摆件。
	var forage: Array = Museum.entries("forage", ids(s)[0], ids(s)[1])
	fixture_resources(s, int(s.view().money), forage.map(func(id): return {"id": id, "quantity": 1, "quality": 0}))
	var done := {}
	for id in forage: done = run(s, "museum_donate", {"item_id": id})
	var prize := Cat.by_name("藤篮吊盆")
	check(done.result.museum.get("hall_complete", false) and s._quantity(prize) == 1, "filling the forage hall gives its keepsake")
	# 化石古物厅：佐伯史郎原来给宝物殿写的说明牌挪到博物馆。
	var pot := Cat.by_name("绳文土器碎片")
	fixture_resources(s, int(s.view().money), [{"id": pot, "quantity": 1, "quality": 0}])
	var relic = run(s, "museum_donate", {"item_id": pot})
	check(str(relic.result.museum.get("note", "")) == str(preload("res://runtime/main_story.gd").RELIC_NOTES["绳文土器碎片"]), "a relic comes with Saeki's label")


func test_insect_and_naturalist() -> void:
	var s = open_session()
	var doc = JSON.parse_string(s.ledger.to_json())
	fixture_slots(s, doc.state.slots.filter(func(slot): return str(slot.id) != "net"))
	home(s); run(s, "sleep")
	at_site(s, "ahu_insect_shop")
	s.advance_time(300.0, false)
	run(s, "npc_gift", {"gift_id": "ahu_welcome"})
	var cage: Dictionary = s._snapshot().get("insect_storage", {})
	var uid := str(cage.keys()[0])
	var species := str(cage[uid].bug.species)
	run(s, "museum_donate_insect", {"insect_id": uid})
	check(s._snapshot().museum.has(species) and not s._snapshot().has("insect_storage"), "an insect from the cage becomes a specimen")
	fixture_resources(s, 500, [{"id": "turnip", "quantity": 1, "quality": 0}])
	reject(s, "naturalist_donate", {"item_id": "turnip"}, "once the museum is open the naturalist notes are not taken outside it")
	museum_desk(s)
	run(s, "naturalist_donate", {"item_id": "turnip"})
	check(s._snapshot().museum.has("turnip") and s._snapshot().naturalist.donated.has("turnip"), "a naturalist specimen handed in at the desk counts for the museum too")


func test_old_saves() -> void:
	var s = new_session()
	var relic := str(Museum.entries("relic", ids(s)[0], ids(s)[1])[0])
	patch_game(s, func(game):
		var ms: Dictionary = game.get("main_story", {"seen": {}, "lore": {}, "evaluation": {}, "tasks": {}, "relics": {}})
		ms["relics"] = {relic: 1}
		game["main_story"] = ms
		game["naturalist"] = {"donated": {"potato": 1}, "claimed": {}})
	var path: String = temp_root + "/museum_old.json"
	check(s.save_game(path).ok, "save an old file with treasury relics and naturalist specimens")
	var t = Session.new()
	t.configure_map("clear_farm")
	var back = t.load_game(path)
	check(back.ok and t._snapshot().get("museum", {}).has(relic) and t._snapshot().museum.has("potato"), "loading counts treasury relics and naturalist specimens as donated: %s" % str(back))
	patch_game(s, func(game): game["museum"] = {"wood": 1})
	check(s.save_game(path).ok, "save with a bogus museum entry")
	var bad = Session.new()
	bad.configure_map("clear_farm")
	check(not bad.load_game(path).get("ok", false), "a museum entry the museum does not take is refused")


func test_screen() -> void:
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = OpenMuseum.new()
	farm.session.fixture_seed = "museum_ui"
	farm.session.quiet = true
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.save_root = temp_root + "/museum_ui/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	check(farm.start_new_game().get("ok", false), "new game on the screen")
	farm.story_check = false
	fixture_resources(farm.session, 500, [{"id": "diamond", "quantity": 1, "quality": 0}])
	farm._sync_view()
	MuseumView.show_hall(farm, "mineral")
	var rows: Array = farm.modal_body.get_children().filter(func(c): return c is HBoxContainer)
	check(rows.size() == 1, "the mineral hall offers the diamond in the bag")
	MuseumView._donate_item(farm, "diamond", "mineral")
	check(farm.state.get("museum", {}).get("donated", {}).has("diamond"), "donating from the hall window records it")
	farm._close_modal()
	farm.codex_kind = "mineral"
	for spread in 5:
		farm.book_spread = spread
		farm.show_menu("codex")
		if farm.modal.find_child("specimen_diamond", true, false) != null: break
	var card = farm.modal.find_child("specimen_diamond", true, false)
	check(card != null and card.get_node_or_null("museum_mark") != null, "the codex card carries a small donated stamp")
	MuseumView.show_desk(farm)
	# 2026-11-16 界面图形化：每个展厅一张卡（hall_<编号>），最后一张是博物笔记
	check(farm.modal_body.find_children("hall_*", "Button", true, false).size() == MuseumView.Museum.HALLS.size() + 1 and farm.modal_body.find_child("hall_naturalist", true, false) != null, "the desk lists every hall and the naturalist notes")
	farm.queue_free()
	await process_frame
