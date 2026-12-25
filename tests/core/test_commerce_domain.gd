extends SceneTree
const Commerce = preload("res://core/commerce_domain.gd")
const Ledger = preload("res://core/inventory_ledger.gd")
var failures = 0
var checks = 0
func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)
func config() -> Dictionary:
	return {"items": {"seed": {"base_price": 10, "category": "seed"}, "turnip": {"base_price": 60, "category": "crop"}, "winter_seed": {"base_price": 30, "category": "seed"}}, "shops": {"general": {"open": 540, "close": 1020, "accepts": ["crop"], "offers": {"seed": {"price": 20, "seasons": ["spring"], "stock": 4}, "winter_seed": {"price": 60, "seasons": ["winter"], "unlock": "winter_seeds", "stock": 3}}}}}
func context(day: int = 1) -> Dictionary:
	return {"day": day, "minute": 540, "season": "spring", "festival": false, "unlocks": [], "village_discount": false}
func buy() -> Dictionary:
	return {"action": "buy", "shop": "general", "item": "seed", "quantity": 1}
func _init() -> void:
	var c = Commerce.new()
	check(c.configure(config()).ok, "configure")
	var l = Ledger.new()
	check(l.configure({"seed": {}, "turnip": {}, "winter_seed": {}}, {"money": 1000, "capacity": 1}).ok, "ledger configure")
	var before = c.save_json()
	check(c.plan("preview", buy(), context()).ok and c.save_json() == before, "pure plan")
	check(c.transact(l, "buy", buy(), context()).ok, "actual purchase")
	check(l.snapshot().money == 980 and l.snapshot().slots[0].quantity == 1 and c.snapshot().sold.general.seed == 1, "purchase atomic")
	var saved_ledger = l.to_json()
	check(c.transact(l, "buy", buy(), context()).get("replayed", false) and l.to_json() == saved_ledger, "purchase replay")
	var changed = buy(); changed.quantity = 2
	check(not c.transact(l, "buy", changed, context()).ok, "operation conflict")
	var bad = buy(); bad.price = 0
	check(not c.plan("forged_price", bad, context()).ok, "catalog only prices")
	var closed = context(); closed.minute = 1020
	check(not c.plan("closed", buy(), closed).ok, "close boundary")
	closed.minute = 539
	check(not c.plan("early", buy(), closed).ok, "open boundary")
	closed.minute = 540; closed.festival = true
	check(not c.plan("festival", buy(), closed).ok, "festival")
	var winter = context(); winter.season = "winter"
	check(not c.plan("season", buy(), winter).ok, "season")
	var winter_buy = buy(); winter_buy.item = "winter_seed"
	check(not c.plan("locked", winter_buy, winter).ok, "unlock required")
	winter.unlocks = ["winter_seeds"]
	before = c.save_json()
	check(c.transact(l, "full", winter_buy, winter).get("error") == "inventory_full" and c.save_json() == before and l.to_json() == saved_ledger, "full bag rolls everything back")
	var poor = Ledger.new(); poor.configure({"seed": {}}, {"money": 0})
	var c2 = Commerce.new(); c2.configure(config())
	before = c2.save_json()
	check(c2.transact(poor, "poor", buy(), context()).get("error") == "insufficient_money" and c2.save_json() == before, "insufficient funds stock unchanged")
	var l2 = Ledger.new(); l2.configure({"seed": {}, "turnip": {}, "winter_seed": {}}, {"money": 1000})
	check(l2.commit(0, "harvest", {}, {"items": [{"id": "turnip", "quantity": 5, "quality": 2}]}).ok, "harvest setup")
	var sale = {"action": "sell", "shop": "general", "item": "turnip", "quantity": 2, "quality": 2}
	check(c2.transact(l2, "sell", sale, context()).ok and l2.snapshot().money == 1090, "quality direct sale half shipping")
	var ship = {"action": "ship", "item": "turnip", "quantity": 3, "quality": 2}
	check(c2.transact(l2, "ship", ship, context()).ok and l2.snapshot().money == 1090 and l2.snapshot().slots.is_empty() and c2.snapshot().pending == 270, "shipping debit today no money today")
	check(not c2.transact(l2, "early_settle", {"action": "next_day"}, context()).ok, "no same day settlement")
	check(c2.transact(l2, "day2", {"action": "next_day"}, context(2)).ok and l2.snapshot().money == 1360 and c2.snapshot().shipped_total == 270, "next day settlement")
	saved_ledger = l2.to_json()
	check(c2.transact(l2, "day2", {"action": "next_day"}, context(2)).get("replayed", false) and l2.to_json() == saved_ledger, "settle replay")
	check(not c2.transact(l2, "day2_other_id", {"action": "next_day"}, context(2)).ok, "day idempotence")
	check(c2.load_json(c2.save_json()).ok, "JSON roundtrip")
	var restored = Commerce.new(); restored.configure(config())
	check(restored.transact(l2, "day2", {"action": "next_day"}, context(2)).get("replayed", false), "ledger restoration replay")
	var discount = context(); discount.village_discount = true
	check(c.plan("discount", buy(), discount).cost.money == 18, "village discount")
	changed.quantity = 4
	check(not c.plan("stock", changed, context()).ok, "finite stock")
	for field in ["version", "config_hash", "day", "pending", "shipped_total", "sold", "operations"]:
		for value in [null, true, [], {}, "bad", -1, 1.5]:
			var malformed = c2.snapshot(); malformed[field] = value
			before = c2.save_json()
			var result = c2.load_snapshot(malformed)
			if not result.ok: check(c2.save_json() == before, "invalid state atomic " + field)
	for field in ["day", "minute", "season", "festival", "unlocks", "village_discount"]:
		for value in [null, [], {}, "bad"]:
			if field == "unlocks" and value is Array: continue
			var malformed = context(); malformed[field] = value
			check(not c.plan("bad_context", buy(), malformed).ok, "strict context " + field)
	for field in ["action", "shop", "item", "quantity", "quality"]:
		for value in [null, [], {}, true]:
			var malformed = buy(); malformed[field] = value
			check(not c.plan("bad_request", malformed, context()).ok, "strict request " + field)
	var over = buy(); over.quantity = 1000001
	check(not c.plan("overflow", over, context()).ok, "quantity bounded")
	var dirty = config(); dirty.items.seed.base_price = []
	check(not Commerce.new().configure(dirty).ok, "malformed catalog price")
	dirty = config(); dirty.shops.general.open = {}
	check(not Commerce.new().configure(dirty).ok, "malformed hours")
	for value in [null, true, 1, [], {}]:
		dirty = config(); dirty.shops.general.offers.winter_seed.unlock = value
		var rejected = Commerce.new()
		check(not rejected.configure(dirty).ok and rejected.snapshot().is_empty(), "unlock type guarded and atomic")
	check(c.transact(l, "day2_stock", {"action": "next_day"}, context(2)).ok and c.snapshot().sold.general.is_empty(), "daily stock reset")
	print("Commerce checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
