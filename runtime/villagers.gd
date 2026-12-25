extends RefCounted
## 56 名村民（2026-11-07，取代旧的白村长、老神官、巫女三个暂定角色；做法见 docs/gameplay/村民日程设计.md）。
## 资料 config/villagers.json（tools/data/build_villagers.py 生成）：地点、每人的日程规则、屋子开门时间、店铺柜台、节日站位。
## 这里只做投影：这一刻每个人在哪张图、什么位置、在做什么、能不能说话；走路按路线（villager_routes.gd）算，
## 照“几点前到”出门（路远的早出门），一天的安排算一次记住。节日当天开场时直接站到会场的固定位置、散场直接回家（不演赶路）。
## 存档里只有交谈记录（认识没有、今天说了几段、最近说过的句子）；好感在 core/social_progression.gd，由会话保存。
const Schedule = preload("../core/villager_schedule.gd")
const Routes = preload("villager_routes.gd")
const Idle = preload("villager_idle.gd")
const VillagerHome = preload("villager_home.gd")
const Social = preload("../core/social_progression.gd")
const Dialogue = preload("npc_dialogue.gd")
const Loc = preload("localization.gd")
const HeartEvents = preload("heart_events.gd")
const FestivalYears = preload("festival_years.gd")
const Economy = preload("game_economy.gd")
const ItemNames = preload("item_names.gd")
const PATH = "res://config/villagers.json"
## 旧的三个暂定角色（2026-11-07 退役）：好感存档里还有的只归档，不并入新角色。
const RETIRED = ["mayor", "priest", "maiden"]
## 交往、求婚送的东西（游戏档案：10 心送「竹编手环」交往，14 心送「星石戒指」求婚；V4.1 说以既有系统为准，暂沿用）。
const DATING_ITEM = "bamboo_bracelet"
const PROPOSAL_ITEM = "star_ring"
## 村长藤野宗平：风物志由他管（2026-11-07，接替白村长）。
const MAYOR = "npc.fujino_sohei"
const SLEEP = "睡觉"
const FESTIVAL_ACT = "过节"
const READING_ACT = "看书"
const MUSEUM_READING_SPOT = "museum_1f/长椅旁"

static var _cfg := {}
static var _ids := []
static var _by_name := {}

var _engine
var _state := {}
static var _plans := {}
static var _plans_day := 0
static var _handoffs := {}
static var _keeper_shops := {}
var _slots := {}
var _context_signature_fields := []
var _context_signature := ""
var _character_profiles := {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary: _cfg = parsed
	return _cfg


static func keeper_shop(id: String) -> Dictionary:
	if _keeper_shops.is_empty():
		for sid in config().shops:
			for keeper in config().shops[sid].keepers:
				_keeper_shops[keeper] = sid
	var sid: String = _keeper_shops.get(id, "")
	return config().shops.get(sid, {})


static func ids() -> Array:
	if _ids.is_empty(): _ids = config().get("people", {}).keys()
	return _ids


static func person(id: String) -> Dictionary:
	return config().get("people", {}).get(id, {})


static func name_of(id: String) -> String:
	return str(person(id).get("name", id))


## 按名字找人（委托板的委托人写的是名字）；找不到为 ""。
static func id_by_name(name: String) -> String:
	if _by_name.is_empty():
		for id in ids(): _by_name[name_of(id)] = id
	return str(_by_name.get(name, ""))


static func place(id: String) -> Dictionary:
	return config().get("places", {}).get(id, {})


static func romance(id: String) -> bool:
	return person(id).get("spouse") != null


## 好感核心的设置：56 人，可结婚的照名册；生日和礼物喜好开发定（用户 2026-11-09 授权，tools/data/villager_gifts.py）：
## 每人的档位表 preferences 和全村通用的 universal 由 gift_map()、universal_gifts() 按当前物品表算好（数值、生日 ×3 在好感核心）。
## 心愿 370 个的要求与谢礼由 tools/data/wish_content.py 定义：资料里写名字，这里按当前物品表换成编号（runtime/item_names.gd，换新物品表前后都能用）。
static func social_config() -> Dictionary:
	var npcs := {}
	for id in ids():
		var wishes := {}
		for star in Social.gates(romance(id)):
			wishes[str(star)] = ItemNames.pick(person(id).get("wishes", {}).get(str(star), {}).get("needs", []))
		npcs[id] = {"romance": romance(id), "birthday": int(person(id).get("birthday", 1)), "birthday_enabled": person(id).has("birthday"), "preferences": gift_map(id).duplicate(), "wishes": wishes}
	return {"overflow_policy": "bank", "loss_policy": "bank_first", "rounding": "floor", "dating_item": DATING_ITEM, "proposal_item": PROPOSAL_ITEM,
		"quality": {"normal": 1.0, "silver": 1.15, "gold": 1.3, "purple": 1.5}, "npcs": npcs, "universal": universal_gifts().duplicate(), "retired": RETIRED}


# ---------------------------------------------------------------- 屋子开门（照星露谷：各家时间不同，锁门后进不去）
static func room(id: String) -> Dictionary:
	return config().get("rooms", {}).get(id, {})


static func door_open(room_id: String, minute: int, weekday: int, festival: bool) -> bool:
	var r := room(room_id)
	if r.is_empty(): return true
	if festival and r.get("festival_locked", false): return false
	if weekday in r.get("closed_weekdays", []).map(func(d): return int(d)): return false
	return minute >= int(r.open) and minute < int(r.close)


static func _clock(m: int) -> String:
	return "%d:%02d" % [m / 60, m % 60]


const WEEKDAY_NAMES = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]
static func hours_text(room_id: String) -> String:
	var r := room(room_id)
	if r.is_empty(): return ""
	var text := "%s～%s " % [_clock(int(r.open)), _clock(int(r.close))]
	var closed: Array = r.get("closed_weekdays", [])
	if not closed.is_empty(): text = text.strip_edges() + "，" + "、".join(closed.map(func(d): return WEEKDAY_NAMES[int(d)])) + "不开，"
	return text


# ---------------------------------------------------------------- 节日
## 这天是哪场节日（10 场，原件 V1.4 的候选日期），不是节日为 ""。
static func festival_on(season: String, day: int) -> String:
	for id in config().get("festivals", {}):
		var f: Dictionary = config().festivals[id]
		if str(f.season) == season and int(f.day) == day: return id
	return ""


## 日历上的 10 场在 festivals；不按日历办的（两社联合祭典，2026-11-07 主线，惊蛰宫修完第二天办一次）在 special_festivals。
static func festival(id: String) -> Dictionary:
	return config().get("festivals", {}).get(id, config().get("special_festivals", {}).get(id, {}))


