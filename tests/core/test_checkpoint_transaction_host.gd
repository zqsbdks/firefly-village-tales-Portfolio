extends SceneTree
const Host = preload("res://examples/checkpoint_transaction_host.gd")
const Progression = preload("res://core/progression_domain.gd")
var checks = 0
var failures = 0
var max_tail = 0
var max_receipts = 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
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
func fresh() -> RefCounted:
	var h = Host.new()
	check(h.configure(fixture(), {"wood": {}, "stone": {}}, {"money": 20}, "joint", 1, 4).ok, "configure")
	return h
func event(id: String, action: String, data: Dictionary = {}) -> Dictionary:
	var e = {"event_id": id, "action": action, "day": 1}
	e.merge(data)
	return e
func submit(h: RefCounted, e: Dictionary) -> Dictionary:
	var r = h.stage_progress(e)
	if not r.ok: return r
	return h.retry()
func _initialize() -> void:
	var start = Time.get_ticks_msec()
	var h = fresh()
	check(h.stage_resources({}, {"items": [{"id": "wood", "quantity": 5}]}).ok and h.retry().ok, "global inventory-only transaction")
	for i in 2:
		check(submit(h, event("prefill%d" % i, "xp", {"skill": "farming", "amount": 1})).ok, "prefill claim rollover")
	check(submit(h, event("accept", "accept", {"id": "test_order", "instance": "order"})).ok, "accept")
	check(submit(h, event("deliver", "deliver", {"instance": "order", "item": "wood", "quantity": 5})).ok, "delivery resources and progress together")
	check(h.snapshot().slots.is_empty(), "delivery charged once")
	check(h.stage_progress(event("claim", "claim", {"instance": "order"})).ok, "stage claim")
	var claim = h.pending()
	check(h.snapshot().domains.progress.checkpoint.generation == 0 and claim.payload.domains.progress.checkpoint.generation == 1 and claim.payload.reward.money == 10 and h.snapshot().money == 20, "roll and reward staged together without mutation")
	check(h.retry().ok and h.snapshot().money == 30, "roll and claim pay in same ledger commit")
	var before = h.to_json()
	check(h.replay(claim).get("replayed", false) and h.to_json() == before, "same host command ledger receipt no reward replay")
	var conflict = claim.duplicate(true)
	conflict.payload.reward.money = 100
	check(h.replay(conflict).get("error") == "sequence_conflict" and h.to_json() == before, "recent conflicting command")
	check(submit(h, event("diary", "diary", {"id": "first", "category": "fish", "score": 100, "template": "test_a"})).ok, "diary at full tail")
	check(submit(h, event("close", "close_diary")).ok, "close across automatic checkpoint")
	check(h.snapshot().domains.progress.checkpoint.generation == 1, "rolled only in atomic business candidate")
	for i in 2100:
		var r = submit(h, event("xp%d" % i, "xp", {"skill": "fishing", "amount": 1}))
		var state = h.snapshot()
		max_tail = maxi(max_tail, state.domains.progress.tail.size())
		max_receipts = maxi(max_receipts, state.recent_receipts.size())
		check(r.ok and state.domains.progress.tail.size() <= 4 and state.recent_receipts.size() <= 4, "real atomic commit %d" % i)
	check(h.view().view.xp.fishing == 2100 and h.snapshot().money == 30, "actual xp without duplicated money")
	check(h.snapshot().committed_seq == h.snapshot().domains.progress.committed_seq + 1, "independent global/domain sequence persisted")
	check(h.view().view.quests.order.claimed and h.view().view.pages["1"][0].id == "first", "full task and authored diary retained")
	before = h.to_json()
	check(not submit(h, event("claim_again", "claim", {"instance": "order"})).ok and h.to_json() == before, "new request cannot claim same quest twice")
	check(h.checkpoint().error == "atomic_domain_maintenance_unsupported" and h.to_json() == before, "standalone maintenance explicitly refused unchanged")
	var restored = fresh()
	check(restored.restore_json(before).ok and restored.view().view == h.view().view, "JSON authority recovery")
	check(restored.replay(claim).get("error") == "request_retired" and restored.to_json() == before, "old host command retired after JSON restore")
	conflict.seq = restored.snapshot().committed_seq + 10
	check(restored.replay(conflict).get("error") == "sequence_gap" and restored.to_json() == before, "future sequence rejected")
	check(restored.stage_progress(event("more", "accept", {"id": "test_order", "instance": "unfunded"})).ok and restored.retry().ok, "new quest after old event cap")
	# Fill exactly to W before failed delivery: checkpoint must remain private.
	while restored.snapshot().domains.progress.tail.size() < 4:
		check(submit(restored, event("fill", "xp", {"skill": "farming", "amount": 1})).ok, "fill tail")
	check(restored.stage_progress(event("unfunded_delivery", "deliver", {"instance": "unfunded", "item": "wood", "quantity": 5})).ok, "stage rolls private candidate")
	var state_before = JSON.stringify(restored.snapshot())
	check(not restored.retry().ok and JSON.stringify(restored.snapshot()) == state_before, "resource failure no seq checkpoint trim or domain consumption")
	check(not restored.stage_resources({}, {"money": 1}).ok, "single pending no skip")
	var failed_save = restored.to_json()
	var failed_load = fresh()
	check(failed_load.restore_json(failed_save).ok and failed_load.to_json() == failed_save, "failed pending persisted same identity")
	check(not failed_load.retry().ok and failed_load.to_json() == failed_save, "same failed pending retry unchanged")
	var malformed = JSON.parse_string(failed_save)
	malformed.pending.payload.domains.progress.tail.back().envelope.parent = "forged"
	var reject = fresh()
	var empty = reject.to_json()
	check(not reject.restore_json(JSON.stringify(malformed)).ok and reject.to_json() == empty, "tampered pending rejected atomically")
	# Successful pending also survives restart and exact recent replay remains safe.
	var next = fresh()
	check(next.stage_resources({}, {"money": 2}).ok, "resource pending")
	var sealed = next.pending()
	var next_load = fresh()
	check(next_load.restore_json(next.to_json()).ok and next_load.retry().ok and next_load.snapshot().money == 22, "resource pending JSON and commit")
	var next_again = fresh()
	check(next_again.restore_json(next_load.to_json()).ok and next_again.replay(sealed).get("replayed", false) and next_again.snapshot().money == 22, "recent replay across restart")
	print("CHECKPOINT_TRANSACTION_HOST checks=%d failures=%d global_seq=%d progress_seq=%d max_receipts=%d max_tail=%d generations=%d elapsed_ms=%d" % [checks, failures, h.snapshot().committed_seq, h.snapshot().domains.progress.committed_seq, max_receipts, max_tail, h.snapshot().domains.progress.checkpoint.generation, Time.get_ticks_msec()-start])
	quit(1 if failures else 0)
