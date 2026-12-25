extends SceneTree
## 路线图 M3-01（2026-11-10）：原来只能用鼠标或键盘的流程，手柄也能走通——
## 起名字用屏幕键盘（十字键挪、A 打字、X 退格、B 关上、换页、完成）；剧情选项十字键挑、A 选定、B 不替你选；
## 马戏团猜杯左右挑、A 掀开；翻石头摇杆挪手、按住 A 慢慢拖开（不算太猛）、把手挪到虫上按 A 抓；矿洞十字键挑矿点和按钮、A 敲。
## 键盘方向键、确认键也能做这些；提示按设备写。
const FocusNav = preload("res://ui/components/focus_nav.gd")
const FestivalGameView = preload("res://ui/clear_farm/festival_game_view.gd")
const MineView = preload("res://ui/clear_farm/mine_view.gd")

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
	farm.save_root = "user://clear_farm_v18/gamepad_flows_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false  # 首周便签不掺和
	await test_screen_keyboard()
	farm.start_new_game()
	farm._close_modal()
	await test_story_choice()
	await test_story_skip()
	await test_cups()
	await test_investigate()
	await test_mine()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm gamepad flows: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func press(button: int, down := true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	farm._input(event)


func pad(button: int) -> void:
	press(button)
	press(button, false)
	await process_frame
	await process_frame


func stick_x(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	farm._input(event)


func key(code: int, down := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	return event


func focused() -> Control:
	return root.gui_get_focus_owner()


func test_screen_keyboard() -> void:
	farm.show_create_character()
	await process_frame  # 本子页排好版再按（2026-11-12 三页改版）
	await pad(JOY_BUTTON_DPAD_UP)  # 创建人物页一打开名字框就有焦点（键盘直接能打字），往上没有别的控件、停在名字框
	check(focused() == farm.create_name_edit, "焦点在名字输入框：%s" % (str(focused().name) if focused() != null else "无"))
	await pad(JOY_BUTTON_A)
	var kb = farm.screen_keyboard
	check(is_instance_valid(kb) and focused() != null and kb.is_ancestor_of(focused()), "在输入框上按 A：打开屏幕键盘，焦点在键盘里")
	check(kb._hint().contains("手柄 A") and kb._hint().contains("手柄 X"), "键盘提示写手柄键：%s" % kb._hint())
	await pad(JOY_BUTTON_A)
	check(farm.create_name_edit.text == "小", "A 打第一个字：%s" % farm.create_name_edit.text)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	check(farm.create_name_edit.text == "小阿", "右挪一格再按 A：%s" % farm.create_name_edit.text)
	await pad(JOY_BUTTON_X)
	check(farm.create_name_edit.text == "小", "X 退格")
	await pad(JOY_BUTTON_B)
	check(not is_instance_valid(farm.screen_keyboard) and farm.modal_kind == "create" and focused() == farm.create_name_edit, "B 只关键盘，建人物窗口还在，焦点回到输入框")
	await pad(JOY_BUTTON_A)
	kb = farm.screen_keyboard
	FocusNav.focus(kb.find_child("kb_page", true, false))
	await pad(JOY_BUTTON_A)
	await process_frame
	check(kb.page == 1 and focused() != null and str(focused().text) == "A", "换到字母数字页，焦点落到 A")
	await pad(JOY_BUTTON_A)
	for i in 10: await pad(JOY_BUTTON_A)
	check(farm.create_name_edit.text.length() == 8 and farm.create_name_edit.text.begins_with("小A"), "打字不超过名字的 8 个字：%s" % farm.create_name_edit.text)
	FocusNav.focus(kb.find_child("kb_done", true, false))
	await pad(JOY_BUTTON_A)
	check(not is_instance_valid(farm.screen_keyboard) and focused() == farm.create_name_edit, "按完成关上键盘")
	farm._close_modal()


func test_story_choice() -> void:
	var data := {"title": "测试选项", "npc": "", "heart": 0, "lines": [
		{"t": "say", "name": "村长", "text": "问你一件事。"},
		{"t": "choice", "options": [{"text": "好啊", "lines": [{"t": "say", "name": "村长", "text": "那就好。"}]},
			{"text": "再说吧", "lines": [{"t": "say", "name": "村长", "text": "也行。"}]}]},
		{"t": "say", "name": "村长", "text": "就这样。"}]}
	farm.binds.set_device("pad")
	farm.play_story("test.pad_choice", data)
	var view = farm.story_view
	check(is_instance_valid(view), "剧情开演")
	for i in 10:
		if view.waiting_choice: break
		press(JOY_BUTTON_A)
		press(JOY_BUTTON_A, false)
	check(view.waiting_choice and focused() != null and focused().name == "option_0", "A 翻到选项，用手柄时焦点先在第一句")
	check(view.hint_label.text.contains("手柄 A"), "选项提示写手柄键：%s" % view.hint_label.text)
	press(JOY_BUTTON_B)
	press(JOY_BUTTON_B, false)
	check(view.waiting_choice and view.choices.is_empty(), "B 不替你选")
	press(JOY_BUTTON_DPAD_DOWN)
	press(JOY_BUTTON_DPAD_DOWN, false)
	check(focused() != null and focused().name == "option_1", "十字键挪到第二句")
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_A, false)
	check(view.choices == [1] and not view.waiting_choice, "A 选定第二句")
	if is_instance_valid(view): view.queue_free()
	await process_frame
	# 键盘：方向键挑、回车选定
	farm.binds.set_device("keyboard")
	farm.play_story("test.key_choice", data)
	view = farm.story_view
	for i in 10:
		if view.waiting_choice: break
		view._input(key(KEY_SPACE))
	view._input(key(KEY_DOWN))
	view._input(key(KEY_DOWN))
	view._input(key(KEY_ENTER))
	check(view.choices == [1], "键盘方向键挑、回车选定")
	if is_instance_valid(view): view.queue_free()
	await process_frame


## 整段跳过（2026-11-11 主线报告：开场 23 句、隐藏结局 34 句只能一句句点）：长按 Esc（手柄长按 Back）跳到选项停下、不替你选；
## 点一下 Esc 照旧翻一句；右上角“跳过”点两下也行。
func test_story_skip() -> void:
	var data := {"title": "测试跳过", "npc": "", "heart": 0, "lines": [
		{"t": "say", "name": "村长", "text": "第一句。"}, {"t": "narr", "text": "第二句。"}, {"t": "say", "name": "村长", "text": "第三句。"},
		{"t": "choice", "options": [{"text": "好啊", "lines": [{"t": "say", "name": "村长", "text": "那就好。"}]}, {"text": "再说吧", "lines": []}]},
		{"t": "say", "name": "村长", "text": "第四句。"}, {"t": "say", "name": "村长", "text": "第五句。"}]}
	farm.binds.set_device("keyboard")
	farm.play_story("test.skip", data)
	var view = farm.story_view
	check(is_instance_valid(view) and view.hint_label.text.contains("长按 Esc 跳过"), "每句下面写怎么跳过：%s" % view.hint_label.text)
	var before: int = view.shown
	view._input(key(KEY_ESCAPE))
	view._input(key(KEY_ESCAPE, false))
	check(view.shown == before + 1 and not view.waiting_choice, "点一下 Esc 照旧翻一句")
	view._input(key(KEY_ESCAPE))
	view._skip_tick(1.0)
	check(view.waiting_choice and view.choices.is_empty(), "长按 Esc 跳到选项停下，不替你选")
	view._input(key(KEY_ESCAPE, false))
	view.choose(0)
	view._skip_pressed()
	check(view.skip_button.text.contains("再点"), "右上角“跳过”先问一下")
	view._skip_pressed()
	check(view.queue.is_empty() and not view.waiting_choice and view.choices == [0], "再点一下跳到演完，选过的照算")
	if is_instance_valid(view): view.queue_free()
	await process_frame
	# 手柄：长按 Back 跳过
	farm.binds.set_device("pad")
	farm.play_story("test.skip_pad", data)
	view = farm.story_view
	check(view.hint_label.text.contains("长按 Back"), "手柄写长按 Back 跳过")
	view.input_action("journal", true)
	view._skip_tick(1.0)
	check(view.waiting_choice, "手柄长按 Back 跳到选项")
	view.input_action("journal", false)
	if is_instance_valid(view): view.queue_free()
	await process_frame
	farm.binds.set_device("keyboard")


func test_cups() -> void:
	farm.binds.set_device("pad")
	var view = FestivalGameView.new()
	farm.canvas.add_child(view)
	view.setup(farm, "circus", false)
	farm.festival_view = view
	view.phase = "flower_pick"
	view.cups = [0, 1, 2]
	view.flower = 2
	view.cup_sel = 1
	check(view._pick_hint().contains("手柄"), "猜杯提示写手柄键")
	press(JOY_BUTTON_DPAD_RIGHT)
	press(JOY_BUTTON_DPAD_RIGHT, false)
	check(view.cup_sel == 2, "右挑到第三个杯子")
	var before: int = view.scores.size()
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_A, false)
	check(view.picked == 2 and view.scores.size() == before + 1 and int(view.scores[-1]) == 10, "A 掀开第三个杯子，猜中得分")
	view.phase = "flower_pick"
	view.cup_sel = 0
	view._input(key(KEY_RIGHT))
	view._input(key(KEY_ENTER))
	check(view.picked == 1, "键盘方向键挑、回车掀开")
	farm.festival_view = null
	view.queue_free()
	await process_frame


func test_investigate() -> void:
	farm.binds.set_device("pad")
	farm.guide.enabled = true  # 第一次用手柄翻石头的提示跟着新手提示开关走
	farm.guide.seen.erase("pad_search")
	farm.investigate("stone", "pad_test_stone")
	var view = farm.investigate_view
	check(is_instance_valid(view) and view.kind == "stone", "翻石头近景打开")
	check(view._prompt().contains("手柄 X"), "近景提示写手柄键：%s" % view._prompt())
	press(JOY_BUTTON_X)
	check(view.dragging and view.pointer == "pad", "按住 X 等于按住鼠标")
	check(view.note.contains("轻推摇杆") and farm.guide.seen.has("pad_search"), "第一次用手柄翻：提示轻推摇杆：%s" % view.note)
	stick_x(0.6)
	var start: float = view.stone_offset.length()
	var cleared := false
	for i in 80:
		view._process(0.1)
		if view.state != "covering":
			cleared = true
			break
	check(cleared and view.stone_offset.length() >= view.STONE_CLEAR - 1.0 and view.rough == 0, "轻推摇杆把石头慢慢挪开，不算太猛（挪了 %.0f，猛了 %d 次）" % [view.stone_offset.length() - start, view.rough])
	check(view.cursor.distance_to(view.stone_offset) < 40.0, "拖的时候手跟着石头走")
	var walker: Vector2 = farm.player.position
	farm._process(0.1)
	check(farm.player.position == walker, "近景开着时推摇杆，人物不在背后走")
	stick_x(0.0)
	press(JOY_BUTTON_X, false)
	await process_frame
	await process_frame
	# 摇杆推满拖：和鼠标猛拉一样算太猛；第二次打开不再提示
	farm.investigate("stone", "pad_rough_stone")
	view = farm.investigate_view
	press(JOY_BUTTON_X)
	check(view.note == "", "提示过一次就不再提示")
	stick_x(1.0)
	for i in 8: view._process(0.1)
	check(view.rough >= view.FAST_LIMIT and view.note.contains(preload("res://runtime/localization.gd").t("ui.investigate.too_rough")), "摇杆推满拖动算太猛：猛了 %d 次" % view.rough)
	stick_x(0.0)
	press(JOY_BUTTON_X, false)
	view._unhandled_key_input(key(KEY_ESCAPE))
	await process_frame
	await process_frame
	# 十字键拖：慢，但不会太猛
	farm.investigate("stone", "pad_dpad_stone")
	view = farm.investigate_view
	press(JOY_BUTTON_X)
	press(JOY_BUTTON_DPAD_RIGHT)
	var dpad_start: Vector2 = view.stone_offset
	for i in 10: view._process(0.1)
	var dpad_moved: float = view.stone_offset.distance_to(dpad_start)
	check(dpad_moved > 20.0 and dpad_moved < 60.0 and view.rough == 0, "十字键拖得慢、不算太猛（一秒挪了 %.0f）" % dpad_moved)
	press(JOY_BUTTON_DPAD_RIGHT, false)
	press(JOY_BUTTON_X, false)
	view._unhandled_key_input(key(KEY_ESCAPE))
	await process_frame
	await process_frame
	# 抓虫：手不在虫上按 A 不算，挪过去再按才抓
	farm.investigate("stone", "pad_test_stone2")
	view = farm.investigate_view
	view.state = "revealed"
	view.insect_name = "测试虫"
	view.insect_at = Vector2(80, 0)
	view.pointer = "pad"
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_A, false)
	check(view.state == "revealed", "手离虫太远：按 A 抓不到，虫还在")
	stick_x(0.9)
	for i in 10:
		view._move_pointer(0.05)
		if view.cursor.distance_to(view.insect_at) <= view.CATCH_RADIUS: break
	stick_x(0.0)
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_A, false)
	check(view.state == "done", "把手挪到虫上按 A：去抓（结果由会话定）")
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_A, false)
	check(view.is_queued_for_deletion() or not is_instance_valid(view), "再按 A 关上近景")
	await process_frame
	await process_frame
	# 键盘也能拖
	farm.investigate("stone", "key_test_stone")
	view = farm.investigate_view
	view._unhandled_key_input(key(KEY_C))
	check(view.dragging and view.pointer == "pad", "键盘按住用工具键也能拖")
	view._unhandled_key_input(key(KEY_C, false))
	check(not view.dragging, "松开就停")
	view._unhandled_key_input(key(KEY_ESCAPE))
	await process_frame
	await process_frame


