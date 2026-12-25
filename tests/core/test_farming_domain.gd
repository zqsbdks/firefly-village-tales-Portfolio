extends SceneTree
const Farm = preload("res://core/farming_domain.gd")
var checks = 0
var failures = 0
func check(value: bool, name: String):
	checks += 1
	if not value: failures += 1; print("FAIL: ", name)
func crops() -> Dictionary:
	return {"turnip": {"seed_item":"seed_turnip","product":"turnip","mutant":"purple_turnip","seasons":["spring"],"stage_days":[1,1,2],"regrow_days":0,"yield":1}, "corn":{"seed_item":"seed_corn","product":"corn","seasons":["summer","autumn"],"stage_days":[1,1,1],"regrow_days":2,"yield":2}}
func fertilizers() -> Dictionary:
	return {"none":{"quality":[0.845,0.12,0.03,0.005],"bonus_chance":0.2,"mutation_chance":0.01},"mutate":{"quality":[1,0,0,0],"bonus_chance":1,"mutation_chance":1},"yield":{"quality":[0,0,0,1],"bonus_chance":1,"mutation_chance":0}}
func plots() -> Dictionary:
	return {"a":{"cultivable":true},"b":{"cultivable":true},"glass":{"cultivable":true,"greenhouse":true},"rock":{"cultivable":false}}
func fresh(season: String = "spring", seed_value: int = 22):
	var f = Farm.new()
	check(f.configure(crops(), fertilizers(), plots(), seed_value, season).ok, "configure")
	return f
