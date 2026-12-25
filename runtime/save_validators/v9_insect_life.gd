extends RefCounted
## Private frozen-v9 generation/provenance rules. Only the SHA-pinned v9 profile supplies data.
const Capture=preload("../../core/capture_sources.gd")
const Insects=preload("../../core/insect_domain.gd")
const L=preload("../../core/inventory_ledger.gd")
const PROFILE_PATH="res://runtime/save_profiles/v9.json"
const PROFILE_SHA256="061531b718868ea9e1b2b1e3a83996a9505fffb3e8e5e3e04f8f0bdfd8059827"
const NAMES=["毛毛虫","菜粉蝶","瓢虫","蚂蚁","蟋蟀","雪蚤"]
const NATURES=["勇猛","聪慧","稳重","沉静","急躁","坚韧","不倦","贪吃","倔强","机灵","温顺"]
const QUALITY_WEIGHTS=[0.80,0.15,0.04,0.009,0.001]
const REACH=104.0
const WEATHER=["sun","rain","storm","snow","hail","wind","fog"]
# Authored test-farm positions, not coordinates recovered from the design.
# Shared with UI through Config.capture_sites(), never duplicated by its controller.
const POSITIONS=[[420,780],[560,680],[790,660],[1040,390],[1450,720],[1170,900],[720,920],[120,900],[100,320],[80,530],[410,420],[960,100],[1400,150],[1480,900],[390,910],[620,100]]
static var _configuration={}
static var _config_hash=""
static func _fail(code: String) -> Dictionary: return {"ok":false,"error":code}
static func _ensure() -> bool:
	if not _configuration.is_empty(): return true
	if not FileAccess.file_exists(PROFILE_PATH): return false
	var raw=FileAccess.get_file_as_string(PROFILE_PATH)
	if raw.sha256_text()!=PROFILE_SHA256: return false
	var parser=JSON.new()
	if parser.parse(raw)!=OK or not parser.data is Dictionary or not parser.data.get("insect_life") is Dictionary: return false
	_configuration=L._canonical(parser.data.insect_life)
	return true
static func _species_id(name: String) -> String:
	return "cricket" if name=="蟋蟀" else "content:insect:"+("insect\u001f"+name).sha256_text().substr(0,20)
static func configuration() -> Dictionary:
	return _configuration.duplicate(true) if _ensure() else {}
static func core_config() -> Dictionary:
	return _configuration.core.duplicate(true) if _ensure() else {}
static func species() -> Dictionary:
	return _configuration.species.duplicate(true) if _ensure() else {}
static func metadata(id: String) -> Dictionary:
	return _configuration.species.get(id,{}).duplicate(true) if _ensure() else {}
static func sites() -> Dictionary:
	var result={}
	for i in POSITIONS.size(): result["meadow_%d"%i]={"position":POSITIONS[i].duplicate(),"reach":REACH,"name":"草丛 %d"%(i+1)}
	return result
static func capture_points() -> Dictionary:
	var result={}
	for id in sites():
		var point=sites()[id].position
		result[id]={"source":"net","map":"farm","x":point[0],"y":point[1]}
	return result
static func capture_rules() -> Dictionary:
	if not _ensure(): return {}
	var rules=Capture.defaults()
	rules.net.maps=["farm"]; rules.net.hours=[[360,1440]]; rules.net.weather=WEATHER.duplicate()
	for name in NAMES:
		var id=_species_id(name); var seasons=[]
		for habitat in _configuration.species[id].habitat_alternatives:
			if habitat.source_location_names.has("农场与田野"):
				for season in habitat.seasons:
					if not seasons.has(season): seasons.append(season)
		rules.net.pool.append({"id":id,"kind":"insect","weight":1,"catch_chance":0.92,"maps":["farm"],"seasons":seasons,"weather":WEATHER.duplicate(),"hours":[[360,1440]]})
	return rules
static func config_hash() -> String:
	if _config_hash=="": _config_hash=L._encode({"configuration":configuration(),"rules":capture_rules(),"points":capture_points()}).sha256_text()
	return _config_hash
static func seed_for(identity: String) -> int:
	return int(identity.sha256_text().substr(0,8).hex_to_int()%2147483648)
