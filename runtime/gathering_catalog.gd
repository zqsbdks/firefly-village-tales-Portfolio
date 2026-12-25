extends RefCounted
## Source-grounded preparation only: no RNG, drops, world/inventory/save mutations.
## Query success means well-formed assessment, NEVER permission or a committed action.
const REGISTRY_PATH = "res://config/content_registry.json"
const SOURCE_FILE = "farm_game/docs/游戏档案.md"
const SOURCE_SHA256 = "1d439ce10a53ffdf10470a42d25485090237016002374035c9418f362b3aee61"
const OBJECT_ROWS_SHA256 = "389dab0f1a81994890d07e7cf147602a446141a9a30af82e25de2b621d6ce9f8"
const SOURCE_LINES = {
	5: "> 数值都还没平衡过（按计划以后统一调）。",
	39: "- **体力**：上限 100（料理、心愿、剧情奖励能提高）。锄头/斧头/镐子/钓竿每次 2 点，水壶/捕虫网 1 点。睡觉回满。体力一旦耗尽，当天移动速度降至原来的 30%，恢复体力也不解除，次日醒来解除；该状态随存档保存。料理和部分野生物产可以吃来回体力。",
	190: "| 树 | 斧头 | 普通 | 8 | 木材 4~7、纤维 0~2 |",
	191: "| 石头 | 镐子 | 普通 | 3 | 石头 1~3、化石 0~1 |",
	192: "| 铜矿 | 镐子 | 普通 | 5 | 铜矿石 1~2、石头 0~1 |",
	193: "| 铁矿 | 镐子 | 铜 | 8 | 铁矿石 1~2 |",
	194: "| 杂草 | 任意 | 普通 | 1 | 纤维 0~1 |",
	195: "| 树桩 | 斧头 | 普通 | 6 | 木材 3~5 |",
	196: "| 枯萎的作物 | 任意 | 普通 | 1 | — |",
	197: "| 金矿 | 镐子 | 铁 | 10 | 金矿石 1~2 |",
	198: "| 宝石矿 | 镐子 | 普通 | 6 | 宝石 1~1、石头 1~2 |",
	199: "| 锡矿 | 镐子 | 普通 | 5 | 锡矿石 1~2 |",
	200: "| 银矿 | 镐子 | 锡 | 10 | 银矿石 1~2 |",
	201: "| 铂矿 | 镐子 | 银 | 14 | 铂矿石 1~2 |",
	202: "| 晶洞 | 镐子 | 普通 | 7 | 矿物 1~2 |",
	203: "| 煤矿 | 镐子 | 普通 | 4 | 煤 1~3 |",
	204: "| 果树 | 斧头 | 普通 | 10 | 木材 8~12 |",
	205: "| 雷击焦木 | 斧头 | 普通 | 4 | 木炭 2~4、雷击木 1~2 |",
	542: "工具：锄头、水壶、斧头、镐子、捕虫网、钓竿。在老铁铁匠铺按顺序升级（完成老铁的心愿后打八折）。",
	546: "| 普通 | — | — | 1 | 20 | — |",
	547: "| 铜 | 2000G | 铜矿石×5 | 2 | 30 | — |",
	548: "| 锡 | 3500G | 锡矿石×5 | 3 | 40 | — |",
	549: "| 铁 | 5000G | 铁矿石×5 | 4 | 50 | — |",
	550: "| 银 | 8000G | 银矿石×5 | 5 | 60 | — |",
	551: "| 金 | 12000G | 金矿石×5 | 7 | 75 | 完成老铁的 4 星心愿 |",
	552: "| 铂 | 20000G | 铂矿石×5 | 3×3 | 90 | 到过试炼之窟第 60 层 |",
	553: "",
	554: "斧头、镐子每级力量 +1；捕虫网每级成功率 +5%；钓竿每级让搏鱼时张力涨得慢 6%、收线更快、提竿时间更长，钓到大鱼的概率也提高。",
	684: "  - **翻石块**：野外和矿洞地上的小石块（每天换一批），空手按 E 翻开（1 点体力），50% 藏着虫；虫跳出来后 5 秒内用网捉，成功率 +20%，不捉就跑了。没虫时偶尔捡到石头。",
	685: "  - **摇树**：空手对着树按 E（2 点体力，每棵树每天一次），35% 掉下虫（夏天 18 点后 60%），捉法同翻石块。",
	687: "  - **割草**：割掉杂草时 15% 蹦出一只虫，捉法同翻石块。",
	1172: "**工具（6）**：锄头、水壶、斧头、镐子、捕虫网、钓竿",
	1178: "**材料（47）**：木材 2G、石头 2G、纤维 1G、铜矿石 15G、铁矿石 30G、金矿石 60G、锡矿石 20G、银矿石 45G、铂矿石 120G、煤 15G、木炭 35G、雷击木 90G、风吹来的垃圾 1G、竹竿 15G、蜡烛头 20G、黏土 10G、铜锭 60G、棉桃 30G、玻璃片 30G、金锭 240G、麻绳 25G、铁合页 45G、铁锭 110G、皮革 50G、弹簧 40G、蓝染料 60G、红染料 60G、生丝 120G、沙袋 8G、钢钉 20G、石粉 10G、树脂 25G、木板 12G、毛线 150G、手巾 40G、空瓶 5G、空罐 5G、祭典纪念币 50G、包袱 60G、刻着水纹的石钥匙、修理工具包 80G、缝衣针 10G、草帽 120G、木屐 90G、铁皮饭盒 70G、旧车票、饲料 10G",
}
# Adapter keys and zero-based levels are NOT recovered original engine IDs.
const TOOL_NAMES = {"hoe":"锄头", "watering_can":"水壶", "axe":"斧头", "pickaxe":"镐子", "net":"捕虫网", "rod":"钓竿"}
const STAMINA = {"hoe":2, "watering_can":1, "axe":2, "pickaxe":2, "net":1, "rod":2}
const LEVEL_NAMES = ["普通", "铜", "锡", "铁", "银", "金", "铂"]
const PREPARED_INTERACTIONS = ["tree", "rock", "weeds"]
# id, name, category, source line. Numerical rules are parsed from pinned source rows.
const OBJECTS = [
	["tree", "树", "wild_tree", 190], ["rock", "石头", "world_object", 191],
	["copper_ore", "铜矿", "world_object", 192], ["iron_ore", "铁矿", "world_object", 193],
	["weeds", "杂草", "world_object", 194], ["stump", "树桩", "world_object", 195],
	["withered_crop", "枯萎的作物", "world_object", 196], ["gold_ore", "金矿", "world_object", 197],
	["gem_ore", "宝石矿", "world_object", 198], ["tin_ore", "锡矿", "world_object", 199],
	["silver_ore", "银矿", "world_object", 200], ["platinum_ore", "铂矿", "world_object", 201],
	["geode", "晶洞", "world_object", 202], ["coal_ore", "煤矿", "world_object", 203],
	["fruit_tree", "果树", "world_object", 204], ["lightning_charred_wood", "雷击焦木", "world_object", 205],
]
const MATERIALS = ["木材", "石头", "纤维", "铜矿石", "铁矿石", "金矿石", "锡矿石", "银矿石", "铂矿石", "煤", "木炭", "雷击木"]
const UNRESOLVED_POOLS = ["化石", "宝石", "矿物"]
var _configuration: Dictionary = {}