func _init():
	var f = fresh()
	var before = f.snapshot()
	check(not f.till("rock").ok and f.snapshot() == before, "not cultivable atomic")
	check(not f.sow("a","turnip").ok, "requires till")
	check(f.till("a").ok and f.sow("a","turnip").ok, "plant")
	check(f.stage("a") == "seed", "seed")
	check(f.settle_day(1,"spring").ok and f.stage("a") == "seed", "dry day no growth")
	check(f.water("a").ok and f.water("a").already_watered, "water once")
	check(f.settle_day(2,"spring",true,["a"]).ok and f.stage("a") == "seedling", "rain/manual/sprinkler no triple growth")
	before = f.snapshot()
	check(f.settle_day(2,"spring").already_settled and f.snapshot() == before, "duplicate settle")
	check(not f.settle_day(4,"spring").ok and f.snapshot() == before, "skip rejected")
	check(not f.settle_day(3,"spring",false,["missing"]).ok and f.snapshot() == before, "bad sprinkler atomic")
	check(f.settle_day(3,"spring",true).ok and f.stage("a") == "half_mature", "third phase")
	check(f.settle_day(4,"spring",true).ok and f.stage("a") == "half_mature", "third phase lasts")
	check(not f.harvest("a").ok, "premature rejected")
	check(f.settle_day(5,"spring",true).ok and f.stage("a") == "harvest", "fourth phase")
	check(f.fertilize("a","mutate").ok, "fertilize")
	check(not f.fertilize("a","yield").ok, "one fertilizer")
	var hail = fresh()
	hail.till("glass"); hail.sow("glass","turnip"); hail.till("b"); hail.sow("b","turnip")
	hail.water("glass"); hail.settle_day(1,"spring",true)
	check(hail.hail_damage(["b","glass","rock","missing"]).hit == ["b"] and hail.snapshot().plots.b.growth == 0 and hail.snapshot().plots.glass.growth == 1, "hail sets back open-field crops only")
	var boosted = fresh()
	boosted.till("b"); boosted.sow("b","turnip")
	for day in range(1,5): boosted.settle_day(day,"spring",true)
	var b = boosted.harvest("b",{"silver_add":1.0,"bonus_add":1.0,"mutation_mult":0.0})
	check(b.ok and not b.mutated and b.quantity == 2 and b.quality >= 1, "skill mods: silver or better, one more, no mutation")
	var h = f.harvest("a")
	check(h.ok and h.mutated and h.quantity == 1 and h.quality == 3 and h.product == "purple_turnip", "mutation guarantees one purple")
	check(not f.harvest("a").ok, "cannot harvest twice")
	check(f.snapshot().plots.a.fertilizer == "none", "fertilizer used")
	check(f.settle_day(6,"spring").ok and f.snapshot().plots.a.tilled, "first empty night")
	check(f.settle_day(7,"spring").ok and f.snapshot().plots.a.tilled, "second empty night")
	check(f.settle_day(8,"spring").ok and not f.snapshot().plots.a.tilled, "third empty night restores")
	check(f.till("a").ok and f.fertilize("a","yield").ok and f.restore_soil("a").ok and f.snapshot().plots.a.fertilizer == "none", "pickaxe clears fertilizer")
	var season_farm = fresh("summer")
	check(season_farm.till("a").ok and not season_farm.sow("a","turnip").ok, "wrong season")
	check(season_farm.sow("a","corn").ok, "summer corn")
	check(season_farm.settle_day(1,"autumn",true).ok and not season_farm.snapshot().plots.a.withered, "cross season survives")
	check(season_farm.settle_day(2,"winter",true).ok and season_farm.stage("a") == "withered", "season wither")
	check(not season_farm.water("missing").ok and not season_farm.harvest("a").ok, "bad/withered actions")
	check(season_farm.clear_withered("a").ok and season_farm.stage("a") == "empty", "clear withered")
	check(season_farm.till("glass").ok and season_farm.sow("glass","corn").ok, "greenhouse any season")
	check(season_farm.settle_day(3,"winter",true).ok and season_farm.stage("glass") == "seed", "rain does not water greenhouse")
	for day in range(4,7): check(season_farm.settle_day(day,"winter",false,["glass"]).ok,"sprinkler greenhouse")
	check(season_farm.stage("glass") == "harvest", "greenhouse mature")
	check(season_farm.fertilize("glass","yield").ok, "yield fertilizer")
	h = season_farm.harvest("glass")
	check(h.ok and h.quantity == 3 and h.quality == 3 and not h.mutated, "bonus/quality")
	check(season_farm.stage("glass") == "half_mature", "regrow stage")
	check(season_farm.settle_day(7,"winter",false,["glass"]).ok and not season_farm.harvest("glass").ok, "regrow wait")
	check(season_farm.settle_day(8,"winter",false,["glass"]).ok and season_farm.harvest("glass").ok, "regrow harvest")
	var s = JSON.parse_string(JSON.stringify(season_farm.snapshot()))
	var restored = fresh("winter")
	check(restored.load_snapshot(s).ok and restored.snapshot() == season_farm.snapshot(), "JSON roundtrip")
	var bad = s.duplicate(true); bad.plots.glass.growth = NAN
	before = restored.snapshot()
	check(not restored.load_snapshot(bad).ok and restored.snapshot() == before, "NaN atomic")
	bad = s.duplicate(true); bad.plots.glass.crop = "unknown"
	check(not restored.load_snapshot(bad).ok and restored.snapshot() == before, "bad references")
	bad = s.duplicate(true); bad.plots.rock.tilled = true
	check(not restored.load_snapshot(bad).ok and restored.snapshot() == before, "terrain forgery")
	bad = s.duplicate(true); bad.plots.glass.erase("watered")
	check(not restored.load_snapshot(bad).ok and restored.snapshot() == before, "missing field")
	bad = s.duplicate(true); bad.version = 999
	check(not restored.load_snapshot(bad).ok and restored.snapshot() == before, "unknown version")
	bad = s.duplicate(true); bad.unexpected = 1
	check(not restored.load_snapshot(bad).ok and restored.snapshot() == before, "unknown snapshot fields")
	bad = s.duplicate(true); bad.plots.glass.extra = 1
	check(not restored.load_snapshot(bad).ok and restored.snapshot() == before, "unknown plot fields")
	check(not restored.settle_day(-1,"winter").ok and restored.snapshot() == before, "negative day")
	var exposed = restored.snapshot(); exposed.plots.glass.crop = "bad"
	check(restored.snapshot() == before, "no exposed references")
	var malformed = crops(); malformed.turnip.stage_days = [1,1,1,1]
	check(not restored.configure(malformed,fertilizers(),plots(),1).ok and restored.snapshot() == before, "five stages rejected atomically")
	malformed = crops(); malformed.turnip = 3
	check(not restored.configure(malformed,fertilizers(),plots(),1).ok, "nested type rejected")
	malformed = fertilizers(); malformed.none.quality = [1,1,1,1]
	check(not restored.configure(crops(),malformed,plots(),1).ok, "bad probability sum")
	var jf = Farm.new()
	check(jf.configure(JSON.parse_string(JSON.stringify(crops())),JSON.parse_string(JSON.stringify(fertilizers())),plots(),4).ok,"JSON config")
	for seed_value in range(40):
		var left = fresh("spring", seed_value)
		left.till("a");left.sow("a","turnip")
		for day in range(1,5): left.settle_day(day,"spring",true)
		var right = fresh("spring", seed_value)
		check(right.load_snapshot(JSON.parse_string(JSON.stringify(left.snapshot()))).ok,"restore before harvest")
		check(left.harvest("a") == right.harvest("a"),"deterministic harvest after JSON")
	malformed_farm_regressions()
	# 2026-11-11 农用设备：苗床箱让新播的先长一天；防霜罩罩着的换季不枯萎、不合季节时停着不长，熟了的还能晚收。
	var covered = fresh("spring")
	check(covered.till("a").ok and covered.sow("a","turnip",1).ok and int(covered.snapshot().plots.a.growth) == 1, "seedbed head start")
	check(covered.till("b").ok and covered.sow("b","turnip",99).ok and int(covered.snapshot().plots.b.growth) == 3, "head start stops a day before ripe")
	for day in range(1,4): covered.settle_day(day,"spring",true,[],["a"])
	check(covered.stage("a") == "harvest", "turnip ripe a day early")
	check(covered.settle_day(4,"summer",true,[],["a"]).ok and covered.stage("a") == "harvest" and covered.stage("b") == "withered", "the sheltered turnip lives into summer, the other withers")
	var reloaded = fresh("spring")
	check(reloaded.load_snapshot(covered.snapshot()).ok, "an out-of-season sheltered crop reloads")
	check(covered.settle_day(5,"summer",true,[],["a"]).ok and covered.harvest("a").ok, "harvested late in summer")
	var dormant = fresh("autumn")
	check(dormant.till("a").ok and dormant.sow("a","corn").ok, "autumn corn")
	check(dormant.settle_day(1,"winter",true,[],["a"]).ok and int(dormant.snapshot().plots.a.growth) == 1 and not dormant.snapshot().plots.a.withered, "the last autumn day still grows")
	check(dormant.settle_day(2,"winter",true,[],["a"]).ok and int(dormant.snapshot().plots.a.growth) == 1, "a sheltered crop rests in winter")
	check(dormant.settle_day(3,"winter",true).ok and dormant.stage("a") == "withered", "without the cover it withers")
	print("FARMING_DOMAIN checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func malformed_farm_regressions():
	var f = fresh(); var original = f.snapshot()
	for value in [null, true, false, -1, 1.5, "bad", [], {}, NAN, INF]:
		for field in original:
			var bad = original.duplicate(true); bad[field] = value
			var result = f.load_snapshot(bad)
			check(result is Dictionary and result.has("ok"), "farm top-level variant structured " + field)
			if result.get("ok", false): check(f.load_snapshot(original).ok, "restore accepted variant")
			else: check(f.snapshot() == original, "farm top-level failure unchanged")
		for field in original.plots.a:
			var bad = original.duplicate(true); bad.plots.a[field] = value
			var result = f.load_snapshot(bad)
			check(result is Dictionary and result.has("ok"), "plot variant structured " + field)
			if result.get("ok", false): check(f.load_snapshot(original).ok, "restore accepted plot variant")
			else: check(f.snapshot() == original, "plot variant failure unchanged")
		for field in crops().turnip:
			var bad = crops(); bad.turnip[field] = value
			var fresh_farm = Farm.new(); var initial = fresh_farm.snapshot(); var result = fresh_farm.configure(bad, fertilizers(), plots(), 22)
			check(result is Dictionary and result.has("ok"), "crop config variant structured " + field)
			if not result.get("ok", false): check(fresh_farm.snapshot() == initial, "crop config no partial state")
