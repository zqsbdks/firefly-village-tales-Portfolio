extends SceneTree
const Catalog = preload("res://runtime/gathering_catalog.gd")
const Economy = preload("res://runtime/economy_rules.gd")
var checks = 0
var failures = 0
var registry: Dictionary = {}
var catalog
var configuration: Dictionary = {}
const ROWS = [
	["tree","树",190,"axe",0,8,[["木材",4,7],["纤维",0,2]]],
	["rock","石头",191,"pickaxe",0,3,[["石头",1,3],["化石",0,1]]],
	["copper_ore","铜矿",192,"pickaxe",0,5,[["铜矿石",1,2],["石头",0,1]]],
	["iron_ore","铁矿",193,"pickaxe",1,8,[["铁矿石",1,2]]],
	["weeds","杂草",194,null,0,1,[["纤维",0,1]]],
	["stump","树桩",195,"axe",0,6,[["木材",3,5]]],
	["withered_crop","枯萎的作物",196,null,0,1,[]],
	["gold_ore","金矿",197,"pickaxe",3,10,[["金矿石",1,2]]],
	["gem_ore","宝石矿",198,"pickaxe",0,6,[["宝石",1,1],["石头",1,2]]],
	["tin_ore","锡矿",199,"pickaxe",0,5,[["锡矿石",1,2]]],
	["silver_ore","银矿",200,"pickaxe",2,10,[["银矿石",1,2]]],
	["platinum_ore","铂矿",201,"pickaxe",4,14,[["铂矿石",1,2]]],
	["geode","晶洞",202,"pickaxe",0,7,[["矿物",1,2]]],
	["coal_ore","煤矿",203,"pickaxe",0,4,[["煤",1,3]]],
	["fruit_tree","果树",204,"axe",0,10,[["木材",8,12]]],
	["lightning_charred_wood","雷击焦木",205,"axe",0,4,[["木炭",2,4],["雷击木",1,2]]],
]

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ",label)

func tool(kind: String = "axe", level: int = 0) -> Dictionary:
	return {"kind":kind,"level":level,"owned":true}

func facts(hp: int = 8) -> Dictionary:
	return {"in_range":true,"activity_free":true,"remaining_durability":hp,"stamina":100}

func test_sources() -> void:
	check(configuration.source.sha256 == "1d439ce10a53ffdf10470a42d25485090237016002374035c9418f362b3aee61","pinned authoritative source hash")
	var source_path = OS.get_environment("GATHERING_SOURCE_DOCUMENT")
	if source_path.is_empty(): source_path = "/workspace/shared/game_design_source_20261027/originals/farm_game/docs/游戏档案.md"
	if FileAccess.file_exists(source_path):
		var text = FileAccess.get_file_as_string(source_path)
		var verified = Catalog.validate_source_document(text)
		check(verified.ok and verified.object_rows == 16,"original bytes and every pinned source line verified")
		check(not Catalog.validate_source_document(text + " ").ok,"changed original bytes rejected")
		check(not Catalog.validate_source_document(text.replace("木材 4~7","木材 4~8")).ok,"changed drop row rejected")
		print("Original source SHA-256 and ", verified.get("verified_lines",0), " exact lines verified.")
	else:
		check(OS.get_environment("GATHERING_SOURCE_DOCUMENT").is_empty(),"explicit source attestation path must exist")
		print("Original source file unavailable: portable tests verify embedded row digest; external attestation not run.")
	var rows: PackedStringArray = []
	for line in range(190,206): rows.append(Catalog.source_evidence(line).raw_text)
	check("\n".join(rows).sha256_text() == Catalog.OBJECT_ROWS_SHA256,"all16 embedded rows digest")
	check(configuration.objects.size() == 16 and configuration.tools.size() == 6 and configuration.tool_tiers.size() == 7,"exact source counts")
	for row in ROWS:
		var item = catalog.resource(row[0])
		check(item.name == row[1] and item.source.line == row[2],"name and source line " + row[0])
		check(item.tool_requirement.kind == row[3] and item.tool_requirement.minimum_level == row[4] and item.durability == row[5],"tool level durability " + row[0])
		check(item.original_internal_id == null and item.tool_requirement.empty_hand_eligibility == null,"unknown original ID and bare hand rule " + row[0])
		check(item.source_locations == null and item.runtime_point_bindings == null and item.spawn_counts == null and item.respawn_policy == null,"no invented placement or respawn " + row[0])
		check(item.drop_distribution == null and item.drop_quality_policy == null and item.balance_status == "source_provisional_unbalanced","unknown distribution and provisional balance " + row[0])
		check(item.drops.size() == row[6].size(),"exact drop count " + row[0])
		for i in row[6].size():
			var drop = item.drops[i]
			check(drop.source_name == row[6][i][0] and drop.minimum == row[6][i][1] and drop.maximum == row[6][i][2],"exact range " + row[0] + str(i))
			check(drop.probability_distribution == null and drop.pool_members == null and drop.quality_policy == null,"unknown distribution pool and quality " + row[0] + str(i))
		check(item.interaction_contract_prepared == (row[0] in ["tree","rock","weeds"]) and not item.eligible_to_execute,"scope not activation " + row[0])
	var costs = [null,2000,3500,5000,8000,12000,20000]
	var ores = [null,"铜矿石","锡矿石","铁矿石","银矿石","金矿石","铂矿石"]
	for level in 7:
		var tier = configuration.tool_tiers[level]
		check(tier.level == level and tier.name == Catalog.LEVEL_NAMES[level] and tier.upgrade_money == costs[level],"source tier order and money " + str(level))
		check(tier.previous_level == (null if level == 0 else level - 1),"sequential upgrade " + str(level))
		if level > 0:
			check(tier.upgrade_material.source_name == ores[level] and tier.upgrade_material.quantity == 5,"source ore cost " + str(level))
		else: check(tier.upgrade_material == null,"ordinary tier is not a free upgrade purchase")
	check(configuration.tool_tiers[5].source_condition == "完成老铁的 4 星心愿" and configuration.tool_tiers[6].trial_reached_floor == 60,"gold wish and platinum reached-depth gates retained")
	for kind in Catalog.TOOL_NAMES:
		var entry = catalog.tool(kind)
		check(entry.name == Catalog.TOOL_NAMES[kind] and entry.stamina_per_use == Catalog.STAMINA[kind],"source tool stamina " + kind)
		check(entry.base_damage == null and entry.acquisition_policy == null and not entry.ownership_granted,"no assumed damage or tool grant " + kind)
		check(entry.damage_per_upgrade == (1 if kind in ["axe","pickaxe"] else null),"strength increment scoped to axe pickaxe " + kind)

