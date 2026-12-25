extends SceneTree
## 地图与世界自动检查（2026-11-11，“地图与世界”会话）：按场景读出的挡路表（tile_maps.gd 的 facts）查
## 1. 从农场出生点出发（关卡全清开），能走到哪些图、每张图里哪些能走的格走不到（被围死的空地）；
## 2. 每个出口、门能不能走到，去处接没接上，落脚点能不能站、会不会一落地就踩进出口；
## 3. 店、告示、捕虫点、采集点、遗址木牌、线索点、关卡、旧船、村民地点、节日站位、钓鱼的水面够不够得着；
## 4. 56 名村民每天的路线（四季 × 七种天气 × 一周七天，加上节日）能不能走通、会不会站进挡路格、几个人挤在同一格。
## 用法：Godot_console --headless --path . --script res://tools/qa/world_audit/world_audit.gd [-- out=<目录>]
## 结果写进 <目录>/world_audit.json 和 world_audit.md（默认 reports/world_audit_20261111/auto/）。只读，不改任何文件。

const TileMaps = preload("res://runtime/tile_maps.gd")
const World = preload("res://runtime/clear_world.gd")
const ClearMap = preload("res://runtime/clear_farm_map.gd")
const Routes = preload("res://runtime/villager_routes.gd")
const Villagers = preload("res://runtime/villagers.gd")
const MainStory = preload("res://runtime/main_story.gd")
const Schedule = preload("res://core/villager_schedule.gd")
const Economy = preload("res://runtime/economy_rules.gd")
const T := 16.0
const N4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const SKIP_MAPS := ["interior_demo"]
## 进去靠命令、不靠门的图：从它们的“进门”点算起（牧棚从畜栏窗口进，三殿从修复木牌进）。
const SPECIAL_ENTRY := ["barn", "barn_big", "temple_haiden", "temple_honden", "temple_treasury"]

