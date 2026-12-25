extends SceneTree
const Arena = preload("res://core/battle_arena.gd")
const Adapter = preload("res://runtime/battle_passive_adapter.gd")
const Catalog = preload("res://runtime/insect_ecology_catalog.gd")
const Life = preload("res://runtime/game_insect_life.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
func actor(id: String) -> Dictionary:
	return {"id":id,"element":"甲","stats":{"血量":100.0,"攻击":30.0,"防御":20.0,"速度":0.0,"敏捷":20.0,"耐久":30.0},"affection":0,"passive":"hard_shell","skills":[]}
func options() -> Dictionary:
	return {"radius":10.0,"melee_range":1.0,"move_scale":0.1,"turn_scale":0.1,"left_position":[-0.4,0.0],"right_position":[0.4,0.0],"left_heading":0.0,"right_heading":PI}
func make(left: Dictionary, right: Dictionary, opts: Dictionary = options()):
	var arena = Arena.new()
	check(arena.configure(left,right,opts,42).ok,"configure")
	return arena
func replay(delta: float) -> Dictionary:
	var arena = make(actor("a"),actor("b"))
	var events := []
	while arena.snapshot().result.is_empty():
		events.append_array(arena.advance(delta).events)
	return {"actors":arena.snapshot().actors,"result":arena.snapshot().result,"events":events}
func _init() -> void:
	# 2026-11-10 习性被动（用户 2026-11-09 改定）对到新虫表：每种虫都有生效的被动，按 Adapter.TABLE。
	for name in ["瓢虫","凤蝶","蚂蚁","螳螂","锹形虫"]:
		var id=Catalog.species_id(name)
		var capability = Adapter.resolve(id)
		check(capability.passive == Adapter.TABLE[name].kind,"capability passive: "+name)
		check(capability.passive_effect_implemented,"implemented flag: "+name)
		check(capability.passive_source_name == Life.metadata(id).passive_source_name,"source label preserved")
	for invalid in ["瓢虫","hard_shell","","content:insect:fake"]:
		check(not Adapter.resolve(invalid).passive_effect_implemented,"display/spoof/unknown fail closed")
	var cap = Adapter.resolve(Catalog.species_id("瓢虫"))
	cap.passive="none"
	check(Adapter.resolve(Catalog.species_id("瓢虫")).passive=="hard_shell","adapter fresh result")
	var left=actor("a"); var right=actor("b")
	var naked=right.duplicate(true); naked.passive="none"
	for kind in ["physical","magic"]:
		for back in [false,true]:
			for critical in [false,true]:
				var skill={"id":"hit","kind":kind,"element":"甲","power":40.0}
				var base=Arena.damage(left,naked,skill,back,critical)
				check(Arena.damage(left,right,skill,back,critical)==(base*.85 if kind=="physical" else base),"exact damage products "+kind)
	for kind in ["physical","magic"]:
		left=actor("a"); left.skills=[{"id":"skill","kind":kind,"element":"neutral","power":40.0}]
		var arena=make(left,right); var event=arena.advance(.01).events[0]
		check(event.skill=="skill","uses actual skill")
		check(event.has("mitigation") == (kind=="physical"),"physical only metadata")
		if kind=="physical":
			check(event.damage==event.mitigation.damage_before*.85,"skill exact .85")
			check(event.mitigation.prevented_damage==event.mitigation.damage_before-event.damage,"unrounded delta")
	left=actor("a"); left.stats["攻击"]=0
	var arena=make(left,right); var event=arena.advance(.01).events[0]
	check(event.skill=="basic" and event.damage==.85,"basic zero attack .85 no clamp")
	check(event.mitigation.damage_before==1.0,"+1 is reduced too")
	check(event.mitigation.passive=="hard_shell" and event.mitigation.multiplier==.85,"named mitigation")
	var saved=arena.snapshot(); var events=arena.advance(0).events
	check(events.is_empty() and arena.snapshot()==saved,"pause no events or state changes")
	event.mitigation.damage_before=9999
	saved.actors[1].passive="none"; saved.actors[1].stats["防御"]=1
	check(arena.snapshot().actors[1].passive=="hard_shell" and arena.snapshot().actors[1].stats["防御"]==20.0,"defensive snapshot")
	left=actor("a"); right=actor("b"); right.stats["血量"]=1.0
	var input=left.duplicate(true); arena=make(left,right)
	left.stats["攻击"]=9999
	var out=arena.advance(.01)
	check(out.events[0].damage>1.0 and arena.snapshot().actors[1].hp==0,"computed damage not actual HP loss")
	check(arena.snapshot().actors[0].stats==input.stats,"input detached")
	check(out.result.size()==4 and out.result.has("reason") and out.result.has("winner") and out.result.has("seconds") and out.result.has("remaining_ratios"),"unchanged strict result schema")
	check(arena.advance(60).events.is_empty(),"terminal no duplicate events")
	check(not arena.take_result().is_empty() and arena.take_result().is_empty(),"terminal result once")
	var normal=replay(.1); var split=replay(.01); var skip=replay(60.0)
	check(normal==split and split==skip,"normal split skip exact actors result events and mitigation totals")
	var saw_critical=false
	for hit in skip.events:
		saw_critical = saw_critical or hit.critical
	check(saw_critical,"replay includes critical")
	var back_options=options(); back_options.right_heading=0.0
	arena=make(actor("a"),actor("b"),back_options)
	event=arena.advance(.01).events[0]
	check(event.back and event.has("mitigation"),"back and reduction coexist")
	arena=make(actor("a"),actor("b"))
	check(arena.snapshot().ticks==0 and arena.snapshot().result.is_empty(),"fresh fight no inherited transient state")
	arena.advance(.01); arena.cancel()
	check(arena.advance(60).events.is_empty(),"cancel no later events")
	print("BATTLE_MITIGATION checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
