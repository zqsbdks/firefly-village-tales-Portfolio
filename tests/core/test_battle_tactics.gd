extends SceneTree
## 斗虫战术 AI（用户 2026-11-01）：打法与性格、走位多样、绕后、技能手法的出手距离与定身、同种子可复现、旧打法不变。
const Arena = preload("res://core/battle_arena.gd")
const Tactics = preload("res://core/battle_tactics.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func bug(id: String, stats: Dictionary, skills: Array = [], style: String = "") -> Dictionary:
	var out = {"id": id, "element": "甲", "stats": stats, "affection": 0, "passive": "none", "skills": skills}
	if style != "": out.style = style; out.temper = Tactics.temper_for(id, style)
	return out
func tank() -> Dictionary: return {"血量": 120.0, "攻击": 24.0, "防御": 24.0, "耐久": 26.0, "速度": 8.0, "敏捷": 8.0}
func quick() -> Dictionary: return {"血量": 90.0, "攻击": 20.0, "防御": 12.0, "耐久": 15.0, "速度": 22.0, "敏捷": 22.0}
func options() -> Dictionary:
	return {"healing_resolution": "net", "hp_scale": 3.5, "ai": "tactics", "radius": 12.0, "melee_range": 3.5, "move_scale": 0.25, "turn_scale": 0.1,
		"left_position": [-7.0, 0.0], "right_position": [7.0, 0.0], "left_heading": 0.0, "right_heading": PI}

## 打到分出胜负，记录事件和每 0.1 秒双方的行动。
func play(left: Dictionary, right: Dictionary, seed_value: int) -> Dictionary:
	var arena = Arena.new()
	var setup = arena.configure(left, right, options(), seed_value)
	check(setup.ok, "configure " + str(setup.get("error", "")))
	var events := []; var intents := [{}, {}]; var trace := []
	for n in 1200:
		if not arena.snapshot().result.is_empty(): break
		events.append_array(arena.advance(0.1).events)
		var snap = arena.snapshot()
		for k in 2:
			var ai = snap.actors[k].ai
			intents[k]["held" if ai.held > 0.0 else ai.intent] = true
		trace.append([snap.actors[0].position.duplicate(), snap.actors[1].position.duplicate()])
	return {"events": events, "intents": intents, "trace": trace, "result": arena.snapshot().result, "arena": arena}

## 类别走位（2026-11-12 三层方案第一层）：16 类都打得完；这类虫不做的行动不出现；绕圈的在绕、站定的不动；不带类别的和原来一样。
func families() -> void:
	var fams: Array = Tactics.FAMILIES.keys()
	check(fams.size() == 16, "16 families")
	var seen := {}
	var timeouts := 0
	for i in fams.size():
		var a = bug("a", quick() if i % 2 == 0 else tank(), [], "skirmisher" if i % 2 == 0 else "brawler"); a["family"] = fams[i]
		var b = bug("b", tank() if i % 2 == 0 else quick(), [], "brawler" if i % 2 == 0 else "skirmisher"); b["family"] = fams[(i + 5) % fams.size()]
		var r = play(a, b, 100 + i)
		check(not r.result.is_empty(), "family %s fights to a result" % fams[i])
		timeouts += int(str(r.result.get("reason", "")) == "timeout")
		seen[fams[i]] = r.intents[0]
	check(timeouts <= 2, "family fights rarely run out the clock (%d)" % timeouts)
	for id in fams:
		for intent in Tactics.FAMILIES[id].get("block", []):
			check(not seen[id].has(intent), "family %s never does %s" % [id, intent])
	var probe = bug("p", quick(), [], "skirmisher")
	probe["ai"] = Tactics.fresh(probe, RandomNumberGenerator.new())
	probe.ai.intent = "stalk"
	var sense := {"reach": 3.0, "guard": 3.0, "o": Vector2(6, 0), "p": Vector2.ZERO, "rel": PI, "dist": 6.0, "my_hp": 1.0, "d": Vector2(6, 0), "fam": Tactics.FAMILIES.runner}
	var plan: Dictionary = Tactics._plan(probe, sense)
	check(float(plan.speed) > 1.0 and Vector2(plan.goal).distance_to(Vector2.ZERO) > 0.5, "runners circle while watching")
	sense.fam = Tactics.FAMILIES.cicada
	check(float(Tactics._plan(probe, sense).speed) == 0.0, "cicadas sit still while watching")
	sense.fam = {}
	check(is_equal_approx(Vector2(Tactics._plan(probe, sense).goal).distance_to(sense.o), 3.0 * 1.3), "no family: watches from the old distance")
	# 两只都是等对手先出手的类：不会一直干等，打得完。
	var w1 = bug("a", tank(), [], "brawler"); w1["family"] = "shelled"
	var w2 = bug("b", tank(), [], "brawler"); w2["family"] = "shelled"
	var waited = play(w1, w2, 7)
	check(str(waited.result.get("reason", "")) != "timeout", "two waiting-type insects still finish the fight")
	# 对局节奏（主管 2026-11-12 定“节奏丙”暂定）：开头打折、久战加伤；招牌招、专属招开头最低 0.8 倍；参数不进 arena()（存档指纹）。
	var C = load("res://runtime/game_config.gd")
	var paced = Arena.new()
	check(paced.configure(bug("a", tank()), bug("b", tank()), C.battle_options(), 1).ok, "battle options configure")
	# 2026-11-16 试探期缩短：开头 10 秒从 0.4 倍升到满，伤害整体 ×0.38；开场类效果的时长倍数单独给（2.5 倍，和原来一样长）。
	check(is_equal_approx(paced._pace(), 0.4 * 0.38) and is_equal_approx(paced._pace({"signature": true}), 0.8 * 0.38) and is_equal_approx(paced._pace({"unique": true}), 0.8 * 0.38), "opening hits are discounted; signature and unique moves keep 0.8")
	paced._ticks = 500
	check(is_equal_approx(paced._pace(), 0.7 * 0.38), "halfway through the 10-second opening the discount is halfway gone")
	paced._ticks = 1000
	check(is_equal_approx(paced._pace(), 0.38), "the opening discount ends at 10 seconds")
	check(is_equal_approx(paced._open_scale(), 2.5), "entry effects keep their own length (2.5x) and no longer follow the opening")
	var unscaled = Arena.new(); var no_entry: Dictionary = C.battle_options(); no_entry.erase("pace_entry_scale"); unscaled.configure(bug("a", tank()), bug("b", tank()), no_entry, 1)
	check(is_equal_approx(unscaled._open_scale(), 1.0), "without the option entry effects follow the opening length as before")
	paced._ticks = 3000
	check(is_equal_approx(paced._pace(), 0.38) and is_equal_approx(paced._pace({"signature": true}), 0.38), "after the opening everyone is back to full (times the overall damage pace)")
	paced._ticks = 6000
	check(is_equal_approx(paced._pace(), (1.0 + 0.06 * 15.0) * 0.38), "late hits ramp up")
	# 2026-11-12 拉长对局：出手间隔 ×1.45，体力低于三成再 ×0.75；一场最多 120 秒。
	var me_pace: Dictionary = paced._actors[0]
	check(is_equal_approx(paced._tempo(me_pace), 1.6), "attacks come at a slower tempo")
	me_pace.hp = float(me_pace.stats["血量"]) * 0.2
	check(is_equal_approx(paced._tempo(me_pace), 1.6 * 0.75), "a badly hurt insect attacks faster")
	check(is_equal_approx(float(C.battle_options().time_limit), 150.0) and not C.arena().has("time_limit"), "a fight may run up to 150 seconds")
	# 悬殊局保底：开打 25 秒内被打到 0 的留 5% 体力，25 秒后才倒（2026-11-16 从 30 秒缩到 25 秒）。
	var floor_test = Arena.new(); floor_test.configure(bug("a", tank()), bug("b", tank()), C.battle_options(), 1)
	floor_test._actors[1].hp = 0.0
	floor_test.advance(0.1)
	check(floor_test.snapshot().result.is_empty() and float(floor_test._actors[1].hp) > 0.0, "nobody is knocked out in the first 25 seconds")
	floor_test._ticks = 2498; floor_test._actors[1].hp = 0.0
	floor_test.advance(0.01)
	check(floor_test.snapshot().result.is_empty() and float(floor_test._actors[1].hp) > 0.0, "still standing just before 25 seconds")
	floor_test._ticks = 2501; floor_test._actors[1].hp = 0.0
	check(str(floor_test.advance(0.01).result.get("reason", "")) == "knockout", "after 25 seconds a knockout ends the fight")
	check(not C.arena().has("pace_open") and not C.arena().has("ratio_curve") and is_equal_approx(float(C.battle_options().ratio_curve), 0.7) and not C.battle_options(false).has("pace_open"), "pace lives outside arena() so the save fingerprint is unchanged; the old direct-charge mode has none")
	var bad = bug("x", tank()); bad["family"] = "nope"
	check(Arena.validate_actor(bad) == "invalid_family", "an unknown family is refused")
	var F = load("res://runtime/battle_families.gd")
	var unknown := 0
	for name in F.FAMILY: unknown += int(not Tactics.FAMILIES.has(F.FAMILY[name]))
	check(F.FAMILY.size() == 100 and unknown == 0, "all 100 species have one of the 16 families")
	check(F.of("独角仙") == "horned" and F.of("没有这种虫") == "", "species name gives its family, unknown gives none")

## 招表重配（2026-11-12 三层方案）：100 种都有招表，每招都有条目；招牌招、专属招带标记；“休息”只给五种；
## 旧存档里按旧招表写的招照样认，读出来换成新招。
func skill_tables() -> void:
	var L = load("res://runtime/game_insect_life.gd")
	var BS = load("res://runtime/battle_skills.gd")
	var F = load("res://runtime/battle_families.gd")
	var broken := []; var rests := []; var no_sign := []
	for name in F.FAMILY:
		var table: Array = BS.SPECIES.get(name, [])
		if table.size() < 5 or table.size() > 6: broken.append(name + " 招数")
		var entries: Array = L.battle_skills(table)
		if entries.size() != table.size(): broken.append(name + " 有招没有条目")
		if not BS.SIGNATURE[F.FAMILY[name]] in table: no_sign.append(name)
		if "休息" in table: rests.append(name)
		for e in entries:
			if Arena.validate_actor({"id": "x", "element": "甲", "stats": tank(), "affection": 0, "passive": "none", "skills": [e]}) != "": broken.append(name + " " + str(e.id))
	check(BS.SPECIES.size() == 100 and broken.is_empty(), "all 100 species have 5-6 valid skills: %s" % str(broken))
	check(no_sign.is_empty(), "every species knows its family's signature move: %s" % str(no_sign))
	rests.sort()
	var want := ["蝼蛄", "冬尺蛾", "石蛾", "圣甲虫", "穴居马陆"]; want.sort()
	check(rests == want, "only the five stamina insects rest: %s" % str(rests))
	var uniques := {}
	for name in BS.UNIQUE:
		uniques[BS.UNIQUE[name]] = int(uniques.get(BS.UNIQUE[name], 0)) + 1
		if not BS.UNIQUE[name] in BS.SPECIES[name]: broken.append(name + " 不会自己的专属招")
	check(broken.is_empty() and uniques.values().all(func(n): return n == 1), "each unique move belongs to exactly one species, which knows it: %s" % str(broken))
	check(BS.entry("掀翻").get("signature", false) and BS.entry("叉角挑飞").get("unique", false) and not BS.entry("挑角").has("signature") and not BS.entry("挑角").has("unique"), "signature and unique moves are marked")
	var ancient: Array = L.battle_skills(["巨爪攫食"])
	check(ancient.size() == 1 and ancient[0].get("unique", false), "an ancient's own move counts as unique")
	var beetle = L.Catalog.species_id("独角仙")
	check(L.skills_for(beetle, 7) == ["撞击", "挑角", "掀翻", "叉角挑飞"] and L.skills_for(beetle, 10) == ["掀翻", "叉角挑飞", "角推", "千钧角"], "level 7 knows base, class, signature and unique moves; level 10 keeps signature and unique")
	var saved := {"id": "b1", "species": beetle, "level": 7, "skills": ["撞击", "挑角", "甲壳冲撞", "角推"]}
	check(L.valid_skill_list(saved), "skills written by the previous table still validate")
	check(L.skills_outdated(saved) and L.known_skills(saved) == ["撞击", "挑角", "掀翻", "叉角挑飞"], "old skills are replaced by the new table at the insect's level")
	var chosen := {"id": "b2", "species": beetle, "level": 7, "skills": ["撞击", "角推", "掀翻"]}
	check(not L.skills_outdated(chosen) and L.known_skills(chosen) == ["撞击", "角推", "掀翻"], "skills that are all in the new table stay as the player chose")
	var taught := {"id": "b3", "species": beetle, "level": 7, "skills": ["撞击", "甲壳冲撞", "回马枪"]}
	check(L.known_skills(taught) == ["挑角", "掀翻", "叉角挑飞", "回马枪"], "a secret move is kept when the table is recomputed")
	# 缩壳反撞：出手以后带一会儿护壳。
	var sheller = bug("a", tank(), [BS.entry("缩壳反撞")], "brawler")
	var guarded := false
	for seed_value in range(1, 6):
		var r = play(sheller.duplicate(true), bug("b", tank(), [], "brawler"), seed_value)
		if int(r.arena._actors[0].get("used", {}).get("缩壳反撞", 0)) > 0: guarded = true
	check(guarded, "the shell-counter signature move gets used")
	# 专属招二期的小机制（2026-11-12）。
	# 舍身螫：打中后自己掉一截体力，一场只用一次。
	var stung = play(bug("a", tank(), [BS.entry("舍身螫")], "brawler"), bug("b", tank(), [], "brawler"), 3)
	var self_hits := 0
	for e in stung.events:
		if e.has("self_damage"): self_hits += 1
	check(self_hits <= 1 and int(stung.arena._actors[0].get("used", {}).get("舍身螫", 0)) == 1, "the sacrificial sting is used once and costs its user health (%d)" % self_hits)
	# 反应式的招（叩弹）：能触发的次数看招的 uses。
	var clicking = Arena.new(); clicking.configure(bug("a", tank(), [BS.entry("叩弹")], "brawler"), bug("b", tank()), options(), 1)
	var first_two: bool = not clicking._reactive(clicking._actors[0], "click_up").is_empty() and not clicking._reactive(clicking._actors[0], "click_up").is_empty()
	check(first_two and clicking._reactive(clicking._actors[0], "click_up").is_empty() and clicking._reactive(clicking._actors[1], "click_up").is_empty(), "a reactive move triggers as many times as its uses allow, and only for the insect that knows it")
	# 触须探路：甩掉降命中，下一击不会打偏；扁身潜行：下一次被近身攻击落空。
	var feeling = Arena.new(); feeling.configure(bug("a", tank(), [BS.entry("触须探路")], "brawler"), bug("b", tank()), options(), 1)
	var plain_hit := {"id": "basic", "kind": "physical", "power": 30.0, "element": "neutral"}
	feeling._actors[0].effects["命中"] = {"remaining": 5.0, "multiplier": 0.0}
	feeling._special(feeling._actors[0], BS.entry("触须探路"), {})
	check(not feeling._actors[0].effects.has("命中") and feeling._evasion(feeling._actors[0], feeling._actors[1], plain_hit) == "" and not feeling._actors[0].effects.has("探路"), "feeling the way clears the accuracy penalty and the next hit lands")
	feeling._actors[1].effects["潜行"] = {"remaining": 5.0, "multiplier": 1.0}
	check(feeling._evasion(feeling._actors[0], feeling._actors[1], plain_hit) == "slip" and not feeling._actors[1].effects.has("潜行"), "slipping away dodges exactly one melee hit")
	# 腐气、织机声：精力往下掉。
	var drained = Arena.new(); drained.configure(bug("a", tank()), bug("b", tank()), options(), 1)
	var energy_before: float = drained._actors[1].energy
	drained._actors[1].effects["精力"] = {"remaining": 3.0, "multiplier": 1.0, "rate": 30.0}
	drained.advance(0.5)
	check(drained._actors[1].energy < energy_before - 5.0, "the energy drain debuff drains energy")
	# 熔壳：缩壳时带着反伤的数。
	var molten = Arena.new(); molten.configure(bug("a", tank(), [BS.entry("熔壳")], "brawler"), bug("b", tank()), options(), 1)
	molten._special(molten._actors[0], BS.entry("熔壳"), {})
	check(is_equal_approx(float(molten._actors[0].effects.get("缩壳", {}).get("reflect", 0.0)), 0.25), "the molten shell carries its scald")
	# 专属特性（14 个，不是招）。
	check(BS.TRAITS.size() == 14 and BS.TRAITS.values().all(func(t): return t in Arena.TRAITS) and BS.UNIQUE.size() + BS.TRAITS.size() >= 86, "14 species carry a trait instead of a unique move (%d unique)" % BS.UNIQUE.size())
	# 2026-11-19：带特性的 14 种也各有一个专属招，100 种都有专属招（远古 8 种的在虫子招表里）。
	check(BS.TRAITS.keys().all(func(n): return BS.UNIQUE.has(n)) and BS.UNIQUE.size() == 92, "trait species also have a unique move (%d unique)" % BS.UNIQUE.size())
	var bad_trait = bug("x", tank()); bad_trait["trait"] = "nope"
	check(Arena.validate_actor(bad_trait) == "invalid_trait", "an unknown trait is refused")
	var may = bug("a", tank()); may["trait"] = "mayfly"
	var relic = bug("b", tank()); relic["trait"] = "ice_relic"
	var cold_opts := options(); cold_opts["cold"] = true
	var traited = Arena.new(); traited.configure(may, relic, cold_opts, 1)
	check(is_equal_approx(traited._effective(traited._actors[0]).stats["攻击"], tank()["攻击"] * 1.3) and is_equal_approx(traited._effective(traited._actors[1]).stats["防御"], tank()["防御"] * 1.1), "the mayfly opens 30% stronger; the ice relic is 10% tougher in the cold")
	traited._ticks = 1100; traited._options["now"] = 11.0
	var may_hp: float = traited._actors[0].hp
	traited.advance(1.0)
	check(is_equal_approx(traited._effective(traited._actors[0]).stats["攻击"], tank()["攻击"]) and traited._actors[0].hp < may_hp, "after ten seconds the mayfly is back to normal and slowly loses health")
	var dodger = bug("b", tank()); dodger["trait"] = "slender"
	var slim = Arena.new(); slim.configure(bug("a", tank()), dodger, options(), 5)
	var dodged := 0
	for n in 400:
		if slim._evasion(slim._actors[0], slim._actors[1], plain_hit) == "slender": dodged += 1
	check(dodged > 20 and dodged < 90, "the slender damselfly dodges about 12%% of hits (%d of 400)" % dodged)
	var centipede = bug("a", tank()); centipede["trait"] = "many_legs"; centipede["injuries"] = {"legs": ["l1", "l2", "l3"], "wings": [], "jaws": []}
	var legs_stats: Dictionary = tank()
	Tactics.injured_stats(centipede, legs_stats)
	check(is_equal_approx(legs_stats["速度"], tank()["速度"]), "the house centipede keeps its speed with up to three legs lost")
	# 专属招的附带效果（2026-11-12 补）。
	var rider = Arena.new(); rider.configure(bug("a", tank(), [BS.entry("晶尾刺"), BS.entry("贴地盾")]), bug("b", tank()), options(), 1)
	rider._actors[0].effects["命中"] = {"remaining": 5.0, "multiplier": 0.0}
	check(rider._evasion(rider._actors[0], rider._actors[1], BS.entry("晶尾刺")) == "", "the crystal tail sting always lands")
	rider._actors[1].effects["闪避"] = {"remaining": 4.0, "multiplier": 1.0}
	rider._actors[0].effects.erase("命中")
	check(rider._evasion(rider._actors[0], rider._actors[1], plain_hit) == "twig", "turning into a twig dodges hits")
	rider._special(rider._actors[0], BS.entry("贴地盾"), {})
	var anchored: Dictionary = rider._actors[0]
	anchored.ai.vel = [0.0, 0.0]
	Tactics.land(rider._actors[1], 1, anchored, {"move": "uplift", "power": 70.0}, 30.0, true, options())
	check(anchored.effects.has("贴地") and Vector2(anchored.ai.vel[0], anchored.ai.vel[1]).length() < 0.001, "the ground shield is not knocked back")
	var gnaw_rider: Dictionary = BS.entry("蛀蚀").on_hit_debuff
	check(is_equal_approx(float(gnaw_rider.multiplier), 0.9) and is_equal_approx(float(gnaw_rider.get("stack_min", 1.0)), 0.81) and is_equal_approx(float(BS.entry("蛀蚀").vs_element.get("甲", 1.0)), 1.3), "termite gnawing stacks down to 0.81 defence and hits shelled insects harder")
	# 新机制第一批（2026-11-12）：常态飞行、憋气、合翅隐身、钻地。
	var flyer = bug("b", quick(), [], "skirmisher"); flyer["family"] = "hunter"
	var sky = Arena.new(); sky.configure(bug("a", tank()), flyer, options(), 9)
	sky.advance(0.2)
	check(Tactics.aloft(sky._actors[1]), "a hunter cruises in the air from the start")
	var air_miss := 0; var leap_miss := 0
	var leap_hit := {"id": "跃击", "kind": "physical", "power": 40.0, "element": "刃", "move": "leap"}
	for n in 300:
		if sky._evasion(sky._actors[0], sky._actors[1], plain_hit) == "cruise": air_miss += 1
		if sky._evasion(sky._actors[0], sky._actors[1], leap_hit) == "cruise": leap_miss += 1
	check(air_miss == 300 and leap_miss == 0, "plain melee hits from the ground never reach a flying insect, leaping moves always do (%d, %d)" % [air_miss, leap_miss])
	var air_foe: Dictionary = sky._effective(sky._actors[1])
	check(Tactics.air_shy(sky._actors[0], air_foe, plain_hit) and not Tactics.air_shy(sky._actors[0], air_foe, leap_hit), "the ground AI holds plain bites while the foe is up in the air")
	sky._actors[1].energy = 0.0
	sky.advance(0.1)
	check(Tactics.aloft(sky._actors[1]) or float(sky._actors[1].ai.get("swoop", 0.0)) > 0.0, "out of energy, the hunter still stays up in the air")
	sky._actors[1].ai.flipped = 1.0
	sky.advance(0.1)
	check(not Tactics.aloft(sky._actors[1]), "a flipped hunter is down on the ground")
	var hidden = Arena.new(); hidden.configure(bug("a", tank()), bug("b", tank(), [BS.entry("合翅隐身"), BS.entry("憋气"), BS.entry("钻地")]), options(), 1)
	hidden._special(hidden._actors[1], BS.entry("合翅隐身"), {})
	check(Tactics.choose(hidden._actors[0], hidden._effective(hidden._actors[1]), Vector2(1, 0), options(), plain_hit, Arena.element_multiplier).is_empty(), "an insect cannot attack an opponent it cannot find")
	hidden._actors[1].effects.erase("隐身")
	hidden._special(hidden._actors[1], BS.entry("憋气"), {})
	check(hidden._evasion(hidden._actors[0], hidden._actors[1], plain_hit) == "submerged" and not Tactics.may_attack(hidden._actors[1]), "a submerged insect cannot be hit in melee and does not attack")
	hidden._actors[1].effects.erase("潜水")
	hidden._special(hidden._actors[1], BS.entry("钻地"), {})
	check(hidden._evasion(hidden._actors[0], hidden._actors[1], {"id": "流光", "kind": "magic", "power": 60.0, "element": "翅", "move": "beam"}) == "burrowed", "nothing reaches a burrowed insect")
	var hp_above: float = hidden._actors[0].hp
	hidden.advance(2.2)
	check(hidden._actors[0].hp < hp_above and not hidden._actors[1].effects.has("钻地") and not hidden._actors[1].has("burrow_t"), "the burrower comes up under its opponent and hits it")
	# 对手飞在空中：拱出来只打一半，掀不翻。
	var sky_foe = bug("a", tank(), [], "skirmisher"); sky_foe["family"] = "hunter"
	var dig = Arena.new(); dig.configure(sky_foe, bug("b", tank(), [BS.entry("钻地")]), options(), 1)
	dig.advance(0.1)
	dig._special(dig._actors[1], BS.entry("钻地"), {})
	var heave_events := []; var flipped_at_heave := -1.0
	for n in 30:
		for e in dig.advance(0.1).events:
			if e.get("burrow", false):
				heave_events.append(e); flipped_at_heave = float(dig._actors[0].ai.flipped)
	check(heave_events.size() == 1 and not heave_events[0].has("flip") and flipped_at_heave <= 0.0, "a burrower cannot flip an insect flying above it")
	# 新机制第二批：粪球、狐火（会动的投射物）和臭气团（地上的一片）。
	var field = Arena.new(); field.configure(bug("a", tank(), [BS.entry("推粪球"), BS.entry("狐火"), BS.entry("臭气弹")]), bug("b", tank()), options(), 2)
	field._special(field._actors[0], BS.entry("推粪球"), {})
	check(field._actors[0].get("shots", []).size() == 1, "the dung ball starts rolling")
	var foe_hp: float = field._actors[1].hp
	var foe_at: Array = field._actors[1].position
	field._actors[0].shots[0].pos = [float(foe_at[0]) - 1.0, float(foe_at[1])]; field._actors[0].shots[0].vel = [8.0, 0.0]
	field.advance(0.3)
	check(field._actors[1].hp < foe_hp, "the ball hits its target")
	field._actors[0].erase("shots")
	field._special(field._actors[0], BS.entry("狐火"), {})
	check(field._actors[0].get("shots", []).size() == 3, "three will-o'-the-wisps drift out")
	field._special(field._actors[0], BS.entry("臭气弹"), {})
	field._actors[1].position = field._actors[0].position.duplicate()
	var blinded := 0
	for n in 400:
		if field._evasion(field._actors[1], field._actors[0], plain_hit) == "blind": blinded += 1
	check(blinded > 60 and blinded < 140, "attacking from inside the stink cloud misses about a quarter of the time (%d of 400)" % blinded)

func _initialize() -> void:
	# 开发定数值的安全边界：最大叠加仍只有一半概率断肢；回放同一随机数精确验证上界。
	var force = bug("force", tank()); force.stats["攻击"] = 1000.0
	var wound_rng = RandomNumberGenerator.new()
	for seed_value in range(128):
		var victim = bug("victim", quick())
		victim.hp = victim.stats["血量"]; victim.ai = {"flipped": 0.0, "vel": [0.0, 0.0], "strike": {}}
		wound_rng.seed = seed_value
		var should_sever = wound_rng.randf() < 0.5
		wound_rng.seed = seed_value
		var wound = Tactics.wound(force, victim, {"move": "horn"}, 1000.0, true, true, wound_rng)
		check(wound.has("sever") == should_sever, "重击、背击、暴击叠加后断肢概率仍封顶 50%")
		if wound.has("flip"):
			check(is_equal_approx(wound.flip, Tactics.flip_time(victim)), "翻倒时长按耐久算，每断足再加 0.15 秒（用户 2026-11-09 改定：耐久管起身快慢）")
	# 校验：打法、性格、手法都可选，填错拒绝。
	check(Arena.validate_actor(bug("a", tank(), [], "brawler")) == "", "style and temper accepted")
	var bad = bug("a", tank()); bad.style = "dancer"
	check(Arena.validate_actor(bad) == "invalid_style", "unknown style rejected")
	bad = bug("a", tank()); bad.temper = {"aggression": 2.0}
	check(Arena.validate_actor(bad) == "invalid_temper", "bad temper rejected")
	bad = bug("a", tank(), [{"id": "x", "kind": "physical", "element": "甲", "power": 40, "move": "teleport"}])
	check(Arena.validate_actor(bad) == "invalid_skill_move", "unknown move rejected")
	check(Arena.validate_options(options()) == "", "tactics option accepted")
	var wrong = options(); wrong.ai = "chaos"
	check(Arena.validate_options(wrong) == "invalid_option_ai", "unknown ai rejected")
	# 性格：同一只虫固定，不同个体不同，都在 0～1 内。
	check(Tactics.temper_for("bug-1", "brawler") == Tactics.temper_for("bug-1", "brawler"), "same individual same temper")
	check(Tactics.temper_for("bug-1", "brawler") != Tactics.temper_for("bug-2", "brawler"), "different individuals differ")
	check(Tactics.valid_temper(Tactics.temper_for("bug-3", "skirmisher")), "temper within range")

	# 同种子同结果，不同种子打法不同。
	var one = play(bug("a", quick(), [], "skirmisher"), bug("b", tank(), [], "brawler"), 7)
	var two = play(bug("a", quick(), [], "skirmisher"), bug("b", tank(), [], "brawler"), 7)
	check(one.result == two.result and one.trace == two.trace, "same seed replays exactly")
	var three = play(bug("a", quick(), [], "skirmisher"), bug("b", tank(), [], "brawler"), 8)
	check(one.trace != three.trace, "another seed moves differently")
	# 镜像对手（同属性同打法）也不会走成照镜子。
	var mirror = play(bug("a", quick(), [], "scrapper"), bug("b", quick(), [], "scrapper"), 3)
	var asymmetric := false
	for pair in mirror.trace:
		if absf(pair[0][0] + pair[1][0]) > 0.5 or absf(pair[0][1] + pair[1][1]) > 0.5: asymmetric = true
	check(asymmetric, "a mirror match does not move in lockstep")
	# 打法多样：一局里每只虫都会换几种行动；快虫对慢重甲能绕到背后。
	check(one.intents[0].size() >= 3 and one.intents[1].size() >= 2, "several intents per fight " + str(one.intents))
	var back := 0
	for seed_value in [1, 2, 3, 4, 5]:
		for e in play(bug("a", quick(), [], "skirmisher"), bug("b", tank(), [], "brawler"), seed_value).events:
			if int(e.get("attacker", -1)) == 0 and e.get("back", false): back += 1
	check(back > 0, "the quick skirmisher lands back attacks on a slow tank")
	check(one.result.reason in ["knockout", "timeout"], "the fight ends")
	# 种族定打法（用户 2026-11-01）：硬拼型只正面压上、角力、对峙，从不绕后、佯攻。
	var head_on := true
	for seed_value in [1, 2, 3, 4]:
		var fight = play(bug("h", tank(), [], "brawler"), bug("q", quick(), [], "skirmisher"), seed_value)
		for intent in fight.intents[0]: head_on = head_on and not intent in ["flank", "feint", "shoot", "ambush"]
	check(head_on, "a brawler never circles behind, feints or snipes (it may rarely dodge)")

	# 吐丝：隔着几个身位出手，命中把对方缠住；被缠住时不能还手。
	var silk = {"id": "吐丝", "kind": "debuff", "attribute": "速度", "multiplier": 0.8, "policy": "refresh", "move": "silk"}
	var spinner = play(bug("s", quick(), [silk], "pouncer"), bug("t", tank(), [], "brawler"), 11)
	var shot := false; var bound := false
	for e in spinner.events:
		if e.get("move", "") == "silk" and int(e.get("attacker", -1)) == 0: shot = true; bound = bound or e.has("hold")
	check(shot and bound, "silk is spun and binds")
	var arena = Arena.new(); arena.configure(bug("s", quick(), [silk]), bug("t", tank()), options(), 1)
	var silk_reach := false
	for n in 600:
		var snap = arena.snapshot()
		var gap = Vector2(snap.actors[0].position[0], snap.actors[0].position[1]).distance_to(Vector2(snap.actors[1].position[0], snap.actors[1].position[1]))
		for e in arena.advance(0.01).events:
			if e.get("move", "") == "silk" and gap > options().melee_range * 1.2: silk_reach = true
		if silk_reach or not arena.snapshot().result.is_empty(): break
	check(silk_reach, "silk lands from beyond biting range")
	var held = {"ai": Tactics.fresh(bug("t", tank()), RandomNumberGenerator.new())}
	held.ai.held = 0.5; held.ai.bind = true
	check(not Tactics.may_attack(held), "a bound insect cannot strike back")
	held.ai.bind = false
	check(Tactics.may_attack(held), "a clamped insect can still bite")
	# 铁颚夹：夹住对方，对方被拖在颚前。
	var clamp = {"id": "铁颚夹", "kind": "physical", "element": "甲", "power": 80, "move": "clamp"}
	var gripped := false
	# 2026-11-09：闪避改看速度后，快虫常闪开蓄力慢的铁颚夹（本意），这里用同样慢的对手只查“夹住”这个机制。
	for seed_value in [5, 6, 7, 8]:
		var grip = play(bug("g", tank(), [clamp], "brawler"), bug("v", tank(), [], "brawler"), seed_value)
		gripped = gripped or grip.events.any(func(e): return e.get("move", "") == "clamp" and e.has("hold"))
	check(gripped, "the clamp holds its target")
	# 不开战术 AI 时仍是原来的直冲打法（没有 ai 字段）。
	var plain = options(); plain.erase("ai")
	var old = Arena.new(); old.configure(bug("a", quick()), bug("b", tank()), plain, 1)
	check(not old.snapshot().actors[0].has("ai"), "the direct mode is unchanged")
	# 断肢与翻倒（用户 2026-11-01）：体型与伤势校验、伤势折属性、断颚不能夹、翻倒不能出手且挨打加三成。
	check(Arena.validate_actor(bug("a", tank()).merged({"body": {"legs": 4, "wings": false, "jaws": true}})) == "", "a spider body is accepted")
	check(Arena.validate_actor(bug("a", tank()).merged({"body": {"legs": 9, "wings": true, "jaws": true}})) == "invalid_body", "nine pairs of legs are rejected")
	check(Arena.validate_actor(bug("a", tank()).merged({"injuries": {"legs": ["L5"], "wings": [], "jaws": []}})) == "invalid_injuries", "a leg the body lacks is rejected")
	var maimed = bug("m", tank()).merged({"injuries": {"legs": ["L0", "R1"], "wings": ["L"], "jaws": ["R"]}})
	check(Arena.validate_actor(maimed) == "", "recorded injuries are accepted")
	var cut_stats = tank().duplicate(); Tactics.injured_stats(maimed, cut_stats)
	check(is_equal_approx(cut_stats["速度"], 8.0 * 0.92 * 0.92) and is_equal_approx(cut_stats["敏捷"], 8.0 * 0.9) and is_equal_approx(cut_stats["攻击"], 24.0 * 0.85), "each lost limb weakens its attribute")
	check(not Tactics.usable(maimed, clamp) and Tactics.usable(bug("w", tank()), clamp), "a lost jaw cannot clamp")
	var severed := 0; var flipped := 0; var struck_while_down := false
	for seed_value in range(20, 32):
		var arena2 = Arena.new()
		arena2.configure(bug("g", tank(), [clamp], "brawler"), bug("v", quick(), [], "skirmisher"), options(), seed_value)
		for n in 6000:
			if not arena2.snapshot().result.is_empty(): break
			var before = arena2.snapshot()
			for e in arena2.advance(0.01).events:
				if e.has("sever"): severed += 1
				if e.has("flip"): flipped += 1
				if e.has("attacker") and e.target != e.attacker and before.actors[e.attacker].ai.flipped > 0.02: struck_while_down = true
		check(Tactics.valid_injuries(Tactics.injuries_of(arena2.snapshot().actors[1]), Tactics.body_of(arena2.snapshot().actors[1])), "injuries stay well-formed")
	check(not struck_while_down, "a flipped insect cannot strike")
	check(severed > 0, "critical and back hits sometimes tear off a limb")
	check(flipped > 0, "heavy blows sometimes flip the target")
	# 体型（用户 2026-11-01）：不改属性，只改出手距离、体重、转身、闪避；同属性时大虫占优，小虫仍有胜局。
	var tiny = bug("t", tank(), [], "brawler"); tiny.size = 0.55
	var huge = bug("h", tank(), [], "brawler"); huge.size = 1.5
	var mid = bug("m", tank(), [], "brawler")
	check(Arena.validate_actor(tiny) == "", "a size is accepted")
	bad = bug("a", tank()); bad.size = 3.0
	check(Arena.validate_actor(bad) == "invalid_size", "an impossible size is rejected")
	check(is_equal_approx(Tactics.reach_of(mid, mid, options()), 3.5), "two medium insects reach exactly the attack range")
	check(Tactics.reach_of(tiny, huge, options()) < Tactics.reach_of(huge, tiny, options()), "the big one bites from further away")
	check(Tactics.mass(huge) > Tactics.mass(mid) * 1.4 and Tactics.mass(tiny) < Tactics.mass(mid) * 0.6, "weight grows with size")
	check(Tactics.turn_rate(tank(), options(), 0.55) > Tactics.turn_rate(tank(), options(), 1.5), "small insects turn faster")
	# 视距（用户 2026-11-09）：大的那只按大型 1.25 显示，小的乘同一个倍数；一样大就都是 1.25。
	var zoom = options(); zoom.same_size_scale = 1.25
	var twin = Arena.new(); twin.configure(tiny.duplicate(true), bug("t2", tank(), [], "brawler").merged({"size": 0.55}), zoom, 3)
	check(twin.snapshot().actors.all(func(x): return is_equal_approx(x.size, 1.25)), "two tiny insects are shown and fought at the large scale")
	var giants = Arena.new(); giants.configure(huge.duplicate(true), bug("h2", tank(), [], "brawler").merged({"size": 1.5}), zoom, 3)
	check(giants.snapshot().actors.all(func(x): return is_equal_approx(x.size, 1.25)), "two huge insects are also shown at the large scale")
	var small = bug("s", tank(), [], "brawler"); small.size = 0.75
	var pair = Arena.new(); pair.configure(small.duplicate(true), mid.duplicate(true), zoom, 3)
	check(is_equal_approx(pair.snapshot().actors[0].size, 0.9375) and is_equal_approx(pair.snapshot().actors[1].size, 1.25), "0.75 against 1 is shown as 0.94 against 1.25 (same ratio)")
	var odd = Arena.new(); odd.configure(tiny.duplicate(true), huge.duplicate(true), zoom, 3)
	check(is_equal_approx(odd.snapshot().actors[1].size, 1.25) and is_equal_approx(odd.snapshot().actors[0].size, 0.55 * 1.25 / 1.5), "the bigger one is shown at 1.25 and the smaller keeps the ratio")
	var big_wins := 0; var small_wins := 0
	for seed_value in range(40, 52):
		var left = tiny.duplicate(true) if seed_value % 2 == 0 else huge.duplicate(true)
		var right = huge.duplicate(true) if seed_value % 2 == 0 else tiny.duplicate(true)
		var won = play(left, right, seed_value).result.winner
		if won == "": continue
		if (won == left.id) == (left.size > 1.0): big_wins += 1
		else: small_wins += 1
	check(big_wins > small_wins, "with equal stats the bigger insect wins more often (%d:%d)" % [big_wins, small_wins])
	# 远古虫（用户 2026-11-02）：血脉压制——远古虫让非远古对手攻击、速度 ×0.95；「不死」一场一次留 1 点血。
	var elder = bug("e", tank(), [], "brawler"); elder.passive = "ancient_power"
	var modern = bug("p", tank(), [], "brawler")
	var press = Arena.new(); press.configure(elder.duplicate(true), modern.duplicate(true), options(), 5)
	var weak = press._effective(press._actors[1]); var strong = press._effective(press._actors[0])
	check(is_equal_approx(weak.stats["攻击"], tank()["攻击"] * 0.95) and is_equal_approx(strong.stats["攻击"], tank()["攻击"] * 1.08), "bloodline pressure lowers a modern rival's attack")
	var elders = Arena.new(); elders.configure(elder.duplicate(true), bug("e2", tank(), [], "brawler").merged({"passive": "ancient_power"}, true), options(), 5)
	check(is_equal_approx(elders._effective(elders._actors[1]).stats["攻击"], tank()["攻击"] * 1.08), "ancients do not press each other")
	var L = load("res://runtime/game_insect_life.gd")
	var stand = bug("s", quick(), L.battle_skills(["不死"]), "scrapper")
	var stood_up := false
	for seed_value in range(60, 70):
		var r = play(stand.duplicate(true), bug("k", tank(), [], "brawler"), seed_value)
		for e in r.events:
			if e.get("last_stand", false): stood_up = true
	check(stood_up, "the undying cockroach survives one killing blow")
	var trilobite = L.Catalog.species_id("三叶虫")
	check("卷甲" in L.skills_for(trilobite, 1) and L.skills_for(trilobite, 10).size() <= 4 and "卷甲" in L.skills_for(trilobite, 10), "an ancient knows its own skill from level 1 and keeps it")
	check(L.exclusive_skill("卷甲") and not L.exclusive_skill("硬化"), "ancient skills are marked exclusive (fusion cannot take them)")
	families()
	skill_tables()
	print("BATTLE_TACTICS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
