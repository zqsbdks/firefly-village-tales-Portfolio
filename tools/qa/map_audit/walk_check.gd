extends SceneTree
## 地图走查（2026-11-15 全面检查·地图）：补 tools/qa/world_audit/world_audit.gd 没查的部分，挡路一律用游戏自己的判断
## World.walkable（主角走路 farm.gd 的 _walkable 最后就是它；农场带开局障碍物，关卡分清开、没清开两种）。主角是一个点、
## 按 x、y 分开挪，所以按格子上下左右连通就是能不能走到。查：
## 1. 每个落脚点：站不站得住、落地后这块地有没有别的出口门（死角）、落地是不是在出口里（一进来又被送走、来回弹）；
## 2. 每个门和出口来回对不对得上（A 走到 B，从 B 最近那个回 A 的门出口回来，落在 A 的哪里）；
## 3. 地图边上能走、又不是出口的格（走到边上看着像路却出不去）、一格宽的缝、只斜着挨着的两块地；
## 4. 点位在水里、在图外；新开档农场（开局障碍物都在）从出生点走不走得到家门、出货箱、出口；
## 5. 关卡都没清开时能走到哪些图、有没有绕过关卡的路；6. 自己家各级：门、楼梯、灶台、电视走不走得到。
## 用法：Godot_console --headless --path . --script res://tools/qa/map_audit/walk_check.gd [-- out=<目录>]
## 结果写进 <目录>/walk_check.md 和 walk_check.json（默认 .test_runs/qa_maps/）。只读，不改任何文件。

