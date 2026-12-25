extends SceneTree
var checks := 0
var failures := 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		print("FAIL: ", label)
func named(rows: Array, name: String) -> Dictionary:
	for row in rows:
		if row.original_name == name:
			return row
	return {}
func _init() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://config/reference_catalog.json"))
	check(parsed is Dictionary, "catalog readable JSON")
	if not parsed is Dictionary:
		quit(1)
		return
	var catalog: Dictionary = parsed
	check(catalog.purpose == "reference_only_not_runtime_balance", "not runtime balance")
	check(catalog.attribute_order == ["体力", "攻", "魔攻", "防", "魔防", "速度", "敏捷", "耐久"], "source attribute order")
	var expected := {"crops":34, "fruit_trees":4, "insects":63, "insect_stats":63, "fish":32, "shop_offers":136, "shop_services":5}
	var ids := {}
	for group in expected:
		check(catalog.records[group].size() == expected[group], "source count " + group)
		for row in catalog.records[group]:
			check(not ids.has(row.reference_id), "unique source reference")
			ids[row.reference_id] = row
			check(row.reference_id.begins_with("source_ref:"), "ID explicitly reference only")
			check(row.original_internal_id == null, "no invented original ID")
			check(row.source.relative_file == "farm_game/docs/游戏档案.md" and row.source.line > row.source.header_line, "relative provenance")
			check(row.source.raw_row.contains(row.original_name), "original name in source")
			check(row.raw_fields[row.source.headers[0]] == row.original_name, "header to name binding")
	for row in catalog.records.insect_stats:
		check(ids.has(row.insect_reference_id) and ids[row.insect_reference_id].original_name == row.original_name, "stats refer to same insect")
		for key in ["base_stats", "growth_per_level"]:
			check(row.values[key].size() == 8, "eight values " + key)
			for value in row.values[key]:
				check((value is int or value is float) and is_finite(float(value)), "finite numeric attribute")
	for row in catalog.records.insects:
		check(ids.has(row.stats_reference_id) and ids[row.stats_reference_id].original_name == row.original_name, "insect refers to matching stats")
	var radish := named(catalog.records.crops, "萝卜")
	check(radish.values["成熟天数"] == 4 and radish.values["种子价"] == 20 and radish.values["售价"] == 35, "source radish numbers")
	check(radish.values.regrowth_days == null, "dash not guessed number")
	check(named(catalog.records.crops, "草莓").values.regrowth_days == 4, "strawberry regrowth")
	check(named(catalog.records.fruit_trees, "樱桃树").values["树苗价"] == 900 and named(catalog.records.fruit_trees, "樱桃树").values["长成天数"] == 28, "cherry source values")
	check(named(catalog.records.insect_stats, "毛毛虫").values.base_stats == [14.0,6.0,10.0,7.0,10.0,10.0,9.0,11.0], "caterpillar source stats")
	check(named(catalog.records.insect_stats, "独角仙").values.growth_per_level == [3.2,3.4,1.7,3.2,2.2,1.1,1.1,3.5], "beetle source growth")
	check(named(catalog.records.fish, "鲤鱼").values.size_cm_range == [25.0,60.0] and named(catalog.records.fish, "鲤鱼").values["售价"] == 40, "carp source numbers")
	var corn_offers := 0
	var bait_prices := []
	for row in catalog.records.shop_offers:
		if row.original_name == "玉米种子": corn_offers += 1
		if row.original_name == "鱼饵": bait_prices.append(row.values["价格"])
	check(corn_offers == 2, "retain summer/autumn corn offers")
	check(bait_prices == [5.0,4.0], "retain shop-specific bait prices")
	check(catalog.compatibility.crop_stages.source_stage_count == 5 and catalog.compatibility.crop_stages.current_requirement_stage_count == 4 and catalog.compatibility.crop_stages.runtime_mapping == null, "stage conflict not auto-migrated")
	check(catalog.missing_report.size() == 10, "missing ID/stage/mapping report")
	print("Reference catalog: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
