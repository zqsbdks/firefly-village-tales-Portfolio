extends SceneTree
const Progression = preload("res://core/progression_domain.gd")
const Ledger = preload("res://core/inventory_ledger.gd")
var checks = 0
var failures = 0
func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)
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
func event(id: String, action: String, data: Dictionary = {}, day: int = 1) -> Dictionary:
	var e = {"event_id": id, "action": action, "day": day}
	e.merge(data)
	return e
func apply(p: RefCounted, e: Dictionary, facts: Dictionary = {}) -> Dictionary:
	var result = p.plan(e, facts)
	if result.ok and not result.replayed:
		check(p.load_snapshot(result.candidate).ok, "candidate loads " + e.event_id)
		check(p.load_json(p.save_json()).ok, "JSON closure " + e.event_id)
	return result
func _initialize() -> void:
	var cfg = fixture()
	var p = Progression.new()
	var configured = p.configure(cfg)
	check(configured.ok, "configure " + str(configured))
	if not configured.ok:
		quit(1)
		return
	cfg.skills.farming.thresholds[0] = 1
	check(not p.configure(fixture()).ok, "config immutable")
	var initial = p.snapshot()
	for bad in [null, true, 1, 1.5, [], {}]:
		var invalid = event("invalid_restore_type", "restore", {"id": bad})
		check(not p.plan(invalid, {"trial_depth": 100}).get("ok", false), "restore id type rejected")
		check(p.snapshot() == initial, "bad restore id does not mutate")
		invalid = event("invalid_talent_type", "talent", {"skill": "farming", "tier": bad, "choice": "test_a"})
		check(not p.plan(invalid).get("ok", false), "talent tier type rejected")
	var xp = event("xp", "xp", {"skill": "farming", "amount": 1000})
	check(p.plan(xp).ok and p.snapshot() == initial, "planning pure")
	check(apply(p, xp).ok and p.level("farming") == 5, "XP level five")
	check(p.plan(xp).replayed, "stable event replay")
	xp.amount = 1001
	check(not p.plan(xp).ok, "event ID payload conflict")
	check(apply(p, event("talent", "talent", {"skill": "farming", "tier": "5", "choice": "test_a"})).ok, "choose five talent")
	check(not p.plan(event("talent_again", "talent", {"skill": "farming", "tier": "5", "choice": "test_b"})).ok, "irreversible talent")
	check(not p.plan(event("early_ten", "talent", {"skill": "farming", "tier": "10", "choice": "test_c"})).ok, "ten locked")
	check(apply(p, event("max_xp", "xp", {"skill": "farming", "amount": 1000000000})).ok and p.level("farming") == 10, "XP cap")
	check(apply(p, event("ten", "talent", {"skill": "farming", "tier": "10", "choice": "test_c"})).ok, "ten talent")
	for pair in [["fish1", 10], ["fish2", 8], ["fish3", 12]]:
		check(apply(p, event(pair[0], "catalog", {"id": "test_fish", "size": pair[1]})).ok, "catalog")
	check(p.view().catalog.test_fish == {"count": 3, "best": 12, "records": 2}, "records not smaller catches")
	check(not p.plan(event("tiny", "catalog", {"id": "test_fish", "size": 0.00000000001})).ok, "noninteger JSON precision rejected")
	check(not p.plan(event("badfacts", "day"), {"arbitrary_client_flag": 1}).ok, "unregistered facts")
	for i in 3: check(apply(p, event("accept%d" % i, "accept", {"id": "test_commission", "instance": "c%d" % i})).ok, "accept commission")
	check(not p.plan(event("fourth", "accept", {"id": "test_commission", "instance": "c3"})).ok, "three active cap")
	check(not p.plan(event("no_fact", "claim", {"instance": "c0"})).ok, "host facts needed")
	check(apply(p, event("claim_c", "claim", {"instance": "c0"}), {"test_victories": 2}).ok, "trusted fact completion")
	check(not p.plan(event("double_claim", "claim", {"instance": "c0"})).ok, "single reward")
	check(not p.plan(event("expired", "claim", {"instance": "c1"}, 4), {"test_victories": 2}).ok, "deadline inclusive expired day4")
	check(apply(p, event("diary1", "diary", {"id": "skill", "category": "skill", "score": 20, "template": "test_a"})).ok, "diary add")
	check(apply(p, event("diary2", "diary", {"id": "skill", "category": "skill", "score": 30, "template": "test_b"})).ok, "diary highest")
	check(apply(p, event("diary3", "diary", {"id": "other_skill", "category": "skill", "score": 25, "template": "test_a"})).ok, "same category")
	check(apply(p, event("diary4", "diary", {"id": "fish", "category": "fish", "score": 10, "template": "test_a"})).ok, "second category")
	check(apply(p, event("close", "close_diary")).ok, "close")
	check(p.view().pages["1"].size() == 2 and p.view().pages["1"][0].template == "test_b" and p.view().pages["1"][1].id == "fish", "sorted unique category highest")
	check(not p.plan(event("close2", "close_diary")).ok, "one page per day")
	check(apply(p, event("roll", "daily_roll", {"id": "test_daily"}, 2)).ok, "daily activation")
	check(not p.plan(event("reroll", "daily_roll", {"id": ""}, 2)).ok, "daily no reroll")
	check(apply(p, event("daily_claim", "claim", {"instance": "daily:2"}, 2)).ok, "daily claim")
	check(not p.plan(event("back", "day", {}, 1)).ok, "date rollback")
	check(p.plan(event("xp", "xp", {"skill": "farming", "amount": 1000})).replayed, "old exact retry allowed")
	check(apply(p, event("empty_roll", "daily_roll", {"id": ""}, 3)).ok, "no event roll persisted")
	check(apply(p, event("quiet", "close_diary", {}, 3)).ok and p.view().pages["3"][0].template == "quiet", "quiet template caller provided")
	var restored = Progression.new()
	check(restored.configure(fixture()).ok and restored.load_json(p.save_json()).ok and restored.view() == p.view(), "saved progress rebuild")
	var corrupt = p.snapshot()
	corrupt.journal[0].event.amount = -1
	check(not restored.load_snapshot(corrupt).ok, "invalid historical event rejected")
	check(not restored.load_snapshot(initial).ok, "live snapshot rollback")
	check(not restored.plan(event("overflow", "day", {}, 1000001)).ok, "day upper bound")
	var wrong = fixture()
	wrong.regions.resize(3)
	check(not Progression.new().configure(wrong).ok, "not three-region placeholder")
	wrong = fixture()
	wrong.skills.farming.thresholds[1] = 100
	check(not Progression.new().configure(wrong).ok, "threshold strict")
	# Actual shared-ledger atomic payment/reward and reload checks.
	var ledger = Ledger.new()
	var defs = {}
	for id in fixture().items: defs[id] = {"stack_max": 9999}
	check(ledger.configure(defs, {"money": 50000, "capacity": 30}).ok, "ledger")
	var domain = Progression.new()
	check(domain.configure(fixture()).ok, "domain")
	check(domain.commit(ledger, event("order", "accept", {"id": "test_order", "instance": "o1"})).ok, "ledger accept")
	var before = ledger.to_json()
	check(not domain.commit(ledger, event("delivery", "deliver", {"instance": "o1", "item": "wood", "quantity": 2})).ok and ledger.to_json() == before and domain.view().quests.o1.delivered.is_empty(), "insufficient atomic rollback")
	var items = []
	for id in fixture().items: items.append({"id": id, "quantity": 1000})
	check(ledger.commit(ledger.snapshot().revision, "seed_fixture", {}, {"items": items}).ok, "fixture inventory seed")
	check(domain.commit(ledger, event("delivery", "deliver", {"instance": "o1", "item": "wood", "quantity": 2})).ok, "partial order")
	check(not domain.commit(ledger, event("too_early", "claim", {"instance": "o1"})).ok, "partial cannot claim")
	check(domain.commit(ledger, event("delivery2", "deliver", {"instance": "o1", "item": "wood", "quantity": 3})).ok, "remaining order")
	check(domain.commit(ledger, event("order_claim", "claim", {"instance": "o1"})).ok, "atomic reward")
	before = ledger.to_json()
	check(domain.commit(ledger, event("order_claim", "claim", {"instance": "o1"})).replayed and ledger.to_json() == before, "reward exact replay no duplication")
	check(not domain.commit(ledger, event("out_of_order", "restore", {"id": "ruin_02"}), {"trial_depth": 100}).ok, "shrine dependencies")
	for i in 11:
		var id = "ruin_%02d" % (i + 1)
		if i == 3: check(not domain.commit(ledger, event("gate_fail", "restore", {"id": id})).ok, "trial floor ten gate")
		check(domain.commit(ledger, event("restore%d" % i, "restore", {"id": id}), {"trial_depth": 100}).ok, "restore " + id)
	check(not domain.view().normal_ending, "ending not repair afternoon")
	check(domain.commit(ledger, event("morning", "day", {}, 2)).ok and domain.view().normal_ending, "normal next morning")
	check(not domain.commit(ledger, event("hidden_fail", "hidden", {}, 2), {"chronicle_complete": 1}).ok, "hidden requires altar")
	check(domain.commit(ledger, event("hidden", "hidden", {}, 2), {"chronicle_complete": 1, "at_altar": 1}).ok, "hidden condition only no invented truth")
	var new_ledger = Ledger.new()
	check(new_ledger.configure(defs, {"money": 50000, "capacity": 30}).ok and new_ledger.load_json(ledger.to_json()).ok, "ledger disk roundtrip")
	var new_domain = Progression.new()
	check(new_domain.configure(fixture()).ok and new_domain.commit(new_ledger, event("hidden", "hidden", {}, 2)).replayed and new_domain.view() == domain.view(), "domain restored from atomic ledger")
	check(p.catalog_count("fish") == 1 and p.catalog_count("insect") == 0, "unique category count")
	var capacity_domain = Progression.new()
	check(capacity_domain.configure_json(JSON.stringify(fixture())).ok, "strict JSON configuration")
	var capacity_save = capacity_domain.snapshot()
	for i in Progression.MAX_EVENTS:
		capacity_save.journal.append({"event": event("capacity%d" % i, "day"), "facts": {}})
	check(capacity_domain.load_snapshot(capacity_save).ok, "maximum event snapshot loads")
	check(not capacity_domain.plan(event("over_capacity", "day")).ok, "capacity refuses before payment")
	check(capacity_domain.load_json(capacity_domain.save_json()).ok, "maximum journal JSON closure")
	var bound = Progression.new()
	check(bound.configure(fixture()).ok, "bounds setup")
	check(not bound.plan(event("deadline_over", "accept", {"id": "test_order", "instance": "late"}, Progression.MAX_DAY)).ok, "deadline generation bounded")
	check(bound.plan(event("late_repair", "restore", {"id": "ruin_01"}, 337)).ok, "repair allowed after 336 days")
	check(apply(bound, event("last_day", "day", {}, Progression.MAX_DAY)).ok, "maximum day snapshot closure")
	for skill in Progression.SKILLS:
		var skills = Progression.new()
		check(skills.configure(fixture()).ok, "skill fixture")
		check(apply(skills, event("gain", "xp", {"skill": skill, "amount": 4000})).ok and skills.level(skill) == 10, "all seven skill caps " + skill)
	# Reward overflow must leave the claim open and ledger unchanged.
	var small = Ledger.new()
	check(small.configure(defs, {"money": 2, "money_max": 2}).ok, "small reward ledger")
	var daily = Progression.new()
	check(daily.configure(fixture()).ok and daily.commit(small, event("small_roll", "daily_roll", {"id": "test_daily"}, 2)).ok, "small daily")
	var small_before = small.to_json()
	check(not daily.commit(small, event("overflow_reward", "claim", {"instance": "daily:2"}, 2)).ok and small.to_json() == small_before and not daily.view().quests["daily:2"].claimed, "reward overflow atomic rollback")
	var limited_config = fixture()
	limited_config["event_limit"] = 1
	var limited = Progression.new()
	check(limited.configure(limited_config).ok and apply(limited, event("only", "day")).ok, "configurable event limit")
	check(not limited.plan(event("two", "day")).ok, "configured cap rejects")
	limited_config["event_limit"] = 10001
	check(not Progression.new().configure(limited_config).ok, "event limit bounded")
	print("Progression domain: ", checks, " checks, ", failures, " failures")
	quit(1 if failures > 0 else 0)
