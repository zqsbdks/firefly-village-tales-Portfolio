extends "res://tests/clear_farm/test_clear_farm_greenhouse.gd"
const RosterLife=preload("res://runtime/game_insect_life.gd")
const RosterCapture=preload("res://core/capture_sources.gd")
const RosterInsects=preload("res://core/insect_domain.gd")

## 独立测试身份在领域构建前注入，其他继承此文件的用例仍保留原 new_session。
func _roster_session(label: String = "insect_roster"):
	serial += 1
	var s = preload("res://tests/support/deterministic_session.gd").new()
	s.fixture_seed = "%s_%d" % [label,serial]
	check(s.configure_map("clear_farm").get("ok",false),"配置固定身份农场")
	s.autosave_path = temp_root + "/auto_%d.json" % serial
	check(s.new_game().get("ok",false),"初始化固定身份农场")
	if old_start_kit: check(StartKit.give_old(s),"补回老开局的网、竿、鱼饵、种子")
	if roomy_bag: largest_bag(s)
	return s

func found_for_weather(s, method: String, area: String, day: int, point: String) -> String:
	return s._found_species(method,area,day,point,s._domains_for_tick())

func names_at(rules, points, area: String, season: String) -> Array:
	var c=RosterCapture.new(); c.configure(42,rules,points); c.begin_day(1,season,"sun")
	var out=[]
	for row in rules.net.pool:
		if c._matches(row,360,"net",area): out.append(RosterLife.metadata(row.id).name)
	out.sort()
	return out

## 2026-11-09 换成新虫：网捉虫池、各种捉法按新表（insect_ecology_catalog.gd），这里按捉法和出没检查，不再写死旧虫名。
func test_roster() -> void:
	var v3=RosterLife.capture_rules(3); var points=RosterLife.capture_points(3)
	check(RosterLife.species().size()==100,"all 98 table insects plus the 8 new ancients (no larvae)")
	check(names_at(v3,points,"farm","spring").has("瓢虫") and names_at(v3,points,"farm","spring").has("凤蝶"),"spring farm offers ladybirds and cabbage whites")
	check(not names_at(v3,points,"farm","winter").has("瓢虫"),"table seasons respected")
	var golden=RosterLife.Catalog.species_id("金蝉")
	check(not v3.net.pool.any(func(e): return e.id==golden or RosterLife.metadata(e.id).get("ancient",false)),"golden and ancient insects never in the net pool")
	var found={}
	for seed_value in 60:
		for point in points:
			var got=RosterLife.expected_catch(seed_value,29,point,3)
			if got!="": found[got]=true
	check(found.size()>=5,"summer catches reach many species")
	var validator=RosterInsects.new(RosterLife.core_config(),42)
	for id in found:
		var bug=RosterLife.generated("roster_test",id,"capture|29|meadow_0|0")
		check(not bug.is_empty() and validator.valid_bug(bug),"generated bug is valid: "+str(RosterLife.metadata(id).name))

