extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 手账和存档（用户 2026-11-08）：Esc 打开手账（左页列表、右页详情、右边缘 11 张索引贴），原来的暂停菜单、背包、成就并进来；
## 时间流速只留标准；存档只在睡觉（累倒、昏倒）时自动存，每局一个 farm_N.json；
## 标题画面“开始游戏”进存档页（2026-11-09 照星露谷：先选存档，再新建人物，起名字、选男女主角、起农场名），能继续、能删；以前三个存档位的档照样列出来。制作还是要站在家门口，手账里随时能查配方。
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const HeartEvents = preload("res://runtime/heart_events.gd")
const InsectDetailPanel = preload("res://ui/clear_farm/insect_detail.gd")
const LocText = preload("res://runtime/localization.gd")


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	test_notebook_data()
	await test_notebook_pages()
	await test_redesign()
	await test_save_files()
	await test_insect_detail()
	await test_codex_bag_outline()
	await test_title_card()
	await test_journal()
	print("Clear farm notebook: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## 体型字样和标记印章（2026-11-11，共用组件 insect_badges.gd）：虫箱每只虫的名字行写体型，传说、远古、融合、异色、蛊王、精养用印章，
## 不再写“✦异色”“【蛊王】”这些字，名字行排在喂养、被动、打法上面；图鉴写体型，远古、传说虫名字后面带印章。
func _check_insect_badges(farm) -> void:
	var Life = farm.session.InsectLife
	var Badges = preload("res://ui/components/insect_badges.gd")
	var old = Life.Catalog.species_id("三叶虫"); var gold = Life.Catalog.species_id("金蝉"); var ant = Life.Catalog.species_id("蚂蚁")
	var entry = func(species: String, extra: Dictionary) -> Dictionary:
		var bug: Dictionary = Life.generated("badge_test", species, "badge|" + species)
		bug.merge({"name": str(Life.metadata(species).name), "fed_today": false, "skill_names": [], "in_bag": false, "mark_names": []})
		bug.merge(extra, true)
		return bug
	var plain: Dictionary = entry.call(ant, {})
	var fancy: Dictionary = entry.call(old, {"shiny": true, "marks": ["gu_king", "well_fed"], "mark_names": ["蛊王", "精养", "名门"], "parts": [old, ant]})
	check(farm._insect_tags(plain).is_empty() and farm._insect_tags(fancy) == ["ancient", "fused", "shiny", "gu_king", "well_fed", "pedigree"] and farm._insect_tags(entry.call(gold, {})) == ["legendary"], "tags come from the species and the individual, in the shared order")
	farm._close_modal()
	farm.state["insects"] = [plain, fancy]
	farm.show_insects()
	var rows = farm.modal_body.get_children().filter(func(c): return str(c.name).begins_with("BugRow_"))
	check(rows.size() == 2, "one name row per insect")
	if rows.size() == 2:
		var line = func(row) -> String: return str(row.get_children().filter(func(c): return c is Label)[0].tooltip_text)
		var matches_bug = func(summary: String, species: String, size_name: String) -> bool:
			var size_part := LocText.t("ui.insects.size_part", {"size": size_name})
			var pattern := LocText.t("ui.insects.bug_line", {"title": species, "marks": "", "level": 1, "size": size_part,
				"length": "*", "gen": "*", "aff": "*", "fed": "*", "stats": "*", "skills": "*"})
			return summary.match(pattern) and species in summary and size_name in summary and "{level}" in LocText.t("ui.insects.bug_line")
		check(matches_bug.call(line.call(rows[0]), "蚂蚁", LocText.t("battle.size.1")) and rows[0].get_node_or_null("Badges") == null, "a plain ant: tiny, no stamps: " + line.call(rows[0]))
		var stamps = rows[1].get_node_or_null("Badges")
		check(stamps != null and stamps.get_child_count() == 6 and str(stamps.get_child(0).get("badge")) == "ancient" and str(stamps.get_child(0).tooltip_text).begins_with(Badges.name_of("ancient")), "the fancy trilobite carries six stamps (pedigree too), ancient first")
		var fancy_line: String = line.call(rows[1])
		var written_badges = farm._insect_tags(fancy).filter(func(tag): return Badges.name_of(tag) in fancy_line)
		check(matches_bug.call(fancy_line, "三叶虫", Badges.size_name(farm.session.Config.insect_size("三叶虫"))) and written_badges.is_empty(), "stamps replace the words, pedigree included: " + fancy_line)
		var kids = farm.modal_body.get_children()
		var after = kids[kids.find(rows[0]) + 2]
		check(after is PanelContainer and str(after.tooltip_text).contains("喂食"), "the details sit under the insect's own name row")
		check(kids[kids.find(rows[1]) - 1] is HSeparator, "a line separates one insect from the next")
	farm._close_modal()
	# 仓库里的虫（找 bug 会话 2026-11-11 加的虫箱仓库）也用印章，不写“✦异色”。
	farm.state["insect_box"] = {"count": 2, "capacity": 60, "stored": 1}
	farm.state["insect_storage"] = [{"id": "bug:kept", "species": old, "name": "三叶虫", "level": 3, "stars": 5, "shiny": true, "stored_day": 1}]
	farm.show_insects()
	var kept_rows = farm.modal_body.get_children().filter(func(c): return c is PanelContainer and c.find_child("Badges", true, false) != null)
	check(kept_rows.size() == 1 and kept_rows[0].find_child("Badges", true, false).get_child_count() == 2 and kept_rows[0].tooltip_text == "三叶虫", "a stored insect shows its stamps too: ancient and shiny")
	farm._close_modal()
	# 图鉴：记下一只远古虫、一只普通虫（直接往视图里放，不走捉虫）。
	var catalog: Array = farm.state.get("progression", {}).get("catalog", []).duplicate()
	for id in [old, ant]: catalog.append({"id": id, "name": str(Life.metadata(id).name), "category": "insect", "count": 1, "best_size": 0})
	farm.state["progression"]["catalog"] = catalog
	farm.codex_kind = "insect"
	# 2026-11-12 界面重设计：图鉴改成标本卡，点进详情页才看这些；印章跟在虫名后面（CodexHead），体型、来历、时段、捉法各是一行带图标的字。
	for pair in [[old, 1, "三叶虫"], [ant, 0, "蚂蚁"]]:
		farm.show_menu("codex")
		farm._book_open_detail(pair[0])
		var head = farm.modal.find_child("CodexHead", true, false)
		var count = head.get_node("Badges").get_child_count() if head != null and head.get_node_or_null("Badges") != null else 0
		var size_row = farm.modal.find_child("codex_size", true, false)
		var size_said: bool = size_row != null and str(size_row.get_child(size_row.get_child_count() - 1).text).contains(Badges.size_name(farm.session.Config.insect_size(pair[2])))
		check(head != null and count == pair[1] and size_said, "codex page of %s: %d stamp(s) and its size class" % [pair[2], pair[1]])
		# 远古虫写来历（凑碎块复苏），不写野外的时段、天气；野外虫照旧写在哪、时段、捉法。
		var has = func(part: String) -> bool: return farm.modal.find_child(part, true, false) != null
		check(has.call("codex_source") == (pair[2] == "三叶虫") and has.call("codex_time") == (pair[2] == "蚂蚁") and has.call("codex_ways") == (pair[2] == "蚂蚁"), "codex page of %s says how it is really obtained" % pair[2])
	farm._close_modal()
	farm._sync_view()


## 专属招、专属特性（2026-11-12 主管定，数据由斗虫会话配）：InsectLife.own_kit 按斗虫招表读（新名单读 BattleSkills.UNIQUE、TRAITS，
## 远古虫读旧表里带 exclusive 的招）；虫箱的“技能：”里专属招标“（专属）”，没学会的写几级学会，有特性的多一行；图鉴详情页各一行。
func _check_own_kit(farm) -> void:
	var Life = farm.session.InsectLife
	var BattleSkills = preload("res://runtime/battle_skills.gd")
	var Loc = preload("res://runtime/localization.gd")
	var wrong := []
	var uniques := 0
	var traits := 0
	for id in Life.species():
		var name := str(Life.metadata(id).name)
		var kit: Dictionary = Life.own_kit(id)
		var want := str(BattleSkills.UNIQUE.get(name, ""))
		if Life.metadata(id).get("ancient", false): want = str(Life.skills_for(id, 1)[0])
		if str(kit.unique) != want or str(kit.trait) != str(BattleSkills.TRAITS.get(name, "")): wrong.append(name)
		if str(kit.unique) != "": uniques += 1
		if str(kit.trait) != "": traits += 1
		if str(kit.unique) != "" and int(kit.unique_level) > 0 and not str(kit.unique) in Life.skills_for(id, int(kit.unique_level)): wrong.append(name + " 学会等级")
	check(wrong.is_empty() and uniques == BattleSkills.UNIQUE.size() + Life.species().keys().filter(func(s): return Life.metadata(s).get("ancient", false)).size() and traits == BattleSkills.TRAITS.size(), "own_kit reads the battle tables: %d unique moves, %d traits, wrong: %s" % [uniques, traits, wrong])
	var stag = Life.Catalog.species_id("锹形虫"); var spiny = Life.Catalog.species_id("刺铁甲"); var old = Life.Catalog.species_id("三叶虫")
	var lock := str(Life.own_kit(stag).unique)
	var entry = func(species: String, level: int) -> Dictionary:
		var bug: Dictionary = Life.generated("kit_test", species, "kit|%s|%d" % [species, level])
		bug.merge({"name": str(Life.metadata(species).name), "fed_today": false, "skill_names": Life.skills_for(species, level), "in_bag": false, "mark_names": [], "level": level}, true)
		return bug
	farm._close_modal()
	farm.state["insects"] = [entry.call(stag, 1), entry.call(stag, 10), entry.call(spiny, 5)]
	farm.show_insects()
	var rows = farm.modal_body.get_children().filter(func(c): return str(c.name).begins_with("BugRow_"))
	var line = func(row) -> String: return str(row.get_children().filter(func(c): return c is Label)[0].tooltip_text)
	check(rows.size() == 3 and line.call(rows[0]).ends_with("独门招「%s」熬至 %d 级始得" % [lock, int(Life.own_kit(stag).unique_level)]) and not "（专属）" in line.call(rows[0]), "a young stag beetle says when it learns its own move: " + (line.call(rows[0]) if rows.size() > 0 else ""))
	check(rows.size() == 3 and ("%s（专属）" % lock) in line.call(rows[1]) and not "级学会" in line.call(rows[1]), "a grown one marks the move it knows: " + (line.call(rows[1]) if rows.size() > 1 else ""))
	var trait_lines = farm.modal_body.get_children().filter(func(c): return str(c.name).begins_with("Trait_"))
	var spiny_trait := str(Life.own_kit(spiny).trait)
	check(trait_lines.size() == 1 and str(trait_lines[0].tooltip_text).contains(Loc.t("battle.trait.%s.name" % spiny_trait)) and str(trait_lines[0].tooltip_text).contains(Loc.t("battle.trait.%s.text" % spiny_trait)), "only the spiny beetle gets a trait line, with name and text")
	farm._close_modal()
	var catalog: Array = farm.state.get("progression", {}).get("catalog", []).duplicate()
	for id in [stag, spiny, old]: catalog.append({"id": id, "name": str(Life.metadata(id).name), "category": "insect", "count": 1, "best_size": 0})
	farm.state["progression"]["catalog"] = catalog
	farm.codex_kind = "insect"
	for pair in [[stag, "级才会", false], [spiny, "级才会", true], [old, "生来即会", false]]:
		farm.show_menu("codex")
		farm._book_open_detail(pair[0])
		var own = farm.modal.find_child("codex_unique", true, false)
		var gift = farm.modal.find_child("codex_trait", true, false)
		var own_text: String = str(own.get_child(own.get_child_count() - 1).text) if own != null else ""
		check((own != null) == (pair[1] != "") and (pair[1] == "" or own_text.contains(pair[1])) and (gift != null) == pair[2], "codex page of %s: own move %s, trait %s" % [Life.metadata(pair[0]).name, own_text, gift != null])
	farm._close_modal()
	farm._sync_view()


## 捉虫近景里虫画多大（2026-11-11）：按整只外框定（共用规则 insect_fit.gd）。原来只按身体长，盲蛛腿特别长，整只有三百多像素、
## 伸出去半个画面；翻开的泥地大约 190 像素宽，现在每种虫整只都不超过 120 像素。
func _check_closeup_size(farm) -> void:
	var Fit = preload("res://ui/components/insect_fit.gd")
	var stones: Array = farm.state.get("stones", [])
	check(not stones.is_empty(), "a stone to look under")
	if stones.is_empty(): return
	farm.investigate("stone", str(stones[0].id))
	var view = farm.investigate_view
	var too_big := []
	for id in farm.session.InsectLife.species():
		view.insect_name = str(farm.session.InsectLife.metadata(id).name)
		if not view._rig_ready(): too_big.append(view.insect_name + "（没有骨架）"); continue
		var whole: float = view._bug_scale() * Fit.longest(view.bug_rig)
		if whole > 120.0 or whole < 20.0: too_big.append("%s %d" % [view.insect_name, int(whole)])
	check(too_big.is_empty(), "every insect fits the uncovered patch in the close-up: " + str(too_big))
	view.insect_name = "盲蛛"
	check(view._rig_ready() and 43.0 / view.bug_rig.body_length() * Fit.longest(view.bug_rig) > 250.0, "sized by body length alone the harvestman would sprawl over 250 px")
	view.queue_free()
	farm.session.investigation_cancel()


func key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	return event


func new_farm(tag: String):
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/notebook_%s_%d/" % [tag, OS.get_process_id()]
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	return farm


func button(farm, prefix: String) -> Button:
	if not is_instance_valid(farm.modal_body): return null
	for child in farm.modal_body.get_children():
		if child is Button and str(child.text).begins_with(prefix): return child
	# 确认窗口的“确认”和“取消”并排在正文下面（2026-11-15）
	if prefix == "": return null
	for child in farm.modal.find_children("*", "Button", true, false):
		if str(child.text).begins_with(prefix): return child
	return null


func give(farm, items: Array) -> void:
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	for pair in items: doc.state.slots.append({"id": pair[0], "quantity": pair[1], "quality": 0})
	var ledger = farm.session._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok, "fixture items")
	farm.session.ledger = ledger
	farm._sync_view()


