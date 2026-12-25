extends SceneTree
## Pure source/tuning/provenance tests. Nature overrides below are isolated core fixtures,
## not evidence of an obtainable player-level or trait editing feature.
const Life=preload("res://runtime/game_insect_life.gd")
const Catalog=preload("res://runtime/insect_ecology_catalog.gd")
const Capture=preload("res://core/capture_sources.gd")
const Insects=preload("res://core/insect_domain.gd")
const L=preload("res://core/inventory_ledger.gd")
var checks=0
var failures=0
func check(value: bool,label: String) -> void:
	checks+=1
	if not value: failures+=1; printerr("FAIL: "+label)
func same(a: Variant,b: Variant) -> bool: return L._encode(a)==L._encode(b)
func id(name: String) -> String: return Catalog.species_id(name)
func configured(identity: String="save:insect_life_unit",season: String="spring",weather: String="sun") -> Dictionary:
	var capture=Capture.new()
	check(capture.configure(Life.seed_for(identity),Life.capture_rules(),Life.capture_points()).ok,"capture configure")
	check(Life.begin_day(capture,1,season,weather).ok,"source day begin")
	var insects=Insects.new(Life.core_config(),42)
	check(insects.valid_config(),"source core config")
	return {"capture":capture,"insects":insects,"ecology":Life.initial_state(),"identity":identity,"day":1}
func valid(bundle: Dictionary) -> bool:
	return Life.valid_state(bundle.ecology,bundle.insects.snapshot(),bundle.capture.snapshot(),bundle.identity,bundle.day)
func advance(bundle: Dictionary,season: String="spring",weather: String="sun") -> void:
	check(bundle.capture.settle_day(bundle.day).ok,"settle capture")
	check(Life.begin_day(bundle.capture,bundle.day+1,season,weather).ok,"next source day")
	check(bundle.insects.advance_day(bundle.day).ok,"actual insect age advance")
	bundle.day+=1
func acquire(bundle: Dictionary) -> Array:
	var acquired=[]
	var points=bundle.capture.snapshot().active.keys(); points.sort()
	for point in points:
		var outcome=bundle.capture.interact(point,360,"net",float((bundle.day-1)*1440+360))
		check(outcome.ok,"real source interaction")
		if outcome.event.result.get("kind","")!="insect": continue
		var bug=Life.generated(bundle.identity,outcome.event.result.id,outcome.event.event_id)
		check(bundle.insects.register(bug).ok,"actual generated registration")
		bundle.ecology.origins[bug.id]=Life.capture_origin(outcome.event.result.id,bundle.day,point,outcome.event.event_id)
		acquired.append(bug.id)
	return acquired
func bad_state(bundle: Dictionary,mutator: Callable,label: String) -> void:
	var value=bundle.ecology.duplicate(true); var before=L._encode(bundle.ecology)
	mutator.call(value)
	check(not Life.valid_state(value,bundle.insects.snapshot(),bundle.capture.snapshot(),bundle.identity,bundle.day),label)
	check(L._encode(bundle.ecology)==before,label+" does not mutate trusted state")