## 这场节日这次在哪几个时段、谁站哪（惊蛰宫完全修好、天镜湖打通后换会场）。
## annual：本年版本 A/B/C（2026-11-09 节日逐年变化）；B、C 年只挪小节目主持和两位观看的人（变体里只记挪动的人），
## 修复、解锁变体排在前面，换了会场就用换后的站位。
static var _annual_phases := {}
static func festival_phases(id: String, repairs: int, unlocked: Array, annual: String = "A") -> Array:
	var f := festival(id)
	if f.is_empty(): return []
	for v in f.get("variants", []):
		var q: Dictionary = v.get("if", {})
		if q.has("annual"):
			if str(q.annual) != annual: continue
			var key := id + "|" + annual
			if not _annual_phases.has(key):
				var phases: Array = f.phases.duplicate(true)
				for i in v.get("positions", {}):
					if int(i) < phases.size(): phases[int(i)].positions.merge(v.positions[i], true)
				_annual_phases[key] = phases
			return _annual_phases[key]
		var ok := true
		if q.has("repairs") and (repairs < int(q.repairs[0]) or repairs > int(q.repairs[1])): ok = false
		if q.has("unlocked") and q.unlocked.any(func(a): return not a in unlocked): ok = false
		if ok: return v.phases
	return f.phases


# ---------------------------------------------------------------- 设置、上下文
## 2026-11-13 性能：日程引擎配好以后只拿来查（不改），村民表又是读文件得来、运行中不变；会话每次重建各域都要重新校验 56 人的日程（约 10 毫秒），
## 改成第一次配好后共用同一个引擎和地点表。
static var _shared_engine = null
static var _shared_slots := {}
func configure(_unused: Dictionary = {}) -> Dictionary:
	var c := config()
	if c.is_empty() or not c.get("people") is Dictionary or c.people.size() != 56: return {"ok": false, "error": "invalid_village_config"}
	_character_profiles.clear()
	if _shared_engine != null:
		_engine = _shared_engine
		_slots = _shared_slots
	else:
		var people := {}
		for id in c.people: people[id] = {"rest": c.people[id].rest, "rules": c.people[id].rules}
		var e = Schedule.new()
		var r: Dictionary = e.configure({"places": c.places, "people": people})
		if not r.ok: return r
		_engine = e
		_slots = {}
		for id in c.people:
			for rule in c.people[id].rules:
				var p := str(rule.place)
				if not _slots.has(p): _slots[p] = []
				if not id in _slots[p]: _slots[p].append(id)
		_shared_engine = e
		_shared_slots = _slots
	_state = {"version": 2, "day": 1, "talks": {}, "stories": {"seen": {}, "after": []}}
	for id in c.people: _state.talks[id] = _fresh_talk()
	return {"ok": true}


static func _fresh_talk() -> Dictionary:
	return {"met": false, "count": 0, "day": 0, "today": [], "recent": []}


static func _error(code: String) -> Dictionary:
	return {"ok": false, "error": code}


## 会话给的上下文：day、minute（可带小数）、season、weather 必有；festival（节日编号）、repairs、repaired、unlocked、rel、flags、stars、seed、events 可选。
func _ctx(context: Variant) -> Dictionary:
	if _engine == null or not context is Dictionary: return _error("invalid_context")
	if not Social.integer(context.get("day"), 1, 1000000) or not (context.get("minute") is int or context.get("minute") is float): return _error("invalid_context")
	if not str(context.get("season", "")) in Schedule.SEASONS or not str(context.get("weather", "")) in Schedule.WEATHER: return _error("invalid_context")
	var minute := clampf(float(context.minute), 0.0, 1559.99)
	var c := {"ok": true, "day": int(context.day), "minute": minute, "weekday": (int(context.day) - 1) % 7, "season": str(context.season),
		"weather": str(context.weather), "festival": str(context.get("festival", "")), "repairs": int(context.get("repairs", 0)),
		"repaired": context.get("repaired", []), "unlocked": context.get("unlocked", []), "rel": context.get("rel", {}), "flags": context.get("flags", []),
		"stars": context.get("stars", {}), "seed": str(context.get("seed", "")), "events": context.get("events", []),
		"appointments": context.get("appointments", {}) if context.get("appointments", {}) is Dictionary else {}}
	c.holiday = c.festival != ""
	var signature_fields := [c.day, c.season, c.weather, c.festival, c.repairs, c.repaired, c.unlocked, c.rel, c.flags, c.appointments]
	if signature_fields != _context_signature_fields:
		_context_signature_fields = signature_fields.duplicate(true)
		_context_signature = JSON.stringify(signature_fields).sha256_text()
	c.key = _context_signature
	return c


# ---------------------------------------------------------------- 一天怎么走
func _home(id: String, c: Dictionary) -> String:
	return "home/家里" if str(c.rel.get(id, "single")) == "married" else str(person(id).home)


func _target(id: String, place_id: String) -> Dictionary:
	var p := place(place_id)
	var area := str(p.get("area", ""))
	var pos := Vector2(p.at[0], p.at[1]) if p.has("at") else Vector2.ZERO
	# 座位、泡汤点一人一个，不往旁边错开（2026-11-16：原来同一个座位日程里排过三个人，第三个人哪怕别人不在也被错到过道上坐）
	if area != "" and place_id != MUSEUM_READING_SPOT and stance_of(area, place_id, "") == "":
		pos = Routes.slot(area, pos, _slots.get(place_id, []).find(id))
	return {"area": area, "pos": pos}


func _seg(id: String, m: Dictionary) -> Dictionary:
	var tg := _target(id, str(m.place))
	# 坐下的地方转好朝向：桌子后面的座位脸朝前，吧台座背对着（村民生活改造 2026-11-12）
	var face := "down" if m.act == READING_ACT else ""
	var spot := str(m.place).get_slice("/", 1)
	if spot.begins_with("座位") or spot.begins_with("吧台座") or spot.begins_with("背对座"):
		# 2026-11-16：座位都对着北边的桌子、课桌、柜台坐（人在凳子、椅子上，背对镜头）；坐到椅凳物件上以后朝向以座位为准（会话 _seat_villagers）
		face = "up"
	return {"at": int(m.at), "area": tg.area, "pos": tg.pos, "act": str(m.act), "place": str(m.place), "teleport": false, "arrive_by": m.get("arrive_by", false), "face": face}


## 一天的行程：[{dep 出门, arr 到, area, pos, act, place, route}]，按出门时间排。
func _plan(id: String, c: Dictionary) -> Array:
	var legs := _base_plan(id, c)
	var shop := keeper_shop(id)
	if shop.is_empty() or shop.keepers.size() < 2 or c.holiday: return legs
	var key := id + "|" + str(c.key)
	if _handoffs.has(key): return _handoffs[key]
	# 下一班已在来柜台的路上时，留到实际到达才离柜。保留路线与速度，挤掉的只是停留时间。
	var result := legs.duplicate()
	for i in range(1, result.size()):
		var leg: Dictionary = result[i]
		var dep := maxf(float(leg.dep), float(result[i-1].arr))
		if result[i-1].place == shop.keeper_place and leg.place != shop.keeper_place:
			for keeper in shop.keepers:
				if keeper == id: continue
				for relief in _base_plan(keeper, c):
					if relief.place == shop.keeper_place and relief.dep <= leg.dep and leg.dep < relief.arr:
						dep = maxf(dep, relief.arr)
		if dep > float(leg.dep):
			result[i] = leg.duplicate()
			result[i].dep = dep
			result[i].arr = dep + (float(leg.arr) - float(leg.dep))
	_handoffs[key] = result
	return result


