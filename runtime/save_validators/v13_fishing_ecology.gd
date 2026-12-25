extends RefCounted
## Preparation only: never selects a fish, rolls a length, grants an unlock or settles loot.
## Source facts, host eligibility and caller-supplied provisional engine tuning stay separate.
const REFERENCE_PATH = "res://config/reference_catalog.json"
const REGISTRY_PATH = "res://config/content_registry.json"
const SOURCE_FILE = "farm_game/docs/游戏档案.md"
const SOURCE_SHA256 = "1d439ce10a53ffdf10470a42d25485090237016002374035c9418f362b3aee61"
# Original lines 637..668 were checked byte-for-byte against both catalogs.
const ROWS_SHA256 = "cefa144ca3d8a824c90859ad6ea8a746def73a64e0b1b4a1bbd415572c0c4914"
const Registry = preload("../content_registry.gd")
const FishingSession = preload("v13_fishing_session.gd")
const SOURCE_NAMES = ["鲤鱼", "鲫鱼", "泥鳅", "金鱼", "鲈鱼", "鳟鱼", "鲶鱼", "鳗鱼", "锦鲤", "溪石斑", "金鳞鱼", "盲鱼", "穴鳗", "香鱼", "鳑鲏", "小龙虾", "水晶鱼", "雅罗鱼", "狐火鱥", "雀鳝", "萤光泥鳅", "虾虎鱼", "岩鱼", "青鳉", "月鲤", "公鱼", "河鲀", "龙神带鱼", "鲑鱼", "乌鳢", "鲟鱼", "山女鳟"]
const HEADERS = ["鱼", "地点", "季节", "时间", "天气", "难度", "性格", "尺寸(cm)", "售价"]
const SEASONS = {"春": "spring", "夏": "summer", "秋": "autumn", "冬": "winter"}
const WEATHER = ["sun", "rain", "storm", "snow", "hail", "wind", "fog"]
const STYLES = {"耐力型": "endurance", "猛冲型": "rush", "狡猾型": "cunning"}
const LOCATIONS = ["农场与田野", "海岸与鱼塘", "虫鸣森林", "深杉森林", "泉水神社", "青叶溪谷", "山中湖泊", "地下水脉洞窟", "试炼之窟", "居民巷"]
const PURPOSE = "prepared_fishing_ecology_not_runtime_pool"
const MAP_EVIDENCE = {
	66: "浅水（岸边一圈）可以走，深水不能走。青叶溪谷的 3 个入口要等修桥；地下水脉洞窟要用虫神庙宝物殿找到的石钥匙打开溪谷的石门。",
	558: "完成虫神庙第一层祭坛后，祭坛下的石门打开。共 100 层，每层随机生成：敲碎石头找往下的梯子。每 5 层是休息点（下次可以从庙里直接下到那一层），每 10 层有虫神派来的考验者，斗虫赢了才能继续。体力耗尽会被送回地面。第 100 层是终点。"
}

static func _failure(errors: Array) -> Dictionary:
	return {"ok": false, "errors": errors}

static func canonical_id(name: String) -> String:
	return "content:fish:" + ("fish\u001f" + name).sha256_text().substr(0, 20)

## Preserve existing cloud carp saves. All other IDs reuse the frozen presentation registry.
## These are adapter IDs, NOT recovered original internal IDs; never derive from a display rename.
static func species_id(name: String) -> String:
	if not SOURCE_NAMES.has(name): return ""
	return "fish" if name == "鲤鱼" else canonical_id(name)

static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == floor(value) and value >= low and value <= high

static func _evidence(line: int) -> Dictionary:
	return {"relative_file": SOURCE_FILE, "sha256": SOURCE_SHA256, "line": line, "raw_text": MAP_EVIDENCE[line]}

static func _map_gates() -> Dictionary:
	# Adapter gate names are deliberately distinct from unavailable original unlock IDs.
	return {
		"青叶溪谷": {"required_host_gates": ["bridge_repaired"], "original_unlock_id": null, "source": _evidence(66)},
		"地下水脉洞窟": {"required_host_gates": ["waterway_stone_gate_open"], "original_unlock_id": null, "source": _evidence(66)},
		"试炼之窟": {"required_host_gates": ["temple_first_altar_complete"], "original_unlock_id": null, "source": _evidence(558)}
	}

