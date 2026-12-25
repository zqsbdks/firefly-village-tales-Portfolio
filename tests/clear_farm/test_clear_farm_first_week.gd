extends SceneTree
const StartKit = preload("res://tests/support/start_kit.gd")
## 首周引导（路线图 M1-10，2026-11-10）：从新档走首日（翻土、播种、浇水、出货、睡觉）和首周关键点（看信、手账、村民、委托），
## 每条便签只出一次、已经会的不出；遇到问题（背包满、工具不对、店主不在、季节不对）第一次多解释一句；
## 关掉就全部跳过、设置里能回看和重新显示；看过的记在 settings.cfg，开新档不重复教；键鼠、手柄提示都对。
const Map = preload("res://runtime/clear_farm_map.gd")
const Guide = preload("res://ui/clear_farm/guide.gd")

var checks := 0
var failures := 0
var root_dir := "user://clear_farm_v18/first_week_%d/" % OS.get_process_id()


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var farm = await new_farm()
	await test_first_day(farm)
	await test_first_week(farm)
	test_unlock_tips(farm)
	test_all_first_tutorials_once(farm)
	test_problems(farm)
	await test_skip_and_review(farm)
	farm.queue_free()
	await process_frame
	await test_new_save_does_not_repeat()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root_dir + "settings.cfg"))
	print("Clear farm first week: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func new_farm():
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = root_dir
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.start_new_game()
	_open_seed_bag(farm)
	farm._close_modal()
	return farm


## 2026-11-12 开局种子在家里床边的种子袋里（主线会话 d302a24a）：像玩家一样先进家打开种子袋、回到原处，再照首日便签往下测。
## 合并主线分支时，这里替代主线在 new_farm 里补的 StartKit.give_old。没有种子袋接口的版本什么也不做。
func _open_seed_bag(farm) -> void:
	var s = farm.session
	if not s.has_method("seed_bag_spot") or not bool(s.view().get("seed_bag", false)): return
	var area = s._area
	var pos: Vector2 = s.player_position
	s._area = "home"
	s.set_player_position(Vector2(s.seed_bag_spot()) * 16.0 + Vector2(8, 8))
	var r = s.command("seed_bag_open", {})
	check(r.get("ok", false), "开局先打开种子袋：%s" % r.get("error", ""))
	s._area = area
	s.player_position = pos
	farm._sync_view(true)


## 过一会儿再问一次该出哪条（先让正在显示的便签收起、隔开 12 秒）。
func next_tip(farm) -> String:
	farm._update_tip(30.0)
	farm.elapsed += 30.0
	farm._guide_tick()
	return farm.guide.current


func place(farm, tile: Vector2i) -> void:
	farm.player.position = Map.tile_center(tile - Vector2i(1, 0))
	farm.session.set_player_position(farm.player.position)
	farm.player.facing = Vector2.RIGHT
	farm.mouse_target = false


func give(farm, id: String, quantity: int) -> void:
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.slots.append({"id": id, "quantity": quantity, "quality": 0})
	var ledger = farm.session._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok, "夹具：放进 %s" % id)
	farm.session.ledger = ledger
	farm._sync_view()


func move_to(farm, pos: Vector2) -> void:
	farm.player.position = pos
	farm.session.set_player_position(pos)


