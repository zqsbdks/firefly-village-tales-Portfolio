extends "res://tests/clear_farm/test_clear_farm_machines.gd"

func skill(s, id: String) -> Dictionary:
	for row in s.view().progression.skills:
		if row.id==id: return row
	return {}

func test_talents() -> void:
	for id in Config.TALENTS:
		for tier in ["5","10"]:
			check(Config.TALENTS[id][tier].size()==2,"two source talents for %s level %s" % [id,tier])
			for choice in Config.TALENTS[id][tier]: check(Config.TALENT_NAMES.has(choice),"talent has a source name: "+choice)
			check(Config.progression().rules.skills[id].talents[tier]==Config.TALENTS[id][tier],"progression rules offer the source talents")
	for choice in Config.TALENT_WIRED: check(Config.TALENT_NAMES.has(choice),"wired talent exists: "+choice)
	var s=new_session()
	check(skill(s,"foraging").talents=={"5":"","10":""},"no talents on a new farm")
	reject(s,"choose_talent",{"skill":"foraging","tier":"5","choice":"herbalist"},"talent locked below level 5")
	reject(s,"choose_talent",{"skill":"foraging","tier":"5","choice":"botanist"},"level-10 talent is not a level-5 choice")
	# Level and talent lookups read the validated progression view; checked here on view-shaped data.
	var fake={"progression_view":{"xp":{"foraging":1000,"catching":3200},"talents":{"foraging:5":"herbalist","catching:5":"light_hand"}}}
	check(s._skill_level(fake,"foraging")==5 and s._skill_level(fake,"catching")==9 and s._skill_level(fake,"fishing")==0,"skill level from source thresholds")
	check(s._has_talent(fake,"light_hand") and not s._has_talent(fake,"botanist"),"chosen talents are found")
	var d=s._domains(s._snapshot())
	check(s._skill_level(d,"foraging")==0 and not s._has_talent(d,"diligent"),"a new save has level 0 and no talent")
	# Real XP: one forage pick gives source XP 5 and the per-level roll stays within one extra item.
	goto(s,Map.forage_area("forage_forest_2"),Map.forage_spot("forage_forest_2"))
	var done=run(s,"forage_gather",{"spot_id":"forage_forest_2"})
	check(int(done.result.items[0].quantity)==1 and int(done.result.items[0].quality)==0 and int(skill(s,"foraging").xp)==5,"level 0 forage: one normal item, 5 XP")

func test_fishing_skill() -> void:
	var FF=load("res://runtime/game_fishing.gd")
	var s=new_session()
	var base=FF.prepare_context(s._fishing_host_context(s._domains(s._snapshot()).clock,"pond"),s._save_id,5,false,0.0,0,3)
	check(base.ok,"base cast context")
	var host=base.context.cast_context
	var skilled=FF.prepare_context(host,s._save_id,5,false,0.0,0,3,5,true)
	check(skilled.ok and is_equal_approx(float(skilled.engine_config.hook_window),float(base.engine_config.hook_window)*1.15) and is_equal_approx(float(skilled.engine_config.tension_gain),float(base.engine_config.tension_gain)*0.85),"fishing level 5: hook window +15%, steady hand tension -15%")
	check(skilled.context.fishing_level==5 and skilled.context.steady_hand and not base.context.has("fishing_level"),"skill recorded only when present")
	check(FF.validate_context(base.context,s._save_id,5),"plain context re-validates")
	check(FF.validate_context(skilled.context,s._save_id,5),"skilled context re-validates")
	var forged=skilled.context.duplicate(true); forged.fishing_level=10
	check(not FF.validate_context(forged,s._save_id,5),"forged fishing level rejected")
	check(not FF.prepare_context(host,s._save_id,5,false,0.0,0,3,11,false).ok,"level above 10 rejected")

