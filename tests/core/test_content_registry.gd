extends SceneTree
const Registry = preload("../../runtime/content_registry.gd")
const Config = preload("../../runtime/game_config.gd")
var checks := 0
var failures := 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		print("FAIL: ", label)
func _init() -> void:
	var registry = Registry.new()
	var loaded = registry.load_default()
	check(loaded.ok, "default registry loads: " + str(loaded))
	if not loaded.ok:
		quit(1)
		return
	var data = registry.snapshot()
	var reference = JSON.parse_string(FileAccess.get_file_as_string("res://config/reference_catalog.json"))
	check(data.entries.size() == 446, "446 source-backed objects/items/species, not 446 implemented species")
	var groups = {"crops":"crop", "fruit_trees":"fruit_tree", "fish":"fish", "insects":"insect"}
	for group in groups:
		var rows = registry.list_entries(groups[group])
		check(rows.size() == reference.records[group].size(), "complete exact source count " + group)
		for ref in reference.records[group]:
			var found = registry.find_by_name(ref.original_name, groups[group])
			check(found.size() == 1, "exact canonical name " + ref.original_name)
			if found.size() == 1:
				var e = found[0]
				check(e.source_records[0].reference_id == ref.reference_id, "original reference link " + e.name)
				check(e.source_records[0].source == ref.source and e.source_records[0].raw_fields == ref.raw_fields, "source raw text unchanged " + e.name)
	var ids := {}
	var asset_keys := {}
	for e in data.entries:
		check(not ids.has(e.id) and not asset_keys.has(e.asset_key), "unique identity and asset key " + e.name)
		ids[e.id] = true
		asset_keys[e.asset_key] = true
		check(not e.source_records.is_empty(), "provenance for " + e.name)
		var visual = registry.visual_for(e.id)
		check(visual.found and visual.use_placeholder and visual.texture == null, "blank art falls back " + e.name)
		check(visual.placeholder.canvas_size == [16.0,16.0] and visual.placeholder.anchor == "bottom_center", "explicit renderer geometry")
		for stage in e.placeholder.stages:
			check(stage.duration_days == null, "unknown timing never fabricated " + e.name)
	check(registry.list_entries("", "flower").size() == 2, "flower filter is two existing entries, not a source species table")
	check(registry.find_by_name("向日葵").size() == 1 and registry.find_by_name("向日葵")[0].category == "crop", "sunflower remains same crop entity")
	check(registry.find_by_name("蒲公英").size() == 1 and registry.find_by_name("蒲公英")[0].category == "forage", "dandelion remains same forage entity")
	check(registry.find_by_name("兰花").is_empty() and registry.find_by_name("蔷薇").is_empty(), "insect/decorative names do not fabricate flower species")
	check(registry.find_by_name("松树").is_empty() and registry.find_by_name("橡树").is_empty() and registry.find_by_name("杉树").is_empty(), "cones and region names do not fabricate wildtree species")
	check(registry.list_entries("wild_tree").size() == 1 and registry.list_entries("wild_tree")[0].classification == "generic_object_not_named_species", "generic wildtree separate from fruit trees")
	check(registry.find_by_name("石头").size() == 2, "world rock and material are explicitly different categories")
	check(registry.for_runtime("item", "fish").name == "鲤鱼" and registry.for_runtime("fish", "fish").name == "鲤鱼", "carp alias explicit, not generic fish species")
	check(registry.for_runtime("insect", "cricket").name == "蟋蟀", "insect binding exact")
	check(registry.for_runtime("tree", "peach").name == "桃树" and registry.for_runtime("item", "peach").name == "桃子", "tree and harvested fruit separate")
	check(registry.for_runtime("item", "rod").name == "钓竿", "canonical tool name not old runtime display label")
	check(registry.for_runtime("item", "leaf_feed").is_empty() and registry.for_runtime("item", "meal").is_empty(), "fixtures not assigned misleading canonical species")
	check(registry.list_entries("fish", "", true).size() == 1 and registry.list_entries("fish").size() == 32, "registered content separate from playable subset")
	check(registry.list_entries("crop", "", true).size() == 2, "two historical runtime aliases; v8 additional crops use explicit content_id bindings")
	# v6 binds existing source entities; it must not create duplicate variants/fertilizers.
	var config_items = Config.items()
	var expected_v6 = {"mutant_turnip":["crop_variant","变异萝卜"], "mutant_potato":["crop_variant","变异土豆"], "fertilizer_normal":["fertilizer","普通肥料"], "fertilizer_advanced":["fertilizer","高级肥料"], "fertilizer_harvest":["fertilizer","丰收肥料"], "fertilizer_strange":["fertilizer","奇异肥料"]}
	for item_id in expected_v6:
		var expected = expected_v6[item_id]
		var bound = registry.for_runtime("item", item_id)
		# 2026-11-09 物品改读新物品总表后，登记表只是旧的美术登记（名字以总表为准），不再和 Config.items 的名字比。
		check(bound.get("name", "") == expected[1] and bound.get("category", "") == expected[0], "v6 canonical binding " + item_id)
		check(registry.find_by_name(expected[1], expected[0]).size() == 1, "v6 binding no duplicate entity " + item_id)
		check(registry.visual_for_runtime("item", item_id).found, "v6 item renderer resolves " + item_id)
	for item_id in ["fertilizer_normal", "fertilizer_advanced", "fertilizer_harvest", "fertilizer_strange"]:
		var fertilizer_id = item_id
		check(registry.for_runtime("item", item_id).category == "fertilizer", "all runtime fertilizers explicitly adapted " + fertilizer_id)
	check(registry.list_entries("crop_variant").size() == 11 and registry.list_entries("crop_variant", "", true).size() == 2, "two bound mutations do not invent other source variants")
	check(registry.list_entries("fertilizer").size() == 4, "four fertilizer entities remain four")
	var shop_offers = {}
	for offer in Config.Economy.offers(): shop_offers[offer.item] = true
	check(shop_offers.has("fertilizer_normal") and not shop_offers.has("fertilizer_advanced") and not shop_offers.has("fertilizer_harvest") and not shop_offers.has("fertilizer_strange"), "runtime bound does not mean all fertilizers purchasable")
	var turnip = registry.for_runtime("crop", "turnip")
	check(turnip.source_growth.source_stage_count == 5 and turnip.source_growth.runtime_presentation_stage_count == 4 and turnip.source_growth.stage_durations == null, "source five stages not silently rewritten to four")
	var signatures := {}
	for stage in ["empty", "seed", "seedling", "half_mature", "harvest", "withered"]:
		var visual = registry.visual_for(turnip.id, stage)
		check(visual.stage == stage and not visual.stage_fallback, "explicit crop stage " + stage)
		var signature = JSON.stringify(visual.placeholder.blocks)
		check(not signatures.has(signature), "visibly distinct crop silhouette " + stage)
		signatures[signature] = true
	check(registry.visual_for(turnip.id, "growing").stage == "half_mature", "explicit legacy stage alias")
	check(registry.visual_for(turnip.id, "unknown_stage").stage_fallback, "unknown stage reported, defaulted safely")
	var tree = registry.for_runtime("tree", "cherry")
	check(tree.source_growth.source_stage_count == null, "fruit tree stage count unknown")
	check(registry.visual_for(tree.id, "mature").placeholder.blocks != registry.visual_for(tree.id, "fruiting").placeholder.blocks, "tree fruit overlay distinct")
	var animal = registry.for_runtime("animal", "chicken")
	check(registry.visual_for(animal.id, "ready").placeholder.blocks != registry.visual_for(animal.id).placeholder.blocks, "animal ready state distinct")
	var detached = registry.entry(turnip.id)
	detached.name = "不应污染"
	detached.placeholder.stages[0].blocks.clear()
	check(registry.entry(turnip.id).name == "萝卜" and not registry.entry(turnip.id).placeholder.stages[0].blocks.is_empty(), "defensive deep copies")
	var unknown = registry.visual_for("missing:id")
	check(not unknown.found and unknown.use_placeholder and not unknown.placeholder.blocks.is_empty(), "unknown entry safe fallback")
	var replacement = data.duplicate(true)
	replacement.entries[0].asset_path = "res://assets/not_yet_delivered.png"
	check(registry.load_data(replacement).ok and registry.visual_for(replacement.entries[0].id).use_placeholder, "missing replacement art safe fallback")
	check(registry.snapshot().runtime_bindings == data.runtime_bindings, "art swap never mutates runtime rules/bindings")
	for invalid_path in ["/tmp/art.png", "user://art.png", "res://../art.png", "https://example.com/art.png", "res://runtime/game_session.gd"]:
		var invalid = data.duplicate(true)
		invalid.entries[0].asset_path = invalid_path
		check(not registry.load_data(invalid).ok, "reject unsafe/non-image path " + invalid_path)
	check(registry.entry(turnip.id).name == "萝卜", "failed reload preserves valid data")
	var duplicate = data.duplicate(true)
	duplicate.entries.append(duplicate.entries[0].duplicate(true))
	check(not Registry.validate(duplicate).is_empty(), "reject duplicate identity and asset key")
	var duplicate_asset = data.duplicate(true)
	duplicate_asset.entries[1].asset_key = duplicate_asset.entries[0].asset_key
	check(not Registry.validate(duplicate_asset).is_empty(), "reject asset collision independently")
	var dangling = data.duplicate(true)
	dangling.runtime_bindings.crop.turnip = "content:missing"
	check(not Registry.validate(dangling).is_empty(), "reject dangling runtime mapping")
	var bad_stage = data.duplicate(true)
	bad_stage.entries[0].placeholder.stages[0].duration_days = 0
	check(not Registry.validate(bad_stage).is_empty(), "unknown growth duration cannot become invented zero")
	var bad_blocks = data.duplicate(true)
	bad_blocks.entries[0].placeholder.stages[0].blocks = [{"rect":[-1,0,2,2],"color":"#ffffff"}]
	check(not Registry.validate(bad_blocks).is_empty(), "reject off-canvas placeholder")
	for field in ["name", "source_records", "placeholder", "tags"]:
		var malformed = data.duplicate(true)
		malformed.entries[0][field] = 123
		check(not Registry.validate(malformed).is_empty(), "malformed field safely rejected " + field)
	var malformed_source = data.duplicate(true)
	malformed_source.entries[0].source_records[0].source.relative_file = 123
	check(not Registry.validate(malformed_source).is_empty(), "malformed provenance safely rejected")
	var wrong_id = data.duplicate(true)
	wrong_id.entries[0].id = "content:crop:made_up"
	check(not Registry.validate(wrong_id).is_empty(), "reject canonical ID drift")
	check(not registry.load_file("res://config/not_a_real_registry.json").ok, "missing registry reported")
	print("Content registry: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
