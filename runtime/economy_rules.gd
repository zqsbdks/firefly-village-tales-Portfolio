extends RefCounted
## 经济规则（2026-11-09 改读新物品总表 runtime/item_catalog.gd，开发定，用户 2026-11-09 授权）。
## 出货箱按售价收，品质普通、银、金、紫 ×1、1.25、1.5、2（游戏档案 §3）；在店里直接卖给出货价的一半，每家店只收对应的东西；
## 节日全店休息；乡情篇完成后全村九折（游戏档案 §10）。各店卖什么、买价见总表的 shops；种子只在作物的季节卖。
const Catalog = preload("item_catalog.gd")
const Ledger = preload("../core/inventory_ledger.gd")
const LIMIT = 1000000000
const QUALITY_UNITS = [4, 5, 6, 8]
const SEASONS = ["spring", "summer", "autumn", "winter"]
const WEEKDAYS = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
## 店：营业时间（当天第几分钟）和收购的类别（开发定：杂货店收农产、山货、料理、加工品，牧场收畜产品，渔具摊收鱼，
## 木工坊收木料竹料和家具，斗虫用品店收虫食，铁匠铺收矿石、锭和矿物；早市、餐馆、神社不收）。
const SHOPS = {
	"mira_grocery": {"name": "松原杂货店", "open": 540, "close": 1020, "accepts_categories": ["crop", "crop_variant", "fruit", "forage", "food", "processed_good"]},
	"suhe_ranch": {"name": "田所牧场", "open": 540, "close": 960, "accepts_categories": ["animal_product"]},
	"laozhou_fishing": {"name": "滨野渔具摊", "open": 360, "close": 1080, "accepts_categories": ["fish"]},
	"azhu_workshop": {"name": "森田木工坊", "open": 480, "close": 1020, "accepts_categories": ["material", "decor"]},
	"ahu_insect_shop": {"name": "斗虫用品店", "open": 600, "close": 1080, "accepts_categories": ["insect_food"]},
	"laotie_blacksmith": {"name": "黑川铁匠铺", "open": 540, "close": 960, "accepts_categories": ["ore", "ingot", "mineral"]},
	"saturday_market": {"name": "周六早市", "open": 480, "close": 840, "accepts_categories": []},
	"hanai_restaurant": {"name": "花井餐馆", "open": 660, "close": 1380, "accepts_categories": []},  # 2026-11-12 晚上像居酒屋，开到 23:00（村民生活改造，暂定）
	"shrine": {"name": "清源神社授与所", "open": 540, "close": 1020, "accepts_categories": []}}
var _configuration: Dictionary = {}
## 商品编号 → 商品（2026-11-09 卡顿修复：报价原来每次线性找整张商品清单，商店视图对每件商品报价一次就成了平方级）。
var _offer_index: Dictionary = {}

static func _fail(error: String) -> Dictionary:
	return {"ok": false, "error": error}

static func _failure(errors: Array) -> Dictionary:
	return {"ok": false, "errors": errors}

static func _shops() -> Dictionary:
	var out := {}
	for id in SHOPS:
		var s: Dictionary = SHOPS[id]
		out[id] = {"name": s.name, "open": s.open, "close": s.close, "accepts_categories": s.accepts_categories.duplicate(), "accepts_items": []}
	return out

## 一件东西在店里卖的季节：种子只在作物的季节卖，别的一年四季都卖。
static func _offer_seasons(item: Dictionary) -> Array:
	if item.get("cls") == "seed" and item.has("grows"):
		var crop: Dictionary = Catalog.doc().items.get(item.grows, {}).get("crop", {})
		if crop.get("seasons") is Array and not crop.seasons.is_empty(): return crop.seasons.duplicate()
	return SEASONS.duplicate()

## 买之前要先解锁的：钓竿要钓鱼技能到一定级（解锁编号 fishing_lv<n>，会话按技能等级给）。
## 白菜、菠菜的种子要博物笔记秋之章（解锁 winter_seeds）才卖（游戏档案 §3、§10；主管 2026-11-11 定照原件只卡这两种，
## 别的冬季作物冬天直接卖）。
const WINTER_GATED_CROPS = ["白菜", "菠菜"]
## 物品表里写了 unlock 的照它（2026-11-12：滨野家的秘方饵要滨野庄吉 4 心，解锁 hamano_heart_4，会话按心数给）。
static func _offer_unlocks(item: Dictionary) -> Array:
	if item.get("unlock") is String and item.unlock != "": return [str(item.unlock)]
	if item.get("cls") == "seed" and item.has("grows"):
		if str(Catalog.doc().items.get(item.grows, {}).get("name", "")) in WINTER_GATED_CROPS: return ["winter_seeds"]
	var level = int(item.get("skill_level", 0))
	return [] if level <= 0 else ["fishing_lv%d" % level]