func goto(farm, area: String, pos: Vector2) -> void:
	farm.session._area = area
	farm.session.set_player_position(pos)
	farm._apply_area()
	farm.player.position = farm.session.player_position
	farm._sync_view()


func finish_story(farm) -> void:
	var guard := 0
	while is_instance_valid(farm.story_view) and not farm.story_view.is_queued_for_deletion() and guard < 300:
		if farm.story_view.waiting_choice: farm.story_view.choose(0)
		else: farm.story_view.advance()
		guard += 1
	farm._close_modal()


func sleep(farm) -> void:
	goto(farm, "farm", Map.SPAWN)
	check(farm._command("sleep").get("ok", false), "sleep settles the day")
	farm._close_modal()
	finish_story(farm)


func test_notebook_data() -> void:
	check(Notebook.ids() == ["bag", "notes", "handbook", "skills", "social", "codex", "craft", "collection", "achievements", "calendar", "map", "settings", "exit"], "手账十四页顺序完整：背包、装扮在前，退出在末尾；爷爷笔记仍收在图鉴文书中")
	for id in Notebook.MAP_LAYOUT:
		check(World.AREAS.has(id) and not World.AREAS[id].get("interior", false) and Notebook.MAP_SHORT.has(id), "map page area %s is an outdoor map with a short name" % id)
	var outdoor = World.AREAS.keys().filter(func(a): return not World.AREAS[a].get("interior", false) and TileMaps.has(a))
	check(outdoor.all(func(a): return Notebook.MAP_LAYOUT.has(a)), "every outdoor map is on the map page: %s" % str(outdoor.filter(func(a): return not Notebook.MAP_LAYOUT.has(a))))
	var all := []
	for group in Notebook.recipe_groups(): all.append_array(group[1])
	check(all.has(preload("res://runtime/game_config.gd").item_id_by_name("草木灰")) and all.has("insect_honey") and all.has("chest") and not all.has("fusion_table"), "craft page: fertilizers, small items, devices; the fusion table stays at the shrine")
	check(Notebook.outdoor_of("farm") == "farm" and Notebook.MAP_LAYOUT.has(Notebook.outdoor_of("room_grocery")), "a room counts as the map its door is on")
	# 图鉴时段：夜虫资料写到 26 点，显示成“次日 2 点”而不是“26:00”（2026-11-11 虫子检查）。
	check(Notebook._windows([[1140, 1560]]) == "19:00～次日2:00", "a night window past midnight reads as the next day: %s" % Notebook._windows([[1140, 1560]]))
	check(Notebook._windows([[360, 1440]]) == "6:00～24:00" and Notebook._windows([[0, 1440]]) == "全天" and Notebook._windows([[240, 420], [1020, 1200]]) == "4:00～7:00、17:00～20:00", "ordinary windows unchanged")


