extends RefCounted
## 鱼的出没（2026-11-09 改读新物品总表，开发定，用户 2026-11-09 授权）：60 种鱼，资料在物品表 config/items_v2.json 每种鱼的 fish 一节（2026-11-15 起直接改表）
## （水域、季节、时段、天气、星级、性格、尺寸、售价，少数要特别的地点或日子）。
## 钓鱼地点按水域分七种：池塘 pond、河 river、湖 lake、海 sea、溪流 stream、温泉 hotspring、地下河 underground（地图上哪片水算哪种见
## runtime/clear_world.gd 的 FISHING_POOLS）。特别地点（鱼表的 spot）直接写地图编号（clear_world.gd 的 AREAS）：萤鳟在御岳 misake、
## 星纹鱼在落星山 star_crater、汤主在云隐温泉 cloud_onsen（2026-11-15 改：原来写旧地名 shrine、star_lake、kumogakure，靠这里一张
## 对照表换成地图编号；改写以后算出来的出没一样，存档不变）。日子：惊蛰鲤只在每季第 6 天（惊蛰）、月影鲷只在每季第 15 天（满月）。
## 写的地方游戏里有没有、那儿有没有这种水，测试 test_clear_farm_catch_audit 会查（核对工具 tools/qa/catch_audit/）。
## 选哪条鱼：所有条件都对上的里面按星级加权随机（1★ 10、2★ 7、3★ 4、4★ 2、5★ 1），稀有的少见。
const Catalog = preload("item_catalog.gd")
const FishingSession = preload("res://core/fishing_session.gd")
const PURPOSE = "items_v2_fishing_ecology"
## 旧存档校验（v13）还引用这个名字；新表没有原件行，固定写 items_v2。
const ROWS_SHA256 = "items_v2"
const SEASONS = {"春": "spring", "夏": "summer", "秋": "autumn", "冬": "winter"}
const SEASON_IDS = ["spring", "summer", "autumn", "winter"]
const WEATHER = ["sun", "rain", "storm", "snow", "hail", "wind", "fog"]
## 总表的天气写法 → 游戏天气：雨天的鱼雷雨天也出；晴天的鱼刮风天也出。
const WEATHER_OF = {"any": WEATHER, "rain": ["rain", "storm"], "storm": ["storm"], "sun": ["sun", "wind"], "snow": ["snow"], "fog": ["fog"]}
const STYLES = {"耐力型": "endurance", "猛冲型": "rush", "狡猾型": "cunning"}
const LOCATIONS = ["pond", "river", "lake", "sea", "stream", "hotspring", "underground"]
const LOCATION_NAMES = {"pond": "池塘", "river": "河", "lake": "湖", "sea": "海", "stream": "溪流", "hotspring": "温泉", "underground": "地下河"}
const STAR_WEIGHTS = [10, 7, 4, 2, 1]
static var _cache: Dictionary = {}

static func _failure(errors: Array) -> Dictionary:
	return {"ok": false, "errors": errors}

static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == floor(value) and value >= low and value <= high

## 钓上来的鱼的编号就是这条鱼在物品表里的运行编号（鲤鱼沿用旧编号 fish）。
static func species_id(name: String) -> String:
	var rid = Catalog.by_name(name)
	return rid if rid != "" and Catalog.item(rid).get("cls", "") == "fish" else ""

static func _windows(hours: Array) -> Array:
	var out: Array = []
	for h in hours:
		var a := int(h[0]); var b := int(h[1])
		if a == 0 and b >= 24: return [[0, 1440]]
		if b <= 24: out.append([a * 60, b * 60])
		else:
			out.append([a * 60, 1440]); out.append([0, (b - 24) * 60])
	return out

static func load_default() -> Dictionary:
	if not _cache.is_empty(): return {"ok": true, "errors": [], "configuration": _cache.duplicate(true)}
	var prepared = prepare_configuration()
	if prepared.ok: _cache = prepared.configuration.duplicate(true)
	return prepared

