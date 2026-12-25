extends "res://tests/clear_farm/test_clear_farm_insect_roster.gd"
## 斗虫 AI 接入农场（用户 2026-11-01）：练习赛对手是等级相近的随机野虫（方案 A）；双方带打法与个体性格，
## 技能带手法；每场种子不同；训练师的虫也按种类打法出战。
const Tactics = preload("res://core/battle_tactics.gd")

func one_insect(s) -> String:
	for attempt in 8:
		for point in s.view().capture_points:
			if not point.available: continue
			goto(s,point.area,Map.capture_spot(point.id))
			var got=s.command("capture",{"point_id":point.id})
			if got.get("ok",false) and got.result.has("insect_id") and s._snapshot().insects.bugs[got.result.insect_id].adult: return got.result.insect_id
		home(s); run(s,"sleep")
	return ""

func test_practice_rivals() -> void:
	var s=new_session()
	var bug=one_insect(s)
	check(bug!="","caught an adult insect")
	if bug=="": return
	var level=int(s._snapshot().insects.bugs[bug].level)
	var seen={}; var seeds={}
	for round in 6:
		var started=s.command("battle_start",{"insect_id":bug})
		check(started.get("ok",false),"practice starts")
		if not started.get("ok",false): return
		var practice=started.get("practice",started.get("result",{}).get("practice",{}))
		check(not practice.is_empty() and absi(int(practice.level)-level)<=1,"the rival is a wild insect of a similar level")
		var meta=RosterLife.metadata(str(practice.get("species","")))
		check(meta.get("adult",false) and not meta.get("legendary",false) and not meta.get("ancient",false),"an ordinary adult wild species")
		seen[practice.get("species","")]=true
		var snap=s.battle_arena.snapshot()
		for actor in snap.actors:
			check(actor.has("ai") and Tactics.STYLES.has(actor.style) and Tactics.valid_temper(actor.temper),"both sides carry a style and a temper")
			check(actor.skills.all(func(skill): return skill.has("move")),"skills carry their moves")
		seeds[str(snap.actors[1].stats)+str(snap.actors[1].ai.orbit)+str(snap.actors[0].ai.think)]=true
		check(s.command("activity_discard",{"session_id":started.session_id}).ok,"practice discards")
	check(seen.size()>=2,"practice rivals vary "+str(seen.keys()))
	check(seeds.size()>=2,"each battle draws its own seed")
	# 同一只虫每次性格一样。
	var first=s.command("battle_start",{"insect_id":bug})
	var temper=s.battle_arena.snapshot().actors[0].temper.duplicate()
	s.command("activity_discard",{"session_id":first.session_id})
	var last=s.command("battle_start",{"insect_id":bug})
	check(s.battle_arena.snapshot().actors[0].temper==temper,"an individual keeps its temper")
	# 2026-11-09 战后小结：打完一场，结算带“为什么赢/输”，名字写出双方虫种。
	for n in 200:
		if not s.battle_arena.snapshot().result.is_empty(): break
		s.battle_arena.advance(1.0)
	var done=s.command("battle_finish",{"session_id":last.session_id})
	var report=done.get("report",done.get("result",{}).get("report",{}))
	check(done.get("ok",false) and str(report.get("headline",""))!="" and report.get("reasons",[]).size()>=1,"battle finish explains why "+str(report))
	check("我方" in str(report.get("headline",""))+str(report.get("why","")),"report names our insect "+str(report))
	# 对战流程（用户 2026-11-09 确认）：练习赛也是一次派一只；对方先派时看得到它，赛前看不到对方阵容；比赛中不能存档、不能做别的事。
	var opened=s.command("match_start",{"mode":"practice"})
	check(opened.get("ok",false),"practice match starts "+str(opened.get("error","")))
	if opened.get("ok",false):
		var view=s.match_view()
		check(view.turn==0 or not view.stage[1].is_empty(),"if the rival goes first its insect is already on stage")
		check(not s.save_game(temp_root+"match.json").get("ok",false),"no saving in the middle of a match")
		check(s.command("insect_bag",{"insect_id":bug,"put":true}).get("error","")=="match_in_progress","other commands wait until the match ends")
		var sent=s.command("match_dispatch",{"insect_id":bug})
		check(sent.get("ok",false) and str(sent.get("session_id",""))!="" and s.battle_arena!=null,"dispatching both sides starts the pair")
		check(s.match_grass("rally").get("ok",false),"grass before the start")
		for n in 200:
			if not s.battle_arena.snapshot().result.is_empty(): break
			s.battle_arena.advance(1.0)
		var ended=s.command("battle_finish",{"session_id":sent.session_id})
		var info=ended.get("result",ended)
		check(ended.get("ok",false) and info.has("match_result") and s.battle_match==null,"one insect each: the match settles after the pair")
	# 斗虫馆要有能上场的虫才让报名（开局与玩法解锁，2026-11-12）。
	var empty=new_session()
	var no_bugs=empty._domains(empty._snapshot()).insects.snapshot().bugs.is_empty()
	check(not no_bugs or (not empty._dojo_has_fighter(empty._domains(empty._snapshot())) and empty.dojo_status().get("need_insect",false)),"no insect yet: the dojo turns you away until you catch one")
	check(s._dojo_has_fighter(s._domains(s._snapshot())) and not s.dojo_status().get("need_insect",true),"with an insect in the bag the dojo lets you sign up")
	# 斗虫馆段位赛（用户 2026-11-09 确认）：守关人三套阵容、三局两胜、升段奖励。
	var Dojo=s.Dojo
	check(Dojo.lineup_order(9)[0]=="heavy" and Dojo.lineup_order(3).size()==3 and Dojo.lineup_order(3)[0]!=Dojo.lineup_order(3)[1],"each keeper brings three different lineups; the champion leads with heavy armour")
	var kids=s._dojo_lineup(1,0,2,"t|kid")
	check(kids.size()==Dojo.TEAM_SIZE and kids.all(func(m): return int(RosterLife.metadata(str(m.species)).get("stars",9))<=2 and m.actor.has("tactic")),"the first keeper fields common insects with a playstyle")
	var elders=s._dojo_lineup(8,1,9,"t|old")
	check(not elders.is_empty() and elders.all(func(m): return RosterLife.metadata(str(m.species)).get("ancient",false)),"the shrine maiden brings ancient insects")
	# 2026-11-12 数值会话：久世小澄的远古虫比守关人等级低 2 级、属性总量按 3.2 星算（第 8 段原来是墙，2026-11-13 虫种平衡后从 3 星改 3.2 星）。
	check(elders.all(func(m): return int(m.level)==9-int(Dojo.KEEPERS[7].level_drop)),"the shrine maiden's freshly revived insects are two levels lower")
	var full_ancient=s._archetype_team("heavy",1,7,8,"t|old_full",Dojo.ANCIENT)
	var capped_ancient=s._archetype_team("heavy",1,7,8,"t|old_full",Dojo.ANCIENT,float(Dojo.KEEPERS[7].star_cap))
	var budget=func(m): return float(m.actor.stats.values().reduce(func(a,b): return a+b,0.0))
	check(not full_ancient.is_empty() and not capped_ancient.is_empty() and (int(RosterLife.metadata(str(full_ancient[0].species)).get("stars",0))<=3 or budget.call(capped_ancient[0])<budget.call(full_ancient[0])),"a 4- or 5-star ancient is capped to a fractional-star stat budget (3.2)")
	# 第 6 段南条律：1 星的冷门虫属性总量抬到 2 星（原来太松）。
	var one_star=s.Dojo.RARE.filter(func(n): var id=RosterLife.Catalog.species_id(str(n)); return id!=null and int(RosterLife.metadata(str(id)).get("stars",0))==1)
	var plain_rare=s._archetype_team("heavy",1,7,6,"t|rare",one_star)
	var floored_rare=s._archetype_team("heavy",1,7,6,"t|rare",one_star,0.0,float(Dojo.KEEPERS[5].star_floor))
	check(float(Dojo.KEEPERS[5].star_floor)==2.0 and not plain_rare.is_empty() and not floored_rare.is_empty() and budget.call(floored_rare[0])>budget.call(plain_rare[0]),"the researcher's one-star rarities are raised to a two-star stat budget")
	var ledger_copy={"dojo":{"series":{"rank":1,"day":3,"game":0,"wins":0,"losses":0}}}
	var one_win=s._settle_dojo(ledger_copy,true,3,{"reward":{},"acquired":[],"fields":{}})
	check(one_win.fields.dojo.wins==1 and ledger_copy.dojo.series.game==1 and not ledger_copy.dojo.has("rank"),"one game won: the best-of-three goes on")
	check(str(one_win.fields.dojo.get("comment",""))!="","dojo keeper gives a post-bout comment")
	var keeper_comments_ok=true
	for r_idx in range(1,11):
		for flag in [[true,false,false],[false,false,false],[true,true,false],[false,false,true]]:
			var line=s.Dojo.keeper_comment(r_idx,flag[0],flag[1],flag[2],{"headline":"属性克制占优"})
			if line=="" or not "属性克制占优" in line: keeper_comments_ok=false
	check(keeper_comments_ok,"all 10 dojo keepers emit post-bout commentary")
	var second=s._settle_dojo(ledger_copy,true,3,{"reward":{},"acquired":[],"fields":{}})
	check(second.fields.dojo.get("promoted",false) and int(ledger_copy.dojo.rank)==1 and int(second.reward.money)==300 and not ledger_copy.dojo.has("series") and int(ledger_copy.dojo.tried["1"])==3,"two wins: promoted with the rank reward, once a day")
	var again={"dojo":{"rank":1,"series":{"rank":1,"day":4,"game":0,"wins":0,"losses":0}}}
	s._settle_dojo(again,true,4,{"reward":{},"acquired":[],"fields":{}})
	check(s._settle_dojo(again,true,4,{"reward":{},"acquired":[],"fields":{}}).reward.is_empty(),"a rematch of a beaten rank pays nothing")
	var lose={"dojo":{"series":{"rank":2,"day":5,"game":1,"wins":0,"losses":1}}}
	check(s._settle_dojo(lose,false,5,{"reward":{},"acquired":[],"fields":{}}).fields.dojo.get("failed",false) and not lose.dojo.has("series"),"two losses: try again tomorrow")
	check(s._valid_dojo({"rank":2,"tried":{"2":3},"series":{"rank":3,"day":3,"game":1,"wins":1,"losses":0}},3) and not s._valid_dojo({"rank":11},3) and not s._valid_dojo({"series":{"rank":3,"day":3,"game":1,"wins":1,"losses":1}},3),"dojo records validate")
	check(s.command("match_start",{"mode":"dojo","rank":1}).get("error","")=="dojo_location_required","the dojo is in the back room of the insect shop")
	# 限定挑战（用户 2026-11-09 确认）：双方同样受限；打通第 10 段给奖杯、称号和一只异色虫。
	check(s._duel_pool({"element":"翅"}).all(func(id): return str(RosterLife.metadata(str(id)).element)=="翅") and not s._duel_pool({"element":"翅"}).is_empty(),"element-only pools")
	var d_now=s._domains(s._snapshot())
	var kin=s._challenge_team(d_now,{"same_species":true,"count":3},3,"t|kin")
	check(kin.size()==3 and kin.all(func(m): return m.species==kin[0].species),"one family: three of the same species")
	var fused=s._challenge_team(d_now,{"kinds":["fused"],"count":3},4,"t|fused")
	check(not fused.is_empty() and fused.all(func(m): return str(m.partner)!=""),"fusion cup rivals are fused insects")
	var champ={"dojo":{"rank":10,"challenges":{"tiny":{"rank":9}}},"insect_ecology":{"origins":{}}}
	s.match_info={"mode":"challenge","challenge":"tiny","rank":10}
	var crown=s._settle_challenge(champ,d_now,true,5,{"reward":{},"acquired":[],"fields":{}})
	var gift_id=str(crown.fields.challenge.get("gift",{}).get("id",""))
	check(crown.reward.items.any(func(i): return i.id=="trophy_ch_tiny") and gift_id!="" and d_now.insects.snapshot().bugs[gift_id].get("shiny",false),"clearing rank 10: trophy, title and a shiny insect")
	check(s._dojo_prize_ok(champ.insect_ecology.origins[gift_id]) and not s._dojo_prize_ok({"trainer":"dojo_ch_nope","species":"x","level":1}),"prize insects carry a checkable origin")
	# 赌虫：输掉的虫 7 天内能赢回来。
	var d_bet=s._domains(s._snapshot())
	var pot={"dojo":{"rank":1},"insect_ecology":{"origins":s._snapshot().insect_ecology.origins.duplicate(true)}}
	s.match_info={"mode":"dojo_wager","rank":1,"wager":{"mine":bug,"theirs":0,"species":str(kids[0].species),"level":2}}
	var reared_before=int(d_bet.insects.snapshot().bugs[bug].reared)
	var bet_day=int(d_bet.insects.snapshot().day)+1  # 用真实的日子（虫箱记的是昨天）：当天输，过两天赢回
	s._settle_wager(pot,d_bet,false,bet_day,{"reward":{},"acquired":[],"fields":{}})
	check(str(pot.dojo.held["1"].bug.id)==bug and not d_bet.insects.snapshot().bugs.has(bug),"a lost stake is held by the keeper")
	check(s._valid_dojo(pot.dojo,bet_day,d_bet,d_bet.insects.snapshot().bugs),"the held insect validates")
	check(d_bet.insects.advance_day(bet_day).ok and d_bet.insects.advance_day(bet_day+1).ok,"two nights pass while the keeper holds it")
	s.match_info={"mode":"dojo_winback","rank":1}
	var back=s._settle_wager(pot,d_bet,true,bet_day+2,{"reward":{},"acquired":[],"fields":{}})
	check(back.fields.wager.get("won_back","")==bug and d_bet.insects.snapshot().bugs.has(bug) and not pot.dojo.has("held"),"winning it back returns the insect")
	# 2026-11-11 找 bug：押出去的那两天也要算进“到手天数”（读档核对来历要求 到手天数 = 今天 − 来历日，
	# 不补的话赢回来以后每条命令都报 invalid_insect_ecology）。当天输、两天后赢回，多两天。
	check(int(d_bet.insects.snapshot().bugs[bug].reared)==reared_before+2,"the days it was held count toward its days kept: %d -> %d" % [reared_before,int(d_bet.insects.snapshot().bugs[bug].reared)])
	s.match_info={}
	# 周六擂台赛、斗虫大会（用户 2026-11-09 确认）：8 人签；玩家出局后别人的场次掷完；大会夺冠给金杯、记进 trainers_beaten.bug_cup。
	check(s._cup_field().size()==7 and s._arena_field(2).size()>=7,"the cup uses the source's seven entrants; the arena finds enough villagers")
	var B=s.Bracket.new(); B.configure(s._cup_field()+[s.Bracket.PLAYER],9)
	var cup_ledger={"dojo":{"cup":{"year":1,"bracket":B.snapshot()}},"trainers_beaten":{}}
	s.match_info={"mode":"cup","foe":B.opponent_of(s.Bracket.PLAYER),"year":1}
	var out_cup=s._settle_cup(cup_ledger,false,20,{"reward":{},"acquired":[],"fields":{}})
	check(out_cup.fields.cup.done and int(cup_ledger.dojo.cup.history["1"])==5 and out_cup.reward.is_empty(),"losing in round one: the rest of the bracket is rolled, placing recorded")
	var win_ledger={"dojo":{"cup":{"year":1,"bracket":B.snapshot()},"rank":0},"trainers_beaten":{}}
	for r in 3:
		var bb=s.Bracket.new(); bb.restore(win_ledger.dojo.cup.bracket)
		s.match_info={"mode":"cup","foe":bb.opponent_of(s.Bracket.PLAYER),"year":1}
		var step_out=s._settle_cup(win_ledger,true,20,{"reward":{},"acquired":[],"fields":{}})
		if r==2: check(int(step_out.fields.cup.placing)==1 and step_out.reward.items.any(func(i): return i.id=="trophy_cup_gold") and int(win_ledger.trainers_beaten.bug_cup)==20,"three wins: champion with the gold cup")
	check(s._valid_dojo(win_ledger.dojo,20),"cup records validate")
	# 纪念页和名次奖牌（2026-11-10）：第一次上场记纪念页，冠军、亚军、并列第三各记一枚奖牌；“去年夺冠”读名次记录。
	var CUP=s.CUP_FESTIVAL
	check(int(cup_ledger.get("festival_album",{}).get(CUP,{}).get("first",0))==1 and not cup_ledger.festival_album[CUP].has("marks") and out_cup.fields.cup.album.page_new,"losing in round one still earns the memorial page, no medal")
	check(win_ledger.festival_album[CUP].marks.has("cup_gold") and int(win_ledger.festival_album[CUP].first)==1 and s.FestivalYears.valid_album(win_ledger.festival_album),"the champion gets the gold medal mark on the memorial page")
	check(s.FestivalYears.marks_for("bug_cup",{"placing":2})==["cup_silver"] and s.FestivalYears.marks_for("bug_cup",{"placing":3})==["cup_bronze"] and s.FestivalYears.marks_for("bug_cup",{"placing":5}).is_empty(),"runner-up and semi-finalists get their medals, first-round losers none")
	check(s._cup_won_last(win_ledger,2) and not s._cup_won_last(win_ledger,3) and not s._cup_won_last(win_ledger,1) and not s._cup_won_last(cup_ledger,2),"last year's champion is read from the placing history")
	# 观赛清单：没出局看这一轮别人还没打的；出局后照签表种子重排，看剩下的几轮（重排出的冠军和存档里记的一样）。
	var RB=s.Bracket.new(); RB.configure(s._cup_field()+[s.Bracket.PLAYER],int(s._wind_roll(s._save_id,20,"cup|1")*2147483647.0))
	var live={"dojo":{"cup":{"year":1,"bracket":RB.snapshot()}},"trainers_beaten":{}}
	var first_list=s._cup_watch_list(live,20)
	check(first_list.size()==3 and first_list.all(func(e): return str(e.winner)=="" and int(e.round)==0 and not s.Bracket.PLAYER in [e.a,e.b]),"before playing: the three other first-round bouts can be watched")
	var step=live.duplicate(true)
	s.match_info={"mode":"cup","foe":RB.opponent_of(s.Bracket.PLAYER),"year":1}
	s._settle_cup(step,true,20,{"reward":{},"acquired":[],"fields":{}})
	check(s._cup_watch_list(step,20).size()==1 and int(s._cup_watch_list(step,20)[0].round)==1,"after winning round one: the other semi-final")
	s._settle_cup(live,false,20,{"reward":{},"acquired":[],"fields":{}})
	var rest=s._cup_watch_list(live,20); var ended=s.Bracket.new(); ended.restore(live.dojo.cup.bracket)
	check(rest.size()==3 and int(rest[0].round)==1 and int(rest[1].round)==1 and int(rest[2].round)==2 and str(rest[2].winner)==str(ended.snapshot().champion) and rest.all(func(e): return not s.Bracket.PLAYER in [e.a,e.b]),"knocked out in round one: both semi-finals and the final can still be watched, and the rebuilt final has the recorded champion")
	check(s._cup_watch_list(win_ledger,20).is_empty(),"the champion has nothing left to watch")
	var next_year=win_ledger.duplicate(true); var B2=s.Bracket.new(); B2.configure(s._cup_field()+[s.Bracket.PLAYER],11)
	next_year.dojo.cup["year"]=2; next_year.dojo.cup["bracket"]=B2.snapshot()
	s.match_info={"mode":"cup","foe":B2.opponent_of(s.Bracket.PLAYER),"year":2}
	var out_again=s._settle_cup(next_year,false,20+112,{"reward":{},"acquired":[],"fields":{}})
	check(not out_again.fields.cup.has("album") and int(next_year.festival_album[CUP].first)==1 and int(next_year.dojo.cup.history["2"])==5 and int(next_year.dojo.cup.history["1"])==1,"the page and medals are recorded once; each year keeps its own placing")
	# 试炼斗虫台（用户 2026-11-09 确认）：台里的虫合条件；赢了台子移开、第一次给原件奖励。
	check(s._trial_team("trial_10",{"element":"甲","count":3}).all(func(e): return str(RosterLife.metadata(str(e[0])).element)=="甲"),"the iron platform fields only shell insects")
	# 2026-11-13 数值会话：第 10 层补位的虫不超过 3 星（原来会补出 5 星长戟大兜虫，野虫一档 0%）。
	var fill_ok=true
	var saved_id=s._save_id
	for sv in 12:
		s._save_id="trial_fill_%d" % sv
		fill_ok=fill_ok and s._trial_team("trial_10",{"element":"甲","count":3}).all(func(e): return int(RosterLife.metadata(str(e[0])).get("stars",9))<=3)
	s._save_id=saved_id
	check(fill_ok,"the iron platform's filler insects are at most three stars")
	check(s._trial_team("trial_80",{"kinds":["ancient"],"count":3}).all(func(e): return RosterLife.metadata(str(e[0])).get("ancient",false)),"the ancient platform fields ancient insects")
	var stone={"dojo":{},"trainers_beaten":{}}
	s.match_info={"mode":"trial","trial":"trial_10","floor":10}
	var moved=s._settle_trial(stone,d_now,true,30,{"reward":{},"acquired":[],"fields":{}})
	var first_piece=str(moved.fields.trial.get("amber_piece",""))
	check(moved.fields.trial.get("cleared",false) and int(stone.trainers_beaten.trial_10)==30 and moved.reward.get("items",[]).any(func(i): return i.id=="rare_egg"),"winning moves the platform and pays the source reward")
	check(first_piece!="" and not RosterLife.amber_piece(first_piece).is_empty() and int(stone.get("amber_pieces",{}).get(first_piece,0))==1,"first trial platform clear also grants an amber piece")
	var moved_again=s._settle_trial(stone,d_now,true,31,{"reward":{},"acquired":[],"fields":{}})
	check(str(moved_again.fields.trial.get("amber_piece",""))=="" and int(stone.get("amber_pieces",{}).get(first_piece,0))==1,"clearing the same trial platform again does not duplicate the amber piece")
	var final_stage={"dojo":{"trial_series":{"day":31,"game":1,"wins":1,"losses":0}},"trainers_beaten":{}}
	s.match_info={"mode":"trial","trial":"trial_100","floor":100,"series":true}
	check(s._settle_trial(final_stage,d_now,true,31,{"reward":{},"acquired":[],"fields":{}}).fields.trial.get("cleared",false) and not final_stage.dojo.has("trial_series"),"the last platform is best of three")
	check(s._valid_dojo({"trial_fallen":{"day":3,"ids":["a"]},"trial_series":{"day":3,"game":1,"wins":0,"losses":1}},3),"trial records validate")
	s.match_info={}
	# 锻炼（用户 2026-11-09 改定）：家里摆的器材决定能练哪种打法；锻炼记录读档时校验。
	check(s._home_gear({"decor":{"home":{"1,2":"train_post","3,2":"decor_table"},"upstairs":{"2,2":"train_rope"}}})==["assault","grapple"] or s._home_gear({"decor":{"home":{"1,2":"train_post","3,2":"decor_table"},"upstairs":{"2,2":"train_rope"}}})==["grapple","assault"],"home gear decides which playstyles can be trained")
	var day_now=int(s.view().day)
	check(s._valid_insect_training({bug:{"day":day_now,"styles":{"guard":20}}},s._snapshot().insects.bugs,day_now),"a valid training record loads")
	check(not s._valid_insect_training({bug:{"day":day_now,"styles":{"guard":0}}},s._snapshot().insects.bugs,day_now) and s._valid_insect_training({"ghost":{"day":day_now,"styles":{"guard":10}}},s._snapshot().insects.bugs,day_now) and not s._valid_insect_training({bug:{"day":day_now,"styles":{"dance":10}}},s._snapshot().insects.bugs,day_now),"bad training records are rejected; records of insects that left (wager, gu jar, fusion) still load")
	check(not s.command("insect_train",{"insect_id":bug,"style":"guard"}).get("ok",false),"training needs to be at home with the gear")
	check(not s.command("battle_start",{"insect_id":bug,"tactic":"guard"}).get("ok",false),"an untrained playstyle cannot be used")
	# 用户 2026-11-09 定：赛前不看对手，训练师栏不给下一只的特点。
	check(s.trainers_status().all(func(t): return not t.has("scout") and not t.has("lesson")),"no pre-battle scouting")
	# 训练师的虫按种类打法：阿敏的蚂蚁是缠斗型。
	check(s._trainer_rival("amin",0).actor.style=="scrapper","Amin's ant fights as a scrapper")
	# 体型（用户 2026-11-01，暂定）：蚂蚁特小、锹形虫大、巨脉蜻蜓特大，没列的按中型。
	check(s._trainer_rival("amin",0).actor.size==0.55,"Amin's ant is tiny")
	# 难度重调（用户 2026-11-02）：训练师按难度档生成。
	check(s.Config.trainer_tier("amin",0)==1 and s.Config.trainer_tier("laojin",0)==6 and s.Config.trainer_tier("bug_cup",6)==7 and s.Config.trainer_tier("trial_10",0)==3 and s.Config.trainer_tier("trial_100",0)==10,"each trainer has a difficulty tier")
	check(s.Config.insect_size("锹形虫")==1.25 and s.Config.insect_size("巨脉蜻蜓")==1.5 and s.Config.insect_size("螳螂")==1.0,"size classes follow real insects")

