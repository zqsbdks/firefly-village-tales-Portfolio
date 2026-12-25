extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 年度节日（2026-11-07 用户：旧的四个节日换成原件 V1.4 的 10 场）：全员开场站到会场固定位置、散场直接回家，节日当天店铺全天休息；
## 玩法只接了夏斗虫大会（原斗虫大会的对战）和秋丰收祭（原丰收祭的参展），其余八场的简单版小游戏见 test_clear_farm_festival_games。

func to_day(s, season_day: int) -> void:
	# Real day-end settlements until the calendar reaches the target absolute day.
	while int(s.view().day)<season_day:
		check(s.advance_time(1200.0,false).ok,"advance to day %d" % season_day)

func to_minute(s, minute: int) -> void:
	while int(s.view().minute)<minute:
		check(s.advance_time(10.0,false).ok,"advance clock")

## 节日会场（这一时段的会场中心；人站在主持人旁边）。
func at_venue(s) -> void:
	var f=s.festival_status()
	goto(s,str(f.area),Vector2(float(f.center[0]),float(f.center[1])))

func affection(s, id: String) -> int:
	return int(s.ledger.domain_snapshot("game").social.npcs[id].points)

func grocery_offer() -> String:
	for o in Session.Economy.offers():
		if o.shop=="mira_grocery": return o.reference_id
	return ""

## 春巡回马戏团（春 8，10:00–18:00，终点站）：没有小游戏，全员到场，散场回家；当天店铺全天休息。
func test_spring_circus() -> void:
	var s=new_session()
	reject(s,"festival_join",{"item_id":"","quality":0},"no festival on day 1")
	check(s.festival_status().is_empty(),"no festival status on ordinary day")
	to_minute(s,600)
	check(s.live_characters().any(func(npc): return npc.activity!="过节"),"ordinary day keeps normal schedules")
	to_day(s,8)
	var status=s.festival_status()
	check(status.festival_id=="festival.spring_circus" and status.name=="春巡回马戏团" and not status.open,"spring 8 is the circus, closed before 10:00")
	reject(s,"festival_join",{"item_id":"","quality":0},"closed before 10:00")
	to_minute(s,620)
	status=s.festival_status()
	check(status.open and str(status.area)=="bus_stop","the circus is at the terminal")
	for npc in s.live_characters():
		check(npc.area=="bus_stop" and npc.activity=="过节","festival gathers "+str(npc.id))
	at_venue(s)
	reject(s,"festival_join",{"item_id":"","quality":0},"the circus has no mini-game yet")
	at_site(s,"mira_grocery")
	fixture_resources(s,1000,[])
	reject(s,"buy",{"offer_id":grocery_offer(),"quantity":1},"shops closed all day on festival days")
	to_minute(s,1090)
	check(s.live_characters().all(func(npc): return npc.activity!="过节"),"everyone goes home after the circus")

func test_harvest_festival() -> void:
	var s=new_session()
	to_day(s,28*2+8)
	check(s.festival_status().id=="harvest" and s.festival_status().name=="秋丰收祭","autumn 8 is 秋丰收祭")
	to_minute(s,600)
	at_venue(s)
	reject(s,"festival_join",{"item_id":"","quality":0},"harvest festival needs a crop")
	reject(s,"festival_join",{"item_id":"pumpkin","quality":0},"crop must be in the backpack")
	# 只看展台、不参展（2026-11-11 主管定，照原件）：记纪念页、算参加过（节令篇），不评分；一年一次；看过照样能参展。
	var look=run(s,"festival_point",{"point":"look","choice":0})
	var st=s.festival_status()
	check(look.result.album.page_new and str(look.result.festival_look.text).contains("纪念页") and st.joined and st.looked and not st.record.has("item_id") and not st.record.has("score"),"looking at the stalls opens the memorial page, counts as attending, and scores nothing")
	check(s._festivals_attended(s._snapshot()).has("festival.autumn_harvest"),"looking counts toward 节令篇")
	reject(s,"festival_point",{"point":"look","choice":0},"looking once a year")
	fixture_resources(s,int(s.view().money),[{"id":"pumpkin","quantity":1,"quality":0}])
	var money=int(s.view().money)
	var joined=run(s,"festival_join",{"item_id":"pumpkin","quality":0})
	check(int(s.view().money)==money and s._quantity("pumpkin")==1,"harvest festival pays no prize money (design source: 0), exhibit kept")
	check(joined.result.exhibit.item_id=="pumpkin","exhibit recorded")
	# 2026-11-10 照原件评分：没有收获记录的南瓜（品质 0）得 0 分，只展示不评档；一年一次。纪念页看展台时已经记了，不再记一次。
	check(int(joined.result.exhibit.score)==0 and int(joined.result.exhibit.place)==5 and not joined.result.has("album"),"a bought crop scores 0, is shown without a tier, and the memorial page is not added twice")
	check(s.festival_status().looked and s._snapshot().festivals.filter(func(v): return int(v)==28*2+8).size()==1,"the exhibit keeps the look and the day is counted once")
	reject(s,"festival_point",{"point":"look","choice":0},"no looking after exhibiting")
	check(int(s.festival_status().record.score)==0 and s.festival_status().joined,"this year's exhibit is on record")
	reject(s,"festival_join",{"item_id":"pumpkin","quality":0},"one exhibit a year")

