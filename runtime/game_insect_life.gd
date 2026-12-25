extends RefCounted
## Six source-backed farm species. Tuning choices below are explicitly provisional.
const Catalog=preload("insect_ecology_catalog.gd")
const BattleSkills=preload("battle_skills.gd")
const Capture=preload("../core/capture_sources.gd")
const Insects=preload("../core/insect_domain.gd")
const L=preload("../core/inventory_ledger.gd")
const ClearMap=preload("clear_farm_map.gd")
const WeatherCalendar=preload("weather_calendar.gd")
## 2026-11-15 规则表统一第二轮：按虫种名写的规则（远古虫、食性、体长、旧招表、找法几率、鸣虫、超自然虫、稀有条件、换虫……）
## 都在 config/insect_rules.json（键名同下面的静态变量），这里按表取，只留算法。
const RuleTables=preload("rule_tables.gd")
## 2026-11-09 换成新虫（开发定，资料见 insect_ecology_catalog.gd）：野外的虫按地图、季节、天气、捉法出现，稀有的少见。
## 网捉的虫池是会“网捉”的虫；翻石块、摇树、割草、锄地、诱虫蜜、诱虫灯、积水、浅水、树洞、落叶堆各按自己的捉法挑；
## 远古虫只能琥珀复苏，金蝉是珍虫之坛的奖励，矿洞里的虫只在考验者手里。地图编号就是出没地图（不再转成原件地名）。
static var MAP_NAMES := _map_names()
static func _map_names() -> Dictionary:
	var loaded=Catalog.load_default(); var out={}
	if loaded.ok:
		for id in loaded.configuration.wild_candidate_ids:
			for habitat in loaded.configuration.species[id].habitat_alternatives:
				for area in habitat.source_location_names: out[area]=area
	return out
# 档案 §12 远古虫子: revived from amber, with the source weights.（只给 2026-11-09 以前放进复苏箱的普通琥珀用）
static var ANCIENT_WEIGHTS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "ANCIENT_WEIGHTS")
## 远古虫加到 14 种（用户 2026-11-09）：新表里有 6 种，新加 8 种先占位——属性照一种原有远古虫（模板）暂定，没图用色块，
## 专属招等招表出来再配；编号自己起（insect_ancient_NN），不在物品总表里。
## 系按习性和斗虫会话一起定（2026-11-10）：照同类现生虫，古螽斯、琥珀螳螂、奇虾改刃，古蜘蛛改毒；写了 element 的盖过模板，星级、数值、打法、体形仍照模板。
const Loc = preload("res://runtime/localization.gd")
const NEW_ANCIENTS={}
## 含虫碎块（用户 2026-11-09）：每种远古虫按身体结构分 3～4 块，凑齐同一种的一整套才能复苏；个头小的封在琥珀里（含虫琥珀），
## 个头大的只留下石头化石（化石块），用法一样（开发定）。分块和哪种算化石是开发定。
static var ANCIENT_PIECES: Dictionary = RuleTables.typed_const(RuleTables.insects(), "ANCIENT_PIECES")
## 挖到碎块时各种远古虫的分量（原有 6 种照原件权重，新加的各 10，暂定）。
static func ancient_weights() -> Dictionary:
	var out=ANCIENT_WEIGHTS.duplicate()
	for name in NEW_ANCIENTS: out[name]=10
	return out
static func ancient_id(name: String) -> String:
	return str(NEW_ANCIENTS[name].id) if NEW_ANCIENTS.has(name) else Catalog.species_id(name)
## 碎块编号“物种编号|部位”；不认识的返回 {}。
static func amber_piece(key: String) -> Dictionary:
	if key.get_slice_count("|")!=2: return {}
	var name=str(metadata(key.get_slice("|",0)).get("name","")); var part=key.get_slice("|",1)
	if not ANCIENT_PIECES.has(name) or not part in ANCIENT_PIECES[name].parts: return {}
	var fossil: bool=ANCIENT_PIECES[name].fossil
	return {"species":key.get_slice("|",0),"species_name":name,"part":part,"fossil":fossil,"name":"%s·%s（%s）" % [name,part,"化石块" if fossil else "含虫琥珀"]}
## 一种远古虫的整套碎块编号。
static func amber_set(species_id: String) -> Array:
	var name=str(metadata(species_id).get("name",""))
	return ANCIENT_PIECES.get(name,{}).get("parts",[]).map(func(p): return "%s|%s" % [species_id,p])
## 试炼之窟琥珀石里挖出碎块（用户 2026-11-09：越深越常见；第 1 层约 10%、第 100 层约 30%，暂定）。roll 是 0～1 的三个随机数。
static var PIECE_CHANCE: Array = RuleTables.typed_const(RuleTables.insects(), "PIECE_CHANCE")
static func dig_piece(depth: int,rolls: Array) -> String:
	if float(rolls[0])>=lerpf(PIECE_CHANCE[0],PIECE_CHANCE[1],clampf(float(depth-1)/99.0,0.0,1.0)): return ""
	var weights=ancient_weights(); var total=0
	for name in weights: total+=int(weights[name])
	var pick=float(rolls[1])*total
	for name in weights:
		pick-=int(weights[name])
		if pick<0:
			var parts: Array=ANCIENT_PIECES[name].parts
			return "%s|%s" % [ancient_id(name),parts[mini(parts.size()-1,int(float(rolls[2])*parts.size()))]]
	return ""
# 档案 §14 net catch: 1★ 92% … 5★ 36%; 2-4★ evenly spaced (provisional).
static var STAR_CATCH: Dictionary = RuleTables.typed_const(RuleTables.insects(), "STAR_CATCH")
# 档案 §14 gives 1★ ×1.0 and 5★ ×1.48 only; 2-4★ are evenly spaced between them (provisional).
static var STAR_MULTIPLIERS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "STAR_MULTIPLIERS")
## 虫池里各星级出现的权重（开发定，同钓鱼）：1★ 10、2★ 7、3★ 4、4★ 2、5★ 1。
static var STAR_WEIGHTS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "STAR_WEIGHTS")
static var _configuration_all={}
static var NATURES: Array = RuleTables.typed_const(RuleTables.insects(), "NATURES")
static var QUALITY_WEIGHTS: Array = RuleTables.typed_const(RuleTables.insects(), "QUALITY_WEIGHTS")
const REACH=104.0
## 食性（用户 2026-11-09）：每种虫照现实分五种；合食性的食物全额加点、照常加好感，不合的点数减半（至少 1 点）、不加好感。
## 吃肉的吃鱼和虫肉；吸花蜜的吃花（总表 flower 类）和蜂蜜。属性果冻什么食性都能吃。
## 名单按新虫表 98 种的现实习性（成虫吃什么）；成虫几乎不进食的（萤火虫、大蚕蛾、蜉蝣）、原创虫、远古虫标暂定。
static var DIETS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "DIETS")
static var INSECT_DIETS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "INSECT_DIETS")
## 一只虫的食性：融合虫跟主体；没列的按杂食（暂定）。
static func diet_of(bug: Dictionary) -> String:
	return str(INSECT_DIETS.get(str(metadata(str(bug.get("species",""))).get("name","")),"杂食"))
## 喂之前的预览（界面显示和会话结算用同一个）：加哪几项、几点、爱不爱吃、好感多少。
## 每项喂养加成有上限（主管 2026-11-10，Insects.NOURISH_CAP）：gain 是这次实际能加的点数，full 是已经喂到上限、这次加不上的项。
static func feed_preview(bug: Dictionary,profile: Dictionary) -> Dictionary:
	if profile.is_empty(): return {}
	var likes=str(profile.get("class",""))=="果冻" or str(profile.get("class","")) in DIETS.get(diet_of(bug),[])
	var points={}; var gain={}; var full=[]
	var fed: Dictionary=bug.get("nourish",{})
	for attr in profile.points:
		points[attr]=int(profile.points[attr]) if likes else maxi(1,int(profile.points[attr])/2)
		var room=maxi(0,Insects.NOURISH_CAP-int(fed.get(attr,0)))
		gain[attr]=mini(int(points[attr]),room)
		if room==0: full.append(attr)
	return {"likes":likes,"diet":diet_of(bug),"points":points,"gain":gain,"full":full,"cap":Insects.NOURISH_CAP,"affection":int(profile.get("affection",0)) if likes else 0}
## 体长（用户 2026-11-09）：每种虫现实中的成虫体长范围，毫米，不算触角、翅、尾须（独角仙不算角，锹形虫算大颚，蝉不算翅）；
## 雌雄差得多的（锹形虫、络新妇、金蛛）取两性合起来的范围。照图鉴资料填，原创虫和远古虫的大小只有大概（暂定）。存档里存 0.1 毫米的整数。
static var LENGTHS_MM: Dictionary = RuleTables.typed_const(RuleTables.insects(), "LENGTHS_MM")
## 一种虫的体长范围（0.1 毫米）；没列的按 10～20 毫米（暂定）。
static func length_range(species_id: String) -> Array:
	return length_range_of(str(metadata(species_id).get("name","")))
static func length_range_of(name: String) -> Array:
	var mm: Array=LENGTHS_MM.get(name,[10,20])
	return [int(round(float(mm[0])*10.0)),int(round(float(mm[1])*10.0))]
## 野外的多半中等个头：三次均匀取平均，特别大、特别小的少见。
static func roll_length(species_id: String,rng: RandomNumberGenerator) -> int:
	var span=length_range(species_id); var place=(rng.randf()+rng.randf()+rng.randf())/3.0
	return int(round(span[0]+place*(span[1]-span[0])))
## 体长在本种范围里的位置（0～1），斗虫算体型倍率用：Insects.size_scale(档, length_place(虫))。
static func length_place(bug: Dictionary) -> float:
	return Insects.length_place(bug.get("length"),length_range(str(bug.get("species",""))))
const WEATHER=["sun","rain","storm","snow","hail","wind","fog"]
## 虫子喜欢的天气（用户 2026-11-08：虫子也要看天气）：见 insect_ecology_catalog.gd 的 _weather。
## 网捉的虫池按这个筛（下雨也算雷雨）；翻石块、拨草丛、摇树、抹蜜、诱虫灯、落叶堆翻出来的虫不爱今天的天气就当没找到。冰雹天外面一只都不出来。
static func weather_of(id: String) -> Array:
	return metadata(id).get("species_weather",WEATHER).duplicate()
static func likes_weather(id: String,weather: String) -> bool:
	return weather in weather_of(id)
## 比较存档里的捕虫配置时不看虫池的天气（2026-11-08 加天气以前的存档照样能读，读进来再换成带天气的）。
static func without_weather(rules: Dictionary) -> Dictionary:
	var out=rules.duplicate(true)
	for source in out:
		if out[source] is Dictionary and out[source].get("pool") is Array:
			for entry in out[source].pool:
				if entry is Dictionary: entry.erase("weather")
	return out
