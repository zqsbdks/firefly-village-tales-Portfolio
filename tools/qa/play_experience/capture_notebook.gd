extends SceneTree
const InsectLook = preload("res://ui/components/insect_look.gd")
## 手账界面截图（2026-11-11 界面重设计自查用）：开新档，在界面视图里临时装作见过一些村民、登记过一些鱼和虫（只改视图，不改存档），
## 把手账各页、村民详情、图鉴详情、商店窗口各截一张。
## Godot_console --path . --resolution 1280x720 --position -6000,-6000 --fixed-fps 30 --script res://tools/qa/play_experience/capture_notebook.gd -- out=<目录>

var farm
var out_dir := "res://.test_runs/ui_redesign/shots/"
var count := 0
var mode := "shots"            # shots：逐页截图；record：按约 1 分钟的流程操作一遍（配 --write-movie 录有声视频）
var cursor: Polygon2D          # 录像里看得见的假光标（系统光标录不进去）
var mouse := Vector2(320, 300) # 假光标的位置（界面 640×360 坐标）
var frames := 0
var captions: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		if a.begins_with("mode="): mode = a.substr(5)
	if not out_dir.ends_with("/"): out_dir += "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _wait(seconds: float) -> void:
	for i in maxi(1, int(seconds * 30.0)): await process_frame


func shot(name: String) -> void:
	count += 1
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%02d_%s.png" % [out_dir, count, name]))
	print("SHOT ", name)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_notebook/"
	root.add_child(farm)
	process_frame.connect(func(): farm.focused = true)
	await _wait(0.5)
	print("SHOT 开新档 ", farm.start_new_game("", {"name": "小禾", "gender": "male", "farm": ""}).get("ok", false))
	farm._close_modal()
	farm._hide_tip()
	farm.guide.enabled = false
	await _wait(1.0)
	_pretend()
	if mode == "hud":
		await _hud_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "outline2":
		await _outline2_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "bag":
		await _bag_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "start":
		await _start_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "journal":
		await _journal_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "codex":
		await _codex_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "detail":
		await _detail_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "look":
		await _look_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "outline":
		await _outline_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "glow":
		await _glow_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "frame":
		await _frame_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "talk":
		await _talk_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode == "shop":
		await _shop_shots()
		print("SHOT 完成 ", count)
		quit()
		return
	if mode in ["record", "record2", "record3", "record4", "record5", "record6", "record7", "record8", "record9", "record10", "record11", "record12", "record13"]:
		process_frame.connect(func(): frames += 1)
		if mode == "record": await _record()
		elif mode == "record2": await _record2()
		elif mode == "record4": await _record4()
		elif mode == "record5": await _record5()
		elif mode == "record6": await _record6()
		elif mode == "record7": await _record7()
		elif mode == "record8": await _record8()
		elif mode == "record9": await _record9()
		elif mode == "record10": await _record10()
		elif mode == "record11": await _record11()
		elif mode == "record12": await _record12()
		elif mode == "record13": await _record13()
		else: await _record3()
		_write_srt()
		print("SHOT 录完 ", frames)
		quit()
		return
	farm.show_menu("bag")
	await _wait(1.0)
	shot("背包")
	farm._pick_bag_slot(2)
	await _wait(0.6)
	shot("背包_选中")
	farm.show_menu("social")
	await _wait(1.2)
	shot("村民名册")
	farm._book_spread_turn(1)
	await _wait(1.0)
	shot("村民名册_第二面")
	farm._book_spread_turn(-1)
	var who := ""
	for p in farm.state.characters:
		if p.get("met", false) and who == "": who = str(p.id)
	farm._book_open_detail(who)
	await _wait(1.0)
	shot("村民详情")
	farm._book_back()
	farm.show_menu("codex")
	await _wait(1.2)
	shot("图鉴_鱼")
	var fish := ""
	for e in farm.state.progression.catalog:
		if str(e.category) == "fish" and fish == "": fish = str(e.id)
	farm._book_open_detail(fish)
	await _wait(1.0)
	shot("图鉴_鱼详情")
	farm._book_back()
	farm._book_codex_kind("insect")
	await _wait(1.0)
	shot("图鉴_虫")
	for page in ["craft", "skills", "collection", "achievements", "calendar", "map", "settings", "exit"]:
		farm.show_menu(page)
		await _wait(0.9)
		shot("手账_" + page)
	farm._close_modal()
	farm.show_shipping(); farm.finish_rows()
	await _wait(0.8)
	shot("出货窗口")
	farm._close_modal()
	print("SHOT 完成 ", count)
	quit()


## 只改界面视图：前 20 个村民算见过、给些好感，登记 14 种鱼、20 种虫。
func _pretend() -> void:
	var people: Array = farm.state.get("characters", [])
	var social: Dictionary = farm.state.get("social", {})
	for i in mini(20, people.size()):
		people[i]["met"] = true
		people[i]["talked_today"] = i % 3 == 0
		var row: Dictionary = social.get(people[i].id, {})
		row["stars"] = [0, 2, 5, 8, 10, 3, 1][i % 7]
		social[people[i].id] = row
	farm.state["social"] = social
	var catalog: Array = farm.state.get("progression", {}).get("catalog", [])
	var fish_ids: Array = farm.session.FarmFishing.MAP_IDS
	for i in mini(14, fish_ids.size()):
		catalog.append({"id": str(fish_ids[i * 2 % fish_ids.size()]), "name": farm._item_name(str(fish_ids[i * 2 % fish_ids.size()])), "category": "fish", "count": i + 1, "best_size": 8 + i * 3})
	var bug_ids: Array = farm.session.InsectLife.species().keys()
	for i in mini(20, bug_ids.size()):
		var id := str(bug_ids[i * 3 % bug_ids.size()])
		catalog.append({"id": id, "name": str(farm.session.InsectLife.metadata(id).get("name", id)), "category": "insect", "count": i + 1, "best_size": 120 + i * 17})
	farm.state.progression["catalog"] = catalog


# ---------------------------------------------------------------- 录像模式
func caption(text: String) -> void:
	captions.append([frames, text])
	print("SHOT 字幕 ", text)


func _write_srt() -> void:
	var srt := ""
	for i in captions.size():
		var a: int = captions[i][0]
		var b: int = captions[i + 1][0] if i + 1 < captions.size() else frames
		srt += "%d" % (i + 1) + char(10) + "%s --> %s" % [_stamp(a), _stamp(maxi(b, a + 30))] + char(10) + str(captions[i][1]) + char(10) + char(10)
	var f := FileAccess.open(ProjectSettings.globalize_path(out_dir + "steps.srt"), FileAccess.WRITE)
	f.store_string(srt)
	f.close()


func _stamp(frame: int) -> String:
	var ms := int(frame * 1000.0 / 30.0)
	return "%02d:%02d:%02d,%03d" % [ms / 3600000, ms / 60000 % 60, ms / 1000 % 60, ms % 1000]


