extends SceneTree
const Production = preload("res://core/production_domain.gd")
const Ledger = preload("res://core/inventory_ledger.gd")
var checks = 0
var failures = 0
func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)
func fixture() -> Dictionary:
	# Explicit mechanics-only fixtures, NOT final recipes or balance.
	return {"items": ["test_raw", "test_food", "test_food_b", "test_machine"],
		"house": [{"money": 5}, {"money": 15}, {"money": 40}],
		"tools": {"test_hoe": [{"items": {"test_raw": 2}}]},
		"kitchen": {"test_pan": {"level": 1, "cost": {"money": 2}}},
		"devices": {"test_processor": {"item": "test_machine", "capacity": 2}},
		"foods": {"test_food": {"stamina": 25, "buff": {"effect": "test_speed", "value": 0.1, "minutes": 120}}, "test_food_b": {"stamina": 30, "buff": {"effect": "test_power", "value": 1, "minutes": 30}}},
		"recipes": {
			"test_basic": {"kind": "cook", "basic": true, "cost": {"items": {"test_raw": 2}}, "reward": {"items": {"test_food": 1}}},
			"test_pan_recipe": {"kind": "cook", "basic": false, "kitchen": "test_pan", "cost": {"items": {"test_raw": 1}}, "reward": {"items": {"test_food_b": 1}}},
			"test_process": {"kind": "process", "basic": true, "device": "test_processor", "minutes": 20, "cost": {"items": {"test_raw": 1}}, "reward": {"items": {"test_food": 1}}}}}
func apply(p: RefCounted, op: String, cmd: Dictionary, time: int = 0) -> Dictionary:
	var result = p.plan(op, cmd, time)
	if result.ok and not result.replayed: check(p.load_snapshot(result.candidate).ok, "candidate validates " + op)
	return result
