extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 拿在手上摆家具（2026-11-11 主管定）：布置菜单分类；选一件拿在手上，面前地上绿框能摆、红框不能摆；放下、转向、放回；
## 面前那件拿起来挪、收进背包；撤销上一步（摆、收、挪、换墙纸都能撤）。界面逻辑在 farm.gd，分类和撤销规则在 home_decor.gd。
const HomeDecor = preload("res://ui/clear_farm/home_decor.gd")
const HomeLayout = preload("res://runtime/home_layout.gd")
const Config = preload("res://runtime/game_config.gd")
const Seats = preload("res://runtime/seats.gd")


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	test_rules()
	await test_hold()
	await test_wardrobe_and_clock()
	await test_seat_ui()
	await test_bed_flow()
	await test_chair_object()
	await test_altar_ui_and_fx()
	print("Clear farm home decor ui: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func new_farm(tag: String):
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v17/home_decor_%s_%d/" % [tag, OS.get_process_id()]
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	return farm


func give(farm, items: Array) -> void:
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.domains[farm.session.NS]["backpack"] = 3   # 48 格的大背包，拿起家具要占一格
	for pair in items: doc.state.slots.append({"id": pair[0], "quantity": pair[1], "quality": 0})
	var ledger = farm.session._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok, "fixture items")
	farm.session.ledger = ledger
	farm._sync_view()


## 窗口里（含一排里的）文字以 prefix 开头的按钮。
func find_button(node: Node, prefix: String) -> Button:
	if node == null: return null
	for child in node.get_children():
		if child is Button and child.icon != null and child.tooltip_text.begins_with(prefix): return child
		var inner := find_button(child, prefix)
		if inner != null: return inner
	return null


func stand(farm, cell: Vector2, facing: Vector2) -> void:
	var pos := (cell + Vector2(0.5, 0.9)) * 16.0
	farm.session.set_player_position(pos)
	farm.player.position = farm.session.player_position
	farm.player.facing = facing
	farm._update_decor_hold()


func home_of(farm) -> Dictionary:
	return farm.state.get("decor", {}).get("home", {})


func test_wardrobe_and_clock() -> void:
	var farm = await new_farm("wardrobe_clock")
	check(farm.start_new_game().ok, "开档测试衣柜与钟")
	farm._close_modal()
	give(farm, [["furn_03_2", 1], ["decor_memorial_clock", 1]])
	farm.session.set_player_position(Map.SPAWN)
	farm._enter_home()
	stand(farm, Vector2(10, 7), Vector2.DOWN)
	check(farm._command("decor_place", {"item_id": "furn_03_2", "x": 10, "y": 8}).ok, "摆下自家衣柜")
	check(farm._home_spot() != "switch", "衣柜是普通家具，没有装扮入口（2026-11-22 用户定删换装）")
	stand(farm, Vector2(14, 5), Vector2.DOWN)
	check(farm._command("decor_place", {"item_id": "decor_memorial_clock", "x": 14, "y": 6}).ok, "摆下乡村纪念座钟")
	var initial: String = farm.session.ledger.to_json()
	var minute := int(farm.state.minute)
	@warning_ignore("integer_division")
	var time := "%02d:%02d" % [minute / 60 % 24, minute % 60]
	farm.context_action()
	check(time in farm.message and farm.session.ledger.to_json() == initial, "报时使用当前世界时间，账本无写入")
	farm.queue_free()