# Authored test-farm positions, not coordinates recovered from the design.
# Shared with UI through Config.capture_sites(), never duplicated by its controller.
const POSITIONS=[[420,780],[560,680],[790,660],[1040,390],[1450,720],[1170,900],[720,920],[120,900],[100,320],[80,530],[410,420],[960,100],[1400,150],[1480,900],[390,910],[620,100]]
static var _configuration={}
static var _configuration_v3={}
## 血量 centre multiplier over the old 体力 table (档案 §11 数值, 实现定); the battle scales damage and healing to match.
const HP_SCALE=3.5
static var _ranges_v2={}
static var _config_hash=""
static var _config_hashes={}
static func _fail(code: String) -> Dictionary: return {"ok":false,"error":code}
static func _ensure() -> bool:
	if not _configuration.is_empty(): return true
	var loaded=Catalog.load_default()
	if not loaded.ok: return false
	var source=loaded.configuration
	var wild={}; var wild_data={}
	for id in source.wild_candidate_ids:
		wild[id]=source.species[id].duplicate(true); wild_data[id]=source.species_data[id].duplicate(true)
	_configuration={"version":1,"species":wild,"core":{"affection_cap":100,"star_slot":"included","teaching_unlocked":false,"star_multipliers":STAR_MULTIPLIERS.duplicate(),"species_data":wild_data,"metamorphosis":{}},"tuning":{"status":"implementation_provisional","map_binding":MAP_NAMES.duplicate(),"hours":[[360,1440]],"weather":WEATHER.duplicate(),"star_weights":STAR_WEIGHTS.duplicate(),"baseline_roaming_slots":8,"quality_weights":QUALITY_WEIGHTS.duplicate(),"iv_distribution":"uniform_integer_0_15","nature_distribution":"uniform_confirmed_11","metamorphosis":"explicit_player_intent","net_level":0}}
	_configuration_v3=_configuration.duplicate(true)
	var all_species=source.species.duplicate(true); var all_data=source.species_data.duplicate(true)
	# 新加的远古虫（用户 2026-11-09，占位）：照模板复制资料，换名字、编号；只进虫箱和复苏，不进野外虫池。
	for name in NEW_ANCIENTS:
		var template=Catalog.species_id(str(NEW_ANCIENTS[name].template)); var id=str(NEW_ANCIENTS[name].id)
		var entry: Dictionary=source.species[template].duplicate(true)
		entry.id=id; entry.content_id=""; entry.name=name; entry.original_name=name; entry.reference_id=""; entry.rig=""; entry.color=str(NEW_ANCIENTS[name].color)
		all_species[id]=entry; all_data[id]=source.species_data[template].duplicate(true)
		if NEW_ANCIENTS[name].has("element"): entry.element=str(NEW_ANCIENTS[name].element); all_data[id].element=entry.element
	_configuration_all=_configuration.duplicate(true); _configuration_all.species=all_species
	# 档案 §11 (用户 2026-11-01, 数值交给实现定): six attributes rolled inside per-species ranges, 10 levels.
	# centre = level-1 value (health = (体力 + 11) × 3.5), range ±20%, and every level adds a tenth of the centre (level 10 ≈ 1.9×).
	var ranged={}
	for id in all_species:
		var base=all_data[id].base; var entry={"element":all_species[id].element,"stars":int(all_species[id].stars),"range":{},"growth":{}}
		_ranges_v2[id]={}
		for attr in Insects.ATTRS:
			var old="体力" if attr=="血量" else attr
			var value=float(base[old])+(11.0 if attr=="血量" else 0.0)
			_ranges_v2[id][attr]=[maxi(1,int(round(value*0.8))),maxi(1,int(round(value*1.2)))]
			value*=HP_SCALE if attr=="血量" else 1.0
			entry.range[attr]=[maxi(1,int(round(value*0.8))),maxi(1,int(round(value*1.2)))]
			entry.growth[attr]=round(value)/10.0  # nearest double to one decimal, so it survives JSON
		entry["length"]=length_range_of(all_species[id].name)
		ranged[id]=entry
	# 用户 2026-11-09：去掉幼虫和蜕变，虫箱里只有成虫。
	_configuration_all.core={"affection_cap":100,"species_data":ranged}
	Insects.POWER=_power_table(all_species,ranged)
	return true
## 强度阶梯的倍率（见 core/insect_domain.gd 的 POWER）：按斗虫实际用的六项（出生区间中值，血量已放大）总和比；普通虫按星级取平均；远古虫按自己星级的类别平均拉到普通虫的 1.3 倍，
## 超自然虫每种拉到 5 星普通虫平均的 1.8 倍（它们原来星级不一，统一到一档）。普通虫不乘。
const ANCIENT_POWER=1.3
const SUPERNATURAL_POWER=1.8
static func _power_table(all_species: Dictionary,ranged: Dictionary) -> Dictionary:
	var sums={}; var counts={}; var ancient_sums={}; var ancient_counts={}
	var total=func(id): return ranged[id].range.values().reduce(func(a,r): return a+(float(r[0])+float(r[1]))/2.0,0.0)
	for id in all_species:
		var star=int(all_species[id].stars); var sp: Dictionary=all_species[id]
		if supernatural_name(str(sp.name)): continue
		if sp.get("ancient",false):
			ancient_sums[star]=float(ancient_sums.get(star,0.0))+total.call(id); ancient_counts[star]=int(ancient_counts.get(star,0))+1
		elif not sp.get("legendary",false):
			sums[star]=float(sums.get(star,0.0))+total.call(id); counts[star]=int(counts.get(star,0))+1
	var out={}
	for id in all_species:
		var star=int(all_species[id].stars); var sp: Dictionary=all_species[id]
		if supernatural_name(str(sp.name)) and counts.has(5): out[id]=snappedf(SUPERNATURAL_POWER*float(sums[5])/counts[5]/maxf(1.0,total.call(id)),0.001)
		elif sp.get("ancient",false) and counts.has(star) and ancient_counts.has(star): out[id]=snappedf(ANCIENT_POWER*(float(sums[star])/counts[star])/(float(ancient_sums[star])/ancient_counts[star]),0.001)
	return out
static func power(species_id: String) -> float:
	_ensure()
	return float(Insects.POWER.get(species_id,1.0))
static func configuration(version: int=2) -> Dictionary:
	if not _ensure(): return {}
	return (_configuration_v3 if version>=3 else _configuration).duplicate(true)
static func core_config() -> Dictionary:
	return _configuration_all.core.duplicate(true) if _ensure() else {}
static func species() -> Dictionary:
	return _configuration_all.species.duplicate(true) if _ensure() else {}
static func metadata(id: String) -> Dictionary:
	return _configuration_all.species.get(id,{}).duplicate(true) if _ensure() else {}
## 捕虫点。第 3 版及以前的配置只有 16 个（旧档的配置、哈希照旧）；第 4 版（2026-11-15）加 ClearMap.CAPTURE_SPOTS_V4 的 24 个。
## 不给版本时是原来的 16 个（旧玩法农场、Config.capture_sites() 和它进的配置指纹照旧）；清透农场认点用 sites(CAPTURE_VERSION)，
## 存档里今天有哪些点看它自己的捕虫配置。
const CAPTURE_VERSION=4
static func sites(version: int=3) -> Dictionary:
	var result={}
	for i in POSITIONS.size(): result["meadow_%d"%i]={"position":POSITIONS[i].duplicate(),"reach":REACH,"name":"草丛 %d"%(i+1)}
	if version>=4:
		var ids=ClearMap.CAPTURE_SPOTS_V4.keys()
		for i in ids.size():
			var spot=ClearMap.capture_habitat_spot(str(ids[i]))
			result[str(ids[i])]={"position":[int(spot.x),int(spot.y)],"reach":REACH,"name":"草丛 %d"%(POSITIONS.size()+i+1)}
	return result
static func capture_points(version: int=1) -> Dictionary:
	var result={}
	var listed=sites(version)
	for id in listed:
		var point=listed[id].position
		result[id]={"source":"net","map":"farm","x":point[0],"y":point[1]}
		if version>=2:
			var spot=ClearMap.capture_habitat_spot(id)
			result[id]={"source":"net","map":ClearMap.capture_habitat(id),"x":int(spot.x),"y":int(spot.y)}
	return result
## 网捉的虫池（2026-11-09 换成新虫）：会网捉的野外虫按出没地图、季节、天气，权重按星级，捉到的概率按星级（档案 §14）。
## 版本 1 只有农场，版本 2 起所有地图，版本 3 起按虫喜欢的天气筛（旧版本的来历校验不看天气）。时段先不分（同一个点一天里的虫固定，见 expected_catch）。
static func capture_rules(version: int=1,with_weather: bool=true) -> Dictionary:
	if not _ensure(): return {}
	var rules=Capture.defaults()
	rules.net.maps=["farm"] if version<2 else MAP_NAMES.keys()
	# 第 4 版（2026-11-15）：网捉不再另卡 6～24 点（原件没这条），一天里（6 点到次日 2 点）都能捉，几点出什么虫照各自的出没时段（会话 _rare_ok）。
	var hours=[[360,1440]] if version<4 else [[360,1560]]
	rules.net.hours=hours.duplicate(true); rules.net.weather=WEATHER.duplicate()
	var ids=_configuration.species.keys(); ids.sort()
	for id in ids:
		var s=_configuration.species[id]
		if not "net" in s.capture_methods: continue
		for habitat in s.habitat_alternatives:
			var maps=[]
			for area in habitat.source_location_names:
				if area in rules.net.maps: maps.append(area)
			if not maps.is_empty(): rules.net.pool.append({"id":id,"kind":"insect","weight":int(STAR_WEIGHTS[str(int(s.stars))]),"catch_chance":float(STAR_CATCH[str(int(s.stars))]),"maps":maps,"seasons":habitat.seasons.duplicate(),"weather":weather_of(id) if with_weather and version>=3 else WEATHER.duplicate(),"hours":hours.duplicate(true)})
	return rules
static func config_hash(version: int=1) -> String:
	# 哈希不算虫池的天气（2026-11-08 加的），存档里记着的哈希照样对得上。
	# 每条命令核对来历都要它，算一次约 20 毫秒；配置在一次运行里不变，各版本只算一次（2026-11-11 找 bug）。
	if version>=2:
		if not _config_hashes.has(version): _config_hashes[version]=L._encode({"configuration":configuration(version),"rules":capture_rules(version,false),"points":capture_points(version),"version":version}).sha256_text()
		return _config_hashes[version]
	if _config_hash=="": _config_hash=L._encode({"configuration":configuration(),"rules":capture_rules(),"points":capture_points()}).sha256_text()
	return _config_hash
static func seed_for(identity: String) -> int:
	return int(identity.sha256_text().substr(0,8).hex_to_int()%2147483648)
## 今天有虫的捕虫点：一半左右（坏天气少些）。第 3 版及以前 16 个里取 8×密度个，第 4 版 40 个里照同样比例取。
static func active_ids(seed_value: int,day: int,weather: String,version: int=3) -> Array:
	var ranked=[]
	var listed=sites(version)
	for id in listed: ranked.append([("%d|%d|density|%s"%[seed_value,day,id]).sha256_text(),id])
	ranked.sort_custom(func(a,b):return a[0]<b[0])
	var count=int((8 if version<4 else listed.size()/2)*Capture.roaming_density(weather)); var active=[]
	for i in count: active.append(ranked[i][1])
	active.sort()
	return active
