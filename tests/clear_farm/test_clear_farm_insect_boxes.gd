extends "res://tests/clear_farm/test_clear_farm_insect_storage.gd"
## 虫箱和捕虫笼（2026-11-12，docs/gameplay/虫箱.md）：没网、在斗虫用品店拿到网的那次发捉虫套件（小捕虫笼 8 只、家里一个旧虫箱）；
## 之后新来的虫一律先进笼子，回家站在箱子跟前一只只放进去或“全放进来”（先挑住对的箱子）；住在箱里才能喂，要站在这一组箱子跟前，
## 住对箱子喂食好感 ×1.5；笼子满了又来一只照样放进去、标记超出，放走一只之前捉不了新虫；读档核对每只活动的虫正好住在一个箱子里。
## 手上本来有网的（老开局、测试补回网的）照旧老虫箱，原来的测试不受影响。
const Boxes = preload("res://runtime/insect_boxes.gd")
const OLD_BOX := Vector2(184, 200)


func strip_net(s) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	fixture_slots(s, doc.state.slots.filter(func(slot): return str(slot.id) != "net"))


func caged(s) -> Dictionary:
	return s._snapshot().get("insect_storage", {})


func kit_session():
	var s = new_session()
	strip_net(s)
	home(s); run(s, "sleep")
	at_site(s, "ahu_insect_shop")
	s.advance_time(300.0, false)
	var gift = run(s, "npc_gift", {"gift_id": "ahu_welcome"})
	check(gift.get("result", {}).get("gift", {}).get("insect_kit", false), "the welcome gift hands over the catching kit")
	return s


func test_kit_and_boxes() -> void:
	var s = kit_session()
	var snap: Dictionary = s._snapshot()
	var bug_id := ""
	for id in caged(s): bug_id = str(id)
	check(snap.insect_cage == {"kind": "small"} and snap.insect_boxes.has("home:11,11") and caged(s).size() == 1 and not snap.insects.bugs.has(bug_id), "kit: a small cage, an old box at home, and the ladybug waits in the cage")
	var view: Dictionary = s.view()
	check(view.get("insect_cage", {}).get("capacity", 0) == 8 and view.get("insect_boxes", []).size() == 1, "the view lists the cage (8) and the box")
	reject(s, "insect_move", {"insect_id": bug_id, "box_id": "home:11,11"}, "far from home the box can't be reached")
	goto(s, "home", OLD_BOX)
	run(s, "insect_move", {"insect_id": bug_id, "box_id": "home:11,11"})
	snap = s._snapshot()
	check(snap.insects.bugs.has(bug_id) and bug_id in snap.insect_boxes["home:11,11"].ids and caged(s).is_empty(), "standing at the box, the ladybug moves in")
	var row = s.view().insects.filter(func(b): return str(b.id) == bug_id)
	check(row.size() == 1 and str(row[0].get("box_id", "")) == "home:11,11" and row[0].get("box_fit", true) == false, "the view says where it lives and that the old box suits nobody")
	# 住对箱子好感 ×1.5：瓢虫是坚壳类，朽木箱住对。
	var food := ""
	var bug_now: Dictionary = s._snapshot().insects.bugs[bug_id]
	for item in ["insect_meat", "insect_jelly", "insect_honey", "leaf_feed", "turnip", "potato", "apple", "strawberry"]:
		var profile: Dictionary = s.Config.feed_profile(item, 0)
		if profile.is_empty(): continue
		var preview: Dictionary = s.InsectLife.feed_preview(bug_now, profile)
		if preview.get("likes", false) and float(preview.get("affection", 0)) >= 2.0: food = item; break
	check(food != "", "found a food the ladybug likes: " + food)
	fixture_resources(s, 500, [{"id": food, "quantity": 5, "quality": 0}])
	var before := int(s._snapshot().insects.bugs[bug_id].affection)
	run(s, "feed", {"insect_id": bug_id, "item_id": food, "quality": 0})
	var plain := int(s._snapshot().insects.bugs[bug_id].affection) - before
	patch_game(s, func(game): game.insect_boxes["home:k"] = {"kind": "kuchiki", "tier": "m", "area": "home", "pos": [OLD_BOX.x, OLD_BOX.y - 16.0], "ids": []})
	run(s, "insect_move", {"insect_id": bug_id, "box_id": "home:k"})
	home(s); run(s, "sleep"); goto(s, "home", OLD_BOX)
	before = int(s._snapshot().insects.bugs[bug_id].affection)
	run(s, "feed", {"insect_id": bug_id, "item_id": food, "quality": 0})
	var fitted := int(s._snapshot().insects.bugs[bug_id].affection) - before
	check(plain > 0 and fitted >= int(floor(plain * Boxes.FIT_AFFECTION)), "living in a fitting box, feeding gives ×1.5 affection (%d → %d)" % [plain, fitted])
	goto(s, "farm", Vector2(400, 400))
	reject(s, "feed", {"insect_id": bug_id, "item_id": food, "quality": 0}, "can't feed from away")
	# 存档往返；改成一只虫不住在任何箱子里，读不进。
	goto(s, "home", OLD_BOX)
	var path := temp_root + "/boxes.json"
	check(s.save_game(path).ok and loads(path).get("ok", false), "boxes and cage survive a reload")
	rewrite(path, temp_root + "/boxes_bad.json", func(game): game.insect_boxes["home:k"].ids = [])
	check(not loads(temp_root + "/boxes_bad.json").get("ok", false), "an insect living in no box does not validate")