## 观赛（docs/gameplay/斗虫馆.md，开发定）：每天 3 场村民对打，片山文解说；同种子重打结果一样；只看不结算。
func test_watch() -> void:
	var s=new_session()
	at_site(s,"tower_counter")
	for n in 40:
		if s.dojo_status().get("open",false): break
		if int(floor(s._village_precise_minute(s._domains_for_tick().clock)))>=1200: home(s); run(s,"sleep"); at_site(s,"tower_counter")
		else: s.advance_time(60.0,false)
	var hall=s.dojo_status()
	check(hall.get("open",false),"the dojo opens in the afternoon")
	var pairs: Array=hall.get("watch",[])
	var names := []
	for p in pairs: names.append_array([p.a,p.b])
	check(pairs.size()==3 and names.all(func(n): return names.count(n)==1),"three bouts a day between six different villagers")
	var before=s.ledger.resource_snapshot().revision
	var w=s.dojo_watch(0)
	check(w.get("ok",false) and str(w.left.id)=="watch_0" and str(w.right.id)=="watch_1" and not w.intro.is_empty() and str(w.intro[0]).begins_with(s.WATCH_HOST),"a bout gives both sides, a seed and the host's opening words")
	check(s.ledger.resource_snapshot().revision==before and s.battle_arena==null and s.battle_match==null,"watching touches nothing in the save")
	check(s.dojo_watch(3).get("error","")=="unknown_bout","only three bouts a day")
	if not w.get("ok",false): return
	var results := []
	for k in 2:
		var arena=s.Arena.new()
		check(arena.configure(w.left,w.right,s.Config.arena(),int(w.seed)).ok,"the bout loads into an arena")
		while arena.snapshot().result.is_empty(): arena.advance(0.5)
		results.append(arena.snapshot())
	check(results[0].result==results[1].result and results[0].ticks==results[1].ticks,"the same seed replays the same bout")
	var talk=s.watch_commentary(results[0],w.names)
	check(not talk.get("lines",[]).is_empty() and str(talk.lines[0]).begins_with(s.WATCH_HOST) and not talk.get("report",{}).is_empty(),"the host sums the bout up afterwards")
	# 2026-11-10 修：双方都没练打法（1、2 档村民的虫）时解说会拿空打法名查表报错，随存档号偶发。
	var plain=results[0].duplicate(true)
	for actor in plain.actors: actor.erase("tactic")
	check(not s.watch_commentary(plain,w.names).get("lines",[]).is_empty(),"commentary still works when neither insect has trained a playstyle")
	check(s.dojo_watch(1).get("ok",false) and str(s.dojo_watch(1).left.label)!=str(w.left.label),"the next bout is a different pairing")

