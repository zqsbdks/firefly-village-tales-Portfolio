extends SceneTree
## 变异作物（2026-11-11 照原件恢复，主管定，农牧检查报告第一节第 2 条）：收获时默认 1% 变异，奇异肥料（油渣饼）10%；
## 每种作物都有“变异××”（编号 mutant_<作物>，类别 crop_variant，售价 3 倍），变异时只收 1 个、紫星品质。
## 11-09 换新物品表时这里改成了“没有变异”，恢复后按原件改回来。
const Config = preload("res://runtime/game_config.gd")
const Catalog = preload("res://runtime/item_catalog.gd")
const Farm = preload("res://core/farming_domain.gd")
var checks := 0
var failures := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label)

func mature(crop: String) -> Dictionary:
	var total := 0
	for days in Config.crops()[crop].stage_days: total += int(days)
	return {"tilled": true, "crop": crop, "growth": total, "watered": true, "withered": false, "empty_nights": 0, "fertilizer": "none", "regrowing": false, "regrow_progress": 0}

func _initialize() -> void:
	var fertilizers = Config.fertilizers()
	check(fertilizers.none.quality == [0.845, 0.12, 0.03, 0.005] and fertilizers.none.bonus_chance == 0.2, "default harvest policy")
	for id in fertilizers:
		var f: Dictionary = fertilizers[id]
		var total := 0.0
		for p in f.quality: total += float(p)
		var chance := 0.10 if id == "strange" else 0.01
		check(f.quality.size() == 4 and absf(total - 1.0) < 0.0001 and is_equal_approx(float(f.mutation_chance), chance), "quality odds add to one, mutation 1% (strange 10%): " + id)
	check(fertilizers.strange.quality == fertilizers.none.quality, "strange fertilizer only raises mutation, quality stays default")
	check(fertilizers.harvest.bonus_chance == 0.6 and fertilizers.advanced.quality[2] > fertilizers.none.quality[2], "fish meal gives more, chicken manure gives better")
	var items = Config.fertilizer_items()
	check(items.size() == fertilizers.size() - 1, "every fertilizer is an item")
	for kind in items: check(Config.items().has(items[kind]) and fertilizers.has(kind), "fertilizer item exists: " + kind)
	var catalog = Catalog.items()
	for crop in Config.crops():
		var c: Dictionary = Config.crops()[crop]
		var mutant: Dictionary = catalog.get(c.mutant, {})
		check(c.mutant == Catalog.MUTANT_PREFIX + crop and not mutant.is_empty(), "mutant crop exists: " + crop)
		if mutant.is_empty(): continue
		check(mutant.category == "crop_variant" and int(mutant.price) == int(catalog[c.product].price) * 3, "mutant sells for 3x: " + crop)
	for crop in ["turnip", "potato", "strawberry"]:
		var farm = Farm.new()
		check(farm.configure(Config.crops(), fertilizers, Config.plots(), 71, Config.crops()[crop].seasons[0]).ok, "farm configure " + crop)
		var mutated := {"none": 0, "strange": 0}
		for fertilizer in mutated:
			for serial in 400:
				var state = farm.snapshot(); state.seed = "71"; state.serial = serial; state.plots.plot_01 = mature(crop); state.plots.plot_01.fertilizer = fertilizer
				if not farm.load_snapshot(state).ok:
					check(false, "mature fixture " + crop)
					break
				var result = farm.harvest("plot_01")
				if not result.ok:
					check(false, "harvest " + crop)
					continue
				if result.mutated:
					mutated[fertilizer] += 1
					check(result.product == Config.crops()[crop].mutant and result.quantity == 1 and result.quality == 3, "mutant harvest is one purple-star variant: " + crop)
				else:
					check(result.product == crop, "normal harvest keeps the crop: " + crop)
		# 400 次里：默认约 4 次，奇异肥料约 40 次。固定种子，结果每次一样。
		check(mutated.none <= 15 and mutated.strange >= 20 and mutated.strange <= 70 and mutated.strange > mutated.none, "strange fertilizer mutates about 10x more: %s %s" % [crop, mutated])
	print("GAME_MUTATION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
