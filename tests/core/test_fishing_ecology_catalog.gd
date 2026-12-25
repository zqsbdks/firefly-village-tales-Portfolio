extends SceneTree
## 鱼的出没（2026-11-09 改读新物品总表）：60 种鱼按水域、季节、时段、天气（和特别的地图、日子）挑；性格、星级、尺寸、价格。
const Catalog = preload("res://runtime/fishing_ecology_catalog.gd")
const Items = preload("res://runtime/item_catalog.gd")
var checks := 0
var failures := 0
var configuration: Dictionary

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func pool(location: String, season: String, weather: String, minute: int, extra: Dictionary = {}) -> Array:
	var ctx = {"location": location, "season": season, "weather": weather, "minute": minute, "available_locations": [location], "enabled_species": configuration.ordered_ids.duplicate()}
	ctx.merge(extra, true)
	var r = Catalog.candidate_pool(configuration, ctx)
	check(r.ok, "pool ok " + str(r.get("errors", [])))
	return r.get("candidate_ids", [])

func test_species() -> void:
	check(configuration.species.size() == 60 and configuration.ordered_ids.size() == 60, "60 fish")
	for id in configuration.ordered_ids:
		var s: Dictionary = configuration.species[id]
		check(Items.has(id) and Items.item(id).cls == "fish", "fish is an item: " + id)
		check(s.engine_style in ["endurance", "rush", "cunning"] and int(s.difficulty_stars) >= 1 and int(s.difficulty_stars) <= 5, "style and stars: " + id)
		check(int(s.source_size_cm_range[0]) <= int(s.source_size_cm_range[1]) and int(s.source_sale_price) > 0, "size and price: " + id)
		check(not s.ecology.locations_any.is_empty() and s.ecology.locations_any.all(func(w): return w in Catalog.LOCATIONS), "waters: " + id)
	check(Catalog.species_id("鲤鱼") == "fish", "carp keeps the old id")
	check(Catalog.species_id("芜菁") == "", "non-fish names give no species")

func test_pools() -> void:
	var carp := Catalog.species_id("鲤鱼")
	check(carp in pool("pond", "spring", "sun", 600), "carp in a spring pond")
	check(not carp in pool("sea", "spring", "sun", 600), "no carp in the sea")
	var sea := pool("sea", "summer", "sun", 600)
	check(not sea.is_empty() and sea.all(func(id): return "sea" in configuration.species[id].ecology.locations_any), "sea pool only sea fish")
	var kinzeki := Catalog.species_id("惊蛰鲤")
	if kinzeki != "":
		var s = configuration.species[kinzeki]
		var season: String = s.ecology.seasons_any[0]
		var window = s.ecology.minute_windows_any[0]
		var water: String = s.ecology.locations_any[0]
		var weather: String = s.ecology.weather_any[0]
		var base_day := ["spring", "summer", "autumn", "winter"].find(season) * 28
		check(kinzeki in pool(water, season, weather, int(window[0]), {"day": base_day + 6}), "惊蛰鲤 on day 6")
		check(not kinzeki in pool(water, season, weather, int(window[0]), {"day": base_day + 7}), "惊蛰鲤 not on day 7")
	var firefly_trout := Catalog.species_id("萤鳟")
	if firefly_trout != "":
		var s = configuration.species[firefly_trout]
		var window = s.ecology.minute_windows_any[0]
		var args = [s.ecology.locations_any[0], s.ecology.seasons_any[0], s.ecology.weather_any[0], int(window[0]) % 1440]
		check(firefly_trout in pool(args[0], args[1], args[2], args[3], {"area": "misake"}), "萤鳟 at the shrine")
		check(not firefly_trout in pool(args[0], args[1], args[2], args[3], {"area": "farm"}), "萤鳟 not elsewhere")
	var r = Catalog.candidate_pool(configuration, {"location": "space", "season": "spring", "weather": "sun", "minute": 600})
	check(not r.ok, "unknown water rejected")

func test_session_config() -> void:
	var id: String = configuration.ordered_ids[0]
	var tuning = {"id": "t", "status": "provisional_test_tuning", "notes": "n", "engine_config": {"wait_seconds": 1.0, "tease_seconds": 0.6, "tease_count": 2, "hook_window": 1.5, "start_x": 0.0, "start_depth": 0.5, "start_tension": 0.1, "swim_speed": 0.08, "escape_speed": 0.025, "control_speed": 0.12, "reel_speed": 0.12, "pause_reel_scale": 0.5, "tension_gain": 0.08, "release_rate": 0.25, "cycle_seconds": 2.0, "warning_seconds": 0.2, "surge_seconds": 0.3, "pause_seconds": 0.2, "surge_scale": 2.0, "treasure_chance": 0.0, "treasure_safe_limit": 0.7, "treasure_seconds": 1.0}}
	var r = Catalog.prepare_session_config(configuration, id, tuning)
	check(r.ok and r.config.style == configuration.species[id].engine_style, "species style wins " + str(r.get("errors", [])))
	check(not Catalog.prepare_session_config(configuration, "nope", tuning).ok, "unknown species rejected")
	check(Catalog.validate_configuration(configuration).is_empty(), "configuration validates")

func _initialize() -> void:
	var prepared = Catalog.load_default()
	check(prepared.ok, "fish prepared " + str(prepared.get("errors", [])))
	if not prepared.ok:
		quit(1)
		return
	configuration = prepared.configuration
	test_species()
	test_pools()
	test_session_config()
	print("Fishing ecology catalog: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