## 座位（2026-11-12 用户要求能坐）：对着椅子按互动键坐下，人画在椅子上、扶手画在人前面；一动就站回原处；坐着不用工具；
## 对着自己的床躺下、问睡不睡，不睡就起来。规则在 test_clear_farm_seats.gd。
func test_seat_ui() -> void:
	var farm = await new_farm("seat")
	check(farm.start_new_game().get("ok", false), "new game for seats")
	farm._close_modal()
	give(farm, [["furn_f02_01", 1]])
	farm.session._area = "farm"
	farm.session.set_player_position(Map.SPAWN)
	farm._enter_home()
	stand(farm, Vector2(10, 7), Vector2.DOWN)
	farm._command("decor_place", {"item_id": "furn_f02_01", "x": 10, "y": 8})
	check(home_of(farm).get("10,8") == "furn_f02_01", "an armchair right in front")
	var spot: Vector2 = farm.session.player_position
	farm.context_action()
	check(farm.player.seat_pose == "chair" and farm.player.seat_face == "down" and farm.session.seat_of("player") != "", "facing the chair, the interact key sits you down")
	check(is_equal_approx(farm.player.position.x, 10.5 * 16.0) and farm.player.position.y > 9.0 * 16.0 and farm.player.seat_point.y < -6.0, "drawn on the seat, sorted just in front of the chair")
	await process_frame
	check(farm.seat_fronts.size() == 1 and farm.seat_fronts[0].get_parent() == farm.player.get_parent() and farm.seat_fronts[0].position.y > farm.player.position.y, "the armrests are drawn in front of you (same parent as you, so the y-sort holds)")
	farm._command("water", {})
	check(farm.session.seat_of("player") != "", "a command while sitting keeps you seated")
	farm.swing(Vector2i(10, 9))
	check(farm.player.action == "", "no tools while sitting")
	farm._stand_up()
	check(farm.player.seat_pose == "" and farm.player.position == spot and farm.seat_fronts.is_empty(), "getting up puts you back where you stood")
	# 自己的床（2026-11-19 用户定顺序）：先问睡不睡，不睡什么都不做（不上床）
	var bed: String = home_of(farm).keys().filter(func(k): return HomeLayout.UPSTAIRS != "" and str(home_of(farm)[k]) == "decor_bed")[0]
	var b := Vector2i(int(bed.get_slice(",", 0)), int(bed.get_slice(",", 1)))
	stand(farm, Vector2(b.x + 2, b.y + 1), Vector2.LEFT)
	farm.context_action()
	check(farm.player.seat_pose == "" and is_instance_valid(farm.modal) and farm.modal_kind == "confirm", "对着自己的床先问要不要睡，还没上床")
	farm.cancel_action.call()
	check(farm.player.seat_pose == "" and not is_instance_valid(farm.modal) and not farm.player.sleepwear, "选否什么都不做")
	farm.queue_free()


## 主角上床流程（2026-11-18；2026-11-19 用户改顺序）：先问要不要睡 → 是 → 换睡衣、坐床沿、钻被子、躺好 → 睡；
## 第二天早上倒着起身（钻被子 → 坐床沿 → 站起来）换回衣服。
func test_bed_flow() -> void:
	var farm = await new_farm("bed_flow")
	check(farm.start_new_game().get("ok", false), "bed_flow: new game")
	farm._close_modal()
	farm.session._area = "farm"
	farm.session.set_player_position(Map.SPAWN)
	farm._enter_home()
	await process_frame
	var bed: String = home_of(farm).keys().filter(func(k): return str(home_of(farm)[k]) == "decor_bed")[0]
	var b := Vector2i(int(bed.get_slice(",", 0)), int(bed.get_slice(",", 1)))
	stand(farm, Vector2(b.x + 2, b.y + 1), Vector2.LEFT)
	farm.set_process(true)
	var prev_reduced: bool = farm.UiMotion.reduced
	farm.UiMotion.reduced = false
	var seat: Dictionary = farm._seat_target()
	farm.context_action()
	check(farm.player.seat_pose == "" and is_instance_valid(farm.modal) and farm.modal_kind == "confirm", "先问要不要睡，人还站着")
	farm._go_to_bed(seat)  # 选“是”
	check(farm.player.seat_pose == "lie" and farm.player.cat_ready() and not is_instance_valid(farm.modal), "选是：上床进入躺姿分层动画")
	check(farm.player.cat_frame() == "lie_edge", "先坐床沿（lie_edge）")
	check(farm.player.sleepwear and str(farm.player._cat_sheet("lie").get("top").resource_path).contains("top_pajama"), "自家床上穿睡衣")
	var day := int(farm.state.day)
	farm._tick_chairs(0.30)
	check(farm.player.cat_frame() == "lie_in" and int(farm.state.day) == day, "再钻被子（lie_in），还没睡")
	farm._tick_chairs(0.22)
	check(farm.player.cat_frame() == "lie" and not farm.seat_fronts.is_empty() and int(farm.session.view().day) == day, "被子盖好（lie + 前挡被子），马上要睡")
	farm._tick_chairs(0.05)
	# 盖好就睡（问过了，不再弹确认）：无头测试里 _sleep 直接执行睡觉命令并站起来
	check(not farm._bed_ask_pending and farm.player.seat_pose == "" and not (is_instance_valid(farm.modal) and farm.modal_kind == "confirm"), "盖好就睡（问过了，不再弹确认）")
	# 早上起床（2026-11-19 睡衣）：睡完人留在床上穿睡衣，结算窗关了倒着起身，站起来换回衣服
	farm._close_modal()
	# 无头测试里 _sleep 直接站起来了：摆回“穿睡衣躺在床上”再验起床
	farm.player.sleepwear = true
	farm._sit_on(seat)
	farm.player.seated_t = 1.0
	farm._after_sleep_in_bed()
	check(farm.player.seat_pose == "lie" and farm.player.sleepwear and farm._wake_rise_pending, "睡完留在床上穿睡衣")
	farm._tick_chairs(0.05)
	check(farm.player.rising and farm.player.cat_frame() == "lie_in", "能动了先掀被子正在起身")
	farm._tick_chairs(0.30)
	check(farm.player.cat_frame() == "lie_edge" and farm.player.sleepwear, "再坐床沿，还穿睡衣")
	farm._tick_chairs(0.30)
	check(farm.player.seat_pose == "" and not farm.player.sleepwear and not farm.player.rising, "站起来换回衣服")
	farm.UiMotion.reduced = prev_reduced
	farm.set_process(false)
	farm.queue_free()