static func _ecology(raw: Dictionary) -> Dictionary:
	var locations: Array = []
	for token in str(raw.get("地点", "")).split("、"):
		if not LOCATIONS.has(token) or locations.has(token): return {}
		locations.append(token)
	var seasons: Array = []
	for token in str(raw.get("季节", "")).split("、"):
		if not SEASONS.has(token) or seasons.has(SEASONS[token]): return {}
		seasons.append(SEASONS[token])
	var windows: Array = []
	match raw.get("时间"):
		"全天": windows = [[0, 1440]]
		"9~17 点": windows = [[540, 1020]]
		"6~20 点": windows = [[360, 1200]]
		"6~10 点": windows = [[360, 600]]
		"18~2 点": windows = [[1080, 1440], [0, 120]]
		_: return {}
	var weather: Array = []
	match raw.get("天气"):
		"任意": weather = WEATHER.duplicate()
		"雨": weather = ["rain"] # Do not silently broaden rain to storm/snow/fog.
		_: return {}
	return {"locations_any": locations, "seasons_any": seasons, "weather_any": weather,
		"minute_windows_any": windows, "dimensions": "AND", "window_boundary": "start_inclusive_end_exclusive_adapter_policy"}

static func _record_valid(record: Variant, index: int) -> bool:
	if not record is Dictionary: return false
	for key in ["source", "raw_fields", "values"]:
		if not record.get(key) is Dictionary: return false
	var name: String = SOURCE_NAMES[index]
	var raw: Dictionary = record.raw_fields
	var source: Dictionary = record.source
	var values: Dictionary = record.values
	var reference_key = "\u001f".join([SOURCE_FILE, "fish", "", name, ""])
	if record.get("original_name") != name or not record.has("original_internal_id") or record.original_internal_id != null: return false
	if record.get("reference_id") != "source_ref:fish:" + reference_key.sha256_text().substr(0, 20): return false
	if source.get("relative_file") != SOURCE_FILE or source.get("line") != 637 + index or source.get("header_line") != 635 or source.get("section") != "13. 钓鱼" or source.get("headers") != HEADERS: return false
	var cells: Array = []
	for header in HEADERS:
		if not raw.get(header) is String: return false
		cells.append(raw[header])
	if source.get("raw_row") != "| " + " | ".join(cells) + " |" or raw["鱼"] != name or _ecology(raw).is_empty(): return false
	if not STYLES.has(raw["性格"]) or not _integer(values.get("difficulty_stars"), 1, 5) or raw["难度"] != "★".repeat(int(values.difficulty_stars)): return false
	if not _integer(values.get("售价"), 1, 100000) or raw["售价"] != str(int(values["售价"])): return false
	var size: Variant = values.get("size_cm_range")
	if not size is Array or size.size() != 2 or not _integer(size[0], 1, 10000) or not _integer(size[1], int(size[0]), 10000): return false
	return raw["尺寸(cm)"] == "%d~%d" % [size[0], size[1]]

static func validate_sources(reference: Dictionary, registry: Dictionary) -> Array:
	if reference.get("schema_version") != 1 or reference.get("purpose") != "reference_only_not_runtime_balance" or reference.get("source") != {"relative_file": SOURCE_FILE, "sha256": SOURCE_SHA256}: return ["unsupported_reference_source"]
	if registry.get("source") != reference.source: return ["registry_source_mismatch"]
	var errors = Registry.validate(registry)
	if not errors.is_empty(): return ["invalid_registry"] + errors
	if not reference.get("records") is Dictionary or not reference.records.get("fish") is Array or reference.records.fish.size() != 32: return ["requires_exactly_32_fish"]
	var entries: Dictionary = {}
	for entry in registry.entries:
		if entry.category == "fish": entries[entry.id] = entry
	if entries.size() != 32: return ["requires_exactly_32_registry_fish"]
	var rows: Array = []
	for i in 32:
		var record: Variant = reference.records.fish[i]
		if not _record_valid(record, i): return ["invalid_source_row:%d" % (637 + i)]
		rows.append(record.source.raw_row)
		var entry: Dictionary = entries.get(canonical_id(record.original_name), {})
		var matches := 0
		for evidence in entry.get("source_records", []):
			if evidence.get("reference_id") == record.reference_id:
				if evidence.get("source") != record.source or evidence.get("raw_fields") != record.raw_fields or evidence.get("source_values") != record.values: return ["registry_evidence_mismatch:" + record.original_name]
				matches += 1
		if matches != 1: return ["registry_evidence_missing_or_duplicate:" + record.original_name]
	if "\n".join(rows).sha256_text() != ROWS_SHA256: return ["reviewed_source_rows_changed"]
	if registry.runtime_bindings.get("fish", {}).get("fish") != canonical_id("鲤鱼") or registry.runtime_bindings.get("item", {}).get("fish") != canonical_id("鲤鱼"): return ["existing_carp_binding_changed"]
	return []

static func load_default() -> Dictionary:
	if not FileAccess.file_exists(REFERENCE_PATH) or not FileAccess.file_exists(REGISTRY_PATH): return _failure(["catalog_file_missing"])
	var reference = JSON.parse_string(FileAccess.get_file_as_string(REFERENCE_PATH))
	var registry = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY_PATH))
	if not reference is Dictionary or not registry is Dictionary: return _failure(["catalog_invalid_json"])
	return prepare_configuration(reference, registry)