func test_mine() -> void:
	farm.binds.set_device("pad")
	var nodes := []
	for i in 20: nodes.append({"index": i, "kind": "stone", "name": "石头", "art": "mine_stone", "hits": 0, "durability": 2, "broken": i == 0, "level": 0})
	var view = MineView.new()
	view.farm = farm
	view.status = {"floor": 1, "title": "试炼之窟", "nodes": nodes, "ladder": false, "trial": ""}
	var layer := CanvasLayer.new()
	farm.add_child(layer)
	layer.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	farm.investigate_view = view
	check(view._hint().contains("手柄"), "矿洞提示写手柄键：%s" % view._hint())
	press(JOY_BUTTON_DPAD_DOWN)
	check(view.sel == 1, "第一下落到第一块没碎的矿点（跳过碎的）")
	press(JOY_BUTTON_DPAD_RIGHT)
	press(JOY_BUTTON_DPAD_DOWN)
	check(view.sel == 7, "十字键在矿点之间挪：%d" % view.sel)
	for i in 3: press(JOY_BUTTON_DPAD_DOWN)
	check(view.sel == 100, "最下面一行往下到按钮：%d" % view.sel)
	press(JOY_BUTTON_DPAD_UP)
	check(view.sel >= 15 and view.sel < 20, "按钮往上回到最后一行矿点：%d" % view.sel)
	view._unhandled_key_input(key(KEY_A))
	check(view.sel >= 15 and view.sel < 20, "键盘方向键也能挑")
	var before: String = view.note
	press(JOY_BUTTON_A)
	check(view.note != before and view.note != "", "A 敲选中的矿点（不在洞里时会话报错）：%s" % view.note)
	farm.investigate_view = null
	layer.queue_free()
	await process_frame
