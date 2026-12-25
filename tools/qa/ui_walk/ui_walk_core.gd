extends RefCounted
## 全界面逐按钮无头检查核心（Q04）
## 覆盖游戏全部界面：开局/标题、HUD、手账14页与子页、商店、出货、告示板、加工/箱子/饲养箱/养蛊/融合/含虫碎块、
## 神社/遗迹/关卡/宝库、博物馆/博物笔记、虫箱/虫详情/斗虫/斗虫塔、果树/牧棚/宠物/料理/储物/家装、
## 信箱/风物志/对话/送礼/切磋/节日/矿洞/钓鱼/翻石头/设置改键/存档恢复等。

const UiSkin = preload("res://ui/components/ui_skin.gd")
const FocusNav = preload("res://ui/components/focus_nav.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const SettingsPage = preload("res://ui/clear_farm/settings_page.gd")
const CodexBook = preload("res://runtime/codex_book.gd")
const BoardView = preload("res://ui/clear_farm/board_view.gd")
const CookingView = preload("res://ui/clear_farm/cooking_view.gd")
const MuseumView = preload("res://ui/clear_farm/museum_view.gd")
const StorageView = preload("res://ui/clear_farm/storage_view.gd")
const InsectDetail = preload("res://ui/clear_farm/insect_detail.gd")

var tree: SceneTree
var farm
var test_root := ""
var shot_dir := ""
var do_capture := false

var checks := 0
var failures := 0
var screen_count := 0
var button_clicks := 0
var pad_tests := 0

var issues_small: Array = []   # {screen, category, detail}
var issues_gameplay: Array = [] # {screen, detail}
var screen_records: Array = [] # {id, name, buttons, mouse_ok, pad_ok, closed_ok, screenshot}

var re_key_leak := RegEx.new()
var re_placeholder_leak := RegEx.new()
var _temp_nodes: Array = []


func _init(scene_tree: SceneTree, capture_dir: String = "") -> void:
	tree = scene_tree
	test_root = "user://clear_farm_v18/ui_walk_%d/" % OS.get_process_id()
	shot_dir = capture_dir
	do_capture = shot_dir != ""
	re_key_leak.compile("\\b(?:ui|battle|codex|guide|mail|npc|story|festival|item|fortune)\\.[a-z0-9_.]+\\b")
	re_placeholder_leak.compile("(\\{[a-z_:]+\\}|%[sdf]|【[a-z_.@]+】|\\bnull\\b|<null>)")


func _check(cond: bool, screen: String, category: String, detail: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		issues_small.append({"screen": screen, "category": category, "detail": detail})
		push_error("[%s][%s] %s" % [screen, category, detail])


func _note_pass() -> void:
	checks += 1


func _warn_small(screen: String, category: String, detail: String) -> void:
	issues_small.append({"screen": screen, "category": category, "detail": detail})


func _warn_gameplay(screen: String, detail: String) -> void:
	issues_gameplay.append({"screen": screen, "detail": detail})


func run_all(only_prefix: String = "") -> Dictionary:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_root))
	if do_capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shot_dir))
	await _setup_farm()

	var cases := _build_cases()
	for c in cases:
		var cid: String = str(c.id)
		if only_prefix != "" and not cid.begins_with(only_prefix) and not cid.contains(only_prefix):
			continue
		await _walk_screen(c)

	if is_instance_valid(farm):
		if is_instance_valid(farm.title_view):
			farm.title_view.queue_free()
			farm.title_view = null
		farm.queue_free()
		farm = null
		for i in 5:
			await tree.process_frame

	return {
		"checks": checks,
		"failures": failures,
		"screens": screen_count,
		"button_clicks": button_clicks,
		"pad_tests": pad_tests,
		"issues_small": issues_small,
		"issues_gameplay": issues_gameplay,
		"records": screen_records,
	}


func _setup_farm() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = test_root
	tree.root.size = Vector2i(1280, 720)
	tree.root.add_child(farm)
	await tree.process_frame
	farm.set_process(false)
	farm.focused = true
	farm.start_new_game("", {"name": "测试员", "gender": "male", "farm": ""})
	await tree.process_frame
	for i in 400:
		if not is_instance_valid(farm.story_view) or farm.story_view.is_queued_for_deletion():
			break
		farm.story_view.advance()
	await tree.process_frame
	_clear_all()
	farm.session.advance_time(240.0)
	_seed_rich_state()
	await tree.process_frame


