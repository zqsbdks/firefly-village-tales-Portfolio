extends SceneTree
## 奶奶手记截图（2026-11-16）：扉页（翻页箭头版）、开局时的手记目录、学会捉虫时翻开的那页、学过几样后的手记目录。
## 用法：Godot_console --path . --resolution 1280x720 --position -6000,-6000 -s res://tools/qa/three_notebooks/capture_pages.gd -- out=res://.test_runs/grandma_pages/

var farm
var out := "res://.test_runs/grandma_pages/"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	call_deferred("_start")


func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		await process_frame


func shot(name: String) -> void:
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out.path_join(name + ".png")))
	print("PAGE 截图 ", name)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_grandma_pages/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_grandma_pages/"))
	root.add_child(farm)
	await process_frame
	print("PAGE 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.insect_look_due = false
	farm.insect_look_asked = true
	await _wait(0.5)
	farm.session._area = farm.World.FARM
	farm._apply_area()
	farm.player.position = farm.Map.farm_point("家门口") + Vector2(0, 60)
	farm.session.set_player_position(farm.player.position)
	farm.open_journal_intro()
	await _wait(1.2)
	shot("1_扉页_翻页箭头")
	farm._journal_intro_close()
	await _wait(0.5)
	farm.show_menu("handbook")
	await _wait(1.0)
	shot("2_开局手记目录")
	farm._close_modal()
	await _wait(0.3)
	farm.handbook_learn("week_insects")
	await _wait(0.12)
	shot("3a_学会捉虫_翻页中")
	await _wait(1.0)
	shot("3b_学会捉虫_多出的一页")
	farm._hide_tip()
	for id in ["day1_ship", "week_villager", "week_fishing", "prob_bag_full", "path_cage", "path_bag", "battle_first"]: farm.guide.seen[id] = true
	farm.show_menu("handbook")
	farm._book_pick("handbook", "path_cage")
	await _wait(1.0)
	shot("4_菜单里的手记目录")
	quit()
