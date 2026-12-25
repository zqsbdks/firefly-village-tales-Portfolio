extends SceneTree
const Ledger = preload("res://core/inventory_ledger.gd")
var checks = 0
var failures = 0
func check(value: bool, label: String):
	checks += 1
	if not value:
		push_error(label)
		failures += 1
func fresh(options = {}):
	var l = Ledger.new()
	check(l.configure({"wood": {}, "crop": {}, "axe": {"tool": true}}, options).ok, "configure")
	return l
func add(id: String, quantity: int, quality: int = 0):
	return {"items": [{"id": id, "quantity": quantity, "quality": quality}]}
func _initialize():
	var l = fresh()
	check(l.snapshot().stamina == 100, "default stamina")
	check(l.commit(0, "seed", {}, add("wood", 2970)).ok, "default 30x99")
	var before = l.to_json()
	check(not l.commit(1, "full", {"money": 0}, add("wood", 1), {"craft": {"done": true}}).ok, "full rejection")
	check(l.to_json() == before and l.domain_snapshot("craft").is_empty(), "full atomic")
	check(l.commit(1, "reuse", add("wood", 99), add("axe", 1)).ok, "cost frees slot")
	check(l.snapshot().slots.size() == 30, "tool one slot")
	l = fresh({"capacity": 3, "money": 10, "money_max": 100})
	check(l.commit(0, "quality", {}, {"items": [{"id": "crop", "quantity": 2, "quality": 2}, {"id": "crop", "quantity": 2, "quality": 0}, {"id": "crop", "quantity": 2, "quality": 1}]}).ok, "quality stacks")
	check(l.commit(1, "low", {"items": [{"id": "crop", "quantity": 3, "quality_policy": "lowest_first"}]}, {}).ok, "low quality consumption")
	check(l.snapshot().slots == [{"id": "crop", "quantity": 2, "quality": 2}, {"id": "crop", "quantity": 1, "quality": 1}], "normal before silver before gold")
	check(not l.commit(2, "exact", add("crop", 1), {}).ok, "default exact quality")
	before = l.to_json()
	check(not l.commit(2, "poor", {"money": 11}, {}).ok, "insufficient money")
	check(not l.commit(2, "rich", {}, {"money": 91}).ok, "money overflow")
	check(not l.commit(2, "nan", {}, {"money": NAN}).ok, "NaN rejected")
	check(not l.commit(2, "inf", {}, {"stamina": INF}).ok, "infinity rejected")
	check(not l.commit(2, "negative", {"money": -1}, {}).ok, "negative rejected")
	check(not l.commit(2, "fraction", {"money": 0.5}, {}).ok, "fraction rejected")
	check(not l.commit(2, "huge", {}, add("wood", 1000000000)).ok, "huge allocation rejected")
	check(l.to_json() == before, "all failures unchanged")
	var cost = {"money": 5, "stamina": 2}
	var reward = add("wood", 1)
	var domains = {"processing": {"version": 1, "collected": true}}
	var preview = l.preview(2, "collect", cost, reward, domains)
	check(preview.ok and l.to_json() == before, "preview never mutates")
	preview.candidate.money = 999
	check(l.commit(2, "collect", cost, reward, domains).ok, "atomic commit")
	check(l.snapshot().money == 5 and l.snapshot().stamina == 98 and l.domain_snapshot("processing").collected, "domain and resources committed")
	before = l.to_json()
	check(l.commit(2, "collect", cost, reward, domains).replayed, "idempotent stale replay")
	check(not l.commit(3, "collect", {}, reward, domains).ok, "conflicting operation id")
	check(not l.commit(2, "other", {}, {}).ok, "stale revision")
	check(l.to_json() == before, "replays unchanged")
	check(not l.commit(3, "failed_domain", {"money": 6}, {}, {"processing": {"collected": false}}).ok and l.domain_snapshot("processing").collected, "failed domain snapshot retained")
	var copy = fresh({"capacity": 3, "money": 10, "money_max": 100})
	check(copy.load_json(before).ok, "JSON round trip")
	check(copy.commit(0, "collect", cost, reward, domains).replayed, "receipt survives JSON")
	check(copy.to_json() == before, "roundtrip exact")
	for mutation in ["version", "quantity", "unknown", "receipt", "domain", "resource"]:
		var bad = JSON.parse_string(before)
		match mutation:
			"version": bad.version = 99
			"quantity": bad.state.slots[0].quantity = 100
			"unknown": bad.state.slots[0].id = "missing"
			"receipt": bad.state.receipts.collect.revision = 1
			"domain": bad.state.domains.processing = []
			"resource": bad.state.money = -1
		check(not copy.load_json(JSON.stringify(bad)).ok, "bad save " + mutation)
		check(copy.to_json() == before, "bad save rollback " + mutation)
	check(not copy.load_json("{").ok, "broken JSON")
	check(not copy.commit(3, "bad_domain", {}, {}, {"processing": {"nan": NAN}}).ok, "nonfinite domain rejected")
	var exposed = copy.snapshot()
	exposed.domains.processing.collected = false
	check(copy.domain_snapshot("processing").collected, "defensive snapshot")
	l = fresh({"capacity": 2})
	check(l.commit(0, "tools", {}, add("axe", 2)).ok and l.snapshot().slots.size() == 2, "tools each occupy one slot")
	check(not l.commit(1, "tools_full", {}, add("axe", 1)).ok, "tools cannot merge")
	l = fresh({"capacity": 1})
	check(l.commit(0, "merge", {}, add("wood", 98)).ok, "merge seed")
	check(l.commit(1, "merge2", {}, add("wood", 1)).ok and l.snapshot().slots[0].quantity == 99, "merge same quality")
	check(not l.commit(2, "different_quality", {}, add("wood", 1, 1)).ok, "different quality requires slot")
	l = fresh()
	var many = JSON.parse_string(l.to_json())
	many.state.revision = 10000
	for i in range(10000):
		var op = "op:" + str(i)
		many.state.receipts[op] = {"operation_id": op, "revision": i + 1, "fingerprint": "0".repeat(64)}
	check(l.load_json(JSON.stringify(many)).ok, "receipt limit save valid")
	before = l.to_json()
	check(l.commit(10000, "overflow_receipt", {}, {}).get("error") == "receipt_capacity", "receipt cap before mutation")
	check(l.to_json() == before and l.load_json(before).ok, "receipt cap remains reloadable")
	l = fresh()
	var domain_many = {}
	for i in range(10000): domain_many["ns" + str(i)] = {}
	check(l.commit(0, "many_domains", {}, {}, domain_many).ok, "domain limit")
	before = l.to_json()
	check(l.commit(1, "overflow_domains", {}, {}, {"extra": {}}).get("error") == "domain_capacity", "cumulative domain limit")
	check(l.to_json() == before and l.load_json(before).ok, "domain cap remains reloadable")
	l = fresh()
	before = l.to_json()
	check(l.commit(0, "oversize", {}, {}, {"large": {"text": "x".repeat(16000000)}}).get("error") == "save_capacity", "oversize final candidate rejected")
	check(l.to_json() == before and l.load_json(before).ok, "oversize rollback reloadable")
	check(not l.commit(0, "boolean", {"money": true}, {}).ok, "bool is not money")
	check(not l.commit(0, "bad_policy", {}, {"items": [{"id": "wood", "quantity": 1, "quality_policy": "lowest_first"}]}).ok, "reward policy forbidden")
	check(not l.commit(0, "ambiguous", {"items": [{"id": "wood", "quantity": 1, "quality": 0, "quality_policy": "lowest_first"}]}, {}).ok, "ambiguous cost forbidden")
	check(l.commit(0, "float_domain", {}, {}, {"precise": {"value": 0.1234567890123456}}).ok, "precise domain")
	before = l.to_json()
	check(l.load_json(before).ok and l.to_json() == before, "full precision domain roundtrip")
	check(l.commit(0, "float_domain", {}, {}, {"precise": {"value": 0.1234567890123456}}).replayed, "precise replay")
	malformed_variant_regressions()
	print("inventory ledger: ", checks, " checks, ", failures, " failures")
	quit(0 if failures == 0 else 1)

