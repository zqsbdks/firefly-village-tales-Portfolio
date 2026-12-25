extends "res://tools/qa/popup_cards/capture_popups.gd"
## 使用 capture_popups.gd 的屏幕外渲染参数。在第 1 轮工作树上运行，或在 -- 后传入
## 由 git show 5b7985ae2:ui/clear_farm/farm.gd 提取的 res:// 基准脚本路径。
## 直接调用弹窗入口，节日、背包和剧情条件用临时存档布置。-- after 写入改后原图。

const Story = preload("res://runtime/main_story.gd")
const World = preload("res://runtime/clear_world.gd")
const FestivalGames = preload("res://runtime/festival_games.gd")
const Config = preload("res://runtime/game_config.gd")
const Exhibit = preload("res://ui/museum/exhibit_closeup.gd")
const ExhibitView = preload("res://ui/museum/exhibit_view.gd")
const Exhibits = preload("res://core/museum_exhibit.gd")
const FishHands = preload("res://tools/qa/year_bot/fish_hands.gd")

var extra_only := false
var shops_only := false
var after := false
const EXCLUDED := [15, 63, 64, 65, 66, 67, 68]

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): push_error("Capture timed out"); quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg == "extra": extra_only = true
		elif arg == "shops": shops_only = true
		elif arg == "after": after = true
		else: baseline_path = arg
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + ("改后/原图" if after else "旧弹窗")))
	call_deferred("_start")


func _start() -> void:
	if not await _setup():
		return
	if shops_only:
		await _shop_old_rows()
		quit(1 if failed else 0)
		return
	if extra_only:
		await _museum_card()
		await _ruin_variants()
		await _fish_full()
		quit(1 if failed else 0)
		return
	var initial: String = farm.session.ledger.to_json()
	_place(Map.TEMPLE_SITE, Vector2(0, 18))
	await _capture("01_惊蛰宫修复总览", "temple", farm.show_temple)
	_at("misake", Story.board_at("ruin_01"))
	await _capture("02_遗迹单项修复", "ruin", farm.show_ruin.bind("ruin_01"))
	await _capture("03_宝物殿提示", "treasury", farm.show_treasury)
	_at("misake", Story.lore_at("stone.gate_stele"))
	await _capture("04_遗迹石刻调查", "lore", farm._read_lore.bind("stone.gate_stele"))
	await _capture("05_遗迹旧记重读", "lore", farm._show_lore_text.bind("stone.gate_stele", farm._close_modal))
	for spec in [["06_清障倒木", "cedar_log"], ["07_清障落石", "crater_rocks"], ["08_清障断桥", "aoba_bridge"], ["09_清障石门", "stream_door"]]:
		var gate: Dictionary = World.GATES[spec[1]]
		_at(str(gate.area), Map.tile_center(Vector2i(gate.cells[0][0], gate.cells[0][1])))
		await _capture(spec[0], "gate", farm.show_gate.bind(spec[1]))
	_at(str(World.BOAT.area), World.boat_at("dock"))
	await _capture("10_旧船", "boat", farm._boat.bind("dock"))
	_patch(func(doc): doc.state.domains.game.main_story = {"seen": {"evaluation": 1}, "lore": {}, "evaluation": {"first": 1, "day": 1, "best": 0, "last": 0, "tier": 1, "claimed": [], "stored": []}})
	for i in 90:
		if _near_npc(Story.MAYOR, "room_office"): break
		farm.session.advance_time(10.0, false)
	await _capture("11_村长三年评价", "evaluation", farm._evaluate_again)
	await _capture("12_风物志", "chronicle", farm.show_chronicle)
	_place(Map.OLD_MINE_SITE, Vector2(0, 18))
	await _capture("13_九曲旧矿", "mine", farm.show_old_mine)
	_load(initial)
	await _festivals()
	_load(initial)
	await _machines()
	_load(initial)
	await _tower_and_insects()
	_load(initial)
	await _home_and_misc()
	_load(initial)
	await _ruin_variants()
	await _shop_old_rows()
	_load(initial)
	await _fish_full()
	quit(1 if failed else 0)


func _capture(label: String, kind: String, open: Callable) -> void:
	farm._close_modal()
	open.call()
	await _shot(label, kind, "旧弹窗/" + label + ".png")


func _shot(label: String, kind: String, relative_path: String = "", scroll_to_end := false) -> void:
	if after:
		if int(label.get_slice("_", 0)) in EXCLUDED: return
		relative_path = "改后/原图/" + label + ".png"
	await super._shot(label, kind, relative_path, scroll_to_end)


func _at(area: String, pos: Vector2) -> void:
	_place({"area": area, "position": [pos.x, pos.y]}, Vector2.ZERO)