func test_first_day(farm) -> void:
	var home: Vector2 = farm.player.position
	farm.state.weather = "sun"  # 只是视图：下雨天浇水便签不出，这里固定晴天
	check(int(farm.state.day) == 1 and next_tip(farm) == "day1_farm", "开局在农场：一条便签教完翻土、播种、浇水（2026-11-13 压短）")
	check(farm.tip_panel.visible and tip_words(farm).contains("左键 / C"), "便签按键鼠键位写：%s" % tip_words(farm))
	farm.binds.set_device("pad")
	farm._update_tip(0.1)
	check(tip_words(farm).contains("手柄 X"), "换成手柄后正在显示的便签写手柄键：%s" % tip_words(farm))
	farm.binds.set_device("keyboard")
	# 斗虫时便签不压擂台（斗虫检查报告三·1）：正在显示的收起、倒计时停住，新的不弹；打完接着显示。
	var left_before: float = farm.guide.remaining
	farm.battle_id = "match"
	farm._update_tip(1.0)
	farm._guide_tick()
	check(not farm.tip_panel.visible and is_equal_approx(farm.guide.remaining, left_before) and str(farm.guide.current) == "day1_farm", "斗虫中便签收起、倒计时停住、不弹新的")
	farm.battle_id = ""
	farm._update_tip(0.1)
	check(farm.tip_panel.visible and str(farm.guide.current) == "day1_farm" and farm.guide.remaining < left_before, "斗虫结束便签接着显示")
	# 2026-11-16 走查：种子就在快捷栏里，便签改成“用数字键或滚轮换到种子”，不再绕到选种窗口（B）
	check(tip_words(farm).contains("数字键或滚轮切出种子") and not tip_words(farm).contains(" B "), "种地便签教用数字键或滚轮换到种子：%s" % tip_words(farm))
	farm._hide_tip()
	var tile := Vector2i(65, 19)
	place(farm, tile)
	farm.tool = 2
	check(farm.act(tile).ok, "照便签翻土")
	check(next_tip(farm) != "day1_farm", "翻好了：种地便签不再出第二次")
	farm._select_seed("turnip")
	check(farm.act(tile).ok, "照便签播种")
	farm.state.weather = "sun"
	farm.tool = 3
	check(farm.act(tile).ok, "照便签浇水")
	var after_water := next_tip(farm)
	check(after_water == "week_mail" or after_water == "", "浇完水不再教种地（信箱有信就提醒看信）：%s" % after_water)
	check(not farm.guide.seen.has("day1_ship"), "背包里还没有能卖的东西：不教出货")
	give(farm, "wood", 3)
	check(next_tip(farm) == "day1_ship" and tip_words(farm).contains("右键 / X"), "第一次有能卖的东西：教出货箱")
	move_to(farm, farm._site_position("shipping_bin"))
	var shipped = farm._command("ship", {"item_id": "wood", "quality": 0, "quantity": 3})
	check(shipped.get("ok", false), "照便签出货")
	farm.state.minute = 1100
	check(next_tip(farm) == "day1_sleep", "第 1 天 18 点以后：教回家睡觉")
	move_to(farm, home)
	var slept = farm._command("sleep", {"expected_day": 1})
	check(slept.get("ok", false) and int(farm.state.day) == 2, "睡一觉到第 2 天：首日种地、出货、休息都做完了")


func test_first_week(farm) -> void:
	farm._close_modal()
	# 已经会的不打断：自己先打开过手账，第 2 天就不再教手账
	farm.show_menu("bag")
	farm._close_modal()
	var tip := next_tip(farm)
	check(tip != "week_notebook", "“打开手账”便签去掉了（2026-11-12：第一晚开场里翻开《流萤手记》扉页教过）")
	check(farm.guide.seen.has("day1_sleep"), "已经睡过觉：睡觉便签记成看过")
	# 第一次走到村民跟前
	var at: Vector2 = farm.player.position + Vector2(20, 0)
	farm.characters = [{"id": "probe", "name": "测试村民", "area": farm.area, "visible": true, "position": [at.x, at.y]}]
	farm._index_characters()
	if farm._nearby_npc() != "":
		check(next_tip(farm) == "week_villager", "第一次走到村民跟前：教聊天")
	else:
		check(false, "测试村民没站到跟前")
	farm.characters = []
	farm._index_characters()
	farm.state.day = 3
	var week := next_tip(farm)
	check(week == "week_journal" or farm.guide.seen.has("week_journal"), "第 3 天起：教委托")
	check(next_tip(farm) != "week_villager", "村民便签只出一次")


