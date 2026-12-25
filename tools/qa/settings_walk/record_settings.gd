extends SceneTree
## 设置页操作录像（2026-11-13）：先在标题画面里、再在游戏中打开手记设置，每一页用真实的鼠标点击、键盘、手柄输入改一两项，
## 屏幕上画一个红点标出点击位置。设置存在独立的临时目录，不动玩家自己的设置文件。
## 录像：Godot_console --path . --resolution 1280x720 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/qa/settings_walk/record_settings.gd
## 转 MP4：ffmpeg -i 输出.avi -c:v libx264 -pix_fmt yuv420p -crf 26 -c:a aac 输出.mp4；原片放 .test_runs/，不进仓库。
const PAUSE := 0.55

var farm
var dot: ColorRect


func _initialize() -> void:
	call_deferred("_run")


func wait(seconds: float = PAUSE) -> void:
	await create_timer(seconds).timeout


func click(b: Button, hold := 0.0) -> void:
	var sc: Node = b.get_parent()
	while sc != null and not sc is ScrollContainer: sc = sc.get_parent()
	if sc != null:
		(sc as ScrollContainer).ensure_control_visible(b)
		await process_frame
		await process_frame
	var pos: Vector2 = root.get_final_transform() * b.get_global_rect().get_center()
	dot.position = pos / root.get_final_transform().get_scale() - dot.size / 2.0
	dot.visible = true
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion)
	await wait(0.25)
	for pressed in [true, false]:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = pressed
		m.position = pos
		m.global_position = pos
		root.push_input(m)
		await process_frame
	await wait(PAUSE + hold)
	dot.visible = false


func key(code: int) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = pressed
		root.push_input(e)
		await process_frame
	await wait()


func pad(button: int) -> void:
	for pressed in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = pressed
		root.push_input(e)
		await process_frame
	await wait()


func find_text(prefix: String) -> Button:
	for b in farm.modal.find_children("*", "Button", true, false):
		if str(b.text).begins_with(prefix) and b.is_visible_in_tree(): return b
	return null


func stepper(label: String) -> Array:
	for l in farm.modal.find_children("*", "Label", true, false):
		if str(l.text).begins_with(label) and l.get_parent() is HBoxContainer:
			var out := []
			for c in l.get_parent().get_children():
				if c is Button: out.append(c)
			if out.size() == 2: return out
	return []


func switch_of(label: String) -> Button:
	for l in farm.modal.find_children("*", "Label", true, false):
		if str(l.text).begins_with(label) and l.get_parent() is HBoxContainer:
			for c in l.get_parent().get_children():
				if c is Button: return c
	return null


func pick(name: String) -> void:
	await click(find_text(name))


## 把设置每一页过一遍，每页改一两项，最后点各页的“恢复默认”。
func tour(where: String) -> void:
	print("录像：", where, " —— 画面")
	await pick("画面")
	await click(switch_of("垂直同步"))
	await click(stepper("帧率上限")[0])
	await click(stepper("界面缩放")[0])
	await click(stepper("窗口大小")[1], 0.6)
	await click(stepper("窗口大小")[0])
	await click(find_text("画面恢复默认"), 0.4)
	print("录像：声音")
	await pick("声音")
	await click(stepper("总音量")[0])
	await click(stepper("音乐")[1])
	await click(find_text("声音恢复默认"))
	print("录像：键盘（鼠标点格子 + 按键改键）")
	await pick("键盘")
	await click(farm.modal.find_child("bind_keys_map_0", true, false))
	await key(KEY_F7)
	await click(find_text("键盘恢复默认"))
	print("录像：手柄（点格子 + 手柄键改键）")
	await pick("手柄")
	await click(farm.modal.find_child("bind_pad_inventory_0", true, false))
	await pad(JOY_BUTTON_MISC1)
	await click(stepper("摇杆死区")[1])
	await click(find_text("手柄恢复默认"))
	print("录像：无障碍")
	await pick("无障碍")
	await click(stepper("界面字号")[1])
	await click(switch_of("震屏"))
	await click(find_text("无障碍恢复默认"))
	print("录像：其他")
	await pick("其他")
	await click(stepper("文字速度")[1])
	await click(find_text("其他恢复默认"))
	print("录像：键盘上下键 + 回车操作（提示与帮助页）")
	await pick("提示与帮助")
	for i in 3: await key(KEY_TAB)
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	print("录像：手柄十字键 + A 操作")
	await pick("画面")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	for i in 4: await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	await click(find_text("画面恢复默认"))


func _run() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://settings_record_%d/" % OS.get_process_id()
	root.add_child(farm)
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	dot = ColorRect.new()
	dot.color = Color(1, 0.15, 0.1, 0.85)
	dot.size = Vector2(8, 8)
	dot.visible = false
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dot)
	await wait(2.0)
	farm.focused = true
	# 标题画面：点右上角设置（开机动画还在放时第一下只是跳过它）
	var gear: Button = farm.modal.find_child("title_settings", true, false)
	await click(gear)
	if farm.modal_kind == "start": await click(gear)
	await tour("标题画面")
	farm._cancel_modal()
	await wait(1.0)
	# 游戏中
	farm.start_new_game()
	farm._close_modal()
	await wait(1.0)
	farm.show_menu("settings")
	await wait(1.0)
	await tour("游戏中")
	farm._close_modal()
	await wait(1.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	quit()