func test_cage_full() -> void:
	var s = kit_session()
	var cap := 8
	var over := {}
	for day in 30:
		for point in s.view().capture_points:
			if not over.is_empty(): break
			if not point.available: continue
			goto(s, point.area, Map.capture_spot(point.id))
			var got = s.command("capture", {"point_id": point.id})
			if got.get("result", {}).has("cage_full"): over = got.result
		if not over.is_empty(): break
		home(s); run(s, "sleep")
	check(not over.is_empty() and caged(s).size() == cap + 1 and s._snapshot().insect_cage.get("over", false), "the 9th insect still goes in the cage, flagged over (%d)" % caged(s).size())
	var blocked = false
	for point in s.view().capture_points:
		if point.available:
			goto(s, point.area, Map.capture_spot(point.id))
			blocked = s.command("capture", {"point_id": point.id}).get("error", "") == "cage_full"
			break
	check(blocked, "with the cage over, nothing more can be caught")
	var gone := str(caged(s).keys()[0])
	run(s, "insect_release", {"insect_id": gone})
	check(caged(s).size() == cap and not caged(s).has(gone) and not s._snapshot().insect_cage.has("over"), "releasing one clears the flag")
	goto(s, "home", OLD_BOX)
	var put = run(s, "insect_put_all", {"box_id": "home:11,11"})
	check(put.get("result", {}).get("moved", []).size() == Boxes.capacity("s") and caged(s).size() == cap - Boxes.capacity("s") + 0, "put all fills the old box (8) and the rest wait")
	check(s.save_game(temp_root + "/cage.json").ok and loads(temp_root + "/cage.json").get("ok", false), "reload after moving in")


