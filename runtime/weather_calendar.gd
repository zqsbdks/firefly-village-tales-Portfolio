extends RefCounted
## 天气日历（2026-11-11 主管定）：每个存档的天气随存档种子不同；开春第一天和日历上的十场节日固定晴（岁末祈福祭例外，固定下雪，见 FESTIVAL_WEATHER），
## 惊蛰日（每年春 6 日，惊蛰鲤只在这天的雷雨里能钓到）固定雷雨。会话、捕虫复核、检查工具都从这里取时钟配置，
## 同一个存档算出来的天气处处一样。整份配置（各季权重和固定天气日）进存档指纹（game_session._fingerprint_inputs），
## 以后改权重或节日日期会换存档指纹；旧档要读进来得另写迁移（过去日子的天气要按旧配置算，捉虫复核、积水靠它），现在没做。
## 两社联合祭典（惊蛰宫修完第二天办一次）不在日历上，时钟事先不知道是哪天，不在固定天气里。
## 2026-11-15 规则表统一：各季权重、固定天气日（开春第一天、节日、惊蛰日）都在 config/weather.json，这里只按表拼时钟配置；
## 节日日期照旧读 config/villagers.json 的 festivals。拼出来的配置和原来常量拼的逐字节一样（存档指纹不变）。
const WorldClock = preload("../core/world_clock.gd")
const Rules = preload("res://runtime/rule_tables.gd")
const VILLAGERS = "res://config/villagers.json"
static var _template := {}
static var _weather := {}
static var _clock = null
static var _clock_seed := -1

## 节日那天的天气（表里 festivals：默认晴，例外照 except）。
static func festival_weather(id: String) -> String:
	var f: Dictionary = Rules.weather().get("festivals", {})
	return str(f.get("except", {}).get(id, {}).get("weather", f.get("default", "sun")))

## 各季权重，按时钟的天气顺序（WorldClock.WEATHER）排成数组。
static func weights() -> Dictionary:
	var out := {}
	var table: Dictionary = Rules.weather().get("weights", {})
	for season in WorldClock.SEASONS:
		var row := []
		for w in WorldClock.WEATHER: row.append(int(table.get(season, {}).get(w, 0)))
		out[season] = row
	return out

static func _fix(fixed: Dictionary, season: String, day: int, weather: String) -> void:
	if not fixed.has(season): fixed[season] = {}
	fixed[season][str(day)] = weather

## 不带存档种子的整份配置（种子留默认值；存档指纹用它）。
static func template() -> Dictionary:
	if _template.is_empty():
		var c: Dictionary = WorldClock.defaults()
		c["weights"] = weights()
		var fixed := {}
		var table := Rules.weather()
		for f in table.get("fixed_days", []): _fix(fixed, str(f.season), int(f.day), str(f.weather))
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(VILLAGERS))
		var festivals: Dictionary = parsed.get("festivals", {}) if parsed is Dictionary else {}
		for id in festivals:
			var f: Dictionary = festivals[id]
			_fix(fixed, str(f.season), int(f.day), festival_weather(str(id)))
		for f in table.get("fixed_after_festivals", []): _fix(fixed, str(f.season), int(f.day), str(f.weather))
		c["fixed"] = fixed
		_template = c
	return _template.duplicate(true)

## 这个存档的时钟种子：和捕虫种子（InsectLife.seed_for）取自同一个存档号，捕虫复核拿捕虫种子就能还原那天的天气。
static func seed_for(identity: String) -> int:
	return seed_from_capture(int(identity.sha256_text().substr(0, 8).hex_to_int() % 2147483648))

## 捕虫种子换成时钟种子（时钟种子最大 2147483646）。
static func seed_from_capture(capture_seed: int) -> int:
	return capture_seed % 2147483647

## 这个种子的整份时钟配置（新档、读档核对、升级都用它）。
static func config(seed_value: int) -> Dictionary:
	var c := template()
	c.seed = seed_value
	return c

## 某个存档某天的天气（和那个存档的时钟算的一样；算过的记住）。
static func weather_on(seed_value: int, day: int) -> String:
	var key := "%d|%d" % [seed_value, day]
	if not _weather.has(key):
		if _weather.size() > 20000: _weather.clear()
		if _clock == null or _clock_seed != seed_value:
			_clock = WorldClock.new()
			_clock.configure(config(seed_value))
			_clock_seed = seed_value
		_weather[key] = _clock._weather_for(day)
	return _weather[key]
