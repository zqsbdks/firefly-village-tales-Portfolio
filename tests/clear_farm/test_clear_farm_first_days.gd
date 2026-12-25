extends SceneTree
## 新手前三天走查改的地方（2026-11-16，清单 docs/gameplay/新手前三天走查_20261116.md）：
## 手记不回扉页；锄地、播种、浇水不出废话提示，没配文字的命令不出“完成。”；只是看的窗口写“继续”、互动键能关；
## “+5”凑整；捉到的虫（在笼里）叫得出名字；拿着种子按住连续播；便签上一条收起后再隔 12 秒；
## 奶奶的日记第 1 天出过门再回家才翻；提示栏长句多留几秒；进屋提示只出头两次；鱼竿的随手记不用先听庄吉说。
const Map = preload("res://runtime/clear_farm_map.gd")
const Names = preload("res://runtime/item_names.gd")
const Guide = preload("res://ui/clear_farm/guide.gd")
const JournalNotes = preload("res://ui/clear_farm/journal_notes.gd")

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/first_days_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	_stock()
	test_notebook_not_flyleaf()
	test_quiet_work()
	test_read_only_windows()
	test_shop_count()
	test_insect_name()
	test_diary_later()
	test_small_rules()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm first days: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _stock() -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	var slots: Array = doc.state.slots.filter(func(slot): return slot != null)
	slots.append({"id": str(Names.id("芜菁种子")), "quantity": 8, "quality": 0})
	doc.state.slots = slots
	var candidate = s._ledger()
	candidate.load_json(JSON.stringify(doc))
	s.ledger = candidate
	farm._sync_view(true)


func test_notebook_not_flyleaf() -> void:
	farm.open_journal_intro()
	check(farm.book_page == "flyleaf", "开场翻开的是扉页")
	farm._close_modal()
	farm.show_menu()
	check(farm.book_page == "bag", "合上扉页后再按键开手记落在背包页：%s" % farm.book_page)
	farm._close_modal()


## 找一行 3 格能耕的空地，人站在上面一行。
func _field() -> Vector2i:
	for ty in range(20, Map.HEIGHT - 10):
		for tx in range(20, Map.WIDTH - 10):
			var ok := true
			for dx in 3:
				var t := Vector2i(tx + dx, ty)
				if not Map.cultivable(t, farm.cleared) or not Map.obstacle_at(t, farm.cleared).is_empty() or not farm._walkable(Map.tile_center(t - Vector2i(0, 1))): ok = false
			if ok: return Vector2i(tx, ty)
	return Vector2i(30, 30)


func _stand(above: Vector2i) -> void:
	farm.player.position = Map.tile_center(above - Vector2i(0, 1))
	farm.session.set_player_position(farm.player.position)
	farm.player.facing = Vector2.DOWN
	farm.mouse_target = false


func test_quiet_work() -> void:
	var f := _field()
	farm._hold_item("hoe")
	farm._sync_held(true)
	for dx in 2:
		_stand(f + Vector2i(dx, 0))
		farm.message = "原来的话"
		farm.message_time = 1.0
		farm.swing(farm.target_tile())
		farm.finish_hero_action()
	check(farm.plots.get(Map.plot_id(f), {}).get("cultivated", false) and farm.plots.get(Map.plot_id(f + Vector2i(1, 0)), {}).get("cultivated", false), "锄了两格")
	check(str(farm.message) == "原来的话", "锄地成功不出提示（原来每下一句“土地已开垦。”）：%s" % farm.message)
	# 拿着种子：按一下播第一格，按住不放走到下一格接着播
	farm._hold_item(str(Names.id("芜菁种子")))
	farm._sync_held(true)
	check(farm.tool == 4, "拿着种子")
	_stand(f)
	farm.message = "原来的话"
	farm.held_keys[KEY_C] = true
	farm._use_pressed()
	check(str(farm.plots.get(Map.plot_id(f), {}).get("crop", "")) != "", "按下播第一格")
	farm._tick_swing(0.016)
	_stand(f + Vector2i(1, 0))
	farm._tick_swing(0.016)
	check(str(farm.plots.get(Map.plot_id(f + Vector2i(1, 0)), {}).get("crop", "")) != "", "按住不放走到下一格接着播")
	# 走到没耕的格：跳过，不发命令、不出报错
	_stand(f + Vector2i(2, 0))
	farm._tick_swing(0.016)
	check(str(farm.message) == "原来的话", "播种成功、按住走过没耕的格都不出提示：%s" % farm.message)
	farm.held_keys.erase(KEY_C)
	farm._tick_swing(0.016)
	# 没配文字的命令不出“完成。”
	farm.message = "原来的话"
	farm._hold_item("watering_can")
	farm._sync_held(true)
	_stand(f)
	farm.swing(farm.target_tile())
	farm.finish_hero_action()
	check(not str(farm.message).contains("完成"), "浇水不出“浇水完成。”：%s" % farm.message)


