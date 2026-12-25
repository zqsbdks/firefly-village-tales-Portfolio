extends "res://tests/clear_farm/test_clear_farm_season_orders.gd"
const WorldObjects = preload("res://runtime/world_objects.gd")

func storm_clock(s, minute: int):
	var doc=JSON.parse_string(s._domains(s._snapshot()).clock.to_json())
	# Weather follows the day, so use the first thunderstorm day of this save's calendar.
	doc.state.weather="storm"; doc.state.minute=minute
	for day in range(1,400):
		doc.state.day=day
		var clock=WorldClock.new()
		if clock.load_json(JSON.stringify(doc)).ok: return clock
	check(false,"storm clock fixture")
	return null

func with_lightning(s, lightning: Dictionary) -> void:
	# Deliberate fixture: burnt trees placed directly, then loaded through full validation.
	var doc=JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game.lightning=lightning
	var candidate=s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).ok,"lightning fixture loads")
	s.ledger=candidate

func farm_tree(s) -> Vector2i:
	for tile in Map.objects():
		if Map.TREE_KINDS.has(Map.objects()[tile].kind) and not s._cleared(s._snapshot()).has(Map.plot_id(tile)):
			for offset in [Vector2(0,20),Vector2(0,-20),Vector2(20,0),Vector2(-20,0)]:
				if World.walkable("farm",Map.tile_center(tile)+offset,s._cleared(s._snapshot())): return tile
	return Vector2i(-1,-1)

func test_strikes() -> void:
	var s=new_session(); var snap=s._snapshot()
	check(s._lightning_after(snap.duplicate(true),s._domains(snap).clock,1200).is_empty(),"no lightning record on a clear day")
	var day_end=s._lightning_after(snap.duplicate(true),storm_clock(s,600),1560)
	var tree_keys=s._lightning_trees(snap,{"burnt":{},"removed":{}})
	var trees=tree_keys.size()
	check(trees>100 and not day_end.burnt.is_empty(),"a storm day strikes some of the %d trees" % trees)
	# 2026-11-09 正式地图的林子接上了树：农场的树照旧每棵每小时 1.5%，每张户外图一天最多劈中 3 棵。
	var per_area={}
	for key in day_end.burnt: per_area[key.get_slice("|",0)]=int(per_area.get(key.get_slice("|",0),0))+1
	var expected=tree_keys.filter(func(k): return k.begins_with("farm|")).size()*20*0.015
	check(int(per_area.get("farm",0))>expected*0.4 and int(per_area.get("farm",0))<expected*1.8+2,"farm trees: about 1.5%% per tree per hour (%d of ~%d)" % [int(per_area.get("farm",0)),int(expected)])
	check(per_area.keys().all(func(a): return a=="farm" or int(per_area[a])<=Session.LIGHTNING_MAP_CAP),"each formal map loses at most three trees a storm day: "+str(per_area))
	check(per_area.size()>1,"trees on the formal maps are struck too")
	var morning=s._lightning_after(snap.duplicate(true),storm_clock(s,600),600)
	var noon=s._lightning_after(snap.duplicate(true),storm_clock(s,600),720)
	for key in morning.burnt: check(noon.burnt.has(key),"later settlement keeps earlier strikes")
	var split=s._lightning_after(snap.duplicate(true).merged({"lightning":morning},true),storm_clock(s,720),720)
	check(split.burnt==noon.burnt,"settling in steps gives the same strikes as at once")
	check(s._lightning_after(snap.duplicate(true).merged({"lightning":noon},true),storm_clock(s,720),720).is_empty(),"settled hours are never re-rolled")

func test_chop() -> void:
	var s=new_session()
	var tile=farm_tree(s); var plot=Map.plot_id(tile)
	check(tile.x>=0,"found a reachable farm tree")
	with_lightning(s,{"day":1,"minute":360,"burnt":{"farm|"+plot:1},"damage":{},"removed":{}})
	for offset in [Vector2(0,20),Vector2(0,-20),Vector2(20,0),Vector2(-20,0)]:
		if World.walkable("farm",Map.tile_center(tile)+offset,s._cleared(s._snapshot())): goto(s,"farm",Map.tile_center(tile)+offset); break
	reject(s,"clear_obstacle",{"plot_id":plot,"tool_id":"axe"},"burnt tree is not an ordinary tree")
	var stamina=int(s.view().stamina)
	for i in 3: run(s,"burnt_chop",{"tree_key":"farm|"+plot})
	check(int(s._snapshot().lightning.damage["farm|"+plot])==3*WorldObjects.power_of(WorldObjects.hits("burnt_tree"),0) and int(s.view().stamina)==stamina-6,"each axe hit costs two stamina and adds damage")
	var last=run(s,"burnt_chop",{"tree_key":"farm|"+plot})
	check(last.result.burnt.cleared and s._cleared(s._snapshot()).has(plot),"fourth hit clears the burnt farm tree")
	check(s.pick_ground_drops().get("ok",false),"pick up the burnt wood drops from the ground")
	# 原件 §6：木炭 2～4、雷击木 1～2（2026-11-14 雷击木单独成一件 lightning_wood；thunder_wood 是硬木，不掉）
	check(s._quantity("charcoal")>=2 and s._quantity("charcoal")<=4 and s._quantity("lightning_wood")>=1 and s._quantity("lightning_wood")<=2 and s._quantity("thunder_wood")==0,"burnt wood drops charcoal 2-4 and lightning-struck wood 1-2, no hardwood")
	reject(s,"burnt_chop",{"tree_key":"farm|"+plot},"cleared burnt tree is gone")
	var save=temp_root+"/lightning.json"
	check(s.save_game(save).ok,"save lightning record")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok and loaded._cleared(loaded._snapshot()).has(plot),"cleared burnt farm tree survives load")
	var bad=new_session()
	var doc=JSON.parse_string(bad.ledger.to_json())
	doc.state.domains.game.lightning={"day":1,"minute":360,"burnt":{"forest|999":1},"damage":{},"removed":{}}
	check(not bad._ledger().load_json(JSON.stringify(doc)).ok or not bad._valid_lightning(doc.state.domains.game.lightning,doc.state.domains.game,1),"unknown tree key rejected")

## 2026-11-09 雷击果树：果树不变焦木，劈中后当天树上的果子摘下来是木炭（会话 _fruit_tree_struck）。
func test_fruit_trees() -> void:
	var s=new_session()
	var calm=s._domains(s._snapshot()).clock
	check(not s._fruit_tree_struck("tree_1",calm),"no storm, no strike")
	var night=storm_clock(s,1550); var morning=storm_clock(s,400)
	var struck=0
	for i in 200:
		if s._fruit_tree_struck("probe_%d" % i,night): struck+=1
		check(not s._fruit_tree_struck("probe_%d" % i,morning),"nothing is struck before the first storm hour")
	check(struck>=20 and struck<=110,"about a fifth of fruit trees are struck over a whole storm day: %d / 200" % struck)
	var earlier=0
	var noon=storm_clock(s,720)
	for i in 200:
		if s._fruit_tree_struck("probe_%d" % i,noon):
			earlier+=1
			check(s._fruit_tree_struck("probe_%d" % i,night),"a strike stays struck for the rest of the day")
	check(earlier<=struck,"strikes only accumulate through the day")

func _initialize() -> void:
	# 2026-11-03 地图上已去掉可破坏、可拾取的点；这里临时放回删除前的点位，继续检验这些系统的规则。
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_strikes();test_chop();test_fruit_trees()
	print("Clear farm lightning: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