## 2026-11-11 界面重设计：村民名册点进详情、返回；手账键在详情页先回列表；左右键切页签；“减少动态效果”开关。
func test_redesign() -> void:
	var farm = await new_farm("redesign")
	farm.start_new_game()
	farm._close_modal()
	farm.show_menu("social")
	var people: Array = farm.state.get("characters", [])
	check(farm.modal.find_child("person_*", true, false) != null and farm.modal.find_child("person_*", true, false).disabled, "roster: people not met yet are silhouettes that cannot be opened")
	# 只改界面视图：装作见过第一个人、有 3 心
	people[0]["met"] = true
	farm.state.social[people[0].id] = {"stars": 3}
	farm.show_menu("social")
	var card = farm.modal.find_child("person_" + str(people[0].id).trim_prefix("npc."), true, false)
	check(card != null and not card.disabled and farm.modal.find_child("social_summary", true, false) != null, "roster: a met villager gets a portrait card")
	card.pressed.emit()
	check(farm.book_detail == str(people[0].id) and farm.modal.find_child("book_back", true, false) != null and farm.modal.find_child("person_likes", true, false) != null and farm.modal.find_child("person_dislikes", true, false) != null, "detail page: back button, likes and dislikes rows")
	check(farm.modal.find_child("person_likes", true, false).get_child_count() == 5 and Notebook.known_tastes(farm, str(people[0].id)).likes.is_empty(), "likes not found out yet are question marks")
	# 送礼记录接进来以后：知道喜欢什么就显示出来
	farm.state.social[people[0].id]["gifts"] = [{"item_id": "turnip", "tier": "love"}, {"item_id": "stone", "tier": "hate"}]
	check(Notebook.known_tastes(farm, str(people[0].id)).likes == ["turnip"] and Notebook.known_tastes(farm, str(people[0].id)).dislikes == ["stone"], "known tastes read the gift records")
	# 2026-11-12 主管定：读会话的送礼记录 gift_log（物品 → 第一次送的日子，档位按村民现在的喜好算）
	farm.state.social[people[0].id]["gifts"] = []
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.domains.game["gift_log"] = {str(people[0].id): {"stone": 1}}
	var ledger = farm.session._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok, "gift log fixture")
	farm.session.ledger = ledger
	farm._sync_view()
	for p in farm.state.characters:  # 视图重算后“见过”要再装一次（没见过的人点不进详情）
		if str(p.id) == str(people[0].id): p["met"] = true
	var told: Dictionary = Notebook.known_tastes(farm, str(people[0].id))
	check(told.given == ["stone"] and str(told.notes.get("stone", "")).contains("春 1 日"), "the detail page reads the session gift log: " + str(told))
	farm._book_open_detail(str(people[0].id))
	var given_row = farm.modal.find_child("person_given", true, false)
	check(given_row != null and given_row.get_child_count() == 1 and str(given_row.get_child(0).tooltip_text).begins_with(farm._item_name("stone")), "given gifts show as icons with name, tier and date")
	farm._unhandled_input(key(KEY_ESCAPE))
	check(farm.modal_kind == "book" and farm.book_detail == "" and farm.book_page == "social", "the notebook key goes back to the list first")
	farm._unhandled_input(key(KEY_D))
	check(farm.book_page == "codex", "right key turns to the next index tab")
	farm._unhandled_input(key(KEY_A))
	check(farm.book_page == "social", "left key turns back")
	farm._unhandled_input(key(KEY_ESCAPE))
	check(not is_instance_valid(farm.modal), "from the list the notebook key closes the notebook")
	# 减少动态效果
	farm.toggle_option("reduce_motion")
	check(preload("res://ui/components/ui_motion.gd").reduced and farm.settings.get_value("reduce_motion"), "reduce motion switches the animations off")
	farm.toggle_option("reduce_motion")
	check(not preload("res://ui/components/ui_motion.gd").reduced, "and back on")
	farm._close_modal()
	farm.queue_free()
	await process_frame


