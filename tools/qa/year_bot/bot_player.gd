extends RefCounted
## 整年自动试玩的“玩家”（tools/qa/year_bot）：只用玩家在游戏里能做的正常命令。
## 走路 = 按村民寻路（runtime/villager_routes.gd）找路、过门和出口用会话的 travel_tile / travel，
## 并按正常走路速度（config/control_feel.json 的 run_speed，现为 75 世界单位/秒；标准钟速 1 秒 = 1 游戏分钟）把时间推过去。
## 不改档、不直接给物品、不调规则；看到的信息都是界面也看得到的（view()、各 *_status()、手账里的需求）。

const Routes = preload("res://runtime/villager_routes.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const World = preload("res://runtime/clear_world.gd")
const ClearMap = preload("res://runtime/clear_farm_map.gd")
const Config = preload("res://runtime/game_config.gd")
const Village = preload("res://runtime/villagers.gd")
const FestivalGames = preload("res://runtime/festival_games.gd")
const Economy = preload("res://runtime/game_economy.gd")
const InsectLife = preload("res://runtime/game_insect_life.gd")
const Checks = preload("bot_checks.gd")
const FishHands = preload("fish_hands.gd")
const FarmFishing = preload("res://runtime/game_fishing.gd")
const Dojo = preload("res://runtime/dojo_config.gd")
const MainStory = preload("res://runtime/main_story.gd")

const WALK_SPEED := 75.0  # 同 config/control_feel.json 的 run_speed（2026-11-16 从 115 改成 75；测试 test_clear_farm_control_feel 查两边一致）
const STEP_SECONDS := 0.8
const HOME_BY := 1320
const STAMINA_FLOOR := 8.0
const SHIP_CATEGORIES := ["crop", "crop_variant", "fruit", "forage", "fish", "animal_product", "processed_good"]
const SELL_KEEP := 2

## 三条年度路线（路线图第五节：均衡生活、农业偏重、探索社交偏重）。数字是这条路线每季想种的格数、每天想做的事。
const PROFILES := {
	"balanced": {"name": "均衡生活", "plots": {"spring": 24, "summer": 36, "autumn": 36, "winter": 0}, "talks": 5, "gifts": true,
		"fish": 60, "bugs": 30, "forage": true, "explore": true, "wood_days": [1, 4], "mine_days": [2, 5], "board": true, "order": false,
		"upgrade": ["axe", "pickaxe", "watering_can", "hoe"], "animals": false, "repairs": true},
	"farming": {"name": "农业偏重", "plots": {"spring": 40, "summer": 72, "autumn": 90, "winter": 0}, "talks": 2, "gifts": false,
		"fish": 0, "bugs": 0, "forage": true, "explore": false, "wood_days": [3], "mine_days": [0, 4], "board": true, "order": true,
		"upgrade": ["watering_can", "hoe", "axe", "pickaxe"], "animals": true, "repairs": true},
	"explore_social": {"name": "探索社交偏重", "plots": {"spring": 10, "summer": 12, "autumn": 12, "winter": 0}, "talks": 12, "gifts": true,
		"fish": 90, "bugs": 60, "forage": true, "explore": true, "wood_days": [2, 6], "mine_days": [1, 3, 5], "board": true, "order": false,
		"upgrade": ["axe", "pickaxe", "rod", "net"], "animals": false, "repairs": true},
}

var s
var chk
var route := ""
var prof: Dictionary = {}
var rng := RandomNumberGenerator.new()
var farm_plan: Array = []
var water_spot = null
var want := {}
var appointments := {}
var _entry_points := {}
var _nav_bad := {}
var exhausted_days := 0
var passed_out_days := 0
var money_short := {}
var last_sleep_stamina := -1
var bag_full_days := {}
var feed_failed := {}
var unsellable := {}
var no_craft_offer := false
var noon_check_day := -1
var npc_noon: Array = []


func setup(session, checks, route_name: String, seed_text: String) -> void:
	s = session
	chk = checks
	route = route_name
	prof = PROFILES[route_name]
	rng.seed = hash(seed_text + route_name)


# ---------------------------------------------------------------- 基本动作

## 会话的 view() 每次都深拷贝整份视图并重算村民位置，很贵；按“账本版本 + 所在地图 + 位置”缓存，自动玩家只读不改。
var _vc := {}
var _vc_key := ""
var perf := {}
var _time_debt := 0.0


func _perf(key: String, t0: int) -> void:
	perf[key] = int(perf.get(key, 0)) + Time.get_ticks_msec() - t0


func v() -> Dictionary:
	var key := "%d|%s|%d|%d" % [s.ledger.get_instance_id() if s.ledger != null else 0, s.current_area(), int(s.player_position.x), int(s.player_position.y)]
	if key != _vc_key or _vc.is_empty():
		var t0 := Time.get_ticks_msec()
		_vc = s.view()
		_vc_key = key
		_perf("view", t0)
	return _vc
## 轻量读取：钱、体力、背包直接读账本的资源快照，日子和时刻读存档里的时钟（只读，和 view() 给的是同一份数据）。
var _lt := {}
var _lt_id := -1
func light() -> Dictionary:
	var id: int = s.ledger.get_instance_id()
	if id != _lt_id or _lt.is_empty():
		var res: Dictionary = s.ledger.resource_snapshot()
		var clock = JSON.parse_string(str(s.ledger.domain_snapshot(s.NS).get("clock", "{}")))
		var st: Dictionary = clock.get("state", {}) if clock is Dictionary else {}
		_lt = {"money": int(res.get("money", 0)), "stamina": float(res.get("stamina", 0)), "slots": res.get("slots", []), "day": int(st.get("day", 1)), "minute": int(st.get("minute", 360))}
		_lt_id = id
		if noon_check_day > 0: _noon_check()
	return _lt
## 已打开的关卡（直接读存档，比重建视图便宜得多）。
func opened_gates() -> Array:
	var id: int = s.ledger.get_instance_id()
	if id != _gates_id:
		_gates = s.ledger.domain_snapshot(s.NS).get("gates", []).duplicate()
		_gates_id = id
	return _gates
var _gates := []
var _gates_id := -1
## 连玩多年（2026-11-10）：每年第一天过了中午记一次村民在哪，查结局前后日程有没有人“不在任何图上”。
## 挂在 light() 里：走路（travel）、命令、过时间都会换账本，时钟一刷新就查。
func _noon_check() -> void:
	if int(_lt.day) > noon_check_day: noon_check_day = int(_lt.day)  # 那天中午前就睡了：顺延到下一天中午
	elif int(_lt.day) == noon_check_day and int(_lt.minute) >= 720:
		noon_check_day = -1
		npc_noon.append(npc_summary())


## 此刻村民在哪的概况：多少人在图上、睡着、在路上，分布在几张图，谁不在任何图上。
func npc_summary() -> Dictionary:
	var chars: Array = s.live_characters()
	var areas := {}
	var lost := []
	var out := {"day": today(), "minute": now(), "total": chars.size(), "visible": 0, "asleep": 0, "walking": 0, "festival": 0}
	for c in chars:
		if c.get("visible", false): out.visible += 1
		else: lost.append(str(c.get("name", c.get("id", ""))))
		if c.get("asleep", false): out.asleep += 1
		if c.get("walking", false): out.walking += 1
		if str(c.get("location_name", "")) == "节日会场": out.festival += 1
		if str(c.get("area", "")) != "": areas[str(c.area)] = true
	out["areas"] = areas.size()
	out["not_on_map"] = lost
	return out


func now() -> int: return int(light().minute)
func today() -> int: return int(light().day)
func stamina() -> float: return float(light().stamina)
func money() -> int: return int(light().money)


func _sync() -> void:
	chk.cur_day = today()
	chk.cur_minute = now()
	chk.cur_area = s.current_area()


var stamp_running := false


## 过一段时间（真实秒）。过了 26:00 会话自己结束这一天（晕倒），返回 false。
func pass_time(seconds: float) -> bool:
	var d0 := today()
	var left := seconds + _time_debt
	_time_debt = 0.0
	var t0 := Time.get_ticks_msec()
	while left > 0.0:
		var step := minf(left, 600.0)
		var r = s.advance_festival_activity(step) if stamp_running else s.advance_time(step)
		if not r is Dictionary or not r.get("ok", false):
			_sync()
			chk.issue(Checks.KIND_ERROR, "推进时间失败", "advance_time 返回 %s" % JSON.stringify(r).substr(0, 300), "按本路线玩到这一天这个时刻", "advance|" + str(r.get("error", "") if r is Dictionary else "null"))
			return false
		left -= step
		if today() != d0:
			_perf("advance", t0)
			return false
	_perf("advance", t0)
	return true


func act(action: String, args: Dictionary = {}, seconds: float = STEP_SECONDS) -> Dictionary:
	_sync()
	var t0 := Time.get_ticks_msec()
	var r = s.command(action, args)
	_perf("cmd:" + action, t0)
	chk.command(action, args, r)
	if not r is Dictionary: return {"ok": false, "error": "no_result"}
	# 动作本身的时间先记账，攒够 15 秒再推进（每推进一次会话就换一版账本，视图得重算）。
	if seconds > 0.0 and r.get("ok", false):
		_time_debt += seconds
		if _time_debt >= 15.0: pass_time(0.0)
	return r


func qty(item_id: String) -> int:
	var n := 0
	for e in light().slots:
		if str(e.get("id", "")) == item_id: n += int(e.get("quantity", 0))
	return n


const ItemNames = preload("res://runtime/item_names.gd")
func nm(id: String) -> String:
	var n: String = ItemNames.name_of(id)
	return n if n != "" else id


var chest_plot := ""
func chest_contents() -> Array:
	for m in v().get("machines", []):
		if str(m.get("device", "")) == "chest":
			chest_plot = str(m.plot_id)
			return m.get("contents", [])
	chest_plot = ""
	return []


func in_chest(id: String) -> int:
	var n := 0
	for e in chest_contents():
		if str(e.id) == id: n += int(e.quantity)
	return n


## 背包加箱子里的总数（看目标凑没凑齐用）。
func total(id: String) -> int:
	return qty(id) + in_chest(id)


func has_all_total(needs: Dictionary) -> bool:
	for id in needs:
		if str(id).begins_with("wish_"): continue
		if total(str(id)) < int(needs[id]): return false
	return true


func go_chest(why: String) -> bool:
	if chest_plot == "": chest_contents()
	if chest_plot == "": return false
	return go_near("farm", ClearMap.tile_center(ClearMap.tile_from_id(chest_plot)), ClearMap.REACH, why)


## 背包里不够的从箱子里取出来。取完背包里齐了返回 true。
func ensure(needs: Dictionary) -> bool:
	if has_all(needs): return true
	if not has_all_total(needs): return false
	if not go_chest("从箱子里取东西"): return false
	for id in needs:
		if str(id).begins_with("wish_"): continue
		var short := int(needs[id]) - qty(str(id))
		for e in chest_contents():
			if short <= 0: break
			if str(e.id) != str(id): continue
			var n := mini(short, int(e.quantity))
			if act("chest_take", {"plot_id": chest_plot, "item_id": str(id), "quality": int(e.quality), "quantity": n}, 0.5).get("ok", false): short -= n
	return has_all(needs)


## 材料（不是作物、鱼、采集物这些出货的东西）放进箱子，背包只留工具、种子、水和吃的。
func t_stash() -> void:
	chest_contents()
	if chest_plot == "": return
	var put := []
	var foods := edible()
	for e in v().get("inventory", []):
		var id := str(e.id)
		var item: Dictionary = Config.items().get(id, {})
		if item.get("tool", false) or id == "water" or id.ends_with("_seed") or id.ends_with("_sapling") or id == "bait" or foods.has(id): continue
		var cat := str(Economy.item_metadata(id).get("category", ""))
		if cat in SHIP_CATEGORIES: continue
		put.append([id, int(e.quality), int(e.quantity)])
	if put.is_empty() or not go_chest("把材料放进箱子"): return
	for p in put:
		var r := act("chest_put", {"plot_id": chest_plot, "item_id": p[0], "quality": p[1], "quantity": p[2]}, 0.5)
		if not r.get("ok", false) and str(r.get("error", "")) == "chest_full": break


## 还没有箱子：材料（按配方）够了就在家里做一个，放在家门口附近。
func t_make_chest() -> void:
	chest_contents()
	if chest_plot != "": return
	if qty("chest") <= 0:
		var cost: Dictionary = Config.production().get("recipes", {}).get("chest", {}).get("cost", {}).get("items", {"wood": 40})
		if not has_all_total(cost): return
		if not ensure(cost): return
		if not go_near("farm", ClearMap.HOME_DOOR + Vector2(0, 14), ClearMap.REACH, "做箱子"): return
		var r := act("craft", {"recipe_id": "chest"}, 5.0)
		chk.goal("chest", "做第一个箱子", "done" if r.get("ok", false) else "blocked", str(r.get("error", "")))
		if not r.get("ok", false): return
	var planned := {}
	for id in farm_plan: planned[id] = true
	for dy in range(1, 6):
		for dx in [-3, -4, 3, 4, -5, 5, -2, 2]:
			var tile := Vector2i((ClearMap.HOME_DOOR / 16.0).floor()) + Vector2i(dx, dy)
			var id := ClearMap.plot_id(tile)
			if id == "" or planned.has(id) or ClearMap.reserved(tile) or not walkable("farm", ClearMap.tile_center(tile)): continue
			if not go_near("farm", ClearMap.tile_center(tile), ClearMap.REACH, "放箱子"): continue
			if act("machine_place", {"plot_id": id, "item_id": "chest"}, 2.0).get("ok", false):
				chest_contents()
				return


var _bag_cap := 12
var _bag_cap_id := -1
func free_slots() -> int:
	# 背包容量只在升级后变：按账本版本记一次（读视图时顺便更新）
	if _vc_key.begins_with(str(s.ledger.get_instance_id()) + "|") or _bag_cap_id < 0:
		_bag_cap = int(v().get("bag", {}).get("capacity", 12))
		_bag_cap_id = s.ledger.get_instance_id()
	return _bag_cap - light().slots.size()


func has_all(needs: Dictionary) -> bool:
	for id in needs:
		if str(id).begins_with("wish_"): continue
		if qty(str(id)) < int(needs[id]): return false
	return true


func edible() -> Dictionary:
	var out := {}
	for f in v().get("foods", []): out[str(f.id)] = float(f.get("stamina", 0))
	return out


## 体力低时吃背包里能吃的东西（先吃回得少的）。
func eat_if_low(limit: float = 20.0) -> void:
	if stamina() >= limit: return
	var foods := edible()
	var best := ""
	var best_q := 0
	for e in v().get("inventory", []):
		var id := str(e.id)
		if foods.has(id) and int(want.get(id, 0)) < qty(id) and (best == "" or foods[id] < foods[best]):
			best = id
			best_q = int(e.quality)
	if best != "": act("eat", {"item_id": best, "quality": best_q}, 2.0)


func tired() -> bool:
	eat_if_low()
	return stamina() <= STAMINA_FLOOR


# ---------------------------------------------------------------- 走路

func area_open(area: String) -> bool:
	var opened: Array = opened_gates()
	for g in World.GATES:
		if area in World.GATES[g].get("opens", []) and not g in opened: return false
	return true


func walkable(area: String, pos: Vector2) -> bool:
	if Routes.walkable(area, pos): return true
	return World.gate_at(area, pos, opened_gates()) != ""


## 自动玩家自己的格子图：照村民寻路的格子图，打开了的关卡格改成能走。只给自动玩家用，不动村民的缓存。
var _grids := {}
var _grid_gates := {}
func _grid(area: String) -> AStarGrid2D:
	var opened: Array = opened_gates()
	var mine := []
	for g in opened:
		if World.GATES.has(g) and str(World.GATES[g].area) == area: mine.append(g)
	if mine.is_empty(): return Routes._grid(area)
	var key := ",".join(mine)
	if _grids.has(area) and _grid_gates.get(area, "") == key: return _grids[area]
	var f: Dictionary = TileMaps.facts(area)
	var g2 := AStarGrid2D.new()
	var size: Vector2i = f.size
	g2.region = Rect2i(Vector2i.ZERO, size)
	g2.cell_size = Vector2.ONE
	g2.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g2.update()
	for y in size.y:
		for x in size.x:
			if f.blocked[y * size.x + x] != 0: g2.set_point_solid(Vector2i(x, y), true)
	for g in mine:
		for r in World.GATES[g].cells:
			for y in range(int(r[1]), int(r[1]) + int(r[3])):
				for x in range(int(r[0]), int(r[0]) + int(r[2])):
					if g2.is_in_boundsv(Vector2i(x, y)): g2.set_point_solid(Vector2i(x, y), false)
	_grids[area] = g2
	_grid_gates[area] = key
	return g2


func _local(area: String, a: Vector2, b: Vector2) -> PackedVector2Array:
	if not TileMaps.has(area): return PackedVector2Array([a, b])
	var g := _grid(area)
	var ca := Vector2i((a / 16.0).floor())
	var cb := Vector2i((b / 16.0).floor())
	if not g.is_in_boundsv(ca) or not g.is_in_boundsv(cb): return PackedVector2Array()
	if ca == cb: return PackedVector2Array([a, b])
	var cells: Array[Vector2i] = g.get_id_path(ca, cb)
	if cells.is_empty(): return PackedVector2Array()
	var pts := PackedVector2Array([a])
	for i in range(1, cells.size() - 1): pts.append((Vector2(cells[i]) + Vector2(0.5, 0.5)) * 16.0)
	pts.append(b)
	return pts


func _plen(pts: PackedVector2Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()): n += pts[i - 1].distance_to(pts[i])
	return n


## 同 villager_routes.route，只是同图内走自动玩家的格子图（认得打开了的关卡）。
var _route_cache := {}
func find_route(area_a: String, a: Vector2, area_b: String, b: Vector2) -> Dictionary:
	var key := "%s:%d,%d|%s:%d,%d|%s" % [area_a, int(a.x), int(a.y), area_b, int(b.x), int(b.y), ",".join(opened_gates())]
	if _route_cache.has(key): return _route_cache[key]
	if _route_cache.size() > 20000: _route_cache.clear()
	var out := {"legs": [], "length": 0.0, "ok": false}
	var chain: Array = Routes._areas_between(area_a, area_b)
	if not chain.is_empty():
		var at := a
		var ok := true
		for i in chain.size():
			var area: String = chain[i]
			if i + 1 < chain.size():
				var best := {}
				var best_len := INF
				for p in Routes.portals(area):
					if p.to != chain[i + 1]: continue
					var pts := _local(area, at, p.at)
					if pts.is_empty(): continue
					var n := _plen(pts)
					if n < best_len:
						best_len = n
						best = {"pts": pts, "arrive": p.arrive}
				if best.is_empty():
					ok = false
					break
				out.legs.append({"area": area, "points": best.pts})
				out.length += best_len / 16.0
				at = best.arrive
			else:
				var pts := _local(area, at, b)
				if pts.is_empty():
					ok = false
					break
				out.legs.append({"area": area, "points": pts})
				out.length += _plen(pts) / 16.0
		out.ok = ok
	_route_cache[key] = out
	return out


func _nav_fail(area: String, pos: Vector2, reason: String, why: String) -> void:
	_sync()
	var key := "nav|%s|%d|%d|%s" % [area, int(pos.x) / 32, int(pos.y) / 32, reason.get_slice(" ", 0)]
	_nav_bad[key] = int(_nav_bad.get(key, 0)) + 1
	chk.issue(Checks.KIND_NAV, "走不到 %s（%s）" % [World.area_name(area) if World.AREAS.has(area) else area, why], "%s；目标 %s (%d,%d)，人在 %s (%d,%d)" % [reason, area, int(pos.x), int(pos.y), s.current_area(), int(s.player_position.x), int(s.player_position.y)],
		"新档按本路线玩到这一天，从当时位置按 villager_routes.route 走过去", key)


func move_factor() -> float:
	var m := float(v().get("movement_multiplier", 1.0))
	return 1.0 / maxf(m, 0.2)


func cross(from: String, to: String) -> Dictionary:
	var r: Dictionary = {"ok": false, "error": "exit_not_here"}
	if TileMaps.has(from):
		for e in TileMaps.facts(from).get("exits", []):
			var t: Dictionary = World.tile_target(e)
			if t.is_empty() or str(t.area) != to: continue
			if TileMaps.exit_rect(e).grow(12).has_point(s.player_position):
				r = s.travel_tile(str(e.name))
				chk.command("travel_tile", {"exit": str(e.name), "from": from, "to": to}, r)
				return r
	else:
		for id in World.EXITS:
			if World.EXITS[id].area == from and World.EXITS[id].to == to:
				r = s.travel(id)
				chk.command("travel", {"exit": id}, r)
				return r
	return r


## 走到 (area, pos)。路上过了 26:00 或者门锁着、关卡没开都返回 false。
func go(area: String, pos: Vector2, why: String = "") -> bool:
	if s.fishing_session != null and str(v().get("active_fish", "")) != "": end_fishing(str(v().get("active_fish", "")))
	if s.current_area() == area and s.player_position.distance_to(pos) < 1.0: return true
	if not area_open(area): return false
	var t0 := Time.get_ticks_msec()
	var r: Dictionary = find_route(s.current_area(), s.player_position, area, pos)
	_perf("route", t0)
	if not r.get("ok", false):
		_nav_fail(area, pos, "找不到路", why)
		return false
	var legs: Array = r.legs
	for i in legs.size():
		var leg: Dictionary = legs[i]
		var pts: PackedVector2Array = leg.points
		if str(leg.area) != s.current_area():
			_nav_fail(area, pos, "路线 %s 和所在地图 %s 对不上" % [leg.area, s.current_area()], why)
			return false
		var dist := 0.0
		for k in range(1, pts.size()): dist += pts[k - 1].distance_to(pts[k])
		if not pass_time(dist / WALK_SPEED * move_factor()): return false
		var end: Vector2 = pts[pts.size() - 1]
		s.set_player_position(end)
		if s.player_position.distance_to(end) > 0.5:
			_nav_fail(area, pos, "站不上 %s (%d,%d)" % [leg.area, int(end.x), int(end.y)], why)
			return false
		if i < legs.size() - 1:
			var crossed := cross(str(leg.area), str(legs[i + 1].area))
			if not crossed.get("ok", false):
				var err := str(crossed.get("error", ""))
				if err != "door_locked" and err != "gate_locked":
					_nav_fail(area, pos, "过不去 %s→%s：%s" % [leg.area, legs[i + 1].area, err], why)
				return false
			watch_scenes()
	watch_scenes()
	return s.current_area() == area and s.player_position.distance_to(pos) < 2.0


## 目标附近能站的点（由近到远）。
func spots_near(area: String, target: Vector2, reach: float) -> Array:
	var out := []
	if walkable(area, target): out.append(target)
	var r := 6.0
	while r <= reach - 2.0 and out.size() < 4:
		for k in 16:
			var p: Vector2 = target + Vector2.RIGHT.rotated(k * TAU / 16.0) * r
			if walkable(area, p): out.append(p)
		r += 6.0
	return out


func go_near(area: String, target: Vector2, reach: float, why: String = "") -> bool:
	if s.current_area() == area and s.player_position.distance_to(target) <= reach - 2.0: return true
	if not area_open(area): return false
	var tried := 0
	for p in spots_near(area, target, reach):
		if tried >= 3: break
		tried += 1
		var r: Dictionary = find_route(s.current_area(), s.player_position, area, p)
		if r.get("ok", false): return go(area, p, why)
	_nav_fail(area, target, "目标附近 %d 以内没有能走到的地方" % int(reach), why)
	return false


## 一张图的进口（从别的图走进来时的到达点），去“看一看”这张图用。
func entry_point(area: String) -> Variant:
	if _entry_points.is_empty():
		for a in World.AREAS:
			for p in Routes.portals(a):
				if not _entry_points.has(str(p.to)): _entry_points[str(p.to)] = p.arrive
	return _entry_points.get(area)


## 进图、醒来时界面会自动演的剧情：好感剧情（story_due）和主线过场（main_due）。自动玩家照着“看完”。
func watch_scenes() -> void:
	for _i in 3:
		var due: Dictionary = s.story_due()
		if due.is_empty(): break
		var r := act("story_finish", {"event_id": str(due.event_id), "choices": []}, 3.0)
		if not r.get("ok", false): break
	for _i in 3:
		var m: Dictionary = s.main_due()
		if m.is_empty() or not m.has("scene_id"): break
		var r := act("main_story_finish", {"scene_id": str(m.scene_id)}, 3.0)
		if not r.get("ok", false): break


# ---------------------------------------------------------------- 一天

func play_day() -> void:
	var d := today()
	_sync()
	want = goal_needs()
	watch_scenes()
	t_letters()
	var fest: Dictionary = s.festival_status()
	t_farm()
	if prof.animals: t_animals()
	if t_boxes() > 0: t_release()
	if not v().get("insects", []).is_empty(): t_insects()
	if not fest.is_empty():
		t_festival(fest)
	elif d % 7 != 6 or route != "farming":
		run_blocks(d)
	if today() != d:
		passed_out_days += 1
		return
	if today() == d:
		for npc in appointments:
			if int(appointments[npc].get("day", 0)) == d and now() < int(appointments[npc].get("to", 1080)) - 20:
				t_wishes(true)
				break
	if prof.repairs: t_hunt()
	if prof.repairs: t_wild()
	if now() < HOME_BY: t_farm()
	want = goal_needs()
	t_ship()
	t_make_chest()
	t_stash()
	go_home_and_sleep(d)


func run_blocks(d: int) -> void:
	var wd := (d - 1) % 7
	var blocks := []
	if need_seeds(): blocks.append("grocery")
	blocks.append("bag")
	blocks.append("gift")
	if prof.repairs: blocks.append("repairs")
	blocks.append("board")
	if prof.order: blocks.append("order")
	if wd in prof.wood_days: blocks.append("wood")
	if wd in prof.mine_days: blocks.append("mine")
	if wd in prof.mine_days and prof.repairs: blocks.append("trial")
	blocks.append("smelt")
	if prof.repairs: blocks.append("altar")
	if prof.repairs: blocks.append("story")
	if prof.repairs: blocks.append("grind")
	if prof.repairs: blocks.append("hunt")
	if prof.repairs: blocks.append("wild")
	if prof.repairs: blocks.append("train")
	if prof.repairs: blocks.append("duels")
	blocks.append("buy_needs")
	blocks.append("social")
	blocks.append("wishes")
	if prof.forage: blocks.append("forage")
	if prof.bugs > 0: blocks.append("bugs")
	if prof.fish > 0: blocks.append("fish")
	if prof.explore: blocks.append("explore")
	blocks.append("upgrades")
	blocks.append("gates")
	blocks.append("craft")
	blocks.append("claims")
	blocks.append("naturalist")
	blocks.append("gift")
	if route == "farming": blocks.append("wood")
	for b in blocks:
		if today() != d or now() >= HOME_BY: break
		if appointment_soon(): t_wishes()
		if b in ["wood", "mine", "trial", "forage", "fish", "bugs"] and not make_room(2): continue
		match b:
			"grocery": t_grocery()
			"bag": t_bag()
			"gift": t_gift()
			"repairs": t_repairs()
			"board": t_board()
			"order": t_order()
			"wood": t_wood()
			"mine": t_mine()
			"trial": t_trial()
			"smelt": t_smelt()
			"altar": t_altar()
			"story": t_story()
			"grind": t_grind()
			"hunt": t_hunt()
			"wild": t_wild()
			"train": t_train()
			"duels": t_duels()
			"social": t_social(int(prof.talks))
			"wishes": t_wishes()
			"forage": t_forage()
			"bugs": t_bugs(int(prof.bugs))
			"fish": t_fish(int(prof.fish))
			"explore": t_explore()
			"upgrades": t_upgrades()
			"gates": t_gates()
			"craft": t_craft()
			"buy_needs": t_buy_needs()
			"claims": t_claims()
			"naturalist": t_naturalist()


func go_home_and_sleep(d: int) -> void:
	if today() != d: return
	if not go_near("farm", ClearMap.HOME_DOOR + Vector2(0, 14), ClearMap.REACH, "回家睡觉"):
		chk.issue(Checks.KIND_NAV, "晚上回不了家", "人在 %s (%d,%d)" % [s.current_area(), int(s.player_position.x), int(s.player_position.y)], "按本路线玩到这一天晚上", "nav_home")
	if today() != d: return
	last_sleep_stamina = int(round(stamina()))
	if stamina() <= 0.5: exhausted_days += 1
	var r := act("sleep", {"expected_day": d}, 0.0)
	if not r.get("ok", false):
		chk.issue(Checks.KIND_ERROR, "睡觉失败：%s" % str(r.get("error", "")), JSON.stringify(r).substr(0, 300), "按本路线玩到这一天晚上在家门口睡觉", "sleep|" + str(r.get("error", "")))
		pass_time(1600.0)


# ---------------------------------------------------------------- 目标需要的东西（留着不卖）

## 背包还是开局 12 格、也没有箱子时，先专心赚钱升背包，不囤修复、工具、心愿的材料（只留接了的委托要的）。
func early_bag() -> bool:
	return int(v().get("bag", {}).get("capacity", 12)) <= 12 and chest_plot == "" and chest_contents().is_empty() and qty("chest") == 0


func goal_needs() -> Dictionary:
	var out := {}
	var view := v()
	var early := early_bag()
	# 下一处惊蛰宫修复
	for r in view.get("progression", {}).get("regions", []):
		if r.get("restored", false): continue
		for id in r.get("cost", {}).get("items", {}):
			if not early: out[id] = int(out.get(id, 0)) + int(r.cost.items[id])
			chk.need(str(id), "惊蛰宫修复·" + str(r.get("name", r.id)))
		break
	# 想升级的工具
	var tools: Dictionary = Config.production().get("tools", {})
	for t in upgrade_order():
		var lv := int(view.get("tool_levels", {}).get(t, 0))
		if lv < tools.get(t, []).size() and lv < 2:
			for id in tools[t][lv].get("items", {}):
				if not early: out[id] = maxi(int(out.get(id, 0)), int(tools[t][lv].items[id]))
				chk.need(str(id), "工具升级·" + t)
			break
	# 炼锭（2026-11-11）：缺的锭换成矿石（五块一锭）和煤（一块一锭）；还没有踏鞴炉先攒做炉子的材料
	var ingots := 0
	for ingot in SMELT:
		var short := int(out.get(ingot, 0)) - total(ingot)
		if short <= 0: continue
		ingots += short
		out[SMELT[ingot]] = int(out.get(SMELT[ingot], 0)) + short * SMELT_ORE
		out["coal"] = int(out.get("coal", 0)) + short
		chk.need(SMELT[ingot], "炼" + nm(ingot))
	if ingots > 0 and furnace_plot() == "" and qty("furnace") <= 0:
		var fc := furnace_cost()
		for id in fc:
			out[id] = int(out.get(id, 0)) + int(fc[id])
			chk.need(str(id), "做踏鞴炉")
	# 关卡（断桥）：材料也攒（2026-11-12：原来只记了要什么，没去攒，断桥五年都没开）
	for g in World.GATES:
		if g in view.get("gates", []): continue
		var c: Dictionary = World.gate_cost(g)
		for id in c.get("items", {}):
			if not early and g == "aoba_bridge": out[id] = maxi(int(out.get(id, 0)), int(c.items[id]))
			chk.need(str(id), "关卡·" + str(World.GATES[g].name))
	# 天镜湖修船
	if not s._snapshot().has("boat") and not early:
		var bc: Dictionary = World.boat_cost()
		for id in bc.get("items", {}):
			out[id] = maxi(int(out.get(id, 0)), int(bc.items[id]))
			chk.need(str(id), "修天镜湖的船")
	# 节日展品：秋丰收祭前留一件最好的作物，冬工艺展前备一件料理或加工品
	var day := int(view.get("day", 1))
	for k in range(0, 15):
		var season: String = ["spring", "summer", "autumn", "winter"][((day + k - 1) / 28) % 4]
		var fid := Village.festival_on(season, (day + k - 1) % 28 + 1)
		if fid == "": continue
		var game := FestivalGames.game_of(fid)
		if game == "" : game = str(Village.festival(fid).get("game", ""))
		if game == "harvest":
			var best := best_crop()
			if best.is_empty():
				# 手上、箱子里都没有作物：买一件当季最便宜的（2026-11-11：五年里三条路线都没参加成）
				var cheap := cheapest_offer(func(id): return Config.crops().has(id))
				if cheap != "":
					out[cheap] = maxi(int(out.get(cheap, 0)), 1)
					chk.need(cheap, "节日·秋丰收祭的展品")
			else: out[best.id] = int(out.get(best.id, 0)) + 1
		elif game == "craft":
			var have := craft_exhibit()
			# 已经有的那件留着别卖（2026-11-11：原来买到手第二天就不算要的了，被当加工品出货卖掉）
			if not have.is_empty(): out[have.id] = maxi(int(out.get(have.id, 0)), 1)
			else:
				var cheap := ""
				var cheap_p := 1 << 30
				for m in view.get("merchants", []):
					for o in m.get("offers", []):
						if str(Economy.item_metadata(str(o.item_id)).get("category", "")) in ["food", "processed_good"] and int(o.price) < cheap_p and str(view.season) in o.get("seasons", [str(view.season)]):
							cheap = str(o.item_id)
							cheap_p = int(o.price)
				if cheap != "":
					out[cheap] = 1
					chk.need(cheap, "节日·冬物产与工艺展的展品")
				else:
					no_craft_offer = true
	# 风物志还没捐的标本各留 1 个
	for ch in s.naturalist_status().get("chapters", []):
		if ch.get("claimed", false): continue
		for it in ch.get("items", []):
			if not it.get("donated", false): out[str(it.id)] = maxi(int(out.get(str(it.id), 0)), 1)
	# 房子 1 级（木材 150 + 5000 元）：钱过 3000 后开始攒木材
	if not early and int(view.get("kitchen", {}).get("house", 0)) == 0 and int(view.get("money", 0)) >= 3000:
		var hu: Array = Config.production().get("house", [])
		if not hu.is_empty():
			for id in hu[0].get("items", {}):
				out[id] = maxi(int(out.get(id, 0)), int(hu[0].items[id]))
				chk.need(str(id), "房子升级到 1 级")
	# 接了的委托
	for q in view.get("progression", {}).get("quests", []):
		if q.get("claimed", false) or q.get("expired", false): continue
		for id in q.get("needs", {}):
			out[id] = int(out.get(id, 0)) + int(q.needs[id])
			chk.need(str(id), "委托·" + str(q.get("title", q.quest_id)))
	# 季节大订单
	if prof.order:
		for i in s.season_order_status().get("items", []):
			out[str(i.id)] = int(out.get(str(i.id), 0)) + maxi(0, int(i.required) - int(i.delivered))
			chk.need(str(i.id), "季节大订单")
	# 能做的心愿（交物）
	for npc in view.get("social", {}):
		var w := next_wish(npc)
		if w.is_empty() or w.kind != "give": continue
		for id in w.needs:
			if not early: out[id] = int(out.get(id, 0)) + int(w.needs[id])
			chk.need(str(id), "心愿·%s %d心" % [Village.name_of(npc), int(w.star)])
	return out


func next_wish(npc: String) -> Dictionary:
	var st: Dictionary = v().get("social", {}).get(npc, {})
	var stars := int(st.get("stars", 0))
	var done: Array = st.get("npc", {}).get("wishes", []).map(func(x): return int(x))
	var info: Dictionary = Config.WISH_INFO.get(npc, {})
	var keys: Array = info.keys().map(func(k): return int(k))
	keys.sort()
	for star in keys:
		if star > stars: break
		if star in done: continue
		var row: Dictionary = Village.person(npc).get("wishes", {}).get(str(star), {})
		var req: Dictionary = Config.social().npcs.get(npc, {}).get("wishes", {}).get(str(star), {})
		return {"star": star, "kind": str(row.get("kind", "give")), "needs": req, "meet": str(row.get("meet", "")), "title": str(row.get("title", ""))}
	return {}


# ---------------------------------------------------------------- 信件、剧情

func t_letters() -> void:
	var st: Dictionary = s.letters_status()
	var todo := []
	for l in st.get("letters", []):
		if not l.get("read", false) or l.get("pending", false): todo.append(l)
	if todo.is_empty(): return
	if not go_near("farm", ClearMap.HOME_DOOR + Vector2(0, 14), ClearMap.REACH, "看信"): return
	for l in todo:
		if not l.get("read", false): act("letter_read", {"letter_id": str(l.id)}, 1.0)
		elif l.get("pending", false): act("letter_claim", {"letter_id": str(l.id)}, 0.5)


# ---------------------------------------------------------------- 种田

func build_farm_plan() -> void:
	var center: Vector2 = ClearMap.HOME_DOOR + Vector2(-40, 120)
	var cand := []
	for y in ClearMap.HEIGHT:
		for x in ClearMap.WIDTH:
			var t := Vector2i(x, y)
			if not ClearMap.cultivable(t, {}) or ClearMap.reserved(t) or ClearMap.greenhouse_tile(t): continue
			var c := ClearMap.tile_center(t)
			if c.distance_to(ClearMap.HOME_DOOR) < 64 or c.distance_to(Vector2(816, 310)) < 56: continue
			if not walkable("farm", c): continue
			cand.append([c.distance_to(center), ClearMap.plot_id(t), t])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var chosen: Array = cand.slice(0, 120)
	# 一行一行来回走，省路
	chosen.sort_custom(func(a, b): return a[2].y < b[2].y or (a[2].y == b[2].y and (a[2].x < b[2].x if a[2].y % 2 == 0 else a[2].x > b[2].x)))
	farm_plan = chosen.map(func(e): return e[1])
	# 补水点：农场上离田最近的水边
	var best = null
	var best_d := INF
	for y in range(0, int(ClearMap.WORLD.y), 16):
		for x in range(0, int(ClearMap.WORLD.x), 16):
			var p := Vector2(x + 8, y + 8)
			if ClearMap.near_water(p, {}) and p.distance_to(center) < best_d:
				best = p
				best_d = p.distance_to(center)
	water_spot = best
	if best == null: chk.issue(Checks.KIND_NAV, "农场上找不到补水的水边", "ClearMap.near_water 在农场没有一处为真", "新档开局", "no_water_spot")


func plots_target() -> int:
	return int(prof.plots.get(str(v().season), 0))


func near_plot(id: String) -> bool:
	var c := ClearMap.tile_center(ClearMap.tile_from_id(id))
	if s.current_area() == "farm" and s.player_position.distance_to(c) <= ClearMap.REACH - 4: return true
	return go_near("farm", c, ClearMap.REACH, "种田")


func refill_if_needed() -> bool:
	if qty("water") > 0: return true
	if water_spot == null: return false
	if not go("farm", water_spot, "补水"): return false
	return act("refill", {"operation_id": "bot_refill_%d_%d" % [today(), now()], "request_seq": int(v().next_request_seq), "save_id": str(v().save_id)}, 2.0).get("ok", false)


func seed_choice(days_left: int) -> String:
	var best := ""
	var best_n := 0
	for c in v().get("crop_choices", []):
		if not c.get("in_season", false) or not c.get("available", true): continue
		if int(c.get("usable_quantity", 0)) <= 0: continue
		if int(c.get("maturity_days", 99)) > days_left - 1: continue
		if int(c.usable_quantity) > best_n:
			best = str(c.crop_id)
			best_n = int(c.usable_quantity)
	return best


func t_farm() -> void:
	var d := today()
	var view := v()
	var days_left := 28 - (int(view.day) - 1) % 28
	var plots := {}
	for p in view.get("plots", []): plots[str(p.id)] = p
	# 收获、清掉枯死的
	for id in plots.keys():
		if today() != d or tired(): return
		var p: Dictionary = plots[id]
		if p.get("withered", false):
			if near_plot(id): act("clear_withered", {"plot_id": id})
		elif str(p.get("crop", "")) != "" and str(p.get("stage", "")) == "harvest":
			if near_plot(id):
				var r := act("harvest", {"plot_id": id})
				if not r.get("ok", false) and str(r.get("error", "")) == "inventory_full":
					bag_full_days[today()] = true
					if not make_room(2): return
					if near_plot(id): act("harvest", {"plot_id": id})
	# 浇水
	view = v()
	for p in view.get("plots", []):
		if today() != d or tired() or now() >= 1380: return
		if str(p.get("crop", "")) == "" or p.get("watered", false) or str(p.get("stage", "")) == "harvest" or p.get("withered", false): continue
		if not refill_if_needed(): break
		if near_plot(str(p.id)): act("water", {"plot_id": str(p.id)})
	# 耕地、播种
	var target := plots_target()
	if target <= 0: return
	view = v()
	plots.clear()
	for p in view.get("plots", []): plots[str(p.id)] = p
	var planted := 0
	for id in farm_plan.slice(0, target):
		if today() != d or tired() or now() >= 1380: return
		var p: Dictionary = plots.get(id, {})
		if str(p.get("crop", "")) != "": continue
		var crop := seed_choice(days_left)
		if crop == "": break
		if not near_plot(id): continue
		if not p.get("tilled", false):
			if not act("till", {"plot_id": id}).get("ok", false): continue
		if act("sow", {"plot_id": id, "crop_id": crop}).get("ok", false):
			planted += 1
			if refill_if_needed() and near_plot(id): act("water", {"plot_id": id})


func need_seeds() -> bool:
	var target := plots_target()
	if target <= 0: return false
	var days_left := 28 - (today() - 1) % 28
	if days_left < 5: return false
	var empty := 0
	var planted := {}
	for p in v().get("plots", []):
		if str(p.get("crop", "")) != "": planted[str(p.id)] = true
	for id in farm_plan.slice(0, target):
		if not planted.has(id): empty += 1
	var seeds := 0
	for c in v().get("crop_choices", []):
		if c.get("in_season", false) and int(c.get("maturity_days", 99)) <= days_left - 1: seeds += int(c.get("usable_quantity", 0))
	return empty > seeds + 2


func shop_open(shop: String) -> bool:
	for m in v().get("merchants", []):
		if str(m.id) == shop: return str(m.get("locked_reason", "")) in ["", "not_nearby", "shop_location_required", "out_of_reach"] or m.get("available", false)
	return false


func merchant(shop: String) -> Dictionary:
	for m in v().get("merchants", []):
		if str(m.id) == shop: return m
	return {}


## 去店里柜台前（店开着、门开着才去）。
func go_shop(shop: String, why: String) -> bool:
	var site: Dictionary = ClearMap.SITES.get(shop, {})
	if site.is_empty(): return false
	var m := merchant(shop)
	var m_now := now()
	if not m.is_empty() and m.has("close_minute") and m_now >= int(m.close_minute) - 20: return false
	# 店铺视图按“人在店里”算好了开没开、店主在不在（午饭、休息日、坏天气）；店主暂时不在就等半小时再看，最多三回
	for _i in 4:
		m = merchant(shop)
		var why_closed := str(m.get("locked_reason", "")) if not m.is_empty() else ""
		if why_closed == "": break
		chk.goal("shop|" + shop, "进店·" + str(m.get("name", shop)), "blocked", why_closed)
		if why_closed != "shop_keeper_away" or _i == 3 or now() >= int(m.get("close_minute", 1020)) - 60: return false
		pass_time(30.0)
	m_now = now()
	var room := str(site.area)
	var view := v()
	var fest := Village.festival_on(str(view.season), (int(view.day) - 1) % 28 + 1) != ""
	if not Village.room(room).is_empty() and not Village.door_open(room, m_now + 10, (int(view.day) - 1) % 7, fest): return false
	return go_near(room, Vector2(site.position[0], site.position[1]), float(site.reach), why)


func t_grocery() -> void:
	var view := v()
	if now() < 540: pass_time(540 - now())
	if not make_room(1): return
	if not go_shop("mira_grocery", "买种子"): return
	var days_left := 28 - (today() - 1) % 28
	var target := plots_target()
	var empty := target
	for p in v().get("plots", []):
		if str(p.get("crop", "")) != "" and p.id in farm_plan.slice(0, target): empty -= 1
	var have := 0
	for c in v().get("crop_choices", []):
		if c.get("in_season", false) and int(c.get("maturity_days", 99)) <= days_left - 1: have += int(c.get("usable_quantity", 0))
	var want_n := empty - have
	if want_n <= 0: return
	var offers := []
	for o in merchant("mira_grocery").get("offers", []):
		if not str(view.season) in o.get("seasons", []): continue
		var crop := str(o.item_id).trim_suffix("_seed")
		var mature := 99
		for c in view.get("crop_choices", []):
			if str(c.get("seed_item", "")) == str(o.item_id): mature = int(c.get("maturity_days", 99))
		if mature > days_left - 1: continue
		offers.append(o)
	if offers.is_empty(): return
	# 农业偏重挑贵的（收益高），其余挑便宜的
	offers.sort_custom(func(a, b): return int(a.price) > int(b.price) if route == "farming" else int(a.price) < int(b.price))
	var reserve := 150
	var bag_price := int(v().get("bag", {}).get("upgrade", {}).get("price", 0))
	if early_bag() and bag_price > 0 and money() > bag_price / 2: reserve = maxi(reserve, money() / 3)
	for o in offers:
		var can := mini(want_n, (money() - reserve) / maxi(1, int(o.price)))
		if can < 4 and o != offers[offers.size() - 1]: continue
		if can <= 0:
			money_short["买种子"] = int(money_short.get("买种子", 0)) + 1
			chk.goal("money|seeds", "钱够买种子", "blocked", "钱不够买种子")
			break
		var r := act("buy", {"offer_id": str(o.offer_id), "quantity": can}, 2.0)
		if not r.get("ok", false) and str(r.get("error", "")) == "shop_keeper_away":
			pass_time(60.0)
			if not go_shop("mira_grocery", "买种子"): return
			r = act("buy", {"offer_id": str(o.offer_id), "quantity": can}, 2.0)
		if r.get("ok", false):
			want_n -= can
		if want_n <= 0: break


## 出货。tight 为真时腾地方：材料等目标不要的也卖掉，不留送礼和吃的。
## 平时留：目标要的数量；送礼的东西最多留两种各 2 个；能吃的最多留一种 3 个。
func t_ship(tight: bool = false) -> void:
	var view := v()
	var lines := []
	var foods := edible()
	var gift_kinds := 0
	var food_kinds := 0
	var kept := {}
	for e in view.get("inventory", []):
		var id := str(e.id)
		if kept.has(id): continue
		var meta: Dictionary = Economy.item_metadata(id)
		var cat := str(meta.get("category", ""))
		var item: Dictionary = Config.items().get(id, {})
		if item.get("tool", false) or id == "water" or id.ends_with("_seed") or id.ends_with("_sapling") or id == "bait" or unsellable.has(id): continue
		if not cat in SHIP_CATEGORIES and not tight: continue
		var keep := maxi(0, int(want.get(id, 0)) - in_chest(id))
		if not tight:
			if foods.has(id) and food_kinds < 1:
				keep += 3
				food_kinds += 1
			elif prof.gifts and cat in ["crop", "fruit", "forage", "fish"] and gift_kinds < 2:
				keep += SELL_KEEP
				gift_kinds += 1
		kept[id] = true
		var n := qty(id) - keep
		if n > 0: lines.append([id, n])
	if lines.is_empty(): return
	var site: Dictionary = ClearMap.SITES.shipping_bin
	if not go_near("farm", Vector2(site.position[0], site.position[1]), float(site.reach), "出货"): return
	for l in lines:
		var left: int = l[1]
		for e in v().get("inventory", []):
			if left <= 0: break
			if str(e.id) != l[0]: continue
			var n := mini(left, int(e.quantity))
			var r := act("ship", {"item_id": l[0], "quality": int(e.quality), "quantity": n}, 0.4)
			if r.get("ok", false): left -= n
			elif str(r.get("error", "")) in ["unresolved_sale_price", "not_shippable"]:
				unsellable[l[0]] = true
				break


## 背包至少空出 n 格（不够就去出货箱腾地方）。
func make_room(n: int = 3) -> bool:
	if free_slots() >= n: return true
	t_ship(false)
	if free_slots() >= n: return true
	t_ship(true)
	return free_slots() >= n


# ---------------------------------------------------------------- 畜牧

func t_animals() -> void:
	var view := v()
	var animals: Array = view.get("livestock", {}).get("animals", [])
	if animals.is_empty():
		if money() >= 2500 and now() >= 540 and now() < 960: t_buy_animal()
		return
	var pen := ClearMap.pen_rect()
	if not go_near("farm", pen.get_center() + Vector2(0, pen.size.y / 2 + 12), 40, "喂动物"): return
	if int(view.livestock.get("hay", 0)) < animals.size(): act("animal_feed", {"quantity": animals.size()}, 1.0)
	for a in animals:
		if tired(): break
		act("animal_care", {"animal_id": str(a.id)}, 0.8)
		act("animal_collect", {"animal_id": str(a.id)}, 0.8)


func t_buy_animal() -> void:
	if not go_shop("suhe_ranch", "买动物"): return
	var species: Array = Config.livestock().get("species", {}).keys()
	species.sort()
	for sp in ["chicken", "hen"] + species:
		if not sp in species: continue
		var r := act("animal_buy", {"species": sp}, 2.0)
		if r.get("ok", false):
			chk.goal("animal", "买第一只动物", "done")
			return
		chk.goal("animal", "买第一只动物", "blocked", str(r.get("error", "")))
		break


# ---------------------------------------------------------------- 委托、订单、心愿、社交

## 目标要的东西商店有卖就去买（心愿交物、修复材料等）；一天最多花掉三成的钱。
func t_buy_needs() -> void:
	var budget := int(money() * 0.3)
	if budget < 50: return
	var by_shop := {}
	var season := str(v().season)
	for m in v().get("merchants", []):
		for o in m.get("offers", []):
			var id := str(o.get("item_id", ""))
			if not want.has(id) or not season in o.get("seasons", [season]): continue
			var short := int(want[id]) - qty(id)
			if short <= 0: continue
			by_shop[str(m.id)] = by_shop.get(str(m.id), []) + [[o, mini(short, budget / maxi(1, int(o.price)))]]
	for shop in by_shop:
		if budget < 50 or now() >= HOME_BY - 90: return
		if not make_room(2): return
		if not go_shop(shop, "买目标要的材料"): continue
		for pair in by_shop[shop]:
			var o: Dictionary = pair[0]
			var n: int = mini(int(pair[1]), budget / maxi(1, int(o.price)))
			if n <= 0: continue
			var r := act("buy", {"offer_id": str(o.offer_id), "quantity": n}, 2.0)
			if not r.get("ok", false) and str(r.get("error", "")) == "shop_keeper_away":
				pass_time(60.0)
				r = act("buy", {"offer_id": str(o.offer_id), "quantity": n}, 2.0)
			if r.get("ok", false): budget -= n * int(o.price)


func t_board() -> void:
	var view := v()
	var active := 0
	for q in view.get("progression", {}).get("quests", []):
		if q.get("claimed", false) or q.get("expired", false): continue
		active += 1
		var key := "quest|" + str(q.instance_id)
		var left: Dictionary = {}
		for id in q.get("needs", {}):
			var n := int(q.needs[id]) - int(q.get("delivered", {}).get(id, 0))
			if n > 0: left[id] = n
		var ok := true
		if has_all_total(left): ensure(left)
		for id in left:
			var have := qty(str(id))
			if have <= 0:
				ok = false
				continue
			var r := act("quest_deliver", {"instance_id": str(q.instance_id), "item_id": str(id), "quantity": mini(have, int(left[id]))}, 1.0)
			if not r.get("ok", false) or have < int(left[id]): ok = false
		if ok:
			var c := act("quest_claim", {"instance_id": str(q.instance_id)}, 1.0)
			if c.get("ok", false): chk.goal(key, "委托·" + str(q.get("title", "")), "done")
			else: chk.goal(key, "委托·" + str(q.get("title", "")), "blocked", "领奖失败：" + str(c.get("error", "")))
		else:
			chk.goal(key, "委托·" + str(q.get("title", "")), "blocked", "缺 " + ", ".join(left.keys()))
	# 每三天看一次告示板（委托板在商店街）
	if (today() % 3 != 1 and route != "explore_social") or active >= 3: return
	var board: Array = view.get("board", [])
	var pick := []
	for b in board:
		if b.get("taken", false): continue
		if has_all(b.get("needs", {})) or route == "explore_social": pick.append(b)
	if pick.is_empty(): return
	if not go_near(ClearMap.ORDER_BOARD.area, Vector2(ClearMap.ORDER_BOARD.position[0], ClearMap.ORDER_BOARD.position[1]), float(ClearMap.ORDER_BOARD.reach), "看委托板"): return
	for b in pick:
		if active >= 3: break
		var r := act("quest_accept", {"quest_id": str(b.id)}, 1.0)
		if r.get("ok", false):
			active += 1
			chk.goal("quest|" + str(r.get("instance_id", r.get("result", {}).get("instance_id", b.id))), "委托·" + str(b.get("title", "")), "blocked", "刚接")


func t_order() -> void:
	var st: Dictionary = s.season_order_status()
	if st.is_empty() or st.get("completed", false): return
	var key := "order|" + str(st.get("key", ""))
	var give := []
	var missing := []
	for i in st.get("items", []):
		var left := int(i.required) - int(i.delivered)
		if left <= 0: continue
		var have := qty(str(i.id))
		if have > 0: give.append([str(i.id), mini(have, left)])
		if have < left: missing.append("%s 还差 %d" % [str(i.get("name", i.id)), left - have])
	chk.goal(key, "季节大订单·" + str(st.get("name", "")), "blocked", "；".join(missing) if not missing.is_empty() else "待交")
	if give.is_empty(): return
	var grab := {}
	for g in give:
		if in_chest(g[0]) > 0: grab[g[0]] = qty(g[0]) + mini(in_chest(g[0]), g[1])
	if not grab.is_empty(): ensure(grab)
	if not go_near(ClearMap.ORDER_BOARD.area, Vector2(ClearMap.ORDER_BOARD.position[0], ClearMap.ORDER_BOARD.position[1]), float(ClearMap.ORDER_BOARD.reach), "交季节大订单"): return
	for g in give: act("order_deliver", {"item_id": g[0], "quantity": g[1]}, 1.0)
	if s.season_order_status().get("completed", false): chk.goal(key, "季节大订单·" + str(st.get("name", "")), "done")


var _chars := []
var _chars_key := ""
func characters() -> Array:
	var key := "%d|%d" % [s.ledger.get_instance_id(), now()]
	if key != _chars_key:
		var t0 := Time.get_ticks_msec()
		_chars = s.live_characters()
		_chars_key = key
		_perf("characters", t0)
	return _chars


func npc_here(npc: String) -> Dictionary:
	for c in characters():
		if str(c.id) == npc: return c
	return {}


## 走到村民跟前（村民在走路的话多追两次）。
func reach_npc(npc: String, why: String) -> bool:
	for _i in 3:
		var c := npc_here(npc)
		if c.is_empty() or not c.get("available", false) or not c.get("visible", true): return false
		var area := str(c.area)
		if not area_open(area) or area == "home": return false
		if not Village.room(area).is_empty():
			var view := v()
			var fest := Village.festival_on(str(view.season), (int(view.day) - 1) % 28 + 1) != ""
			if not Village.door_open(area, now() + 5, (int(view.day) - 1) % 7, fest) and s.current_area() != area: return false
		var pos := Vector2(c.position[0], c.position[1])
		if not go_near(area, pos, ClearMap.NPC_REACH - 4, why): return false
		var c2 := npc_here(npc)
		if str(c2.get("area", "")) == s.current_area() and s.player_position.distance_to(Vector2(c2.position[0], c2.position[1])) <= ClearMap.NPC_REACH - 2: return true
	return false


func gift_pick(npc: String) -> Dictionary:
	var cand: Dictionary = s.gift_candidates(npc)
	if not cand.get("available", false): return {}
	var best := {}
	var rank := {"love": 4, "loved": 4, "like": 3, "liked": 3, "neutral": 1}
	var best_r := 0
	for it in cand.get("items", []):
		var id := str(it.item_id)
		if qty(id) - int(want.get(id, 0)) <= 0: continue
		var tier := str(Village.gift_tier(npc, id))
		var r := int(rank.get(tier, 0))
		if r > best_r or (r == best_r and r > 0 and int(it.quality) > int(best.get("quality", 0))):
			best = {"item_id": id, "quality": int(it.quality), "tier": tier}
			best_r = r
	if best_r < 3 and route != "explore_social": return {}
	return best if best_r >= 1 else {}


func t_social(n: int) -> void:
	if n <= 0: return
	var talked := 0
	var tries := 0
	var cand := []
	for c in characters():
		if not c.get("available", false) or c.get("talked_today", false) or c.get("asleep", false): continue
		var area := str(c.area)
		if not area_open(area) or area == "home": continue
		var r: Dictionary = find_route(s.current_area(), s.player_position, area, Vector2(c.position[0], c.position[1]))
		if not r.get("ok", false): continue
		var st: Dictionary = v().get("social", {}).get(str(c.id), {})
		cand.append([float(r.length) - float(st.get("stars", 0)) * 3.0, str(c.id)])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	for e in cand:
		if talked >= n or tries >= n * 2 or now() >= HOME_BY - 60: break
		tries += 1
		var npc: String = e[1]
		if not reach_npc(npc, "找村民说话"): continue
		var r := act("talk", {"npc_id": npc}, 3.0)
		if r.get("ok", false): talked += 1
		if prof.gifts:
			var g := gift_pick(npc)
			if not g.is_empty() and reach_npc(npc, "送礼"): act("gift", {"npc_id": npc, "item_id": g.item_id, "quality": g.quality}, 2.0)
		try_wish(npc, true)


## 心愿：交物（有东西就交）、商量（当面答应）、在家（对方在家时）、约定（先约，到那天 16:00～18:00 去约好的地方）。
func try_wish(npc: String, already_there: bool = false) -> void:
	var w := next_wish(npc)
	if w.is_empty(): return
	var key := "wish|%s|%d" % [npc, int(w.star)]
	var title := "心愿·%s %d心（%s）" % [Village.name_of(npc), int(w.star), str(w.title)]
	match str(w.kind):
		"give":
			if not has_all_total(w.needs):
				var miss := []
				for id in w.needs:
					if total(str(id)) < int(w.needs[id]): miss.append(nm(str(id)))
				chk.goal(key, title, "blocked", "缺 " + ", ".join(miss))
				return
			if not ensure(w.needs):
				chk.goal(key, title, "blocked", "箱子里的东西取不出来")
				return
			already_there = false
		"meet":
			if appointments.has(npc): return
			if not already_there and not reach_npc(npc, "约心愿"): return
			var r := act("wish_accept", {"npc_id": npc, "star": int(w.star)}, 2.0)
			if r.get("ok", false):
				appointments[npc] = r.get("result", {}).get("appointment", r.get("appointment", {}))
				chk.goal(key, title, "blocked", "已约")
			else:
				chk.goal(key, title, "blocked", "约不上：" + str(r.get("error", "")))
			return
		"home":
			var c := npc_here(npc)
			if not str(c.get("activity", "")).begins_with("在家"):
				chk.goal(key, title, "blocked", "对方不在家")
				return
	if not already_there and not reach_npc(npc, "完成心愿"):
		chk.goal(key, title, "blocked", "找不到人")
		return
	var r := act("wish_complete", {"npc_id": npc, "star": int(w.star)}, 3.0)
	if r.get("ok", false): chk.goal(key, title, "done")
	else: chk.goal(key, title, "blocked", str(r.get("error", "")))


## 今天有心愿约定、离约定时间不到一小时（或已经到了）。
func appointment_soon() -> bool:
	for npc in appointments:
		var ap: Dictionary = appointments[npc]
		if not ap.is_empty() and int(ap.get("day", 0)) == today() and now() >= int(ap.get("from", 960)) - 60 and now() < int(ap.get("to", 1080)): return true
	return false


func t_wishes(wait_for_meet: bool = false) -> void:
	# 今天的约定
	for npc in appointments.keys():
		var ap: Dictionary = appointments[npc]
		if ap.is_empty() or int(ap.get("day", 0)) < today():
			appointments.erase(npc)
			continue
		if int(ap.day) != today(): continue
		var w := next_wish(npc)
		var key := "wish|%s|%d" % [npc, int(w.get("star", 0))]
		if now() < int(ap.from) - 60 and not wait_for_meet: continue
		if now() < int(ap.from): pass_time(int(ap.from) - now() + 5)
		var place: Dictionary = Village.place(str(ap.place))
		if place.is_empty():
			chk.goal(key, "心愿约定·" + Village.name_of(npc), "blocked", "约定地点 %s 查不到" % str(ap.place))
			appointments.erase(npc)
			continue
		if reach_npc(npc, "赴约"):
			var r := act("wish_complete", {"npc_id": npc, "star": int(w.star)}, 3.0)
			if r.get("ok", false): chk.goal(key, "心愿·%s %d心" % [Village.name_of(npc), int(w.star)], "done")
			else: chk.goal(key, "心愿·%s %d心" % [Village.name_of(npc), int(w.star)], "blocked", "赴约失败：" + str(r.get("error", "")))
		else:
			chk.goal(key, "心愿·%s %d心" % [Village.name_of(npc), int(w.star)], "blocked", "约定时找不到人")
		appointments.erase(npc)
	# 有东西能交的心愿
	var todo := 0
	for npc in v().get("social", {}):
		if todo >= 3 or now() >= HOME_BY - 60: break
		var w := next_wish(npc)
		if w.is_empty() or w.kind == "meet" and appointments.has(npc): continue
		if w.kind == "give" and not has_all_total(w.needs):
			var miss := []
			for id in w.needs:
				if total(str(id)) < int(w.needs[id]): miss.append(nm(str(id)))
			chk.goal("wish|%s|%d" % [npc, int(w.star)], "心愿·%s %d心（%s）" % [Village.name_of(npc), int(w.star), str(w.title)], "blocked", "缺 " + ", ".join(miss))
			continue
		todo += 1
		try_wish(npc)


# ---------------------------------------------------------------- 野外：砍树、挖矿、采集、钓鱼、捉虫、探索

func wood_area() -> String:
	var best := ""
	var best_len := INF
	for a in ["cicada_forest", "bus_stop", "bamboo_grove", "hinata_slope", "jizo_path", "sea_slope", "shionone_beach"]:
		if not area_open(a) or World.wood(a).is_empty(): continue
		var e = entry_point(a)
		if e == null: continue
		var r: Dictionary = find_route("farm", ClearMap.HOME_DOOR + Vector2(0, 14), a, e)
		if r.get("ok", false) and float(r.length) < best_len:
			best = a
			best_len = float(r.length)
	return best


func t_wood() -> void:
	if early_bag() and route != "farming": return
	var need_wood := int(want.get("wood", 0)) + (int(Config.production().get("recipes", {}).get("chest", {}).get("cost", {}).get("items", {}).get("wood", 40)) if chest_plot == "" and qty("chest") == 0 else 0) + 10 - total("wood")
	var need_fiber := int(want.get("fiber", 0)) - total("fiber")
	if need_wood <= 0 and need_fiber <= 0 and route != "farming": return
	var area := wood_area()
	if area == "":
		chk.issue(Checks.KIND_ITEM, "附近没有能砍的树", "wood_area() 为空", "新档", "no_wood_area")
		return
	var wild: Dictionary = v().get("wild", {})
	var trees: Array = World.wood(area).keys() if World.wood(area) is Dictionary else World.wood(area)
	var e = entry_point(area)
	var cut := 0
	var list := []
	for i in trees:
		var key := "%s|%d" % [area, int(i)]
		var st := str(wild.get(key, {}).get("stage", "tree"))
		if st != "tree" and st != "stump": continue
		var pos: Vector2 = s.tree_place(key).position
		list.append([pos.distance_to(e if e != null else pos), key, pos])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for t in list.slice(0, 12):
		if cut >= 4 or tired() or now() >= HOME_BY - 90: break
		if not go_near(area, t[2], ClearMap.REACH, "砍树"): continue
		for _h in 16:
			if tired(): break
			var r := act("wild_chop", {"tree_key": t[1]}, 1.0)
			if not r.get("ok", false): break
		cut += 1


func t_mine() -> void:
	if early_bag(): return
	var need := false
	for id in want:
		if str(id) in ["stone", "copper_ore", "tin_ore", "iron_ore", "gold_ore", "quartz", "limestone", "amber", "moonstone", "coal", "clay"] and total(str(id)) < int(want[id]): need = true
	if not need and route == "farming": return
	var site: Dictionary = ClearMap.OLD_MINE_SITE
	if not go_near(str(site.area), Vector2(site.position[0], site.position[1]), float(site.reach), "下旧矿"): return
	var st: Dictionary = s.old_mine_status()
	var entries: Array = st.get("entries", [1])
	var r := act("old_mine_enter", {"floor": int(entries[entries.size() - 1])}, 2.0)
	if not r.get("ok", false): return
	var floors := 0
	while floors < 6 and not tired() and now() < HOME_BY - 60:
		st = s.old_mine_status()
		var hit := false
		for n in st.get("nodes", []):
			if n.get("broken", false) or tired(): continue
			if int(n.get("level", 0)) > int(v().get("tool_levels", {}).get("pickaxe", 0)): continue
			for _k in int(n.durability) - int(n.hits):
				var h := act("old_mine_hit", {"node": int(n.index)}, 1.0)
				if not h.get("ok", false):
					if str(h.get("error", "")) == "inventory_full":
						bag_full_days[today()] = true
						act("old_mine_leave", {}, 2.0)
						return
					break
			hit = true
			if int(s.old_mine_status().get("ladder_index", -1)) >= 0: break
		if int(s.old_mine_status().get("ladder_index", -1)) >= 0:
			if not act("old_mine_descend", {}, 2.0).get("ok", false): break
			floors += 1
		elif not hit:
			break
	act("old_mine_leave", {}, 2.0)


# ---------------------------------------------------------------- 炼锭、祭坛、试炼之窟（2026-11-11 第四轮前补）

## 锭 → 矿石：踏鞴炉五块矿石加一块煤炼一块锭（items_v2 machine_15_1，第二天取）。
const SMELT := {"copper_ingot": "copper_ore", "iron_ingot": "iron_ore", "gold_ingot": "gold_ore"}
const SMELT_ORE := 5


func furnace_cost() -> Dictionary:
	return Config.production().get("recipes", {}).get("furnace", {}).get("cost", {}).get("items", {"clay": 20, "copper_ore": 10, "stone": 30})


func furnace_plot() -> String:
	for m in v().get("machines", []):
		if str(m.get("device", "")) == "furnace": return str(m.plot_id)
	return ""


func machine_info(plot: String) -> Dictionary:
	for m in v().get("machines", []):
		if str(m.plot_id) == plot: return m
	return {}


func go_plot(plot: String, why: String) -> bool:
	return go_near("farm", ClearMap.tile_center(ClearMap.tile_from_id(plot)), ClearMap.REACH, why)


## 把背包里的一台机器放在家门口附近的空地上（同 t_make_chest 的挑法），返回放下的格编号。
func place_device(item_id: String) -> String:
	var planned := {}
	for id in farm_plan: planned[id] = true
	for dy in range(1, 7):
		for dx in [3, -3, 4, -4, 5, -5, 2, -2, 6, -6]:
			var tile := Vector2i((ClearMap.HOME_DOOR / 16.0).floor()) + Vector2i(dx, dy)
			var id := ClearMap.plot_id(tile)
			if id == "" or planned.has(id) or ClearMap.reserved(tile) or not machine_info(id).is_empty() or not walkable("farm", ClearMap.tile_center(tile)): continue
			if not go_near("farm", ClearMap.tile_center(tile), ClearMap.REACH, "放" + nm(item_id)): continue
			if act("machine_place", {"plot_id": id, "item_id": item_id}, 2.0).get("ok", false): return id
	return ""


## 炼锭：缺锭（工具升级、修东西要）就做踏鞴炉、放好，矿石和煤够了装一炉，第二天取。
func t_smelt() -> void:
	var short := []
	for ingot in SMELT:
		if total(ingot) < int(want.get(ingot, 0)): short.append(ingot)
	var plot := furnace_plot()
	if plot == "":
		if short.is_empty(): return
		if qty("furnace") <= 0:
			var cost := furnace_cost()
			if not has_all_total(cost):
				var miss := []
				for id in cost:
					if total(str(id)) < int(cost[id]): miss.append("%s %d/%d" % [nm(str(id)), total(str(id)), int(cost[id])])
				chk.goal("furnace", "做踏鞴炉", "blocked", "缺 " + "，".join(miss))
				return
			if not ensure(cost) or not go_near("farm", ClearMap.HOME_DOOR + Vector2(0, 14), ClearMap.REACH, "做踏鞴炉"): return
			var r := act("craft", {"recipe_id": "furnace"}, 5.0)
			chk.goal("furnace", "做踏鞴炉", "done" if r.get("ok", false) else "blocked", str(r.get("error", "")))
			if not r.get("ok", false): return
		plot = place_device("furnace")
		chk.goal("furnace_place", "放下踏鞴炉", "done" if plot != "" else "blocked", "" if plot != "" else "家门口附近没有能放的空地")
		if plot == "": return
	var m := machine_info(plot)
	if m.get("ready", false):
		if not go_plot(plot, "取锭"): return
		var c := act("machine_collect", {"plot_id": plot}, 1.0)
		if c.get("ok", false): chk.goal("smelt|" + str(m.get("output", "")), "炼出" + nm(str(m.get("output", ""))), "done")
		m = machine_info(plot)
	if m.get("busy", false) or short.is_empty(): return
	for ingot in short:
		var need := {SMELT[ingot]: SMELT_ORE, "coal": 1}
		if not has_all_total(need): continue
		if not ensure(need) or not go_plot(plot, "装炉炼锭"): return
		var r := act("machine_load", {"plot_id": plot, "item_id": SMELT[ingot]}, 1.0)
		if not r.get("ok", false): chk.goal("smelt|" + ingot, "炼" + nm(ingot), "blocked", str(r.get("error", "")))
		return


## 祭坛：惊蛰宫第一处修好后祭坛开放，虫箱里有祭坛要的虫就供上（虫袋里斗虫用的不供）；草虫之坛供齐了试炼之窟才开门。
func t_altar() -> void:
	var view := v()
	var ruin1 := false
	for r in view.get("progression", {}).get("regions", []):
		if str(r.id) == "ruin_01" and r.get("restored", false): ruin1 = true
	if not ruin1: return
	var bugs: Array = view.get("insects", [])
	var todo := []
	var used := {}
	for a in view.get("altars", []):
		if a.get("complete", false): continue
		var miss := []
		for name in a.get("species", []):
			if name in a.get("offered", []): continue
			var found := ""
			for b in bugs:
				if used.has(str(b.id)) or b.get("in_bag", false): continue
				if str(InsectLife.metadata(str(b.species)).get("name", "")) == str(name):
					found = str(b.id)
					break
			if found == "": miss.append(str(name))
			else:
				used[found] = true
				todo.append([str(a.id), found])
		if not miss.is_empty(): chk.goal("altar|" + str(a.id), "供齐" + str(a.get("name", a.id)), "blocked", "缺 " + "，".join(miss))
	if todo.is_empty(): return
	var site: Dictionary = ClearMap.TEMPLE_SITE
	if not go_near(str(site.area), Vector2(site.position[0], site.position[1]), float(site.reach), "供祭坛"): return
	for t in todo: act("altar_offer", {"altar_id": t[0], "insect_id": t[1]}, 1.0)
	for a in v().get("altars", []):
		if a.get("complete", false): chk.goal("altar|" + str(a.id), "供齐" + str(a.get("name", a.id)), "done")


## 主线进度（惊蛰宫修复的前置、任务完成情况）。
func story() -> Dictionary:
	return s.main_story_status()


func region_restored(id: String) -> bool:
	for r in v().get("progression", {}).get("regions", []):
		if str(r.id) == id: return bool(r.get("restored", false))
	return false


func trial_beaten(floor: int) -> bool:
	return s._snapshot().get("trainers_beaten", {}).has("trial_%d" % floor)


const CHRONICLE_DEPTH := 100


## 下一个目标要试炼之窟走到第几层、打赢哪一层的考验者（0 是不要）：
## 下一处修复的试炼层数和它要的古物（打赢那层考验者才给）；惊蛰宫全修好后风物志地下篇要走到第 100 层。
func trial_goal() -> int:
	var best := 0
	var all_done := true
	for r in v().get("progression", {}).get("regions", []):
		if r.get("restored", false): continue
		all_done = false
		best = int(r.get("trial_depth", 0))
		var rows: Array = story().get("needs", {}).get(str(r.id), [])
		var defs: Array = MainStory.RUIN_NEEDS.get(str(r.id), [])
		for i in defs.size():
			if str(defs[i].kind) == "relic" and i < rows.size() and not rows[i].get("done", false):
				best = maxi(best, int(defs[i].trial))
		break
	if all_done and not s.chronicle_status().get("underground", {}).get("missing", ["x"]).is_empty():
		best = CHRONICLE_DEPTH
	return best


## 虫的强度（等级优先，再看属性总和），拿来挑上场的虫。
func bug_power(b: Dictionary) -> float:
	var sum := 0.0
	for k in b.get("stats", {}): sum += float(b.stats[k])
	return float(b.get("level", 1)) * 1000.0 + sum - (500.0 if b.get("injured", false) else 0.0)


## 这只虫合不合这场的出场条件（同 game_session._duel_fits）。
func bug_fits(b: Dictionary, rule: Dictionary) -> bool:
	if not b.get("adult", true) or b.get("larva", false): return false
	if rule.has("kinds"):
		var kind := "fused" if b.has("parts") else ("ancient" if InsectLife.metadata(str(b.species)).get("ancient", false) else "normal")
		if not kind in rule.kinds: return false
	if rule.has("element") and str(b.get("element", "")) != str(rule.element): return false
	var bname := str(InsectLife.metadata(str(b.get("parts", [b.species])[0])).get("name", ""))
	var size := Config.insect_size(bname)
	if rule.has("size_max") and size > float(rule.size_max) + 0.001: return false
	if rule.has("size_min") and size < float(rule.size_min) - 0.001: return false
	return true


## 合条件的成虫，强的在前。
func fighters(rule: Dictionary) -> Array:
	var out := []
	for b in v().get("insects", []):
		if bug_fits(b, rule): out.append(b)
	out.sort_custom(func(a, b): return bug_power(a) > bug_power(b))
	return out


## 买能买得起的最大的虫包（斗虫用品店）。
func buy_bag() -> bool:
	for kind in ["large", "medium", "small"]:
		if money() < int(Config.INSECT_BAGS[kind].price) + 300: continue
		if str(s.current_area()) != "room_bug_shop" and not go_shop("ahu_insect_shop", "买虫包"): return false
		if act("insect_bag_buy", {"size": kind}, 1.0).get("ok", false): return true
	return false


## 让虫包里正好是 ids 这些虫（不要的先拿出来；放不下就买大一点的虫包）。
func set_bag(ids: Array) -> bool:
	for b in v().get("insects", []):
		if b.get("in_bag", false) and not str(b.id) in ids:
			act("insect_bag", {"insect_id": str(b.id), "put": false}, 0.0)
	for id in ids:
		var inside := false
		for b in v().get("insects", []):
			if str(b.id) == str(id) and b.get("in_bag", false): inside = true
		if inside: continue
		var r := act("insect_bag", {"insect_id": str(id), "put": true}, 0.0)
		if not r.get("ok", false):
			if not buy_bag(): return false
			if not act("insect_bag", {"insect_id": str(id), "put": true}, 0.0).get("ok", false): return false
	return true


## 打一场对战流程的比赛：开赛、一只只派（prefer 里靠前的先派）、斗盆里打完、结算，直到比赛结束。返回最后一次结算。
func play_match(args: Dictionary, prefer: Array) -> Dictionary:
	var st := act("match_start", args, 2.0)
	if not st.get("ok", false): return st
	var last := {"ok": true}
	for _i in 40:
		var mv: Dictionary = s.match_view()
		if mv.is_empty(): break
		var pick := ""
		var stage: Array = mv.get("stage", [])
		if str(mv.get("phase", "")) == "ready" and stage.size() > 0 and not stage[0].is_empty():
			pick = str(stage[0].id)
		else:
			var avail: Array = mv.get("available", [])
			for id in prefer:
				if str(id) in avail:
					pick = str(id)
					break
			if pick == "" and not avail.is_empty(): pick = str(avail[0])
		if pick == "":
			act("match_concede", {}, 0.0)
			break
		var sent := act("match_dispatch", {"insect_id": pick}, 0.0)
		if not sent.get("ok", false):
			last = sent
			act("match_concede", {}, 0.0)
			break
		var sid := str(sent.get("session_id", sent.get("result", {}).get("session_id", "")))
		var secs := 0.0
		if s.battle_arena != null:
			for _j in 20000:
				if not s.battle_arena.snapshot().get("result", {}).is_empty(): break
				s.battle_arena.advance(0.05)
				secs += 0.05
		last = end_battle(sid)
		pass_time(secs + 5.0)
		if not last.get("ok", false): break
	if not s.match_view().is_empty():
		act("match_concede", {}, 0.0)
	return last


var _trial_tried := {}


## 站在试炼之窟某一层的考验者跟前：按这层斗虫台刻的条件挑虫（强的先）、打一场。一天最多打一次。
func fight_trial(trial: String, floor: int) -> bool:
	var key := "trialfight|%d" % floor
	var title := "打赢试炼之窟第 %d 层的考验者" % floor
	if int(_trial_tried.get(floor, -1)) == today():
		chk.goal(key, title, "blocked", "今天打过了没赢，明天再来")
		return false
	var spec: Dictionary = Dojo.TRIALS.get(floor, {})
	var rule: Dictionary = spec.get("rule", {"count": 3})
	var pool := fighters(rule)
	if pool.is_empty():
		chk.goal(key, title, "blocked", "没有合条件的成虫（%s）" % Dojo.trial_text(floor))
		return false
	var count := int(rule.get("count", 3))
	var ids := []
	for b in pool.slice(0, count): ids.append(str(b.id))
	if not set_bag(ids):
		chk.goal(key, title, "blocked", "虫包放不下上场的虫")
		return false
	make_room(3)
	_trial_tried[floor] = today()
	var res := play_match({"mode": "trial", "trainer_id": trial}, ids)
	if trial_beaten(floor):
		chk.goal(key, title, "done")
		return true
	chk.goal(key, title, "blocked", "没打赢（%s；上场 %d 只，最强 %d 级）" % [str(res.get("error", Dojo.trial_text(floor))), ids.size(), int(pool[0].get("level", 1))])
	return false


## 下一个目标要的试炼之窟深度还没到就下去：一层层敲矿点找梯子往下（每 5 层有歇脚处，下次从最深的歇脚处进）；
## 每到第 10、20……层要先打赢考验者才能再往下（2026-11-12 起打，不再只走到要的深度）。
func t_trial() -> void:
	var target := trial_goal()
	var st: Dictionary = s.mine_status()
	if target <= 0 or tired(): return
	if int(st.get("deepest", 0)) >= target and (target % 10 != 0 or trial_beaten(target)): return
	var key := "trial|%d" % target
	var title := "试炼之窟走到第 %d 层" % target
	if not st.get("open", false):
		chk.goal(key, title, "blocked", "试炼之窟没开（要先修好山门）")
		return
	var site: Dictionary = ClearMap.TEMPLE_SITE
	if not go_near(str(site.area), Vector2(site.position[0], site.position[1]), float(site.reach), "下试炼之窟"):
		chk.goal(key, title, "blocked", "走不到惊蛰宫")
		return
	var entries: Array = st.get("entries", [1])
	var r := act("mine_enter", {"floor": int(entries[entries.size() - 1])}, 2.0)
	if not r.get("ok", false):
		chk.goal(key, title, "blocked", "进不去：" + str(r.get("error", "")))
		return
	var rounds := 0
	while not tired() and now() < HOME_BY - 60 and rounds < 30:
		rounds += 1
		st = s.mine_status()
		if str(st.get("trial", "")) != "":
			# 这层有没打过的考验者：打赢才能往下
			if not fight_trial(str(st.trial), int(st.floor)): break
			continue
		if int(st.get("deepest", 0)) >= target and (target % 10 != 0 or trial_beaten(target)): break
		if int(st.get("ladder_index", -1)) >= 0:
			var dr := act("mine_descend", {}, 2.0)
			if not dr.get("ok", false):
				chk.goal(key, title, "blocked", "往下走不了：" + str(dr.get("error", "")))
				break
			continue
		var hit := false
		for n in st.get("nodes", []):
			if n.get("broken", false) or tired(): continue
			if int(n.get("level", 0)) > int(v().get("tool_levels", {}).get("pickaxe", 0)): continue
			for _k in int(n.durability) - int(n.hits):
				var h := act("mine_hit", {"node": int(n.index)}, 1.0)
				if not h.get("ok", false):
					if str(h.get("error", "")) == "inventory_full":
						bag_full_days[today()] = true
						act("mine_leave", {}, 2.0)
						return
					break
			hit = true
			if int(s.mine_status().get("ladder_index", -1)) >= 0: break
		if not hit: break  # 这一层敲得动的都敲完了没找到梯子：下次再进（换一层布局）
	act("mine_leave", {}, 2.0)
	if int(s.mine_status().get("deepest", 0)) >= target and (target % 10 != 0 or trial_beaten(target)): chk.goal(key, title, "done")


## 修复前置里要走的路：看石刻、带三种会叫的虫给小澄、问三户捐灯人家，还有修天镜湖的船。每天最多做一件。
func t_story() -> void:
	if tired() or now() >= HOME_BY - 150: return
	var ms := story()
	if ms.is_empty(): return
	var needs: Dictionary = ms.get("needs", {})
	var read: Dictionary = ms.get("read", {})
	var tasks: Dictionary = ms.get("tasks", {})
	# 1 石刻（西回廊要三块；灯笼底座那块是问捐灯人家的前提）
	var lore_ids := []
	for rid in needs:
		for n in MainStory.RUIN_NEEDS.get(str(rid), []):
			if str(n.kind) == "lore":
				for id in n.ids: lore_ids.append(str(id))
			if str(n.kind) == "task" and str(n.task) == "lamps": lore_ids.append(MainStory.LAMP_CLUE)
	for id in lore_ids:
		if read.has(id): continue
		var row: Dictionary = MainStory.LORE[id]
		var area := str(row.area)
		var key: String = "lore|" + id
		var title := "看石刻·" + str(row.title)
		if not area_open(area):
			chk.goal(key, title, "blocked", "地图没开：" + area)
			continue
		if not go_near(area, MainStory.lore_at(id), MainStory.REACH - 6.0, "看石刻"):
			chk.goal(key, title, "blocked", "走不到")
			continue
		var r := act("lore_read", {"lore_id": id}, 2.0)
		chk.goal(key, title, "done" if r.get("ok", false) else "blocked", str(r.get("error", "")))
		return
	# 2 带三种会叫的虫给小澄
	if needs.has("ruin_06") and not tasks.has("cages"):
		var seen := {}
		var picks := []
		for b in v().get("insects", []):
			var sname := str(InsectLife.metadata(str(b.species)).get("name", ""))
			if sname in MainStory.CAGE_SINGERS and not seen.has(sname) and b.get("adult", true):
				seen[sname] = true
				picks.append(str(b.id))
		if picks.size() < MainStory.CAGE_KINDS:
			chk.goal("task|cages", "带三种会叫的虫给小澄看", "blocked", "只有 %d 种会叫的虫（%s）" % [picks.size(), "、".join(MainStory.CAGE_SINGERS)])
		elif set_bag(picks.slice(0, MainStory.CAGE_KINDS)) and reach_npc(MainStory.MIKO, "给小澄看虫"):
			var r2 := act("ruin_task", {"task": "cages", "npc_id": MainStory.MIKO}, 3.0)
			chk.goal("task|cages", "带三种会叫的虫给小澄看", "done" if r2.get("ok", false) else "blocked", str(r2.get("error", "")))
			return
	# 3 问三户捐灯人家
	if needs.has("ruin_10") and read.has(MainStory.LAMP_CLUE):
		for fam in MainStory.LAMP_FAMILIES:
			if tasks.has("lamp_" + str(fam)): continue
			for npc in Village.ids():
				if not str(npc).begins_with("npc.%s_" % fam): continue
				if reach_npc(str(npc), "问捐灯人家"):
					var r3 := act("ruin_task", {"task": "lamps", "npc_id": str(npc)}, 3.0)
					if r3.get("ok", false):
						chk.goal("task|lamp_" + str(fam), "问过" + str(MainStory.LAMP_FAMILIES[fam]) + "家", "done")
						return
	# 4 修天镜湖的船（浦田岩男）：风物志足迹篇要去湖心岛
	if not s._snapshot().has("boat") and area_open("mirror_lake"):
		var bc: Dictionary = World.boat_cost()
		if has_all_total(bc.get("items", {})) and money() >= int(bc.get("money", 0)) + 300 and ensure(bc.get("items", {})):
			if reach_npc(str(World.BOAT.keeper), "请浦田岩男修船"):
				var r4 := act("boat_repair", {}, 4.0)
				chk.goal("boat", "修天镜湖的船", "done" if r4.get("ok", false) else "blocked", str(r4.get("error", "")))
				return
		else:
			chk.goal("boat", "修天镜湖的船", "blocked", "材料或钱不够")


## 练虫：喂养之外，每天去斗虫用品店找训练师打一场（按最强那只的等级挑对手），攒经验。
func t_grind() -> void:
	if tired() or now() >= HOME_BY - 150: return
	var pool := fighters({})
	if pool.is_empty(): return
	var top := pool.slice(0, 3)
	var lv := int(top[0].get("level", 1))
	var all_max := true
	for b in top: all_max = all_max and int(b.get("level", 1)) >= 10
	if all_max: return
	var trainer := "amin" if lv < 4 else ("xiaoxue" if lv < 8 else "ahu")
	var ids := []
	for b in top: ids.append(str(b.id))
	if not set_bag(ids): return
	if not go_shop("ahu_insect_shop", "找训练师练虫"): return
	make_room(3)
	var res := play_match({"mode": "trainer", "trainer_id": trainer}, ids)
	chk.goal("grind|" + trainer, "找训练师练虫", "done" if res.get("ok", false) else "blocked", str(res.get("error", "")))


## 赢村民斗虫（庭院修复前要赢三场）：参道修好后，找条件合得上、档位低的村民，一人一周一场。
func t_duels() -> void:
	if tired() or now() >= HOME_BY - 150: return
	if not s.unlock_status().get("village_duels", {}).get("open", false) or region_restored("ruin_09"): return
	var tasks: Dictionary = story().get("tasks", {})
	if int(tasks.get("yard", 0)) >= MainStory.YARD_WINS: return
	var cands := []
	for npc in Config.VILLAGER_DUELS:
		var st: Dictionary = s.duel_status(str(npc))
		if st.is_empty() or st.get("done", false): continue
		cands.append([int(st.tier), str(npc)])
	cands.sort()
	var pool := fighters({})
	if pool.is_empty():
		chk.goal("task|yard", "赢三场村民斗虫", "blocked", "没有成虫")
		return
	var tried := 0
	for c in cands:
		if tried >= 3 or tired() or now() >= HOME_BY - 150: break
		var npc := str(c[1])
		var ids := []
		for b in pool.slice(0, 3): ids.append(str(b.id))
		if not set_bag(ids): break
		var st2: Dictionary = s.duel_status(npc)
		var elig: Array = st2.get("eligible", [])
		if elig.is_empty(): continue
		if int(c[0]) >= 6 and int(pool[0].get("level", 1)) < 8: break   # 档位太高、虫还太弱，先练着
		if not reach_npc(npc, "找村民斗虫"): continue
		tried += 1
		make_room(2)
		var before := int(story().get("tasks", {}).get("yard", 0))
		var res := play_match({"mode": "duel", "npc_id": npc}, elig)
		var after := int(story().get("tasks", {}).get("yard", 0))
		chk.goal("task|yard", "赢三场村民斗虫", "done" if after >= MainStory.YARD_WINS else "blocked", "赢了 %d 场（%s）" % [after, str(res.get("error", ""))])
		if after > before: return


## 能参加丰收祭的作物里品质最好的一件 {id, quality}；hand_only 只看背包。
func best_crop(hand_only: bool = false) -> Dictionary:
	var best := {}
	var pool: Array = v().get("inventory", []).duplicate()
	if not hand_only: pool.append_array(chest_contents())
	for e in pool:
		if Config.crops().has(str(e.id)) and (best.is_empty() or int(e.quality) > int(best.quality)): best = {"id": str(e.id), "quality": int(e.quality)}
	return best


## 能参加冬物产与工艺展的料理或加工品 {id, quality}（料理优先）；hand_only 只看背包。
func craft_exhibit(hand_only: bool = false) -> Dictionary:
	var best := {}
	var pool: Array = v().get("inventory", []).duplicate()
	if not hand_only: pool.append_array(chest_contents())
	for e in pool:
		var cat := str(Economy.item_metadata(str(e.id)).get("category", ""))
		if not cat in ["food", "processed_good"]: continue
		if best.is_empty() or (cat == "food" and best.cat != "food"): best = {"id": str(e.id), "quality": int(e.quality), "cat": cat}
	return best


## 这一季商店里最便宜、符合 pick 的东西编号（没有为空）。
func cheapest_offer(pick: Callable) -> String:
	var cheap := ""
	var cheap_p := 1 << 30
	var season := str(v().season)
	for m in v().get("merchants", []):
		for o in m.get("offers", []):
			if pick.call(str(o.item_id)) and int(o.price) < cheap_p and season in o.get("seasons", [season]):
				cheap = str(o.item_id)
				cheap_p = int(o.price)
	return cheap


func t_forage() -> void:
	var pts := []
	for p in v().get("forage_points", []):
		if not p.get("available", false) or not area_open(str(p.area)): continue
		pts.append(p)
	if pts.is_empty(): return
	# 先采所在图和最近一张图的
	var by_area := {}
	for p in pts: by_area[str(p.area)] = by_area.get(str(p.area), []) + [p]
	var areas: Array = by_area.keys()
	areas.sort_custom(func(a, b): return (0 if a == s.current_area() else 1) < (0 if b == s.current_area() else 1))
	var n := 0
	for a in areas.slice(0, 2):
		for p in by_area[a]:
			if n >= 8 or now() >= HOME_BY - 60: return
			if go_near(str(p.area), Vector2(p.x, p.y), ClearMap.FORAGE_REACH, "采集"):
				var r := act("forage_gather", {"spot_id": str(p.id)}, 1.0)
				if r.get("ok", false): n += 1
				elif str(r.get("error", "")) == "inventory_full":
					bag_full_days[today()] = true
					return


## 一张图上能钓鱼的站位：{钓点: 位置}（上下左右正前方抛得到这片水，2026-11-15 起最远 3 格、能隔着矮的挡路格，同会话 World.fishing_site_near）。离 near 最近的优先。
var _fish_spots := {}
func fishing_spots(area: String, near: Vector2) -> Dictionary:
	if not _fish_spots.has(area):
		var found := {}
		var size: Vector2 = World.size(area)
		for y in range(8, int(size.y), 16):
			for x in range(8, int(size.x), 16):
				var p := Vector2(x, y)
				if not walkable(area, p): continue
				var site: String = World.fishing_site_near(area, p)
				if site == "": continue
				found[site] = found.get(site, []) + [p]
		_fish_spots[area] = found
	var out := {}
	for site in _fish_spots[area]:
		var best = null
		for p in _fish_spots[area][site]:
			if best == null or p.distance_to(near) < best.distance_to(near): best = p
		out[site] = best
	return out


## 结束一竿：交不进背包就放弃这条鱼（界面上也是“放生”）；还挂着就记报错。
func end_fishing(sid: String) -> void:
	var fin := act("fish_finish", {"session_id": sid}, 0.0)
	if not fin.get("ok", false):
		if str(fin.get("error", "")) == "inventory_full": bag_full_days[today()] = true
		act("activity_discard", {"session_id": sid}, 0.0)
	if s.fishing_session != null or str(v().get("active_fish", "")) != "":
		chk.issue(Checks.KIND_ERROR, "钓鱼结束不了（fish_finish 和 activity_discard 都没收尾）", "返回 %s" % JSON.stringify(fin).substr(0, 200), "按本路线玩到这一天钓鱼", "fish_stuck")


## 斗虫收尾：没分出胜负就认输再结束。
func end_battle(sid: String) -> Dictionary:
	if s.battle_arena != null and s.battle_arena.snapshot().get("result", {}).is_empty(): s.battle_arena.concede(0)
	var r := act("battle_finish", {"session_id": sid}, 0.0)
	if str(v().get("active_battle", "")) != "":
		chk.issue(Checks.KIND_ERROR, "斗虫结束不了", "返回 %s" % JSON.stringify(r).substr(0, 200), "按本路线玩到这一天斗虫", "battle_stuck")
	return r


func t_insects() -> void:
	var foods: Array = v().get("insect_foods", [])
	for b in v().get("insects", []):
		if tired(): return
		var meta: Dictionary = b.get("metamorphosis", {})
		if meta.get("available", false):
			var mr := act("metamorphose", {"insect_id": str(b.id), "expected_species": str(b.get("species", ""))}, 3.0)
			if not mr.get("ok", false):
				chk.issue(Checks.KIND_UNLOCK, "界面显示幼虫可以蜕变，蜕变命令却拒绝（%s）" % str(mr.get("error", "")),
					"虫的来源 %s，已养 %d 天、好感 %d；view().insects[].metamorphosis.available 为真" % [str(b.get("origin", "")), int(meta.get("reared", 0)), int(meta.get("affection", 0))],
					"按本路线玩到这一天，对这只幼虫执行 metamorphose", "meta|" + str(mr.get("error", "")) + "|" + str(b.get("origin", "")))
		elif not b.get("fed_today", false) and not foods.is_empty() and int(feed_failed.get(today(), 0)) < 2:
			var f: Dictionary = foods[0]
			var item := str(f.get("item_id", f.get("id", "")))
			if item != "" and qty(item) > 0 and not act("feed", {"insect_id": str(b.id), "item_id": item, "quality": int(f.get("quality", 0))}, 1.0).get("ok", false):
				feed_failed[today()] = int(feed_failed.get(today(), 0)) + 1


## 身上有没有钓竿（会话抛竿用背包里最好的那根，不用拿在手上）。
func has_rod() -> bool:
	for id in FarmFishing.rods():
		if qty(str(id)) > 0: return true
	return false


## 滨野庄吉送的竹竿（2026-11-12 起开局没有竿，第 2 天起第一次去滨野渔具摊领，营业、店主在柜台才行，只给一次）：没竿就先去领。
## 2026-11-15 补：之前试玩器从没去领，整年一竿都没钓成（11-13 那次 800 天的报告里 fish_start 797 次全是 fishing_rod_required）。
func t_rod() -> bool:
	if has_rod(): return true
	if s._snapshot().has("rod_gift") or today() < 2 or tired() or now() >= HOME_BY - 150: return false
	if not go_shop("laozhou_fishing", "领滨野庄吉送的竹竿"): return false
	var r := act("rod_gift", {}, 2.0)
	chk.goal("gift|rod", "领滨野庄吉送的竹竿和鱼饵", "done" if r.get("ok", false) else "blocked", str(r.get("error", "")))
	return has_rod()


func t_fish(minutes: int) -> void:
	if minutes <= 0 or tired(): return
	if not t_rod(): return
	var spots := fishing_spots("farm", ClearMap.HOME_DOOR)
	if spots.is_empty():
		chk.issue(Checks.KIND_NAV, "农场上找不到能钓鱼的站位", "World.fishing_site_near 在农场能走的格上都为空", "新档开局", "no_fish_spot_farm")
		return
	var site_id: String = spots.keys()[0]
	if not go("farm", spots[site_id], "钓鱼"): return
	var until := now() + minutes
	var casts := 0
	while now() < until and now() < HOME_BY - 30 and not tired() and casts < 12:
		casts += 1
		var bait := qty("bait") > 0
		var st := act("fish_start", {"site_id": site_id, "bait": bait}, 0.0)
		if not st.get("ok", false): break
		var sid := str(st.get("session_id", st.get("result", {}).get("session_id", "")))
		var secs := 0.0
		if s.fishing_session != null:
			var hands := {}
			for _step in 12000:
				var f: Dictionary = s.fishing_session.snapshot()
				if str(f.get("state", "")) == "TERMINAL": break
				if str(f.get("state", "")) == "BITE": s.fishing_session.pull_hook()
				f = s.fishing_session.snapshot()
				var keys: Array = FishHands.keys(f, hands, rng)  # 拉法见 fish_hands.gd（2026-11-15 跟着 bite 4 调）
				s.fishing_session.advance(0.01, keys[0], keys[1])
				secs += 0.01
		end_fishing(sid)
		pass_time(secs + 3.0)


func t_bugs(minutes: int) -> void:
	if minutes <= 0: return
	var until := now() + minutes
	var caught := 0
	for p in v().get("capture_points", []):
		if now() >= until or tired() or caught >= 4: break
		if not p.get("available", false) or not p.get("active", false): continue
		if not area_open(str(p.area)): continue
		if not go_near(str(p.area), Vector2(p.position[0], p.position[1]), ClearMap.CAPTURE_REACH, "捉虫"): continue
		var r := act("capture", {"point_id": str(p.id)}, 2.0)
		if r.get("ok", false): caught += 1


func t_explore() -> void:
	var missing: Array = s.chronicle_status().get("footprints", {}).get("missing", [])
	var n := 0
	for a in missing:
		if n >= 2 or now() >= HOME_BY - 120: break
		if not area_open(str(a)): continue
		var e = entry_point(str(a))
		if e == null: continue
		if go(str(a), e, "去没去过的地方"): n += 1


# ---------------------------------------------------------------- 修复、关卡、升级、加工、领奖

func t_repairs() -> void:
	for r in v().get("progression", {}).get("regions", []):
		if r.get("restored", false): continue
		var key := "repair|" + str(r.id)
		var title := "惊蛰宫修复·" + str(r.get("name", r.id))
		var cost: Dictionary = r.get("cost", {})
		var miss := []
		for id in cost.get("items", {}):
			if total(str(id)) < int(cost.items[id]): miss.append("%s %d/%d" % [nm(str(id)), total(str(id)), int(cost.items[id])])
		if money() < int(cost.get("money", 0)):
			miss.append("钱 %d/%d" % [money(), int(cost.money)])
		if not miss.is_empty():
			chk.goal(key, title, "blocked", "缺 " + "，".join(miss))
			return
		var need_rows: Array = story().get("needs", {}).get(str(r.id), [])
		var need_miss: Array = need_rows.filter(func(n): return not n.get("done", false))
		if not need_miss.is_empty():
			chk.goal(key, title, "blocked", "前置没做完：" + "；".join(need_miss.map(func(n): return str(n.get("text", "")))))
			return
		if not ensure(cost.get("items", {})):
			chk.goal(key, title, "blocked", "箱子里的东西取不出来")
			return
		var site: Dictionary = ClearMap.TEMPLE_SITE
		if not go_near(str(site.area), Vector2(site.position[0], site.position[1]), float(site.reach), "修惊蛰宫"):
			chk.goal(key, title, "blocked", "走不到惊蛰宫")
			return
		var res := act("temple_repair", {"id": str(r.id)}, 5.0)
		if res.get("ok", false): chk.goal(key, title, "done")
		else: chk.goal(key, title, "blocked", str(res.get("error", "")))
		return


func gate_spot(g: String) -> Vector2:
	var c: Array = World.GATES[g].cells[0]
	return Vector2((float(c[0]) + float(c[2]) / 2.0) * 16.0, (float(c[1]) + float(c[3]) / 2.0) * 16.0)


func t_gates() -> void:
	var view := v()
	for g in World.GATES:
		if g in view.get("gates", []): continue
		var gate: Dictionary = World.GATES[g]
		var area := str(gate.area)
		if not area_open(area): continue
		var key: String = "gate|" + str(g)
		var title := "关卡·" + str(gate.name)
		if gate.has("tool") and int(view.get("tool_levels", {}).get(str(gate.tool), 0)) < int(gate.level):
			chk.goal(key, title, "blocked", "要 %s 升到 %d 级" % [str(gate.tool), int(gate.level)])
			continue
		if gate.has("region"):
			var done := false
			for r in view.get("progression", {}).get("regions", []):
				if str(r.id) == str(gate.region) and r.get("restored", false): done = true
			if not done:
				chk.goal(key, title, "blocked", "要先修好 " + str(gate.region))
				continue
		var c: Dictionary = World.gate_cost(g)
		if not has_all_total(c.get("items", {})) or money() < int(c.get("money", 0)):
			chk.goal(key, title, "blocked", "材料或钱不够")
			continue
		if not ensure(c.get("items", {})): continue
		var target := gate_spot(g)
		var stood := false
		for p in spots_near(area, target, 56):
			if World.gate_near(area, p) == g and go(area, p, "开关卡"):
				stood = true
				break
		if not stood:
			chk.goal(key, title, "blocked", "站不到关卡跟前")
			continue
		var r := act("gate_open", {"gate_id": g}, 5.0)
		if r.get("ok", false): chk.goal(key, title, "done")
		else: chk.goal(key, title, "blocked", str(r.get("error", "")))


## 背包升级：钱够价钱 + 200 就去杂货店升（开局 12 格里工具占 6 格、水 1 格）。
func t_bag() -> void:
	var bag_offer: Dictionary = v().get("bag", {}).get("upgrade", {})
	if bag_offer.is_empty() or money() < int(bag_offer.get("price", 999999)) + (0 if early_bag() else 200): return
	if not go_shop("mira_grocery", "升级背包"): return
	var r := act("backpack_upgrade", {}, 2.0)
	_bag_cap_id = -1
	chk.goal("backpack|%d" % int(bag_offer.get("slots", 0)), "背包升级到 %d 格" % int(bag_offer.get("slots", 0)), "done" if r.get("ok", false) else "blocked", str(r.get("error", "")))


## 现在缺的虫：{种名: 为什么要}（祭坛还没供的种、鸣虫任务还缺的会叫的虫；手上、笼里已经有成虫的不算缺）。
func held_names() -> Dictionary:
	var held := {}
	for b in v().get("insects", []):
		if b.get("adult", true) and not b.get("larva", false): held[str(b.name)] = int(held.get(str(b.name), 0)) + 1
	for b in v().get("insect_storage", []): held[str(b.name)] = int(held.get(str(b.name), 0)) + 1
	return held


func altar_species() -> Dictionary:
	var out := {}
	for a in v().get("altars", []):
		if a.get("complete", false): continue
		for name in a.get("species", []):
			if not name in a.get("offered", []): out[str(name)] = "供" + str(a.get("name", a.id))
	return out


func singers_wanted() -> bool:
	var ms := story()
	return ms.get("needs", {}).has("ruin_06") and not ms.get("tasks", {}).has("cages")


func missing_species() -> Dictionary:
	var held := held_names()
	var out := {}
	var alt := altar_species()
	for name in alt:
		if int(held.get(name, 0)) <= 0: out[name] = alt[name]
	if singers_wanted():
		var have := 0
		for n in MainStory.CAGE_SINGERS:
			if int(held.get(n, 0)) > 0: have += 1
		if have < MainStory.CAGE_KINDS:
			for n in MainStory.CAGE_SINGERS:
				if int(held.get(n, 0)) <= 0: out[n] = "鸣虫任务"
	return out


## 下一场没打赢的考验者要哪一系的虫、还缺几只成虫（没有条件或够了返回空）。
func trial_need() -> Dictionary:
	var goal := trial_goal()
	for f in range(10, goal + 1, 10):
		if trial_beaten(f): continue
		var rule: Dictionary = Dojo.TRIALS.get(f, {}).get("rule", {})
		if not rule.has("element"): return {}
		var have := fighters(rule).size()
		if have >= int(rule.get("count", 3)): return {}
		return {"element": str(rule.element), "short": int(rule.get("count", 3)) - have, "floor": f}
	return {}


## 按“缺什么抓什么”：看现在草丛里冒出来的虫，是缺的种（祭坛、鸣虫）或缺的系（下一场考验者）就去捉。
func t_hunt() -> void:
	if tired() or now() >= HOME_BY - 60: return
	var miss := missing_species()
	var need := trial_need()
	if miss.is_empty() and need.is_empty(): return
	var tries := 0
	var released := false
	for p in v().get("capture_points", []):
		if tries >= 6 or tired() or now() >= HOME_BY - 50: break
		if not p.get("available", false) or not p.get("active", false): continue
		var sp := str(p.get("species_name", ""))
		if sp == "" or not area_open(str(p.area)): continue
		var why := str(miss.get(sp, ""))
		if why == "" and not need.is_empty() and str(InsectLife.metadata(str(p.species)).get("element", "")) == str(need.element): why = "第 %d 层考验者要%s系" % [int(need.floor), str(need.element)]
		if why == "": continue
		if not go_near(str(p.area), Vector2(p.position[0], p.position[1]), ClearMap.CAPTURE_REACH, "捉缺的虫"): continue
		tries += 1
		var r := act("capture", {"point_id": str(p.id)}, 2.0)
		if str(r.get("error", "")) == "cage_full" and not released:
			released = true
			t_release()
			if go_near(str(p.area), Vector2(p.position[0], p.position[1]), ClearMap.CAPTURE_REACH, "捉缺的虫"): r = act("capture", {"point_id": str(p.id)}, 2.0)
		chk.goal("hunt|" + sp, "捉%s（%s）" % [sp, why], "done" if r.get("ok", false) and r.get("result", {}).get("capture", {}).get("caught", false) else "blocked", str(r.get("error", "没捉到")))
	t_boxes()


## 虫箱放不下时放生最没用的：笼里不要的先放（哪儿都行），还有缺的再回家，从箱子里放最弱的（不放虫包里的、任务和祭坛要的种、最强的几只）。
func t_release() -> void:
	var keep := {}
	for n in altar_species(): keep[n] = true
	if singers_wanted():
		for n in MainStory.CAGE_SINGERS: keep[n] = true
	var need := trial_need()
	var vw := v()
	var cage: Array = vw.get("insect_storage", [])
	if cage.is_empty(): return
	for row in cage:
		var wanted: bool = keep.has(str(row.name)) or (not need.is_empty() and str(InsectLife.metadata(str(row.species)).get("element", "")) == str(need.element))
		if not wanted and int(row.get("level", 1)) < 5:
			act("insect_release", {"insect_id": str(row.id)}, 0.5)
	vw = v()
	if vw.get("insect_storage", []).is_empty(): return
	# 还有想留的在笼里：回家，从箱子里放最弱的腾地方（最强的 3 只、每个想留的种各留一只不放；在虫包里的先拿出来）
	var all: Array = vw.get("insects", []).duplicate()
	all.sort_custom(func(a, b): return bug_power(a) > bug_power(b))
	var top := {}
	for b in all.slice(0, 3): top[str(b.id)] = true
	var kept_species := {}
	var pool := []
	for b in all:
		var nm_ := str(b.name)
		if top.has(str(b.id)): continue
		if keep.has(nm_) and not kept_species.has(nm_):
			kept_species[nm_] = true
			continue
		pool.append(b)
	pool.reverse()   # 弱的在前
	var room: int = vw.get("insect_storage", []).size()
	for b in vw.get("insect_boxes", []):
		if not go_near(str(b.area), Vector2(b.pos[0], b.pos[1]), 34.0, "放生最弱的虫"): break
		for c in pool:
			if room <= 0: break
			if c.get("in_bag", false): act("insect_bag", {"insect_id": str(c.id), "put": false}, 0.0)
			if act("insect_release", {"insect_id": str(c.id)}, 0.5).get("ok", false): room -= 1
		break
	t_boxes()


## 练虫（用户 2026-11-09 定的锻炼）：家里摆一件训练器材（森田木工房买，800G），之后每天给最强的几只虫各练一次。
func t_train() -> void:
	if tired() or now() >= HOME_BY - 100: return
	var styles: Array = s._home_gear(s._snapshot())
	if styles.is_empty():
		if qty("train_post") <= 0:
			if money() < 1500: return
			if not go_shop("azhu_workshop", "买训练器材"): return
			var b := act("decor_buy", {"item_id": "train_post"}, 2.0)
			if not b.get("ok", false):
				chk.goal("train_gear", "家里摆训练器材", "blocked", "买不了：" + str(b.get("error", "")))
				return
		var door = entry_point("home")
		if door == null or not go("home", door, "摆训练器材"): return
		for y in range(5, 21, 2):
			for x in range(4, 22, 2):
				if act("decor_place", {"item_id": "train_post", "x": x, "y": y, "dir": "down"}, 0.5).get("ok", false):
					chk.goal("train_gear", "家里摆训练器材", "done")
					return
		chk.goal("train_gear", "家里摆训练器材", "blocked", "屋里找不到能摆的格子")
		return
	var pool := fighters({})
	var done := 0
	for b in pool.slice(0, 4):
		if b.get("trained_today", false): continue
		if act("insect_train", {"insect_id": str(b.id), "style": str(styles[0])}, 0.5).get("ok", false): done += 1
	if done > 0: chk.goal("train", "练虫", "done")


## 缺的虫里要靠树洞、浅滩、朽木找的（竹节虫、田鳖这些）：到它出没的地图（看季节和时段合不合），把当天还没翻过的搜寻点翻一遍，翻出虫立刻点。
func t_wild() -> void:
	if tired() or now() >= HOME_BY - 80: return
	var miss := missing_species()
	if miss.is_empty(): return
	var season := str(v().get("season", ""))
	var areas := {}
	for name in miss:
		var meta: Dictionary = InsectLife.metadata(InsectLife.Catalog.species_id(str(name)))
		var methods: Array = meta.get("capture_methods", [])
		if not (methods.has("hollow") or methods.has("shallow") or methods.has("log") or methods.has("stone")): continue
		var hours: Array = meta.get("species_hours", [[0, 1560]])
		var in_window := false
		for hr in hours:
			if now() >= int(hr[0]) and now() < int(hr[1]): in_window = true
		if not in_window: continue
		for h in meta.get("habitat_alternatives", []):
			if season in h.get("seasons", []):
				for a in h.get("source_location_names", []): areas[str(a)] = str(name)
	if areas.is_empty(): return
	var cmds := {"hollow": ["hollow_peek", "tree_key"], "shallow": ["shallow_search", "spot_id"], "log": ["log_roll", "log_id"]}
	var tries := 0
	for a in areas:
		if tries >= 8 or tired() or now() >= HOME_BY - 60: break
		if not area_open(str(a)): continue
		for sp in v().get("search_spots", []):
			if str(sp.area) != str(a) or not sp.get("available", false) or not cmds.has(str(sp.kind)): continue
			if tries >= 8 or tired() or now() >= HOME_BY - 60: break
			if not go_near(str(a), Vector2(sp.x, sp.y), float(ClearMap.STONE_REACH) - 4.0, "找虫"): continue
			tries += 1
			var c: Array = cmds[str(sp.kind)]
			var r := act(str(c[0]), {str(c[1]): str(sp.id)}, 1.0)
			var got := act("investigate_catch", {}, 1.0)
			chk.goal("wild|" + str(areas[a]), "找" + str(areas[a]) + "（" + str(a) + "）", "done" if got.get("ok", false) and got.get("result", {}).get("capture", {}).get("caught", false) else "blocked", str(r.get("error", "没翻到")))
	t_boxes()


## 虫箱（2026-11-12 起）：拿了捉虫套件之后捉到的虫先进捕虫笼，要回家站到虫箱跟前“全放进来”才算手上的虫（视图的虫列表里才有）。
func t_boxes() -> int:
	var vw := v()
	if vw.get("insect_storage", []).is_empty() or tired(): return 0
	for b in vw.get("insect_boxes", []):
		var box_pos := Vector2(b.pos[0], b.pos[1])
		# 箱子本身是家具、站不上去：先试进屋的落脚点（离箱子够近就够了），不行再找箱子附近能站的点
		var door = entry_point(str(b.area))
		var stood := false
		if door != null and (door as Vector2).distance_to(box_pos) <= 36.0: stood = go(str(b.area), door, "把笼里的虫放进虫箱")
		if not stood and not go_near(str(b.area), box_pos, 34.0, "把笼里的虫放进虫箱"): continue
		var r := act("insect_put_all", {"box_id": str(b.id)}, 2.0)
		var left = r.get("result", {}).get("cage_left", "?")
		chk.goal("boxes", "把笼里的虫放进虫箱", "done" if r.get("ok", false) and str(left) == "0" else "blocked", "%s 笼里还剩 %s" % [str(r.get("error", "")), str(left)])
		return int(str(left)) if str(left).is_valid_int() else 0
	if vw.get("insect_boxes", []).is_empty(): chk.goal("boxes", "把笼里的虫放进虫箱", "blocked", "没有虫箱（笼里 %d 只）" % vw.get("insect_storage", []).size())
	return 0


## 榊怜司的见面礼（捕虫网和一只瓢虫，2026-11-12 起没有网就捉不了虫）：开店时间去斗虫用品店领。
func t_gift() -> void:
	if s._snapshot().get("npc_gifts", {}).has("ahu_welcome") or tired() or now() >= HOME_BY - 150: return
	if not go_shop("ahu_insect_shop", "领榊怜司的见面礼"): return
	var r := act("npc_gift", {"gift_id": "ahu_welcome"}, 2.0)
	chk.goal("gift|ahu_welcome", "领榊怜司的见面礼（捕虫网和瓢虫）", "done" if r.get("ok", false) else "blocked", str(r.get("error", "")))


## 想升级的工具按现在的等级从低到高排（同级按路线顺序）：先把每件都升到 1 级再升 2 级，
## 不然一件卡在 2 级缺矿石，后面的工具永远轮不到（2026-11-12：斧头 2 级缺矿石，镐子五年没升，落石开不了）。
func upgrade_order() -> Array:
	var out: Array = prof.upgrade.duplicate()
	var lv: Dictionary = v().get("tool_levels", {})
	out.sort_custom(func(a, b): return int(lv.get(a, 0)) < int(lv.get(b, 0)) or (int(lv.get(a, 0)) == int(lv.get(b, 0)) and prof.upgrade.find(a) < prof.upgrade.find(b)))
	return out


func t_upgrades() -> void:
	var view := v()
	var tools: Dictionary = Config.production().get("tools", {})
	for t in upgrade_order():
		var lv := int(view.get("tool_levels", {}).get(t, 0))
		if lv >= 2 or lv >= tools.get(t, []).size(): continue
		var cost: Dictionary = tools[t][lv]
		var key := "tool|%s|%d" % [t, lv + 1]
		var title := "工具升级·%s 到 %d 级" % [t, lv + 1]
		if not has_all_total(cost.get("items", {})):
			chk.goal(key, title, "blocked", "缺矿石")
			break
		if money() < int(cost.get("money", 0)) + 300:
			money_short[title] = int(money_short.get(title, 0)) + 1
			chk.goal(key, title, "blocked", "钱不够（%d/%d）" % [money(), int(cost.money)])
			break
		if not ensure(cost.get("items", {})) or not go_shop("laotie_blacksmith", "升级工具"): break
		var r := act("upgrade_tool", {"tool_id": t}, 3.0)
		if r.get("ok", false): chk.goal(key, title, "done")
		else: chk.goal(key, title, "blocked", str(r.get("error", "")))
		break
	# 背包、温室、房子、畜棚：钱够就去问（失败原因记下来）
	t_bag()
	if route == "farming" and money() >= 5000 and not view.get("greenhouse", {}).get("repaired", false) and go_shop("azhu_workshop", "修温室"):
		var r := act("repair_greenhouse", {"operation_id": "bot_gh_%d" % today(), "request_seq": int(v().next_request_seq), "save_id": str(v().save_id)}, 3.0)
		chk.goal("greenhouse", "修温室", "done" if r.get("ok", false) else "blocked", str(r.get("error", "")))
	var hu: Array = Config.production().get("house", [])
	if int(view.get("kitchen", {}).get("house", 0)) < 1 and not hu.is_empty():
		var hc: Dictionary = hu[0]
		if money() < int(hc.get("money", 0)) + 500:
			chk.goal("house|1", "房子升级到 1 级", "blocked", "钱不够（%d/%d）" % [money(), int(hc.money)])
		elif not has_all_total(hc.get("items", {})):
			chk.goal("house|1", "房子升级到 1 级", "blocked", "缺 木材 %d/%d" % [total("wood"), int(hc.get("items", {}).get("wood", 0))])
		elif ensure(hc.get("items", {})) and go_shop("azhu_workshop", "升级房子"):
			var r := act("upgrade_house", {}, 3.0)
			chk.goal("house|1", "房子升级到 1 级", "done" if r.get("ok", false) else "blocked", str(r.get("error", "")))


func t_craft() -> void:
	# 加工：普通肥料（纤维 5 + 木材 2），农业偏重路线每周做一次
	if route == "farming" and today() % 7 == 2 and qty("fiber") >= 5 + int(want.get("fiber", 0)) and qty("wood") >= 2 + int(want.get("wood", 0)):
		if go_near("farm", ClearMap.HOME_DOOR + Vector2(0, 14), ClearMap.REACH, "做肥料"):
			act("craft", {"recipe_id": "fertilizer_normal"}, 3.0)
	# 料理：学过的菜里材料够的做一份
	var kitchen: Dictionary = v().get("kitchen", {})
	if kitchen.get("learned", []).is_empty() or kitchen.get("cookware", []).is_empty(): return
	for rid in kitchen.learned:
		if go_near("farm", ClearMap.HOME_DOOR + Vector2(0, 14), ClearMap.REACH, "做料理"):
			var r := act("cook", {"recipe_id": str(rid)}, 5.0)
			if r.get("ok", false): break


## 风物志：背包里有还没捐的标本就在家门口捐（山野之章交齐给温室钥匙），交齐的章领奖。
func t_naturalist() -> void:
	var st: Dictionary = s.naturalist_status()
	var give := []
	var ready := []
	for ch in st.get("chapters", []):
		if ch.get("ready", false): ready.append(str(ch.id))
		for it in ch.get("items", []):
			if not it.get("donated", false) and qty(str(it.id)) > 0: give.append(str(it.id))
		if not ch.get("claimed", false):
			for it in ch.get("items", []):
				if not it.get("donated", false):
					out_need(str(it.id), "风物志·" + str(ch.get("name", ch.id)) + ("（解锁 " + str(ch.unlock) + "）" if str(ch.get("unlock", "")) != "" else ""))
	if give.is_empty() and ready.is_empty(): return
	if not go_near("farm", ClearMap.HOME_DOOR + Vector2(0, 14), ClearMap.REACH, "风物志捐赠"): return
	for id in give: act("naturalist_donate", {"item_id": id}, 1.0)
	for ch in s.naturalist_status().get("chapters", []):
		if ch.get("ready", false):
			var r := act("naturalist_claim", {"chapter": str(ch.id)}, 2.0)
			chk.goal("naturalist|" + str(ch.id), "风物志·" + str(ch.get("name", ch.id)), "done" if r.get("ok", false) else "blocked", str(r.get("error", "")))


func out_need(id: String, goal_title: String) -> void:
	chk.need(id, goal_title)


func t_claims() -> void:
	var ch: Dictionary = s.chronicle_status()
	var todo := []
	for chapter in ch:
		var c = ch[chapter]
		if not c is Dictionary or int(c.get("claimed_day", 0)) > 0 or not c.get("missing", [""]).is_empty(): continue
		todo.append(str(chapter))
	if todo.is_empty() or not reach_npc("npc.fujino_sohei", "找村长领风物志奖励"): return
	for chapter in todo:
		var r := act("chronicle_claim", {"chapter": chapter}, 2.0)
		chk.goal("chronicle|" + chapter, "风物志·" + str(ch[chapter].get("name", chapter)), "done" if r.get("ok", false) else "blocked", str(r.get("error", "")))


# ---------------------------------------------------------------- 节日

func t_festival(fest: Dictionary) -> void:
	var d := today()
	var name := str(fest.get("name", ""))
	var game := str(fest.get("game", ""))
	if game == "": game = FestivalGames.game_of(str(fest.get("festival_id", "")))
	if game == "": game = str(fest.get("id", ""))
	var rec := {"day": d, "id": str(fest.get("festival_id", "")), "name": name, "game": game, "ok": false, "reason": ""}
	var from := int(fest.get("from", 540))
	if now() < from:
		if from - now() > 90: run_blocks_until(from - 30)
		if now() < from: pass_time(from - now() + 2)
	if today() != d:
		rec.reason = "还没开始就过了一天"
		chk.festivals.append(rec)
		return
	fest = s.festival_status()
	# 节日逐年变化：记下第几年、本年版本（A/B/C）、今年的小节目
	rec["year"] = int(fest.get("year", 0))
	rec["variant"] = str(fest.get("variant", ""))
	rec["annual"] = str(fest.get("annual", {}).get("title", ""))
	var area := str(fest.get("area", ""))
	var center := Vector2(fest.get("center", [0, 0])[0], fest.get("center", [0, 0])[1])
	if not go_near(area, center, 34, "去节日会场·" + name):
		rec.reason = "走不到会场 %s (%d,%d)" % [area, int(center.x), int(center.y)]
		chk.festivals.append(rec)
		chk.issue(Checks.KIND_FESTIVAL, "%s：走不到会场" % name, rec.reason, "新档按本路线玩到 %s，开场后从农场走去会场" % chk.day_text(d), "fest_nav|" + rec.id)
		return
	var r := {}
	match game:
		"harvest":
			var best := best_crop()
			if not best.is_empty() and qty(best.id) <= 0:
				# 在箱子里：先回家取（报名截止前来得及）
				if ensure({best.id: 1}): go_near(area, center, 34, "取了展品回会场")
			best = best_crop(true)
			if best.is_empty():
				rec.reason = "没有作物可参展"
			else:
				r = act("festival_join", {"item_id": best.id, "quality": int(best.quality)}, 30.0)
		"bug_cup":
			r = fest_battle()
		"circus":
			r = act("festival_game", {"result": {"scores": [5, 10, 5, 10, 0, 10, 10, 10, 0]}}, 60.0)
		"stamps":
			r = stamp_rally(area, center)
		"lanterns":
			var pts: Dictionary = FestivalGames.points(game)
			for id in pts:
				if today() != d: break
				if not go_near(str(pts[id][0]), pts[id][1], FestivalGames.POINT_REACH, "节日点位"):
					rec.reason = "走不到点位 %s" % id
					continue
				for ch in 3:
					if act("festival_point", {"point": id, "choice": ch}, 2.0).get("ok", false): break
			fest = s.festival_status()
			area = str(fest.get("area", area))
			center = Vector2(fest.get("center", [center.x, center.y])[0], fest.get("center", [center.x, center.y])[1])
			if go_near(area, center, 34, "回会场交卡"):
				r = act("festival_game", {"result": {}}, 10.0)
		"fireworks":
			r = act("festival_game", {"result": {"pattern": rng.randi_range(0, 2), "wish": rng.randi_range(0, 3)}}, 30.0)
		"boat":
			r = act("festival_game", {"result": {"companion": "", "dish": rng.randi_range(0, 2), "talk": rng.randi_range(0, 1)}}, 60.0)
		"fishing":
			r = act("festival_point", {"point": "start", "choice": 0}, 1.0)
			if r.get("ok", false):
				fest_fishing()
				r = act("festival_game", {"result": {}}, 10.0)
		"craft":
			var have := craft_exhibit()
			if not have.is_empty() and qty(have.id) <= 0:
				if ensure({have.id: 1}): go_near(area, center, 34, "取了展品回会场")
			have = craft_exhibit(true)
			var best := str(have.get("id", ""))
			var best_q := int(have.get("quality", 0))
			if best == "":
				rec.reason = "没有料理或加工品可参展" + ("（商店没有现成的料理、加工品卖，自动玩家不会做料理）" if no_craft_offer else "")
			else:
				r = act("festival_game", {"result": {"item_id": best, "quality": best_q, "material": 0, "purpose": 2}}, 30.0)
		"prayer":
			r = act("festival_game", {"result": {"shrine": "spring", "wish": 1}}, 30.0)
		_:
			rec.reason = "不认识的节日玩法 %s" % game
	if r.get("ok", false):
		rec.ok = true
	elif rec.reason == "":
		rec.reason = str(r.get("error", "没有结果"))
	# 节日会场跟村民打招呼（节日里能说话的人）
	if today() == d: t_social(3 if route == "explore_social" else 1)
	chk.festivals.append(rec)
	if not rec.ok:
		chk.issue(Checks.KIND_FESTIVAL, "%s：没能参加成（%s）" % [name, rec.reason], "玩法 %s，返回 %s" % [game, JSON.stringify(r).substr(0, 200)],
			"新档按本路线玩到 %s，到会场后按玩法操作" % chk.day_text(d), "fest|" + rec.id + "|" + route)


## 练习和正式赛各有一张卡。途中路线和操作耗时按活动秒表结算。
func stamp_rally(area: String, center: Vector2) -> Dictionary:
	var record: Dictionary = s.festival_status().record
	if record.get("done", false): return {"ok": true}
	var points := FestivalGames.points("stamps")
	for practice in [true, false]:
		if practice and (record.get("registered", false) or record.has("started")): continue
		var attempt: Dictionary = record.get("practice", {}) if practice else record
		if not FestivalGames.stamp_active(attempt):
			pass_time(0.0)
			var steps := ["practice"] if practice else (["start"] if record.get("registered", false) else ["register", "start"])
			for point in steps:
				var result := act("festival_point", {"point": point, "choice": 0}, 0.0)
				if not result.get("ok", false): return {"ok": false, "error": "festival_point %s：%s" % [point, result.get("error")]}
		stamp_running = true
		var result := stamp_course(area, center, points, attempt.get("stamps", []))
		stamp_running = false
		if not result.get("ok", false): return result
		record = s.festival_status().record
	return {"ok": record.get("done", false)}


func stamp_course(area: String, center: Vector2, points: Dictionary, collected: Array) -> Dictionary:
	for id in points:
		if id in collected: continue
		if not go_near(str(points[id][0]), points[id][1], FestivalGames.POINT_REACH, "去盖章 " + id):
			return {"ok": false, "error": "走不到盖章点 " + id}
		var result := act("festival_point", {"point": id, "choice": 0}, 2.0)
		if not result.get("ok", false): return {"ok": false, "error": "festival_point %s：%s" % [id, result.get("error")]}
	if not go_near(area, center, 34, "回会场交卡"): return {"ok": false, "error": "交卡时走不到会场"}
	pass_time(0.0)
	var result := act("festival_game", {"result": {}}, 0.0)
	if not result.get("ok", false): return {"ok": false, "error": "festival_game 交卡：%s" % result.get("error")}
	return result


func run_blocks_until(minute: int) -> void:
	if prof.forage: t_forage()
	if now() < minute and prof.fish > 0: t_fish(mini(60, minute - now()))
	if now() < minute: t_social(2)


func fest_battle() -> Dictionary:
	t_insects()
	var bugs: Array = v().get("insects", []).filter(func(b): return b.get("adult", true) and not b.get("larva", false))
	if bugs.is_empty(): return {"ok": false, "error": "没有能参赛的成虫（捉到的都是幼虫，还没养到蜕变）"}
	# 有虫袋时只有袋里的能上场（虫袋空着不限），不再拿几百只挨个试
	var bagged: Array = bugs.filter(func(b): return b.get("in_bag", false))
	if not bagged.is_empty(): bugs = bagged
	var last := {}
	for b in bugs:
		var st := act("battle_start", {"insect_id": str(b.id), "trainer_id": "bug_cup"}, 0.0)
		if not st.get("ok", false):
			last = st
			continue
		var sid := str(st.get("session_id", st.get("result", {}).get("session_id", "")))
		var secs := 0.0
		if s.battle_arena != null:
			for _i in 20000:
				if not s.battle_arena.snapshot().get("result", {}).is_empty(): break
				s.battle_arena.advance(0.05)
				secs += 0.05
		last = end_battle(sid)
		pass_time(secs + 5.0)
		if last.get("ok", false) and str(v().get("active_battle", "")) == "": break
	return last


func fest_fishing() -> void:
	# 比赛在会场的水边钓：用这张图里能钓的地方
	var area: String = s.current_area()
	var spots := fishing_spots(area, s.player_position)
	if spots.is_empty():
		chk.issue(Checks.KIND_FESTIVAL, "钓鱼大会会场所在的 %s 找不到能钓鱼的站位" % area, "World.fishing_site_near 在这张图能走的格上都为空", "新档玩到秋钓鱼大会", "fest_fish_spot|" + area)
		return
	for site_id in spots:
		if go(area, spots[site_id], "比赛钓鱼"):
			for _c in 6:
				var st := act("fish_start", {"site_id": str(site_id), "bait": qty("bait") > 0}, 0.0)
				if not st.get("ok", false): return
				var sid := str(st.get("session_id", ""))
				if s.fishing_session != null:
					var hands := {}
					for _step in 12000:
						var fs: Dictionary = s.fishing_session.snapshot()
						if str(fs.get("state", "")) == "TERMINAL": break
						if str(fs.get("state", "")) == "BITE": s.fishing_session.pull_hook()
						fs = s.fishing_session.snapshot()
						var keys: Array = FishHands.keys(fs, hands, rng)
						s.fishing_session.advance(0.01, keys[0], keys[1])
						s.advance_festival_activity(0.01)
				end_fishing(sid)
			return
