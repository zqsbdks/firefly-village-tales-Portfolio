extends SceneTree
## 装扮页样张截图（2026-11-17）：开新档，翻到手账“装扮”页截两张——选发型朝下、选饰品朝左。
## 用法：Godot_console --path . --position -6000,-6000 --script res://tools/art/characters/capture_dressup.gd -- out=<目录> [look=new]

const Notebook = preload("res://ui/clear_farm/notebook.gd")

var farm
var out_dir := "res://.test_runs/dressup/"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _start() -> void:
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://dressup_shot/"
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)
	for i in 10: await process_frame
	var person := {"name": "小满", "gender": "male", "farm": "萤火"}
	if "look=new" in OS.get_cmdline_user_args():
		person["look"] = {"hair": {"id": "02", "color": ""}, "top": {"id": "02", "color": ""}, "bottom": {"id": "02", "color": ""}, "face": {"id": "01", "color": ""}}
	print("DRESS 开新档 ", farm.start_new_game("", person).get("ok", false))
	farm._close_modal()
	for shot in [["hair", 0, "装扮_发型_朝下"], ["accessory", 2, "装扮_饰品_朝左"], ["lamp", 3, "装扮_随身灯_朝右"]]:
		Notebook.dress_slot = shot[0]
		Notebook.dress_facing = shot[1]
		farm.show_menu("dressup")
		for i in 40: await process_frame
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(str(shot[2]) + ".png")))
		print("DRESS 截图 ", shot[2])
	# 点款式换上：换回默认棕发，立像和地图上的人一起变
	Notebook.dress_slot = "hair"
	Notebook.dress_facing = 0
	farm.show_menu("dressup")
	for i in 10: await process_frame
	Notebook._dress_wear(farm, "hair", "01")
	for i in 40: await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join("装扮_换上棕发.png")))
	print("DRESS 换装后 look=", farm.session.profile().get("look", {}).get("hair", {}), " 地图上的人=", farm.player.look.get("hair", {}))
	quit()