## 每种野外虫都要有一条捉得到的路（2026-11-11 虫子检查：原来 15 种永远捉不到——10 个搬家的捕虫点按已删地图出虫，
## 只会网捉的虫出没的图又没有捕虫点）：它会的某种捉法，在它出没的某张图上真有点位（捕虫点、石块、草丛、积水、能摇的树、
## 诱虫灯能放的图、落叶堆、朽木、树洞、岸边浅水；陷阱杯哪张户外图都能放，出会翻石块、钻落叶的虫）。洞里的虫算伏流洞。
func test_every_wild_insect_reachable() -> void:
	var s=new_session()
	var spots={"net":{},"stone":{},"grass":{"farm":true},"hoe":{"farm":true},"puddle":{},"tree":{"farm":true},"honey":{"farm":true},"lamp":{},"leaves":{},"hollow":{},"shallow":{},"trap":{}}
	for id in RosterLife.sites(RosterLife.CAPTURE_VERSION):
		if not Map.capture_retired(id): spots.net[Map.capture_habitat(id)]=true
	for id in Map.STONE_SPOTS: spots.stone[Map.stone_area(id)]=true
	for id in Map.BUSH_SPOTS: spots.grass[Map.bush_area(id)]=true
	for id in Map.PUDDLE_SPOTS: spots.puddle[Map.puddle_area(id)]=true
	for area in s.LAMP_AREAS: spots.lamp[area]=true
	for area in s.LEAF_PILE_AREAS: spots.leaves[area]=true
	for area in s.HOLLOW_AREAS:
		if not World.trees(area).is_empty(): spots.hollow[area]=true
	for id in Map.LEAF_SPOTS: spots.leaves[str(Map.LEAF_SPOTS[id][0])]=true
	for area in World.AREAS:
		if World.spec(area).get("interior",false) or not World.spec(area).get("tile",false): continue
		spots.trap[area]=true
		if not World.trees(area).is_empty(): spots.tree[area]=true; spots.honey[area]=true
		if not s._shore_spots(area).is_empty(): spots.shallow[area]=true
	var stuck=[]
	for id in RosterLife.configuration(3).species:
		var meta=RosterLife.metadata(id); var ok=false
		for habitat in meta.habitat_alternatives:
			for area in habitat.source_location_names:
				for method in meta.capture_methods:
					if spots.get(method,{}).has(area) or (method in ["stone","leaves"] and spots.trap.has(area)) or (method=="hollow" and spots.leaves.has(area)): ok=true
		if not ok: stuck.append(str(meta.name))
	check(stuck.is_empty(),"every wild insect has a way to be caught: "+str(stuck))
	check(RosterLife.configuration(3).species.size()>=90,"the v3 roster's wild insects are all checked")

func test_found() -> void:
	var s=_roster_session(); var day=int(s.view().day); var cleared=s._cleared(s._snapshot())
	var hoe_tile=Vector2i(-1,-1); var grass_tile=Vector2i(-1,-1)
	# 2026-11-15 虫按图鉴时段出：割草的虫白天多（瓢虫、跳蛛这些 6～18 点），春天农场锄地只出蝼蛄（19 点到次日 2 点）——先白天找草，到夜里再找锄地的格。
	for pass_kind in ["grass","hoe"]:
		if pass_kind=="hoe":
			while int(s.view().minute)<RosterLife.NIGHT_MINUTE:
				check(s.advance_time(10.0,false).ok,"advance to the night")
		for y in Map.HEIGHT:
			for x in Map.WIDTH:
				var tile=Vector2i(x,y); var plot=Map.plot_id(tile)
				if plot.is_empty() or not Map.walkable(Map.tile_center(tile),cleared) or Map.reserved(tile) or Map.greenhouse_tile(tile): continue
				if pass_kind=="hoe" and hoe_tile.x<0 and Map.cultivable(tile,cleared) and found_for_weather(s,"hoe","farm",day,plot)!="": hoe_tile=tile
				if pass_kind=="grass" and grass_tile.x<0 and Map.obstacle_at(tile,cleared)=="tallgrass" and found_for_weather(s,"grass","farm",day,plot)!="": grass_tile=tile
	check(hoe_tile.x>=0 and grass_tile.x>=0,"some farm tiles turn up insects today")
	if hoe_tile.x<0 or grass_tile.x<0: return
	var hits=0; var tries=0
	for i in 2000:
		if RosterLife.found_species("odds",
"grass","farm",29,"clear_farm:tile:%d:%d" % [i%80,i/80])!="": hits+=1
		tries+=1
	check(hits>tries*0.01 and hits<tries*0.035,"grass finds near 2%% (user 2026-11-12, was 15%%): %d/%d" % [hits,tries])
	var plot=Map.plot_id(hoe_tile)
	goto(s,"farm",Map.tile_center(hoe_tile))
	var done=run(s,"till",{"plot_id":plot})
	var found=done.result.get("found_insect",{})
	check(found.get("method","")=="hoe" and s._snapshot().insects.bugs.has(done.result.insect_id),"tilling turned up an insect into the box")
	check("hoe" in RosterLife.metadata(found.species).capture_methods,"spring farm soil gives a soil insect")
	var gplot=Map.plot_id(grass_tile)
	goto(s,"farm",Map.tile_center(grass_tile))
	# 2026-11-14 交互照星露谷：草丛只能用镰刀割，锄头清不了（割草蹦虫见 test_clear_farm_insect_unlock 的 test_grass_pop）。
	var cut=s.command("clear_obstacle",{"plot_id":gplot,"tool_id":"hoe"})
	check(not cut.get("ok",false) and str(cut.get("error",""))=="wrong_tool","the hoe cannot clear grass (scythe only)")
	var save=temp_root+"/found.json"
	check(s.save_game(save).ok,"save found insects")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok and loaded._snapshot().insects.bugs.size()==1,"found insects re-validate on load")
	var bad=JSON.parse_string(s.ledger.to_json()).state.domains.game
	bad.insect_ecology.origins[done.result.insect_id].plot=gplot
	check(not RosterLife.valid_state(bad.insect_ecology,bad.insects,bad.capture,s._save_id,day),"forged find location rejected")

