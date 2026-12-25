extends SceneTree
## 物品图标检查（2026-11-17 主管：快捷栏里纸灯笼显示成文字“纸灯”）：开新档，物品表里每件物品按运行编号取背包图标
## （和快捷栏、背包同一个函数 notebook.item_icon），取不到的就是会显示成文字的，打印出来。
## 用法：Godot_console --headless --path . --script res://tools/qa/item_icons/check_item_icons.gd

const Notebook = preload("res://ui/clear_farm/notebook.gd")


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://item_icon_check/"
	root.add_child(farm)
	for i in 10: await process_frame
	farm.start_new_game("", {"name": "小满", "gender": "male", "farm": "萤火"})
	farm._close_modal()
	for i in 5: await process_frame
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/items_v2.json")).items
	var bad := []
	for key in items:
		var rid := str(items[key].get("rid", key))
		if Notebook.item_icon(farm, rid) == null: bad.append("%s（%s，%s）" % [key, items[key].get("name", ""), items[key].get("cls", "")])
	print("ICONS 共 ", items.size(), " 件，取不到图标 ", bad.size(), " 件")
	for b in bad: print("ICONS 没图标 ", b)
	quit()