const TileMaps = preload("res://runtime/tile_maps.gd")
const World = preload("res://runtime/clear_world.gd")
const ClearMap = preload("res://runtime/clear_farm_map.gd")
const HomeLayout = preload("res://runtime/home_layout.gd")
const Defs = preload("res://tools/art/map_format/map_defs.gd")
const T := 16.0
const N4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var out_dir := "res://.test_runs/qa_maps/"
var issues := []
var notes := []
var grids := {}  # 图 -> {size, open, lab, sizes}（关卡全开）
var closed := {}  # 图 -> 同上（关卡都没开）
var arrivals := []  # {map, pos, from_map, exit}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
	call_deferred("_run")


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var gates: Array = World.GATES.keys()
	for id in TileMaps.MAPS:
		if id == "interior_demo": continue
		grids[id] = _grid(id, gates)
		closed[id] = _grid(id, [])
	_collect_arrivals()
	_check_arrivals()
	_check_round_trips()
	_check_edges()
	_check_points()
	_check_new_farm()
	_check_closed_gates()
	_check_home()
	_write()
	print("walk check: %d issues in %.1fs" % [issues.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)


# ---------------------------------------------------------------- 工具
func _issue(sev: String, map: String, cell: Variant, kind: String, text: String) -> void:
	issues.append({"sev": sev, "map": map, "cell": cell, "kind": kind, "text": text})


func _cell(pos: Vector2) -> Vector2i:
	return Vector2i((pos / T).floor())


func _center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * T


func _cs(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


func _grid(map: String, gates: Array) -> Dictionary:
	var f: Dictionary = TileMaps.facts(map)
	var size: Vector2i = f.size
	var open := PackedByteArray()
	open.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			open[y * size.x + x] = 1 if World.walkable(map, _center(Vector2i(x, y)), {}, gates, []) else 0
	var lab := PackedInt32Array()
	lab.resize(open.size())
	lab.fill(-1)
	var sizes := []
	for s in open.size():
		if open[s] == 0 or lab[s] >= 0: continue
		var id := sizes.size()
		var n := 0
		var todo := [s]
		lab[s] = id
		while not todo.is_empty():
			var i: int = todo.pop_back()
			n += 1
			var c := Vector2i(i % size.x, i / size.x)
			for d in N4:
				var m: Vector2i = c + d
				if m.x < 0 or m.y < 0 or m.x >= size.x or m.y >= size.y: continue
				var j := m.y * size.x + m.x
				if open[j] == 1 and lab[j] < 0:
					lab[j] = id
					todo.append(j)
		sizes.append(n)
	return {"size": size, "open": open, "lab": lab, "sizes": sizes}


func _lab(G: Dictionary, c: Vector2i) -> int:
	var size: Vector2i = G.size
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y: return -1
	return G.lab[c.y * size.x + c.x]


## 站在 pos 的人属于哪块地：这格能走就是这格；挡着就看四周（游戏只查要去的点，站在挡路格里也能往能走的邻格挪）。
func _lab_near(G: Dictionary, pos: Vector2) -> int:
	var c := _cell(pos)
	var l := _lab(G, c)
	if l >= 0: return l
	for d in N4:
		l = _lab(G, c + d)
		if l >= 0: return l
	return -1


## 这块地碰得到的门和出口（出口要站进格子，门站在门四周 12 单位内）。
func _ways_out(map: String, G: Dictionary, lab: int) -> Array:
	var out := []
	for e in TileMaps.facts(map).exits:
		if _touches(map, G, lab, e): out.append(e)
	return out


func _touches(map: String, G: Dictionary, lab: int, e: Dictionary) -> bool:
	if e.kind == "出口":
		for c in e.cells:
			if _lab(G, Vector2i(c)) == lab: return true
		return false
	var r := TileMaps.exit_rect(e).grow(12)
	var a := _cell(r.position) - Vector2i.ONE
	var b := _cell(r.end) + Vector2i.ONE
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var c := Vector2i(x, y)
			if _lab(G, c) == lab and r.has_point(_center(c)): return true
	return false


func _exit_label(map: String, e: Dictionary) -> String:
	return "%s 的%s“%s”（去 %s/%s）" % [map, e.kind, e.name, e.to, e.point]


# ---------------------------------------------------------------- 1. 落脚点
func _collect_arrivals() -> void:
	for m in grids:
		for e in TileMaps.facts(m).exits:
			var t := World.tile_target(e)
			if t.is_empty() or not grids.has(str(t.area)): continue
			arrivals.append({"map": str(t.area), "pos": Vector2(t.position), "from_map": m, "exit": e})


func _check_arrivals() -> void:
	var seen := {}
	for a in arrivals:
		var key := "%s|%s" % [a.map, _cs(_cell(a.pos))]
		if seen.has(key): continue
		seen[key] = true
		var G: Dictionary = grids[a.map]
		var c := _cell(a.pos)
		var who := _exit_label(a.from_map, a.exit)
		if _lab(G, c) < 0:
			if _lab_near(G, a.pos) < 0:
				_issue("致命", a.map, _cs(c), "落地就卡住", "%s 落在挡路格上，四周也没有能走的格：人卡死" % who)
				continue
			_issue("严重", a.map, _cs(c), "落脚点在挡路格上", "%s 落在挡路格上（人站进墙、水或摆设里，挪一步才出来）" % who)
		var lab := _lab_near(G, a.pos)
		var outs := _ways_out(a.map, G, lab)
		var real := outs.filter(func(e): return not World.tile_target(e).is_empty())
		var boat: bool = a.map == str(World.BOAT.area)
		if real.is_empty() and not boat:
			_issue("致命", a.map, _cs(c), "死角", "%s 落地的那块地（%d 格）没有能用的门或出口：进来出不去" % [who, int(G.sizes[lab])])
		for e in TileMaps.facts(a.map).exits:
			if e.kind == "出口" and TileMaps.exit_rect(e).has_point(a.pos):
				_issue("严重", a.map, _cs(c), "落在出口里", "%s 落在出口“%s”的格子里，一动就又被送走" % [who, e.name])


# ---------------------------------------------------------------- 2. 来回
func _check_round_trips() -> void:
	var far_in := []
	for a in arrivals:
		var e: Dictionary = a.exit
		var G: Dictionary = grids[a.map]
		var lab := _lab_near(G, a.pos)
		if lab < 0: continue
		var best = null
		var best_d := INF
		for r in _ways_out(a.map, G, lab):
			var t := World.tile_target(r)
			if t.is_empty() or str(t.area) != a.from_map: continue
			var d := TileMaps.exit_rect(r).get_center().distance_to(a.pos)
			if d < best_d:
				best_d = d
				best = r
		var who := _exit_label(a.from_map, e)
		if best == null:
			if not a.from_map in ["barn", "barn_big", "temple_haiden", "temple_honden", "temple_treasury"]:
				_issue("一般", a.map, _cs(_cell(a.pos)), "回不去原处", "%s 落地后，这块地没有回 %s 的门或出口（只能绕别的路回去）" % [who, a.from_map])
			continue
		if best_d > 4.5 * T:
			far_in.append("%s → 落在 %s %s，离回去的%s“%s”%.0f 格" % [who, a.map, _cs(_cell(a.pos)), best.kind, best.name, best_d / T])
		var back := World.tile_target(best)
		var q: Vector2 = back.position
		var src := TileMaps.exit_rect(e)
		var dist := src.grow(0.01).get_center().distance_to(q)
		# 落回来的点离原来的门、出口：门是门下一格，出口是旁边一两格；超过 4 格说明对错了
		var gap := maxf(0.0, maxf(absf(q.x - src.get_center().x) - src.size.x / 2.0, absf(q.y - src.get_center().y) - src.size.y / 2.0)) / T
		if gap > 4.0:
			_issue("一般", a.from_map, _cs(_cell(q)), "来回对不上", "%s 去了 %s，从那边最近的%s“%s”回来落在 %s，离原来的门/出口 %.0f 格" % [who, a.map, best.kind, best.name, _cs(_cell(q)), gap])
	for s in far_in:
		_issue("细节", "", null, "落脚点离回去的门远", s)


# ---------------------------------------------------------------- 3. 地图边、窄缝
func _check_edges() -> void:
	for m in grids:
		var G: Dictionary = grids[m]
		var size: Vector2i = G.size
		var f: Dictionary = TileMaps.facts(m)
		var exit_cells := {}
		for e in f.exits:
			for c in e.cells: exit_cells[Vector2i(c)] = true
		var reach := _reached_labels(m, G)
		# 边上能走、又不是出口的格（连成段）
		var runs := []
		var run := []
		var border := []
		for x in size.x: border.append(Vector2i(x, 0))
		for y in range(1, size.y): border.append(Vector2i(size.x - 1, y))
		for x in range(size.x - 2, -1, -1): border.append(Vector2i(x, size.y - 1))
		for y in range(size.y - 2, 0, -1): border.append(Vector2i(0, y))
		for c in border:
			var l := _lab(G, c)
			var near_exit := false
			for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if exit_cells.has(c + d): near_exit = true
			if l >= 0 and reach.has(l) and not near_exit: run.append(c)
			elif not run.is_empty():
				runs.append(run)
				run = []
		if not run.is_empty(): runs.append(run)
		for r in runs:
			var g: Dictionary = Defs.GROUND[f.ground[r[0].y * size.x + r[0].x]] if f.ground[r[0].y * size.x + r[0].x] < Defs.GROUND.size() else {}
			var pathy := str(g.get("id", "")) in ["path", "dirt", "stone_path", "road", "plank", "deck", "sand_path", "paving"] or "路" in str(g.get("name", ""))
			var sev := "一般" if pathy and r.size() >= 2 else "细节"
			_issue(sev, m, "%s～%s" % [_cs(r[0]), _cs(r[r.size() - 1])], "走到地图边上", "%d 格能走到地图最边上、又不是出口（地面：%s）：看着像能出去，走过去被看不见的边挡住" % [r.size(), g.get("name", "?")])
		# 一格宽的缝（左右或上下都挡、走得到）、只斜着挨着的两块能走的地
		var slits := []
		var diag := []
		var interior: bool = World.AREAS.get(m, {}).get("interior", false)
		for y in range(1, size.y - 1):
			for x in range(1, size.x - 1):
				var c := Vector2i(x, y)
				var l := _lab(G, c)
				if l < 0 or not reach.has(l): continue
				var lr := _lab(G, c + Vector2i(-1, 0)) < 0 and _lab(G, c + Vector2i(1, 0)) < 0
				var ud := _lab(G, c + Vector2i(0, -1)) < 0 and _lab(G, c + Vector2i(0, 1)) < 0
				if (lr and not ud) or (ud and not lr):
					# 只记两头都通开阔地的缝：缝两端各再走一格还能走
					var dd := Vector2i(0, 1) if lr else Vector2i(1, 0)
					if _lab(G, c + dd) >= 0 and _lab(G, c - dd) >= 0: slits.append(c)
				for d in [Vector2i(1, 1), Vector2i(-1, 1)]:
					var o: Vector2i = c + d
					if _lab(G, o) >= 0 and _lab(G, Vector2i(o.x, c.y)) < 0 and _lab(G, Vector2i(c.x, o.y)) < 0:
						diag.append(c)
		if not slits.is_empty() and not interior:
			notes.append("%s：一格宽的缝 %d 处（例：%s）" % [m, slits.size(), "、".join(slits.slice(0, 6).map(func(c): return _cs(c)))])
		if not diag.is_empty():
			var bad := []
			for c in diag:
				# 斜对角两块是不是同一块：不是同一块才是“看着连着却走不过去”
				var l1 := _lab(G, c)
				for d in [Vector2i(1, 1), Vector2i(-1, 1)]:
					var l2 := _lab(G, c + d)
					if l2 >= 0 and l2 != l1 and _lab(G, Vector2i(c.x + d.x, c.y)) < 0 and _lab(G, Vector2i(c.x, c.y + d.y)) < 0: bad.append(c)
			if not bad.is_empty():
				_issue("一般", m, _cs(bad[0]), "斜角走不过去", "%d 处两块能走的地只斜着挨着（主角不能斜穿两块挡路的角）：%s" % [bad.size(), "、".join(bad.slice(0, 6).map(func(c): return _cs(c)))])


## 从任何落脚点、出生点、进门点走得到的块。
func _reached_labels(m: String, G: Dictionary) -> Dictionary:
	var out := {}
	for a in arrivals:
		if a.map == m:
			var l := _lab_near(G, a.pos)
			if l >= 0: out[l] = true
	var pts: Dictionary = TileMaps.facts(m).points
	if m == "farm": out[_lab_near(G, ClearMap.SPAWN)] = true
	if pts.has("进门"): out[_lab_near(G, pts["进门"])] = true
	if m == str(World.BOAT.area):
		for e in ["dock", "island"]:
			var l := _lab_near(G, World.boat_at(e))
			if l >= 0: out[l] = true
	return out


# ---------------------------------------------------------------- 4. 点位
const WATER_OK := ["钓", "码头", "汤", "泉", "船", "水", "桥", "栈", "瀑", "洗", "浮", "岛", "滩", "浪", "鱼", "礁", "池"]


func _check_points() -> void:
	for m in grids:
		var f: Dictionary = TileMaps.facts(m)
		var size: Vector2i = f.size
		for pname in f.points:
			var pos: Vector2 = f.points[pname]
			var c := _cell(pos)
			if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
				_issue("一般", m, _cs(c), "点位在图外", "点位“%s”在地图外面" % pname)
				continue
			var w: int = f.water[c.y * size.x + c.x]
			if w > 0:
				var ok := false
				for k in WATER_OK:
					if k in str(pname): ok = true
				if "烟囱" in pname or "热气" in pname or "灯" in pname or "光" in pname: ok = true
				if not ok: _issue("一般", m, _cs(c), "点位在水里", "点位“%s”在%s里" % [pname, TileMaps.WATER_KINDS[w - 1]])
	for id in ClearMap.SITES:
		var s: Dictionary = ClearMap.SITES[id]
		var area := str(s.area)
		if not grids.has(area): continue
		if TileMaps.water_kind_at(area, Vector2(s.position[0], s.position[1])) != "" and not "fish" in id and not "boat" in id:
			_issue("一般", area, _cs(_cell(Vector2(s.position[0], s.position[1]))), "互动点在水里", "店/设施“%s”的位置在水面上" % s.name)


# ---------------------------------------------------------------- 新开档的农场（开局障碍物都在）
func _check_new_farm() -> void:
	var G: Dictionary = grids["farm"]
	var lab := _lab_near(G, ClearMap.SPAWN)
	if lab < 0:
		_issue("致命", "farm", _cs(_cell(ClearMap.SPAWN)), "出生点挡路", "新开档农场的出生点四周都挡着")
		return
	var pts: Dictionary = TileMaps.facts("farm").points
	var want := []
	for k in pts:
		if "烟囱" in k or "光" in k or "热气" in k: continue
		want.append(k)
	var miss := []
	for k in want:
		var c := _cell(pts[k])
		var ok := false
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if _lab(G, c + Vector2i(dx, dy)) == lab: ok = true
		if not ok: miss.append("%s(%s)" % [k, _cs(c)])
	var outs := _ways_out("farm", G, lab)
	notes.append("新开档农场（开局障碍物都在）出生点那块地 %d 格，碰得到的门和出口 %d 个：%s" % [int(G.sizes[lab]), outs.size(), "、".join(outs.map(func(e): return "%s→%s" % [e.name, e.to]))])
	if not miss.is_empty():
		_issue("一般", "farm", null, "开局走不到的农场点位", "新开档时从出生点 2 格内够不着的农场点位（多半被开局的树石草挡住，清掉才行）：%s" % "、".join(miss))


# ---------------------------------------------------------------- 5. 关卡都没清开
func _check_closed_gates() -> void:
	var reached := {}
	var todo := []
	var seed := func(map: String, pos: Vector2):
		if not closed.has(map): return
		var l := _lab_near(closed[map], pos)
		if l < 0: return
		var key := "%s#%d" % [map, l]
		if reached.has(key): return
		reached[key] = true
		todo.append([map, l])
	seed.call("farm", ClearMap.SPAWN)
	while not todo.is_empty():
		var cur: Array = todo.pop_back()
		for e in TileMaps.facts(cur[0]).exits:
			if not _touches(cur[0], closed[cur[0]], cur[1], e): continue
			var t := World.tile_target(e)
			if t.is_empty() or not closed.has(str(t.area)): continue
			if World.gate_for(str(t.area)) != "" and World.gate_for(str(cur[0])) == "": continue  # 进关卡后的图要先清开（travel_tile 报 gate_locked）
			seed.call(str(t.area), Vector2(t.position))
	var maps := {}
	for k in reached: maps[str(k).get_slice("#", 0)] = true
	var gated := {}
	for gid in World.GATES:
		for a in World.GATES[gid].opens: gated[a] = gid
	var leak := []
	var lost := []
	for m in closed:
		if gated.has(m) and maps.has(m): leak.append(m)
		if not gated.has(m) and not maps.has(m) and not m in ["barn", "barn_big", "temple_haiden", "temple_honden", "temple_treasury"]:
			# 关卡后面图里的屋子也算关着
			var inside := false
			for e in arrivals:
				if e.map == m and gated.has(e.from_map): inside = true
			if not inside: lost.append(m)
	notes.append("关卡都没清开时，从农场走得到 %d 张图" % maps.size())
	if not leak.is_empty():
		_issue("严重", "", null, "绕过关卡", "关卡没清开也走得到：%s" % "、".join(leak))
	if not lost.is_empty():
		_issue("严重", "", null, "关卡没开时走不到的图", "这些图不在关卡后面，关卡没开时却走不到：%s" % "、".join(lost))
	# 关卡没开时，关卡那几格挡不挡得住：关卡两边要分成两块
	for gid in World.GATES:
		var g: Dictionary = World.GATES[gid]
		if g.has("exit_to"): continue
		var G: Dictionary = closed[g.area]
		var labs := {}
		for r in g.cells:
			for y in range(r[1] - 1, r[1] + r[3] + 1):
				for x in range(r[0] - 1, r[0] + r[2] + 1):
					var l := _lab(G, Vector2i(x, y))
					if l >= 0: labs[l] = true
		if labs.size() < 2:
			_issue("严重", str(g.area), _cs(Vector2i(g.cells[0][0], g.cells[0][1])), "关卡挡不住", "关卡“%s”没清开时两边是同一块地（绕得过去）" % g.name)


# ---------------------------------------------------------------- 6. 自己家
func _check_home() -> void:
	for level in World.HOME_LEVELS:
		for area in ["home", HomeLayout.UPSTAIRS]:
			var size := HomeLayout.size(level, area)
			if size == Vector2i.ZERO: continue
			var open := {}
			for y in size.y:
				for x in size.x:
					if HomeLayout.walkable(level, area, _center(Vector2i(x, y))): open[Vector2i(x, y)] = true
			var start: Vector2 = HomeLayout.arrive(level) if area == "home" else HomeLayout.stairs_arrive(level, area)
			if start == Vector2.ZERO and area != "home": continue
			var seen := {}
			var todo := []
			var c0 := _cell(start)
			if not open.has(c0):
				_issue("严重", "home", _cs(c0), "家里落脚点挡路", "房子 %d 级 %s 进来的落脚点在挡路格上" % [level, area])
				for d in N4:
					if open.has(c0 + d): c0 += d; break
			if not open.has(c0): continue
			seen[c0] = true
			todo.append(c0)
			while not todo.is_empty():
				var c: Vector2i = todo.pop_back()
				for d in N4:
					var n: Vector2i = c + d
					if open.has(n) and not seen.has(n):
						seen[n] = true
						todo.append(n)
			var near := func(r: Rect2, reach: float) -> bool:
				for c in seen:
					if r.grow(reach).has_point(_center(c)): return true
				return false
			var miss := []
			if area == "home" and not near.call(HomeLayout.door_rect(level), 12.0): miss.append("门")
			var st := HomeLayout.stairs_rect(level, area)
			if st.size != Vector2.ZERO and not near.call(st, 12.0): miss.append("楼梯")
			for s in HomeLayout.stoves(level, area):
				if s is Rect2 and not near.call(s, HomeLayout.STOVE_REACH): miss.append("灶台")
			if area == "home" and not near.call(HomeLayout.tv(level), HomeLayout.TV_REACH): miss.append("电视")
			var stuck := open.size() - seen.size()
			notes.append("自己家 %d 级 %s：能走 %d 格，从进门点走得到 %d 格" % [level, area, open.size(), seen.size()])
			if not miss.is_empty(): _issue("严重", "home", null, "家里走不到", "房子 %d 级 %s 从进门点走不到：%s" % [level, area, "、".join(miss)])
			if stuck > 0: _issue("细节", "home", null, "家里围死的空地", "房子 %d 级 %s 有 %d 格能走但从进门点走不到" % [level, area, stuck])


# ---------------------------------------------------------------- 输出
func _write() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var order := {"致命": 0, "严重": 1, "一般": 2, "细节": 3}
	issues.sort_custom(func(a, b): return order[a.sev] < order[b.sev] if a.sev != b.sev else str(a.map) < str(b.map))
	var md := ["# 地图走查（walk_check.gd）", "", "| 严重度 | 类别 | 地图 | 格 | 说明 |", "| --- | --- | --- | --- | --- |"]
	for i in issues:
		md.append("| %s | %s | %s | %s | %s |" % [i.sev, i.kind, i.map, str(i.cell) if i.cell != null else "", str(i.text).replace("|", "／")])
	md.append("")
	md.append("## 统计")
	for n in notes: md.append("- " + n)
	var f := FileAccess.open(out_dir.path_join("walk_check.md"), FileAccess.WRITE)
	f.store_string("\n".join(md) + "\n")
	f = FileAccess.open(out_dir.path_join("walk_check.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"issues": issues, "notes": notes}, "  "))