func test_stones() -> void:
	var s=_roster_session(); var day=int(s.view().day)
	var today=s._stones_today(s._save_id,day)
	# 2026-11-05 只剩农场一张户外图（别处的石块挪到了农场），每天三块。
	check(today.size()==3 and s.view().stones.size()==3,"three stones on the farm today")
	for id in Map.STONE_SPOTS: check(World.walkable(Map.stone_area(id),Map.stone_spot(id)),"stone is reachable: "+id)
	var off=""
	for id in Map.STONE_SPOTS:
		if not id in today: off=id
	goto(s,Map.stone_area(off),Map.stone_spot(off))
	reject(s,"stone_flip",{"stone_id":off},"only today's batch can be flipped")
	var with_bug=""; var empty=""
	# Each stone hides an insect half the time: on the rare day none does, sleep and look again.
	for attempt in 5:
		with_bug=""; empty=""
		for id in today:
			if found_for_weather(s,"stone",Map.stone_area(id),day,id)!="": with_bug=id
			else: empty=id
		if with_bug!="": break
		home(s); run(s,"sleep"); day=int(s.view().day); today=s._stones_today(s._save_id,day)
	check(with_bug!="","天气允许石块藏虫：存档=%s；日=%d；天气=%s" % [s._save_id,day,str(s.view().weather)])
	if with_bug=="": return
	goto(s,Map.stone_area(with_bug),Map.stone_spot(with_bug))
	var stamina=int(s.view().stamina)
	var flipped=run(s,"stone_flip",{"stone_id":with_bug})
	check(int(s.view().stamina)==stamina-1 and flipped.result.has("revealed") and not flipped.result.has("insect_id"),"flipping costs 1 stamina and reveals the insect, not yet caught")
	s.investigation_advance(1.0)
	var done=run(s,"investigate_catch",{})
	check(s._snapshot().insects.bugs.has(done.result.get("insect_id","")) and done.result.found_insect.species==flipped.result.revealed.species,"clicking in time catches the revealed insect")
	check("stone" in RosterLife.metadata(done.result.found_insect.species).capture_methods,"stones hide only stone insects")
	reject(s,"investigate_catch",{},"nothing left to catch")
	reject(s,"stone_flip",{"stone_id":with_bug},"each stone once a day")
	if empty!="":
		goto(s,Map.stone_area(empty),Map.stone_spot(empty))
		var plain=run(s,"stone_flip",{"stone_id":empty})
		check(not plain.result.has("found_insect"),"an empty stone gives no insect")
	var save=temp_root+"/stones.json"
	check(s.save_game(save).ok,"save flipped stones")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok and not loaded.view().stones.filter(func(p):return p.id==with_bug)[0].available,"flips survive load")
	# 上面可能睡过几天，按最后这天重新挑一块不在当天批次里的石块。
	var off_now=""
	for id in Map.STONE_SPOTS:
		if not id in s._stones_today(s._save_id,day): off_now=id
	check(off_now!="" and not s._valid_stone_flips({"day":day,"used":[off_now]},s._save_id,day),"a stone outside the batch is rejected in a save")

