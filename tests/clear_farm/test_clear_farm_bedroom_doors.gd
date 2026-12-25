extends "res://tests/clear_farm/test_clear_farm_main_story.gd"
## 村民卧室的门（2026-11-16，runtime/bedroom_doors.gd、config/bedroom_doors.json、ui/clear_farm/bedroom_door.gd）：
## 好感不够推不开、够了能进、夫妻房任一人够就行、结婚了不受限、人在屋里往外走不拦、家人不受限、
## 别家村民的日程不进别人卧室、住户自己的路线穿门进出卧室、单层小屋卧室同样拦、门的开关有过程。
const Doors = preload("res://runtime/bedroom_doors.gd")
const Routes = preload("res://runtime/villager_routes.gd")
const DoorView = preload("res://ui/clear_farm/bedroom_door.gd")
const VillagersCfg = preload("res://runtime/villagers.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_doors")


func _run_doors() -> void:
	test_table()
	test_player_rules()
	test_forester_room()
	test_schedules()
	test_routes()
	test_door_view()
	await test_door_sfx_and_gamepad()
	test_door_decor()
	test_beds()
	print("Clear farm bedroom doors: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _center(c: Array) -> Vector2:
	return (Vector2(float(c[0]), float(c[1])) + Vector2(0.5, 0.5)) * 16.0


func _patch(s, fields_by_id: Dictionary) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	for id in fields_by_id:
		var n = doc.state.domains.game.social.npcs[id]
		for k in fields_by_id[id]: n[k] = fields_by_id[id][k]
		if int(n.points) > 100 and not 1.0 in n.wishes: n.wishes.append(1)  # 1 心的心愿完成了才过得了 100
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "好感状态放好")
	s.ledger = candidate
	check(s._domains_for_tick().get("ok", false), "改过的好感存档读得进")


func test_table() -> void:
	var cfg := Doors.config()
	check(int(cfg.rules.hearts) == 2, "门槛写在规则表里：2 心")
	var n := 0
	var ok := true
	for area in cfg.doors:
		check(TileMaps.has(area), "门表里的图都登记过：%s" % area)
		var pts: Dictionary = TileMaps.facts(area).points
		for d in cfg.doors[area]:
			n += 1
			for c in d.cells:
				if not TileMaps.walkable(area, _center(c)): ok = false; print("  门洞不能走（空气墙）：", area, c)
			var r: Array = d.rect
			for id in d.owners:
				var p = pts.get("床边·" + VillagersCfg.name_of(id))
				if p == null or not Rect2(Vector2(r[0], r[1]) * 16.0, Vector2(r[2], r[3]) * 16.0).has_point(p): ok = false; print("  住户的床不在这间房：", area, id)
	check(n >= 40, "每间卧室都有门：%d 扇" % n)
	check(ok, "门洞都能走（锁不锁按好感算，不是挡路格）、住户的床都在门后那间房")