static func begin_day(capture,day: int,season: String,weather: String,version: int=1) -> Dictionary:
	# A migrated day's rules are kept until its normal settlement. Switch on the
	# candidate aggregate only, so a failed day-end save cannot half-migrate it.
	var before=capture.snapshot()
	if version>=2 and day==int(before.day)+1:
		before.rules=capture_rules(version); before.points=capture_points(version)
		var restored=capture.restore(before)
		if not restored.ok: return restored
	var r=capture.begin_day(day,season,weather)
	if not r.ok or r.get("duplicate",false): return r
	var state=capture.snapshot(); state.active={}
	for id in active_ids(int(state.seed),day,weather,version): state.active[id]=true
	return capture.restore(state)
static func initial_state(version: int=1) -> Dictionary:
	var state={"version":version,"config_hash":config_hash(version),"migration":{},"origins":{}}
	if version>=2: state["map_transition"]=0
	if version>=3: state["roster_transition"]=0
	if version>=4: state["v4_transition"]=0
	return state
static func rules_version(state: Dictionary,day: int) -> int:
	var v=int(state.get("version",1))
	if v>=4 and day>int(state.get("v4_transition",0)): return 4
	if v>=3 and day>int(state.get("roster_transition",0)): return 3
	return 2 if v>=2 and day>int(state.get("map_transition",0)) else 1
## Version 3 -> 4（2026-11-15）：多 24 个捕虫点（明天起），稀有蛋孵化池去掉超自然虫（迁移那天以前放进去的蛋照旧按原来的池子）。
static func upgrade_spots(state: Dictionary,capture: Dictionary,day: int) -> Dictionary:
	if state.get("version")!=3: return _fail("capture_configuration_mismatch")
	var active=rules_version(state,day)
	if L._encode(capture.get("points"))!=L._encode(capture_points(active)) or L._encode(without_weather(capture.get("rules",{})))!=L._encode(without_weather(capture_rules(active))): return _fail("capture_configuration_mismatch")
	var candidate=state.duplicate(true)
	candidate.version=4; candidate.config_hash=config_hash(4); candidate["v4_transition"]=day
	return {"ok":true,"state":candidate}
## 这只蛋按原来的孵化池（含超自然虫）孵：生态第 4 版以前的存档、迁移那天以前放进孵化箱的。
static func legacy_hatch(state: Dictionary,loaded_day: int) -> bool:
	return int(state.get("version",1))<4 or loaded_day<int(state.get("v4_transition",0))
## Version 2 -> 3 adds the new roster from tomorrow; today's stored rules stay version 2.
static func upgrade_roster(state: Dictionary,capture: Dictionary,day: int) -> Dictionary:
	if state.get("version")!=2: return _fail("capture_configuration_mismatch")
	var active=rules_version(state,day)
	if L._encode(capture.get("points"))!=L._encode(capture_points(active)) or L._encode(capture.get("rules"))!=L._encode(capture_rules(active)): return _fail("capture_configuration_mismatch")
	var candidate=state.duplicate(true)
	candidate.version=3; candidate.config_hash=config_hash(3); candidate["roster_transition"]=day
	return {"ok":true,"state":candidate}
static func upgrade_maps(state: Dictionary,insects: Dictionary,capture: Dictionary,identity: String,day: int) -> Dictionary:
	# Reject unknown/tampered old setups before adding a compatibility marker.
	if state.get("version")!=1 or L._encode(capture.get("rules"))!=L._encode(capture_rules()) or L._encode(capture.get("points"))!=L._encode(capture_points()): return _fail("capture_configuration_mismatch")
	var old_capture=Capture.new(); var old_insects=Insects.new(core_config(),42)
	if not old_capture.restore(capture).ok or not old_insects.load_snapshot(insects).ok or not valid_state(state,insects,capture,identity,day): return _fail("invalid_insect_ecology")
	var candidate=state.duplicate(true)
	candidate.version=2; candidate.config_hash=config_hash(2); candidate["map_transition"]=day
	return {"ok":true,"state":candidate}
static func migrate_state(insects: Dictionary,capture: Dictionary,day: int) -> Dictionary:
	var state=initial_state()
	var ids=capture.active.keys(); ids.sort()
	state.migration={"from_version":8,"day":day,"active_ids":ids}
	for id in insects.bugs:
		state.origins[id]={"kind":"legacy_v8","day":day,"initial":insects.bugs[id].duplicate(true)}
	return state
## A new insect: every attribute rolled inside its species range (档案 §11, 用户 2026-11-01).
## adult=false 只给测试造旧档幼虫用。
static func generated(identity: String,id: String,event: String,adult: bool=true) -> Dictionary:
	if not _ensure() or not _configuration_all.species.has(id): return {}
	var definition=_configuration_all.species[id]; var data=_configuration_all.core.species_data[id]
	var rng=RandomNumberGenerator.new()
	rng.seed=(identity+"|insect_generation_v2|"+event).sha256_text().substr(0,15).hex_to_int()
	var bug={"id":"bug:"+event.sha256_text(),"species":id,"element":definition.element,"adult":definition.adult,"level":1,"affection":0,"stars":int(definition.stars),"stats":{},"fed":{},"growth":data.growth.duplicate(true),"skills":[]}
	for attribute in Insects.ATTRS:
		bug.stats[attribute]=rng.randi_range(int(data.range[attribute][0]),int(data.range[attribute][1])); bug.fed[attribute]=0
	var out=mature(bug) if adult else bug
	out["length"]=roll_length(str(out.species),rng)
	out.flight_tier=FusionEngine.native_flight(out.species)
	return out
## 去掉幼虫（用户 2026-11-09）：新虫表已经没有幼虫；这里兜底——资料或存档里万一有幼虫，一律换成它的成虫，属性按区间位置换算。
static func adult_form(id: String) -> String:
	var rule=metadata(id).get("metamorphosis",{}).get("rule") if not metadata(id).get("adult",true) else null
	return str(rule.target_species) if rule is Dictionary and _configuration_all.species.has(str(rule.target_species)) else id
static func mature(bug: Dictionary) -> Dictionary:
	if bug.get("adult",true) or not _ensure(): return bug
	var target=adult_form(str(bug.species)); var data=_configuration_all.core.species_data
	if target==str(bug.species) or not data.has(target) or not data.has(str(bug.species)): return bug
	var out=bug.duplicate(true)
	out.stats=Insects.rescale(bug.stats,data[bug.species].range,data[target].range)
	out.species=target; out.adult=true; out.element=data[target].element; out.growth=data[target].growth.duplicate(true); out.stars=int(data[target].stars)
	return out
## 虫子存档 3 -> 4（用户 2026-11-09）：幼虫换成成虫，出生、繁殖、旧档记录里的幼虫一起换，旧档照样读；
## 每只虫补上体长：能按来源重算的照重算，繁殖、融合、更早的旧档按编号定一个（多半中等个头）。
static func upgrade_adults(insects: Dictionary,ecology: Dictionary,identity: String) -> Dictionary:
	if not (insects.get("version") is int or insects.get("version") is float) or int(insects.version)!=3: return {"ok":true,"insects":insects,"ecology":ecology}
	if not insects.get("bugs") is Dictionary or not ecology.get("origins") is Dictionary: return _fail("invalid_insect_ecology")
	var out=insects.duplicate(true); var eco=ecology.duplicate(true); out.version=Insects.VERSION
	# 血统：旧档繁殖出来的按出生先后补上代数（父母不在了按野生算）。
	var bred=eco.origins.keys().filter(func(k): return eco.origins[k] is Dictionary and eco.origins[k].get("kind","")=="bred" and out.bugs.get(k) is Dictionary)
	bred.sort_custom(func(a,b): return int(eco.origins[a].get("day",0))<int(eco.origins[b].get("day",0)))
	for id in bred:
		var top=1
		for parent in eco.origins[id].get("parents",[]):
			if out.bugs.get(str(parent)) is Dictionary: top=maxi(top,Insects.generation_of(out.bugs[str(parent)]))
		out.bugs[id]["generation"]=top+1
		if eco.origins[id].get("initial") is Dictionary: eco.origins[id].initial["generation"]=top+1
	for id in out.bugs:
		if not out.bugs[id] is Dictionary: return _fail("invalid_insect_ecology")
		var bug=mature(out.bugs[id]); var origin=eco.origins.get(id,{})
		var baseline=_origin_baseline(identity,origin,bug) if origin is Dictionary else {}
		var rng=RandomNumberGenerator.new(); rng.seed=(identity+"|insect_length_v4|"+str(id)).sha256_text().substr(0,15).hex_to_int()
		bug["length"]=int(baseline.length) if baseline.has("length") else roll_length(str(bug.species),rng)
		# 升级学招（用户 2026-11-09）：原来按等级现算的招写成明确的招表。
		if not bug.has("parts") and bug.get("skills",[]).is_empty(): bug.skills=skills_for(str(bug.species),int(bug.get("level",1)))
		out.bugs[id]=bug
		if origin is Dictionary and origin.get("initial") is Dictionary:
			origin.initial=mature(origin.initial); origin.initial["length"]=bug.length
	return {"ok":true,"insects":out,"ecology":eco}
## 存档升级: insects from before the six-attribute rules. Regenerable origins take the new roll for
## their event; bred, legacy and other recorded insects keep their place in the range (old 0-15 IV).
static func convert_bug(old: Dictionary) -> Dictionary:
	var data=core_config().species_data.get(str(old.get("species","")),{})
	if data.is_empty(): return {}
	var bug={"id":old.id,"species":old.species,"element":data.element,"adult":old.adult,"level":mini(int(old.level),Insects.MAX_LEVEL),"affection":int(old.affection),"stars":int(data.stars),"stats":{},"fed":{},"growth":data.growth.duplicate(true),"skills":[]}
	if old.has("legendary"): bug["legendary"]=old.legendary
	if old.has("xp"):
		bug["xp"]=mini(int(old.xp),Insects.xp_for_level(Insects.MAX_LEVEL)); bug.level=Insects.level_for_xp(int(bug.xp))
	for attr in Insects.ATTRS:
		var old_name="体力" if attr=="血量" else attr
		var r=data.range[attr]
		bug.stats[attr]=int(round(r[0]+(r[1]-r[0])*clampf(float(old.get("iv",{}).get(old_name,0))/15.0,0.0,1.0)))
		bug.fed[attr]=mini(Insects.FED_CAP,int(old.get("training",{}).get(old_name,0)))
	for key in ["last_feed","reared"]:
		if old.has(key): bug[key]=old[key]
	return bug
## Version 2 -> 3: the first-draft roll keeps its place in the species range; growth follows the new table.
static func _from_v2(old: Dictionary) -> Dictionary:
	var data=core_config().species_data.get(str(old.get("species","")),{})
	if data.is_empty() or not old.get("stats") is Dictionary or not _ranges_v2.has(old.species): return {}
	var bug=old.duplicate(true)
	bug.stats=Insects.rescale(old.stats,_ranges_v2[old.species],data.range); bug.growth=data.growth.duplicate(true)
	return bug
