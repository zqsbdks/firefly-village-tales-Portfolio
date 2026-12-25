extends SceneTree
## 教程与引导第二步的检查截图（2026-11-13，玩家体验会话）：手记随手记页、惊蛰宫抽签、奶奶日记、捧在胸前看的鱼、种地便签。
## 用法：Godot_console --path . --position -6000,-6000 --script res://tools/qa/play_experience/capture_guide.gd -- out=res://.test_runs/guide/

var farm
var out := "res://.test_runs/guide/"
var n := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	call_deferred("_start")


func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		await process_frame


func shot(name: String) -> void:
	n += 1
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out.path_join("%02d_%s.png" % [n, name])))
	print("GUIDE 截图 ", name)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_guide/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_guide/"))
	root.add_child(farm)
	await process_frame
	print("GUIDE 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	await _wait(0.5)
	# 种地便签（并成一条）
	farm.guide.seen["day1_seedbag"] = true
	farm.session._area = farm.World.FARM
	farm._apply_area()
	farm._show_tip("day1_farm")
	await _wait(0.6)
	shot("种地便签一条")
	farm._hide_tip()
	# 随手记：记几条、听说几件事、划掉一件
	for id in ["till", "harvest", "ship", "capture", "talk", "craft"]: farm._notes_write(farm.notes_book.mark_note(farm, id))
	farm.notes_book.todo["rod"] = 2
	farm.notes_book.todo["craft_box"] = 1
	farm.notes_book.done["craft_box"] = 1
	farm.notes_book.todo["pet"] = 3
	farm.show_menu("notes")
	await _wait(0.8)
	shot("手记随手记页")
	farm._close_modal()
	# 惊蛰宫抽签
	farm.session._area = "misake"
	farm._apply_area()
	await _wait(0.3)
	farm._fortune_near()
	farm.player.position = farm._fortune_at
	farm.session.set_player_position(farm.player.position)
	farm._update_camera()
	await _wait(0.4)
	print("GUIDE 抽签点 ", farm._fortune_at, " 近 ", farm._fortune_near(), " 提示 ", farm._world_act().get("text", ""))
	shot("社务所门前抽签提示")
	farm.show_fortune()
	await _wait(0.6)
	shot("签")
	farm._close_modal()
	# 奶奶日记（季节第一天在家）
	farm.session._area = "home"
	farm._apply_area()
	farm.state["calendar"] = {"year": 1, "season": "summer", "day": 1, "weekday": 0}
	farm._diary_tick()
	await _wait(0.6)
	shot("奶奶日记")
	farm._close_modal()
	# 捧在胸前看（钓到、捉到时）
	farm.session._area = farm.World.FARM
	farm._apply_area()
	farm._hold_up("turnip")
	await _wait(0.4)
	shot("捧在胸前")
	quit()