static func prepare_configuration(_a: Variant = null, _b: Variant = null) -> Dictionary:
	if not Catalog.ok(): return _failure(Catalog.errors())
	var doc: Dictionary = Catalog.doc()
	var configuration = {"schema_version": 2, "purpose": PURPOSE, "source": {"relative_file": "config/items_v2.json"},
		"species": {}, "ordered_ids": [], "bindings": {"fish": {}, "item": {}}, "enabled_species": [], "map_gates": {}, "runtime_changes_applied": false,
		"policies": {"weights": "stars_10_7_4_2_1", "authority": "host_only_context_selection_length_and_settlement", "time": "clock_minutes_0_to_1559_modulo_1440_end_exclusive",
			"source": "config/items_v2.json（开发定，用户 2026-11-09 授权）"}}
	var keys = doc.items.keys()
	keys.sort()
	for key in keys:
		var e: Dictionary = doc.items[key]
		if e.cls != "fish" or not e.get("fish") is Dictionary: continue
		var f: Dictionary = e.fish
		var id: String = e.rid
		var style_name := ""
		for k in STYLES:
			if k == str(f.style): style_name = k
		if style_name == "": return _failure(["invalid_fish_style:" + key])
		var ecology = {"locations_any": f.waters.duplicate(), "seasons_any": f.seasons.duplicate(), "weather_any": WEATHER_OF.get(str(f.weather), WEATHER).duplicate(),
			"minute_windows_any": _windows(f.hours), "dimensions": "AND", "window_boundary": "start_inclusive_end_exclusive"}
		if f.has("spot"): ecology["area"] = str(f.spot)
		if f.has("day"): ecology["day_of_season"] = int(f.day)
		configuration.species[id] = {"id": id, "content_id": Catalog.content_id(id), "name": e.name, "original_name": e.name, "reference_id": "items_v2:" + key,
			"raw_fields": {"性格": style_name}, "ecology": ecology, "engine_style": STYLES[style_name], "difficulty_stars": int(f.stars),
			"source_sale_price": int(e.get("price", 0)), "source_size_cm_range": [int(f.size_cm[0]), int(f.size_cm[1])], "encounter_weight": STAR_WEIGHTS[clampi(int(f.stars), 1, 5) - 1],
			"farm_habitat_supported": "pond" in f.waters or "river" in f.waters}
		configuration.ordered_ids.append(id)
		configuration.bindings.fish[id] = Catalog.content_id(id)
		configuration.bindings.item[id] = Catalog.content_id(id)
	if configuration.ordered_ids.is_empty(): return _failure(["no_fish"])
	return {"ok": true, "errors": [], "configuration": configuration}

## 结构检查（不重算整张表）：每条鱼都在、有出没条件和性格。
static func validate_configuration(configuration: Dictionary) -> Array:
	# 和总表算出来的完全一样才算数（改了价格、条件之类的拒绝）；没有缓存时只做结构检查。
	if not _cache.is_empty(): return [] if configuration == _cache else ["configuration_not_catalog_derived"]
	if configuration.get("purpose") != PURPOSE or not configuration.get("species") is Dictionary or not configuration.get("ordered_ids") is Array: return ["invalid_prepared_header"]
	if configuration.species.size() != configuration.ordered_ids.size() or configuration.species.is_empty(): return ["invalid_prepared_species"]
	for id in configuration.ordered_ids:
		var s: Variant = configuration.species.get(id)
		if not s is Dictionary or not s.get("ecology") is Dictionary or not s.get("engine_style") in FishingSession.STYLES or not _integer(s.get("difficulty_stars"), 1, 5): return ["invalid_species:" + str(id)]
	return []

static func _context_errors(context: Dictionary, configuration: Dictionary) -> Array:
	if not LOCATIONS.has(context.get("location")) or not SEASON_IDS.has(context.get("season")) or not WEATHER.has(context.get("weather")) or not _integer(context.get("minute"), 0, 1559): return ["invalid_or_unknown_ecology_context"]
	for key in ["available_locations", "enabled_species"]:
		if not context.get(key, []) is Array: return ["invalid_host_allowlist:" + key]
		var seen: Array = []
		for value in context.get(key, []):
			if not value is String or seen.has(value): return ["invalid_host_allowlist:" + key]
			if key == "available_locations" and not LOCATIONS.has(value): return ["unknown_host_location"]
			if key == "enabled_species" and not configuration.species.has(value): return ["unknown_host_species"]
			seen.append(value)
	if not context.get("verified_gates", {}) is Dictionary: return ["invalid_verified_gates"]
	return []