static func active_ids(seed_value: int,day: int,weather: String) -> Array:
	var ranked=[]
	for id in sites(): ranked.append([("%d|%d|density|%s"%[seed_value,day,id]).sha256_text(),id])
	ranked.sort_custom(func(a,b):return a[0]<b[0])
	var count=int(8*Capture.roaming_density(weather)); var active=[]
	for i in count: active.append(ranked[i][1])
	active.sort()
	return active
static func begin_day(capture,day: int,season: String,weather: String) -> Dictionary:
	var r=capture.begin_day(day,season,weather)
	if not r.ok or r.get("duplicate",false): return r
	var state=capture.snapshot(); state.active={}
	for id in active_ids(int(state.seed),day,weather): state.active[id]=true
	return capture.restore(state)
static func initial_state() -> Dictionary:
	return {"version":1,"config_hash":config_hash(),"migration":{},"origins":{}}
static func migrate_state(insects: Dictionary,capture: Dictionary,day: int) -> Dictionary:
	var state=initial_state()
	var ids=capture.active.keys(); ids.sort()
	state.migration={"from_version":8,"day":day,"active_ids":ids}
	for id in insects.bugs:
		state.origins[id]={"kind":"legacy_v8","day":day,"initial":insects.bugs[id].duplicate(true)}
	return state
static func generated(identity: String,id: String,event: String) -> Dictionary:
	if not _ensure() or not _configuration.species.has(id): return {}
	var definition=_configuration.species[id]; var data=_configuration.core.species_data[id]
	var rng=RandomNumberGenerator.new()
	rng.seed=(identity+"|insect_generation_v1|"+event).sha256_text().substr(0,15).hex_to_int()
	var roll=rng.randf(); var quality=4
	for i in QUALITY_WEIGHTS.size():
		roll-=QUALITY_WEIGHTS[i]
		if roll<0: quality=i; break
	var bug={"id":"bug:"+event.sha256_text(),"species":id,"element":definition.element,"adult":definition.adult,"level":1,"affection":0,"quality":quality,"stars":1,"nature":NATURES[rng.randi_range(0,NATURES.size()-1)],"iv":{},"training":{},"base":data.base.duplicate(true),"growth":data.growth.duplicate(true),"skills":[],"star_skill":""}
	for attribute in Insects.ATTRS:
		bug.iv[attribute]=rng.randi_range(0,15); bug.training[attribute]=0
	return bug
static func capture_origin(species_id: String,day: int,point: String,event: String) -> Dictionary:
	return {"kind":"capture","algorithm":1,"species":species_id,"day":day,"point":point,"event":event,"metamorphosed_day":0}
static func expected_catch(seed_value: int,day: int,point: String) -> String:
	# All supported species share the explicit hours/weather tuning. Thus the
	# original species/catch roll can also be checked after later days and reloads.
	var season=Capture.SEASONS[int((day-1)/28)%4]; var candidates=[]
	for entry in capture_rules().net.pool:
		if entry.seasons.has(season): candidates.append(entry)
	var rng=RandomNumberGenerator.new(); var key="%d|%s|0"%[day,point]
	rng.seed=int((str(seed_value)+"|"+key+"|catch").hash())
	if rng.randf()>=0.92: return ""
	rng.seed=int((str(seed_value)+"|"+key+"|species").hash())
	return candidates[mini(candidates.size()-1,int(floor(rng.randf()*candidates.size())))].id
static func metamorphosis(bug: Dictionary) -> Dictionary:
	var definition=metadata(str(bug.get("species","")))
	var out={"available":false,"reason":"not_eligible_or_unconfigured","target_species":"","target_name":"","required_level":0,"required_days":0,"required_affection":0,"reared":int(bug.get("reared",0)),"affection":int(bug.get("affection",0)),"level":int(bug.get("level",1)),"manual_policy":true}
	if definition.is_empty() or bug.get("adult",true) or definition.metamorphosis.rule==null: return out
	var rule=definition.metamorphosis.rule
	out.target_species=rule.target_species; out.target_name=metadata(rule.target_species).name
	out.required_level=int(rule.level)
	out.required_days=maxi(0,int(rule.days)-(1 if bug.nature=="温顺" else 0))
	out.required_affection=maxi(0,int(rule.affection)+(20 if bug.nature=="倔强" else -10 if bug.nature=="温顺" else 0))
	out.available=out.level>=out.required_level or (out.reared>=out.required_days and out.affection>=out.required_affection)
	out.reason="" if out.available else "not_ready"
	return out
