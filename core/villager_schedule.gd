extends RefCounted
## 村民日程规则（2026-11-07，56 人，做法见 docs/gameplay/村民日程设计.md）：只按条件挑“这一刻该在哪个地点、做什么”，
## 不管坐标、走路、存档；地点和规则由 config/villagers.json 给（tools/data/build_villagers.py 生成）。旧的 core/npc_schedule.gd（最多 7 人）留着不动。
## 一条规则：{id, place, act, p（同一人里不重复，越大越优先）, from, to（分钟，0～1560；一天从 6:00 到次日 2:00）, if（条件）}。
## 条件（不写就是不限，几样都写要同时满足）：
##   work      true 上班日 / false 休息日（休息日 = 本人休息的星期几，或节日当天）
##   weekdays  星期几（0 周一 … 6 周日；游戏第 1 天是周一）
##   seasons   季节
##   weather   good 晴、fog 雾、wind 大风、bad 雨雪雷雹，也可直接写天气编号
##   rot       [k, n]：第 day 天 (day - 1) % n == k（外勤按日轮换）
##   repairs   [最少, 最多]：惊蛰宫修好了几处
##   repaired  这几处都修好了（修复编号 ruin_01…）
##   unlocked  这几张图都打通了（被倒木、落石、断桥挡住的图）
##   rel       和玩家的关系：single、dating、engaged、married
##   single    这几个人都还没和玩家交往（暧昧组两人的固定碰面：一方和玩家确认关系后就停）
##   flags     这几样玩法都开了（如 saturday_market：风物志天时篇完成、周六早市开市）
const SEASONS := ["spring", "summer", "autumn", "winter"]
const WEATHER := ["sun", "rain", "storm", "snow", "hail", "wind", "fog"]
const CLASSES := {"good": ["sun"], "fog": ["fog"], "wind": ["wind"], "bad": ["rain", "storm", "snow", "hail"]}
const RELATIONS := ["single", "dating", "engaged", "married"]
const DAY_START := 360
const DAY_END := 1560
const COND_KEYS := ["work", "weekdays", "seasons", "weather", "rot", "repairs", "repaired", "unlocked", "rel", "single", "flags"]

var _places: Dictionary = {}
var _people: Dictionary = {}


