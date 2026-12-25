extends SceneTree
## 奶奶手记弹页精简版和捡种子袋的旧记小纸条截图（2026-11-16）：第一次弹页（带页脚）、后面的弹页（无页脚）、打开种子袋后右边的小纸条。
## 用法：Godot_console --path . --resolution 1280x720 --position -6000,-6000 -s res://tools/qa/three_notebooks/capture_tip_slip.gd -- out=res://.test_runs/tip_slip/

var farm
var out := "res://.test_runs/tip_slip/"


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
	print("SLIP 截图 ", ProjectSettings.globalize_path(out.path_join(name + ".png")))


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_tip_slip/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_tip_slip/"))
	root.add_child(farm)
	await process_frame
	print("SLIP 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.insect_look_due = false
	farm.insect_look_asked = true
	await _wait(0.5)
	farm.session._area = "home"
	farm._apply_area()
	farm.player.position = Vector2(farm.session.seed_bag_spot()) * 16.0 + Vector2(8, 24)
	farm.session.set_player_position(farm.player.position)
	farm._close_modal()
	farm._hide_tip()
	farm.guide.seen.clear()
	farm._show_tip("day1_seedbag")
	await _wait(1.0)
	print("SLIP 第一页页脚 ", farm.tip_foot.visible, " 页眉 ", farm.tip_head.text)
	shot("1_第一次弹页_种子袋")
	farm._hide_tip()
	farm._show_tip("day1_farm")
	await _wait(1.0)
	print("SLIP 第二页页脚 ", farm.tip_foot.visible)
	shot("2_之后的弹页_种地")
	# 返回键关
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	farm._input(esc)
	print("SLIP 返回键后还开着 ", farm.tip_panel.visible, " 菜单开了 ", is_instance_valid(farm.modal))
	farm._show_tip("day1_tools")
	await _wait(0.5)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(600, 20)
	farm._input(click)
	print("SLIP 点纸外后还开着 ", farm.tip_panel.visible)
	farm._show_tip("day1_ship")
	await _wait(0.5)
	farm.tip_close._gui_input(click)
	print("SLIP 点叉后还开着 ", farm.tip_panel.visible)
	await _wait(0.3)
	var done = farm._command("seed_bag_open", {})
	print("SLIP 开种子袋 ", done.get("ok", false), " 旧记 ", done.get("result", {}).get("grandparents", []).size())
	await _wait(0.6)
	print("SLIP 弹窗 ", is_instance_valid(farm.modal), " ", farm.modal_kind, " 小纸条 ", is_instance_valid(farm.records_toast))
	if is_instance_valid(farm.records_toast): print("SLIP 纸条字 ", farm.records_toast.find_child("RecordsToastText", true, false).text)
	shot("3_开种子袋_旧记小纸条")
	quit()
