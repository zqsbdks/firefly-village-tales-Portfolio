extends SceneTree
const Schedule = preload("res://core/npc_schedule.gd")
var checks: int = 0
var failures: int = 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)
func rule(id: String, priority: int, start: int, end: int, location: String) -> Dictionary:
	return {"id": id, "npc": "fixture_npc", "location": location, "activity": "fixture_activity_" + id,
		"priority": priority, "start": start, "end": end, "conditions": {"days": [], "weekdays": [],
		"seasons": [], "weather": [], "min_stars": 0, "max_stars": 15, "festivals": []}}
func fixture() -> Dictionary:
	var base = rule("base", 0, 0, 1440, "fixture_work")
	var night = rule("night", 10, 1320, 360, "fixture_home")
	var safe = rule("safe", 20, 0, 1440, "fixture_home")
	safe.conditions.weather = ["rain", "storm", "snow", "hail"]
	var festival = rule("festival", 30, 540, 1320, "fixture_square")
	festival.conditions.festivals = ["fixture_festival"]
	return {"npcs": {"fixture_npc": "fixture_home"}, "locations": ["fixture_home", "fixture_work", "fixture_square"],
		"rules": [base, night, safe, festival]}
func context() -> Dictionary:
	return {"day": 1, "minute": 600, "weekday": 0, "season": "spring", "weather": "sun", "stars": {"fixture_npc": 6}, "festival": ""}
