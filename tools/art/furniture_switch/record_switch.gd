extends "res://tests/clear_farm/test_clear_farm_insect_roster.gd"
## 录“家具开关”（2026-11-16，docs/gameplay/家具互动.md）：夜里在家走一圈——落地灯关了再开、火盆点着再熄、
## 电视开机看节目、看完电视还开着、再按互动键关掉、收音机开关、风扇开关、竹帘卷起放下；出门到农场插火把、点篝火，看夜里的光。
## 走 farm.gd 的真实界面，程序只备存档（给家具、摆好、拨到晚上），发真实的按键事件。用法：
##   Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##     --write-movie <目录>/switch.avi --fixed-fps 30 --script res://tools/art/furniture_switch/record_switch.gd
const FPS := 30
const PIECES := ["decor_lamp", "furn_05_5", "furn_04_3", "furn_04_4", "furn_05_3", "furn_14_2"]

class SwitchFarm extends "res://ui/clear_farm/farm.gd":
	pass

var farm
var spots := {}  # 家具编号 → 格子键


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("flow")


func note(text: String) -> void:
	print("录像：", text, "  开关=", farm.state.get("furniture_on", {}) if farm != null and farm.state is Dictionary else "", " 电视=", farm.tv_power if farm != null else "", " 收音机=", farm.radio_key if farm != null else "")


func frames(n: int) -> void:
	for k in n: await process_frame


func seconds(t: float) -> void:
	await frames(int(round(t * FPS)))


func wait_for(cond: Callable, limit: float) -> bool:
	for k in int(limit * FPS):
		if cond.call(): return true
		await process_frame
	return cond.call()