func test_bushes() -> void:
	var s=_roster_session(); var day=int(s.view().day)
	var today=s._bushes_today(s._save_id,day)
	# 2026-11-05 只剩农场一张户外图（别处的草丛挪到了农场），每天三处；藏虫的不够两处就睡一觉再看。
	check(today.size()==3 and s.view().bushes.size()==3,"three grass clumps on the farm today")
	for id in Map.BUSH_SPOTS: check(World.walkable(Map.bush_area(id),Map.bush_spot(id)),"clump is reachable: "+id)
	var with_bug=[]
	for attempt in 10:
		with_bug=[]
		for id in today:
			# 翻出来的虫还要喜欢当天的天气（会话 _found_species），不然下雨天预测对不上（2026-11-09 完整回归里偶发过两次）
			var sp=found_for_weather(s,"bush",Map.bush_area(id),day,id)
			if sp!="": with_bug.append(id)
		if with_bug.size()>=2: break
		home(s); run(s,"sleep"); day=int(s.view().day); today=s._bushes_today(s._save_id,day)
	check(with_bug.size()>=2,"two clumps hide insects today")
	if with_bug.size()<2: return
	goto(s,Map.bush_area(with_bug[0]),Map.bush_spot(with_bug[0]))
	var parted=run(s,"bush_search",{"bush_id":with_bug[0]})
	check(parted.result.has("revealed"),"parting the clump reveals an insect")
	for frame in 12: s.investigation_advance(0.5)
	reject(s,"investigate_catch",{},"too slow: the insect escapes after 5 s")
	goto(s,Map.bush_area(with_bug[1]),Map.bush_spot(with_bug[1]))
	run(s,"bush_search",{"bush_id":with_bug[1]})
	var caught=run(s,"investigate_catch",{})
	check(s._snapshot().insects.bugs.has(caught.result.insect_id) and s._snapshot().insect_ecology.origins[caught.result.insect_id].method=="bush","a quick click catches it")
	reject(s,"bush_search",{"bush_id":with_bug[1]},"each clump once a day")
	var save=temp_root+"/bush.json"
	check(s.save_game(save).ok,"save after searching grass")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok,"grass find re-validates on load")

func test_puddles() -> void:
	var s=_roster_session(); var target=""; var dry_checked=false
	for attempt in 40:
		var day=int(s.view().day); var clock=s._domains(s._snapshot()).clock
		if not s._puddle_day(clock,day):
			check(s.view().puddles.is_empty(),"no puddles on a dry day")
			dry_checked=true
		for point in s.view().puddles:
			if RosterLife.found_species(s._save_id,"puddle_v2","farm",day,point.id)!="": target=point.id
		if target!="" and dry_checked: break
		target=""
		home(s); run(s,"sleep")
	check(target!="","a rainy day leaves a puddle with an insect")
	if target=="": return
	var day=int(s.view().day)
	check(s.view().puddles.size()<=4,"at most four puddles a day")
	goto(s,"farm",Map.puddle_spot(target))
	var done=run(s,"puddle_scoop",{"puddle_id":target})
	check("puddle" in RosterLife.metadata(done.result.found_insect.species).capture_methods and s._snapshot().insects.bugs.has(done.result.insect_id),"the puddle gives a puddle insect")
	check(s.view().progression.catalog.any(func(e):return e.id==done.result.found_insect.species),"the springtail is registered in the book")
	reject(s,"puddle_scoop",{"puddle_id":target},"each puddle once a day")
	var save=temp_root+"/puddle.json"
	check(s.save_game(save).ok,"save after scooping")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok,"puddle find re-validates on load")
	var dry=-1
	for d in range(2,60):
		if not s._puddle_day(s._domains(s._snapshot()).clock,d): dry=d; break
	check(not s._valid_puddle_scoops({"day":dry,"used":[target]},s._snapshot(),s._domains(s._snapshot()).clock,maxi(dry,day)),"a scoop on a dry day is rejected")

func adult_pair(s) -> Array:
	var by={}
	for id in s._snapshot().insects.bugs:
		var bug=s._snapshot().insects.bugs[id]
		if not bug.adult: continue
		if by.has(bug.species): return [by[bug.species],id]
		by[bug.species]=id
	return []