func _near_npc(id: String, area := "") -> bool:
	for row in farm.session.view().characters:
		if row.id == id and row.get("available", true) and (area.is_empty() or row.area == area):
			_place(row, Vector2.ZERO)
			return true
	return false


func _load(saved: String) -> void:
	var candidate = farm.session._ledger()
	var result: Dictionary = candidate.load_json(saved)
	if not result.get("ok", false):
		push_error("Capture fixture: " + str(result))
		failed = true
		return
	farm.session.ledger = candidate
	farm.session._tick_domains = {}
	farm._sync_view()


func _patch(edit: Callable) -> void:
	var doc: Dictionary = JSON.parse_string(farm.session.ledger.to_json())
	edit.call(doc)
	_load(JSON.stringify(doc))


func _festival(day: int, minute: int) -> Dictionary:
	for i in 130:
		if int(farm.session.clock_day_minute()[0]) >= day: break
		var advanced: Dictionary = farm.session.advance_time(1200.0, false)
		if not advanced.get("ok", false):
			push_error("Festival date setup: " + str(advanced))
			break
	for i in 180:
		if int(farm.session.clock_day_minute()[1]) >= minute: break
		if not farm.session.advance_time(10.0, false).get("ok", false): break
	var fest: Dictionary = farm.session.festival_status()
	if fest.has("center"):
		_place({"area": fest.area, "position": fest.center}, Vector2.ZERO)
	return fest


func _festivals() -> void:
	_festival(8, 650)
	await _capture("14_节日主窗及小游戏", "festival", farm.show_festival)
	_festival(19, 550)
	var register: Callable = Callable(farm, "_stamp_sign_up") if farm.has_method("_stamp_sign_up") else farm._festival_point.bind("register", 0)
	await _capture("16_集章报名", "festival", register)
	await _capture("17_集章主持人提示", "festival", farm._stamp_host_say.bind("not_ready"))
	await _capture("18_集章出发提示", "festival", farm._festival_point.bind("start", 0))
	# 集章计时会冻结世界钟，截完出发画面后先结束这一轮。
	farm._close_modal()
	var abandon: Dictionary = farm.session.command("festival_point", {"point": "abandon", "choice": 0})
	if not abandon.get("ok", false):
		push_error("Could not end stamp rally capture fixture: " + str(abandon))
		failed = true
	_festival(64, 720)
	await _capture("19_节日看展", "festival", farm._festival_look)
	_festival(80, 1140)
	await _capture("22_百鬼夜行辨灯", "festival", farm._festival_point_action.bind("lanterns", "lantern_1"))
	_festival(112, 1080)
	await _capture("20_岁末祈福选愿", "festival", farm._prayer_wish.bind("spring"))
	await _capture("21_节日提交结果", "festival", farm._festival_submit.bind({"shrine": "spring", "wish": 0}))
	var fest := _festival(120, 600)
	if not fest.get("annual", {}).is_empty():
		await _capture("15_节日年度活动", "festival", farm._festival_annual_show.bind(fest))


func _machines() -> void:
	farm._close_modal()
	if _open_machine():
		await _shot("23_腌菜桶加工", "machine", "旧弹窗/23_腌菜桶加工.png")
		var plot: String = str(farm.state.machines[0].plot_id)
		var product := Config.machine_product(Config.machines().pickle_jar.inputs.turnip, "turnip")
		await _capture("24_加工等待", "machine", func():
			farm.state.machines[0].merge({"busy": true, "output": product, "ready_day": 4}, true)
			farm.show_machine(plot))
		await _capture("25_加工取成品", "machine", func():
			farm.state.machines[0].merge({"ready": true, "quantity": 1}, true)
			farm.show_machine(plot))
		await _capture("26_摆放设备", "machine_place", farm.show_machine_place.bind(plot))
	else:
		push_error("Could not place pickle barrel")
		failed = true
	var decor: Variant = Config.machines().keys().filter(func(id): return Config.machines()[id].get("decor", false)).front()
	for spec in [
		["27_农用设备", str(Config.EQUIPMENT_EFFECTS.keys()[0])], ["28_旧融合台", "fusion_table"],
		["29_农场摆设", str(decor)], ["30_孵化器", "incubator"], ["31_农场木箱", "chest"], ["32_饲养箱", "breeding_box"],
		["33_养蛊瓮", "gu_jar"],
	]:
		await _capture(spec[0], "gu" if spec[1] == "gu_jar" else "machine", func():
			farm.state.machines = [{"plot_id": "capture_device", "device": spec[1], "ready": false, "busy": false, "contents": []}]
			farm.show_machine("capture_device"))
	farm.gu_names = {"a": "蚂蚁", "b": "褐足角胸叶甲"}
	farm.gu_matches = [{"a": "a", "b": "b", "winner": "a"}]
	await _capture("34_开瓮结果", "gu", farm.show_gu_result.bind("a", 2, false))
	await _capture("35_虫融合", "fusion", farm.show_fusion.bind(""))
	await _capture("36_琥珀碎块", "amber", farm.show_amber)