func test_player_rules() -> void:
	var s = new_session()
	var area := "room_asakura_2f"
	var door: Dictionary = Doors.doors(area)[0]   # 直央房间（单人）
	var below: Vector2 = _center([door.cells[2][0], door.cells[2][1] + 1])
	var into: Vector2 = _center(door.cells[2])
	s._area = area
	s.player_position = below
	check(not s.bedroom_door_locked(area, into, below).is_empty(), "好感 0 心：卧室门推不开")
	s.set_player_position(into)
	check(s.player_position == below, "好感不够走不进门洞")
	_patch(s, {"npc.asakura_nao": {"points": 100}})
	s.set_player_position(into)
	check(s.player_position == below, "1 心还是进不去")
	_patch(s, {"npc.asakura_nao": {"points": 200}})
	s.set_player_position(into)
	check(s.player_position == into, "2 心能进")
	# 人在屋里（剧情、读档、好感掉了）往外走不拦
	_patch(s, {"npc.asakura_nao": {"points": 0}})
	var inside: Vector2 = _center([door.cells[0][0], door.cells[0][1] - 1])
	s.player_position = inside
	s.set_player_position(into)
	check(s.player_position == into, "人在卧室里往外走不拦")
	# 夫妻房：任一人 2 心就行
	var couple := {}
	for d in Doors.doors("room_mayor"):
		if d.owners.size() == 2: couple = d
	check(not couple.is_empty(), "村长家一楼有夫妻卧室的门")
	if not couple.is_empty():
		s._area = "room_mayor"
		var b2: Vector2 = _center([couple.cells[2][0], couple.cells[2][1] + 1])
		var i2: Vector2 = _center(couple.cells[2])
		s.player_position = b2
		s.set_player_position(i2)
		check(s.player_position == b2, "夫妻房：两人都不到 2 心进不去")
		_patch(s, {str(couple.owners[1]): {"points": 250}})
		s.set_player_position(i2)
		check(s.player_position == i2, "夫妻房：其中一人 2 心就能进")
	# 结了婚不受限（好感按 0 算也能进）
	check(Doors.player_allowed(area, door, func(_id): return {"stars": 0, "npc": {"relationship": "married"}}), "和住户结了婚：能进")
	check(not Doors.player_allowed(area, door, func(_id): return {"stars": 1, "npc": {"relationship": "dating"}}), "交往但不到门槛：照规则")
	# 家人不受限、别家的人不算
	check(Doors.villager_allowed(door, "npc.asakura_chinatsu", "home.spring_shrine"), "同住的家人（朝仓千夏）能进直央的房间")
	check(Doors.villager_allowed(door, "npc.asakura_nao", "home.spring_shrine"), "住户本人能进")
	check(not Doors.villager_allowed(door, "npc.hamano_minato", "home.fisher"), "别家的村民不算家人")
	check(Doors.owner_text(couple, func(id): return VillagersCfg.name_of(id)).contains("和"), "夫妻房提示写两个人的名字")


func test_forester_room() -> void:
	var s = new_session()
	var area := "room_forester"
	check(not TileMaps.has("room_forester_2f"), "单层护林员小屋已撤去旧阁楼")
	check(Doors.stair_room("room_forester_2f").is_empty(), "旧阁楼入口权限登记已撤去")
	var room := {}
	for d in Doors.doors(area):
		for id in d.owners:
			if VillagersCfg.name_of(id) == "早濑树": room = d
	check(not room.is_empty(), "树的新卧室有独立房门")
	if room.is_empty(): return
	var cell: Array = room.cells.back()
	var outside := _center([cell[0], cell[1] + 1])
	var into := _center(cell)
	s._area = area
	s.player_position = outside
	check(TileMaps.walkable(area, outside) and not Doors.inside(room, outside), "卧室门外测试点可行走且在公共区域")
	s.set_player_position(into)
	check(s.player_position == outside, "好感不足仍不能进入树的新卧室")
	_patch(s, {str(room.owners[0]): {"points": 200}})
	s.set_player_position(into)
	check(s.player_position == into, "2 心可以经过新房门进入卧室")


## 别家村民的日程本来不进别人卧室（门对村民不拦，靠这条保证）。
func test_schedules() -> void:
	var bad := []
	var cfg := VillagersCfg.config()
	for id in cfg.people:
		var p: Dictionary = cfg.people[id]
		var places := [str(p.get("home", ""))]
		for rule in p.get("rules", []): places.append(str(rule.get("place", "")))
		for place in places:
			var parts: PackedStringArray = place.split("/")
			if parts.size() != 2: continue
			var at = TileMaps.facts(parts[0]).get("points", {}).get(parts[1]) if TileMaps.has(parts[0]) else null
			if at == null: continue
			for d in Doors.doors(parts[0]):
				var r: Array = d.rect
				if Rect2(Vector2(r[0], r[1]) * 16.0, Vector2(r[2], r[3]) * 16.0).has_point(at) and not Doors.villager_allowed(d, id, str(p.household)):
					bad.append("%s→%s" % [p.name, place])
	check(bad.is_empty(), "别家的村民日程不去别人卧室：%s" % str(bad))


