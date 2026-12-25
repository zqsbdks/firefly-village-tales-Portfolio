extends RefCounted
## Pure deterministic clock. No filesystem, scene, inventory or GameState mutation.
const WEATHER = ["sun", "rain", "storm", "snow", "hail", "wind", "fog"]
const SEASONS = ["spring", "summer", "autumn", "winter"]
const SPEEDS = {"slow": 15.0, "standard": 10.0, "fast": 5.0}
var _config: Dictionary = defaults()
var _s: Dictionary = {}

static func defaults() -> Dictionary:
	# 各季天气权重为开发定（用户 2026-11-09 授权）；原件未提供weather.json，不标为原件值。
	return {"seed": 1, "speed": "standard", "weights": {
		"spring": [55, 20, 5, 0, 5, 10, 5], "summer": [50, 20, 15, 0, 5, 5, 5],
		"autumn": [55, 15, 5, 0, 5, 10, 10], "winter": [40, 0, 0, 40, 5, 10, 5]}}

## 体力起点、旧档起点、封顶和雷击几率：表里（config/balance.json 的 STAMINA、config/weather.json 的 lightning）是准，
## 核心模块不读文件（要能单独搬出去用，见 relocation 检查），所以这里抄一份，test_clear_farm_rules_tables 核对两边一样（2026-11-15 改回）。
## 开局的体力上限（_reset 里的起始值；奖励只会往上加）。用户 2026-11-13 定 100→300（先定 200，当天改 300；28 天试玩：挖矿一趟就见底；星露谷开局 270）。
static func defaults_max_stamina() -> float:
	return 300.0
## 旧档的起始值。读档时上限低于现在的起始值说明是旧档（新档最低就是起点，奖励只往上加），上限补上两者之差；当前体力不动，睡一觉回满。
const LEGACY_START_STAMINA: float = 100.0
## 雷雨每小时每棵树被劈中的几率（档案 §6）。
const LIGHTNING_PER_TREE: float = 0.015

func _init() -> void:
	_reset()