func malformed_variant_regressions():
	var l = fresh()
	check(l.commit(0, "seed", {}, add("wood", 1)).ok, "malformed fixture")
	var before = l.to_json()
	var variants = [null, true, false, -1, 1.5, "bad", [], {}, NAN, INF]
	for value in variants:
		var result = l.commit(1, "invalid-policy", {"items": [{"id": "wood", "quantity": 1, "quality_policy": value}]}, {})
		check(result is Dictionary and result.get("ok") == false, "typed quality policy rejected")
		check(l.to_json() == before, "bad policy no mutation")
		for field in ["id", "quantity", "quality"]:
			var item = {"id": "wood", "quantity": 1, "quality": 0}; item[field] = value
			result = l.commit(1, "bad-item", {"items": [item]}, {})
			check(result is Dictionary and result.has("ok"), "item variant structured failure")
			check(l.to_json() == before, "item variant no mutation")
		# JSON itself cannot carry NaN/Inf: those are already rejected by live APIs.
		if value is float and not is_finite(value): continue
		for field in ["operation_id", "fingerprint", "revision"]:
			var bad = JSON.parse_string(before); bad.state.receipts.seed[field] = value
			result = l.load_json(JSON.stringify(bad))
			check(result is Dictionary and result.get("ok") == false, "receipt variant structured rejection")
			check(l.to_json() == before, "receipt variant no mutation")
		for field in ["revision", "money", "stamina", "slots", "domains", "receipts"]:
			var bad = JSON.parse_string(before); bad.state[field] = value
			result = l.load_json(JSON.stringify(bad))
			check(result is Dictionary and result.has("ok"), "state variant structured result")
			if result.get("ok", false): check(l.load_json(before).ok, "reset valid state variant")
			else: check(l.to_json() == before, "bad state variant no mutation")
