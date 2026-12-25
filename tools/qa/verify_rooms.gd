extends RefCounted
## 新室内逐户检查（2026-11-18）：
## 1. 56 个村民每人都有床、床位在自己卧室、能走到；
## 2. 室内座位（椅、凳、坐垫、沙发、长椅）都能坐、坐下朝向对；
## 3. 卧室门口站位不在墙里、不挡门。
const Villagers = preload("res://runtime/villagers.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const Routes = preload("res://runtime/villager_routes.gd")
const Seats = preload("res://runtime/seats.gd")
const BedroomDoors = preload("res://runtime/bedroom_doors.gd")
const Session = preload("res://runtime/game_session.gd")

const TILE := 16.0
const VALID_FACES := ["down", "up", "left", "right"]


static func _center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * TILE


static func _entry_of(area: String) -> Array:
	var base := area.trim_suffix("_2f")
	if TileMaps.has(base):
		var pts: Dictionary = TileMaps.facts(base).get("points", {})
		if pts.has("进门"):
			return [base, pts["进门"]]
	var pts2: Dictionary = TileMaps.facts(area).get("points", {})
	var p: Vector2 = pts2.get("进门", pts2.get("楼梯上", pts2.get("上楼口", pts2.get("下楼口", pts2.get("大门", pts2.get("汤屋门口", Vector2.ZERO))))))
	if p == Vector2.ZERO and not pts2.is_empty():
		for pt in pts2.values():
			if pt is Vector2 and TileMaps.walkable(area, pt):
				p = pt
				break
	return [area, p]


static func _in_rect(rect_arr: Array, pos: Vector2) -> bool:
	if rect_arr.size() != 4: return false
	return Rect2(Vector2(rect_arr[0], rect_arr[1]) * TILE, Vector2(rect_arr[2], rect_arr[3]) * TILE).has_point(pos)


static func _art_dir_ok(seat: Dictionary) -> bool:
	var art := str(seat.get("art", "")).get_file().get_basename()
	var flip := bool(seat.get("flip", false))
	var face := str(seat.get("face", ""))
	if art.ends_with("_down"): return face == "down"
	if art.ends_with("_up"): return face == "up"
	if art.ends_with("_left"): return face == ("right" if flip else "left")
	if art.ends_with("_right"): return face == ("left" if flip else "right")
	return true


static func check_all() -> Dictionary:
	var s = Session.new()
	s.configure_map("clear_farm")
	s.new_game()
	var issues := []
	var stats := {
		"villagers": 0,
		"beds_ok": 0,
		"rooms": 0,
		"seats_checked": 0,
		"seats_ok": 0,
		"doors_checked": 0,
		"doors_ok": 0,
		"spots_checked": 0,
		"schedule_seats_checked": 0,
		"schedule_seats_ok": 0,
		"schedule_seat_warnings": [],
	}

	# 1. 56 个村民每人都有床、床位在自己卧室、能走到
	var people: Dictionary = Villagers.config().get("people", {})
	stats.villagers = people.size()
	if people.size() != 56:
		issues.append("村民总数不是 56：%d" % people.size())
	var used_beds := {}
	for pid in people:
		var p: Dictionary = people[pid]
		var pname := str(p.get("name", pid))
		var sleep_place := ""
		for rule in p.get("rules", []):
			if str(rule.get("act", "")) == "睡觉":
				sleep_place = str(rule.get("place", ""))
				break
		if sleep_place == "":
			issues.append("村民缺少睡觉日程：%s (%s)" % [pname, pid])
			continue
		var parts := sleep_place.split("/")
		if parts.size() != 2:
			issues.append("睡觉地点格式错误：%s -> %s" % [pname, sleep_place])
			continue
		var area := parts[0]
		var spot := parts[1]
		if not TileMaps.has(area):
			issues.append("睡觉地图不存在：%s -> %s" % [pname, area])
			continue
		var pts: Dictionary = TileMaps.facts(area).get("points", {})
		if not pts.has(spot):
			issues.append("睡觉点位不存在：%s -> %s" % [pname, sleep_place])
			continue
		var spot_pos: Vector2 = pts[spot]
		if not TileMaps.walkable(area, spot_pos):
			issues.append("床边点位不可走：%s -> %s" % [pname, sleep_place])
			continue
		var entry := _entry_of(area)
		if entry[1] == Vector2.ZERO or not Routes.route(entry[0], entry[1], area, spot_pos).get("ok", false):
			issues.append("从一楼进门走不到床边：%s -> %s" % [pname, sleep_place])
			continue
		var plan: Dictionary = s.bed_plan(area)
		var bed_id := str(plan.get(sleep_place, ""))
		if bed_id == "":
			issues.append("没有分配到床位：%s -> %s" % [pname, sleep_place])
			continue
		if used_beds.has(bed_id):
			issues.append("床位重复分配：%s 与 %s 共用 %s" % [pname, used_beds[bed_id], bed_id])
			continue
		used_beds[bed_id] = pname
		var bed: Dictionary = s._seat_by_id(bed_id)
		if bed.is_empty() or str(bed.get("pose", "")) != "lie":
			issues.append("分配的座位不是床：%s -> %s" % [pname, bed_id])
			continue
		var my_door := {}
		for d in BedroomDoors.doors(area):
			if pid in d.get("owners", []):
				my_door = d
				break
		if my_door.is_empty():
			issues.append("卧室门表里找不到该村民的卧室：%s (%s)" % [pname, area])
			continue
		if not _in_rect(my_door.rect, spot_pos):
			issues.append("床边点不在自己卧室框内：%s (%s)" % [pname, sleep_place])
			continue
		if not (_in_rect(my_door.rect, bed.pos) or _in_rect(my_door.rect, bed.foot)):
			issues.append("分配的床位不在自己卧室框内：%s (%s -> %s)" % [pname, bed_id, str(bed.pos)])
			continue
		stats.beds_ok += 1

	# 2. 新室内、斗虫塔、博物馆与温泉逐图检查座位（椅、凳、坐垫、沙发、长椅）都能坐、坐下朝向对
	var room_ids := []
	var seat_areas := []
	for id in TileMaps.MAPS:
		var sid := str(id)
		if sid.begins_with("room_"):
			room_ids.append(id)
			seat_areas.append(id)
		elif sid.begins_with("bug_tower_") or sid.begins_with("museum_") or sid == "cloud_onsen":
			seat_areas.append(id)
	room_ids.sort()
	seat_areas.sort()
	stats.rooms = room_ids.size()

	for area in seat_areas:
		var entry := _entry_of(area)
		var facts: Dictionary = TileMaps.facts(area)
		var sz: Vector2i = facts.size
		var seats: Array = Seats.map_seats(area)
		for seat in seats:
			if str(seat.get("pose", "")) == "lie":
				continue
			stats.seats_checked += 1
			var face := str(seat.get("face", ""))
			if not (face in VALID_FACES or face == "any"):
				issues.append("座位朝向非法：%s %s face=%s" % [area, seat.id, face])
				continue
			if not _art_dir_ok(seat):
				issues.append("座位朝向与贴图方向不符：%s %s face=%s art=%s flip=%s" % [area, seat.id, face, seat.art, str(seat.get("flip", false))])
				continue
			var resolved := Seats.face_for(seat, "down")
			if not (resolved in VALID_FACES):
				issues.append("座位解析朝向非法：%s %s -> %s" % [area, seat.id, resolved])
				continue
			if str(seat.get("pose", "")) == "floor":
				for try_dir in VALID_FACES:
					if not (Seats.face_for(seat, try_dir) in ["down", "up"]):
						issues.append("跪坐朝向只能朝下或朝上：%s %s" % [area, seat.id])
						break
			# 找一个离座位够近、可走、且从门口走得到的站位
			var stand := Vector2.INF
			var cells: Rect2i = seat.cells
			var min_x := maxi(0, cells.position.x - 2)
			var max_x := mini(sz.x - 1, cells.end.x + 1)
			var min_y := maxi(0, cells.position.y - 2)
			var max_y := mini(sz.y - 1, cells.end.y + 1)
			for y in range(min_y, max_y + 1):
				for x in range(min_x, max_x + 1):
					var p := _center(Vector2i(x, y))
					if not TileMaps.walkable(area, p): continue
					if Seats.distance(seat, p) > Seats.REACH: continue
					if entry[1] != Vector2.ZERO and Routes.route(entry[0], entry[1], area, p).get("ok", false):
						stand = p
						break
				if stand != Vector2.INF: break
			if stand == Vector2.INF:
				issues.append("座位附近找不到可达站位：%s %s (%s)" % [area, seat.id, str(seat.art).get_file()])
				continue
			s._area = area
			s.set_player_position(stand)
			var sit_res: Dictionary = s.sit(str(seat.id), "down")
			if not sit_res.get("ok", false):
				issues.append("座位坐不上去：%s %s err=%s" % [area, seat.id, str(sit_res.get("error", ""))])
				continue
			if s.seat_of("player") != str(seat.id):
				issues.append("坐下后占座状态不对：%s %s" % [area, seat.id])
				s.stand()
				continue
			s.stand()
			stats.seats_ok += 1

	# 3. 卧室门口站位不在墙里、不挡门
	var door_cfg := BedroomDoors.config()
	for area in room_ids:
		var entry := _entry_of(area)
		var all_doors: Array = door_cfg.get("doors", {}).get(area, []) + door_cfg.get("free", {}).get(area, [])
		for d in all_doors:
			stats.doors_checked += 1
			var door_ok := true
			for c in d.cells:
				var p := _center(Vector2i(int(c[0]), int(c[1])))
				if not TileMaps.walkable(area, p):
					issues.append("门洞格子不可走（在墙里）：%s %s %s" % [area, d.key, str(c)])
					door_ok = false
			var outside := Vector2.ZERO
			var inside := Vector2.ZERO
			if str(d.face) == "front":
				var c0: Array = d.cells[0]
				var c2: Array = d.cells[d.cells.size() - 1]
				var p_top := _center(Vector2i(int(c0[0]), int(c0[1]) - 1))
				var p_bot := _center(Vector2i(int(c2[0]), int(c2[1]) + 1))
				inside = p_top if _in_rect(d.rect, p_top) else p_bot
				outside = p_bot if _in_rect(d.rect, p_top) else p_top
			else:
				var c0: Array = d.cells[0]
				var p_l := _center(Vector2i(int(c0[0]) - 1, int(c0[1])))
				var p_r := _center(Vector2i(int(c0[0]) + 1, int(c0[1])))
				inside = p_l if _in_rect(d.rect, p_l) else p_r
				outside = p_r if _in_rect(d.rect, p_l) else p_l
			if not TileMaps.walkable(area, outside):
				issues.append("门口外侧站位不可走：%s %s %s" % [area, d.key, str(outside)])
				door_ok = false
			if not TileMaps.walkable(area, inside):
				issues.append("门口内侧站位不可走：%s %s %s" % [area, d.key, str(inside)])
				door_ok = false
			if door_ok and entry[1] != Vector2.ZERO:
				if not Routes.route(entry[0], entry[1], area, outside).get("ok", false):
					issues.append("从进门走不到卧室门口外侧：%s %s" % [area, d.key])
					door_ok = false
				if not Routes.route(entry[0], entry[1], area, inside).get("ok", false):
					issues.append("穿过卧室门走不到门内侧：%s %s" % [area, d.key])
					door_ok = false
			if door_ok:
				stats.doors_ok += 1

	# 检查所有室内作息点与多人站位不在墙里、不挡门
	for pid in people:
		var p: Dictionary = people[pid]
		var pname := str(p.get("name", pid))
		var places := [str(p.get("home", ""))]
		for rule in p.get("rules", []):
			places.append(str(rule.get("place", "")))
		var seen := {}
		for raw_place in places:
			var place: String = str(raw_place)
			if seen.has(place): continue
			seen[place] = true
			var parts: PackedStringArray = place.split("/")
			if parts.size() != 2 or not parts[0].begins_with("room_"): continue
			var area: String = parts[0]
			var spot: String = parts[1]
			var pts: Dictionary = TileMaps.facts(area).get("points", {})
			if not pts.has(spot): continue
			if spot.begins_with("男汤·") or spot.begins_with("女汤·"): continue
			stats.spots_checked += 1
			var pos: Vector2 = pts[spot]
			if not TileMaps.walkable(area, pos):
				issues.append("室内作息点在墙里/不可走：%s -> %s" % [pname, place])
			if not BedroomDoors.door_at(area, pos).is_empty():
				issues.append("室内作息点挡在卧室门洞上：%s -> %s" % [pname, place])
			if spot == "家里":
				for slot in range(8):
					var at := Routes.slot(area, pos, slot)
					if not TileMaps.walkable(area, at):
						issues.append("多人居家站位在墙里：%s -> %s 第%d位" % [pname, place, slot])
					if not BedroomDoors.door_at(area, at).is_empty():
						issues.append("多人居家站位挡在卧室门洞上：%s -> %s 第%d位" % [pname, place, slot])

	# 4. 逐户核对室内坐姿日程点（stance == "sit"）都能绑定到座位，并检查并发人数
	var village := Villagers.new()
	var sit_spots := {}  # place -> [{pid, pname, rule}]
	for pid in people:
		var p: Dictionary = people[pid]
		var pname := str(p.get("name", pid))
		for rule in p.get("rules", []):
			var place := str(rule.get("place", ""))
			var parts := place.split("/")
			if parts.size() != 2 or not parts[0].begins_with("room_"): continue
			if Villagers.stance_of(parts[0], place, str(rule.get("act", ""))) != "sit": continue
			if not sit_spots.has(place): sit_spots[place] = []
			sit_spots[place].append({"pid": pid, "pname": pname, "rule": rule})
	for place in sit_spots:
		stats.schedule_seats_checked += 1
		var parts := str(place).split("/")
		var area := parts[0]
		var spot := parts[1]
		var pinfo: Dictionary = village.place(place)
		var pos := Vector2.INF
		if pinfo.has("at"):
			var at_arr: Array = pinfo.at
			pos = Vector2(float(at_arr[0]), float(at_arr[1]))
		else:
			var pts: Dictionary = TileMaps.facts(area).get("points", {})
			if pts.has(spot):
				pos = pts[spot]
		if pos == Vector2.INF:
			issues.append("坐姿日程点位不存在：%s" % place)
			continue
		var near_seat := Seats.near(Seats.map_seats(area), pos, Session.SEAT_BIND_RADIUS)
		if near_seat.is_empty():
			issues.append("坐姿日程点附近 %.0fpx 内找不到座位：%s" % [Session.SEAT_BIND_RADIUS, place])
			continue
		stats.schedule_seats_ok += 1
		# 检查同一地点是否有超过 1 人的并发规则而附近座位不足
		var entries: Array = sit_spots[place]
		if entries.size() > 1:
			var nearby_count := 0
			for st in Seats.map_seats(area):
				if str(st.get("pose", "")) != "lie" and (st.pos as Vector2).distance_to(pos) <= 48.0:
					nearby_count += 1
			var uniq_people := {}
			for e in entries: uniq_people[e.pid] = true
			if uniq_people.size() > nearby_count:
				stats.schedule_seat_warnings.append("%s 共有 %d 名村民日程使用，附近座位 %d 个" % [place, uniq_people.size(), nearby_count])

	return {"ok": issues.is_empty(), "issues": issues, "stats": stats}