static func prepare_configuration(_unused: Variant = null, _unused2: Variant = null) -> Dictionary:
	if not Catalog.ok(): return _failure(Catalog.errors())
	var doc: Dictionary = Catalog.doc()
	var result = {"schema_version": 2, "purpose": "items_v2_economy", "items": {}, "commerce_items": {}, "source_offers": [], "shops": _shops(), "gates": _gates(), "policies": {
		"sale_price_semantics": "shipping_full_price", "quality_units_over_four": QUALITY_UNITS.duplicate(), "store_sale": "half_shipping_price",
		"rounding": "floor_quality_per_unit_then_floor_half_per_unit_then_multiply_quantity", "payment": "shipping_pending_until_atomic_next_day; store_immediate",
		"village_discount": 0.9, "source": "config/items_v2.json（开发定，用户 2026-11-09 授权）"}}
	var items: Dictionary = Catalog.items()
	for id in items:
		var e: Dictionary = items[id]
		var price = int(e.price)
		result.items[id] = {"name": e.name, "content_id": Catalog.content_id(id) if Catalog.content_id(id) != "" else null, "category": e.category, "cls": e.cls,
			"source_sale_price": price, "quality_price_mode": "standard", "price_status": "items_v2" if price > 0 else "not_sellable", "runtime_supported": true}
		if price > 0:
			result.commerce_items[id] = {"base_price": price, "category": e.category, "shippable": e.category in Catalog.SHIPPABLE, "quality_price_mode": "standard"}
	var offers: Dictionary = {}
	for sid in doc.get("shops", {}):
		for key in doc.shops[sid].get("offers", {}):
			offers[sid + "|" + Catalog.rid(key)] = int(doc.shops[sid].offers[key])
	for id in items:
		if (items[id].get("legacy", false) or items[id].cls == "recipe") and items[id].has("shop"): offers[str(items[id].shop) + "|" + id] = int(items[id].buy)
	var keys = offers.keys()
	keys.sort()
	for k in keys:
		var parts = k.split("|")
		var sid: String = parts[0]; var id: String = parts[1]
		if not result.shops.has(sid) or not items.has(id) or int(offers[k]) < 1: return _failure(["invalid_offer:" + k])
		var e: Dictionary = items[id]
		result.source_offers.append({"reference_id": "offer:%s:%s" % [sid, id], "item": id, "name": e.name, "shop": sid, "source_shop_name": result.shops[sid].name,
			"price": int(offers[k]), "seasons": _offer_seasons(e), "required_unlocks": _offer_unlocks(e), "unlock_status": "gated" if not _offer_unlocks(e).is_empty() else "open",
			"required_host_gates": ["saturday_market"] if sid == "saturday_market" else [], "open_minute": result.shops[sid].open, "close_minute": result.shops[sid].close,
			"festival_closed": true, "host_location_required": true, "automatic_runtime_offer": false, "stock": null, "stock_status": "not_specified", "source": {"relative_file": "config/items_v2.json", "shop": sid}})
	return {"ok": true, "errors": [], "configuration": result}

## 周六早市：风物志「天时篇」完成后每周六 8:00–14:00 开（游戏档案 §10）。
static func _gates() -> Dictionary:
	return {"saturday_market": {"kind": "host_verified_chapter_and_schedule", "chapter": "天时篇", "requires_weekday": "saturday", "open_minute": 480, "close_minute": 840, "grant_automatically": false}}

static func validate_configuration(configuration: Variant, _a: Variant = null, _b: Variant = null) -> Array:
	var expected = prepare_configuration()
	if not expected.ok: return expected.errors
	return [] if configuration is Dictionary and configuration == expected.configuration else ["configuration_not_catalog_derived"]

func configure(_a: Variant = null, _b: Variant = null) -> Dictionary:
	if not _configuration.is_empty(): return _fail("already_configured")
	var prepared = prepare_configuration()
	if not prepared.ok: return prepared
	_configuration = prepared.configuration.duplicate(true)
	for offer in _configuration.source_offers: _offer_index[offer.reference_id] = offer
	return {"ok": true}

func load_default() -> Dictionary:
	return configure()

func snapshot() -> Dictionary:
	return _configuration.duplicate(true)

