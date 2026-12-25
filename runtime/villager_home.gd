extends RefCounted
## 村民在家按房间活动（2026-11-18）：
## 不改动 config/villagers.json 的时间表本身，只把原日程里“在自己家默认点（room_xxx/家里）”的时段
## 按时刻与家里实际拥有的房间/家具拆到不同点位：
##   - 早上：主厨在灶台前做早饭（站）
##   - 饭点：家人在饭桌旁就坐吃饭（坐；按人分配不同座位）
##   - 晚上：有电视的家庭在客厅看电视（坐沙发/椅子，无座或人多则站）
##   - 睡前：错开时段去浴室/洗手间洗漱一会儿（站）
##   - 孩子：其余在家时段在自己房间玩
## 家里没有对应房间/家具的跳过；婚后搬去玩家家（home/家里）的不拆。
const TileMaps = preload("tile_maps.gd")
const Seats = preload("seats.gd")
const Routes = preload("villager_routes.gd")

const TILE := 16.0
const CHILD_KEYWORDS := ["儿童", "小儿子", "小女儿", "外孙女", "孩子", "青少年"]
const COOK_KEYWORDS := ["主厨", "备餐", "母亲", "家庭", "家务", "主妇", "妻子"]
const TV_ARTS := ["f_tv_bw.png", "f_tv_color.png"]
const TABLE_ARTS := ["f_lowtable.png", "f_dtable.png", "ranch_table.png"]
const TUB_ARTS := ["bath_tub_wood.png"]
const BASIN_ARTS := ["bath_washbasin.png"]

## 家里子活动时间窗（游戏分钟，6:00=360，22:00=1320）
const COOK_FROM := 380
const COOK_TO := 415
const BREAKFAST_FROM := 420
const BREAKFAST_TO := 455
const LUNCH_FROM := 720
const LUNCH_TO := 765
const DINNER_FROM := 1080
const DINNER_TO := 1130
## 下一段要出门（去别的地方）时，家里的分区活动提前这么多分钟收住，留出走路时间；最后这段仍按原来“在家”待着，出门时间和改之前一样（11-18 主管修：吃完晚饭才出门，赶不上 19:00 泡汤）
const LEAVE_RESERVE := 30
const TV_FROM := 1140
const TV_TO := 1260
const BATH_MINUTES := 20
const BATH_GAP_BEFORE_SLEEP := 0
const MIN_SEG_MINUTES := 10

static var _homes := {}
static var _scene_cache := {}


static func clear_cache() -> void:
	_homes.clear()
	_scene_cache.clear()


## 是否属于该住户的室内细分点位（用于 _at_home 判断与按时出门计算）。
static func is_home_subplace(room: String, place_id: String) -> bool:
	if room == "" or place_id == "": return false
	var area := place_id.get_slice("/", 0)
	if area != room and area != room + "_2f": return false
	var spot := place_id.get_slice("/", 1)
	return spot == "灶台前" or spot == "饭桌" or spot == "浴室" or spot == "看电视" \
		or spot.begins_with("饭桌座位·") or spot.begins_with("客厅座位·") or spot.begins_with("房间·")


## 家里细分点位的可读名字（地点名显示用）。
static func subplace_name(place_id: String, household_label: String) -> String:
	var spot := place_id.get_slice("/", 1)
	if spot == "": return ""
	var area := place_id.get_slice("/", 0)
	var floor_txt := "二楼·" if area.ends_with("_2f") else ""
	if spot.begins_with("饭桌座位·"): spot = "饭桌"
	elif spot.begins_with("客厅座位·"): spot = "客厅"
	elif spot.begins_with("房间·"): spot = spot.trim_prefix("房间·") + "的房间"
	return "%s·%s%s" % [household_label, floor_txt, spot]


static func _is_child(role: String) -> bool:
	for k in CHILD_KEYWORDS:
		if role.contains(k): return true
	return false


static func _cell(pos: Vector2) -> Vector2i:
	return Vector2i((pos / TILE).floor())


static func _center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * TILE


