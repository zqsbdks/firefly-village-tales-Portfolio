extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 图鉴（2026-11-12 用户定，docs/gameplay/图鉴.md）：游戏里能拿到的各类东西都进图鉴，拿到过一次就点亮（读 acquisition_history，
## 读档后照样亮）；变体点亮基础物品；没拿到的是黑剪影、点不开；“文书”分信件、旧记两块，没拆的信、没得到的旧记不剧透；
## “收集”页不再另列清单，只写物产目录各类的完成度。
const CodexBook = preload("res://runtime/codex_book.gd")
const Cat = preload("res://runtime/item_catalog.gd")
const MainStory = preload("res://runtime/main_story.gd")
const Loc = preload("res://runtime/localization.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")


func _initialize() -> void: call_deferred("run_all")


func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_groups()
	test_lit_and_reload()
	await test_book_pages()
	print("Clear farm codex book: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func test_groups() -> void:
	var sizes := {}
	var seen := {}
	var overlap := false
	for g in CodexBook.GROUPS:
		var ids := CodexBook.entries(str(g[0]))
		sizes[g[0]] = ids.size()
		for id in ids:
			if seen.has(id): overlap = true
			seen[id] = true
	check(sizes == {"crop": 65, "flower": 20, "fruit": 20, "forage": 31, "mineral": 76, "relic": 40, "food": 100, "artisan": 48, "product": 10}, "codex groups hold the planned base items: " + str(sizes))
	check(not overlap, "no item sits in two groups")
	check(seen.keys().all(func(id): return Cat.key_of(str(id)) != ""), "only base items with an art key are listed")
	check(CodexBook.TABS.size() == 12 and CodexBook.TABS[0] == "fish" and CodexBook.TABS[-1] == "letters", "tabs: fish, insects, nine item groups, papers")
	# 变体点亮基础物品：变异作物、大号畜产品、按主料分的成品。
	var made := ""
	for rid in Cat.items():
		if Cat.product_of(str(rid)) != str(rid): made = str(rid); break
	var on := CodexBook.lit({"mutant_turnip": true, "large_egg": true, made: true})
	check(on.has("turnip") and on.has("egg") and on.has(Cat.product_of(made)) and not on.has("mutant_turnip"), "variants light their base entry (%s → %s)" % [made, Cat.product_of(made)])


func test_lit_and_reload() -> void:
	var s = new_session()
	check(not CodexBook.lit(s.codex_known_items()).has("diamond"), "a diamond is dark before it is ever held")
	fixture_resources(s, 500, [{"id": "diamond", "quantity": 1, "quality": 0}])
	home(s)
	run(s, "sleep")
	check(CodexBook.lit(s.codex_known_items()).has("diamond"), "holding a diamond once lights it")
	var path: String = temp_root + "/codex.json"
	check(s.save_game(path).ok, "save with a lit diamond")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok and CodexBook.lit(loaded.codex_known_items()).has("diamond"), "a loaded save keeps the diamond lit")
	var rows := CodexBook.progress(loaded.codex_known_items())
	var mineral: Dictionary = rows.filter(func(r): return r.kind == "mineral")[0]
	check(int(mineral.found) >= 1 and int(mineral.total) == 76, "the collection page counts it: %s" % str(mineral))


