extends SceneTree
## 本次室内改造的集成回归：点位、多人站位、房间尺寸与旧档落脚位置。
const Maps = preload("res://runtime/tile_maps.gd")
const Routes = preload("res://runtime/villager_routes.gd")
const Session = preload("res://runtime/game_session.gd")
const Villagers = preload("res://runtime/villagers.gd")
const VerifyRooms = preload("res://tools/qa/verify_rooms.gd")
const PLAN := "res://art_work/interior_redo_20261117/plans.json"
const OLD_SAVE := "res://tests/fixtures/interior_redesign_c39cc3d95/save.json"
const OLD_POINTS := "res://tests/fixtures/interior_redesign_c39cc3d95/entries.json"
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var plans: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	plans.merge(JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/interior_sample_plans.json")), true)
	for key in plans:
		if not plans[key] is Dictionary: continue
		var plan: Dictionary = plans[key]
		var lower: Array = plan.floors[0].size
		for floor_plan in plan.floors:
			var area: String = floor_plan.id
			check(Maps.has(area), "新楼层已登记：" + area)
			if not Maps.has(area): continue
			var facts: Dictionary = Maps.facts(area)
			check(facts.size == Vector2i(floor_plan.size[0], floor_plan.size[1]), "平面和正式地图尺寸一致：" + area)
			if area.ends_with("_2f"):
				check(floor_plan.size[0] >= lower[0] and floor_plan.size[1] >= lower[1], "二楼覆盖一楼占地：" + area)
			var entry: Vector2 = facts.points.get("进门", facts.points.get("楼梯上", Vector2.ZERO))
			for point in floor_plan.spots:
				var xy: Array = floor_plan.spots[point]
				var pos := (Vector2(xy[0], xy[1]) + Vector2(0.5, 0.5)) * 16.0
				check(facts.points.get(point) == pos, "作息点保持名称并进入新房间：%s/%s" % [area, point])
				check(Maps.walkable(area, pos) and Routes.route(area, entry, area, pos).get("ok", false), "入口走得到作息点：%s/%s" % [area, point])
				if point == "家里":
					for slot in range(8):
						var at := Routes.slot(area, pos, slot)
						check(Maps.walkable(area, at) and not Routes._doorway(area, Vector2i((at / 16.0).floor())), "多人居家站位不进墙和门洞：%s 第%d位" % [area, slot])
	_test_old_saves(plans)
	_test_verify_rooms()
	print("室内重设计：%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _test_verify_rooms() -> void:
	var res: Dictionary = VerifyRooms.check_all()
	var stats: Dictionary = res.get("stats", {})
	check(int(stats.get("villagers", 0)) == 56, "逐户检查覆盖 56 名村民（%d）" % int(stats.get("villagers", 0)))
	check(int(stats.get("beds_ok", 0)) == 56, "56 名村民每人都有床、床位在自己卧室且能走到（%d）" % int(stats.get("beds_ok", 0)))
	check(int(stats.get("seats_checked", 0)) > 0 and int(stats.get("seats_ok", 0)) == int(stats.get("seats_checked", 0)), "室内全部座位都能坐且朝向正确（%d/%d）" % [int(stats.get("seats_ok", 0)), int(stats.get("seats_checked", 0))])
	check(int(stats.get("doors_checked", 0)) > 0 and int(stats.get("doors_ok", 0)) == int(stats.get("doors_checked", 0)), "卧室门口站位不在墙里且不挡门（%d/%d）" % [int(stats.get("doors_ok", 0)), int(stats.get("doors_checked", 0))])
	check(int(stats.get("schedule_seats_checked", 0)) > 0 and int(stats.get("schedule_seats_ok", 0)) == int(stats.get("schedule_seats_checked", 0)), "室内坐姿日程点都能绑定到座位（%d/%d）" % [int(stats.get("schedule_seats_ok", 0)), int(stats.get("schedule_seats_checked", 0))])
	check(res.get("ok", false), "新室内逐户检查无异常：%s" % str(res.get("issues", [])))

func _test_old_saves(plans: Dictionary) -> void:
	var envelope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLD_SAVE))
	var before: Dictionary = JSON.parse_string(envelope.payload)
	var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLD_POINTS))
	var dir := "user://interior_redesign_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for key in plans:
		if not plans[key] is Dictionary: continue
		var base := "room_" + str(key)
		for old_area in [base, base + "_2f"]:
			if not entries.has(old_area): continue
			var doc := envelope.duplicate(true)
			var payload := before.duplicate(true)
			payload.state.domains.game.area = old_area
			payload.state.domains.game.position = entries[old_area]
			doc.payload = JSON.stringify(payload)
			doc.checksum = doc.payload.sha256_text()
			var path: String = dir + old_area + ".json"
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_string(JSON.stringify(doc)); f.close()
			var s = Session.new()
			s.configure_map("clear_farm")
			var loaded: Dictionary = s.load_game(path)
			check(loaded.get("ok", false), "原版旧档可读：%s %s" % [old_area, str(loaded)])
			if not loaded.get("ok", false): continue
			check(s.current_area() == base and s.player_position == Maps.facts(base).points["进门"], "旧室内档回到本户一楼门口：" + old_area)
			var after: Dictionary = JSON.parse_string(s.ledger.to_json())
			check(after.state.money == before.state.money and after.state.slots == before.state.slots, "搬迁保留金钱和背包：" + old_area)
			# 用新版本正常保存、再次读取应留在保存处，而不是每次回门口。
			var target: Vector2 = Maps.facts(base).points.get("家里", Maps.facts(base).points["进门"])
			s.player_position = target
			var fresh_path: String = dir + old_area + "_new.json"
			check(s.save_game(fresh_path).get("ok", false), "新版本正常保存：" + old_area)
			var again = Session.new()
			again.configure_map("clear_farm")
			var reread: Dictionary = again.load_game(fresh_path)
			check(reread.get("ok", false) and again.current_area() == base and again.player_position == target, "新档重读保留当前位置：" + old_area)