## 2026-11-11 修：今天一段的三局两胜打了一半，不能开别的段（原来开别的段会把它冲掉、输的局作废，同一段一天能反复重来）。
func test_dojo_series_lock() -> void:
	var s=new_session()
	var bug=one_insect(s)
	check(bug!="","caught an adult insect for the dojo")
	if bug=="": return
	var doc=JSON.parse_string(s.ledger.to_json()); doc.state.domains[s.NS]["dojo"]={"rank":2}
	var patched=s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok",false),"rank 2 dojo fixture")
	s.ledger=patched
	at_site(s,"tower_keeper_3")
	for n in 40:
		if s.dojo_status().get("open",false): break
		if int(floor(s._village_precise_minute(s._domains_for_tick().clock)))>=1200: home(s); run(s,"sleep"); at_site(s,"tower_keeper_3")
		else: s.advance_time(60.0,false)
	check(s.dojo_status().get("open",false),"the dojo opens")
	if not s.command("match_start",{"mode":"dojo","rank":3}).get("ok",false):
		check(false,"rank 3 starts"); return
	run(s,"match_concede")
	var series=s._snapshot().get("dojo",{}).get("series",{})
	check(int(series.get("rank",0))==3 and int(series.get("losses",0))==1,"conceding counts as a lost game "+str(series))
	at_site(s,"tower_keeper_2")
	check(s.command("match_start",{"mode":"dojo","rank":3}).get("error","")=="tower_wrong_floor","in the tower each floor's keeper is fought on that floor")
	check(s.command("match_start",{"mode":"dojo","rank":2}).get("error","")=="dojo_series_in_progress","another rank waits until today's series is over")
	at_site(s,"tower_keeper_3")
	var back=s.command("match_start",{"mode":"dojo","rank":3})
	var game=back.get("result",back).get("dojo",{})
	check(back.get("ok",false) and int(game.get("game",-1))==1 and int(game.get("losses",-1))==1,"the half-played series carries on "+str(game))
	if back.get("ok",false): run(s,"match_concede")
	check(int(s._snapshot().get("dojo",{}).get("tried",{}).get("3",0))==int(s.view().day),"two losses end rank 3 for today")
	check(s.command("match_start",{"mode":"dojo","rank":3}).get("error","")=="dojo_once_a_day","rank 3 is done for today")
	at_site(s,"tower_keeper_2")
	var other=s.command("match_start",{"mode":"dojo","rank":2})
	check(other.get("ok",false),"once the series is over another rank opens "+str(other.get("error","")))
	if other.get("ok",false): run(s,"match_concede")

