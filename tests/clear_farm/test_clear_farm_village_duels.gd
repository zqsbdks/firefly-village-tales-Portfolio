extends "res://tests/clear_farm/test_clear_farm_insect_bag.gd"
## 村民斗虫（用户 2026-11-01）：每位村民每周一次；出场条件每周换（种类、体型、数量抽一到三项）；只能派虫包里合条件的虫；
## 难度档 1～10 固定＝村民的虫的培养程度（个体值、喂养、技能、被动），再按玩家的强度用隐藏系数微调；
## 等级跟着玩家合条件的虫走，惊蛰宫每修好一处下限高 1 级；赢了有奖金与好感；读档后记录还在。

func meet(s, id: String) -> bool:
	for c in s.view().characters:
		if c.id==id:
			var target=Vector2(c.position[0],c.position[1])
			goto(s,str(c.area),target)
			# 村民可能站在不能走的地方（2026-11-12 起傍晚有人泡在汤里）：站到旁边够得着的可走点说话。
			if s.player_position.distance_to(target)>1.0:
				for radius in [12.0,24.0,36.0]:
					for k in 16:
						var near=target+Vector2.from_angle(k*TAU/16)*radius
						goto(s,str(c.area),near)
						if s.player_position.distance_to(near)<1.0: return bool(c.available)
			return bool(c.available)
	return false

## 经存档把一只虫改到指定等级再读回（与融合测试同法）。
func raise(s, id: String, level: int):
	var file=temp_root+"/raise.json"
	s.save_game(file)
	var doc=JSON.parse_string(FileAccess.get_file_as_string(file)); var root=JSON.parse_string(doc.payload)
	var bug=root.state.domains.game.insects.bugs[id]
	bug["xp"]=s.Insects.xp_for_level(level); bug.level=level
	doc.payload=JSON.stringify(root); doc.checksum=doc.payload.sha256_text()
	var out=FileAccess.open(file,FileAccess.WRITE); out.store_string(JSON.stringify(doc)); out.close()
	var again=Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok,"a raised insect loads")
	return again

func test_rules_and_tiers() -> void:
	var s=new_session()
	# 2026-11-07 起对手是名册上的 56 人（档位暂定）：村长藤野宗平 3 档、久世小澄 7 档、久世守一 9 档。
	check(s.duel_status("npc.fujino_sohei").tier==3 and s.duel_status("npc.kuze_kozumi").tier==7 and s.duel_status("npc.kuze_moriichi").tier==9,"each villager has a fixed difficulty tier")
	check(s.duel_status("npc.kuze_moriichi").tier_name=="比较难" and s.duel_status("npc.fujino_sohei").tier_name=="比较容易","tiers have plain names")
	# 条件每周换，且村民总能凑出合条件的虫。
	var texts={}
	for week in 10:
		var rule=s._duel_rule("npc.fujino_sohei",week)
		texts[s._duel_rule_text(rule)]=true
		check(int(rule.count)>=1 and int(rule.count)<=3 and s._duel_pool(rule).size()>=int(rule.count),"week %d rule can be met by the villager" % week)
	check(texts.size()>=4,"the mayor's condition changes from week to week")
	check(s._duel_rule("npc.fujino_sohei",3)==s._duel_rule("npc.fujino_sohei",3),"a week's condition is fixed")
	# 培养程度：高档个体值、喂养、技能、被动都更好；融合虫取两种里高的。
	var ant=s.InsectLife.Catalog.species_id("蚂蚁"); var beetle=s.InsectLife.Catalog.species_id("独角仙")
	var low=s._duel_actor([beetle,5],1,"t|low"); var high=s._duel_actor([beetle,5],10,"t|high")
	# 2026-11-10 喂养上限 7 点后重标系数，10 档 1.27、1 档 0.90（约 1.41 倍），原来按 1.5 倍检查。
	check(s._duel_budget(high.actor.stats)>s._duel_budget(low.actor.stats)*1.3,"a tier-10 insect is far stronger than a tier-1 one")
	check(high.actor.skills.size()>=low.actor.skills.size() and high.actor.passive!="none","top tiers know more skills and carry a good passive")
	var fused=s._duel_actor([ant,5,beetle],5,"t|fused")
	check(fused.partner==beetle and fused.actor.size==0.55,"a fused rival takes its size from its main body")
	# 隐藏系数：属性总量＝同种同级、没培养过的野虫 × 档位系数；同一档不随玩家的虫变。
	var plain=s._duel_budget(s._duel_actor([beetle,5],5,"t|mid",1.0).actor.stats)
	check(absf(s._duel_budget(s._duel_actor([beetle,5],5,"t|mid").actor.stats)-plain*float(s.Config.DUEL_TIER_FACTORS[5]))<plain*0.02,"a tier sets the rival's strength against an unraised wild insect")
	check(s._duel_budget(s._duel_actor([beetle,5],5,"t|other").actor.stats)>plain*0.95,"another roll of the same tier is just as strong")

