extends SceneTree
## 开档到第一周走查改的地方（2026-11-16 第二轮，清单 docs/gameplay/首周走查_20261116.md）：
## 屋里的提示句不带农场同坐标的障碍；面前有空椅凳时提示“坐下”、坐下头两次说怎么起身、坐着不画目标格框；
## 举着能送的东西指着村民时光标是礼物；同一刻记下几条想做的事都念出来；每日结算窗口高一些；只读窗口的“继续”写互动键；
## 好感掉了也写；到了现场的钓鱼、捉虫便签不排队；浇过第一遍水才想起做木箱；标题卡放着时切回窗口不恢复；
## 缩放时右上角带百分比的一排亮出来；工具在快捷栏旁只写名字。
const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")
const Names = preload("res://runtime/item_names.gd")
const Guide = preload("res://ui/clear_farm/guide.gd")
const JournalNotes = preload("res://ui/clear_farm/journal_notes.gd")
const OutlineRing = preload("res://ui/components/outline_ring.gd")

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/first_week_walk_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	_stock()
	test_indoor_cue()
	test_seat_cue()
	test_gift_cursor()
	test_notes_and_windows()
	test_guide_rules()
	test_zoom_and_focus()
	test_insect_path()
	test_one_extra()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm first week walk: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _stock() -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	var slots: Array = doc.state.slots.filter(func(slot): return slot != null)
	slots.append({"id": str(Names.id("芜菁")), "quantity": 3, "quality": 0})
	doc.state.slots = slots
	var candidate = s._ledger()
	candidate.load_json(JSON.stringify(doc))
	s.ledger = candidate
	farm._sync_view(true)


func _goto(area: String, pos: Vector2) -> void:
	farm._close_modal()
	farm.session._area = area
	farm.session.set_player_position(pos)
	farm._apply_area()
	farm.player.position = pos
	farm.mouse_target = false
	farm._sync_view(true)
	farm._update_npcs()


## 屋里：面前那一格在农场上同坐标处有杂物时，提示句不带它
func test_indoor_cue() -> void:
	# 找一个农场上有障碍的格子：站到别的图同坐标的下面一格、面朝上
	var found := Vector2i(-1, -1)
	for y in range(2, 40):
		for x in range(2, 60):
			if found.x < 0 and not str(Map.obstacle_at(Vector2i(x, y), farm.cleared)).is_empty(): found = Vector2i(x, y)
	check(found.x >= 0, "农场上找得到一格开局杂物")
	if found.x < 0: return
	farm.session._area = "room_grocery"
	farm._apply_area()
	farm.player.position = Map.tile_center(found + Vector2i(0, 1))
	farm.player.facing = Vector2.UP
	farm.mouse_target = false
	farm._hold_item("hoe")
	farm._sync_held(true)
	check(farm.target_tile() == found, "面前那一格和农场上的障碍同坐标（%s / %s）" % [str(farm.target_tile()), str(found)])
	var cue: Dictionary = farm._world_cue()
	check(cue.obstacle.is_empty() and cue.plot.is_empty() and not str(cue.text).contains("0/"), "屋里的提示句不带农场的障碍：%s" % str(cue.text))
	farm.session._area = World.FARM
	farm._apply_area()
	farm.player.position = Map.tile_center(found + Vector2i(0, 1))
	farm.player.facing = Vector2.UP
	check(not farm._world_cue().obstacle.is_empty(), "农场上对着同一格照旧提示障碍")


func test_seat_cue() -> void:
	var seats: Array = farm.session.seats("shop_street").filter(func(s): return str(s.get("pose", "")) != "lie")
	check(not seats.is_empty(), "商店街有长椅")
	if seats.is_empty(): return
	var seat: Dictionary = seats[0]
	var cells: Rect2i = seat.cells
	var done := false
	for step in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
		if done: continue
		var stand: Vector2 = Map.tile_center(cells.position + step)
		_goto("shop_street", stand)
		if not farm.session.player_position.is_equal_approx(stand): continue
		farm.player.facing = Vector2(-step)
		farm._hold_item("hoe")
		farm._sync_held(true)
		if farm._seat_target().is_empty(): continue
		done = true
		var act: Dictionary = farm._world_act()
		check(str(act.get("id", "")) == "sit" and str(act.text).contains("坐下"), "面前有空长椅：提示坐下（%s）" % str(act))
		farm.message = ""
		farm.context_action()
		check(str(farm.player.seat_pose) != "" or not farm._player_chair.is_empty(), "按互动键坐下了")
		check(str(farm.message).contains("方向键"), "坐下头两次说怎么起身：%s" % str(farm.message))
		check(farm._world_act().get("id", "") != "sit", "坐着时不再提示坐下")
		farm._update_aim_target()
		check(not farm.aim_target.visible, "坐着时不画工具的目标格框")
		farm._stand_up()
	check(done, "走得到长椅旁边、面朝它")