func test_identities() -> void:
	check(configuration.objects.tree.content_id == "content:wild_tree:5a632ca8161e325cccef","existing tree content identity")
	check(configuration.objects.rock.content_id == "content:world_object:d5f50327361b7a770fa7","existing rock object identity")
	check(configuration.materials["石头"].content_id == "content:material:a794be2dd5c509e1d876","rock drop distinct material identity")
	check(configuration.objects.weeds.content_id == "content:world_object:3e2e5e9d10947dcf35f5","existing weeds content identity")
	check(configuration.tools.axe.content_id == "content:tool:afa9e167db1c86b721a5" and configuration.tools.pickaxe.content_id == "content:tool:437eff3081e469527545","existing tool identities")
	check(configuration.materials["木材"].existing_item_ids == ["wood"],"active wood ID retained")
	for kind in ["hoe","watering_can","net","rod"]:
		check(configuration.tools[kind].existing_item_ids == [kind],"active item tool binding retained " + kind)
	for kind in ["axe","pickaxe"]:
		check(configuration.tools[kind].existing_item_ids.is_empty(),"missing tool binding exposed not invented " + kind)
	for name in ["石头","纤维"]:
		check(configuration.materials[name].existing_item_ids.is_empty(),"unbound material exposed " + name)
	for item in configuration.objects.values():
		check(item.asset_key == item.content_id.replace(":","/") and item.placeholder.style == "pixel_blocks","reuse placeholder identity " + item.id)
	for id in ["rock","gem_ore","geode"]:
		var found = false
		for drop in configuration.objects[id].drops:
			if drop.kind == "unresolved_pool":
				found = true
				check(drop.content_id == null and drop.existing_item_ids.is_empty(),"generic source pool not aliased to amber or bone " + id)
		check(found,"unresolved pool preserved " + id)

