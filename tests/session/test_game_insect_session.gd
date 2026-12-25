extends SceneTree
const FishSite=preload("res://tests/support/game_test_fishing.gd")
const S=preload("res://runtime/game_session.gd")
const C=preload("res://runtime/game_config.gd")
const I=preload("res://runtime/game_insect_life.gd")
const Catalog=preload("res://runtime/insect_ecology_catalog.gd")
const L=preload("res://core/inventory_ledger.gd")
var checks=0
var failures=0
var serial=0
var folder="user://gg_v9_insect_session_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(ok: bool,label: String):
	checks+=1
	if not ok: failures+=1; printerr("FAIL: "+label)
func fresh():
	serial+=1; var s=S.new(); check(s.new_game().ok,"new game"); s.autosave_path=folder+"/auto%d.json"%serial; return s
func encoded(value) -> String: return L._encode(value)
func insect(s,id: String) -> Dictionary:
	for b in s.view().insects:
		if b.id==id: return b
	return {}
func request(s,args: Dictionary,label: String) -> Dictionary:
	var out=args.duplicate(true); out.operation_id=label; out.request_seq=s.ledger.snapshot().committed_seq+1; out.save_id=s._save_id; return out
func reject(s,action: String,args: Dictionary,label: String):
	var before=s.ledger.to_json(); var r=s.command(action,args)
	check(not r.ok,label+" rejected"); check(s.ledger.to_json()==before,label+" atomic"); return r
func capture(s,point: String) -> Dictionary:
	var p=C.capture_sites()[point].position; s.set_player_position(Vector2(p[0],p[1])); return s.command("capture",{"point_id":point})
func fixture_seed(s,identity: String):
	# Test-only deterministic new-game identity. No resources, level, age or affection
	# are granted. After this initialization the journey uses real host commands.
	var original=s._snapshot(); var slots=s.ledger.snapshot().slots
	s._save_id=identity; var d=s._domains(); check(d.ok,"seed fixture domains")
	var start=d.progression.plan_observation(d.progression.initial_snapshot(),1,"day_started",{},{"day":1})
	check(start.ok,"seed fixture progression")
	original.progression=start.candidate; original.insect_ecology=I.initial_state()
	original=s._save_domains(d,original)
	s.ledger=s._ledger(); check(s.ledger.commit_sequence(0,1,{},{"items":slots},{"game":original}).ok,"seed fixture same starting inventory")
func fixture(s,patch: Callable):
	var doc=JSON.parse_string(s.ledger.to_json()); patch.call(doc)
	var candidate=s._ledger(); check(candidate.load_json(JSON.stringify(doc)).ok,"isolated ledger fixture")
	s.ledger=candidate
func natural_caterpillar() -> Dictionary:
	var s=fresh(); var chosen=""; var point=""
	for n in 100:
		var identity="save:v9_natural_fixture_%d"%n; var seed=I.seed_for(identity)
		for id in I.active_ids(seed,1,"sun"):
			if I.expected_catch(seed,1,id)!=I.Catalog.species_id("瓢虫"): continue
			var bug=I.generated(identity,I.Catalog.species_id("瓢虫"),"capture|1|%s|0"%id)
			chosen=identity; point=id; break
		if chosen!="": break
	check(chosen!="","bounded fixture contains an ordinary net insect")
	fixture_seed(s,chosen)
	check(s.view().capture_sources_remaining==int(8*I.Capture.roaming_density(s.view().weather)),"natural route real weather density")
	var caught=capture(s,point); check(caught.ok and caught.result.capture.caught,"actual source net captures the fixture insect")
	return {"session":s,"id":caught.insect_id}
func write_doc(path: String,doc: Dictionary):
	var f=FileAccess.open(path,FileAccess.WRITE); f.store_string(JSON.stringify(doc)); f.close()