static func _fail(reason: String) -> Dictionary:
	return {"ok":false, "error":reason, "eligible_to_execute":false}

static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= low and value <= high and floor(float(value)) == float(value)

static func _keys(value: Variant, allowed: Array, exact: bool = true) -> bool:
	if not value is Dictionary or (exact and value.size() != allowed.size()): return false
	for key in value:
		if not key is String or not key in allowed: return false
	return true

static func _json_value(value: Variant, depth: int = 0) -> bool:
	if depth > 32: return false
	if value == null or value is String or value is bool or value is int: return true
	if value is float: return is_finite(value)
	if value is Array:
		if value.size() > 10000: return false
		for child in value:
			if not _json_value(child, depth + 1): return false
		return true
	if value is Dictionary:
		if value.size() > 10000: return false
		for key in value:
			if not key is String or not _json_value(value[key], depth + 1): return false
		return true
	return false

static func canonical_id(category: Variant, original_name: Variant) -> String:
	if not category is String or not original_name is String or category.is_empty() or original_name.is_empty(): return ""
	return "content:" + category + ":" + (category + "\u001f" + original_name).sha256_text().substr(0,20)

static func source_evidence(line: Variant) -> Dictionary:
	if not _integer(line,1,2000) or not SOURCE_LINES.has(int(line)): return {}
	return {"relative_file":SOURCE_FILE, "sha256":SOURCE_SHA256, "line":int(line), "raw_text":SOURCE_LINES[int(line)]}