func test_assessment() -> void:
	var input = facts()
	var before = input.duplicate(true)
	var good = catalog.assess_interaction("tree",tool(),input)
	check(good.ok and good.known_constraints_match and not good.eligible_to_execute,"matching source requirements do not authorize gathering")
	check(good.stamina_per_use == 2 and good.damage == null and good.base_damage == null,"known stamina unknown damage")
	check(good.unresolved.has("runtime_tool_item_binding") and good.unresolved.has("runtime_drop_item_binding:纤维"),"required item bindings remain unresolved")
	check(input == before,"assessment leaves host input unchanged")
	check(catalog.assess_interaction("rock",tool("pickaxe"),facts(3)).unresolved.has("drop_pool:化石"),"fossil pool explicitly unresolved")
	for id in ["tree","rock","weeds"]:
		for kind in Catalog.TOOL_NAMES:
			for level in 7:
				var hp: int = configuration.objects[id].durability
				var result = catalog.assess_interaction(id,tool(kind,level),facts(hp))
				var match_kind = id == "weeds" or kind == ("axe" if id == "tree" else "pickaxe")
				check(result.ok and result.known_constraints_match == match_kind,"tool matrix " + id + kind + str(level))
				check(not result.eligible_to_execute and not result.grant_automatically and not result.has("cost") and not result.has("reward") and not result.has("candidate"),"never emits executable transaction " + id + kind + str(level))
				check(result == catalog.assess_interaction(id,tool(kind,level),facts(hp)),"deterministic output " + id + kind + str(level))
				check(result.strength_bonus_from_upgrades == (level if kind in ["axe","pickaxe"] else null),"level increment no base damage invention " + id + kind + str(level))
	var bad_tool = tool(); bad_tool.owned = false
	check(catalog.assess_interaction("tree",bad_tool,facts()).blockers.has("tool_not_owned"),"ownership gate")
	for pair in [["in_range",false,"out_of_range"],["activity_free",false,"activity_busy"],["remaining_durability",0,"resource_exhausted"],["stamina",1,"insufficient_stamina"]]:
		var host = facts(); host[pair[0]] = pair[1]
		var result = catalog.assess_interaction("tree",tool(),host)
		check(not result.known_constraints_match and result.blockers.has(pair[2]),"host gate " + pair[2])
	var weeds = catalog.assess_interaction("weeds",tool("net"),facts(1))
	check(weeds.stamina_per_use == 1 and weeds.unresolved.has("insect_escape_side_effect_adapter"),"any known equipped tool uses own stamina and retains separate weed insect event")
	check(configuration.contract.insect_side_effect.weed_cut_escape_chance == 0.15 and not configuration.contract.insect_side_effect.spawn_enabled,"15percent source weed event not implemented resource drop")
	check(configuration.enabled_resource_points.is_empty() and not configuration.contract.can_produce_ledger_bundle,"catalog has no spawned resources or ledger bundle")
	check(not Catalog.new().assess_interaction("tree",tool(),facts()).ok,"unconfigured fails closed")
	for id in ["stump","fruit_tree","copper_ore","lightning_charred_wood"]:
		check(catalog.assess_interaction(id,tool(),facts()).error == "interaction_outside_prepared_scope","adjacent rows not claimed integrated " + id)

func test_invalid_types() -> void:
	var values: Array = [null,true,false,0,1,0.5,-1,NAN,INF,"",[],{},Vector2.ZERO]
	for value in values:
		check(not catalog.assess_interaction("tree",value,facts()).ok,"invalid equipment shape " + str(value))
		check(not catalog.assess_interaction("tree",tool(),value).ok,"invalid facts shape " + str(value))
		check(not catalog.assess_interaction(value,tool(),facts()).ok,"invalid resource ID " + str(value))
		check(not Catalog.validate_source_document(value).ok,"invalid source " + str(value))
		check(not Catalog.prepare_configuration(value).ok,"invalid registry " + str(value))
		check(not Catalog.validate_configuration(value,registry).ok,"invalid configuration " + str(value))
	for field in ["kind","level","owned"]:
		for value in values:
			var equipment = tool(); equipment[field] = value
			# Only boolean owned and integer 0/1 levels are valid among this fuzz set.
			if (field == "owned" and value is bool) or (field == "level" and (value is int or value is float) and is_finite(float(value)) and value in [0,1]): continue
			check(not catalog.assess_interaction("tree",equipment,facts()).ok,"invalid equipment field " + field + str(value))
	for field in ["in_range","activity_free","remaining_durability","stamina"]:
		for value in values:
			var host = facts(); host[field] = value
			if (field in ["in_range","activity_free"] and value is bool) or (field in ["remaining_durability","stamina"] and (value is int or value is float) and is_finite(float(value)) and value in [0,1]): continue
			check(not catalog.assess_interaction("tree",tool(),host).ok,"invalid host field " + field + str(value))
	for extra in ["damage","drop_result","cost","grant_automatically"]:
		var equipment = tool(); equipment[extra] = 999
		check(not catalog.assess_interaction("tree",equipment,facts()).ok,"forged equipment extra " + extra)
		var host = facts(); host[extra] = 999
		check(not catalog.assess_interaction("tree",tool(),host).ok,"forged host extra " + extra)
	for equipment in [{"kind":"axe","level":7,"owned":true},{"kind":"hands","level":0,"owned":true},{"kind":"axe","level":0},{"kind":"axe","level":-1,"owned":true}]:
		check(not catalog.assess_interaction("tree",equipment,facts()).ok,"unknown tool tier and missing facts rejected")
	var excessive = facts(9)
	check(not catalog.assess_interaction("tree",tool(),excessive).ok,"durability bounded to source object")
	var cyclic: Array = []; cyclic.append(cyclic)
	check(not Catalog.prepare_configuration({"entries":cyclic}).ok,"recursive inputs bounded")
	cyclic.clear()