## 2026-11-13 修（三年试玩第 126 天读档失败 invalid_insect_boxes）：笼子超出时只挡捉虫，送的、赢的、孵出的照样进笼，
## 可能超出不止一只——存读档照样要成功；箱子名单里挂着已移走的虫（养蛊、供奉、换虫、押虫输掉）的旧档，读档时清掉、能读。
func test_cage_overflow_reload() -> void:
	var s = kit_session()
	var over := false
	for day in 30:
		for point in s.view().capture_points:
			if over: break
			if not point.available: continue
			goto(s, point.area, Map.capture_spot(point.id))
			over = s.command("capture", {"point_id": point.id}).get("result", {}).has("cage_full")
		if over: break
		home(s); run(s, "sleep")
	check(over and caged(s).size() == 9, "the cage is over by one after catching")
	# 2026-11-13 主管定：手笼装得太满，先把锄地挖出的虫（来历 found）放走，不进笼。
	var dug := {}
	var cleared = s._cleared(s._snapshot())
	# 2026-11-15 虫按图鉴时段出：春夏农场锄地只挖得出蝼蛄（19 点到次日 2 点），到夜里再锄。
	while int(s.view().minute) < 1140: s.advance_time(10.0, false)
	for y in Map.HEIGHT:
		if not dug.is_empty(): break
		for x in Map.WIDTH:
			var tile := Vector2i(x, y)
			if Map.plot_id(tile).is_empty() or not Map.cultivable(tile, cleared) or not Map.walkable(Map.tile_center(tile), cleared) or Map.reserved(tile) or Map.greenhouse_tile(tile): continue
			if int(s.view().stamina) < 10:
				home(s); run(s, "sleep")
				while int(s.view().minute) < 1140: s.advance_time(10.0, false)
			var plot := at(s, tile)
			var r = s.command("till", {"plot_id": plot})
			if r.get("result", {}).has("found_insect"): dug = r.result; break
	check(not dug.is_empty() and dug.get("insect_freed", []).size() == 1 and caged(s).size() == 9, "with the cage full a hoe find is let go (%d in the cage)" % caged(s).size())
	var path: String = temp_root + "/cage_overflow.json"
	check(s.save_game(path).ok and loads(path).get("ok", false), "save and load with the cage over")
	# 给你的虫（送的、赢来的）：笼满时送进家里有空位的虫箱；都满了放家门口的临时虫笼。直接调分流函数看去向。
	var Life = s.InsectLife
	var given := func(st: Dictionary, d, tag: String) -> Dictionary:
		var before: Array = d.insects.snapshot().bugs.keys()
		var bug: Dictionary = Life.generated("gift_test", Life.Catalog.species_id("独角仙"), "gift|" + tag)
		d.insects.register(bug)
		st.insect_ecology.origins[bug.id] = {"kind": "gift", "gift": tag, "species": bug.species, "level": 1, "day": 1, "event": "gift|" + tag, "metamorphosed_day": 0}
		var out := {}
		s._route_newcomers(st, d, before, int(s.view().day), out)
		return out
	var st: Dictionary = s._snapshot().duplicate(true)
	var routed: Dictionary = given.call(st, s._domains(), "a")
	check(routed.get("insect_homed", []).size() == 1 and str(routed.insect_homed[0].box_id) == "home:11,11" and st.insect_storage.size() == 9, "a gift with the cage full goes straight into a box at home")
	st = s._snapshot().duplicate(true)
	st.insect_boxes["home:11,11"].ids = ["x1", "x2", "x3", "x4", "x5", "x6", "x7", "x8"]
	routed = given.call(st, s._domains(), "b")
	check(routed.get("insect_porched", []).size() == 1 and st.get("insect_porch", {}).size() == 1, "with every box at home full it waits in a spare cage by the door")
	# 临时虫笼存读档、回家“全放进来”一起处理。
	var one := str(caged(s).keys()[0])
	patch_game(s, func(game):
		game["insect_porch"] = {one: game.insect_storage[one]}
		game.insect_storage.erase(one))
	var porch_path: String = temp_root + "/porch.json"
	check(s.save_game(porch_path).ok and loads(porch_path).get("ok", false), "a save with the spare cage loads")
	check(int(s.view().get("insect_cage", {}).get("porch", 0)) == 1, "the view counts the spare cage")
	goto(s, "home", OLD_BOX)
	var put = run(s, "insect_put_all", {"box_id": "home:11,11"})
	check(put.get("result", {}).get("moved", []).any(func(m): return str(m.insect_id) == one) and not s._snapshot().has("insect_porch"), "put all takes the spare cage's insect into the box")
	# 旧档：箱子名单里挂着一只已经不在的虫。
	patch_game(s, func(game): game.insect_boxes["home:11,11"].ids.append("bug:gone"))
	var stale: String = temp_root + "/box_stale.json"
	check(s.save_game(stale).ok, "save an old-style file with a stale box entry")
	var t = Session.new()
	t.configure_map("clear_farm")
	check(t.load_game(stale).get("ok", false) and not "bug:gone" in t._snapshot().insect_boxes["home:11,11"].ids, "loading drops the insect that is gone from the box list")
	home(s)
	run(s, "sleep")
	check(not "bug:gone" in s._snapshot().insect_boxes["home:11,11"].ids, "the next command clears it too")


