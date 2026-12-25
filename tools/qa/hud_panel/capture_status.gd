extends SceneTree
## 右上角状态面板截图（2026-11-16）：早上满体力、中午、傍晚体力水都不到两成五（量槽变色闪）、半夜；每张另存一份放大 3 倍的面板特写。
## 用法：Godot_console --path . --resolution 1280x720 --position -6000,-6000 -s res://tools/qa/hud_panel/capture_status.gd -- out=res://.test_runs/hud_panel/

var farm
var out := "res://.test_runs/hud_panel/"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	call_deferred("_start")


func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		await process_frame


func shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out.path_join(name + ".png")))
	var k := img.get_width() / 640.0
	var crop := img.get_region(Rect2i(int(440 * k), 0, int(200 * k), int(100 * k)))
	crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
	crop.save_png(ProjectSettings.globalize_path(out.path_join(name + "_特写.png")))
	print("HUD 截图 ", ProjectSettings.globalize_path(out.path_join(name + "_特写.png")))
	# 快捷栏前几格（水壶格子底边的水量小条），放大 3 倍
	var bar := img.get_region(Rect2i(int(120 * k), int(314 * k), int(200 * k), int(44 * k)))
	bar.resize(bar.get_width() * 3, bar.get_height() * 3, Image.INTERPOLATE_NEAREST)
	bar.save_png(ProjectSettings.globalize_path(out.path_join(name + "_快捷栏.png")))


func _put(minute: int, stamina: float, water: int) -> void:
	farm.state["minute"] = minute
	farm.state["stamina"] = stamina
	farm.state["water_capacity"] = 40
	var inv: Array = farm.state.get("inventory", [])
	var found := false
	for item in inv:
		if str(item.id) == "water":
			item["quantity"] = water
			found = true
	if not found: inv.append({"id": "water", "quantity": water, "quality": 0})
	farm.state["inventory"] = inv
	farm.set_process(false)  # 不让会话的时钟把 minute 改回去
	farm.hud_values.queue_redraw()


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_hud_panel/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_hud_panel/"))
	root.add_child(farm)
	await process_frame
	print("HUD 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.insect_look_due = false
	farm.insect_look_asked = true
	farm.guide.enabled = false
	farm._hide_tip()
	await _wait(0.5)
	print("HUD 水 ", farm._quantity("water"), "/", farm.state.get("water_capacity", 20))
	for row in [["1_早上六点", 360, 300.0, 40], ["2_中午", 720, 245.0, 38], ["3_傍晚_体力水都快没了", 1080, 40.0, 3], ["4_半夜一点", 1500, 120.0, 20]]:
		_put(row[1], row[2], row[3])
		await _wait(0.4)
		shot(row[0])
	quit()
