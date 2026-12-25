extends SceneTree
## 虫子目录（2026-11-09 改读新物品总表）：98 种虫的属性、星级、捉法、出没、远古和金蝉；用户 2026-11-09 定去掉幼虫，全是成虫。
const Catalog = preload("res://runtime/insect_ecology_catalog.gd")
var checks := 0
var failures := 0
var configuration: Dictionary

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func test_species() -> void:
	check(configuration.species.size() == 100, "100 insects of the v3 roster (2026-11-11)")
	check(configuration.ancient_revival_ids.size() == 8, "eight ancient insects (v3 roster)")
	check(configuration.altar_reward_ids == [Catalog.species_id("金蝉")], "golden cicada is the altar reward")
	check(configuration.wild_candidate_ids.size() >= 80, "most insects are wild")
	for id in configuration.species:
		var s: Dictionary = configuration.species[id]
		check(s.element in ["翅", "甲", "刃", "毒"] and int(s.stars) >= 1 and int(s.stars) <= 5, "element and stars: " + id)
		check(s.base_values.size() == 8 and s.growth_values.size() == 8, "eight stats: " + id)
		check(s.content_id.begins_with("item:"), "new art id: " + id)
		check(s.size in ["tiny", "small", "medium", "large", "huge"] and s.style != "", "size and style: " + id)
		var data: Dictionary = configuration.species_data[id]
		check(data.base.size() == 8 and data.base.has("体力") and data.growth.has("耐久"), "species data keyed by attribute: " + id)
	for name in Catalog.ANCIENT_WEIGHTS:
		check(Catalog.species_id(name) in configuration.ancient_revival_ids, "ancient from amber: " + name)

func test_capture() -> void:
	var ladybird := Catalog.species_id("瓢虫")
	check(ladybird != "" and "net" in configuration.species[ladybird].capture_methods, "瓢虫 caught with a net")
	var r = Catalog.assess_candidate(configuration, ladybird, "farm", "spring", "net")
	check(r.ok and r.known_constraints_match, "瓢虫 on the farm in spring")
	r = Catalog.assess_candidate(configuration, ladybird, "farm", "winter", "net")
	check(r.ok and not r.known_constraints_match, "瓢虫 not in winter")
	var thunder := Catalog.species_id("雷兽蟋")
	check(configuration.species[thunder].species_weather == ["storm"], "雷兽蟋 only in storms")
	var found = Catalog.known_habitat_candidates(configuration, "farm", "summer", "net")
	check(found.ok and not found.candidates.is_empty(), "summer farm net candidates")

## 用户 2026-11-09 定去掉幼虫：表里没有幼虫（独角仙幼虫、蚁狮去掉了），也就没有蜕变规则；蜕变代码由斗虫那边删。
func test_metamorphosis() -> void:
	check(Catalog.species_id("独角仙幼虫") == "" and Catalog.species_id("蚁狮") == "", "no larvae in the table")
	check(Catalog.species_id("独角仙") != "", "the adult beetle stays")
	check(configuration.species.values().all(func(s): return bool(s.adult)), "every insect is an adult")
	check(configuration.metamorphosis.is_empty(), "no metamorphosis rules")
	check(Catalog.validate_configuration(configuration).is_empty(), "configuration validates")

func _initialize() -> void:
	var prepared = Catalog.load_default()
	check(prepared.ok, "insects prepared " + str(prepared.get("errors", [])))
	if not prepared.ok:
		quit(1)
		return
	configuration = prepared.configuration
	test_species()
	test_capture()
	test_metamorphosis()
	print("Insect ecology catalog: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