func _seed_rich_state() -> void:
	var doc: Dictionary = JSON.parse_string(farm.session.ledger.to_json())
	var extra_items := {
		"turnip_seed": 10, "turnip": 5, "potato_seed": 5, "strawberry": 4,
		"wood": 50, "stone": 50, "copper_ore": 10, "coal": 10,
		"insect_jelly": 10, "insect_feed": 5, "apple": 4, "fertilizer": 5,
		"pet_food": 5, "pet_toy": 1, "pet_whistle": 1, "pet_harness": 1,
		"animal_feed": 10, "bamboo_rod": 1, "insect_net": 1, "watering_can": 1,
		"pickaxe": 1, "axe": 1, "hoe": 1, "chest": 1, "breeding_box": 1,
		"gu_jar": 1, "incubator": 1, "machine_01_1": 1, "apple_sapling": 2,
		"recipe_grilled_fish": 1, "carp": 3, "salt": 5, "honey": 3,
		"regen_fluid": 2, "bamboo_bracelet": 1, "rare_egg": 1
	}
	for id in extra_items:
		doc.state.slots.append({"id": id, "quantity": int(extra_items[id]), "quality": 0})
	doc.state.slots.append({"id": "turnip", "quantity": 2, "quality": 2})
	doc.state.money = 50000
	var known = farm.session._acquisition().observe(
		doc.state.domains.game.acquisition_history,
		extra_items.keys(),
		[]
	)
	if known.ok:
		doc.state.domains.game.acquisition_history = known.candidate
	var ledger = farm.session._ledger()
	if ledger.load_json(JSON.stringify(doc)).ok:
		farm.session.ledger = ledger
	farm._sync_view()

	# 补充虫子、虫箱、加工机器、宠物、碎块供全界面检查使用
	var Life = farm.session.InsectLife
	var ant_id: String = Life.Catalog.species_id("蚂蚁")
	var stag_id: String = Life.Catalog.species_id("锹形虫")
	var bug1: Dictionary = Life.generated("qa_bug_1", ant_id, "qa_s1")
	bug1.merge({
		"id": "qa_bug_1", "name": "蚂蚁", "level": 1, "adult": true, "fed_today": false,
		"learn": 1, "affection": 50, "skill_names": ["冲撞", "啃咬"], "in_bag": true,
		"mark_names": [], "box_id": "home:1,1", "box_fit": true,
		"stats": {"血量": 100, "攻击": 20, "防御": 15, "耐久": 15, "速度": 15, "敏捷": 15},
		"nourish": {}
	}, true)
	var bug2: Dictionary = Life.generated("qa_bug_2", stag_id, "qa_s2")
	bug2.merge({
		"id": "qa_bug_2", "name": "锹形虫", "level": 10, "adult": true, "fed_today": false,
		"learn": 0, "affection": 60, "skill_names": ["冲撞", "夹击"], "in_bag": true,
		"mark_names": [], "box_id": "home:1,1", "box_fit": true,
		"stats": {"血量": 150, "攻击": 35, "防御": 25, "耐久": 20, "速度": 22, "敏捷": 20},
		"nourish": {}
	}, true)
	var bug3: Dictionary = Life.generated("qa_bug_3", ant_id, "qa_s3")
	bug3.merge({
		"id": "qa_bug_3", "name": "蚂蚁", "level": 10, "adult": true, "fed_today": false,
		"learn": 0, "affection": 40, "skill_names": ["冲撞", "撕咬"], "in_bag": false,
		"mark_names": [], "box_id": "home:1,1", "box_fit": true,
		"stats": {"血量": 140, "攻击": 30, "防御": 22, "耐久": 20, "速度": 20, "敏捷": 18},
		"nourish": {}
	}, true)
	farm.state["insects"] = [bug1, bug2, bug3]
	farm.state["insect_boxes"] = [{"id": "home:1,1", "kind": "sand", "tier": "s", "area": "home", "capacity": 8, "insect_ids": ["qa_bug_1", "qa_bug_2", "qa_bug_3"]}]
	farm.state["insect_cage"] = {"kind": "small", "capacity": 8, "count": 0, "porch": 0, "insects": []}
	farm.state["insect_bag"] = {"slots": 3, "ids": ["qa_bug_1", "qa_bug_2"]}
	farm.state["amber_pieces"] = [{"species": ant_id, "name": "蚂蚁", "fossil": false, "complete": true, "specimens": 0, "parts": {"头": 2, "胸": 1, "腹": 1}}]
	farm.state["kitchen"] = {"open": true, "recipes": ["turnip_soup"], "utensils": []}
	farm.state["museum"] = {"built": true, "donated": [], "claimed": []}
	farm.state["machines"] = [
		{"plot_id": "farm:10,10", "device": "chest", "ready": false, "busy": false, "contents": [{"id": "wood", "quality": 0, "quantity": 5}]},
		{"plot_id": "farm:11,10", "device": "keg", "ready": false, "busy": false},
		{"plot_id": "farm:12,10", "device": "breeding_box", "ready": false, "busy": false, "breeding": {}},
		{"plot_id": "farm:13,10", "device": "gu_jar", "ready": false, "busy": false, "gu": {}},
	]
	if not farm.state.has("livestock") or not (farm.state["livestock"] is Dictionary):
		farm.state["livestock"] = {}
	farm.state["livestock"]["pet"] = {
		"name": "小柴", "kind": "dog", "affection": 850, "training": 10,
		"follow": false, "care": {"touch": false, "food": false, "water": false, "train": false},
		"drills": {"herd": 10, "pack": 10, "errand": 10, "treasure": 10}, "drilled": []
	}
	farm.state["pet_pack"] = {"slots": 4, "stacks": [{"id": "apple", "quality": 0, "quantity": 1}]}
	farm.state["last_day_end"] = {
		"day": 1, "reason": "sleep", "shipped": [{"id": "turnip", "quantity": 2, "quality": 0, "money": 120}],
		"other_income": 0, "expenses": 0, "total": 120, "orchard_blocked_names": []
	}