func _tower_and_insects() -> void:
	_place(Map.SITES["tower_counter"], Vector2(0, 18))
	await _capture("37_斗虫塔大厅", "shop", farm.show_tower.bind("tower_counter"))
	_place(Map.SITES["tower_keeper_1"], Vector2(0, 18))
	await _capture("38_斗虫塔一层", "shop", farm.show_tower.bind("tower_keeper_1"))
	_place(farm.TOWER_BOARD.merged({"position": [608, 496]}), Vector2(0, 18))
	await _capture("39_斗虫塔告示", "board", farm.show_tower_board)
	await _capture("40_斗虫战报", "battle_report", farm._show_battle_report.bind({"won": true, "headline": "独角仙 · 锹形虫", "moments": ["独角仙使出猛撞"]}))
	_at("home", Vector2(100, 100))
	var life = farm.session.InsectLife
	var bug: Dictionary = life.generated("capture_bug", life.Catalog.species_id("蚂蚁"), "popup_cards")
	bug.merge({"id": "capture_bug", "name": "蚂蚁", "in_bag": true, "fed_today": false, "skill_names": ["冲撞", "猛撞", "顶开", "回避"], "learn_options": ["角击"], "learn": 1, "nourish": {}}, true)
	farm.state.insects = [bug]
	await _capture("41_旧虫管理", "insects", farm.show_insects)
	farm.state.insect_cage = {"kind": "small", "name": "捕虫笼", "capacity": 4, "count": 5, "porch": 0, "over": true}
	farm.state.insect_storage = [bug]
	await _capture("42_虫子总览", "insect_overview", farm.show_insect_overview)
	await _capture("43_捕虫笼满", "cage_full", farm.show_cage_full)
	await _capture("44_虫学习招式", "learn", farm.show_learn.bind("capture_bug", ""))
	await _capture("45_替换招式", "learn", farm.show_learn.bind("capture_bug", "角击"))
	await _capture("46_喂虫", "feed", farm.show_feed.bind("capture_bug"))
	await _capture("47_虫改名", "insect_rename", farm.show_insect_rename.bind("capture_bug"))
	await _capture("48_新虫取名", "insect_rename", farm.ask_insect_names.bind(["capture_bug"]))


func _home_and_misc() -> void:
	_at("farm", Map.tile_center(Vector2i(26, 23)))
	await _capture("49_选择果树苗", "orchard", farm.show_orchard.bind("orchard_01"))
	await _capture("50_果树状态", "orchard", func():
		farm.state.trees = [{"id": "orchard_01", "plot": "orchard_01", "name": "苹果树", "growth": 10, "growth_days": 28, "fruit": 0, "hp": 6}]
		farm.show_orchard("orchard_01"))
	await _capture("51_无床提示", "home", func():
		farm.state.decor = {}
		farm._go_home())
	_at("home", Vector2(100, 100))
	await _capture("52_家具布置", "decor", farm.show_decor)
	await _capture("53_电视天气", "tv_weather", farm._tv_use.bind("popup_tv"))
	await _capture("54_电视开关选择", "tv_menu", farm._tv_use.bind("popup_tv"))
	await _capture("55_电视节目", "tv_show", farm.show_tv.bind(true))
	await _capture("56_留声机", "phonograph", farm._phono_menu.bind("popup_phono"))
	await _capture("57_独立天气旧窗", "weather", farm.show_weather)
	farm._diary_out = true
	farm.state.seed_bag = false
	await _capture("58_季初日记", "diary", farm._diary_tick)
	_at("farm", Vector2(816, 310))
	await _capture("59_宠物背包", "pet_pack", farm.show_pet_pack)
	await _capture("60_宠物送礼", "pet_gift", farm.show_pet_gift)
	await _capture("61_宠物改名", "pet_rename", func():
		farm.state.livestock.pet = {"name": "小麦"}
		farm.show_pet_rename())
	await _capture("62_活动暂停", "pause", farm.show_activity_pause)
	await _museum_card()
	for spec in [
		["64_杂货店", "mira_grocery"], ["65_铁匠铺", "laotie_blacksmith"], ["66_渔具摊", "laozhou_fishing"],
		["67_斗虫用品店", "ahu_insect_shop"], ["68_木工坊", "azhu_workshop"],
	]:
		_place(Map.SITES[spec[1]], Vector2(0, 18))
		await _capture(spec[0], "shop", farm.show_shop.bind(spec[1]))
	_at("farm", Vector2(820, 300))
	await _capture("69_信箱列表", "mailbox", farm.show_mailbox)
	for letter in farm.session.letters_status().get("letters", []):
		if str(letter.get("body", "")).is_empty(): continue
		await _capture("70_信件", "mailbox", farm._show_letter.bind(letter))
		break


