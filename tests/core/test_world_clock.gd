extends SceneTree
const Clock = preload("res://core/world_clock.gd")
var checks = 0
var failures = 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)
func forced(weather: String):
	var c = Clock.new()
	var config = Clock.defaults()
	for season in Clock.SEASONS:
		config.weights[season] = [0, 0, 0, 0, 0, 0, 0]
		config.weights[season][Clock.WEATHER.find(weather)] = 1
	check(c.configure(config).ok, "forced weather configured")
	return c
func _initialize() -> void:
	var c = Clock.new()
	check(c.snapshot().minute == 360 and c.snapshot().hp == 100, "initial")
	c.advance_real(9)
	check(c.snapshot().minute == 360, "partial interval")
	c.set_paused(true)
	c.advance_real(1000)
	c.set_paused(false)
	c.advance_real(1)
	check(c.snapshot().minute == 370, "paused time never catches up")
	for speed in Clock.SPEEDS:
		var cfg = Clock.defaults()
		cfg.speed = speed
		check(c.configure(cfg).ok, "speed config")
		c.advance_real(Clock.SPEEDS[speed])
		check(c.snapshot().minute == 370, "speed tick")
	# 用户 2026-11-13：开局体力上限 300、硬封 1000；旧档（上限 100 起）读档时补 200。
	c = Clock.new()
	check(c.snapshot().max_stamina == 300 and c.snapshot().stamina == 300, "start stamina 300")
	check(c.raise_max_stamina(900).ok and c.snapshot().max_stamina == 1000, "stamina cap hard limit 1000")
	var at_cap = c.raise_max_stamina(5)
	check(at_cap.ok and at_cap.raised == 0.0 and c.snapshot().max_stamina == 1000, "nothing added at the cap")
	c = Clock.new()
	var legacy_doc = JSON.parse_string(c.to_json())
	legacy_doc.state.max_stamina = 120.0
	legacy_doc.state.stamina = 100.0
	var old_clock = Clock.new()
	check(old_clock.load_json(JSON.stringify(legacy_doc)).ok and old_clock.snapshot().max_stamina == 320 and old_clock.snapshot().stamina == 100, "old save stamina cap moves up by 200")
	c = Clock.new()
	c.spend_stamina(300)
	check(c.movement_multiplier() == 0.3 and c.snapshot().hp == 100, "exhaustion independent")
	c.eat(20)
	check(c.movement_multiplier() == 0.3, "exhaustion persists after food")
	var clone = Clock.new()
	check(clone.load_json(c.to_json()).ok and clone.movement_multiplier() == 0.3, "exhaustion roundtrip")
	c.damage(40)
	c.eat(100)
	check(c.snapshot().hp == 100, "food default half HP")
	c.eat(c.snapshot().max_stamina)  # 上限 2026-11-13 起是 300，上面吃完体力还没满，先吃满再查
	check(c.snapshot().stamina == c.snapshot().max_stamina and not c.eat(20).ok, "full food no benefit")
	c.damage(10)
	check(c.eat(0, 10).ok, "HP-only food")
	var e = c.sleep().events
	check(e.size() == 1 and e[0].request.reason == "sleep", "sleep event")
	check(c.sleep().events.is_empty() and c.damage(100).events.is_empty() and c.advance_real(2000).events.is_empty(), "day end unique")
	check(clone.load_json(c.to_json()).ok, "pending roundtrip")
	var pending_before = c.to_json()
	var prepared = c.prepare_day_end("day_end:1")
	check(prepared.ok and c.to_json() == pending_before, "day end preview pure")
	check(clone.load_json(prepared.next_save_json).ok and clone.snapshot().day == 2, "atomic next-state candidate")
	check(not c.commit_day_end("wrong").ok and c.commit_day_end("day_end:1").ok, "matching commit")
	check(c.snapshot().day == 2 and c.snapshot().hp == 100 and c.movement_multiplier() == 1, "normal morning")
	check(not c.commit_day_end("day_end:1").ok, "commit no replay")
	c = Clock.new()
	e = c.advance_real(1200).events
	check(e.size() == 1 and c.snapshot().minute == 1560 and e[0].request.reason == "timeout", "20min full day")
	check(e[0].request.loss_selection_request.per_slot == 1 and e[0].request.medical_fee_cap == 100, "loss request only")
	c.commit_day_end("day_end:1")
	check(c.snapshot().hp == 50 and c.snapshot().stamina == 150, "timeout recovery")
	c.damage(50)
	check(c.snapshot().pending.reason == "faint", "zero hp")
	c.commit_day_end("day_end:2")
	check(c.snapshot().hp == 50, "faint half HP")
	c = forced("hail")
	c.advance_real(20)
	c.advance_real(200, false)
	check(c.snapshot().hp == 100 and c.snapshot().hail_minutes == 20, "indoor hail pause")
	check(clone.load_json(c.to_json()).ok, "hail persistence")
	clone.advance_real(10)
	check(clone.snapshot().hp == 99 and clone.snapshot().stamina == 300, "hail 30min HP only")
	c = forced("hail")
	for i in range(6):
		c.advance_real(5, true)
		c.advance_real(5, false)
	check(c.snapshot().hp == 99, "sub-tick outdoor hail exposure")
	for weather in Clock.WEATHER:
		c = forced(weather)
		check(c.effects().water_crops == (weather in ["rain", "storm", "snow"]), "water rule")
		check(c.effects().allow_grazing == (not weather in ["rain", "storm", "snow", "hail"]), "grazing rule")
		var a = c.advance_real(600, false).events
		clone = forced(weather)
		var b: Array = []
		for i in range(60): b.append_array(clone.advance_real(10, false).events)
		check(c.to_json() == clone.to_json() and a == b, "fast-forward identical " + weather)
		if weather == "storm":
			check(a.size() == 10 and a[0].include_unvisited_templates and a[0].include_fruit_trees, "global lightning indoors")
	c = Clock.new()
	for i in range(112):
		if i == 27: check(c.calendar().season == "spring" and c.calendar().day == 28, "spring28")
		if i == 28: check(c.calendar().season == "summer" and c.calendar().day == 1, "summer1")
		var predicted = c.forecast()
		c.sleep()
		c.commit_day_end("day_end:%d" % (i + 1))
		check(c.snapshot().weather == predicted, "forecast stable")
	var storm = forced("storm")
	storm.advance_real(55)
	var storm_clone = Clock.new()
	check(storm_clone.load_json(storm.to_json()).ok, "storm fractional interval load")
	check(storm_clone.advance_real(5).events.size() == 1, "restored storm emits hourly request")
	check(c.calendar().year == 2 and c.calendar().season == "spring" and c.calendar().weekday == 0, "112day year")
	var before = c.to_json()
	var cfg = Clock.defaults()
	cfg.seed = 1.5
	check(not c.configure(cfg).ok and c.to_json() == before, "bad config atomic")
	cfg = Clock.defaults()
	cfg.weights.winter = [0, 0, 0, 0, 0, 0, 0]
	check(not c.configure(cfg).ok and c.to_json() == before, "zero weight fail")
	for field in ["day", "minute", "hp", "stamina", "remainder", "hail_minutes"]:
		var doc = JSON.parse_string(before)
		doc.state[field] = -1
		check(not c.load_json(JSON.stringify(doc)).ok and c.to_json() == before, "invalid state atomic " + field)
	check(not c.load_json("{}").ok and not c.load_json("null").ok and c.to_json() == before, "malformed JSON")
	check(not c.advance_real(NAN).ok and not c.damage(INF).ok and not c.spend_stamina(-1).ok, "invalid numbers")
	var legacy = JSON.parse_string(before)
	legacy.state.erase("hp")
	legacy.state.erase("max_hp")
	check(clone.load_json(JSON.stringify(legacy)).ok and clone.snapshot().hp == 100, "legacy HP")
	var limit = forced("hail")
	var limit_doc = JSON.parse_string(limit.to_json())
	limit_doc.state.day = 1000000
	check(limit.load_json(JSON.stringify(limit_doc)).ok, "maximum day valid")
	limit.sleep()
	var limit_before = limit.to_json()
	check(not limit.prepare_day_end("day_end:1000000").ok, "maximum day preview rejected")
	check(not limit.commit_day_end("day_end:1000000").ok and limit.to_json() == limit_before, "maximum day commit atomic rejection")
	# Full precision must preserve positive values, not silently serialize them to zero.
	var tiny = Clock.new()
	var tiny_raw = tiny.to_json().replace('"hp":100.0', '"hp":1e-200').replace('"max_hp":100.0', '"max_hp":1e-200')
	check(tiny.load_json(tiny_raw).ok and tiny.snapshot().hp > 0 and tiny.snapshot().hp < 1e-199, "tiny positive raw JSON accepted exactly")
	check(clone.load_json(tiny.to_json()).ok and clone.snapshot().hp == tiny.snapshot().hp, "tiny HP precision preserved")
	tiny.damage(1e-200)
	check(tiny.commit_day_end("day_end:1").ok and clone.load_json(tiny.to_json()).ok, "tiny half recovery roundtrip")
	var sleeping = Clock.new()
	sleeping.sleep()
	for field in ["hp", "minute"]:
		var bad_pending = JSON.parse_string(sleeping.to_json())
		bad_pending.state[field] = 0 if field == "hp" else 1560
		check(not clone.load_json(JSON.stringify(bad_pending)).ok, "impossible sleep pending " + field)
	var timed_out = Clock.new()
	timed_out.advance_real(1200)
	var dead_timeout = JSON.parse_string(timed_out.to_json())
	dead_timeout.state.hp = 0
	check(not clone.load_json(JSON.stringify(dead_timeout)).ok, "dead timeout must be faint instead")
	print("world_clock checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
