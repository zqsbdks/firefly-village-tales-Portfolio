extends SceneTree
const Farm = preload("res://runtime/game_fishing.gd")
const Ecology = preload("res://runtime/fishing_ecology_catalog.gd")
const Session = preload("res://core/fishing_session.gd")
var checks := 0
var failures := 0
var ecology: Dictionary
var config: Dictionary

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label)

func context() -> Dictionary:
	return {"runtime_map_id": "functional_farm", "site_id": "farm_pond", "day": 1, "season": "summer", "minute": 600, "weather": "rain", "player_position": [1080, 550]}

func cast(ctx: Variant = null, settings: Variant = null, random_seed: Variant = 42, sid: Variant = "fish:1") -> Dictionary:
	return Farm.prepare_cast(config if settings == null else settings, ecology, context() if ctx == null else ctx, random_seed, sid)

func expected(names: Array) -> Array:
	var result: Array = []
	for name in names: result.append(Ecology.species_id(name))
	result.sort()
	return result

## 2026-11-09 新鱼：按表算这片水（farm_pond 是池塘）、季节、天气、时刻能钓到哪些，和实际的池子比。
func sorted(a: Array) -> Array:
	var b = a.duplicate()
	b.sort()
	return b

func table_pool(ctx: Dictionary) -> Array:
	var water: String = Farm.sites()[ctx.site_id].source_location
	var day_of_season = (int(ctx.day) - 1) % 28 + 1
	var out: Array = []
	for id in ecology.ordered_ids:
		var e: Dictionary = ecology.species[id].ecology
		if not water in e.locations_any or not ctx.season in e.seasons_any or not ctx.weather in e.weather_any: continue
		if e.has("area") or (e.has("day_of_season") and int(e.day_of_season) != day_of_season): continue
		if e.minute_windows_any.any(func(w): return int(ctx.minute) % 1440 >= int(w[0]) and int(ctx.minute) % 1440 < int(w[1])): out.append(id)
	out.sort()
	return out

func pool(ctx: Dictionary, label: String) -> void:
	var wanted = table_pool(ctx)
	var result = cast(ctx)
	if wanted.is_empty():
		check(not result.ok, label + " has nothing to catch")
		return
	check(result.ok, label + " prepares")
	if not result.ok: return
	var actual: Array = result.candidate_ids.duplicate()
	actual.sort()
	check(actual == wanted, label + " exact pool")