## Arithmetic only: no merchant acceptance, location, inventory or registration claim.
func quote_price(item_id: Variant, quality: Variant = 0, quantity: Variant = 1) -> Dictionary:
	if _configuration.is_empty(): return _fail("not_configured")
	if not item_id is String or not _configuration.items.has(item_id): return _fail("unknown_item")
	if not Ledger._integer(quality, 0, 3) or not Ledger._integer(quantity, 1, 1000000): return _fail("invalid_quote_quantity_or_quality")
	var item: Dictionary = _configuration.items[item_id]
	if int(item.source_sale_price) <= 0: return {"ok": false, "error": "unresolved_sale_price", "price_status": item.price_status}
	var units: int = 4 if item.quality_price_mode == "fixed" else QUALITY_UNITS[int(quality)]
	var shipping_unit: int = int(item.source_sale_price) * units / 4
	var instant_unit: int = shipping_unit / 2
	if shipping_unit > LIMIT / int(quantity): return _fail("price_overflow")
	return {"ok": true, "quote_only": true, "scope": "arithmetic_not_permission", "item": item_id, "quantity": int(quantity), "quality": int(quality), "shipping_unit": shipping_unit, "shipping_total": shipping_unit * int(quantity), "instant_unit": instant_unit, "instant_total": instant_unit * int(quantity), "quality_price_mode": item.quality_price_mode, "price_status": item.price_status}

static func _context_valid(context: Variant) -> bool:
	if not context is Dictionary or not Ledger._keys(context, ["minute", "season", "festival", "unlocks", "village_discount", "nearby_shop", "weekday", "market_chapter_complete"]): return false
	if not Ledger._integer(context.get("minute"), 0, 1560) or not context.get("season") is String or not context.season in SEASONS: return false
	if not context.get("festival") is bool or not context.get("village_discount") is bool or not context.get("market_chapter_complete") is bool: return false
	if not context.get("nearby_shop") is String or not context.get("weekday") is String or not context.weekday in WEEKDAYS: return false
	if not context.get("unlocks") is Array or context.unlocks.size() > 10000: return false
	var seen: Dictionary = {}
	for unlock in context.unlocks:
		if not Ledger._id(unlock) or seen.has(unlock): return false
		seen[unlock] = true
	return true

func _shop_access(shop_id: Variant, context: Variant) -> Dictionary:
	if not _context_valid(context): return _fail("invalid_trusted_context")
	if not shop_id is String or not _configuration.shops.has(shop_id): return _fail("unknown_shop")
	if context.nearby_shop != shop_id: return _fail("shop_location_required")
	var shop: Dictionary = _configuration.shops[shop_id]
	if context.festival or context.minute < shop.open or context.minute >= shop.close: return _fail("shop_closed")
	if shop_id == "saturday_market" and (not context.market_chapter_complete or context.weekday != "saturday"): return _fail("market_gate_required")
	return {"ok": true}

func quote_store_sale(shop_id: Variant, item_id: Variant, quality: Variant, quantity: Variant, trusted_context: Variant) -> Dictionary:
	var price = quote_price(item_id, quality, quantity)
	if not price.ok: return price
	var access = _shop_access(shop_id, trusted_context)
	if not access.ok: return access
	var shop: Dictionary = _configuration.shops[shop_id]
	if not _configuration.items[item_id].category in shop.accepts_categories and not item_id in shop.accepts_items: return _fail("category_not_accepted")
	price.scope = "prepared_store_quote_not_inventory_commit"
	price.shop = shop_id
	price.unit_price = price.instant_unit
	price.total = price.instant_total
	price.payment = "immediate"
	return price

func quote_purchase(reference_id: Variant, quantity: Variant, trusted_context: Variant) -> Dictionary:
	if _configuration.is_empty(): return _fail("not_configured")
	if not reference_id is String or not Ledger._integer(quantity, 1, 1000000): return _fail("invalid_purchase_request")
	var offer: Dictionary = _offer_index.get(reference_id, {})
	if offer.is_empty(): return _fail("unknown_offer")
	var access = _shop_access(offer.shop, trusted_context)
	if not access.ok: return access
	if not trusted_context.season in offer.seasons: return _fail("out_of_season")
	for unlock in offer.required_unlocks:
		if not unlock in trusted_context.unlocks: return _fail("locked")
	var unit_price: int = offer.price
	if trusted_context.village_discount: unit_price = unit_price * 9 / 10
	if unit_price > LIMIT / int(quantity): return _fail("price_overflow")
	return {"ok": true, "quote_only": true, "scope": "prepared_purchase_quote_not_inventory_commit", "offer_reference_id": reference_id, "item": offer.item, "quality": 0, "quantity": int(quantity), "unit_price": unit_price, "total": unit_price * int(quantity), "shop": offer.shop, "source": offer.source.duplicate(true), "stock": null, "stock_status": "not_specified"}