func _base_plan(id: String, c: Dictionary) -> Array:
	if _plans_day != int(c.day):
		_plans.clear()
		_handoffs.clear()
		_plans_day = int(c.day)
	var key := id + "|" + str(c.key)
	if _plans.has(key): return _plans[key]
	var segs := []
	var phases: Array = festival_phases(c.festival, c.repairs, c.unlocked, FestivalYears.variant_of_day(int(c.day))) if c.festival != "" else []
	var marks: Array = _engine.day_plan(id, c)
	# 心愿的约定（2026-11-07）：今天约了就在约好的时段去约好的地方，到点再回原来的安排。
	var ap: Variant = c.appointments.get(id)
	if ap is Dictionary and phases.is_empty() and not place(str(ap.get("place", ""))).is_empty():
		var from := int(ap.from)
		var to := int(ap.to)
		var resumed: Dictionary = {}
		var kept := []
		for m in marks:
			if int(m.at) <= to: resumed = m
			if int(m.at) < from or int(m.at) > to: kept.append(m)
		kept.append({"at": from, "place": str(ap.place), "act": "赴约", "arrive_by": true})
		if not resumed.is_empty(): kept.append({"at": to, "place": str(resumed.place), "act": str(resumed.act)})
		kept.sort_custom(func(a, b): return int(a.at) < int(b.at))
		marks = kept
	if phases.is_empty():
		for m in marks: segs.append(_seg(id, m))
	else:
		# 节日：开场前照平常（节日当天算休息日），开场直接站到会场，散场直接回家，之后再照平常
		var f_start := int(phases[0].from)
		var f_end := int(phases[-1].to)
		for m in marks:
			if int(m.at) < f_start: segs.append(_seg(id, m))
		for ph in phases:
			var p: Variant = ph.positions.get(id)
			if p != null:
				# 站位带朝向（第 4 项，2026-11-09）；小孩还有第 5 项：在一小块地方来回走，每 20 分钟换一个点走过去
				var spot := Vector2(p[1], p[2])
				var face := str(p[3]) if p.size() > 3 else ""
				segs.append({"at": int(ph.from), "area": str(p[0]), "pos": spot, "act": FESTIVAL_ACT, "place": "", "teleport": true, "face": face})
				if p.size() > 4 and p[4] is Array and not p[4].is_empty():
					var pts: Array = [spot]
					for q in p[4]: pts.append(Vector2(q[0], q[1]))
					var t := int(ph.from) + 20
					var k := 1
					while t < int(ph.to) - 10:
						segs.append({"at": t, "area": str(p[0]), "pos": pts[k % pts.size()], "act": FESTIVAL_ACT, "place": "", "teleport": false, "face": face})
						t += 20
						k += 1
		var home := _target(id, _home(id, c))
		segs.append({"at": f_end, "area": home.area, "pos": home.pos, "act": "在家", "place": _home(id, c), "teleport": true})
		for m in marks:
			if int(m.at) > f_end: segs.append(_seg(id, m))
	# 最早 6:00 从家里出门（用户 2026-11-12 定）：一天从 6:00 算起，第一段不在自己家（早起去干活的）就先在家，6:00 再走过去，不跑。
	if not segs.is_empty() and float(segs[0].at) <= 360.0 and not _in_own_house(id, str(segs[0].place)):
		var hm := _target(id, _home(id, c))
		segs[0] = segs[0].duplicate()
		var depart := 360.0
		var shop := keeper_shop(id)
		# 六点开门的首班按实际步程从家出发，开摊时已在柜台。
		if shop.get("keeper_place", "") == segs[0].place and float(segs[0].at) <= 360:
			var route := Routes.route(hm.area, hm.pos, segs[0].area, segs[0].pos)
			if route.ok: depart -= float(route.length) / float(config().walk)
		segs[0].at = depart
		segs[0].teleport = false
		segs[0].walk_only = true
		segs.push_front({"at": depart, "area": hm.area, "pos": hm.pos, "act": "在家", "place": _home(id, c), "teleport": true})
	segs = VillagerHome.expand_home_segs(id, person(id), config().get("people", {}), segs)
	var walk := float(config().get("walk", 3.75))
	var run := float(config().get("run", 7.5))
	var legs := []
	for i in segs.size():
		var s: Dictionary = segs[i]
		if legs.is_empty():
			legs.append({"dep": float(s.at), "arr": float(s.at), "area": s.area, "pos": s.pos, "act": s.act, "place": s.place, "route": {}, "face": s.get("face", "")})
			continue
		var prev: Dictionary = legs[-1]
		# 赴约沿用 arrive_by：来不及完成的中途停靠让给约定，直接从上一处出发。
		# 室内重做后路程变长，不能先绕回家再去赴约；仍按原路线和原走跑速度计算。
		if s.get("arrive_by", false):
			while legs.size() > 1:
				var direct: Dictionary = Routes.route(prev.area, prev.pos, s.area, s.pos)
				if not direct.ok or float(prev.arr) + float(direct.length) / run <= float(s.at): break
				legs.pop_back()
				prev = legs[-1]
		if s.teleport or s.area == "" or prev.area == "" or (prev.area == s.area and prev.pos.distance_to(s.pos) < 0.5):
			# 同一个地方换件事（如“做远程账务”→“在家”）：上一段还没走到就等走到再换，不然人走到半路就一下出现在目的地
			# （2026-11-11 检查：三枝航 16:30 从杂货店往家走要 58 分钟，17:00 就瞬间到家）。
			var at := float(s.at) if s.teleport or s.area == "" or prev.area == "" else maxf(float(s.at), float(prev.arr))
			legs.append({"dep": at, "arr": at, "area": s.area, "pos": s.pos, "act": s.act, "place": s.place, "route": {}, "face": s.get("face", "")})
			continue
		var r: Dictionary = Routes.route(prev.area, prev.pos, s.area, s.pos)
		var length: float = float(r.length) if r.ok else 0.0
		# 从家里出门按“几点前到”提早走（路远的早出门）；上学、上班、做事的地方到点才走，不提前溜。
		# 平时走路，走路会迟到才跑（用户 2026-11-07）：从家出门赶不上点就跑；别处到点出发、走过去会误了下一段就跑。
		var from_home: bool = _at_home(id, str(prev.place)) or s.get("arrive_by", false)
		# 下一段换了地方才算会误（下一段还在这儿，晚到一会儿不要紧）
		var next_at := INF
		for j in range(i + 1, segs.size()):
			if segs[j].teleport or segs[j].area != s.area or segs[j].pos.distance_to(s.pos) >= 0.5:
				next_at = float(segs[j].at)
				break
		var speed := walk
		var dep := maxf(float(prev.arr), float(s.at) - length / walk) if from_home else maxf(float(prev.arr), float(s.at))
		if s.get("walk_only", false):
			dep = maxf(float(prev.arr), float(s.at))
		elif from_home and dep + length / walk > float(s.at) + 0.01:
			speed = run
			dep = maxf(float(prev.arr), float(s.at) - length / run)
		elif not from_home and dep + length / walk > next_at:
			speed = run
		legs.append({"dep": dep, "arr": dep + length / speed, "area": s.area, "pos": s.pos, "act": s.act, "place": s.place, "route": r if r.ok else {}, "speed": speed, "face": s.get("face", "")})
	_plans[key] = legs
	return legs