## Optional build-time attestation. The runtime has no dependency on absolute originals paths.
static func validate_source_document(document: Variant) -> Dictionary:
	if not document is String: return _fail("invalid_source_document_type")
	if document.sha256_text() != SOURCE_SHA256: return _fail("source_document_hash_mismatch")
	var lines = document.split("\n")
	for line in SOURCE_LINES:
		if lines.size() < line or lines[line - 1] != SOURCE_LINES[line]: return _fail("source_line_mismatch:" + str(line))
	var rows: PackedStringArray = []
	for line in range(190,206): rows.append(lines[line - 1])
	if "\n".join(rows).sha256_text() != OBJECT_ROWS_SHA256: return _fail("source_rows_hash_mismatch")
	return {"ok":true, "sha256":SOURCE_SHA256, "verified_lines":SOURCE_LINES.size(), "object_rows":16}

static func _cells(line: int) -> Array:
	var result: Array = []
	var parts = SOURCE_LINES[line].split("|")
	for index in range(1,parts.size()-1): result.append(parts[index].strip_edges())
	return result

static func _has_evidence(entry: Dictionary, line: int, row: bool) -> bool:
	for record in entry.source_records:
		if not record is Dictionary or not record.get("source") is Dictionary: continue
		var source = record.source
		if source.get("relative_file") == SOURCE_FILE and source.get("line") == line and source.get("raw_row" if row else "raw_text") == SOURCE_LINES[line]: return true
	return false

## Validate just the linked source/identity slice; this is not a replacement for Registry.validate.
static func _registry_index(registry: Variant) -> Dictionary:
	if not registry is Dictionary or not _json_value(registry): return _fail("invalid_registry_type")
	if registry.get("schema_version") != 1 or registry.get("purpose") != "presentation_registry_not_gameplay_rules": return _fail("invalid_registry_schema")
	if not registry.get("source") is Dictionary or registry.source.get("relative_file") != SOURCE_FILE or registry.source.get("sha256") != SOURCE_SHA256: return _fail("registry_source_mismatch")
	if not registry.get("entries") is Array or not registry.get("runtime_bindings") is Dictionary: return _fail("invalid_registry_collections")
	var entries: Dictionary = {}
	for entry in registry.entries:
		if not entry is Dictionary: return _fail("invalid_registry_entry")
		for field in ["id","name","original_name","category","asset_key","asset_path"]:
			if not entry.get(field) is String: return _fail("invalid_registry_identity")
		if entries.has(entry.id) or entry.id != canonical_id(entry.category,entry.original_name) or entry.name != entry.original_name or entry.asset_key != entry.id.replace(":","/"): return _fail("registry_identity_mismatch")
		if not entry.get("source_records") is Array or not entry.get("runtime_bindings") is Array or not entry.get("placeholder") is Dictionary: return _fail("invalid_registry_metadata")
		entries[entry.id] = entry
	for kind in registry.runtime_bindings:
		if not registry.runtime_bindings[kind] is Dictionary: return _fail("invalid_runtime_bindings")
		for id in registry.runtime_bindings[kind]:
			var target = registry.runtime_bindings[kind][id]
			if not target is String or not entries.has(target) or not entries[target].runtime_bindings.has({"kind":kind,"id":id}): return _fail("dangling_runtime_binding")
	for entry in entries.values():
		for binding in entry.runtime_bindings:
			if not _keys(binding,["kind","id"]) or not binding.kind is String or not binding.id is String: return _fail("invalid_runtime_binding")
			if not registry.runtime_bindings.has(binding.kind) or registry.runtime_bindings[binding.kind].get(binding.id) != entry.id: return _fail("asymmetric_runtime_binding")
	for spec in OBJECTS:
		var id = canonical_id(spec[2],spec[1])
		if not entries.has(id) or not _has_evidence(entries[id],spec[3],true): return _fail("missing_or_changed_object_source:" + spec[0])
	for name in MATERIALS + TOOL_NAMES.values():
		var material = name in MATERIALS
		var id = canonical_id("material" if material else "tool",name)
		if not entries.has(id) or not _has_evidence(entries[id],1178 if material else 1172,false): return _fail("missing_or_changed_item_source:" + name)
	return {"ok":true,"entries":entries}

