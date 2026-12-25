extends RefCounted
## 村民走路的路线（2026-11-07）：同一张图里按格子找路（不穿墙、不下水），跨图从出口、门走过去（到了出口就出现在下一张图的到达点）。
## 地图的能走格、门和出口都从 tile_maps.gd 读；自己家（home）不是图块版地图，屋里走直线，出门走 clear_world.gd 的 EXITS。
## 路线只和起点、终点有关，算一次记住。坐标都是世界单位（每格 16）。
const TileMaps = preload("tile_maps.gd")
const World = preload("clear_world.gd")
const TILE := 16.0

static var _grids := {}
static var _portals := {}
static var _routes := {}
static var _slots := {}


static func clear_cache() -> void:
	_grids.clear()
	_portals.clear()
	_routes.clear()
	_slots.clear()
	_villager_only.clear()


static func _cell(pos: Vector2) -> Vector2i:
	return Vector2i((pos / TILE).floor())


static func _center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * TILE


static func walkable(area: String, pos: Vector2) -> bool:
	if TileMaps.has(area): return TileMaps.walkable(area, pos) or villager_only(area).has(_cell(pos))
	return World.walkable(area, pos)


## 只有村民能站、玩家进不去的格（2026-11-12，村民生活改造）：云隐温泉露天池里的“泡汤处N”点位所在的水格。
## 点位都贴着池边，从岸上走一格就进去；场景的挡路表照旧记着挡路，玩家走不进去。
const VILLAGER_ONLY_POINTS := ["泡汤处", "男汤·", "女汤·"]
static var _villager_only := {}


static func villager_only(area: String) -> Dictionary:
	if _villager_only.has(area): return _villager_only[area]
	var out := {}
	if TileMaps.has(area):
		var pts: Dictionary = TileMaps.facts(area).points
		for n in pts:
			for prefix in VILLAGER_ONLY_POINTS:
				if str(n).begins_with(prefix):
					out[_cell(pts[n])] = true
					# 汤屋的点在池水里（2026-11-16），前面一格是池沿：村民从池沿迈进去
					if str(n).begins_with("男汤·") or str(n).begins_with("女汤·"): out[_cell(pts[n]) + Vector2i(0, 1)] = true
	_villager_only[area] = out
	return out


## 汤屋池水里的格（“男汤·N”“女汤·N”点所在的格，2026-11-16）：池子是家具不是水面地面，界面按它判断村民是不是站在水里
## （走进去腿没进水、画在池子图上面）。
static func bath_cells(area: String) -> Dictionary:
	var out := {}
	if not area in ["room_onsen_men", "room_onsen_women"] or not TileMaps.has(area): return out
	var pts: Dictionary = TileMaps.facts(area).points
	for n in pts:
		if str(n).begins_with("男汤·") or str(n).begins_with("女汤·"): out[_cell(pts[n])] = true
	return out


static func _grid(area: String) -> AStarGrid2D:
	if _grids.has(area): return _grids[area]
	var f: Dictionary = TileMaps.facts(area)
	var g := AStarGrid2D.new()
	var size: Vector2i = f.size
	g.region = Rect2i(Vector2i.ZERO, size)
	g.cell_size = Vector2.ONE
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for y in size.y:
		for x in size.x:
			if f.blocked[y * size.x + x] != 0: g.set_point_solid(Vector2i(x, y), true)
	# 关卡格（倒木、落石、断桥）村民照走（2026-11-11）：去关卡后面那几张图的日程规则都带“打通了”的条件（unlocked），
	# 关卡没开时没人往那边去；开了以后场景的挡路表里这些格仍记着挡路，不放开就找不到路、人直接闪现到目的地。
	for id in World.GATES:
		var gate: Dictionary = World.GATES[id]
		if gate.area != area: continue
		for r in gate.cells:
			for y in range(int(r[1]), int(r[1]) + int(r[3])):
				for x in range(int(r[0]), int(r[0]) + int(r[2])):
					if g.is_in_bounds(x, y): g.set_point_solid(Vector2i(x, y), false)
	for c in villager_only(area):
		if g.is_in_boundsv(c): g.set_point_solid(c, false)
	_grids[area] = g
	return g