static func _number(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

static func _integer(v: Variant, low: int, high: int) -> bool:
	return _number(v) and float(v) == floor(float(v)) and v >= low and v <= high

static func _keys(d: Dictionary, names: Array) -> bool:
	return d.size() == names.size() and names.all(func(k): return d.has(k))

static func _valid_config(c: Variant) -> bool:
	if not c is Dictionary or not _keys(c, ["seed", "speed", "weights"] + (["fixed"] if c.has("fixed") else [])): return false
	if c.has("fixed") and not _valid_fixed(c.fixed): return false
	if not _integer(c.seed, 0, 2147483646) or not c.speed is String or not SPEEDS.has(c.speed): return false
	if not c.weights is Dictionary or not _keys(c.weights, SEASONS): return false
	for season in SEASONS:
		var weights = c.weights[season]
		if not weights is Array or weights.size() != 7: return false
		var total = 0
		for weight in weights:
			if not _integer(weight, 0, 1000000): return false
			total += int(weight)
		if total == 0: return false
	return true

## 固定天气日（可选，2026-11-11）：{季节: {"这季第几天": 天气}}，每年这一天都是这个天气（哪几天由游戏配置给，见 runtime/weather_calendar.gd）。
static func _valid_fixed(fixed: Variant) -> bool:
	if not fixed is Dictionary: return false
	for season in fixed:
		if not season in SEASONS or not fixed[season] is Dictionary: return false
		for day in fixed[season]:
			if not day is String or not day.is_valid_int() or str(int(day)) != day or int(day) < 1 or int(day) > 28 or not fixed[season][day] in WEATHER: return false
	return true

func configure(config: Dictionary) -> Dictionary:
	if not _valid_config(config): return {"ok": false, "error": "invalid_config"}
	_config = config.duplicate(true)
	_reset()
	return {"ok": true}

func _reset() -> void:
	_s = {"day": 1, "minute": 360, "remainder": 0.0, "paused": false,
		"hp": 100.0, "max_hp": 100.0, "stamina": defaults_max_stamina(), "max_stamina": defaults_max_stamina(),
		"exhausted": false, "hail_minutes": 0, "weather": _weather_for(1), "pending": {}}

func _roll(day: int, salt: int) -> int:
	# Small bounded arithmetic, deterministic across JSON roundtrips/platforms.
	return ((int(_config.seed) + day * 104729 + salt * 7919) * 48271) % 2147483647

## 每天的天气骰（2026-11-11）：按“种子|日子”取散列，各存档各不相同，相隔一年的同一天互不相关
## （原来用 _roll 的线性式，第 1、2 年 112 天里 73 天一样）。
func _weather_roll(day: int) -> int:
	return ("%d|weather|%d" % [int(_config.seed), day]).sha256_text().substr(0, 8).hex_to_int()

func _weather_for(day: int) -> String:
	var season: String = SEASONS[((day - 1) / 28) % 4]
	var fixed: String = str(_config.get("fixed", {}).get(season, {}).get(str((day - 1) % 28 + 1), ""))
	if fixed != "": return fixed
	var weights = _config.weights[season]
	var total = 0
	for w in weights: total += int(w)
	var value = _weather_roll(day) % total
	for i in range(7):
		value -= int(weights[i])
		if value < 0: return WEATHER[i]
	return "sun"

func snapshot() -> Dictionary:
	return _s.duplicate(true)

func calendar() -> Dictionary:
	var d = int(_s.day) - 1
	return {"year": d / 112 + 1, "season": SEASONS[(d / 28) % 4], "day": d % 28 + 1, "weekday": d % 7}

func forecast() -> String:
	return _weather_for(int(_s.day) + 1)

func effects() -> Dictionary:
	var wet = _s.weather in ["rain", "storm", "snow", "hail"]
	return {"water_crops": _s.weather in ["rain", "storm", "snow"], "allow_grazing": not wet,
		"pets_indoors": wet, "rain_schedule": wet, "roaming_insect_multiplier": 0.5 if wet else (2.0 if _s.weather == "fog" else 1.0),
		"puddles": _s.weather in ["rain", "storm"], "hail_crop_damage_request": _s.weather == "hail",
		"wind_host_effect_request": _s.weather == "wind", "fog_visual_request": _s.weather == "fog"}

## Permanent reward (wishes, orders, story): raises the stamina cap; current stamina is unchanged.
## 用户 2026-11-13：体力上限硬封 1000（起点 300，技能、修庙、滋补料理、黑川谢礼加满正好 1000）；超过的部分不加，返回里 raised 是实际加的数。
const MAX_STAMINA_CAP: float = 1000.0
func raise_max_stamina(amount: float) -> Dictionary:
	if not is_finite(amount) or amount <= 0 or not _s.pending.is_empty(): return {"ok": false}
	var room := maxf(0.0, MAX_STAMINA_CAP - _s.max_stamina)
	var added := minf(amount, room)
	_s.max_stamina += added
	return {"ok": true, "raised": added}

func set_paused(value: bool) -> void:
	_s.paused = value

func movement_multiplier() -> float:
	return 0.3 if _s.exhausted else 1.0

func spend_stamina(amount: float) -> Dictionary:
	if not is_finite(amount) or amount < 0 or not _s.pending.is_empty(): return {"ok": false}
	_s.stamina = maxf(0, _s.stamina - amount)
	if _s.stamina == 0: _s.exhausted = true
	return {"ok": true}

func eat(stamina_gain: float, health_gain: float = -1.0) -> Dictionary:
	if not is_finite(stamina_gain) or stamina_gain < 0 or not is_finite(health_gain) or (health_gain < 0 and health_gain != -1) or not _s.pending.is_empty(): return {"ok": false}
	var hp_gain = stamina_gain / 2.0 if health_gain == -1 else health_gain
	if (_s.stamina == _s.max_stamina or stamina_gain == 0) and (_s.hp == _s.max_hp or hp_gain == 0): return {"ok": false, "error": "no_benefit"}
	_s.stamina = minf(_s.max_stamina, _s.stamina + stamina_gain)
	_s.hp = minf(_s.max_hp, _s.hp + hp_gain)
	return {"ok": true}

func damage(amount: float) -> Dictionary:
	if not is_finite(amount) or amount < 0 or not _s.pending.is_empty(): return {"ok": false, "events": []}
	_s.hp = maxf(0, _s.hp - amount)
	return {"ok": true, "events": _end("faint") if _s.hp == 0 else []}

func sleep() -> Dictionary:
	return {"ok": true, "events": _end("sleep")}

func _end(reason: String) -> Array:
	if not _s.pending.is_empty(): return []
	_s.remainder = 0.0
	_s.pending = {"id": "day_end:%d" % _s.day, "day": _s.day, "reason": reason,
		"medical_fee_cap": 0 if reason == "sleep" else 100,
		"recovery_fraction": 1.0 if reason == "sleep" else 0.5,
		"loss_selection_request": {} if reason == "sleep" else {"count": 1 + _roll(_s.day, 2) % 3,
			"seed": _roll(_s.day, 3), "distinct_backpack_slots": true, "per_slot": 1,
			"protected_types": ["tool", "animal_tool", "souvenir", "recipe", "cookware", "egg"],
			"protected_ids": ["ring", "bracelet"], "protected_flags": ["important", "quest_item"],
			"exclude": ["chests", "insects"]}}
	return [{"type": "day_end_requested", "request": _s.pending.duplicate(true)}]

func advance_real(seconds: float, outdoors: bool = true) -> Dictionary:
	if not is_finite(seconds) or seconds < 0 or seconds > 86400: return {"ok": false, "events": []}
	var events: Array = []
	if _s.paused or not _s.pending.is_empty(): return {"ok": true, "events": events}
	var remaining = seconds
	var interval: float = SPEEDS[_config.speed]
	while remaining > 0 and _s.pending.is_empty():
		var step = minf(remaining, interval - _s.remainder)
		remaining -= step
		_s.remainder += step
		if outdoors and _s.weather == "hail":
			_s.hail_minutes += step * 10.0 / interval
		var tick: bool = _s.remainder >= interval - 0.00000001
		if tick:
			_s.remainder = 0.0
			_s.minute += 10
		if _s.hail_minutes >= 30.0 - 0.00000001:
			_s.hail_minutes = maxf(0, _s.hail_minutes - 30.0)
			events.append_array(damage(1).events)
		if tick and _s.weather == "storm" and _s.minute % 60 == 0:
			events.append({"type": "lightning_all_maps_requested", "id": "lightning:%d:%d" % [_s.day, _s.minute],
				"day": _s.day, "minute": _s.minute, "seed": _roll(_s.day, _s.minute), "per_tree_probability": LIGHTNING_PER_TREE,
				"include_unvisited_templates": true, "include_fruit_trees": true})
		if _s.minute >= 1560: events.append_array(_end("timeout"))
	if not _s.pending.is_empty(): _s.remainder = 0.0
	return {"ok": true, "events": events}

## Host includes next_save_json in the same durable transaction as all other domains.
func prepare_day_end(request_id: String) -> Dictionary:
	if _s.pending.is_empty() or _s.pending.id != request_id: return {"ok": false}
	var candidate = get_script().new()
	if not candidate.load_json(to_json()).ok: return {"ok": false}
	if not candidate.commit_day_end(request_id).ok: return {"ok": false}
	return {"ok": true, "request": _s.pending.duplicate(true), "next_save_json": candidate.to_json()}

## Call only after host atomically commits diary/settlement/loss/save with request id.
func commit_day_end(request_id: String) -> Dictionary:
	if _s.day >= 1000000: return {"ok": false, "error": "calendar_limit"}
	if _s.pending.is_empty() or _s.pending.id != request_id: return {"ok": false}
	var fraction: float = _s.pending.recovery_fraction
	_s.day += 1
	_s.minute = 360
	_s.remainder = 0.0
	_s.hp = _s.max_hp * fraction
	_s.stamina = _s.max_stamina * fraction
	_s.exhausted = false
	_s.hail_minutes = 0
	_s.weather = _weather_for(_s.day)
	_s.pending = {}
	return {"ok": true}

func to_json() -> String:
	return JSON.stringify({"version": 1, "config": _config, "state": _s}, "", true, true)

func load_json(raw: String) -> Dictionary:
	var doc = JSON.parse_string(raw)
	if not doc is Dictionary or not _keys(doc, ["version", "config", "state"]) or not _integer(doc.version, 1, 1) or not _valid_config(doc.config): return {"ok": false}
	var s = doc.state
	if not s is Dictionary: return {"ok": false}
	# Only HP migration is supported: older saves without both HP fields start full.
	if not s.has("hp") and not s.has("max_hp"):
		s.hp = 100.0
		s.max_hp = 100.0
	if not _keys(s, _s.keys()): return {"ok": false}
	if not _integer(s.day, 1, 1000000) or not _integer(s.minute, 360, 1560) or int(s.minute) % 10 != 0: return {"ok": false}
	if not _number(s.remainder) or s.remainder < 0 or s.remainder >= SPEEDS[doc.config.speed]: return {"ok": false}
	if not s.paused is bool or not s.exhausted is bool or not s.weather is String or not WEATHER.has(s.weather): return {"ok": false}
	for field in ["hp", "stamina", "max_hp", "max_stamina"]:
		if not _number(s[field]) or s[field] < 0 or s[field] > 1000000: return {"ok": false}
	if s.max_hp * 0.5 <= 0 or s.max_stamina * 0.5 <= 0 or s.hp > s.max_hp or s.stamina > s.max_stamina: return {"ok": false}
	if not _number(s.hail_minutes) or s.hail_minutes < 0 or s.hail_minutes >= 30 or not s.pending is Dictionary: return {"ok": false}
	if s.stamina == 0 and not s.exhausted: return {"ok": false}
	var candidate = get_script().new()
	candidate._config = doc.config.duplicate(true)
	candidate._s = s.duplicate(true)
	if s.weather != candidate._weather_for(int(s.day)): return {"ok": false}
	if not s.pending.is_empty():
		if not s.pending.get("reason", "") in ["sleep", "faint", "timeout"]: return {"ok": false}
		candidate._s.pending = {}
		candidate._end(s.pending.reason)
		if JSON.parse_string(JSON.stringify(candidate._s.pending)) != s.pending: return {"ok": false}
		if s.pending.reason != "faint" and s.hp == 0: return {"ok": false}
		if s.pending.reason == "sleep" and s.minute == 1560: return {"ok": false}
		if s.remainder != 0 or (s.pending.reason == "faint" and s.hp != 0) or (s.pending.reason == "timeout" and s.minute != 1560): return {"ok": false}
	elif s.hp == 0 or s.minute == 1560: return {"ok": false}
	_config = doc.config.duplicate(true)
	_s = s.duplicate(true)
	# 旧档补上限要落在真正读进来的状态上（2026-11-14 修：原来只补在上面校验用的 candidate 上，读完上限还是旧的）
	if float(_s.max_stamina) < defaults_max_stamina():
		_s.max_stamina = float(_s.max_stamina) + defaults_max_stamina() - LEGACY_START_STAMINA
	_s.day = int(_s.day)
	_s.minute = int(_s.minute)
	return {"ok": true}
