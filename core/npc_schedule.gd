extends RefCounted
## Rule-only NPC scheduling. No actor, coordinates, dialogue, pathfinding or visits.
const WEATHER = ["sun", "rain", "storm", "snow", "hail", "wind", "fog"]
const SEASONS = ["spring", "summer", "autumn", "winter"]
const MAX_DAY = 1000000
const MAX_RULES = 256
const MAX_LEDGER = 263 # 256 rule events + 7 knock events; current day only.
var _config: Dictionary = {"npcs": {}, "locations": [], "rules": []}
var _day: int = 0
var _ledger: Array = []

static func _keys(v: Variant, keys: Array) -> bool:
	return v is Dictionary and v.size() == keys.size() and keys.all(func(k): return v.has(k))

static func _int(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floor(float(v)) and v >= lo and v <= hi

static func _id(v: Variant) -> bool:
	if not v is String or v.is_empty() or v.length() > 80: return false
	for c in v:
		if not "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-".contains(c): return false
	return true

static func _list(v: Variant, allowed: Array) -> bool:
	if not v is Array: return false
	var seen: Array = []
	for x in v:
		if not allowed.has(x) or seen.has(x): return false
		seen.append(x)
	return true

static func _valid_config(c: Variant) -> bool:
	if not _keys(c, ["npcs", "locations", "rules"]): return false
	if not c.npcs is Dictionary or c.npcs.size() > 7 or not c.locations is Array or c.locations.size() > 256: return false
	var locations: Array = []
	for loc in c.locations:
		if not _id(loc) or locations.has(loc): return false
		locations.append(loc)
	for npc in c.npcs:
		if not _id(npc) or not c.npcs[npc] is String or not locations.has(c.npcs[npc]): return false
	if not c.rules is Array or c.rules.size() > MAX_RULES: return false
	var ids: Array = []
	var priorities: Array = []
	for r in c.rules:
		if not _keys(r, ["id", "npc", "location", "activity", "priority", "start", "end", "conditions"]): return false
		if not _id(r.id) or ids.has(r.id) or not _id(r.npc) or not c.npcs.has(r.npc): return false
		if not _id(r.activity) or not r.location is String or not locations.has(r.location): return false
		if not _int(r.priority, -100000, 100000) or not _int(r.start, 0, 1439) or not _int(r.end, 0, 1440): return false
		if r.start == r.end: return false
		var priority_key = r.npc + ":" + str(int(r.priority))
		if priorities.has(priority_key): return false # Reject all same-NPC ties, even disjoint windows.
		priorities.append(priority_key)
		ids.append(r.id)
		var q = r.conditions
		if not _keys(q, ["days", "weekdays", "seasons", "weather", "min_stars", "max_stars", "festivals"]): return false
		if not q.days is Array or q.days.size() > 112: return false
		var days: Array = []
		for d in q.days:
			if not _int(d, 1, MAX_DAY) or days.has(d): return false
			days.append(d)
		if not _list(q.weekdays, [0,1,2,3,4,5,6]) or not _list(q.seasons, SEASONS) or not _list(q.weather, WEATHER): return false
		if not _int(q.min_stars, 0, 15) or not _int(q.max_stars, 0, 15) or q.min_stars > q.max_stars: return false
		if not q.festivals is Array or q.festivals.size() > 32: return false
		var festivals: Array = []
		for f in q.festivals:
			if (f != "" and not _id(f)) or festivals.has(f): return false
			festivals.append(f)
	return true

func configure(config: Variant) -> Dictionary:
	if not _valid_config(config): return {"ok": false, "error": "invalid_config"}
	_config = config.duplicate(true)
	_day = 0
	_ledger = []
	return {"ok": true}

func _context(c: Variant) -> bool:
	if not _keys(c, ["day", "minute", "weekday", "season", "weather", "stars", "festival"]): return false
	if not _int(c.day, 1, MAX_DAY) or not _int(c.minute, 0, 1439) or not _int(c.weekday, 0, 6): return false
	if not c.season is String or not SEASONS.has(c.season) or not c.weather is String or not WEATHER.has(c.weather): return false
	if not c.festival is String or (c.festival != "" and not _id(c.festival)): return false
	if not c.stars is Dictionary or c.stars.size() != _config.npcs.size(): return false
	for npc in _config.npcs:
		if not c.stars.has(npc) or not _int(c.stars[npc], 0, 15): return false
	return true

static func _accept(options: Array, value: Variant) -> bool:
	return options.is_empty() or options.has(value)

func resolve(npc: Variant, context: Variant) -> Dictionary:
	if not npc is String or not _config.npcs.has(npc) or not _context(context): return {"ok": false, "error": "invalid_context"}
	var winner: Dictionary = {}
	for r in _config.rules:
		if r.npc != npc: continue
		var m: int = int(context.minute)
		var in_window: bool = (m >= r.start and m < r.end) if r.start < r.end else (m >= r.start or m < r.end)
		if not in_window: continue
		var q: Dictionary = r.conditions
		if not _accept(q.days, context.day) or not _accept(q.weekdays, context.weekday) or not _accept(q.seasons, context.season): continue
		if not _accept(q.weather, context.weather) or not _accept(q.festivals, context.festival): continue
		if context.stars[npc] < q.min_stars or context.stars[npc] > q.max_stars: continue
		if winner.is_empty() or r.priority > winner.priority: winner = r
	if winner.is_empty(): return {"ok": true, "matched": false}
	return {"ok": true, "matched": true, "npc_id": npc, "rule_id": winner.id,
		"location_id": winner.location, "activity_id": winner.activity}

func door(npc: Variant, context: Variant) -> Dictionary:
	if not npc is String or not _config.npcs.has(npc) or not _context(context): return {"ok": false, "error": "invalid_context"}
	var locked: bool = context.minute >= 1320 or context.minute < 360
	return {"ok": true, "locked": locked, "can_knock": locked and context.stars[npc] >= 6, "location_id": _config.npcs[npc]}

## Candidate is not committed. Host must atomically persist next_save_json with events.
func prepare(context: Variant, knock_npc: Variant = "") -> Dictionary:
	if not _context(context) or not knock_npc is String or (knock_npc != "" and not _config.npcs.has(knock_npc)):
		return {"ok": false, "error": "invalid_context"}
	if context.day < _day: return {"ok": false, "error": "date_regression"}
	var ledger: Array = _ledger.duplicate() if context.day == _day else []
	var events: Array = []
	var npcs: Array = _config.npcs.keys()
	npcs.sort()
	for npc in npcs:
		var result: Dictionary = resolve(npc, context)
		if not result.matched: continue
		var key: String = "rule:" + result.rule_id
		if ledger.has(key): continue
		ledger.append(key)
		events.append({"event_id": "schedule:" + str(int(context.day)) + ":" + result.rule_id,
			"kind": "schedule_target", "npc_id": npc, "location_id": result.location_id, "activity_id": result.activity_id})
	if knock_npc != "" and door(knock_npc, context).can_knock:
		var key: String = "knock:" + knock_npc
		if not ledger.has(key):
			ledger.append(key)
			events.append({"event_id": "knock:" + str(int(context.day)) + ":" + knock_npc,
				"kind": "knock_response", "npc_id": knock_npc})
	ledger.sort()
	return {"ok": true, "events": events, "next_save_json": JSON.stringify({"version": 1, "config": _config, "day": int(context.day), "ledger": ledger})}

func to_json() -> String:
	return JSON.stringify({"version": 1, "config": _config, "day": _day, "ledger": _ledger})

func load_json(raw: Variant) -> Dictionary:
	if not raw is String or raw.length() > 2000000: return {"ok": false, "error": "invalid_save"}
	var parser = JSON.new()
	if parser.parse(raw) != OK: return {"ok": false, "error": "invalid_save"}
	var s: Variant = parser.data
	if not _keys(s, ["version", "config", "day", "ledger"]): return {"ok": false, "error": "invalid_save"}
	if not _int(s.version, 1, 1) or not _valid_config(s.config) or not _int(s.day, 0, MAX_DAY): return {"ok": false, "error": "invalid_save"}
	if not s.ledger is Array or s.ledger.size() > MAX_LEDGER or (s.day == 0 and not s.ledger.is_empty()): return {"ok": false, "error": "invalid_save"}
	var allowed: Array = []
	for r in s.config.rules: allowed.append("rule:" + r.id)
	for npc in s.config.npcs: allowed.append("knock:" + npc)
	if not _list(s.ledger, allowed): return {"ok": false, "error": "invalid_save"}
	_config = s.config.duplicate(true)
	_day = int(s.day)
	_ledger = s.ledger.duplicate()
	_ledger.sort()
	return {"ok": true}