## 图鉴所有面上的标本卡：[总张数, 能点开的张数]。
func codex_cards(farm) -> Array:
	var total := 0
	var open := 0
	for spread in 30:
		farm.book_spread = spread
		Notebook.open(farm, "codex")
		if int(farm.book_spread) != spread: break
		for side in [farm.book_left, farm.modal_body]:
			for grid in side.find_children("codex_grid_*", "GridContainer", true, false):
				total += grid.get_child_count()
				open += grid.get_children().filter(func(c): return not c.disabled).size()
	farm.book_spread = 0
	Notebook.open(farm, "codex")
	return [total, open]


func test_notebook_pages() -> void:
	var farm = await new_farm("pages")
	farm.start_new_game()
	farm._close_modal()
	farm._unhandled_input(key(KEY_ESCAPE))
	check(farm.modal_kind == "book" and farm.book_page == "bag", "Esc opens the notebook at the bag page")
	check(button(farm, "选择肥料") != null and button(farm, "保存") == null, "bag page: seeds and fertilizer on the right, no mid-day save")
	farm._unhandled_input(key(KEY_BRACKETRIGHT))
	check(farm.book_page == "notes", "] 从背包翻到随手记（装扮页已删）")
	farm._unhandled_input(key(KEY_BRACKETLEFT))
	farm._unhandled_input(key(KEY_BRACKETLEFT))
	check(farm.book_page == "exit", "[ wraps around to the last page")
	for page in Notebook.ids():
		farm.show_menu(page)
		check(farm.modal_kind == "book" and farm.book_page == page and farm.modal_body.get_parent() is ScrollContainer, "page %s opens" % page)
	var before = farm.session.ledger.to_json()
	farm._process(600.0)
	check(farm.session.ledger.to_json() == before, "time stands still while the notebook is open")
	farm._unhandled_input(key(KEY_ESCAPE))
	check(not is_instance_valid(farm.modal), "Esc closes the notebook")
	farm._unhandled_input(key(KEY_E))
	check(farm.modal_kind == "book", "E opens the notebook menu like Esc (Stardew keys)")
	farm._close_modal()
	# 时间流速只留标准：现实 1.5 秒走游戏 1 分钟（关掉手账后的第一帧不走时间，先空走一帧）
	farm._process(0.01)
	var minute := int(farm.session.view().minute)
	farm._process(60.0)
	check(absi(int(farm.session.view().minute) - minute - 40) <= 10, "time runs 1.5 s per game minute")
	check(not "time_speed" in farm, "the slow/fast time setting is gone")
	# 图鉴（2026-11-11 界面重设计）：标本卡片分面翻，一面左右各 12 张；没记下的是全黑剪影、点不了
	farm.show_menu("codex")
	var fish_cards := codex_cards(farm)
	check(fish_cards[0] == farm.session.FarmFishing.MAP_IDS.size() and fish_cards[1] == 0, "fish codex lists every fish, all black before any catch (%s)" % str(fish_cards))
	farm._book_codex_kind("insect")
	check(codex_cards(farm)[0] == farm.session.InsectLife.species().size(), "insect codex lists every insect")
	check(farm.modal.find_child("pager_next", true, false) != null and farm.modal.find_child("tab_codex", true, false).disabled, "codex pages turn with the pager; its index tab is the current one")
	_check_insect_badges(farm)
	_check_own_kit(farm)
	_check_closeup_size(farm)
	# 日历：真的节日（春 8 日马戏团），不是旧的花舞节
	var marks = Notebook.day_marks(farm, 1)
	check(marks.has(8) and " ".join(marks[8]).contains("马戏团"), "calendar marks the spring circus on day 8")
	check(not " ".join(marks.values().map(func(v): return " ".join(v))).contains("花舞节"), "old festivals are gone from the calendar")
	# 地图：22 张图，农场是“你在这里”
	farm.show_menu("map")
	var board = farm.book_left.get_child(0)
	check(board.get_child_count() == Notebook.MAP_LAYOUT.size() and farm.book_pick == "farm" and button(farm, "") == null, "map page: every map, the farm picked")
	# 制作：站在家门口、材料够才能做；不在家只能查
	give(farm, [["wood", 3]])
	goto(farm, "farm", Map.SPAWN)
	farm.show_menu("craft")  # 2026-11-11 去掉家门口菜单，直接翻手账制作页
	check(farm.modal_kind == "book" and farm.book_page == "craft" and farm.book_pick == farm.session.Config.item_id_by_name("草木灰"), "craft page opens on the first fertilizer (wood ash)")
	var make = button(farm, "制作")
	check(make != null and not make.disabled, "at the door with materials the make button works")
	if make != null: make.pressed.emit()
	check(farm._quantity(farm.session.Config.item_id_by_name("草木灰")) >= 5 and farm.message.contains("草木灰") and farm.book_page == "craft", "fertilizer made from the notebook")
	goto(farm, "shop_street", Vector2(400, 400))
	farm._book_pick("craft", "chest")
	make = button(farm, "制作")
	check(make != null and make.disabled, "away from home a recipe can only be read")
	# 设置：断肢体液、全屏，存在存档旁边的 settings.cfg
	farm.show_menu("settings")
	farm._toggle_gore()
	var cfg := ConfigFile.new()
	check(not farm.show_gore and cfg.load(farm.save_root + "settings.cfg") == OK and cfg.get_value("battle", "gore") == false and farm.book_page == "settings", "gore toggle is saved beside the saves")
	farm._toggle_fullscreen()
	cfg.load(farm.save_root + "settings.cfg")
	check(farm.fullscreen and cfg.get_value("display", "fullscreen") == true, "the fullscreen choice is saved")
	farm._toggle_fullscreen()
	farm._toggle_gore()
	# 退出：回到标题画面要先确认
	farm.show_menu("exit")
	button(farm, "回到标题画面").pressed.emit()
	check(farm.modal_kind == "confirm", "back to the title asks first")
	farm._cancel_modal()
	check(farm.started and farm.book_page == "exit", "cancel keeps playing")
	button(farm, "回到标题画面").pressed.emit()
	button(farm, "确认").pressed.emit()
	check(not farm.started and farm.modal_kind == "start", "back on the title screen")
	farm.queue_free()
	await process_frame