func _clear_all() -> void:
	if is_instance_valid(farm.screen_keyboard):
		farm.close_screen_keyboard()
	if is_instance_valid(farm.insect_detail):
		InsectDetail._drop(farm, false)
	if is_instance_valid(farm.insect_box_view):
		farm.insect_box_view._close()
	if is_instance_valid(farm.investigate_view):
		farm.investigate_view.free()
	if is_instance_valid(farm.festival_view):
		farm.festival_view.free()
	farm._close_modal()
	farm._hide_tip()
	if is_instance_valid(farm.title_view):
		farm.title_view.hide()
	for n in _temp_nodes:
		if is_instance_valid(n):
			n.free()
	_temp_nodes.clear()


func _settle(frames := 4) -> void:
	for i in frames:
		farm._process(0.05)
		await tree.process_frame
	for i in 60:
		if farm._tick_sync_stage == 0 and farm._split_after.is_empty() and farm._split_then.is_empty() and farm._modal_next.is_empty() and farm._rows_open.is_empty() and farm._rows_fill.is_empty() and farm._rows_pending.is_empty():
			break
		farm._process(0.05)
		await tree.process_frame
	if is_instance_valid(farm.modal):
		farm.finish_rows()
		farm._process(0.05)
		await tree.process_frame


func _first_npc() -> String:
	var chars: Array = farm.state.get("characters", [])
	if not chars.is_empty():
		return str(chars[0].get("id", "npc.fujino_sohei"))
	return "npc.fujino_sohei"