func test_chair_object() -> void:
	var farm = await new_farm("chair")
	check(farm.start_new_game().get("ok", false), "椅子：开新档")
	farm._close_modal()
	give(farm, [["furn_f01_02", 1]])
	farm.session._area = "farm"
	farm.session.set_player_position(Map.SPAWN)
	farm._enter_home()
	stand(farm, Vector2(10, 7), Vector2.DOWN)
	farm._command("decor_place", {"item_id": "furn_f01_02", "x": 10, "y": 8, "dir": "up"})
	farm._sync_view()
	var seats: Array = farm.session.seats("home").filter(func(x): return x.get("key", "") == "10,8")
	check(seats.size() == 1 and Seats.movable(seats[0]) and str(seats[0].face) == "up", "家里摆一把朝上的椅子，是能拉出来的单独一件")
	if seats.is_empty():
		farm.queue_free()
		return
	var seat: Dictionary = seats[0]
	var id := str(seat.id)
	var pull: Vector2 = Seats.pull_dir(str(seat.face))
	await process_frame  # 家里的摆设节点在画面刷新时才建
	await process_frame
	var found: Array = farm._chair_node(seat)
	check(not found.is_empty() and str(seat.art) in (found[0] as Node).get_meta("arts", []), "找得到家里这把椅子那一件（按图认，不会拿成同一格的地毯）")
	if found.is_empty():
		farm.queue_free()
		return
	var base: Vector2 = found[1]
	var spot: Vector2 = farm.session.player_position
	farm.set_process(true)
	farm.context_action()
	check(str(farm._player_chair.get("phase", "")) == "pull" and farm.player.seat_pose == "" and farm.session.seat_of("player") == id, "对着椅子按互动键：先拉椅子，人还站着，会话里已经算坐下")
	farm._tick_chairs(farm.CHAIR_PULL_TIME * 0.5)
	var half: Vector2 = (found[0] as Node2D).position - base
	check(half.dot(pull) > 0.0 and half.length() < Seats.CHAIR_PULL, "椅子在往外滑（%s）" % half)
	farm._tick_chairs(farm.CHAIR_PULL_TIME)
	check(farm.player.seat_pose == "chair" and farm.player.seat_face == "up" and ((found[0] as Node2D).position - base).distance_to(pull * Seats.CHAIR_PULL) < 0.01, "拉到头，人坐上去")
	farm._tick_chairs(farm.CHAIR_SETTLE_TIME + 0.01)
	farm._tick_chairs(0.02)
	check(str(farm._player_chair.phase) == "hold" and ((found[0] as Node2D).position - base).distance_to(pull * Seats.CHAIR_TUCK) < 0.01, "椅子带着人往里收一点")
	check(farm.player.position.distance_to(Vector2((seat.pos as Vector2).x, float(seat.sort)) + pull * Seats.CHAIR_TUCK) < 0.01, "人跟着椅子收进去")
	await process_frame
	check(farm.seat_fronts.size() == 1 and farm.seat_fronts[0].position.y > farm.player.position.y, "朝上坐：椅背画在人前面")
	# 家里的摆设重画（视图同步重建节点）：椅子还在收着的位置
	farm.area_roots["home"].set_decor({})
	farm._sync_view()
	await process_frame
	await process_frame
	check(not is_instance_valid(found[0]), "摆设重画：原来那一件换成了新的")
	farm._tick_chairs(0.02)
	var again: Array = farm._chair_node(seat)
	check(not again.is_empty() and ((again[0] as Node2D).position - (again[1] as Vector2)).distance_to(pull * Seats.CHAIR_TUCK) < 0.01 and (again[1] as Vector2) == base, "摆设重画后椅子还在收着的位置")
	# 按方向键起身：椅子推回去，人站回原处
	farm._stand_up()
	farm._tick_chairs(farm.CHAIR_PUSH_TIME * 0.5)
	var back: Vector2 = (again[0] as Node2D).position - base
	check(farm.player.seat_pose == "" and farm.player.position == spot and back.dot(pull) > 0.0 and back.length() < Seats.CHAIR_TUCK, "起身：人站回原处，椅子往回推")
	farm._tick_chairs(farm.CHAIR_PUSH_TIME)
	farm._tick_chairs(0.02)
	check((again[0] as Node2D).position == base and not farm._chair_off.has(id) and farm._player_chair.is_empty(), "椅子推回原位")
	farm.set_process(false)
	farm.queue_free()


