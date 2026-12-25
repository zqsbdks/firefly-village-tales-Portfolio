extends SceneTree
const Domain = preload("res://core/capture_sources.gd")
var failures := 0
var checks := 0
func check(value: bool, label: String):
	checks += 1
	if not value:
		failures += 1
		push_error(label)
func setup() -> Dictionary:
	var rules = Domain.defaults()
	var points = {}
	for source in Domain.SOURCES:
		rules[source].chance = 1.0
		rules[source].pool = [{"id": "test_bug", "kind": "insect", "weight": 1, "catch_chance": 1.0, "hours": [[1080, 1200]]}]
		points[source] = {"source": source, "map": "forest", "x": 1, "y": 2, "tree_distance": 1}
	rules.tree.summer_evening_chance = 1.0
	return {"rules": rules, "points": points}
func _init():
	var cfg = setup()
	var d = Domain.new()
	check(d.configure(123, cfg.rules, cfg.points).ok, "configure")
	check(d.begin_day(1, "summer", "rain").ok, "begin")
	var first = d.snapshot()
	check(d.begin_day(1, "summer", "rain").get("duplicate", false), "duplicate generation")
	check(d.snapshot() == first, "generation unchanged")
	check(not d.begin_day(1, "summer", "sun").ok, "same day weather cannot reroll")
	check(not d.interact("tree", 1100, "axe", 1).ok, "tree empty hands only")
	check(not d.interact("stone", 1100, "net", 1).ok, "stone empty hands only")
	check(not d.interact("tree", 500, "", 1).ok, "tree respects hours")
	var stone = d.interact("stone", 500, "", 1)
	check(stone.ok and stone.event.has("pending_id"), "stone ignores hours and pops")
	var saved = d.snapshot()
	var restored = Domain.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(saved))).ok, "JSON snapshot restore")
	var catch_a = d.catch_pending(stone.event.pending_id, 0, 5)
	var catch_b = restored.catch_pending(stone.event.pending_id, 0, 5)
	check(catch_a == catch_b and catch_a.event.result.id == "test_bug", "restored deterministic catch")
	check(not d.catch_pending(stone.event.pending_id, 0, 5).ok, "unique pending claim")
	check(not d.interact("stone", 500, "", 5).ok, "daily point limit")
	var tree = d.interact("tree", 1100, "", 6)
	check(tree.ok, "tree valid")
	var expired = d.catch_pending(tree.event.pending_id, 0, 11)
	check(expired.ok and expired.event.expired and expired.event.result.is_empty(), "five seconds exact expiry")
	check(d.interact("hoe", 500, "hoe", 12).event.result.kind == "insect", "hoe ignores hours direct capture")
	check(not d.interact("lamp", 1100, "net", 13).ok, "lamp before 19")
	var lamp1 = d.interact("lamp", 1500, "net", 13)
	var lamp2 = d.interact("lamp", 1500, "net", 13)
	check(lamp1.ok and lamp2.ok and lamp1.event.event_id != lamp2.event.event_id, "lamp two unique ignoring species hour")
	check(not d.interact("lamp", 1500, "net", 13).ok, "lamp only two")
	check(not d.interact("honey", 500, "", 13).ok, "honey absent")
	check(d.apply_honey("honey", 13).ok, "apply honey")
	check(not d.apply_honey("honey", 13).ok, "no double honey cost")
	check(not d.interact("honey", 500, "", 13).ok, "honey delayed")
	check(d.interact("puddle", 1100, "net", 14).ok, "rain puddle")
	check(d.interact("shallow", 1100, "", 14).event.stamina == 2, "shallow empty hands two stamina")
	check(d.interact("hollow", 1100, "", 14).ok, "hollow")
	check(d.interact("leaves", 1100, "", 14).ok, "leaves")
	check(d.interact("grass", 1100, "cut", 14).event.has("pending_id"), "grass pops")
	check(d.interact("net", 1100, "net", 14).ok, "roaming net")
	check(d.settle_day(1).ok and d.settle_day(1).get("duplicate", false), "idempotent day end")
	check(not d.interact("honey", 500, "", 14).ok, "settled blocks actions")
	check(d.begin_day(2, "autumn", "sun").ok, "next day")
	check(d.interact("puddle", 1100, "net", 15).ok, "puddle retained dry day")
	check(d.interact("honey", 500, "", 15).ok, "next day honey ignores hours")
	check(not d.interact("honey", 500, "", 15).ok, "honey single result")
	d.settle_day(2)
	d.begin_day(3, "autumn", "sun")
	check(not d.snapshot().active.has("puddle"), "puddle dries day two")
	var before = d.snapshot()
	for field in ["day", "clock", "rules", "points", "pending", "used", "wet", "events"]:
		var bad = before.duplicate(true)
		bad[field] = "corrupt"
		check(not d.restore(bad).ok and before == d.snapshot(), "bad save atomic: " + field)
	var bad = before.duplicate(true)
	bad.used.stone = 999
	check(not d.restore(bad).ok and before == d.snapshot(), "bad limit save atomic")
	check(not d.interact("unknown", 100, "", NAN).ok and before == d.snapshot(), "invalid action atomic")
	var invalid = setup()
	invalid.rules.net.pool[0].weight = NAN
	check(not d.configure(1, invalid.rules, invalid.points).ok and before == d.snapshot(), "invalid config atomic")
	var seasonal = setup()
	seasonal.rules.net.pool[0].seasons = ["winter"]
	seasonal.rules.stone.pool[0].weather = ["rain"]
	var f = Domain.new()
	f.configure(22, seasonal.rules, seasonal.points)
	f.begin_day(1, "summer", "storm")
	check(not f.interact("net", 1100, "net", 0).ok, "species season difference")
	check(f.interact("stone", 10, "", 0).ok, "storm inherits rain")
	check(Domain.roaming_density("fog") == 2 and Domain.roaming_density("hail") == .5, "weather density")
	check(not Domain.shallow_movement().swimming and Domain.shallow_movement().continuous_stamina == 0, "no swimming")
	check(not Domain.shallow_movement().walkable and Domain.shallow_movement().from_shore, "shallow water searched from the shore")
	var map_cfg = setup()
	map_cfg.rules.net.maps = ["other_map"]
	map_cfg.points.lamp.outdoor = false
	map_cfg.points.leaves.valid_terrain = false
	var g = Domain.new()
	g.configure(3, map_cfg.rules, map_cfg.points)
	g.begin_day(1, "summer", "rain")
	check(not g.interact("net", 1100, "net", 0).ok, "map filtering")
	check(not g.snapshot().active.has("lamp"), "no indoor lamps")
	check(not g.snapshot().active.has("leaves"), "illegal leaf terrain excluded")
	var empty_cfg = setup()
	empty_cfg.rules.hollow.pool = []
	var e = Domain.new()
	e.configure(7, empty_cfg.rules, empty_cfg.points)
	e.begin_day(1, "summer", "sun")
	var empty_before = e.snapshot()
	check(not e.interact("hollow", 1100, "", 0).ok and e.snapshot() == empty_before, "empty pool does not consume")
	var corrupted_pending = saved.duplicate(true)
	corrupted_pending.pending[stone.event.pending_id].entry = {"id": "forged"}
	check(not restored.restore(corrupted_pending).ok, "bad pending entry rejected")
	corrupted_pending = saved.duplicate(true)
	corrupted_pending.pending[stone.event.pending_id].expires = NAN
	check(not restored.restore(corrupted_pending).ok, "bad pending deadline rejected")
	var copy = d.snapshot()
	copy.rules.net.chance = .123
	check(d.snapshot() == before, "snapshot has no live aliases")
	var h = Domain.new()
	h.configure(123, cfg.rules, cfg.points)
	h.begin_day(1, "summer", "rain")
	check(h.interact("stone", 500, "", 1) == stone, "fixed seed identical result")
	# Independent 100-seed regression: numeric JSON representation must not
	# alter generated IDs, encounter/catch rolls, or future save validity.
	var replay_rules = Domain.defaults()
	replay_rules.stone.chance = 1.0
	replay_rules.stone.pool = [{"id": "bug", "kind": "insect", "weight": 1, "catch_chance": 0.2}]
	var replay_points = {"rock": {"map": "forest", "source": "stone", "x": 0, "y": 0}}
	for seed_number in range(100):
		var original = Domain.new()
		original.configure(seed_number, replay_rules, replay_points)
		original.begin_day(1, "spring", "sun")
		var loaded = Domain.new()
		check(loaded.restore(JSON.parse_string(JSON.stringify(original.snapshot()))).ok, "JSON initial seed %d" % seed_number)
		var a_event = original.interact("rock", 100, "", 0)
		var b_event = loaded.interact("rock", 100, "", 0)
		check(a_event == b_event, "identical event ID seed %d" % seed_number)
		var pending_loaded = Domain.new()
		check(pending_loaded.restore(JSON.parse_string(JSON.stringify(loaded.snapshot()))).ok, "pending JSON valid seed %d" % seed_number)
		var a_catch = original.catch_pending(a_event.event.pending_id, 0, 1)
		var b_catch = pending_loaded.catch_pending(b_event.event.pending_id, 0, 1)
		check(a_catch == b_catch, "identical random catch seed %d" % seed_number)
		var final_loaded = Domain.new()
		check(final_loaded.restore(JSON.parse_string(JSON.stringify(pending_loaded.snapshot()))).ok, "second JSON restore seed %d" % seed_number)
		check(not final_loaded.catch_pending(b_event.event.pending_id, 0, 1).ok, "no replay after load seed %d" % seed_number)
		check(final_loaded.snapshot() == original.snapshot(), "equivalent final state seed %d" % seed_number)
	var tampered = saved.duplicate(true)
	tampered.events["capture|" + stone.event.pending_id + "|catch"] = true
	check(not restored.restore(tampered).ok, "inconsistent catch receipt cannot reopen pending")
	tampered = saved.duplicate(true)
	tampered.pending[stone.event.pending_id].expires = tampered.clock + 500
	check(not restored.restore(tampered).ok, "pending deadline cannot exceed five seconds")
	tampered = saved.duplicate(true)
	tampered.used.stone = 0
	tampered.pending.clear()
	check(not restored.restore(tampered).ok, "used ledger cannot reset behind existing receipt")
	tampered = saved.duplicate(true)
	tampered.events["capture|1|stone|99"] = true
	check(not restored.restore(tampered).ok, "event index outside used ledger rejected")
	var after_end = Domain.new()
	check(after_end.restore(JSON.parse_string(JSON.stringify(d.snapshot()))).ok, "day state still loads")
	malformed_capture_regressions()
	print("CAPTURE_SOURCES checks=%s failures=%s" % [checks, failures])
	quit(1 if failures else 0)