func _build_cases() -> Array:
	var npc := _first_npc()
	var list := []
	var add := func(id: String, name: String, open_fn: Callable, close_fn: Callable = Callable(), skip_pad := false):
		list.append({"id": id, "name": name, "open": open_fn, "close": close_fn, "skip_pad": skip_pad})

	# 1. 标题与开局
	add.call("01_title_start", "标题主菜单", func(): farm.show_start_menu(); if farm.title_view != null: farm.title_view.skip_intro())
	add.call("02_title_settings", "标题设置", func(): farm.show_title_settings())
	add.call("03_title_lang", "标题语言", func():
		var was := bool(farm.started)
		farm.started = false
		farm.show_start_menu()
		if farm.title_view != null: farm.title_view.skip_intro()
		farm.show_title_languages()
		farm.started = was
	, func():
		farm._close_modal()
		farm.set_language("zh")
	)
	add.call("04_load_menu", "读档菜单", func(): farm.show_load_menu())
	add.call("05_choose_hero", "选主角", func(): farm.show_choose_hero())
	add.call("06_create_char", "建人物", func(): farm.show_create_character())

	# 2. 通用弹窗与 HUD
	add.call("07_pause_menu", "暂停菜单", func(): farm.show_pause_menu())
	add.call("08_confirm_modal", "确认弹窗", func(): farm._confirm("确认操作", "确定要继续吗？", func(): pass, farm._close_modal))
	add.call("09_weather", "天气预报", func(): farm.show_weather())
	add.call("10_tv_menu", "电视菜单", func(): farm.show_tv())
	add.call("11_seeds", "选种面板", func(): farm.show_seeds())
	add.call("12_fertilizers", "施肥面板", func(): farm.show_fertilizers())
	add.call("13_rod_card", "选竿卡片", func():
		if not farm.state.has("fishing_gear") or not (farm.state["fishing_gear"] is Dictionary):
			farm.state["fishing_gear"] = {}
		var gear: Dictionary = farm.state["fishing_gear"]
		if not gear.has("rods"): gear["rods"] = {}
		gear["rods"]["glass_rod"] = {"name": "玻璃钢竿", "slots": ["bait", "tackle"]}
		farm.show_rod_card("glass_rod")
	)

	# 3. 手账 14 页 + 子页
	for p in Notebook.PAGES:
		var pid := str(p[0])
		var pname := str(p[1])
		add.call("14_book_" + pid, "手账·" + pname, func(): farm.show_menu(pid))

	add.call("15_book_social_detail", "手账·村民详情", func():
		farm.show_menu("social")
		farm._book_open_detail(npc)
	)
	for tab in CodexBook.TABS:
		var tid := str(tab)
		add.call("16_codex_" + tid, "图鉴·" + tid, func():
			farm.show_menu("codex")
			farm._book_codex_kind(tid)
		)
	add.call("17_codex_detail", "图鉴·详情页", func():
		farm.show_menu("codex")
		farm._book_codex_kind("fish")
		for e in farm.state.get("progression", {}).get("catalog", []):
			if str(e.category) == "fish":
				farm._book_open_detail(str(e.id))
				break
	)
	for sec in SettingsPage.SECTIONS:
		var sid := str(sec[0])
		add.call("18_settings_" + sid, "设置·" + sid, func():
			farm.show_menu("settings")
			farm._book_pick("settings", sid)
		)

	# 4. 商店、出货与委托
	for shop_id in ["mira_grocery", "azhu_workshop", "laozhou_fishing", "ahu_insect_shop", "suhe_ranch"]:
		var sid: String = str(shop_id)
		add.call("19_shop_" + sid, "商店·" + sid, func(): farm.show_shop(sid))
	add.call("20_shipping", "出货箱", func(): farm.show_shipping())
	add.call("21_season_order", "广场告示板", func(): farm.show_season_order())
	add.call("22_board_journal", "手记委托页", func(): BoardView.show_board_journal(farm))

	# 5. 社交、对话、信箱、风物志
	add.call("23_dialogue", "村民对话框", func():
		for p in farm.state.get("characters", []):
			var a := str(p.get("area", ""))
			if a != "farm": continue
			var at = p.get("position", null)
			if at is Array and at.size() >= 2:
				var pos := Vector2(float(at[0]), float(at[1])) + Vector2(0, 14)
				farm.session.player_position = pos
				farm.player.position = pos
				farm._talk(str(p.id))
				return
		farm._talk(npc)
	)
	add.call("24_duel_panel", "切磋面板", func(): farm.show_duel(npc))
	add.call("25_mailbox", "信箱", func(): farm.show_mailbox())
	add.call("26_chronicle", "风物志", func(): farm.show_chronicle())

	# 6. 农场设施、加工、农牧、家装
	var ensure_machines := func():
		farm.state["machines"] = [
			{"plot_id": "farm:10,10", "device": "chest", "ready": false, "busy": false, "contents": [{"id": "wood", "quality": 0, "quantity": 5}]},
			{"plot_id": "farm:11,10", "device": "machine_01_1", "ready": false, "busy": false},
			{"plot_id": "farm:12,10", "device": "breeding_box", "ready": false, "busy": false, "breeding": {}},
			{"plot_id": "farm:13,10", "device": "gu_jar", "ready": false, "busy": false, "gu": {}},
		]
	add.call("27_machine_place", "放置加工设备", func(): farm.show_machine_place("farm:15,15"))
	add.call("28_machine_chest", "农场木箱", func(): ensure_machines.call(); farm.show_machine("farm:10,10"))
	add.call("29_machine_keg", "加工设备", func(): ensure_machines.call(); farm.show_machine("farm:11,10"))
	add.call("30_machine_breed", "饲养箱", func(): ensure_machines.call(); farm.show_machine("farm:12,10"))
	add.call("31_gu_jar", "养蛊瓮", func(): ensure_machines.call(); farm.show_machine("farm:13,10"))
	add.call("32_fusion", "虫融合", func(): farm.show_fusion(""))
	add.call("33_amber", "含虫碎块", func(): farm.show_amber())
	add.call("34_cooking", "料理台", func(): farm.show_cooking())
	add.call("35_home_storage", "家中储物箱", func(): StorageView.show_storage(farm))
	add.call("36_home_decor", "家装布置", func(): farm.show_decor())
	add.call("37_orchard", "果树位", func(): farm.show_orchard("orchard_01"))
	add.call("38_pen", "牧棚畜栏", func(): farm.show_pen())
	add.call("39_pond", "蓄水池", func(): farm.show_pond())
	var ensure_pet := func():
		if not farm.state.has("livestock") or not (farm.state["livestock"] is Dictionary):
			farm.state["livestock"] = {}
		farm.state["livestock"]["pet"] = {
			"name": "小柴", "kind": "dog", "affection": 850, "training": 10,
			"follow": false, "care": {"touch": false, "food": false, "water": false, "train": false},
			"drills": {"herd": 10, "pack": 10, "errand": 10, "treasure": 10}, "drilled": []
		}
		farm.state["pet_pack"] = {"slots": 4, "stacks": [{"id": "apple", "quality": 0, "quantity": 1}]}
	var ensure_bugs := func():
		var Life = farm.session.InsectLife
		var ant_id: String = Life.Catalog.species_id("蚂蚁")
		var stag_id: String = Life.Catalog.species_id("锹形虫")
		var bug1: Dictionary = Life.generated("qa_bug_1", ant_id, "qa_s1")
		bug1.merge({
			"id": "qa_bug_1", "name": "蚂蚁", "level": 1, "adult": true, "fed_today": false,
			"learn": 1, "affection": 50, "skill_names": ["冲撞", "啃咬"], "in_bag": true,
			"mark_names": [], "box_id": "home:1,1", "box_fit": true,
			"stats": {"血量": 100, "攻击": 20, "防御": 15, "耐久": 15, "速度": 15, "敏捷": 15},
			"nourish": {}
		}, true)
		var bug2: Dictionary = Life.generated("qa_bug_2", stag_id, "qa_s2")
		bug2.merge({
			"id": "qa_bug_2", "name": "锹形虫", "level": 10, "adult": true, "fed_today": false,
			"learn": 0, "affection": 60, "skill_names": ["冲撞", "夹击"], "in_bag": true,
			"mark_names": [], "box_id": "home:1,1", "box_fit": true,
			"stats": {"血量": 150, "攻击": 35, "防御": 25, "耐久": 20, "速度": 22, "敏捷": 20},
			"nourish": {}
		}, true)
		farm.state["insects"] = [bug1, bug2]
		farm.state["insect_boxes"] = [{"id": "home:1,1", "name": "沙土虫箱", "kind": "sand", "tier": "s", "area": "home", "capacity": 8, "insect_ids": ["qa_bug_1", "qa_bug_2"]}]
		farm.state["insect_cage"] = {"kind": "small", "capacity": 8, "count": 0, "porch": 0, "insects": []}
		farm.state["insect_bag"] = {"slots": 3, "ids": ["qa_bug_1", "qa_bug_2"]}
	add.call("40_pet", "宠物面板", func(): ensure_pet.call(); farm.show_pet())
	add.call("41_pet_pack", "宠物背包", func(): ensure_pet.call(); farm.show_pet_pack())
	add.call("42_pet_gift", "宠物跑腿送礼", func(): ensure_pet.call(); farm.show_pet_gift())
	add.call("43_pet_rename", "宠物改名", func(): ensure_pet.call(); farm.show_pet_rename())
	add.call("44_day_report", "日结收据", func():
		farm.state["last_day_end"] = {
			"day": 1, "reason": "sleep", "shipped": [{"item_id": "turnip", "name": "芜菁", "group": "种田", "quantity": 2, "quality": 0, "value": 120}],
			"other_income": 0, "expenses": 0, "total": 120, "orchard_blocked_names": []
		}
		farm.show_day_report()
	)

	# 7. 虫箱与斗虫
	add.call("45_insects", "虫箱总览", func(): ensure_bugs.call(); farm.show_insects())
	add.call("46_insect_box", "虫箱内部", func(): ensure_bugs.call(); farm.show_insect_box("home:1,1"), func():
		if is_instance_valid(farm.insect_box_view): farm.insect_box_view._close()
	)
	add.call("47_insect_detail", "虫详情浮层", func(): ensure_bugs.call(); farm.show_insect_detail("qa_bug_1"), func():
		if is_instance_valid(farm.insect_detail): InsectDetail.close(farm)
	)
	add.call("48_insect_rename", "虫改名", func(): ensure_bugs.call(); farm.show_insect_rename("qa_bug_1"))
	add.call("49_insect_learn", "虫学招", func(): ensure_bugs.call(); farm.show_learn("qa_bug_1", ""))
	add.call("50_insect_feed", "虫喂食", func(): ensure_bugs.call(); farm.show_feed("qa_bug_1"))
	add.call("51_cage_full", "虫笼已满", func():
		ensure_bugs.call()
		farm.state["insect_cage"] = {"name": "小虫笼", "kind": "small", "capacity": 8, "count": 9, "over": true, "porch": 0, "insects": []}
		farm.state["insect_storage"] = [farm.state["insects"][0]]
		farm.show_cage_full()
	)
	add.call("52_insect_overview", "虫图鉴概览", func(): farm.show_insect_overview())
	add.call("53_tower_lobby", "斗虫塔大厅", func(): farm.show_tower(""))
	add.call("54_tower_floor", "斗虫塔1层", func(): farm.show_tower("tower_keeper_1"))

	# 8. 神社、遗迹、博物馆、矿洞、占卜
	add.call("55_temple", "虫神庙总览", func(): farm.show_temple())
	add.call("56_ruin", "遗迹修复牌", func(): farm.show_ruin("ruin_01"))
	add.call("57_treasury", "宝物殿", func(): farm.show_treasury())
	add.call("58_naturalist", "博物笔记", func(): farm.show_naturalist())
	add.call("59_museum_desk", "博物馆前台", func(): MuseumView.show_desk(farm))
	add.call("60_museum_hall", "博物馆展厅", func(): MuseumView.show_hall(farm, "fish"))
	add.call("61_fortune", "抽签占卜", func(): farm.show_fortune())
	add.call("62_old_mine", "九曲旧矿入口", func(): farm.show_old_mine())
	add.call("63_mine_view", "矿洞全屏", func():
		farm._command("old_mine_enter", {"floor": 1})
		farm.open_mine("old")
	, func():
		if is_instance_valid(farm.investigate_view): farm.investigate_view.free()
	, true)
	add.call("64_investigate", "翻石头近景", func(): farm.investigate("stone", "qa_stone"), func():
		if is_instance_valid(farm.investigate_view): farm.investigate_view.free()
	, true)
	add.call("65_activity_pause", "活动暂停", func(): farm.show_activity_pause())
	add.call("66_screen_keyboard", "屏幕键盘", func():
		var ed := LineEdit.new()
		farm.canvas.add_child(ed)
		_temp_nodes.append(ed)
		farm.open_screen_keyboard(ed)
	, func():
		farm.close_screen_keyboard()
	)
	add.call("67_letter_view", "读信界面", func():
		var letters: Array = farm.session.letters_status().get("letters", [])
		if not letters.is_empty():
			farm._show_letter(letters[0])
	)

	return list