## 《开局与玩法解锁》第四节（2026-11-12）：捉虫便签要有捕虫网，钓鱼便签要有钓竿；斗虫馆、畜牧第一次开放各一张（只改视图）。
func test_unlock_tips(farm) -> void:
	var g = farm.guide
	var day := int(farm.state.day)
	var net_before: int = farm._quantity("net")
	if net_before == 0:
		check(not g._due(farm, "week_insects", day), "没有捕虫网：捉虫便签不出")
	check(not g._due(farm, "week_dojo", day) or not farm.state.get("insect_bag", {}).get("ids", []).is_empty(), "虫包里没虫：斗虫馆便签不出")
	var bag: Dictionary = farm.state.get("insect_bag", {}).duplicate(true)
	farm.state["insect_bag"] = {"ids": ["bug:probe"], "slots": 3}
	check(g._due(farm, "week_dojo", day), "虫包里有虫：斗虫馆便签该出")
	farm.state["insect_bag"] = bag
	var stock: Dictionary = farm.state.get("livestock", {}).duplicate(true)
	check(not g._due(farm, "week_ranch", day) or not stock.get("animals", []).is_empty(), "还没有动物：畜牧便签不出")
	var with_animal := stock.duplicate(true)
	with_animal["animals"] = [{"id": "a1", "species": "chicken"}]
	farm.state["livestock"] = with_animal
	check(g._due(farm, "week_ranch", day), "有了第一只动物：畜牧便签该出")
	farm.state["livestock"] = stock
	# 打开种子袋（主线会话的种子袋接口：视图 seed_bag 为 true 是还没开）
	farm.state["seed_bag"] = true
	g.seen.erase("day1_seedbag")
	check(not g._known(farm, "day1_seedbag") and g._due(farm, "day1_seedbag", 1), "种子袋还没开：首日第一条教开种子袋")
	farm.state["seed_bag"] = false
	check(g._known(farm, "day1_seedbag"), "种子袋开过（或旧档没有）：这条不出")
	# 体力第一次快用完（低于两成，2026-11-13）：教拿着食物按使用键吃，键名换成当前键位，只出一次。
	var stamina_before = farm.state.get("stamina", 100)
	var most := maxi(1, int(farm.state.get("max_stamina", 100)))
	farm.state["stamina"] = int(most * 0.5)
	check(not g._due(farm, "week_stamina", day), "体力还有一半：不出吃东西的便签")
	farm.state["stamina"] = int(most * 0.1)
	check(g._due(farm, "week_stamina", day), "体力低于两成：该出吃东西的便签")
	var eat_tip: String = farm.binds.fill(str(farm.Guide.text("week_stamina")))
	check(eat_tip.contains("食物") and not eat_tip.contains("{use_tool}") and eat_tip.contains(farm.binds.prompt("use_tool")), "吃东西便签写当前的使用键：%s" % eat_tip)
	g.shown("week_stamina", 0.0)
	check(g.seen.has("week_stamina") and farm.Guide.TIPS.any(func(t): return t[0] == "week_stamina"), "看过就记住（随便签一起存），不再出")
	farm.state["stamina"] = stamina_before
	var out_text: String = farm.binds.fill(farm._error_text_for("insufficient_stamina", "till", {}))
	check(out_text.contains("食物") and out_text.contains(farm.binds.prompt("use_tool")), "体力用光的提示也说拿着食物按使用键吃：%s" % out_text)
	check(str(farm.Guide.text("prob_stamina")).contains("{use_tool}"), "第一次体力用光的便签也带吃东西的说法")
	for id in ["day1_seedbag", "week_fishing", "week_stamina", "week_dojo", "week_cooking", "week_old_mine", "week_ranch",
			"week_forage", "week_trees", "week_pet", "week_decor", "week_greenhouse", "week_museum"]:
		check(farm.Guide.ids().has(id) and str(farm.Guide.text(id)) != "" and not str(farm.Guide.text(id)).begins_with("guide."), "新便签有字：" + id)


