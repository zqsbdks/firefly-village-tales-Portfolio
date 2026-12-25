extends SceneTree
## 设置页逐项检查（2026-11-13 用户实测：标题画面打开的设置很多选项点了没用）。
## 标题画面里和游戏中各开一次，每一页每一项都用真实输入（鼠标点击、键盘、手柄）操作：改了立刻生效、写进 settings.cfg、
## 重开游戏读回，“恢复默认”有效。标题画面里原来 show_menu 开局前直接返回，设置页改了不重画、栏目切不动，这里守住。
const InputBindings = preload("res://ui/clear_farm/input_bindings.gd")
const GameSettings = preload("res://ui/clear_farm/game_settings.gd")
const FocusNav = preload("res://ui/components/focus_nav.gd")

var checks := 0
var failures := 0
var root_dir := "user://clear_farm_v18/settings_matrix_%d/" % OS.get_process_id()
var ctx := ""


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("[%s] %s" % [ctx, label])


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	root.size = Vector2i(1280, 720)
	for c in ["title", "game"]:
		if "--only=game" in OS.get_cmdline_user_args() and c != "game": continue
		if "--only=title" in OS.get_cmdline_user_args() and c != "title": continue
		ctx = c
		await run_context(c)
	Engine.max_fps = 0
	print("Clear farm settings matrix: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------- 输入和查找
func key_event(code: int, pressed := true, shift := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	event.shift_pressed = shift
	return event


func press_key(code: int, shift := false) -> void:
	root.push_input(key_event(code, true, shift))
	root.push_input(key_event(code, false, shift))
	await process_frame
	await process_frame


func press_pad(button: int) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		root.push_input(event)
	await process_frame
	await process_frame


func click(farm, b: Button) -> void:
	var sc: Node = b.get_parent()
	while sc != null and not sc is ScrollContainer: sc = sc.get_parent()
	if sc != null:
		(sc as ScrollContainer).ensure_control_visible(b)
		await process_frame
		await process_frame
	var pos: Vector2 = root.get_final_transform() * b.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion)
	await process_frame
	for pressed in [true, false]:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = pressed
		m.position = pos
		m.global_position = pos
		root.push_input(m)
	await process_frame
	await process_frame


func find_text(farm, prefix: String) -> Button:
	for b in farm.modal.find_children("*", "Button", true, false):
		if str(b.text).begins_with(prefix) and b.is_visible_in_tree(): return b
	return null


## 一行（名字、<、值、>）的两个按钮。
func stepper(farm, label: String) -> Array:
	for l in farm.modal.find_children("*", "Label", true, false):
		if str(l.text).begins_with(label) and l.get_parent() is HBoxContainer:
			var out := []
			for c in l.get_parent().get_children():
				if c is Button: out.append(c)
			if out.size() == 2: return out
	return []


## 一行开关（名字、按钮）。
func switch_of(farm, label: String) -> Button:
	for l in farm.modal.find_children("*", "Label", true, false):
		if str(l.text).begins_with(label) and l.get_parent() is HBoxContainer:
			for c in l.get_parent().get_children():
				if c is Button: return c
	return null


func cfg(farm) -> ConfigFile:
	var c := ConfigFile.new()
	c.load(farm.save_root + "settings.cfg")
	return c


func new_farm(tag: String):
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = root_dir + tag + "/"
	root.add_child(farm)
	for i in 4: await process_frame
	farm.set_process(false)
	farm.focused = true
	return farm


func free_farm(farm) -> void:
	farm.queue_free()
	await process_frame
	await process_frame


## 打开设置：标题画面从右上角设置按钮进，游戏中从手记进。
func open_settings(farm, section := "display") -> void:
	if ctx == "title":
		if farm.modal_kind != "start": farm.show_start_menu()
		await process_frame
		var gear: Button = farm.modal.find_child("title_settings", true, false)
		check(gear != null, "标题有设置按钮")
		await click(farm, gear)
		if farm.modal_kind == "start":  # 开机动画还在放：第一下点击只用来跳过它
			await click(farm, gear)
	else:
		farm.show_menu("settings")
	for i in 3: await process_frame
	check(farm.modal_kind == "book" and farm.book_page == "settings", "设置页开着（modal_kind=%s page=%s started=%s）" % [farm.modal_kind, farm.book_page, farm.started])
	await pick(farm, section)


## 左页点栏目（真实点击）。
func pick(farm, section: String) -> void:
	var names := {"display": "画面", "sound": "声音", "keys": "键盘", "pad": "手柄", "access": "无障碍", "other": "其他", "help": "提示与帮助"}
	var b := find_text(farm, names[section])
	check(b != null, "左页有“%s”栏" % names[section])
	if b != null: await click(farm, b)
	check(farm.book_pick == section, "点“%s”栏切得过去" % names[section])


func run_context(c: String) -> void:
	var farm = await new_farm(c)
	farm.settings.set_value("reduce_motion", true)
	farm._apply_option("reduce_motion")
	if c == "game":
		farm.start_new_game()
		farm._close_modal()
		await process_frame
	await open_settings(farm)
	await test_display(farm)
	await test_sound(farm)
	await test_keys(farm)
	await test_pad(farm)
	await test_access(farm)
	await test_other(farm)
	await test_help(farm)
	await test_keyboard_pad_nav(farm)
	farm = await test_persist_and_reset(farm)
	# 标题画面里的设置合上回标题
	if c == "title":
		farm._cancel_modal()
		await process_frame
		check(farm.modal_kind == "start", "标题：Esc 合上设置回到标题")
	await free_farm(farm)


# ---------------------------------------------------------------- 画面
func test_display(farm) -> void:
	await pick(farm, "display")
	var s = farm.settings
	var sw := switch_of(farm, "画面模式")
	check(sw != null and sw.text == "窗口", "画面模式默认窗口")
	if sw != null: await click(farm, sw)
	check(farm.fullscreen and cfg(farm).get_value("display", "fullscreen", false) == true, "点画面模式：切全屏并存进设置文件")
	check(switch_of(farm, "画面模式").text == "全屏", "点完页面重画，按钮写“全屏”")
	await click(farm, switch_of(farm, "画面模式"))
	check(not farm.fullscreen and cfg(farm).get_value("display", "fullscreen", true) == false, "再点切回窗口")
	var size_row := stepper(farm, "窗口大小")
	check(size_row.size() == 2 and size_row[0].disabled and not size_row[1].disabled, "窗口大小：默认 1280×720，只能往大")
	await click(farm, size_row[1])
	check(s.get_value("window_size") == Vector2i(1600, 900) and cfg(farm).get_value("display", "window_size") == Vector2i(1600, 900), "窗口大小点 > 变 1600×900 并保存")
	check(stepper(farm, "窗口大小")[1] != null and find_text(farm, "1600×900") == null and _label_exists(farm, "1600×900"), "页面上显示 1600×900")
	await click(farm, stepper(farm, "窗口大小")[0])
	check(s.get_value("window_size") == Vector2i(1280, 720), "窗口大小点 < 变回 1280×720")
	var scale_row := stepper(farm, "界面缩放")
	check(scale_row[1].disabled and not scale_row[0].disabled, "界面缩放：默认 100%，只能往小")
	await click(farm, scale_row[0])
	check(is_equal_approx(float(s.get_value("ui_scale")), 0.9) and is_equal_approx(farm.modal.scale.x, 0.9) and is_equal_approx(float(cfg(farm).get_value("display", "ui_scale")), 0.9), "界面缩放点 < 变 90%：手记真的缩了、已保存")
	var snap_sw := switch_of(farm, "像素整数缩放")
	check(snap_sw.text == "开" and root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER, "像素整数缩放默认开")
	await click(farm, snap_sw)
	check(not s.get_value("pixel_snap") and root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_FRACTIONAL and cfg(farm).get_value("display", "pixel_snap") == false, "像素整数缩放点一下关：拉伸方式真的换了")
	await click(farm, switch_of(farm, "垂直同步"))
	check(not s.get_value("vsync") and cfg(farm).get_value("display", "vsync") == false, "垂直同步点一下关并保存")
	var fps_row := stepper(farm, "帧率上限")
	check(fps_row[1].disabled, "帧率上限：默认不限，只能往小")
	await click(farm, fps_row[0])
	check(int(s.get_value("fps_cap")) == 144 and Engine.max_fps == 144 and int(cfg(farm).get_value("display", "fps_cap")) == 144, "帧率上限点 < 变 144：引擎帧率真的限了、已保存")
	await click(farm, stepper(farm, "帧率上限")[0])
	check(Engine.max_fps == 120, "再点 < 变 120")
	await click(farm, find_text(farm, "画面恢复默认"))
	check(s.get_value("window_size") == Vector2i(1280, 720) and is_equal_approx(float(s.get_value("ui_scale")), 1.0) and s.get_value("pixel_snap") and s.get_value("vsync") and int(s.get_value("fps_cap")) == 0, "画面恢复默认：各项回默认")
	check(Engine.max_fps == 0 and root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER and is_equal_approx(farm.modal.scale.x, 1.0) and not farm.fullscreen, "画面恢复默认：帧率、拉伸、手记缩放真的回去")
	check(is_equal_approx(float(cfg(farm).get_value("display", "ui_scale")), 1.0) and cfg(farm).get_value("display", "vsync") == true and int(cfg(farm).get_value("display", "fps_cap")) == 0, "画面恢复默认：设置文件也回默认")
	# 全屏后恢复默认回到窗口
	await click(farm, switch_of(farm, "画面模式"))
	check(farm.fullscreen, "再切全屏")
	await click(farm, find_text(farm, "画面恢复默认"))
	check(not farm.fullscreen and cfg(farm).get_value("display", "fullscreen", true) == false, "全屏时点画面恢复默认：回到窗口")
	# 窗口大小列表只列屏幕放得下的（无界面时全列）
	check(GameSettings.available_window_sizes().size() >= 1, "窗口大小列表至少有一档")


func _label_exists(farm, text: String) -> bool:
	for l in farm.modal.find_children("*", "Label", true, false):
		if str(l.text) == text: return true
	return false


# ---------------------------------------------------------------- 声音
func test_sound(farm) -> void:
	await pick(farm, "sound")
	var audio = farm.get_node_or_null("/root/Audio")
	check(audio != null, "声音：有音频管理")
	if audio == null: return
	var defaults: Dictionary = audio.DEFAULT_VOLUME
	for row in [["总音量", "Master"], ["音乐", "Music"], ["环境声", "Ambient"], ["音效", "SFX"], ["界面声", "UI"]]:
		var before := float(audio.volumes[row[1]])
		var buttons := stepper(farm, row[0])
		check(buttons.size() == 2, "声音：%s 一行有 < >" % row[0])
		if buttons.size() != 2: continue
		var use: Button = buttons[0] if not buttons[0].disabled else buttons[1]
		var want := clampf(snappedf(before + (-0.1 if use == buttons[0] else 0.1), 0.1), 0.0, 1.0)
		await click(farm, use)
		check(is_equal_approx(float(audio.volumes[row[1]]), want) and is_equal_approx(float(cfg(farm).get_value("audio", row[1])), want), "声音：%s 点一下变 %d%% 并保存" % [row[0], roundi(want * 100.0)])
	await click(farm, find_text(farm, "声音恢复默认"))
	var ok := true
	for bus in defaults:
		if not is_equal_approx(float(audio.volumes[bus]), float(defaults[bus])) or not is_equal_approx(float(cfg(farm).get_value("audio", bus)), float(defaults[bus])): ok = false
	check(ok, "声音恢复默认：五条音量和设置文件都回默认")


# ---------------------------------------------------------------- 键盘改键
func test_keys(farm) -> void:
	await pick(farm, "keys")
	var cell: Button = farm.modal.find_child("bind_keys_interact_0", true, false)
	check(cell != null and cell.text == "X", "键盘：查看互动第一格写 X")
	await click(farm, cell)
	check(farm.rebinding.get("action", "") == "interact" and farm.modal.find_child("bind_keys_interact_0", true, false).text == "按新键…", "点格子：等新键")
	await press_key(KEY_F7)
	check(farm.binds.keys.interact[0] == KEY_F7 and farm.modal.find_child("bind_keys_interact_0", true, false).text == "F7" and cfg(farm).get_value("keys", "interact")[0] == KEY_F7, "按 F7：改成 F7、页面重画、已保存")
	# 撞键：互换
	await click(farm, farm.modal.find_child("bind_keys_use_tool_0", true, false))
	await press_key(KEY_F7)
	check(not farm.bind_conflict.is_empty() and farm.bind_conflict.other == "interact", "按已被占用的键：提示冲突、不改")
	var swap := find_text(farm, "互换")
	check(swap != null and find_text(farm, "取消") != null, "冲突时页面上有“互换”“取消”")
	if swap != null: await click(farm, swap)
	check(farm.binds.keys.use_tool[0] == KEY_F7 and farm.binds.keys.interact[0] == KEY_C, "点互换：两个动作交换了键")
	# 取消改键、Esc 取消
	await click(farm, farm.modal.find_child("bind_keys_map_0", true, false))
	var cancel := find_text(farm, "取消")
	check(cancel != null, "改键等待时有“取消”按钮")
	if cancel != null: await click(farm, cancel)
	check(farm.rebinding.is_empty(), "点取消：不再等新键")
	await click(farm, farm.modal.find_child("bind_keys_map_0", true, false))
	await press_key(KEY_ESCAPE)
	check(farm.rebinding.is_empty() and farm.modal_kind == "book" and farm.binds.keys.map == [KEY_M], "Esc 只取消改键，不合上手记")
	# 清一格、第二格
	await click(farm, farm.modal.find_child("bind_keys_map_1", true, false))
	await press_key(KEY_N)
	check(farm.binds.keys.map == [KEY_M, KEY_N], "第二格也能改")
	await click(farm, farm.modal.find_child("bind_keys_map_1", true, false))
	await press_key(KEY_BACKSPACE)
	check(farm.binds.keys.map == [KEY_M], "退格清掉这一格")
	await click(farm, find_text(farm, "键盘恢复默认"))
	check(farm.binds.keys == InputBindings.default_keys() and cfg(farm).get_value("keys", "interact") == [KEY_X] and cfg(farm).get_value("keys", "use_tool") == [KEY_C, KEY_SPACE], "键盘恢复默认：键位和设置文件都回默认")


# ---------------------------------------------------------------- 手柄改键
func test_pad(farm) -> void:
	await pick(farm, "pad")
	var cell: Button = farm.modal.find_child("bind_pad_inventory_0", true, false)
	check(cell != null and cell.text == "Y", "手柄：背包第一格写 Y")
	await click(farm, cell)
	check(farm.rebinding.get("device", "") == "pad", "点手柄格子：等手柄键")
	await press_pad(JOY_BUTTON_MISC1)
	check(farm.rebinding.is_empty() and farm.binds.pad.inventory[0] == InputBindings.b(JOY_BUTTON_MISC1) and cfg(farm).get_value("pad", "inventory")[0] == InputBindings.b(JOY_BUTTON_MISC1), "按手柄键：改成新键并保存")
	var dz := stepper(farm, "摇杆死区")
	var before: float = farm.binds.deadzone
	await click(farm, dz[1])
	check(is_equal_approx(farm.binds.deadzone, snappedf(before + 0.1, 0.1)) and is_equal_approx(float(cfg(farm).get_value("pad_options", "deadzone")), farm.binds.deadzone), "摇杆死区点 > 加 10% 并保存")
	await click(farm, find_text(farm, "手柄恢复默认"))
	check(farm.binds.pad == InputBindings.default_pad() and is_equal_approx(farm.binds.deadzone, InputBindings.DEFAULT_DEADZONE) and is_equal_approx(float(cfg(farm).get_value("pad_options", "deadzone")), InputBindings.DEFAULT_DEADZONE), "手柄恢复默认：键位、死区、设置文件都回默认")


# ---------------------------------------------------------------- 无障碍
func test_access(farm) -> void:
	await pick(farm, "access")
	var s = farm.settings
	var ui_font := stepper(farm, "界面字号")
	await click(farm, ui_font[1])
	check(is_equal_approx(float(s.get_value("ui_font")), 1.15) and is_equal_approx(float(cfg(farm).get_value("access", "ui_font")), 1.15), "界面字号点 > 变大并保存")
	await click(farm, stepper(farm, "对话字号")[1])
	check(is_equal_approx(float(s.get_value("dialog_font")), 1.15), "对话字号点 > 变大")
	for row in [["震屏", "screen_shake", ""], ["减少闪烁", "reduce_flash", ""], ["减少动态效果", "reduce_motion", "reduce_motion_toggle"], ["跳过开场", "skip_opening", "skip_opening_toggle"], ["小游戏放慢", "minigame_slow", ""], ["走路键", "walk_toggle", ""]]:
		var b: Button = farm.modal.find_child(row[2], true, false) if row[2] != "" else switch_of(farm, row[0])
		check(b != null, "无障碍：有“%s”开关" % row[0])
		if b == null: continue
		var old = s.get_value(row[1])
		await click(farm, b)
		check(s.get_value(row[1]) == (not old) and cfg(farm).get_value("access" if row[1] != "skip_opening" else "progress", row[1]) == (not old), "无障碍：%s 点一下翻转并保存" % row[0])
	check(is_equal_approx(farm.weather_fx.flash_scale, 0.12) if farm.weather_fx != null else true, "减少闪烁：闪电真的变弱")
	check(farm.settings.minigame_scale() == GameSettings.SLOW_SCALE, "小游戏放慢真的生效")
	check(farm.modal.find_child("insect_look_toggle", true, false) == null, "可爱版暂停：无障碍里没有虫子画风开关（2026-11-22）")
	var mode := stepper(farm, "提示颜色")
	await click(farm, mode[1])
	check(s.get_value("color_mode") == "red_green" and cfg(farm).get_value("access", "color_mode") == "red_green", "提示颜色点 > 换红绿色弱并保存")
	await click(farm, find_text(farm, "无障碍恢复默认"))
	var ok := true
	for k in GameSettings.DEFAULTS:
		if GameSettings.DEFAULTS[k][0] == "access" and s.get_value(k) != GameSettings.DEFAULTS[k][1]: ok = false
	check(ok and not s.get_value("minigame_slow") and s.get_value("color_mode") == "normal", "无障碍恢复默认：各项回默认")
	check(cfg(farm).get_value("access", "color_mode") == "normal" and is_equal_approx(float(cfg(farm).get_value("access", "ui_font")), 1.0), "无障碍恢复默认：设置文件也回默认")
	farm.set_option("reduce_motion", true)  # 后面的点击要动画少


# ---------------------------------------------------------------- 其他
func test_other(farm) -> void:
	await pick(farm, "other")
	var speed := stepper(farm, "文字速度")
	await click(farm, speed[1])
	check(farm.text_speed_name() == "快" and is_equal_approx(float(cfg(farm).get_value("ui", "text_speed")), 60.0), "文字速度点 > 变快并保存")
	await click(farm, stepper(farm, "文字速度")[0])
	check(farm.text_speed_name() == "中", "文字速度点 < 变回中")
	var gore := switch_of(farm, "斗虫断肢")
	await click(farm, gore)
	check(not farm.show_gore and cfg(farm).get_value("battle", "gore") == false, "斗虫断肢体液点一下关并保存")
	await click(farm, stepper(farm, "文字速度")[0])
	await click(farm, find_text(farm, "其他恢复默认"))
	check(farm.text_speed_name() == "中" and farm.show_gore and is_equal_approx(float(cfg(farm).get_value("ui", "text_speed")), 32.0) and cfg(farm).get_value("battle", "gore") == true, "其他恢复默认：文字速度、断肢显示和设置文件都回默认")


# ---------------------------------------------------------------- 提示与帮助
func test_help(farm) -> void:
	await pick(farm, "help")
	var guide_sw := farm.modal.find_child("guide_toggle", true, false) as Button
	check(guide_sw != null, "提示与帮助：有新手提示开关")
	if guide_sw != null:
		var was: bool = farm.guide.enabled
		await click(farm, guide_sw)
		check(farm.guide.enabled == (not was), "新手提示点一下翻转")
		await click(farm, farm.modal.find_child("guide_toggle", true, false))
		check(farm.guide.enabled == was, "再点翻回来")
	var keys := farm.modal.find_child("key_help_toggle", true, false) as Button
	await click(farm, keys)
	check(farm.settings.get_value("key_help") and cfg(farm).get_value("access", "key_help") == true, "顶部按键说明点一下改常驻并保存")
	await click(farm, farm.modal.find_child("key_help_toggle", true, false))
	var cues := farm.modal.find_child("show_cues_toggle", true, false) as Button
	await click(farm, cues)
	check(farm.settings.get_value("show_cues") and cfg(farm).get_value("access", "show_cues") == true, "显示操作提示点一下打开并保存")
	await click(farm, farm.modal.find_child("show_cues_toggle", true, false))
	var reset := farm.modal.find_child("guide_reset", true, false) as Button
	check(reset != null, "提示与帮助：有“重新显示”按钮")
	if reset != null: await click(farm, reset)


# ---------------------------------------------------------------- 键盘、手柄导航
func focused_button(farm) -> Control:
	return FocusNav.current(farm.modal)


## 键盘：Tab / 方向键挪焦点，回车按下；改完焦点接回原位置。
func test_keyboard_pad_nav(farm) -> void:
	await pick(farm, "display")
	await click(farm, find_text(farm, "画面恢复默认"))
	check(focused_button(farm) == null, "鼠标点过之后没有残留焦点")
	await press_key(KEY_DOWN)
	check(focused_button(farm) != null and farm.kb_nav, "键盘：按下方向键，焦点落到第一个控件")
	# Tab 找到垂直同步那个开关
	var target := switch_of(farm, "垂直同步")
	var guard := 0
	while focused_button(farm) != target and guard < 40:
		await press_key(KEY_TAB)
		target = switch_of(farm, "垂直同步")
		guard += 1
	check(focused_button(farm) == target, "键盘：Tab 能挪到“垂直同步”（%d 下）" % guard)
	await press_key(KEY_ENTER)
	check(not farm.settings.get_value("vsync"), "键盘：回车按下“垂直同步”，关了")
	check(focused_button(farm) != null and farm.modal.is_ancestor_of(focused_button(farm)), "键盘：改完页面重画，焦点接回来")
	await press_key(KEY_SPACE)
	check(farm.settings.get_value("vsync"), "键盘：空格再按一下，开回来")
	# 方向键左右挪到帧率上限的 <，回车
	var fps := stepper(farm, "帧率上限")
	FocusNav.focus(fps[0])
	await press_key(KEY_ENTER)
	check(int(farm.settings.get_value("fps_cap")) == 144, "键盘：在帧率上限的 < 上按回车，变 144")
	await press_key(KEY_TAB, true)
	check(focused_button(farm) != null, "键盘：Shift+Tab 往前挪")
	# 翻页键在设置页里不翻到别的页；标题画面里更不能
	await press_key(KEY_RIGHT)
	check(farm.book_page == "settings", "键盘：左右键在设置页里挪焦点，不翻到别的页")
	await press_key(KEY_BRACKETRIGHT)
	check(farm.book_page == "settings" or ctx == "game", "标题画面里翻页键不会翻到别的页")
	if farm.book_page != "settings": await open_settings(farm)
	# 改键：键盘选格子、回车、按新键
	await pick(farm, "keys")
	FocusNav.focus(farm.modal.find_child("bind_keys_map_0", true, false))
	farm.kb_nav = true
	await press_key(KEY_ENTER)
	check(farm.rebinding.get("action", "") == "map", "键盘：在改键格子上按回车，开始等新键")
	await press_key(KEY_Y)
	check(farm.binds.keys.map[0] == KEY_Y, "键盘：按新键，改好")
	await click(farm, find_text(farm, "键盘恢复默认"))
	# 手柄
	await pick(farm, "display")
	farm.kb_nav = false
	if focused_button(farm) != null: farm.get_viewport().gui_release_focus()
	await press_pad(JOY_BUTTON_DPAD_DOWN)
	check(focused_button(farm) != null, "手柄：十字键下，焦点落到第一个控件")
	await press_pad(JOY_BUTTON_DPAD_RIGHT)  # 从左页的栏目挪到右页
	guard = 0
	target = switch_of(farm, "垂直同步")
	while focused_button(farm) != target and guard < 40:
		await press_pad(JOY_BUTTON_DPAD_DOWN)
		target = switch_of(farm, "垂直同步")
		guard += 1
	check(focused_button(farm) == target, "手柄：十字键能挪到“垂直同步”（%d 下）" % guard)
	await press_pad(JOY_BUTTON_A)
	check(not farm.settings.get_value("vsync"), "手柄：A 键按下“垂直同步”，关了")
	check(focused_button(farm) != null, "手柄：改完焦点还在")
	await press_pad(JOY_BUTTON_A)
	check(farm.settings.get_value("vsync"), "手柄：再按 A，开回来")
	# 手柄翻页键在标题画面里不翻页
	await press_pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(farm.book_page == "settings" or ctx == "game", "手柄：RB 在标题画面里不翻页")
	if farm.book_page != "settings": await open_settings(farm)
	await pick(farm, "display")
	await click(farm, find_text(farm, "画面恢复默认"))


# ---------------------------------------------------------------- 重开读回、恢复默认
func test_persist_and_reset(farm):
	# 改一批非默认值
	await pick(farm, "display")
	await click(farm, stepper(farm, "窗口大小")[1])
	await click(farm, stepper(farm, "界面缩放")[0])
	await click(farm, switch_of(farm, "像素整数缩放"))
	await click(farm, stepper(farm, "帧率上限")[0])
	await pick(farm, "sound")
	await click(farm, stepper(farm, "音乐")[0])
	await pick(farm, "keys")
	await click(farm, farm.modal.find_child("bind_keys_map_0", true, false))
	await press_key(KEY_Y)
	await pick(farm, "pad")
	await click(farm, stepper(farm, "摇杆死区")[1])
	await pick(farm, "access")
	await click(farm, stepper(farm, "界面字号")[1])
	await pick(farm, "other")
	await click(farm, stepper(farm, "文字速度")[1])
	var tag: String = farm.save_root
	var dead: float = farm.binds.deadzone
	await free_farm(farm)
	# 重开：全部读回
	var again = await new_farm(ctx)
	var s = again.settings
	check(s.get_value("window_size") == Vector2i(1600, 900) and is_equal_approx(float(s.get_value("ui_scale")), 0.9) and not s.get_value("pixel_snap") and int(s.get_value("fps_cap")) == 144, "重开读回：画面各项")
	check(Engine.max_fps == 144 and again.get_window().content_scale_stretch == Window.CONTENT_SCALE_STRETCH_FRACTIONAL, "重开读回：帧率上限、整数缩放真的生效")
	var audio = again.get_node_or_null("/root/Audio")
	check(audio != null and is_equal_approx(float(audio.volumes["Music"]), 0.6), "重开读回：音乐音量 60%")
	check(again.binds.keys.map[0] == KEY_Y and is_equal_approx(again.binds.deadzone, dead), "重开读回：键盘改键、摇杆死区")
	check(is_equal_approx(float(s.get_value("ui_font")), 1.15) and again.text_speed_name() == "快", "重开读回：无障碍、文字速度")
	# 重开后打开设置，页面上显示的值是读回来的
	farm = again
	if ctx == "game":
		farm.start_new_game()
		farm._close_modal()
		await process_frame
	farm.settings.set_value("reduce_motion", true)
	farm._apply_option("reduce_motion")
	await open_settings(farm, "display")
	check(_label_exists(farm, "1600×900") and _label_exists(farm, "90%") and _label_exists(farm, "144"), "重开后设置页显示读回的值")
	# 各栏恢复默认，设置文件也回默认
	await click(farm, find_text(farm, "画面恢复默认"))
	await pick(farm, "sound")
	await click(farm, find_text(farm, "声音恢复默认"))
	await pick(farm, "keys")
	await click(farm, find_text(farm, "键盘恢复默认"))
	await pick(farm, "pad")
	await click(farm, find_text(farm, "手柄恢复默认"))
	await pick(farm, "access")
	await click(farm, find_text(farm, "无障碍恢复默认"))
	await pick(farm, "other")
	await click(farm, find_text(farm, "其他恢复默认"))
	var c := cfg(farm)
	check(c.get_value("display", "window_size") == Vector2i(1280, 720) and int(c.get_value("display", "fps_cap")) == 0 and c.get_value("display", "pixel_snap") == true, "全部恢复默认后设置文件：画面")
	check(is_equal_approx(float(c.get_value("audio", "Music")), 0.7) and c.get_value("keys", "map") == [KEY_M] and is_equal_approx(float(c.get_value("pad_options", "deadzone")), InputBindings.DEFAULT_DEADZONE), "全部恢复默认后设置文件：声音、键位、死区")
	check(c.get_value("access", "insect_look") == "real" or c.get_value("access", "insect_look") == "" , "全部恢复默认后设置文件：虫子画风回默认")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tag + "settings.cfg"))
	return farm