func _active_root() -> Node:
	if is_instance_valid(farm.screen_keyboard):
		return farm.screen_keyboard
	if is_instance_valid(farm.insect_detail):
		return farm.insect_detail
	if is_instance_valid(farm.modal):
		return farm.modal
	if is_instance_valid(farm.insect_box_view):
		return farm.insect_box_view
	if is_instance_valid(farm.investigate_view):
		return farm.investigate_view
	if is_instance_valid(farm.festival_view):
		return farm.festival_view
	return null


func _collect_buttons(root_node: Node) -> Array[BaseButton]:
	var out: Array[BaseButton] = []
	if not is_instance_valid(root_node):
		return out
	for n in root_node.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b == null or not b.is_visible_in_tree():
			continue
		if b.size.x <= 1.0 or b.size.y <= 1.0:
			continue
		out.append(b)
	return out


func _is_dangerous_button(b: BaseButton) -> bool:
	var nm := b.name.to_lower()
	var tx := ""
	if b is Button:
		tx = (b as Button).text
	if nm in ["title_quit", "quit_btn", "exit_game"] or tx.contains("退出游戏") or tx.contains("删除"):
		return true
	return false


func _walk_screen(c: Dictionary) -> void:
	var cid: String = str(c.id)
	var cname: String = str(c.name)
	var open_fn: Callable = c.open
	var close_fn: Callable = c.close
	var skip_pad: bool = bool(c.get("skip_pad", false))
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_clear_all()
	await _settle(2)
	open_fn.call()
	await _settle(4)

	var root_node := _active_root()
	if root_node == null:
		_warn_gameplay(cid, "%s 未能打开（可能受当前存档状态或时间门控限制）" % cname)
		screen_records.append({"id": cid, "name": cname, "opened": false, "buttons": 0, "mouse_ok": false, "pad_ok": false, "closed_ok": true, "screenshot": ""})
		return

	screen_count += 1
	_check_text_and_overflow(cid, root_node)

	var shot_path := ""
	if do_capture:
		shot_path = await _save_screenshot(cid)

	var buttons := _collect_buttons(root_node)
	var btn_total := buttons.size()
	var mouse_tested := 0
	var mouse_reacted := 0

	# 1. 鼠标逐按钮模拟点击（抽查全部或前 20 个按钮；若界面未切走则继续点下一个，切走再重开）
	var max_btns := mini(btn_total, 20)
	var base_kind := str(farm.modal_kind)
	for idx in max_btns:
		var r := _active_root()
		if r == null or str(farm.modal_kind) != base_kind:
			_clear_all()
			await _settle(1)
			open_fn.call()
			await _settle(2)
			r = _active_root()
		var cur_btns := _collect_buttons(r)
		if idx >= cur_btns.size():
			_clear_all()
			await _settle(1)
			open_fn.call()
			await _settle(2)
			r = _active_root()
			cur_btns = _collect_buttons(r)
		if idx >= cur_btns.size():
			break
		var b := cur_btns[idx]
		if b.disabled or _is_dangerous_button(b):
			continue
		mouse_tested += 1
		button_clicks += 1
		var before_sig := _state_signature(r)
		var click_pos := _button_screen_pos(b)
		_send_mouse_click(click_pos)
		await _settle(1)
		# 若模拟坐标点击未命中（如滚动容器内不可见区域），退回 pressed.emit() 确保逻辑被测到
		if _state_signature(_active_root()) == before_sig and is_instance_valid(b) and b.is_inside_tree():
			b.pressed.emit()
			await _settle(1)
		var after_sig := _state_signature(_active_root())
		if after_sig != before_sig:
			mouse_reacted += 1
		else:
			_note_pass()

	# 2. 手柄焦点与激活检查
	var pad_ok := true
	if not skip_pad:
		_clear_all()
		await _settle(1)
		open_fn.call()
		await _settle(3)
		var pr := _active_root()
		if is_instance_valid(pr):
			pad_tests += 1
			await _send_pad_button(JOY_BUTTON_DPAD_DOWN)
			if is_instance_valid(pr):
				var cur := FocusNav.current(pr)
				var focusable := _collect_buttons(pr).filter(func(b): return not b.disabled and b.focus_mode != Control.FOCUS_NONE)
				if not focusable.is_empty():
					_check(cur != null and pr.is_ancestor_of(cur), cid, "手柄焦点", "%s 打开后按方向键焦点丢失" % cname)
					if cur == null or not pr.is_ancestor_of(cur):
						pad_ok = false
				await _send_pad_button(JOY_BUTTON_DPAD_RIGHT)
				if is_instance_valid(pr):
					var cur2 := FocusNav.current(pr)
					if not focusable.is_empty() and cur2 == null:
						_check(false, cid, "手柄焦点", "%s 按右方向键后焦点变空" % cname)
						pad_ok = false

	# 3. 关闭返回检查
	_clear_all()
	await _settle(1)
	open_fn.call()
	await _settle(3)
	if close_fn.is_valid():
		close_fn.call()
	else:
		await _send_pad_button(JOY_BUTTON_B)
		if _active_root() != null:
			farm._cancel_modal()
	await _settle(2)
	var closed_ok := (_active_root() == null)
	# 二级页面（如详情、子页）点 B 可能会退回上一级，再按一次应能关闭
	if not closed_ok:
		await _send_pad_button(JOY_BUTTON_B)
		if _active_root() != null:
			farm._cancel_modal()
		await _settle(2)
		closed_ok = (_active_root() == null)
	_check(closed_ok, cid, "关闭返回", "%s 无法正常关回地图" % cname)

	_clear_all()
	await _settle(1)
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphan_after > orphan_before:
		print("ORPHAN [%s] +%d (total=%d)" % [cid, orphan_after - orphan_before, orphan_after])
	screen_records.append({
		"id": cid, "name": cname, "opened": true, "buttons": btn_total,
		"mouse_tested": mouse_tested, "mouse_reacted": mouse_reacted,
		"mouse_ok": true, "pad_ok": pad_ok, "closed_ok": closed_ok,
		"screenshot": shot_path
	})