static func _identity(entry: Dictionary) -> Dictionary:
	var item_ids: Array = []
	for binding in entry.runtime_bindings:
		if binding.kind == "item": item_ids.append(binding.id)
	item_ids.sort()
	return {"content_id":entry.id,"name":entry.name,"asset_key":entry.asset_key,"asset_path":entry.asset_path,
		"placeholder":entry.placeholder.duplicate(true),"existing_item_ids":item_ids,"automatic_registration":false}

static func prepare_configuration(registry: Variant) -> Dictionary:
	var indexed = _registry_index(registry)
	if not indexed.ok: return indexed
	var entries: Dictionary = indexed.entries
	var config = {"schema_version":1,"purpose":"prepared_gathering_catalog_not_runtime_configuration",
		"source":{"relative_file":SOURCE_FILE,"sha256":SOURCE_SHA256,"object_rows_sha256":OBJECT_ROWS_SHA256},
		"balance_status":"source_provisional_unbalanced","balance_source":source_evidence(5),
		"objects":{},"tools":{},"tool_tiers":[],"materials":{},"enabled_resource_points":[],
		"runtime_changes_applied":false,"grant_automatically":false,"contract":interaction_contract()}
	for name in MATERIALS: config.materials[name] = _identity(entries[canonical_id("material",name)])
	for kind in TOOL_NAMES:
		var tool = _identity(entries[canonical_id("tool",TOOL_NAMES[kind])])
		tool.merge({"kind":kind,"adapter_kind_not_original_id":true,"stamina_per_use":STAMINA[kind],"stamina_source":source_evidence(39),
			"base_damage":null,"damage_per_upgrade":1 if kind in ["axe","pickaxe"] else null,"strength_source":source_evidence(554),
			"acquisition_policy":null,"ownership_granted":false,"source":source_evidence(542)})
		config.tools[kind] = tool
	for level in LEVEL_NAMES.size():
		var cells = _cells(546 + level)
		var tier = {"level":level,"name":LEVEL_NAMES[level],"previous_level":null if level == 0 else level-1,
			"source":source_evidence(546 + level),"raw_fields":{"等级":cells[0],"费用":cells[1],"材料":cells[2],"锄头/水壶作用格数":cells[3],"水壶容量":cells[4],"条件":cells[5]},
			"upgrade_money":null if level == 0 else int(cells[1].trim_suffix("G")),"upgrade_material":null,
			"watering_capacity":int(cells[4]),"gold_gate":level == 5,"trial_reached_floor":60 if level == 6 else null,
			"source_condition":cells[5],"condition_event_id":null,"balance_status":"source_provisional_unbalanced"}
		if level > 0:
			var part = cells[2].split("×")
			tier.upgrade_material = {"source_name":part[0],"quantity":int(part[1]),"content_id":canonical_id("material",part[0])}
		config.tool_tiers.append(tier)
	for spec in OBJECTS:
		var cells = _cells(spec[3])
		var item = _identity(entries[canonical_id(spec[2],spec[1])])
		var required_kind = "axe" if cells[1] == "斧头" else "pickaxe" if cells[1] == "镐子" else null
		item.merge({"id":spec[0],"original_internal_id":null,"source":source_evidence(spec[3]),
			"raw_fields":{"物件":cells[0],"工具":cells[1],"最低工具等级":cells[2],"耐久":cells[3],"掉落":cells[4]},
			"tool_requirement":{"kind":required_kind,"source_tool_name":cells[1],"minimum_level":LEVEL_NAMES.find(cells[2]),"empty_hand_eligibility":null},
			"durability":int(cells[3]),"drops":[],"drop_distribution":null,"drop_quality_policy":null,
			"source_locations":null,"runtime_point_bindings":null,"spawn_counts":null,"respawn_policy":null,
			"interaction_contract_prepared":spec[0] in PREPARED_INTERACTIONS,"eligible_to_execute":false,
			"balance_status":"source_provisional_unbalanced"})
		if cells[4] != "—":
			for drop in cells[4].split("、"):
				var parts = drop.split(" ")
				var bounds = parts[1].split("~")
				var pool = parts[0] in UNRESOLVED_POOLS
				item.drops.append({"source_name":parts[0],"minimum":int(bounds[0]),"maximum":int(bounds[1]),
					"content_id":null if pool else canonical_id("material",parts[0]),"kind":"unresolved_pool" if pool else "material",
					"existing_item_ids":[] if pool else config.materials[parts[0]].existing_item_ids.duplicate(),"probability_distribution":null,"pool_members":null,"quality_policy":null})
		config.objects[spec[0]] = item
	return {"ok":true,"configuration":config}