func malformed_capture_regressions():
	var cfg = setup(); var d = Domain.new()
	check(d.configure(123, cfg.rules, cfg.points).ok and d.begin_day(1, "summer", "rain").ok, "variant capture setup")
	var original = d.snapshot()
	for value in [null, true, false, -1, 1.5, "bad", [], {}, NAN, INF]:
		for field in original:
			var bad = original.duplicate(true); bad[field] = value
			var result = d.restore(bad)
			check(result is Dictionary and result.has("ok"), "capture top-level variant structured " + field)
			if result.get("ok", false): check(d.restore(original).ok, "reset accepted capture variant")
			else: check(d.snapshot() == original, "capture top-level failure unchanged")
		for field in cfg.rules.stone:
			var bad = cfg.rules.duplicate(true); bad.stone[field] = value
			var fresh = Domain.new(); var result = fresh.configure(123, bad, cfg.points)
			check(result is Dictionary and result.has("ok"), "capture rule variant structured " + field)
			if not result.get("ok", false): check(fresh.snapshot().is_empty(), "capture config failure unchanged")
		for field in cfg.points.stone:
			var bad = cfg.points.duplicate(true); bad.stone[field] = value
			var fresh = Domain.new(); var result = fresh.configure(123, cfg.rules, bad)
			check(result is Dictionary and result.has("ok"), "capture point variant structured " + field)
			if not result.get("ok", false): check(fresh.snapshot().is_empty(), "capture point failure unchanged")