## 这一刻在哪：{area, pos, act, place, walking, to}。
func _locate(id: String, c: Dictionary, minute: float) -> Dictionary:
	var legs := _plan(id, c)
	if legs.is_empty(): return {"area": "", "pos": Vector2.ZERO, "act": "", "place": "", "walking": false}
	var leg: Dictionary = legs[0]
	var next_dep := INF
	for l in legs:
		if float(l.dep) <= minute: leg = l
		else:
			next_dep = float(l.dep)
			break
	if not leg.route.is_empty() and minute < float(leg.arr):
		var at: Dictionary = Routes.along(leg.route, (minute - float(leg.dep)) * float(leg.speed))
		return {"area": at.area, "pos": at.position, "act": leg.act, "place": leg.place, "walking": true, "to": leg.area, "to_pos": leg.pos,
			"running": float(leg.speed) > float(config().get("walk", 3.75))}
	var out := {"area": leg.area, "pos": leg.pos, "act": leg.act, "place": leg.place, "walking": false, "to": leg.area, "to_pos": leg.pos, "face": leg.get("face", "")}
	# 站着的人不发呆（2026-11-16，规则 config/villager_idle.json）：在原地附近走一两步、转向，店里看货、结账。
	# 坐着、泡汤、睡觉、节日站位不动；位置只由人、日子、点、到了多久决定，对话距离、气泡、存档都看这个位置。
	if str(leg.act) != SLEEP and str(leg.act) != FESTIVAL_ACT and str(leg.get("face", "")) == "" and stance_of(str(leg.area), str(leg.place), str(leg.act)) == "":
		var d := Idle.drift(id, int(c.get("day", 1)), str(leg.area), leg.pos, str(leg.place), str(leg.act), minute - float(leg.arr))
		if not d.is_empty():
			out.base = leg.pos
			out.pos = d.pos
			out.idle_face = d.face
			out.idle = d.at
			out.idle_kind = d.kind
			out.strolling = d.moving
			# 闲逛停在别的格、下一段快出发了：先走回原点，出门那一刻正好在路线起点（2026-11-22：不然出门时从闲逛格闪回原点）
			if next_dep < INF and Vector2(d.pos).distance_to(leg.pos) >= 0.5:
				var walk := float(config().get("walk", 3.75))
				var home: Dictionary = Routes.route(str(leg.area), Vector2(d.pos), str(leg.area), leg.pos)   # 按路线走回去，不穿货架、墙
				if home.ok and next_dep - minute < float(home.length) / walk:
					out.pos = Routes.along(home, float(home.length) - maxf(0.0, next_dep - minute) * walk).position
					out.strolling = true
	return out


## 静态人物资料按实例缓存；重新 configure 时失效，不与候选或恢复实例共享。
func _character_profile(id: String) -> Dictionary:
	if not _character_profiles.has(id):
		_character_profiles[id] = _build_character_profile(id)
	return _character_profiles[id]


func _build_character_profile(id: String) -> Dictionary:
	var p := person(id)
	# 动态字段只占位，保留原公开记录的字段顺序；每次投影覆盖这些字段。
	return {"id": id, "name": p.name, "role": p.role, "identity": p.role,
		"area": "", "position": null, "destination": null, "location_id": "", "location_name": "", "activity": "", "face": "",
		"running": false, "available": false, "asleep": false, "walking": false, "visible": false,
		"portrait_color": p.color, "can_knock": false, "provisional": true, "content_notice": config().content_notice,
		"schedule_status": "开发定（用户 2026-11-09 授权）", "met": false, "talked_today": false,
		"birthday_status": "开发定（用户 2026-11-09 授权）", "birthday_known": p.has("birthday"),
		"birthday": int(p.get("birthday", 0)), "preferences_status": "开发定（用户 2026-11-09 授权）"}


## 日程和精确坐标始终实时投影；只改本次副本，不存储候选或上次位置。
func _project_character(id: String, c: Dictionary, located: Dictionary = {}) -> Dictionary:
	var row := _character_profile(id).duplicate(true)
	var at := located if not located.is_empty() else _locate(id, c, c.minute)
	row.position = [at.pos.x, at.pos.y]
	row.destination = [at.to_pos.x, at.to_pos.y] if at.has("to_pos") else [at.pos.x, at.pos.y]
	var visible: bool = at.area != ""
	var t: Dictionary = _state.talks[id]
	var where := str(place(str(at.place)).get("name", "节日会场" if at.act == FESTIVAL_ACT else ""))
	if where == "" and VillagerHome.is_home_subplace(str(person(id).get("room", "")), str(at.place)):
		var home_title := str(place(str(person(id).get("home", ""))).get("name", "")).get_slice("·", 0)
		where = VillagerHome.subplace_name(str(at.place), home_title)
	row.area = at.area
	row.location_id = at.place
	row.location_name = ("去" + str(where)) if at.walking and at.act != FESTIVAL_ACT else str(where)
	row.activity = ("赶路" if at.get("running", false) else "在路上") if at.walking and at.act != FESTIVAL_ACT else str(at.act)
	row.face = at.get("face", "")
	row.idle_face = at.get("idle_face", "")   # 站着的人停下时朝哪（小动作，villager_idle.gd；闲聊时界面按对方摆，盖过这个）
	row.idle = at.get("idle", "")             # counter 在柜台前结账、shelf 在看货、turn 原地转身（气泡按它挑）
	row.idle_kind = at.get("idle_kind", "")
	row.idle_moving = at.get("strolling", false)   # 闲逛、看货正在走那一两步（让路那层当走着的人算，villager_traffic.gd）
	row.stance = "" if at.walking else stance_of(str(at.area), str(at.place), str(at.act))
	row.running = at.get("running", false)
	row.available = visible and at.act != SLEEP
	row.asleep = at.act == SLEEP
	row.walking = at.walking
	row.visible = visible
	row.met = bool(t.met)
	row.talked_today = int(t.day) == int(c.day)
	return row


