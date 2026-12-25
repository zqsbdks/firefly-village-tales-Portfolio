extends RefCounted
## 作物（2026-11-09 改读新物品总表 runtime/item_catalog.gd，开发定，用户 2026-11-09 授权）：蔬菜、果蔬、谷物、花共 85 种，
## 季节、成熟天数、三段生长天数（种下→发芽→半熟→可收获）、再生天数、种子价都在物品表 config/items_v2.json 各作物的 crop 一节。
## 收获默认 1 个，20% 概率多收 1 个（游戏档案 §3）；1% 概率长出变异作物（主管 2026-11-11 定照原件恢复；变异作物是 item_catalog.gd 运行时生成的
## “变异××”，紫星、售价 3 倍，概率见 game_config.gd 的肥料表）。
const Catalog = preload("item_catalog.gd")
const STAGES = ["seed", "seedling", "half_mature", "harvest"]
const SEASON_IDS = ["spring", "summer", "autumn", "winter"]

static func load_default() -> Dictionary:
	return prepare_configuration()

static func _failure(errors: Array) -> Dictionary:
	return {"ok": false, "errors": errors}

static func _policies() -> Dictionary:
	return {"stage_count": 4, "stage_ids": STAGES.duplicate(), "base_yield": 1, "default_bonus_chance": 0.20, "default_mutation_chance": 0.01,
		"mutation_policy": "runtime_mutant_per_crop_x3_price", "source": "config/items_v2.json（开发定，用户 2026-11-09 授权）"}

## 温室（塑料大棚）在农场建筑里造（见总表 buildings）；造好前只能按季节种。
static func _gates() -> Dictionary:
	return {"greenhouse": {"kind": "host_verified_building", "building": "塑料大棚", "bypasses_growing_season_only": true, "grant_automatically": false}}

static func prepare_configuration(_a: Variant = null, _b: Variant = null) -> Dictionary:
	if not Catalog.ok(): return _failure(Catalog.errors())
	var doc: Dictionary = Catalog.doc()
	var seed_of: Dictionary = {}
	for key in doc.items:
		var e: Dictionary = doc.items[key]
		if e.cls == "seed" and e.has("grows"): seed_of[e.grows] = key
	var configuration = {"schema_version": 2, "purpose": "items_v2_crops", "crops": {}, "items": {}, "metadata": {}, "source_offers": [], "policies": _policies(), "gates": _gates()}
	var keys = doc.items.keys()
	keys.sort()
	for key in keys:
		var e: Dictionary = doc.items[key]
		if not e.has("crop"): continue
		if not seed_of.has(key): return _failure(["crop_without_seed:" + key])
		var id: String = e.rid
		var seed_key: String = seed_of[key]
		var seed_id: String = doc.items[seed_key].rid
		var c: Dictionary = e.crop
		var stage_days: Array = []
		for d in c.stage_days: stage_days.append(int(d))
		var mutant_id: String = Catalog.MUTANT_PREFIX + id
		configuration.crops[id] = {"seed_item": seed_id, "product": id, "mutant": mutant_id, "seasons": c.seasons.duplicate(), "stage_days": stage_days, "regrow_days": int(c.get("regrow", 0)), "yield": 1}
		configuration.items[id] = {"name": e.name, "content_id": Catalog.content_id(id)}
		configuration.items[seed_id] = {"name": doc.items[seed_key].name, "content_id": Catalog.content_id(seed_id)}
		configuration.metadata[id] = {"name": e.name, "content_id": Catalog.content_id(id), "seed_content_id": Catalog.content_id(seed_id), "mutant_content_id": Catalog.content_id(mutant_id),
			"maturity_days": int(c.days), "regrowth_days": int(c.get("regrow", 0)) if int(c.get("regrow", 0)) > 0 else null, "seed_purchase_price": int(c.get("seed_price", doc.items[seed_key].get("buy", 0))),
			"seed_source_sale_price": int(doc.items[seed_key].get("price", 0)), "product_source_sale_price": int(e.get("price", 0)), "mutant_name": Catalog.name_of(mutant_id), "mutant_source_sale_price": int(e.get("price", 0)) * 3,
			"mutation_status": "restored", "cls": e.cls}
	return {"ok": true, "errors": [], "configuration": configuration}

static func validate_configuration(configuration: Dictionary, _a: Variant = null, _b: Variant = null) -> Array:
	var expected = prepare_configuration()
	if not expected.ok: return expected.errors
	if configuration != expected.configuration: return ["configuration_not_catalog_derived"]
	return []

## Only growing-season eligibility, never proof that seed acquisition or a shop is unlocked.
static func planting_eligibility(configuration: Dictionary, crop_id: String, season: String, verified_greenhouse: bool = false) -> Dictionary:
	if not season in SEASON_IDS: return {"ok": false, "error": "invalid_season"}
	if not configuration.get("crops") is Dictionary or not configuration.crops.has(crop_id): return {"ok": false, "error": "unknown_crop"}
	if not configuration.crops[crop_id] is Dictionary or not configuration.crops[crop_id].get("seasons") is Array: return {"ok": false, "error": "invalid_prepared_crop"}
	return {"ok": true, "eligible": verified_greenhouse or configuration.crops[crop_id].seasons.has(season), "scope": "growing_season_only", "acquisition_gates_unchanged": true}