func test_bug_cup() -> void:
	var s=new_session(); var bug=""
	# 捕虫成败随存档随机（交接说明“已知的坑”第 6 条）：头一天没抓到成虫就睡一觉再抓，最多试 5 天。
	for attempt in 5:
		for point in s.view().capture_points:
			if bug=="" and point.available:
				goto(s,point.area,Map.capture_spot(point.id))
				var got=s.command("capture",{"point_id":point.id})
				if got.get("ok",false) and got.result.has("insect_id") and s._snapshot().insects.bugs[got.result.insect_id].adult: bug=got.result.insect_id
		if bug!="": break
		home(s); run(s,"sleep")
	check(bug!="","caught an insect for the tournament")
	goto(s,"shop_street",Vector2(720,688))
	reject(s,"battle_start",{"insect_id":bug,"trainer_id":"bug_cup"},"no tournament before summer 6")
	to_day(s,28+6)
	to_minute(s,600)
	at_venue(s)
	check(s.festival_status().id=="bug_cup" and s.festival_status().name=="夏斗虫大会" and s.festival_status().open,"夏斗虫大会 open on summer 6")
	reject(s,"festival_join",{"item_id":"","quality":0},"the tournament is entered by battling")
	# 大会观赛（2026-11-10）：第一轮别人那三场都能看；只看不结算；第一次看完记纪念页，只记一次。
	var cup_view: Dictionary=s.festival_status().get("cup",{})
	check(cup_view.get("watch",[]).size()==3 and str(cup_view.get("watch_host",""))=="藤野宗平" and int(cup_view.get("placing",-1))==0 and int(cup_view.watch[0].round)==1 and not cup_view.watch[0].decided,"round one has three other bouts to watch, hosted by the mayor")
	var rev=s.ledger.resource_snapshot().revision; var w=s.cup_watch(0)
	check(w.get("ok",false) and str(w.intro[0]).begins_with("藤野宗平：第 1 轮头阵") and w.names.size()==2 and s.ledger.resource_snapshot().revision==rev,"watching a cup bout does not touch the save")
	check(str(s.cup_watch(3).get("error",""))=="unknown_bout" and s.cup_watch(1).get("ok",false) and int(s.cup_watch(0).seed)==int(w.seed),"only the listed bouts; the same bout replays the same way")
	var ring=s.Arena.new()
	check(ring.configure(w.left,w.right,s.Config.arena(),int(w.seed)).ok,"the watched bout runs in the arena")
	while ring.snapshot().result.is_empty(): ring.advance(0.5)
	check(str(s.watch_commentary(ring.snapshot(),w.names,str(w.host)).lines[0]).begins_with("藤野宗平："),"the mayor comments after the bout")
	var seen=s.command("festival_point",{"point":"cup_watch","choice":0})
	check(seen.get("ok",false) and seen.result.get("album",{}).get("page_new",false) and int(s._snapshot().festival_album["festival.summer_insect_tournament"].first)==1,"watching one bout earns the memorial page")
	var seen2=s.command("festival_point",{"point":"cup_watch","choice":1})
	check(seen2.get("ok",false) and not seen2.result.has("album"),"the memorial page is recorded once")
	reject(s,"festival_point",{"point":"cup_watch","choice":3},"no such bout")
	if bug=="": return
	reject(s,"battle_start",{"insect_id":bug,"trainer_id":"bug_cup","wager_id":bug},"no wagers at the tournament")
	var started=s.command("battle_start",{"insect_id":bug,"trainer_id":"bug_cup"})
	check(started.get("ok",false) and started.result.trainer.level==8,"first round: Xiaolin's level 8 cricket")
	if not started.get("ok",false): return
	for step in 3000:
		if not s.battle_arena.snapshot().result.is_empty(): break
		s.battle_arena.advance(0.1)
	check(s.command("battle_finish",{"session_id":started.session_id}).get("ok",false),"tournament battle finishes")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_spring_circus()
	test_harvest_festival()
	test_bug_cup()
	print("Clear farm festival: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