func test_fish_size() -> void:
	var FF=load("res://runtime/game_fishing.gd")
	var s=new_session()
	goto(s,"farm",water_position())
	var start=cast_for_fish(s)
	var context=s._snapshot().fishing_state.active
	var size_range=FF.ecology().species[context.encounter.species_id].source_size_cm_range
	check(context.has("size_cm") and int(context.size_cm)>=int(size_range[0]) and int(context.size_cm)<=int(size_range[1]),"clear farm cast has a source-range size")
	check(FF.validate_context(context,s._save_id,int(s.ledger.resource_snapshot().committed_seq)),"sized context re-validates")
	var forged=context.duplicate(true); forged.size_cm=int(size_range[1])+1
	check(not FF.validate_context(forged,s._save_id,int(s.ledger.resource_snapshot().committed_seq)),"forged size rejected")
	for step in 12000:
		var f=s.fishing_session.snapshot()
		if f.state=="TERMINAL":break
		if f.state=="BITE":s.fishing_session.pull_hook()
		f=s.fishing_session.snapshot();var pull=f.tension<0.60
		s.fishing_session.advance(.01,pull and f.swim_direction>=0,pull and f.swim_direction<0)
	var receipt=s.fishing_session.snapshot().result
	var done=run(s,"fish_finish",{"session_id":start.session_id})
	if receipt.get("caught",false):
		var quality=FF.catch_quality(context,receipt.perfect)
		check(s._quantity_at(context.encounter.species_id,quality)==1,"caught fish quality follows size and perfect")
		var entry=s.view().progression.catalog.filter(func(e):return e.id==context.encounter.species_id)
		check(not entry.is_empty() and int(entry[0].best_size)==int(context.size_cm),"fish book records the size")
	else: check(done.ok,"escaped fish still finishes")
	var lo=int(size_range[0]); var hi=int(size_range[1]); var big=context.duplicate(true)
	big.size_cm=hi; var small=context.duplicate(true); small.size_cm=lo
	check(FF.catch_quality(big,true)==3 and FF.catch_quality(big,false)==1 and FF.catch_quality(small,true)==1 and FF.catch_quality(small,false)==0,"big+perfect purple, either silver, neither normal")
	check(FF.catch_quality({},true)==1 and FF.catch_quality({},false)==0,"unsized legacy casts keep perfect = silver")
	var host=context.cast_context.duplicate(true); host.day=int(host.day); host.minute=int(host.minute); var seq=int(context.start_seq)
	var plain=FF.prepare_context(host,s._save_id,seq,false,0.0,0,3,0,false,true,false)
	var boosted=FF.prepare_context(host,s._save_id,seq,false,0.0,0,3,0,false,true,true)
	check(int(boosted.context.size_cm)>=int(plain.context.size_cm) and boosted.context.big_fish,"big fish talent never rolls smaller")
	check(not FF.prepare_context(host,s._save_id,seq,false,0.0,0,3,0,false,false,true).ok,"big fish needs a sized cast")
	# Rod boost (provisional): new casts reel 5% faster and hold the hook 5% longer per rod level.
	var rod=FF.prepare_context(host,s._save_id,seq,false,0.0,3,3,0,false,true,false,false,false)
	var rod_boosted=FF.prepare_context(host,s._save_id,seq,false,0.0,3,3,0,false,true,false,false,true)
	check(rod_boosted.ok and rod_boosted.context.rod_boost and not rod.context.has("rod_boost"),"newer casts record the rod boost")
	check(is_equal_approx(rod_boosted.engine_config.reel_speed,rod.engine_config.reel_speed*1.15) and is_equal_approx(rod_boosted.engine_config.hook_window,rod.engine_config.hook_window*1.15),"a level-3 rod reels and holds 15% longer")
	check(int(rod_boosted.context.size_cm)>=int(rod.context.size_cm),"a better rod never rolls smaller")
	check(FF.validate_context(rod_boosted.context,s._save_id,seq) and not FF.prepare_context(host,s._save_id,seq,false,0.0,3,3,0,false,false,false,false,true).ok,"the boost re-validates and needs a sized cast")
	var no_rod=FF.prepare_context(host,s._save_id,seq,false,0.0,0,3,0,false,true,false,false,true)
	check(not no_rod.context.has("rod_boost"),"no boost without an upgraded rod")

