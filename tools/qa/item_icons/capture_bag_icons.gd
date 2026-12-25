extends SceneTree
## 背包、快捷栏、装扮格图标截图（2026-11-17 主管：纸灯笼在快捷栏显示成文字）：开新档，背包放纸灯笼、三种树种和几件原来取不到图的家具、火把，
## 截背包页、合上手账的快捷栏、挂上纸灯笼后的装扮页随身灯格。
## 用法：Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --script res://tools/qa/item_icons/capture_bag_icons.gd -- out=<目录>

const Notebook = preload("res://ui/clear_farm/notebook.gd")
const ITEMS := ["lamp_01_1", "wild_persimmon", "birch_bark", "alder_cone", "furn_f01_05", "equip_04_1", "decor_d10", "lightning_wood"]

var farm
var out_dir := "res://.test_runs/bag_icons/"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _shot(name: String) -> void:
	for i in 30: await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("BAG 截图 ", name)


func _start() -> void:
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://bag_icon_shot/"
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)
	for i in 10: await process_frame
	farm.start_new_game("", {"name": "小满", "gender": "male", "farm": "萤火"})
	farm._close_modal()
	# 放进背包：快捷栏第一行先占满开局工具，再往后放；纸灯笼放快捷栏第 6 格（和主管看到的短片一样）
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	var slots: Array = doc.state.slots
	var free := []
	for i in slots.size():
		if slots[i] == null: free.append(i)
	for k in ITEMS.size():
		var item := {"id": ITEMS[k], "quantity": 1, "quality": 0}
		if k < free.size(): slots[free[k]] = item
		else: slots.append(item)
	var ledger = farm.session._ledger()
	print("BAG 放东西 ", ledger.load_json(JSON.stringify(doc)).ok)
	farm.session.ledger = ledger
	farm._sync_view()
	await _shot("快捷栏")
	farm.show_menu("bag")
	await _shot("背包")
	farm._close_modal()
	quit()
