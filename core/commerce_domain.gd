extends RefCounted
## Trusted application-service domain. Player input must not supply catalog/context.
const Ledger = preload("inventory_ledger.gd")
const LIMIT = 1000000000
const MAX_RECORDS = 10000
var _config: Dictionary = {}
var _state: Dictionary = {}

static func fail(error: String) -> Dictionary:
	return {"ok": false, "error": error}
static func integer(v: Variant, lo: int = 0, hi: int = LIMIT) -> bool:
	return Ledger._integer(v, lo, hi)
static func keys(v: Variant, allowed: Array) -> bool:
	return v is Dictionary and Ledger._keys(v, allowed)
static func ids(v: Variant) -> bool:
	if not v is Array or v.size() > MAX_RECORDS: return false
	var seen = {}
	for id in v:
		if not Ledger._id(id) or seen.has(id): return false
		seen[id] = true
	return true

## 2026-11-13 性能：会话每次重建各域都要重新配置一遍（校验、规范化、算指纹约 25 毫秒），配置本身在运行中不变。
## 按配置内容的哈希记下校验过的结果，同样的配置直接复用；内容一变哈希就变，照常完整校验。
static var _configured_cache := {}
func configure(config: Variant) -> Dictionary:
	if not _config.is_empty(): return fail("already_configured")
	var cache_key = config.hash() if config is Dictionary else 0
	if config is Dictionary and _configured_cache.has(cache_key):
		var hit: Array = _configured_cache[cache_key]
		_config = hit[0].duplicate(true)
		_state = {"version": 1, "config_hash": hit[1], "day": 1, "pending": 0, "shipped_total": 0, "sold": {}, "operations": {}}
		for id in _config.shops: _state.sold[id] = {}
		return {"ok": true}
	var result := _configure_checked(config)
	if result.ok and config is Dictionary: _configured_cache[cache_key] = [_config.duplicate(true), _state.config_hash]
	return result

func _configure_checked(config: Variant) -> Dictionary:
	if not keys(config, ["items", "shops"]) or not Ledger._json_safe(config): return fail("invalid_config")
	if not config.get("items") is Dictionary or config.items.is_empty() or not config.get("shops") is Dictionary or config.shops.is_empty(): return fail("invalid_catalog")
	for id in config.items:
		var item = config.items[id]
		if not Ledger._id(id) or not keys(item, ["base_price", "category", "shippable", "quality_price_mode"]): return fail("invalid_item")
		if not integer(item.get("base_price")) or not Ledger._id(item.get("category")) or not item.get("shippable", true) is bool: return fail("invalid_item")
		if not item.get("quality_price_mode", "standard") is String or not item.get("quality_price_mode", "standard") in ["standard", "fixed"]: return fail("invalid_quality_price_mode")
	for id in config.shops:
		var shop = config.shops[id]
		if not Ledger._id(id) or not keys(shop, ["open", "close", "accepts", "offers"]): return fail("invalid_shop")
		if not integer(shop.get("open"), 0, 1559) or not integer(shop.get("close"), 1, 1560): return fail("invalid_hours")
		if shop.open >= shop.close or not ids(shop.get("accepts")) or not shop.get("offers") is Dictionary: return fail("invalid_shop")
		for item_id in shop.offers:
			var offer = shop.offers[item_id]
			if not item_id is String or not config.items.has(item_id) or not keys(offer, ["price", "seasons", "unlock", "stock"]): return fail("invalid_offer")
			if not integer(offer.get("price")) or not ids(offer.get("seasons")) or offer.seasons.is_empty(): return fail("invalid_offer")
			for season in offer.seasons:
				if not season in ["spring", "summer", "autumn", "winter"]: return fail("invalid_season")
			if not offer.get("unlock", "") is String: return fail("invalid_unlock")
			if offer.get("unlock", "") != "" and not Ledger._id(offer.unlock): return fail("invalid_unlock")
			if offer.has("stock") and not integer(offer.stock): return fail("invalid_stock")
	_config = Ledger._canonical(config.duplicate(true))
	_state = {"version": 1, "config_hash": Ledger._encode(_config).sha256_text(), "day": 1, "pending": 0, "shipped_total": 0, "sold": {}, "operations": {}}
	for id in _config.shops: _state.sold[id] = {}
	return {"ok": true}

func snapshot() -> Dictionary:
	return _state.duplicate(true)
func save_json() -> String:
	return Ledger._encode(_state)
func load_json(raw: String) -> Dictionary:
	if raw.length() > 4000000: return fail("save_too_large")
	var parser = JSON.new()
	if parser.parse(raw) != OK: return fail("invalid_json")
	return load_snapshot(parser.data)
func load_snapshot(s: Variant) -> Dictionary:
	if _config.is_empty() or not keys(s, ["version", "config_hash", "day", "pending", "shipped_total", "sold", "operations"]) or not Ledger._json_safe(s): return fail("invalid_state")
	if not integer(s.get("version"), 1, 1) or not s.get("config_hash") is String: return fail("invalid_header")
	if s.config_hash != _state.config_hash or not integer(s.get("day"), 1) or not integer(s.get("pending")) or not integer(s.get("shipped_total")): return fail("invalid_state")
	if s.pending > LIMIT - s.shipped_total: return fail("total_overflow")
	if not s.get("sold") is Dictionary or s.sold.size() != _config.shops.size(): return fail("invalid_stock")
	for shop_id in s.sold:
		if not shop_id is String or not _config.shops.has(shop_id) or not s.sold[shop_id] is Dictionary: return fail("invalid_stock")
		for id in s.sold[shop_id]:
			if not id is String or not _config.shops[shop_id].offers.has(id): return fail("invalid_stock")
			var offer = _config.shops[shop_id].offers[id]
			if not offer.has("stock") or not integer(s.sold[shop_id][id], 1, int(offer.stock)): return fail("invalid_stock")
	if not s.get("operations") is Dictionary or s.operations.size() > MAX_RECORDS: return fail("invalid_operations")
	for op in s.operations:
		var hash_value = s.operations[op]
		if not Ledger._id(op) or not hash_value is String or hash_value.length() != 64: return fail("invalid_operation")
		for c in hash_value:
			if not c in "0123456789abcdef": return fail("invalid_operation")
	_state = Ledger._canonical(s.duplicate(true))
	return {"ok": true}