func test_duels() -> void:
	var s=new_session()
	var bug=adult(s)
	check(bug!="","caught an adult insect")
	if bug=="": return
	# 等级跟着玩家的虫（剧情还没推进时下限 1 级）。
	s=raise(s,bug,8)
	check(s._duel_team(s._domains(s._snapshot()),"npc.fujino_sohei",{"count":1})[0][1]==8,"rivals follow the player's insect level")
	s=raise(s,bug,2)
	check(s._duel_team(s._domains(s._snapshot()),"npc.fujino_sohei",{"count":1})[0][1]==2,"in both directions")
	# 找一位本周条件合得上的村民（合不上就过一周）。
	var npc=""
	for week in 12:
		for id in ["npc.fujino_sohei","npc.kuze_kozumi","npc.kuze_moriichi"]:
			if npc=="" and bug in s.duel_status(id).eligible: npc=id
		if npc!="": break
		for i in 7:
			home(s); run(s,"sleep")
	check(npc!="","some villager's weekly condition fits a wild insect")
	if npc=="": return
	var st=s.duel_status(npc)
	check(not bug in st.blocked and st.team.size()==int(st.count) and int(st.prize)>0,"the panel lists rivals, the condition and the prize")
	check(int(st.spec.count)==int(st.count) and st.blocked.all(func(id): return not st.why.get(id,[]).is_empty()),"the panel gets the raw condition and why each blocked insect misses it")
	reject(s,"battle_start",{"insect_id":bug,"npc_id":npc},"a duel needs the villager nearby")
	check(not s.unlock_status().village_duels.open,"village duels wait for the stair path repair")
	Session.unlock_all=true
	while int(s.view().minute)<600: s.advance_time(10.0,false)  # 2026-11-22 新稿日程不少村民 6:30 以后才起床
	check(meet(s,npc),"the villager is around")
	reject(s,"battle_start",{"insect_id":bug,"npc_id":npc,"trainer_id":"amin"},"a duel is not a trainer battle")
	run(s,"insect_bag",{"insect_id":bug,"put":false})
	reject(s,"battle_start",{"insect_id":bug,"npc_id":npc},"only insects in the bag can duel")
	run(s,"insect_bag",{"insect_id":bug,"put":true})
	# 打到这一轮结束（赢一场就接着打下一只，输了没有别的虫可换就结束）。
	var money=int(s.view().money); var outcome={}
	for round in 4:
		var started=s.command("battle_start",{"insect_id":bug,"npc_id":npc})
		if not started.get("ok",false): break
		check(started.result.get("duel",{}).get("team_size",0)==int(st.count),"the duel announces its rounds")
		while s.battle_arena.snapshot().result.is_empty(): s.battle_arena.advance(0.5)
		outcome=s.command("battle_finish",{"session_id":started.session_id}).get("result",{}).get("duel",{})
		if not outcome.get("won_round",false): break
	check(not outcome.is_empty() and not s._snapshot().has("duel_run"),"the duel ends after the last round "+str(outcome))
	if outcome.get("beaten",false): check(int(s.view().money)==money+int(st.prize),"winning every round pays the prize")
	reject(s,"battle_start",{"insect_id":bug,"npc_id":npc},"once a week")
	check(s.duel_status(npc).done,"the panel says this week is done")
	# 读档后本周记录还在；过一周又能挑战。
	var file=temp_root+"/duel.json"
	check(s.save_game(file).ok,"save after a duel")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(file).ok and loaded.duel_status(npc).done,"the weekly record survives a reload")
	for i in 7:
		home(s); run(s,"sleep")
	check(not s.duel_status(npc).done,"a new week brings a new duel")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_rules_and_tiers()
	test_duels()
	print("Clear farm village duels: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