## 夹具：往存档里直接放几只虫（[虫名, 等级]，记成斗虫馆赢来的），返回编号。
func give_bugs(s, list: Array) -> Array:
	var doc=JSON.parse_string(s.ledger.to_json()); var st=doc.state.domains[s.NS]; var d=s._domains(st); var ids=[]
	for i in list.size():
		var got=s._dojo_prize_bug(st,d,"dojo_1",str(s.InsectLife.Catalog.species_id(str(list[i][0]))),int(list[i][1]),int(s.view().day),900+i,false)
		check(not got.is_empty(), "fixture insect exists in the current list: "+str(list[i][0]))
		if not got.is_empty(): ids.append(str(got.id))
	st.insects=d.insects.snapshot()
	var patched=s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok",false),"insect fixture loads")
	s.ledger=patched
	return ids

## 2026-11-11 修：段位赛第一次升段发器材、大会发奖杯、赌虫和限定挑战赢到虫时，结果里没写来源核对要读的字段，
## battle_finish 被判 invalid_acquisition_outcome，比赛卡死什么都做不了；背包放不下奖品时也一样卡死，现在开赛前就拒。
func test_prize_settlement() -> void:
	var s=new_session()
	var settled=s._settle_dojo({"dojo":{"rank":1,"series":{"rank":2,"day":3,"game":1,"wins":1,"losses":0}}},true,3,{"reward":{},"acquired":[],"fields":{}})
	check(settled.fields.get("items",[]).any(func(i): return str(i.id)=="train_post"),"the rank 2 reward lists its gear in the result "+str(settled.fields))
	var model=s._acquisition(); var history=s._snapshot().acquisition_history
	var gear=model.plan(history,[],[{"id":"train_post","quantity":1,"quality":0}],[],s._save_id,77)
	var gear_events=gear.get("events",[]).map(func(e): return s._acquisition_event(e))
	check(gear.get("ok",false) and not gear_events.is_empty() and s._acquisition_source_matches({"action":"battle_finish","acquisitions":gear_events,"items":[{"id":"train_post","quantity":1,"quality":0}]},s._save_id,model,77,{}),"first gear from a match passes the source check")
	var sp=str(s.InsectLife.Catalog.species_id("独角仙"))
	var won=model.plan(history,[],[],[{"species":sp,"quality":0,"quantity":1}],s._save_id,78)
	var won_events=won.get("events",[]).map(func(e): return s._acquisition_event(e))
	for holder in [["wager","won_insect"],["challenge","gift"]]:
		var res={"action":"battle_finish","acquisitions":won_events}; res[holder[0]]={holder[1]:{"species":sp,"quality":0}}
		check(won.get("ok",false) and s._acquisition_source_matches(res,s._save_id,model,78,{}),"an insect won through "+str(holder[0])+" passes the source check")
	# 真打：第 2 段打到这一轮结束，每一对都能收场；升段就拿到器材。背包满时开不了。
	give_bugs(s,[["独角仙",10],["螳螂",10],["锹形虫",10]]) # 第三版名单的名字（2026-11-11）
	var doc=JSON.parse_string(s.ledger.to_json()); doc.state.domains[s.NS]["dojo"]={"rank":1}
	var patched=s._ledger(); check(patched.load_json(JSON.stringify(doc)).get("ok",false),"rank 1 dojo fixture"); s.ledger=patched
	at_site(s,"tower_keeper_2")
	for n in 40:
		if s.dojo_status().get("open",false): break
		if int(floor(s._village_precise_minute(s._domains_for_tick().clock)))>=1200: home(s); run(s,"sleep"); at_site(s,"tower_keeper_2")
		else: s.advance_time(60.0,false)
	var slots=JSON.parse_string(s.ledger.to_json()).state.slots
	var full=[]
	for i in 48: full.append({"id":["wood","stone","fiber"][i%3],"quantity":99,"quality":0})
	fixture_slots(s,full)
	check(s.command("match_start",{"mode":"dojo","rank":2}).get("error","")=="prize_needs_bag_space","a full backpack cannot start a match whose prize will not fit")
	fixture_slots(s,slots)
	var finished=true; var promoted=false
	for game in 3:
		var started=s.command("match_start",{"mode":"dojo","rank":2})
		if not started.get("ok",false): check(false,"rank 2 starts "+str(started.get("error",""))); return
		for pair in 12:
			if s.battle_match==null: break
			var m=s.battle_match; var send={}
			if m.phase()=="dispatch" and m.turn()==0: send={"insect_id":str(m.available(0)[0])}
			var sent=s.command("match_dispatch",send)
			var sid=str(sent.get("result",sent).get("session_id",sent.get("session_id","")))
			if s.battle_arena==null: continue
			while s.battle_arena.snapshot().result.is_empty(): s.battle_arena.advance(0.5)
			var fin=s.command("battle_finish",{"session_id":sid})
			if not fin.get("ok",false): finished=false; check(false,"every pair settles "+str(fin.get("error",""))); return
			var dv=fin.get("result",fin).get("dojo",{})
			if dv.get("promoted",false): promoted=true
		if s.battle_match!=null or promoted or not s._snapshot().get("dojo",{}).has("series"): break
	check(finished and s.battle_match==null,"the series ends without getting stuck")
	if promoted: check(JSON.parse_string(s.ledger.to_json()).state.slots.any(func(i): return str(i.id)=="train_post"),"promotion to rank 2 hands over the gear")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_practice_rivals()
	test_watch()
	test_dojo_series_lock()
	test_prize_settlement()
	test_stale_battle_winner()
	test_tower()
	test_rival_unlocks()
	print("Clear farm battle AI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## 2026-11-13 三年试玩：打赢的那只虫后来被放走（或押掉、喂蛊瓮、供奉），上一场对战记录还指着它，存档再也读不回来（invalid_battle_winner）。
func test_stale_battle_winner() -> void:
	var s=new_session()
	var bug=one_insect(s)
	check(bug!="","caught an adult insect for the stale-winner check")
	if bug=="": return
	var started=s.command("battle_start",{"insect_id":bug})
	check(started.get("ok",false),"practice starts for the stale-winner check")
	if not started.get("ok",false): return
	for n in 400: # 只为造出“赢了一场”的存档：陪练体力一直压到 0（开打 25 秒内打不倒，过了才算赢）
		if not s.battle_arena.snapshot().result.is_empty(): break
		s.battle_arena._actors[1].hp = 0.0
		s.battle_arena.advance(0.5)
	s.command("battle_finish",{"session_id":started.session_id})
	var won_with=str(s._snapshot().last_battle.get("winner",""))
	check(won_with==bug,"won a practice battle with the insect")
	if won_with!=bug: return
	# 这份存档没有笼子，放生用不了；直接在存档里把这只虫从虫库拿掉（等同于后来被押掉、喂蛊瓮、供奉、换走）。
	check(s.save_game(temp_root+"stale_winner.json").get("ok",false),"saving after the win")
	var f=FileAccess.open(temp_root+"stale_winner.json",FileAccess.READ); var doc=JSON.parse_string(f.get_as_text()); f.close()
	var removed=[0]
	var strip=func(node, self_ref) -> void: # 以这只虫为键的条目（虫库、来历……）、列表里的这只虫都拿掉；上一场对战记录的获胜者留着
		if node is Dictionary:
			if node.has(bug): node.erase(bug); removed[0]+=1
			for k in node.keys():
				if k == "last_battle": continue
				self_ref.call(node[k], self_ref)
		elif node is Array:
			while node.has(bug): node.erase(bug)
			for v in node: self_ref.call(v, self_ref)
	var payload=JSON.parse_string(str(doc.payload))
	strip.call(payload, strip)
	check(removed[0]>0,"the winner is taken out of the saved roster")
	doc.payload=JSON.stringify(payload); doc.checksum=str(doc.payload).sha256_text()
	var w=FileAccess.open(temp_root+"stale_winner.json",FileAccess.WRITE); w.store_string(JSON.stringify(doc)); w.close()
	var again=new_session()
	var loaded=again.load_game(temp_root+"stale_winner.json")
	check(loaded.get("ok",false),"a save whose last battle winner is gone still loads "+str(loaded.get("error","")))

## 斗虫塔（用户 2026-11-13 确认）：斗虫馆搬出用品店后屋，改成商店街一座十层的塔；第 n 段就是第 n 层，存档里的段数就是层数。
func test_tower() -> void:
	var s=new_session()
	var Venue=preload("res://ui/battle/battle_venue.gd")
	check(s.tower_floor("tower_1f")==1 and s.tower_floor("tower_7f")==7 and s.tower_floor("bug_tower_10f")==10 and s.tower_floor("shop_street")==0 and s.tower_floor("bug_tower_12f")==10,"tower areas name their floor")
	check(s.tower_floor_open(1) and not s.tower_floor_open(2),"the lobby is open, the second floor waits for the first keeper (the rope shows)")
	check(s._room_locked("bug_tower_2f")=="tower_floor_locked" and s._room_locked("bug_tower_10f")=="tower_floor_locked" and s._room_locked("bug_tower_1f")=="","upper floors stay shut until the floor below is beaten; the lobby is open")
	check(s._dojo_access(s._domains(s._snapshot()),s._domains(s._snapshot()).clock,false).get("error","")=="dojo_location_required","outside the tower the dojo turns you away")
	var hall=s.dojo_status()
	check(hall.has("tower") and hall.has("floor") and int(hall.floor)==0,"the status says whether the tower stands and which floor you are on")
	check(Venue.tower_kind(1)=="hall" and Venue.tower_kind(4)=="hall" and Venue.tower_kind(5)=="tower_lacquer" and Venue.tower_kind(9)=="tower_stone" and Venue.tower_kind(10)=="tower_master","each band of floors fights on its own stage")
	check(s.Dojo.title_of(3)=="登塔三层" and s.Dojo.title_of(10)=="名人","titles read as floors climbed")
	check(s._interaction_sites().has("tower_counter") and s._interaction_sites().has("tower_keeper_10") and str(s._interaction_sites().tower_keeper_6.area)=="bug_tower_6f","the lobby counter and every floor keeper are interaction sites")

## NPC 对手能用的虫种类跟着玩家的惊蛰宫修复进度走（用户 2026-11-13 定）：本殿前只有普通虫，宝物殿前没有远古虫，后山小祠前没有超自然虫。
func test_rival_unlocks() -> void:
	var s=new_session()
	var T=preload("res://runtime/rival_tiers.gd")
	var tier_of=func(id) -> String: return T.tier_of(RosterLife.metadata(str(id)))
	check(T.tier_of({"name":"熔岩甲"})=="super" and T.tier_of({"name":"古马陆","ancient":true})=="ancient" and T.tier_of({"name":"独角仙"})=="normal","the ten fantasy insects count as supernatural")
	check(T.trial_tiers(10).tiers==["normal"] and not T.trial_tiers(10).fused and T.trial_tiers(20).fused and T.trial_tiers(20).tiers==["normal"] and "ancient" in T.trial_tiers(40).tiers and not "super" in T.trial_tiers(50).tiers and "super" in T.trial_tiers(60).tiers and T.trial_tiers(100).tiers==["super"],"the trial cave opens kinds floor by floor")
	var u=s._rival_unlocks()
	check(not u.fused and not u.ancient and not u.super and T.stage(u)==0,"a new save has nothing unlocked")
	check(s._duel_pool({"kinds":["normal"]}).all(func(id): return tier_of.call(id)=="normal"),"before any repair the rival pools hold only ordinary insects")
	var odd=0
	for npc in s.Config.VILLAGER_DUELS.keys():
		for week in 3:
			var rule=s._duel_rule(npc,week)
			if rule.has("kinds") and rule.kinds!=["normal"]: odd+=1
	check(odd==0,"weekly villager rules never ask for ancient or fused insects before they are unlocked (%d)" % odd)
	var shrine=s._duel_team(s._domains(s._snapshot()),"npc.kuze_moriichi",{"count":3})
	check(shrine.all(func(e): return tier_of.call(e[0])=="normal" and e.size()==2),"the old priest keeps to ordinary insects until the treasury is repaired")
	for t in s.Config.TRAINERS:
		if not s.Config.TRAINERS[t].has("trial"): continue
		var floor_no=int(s.Config.TRAINERS[t].trial)
		var rule: Dictionary=s.Dojo.TRIALS.get(floor_no,{}).get("rule",{"count":3})
		var team=s._trial_team(t,rule)
		var allowed: Array=["ancient"] if "ancient" in rule.get("kinds",[]) else T.trial_tiers(floor_no).tiers
		check(not team.is_empty() and team.all(func(e): return tier_of.call(e[0]) in allowed),"trial floor %d only fields %s" % [floor_no,str(allowed)])
		check((team[0].size()==3)==(floor_no>10) if not team.is_empty() else false,"trial floor %d %s a fused insect" % [floor_no,"has" if floor_no>10 else "has no"])
	check(s.Dojo.GATES[8]=="ruin_08" and s.Dojo.GATES[10]=="ruin_11","floor 8 waits for the treasury, the master floor for the back shrine")
	check(s._dojo_lineup(10,0,9,"t|ten").all(func(m): return tier_of.call(m.species)=="normal") and s._dojo_lineup(5,0,7,"t|five").all(func(m): return str(m.get("partner",""))==""),"keepers stay ordinary while nothing is unlocked")
	s.unlock_all=true
	check(s._dojo_lineup(10,0,9,"t|ten").any(func(m): return tier_of.call(m.species)=="super"),"the master brings one supernatural insect once the back shrine is repaired")
	check(s._dojo_lineup(5,0,7,"t|five").any(func(m): return str(m.get("partner",""))!=""),"floors 4-6 bring a fused insect once the main hall is repaired")
	check(s._dojo_lineup(7,0,8,"t|seven").any(func(m): return tier_of.call(m.species)=="ancient"),"floor 7 brings an ancient insect once the treasury is repaired")
	check(s._cup_tier(0)==10 and s._cup_tier(6)==7,"the cup with everything unlocked: the final opponent fights at full strength")
	# 孩子和不碰虫的不管解锁到哪一步都只用普通虫（斗虫大会也是）；松原叶太切磋 4 档但身份是儿童。
	check(T.normal_only(s.Village.person("npc.matsubara_yota")) and T.normal_only(s.Village.person("npc.kashiwagi_suzu")) and not T.normal_only(s.Village.person("npc.kuze_moriichi")),"children and villagers who barely touch insects are ordinary-only")
	var kid_cup=s._duel_team(s._domains(s._snapshot()),"npc.matsubara_yota",s._cup_rule())
	check(not kid_cup.is_empty() and kid_cup.all(func(e): return tier_of.call(e[0])=="normal" and e.size()==2),"a child in the cup still brings plain ordinary insects")
	s.unlock_all=false
	# 原件考验者队伍：50 层及以前不写超自然虫，第 100 层整队超自然。
	for t in s.Config.TRAINERS:
		var spec: Dictionary=s.Config.TRAINERS[t]
		if not spec.has("trial"): continue
		var names: Array=spec.team.map(func(e): return str(e[0]))
		if int(spec.trial)<=50: check(not names.any(func(n): return n in T.SUPERNATURAL),"%s lists no supernatural insect" % t)
		if int(spec.trial)==100: check(names.all(func(n): return n in T.SUPERNATURAL),"the last trial lists a full supernatural team")
	check(s._cup_tier(0)==6 and s._cup_tier(6)==3,"the cup before any repair stays gentle")