## 核对全部首次教程都有文本/页名/分类，补齐的 7 项触发时机正确，且每个首次教程只出一次。
func test_all_first_tutorials_once(farm) -> void:
	for id in Guide.ids():
		var text := str(Guide.text(id))
		var title := str(Guide.title(id))
		check(text != "" and not text.begins_with("guide.") and not text.begins_with("【"), "首次教程正文存在：" + id)
		check(title != "" and not title.begins_with("guide.") and not title.begins_with("【"), "首次教程页名存在：" + id)
		check(Guide.CATEGORY.has(id), "首次教程已归入目录分类：" + id)
	# 7 项新补首次教程的触发时机
	var g = farm.guide
	var keep_seen: Dictionary = g.seen.duplicate()
	var keep_used: Dictionary = g.used.duplicate()
	var keep_held := str(farm.held_id)
	var keep_area := str(farm.area)
	var keep_day := int(farm.state.get("day", 1))
	var keep_inv = farm.state.get("inventory", []).duplicate(true)
	var keep_stock: Dictionary = farm.state.get("livestock", {}).duplicate(true)
	for id in ["week_forage", "week_trees", "week_pet", "week_decor", "week_greenhouse", "week_museum"]:
		g.seen.erase(id)
	# 1. 野树/果树：手里拿着果树苗或野树种子
	farm.held_id = "peach_sapling"
	check(g._due(farm, "week_trees", keep_day), "拿着果树苗：触发种树教程")
	farm.held_id = keep_held
	# 2. 宠物：领养了宠物
	var with_pet := keep_stock.duplicate(true)
	with_pet["pet"] = {"id": "p1", "kind": "cat", "name": "咪咪"}
	farm.state["livestock"] = with_pet
	check(g._due(farm, "week_pet", keep_day), "领养宠物后：触发照料宠物教程")
	farm.state["livestock"] = keep_stock
	# 3. 家具：背包里有一件家具
	var decor_id: String = str(farm.GameConfig.DECOR.keys()[0])
	farm.state["inventory"] = [{"id": decor_id, "quantity": 1, "quality": 0}]
	check(g._due(farm, "week_decor", keep_day), "拿到家具：触发布置家里教程")
	farm.state["inventory"] = keep_inv
	# 4. 温室：走进温室
	farm.area = "greenhouse"
	check(g._due(farm, "week_greenhouse", keep_day), "进入温室：触发旧温室教程")
	# 5. 博物馆：走进博物馆
	farm.area = "museum_1f"
	check(g._due(farm, "week_museum", keep_day), "进入博物馆：触发博物馆与收藏教程")
	# 6. 装扮页已删（2026-11-22 用户定删换装）：没有这页便签
	check(not farm.Guide.ids().has("week_dressup"), "装扮与随身灯便签已删")
	farm.state["day"] = keep_day
	farm.area = keep_area
	# 每个首次教程只出一次：看过以后 tick/handbook_learn/problem_tip 不再重复弹出
	var probe = Guide.new()
	probe.enabled = true
	for id in Guide.ids():
		probe.shown(id, 100.0)
	probe.remaining = 0.0
	check(probe.tick(farm, 200.0) == "", "全部首次教程看过后：tick 不再重复弹出任何一条")
	for code in Guide.PROBLEMS:
		check(probe.problem_tip(farm, code) == "", "全部问题教程看过后：不再重复解释 " + code)
	var before_count: int = farm.guide.seen.size()
	for id in Guide.ids():
		farm.guide.seen[id] = true
		farm.guide.current = ""
		farm.handbook_learn(id)
		check(farm.guide.current == "", "handbook_learn 对已看过的首次教程不再弹出：" + id)
	check(farm.guide.seen.size() >= before_count, "已看过记录不丢失")
	g.seen = keep_seen
	g.used = keep_used