func test_save_files() -> void:
	var farm = await new_farm("saves")
	check(farm.modal_kind == "start" and farm._save_list().is_empty(), "a fresh folder starts on the title with no saves")
	# 照星露谷先选存档、再新建人物（2026-11-09）：起名字（必填）、选男主角或女主角、农场名（选填，不填叫清透农场）
	# 2026-11-12 标题菜单改成浮在风景上的和纸书签（按名字找）：没有存档时只有“新的物语”“合上手账”，右上角设置、语言
	check(farm.modal.find_child("title_new", true, false) != null and farm.modal.find_child("title_quit", true, false) != null and farm.modal.find_child("title_load", true, false) == null, "标题：没有存档时是新的物语、合上手账")
	check(farm.modal.find_child("title_settings", true, false) != null and (farm.modal.find_child("title_language", true, false) != null) == farm.LANGUAGE_PICKER, "标题右上角有设置按钮，语言按钮翻完前藏着（UI-03）")
	farm.show_title_languages()
	check(farm.modal.find_child("lang_en", true, false) != null and farm.modal.find_child("lang_ko", true, false).disabled, "语言卡：有的语言能点，没有的灰着标待定")
	farm._title_pick_language("en")
	check(farm.modal.find_child("title_new", true, false).label == "New Story", "切成英文后书签字跟着换")
	farm._title_pick_language("zh")
	farm.show_title_settings()
	check(farm.modal_kind == "book" and farm.book_page == "settings", "开局前从标题打开设置页")
	farm._close_modal()
	await process_frame
	check(farm.modal_kind == "start", "合上设置回到标题")
	farm.show_load_menu()
	check(farm.modal_kind == "load" and farm.modal.find_child("save_new", true, false) != null, "读档页最后一张卡是“新的物语”（＋）")
	farm.request_new_game()
	check(farm.modal_kind == "hero" and not farm.started, "新建人物先进选人物页（左男右女，2026-11-12），不直接开局")
	var female_button = farm.modal.find_child("gender_female", true, false)
	check(female_button != null and not female_button.disabled, "女主角能选（图已画好）")
	preload("res://ui/clear_farm/start_book.gd")._pick_hero(farm, "female")
	check(farm.create_gender == "female" and farm.modal_kind == "hero" and female_button.button_pressed, "点一下女主角：选中、还在选人物页")
	preload("res://ui/clear_farm/start_book.gd")._pick_hero(farm, "female")
	check(farm.modal_kind == "create" and farm.modal.find_child("create_skip_opening", true, false) != null, "再点一下（或点下一步）翻到创建人物页，有“跳过开场动画”勾选框")
	farm._confirm_create()
	check(farm.modal_kind == "create" and not farm.started and farm.create_hint.text == "总得先起个名字。", "没起名字不能开始")
	farm.create_name_edit.text = "小满"
	farm._pick_gender("female")
	farm._confirm_create()
	check(farm.started and farm.current_save == farm.save_root + "farm_1.json" and farm.session.autosave_path == farm.current_save, "起好名字开局，存进 farm_1.json")
	check(farm.session.profile() == {"name": "小满", "gender": "female", "farm": ""}, "名字、女主角、没填农场名存成默认（空，显示时按语言翻，主管 2026-11-10）：%s" % str(farm.session.profile()))
	check(str(farm.player.hero.walk.body.resource_path).contains("protagonist_female"), "地图上换成女主角")
	check(HeartEvents.text("{玩家名}来到{农场名}") == "小满来到流萤农场", "剧情里用起的名字和农场名")
	for language in ["en", "ja"]:
		LocText.set_language(language)
		check(farm.session.profile().farm == "" and HeartEvents.text("{农场名}") == LocText.t("ui.create.farm_default"), "默认农场名只在显示时按当前语言翻译：" + language)
	LocText.set_language("zh")
	# 开场重做（main cf3a6a81）：无界面运行不演村子那段，直接记开场看过、在家里床边醒来
	check(farm.started and farm.session._area == "home", "开局后在家里醒来（无界面不演开场村子那段）")
	finish_story(farm)
	check(not FileAccess.file_exists(farm.current_save), "nothing is written before the first sleep")
	var first_id = farm.state.save_id
	sleep(farm)
	check(FileAccess.file_exists(farm.save_root + "farm_1.json"), "sleeping writes the save")
	farm._return_to_title()
	farm.request_new_game()
	farm._pick_gender("male")
	farm.show_create_character()
	farm.create_name_edit.text = "阿树"
	farm.create_farm_edit.text = "小溪农场"
	farm._confirm_create()
	finish_story(farm)
	check(farm.current_save == farm.save_root + "farm_2.json" and farm.state.save_id != first_id, "a second new game gets its own file")
	check(farm.session.profile() == {"name": "阿树", "gender": "male", "farm": "小溪农场"} and not str(farm.player.hero.walk.body.resource_path).contains("female"), "第二个人物：男主角、自己起的农场名")
	sleep(farm)
	# 以前存档位的档也列出来
	DirAccess.copy_absolute(ProjectSettings.globalize_path(farm.save_root + "farm_1.json"), ProjectSettings.globalize_path(farm.save_root + "manual_2.json"))
	var list: Array = farm._save_list()
	var date := LocText.t("ui.date.season_day", {"season": LocText.t("ui.season.spring"), "day": 2})
	var dated := LocText.t("ui.save.summary_line", {"year": 1, "date": date, "money": "*", "when": "*"})
	check(list.size() == 3 and list.all(func(e): return str(e.summary).match("*" + dated) and date in str(e.summary)), "three saves listed with their dates: %s" % str(list.map(func(e): return e.summary)))
	var summaries := {}
	for save in list:
		summaries[str(save.path).get_file()] = str(save.summary)
	var profiles := {"farm_1.json": ["小满", "female", LocText.t("ui.create.farm_default")], "farm_2.json": ["阿树", "male", "小溪农场"]}
	for file in profiles:
		var profile: Array = profiles[file]
		var gender := LocText.t("ui.save.gender." + str(profile[1]))
		var who := LocText.t("ui.save.who", {"name": profile[0], "gender": gender})
		var summary: String = summaries.get(file, "")
		check(who in summary and profile[0] in summary and gender in summary and profile[2] in summary, "存档摘要写人物名字、男女、农场名：" + str(file))
	farm._return_to_title()
	var first_mark = farm.modal.find_child("title_load", true, false)
	check(first_mark != null and first_mark.position.x < farm.modal.find_child("title_new", true, false).position.x, "有存档时“续写物语”排第一")
	check(is_instance_valid(farm.title_view) and not farm.hud.visible, "标题画面垫上背景、收起游戏界面（2026-11-09）")
	farm.show_load_menu()
	check(farm.modal_kind == "load" and farm.modal_body.get_child_count() == 4 and farm.modal.find_child("save_continue", true, false) != null, "读档页：三张存档卡加一张“＋”，右页有继续")
	farm.request_load(farm.save_root + "farm_1.json")
	check(farm.started and farm.state.save_id == first_id and farm.current_save == farm.save_root + "farm_1.json" and farm.session.autosave_path == farm.current_save, "loading from the title needs no confirmation and keeps saving to that file")
	check(str(farm.player.hero.walk.body.resource_path).contains("protagonist_female") and HeartEvents.text("{玩家名}") == "小满", "读档换回这局的女主角和名字")
	check(farm.session._valid_profile({"name": "小满", "gender": "female", "farm": "清透农场"}) and not farm.session._valid_profile({"name": "一二三四五六七八九", "gender": "female", "farm": ""}) and not farm.session._valid_profile({"name": "小满", "gender": "x", "farm": ""}), "存档里的人物资料要合规（名字最多 8 个字，性别只有男女）")
	check(farm.title_view == null and farm.hud.visible, "读档后撤掉标题背景、放回游戏界面")
	farm.request_load(farm.save_root + "farm_2.json")
	check(farm.modal_kind == "confirm", "loading in the middle of a game asks first")
	farm._cancel_modal()
	check(farm.state.save_id == first_id, "cancel keeps the current game")
	farm._return_to_title()
	farm.request_delete_save(farm.save_root + "manual_2.json")
	check(farm.modal_kind == "confirm", "deleting asks first")
	farm._cancel_modal()
	check(FileAccess.file_exists(farm.save_root + "manual_2.json") and farm.modal_kind == "load", "cancel keeps the save")
	farm._delete_save(farm.save_root + "manual_2.json")
	check(not FileAccess.file_exists(farm.save_root + "manual_2.json") and farm._save_list().size() == 2, "the deleted save is gone")
	farm.queue_free()
	await process_frame


