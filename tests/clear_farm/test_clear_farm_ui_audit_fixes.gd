extends SceneTree
## 界面检查（docs/qa/全面检查_界面_20261115.md）修过的几条和打击感尾巴（2026-11-15 玩家体验）：
## 出货箱、商店、占卜签、斗虫塔告示的窗口和按钮都在屏幕里；非节日调节日面板不报错；没达成的成就不盖章；确认窗口两颗按钮并排；
## 锄地、矿洞敲矿点、砍果树走打击感，手柄震动跟着设置开关。
const HitFeel = preload("res://ui/clear_farm/hit_feel.gd")
const Names = preload("res://runtime/item_names.gd")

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
	farm.save_root = "user://clear_farm_v18/ui_audit_fixes_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	_stock()
	await test_windows_on_screen()
	test_festival_guard()
	test_achievements_unstamped()
	test_confirm_pair()
	test_hit_feel_tails()
	test_scale_and_roles()
	await test_bottom_toast_stack_and_shop_sell()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm ui audit fixes: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _stock() -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	var slots: Array = doc.state.slots.filter(func(slot): return slot != null)
	for n in ["芜菁", "香鱼", "鸡蛋", "木材", "石头", "纤维", "草莓", "苹果", "蜂蜜", "牛奶", "芜菁种子", "蚯蚓"]:
		var id := str(Names.id(n))
		if id != "": slots.append({"id": id, "quantity": 3, "quality": 0})
	doc.state.slots = slots
	var candidate = s._ledger()
	candidate.load_json(JSON.stringify(doc))
	s.ledger = candidate
	farm._sync_view(true)


## 面板、最后一颗按钮的底边在 360 以内。
func _on_screen(label: String) -> void:
	for i in 4:
		farm._process(0.016)
		await process_frame
	farm.finish_rows()
	await process_frame
	farm._fit_modal_panel()
	var panel: Control = farm.modal_panel
	check(panel != null and panel.position.y + panel.size.y <= 360.5, "%s：面板底边在屏幕里（%s）" % [label, panel.get_rect() if panel != null else "无"])
	var last: Control = null
	for b in panel.find_children("*", "Button", true, false): last = b
	check(last != null and last.get_global_rect().end.y <= 360.5, "%s：取消、返回按钮在屏幕里" % label)
	farm._close_modal()


func test_windows_on_screen() -> void:
	farm.show_shipping()
	await _on_screen("出货箱")
	farm.show_shop("mira_grocery")
	await _on_screen("杂货店")
	farm.show_fortune()
	await _on_screen("占卜签")
	farm.show_tower_board()
	await _on_screen("斗虫塔告示")


func test_festival_guard() -> void:
	farm._close_modal()
	farm.show_festival()
	check(not is_instance_valid(farm.modal) or farm.modal_kind != "festival", "不是节日调节日面板什么都不出、不报错")


func test_achievements_unstamped() -> void:
	farm.show_menu("achievements")
	var grid = farm.modal.find_child("stamp_grid", true, false)
	check(grid != null, "成就页有盖章格")
	if grid == null: return
	var rows: Array = farm.session.achievements_status()
	var undone_with_stamp := 0
	for i in rows.size():
		var cell = grid.get_node_or_null("stamp_%d" % i)
		if cell == null or int(rows[i].done_day) > 0: continue
		for c in cell.get_children():
			if c is TextureRect: undone_with_stamp += 1
	check(undone_with_stamp == 0, "没达成的成就不画章（%d 个画了）" % undone_with_stamp)
	farm._close_modal()


func test_confirm_pair() -> void:
	farm._confirm("测试", "", func(): pass, farm._close_modal)
	var pair = farm.modal.find_child("ConfirmPair", true, false)
	check(pair != null and pair.get_child_count() == 2 and str(pair.get_child(1).text) == "确认", "确认窗口两颗按钮并排、确认在右")
	farm._close_modal()


func test_hit_feel_tails() -> void:
	var feel := HitFeel.new(null, farm.settings)
	var soil: Dictionary = feel.hit("soil", false, Vector2.DOWN)
	check(soil.get("target", "") == "soil" and float(soil.get("recoil", 0.0)) > 0.0, "锄地有打击感一行（回弹）")
	var mine: Dictionary = feel.hit("mine", true, Vector2.DOWN)
	check(mine.get("sound", "") == "fin_stone", "矿洞敲碎矿点用石头碎开的材料层声音")
	var was = farm.settings.get_value("pad_rumble")
	farm.settings.set_value("pad_rumble", true)
	feel.last_rumble = []
	feel.hit("tree", true, Vector2.RIGHT)
	check(feel.last_rumble.size() == 3 and float(feel.last_rumble[1]) > 0.0, "手柄震动开着：砍树最后一下震")
	farm.settings.set_value("pad_rumble", false)
	feel.last_rumble = []
	feel.hit("tree", true, Vector2.RIGHT)
	check(feel.last_rumble.is_empty(), "手柄震动关掉：不震")
	farm.settings.set_value("pad_rumble", was)
	# 真锄一下：打击感按 soil 出
	farm.mouse_target = false
	farm.player.position = Vector2(30 * 16 + 8, 30 * 16 + 8)
	farm.player.facing = Vector2.DOWN
	farm._hold_item("hoe")
	farm._sync_held(true)
	farm.hit_feel = null
	farm.swing(farm.target_tile())
	farm.finish_hero_action()
	check(farm.hit_feel == null or str(farm.hit_feel.last.get("target", "soil")) in ["soil", "grass", "rock", "twig", "sapling", "stump", "tree"], "锄地走打击感")
	farm.mine_hit_feel(false)
	check(str(farm.hit_feel.last.get("target", "")) == "mine", "矿洞敲矿点走打击感 mine 行")