static func upgrade_insects(insects: Dictionary,ecology: Dictionary,identity: String) -> Dictionary:
	if not insects.get("version") is float and not insects.get("version") is int or not int(insects.version) in [1,2]: return {"ok":true,"insects":insects,"ecology":ecology}
	var v1=int(insects.version)==1; var convert=convert_bug if v1 else _from_v2
	if not insects.get("bugs") is Dictionary or not insects.get("pairs") is Dictionary or not ecology.get("origins") is Dictionary: return _fail("invalid_insect_ecology")
	var out=insects.duplicate(true); var eco=ecology.duplicate(true); out.version=3
	for box in out.pairs.keys():
		if out.pairs[box].get("mode")!="breed": out.pairs.erase(box)
	for id in out.bugs:
		var bug=convert.call(out.bugs[id])
		if bug.is_empty(): return _fail("invalid_insect_ecology")
		var origin=eco.origins.get(id,{})
		if origin is Dictionary and origin.get("initial") is Dictionary:
			var initial=convert.call(origin.initial)
			if initial.is_empty(): return _fail("invalid_insect_ecology")
			if origin.kind=="bred" and v1: initial.level=1; initial.erase("xp")
			origin.initial=initial
			bug.stats=mature(initial).stats if int(origin.get("metamorphosed_day",0))>0 and bug.species!=initial.species else initial.stats.duplicate()
		elif origin is Dictionary:
			var expected=_origin_baseline(identity,origin,bug)
			if not expected.is_empty():
				for key in ["stats","species","element","growth","stars","adult"]: bug[key]=expected[key]
		out.bugs[id]=bug
	return {"ok":true,"insects":out,"ecology":eco}
## The record an origin regenerates (already the adult form; {} when not regenerable).
static func _origin_baseline(identity: String,origin: Dictionary,bug: Dictionary) -> Dictionary:
	var baseline={}
	match str(origin.get("kind","")):
		"capture","found": baseline=generated(identity,str(origin.get("species","")),str(origin.get("event","")))
		"hatched","revived": baseline=generated(identity,str(origin.species),"%s|%s|%d" % ["hatch" if origin.kind=="hatched" else "revive",origin.plot,int(origin.loaded_day)])
		"gift": baseline=generated("gift|"+str(origin.gift),str(origin.species),str(origin.event))
		"traded": baseline=generated("trade|"+str(origin.get("npc","")),str(origin.species),str(origin.event))
		"restored": baseline=generated(identity,str(origin.get("species","")),"restore|%s|%d" % [str(origin.get("plot","")),int(origin.get("loaded_day",0))])
		"won": baseline=generated("trainer|"+str(origin.trainer),str(origin.species),str(origin.event))
		"spirit": baseline=spirit_bug(str(origin.get("species","")))  # 超自然虫（2026-11-13）
	if baseline.is_empty(): return {}
	if origin.kind in ["gift","won","traded"]: baseline.level=mini(int(origin.level),Insects.MAX_LEVEL)
	return baseline
static func capture_origin(species_id: String,day: int,point: String,event: String,algorithm: int=1,net_level: int=0,bonus: float=0.0) -> Dictionary:
	var origin={"kind":"capture","algorithm":algorithm,"species":species_id,"day":day,"point":point,"event":event,"metamorphosed_day":0}
	if algorithm>=2: origin["net_level"]=net_level; origin["bonus"]=bonus
	return origin
## 某个存档某天的天气，核对按天气捉到的虫用（2026-11-11 起天气随存档：捕虫种子和时钟种子取自同一个存档号，见 weather_calendar.gd）。
static func weather_on(day: int, seed_value: int) -> String:
	return WeatherCalendar.weather_on(WeatherCalendar.seed_from_capture(seed_value), day)
## weather_aware：2026-11-08 起捉到的虫（来历第 3 种算法）按那天的天气筛虫池，和捕虫时一样；以前捉的照旧不看天气。
## 按权重挑一条（同捕虫核心 capture_sources.gd：roll × 总权重，依次减去各条权重）。
static func _weighted(candidates: Array,roll: float) -> Dictionary:
	var total=0.0
	for entry in candidates: total+=float(entry.get("weight",1))
	var pick=roll*total
	for entry in candidates:
		pick-=float(entry.get("weight",1))
		if pick<0: return entry
	return candidates.back()
## 结果只由参数和固定配置决定，按参数记下（2026-11-10：每条命令都要逐只核对捉来的虫，每只都重建一遍捕虫规则和点位，
## 后期存档 152 只虫，每条命令光这一步就要 180 毫秒；写法同 weather_on）。
static var _catch_memo := {}
static func expected_catch(seed_value: int,day: int,point: String,version: int=1,net_level: int=0,bonus: float=0.0,weather_aware: bool=false) -> String:
	var memo_key="%d|%d|%s|%d|%d|%s|%s" % [seed_value,day,point,version,net_level,str(bonus),str(weather_aware)]
	if not _catch_memo.has(memo_key):
		if _catch_memo.size() > 20000: _catch_memo.clear()
		_catch_memo[memo_key]=_expected_catch(seed_value,day,point,version,net_level,bonus,weather_aware)
	return _catch_memo[memo_key]
static func _expected_catch(seed_value: int,day: int,point: String,version: int,net_level: int,bonus: float,weather_aware: bool) -> String:
	var weather=weather_on(day,seed_value) if weather_aware else ""
	# All supported species share the explicit hours/weather tuning. Thus the
	# original species/catch roll can also be checked after later days and reloads.
	var season=Capture.SEASONS[int((day-1)/28)%4]; var candidates=[]
	var map_id=capture_points(version).get(point,{}).get("map","")
	for entry in capture_rules(version).net.pool:
		if entry.seasons.has(season) and entry.maps.has(map_id) and (weather=="" or not entry.has("weather") or weather in entry.weather or (weather=="storm" and "rain" in entry.weather)): candidates.append(entry)
	if candidates.is_empty(): return ""
	var rng=RandomNumberGenerator.new(); var key="%d|%s|0"%[day,point]
	rng.seed=int((str(seed_value)+"|"+key+"|species").hash())
	var picked=_weighted(candidates,rng.randf())
	rng.seed=int((str(seed_value)+"|"+key+"|catch").hash())
	if rng.randf()>=minf(1.0,float(picked.get("catch_chance",0.92))+net_level*0.05+bonus): return ""
	return picked.id
# 档案 §14 主动技能 (21). Effects map onto the battle core; "-1/+1 级" is ×0.8 / ×1.25, rest heals 40 and
# poison mist lasts 8 s (provisional). Hit rates, halved cooldown and secondary poison chances are not modelled yet.
static var SKILLS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "SKILLS")
## 技能手法（用户 2026-11-01，开发定（用户 2026-11-09 授权））：斗虫时怎么出手，见 core/battle_tactics.gd 的 MOVES；数值仍按上表。
static var SKILL_MOVES: Dictionary = RuleTables.typed_const(RuleTables.insects(), "SKILL_MOVES")
# Levels at which a species learns its next skill in table order (provisional; the source says only "by levelling").
static var SKILL_LEVELS: Array = RuleTables.typed_const(RuleTables.insects(), "SKILL_LEVELS")
## Active skills a species knows at a level: its table skills learned by level, the last four kept.
## 出生记录里没有、之后才可能出现的字段：经验、伤势、再生、新规则喂养与次数、标记、异色。
const LATER_FIELDS=["xp","injuries","regen","nourish","feeds","marks","shiny","gu","learn"]
static func _later_fields(bug: Dictionary, initial: Dictionary) -> int:
	return LATER_FIELDS.filter(func(k): return bug.has(k) and not initial.has(k)).size()
## 新虫（2026-11-09）没写在上面技能表里的，按体型模板学（开发定，按表里的顺序随等级学会）。
static var SHAPE_SKILLS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "SHAPE_SKILLS")
## 一种虫能学的普通招（按学会的先后）：斗虫招表逐种分招优先（2026-11-10），其次旧技能表，都没有按体型模板。
static func table_skills(species_id: String) -> Array:
	var name=str(metadata(species_id).get("name",""))
	if BattleSkills.SPECIES.has(name): return BattleSkills.SPECIES[name].duplicate()
	var out=_legacy_skills(species_id)
	return out if not out.is_empty() else SHAPE_SKILLS.get(str(metadata(species_id).get("shape","")),["撞击","啃咬","休息"]).duplicate()
## 旧技能表里这种虫的普通招（逐种分招以前写进存档的招表照样认）。
static func _legacy_skills(species_id: String) -> Array:
	var name=str(metadata(species_id).get("name","")); var out=[]
	for skill in SKILLS:
		if name in SKILLS[skill].species and not SKILLS[skill].get("exclusive",false): out.append(skill)
	return out
static func skills_for(species_id: String,level: int) -> Array:
	var name=str(metadata(species_id).get("name",""))
	var own=[]
	for skill in SKILLS:
		if name in SKILLS[skill].species and SKILLS[skill].get("exclusive",false): own.append(skill)
	var learnable=table_skills(species_id)
	var known=0
	for threshold in SKILL_LEVELS:
		if level>=threshold: known+=1
	var learned=learnable.slice(0,mini(known,learnable.size()))
	# 远古专属技能一直带着，普通技能留最后学会的几个，合起来最多 4 个。
	if learned.size()>4-own.size(): learned=learned.slice(learned.size()-(4-own.size()))
	return own+learned
## 融合虫的外观（用户 2026-11-09）：身体、头、颚或角、翅、腿（几对一起）各从两只里随机选一只的。
## 部件对不上（开发定）：两只的腿对数不一样时，腿跟着身体走（蜘蛛的身子配蜘蛛的八条腿）。
static func fusion_looks(main: String,other: String,seed_text: String,legs_match: bool) -> Dictionary:
	var rng=RandomNumberGenerator.new(); rng.seed=("fusion_looks|"+seed_text).sha256_text().substr(0,15).hex_to_int()
	var looks={}
	for part in Insects.LOOK_PARTS: looks[part]=main if rng.randf()<0.5 else other
	if not legs_match: looks.legs=looks.body
	return looks
## 这种虫自己的东西（虫箱、图鉴显示用，2026-11-12 主管定；数据由斗虫会话配）：
## unique 专属招名（新名单读 BattleSkills.UNIQUE；远古虫读本文件 SKILLS 里带 exclusive 的），unique_level 几级学会（0 是一直带着，远古虫），
## trait 专属特性编号（BattleSkills.TRAITS，名字和说明在文本表 battle.trait.<编号>.name/.text）。没有的给空字符串。
static func own_kit(species_id: String) -> Dictionary:
	var name=str(metadata(species_id).get("name",""))
	var out={"unique":"","unique_level":0,"trait":str(BattleSkills.TRAITS.get(name,""))}
	for skill in SKILLS:
		if name in SKILLS[skill].species and SKILLS[skill].get("exclusive",false): out.unique=skill; return out
	if BattleSkills.UNIQUE.has(name):
		out.unique=str(BattleSkills.UNIQUE[name])
		var at=table_skills(species_id).find(out.unique)
		out.unique_level=int(SKILL_LEVELS[at]) if at>=0 and at<SKILL_LEVELS.size() else 0
	return out