func _initialize() -> void:
	var p = Production.new()
	var cfg = fixture()
	check(p.configure(cfg).ok, "configure")
	cfg.recipes.test_basic.cost.items.test_raw = 999
	var initial = p.snapshot()
	var plan = p.plan("basic", {"action": "make", "id": "test_basic"}, 0)
	check(plan.ok and plan.cost.items[0].quantity == 2, "configuration isolated")
	check(p.snapshot() == initial, "planning does not mark paid")
	var ledger = Ledger.new()
	var definitions = {}
	for id in fixture().items: definitions[id] = {"stack_max": 99}
	check(ledger.configure(definitions).ok, "ledger configured")
	check(not ledger.preview(0, "basic", plan.cost, plan.reward, plan.domain_updates).ok, "ledger rejects missing ingredients")
	check(p.snapshot() == initial and ledger.domain_snapshot("production").is_empty(), "missing materials never change either state")
	check(ledger.commit(0, "seed", {}, {"items": [{"id": "test_raw", "quantity": 2}]}).ok, "authorized fixture seed")
	var transaction = ledger.commit(1, "basic", plan.cost, plan.reward, plan.domain_updates)
	check(transaction.ok, "atomic production commit")
	var bound = Production.new(); check(bound.configure(fixture()).ok, "bound setup")
	check(bound.load_snapshot(ledger.domain_snapshot("production")).ok, "adopt only committed domain")
	check(ledger.snapshot().slots.size() == 1 and ledger.snapshot().slots[0].id == "test_food", "cost and reward settled together")
	check(ledger.commit(1, "basic", plan.cost, plan.reward, plan.domain_updates).get("replayed", false), "ledger replay exact bill")
	check(not p.plan("pan", {"action": "make", "id": "test_pan_recipe"}, 0).ok, "unlearned")
	check(apply(p, "learn", {"action": "learn", "id": "test_pan_recipe"}).ok, "learn")
	check(not p.plan("pan", {"action": "make", "id": "test_pan_recipe"}, 0).ok, "no kitchen")
	check(apply(p, "buy", {"action": "buy_kitchen", "id": "test_pan"}).ok, "purchase kitchen")
	check(not p.plan("pan", {"action": "make", "id": "test_pan_recipe"}, 0).ok, "house level blocks owned kitchen")
	check(apply(p, "up1", {"action": "upgrade_house"}).ok, "upgrade 1")
	check(apply(p, "pan", {"action": "make", "id": "test_pan_recipe"}).ok, "usable learned kitchen")
	check(p.plan("pan", {"action": "make", "id": "test_pan_recipe"}, 0).replayed, "idempotent")
	check(not p.plan("pan", {"action": "upgrade_house"}, 0).ok, "operation conflict")
	check(apply(p, "up2", {"action": "upgrade_house"}).ok, "upgrade 2")
	check(apply(p, "up3", {"action": "upgrade_house"}).ok, "upgrade 3")
	check(not p.plan("up4", {"action": "upgrade_house"}, 0).ok, "house cap")
	check(apply(p, "tool", {"action": "upgrade_tool", "id": "test_hoe"}).ok, "upgrade tool")
	check(not p.plan("tool2", {"action": "upgrade_tool", "id": "test_hoe"}, 0).ok, "tool cap")
	check(apply(p, "place", {"action": "place_device", "id": "test_processor", "device": "machine_1"}).ok, "device instance")
	check(apply(p, "job1", {"action": "enqueue", "id": "test_process", "device": "machine_1"}).ok, "enqueue first")
	check(apply(p, "job2", {"action": "enqueue", "id": "test_process", "device": "machine_1"}).ok, "enqueue second")
	check(p.snapshot().devices.machine_1.queue[1].end == 40, "serial queue")
	check(not p.plan("job3", {"action": "enqueue", "id": "test_process", "device": "machine_1"}, 0).ok, "queue capacity")
	var collect = {"action": "collect", "id": "job1", "device": "machine_1"}
	check(not p.plan("collect", collect, 19).ok, "not early")
	check(apply(p, "collect", collect, 20).ok, "exact deadline")
	check(p.plan("collect", collect, 20).replayed, "collect replay")
	check(not p.plan("collect_again", collect, 20).ok, "cannot collect twice")
	check(p.plan("pan", {"action": "make", "id": "test_pan_recipe"}, 0).replayed, "old receipt replays after clock advances")
	var saved = p.save_json()
	var q = Production.new(); check(q.configure(fixture()).ok, "restore setup")
	check(q.load_json(saved).ok and q.snapshot() == p.snapshot(), "JSON round trip")
	check(not q.plan("rollback", {"action": "advance"}, 19).ok, "time never goes back")
	var eat = {"action": "eat", "id": "test_food", "stamina": 100, "stamina_max": 100}
	check(apply(q, "eat1", eat, 20).ok and q.active_buff().remaining_minutes == 120, "full stamina buff food allowed")
	eat.id = "test_food_b"
	check(apply(q, "eat2", eat, 30).ok and q.active_buff().effect == "test_power", "new buff replaces old")
	check(apply(q, "expire", {"action": "advance"}, 60).ok and q.active_buff().is_empty(), "buff exact expiry")
	check(apply(q, "eat3", eat, 60).ok, "eat again")
	check(apply(q, "sleep", {"action": "sleep"}, 61).ok and q.active_buff().is_empty(), "sleep clears")
	var stable = q.snapshot()
	check(not q.load_json("{bad").ok and q.snapshot() == stable, "bad JSON atomic")
	var invalid = q.snapshot(); invalid.house = 4
	check(not q.load_snapshot(invalid).ok and q.snapshot() == stable, "bad state atomic")
	for mutation in ["unknown_item", "negative", "fraction", "bad_reference", "unknown_key", "nan"]:
		var bad = fixture()
		match mutation:
			"unknown_item": bad.recipes.test_basic.cost.items = {"missing": 1}
			"negative": bad.house[0].money = -1
			"fraction": bad.devices.test_processor.capacity = 1.5
			"bad_reference": bad.recipes.test_pan_recipe.kitchen = "missing"
			"unknown_key": bad.recipes.test_basic.extra = true
			"nan": bad.foods.test_food.buff.value = NAN
		var fresh = Production.new()
		check(not fresh.configure(bad).ok and fresh.snapshot().is_empty(), "invalid config " + mutation)
		check(fresh.configure(fixture()).ok, "retry after bad config " + mutation)
	adversarial_regressions()
	print("production_domain checks=", checks, " failures=", failures)
	quit(1 if failures else 0)

func set_path(root: Dictionary, path: Array, value: Variant) -> void:
	var node = root
	for i in range(path.size() - 1): node = node[path[i]]
	node[path[-1]] = value