## 分类和撤销规则（纯函数）。
func test_rules() -> void:
	check(HomeDecor.category_of("decor_plant") == "floor" and HomeDecor.category_of("decor_rug") == "rug" and HomeDecor.category_of("decor_bug_frame") == "wall", "furniture sorts into floor, rug and wall")
	check(HomeDecor.category_of("wall_white") == "wallpaper" and HomeDecor.category_of("floor_wood") == "flooring", "wallpaper and flooring have their own tabs")
	var top := ""
	for id in Config.DECOR:
		if Config.DECOR[id].place == "indoor" and Config.decor_kind(id) == "top": top = id
	check(top != "" and HomeDecor.category_of(top) == "top", "small table pieces have their own tab")
	check(HomeDecor.category_of(str(Config.DECOR.keys().filter(func(id): return Config.DECOR[id].place == "outdoor")[0])) == "", "outdoor decorations are not in the house menu")
	check(HomeDecor.items_in("floor", {"decor_plant": 2, "decor_rug": 1, "decor_shelf": 0}) == ["decor_plant"], "only what you own, in this tab")
	check(HomeDecor.item_label("furn_f01_02", 2).contains("能转向") and HomeDecor.item_label("decor_shelf", 1).contains("2×1"), "the button says how big it is and whether it turns")
	var place := {"type": "place", "to": {"x": 3, "y": 4, "value": "decor_rug", "area": "home"}}
	check(HomeDecor.undo_commands(place) == [["decor_take", {"x": 3, "y": 4, "layer": "rug"}]] and HomeDecor.undo_area(place) == "home", "undo a placed rug: take just the rug")
	var move := {"type": "move", "from": {"x": 1, "y": 1, "value": "furn_f01_02@left", "area": "home"}, "to": {"x": 5, "y": 5, "value": "furn_f01_02@left", "area": "home_2f"}}
	check(HomeDecor.undo_commands(move).size() == 1 and HomeDecor.undo_area(move) == "home_2f", "a piece carried upstairs is undone back into the bag")
	move.to.area = "home"
	check(HomeDecor.undo_commands(move)[1] == ["decor_place", {"item_id": "furn_f01_02", "x": 1, "y": 1, "dir": "left"}], "a move on one floor is undone back to where it was, facing the same way")
	check(HomeDecor.undo_commands({"type": "style", "slot": "wall", "old": "", "new": "wall_white"}) == [["decor_style", {"item_id": "", "slot": "wall"}]], "undo a new wallpaper: back to the default wall")