func _initialize() -> void:
	var loaded = Ecology.load_default()
	check(loaded.ok, "source catalog loads")
	if not loaded.ok:
		quit(1)
		return
	ecology = loaded.configuration
	config = Farm.configuration()
	check(Farm.validate_configuration(config, ecology).is_empty(), "default valid")
	check(config.enabled_species.size() == 60 and ecology.species.size() == 60, "all sixty fish enabled")
	check(Ecology.species_id("鲤鱼") in table_pool(context().merged({"season": "spring"})), "carp in a spring pond")
	var ctx = context()
	for season in ["spring", "summer", "autumn", "winter"]:
		for weather in ["sun", "rain"]:
			ctx.season = season; ctx.weather = weather
			ctx.day = 1 + 28 * ["spring", "summer", "autumn", "winter"].find(season)
			pool(ctx, season + " " + weather)
	ctx = context()
	for minute in [539, 540, 1019, 1020, 1439, 1440, 1559]:
		ctx.minute = minute
		var result = cast(ctx)
		check(result.ok == not table_pool(ctx).is_empty(), "minute accepted " + str(minute))
		if result.ok: check(sorted(result.candidate_ids) == table_pool(ctx), "half-open time windows from the table " + str(minute))
	ctx.minute = 0
	var midnight = cast(ctx)
	ctx.minute = 1440
	check(cast(ctx).candidate_ids == midnight.candidate_ids, "extended day normalizes midnight without changing source season")
	ctx = context()
	for weather in Ecology.WEATHER:
		ctx.weather = weather
		var result = cast(ctx)
		check(result.ok == not table_pool(ctx).is_empty(), "legal weather " + weather)
		if result.ok: check(sorted(result.candidate_ids) == table_pool(ctx), "weather from the table " + weather)
	for season in Ecology.SEASON_IDS:
		ctx.season = season
		var result = cast(ctx)
		for id in result.candidate_ids: check(Farm.IDS.has(id), "no off-farm fish")
	ctx = context()
	var before = JSON.stringify([config, ecology, ctx])
	var first = cast(ctx)
	check(first == cast(ctx), "identical seed and inputs identical result")
	check(before == JSON.stringify([config, ecology, ctx]), "no caller mutation")
	check(first.encounter.measured_size_cm == null and first.encounter.xp_rank == null, "unknowns remain unknown")
	check(not first.resources_checked and not first.runtime_changes_applied, "no host authority claimed")
	var detached = cast(ctx)
	detached.encounter.species_id = "forged"
	detached.engine_config.reel_speed = 999
	check(first == cast(ctx), "outputs detached")
	seed(314159)
	var expected_random = randi()
	seed(314159)
	cast(ctx)
	check(randi() == expected_random, "global RNG untouched")
	_negative_tests()
	_engine_tests()
	print("GAME FISHING: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _negative_tests() -> void:
	for field in Farm.CONTEXT_KEYS:
		var ctx = context()
		ctx.erase(field)
		check(not cast(ctx).ok, "missing context " + field)
	for field in ["species_id", "quality", "price", "size", "available_locations", "enabled_species", "verified_gates", "reward"]:
		var ctx = context()
		ctx[field] = "forged"
		check(not cast(ctx).ok, "untrusted context field " + field)
	for pair in [["runtime_map_id", "forest"], ["runtime_map_id", 1], ["site_id", "shrine_pond"], ["season", "unknown"], ["weather", "unknown"], ["day", 0], ["day", 1.0], ["minute", -1], ["minute", 1560], ["minute", 600.0], ["minute", NAN], ["player_position", [NAN, 550]], ["player_position", [INF, 550]], ["player_position", [true, 550]], ["player_position", [1080]], ["player_position", Vector2(1080, 550)], ["player_position", [1185, 550]]]:
		var ctx = context()
		ctx[pair[0]] = pair[1]
		check(not cast(ctx).ok, "invalid context " + str(pair))
	var boundary = context()
	boundary.player_position = [1184, 550]
	check(cast(boundary).ok, "reach inclusive boundary")
	for invalid in [42.0, true, "42", null]:
		check(not Farm.prepare_cast(config, ecology, context(), invalid, "fish:1").ok, "invalid seed " + str(invalid))
	for invalid in ["", "fish bad", 1, null]:
		check(not Farm.prepare_cast(config, ecology, context(), 42, invalid).ok, "invalid session " + str(invalid))
	for value in [0, -1, 1.0, NAN, INF, true, 1000001]:
		var altered = config.duplicate(true)
		altered.weights.fish = value
		check(not cast(null, altered).ok, "invalid weight " + str(value))
	for field in config:
		var altered = config.duplicate(true)
		altered.erase(field)
		check(not cast(null, altered).ok, "missing configuration " + field)
	for field in config:
		var malformed = config.duplicate(true)
		malformed[field] = 17
		check(not cast(null, malformed).ok, "wrong configuration type " + field)
	var altered = config.duplicate(true)
	altered.enabled_species.append(ecology.ordered_ids[4])
	check(not cast(null, altered).ok, "cannot open forest fish")
	altered = config.duplicate(true)
	altered.sites.farm_pond.source_location = "汐见港"
	check(not cast(null, altered).ok, "cannot broaden map")
	altered = config.duplicate(true)
	altered.weights["not_a_fish"] = 1
	check(not cast(null, altered).ok, "extra weight rejected")
	for field in Session.NUMBERS:
		altered = config.duplicate(true)
		altered.profiles.rush.engine_config.erase(field)
		check(not cast(null, altered).ok, "incomplete unused profile " + field)
	for pair in [["style", "endurance"], ["treasure_chance", 0.15], ["swim_speed", NAN], ["tease_count", 0], ["reward", {"money": 100}]]:
		altered = config.duplicate(true)
		altered.profiles.rush.engine_config[pair[0]] = pair[1]
		check(not cast(null, altered).ok, "invalid profile " + str(pair))
	altered = config.duplicate(true)
	altered.profiles.rush.reward = 10
	check(not cast(null, altered).ok, "profile wrapper extras rejected")
	altered = config.duplicate(true)
	altered.profiles.cunning.engine_config.reel_speed = 0.15
	altered.profiles.cunning.id = "working_cunning_v2"
	altered.weights.fish = 2
	altered.selection_policy_id = "explicit_working_weights_v2"
	check(cast(null, altered).ok, "explicit complete replacement allowed")
	var bad_ecology = ecology.duplicate(true)
	bad_ecology.species.fish.source_sale_price = 999
	check(not Farm.prepare_cast(config, bad_ecology, context(), 42, "fish:1").ok, "source tampering rejected")

func _engine_tests() -> void:
	var styles = {}
	var identities = {}
	# Coverage-only seed sweep; probabilities are provisional, never sourced rarity.
	for random_seed in 100:
		var result = cast(null, null, random_seed, "fish:" + str(random_seed))
		check(result.ok, "seeded cast valid")
		if not result.ok: continue
		identities[result.encounter.species_id] = true
		styles[result.engine_config.style] = result
	var winter = context()
	winter.season = "winter"
	var crucian = cast(winter)
	if crucian.ok: identities[crucian.encounter.species_id] = true
	# 2026-11-09 新鱼：夏天下雨的池塘里能钓到的都能被随机挑中；性格按这些鱼有的来。
	check(identities.size() >= mini(3, table_pool(context()).size()), "several identities selectable in valid ecology")
	check(styles.size() >= 1, "engine styles selected")
	for style in styles:
		var prepared: Dictionary = styles[style]
		var game = Session.new()
		check(game.configure(prepared.engine_config, 19, prepared.encounter.session_id).is_empty(), "real engine configure " + style)
		var phases = {}
		for tick in 6000:
			var snapshot = game.snapshot()
			phases[snapshot.phase] = true
			if snapshot.state == "TERMINAL": break
			if snapshot.state == "BITE": game.pull_hook()
			var pulling: bool = snapshot.state == "FIGHT" and snapshot.tension < 0.55
			game.advance(0.01, pulling and snapshot.swim_direction >= 0, pulling and snapshot.swim_direction < 0)
		var receipt = game.claim_result()
		check(not receipt.is_empty() and receipt.get("caught", false), "real engine successful terminal " + style)
		check(not receipt.get("treasure", true), "no treasure " + style)
		check(game.claim_result().is_empty(), "core receipt still one-shot " + style)
		check(phases.has("warning") == (style != "endurance"), "warning behavior " + style)
		check(phases.has("pause") == (style == "cunning"), "pause behavior " + style)
		check(game.snapshot().teases == 2 + (2 if style == "cunning" else 0), "source cunning extra teases " + style)
