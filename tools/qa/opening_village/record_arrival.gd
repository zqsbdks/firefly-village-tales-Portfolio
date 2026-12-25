extends SceneTree
## 录像（2026-11-19 到站新版）：开新档 → 终点站淡入（小巴已停、主角在车外）→ 萤火虫飞走 → 小巴开走 → 村长走来开口，开口后再录 4 秒收。
## 用法：Godot --path <工程> --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720 \
##   --write-movie x.avi --fixed-fps 30 --script res://tools/qa/opening_village/record_arrival.gd
var farm
var clock := 0.0


func _initialize() -> void:
	call_deferred("_start")


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await process_frame
		t += 1.0 / 30.0
		clock += 1.0 / 30.0
		root.size = Vector2i(1280, 720)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://rec_opening_arrival/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rec_opening_arrival/"))
	root.add_child(farm)
	await process_frame
	farm.pending_profile = {"name": "小满", "gender": "female", "farm": ""}
	print("REC 开新档 ", farm.start_new_game().get("ok", false))
	farm.session.autosave_path = "user://rec_opening_arrival/auto.json"
	farm._close_modal()
	var ov = load("res://ui/clear_farm/opening_village.gd").new()
	farm.opening_village = ov
	farm.add_child(ov)
	ov.run(farm)
	# 风车验收录像向上取景，让小巴离开后的完整候车亭和主角同框。
	if "--windmill" in OS.get_cmdline_user_args():
		farm.camera.offset.y = -30.0
	var t := 0.0
	while ov.talking != "opening.c1" and t < 90.0:
		await _wait(0.1)
		t += 0.1
	print("REC 村长开口 ", snappedf(clock, 0.1), " 秒")
	await _wait(4.0)
	farm.queue_free()
	await process_frame
	quit()
