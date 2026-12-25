extends SceneTree
## Godot_console --path . --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --position -6000,-6000 --fixed-fps 60 --script res://tools/qa/ui_done_shots/capture_done.gd
## 可选参数（放在 -- 后面）：只输出编号落在指定范围的图，如 19 34。
## 需要实际的渲染驱动。存档放在本进程专用的 .test_runs 目录。

const FarmScene = preload("res://clear_farm.tscn")
const Session = preload("res://runtime/game_session.gd")
const FixtureSession = preload("res://tests/support/deterministic_session.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const Codex = preload("res://runtime/codex_book.gd")
const Festival = preload("res://runtime/festival_years.gd")
const Loc = preload("res://runtime/localization.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")
const Tiles = preload("res://runtime/tile_maps.gd")
const Museum = preload("res://ui/clear_farm/museum_view.gd")
const Catalog = preload("res://runtime/item_catalog.gd")
const OUT := "res://reports/ui_done_shots_20261118/"
const SIZE := Vector2i(1280, 720)
const MAYOR := "npc.fujino_sohei"
const BOXES := ["home:11,11", "home:12,11", "home:13,11"]
const STOCK := [["rod", 1, 0], ["turnip_seed", 12, 0], ["potato_seed", 6, 0],
	["turnip", 8, 0], ["strawberry", 6, 1], ["wood", 32, 0], ["stone", 18, 0], ["apple", 4, 0],
	["diamond", 2, 0], ["insect_jelly", 6, 0], ["leaf_feed", 9, 0], ["bait", 10, 0]]

var farm
var session
var error_count := 0
var number := 0
var first := 1
var last := 999
var known_details := {}


func _initialize() -> void:
	var deadline := Time.get_ticks_msec() + 300000
	process_frame.connect(func():
		if Time.get_ticks_msec() >= deadline:
			push_error("Screenshot timeout")
			quit(1))
	if DisplayServer.get_name() == "headless":
		push_error("Screenshots require a rendering driver")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if args.size() == 2:
		first = int(args[0])
		last = int(args[1])
	root.size = SIZE
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")


func _run() -> void:
	if not await _setup():
		quit(1)
		return
	await _notebook_shots()
	await _village_shots()
	await _home_shots()
	await _activity_shots()
	await _other_shots()
	await _title_shots()
	await _extra_shots()
	print("CAPTURE attempted=", number, " errors=", error_count)
	quit(1 if error_count else 0)


func _setup() -> bool:
	farm = FarmScene.instantiate()
	farm.session = FixtureSession.new()
	session = farm.session
	session.fixture_seed = "ui_done_shots_20261118"
	session.quiet = true
	farm.save_root = "res://.test_runs/ui_done_shots/save_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	farm.set_process(false)
	await process_frame
	Loc.set_language("zh")
	var save: String = farm.save_root + "farm_1.json"
	if not _check(farm.start_new_game(save, {"name": "小满", "gender": "female", "farm": "萤火农场"}), "new save"): return false
	farm._close_modal()
	farm.story_check = false
	farm.guide.enabled = false
	farm.key_help_until = 0.0
	farm.insect_look_due = false
	farm.insect_look_asked = true
	farm.text_speed = 0.0
	Session.unlock_all = true
	if not _check(_stock_save(), "stock save"): return false
	if not _check(session.save_game(save), "write test save"): return false
	if not _check(farm._load_save(save), "reload test save"): return false
	farm.key_help_until = 0.0
	farm.insect_look_due = false
	_place("farm", Map.farm_point("家门口") + Vector2(0, 44))
	_clear_messages()
	return true


func _stock_save() -> Dictionary:
	var doc = JSON.parse_string(session.ledger.to_json())
	var game: Dictionary = doc.state.domains.game
	game["backpack"] = 3
	game["guide"] = {"note": {"ship": 1, "forage": 1}, "todo": {"net": 1, "craft_box": 1}}
	game["main_story"] = {"lore": {"note.grandpa_1": 1, "note.grandma_1": 1}}
	doc.state.money = 8260
	var stored: Array = []
	var supplies := STOCK + [[Catalog.rid("fish_26_1"), 2, 0], [Catalog.rid("fish_35_1"), 2, 0]]
	for fertilizer in session.Config.fertilizer_items().values().slice(0, 3):
		supplies.append([fertilizer, 8, 0])
	for item in supplies:
		if not session.Config.items().has(item[0]):
			print("FIXTURE unknown item ", item[0])
			continue
		doc.state.slots.append({"id": item[0], "quantity": item[1], "quality": item[2]})
		stored.append(item[0])
	for kind in Codex.TABS:
		var entries := Codex.entries(kind)
		var picks := entries.slice(0, 4)
		var has_note := entries.filter(func(id): return Loc.has("codex.note." + Notebook.Cat_key(str(id))))
		if not has_note.is_empty():
			known_details[kind] = str(has_note[0])
			if not has_note[0] in picks: picks.append(has_note[0])
		stored.append_array(picks)
	var acquired: Dictionary = session._acquisition().observe(game.acquisition_history, stored, [])
	if not acquired.ok: return acquired
	game.acquisition_history = acquired.candidate
	return _replace_ledger(doc)


func _replace_ledger(doc) -> Dictionary:
	var candidate = session._ledger()
	var result: Dictionary = candidate.load_json(JSON.stringify(doc))
	if result.ok: session.ledger = candidate
	return result


func _check(result: Dictionary, where: String) -> bool:
	if result.get("ok", false): return true
	push_error("%s: %s" % [where, str(result.get("error", result))])
	error_count += 1
	return false


func _place(area: String, pos: Vector2) -> void:
	var changed: bool = area != farm.area
	session._area = area
	session.set_player_position(pos)
	farm.player.position = session.player_position
	farm._sync_view()
	if changed: farm._apply_area()
	farm._update_camera()
	farm.camera.reset_smoothing()


func _site(id: String) -> void:
	_place(str(Map.SITES[id].area), farm._site_position(id) + Vector2(0, 14))


func _clear_messages() -> void:
	farm._hide_tip()
	farm.message_time = 0.0
	farm.key_help_until = 0.0
	farm._tick_message_box(120.0)


func _shot(label: String, expected: String = "", node: Node = null, frames := 34) -> void:
	number += 1
	if number < first or number > last: return
	var filename := "%02d_%s.png" % [number, label]
	if expected != "" and (farm.modal_kind != expected or not is_instance_valid(farm.modal)):
		_check({"error": "expected %s, got %s" % [expected, farm.modal_kind]}, filename)
		return
	farm._refresh_hud()
	for i in frames:
		farm._fit_modal_panel()
		await process_frame
	if node is CanvasItem and not node.is_visible_in_tree():
		_check({"error": "target hidden"}, filename)
		return
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var frame := root.get_texture().get_image()
	if frame == null or frame.is_empty() or frame.get_size() != SIZE:
		_check({"error": "expected a 1280×720 rendered image"}, filename)
		return
	var path := ProjectSettings.globalize_path(OUT.path_join(filename))
	if frame.save_png(path) != OK:
		_check({"error": "could not write " + path}, filename)
		return
	print("SHOT ", path)


func _notebook_shots() -> void:
	farm._sync_held(true)
	await _shot("顶部状态栏和快捷栏")
	farm.open_journal_intro()
	await _shot("流萤手记扉页", "book")
	farm._journal_intro_close()
	# 给提前取景的名册填一些已见面和好感记录。截图使用原版名册组件及立绘。
	var people: Array = farm.state.characters
	for i in mini(7, people.size()):
		var id: String = people[i].id
		people[i]["met"] = true
		farm.state.social[id] = farm.state.social.get(id, {}).merged({"stars": 1 + i % 5}, true)
	for hint in ["day1_ship", "week_villager", "week_fishing", "prob_bag_full", "path_cage", "path_bag"]:
		farm.guide.seen[hint] = true
	for page in Notebook.ids():
		if page == "codex":
			await _codex_shots()
			continue
		farm.show_menu(page)
		match page:
			"bag":
				var slots: Array = farm.state.bag.slots
				for i in slots.size():
					var slot = slots[i]
					if slot != null and slot.id == "strawberry":
						farm.bag_pick = i
						farm.show_inventory()
						break
			"handbook": farm._book_pick("handbook", "path_cage")
		await _shot("手记_" + Notebook.page_name(page), "book")
		if page == "social" and not people.is_empty():
			farm._book_open_detail(str(people[0].id))
			await _shot("村民名册详情", "book", farm.modal.find_child("person_likes", true, false))
	farm._close_modal()


func _codex_shots() -> void:
	# 鱼虫图鉴读取捕获统计。为拍目录和右页解说，给这个截图视图补少量展示用观察记录。
	var groups: Dictionary = {"fish": session.FarmFishing.MAP_IDS, "insect": session.InsectLife.species().keys()}
	for kind in groups:
		var ids: Array = groups[kind].slice(0, 4)
		for id in ids:
			var insect: bool = kind == "insect"
			var name: String = str(session.InsectLife.metadata(id).name) if insect else farm._item_name(id)
			farm.state.progression.catalog.append({"id": id, "name": name, "category": kind,
				"count": 2, "best_size": 325 if insect else 32, "size_known": not insect})
			var art: String = Notebook.insect_art_key(farm, id) if insect else Notebook.Cat_key(id)
			if not known_details.has(kind) and Loc.has("codex.note." + art): known_details[kind] = id
	for kind in Codex.TABS:
		farm._book_codex_kind(kind)
		var name := Notebook.codex_tab_name(kind)
		await _shot("图鉴_" + name, "book")
	for kind in Codex.TABS:
		if not known_details.has(kind): continue
		farm._book_codex_kind(kind)
		farm._book_open_detail(known_details[kind])
		await _shot("图鉴解说_" + Notebook.codex_tab_name(kind), "book", farm.modal.find_child("codex_note", true, false), 155)
	farm._book_codex_kind("letters")
	farm._book_codex_docs("lore")
	farm._book_paper_pick("lore:note.grandpa_1")
	await _shot("图鉴_文书旧记", "book")


func _village_shots() -> void:
	_site("shipping_bin")
	_check(session.command("ship", {"item_id": "turnip", "quality": 0, "quantity": 3}), "ship crops")
	_place("farm", Map.SPAWN)
	_check(session.command("sleep"), "advance to the first shop day")
	session.advance_time(300.0, false)
	farm._sync_view()
	farm._update_npcs()
	var npc := _meet_villager()
	farm.show_npc(npc, true)
	await _shot("村民对话", "dialogue")
	farm._hold_item("stone")
	farm._sync_held(true)
	farm.show_npc(npc)
	await _shot("送礼确认", "confirm")
	farm._gift(npc, "strawberry", 1)
	await _shot("送礼回应", "dialogue")
	farm._close_modal()
	_clear_messages()
	for id in ["mira_grocery", "laotie_blacksmith", "laozhou_fishing", "ahu_insect_shop", "azhu_workshop"]:
		_site(id)
		farm.show_shop(id)
		farm.finish_rows()
		await _shot(str(Map.SITES[id].name), "shop")
		if id == "mira_grocery":
			var sell := farm.modal.find_child("ShopSellShelf", true, false) as Control
			if sell != null:
				farm.modal_scroll.ensure_control_visible(sell)
			_check({"ok": sell != null}, "grocery sell shelf")
			await _shot("杂货店出售货架", "shop", sell)
		farm._close_modal()
	_place(str(Map.ORDER_BOARD.area), Vector2(Map.ORDER_BOARD.position[0], Map.ORDER_BOARD.position[1]) + Vector2(0, 14))
	farm.show_season_order()
	await _shot("广场告示板", "season_order")
	if not farm.state.board.is_empty():
		farm._take_board(str(farm.state.board[0].id))
	farm.show_journal()
	await _shot("手记委托", "journal")
	farm._close_modal()
	await _museum_shots()


func _meet_villager() -> String:
	var people: Array = [farm._character(MAYOR)] + farm.state.characters
	for who in people:
		if not who.get("available", false): continue
		var at := Vector2(who.position[0], who.position[1])
		for offset in [Vector2(0, 12), Vector2(0, -12), Vector2(12, 0), Vector2(-12, 0)]:
			_place(str(who.area), at + offset)
			if farm.player.position.distance_to(at) < 24:
				return str(who.id)
	return MAYOR


func _museum_shots() -> void:
	var desk: Vector2 = Tiles.facts("museum_1f").points["服务台前"]
	_place("museum_1f", desk)
	for id in [Catalog.rid("fish_26_1"), Catalog.rid("fish_35_1")]:
		if farm._quantity(id) > 0: _check(session.command("museum_donate", {"item_id": id}), "donate " + id)
	farm._sync_view()
	Museum.show_desk(farm)
	await _shot("博物馆服务台", farm.modal_kind)
	farm._close_modal()
	var points: Dictionary = Tiles.facts("museum_aquarium").points
	_place("museum_aquarium", points["exhibit_reef"])
	Museum.show_hall(farm, "exhibit:reef")
	var stage = farm.modal.get_node_or_null("Stage") if is_instance_valid(farm.modal) else null
	if stage != null:
		await process_frame
		var items: Array = stage.items
		if not items.is_empty():
			var id: String = items[0].id
			stage.set_view(stage.fit_zoom(), stage.to_world(stage.screen_pos(id)))
			stage._pick_item(stage.screen_pos(id))
		await _shot("博物馆展品浮卡", "exhibit", farm.modal.get_node("Card"))
	else:
		await _shot("博物馆展品浮卡", "exhibit")
	farm._close_modal()


func _home_shots() -> void:
	_place("home", Vector2(184, 200))
	farm.show_tv(true)
	await _shot("电视天气预报", "tv_weather")
	farm._close_modal()
	farm.show_tv(true)
	await _shot("电视节目", "tv_show")
	farm._close_tv()
	_place("farm", Map.farm_point("家门口") + Vector2(0, 44))
	farm.show_mailbox()
	await _shot("信箱", "mailbox")
	var letters: Array = session.letters_status().get("letters", [])
	for letter in letters:
		if str(letter.get("body", "")).is_empty(): continue
		farm._show_letter(letter)
		break
	await _shot("拆开信件", "mailbox", farm.modal.find_child("letter_paper", true, false))
	farm._close_modal()
	_place("shop_street", Vector2(Map.ORDER_BOARD.position[0], Map.ORDER_BOARD.position[1]) + Vector2(0, 14))
	var fid := "festival.autumn_harvest"
	var annual := Festival.program(fid, 2)
	var options: Array = annual.get("options", [])
	farm._festival_annual_show({"festival_id": fid, "variant": Festival.variant(2),
		"annual": {"title": annual.get("title", ""), "intro": "\n".join(annual.get("intro", [])),
			"options": options.map(func(o): return o.label), "option_ids": options.map(func(o): return o.id)}})
	await _shot("节日年度活动选纪念品", "festival")
	farm._close_modal()


func _activity_shots() -> void:
	await _fishing_shot()
	await _bug_shots()


func _fishing_shot() -> void:
	_place("farm", Map.SPAWN)
	var shore := Vector2.ZERO
	for y in range(24, 66):
		for x in range(42, 90):
			var p := Map.tile_center(Vector2i(x, y))
			if Map.walkable(p, farm.cleared) and World.fishing_site_near("farm", p) != "":
				shore = p
				break
		if shore != Vector2.ZERO: break
	_place("farm", shore)
	farm._hold_item("rod")
	farm._sync_held(true)
	farm.focused = true
	if _check(farm.start_fishing(), "cast for fishing screenshot"):
		for i in 900:
			if str(session.fishing_session.snapshot().state) == "BITE":
				farm._pull_hook()
				break
			session.fishing_session.advance(0.05)
		if is_instance_valid(farm.fishing_canvas):
			for i in 25: farm._advance_fishing(0.016)
	_check({"ok": is_instance_valid(farm.fishing_canvas)}, "fishing view")
	await _shot("钓鱼拉扯", "", farm.fishing_canvas)
	farm._abandon_fishing()


func _bug_shots() -> void:
	_site("ahu_insect_shop")
	if not session._snapshot().has("insect_kit"):
		_check(session.command("npc_gift", {"gift_id": "ahu_welcome"}), "get catching kit")
	var box_home := Vector2(184, 200)
	session._area = "home"
	session.set_player_position(box_home)
	var doc = JSON.parse_string(session.ledger.to_json())
	var game: Dictionary = doc.state.domains.game
	if game.has("insect_boxes"):
		game.insect_boxes[BOXES[1]] = {"kind": "kuchiki", "tier": "m", "area": "home", "pos": [200, 200], "ids": []}
		game.insect_boxes[BOXES[2]] = {"kind": "kuchiki", "tier": "l", "area": "home", "pos": [216, 200], "ids": []}
		_check(_replace_ledger(doc), "place the medium and large insect boxes")
	var got: Array = session._snapshot().get("insect_storage", {}).keys()
	for point in session.view().capture_points:
		if not point.available or got.size() >= 7: continue
		session._area = str(point.area)
		session.set_player_position(Vector2(point.position[0], point.position[1]))
		var result: Dictionary = session.command("capture", {"point_id": point.id})
		if result.get("ok", false) and result.result.has("insect_id"): got.append(str(result.result.insect_id))
	_place("home", box_home)
	for i in got.size():
		_check(session.command("insect_move", {"insect_id": got[i], "box_id": BOXES[i % 3]}), "put insect in box")
	farm._sync_view()
	var names := ["小虫箱", "中虫箱", "大虫箱"]
	for i in BOXES.size():
		farm.show_insect_box(BOXES[i])
		_check({"ok": is_instance_valid(farm.insect_box_view)}, names[i])
		await _shot(names[i], "", farm.insect_box_view)
		if i == 0:
			if not got.is_empty() and is_instance_valid(farm.insect_box_view):
				farm.show_insect_detail(str(got[0]))
			_check({"ok": is_instance_valid(farm.insect_detail)}, "insect detail")
			await _shot("虫箱个体详情", "", farm.insect_detail)
		farm._close_modal()
		if is_instance_valid(farm.insect_box_view): farm.insect_box_view._close()
		await process_frame
	var adults: Array = farm.state.insects.filter(func(b): return b.adult)
	for bug in adults.slice(0, 4):
		session.command("insect_bag", {"insect_id": str(bug.id), "put": true})
	farm._sync_view()
	var npc := MAYOR
	for p in farm.state.characters:
		var status: Dictionary = session.duel_status(str(p.id))
		if not status.get("eligible", []).is_empty():
			npc = str(p.id)
			break
	var who: Dictionary = farm._character(npc)
	_place(str(who.area), Vector2(who.position[0], who.position[1]) + Vector2(0, 10))
	farm.show_duel(npc)
	await _shot("村民切磋", "duel")
	if not adults.is_empty():
		_place("home", box_home)
		_check(farm.start_battle(str(adults[0].id)), "start a practice battle")
		farm.focused = true
		for i in 100:
			farm._advance_battle(1.0 / 60.0)
			if is_instance_valid(farm.battle_canvas): farm.battle_canvas.skip_intro()
			await process_frame
	_check({"ok": is_instance_valid(farm.battle_canvas)}, "battle view")
	await _shot("斗虫实战", "", farm.battle_canvas)
	if is_instance_valid(farm.battle_canvas): farm._abandon_battle()


func _other_shots() -> void:
	_clear_messages()
	_site("shipping_bin")
	farm.show_shipping()
	farm.finish_rows()
	await _shot("出货箱", "shipping")
	farm._close_modal()
	farm.show_day_report()
	await _shot("出货日结收据", "day_report", null, 135)
	farm._close_modal()
	farm.show_seeds()
	await _shot("选种子", "seeds")
	farm._close_modal()
	_place("farm", Map.pen_rect().get_center() + Vector2(0, 32))
	farm.show_pen()
	await _shot("畜栏", "pen")
	farm._close_modal()
	farm.show_pond()
	await _shot("池塘动作卡", "pond")
	farm._close_modal()
	_place("home", Vector2(184, 200))
	farm.show_home_storage()
	await _shot("家中储物箱", "home_storage")
	farm._close_modal()
	# 展示厨具开放后现有的菜谱页。
	farm.state.kitchen["open"] = true
	farm.show_cooking()
	await _shot("料理菜谱", "cooking")
	farm._close_modal()


func _title_shots() -> void:
	var save: String = farm.current_save
	_check(session.save_game(save), "refresh save slot")
	_check(session.save_game(farm.save_root + "farm_2.json"), "second save slot")
	farm._close_modal()
	farm.started = false
	farm.show_start_menu()
	if is_instance_valid(farm.title_view): farm.title_view.skip_intro()
	await _shot("标题画面")
	farm.show_load_menu()
	await _shot("读取存档")
	farm.show_choose_hero()
	await _shot("选择主角")
	farm.show_create_character()
	await _shot("创建人物")
	farm.show_title_settings()
	await _shot("标题设置", "book")


func _extra_shots() -> void:
	_check(farm._load_save(farm.current_save), "reload for extra shots")
	_clear_messages()
	farm.show_menu("handbook")
	farm._book_pick("handbook", "note.grandma_1")
	await _shot("奶奶的日记", "book")
	farm._close_modal()
	session.advance_time(180.0, false)
	_site("tower_counter")
	farm.show_tower("tower_counter")
	await _shot("斗虫塔大厅", "shop", farm.tower_ladder)
	farm._close_modal()
	_place("farm", Map.farm_point("家门口") + Vector2(0, 44))
	farm.show_weather()
	await _shot("天气卡", "weather")
	farm._close_modal()
	farm.show_fertilizers()
	await _shot("选肥料", "fertilizers")
