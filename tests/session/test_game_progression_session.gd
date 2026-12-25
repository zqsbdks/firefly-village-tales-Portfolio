extends SceneTree
const Catch=preload("res://tests/support/game_test_insects.gd")
const Trade=preload("res://tests/support/game_test_trade.gd")
const Session=preload("res://runtime/game_session.gd")
const Config=preload("res://runtime/game_config.gd")
var checks=0
var failures=0
var serial=0
var folder="user://gg_progression_session_%d_%s" % [OS.get_process_id(),Crypto.new().generate_random_bytes(8).hex_encode()]
func check(value: bool,label: String):
	checks+=1
	if not value: failures+=1; push_error(label)
func fresh():
	serial+=1; var s=Session.new(); s.autosave_path=folder+"/auto_%d.json" % serial
	check(s.new_game().ok,"new progress session")
	fixture(s,func(doc): doc.state.domains.game.farm.seed="71")
	return s
func run(s,action,args={}):
	var r=Trade.command(s,action,args); check(r.get("ok",false),action+" "+str(r)); return r
func request(s,args: Dictionary,label: String) -> Dictionary:
	var a=args.duplicate(true); a["operation_id"]=label; a["request_seq"]=s.view().next_request_seq; a["save_id"]=s.view().save_id; return a
func xp(s,skill: String) -> int:
	for entry in s.view().progression.skills:
		if entry.id==skill: return entry.xp
	return -1
func record(s,id: String) -> Dictionary:
	for entry in s.view().progression.catalog:
		if entry.id==id: return entry
	return {}
func reject(s,action,args,label):
	var before=s.ledger.to_json()
	check(not s.command(action,args).ok,label+" rejected")
	check(s.ledger.to_json()==before,label+" atomic")
func fixture(s,patch: Callable):
	var doc=JSON.parse_string(s.ledger.to_json()); patch.call(doc)
	var candidate=s._ledger(); check(candidate.load_json(JSON.stringify(doc)).ok,"fixture valid ledger"); s.ledger=candidate
func packed(s):
	fixture(s,func(doc):
		doc.state.slots=[]
		for i in 48: doc.state.slots.append({"id":"turnip_seed","quantity":99,"quality":0}))
func catch_fish(s,target:String="") -> String:
	if target!="":
		# Predict only the next host-local cast; actual inert commands advance identity.
		for attempt in 128:
			Trade.Fish.prepare(s);var d=s._domains(s._snapshot())
			var prepared=Session.FarmFishing.prepare_context(s._fishing_host_context(d.clock,"farm_pond"),s._save_id,int(s.ledger.resource_snapshot().committed_seq)+1)
			if prepared.ok and prepared.context.encounter.species_id==target:break
			check(s.command("animal_grazing",{"enabled":false}).ok,"real command advances next cast identity")
	var start=run(s,"fish_start")
	for i in 1000:
		if s.fishing_session.snapshot().state=="BITE": break
		s.fishing_session.advance(.01)
	s.fishing_session.pull_hook()
	for i in 3000:
		var f=s.fishing_session.snapshot()
		if f.state=="TERMINAL": break
		var pull=f.tension<.60
		s.fishing_session.advance(.01,pull and f.swim_direction>=0,pull and f.swim_direction<0)
	check(s.fishing_session.snapshot().result.get("caught",false),"real caught receipt")
	return start.session_id
func write_save(path: String,envelope: Dictionary):
	var f=FileAccess.open(path,FileAccess.WRITE); f.store_string(JSON.stringify(envelope)); f.close()
