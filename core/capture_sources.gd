class_name CaptureSources
extends RefCounted
## Pure rules aggregate; host atomically persists this aggregate and applies returned events.
const SOURCES = ["net", "stone", "tree", "hoe", "grass", "honey", "lamp", "puddle", "shallow", "hollow", "leaves"]
const SEASONS = ["spring", "summer", "autumn", "winter"]
const WEATHER = ["sun", "rain", "storm", "snow", "hail", "wind", "fog"]
const IGNORE_TIME = ["stone", "hoe", "honey", "lamp"]
var _s: Dictionary = {}

static func _canonical(value: Variant) -> Variant:
	if value is Dictionary:
		var out = {}
		for key in value: out[key] = _canonical(value[key])
		return out
	if value is Array:
		var out = []
		for item in value: out.append(_canonical(item))
		return out
	if value is float and is_finite(value) and absf(value) <= 1e15 and value == floor(value): return int(value)
	return value

static func defaults() -> Dictionary:
	var out = {}
	for source in SOURCES:
		out[source] = {"chance": 1.0, "limit": 1, "stamina": 0, "pool": [], "generation_chance": 1.0}
	for pair in [["stone", .5, 1], ["tree", .35, 2], ["hoe", .04, 0], ["grass", .15, 0], ["honey", .75, 0], ["puddle", .55, 1], ["shallow", 1.0, 2], ["net", 1.0, 1]]:
		out[pair[0]].chance = pair[1]
		out[pair[0]].stamina = pair[2]
	out.tree.summer_evening_chance = .6
	out.lamp.limit = 2
	out.lamp.stamina = 1
	return out

func _fail(code: String) -> Dictionary:
	return {"ok": false, "error": code}