func test_hold() -> void:
	var farm = await new_farm("hold")
	check(farm.start_new_game().get("ok", false), "new game")
	farm._close_modal()
	give(farm, [["decor_plant", 2], ["decor_rug", 1], ["wall_white", 1], ["furn_f01_02", 1]])
	farm.session._area = "farm"
	farm.session.set_player_position(Map.SPAWN)
	farm._enter_home()
	check(farm.area == "home", "inside")
	stand(farm, Vector2(10, 7), Vector2.DOWN)
	farm.show_decor()
	var floor_tab := find_button(farm.modal_body, "落地家具")
	check(floor_tab != null and floor_tab.get_node_or_null("PopupSelected") != null and find_button(farm.modal_body, "盆栽") != null, "the menu opens on standing furniture")
	farm._decor_tab("rug")
	var rug_tab := find_button(farm.modal_body, "地毯")
	check(rug_tab != null and rug_tab.get_node_or_null("PopupSelected") != null and find_button(farm.modal_body, "盆栽") == null, "tabs switch the list")
	# 拿在手上：菜单收起，面前绿框
	farm._decor_hold_start("decor_plant")
	farm._update_decor_hold()
	check(not is_instance_valid(farm.modal) and farm.decor_hold.at == Vector2i(10, 8) and farm.decor_hold.error == "", "the plant waits right in front and fits")
	check(farm.area_roots["home"].ghost.get("ok") == true and farm.area_roots["home"].ghost.rect == Rect2i(10, 8, 1, 1), "a green box shows where it goes")
	farm._decor_drop()
	check(home_of(farm).get("10,8") == "decor_plant" and farm.decor_hold.get("item", "") == "decor_plant", "dropped; the second plant stays in hand")
	stand(farm, Vector2(12, 2), Vector2.UP)
	check(farm.decor_hold.error == "decor_out_of_room" and farm.area_roots["home"].ghost.get("ok") == false, "facing the wall the box turns red")
	farm._decor_drop()
	check(home_of(farm).values().count("decor_plant") == 1, "a red box does not place anything")
	farm._decor_cancel()
	check(farm.decor_hold.is_empty() and farm.area_roots["home"].ghost.is_empty() and farm._quantity("decor_plant") == 1, "putting it back leaves it in the bag")
	# 撤销刚才摆的
	check(farm.decor_undo.size() == 1, "one step to undo")
	farm._decor_undo_last()
	check(not home_of(farm).has("10,8") and farm._quantity("decor_plant") == 2, "undo takes the plant back")
	# 转向：椅子转左
	stand(farm, Vector2(10, 7), Vector2.DOWN)
	farm._decor_hold_start("furn_f01_02")
	farm._decor_rotate()
	farm._update_decor_hold()
	check(farm.decor_hold.dir == "left" and farm.area_roots["home"].ghost.value == "furn_f01_02@left", "the chair turns")
	farm._decor_drop()
	check(home_of(farm).get("10,8") == "furn_f01_02@left", "and lands facing left")
	# 拿起书架挪位置，再撤销
	var shelf: String = home_of(farm).keys().filter(func(k): return home_of(farm)[k] == "decor_shelf")[0]
	var at := Vector2i(int(shelf.get_slice(",", 0)), int(shelf.get_slice(",", 1)))
	stand(farm, Vector2(at.x, at.y + 1), Vector2.UP)
	farm._decor_pick_up()
	check(farm.decor_hold.get("item", "") == "decor_shelf" and not home_of(farm).has(shelf), "the shelf is lifted to move it")
	stand(farm, Vector2(14, 5), Vector2.DOWN)
	farm._decor_drop()
	check(home_of(farm).get("14,6") == "decor_shelf" and farm.decor_hold.is_empty(), "the shelf moved")
	farm._decor_undo_last()
	check(home_of(farm).get(shelf) == "decor_shelf" and not home_of(farm).has("14,6"), "undo puts it back where it was")
	# 拿起来又放回：回原处
	stand(farm, Vector2(at.x, at.y + 1), Vector2.UP)
	farm._decor_pick_up()
	farm._decor_cancel()
	check(home_of(farm).get(shelf) == "decor_shelf", "putting a lifted piece back returns it to its spot")
	# 收进背包再撤销
	stand(farm, Vector2(10, 7), Vector2.DOWN)
	farm._decor_store()
	check(not home_of(farm).has("10,8") and farm._quantity("furn_f01_02") == 1, "stored in the bag")
	farm._decor_undo_last()
	check(home_of(farm).get("10,8") == "furn_f01_02@left", "undo stands the chair back, still facing left")
	# 换墙纸再撤销
	farm._decor_style("wall_white")
	var view = farm.area_roots["home"]
	var pattern := []
	for x in 24: pattern.append(view._wall_column(view._style_tex("wall"),x*16).resource_path)
	var path: String = temp_root.path_join("wall_columns.json")
	var saved: Dictionary = farm.session.save_game(path)
	check(saved.ok,"保存已换墙纸 " + str(saved.get("error","")))
	var loaded = preload("res://runtime/game_session.gd").new()
	loaded.configure_map("clear_farm")
	var result: Dictionary = loaded.load_game(path)
	check(result.ok,"读取已换墙纸的存档 " + str(result.get("error","")))
	var returned = preload("res://ui/clear_farm/area_view.gd").new()
	returned.area_id="home"
	returned.set_decor(loaded.view().get("decor",{}))
	for x in 24:
		check(returned._wall_column(returned._style_tex("wall"),x*16).resource_path==pattern[x],"换墙纸存读后同一列同图 "+str(x))
	returned.free()
	check(str(farm.state.get("decor", {}).get("wall", "")) == "wall_white", "new wallpaper")
	farm._decor_undo_last()
	check(not farm.state.get("decor", {}).has("wall") and farm._quantity("wall_white") == 1, "undo brings the old wall back")
	farm._close_modal()
	# 拿着家具出门：自动放回
	farm._decor_hold_start("decor_plant")
	farm.session._area = "farm"
	farm.session.set_player_position(Map.SPAWN)
	farm.area = "farm"
	farm._update_decor_hold()
	check(farm.decor_hold.is_empty(), "leaving the house puts it back")
	farm.queue_free()


