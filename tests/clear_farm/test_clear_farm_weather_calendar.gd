extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 天气随存档（2026-11-11 主管定，找 bug 会话做）：每个存档的天气日历不同（随存档种子），同一存档读档前后一样；
## 开春第一天和日历上的九场节日固定晴、岁末祈福祭固定下雪，惊蛰日（每年春 6 日，惊蛰鲤只在这天能钓到）固定雷雨；
## 时钟配置进存档指纹（改天气权重、节日日期会换指纹，测试里的当前指纹跟着报）；天气规则改之前的旧档被拒绝（用户定旧档作废）；
## 按本档天气捉的虫读档照样核对得上。
const WorldClock = preload("res://core/world_clock.gd")
const Villagers = preload("res://runtime/villagers.gd")
const Calendar = preload("res://runtime/weather_calendar.gd")
const YEAR := 112

## 用存档自己记的时钟配置算出每天的天气（会话换天时用的就是这个函数）。
func calendar_of(s, days: int, from: int = 1) -> Array:
	var clock = WorldClock.new()
	check(clock.load_json(s._snapshot().clock).get("ok", false), "the saved clock loads")
	var out := []
	for day in range(from, from + days): out.append(clock._weather_for(day))
	return out

func same_days(a: Array, b: Array) -> int:
	var n := 0
	for i in mini(a.size(), b.size()):
		if a[i] == b[i]: n += 1
	return n

func test_each_save_has_its_own_weather() -> void:
	var a = new_session(); var b = new_session(); var c = new_session()
	var wa := calendar_of(a, YEAR * 2); var wb := calendar_of(b, YEAR * 2); var wc := calendar_of(c, YEAR * 2)
	# 两年 224 天里，换一个存档至少四分之一的日子天气不一样（随机时同天同天气约三分之一）。
	check(YEAR * 2 - same_days(wa, wb) >= 56 and YEAR * 2 - same_days(wa, wc) >= 56, "different saves have different weather: %d and %d of 224 days differ" % [YEAR * 2 - same_days(wa, wb), YEAR * 2 - same_days(wa, wc)])
	# 同一存档第 1、2 年同一天的天气不能大面积一样（原来的线性掷骰 112 天里 73 天一样）。
	var repeats := same_days(wa.slice(0, YEAR), wa.slice(YEAR, YEAR * 2))
	check(repeats <= 60, "a save's second year is not a copy of its first: %d of 112 days repeat" % repeats)
	check(a._snapshot().clock != b._snapshot().clock, "each save records its own clock seed")

func test_fixed_days() -> void:
	var festival_days := []
	for id in Villagers.config().festivals:
		var f: Dictionary = Villagers.config().festivals[id]
		festival_days.append([WorldClock.SEASONS.find(str(f.season)), int(f.day), str(f.get("name", id)), Calendar.festival_weather(str(id))])
	check(festival_days.size() == 10, "ten calendar festivals")
	# 岁末祈福祭固定下雪（高桥由纪 8 心写的是祈福祭雪夜），其余九场晴。
	check(festival_days.filter(func(f): return f[3] == "sun").size() == 9 and festival_days.any(func(f): return f[2] == "岁末祈福祭" and f[3] == "snow"), "nine festivals sunny, the year-end prayer snowy")
	for round in 3:
		var s = new_session()
		var weather := calendar_of(s, YEAR * 3)
		for year in 3:
			check(weather[year * YEAR] == "sun", "spring 1 is sunny in year %d" % (year + 1))
			check(weather[year * YEAR + 5] == "storm", "spring 6 (惊蛰) is a thunderstorm in year %d" % (year + 1))
			for f in festival_days:
				check(weather[year * YEAR + f[0] * 28 + f[1] - 1] == f[3], "%s is %s in year %d" % [f[2], f[3], year + 1])

func test_weather_follows_the_calendar() -> void:
	var s = new_session()
	var expected := calendar_of(s, 40)
	check(str(s.view().weather) == expected[0], "day 1 weather comes from the save's calendar")
	var path := temp_root + "/weather_calendar.json"
	for day in range(1, 36):
		check(str(s.view().forecast) == expected[day], "day %d forecast is tomorrow's calendar weather" % day)
		home(s); run(s, "sleep")
		check(str(s.view().weather) == expected[day], "day %d weather comes from the save's calendar" % (day + 1))
	check(s.save_game(path).get("ok", false), "save the weather calendar")
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(path).get("ok", false), "reload the weather calendar")
	check(calendar_of(loaded, 60) == calendar_of(s, 60), "reloading keeps the same weather calendar")

