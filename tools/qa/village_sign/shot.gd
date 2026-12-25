extends SceneTree
## 开场淡入切到游戏画面时的村牌截图（2026-11-19）：开新档、跑开场，每隔 1 秒存一张，直到 14 秒后退出。
## 用法：Godot --path <工程> --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720 \
##   --write-movie x.avi --fixed-fps 30 --script res://tools/qa/village_sign/shot.gd -- out=<目录>
var farm
var out := "res://reports/village_sign_20261119/"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	call_deferred("_start")


func _start() -> void:
	root.size = Vector2i(1280, 720)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://rec_village_sign/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rec_village_sign/"))
	root.add_child(farm)
	await process_frame
	farm.pending_profile = {"name": "小满", "gender": "female", "farm": ""}
	farm.start_new_game()
	farm.session.autosave_path = "user://rec_village_sign/auto.json"
	farm._close_modal()
	var ov = load("res://ui/clear_farm/opening_village.gd").new()
	farm.opening_village = ov
	farm.add_child(ov)
	ov.run(farm)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var frames := 0
	while frames < 30 * 16:
		await process_frame
		frames += 1
		if frames % 30 == 0:
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out) + "/f%02d.png" % (frames / 30))
	print("SHOT 完成")
	quit()