func _number(v: Variant, low: float, high: float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and v >= low and v <= high
func _integer(v: Variant, low: int = 0) -> bool:
	return _number(v, low, 2147483647) and float(v) == floor(float(v))
func _id(v: Variant) -> bool:
	return v is String and not v.is_empty() and not "|" in v
func _conditions(v: Dictionary) -> bool:
	for pair in [["seasons", SEASONS], ["weather", WEATHER]]:
		if not v.get(pair[0], []) is Array: return false
		for x in v.get(pair[0], []):
			if not x in pair[1]: return false
	if not v.get("maps", []) is Array: return false
	for map_id in v.get("maps", []):
		if not _id(map_id): return false
	if not v.get("hours", []) is Array: return false
	for span in v.get("hours", []):
		if not span is Array or span.size() != 2 or not _integer(span[0]) or not _integer(span[1]) or span[0] >= span[1] or span[1] > 1560: return false
	return true
func _valid_setup(rules: Variant, points: Variant) -> bool:
	if not rules is Dictionary or rules.size() != SOURCES.size() or not points is Dictionary: return false
	for source in SOURCES:
		var r = rules.get(source)
		if not r is Dictionary or not _number(r.get("chance"), 0, 1) or not _number(r.get("generation_chance"), 0, 1) or not _integer(r.get("limit"), 1) or not _integer(r.get("stamina")) or not r.get("pool") is Array or not _conditions(r): return false
		if source == "tree" and not _number(r.get("summer_evening_chance"), 0, 1): return false
		for entry in r.pool:
			if not entry is Dictionary or not _id(entry.get("id")) or not entry.get("kind") in ["insect", "item"] or not _number(entry.get("weight"), .000001, 1000000) or not _conditions(entry): return false
			if entry.kind == "insect" and not _number(entry.get("catch_chance"), 0, 1): return false
	for key in points:
		var p = points[key]
		if not _id(key) or not p is Dictionary or not _id(p.get("map")) or not p.get("source") in SOURCES: return false
		if not _integer(p.get("x"), -1000000) or not _integer(p.get("y"), -1000000): return false
		if not p.get("outdoor", true) is bool or not p.get("valid_terrain", true) is bool: return false
		if p.source == "leaves" and (not _integer(p.get("tree_distance")) or p.tree_distance > 2): return false
	return true
func configure(seed_value: int, rules: Dictionary, points: Dictionary) -> Dictionary:
	if seed_value < 0 or seed_value > 2147483647 or not _valid_setup(rules, points): return _fail("invalid_setup")
	_s = {"version": 1, "seed": seed_value, "rules": rules.duplicate(true), "points": points.duplicate(true), "day": 0, "season": "spring", "weather": "sun", "clock": 0.0, "settled": false, "active": {}, "used": {}, "honey": {}, "wet": {}, "pending": {}, "events": {}}
	_s = _canonical(_s)
	return {"ok": true}
func _roll(key: String) -> float:
	var rng = RandomNumberGenerator.new()
	rng.seed = int((str(_s.seed) + "|" + key).hash())
	return rng.randf()
func begin_day(day: int, season: String, weather: String) -> Dictionary:
	if _s.is_empty(): return _fail("not_configured")
	if day == _s.day and season == _s.season and weather == _s.weather: return {"ok": true, "duplicate": true}
	if day != _s.day + 1 or not season in SEASONS or not weather in WEATHER or (_s.day > 0 and not _s.settled): return _fail("invalid_day")
	_s.day = day
	_s.season = season
	_s.weather = weather
	_s.settled = false
	_s.active.clear()
	_s.used.clear()
	_s.pending.clear()
	_s.events.clear()
	for id in _s.points:
		var p = _s.points[id]
		var source: String = p.source
		if not p.get("valid_terrain", true): continue
		if source in ["lamp", "puddle"] and not p.get("outdoor", true): continue
		if source == "puddle":
			if weather in ["rain", "storm"]: _s.wet[id] = day
			if day - _s.wet.get(id, -999) > 1: continue
		if _roll("generate|%s|%s" % [day, id]) < _s.rules[source].generation_chance: _s.active[id] = true
	return {"ok": true, "points": _s.active.keys()}
func _matches(rule: Dictionary, minute: int, source: String, map_id: String) -> bool:
	if not rule.get("maps", []).is_empty() and not map_id in rule.maps: return false
	if not rule.get("seasons", []).is_empty() and not _s.season in rule.seasons: return false
	var effective_weather: String = "rain" if _s.weather == "storm" else _s.weather
	if not rule.get("weather", []).is_empty() and not (_s.weather in rule.weather or effective_weather in rule.weather): return false
	if not source in IGNORE_TIME and not rule.get("hours", []).is_empty():
		for span in rule.hours:
			if minute >= span[0] and minute < span[1]: return true
		return false
	return true
func _ready(now: float) -> bool:
	return not _s.is_empty() and _s.day > 0 and not _s.settled and is_finite(now) and now >= _s.clock
func apply_honey(id: String, now: float) -> Dictionary:
	if not _ready(now) or not _s.points.has(id) or _s.points[id].source != "honey" or _s.honey.has(id): return _fail("invalid_honey")
	_s.clock = now
	_s.honey[id] = _s.day
	return _event("honey|%s|%s" % [_s.day, id], {"type": "apply_honey", "consume": {"honey": 1}, "stamina": 0})
func interact(id: String, minute: int, held_tool: String, now: float, net_level: int = 0, capture_bonus: float = 0.0) -> Dictionary:
	if net_level < 0 or net_level > 100: return _fail("invalid_net_level")
	if not _number(capture_bonus,0,1): return _fail("invalid_capture_bonus")
	if not _ready(now) or minute < 0 or minute >= 1560 or not _s.active.has(id): return _fail("invalid_interaction")
	var source: String = _s.points[id].source
	var r: Dictionary = _s.rules[source]
	var tools_allowed: Array = {"net": ["net"], "stone": [""], "tree": [""], "hoe": ["hoe"], "grass": ["cut"], "honey": [""], "lamp": ["net"], "puddle": ["net"], "shallow": ["", "net"], "hollow": [""], "leaves": [""]}[source]
	if not held_tool in tools_allowed: return _fail("wrong_tool")
	if source == "lamp" and minute < 1140: return _fail("lamp_not_night")
	if source == "honey" and (not _s.honey.has(id) or _s.honey[id] >= _s.day): return _fail("honey_not_ready")
	if not _matches(r, minute, source, _s.points[id].map): return _fail("conditions")
	var used: int = int(_s.used.get(id, 0))
	if used >= r.limit: return _fail("daily_limit")
	var candidates = []
	var weight := 0.0
	for entry in r.pool:
		if _matches(entry, minute, source, _s.points[id].map):
			candidates.append(entry)
			weight += entry.weight
	if candidates.is_empty(): return _fail("pool_unconfigured_or_unavailable")
	var key = "%s|%s|%s" % [_s.day, id, used]
	var chance: float = r.summer_evening_chance if source == "tree" and _s.season == "summer" and minute >= 1080 else r.chance
	var payload = {"type": "search", "point": id, "source": source, "stamina": r.stamina, "consume": {}, "result": {}}
	if _roll(key + "|encounter") < chance:
		var pick = _roll(key + "|species") * weight
		var selected: Dictionary = candidates.back()
		for entry in candidates:
			pick -= entry.weight
			if pick < 0:
				selected = entry
				break
		if source in ["stone", "tree", "grass"] and selected.kind == "insect":
			_s.pending[key] = {"point": id, "entry": selected.duplicate(true), "expires": now + 5.0, "done": false}
			payload.pending_id = key
			payload.expires = now + 5.0
		elif selected.kind == "insect" and source in ["net", "lamp"]:
			if _roll(key + "|catch") < minf(1, selected.catch_chance + net_level * .05 + capture_bonus + (.15 if source == "lamp" else 0)):
				payload.result = {"kind": "insect", "id": selected.id, "quantity": 1}
		else: payload.result = {"kind": selected.kind, "id": selected.id, "quantity": 1}
	_s.clock = now
	_s.used[id] = used + 1
	if source == "honey": _s.honey.erase(id)
	return _event(key, payload)
func catch_pending(id: String, net_level: int, now: float) -> Dictionary:
	if not _ready(now) or net_level < 0 or net_level > 100 or not _s.pending.has(id): return _fail("invalid_pending")
	var pending: Dictionary = _s.pending[id]
	if pending.done: return _fail("already_resolved")
	pending.done = true
	_s.clock = now
	var result = {}
	if now < pending.expires and _roll(id + "|catch") < minf(1, pending.entry.catch_chance + .2 + net_level * .05):
		result = {"kind": "insect", "id": pending.entry.id, "quantity": 1}
	return _event(id + "|catch", {"type": "catch", "stamina": 1, "consume": {}, "result": result, "expired": now >= pending.expires})
func _event(id: String, payload: Dictionary) -> Dictionary:
	payload.event_id = "capture|" + id
	_s.events[payload.event_id] = true
	return {"ok": true, "event": payload}
func settle_day(day: int) -> Dictionary:
	if _s.is_empty() or day != _s.day or day < 1: return _fail("invalid_day")
	if _s.settled: return {"ok": true, "duplicate": true, "events": []}
	_s.settled = true
	_s.pending.clear()
	return {"ok": true, "events": []}
func snapshot() -> Dictionary:
	return _canonical(_s)
## 只读看当前状态，不复制、不规整（调用方不能改；数值可能是整数或带 .0 的浮点数。2026-11-14 卡顿修复，界面投影用）。
func peek() -> Dictionary:
	return _s
func restore(data: Dictionary) -> Dictionary:
	if not _valid_save(data): return _fail("invalid_save")
	var candidate = _canonical(data)
	# JSON numbers decode as floats. Canonicalize every identity/clock-counter
	# component before using it in deterministic seed strings or event IDs.
	for key in ["version", "seed", "day"]: candidate[key] = int(candidate[key])
	for key in ["used", "honey", "wet"]:
		for id in candidate[key]: candidate[key][id] = int(candidate[key][id])
	_s = candidate
	return {"ok": true}
func _valid_save(d: Dictionary) -> bool:
	var fields = ["version", "seed", "rules", "points", "day", "season", "weather", "clock", "settled", "active", "used", "honey", "wet", "pending", "events"]
	if d.size() != fields.size(): return false
	for field in fields:
		if not d.has(field): return false
	if not _integer(d.get("version"), 1) or d.version != 1 or not _valid_setup(d.get("rules"), d.get("points")): return false
	for key in ["seed", "day"]:
		if not _integer(d.get(key)): return false
	if not d.get("season") in SEASONS or not d.get("weather") in WEATHER or not _number(d.get("clock"), 0, 1e15) or not d.get("settled") is bool: return false
	for key in ["active", "used", "honey", "wet", "pending", "events"]:
		if not d.get(key) is Dictionary: return false
	for key in ["active", "used", "honey", "wet"]:
		for id in d[key]:
			if not d.points.has(id): return false
			var v = d[key][id]
			if key == "active":
				if not v is bool or not v: return false
			elif not _integer(v): return false
			if key == "used" and (v > d.rules[d.points[id].source].limit or not d.active.has(id)): return false
			if key in ["honey", "wet"] and (v < 1 or v > d.day or d.points[id].source != ("honey" if key == "honey" else "puddle")): return false
	if d.day == 0 and (not d.active.is_empty() or not d.used.is_empty() or not d.honey.is_empty() or not d.wet.is_empty() or not d.events.is_empty() or not d.pending.is_empty() or d.settled): return false
	for id in d.pending:
		var p = d.pending[id]
		if not id is String or not p is Dictionary or not d.points.has(p.get("point")) or not p.get("done") is bool or not _number(p.get("expires"), 0, 1e15): return false
		var source = d.points[p.point].source
		if not source in ["stone", "tree", "grass"] or not p.get("entry") in d.rules[source].pool or p.entry.kind != "insect": return false
		if not d.events.has("capture|" + id) or not d.used.has(p.point): return false
		if p.done != d.events.has("capture|" + id + "|catch"): return false
		if p.expires > d.clock + 5.0: return false
		var pieces = id.split("|")
		if pieces.size() != 3 or pieces[0] != str(int(d.day)) or pieces[1] != p.point or not pieces[2].is_valid_int() or int(pieces[2]) < 0 or int(pieces[2]) >= d.used[p.point]: return false
	if d.settled and not d.pending.is_empty(): return false
	var search_counts = {}
	for id in d.events:
		if not id is String or not id.begins_with("capture|") or not d.events[id] is bool or not d.events[id]: return false
		var parts = id.split("|")
		if parts.size() == 4 and parts[1] == "honey":
			if parts[2] != str(int(d.day)) or not d.points.has(parts[3]) or d.points[parts[3]].source != "honey": return false
		elif parts.size() in [4, 5]:
			if parts[1] != str(int(d.day)) or not d.points.has(parts[2]) or not d.used.has(parts[2]): return false
			if not parts[3].is_valid_int() or parts[3] != str(int(parts[3])) or int(parts[3]) < 0 or int(parts[3]) >= d.used[parts[2]]: return false
			if parts.size() == 5:
				var pending_id = "%s|%s|%s" % [parts[1], parts[2], parts[3]]
				# End-of-day drops pending records, but preserves receipts until
				# begin_day resets the whole daily ledger.
				if parts[4] != "catch" or (not d.settled and (not d.pending.has(pending_id) or not d.pending[pending_id].done)): return false
			else: search_counts[parts[2]] = search_counts.get(parts[2], 0) + 1
		else: return false
	for id in d.used:
		if search_counts.get(id, 0) != d.used[id]: return false
	return true

## Host uses this to size stable roaming templates; never applies it to other sources.
static func roaming_density(weather: String) -> float:
	return 0.5 if weather in ["rain", "storm", "snow", "hail"] else 2.0 if weather == "fog" else 1.0

## 浅水寻找怎么走：用户 2026-11-09 改成浅水不能走（原件“浅水可以走、速度 ×0.8”作废），站在岸上对着相邻的浅水格查看（互动键）。
static func shallow_movement() -> Dictionary:
	return {"walkable": false, "from_shore": true, "speed_multiplier": 1.0, "continuous_stamina": 0, "deep_water_walkable": false, "swimming": false}