func test_gift_cursor() -> void:
	farm.session.advance_time(240.0, false)
	farm._sync_view(true)
	farm._update_npcs()
	var who := ""
	for c in farm.characters:
		if who == "" and c.available and not c.get("walking", false): who = str(c.id)
	check(who != "", "上午 10 点有醒着的村民")
	if who == "": return
	var c: Dictionary = farm._character(who)
	var here := Vector2(c.position[0], c.position[1])
	_goto(str(c.area), here + Vector2(0, 12))
	var turnip := str(Names.id("芜菁"))
	farm._hold_item(turnip)
	farm._sync_held(true)
	check(str(farm._hover_at(here + Vector2(0, -12)).get("kind", "")) == "gift", "举着能送的东西指着村民：光标是礼物")
	check(not farm._cursor_image("gift", 32).is_empty(), "礼物光标拼得出来")
	farm._hold_item("hoe")
	farm._sync_held(true)
	check(str(farm._hover_at(here + Vector2(0, -12)).get("kind", "")) == "talk", "拿着工具指着村民：光标是说话")
	# 描边能换颜色
	var probe := Sprite2D.new()
	probe.texture = PlaceholderTexture2D.new()
	root.add_child(probe)
	OutlineRing.attach(probe, 1.0)
	OutlineRing.tint(probe, Color(1.0, 0.66, 0.76, 0.98))
	var ring = probe.get_node_or_null(OutlineRing.NODE_NAME)
	check(ring != null and ring.fill.is_equal_approx(Color(1.0, 0.66, 0.76, 0.98)), "描边能换成粉色")
	probe.queue_free()


func test_notes_and_windows() -> void:
	_goto(World.FARM, farm.player.position)
	# 同一刻记下两条想做的事：两条都念
	farm.message = ""
	farm._notes_write([["todo", "net"], ["todo", "rod"]])
	check(str(farm.message).contains(JournalNotes.todo_text("net")) and str(farm.message).contains(JournalNotes.todo_text("rod")), "同一刻记下两条都念出来：%s" % str(farm.message))
	# 每日结算窗口高一些
	farm._new_modal("结算", "", "day_report", farm._close_modal)
	check(farm.modal_panel.size.y >= 330.0 and farm.modal_panel.position.y <= 26.0, "每日结算窗口高一些：%s" % str(farm.modal_panel.size))
	var leave = farm.modal.find_child("ModalLeave", true, false)
	check(leave != null and str(leave.text).ends_with(farm.binds.key_only("interact")), "只读窗口的“继续”写互动键：%s" % (str(leave.text) if leave != null else ""))
	farm._close_modal()
	farm._new_modal("出货", "", "shipping", farm._close_modal)
	leave = farm.modal.find_child("ModalLeave", true, false)
	check(leave != null and str(leave.text).ends_with(farm.binds.key_only("menu")), "别的窗口的“取消 / 返回”照旧写手账键")
	farm._close_modal()
	# 旧记窗口没有说明时不空一行
	farm._new_modal("旧记", "", "grandparents", farm._close_modal)
	check(not farm.modal_text.visible, "旧记窗口没有说明就不占一行")
	farm._close_modal()
	# 好感掉了也写
	var who: String = str(farm.characters[0].id)
	farm._show_dialogue(who, {"text": "……", "gain": -20})
	check(farm.modal_body.get_children().any(func(n): return n is Label and str(n.text) == "好感 -20"), "好感掉了也写")
	farm._close_modal()
	farm._show_dialogue(who, {"text": "……", "gain": 20})
	check(farm.modal_body.get_children().any(func(n): return n is Label and str(n.text) == "好感 +20"), "好感涨了照旧写")
	farm._close_modal()