func test_isolation_and_tampering() -> void:
	var original = catalog.snapshot()
	var registry_original = registry.duplicate(true)
	var detached = catalog.snapshot()
	detached.objects.tree.drops[0].maximum = 1000
	detached.tools.axe.placeholder.blocks.clear()
	detached.contract.atomic_fields.clear()
	check(catalog.snapshot() == original,"mutated snapshot cannot alter internal catalog")
	var item = catalog.resource("tree"); item.drops.clear(); item.source.raw_text = "fake"
	var equipment = catalog.tool("axe"); equipment.placeholder.blocks.clear()
	var assessment = catalog.assess_interaction("tree",tool(),facts()); assessment.drop_ranges.clear(); assessment.source.raw_text = "fake"
	var contract = Catalog.interaction_contract(); contract.scope.clear(); contract.insect_side_effect.source.raw_text = "fake"
	var evidence = Catalog.source_evidence(190); evidence.raw_text = "fake"
	check(catalog.snapshot() == original and Catalog.source_evidence(190).raw_text.begins_with("| 树 |"),"every public return detached")
	check(Catalog.validate_configuration(original,registry).ok,"canonical configuration validates")
	for field in ["drop","location","spawn","eligibility","cost","source"]:
		var changed = original.duplicate(true)
		match field:
			"drop": changed.objects.tree.drops[0].maximum = 99
			"location": changed.objects.tree.source_locations = ["农场"]
			"spawn": changed.enabled_resource_points = ["fake"]
			"eligibility": changed.objects.tree.eligible_to_execute = true
			"cost": changed.tool_tiers[1].upgrade_money = 0
			"source": changed.source.sha256 = "fake"
		check(not Catalog.validate_configuration(changed,registry).ok,"tampered configuration rejected " + field)
	for edit in ["hash","missing","duplicate","row","identity","binding","nested_type"]:
		var bad = registry.duplicate(true)
		var index = -1
		for i in bad.entries.size():
			if bad.entries[i].id == original.objects.tree.content_id: index = i; break
		match edit:
			"hash": bad.source.sha256 = "fake"
			"missing": bad.entries.remove_at(index)
			"duplicate": bad.entries.append(bad.entries[index].duplicate(true))
			"row": bad.entries[index].source_records[0].source.raw_row = "| 树 | 斧头 | 普通 | 1 | 木材 99~99 |"
			"identity": bad.entries[index].id = "content:fake:tree"
			"binding": bad.runtime_bindings.item["wood"] = original.objects.tree.content_id
			"nested_type": bad.entries[index].source_records = 99
		check(not catalog.configure(bad).ok,"invalid reconfigure rejected " + edit)
		check(catalog.snapshot() == original,"failed reconfigure atomic " + edit)
	check(registry == registry_original,"all preparation and validation preserve input registry")
	var caller = registry.duplicate(true)
	check(catalog.configure(caller).ok,"valid reload")
	caller.entries.clear(); caller.runtime_bindings.clear()
	check(catalog.snapshot() == original,"successful configure retains no caller references")
	check(catalog.resource(null).is_empty() and catalog.tool(42).is_empty(),"query invalid IDs safe")

func _initialize() -> void:
	registry = JSON.parse_string(FileAccess.get_file_as_string(Catalog.REGISTRY_PATH))
	catalog = Catalog.new()
	var loaded = catalog.load_default()
	check(loaded.ok,"default registry preparation")
	if not loaded.ok:
		printerr(loaded)
		quit(1)
		return
	configuration = catalog.snapshot()
	test_sources()
	test_identities()
	test_assessment()
	test_invalid_types()
	test_isolation_and_tampering()
	print("Gathering catalog: ",checks," checks, ",failures," failures.")
	quit(0 if failures == 0 else 1)