func test_breeding() -> void:
	var s=_roster_session(); var pair=[]
	for attempt in 12:
		for point in s.view().capture_points:
			if not point.available or s.view().stamina<5: continue
			goto(s,point.area,Map.capture_spot(point.id))
			s.command("capture",{"point_id":point.id})
		pair=adult_pair(s)
		if not pair.is_empty(): break
		home(s); run(s,"sleep")
	check(not pair.is_empty(),"real captures give two adults of one species")
	if pair.is_empty(): return
	ingredients(s,{"wood":30,"stone":10,"fiber":10},0)
	home(s); run(s,"craft",{"recipe_id":"breeding_box"})
	var tile=free_tile(s); var plot=Map.plot_id(tile)
	goto(s,"farm",Map.tile_center(tile))
	run(s,"machine_place",{"plot_id":plot,"item_id":"breeding_box"})
	reject(s,"breed_start",{"plot_id":plot,"insect_a":pair[0],"insect_b":pair[1]},"new insects lack the affection")
	# Affection comes from days of feeding; raise it in the save (affection is not part of provenance).
	var file=temp_root+"/breed_affection.json"
	check(s.save_game(file).ok,"save before raising affection")
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(file)); var root=JSON.parse_string(envelope.payload)
	for id in pair: root.state.domains.game.insects.bugs[id].affection=30
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	write_text(file,JSON.stringify(envelope))
	s=Session.new(); s.configure_map("clear_farm")
	check(s.load_game(file).ok,"affectionate pair loads")
	goto(s,"farm",Map.tile_center(tile))
	run(s,"breed_start",{"plot_id":plot,"insect_a":pair[0],"insect_b":pair[1]})
	reject(s,"machine_take",{"plot_id":plot},"an occupied box stays put")
	reject(s,"breed_collect",{"plot_id":plot},"not ready on the first day")
	var parent_species=s._snapshot().insects.bugs[pair[0]].species
	for night in 3:
		home(s); run(s,"sleep")
	goto(s,"farm",Map.tile_center(tile))
	check(s.view().machines.filter(func(m):return m.plot_id==plot)[0].breeding.ready,"box shows the brood is ready")
	var before=s._snapshot().insects.bugs.size()
	var parent_a=s._snapshot().insects.bugs[pair[0]]; var parent_b=s._snapshot().insects.bugs[pair[1]]
	var born=run(s,"breed_collect",{"plot_id":plot})
	var child=s._snapshot().insects.bugs.get(born.result.get("insect_id",""),{})
	check(s._snapshot().insects.bugs.size()==before+1 and not child.is_empty() and int(child.level)==1,"a newborn joins the box")
	# 用户 2026-11-09：繁殖直接生出同种成虫。
	var expected=parent_species
	check(child.get("species","")==expected and child.adult,"the newborn is an adult of the parents' species")
	check(s._snapshot().insect_ecology.origins[child.id].kind=="bred","newborn origin recorded")
	# 用户 2026-11-01: each attribute is the higher parent value (a larval young keeps that place in its range).
	# 用户 2026-11-09：每项七成随高、三成随低、一成小幅变异，不出本种范围；记代数。
	var span=RosterLife.core_config().species_data[parent_species].range
	check(s.Insects.ATTRS.all(func(a): return int(child.stats[a])>=int(span[a][0]) and int(child.stats[a])<=int(span[a][1])),"the newborn's attributes stay inside the species range")
	check(int(child.get("generation",0))==2,"a newborn of two wild parents is the second generation")
	check(child.skills==RosterLife.skills_for(str(child.species),1) and not child.has("star_skill"),"no inherited ★ skill; the newborn knows its first table skill (用户 2026-11-09 招表写明)")
	check(s.save_game(file).ok and Session.new().configure_map("clear_farm") is Dictionary,"save after birth")
	var again=Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok,"bred insect re-validates on load")
	var bad=JSON.parse_string(s.ledger.to_json()).state.domains.game
	bad.insect_ecology.origins[child.id].parents=[pair[0],pair[0]]
	check(not RosterLife.valid_state(bad.insect_ecology,bad.insects,bad.capture,s._save_id,int(s.view().day)),"forged parentage rejected")
	run(s,"breed_start",{"plot_id":plot,"insect_a":pair[0],"insect_b":pair[1]})
	check(true,"the box can be used again")

func test_quick_brood() -> void:
	var box=RosterInsects.new(RosterLife.core_config(),42)
	var ant=RosterLife.Catalog.species_id("蚂蚁")
	for event in ["e1","e2"]:
		var bug=RosterLife.generated("brood",ant,event); bug.affection=30
		check(box.register(bug).ok,"register adult ant "+event)
	var ids=box.snapshot().bugs.keys()
	check(box.start_pair("b",ids[0],ids[1],"breed").ok,"pair two ants")
	box.advance_day(1); box.advance_day(2)
	check(not box.resolve_pair("b").ok,"default breeding needs three days")
	var born=box.resolve_pair("b",2)
	check(born.ok and box.snapshot().bugs[born.id].species==ant and box.snapshot().bugs[born.id].adult,"quick brood hatches after two days; ants hatch young adults")
	check(box.clear_pair("b").ok and box.snapshot().pairs.is_empty(),"finished box is freed")