## 斗虫用品店换更大的捕虫笼：中笼随时、大笼房屋 2 级后；笼里的虫跟着过去。
func test_cage_buy() -> void:
	var s = kit_session()
	fixture_resources(s, 5000, [])
	reject(s, "insect_cage_buy", {"size": "small"}, "the same size is not an upgrade")
	reject(s, "insect_cage_buy", {"size": "large"}, "the large cage waits for house level 2")
	run(s, "insect_cage_buy", {"size": "medium"})
	check(s._snapshot().insect_cage.kind == "medium" and s.view().insect_cage.capacity == 16 and caged(s).size() == 1, "the medium cage holds 16 and keeps the ladybug")


func test_old_start_unchanged() -> void:
	# 手上本来有网的老开局：见面礼不发套件，照旧老虫箱。
	var s = new_session()
	home(s); run(s, "sleep")
	at_site(s, "ahu_insect_shop")
	s.advance_time(300.0, false)
	var gift = run(s, "npc_gift", {"gift_id": "ahu_welcome"})
	check(not gift.get("result", {}).get("gift", {}).get("insect_kit", false) and not s._snapshot().has("insect_cage") and s._snapshot().insects.bugs.has(gift.result.insect_id), "with a net already, the old insect box keeps working")


## 界面：回家打开旧虫箱的内部，箱里的虫用骨架在动；“笼里的放进来”、“喂这一箱”；按虫箱键打开只看的虫子总览。
func test_box_screen() -> void:
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = FixedSession.new()
	farm.session.fixture_seed = "insect_box_ui"
	farm.session.quiet = true
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.save_root = temp_root + "/box_ui/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	check(farm.start_new_game().get("ok", false), "new game on the screen")
	farm.story_check = false
	var s = farm.session
	strip_net(s)
	home(s); run(s, "sleep")
	at_site(s, "ahu_insect_shop")
	s.advance_time(300.0, false)
	run(s, "npc_gift", {"gift_id": "ahu_welcome"})
	goto(s, "home", OLD_BOX)
	farm._sync_view()
	farm.show_insect_box("home:11,11")
	await process_frame
	var view = farm.insect_box_view
	check(is_instance_valid(view) and view.bugs.is_empty() and view.bar.get_node_or_null("PutAll") != null, "空箱打开，捕虫笼图标可把虫放进来")
	var put: Button = view.bar.get_node("PutAll")
	check(put.icon != null and put.text == "" and put.tooltip_text == preload("res://runtime/localization.gd").t("guide.put_all"), "入箱图标有本地化说明")
	put.pressed.emit()
	await process_frame
	check(view.bugs.size() == 1 and view._box().capacity == 8, "放进来后箱里有一只虫，容量仍为八只")
	# 2026-11-16 能给虫取名字：第一次放进虫箱时问一次，箱子先让开；点“先不取”箱子回来。
	check(farm.modal_kind == "insect_rename" and not view.visible, "第一次放进虫箱的虫问一次要不要取名")
	if farm.modal_kind == "insect_rename": farm.modal.find_child("insect_name_none", true, false).pressed.emit()
	view._process(0.05)
	check(view.visible and not is_instance_valid(farm.modal), "点先不取，箱子回来")
	var bug_node = view.bugs.values()[0].node
	check(bug_node.has_method("pose"), "the ladybug is drawn with its rig")
	view._process(0.5)
	fixture_resources(s, 500, [{"id": "insect_meat", "quantity": 3, "quality": 0}])
	farm._sync_view()
	view._feed_all("insect_meat")
	farm._sync_view()
	check(farm.state.insects.all(func(b): return b.fed_today), "feed the whole box: everyone fed")
	await test_box_zoom(farm, view)
	view._close()
	await process_frame
	farm._run_action("insects")
	check(is_instance_valid(farm.modal) and str(farm.modal_kind) == "insect_overview", "the box key opens the read-only overview")
	farm.queue_free()
	await process_frame


