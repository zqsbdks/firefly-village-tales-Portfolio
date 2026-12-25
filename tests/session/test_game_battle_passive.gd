extends SceneTree
## Natural host route: no injected identity, resources, species, age or cultivation.
const S=preload("res://runtime/game_session.gd")
const C=preload("res://runtime/game_config.gd")
const I=preload("res://runtime/game_insect_life.gd")
const Catalog=preload("res://runtime/insect_ecology_catalog.gd")
const L=preload("res://core/inventory_ledger.gd")
var checks=0
var failures=0
var serial=0
var folder="user://gg_battle_passive_host_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;printerr("FAIL: "+label)
func encoded(value)->String:return L._encode(value)
func fresh():
	serial+=1;var s=S.new();check(s.new_game().ok,"actual random new game");s.autosave_path=folder+"/auto%d.json"%serial;return s
func from_save(path:String):
	var s=fresh();check(s.load_game(path).ok,"load actual saved route");return s
func bug(s,id:String)->Dictionary:
	for entry in s.view().insects:
		if entry.id==id:return entry
	return {}
func request(s,args:Dictionary,label:String)->Dictionary:
	var out=args.duplicate(true);out.operation_id=label;out.request_seq=s.view().next_request_seq;out.save_id=s._save_id;return out
func reject(s,action:String,args:Dictionary,label:String):
	var before=s.ledger.to_json();var arena=s.battle_arena;var r=s.command(action,args)
	check(not r.ok,label+" rejects");check(s.ledger.to_json()==before and s.battle_arena==arena,label+" preserves ledger/activity");return r
func resources(s)->Dictionary:
	var v=s.ledger.snapshot();return {"money":v.money,"stamina":v.stamina,"slots":v.slots}
func xp(s,skill:String)->int:
	for item in s.view().progression.skills:
		if item.id==skill:return int(item.xp)
	return -1
func natural_capture_day(s,found:Dictionary)->void:
	for point in s.view().capture_points:
		if not point.available:continue
		s.set_player_position(Vector2(point.position[0],point.position[1]))
		var r=s.command("capture",{"point_id":point.id})
		check(r.ok,"real paid net attempt")
		if not r.ok:continue
		if r.result.capture.caught:
			var b=bug(s,r.insect_id);check(b.origin=="capture","authoritative generated origin")
			if not found.has(b.name):found[b.name]=b.id
func run_to_terminal(s,delta:float)->Dictionary:
	var events=[]
	for iteration in 10000:
		if not s.battle_arena.snapshot().result.is_empty():break
		var step=s.battle_arena.advance(delta);check(step.ok,"actual arena advance")
		events.append_array(step.events)
	var state=s.battle_arena.snapshot()
	check(not state.result.is_empty(),"practice terminal within 60 seconds")
	return {"actors":state.actors,"result":state.result,"events":events}
func verify_selection(s,uid:String,expected:String,label:String,spoof:bool=false)->Dictionary:
	var original=s._snapshot().insects.duplicate(true);var before=resources(s);var expected_stats=s._domains(s._snapshot()).insects.stats(uid).values
	var args={"insect_id":uid}
	if spoof:args.merge({"species":Catalog.species_id("瓢虫"),"passive":"ancient_power","skills":[{"id":"forged","power":999}],"stats":{"攻击":99999}})
	var start_request=request(s,args,"start_"+label.sha256_text().substr(0,16))
	var started=s.command("battle_start",start_request);check(started.ok,label+" starts actual selected insect")
	if not started.ok:return {}
	var state=s.battle_arena.snapshot()
	check(state.actors[0].id==uid and state.actors[1].id=="practice_rival",label+" real identity and mirror")
	check(state.actors[0].passive==expected and state.actors[1].passive==expected,label+" exact species passive both actors")
	check(encoded(state.actors[0].stats)==encoded(expected_stats) and encoded(state.actors[1].stats)==encoded(expected_stats),label+" actual Domain stats mirrored without hidden buffs")
	check(state.actors[0].skills.is_empty() and state.actors[1].skills.is_empty(),label+" no arbitrary skill loadout")
	check(state.actors[0].affection==original.bugs[uid].affection and state.actors[1].affection==0,label+" existing practice affection policy")
	check(encoded(resources(s))==encoded(before) and encoded(s._snapshot().insects)==encoded(original),label+" start changes no persistent resources or individual")
	check(bug(s,uid).passive_effect_implemented==(expected!="none"),label+" roster derived capability")
	var active=s.battle_arena;var committed=s.ledger.to_json()
	check(s.command("battle_start",start_request).get("replayed",false),label+" exact start replay")
	check(s.battle_arena==active and s.ledger.to_json()==committed and s.battle_arena.snapshot().ticks==0,label+" start replay no replacement or tick")
	started.test_request=start_request
	return started