func test_altar_ui_and_fx() -> void:
	var farm = await new_farm("altar_fx")
	check(farm.start_new_game().ok, "开档测试爷爷奶奶祭坛互动与动效")
	farm._close_modal()
	farm.session.set_player_position(Map.SPAWN)
	farm._enter_home()
	var altar := HomeLayout.altar_rect(0, "home")
	stand(farm, Vector2(altar.position.x + 1, altar.end.y), Vector2.UP)
	check(farm._home_spot() == "altar", "站在祭坛正前方，互动点为 altar")
	check(farm._world_hint().contains("祭坛"), "站在祭坛前底栏提示祭坛")
	farm.context_action()
	check(farm.message.contains("爷爷") and farm.message.contains("奶奶"), "按互动键弹出爷爷奶奶祭坛旁白: " + farm.message)
	var overlay = farm.area_roots.get("home")
	var fx = overlay.altar_fx() if overlay != null and overlay.has_method("altar_fx") else null
	check(fx != null, "主角家场景挂有祭坛动态分件节点")
	if fx != null:
		fx.advance_to(0.0)
		var lf0: int = fx.get_node("左烛火").frame
		var rf0: int = fx.get_node("右烛火").frame
		var sm0: int = fx.get_node("香烟").frame
		check(lf0 != rf0, "两支蜡烛火光起始帧错开不同步")
		fx.advance_to(0.35)
		check(fx.get_node("左烛火").frame != lf0 and fx.get_node("香烟").frame != sm0, "推进时间后烛火与香烟帧号变化")
		var paths := {}
		for season in ["spring", "summer", "autumn", "winter"]:
			overlay.set_season(season)
			var lp: String = fx.get_node("左花瓶").texture.resource_path
			var rp: String = fx.get_node("右花瓶").texture.resource_path
			check(lp.contains("/%s/" % season) and lp == rp and fx.get_node("右花瓶").flip_h, "季节 %s 花瓶贴图切换且右瓶镜像" % season)
			paths[season] = lp
		check(paths.size() == 4, "四季花瓶贴图各不相同")
	farm.queue_free()