func _key(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame


## 鼠标事件按窗口像素发（界面坐标 × 窗口放大倍数），和真鼠标走同一条路。
func _mouse_event(e: InputEventMouse) -> void:
	var k := Vector2(root.size) / Vector2(640, 360)
	e.position = mouse * k
	e.global_position = mouse * k
	Input.parse_input_event(e)
	if cursor != null: cursor.position = mouse


## 假光标慢慢移到 at（界面坐标），路上一直发移动事件，悬停动画才会触发。
func move_to(at: Vector2, seconds := 0.5) -> void:
	var from := mouse
	var steps := maxi(2, int(seconds * 30.0))
	for i in steps:
		var t := float(i + 1) / steps
		mouse = from.lerp(at, t * t * (3.0 - 2.0 * t))
		_mouse_event(InputEventMouseMotion.new())
		await process_frame


func click() -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		_mouse_event(e)
		await process_frame
		await process_frame
	await _wait(0.2)


func center_of(node_name: String) -> Vector2:
	var node = farm.modal.find_child(node_name, true, false) if is_instance_valid(farm.modal) else null
	return node.get_global_rect().get_center() if node is Control else mouse


func hover(node_name: String, stay := 0.6) -> void:
	await move_to(center_of(node_name), 0.45)
	await _wait(stay)


func press(node_name: String) -> void:
	await move_to(center_of(node_name), 0.45)
	await _wait(0.25)
	await click()


func _record() -> void:
	_make_cursor()
	caption("按 Esc 打开手账")
	await _wait(1.5)
	await _key(KEY_ESCAPE)
	await _wait(1.6)
	caption("背包：格子里是图标，鼠标放上去会放大")
	for i in [0, 4, 6, 8]: await hover("slot_%d" % i, 0.35)
	await press("slot_2")
	await _wait(1.2)
	caption("点页签翻到村民名册")
	await press("tab_social")
	await _wait(1.6)
	var met: Array = farm.state.characters.filter(func(p): return p.get("met", false))
	for i in [0, 2, 4]: await hover("person_" + str(met[i].id).trim_prefix("npc."), 0.55)
	await press("pager_next")
	await _wait(1.2)
	await press("pager_prev")
	await _wait(0.8)
	caption("点一个人看详情：喜欢的、不喜欢的、送过的礼")
	await press("person_" + str(met[3].id).trim_prefix("npc."))
	await _wait(3.0)
	await hover("book_back", 0.5)
	await click()
	await _wait(1.0)
	caption("键盘右键翻到图鉴：没登记的是黑剪影")
	await _key(KEY_D)
	await _wait(1.8)
	var grid = farm.modal.find_child("codex_grid_0", true, false)
	var known: Array = grid.get_children().filter(func(c): return not c.disabled)
	for i in mini(3, known.size()):
		await move_to(known[i].get_global_rect().get_center(), 0.45)
		await _wait(0.5)
	caption("点一张标本卡看详情")
	await move_to(known[0].get_global_rect().get_center(), 0.4)
	await click()
	await _wait(3.0)
	await _key(KEY_ESCAPE)
	await _wait(1.0)
	await press("codex_insect")
	await _wait(1.8)
	caption("制作、技能、日历、地图、设置")
	for page in ["craft", "skills", "calendar", "map", "settings"]:
		await press("tab_" + page)
		await _wait(1.4)
	caption("再按 Esc 合上；别的窗口也换了新样子")
	await _key(KEY_ESCAPE)
	await _wait(1.0)
	farm.show_shipping(); farm.finish_rows()
	await _wait(1.2)
	await move_to(Vector2(320, 296), 0.5)
	await _wait(1.2)
	farm._close_modal()
	await _wait(0.8)


# ---------------------------------------------------------------- 主画面模式（mode=hud）：状态卡、快捷栏在几种情况下的样子
func _hud_shots() -> void:
	farm.guide.enabled = true
	farm._show_tip("day1_farm")
	await _wait(0.6)
	shot("主画面_开局")
	farm._hide_tip()
	farm.key_help_until = 0.0
	await _wait(0.5)
	shot("主画面_说明收起")
	farm.state["stamina"] = 22
	farm.state["hp"] = 60
	farm.state["minute"] = 15 * 60 + 40
	farm.state["money"] = 123456
	farm.hotbar_index = 6
	farm._hud_dirty = true
	await _wait(0.5)
	shot("主画面_体力低_受伤")
	farm.message = "收获已放入背包。"
	farm.message_time = 3.0
	farm._hud_dirty = true
	await _wait(0.3)
	shot("主画面_消息")
	farm.message_time = 0.0
	# 右上角按钮：鼠标移过去展开（2026-11-12）
	farm._tools_mouse(Vector2(560, 100))
	await _wait(0.3)
	shot("主画面_按钮展开")
	farm._tools_hover_until = -1.0
	# 附近能做什么：头顶气泡
	var Map = farm.Map
	for spot in ["水井", "邮筒"]:
		_goto("farm", Map.farm_point(spot) + Vector2(0, 18))
		farm.player.facing = Vector2(0, -1)
		farm._sync_view()
		await _wait(0.4)
		shot("气泡_" + spot)
	var tile := Vector2i(65, 19)
	_goto("farm", Map.tile_center(tile) + Vector2(0, 16))
	farm.player.facing = Vector2(0, -1)
	farm.tool = 2
	farm.act(tile)
	farm._select_seed("turnip")
	farm.act(tile)
	await _wait(0.4)
	shot("气泡_耕地")
	farm.session.advance_time(200.0, false)
	var site: Dictionary = Map.SITES.mira_grocery
	_goto(str(site.area), Vector2(site.position[0], site.position[1]) + Vector2(0, 14))
	farm.player.facing = Vector2(0, -1)
	farm._sync_view()
	await _wait(0.5)
	shot("气泡_店柜台")
	farm.cue_by_key = true  # 刚用键盘的互动键按过：画键帽
	farm._hud_dirty = true
	await _wait(0.3)
	shot("气泡_店柜台_刚按键盘")
	farm.cue_by_key = false
	farm.binds.set_device("pad")
	await _wait(0.3)
	shot("气泡_店柜台_手柄")
	farm.binds.set_device("keyboard")


# ---------------------------------------------------------------- 商店和结算模式（mode=shop）
func _goto(area: String, pos: Vector2) -> void:
	farm.session._area = area
	farm.session.set_player_position(pos)
	farm._apply_area()
	farm.player.position = pos


func _shop_shots() -> void:
	var Map = farm.Map
	farm.session.advance_time(200.0, false)  # 到 9 点多，店开门
	var site: Dictionary = Map.SITES.mira_grocery
	_goto(str(site.area), Vector2(site.position[0], site.position[1]) + Vector2(0, 14))
	farm._sync_view()
	farm.show_shop("mira_grocery"); farm.finish_rows()
	await _wait(1.0)
	shot("商店_种子")
	var grid = farm.modal.find_child("shop_grid", true, false)
	if grid != null and grid.get_child_count() > 3: grid.get_child(3).pressed.emit()
	await _wait(0.4)
	var more = farm.modal.find_child("shop_more_five", true, false)
	if more != null: more.pressed.emit()
	await _wait(0.4)
	shot("商店_选中_加数量")
	farm._shop_tab("mira_grocery", "菜谱")
	await _wait(0.5)
	shot("商店_菜谱")
	# 出售一段：先往背包里放几样东西（只改这一局的账本）
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	for pair in [["turnip", 6], ["wood", 20], ["stone", 12]]: doc.state.slots.append({"id": pair[0], "quantity": pair[1], "quality": 0})
	var ledger = farm.session._ledger()
	ledger.load_json(JSON.stringify(doc))
	farm.session.ledger = ledger
	farm._sync_view()
	farm.show_shop("mira_grocery"); farm.finish_rows()
	await _wait(0.4)
	farm.modal_scroll.scroll_vertical = 100000
	await _wait(0.4)
	shot("商店_出售")
	farm._close_modal()
	var bin: Dictionary = Map.SITES.shipping_bin
	_goto(str(bin.area), Vector2(bin.position[0], bin.position[1]) + Vector2(0, 14))
	farm._sync_view()
	farm.show_shipping(); farm.finish_rows()
	await _wait(0.6)
	shot("出货箱")
	farm._close_modal()
	# 每日结算收据：往视图里放一份有出货、有收支的结算（不动存档）
	_goto("farm", Map.SPAWN)
	var seed_id := ""
	for item in farm.state.get("inventory", []):
		if str(item.id).ends_with("_seed") and seed_id == "": seed_id = str(item.id)
	farm.state["last_day_end"] = {"day": 3, "reason": "sleep", "shipping_income": 730, "earned": 120, "spent": 260, "medical_fee": 0, "losses": [],
		"shipped": [{"name": "芜菁", "item_id": "turnip", "quality": 0, "quantity": 6, "value": 360, "group": "种田"},
			{"name": "芜菁", "item_id": "turnip", "quality": 1, "quantity": 2, "value": 150, "group": "种田"},
			{"name": "木材", "item_id": "wood", "quality": 0, "quantity": 20, "value": 220, "group": "采集"}]}
	farm.show_day_report()
	await _wait(0.25)
	shot("结算收据_进场中")
	await _wait(1.2)
	shot("结算收据")
	farm._close_modal()
	# 获得物品弹出
	farm._pop_gain("wood", 3)
	await _wait(0.3)
	farm._pop_gain("stone", 1)
	if seed_id != "": farm._pop_gain(seed_id, 5)
	await _wait(0.5)
	shot("获得物品弹出")


func _make_cursor() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	cursor = Polygon2D.new()
	cursor.polygon = PackedVector2Array([Vector2(0, 0), Vector2(0, 11), Vector2(3, 8.5), Vector2(5.2, 13), Vector2(7, 12.2), Vector2(4.8, 7.8), Vector2(8.5, 7.5)])
	cursor.color = Color("fffdf5")
	var edge := Line2D.new()
	edge.points = cursor.polygon
	edge.closed = true
	edge.width = 0.9
	edge.default_color = Color("2b2118")
	cursor.add_child(edge)
	cursor.position = mouse
	layer.add_child(cursor)


func _over_cell(index: int) -> void:
	var grid = farm.modal.find_child("shop_grid", true, false) if is_instance_valid(farm.modal) else null
	if grid != null and index < grid.get_child_count(): await move_to(grid.get_child(index).get_global_rect().get_center(), 0.4)


## 第二段录像（mode=record2，约 1 分钟）：状态卡、快捷栏、商店货架、获得物品弹出、结算收据、手账其余页。
func _record2() -> void:
	_make_cursor()
	farm.key_help_until = 0.0
	caption("状态卡：日晷、日期天气、时间和钱，细条是体力和水")
	await _wait(1.2)
	await move_to(Vector2(560, 36), 0.8)
	await _wait(2.4)
	caption("快捷栏：选中的格子抬高、套红圈")
	await move_to(Vector2(300, 300), 0.6)
	for code in [KEY_2, KEY_4, KEY_7, KEY_1]:
		await _key(code)
		await _wait(0.6)
	caption("杂货店：货架一格一件，点一件右边出物品卡")
	var Map = farm.Map
	farm.session.advance_time(200.0, false)
	var site: Dictionary = Map.SITES.mira_grocery
	_goto(str(site.area), Vector2(site.position[0], site.position[1]) + Vector2(0, 14))
	farm._sync_view()
	await _wait(0.8)
	farm.show_shop("mira_grocery"); farm.finish_rows()
	await _wait(1.6)
	for i in [1, 5, 9]:
		await _over_cell(i)
		await _wait(0.5)
	await _over_cell(3)
	await click()
	await _wait(0.9)
	caption("定数量：按钮写总价，下面写买完剩多少钱")
	await press("shop_more")
	await _wait(0.5)
	await press("shop_more")
	await _wait(0.9)
	await press("shop_buy")
	await _wait(1.4)
	caption("货多了分页签、分面翻")
	await press("shop_tab_2")
	await _wait(1.2)
	await press("shop_next")
	await _wait(1.0)
	await press("shop_tab_0")
	await _wait(0.8)
	caption("买到、捡到东西，左下角弹一张小卡片")
	await _over_cell(0)
	await click()
	await _wait(0.3)
	await press("shop_buy")
	await _wait(0.3)
	farm._close_modal()
	await move_to(Vector2(150, 250), 0.5)
	await _wait(2.4)
	caption("结算收据：合计滚到位、盖章，明细逐行出来（演示数据）")
	farm.state["last_day_end"] = {"day": 3, "reason": "sleep", "shipping_income": 730, "earned": 120, "spent": 260, "medical_fee": 0, "losses": [],
		"shipped": [{"name": "芜菁", "item_id": "turnip", "quality": 0, "quantity": 6, "value": 360, "group": "种田"},
			{"name": "芜菁", "item_id": "turnip", "quality": 1, "quantity": 2, "value": 150, "group": "种田"},
			{"name": "木材", "item_id": "wood", "quality": 0, "quantity": 20, "value": 220, "group": "采集"}]}
	farm.show_day_report()
	await move_to(Vector2(330, 200), 0.6)
	await _wait(4.0)
	farm._close_modal()
	caption("手账其余页：技能、成就、日历、地图、设置")
	await _key(KEY_ESCAPE)
	await _wait(1.4)
	for page in ["skills", "achievements", "calendar", "map", "settings"]:
		await press("tab_" + page)
		await _wait(1.5)
	await _key(KEY_ESCAPE)
	await _wait(1.0)


## 第三段录像（mode=record3）：右上角按钮收起、头顶气泡、黄便利贴、村民详情的送礼记录。
func _record3() -> void:
	_make_cursor()
	farm.key_help_until = 0.0
	var Map = farm.Map
	caption("右上角那排按钮平时收起，鼠标移过去才出来")
	await move_to(Vector2(300, 220), 0.3)
	await _wait(1.6)
	await move_to(Vector2(560, 104), 0.8)
	await _wait(1.6)
	await move_to(Vector2(300, 220), 0.6)
	await _wait(1.4)
	caption("点状态卡右下角的小齿轮就一直开着，再点收起")
	await move_to(Vector2(625, 75), 0.7)
	await click()
	await move_to(Vector2(330, 230), 0.6)
	await _wait(1.6)
	await move_to(Vector2(625, 75), 0.6)
	await click()
	await move_to(Vector2(330, 250), 0.6)
	await _wait(1.0)
	caption("附近能做什么：头顶小气泡，按键加动作图标，不写字")
	_goto("farm", Map.SPAWN)
	farm.player.facing = Vector2(0, -1)
	farm._sync_view()
	await _wait(1.8)
	for spot in ["邮筒", "水井"]:
		_goto("farm", Map.farm_point(spot) + Vector2(0, 18))
		farm.player.facing = Vector2(0, -1)
		farm._sync_view()
		await _wait(1.8)
	caption("对着田：作物、还要几天、浇没浇水")
	var tile := Vector2i(65, 19)
	_goto("farm", Map.tile_center(tile) + Vector2(0, 16))
	farm.player.facing = Vector2(0, -1)
	farm.tool = 2
	farm.act(tile)
	farm._select_seed("turnip")
	farm.act(tile)
	await _wait(2.0)
	farm.tool = 3
	farm.act(tile)
	await _wait(2.0)
	caption("店里柜台前：进店")
	farm.session.advance_time(200.0, false)
	var site: Dictionary = Map.SITES.mira_grocery
	_goto(str(site.area), Vector2(site.position[0], site.position[1]) + Vector2(0, 14))
	farm.player.facing = Vector2(0, -1)
	farm._sync_view()
	await _wait(2.2)
	caption("新手便签换成黄便利贴")
	farm.guide.enabled = true
	farm._show_tip("day1_farm")
	await _wait(3.0)
	farm._hide_tip()
	caption("村民详情：送过的礼，鼠标放上去写日子和喜不喜欢")
	_pretend()  # 前面几次重算视图把“见过”冲掉了
	var who := ""
	for p in farm.state.characters:
		if p.get("met", false) and who == "": who = str(p.id)
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.domains.game["gift_log"] = {who: {"turnip": 1, "stone": 1, "wood": 1}}
	var ledger = farm.session._ledger()
	ledger.load_json(JSON.stringify(doc))
	farm.session.ledger = ledger
	farm._sync_view()
	_pretend()
	await _key(KEY_ESCAPE)
	await _wait(1.0)
	await press("tab_social")
	await _wait(1.2)
	await press("person_" + who.trim_prefix("npc."))
	await _wait(1.0)
	var given = farm.modal.find_child("person_given", true, false)
	if given != null and given.get_child_count() > 0:
		await move_to(given.get_child(0).get_global_rect().get_center(), 0.5)
	await _wait(3.0)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _wait(0.8)


# ---------------------------------------------------------------- 对话框、确认窗口、信箱（mode=talk）
func _talk_shots() -> void:
	var who := ""
	for p in farm.state.characters:
		if p.get("met", false) and who == "": who = str(p.id)
	farm._new_modal(str(farm._character(who).get("name", "")), "早啊。今天风有点大，晒的衣服记得收。田里的菜长得怎么样了？", "dialogue", farm._close_modal, farm.portrait(who, "normal"))
	await _wait(0.8)
	shot("对话框")
	farm._confirm("开始新游戏？", "现在这一局还没睡觉存档的进度会丢掉。", func(): pass, farm._close_modal)
	await _wait(0.8)
	shot("确认窗口")
	farm.show_mailbox()
	await _wait(0.8)
	shot("信箱")
	var letters: Array = farm.session.letters_status().get("letters", [])
	var with_body := {}
	for l in letters:
		if str(l.get("body", "")) != "" and with_body.is_empty(): with_body = l
	if not with_body.is_empty():
		farm._show_letter(with_body)
		await _wait(0.8)
		shot("信纸")
	farm._close_modal()


## 第四段录像（mode=record4）：对话框、确认窗口、信箱。
func _record4() -> void:
	_make_cursor()
	farm.key_help_until = 0.0
	var who := ""
	for p in farm.state.characters:
		if p.get("met", false) and who == "": who = str(p.id)
	caption("和村民说话：名字写在左上角的木牌上")
	await _wait(0.6)
	farm._new_modal(str(farm._character(who).get("name", "")), "早啊。今天风有点大，晒的衣服记得收。田里的菜长得怎么样了？", "dialogue", farm._close_modal, farm.portrait(who, "normal"))
	await _wait(3.4)
	farm._close_modal()
	caption("确认窗口是一张小卡片，做了就改不回来的确认按钮是朱红的")
	farm._confirm("开始新游戏？", "现在这一局还没睡觉存档的进度会丢掉。", func(): pass, farm._close_modal)
	await _wait(0.6)
	await move_to(Vector2(320, 140), 0.7)
	await _wait(2.4)
	farm._close_modal()
	caption("信箱：没拆的信前面盖一枚章")
	farm.show_mailbox()
	await _wait(2.4)
	var row = farm.modal_body.get_child(0) if farm.modal_body.get_child_count() > 0 else null
	if row is HBoxContainer:
		await move_to(row.get_child(row.get_child_count() - 1).get_global_rect().get_center(), 0.6)
		await click()
		await _wait(1.0)
		farm.show_mailbox()
	await _wait(2.4)
	farm._close_modal()
	await _wait(0.6)


# ---------------------------------------------------------------- 小游戏外框和结果卡（mode=frame，共用组件 game_frame.gd）
func _frame_shots() -> void:
	var GameFrame = load("res://ui/components/game_frame.gd")
	var layer := CanvasLayer.new()
	layer.layer = 50
	root.add_child(layer)
	var stage := Control.new()
	stage.size = Vector2(640, 360)
	layer.add_child(stage)
	var water := ColorRect.new()  # 假的小游戏画面（一块水面）
	water.color = Color("5f9fb5")
	water.position = Vector2(150, 30)
	water.size = Vector2(340, 250)
	stage.add_child(water)
	var frame: Control = GameFrame.frame(stage, Rect2(150, 30, 340, 250))
	GameFrame.corner_buttons(frame, func(): print("SHOT 暂停"), func(): print("SHOT 放弃"))
	await _wait(0.6)
	shot("小游戏外框")
	var rows := [{"icon": farm.Notebook.item_icon(farm, "turnip"), "text": "芜菁 ×3", "amount": "+180 G"},
		{"icon": null, "text": "最大 28.4 厘米", "amount": ""}, {"icon": null, "text": "用时 0:42", "amount": ""}]
	var card: Control = GameFrame.result_card(farm.font, "钓到了！", rows, 180, "%+d G", "ur_stamp_new", 11, farm.Notebook.title_font())
	card.position = Vector2(200, 80)
	card.custom_minimum_size = Vector2(240, 0)
	stage.add_child(card)
	await _wait(0.25)
	shot("结果卡_进场中")
	await _wait(1.2)
	shot("结果卡")
	stage.queue_free()
	# 压住再弹：压住 3 个木材，再让背包多 5 个，只弹 +2
	farm.hold_gain("wood", 3)
	var before := int(farm._gain_seen.get("wood", 0))
	var inv: Array = farm.state.get("inventory", [])
	inv.append({"id": "wood", "name": "木材", "quantity": 5, "quality": 0})
	farm._note_gains()
	var chip = farm.gain_box.get_node_or_null("gain_wood") if is_instance_valid(farm.gain_box) else null
	var said := ""
	if chip != null:
		for label in chip.find_children("*", "Label", true, false): said += label.text
	print("SHOT 压住再弹 之前 ", before, " 弹的是 ", said, " 剩下压住 ", farm._gain_hold)


# ---------------------------------------------------------------- 描亮边、光标、停上去的格子信息（mode=glow，用户 2026-11-12 定）
func _hover_on(world: Vector2) -> void:
	# 镜头可能还在跟过来：等两帧再按这时的镜头算一次鼠标在屏幕上的位置
	for i in 2:
		farm.mouse_target = true
		farm.mouse_screen_position = farm.get_global_transform_with_canvas() * world
		farm._update_hover()
		farm._hud_dirty = true
		await process_frame
		await process_frame


func _glow_shots() -> void:
	var Map = farm.Map
	farm.key_help_until = 0.0
	for kind in ["", "object", "talk", "pickup"]:
		var made: Array = farm._cursor_image(kind, 32)
		if not made.is_empty():
			made[0].get_image().save_png(ProjectSettings.globalize_path(out_dir + "cursor_" + (kind if kind != "" else "plain") + ".png"))
			print("SHOT 光标 ", kind, " 尖端 ", made[1], " 大小 ", made[0].get_size())
	for spot in ["水井", "邮筒"]:
		_goto("farm", Map.farm_point(spot) + Vector2(0, 18))
		farm.player.facing = Vector2(0, -1)
		farm.mouse_target = false
		farm._sync_view()
		await _wait(0.4)
		shot("亮边_" + spot)
	var tile := Vector2i(65, 19)
	_goto("farm", Map.tile_center(tile) + Vector2(0, 16))
	farm.player.facing = Vector2(0, -1)
	farm.tool = 2
	farm.act(tile)
	farm._select_seed("turnip")
	farm.act(tile)
	farm.mouse_target = false
	farm._hud_dirty = true
	await _wait(0.4)
	shot("田_没停鼠标")
	await _hover_on(Map.tile_center(tile))
	await _wait(0.4)
	shot("田_鼠标停着")
	print("SHOT 停在田上 鼠标在 ", farm.mouse_screen_position)
	farm.session.advance_time(200.0, false)
	var site: Dictionary = Map.SITES.mira_grocery
	_goto(str(site.area), Vector2(site.position[0], site.position[1]) + Vector2(0, 30))
	farm.player.facing = Vector2(0, -1)
	farm._sync_view()
	await _wait(0.4)  # 等镜头跟过来再算鼠标在屏幕上的位置
	await _hover_on(farm._site_position("mira_grocery") + Vector2(0, -20))
	await _wait(0.5)
	print("SHOT 停在柜台上 ", farm._hover.get("kind", ""), " 鼠标在 ", farm.mouse_screen_position)
	shot("店柜台_鼠标停着")
	farm.settings.set_value("show_cues", true)
	farm.mouse_target = false
	farm._hud_dirty = true
	_goto(str(site.area), Vector2(site.position[0], site.position[1]) + Vector2(0, 14))
	farm._sync_view()
	await _wait(0.4)
	shot("设置打开_气泡")
	farm.settings.set_value("show_cues", false)


# ---------------------------------------------------------------- 沿轮廓描边（mode=outline，用户 2026-11-12：鼠标只换光标，手柄沿目标轮廓描细亮边）
func _both_ways(label: String, mouse_at: Vector2) -> void:
	farm.binds.set_device("pad")
	farm.mouse_target = false
	farm._hud_dirty = true
	await _wait(0.4)
	var cue: Dictionary = farm._world_cue()
	print("SHOT 调试 ", label, " 动作=", cue.act, " 找到=", farm._outline_node(cue), " 描着=", farm._outlined, " 设备=", farm.binds.last_device, " 鼠标=", farm.mouse_target)
	shot(label + "_手柄")
	farm.binds.set_device("keyboard")
	await _hover_on(mouse_at)
	await _wait(0.4)
	var at: Vector2 = farm.mouse_screen_position
	print("SHOT 鼠标 ", label, " ", at.x, " ", at.y, " ", farm._hover.get("kind", ""))
	shot(label + "_鼠标")


func _outline_shots() -> void:
	var Map = farm.Map
	farm.key_help_until = 0.0
	# 地上的格子框：拿着锄头对着空地才出，空手不出（用户 2026-11-12）
	var ground: Vector2 = Map.SPAWN + Vector2(40, 30)
	_goto("farm", Map.SPAWN)
	farm._sync_view()
	await _wait(0.4)
	farm._select_slot(2)
	await _hover_on(ground)
	await _wait(0.3)
	print("SHOT 鼠标 地面_拿锄头 ", farm.mouse_screen_position.x, " ", farm.mouse_screen_position.y, " ", "plain")
	shot("地面_拿锄头")
	farm._select_slot(11)
	await _hover_on(ground)
	await _wait(0.3)
	print("SHOT 鼠标 地面_空手 ", farm.mouse_screen_position.x, " ", farm.mouse_screen_position.y, " ", "plain", " 手里=", farm.tool)
	shot("地面_空手")
	for spot in ["水井", "邮筒"]:
		_goto("farm", Map.farm_point(spot) + Vector2(0, 18))
		farm.player.facing = Vector2(0, -1)
		farm._sync_view()
		await _wait(0.4)
		await _both_ways(spot, Map.farm_point(spot) + Vector2(0, -10))
	farm.session.advance_time(200.0, false)
	var site: Dictionary = Map.SITES.mira_grocery
	_goto(str(site.area), Vector2(site.position[0], site.position[1]) + Vector2(0, 14))
	farm.player.facing = Vector2(0, -1)
	farm._sync_view()
	await _wait(0.6)
	await _both_ways("店柜台", farm._site_position("mira_grocery") + Vector2(0, -20))
	# 村民：挑这张图里一位，主角站到他跟前面朝他
	farm._update_npcs()
	await _wait(0.3)
	var who: Dictionary = {}
	for c in farm.local_characters:
		if str(c.get("area", "")) == farm.area and bool(c.get("visible", true)) and who.is_empty(): who = c
	if who.is_empty():
		print("SHOT 这张图没有村民")
		return
	var feet := Vector2(who.position[0], who.position[1])
	farm.player.position = feet + Vector2(0, 16)
	farm.session.set_player_position(feet + Vector2(0, 16))
	farm.player.facing = Vector2(0, -1)
	await _wait(0.4)
	await _both_ways("村民", feet + Vector2(0, -12))


# ---------------------------------------------------------------- 虫子画风提醒窗和设置（mode=look，用户 2026-11-12）
func _look_shots() -> void:
	farm.key_help_until = 0.0
	farm.settings.set_value("insect_look", "")
	farm.insect_look_due = true
	farm.insect_look_asked = false
	await _wait(0.8)  # 能操作时自己弹出来
	print("SHOT 自动弹出 ", farm.modal_kind)
	shot("虫子画风提醒")
	var card = farm.modal.find_child("insect_look_cute", true, false)
	if card != null:
		await move_to(card.get_global_rect().get_center(), 0.3)
		await _wait(0.4)
		shot("虫子画风提醒_悬停可爱版")
		card.pressed.emit()
	await _wait(0.3)
	print("SHOT 选了 ", farm.settings.get_value("insect_look"), " 现在 ", farm.InsectLook.look, " 窗口 ", farm.modal_kind)
	farm.show_menu("settings")
	farm._book_pick("settings", "access")
	await _wait(0.8)
	shot("设置_虫子画风")
	farm._close_modal()


## 虫子详情面板（2026-11-12）：造一只数据齐全的虫（视图层假数据，只看画面），打开面板截图；再摆一个翻箱组件。
static func detail_bug(farm) -> Dictionary:
	var species := ""
	for id in farm.session.InsectLife.species().keys():
		if str(farm.session.InsectLife.metadata(str(id)).get("name", "")) == "独角仙": species = str(id)
	var stats := {"血量": 96.0, "攻击": 31.0, "防御": 27.0, "耐久": 22.0, "速度": 14.0, "敏捷": 12.0}
	return {"id": "bug:detail0001", "name": "独角仙", "species": species, "level": 4, "xp": 150, "affection": 46, "length": 512,
		"stats": stats, "growth": {"血量": 6, "攻击": 3, "防御": 3, "耐久": 2, "速度": 1, "敏捷": 1}, "fed": {"血量": 0, "攻击": 0, "防御": 0, "耐久": 0, "速度": 0, "敏捷": 0},
		"nourish": {"攻击": 4, "防御": 2}, "feeds": 6, "fed_today": false, "skill_names": ["顶撞", "掀翻", "硬甲"], "learn": 1,
		"passive_name": "夜行", "passive_text": "夜里打斗时速度提高（暂定）", "training": {"assault": 3, "guard": 1},
		"injuries": {"legs": ["L1"]}, "in_bag": true, "adult": true, "shiny": false, "marks": ["well_fed"], "mark_names": [],
		"box_id": "home:12,5", "box_fit": true, "diet": "杂食"}


func _detail_shots() -> void:
	farm.key_help_until = 0.0
	farm.state["insects"] = [detail_bug(farm)]
	farm.state["insect_foods"] = [{"item_id": "turnip", "name": "芜菁", "quantity": 5, "quality": 0, "class": "蔬菜", "points": {"攻击": 2, "血量": 1}, "affection": 2},
		{"item_id": "apple", "name": "苹果", "quantity": 2, "quality": 1, "class": "水果", "points": {"速度": 2, "敏捷": 1}, "affection": 2}]
	farm.state["insect_bag"] = {"ids": ["bug:detail0001"], "slots": 3}
	farm.state["insect_boxes"] = [{"id": "home:12,5", "kind": "kuchiki", "name": "朽木箱", "group": "home", "capacity": 8, "insect_ids": ["bug:detail0001"]},
		{"id": "home:14,5", "kind": "bamboo", "name": "竹笼", "group": "home", "capacity": 8, "insect_ids": []}]
	farm.state["insect_cage"] = {"kind": "small", "name": "小捕虫笼", "capacity": 8, "count": 2, "over": false}
	farm.state["train_gear"] = ["assault"]
	var pager = PagerDots.new()
	pager.position = Vector2(270, 340)
	farm.canvas.add_child(pager)
	pager.set_pages(4, 1)
	farm.show_insect_detail("bug:detail0001", func(changed): print("SHOT 关闭回调 ", changed))
	await _wait(1.2)
	shot("detail")
	var food = farm.insect_detail.find_child("food_turnip", true, false)
	if food != null:
		farm.insect_detail.get_meta("stage").feed_fly(food.icon, food.get_global_rect().get_center())
		await _wait(0.35)
		shot("detail_feed_fly")
		await _wait(0.9)
		shot("detail_feed_eat")
	var release = farm.insect_detail.find_child("detail_release", true, false)
	if release != null:
		release.pressed.emit()
		await _wait(0.4)
		shot("detail_release_ask")
	farm._cancel_modal()
	await _wait(0.3)
	print("SHOT 面板还开着 ", is_instance_valid(farm.insect_detail))


## 图鉴大图清不清楚（2026-11-12 用户嫌水黾 №048 的大图糊）：写实版水黾、一条鱼，再换可爱版看一只有可爱图的虫。
func _codex_shots() -> void:
	var catalog: Array = farm.state.progression.get("catalog", [])
	var pick := {}
	for id in farm.session.InsectLife.species().keys():
		var nm := str(farm.session.InsectLife.metadata(str(id)).get("name", ""))
		var cid := str(farm.session.InsectLife.metadata(str(id)).get("content_id", ""))
		if nm == "水黾": pick["real"] = str(id)
		if cid.begins_with("item:insect_v3_") and ResourceLoader.exists("res://assets/items/insect_v3_cute/" + cid.substr(5) + "_codex.png") and not pick.has("cute"): pick["cute"] = str(id)
	for key in pick:
		catalog.append({"id": pick[key], "name": str(farm.session.InsectLife.metadata(pick[key]).get("name", "")), "category": "insect", "count": 3, "best_size": 150})
	for key in ["real", "cute"]:
		if not pick.has(key): continue
		InsectLook.set_look("cute" if key == "cute" else "real")
		await _wait(0.2)
		farm.state.progression["catalog"] = catalog.duplicate()
		farm.show_menu("codex")
		farm._book_codex_kind("insect")
		farm._book_open_detail(pick[key])
		await _wait(1.0)
		shot("codex_" + key)
	InsectLook.set_look("real")


## 描边只描右键真能做的（2026-11-12 用户问花丛、石头被描白边）：采集点描野菜本身；没网时捕虫点不描、有网描那只虫；站在水边不描石头。
func _outline2_shots() -> void:
	var Map = farm.Map
	farm.key_help_until = 0.0
	farm.mouse_target = false
	farm.binds.last_device = "keyboard"
	var picked := ""
	for point in farm.state.get("forage_points", []):
		if point.get("available", false) and picked == "": picked = str(point.id)
	if picked != "":
		var at: Vector2 = Map.forage_spot(picked)
		_goto(Map.forage_area(picked), at + Vector2(0, -14))
		farm.player.facing = Vector2.DOWN
		await _wait(0.6)
		print("SHOT 采集点描的是 ", farm._outlined.name if farm._outlined != null else "无")
		shot("描边_采集点")
	var bug := ""
	for point in farm.state.get("capture_points", []):
		if point.get("available", false) and bug == "" and str(point.get("species", "")) != "": bug = str(point.id)
	if bug != "":
		var spot: Vector2 = Map.capture_spot(bug)
		_goto(Map.capture_area(bug), spot + Vector2(0, -14))
		farm.player.facing = Vector2.DOWN
		await _wait(0.6)
		print("SHOT 没网时捕虫点描的是 ", farm._outlined.name if farm._outlined != null else "无", " 原因 ", farm._capture_point(bug).get("blocked_reason", ""))
		shot("描边_捕虫点没网")
		var StartKit = load("res://tests/support/start_kit.gd")
		StartKit.give_old(farm.session)
		farm._sync_view(true)
		await _wait(0.6)
		print("SHOT 有网时捕虫点描的是 ", farm._outlined.name if farm._outlined != null else "无")
		shot("描边_捕虫点有网")


## 背包页（2026-11-12 用户：下面放快捷栏、能自由拖拽）：整页、拖动中、放下后；再拖到格子外面松手看东西回原处。
func _screen_point(c: Control) -> Vector2:
	return root.get_final_transform() * (c.get_global_transform_with_canvas() * (c.size / 2.0))


var _last_mouse := Vector2.ZERO
func _mouse(kind: String, at: Vector2) -> void:
	var e: InputEvent
	if kind == "move":
		e = InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.relative = at - _last_mouse  # 引擎按累计移动量判断开始拖动
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = kind == "down"
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if kind == "down" else 0
	e.position = at
	e.global_position = at
	_last_mouse = at
	root.push_input(e)
	await process_frame


func _drag(from: Control, to_point: Vector2, shot_name: String) -> void:
	var a := _screen_point(from)
	print("SHOT 拖起点 ", a, " 窗口 ", root.size, " 画面 ", root.get_visible_rect().size, " 指着 ", root.gui_get_hovered_control())
	await _mouse("down", a)
	for k in 12:
		await _mouse("move", a.lerp(to_point, (k + 1) / 12.0))
	await _wait(0.2)
	print("SHOT 拖动中 ", root.gui_is_dragging(), " 指着 ", root.gui_get_hovered_control())
	if shot_name != "": shot(shot_name)
	await _mouse("up", to_point)
	await _wait(0.4)


func _bag_shots() -> void:
	farm.key_help_until = 0.0
	farm.show_menu("bag")
	await _wait(1.0)
	shot("背包_快捷栏在下面")
	var slots: Array = farm.state.bag.slots
	var from := -1
	for i in range(12, slots.size()):
		if slots[i] != null and from < 0: from = i
	if from < 0:
		for i in 12:
			if slots[i] != null: from = i
	var target := 11
	var src = farm.modal.find_child("slot_%d" % from, true, false)
	var dst = farm.modal.find_child("slot_%d" % target, true, false)
	print("SHOT 从第 %d 格拖到第 %d 格 %s → %s" % [from, target, str(slots[from].id) if slots[from] != null else "空", str(slots[target].id) if slots[target] != null else "空"])
	if src != null and dst != null:
		await _drag(src, _screen_point(dst), "背包_拖动中")
		shot("背包_放下后")
		var after: Array = farm.state.bag.slots
		print("SHOT 放下后第 %d 格是 %s" % [target, str(after[target].id) if after[target] != null else "空"])
		var back = farm.modal.find_child("slot_%d" % target, true, false)
		await _drag(back, Vector2(40, 40), "")
		var again: Array = farm.state.bag.slots
		print("SHOT 拖到外面松手后第 %d 格还是 %s" % [target, str(again[target].id) if again[target] != null else "空"])


## 第五段录像（mode=record5，2026-11-12 主角动作按帧表）：走路、跑步按走过的路换帧；锄、斧、镐、水壶各挥两下，打中那帧出特效、轻轻一顿；再慢放一遍。
func _hold(code: int, seconds: float) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(seconds)
	var up := InputEventKey.new()
	up.keycode = code
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(0.2)


func _swing_with(tool_id: String, times: int) -> void:
	farm._hold_item(tool_id)
	farm._sync_held(true)
	await _wait(0.3)
	for i in times:
		farm.swing(farm.target_tile())
		await _wait(0.75 / Engine.time_scale)


func _record5() -> void:
	farm.key_help_until = 0.0
	farm.guide.enabled = false
	_goto("farm", farm.Map.SPAWN)
	await _wait(0.8)
	caption("跑步：按走过的路换帧")
	await _hold(KEY_D, 1.4)
	await _hold(KEY_A, 1.4)
	caption("走路（按住 Shift）：步子慢、帧也慢")
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.physical_keycode = KEY_SHIFT
	shift.pressed = true
	Input.parse_input_event(shift)
	await _hold(KEY_S, 1.2)
	var shift_up := shift.duplicate()
	shift_up.pressed = false
	Input.parse_input_event(shift_up)
	await _wait(0.3)
	for speed in [1.0, 0.35]:
		Engine.time_scale = speed
		for tool_id in ["hoe", "axe", "pickaxe", "watering_can"]:
			caption(("慢放 · " if speed < 1.0 else "") + {"hoe": "锄头：举起慢、最高点停一下、挥下快、打中顿一下，出土块", "axe": "斧头：打中出木屑", "pickaxe": "镐子：打中出火星", "watering_can": "水壶：浇下去出水花"}[tool_id])
			await _swing_with(tool_id, 2 if speed >= 1.0 else 1)
	Engine.time_scale = 1.0
	await _wait(0.5)


## 第六段录像（mode=record6，2026-11-12 工具手感）：镰刀割一片、按住连挥；锄、斧、镐空挥扣体力；升级锄头按住蓄力打一片。
func _field_spot() -> Vector2i:
	var Map = farm.Map
	var here: Vector2i = Vector2i((farm.Map.SPAWN / 16.0).floor())
	for r in range(2, 40):
		for y in range(here.y - r, here.y + r):
			for x in range(here.x - r, here.x + r):
				var ok := true
				for dy in range(1, 6):
					for dx in [-1, 0, 1]:
						var t := Vector2i(x + dx, y + dy)
						if not Map.cultivable(t, farm.cleared) or Map.reserved(t) or Map.obstacle_at(t, farm.cleared) != "": ok = false
				if ok and farm._walkable(Vector2(x * 16 + 8, y * 16 + 8)): return Vector2i(x, y)
	return here


## spot 左右挪几列，找面前 5 排都能耕、还没耕的站位（蓄力演示用）。
func _open_column(spot: Vector2i, skip: int) -> Vector2i:
	var Map = farm.Map
	var n := 0
	for off in [-4, 4, -8, 8, -12, 12]:
		var ok := true
		for dy in range(1, 6):
			for dx in [-1, 0, 1]:
				var t := spot + Vector2i(off + dx, dy)
				if not Map.cultivable(t, farm.cleared) or Map.reserved(t) or Map.obstacle_at(t, farm.cleared) != "" or farm.plots.has(Map.plot_id(t)): ok = false
		if ok:
			if n == skip: return spot + Vector2i(off, 0)
			n += 1
	return spot


## 在 spot 下面种几排熟了的小麦（录像用，改存档数据）。
func _ripe_wheat(spot: Vector2i, rows: Array) -> void:
	var wheat = farm.Config.item_id_by_name("小麦")
	var total := 0
	for st in farm.Config.crops()[wheat].stage_days: total += int(st)
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	for dy in rows:
		for dx in [-1, 0, 1]:
			doc.state.domains.game.farm.plots[farm.Map.plot_id(spot + Vector2i(dx, dy))] = {"tilled": true, "crop": wheat, "growth": total, "watered": true, "withered": false, "empty_nights": 0, "fertilizer": "none", "regrowing": false, "regrow_progress": 0}
	var candidate = farm.session._ledger()
	print("SHOT 种小麦 ", candidate.load_json(JSON.stringify(doc)).get("ok", false))
	farm.session.ledger = candidate
	farm.session._view_cache = {} if "_view_cache" in farm.session else null
	farm._sync_view(true)


func _record6() -> void:
	farm.key_help_until = 0.0
	farm.guide.enabled = false
	var spot := _field_spot()
	print("SHOT 站位 ", spot)
	_ripe_wheat(spot, [1, 2, 3, 4])
	_goto("farm", Vector2(spot) * 16.0 + Vector2(8, 8))
	farm.player.facing = Vector2.DOWN
	farm._hold_item("tool_05_1")
	farm._sync_held(true)
	await _wait(1.2)
	caption("镰刀：框出面前 3×2 一片，挥一下割掉这一片熟小麦（不耗体力）")
	await _hold(KEY_C, 0.15)
	await _wait(1.2)
	caption("按住用工具键：一下接一下地挥，往前走两步接着割")
	_goto("farm", Vector2(spot) * 16.0 + Vector2(8, 8) + Vector2(0, 32))
	farm.player.facing = Vector2.DOWN
	await _wait(0.3)
	await _hold(KEY_C, 1.8)
	await _wait(0.6)
	caption("空挥镰刀：前面没东西照样挥，不出草屑、不扣体力")
	farm.player.facing = Vector2.UP
	await _wait(0.3)
	await _hold(KEY_C, 0.15)
	await _wait(1.0)
	for tool_id in ["hoe", "axe", "pickaxe"]:
		caption({"hoe": "锄头", "axe": "斧头", "pickaxe": "镐子"}[tool_id] + "：前面没东西也能空挥，照样扣 2 体力，不出打中特效")
		farm._hold_item(tool_id)
		farm._sync_held(true)
		farm.player.facing = Vector2.UP
		await _wait(0.3)
		await _hold(KEY_C, 1.3)
	caption("升级过的锄头（这里设成银级）：按住蓄力，地上亮出要打的格子、脚下一圈走满升一档")
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.domains.game.production.tools["hoe"] = 3
	var candidate = farm.session._ledger()
	if candidate.load_json(JSON.stringify(doc)).get("ok", false): farm.session.ledger = candidate
	farm._sync_view(true)
	farm._hold_item("hoe")
	farm._sync_held(true)
	_goto("farm", Vector2(_open_column(spot, 0)) * 16.0 + Vector2(8, 8))
	farm.player.facing = Vector2.DOWN
	await _wait(0.5)
	await _hold(KEY_C, 2.0)
	await _wait(1.5)
	caption("再蓄满一次（3×3）")
	_goto("farm", Vector2(_open_column(spot, 0)) * 16.0 + Vector2(8, 8))
	farm.player.facing = Vector2.DOWN
	await _wait(0.4)
	await _hold(KEY_C, 2.4)
	await _wait(1.5)


## 开场那几页（2026-11-12 用户：开场界面出现了滚动条）：标题菜单、选存档、建人物，看有没有滚动条。
func _scrollbars_shown() -> Array:
	var out := []
	if not is_instance_valid(farm.modal): return out
	for sc in farm.modal.find_children("*", "ScrollContainer", true, false):
		var v: ScrollBar = sc.get_v_scroll_bar()
		if v.visible: out.append(str(sc.get_path()).get_file() + " 竖 内容%.0f/框%.0f" % [v.max_value, sc.size.y])
		var h: ScrollBar = sc.get_h_scroll_bar()
		if h.visible: out.append(str(sc.get_path()).get_file() + " 横 内容%.0f/框%.0f" % [h.max_value, sc.size.x])
	return out


func _start_shots() -> void:
	# 造 7 个存档（用户的情形：存档多了以后那页出滚动条）
	for i in 7: farm.session.save_game(farm.save_root + "farm_%d.json" % (i + 1))
	farm.started = false
	for page in ["show_start_menu", "show_load_menu", "show_create_character"]:
		farm.call(page)
		if is_instance_valid(farm.title_view): farm.title_view.skip_intro()
		await _wait(0.8)
		print("SHOT 滚动条 ", page, " ", _scrollbars_shown())
		shot("开场_" + page)


## 第七段录像（mode=record7，2026-11-12 标题画面第一步）：开机小动画（第一次那版）、点萤火虫、金色的虫、发呆流星、四季。
func _record7() -> void:
	farm._close_modal()
	farm.started = false
	farm.show_start_menu()
	var tv = farm.title_view
	tv.set_season("summer")
	caption("进标题：黑里亮起一只萤火虫，镜头从高处的天空往下移到村子（各层视差），标题字亮起、菜单淡入")
	await _wait(10.6)
	caption("夏夜：萤火虫、窗灯一明一暗、青蛙眨眼；点一只萤火虫它亮一下飞走，点青蛙它跳进水里")
	var b = tv.bugs.filter(func(x): return not x.get("temp", false))[0]
	tv.click(b.p)
	await _wait(1.2)
	tv.click(tv._frog_at())
	tv.critters.beetle.x = 0.0
	await _wait(3.0)
	caption("很少见：金色的虫飞过，点到绕标题一圈洒金光")
	tv.force_golden()
	await _wait(2.5)
	tv.click(tv.golden.p)
	await _wait(2.4)
	for sea in ["spring", "autumn", "winter"]:
		caption({"spring": "春：落樱、零星萤火虫、远处飞过的鸟", "autumn": "秋：稻穗金黄、红叶黄叶飘落、红蜻蜓在河上空", "winter": "冬：下雪、雪石上的麻雀、灯笼暖光"}[sea])
		tv.set_season(sea)
		tv.critters.birds.x = 0.0
		tv.critters.beetle.x = 0.2
		await _wait(4.5)
	caption("停着两分钟没人碰：天上划过一颗流星（冬天是一阵大雪）")
	tv.set_season("summer")
	tv.idle = tv.IDLE_STAR
	await _wait(2.0)


## 第八段录像（mode=record8，2026-11-12 走跑两腿交替新图）：跑步、走路各朝下、上、左、右走一段，带声音；
## 每到着地帧（第 0、4 帧）打一行“SHOT 着地 帧号”，和音轨里脚步声的时刻对照。
var _foot_last := -1
func _watch_feet() -> void:
	if not farm.player.moving:
		_foot_last = -1
		return
	var sheet: String = farm.player.sheet_now()
	var f: int = farm.player.walk_frame(sheet)
	if f != _foot_last and f in farm.player.foot_frames(sheet): print("SHOT 着地 ", frames, " ", sheet, " ", f)
	_foot_last = f


func _record8() -> void:
	farm.key_help_until = 0.0
	farm.guide.enabled = false
	_goto("farm", farm.Map.SPAWN + Vector2(0, 40))
	process_frame.connect(_watch_feet)
	await _wait(0.8)
	for walking in [false, true]:
		for dir in [[KEY_S, "朝下"], [KEY_D, "朝右"], [KEY_W, "朝上"], [KEY_A, "朝左"]]:
			caption(("走路（按住 Shift）" if walking else "跑步") + "：" + str(dir[1]))
			if walking:
				var sh := InputEventKey.new()
				sh.keycode = KEY_SHIFT
				sh.physical_keycode = KEY_SHIFT
				sh.pressed = true
				Input.parse_input_event(sh)
			await _hold(dir[0], 1.6)
			if walking:
				var up := InputEventKey.new()
				up.keycode = KEY_SHIFT
				up.physical_keycode = KEY_SHIFT
				up.pressed = false
				Input.parse_input_event(up)
			await _wait(0.3)


## 第九段录像（mode=record9，2026-11-12）：开场片尾标题卡（farm.play_title_card），停满 7 秒后淡回游戏。
func _record9() -> void:
	farm.key_help_until = 0.0
	var back := [false]
	caption("开场演完：会动的分层标题画面当片尾标题卡，《流萤村物语》亮起，停约 7 秒，没有菜单按钮")
	farm.play_title_card(func(): back[0] = true, 7.0)
	while not back[0]: await process_frame
	caption("淡回游戏（主线会话接着淡入第 1 天早上）")
	await _wait(1.5)


## 《流萤手记》扉页和“爷爷的笔记”页（2026-11-12）。
func _journal_shots() -> void:
	farm.key_help_until = 0.0
	farm.open_journal_intro(func(): print("SHOT 扉页看完"))
	await _wait(1.0)
	shot("手记_扉页")
	farm._journal_intro_close()
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	var ms: Dictionary = doc.state.domains.game.get("main_story", {})
	var read: Dictionary = ms.get("lore", {})
	for id in ["note.grandpa_1", "note.grandpa_2", "note.grandma_1"]: read[id] = 1
	ms["lore"] = read
	doc.state.domains.game["main_story"] = ms
	var candidate = farm.session._ledger()
	if candidate.load_json(JSON.stringify(doc)).get("ok", false): farm.session.ledger = candidate
	farm._sync_view(true)
	farm.show_menu("grandpa")
	await _wait(1.0)
	shot("手记_爷爷的笔记")


## 第十段录像（mode=record10，2026-11-12 标题书签）：进场 → 鼠标停在三张书签上 → 点齿轮打开设置、合上回标题 → 语言换成英文再换回中文。
func _hover_ctrl(c: Control, seconds: float) -> void:
	var p := _screen_point(c)
	for k in 6:
		var e := InputEventMouseMotion.new()
		e.position = _last_mouse.lerp(p, (k + 1) / 6.0)
		e.global_position = e.position
		e.relative = e.position - _last_mouse
		root.push_input(e)
		await process_frame
	_last_mouse = p
	await _wait(seconds)


func _click_ctrl(c: Control) -> void:
	await _hover_ctrl(c, 0.3)
	var p := _screen_point(c)
	await _mouse("down", p)
	await _mouse("up", p)


func _record10() -> void:
	# 先存一个档，标题上才有“续写物语”
	farm.session.save_game(farm.save_root + "farm_1.json")
	farm._close_modal()
	farm.started = false
	farm.show_start_menu()
	farm.title_view.set_season("summer")
	caption("进标题：镜头从天空往下移，书签浮在风景上（没有底板）")
	await _wait(10.6)
	for id in ["title_load", "title_new", "title_quit"]:
		var mark = farm.modal.find_child(id, true, false)
		if mark != null:
			caption("鼠标停在书签上：抽出一截、边缘泛萤火虫微光")
			await _hover_ctrl(mark, 1.4)
	caption("右上角齿轮：系统设置")
	await _click_ctrl(farm.modal.find_child("title_settings", true, false))
	await _wait(2.0)
	farm._cancel_modal()
	await _wait(1.0)
	caption("右上角文字图标：语言选择（没有的语言标待定），换成 English")
	await _click_ctrl(farm.modal.find_child("title_language", true, false))
	await _wait(1.2)
	var en = farm.modal.find_child("lang_en", true, false)
	if en != null: await _click_ctrl(en)
	if farm.Loc.language != "en": farm._title_pick_language("en")
	await _wait(2.0)
	caption("再换回简体中文")
	await _click_ctrl(farm.modal.find_child("title_language", true, false))
	await _wait(0.8)
	var zh = farm.modal.find_child("lang_zh", true, false)
	if zh != null: await _click_ctrl(zh)
	if farm.Loc.language != "zh": farm._title_pick_language("zh")
	await _wait(1.5)


## 第十一段录像（mode=record11，2026-11-12 标题按钮甲乙两种、会动的东西）：甲（纸灯笼）四季各几秒、鼠标停在灯笼上；乙（浮字）夏、春各几秒。
## 同时截甲乙对比图（夜、傍晚各一张）。
func _title_with(look: String, sea: String) -> void:
	if is_instance_valid(farm.title_view): farm.title_view.set_season(sea)
	farm.show_start_menu()
	farm.title_view.set_season(sea)
	farm.show_start_menu()  # 灯笼点不点灯看季节，换季节后重摆一次
	farm.title_view.skip_intro()
	farm.title_view.critters.beetle.x = 0.1
	farm.title_view.critters.birds.x = 0.0


func _record11() -> void:
	farm.session.save_game(farm.save_root + "farm_1.json")
	farm._close_modal()
	farm.started = false
	farm.show_start_menu()
	await _wait(0.3)
	var names := {"summer": "夏夜", "spring": "春傍晚", "autumn": "秋夕阳", "winter": "冬黄昏后"}
	var sounds := {"summer": "纺织娘、蟋蟀、远处蛙声", "spring": "蛙声、零星蝼蛄", "autumn": "铃虫、松虫", "winter": "几乎安静"}
	for look in ["text"]:  # 2026-11-13 只留浮字
		for sea in ["spring", "summer", "autumn", "winter"]:
			caption(("甲 · 纸灯笼" if look == "lantern" else "乙 · 浮字") + " · " + names[sea] + "（虫鸣：" + sounds[sea] + "）")
			await _title_with(look, sea)
			await _wait(0.5)
			await _hover_ctrl(farm.modal.find_child("title_new", true, false), 2.2)
			shot(("甲_纸灯笼_" if look == "lantern" else "乙_浮字_") + sea)
			await _hover_ctrl(farm.modal.find_child("title_load", true, false), 1.0)


## 第十二段录像（mode=record12，2026-11-12 读档、选人物、创建人物三页）：标题点“续写物语”进读档页，点另一张存档卡，
## 再点“＋”新的物语进选人物，点女主角、下一步，起名字和农场名（木牌跟着变），勾“跳过开场动画”，退一页再进，最后点开始。
func _type_into(edit: LineEdit, text: String) -> void:
	await _click_ctrl(edit)
	for ch in text:
		edit.insert_text_at_caret(ch)
		edit.text_changed.emit(edit.text)  # 真打字时引擎会发，这里补发（木牌跟着变）
		await _wait(0.18)


func _record12() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	farm.session.save_game(farm.save_root + "farm_1.json")
	print("SHOT 第二份 ", farm.start_new_game("", {"name": "小满", "gender": "female", "farm": "小溪农场"}).get("ok", false))
	farm.session.save_game(farm.save_root + "farm_2.json")
	farm._close_modal()
	farm.started = false
	farm.settings.set_value("skip_opening", false)
	farm._save_page = 0
	await _title_with("text", "spring")
	await _wait(1.5)
	caption("标题：点“续写物语”")
	await _click_ctrl(farm.modal.find_child("title_load", true, false))
	await _wait(1.2)
	shot("读档页")
	caption("读取存档：左边存档卡，右边选中那份的详情")
	var cards: Node = farm.modal.find_child("save_cards", true, false)
	await _hover_ctrl(cards.get_child(1), 0.8)
	await _click_ctrl(cards.get_child(1))
	await _wait(1.0)
	shot("读档页_选第二份")
	await _hover_ctrl(farm.modal.find_child("save_delete", true, false), 0.8)
	await _hover_ctrl(farm.modal.find_child("save_continue", true, false), 1.0)
	caption("最后一张“＋”是新的物语")
	await _click_ctrl(farm.modal.find_child("save_new", true, false))
	await _wait(1.2)
	shot("选人物")
	caption("选人物：选中的原地走、脚下亮一圈")
	await _click_ctrl(farm.modal.find_child("gender_female", true, false))
	await _wait(1.5)
	shot("选人物_女")
	await _click_ctrl(farm.modal.find_child("hero_next", true, false))
	await _wait(1.0)
	caption("创建人物：起名字、农场名（木牌跟着变）")
	shot("创建人物")
	await _type_into(farm.create_name_edit, "小满")
	await _type_into(farm.create_farm_edit, "萤火农场")
	await _wait(0.5)
	caption("勾上“跳过开场动画”（记住上次的选择，设置里也能改）")
	await _click_ctrl(farm.modal.find_child("create_skip_opening", true, false))
	await _wait(0.8)
	shot("创建人物_填好")
	caption("返回一页、再翻回来")
	await _click_ctrl(farm.modal.find_child("book_back", true, false))
	await _wait(1.0)
	await _click_ctrl(farm.modal.find_child("hero_next", true, false))
	await _wait(1.0)
	await _type_into(farm.create_name_edit, "小满")
	caption("点开始：跳过开场动画，直接进游戏")
	await _click_ctrl(farm.modal.find_child("create_start", true, false))
	await _wait(4.0)
	shot("进游戏")


## 第十三段录像（mode=record13，2026-11-13 进场 49e3564fd 那版加四季）：四季各从开机放到标题停好——黑底亮点从上往下掉、镜头从天空移到村子，
## 亮点到村子上空变成这一季的东西（春花瓣、夏萤火虫、秋枫叶、冬雪花），一群飞上去聚成标题字，菜单淡入；停好后鼠标在第一个按钮上停一下。
## 每季截三张（亮点往下掉、聚字途中、停好）。录的时候带 --fixed-fps 30（_wait 按每秒 30 帧算）。
func _record13() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	farm.session.save_game(farm.save_root + "farm_1.json")
	farm._close_modal()
	farm.started = false
	var names := {"spring": "春 · 樱花瓣聚字", "summer": "夏 · 萤火虫聚字", "autumn": "秋 · 枫叶聚字", "winter": "冬 · 雪花聚字"}
	for sea in ["spring", "summer", "autumn", "winter"]:
		farm._close_modal()
		farm._title_backdrop(false)
		await _wait(0.1)
		farm._title_backdrop(true)
		farm.title_view.set_season(sea)
		farm.show_start_menu()
		caption("开机进场 · " + names[sea])
		await _wait(3.0)
		shot("进场_镜头下移_" + sea)
		await _wait(3.6)
		shot("进场_聚字_" + sea)
		await _wait(4.0)
		shot("进场_停好_" + sea)
		await _hover_ctrl(farm.modal.find_child("title_new", true, false), 2.0)