func test_clock_config_is_checked() -> void:
	var s = new_session()
	check(Calendar.template().has("fixed"), "the clock template carries the fixed weather days")
	check(s._fingerprint_inputs().get("clock") == Calendar.template(), "the save fingerprint covers the clock configuration (weights and fixed days)")
	var path := temp_root + "/weather_seed.json"
	check(s.save_game(path).get("ok", false), "save for the seed check")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	var root = JSON.parse_string(envelope.payload)
	var clock = JSON.parse_string(str(root.state.domains.game.clock))
	# 测试夹具：存档里的时钟种子改成别的（不经升级的存档时钟配置必须是本档的）。
	clock.config.seed = (int(clock.config.seed) + 1) % 2147483647
	root.state.domains.game.clock = JSON.stringify(clock)
	envelope.payload = JSON.stringify(root); envelope.checksum = envelope.payload.sha256_text()
	var bad := temp_root + "/weather_seed_bad.json"
	var f := FileAccess.open(bad, FileAccess.WRITE); f.store_string(JSON.stringify(envelope)); f.close()
	var refused = Session.new(); refused.configure_map("clear_farm")
	check(refused.load_game(bad).get("error", "") == "clock_configuration_mismatch", "a save with another save's weather seed is refused")
	# 天气规则改之前的存档（用户 2026-11-11 定旧档作废）：改动前的指纹不在升级表里，读档报“版本或配置不符”（存档页显示不兼容）；
	# 按更早的旧指纹走升级的，时钟还是默认种子、没有固定天气日，升级不改时钟，照样拒绝，不会读进一份天气对不上的存档。
	clock.config = WorldClock.defaults()
	root.state.domains.game.clock = JSON.stringify(clock)
	envelope.payload = JSON.stringify(root); envelope.checksum = envelope.payload.sha256_text()
	var old := temp_root + "/weather_old_clock.json"
	envelope.config_hash = "f27787a696338465f5105cb13870142f848987031cea9e7ede14cd9f009663de"
	f = FileAccess.open(old, FileAccess.WRITE); f.store_string(JSON.stringify(envelope)); f.close()
	var before_change = Session.new(); before_change.configure_map("clear_farm")
	check(before_change.load_game(old).get("error", "") == "save_version_or_config", "a save from before the weather change is refused as another version")
	envelope.config_hash = Session.PRIOR_CLEAR_FINGERPRINTS.back()
	f = FileAccess.open(old, FileAccess.WRITE); f.store_string(JSON.stringify(envelope)); f.close()
	var older = Session.new(); older.configure_map("clear_farm")
	check(older.load_game(old).get("error", "") == "clock_configuration_mismatch", "an older save upgraded with the old default clock is still refused")

func test_insects_caught_by_this_saves_weather_reload() -> void:
	var s = new_session()
	var caught := 0; var weathers := {}
	for day in 20:
		for point in s.view().capture_points:
			if not point.available: continue
			goto(s, point.area, Map.capture_spot(point.id))
			var got = s.command("capture", {"point_id": point.id})
			if got.get("ok", false) and got.get("result", {}).has("insect_id"):
				caught += 1; weathers[str(s.view().weather)] = true
		home(s); run(s, "sleep")
	check(caught >= 5 and weathers.size() >= 2, "caught insects on days of different weather: %d insects, weather %s" % [caught, str(weathers.keys())])
	var path := temp_root + "/weather_insects.json"
	check(s.save_game(path).get("ok", false), "save the caught insects")
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	var result = loaded.load_game(path)
	check(result.get("ok", false), "insects caught under this save's weather re-validate on load: " + str(result))

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_each_save_has_its_own_weather()
	test_fixed_days()
	test_weather_follows_the_calendar()
	test_clock_config_is_checked()
	test_insects_caught_by_this_saves_weather_reload()
	print("Clear farm weather calendar: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