func test_guide_rules() -> void:
	# 到了现场的钓鱼、捉虫便签不排队
	var guide = Guide.new()
	guide.enabled = true
	guide.last_shown = 100.0
	guide.remaining = 5.0
	guide.current = "week_journal"
	var spot := ""
	for id in Map.CAPTURE_SPOTS:
		if spot == "" and farm._capture_point(id).get("available", false): spot = id
	if spot == "": print("今天哪张图上都没有能捉的虫，捉虫便签这一小段跳过")  # 虫点每天随机
	if spot != "":
		var doc = JSON.parse_string(farm.session.ledger.to_json())
		var slots: Array = doc.state.slots.filter(func(slot): return slot != null)
		if not slots.any(func(slot): return str(slot.id) == "net"): slots.append({"id": "net", "quantity": 1, "quality": 0})
		doc.state.slots = slots
		var candidate = farm.session._ledger()
		candidate.load_json(JSON.stringify(doc))
		farm.session.ledger = candidate
		_goto(str(Map.capture_area(spot)), Map.capture_spot(spot) + farm._roam_offset(spot) + Vector2(0, 10))
		if str(farm._nearby_capture()) != "":
			check(guide.tick(farm, 101.0) == "week_insects", "别的便签还挂着，走到虫旁边立刻出捉虫便签")
			guide.seen["week_insects"] = true
			check(guide.tick(farm, 101.0) == "", "看过了就照常排队")
	# 钓鱼便签没看过：抛竿等咬钩时便签不收（人一到水边就抛竿，便签要在这时贴出）；看过以后钓鱼时照旧收
	var keep_bobber = farm.bobber
	var keep_seen = farm.guide.seen.duplicate()
	var keep_enabled = farm.guide.enabled
	farm.guide.enabled = true
	farm.bobber = Node2D.new()
	farm.guide.seen.erase("week_fishing")
	check(not farm._tips_held(), "钓鱼便签没看过：等咬钩时便签不收")
	farm.guide.seen["week_fishing"] = true
	check(farm._tips_held(), "钓鱼便签看过了：钓鱼时便签收着")
	farm.bobber.free()
	farm.bobber = keep_bobber
	farm.guide.seen = keep_seen
	farm.guide.enabled = keep_enabled
	# 手记便签出了门再提
	var day3 := Guide.new()
	check(day3._due(farm, "week_journal", 3), "第 3 天在外面：手记便签到期")
	farm.session._area = "home"
	farm._apply_area()
	check(not day3._due(farm, "week_journal", 3), "第 3 天还在家里：手记便签先不出")
	# 浇过第一遍水才想起做木箱
	var notes = JournalNotes.new()
	notes.notes["till"] = true
	var plots_before = farm.plots
	farm.plots = {"a": {"watered": false}}
	check(not notes._ready(farm, "craft_box", 1), "只锄了地：还不提做木箱")
	farm.plots = {"a": {"watered": true}}
	check(notes._ready(farm, "craft_box", 1), "浇过水：想起做木箱")
	farm.plots = plots_before


func test_zoom_and_focus() -> void:
	_goto(World.FARM, farm.player.position)
	farm._tools_hover_until = -1.0
	farm._set_zoom(farm.view_zoom + farm.ZOOM_STEP)
	check(farm._tools_shown(), "缩放时右上角带百分比的一排亮出来")
	farm._set_zoom(farm.DEFAULT_ZOOM)
	# 标题卡放着时切回窗口不恢复
	farm._title_card_on = true
	farm.focused = false
	farm._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not farm.focused, "标题卡放着时切回窗口：游戏照旧停着")
	farm._title_card_on = false
	farm._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(farm.focused, "平时切回窗口照常恢复")
	# 醒来时按键说明条重新算
	farm.key_help_until = -1.0
	farm._title_card_on = true
	farm._wake_at_home()
	check(farm.key_help_until > farm.elapsed and not farm._title_card_on, "第 1 天醒来：按键说明条从这时重新算")