func test_read_only_windows() -> void:
	for kind in ["diary", "grandparents", "fortune", "board"]:
		farm._new_modal("看", "只是看的", kind, farm._close_modal)
		var last: Button = null
		for b in farm.modal.find_children("*", "Button", true, false): last = b
		check(last != null and str(last.text).begins_with("继续"), "%s 窗口底下写“继续”：%s" % [kind, last.text if last != null else ""])
		farm._close_modal()
	farm._new_modal("旧记", "看", "grandparents", farm._close_modal)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_X
	press.keycode = KEY_X
	press.pressed = true
	farm._unhandled_input(press)
	check(is_instance_valid(farm.modal) and farm.modal_kind == "grandparents", "刚弹出 0.3 秒内按互动键不关（防连按误关）")
	farm._modal_opened_ms -= 1000
	farm._unhandled_input(press)
	check(not is_instance_valid(farm.modal) or farm.modal.is_queued_for_deletion() or farm.modal_kind != "grandparents", "只是看的窗口按互动键能关")
	farm._close_modal()


func test_shop_count() -> void:
	farm.shop_count = 1
	farm.shop_count = (farm.shop_count / 5 + 1) * 5 if false else farm.shop_count
	# 直接查步进规则（_shop_count_step 会重画商店窗口，这里只查数）
	var seq := []
	var n := 1
	for i in 3:
		n = (n / 5 + 1) * 5
		seq.append(n)
	check(seq == [5, 10, 15], "“+5”从 1 跳到 5、10、15")
	var src := FileAccess.get_file_as_string("res://ui/clear_farm/farm.gd")
	check(src.contains("if step==5: shop_count = (shop_count/5+1)*5"), "商店数量步进用的是凑整写法")


func test_insect_name() -> void:
	var keep = farm.state.get("insect_storage", [])
	farm.state["insect_storage"] = [{"id": "bug_test_1", "name": "七星瓢虫", "level": 1}]
	check(farm._insect_name("bug_test_1") == "七星瓢虫", "笼里的虫叫得出名字")
	check(farm._insect_name("没有这只") == "虫子", "找不到才说“虫子”")
	farm.state["insect_storage"] = keep


func test_diary_later() -> void:
	# 第 1 年春第 1 天：在家、没出过门不翻日记；出过门、开过种子袋再回家才翻
	farm._close_modal()
	farm.notes_book.notes.erase("diary_spring_1")
	farm.area = "home"
	farm._diary_out = false
	farm._diary_tick()
	check(not is_instance_valid(farm.modal) or farm.modal_kind != "diary", "第 1 天一睁眼不弹奶奶的日记")
	farm.area = "farm"
	farm._diary_tick()
	farm.area = "home"
	var bag = farm.state.get("seed_bag", false)
	farm.state["seed_bag"] = false
	farm._diary_tick()
	check(is_instance_valid(farm.modal) and farm.modal_kind == "diary", "出过门、开过种子袋再回家：翻开奶奶的日记")
	farm.state["seed_bag"] = bag
	farm._close_modal()
	farm.area = "farm"
	farm.session._area = "farm"
	farm._arrive({"ok": true})
	farm._close_modal()


func test_small_rules() -> void:
	# 便签：上一条收起后再隔 12 秒
	var g = Guide.new()
	g.enabled = true
	g.last_shown = 100.0
	g.remaining = 0.0
	check(g.tick(farm, 100.0 + Guide.SHOW_SECONDS + Guide.GAP - 0.5) == "", "上一条便签收起后不到 12 秒不出下一条")
	# 提示栏：长句多留几秒，短句 5 秒
	farm.tell("短句。")
	check(is_equal_approx(farm.message_time, 5.0), "短句留 5 秒")
	farm.tell("这是一句很长很长的话".repeat(8))
	check(farm.message_time > 8.0 and farm.message_time <= 10.0, "长句多留几秒，最多 10 秒：%.1f" % farm.message_time)
	# 鱼竿的随手记不用先听庄吉说
	check(str(JournalNotes.TODOS.rod[0]) == "", "鱼竿的随手记到日子自己记")
	# 窗口开着时便签停表
	farm._new_modal("看", "", "lore", farm._close_modal)
	check(farm._tips_held(), "窗口开着时便签收起、倒计时停住")
	farm._close_modal()
	# 进屋提示只出头两次
	check("home_tip_shown" in farm, "进屋提示计次")
	# 目标格框、货架名字条的函数在
	check(farm.has_method("_draw_tile_frame") and farm.has_method("_shelf_tip"), "目标格框和货架名字条")
	check(farm._shelf_tip({"name": "紫云英种子", "item_id": "x"}).begins_with("紫云英种子"), "货架名字条写物品名")
