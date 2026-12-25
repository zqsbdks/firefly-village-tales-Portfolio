extends "res://tools/qa/fusion5/balance.gd"

const Tactics = preload("res://core/battle_tactics.gd")
var checks := 0
var failures := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ",label)

func _initialize() -> void:
	var engine := Life.fusion_engine()
	var ground := [20,48,55,59,62,63,69,76,77,79,80,81,82,83,84,85,86,87,88,89,90,91,92,94,95,97,98,99,100]
	for id in engine.atlas:
		var n := int(str(id).right(3))
		check(engine.native_flight(id) == ("none" if n in ground else "full"),"原生审阅表 "+id)
		var bug := Life.generated("flight_test",id,id)
		check(bug.flight_tier==engine.native_flight(id),"新原生虫持久化飞行档 "+id)
	var rival: Dictionary = game._rival_actor("insect_v3_026",LEVEL,"flight_test","native").actor
	check(is_equal_approx(Tactics.passive_arg(rival,"p"),0.3) and is_equal_approx(Tactics.passive_arg(rival,"t"),0.6),"豉甲种差")
	for item in [[8,"036","017","full"],[4,"088","001","weak"],[8,"088","036","none"]]:
		var sample := specimen("insect_v3_"+item[1],"insect_v3_"+item[2],item[0])
		check(not sample.is_empty(),"实际亲本和融合")
		if sample.is_empty(): continue
		var plan: Dictionary = sample.plan
		var tier: String = item[3]
		check(plan.flight_tier==tier and sample.actor.flight_tier==tier,"收据与出场档位 "+tier)
		var wrong := plan.duplicate(true)
		wrong.flight_tier = "weak" if tier=="full" else "full"
		check(engine.restore(wrong).get("error")=="inconsistent_flight_tier","篡改档位被拒")
		var old := plan.duplicate(true)
		old.erase("flight_tier")
		check(engine.restore(old).plan == old and Life.flight_tier({"fusion_plan":old})==tier,"第四轮旧收据")
		check(fight(sample.actor,rival,808) in ["fusion","practice_rival","draw"] and
			fight(rival,sample.actor,808) in ["fusion","practice_rival","draw"],"同级实战换边 "+tier)
		var actor: Dictionary = sample.actor.duplicate(true)
		actor.passive="flight"
		actor.passive_p=0.35
		actor.passive_t=0.8
		actor.skills=Life.battle_skills(["点水回旋","撞击"])
		var arena := Arena.new()
		var options := Session.Config.battle_options()
		check(arena.configure(actor,rival,options,1).ok,"正式竞技场")
		var me: Dictionary = arena._actors[0]
		var move: Dictionary = actor.skills[0]
		check(me.skills.size()==(1 if tier=="none" else 2),"落地封飞行招，地面招仍可用")
		if tier!="none":
			check(is_equal_approx(Tactics.cost(me.skills[0])/Tactics.cost(move),1.35 if tier=="weak" else 1.0),"飞行招精力")
		var expected := 0.35 if tier=="full" else (0.175 if tier=="weak" else 0.0)
		check(is_equal_approx(Tactics.escape_chance(me,true,false,false),expected),"贴身受击")
		check(is_equal_approx(Tactics.escape_chance(me,false,true,false),expected),"受夹")
		me.ai.held=0.8
		me.ai.held_move="silk"
		me.ai.bind=true
		check(Tactics.escape_chance(me,true,true,false)==0.0,"丝缠优先")
		me.ai.bind=false
		if tier!="none":
			Tactics.take_off(me,arena._actors[1],options)
			check(is_equal_approx(me.ai.airborne,0.6 if tier=="weak" else 0.8) and me.ai.flight_cd==(8 if tier=="weak" else 5),"腾空时长与冷却")
			check(Tactics.escape_chance(me,true,true,false)==0.0 and me.ai.held==0.0,"脱夹及冷却门控")
	print("fusion_flight checks=",checks," failures=",failures)
	quit(1 if failures else 0)