## 便宜的姿势（村民生活改造 2026-11-12，主管定先不出姿势图）：坐在桌子后面、吧台前的往下沉一截、截掉腿，让桌子挡住下半身；
## 泡温泉的只露上半身，下面画淡淡的水波纹和热气。画法在 ui/clear_farm/npc_sprite.gd。
## 主管 11-12 看过样子：长椅上坐、看书先不做（空地上沉一截不像坐，手里的小书看不出来），等出姿势图。
const SEAT_WORDS := ["吧台座", "背对座", "牌桌", "饭桌", "座位"]  # 餐馆的“餐桌”是站着招呼、唱歌的通用点，不算座位
const SOAK_PLACES := ["露天温泉池", "林子里的秘汤", "泡汤处"]
## 2026-11-12 用户看过不满意（像蹲着、穿模），主管定停用；2026-11-15 美术画好 56 位村民的坐姿、泡汤图（npc_sprite.gd 画正式姿势图），
## 主管派接入，重新打开。
const STANCE_ON := true
static func stance_of(area: String, place_id: String, act: String) -> String:
	if not STANCE_ON: return ""
	var name := place_id.get_slice("/", 1)
	if area == "cloud_onsen":
		for w in SOAK_PLACES:
			if name.begins_with(w): return "soak"
	# 汤屋男汤、女汤的泡汤点（2026-11-16 挪进池水里）也泡
	if name.begins_with("男汤·") or name.begins_with("女汤·"): return "soak"
	for w in SEAT_WORDS:
		if name.contains(w): return "sit"
	return ""


## 现在谁在哪：保留公开防御副本；调用者修改人物、坐标或返回数组不影响缓存。
func view(context: Variant) -> Dictionary:
	var c := _ctx(context)
	if not c.ok: return c
	var all := _locate_all(c)
	var out := []
	for id in ids(): out.append(_project_character(id, c, all[id]))
	return {"ok": true, "characters": out}


## 这一刻所有人在哪，站着走动的人互相不踩同一格（2026-11-16 小动作）：view 和 where 都用这个，两边一致。
func _locate_all(c: Dictionary) -> Dictionary:
	var all := {}
	for id in ids(): all[id] = _locate(id, c, c.minute)
	_unclash(all)
	return all


## 小动作停下的那一格已经有人（别人不动地站着、别人原本的点位、先停在那儿的人）就退回自己的点位；闲逛经过已占格也留在自己预留的邻格。
static func _unclash(all: Dictionary) -> void:
	var taken := {}   # 图 → {格: true}
	var moved := []
	for id in all:
		var a: Dictionary = all[id]
		if str(a.area) == "" or bool(a.walking): continue
		if not taken.has(a.area): taken[a.area] = {}
		taken[a.area][Vector2i((Vector2(a.get("base", a.pos)) / 16.0).floor())] = true
		if a.has("base"): moved.append(id)
	if moved.is_empty(): return
	moved.sort()   # ids() 本来就排好了，这里保险
	for id in moved:
		var a: Dictionary = all[id]
		var cell := Vector2i((Vector2(a.pos) / 16.0).floor())
		if cell == Vector2i((Vector2(a.base) / 16.0).floor()): continue
		if taken[a.area].has(cell):
			a.pos = a.base
			a.strolling = false
			a.idle_face = ""
			a.idle = ""
			continue
		taken[a.area][cell] = true


## 某人这一刻在哪（会话核对“人在不在跟前”用）。
func where(id: String, context: Variant) -> Dictionary:
	var c := _ctx(context)
	if not c.ok: return c
	if not ids().has(id): return _error("unknown_npc")
	var at: Dictionary = _locate_all(c)[id]
	at.ok = true
	return at


## 采用当天实际路线（含节日、店班与预约）。晨间寄信可预告当天有停留的外出。
func rescuer_at(area: String, position: Vector2, context: Dictionary, radius: float) -> String:
	var c := _ctx(context)
	var found := ""
	for id in ids():
		var at := _locate(id,c,c.minute)
		if at.area!=area or at.act==SLEEP: continue
		var distance := position.distance_to(at.pos)
		if distance<radius:
			radius=distance
			found=id
	return found


func has_outing(id: String, context: Dictionary) -> bool:
	var c := _ctx(context)
	if not c.ok or c.rel.get(id) != "married": return false
	return _plan(id,c).any(func(leg): return not str(leg.area) in ["","home","home_2f","farm"] and float(leg.arr) < 1560)


## 心愿“在家”（2026-11-07）：这人这一刻是不是在自己家里（不在路上、没睡）。
func at_home_now(id: String, context: Variant) -> bool:
	var c := _ctx(context)
	if not c.ok or not ids().has(id): return false
	var at := _locate(id, c, c.minute)
	return not at.walking and at.act != SLEEP and _at_home(id, str(at.place))


## 店主在不在柜台（营业时间店主站柜台后面，不在就买不了；用户 2026-11-06 照星露谷）。没登记店主的地方算在。
func keeper_present(shop_id: String, context: Variant) -> bool:
	var s: Dictionary = config().get("shops", {}).get(shop_id, {})
	if s.is_empty(): return true
	var c := _ctx(context)
	if not c.ok: return false
	for k in s.keepers:
		var at := _locate(str(k), c, c.minute)
		if at.place == s.keeper_place and not at.walking: return true
	return false


# ---------------------------------------------------------------- 说话
func _roll_day(t: Dictionary, day: int) -> void:
	if int(t.day) == day or int(t.day) == 0: return
	var recent: Array = t.recent.filter(func(r): return int(r[0]) > day - Dialogue.recent_days())
	if not t.today.is_empty(): recent.append([int(t.day), t.today.duplicate()])
	t.recent = recent.filter(func(r): return int(r[0]) > day - Dialogue.recent_days())
	t.today = []
	t.count = 0


## 在不在自己家（家里、床边；婚后是玩家农场的家）。前店后住的柜台、炉子前不算在家。
func _at_home(id: String, place: String) -> bool:
	var room := str(person(id).room)
	return place == str(person(id).home) or place == room + "/床边" or place.begins_with("home/") or VillagerHome.is_home_subplace(room, place)


## 在自己住的屋里（楼上楼下、床边、灶台前都算；婚后是玩家农场的家）。
func _in_own_house(id: String, place: String) -> bool:
	if place.begins_with("home/") or _at_home(id, place): return true
	var room := str(person(id).room)
	var area := place.get_slice("/", 0)
	return room != "" and (area == room or area == room + "_2f")


