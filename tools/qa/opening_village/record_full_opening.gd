extends SceneTree
## 录像（2026-11-22 开场视频接进游戏）：走真实流程——起好名字开新游戏 → 开场视频（40 秒）→ 终点站到站、村长迎接 → 樱坂 →
## 农场门口交信、交本子、翻扉页 → 第一晚 → 第 1 天早上醒来，再录 3 秒收。到村以后的对话每页停 3.2 秒自动按“继续”（同 record.gd）。
## 和 F:/gg_api/gemini_work/opening_sample/全片/成片/开场加到站完整版.mp4 对比用（那一版是视频后期接上到站录像拼的）。
## 用法：Godot --path <工程> --position -6000,-6000 --resolution 1920x1080 --write-movie x.avi --fixed-fps 30 \
##   --script res://tools/qa/opening_village/record_full_opening.gd [-- skip_at=<秒>]
## skip_at：视频放到这一秒时按一下空格，录“点一下跳过整段开场”的效果（跳过后直接进第 1 天早上，再录 6 秒收）。
const FPS := 30.0
const SIZE := Vector2i(1920, 1080)
var farm
var clock := 0.0
var skip_at := -1.0
var shown_at := -1.0
var page_key := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("skip_at="): skip_at = float(a.substr(8))
	root.size = SIZE
	call_deferred("_start")


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await process_frame
		t += 1.0 / FPS
		clock += 1.0 / FPS
		_drive()


## 窗口一直按 1920×1080（游戏启动会把窗口改回设置里的大小）；下方对话框每一页停 3.2 秒按一次“继续”。
func _drive() -> void:
	root.size = SIZE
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
	farm.save_root = "user://rec_opening_full/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rec_opening_full/"))
	root.add_child(farm)
	await _wait(1.0)
	print("REC 跳过开场动画的设置 ", farm.settings.get_value("skip_opening"))
	# 和创建人物页点“开始”一样：记下名字、性别，走带开场的开局
	farm.pending_profile = {"name": "小满", "gender": "female", "farm": ""}
	farm._start_with_opening()
	print("REC 开场视频在放 ", is_instance_valid(farm.opening_view), " ", snappedf(clock, 0.1), " 秒")
	var t := 0.0
	var pressed := false
	while is_instance_valid(farm.opening_view) and t < 80.0:
		await _wait(0.1)
		t += 0.1
		if skip_at >= 0.0 and not pressed and t >= skip_at:
			pressed = true
			var key := InputEventKey.new()
			key.pressed = true
			key.keycode = KEY_SPACE
			Input.parse_input_event(key)
			print("REC 按键跳过 ", snappedf(clock, 0.1), " 秒")
	print("REC 开场视频结束 ", snappedf(clock, 0.1), " 秒")
	if pressed:
		await _wait(6.0)
		print("REC 跳过后 开局 ", farm.started, " 到站演出 ", is_instance_valid(farm.opening_village), " 所在 ", farm.area)
	else:
		t = 0.0
		while not is_instance_valid(farm.opening_village) and t < 20.0:
			await _wait(0.1)
			t += 0.1
		var ov = farm.opening_village
		print("REC 到站开始 ", is_instance_valid(ov), " ", snappedf(clock, 0.1), " 秒")
		t = 0.0
		var said := false
		while farm.opening_village != null or is_instance_valid(ov):
			if not said and is_instance_valid(ov) and ov.talking == "opening.c1":
				said = true
				print("REC 村长开口 ", snappedf(clock, 0.1), " 秒")
			if is_instance_valid(ov) and ov.journal_open and farm.book_page == "flyleaf" and is_instance_valid(farm.modal):
				await _wait(5.0)
				print("REC 扉页 ", snappedf(clock, 0.1), " 秒")
				farm._journal_intro_close()
			await _wait(0.2)
			t += 0.2
			if t > 900.0: break
		print("REC 开场演完 ", snappedf(clock, 0.1), " 秒，在 ", farm.area)
		farm.insect_look_due = false
		farm.insect_look_asked = true
		await _wait(3.0)
	farm.queue_free()
	await process_frame
	quit()