var out_dir := "res://reports/world_audit_20261111/auto/"
var issues := []
var labels := {}  # 图 -> {label: PackedInt32Array, sizes: Array, size: Vector2i, open: PackedByteArray}
var reached := {}  # "图#连通块" -> true
var stats := {}
var notes := []  # 不算问题、给人看的统计（绕路、村民每天走多远），写在结果末尾
var commute := {}  # 村民编号 -> {total, n, max, runs, run_days, max_leg}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
	call_deferred("_run")


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	for id in TileMaps.MAPS:
		if not id in SKIP_MAPS: _label(id, true)
	print("检查：_walk_world %.0f 秒" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_walk_world()
	print("检查：_check_maps %.0f 秒" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_check_maps()
	print("检查：_check_spots %.0f 秒" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_check_spots()
	print("检查：_check_water %.0f 秒" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_check_water()
	print("检查：_check_closed_gates %.0f 秒" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_check_closed_gates()
	print("检查：_check_villagers %.0f 秒" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_check_villagers()
	_check_detours()
	stats.seconds = (Time.get_ticks_msec() - t0) / 1000.0
	_write()
	print("world audit: %d issues (%s) in %.1fs" % [issues.size(), _count_by_sev(), stats.seconds])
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


## 一张图的能走表（open[i]=1 能走），关卡清开时关卡格也能走；按上下左右连通标号（玩家按 x、y 分开挪，斜着穿不过两块挡路的角）。
func _label(map: String, gates_open: bool) -> Dictionary:
	var f: Dictionary = TileMaps.facts(map)
	var size: Vector2i = f.size
	var open := PackedByteArray()
	open.resize(size.x * size.y)
	for i in open.size(): open[i] = 1 if f.blocked[i] == 0 else 0
	if gates_open:
		for gid in World.GATES:
			var g: Dictionary = World.GATES[gid]
			if g.area != map: continue
			for r in g.cells:
				for y in range(r[1], r[1] + r[3]):
					for x in range(r[0], r[0] + r[2]):
						if x >= 0 and y >= 0 and x < size.x and y < size.y: open[y * size.x + x] = 1
	var lab := PackedInt32Array()
	lab.resize(open.size())
	lab.fill(-1)
	var sizes := []
	for start in open.size():
		if open[start] == 0 or lab[start] >= 0: continue
		var id := sizes.size()
		var n := 0
		var todo := [start]
		lab[start] = id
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
	var out := {"label": lab, "sizes": sizes, "size": size, "open": open}
	if gates_open: labels[map] = out
	return out


func _lab_at(map: String, c: Vector2i, L: Dictionary = {}) -> int:
	if L.is_empty(): L = labels.get(map, {})
	if L.is_empty(): return -1
	var size: Vector2i = L.size
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y: return -1
	return L.label[c.y * size.x + c.x]


func _is_reached(map: String, c: Vector2i) -> bool:
	var l := _lab_at(map, c)
	return l >= 0 and reached.has("%s#%d" % [map, l])


## 门、出口从哪几个连通块碰得到：出口要站进格子里（格子本身能走），门是站在门格四周 8 格里（tile_door_at 放宽 12 单位）。
func _touch_labels(map: String, e: Dictionary, L: Dictionary = {}) -> Array:
	var out := []
	for c in e.cells:
		var cc := Vector2i(c)
		var around := [cc] if e.kind == "出口" else [cc + Vector2i(0, 1), cc + Vector2i(0, -1), cc + Vector2i(1, 0), cc + Vector2i(-1, 0), cc + Vector2i(1, 1), cc + Vector2i(-1, 1), cc + Vector2i(1, -1), cc + Vector2i(-1, -1)]
		for a in around:
			var l := _lab_at(map, a, L)
			if l >= 0 and not l in out: out.append(l)
	return out


# ---------------------------------------------------------------- 1. 全世界走一遍
func _walk_world() -> void:
	var todo := []
	var seed := func(map: String, pos: Vector2):
		var l := _lab_at(map, _cell(pos))
		if l < 0: return
		var key := "%s#%d" % [map, l]
		if not reached.has(key):
			reached[key] = true
			todo.append([map, l])
	seed.call("farm", ClearMap.SPAWN)
	for m in SPECIAL_ENTRY:
		if TileMaps.has(m) and TileMaps.facts(m).points.has("进门"): seed.call(m, TileMaps.facts(m).points["进门"])
	# 自己家（色块室内）出门落在农场
	seed.call("farm", World.exit_arrive("home_to_farm"))
	while not todo.is_empty():
		var cur: Array = todo.pop_back()
		var map: String = cur[0]
		var lab: int = cur[1]
		for e in TileMaps.facts(map).exits:
			if not lab in _touch_labels(map, e): continue
			var t := World.tile_target(e)
			if t.is_empty() or not TileMaps.has(str(t.area)): continue
			seed.call(str(t.area), Vector2(t.position))
		if map == str(World.BOAT.area):
			for a in ["dock", "island"]:
				if _near_reach(map, World.boat_at(a), World.BOAT_REACH, lab):
					seed.call(map, World.boat_at("island" if a == "dock" else "dock"))
	var maps_reached := {}
	for k in reached: maps_reached[str(k).get_slice("#", 0)] = true
	stats.maps_total = labels.size()
	stats.maps_reached = maps_reached.size()
	for m in labels:
		if not maps_reached.has(m): _issue("严重", m, null, "走不到的图", "从农场出发（关卡全清开）走不到这张图")


## pos 周围 reach 以内有没有属于 lab 这一块的能走格。
func _near_reach(map: String, pos: Vector2, reach: float, lab: int) -> bool:
	var c := _cell(pos)
	var r := int(ceil(reach / T)) + 1
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cc := c + Vector2i(dx, dy)
			if _lab_at(map, cc) == lab and _center(cc).distance_to(pos) <= reach: return true
	return false


## pos 周围 reach 以内有没有走得到的能走格（返回最近那格，没有为 null）。
func _reachable_near(map: String, pos: Vector2, reach: float) -> Variant:
	var c := _cell(pos)
	var r := int(ceil(reach / T)) + 1
	var best: Variant = null
	var best_d := INF
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cc := c + Vector2i(dx, dy)
			var d := _center(cc).distance_to(pos)
			if d <= reach and d < best_d and _is_reached(map, cc):
				best = cc
				best_d = d
	return best


# ---------------------------------------------------------------- 2. 每张图：门、出口、落脚点、围死的空地
func _check_maps() -> void:
	# 哪些点被别的图当落脚点
	var arrivals := {}
	for m in labels:
		for e in TileMaps.facts(m).exits:
			var t := World.tile_target(e)
			if t.is_empty() or not TileMaps.has(str(t.area)): continue
			var key := str(t.area)
			if not arrivals.has(key): arrivals[key] = {}
			arrivals[key][str(e.point)] = "%s 的%s %s" % [m, e.kind, e.name]
	var links := {}
	for m in labels:
		var f: Dictionary = TileMaps.facts(m)
		var L: Dictionary = labels[m]
		for e in f.exits:
			var t := World.tile_target(e)
			var c0 := Vector2i(e.cells[0])
			if t.is_empty():
				# 门后还没有屋子的门按互动键提示“门锁着”（World.tile_shut_door_at，2026-11-11），只算提醒；出口对不上才是问题
				if e.kind == "门":
					_issue("低", m, _cs(c0), "门后没有屋子", "门“%s”写的去处是 %s，还没有这间室内（按互动键提示门锁着）" % [e.name, e.to])
				else:
					_issue("中", m, _cs(c0), "去处没接上", "出口“%s”写的去处是 %s / %s，世界里对不上（走上去没反应）" % [e.name, e.to, e.point])
			else:
				links["%s>%s" % [m, t.area]] = true
			var touch := _touch_labels(m, e)
			var ok := false
			for l in touch:
				if reached.has("%s#%d" % [m, l]): ok = true
			if not ok:
				var why := "门四周没有能走的格" if e.kind == "门" and touch.is_empty() else ("出口的格子全挡着" if touch.is_empty() else "能碰到它的那块地从入口走不过去")
				_issue("严重", m, _cs(c0), "走不到的门或出口", "%s“%s”（去 %s）走不到：%s" % [e.kind, e.name, e.to, why])
			if e.kind == "门":
				var below := c0 + Vector2i(0, 1)
				if _lab_at(m, below) < 0:
					_issue("中", m, _cs(below), "门前一格挡着", "门“%s”下面一格挡路，村民找路会改用门上一格（在屋里）而走不通" % e.name)
		# 落脚点
		for pname in arrivals.get(m, {}):
			var pos: Variant = f.points.get(pname)
			if not pos is Vector2:
				pos = null
				var extra: Variant = World.EXTRA_POINTS.get(m, {}).get(pname)
				if extra is Array: pos = Vector2(extra[0], extra[1]) * T
			if pos == null: continue
			var c := _cell(pos)
			if _lab_at(m, c) < 0:
				_issue("严重", m, _cs(c), "落脚点挡路", "落脚点“%s”（%s 进来）站在挡路格上" % [pname, arrivals[m][pname]])
			for e in f.exits:
				if e.kind == "出口" and TileMaps.exit_rect(e).has_point(pos):
					_issue("中", m, _cs(c), "落脚点在出口里", "落脚点“%s”在出口“%s”的格子里，进来就可能又被送出去" % [pname, e.name])
		# 围死的空地：能走、但从入口走不到的格
		var stuck := 0
		var pockets := []
		var size: Vector2i = L.size
		for l in L.sizes.size():
			if reached.has("%s#%d" % [m, l]): continue
			stuck += int(L.sizes[l])
			pockets.append(l)
		if stuck > 0:
			var boxes := {}
			for i in L.label.size():
				var l: int = L.label[i]
				if l < 0 or not l in pockets: continue
				var c := Vector2i(i % size.x, i / size.x)
				if not boxes.has(l): boxes[l] = Rect2i(c, Vector2i.ONE)
				else: boxes[l] = boxes[l].expand(c).expand(c + Vector2i.ONE)
			var big := []
			for l in pockets:
				var b: Rect2i = boxes[l]
				big.append([int(L.sizes[l]), b])
			big.sort_custom(func(a, b): return a[0] > b[0])
			for row in big:
				var b: Rect2i = row[1]
				var inside := []
				for pname in f.points:
					if b.has_point(_cell(f.points[pname])) and _lab_at(m, _cell(f.points[pname])) >= 0 and not reached.has("%s#%d" % [m, _lab_at(m, _cell(f.points[pname]))]): inside.append(pname)
				var sev := "严重" if not inside.is_empty() else ("中" if row[0] >= 6 else "低")
				_issue(sev, m, "%d,%d～%d,%d" % [b.position.x, b.position.y, b.end.x - 1, b.end.y - 1], "围死的空地", "%d 格能走但从入口走不进去%s" % [row[0], ("，里面有点位：" + "、".join(inside)) if not inside.is_empty() else ""])
		stats["stuck_" + m] = stuck
		# 不是落脚点的点位（地点、站位）站不站得住、走不走得到
		for pname in f.points:
			if arrivals.get(m, {}).has(pname): continue
			if "烟囱" in pname or "灯" in pname or "光" in pname or "热气" in pname: continue
			var c := _cell(f.points[pname])
			if Routes.villager_only(m).has(c): continue  # 温泉的泡汤处：水格，只有村民能站
			if _lab_at(m, c) < 0:
				if _reachable_near(m, f.points[pname], 40.0) == null:
					_issue("中", m, _cs(c), "点位够不着", "点位“%s”在挡路格上，40 单位内也没有走得到的格" % pname)
				else:
					_issue("低", m, _cs(c), "点位挡路", "点位“%s”在挡路格上（人站不上去，旁边够得着）" % pname)
			elif not _is_reached(m, c):
				pass  # 已在“围死的空地”里列出
	# 单向的通路：A 能去 B，B 没有回 A 的出口
	for k in links:
		var a: String = str(k).get_slice(">", 0)
		var b: String = str(k).get_slice(">", 1)
		if b == "home": continue
		if not links.has("%s>%s" % [b, a]) and not (a in SPECIAL_ENTRY or b in SPECIAL_ENTRY):
			_issue("低", a, null, "单向通路", "%s 能走到 %s，%s 没有回 %s 的门或出口" % [a, b, b, a])


# ---------------------------------------------------------------- 3. 能互动的点
func _spot(label: String, area: String, pos: Vector2, reach: float, stand := false) -> void:
	if area == "" or not labels.has(area): return
	stats.spots = int(stats.get("spots", 0)) + 1
	var c := _cell(pos)
	if stand and _lab_at(area, c) < 0 and not Routes.villager_only(area).has(c):
		_issue("中", area, _cs(c), "站在挡路格", "%s 的位置在挡路格上（人会站进墙、水或摆设里）" % label)
	if _reachable_near(area, pos, reach) == null:
		var near: Variant = _reachable_near(area, pos, reach + 48.0)
		_issue("严重", area, _cs(c), "够不着的互动点", "%s：%d 单位内没有走得到的格%s" % [label, int(reach), "（再远 3 格才有）" if near != null else ""])


func _check_spots() -> void:
	for id in ClearMap.SITES:
		var s: Dictionary = ClearMap.SITES[id]
		_spot("店/设施“%s”" % s.name, str(s.area), Vector2(s.position[0], s.position[1]), float(s.reach))
	for s in [ClearMap.ORDER_BOARD, ClearMap.TEMPLE_SITE, ClearMap.OLD_MINE_SITE]:
		_spot("“%s”" % s.name, str(s.area), Vector2(s.position[0], s.position[1]), float(s.reach))
	for id in ClearMap.NPC_SPOTS:
		var s: Array = ClearMap.NPC_SPOTS[id]
		_spot("村民站位 %s" % id, str(s[0]), Vector2(s[1], s[2]), ClearMap.NPC_REACH, true)
	for id in MainStory.RUINS:
		_spot("惊蛰宫修复木牌“%s”" % MainStory.RUINS[id].name, MainStory.RUIN_AREA, MainStory.board_at(id), MainStory.REACH)
	for id in MainStory.LORE:
		var l: Dictionary = MainStory.LORE[id]
		if l.has("area") and l.has("at"): _spot("线索“%s”" % l.title, str(l.area), MainStory.lore_at(id), MainStory.REACH)
	for gid in World.GATES:
		var g: Dictionary = World.GATES[gid]
		var r: Array = g.cells[0]
		_spot("关卡“%s”" % g.name, str(g.area), (Vector2(r[0], r[1]) + Vector2(r[2], r[3]) / 2.0) * T, World.GATE_REACH + T * maxf(r[2], r[3]) / 2.0)
	for a in ["dock", "island"]:
		_spot("天镜湖旧船（%s）" % a, str(World.BOAT.area), World.boat_at(a), World.BOAT_REACH)
	# 每天随机的捕虫点、采集点、草丛、石块、积水：一年 112 天每天都查
	var bad := {}
	var checked := 0
	for day in range(1, 113):
		ClearMap.daily_context(0, day)
		for m in labels:
			var g: Dictionary = ClearMap.daily_groups(m)
			for kind in g:
				for id in g[kind]:
					var pos: Vector2 = ClearMap._daily(kind, id, m, Vector2(-999, -999))
					if pos.x < 0: continue
					checked += 1
					var reach := ClearMap.CAPTURE_REACH if kind == "capture" else 30.0
					if _reachable_near(m, pos, reach) == null:
						var key := "%s|%s" % [m, _cs(_cell(pos))]
						if not bad.has(key): bad[key] = {"map": m, "cell": _cs(_cell(pos)), "kind": kind, "days": []}
						bad[key].days.append(day)
	stats.daily_spots_checked = checked
	for k in bad:
		var b: Dictionary = bad[k]
		_issue("中", b.map, b.cell, "每天随机点刷在走不到的地方", "%s 点有 %d 天刷在这格（第 %s 天），走不到" % [b.kind, b.days.size(), ",".join(b.days.slice(0, 5).map(func(x): return str(x)))])
	# 村民地点（日程站的地方）
	var cfg: Dictionary = Villagers.config()
	for pid in cfg.places:
		var p: Dictionary = cfg.places[pid]
		if str(p.get("area", "")) == "" or not p.has("at"): continue
		_spot("村民地点“%s”" % pid, str(p.area), Vector2(p.at[0], p.at[1]), ClearMap.NPC_REACH, true)
	# 节日站位和会场
	var fests: Dictionary = cfg.festivals.duplicate()
	fests.merge(cfg.special_festivals)
	for fid in fests:
		var f: Dictionary = fests[fid]
		var lists := [f.get("phases", [])]
		for v in f.get("variants", []): lists.append(v.get("phases", []))
		var seen := {}
		for phases in lists:
			for ph in phases:
				for npc in ph.get("positions", {}):
					var q: Array = ph.positions[npc]
					var key := "%s|%s|%d|%d" % [fid, q[0], int(q[1]), int(q[2])]
					if seen.has(key): continue
					seen[key] = true
					_spot("%s %s 的站位" % [f.name, Villagers.name_of(npc)], str(q[0]), Vector2(q[1], q[2]), ClearMap.NPC_REACH, true)
					if q.size() > 4 and q[4] is Array:
						for w in q[4]:
							if _lab_at(str(q[0]), _cell(Vector2(w[0], w[1]))) < 0:
								_issue("中", str(q[0]), _cs(_cell(Vector2(w[0], w[1]))), "站在挡路格", "%s %s 来回走的点在挡路格上" % [f.name, Villagers.name_of(npc)])


# ---------------------------------------------------------------- 钓鱼：每片水够不够得着
func _check_water() -> void:
	for m in World.FISHING_POOLS:
		if not labels.has(m): continue
		var f: Dictionary = TileMaps.facts(m)
		var size: Vector2i = f.size
		var seen := PackedByteArray()
		seen.resize(size.x * size.y)
		for start in size.x * size.y:
			if f.water[start] == 0 or seen[start] == 1: continue
			var cells := []
			var todo := [start]
			seen[start] = 1
			while not todo.is_empty():
				var i: int = todo.pop_back()
				cells.append(i)
				var c := Vector2i(i % size.x, i / size.x)
				for d in N4:
					var n: Vector2i = c + d
					if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y: continue
					var j := n.y * size.x + n.x
					if f.water[j] != 0 and seen[j] == 0:
						seen[j] = 1
						todo.append(j)
			if cells.size() < 4: continue
			var ok := false
			for i in cells:
				var c := Vector2i(i % size.x, i / size.x)
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						if _is_reached(m, c + Vector2i(dx, dy)): ok = true
				if ok: break
			if not ok:
				var c0 := Vector2i(cells[0] % size.x, cells[0] / size.x)
				_issue("中", m, _cs(c0), "钓不到的水", "一片 %d 格的水，岸边两格内没有走得到的格" % cells.size())


# ---------------------------------------------------------------- 关卡没开时：只有那 6 张图走不到
func _check_closed_gates() -> void:
	var closed := {}
	for m in labels: closed[m] = _label(m, false)
	var seen := {}
	var todo := []
	var push := func(map: String, pos: Vector2):
		var l := _lab_at(map, _cell(pos), closed[map])
		if l < 0: return
		var key := "%s#%d" % [map, l]
		if seen.has(key): return
		seen[key] = true
		todo.append([map, l])
	push.call("farm", ClearMap.SPAWN)
	while not todo.is_empty():
		var cur: Array = todo.pop_back()
		for e in TileMaps.facts(cur[0]).exits:
			if not cur[1] in _touch_labels(cur[0], e, closed[cur[0]]): continue
			var t := World.tile_target(e)
			if t.is_empty() or not TileMaps.has(str(t.area)): continue
			# 石门是出口：没开时进不去
			var locked := false
			for gid in World.GATES:
				if World.GATES[gid].get("exit_to", "") == str(t.area) and World.GATES[gid].area == cur[0]: locked = true
			if not locked: push.call(str(t.area), Vector2(t.position))
	var maps := {}
	for k in seen: maps[str(k).get_slice("#", 0)] = true
	var expect := World.unlocked_maps(World.GATES.keys())
	var missing := []
	for m in labels:
		if World.AREAS.get(m, {}).get("interior", false) or m in SPECIAL_ENTRY: continue
		if not maps.has(m) and not m in expect: missing.append(m)
		if maps.has(m) and m in expect: _issue("严重", m, null, "关卡没挡住", "关卡还没清开就能走进这张图")
	for m in missing: _issue("严重", m, null, "开局走不到", "关卡都没开时这张开局就该能去的图走不到")
	stats.maps_open_at_start = maps.size()


# ---------------------------------------------------------------- 4. 村民路线
func _check_villagers() -> void:
	var v = Villagers.new()
	if not v.configure().ok:
		_issue("严重", "", null, "村民资料", "村民日程资料读不进来")
		return
	var cfg: Dictionary = Villagers.config()
	var fails := {}
	var stand_bad := {}
	var crowd := {}
	var walk_bad := {}
	var plans := 0
	var checked_routes := {}
	var unlocked_all: Array = World.unlocked_maps(World.GATES.keys())
	var contexts := []
	for si in 4:
		var season: String = Schedule.SEASONS[si]
		for wd in 7:
			for w in Schedule.WEATHER:
				if season != "winter" and w == "snow": continue
				# 用第 si 季第 8～14 天（避开节日：节日另算），weekday = (day-1)%7
				var day := si * 28 + 8 + wd
				# flags：周六早市要完成风物志天时篇才开（会话的 _village_facts 给 saturday_market），按开了算
				contexts.append({"day": day, "minute": 600, "season": season, "weather": w, "unlocked": unlocked_all, "repairs": 9, "flags": ["saturday_market"]})
	for fid in cfg.festivals:
		var f: Dictionary = cfg.festivals[fid]
		var si := Schedule.SEASONS.find(str(f.season))
		# 节日当天的天气：有天气日历（runtime/weather_calendar.gd，节日固定晴、岁末祈福祭固定下雪）就照它，没有按晴天
		var fest_weather := "sun"
		if ResourceLoader.exists("res://runtime/weather_calendar.gd"):
			fest_weather = str(load("res://runtime/weather_calendar.gd").weather_on(1, si * 28 + int(f.day)))
		contexts.append({"day": si * 28 + int(f.day), "minute": 600, "season": str(f.season), "weather": fest_weather, "festival": fid, "unlocked": unlocked_all, "repairs": 9})
	stats.villager_contexts = contexts.size()
	for c in contexts:
		var ctx: Dictionary = v._ctx(c)
		for id in Villagers.ids():
			var legs: Array = v._plan(id, ctx)
			plans += 1
			# 作息统计：这一天一共走多少格、最长一段走几分钟、有没有跑
			var day_len := 0.0
			var day_runs := 0
			var cm: Dictionary = commute.get(id, {"total": 0.0, "n": 0, "max": 0.0, "runs": 0, "run_days": 0, "max_leg": 0.0})
			for l in legs:
				if l.route is Dictionary and not l.route.is_empty():
					day_len += float(l.route.length)
					cm.max_leg = maxf(float(cm.max_leg), float(l.arr) - float(l.dep))
					if float(l.get("speed", 0.0)) > float(cfg.get("walk", 3.75)) + 0.01: day_runs += 1
			cm.total = float(cm.total) + day_len
			cm.n = int(cm.n) + 1
			cm.max = maxf(float(cm.max), day_len)
			cm.runs = int(cm.runs) + day_runs
			if day_runs > 0: cm.run_days = int(cm.run_days) + 1
			commute[id] = cm
			for i in range(1, legs.size()):
				var a: Dictionary = legs[i - 1]
				var b: Dictionary = legs[i]
				if str(a.area) == "" or str(b.area) == "": continue
				if a.act == Villagers.FESTIVAL_ACT or b.act == Villagers.FESTIVAL_ACT or float(b.dep) == float(c.get("_none", -1)): continue
				if a.area == b.area and Vector2(a.pos).distance_to(b.pos) < 0.5: continue
				if b.place == "" : continue
				var rkey := "%s|%s|%s|%s" % [a.area, a.pos, b.area, b.pos]
				if checked_routes.has(rkey) and checked_routes[rkey]: continue
				var r: Dictionary = Routes.route(a.area, a.pos, b.area, b.pos)
				checked_routes[rkey] = r.ok
				if not r.ok:
					var key := "%s>%s" % [a.place, b.place]
					if not fails.has(key): fails[key] = {"from": a.place, "to": b.place, "who": {}, "n": 0}
					fails[key].who[Villagers.name_of(id)] = true
					fails[key].n += 1
				else:
					# 一路上每 0.5 格看一下是不是踩在能走的格上
					var dist := 0.0
					while dist <= float(r.length):
						var at: Dictionary = Routes.along(r, dist)
						if not Routes.walkable(str(at.area), at.position) and World.gate_at(str(at.area), at.position) == "":
							var k2 := "%s|%s" % [at.area, _cs(_cell(at.position))]
							if not walk_bad.has(k2): walk_bad[k2] = {"map": at.area, "cell": _cs(_cell(at.position)), "who": {}, "path": "%s → %s" % [a.place, b.place]}
							walk_bad[k2].who[Villagers.name_of(id)] = true
						dist += 0.5
		# 站着不动的人：同一时刻同一格不止一个
		for minute in range(360, 1500, 30):
			var cells := {}
			for id in Villagers.ids():
				var at: Dictionary = v._locate(id, ctx, float(minute))
				if str(at.area) == "" or at.walking: continue
				var cell := _cell(Vector2(at.pos))
				if TileMaps.has(str(at.area)) and _lab_at(str(at.area), cell) < 0 and not Routes.villager_only(str(at.area)).has(cell):  # 汤池泡汤点只有村民能站，不算
					var k3 := "%s|%s" % [at.area, _cs(cell)]
					if not stand_bad.has(k3): stand_bad[k3] = {"map": at.area, "cell": _cs(cell), "who": {}, "place": at.place}
					stand_bad[k3].who[Villagers.name_of(id)] = true
				var key := "%s|%s" % [at.area, _cs(cell)]
				if not cells.has(key): cells[key] = []
				cells[key].append(id)
			for key in cells:
				if cells[key].size() < 2: continue
				var names: Array = cells[key].map(func(x): return Villagers.name_of(x))
				names.sort()
				var k4 := "%s|%s" % [key, ",".join(names)]
				if not crowd.has(k4): crowd[k4] = {"map": str(key).get_slice("|", 0), "cell": str(key).get_slice("|", 1), "names": names, "n": 0, "place": v._locate(cells[key][0], ctx, float(minute)).place}
				crowd[k4].n += 1
	stats.villager_plans = plans
	# 营业时间里店主在不在柜台（不在就报 shop_keeper_away，玩家买不了东西）
	var away := {}
	for c in contexts:
		if c.has("festival"): continue
		var weekday := (int(c.day) - 1) % 7
		for sid in cfg.shops:
			var s: Dictionary = cfg.shops[sid]
			var hours: Dictionary = Economy.SHOPS.get(sid, {})
			if hours.is_empty() or weekday in s.closed_weekdays.map(func(x): return int(x)): continue
			if s.weather_closed and str(c.weather) in ["rain", "storm", "snow", "hail"]: continue
			for minute in range(int(hours.open), int(hours.close), 10):
				var cc: Dictionary = c.duplicate()
				cc.minute = minute
				if not v.keeper_present(sid, cc):
					var key := "%s|%s|%d" % [sid, c.season, weekday]
					if not away.has(key): away[key] = {"shop": s.name, "season": c.season, "weekday": weekday, "minutes": {}, "weather": {}}
					away[key].minutes[minute] = true
					away[key].weather[c.weather] = true
	var by_shop := {}
	for k in away:
		var a: Dictionary = away[k]
		var ms: Array = a.minutes.keys()
		ms.sort()
		var text := "%s 周%d：%s（%s）" % [a.season, int(a.weekday) + 1, _ranges(ms), "、".join(a.weather.keys())]
		if not by_shop.has(a.shop): by_shop[a.shop] = []
		by_shop[a.shop].append(text)
	for shop in by_shop:
		_issue("中", "", null, "营业时间店主不在柜台", "%s：%s" % [shop, "；".join(by_shop[shop].slice(0, 6)) + ("……共 %d 种情形" % by_shop[shop].size() if by_shop[shop].size() > 6 else "")])
	for k in fails:
		var f: Dictionary = fails[k]
		_issue("严重", "", null, "村民路线走不通", "从“%s”到“%s”找不到路（%s，%d 次），村民会直接闪现过去" % [f.from, f.to, "、".join(f.who.keys()), f.n])
	for k in walk_bad:
		var w: Dictionary = walk_bad[k]
		_issue("中", w.map, w.cell, "村民路线踩进挡路格", "%s 走“%s”时经过挡路格" % ["、".join(w.who.keys()), w.path])
	for k in stand_bad:
		var s: Dictionary = stand_bad[k]
		_issue("中", s.map, s.cell, "村民站进挡路格", "%s 在“%s”站在挡路格上" % ["、".join(s.who.keys()), s.place])
	for k in crowd:
		var c: Dictionary = crowd[k]
		if c.n < 3: continue
		_issue("低", c.map, c.cell, "村民挤在同一格", "%s 在“%s”站在同一格（%d 个时刻）" % ["、".join(c.names), c.place, c.n])


## 绕路：每张户外图上两两出入口（出口、门前一格）之间按格子找路的长度和直线距离比；比值大说明要绕远。
## 再列村民作息：每天平均走多少格、最远一天、最长一段路走几分钟、几成的日子要跑。
func _check_detours() -> void:
	var rows := []
	var all_ratio := []
	for m in labels:
		if World.AREAS.get(m, {}).get("interior", false) or m in SPECIAL_ENTRY: continue
		var ps: Array = Routes.portals(m)
		for i in ps.size():
			for j in range(i + 1, ps.size()):
				var a: Vector2 = ps[i].at
				var b: Vector2 = ps[j].at
				var straight := a.distance_to(b) / T
				if straight < 12.0: continue
				var pts := Routes._local(m, a, b)
				if pts.is_empty(): continue
				var r := Routes._length(pts) / T / straight
				all_ratio.append(r)
				if r >= 1.4: rows.append([r, m, ps[i].to, ps[j].to, straight])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	all_ratio.sort()
	notes.append("## 绕路（户外图两两出入口之间，找路长度 ÷ 直线距离）")
	notes.append("")
	if not all_ratio.is_empty():
		notes.append("共 %d 对，中位数 %.2f，九成在 %.2f 以下；1.4 以上的 %d 对：" % [all_ratio.size(), all_ratio[all_ratio.size() / 2], all_ratio[int(all_ratio.size() * 0.9)], rows.size()])
	notes.append("")
	notes.append("| 比值 | 地图 | 从（通往） | 到（通往） | 直线（格） |")
	notes.append("| --- | --- | --- | --- | --- |")
	for r in rows.slice(0, 15):
		notes.append("| %.2f | %s | %s | %s | %d |" % [r[0], r[1], r[2], r[3], int(r[4])])
	notes.append("")
	# 村民作息
	var people := []
	for id in commute:
		var c: Dictionary = commute[id]
		people.append([float(c.total) / maxf(1.0, float(c.n)), id, c])
	people.sort_custom(func(x, y): return x[0] > y[0])
	var avg := 0.0
	for p in people: avg += float(p[0])
	notes.append("## 村民每天走多少路（185 种情形平均；步行每分钟 %.2f 格）" % float(Villagers.config().get("walk", 3.75)))
	notes.append("")
	notes.append("56 人平均每天走 %.0f 格。走得最多的 10 人：" % (avg / maxf(1.0, people.size())))
	notes.append("")
	notes.append("| 村民 | 平均每天（格） | 最多一天（格） | 最长一段（分钟） | 要跑的日子 |")
	notes.append("| --- | --- | --- | --- | --- |")
	for p in people.slice(0, 10):
		var c: Dictionary = p[2]
		notes.append("| %s | %.0f | %.0f | %.0f | %d%% |" % [Villagers.name_of(p[1]), p[0], c.max, c.max_leg, int(100.0 * float(c.run_days) / maxf(1.0, float(c.n)))])
	var runners := []
	for p in people:
		var c: Dictionary = p[2]
		if float(c.run_days) / maxf(1.0, float(c.n)) >= 0.3: runners.append("%s %d%%" % [Villagers.name_of(p[1]), int(100.0 * float(c.run_days) / float(c.n))])
	notes.append("")
	notes.append("三成以上的日子要跑着赶路的：" + ("没有" if runners.is_empty() else "、".join(runners)))
	notes.append("")


## 一串分钟数（每 10 分钟一个）写成“09:00–10:30、12:00”这样的时段。
func _ranges(ms: Array) -> String:
	var out := []
	var i := 0
	while i < ms.size():
		var j := i
		while j + 1 < ms.size() and int(ms[j + 1]) == int(ms[j]) + 10: j += 1
		var a := int(ms[i])
		var b := int(ms[j]) + 10
		out.append("%02d:%02d–%02d:%02d" % [a / 60, a % 60, b / 60, b % 60])
		i = j + 1
	return "、".join(out)


# ---------------------------------------------------------------- 输出
func _count_by_sev() -> String:
	var n := {"严重": 0, "中": 0, "低": 0}
	for i in issues: n[i.sev] = int(n.get(i.sev, 0)) + 1
	return "严重 %d、中 %d、低 %d" % [n["严重"], n["中"], n["低"]]


func _write() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var order := {"严重": 0, "中": 1, "低": 2}
	issues.sort_custom(func(a, b): return [order[a.sev], a.kind, a.map] < [order[b.sev], b.kind, b.map])
	var js := FileAccess.open(out_dir.path_join("world_audit.json"), FileAccess.WRITE)
	js.store_string(JSON.stringify({"stats": stats, "issues": issues}, "\t"))
	js.close()
	var md := ["# 地图与世界自动检查结果", "", "由 `tools/qa/world_audit/world_audit.gd` 生成（%s）。" % _count_by_sev(), "",
		"- 图：%d 张（关卡全开时走得到 %d 张；关卡都不开时走得到 %d 张）" % [stats.maps_total, stats.maps_reached, stats.get("maps_open_at_start", 0)],
		"- 互动点 %d 个；每天随机点 %d 次；村民日程 %d 种情形、%d 份行程" % [stats.get("spots", 0), stats.get("daily_spots_checked", 0), stats.get("villager_contexts", 0), stats.get("villager_plans", 0)], "",
		"| 严重 | 类别 | 地图 | 格 | 说明 |", "| --- | --- | --- | --- | --- |"]
	for i in issues:
		md.append("| %s | %s | %s | %s | %s |" % [i.sev, i.kind, i.map, str(i.cell) if i.cell != null else "", str(i.text).replace("|", "／")])
	md.append("")
	md.append_array(notes)
	var f := FileAccess.open(out_dir.path_join("world_audit.md"), FileAccess.WRITE)
	f.store_string("\n".join(md) + "\n")
	f.close()