## 从 target 周围找一个可走且不在门洞里的站位。
static func _nearest_stand(area: String, target: Vector2, avoid_cells: Dictionary = {}, max_radius := 3) -> Vector2:
	if not TileMaps.has(area): return Vector2.INF
	var origin := _cell(target)
	for r in range(1, max_radius + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r: continue
				var c := origin + Vector2i(dx, dy)
				var p := _center(c)
				if avoid_cells.has(c): continue
				if not Routes.walkable(area, p): continue
				if Routes._doorway(area, c): continue
				return p
	return Vector2.INF


## 为座位挑一个可走且在 SEAT_BIND_RADIUS (22px) 以内的站位（很多椅子本身占一格挡路，先走到椅子旁再入座）。
static func _seat_stand_pos(area: String, seat: Dictionary, used_cells: Dictionary) -> Vector2:
	var sp: Vector2 = seat.pos
	if Routes.walkable(area, sp) and not used_cells.has(_cell(sp)):
		used_cells[_cell(sp)] = true
		return sp
	var origin := _cell(sp)
	var back := _cell(sp + Seats.pull_dir(str(seat.get("face", "down"))) * TILE)
	var dirs := [back, origin + Vector2i.DOWN, origin + Vector2i.UP, origin + Vector2i.LEFT, origin + Vector2i.RIGHT, origin]
	var best := Vector2.INF
	var best_d := 21.5
	for c in dirs:
		if used_cells.has(c): continue
		var p := _center(c)
		if not Routes.walkable(area, p) or Routes._doorway(area, c): continue
		var d := p.distance_to(sp)
		if d <= best_d:
			best_d = d
			best = p
	if best != Vector2.INF:
		used_cells[_cell(best)] = true
	return best


static func _face_toward(from_pos: Vector2, to_pos: Vector2) -> String:
	var d := to_pos - from_pos
	if absf(d.y) >= absf(d.x): return "up" if d.y < 0.0 else "down"
	return "left" if d.x < 0.0 else "right"


## 从场景 .tscn 读取指定家具贴图的坐标（只读一次并缓存）。
static func _scan_scene(area: String) -> Dictionary:
	if _scene_cache.has(area): return _scene_cache[area]
	var out := {"tvs": [], "tables": [], "tubs": [], "basins": []}
	var info: Dictionary = TileMaps.MAPS.get(area, {})
	var path := str(info.get("scene", ""))
	if path == "" or not FileAccess.file_exists(path):
		_scene_cache[area] = out
		return out
	var txt := FileAccess.get_file_as_string(path)
	var ext := {}
	for raw_line in txt.split("\n"):
		var line := raw_line.strip_edges()
		if line.begins_with("[ext_resource"):
			var p_i := line.find("path=\"res://")
			var id_i := line.find("id=\"")
			if p_i >= 0 and id_i >= 0:
				var p_end := line.find("\"", p_i + 12)
				var id_end := line.find("\"", id_i + 4)
				if p_end > p_i and id_end > id_i:
					ext[line.substr(id_i + 4, id_end - id_i - 4)] = line.substr(p_i + 12, p_end - p_i - 12).get_file()
	var cur_pos := Vector2.INF
	var cur_tex := ""
	for raw_line in txt.split("\n"):
		var line := raw_line.strip_edges()
		if line.begins_with("[node "):
			_collect_furn(cur_tex, cur_pos, out)
			cur_pos = Vector2.INF
			cur_tex = ""
		elif line.begins_with("position = Vector2("):
			var inner := line.substr(19, line.length() - 20)
			var parts := inner.split(",")
			if parts.size() == 2: cur_pos = Vector2(float(parts[0]), float(parts[1]))
		elif line.begins_with("texture = ExtResource(\""):
			var eid := line.substr(23, line.length() - 25)
			cur_tex = str(ext.get(eid, ""))
	_collect_furn(cur_tex, cur_pos, out)
	_scene_cache[area] = out
	return out


static func _collect_furn(tex: String, pos: Vector2, out: Dictionary) -> void:
	if tex == "" or pos == Vector2.INF: return
	if tex in TV_ARTS: out.tvs.append(pos)
	elif tex in TABLE_ARTS: out.tables.append(pos)
	elif tex in TUB_ARTS: out.tubs.append(pos)
	elif tex in BASIN_ARTS: out.basins.append(pos)


## 构建一户的室内房间点位档案。
static func _build_home(room_1f: String, people_cfg: Dictionary) -> Dictionary:
	var floors := [room_1f]
	if TileMaps.has(room_1f + "_2f"): floors.append(room_1f + "_2f")
	var members := []
	for pid in people_cfg:
		var p: Dictionary = people_cfg[pid]
		if str(p.get("room", "")) != room_1f: continue
		var sleep_start := 1320
		for r in p.get("rules", []):
			if str(r.get("act", "")) == "睡觉" and int(r.get("to", 0)) == 1560:
				sleep_start = mini(sleep_start, int(r.get("from", 1320)))
		members.append({"id": str(pid), "name": str(p.get("name", pid)), "role": str(p.get("role", "")),
			"is_child": _is_child(str(p.get("role", ""))), "sleep_start": sleep_start})
	members.sort_custom(func(a, b): return a.id < b.id)

	var cook_id := ""
	for m in members:
		if m.is_child: continue
		for k in COOK_KEYWORDS:
			if str(m.role).contains(k):
				cook_id = m.id
				break
		if cook_id != "": break
	if cook_id == "":
		for m in members:
			if not m.is_child:
				cook_id = m.id
				break

	# 1. 灶台
	var stove := {}
	if TileMaps.has(room_1f):
		var pts: Dictionary = TileMaps.facts(room_1f).get("points", {})
		if pts.has("灶台前"):
			var p: Vector2 = pts["灶台前"]
			if Routes.walkable(room_1f, p):
				stove = {"area": room_1f, "pos": p, "place": room_1f + "/灶台前", "face": "up"}

	# 2. 饭桌座位
	var dining := []
	var used_seat_ids := {}
	var used_seat_cells := {}
	for fl in floors:
		if not TileMaps.has(fl): continue
		var pts: Dictionary = TileMaps.facts(fl).get("points", {})
		var anchors := []
		if pts.has("饭桌"): anchors.append(pts["饭桌"])
		else:
			for tp in _scan_scene(fl).tables: anchors.append(tp)
		if anchors.is_empty(): continue
		var candidates := []
		for s in Seats.map_seats(fl):
			if str(s.pose) == "lie": continue
			var min_d := INF
			for a in anchors: min_d = minf(min_d, (s.pos as Vector2).distance_to(a as Vector2))
			if min_d <= 56.0: candidates.append({"d": min_d, "seat": s, "area": fl})
		candidates.sort_custom(func(a, b): return float(a.d) < float(b.d))
		for i in candidates.size():
			var s: Dictionary = candidates[i].seat
			var stand_p := _seat_stand_pos(candidates[i].area, s, used_seat_cells)
			if stand_p == Vector2.INF: continue
			used_seat_ids[str(s.id)] = true
			dining.append({"area": candidates[i].area, "pos": stand_p, "face": str(s.face),
				"place": "%s/饭桌座位·%d" % [candidates[i].area, dining.size()]})

	# 3. 客厅电视与座位
	var tv_seats := []
	var tv_stand := {}
	for fl in floors:
		var tvs: Array = _scan_scene(fl).tvs
		if tvs.is_empty(): continue
		var tv_pos: Vector2 = tvs[0]
		var candidates := []
		for s in Seats.map_seats(fl):
			if str(s.pose) == "lie" or used_seat_ids.has(str(s.id)): continue
			var d := (s.pos as Vector2).distance_to(tv_pos)
			if d <= 96.0: candidates.append({"d": d, "seat": s})
		candidates.sort_custom(func(a, b): return float(a.d) < float(b.d))
		for i in candidates.size():
			var s: Dictionary = candidates[i].seat
			var stand_p := _seat_stand_pos(fl, s, used_seat_cells)
			if stand_p == Vector2.INF: continue
			tv_seats.append({"area": fl, "pos": stand_p, "face": str(s.face),
				"place": "%s/客厅座位·%d" % [fl, tv_seats.size()]})
		var stand := _nearest_stand(fl, tv_pos + Vector2(0, 24))
		if stand == Vector2.INF: stand = _nearest_stand(fl, tv_pos)
		if stand != Vector2.INF:
			tv_stand = {"area": fl, "pos": stand, "face": _face_toward(stand, tv_pos), "place": fl + "/看电视"}
		break

	# 4. 浴室 / 洗手间
	var bath := {}
	for fl in floors:
		var sc := _scan_scene(fl)
		var target := Vector2.INF
		if not sc.tubs.is_empty(): target = sc.tubs[0]
		elif not sc.basins.is_empty(): target = sc.basins[0]
		if target == Vector2.INF: continue
		var stand := _nearest_stand(fl, target)
		if stand != Vector2.INF:
			bath = {"area": fl, "pos": stand, "face": _face_toward(stand, target), "place": fl + "/浴室"}
			break

	# 5. 孩子/成员自己房间活动点
	var bedrooms := {}
	for m in members:
		var bed_key := "床边·" + str(m.name)
		for fl in floors:
			if not TileMaps.has(fl): continue
			var pts: Dictionary = TileMaps.facts(fl).get("points", {})
			if pts.has(bed_key):
				var bp: Vector2 = pts[bed_key]
				var play_pos := _nearest_stand(fl, bp, {_cell(bp): true}, 2)
				if play_pos == Vector2.INF: play_pos = bp
				bedrooms[m.id] = {"area": fl, "pos": play_pos, "face": "", "place": "%s/房间·%s" % [fl, m.name]}
				break

	# 统计成员槽位（饭桌序号、同睡时间的浴室错开序号）
	var member_idx := {}
	var bath_slot := {}
	var by_sleep := {}
	for i in members.size():
		var m: Dictionary = members[i]
		member_idx[m.id] = i
		var ss := int(m.sleep_start)
		var slot := int(by_sleep.get(ss, 0))
		bath_slot[m.id] = slot
		by_sleep[ss] = slot + 1

	return {"room": room_1f, "cook_id": cook_id, "stove": stove, "dining": dining,
		"tv_seats": tv_seats, "tv_stand": tv_stand, "bath": bath, "bedrooms": bedrooms,
		"member_idx": member_idx, "bath_slot": bath_slot,
		"is_child": func_child_map(members), "sleep_start": func_sleep_map(members)}


static func func_child_map(members: Array) -> Dictionary:
	var d := {}
	for m in members: d[m.id] = m.is_child
	return d


static func func_sleep_map(members: Array) -> Dictionary:
	var d := {}
	for m in members: d[m.id] = m.sleep_start
	return d


static func _home_of(room_1f: String, people_cfg: Dictionary) -> Dictionary:
	if not _homes.has(room_1f): _homes[room_1f] = _build_home(room_1f, people_cfg)
	return _homes[room_1f]


## 把“在自己原住处默认点（room_xxx/家里）”的行程段拆分为按房间的子段；不改出门时刻与其他地点段。
static func expand_home_segs(npc_id: String, person: Dictionary, people_cfg: Dictionary, segs: Array) -> Array:
	var room_1f := str(person.get("room", ""))
	var home_place := str(person.get("home", ""))
	if room_1f == "" or home_place == "" or segs.is_empty(): return segs
	var h := _home_of(room_1f, people_cfg)
	var m_idx := int(h.member_idx.get(npc_id, 0))
	var b_slot := int(h.bath_slot.get(npc_id, 0))
	var is_child := bool(h.is_child.get(npc_id, false))
	var sleep_start := int(h.sleep_start.get(npc_id, 1320))

	# 预备本人的固定房间子事件列表：[{from, to, spot, act}]
	var events := []
	if npc_id == str(h.cook_id) and not h.stove.is_empty():
		events.append({"from": COOK_FROM, "to": COOK_TO, "spot": h.stove, "act": "做早饭"})
	var d_spot := _dining_spot(h, m_idx)
	if not d_spot.is_empty():
		events.append({"from": BREAKFAST_FROM, "to": BREAKFAST_TO, "spot": d_spot, "act": "吃早饭"})
		events.append({"from": LUNCH_FROM, "to": LUNCH_TO, "spot": d_spot, "act": "吃午饭"})
		events.append({"from": DINNER_FROM, "to": DINNER_TO, "spot": d_spot, "act": "吃晚饭"})
	var bath_to := sleep_start - BATH_GAP_BEFORE_SLEEP - b_slot * BATH_MINUTES
	var bath_from := bath_to - BATH_MINUTES
	var tv_spot := _tv_spot(h, m_idx)
	if not tv_spot.is_empty():
		var tv_to := mini(TV_TO, bath_from)
		if tv_to - TV_FROM >= MIN_SEG_MINUTES:
			events.append({"from": TV_FROM, "to": tv_to, "spot": tv_spot, "act": "看电视"})
	if not h.bath.is_empty() and bath_from >= 360:
		events.append({"from": bath_from, "to": bath_to, "spot": h.bath, "act": "洗漱"})
	events.sort_custom(func(a, b): return int(a.from) < int(b.from))

	var room_spot: Dictionary = h.bedrooms.get(npc_id, {}) if is_child else {}
	var out := []
	for i in segs.size():
		var seg: Dictionary = segs[i]
		if str(seg.place) != home_place or str(seg.act) in ["睡觉", "过节", "看书"] or bool(seg.get("arrive_by", false)):
			out.append(seg)
			continue
		var seg_from := int(seg.at)
		var seg_to := int(segs[i + 1].at) if i + 1 < segs.size() else 1560
		var plan_to := seg_to
		if i + 1 < segs.size() and not str(segs[i + 1].get("area", "")).begins_with(room_1f):
			plan_to = seg_to - LEAVE_RESERVE
		if plan_to - seg_from < MIN_SEG_MINUTES:
			out.append(seg)
			continue
		var cursor := seg_from
		var first := true
		for ev in events:
			var ef := maxi(seg_from, int(ev.from))
			var et := mini(plan_to, int(ev.to))
			if et - ef < MIN_SEG_MINUTES: continue
			if ef > cursor:
				out.append(_idle_seg(seg, cursor, room_spot, first and bool(seg.get("teleport", false))))
				first = false
			var sp: Dictionary = ev.spot
			out.append({"at": ef, "area": sp.area, "pos": sp.pos, "act": str(ev.act),
				"place": str(sp.place), "teleport": first and bool(seg.get("teleport", false)),
				"arrive_by": false, "face": str(sp.get("face", ""))})
			first = false
			cursor = et
		if cursor < seg_to:
			out.append(_idle_seg(seg, cursor, room_spot, first and bool(seg.get("teleport", false))))
	return out


static func _idle_seg(base: Dictionary, at: int, room_spot: Dictionary, teleport: bool) -> Dictionary:
	if not room_spot.is_empty():
		var act := str(base.act)
		if act == "在家": act = "在房间玩"
		return {"at": at, "area": room_spot.area, "pos": room_spot.pos, "act": act,
			"place": str(room_spot.place), "teleport": teleport, "arrive_by": false, "face": ""}
	var copy := base.duplicate()
	copy.at = at
	copy.teleport = teleport
	return copy


static func _dining_spot(h: Dictionary, m_idx: int) -> Dictionary:
	var list: Array = h.dining
	if list.is_empty(): return {}
	if m_idx < list.size(): return list[m_idx]
	# 人多于椅子时：站到第一把椅子旁边的空位，不挤在同一格
	var base: Dictionary = list[0]
	var stand := Routes.slot(str(base.area), base.pos, m_idx - list.size() + 1)
	return {"area": base.area, "pos": stand, "face": "", "place": str(base.area) + "/饭桌"}


static func _tv_spot(h: Dictionary, m_idx: int) -> Dictionary:
	var list: Array = h.tv_seats
	if m_idx < list.size(): return list[m_idx]
	var stand_base: Dictionary = h.tv_stand
	if stand_base.is_empty(): return {}
	var k := m_idx - list.size()
	var pos: Vector2 = stand_base.pos if k == 0 else Routes.slot(str(stand_base.area), stand_base.pos, k)
	return {"area": stand_base.area, "pos": pos, "face": str(stand_base.face), "place": str(stand_base.place)}