## 远古专属技能（融合时不能挑）。
static func exclusive_skill(name: String) -> bool:
	return SKILLS.get(name,{}).get("exclusive",false)
## 本殿的正式个体资料。几何、器官与评分共用第三轮引擎。
const FusionEngine = preload("res://runtime/insect_fusion.gd")
static var _fusion_engine: FusionEngine
static var _fusion_history := "res://config/insect_fusion_history"
static var _previous_fusion: FusionEngine
static func fusion_engine(plan: Dictionary = {}) -> FusionEngine:
	if _fusion_engine == null: _fusion_engine = FusionEngine.new()
	var digest: String = str(plan.get("art_version",plan.get("lookup_sha256","")))
	if digest.is_empty() or digest == _fusion_engine.release_id: return _fusion_engine
	if digest.length() == 64 and digest.is_valid_hex_number(false):
		var folder := _fusion_history.path_join(digest)
		if _previous_fusion != null and _previous_fusion.pack_dir == folder: return _previous_fusion
		if FileAccess.file_exists(folder.path_join("originals.json")):
			var previous := FusionEngine.new(folder)
			if previous.release_id == digest:
				_previous_fusion = previous
				return previous
	return _fusion_engine

static func fusion_parent(bug: Dictionary, plan: Dictionary = {}) -> Dictionary:
	var engine := fusion_engine(plan)
	var p := engine.parent(str(bug.species))
	if p.is_empty(): return {}
	if bug.has("length"): p.length_mm = int(bug.length) / 10.0
	p.skills = known_skills(bug).filter(func(skill): return engine.rules.skills.has(skill) and not forbidden_inheritance(str(bug.species),skill))
	return p

static func forbidden_inheritance(species_id: String, skill: String) -> bool:
	return exclusive_skill(skill) or (metadata(species_id).get("ancient",false) and own_kit(species_id).unique == skill)

static func flight_tier(bug: Dictionary) -> String:
	if bug.has("fusion_plan"):
		var plan: Dictionary = bug.fusion_plan
		if plan.has("flight_tier"): return plan.flight_tier
		return fusion_engine(plan).flight_tier(plan.parents,int(plan.body),int(plan.mask),int(plan.scale_profile),int(plan.grade))
	if bug.has("flight_tier"): return bug.flight_tier
	# 五部位旧档未记录比例，用已存的翅供体；缺翅字段时沿用主体。
	return FusionEngine.native_flight(str(bug.get("looks",{}).get("wings",bug.get("species",""))))

static func fusion_choices(plan: Dictionary, historical_choices: bool = false) -> Dictionary:
	var engine := fusion_engine(plan)
	var traits := engine.battle_traits(plan,historical_choices)
	var choices: Array = traits.allowed.duplicate()
	var unique_count := choices.filter(func(skill): return skill in engine.meta.unique).size()
	if choices.size() - maxi(0, unique_count - 1) < 4:
		for skill in engine.rules.default_skills[traits.action_shape]:
			if not skill in choices and engine._missing(skill,traits.tags,engine.rules.skills).is_empty(): choices.append(skill)
	var passives := {}
	for i in 2:
		var p: Dictionary = plan.parents[i]
		if p.passive in traits.passive_options: passives[["a","b"][i]] = p.passive
	if passives.is_empty(): passives["default"] = traits.passive
	return {"skills":choices,"passives":passives,"unique":engine.meta.unique,"elements":traits.elements,"tags":traits.tags}

static func valid_fusion_choices(skills: Variant, options: Dictionary) -> bool:
	if not skills is Array or skills.size() > 4: return false
	var unique := 0
	var seen := {}
	for skill in skills:
		if not skill is String or skill not in options.skills or seen.has(skill): return false
		seen[skill] = true
		if skill in options.unique: unique += 1
	return unique <= 1

## What an insect knows: a fused insect keeps the skills chosen at fusion; 2026-11-09 起玩家的虫都有明确的招表
## （得到时按等级写好，之后升级二选一学）；没写招表的（对手、旧数据）按等级现算。
static func known_skills(bug: Dictionary) -> Array:
	if bug.get("skills",[]).is_empty() and not bug.has("parts"): return skills_for(str(bug.species),int(bug.level))
	return current_skills(bug)
## 招表重配以后（2026-11-12 三层方案，主管定）：存档里按旧招表写的招，读出来时按新招表、按等级重算——旧招清掉，新表里该会的自动会；
## 秘传招和另外得来的招（BattleSkills 的 secret、GRANTED）留着。全是新表里的招就原样不动（玩家升级时自己挑的不改）。
## 这里只管读出来的样子；存档里的数据过夜结算时写回（game_session 日终），存档不作废。
static func current_skills(bug: Dictionary) -> Array:
	var stored: Array=bug.get("skills",[])
	if bug.has("fusion_plan"): return stored.duplicate()
	var allowed=learnable(bug)
	for species in (bug.parts if bug.has("parts") else [bug.species]):
		for skill in skills_for(str(species),Insects.MAX_LEVEL):
			if not skill in allowed: allowed.append(skill)
	var extra=func(s): return BattleSkills.SKILLS.get(s,{}).get("secret",false) or s in BattleSkills.GRANTED
	var kept=stored.filter(func(s): return s in allowed or extra.call(s))
	if kept.size()==stored.size(): return stored.duplicate()
	# 有旧招：按本种（融合虫按主体）的新表和等级重算；还认的招留着，另外得来的招接在后面（位置不够就少带几个普通招）。
	var fresh=skills_for(str(bug.species),int(bug.get("level",1)))
	var special=kept.filter(func(s): return not s in allowed)
	var normal=kept.filter(func(s): return s in allowed)
	if bug.has("parts"): fresh=normal+fresh.filter(func(s): return not s in normal)
	var own=fresh.filter(func(s): return exclusive_skill(s))
	var rest=fresh.filter(func(s): return not exclusive_skill(s))
	var room=maxi(0,4-own.size()-special.size())
	if rest.size()>room: rest=rest.slice(0,room) if bug.has("parts") else rest.slice(rest.size()-room)
	return own+rest+special
## 存档里这只虫的招是不是还按旧招表写着（读出来和存着的不一样）。
static func skills_outdated(bug: Dictionary) -> bool:
	return not bug.get("skills",[]).is_empty() and current_skills(bug)!=bug.skills
## 一只虫能学的招（用户 2026-11-09）：本种招表里的普通招；融合虫两种虫的都能学。远古专属招天生带着，不在这里。
## 新表的虫没写在技能表里的按体型模板学（同 skills_for）。
static func learnable(bug: Dictionary, historical_choices: bool = false) -> Array:
	var out=[]
	for species in (bug.parts if bug.has("parts") else [bug.species]):
		for skill in table_skills(str(species)):
			if not skill in out: out.append(skill)
	if bug.has("fusion_plan"):
		var plan: Dictionary = bug.fusion_plan
		var choices := fusion_choices(plan,historical_choices)
		var engine := fusion_engine(plan)
		out = out.filter(func(skill): return engine.rules.skills.has(skill) and engine._missing(skill,choices.tags,engine.rules.skills).is_empty() and not bug.parts.any(func(id): return forbidden_inheritance(id,skill)))
		for skill in choices.skills:
			if skill not in out: out.append(skill)
	return out
## 升级时的两个选项（还没学会的里挑两个；只剩一两个就全给）。按虫、等级和现在会的招定，界面和命令看到的一样。
static func learn_options(bug: Dictionary) -> Array:
	if int(bug.get("learn",0))<1: return []
	var known=known_skills(bug); var pool=learnable(bug).filter(func(s): return not s in known)
	pool.sort()
	if pool.size()<=2: return pool
	var key=("learn|%s|%d|%s" % [str(bug.id),int(bug.get("learn",0)),",".join(known)]).sha256_text()
	var first=key.substr(0,8).hex_to_int()%pool.size(); var second=(first+1+key.substr(8,8).hex_to_int()%(pool.size()-1))%pool.size()
	return [pool[first],pool[second]]
## 存档里的招表要对得上：普通招是本种（融合虫两种）能学的，远古专属招只给它自己（秘传招等招表出来再接）。
static func valid_skill_list(bug: Dictionary) -> bool:
	if bug.has("fusion_plan"):
		var historical: bool = not bug.fusion_plan.has("flight_tier")
		var options := fusion_choices(bug.fusion_plan,historical)
		options.skills = learnable(bug,historical)
		return valid_fusion_choices(bug.skills,options)
	var allowed=learnable(bug)
	for species in (bug.parts if bug.has("parts") else [bug.species]):
		# 逐种分招（2026-11-10）以前按旧技能表、体型模板写好的招表照样认。
		for skill in skills_for(str(species),Insects.MAX_LEVEL)+_legacy_skills(str(species))+SHAPE_SKILLS.get(str(metadata(str(species)).get("shape","")),["撞击","啃咬","休息"]):
			if not skill in allowed: allowed.append(skill)
		# 2026-11-12 招表重配以前写好的招照样认（读出来时换成新招，见 current_skills）。
		for skill in BattleSkills.PRIOR_SPECIES.get(str(metadata(str(species)).get("name","")),[]):
			if not skill in allowed: allowed.append(skill)
	return bug.skills.all(func(s): return s in allowed)
## The species whose passive an insect uses (a fused insect's chosen one).
static func passive_species(bug: Dictionary) -> String:
	return str(bug.get("passive",bug.get("species","")))
## Battle-core skill entries for skill names.
static func battle_skills(names: Array) -> Array:
	var out=[]
	for name in names:
		# 斗虫招表里的招（含改名的疾风、鳞粉、吐丝和改成远程的流光）按招表条目。
		var listed=str(BattleSkills.RENAMED.get(name,name))
		if BattleSkills.SKILLS.has(listed): out.append(BattleSkills.entry(listed)); continue
		if not SKILLS.has(name): continue
		var entry=SKILLS[name].duplicate(true); entry.erase("species"); entry["id"]=str(name)
		if entry.get("exclusive",false): entry["unique"]=true
		if SKILL_MOVES.has(name): entry["move"]=SKILL_MOVES[name]
		out.append(entry)
	var conditions: Dictionary = RuleTables.doc("res://config/insect_fusion_rules.json").skills
	for entry in out:
		if ["能飞"] in conditions.get(entry.id,[]): entry.requires_flight = true
	return out
## The species roaming at a point today (what the player sees), independent of whether the net lands.
## weather 给了时只挑今天天气里会出来的虫（2026-11-08；雷雨也算下雨），只用来在捕虫点上显示。
static func roaming_species(seed_value: int,day: int,point: String,rules: Dictionary,points: Dictionary,weather: String="") -> String:
	var season=Capture.SEASONS[int((day-1)/28)%4]; var candidates=[]
	var map_id=points.get(point,{}).get("map","")
	for entry in rules.get("net",{}).get("pool",[]):
		if entry.seasons.has(season) and entry.maps.has(map_id) and (weather=="" or not entry.has("weather") or weather in entry.weather or (weather=="storm" and "rain" in entry.weather)): candidates.append(entry)
	if candidates.is_empty(): return ""
	var rng=RandomNumberGenerator.new(); rng.seed=int((str(seed_value)+"|"+"%d|%s|0"%[day,point]+"|species").hash())
	return _weighted(candidates,rng.randf()).id
