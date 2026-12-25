extends SceneTree
const Progression = preload("res://core/progression_domain.gd")
const Insect = preload("res://core/insect_domain.gd")
const Arena = preload("res://core/battle_arena.gd")
var checks = 0
var failures = 0
const VALUES = [null, true, 7, 7.5, "wrong", [], {}]
func fixture() -> Dictionary:
	# Mechanics-only task/talent/template fixture. NOT final narrative or balance.
	var cfg = {"items": ["wood", "stone", "fiber", "quartz", "amber", "limestone", "moonstone"], "facts": ["trial_depth", "chronicle_complete", "at_altar", "test_victories"], "skills": {}, "catalog": {"test_fish": "fish", "test_bug": "insect"}, "quests": {}, "regions": [], "hidden": {"chronicle_complete": 1, "at_altar": 1}, "templates": {"quiet": "测试平淡模板", "test_a": "测试事件模板A", "test_b": "测试事件模板B"}}
	for id in Progression.SKILLS:
		cfg.skills[id] = {"thresholds": [100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200, 4000], "talents": {"5": ["test_a", "test_b"], "10": ["test_c", "test_d"]}}
	cfg.quests.test_order = {"kind": "seasonal", "days": 27, "needs": {"wood": 5}, "conditions": {}, "reward": {"money": 10, "items": {"stone": 1}}}
	cfg.quests.test_commission = {"kind": "commission", "days": 2, "needs": {}, "conditions": {"test_victories": 2}, "reward": {"money": 3}}
	cfg.quests.test_daily = {"kind": "daily", "days": 0, "needs": {}, "conditions": {}, "reward": {"money": 2}}
	# All ELEVEN source shrine costs/gates, with explicit fixture item-ID mapping.
	var gates = [0, 0, 0, 10, 0, 20, 0, 30, 0, 0, 50]
	for i in 11:
		var needs = {"wood": 20 + i * 8, "stone": 15 + i * 5, "fiber": 5 + i * 2}
		if i == 2: needs.quartz = 3
		if i == 3: needs.amber = 2
		if i == 4 or i == 6: needs.limestone = 10
		if i == 7: needs.moonstone = 1
		if i == 10:
			needs.amber = 5
			needs.moonstone = 2
		cfg.regions.append({"id": "ruin_%02d" % (i + 1), "requires": [] if i == 0 else ["ruin_%02d" % i], "cost": {"money": 100 + i * 150, "items": needs}, "trial_depth": gates[i]})
	return JSON.parse_string(JSON.stringify(cfg))
func actor(id: String) -> Dictionary:
	return {"id": id, "element": "甲", "stats": {"血量": 100.0, "攻击": 30.0, "防御": 20.0, "速度": 10.0, "敏捷": 20.0, "耐久": 30.0}, "affection": 0, "passive": "none", "skills": []}
func options() -> Dictionary:
	return {"radius": 10.0, "melee_range": 1.0, "move_scale": 0.1, "turn_scale": 0.1, "left_position": [-0.4,0.0], "right_position": [0.4,0.0], "left_heading": 0.0, "right_heading": PI}
func report(label: String, result: Variant, before: Dictionary, after: Dictionary):
	checks += 1
	if not result is Dictionary or result.get("ok", true) != false or not result.get("error") is String or before != after:
		failures += 1
		printerr("FAIL ", label, " result=", result, " unchanged=", before == after)
func _initialize():
	# A species attribute range must be [min, max] whole numbers; any other value is refused unchanged.
	for value in VALUES:
		var r = {}
		for attr in Insect.ATTRS: r[attr] = value
		var insect = Insect.new({"species_data":{"甲":{"range":r}}})
		var before = insect.snapshot()
		report("species_range", insect.advance_day(1), before, insect.snapshot())
	for value in VALUES:
		var arena = Arena.new()
		var left = actor("a"); left.skills = [{"id":"heal","kind":"heal","amount":1}]
		var opts = options(); opts.healing_resolution = value
		var before = arena.snapshot()
		report("healing_resolution", arena.configure(left, actor("b"), opts), before, arena.snapshot())
	for field in ["version", "config_hash"]:
		for value in VALUES:
			var p = Progression.new()
			assert(p.configure(fixture()).ok)
			var before = p.snapshot(); var bad = p.snapshot(); bad[field] = value
			report(field, p.load_snapshot(bad), before, p.snapshot())
	var good = {}
	for attr in Insect.ATTRS: good[attr] = [1, 2]
	var baseline = Insect.new({"species_data":{"甲":{"range":good}}})
	assert(baseline.advance_day(1).ok)
	var arena = Arena.new(); var left = actor("a"); left.skills = [{"id":"heal","kind":"heal","amount":1}]
	var opts = options(); opts["healing_resolution"] = "net"
	assert(arena.configure(left, actor("b"), opts).ok)
	var p = Progression.new(); assert(p.configure(fixture()).ok)
	assert(p.load_json(p.save_json()).ok)
	print("VARIANT BOUNDARIES ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
