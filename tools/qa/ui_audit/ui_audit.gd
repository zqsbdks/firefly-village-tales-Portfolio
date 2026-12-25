extends SceneTree
## 界面全面检查（2026-11-15 全面检查·界面领域）：开新档，把能打开的界面逐个打开、截图，并把屏幕上每个看得见的文字控件扫一遍：
## 字被截断或超出框、出屏、被父容器裁掉、字号太小、和底色对比不够、按钮太小、按钮没有悬停反馈、空图、
## 文字里漏出占位符或编号（{xx}、%s、【键】、snake_case）；用手柄挪一下看焦点落不落到窗口里。只看不改存档以外的东西。
## 用法（窗口放屏幕外；--resolution 被项目设置覆盖，脚本里直接设窗口大小）：
##   Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --script res://tools/qa/ui_audit/ui_audit.gd -- out=<目录> [size=1280x720] [lang=zh|en|ja] [only=<名字前缀,…>] [ui_font=1.0] [ui_scale=1.0]
## 输出：<目录>/<编号>_<界面>.png，<目录>/scan.json（逐条控件问题）、<目录>/texts.json（每个界面看得见的全部文字）。

const TileMaps := preload("res://runtime/tile_maps.gd")
const World := preload("res://runtime/clear_world.gd")
const Map := preload("res://runtime/clear_farm_map.gd")
const CodexBook := preload("res://runtime/codex_book.gd")
const Loc := preload("res://runtime/localization.gd")
const Names := preload("res://runtime/item_names.gd")

var farm
var out_dir := "res://.test_runs/ui_audit/"
var win := Vector2i(1280, 720)
var lang := "zh"
var only: PackedStringArray = []
var ui_font := 1.0
var ui_scale := 1.0
var jobs: Array = []   # [名字, Callable, 等几帧]
var opening_job := false
var wait := 0
var current := ""
var n := 0
var issues: Array = []
var texts := {}
var pad_report := {}
var re_leak := RegEx.new()
var re_cjk := RegEx.new()
var npc_id := ""
var poll := Callable()   # 有的界面要等到某个时刻（咬钩）才截


func _fish_hook() -> void:
	# 咬钩由游戏秒数决定；帧数随机器、录像帧率变化。
	var elapsed := 0.0
	while farm.session.fishing_session != null and elapsed < 90.0:
		if str(farm.session.fishing_session.snapshot().get("state", "")) == "BITE":
			farm._pull_hook()
			print("UIA 咬钩拉竿")
			return
		await process_frame
		elapsed += root.get_process_delta_time()