static func valid_state(value: Variant,insects: Dictionary,capture: Dictionary,identity: String,day: int) -> bool:
	if not value is Dictionary or not L._integer(value.get("version"),1,4): return false
	var mapped=int(value.version)>=2
	var fields=["version","config_hash","migration","origins"]
	if mapped: fields.append("map_transition")
	if int(value.version)>=3: fields.append("roster_transition")
	if int(value.version)>=4: fields.append("v4_transition")
	if value.size()!=fields.size() or not L._keys(value,fields): return false
	if mapped and not L._integer(value.map_transition,0,day): return false
	if int(value.version)>=3 and not L._integer(value.roster_transition,0,day): return false
	if int(value.version)>=4 and not L._integer(value.v4_transition,0,day): return false
	if not value.get("config_hash") is String or value.config_hash!=config_hash(int(value.version)) or not value.get("migration") is Dictionary or not value.get("origins") is Dictionary: return false
	var migration=value.migration
	if not migration.is_empty():
		if migration.size()!=3 or not L._keys(migration,["from_version","day","active_ids"]) or not L._integer(migration.get("from_version"),8,8) or not L._integer(migration.get("day"),1,day) or not migration.get("active_ids") is Array: return false
		var seen={}
		for point in migration.active_ids:
			if not point is String or not point in ["meadow_0","meadow_1","meadow_2","meadow_3","meadow_4","meadow_5","meadow_6","meadow_7"] or seen.has(point): return false
			seen[point]=true
	var expected=migration.active_ids.duplicate() if not migration.is_empty() and migration.day==day else active_ids(int(capture.seed),day,capture.weather,rules_version(value,day) if mapped else 1)
	var actual=capture.active.keys(); expected.sort(); actual.sort()
	if actual!=expected or value.origins.size()!=insects.bugs.size(): return false
	for id in insects.bugs:
		if not value.origins.has(id): return false
		var origin=value.origins[id]; var bug=insects.bugs[id]
		if not origin is Dictionary or not origin.get("kind") is String: return false
		if bug.has("flight_tier") and (bug.has("parts") or bug.flight_tier!=FusionEngine.native_flight(bug.species)): return false
		if bug.has("fusion_plan") and (origin.kind!="fused" or not origin.has("return_parents")): return false
		if origin.kind=="legacy_v8":
			if migration.is_empty() or origin.size()!=3 or not L._keys(origin,["kind","day","initial"]) or not L._integer(origin.get("day"),int(migration.day),int(migration.day)) or not origin.get("initial") is Dictionary: return false
			var initial=origin.initial; var validator=Insects.new({},42)
			if not validator.valid_bug(initial) or initial.get("id")!=id or not L._integer(initial.get("reared"),0,int(origin.day)-1) or not L._integer(initial.get("last_feed"),-1,int(origin.day)-1): return false
			for key in initial:
				if key not in ["affection","fed","last_feed","reared","level","xp","skills"] and (not bug.has(key) or L._encode(bug[key])!=L._encode(initial[key])): return false
			if not valid_skill_list(bug): return false
			if (int(bug.level)!=int(initial.level) and not bug.has("xp")) or int(bug.level)<int(initial.level): return false
			if bug.size()!=initial.size()+_later_fields(bug,initial) or bug.reared!=initial.reared+day-int(origin.day) or bug.affection<initial.affection or bug.last_feed<initial.last_feed: return false
			for attribute in Insects.ATTRS:
				if bug.fed[attribute]<initial.fed[attribute]: return false
		elif origin.kind=="capture":
			if not L._integer(origin.get("algorithm"),1,3 if mapped else 1): return false
			var origin_fields=["kind","algorithm","species","day","point","event","metamorphosed_day"]
			if origin.algorithm>=2: origin_fields.append_array(["net_level","bonus"])
			if origin.size()!=origin_fields.size() or not L._keys(origin,origin_fields): return false
			if not origin.get("species") is String or not _configuration_all.species.has(origin.species) or not L._integer(origin.get("day"),1,day) or not origin.get("point") is String or not sites(CAPTURE_VERSION).has(origin.point) or not origin.get("event") is String or origin.event!="capture|%d|%s|0"%[int(origin.day),origin.point] or not L._integer(origin.get("metamorphosed_day"),0,day): return false
			var version=1; var net_level=0; var bonus=0.0
			if origin.algorithm>=2:
				if origin.day<value.map_transition or not L._integer(origin.get("net_level"),0,100) or not (origin.get("bonus") is int or origin.get("bonus") is float) or not is_finite(float(origin.bonus)) or origin.bonus<0 or origin.bonus>1: return false
				version=rules_version(value,int(origin.day)); net_level=int(origin.net_level); bonus=float(origin.bonus)
			elif mapped and origin.day>value.map_transition: return false
			if expected_catch(int(capture.seed),int(origin.day),origin.point,version,net_level,bonus,int(origin.algorithm)==3)!=origin.species: return false
			if not _matches_baseline(identity,id,bug,origin,day): return false
			if int(origin.day)==day and (not capture.events.has(origin.event) or not capture.used.has(origin.point)): return false
		elif origin.kind in ["revived","hatched"]:
			var hatched=origin.kind=="hatched"
			if origin.size()!=6 or not L._keys(origin,["kind","plot","loaded_day","day","species","metamorphosed_day"]) or not origin.get("plot") is String or not L._integer(origin.get("loaded_day"),1,day) or not L._integer(origin.get("day"),int(origin.loaded_day)+(3 if hatched else 5),day) or not L._integer(origin.get("metamorphosed_day"),0,day): return false
			if (hatched_species(identity,origin.plot,int(origin.loaded_day),legacy_hatch(value,int(origin.loaded_day))) if hatched else revived_species(identity,origin.plot,int(origin.loaded_day)))!=origin.species: return false
			var shaped=origin.duplicate(true); shaped["event"]="%s|%s|%d" % ["hatch" if hatched else "revive",origin.plot,int(origin.loaded_day)]
			if not _matches_baseline(identity,id,bug,shaped,day): return false
		elif origin.kind=="restored":
			# 凑齐一套碎块复苏的远古虫（用户 2026-11-09）：玩家选的种类，5 天后出；按复苏箱和放进去那天生成。
			if origin.size()!=6 or not L._keys(origin,["kind","plot","loaded_day","day","species","metamorphosed_day"]) or not origin.get("plot") is String or not L._integer(origin.get("loaded_day"),1,day) or not L._integer(origin.get("day"),int(origin.loaded_day)+5,day) or not L._integer(origin.get("metamorphosed_day"),0,day): return false
			if amber_set(str(origin.get("species",""))).is_empty(): return false
			var restored=origin.duplicate(true); restored["event"]="restore|%s|%d" % [origin.plot,int(origin.loaded_day)]
			if not _matches_baseline(identity,id,bug,restored,day): return false
		elif origin.kind=="traded":
			# 和村民换来的（用户 2026-11-09）：那一周他给的那种，和交出的那只同级。
			if origin.size()!=8 or not L._keys(origin,["kind","npc","week","species","level","day","event","metamorphosed_day"]) or not origin.get("npc") is String or not L._integer(origin.get("level"),1,Insects.MAX_LEVEL): return false
			if not L._integer(origin.get("week"),0,(day-1)/7) or not L._integer(origin.get("day"),int(origin.week)*7+1,day) or origin.get("event")!="trade|%s|%d" % [origin.npc,int(origin.week)]: return false
			if trade_offer(identity,origin.npc,int(origin.week)).get("give","")!=origin.get("species"): return false
			var given=generated("trade|"+origin.npc,origin.species,origin.event)
			if given.is_empty(): return false
			given.level=int(origin.level)
			if not _matches_baseline(identity,id,bug,origin,day,given): return false
		elif origin.kind=="gift":
			# An NPC's story gift: generated from the gift id, the species and level recorded.
			if origin.size()!=7 or not L._keys(origin,["kind","gift","species","level","day","event","metamorphosed_day"]) or not origin.get("gift") is String or not origin.get("species") is String or not L._integer(origin.get("level"),1,100): return false
			if not L._integer(origin.get("day"),1,day) or not L._integer(origin.get("metamorphosed_day"),0,day) or origin.get("event")!="gift|"+origin.gift: return false
			var given=generated("gift|"+origin.gift,origin.species,origin.event)
			if given.is_empty(): return false
			given.level=mini(int(origin.level),Insects.MAX_LEVEL)
			if not _matches_baseline(identity,id,bug,origin,day,given): return false
		elif origin.kind=="won":
			# A trainer's staked insect: generated from the trainer, the day and the round.
			if origin.size()!=7 or not L._keys(origin,["kind","trainer","species","level","day","event","metamorphosed_day"]) or not origin.get("trainer") is String or not origin.get("species") is String or not L._integer(origin.get("level"),1,100): return false
			if not L._integer(origin.get("day"),1,day) or not L._integer(origin.get("metamorphosed_day"),0,day) or not origin.get("event") is String or not origin.event.begins_with("wager|%s|%d|" % [origin.trainer,int(origin.day)]): return false
			var staked=generated("trainer|"+origin.trainer,origin.species,origin.event)
			if staked.is_empty(): return false
			staked.level=mini(int(origin.level),Insects.MAX_LEVEL)
			if not _matches_baseline(identity,id,bug,origin,day,staked): return false
		elif origin.kind in ["bred","fused"]:
			# Birth and fusion are checked for shape and parentage: the saved newborn is the baseline.
			var fused=origin.kind=="fused"
			var origin_fields = ["kind","day","parents","initial","metamorphosed_day"]
			if fused and origin.has("return_parents"): origin_fields.append("return_parents")
			if origin.size()!=origin_fields.size() or not L._keys(origin,origin_fields) or not L._integer(origin.get("day"),1,day) or not L._integer(origin.get("metamorphosed_day"),0,day): return false
			var initial=origin.get("initial"); var parents=origin.get("parents")
			if not initial is Dictionary or initial.get("id")!=id or initial.has("last_feed") or initial.has("reared") or not parents is Array or parents.size()!=2 or not parents[0] is String or not parents[1] is String or parents[0]==parents[1] or id in parents: return false
			var probe=initial.duplicate(true); probe.last_feed=-1; probe.reared=0
			if not Insects.new(core_config(),42).valid_bug(probe) or int(initial.level)!=1 or int(initial.affection)!=0 or initial.has("parts")!=fused or (not fused and not initial.skills.is_empty()): return false
			if origin.has("return_parents") or initial.has("fusion_plan"):
				if not _valid_fusion_origin(origin,bug,value,capture,identity,day): return false
			if fused:
				for skill in initial.skills:
					if not SKILLS.has(skill) and not BattleSkills.SKILLS.has(skill): return false
			for parent in parents:
				if insects.bugs.has(parent) and not fused and insects.bugs[parent].species!=initial.species: return false
				if fused and insects.bugs.has(parent): return false
			# 血统代数（用户 2026-11-09）：两只父母都还在时，代数是父母里大的加一。
			if not fused and parents.all(func(p): return insects.bugs.has(p)) and Insects.generation_of(initial)!=maxi(Insects.generation_of(insects.bugs[parents[0]]),Insects.generation_of(insects.bugs[parents[1]]))+1: return false
			var shaped=origin.duplicate(true); shaped.species=initial.species
			if not _matches_baseline(identity,id,bug,shaped,day,initial): return false
		elif origin.kind=="spirit":
			# 超自然虫（2026-11-13）：编号、属性按物种固定，资质满。
			if origin.size()!=5 or not L._keys(origin,["kind","species","day","event","metamorphosed_day"]) or not origin.get("species") is String or not supernatural(str(origin.species)): return false
			if not L._integer(origin.get("day"),1,day) or int(origin.get("metamorphosed_day",-1))!=0 or origin.get("event")!=spirit_event(str(origin.species)): return false
			var given=spirit_bug(str(origin.species))
			if given.is_empty() or not _matches_baseline(identity,id,bug,origin,day,given): return false
		elif origin.kind=="found":
			if not origin.get("method") in FOUND_CHANCE: return false
			var talents=found_talents(origin)
			if talents==null or origin.size()!=7+talents.size() or not L._keys(origin,["kind","method","species","day","plot","event","metamorphosed_day"]+talents.keys()) or not origin.get("plot") is String: return false
			if not L._integer(origin.get("day"),1,day) or not L._integer(origin.get("metamorphosed_day"),0,day) or origin.get("event")!=found_event(origin.method,int(origin.day),origin.plot): return false
			var area=ClearMap.stone_area(origin.plot) if origin.method=="stone" else ClearMap.bush_area(origin.plot) if origin.method in ["bush","bush_night"] else str(origin.plot).get_slice("|",0) if origin.method in ["honey","tree","tree_evening","lamp","leaves","shallow","log","hollow","hollow_night","trap"] else ClearMap.puddle_area(origin.plot) if origin.method in ["puddle","puddle_v2"] else "farm"
			# 积水：2026-11-08 起每张户外图的积水（编号 puddle|地图|序号）；测试的旧世界换成旧的农场 7 个点。
			if origin.method in ["puddle","puddle_v2"] and not ClearMap.PUDDLE_SPOTS.has(origin.plot): return false
			if found_species(identity,origin.method,area,int(origin.day),origin.plot,talents)!=origin.species: return false
			if not _matches_baseline(identity,id,bug,origin,day): return false
		else: return false
	return true
