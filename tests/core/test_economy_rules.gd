extends SceneTree
## 经济规则（2026-11-09 改读新物品总表）：价格、品质倍率、店里半价、各店收什么卖什么、营业时间、季节和解锁、九折。
const Rules = preload("res://runtime/economy_rules.gd")
const Items = preload("res://runtime/item_catalog.gd")
var checks := 0
var failures := 0
var rules

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func context(shop: String, minute: int = 600, season: String = "spring", extra: Dictionary = {}) -> Dictionary:
	var c = {"minute": minute, "season": season, "festival": false, "unlocks": [], "village_discount": false, "nearby_shop": shop, "weekday": "monday", "market_chapter_complete": false}
	c.merge(extra, true)
	return c

func offer_of(shop: String, item: String) -> Dictionary:
	for o in rules.snapshot().source_offers:
		if o.shop == shop and o.item == item: return o
	return {}

func test_catalog() -> void:
	check(Items.ok() and Items.errors().is_empty(), "items_v2 passes structural validation " + str(Items.errors().slice(0, 3)))
	check(Items.items().size() > 1000, "more than a thousand runtime items")
	check(Items.by_name("芜菁") == "turnip" and Items.by_name("木材") == "wood" and Items.by_name("鲤鱼") == "fish", "old ids kept for renamed and same-name items")
	check(Items.by_name("没有这种东西") == "", "unknown names give empty id")
	check(Items.content_id("turnip").begins_with("item:"), "new art id for new items")
	check(Items.items().has("regen_fluid") and Items.items().has("star_ring") and Items.items().has("rare_egg"), "kept system items")
	check(not Items.items().has("meal"), "dropped old items")
	# 2026-11-11 照原件恢复（主管定）：变异作物（每种作物一种，3 倍价）、大鸡蛋、大牛奶是运行时生成的，图借原物品的。
	check(Items.items().has("large_egg") and Items.items().has("large_milk") and Items.items().has("mutant_turnip") and Items.content_id("mutant_turnip") == Items.content_id("turnip"), "restored large products and mutants borrow their base art")

func test_prices() -> void:
	var q = rules.quote_price("turnip", 0, 2)
	check(q.ok and q.shipping_unit == 35 and q.shipping_total == 70 and q.instant_unit == 17, "turnip ships at 35, shop half")
	q = rules.quote_price("turnip", 3, 1)
	check(q.ok and q.shipping_unit == 70, "purple star doubles")
	q = rules.quote_price("turnip", 1, 1)
	check(q.ok and q.shipping_unit == 43, "silver ×1.25 floored")
	check(not rules.quote_price("hoe").ok, "tools have no sale price")
	check(not rules.quote_price("nope").ok, "unknown item rejected")

func test_store_sale() -> void:
	var r = rules.quote_store_sale("mira_grocery", "turnip", 0, 1, context("mira_grocery"))
	check(r.ok and r.total == 17, "grocery buys crops at half price")
	r = rules.quote_store_sale("laozhou_fishing", "turnip", 0, 1, context("laozhou_fishing"))
	check(not r.ok and r.error == "category_not_accepted", "fishing stall refuses crops")
	r = rules.quote_store_sale("laozhou_fishing", "fish", 0, 1, context("laozhou_fishing"))
	check(r.ok, "fishing stall buys fish")
	r = rules.quote_store_sale("laotie_blacksmith", "copper_ore", 0, 1, context("laotie_blacksmith"))
	check(r.ok, "blacksmith buys ore")
	r = rules.quote_store_sale("mira_grocery", "turnip", 0, 1, context("mira_grocery", 1100))
	check(not r.ok and r.error == "shop_closed", "grocery closes at 17:00")
	r = rules.quote_store_sale("mira_grocery", "turnip", 0, 1, context(""))
	check(not r.ok and r.error == "shop_location_required", "must stand at the shop")

func test_purchases() -> void:
	var seed = offer_of("mira_grocery", "turnip_seed")
	check(not seed.is_empty() and seed.price == 20 and seed.seasons == ["spring"], "grocery sells turnip seeds in spring for 20")
	var r = rules.quote_purchase(seed.reference_id, 3, context("mira_grocery"))
	check(r.ok and r.total == 60 and r.item == "turnip_seed", "buy three seeds")
	r = rules.quote_purchase(seed.reference_id, 1, context("mira_grocery", 600, "summer"))
	check(not r.ok and r.error == "out_of_season", "seeds only in their season")
	r = rules.quote_purchase(seed.reference_id, 10, context("mira_grocery", 600, "spring", {"village_discount": true}))
	check(r.ok and r.total == 180, "village discount 10%")
	var cabbage_seed = offer_of("mira_grocery", Items.by_name("白菜种子"))
	check(not cabbage_seed.is_empty() and cabbage_seed.required_unlocks == ["winter_seeds"], "winter-only seeds need the autumn chapter")
	r = rules.quote_purchase(cabbage_seed.reference_id, 1, context("mira_grocery", 600, "winter"))
	check(not r.ok and r.error == "locked", "winter seeds locked")
	r = rules.quote_purchase(cabbage_seed.reference_id, 1, context("mira_grocery", 600, "winter", {"unlocks": ["winter_seeds"]}))
	check(r.ok, "winter seeds after the chapter")
	# 主管 2026-11-11 定照原件：只有白菜、菠菜要秋之章，别的冬季作物（大葱、西兰花……）冬天直接卖。
	var leek_seed = offer_of("mira_grocery", Items.by_name("大葱种子"))
	check(not leek_seed.is_empty() and leek_seed.required_unlocks.is_empty() and rules.quote_purchase(leek_seed.reference_id, 1, context("mira_grocery", 600, "winter")).ok, "other winter seeds are open in winter")
	var rod = offer_of("laozhou_fishing", Items.by_name("和竿"))
	check(not rod.is_empty() and rod.required_unlocks == ["fishing_lv2"], "better rods need fishing level")
	var bracelet = offer_of("azhu_workshop", "bamboo_bracelet")
	check(not bracelet.is_empty() and bracelet.price == 1000, "kept bracelet sold at the workshop for 1000")
	var market_seed = offer_of("saturday_market", "turnip_seed")
	check(not market_seed.is_empty() and market_seed.price == 30, "the Saturday market sells seeds at half again the grocery price")
	r = rules.quote_purchase(market_seed.reference_id, 1, context("saturday_market", 600, "spring", {"weekday": "saturday", "market_chapter_complete": true}))
	check(r.ok, "market open on Saturday after the chapter")
	r = rules.quote_purchase(market_seed.reference_id, 1, context("saturday_market", 600, "spring", {"weekday": "monday", "market_chapter_complete": true}))
	check(not r.ok and r.error == "market_gate_required", "market only on Saturday")
	var recipe = offer_of("mira_grocery", "recipe_" + Items.by_name("亲子丼"))
	check(recipe.is_empty(), "restaurant dishes have no recipe page")
	var any_recipe := false
	for o in rules.snapshot().source_offers:
		if str(o.item).begins_with("recipe_") and o.shop == "mira_grocery": any_recipe = true
	check(any_recipe, "grocery sells recipe pages")
	check(not rules.quote_purchase("offer:none", 1, context("mira_grocery")).ok, "unknown offer rejected")

func _initialize() -> void:
	rules = Rules.new()
	var r = rules.configure()
	check(r.ok, "economy configured " + str(r))
	check(not rules.configure().ok, "configure only once")
	test_catalog()
	test_prices()
	test_store_sale()
	test_purchases()
	check(Rules.validate_configuration(rules.snapshot()).is_empty(), "snapshot equals prepared configuration")
	print("Economy rules: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