static func prepare_configuration(reference: Dictionary, registry: Dictionary) -> Dictionary:
	var errors = validate_sources(reference, registry)
	if not errors.is_empty(): return _failure(errors)
	var entries: Dictionary = {}
	for entry in registry.entries: entries[entry.id] = entry
	var configuration = {"schema_version": 1, "purpose": PURPOSE, "source": reference.source.duplicate(true),
		"species": {}, "ordered_ids": [], "bindings": {"fish": {}, "item": {}}, "enabled_species": [],
		"map_gates": _map_gates(), "runtime_changes_applied": false,
		"policies": {"unknown": "null_is_unresolved_not_unrestricted", "weights": "not_supplied_no_implicit_equal_weights",
			"authority": "host_only_context_selection_length_and_settlement", "time": "clock_minutes_0_to_1559_modulo_1440_end_exclusive",
			"quality": "source_rule_preserved_not_implemented_here", "balance": "unbalanced_source_reference_not_final"}}
	for record in reference.records.fish:
		var name: String = record.original_name
		var id = species_id(name)
		var content_id = canonical_id(name)
		var entry: Dictionary = entries[content_id]
		configuration.species[id] = {"id": id, "content_id": content_id, "name": name, "original_name": name,
			"original_internal_id": null, "reference_id": record.reference_id, "source": record.source.duplicate(true),
			"raw_fields": record.raw_fields.duplicate(true), "source_values": record.values.duplicate(true),
			"asset_key": entry.asset_key, "asset_path": entry.asset_path, "placeholder": entry.placeholder.duplicate(true),
			"ecology": _ecology(record.raw_fields), "engine_style": STYLES[record.raw_fields["性格"]],
			"difficulty_stars": int(record.values.difficulty_stars), "source_sale_price": int(record.values["售价"]),
			"source_size_cm_range": record.values.size_cm_range.duplicate(), "measured_size_cm": null,
			"size_distribution": null, "rarity": null, "encounter_weight": null, "numeric_behavior": null,
			"species_specific_unlock": null, "species_specific_unlock_status": "not_specified_not_proof_unlocked",
			"runtime_map_bindings": null, "spawn_enabled": false,
			"farm_habitat_supported": _ecology(record.raw_fields).locations_any.has("农场与田野"),
			"support_reason": "farm_habitat_only_host_opt_in_required" if _ecology(record.raw_fields).locations_any.has("农场与田野") else "requires_other_source_map_not_current_farm"}
		configuration.ordered_ids.append(id)
		configuration.bindings.fish[id] = content_id
		configuration.bindings.item[id] = content_id
	return {"ok": true, "errors": [], "configuration": configuration}

## Reject altered ecology/identity/unknown fields rather than silently accept broader pools.
static func validate_configuration(configuration: Dictionary) -> Array:
	if configuration.get("schema_version") != 1 or configuration.get("purpose") != PURPOSE or configuration.get("source") != {"relative_file": SOURCE_FILE, "sha256": SOURCE_SHA256}: return ["invalid_prepared_header"]
	if not configuration.get("species") is Dictionary or configuration.species.size() != 32 or not configuration.get("ordered_ids") is Array or configuration.ordered_ids.size() != 32: return ["invalid_prepared_species"]
	if configuration.get("map_gates") != _map_gates() or configuration.get("enabled_species") != [] or configuration.get("runtime_changes_applied") != false: return ["altered_prepared_gates"]
	if not configuration.get("bindings") is Dictionary or not configuration.bindings.get("fish") is Dictionary or not configuration.bindings.get("item") is Dictionary: return ["invalid_bindings"]
	var rows: Array = []
	for i in 32:
		var id = species_id(SOURCE_NAMES[i])
		var entry: Variant = configuration.species.get(id)
		if not entry is Dictionary or configuration.ordered_ids[i] != id: return ["missing_or_reordered_species"]
		var record = {"original_name": entry.get("original_name"), "original_internal_id": entry.get("original_internal_id"), "reference_id": entry.get("reference_id"), "source": entry.get("source"), "raw_fields": entry.get("raw_fields"), "values": entry.get("source_values")}
		if not _record_valid(record, i): return ["invalid_prepared_source:" + id]
		rows.append(entry.source.raw_row)
		var content_id = canonical_id(SOURCE_NAMES[i])
		if entry.get("id") != id or entry.get("name") != SOURCE_NAMES[i] or entry.get("content_id") != content_id or entry.get("asset_key") != content_id.replace(":", "/") or configuration.bindings.fish.get(id) != content_id or configuration.bindings.item.get(id) != content_id: return ["invalid_prepared_identity:" + id]
		if entry.get("ecology") != _ecology(entry.raw_fields) or entry.get("engine_style") != STYLES[entry.raw_fields["性格"]] or entry.get("source_sale_price") != entry.source_values["售价"] or entry.get("difficulty_stars") != entry.source_values.difficulty_stars or entry.get("source_size_cm_range") != entry.source_values.size_cm_range: return ["altered_source_adaptation:" + id]
		for unknown in ["original_internal_id", "measured_size_cm", "size_distribution", "rarity", "encounter_weight", "numeric_behavior", "species_specific_unlock", "runtime_map_bindings"]:
			if not entry.has(unknown) or entry[unknown] != null: return ["invented_source_value:" + id + ":" + unknown]
		var reason = "farm_habitat_only_host_opt_in_required" if entry.ecology.locations_any.has("农场与田野") else "requires_other_source_map_not_current_farm"
		if entry.get("support_reason") != reason: return ["altered_support_reason:" + id]
		if entry.get("spawn_enabled") != false or entry.get("species_specific_unlock_status") != "not_specified_not_proof_unlocked" or entry.get("farm_habitat_supported") != entry.ecology.locations_any.has("农场与田野"): return ["altered_species_gate:" + id]
	if "\n".join(rows).sha256_text() != ROWS_SHA256: return ["reviewed_source_rows_changed"]
	return []