func adversarial_regressions() -> void:
	var p = Production.new(); check(p.configure(fixture()).ok, "malformed setup")
	check(apply(p, "place", {"action": "place_device", "id": "test_processor", "device": "machine"}).ok, "malformed device")
	check(apply(p, "job", {"action": "enqueue", "id": "test_process", "device": "machine"}).ok, "malformed queue")
	var original = p.snapshot()
	var variants = [null, true, false, -1, 1.5, "bad", [], {}, NAN, INF]
	var paths = []
	for key in original: paths.append([key])
	for field in ["type", "queue"]: paths.append(["devices", "machine", field])
	for value in variants:
		for path in paths:
			var bad = original.duplicate(true); set_path(bad, path, value)
			var result = p.load_snapshot(bad)
			check(result is Dictionary and result.has("ok"), "bad state returns structured result " + str(path))
			if result.get("ok", false):
				check(p.load_snapshot(original).ok, "reset accepted valid variant")
			else: check(p.snapshot() == original, "bad state no mutation " + str(path))
		for field in ["id", "recipe", "start", "end"]:
			var bad = original.duplicate(true); bad.devices.machine.queue[0][field] = value
			var result = p.load_snapshot(bad)
			check(result is Dictionary and result.has("ok") and not result.get("ok", false), "bad queue field structured failure " + field)
			check(p.snapshot() == original, "bad queue no mutation")
		for path in [["recipes", "test_basic", "kind"], ["recipes", "test_basic", "basic"], ["recipes", "test_pan_recipe", "kitchen"], ["recipes", "test_process", "device"], ["recipes", "test_process", "minutes"], ["foods", "test_food", "buff"], ["foods", "test_food", "stamina"], ["foods", "test_food", "buff", "effect"], ["foods", "test_food", "buff", "value"], ["foods", "test_food", "buff", "minutes"]]:
			var bad = fixture(); set_path(bad, path, value)
			var fresh = Production.new(); var result = fresh.configure(bad)
			check(result is Dictionary and result.has("ok"), "bad config structured result " + str(path))
			if not result.get("ok", false): check(fresh.snapshot().is_empty(), "bad config no partial state")
	# Build a valid near-limit fixture without thousands of O(n) live transactions.
	# IDs are all within the public 128-character limit, queues within 100 slots.
	var recipe = "r".repeat(128)
	var config = {"items": ["machine"], "house": [{}, {}, {}], "tools": {}, "kitchen": {}, "foods": {}, "devices": {"d": {"item": "machine", "capacity": 100}}, "recipes": {recipe: {"kind": "process", "basic": true, "device": "d", "minutes": 1, "cost": {}, "reward": {}}}}
	var large = Production.new(); check(large.configure(config).ok, "large config")
	var state = large.snapshot()
	for d in range(80):
		var queue = []
		for j in range(100):
			var op = ("job_%05d_" % (d * 100 + j)).rpad(128, "x")
			state.operations[op] = "0".repeat(64)
			queue.append({"id": op, "recipe": recipe, "start": j, "end": j + 1})
		state.devices["device%d" % d] = {"type": "d", "queue": queue}
	# Every additional 128-char operation and 64-char hash costs exactly 198 JSON chars.
	var padding = int((Production.MAX_SAVE_CHARS - Ledger._encode(state).length()) / 198)
	for i in range(padding): state.operations[("padding_%d_" % i).rpad(128, "x")] = "0".repeat(64)
	check(large.load_snapshot(state).ok, "near-limit snapshot accepted")
	var before = large.save_json()
	check(before.length() <= Production.MAX_SAVE_CHARS and large.load_json(before).ok, "accepted snapshot self JSON reloads")
	var result = large.plan("new".rpad(128, "x"), {"action": "advance"}, 0)
	check(result.get("error") == "save_capacity" and large.save_json() == before, "oversize plan refuses before commit")
	state.operations["extra".rpad(128, "x")] = "0".repeat(64)
	check(large.load_snapshot(state).get("error") == "save_too_large" and large.save_json() == before, "oversize snapshot refuses atomically")
	check(large.load_json(Ledger._encode(state)).get("error") == "save_too_large" and large.save_json() == before, "snapshot and JSON limits agree")