func mutate_save(source: String,target: String,patch: Callable):
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(source)); var payload=JSON.parse_string(envelope.payload)
	patch.call(payload.state.domains.game)
	envelope.payload=JSON.stringify(payload); envelope.checksum=envelope.payload.sha256_text(); write_save(target,envelope)
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	var s=fresh(); var view=s.view().progression
	check(view.day==1 and view.skills.size()==7 and view.catalog.is_empty(),"initial seven skills and day1")
	check(view.provisional and not view.bonuses_active and not view.temple_available and not view.talents_available,"unsupported progression honestly locked")
	check(s._snapshot().progression.last_parent_seq==1,"initial progression in initial ledger sequence")
	for action in ["award_xp","observation","temple_repair","visit_altar","choose_talent"]: reject(s,action,{"xp":99999,"facts":{"chronicle_complete":1}},"no public reward or ending intent")
	for id in ["plot_01","plot_02"]:
		run(s,"till",{"plot_id":id}); run(s,"sow",{"plot_id":id})
	check(xp(s,"farming")==6,"real till1 and sow2 each")
	var water=request(s,{"plot_id":"plot_01"},"one_water")
	run(s,"water",water); var old_xp=xp(s,"farming"); var progress=s._snapshot().progression
	check(s.command("water",water).get("replayed",false) and xp(s,"farming")==old_xp,"outer replay intercepts observer")
	for i in 6: run(s,"water",{"plot_id":"plot_01"})
	check(xp(s,"farming")==old_xp and Session.Ledger._encode(s._snapshot().progression)==Session.Ledger._encode(progress),"same-day watered no-op grants zero XP/history")
	reject(s,"sow",{"plot_id":"plot_01"},"failed farm mutation no xp")
	for i in 4:
		for id in ["plot_01","plot_02"]: run(s,"water",{"plot_id":id})
		run(s,"sleep")
	var skill_before=xp(s,"farming")
	for id in ["plot_01","plot_02"]: run(s,"harvest",{"plot_id":id})
	check(xp(s,"farming")==skill_before+10 and record(s,"turnip").count==2,"crop results award actual harvest XP and catalog")
	check(s.view().progression.diary.today.size()==1,"same-day harvest diary deduplicated")
	# Actual inventory-backed partial practice delivery, reward only on explicit claim.
	var accept=request(s,{"quest_id":"practice_turnips"},"accept_turnips")
	var instance=run(s,"quest_accept",accept).instance_id
	check(instance=="quest:%d" % accept.request_seq,"host quest instance")
	reject(s,"quest_accept",{"quest_id":"practice_turnips","instance_id":"fake"},"cannot supply quest instance")
	reject(s,"quest_accept",{"quest_id":"sample_delivery"},"sample config not silently imported")
	reject(s,"quest_claim",{"instance_id":instance},"unfinished practice claim")
	var turnips_before=s._quantity("turnip")
	var deliver=request(s,{"instance_id":instance,"item_id":"turnip","quantity":1},"partial_turnips")
	run(s,"quest_deliver",deliver)
	var before=s.ledger.to_json()
	check(s.command("quest_deliver",deliver).get("replayed",false) and s.ledger.to_json()==before,"delivery replay no second item cost")
	reject(s,"quest_deliver",{"instance_id":instance,"item_id":"turnip","quantity":2},"overdelivery")
	reject(s,"quest_deliver",{"instance_id":instance,"item_id":"turnip","quantity":"1"},"delivery strict integer")
	run(s,"quest_deliver",{"instance_id":instance,"item_id":"turnip","quantity":1})
	check(s._quantity("turnip")==turnips_before-2 and s.view().progression.quests[0].can_claim,"delivered resources reflected")
	packed(s); var money=s.view().money
	var claim=request(s,{"instance_id":instance},"claim_turnips")
	reject(s,"quest_claim",claim,"fullbag claim")
	check(s.view().money==money and s.view().progression.quests[0].can_claim,"fullbag neither reward money nor claimed flag")
	run(s,"ship",{"item_id":"turnip_seed","quantity":99})
	claim=request(s,{"instance_id":instance},"claim_turnips_retry")
	money=s.view().money; run(s,"quest_claim",claim)
	check(s.view().money==money+80 and s._quantity("hay")==1,"configured provisional80G+hay reward")
	before=s.ledger.to_json()
	check(s.command("quest_claim",claim).get("replayed",false) and s.ledger.to_json()==before,"claim exact replay no reward")
	reject(s,"quest_claim",{"instance_id":instance},"claim fresh sequence still closed")
	# Actual capture UID drives source species catalog, not caller-provided species/rank.
	var insects=fresh(); var caught=run(insects,"capture")
	var species=insects._snapshot().insects.bugs[caught.insect_id].species
	var insect_base_xp=5+5*int(Config.progression().species[species].rank)
	check(species!="cricket" and xp(insects,"catching")==insect_base_xp+20 and record(insects,species).count==1,"首次捕虫按已确认星级给经验并加首次登记奖励")
	check(Catch.capture(insects,species).ok,"repeat actual same source species")
	check(xp(insects,"catching")==2*insect_base_xp+20 and record(insects,species).count==2,"重复捕获保留星级经验，不重复发首次登记奖励")
	run(insects,"feed",{"insect_id":caught.insect_id})
	check(xp(insects,"raising")==2,"actual feed XP")
	reject(insects,"feed",{"insect_id":caught.insect_id},"same-day insect feed no duplicate xp")
	check(xp(insects,"raising")==2,"failed feeding retains xp")
	# Fish species/quality from live terminal, unmeasured length never invented.
	var fish=fresh(); var sid=catch_fish(fish,"fish"); var perfect=fish.fishing_session.snapshot().result.perfect
	packed(fish)
	reject(fish,"fish_finish",{"session_id":sid},"fullbag fish no XP/catalog")
	check(xp(fish,"fishing")==0 and record(fish,"fish").is_empty(),"blocked fish observation rolled back")
	fixture(fish,func(doc): doc.state.slots.pop_back())
	var fish_receipt=request(fish,{"session_id":sid},"real_carp")
	run(fish,"fish_finish",fish_receipt)
	var fish_base_xp=5+5*int(Config.progression().species.fish.rank)
	check(xp(fish,"fishing")==fish_base_xp+(10 if perfect else 0),"钓鱼按已确认难度星给经验，完美钓获另加10")
	check(record(fish,"fish").count==1 and record(fish,"fish").best_size==0 and not record(fish,"fish").size_known,"fish catalog explicitly unmeasured")
	before=fish.ledger.to_json()
	check(fish.command("fish_finish",fish_receipt).get("replayed",false) and fish.ledger.to_json()==before,"fish replay no XP duplication")
	var carp_instance=run(fish,"quest_accept",{"quest_id":"practice_carp"}).instance_id
	check(fish.view().progression.quests[0].can_claim,"collection condition derived from real species catalog")
	run(fish,"ship",{"item_id":"turnip_seed","quantity":99})
	run(fish,"quest_claim",{"instance_id":carp_instance})
	reject(fish,"quest_accept",{"quest_id":"practice_carp"},"collection only once")
	# Fullbag discard never grants observations.
	var abandoned=fresh(); sid=catch_fish(abandoned)
	run(abandoned,"activity_discard",{"session_id":sid})
	check(xp(abandoned,"fishing")==0 and abandoned.view().progression.catalog.is_empty(),"discard not a recorded catch")
	# Real animal events: care separate3, collection5, untouched-hen collection8.
	var animals=fresh(); run(animals,"ship",{"item_id":"peach_sapling"}); run(animals,"sleep")
	var hen=run(animals,"animal_buy",{"species":"chicken"}).animal_id
	run(animals,"animal_grazing",{"enabled":false}); run(animals,"animal_feed",{"quantity":3})
	check(xp(animals,"ranching")==0,"purchase/feed deposit not made-up XP events")
	run(animals,"animal_care",{"animal_id":hen}); check(xp(animals,"ranching")==3,"care actual3XP")
	reject(animals,"animal_care",{"animal_id":hen},"care duplicated")
	run(animals,"sleep"); run(animals,"animal_collect",{"animal_id":hen})
	check(xp(animals,"ranching")==11 and record(animals,"egg").count==1,"product plus fresh touch bundled8XP")
	run(animals,"sleep"); run(animals,"animal_care",{"animal_id":hen})
	packed(animals); var ranching=xp(animals,"ranching")
	reject(animals,"animal_collect",{"animal_id":hen},"fullbag animal observation rollback")
	check(xp(animals,"ranching")==ranching and record(animals,"egg").count==1,"blocked animal noXP/catalog")
	run(animals,"ship",{"item_id":"turnip_seed","quantity":99}); run(animals,"animal_collect",{"animal_id":hen})
	check(xp(animals,"ranching")==ranching+5 and record(animals,"egg").count==2,"already cared collect only5XP")
	# Day close and automatic day end are the same atomic progression transaction.
	before=animals.ledger.to_json(); var pages=animals.view().progression.diary.pages.size()
	animals.autosave_path=folder+"/missing/auto.json"
	check(not animals.command("sleep").ok and animals.ledger.to_json()==before,"diary close rolls back with failed save")
	check(animals.view().progression.diary.pages.size()==pages,"no early diary page")
	animals.autosave_path=folder+"/recovery.json"; run(animals,"sleep")
	check(animals.view().progression.diary.pages.size()==pages+1 and animals.view().progression.day==animals.view().day,"diary close and day advance together")
	check(animals.advance_time(1200).ok and animals.view().progression.day==animals.view().day,"automatic26h closes diary and advances")
	# Persisted domain mandatory, bounded tail, retired parent receipts remain retired.
	run(s,"ship",{"item_id":"turnip_seed","quantity":99})
	for i in 80: run(s,"buy" if i%2==0 else "ship",{"item_id":"bait","quantity":1})
	check(s._snapshot().progression.progress.tail.size()<=32 and s._snapshot().commands.size()<=64,"separate bounded host/domain tails")
	check(s.command("quest_claim",claim).get("error")=="request_retired","retired claim never replans")
	var path=folder+"/progression.json"; check(s.save_game(path).ok,"progression save")
	var loaded=Session.new(); check(loaded.load_game(path).ok,"progression load")
	check(Session.Ledger._encode(s.view().progression)==Session.Ledger._encode(loaded.view().progression),"complete progression projection roundtrip")
	reject(loaded,"quest_claim",{"instance_id":instance},"claimed after restart")
	var bad=folder+"/bad.json"; before=loaded.ledger.to_json()
	for patch in [func(g): g.erase("progression"),func(g): g.progression.last_parent_seq=999999,func(g): g.progression.save_id="foreign",func(g): g.progression.progress.tail[0].cost.money=999]:
		mutate_save(path,bad,patch)
		check(not loaded.load_game(bad).ok and loaded.ledger.to_json()==before,"invalid progression save atomic reject")
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(path)); envelope.version=3; write_save(bad,envelope)
	check(loaded.load_game(bad).get("error")=="unsupported_save_version" and loaded.ledger.to_json()==before,"v3 pre-progression save explicitly rejected")
	# Structurally legitimate adapter state still cannot unlock host-unavailable story.
	var domains=s._domains(s._snapshot())
	var forbidden=domains.progression.plan_intent(s._snapshot().progression,int(s.ledger.snapshot().committed_seq),{"action":"temple_repair","id":"ruin_01"},{"day":s.view().day,"trial":{"max_depth":100}})
	check(forbidden.ok,"valid adapter-only forbidden-state fixture")
	if forbidden.ok:
		mutate_save(path,bad,func(g): g.progression=forbidden.candidate)
		check(loaded.load_game(bad).get("error")=="unsupported_progression_state" and loaded.ledger.to_json()==before,"host forbids legitimate-looking unimplemented temple state")
	# 系统-02：两件委托编号跨位数（个位数接一件、两位数接一件），交一半后存档读档，委托列表内容和先后都不变。
	var order=fresh(); var first=run(order,"quest_accept",{"quest_id":"practice_turnips"}).instance_id
	while int(order.ledger.snapshot().committed_seq)<12: run(order,"animal_grazing",{"enabled":false})
	var second=run(order,"quest_accept",{"quest_id":"practice_carp"}).instance_id
	check(first.get_slice(":",1).length()==1 and second.get_slice(":",1).length()==2,"quest instances cross a digit boundary %s %s" % [first,second])
	packed(order); fixture(order,func(doc): doc.state.slots[0]={"id":"turnip","quantity":5,"quality":0})
	run(order,"quest_deliver",{"instance_id":first,"item_id":"turnip","quantity":1})
	# 委托进了检查点才会在存档文本里被排序（尾部重放保持先后），多睡几晚（每晚两条进度事件）把它们推进检查点。
	for i in 60:
		if order._snapshot().progression.progress.checkpoint.view.quests.size()==2: break
		run(order,"sleep")
	check(order._snapshot().progression.progress.checkpoint.view.quests.size()==2,"quests folded into checkpoint")
	var order_path=folder+"/quest_order.json"; check(order.save_game(order_path).ok,"quest order save")
	var order_loaded=Session.new(); check(order_loaded.load_game(order_path).ok,"quest order load")
	var listed=func(t): return t.view().progression.quests.map(func(q): return [q.instance_id,q.delivered])
	check(JSON.stringify(listed.call(order))==JSON.stringify(listed.call(order_loaded)),"quest board identical after reload %s / %s" % [listed.call(order),listed.call(order_loaded)])
	check(listed.call(order)[0][0]==first,"quests listed in acceptance order")
	# Deadline is real days, no rewards after expiry.
	var expired=fresh(); var exp=run(expired,"quest_accept",{"quest_id":"practice_turnips"}).instance_id
	for i in 8: run(expired,"sleep")
	check(expired.view().progression.quests[0].expired,"practice deadline visible")
	reject(expired,"quest_deliver",{"instance_id":exp,"item_id":"turnip","quantity":1},"expired delivery")
	reject(expired,"quest_claim",{"instance_id":exp},"expired claim")
	print("GAME_PROGRESSION_SESSION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