## 虫子详情面板（2026-11-12，给虫子会话的箱子内部场景调）：盖在箱子场景上不占 modal；左页名字、好感、伤、住得合不合适，
## 右页六项数值、喂食、招式、操作；搬家只列同组有空位的箱子；取消键只关面板、关了回调 on_close(changed)；场景关了面板跟着关不回调。
## 翻箱组件 PagerDots：箭头、圆点、到头不动、只有一个时隐藏。用视图层假数据（新虫箱字段在虫子会话分支，合并后联调）。
func test_insect_detail() -> void:
	var farm = await new_farm("insect_detail")
	farm.start_new_game()
	farm._close_modal()
	farm.state["insects"] = [{"id": "bug:d1", "name": "独角仙", "species": "", "level": 4, "xp": 150, "affection": 46, "length": 512,
		"stats": {"血量": 96.0, "攻击": 31.0, "防御": 27.0, "耐久": 22.0, "速度": 14.0, "敏捷": 12.0}, "growth": {"血量": 6, "攻击": 3}, "fed": {},
		"nourish": {"攻击": 4}, "feeds": 6, "fed_today": true, "skill_names": ["剧毒针", "硬化", "缩壳"], "learn": 0, "passive_name": "夜行", "passive_text": "",
		"training": {"assault": 3}, "injuries": {"legs": ["L1"]}, "in_bag": false, "adult": true, "box_id": "home:1,1", "box_fit": false}]
	farm.state["insect_foods"] = []
	farm.state["insect_boxes"] = [{"id": "home:1,1", "name": "朽木箱", "group": "home", "capacity": 4, "insect_ids": ["bug:d1"]},
		{"id": "home:3,1", "name": "竹笼", "group": "home", "capacity": 4, "insect_ids": []},
		{"id": "home:5,1", "name": "满的", "group": "home", "capacity": 1, "insect_ids": ["bug:x"]},
		{"id": "farm:9", "name": "别处", "group": "farm", "capacity": 4, "insect_ids": []}]
	farm.state["insect_cage"] = {"capacity": 8, "count": 8}
	var holder := Control.new()
	holder.name = "BoxScene"
	farm.canvas.add_child(holder)
	farm.modal = holder
	farm.modal_kind = "insect_box_scene"
	var closed := []
	farm.show_insect_detail("bug:d1", func(changed): closed.append(changed))
	var layer: Control = farm.insect_detail
	check(is_instance_valid(layer) and farm.modal == holder, "详情面板单独一层，箱子场景还开着")
	for part in ["detail_name", "detail_affection", "detail_xp", "detail_injury", "detail_box_fit", "detail_stats", "detail_feed", "detail_skills", "detail_actions", "DetailStage"]:
		check(layer.find_child(part, true, false) != null, "详情面板有 %s" % part)
	var poison: Label = layer.find_child("skill_剧毒针", true, false).find_child("SkillEffect", true, false)
	check(poison != null and "威力 60" in poison.text and "毒素 8" in poison.text and "防御" in poison.text, "详情显示实战威力、中毒和减防")
	var skills = preload("res://runtime/battle_skills.gd")
	var life = preload("res://runtime/game_insect_life.gd")
	var battle_text = preload("res://ui/battle/battle_text.gd")
	var missing_effects := []
	for skill in skills.SKILLS.keys() + life.SKILLS.keys():
		var effect: String = battle_text.skill_effect(skill)
		if effect.is_empty() or "【battle.effect." in effect: missing_effects.append(skill)
	check(missing_effects.is_empty(), "新招和旧招都有可读效果：" + str(missing_effects))
	var stage = layer.find_child("DetailStage", true, false)
	check(stage.rig != null, "喂食动作使用正式虫骨架")
	if stage.rig != null:
		var old_reduced: bool = farm.UiMotion.reduced
		farm.UiMotion.reduced = false
		stage._process(0.0)
		var idle_head: float = stage.rig.head.position.y
		stage.feed_fly(null, Vector2.ZERO)
		stage._process(0.1)
		check(stage.rig.head.position.y < idle_head - 4.0, "喂食接上共用进食动作，虫头探向食物")
		farm.UiMotion.reduced = true
		stage._process(0.0)
		check(stage.rig.head.position.y > idle_head - 4.0, "减少动态时不播进食动作")
		farm.UiMotion.reduced = old_reduced
	for stat in ["hp", "attack", "defense", "endurance", "speed", "agility"]:
		check(farm.UiSkin.tex("ur_stat_" + stat) != null, "虫详情属性图已导入：" + stat)
	check(layer.find_child("stat_attack", true, false) != null and layer.find_child("stat_agility", true, false) != null, "六项数值条齐")
	check((layer.find_child("detail_feeds", true, false) as Control).get_child_count() == 30, "一生 30 次喂食小格")
	check(layer.find_child("detail_box_fit", true, false).get_child(1).text == LocText.t("ui.insect_detail.box_unfit"), "住得不合适写出来")
	check((layer.find_child("detail_cage", true, false) as Button).disabled, "笼子满了不能装回")
	check(layer.find_child("detail_bag", true, false) == null, "没有虫包时不出虫包按钮")
	var moving: Array = InsectDetailPanel._neighbours(farm, "home:1,1").map(func(b): return str(b.id))
	check(moving == ["home:3,1"], "搬家只列同组有空位的箱子：%s" % [moving])
	InsectDetailPanel._move_menu(farm, "bug:d1", "home:1,1")
	check(layer.find_child("move_home_3_1", true, false) != null, "点搬家列出同组的箱子")
	InsectDetailPanel._ask_release(farm, "bug:d1")
	check(layer.has_node("ReleaseConfirm"), "放走先确认")
	farm._cancel_modal()
	await process_frame
	check(not is_instance_valid(farm.insect_detail) and is_instance_valid(holder) and farm.modal == holder, "取消键只关面板，箱子场景还在")
	check(closed == [false], "关了回调 on_close，没做事 changed 为假：%s" % [closed])
	farm.show_insect_detail("bug:d1", func(changed): closed.append(changed))
	farm.show_insect_detail("bug:none")
	check(not is_instance_valid(farm.insect_detail), "找不到的虫不开面板")
	farm.show_insect_detail("bug:d1", func(changed): closed.append(changed))
	farm._close_modal()
	await process_frame
	check(not is_instance_valid(farm.insect_detail) and closed.size() == 1, "场景关了面板跟着关，不再回调")
	var pager := PagerDots.new()
	root.add_child(pager)
	var went := []
	pager.page_changed.connect(func(i): went.append(i))
	pager.set_pages(1, 0)
	check(not pager.visible, "只有一个箱子时不显示翻页")
	pager.set_pages(3, 0)
	check(pager.visible and not pager.step(-1) and pager.step(1) and pager.go(2) and not pager.step(1), "翻页到头不动")
	check(went == [1, 2] and pager.get_node("dots").get_child_count() == 3, "翻到第几个就发第几个：%s" % [went])
	pager.queue_free()
	farm.queue_free()
	await process_frame