func test_book_pages() -> void:
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = FixedSession.new()
	farm.session.fixture_seed = "codex_book_ui"
	farm.session.quiet = true
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.save_root = temp_root + "/codex_ui/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	check(farm.start_new_game().get("ok", false), "new game on the screen")
	farm.story_check = false
	var s = farm.session
	fixture_resources(s, 500, [{"id": "diamond", "quantity": 1, "quality": 0}])
	for i in 3:
		home(s)
		run(s, "sleep")
	var letters: Array = s.letters_status().get("letters", [])
	check(letters.size() >= 2, "a few letters arrived")
	run(s, "letter_read", {"letter_id": str(letters[0].id)})
	farm._sync_view()
	farm.show_menu("codex")
	var tabs = farm.modal.find_child("codex_switch", true, false)
	check(tabs != null and tabs.get_child_count() == 12, "twelve codex tabs")
	# 2026-11-12 用户：分类是书页上沿探出来的图标索引贴，不写字，鼠标放上去才出名字；选中的那张高一截。
	var all_tabs: Array = tabs.get_children() if tabs != null else []
	check(all_tabs.all(func(b): return b is Button and str(b.text) == "" and b.icon != null), "every codex tab is an icon without words")
	var food_tab = tabs.get_node_or_null("codex_food") if tabs != null else null
	var tip = food_tab.get_node_or_null("tab_name") if food_tab != null else null
	check(tip != null and not tip.visible and str(tip.text) == "料理", "the tab's name stays hidden until hovered")
	if food_tab != null: food_tab.mouse_entered.emit()
	check(tip != null and tip.visible, "hovering a tab shows its name")
	var fish_tab = tabs.get_node_or_null("codex_fish") if tabs != null else null
	check(fish_tab != null and food_tab != null and fish_tab.size.y > food_tab.size.y, "the open group's tab stands taller")
	farm._book_codex_kind("mineral")
	var total := 0
	var open := 0
	for spread in 10:
		farm.book_spread = spread
		farm.show_menu("codex")
		if int(farm.book_spread) != spread: break
		for grid in farm.modal.find_children("codex_grid_*", "GridContainer", true, false):
			total += grid.get_child_count()
			open += grid.get_children().filter(func(c): return not c.disabled).size()
	check(total == 76 and open >= 1, "mineral pages: 76 cards, the diamond opens (%d open)" % open)
	farm.book_spread = 0
	farm._book_open_detail("diamond")
	var head = farm.modal.find_child("CodexHead", true, false)
	var picture := farm.book_left.find_child("specimen_picture", true, false) as TextureRect
	check(head != null and str(head.get_child(0).text) == "钻石" and picture != null, "the diamond page: big picture on the left, name on the right")
	check(picture != null and picture.texture != null and picture.texture.resource_path.ends_with("/gem_01_1_master.png"), "the diamond detail uses the master")
	var card := Notebook._item_card(farm, "diamond", 1, true)
	var icon := card.get_child(0) as TextureRect
	check(icon != null and icon.texture != null and icon.texture.resource_path.ends_with("/gem_01_1_icon.png"), "the diamond card still uses the inventory icon")
	card.free()
	var scallop := Cat.rid("scallop")
	var fallback := Notebook.item_picture(farm, scallop, "master")
	check(fallback != null and fallback == Notebook.item_picture(farm, scallop, "icon"), "an item without a master falls back to its inventory icon")
	var said: String = " ".join(farm.modal_body.find_children("*", "Label", true, false).map(func(l): return str(l.text)))
	check(said.contains("卖价 %d G" % int(Cat.item("diamond").price)), "the diamond page tells its sale price")
	# 图鉴解说（文本会话写，文本表 codex.json 的 codex.note.<出图编号>）：有就放右页最后，没有不显示。
	check(farm.modal.find_child("codex_note", true, false) == null or Loc.has("codex.note.gem_01_1"), "no note shows when the text table has none")
	Loc.load_tables()
	Loc._entries["codex.note.gem_01_1"] = {"zh": "测试用的随手记。"}
	farm._book_open_detail("diamond")
	var note = farm.modal.find_child("codex_note", true, false)
	check(note != null and str(note.text) == "测试用的随手记。", "a written note shows at the end of the right page")
	Loc.load_tables(true)
	var fish_key: String = Notebook.Cat_key(str(farm.session.FarmFishing.MAP_IDS[0]))
	var bug_id = farm.session.InsectLife.species().keys()[0]
	var bug_key: String = Notebook.insect_art_key(farm, str(bug_id))
	check(fish_key.begins_with("fish_") and bug_key.begins_with("insect_v3_"), "fish and insect pages find their art keys for notes (%s, %s)" % [fish_key, bug_key])
	farm._book_back()
	farm._book_codex_kind("letters")
	var list = farm.modal.find_child("papers_list", true, false)
	var rows: Array = list.get_children() if list != null else []
	var sealed: Array = rows.filter(func(r): return r is Button and r.disabled)
	check(rows.size() == letters.size() and sealed.size() == letters.size() - 1, "letters listed by date; unopened ones are sealed (%d rows, %d sealed)" % [rows.size(), sealed.size()])
	check(not sealed.any(func(r): return str(r.text).contains("《")), "a sealed letter shows no title")
	farm._book_paper_pick("letter:" + str(letters[0].id))
	var text = farm.modal.find_child("paper_text", true, false)
	check(text != null and str(text.text) == str(letters[0].get("body", "")), "an opened letter can be read again on the right page")
	farm._book_codex_docs("lore")
	list = farm.modal.find_child("papers_list", true, false)
	rows = list.get_children() if list != null else []
	# 旧记分小组（2026-11-12 祖父母线）：默认爷爷的笔记，按页号排，没拿到的写“缺页”；别的小组没得到的是空白纸页。
	var known_ids: Array = s.main_story_status().get("lore", []).map(func(r): return str(r.id))
	var pages: Array = MainStory.LORE.keys().filter(func(id): return str(id).begins_with("note.grandpa_"))
	var missing: Array = rows.filter(func(r): return r.disabled)
	check(farm.modal.find_child("lore_switch", true, false) != null and farm.modal.find_child("lore_switch", true, false).get_child_count() == 8, "旧记分八组（2026-11-13 加了爷爷的窍门），带图标页签")
	check(rows.size() == pages.size() and missing.size() == pages.filter(func(id): return not str(id) in known_ids).size() and missing.all(func(r): return str(r.text).contains("缺页")), "grandpa's notes by page; missing pages say so (%d rows)" % rows.size())
	farm._book_codex_lore("stone")
	list = farm.modal.find_child("papers_list", true, false)
	rows = list.get_children() if list != null else []
	var stones: Array = MainStory.LORE.keys().filter(func(id): return str(id).begins_with("stone.") or str(id).begins_with("clue."))
	check(rows.size() == stones.size() and rows.filter(func(r): return r.disabled).all(func(r): return str(r.text) == ""), "carvings and clues: blank pages give nothing away")
	farm.show_menu("collection")
	var line = farm.modal.find_child("collected_mineral", true, false)
	check(line != null and str(line.text).contains("/ 76") and farm.modal.find_child("collected_crop", true, false) != null, "the collection page shows the codex groups' progress")
	farm._book_codex_jump("food")
	check(str(farm.codex_kind) == "food" and str(farm.book_page) == "codex", "a collection line jumps to that codex group")
	farm.queue_free()
	await process_frame
