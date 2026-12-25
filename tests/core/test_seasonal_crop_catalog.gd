extends SceneTree
## 作物目录（2026-11-09 改读新物品总表）：85 种作物都有种子、季节、三段天数，能交给种田核心；几样抽查值和总表一致。
const Catalog = preload("res://runtime/seasonal_crop_catalog.gd")
const Items = preload("res://runtime/item_catalog.gd")
const Farm = preload("res://core/farming_domain.gd")
const Existing = preload("res://runtime/game_config.gd")
var checks := 0
var failures := 0
var configuration: Dictionary

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func test_shape() -> void:
	var crops: Dictionary = configuration.crops
	check(crops.size() == 85, "85 crops from items_v2 (%d)" % crops.size())
	var seeds := {}
	for id in crops:
		var c: Dictionary = crops[id]
		check(Items.has(id) and Items.has(c.seed_item), "crop and seed are items: " + id)
		# 2026-11-11 变异作物照原件恢复（主管定）：每种作物一种“变异××”。
		check(c.product == id and c.mutant == "mutant_" + id and Items.has(c.mutant) and int(c.yield) == 1, "crop product, its mutant, yield 1: " + id)
		check(c.stage_days.size() == 3 and c.stage_days.all(func(d): return int(d) >= 1), "three positive stages: " + id)
		check(not c.seasons.is_empty() and c.seasons.all(func(s): return s in ["spring", "summer", "autumn", "winter"]), "seasons: " + id)
		var meta: Dictionary = configuration.metadata[id]
		var days := 0
		for d in c.stage_days: days += int(d)
		check(int(meta.maturity_days) == days, "stage days add up to maturity: " + id)
		check(not seeds.has(c.seed_item), "one seed per crop: " + c.seed_item)
		seeds[c.seed_item] = true

func test_samples() -> void:
	var turnip: Dictionary = configuration.crops.get("turnip", {})
	check(turnip.get("seasons") == ["spring"] and turnip.get("stage_days") == [1, 1, 2] and turnip.get("seed_item") == "turnip_seed", "芜菁 keeps the old id, spring, 4 days")
	check(configuration.metadata.turnip.name == "芜菁" and int(configuration.metadata.turnip.seed_purchase_price) == 20, "芜菁 name and seed price")
	var strawberry: Dictionary = configuration.crops.get("strawberry", {})
	check(int(strawberry.get("regrow_days", 0)) > 0, "草莓 regrows")
	var cabbage := Items.by_name("白菜")
	check(configuration.crops.has(cabbage) and configuration.crops[cabbage].seasons == ["winter"], "白菜 is a winter crop")

func test_eligibility() -> void:
	var r = Catalog.planting_eligibility(configuration, "turnip", "spring")
	check(r.ok and r.eligible, "turnip plants in spring")
	r = Catalog.planting_eligibility(configuration, "turnip", "winter")
	check(r.ok and not r.eligible, "turnip waits in winter")
	r = Catalog.planting_eligibility(configuration, "turnip", "winter", true)
	check(r.ok and r.eligible, "greenhouse ignores season")
	check(not Catalog.planting_eligibility(configuration, "nope", "spring").ok, "unknown crop rejected")
	check(not Catalog.planting_eligibility(configuration, "turnip", "monsoon").ok, "unknown season rejected")

func test_farming_contract() -> void:
	var farm = Farm.new()
	var plots := {}
	for i in 4: plots["plot_%d" % i] = {"cultivable": true}
	var r = farm.configure(configuration.crops, Existing.fertilizers(), plots, 7)
	check(r.ok, "farming core accepts every crop and fertilizer " + str(r))
	check(Catalog.validate_configuration(configuration).is_empty(), "prepared configuration validates")
	var altered = configuration.duplicate(true)
	altered.crops.turnip.stage_days = [1, 1, 1]
	check(not Catalog.validate_configuration(altered).is_empty(), "altered configuration rejected")

func _initialize() -> void:
	var prepared = Catalog.load_default()
	check(prepared.ok, "crops prepared " + str(prepared.get("errors", [])))
	if not prepared.ok:
		quit(1)
		return
	configuration = prepared.configuration
	test_shape()
	test_samples()
	test_eligibility()
	test_farming_contract()
	print("Seasonal crop catalog: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