## 这人现在在哪：在自己家（婚后是玩家农场的家）为 at_home，在上班、上学的地方为 at_work（补充台词按它挑）。
## 村民生活改造（2026-11-12）另加的场合，补充台词按它挑（标签对照见 docs/gameplay/日常对白补充/README.md）：
## evening_out 18:00 后在屋外；restaurant_evening 17:00 后在餐馆当客人，friday_party 周五 19:00 后在餐馆；
## evening_shop 花井一家 18:00 后看店；hobby 在自己爱好的地方；home_activity 在自己家里做事（不是干站着、睡觉、吃饭）；
## onsen 在云隐温泉泡汤（室内男汤、女汤，室外足汤）；stall_keeper 摆季节小摊。
func _place_tags(id: String, at: Dictionary, c: Dictionary = {}) -> Array:
	var place := str(at.get("place", ""))
	if place == "" or at.get("walking", false): return []
	var tags := []
	if _at_home(id, place): tags.append("at_home")
	elif place in person(id).get("work_places", []): tags.append("at_work")
	var area := str(at.get("area", place.get_slice("/", 0)))
	var act := str(at.get("act", ""))
	var minute := float(c.get("minute", 600))
	var family := str(person(id).get("household", "")) == "home.restaurant"
	if _in_own_house(id, place) and act != "在家" and act != SLEEP and not act.begins_with("吃"): tags.append("home_activity")
	if place in person(id).get("hobby_places", []) and not _in_own_house(id, place): tags.append("hobby")
	if minute >= 1080 and area != "" and area != "home" and not area.begins_with("room_"): tags.append("evening_out")
	if area == "room_restaurant" and family and minute >= 1080: tags.append("evening_shop")
	if area == "room_restaurant" and not family and minute >= 1020:
		tags.append("restaurant_evening")
		if c.has("day") and (int(c.day) - 1) % 7 == 4 and minute >= 1140: tags.append("friday_party")
	if (area == "cloud_onsen" and act in ["泡足汤", "泡温泉"]) or (area in ["room_onsen_men", "room_onsen_women"] and act == "泡温泉"):
		tags.append("onsen")
	if act.begins_with("摆") and act.ends_with("摊"): tags.append("stall_keeper")
	return tags


func _dialogue_ctx(id: String, c: Dictionary, t: Dictionary, tags: Array = []) -> Dictionary:
	var recent := []
	for r in t.recent: recent.append_array(r[1])
	var band := ""
	for name in Dialogue.rules().get("time_bands", {}):
		var span: Array = Dialogue.rules().time_bands[name]
		if float(c.minute) >= float(span[0]) and float(c.minute) < float(span[1]): band = str(name)
	return {"npc": id, "day": c.day, "season": c.season, "weather": c.weather, "hearts": int(c.stars.get(id, 0)),
		"relationship": str(c.rel.get(id, "single")), "events": c.events, "festival": c.festival != "", "seed": c.seed,
		"recent": recent, "today": t.today.duplicate(), "shown_once": [], "birthday": is_birthday(id, int(c.day)), "tags": tags, "flags": c.flags,
		"time_band": band, "festival_phase": _festival_phase(c)}


## 仅使用公开日历的前后一天；联合祭典由主线决定，不能提前凭日期推测。
static func _festival_phase(c: Dictionary) -> String:
	if str(c.festival) != "": return "during"
	for offset in [1, -1]:
		if int(c.day) + offset < 1: continue
		var d: int = (int(c.day) - 1 + int(offset) + 112) % 112
		if festival_on(["spring", "summer", "autumn", "winter"][d / 28], d % 28 + 1) != "":
			return "before" if offset == 1 else "after"
	return ""


## 专场台词沿用普通谈话窗口；只在当天会场开放且本人正在过节时显示，整段一天一次。
## 年度节日（2026-11-09 节日逐年变化）：按原件 07 的层依次说交往或婚后句、修复前后句、节前或节后句、B/C 年的年度主题句，
## 每句一天一次，不占三段普通聊天（runtime/festival_years.gd）。
func _festival_line(id: String, c: Dictionary, t: Dictionary, at: Dictionary) -> Dictionary:
	if str(c.festival) == "" or str(at.act) != FESTIVAL_ACT: return {}
	var line_id := "%s:%s" % [c.festival, id]
	var text: Array = festival(str(c.festival)).get("dialogues", {}).get(id, [])
	if not text.is_empty(): return {} if line_id in t.today else {"id": line_id, "text": text}
	for line in FestivalYears.npc_lines(str(c.festival), id, int(c.day), float(c.minute), str(c.rel.get(id, "single")), int(c.repairs) >= 11):
		if not str(line.id) in t.today: return line.merged({"yearly": true})
	return {}


static func _text(line: Dictionary) -> String:
	if line.has("text_key"): return Loc.t(str(line.text_key))
	var t: Variant = line.get("text", "")
	# 2026-11-22 村民新稿的日常台词里有 {玩家名}、{农场名}，和剧情演出一样换掉。
	return HeartEvents.text("\n".join(t) if t is Array else str(t))


## 交谈：第一次见面播见面的话；生日那天第一次说话说生日的话（当天一次，不占三段，NPC 集成规范 V1.2）；
## 之后每天第 1、2 段按选句器挑，第 3 段起是收尾句（原件 V4.1 的日常对白）。
func register_talk(id: String, context: Variant) -> Dictionary:
	var c := _ctx(context)
	if not c.ok: return c
	if not ids().has(id): return _error("unknown_npc")
	var at := _locate(id, c, c.minute)
	if at.area == "" or at.act == SLEEP: return _error("npc_unavailable")
	if int(c.day) < int(_state.day): return _error("day_rewind")
	var t: Dictionary = _state.talks[id]
	_roll_day(t, c.day)
	var line: Dictionary
	var key := ""
	var tags := _place_tags(id, at, c)
	var after := _story_line(id, c, t)
	var birthday: Dictionary = Dialogue.birthday_line(_dialogue_ctx(id, c, t, tags)) if t.met and is_birthday(id, int(c.day)) else {}
	var festival_line := _festival_line(id, c, t, at)
	if not t.met:
		line = Dialogue.first_meeting(_dialogue_ctx(id, c, t, tags))
		key = "first"
	elif not birthday.is_empty():
		line = birthday
		key = "birthday"
	elif not festival_line.is_empty() and not festival_line.get("yearly", false):
		line = festival_line
		key = "festival"
	elif not after.is_empty():
		line = after
		key = str(after.key)
	elif not festival_line.is_empty():
		# 年度节日台词（2026-11-09）排在好感剧情的事后句、节日反应之后。
		line = festival_line
		key = "festival"
	else:
		line = Dialogue.pick(mini(int(t.count) + 1, 3), _dialogue_ctx(id, c, t, tags))
		key = "slot%d" % mini(int(t.count) + 1, 3)
	var text := _text(line)
	if text.is_empty():
		text = "（%s朝你点了点头。）" % name_of(id)
		key = "fallback"
	t.met = true
	if key != "birthday" and key != "festival": t.count = mini(int(t.count) + 1, 3)
	t.day = int(c.day)
	if line.has("id") and not str(line.id) in t.today: t.today.append(str(line.id))
	if key == "story_after": _state.stories.after.append(str(after.event_id))
	_state.day = int(c.day)
	var provisional := bool(line.get("provisional", false))
	return {"ok": true, "npc_id": id, "name": name_of(id), "text": text, "dialogue_key": key, "line_id": str(line.get("id", "")), "provisional": provisional,
		"content_status": "开发定·暂定" if provisional else "开发定（用户 2026-11-09 授权）"}


