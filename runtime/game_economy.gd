extends RefCounted
## 经济入口：物品、价格、作物、店都从新物品总表来（runtime/item_catalog.gd）。Only trusted host context enters quotes.
const Rules=preload("economy_rules.gd")
const Crops=preload("seasonal_crop_catalog.gd")
const L=preload("../core/inventory_ledger.gd")
static var _rules
static var _prepared={}
static var _crops={}
static var _items={}
static var _commerce={}
static func _ensure() -> bool:
	if not _prepared.is_empty(): return true
	var crops=Crops.prepare_configuration()
	var rules=Rules.new(); var r=rules.configure()
	if not crops.ok or not r.ok:
		push_error("新物品表读不进来：%s" % str(crops.get("errors",[])+r.get("errors",[r.get("error","")])))
		return false
	_rules=rules; _prepared=rules.snapshot(); _crops=crops.configuration
	for id in _prepared.items:
		var item=_prepared.items[id]
		_items[id]={"name":item.name}
		if item.category in ["tool","animal_tool"]: _items[id]["tool"]=true
	_commerce={"items":_prepared.commerce_items.duplicate(true),"shops":{}}
	for id in _prepared.shops:
		var shop=_prepared.shops[id]
		var accepts=shop.accepts_categories.duplicate()
		# Exact-item gate still checked by Rules before the core candidate.
		for item in shop.accepts_items:
			var category=_prepared.items[item].category
			if not category in accepts: accepts.append(category)
		_commerce.shops[id]={"open":shop.open,"close":shop.close,"accepts":accepts,"offers":{}}
	return true
static func items() -> Dictionary: return _items.duplicate(true) if _ensure() else {}
## 只读用的物品表（不复制，调用方不能改它；2026-11-13 界面数据重建只读名字用）。
static func items_readonly() -> Dictionary: return _items if _ensure() else {}
## 轻量查法（2026-11-13 性能）：items() 每次深拷贝整张 1600 多件的表（约 0.6 毫秒），界面里逐件查名字会累积成卡顿。
## 只查一件、只查名字、只问有没有的，用下面这几个，不拷整张表。
static func has_item(id: Variant) -> bool: return _ensure() and _items.has(id)
static func item(id: Variant) -> Dictionary:
	if not _ensure(): return {}
	var v = _items.get(id)
	return v.duplicate(true) if v is Dictionary else {}
static func item_name(id: Variant, fallback: Variant = null) -> String:
	var fb := str(id) if fallback == null else str(fallback)
	if not _ensure(): return fb
	var v = _items.get(id)
	return str(v.get("name", fb)) if v is Dictionary else fb
static func crops() -> Dictionary: return _crops.crops.duplicate(true) if _ensure() else {}
static func commerce() -> Dictionary: return _commerce.duplicate(true) if _ensure() else {}
static func metadata() -> Dictionary: return _crops.metadata.duplicate(true) if _ensure() else {}
static func crop_metadata(id: String) -> Dictionary: return _crops.metadata.get(id,{}).duplicate(true) if _ensure() else {}
static func item_metadata(id: String) -> Dictionary: return _prepared.items.get(id,{}).duplicate(true) if _ensure() else {}
static func offers() -> Array: return _prepared.source_offers.duplicate(true) if _ensure() else []
static func shops() -> Dictionary: return _prepared.shops.duplicate(true) if _ensure() else {}
## 只读取法（2026-11-15 买卖卡顿修复，同 items_readonly：不复制，调用方不能改）：作物表、作物资料、一件物品的资料、
## 这件商品在哪家店。原来买一件东西要把 570 条报价、作物表各深拷贝一遍。
static func crops_readonly() -> Dictionary: return _crops.crops if _ensure() else {}
static func metadata_readonly() -> Dictionary: return _crops.metadata if _ensure() else {}
static func item_metadata_readonly(id: String) -> Dictionary: return _prepared.items.get(id,{}) if _ensure() else {}
static var _offer_shops := {}
static var _offer_source = null
static func offer_shop(offer_id: Variant) -> String:
	if not _ensure(): return ""
	if not is_same(_offer_source, _prepared.source_offers):
		# 和原来“按顺序找第一条编号相同的”一样：同一编号只记第一次出现的店。
		_offer_shops = {}
		for entry in _prepared.source_offers:
			if not _offer_shops.has(entry.reference_id): _offer_shops[entry.reference_id] = str(entry.shop)
		_offer_source = _prepared.source_offers
	return str(_offer_shops.get(offer_id, ""))
static func quote_purchase(id: Variant, quantity: Variant, context: Dictionary) -> Dictionary:
	return _rules.quote_purchase(id,quantity,context) if _ensure() else {"ok":false,"error":"source_configuration_invalid"}
static func quote_sale(shop: Variant,id: Variant,quality: Variant,quantity: Variant,context: Dictionary) -> Dictionary:
	return _rules.quote_store_sale(shop,id,quality,quantity,context) if _ensure() else {"ok":false,"error":"source_configuration_invalid"}
static func quote_price(id: Variant,quality: Variant,quantity: Variant) -> Dictionary:
	return _rules.quote_price(id,quality,quantity) if _ensure() else {"ok":false,"error":"source_configuration_invalid"}
static func shop_access(shop: Variant,context: Dictionary) -> Dictionary:
	return _rules._shop_access(shop,context) if _ensure() else {"ok":false,"error":"source_configuration_invalid"}
static func manifest(day: int) -> Dictionary: return {"day":day,"lines":[],"legacy_pending":0}
static func valid_manifest(value: Variant,commerce_state: Dictionary,migration: Dictionary) -> bool:
	if not value is Dictionary or value.size()!=3 or not L._keys(value,["day","lines","legacy_pending"]): return false
	if not L._integer(value.get("day"),int(commerce_state.day),int(commerce_state.day)) or not L._integer(value.get("legacy_pending")) or not value.get("lines") is Array or value.lines.size()>1000: return false
	if value.legacy_pending>0 and (migration.is_empty() or migration.day!=value.day): return false
	var total=int(value.legacy_pending); var seen={}
	for line in value.lines:
		if not line is Dictionary or line.size()!=5 or not L._keys(line,["item_id","quality","quantity","unit_price","value"]): return false
		var quote=quote_price(line.get("item_id"),line.get("quality"),line.get("quantity"))
		if not quote.ok or not L._integer(line.get("unit_price")) or not L._integer(line.get("value")) or line.unit_price!=quote.shipping_unit or line.value!=quote.shipping_total: return false
		var key=line.item_id+":"+str(int(line.quality))
		if seen.has(key) or total>Rules.LIMIT-int(line.value): return false
		seen[key]=true; total+=int(line.value)
	return total==commerce_state.pending
static func add_line(saved: Dictionary,id: String,quality: int,quantity: int) -> Dictionary:
	var quote=quote_price(id,quality,quantity)
	if not quote.ok: return quote
	var candidate=saved.duplicate(true)
	for line in candidate.lines:
		if line.item_id==id and line.quality==quality:
			if line.quantity>1000000-quantity: return {"ok":false,"error":"shipping_quantity_limit"}
			line.quantity+=quantity; line.value+=quote.shipping_total
			return {"ok":true,"candidate":candidate}
	candidate.lines.append({"item_id":id,"quality":quality,"quantity":quantity,"unit_price":quote.shipping_unit,"value":quote.shipping_total})
	return {"ok":true,"candidate":candidate}
