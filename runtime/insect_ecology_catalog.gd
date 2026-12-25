extends RefCounted
## 虫子目录（2026-11-09 改读新物品总表，开发定，用户 2026-11-09 授权；2026-11-11 换成第三版名单 100 种）：原 98 种虫（用户 2026-11-09 定去掉幼虫，全是成虫），资料在物品表 config/items_v2.json 每种虫的 insect 一节（2026-11-15 起直接改表）
## （属性、星级、体型五档、打法、身体、被动、出没地图和季节、时段、天气、捉法、8 项属性按体型模板乘星级、幼虫变成什么）。
## 出没地图写的是世界地图编号（farm、cicada_forest……）；amber 是琥珀复苏（远古虫 6 种），金蝉是惊蛰宫珍虫之坛的奖励，
## trial_cave、old_mine 是矿洞里的（只在矿洞考验者手里，不在野外的捕虫池）。
const Catalog = preload("item_catalog.gd")
const ATTRIBUTE_ORDER = ["体力", "攻击", "魔攻", "防御", "魔防", "速度", "敏捷", "耐久"]
const SEASONS = {"春": "spring", "夏": "summer", "秋": "autumn", "冬": "winter"}
## 捉法：总表的写法 → 代码（网捉 net、翻石块 stone、摇树 tree、锄地 hoe、割草 grass、诱虫蜜 honey、诱虫灯 lamp、积水捞虫 puddle、
## 浅水寻找 shallow、树洞寻找 hollow、落叶翻找 leaves、琥珀复苏 revival）。
const METHODS = {"网捉": "net", "翻石块": "stone", "摇树": "tree", "锄地": "hoe", "割草": "grass", "诱虫蜜": "honey", "诱虫灯": "lamp",
	"积水捞虫": "puddle", "浅水寻找": "shallow", "树洞寻找": "hollow", "落叶翻找": "leaves", "琥珀复苏": "revival"}
const IGNORE_SPECIES_TIME = ["stone", "hoe", "honey", "lamp"]
## 不是野外捕虫地图的出没写法（2026-11-15 去掉 shrine：金蝉的出没改写御岳 misake，它照旧只由珍虫之坛给，见 GOLDEN）。
const SPECIAL_WHERE = ["amber", "trial_cave", "old_mine"]
## 档案 §12 远古虫子：琥珀复苏的权重（名字和旧表一样）。
## 2026-11-11 换成第三版名单：原件 6 种去掉古蝉，加古马陆、巨型古跳蚤、奇虾（各 10，暂定）。
## 2026-11-15 规则表统一第二轮：权重和金蝉都在虫子养成表 config/insect_rules.json（ANCIENT_WEIGHTS、GOLDEN），和 game_insect_life.gd 共用一份。
const RuleTables = preload("rule_tables.gd")
static var ANCIENT_WEIGHTS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "ANCIENT_WEIGHTS")
static var GOLDEN: String = str(RuleTables.insects().get("GOLDEN", ""))
static var _cache: Dictionary = {}
static var _by_name: Dictionary = {}

static func _failure(errors: Array) -> Dictionary:
	return {"ok": false, "errors": errors}

## 虫的编号是它在总表里的编号（insect_001_six_1 这样，和图同名）。
static func species_id(original_name: String) -> String:
	if _by_name.is_empty():
		var doc: Dictionary = Catalog.doc()
		for key in doc.get("items", {}):
			if doc.items[key].cls == "insect": _by_name[str(doc.items[key].name)] = str(doc.items[key].rid)
	return str(_by_name.get(original_name, ""))

static func canonical_id(original_name: String) -> String:
	var id = species_id(original_name)
	return "" if id == "" else Catalog.content_id(id)

static func _attribute_dictionary(values: Array) -> Dictionary:
	var result: Dictionary = {}
	for i in 8: result[ATTRIBUTE_ORDER[i]] = values[i]
	return result

## 幼虫变成虫的条件（总表 becomes_at，如“Lv7 或养 5 天”）：到等级，或养够天数且好感 10 以上（同旧表毛毛虫）。
static func _metamorphosis(data: Dictionary) -> Dictionary:
	if not data.has("becomes"): return {"status": "none", "rule": null}
	var level := 7; var days := 5
	var pattern = RegEx.new()
	pattern.compile("Lv([0-9]+)[^0-9]+([0-9]+) *天")
	var found = pattern.search(str(data.get("becomes_at", "")))
	if found != null:
		level = int(found.get_string(1)); days = int(found.get_string(2))
	return {"status": "specified", "rule": {"target_species": species_id(str(data.becomes)), "level": level, "days": days, "affection": 10}, "logic": "level_or_days_and_affection"}

static func _windows(hours: Array) -> Array:
	var out: Array = []
	for h in hours: out.append([int(h[0]) * 60, mini(int(h[1]), 26) * 60])
	return out

## 虫喜欢的天气（用户 2026-11-08：虫子也要看天气）：总表写了的照写（惊雷蝉只在雷雨天）；会飞的翅属性晴、风、雾天出来；
## 别的除了冰雹都出来，冬天出没的下雪也出来。
static func _weather(data: Dictionary) -> Array:
	if data.has("weather"): return [str(data.weather)]
	var out = ["sun", "wind", "fog"] if str(data.element) == "翅" else ["sun", "rain", "storm", "fog", "wind"]
	if "winter" in data.seasons: out.append("snow")
	return out

static func load_default() -> Dictionary:
	if not _cache.is_empty(): return {"ok": true, "errors": [], "configuration": _cache.duplicate(true)}
	var prepared = prepare_configuration()
	if prepared.ok: _cache = prepared.configuration.duplicate(true)
	return prepared

