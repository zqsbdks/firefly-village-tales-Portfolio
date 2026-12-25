extends "res://tests/clear_farm/test_clear_farm_insect_roster.gd"
## 伤势带出斗虫（用户 2026-11-01）：训练师、大会对局断掉的部位存进存档，上场时带着并折损属性；
## 练习赛不伤虫；每夜自个儿长好一处伤（先颚、再翅、后足）；再生液一用全好；读档后伤势还在。

func adult(s) -> String:
	for attempt in 8:
		for point in s.view().capture_points:
			if not point.available: continue
			goto(s,point.area,Map.capture_spot(point.id))
			var got=s.command("capture",{"point_id":point.id})
			if got.get("ok",false) and got.result.has("insect_id") and s._snapshot().insects.bugs[got.result.insect_id].adult: return got.result.insect_id
		home(s); run(s,"sleep")
	return ""

## 经存档改一只虫的伤势再读回（与融合测试改等级同法）。
func wound(s, id: String, hurt: Dictionary):
	var file=temp_root+"/wound.json"
	s.save_game(file)
	var doc=JSON.parse_string(FileAccess.get_file_as_string(file)); var root=JSON.parse_string(doc.payload)
	root.state.domains.game.insects.bugs[id]["injuries"]=hurt
	doc.payload=JSON.stringify(root); doc.checksum=doc.payload.sha256_text()
	var out=FileAccess.open(file,FileAccess.WRITE); out.store_string(JSON.stringify(doc)); out.close()
	var again=Session.new(); again.configure_map("clear_farm")
	var loaded_result=again.load_game(file)
	check(loaded_result.ok,"a save with injuries loads "+str(loaded_result.get("error","")))
	return again

func test_domain() -> void:
	var D=load("res://core/insect_domain.gd")
	check(D.valid_injuries({"legs":["L1"],"wings":[],"jaws":["R"]}),"injuries are well-formed")
	check(not D.valid_injuries({"legs":[],"wings":[],"jaws":[]}),"an empty record is not kept")
	check(not D.valid_injuries({"legs":["X1"],"wings":[],"jaws":[]}) and not D.valid_injuries({"legs":["L1","L1"],"wings":[],"jaws":[]}),"bad or doubled parts are rejected")
	var b={"injuries":{"legs":["L0","R1"],"wings":["L"],"jaws":["R"]}}
	D._regrow(b); check(b.injuries.jaws.is_empty() and b.injuries.wings.size()==1,"the jaw grows back first")
	D._regrow(b); check(b.injuries.wings.is_empty() and b.injuries.legs.size()==2,"then the wing")
	D._regrow(b); D._regrow(b); check(not b.has("injuries"),"healed insects drop the record")