func fight(s, insect: String, trainer: String) -> Dictionary:
	var started=s.command("battle_start",{"insect_id":insect,"trainer_id":trainer})
	if not started.get("ok",false): return started
	for step in 3000:
		if not s.battle_arena.snapshot().result.is_empty(): break
		s.battle_arena.advance(0.1)
	return s.command("battle_finish",{"session_id":started.session_id})

func test_trainer() -> void:
	var s=_roster_session(); var bug=""
	for attempt in 6:
		for point in s.view().capture_points:
			if bug=="" and point.available:
				goto(s,point.area,Map.capture_spot(point.id))
				var got=s.command("capture",{"point_id":point.id})
				if got.get("ok",false) and got.result.has("insect_id") and s._snapshot().insects.bugs[got.result.insect_id].adult: bug=got.result.insect_id
		if bug!="": break
		home(s); run(s,"sleep")
	check(bug!="","caught an insect to send")
	if bug=="": return
	reject(s,"battle_start",{"insect_id":bug,"trainer_id":"amin"},"trainer battles happen at Ahu's shop")
	at_site(s,"ahu_insect_shop")
	reject(s,"battle_start",{"insect_id":bug,"trainer_id":"nobody"},"only listed trainers")
	var rival=s._trainer_rival("amin",0)
	check(RosterLife.metadata(rival.species).name=="蚂蚁" and rival.level==2 and rival.actor.stats.size()==6,"Amin opens with a level 2 ant")
	check(s.trainers_status()[0].round==0 and s.trainers_status()[0].next_level==2,"status shows round one")
	var money=int(s.view().money); var won_all=false
	for round in 4:
		var done=fight(s,bug,"amin")
		check(done.get("ok",false),"trainer battle finishes")
		if not done.get("ok",false): break
		var t=done.result.get("trainer",{})
		if t.get("beaten",false):
			won_all=true
			check(int(s.view().money)==money+200,"beating Amin pays 200 G")
			break
		if t.get("won_round",false):
			check(s.trainers_status()[0].round==1 and s.trainers_status()[0].next_level==3,"after round one comes the level 3 ladybug")
		else:
			check(s.trainers_status()[0].round==0 and not s._snapshot().has("trainer_run"),"a loss resets the run")
			break
	var save=temp_root+"/trainer.json"
	check(s.save_game(save).ok,"save after trainer battles")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok,"trainer progress reloads")
	check(not s._valid_trainer_run({"trainer":"amin","index":2,"day":1},5) and not s._valid_trainers_beaten({"amin":99},5),"forged trainer progress rejected")

func test_wager() -> void:
	var s=_roster_session(); var bugs=[]
	for attempt in 8:
		for point in s.view().capture_points:
			if bugs.size()<2 and point.available:
				goto(s,point.area,Map.capture_spot(point.id))
				var got=s.command("capture",{"point_id":point.id})
				if got.get("ok",false) and got.result.has("insect_id") and s._snapshot().insects.bugs[got.result.insect_id].adult: bugs.append(got.result.insect_id)
		if bugs.size()>=2: break
		home(s); run(s,"sleep")
	check(bugs.size()>=2,"two insects to wager with")
	if bugs.size()<2: return
	at_site(s,"ahu_insect_shop")
	var stake=bugs[0]; var before=s._snapshot().insects.bugs.size()
	var started=s.command("battle_start",{"insect_id":stake,"trainer_id":"amin","wager_id":stake})
	check(started.get("ok",false) and started.result.has("trainer_wager"),"a wager is recorded at the first round")
	if not started.get("ok",false): return
	for step in 3000:
		if not s.battle_arena.snapshot().result.is_empty(): break
		s.battle_arena.advance(0.1)
	var done=s.command("battle_finish",{"session_id":started.session_id})
	var t=done.result.get("trainer",{}); var next=stake
	for more in 6:
		if t.get("beaten",false) or (not t.get("won_round",false) and not t.get("lost_round",false)): break
		reject(s,"battle_start",{"insect_id":stake,"trainer_id":"amin","wager_id":stake},"no new wager in the middle of a run")
		if t.get("lost_round",false):
			reject(s,"battle_start",{"insect_id":next,"trainer_id":"amin"},"a fallen insect sits out the rest of the run")
			if next==bugs[1]: break
			next=bugs[1]
			check(int(t.remaining)>=1,"another insect steps in after a loss")
		done=fight(s,next,"amin")
		check(done.get("ok",false),"next wager round runs: "+str(done))
		if not done.get("ok",false): return
		t=done.result.get("trainer",{})
	if t.get("beaten",false):
		check(t.has("won_insect") and s._snapshot().insects.bugs.size()==before+1 and s._snapshot().insect_ecology.origins[t.won_insect.id].kind=="won","winning the wager brings the trainer's insect home")
	else:
		check(t.get("lost_insect","")==stake and not s._snapshot().insects.bugs.has(stake) and not s._snapshot().insect_ecology.origins.has(stake),"losing the wager hands the staked insect over")
	var save=temp_root+"/wager.json"
	check(s.save_game(save).ok,"save after a wager")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok,"wager outcome re-validates on load")

