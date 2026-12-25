extends SceneTree
## 换装＋夜里提灯走路短片（2026-11-17 装扮页验收）：开新档（默认一身），背包放一盏纸灯笼；
## 白天翻到手账“装扮”页，依次换上黑发、绿卫衣、工装裤、眼镜、纸灯笼；合上手账，时间拨到晚上九点，人物右、下、左、上各走一段。
## 用法：Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##        --write-movie <输出.avi> --fixed-fps 30 --script res://tools/art/characters/capture_dressup_lamp.gd

const Notebook = preload("res://ui/clear_farm/notebook.gd")

var farm


func _initialize() -> void:
	call_deferred("_start")


func _wait(n: int) -> void:
	for i in n: await process_frame


func _start() -> void:
	root.size = Vector2i(1280, 720)
	await _wait(3)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://dressup_lamp_shot/"
	root.add_child(farm)
	await _wait(10)
	root.size = Vector2i(1280, 720)
	await _wait(5)
	print("LAMP 开新档 ", farm.start_new_game("", {"name": "小满", "gender": "male", "farm": "萤火"}).get("ok", false))
	farm._close_modal()
	# 背包放一盏纸灯笼（杂货店卖的那件；测试同样的夹具写法）
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.slots.append({"id": "lamp_01_1", "quantity": 1, "quality": 0})
	var ledger = farm.session._ledger()
	print("LAMP 放灯笼 ", ledger.load_json(JSON.stringify(doc)).ok)
	farm.session.ledger = ledger
	farm.session.advance_time(240.0)
	farm._sync_view()
	await _wait(20)
	for step in [["hair", "02"], ["top", "02"], ["bottom", "02"], ["accessory", "01"], ["lamp", "lantern_01"]]:
		Notebook.dress_slot = step[0]
		Notebook.dress_facing = 0
		farm.show_menu("dressup")
		await _wait(28)
		Notebook._dress_wear(farm, step[0], step[1])
		await _wait(32)
	Notebook.dress_facing = 3
	Notebook.reopen(farm)
	await _wait(30)
	farm._close_modal()
	print("LAMP 穿戴 ", farm.session.profile().get("look", {}))
	# 拨到晚上九点
	farm.session.advance_time(1260.0 - float(farm.state.get("minute", 600)))
	farm._sync_view()
	await _wait(30)
	for leg in [["move_right", 70], ["move_down", 50], ["move_left", 70], ["move_up", 50]]:
		farm.pad_held[leg[0]] = true
		await _wait(leg[1])
		farm.pad_held.erase(leg[0])
		await _wait(12)
	await _wait(30)
	print("LAMP 录完 ", farm.state.get("minute", 0), " 夜色 ", farm.tint.color, " 灯 ", farm.player.carry_lamp.dark if farm.player.carry_lamp != null else -1.0, " 夜色节点可见 ", farm.tint.visible, " ", farm.tint.get_class())
	quit()