# ---------------------------------------------------------------- 礼物（开发定，用户 2026-11-09 授权；资料 tools/data/villager_gifts.py）
## 资料里的物品写中文名字，这里按当前物品表的名字换成编号（新物品表换进来前后都能用），找不到的跳过、由类别规则兜底。
## 定档顺序：个人点名 > 全村点名 > 个人类别 > 全村类别 > 一般；一件东西落在几个类别里时取件数最少（最具体）的那个。
const GIFT_TIERS = ["love", "like", "neutral", "dislike", "hate"]
static var _gift := {}


## 礼物规则：类别表 categories、全村通用 universal、数值和次数（config/villagers.json 的 gift_rules）。
static func gift_rules() -> Dictionary:
	return config().get("gift_rules", {})


## 一人的喜好原样（名字和类别）：{"love": [...], ..., "categories": {"love": [...], ...}}，没列的看全村通用、再没有是一般。
static func gifts(id: String) -> Dictionary:
	return person(id).get("gifts", {})


## 能当礼物的物品类别（新表 cls、旧表 category，按 gift_rules 的类别表）。
static func gift_classes() -> Array:
	var out := {}
	for cat in gift_rules().get("categories", {}):
		for cls in gift_rules().categories[cat].get("classes", []): out[str(cls)] = true
	var list := out.keys()
	list.sort()
	return list


static func _gift_index() -> Dictionary:
	if not _gift.is_empty(): return _gift
	var items: Dictionary = Economy.items()
	var classes := {}
	for cls in gift_classes(): classes[cls] = true
	var by_name := {}
	var names := {}
	var info := {}
	# 按名字归类的小类里点了名的也能送（2026-11-10：新装饰小件的类别 decor 不是礼物类别，靠名字归进“家居小件”）
	var listed := {}
	for cat in gift_rules().get("categories", {}):
		for n in gift_rules().categories[cat].get("names", []): listed[str(n)] = true
	var keys := items.keys()
	keys.sort()
	for id in keys:
		var meta: Dictionary = Economy.item_metadata(str(id))
		# 新物品表的物品按总表 cls 分类（宝石、调料、饲料等礼物类别要靠它），旧表留下的几样和菜谱按 category。
		var cls := str(meta.get("cls", ""))
		if cls in ["", "legacy", "recipe"]: cls = str(meta.get("category", items[id].get("category", items[id].get("cls", ""))))
		var label := str(items[id].get("name", meta.get("name", "")))
		names[str(id)] = label
		if label != "" and not by_name.has(label): by_name[label] = str(id)
		if not items[id].get("tool", false) and (classes.has(cls) or listed.has(label)): info[str(id)] = {"name": label, "class": cls}
	var members := {}
	var cats: Dictionary = gift_rules().get("categories", {})
	for cat in cats:
		var group := {}
		for id in info:
			if info[id]["class"] in cats[cat].get("classes", []) or info[id]["name"] in cats[cat].get("names", []): group[id] = true
		members[cat] = group
	_gift = {"by_name": by_name, "names": names, "info": info, "members": members, "maps": {}}
	var universal: Dictionary = gift_rules().get("universal", {})
	_gift["universal_named"] = _named(universal)
	var all := _by_category(universal)
	all.merge(_gift["universal_named"], true)
	_gift["universal"] = all
	return _gift


## 点名的那几样：{物品编号: 档}（名字在物品表里找不到的跳过）。
static func _named(spec: Dictionary) -> Dictionary:
	var out := {}
	for tier in GIFT_TIERS:
		for label in spec.get(tier, []):
			var item: String = _gift.by_name.get(str(label), "")
			if item != "" and not out.has(item): out[item] = tier
	return out


## 按类别给的：{物品编号: 档}，一件落在几个类别里取件数最少的（件数一样取排在前面的档）。
static func _by_category(spec: Dictionary) -> Dictionary:
	var best := {}
	var out := {}
	var cats: Dictionary = spec.get("categories", {})
	for i in GIFT_TIERS.size():
		for cat in cats.get(GIFT_TIERS[i], []):
			var group: Dictionary = _gift.members.get(str(cat), {})
			var score := group.size() * 10 + i
			for item in group:
				if not best.has(item) or score < int(best[item]):
					best[item] = score
					out[item] = GIFT_TIERS[i]
	return out


## 物品按名字找编号（找不到为 ""）。
static func item_by_name(label: String) -> String:
	return str(_gift_index().by_name.get(label, ""))


## 物品的名字（界面、信里用）。
static func item_name(item: String) -> String:
	return str(_gift_index().names.get(item, item))


## 这件东西能不能当礼物（类别在礼物类别表里，不是工具）。
static func giftable(item: String) -> bool:
	return _gift_index().info.has(item)


## 一个人自己的档位表（个人点名和个人类别；全村点名的东西不按个人类别改档）：{物品编号: 档}。
static func gift_map(id: String) -> Dictionary:
	var g := _gift_index()
	if g.maps.has(id): return g.maps[id]
	var spec := gifts(id)
	var out := {}
	var cats := _by_category(spec)
	for item in cats:
		if not g.universal_named.has(item): out[item] = cats[item]
	out.merge(_named(spec), true)
	g.maps[id] = out
	return out


## 全村通用的档位表：{物品编号: 档}。
static func universal_gifts() -> Dictionary:
	return _gift_index().universal


static func gift_tier(id: String, item: String) -> String:
	var mine := gift_map(id)
	if mine.has(item): return str(mine[item])
	return str(universal_gifts().get(item, "neutral"))


## 配偶早上偶尔留下的东西（物品编号；资料写名字，找不到的跳过；一样都找不到时从这人最爱、喜欢的东西里挑）。
static func spouse_gift_items(id: String) -> Array:
	var out := []
	for label in person(id).get("spouse_gifts", []):
		var item := item_by_name(str(label))
		if item != "" and not item in out: out.append(item)
	if out.is_empty() and person(id).has("spouse_gifts"):
		var mine := gift_map(id)
		for item in mine:
			if mine[item] in ["love", "like"]: out.append(item)
		out.sort()
	return out


