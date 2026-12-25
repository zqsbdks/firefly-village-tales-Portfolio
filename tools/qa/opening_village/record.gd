extends SceneTree
## 录像（2026-11-16 开场下车以后那段）：开新档 → 终点站下车、村长迎接 → 樱坂指惊蛰宫 → 农场门口交信、交本子、翻扉页 →
## 第一晚进屋说累了、上床、黑屏 → 第 1 天早上醒来 → 走到爷爷木桌拉开抽屉 → 手账里出现“奶奶的手记”。
## 用法：Godot --path <工程> --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720 \
##   --write-movie x.avi --fixed-fps 30 --script res://tools/qa/opening_village/record.gd
var farm
var shown_at := -1.0
var clock := 0.0


func _initialize() -> void:
	call_deferred("_start")


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await process_frame
		t += 1.0 / 30.0
		clock += 1.0 / 30.0
		_drive()


## 下方对话框：每一页（换了窗口或翻了页就重新计时）停 3.2 秒按一次“继续”——字没出完时这一下先补全，下一下才翻页或关掉。
var page_key := ""
func _drive() -> void:
	root.size = Vector2i(1280, 720)
	if farm == null or not is_instance_valid(farm.modal) or farm.modal_kind != "dialogue":
		page_key = ""
		return
	var key := "%d:%d" % [farm.modal.get_instance_id(), farm._dialogue_page]
	if key != page_key:
		page_key = key
		shown_at = clock
	elif clock - shown_at > 3.2:
		shown_at = clock
		farm._cancel_modal()


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://rec_opening_village/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rec_opening_village/"))
	root.add_child(farm)
	await process_frame
	farm.pending_profile = {"name": "小满", "gender": "female", "farm": ""}
	print("REC 开新档 ", farm.start_new_game().get("ok", false))
	farm.session.autosave_path = "user://rec_opening_village/auto.json"
	farm._close_modal()
	var ov = load("res://ui/clear_farm/opening_village.gd").new()
	farm.opening_village = ov
	farm.add_child(ov)
	ov.run(farm)
	var t := 0.0
	while farm.opening_village != null or is_instance_valid(ov):
		if ov != null and is_instance_valid(ov) and ov.journal_open and farm.book_page == "flyleaf" and is_instance_valid(farm.modal):
			await _wait(5.0)
			print("REC 扉页")
			farm._journal_intro_close()
		await _wait(0.2)
		t += 0.2
		if t > 900.0: break
	print("REC 开场演完 ", snappedf(clock, 0.1), " 秒，在 ", farm.area, " ", farm.player.position)
	farm.insect_look_due = false
	farm.insect_look_asked = true
	await _wait(2.0)
	# 第 1 天：从床边走到爷爷的木桌旁（按方向键走），面朝木桌按互动键拉开抽屉
	var desk: Rect2i = farm.session.drawer_spot()
	var target := Vector2((desk.position.x + desk.size.x * 0.5) * 16.0, (desk.position.y + desk.size.y) * 16.0 + 7.0)  # 木桌正下方
	# 床在左上，木桌在 3,6、右边一格是爷爷的椅子：先往右走到椅子右边那一列，往下走过桌子那一行，再往左挪到桌子正下方
	var lane := (desk.position.x + desk.size.x + 2) * 16.0 + 8.0
	await _walk_to(Vector2(lane, farm.player.position.y))
	await _walk_to(Vector2(lane, target.y))
	await _walk_to(target)
	farm.player.facing = Vector2.UP
	farm.player.queue_redraw()
	await _wait(0.4)
	print("REC 互动点 ", farm._home_spot())
	farm.context_action()
	var t3 := 0.0
	while (is_instance_valid(farm.modal) and farm.modal_kind == "dialogue") or t3 < 0.5:
		await _wait(0.2)
		t3 += 0.2
		if t3 > 30.0: break
	print("REC 抽屉拉开 ", not farm.state.get("drawer", false))
	await _wait(2.5)
	farm.show_menu("handbook")
	await _wait(3.5)
	farm._close_modal()
	await _wait(0.6)
	print("REC 完 ", snappedf(clock, 0.1))
	quit()


## 按方向键走过去（先横后竖），发真的按键事件（WASD），和玩家自己走一样有走路帧、碰撞。
const KEYS := {"right": KEY_D, "left": KEY_A, "down": KEY_S, "up": KEY_W}
func _key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _walk_to(target: Vector2) -> void:
	for axis in [0, 1]:
		var guard := 0.0
		var held := -1
		while guard < 6.0:
			var d: float = target[axis] - farm.player.position[axis]
			if absf(d) < 2.0: break
			var code: int = (KEYS.right if d > 0 else KEYS.left) if axis == 0 else (KEYS.down if d > 0 else KEYS.up)
			if code != held or not farm.held_keys.has(code):
				if held >= 0: _key(held, false)
				_key(code, true)
				held = code
			await _wait(1.0 / 30.0)
			guard += 1.0 / 30.0
		if held >= 0: _key(held, false)
		await _wait(0.1)