func _museum_card() -> void:
	_at("museum_aquarium", Vector2(120, 120))
	var exhibit := Exhibits.find_case("pond")
	var item_id := str(Exhibits.item_ids(exhibit)[0])
	farm.state.museum = {"donated": {item_id: 1}}
	var modal := ExhibitView.open(farm, "pond")
	var info := ExhibitView.item_info(farm, item_id)
	Exhibit._show_card(info, Vector2(620, 350), farm, modal.get_node("Card"))
	await _shot("63_博物馆展品浮卡", "exhibit", "旧弹窗/63_博物馆展品浮卡.png")


func _ruin_variants() -> void:
	_at("misake", Story.lore_at(Story.LAMP_CLUE))
	farm._read_lore(Story.LAMP_CLUE)
	for person in farm.session.view().characters:
		var id := str(person.id)
		if Story.lamp_family(id).is_empty() or not person.available: continue
		_place(person, Vector2.ZERO)
		await _capture("72_遗迹特殊任务", "lore", farm._ruin_task.bind("lamps", id))
		break
	_at("misake", Story.board_at("ruin_01"))
	await _capture("73_遗迹修复后", "ruin", func():
		farm.state.progression.regions[0].merge({"restored": true, "restored_day": 1}, true)
		farm.show_ruin("ruin_01"))


func _shop_old_rows() -> void:
	for spec in [
		["74_杂货店背包扩容", "mira_grocery"], ["75_铁匠铺工具升级", "laotie_blacksmith"],
		["76_渔具摊鱼谱", "laozhou_fishing"], ["77_虫具店虫笼与虫包", "ahu_insect_shop"],
		["78_木工坊附加操作", "azhu_workshop"],
	]:
		farm._close_modal()
		if spec[1] == "ahu_insect_shop" and farm.state.get("insect_cage", {}).is_empty():
			_festival(2, 660)
			_place(Map.SITES[spec[1]], Vector2.ZERO)
			var kit: Dictionary = farm.session.command("npc_gift", {"gift_id": "ahu_welcome"})
			if not kit.get("ok", false):
				push_error("Insect shop capture setup: " + str(kit))
				failed = true
		_place(Map.SITES[spec[1]], Vector2(0, 18))
		farm.show_shop(spec[1])
		farm.finish_rows()
		await _shot(spec[0], "shop", "旧弹窗/" + str(spec[0]) + ".png", true)
	farm._close_modal()
	_place(Map.SITES["ahu_insect_shop"], Vector2(0, 18))
	# 正式地图已经有塔，直接调用同一个旧列表分支来留档。
	farm._new_modal(str(Map.SITES["ahu_insect_shop"].name), "", "shop", farm._close_modal)
	farm._tower_rows(farm.session.dojo_status(), 0)
	await _shot("79_虫具店旧斗虫列表", "shop", "旧弹窗/79_虫具店旧斗虫列表.png")


func _fish_full() -> void:
	var site := "pond"
	_at("farm", World.fishing_shore("farm", site))
	var rod: String = farm.session._rod_item()
	if rod.is_empty(): rod = farm.session._next_rod()
	_patch(func(doc):
		doc.state.slots = [{"id": rod, "quantity": 1, "quality": 0}]
		for i in 47: doc.state.slots.append({"id": "turnip_seed", "quantity": 99, "quality": i % 4}))
	var cast: Dictionary = farm.session.command("fish_start", {"site_id": site, "rod": rod, "bait": false})
	if not cast.get("ok", false):
		push_error("Fish capture setup: " + str(cast))
		failed = true
		return
	farm.fishing_id = str(cast.session_id)
	var engine = farm.session.fishing_session
	var hands := {}
	var rng := RandomNumberGenerator.new()
	for i in 7000:
		var snapshot: Dictionary = engine.snapshot()
		if snapshot.state == "TERMINAL": break
		if snapshot.state == "BITE": engine.pull_hook()
		var keys: Array = FishHands.ideal_keys(engine.snapshot(), hands, rng)
		engine.advance(0.01, keys[0], keys[1])
	await _capture("71_钓鱼包满", "fish_full", farm._finish_fishing)