func test_injuries() -> void:
	var s=new_session()
	var bug=adult(s)
	check(bug!="","caught an adult insect")
	if bug=="": return
	var healthy=s.view().insects.filter(func(x): return x.id==bug)[0].stats
	s=wound(s,bug,{"legs":["L0","R1"],"wings":[],"jaws":[]})
	check(s.view().insects.filter(func(x): return x.id==bug)[0].get("injuries",{}).get("legs",[]).size()==2,"the box view shows the injuries")
	# 上场带伤：练习赛开打时核心里的虫带着伤，速度、攻击折损；练习赛结束伤势不变。
	var started=s.command("battle_start",{"insect_id":bug})
	check(started.get("ok",false),"an injured insect can still fight")
	var fighter=s.battle_arena.snapshot().actors[0]
	check(fighter.get("injuries",{}).get("legs",[])==["L0","R1"],"it enters the arena with its injuries")
	var eff=s.battle_arena._effective(s.battle_arena._actors[0])
	check(eff.stats["速度"]<float(healthy["速度"]),"lost legs slow it in battle")
	while s.battle_arena.snapshot().result.is_empty(): s.battle_arena.advance(0.5)
	run(s,"battle_finish",{"session_id":started.session_id})
	check(s._snapshot().insects.bugs[bug].injuries.legs.size()==2,"practice leaves the injuries as they were")
	# 训练师对局：结束时虫身上的伤存回去。
	at_site(s,"ahu_insect_shop")
	var trial=s.command("battle_start",{"insect_id":bug,"trainer_id":"amin"})
	check(trial.get("ok",false),"a trainer battle starts")
	var kept := {}
	if trial.get("ok",false):
		# 按这只虫的体型造一份伤（没翅的不断翅、没颚的不断颚）。
		var body=s.battle_arena.snapshot().actors[0].body
		var hurt_in={"legs":["L0","R1"],"wings":["R"] if body.wings else [],"jaws":["L"] if body.jaws else []}
		s.battle_arena._actors[0].injuries=hurt_in
		while s.battle_arena.snapshot().result.is_empty(): s.battle_arena.advance(0.5)
		var done=s.command("battle_finish",{"session_id":trial.session_id})
		check(done.get("ok",false),"the trainer battle settles")
		kept=s._snapshot().insects.bugs.get(bug,{}).get("injuries",{}).duplicate(true)
		check(hurt_in.legs.all(func(k): return k in kept.get("legs",[])) and hurt_in.wings.all(func(k): return k in kept.get("wings",[])),"a trainer battle keeps what was torn off")
	# 每夜自个儿长好一处伤（先颚、再翅、后足）。
	var expected={"injuries":kept.duplicate(true)}
	load("res://core/insect_domain.gd")._regrow(expected)
	home(s); run(s,"sleep")
	var after=s._snapshot().insects.bugs[bug].get("injuries",{})
	check(after==expected.get("injuries",{}),"one part grows back overnight")
	# 读档后伤势还在。
	var file=temp_root+"/injured.json"
	check(s.save_game(file).ok,"save with injuries")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(file).ok and loaded._snapshot().insects.bugs[bug].get("injuries",{})==after,"injuries survive a reload")
	# 再生液（用户 2026-11-01 改为加快恢复）：没有时用不了；用了不立刻好，接下来每晚长回两处。
	s=wound(s,bug,{"legs":["L0","R0","L1"],"wings":[],"jaws":[]})
	reject(s,"insect_regen",{"insect_id":bug},"no regeneration fluid yet")
	ingredients(s,{"insect_jelly":1,Config.item_id_by_name("蜂蜜"):1},0)
	home(s); run(s,"craft",{"recipe_id":"regen_fluid"})
	check(s._quantity("regen_fluid")==1,"regeneration fluid is crafted at home")
	run(s,"insect_regen",{"insect_id":bug})
	var treated=s._snapshot().insects.bugs[bug]
	check(treated.get("injuries",{}).get("legs",[]).size()==3 and int(treated.get("regen",0))==3 and s._quantity("regen_fluid")==0,"the fluid heals nothing at once but starts three nights of faster regrowth")
	home(s); run(s,"sleep")
	treated=s._snapshot().insects.bugs[bug]
	check(treated.get("injuries",{}).get("legs",[]).size()==1 and int(treated.get("regen",0))==2,"two parts grow back that night")
	home(s); run(s,"sleep")
	check(not s._snapshot().insects.bugs[bug].has("injuries") and not s._snapshot().insects.bugs[bug].has("regen"),"healed early, the effect ends")
	reject(s,"insect_regen",{"insect_id":bug},"a healthy insect needs no fluid")
	# 长期多部位恢复验收：同时断 1 颚 + 1 翅 + 3 足（共 5 处），5 晚逐晚按先颚、再翅、后足自然长回；1 瓶再生液 3 晚内全部痊愈。
	s=wound(s,bug,{"legs":["L0","R0","L1"],"wings":["L"],"jaws":["R"]})
	var expected_order=[[0,1,3],[0,0,3],[0,0,2],[0,0,1],[0,0,0]]
	for night in 5:
		home(s); run(s,"sleep")
		var cur=s._snapshot().insects.bugs[bug].get("injuries",{})
		var counts=[cur.get("jaws",[]).size(),cur.get("wings",[]).size(),cur.get("legs",[]).size()]
		check(counts==expected_order[night],"long-term natural recovery night %d matches jaw->wing->leg order" % (night+1))
	check(not s._snapshot().insects.bugs[bug].has("injuries"),"5-part injury fully heals in 5 nights")
	s=wound(s,bug,{"legs":["L0","R0","L1"],"wings":["L"],"jaws":["R"]})
	ingredients(s,{"insect_jelly":1,Config.item_id_by_name("蜂蜜"):1},0)
	home(s); run(s,"craft",{"recipe_id":"regen_fluid"})
	run(s,"insect_regen",{"insect_id":bug})
	for _n in 3:
		home(s); run(s,"sleep")
	check(not s._snapshot().insects.bugs[bug].has("injuries") and not s._snapshot().insects.bugs[bug].has("regen"),"one regen_fluid heals a 5-part injury within 3 nights")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_domain()
	test_injuries()
	print("Clear farm injuries: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