static func validate_configuration(configuration: Variant, registry: Variant) -> Dictionary:
	if not configuration is Dictionary or not _json_value(configuration): return _fail("invalid_configuration_type")
	var expected = prepare_configuration(registry)
	if not expected.ok: return expected
	return {"ok":true} if configuration == expected.configuration else _fail("configuration_not_source_derived")

static func interaction_contract() -> Dictionary:
	return {"status":"prepared_not_host_integrated","scope":PREPARED_INTERACTIONS.duplicate(),
		"trusted_host_facts":["tool_ownership","tool_kind","tool_level","tool_damage_policy","resource_point_identity","resource_remaining_durability","range","activity_free","stamina","inventory_capacity"],
		"persisted_point_fields":["point_id","object_kind","map_id","position","remaining_durability","exhausted","generation_policy_version","drop_seed_or_fixed_result","parent_receipt_id"],
		"schema_status":"proposed_adapter_contract_not_original_save_schema",
		"atomic_fields":["stamina","durability","exhausted","drops","gathering_event","parent_receipt"],
		"retry_policy":"same_point_same_outcome; failed_capacity_or_commit_changes_nothing; no_reroll",
		"refresh_policy":null,"source_probability_policy":"ranges_are_not_uniform_distributions",
		"special_object_policy":"fixed_exploration_trees_and_weather_transformed_objects_require_separate_host_authorization",
		"insect_side_effect":{"weed_cut_escape_chance":0.15,"source":source_evidence(687),"spawn_enabled":false,"required_adapter":"insect_ecology_catalog_and_capture_sources_not_resource_drop"},
		"distinct_interactions":{"rock_flip_source":source_evidence(684),"tree_shake_source":source_evidence(685),"policy":"not_rock_mining_or_tree_chopping"},
		"grant_automatically":false,"can_produce_ledger_bundle":false}