## 2026-11-09 换成新虫：野外名单、网捉虫池、星级权重和捉到的概率都按新表（insect_ecology_catalog.gd）；
## 用户 2026-11-09 定去掉幼虫，表里全是成虫、没有蜕变规则（蜕变代码由斗虫那边删，这里不再测）。
const SAMPLE=["瓢虫","凤蝶","瓢虫","凤蝶","蜜蜂","凤蝶"]
func _initialize() -> void:
	var source=Catalog.load_default()
	check(source.ok,"source catalog fully verifies")
	if not source.ok: quit(1); return
	var cfg=Life.configuration(); var core=Life.core_config(); var species=Life.species()
	var wild=source.configuration.wild_candidate_ids.size()
	check(cfg.version==1 and cfg.species.size()==wild and species.size()==100 and core.species_data.size()==100 and Life.configuration(3).species.size()==wild,"wild roster from the new table; all 98 known plus the 8 new ancients")
	check(Insects.new(core).valid_config(),"prepared config accepted by actual core")
	check(not core.has("metamorphosis") and not core.has("birth_rules") and source.configuration.metamorphosis.is_empty() and id("独角仙幼虫")=="","no larvae (用户 2026-11-09): no metamorphosis rules or larval offspring")
	check(cfg.core.star_multipliers.size()==5 and not core.has("star_multipliers") and not core.has("teaching_unlocked"),"hashed config keeps its fields; the domain uses ranges and has no teaching")
	for name in SAMPLE:
		var species_id=id(name)
		check(species.has(species_id),"stable identity "+name)
		check(same(species[species_id],source.configuration.species[species_id]),"unchanged source metadata "+name)
		var src=source.configuration.species_data[species_id]
		check(same(core.species_data[species_id].range["攻击"],[maxi(1,int(round(src.base["攻击"]*0.8))),maxi(1,int(round(src.base["攻击"]*1.2)))]) and int(core.species_data[species_id].range["血量"][1])==maxi(1,int(round((src.base["体力"]+11)*3.5*1.2))),"ranges from level-1 values ±20%, health ×3.5 "+name)
		check(species[species_id].capture_methods.has("net"),"net species "+name)
		check(species[species_id].name==name and species[species_id].content_id==Catalog.canonical_id(name),"display/content binding "+name)
		for attr in Insects.ATTRS:
			check(core.species_data[species_id].range.has(attr) and core.species_data[species_id].growth.has(attr),"complete attribute mapping "+name+attr)
	check(not Life.capture_rules(3).net.pool.any(func(e): return e.id in source.configuration.ancient_revival_ids or e.id==id("金蝉")),"ancient and golden insects never wild")
	var tuning=cfg.tuning
	check(tuning.status=="implementation_provisional" and tuning.map_binding.farm=="farm","map ids used directly")
	check(same(tuning.hours,[[360,1440]]) and same(tuning.weather,Life.WEATHER),"all-day net hours and seven weathers")
	check(same(tuning.quality_weights,[0.80,0.15,0.04,0.009,0.001]) and tuning.nature_distribution=="uniform_confirmed_11" and tuning.iv_distribution=="uniform_integer_0_15","distributions explicit")
	check(tuning.baseline_roaming_slots==8 and same(tuning.star_weights,Life.STAR_WEIGHTS),"density and star weights")
	var rules=Life.capture_rules()
	check(not rules.net.pool.is_empty() and rules.net.stamina==1 and rules.net.limit==1,"actual net stamina/daily limit retained")
	for method in Capture.SOURCES:
		if method!="net": check(rules[method].pool.is_empty(),"other method not silently opened "+method)
	for entry in rules.net.pool:
		var s=Life.metadata(entry.id)
		check(entry.catch_chance==Life.STAR_CATCH[str(int(s.stars))] and entry.weight==Life.STAR_WEIGHTS[str(int(s.stars))] and entry.kind=="insect","catch chance and weight by stars")
		check(same(entry.maps,["farm"]) and same(entry.hours,[[360,1440]]) and same(entry.weather,Life.WEATHER) and s.capture_methods.has("net"),"each entry explicit host conditions (version 1 ignores weather)")
	for season in ["spring","summer","autumn","winter"]:
		var bundle=configured("save:season:"+season,season,"sun")
		var matches=[]; var wanted=[]
		for entry in rules.net.pool:
			if bundle.capture._matches(entry,360,"net","farm"): matches.append(entry.id)
			if season in entry.seasons and "sun" in entry.weather: wanted.append(entry.id)
		matches.sort(); wanted.sort()
		check(matches==wanted,"farm pool follows the table "+season)
		check(not bundle.capture._matches(rules.net,359,"net","farm") and bundle.capture._matches(rules.net,360,"net","farm"),"06:00 opening exact")
		check(bundle.capture._matches(rules.net,1439,"net","farm") and not bundle.capture._matches(rules.net,1440,"net","farm"),"24:00 exclusive closing")
		check(not bundle.capture._matches(rules.net,600,"net","forest"),"unknown map not permitted")
		check(valid(bundle),"fresh provenance valid "+season)
	for weather in Life.WEATHER:
		var bundle=configured("save:weather:"+weather,"spring",weather)
		var count=16 if weather=="fog" else 4 if weather in ["rain","storm","snow","hail"] else 8
		check(bundle.capture.snapshot().active.size()==count,"source weather density "+weather)
		var old=bundle.capture.snapshot()
		check(Life.begin_day(bundle.capture,1,"spring",weather).get("duplicate",false) and same(old,bundle.capture.snapshot()),"begin same day never regenerates")
	var positions={}; var sites=Life.sites(); var points=Life.capture_points()
	check(sites.size()==16 and points.size()==16,"sixteen fixed authored points")
	for point in sites:
		var site=sites[point]; var key=str(site.position)
		check(not positions.has(key),"no overlapping anchor identity");positions[key]=true
		check(site.reach==104.0 and points[point].map=="farm" and points[point].source=="net","host reach/source contract")
		check(points[point].x==site.position[0] and points[point].y==site.position[1],"single actual position source")
	for day in range(1,65):
		var active=Life.active_ids(12345,day,"sun")
		check(active==Life.active_ids(12345,day,"sun") and active.size()==8,"fixed day seed deterministic density")
		check(Life.active_ids(12345,day,"rain").size()==4 and Life.active_ids(12345,day,"fog").size()==16,"adverse and fog exact finite counts")
		for point in active: check(sites.has(point),"density selects only authorized anchor")
	check(Life.active_ids(12345,1,"sun")!=Life.active_ids(12345,2,"sun"),"next day can choose different stable active slots")
	check(Life.seed_for("save:a")!=Life.seed_for("save:b") and Life.seed_for("save:a")==Life.seed_for("save:a"),"new game seed derived from identity")
	for identity in ["save:a","save:b","save:another",""]:
		check(Life.seed_for(identity)>=0 and Life.seed_for(identity)<=2147483647,"seed fits capture engine")
	# Defensive accessors: clients cannot rewrite shared source/tuning/positions.
	var hash_before=Life.config_hash(); var pool_size=rules.net.pool.size(); cfg.species.clear(); core.species_data.clear(); sites.meadow_0.position[0]=-999; rules.net.pool.clear()
	check(Life.species().size()==100 and Life.core_config().species_data.size()==100 and Life.capture_rules().net.pool.size()==pool_size,"defensive configuration projections")
	check(Life.sites().meadow_0.position[0]==420 and Life.config_hash()==hash_before,"defensive sites and fixed config hash")
	var varied_iv={}
	for n in range(2048):
		var species_id=id(SAMPLE[n%6]); var event="capture|%d|meadow_%d|0"%[n/16+1,n%16]
		var bug=Life.generated("save:variation",species_id,event)
		check(same(bug,Life.generated("save:variation",species_id,event)),"generated attributes deterministic exact event")
		check(Insects.new(Life.core_config()).valid_bug(bug),"generated individual satisfies actual core")
		check(bug.id=="bug:"+event.sha256_text() and bug.species==species_id and bug.stars==int(Life.metadata(species_id).stars) and bug.level==1,"generated identity and level are host owned")
		check(not bug.has("nature") and not bug.has("quality") and not bug.has("iv"),"no quality, nature or IV (用户 2026-11-01)")
		check(bug.affection==0 and bug.skills.is_empty(),"no fabricated affection or learnt skills")
		check(same(bug.growth,Life.core_config().species_data[bug.species].growth),"generated species growth")
		for attr in Insects.ATTRS:
			var r=Life.core_config().species_data[bug.species].range[attr]
			check(L._integer(bug.stats[attr],int(r[0]),int(r[1])) and bug.fed[attr]==0,"rolled inside the species range, nothing fed")
		varied_iv[str(bug.stats)]=true
	check(varied_iv.size()>1500,"deterministic corpus exercises real individual variation")
	var baseline=Life.generated("save:a",id("瓢虫"),"capture|1|meadow_0|0")
	check(not same(baseline.stats,Life.generated("save:b",id("瓢虫"),"capture|1|meadow_0|0").stats),"save identity prevents universal cloned attributes")
	check(Life.generated("save:a","no_such_species","event").is_empty(),"unknown species cannot be generated")
	check(Life.metadata("unknown").is_empty(),"unknown species not silently filled")
	_test_adults()
	_test_provenance()
	# 2026-11-11 找 bug：每条命令核对来历都要这个指纹，算一次约 20 毫秒；配置在一次运行里不变，各版本只算一次、记住。
	var remembered_hash=Life.config_hash(3)
	check(Life._config_hashes.get(3,"")==remembered_hash and Life.config_hash(3)==remembered_hash and Life.config_hash(2)!=remembered_hash and Life._config_hashes.get(2,"")==Life.config_hash(2),"capture configuration hashes are computed once per version and remembered")
	print("Game insect life: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
## 用户 2026-11-09：去掉幼虫和蜕变（新虫表没有幼虫）；虫子存档 3 -> 4 给每只虫补体长、血统代数和招表。
func _test_adults() -> void:
	check(not Insects.new(Life.core_config()).has_method("metamorphose"),"no metamorphosis command in the core")
	var lady=id("瓢虫")
	var old=Life.generated("save:old",lady,"old"); old.erase("length"); old.skills=[]; old.level=3; old.last_feed=-1; old.reared=4
	var initial=old.duplicate(true); initial.erase("last_feed"); initial.erase("reared"); initial.level=1
	var upgraded=Life.upgrade_adults({"version":3,"day":4,"bugs":{old.id:old},"pairs":{},"serial":1,"rng":1},{"origins":{old.id:{"kind":"bred","day":1,"parents":["p1","p2"],"initial":initial,"metamorphosed_day":0}}},"save:old")
	var span=Life.length_range(lady); var got=upgraded.insects.bugs[old.id] if upgraded.ok else {}
	check(upgraded.ok and int(upgraded.insects.version)==Insects.VERSION,"version 3 boxes upgrade to the current version")
	check(int(got.get("length",0))>=span[0] and int(got.get("length",0))<=span[1] and int(upgraded.ecology.origins[old.id].initial.length)==int(got.length),"old insects get a length, the birth record too")
	check(got.get("skills",[])==Life.skills_for(lady,3),"old insects get their skill list written out")
	check(Insects.new(Life.core_config()).load_snapshot(upgraded.insects).ok,"the upgraded box loads")
	# 血统（用户 2026-11-09）：旧档繁殖出来的按出生先后补代数。
	var w=Life.generated("save:gen",lady,"w"); var kid=Life.generated("save:gen",lady,"k"); var grandkid=Life.generated("save:gen",lady,"g")
	var box={"version":3,"day":9,"bugs":{},"pairs":{},"serial":2,"rng":1}; var origins={}
	for pair in [[w,{"kind":"capture","species":lady,"event":"w"}],[kid,{"kind":"bred","day":3,"parents":[w.id,"gone"]}],[grandkid,{"kind":"bred","day":7,"parents":[kid.id,w.id]}]]:
		var b=pair[0].duplicate(true); b.erase("length"); b.last_feed=-1; b.reared=0; box.bugs[b.id]=b; origins[b.id]=pair[1]
	var lineage=Life.upgrade_adults(box,{"origins":origins},"save:gen")
	check(lineage.ok and not lineage.insects.bugs[w.id].has("generation") and int(lineage.insects.bugs[kid.id].generation)==2 and int(lineage.insects.bugs[grandkid.id].generation)==3,"old bred insects get their generation")
	# 体长和食性对上新表（用户 2026-11-09）：每种都有现实体长范围和食性。
	check(Life.species().keys().all(func(k): return Life.LENGTHS_MM.has(str(Life.metadata(k).name)) and Life.INSECT_DIETS.has(str(Life.metadata(k).name))),"every insect has a length range and a diet")
	check(Life.diet_of({"species":lady})=="吃肉" and Life.diet_of({"species":id("独角仙")})=="吃果子和树汁","diets follow real habits")
func _test_provenance() -> void:
	var bundle=configured();check(valid(bundle),"empty fresh provenance")
	var acquired=acquire(bundle);check(not acquired.is_empty(),"fixed actual capture fixture yields insects")
	if acquired.is_empty():return
	check(valid(bundle),"all actual committed capture origins validate")
	var bug_id=acquired[0]
	var reloaded=Insects.new(Life.core_config());var cap_reloaded=Capture.new()
	check(reloaded.load_snapshot(JSON.parse_string(JSON.stringify(bundle.insects.snapshot()))).ok,"JSON canonical insect reload")
	check(cap_reloaded.restore(JSON.parse_string(JSON.stringify(bundle.capture.snapshot()))).ok,"JSON canonical capture reload")
	check(Life.valid_state(JSON.parse_string(JSON.stringify(bundle.ecology)),reloaded.snapshot(),cap_reloaded.snapshot(),bundle.identity,1),"JSON origin retains exact deterministic attributes")
	check(not Life.valid_state(bundle.ecology,bundle.insects.snapshot(),bundle.capture.snapshot(),"save:foreign",1),"foreign identity cannot validate generated IV")
	for malformed in [null,[],"bad",1,true]:
		check(not Life.valid_state(malformed,bundle.insects.snapshot(),bundle.capture.snapshot(),bundle.identity,1),"bad metadata root safely rejected")
		for field in ["version","config_hash","migration","origins"]:
			if not same(bundle.ecology[field],malformed): bad_state(bundle,func(v):v[field]=malformed,"bad root field "+field)
		bad_state(bundle,func(v):v.origins[bug_id]=malformed,"bad origin object")
		for field in ["kind","algorithm","species","day","point","event","metamorphosed_day"]:
			# metamorphosed_day 只剩旧档记录用，当天以内的整数都收（用户 2026-11-09 去掉蜕变）。
			if not same(bundle.ecology.origins[bug_id][field],malformed) and not (field=="metamorphosed_day" and same(malformed,1)): bad_state(bundle,func(v):v.origins[bug_id][field]=malformed,"bad capture origin field "+field)
	bad_state(bundle,func(v):v.origins.erase(bug_id),"missing insect origin")
	bad_state(bundle,func(v):v.origins.extra=v.origins[bug_id].duplicate(true),"extra origin cannot mint nonexistent insect")
	bad_state(bundle,func(v):v.origins[bug_id].species=id("金蝉"),"unopened origin species rejected")
	bad_state(bundle,func(v):v.origins[bug_id].event="capture|2|meadow_0|0","mismatched origin event rejected")
	bad_state(bundle,func(v):v.origins[bug_id].algorithm=2,"unknown generation algorithm rejected")
	bad_state(bundle,func(v):v.origins[bug_id].extra=true,"unknown origin fields rejected")
	var bugs=bundle.insects.snapshot();bugs.bugs[bug_id].stats["攻击"]=int(bugs.bugs[bug_id].stats["攻击"])+1
	check(not Life.valid_state(bundle.ecology,bugs,bundle.capture.snapshot(),bundle.identity,1),"tampered but core-bounded attribute rejected")
	bugs=bundle.insects.snapshot();bugs.bugs[bug_id].reared=1
	check(not Life.valid_state(bundle.ecology,bugs,bundle.capture.snapshot(),bundle.identity,1),"age cannot advance without day")
	var capture=bundle.capture.snapshot();capture.active.erase(capture.active.keys()[0])
	check(not Life.valid_state(bundle.ecology,bundle.insects.snapshot(),capture,bundle.identity,1),"missing daily point cannot masquerade as density")
	for insect_id in acquired: check(bundle.insects.feed(insect_id,2,{"攻击":1}).ok,"actual generated feeding")
	advance(bundle)
	check(valid(bundle),"aged and fed real origins valid after day rollover")
	_test_found_provenance()
	_test_legacy_provenance()
func _test_found_provenance() -> void:
	# 2026-11-09 抡锄翻土时翻出来的虫（found 来历）：用户定去掉幼虫后改用蝼蛄，照样能喂、来历照样校验。
	var bundle={};var target=""
	for serial in range(64):
		var candidate=configured("save:found_mole_cricket:"+str(serial))
		for n in 40:
			var plot="clear_farm:tile:%d:%d"%[n%10,n/10]
			if Life.found_species(candidate.identity,"hoe","farm",1,plot)!=id("蝼蛄"): continue
			var bug=Life.generated(candidate.identity,id("蝼蛄"),Life.found_event("hoe",1,plot))
			if not candidate.insects.register(bug).ok: continue
			candidate.ecology.origins[bug.id]=Life.found_origin("hoe",id("蝼蛄"),1,plot)
			bundle=candidate;target=bug.id;break
		if not target.is_empty():break
	check(not target.is_empty(),"a mole cricket turns up while tilling the farm")
	if target.is_empty():return
	check(valid(bundle),"found origin validates before feeding")
	for day in range(1,6):
		check(bundle.insects.feed(target,2,{"攻击":1}).ok,"found insect daily feed")
		advance(bundle)
		check(valid(bundle),"found provenance retains each age/feed change")
	bad_state(bundle,func(v):v.origins[target].metamorphosed_day=3,"an adult has no transformation day")
	bad_state(bundle,func(v):v.origins[target].species=id("独角仙"),"found origin species must match")
func _test_legacy_provenance() -> void:
	var capture=Capture.new();var rules=Capture.defaults();rules.net.pool=[{"id":id("瓢虫"),"kind":"insect","weight":1,"catch_chance":1}]
	var points={}
	for n in 8:points["meadow_%d"%n]={"source":"net","map":"farm","x":n,"y":1}
	check(capture.configure(42,rules,points).ok and capture.begin_day(1,"spring","sun").ok,"actual old capture setup")
	var insects=Insects.new({},42);var event=capture.interact("meadow_0",360,"net",360).event
	var bug=Life.generated("save:legacy_fixture",id("瓢虫"),event.event_id)
	check(insects.register(bug).ok and insects.feed(bug.id,2,{"攻击":1}).ok,"old spring cricket and old feeding")
	var original=insects.snapshot();var ecology=Life.migrate_state(original,capture.snapshot(),1)
	var migrated=capture.snapshot();migrated.rules=Life.capture_rules();migrated.points=Life.capture_points()
	check(capture.restore(migrated).ok,"explicit new capture rules retain old current points")
	var bundle={"capture":capture,"insects":insects,"ecology":ecology,"identity":"save:legacy_fixture","day":1}
	check(valid(bundle) and same(original,insects.snapshot()),"legacy spring cricket fields preserved exactly")
	check(capture.snapshot().active.size()==8 and capture.snapshot().used.meadow_0==1,"current-day migration does not reroll/refund old sources")
	for malformed in [null,[],"bad",1,true]:
		for field in ["from_version","day","active_ids"]:
			if not same(bundle.ecology.migration[field],malformed): bad_state(bundle,func(v):v.migration[field]=malformed,"bad legacy migration field "+field)
		for field in ["kind","day","initial"]:
			if not same(bundle.ecology.origins[bug.id][field],malformed): bad_state(bundle,func(v):v.origins[bug.id][field]=malformed,"bad legacy origin field "+field)
	bad_state(bundle,func(v):v.migration.active_ids.append("meadow_0"),"duplicate legacy active IDs rejected")
	bad_state(bundle,func(v):v.migration.active_ids[0]="meadow_8","new fog slot not fabricated on migration day")
	bad_state(bundle,func(v):v.origins[bug.id].initial.id="different","legacy origin identity mismatch")
	var mutated=insects.snapshot();mutated.bugs[bug.id].stats["攻击"]+=1
	check(not Life.valid_state(ecology,mutated,capture.snapshot(),bundle.identity,1),"legacy immutable source stats may not change")
	mutated=insects.snapshot();mutated.bugs[bug.id].affection=0
	check(not Life.valid_state(ecology,mutated,capture.snapshot(),bundle.identity,1),"legacy affection must not silently decrease")
	advance(bundle,"spring","rain")
	check(insects.feed(bug.id,2,{"攻击":1}).ok,"continued legacy daily food works")
	check(valid(bundle) and insects.snapshot().bugs[bug.id].reared==1 and insects.snapshot().bugs[bug.id].affection==4,"legacy retains age offset and gains after migration")
	check(capture.snapshot().active.size()==4,"next day uses actual source rain density")
	bad_state(bundle,func(v):v.origins[bug.id].initial.reared=1,"legacy age baseline cannot be forged")
