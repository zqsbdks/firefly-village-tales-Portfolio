extends SceneTree
const Arena = preload("res://core/battle_arena.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
func actor(id: String) -> Dictionary:
	return {"id": id, "element": "甲", "stats": {"血量": 100.0, "攻击": 30.0, "防御": 20.0, "速度": 10.0, "敏捷": 20.0, "耐久": 30.0}, "affection": 0, "passive": "none", "skills": []}
func options() -> Dictionary:
	return {"radius": 10.0, "melee_range": 1.0, "move_scale": 0.1, "turn_scale": 0.1, "left_position": [-0.4,0.0], "right_position": [0.4,0.0], "left_heading": 0.0, "right_heading": PI}
func make(left: Dictionary = actor("a"), right: Dictionary = actor("b"), o: Dictionary = options()) -> RefCounted:
	var a = Arena.new()
	check(a.configure(left,right,o,42).ok, "fixture configure")
	return a
func _init() -> void:
	var a = Arena.new()
	check(not a.advance(1).ok, "unconfigured")
	check(not a.configure(actor("draw"), actor("b"), options()).ok and not a.snapshot().configured, "draw result sentinel reserved atomically")
	var invalid = actor("a")
	invalid.stats["攻击"] = NAN
	check(not a.configure(invalid,actor("b"),options()).ok, "reject nan stat")
	check(a.snapshot().actors.is_empty(), "invalid configure atomic")
	invalid = actor("a"); invalid.skills = [7]
	check(not a.configure(invalid,actor("b"),options()).ok, "reject bad nested skill")
	invalid = actor("a"); invalid.skills = [{"id":"basic","kind":"magic","element":"甲","power":999}]
	check(not a.configure(invalid,actor("b"),options()).ok, "reserved basic id")
	invalid = actor("a"); invalid.skills = [{"id":"poison","kind":"poison","element":"毒","power":10}]
	check(not a.configure(invalid,actor("b"),options()).ok, "missing status parameters explicit")
	var bad_o = options(); bad_o.left_position = [99,99]
	check(not a.configure(actor("a"),actor("b"),bad_o).ok, "outside arena reject")
	check(a.configure(JSON.parse_string(JSON.stringify(actor("a"))), actor("b"), JSON.parse_string(JSON.stringify(options())), 42).ok, "JSON input accepted")
	check(not a.configure(actor("a"),actor("b"),options()).ok, "single use")
	var before = a.snapshot()
	check(not a.advance(NAN).ok and a.snapshot()==before, "bad delta atomic")
	check(not a.advance(-1).ok and a.snapshot()==before, "negative delta atomic")
	var out = a.advance(.01)
	check(out.events.size()==2, "simultaneous front melee attacks")
	check(a.snapshot().actors[0].hp < 100 and a.snapshot().actors[1].hp < 100, "both damage")
	var copy = a.snapshot(); copy.actors[0].hp=0
	check(a.snapshot().actors[0].hp>0, "snapshot isolation")
	var away = options(); away.left_heading = PI; away.right_heading = 0.0
	a = make(actor("a"),actor("b"),away)
	check(a.advance(.01).events.is_empty(), "facing gate")
	check(absf(angle_difference(PI,a.snapshot().actors[0].heading))<=.01001, "turn capped by speed")
	var far = options(); far.left_position=[-9,0]; far.right_position=[9,0]
	a=make(actor("a"),actor("b"),far)
	check(a.advance(.01).events.is_empty(), "range gate")
	var skill = {"id":"hit","kind":"physical","element":"neutral","power":30.0}
	var base = Arena.damage(actor("a"),actor("b"),skill,false,false)
	check(is_equal_approx(base,6.4), "physical formula")
	skill.kind="magic"
	check(is_equal_approx(Arena.damage(actor("a"),actor("b"),skill,false,false),6.4), "magic formula uses attack and defense")
	skill.kind="physical"
	check(is_equal_approx(Arena.damage(actor("a"),actor("b"),skill,true,false),base*1.3), "back multiplier")
	var ambush = actor("a"); ambush.passive="ambush"
	check(is_equal_approx(Arena.damage(ambush,actor("b"),skill,true,false),base*1.3), "ambush no longer doubles the back bonus (用户 2026-11-09 改定：伏击改为第一击必定算背击)")
	check(is_equal_approx(Arena.damage(actor("a"),actor("b"),skill,false,true),base*1.5), "crit multiplier")
	check(Arena.element_multiplier("甲","刃")==1.5 and Arena.element_multiplier("刃","甲")==.67, "element ring")
	check(Arena.interval(0)==2.4 and Arena.interval(100000)==.35, "agility bounds")
	var hungry=actor("a"); hungry.stats["耐久"]=0; hungry.skills=[{"id":"costly","kind":"magic","element":"甲","power":1000}]
	a=make(hungry,actor("b"))
	out=a.advance(.01)
	check(out.events[0].skill=="basic", "insufficient energy falls back")
	check(a.snapshot().actors[0].energy<=20.0, "energy cap")
	hungry.skills=[{"id":"spell","kind":"magic","element":"甲","power":50}]
	a=make(hungry,actor("b"));out=a.advance(.01)
	check(out.events[0].skill=="spell", "affordable skill")
	check(is_equal_approx(a.snapshot().actors[0].energy,5.0), "energy cost")
	var small=actor("a");small.stats["血量"]=1
	var small_b=actor("b");small_b.stats["血量"]=1
	a=make(small,small_b)
	out=a.advance(.01)
	check(out.result.reason=="knockout" and out.result.winner=="draw", "simultaneous knockout draw")
	check(not a.take_result().is_empty() and a.take_result().is_empty(), "claim once")
	check(a.advance(30).events.is_empty(), "terminal no repeated hits")
	var still=actor("a");still.stats["速度"]=0
	var still_b=actor("b");still_b.stats["速度"]=0
	a=make(still,still_b,far)
	out=a.advance(60)
	check(out.result.reason=="timeout" and out.result.winner=="draw", "60 seconds tied ratios")
	check(out.result.seconds==60.0, "timeout exact tick")
	var one=make();var split=make()
	one.advance(60)
	for n in range(6000): split.advance(.01)
	check(one.snapshot().actors==split.snapshot().actors and one.snapshot().result==split.snapshot().result, "fixed step deterministic")
	a=make();check(a.concede(0).ok and a.take_result().winner=="b", "concede")
	check(not a.concede(1).ok, "concede terminal protected")
	var speed=actor("a");speed.stats["速度"]=100
	a=make(speed,actor("b"));a.advance(30)
	for b in a.snapshot().actors:
		check(Vector2(b.position[0],b.position[1]).length()<=10.00001,"circle bound")
		check(b.energy>=0 and b.energy<=20+b.stats["耐久"]*.8,"energy bounds over fight")
	# Status skills: explicit collision policy, continuous poison and net healing.
	var poisoner=actor("a");poisoner.stats["耐久"]=0;poisoner.stats["敏捷"]=0;poisoner.stats["速度"]=0
	poisoner.skills=[{"id":"venom","kind":"poison","duration":1.0,"policy":"refresh"}]
	var victim=actor("b");victim.stats["速度"]=0
	a=make(poisoner,victim)
	out=a.advance(.01)
	check(out.events[0].kind=="poison" and is_equal_approx(a.snapshot().actors[0].energy,2),"poison costs18")
	check(a.snapshot().actors[1].effects.has("poison"),"poison applied next step")
	check(a.snapshot().actors[1].hp==100,"no pre-application dot")
	a.advance(.99)
	check(a.snapshot().actors[1].effects.has("poison"),"poison before expiry")
	a.advance(.01)
	check(not a.snapshot().actors[1].effects.has("poison"),"poison exact expiry")
	check(is_equal_approx(a.snapshot().actors[1].hp,100.0-100.0/24.0),"poison maxhp24 per second")
	var modifier=actor("a");modifier.stats["敏捷"]=100000;modifier.stats["耐久"]=100;modifier.stats["速度"]=0
	modifier.skills=[{"id":"weak1","kind":"debuff","attribute":"攻击","multiplier":.8,"policy":"refresh"},{"id":"weak2","kind":"debuff","attribute":"攻击","multiplier":.5,"policy":"refresh"}]
	a=make(modifier,victim);a.advance(.36)
	check(a.snapshot().actors[1].effects.size()==1,"same attribute never stacks")
	check(is_equal_approx(a.snapshot().actors[1].effects["攻击"].multiplier,.8),"refresh preserves existing strength")
	check(a.snapshot().actors[1].effects["攻击"].remaining<=8,"refresh capped at8")
	modifier.skills[1].policy="replace"
	a=make(modifier,victim);a.advance(.36)
	check(is_equal_approx(a.snapshot().actors[1].effects["攻击"].multiplier,.5),"replace changes strength")
	var buffer=actor("a");buffer.stats["速度"]=0;buffer.skills=[{"id":"boost","kind":"buff","attribute":"攻击","multiplier":2.0,"policy":"replace"}]
	a=make(buffer,victim);out=a.advance(.01)
	check(out.events[0].target==0 and out.events[0].kind=="buff","buff targets self")
	check(is_equal_approx(a.snapshot().actors[0].energy,32),"buff costs12")
	check(is_equal_approx(a._effective(a._actors[0]).stats["攻击"],60),"modifier changes effective stat")
	# White-box isolate expiration from autonomous recasting and attacks.
	a._actors[0].skills=[];a._actors[0].cooldown=100;a._actors[1].cooldown=100
	a.advance(7.99)
	check(a.snapshot().actors[0].effects.has("攻击"),"buff active before8")
	a.advance(.01)
	check(not a.snapshot().actors[0].effects.has("攻击"),"buff removed after8")
	check(a._effective(a._actors[0]).stats["攻击"]==30,"expired stat restored")
	var healer=actor("a");healer.stats["血量"]=10;healer.skills=[{"id":"heal","kind":"heal","amount":20.0}]
	var hitter=actor("b");hitter.stats["攻击"]=100
	var opt=options()
	a=Arena.new();check(not a.configure(healer,hitter,opt).ok,"heal requires explicit net resolution")
	opt.healing_resolution="net"
	a=make(healer,hitter,opt);out=a.advance(.01)
	check(a.snapshot().actors[0].hp>0 and out.result.is_empty(),"same step heal can avert fatal damage under net policy")
	check(a.snapshot().actors[0].hp<=10,"healing cannot exceed maxhp")
	check(is_equal_approx(a.snapshot().actors[0].energy,19),"heal costs25")
	var bignoise=buffer.duplicate(true);bignoise.skills[0].multiplier=INF
	a=Arena.new();check(not a.configure(bignoise,victim,options()).ok,"reject nonfinite effect")
	bignoise=buffer.duplicate(true);bignoise.skills[0].attribute="血量"
	check(not a.configure(bignoise,victim,options()).ok,"reject undefined maxhp modifier")
	bignoise=poisoner.duplicate(true);bignoise.skills[0].erase("policy")
	check(not a.configure(bignoise,victim,options()).ok,"reject unspecified stack policy")
	one=make(poisoner,victim);split=make(poisoner,victim)
	one.advance(20)
	for n in range(2000):split.advance(.01)
	check(one.snapshot().actors==split.snapshot().actors and one.snapshot().result==split.snapshot().result,"status fast-forward deterministic")
	a=make(poisoner,victim);a.advance(.01);before=a.snapshot();a.advance(0)
	check(a.snapshot()==before,"pause freezes effects")
	check(a.cancel().ok and a.take_result().reason=="cancelled","cancel status battle")
	check(a.take_result().is_empty() and not a.cancel().ok,"cancel result once")
	check(a.advance(10).events.is_empty(),"cancel no later effects")
	print("BATTLE_ARENA checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