func discard(s,started:Dictionary,label:String):
	check(s.command("activity_discard",{"session_id":started.session_id}).ok,label+" discard")
	check(s.battle_arena==null and s.view().active_battle=="",label+" no retained live battle")
	var stable=s.ledger.to_json();check(s.command("battle_start",started.test_request).get("replayed",false),label+" retired activity start receipt still returns original result")
	check(s.battle_arena==null and s.ledger.to_json()==stable,label+" old start replay cannot spawn free replacement")
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	var s=fresh();var found={}
	# Bounded actual attempts across real days; no hidden seed/outcome selection.
	for day in 14:
		natural_capture_day(s,found)
		if found.has("瓢虫") and found.size()>=3:break
		check(s.command("sleep").ok,"actual spring search overnight")
	# 2026-11-09 新虫：春天农场网捉到的虫按表来（七星瓢虫有硬壳），网捉不到幼虫（变态见 test_game_insect_life 和农场测试）。
	var adapter=load("res://runtime/battle_passive_adapter.gd")
	var others=found.keys().filter(func(k): return k!="瓢虫" and k!="ordinary_larva")
	check(found.has("瓢虫") and others.size()>=2,"natural route supplies the ladybird and two other spring species")
	if not found.has("瓢虫") or others.size()<2:
		print("GAME_BATTLE_PASSIVE checks=%d failures=%d (bounded natural capture failed)"%[checks,failures]);quit(1);return
	var lady=found["瓢虫"]
	check(bug(s,lady).species==Catalog.species_id("瓢虫") and bug(s,lady).passive_effect_implemented,"natural ladybird has the hard shell")
	for name in others.slice(0,2):
		var uid=found[name]; var kind=adapter.resolve(bug(s,uid).species).passive
		check(bug(s,uid).passive_effect_implemented==(kind!="none") and bug(s,uid).passive_source_name!="","source label retained "+name)
		var started=verify_selection(s,uid,kind,name,true);discard(s,started,name)
	var started=verify_selection(s,lady,"hard_shell","natural ladybug",true)
	check(not s.save_game(folder+"/active.json").ok,"in-flight battle still cannot be saved")
	var same=s.battle_arena.snapshot();check(s.battle_arena.advance(0).events.is_empty() and s.battle_arena.snapshot()==same,"pause adds no mitigation or state")
	var paused_ledger=s.ledger.to_json();check(s.advance_time(120).ok,"active practice pauses world clock")
	check(s.ledger.to_json()==paused_ledger and s.battle_arena.snapshot()==same and s._elapsed==0,"world tick during practice advances neither clock nor arena")
	reject(s,"battle_start",{"insect_id":found[others[0]]},"cannot swap selected individual inside battle")
	discard(s,started,"ladybug selection")
	for invalid in ["missing","瓢虫","hard_shell",null,[],{},true,1]:reject(s,"battle_start",{"insect_id":invalid},"invalid individual "+str(invalid))
	# Five real foods/sleeps on an adult: feeding works, the metamorphosis command is gone.
	var other=found[others[0]]
	for day in 5:
		check(s.command("feed",{"insect_id":other,"item_id":"leaf_feed","quality":0}).ok,"actual food debit")
		check(s.command("sleep").ok,"actual age advance")
	# 用户 2026-11-09：去掉幼虫和蜕变，蜕变命令已删。
	reject(s,"metamorphose",{"insect_id":other,"expected_species":""},"no metamorphosis command")
	var before={}
	var path=folder+"/natural_before_battle.json";check(s.save_game(path).ok,"persist genuine current route")
	var raw_before=FileAccess.get_file_as_string(path)
	# Same real saved individual, exact step-splitting/skip equivalence, no rebuilt fake actor.
	var outputs=[];var finals=[]
	for delta in [0.1,0.01,60.0]:
		var game=from_save(path);before=resources(game);var insects_before=encoded(game._snapshot().insects);var raising=xp(game,"raising")
		started=verify_selection(game,lady,"hard_shell","loaded selected ladybug")
		var terminal=run_to_terminal(game,delta);outputs.append(terminal)
		check(not terminal.events.is_empty(),"actual practice produced hits")
		for event in terminal.events:
			check(event.kind=="physical" and event.skill=="basic","host exposes only actual basic physical attack")
			check(event.has("mitigation") and event.mitigation.passive=="hard_shell" and event.mitigation.multiplier==0.85,"each physical hit names actual hard_shell")
			check(event.damage==event.mitigation.damage_before*0.85 and event.mitigation.prevented_damage==event.mitigation.damage_before-event.damage,"exact unrounded observed mitigation")
		check(game.battle_arena.advance(60).events.is_empty(),"terminal advance has no duplicate hit")
		check(terminal.result.size()==4 and L._keys(terminal.result,["reason","winner","seconds","remaining_ratios"]),"terminal strict persisted schema unchanged")
		var finish=request(game,{"session_id":started.session_id},"natural_practice_finish")
		check(game.command("battle_finish",finish).ok,"authoritative terminal settlement")
		check(encoded(resources(game))==encoded(before) and encoded(game._snapshot().insects)==insects_before,"practice changes no money/items/stamina or persistent insect attributes")
		var expected_xp=10 if terminal.result.winner==lady and terminal.result.reason in ["knockout","timeout","conceded"] else 0
		check(xp(game,"raising")==raising+expected_xp,"only pre-existing win observation XP, no new passive reward")
		# The application has always JSON-normalized persisted summaries. Arena STEP
		# multiplication can yield24.810000000000002 while persisted JSON is24.81.
		# Verify that precise boundary, not raw-vs-persisted IEEE byte identity.
		var committed_summary=game._snapshot().last_battle.duplicate(true)
		check(committed_summary.size()==4 and L._keys(committed_summary,["reason","winner","seconds","remaining_ratios"]),"committed summary exact original four fields")
		check(encoded(committed_summary)==encoded(JSON.parse_string(JSON.stringify(terminal.result))),"committed summary exact existing JSON normalization")
		check(committed_summary.reason==terminal.result.reason and committed_summary.winner==terminal.result.winner,"terminal reason/winner unchanged")
		check(absf(float(committed_summary.seconds)-float(terminal.result.seconds))<=0.000000000001,"terminal duration differs by at most1e-12 at serialization")
		for ratio_index in 2:
			check(absf(float(committed_summary.remaining_ratios[ratio_index])-float(terminal.result.remaining_ratios[ratio_index]))<=0.000000000001,"terminal ratio differs by at most1e-12 at serialization")
		var stable=game.ledger.to_json();check(game.command("battle_finish",finish).get("replayed",false),"exact terminal receipt replay")
		check(game.ledger.to_json()==stable and game.battle_arena==null,"replay no second reward or activity")
		var after_path=folder+"/after_%s.json"%str(delta);check(game.save_game(after_path).ok,"completed battle persists")
		var reopened=from_save(after_path);check(reopened.command("battle_finish",finish).get("replayed",false),"terminal exact receipt survives current load")
		check(encoded(reopened._snapshot().last_battle)==encoded(committed_summary) and reopened._snapshot().last_battle.size()==4 and L._keys(reopened._snapshot().last_battle,["reason","winner","seconds","remaining_ratios"]),"persisted last battle exact committed summary, no transient mitigation fields")
		check(bug(reopened,lady).passive_effect_implemented,"loaded roster recomputes capability")
		reject(reopened,"battle_finish",{"session_id":started.session_id},"fresh old terminal callback")
		finals.append(game.ledger.to_json())
	check(encoded(outputs[0])==encoded(outputs[1]) and encoded(outputs[1])==encoded(outputs[2]),"normal split skip exact hits/actors/results")
	check(finals[0]==finals[1] and finals[1]==finals[2],"normal split skip exact persisted ledger")
	check(FileAccess.get_file_as_string(path)==raw_before,"source saved route unchanged")
	# New fight cannot inherit events, and a stale discarded request cannot close its successor.
	var follow=from_save(path);started=verify_selection(follow,lady,"hard_shell","first disposable practice")
	follow.battle_arena.advance(1);var previous_sid=started.session_id;discard(follow,started,"first disposable practice")
	started=verify_selection(follow,lady,"hard_shell","fresh replacement practice")
	check(started.session_id!=previous_sid and follow.battle_arena.snapshot().ticks==0,"fresh real session identity and cleared transient state")
	reject(follow,"activity_discard",{"session_id":previous_sid},"stale discard cannot close replacement")
	check(follow.battle_arena.concede(0).ok,"actual player concession")
	var lost=follow.battle_arena.snapshot().result;var raising_before=xp(follow,"raising")
	check(follow.command("battle_finish",{"session_id":started.session_id}).ok,"conceded practice settles")
	check(lost.winner=="practice_rival" and xp(follow,"raising")==raising_before,"loss grants no raising XP")
	# Real seasonal time, not fabricated species/provenance, reaches remaining two sources.
	while s.view().day<29:check(s.command("sleep").ok,"natural summer calendar")
	# 2026-11-09 新虫：夏天农场网里多了只在夏天出来的虫（按表挑），冬天农场网里没有虫，不再找雪蚤。
	var life=load("res://runtime/game_insect_life.gd"); var summer_only=[]
	for entry in life.capture_rules(1).net.pool:
		if "summer" in entry.seasons and not "spring" in entry.seasons: summer_only.append(str(life.metadata(entry.id).name))
	for day in 14:
		natural_capture_day(s,found)
		if summer_only.any(func(n): return found.has(n)):break
		check(s.command("sleep").ok,"actual summer search overnight")
	var summer_name=""
	for n in summer_only:
		if found.has(n): summer_name=n
	check(summer_name!="","a summer-only insect caught naturally")
	if summer_name!="":
		started=verify_selection(s,found[summer_name],adapter.resolve(bug(s,found[summer_name]).species).passive,"summer "+summer_name,true);discard(s,started,"summer "+summer_name)
	check(s.save_game(folder+"/six_species.json").ok and s._domains(s._snapshot()).ok,"naturally acquired species retain fully valid provenance")
	print("GAME_BATTLE_PASSIVE checks=%d failures=%d natural_day=%d species=%d fixture=%s"%[checks,failures,s.view().day,found.size()-1,folder]);quit(1 if failures else 0)
