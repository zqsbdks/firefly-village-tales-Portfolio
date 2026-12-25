extends "res://tests/clear_farm/clear_farm_world_base.gd"
const Life=preload("res://runtime/game_insect_life.gd")
const Capture=preload("res://core/capture_sources.gd")
const Insects=preload("res://core/insect_domain.gd")

func same(a,b) -> bool: return Inventory._encode(a)==Inventory._encode(b)

## 2026-11-09 新虫：按虫子目录自己算每张图、每季、每种天气网能捉到哪些（不调虫池生成），再和捕虫核心的筛选比。
## 第 2 版虫池不看天气（第 3 版才按虫喜欢的天气筛），这里测的是第 2 版。
func table_names(area: String, season: String, weather: String, weather_aware: bool = false) -> Array:
	var out=[]
	var source=load("res://runtime/insect_ecology_catalog.gd").load_default().configuration
	for id in source.wild_candidate_ids:
		var s=source.species[id]
		if not "net" in s.capture_methods: continue
		if weather_aware and not (weather in s.species_weather or (weather=="storm" and "rain" in s.species_weather)): continue
		for h in s.habitat_alternatives:
			if area in h.source_location_names and season in h.seasons:
				out.append(s.name)
				break
	out.sort()
	return out

func test_source_pools() -> void:
	var rules=Life.capture_rules(2); var points=Life.capture_points(2)
	var areas=[]
	for id in points:
		if not points[id].map in areas: areas.append(points[id].map)
	for season_index in 4:
		for weather in Life.WEATHER:
			var c=Capture.new(); c.configure(42,rules,points)
			c.begin_day(1,Capture.SEASONS[season_index],weather)
			for area in areas:
				var names=[]
				for row in rules.net.pool:
					if c._matches(row,360,"net",area): names.append(Life.metadata(row.id).name)
				names.sort()
				check(names==table_names(area,Capture.SEASONS[season_index],weather),"source pool "+area+"/"+Capture.SEASONS[season_index]+"/"+weather)
	for id in points:
		# 2026-11-07 起存档里的捕虫配置记栖息地（捕虫点摆在哪见 capture_spot，停用的 10 个搬到了新图）。
		check(points[id].map==Map.capture_habitat(id),"saved area matches the habitat "+id)
		check(Vector2(points[id].x,points[id].y)==Map.capture_habitat_spot(id),"saved coordinates match the habitat "+id)
	# Replay the actual core RNG over all maps/seasons; includes upgraded-net catches
	# whose old 92% replay would have rejected them after a successful catch.
	var rescued=0
	for season_index in 4:
		var day=season_index*28+1
		for seed_value in 24:
			var c=Capture.new(); c.configure(seed_value,rules,points)
			var state=c.snapshot(); state.day=day; state.season=Capture.SEASONS[season_index]
			for point in points: state.active[point]=true
			check(c.restore(state).ok,"pure rule replay fixture")
			for point in points:
				var result=c.interact(point,360,"net",day*1440,1,0.1)
				var has_pool=not table_names(points[point].map,Capture.SEASONS[season_index],str(c.snapshot().weather)).is_empty()
				check(result.ok==has_pool,"a point with insects in season can be tried, an empty one cannot")
				if not result.ok: continue
				var got=result.event.result.get("id","")
				check(got==Life.expected_catch(seed_value,day,point,2,1,0.1),"new capture replay includes map and bonuses")
				if got!="" and Life.expected_catch(seed_value,day,point,2)=="": rescued+=1
	check(rescued>0,"corpus covers catches enabled by net/food bonus")

func test_current_save() -> void:
	var s=new_session()
	check(s._snapshot().insect_ecology.version==4 and s._snapshot().insect_ecology.map_transition==0 and s._snapshot().insect_ecology.roster_transition==0 and s._snapshot().insect_ecology.v4_transition==0,"new game starts with mapped ecology, the v3 roster and the v4 capture points")
	for point in s.view().capture_points:
		if not point.available: continue
		goto(s,point.area,Map.capture_spot(point.id))
		var before=s._snapshot().capture
		var result=run(s,"capture",{"point_id":point.id})
		# Catching XP can level the skill mid-loop; replay with the bonus the command actually used.
		var used_bonus=float(s._snapshot().insect_ecology.origins.get(result.result.get("insect_id",""),{}).get("bonus",s.Config.CAPTURE_RATE_PER_LEVEL*s._skill_level(s._domains(s._snapshot()),"catching")))
		# 2026-11-08 起虫子看天气（今天天气不合的虫不出），重放也按当天天气。
		check(result.result.capture.get("species","")==Life.adult_form(Life.expected_catch(int(before.seed),int(before.day),point.id,Life.CAPTURE_VERSION,0,used_bonus,true)),"real command uses mapped pool (幼虫位出成虫)")
		reject(s,"capture",{"point_id":point.id},"mapped capture still once per day")
	var file=temp_root+"/mapped.json"
	check(s.save_game(file).ok,"save current mapped catches")
	var restored=Session.new(); restored.configure_map("clear_farm")
	check(restored.load_game(file).ok,"reload current mapped catches")
	check(same(s._snapshot().insects,restored._snapshot().insects),"new insects retain exact attributes")
	var bugs=s._snapshot().insects; var capture=s._snapshot().capture
	var ecology=s._snapshot().insect_ecology
	check(not ecology.origins.is_empty(),"actual new catches exercise provenance")
	if not ecology.origins.is_empty():
		var id=ecology.origins.keys()[0]
		for field in ["algorithm","net_level","bonus","point","species"]:
			var bad=ecology.duplicate(true); bad.origins[id][field]=-1
			check(not Life.valid_state(bad,bugs,capture,s._save_id,1),"bad mapped origin "+field)

func test_bonus_provenance() -> void:
	for serial_id in 12:
		var identity="save:mapped_bonus_%d"%serial_id
		var c=Capture.new(); c.configure(Life.seed_for(identity),Life.capture_rules(2),Life.capture_points(2))
		check(Life.begin_day(c,1,"spring","sun",2).ok,"bonus replay starts a real rule day")
		var insects=Insects.new(Life.core_config(),42); var ecology=Life.initial_state(2)
		for point in c.snapshot().active:
			var result=c.interact(point,360,"net",360,1,0.1)
			var empty_pool=table_names(Life.capture_points(2)[point].map,"spring","sun").is_empty()
			check(result.ok!=empty_pool,"boosted rule capture where spring insects live")
			if not result.ok or result.event.result.is_empty(): continue
			var event=result.event; var bug=Life.generated(identity,event.result.id,event.event_id)
			check(insects.register(bug).ok,"register boosted capture")
			ecology.origins[bug.id]=Life.capture_origin(event.result.id,1,point,event.event_id,2,1,0.1)
		check(Life.valid_state(ecology,insects.snapshot(),c.snapshot(),identity,1),"net and food bonuses survive provenance validation")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_source_pools()
	test_current_save()
	test_bonus_provenance()
	print("Clear farm capture maps: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