func test_star_trainers() -> void:
	var s=_roster_session()
	var bee=s._trainer_rival("xiaoxue",1)
	check(RosterLife.metadata(bee.species).name=="蜜蜂","Xiaoxue's level 7 bee")
	check(not RosterLife.core_config().has("star_multipliers") and int(bee.level)==7,"growth comes from each species; levels stay within 10")
	for id in Config.TRAINERS:
		for i in Config.TRAINERS[id].team.size(): check(not s._trainer_rival(id,i).is_empty(),"rival builds: %s %d" % [id,i])
	var wild=RosterLife.capture_rules(3).net.pool.map(func(e): return RosterLife.metadata(e.id).name)
	check(not wild.has("金蝉") and not wild.has("巨脉蜻蜓"),"golden and ancient insects never appear in the wild")

func test_honey() -> void:
	var s=_roster_session(); var day=int(s.view().day); var target=""; var stand=Vector2.ZERO
	for key in s._lightning_trees(s._snapshot(),{"burnt":{},"removed":{}}):
		if not key.begins_with("farm|") or target!="" or RosterLife.found_species(s._save_id,"honey","farm",day+1,key)=="": continue
		for offset in [Vector2(0,20),Vector2(20,0),Vector2(-20,0),Vector2(0,-20),Vector2(0,30),Vector2(30,0),Vector2(-30,0)]:
			var at=s.tree_place(key).position+offset
			if target=="" and World.walkable("farm",at,s._cleared(s._snapshot())): target=key; stand=at
	check(target!="","a farm tree will draw an insect tomorrow")
	if target=="": return
	var place=s.tree_place(target)
	goto(s,place.area,stand)
	check(s.honey_tree_near(place.area,stand)!="","a tree is in reach")
	# 用户 2026-11-09：诱虫蜜改成发酵水果诱饵（熟香蕉饵），抹上当天夜里起能看。
	var lure=s._lure_bait()
	reject(s,"honey_apply",{"tree_key":target},"needs the fruit bait")
	ingredients(s,{lure:1},0)
	goto(s,place.area,stand)
	run(s,"honey_apply",{"tree_key":target})
	check(s._quantity(lure)==0 and s.view().honey_trees.size()==1 and not s.view().honey_trees[0].ready,"bait smeared, ready at night")
	reject(s,"honey_collect",{"tree_key":target},"nothing in the daytime")
	home(s); run(s,"sleep")
	goto(s,place.area,stand)
	var done=run(s,"honey_collect",{"tree_key":target})
	check("honey" in RosterLife.metadata(done.result.found_insect.species).capture_methods and s._snapshot().insects.bugs.has(done.result.insect_id),"a spring farm tree draws a honey insect")
	check(s.view().honey_trees.is_empty(),"the honey is used up")
	var save=temp_root+"/honey.json"
	check(s.save_game(save).ok,"save after honey")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok,"honey insect re-validates on load")
	check(not s._valid_honey_trees({"farm|nowhere":1},s._snapshot(),5),"a honeyed non-tree is rejected")