func test_fish_treasure() -> void:
	var FF=load("res://runtime/game_fishing.gd")
	var landed={}
	for attempt in 60:
		var s=new_session(); goto(s,"farm",water_position())
		var start=cast_for_fish(s)
		var context=s._snapshot().fishing_state.active
		if attempt==0: check(is_equal_approx(float(s.fishing_session._config.treasure_chance),0.10),"sized casts have a 10% treasure chance (user 2026-11-12, was 15%)")
		for step in 12000:
			var f=s.fishing_session.snapshot()
			if f.state=="TERMINAL":break
			if f.state=="BITE":s.fishing_session.pull_hook()
			f=s.fishing_session.snapshot();var pull=f.tension<0.60
			s.fishing_session.advance(.01,pull and f.swim_direction>=0,pull and f.swim_direction<0)
		if not s.fishing_session.snapshot().result.get("treasure",false): continue
		check(int(context.get("treasure_pool",1))==FF.TREASURE_POOL_VERSION,"new casts record the current treasure pool")
		var chest=FF.treasure_item(s._save_id,int(context.start_seq),int(context.get("treasure_pool",1)))
		var before=s._quantity(chest.id)
		var done=run(s,"fish_finish",{"session_id":start.session_id})
		landed=done.result.get("treasure_item",{})
		check(landed==chest and s._quantity(chest.id)==before+int(chest.quantity),"landed treasure goes into the bag")
		var save=temp_root+"/treasure.json"
		check(s.save_game(save).ok,"save after a treasure")
		var loaded=Session.new();loaded.configure_map("clear_farm")
		var lr=loaded.load_game(save); if not lr.ok: print("LOAD ",lr)
		check(lr.ok,"treasure catch re-validates on load")
		break
	check(not landed.is_empty(),"a real fight lands a treasure within 60 casts")
	var legacy={"encounter":{"species_id":"carp"},"start_seq":3}
	check(FF.catch_items(legacy,{"perfect":true,"treasure":true},"x").size()==1,"unsized casts never pay a treasure")
	for entry in FF.treasure_pool(1): check(Config.items().has(entry[0]),"treasure item registered: "+entry[0])
	var pool2=FF.treasure_pool(2)
	check(pool2.size()>=8 and pool2.all(func(e): return Config.items().has(e[0])),"current treasure pool resolves names to registered items")
	check(pool2.any(func(e): return e[0]=="rare_egg") and pool2.any(func(e): return e[0]=="ruby"),"treasure pool has gems and rare eggs (archive §13)")
	var old_cast=FF.treasure_item("x",7)
	check(FF.treasure_pool(1).any(func(e): return e[0]==old_cast.id),"casts without a pool version replay the first pool")

## 钓到杂物（2026-11-10 主管定）：上钩是杂物时好拉、没有宝箱，进背包的是杂物，不算钓到鱼、不进鱼图鉴；存档读回来照样复验。
## 固定测试身份逐个场景名找第一竿就是杂物的（约 5%），结果每次一样。
func test_fish_junk() -> void:
	var FF=load("res://runtime/game_fishing.gd")
	for attempt in 120:
		var fixed=FixedSession.new(); fixed.fixture_seed="clear_farm_fish_junk_%d" % attempt
		var s=new_session(fixed); goto(s,"farm",water_position())
		var start=run(s,"fish_start",{"site_id":"pond","bait":false})
		var context=s._snapshot().fishing_state.active
		if attempt==0: check(int(context.get("junk_rule",0))==FF.JUNK_RULE_VERSION,"new casts record the junk rule")
		if str(context.get("junk",""))=="":
			run(s,"activity_discard",{"session_id":start.session_id}); continue
		var junk=str(context.junk)
		check(FF.junk_pool("pond").has(junk) and not FF.junk_pool("pond").has(FF.ItemNames.id("海藻")),"pond junk comes from the fresh-water pool")
		check(float(s.fishing_session._config.treasure_chance)==0.0,"junk never brings a treasure")
		for step in 12000:
			var f=s.fishing_session.snapshot()
			if f.state=="TERMINAL":break
			if f.state=="BITE":s.fishing_session.pull_hook()
			f=s.fishing_session.snapshot();var pull=f.tension<0.60
			s.fishing_session.advance(.01,pull and f.swim_direction>=0,pull and f.swim_direction<0)
		check(s.fishing_session.snapshot().result.get("caught",false),"junk is easy to land")
		var fish=str(context.encounter.species_id)
		var before=s._quantity(junk)
		var done=run(s,"fish_finish",{"session_id":start.session_id})
		check(s._quantity(junk)==before+1 and s._quantity(fish)==0 and not done.result.has("treasure_item"),"the junk goes into the bag, not the fish")
		check(not s.view().progression.catalog.any(func(e):return e.id==fish),"junk does not fill the fish book")
		var save=temp_root+"/junk.json"
		check(s.save_game(save).ok,"save after a junk catch")
		var loaded=Session.new();loaded.configure_map("clear_farm")
		check(loaded.load_game(save).ok,"junk catch re-validates on load")
		return
	check(false,"a junk catch shows up within 120 fixed casts")