func test_problems(farm) -> void:
	farm._hide_tip()
	farm._guide_problem("inventory_full")
	check(farm.guide.current == "prob_bag_full" and tip_words(farm).contains("I"), "第一次背包满：解释怎么腾地方，背包键写 I")
	farm._hide_tip()
	farm._guide_problem("inventory_full")
	check(farm.guide.current == "", "第二次背包满：只报错，不再解释")
	farm._guide_after_act({"ok": false, "error": "wrong_tool"})
	check(farm.guide.current == "prob_tool", "工具不对：说清各工具干什么、去哪升级")
	farm._hide_tip()
	farm._guide_problem("shop_keeper_away")
	check(farm.guide.current == "prob_keeper", "掌柜暂不在柜前：说明晚点再来或去找人")
	farm._hide_tip()
	farm._guide_problem("wrong_season")
	check(farm.guide.current == "prob_season", "种子不合季节：说明换当季的")
	farm._hide_tip()
	farm.tool = 3
	farm._guide_problem("insufficient_items")
	check(farm.guide.current == "prob_water", "拿着水壶材料不够：说明去水边补满")
	farm._hide_tip()
	farm._guide_problem("already_watered")
	check(farm.guide.current == "", "不在表里的错误不多说")


func test_skip_and_review(farm) -> void:
	farm.toggle_guide()
	check(not farm.guide.enabled, "关掉新手提示")
	farm._guide_problem("insufficient_stamina")
	check(farm.guide.current == "" and next_tip(farm) == "", "关掉以后什么便签都不出")
	farm.toggle_guide()
	farm.show_menu("settings")
	farm._book_pick("settings", "help")
	check(farm.modal.find_child("guide_open_handbook", true, false) != null, "设置“提示与帮助”留一个翻到“奶奶的手记”的入口（2026-11-16）")
	farm.show_menu("handbook")
	farm._book_pick("handbook", "day1_farm")
	var row: Button = farm.modal.find_child("guide_day1_farm", true, false)
	var page: RichTextLabel = farm.modal.find_child("handbook_text", true, false)
	check(row != null and row.text == "种地" and page != null and page.get_parsed_text().replace(char(0xA0), " ").contains("左键 / C"), "手账“奶奶的手记”里能回看看过的页，按当前键位写")
	check(farm.modal.find_child("guide_prob_stamina", true, false) == null, "关着时碰到的问题不算看过")
	farm.show_menu("settings")
	farm._book_pick("settings", "help")
	var cfg := ConfigFile.new()
	cfg.load(farm.save_root + "settings.cfg")
	check(not cfg.has_section_key("guide", "seen") and cfg.get_value("guide", "enabled") == true, "设置文件只存开关（2026-11-13 起看过的记在存档里）")
	farm._guide_flush()  # 平时等下一次真做事时一起写（界面自己不动账本）
	check(farm.session.guide_record().get("tip", {}).has("day1_farm"), "看过的便签记进这个存档")
	var again: Button = farm.modal.find_child("guide_reset", true, false)
	if again != null: again.pressed.emit()
	check(farm.guide.seen.is_empty() and farm.modal.find_child("guide_day1_farm", true, false) == null and farm.guide_note != "", "重新显示：记录清空，回看列表空了")
	farm._guide_flush()
	check(farm.session.guide_record().get("tip", {}).is_empty(), "重新显示：存档里的记录也清空")
	farm._close_modal()
	farm._guide_problem("inventory_full")
	check(farm.guide.current == "prob_bag_full", "重新显示后，碰到问题又会解释")
	farm._hide_tip()


func test_new_save_does_not_repeat() -> void:
	var farm = await new_farm()
	check(not farm.guide.seen.has("prob_bag_full"), "开新档重新教（2026-11-13 主管定：每个存档各记一次）")
	farm._guide_problem("inventory_full")
	check(farm.guide.current == "prob_bag_full", "开新档：背包满的解释照样出")
	farm.queue_free()
	await process_frame


## 奶奶手记页上的字（去掉红笔标记；按键名里的不换行空格当普通空格，2026-11-16）
func tip_words(farm) -> String:
	return farm.tip_label.get_parsed_text().replace(char(0xA0), " ")
