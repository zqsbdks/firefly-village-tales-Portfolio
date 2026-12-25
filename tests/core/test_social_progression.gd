extends SceneTree
## 好感进度：每 100 点一心；一般村民最多 10 心；可结婚对象 10 心交往、交往中最多 14 心、14 心求婚、婚后最多 20 心（NPC V4.1）；
## 奇数心心愿（没完成停在这一心），偶数心剧情；赠礼每周 2 次；旧档（版本 1、2）与退役角色读档迁移。
const Social = preload("res://core/social_progression.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func config(policy: String = "bank") -> Dictionary:
	var wishes := {}
	for n in [1,3,5,7,9,11,13,15,17,19]: wishes[str(n)] = {"crop_delivered": 2}
	return {"overflow_policy":policy,"loss_policy":"bank_first","dating_item":"test_bracelet","proposal_item":"test_ring","rounding":"floor","quality":{"normal":1.0,"silver":1.15,"gold":1.3},"npcs":{"mira":{"romance":true,"birthday":1,"preferences":{"flower":"love","trash":"hate"},"wishes":wishes},"smith":{"romance":false,"birthday":28,"preferences":{"flower":"love"},"wishes":wishes}}}
func daily(d, day: int, stars: Array) -> void:
	check(d.advance_day(day).ok,"progress day %d" % day)
	for id in ["mira","smith"]:
		d.talk(id); d.gift(id,"flower")
		for star in Social.gates(id=="mira"):
			if d.status(id).npc.points >= star*100: d.complete_wish(id,star,{"crop_delivered":2})
## 第 3、4 版：每天 1 次、每周 2 次赠礼，旧档按天赠礼换算、旧交往 15 星退到 14 心、退役角色归档、新角色补建；第 3 版补 gift_day。
func test_version3_migration() -> void:
	var w = Social.new(); w.configure(config())
	check(w.gift("smith","flower").ok,"first gift of the week")
	var same = w.gift("smith","flower")
	check(not same.ok and same.error=="gift_daily_limit" and w.gift_block("smith")=="gift_daily_limit","one gift a day")
	w.advance_day(2)
	check(w.gift_block("smith")=="" and w.gift("smith","flower").ok,"two gifts a week on different days")
	w.advance_day(3)
	var b = w.snapshot()
	var third = w.gift("smith","flower")
	check(not third.ok and third.error=="gift_weekly_limit" and w.snapshot()==b,"a third gift that week is refused atomically")
	for day in range(4,9): w.advance_day(day)
	check(w.gifts_left("smith")==2,"a new week resets the allowance")
	var v2 = {"version":2,"day":20,"npcs":{}}
	for id in ["mira","smith"]: v2.npcs[id]={"points":0,"bank":0,"relationship":"single","talk_day":0,"gift_day":0,"proposal_day":0,"wedding_day":0,"wishes":[],"stories":[]}
	v2.npcs.mira.merge({"points":1500,"relationship":"dating","gift_day":20,"wishes":[1,3,5,7,9,11,13,15],"stories":[2,4]},true)
	v2.npcs["old_mayor"]={"points":300,"bank":0,"relationship":"single","talk_day":3,"gift_day":0,"proposal_day":0,"wedding_day":0,"wishes":[1],"stories":[2]}
	var cfg = config(); cfg.retired = ["old_mayor"]; cfg.npcs["newcomer"] = cfg.npcs.smith.duplicate(true)
	var m = Social.new(); m.configure(cfg,20)
	check(m.restore(JSON.parse_string(JSON.stringify(v2)),20).ok,"a version 2 save with a retired villager loads")
	var mira = m.snapshot().npcs.mira
	check(mira.points==1400 and mira.bank==100 and not 15 in mira.wishes and mira.relationship=="dating","old dating above fourteen hearts banks the excess and reopens the 15-heart wish")
	check(mira.gift_week==Social.week_of(20) and mira.gift_count==1 and m.gifts_left("mira")==1 and mira.gift_day==20 and m.gift_block("mira")=="gift_daily_limit","an old same-day gift counts toward this week and today")
	check(m.snapshot().retired.old_mayor.points==300 and not m.snapshot().npcs.has("old_mayor"),"the retired villager is archived, not merged")
	check(m.snapshot().npcs.newcomer.points==0 and m.snapshot().version==4,"a new villager starts fresh")
	var again = Social.new(); again.configure(cfg,20)
	check(again.restore(JSON.parse_string(JSON.stringify(m.snapshot())),20).ok and again.snapshot()==m.snapshot(),"version 4 round trip keeps the archive")
	var v3 = JSON.parse_string(JSON.stringify(m.snapshot())); v3.version = 3
	for id in v3.npcs: v3.npcs[id].erase("gift_day")
	var up = Social.new(); up.configure(cfg,20)
	check(up.restore(v3,20).ok and up.snapshot().version==4 and up.snapshot().npcs.mira.gift_day==0 and up.snapshot().npcs.mira.gift_count==1,"a version 3 save loads with an empty gift day and keeps the weekly count")
	var v3_extra = v3.duplicate(true); v3_extra.npcs.mira["gift_day"] = 0
	check(not Social.new().restore(v3_extra,20).ok and not up.restore(v3_extra,20).ok,"a version 3 save with version 4 fields is refused")
	var stranger = v2.duplicate(true); stranger.npcs["who"] = stranger.npcs.old_mayor.duplicate(true)
	check(not Social.new().restore(stranger,20).ok,"unconfigured restore refused")
	var strict = Social.new(); strict.configure(cfg,20)
	check(strict.restore(JSON.parse_string(JSON.stringify(stranger)),20).error=="unknown_saved_npc","an unknown saved villager is refused")

func _init() -> void:
	var d = Social.new()
	check(d.configure(config()).ok,"configure")
	check(not d.configure(config()).ok,"one configure")
	check(Social.gates(false)==[1,3,5,7,9] and Social.gates(true).size()==10 and Social.gates(true)[-1]==19,"wishes sit on odd stars")
	check(d.gift("mira","flower","gold").gain == 312,"birthday quality")
	check(d.gift_block("mira")=="gift_daily_limit","one gift a day, birthday included")
	check(d.status("mira").npc.points == 100 and d.status("mira").npc.bank == 212,"the 1-star wish holds friendship and banks the rest")
	var before = d.snapshot()
	check(d.gifts_left("mira")==2,"a birthday gift does not use the weekly two")
	check(not d.complete_wish("mira",1,{"crop_delivered":1}).ok and before == d.snapshot(),"wish unmet atomic")
	check(not d.complete_wish("mira",2,{"crop_delivered":2}).ok,"even stars have no wish")
	check(d.complete_wish("mira",1,{"crop_delivered":2}).ok,"wish fulfilled")
	check(d.status("mira").npc.points == 300 and d.status("mira").npc.bank == 12,"bank released up to the next wish star")
	check(not d.complete_wish("mira",1,{"crop_delivered":2}).ok,"wish duplicate")
	var first = d.talk("mira")
	check(first.gain==20,"talk gain")
	check(d.talk("mira").gain==0,"talk daily cap")
	var stories := [first.story_event]
	for i in range(8):
		var e: String = d.talk("mira").story_event
		if not e.is_empty(): check(not e in stories,"story no duplicate"); stories.append(e)
	check(stories==["story:mira:2"],"stories only on even stars "+str(stories))
	before = d.snapshot()
	check(not d.advance_day(3).ok and d.snapshot()==before,"skip rejected")
	check(d.advance_day(1).already_applied and d.snapshot()==before,"day duplicate")
	check(d.advance_day(2).ok,"day advances")
	check(d.gift("mira","trash").gain==-40,"the worst tier costs 40")
	check(not d.start_dating("mira").ok,"dating gate")
	# 一般村民 10 星封顶；可结婚对象 10 星（并完成 9 星心愿）才能交往，交往中最多 15 星。
	var day := 3
	while day < 40 and d.status("mira").npc.relationship == "single":
		daily(d,day,[1,3,5,7,9])
		if 9 in d.status("mira").npc.wishes and d.status("mira").npc.points >= 1000: check(d.start_dating("mira").ok,"dating at ten stars")
		day += 1
	check(d.status("mira").npc.relationship=="dating","dating unlocked")
	while day < 80 and d.status("mira").npc.points < 1400:
		daily(d,day,[11,13]); day += 1
	check(d.status("mira").npc.points==1400 and 13 in d.status("mira").npc.wishes and not 15 in d.status("mira").npc.wishes,"dating tops out at fourteen hearts")
	check(not d.complete_wish("mira",15,{"crop_delivered":2}).ok,"the 15-heart wish waits for the wedding")
	check(d.status("smith").npc.points==1000 and d.status("smith").cap==1000,"an ordinary villager tops out at ten stars")
	check(not d.complete_wish("mira",17,{"crop_delivered":2}).ok,"post-marriage wishes wait for the wedding")
	var due: int = d.propose("mira").wedding_due
	check(due==day-1+3,"proposal at fourteen hearts, wedding three days later")
	check(not d.propose("mira").ok,"proposal once")
	check(d.advance_day(day).events.is_empty(),"no early wedding1")
	check(d.advance_day(day+1).events.is_empty(),"no early wedding2")
	check(d.advance_day(day+2).events==["wedding:mira"],"wedding exact day")
	check(d.advance_day(day+2).events.is_empty(),"wedding once")
	day += 3
	for i in range(10):
		daily(d,day,[17,19]); day += 1
	check(16 in d.status("mira").npc.stories,"the 16-star story comes a week after the wedding")
	check(not 18 in d.status("mira").npc.stories,"the 18-star story waits 28 days")
	check(d.status("mira").cap==2000 or d.status("mira").npc.points<=2000,"married tops out at twenty stars")
	var save: Dictionary = JSON.parse_string(JSON.stringify(d.snapshot()))
	var restored = Social.new(); restored.configure(config())
	check(restored.restore(save,day-1).ok,"json round trip")
	check(restored.snapshot()==d.snapshot(),"json equality")
	before = restored.snapshot()
	for bad in [null,[],{}, {"version":99,"day":day-1,"npcs":{}}]:
		check(not restored.restore(bad,day-1).ok and restored.snapshot()==before,"bad header atomic")
	var bad: Dictionary = save.duplicate(true); bad.npcs.mira.points=NAN
	check(not restored.restore(bad,day-1).ok and restored.snapshot()==before,"NaN rejected")
	bad=save.duplicate(true); bad.npcs.mira.stories.append(18)
	check(not restored.restore(bad,day-1).ok,"early story forged")
	bad=save.duplicate(true); bad.npcs.mira.stories.append(3)
	check(not restored.restore(bad,day-1).ok,"odd story forged")
	bad=save.duplicate(true); bad.npcs.mira.wishes.remove_at(0)
	check(not restored.restore(bad,day-1).ok,"wish history gap")
	bad=save.duplicate(true); bad.npcs.mira.stories.remove_at(0)
	check(not restored.restore(bad,day-1).ok,"story history gap")
	bad=save.duplicate(true); bad.npcs.smith.relationship="married"
	check(not restored.restore(bad,day-1).ok,"nonromance forged")
	check(not restored.restore(save,day-2).ok,"host date mismatch")
	check(not restored.complete_wish("missing",1,{}).ok,"unknown NPC")
	check(not restored.gift("mira","flower","bad").ok,"bad quality")
	# 旧档（版本 1）：2/4/6/8/10 星心愿挪到 1/3/5/7/9 星，剧情只留偶数星。
	var legacy = Social.new(); legacy.configure(config())
	var old_save: Dictionary = legacy.snapshot()
	old_save.version = 1
	old_save.erase("retired")
	for id in old_save.npcs:
		old_save.npcs[id].erase("gift_week"); old_save.npcs[id].erase("gift_count"); old_save.npcs[id]["gift_day"] = 0
	old_save.npcs.smith.points = 450; old_save.npcs.smith.wishes = [2,4]; old_save.npcs.smith.stories = [1,2,3,4]
	check(legacy.restore(JSON.parse_string(JSON.stringify(old_save)),1).ok,"an old save loads")
	check(legacy.snapshot().npcs.smith.wishes==[1,3] and legacy.snapshot().npcs.smith.stories==[2,4] and legacy.snapshot().version==4,"old wishes and stories move to the new stars")
	test_version3_migration()
	var discarded = Social.new(); discarded.configure(config("discard")); discarded.gift("mira","flower","gold")
	check(discarded.status("mira").npc.points==100 and discarded.status("mira").npc.bank==0,"explicit discard")
	for mutant in [{}, {"overflow_policy":"guess"}, {"overflow_policy":"bank","rounding":"floor","npcs":{"x":7},"quality":{"normal":1}}]:
		check(not Social.valid_config(mutant),"invalid config")
	# Last representable wedding succeeds; later proposals and impossible engagements are atomic failures.
	for start_day in [999997,999998,999999,1000000]:
		var edge = Social.new()
		check(edge.configure(config(),start_day).ok,"date edge configure")
		var edge_save = edge.snapshot()
		edge_save.npcs.mira.points = 1400
		edge_save.npcs.mira.wishes = [1,3,5,7,9,11,13]
		edge_save.npcs.mira.relationship = "dating"
		check(edge.restore(JSON.parse_string(JSON.stringify(edge_save)),start_day).ok,"date edge dating restore")
		var edge_before = edge.snapshot()
		var proposal = edge.propose("mira")
		if start_day == 999997:
			check(proposal.ok and proposal.wedding_due == 1000000,"last reachable wedding accepted")
			check(edge.advance_day(999998).events.is_empty() and edge.advance_day(999999).events.is_empty(),"edge wedding not early")
			check(edge.advance_day(1000000).events == ["wedding:mira"],"edge wedding exact supported limit")
		else:
			check(not proposal.ok and proposal.error == "wedding_date_out_of_range" and not proposal.has("cost") and edge.snapshot() == edge_before,"unreachable proposal rejected without cost or state change")
	# Optional birthday switch: missing preserves old behavior, false is truly unknown.
	var unknown_config=config(); unknown_config.npcs.mira.birthday_enabled=false
	check(Social.valid_config(unknown_config),"disabled birthday config valid")
	var unknown=Social.new(); check(unknown.configure(unknown_config).ok,"disabled birthday configure")
	check(unknown.gift("mira","flower","gold").gain==104,"disabled birthday preserves quality but no triple")
	for invalid_flag in [null,0,1,"false",[]]:
		var malformed=config(); malformed.npcs.mira.birthday_enabled=invalid_flag
		check(not Social.valid_config(malformed),"birthday switch strictly boolean")
	test_gift_rules()
	print("SOCIAL_PROGRESSION checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

## 2026-11-09：全村通用的档位（个人的优先，再看通用，再是一般）；生日那天就算这周送满两次也能送一次（×3），当天仍只一次。
func test_gift_rules() -> void:
	var uc = config(); uc.universal = {"pie":"love","trash":"like","stone":"dislike"}
	check(Social.valid_config(uc),"village-wide tastes config valid")
	var u = Social.new(); u.configure(uc, 2)
	check(u.preference("mira","pie")=="love" and u.preference("mira","trash")=="hate" and u.preference("mira","rock")=="neutral","personal tastes beat village-wide ones, then neutral")
	check(u.gift("smith","pie").gain==80 and u.gift("mira","stone").gain==-20,"village-wide tastes count (love +80, dislike -20)")
	var bad_u = config(); bad_u.universal = {"pie":"adore"}
	check(not Social.valid_config(bad_u),"village-wide tastes use the five tiers")
	var bd = Social.new(); bd.configure(config(), 22)
	check(bd.gift("smith","flower").ok,"a gift on day 22")
	bd.advance_day(23)
	check(bd.gift("smith","flower").ok,"a second gift that week")
	for day in range(24,29): bd.advance_day(day)
	check(bd.gifts_left("smith")==0 and bd.gift_block("smith")=="","on the birthday a used-up week does not block")
	var cake = bd.gift("smith","flower")
	check(cake.ok and cake.birthday and cake.tier=="love" and cake.gain==240,"the birthday gift triples")
	check(bd.gift_block("smith")=="gift_daily_limit" and bd.gifts_left("smith")==0,"still one gift a day on the birthday, the week untouched")