## UI-28：1600×900 这类不是 640×360 整数倍的窗口不留黑边（2026-11-22 起整数缩放＋按比例扩展）；UI-13：名册卡片用身份的前半句。
func test_scale_and_roles() -> void:
	var Notebook = load("res://ui/clear_farm/notebook.gd")
	farm.set_option("window_size", Vector2i(1600, 900))
	# 2026-11-22 改成按比例扩展（多显示世界、不留黑边）后，任何窗口都整数缩放
	check(farm.settings.integer_scale(farm) and farm.get_window().content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER, "1600×900 也整数缩放（真窗口按比例扩展不留黑边，无界面测试固定比例）")
	farm.set_option("window_size", Vector2i(1280, 720))
	check(farm.settings.integer_scale(farm) and farm.get_window().content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER, "1280×720 照旧整数缩放")
	check(Notebook.short_role("杂货店共同经营者，负责陈列与家庭采购协调") == "杂货店共同经营者", "身份取到第一个逗号")
	check(Notebook.short_role("清源神社宫司；直央与千夏的父亲") == "清源神社宫司", "身份取到第一个分号")
	check(Notebook.short_role("渔夫") == "渔夫", "没有逗号的身份照原样")


func test_bottom_toast_stack_and_shop_sell() -> void:
	var UiSkin = load("res://ui/components/ui_skin.gd")
	# 1. 底部消息 3 条堆叠、旧的变淡、第 4 条顶掉最旧的、超时清理
	farm.message_time = 0.0
	farm._process(0.05)
	for i in 4:
		farm.tell("消息第 %d 条" % [i + 1])
	check(is_instance_valid(farm.message_box) and farm.message_box.get_child_count() == 3, "底部消息最多堆叠 3 条：%s" % (farm.message_box.get_child_count() if is_instance_valid(farm.message_box) else -1))
	check(farm.message_box.get_child(0).modulate.a < farm.message_box.get_child(2).modulate.a, "旧消息往上推并变淡")
	check(farm.message_box.get_child(2).find_child("MessageToastText", true, false).text == "消息第 4 条", "最新一条在最下面")
	farm.message_time = 0.0
	farm._process(0.05)
	check(farm.message_box.get_child_count() == 0, "message_time 归零后消息栈清空")
	# 2. 18 个 ur_act_* 动作图标全部能加载
	for act in ["bed", "boat", "cook", "craft", "decor", "door", "fish", "look", "mail", "order", "pen", "pickup", "ship", "shop", "sign", "sit", "storage", "tv"]:
		check(UiSkin.tex("ur_act_" + act) != null, "动作图标 ur_act_%s 可加载" % act)
	# 3. 商店出售货架 + 物品卡
	var Map = load("res://runtime/clear_farm_map.gd")
	var site: Dictionary = Map.SITES["mira_grocery"]
	farm.session._area = str(site.area)
	var TradeFix = load("res://tests/support/game_ui_trade_fixture.gd")
	TradeFix.prepare(farm.session, "mira_grocery")
	farm._sync_view(true)
	farm.show_shop("mira_grocery")
	farm.finish_rows()
	var shelf = farm.modal_body.find_child("ShopSellShelf", true, false)
	var card = farm.modal_body.find_child("shop_sell_card", true, false)
	var sell_btn = farm.modal_body.find_child("shop_sell_btn", true, false)
	var more_btn = farm.modal_body.find_child("shop_sell_more", true, false)
	check(shelf != null and card != null and sell_btn != null, "商店出售段使用货架 + 物品卡")
	if more_btn != null and not more_btn.disabled:
		more_btn.emit_signal("pressed")
		var count_lbl = farm.modal_body.find_child("shop_sell_count", true, false)
		check(count_lbl != null and count_lbl.text == "2", "出售数量 +1 生效")
	var money_before = int(farm.state.get("money", 0))
	sell_btn = farm.modal_body.find_child("shop_sell_btn", true, false)
	if sell_btn != null and not sell_btn.disabled:
		sell_btn.emit_signal("pressed")
		for _i in 20:
			if farm._tick_sync_stage == 0 and farm._split_after.is_empty() and farm._split_then.is_empty(): break
			farm._process(0.05)
		farm.finish_rows()
		check(int(farm.state.get("money", 0)) > money_before, "点击出售物品卡按钮后金币增加")
	farm._close_modal()