## 今天是不是这人的生日（一年 112 天里的第几天）。
static func is_birthday(id: String, day: int) -> bool:
	return person(id).has("birthday") and (day - 1) % 112 + 1 == int(person(id).birthday)


static func birthday_text(id: String) -> String:
	var d := int(person(id).get("birthday", 0))
	if d < 1: return ""
	return "%s %d 日" % [["春", "夏", "秋", "冬"][(d - 1) / 28], (d - 1) % 28 + 1]


## 送礼的反应（2026-11-07 起按喜好挑句，生日那天另有一句）。
func dialogue(id: String, context: Variant, kind: String = "talk", item_id: String = "") -> Dictionary:
	var c := _ctx(context)
	if not c.ok: return c
	if not ids().has(id): return _error("unknown_npc")
	if kind != "gift": return register_talk(id, context)
	var t: Dictionary = _state.talks[id]
	var dctx := _dialogue_ctx(id, c, t)
	dctx.gift_tier = gift_tier(id, item_id)
	var line := Dialogue.gift_line(dctx)
	# 句子里的 {item} 换成送的这样东西的名字（2026-11-11 送礼反应补词：最爱、喜欢两档有点名的句子）。
	var text := _text(line).replace("{item}", item_name(item_id))
	if text.is_empty(): text = "谢谢你。"
	return {"ok": true, "npc_id": id, "name": name_of(id), "text": text, "dialogue_key": "gift_" + str(dctx.gift_tier), "tier": str(dctx.gift_tier), "birthday": bool(dctx.birthday), "item_id": item_id, "provisional": false, "content_status": "开发定（用户 2026-11-09 授权）"}


## 剧情后的话（2026-11-07，修订稿的“事后对白”“节日反应”）：演完以后的日子里，第一次说话先说事后对白（每段只说一次，先看的先说）；
## 过节那天说看过的剧情里对这个节日的反应（一天一次，取心级最高的一段）。
func _story_line(id: String, c: Dictionary, t: Dictionary) -> Dictionary:
	var seen: Dictionary = _state.stories.seen
	for heart in range(2, 21, 2):
		var eid := HeartEvents.id_for(id, heart)
		if seen.has(eid) and not eid in _state.stories.after and int(seen[eid].day) < int(c.day):
			return {"id": "after:" + eid, "text": HeartEvents.text(str(HeartEvents.event(eid).get("after", ""))), "key": "story_after", "event_id": eid}
	if str(c.festival) == "": return {}
	for heart in range(20, 0, -2):
		var eid := HeartEvents.id_for(id, heart)
		var said: String = str(HeartEvents.event(eid).get("reactions", {}).get(c.festival, ""))
		if seen.has(eid) and said != "":
			if ("react:" + eid) in t.today: return {}
			return {"id": "react:" + eid, "text": HeartEvents.text(said), "key": "story_festival", "event_id": eid}
	return {}


## 记下演完的一段剧情（会话核对过该演）：哪天看的、选了哪几个选项。
func see_story(event_id: String, day: int, choices: Array) -> Dictionary:
	if HeartEvents.event(event_id).is_empty() or _state.stories.seen.has(event_id): return _error("invalid_story")
	_state.stories.seen[event_id] = {"day": day, "choices": choices.duplicate()}
	return {"ok": true}


## 这人看过的剧情心级（从小到大），会话读档时和好感核心对账。
func seen_hearts(id: String) -> Array:
	var out := []
	for heart in range(2, 21, 2):
		if _state.stories.seen.has(HeartEvents.id_for(id, heart)): out.append(heart)
	return out


func story_choices(event_id: String) -> Array:
	return _state.stories.seen.get(event_id, {}).get("choices", [])


func advance(context: Variant) -> Dictionary:
	var c := _ctx(context)
	if not c.ok: return c
	if int(c.day) < int(_state.day): return _error("day_rewind")
	_state.day = int(c.day)
	return {"ok": true}


func snapshot() -> Dictionary:
	return _state.duplicate(true)


func restore(value: Variant, context: Variant) -> Dictionary:
	var c := _ctx(context)
	if not c.ok: return c
	# 版本 1 没有剧情记录（2026-11-07 起版本 2 加 stories：看过的剧情、说过的事后对白）。
	if not value is Dictionary or not value.has_all(["version", "day", "talks"]): return _error("invalid_village_save")
	if not Social.integer(value.version, 1, 2) or value.size() != 2 + int(value.version) or not Social.integer(value.day, 1, 1000000) or int(value.day) > int(c.day): return _error("invalid_village_save")
	var stories := {"seen": {}, "after": []}
	if int(value.version) == 2:
		var st: Variant = value.get("stories")
		if not st is Dictionary or st.size() != 2 or not st.get("seen") is Dictionary or not st.get("after") is Array: return _error("invalid_village_save")
		for eid in st.seen:
			var e: Variant = st.seen[eid]
			if HeartEvents.event(str(eid)).is_empty() or not e is Dictionary or e.size() != 2 or not Social.integer(e.get("day"), 1, int(value.day)): return _error("invalid_village_save")
			if not e.get("choices") is Array or e.choices.size() > 32 or e.choices.any(func(x): return not Social.integer(x, 0, 9)): return _error("invalid_village_save")
			stories.seen[str(eid)] = {"day": int(e.day), "choices": e.choices.map(func(x): return int(x))}
		for eid in st.after:
			if not stories.seen.has(str(eid)) or str(eid) in stories.after: return _error("invalid_village_save")
			stories.after.append(str(eid))
	if not value.talks is Dictionary or value.talks.size() != ids().size(): return _error("invalid_village_save")
	var talks := {}
	for id in ids():
		var t: Variant = value.talks.get(id)
		if not t is Dictionary or t.size() != 5 or not t.has_all(["met", "count", "day", "today", "recent"]): return _error("invalid_village_save")
		if not t.met is bool or not Social.integer(t.count, 0, 1000000000) or not Social.integer(t.day, 0, int(value.day)): return _error("invalid_village_save")
		if t.met != (int(t.day) > 0) or not t.today is Array or not t.recent is Array: return _error("invalid_village_save")
		if t.today.size() > 64 or t.today.any(func(x): return not x is String): return _error("invalid_village_save")
		if t.recent.size() > Dialogue.recent_days() or t.recent.any(func(r): return not r is Array or r.size() != 2 or not Social.integer(r[0], 1, int(value.day)) or not r[1] is Array or r[1].size() > 64 or r[1].any(func(x): return not x is String)): return _error("invalid_village_save")
		var copy: Dictionary = t.duplicate(true)
		copy.count = int(t.count)
		copy.day = int(t.day)
		copy.recent = t.recent.map(func(r): return [int(r[0]), r[1].map(func(x): return str(x))])
		talks[id] = copy
	_state = {"version": 2, "day": int(value.day), "talks": talks, "stories": stories}
	return {"ok": true}