## 住户自己从家里走到床边：路线走得通、路上每一处都能走、穿过自己卧室的门。
func test_routes() -> void:
	var bad := []
	var n := 0
	var cfg := VillagersCfg.config()
	for area in Doors.config().doors:
		for d in Doors.doors(area):
			var id: String = d.owners[0]
			var home: PackedStringArray = str(cfg.people[id].home).split("/")
			var bed = TileMaps.facts(area).points.get("床边·" + VillagersCfg.name_of(id))
			var start = TileMaps.facts(home[0]).points.get(home[1])
			if bed == null or start == null: bad.append("%s 没有点" % id); continue
			var route: Dictionary = Routes.route(home[0], start, area, bed)
			n += 1
			if not route.ok: bad.append("%s 走不到床边" % VillagersCfg.name_of(id)); continue
			var through := false
			var dist := 0.0
			while dist <= route.length + 0.01:
				var at: Dictionary = Routes.along(route, dist)
				if not Routes.walkable(str(at.area), at.position): bad.append("%s 路上踩到挡路格 %s" % [VillagersCfg.name_of(id), str(at.position)]); break
				if str(at.area) == area:
					var dd: Dictionary = Doors.door_at(area, at.position)
					if not dd.is_empty() and str(dd.key) == str(d.key): through = true
				dist += 0.25
			if not through: bad.append("%s 回卧室没穿门" % VillagersCfg.name_of(id))
	check(bad.is_empty() and n >= 40, "住户回卧室的路线都穿自己的门、不卡（%d 条）：%s" % [n, str(bad)])


func test_door_view() -> void:
	var v = DoorView.new()
	var events := []
	for i in 30: events.append(v.step(1.0 / 60.0, true))
	check(is_equal_approx(v.open, 1.0) and events[0] == "opened", "有人来门拉开（约 0.2 秒开完）")
	var closed_at := -1
	for i in 60:
		if v.step(1.0 / 60.0, false) == "closed": closed_at = i
	check(v.open == 0.0 and closed_at > int(DoorView.HOLD_TIME * 60.0), "人走了停一下再关上（第 %d 帧关好）" % closed_at)
	v.free()


## 卧室门音效（door_open/door_close/door_knock）与手柄方向移动撞锁门提示。
func test_door_sfx_and_gamepad() -> void:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/audio_manifest.json"))
	check(manifest is Dictionary, "音频清单可读")
	if manifest is Dictionary:
		var sfx: Dictionary = manifest.get("sfx", manifest)
		for k in ["door_open_0", "door_close_0", "door_knock_0"]:
			check(sfx.has(k), "卧室门音效已登记：%s" % k)
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/bedroom_doors_pad_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	farm.story_check = false
	farm._resume_guard = false
	if is_instance_valid(farm.day_curtain):
		farm.day_curtain.queue_free()
		await process_frame
	var area := "room_asakura_2f"
	var door: Dictionary = Doors.doors(area)[0]
	var below: Vector2 = _center([door.cells[2][0], door.cells[2][1] + 1])
	farm.session._area = area
	farm._apply_area()
	farm.session.set_player_position(below)
	farm.player.position = below
	var dpad := InputEventJoypadButton.new()
	dpad.button_index = JOY_BUTTON_DPAD_UP
	dpad.pressed = true
	check(farm._pad_event(dpad) and farm._action_held("move_up"), "手柄十字键上可触发 move_up")
	farm._process(0.05)
	farm._process(0.05)
	check(farm.player.position.y >= below.y - 4.0 and farm.bedroom_door_near != "", "手柄推锁着的卧室门被拦住并触发门锁提示")
	var rel := InputEventJoypadButton.new()
	rel.button_index = JOY_BUTTON_DPAD_UP
	rel.pressed = false
	farm._pad_event(rel)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame


## 每人卧室里有自己能躺的床（2026-11-16 补床：原来 20 人夜里站着睡）：睡觉地点所在的那间房里，座位表里能躺的床位不少于住的人数，
## 按离床边点近的先配（同打击感会话的配床做法），每人都配到自己房间里的床位。
const SeatsLib = preload("res://runtime/seats.gd")
func test_beds() -> void:
	var bad := []
	var cfg := VillagersCfg.config()
	var by_area := {}
	for id in cfg.people:
		for rule in cfg.people[id].get("rules", []):
			if str(rule.get("act", "")) == "睡觉":
				var parts: PackedStringArray = str(rule.place).split("/")
				by_area[parts[0]] = by_area.get(parts[0], []) + [[id, parts[1]]]
				break
	for area in by_area:
		var pts: Dictionary = TileMaps.facts(area).points
		var beds: Array = SeatsLib.map_seats(area).filter(func(x): return str(x.pose) == "lie")
		var pairs := []
		for who in by_area[area]:
			for b in beds: pairs.append([(pts[who[1]] as Vector2).distance_to(b.pos), who[0], b])
		pairs.sort_custom(func(a, b): return a[0] < b[0])
		var got := {}
		var used := {}
		for p in pairs:
			if got.has(p[1]) or used.has(p[2].id): continue
			got[p[1]] = p[2]; used[p[2].id] = true
		for who in by_area[area]:
			var b = got.get(who[0])
			var room: Dictionary = {}
			for d in Doors.doors(area): if who[0] in d.owners: room = d
			if b == null: bad.append("%s 没床" % VillagersCfg.name_of(who[0])); continue
			if not room.is_empty():
				var r: Array = room.rect
				if not Rect2(Vector2(r[0], r[1]) * 16.0, Vector2(r[2], r[3]) * 16.0).has_point(b.foot - Vector2(0, 1)): bad.append("%s 配到别的房间的床" % VillagersCfg.name_of(who[0]))
	check(bad.is_empty(), "每个村民卧室里有自己能躺的床：%s" % str(bad))


## 门上挂饰配置覆盖全部卧室门，缺图时不显示不报错，开门时跟着门板或门楣动。
func test_door_decor() -> void:
	var decor_cfg := Doors.decor_config()
	check(not decor_cfg.is_empty() and decor_cfg.get("doors", {}) is Dictionary, "门上挂饰配置表读得出")
	var missing := []
	var bad_fields := []
	var total := 0
	for area in Doors.config().doors:
		for d in Doors.doors(area):
			total += 1
			var dec := Doors.door_decor(area, d)
			if dec.is_empty():
				missing.append(Doors.door_key(area, d))
				continue
			if str(dec.get("id", "")) == "" or not str(dec.get("texture", "")).begins_with("res://assets/map_interior/door_decor/") or not (str(dec.get("mount", "")) in ["panel", "lintel"]):
				bad_fields.append(Doors.door_key(area, d))
	check(total >= 46 and missing.is_empty(), "挂饰配置覆盖全部卧室门（%d 扇）：%s" % [total, str(missing)])
	check(bad_fields.is_empty(), "每件挂饰都有编号、贴图路径与有效挂法：%s" % str(bad_fields))
	var v = DoorView.new()
	v.face = "front"
	v.style = "shoji"
	v.decor_path = "res://assets/map_interior/door_decor/not_exist_placeholder.png"
	v.decor_mount = "panel"
	v._ready()
	check(not v.has_decor() and v.decor_draw_rect(0) == Rect2(), "挂饰缺图时不显示、不报错")
	# 用现有小图验证挂饰跟随门板移动与隐藏逻辑
	v.set_decor("res://assets/map_interior/doors/shoji_front_0.png", "panel")
	check(v.has_decor(), "有图时挂饰就位")
	var r0 := v.decor_draw_rect(0)
	var r1 := v.decor_draw_rect(1)
	var r2 := v.decor_draw_rect(2)
	check(r0.size != Vector2.ZERO and r1.position.x > r0.position.x and r2 == Rect2(), "拉门挂饰半开往右滑、全开隐藏")
	v.style = "plank"
	var p0 := v.decor_draw_rect(0)
	var p1 := v.decor_draw_rect(1)
	var p2 := v.decor_draw_rect(2)
	check(p1.size.x < p0.size.x and p1.get_center().x < p0.get_center().x and p2 == Rect2(), "平开门挂饰半开往左收窄、全开隐藏")
	v.set_decor("res://assets/map_interior/doors/shoji_front_0.png", "lintel")
	v.open = 0.0
	var l0 := v.decor_draw_rect(0)
	v.open = 1.0
	var l2 := v.decor_draw_rect(2)
	check(l0.size != Vector2.ZERO and l2.size.y < l0.size.y, "短暖帘挂在门楣下、开门时掀开收短")
	v.free()