func test_herbalist() -> void:
	var s=new_session(); var day=int(s.view().day)
	var spots=s._herb_spots(s._save_id,day,"spring")
	check(spots.size()==3,"herbalist regrows three spots a day")
	for spot in spots: check(Config.forage().has(Config.forage_point(spot,"spring")),"regrown spot is in season: "+spot)
	check(spots!=s._herb_spots(s._save_id,day+1,"spring") or spots!=s._herb_spots(s._save_id,day+2,"spring"),"the three spots change by day")
	var d=s._domains(s._snapshot()); var snap=s._snapshot()
	check(not s._herb_regrown(snap,d,spots[0],day),"no regrowth without the talent")
	d.progression_view.talents={"foraging:5":"herbalist"}
	check(s._herb_regrown(snap,d,spots[0],day),"herbalist spot can be picked again")
	snap.herb_picks={"day":day,"spots":[spots[0]]}
	check(not s._herb_regrown(snap,d,spots[0],day),"only one extra pick per spot")
	check(s._valid_herb_picks(snap.herb_picks,s._save_id,day) and not s._valid_herb_picks({"day":day,"spots":["forage_nowhere"]},s._save_id,day) and not s._valid_herb_picks({"day":day+1,"spots":[spots[0]]},s._save_id,day),"saved herb picks are checked against the day's spots")
	goto(s,Map.forage_area(spots[0]),Map.forage_spot(spots[0]))
	run(s,"forage_gather",{"spot_id":spots[0]})
	reject(s,"forage_gather",{"spot_id":spots[0]},"without the talent a spot gives once")

## Late talents (眼尖、摇树高手、诱虫师、行家、宝石猎人、老手) on view-shaped data.
func test_late_talents() -> void:
	var s=new_session(); var IL=s.InsectLife
	var fake={"progression_view":{"xp":{},"talents":{"foraging:5":"sharp_eye","catching:10":"expert","mining:5":"gem_hunter"}}}
	check(s._find_talents(fake,"stone")=={"bonus":0.2,"expert":true} and s._find_talents(fake,"bush")=={"expert":true} and s._find_talents({"progression_view":{"xp":{},"talents":{}}},"stone").is_empty(),"found talents follow the chosen talents")
	var plain=0; var boosted=0; var kept=true; var stars_ok=true; var species=""
	for day in range(29,57):
		for i in 6:
			# 2026-11-09 新虫：旧的 forest 地图没了，夏天农场的石块下也有虫（蝼蛄、日本弓背蚁、鼠妇……）。
			var plot="farm|%d" % i
			var a=IL.found_species(s._save_id,"stone","farm",day,plot); var b=IL.found_species(s._save_id,"stone","farm",day,plot,{"bonus":0.2})
			var c=IL.found_species(s._save_id,"stone","farm",day,plot,{"expert":true})
			if a!="": plain+=1; species=a
			if b!="": boosted+=1
			if a!="" and b!=a: kept=false
			if a!="" and int(IL.metadata(c).get("stars",1))<int(IL.metadata(a).get("stars",1)): stars_ok=false
	check(boosted>plain and kept,"眼尖 finds more under stones and keeps every plain find (%d→%d)" % [plain,boosted])
	check(stars_ok,"行家 never picks a lower-star insect")
	check(IL.found_talents({"method":"stone","bonus":0.2})=={"bonus":0.2} and IL.found_talents({"method":"bush","bonus":0.2})==null and IL.found_talents({"method":"stone","expert":false})==null,"only documented talent marks pass the reload check")
	var gems_plain=0; var gems_hunter=0; var none={"progression_view":{"xp":{},"talents":{}}}
	for node in 40:
		# 2026-11-09 宝石点挪到九曲旧矿（试炼之窟只剩刻纹石和琥珀石）。
		for drop in s._old_mine_drops(55,1,node,"gem",none): gems_plain+=int(drop.quantity)
		for drop in s._old_mine_drops(55,1,node,"gem",fake): gems_hunter+=int(drop.quantity)
	check(gems_hunter>gems_plain,"宝石猎人 digs more gems")
	var d=s._domains(s._snapshot()); d.progression_view.talents={"catching:10":"veteran"}
	var bug=IL.generated(s._save_id,species,"veteran_probe")
	check(d.insects.register(bug).ok,"probe insect registered")
	s._veteran_levels(d,bug)
	check(int(d.insects.snapshot().bugs[bug.id].level)==int(bug.level)+2,"老手 brings a caught insect two levels up")

func _initialize() -> void:
	# 2026-11-03 地图上已去掉可破坏、可拾取的点；这里临时放回删除前的点位，继续检验这些系统的规则。
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_talents();test_fishing_skill();test_fish_size();test_fish_treasure();test_fish_junk();test_herbalist();test_late_talents()
	print("Clear farm talents: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