static func _int(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floor(float(v)) and v >= lo and v <= hi


static func _strings(v: Variant, allowed: Array = []) -> bool:
	if not v is Array: return false
	var seen := {}
	for x in v:
		if not x is String or x.is_empty() or seen.has(x) or (not allowed.is_empty() and not x in allowed): return false
		seen[x] = true
	return true


## 一条规则哪里不对（空字符串是没问题）。
static func rule_error(r: Variant, places: Dictionary) -> String:
	if not r is Dictionary: return "rule_not_object"
	for k in r:
		if not k in ["id", "place", "act", "p", "from", "to", "if"]: return "rule_unknown_key:" + str(k)
	if not r.get("id") is String or r.id.is_empty(): return "rule_id"
	if not places.has(r.get("place")): return "rule_place:" + str(r.get("place"))
	if not r.get("act") is String or r.act.is_empty(): return "rule_act"
	if not _int(r.get("p"), -100000, 100000): return "rule_priority"
	if not _int(r.get("from"), 0, DAY_END) or not _int(r.get("to"), 0, DAY_END) or int(r.from) >= int(r.to): return "rule_window"
	var q: Variant = r.get("if", {})
	if not q is Dictionary: return "rule_if"
	for k in q:
		if not k in COND_KEYS: return "rule_condition:" + str(k)
	if q.has("work") and not q.work is bool: return "rule_work"
	if q.has("weekdays"):
		if not q.weekdays is Array or q.weekdays.is_empty() or q.weekdays.any(func(d): return not _int(d, 0, 6)): return "rule_weekdays"
	if q.has("seasons") and not _strings(q.seasons, SEASONS): return "rule_seasons"
	if q.has("weather") and not _strings(q.weather, WEATHER + CLASSES.keys()): return "rule_weather"
	if q.has("rot"):
		if not q.rot is Array or q.rot.size() != 2 or not _int(q.rot[1], 2, 28) or not _int(q.rot[0], 0, int(q.rot[1]) - 1): return "rule_rot"
	if q.has("repairs"):
		if not q.repairs is Array or q.repairs.size() != 2 or not _int(q.repairs[0], 0, 99) or not _int(q.repairs[1], int(q.repairs[0]), 99): return "rule_repairs"
	if q.has("repaired") and not _strings(q.repaired): return "rule_repaired"
	if q.has("unlocked") and not _strings(q.unlocked): return "rule_unlocked"
	if q.has("rel") and not _strings(q.rel, RELATIONS): return "rule_rel"
	if q.has("single") and not _strings(q.single): return "rule_single"
	if q.has("flags") and not _strings(q.flags): return "rule_flags"
	return ""


## 设置：{places: {地点编号: …}, people: {人: {rest: [休息的星期几], rules: [规则]}}}。返回 {ok, error}。
func configure(config: Variant) -> Dictionary:
	if not config is Dictionary or not config.get("places") is Dictionary or not config.get("people") is Dictionary:
		return {"ok": false, "error": "invalid_schedule"}
	for id in config.people:
		var person: Variant = config.people[id]
		if not person is Dictionary or not person.get("rules") is Array or person.rules.is_empty(): return {"ok": false, "error": "person_rules:" + str(id)}
		if not person.get("rest") is Array or person.rest.any(func(d): return not _int(d, 0, 6)): return {"ok": false, "error": "person_rest:" + str(id)}
		var ids := {}
		var priorities := {}
		var covers_start := false
		for r in person.rules:
			var err := rule_error(r, config.places)
			if not err.is_empty(): return {"ok": false, "error": "%s:%s" % [id, err]}
			if ids.has(r.id) or priorities.has(int(r.p)): return {"ok": false, "error": "rule_duplicate:%s:%s" % [id, r.id]}
			ids[r.id] = true
			priorities[int(r.p)] = true
			if int(r.from) <= DAY_START and int(r.to) >= DAY_END and r.get("if", {}).is_empty(): covers_start = true
		# 每人要有一条全天、不带条件的底（一般是在家），保证任何时候都有去处。
		if not covers_start: return {"ok": false, "error": "person_no_default:" + str(id)}
	_places = config.places.duplicate(true)
	_people = config.people.duplicate(true)
	# JSON 读进来的数是小数，星期几统一成整数再比（2 和 2.0 在数组里查不到彼此）。
	for id in _people:
		_people[id].rest = _people[id].rest.map(func(d): return int(d))
	return {"ok": true}


func people() -> Array:
	return _people.keys()


## 这天对这个人算不算休息日（本人休息的星期几，或节日当天：ctx.holiday 为真）。
func rest_day(npc: String, ctx: Dictionary) -> bool:
	return ctx.get("holiday", false) == true or int(ctx.get("weekday", 0)) in _people[npc].rest


func _match(npc: String, q: Dictionary, ctx: Dictionary) -> bool:
	if q.has("work") and bool(q.work) == rest_day(npc, ctx): return false
	if q.has("weekdays") and not int(ctx.get("weekday", 0)) in q.weekdays.map(func(d): return int(d)): return false
	if q.has("seasons") and not str(ctx.get("season", "")) in q.seasons: return false
	if q.has("weather"):
		var w := str(ctx.get("weather", "sun"))
		var hit := false
		for x in q.weather:
			if x == w or (CLASSES.has(x) and w in CLASSES[x]): hit = true
		if not hit: return false
	if q.has("rot") and (int(ctx.get("day", 1)) - 1) % int(q.rot[1]) != int(q.rot[0]): return false
	if q.has("repairs"):
		var n := int(ctx.get("repairs", 0))
		if n < int(q.repairs[0]) or n > int(q.repairs[1]): return false
	if q.has("repaired"):
		var done: Array = ctx.get("repaired", [])
		for x in q.repaired:
			if not x in done: return false
	if q.has("unlocked"):
		var open: Array = ctx.get("unlocked", [])
		for x in q.unlocked:
			if not x in open: return false
	if q.has("rel") and not str(ctx.get("rel", {}).get(npc, "single")) in q.rel: return false
	if q.has("single"):
		for x in q.single:
			if str(ctx.get("rel", {}).get(x, "single")) != "single": return false
	if q.has("flags"):
		var on: Array = ctx.get("flags", [])
		for x in q.flags:
			if not x in on: return false
	return true


## 这一分钟该用哪条规则：{rule, place, act}；不认得这个人为空。
func resolve(npc: String, minute: int, ctx: Dictionary) -> Dictionary:
	if not _people.has(npc): return {}
	var best: Dictionary = {}
	for r in _people[npc].rules:
		if minute < int(r.from) or minute >= int(r.to): continue
		if not _match(npc, r.get("if", {}), ctx): continue
		if best.is_empty() or int(r.p) > int(best.p): best = r
	if best.is_empty(): return {}
	return {"rule": str(best.id), "place": str(best.place), "act": str(best.act)}


## 一天的安排：按时间排好的 [{at（分钟）, place, act, rule}]，相邻同一地点同一件事的合并。
func day_plan(npc: String, ctx: Dictionary) -> Array:
	if not _people.has(npc): return []
	var marks := {DAY_START: true}
	for r in _people[npc].rules:
		for m in [int(r.from), int(r.to)]:
			if m > DAY_START and m < DAY_END: marks[m] = true
	var times := marks.keys()
	times.sort()
	var out := []
	for m in times:
		var hit := resolve(npc, m, ctx)
		if hit.is_empty(): continue
		if not out.is_empty() and out[-1].place == hit.place and out[-1].act == hit.act: continue
		out.append({"at": m, "place": hit.place, "act": hit.act, "rule": hit.rule})
	return out