## 2026-11-12 用户三条：图鉴左页只放大图（用 512 像素图鉴图、显示不超过原图），文字全在右页；背包页快捷栏单独放在格子下面、能拖；
## 描边只描右键真能做的东西（没网时捕虫点不算、钓鱼这类没有单独物件的动作不描）。
func test_codex_bag_outline() -> void:
	var farm = await new_farm("codex_bag")
	farm.start_new_game()
	farm._close_modal()
	var bug := ""
	for id in farm.session.InsectLife.species().keys():
		if str(farm.session.InsectLife.metadata(str(id)).get("name", "")) == "水黾": bug = str(id)
	var tex: Texture2D = Notebook.species_icon(farm, "insect", bug, "水黾")
	check(tex != null and tex.get_width() >= 512, "图鉴用 512 像素的图鉴图，不拿图标放大：%s" % (tex.get_width() if tex != null else 0))
	farm.state.progression["catalog"] = [{"id": bug, "name": "水黾", "category": "insect", "count": 2, "best_size": 150}]
	farm.show_menu("codex")
	farm._book_codex_kind("insect")
	farm._book_open_detail(bug)
	await process_frame
	await process_frame
	var pic = farm.book_left.find_child("specimen_picture", true, false)
	check(pic != null and farm.modal_body.find_child("CodexHead", true, false) != null and farm.book_left.find_child("CodexHead", true, false) == null, "大图在左页，名字编号在右页")
	check(farm.book_left.find_children("*", "Label", true, false).filter(func(l): return l.text.contains("只")).is_empty(), "左页没有捉到几只这些字")
	if pic != null: check(pic.size.x > 120.0, "大图占满左页：%s" % pic.size)
	farm._close_modal()
	# 背包：快捷栏那一行单独在下面
	farm.hotbar_row = 0
	farm.show_menu("bag")
	await process_frame
	var strip = farm.book_left.find_child("bag_hotbar", true, false)
	var grid = farm.book_left.find_child("bag_grid", true, false)
	check(strip != null and strip.find_child("slot_0", true, false) != null and strip.find_child("slot_11", true, false) != null, "快捷栏 1～12 格单独一条")
	check(grid != null and grid.find_child("slot_0", true, false) == null and grid.find_child("slot_12", true, false) != null, "格子区不再重复快捷栏那一行")
	var slots: Array = farm.state.bag.slots
	var first := -1
	for i in slots.size():
		if slots[i] != null and first < 0: first = i
	var empty := slots.find(null)
	var moving := str(slots[first].id)
	var drop_probe := Button.new()  # 用完要释放，否则退出时报 2 个 CanvasItem 泄漏
	check(Notebook._drop_ok(Vector2.ZERO, {"bag_slot": first}, drop_probe) and not Notebook._drop_ok(Vector2.ZERO, {"x": 1}, drop_probe), "只接背包格子拖来的")
	drop_probe.free()
	Notebook._drop_on(Vector2.ZERO, {"bag_slot": first}, farm, empty)
	check(farm.state.bag.slots[empty] != null and str(farm.state.bag.slots[empty].id) == moving and farm.state.bag.slots[first] == null, "拖过去放下就换位置")
	Notebook._drop_on(Vector2.ZERO, {"bag_slot": empty}, farm, empty)
	check(str(farm.state.bag.slots[empty].id) == moving, "放回自己那格不动")
	farm._close_modal()
	# 描边：没网时捕虫点不算能做；钓鱼不描
	var bug_point := ""
	for point in farm.state.get("capture_points", []):
		if point.get("available", false) and bug_point == "": bug_point = str(point.id)
	if bug_point != "":
		check(farm._quantity("net") > 0 or not farm._capture_ready(bug_point), "没网时捕虫点不算能做（不描边、不换光标）")
	check(farm._outline_node({"act": "fish"}) == null and farm._outline_node({"act": "enter"}) == null, "钓鱼、进屋这类没有单独一件的动作不描")
	farm.queue_free()
	await process_frame