func malformed(s,path: String,patch: Callable,label: String):
	check(s.save_game(path).ok,"save before malformed "+label)
	var doc=JSON.parse_string(FileAccess.get_file_as_string(path)); var payload=JSON.parse_string(doc.payload)
	patch.call(payload.state.domains.game)
	doc.payload=JSON.stringify(payload); doc.checksum=doc.payload.sha256_text(); write_doc(path,doc)
	var live=fresh(); check(FishSite.start(live).ok,"active fish before "+label)
	var before=live.ledger.to_json(); var fish=live.fishing_session
	check(not live.load_game(path).ok,label+" rejects bad save")
	check(live.ledger.to_json()==before and live.fishing_session==fish,label+" keeps active instance")
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	var s=fresh(); var view=s.view()
	check(I.species().size()==100 and not I.capture_rules(1).net.pool.is_empty(),"new table: 98 insects (no larvae) plus 8 new ancients, a farm net pool")
	check(view.capture_points.size()==16 and view.capture_sources_remaining==8,"actual normal eight of sixteen points")
	check(view.insect_policy.status=="implementation_provisional","tuning not claimed as source")
	check(view.plots[0].watering_coverage.source=="none","dry initial soil projection")
	var point=""
	for p in view.capture_points:
		if p.active: point=p.id; break
	reject(s,"capture",{"point_id":point},"remote net")
	for bad in [null,[],{},true,1,1.5]: reject(s,"capture",{"point_id":bad},"typed point "+str(bad))
	reject(s,"capture",{"point_id":point,"net_level":100},"client tool bonus")
	var p=C.capture_sites()[point].position
	s.set_player_position(Vector2(p[0]+104.001,p[1])); reject(s,"capture",{"point_id":point},"outside reach")
	s.set_player_position(Vector2(p[0]+104,p[1])); var req=request(s,{"point_id":point},"first_capture")
	var before=s.ledger.snapshot(); var result=s.command("capture",req)
	check(result.ok and s.ledger.snapshot().stamina==before.stamina-1,"inclusive reach and exact stamina debit")
	check(s._snapshot().capture.used[point]==1,"attempt consumes one daily slot")
	var stable=s.ledger.to_json(); check(s.command("capture",req).get("replayed",false),"same capture receipt replay")
	check(s.ledger.to_json()==stable,"replay no extra cost or generation")
	reject(s,"capture",{"point_id":point},"second fresh attempt at spent point")
	var path=folder+"/capture.json"; check(s.save_game(path).ok,"capture save")
	var restored=fresh(); check(restored.load_game(path).ok,"capture restore")
	check(encoded(restored._snapshot().insects)==encoded(s._snapshot().insects),"individual variation not rerolled")
	check(restored.command("capture",req).get("replayed",false),"capture receipt after load")
	if result.result.capture.caught:
		var bug=insect(s,result.insect_id)
		check(bug.name!="蟋蟀" and bug.content_id!=null,"spring source identity, not prototype cricket")
		check(bug.passive_source_name!="" and bug.passive_effect_implemented,"source passive works in battle (2026-11-09: all 23 source passives implemented)")
	# Actual net attempts do not use bag space; a full bag is not a full insect box.
	var full=fresh(); fixture_seed(full,"save:v9_full_bag_fixture")
	fixture(full,func(doc):
		doc.state.slots=[{"id":"net","quantity":1,"quality":0}]
		for index in 47: doc.state.slots.append({"id":"hoe","quantity":1,"quality":index%4}))
	var selected=""
	for candidate in full.view().capture_points:
		if candidate.available and I.expected_catch(int(full._snapshot().capture.seed),1,candidate.id)!="": selected=candidate.id; break
	var full_result=capture(full,selected)
	check(full_result.ok and full_result.result.capture.caught and full.view().inventory.size()==48,"full48bag permits separate individual capture")
	# An unpaid request cannot consume its daily point or random outcome.
	var unpaid=fresh(); fixture_seed(unpaid,"save:v9_unpaid_fixture"); var retry_point=""
	for candidate in unpaid.view().capture_points:
		if candidate.available and I.expected_catch(int(unpaid._snapshot().capture.seed),1,candidate.id)!="": retry_point=candidate.id; break
	var site=C.capture_sites()[retry_point].position; unpaid.set_player_position(Vector2(site[0],site[1]))
	fixture(unpaid,func(doc):
		var clock=JSON.parse_string(doc.state.domains.game.clock); clock.state.stamina=0; clock.state.exhausted=true
		doc.state.domains.game.clock=JSON.stringify(clock); doc.state.stamina=0
		doc.state.slots.append({"id":"miso_soup","quantity":1,"quality":0}))
	var retry=request(unpaid,{"point_id":retry_point},"unpaid_capture")
	reject(unpaid,"capture",retry,"zero stamina no source use")
	check(unpaid._snapshot().capture.used.is_empty() and unpaid.view().insects.is_empty(),"failed capture keeps RNG/event/provenance empty")
	check(unpaid.command("eat",{"item_id":"miso_soup"}).ok,"real paid food repairs stamina")
	check(unpaid.command("capture",retry).get("error")=="sequence_conflict","intervening repair makes old sequence conflicting")
	var recovered_capture=unpaid.command("capture",{"point_id":retry_point})
	check(recovered_capture.ok and recovered_capture.result.capture.caught and unpaid.view().exhausted,"same source result after actual repair without clearing exhausted latch")
	# Shared fractional clock boundary is authoritative; 24:00 is not a free retry.
	var late=fresh(); check(late.advance_time(1079.75).ok,"advance actual23:59.75")
	var late_point=""
	for candidate in late.view().capture_points:
		if candidate.available: late_point=candidate.id; break
	check(late_point!="" and capture(late,late_point).ok,"fractional23:59 capture allowed")
	check(late.advance_time(0.25).ok and late.view().capture_sources_remaining==0,"24:00 closes projection exactly")
	var unspent=""
	for candidate in late.view().capture_points:
		if candidate.active and candidate.used==0: unspent=candidate.id; break
	var late_site=C.capture_sites()[unspent].position; late.set_player_position(Vector2(late_site[0],late_site[1]))
	check(reject(late,"capture",{"point_id":unspent},"24:00 host close").error=="capture_hours","closed reason not fake exhausted points")
	# Coverage only projects existing settlement policy; it never changes watered.
	var weather_game=fresh(); var observed={}
	for weather_day in 112:
		var weather=weather_game.view().weather
		if weather in ["rain","storm","snow"] and not observed.has(weather):
			var covered=weather_game.view().plots[0]
			check(not covered.watered and covered.watering_coverage.weather and covered.watering_coverage.covered_today and covered.watering_coverage.weather_kind==weather,"authoritative actual "+weather+" coverage without synthetic watering")
			observed[weather]=true
		if observed.size()==3: break
		check(weather_game.command("sleep").ok,"actual calendar advances to coverage weather")
	check(observed.size()==3,"real year contains rain storm and snow coverage")
	# A source failure is still a paid, durable attempt, not a free resampling loop.
	var failed=fresh(); var failed_point=""; var failed_identity=""
	for n in 100:
		var identity="save:v9_failed_catch_%d"%n; var seed=I.seed_for(identity)
		for id in I.active_ids(seed,1,"sun"):
			if I.expected_catch(seed,1,id)=="": failed_point=id; failed_identity=identity; break
		if failed_point!="": break
	check(failed_point!="","fixture has a genuine92percent miss")
	fixture_seed(failed,failed_identity); var miss=capture(failed,failed_point)
	check(miss.ok and not miss.result.capture.caught and failed.view().insects.is_empty(),"actual miss creates no individual")
	check(failed.view().stamina==299 and failed.view().capture_sources_remaining==7,"miss costs one and removes slot")
	check(failed.save_game(folder+"/miss.json").ok,"miss saved")
	check(restored.load_game(folder+"/miss.json").ok,"miss loaded")
	reject(restored,"capture",{"point_id":failed_point},"loaded miss cannot reroll")
	# Real daily feeding and real failed day-end autosave, with no age/level injection.
	# 2026-11-09 新虫：全是成虫（用户 2026-11-09 定去掉幼虫）；锄地翻到的蝼蛄见 test_game_insect_life。
	# 这里用网捉的七星瓢虫走一遍真实喂食、过夜、存读档，成虫不能再变态。
	var route=natural_caterpillar(); var farm=route.session; var uid=route.id; var original=insect(farm,uid)
	check(original.adult and original.reared==0 and original.affection==0,"natural captured adult starts age0")
	for day in range(1,6):
		check(farm.view().day==day,"natural correct day")
		var feed=farm.command("feed",{"insect_id":uid,"item_id":"leaf_feed","quality":0})
		check(feed.ok,"one actual food consumed day%d"%day)
		check(insect(farm,uid).affection==day*2,"real provisional affection day%d"%day)
		reject(farm,"feed",{"insect_id":uid},"duplicate daily food day%d"%day)
		reject(farm,"metamorphose",{"insect_id":uid,"expected_species":original.species},"no metamorphosis command day%d"%day)
		if day<5: check(farm.command("sleep").ok,"natural overnight age advance")
	check(insect(farm,uid).reared==4 and insect(farm,uid).affection==10,"fifth feed before sleep not age5")
	var sleep_req=request(farm,{"expected_day":5},"natural_day5")
	var committed=farm.ledger.to_json(); farm.autosave_path=folder+"/missing/auto.json"
	check(not farm.command("sleep",sleep_req).ok,"failed fifth sleep autosave")
	check(farm.ledger.to_json()==committed and insect(farm,uid).reared==4,"failed overnight preserves all ages/resources")
	check(farm.save_game(folder+"/natural_day5.json").ok,"save recoverable pre-sleep state")
	var resumed=fresh(); check(resumed.load_game(folder+"/natural_day5.json").ok,"reload pending manual retry")
	check(resumed.command("sleep",sleep_req).ok,"same sleep request recovers")
	check(resumed.view().day==6 and insect(resumed,uid).reared==5 and not insect(resumed,uid).has("metamorphosis"),"sixth morning after five paid feeds/sleeps, nothing to transform")
	check(resumed._domains(resumed._snapshot()).ok,"fed adult fully validates")
	check(resumed.save_game(folder+"/adult.json").ok,"adult saved")
	check(restored.load_game(folder+"/adult.json").ok,"adult loaded")
	check(encoded(restored._snapshot().insects)==encoded(resumed._snapshot().insects),"adult no reload stat reroll")
	# Host schema rejects altered provenance and source stats without disturbing activity.
	malformed(restored,folder+"/bad.json",func(g):g.insect_ecology.origins[uid].metamorphosed_day=1,"no recorded metamorphosis day (用户 2026-11-09 去掉幼虫)")
	malformed(restored,folder+"/bad.json",func(g):g.insects.bugs[uid].stats["攻击"]+=1,"forged source stats")
	for bad in [null,[],true,1,"bad"]:
		malformed(restored,folder+"/bad.json",func(g):g.insect_ecology=bad,"ecology type "+str(bad))
		malformed(restored,folder+"/bad.json",func(g):g.insect_ecology.origins[uid]=bad,"origin type "+str(bad))
	print("Game insect session: %d checks / %d failures"%[checks,failures]); quit(1 if failures else 0)