func configure(registry: Variant) -> Dictionary:
	var prepared = prepare_configuration(registry)
	if not prepared.ok: return prepared
	_configuration = prepared.configuration.duplicate(true)
	return {"ok":true,"object_count":_configuration.objects.size(),"prepared_interaction_count":PREPARED_INTERACTIONS.size(),"tool_count":_configuration.tools.size()}

func load_default() -> Dictionary:
	if not FileAccess.file_exists(REGISTRY_PATH): return _fail("registry_file_missing")
	return configure(JSON.parse_string(FileAccess.get_file_as_string(REGISTRY_PATH)))

func snapshot() -> Dictionary:
	return _configuration.duplicate(true)

func resource(id: Variant) -> Dictionary:
	if not id is String or _configuration.is_empty(): return {}
	return _configuration.objects.get(id,{}).duplicate(true)

func tool(kind: Variant) -> Dictionary:
	if not kind is String or _configuration.is_empty(): return {}
	return _configuration.tools.get(kind,{}).duplicate(true)

## Six documented tool kinds only. "任意" does not invent bare-hand or unknown-item damage.
## Facts are derived by a trusted host, not supplied as client authorization claims.
func assess_interaction(id: Variant, equipment: Variant, facts: Variant) -> Dictionary:
	if _configuration.is_empty(): return _fail("not_configured")
	if not id is String or not _configuration.objects.has(id): return _fail("unknown_resource_kind")
	if not id in PREPARED_INTERACTIONS: return _fail("interaction_outside_prepared_scope")
	if not _keys(equipment,["kind","level","owned"]) or not equipment.kind is String or not equipment.kind in TOOL_NAMES or not _integer(equipment.level,0,6) or not equipment.owned is bool: return _fail("invalid_equipment")
	var definition: Dictionary = _configuration.objects[id]
	if not _keys(facts,["in_range","activity_free","remaining_durability","stamina"]) or not facts.in_range is bool or not facts.activity_free is bool or not _integer(facts.remaining_durability,0,definition.durability) or not _integer(facts.stamina,0,1000000000): return _fail("invalid_host_facts")
	var blockers: Array = []
	if not equipment.owned: blockers.append("tool_not_owned")
	if definition.tool_requirement.kind != null and definition.tool_requirement.kind != equipment.kind: blockers.append("wrong_tool_kind")
	if equipment.level < definition.tool_requirement.minimum_level: blockers.append("tool_level_too_low")
	if not facts.in_range: blockers.append("out_of_range")
	if not facts.activity_free: blockers.append("activity_busy")
	if facts.remaining_durability == 0: blockers.append("resource_exhausted")
	var stamina: int = STAMINA[equipment.kind]
	if facts.stamina < stamina: blockers.append("insufficient_stamina")
	var unresolved = ["base_tool_damage","drop_distribution","drop_quality_policy","resource_point_and_map_binding","spawn_and_respawn_policy","inventory_capacity","atomic_host_commit"]
	if _configuration.tools[equipment.kind].existing_item_ids.is_empty(): unresolved.append("runtime_tool_item_binding")
	for drop in definition.drops:
		if drop.kind == "unresolved_pool": unresolved.append("drop_pool:" + drop.source_name)
		elif drop.existing_item_ids.is_empty(): unresolved.append("runtime_drop_item_binding:" + drop.source_name)
	if id == "weeds": unresolved.append("insect_escape_side_effect_adapter")
	return {"ok":true,"resource_id":id,"scope":"known_source_and_host_fact_checks_only",
		"known_constraints_match":blockers.is_empty(),"eligible_to_execute":false,"blockers":blockers,"unresolved":unresolved,
		"stamina_per_use":stamina,"base_damage":null,"damage":null,
		"strength_bonus_from_upgrades":int(equipment.level) if equipment.kind in ["axe","pickaxe"] else null,
		"drop_ranges":definition.drops.duplicate(true),"source":definition.source.duplicate(true),"grant_automatically":false}