func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_kit_and_boxes()
	test_cage_full()
	test_cage_buy()
	test_cage_overflow_reload()
	test_old_start_unchanged()
	await test_box_screen()
	print("Clear farm insect boxes: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

## 大场景镜头回归：使用真实虫箱、真实虫和原有详情入口，操作镜头不写账本。
func test_box_zoom(farm, view) -> void:
	var s = farm.session
	var id := str(view.bugs.keys()[0])
	var normal_scale: Vector2 = view.bugs[id].node.scale
	patch_game(s, func(game):
		game.insect_boxes["home:zoom_m"] = {"kind": "kuchiki", "tier": "m", "area": "home", "pos": [200, 200], "ids": []}
		game.insect_boxes["home:zoom_l"] = {"kind": "kuchiki", "tier": "l", "area": "home", "pos": [216, 200], "ids": []})
	run(s, "insect_move", {"insect_id": id, "box_id": "home:zoom_l"})
	farm._sync_view(); view._refresh()
	var sizes := []
	for box in ["home:11,11", "home:zoom_m", "home:zoom_l"]:
		view._jump(view.group.find(box))
		sizes.append(view.world)
		check(is_equal_approx(view.zoom, view.min_zoom()), "翻到每一箱都先看整箱：" + box)
	check(sizes == [Vector2(1280, 720), Vector2(2560, 720), Vector2(2560, 1440)], "小箱一屏、中箱左右两屏、大箱上下各两屏")
	check(is_equal_approx(view.max_zoom(), 4.0 * view.size.y / 720.0), "大箱加高后最大倍率仍按一屏高度计算")
	var points := []
	for i in 100:
		var point: Vector2 = view._random_spot()
		check(view._inner().has_point(point), "虫随机活动点在新边界内")
		points.append(point)
	check(points.any(func(p): return p.y > 720) and points.any(func(p): return p.x > 1280), "虫活动范围包含大箱下半部和右半部")
	var original_size: Vector2 = view.size
	view.size = Vector2(960, 540)
	check(is_equal_approx(view.zoom, view.min_zoom()), "窗口变小时整箱视角仍适配")
	view.size = original_size
	check(view.bugs[id].node.scale == normal_scale, "大箱虫身保持正常大小，不按容量缩小")
	var before: String = s.ledger.to_json()
	view.set_process(false)
	view._process(3.0)
	check(is_equal_approx(view.zoom, view.min_zoom()), "打开停留后仍看整箱，不自动抢镜头")
	var canvas := Rect2(Vector2.ZERO, view.size)
	check(canvas.grow(0.01).encloses(Rect2(view.to_screen(Vector2.ZERO), view.world * view.zoom)), "最小倍率整箱四边都在窗口内")
	var anchor: Vector2 = view.size * Vector2(0.4, 0.5)
	view.set_view(view.fit_zoom(), view.world * 0.5)
	var under: Vector2 = view.to_world(anchor)
	view.zoom_at(anchor, 1.15)
	check(view.to_world(anchor).distance_to(under) < 0.01, "滚轮缩放保持鼠标下的世界位置")
	view.zoom_at(anchor, 10000.0)
	check(is_equal_approx(view.zoom, view.max_zoom()), "放大到上限后不再增加")
	view.zoom_at(anchor, 0.00001)
	check(is_equal_approx(view.zoom, view.min_zoom()), "缩小到下限后不再缩小")
	view.set_view(view.fit_zoom(), view.world * 0.5)
	var old_center: Vector2 = view.center
	_box_mouse(view, MOUSE_BUTTON_LEFT, true, view.size * 0.5)
	var drag := InputEventMouseMotion.new()
	drag.position = view.size * 0.5 + Vector2(120, 30); drag.relative = Vector2(120, 30)
	view._gui_input(drag)
	_box_mouse(view, MOUSE_BUTTON_LEFT, false, drag.position)
	check(view.center.x < old_center.x and view.center.y < old_center.y and not is_instance_valid(farm.insect_detail), "拖动同时向左上平移，松手不误开详情")
	view.pan(Vector2(100000, 100000))
	check(view.to_screen(Vector2.ZERO).x <= 0.01 and view.to_screen(Vector2.ZERO).y <= 0.01, "左上边界不越界")
	view.pan(Vector2(-100000, -100000))
	check(view.to_screen(view.world).x >= view.size.x - 0.01 and view.to_screen(view.world).y >= view.size.y - 0.01, "右下边界不越界")
	view.set_view(view.fit_zoom(), view.world * 0.5)
	_box_key(KEY_RIGHT, true)
	old_center = view.center
	view._process(0.1)
	_box_key(KEY_RIGHT, false)
	check(view.center.x > old_center.x and view.box_id == "home:zoom_l", "方向键平移而不翻箱")
	for key in [KEY_UP, KEY_DOWN]:
		old_center = view.center
		_box_key(key, true); view._process(0.1); _box_key(key, false)
		check(view.center.y < old_center.y if key == KEY_UP else view.center.y > old_center.y, "键盘上下平移大箱")
	_box_key(KEY_EQUAL, true)
	var old_zoom: float = view.zoom
	view._process(0.1)
	_box_key(KEY_EQUAL, false)
	check(view.zoom > old_zoom, "键盘加号放大")
	var axis := InputEventJoypadMotion.new()
	axis.device = 0; axis.axis = JOY_AXIS_RIGHT_X; axis.axis_value = -1.0
	Input.parse_input_event(axis); Input.flush_buffered_events()
	old_center = view.center
	view._process(0.1)
	axis.axis_value = 0; Input.parse_input_event(axis.duplicate()); Input.flush_buffered_events()
	check(view.center.x < old_center.x, "手柄右摇杆平移")
	for direction in [-1.0, 1.0]:
		axis.axis = JOY_AXIS_RIGHT_Y; axis.axis_value = direction
		Input.parse_input_event(axis.duplicate()); Input.flush_buffered_events()
		old_center = view.center
		view._process(0.1)
		axis.axis_value = 0; Input.parse_input_event(axis.duplicate()); Input.flush_buffered_events()
		check((view.center.y - old_center.y) * direction > 0, "手柄右摇杆上下平移大箱")
	axis.axis = JOY_AXIS_TRIGGER_RIGHT; axis.axis_value = 1.0
	Input.parse_input_event(axis.duplicate()); Input.flush_buffered_events()
	old_zoom = view.zoom
	view._process(0.1)
	axis.axis_value = 0; Input.parse_input_event(axis.duplicate()); Input.flush_buffered_events()
	check(view.zoom > old_zoom, "手柄右扳机放大")
	test_box_scenery(view)
	# 把虫移到摆件正中，验证摆件不截获点虫和选食物。
	view.bugs[id].pos = view.bg.placements[0].position
	view.bugs[id].node.position = view.bugs[id].pos
	view.set_view(view.max_zoom(), view.bugs[id].pos)
	var at: Vector2 = view.to_screen(view.bugs[id].pos)
	_box_mouse(view, MOUSE_BUTTON_LEFT, true, at)
	_box_mouse(view, MOUSE_BUTTON_LEFT, false, at)
	check(is_instance_valid(farm.insect_detail) and str(farm.insect_detail.get_meta("insect_id")) == id, "缩放平移后仍能点中正确的虫并打开原详情")
	old_center = view.center; old_zoom = view.zoom
	_box_key(KEY_RIGHT, true)
	view._process(0.2)
	_box_mouse(view, MOUSE_BUTTON_WHEEL_DOWN, true, at)
	_box_key(KEY_RIGHT, false)
	check(view.center == old_center and view.zoom == old_zoom, "详情盖住时键盘和滚轮都不移动底下镜头")
	preload("res://ui/clear_farm/insect_detail.gd").close(farm)
	await process_frame
	view._pick_food()
	old_center = view.center
	_box_key(KEY_RIGHT, true); view._process(0.2); _box_key(KEY_RIGHT, false)
	check(view.center == old_center, "选食物时不平移镜头")
	view.picker.queue_free()
	await process_frame
	var flip := InputEventKey.new(); flip.keycode = KEY_Q; flip.pressed = true
	var previous: String = view.group[posmod(view.group.find(view.box_id) - 1, view.group.size())]
	view._input(flip)
	check(view.box_id == previous and is_equal_approx(view.zoom, view.min_zoom()), "Q 翻同组上一箱并恢复整箱")
	var pad := InputEventJoypadButton.new(); pad.button_index = JOY_BUTTON_RIGHT_SHOULDER; pad.pressed = true
	view._input(pad)
	check(view.box_id == "home:zoom_l", "手柄肩键翻同组下一箱")
	view._select_next()
	check(view._selected == id and view.zoom >= view.fit_zoom(), "键盘手柄可选虫并把镜头移到虫身边")
	check(s.ledger.to_json() == before, "拖动、缩放、选择、详情和翻箱不改账本或存档内容")
	check(view.bar.get_children().all(func(button): return button.text == "" and button.icon != null), "主操作都有图标、画面无文字按钮")
	check(not view.bugs[id].has("tag"), "大场景不挂虫名文字签")


func _box_mouse(view, button: int, pressed: bool, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button; event.pressed = pressed; event.position = at
	view._gui_input(event)


func _box_key(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code; event.physical_keycode = code; event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_box_scenery(view) -> void:
	const Scenery = preload("res://ui/clear_farm/insect_box_scenery.gd")
	var folder := temp_root.path_join("layout_art")
	var prop_dir := folder.path_join("props_sand")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(prop_dir))
	# 小型纯色测试夹具，只用于加载和布局测试，不是交付美术。
	var img := Image.create(40, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.4, 0.7, 0.3, 0.5))
	img.save_png(prop_dir.path_join("leaf.png"))
	img.save_png(prop_dir.path_join("stone.png"))
	var doc := {"version": 1, "props": [
		{"file": "leaf.png", "category": "leaf", "stackable": true, "footprint": [48, 40]},
		{"file": "stone.png", "category": "stone", "stackable": false, "footprint": [64, 48]},
		{"file": "missing.png", "category": "wood", "stackable": false, "footprint": [64, 48]},
		{"file": "../stone.png", "category": "stone", "stackable": false, "footprint": [64, 48]},
		{"file": "bad.png", "category": "stone", "stackable": false, "footprint": ["错误", 48]}]}
	var file := FileAccess.open(prop_dir.path_join("props.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(doc)); file.close()
	var entries: Array = Scenery.read_props(prop_dir)
	check(entries.size() == 2, "只加载清单中的有效单件，缺图和越界路径、坏尺寸跳过")
	var scene := Scenery.new()
	for kind in ["amber", "bamboo", "cave", "garden", "kuchiki", "leaf", "old", "sand", "water"]:
		scene.configure(kind, "same", Vector2(2560, 1440))
		check(scene.texture != null and scene.source.has_area(), "九种箱子没有新图也能用旧图中央地面：" + kind)
		if scene.ground_mode == "legacy": check(scene.source.size.x < scene.texture.get_width() * 0.2, "旧图只取中央纯地面小片")
		var real_entries: Array = Scenery.read_props(Scenery.ROOT.path_join("props_" + kind))
		if not real_entries.is_empty():
			for tier in ["s", "m", "l"]:
				var real_world: Vector2 = view.SCENE_SIZE[tier]
				var real_pieces: Array = Scenery.layout("capture:" + tier, real_world, real_entries)
				var real_groups := {}
				for piece in real_pieces:
					real_groups[piece.group] = int(real_groups.get(piece.group, 0)) + 1
				check(real_groups.size() == {"s": 1, "m": 2, "l": 4}[tier] and real_groups.values().all(func(n): return n >= 2 and n <= 4), "到位素材按原尺寸摆成完整组：" + kind + tier)
	scene.configure("absent", "same", Vector2(1280, 720), folder)
	check(scene.ground_mode == "color" and scene.texture == null and scene.placements.is_empty(), "两种地面图、摆件和清单全缺时仍保留底色木框")
	img.save_png(folder.path_join("inside_sand.png"))
	scene.configure("sand", "same", Vector2(1280, 720), folder)
	check(scene.ground_mode == "legacy" and scene.source.size.x < 40, "缺新地面时裁取旧图中央，不使用整张场景")
	img.save_png(folder.path_join("ground_sand.png"))
	scene.configure("sand", "same", Vector2(1280, 720), folder)
	check(scene.ground_mode == "ground" and scene.source == Rect2(0, 0, 40, 32), "新地面优先使用全部原尺寸像素")
	for world in [Vector2(1280, 720), Vector2(2560, 720), Vector2(2560, 1440)]:
		var pieces: Array = Scenery.layout("same", world, entries)
		var groups := {}
		for piece in pieces:
			groups[piece.group] = int(groups.get(piece.group, 0)) + 1
			check(Rect2(Vector2.ONE * Scenery.RIM, world - Vector2.ONE * Scenery.RIM * 2).encloses(piece.rect), "摆件不越出四周箱壁")
			for other in pieces:
				if piece == other: continue
				if not piece.stackable or not other.stackable: check(not piece.rect.intersects(other.rect), "不可叠放的摆件不重叠")
		check(groups.size() == int(world.x / 1280) * int(world.y / 720) and groups.values().all(func(n): return n >= 2 and n <= 4), "每屏一组，每组恰好 2～4 件")
		check(pieces.map(func(p): return [p.file, p.position]) == Scenery.layout("same", world, entries).map(func(p): return [p.file, p.position]), "同箱同素材每次布局完全一致")
	var same: Array = Scenery.layout("same", view.world, entries)
	check(same.map(func(p): return p.position) != Scenery.layout("other", view.world, entries).map(func(p): return p.position), "不同箱号使用不同布置")
	check(Scenery.layout("same", view.world, []).is_empty(), "没有摆件图片时不摆")
	var huge: Dictionary = entries[0].duplicate(); huge.footprint = Vector2(9000, 9000)
	check(Scenery.layout("same", view.world, [huge]).is_empty(), "超大摆件不缩小凑数，也不越界")
	view.bg.configure("sand", view.box_id, view.world, folder)
	var positions: Array = view.bg.placements.map(func(p): return [p.file, p.position])
	view._refresh()
	check(view.bg.placements.map(func(p): return [p.file, p.position]) == positions, "日常界面刷新不重排摆件")
	view.bg.configure("sand", view.box_id, view.world, folder)
	check(view.bg.placements.map(func(p): return [p.file, p.position]) == positions, "同箱重新加载地面摆件位置固定")
	check(view.bg.mouse_filter == Control.MOUSE_FILTER_IGNORE and view.bg.props_layer.z_index == 1 and view.bg.props_layer.get_children().all(func(n): return n is Sprite2D and n.scale == Vector2.ONE), "摆件原尺寸且不接输入，层级低于虫腿")
	scene.free()