## 开场片尾标题卡（2026-11-12 和主线会话对好的接口 farm.play_title_card）：放的时候收起游戏界面、标题字是《流萤村物语》、没有菜单；
## 按键提前结束，淡出后收掉、恢复游戏界面、调 on_done 一次。
func test_title_card() -> void:
	var farm = await new_farm("title_card")
	farm.start_new_game()
	farm._close_modal()
	var done := []
	farm.play_title_card(func(): done.append(true), 3.0)
	var card = farm.title_card
	check(is_instance_valid(card) and not farm.hud.visible and not is_instance_valid(farm.modal), "标题卡放的时候收起游戏界面、不出菜单")
	check(card.title_label.text == LocText.t("ui.title.name") and LocText.t("ui.title.name") == "流萤村物语", "标题字是《流萤村物语》")
	card._process(0.5)
	check(done.is_empty(), "没到时间不结束")
	card.end_card()
	for i in 4: card._process(0.3)
	await process_frame
	check(done.size() == 1 and not is_instance_valid(farm.title_card) and farm.hud.visible, "提前结束：淡出后收掉、恢复游戏界面、on_done 调一次")
	farm.play_title_card(func(): done.append(true), 1.5)
	for i in 12: farm.title_card._process(0.25) if is_instance_valid(farm.title_card) else null
	check(done.size() == 2, "停满时间自己结束")
	farm.queue_free()
	await process_frame


## 《流萤手记》（2026-11-12 主线会话转用户定）：第一晚开场翻开扉页（farm.open_journal_intro），按“开始记”或合上都调 on_done 一次；
## 爷爷的笔记、奶奶日记收在图鉴·文书·旧记（主管 2026-11-12），手记里不另开页签。
func test_journal() -> void:
	var farm = await new_farm("journal")
	farm.start_new_game()
	farm._close_modal()
	var done := []
	farm.open_journal_intro(func(): done.append(1))
	check(farm.modal_kind == "book" and farm.book_page == "flyleaf" and farm.modal.find_child("flyleaf_begin", true, false) != null and farm.modal.find_child("flyleaf_arrow", true, false) != null, "扉页翻开：整本可点翻过、右下角有翻页箭头（2026-11-16 去掉“开始记”按钮）")
	check(LocText.t("ui.journal.name") == "流萤手记" and Notebook.page_name("flyleaf") == "流萤手记", "手记叫《流萤手记》")
	farm._journal_intro_close()
	await process_frame
	check(done == [1] and not is_instance_valid(farm.modal), "按“开始记”合上并回调一次")
	farm.open_journal_intro(func(): done.append(2))
	farm._close_modal()
	await process_frame
	check(done == [1, 2], "直接合上也算看完")
	check(farm.modal == null or not is_instance_valid(farm.modal) or farm.modal.find_child("tab_grandpa", true, false) == null, "手记里没有“爷爷的笔记”页签（收在图鉴·文书·旧记）")
	farm._close_modal()
	farm.queue_free()
	await process_frame
