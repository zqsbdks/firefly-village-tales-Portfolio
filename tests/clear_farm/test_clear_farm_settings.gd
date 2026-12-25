extends SceneTree
## 设置补全（2026-11-09）：统一动作表的改键、冲突、恢复默认，键位存在 settings.cfg（不进存档）并能读回，
## 提示文字跟着键位走，手柄映射和改键，画面、声音、无障碍各项立即生效并保存；设置页六栏能翻、改键格子能点。
## 加 -- --capture（不带 --headless）时把设置页几栏截图存到 user:// 下并打印路径。
const InputBindings = preload("res://ui/clear_farm/input_bindings.gd")
const GameSettings = preload("res://ui/clear_farm/game_settings.gd")

var checks := 0
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()
var root_dir := "user://clear_farm_v18/settings_test_%d/" % OS.get_process_id()


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	if capture:
		root.position = Vector2i(-5000, -3000)
		root.size = Vector2i(1280, 720)
	test_bindings_table()
	await test_farm_bindings()
	await test_pad()
	await test_options()
	await test_page()
	Engine.max_fps = 0
	print("Clear farm settings: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func key(code: int, pressed := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	return event


func joy_button(button: int, pressed := true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	return event


func joy_axis(axis: int, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


func new_farm(tag: String):
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = root_dir + tag + "/"
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	return farm


func free_farm(farm) -> void:
	farm.queue_free()
	await process_frame


func cfg(farm) -> ConfigFile:
	var c := ConfigFile.new()
	c.load(farm.save_root + "settings.cfg")
	return c


## 动作表本身：默认没有冲突，撞键要提示，互换、清空、范围规则、读写。
func test_bindings_table() -> void:
	var b = InputBindings.new()
	check(b.conflicts().is_empty(), "默认键位和手柄没有冲突")
	check(b.action_of_key(KEY_C) == "use_tool" and b.action_of_key(KEY_SPACE) == "use_tool" and b.action_of_key(KEY_X) == "interact", "默认：C、空格用工具，X 察看互动")
	check(b.action_of_key(KEY_E) == "menu" and b.action_of_key(KEY_ESCAPE, ["book"]) == "menu", "手账键在地图上、手账里都生效")
	check(b.action_of_key(KEY_BRACKETLEFT) == "" and b.action_of_key(KEY_BRACKETLEFT, ["book"]) == "page_prev", "翻页键只在手账里生效")
	var r: Dictionary = b.bind("keys", "interact", 0, KEY_C)
	check(not r.ok and r.conflict == "use_tool" and b.keys.interact == [KEY_X] and KEY_C in b.keys.use_tool, "改成已被占的键：提示冲突，不改")
	r = b.bind("keys", "interact", 0, KEY_C, true)
	check(r.ok and r.swapped == "use_tool" and b.keys.interact == [KEY_C] and b.keys.use_tool == [KEY_X, KEY_SPACE], "选互换：两边交换这个键")
	check(b.conflicts().is_empty(), "互换后没有冲突")
	r = b.bind("keys", "page_next", 0, KEY_M)
	check(r.ok and b.action_of_key(KEY_M) == "map" and b.action_of_key(KEY_M, ["book"]) == "page_next", "手账翻页可以和地图上的动作共用一个键")
	r = b.bind("keys", "map", 0, KEY_E)
	check(not r.ok and r.conflict == "menu", "哪里都生效的手账键不能和别的共用")
	check(b.clear("keys", "menu", 0) and not b.clear("keys", "menu", 0) and b.keys.menu.size() == 1, "手账键至少留一个")
	r = b.bind("keys", "slot_prev", 1, KEY_Q)
	check(r.ok and b.keys.slot_prev == [KEY_Q], "空着的动作也能加键")
	var c := ConfigFile.new()
	b.save_to(c)
	var again = InputBindings.new()
	again.load_from(c)
	check(again.keys == b.keys and again.pad == b.pad, "键位写进设置文件再读回来一样")
	c.set_value("keys", "map", ["坏"])
	c.set_value("pad", "map", ["x:9"])
	again.load_from(c)
	check(again.keys.map == [KEY_M] and again.pad.map == InputBindings.default_pad().map, "设置文件里坏掉的键位退回默认")
	b.reset_keys()
	check(b.keys == InputBindings.default_keys(), "键盘恢复默认")
	check(b.fill("按 {key:interact} 坐船，{use_tool} 钓鱼") == "按 X 坐船，左键 / C 钓鱼", "文字里的动作换成当前键位")
	check(InputBindings.key_name(KEY_SPACE) == "空格" and InputBindings.pad_name("a:5:1") == "RT" and InputBindings.pad_name("b:0") == "A", "键名、手柄键名写中文 / Xbox 叫法")


## 界面里改键：等新键、Esc 取消、撞键提示后互换、存进 settings.cfg，新开游戏读回；按新键真的生效，提示跟着变。
func test_farm_bindings() -> void:
	var farm = await new_farm("binds")
	farm.start_new_game()
	farm._close_modal()
	farm.show_menu("settings")
	farm._book_pick("settings", "keys")
	farm.begin_rebind("keys", "map", 0)
	check(farm.rebinding.action == "map", "点格子开始等新键")
	farm._input(key(KEY_ESCAPE))
	check(farm.rebinding.is_empty() and farm.binds.keys.map == [KEY_M] and farm.modal_kind == "book", "Esc 只取消改键，不合上手账")
	farm.begin_rebind("keys", "map", 0)
	farm._input(key(KEY_N))
	check(farm.binds.keys.map == [KEY_N] and cfg(farm).get_value("keys", "map") == [KEY_N], "按新键就改好并存进设置文件")
	farm.begin_rebind("keys", "interact", 0)
	farm._input(key(KEY_C))
	check(not farm.bind_conflict.is_empty() and farm.bind_conflict.other == "use_tool" and farm.binds.keys.interact == [KEY_X], "撞上别的动作：先提示，不改")
	farm.resolve_conflict(true)
	check(farm.binds.keys.interact == [KEY_C] and farm.binds.keys.use_tool[0] == KEY_X and farm.settings_note.contains("用工具"), "选互换后两边交换")
	farm.begin_rebind("keys", "restore", 0)
	farm._input(key(KEY_T))
	farm._close_modal()
	# 新键生效、旧键不再管用
	farm._unhandled_input(key(KEY_N))
	check(farm.overview, "改过的地图键能打开全图")
	farm._unhandled_input(key(KEY_N))
	farm._unhandled_input(key(KEY_M))
	check(not farm.overview, "旧的地图键不再管用")
	# 提示文字跟着键位
	check(farm.binds.prompt("interact") == "右键 / C" and farm.binds.prompt("use_tool") == "左键 / X", "提示里的互动、用工具键换成新的")
	farm.tell(farm._error_text("already_tilled"))
	check(farm.message.contains("按 T 可恢复"), "错误提示里的恢复空地键跟着改：%s" % farm.message)
	farm._new_modal("测试", "{key:map} 看全图", "test", farm._close_modal)
	check(farm.modal_text.text == "N 看全图", "窗口说明里的键位占位符换成当前键")
	farm._close_modal()
	farm.show_menu("bag")
	var footer_ok := false
	for label in farm.modal.find_children("*", "Label", true, false):
		if str(label.text).begins_with("按 E 合上本子"): footer_ok = true  # 2026-11-12 手账改名《流萤手记》
	check(footer_ok, "手账页脚写当前的手账键")
	var help: Array = preload("res://ui/clear_farm/settings_page.gd").help_lines(farm)
	check(help[1].contains("右键 / C 察看互动") and help[2].contains("N 摊地图"), "设置页的按键说明从实际键位生成")
	farm._close_modal()
	var path: String = farm.save_root
	var saved: String = farm.current_save
	await free_farm(farm)
	# 重开游戏：键位还在；不进存档
	farm = await new_farm("binds")
	check(farm.binds.keys.map == [KEY_N] and farm.binds.keys.interact == [KEY_C] and farm.binds.keys.restore == [KEY_T], "新开游戏读回改过的键位")
	check(not FileAccess.file_exists(saved) or not FileAccess.get_file_as_string(saved).contains("\"keys\""), "键位不写进存档")
	farm.reset_bindings("keys")
	check(farm.binds.keys == InputBindings.default_keys() and cfg(farm).get_value("keys", "map") == [KEY_M], "键盘恢复默认并保存")
	await free_farm(farm)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + "settings.cfg"))


## 手柄：按钮、摇杆按动作表执行，提示换成手柄键；手柄也能改键、撞键提示。
func test_pad() -> void:
	var farm = await new_farm("pad")
	farm.start_new_game()
	farm._close_modal()
	var before: int = farm.hotbar_index
	farm._input(joy_button(JOY_BUTTON_RIGHT_SHOULDER))
	farm._input(joy_button(JOY_BUTTON_RIGHT_SHOULDER, false))
	check(farm.hotbar_index == (before + 1) % 12 or farm.hotbar_index == before + 1, "RB 选下一格")
	check(farm.binds.last_device == "pad" and farm.binds.prompt("interact") == "手柄 A", "用了手柄后提示写手柄键")
	farm._input(joy_axis(JOY_AXIS_LEFT_X, 0.9))
	check(farm._action_held("move_right") and not farm._action_held("move_left"), "左摇杆推右：在往右走")
	farm._input(joy_axis(JOY_AXIS_LEFT_X, 0.1))
	check(not farm._action_held("move_right"), "摇杆回中：停下")
	farm._input(joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	check(farm._walking(), "按住 RT 走路")
	farm._input(joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	farm._input(key(KEY_W))
	farm._input(key(KEY_W, false))
	check(farm.binds.last_device == "keyboard" and farm.binds.prompt("interact") == "右键 / X", "换回键盘后提示写键盘键")
	farm.show_menu("settings")
	farm._book_pick("settings", "pad")
	farm.begin_rebind("pad", "interact", 0)
	farm._input(joy_button(JOY_BUTTON_Y))
	check(farm.bind_conflict.get("other", "") == "inventory", "手柄改到 Y：和背包撞键，先提示")
	farm.resolve_conflict(true)
	check(farm.binds.pad.interact[0] == "b:3" and farm.binds.pad.inventory[0] == "b:0" and cfg(farm).get_value("pad", "interact")[0] == "b:3", "手柄互换后保存")
	farm.step_deadzone(1)
	check(absf(farm.binds.deadzone - 0.6) < 0.01 and absf(float(cfg(farm).get_value("pad_options", "deadzone")) - 0.6) < 0.01, "摇杆死区能调并保存")
	farm.reset_bindings("pad")
	check(farm.binds.pad == InputBindings.default_pad() and absf(farm.binds.deadzone - 0.5) < 0.01, "手柄恢复默认")
	farm._close_modal()
	await free_farm(farm)


## 画面、声音、无障碍：改了立刻生效并存文件，重开读回。
func test_options() -> void:
	var farm = await new_farm("options")
	farm.start_new_game()
	farm._close_modal()
	var audio = farm.get_node_or_null("/root/Audio")
	if audio != null:
		var master := float(audio.volumes.get("Master", 1.0))
		farm.step_volume("Master", -1)
		check(absf(float(audio.volumes.Master) - (master - 0.1)) < 0.01 and absf(float(cfg(farm).get_value("audio", "Master")) - (master - 0.1)) < 0.01, "总音量能减一档并保存")
		farm.step_volume("Music", 1)
		farm.step_volume("Music", 1)
		check(float(audio.volumes.Music) <= 1.0 and float(audio.volumes.Music) >= 0.89, "音乐音量能加，最多 100%")
		farm.step_volume("Master", 1)
	farm.toggle_option("pixel_snap")
	check(farm.get_window().content_scale_stretch == Window.CONTENT_SCALE_STRETCH_FRACTIONAL and cfg(farm).get_value("display", "pixel_snap") == false, "关掉像素整数缩放：画面铺满窗口")
	farm.toggle_option("pixel_snap")
	check(farm.get_window().content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER, "打开整数缩放")
	farm.step_option("fps_cap", GameSettings.FPS_CAPS, -1)
	check(Engine.max_fps == 144 and cfg(farm).get_value("display", "fps_cap") == 144, "帧率上限从不限调到 144：立即生效")
	farm.set_option("fps_cap", 0)
	farm.step_option("window_size", GameSettings.WINDOW_SIZES, 1)
	check(farm.settings.get_value("window_size") == Vector2i(1600, 900), "窗口大小能换一档")
	farm.toggle_option("vsync")
	check(cfg(farm).get_value("display", "vsync") == false, "垂直同步开关保存")
	farm.set_option("ui_scale", 0.8)
	farm.show_menu("settings")
	check(farm.modal.scale.is_equal_approx(Vector2(0.8, 0.8)) and farm.modal.position.x > 0, "界面缩放：手账按比例缩小居中")
	var shade = farm.modal.get_child(0)
	check(shade is ColorRect and shade.offset_left < 0 and shade.offset_right > 0, "缩小后暗幕照样铺满")
	farm._close_modal()
	farm.set_option("ui_scale", 1.0)
	# 字号
	farm.set_option("ui_font", 1.3)
	var sized: Label = farm._label("字", 10)
	check(sized.get_theme_font_size("font_size") == 13, "界面字号放大到特大")
	sized.free()
	farm.set_option("dialog_font", 1.3)
	farm._new_modal("聊天", "你好", "dialogue", farm._close_modal)
	check(farm.modal_text.get_theme_font_size("font_size") == 14, "对话字号放大")
	farm._close_modal()
	# 震屏
	# 2026-11-15 起砍果树的震屏归打击感（hit_feel 的冲击量），不再另起镜头动画
	farm.hit_feel = null
	farm.set_option("screen_shake", false)
	# 2026-11-16：砍果树的反馈从 _impact_shake 挪到了 _fruit_tree_feel（打击感会话），这里跟着调新入口
	farm._fruit_tree_feel("tree_chop", {"ok": true, "result": {"tree_chop": {"removed": true}}})
	check(farm.hit_feel == null or farm.hit_feel.impact == 0.0, "关掉震屏：砍倒树不晃镜头")
	farm.set_option("screen_shake", true)
	farm._fruit_tree_feel("tree_chop", {"ok": true, "result": {"tree_chop": {"removed": true}}})
	check(farm.hit_feel != null and farm.hit_feel.impact > 0.0, "打开震屏：砍倒树晃一下")
	# 闪烁、放慢、走路切换、色弱
	farm.toggle_option("reduce_flash")
	check(is_equal_approx(farm.weather_fx.flash_scale, 0.12), "减少闪烁：闪电只微微一亮")
	farm.toggle_option("minigame_slow")
	check(is_equal_approx(farm.settings.minigame_scale(), GameSettings.SLOW_SCALE), "小游戏放慢：时钟走七成")
	farm.toggle_option("walk_toggle")
	farm._unhandled_input(key(KEY_SHIFT))
	farm._input(key(KEY_SHIFT, false))
	check(farm._walking(), "走路改成按一下切换：松手后还在走")
	farm._unhandled_input(key(KEY_SHIFT))
	check(not farm._walking(), "再按一下变回跑")
	farm.step_option("color_mode", GameSettings.COLOR_ORDER, 1)
	check(farm.settings.get_value("color_mode") == "red_green" and farm.settings.good_color() == Color("3b8bd9") and farm.settings.marks_bad(), "提示颜色换成红绿色弱：蓝、橙，另画叉")
	farm._toggle_grid()
	farm.grid_overlay.queue_redraw()
	await process_frame
	await process_frame
	check(farm.grid_enabled and farm.last_grid_cell_count > 0, "色弱模式下网格照样画")
	farm._toggle_grid()
	await free_farm(farm)
	farm = await new_farm("options")
	check(farm.settings.get_value("color_mode") == "red_green" and farm.settings.get_value("walk_toggle") and farm.settings.get_value("minigame_slow") and farm.settings.get_value("reduce_flash") and is_equal_approx(farm.weather_fx.flash_scale, 0.12), "重开读回无障碍设置")
	check(is_equal_approx(float(farm.settings.get_value("ui_font")), 1.3) and farm.settings.get_value("window_size") == Vector2i(1600, 900), "重开读回字号、窗口大小")
	farm.reset_display_access("access")
	check(farm.settings.get_value("color_mode") == "normal" and not farm.settings.get_value("walk_toggle"), "无障碍恢复默认")
	farm.reset_display_access("display")
	await free_farm(farm)


func find_button(farm, prefix: String) -> Button:
	for b in farm.modal.find_children("*", "Button", true, false):
		if str(b.text).begins_with(prefix): return b
	return null


func shoot(farm, label: String) -> void:
	for i in 3: await process_frame
	if not capture: return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := root_dir + "settings_" + label + ".png"
	image.save_png(path)
	print("CAPTURE " + ProjectSettings.globalize_path(path))


## 设置页：左页六栏、右页选项；改键格子点了就等新键；各栏都能打开不报错。
func test_page() -> void:
	var farm = await new_farm("page")
	farm.start_new_game()
	farm._close_modal()
	farm.show_menu("settings")
	for name in ["画面", "声音", "键盘", "手柄", "无障碍", "其他"]:
		check(find_button(farm, name) != null, "设置左页有“%s”栏" % name)
	check(find_button(farm, "窗口") != null and find_button(farm, "画面恢复默认") != null, "默认打开画面栏")
	await shoot(farm, "display")
	for section in ["sound", "keys", "pad", "access", "other"]:
		farm._book_pick("settings", section)
		check(farm.modal_kind == "book" and farm.book_page == "settings" and farm.book_pick == section, "设置栏 %s 能打开" % section)
		await shoot(farm, section)
	farm._book_pick("settings", "keys")
	var cell: Button = farm.modal.find_child("bind_keys_interact_0", true, false)
	check(cell != null and cell.text == "X", "键盘栏：查看互动第一格写 X")
	if cell != null: cell.pressed.emit()
	cell = farm.modal.find_child("bind_keys_interact_0", true, false)
	check(farm.rebinding.get("action", "") == "interact" and cell != null and cell.text == "按新键…", "点格子后显示“按新键…”")
	await shoot(farm, "keys_waiting")
	farm._input(key(KEY_ESCAPE))
	farm._book_pick("settings", "sound")
	var minus := find_button(farm, "<")
	check(minus != null, "声音栏有减小按钮")
	farm._book_pick("settings", "keys")
	farm.begin_rebind("keys", "map", 0)
	farm.show_menu("bag")
	check(farm.rebinding.is_empty(), "翻到别的页就不再等新键")
	farm._close_modal()
	await free_farm(farm)
	for tag in ["page", "options", "pad"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(root_dir + tag + "/settings.cfg"))