## 一张图上能走出去的口：[{to, at（这张图里人要走到的位置）, arrive（下一张图的到达位置）}]。
static func portals(area: String) -> Array:
	# 自己家的门、楼梯随房子等级变（home_layout.gd，2026-11-09），按等级分开记。
	var key := area if World.spec(area).get("interior", false) == false or TileMaps.has(area) else "%s|%d" % [area, World.home_level]
	if _portals.has(key): return _portals[key]
	var out := []
	if TileMaps.has(area):
		for e in TileMaps.facts(area).get("exits", []):
			var t: Dictionary = World.tile_target(e)
			if t.is_empty() or not World.AREAS.has(str(t.area)): continue
			var cells: Array = e.cells
			var at := Vector2i(cells[0])
			if e.kind == "门":
				# 门在房子最下一排，人从门下一格进门（门下一格走不了就用门上一格）。
				at = at + Vector2i(0, 1) if TileMaps.walkable(area, _center(at + Vector2i(0, 1))) else at - Vector2i(0, 1)
			else:
				var best := at
				var mid := Vector2.ZERO
				for c in cells: mid += Vector2(c)
				mid /= cells.size()
				for c in cells:
					if Vector2(c).distance_to(mid) < Vector2(best).distance_to(mid): best = Vector2i(c)
				at = best
			out.append({"to": str(t.area), "at": _center(at), "arrive": Vector2(t.position)})
	else:
		for id in World.EXITS:
			var x: Dictionary = World.EXITS[id]
			if x.area != area: continue
			var r := World.exit_rect(id)
			if not r.has_area(): continue
			out.append({"to": str(x.to), "at": r.get_center(), "arrive": World.exit_arrive(id)})
	_portals[key] = out
	return out


## 同一张图里从 a 走到 b 的折线（含两端）；走不通为空。
static func _local(area: String, a: Vector2, b: Vector2) -> PackedVector2Array:
	if not TileMaps.has(area): return PackedVector2Array([a, b])
	var g := _grid(area)
	var ca := _cell(a)
	var cb := _cell(b)
	if not g.is_in_boundsv(ca) or not g.is_in_boundsv(cb): return PackedVector2Array()
	if ca == cb: return PackedVector2Array([a, b])
	var cells: Array[Vector2i] = g.get_id_path(ca, cb)
	if cells.is_empty(): return PackedVector2Array()
	var pts := PackedVector2Array([a])
	for i in range(1, cells.size() - 1):
		# 只留拐弯的格子
		var d1 := cells[i] - cells[i - 1]
		var d2 := cells[i + 1] - cells[i]
		if d1 != d2: pts.append(_center(cells[i]))
	pts.append(b)
	return pts


static func _length(pts: PackedVector2Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()): n += pts[i - 1].distance_to(pts[i])
	return n


## 穿过这些图要多绕（村民不抄近路穿过玩家的农场和家；去的、从的就是那里不算）。
const DETOUR := {"farm": 6, "home": 99}

## 地图之间怎么走：按经过的图最少找一串图（农场、自己家算远路）。
static func _areas_between(from: String, to: String) -> Array:
	if from == to: return [from]
	var cost := {from: 0}
	var prev := {from: ""}
	var todo := [from]
	while not todo.is_empty():
		var best_i := 0
		for i in todo.size():
			if cost[todo[i]] < cost[todo[best_i]]: best_i = i
		var a: String = todo[best_i]
		todo.remove_at(best_i)
		if a == to: break
		for p in portals(a):
			var step: int = 1 if p.to == to else int(DETOUR.get(p.to, 1))
			var n: int = int(cost[a]) + step
			if cost.has(p.to) and int(cost[p.to]) <= n: continue
			cost[p.to] = n
			prev[p.to] = a
			if not p.to in todo: todo.append(p.to)
	if not prev.has(to): return []
	var chain := [to]
	var at: String = prev[to]
	while at != "":
		chain.push_front(at)
		at = prev[at]
	return chain