func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a.begins_with("size="):
			var p := a.substr(5).split("x")
			win = Vector2i(int(p[0]), int(p[1]))
		elif a.begins_with("lang="): lang = a.substr(5)
		elif a.begins_with("only="): only = a.substr(5).split(",")
		elif a.begins_with("ui_font="): ui_font = float(a.substr(8))
		elif a.begins_with("ui_scale="): ui_scale = float(a.substr(9))
	if not out_dir.ends_with("/"): out_dir += "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	re_leak.compile("(\\{[a-z_:]+\\}|%[sdf]|【[a-z_.@]+】|\\bnull\\b|<null>|res://|\\b[a-z]+_[a-z0-9_]+\\b|\\bNil\\b)")
	re_cjk.compile("[\\x{3040}-\\x{30ff}\\x{4e00}-\\x{9fff}]")
	call_deferred("_start")


func _start() -> void:
	root.size = win
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://qa_ui_audit_%d/" % absi(out_dir.hash())  # 每组一个目录，几组并行跑时设置和存档不互相覆盖
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	for i in 20: await process_frame
	root.size = win
	if lang != "zh": farm.set_language(lang)
	farm.settings.set_value("ui_font", ui_font)
	farm.settings.set_value("ui_scale", ui_scale)
	for i in 20: await process_frame
	print("UIA 窗口 ", root.size, " 语言 ", Loc.language)
	_plan_title()
	process_frame.connect(_tick)


func _want(name: String) -> bool:
	if only.is_empty(): return true
	for o in only:
		if name.begins_with(o) or name.contains(o): return true
	return false


func _add(name: String, c: Callable, frames := 16, needed_for: Array = []) -> void:
	n += 1
	var tag := "%03d_%s" % [n, name]
	if _want(name): jobs.append([tag, c, frames])
	elif needed_for.any(_want): jobs.append(["_" + tag, c, frames])  # 只截后续帧时仍执行其前置操作


func _plan_title() -> void:
	_add("标题_开机动画", func(): pass, 60)
	_add("标题画面", func(): if farm.title_view != null: farm.title_view.skip_intro(), 60)
	_add("标题_开始菜单", func(): farm.show_start_menu(); if farm.title_view != null: farm.title_view.skip_intro(), 40)
	_add("标题_设置", func(): farm.show_title_settings(), 24)
	_add("标题_语言", func(): farm._close_modal(); farm.show_start_menu(); farm.title_view.skip_intro(); farm.show_title_languages(), 30)
	_add("读档列表", func(): farm._close_modal(); farm.show_load_menu(), 24)
	_add("新建人物", func(): farm._close_modal(); farm.show_create_character(), 30)
	_add("新建人物_选主角", func(): farm._close_modal(); farm.show_choose_hero(), 30)
	jobs.append(["_开新档", _new_game, 30])


func _new_game() -> void:
	farm._close_modal()
	print("UIA 开新档 ", farm.start_new_game("", {"name": "小禾", "gender": "male", "farm": ""}).get("ok", false))
	farm._close_modal()
	farm._hide_tip()
	farm.session.advance_time(180.0)
	farm._sync_view()
	for p in farm.state.get("characters", []):
		if npc_id == "": npc_id = str(p.id)
	_stock_bag()
	_pretend()
	_plan_game()


## 背包补竿、网和几样能卖能送的东西（照 tools/art/fishing/record_fishing_step2.gd 的做法，只为打开界面看样子，不存档）。
func _stock_bag() -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	var slots: Array = doc.state.slots.filter(func(slot): return slot != null)
	var give := [["rod", 1]]
	for pair in [["捕虫网", 1], ["蚯蚓", 10], ["芜菁种子", 10], ["芜菁", 5], ["香鱼", 2], ["鸡蛋", 3], ["木材", 30], ["石头", 20], ["纤维", 10], ["草莓", 4], ["苹果", 2]]:
		var id := str(Names.id(pair[0]))
		if id != "": give.append([id, pair[1]])
	for g in give: slots.append({"id": g[0], "quantity": g[1], "quality": 0})
	doc.state.slots = slots
	var candidate = s._ledger()
	print("UIA 备背包 ", candidate.load_json(JSON.stringify(doc)).get("ok", false))
	s.ledger = candidate
	farm._sync_view(true)


## 只改界面视图：几个村民算见过、给好感，登记一些鱼和虫，让名册、图鉴有内容可看（不写存档）。
func _pretend() -> void:
	var people: Array = farm.state.get("characters", [])
	var social: Dictionary = farm.state.get("social", {})
	for i in mini(12, people.size()):
		people[i]["met"] = true
		var row: Dictionary = social.get(people[i].id, {})
		row["stars"] = [0, 2, 5, 8, 10, 3][i % 6]
		social[people[i].id] = row
	farm.state["social"] = social
	var catalog: Array = farm.state.get("progression", {}).get("catalog", [])
	var fish_ids: Array = farm.session.FarmFishing.MAP_IDS
	for i in mini(10, fish_ids.size()):
		catalog.append({"id": str(fish_ids[i]), "name": farm._item_name(str(fish_ids[i])), "category": "fish", "count": i + 1, "best_size": 8 + i * 3})
	var bug_ids: Array = farm.session.InsectLife.species().keys()
	for i in mini(10, bug_ids.size()):
		var id := str(bug_ids[i * 7 % bug_ids.size()])
		catalog.append({"id": id, "name": str(farm.session.InsectLife.metadata(id).get("name", id)), "category": "insect", "count": i + 1, "best_size": 120 + i * 17})
	farm.state.progression["catalog"] = catalog


func _plan_game() -> void:
	_add("地图_顶栏快捷栏", func(): _clear(), 30)
	_add("地图_顶栏展开按钮", func(): _clear(); _hover_hud(), 20)
	_add("提示便签_第一天", func(): _clear(); farm._show_tip("day1_farm"), 20)
	_add("升级提示", func(): _clear(); _level_up(), 20)
	_add("手记_扉页", func(): _clear(); farm.open_journal_intro(func(): pass), 30)
	_add("手记_背包", func(): _menu("bag"))
	_add("手记_背包_选中", func(): farm._pick_bag_slot(1), 14)
	for page in ["notes", "skills", "social"]:
		_add("手记_" + page, _menu.bind(page))
	_add("手记_村民详情", func(): farm._book_open_detail(npc_id), 20)
	_add("手记_村民第二面", func(): farm._book_back(); farm._book_spread_turn(1), 20)
	for kind in CodexBook.TABS:
		_add("图鉴_" + str(kind), _codex.bind(str(kind)))
	_add("图鉴_鱼详情", _codex_detail.bind("fish"), 20)
	_add("图鉴_虫详情", _codex_detail.bind("insect"), 20)
	for page in ["craft", "collection", "achievements", "calendar", "map", "exit"]:
		_add("手记_" + page, _menu.bind(page))
	for sec in ["display", "sound", "keys", "pad", "access", "other", "help"]:
		_add("设置_" + sec, _settings.bind(sec))
	_add("委托日记_F键", func(): _clear(); farm.show_journal())
	_add("季节大订单", func(): _clear(); farm.show_season_order())
	_add("年鉴", func(): _clear(); farm.show_chronicle())
	for id in ["mira_grocery", "suhe_ranch", "laozhou_fishing", "azhu_workshop", "ahu_insect_shop", "laotie_blacksmith", "saturday_market", "hanai_restaurant", "shrine"]:
		_add("商店_" + id, _shop.bind(id), 20)
	_add("出货箱", func(): _clear(); farm.show_shipping(); farm.finish_rows(), 20)
	_add("料理", func(): _clear(); farm.show_cooking())
	_add("箱子_家里储物", func(): _clear(); farm.show_home_storage())
	_add("种子袋", func(): _clear(); farm.show_seeds())
	_add("肥料", func(): _clear(); farm.show_fertilizers())
	_add("布置家具", func(): _clear(); farm.show_decor())
	_add("对话_村民", func(): _clear(); farm._show_dialogue(npc_id, {"text": "今天天气不错。", "gain": 0}, true), 30)  # 2026-11-16 村民面板去掉了：对话框带斗虫图标、心愿和说完后的选项
	_add("对话_交谈", _talk_near, 60)
	_add("对话_交谈_打完字", func(): pass, 90)
	_add("信箱", func(): _clear(); farm.show_mailbox())
	_add("来信_第一封", _first_letter, 20)
	_add("天气", func(): _clear(); farm.show_weather())
	_add("村广播", func(): _clear(); farm.show_tv(), 30)
	_add("占卜", func(): _clear(); farm.show_fortune())
	_add("确认窗口", func(): _clear(); farm._confirm("要睡觉吗？", "今天就到这里，明天早上 6:00 起床。", func(): pass, func(): pass))
	_add("暂停菜单", func(): _clear(); farm.show_pause_menu(), 24)
	_add("虫神庙修复牌", func(): _clear(); farm.show_temple())
	_add("博物馆_柜台", func(): _clear(); farm.MuseumView.show_desk(farm), 20)
	_add("斗虫馆_告示", func(): _clear(); farm.show_tower_board())
	_add("虫箱_K键", func(): _clear(); farm.show_insects(), 30)
	_add("虫子总览", func(): _clear(); farm.show_insect_overview(), 24)
	_add("捉虫_翻石头", _investigate.bind("stone"), 40)
	_add("捉虫_拨草丛", _investigate.bind("bush"), 40)
	_add("九曲旧矿_入口", func(): _clear(); farm.show_old_mine(), 20)
	_add("矿洞", _mine, 40)
	_add("节日小游戏_马戏团练习", func(): _clear(); farm._play_festival("circus", false), 60)
	_add("睡觉结算", _sleep_report, 60)
	_add("睡觉结算_过两秒", func(): pass, 60)
	_add("读档列表_有存档", func(): _clear(); farm.show_load_menu(), 30)
	_add("节日小游戏_花火", func(): _clear(); farm._play_festival("fireworks", false), 90)
	_add("斗虫_挑战", _battle, 60, ["斗虫_过一会"])
	_add("斗虫_过一会", func(): pass, 120)
	_add("钓鱼_抛竿", _fish, 45, ["钓鱼全屏_咬钩拉竿", "钓鱼全屏_过一会"])
	_add("钓鱼全屏_咬钩拉竿", _fish_hook, 30, ["钓鱼全屏_过一会"])
	_add("钓鱼全屏_过一会", func(): pass, 90)


func _tick() -> void:
	if opening_job: return
	farm.focused = true
	if poll.is_valid() and wait > 30:
		if poll.call(): wait = 30
	if wait > 0:
		wait -= 1
		if wait == 0:
			poll = Callable()
			if not current.begins_with("_"): _shot_now(current)
		return
	if jobs.is_empty():
		_finish()
		return
	if root.size != win:
		print("UIA 窗口被改成 ", root.size, "，设回 ", win)
		root.size = win
	var job: Array = jobs.pop_front()
	current = job[0]
	print("UIA 打开 ", current)
	opening_job = true
	await (job[1] as Callable).call()
	opening_job = false
	wait = int(job[2])


func _finish() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(out_dir + "scan.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"window": [win.x, win.y], "lang": lang, "ui_font": ui_font, "ui_scale": ui_scale, "issues": issues, "pad": pad_report}, "\t"))
	f = FileAccess.open(ProjectSettings.globalize_path(out_dir + "texts.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(texts, "\t"))
	print("UIA 完成 问题 ", issues.size(), " 界面 ", texts.size())
	quit()


func _clear() -> void:
	if is_instance_valid(farm.investigate_view): farm.investigate_view.free()
	if is_instance_valid(farm.festival_view): farm.festival_view.free()
	farm._close_modal()
	farm._hide_tip()


func _menu(page: String) -> void:
	if farm.modal_kind != "book": _clear()
	farm.show_menu(page)


func _settings(sec: String) -> void:
	_menu("settings")
	farm._book_pick("settings", sec)


func _codex(kind: String) -> void:
	_menu("codex")
	farm._book_codex_kind(kind)


func _codex_detail(kind: String) -> void:
	_codex(kind)
	for e in farm.state.progression.catalog:
		if str(e.category) == kind:
			farm._book_open_detail(str(e.id))
			return


func _shop(id: String) -> void:
	_clear()
	farm.show_shop(id)
	farm.finish_rows()


func _hover_hud() -> void:
	var e := InputEventMouseMotion.new()
	e.position = Vector2(win.x - 60, 40)
	e.global_position = e.position
	root.push_input(e)


func _level_up() -> void:
	var before := {}
	for s in farm.state.get("progression", {}).get("skills", []):
		before[str(s.id)] = int(s.level) - 1 if before.is_empty() else int(s.level)
	farm._announce_level_ups(before)


## 走到一个此刻在户外的村民身边再交谈（对话框要人在跟前才出）。
func _talk_near() -> void:
	_clear()
	for p in farm.state.get("characters", []):
		var a := str(p.get("area", ""))
		if a == "" or not World.AREAS.has(a) or World.AREAS[a].get("interior", false): continue
		var at = p.get("position", null)
		if at is Array and at.size() >= 2: at = Vector2(float(at[0]), float(at[1]))
		elif at is Dictionary: at = Vector2(float(at.get("x", 0)), float(at.get("y", 0)))
		if not at is Vector2: continue
		_go(a, at + Vector2(0, 14))
		farm.session.set_player_position(farm.player.position)
		npc_id = str(p.id)
		print("UIA 找村民交谈 ", p.get("name", ""), " 在 ", a)
		farm._talk(npc_id)
		return
	print("UIA 没有户外村民，字段 ", farm.state.get("characters", [{}])[0].keys())


func _first_letter() -> void:
	_clear()
	var letters: Array = farm.session.letters_status().get("letters", []) if farm.session.has_method("letters_status") else []
	if letters.is_empty():
		print("UIA 没有信可读")
		farm.show_mailbox()
		return
	farm._show_letter(letters[0])


func _go(id: String, pos: Vector2) -> void:
	farm._close_modal()
	farm.session._area = id
	farm.session.player_position = pos
	farm.player.position = pos
	farm._arrive({"ok": true})
	farm._update_camera()


func _walkable_near(id: String, at: Vector2) -> Vector2:
	var f: Dictionary = TileMaps.facts(id)
	var size: Vector2i = f.size
	var best := at
	var bd := INF
	for y in size.y:
		for x in size.x:
			if f.blocked[y * size.x + x] == 1: continue
			var p := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			var d := p.distance_squared_to(at)
			if d < bd:
				bd = d
				best = p
	return best


func _investigate(kind: String) -> void:
	_clear()
	var ids: Array = Map.STONE_SPOTS.keys() if kind == "stone" else Map.BUSH_SPOTS.keys()
	for id in ids:
		var a: String = Map.stone_area(id) if kind == "stone" else Map.bush_area(id)
		var p: Vector2 = Map.stone_spot(id) if kind == "stone" else Map.bush_spot(id)
		_go(a, _walkable_near(a, p))
		farm.investigate(kind, id)
		if is_instance_valid(farm.investigate_view): return
	print("UIA 近景没打开 ", kind)


func _mine() -> void:
	_clear()
	var site: Dictionary = Map.OLD_MINE_SITE
	var at := _walkable_near(str(site.area), Vector2(site.position[0], site.position[1]))
	_go(str(site.area), at)
	farm.session.set_player_position(at)
	farm._enter_old_mine(1)
	print("UIA 到旧矿口 ", site.area, " 进矿 ", is_instance_valid(farm.investigate_view))
	if is_instance_valid(farm.investigate_view): return
	if not is_instance_valid(farm.investigate_view):
		print("UIA 旧矿进不去，直接开矿洞画面")
		farm.open_mine("trial")


func _hold(id: String) -> void:
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	for i in slots.size():
		if slots[i] is Dictionary and str(slots[i].get("id", "")) == id:
			farm.hotbar_row = i / 12
			farm.hotbar_index = i % 12
	farm._sync_view(true)


func _fish() -> void:
	var previous = farm.battle_overlay
	if farm.match_active: farm._concede_match()
	elif farm.battle_id != "": farm._abandon_battle()
	if is_instance_valid(farm.battle_overlay): farm._close_battle()  # 单摆的擂台没有会话
	await process_frame  # queue_free 要到帧尾才从画面移除
	if is_instance_valid(previous) or farm.session.battle_arena != null or farm.match_active:
		push_error("UIA 擂台尚未卸载，停止钓鱼取证")
		quit(1)
		return
	_clear()
	_hold("rod")
	var f: Dictionary = TileMaps.facts("farm")
	var size: Vector2i = f.size
	for y in size.y:
		for x in size.x:
			if f.blocked[y * size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			for d in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				if World.fishing_site_near("farm", pos, d) == "": continue
				_go("farm", pos)
				farm.session.set_player_position(pos)
				if farm._cast_spot(d) == Vector2.INF: continue
				farm.player.facing = d
				var r: Dictionary = farm.start_fishing()
				print("UIA 钓鱼 ", r.get("ok", false), " ", r.get("error", ""))
				return
	print("UIA 没找到钓点")


func _battle() -> void:
	_clear()
	farm.show_day_report()  # 万一结算窗口还开着
	farm._close_modal()
	var id := ""
	if farm.session.fishing_session != null: farm._close_fishing()
	_hold(str(Names.id("捕虫网")))
	var tried := 0
	for point in farm.state.get("capture_points", []):
		if id != "" or not point.get("available", false): continue
		tried += 1
		_go(Map.capture_area(point.id), Map.capture_spot(point.id))
		farm.session.set_player_position(farm.player.position)
		var r = farm._command("capture", {"point_id": str(point.id)})
		if tried <= 3: print("UIA 捕虫 ", point.id, " ", r.get("ok", false), " ", r.get("error", ""), " ", r.get("result", {}).get("capture", {}).get("caught", ""))
		farm._close_modal()
		for bug in farm.state.get("insects", []):
			if bug.get("adult", true): id = str(bug.id)
	if id == "":
		print("UIA 没捉到虫，改用斗虫画面组件摆一场假对局；试了 ", tried, " 个点，虫数 ", farm.state.get("insects", []).size())
		_fake_battle()
		return
	var r = farm.start_battle(id)
	print("UIA 斗虫 ", r.get("ok", false), " ", r.get("error", ""))


## 斗虫画面：照 tools/art/record_battle_show.gd 的假对局，在游戏自己的斗虫画面（farm._ensure_battle_show）里摆一帧，只看界面排版。
var fake_snap := {}
func _fake_battle() -> void:
	farm.battle_venue = ["hall", ""]
	farm._ensure_battle_show()
	var show = farm.battle_canvas
	var names := {"mine": "大锹形虫", "theirs": "大刀螳螂"}
	var rigs := {}
	for k in names: rigs[k] = farm._battle_rig(names[k])
	show.set_content_visuals({"names": names, "rigs": rigs, "levels": {"mine": 5, "theirs": 4}})
	var actor := func(id: String, x: float, heading: float, element: String) -> Dictionary:
		return {"id": id, "position": [x, 0.0], "heading": heading, "hp": 80.0, "energy": 30.0, "stats": {"血量": 100.0}, "element": element,
			"size": 1.25, "style": "brawler", "ai": {},
			"skills": [{"id": "挑角", "element": "甲"}, {"id": "镰斩", "element": "刃"}, {"id": "毒液", "element": "毒"}, {"id": "疾风", "element": "翅"}]}
	fake_snap = {"ticks": 0, "result": {}, "actors": [actor.call("mine", -3.4, 0.0, "甲"), actor.call("theirs", 3.4, PI, "翅")]}
	poll = func() -> bool:
		fake_snap.ticks = int(fake_snap.ticks) + 3
		show.present("battle", fake_snap.duplicate(true), false, [])
		return false


func _sleep_report() -> void:
	if is_instance_valid(farm.battle_overlay): farm.battle_overlay.queue_free()
	_clear()
	if farm.session.fishing_session != null: farm._close_fishing()
	farm.session.fishing_session = null  # 探针里钓到一半直接收掉，好去睡觉
	farm.session.battle_arena = null
	_go("farm", Map.HOME_DOOR + Vector2(0, 14))
	farm.session.set_player_position(farm.player.position)
	var r = farm.session.command("sleep", {"expected_day": int(farm.state.get("day", 1))})
	farm._sync_view()
	print("UIA 睡觉 ", r.get("ok", false), " ", r.get("error", ""))
	farm.show_day_report()


# ---------------------------------------------------------------- 截图与扫描
func _shot_now(name: String) -> void:
	if "钓鱼全屏" in name or "钓鱼_抛竿" in name:
		var target = farm.fishing_canvas if "钓鱼全屏" in name else farm.bobber
		if not is_instance_valid(target) or not target.is_visible_in_tree() or is_instance_valid(farm.battle_overlay):
			var state: String = str(farm.session.fishing_session.snapshot().get("state")) if farm.session.fishing_session != null else "已结束"
			push_error("UIA %s 取证失败：钓鱼状态 %s，窗口 %s，擂台 %s" % [name, state, farm.modal_kind, is_instance_valid(farm.battle_overlay)])
			quit(1)
			return
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out_dir + name + ".png"))
	_pad_probe(name)
	_scan(name, img)


## 手柄往下挪一格：窗口开着时焦点要落进窗口里。
func _pad_probe(name: String) -> void:
	if not is_instance_valid(farm.modal):
		pad_report[name] = "无窗口"
		return
	farm._pad_action("move_down", true)
	farm._pad_action("move_down", false)
	var f = root.gui_get_focus_owner()
	pad_report[name] = ("焦点：" + f.get_class() + " " + _text_of(f).left(16)) if f != null and farm.modal.is_ancestor_of(f) else "焦点没落进窗口"
	if f != null: f.release_focus()


func _text_of(c) -> String:
	if c is Label or c is Button or c is LineEdit: return str(c.text)
	if c is RichTextLabel: return c.get_parsed_text()
	return ""


func _scan(name: String, img: Image) -> void:
	var sc := floorf(minf(img.get_width() / 640.0, img.get_height() / 360.0))
	if farm.settings.get_value("pixel_snap") == false: sc = minf(img.get_width() / 640.0, img.get_height() / 360.0)
	var off := (Vector2(img.get_size()) - Vector2(640, 360) * sc) / 2.0
	var shown: Array = []
	var bare_buttons := 0
	_walk(root, 1.0, Rect2(-1e5, -1e5, 2e5, 2e5), false, name, img, sc, off, shown)
	for row in shown:
		if row.get("bare_button", false): bare_buttons += 1
	texts[name] = shown.map(func(r): return r.text).filter(func(t): return t != "")
	if bare_buttons > 0:
		issues.append({"screen": name, "kind": "按钮没有悬停反馈", "text": "%d 个按钮" % bare_buttons, "node": ""})


func _walk(node: Node, alpha: float, clip: Rect2, in_scroll: bool, name: String, img: Image, sc: float, off: Vector2, shown: Array) -> void:
	if node is CanvasLayer and not node.visible: return
	if node is CanvasItem:
		if not node.visible: return
		alpha *= node.modulate.a * node.self_modulate.a
		if alpha < 0.35: return
	if node is Control:
		var c: Control = node
		var xf := c.get_global_transform_with_canvas()
		var rect := Rect2(xf.origin, c.size * xf.get_scale())
		_check(c, rect, xf.get_scale().y, clip, in_scroll, name, img, sc, off, shown)
		if c.clip_contents: clip = clip.intersection(rect)
		if c is ScrollContainer: in_scroll = true
	for ch in node.get_children(): _walk(ch, alpha, clip, in_scroll, name, img, sc, off, shown)


func _issue(name: String, kind: String, c: Control, extra := "") -> void:
	issues.append({"screen": name, "kind": kind, "text": _text_of(c).left(40), "node": str(c.get_path()).right(60), "extra": extra})


func _check(c: Control, rect: Rect2, k: float, clip: Rect2, in_scroll: bool, name: String, img: Image, sc: float, off: Vector2, shown: Array) -> void:
	if c is TextureRect and c.texture == null and rect.size.x > 4 and rect.size.y > 4 and c.get_child_count() == 0:
		_issue(name, "空图", c, "%s" % [rect])
	var text := _text_of(c)
	var row := {"text": text}
	if c is BaseButton and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and not c.disabled:
		if rect.size.x < 12 or rect.size.y < 12: _issue(name, "按钮太小", c, "%.0f×%.0f" % [rect.size.x, rect.size.y])
		var hov := c.get_signal_connection_list("mouse_entered").size() > 0 or c.has_theme_stylebox_override("hover") or c is TextureButton and c.texture_hover != null
		if not hov and c is Button:
			hov = c.get_theme_stylebox("hover") != c.get_theme_stylebox("normal")
		if not hov: row["bare_button"] = true
	shown.append(row)
	if text.strip_edges() == "": return
	if rect.size.x <= 0 or rect.size.y <= 0: return
	var m := re_leak.search(text)
	if m != null: _issue(name, "文字漏出占位或编号", c, m.get_string())
	if lang != "zh" and re_cjk.search(text) != null: _issue(name, "未翻译", c)
	if c is LineEdit: return
	var font: Font = c.get_theme_font("font") if not c is RichTextLabel else c.get_theme_font("normal_font")
	var fs: int = c.get_theme_font_size("font_size") if not c is RichTextLabel else c.get_theme_font_size("normal_font_size")
	if font == null: return
	if fs * k < 8.0: _issue(name, "字太小", c, "字号 %.1f（720p 下 %.0f 像素）" % [fs * k, fs * k * 2])
	var tw := 0.0
	var text_bounds := rect
	if c is Label:
		var l: Label = c
		var t := l.text
		if l.uppercase: t = t.to_upper()
		var size := font.get_multiline_string_size(t, l.horizontal_alignment, -1, fs)
		tw = size.x * k
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			if size.x > l.size.x + 2:
				_issue(name, "文字被截断" if (l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING) else "文字超出控件框", c, "字宽 %.0f > 框宽 %.0f" % [size.x, l.size.x])
			tw = minf(tw, l.size.x * k) if l.clip_text else tw
		else:
			if l.get_line_count() > l.get_visible_line_count(): _issue(name, "多行显示不全", c, "%d 行只显示 %d 行" % [l.get_line_count(), l.get_visible_line_count()])
			tw = minf(tw, rect.size.x)
	elif c is Button:
		var b: Button = c
		var natural := font.get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var w := natural.x
		var box := _button_text_area(b, natural)
		var room := box.size.x
		text_bounds.position.x += box.position.x * k
		text_bounds.size.x = room * k
		if b.autowrap_mode == TextServer.AUTOWRAP_OFF and w > room + 2:
			_issue(name, "按钮字被截断" if b.clip_text or b.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING else "按钮字超出", c, "字宽 %.0f > 可用 %.0f" % [w, room])
		tw = minf(w, room) * k
	elif c is RichTextLabel:
		var r: RichTextLabel = c
		if not r.scroll_active and not r.fit_content and r.get_content_height() > r.size.y + 2:
			_issue(name, "多行显示不全", c, "内容高 %d > 框高 %.0f" % [r.get_content_height(), r.size.y])
		tw = rect.size.x
	# 文字实际占的横向范围
	var ax := text_bounds.position.x
	var align := 0
	if c is Label: align = c.horizontal_alignment
	elif c is Button: align = c.alignment
	if align == HORIZONTAL_ALIGNMENT_CENTER: ax = text_bounds.position.x + (text_bounds.size.x - tw) / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT: ax = text_bounds.end.x - tw
	var tr := Rect2(ax, rect.position.y, tw, rect.size.y)
	var screen := Rect2(0, 0, 640, 360)
	var seen := screen.grow(1.5).encloses(tr) and (clip.size.x >= 1e5 or clip.grow(1.5).encloses(tr))
	if in_scroll and not seen: return  # 滚动区里滚到外面的行，不算
	if not screen.grow(1.5).encloses(tr): _issue(name, "文字出屏", c, "%s" % [tr])
	elif clip.size.x < 1e5:
		var hidden_x := tr.position.x < clip.position.x - 1.5 or tr.end.x > clip.end.x + 1.5
		var hidden_y := tr.position.y < clip.position.y - 1.5 or tr.end.y > clip.end.y + 1.5
		if hidden_x or (hidden_y and not in_scroll):
			if tr.intersects(clip): _issue(name, "文字被父容器裁掉一部分", c, "文字 %s 裁剪框 %s" % [tr, clip])
	# 对比度：取文字框里像素的中位亮度当底色（文字像素占少数），和字色比
	if (c is Label or c is Button) and seen:
		var col: Color = c.get_theme_color("font_color")
		if c is Button and c.disabled: return
		var outline: int = c.get_theme_constant("outline_size")
		if outline > 0: return
		var lum := _median_lum(img, tr, sc, off)
		if lum < 0.0: return
		var ratio := _contrast(_lum(col), lum)
		if ratio < 3.0: _issue(name, "对比度不够", c, "字色 %s 对底色亮度 %.2f，对比 %.1f:1" % [col.to_html(false), lum, ratio])


## Godot Button 绘制时先扣样式边距。左右图标占文字宽度，居中图标不占。
func _button_text_area(b: Button, text_size: Vector2) -> Rect2:
	var modes := ["normal", "pressed", "hover", "disabled", "hover_pressed"]
	var boxes: Array = modes if b.get_theme_constant("align_to_largest_stylebox") else [modes[b.get_draw_mode()]]
	var margins := [0.0, 0.0, 0.0, 0.0]
	for mode in boxes:
		var style := b.get_theme_stylebox(mode)
		for side in 4: margins[side] = maxf(margins[side], style.get_margin(side))
	var box := Rect2(Vector2(margins[SIDE_LEFT], margins[SIDE_TOP]), b.size)
	box.size -= box.position + Vector2(margins[SIDE_RIGHT], margins[SIDE_BOTTOM])
	var icon := b.icon
	if icon == null and b.has_theme_icon("icon"): icon = b.get_theme_icon("icon")
	if icon == null or b.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER: return box
	var gap := maxf(0.0, b.get_theme_constant("h_separation"))
	var width := float(icon.get_width())
	if b.expand_icon:
		var avail := box.size
		if not b.clip_text and b.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and b.autowrap_mode == TextServer.AUTOWRAP_OFF:
			avail.x -= text_size.x + gap
		if b.vertical_icon_alignment != VERTICAL_ALIGNMENT_CENTER: avail.y -= text_size.y
		width = minf(avail.x, avail.y * width / icon.get_height())
	var cap := b.get_theme_constant("icon_max_width")
	if cap > 0: width = minf(width, cap)
	var used := width + gap
	if (b.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT) != b.is_layout_rtl(): box.position.x += used
	box.size.x = maxf(1.0, ceilf(box.size.x - used))
	return box


func _lum(c: Color) -> float:
	var ch := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * ch.call(c.r) + 0.7152 * ch.call(c.g) + 0.0722 * ch.call(c.b)


func _contrast(a: float, b: float) -> float:
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)


func _median_lum(img: Image, r: Rect2, sc: float, off: Vector2) -> float:
	var p0 := off + r.position * sc
	var p1 := off + r.end * sc
	var vals: Array = []
	var step := maxi(1, int((p1.x - p0.x) / 24.0))
	var stepy := maxi(1, int((p1.y - p0.y) / 8.0))
	var y := int(p0.y)
	while y < int(p1.y):
		var x := int(p0.x)
		while x < int(p1.x):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height(): vals.append(_lum(img.get_pixel(x, y)))
			x += step
		y += stepy
	if vals.size() < 6: return -1.0
	vals.sort()
	return vals[vals.size() / 2]