## 收据与解体快照一起复核，旧融合虫沿用原来的基线。
static func _valid_fusion_origin(origin: Dictionary, bug: Dictionary, ecology: Dictionary, capture: Dictionary, identity: String, today: int) -> bool:
	var saved = origin.get("return_parents")
	var plan = bug.get("fusion_plan")
	if not plan is Dictionary or L._encode(plan)!=L._encode(origin.initial.get("fusion_plan")) or not saved is Array or saved.size()!=2: return false
	if not L._integer(plan.get("seed"),0,2147483647): return false
	var parents := []
	var frozen := {}
	var sources := {}
	for i in 2:
		var row = saved[i]
		if not row is Dictionary or not row.get("bug") is Dictionary or not row.get("origin") is Dictionary or not row.get("bag") is bool or not row.get("box") is String: return false
		var p: Dictionary = row.bug.duplicate(true)
		if p.get("id")!=origin.parents[i] or p.has("parts") or p.get("level")!=Insects.MAX_LEVEL or p.get("species")!=bug.parts[i] or row.origin.get("kind")=="fused": return false
		if not Insects.new(core_config()).valid_bug(p) or not L._integer(p.get("reared"),0,int(origin.day)) or not L._integer(p.get("last_feed"),-1,int(origin.day)): return false
		if row.has("name") and not preload("insect_names.gd").valid_book({p.id:row.name}): return false
		parents.append(fusion_parent(p,plan))
		p.reared = int(p.reared) + today - int(origin.day)
		frozen[p.id] = p
		sources[p.id] = row.origin
	var pair_ecology := ecology.duplicate()
	pair_ecology.origins = sources
	if not valid_state(pair_ecology,{"bugs":frozen},capture,identity,today): return false
	if L._encode(plan.get("parents"))!=L._encode(parents): return false
	for key in ["body","grade","body_px","mask","scale_profile"]:
		if not L._integer(plan.get(key),0,2147483647): return false
	if not (plan.get("length_mm") is int or plan.get("length_mm") is float): return false
	# 从已装好的插槽复原；已拥有的虫不随下一次抽取或重抽设置而变。
	var replay := fusion_engine(plan).restore(plan)
	if not replay.has("plan") or L._encode(replay.plan)!=L._encode(plan): return false
	if L._encode(origin.initial.get("harmony")) != L._encode(replay.score) or L._encode(bug.get("harmony")) != L._encode(replay.score): return false
	var options := fusion_choices(replay.plan,not plan.has("flight_tier"))
	var initial: Dictionary = origin.initial
	if initial.species!=initial.parts[int(plan.body)] or initial.get("length")!=maxi(1,roundi(float(plan.length_mm)*10)) or initial.element!=options.elements[0]: return false
	if initial.get("secondary_element")!=(options.elements[1] if options.elements.size()==2 else null): return false
	if initial.has("shiny"): return false
	for attr in Insects.ATTRS:
		if initial.stats[attr]!=maxi(saved[0].bug.stats[attr],saved[1].bug.stats[attr]) or initial.growth[attr]!=maxf(saved[0].bug.growth[attr],saved[1].bug.growth[attr]): return false
	if not valid_fusion_choices(initial.skills,options): return false
	var index: int = bug.parts.find(bug.passive)
	if index < 0: return false
	if options.passives.has("default"):
		if bug.get("fusion_passive")!=options.passives["default"]: return false
	elif bug.has("fusion_passive") or not (plan.parents[index].passive in options.passives.values()): return false
	return true

static func _matches_baseline(identity: String,id: String,bug: Dictionary,origin: Dictionary,day: int,given: Dictionary={}) -> bool:
	var baseline=given.duplicate(true) if not given.is_empty() else generated(identity,origin.species,origin.event)
	if baseline.is_empty(): return false
	if not bug.has("flight_tier"): baseline.erase("flight_tier")
	# 伤势（用户 2026-11-01）是斗虫后留下的可选字段，不在出生记录里。
	if baseline.id!=id or bug.size()!=baseline.size()+2+_later_fields(bug,baseline) or bug.reared!=day-int(origin.day) or (bug.last_feed!=-1 and bug.last_feed<int(origin.day)-1): return false
	# Battle experience raises the level; without a record it stays at the starting level.
	if bug.has("xp"):
		if int(bug.level)<int(baseline.level) or Insects.level_for_xp(int(bug.xp))!=int(bug.level): return false
	elif int(bug.level)!=int(baseline.level): return false
	# 用户 2026-11-09 去掉幼虫：没有蜕变，出生记录的蜕变日只能是 0。
	if int(origin.get("metamorphosed_day",0))!=0: return false
	# 招表（用户 2026-11-09 起升级二选一学）不在出生记录里比，另查每招都是这只虫能学的。
	if not valid_skill_list(bug): return false
	for key in baseline:
		if key not in ["affection","fed","level","skills"] and L._encode(bug.get(key))!=L._encode(baseline[key]): return false
	return true
## 档案 §14 side catches: cutting grass (15%) and tilling (4%) turn up an insect directly. The pool is
## every v3 species with that method whose source habitat includes the map and season; equal weights.
static var FOUND_CHANCE: Dictionary = RuleTables.typed_const(RuleTables.insects(), "FOUND_CHANCE")
## 陷阱杯（用户 2026-11-09）：埋在地里放饵，第二天收地上爬的虫（会翻石块、钻落叶的那些，开发定）。
static var TRAP_METHODS: Array = RuleTables.typed_const(RuleTables.insects(), "TRAP_METHODS")
## 听声找虫（用户 2026-11-09）：夜里（19 点后）鸣虫藏在草丛里只听得到叫声，循声找到那丛草拨开才抓得到；夜里拨草丛只出鸣虫。
## 名单按现实会鸣叫的直翅目（开发定）。
static var SINGERS: Array = RuleTables.typed_const(RuleTables.insects(), "SINGERS")
## 每种鸣虫自己的叫声（2026-11-10，tools/audio/synth/sfx.mjs 合成，音效清单 ambient 类的单声道循环）。
static var SONGS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "SONGS")
static func song_of(species_id: String) -> String:
	return str(SONGS.get(str(metadata(species_id).get("name","")),""))
const NIGHT_MINUTE=1140
## 第 8 步找法补齐（用户 2026-11-09《虫子获取途径》）：岸边浅水（shallow）、树洞（hollow，夏天夜里多）、朽木（log）。
## 新表没有“朽木”这种捉法，朽木里出会钻树洞或落叶的虫（锹形虫、蠼螋、鼠妇这类，暂定）。
static var LOG_METHODS: Array = RuleTables.typed_const(RuleTables.insects(), "LOG_METHODS")
## 走近要轻（用户 2026-11-09）：停着的、在地上爬的虫，人跑着过来就被吓跑；飞着的（蝶蛾、蜻蜓、蝉、蜂、萤火虫）照旧追着网。
## 按新表的体型模板分（开发定）。
static var FLYING_SHAPES: Array = RuleTables.typed_const(RuleTables.insects(), "FLYING_SHAPES")
static func flies(species_id: String) -> bool:
	return str(metadata(species_id).get("shape","")) in FLYING_SHAPES
## 超自然虫（用户 2026-11-13 定，见 docs/gameplay/超自然虫.md，条件和地点暂定）：名单里 10 种“幻想”虫。修好惊蛰宫后山小祠（ruin_11）后才会出现；
## 每种一个出现条件，在那个地方满足了按互动键（命令 spirit_call）它才现身，带着捕虫网当场罩住；每种只能捉一只，捉到后不再出现；
## 捉到的资质满（出生属性取上限）；不能繁殖、融合、进养蛊瓮、押注。普通捕虫点、采集、诱饵这些来源都不再出它们（_rare_ok 拦）。
## 字段：area 地图、point 地图上的点位名（"burnt" 是被雷劈焦的树旁）、item 要带的东西（物品名）、use 是否用掉、time 时段（night 19 点后、
## dawn 清晨 6～9 点、late 深夜 22 点后）、weather 天气、season 季节、full_moon 满月前后；金蝉照旧只由珍虫之坛给（altar）。
const SPIRIT_UNLOCK := "ruin_11"
const SPIRIT_REACH := 32.0
static var SUPERNATURAL: Dictionary = RuleTables.typed_const(RuleTables.insects(), "SUPERNATURAL")
## 图鉴写的请出条件（2026-11-15 主管定：超自然虫不写出没地、时段，写怎么请出；文字在文本表 ui.json 的这些键）。
static var SPIRIT_CODEX: Dictionary = RuleTables.typed_const(RuleTables.insects(), "SPIRIT_CODEX")
static func spirit_codex_key(species_id: String) -> String:
	var name=str(metadata(species_id).get("name",""))
	return "ui.notebook.codex.spirit." + str(SPIRIT_CODEX[name]) if SPIRIT_CODEX.has(name) else ""