## 这片水、这个季节、天气、时刻（还有特别的地图和日子）能钓到的鱼，按表里的顺序。
static func candidate_pool(configuration: Dictionary, context: Dictionary) -> Dictionary:
	var errors = validate_configuration(configuration)
	if not errors.is_empty(): return _failure(errors)
	errors = _context_errors(context, configuration)
	if not errors.is_empty(): return _failure(errors)
	var habitat: Array = []
	var candidates: Array = []
	var blocked: Dictionary = {}
	var minute = int(context.minute) % 1440
	var day_of_season = (int(context.get("day", 1)) - 1) % 28 + 1
	for id in configuration.ordered_ids:
		var ecology: Dictionary = configuration.species[id].ecology
		if not ecology.locations_any.has(context.location) or not ecology.seasons_any.has(context.season) or not ecology.weather_any.has(context.weather): continue
		if ecology.has("area") and str(context.get("area", "")) != ecology.area: continue
		if ecology.has("day_of_season") and day_of_season != int(ecology.day_of_season): continue
		var time_matches := false
		for window in ecology.minute_windows_any:
			if minute >= window[0] and minute < window[1]: time_matches = true
		if not time_matches: continue
		habitat.append(id)
		var reasons: Array = []
		if not context.get("available_locations", []).has(context.location): reasons.append("map_access_not_confirmed")
		if not context.get("enabled_species", []).has(id): reasons.append("species_not_explicitly_enabled")
		if reasons.is_empty(): candidates.append(id)
		else: blocked[id] = reasons
	return {"ok": true, "errors": [], "habitat_candidate_ids": habitat, "candidate_ids": candidates,
		"blocked": blocked, "weights": null, "random_selection_performed": false, "runtime_changes_applied": false}

## Caller supplies a labelled tuning profile; the species' own style always wins.
static func prepare_session_config(configuration: Dictionary, id: String, tuning: Dictionary) -> Dictionary:
	var errors = validate_configuration(configuration)
	if not errors.is_empty(): return _failure(errors)
	if not configuration.species.has(id): return _failure(["unknown_species"])
	if not tuning.get("id") is String or tuning.id.strip_edges().is_empty() or tuning.get("status") != "provisional_test_tuning" or not tuning.get("notes") is String or tuning.notes.strip_edges().is_empty() or not tuning.get("engine_config") is Dictionary: return _failure(["explicit_provisional_tuning_required"])
	var config: Dictionary = tuning.engine_config.duplicate(true)
	var style: String = configuration.species[id].engine_style
	for key in config:
		if key != "style" and key != "tease_count" and not FishingSession.NUMBERS.has(key): return _failure(["unknown_engine_parameter:" + str(key)])
	if config.has("style") and config.style != style: return _failure(["source_behavior_cannot_be_overridden"])
	config.style = style
	var engine_errors = FishingSession.validate_config(config)
	if not engine_errors.is_empty(): return _failure(Array(engine_errors))
	return {"ok": true, "errors": [], "species_id": id, "content_id": configuration.species[id].content_id,
		"config": config, "tuning": {"id": tuning.id, "status": tuning.status, "notes": tuning.notes},
		"source_behavior": configuration.species[id].raw_fields["性格"], "measured_size_cm": null,
		"eligibility_checked": false, "runtime_changes_applied": false}

static func current_farm_support(configuration: Dictionary) -> Dictionary:
	var errors = validate_configuration(configuration)
	if not errors.is_empty(): return _failure(errors)
	var supported: Array = []
	var deferred: Array = []
	for id in configuration.ordered_ids:
		if configuration.species[id].farm_habitat_supported: supported.append(id)
		else: deferred.append(id)
	return {"ok": true, "source_location": "pond", "farm_habitat_ids": supported, "requires_other_map_ids": deferred,
		"available_condition_inputs": ["season", "weather", "minute"], "enabled_species": [], "runtime_changes_applied": false}