func key_event(code: int, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code; e.keycode = code; e.pressed = pressed
	Input.parse_input_event(e)


func key_of(action: String) -> int:
	var keys: Array = farm.binds.keys.get(action, [])
	return int(keys[0]) if not keys.is_empty() else 0


func press(action: String) -> void:
	key_event(key_of(action), true)
	await seconds(0.1)
	key_event(key_of(action), false)
	await frames(3)


## 按方向键走到这一点（先横着再竖着）。
func walk_to(to: Vector2) -> void:
	var s = farm.session
	for axis in [0, 1]:
		var d: float = to[axis] - s.player_position[axis]
		if absf(d) < 3.0: continue
		var act := ("move_right" if d > 0 else "move_left") if axis == 0 else ("move_down" if d > 0 else "move_up")
		key_event(key_of(act), true)
		await wait_for(func(): return absf(to[axis] - farm.session.player_position[axis]) < 3.0 or signf(to[axis] - farm.session.player_position[axis]) != signf(d), 4.0)
		key_event(key_of(act), false)
		await frames(4)
	# 面朝上（对着家具）
	key_event(key_of("move_up"), true); await frames(2); key_event(key_of("move_up"), false)
	await seconds(0.3)


## 站到这件家具正下方
func stand_at(item: String) -> void:
	var key: String = spots.get(item, "")
	if key == "": return note("没摆上 " + item)
	var size: Vector2i = Config.decor_size(str(farm.session.view().decor.home[key]))
	var x := int(key.get_slice(",", 0)); var y := int(key.get_slice(",", 1))
	await walk_to(Vector2((x + size.x * 0.5) * 16.0, (y + size.y) * 16.0 + 9.0))


func find_button(under: Node, text: String) -> Button:
	if not is_instance_valid(under): return null
	for child in under.get_children():
		if child is Button and str(child.text).ends_with(text) and child.is_visible_in_tree(): return child
		var deeper := find_button(child, text)
		if deeper != null: return deeper
	return null


func flow() -> void:
	seed(20261116)
	root.size = Vector2i(1280, 720)
	farm = SwitchFarm.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://furniture_switch_record/"
	root.add_child(farm)
	process_frame.connect(func():
		if root.size != Vector2i(1280, 720):
			root.size = Vector2i(1280, 720)
			root.position = Vector2i(-6000, -6000))
	farm.set_process(false)
	farm.start_new_game()
	var s = farm.session
	s.autosave_path = temp_root + "/switch_auto.json"
	var give := {"wood": 5, "stone": 5, "equip_04_1": 1, "equip_04_2": 1, "decor_lantern": 1}
	for id in PIECES: give[id] = 1
	ingredients(s, give, 20000)
	home(s)
	s.enter_home()
	# 摆一排：从左往右，同一排、隔一格
	var x := 2
	for id in PIECES:
		for tries in 12:
			var r: Dictionary = s.command("decor_place", {"item_id": id, "x": x, "y": 5})
			x += 1
			if r.get("ok", false):
				for key in s.view().decor.home:
					if str(s.view().decor.home[key]) == id: spots[id] = str(key)
				x += Config.decor_size(id).x
				break
	# 没摆上的（挂墙的竹帘要贴后墙）：整屋找一格
	for id in PIECES:
		if spots.has(id): continue
		for y in range(0, 12):
			if spots.has(id): break
			for xx in [12, 13, 14, 15, 16, 17, 18, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]:
				if s.command("decor_place", {"item_id": id, "x": xx, "y": y}).get("ok", false):
					for key in s.view().decor.home:
						if str(s.view().decor.home[key]) == id: spots[id] = str(key)
					break
	note("摆好：" + str(spots))
	# 火把、篝火插在家门口
	s._area = "farm"; s.set_player_position(Map.SPAWN)
	var base: Vector2i = Map.tile_from_id(Map.plot_id(Vector2i((Map.SPAWN / 16.0).floor()))) + Vector2i(-2, 6)
	var farm_spots := []
	for id in ["equip_04_1", "equip_04_2", "decor_lantern"]:
		for dx in range(0, 10):
			var t := base + Vector2i(dx + farm_spots.size() * 3, 0)
			goto(s, "farm", Map.tile_center(t))
			if s.command("machine_place", {"plot_id": Map.plot_id(t), "item_id": id}).get("ok", false):
				farm_spots.append(t); break
	note("农场：" + str(farm_spots))
	until(s, 1260)  # 21:00，天黑透了
	home(s); s.enter_home()
	s.set_player_position(Vector2(9 * 16, 9 * 16))
	farm._apply_area(); farm._sync_view(); farm.focused = true; farm._close_modal()
	farm.set_process(true)
	# 镜头拉到 200%（主管验收：家具太小看不清开关），镜头跟着人、人站在家具正下方
	farm.view_zoom = farm.MAX_ZOOM; farm._update_camera()
	process_frame.connect(func(): if is_instance_valid(farm): farm.focused = true)
	await seconds(1.5)
	# 一、落地灯：开着的，关掉、再开
	await stand_at("decor_lamp")
	await press("interact"); note("关灯"); await seconds(1.5)
	await press("interact"); note("开灯"); await seconds(1.5)
	# 二、火盆：点着，看一会儿，熄掉
	await stand_at("furn_05_5")
	await press("interact"); note("点火"); await seconds(2.5)
	await press("interact"); note("熄火"); await seconds(1.2)
	await press("interact"); await seconds(0.6)  # 再点着，留着当屋里的光
	# 三、电视：开机直接看节目，看完关窗口电视还开着，再按互动键关掉
	await stand_at("furn_04_3")
	await press("interact"); note("开电视看节目")
	await seconds(3.0)
	farm._close_tv(); await seconds(1.5)
	await press("interact")
	await seconds(1.0)
	var off := find_button(farm.modal, "关电视")
	if off != null: off.pressed.emit()
	else: note("没找到关电视按钮")
	note("关电视"); await seconds(1.5)
	# 四、收音机
	await stand_at("furn_04_4")
	await press("interact"); note("开收音机"); await seconds(3.0)
	await press("interact"); note("关收音机"); await seconds(1.0)
	# 五、风扇
	await stand_at("furn_05_3")
	await press("interact"); note("开风扇"); await seconds(2.0)
	await press("interact"); note("关风扇"); await seconds(1.0)
	# 六、竹帘
	await stand_at("furn_14_2")
	note("竹帘前：人=%s 对着=%s %s" % [farm.session.player_position, farm._home_spot(), farm.home_switch_key])
	await press("interact"); note("卷起竹帘"); await seconds(1.5)
	await press("interact"); note("放下竹帘"); await seconds(1.0)
	# 七、出门：农场上的火把、篝火
	if farm_spots.size() >= 2:
		s._area = "farm"
		var t0: Vector2i = farm_spots[0]
		s.set_player_position(Map.tile_center(t0) + Vector2(0, 30))
		farm._apply_area(); farm._sync_view()
		await seconds(1.0)
		note("火把前：压暗=%s 钟点=%s 可见=%s 层=%s" % [farm.tint.color, farm.state.get("minute"), farm.tint.visible, farm.tint.get_canvas()])
		if OS.get_cmdline_user_args().has("probe"):
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://.test_runs/switch_rec/p1.png"))
			farm.tint.color = Color(0.2, 0.2, 0.2)
			await frames(3)
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://.test_runs/switch_rec/p2.png"))
			note("实验：%s 父=%s" % [farm.tint.color, farm.tint.get_parent()])
		await press("interact"); note("点火把"); await seconds(2.0)
		var t1: Vector2i = farm_spots[1]
		await walk_to(Map.tile_center(t1) + Vector2(0, 30))
		await press("interact"); note("点篝火"); await seconds(3.0)
		await press("interact"); note("熄篝火"); await seconds(1.5)
		await press("interact"); await seconds(1.5)
		if farm_spots.size() == 3:
			var t2: Vector2i = farm_spots[2]
			await walk_to(Map.tile_center(t2) + Vector2(0, 30))
			await press("interact"); note("关石灯笼"); await seconds(1.5)
			await press("interact"); note("开石灯笼"); await seconds(2.0)
		# 退后几步看三处的光
		await walk_to(Map.tile_center(farm_spots[1]) + Vector2(0, 70))
		await seconds(2.5)
	note("完")
	quit(0)