static func _context_errors(context: Dictionary, configuration: Dictionary) -> Array:
	if not LOCATIONS.has(context.get("location")) or not SEASONS.values().has(context.get("season")) or not WEATHER.has(context.get("weather")) or not _integer(context.get("minute"), 0, 1559): return ["invalid_or_unknown_ecology_context"]
	for key in ["available_locations", "enabled_species"]:
		if not context.get(key, []) is Array: return ["invalid_host_allowlist:" + key]
		var seen: Array = []
		for value in context.get(key, []):
			if not value is String or seen.has(value): return ["invalid_host_allowlist:" + key]
			if key == "available_locations" and not LOCATIONS.has(value): return ["unknown_host_location"]
			if key == "enabled_species" and not configuration.species.has(value): return ["unknown_host_species"]
			seen.append(value)
	if not context.get("verified_gates", {}) is Dictionary: return ["invalid_verified_gates"]
	for value in context.get("verified_gates", {}).values():
		if not value is bool: return ["non_boolean_verified_gate"]
	return []

## Unweighted deterministic IDs in source order. Alternatives within a dimension are OR;
## location AND season AND weather AND one exact time window must all match.
## Habitat candidates are explicitly NOT an enabled runtime pool. The host must also opt in
## to each species, map access and source map gate; UI assertions are not authority.
static func candidate_pool(configuration: Dictionary, context: Dictionary) -> Dictionary:
	var errors = validate_configuration(configuration)
	if not errors.is_empty(): return _failure(errors)
	errors = _context_errors(context, configuration)
	if not errors.is_empty(): return _failure(errors)
	var habitat: Array = []
	var candidates: Array = []
	var blocked: Dictionary = {}
	var minute = int(context.minute) % 1440
	for id in configuration.ordered_ids:
		var ecology: Dictionary = configuration.species[id].ecology
		if not ecology.locations_any.has(context.location) or not ecology.seasons_any.has(context.season) or not ecology.weather_any.has(context.weather): continue
		var time_matches := false
		for window in ecology.minute_windows_any:
			if minute >= window[0] and minute < window[1]: time_matches = true
		if not time_matches: continue
		habitat.append(id)
		var reasons: Array = []
		if not context.get("available_locations", []).has(context.location): reasons.append("map_access_not_confirmed")
		if not context.get("enabled_species", []).has(id): reasons.append("species_not_explicitly_enabled")
		for gate in configuration.map_gates.get(context.location, {}).get("required_host_gates", []):
			if context.get("verified_gates", {}).get(gate) != true: reasons.append("unmet_host_gate:" + gate)
		if reasons.is_empty(): candidates.append(id)
		else: blocked[id] = reasons
	return {"ok": true, "errors": [], "habitat_candidate_ids": habitat, "candidate_ids": candidates,
		"blocked": blocked, "weights": null, "random_selection_performed": false, "runtime_changes_applied": false}

## Numeric values are never inferred from difficulty stars, price, fish name or size.
## Caller must supply a complete, labelled and replaceable tuning profile. This validates
## engine legality only; it does not authorize an encounter or prove the balance is fun.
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
	return {"ok": true, "source_location": "农场与田野", "farm_habitat_ids": supported, "requires_other_map_ids": deferred,
		"available_condition_inputs": ["season", "weather", "minute"], "enabled_species": [], "runtime_changes_applied": false,
		"note": "farm habitat match is not live integration; map access and species opt-in still required"}