func _context(context: Variant) -> bool:
	if not keys(context, ["day", "minute", "season", "festival", "unlocks", "village_discount"]): return false
	if not integer(context.get("day"), 1) or not integer(context.get("minute"), 0, 1560): return false
	if not context.get("season") is String or not context.season in ["spring", "summer", "autumn", "winter"]: return false
	return context.get("festival") is bool and context.get("village_discount") is bool and ids(context.get("unlocks"))

func plan(operation_id: Variant, request: Variant, context: Variant) -> Dictionary:
	if _state.is_empty(): return fail("not_configured")
	if not Ledger._id(operation_id) or not keys(request, ["action", "shop", "item", "quantity", "quality"]) or not _context(context): return fail("invalid_request")
	if not request.get("action") is String or not request.action in ["buy", "sell", "ship", "next_day"]: return fail("invalid_action")
	var fingerprint = Ledger._encode({"request": request, "context": context}).sha256_text()
	if _state.operations.has(operation_id):
		if _state.operations[operation_id] != fingerprint: return fail("operation_id_conflict")
		return {"ok": true, "replayed": true}
	if _state.operations.size() >= MAX_RECORDS: return fail("operation_capacity")
	var candidate = snapshot()
	var cost = {}
	var reward = {}
	if request.action == "next_day":
		if request.size() != 1 or context.day != _state.day + 1 or _state.day >= LIMIT: return fail("invalid_next_day")
		reward = {"money": candidate.pending}
		candidate.shipped_total += candidate.pending
		candidate.pending = 0
		candidate.day = int(context.day)
		for id in candidate.sold: candidate.sold[id] = {}
	else:
		if context.day != _state.day: return fail("day_mismatch")
		if not request.get("item") is String or not _config.items.has(request.item) or not integer(request.get("quantity"), 1, 1000000) or not integer(request.get("quality", 0), 0, 3): return fail("invalid_item_request")
		var item = _config.items[request.item]
		var quantity = int(request.quantity)
		var quality = int(request.get("quality", 0))
		var quality_units = 4 if item.get("quality_price_mode", "standard") == "fixed" else [4, 5, 6, 8][quality]
		var units = int(item.base_price) * quality_units
		var unit_price = int(units / 4)
		var entry = {"id": request.item, "quantity": quantity, "quality": quality}
		if request.action == "ship":
			if request.has("shop") or not item.get("shippable", true): return fail("not_shippable")
			if unit_price > LIMIT / quantity: return fail("price_overflow")
			var value = unit_price * quantity
			if value > LIMIT - candidate.pending - candidate.shipped_total: return fail("total_overflow")
			cost = {"items": [entry]}
			candidate.pending += value
		else:
			if not request.get("shop") is String or not _config.shops.has(request.shop): return fail("unknown_shop")
			var shop = _config.shops[request.shop]
			if context.festival or context.minute < shop.open or context.minute >= shop.close: return fail("shop_closed")
			if request.action == "sell":
				if not item.category in shop.accepts: return fail("category_not_accepted")
				unit_price = int(unit_price / 2)
				if unit_price > LIMIT / quantity: return fail("price_overflow")
				cost = {"items": [entry]}
				reward = {"money": unit_price * quantity}
			else:
				if quality != 0 or not shop.offers.has(request.item): return fail("not_offered")
				var offer = shop.offers[request.item]
				if not context.season in offer.seasons: return fail("out_of_season")
				if offer.get("unlock", "") != "" and not offer.unlock in context.unlocks: return fail("locked")
				if offer.has("stock"):
					var sold = int(candidate.sold[request.shop].get(request.item, 0))
					if quantity > int(offer.stock) - sold: return fail("out_of_stock")
					candidate.sold[request.shop][request.item] = sold + quantity
				unit_price = int(offer.price)
				if context.village_discount: unit_price = int(unit_price * 9 / 10)
				if unit_price > LIMIT / quantity: return fail("price_overflow")
				cost = {"money": unit_price * quantity}
				reward = {"items": [entry]}
	candidate.operations[operation_id] = fingerprint
	return {"ok": true, "replayed": false, "cost": cost, "reward": reward, "candidate": candidate}

## Convenience coordinator. The authoritative domain candidate lives in the same ledger transaction.
## Use a dedicated ledger namespace; do not independently mutate this domain between calls.
func transact(ledger: RefCounted, operation_id: Variant, request: Variant, context: Variant) -> Dictionary:
	var saved = ledger.domain_snapshot("commerce")
	if not saved.is_empty():
		var loaded = load_snapshot(saved)
		if not loaded.ok: return loaded
	var result = plan(operation_id, request, context)
	if not result.ok or result.get("replayed", false): return result
	var committed = ledger.commit(ledger.snapshot().revision, "commerce:" + operation_id, result.cost, result.reward, {"commerce": result.candidate})
	if not committed.ok: return committed
	_state = result.candidate.duplicate(true)
	return committed