static func prepare_configuration(_a: Variant = null, _b: Variant = null) -> Dictionary:
	if not Catalog.ok(): return _failure(Catalog.errors())
	var doc: Dictionary = Catalog.doc()
	var configuration = {"schema_version": 2, "purpose": "items_v2_insect_catalog", "source": {"relative_file": "config/items_v2.json"}, "attribute_order": ATTRIBUTE_ORDER.duplicate(),
		"species": {}, "species_data": {}, "bindings": {"insect": {}}, "wild_candidate_ids": [], "ancient_revival_ids": [], "altar_reward_ids": [], "enabled_spawn_ids": [],
		"metamorphosis": {}, "gates": {}, "policies": {"source": "config/items_v2.json（开发定，用户 2026-11-09 授权）"}}
	var keys = doc.items.keys()
	keys.sort()
	for key in keys:
		var e: Dictionary = doc.items[key]
		if e.cls != "insect" or not e.get("insect") is Dictionary: continue
		var data: Dictionary = e.insect
		var id: String = e.rid
		var name: String = e.name
		var methods: Array = []
		for m in data.get("methods", []):
			if not METHODS.has(m): return _failure(["unrecognized_capture_method:" + name + ":" + str(m)])
			if METHODS[m] != "revival": methods.append(METHODS[m])
		var acquisition = "amber_revival" if "amber" in data.where else "altar_reward" if name == GOLDEN else "wild_capture"
		var maps: Array = []
		for w in data.where:
			if not w in SPECIAL_WHERE and not w in maps: maps.append(w)
		var habitats: Array = [] if acquisition != "wild_capture" or maps.is_empty() else [{"source_location_names": maps, "seasons": data.seasons.duplicate(), "source_clause": ""}]
		var metamorphosis = _metamorphosis(data)
		var species = {"id": id, "content_id": Catalog.content_id(id), "name": name, "original_name": name, "reference_id": "items_v2:" + key,
			"element": str(data.element), "stars": int(data.stars), "adult": str(data.get("form", "成虫")) != "幼虫", "passive_source_name": str(data.passive),
			"legendary": name == GOLDEN, "ancient": acquisition == "amber_revival", "source_sale_price": int(e.get("price", 0)),
			"base_values": data.stats_base.duplicate(), "growth_values": data.stats_growth.duplicate(), "growth_basis": "1_star_white",
			"metamorphosis": metamorphosis, "acquisition_kind": acquisition, "capture_methods": methods, "habitat_alternatives": habitats,
			"species_hours": _windows(data.get("hours", [[6, 26]])), "species_weather": _weather(data), "cave": "trial_cave" in data.where or "old_mine" in data.where,
			"size": str(data.size), "size_scale": float(data.size_scale), "style": str(data.style), "body": data.body.duplicate(true), "shape": str(data.get("shape", "")),
			"rig": str(e.get("rig", ""))}
		configuration.species[id] = species
		configuration.species_data[id] = {"element": species.element, "stars": species.stars, "base": _attribute_dictionary(species.base_values), "growth": _attribute_dictionary(species.growth_values)}
		configuration.bindings.insect[id] = species.content_id
		if metamorphosis.rule != null: configuration.metamorphosis[id] = metamorphosis.rule.duplicate(true)
		if acquisition == "wild_capture" and not habitats.is_empty(): configuration.wild_candidate_ids.append(id)
		elif acquisition == "amber_revival": configuration.ancient_revival_ids.append(id)
		elif acquisition == "altar_reward": configuration.altar_reward_ids.append(id)
	var weights: Dictionary = {}
	for name in ANCIENT_WEIGHTS: weights[species_id(name)] = ANCIENT_WEIGHTS[name]
	configuration.gates = {"amber_revival": {"species_weights": weights, "weight_total": weights.values().reduce(func(a, b): return a + b, 0), "wild_spawn_allowed": false}, "golden_cicada_altar": {"reward_species": species_id(GOLDEN), "wild_spawn_allowed": false}}
	if configuration.species.is_empty(): return _failure(["no_insects"])
	return {"ok": true, "errors": [], "configuration": configuration}

static func validate_configuration(configuration: Dictionary, _a: Variant = null, _b: Variant = null) -> Array:
	var expected = prepare_configuration()
	if not expected.ok: return expected.errors
	return [] if configuration == expected.configuration else ["configuration_not_catalog_derived"]

## 只看地图、季节、捉法有没有对上（不代表一定能刷出来）。
static func assess_candidate(configuration: Dictionary, id: String, location: String, season: String, method: String) -> Dictionary:
	if not SEASONS.values().has(season) or not METHODS.values().has(method): return {"ok": false, "error": "invalid_source_context"}
	if not configuration.get("species") is Dictionary or not configuration.species.get(id) is Dictionary: return {"ok": false, "error": "unknown_species"}
	var species: Dictionary = configuration.species[id]
	var result = {"ok": true, "id": id, "known_constraints_match": false, "eligible_to_generate": false}
	if species.get("acquisition_kind") != "wild_capture" or not method in species.capture_methods: return result
	for habitat in species.habitat_alternatives:
		if habitat.source_location_names.has(location) and habitat.seasons.has(season): result.known_constraints_match = true
	return result

static func known_habitat_candidates(configuration: Dictionary, location: String, season: String, method: String) -> Dictionary:
	var candidates: Array = []
	for id in configuration.get("wild_candidate_ids", []):
		var result = assess_candidate(configuration, id, location, season, method)
		if not result.ok: return result
		if result.known_constraints_match: candidates.append(result)
	return {"ok": true, "candidates": candidates, "eligible_to_generate": false}
