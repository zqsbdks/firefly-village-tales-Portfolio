extends SceneTree
## 光标与右键共用选格；真实场景测村民、门、空地、家具、节流与只读开销。
const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const Hint = preload("res://ui/clear_farm/cursor_hint.gd")
const Story = preload("res://runtime/main_story.gd")
const Switch = preload("res://runtime/furniture_switch.gd")
var farm
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://cursor_hint_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	check(farm.start_new_game().get("ok", false), "建立测试新档")
	farm._close_modal()
	test_npc()
	test_doors()
	test_seats_and_inspection()
	test_switch()
	test_empty_and_cost()
	test_input_and_timer()
	check(farm.CURSOR_PIECES.get("gift") == "ur_cursor_gift" and preload("res://ui/components/ui_skin.gd").tex("ur_cursor_gift") != null, "礼物光标使用已登记的十一月十二日钢笔笔尖素材")
	for kind in ["hand", "talk", "gift", "inspect"]:
		var art: Array = farm._cursor_image(kind, 32)
		# 11-12 的钢笔笔尖光标（带小图标的那几张比平时的笔尖大）：图在、不小于笔尖高度、尖端在左上四分之一
		check(art.size() == 2 and art[0].get_height() >= 32 and art[1].x < art[0].get_width() / 4.0 and art[1].y < art[0].get_height() / 4.0, "笔尖光标尺寸和尖端：" + kind)
	farm.queue_free()
	await process_frame
	print("光标提示：%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func stand(area: String, at: Vector2) -> void:
	farm._close_modal()
	farm.session._area = area
	farm.session.player_position = at
	farm._arrive({"ok": true})
	farm.focused = true
	farm._close_modal()
	farm.player.position = at
	farm.player.action = ""
	farm.mouse_target = true

func aim(at: Vector2) -> void:
	farm.mouse_target = true
	farm.mouse_screen_position = farm.get_global_transform_with_canvas() * at

func kind(at: Vector2) -> String:
	return str(farm._hover_at(at).get("kind", ""))

func test_npc() -> void:
	var chosen := {}
	for c in farm.characters:
		if c.get("available", false) and c.get("visible", true):
			chosen = c
			break
	check(not chosen.is_empty(), "找到当前可交谈的真实村民")
	if chosen.is_empty(): return
	var feet := Vector2(chosen.position[0], chosen.position[1])
	stand(str(chosen.area), feet + Vector2(16, 0))
	var at := feet + Vector2(0, -12)
	check(kind(at) == "talk", "指可交谈村民返回对话气泡")
	var picked: Dictionary = farm._hover_at(at)
	check(not picked.is_empty() and picked.run.get_method() == "show_npc" and picked.run.get_bound_arguments() == [str(chosen.id)], "右键选中同一位村民，送礼等继续走原入口")
	farm.player.position += Vector2(160, 0)
	check(kind(at) == "", "够不着的村民无提示")
	farm.player.position = feet + Vector2(16, 0)
	var locals: Array = farm.local_characters
	farm.local_characters = [chosen.duplicate(true)]
	farm.local_characters[0].available = false
	check(kind(at) != "talk", "睡着或不方便交谈的村民不显示对话气泡")
	farm.local_characters = locals
	measure("村民", at)

func test_doors() -> void:
	stand("farm", Map.HOME_DOOR + Vector2(0, 16))
	check(kind(Map.HOME_DOOR) == "hand", "指家门返回手")
	aim(Map.HOME_DOOR)
	farm.context_action()
	check(farm.area == "home", "家门右键确实进屋")
	farm._close_modal()
	# 图块地图门：取真实出口，不使用旧地图的固定坐标。
	var tested := false
	for e in TileMaps.facts("shop_street").exits:
		if e.kind != "门" or World.tile_target(e).is_empty(): continue
		var rect: Rect2 = TileMaps.exit_rect(e)
		var at := rect.get_center()
		stand("shop_street", at + Vector2(0, 8))
		check(kind(at) == "hand", "指村民屋门返回手")
		measure("门", at)
		tested = true
		break
	check(tested, "覆盖真实图块地图的门")

func test_seats_and_inspection() -> void:
	var seats: Array = farm.session.seats("shop_street")
	check(not seats.is_empty(), "商店街有座位")
	if not seats.is_empty():
		var seat: Dictionary = seats[0]
		var at := Vector2((seat.cells as Rect2i).position) * 16 + Vector2(8, 8)
		stand("shop_street", at + Vector2(0, 16))
		check(kind(at) == "hand", "空座位返回手")
		aim(at)
		farm.context_action()
		check(farm.session.seat_of("player") != "", "提示的座位右键确实坐下")
		farm._stand_up()
	var id := "note.grandpa_2"
	var lore_at: Vector2 = Story.lore_at(id)
	stand(str(Story.LORE[id].area), lore_at + Vector2(16, 0))
	check(kind(lore_at) == "inspect", "可阅读的石刻旧记返回放大镜")
	var board := Vector2(Map.ORDER_BOARD.position[0], Map.ORDER_BOARD.position[1])
	stand(str(Map.ORDER_BOARD.area), board + Vector2(0, 16))
	check(kind(board) == "hand", "告示板返回手")

func empty_tile() -> Vector2i:
	for y in range(20, 60):
		for x in range(10, 70):
			var tile := Vector2i(x, y)
			if not Map.cultivable(tile, farm.cleared): continue
			farm.player.position = Map.tile_center(tile) + Vector2(16, 0)
			if farm._hover_at(Map.tile_center(tile)).is_empty(): return tile
	return Vector2i(-1, -1)

func test_switch() -> void:
	stand("home", Vector2(160, 160))
	# 仅背包由夹具提供；摆放、开关均走正式命令。
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.slots.append({"id": "decor_lamp", "quantity": 1, "quality": 0})
	var ledger = farm.session._ledger()
	check(ledger.load_json(JSON.stringify(doc)).get("ok", false), "准备灯的背包夹具")
	farm.session.ledger = ledger
	var cell := Vector2i(-1, -1)
	for y in range(3, 10):
		for x in range(2, 17):
			if cell.x >= 0: break
			if farm.session.command("decor_place", {"item_id": "decor_lamp", "x": x, "y": y}).get("ok", false): cell = Vector2i(x, y)
	check(cell.x >= 0, "按正式摆放规则放下一盏灯")
	if cell.x < 0: return
	farm._sync_view()
	var key := "home:%d,%d" % [cell.x, cell.y]
	var at := Map.tile_center(cell)
	farm.player.position = at + Vector2(16, 0)
	farm.session.player_position = farm.player.position
	check(kind(at) == "hand", "灯开关返回手")
	var before := Switch.is_on(farm.state.furniture_on, key, "decor_lamp")
	aim(at)
	farm.context_action()
	check(Switch.is_on(farm.state.furniture_on, key, "decor_lamp") != before, "同一选格右键确实切换灯的状态")
	measure("家具开关", at)

func test_empty_and_cost() -> void:
	stand("farm", Map.SPAWN)
	var tile := empty_tile()
	check(tile.x >= 0, "找到身边的空地")
	var at := Map.tile_center(tile)
	farm.session.player_position = farm.player.position
	check(kind(at) == "", "指空地返回默认光标")
	aim(at)
	var before: String = farm.session.ledger.to_json()
	farm.message = ""
	farm._hover = {"kind": "talk", "run": farm.show_mailbox}
	farm.context_action()
	check(not is_instance_valid(farm.modal) and farm.message == "" and farm.session.ledger.to_json() == before, "点击重新选格：空地不执行旧悬停，也不改存档")
	World._tree_cells.clear()
	measure("空地", at)
	check(World._tree_cells.keys().all(func(a): return a == "farm"), "悬停不建立其他地图的树索引")
	check(farm.session.ledger.to_json() == before, "反复悬停只读，不扣时间、体力或写存档")
	# 附近可手拾杂物来自当前视图，拿取仍交权威命令核对。
	var old_debris: Dictionary = farm.state.get("debris", {})
	var hand_kind := ""
	for k in farm.WildDebris.KINDS:
		if farm.WildDebris.KINDS[k].get("hand", false): hand_kind = k; break
	farm.state.debris = {farm.WildDebris.key_of("farm", tile): {"kind": hand_kind}}
	check(kind(at) == "hand", "可手拾杂物返回手")
	farm.state.debris = old_debris

func measure(label: String, at: Vector2) -> void:
	var start := Time.get_ticks_usec()
	farm._hover_at(at)
	var first := Time.get_ticks_usec() - start
	var times: Array[int] = []
	for i in 200:
		start = Time.get_ticks_usec()
		farm._hover_at(at)
		times.append(Time.get_ticks_usec() - start)
	times.sort()
	var average := float(times.reduce(func(a, b): return a + b, 0)) / times.size() / 1000.0
	print("光标检查耗时[%s]：首次 %.3f 毫秒，200 次平均 %.3f 毫秒，P95 %.3f 毫秒，最大 %.3f 毫秒" % [label, first / 1000.0, average, times[189] / 1000.0, times[-1] / 1000.0])
	check(average < 16.0, label + "单次检查平均低于一帧")

func test_input_and_timer() -> void:
	stand("farm", Map.HOME_DOOR + Vector2(0, 16))
	aim(Map.HOME_DOOR)
	farm.binds.set_device("keyboard")
	farm._cursor_mouse_active = true
	farm._cursor_wait = 0.0
	var initial: int = farm._cursor_checks
	farm._update_hover(0.01)
	check(farm._cursor_kind == "hand", "鼠标启用提示")
	for i in 10: farm._update_hover(0.01)
	check(farm._cursor_checks == initial + 1, "0.1 秒内不重复查询")
	farm._update_hover(0.06)
	check(farm._cursor_checks == initial + 2, "0.15 秒到期复查静止鼠标")
	farm.player.position += Vector2(160, 0)
	farm._update_hover(0.16)
	check(farm._cursor_kind == "", "鼠标不动、人物走远也及时清除提示")
	farm.player.position -= Vector2(160, 0)
	farm._update_hover(0.16)
	var key := InputEventKey.new()
	key.keycode = KEY_SHIFT
	key.physical_keycode = KEY_SHIFT
	key.pressed = true
	farm._input(key)
	check(farm._cursor_kind == "" and not farm._cursor_mouse_active, "键盘按下立即撤下互动光标")
	key.pressed = false
	farm._input(key)
	var motion := InputEventMouseMotion.new()
	motion.position = farm.mouse_screen_position
	farm._input(motion)
	farm._unhandled_input(motion)
	farm._update_hover(0.16)
	check(farm._cursor_kind == "hand", "鼠标移动重新启用提示")
	var pad := InputEventJoypadMotion.new()
	pad.axis = JOY_AXIS_LEFT_X
	pad.axis_value = 1.0
	farm._input(pad)
	check(farm._cursor_kind == "" and not farm._cursor_mouse_active, "摇杆操作撤下互动光标")
	farm.pad_held.clear()
	farm.binds.set_device("keyboard")
	farm._cursor_mouse_active = true
	farm.mouse_target = true
	farm.overview = true
	initial = farm._cursor_checks
	farm._update_hover(1.0)
	check(farm._cursor_checks == initial and farm._cursor_kind == "", "大地图暂停时不查世界")
	farm.overview = false
