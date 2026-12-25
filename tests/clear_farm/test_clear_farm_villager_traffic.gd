extends SceneTree
## 村民不重叠、不穿人（2026-11-16，用户：“现在的 NPC 是没有碰撞体积的吗？有 NPC 都重叠到一起了，直接从他身上穿过去了”）：
## 规则表 config/villager_idle.json 的 traffic 一节，村民让路 runtime/villager_traffic.gd（会话 live_characters 套上），主角被挡 farm.gd 的 _npc_in_way。
## 核对：主角挡在路上，走着的人先停、冒“借过”、再从旁边绕过去，最后按日程到点；窄道让不开就等满 pass_after 秒才穿过；
## 闲逛走那一两步不穿人；两人迎面各往右让、错开；同路同时出发的人拉开距离；坐着的人不动；
## 真实新档商店街上午人不叠在一起、走着的人不穿主角；主角往村民身上走被挡住、顶够秒数能挤过去，对话照样找得到人。
const Traffic = preload("res://runtime/villager_traffic.gd")
const Idle = preload("res://runtime/villager_idle.gd")
const Session = preload("res://runtime/game_session.gd")

var checks := 0
var failures := 0
var T := {}
const STEP := 1.0 / 6.0   # 一次刷新 0.25 秒 = 1/6 游戏分钟


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	T = Traffic.rules()
	test_table()
	test_player_blocks_open()
	test_player_blocks_corridor()
	test_idle_never_passes()
	test_head_on()
	test_same_route()
	test_corner_route()
	test_seated_fixed()
	test_village()
	test_waiting_for_seats()
	await test_player_body()
	print("Clear farm villager traffic: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_table() -> void:
	for k in ["gap", "player_gap", "wait", "detour_cells", "pass_after", "pass_for", "catch_up", "max_delay", "player_body", "push_after", "minute_seconds"]:
		check(T.has(k) and float(T[k]) > 0.0, "规则表 traffic 有 %s" % k)
	check(is_equal_approx(float(T.minute_seconds), 1.0 / preload("res://ui/clear_farm/farm.gd").TIME_RATE), "一游戏分钟几秒和界面的时钟倍率一致")
	check(float(T.player_body) < float(preload("res://runtime/clear_farm_map.gd").NPC_REACH), "主角被挡住的距离比对话距离近（挡住了还能说话）")


func _row(id: String, p: Vector2, walking := true, extra := {}) -> Dictionary:
	var r := {"id": id, "area": "t", "visible": true, "walking": walking, "position": [p.x, p.y], "stance": "", "face": "", "idle_moving": false}
	r.merge(extra, true)
	return r


## 按日程匀速直走：from 出发，每游戏分钟走 speed 单位，走到 to 停下。
func _sched(from: Vector2, to: Vector2, start: float, m: float, speed := 60.0) -> Vector2:
	var len := from.distance_to(to)
	var d := clampf((m - start) * speed, 0.0, len)
	return from + (to - from) / len * d if len > 0.0 else from


## 跑一段：people = [{id, from, to, start, walking, extra}]；返回每人每一步让路后的位置。
func _sim(people: Array, player: Vector2, minutes: float, walkable: Callable) -> Dictionary:
	var tr = Traffic.new()
	var out := {}
	for p in people: out[p.id] = []
	var m := 0.0
	while m <= minutes:
		var rows := []
		for p in people:
			var at := _sched(p.from, p.to, p.start, m)
			rows.append(_row(p.id, at, bool(p.get("walking", true)) and at != p.to, p.get("extra", {})))
		var loc := func(id, mm):
			for p in people:
				if p.id == id: return {"area": "t", "pos": _sched(p.from, p.to, p.start, mm)}
			return {}
		tr.apply(rows, "t", player, m, loc, walkable)
		for r in rows: out[r.id].append({"pos": Vector2(r.position[0], r.position[1]), "wait": str(r.get("traffic", "")) == "wait", "m": m})
		m += STEP
	return out


func _open(_a, _p) -> bool: return true
func _corridor(_a, p: Vector2) -> bool: return absf(p.y) < 8.0


## 空地上主角挡在路上：先停、冒“借过”，再从旁边绕过去，不碰到主角；最后按日程到点。
func test_player_blocks_open() -> void:
	var player := Vector2(200, 0)
	var r: Array = _sim([{"id": "a", "from": Vector2(0, 0), "to": Vector2(480, 0), "start": 0.0}], player, 20.0, _open).a
	var nearest := INF
	var waited := false
	var side := false
	for s in r:
		nearest = minf(nearest, s.pos.distance_to(player))
		if s.wait: waited = true
		if absf(s.pos.y) > 8.0: side = true
	check(nearest >= float(T.player_gap) - 1.0, "走着的人不碰到主角（最近 %.1f）" % nearest)
	check(waited and side, "先停下冒“借过”、再从旁边绕过去")
	check(r[-1].pos.distance_to(Vector2(480, 0)) < 1.0, "最后按日程走到了（%s）" % r[-1].pos)


## 窄道（只有一格宽）：让不开，等满 pass_after 秒才穿过去；等的时候不碰到主角；最后到点。
func test_player_blocks_corridor() -> void:
	var player := Vector2(200, 0)
	var r: Array = _sim([{"id": "a", "from": Vector2(0, 0), "to": Vector2(480, 0), "start": 0.0}], player, 30.0, _corridor).a
	var held := 0
	var passed_at := -1.0
	var touched_before := false
	for s in r:
		if s.wait: held += 1
		if s.pos.x > player.x and passed_at < 0.0: passed_at = s.m
		if passed_at < 0.0 and s.pos.distance_to(player) < float(T.player_gap) - 1.0 and held * STEP * float(T.minute_seconds) < float(T.pass_after) - 0.5: touched_before = true
	var waited_secs := held * STEP * float(T.minute_seconds)
	check(not touched_before, "等满之前不碰到主角")
	check(waited_secs >= float(T.pass_after) - 0.5 and passed_at > 0.0, "窄道让不开：等了 %.1f 秒才穿过去" % waited_secs)
	check(r[-1].pos.distance_to(Vector2(480, 0)) < 1.0, "穿过去以后补回耽误的时间，按日程到点（%s）" % r[-1].pos)


## 闲逛、看货走那一两步：被主角挡住只等，不穿过去。
func test_idle_never_passes() -> void:
	var player := Vector2(40, 0)
	var r: Array = _sim([{"id": "a", "from": Vector2(0, 0), "to": Vector2(80, 0), "start": 0.0, "walking": false, "extra": {"idle_moving": true}}], player, 20.0, _corridor).a
	var nearest := INF
	for s in r: nearest = minf(nearest, s.pos.distance_to(player))
	check(nearest >= float(T.player_gap) - 1.0, "闲逛的人不穿过主角（最近 %.1f）" % nearest)


## 两人迎面：各往自己右手边让一格，错开走过去，不叠在一起；都按日程到点。
func test_head_on() -> void:
	var out := _sim([{"id": "a", "from": Vector2(0, 0), "to": Vector2(400, 0), "start": 0.0},
		{"id": "b", "from": Vector2(400, 0), "to": Vector2(0, 0), "start": 0.0}], Vector2(-999, -999), 25.0, _open)
	var nearest := INF
	for i in out.a.size(): nearest = minf(nearest, out.a[i].pos.distance_to(out.b[i].pos))
	check(nearest >= float(T.gap) * 0.75, "迎面的两人错开走，不叠在一起（最近 %.1f）" % nearest)
	check(out.a[-1].pos.distance_to(Vector2(400, 0)) < 1.0 and out.b[-1].pos.distance_to(Vector2(0, 0)) < 1.0, "两人都按日程到点")
	var narrow := _sim([{"id": "a", "from": Vector2(0, 0), "to": Vector2(400, 0), "start": 0.0},
		{"id": "b", "from": Vector2(400, 0), "to": Vector2(0, 0), "start": 0.0}], Vector2(-999, -999), 40.0, _corridor)
	check(narrow.a[-1].pos.distance_to(Vector2(400, 0)) < 1.0 and narrow.b[-1].pos.distance_to(Vector2(0, 0)) < 1.0, "窄道迎面：等一会儿穿过去，日程不卡死")


## 同路同时出发（一家人）：后面的人先等一等拉开距离，之后跟着走，不叠在一起。
func test_same_route() -> void:
	var out := _sim([{"id": "a", "from": Vector2(0, 0), "to": Vector2(400, 0), "start": 0.0},
		{"id": "b", "from": Vector2(0, 0), "to": Vector2(416, 0), "start": 0.0}], Vector2(-999, -999), 20.0, _open)
	var close := 0
	for i in range(6, out.a.size()):
		if out.a[i].pos.distance_to(out.b[i].pos) < float(T.gap) * 0.5: close += 1
	check(close == 0, "同路的两人拉开距离（叠在一起 %d 刻）" % close)
	check(out.b[-1].pos.distance_to(Vector2(416, 0)) < 1.0, "跟在后面的人也按日程到点")


## 路线在主角跟前拐弯（L 形：往下走到主角跟前、往右拐），按时刻早就到点站定了（被挡着落后）：照样能绕开或等满穿过去，最后走到终点。
func test_corner_route() -> void:
	var tr = Traffic.new()
	var player := Vector2(0, 0)
	var pts := [Vector2(-7, -120), Vector2(-7, -15), Vector2(120, -15)]
	var sched := func(mm: float) -> Dictionary:
		var left := maxf(mm, 0.0) * 60.0
		for i in range(1, pts.size()):
			var seg: float = pts[i - 1].distance_to(pts[i])
			if left <= seg: return {"area": "t", "pos": pts[i - 1].lerp(pts[i], left / seg), "walking": true}
			left -= seg
		return {"area": "t", "pos": pts[-1], "walking": false}
	var m := 0.0
	var nearest := INF
	var last := Vector2.ZERO
	while m < 30.0:
		var at: Dictionary = sched.call(m)
		var rows := [_row("a", at.pos, bool(at.walking))]
		tr.apply(rows, "t", player, m, func(id, mm): return sched.call(mm), _open)
		last = Vector2(rows[0].position[0], rows[0].position[1])
		if float(tr._st.get("a", {}).get("pass", 0.0)) <= 0.0: nearest = minf(nearest, last.distance_to(player))
		m += STEP
	check(last.distance_to(pts[-1]) < 1.0, "路线在主角跟前拐弯的人最后走到终点（%s）" % last)
	check(nearest >= float(T.player_gap) - 2.0, "拐弯处也不贴着主角走（最近 %.1f）" % nearest)


## 坐着、节日站位的人不动，只当别人的障碍。
func test_seated_fixed() -> void:
	var tr = Traffic.new()
	var rows := [_row("s", Vector2(100, 0), false, {"stance": "sit"}), _row("w", Vector2(60, 0))]
	tr.apply(rows, "t", Vector2(-999, -999), 1.0, Callable(), _open)
	tr.apply(rows, "t", Vector2(-999, -999), 1.0 + STEP, Callable(), _open)
	check(Vector2(rows[0].position[0], rows[0].position[1]) == Vector2(100, 0), "坐着的人不挪")


## 周五小聚：两排餐桌的凳子坐满后，候座者分散在厅里，每次刷新仍能在原位搭话。
func test_waiting_for_seats() -> void:
	var s := Session.new()
	s.configure_map("clear_farm")
	s.new_game()
	s._area = "room_restaurant"
	var v := Session.Village.new()
	v.configure()
	for minute in [1140,1170]:
		var ctx := {"day":12, "minute":minute, "season":"spring", "weather":"sun"}
		var rows: Array = s._live_rows(v.view(ctx).characters, v, ctx)
		var occupied := {}
		var waiting := {}
		var levels := {}
		var faces := {}
		var stools := 0
		for row in rows:
			if row.area != s._area or not row.visible or row.walking: continue
			var pos := Vector2(row.position[0],row.position[1])
			if row.has("seat"):
				pos.x = float(row.seat.pos[0])
				if s._seat_by_id(row.seat.id).art.ends_with("/restaurant_stool.png"): stools += 1
			var cell := Vector2i((pos/16.0).floor())
			if not occupied.has(cell): occupied[cell] = []
			occupied[cell].append(row.id)
		for row in rows:
			if not row.get("waiting_for_seat", false): continue
			var pos := Vector2(row.position[0],row.position[1])
			var cell := Vector2i((pos/16.0).floor())
			waiting[row.id] = pos
			levels[cell.y] = true
			faces[row.face] = true
			check(occupied[cell].size()==1 and Traffic.Routes.walkable(s._area,pos) and s._traffic.positions[row.id]==pos, "餐馆满座时在独立可走格候座，对话使用同一坐标")
		if minute == 1170: check(stools == 12, "19:30 两排餐桌的十二张凳子都坐了客人")
		check(not waiting.is_empty(), "周五晚餐馆有人候座")
		check(levels.size() >= 3 and faces.size() >= 2, "候座者分布在至少三排地板上，有不同朝向")
		s._live_rows(v.view(ctx).characters, v, ctx)
		for id in waiting:
			check(s._traffic.positions.get(id, Vector2.INF) == waiting[id], "再次取视图仍在同一候座点：" + str(id))


func test_village() -> void:
	var s = Session.new()
	s.configure_map("clear_farm")
	s.autosave_path = "user://villager_traffic_test/auto.json"
	check(s.new_game().get("ok", false), "开新档")
	s.advance_time(float(8 * 60 + 40 - int(s.view().minute)), false)
	s._area = "shop_street"
	# 广场附近（散步、巡查的人都在这一带走）找一格没人站的格站着（实际游戏里主角走不进村民身上，别直接摆到人身上）
	var start: Array = s.live_characters()
	var player := Vector2.ZERO
	for d in [Vector2i(0, 0), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:   # 2026-11-23 神木挪到广场正中后，上午有人从餐馆前斜着走到广场南边 (54,38)→(52,42)→(49,47)
		var p := (Vector2(Vector2i(52, 42) + d) + Vector2(0.5, 0.5)) * 16.0
		if not preload("res://runtime/tile_maps.gd").walkable("shop_street", p): continue
		var free := true
		for c in start:
			if str(c.area) == "shop_street" and Vector2(c.position[0], c.position[1]).distance_to(p) < 24.0: free = false
		if free:
			player = p
			break
	check(player != Vector2.ZERO, "广场附近找得到一格空地站")
	s.set_player_position(player)
	var through := 0
	var overlap := 0
	var samples := 0
	var waited := false
	for i in 300:
		s.advance_time(STEP, false)
		var rows: Array = s.live_characters()
		var here := []
		for c in rows:
			if str(c.area) != "shop_street" or not bool(c.get("visible", true)) or str(c.get("stance", "")) != "": continue
			here.append(c)
			if str(c.get("traffic", "")) == "wait": waited = true
		for a in here:
			var pa := Vector2(a.position[0], a.position[1])
			if pa.distance_to(player) < 6.0 and not bool(a.get("walking", false)): through += 1
			for b in here:
				if str(a.id) < str(b.id):
					samples += 1
					if pa.distance_to(Vector2(b.position[0], b.position[1])) < 6.0: overlap += 1
	check(through == 0, "站着、闲逛的人不站到主角身上（%d 刻）" % through)
	check(overlap <= samples / 200, "商店街上午人不叠在一起（%d / %d）" % [overlap, samples])
	check(waited, "有人被主角挡住、停下等（冒“借过”）")
	# 会话核对对话、送礼距离用的位置（_npc_reachable 读 _traffic.positions）和给界面的位置一致
	var same := true
	for c in s.live_characters():
		if str(c.area) == "shop_street" and s._traffic.positions.has(str(c.id)) and s._traffic.positions[str(c.id)] != Vector2(c.position[0], c.position[1]): same = false
	check(same and not s._traffic.positions.is_empty(), "会话按让路后的位置算对话距离，和画面一致")


## 界面：主角往村民身上走被挡住，往外走不挡；顶够 push_after 秒挤过去；挨着时对话还找得到这个人。
func test_player_body() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/villager_traffic_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(float(9 * 60 + 15 - int(farm.session.view().minute)), false)
	farm.session._area = "shop_street"
	farm._apply_area()
	# 进街的人会因各家路程长短在不同分钟到达。用同一上午的真实驻足者做碰撞与对话检查。
	var who := ""
	for minute in range(9 * 60 + 15, 11 * 60 + 1, 5):
		if minute > 9 * 60 + 15: farm.session.advance_time(5.0, false)
		farm._update_npcs()
		# 2026-11-22：画面刷新关着，开局在家坐着的人（新稿日程 6:00 有人坐在家里）要自己跑完起身，才不会一直挂着家里的座位。
		for id in farm.npc_nodes:
			var nd = farm.npc_nodes[id]
			if nd.stance == "" and nd.posing():
				nd.seat_id = ""; nd.seat_bound = false; nd.seat_shift = Vector2.ZERO; nd.layer_seat = {}
				nd.arrive_seated()
		farm._update_npcs()
		farm._update_npcs()
		for id in farm.npc_nodes:
			var actor = farm.npc_nodes[id]
			var c: Dictionary = farm._character(str(id))
			if not (actor.visible and not actor.posing() and not c.get("walking", false) and not c.get("idle_moving", false)): continue
			# 2026-11-22 新稿日程有人在街上挨着站，挑身边 40 像素内没别人的，免得“跟前的村民”认成旁边那位。
			if farm.npc_nodes.values().any(func(o): return o != actor and o.visible and o.position.distance_to(actor.position) < 40.0): continue
			var approach: Vector2 = actor.position + actor.drawn_offset() + Vector2.LEFT * (float(T.player_body) + 8)
			if not preload("res://runtime/tile_maps.gd").walkable("shop_street", approach): continue
			who = str(id)
			break
		if who != "": break
	check(who != "", "商店街上午有站着的村民（%s）" % who)
	if who == "": return
	var n = farm.npc_nodes[who]
	var at: Vector2 = n.position + n.drawn_offset()
	var body := float(T.player_body)
	farm.player.position = at + Vector2(-body - 6.0, 0)
	farm.session.set_player_position(farm.player.position)
	farm.player.facing = Vector2.RIGHT
	for i in 10: farm._move_axis(Vector2(1.5, 0), {})
	check(farm.player.position.distance_to(at) >= body - 0.01, "往村民身上走被挡住（离村民 %.1f）" % farm.player.position.distance_to(at))
	farm.session.set_player_position(farm.player.position)
	farm.local_characters = farm.characters
	check(farm._nearby_npc() == who, "挨着村民、面朝村民，对话还找得到这个人（%s / %s，人 %s 记录 %s）" % [farm._nearby_npc(), who, n.position, str(farm._character(who).get("position", []))])
	var before: Vector2 = farm.player.position
	farm._move_axis(Vector2(-1.5, 0), {})
	check(farm.player.position.x < before.x, "往外走不挡")
	farm.player.position = at + Vector2(-body - 1.0, 0)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(float(T.push_after) * 1000.0) + 400:
		farm._move_axis(Vector2(1.0, 0), {})
		OS.delay_msec(60)
	check(farm.player.position.x > at.x - body + 2.0, "顶够 %.1f 秒能挤过去（%s）" % [float(T.push_after), farm.player.position])
	farm.queue_free()
	await process_frame