## 从 (area_a, a) 走到 (area_b, b)：{legs: [{area, points}], length（格）, ok}。走不通 ok 为假（调用方让人直接出现在目的地）。
static func route(area_a: String, a: Vector2, area_b: String, b: Vector2) -> Dictionary:
	var key := "%s:%d,%d|%s:%d,%d" % [area_a, int(a.x), int(a.y), area_b, int(b.x), int(b.y)]
	if _routes.has(key): return _routes[key]
	var out := {"legs": [], "length": 0.0, "ok": false}
	var chain := _areas_between(area_a, area_b)
	if not chain.is_empty():
		var at := a
		var ok := true
		for i in chain.size():
			var area: String = chain[i]
			var goal := b
			var next_at := Vector2.ZERO
			if i + 1 < chain.size():
				var best := {}
				var best_len := INF
				for p in portals(area):
					if p.to != chain[i + 1]: continue
					var pts := _local(area, at, p.at)
					if pts.is_empty(): continue
					var n := _length(pts)
					if n < best_len:
						best_len = n
						best = {"pts": pts, "arrive": p.arrive}
				if best.is_empty():
					ok = false
					break
				out.legs.append({"area": area, "points": best.pts})
				out.length += best_len / TILE
				next_at = best.arrive
			else:
				var pts := _local(area, at, goal)
				if pts.is_empty():
					ok = false
					break
				out.legs.append({"area": area, "points": pts})
				out.length += _length(pts) / TILE
			at = next_at
		out.ok = ok
	if not out.ok: out = {"legs": [{"area": area_b, "points": PackedVector2Array([b, b])}], "length": 0.0, "ok": false}
	_routes[key] = out
	return out


## 走了 dist 格以后在哪：{area, position}。
static func along(r: Dictionary, dist: float) -> Dictionary:
	var left := dist * TILE
	for leg in r.legs:
		var pts: PackedVector2Array = leg.points
		for i in range(1, pts.size()):
			var seg := pts[i - 1].distance_to(pts[i])
			if left <= seg:
				return {"area": leg.area, "position": pts[i - 1].lerp(pts[i], left / seg) if seg > 0.0 else pts[i]}
			left -= seg
	var last: Dictionary = r.legs[-1]
	return {"area": last.area, "position": last.points[-1]}


## 室内的门洞格（2026-11-17 室内重设计，主管：杂货店两个村民站在茶之间和店面之间的墙里）：左右都是墙或上下都是墙的那一格，
## 画面上在墙里，错开站人时不排到这里（照样能走过）。
static func _doorway(area: String, c: Vector2i) -> bool:
	if not area.begins_with("room_"): return false
	var w := func(d: Vector2i) -> bool: return TileMaps.walkable(area, _center(c + d))
	return (not w.call(Vector2i(1, 0)) and not w.call(Vector2i(-1, 0))) or (not w.call(Vector2i(0, 1)) and not w.call(Vector2i(0, -1)))


## 同一个地点站了好几个人时，第 k 个人站哪：从地点那一格往外找第 k 个能走的格（不站在出口、门前格上）。
static func slot(area: String, pos: Vector2, k: int) -> Vector2:
	if k <= 0 or not TileMaps.has(area): return pos
	var key := "%s:%d,%d" % [area, int(pos.x), int(pos.y)]
	if not _slots.has(key):
		var avoid := {}
		for e in TileMaps.facts(area).get("exits", []):
			for c in e.cells:
				avoid[Vector2i(c)] = true
				avoid[Vector2i(c) + Vector2i(0, 1)] = true
		var start := _cell(pos)
		var seen := {start: true}
		var todo := [start]
		var found := []
		while not todo.is_empty() and found.size() < 48:  # 2026-11-15 地图-23：公园二十几个人轮回到同一格，放到 48 格
			var c: Vector2i = todo.pop_front()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if seen.has(n): continue
				seen[n] = true
				if not TileMaps.walkable(area, _center(n)): continue
				todo.append(n)
				if not avoid.has(n) and not _doorway(area, n): found.append(n)
		_slots[key] = found
	var cells: Array = _slots[key]
	if cells.is_empty(): return pos
	var c: Vector2i = cells[(k - 1) % cells.size()]
	return _center(c) + (pos - _center(_cell(pos)))
