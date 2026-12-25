extends SceneTree
## 路线图 M0-03 文本与输入接口（2026-11-10）：用“建人物 → 手账 → 用工具”一条链验证——
## 全程用手柄（十字键挪焦点、A 确认、B 开合手账、RB 翻页、X 用工具），提示跟着设备和手柄型号换；
## 文字按文本键取，切英文、日文后这条链上的字跟着变，缺译回退简中，占位符换成参数，没有查不到的键。
const Loc = preload("res://runtime/localization.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const HeartEvents = preload("res://runtime/heart_events.gd")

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
	farm.save_root = "user://clear_farm_v18/text_input_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	Loc.missing.clear()
	await test_pad_chain()
	await test_languages()
	check(Loc.missing.is_empty(), "整条链上没有查不到的文本键：%s" % str(Loc.missing.keys()))
	Loc.set_language("zh")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm text input: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func pad(button: int) -> void:
	var down := InputEventJoypadButton.new()
	down.button_index = button
	down.pressed = true
	farm._input(down)
	var up := InputEventJoypadButton.new()
	up.button_index = button
	farm._input(up)
	# 有键盘键的动作转成键盘事件，下一帧才派发
	await process_frame
	await process_frame


func focused() -> Control:
	return root.gui_get_focus_owner()


## 用十字键朝名字是 target_name 的控件挪（每下按离目标远的那个方向，挪不动再换另一个方向）。
func walk_focus_to(target_name: String, limit := 30) -> bool:
	var target: Control = farm.modal.find_child(target_name, true, false) if is_instance_valid(farm.modal) else null
	if target == null: return false
	for i in limit:
		var now := focused()
		if now == target: return true
		if now == null:
			await pad(JOY_BUTTON_DPAD_DOWN)
			continue
		var d: Vector2 = target.get_global_rect().get_center() - now.get_global_rect().get_center()
		var h := JOY_BUTTON_DPAD_RIGHT if d.x > 0 else JOY_BUTTON_DPAD_LEFT
		var v := JOY_BUTTON_DPAD_DOWN if d.y > 0 else JOY_BUTTON_DPAD_UP
		var order := [h, v] if absf(d.x) > absf(d.y) else [v, h]
		await pad(order[0])
		if focused() == now: await pad(order[1])
	return focused() == target


func test_pad_chain() -> void:
	# 建人物：手柄挪焦点、选女主角、按开始
	farm.show_choose_hero()
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(farm.binds.last_device == "pad" and focused() != null and farm.modal.is_ancestor_of(focused()), "手柄一按，焦点落进选人物页")
	check(farm.binds.prompt("interact") == "手柄 A", "用手柄时提示写手柄键")
	check(await walk_focus_to("gender_female"), "十字键能挪到“女”")
	await pad(JOY_BUTTON_A)
	check(farm.create_gender == "female", "A 选中女主角")
	check(await walk_focus_to("hero_next"), "十字键能挪到“下一步”")
	await pad(JOY_BUTTON_A)
	check(farm.modal_kind == "create", "A 翻到创建人物页")
	farm.create_name_edit.text = "小林"  # 名字要打字：手柄起名要屏幕键盘，归 M3-01
	check(await walk_focus_to("create_start"), "十字键能挪到“开始”")
	await pad(JOY_BUTTON_A)
	check(farm.started and farm.session.profile().get("name", "") == "小林" and farm.session.profile().get("gender", "") == "female", "A 按开始：开局，名字和性别对")
	check(farm.session.profile().get("farm", "x") == "" and HeartEvents.text("{农场名}") == "流萤农场", "没填农场名：存档记默认（空），剧情里显示清透农场")
	for i in 400:
		if not is_instance_valid(farm.story_view) or farm.story_view.is_queued_for_deletion(): break
		farm.story_view.advance()
	await process_frame
	farm._close_modal()
	# 手账：B 打开，RB 翻页，挪到“设置”索引贴按 A，B 合上
	await pad(JOY_BUTTON_B)
	check(farm.modal_kind == "book" and farm.book_page == "bag", "B 打开手账")
	check(focused() != null and farm.modal.is_ancestor_of(focused()), "用手柄打开手账，焦点就在手账里")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(farm.book_page == "notes", "RB 从背包翻到随手记（装扮页已删）")
	# 按住十字键：先挪一格，等一会儿后连续挪；松开就停
	var down := InputEventJoypadButton.new()
	down.button_index = JOY_BUTTON_DPAD_DOWN
	down.pressed = true
	farm._input(down)
	var first := focused()
	farm._pad_nav_repeat(0.2)
	check(focused() == first, "按住不到 0.4 秒不连续挪")
	farm._pad_nav_repeat(0.25)
	var second := focused()
	check(second != first and second != null, "按住超过 0.4 秒开始连续挪")
	farm._pad_nav_repeat(0.13)
	check(focused() != second, "之后每 0.12 秒再挪一格")
	var up := InputEventJoypadButton.new()
	up.button_index = JOY_BUTTON_DPAD_DOWN
	farm._input(up)
	var stopped := focused()
	farm._pad_nav_repeat(1.0)
	check(focused() == stopped and farm.pad_nav.is_empty(), "松开就不再挪")
	var footer := false
	for label in farm.modal.find_children("*", "Label", true, false):
		if str(label.text).begins_with("按 手柄 B 合上本子 · 手柄 LB 手柄 RB 翻页"): footer = true
	check(footer, "手账页脚写手柄键")
	check(await walk_focus_to("tab_settings", 30), "十字键能挪到“设置”索引贴")
	await pad(JOY_BUTTON_A)
	check(farm.book_page == "settings", "A 翻到设置页")
	check(focused() != null and farm.modal.is_ancestor_of(focused()), "翻页后焦点还在手账里")
	await pad(JOY_BUTTON_B)
	check(not is_instance_valid(farm.modal), "B 合上手账")
	# 用工具：站在空地左边面朝右，X 锄地
	var tile := Vector2i(65, 19)
	check(Map.cultivable(tile), "测试用的空地能耕")
	# 现在开局先落在老屋里（开场改版），屋里不能锄地；先把人放到农场（只是测试摆位，玩家要走出口）。
	farm.session._area = "farm"
	farm.session.set_player_position(Map.tile_center(tile - Vector2i(1, 0)))
	farm._apply_area()
	farm.player.position = Map.tile_center(tile - Vector2i(1, 0))
	farm.session.set_player_position(farm.player.position)
	farm.player.facing = Vector2.RIGHT
	farm.mouse_target = false
	farm.tool = 2
	check(farm.target_tile() == tile, "面前这一格就是要锄的地")
	await pad(JOY_BUTTON_X)
	farm.finish_hero_action()  # 干活动作落下那一帧才结算（2026-11-10）
	check(farm.plots.has(Map.plot_id(tile)) and farm.plots[Map.plot_id(tile)].get("cultivated", false), "X 用锄头锄好了地")
	await pad(JOY_BUTTON_X)
	farm.finish_hero_action()
	check(farm.message.contains("已经开垦"), "再锄一次提示已经开垦：%s" % farm.message)
	check(Loc.t("ui.hud.use", {"use_keys": farm.binds.prompt("use_tool")}) == "手柄 X 使用", "快捷栏旁的“使用”提示写手柄键")
	# 手柄型号：PlayStation 手柄的面键写 × ○ □ △
	farm.binds.note_pad("Sony DualSense Wireless Controller")
	check(farm.binds.pad_family == "playstation" and farm.binds.prompt("interact") == "手柄 ×" and farm.binds.key_only("use_tool") == "手柄 □", "PlayStation 手柄提示写 × □")
	farm.binds.note_pad("Nintendo Switch Pro Controller")
	check(farm.binds.prompt("interact") == "手柄 B", "Switch 手柄的下面那颗键写 B")
	farm.binds.note_pad("Xbox Wireless Controller")
	# 换回键盘：按钮上的焦点放掉，提示写键盘键
	farm._input(key(KEY_W))
	farm._input(key(KEY_W, false))
	check(farm.binds.last_device == "keyboard" and farm.binds.prompt("use_tool") == "左键 / C", "换回键盘后提示写键盘键")


func key(code: int, pressed := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	return event


func test_languages() -> void:
	check(Loc.language_ids() == ["zh", "en", "ja"], "语言表有简中、英文、日文")
	check(not farm.set_language("xx") and Loc.language == "zh", "不认识的语言不换")
	check(farm.set_language("en"), "换成英文")
	for day in range(1,9):
		check(farm._weekday_text(day) == ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"][(day-1)%7], "钟面和换日画面的英文星期 %d" % day)
	var cfg := ConfigFile.new()
	cfg.load(farm.save_root + "settings.cfg")
	check(cfg.get_value("ui", "language") == "en", "语言存进设置文件")
	farm.show_create_character()
	var skip_box = farm.modal.find_child("create_skip_opening", true, false)
	check(skip_box != null and skip_box.get_parent().get_child(2).text == "Skip opening film", "建人物页的勾选框换成英文")
	var start: Button = farm.modal.find_child("create_start", true, false)
	check(start != null and start.text == "Start", "开始按钮换成英文")
	check(Loc.t("ui.create.name_label", {"max": 8}) == "Name (required, up to 8 characters)", "占位符换成参数")
	farm._close_modal()
	farm.show_menu("bag")
	var tab: Button = farm.modal.find_child("tab_settings", true, false)
	check(tab != null and tab.tooltip_text == "Settings", "手账页名换成英文")
	farm._close_modal()
	check(farm._error_text("not_tilled") == "Till it with the hoe first.", "错误提示有译文就用英文")
	check(HeartEvents.text("{农场名}") == "Firefly Farm" and HeartEvents.farm_display("清透农场") == "清透农场", "默认农场名按英文显示；老存档写死的名字照原样")
	farm.show_menu("bag")
	var en_tab: Button = farm.modal.find_child("tab_bag", true, false)
	check(en_tab != null and en_tab.icon != null and en_tab.text == "" and en_tab.tooltip_text == "Bag", "英文下索引贴用图标，不一个字母一行竖排")
	farm._close_modal()
	check(farm._error_text("shop_closed") == farm._error_text_zh("shop_closed"), "错误提示缺译回退简中")
	check(farm._error_text("out_of_stock") == "This is sold out.", "只写在文本表里的错误码按英文显示：%s" % farm._error_text("out_of_stock"))
	check(farm._error_text("no_such_code_here") == "You can't do that right now.", "没配文字的错误码给中性句，不露出错误码：%s" % farm._error_text("no_such_code_here"))
	check(farm.binds.prompt("use_tool") == "Left click / C" and preload("res://ui/clear_farm/input_bindings.gd").key_name(KEY_SPACE) == "Space", "键名、鼠标键换成英文")
	farm.tell(Loc.t("ui.use.orchard_hint"))
	check(farm.message == "Chop fruit trees with an axe; press Right click / X to shake for fruit.", "译文里的输入占位也换成键位：%s" % farm.message)
	check(Loc.t("ui.no_such_key").begins_with("【") and Loc.missing.has("ui.no_such_key"), "查不到的键写成【键】并记下来")
	Loc.missing.erase("ui.no_such_key")
	check(farm.set_language("ja"), "换成日文")
	farm.binds.set_device("pad")
	farm.binds.note_pad("Sony DualSense Wireless Controller")
	check(farm.binds.prompt("interact") == "パッド ×", "日文的手柄提示")
	farm.show_menu("bag")
	var ja_tab: Button = farm.modal.find_child("tab_bag", true, false)
	check(ja_tab != null and ja_tab.text == "" and ja_tab.icon != null and ja_tab.tooltip_text == "持ち物", "日文索引贴也是图标，页名在鼠标提示里（2026-11-11 画面里少用文字）")
	farm._close_modal()
	check(Loc.t("ui.notebook.page.bag") == "持ち物" and Loc.wrap("err.shop_closed", "商店现在没有营业。") == "商店现在没有营业。", "日文有译文用日文，没有就回退简中")
	farm.binds.note_pad("Xbox Wireless Controller")
	farm.binds.set_device("keyboard")
	check(farm.set_language("zh") and Loc.t("ui.create.start") == "开始", "换回简中")
	# 2026-11-12：新补的错误码文字只放文本表（err.<错误码>）；两边都没有的给中性句，错误码只进日志。
	check(farm._error_text("out_of_stock") == "这一批货已经卖空啦。" and farm._error_text("tail_gap") == preload("res://runtime/localization.gd").t("err.tail_gap"), "只写在文本表里的错误码，简中从表里取")
	check(farm._error_text("no_such_code_here") == "这会儿做不了。" and farm._error_text("") == "这会儿做不了。", "没配文字的错误码：中性句，不显示错误码")
	check(farm._error_text("insufficient_money") == "钱不够。" and farm._error_text_zh("out_of_stock") == "", "字典里早先写的照旧；搬进文本表的不再留在代码里")
	var unlisted := 0
	for code in ["activity_busy", "stamina_full", "tool_not_owned", "insect_fallen", "exit_out_of_reach", "save_damaged", "arena_single_use", "unowned_pair", "map_already_started"]:
		if farm._error_text(code) == "这会儿做不了。" or "未完成" in farm._error_text(code): unlisted += 1
	check(unlisted == 0, "抽查的错误码都有自己的中文：%d 个没有" % unlisted)
	# 2026-11-13（28 天试玩）：失败提示带上下文——走近谁、哪家店几点开、没有的工具去找谁。
	var mayor: Dictionary = farm._character("npc.fujino_sohei")
	var far_text: String = farm._error_text_for("npc_out_of_reach", "talk", {"npc_id": "npc.fujino_sohei"})
	check(not mayor.is_empty() and far_text.contains(str(mayor.name)) and not far_text.contains("请走近一些"), "走近村民的提示说出是谁：%s" % far_text)
	if not mayor.is_empty() and str(mayor.get("area", "")) != farm.area:
		check(far_text.contains(farm.World.area_name(str(mayor.area))), "人不在这张图上时说在哪：%s" % far_text)
	farm.last_shop_id = "mira_grocery"
	var closed: String = farm._error_text_for("shop_closed", "buy", {})
	check(closed.contains("松原杂货店") and closed.contains("9:00") and closed.contains("17:00"), "店没开说店名和营业时间：%s" % closed)
	var net: String = farm._error_text_for("capture_net_required", "capture", {})
	check(net.contains("榊怜司") and net.contains("斗虫用品店") and net.contains("10:00"), "没网捉虫说去哪找谁：%s" % net)
	var rod: String = farm._error_text_for("tool_not_owned", "fish_start", {})
	check(rod.contains("滨野庄吉") and rod.contains("滨野渔具摊"), "没有钓竿说去哪领：%s" % rod)
	check(farm._error_text_for("no_wild_tree", "wild_chop", {}).contains("蝉时雨森林"), "砍不到树时说去哪找树")
	check(farm._error_text_for("insufficient_items", "sow", {}).contains("种子"), "播种缺种子说清是种子")
	check(farm._error_text_for("no_such_code_here", "talk", {}) == "这会儿做不了。", "没配文字的码照旧给中性句")

