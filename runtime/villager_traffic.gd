extends RefCounted
## 村民不重叠、不穿人（2026-11-16，用户：“现在的 NPC 是没有碰撞体积的吗？有 NPC 都重叠到一起了，直接从他身上穿过去了”）。
## 会话按日程算出村民位置以后（game_session.gd 的 live_characters），这一层只管主角所在这张图上看得见的人：
## 走着的人下一步会撞上主角、站着的人、或别的走着的人，就先停下（日程照走，记下耽误了多久），停够 wait 秒往旁边让 detour_cells 格绕过去；
## 让不开（窄门、窄桥）就接着等，赶路的等满 pass_after 秒才穿过去，免得日程卡死；闲逛、看货、踱步那一两步不穿人，只等。
## 不挡了以后按 catch_up 加快走，把耽误的时间补回来，最终按日程到点。坐着、泡汤、节日和剧情站位不动，只当别人的障碍。
## 状态只在内存里（换图、读档、时间一下跳太多就清掉），不进存档。数值在 config/villager_idle.json 的 traffic 一节。
const Idle = preload("villager_idle.gd")
const Routes = preload("villager_routes.gd")
const TILE := 16.0

var _area := ""
var _minute := -1.0
var _st := {}         ## 村民编号 → {pos 现在画在哪, delay 落后日程几游戏分钟, hold 这次被挡了几秒, side 让到旁边的偏移, pass 还能穿过几秒, wait 在等（冒气泡用）}
var positions := {}   ## 村民编号 → 让路以后的位置（会话核对对话、送礼距离用，和画面一致）
var _last := {}       ## 村民编号 → 上一刻画在哪（站着的人刚开始走时从这里起步）


static func rules() -> Dictionary:
	return Idle.rules().get("traffic", {})


func reset() -> void:
	_st.clear()
	_last.clear()
	positions.clear()
	_minute = -1.0