## 捉虫到练习赛一路的引导（2026-11-16 主管定）：一步一句，做到了就消失、记进存档，只出一次。
func test_insect_path() -> void:
	_goto("home", Vector2(72, 72))
	var keep_state: Dictionary = farm.state.duplicate()
	var keep_seen: Dictionary = farm.guide.seen.duplicate()
	var keep_enabled: bool = farm.guide.enabled
	farm.guide.enabled = true
	for id in farm.INSECT_PATH: farm.guide.seen.erase(id)
	var box := {"id": "home:1,1", "area": "home", "insect_ids": []}
	farm.state["insect_boxes"] = [box]
	farm.state["insect_bag"] = {"ids": [], "slots": 3}
	farm.state["insect_cage"] = {}
	check(farm._insect_path_step() == "", "还没有捕虫笼（老存档、没领套件）：不出")
	farm.state["insect_cage"] = {"count": 0, "porch": 0, "name": "小捕虫笼"}
	check(farm._insect_path_step() == "", "笼里没虫：不出")
	farm.state["insect_cage"] = {"count": 2, "porch": 0, "name": "小捕虫笼"}
	check(farm._insect_path_step() == "path_cage", "笼里有虫、人在放着虫箱的屋里：说走到虫箱前打开")
	farm._insect_path_tick()
	check(is_instance_valid(farm.path_panel) and farm.path_panel.visible and str(farm.path_label.text).contains("虫箱"), "提示条贴出来了：%s" % (str(farm.path_label.text) if farm.path_label != null else ""))
	check(farm.path_layer.layer > 50, "提示条在虫箱那一层（50）上面")
	farm.session._area = World.FARM
	farm._apply_area()
	check(farm._insect_path_step() == "", "在外面不说（捉到虫时提示栏已经说过回家放进去）")
	farm._insect_path_tick()
	check(not farm.path_panel.visible, "走开了提示条收起")
	farm.session._area = "home"
	farm._apply_area()
	# 窗口开着先收着
	farm._new_modal("给虫子取名字", "", "insect_rename", farm._close_modal)
	check(farm._insect_path_step() == "", "取名窗口开着：先收着")
	farm._close_modal()
	# 放进虫箱：第 1 步做到了
	box["insect_ids"] = ["bug:a"]
	farm.state["insect_cage"] = {"count": 0, "porch": 0, "name": "小捕虫笼"}
	check(farm._insect_path_step() == "" and farm.guide.seen.has("path_cage"), "虫放进虫箱：第 1 步记成看过")
	# 第 2 步只在虫箱打开时说；第 3、4 步只在详情开着时说
	var fake_box := Control.new()
	root.add_child(fake_box)
	farm.insect_box_view = fake_box
	check(farm._insect_path_step() == "path_detail", "虫箱开着：说点一只虫看详情")
	var fake_detail := Control.new()
	root.add_child(fake_detail)
	farm.insect_detail = fake_detail
	check(farm._insect_path_step() == "path_bag" and farm.guide.seen.has("path_detail"), "详情开了：第 2 步做到了，说放进虫包")
	farm.state["insect_bag"] = {"ids": ["bug:a"], "slots": 3}
	check(farm._insect_path_step() == "path_practice" and farm.guide.seen.has("path_bag"), "放进虫包：说点练习赛")
	farm.match_active = true
	check(farm._insect_path_step() == "" and farm.guide.seen.has("path_practice"), "开打：最后一步做到了")
	farm.match_active = false
	check(farm._insect_path_step() == "", "四步都做过：再也不出")
	check(farm._guide_pending.any(func(m): return str(m[1]) == "path_practice"), "做到的步骤记进存档（便签记录）")
	farm.insect_detail = null
	farm.insect_box_view = null
	fake_detail.free()
	fake_box.free()
	farm._insect_path_tick()
	check(not farm.path_panel.visible, "都做完了提示条收起")
	for id in farm.INSECT_PATH: check(Guide.ids().has(id) and Loc_has("guide." + id), "%s 登记在便签表、有文字（设置里能回看）" % id)
	farm.state = keep_state
	farm.guide.seen = keep_seen
	farm.guide.enabled = keep_enabled


func Loc_has(key: String) -> bool:
	return preload("res://runtime/localization.gd").has(key)


## 对话下面最多挂一条附加提示，按“心愿 > 想换虫 > 听说哪有虫 > 交往”挑上次没挂过的，其余下次说。
func test_one_extra() -> void:
	var who: String = str(farm.characters[0].id)
	farm._extra_last.erase(who)
	var result := {"text": "……", "gain": 0, "insect_hint": "听说夜里林子里能见到锹形虫。", "trade_offer": {"text": "我眼馋想要一只椿象，拿蚰蜒跟你换，怎么样？", "want": "椿象", "want_name": "椿象", "give": "蚰蜒", "give_name": "蚰蜒"}}
	var has_wish: bool = not farm._open_wish(who).is_empty()
	var first: String = farm._dialogue_extra_pick(who, result)
	check(first == ("wish" if has_wish else "trade"), "第一次挂优先的那一条：%s" % first)
	var second: String = farm._dialogue_extra_pick(who, result)
	check(second != first, "下一次换一条：%s → %s" % [first, second])
	farm._extra_last.erase(who)
	farm._show_dialogue(who, result, true)
	var texts: Array = farm.modal_body.get_children().filter(func(n): return n is Label).map(func(n): return str(n.text))
	var extras := 0
	for t in texts:
		if t.contains("听说") or t.contains("想要一只") or t.contains("心心愿："): extras += 1
	check(extras == 1, "对话下面只挂一条附加提示：%s" % str(texts))
	farm._close_modal()
