extends SceneTree
## 斗虫策略深化与属性五项改动（用户 2026-11-09 改定）：习性被动、速度渐进绕背与闪避、耐久与疲劳、敏捷只管出手、
## 四种打法；关键事件字段、战况统计与战后说明、加速跳过一致、训练师出招倾向、重招蓄力与看穿伏击。
const Arena = preload("res://core/battle_arena.gd")
const Tactics = preload("res://core/battle_tactics.gd")
const Insight = preload("res://core/battle_insight.gd")
const Adapter = preload("res://runtime/battle_passive_adapter.gd")
const Life = preload("res://runtime/game_insect_life.gd")
const Config = preload("res://runtime/game_config.gd")
const Canvas = preload("res://ui/components/activity_canvas.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func base_stats() -> Dictionary: return {"血量": 150.0, "攻击": 30.0, "防御": 20.0, "耐久": 30.0, "速度": 20.0, "敏捷": 20.0}
func bug(id: String, passive: String = "none", extra: Dictionary = {}) -> Dictionary:
	var out := {"id": id, "element": "甲", "stats": base_stats(), "affection": 0, "passive": passive, "skills": []}
	out.merge(extra, true)
	return out
## 直冲打法、双方贴脸：每次冷却好就出手，方便看被动的效果。far 为真时两边离得远又几乎不动（只看随时间的效果）。
## behind 为真时右边背对左边（右边速度为 0 时转不过身，左边每一下都是背击）。
func direct(far: bool = false, behind: bool = false) -> Dictionary:
	return {"healing_resolution": "net", "radius": 10.0, "melee_range": 1.0, "move_scale": 0.0001 if far else 0.1, "turn_scale": 0.1,
		"left_position": [-4.0 if far else -0.5, 0.0], "right_position": [4.0 if far else 0.5, 0.0], "left_heading": 0.0, "right_heading": 0.0 if behind else PI}
func make(left: Dictionary, right: Dictionary, opts: Dictionary = direct(), seed_value: int = 7) -> RefCounted:
	var arena = Arena.new()
	var setup = arena.configure(left, right, opts, seed_value)
	check(setup.ok, "configure " + str(setup.get("error", "")))
	return arena
func finish(arena: RefCounted) -> Array:
	var events := []
	for n in 700:
		if not arena.snapshot().result.is_empty(): break
		events.append_array(arena.advance(0.1).events)
	return events
## 出手很快、精力很足的攻方对很耐打的守方（打满 60 秒，出手一百多次），统计概率类被动。
func swarm(attacker_passive: String, defender_passive: String, seed_value: int = 11, behind: bool = false) -> Dictionary:
	var a := bug("a", attacker_passive); a.stats["敏捷"] = 1000.0; a.stats["耐久"] = 1000.0
	var b := bug("b", defender_passive); b.stats["血量"] = 100000.0; b.stats["攻击"] = 0.0
	if behind: b.stats["速度"] = 0.0
	var arena := make(a, b, direct(false, behind), seed_value)
	var events := finish(arena)
	return {"arena": arena, "events": events.filter(func(e): return int(e.get("attacker", -1)) == 0)}
func rate(events: Array, key: String) -> float:
	return float(events.filter(func(e): return e.get(key, false)).size()) / maxf(1.0, float(events.size()))

func test_adapter() -> void:
	for name in Adapter.TABLE:
		check(Adapter.TABLE[name].kind in Arena.PASSIVES, "table passive is a core passive: " + name)
	for name in Adapter.BY_NAME: check(Adapter.BY_NAME[name] in Arena.PASSIVES, "fallback passive is a core passive: " + name)
	var missing := []
	for id in Life.species():
		if not Life.metadata(id).is_empty() and Adapter.resolve(id).passive == "none": missing.append(Life.metadata(id).name)
	check(missing.is_empty(), "every species has a working habit passive " + str(missing))
	var stag := bug("s")
	Adapter.apply(stag, Life.Catalog.species_id("锹形虫"))
	check(stag.passive == "jaw_lock" and is_equal_approx(stag.passive_p, 0.25) and is_equal_approx(stag.passive_t, 0.7) and stag.passive_name == "大颚", "species parameters applied")
	check(Adapter.resolve(Life.Catalog.species_id("瓢虫")).passive == "hard_shell", "ladybug keeps its hard shell")
	check(Adapter.resolve(Life.Catalog.species_id("三叶虫")).passive == "ancient_power", "ancient insects keep ancient power")
	check(Insight.passive_text("venom", 0.3, 5.0) == "近身打中 30% 让对方中毒 5 秒", "passive text uses the species' own numbers")

func test_static_passives() -> void:
	var skill := {"id": "hit", "kind": "physical", "element": "neutral", "power": 40.0}
	var plain := Arena.damage(bug("a"), bug("b"), skill, false, false)
	check(is_equal_approx(Arena.damage(bug("a", "colony", {"allies": 2}), bug("b"), skill, false, false), plain * 1.12), "colony: +6% per fighting ally")
	check(is_equal_approx(Arena.damage(bug("a"), bug("b", "hard_shell"), skill, false, false), plain * 0.85), "hard shell: physical -15%")
	var magic := skill.duplicate(); magic.kind = "magic"
	check(is_equal_approx(Arena.damage(bug("a"), bug("b", "hard_shell"), magic, false, false), Arena.damage(bug("a"), bug("b"), magic, false, false)), "hard shell does not stop ranged magic")
	check(is_equal_approx(Arena.damage(bug("a"), bug("b", "crystal_armor", {"passive_p": 0.2}), skill, false, false), plain * 0.8), "crystal armor uses its own parameter")
	check(is_equal_approx(Arena.damage(bug("a", "ambush"), bug("b"), skill, true, false), plain * 1.3), "back attack stays x1.3")
	var arena := make(bug("a", "frenzy"), bug("b", "grit"))
	arena._actors[1].hp = 40.0
	check(is_equal_approx(arena._effective(arena._actors[1]).stats["防御"], 26.0), "grit: defense +30% under 30% hp")
	arena._actors[0].hp = 70.0
	check(is_equal_approx(arena._effective(arena._actors[0]).stats["敏捷"], 26.0), "frenzy: agility +30% under half hp")
	check(Arena.validate_actor(bug("a", "none", {"allies": 1.5})) == "invalid_allies", "fractional allies rejected")
	check(Arena.validate_actor(bug("a", "venom", {"passive_p": 11.0})) == "invalid_passive_p", "out-of-range parameter rejected")
	check(Arena.validate_actor(bug("a", "none", {"tactic": {"id": "dance", "skill": 1.0}})) == "invalid_tactic", "unknown playstyle rejected")
	check(Arena.validate_actor(bug("a", "molt")) == "unsupported_passive", "retired passive ids rejected")

func test_entry_passives() -> void:
	for p in ["song", "flash"]:
		var arena := make(bug("a", p), bug("b"))
		var effect: Dictionary = arena._actors[1].effects.get(Arena.ENTRY[p], {})
		var defaults: Dictionary = Tactics.PASSIVE_DEFAULTS[p]
		check(not effect.is_empty() and is_equal_approx(float(effect.multiplier), float(defaults.p)) and is_equal_approx(float(effect.remaining), float(defaults.t)), p + ": opponent weakened on entry")
		var first: Array = arena.advance(0.01).events
		check(first.any(func(e): return str(e.get("passive_trigger", "")) == p and int(e.owner) == 0 and int(e.target) == 1 and not e.has("attacker")), p + ": entry trigger event without attacker")
	var glow := make(bug("a", "flash", {"passive_p": 0.8, "passive_t": 8.0}), bug("b"))
	check(is_equal_approx(float(glow._actors[1].effects["命中"].multiplier), 0.8) and is_equal_approx(float(glow._actors[1].effects["命中"].remaining), 8.0), "flash uses the species' own strength (荧光)")
	var sung := make(bug("a", "song"), bug("b"))
	check(is_equal_approx(sung._effective(sung._actors[1]).stats["攻击"], 24.0), "song lowers attack one level (x0.8)")
	check(is_equal_approx(glow._effective(glow._actors[1]).stats["攻击"], 30.0), "accuracy is not a stat multiplier")

func test_survival_passives() -> void:
	var brute := {"血量": 150.0, "攻击": 3000.0, "防御": 20.0, "耐久": 30.0, "速度": 20.0, "敏捷": 20.0}
	for p in ["play_dead", "golden_molt"]:
		var arena := make(bug("a", p), bug("b", "none", {"stats": brute.duplicate()}))
		var events := finish(arena)
		var fired := events.filter(func(e): return str(e.get("passive_trigger", "")) == p)
		check(fired.size() == 1 and int(fired[0].owner) == 0, p + ": triggers exactly once")
		check(int(arena.snapshot().tally[0].passives.get(p, 0)) == 1, p + ": tallied")
		check(arena.snapshot().result.winner == "b", p + ": still loses to overwhelming damage")
	# 装死（战术 AI）：装死期间打不着它。
	var opts := Config.arena()
	var possum := make(bug("a", "play_dead", {"style": "brawler", "passive_t": 2.0}), bug("b", "none", {"stats": brute.duplicate(), "style": "brawler"}), opts, 3)
	var playing := false; var shielded := false
	for n in 3000:
		if not possum.snapshot().result.is_empty(): break
		for e in possum.advance(0.01).events:
			if str(e.get("passive_trigger", "")) == "play_dead": playing = true
			if str(e.get("evade", "")) == "play_dead": shielded = true
	check(playing and shielded, "playing dead: attacks during it miss")
	var revive := make(bug("a", "golden_molt"), bug("b", "none", {"stats": {"血量": 150.0, "攻击": 3000.0, "防御": 20.0, "耐久": 30.0, "速度": 20.0, "敏捷": 1.0}}))
	var seen_half := false
	for n in 400:
		var step: Array = revive.advance(0.01).events
		if step.any(func(e): return str(e.get("passive_trigger", "")) == "golden_molt"):
			seen_half = is_equal_approx(revive.snapshot().actors[0].hp, 75.0); break
	check(seen_half, "golden molt revives at half hp")

func test_hit_passives() -> void:
	var ambush := swarm("ambush", "none")
	var landed: Array = ambush.events.filter(func(e): return float(e.get("damage", 0.0)) > 0.0)
	check(not landed.is_empty() and landed[0].back and landed[0].get("ambush", false) and not landed[1].back, "ambush: only the first landed hit counts as a back attack")
	var scythe := swarm("scythe", "none", 11, true)
	var backs: Array = scythe.events.filter(func(e): return float(e.get("damage", 0.0)) > 0.0)
	check(backs.size() > 100 and backs.all(func(e): return e.back) and absf(rate(backs, "critical") - 0.55) < 0.1, "scythe: back attacks crit about 55% " + str(rate(backs, "critical")))
	for p in ["bounce", "scales"]:
		var run := swarm("none", p)
		var evaded: Array = run.events.filter(func(e): return str(e.get("evade", "")) == p and e.get("miss", false))
		var r := float(evaded.size()) / maxf(1.0, float(run.events.size()))
		check(run.events.size() > 100 and absf(r - Tactics.passive_arg(bug("x", p), "p")) < 0.07, p + ": evade rate near its parameter " + str(r))
		check(evaded.all(func(e): return not e.has("damage")), p + ": evaded hits deal nothing")
	check(swarm("none", "bounce").events.any(func(e): return e.get("counter", false)), "bounce: counters after a dodge")
	var venom := swarm("venom", "none")
	var hits: Array = venom.events.filter(func(e): return float(e.get("damage", 0.0)) > 0.0)
	check(absf(rate(hits, "venom") - 0.25) < 0.08, "venom: 25% of melee hits poison " + str(rate(hits, "venom")))
	var spines := swarm("none", "spines")
	var burnt: Array = spines.events.filter(func(e): return float(e.get("damage", 0.0)) > 0.0)
	check(not burnt.is_empty() and burnt.all(func(e): return is_equal_approx(float(e.get("reflect", 0.0)), float(e.damage) * 0.1)), "spines reflect 10% of each melee hit")
	var shell := swarm("none", "crystal_armor")
	var guarded: Array = shell.events.filter(func(e): return e.has("guard"))
	check(not guarded.is_empty() and guarded.all(func(e): return str(e.guard.passive) == "crystal_armor" and is_equal_approx(float(e.guard.prevented), float(e.damage) / 0.9 - float(e.damage))), "crystal armor prevents 10% and says so")
	var blind_a := bug("a"); blind_a.stats["敏捷"] = 1000.0; blind_a.stats["耐久"] = 1000.0
	var blind_b := bug("b"); blind_b.stats["血量"] = 100000.0; blind_b.stats["攻击"] = 0.0
	var blind := make(blind_a, blind_b)
	blind._actors[0].effects["命中"] = {"remaining": 60.0, "multiplier": 0.5}
	var mine := finish(blind).filter(func(e): return int(e.get("attacker", -1)) == 0)
	check(absf(rate(mine, "blind") - 0.5) < 0.1, "lowered accuracy misses about 1 - multiplier " + str(rate(mine, "blind")))

## 大颚、飞行要用战术 AI（夹住、飞起都是走位上的事）。
func test_tactics_passives() -> void:
	var jaw_seen := false; var flight_seen := false; var flight_miss := false
	for seed_value in 6:
		var a := bug("a", "jaw_lock", {"style": "brawler", "passive_p": 0.6})
		var b := bug("b", "flight", {"style": "scrapper", "passive_p": 0.6})
		for x in [a, b]: x.stats["血量"] = 400.0
		var arena := make(a, b, Config.arena(), 100 + seed_value)
		for n in 6000:
			if not arena.snapshot().result.is_empty(): break
			for e in arena.advance(0.01).events:
				jaw_seen = jaw_seen or e.get("jaw", false)
				flight_seen = flight_seen or e.get("flight", false)
				flight_miss = flight_miss or str(e.get("evade", "")) == "flight"
	check(jaw_seen, "jaw lock clamps the opponent")
	check(flight_seen, "flight takes off when hit up close")
	var bird := make(bug("a", "none", {"style": "brawler"}), bug("b", "flight", {"style": "skirmisher"}), Config.arena(), 1)
	Tactics.take_off(bird._actors[1], bird._actors[0], Config.arena())
	check(bird._evasion(bird._actors[0], bird._actors[1], {"id": "basic", "kind": "physical", "power": 30.0, "element": "neutral"}) == "flight" and not Tactics.may_attack(bird._actors[1]), "an airborne insect cannot be bitten and does not bite")
	check(bird._evasion(bird._actors[0], bird._actors[1], {"id": "疾风", "kind": "magic", "power": 70.0, "element": "翅", "move": "gust"}) == "", "ranged moves still reach a flying insect")

func test_endurance_and_fatigue() -> void:
	var normal := make(bug("a"), bug("b"), direct(true))
	var hardy := make(bug("a", "cold_resist"), bug("b"), direct(true))
	for arena in [normal, hardy]:
		arena._actors[0].effects["poison"] = {"remaining": 10.0, "multiplier": 1.0}
		arena.advance(1.0)
	var lost: float = 150.0 - normal.snapshot().actors[0].hp
	var lost_hardy: float = 150.0 - hardy.snapshot().actors[0].hp
	check(lost > 0.0 and is_equal_approx(lost_hardy, lost * 0.5), "cold resist halves poison")
	check(is_equal_approx(float(normal.snapshot().tally[1].poison), lost), "poison damage credited to the other side")
	var calm := make(bug("a"), bug("b"), direct(true))
	var vigor := make(bug("a", "vigor"), bug("b"), direct(true))
	for arena in [calm, vigor]:
		arena._actors[0].energy = 30.0
		arena.advance(1.0)
	check(is_equal_approx(vigor.snapshot().actors[0].energy - 30.0, (calm.snapshot().actors[0].energy - 30.0) * 1.4), "vigor: energy regen +40%")
	# 普通攻击耗精力：贴脸互咬几秒，精力往下掉。
	var brawl := make(bug("a"), bug("b"))
	var start: float = brawl.snapshot().actors[0].energy
	brawl.advance(5.0)
	check(brawl.snapshot().actors[0].energy < start, "basic attacks spend energy")
	# 疲劳：精力掉到两成以下累了（出手慢、伤害低），回到五成缓过来。
	var tired := make(bug("a"), bug("b", "none", {"stats": {"血量": 100000.0, "攻击": 0.0, "防御": 20.0, "耐久": 30.0, "速度": 20.0, "敏捷": 20.0}}))
	tired._actors[0].energy = 0.0
	var fatigue_events := []
	var tired_hits := []
	for n in 60:
		for e in tired.advance(0.1).events:
			if e.has("fatigue") and int(e.target) == 0: fatigue_events.append(e)
			if int(e.get("attacker", -1)) == 0 and e.get("tired", false): tired_hits.append(e)
	check(not fatigue_events.is_empty() and fatigue_events[0].fatigue, "fatigue is announced")
	check(not tired_hits.is_empty(), "tired hits are marked")
	check(float(tired.snapshot().tally[0].tired_time) > 0.0, "time spent tired is tallied")
	var fresh := bug("f"); var lazy := bug("l", "none", {"tired": true, "effects": {}, "hp": 150.0})
	var ruler := make(fresh, bug("x"))
	check(is_equal_approx(ruler._effective(lazy).stats["速度"], 20.0 * Arena.TIRED_SPEED), "tired insects move slower")
	check(is_equal_approx(Tactics.flip_time({"stats": {"耐久": 30.0}}), 1.0) and is_equal_approx(Tactics.flip_time({"stats": {"耐久": 55.0}}), 0.5) and Tactics.flip_time({"stats": {"耐久": 10.0}}) > 1.0, "endurance speeds up getting back on its feet")

func test_speed_and_agility() -> void:
	var slow := bug("s"); var quick := bug("q"); quick.stats["速度"] = 30.0
	check(is_equal_approx(Tactics.back_cone(slow, bug("t")), deg_to_rad(130)) and is_equal_approx(Tactics.back_cone(quick, slow), deg_to_rad(115)), "back cone widens gradually with speed (no 15% step)")
	check(Tactics.back_chance(slow, bug("t")) == 0.0 and is_equal_approx(Tactics.back_chance(quick, slow), 0.4) and is_equal_approx(Tactics.back_chance(bug("m", "none", {"stats": {"血量": 150.0, "攻击": 30.0, "防御": 20.0, "耐久": 30.0, "速度": 24.0, "敏捷": 20.0}}), slow), 0.16), "faster insects get a gradual flank chance")
	var almost := bug("a"); almost.stats["速度"] = 22.8
	var past := bug("p"); past.stats["速度"] = 23.2
	check(absf(Tactics.back_chance(past, slow) - Tactics.back_chance(almost, slow)) < 0.02, "no jump at 15% faster")
	var runner := quick.duplicate(true); runner["tactic"] = {"id": "skirmish", "skill": 1.0}
	check(is_equal_approx(Tactics.back_chance(runner, slow), 0.9) and is_equal_approx(Tactics.back_cone(runner, slow), deg_to_rad(105)), "skirmish adds to flanking")
	var nimble := bug("n"); nimble.stats["敏捷"] = 200.0
	check(is_equal_approx(Tactics.turn_rate(nimble.stats, Config.arena()), Tactics.turn_rate(bug("x").stats, Config.arena())), "agility no longer changes turning")

func test_playstyles() -> void:
	check(Tactics.valid_playstyle({"id": "guard", "skill": 0.5}) and not Tactics.valid_playstyle({"id": "guard", "skill": 1.5}), "playstyle validation")
	var plain := Tactics.fresh(bug("a", "none", {"style": "brawler"}), RandomNumberGenerator.new())
	var keen := Tactics.fresh(bug("a", "none", {"style": "brawler", "tactic": {"id": "assault", "skill": 1.0}}), RandomNumberGenerator.new())
	check(keen.playstyle == "assault" and float(keen.temper.aggression) > float(plain.temper.aggression), "assault makes the insect more aggressive")
	# 猛攻：出手间隔 −15%（直冲打法下第二次出手的时间）。
	var gaps := []
	for tactic in [{}, {"id": "assault", "skill": 1.0}]:
		var a := bug("a"); a.stats["耐久"] = 1000.0
		if not tactic.is_empty(): a["tactic"] = tactic
		var arena := make(a, bug("b", "none", {"stats": {"血量": 100000.0, "攻击": 0.0, "防御": 20.0, "耐久": 30.0, "速度": 20.0, "敏捷": 20.0}}))
		var times := []
		for n in 500:
			for e in arena.advance(0.01).events:
				if int(e.get("attacker", -1)) == 0: times.append(arena.snapshot().ticks)
			if times.size() >= 2: break
		gaps.append(times[1] - times[0])
	check(absf(float(gaps[1]) / float(gaps[0]) - 0.85) < 0.03, "assault attacks 15% faster " + str(gaps))
	# 稳守：正面挨打 −15%。
	var wall := swarm("none", "none")
	var guard_a := bug("a"); guard_a.stats["敏捷"] = 1000.0; guard_a.stats["耐久"] = 1000.0
	var guard_b := bug("b", "none", {"tactic": {"id": "guard", "skill": 1.0}}); guard_b.stats["血量"] = 100000.0; guard_b.stats["攻击"] = 0.0
	var walled := finish(make(guard_a, guard_b)).filter(func(e): return int(e.get("attacker", -1)) == 0 and float(e.get("damage", 0.0)) > 0.0)
	var open: Array = wall.events.filter(func(e): return float(e.get("damage", 0.0)) > 0.0 and not e.critical)
	var shut: Array = walled.filter(func(e): return not e.critical)
	check(not shut.is_empty() and shut.all(func(e): return e.get("guarded", false)) and is_equal_approx(float(shut[0].damage), float(open[0].damage) * 0.85), "guard blocks 15% from the front")
	# 缠斗：贴身时对方精力恢复变慢。
	var free := make(bug("a"), bug("b"), direct(false))
	var hug := make(bug("a"), bug("b", "none", {"tactic": {"id": "grapple", "skill": 1.0}}), direct(false))
	check(hug._clinch(hug._actors[0], hug._actors[1]) == 1.0 and free._clinch(free._actors[0], free._actors[1]) == 0.0, "grapple clinches when close")

func tactics_pair() -> Array:
	var bite := {"id": "铁颚夹", "kind": "physical", "element": "甲", "power": 80.0, "move": "clamp"}
	var gust := {"id": "疾风", "kind": "magic", "element": "翅", "power": 70.0, "move": "gust"}
	var left := bug("L", "hard_shell", {"skills": [bite], "style": "brawler", "size": 1.25, "temper": Tactics.temper_for("L", "brawler"), "tactic": {"id": "guard", "skill": 0.6}})
	left.stats = {"血量": 190.0, "攻击": 40.0, "防御": 38.0, "耐久": 40.0, "速度": 12.0, "敏捷": 14.0}
	var right := bug("R", "flash", {"element": "翅", "skills": [gust], "style": "skirmisher", "size": 1.0, "temper": Tactics.temper_for("R", "skirmisher"), "tactic": {"id": "skirmish", "skill": 0.8}})
	right.stats = {"血量": 150.0, "攻击": 26.0, "防御": 16.0, "耐久": 26.0, "速度": 46.0, "敏捷": 40.0}
	return [left, right]

func test_chunk_equality() -> void:
	var pair := tactics_pair()
	var outs := []
	for step in [0.01, 0.1, 0.37, 7.3, -1.0]:
		var arena := make(pair[0].duplicate(true), pair[1].duplicate(true), Config.arena(), 4242)
		var rng := RandomNumberGenerator.new(); rng.seed = 5
		var log := []
		for n in 100000:
			if not arena.snapshot().result.is_empty(): break
			log.append_array(arena.advance(step if step > 0.0 else rng.randf_range(0.001, 0.3)).events)
		var snap = arena.snapshot()
		outs.append(JSON.stringify([snap.result, snap.tally, snap.moments, log, Insight.report(snap)]))
	check(outs.all(func(o): return o == outs[0]), "speed-up, skip and normal play give the same result, events, tally and report")

func test_tally_and_report() -> void:
	var pair := tactics_pair()
	var arena := make(pair[0], pair[1], Config.arena(), 99)
	var events := finish(arena)
	var snap = arena.snapshot()
	check(not snap.result.is_empty(), "tactics battle finishes")
	for side in 2:
		var hits := events.filter(func(e): return int(e.get("attacker", -1)) == side and float(e.get("damage", 0.0)) > 0.0)
		var dealt: float = hits.reduce(func(t, e): return t + float(e.damage), 0.0)
		check(int(snap.tally[side].hits) == hits.size() and is_equal_approx(float(snap.tally[side].dealt), dealt), "tally matches the event log for side %d" % side)
	var won := Insight.report(snap, 0, ["我方锹形虫", "对手蓝闪蝶"])
	var lost := Insight.report(snap, 1, ["我方锹形虫", "对手蓝闪蝶"])
	check(str(won.get("headline", "")) != "" and won.reasons.size() >= 1 and won.reasons.size() <= 3, "report has a headline and 1-3 reasons")
	check(won.won != lost.won or won.draw, "report perspective flips with the player side")
	var loser: Dictionary = lost if not lost.won else won
	check(str(loser.tip) != "", "the losing side gets a tip")
	check(Insight.report_text(won).begins_with("胜利") or Insight.report_text(won).begins_with("落败") or Insight.report_text(won).begins_with("平局"), "report text starts with the outcome")
	check(snap.moments.size() <= Arena.MAX_MOMENTS, "moments capped")
	var timeout := {"actors": snap.actors, "tally": snap.tally, "moments": [], "result": {"reason": "timeout", "winner": "L", "seconds": 60.0, "remaining_ratios": [0.4, 0.2]}}
	check(str(Insight.report(timeout).headline).begins_with("60 秒到时"), "timeout explained")

func test_callouts() -> void:
	check(("断" in str(Canvas.callout_for({"attacker": 0, "target": 1, "sever": {"part": "legs", "key": "L0"}}).text) or "折" in str(Canvas.callout_for({"attacker": 0, "target": 1, "sever": {"part": "legs", "key": "L0"}}).text)), "sever callout")
	var sung := Canvas.callout_for({"owner": 1, "target": 0, "passive_trigger": "song"})
	check("鸣唱" in str(sung.text) and not sung.good, "passive trigger callout names the passive and whose")
	check("块头压着打" in str(Canvas.callout_for({"attacker": 0, "target": 1, "flip": 1.0, "overpower": true}).text), "size overpower callout")
	check(Canvas.callout_for({"attacker": 1, "target": 0, "evade": "scales", "miss": true}).good, "our evade is good news")
	check("大颚" in str(Canvas.callout_for({"attacker": 0, "target": 1, "damage": 5.0, "jaw": true}).text), "jaw callout")
	var tired := Canvas.callout_for({"target": 0, "fatigue": true})
	check("跑岔了气" in str(tired.text) and not tired.good, "our fatigue is bad news")
	check(Canvas.callout_for({"attacker": 0, "target": 1, "damage": 5.0}).is_empty(), "plain hits stay quiet")

func test_tactics_and_trainers() -> void:
	check(is_equal_approx(Tactics.strike_time({"move": "horn"}), Tactics.STRIKE * 2.0) and is_equal_approx(Tactics.strike_time({"move": "leap"}), Tactics.STRIKE * 1.5) and is_equal_approx(Tactics.strike_time({"id": "basic"}), Tactics.STRIKE), "heavy beetle moves telegraph twice as long")
	var ai := {"hit": true, "intent": "ambush", "phase": "wait", "tired": {}, "age": 0.1, "len": 2.0, "attacked": false}
	check(Tactics._done(ai, {"poisoned": false}) and float(ai.tired.get("ambush", 0.0)) > 0.0, "an ambusher hit while waiting leaves its post")
	check(float(Config.trainer_temper("amin", 0).get("aggression", 0.0)) == 0.2 and float(Config.trainer_temper("bug_cup", 5).get("cunning", 0.0)) == 0.2, "trainers lean their insects' tactics")
	check(is_equal_approx(Tactics.mass({"stats": {"防御": 36.0, "血量": 640.0}, "size": 1.0}), 70.0), "mass grows with the square root of defense and health")
	check(is_equal_approx(Tactics.mass({"stats": {"防御": 36.0, "血量": 640.0}, "size": 1.25}), 87.5), "mass scales with size")
	check(Config.trainer_temper("trial_30", 0) == Config.TRAINER_LEAN.trial, "trial examiners share one lean")
	for style in Config.PLAYSTYLE_NAMES: check(Config.train_gear(style) != "" and Config.DECOR[Config.train_gear(style)].place == "indoor", "each playstyle has training gear: " + style)

const Match = preload("res://core/battle_match.gd")
## 对战流程（用户 2026-11-09 确认）：比赛轮次。
func test_match_flow() -> void:
	var firsts := {}
	for seed_value in 20:
		var m = Match.new()
		firsts[m.configure([bug("p1")], [bug("r1")], seed_value).first] = true
	check(firsts.size() == 2, "who dispatches first is random")
	var m = Match.new()
	var rival_team := [bug("r1", "none", {"element": "刃"}), bug("r2", "none", {"element": "毒"})]
	check(m.configure([bug("p1"), bug("p2"), bug("p3")], rival_team, 5, {"first": 0, "limit": 2, "rival_tier": 8}).ok, "match configures")
	check(m.view().stage[1].is_empty() and m.view().left == [3, 2] and not m.view().has("roster"), "before anyone dispatches, the rival line-up stays hidden")
	check(not m.dispatch(1, "r1").ok, "only the side whose turn it is may dispatch")
	check(m.dispatch(0, "p1").ok and m.turn() == 1, "after we dispatch, the rival answers")
	check(m.rival_pick() == "r2", "a strong rival picks the insect whose element beats ours (毒克甲)")
	check(m.dispatch(1, "r2").ok and m.phase() == "ready", "both on stage: ready to fight")
	var pair: Array = m.pair_actors()
	check(pair.size() == 2 and pair[1].get("auto_grass", false) and not pair[0].get("auto_grass", false), "the rival uses grass automatically")
	# 我方赢了这一对：赢的留在台上带着剩的血，对方后派。
	var arena = make(pair[0], pair[1])
	var snap = arena.snapshot(); snap.actors[0].hp = 90.0; snap.actors[1].hp = 0.0; snap.result = {"reason": "knockout", "winner": "p1", "seconds": 5.0}
	var step = m.finish_pair(snap)
	check(step.ok and not step.done and m.on_stage(0) == "p1" and m.on_stage(1) == "" and m.turn() == 1, "the winner stays on stage and the loser dispatches next")
	check(m.dispatch(1, "r1").ok and m.phase() == "ready" and is_equal_approx(float(m.pair_actors()[0].hp_ratio), 0.6), "the winner keeps its remaining health")
	var arena2 = make(bug("p1", "none", {"hp_ratio": 0.6}), bug("r1"))
	check(is_equal_approx(arena2.snapshot().actors[0].hp, 90.0), "the arena starts from the carried health")
	snap = arena2.snapshot(); snap.actors[0].hp = 0.0; snap.result = {"reason": "knockout", "winner": "r1", "seconds": 5.0}
	step = m.finish_pair(snap)
	check(step.ok and not step.done and m.turn() == 0 and m.available(0) == ["p2", "p3"], "we lost p1 and may pick either remaining insect")
	check(m.dispatch(0, "p2").ok and m.phase() == "ready" and m.available(0).is_empty(), "p2 steps in; the limit of two is now used up")
	m.pair_actors()
	snap = make(bug("p2"), bug("r1")).snapshot(); snap.actors[0].hp = 0.0; snap.result = {"reason": "knockout", "winner": "r1", "seconds": 5.0}
	step = m.finish_pair(snap)
	check(step.ok and step.done and m.winner() == 1, "out of insects within the limit: the match is lost")
	var family = Match.new()
	family.configure([bug("p1", "none", {"species": "x"}), bug("p2", "none", {"species": "y"}), bug("p3", "none", {"species": "x"})], [bug("r1")], 1, {"first": 0, "same_species": true})
	family.dispatch(0, "p1")
	check(family.available(0) == ["p3"], "one family: after the first insect only the same species may follow")
	# 盲派：一对打完两边都下台，赢的带着剩的血回队里重选；熔心台：不能引草。
	var blind = Match.new()
	blind.configure([bug("p1"), bug("p2")], [bug("r1"), bug("r2")], 1, {"first": 0, "blind": true, "no_grass": true})
	blind.dispatch(0, "p1"); blind.dispatch(1, blind.rival_pick())
	var bp: Array = blind.pair_actors()
	check(bp[0].get("no_grass", false) and make(bp[0], bp[1]).snapshot().actors[0].grass_left == 0, "no-grass platform: zero grass")
	var bsnap = make(bug("p1"), bug(str(bp[1].id))).snapshot(); bsnap.actors[1].hp = 0.0; bsnap.result = {"reason": "knockout", "winner": "p1", "seconds": 3.0}
	blind.finish_pair(bsnap)
	check(blind.on_stage(0) == "" and blind.turn() == 0 and "p1" in blind.available(0), "blind dispatch: the winner goes back to the pool")
	var quit = Match.new(); quit.configure([bug("p1")], [bug("r1")], 1, {"first": 0})
	check(quit.concede(0).winner == 1 and quit.phase() == "done", "conceding loses the whole match")
	# 引草、收虫、换打法（斗盆里）。
	var fight = make(bug("a", "none", {"affection": 100}), bug("b"))
	check(fight.grass(0, "rally").ok and fight._actors[0].effects.has("斗志") and is_equal_approx(float(fight._actors[0].effects["斗志"].multiplier), 0.7), "rally before the start: attacks 30% faster at full affection")
	check(not fight.grass(0, "flip").ok and not fight.grass(0, "rest").ok, "flip and rest only when flipped or tired")
	var events: Array = fight.advance(0.01).events
	check(events.any(func(e): return str(e.get("grass", "")) == "rally" and int(e.target) == 0), "grass use is reported")
	check(not fight.grass(0, "rally").ok, "rally only before the fight starts")
	fight._actors[0]["tired"] = true; fight._actors[0].energy = 0.0
	check(fight.grass(0, "rest").ok and fight._actors[0].energy > 0.0 and not fight.grass(0, "rest").ok, "two grass uses per pair")
	var swap = make(bug("a", "none", {"style": "brawler", "tactic": {"id": "guard", "skill": 1.0}}), bug("b", "none", {"style": "brawler"}), Config.arena())
	check(swap.switch_tactic(0, {"id": "assault", "skill": 0.5}).ok and swap._actors[0].ai.playstyle == "assault" and not swap.switch_tactic(0, {"id": "guard", "skill": 1.0}).ok, "one playstyle switch per pair")
	var pull = make(bug("a"), bug("b"))
	pull.advance(0.5)
	var w = pull.withdraw(0)
	check(w.ok and w.result.reason == "withdrawn" and w.result.winner == "b", "withdrawing loses only this pair")
	# 跳过时我方也自动引草：开打前提斗志。
	var auto = make(bug("a"), bug("b"))
	auto.set_auto(0, true)
	check(auto.advance(0.01).events.any(func(e): return str(e.get("grass", "")) == "rally" and int(e.target) == 0), "skipping uses grass at the usual moments")

const BracketCore = preload("res://core/bug_bracket.gd")
## 淘汰赛签表（周六擂台赛、斗虫大会）。
func test_bracket() -> void:
	var b = BracketCore.new()
	var names := ["a", "b", "c", "d", "e", "f", "g", "player"]
	check(b.configure(names, 3).ok and b.pending().size() == 4 and not BracketCore.new().configure(["a", "b", "c"], 1).ok, "8-person single elimination")
	var foe: String = b.opponent_of("player")
	check(foe != "" and b.record("player").ok and b.opponent_of("player") == "" and not b.alive(foe), "recording a win knocks the other side out")
	for i in b.pending(): b.record(str(b.snapshot().pairs[i][0]))
	check(b.advance() and b.round_index() == 1 and b.pending().size() == 2, "round two pairs the winners")
	foe = b.opponent_of("player"); b.record(foe)
	for i in b.pending(): b.record(str(b.snapshot().pairs[i][0]))
	b.advance()
	var finalists: Array = b.snapshot().pairs[0]
	b.record(str(finalists[0])); b.advance()
	check(b.done() and b.placing(str(finalists[0])) == 1 and b.placing(str(finalists[1])) == 2 and b.placing("player") == 3 and b.placing(names.filter(func(n): return b.snapshot().lost.get(n, -1) == 0)[0]) == 5, "placings: champion, runner-up, joint third, first-round exits")
	check(BracketCore.valid(b.snapshot(), names) and not BracketCore.valid(b.snapshot(), names.slice(0, 7)), "saved brackets validate against the allowed entrants")

const Skills = preload("res://runtime/battle_skills.gd")
const BASIC := {"id": "basic", "kind": "physical", "power": 30.0, "element": "neutral"}
func first_hit(arena: RefCounted) -> Dictionary:
	for n in 300:
		for e in arena.advance(0.01).events:
			if int(e.get("attacker", -1)) == 0 and float(e.get("damage", 0.0)) > 0.0: return e
	return {}
## 左边（或缩壳时右边）先挂上某个特殊招效果，看左边第一下打中的伤害（随机序列与不挂时相同）。
func hit_with(effect: String, skills: Array = []) -> Dictionary:
	var arena := make(bug("a", "none", {"skills": skills}), bug("b"))
	if effect != "": arena._actors[1 if effect == "缩壳" else 0].effects[effect] = {"remaining": 10.0, "multiplier": 1.0}
	return first_hit(arena)

## 斗虫招表（2026-11-10 主管确认，数值暂定）：50 招与振翅冲的数据、远程规则、特殊招和打中后的效果。
func test_move_table() -> void:
	check(Skills.SKILLS.size() == 154 and Skills.RANGED.size() == 18, "53 moves plus the 10 new signature and 77 unique moves (2026-11-12) and 14 more unique moves (2026-11-19) are listed; eighteen are ranged")
	var bad := []
	for name in Skills.SKILLS:
		var e: Dictionary = Skills.entry(name)
		var why := Arena.validate_actor(bug("x", "none", {"skills": [e]}))
		if why != "": bad.append(name + ":" + why)
		if (name in Skills.RANGED or name == "暴风翼") != Tactics.ranged(e): bad.append(name + ":ranged") # 暴风翼是远程的稀有招
	check(bad.is_empty(), "every move validates and exactly the listed ranged moves are ranged " + str(bad))
	check(is_equal_approx(Tactics.cost(Skills.entry("流光")), 60.0 * 0.3 * 1.3) and is_equal_approx(Tactics.cost(Skills.entry("撒鳞粉")), 12.0 * 1.3), "ranged moves cost 30% more energy")
	check(not Tactics.melee(Skills.entry("流光")) and Tactics.melee({"kind": "magic", "move": "acid", "power": 40}), "流光 is ranged now and 酸液 is a melee move")
	# 远程：贴身用不出来；隔开距离时侧着身也能打。
	var opts := Config.arena()
	var shooter := make(bug("a", "none", {"style": "skirmisher", "skills": [Skills.entry("流光")]}), bug("b", "none", {"style": "brawler"}), opts, 3)
	var a: Dictionary = shooter._actors[0]; var b: Dictionary = shooter._actors[1]
	a.energy = 40.0; a.heading = 0.0
	var reach := Tactics.reach_of(a, b, opts)
	var near := Tactics.choose(a, b, Vector2(reach * 0.8, 0.0), opts, BASIC, Callable(shooter, "element_multiplier"))
	var far := Tactics.choose(a, b, Vector2(reach * 2.0, 0.0).rotated(deg_to_rad(90)), opts, BASIC, Callable(shooter, "element_multiplier"))
	check(str(near.get("id", "")) == "basic" and str(far.get("id", "")) == "流光", "ranged moves need distance but not facing")
	# 缩壳伤害减半、静伏 ×1.6、绝地反击 ×2、装死偷袭必暴击。
	var plain := hit_with("")
	check(is_equal_approx(float(hit_with("缩壳").damage), float(plain.damage) * 0.5), "缩壳 halves the damage taken")
	check(is_equal_approx(float(hit_with("静伏").damage), float(plain.damage) * 1.6), "静伏: the next hit deals ×1.6")
	check(is_equal_approx(float(hit_with("绝地").damage), float(plain.damage) * 2.0), "绝地反击: the next hit deals ×2")
	var sneak := hit_with("偷袭")
	check(sneak.critical and sneak.get("sneak", false), "装死偷袭: the first hit after getting up is a critical")
	# 卷球：防御 ×2、不出手、不会被掀翻；千钧角必掀翻。
	var ai_arena := make(bug("a", "none", {"style": "brawler"}), bug("b", "none", {"style": "brawler"}), opts, 5)
	var x: Dictionary = ai_arena._actors[0]; var y: Dictionary = ai_arena._actors[1]
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var flips := 0
	for n in 20:
		y.ai.flipped = 0.0
		if Tactics.wound(x, y, Skills.entry("千钧角"), 1.0, false, false, rng).has("flip"): flips += 1
	y.ai.flipped = 0.0; y.effects["卷球"] = {"remaining": 3.0, "multiplier": 1.0}
	check(flips == 20 and not Tactics.wound(x, y, Skills.entry("千钧角"), 1.0, false, false, rng).has("flip"), "千钧角 always flips; a balled-up bug never flips")
	check(is_equal_approx(float(ai_arena._effective(y).stats["防御"]), 40.0) and not Tactics.may_attack(y), "卷球 doubles defence and stops attacking")
	# 空中扑击必算背击；刺吸回一半；毒螫上毒；警报素加两项 8 秒；闪光降命中 3 秒。
	var dives := finish(make(bug("a", "none", {"skills": [Skills.entry("空中扑击")]}), bug("b"))).filter(func(e): return str(e.get("skill", "")) == "空中扑击" and e.has("damage"))
	check(not dives.is_empty() and dives.all(func(e): return e.back), "空中扑击 always counts as a back attack")
	var sips := finish(make(bug("a", "none", {"skills": [Skills.entry("刺吸")]}), bug("b"))).filter(func(e): return str(e.get("skill", "")) == "刺吸" and float(e.get("damage", 0.0)) > 0.0)
	check(not sips.is_empty() and sips.all(func(e): return is_equal_approx(float(e.drain), float(e.damage) * 0.5)), "刺吸 heals half the damage dealt")
	var stings := finish(make(bug("a", "none", {"skills": [Skills.entry("毒螫")]}), bug("b"))).filter(func(e): return str(e.get("skill", "")) == "毒螫" and float(e.get("damage", 0.0)) > 0.0)
	check(not stings.is_empty() and stings.all(func(e): return e.get("poisoned", false)), "毒螫 poisons on every hit")
	var alarm := make(bug("a", "none", {"skills": [Skills.entry("警报素")]}), bug("b"))
	var flash := make(bug("a", "none", {"skills": [Skills.entry("闪光")]}), bug("b"))
	var got := {}; var dazzled := {}
	for n in 300:
		alarm.advance(0.01); flash.advance(0.01)
		if got.is_empty() and alarm._actors[0].effects.has("攻击"): got = alarm._actors[0].effects.duplicate(true)
		if dazzled.is_empty() and flash._actors[1].effects.has("命中"): dazzled = flash._actors[1].effects.duplicate(true)
	check(got.has("速度") and float(got["攻击"].remaining) > 7.9 and float(got["攻击"].remaining) <= 8.0, "警报素 raises attack and speed for 8 seconds")
	check(not dazzled.is_empty() and is_equal_approx(float(dazzled["命中"].multiplier), 0.64) and float(dazzled["命中"].remaining) <= 3.0, "闪光 lowers accuracy two levels for 3 seconds")
	# 假眼纹只挡一次近身攻击。
	var moth := make(bug("a"), bug("b"))
	moth._actors[1].effects["假眼纹"] = {"remaining": 12.0, "multiplier": 1.0}
	check(moth._evasion(moth._actors[0], moth._actors[1], BASIC) == "eyespot" and moth._evasion(moth._actors[0], moth._actors[1], BASIC) == "", "假眼纹 makes the next melee attack miss, once")
	# 断肢逃生：被夹住时自断一足脱身。
	var stick := make(bug("a", "none", {"style": "brawler"}), bug("b", "none", {"style": "brawler", "skills": [Skills.entry("断肢逃生")]}), opts, 2)
	var held: Dictionary = stick._actors[1]
	held.ai.held = 1.0; held.ai.held_by = 0; held.ai.bind = true; held.ai.held_move = "clamp"; held.energy = 40.0
	var pick := Tactics.choose(held, stick._actors[0], Vector2(1.0, 0.0), opts, BASIC, Callable(stick, "element_multiplier"))
	var said := {}
	stick._special(held, pick, said)
	check(str(pick.get("id", "")) == "断肢逃生" and held.ai.held == 0.0 and said.get("escape", false) and Tactics.injuries_of(held).legs.size() == 1, "断肢逃生 sheds a leg to break free when held")
	# 回马枪一场 3 次、借力一场 2 次。
	var duel := make(bug("a", "none", {"style": "brawler"}), bug("b", "none", {"style": "brawler", "skills": [Skills.entry("回马枪"), Skills.entry("借力")]}), opts, 2)
	var hitter: Dictionary = duel._actors[0]; var target: Dictionary = duel._actors[1]
	var turned := 0; var thrown := 0
	for n in 4:
		var ev := {}
		target.cooldown = 1.0; hitter.ai.flipped = 0.0
		duel._on_hit(0, hitter, target, Skills.entry("挑角"), 5.0, true, Vector2(1.0, 0.0), ev, [0.0, 0.0], [])
		if ev.get("counter_turn", false) and target.cooldown == 0.0: turned += 1
		if ev.get("counter_flip", false) and hitter.ai.flipped > 0.0: thrown += 1
	check(turned == 3 and thrown == 2, "回马枪 strikes back three times a fight and 借力 throws twice " + str([turned, thrown]))
	# 织网：对方站进网里速度降两级。
	var spider := make(bug("a"), bug("b"))
	spider._special(spider._actors[0], Skills.entry("织网"), {})
	var webbed: Array = spider.advance(0.05).events
	check(is_equal_approx(float(spider._actors[1].effects.get("速度", {}).get("multiplier", 1.0)), 0.64) and webbed.any(func(e): return e.get("web", false)), "a web slows an opponent standing in it by two levels")

## 逐种分招（2026-11-10）：新虫表每种都有招，招名都查得到，第 6 招是本系 10 级的稀有招，特色招只给合习性的虫；10 级时带进斗盆的招都合法。
func test_species_moves() -> void:
	var missing := []; var unknown := []; var rare_bad := []; var invalid := []
	for id in Life.species():
		var m: Dictionary = Life.metadata(id)
		var name := str(m.get("name", ""))
		if not Skills.SPECIES.has(name):
			missing.append(name); continue
		var moves: Array = Skills.SPECIES[name]
		for move in moves:
			if not Skills.SKILLS.has(move) and not Life.SKILLS.has(move): unknown.append(name + ":" + move)
		var element := str(m.get("element", ""))
		if moves.size() < 5 or str(moves[mini(5, moves.size() - 1)]) != str(Skills.RARE.get(element, "")): rare_bad.append(name)
		var actor := bug("x", "none", {"element": element, "skills": Life.battle_skills(Life.skills_for(id, 10))})
		var why := Arena.validate_actor(actor)
		if why != "": invalid.append(name + ":" + why)
	check(missing.is_empty() and Life.species().size() >= 98, "every insect in the new table has a move list " + str(missing))
	check(unknown.is_empty(), "every listed move exists " + str(unknown))
	check(rare_bad.is_empty(), "the last move is the element's level-10 rare move " + str(rare_bad))
	check(invalid.is_empty(), "level-10 move sets are valid battle skills " + str(invalid))
	var holders := func(move: String) -> Array: return Skills.SPECIES.keys().filter(func(n): return Skills.SPECIES[n].has(move))
	check(holders.call("苦汁") == ["瓢虫"], "only ladybirds reflex-bleed")
	check(holders.call("织网") == ["络新妇"], "only web-building spiders weave (centipedes and whip spiders do not)")
	check(not Skills.SPECIES["盲蛛"].has("毒螫") and not Skills.SPECIES["盲蛛"].has("喷丝") and not Skills.SPECIES["跳蛛"].has("织网"), "harvestmen have no venom or silk; jumping spiders build no web")
	check(holders.call("卷球").all(func(n): return n in ["鼠妇", "三叶虫", "古马陆", "穴居马陆"]) and not holders.call("卷球").has("鲎") and holders.call("毒腺分泌") == ["古马陆"], "pill bugs and millipedes roll up, horseshoe crabs do not; only the giant millipede secretes venom")
	var own := {"巨脉蜻蜓": "远古俯冲", "三叶虫": "卷甲", "板足鲎": "毒尾刺", "原蜚蠊": "不死", "琥珀蚁": "琥珀酸", "古马陆": "千足碾", "巨型古跳蚤": "跃吸", "奇虾": "巨爪攫食"}
	var own_bad := []; var found := []
	for id in Life.species():
		var name := str(Life.metadata(id).get("name", ""))
		if not own.has(name): continue
		found.append(name)
		var known: Array = Life.skills_for(id, 10)
		var entries: Array = Life.battle_skills(known)
		if not known.has(own[name]) or not Life.exclusive_skill(own[name]) or known.size() > 4 or entries.size() != known.size(): own_bad.append(name + ":" + str(known))
	check(own_bad.is_empty() and found.size() == 8, "the eight ancients of the v3 roster always carry their own move " + str(own_bad))
	check(holders.call("假眼纹").all(func(n): return n in ["凤蝶", "灯笼蛾", "月光天蚕蛾", "枯叶蝶"]), "only eyespot butterflies and moths flash eyespots")
	check(Skills.SPECIES["蚱蜢"].has("后腿蹬") and not Skills.SPECIES["蝉"].has("振翅鸣") and Skills.SPECIES["蝉"].has("蝉噪"), "mimics learn their own family's moves")
	var lady := Life.battle_skills(["疾风", "吐丝", "鳞粉"])
	check(lady.map(func(e): return e.id) == ["扇翅起风", "喷丝", "撒鳞粉"] and lady.all(func(e): return Tactics.ranged(e)), "old names map to the renamed ranged moves")

func _initialize() -> void:
	test_adapter()
	test_static_passives()
	test_entry_passives()
	test_survival_passives()
	test_hit_passives()
	test_tactics_passives()
	test_endurance_and_fatigue()
	test_speed_and_agility()
	test_playstyles()
	test_chunk_equality()
	test_tally_and_report()
	test_callouts()
	test_tactics_and_trainers()
	test_match_flow()
	test_bracket()
	test_move_table()
	test_species_moves()
	print("Battle depth: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
