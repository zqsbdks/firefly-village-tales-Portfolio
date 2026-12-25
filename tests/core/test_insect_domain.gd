extends SceneTree
## 档案 §11 (用户 2026-11-01): six attributes in species ranges, 10 levels, breeding keeps the higher
## parent value, fusion turns any two insects into one.
const Domain = preload("res://core/insect_domain.gd")
func bug(id: String, value: int = 10) -> Dictionary:
	var b = {"id": id, "species": "甲", "element": "甲", "adult": true, "level": 5, "affection": 50, "stars": 1, "stats": {}, "fed": {}, "growth": {}, "skills": []}
	for attr in Domain.ATTRS:
		b.stats[attr] = value
		b.fed[attr] = 0
		b.growth[attr] = 1
	return b
func ranges(low: int, high: int) -> Dictionary:
	var r = {}; var g = {}
	for attr in Domain.ATTRS:
		r[attr] = [low, high]; g[attr] = 2.0
	return {"element": "甲", "stars": 1, "range": r, "growth": g}
var checks = 0
var failures = 0
func check(condition: bool, _label: String = ""):
	checks += 1
	if not condition:
		failures += 1
		push_error("CHECK_FAILED_%d" % checks)
func _init():
	var d = Domain.new({}, 42)
	check(d.register(bug("a")).ok)
	var b = bug("b")
	b.species = "乙"
	check(d.register(b).ok)
	var before = d.snapshot()
	check(not d.feed("a", -1, {}).ok)
	check(d.snapshot() == before)
	check(d.feed("a", 2, {"攻击": 50}, 40).ok)
	check(d.state.bugs.a.fed["攻击"] == 30 and d.state.bugs.a.level == 5 and d.state.bugs.a.xp == 240)
	check(d.stats("a").values["攻击"] == 10 + 1 * 4 + 30)
	check(not d.feed("a", 2, {}).ok)
	check(not d.feed("b", 2, {"魔攻": 1}).ok)
	check(not d.start_pair("box", "a", "b").ok)
	check(not d.start_pair("box", "a", "b", "teach").ok)
	check(d.gain_xp("a", 100000).ok and d.state.bugs.a.level == Domain.MAX_LEVEL)
	var too_high = bug("too_high")
	too_high.level = 11
	check(not d.register(too_high).ok)
	var saved = JSON.parse_string(JSON.stringify(d.snapshot()))
	var restored = Domain.new()
	check(restored.load_snapshot(saved).ok)
	check(restored.stats("a").ok)

	before = restored.snapshot()
	for key in before.keys():
		var bad = before.duplicate(true)
		bad.erase(key)
		check(not restored.load_snapshot(bad).ok)
		check(restored.snapshot() == before)
	for mutate in ["nan", "version", "old_field", "fed_cap", "missing_attr"]:
		var bad = before.duplicate(true)
		if mutate == "nan": bad.bugs.a.stats["血量"] = NAN
		if mutate == "version": bad.version = 1
		if mutate == "old_field": bad.bugs.a.stats["魔攻"] = 3
		if mutate == "fed_cap": bad.bugs.a.fed["血量"] = 31
		if mutate == "missing_attr": bad.bugs.a.stats.erase("敏捷")
		check(not restored.load_snapshot(bad).ok)
		check(restored.snapshot() == before)

	# Breeding: same species, adults, affection 30; each attribute is the higher parent value.
	var breeder = Domain.new({"species_data": {"甲": ranges(5, 40)}}, 5)
	var p1 = bug("p1", 10); p1.stats["攻击"] = 30
	var p2 = bug("p2", 20); p2.stats["攻击"] = 12
	check(breeder.register(p1).ok)
	check(breeder.register(p2).ok)
	check(breeder.start_pair("nest", "p1", "p2").ok)
	for day in range(1, 4): check(breeder.advance_day(day).ok)
	check(breeder.resolve_pair("nest", 3, 15).ok)
	var child = breeder.state.bugs.born_1
	check(child.stats["攻击"] <= 40 and child.stats["攻击"] >= 20 and child.level == 1 and child.skills.is_empty() and child.generation == 2, "bonus added, capped at the maximum; second generation")
	check(breeder.state.bugs.size() == 3)
	before = breeder.snapshot()
	check(not breeder.resolve_pair("nest").ok)
	check(not breeder.birth(breeder.state.pairs.nest).ok)
	check(not breeder.birth(breeder.state.pairs.nest.duplicate(true)).ok)
	check(breeder.snapshot() == before)
	for field in ["affection", "species"]:
		var gate = Domain.new({"species_data": {"甲": ranges(5, 40)}})
		var x = bug("x"); var y = bug("y")
		if field == "affection": y.affection = 29
		if field == "species": y.species = "乙"
		check(gate.register(x).ok and gate.register(y).ok)
		check(not gate.start_pair("box", "x", "y").ok)

	# 用户 2026-11-09：没有幼虫，虫箱只收成虫；区间位置换算留给旧档幼虫换成虫用。
	var larva = bug("larva", 10)
	larva.adult = false
	check(not Domain.new().register(larva).ok, "larvae are no longer kept")
	check(not Domain.new().has_method("metamorphose"), "metamorphosis is gone")
	check(Domain.rescale(bug("r", 10).stats, ranges(0, 20).range, ranges(100, 200).range)["血量"] == 150)

	# Fusion: any two insects become one level-1 insect with both looks.
	var fusion = Domain.new({}, 1)
	var f1 = bug("f1", 10); f1.stats["速度"] = 50; f1.growth["速度"] = 3
	var f2 = bug("f2", 20); f2.species = "乙"; f2.element = "翅"; f2.level = 8
	check(fusion.register(f1).ok and fusion.register(f2).ok)
	check(not fusion.fuse("f1", "f1", [], "f1", "fused_1").ok)
	check(not fusion.fuse("f1", "f2", [], "nobody", "fused_1").ok)
	check(fusion.fuse("f1", "f2", ["撞击", "翅击"], "f2", "fused_1").ok)
	var fused = fusion.state.bugs.fused_1
	check(not fusion.state.bugs.has("f1") and not fusion.state.bugs.has("f2"), "both insects are used up")
	check(fused.level == 1 and fused.stats["速度"] == 50 and fused.stats["血量"] == 20 and fused.growth["速度"] == 3, "higher value and growth of each attribute")
	check(fused.parts == ["甲", "乙"] and fused.passive == "乙" and fused.skills == ["撞击", "翅击"])
	var again = bug("f3"); again.species = "丙"
	check(fusion.register(again).ok and not fusion.fuse("fused_1", "f3", [], "fused_1", "fused_2").ok and fusion.state.bugs.has("fused_1"), "a fused insect cannot fuse again (用户 2026-11-09)")
	var bodies = Domain.new({}, 1)
	var m = bug("m", 10); m.length = 420; var o = bug("o", 20); o.species = "乙"; o.element = "翅"; o.length = 90
	check(bodies.register(m).ok and bodies.register(o).ok)
	check(not bodies.fuse("m", "o", [], "m", "bad", {"tail": "甲"}).ok and not bodies.fuse("m", "o", [], "m", "bad", {"body": "丙"}).ok, "looks only name known parts of the two")
	check(bodies.fuse("m", "o", [], "o", "mo", {"body": "甲", "head": "乙", "jaws": "甲", "wings": "乙", "legs": "甲"}).ok, "fusion with random looks")
	var mo = bodies.state.bugs.mo
	check(mo.species == "甲" and mo.element == "甲" and mo.length == 420 and mo.looks.head == "乙" and mo.passive == "乙", "species, element and length follow the main body")
	check(Domain.new().load_snapshot(JSON.parse_string(JSON.stringify(fusion.snapshot()))).ok)
	var no_breed = Domain.new({"species_data": {"甲": ranges(5, 40)}})
	var fx = fused.duplicate(true); fx.id = "fx"; fx.affection = 50
	var fy = bug("fy")
	check(no_breed.register(fx).ok and no_breed.register(fy).ok and not no_breed.start_pair("box", "fx", "fy").ok, "fused insects do not breed")
	var bad_parts = bug("bad_parts"); bad_parts["parts"] = ["甲"]; bad_parts["passive"] = "甲"
	check(not no_breed.register(bad_parts).ok)

	for bad_config in [{"species_data": {"乙": 7}}, {"species_data": {"甲": {"range": 7}}}, {"species_data": {"甲": {"growth": {"血量": NAN}}}}, {"species_data": 7}]:
		var bad_service = Domain.new(bad_config)
		check(not bad_service.valid_config())
		check(not bad_service.register(bug("x")).ok)
		check(not bad_service.resolve_pair("x").ok)
	var numeric = Domain.new()
	check(numeric.register(bug("large")).ok)
	check(numeric.feed("large", 1e300, {}).ok)
	check(numeric.state.bugs.large.affection == 100)
	check(Domain.new().load_snapshot(JSON.parse_string(JSON.stringify(numeric.snapshot()))).ok)
	var oversized = bug("overflow")
	oversized.growth["血量"] = 1e308
	check(numeric.register(oversized).ok)
	check(not numeric.stats("overflow").ok)
	# 遗传带运气（用户 2026-11-09）：七成随高、三成随低、一成小幅变异，不出范围。
	var luck = Domain.new({"species_data": {"甲": ranges(5, 40)}}, 77)
	var h = bug("h", 30); h.affection = 40; var l = bug("l", 12); l.affection = 40
	check(luck.register(h).ok and luck.register(l).ok)
	var tally = {"high": 0, "low": 0, "other": 0}; var nights = 0
	for n in 300:
		check(luck.start_pair("b", "h", "l").ok)
		for i in 3:
			nights += 1; luck.advance_day(nights)
		var born = luck.resolve_pair("b")
		var v = int(luck.state.bugs[born.id].stats["攻击"])
		tally["high" if v == 30 else "low" if v == 12 else "other"] += 1
		check(v >= 5 and v <= 40 and (abs(v - 30) <= 4 or abs(v - 12) <= 4), "a mutation is only a few points")
		luck.state.bugs.erase(born.id); luck.clear_pair("b")
	check(tally.high > 160 and tally.high < 220 and tally.low > 60 and tally.low < 110 and tally.other > 10 and tally.other < 60, "about 63% high, 27% low, 10% mutated: " + str(tally))
	var g2 = bug("g2"); g2.generation = 4
	check(Domain.generation_of(g2) == 4 and Domain.generation_of(bug("wild")) == 1, "wild insects are the first generation")
	check(is_equal_approx(Domain.breed_shiny_chance({"shiny": true}, {}, 0.005), 0.10) and is_equal_approx(Domain.breed_shiny_chance({"shiny": true}, {"shiny": true}, 0.005), 0.25) and is_equal_approx(Domain.breed_shiny_chance({}, {}, 0.005), 0.005), "shiny parents pass the colour on")

	# 升级学招（用户 2026-11-09）：每升一级攒一次机会，二选一，招式格满了由玩家选忘掉哪招，也可以不学。
	var school = Domain.new({}, 3)
	var pupil = bug("pupil"); pupil.level = 1; pupil.skills = ["撞击", "硬化", "冲锋", "撕咬"]
	check(school.register(pupil).ok and not school.learn_skill("pupil", "飞踢", "撞击", ["飞踢"]).ok, "nothing to learn before a level-up")
	check(school.gain_xp("pupil", Domain.xp_for_level(3)).ok and int(school.state.bugs.pupil.learn) == 2, "two level-ups, two chances")
	check(not school.learn_skill("pupil", "飞踢", "", ["飞踢", "毒针"]).ok, "full slots need a skill to forget")
	check(not school.learn_skill("pupil", "乱学", "撞击", ["飞踢", "毒针"]).ok and not school.learn_skill("pupil", "硬化", "撞击", ["硬化"]).ok, "only an offered, unknown skill")
	check(school.learn_skill("pupil", "飞踢", "硬化", ["飞踢", "毒针"]).ok and school.state.bugs.pupil.skills == ["撞击", "飞踢", "冲锋", "撕咬"], "the new skill takes the forgotten one's slot")
	check(school.learn_skill("pupil", "", "", ["毒针"]).ok and not school.state.bugs.pupil.has("learn"), "skipping uses the chance")
	check(Domain.new().load_snapshot(JSON.parse_string(JSON.stringify(school.snapshot()))).ok)

	# 体长与体型倍率（用户 2026-11-09）：体长只决定在本档里的位置，各档不重叠。
	check(is_equal_approx(Domain.size_scale(1.0, 0.5), 1.0) and is_equal_approx(Domain.size_scale(0.75, 0.0), 0.68) and is_equal_approx(Domain.size_scale(1.5, 1.0), 1.6), "band ends and the old middle value")
	var bands_ok = true
	for i in Domain.SIZE_BANDS.size() - 1: bands_ok = bands_ok and Domain.size_scale(Domain.SIZE_BANDS[i][0], 1.0) < Domain.size_scale(Domain.SIZE_BANDS[i + 1][0], 0.0)
	check(bands_ok, "the largest of a tier stays smaller than the smallest of the next")
	check(is_equal_approx(Domain.length_place(450, [300, 600]), 0.5) and Domain.length_place(null, [1, 2]) == 0.5 and Domain.length_place(9999, [300, 600]) == 1.0, "length place inside the species range")
	var sized = ranges(5, 40); sized["length"] = [300, 550]
	var tall = Domain.new({"species_data": {"甲": sized}}, 9)
	var t1 = bug("t1"); t1.length = 520; t1.affection = 40
	var t2 = bug("t2"); t2.length = 540; t2.affection = 40
	check(tall.register(t1).ok and tall.register(t2).ok and tall.start_pair("box", "t1", "t2").ok)
	for day in range(1, 4): check(tall.advance_day(day).ok)
	check(tall.resolve_pair("box").ok and int(tall.state.bugs.born_1.length) >= 505 and int(tall.state.bugs.born_1.length) <= 550, "big parents, big young (inside the range)")
	var no_length = bug("nl"); no_length.length = 0
	check(not Domain.new().register(no_length).ok, "length must be positive")
	print("INSECT_DOMAIN: checks=%d failures=%d" % [checks, failures])
	if failures == 0: print("INSECT_DOMAIN_TESTS_PASS")
	quit(0 if failures == 0 else 1)