## rows：会话这一刻的村民（view 的 characters，可以改）；locate：Callable(编号, 分钟) → {area, pos}，按日程某一分钟在哪（落后日程的人用）；
## walkable：Callable(图, 位置) → bool（不给就按村民寻路的能走格，villager_routes.gd）。返回同一个数组，位置改成让路以后的，加 traffic（"wait" 在等人让开）。
func apply(rows: Array, area: String, player: Vector2, minute: float, locate: Callable, walkable: Callable) -> Array:
	var t := rules()
	if t.is_empty(): return rows
	var dt := minute - _minute
	if area != _area or _minute < 0.0 or dt < 0.0 or dt > float(t.get("reset_minutes", 3.0)):
		reset()
		_area = area
		dt = 0.0
	_minute = minute
	var secs := dt * float(t.get("minute_seconds", 1.5))
	var gap := float(t.get("gap", 12.0))
	var pgap := float(t.get("player_gap", 13.0))
	var fixed := []     # 不动的人：[位置, 编号]
	var movers := []    # 走着的人（赶路的、闲逛走那一两步的）
	var seen := {}
	for row in rows:
		if str(row.get("area", "")) != area or not bool(row.get("visible", true)): continue
		var id := str(row.id)
		seen[id] = true
		var p := Vector2(row.position[0], row.position[1])
		var walking := bool(row.get("walking", false))
		var stepping := bool(row.get("idle_moving", false))
		var special := str(row.get("stance", "")) != "" or str(row.get("face", "")) != ""   # 坐着、泡汤、节日和剧情站位
		# 日程上已经站定、但刚才被挡住还没走到（落后日程、或画的位置还没追上）的，照样当走着的人，不一下子放到停靠点上
		var st: Dictionary = _st.get(id, {})
		var behind := not st.is_empty() and (float(st.delay) > 0.0001 or Vector2(st.pos).distance_to(p) > 0.5)
		# 站定的点正好在主角身上的（闲逛点挑到了主角站的那格，2026-11-22 商店街重做后广场上出现）：挪到旁边一格能走、离主角够远的地方站
		if not special and not (walking or stepping) and p.distance_to(player) < 6.0:
			for off in [Vector2(16, 0), Vector2(-16, 0), Vector2(0, 16), Vector2(0, -16), Vector2(16, 16), Vector2(-16, 16), Vector2(16, -16), Vector2(-16, -16)]:
				var q: Vector2 = player + off
				if q.distance_to(player) >= pgap and (walkable.call(area, q) if walkable.is_valid() else Routes.walkable(area, q)) and not fixed.any(func(f): return Vector2(f[0]).distance_to(q) < gap):
					p = q
					row.position = [q.x, q.y]
					break
		if special or not (walking or stepping or behind):
			fixed.append([p, id, bool(row.get("waiting_for_seat", false))])
			_st.erase(id)
		else: movers.append(row)
	for id in _st.keys():
		if not seen.has(id): _st.erase(id)
	positions.clear()
	for f in fixed:
		_last[f[1]] = f[0]
		if f[2]: positions[f[1]] = f[0]  # 挪到邻格的候座者，对话按实际位置核对。
	movers.sort_custom(func(a, b): return str(a.id) < str(b.id))
	# 别的走着的人上一刻在哪（还没轮到的按上一刻的位置当障碍）
	var now_at := {}
	for row in movers:
		var id := str(row.id)
		var st: Dictionary = _st.get(id, {})
		now_at[id] = st.get("pos", Vector2(row.position[0], row.position[1]))
	for row in movers:
		var id := str(row.id)
		var walking := bool(row.get("walking", false))
		var st: Dictionary = _st.get(id, {})
		if st.is_empty():
			st = {"pos": _last.get(id, Vector2(row.position[0], row.position[1])), "delay": 0.0, "hold": 0.0, "side": Vector2.ZERO, "pass": 0.0, "wait": false}
			_st[id] = st
		var target := Vector2(row.position[0], row.position[1])
		if float(st.delay) > 0.0001 and locate.is_valid():
			var back: Dictionary = locate.call(id, minute - float(st.delay))
			if str(back.get("area", "")) == area:
				target = back.pos
				# 落后日程的人按落后的那一刻算是不是在赶路（日程上已经到点站定、其实被挡着还在路上的，照样能等满了穿过去）
				if back.has("walking"): walking = bool(back.walking)
		target += st.side
		var prev: Vector2 = st.pos
		if dt <= 0.0:   # 同一刻又取了一次：照上次的位置
			_write(row, st)
			continue
		var obstacles := []
		if float(st.pass) <= 0.0 or not walking: obstacles.append([player, pgap, "player"])
		for f in fixed: obstacles.append([f[0], gap, f[1]])
		for other in movers:
			var oid := str(other.id)
			if oid != id: obstacles.append([now_at[oid], gap, oid])
		var hit: Array = []
		if float(st.pass) > 0.0 and walking:
			st.pass = float(st.pass) - secs
		else:
			for o in obstacles:
				var d := target.distance_to(o[0])
				if d >= float(o[1]) - 1.0: continue   # 留 1 单位余量：让开一整格以后正好离一格，别算成还挡着
				# 在挡路范围里、不是在往外走（往障碍身上走，或一点点往前蹭），或本来就叠在一起（同路同时出发的一家人：后面的人先等一等拉开）
				if d <= prev.distance_to(o[0]) + 0.01 or (d < float(o[1]) * 0.5 and str(o[2]) != "player" and id > str(o[2])):
					hit = o
					break
		if hit.is_empty():
			st.pos = target
			st.hold = 0.0
			st.wait = false
			st.delay = maxf(0.0, float(st.delay) - dt * float(t.get("catch_up", 0.5)))
			# 让开的那一格：绕过去了（离挡路的人远了）就回到原来的路上
			if st.side != Vector2.ZERO and not _near_any(target - st.side, obstacles, 1.0):
				st.side = Vector2.ZERO
		else:
			st.delay = float(st.delay) + dt
			st.hold = float(st.hold) + secs
			st.by = str(hit[2])   # 被谁挡住（主角是 player；查问题用）
			st.wait = float(st.hold) >= float(t.get("emote_after", 0.3))
			# 等够 wait 秒往旁边让；让开以后又被挡住（路线正好在挡路的人那儿拐弯，原来让开的方向成了顺着走的方向），再等 wait 秒按新的走向重选
			var wait_s := float(t.get("wait", 1.0))
			if float(st.hold) >= wait_s and (st.side == Vector2.ZERO or float(st.hold) - float(st.get("side_at", 0.0)) >= wait_s):
				var base: Vector2 = target - st.side
				var off := _sidestep(prev, base, hit[0], area, walkable, obstacles, int(t.get("detour_cells", 1)))
				if off != Vector2.ZERO or st.side == Vector2.ZERO:
					st.side = off
					st.side_at = float(st.hold)
			if walking and float(st.hold) >= float(t.get("pass_after", 6.0)):
				st.pass = float(t.get("pass_for", 2.5))
				st.hold = 0.0
			st.delay = minf(float(st.delay), float(t.get("max_delay", 30.0)))
		now_at[id] = st.pos
		_write(row, st)
	return rows


func _write(row: Dictionary, st: Dictionary) -> void:
	var p: Vector2 = st.pos
	_last[str(row.id)] = p
	row.position = [p.x, p.y]
	row.traffic = "wait" if bool(st.wait) else ""
	positions[str(row.id)] = p


static func _near_any(p: Vector2, obstacles: Array, k: float) -> bool:
	for o in obstacles:
		if p.distance_to(o[0]) < float(o[1]) * k: return true
	return false


## 往旁边让：走的方向（没在走就按挡路的人的方向）的两边，先试离挡路的人远的那边（一样远时右手边先），让 cells 格；那一格和前面那一格都能走、没人，才让。
## 都不行返回 0（接着等）。
static func _sidestep(at: Vector2, ahead: Vector2, blocker: Vector2, area: String, walkable: Callable, obstacles: Array, cells: int) -> Vector2:
	var dir := ahead - at
	if dir.length() < 0.5: dir = blocker - at
	if dir.length() < 0.5: return Vector2.ZERO
	var axis := dir.normalized()   # 正好垂直于走的方向让开（斜着走也让开一整格）
	var sides := [Vector2(-axis.y, axis.x), Vector2(axis.y, -axis.x)]
	if (at + sides[1] * TILE).distance_to(blocker) > (at + sides[0] * TILE).distance_to(blocker) + 0.5: sides.reverse()
	for side in sides:
		var off: Vector2 = side * TILE * float(cells)
		var ok := true
		for p in [at + off, at + off + axis * TILE, blocker + off]:
			if not (walkable.call(area, p) if walkable.is_valid() else Routes.walkable(area, p)): ok = false
		if ok and _near_any(at + off, obstacles, 0.6): ok = false
		if ok: return off
	return Vector2.ZERO