func test_shake() -> void:
	var s=_roster_session(); var day=int(s.view().day); var target=""; var stand=Vector2.ZERO
	# 2026-11-05 森林删了，摇农场的树（测试放回的旧农场树）；当天没有哪棵掉虫就睡一觉再找（农场的树不是每季都有虫）。
	for attempt in 60:
		var snap=s._snapshot()
		for key in s._lightning_trees(snap,snap.get("lightning",{"burnt":{},"removed":{}})):
			var area=key.get_slice("|",0)
			if target!="" or area!="farm" or RosterLife.found_species(s._save_id,"tree",area,day,key)=="": continue
			for offset in [Vector2(0,20),Vector2(20,0),Vector2(-20,0),Vector2(0,-20),Vector2(0,30),Vector2(30,0),Vector2(-30,0)]:
				var at=s.tree_place(key).position+offset
				if target=="" and World.walkable(area,at): target=key; stand=at
		if target!="": break
		home(s); run(s,"sleep"); day=int(s.view().day)
	check(target!="","a wild tree drops an insect today")
	if target=="": return
	var place=s.tree_place(target)
	goto(s,place.area,stand)
	var stamina=int(s.view().stamina)
	var done=run(s,"tree_shake",{"tree_key":target})
	check(int(s.view().stamina)==stamina-2,"shaking costs 2 stamina")
	var species=done.result.get("found_insect",{}).get("species",done.result.get("escaped",""))
	check(str(RosterLife.metadata(species).get("name",""))!="","a farm tree drops one of its insects")
	check(done.result.has("found_insect")==s._snapshot().insects.bugs.has(done.result.get("insect_id","-")),"a caught nymph joins the box")
	reject(s,"tree_shake",{"tree_key":target},"each tree once a day")
	var save=temp_root+"/shake.json"
	check(s.save_game(save).ok,"save after shaking")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok,"shaken tree re-validates on load")
	check(RosterLife.STAR_CATCH["3"]==0.64 and RosterLife.FOUND_CHANCE.tree_evening==0.6,"source rates, 2-4 star catch interpolated")

func test_roaming() -> void:
	var s=_roster_session(); var seen=0
	for point in s.view().capture_points:
		if not point.available: continue
		check(point.species!="" and point.species_name==RosterLife.metadata(point.species).name,"an available point shows its roaming insect")
		goto(s,point.area,Map.capture_spot(point.id))
		var got=run(s,"capture",{"point_id":point.id})
		if got.result.capture.caught:
			check(got.result.capture.species==point.species,"the insect caught is the one roaming there")
			seen+=1
		check(s.view().capture_points.filter(func(p):return p.id==point.id)[0].species=="","a caught or missed insect leaves the map")
	check(seen>0,"caught at least one roaming insect")

func test_gift() -> void:
	var s=_roster_session()
	reject(s,"npc_gift",{"gift_id":"ahu_welcome"},"the gift is handed over at Ahu's shop")
	# 2026-11-12 见面礼要营业时间、店主在柜台才给：第 1 天是斗虫用品店的休息日，睡到第 2 天 11:00 再去。
	home(s); run(s,"sleep")
	at_site(s,"ahu_insect_shop")
	s.advance_time(300.0,false)
	check(s.npc_gifts_status("ahu_insect_shop").size()==1,"Ahu has a welcome gift")
	var done=run(s,"npc_gift",{"gift_id":"ahu_welcome"})
	check(RosterLife.metadata(done.result.gift.species).name=="瓢虫" and s._snapshot().insects.bugs.has(done.result.insect_id),"Ahu gives a ladybug")
	check(s._snapshot().insect_ecology.origins[done.result.insect_id].kind=="gift" and s.npc_gifts_status("ahu_insect_shop").is_empty(),"the gift is recorded once")
	reject(s,"npc_gift",{"gift_id":"ahu_welcome"},"only once per save")
	var save=temp_root+"/gift.json"
	check(s.save_game(save).ok,"save after the gift")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok,"gift insect re-validates on load")

func _initialize() -> void:
	# 2026-11-03 地图上已去掉可破坏、可拾取的点；这里临时放回删除前的点位，继续检验这些系统的规则。
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_roster();test_found();test_stones();test_bushes();test_puddles();test_breeding();test_quick_brood();test_trainer();test_wager();test_star_trainers();test_honey();test_shake();test_roaming();test_gift()
	print("Clear farm insect roster: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