static func supernatural_name(name: String) -> bool:
	return SUPERNATURAL.has(name)
static func supernatural(species_id: String) -> bool:
	return SUPERNATURAL.has(str(metadata(species_id).get("name","")))
## 时段：night 19 点后（到凌晨 2 点）、dawn 清晨 6～9 点、late 深夜 22 点后。
static func spirit_time_ok(rule: Dictionary,minute: int) -> bool:
	match str(rule.get("time","")):
		"night": return minute>=NIGHT_MINUTE
		"dawn": return minute>=360 and minute<540
		"late": return minute>=1320
	return true
## 超自然虫的那一只：编号按物种固定（每种只有一只），出生属性取这一种的上限（资质满）；读档按同样规则重算核对。
static func spirit_event(species_id: String) -> String:
	return "spirit|"+species_id
static func spirit_bug(species_id: String) -> Dictionary:
	var bug=generated(spirit_event(species_id),species_id,spirit_event(species_id))
	if bug.is_empty(): return {}
	var ranges: Dictionary=_configuration_all.core.species_data[species_id].range
	for attr in Insects.ATTRS: bug.stats[attr]=int(ranges[attr][1])
	return bug
## 稀有虫靠条件（用户 2026-11-09）：野外的 4、5 星虫要满足条件才出现；图鉴里写出条件，村民聊天时也会透露。名单、条件开发定，暂定。
## night 夜里（19 点后）、sun 晴天、full_moon 满月前后（每季第 14～16 天）、storm 雷雨天、
## bait 只来吃抹在树上的诱饵或掉进陷阱杯（网捉不到）、old_tree 只在每张图最老的那棵树上（摇树、看树洞）。
static var RARE_CONDITIONS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "RARE_CONDITIONS")
static var CONDITION_TEXT: Dictionary = RuleTables.typed_const(RuleTables.insects(), "CONDITION_TEXT")
## 出没时段（2026-11-15 主管定：照星露谷，图鉴写的时段就是规则）：所有捉法只在这一种虫的时段里出它（虫表 hours，分钟数，可过 24 点到次日 2 点）。
## 陷阱杯埋一整夜第二天收，不看收的钟点（TIME_FREE_METHODS）。和天气一样只在出现时把关，读档核对不重算。
const TIME_FREE_METHODS=["trap"]
static var _hours_memo := {}
static func active_at(species_id: String,minute: int) -> bool:
	if not _hours_memo.has(species_id): _hours_memo[species_id]=metadata(species_id).get("species_hours",[])
	var hours: Array=_hours_memo[species_id]
	if hours.is_empty(): return true
	for span in hours:
		if minute>=int(span[0]) and minute<int(span[1]): return true
	return false
static func rare_condition(species_id: String) -> String:
	return str(RARE_CONDITIONS.get(str(metadata(species_id).get("name","")),""))
static func full_moon(day: int) -> bool:
	return ((day-1)%28)+1 in [14,15,16]
## 线索：“听说<条件>，<地图>一带能见到<虫>。”
static func rare_hint(species_id: String,map_name: Callable) -> String:
	var condition=rare_condition(species_id); var meta=metadata(species_id)
	if condition=="" or meta.is_empty(): return ""
	var maps=[]
	for habitat in meta.get("habitat_alternatives",[]):
		for area in habitat.source_location_names:
			if not map_name.call(area) in maps: maps.append(map_name.call(area))
	return Loc.t("insect.hint", {"condition":Loc.t("insect.condition."+condition),"maps":"、".join(maps.slice(0,2).map(Loc.content)),"bug":Loc.insect(meta.name)})
## 和村民换虫（用户 2026-11-09）：会斗虫的村民每周约五分之一想换虫——要你一只常见的 1～2 星野虫，拿他的一只 3 星野虫换
## （你那边难抓的）；给的虫和你交出的那只同级。概率、星级开发定，暂定。按存档、村民、周定，读档时能重算。
static var TRADE_CHANCE: float = RuleTables.typed_const(RuleTables.insects(), "TRADE_CHANCE")
## 超自然虫（2026-11-13，虫子会话定：只能按条件请出、每种一只）：村民换虫不拿它们出价、也不点名要。
static var TRADE_SKIP: Array = RuleTables.typed_const(RuleTables.insects(), "TRADE_SKIP")
## live：游戏里实时出价（抽到超自然虫这周就不换）；读档核对旧的换虫记录不加这一条、候选池也不改，旧档照样对得上。
static func trade_offer(identity: String,npc: String,week: int,live: bool=false) -> Dictionary:
	if not _ensure(): return {}
	var roll=func(salt: String) -> float: return float(("%s|trade|%s|%d|%s" % [identity,npc,week,salt]).sha256_text().substr(0,8).hex_to_int())/4294967296.0
	if roll.call("chance")>=TRADE_CHANCE: return {}
	var common=[]; var rare=[]
	for id in _configuration.species:
		var stars=int(_configuration.species[id].stars)
		if stars<=2: common.append(id)
		elif stars==3: rare.append(id)
	if common.is_empty() or rare.is_empty(): return {}
	common.sort(); rare.sort()
	var want=common[mini(common.size()-1,int(roll.call("want")*common.size()))]; var give=rare[mini(rare.size()-1,int(roll.call("give")*rare.size()))]
	if live and (supernatural(want) or supernatural(give)): return {}
	return {"want":want,"give":give,"want_name":str(metadata(want).name),"give_name":str(metadata(give).name)}
## 某种捉法的虫出没的地图（新表的出没地图，按捉法挑）。
static func method_areas(method: String) -> Array:
	if not _ensure(): return []
	var out=[]
	for id in _configuration.species:
		var definition=_configuration.species[id]
		if not method in definition.capture_methods: continue
		for habitat in definition.habitat_alternatives:
			for area in habitat.source_location_names:
				if not area in out: out.append(area)
	out.sort()
	return out
## The ancient insect an incubator revives, fixed by save, tile and the day the amber went in.
## A rare egg's hatchling: any implemented 2-4 star species outside the cave and ancient lists (provisional).
## 2026-11-15（主管定）：超自然虫只按条件请出、每种一只，孵化池不再有它们；legacy=true 是原来的池子（生态第 4 版以前放进去的蛋，读档核对用）。
static func hatched_species(identity: String,plot: String,loaded_day: int,legacy: bool=false) -> String:
	if not _ensure(): return ""
	var pool=[]
	for id in _configuration.species:
		if not legacy and supernatural(id): continue
		if int(_configuration.species[id].stars) in [2,3,4] and not pool.has(id): pool.append(id)
	pool.sort()
	return pool[mini(pool.size()-1,int(float(("%s|hatch|%s|%d" % [identity,plot,loaded_day]).sha256_text().substr(0,8).hex_to_int())/4294967296.0*pool.size()))]
static func revived_species(identity: String,plot: String,loaded_day: int) -> String:
	if not _ensure(): return ""
	var total=0
	for name in ANCIENT_WEIGHTS: total+=int(ANCIENT_WEIGHTS[name])
	var pick=float(("%s|revive|%s|%d" % [identity,plot,loaded_day]).sha256_text().substr(0,8).hex_to_int())/4294967296.0*total
	for name in ANCIENT_WEIGHTS:
		pick-=int(ANCIENT_WEIGHTS[name])
		if pick<0: return Catalog.species_id(name)
	return Catalog.species_id(ANCIENT_WEIGHTS.keys()[-1])
static func found_event(method: String,day: int,plot: String) -> String:
	return "found|%s|%d|%s" % [method,day,plot]
## Talent marks a found insect may carry (档案 §22): 眼尖 stones, 摇树高手 trees, 诱虫师 honey (+20%); 行家 rerolls a 1★ pick.
static var TALENT_BONUS: Dictionary = RuleTables.typed_const(RuleTables.insects(), "TALENT_BONUS")
## 发现类捉法（翻石块、拨草丛、摇树、抹蜜、诱虫灯、落叶堆、积水）用的地点名：旧地图编号照 MAP_NAMES，
## 正式世界的户外图用地图自己的名字（和原件虫子栖息地写的地点名一致，2026-11-09 修：原来只认旧编号，
## 正式地图上翻什么都没有）。网捕的地图表 MAP_NAMES 进捕虫配置哈希，不动。
static func found_place(area: String) -> String:
	if MAP_NAMES.has(area): return MAP_NAMES[area]
	var spec: Dictionary = load("res://runtime/clear_world.gd").AREAS.get(area, {})
	return "" if spec.get("interior", false) else str(spec.get("name", ""))
static func found_species(identity: String,method: String,area: String,day: int,plot: String,talents: Dictionary={}) -> String:
	var place=found_place(area)
	if not FOUND_CHANCE.has(method) or place=="" or not _ensure(): return ""
	var season=Capture.SEASONS[int((day-1)/28)%4]
	var roll=func(salt: String) -> float: return float(("%s|%s|%s" % [identity,found_event(method,day,plot),salt]).sha256_text().substr(0,8).hex_to_int())/4294967296.0
	if roll.call("chance")>=float(FOUND_CHANCE[method])+float(talents.get("bonus",0.0)): return ""
	var pool=[]
	# Older methods keep their frozen pool; honey draws on every implemented species with that method.
	var ids=_configuration.species.keys(); ids.sort()
	for id in ids:
		var definition=_configuration.species[id]
		var wanted=LOG_METHODS if method=="log" else TRAP_METHODS if method=="trap" else [{"tree_evening":"tree","bush":"grass","bush_night":"grass","puddle_v2":"puddle","hollow_night":"hollow"}.get(method,method)]
		if not definition.capture_methods.any(func(m): return m in wanted): continue
		if method=="bush_night" and not str(definition.name) in SINGERS: continue
		for habitat in definition.habitat_alternatives:
			if habitat.source_location_names.has(place) and habitat.seasons.has(season):
				pool.append(id); break
	if pool.is_empty(): return ""
	var pick=pool[mini(pool.size()-1,int(floor(roll.call("species")*pool.size())))]
	if talents.get("expert",false) and int(metadata(pick).get("stars",1))==1:
		var again=pool[mini(pool.size()-1,int(floor(roll.call("species_expert")*pool.size())))]
		if int(metadata(again).get("stars",1))>1: pick=again
	return pick
static func found_origin(method: String,species_id: String,day: int,plot: String,talents: Dictionary={}) -> Dictionary:
	var origin={"kind":"found","method":method,"species":species_id,"day":day,"plot":plot,"event":found_event(method,day,plot),"metamorphosed_day":0}
	for key in talents: origin[key]=talents[key]
	return origin
## Valid optional talent marks on a found origin (only the documented values).
static func found_talents(origin: Dictionary) -> Variant:
	var talents={}
	if origin.has("bonus"):
		if not TALENT_BONUS.has(origin.method) or not origin.bonus is float or not is_equal_approx(float(origin.bonus),float(TALENT_BONUS[origin.method])): return null
		talents["bonus"]=float(origin.bonus)
	if origin.has("expert"):
		if not origin.expert is bool or not origin.expert: return null
		talents["expert"]=true
	return talents
