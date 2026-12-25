extends "res://tests/clear_farm/test_clear_farm_main_story.gd"
## 录“村民卧室的门”（2026-11-16）：四种门各开关一次——朝仓家二楼障子、松原杂货店二楼隔扇（滑开），滨野家二楼木板门、
## 柏木家二楼镶板门（转开）；第一扇先好感 0 心推一次（门晃一下、提示一句），再改成 2 心走进去、走出来门关上。
## 走 farm.gd 的真实界面，程序只备存档（好感）、发真实的键盘事件。用法同 tools/art/insect_motion/record_insect_name.gd：
##   Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##     --write-movie <目录>/doors.avi --fixed-fps 30 --script res://tools/art/record_bedroom_doors.gd
const Doors = preload("res://runtime/bedroom_doors.gd")
const FPS := 30
const AREA := "room_asakura_2f"
const SHOW := [["room_asakura_2f", 0], ["room_grocery_2f", 1], ["room_hamano", 0], ["room_kashiwagi_2f", 1]]

class DoorFarm extends "res://ui/clear_farm/farm.gd":
	pass

var farm


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("flow")


func note(text: String) -> void:
	print("录像：", text)


func frames(n: int) -> void:
	for k in n: await process_frame


func seconds(t: float) -> void:
	await frames(int(round(t * FPS)))


func key_event(code: int, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code; e.keycode = code; e.pressed = pressed
	Input.parse_input_event(e)


func key_of(action: String) -> int:
	var keys: Array = farm.binds.keys.get(action, [])
	return int(keys[0]) if not keys.is_empty() else 0


func hold(action: String, t: float) -> void:
	key_event(key_of(action), true)
	await seconds(t)
	key_event(key_of(action), false)
	await frames(3)


func cell(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * 16.0


func place(pos: Vector2) -> void:
	place_at(AREA, pos)


func place_at(area: String, pos: Vector2) -> void:
	farm.session._area = area
	farm.session.player_position = pos
	farm._apply_area()
	farm.player.position = pos
	farm.player.facing = Vector2.UP
	farm._sync_view()


func set_hearts(id: String, points: int) -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	var n = doc.state.domains.game.social.npcs[id]
	n.points = points
	if points > 100 and not 1.0 in n.wishes: n.wishes.append(1)
	var c = s._ledger()
	if not c.load_json(JSON.stringify(doc)).get("ok", false): note("好感没改成")
	s.ledger = c
	farm._sync_view()


func flow() -> void:
	seed(20261116)
	root.size = Vector2i(1280, 720)
	farm = DoorFarm.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://bedroom_door_record/"
	root.add_child(farm)
	process_frame.connect(func():
		if root.size != Vector2i(1280, 720):
			root.size = Vector2i(1280, 720)
			root.position = Vector2i(-6000, -6000))
	farm.set_process(false)
	farm.start_new_game()
	var s = farm.session
	s.autosave_path = temp_root + "/bedroom_door_auto.json"
	farm._set_zoom(farm._max_zoom())   # 镜头拉到最近，门看得清
	farm.focused = true
	farm._close_modal()
	farm.set_process(true)
	process_frame.connect(func(): if is_instance_valid(farm): farm.focused = true)
	# 四种门各开关一次（2026-11-16 用户通过样张后）：障子、隔扇滑开，木板门、镶板门转开；第一扇先好感不够推一次
	var first := true
	for spec in SHOW:
		var area: String = spec[0]
		var door: Dictionary = Doors.doors(area)[spec[1]]
		var dc := Vector2i(int(door.cells[2][0]), int(door.cells[2][1]))
		place_at(area, cell(dc + Vector2i(0, 2)))
		await seconds(1.0)
		if first:
			first = false
			note("%s：好感 0 心推门" % area)
			await hold("move_up", 1.4)
			note("提示：" + str(farm.message))
			await seconds(1.4)
			await hold("move_down", 0.3)
			await seconds(0.5)
		set_hearts(str(door.owners[0]), 200)
		note("%s（%s）：2 心，开门进去再出来" % [area, str(door.style)])
		await hold("move_up", 1.3)
		await seconds(0.8)
		await hold("move_down", 1.2)
		await seconds(1.3)
	note("录完")
	quit(0)