func _state_signature(root_node: Node) -> String:
	if root_node == null or not is_instance_valid(root_node):
		return "CLOSED|" + str(farm.message)
	var focus_owner := tree.root.gui_get_focus_owner()
	var fname := str(focus_owner.name) if is_instance_valid(focus_owner) else ""
	var texts := []
	for n in root_node.find_children("*", "Label", true, false):
		var l := n as Label
		if l != null and l.is_visible_in_tree():
			texts.append(l.text.substr(0, 16))
			if texts.size() >= 8:
				break
	for n in root_node.find_children("*", "Button", true, false):
		var b := n as Button
		if b != null and b.is_visible_in_tree():
			texts.append(b.text.substr(0, 12))
			if texts.size() >= 16:
				break
	return "%s|%d|%s|%s|%s" % [
		str(farm.modal_kind), root_node.get_instance_id(),
		fname, str(farm.message), "|".join(texts)
	]


func _button_screen_pos(b: BaseButton) -> Vector2:
	var rect := b.get_global_rect()
	var center := rect.get_center()
	return b.get_viewport().get_canvas_transform() * center


func _send_mouse_click(pos: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	tree.root.push_input(mv)
	for pressed in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = pressed
		mb.position = pos
		mb.global_position = pos
		tree.root.push_input(mb)


func _send_pad_button(btn: int) -> void:
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = btn
		ev.pressed = pressed
		farm._input(ev)
	await tree.process_frame
	await tree.process_frame


func _check_text_and_overflow(screen: String, root_node: Node) -> void:
	var screen_rect := Rect2(0, 0, 640, 360)
	for n in root_node.find_children("*", "Control", true, false):
		var c := n as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var txt := ""
		if c is Label:
			txt = (c as Label).text
		elif c is Button:
			txt = (c as Button).text
		elif c is RichTextLabel:
			txt = (c as RichTextLabel).text
		if txt.strip_edges() == "":
			continue

		# 1. 漏翻译与占位符检查
		var km := re_key_leak.search(txt)
		_check(km == null, screen, "漏翻译键名", "控件 %s 显示键名: %s" % [c.name, km.get_string() if km else ""])
		var pm := re_placeholder_leak.search(txt)
		_check(pm == null, screen, "未替换占位符", "控件 %s 显示占位符: %s" % [c.name, pm.get_string() if pm else ""])

		# 2. 文字溢出检查
		var rect := c.get_global_rect()
		if rect.size.x <= 1.0 or rect.size.y <= 1.0:
			continue
		var in_scroll := _in_scroll_container(c)
		if not in_scroll and not screen_rect.grow(4.0).encloses(rect):
			_warn_small(screen, "控件出屏", "%s 超出屏幕 %s" % [c.name, str(rect)])

		if c is Label:
			var l := c as Label
			var font: Font = l.get_theme_font("font")
			var fs: int = l.get_theme_font_size("font_size")
			if font != null:
				if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
					var w := font.get_multiline_string_size(l.text, l.horizontal_alignment, -1, fs).x
					if w > l.size.x + 4.0:
						_warn_small(screen, "文字溢出", "Label %s 字宽 %.0f > 框宽 %.0f (%s)" % [c.name, w, l.size.x, txt.substr(0, 20)])
				else:
					if l.get_line_count() > l.get_visible_line_count() and not in_scroll:
						_warn_small(screen, "多行溢出", "Label %s %d行仅显%d行 (%s)" % [c.name, l.get_line_count(), l.get_visible_line_count(), txt.substr(0, 20)])
		elif c is Button:
			var b := c as Button
			var font: Font = b.get_theme_font("font")
			var fs: int = b.get_theme_font_size("font_size")
			if font != null and b.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var sb := b.get_theme_stylebox("normal")
				var pad := (sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)) if sb != null else 0.0
				var room := b.size.x - pad
				if b.icon != null and not b.expand_icon:
					var iw: int = b.icon.get_width()
					if b.has_theme_constant("icon_max_width"):
						var mw: int = b.get_theme_constant("icon_max_width")
						if mw > 0:
							iw = mini(iw, mw)
					room -= iw + b.get_theme_constant("h_separation")
				var w := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				if w > room + 4.0:
					_warn_small(screen, "按钮字溢出", "Button %s 字宽 %.0f > 可用 %.0f (%s)" % [c.name, w, room, txt.substr(0, 20)])


func _in_scroll_container(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _save_screenshot(cid: String) -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	await tree.process_frame
	var tex := tree.root.get_texture()
	if tex == null:
		return ""
	var img := tex.get_image()
	if img == null or img.is_empty():
		return ""
	var file_path := shot_dir.path_join(cid + ".png")
	img.save_png(ProjectSettings.globalize_path(file_path))
	return file_path