func _initialize() -> void:
	var s = Schedule.new()
	var cfg = fixture()
	check(s.configure(cfg).ok, "fixture configured")
	cfg.npcs.clear()
	check(s.resolve("fixture_npc", context()).location_id == "fixture_work", "config copied")
	var c = context()
	var before = s.to_json()
	for minute in [0, 359, 1320, 1439]:
		c.minute = minute
		check(s.resolve("fixture_npc", c).rule_id == "night", "cross midnight")
		check(s.door("fixture_npc", c).locked, "lock window")
	for minute in [360, 1319]:
		c.minute = minute
		check(s.resolve("fixture_npc", c).rule_id == "base", "half-open boundaries")
		check(not s.door("fixture_npc", c).locked, "door open")
	for weather in Schedule.WEATHER:
		c = context()
		c.weather = weather
		check(s.resolve("fixture_npc", c).rule_id == ("safe" if weather in ["rain", "storm", "snow", "hail"] else "base"), "weather routing")
	c.festival = "fixture_festival"
	c.weather = "hail"
	check(s.resolve("fixture_npc", c).rule_id == "festival", "configured priority controls festival versus weather")
	c.minute = 539
	check(s.resolve("fixture_npc", c).rule_id == "safe", "festival before start")
	c.minute = 1320
	check(s.resolve("fixture_npc", c).rule_id == "safe", "festival end exclusive")
	check(s.to_json() == before, "resolve and door read only")
	var candidate = s.prepare(context())
	check(candidate.ok and candidate.events.size() == 1 and s.to_json() == before, "candidate pure")
	check(s.load_json(candidate.next_save_json).ok, "candidate accepted")
	check(s.prepare(context()).events.is_empty(), "repeat suppressed")
	c = context()
	c.weather = "rain"
	candidate = s.prepare(c)
	check(candidate.events.size() == 1, "context change produces new rule")
	s.load_json(candidate.next_save_json)
	check(s.prepare(context()).events.is_empty(), "context reversal never repeats rule")
	c.minute = 1320
	candidate = s.prepare(c, "fixture_npc")
	check(candidate.events.size() == 1 and candidate.events[0].kind == "knock_response", "six stars knock event ID no text")
	s.load_json(candidate.next_save_json)
	check(s.prepare(c, "fixture_npc").events.is_empty(), "knock once per day")
	c.stars.fixture_npc = 5
	check(not s.door("fixture_npc", c).can_knock, "five stars no knock")
	c.day = 2
	c.stars.fixture_npc = 6
	candidate = s.prepare(c, "fixture_npc")
	check(candidate.events.size() == 2, "new day resets bounded ledger")
	s.load_json(candidate.next_save_json)
	check(not s.prepare(context()).ok, "watermark refuses older day")
	var restored = Schedule.new()
	check(restored.load_json(s.to_json()).ok and restored.prepare(c, "fixture_npc").events.is_empty(), "JSON restores ledger and watermark")
	check(not restored.prepare(context()).ok, "restored watermark active")
	var filtered = fixture()
	filtered.rules[0].conditions = {"days": [3], "weekdays": [2], "seasons": ["winter"], "weather": ["sun"], "min_stars": 7, "max_stars": 9, "festivals": [""]}
	s.configure(filtered)
	c = context()
	check(not s.resolve("fixture_npc", c).matched, "no matching default")
	c.day = 3
	c.weekday = 2
	c.season = "winter"
	c.stars.fixture_npc = 8
	check(s.resolve("fixture_npc", c).matched, "all date weekday season affinity conditions")
	for field in ["day", "weekday", "season", "weather", "festival"]:
		var altered = c.duplicate(true)
		altered[field] = {"day": 4, "weekday": 1, "season": "spring", "weather": "fog", "festival": "other"}[field]
		check(not s.resolve("fixture_npc", altered).matched, "filter " + field)
	for stars in [6, 10]:
		c.stars.fixture_npc = stars
		check(not s.resolve("fixture_npc", c).matched, "affinity interval")
	for bad in [null, true, [], {"npcs": {}}]:
		before = s.to_json()
		check(not s.configure(bad).ok and s.to_json() == before, "invalid config atomic")
	for field in ["priority", "start", "end"]:
		for bad in [true, "1", 1.25, null]:
			var invalid = fixture()
			invalid.rules[0][field] = bad
			check(not s.configure(invalid).ok, "strict rule numeric " + field)
	var invalid = fixture()
	invalid.rules[1].priority = 0
	check(not s.configure(invalid).ok, "reject priority ambiguity")
	invalid = fixture()
	invalid.rules[0].conditions.extra = true
	check(not s.configure(invalid).ok, "unknown condition rejected")
	invalid = fixture()
	invalid.rules[0].location = "unregistered"
	check(not s.configure(invalid).ok, "unregistered location rejected")
	invalid = fixture()
	invalid.rules[1].id = "base"
	check(not s.configure(invalid).ok, "duplicate rule IDs rejected")
	invalid = fixture()
	for n in range(8): invalid.npcs["extra_" + str(n)] = "fixture_home"
	check(not s.configure(invalid).ok, "no expansion beyond seven")
	before = s.to_json()
	for field in ["day", "minute", "weekday"]:
		for bad in [true, "1", -1, 0.5]:
			var bad_context = context()
			bad_context[field] = bad
			check(not s.prepare(bad_context).ok, "invalid context " + field)
	check(s.to_json() == before, "invalid preparations do not mutate")
	for bad in [null, "null", "{}", "[]", "not json"]:
		check(not s.load_json(bad).ok and s.to_json() == before, "invalid load atomic")
	var saved: Dictionary = JSON.parse_string(before)
	for ledger in [["rule:missing"], ["rule:base", "rule:base"], [true]]:
		saved.day = 1
		saved.ledger = ledger
		check(not s.load_json(JSON.stringify(saved)).ok and s.to_json() == before, "invalid ledger rejected")
	var reordered = fixture()
	reordered.rules.reverse()
	var other = Schedule.new()
	other.configure(reordered)
	s.configure(fixture())
	check(s.resolve("fixture_npc", context()) == other.resolve("fixture_npc", context()), "order-independent priority")
	check(other.load_json(s.to_json()).ok and other.resolve("fixture_npc", context()) == s.resolve("fixture_npc", context()), "config JSON closure")
	var capacity = fixture()
	capacity.rules.clear()
	for i in range(256):
		capacity.rules.append(rule("capacity_" + str(i), i, i, i + 1, "fixture_home"))
	for i in range(6): capacity.npcs["extra_" + str(i)] = "fixture_home"
	check(s.configure(capacity).ok, "maximum valid rules and NPCs")
	c = context()
	for i in range(6): c.stars["extra_" + str(i)] = 6
	for i in range(256):
		c.minute = i
		candidate = s.prepare(c)
		check(candidate.ok and candidate.events.size() == 1 and s.load_json(candidate.next_save_json).ok, "capacity event")
	for npc in capacity.npcs:
		candidate = s.prepare(c, npc)
		check(candidate.events.size() == 1 and s.load_json(candidate.next_save_json).ok, "capacity knock")
	check(JSON.parse_string(s.to_json()).ledger.size() == Schedule.MAX_LEDGER, "exact ledger bound 263")
	check(other.load_json(s.to_json()).ok and other.prepare(c).events.is_empty(), "maximum ledger restore")
	c.day = 2
	candidate = s.prepare(c)
	check(JSON.parse_string(candidate.next_save_json).ledger.size() == 1, "next day compact ledger")
	capacity.rules.append(rule("overflow", 999, 300, 301, "fixture_home"))
	check(not s.configure(capacity).ok, "rule capacity overflow")
	print("NPC_SCHEDULE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