static func valid_state(value: Variant,insects: Dictionary,capture: Dictionary,identity: String,day: int) -> bool:
	if not value is Dictionary or value.size()!=4 or not L._keys(value,["version","config_hash","migration","origins"]): return false
	if not L._integer(value.get("version"),1,1) or not value.get("config_hash") is String or value.config_hash!=config_hash() or not value.get("migration") is Dictionary or not value.get("origins") is Dictionary: return false
	var migration=value.migration
	if not migration.is_empty():
		if migration.size()!=3 or not L._keys(migration,["from_version","day","active_ids"]) or not L._integer(migration.get("from_version"),8,8) or not L._integer(migration.get("day"),1,day) or not migration.get("active_ids") is Array: return false
		var seen={}
		for point in migration.active_ids:
			if not point is String or not point in ["meadow_0","meadow_1","meadow_2","meadow_3","meadow_4","meadow_5","meadow_6","meadow_7"] or seen.has(point): return false
			seen[point]=true
	var expected=migration.active_ids.duplicate() if not migration.is_empty() and migration.day==day else active_ids(int(capture.seed),day,capture.weather)
	var actual=capture.active.keys(); expected.sort(); actual.sort()
	if actual!=expected or value.origins.size()!=insects.bugs.size(): return false
	for id in insects.bugs:
		if not value.origins.has(id): return false
		var origin=value.origins[id]; var bug=insects.bugs[id]
		if not origin is Dictionary or not origin.get("kind") is String: return false
		if origin.kind=="legacy_v8":
			if migration.is_empty() or origin.size()!=3 or not L._keys(origin,["kind","day","initial"]) or not L._integer(origin.get("day"),int(migration.day),int(migration.day)) or not origin.get("initial") is Dictionary: return false
			var initial=origin.initial; var validator=Insects.new({},42)
			if not validator.valid_bug(initial) or initial.get("id")!=id or not L._integer(initial.get("reared"),0,int(origin.day)-1) or not L._integer(initial.get("last_feed"),-1,int(origin.day)-1): return false
			for key in initial:
				if key not in ["affection","training","last_feed","reared"] and (not bug.has(key) or L._encode(bug[key])!=L._encode(initial[key])): return false
			if bug.size()!=initial.size() or bug.reared!=initial.reared+day-int(origin.day) or bug.affection<initial.affection or bug.last_feed<initial.last_feed: return false
			for attribute in Insects.ATTRS:
				if bug.training[attribute]<initial.training[attribute]: return false
		elif origin.kind=="capture":
			if origin.size()!=7 or not L._keys(origin,["kind","algorithm","species","day","point","event","metamorphosed_day"]): return false
			if not L._integer(origin.get("algorithm"),1,1) or not origin.get("species") is String or not _configuration.species.has(origin.species) or not L._integer(origin.get("day"),1,day) or not origin.get("point") is String or not sites().has(origin.point) or not origin.get("event") is String or origin.event!="capture|%d|%s|0"%[int(origin.day),origin.point] or not L._integer(origin.get("metamorphosed_day"),0,day): return false
			if expected_catch(int(capture.seed),int(origin.day),origin.point)!=origin.species: return false
			var baseline=generated(identity,origin.species,origin.event)
			if baseline.id!=id or bug.size()!=baseline.size()+2 or bug.reared!=day-int(origin.day) or (bug.last_feed!=-1 and bug.last_feed<int(origin.day)-1): return false
			if int(origin.day)==day and (not capture.events.has(origin.event) or not capture.used.has(origin.point)): return false
			if origin.metamorphosed_day>0:
				var projected=baseline.duplicate(true); projected.reared=int(origin.metamorphosed_day)-int(origin.day); projected.affection=bug.affection
				var ready=metamorphosis(projected)
				if not ready.available: return false
				var target=metadata(ready.target_species); var data=_configuration.core.species_data[ready.target_species]
				baseline.species=ready.target_species; baseline.adult=true; baseline.element=target.element; baseline.base=data.base; baseline.growth=data.growth; baseline.stars=target.stars
			for key in baseline:
				if key not in ["affection","training"] and L._encode(bug.get(key))!=L._encode(baseline[key]): return false
		else: return false
	return true
