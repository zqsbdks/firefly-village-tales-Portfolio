extends "res://tests/clear_farm/test_clear_farm_talents.gd"

func greenhouse_tile(s) -> Vector2i:
	var cleared=s._cleared(s._snapshot())
	for y in range(Map.GREENHOUSE_TILES.position.y,Map.GREENHOUSE_TILES.end.y):
		for x in range(Map.GREENHOUSE_TILES.position.x,Map.GREENHOUSE_TILES.end.x):
			if Map.cultivable(Vector2i(x,y),cleared): return Vector2i(x,y)
	return Vector2i(-1,-1)

func test_greenhouse() -> void:
	var s=new_session()
	ingredients(s,{"wood":100,"stone":100,"iron_ore":10,"wild_onion":1,"wild_berry":1,"mushroom":1,Config.item_id_by_name("松茸"):1,"corn_seed":1},9000)
	var tile=greenhouse_tile(s); var plot=Map.plot_id(tile)
	check(tile.x>=0,"found open greenhouse soil")
	# 2026-11-09 用户同意加大：48 格苗床都在温室屋里（屋里的格子坐标和农场一样），原来露天那 8×3 在里面。
	check(Map.GREENHOUSE_TILES.get_area()==48 and Map.GREENHOUSE_TILES.encloses(Map.GREENHOUSE_RECT),"48 beds include the old 24")
	var cells=0
	for y in range(Map.GREENHOUSE_TILES.position.y,Map.GREENHOUSE_TILES.end.y):
		for x in range(Map.GREENHOUSE_TILES.position.x,Map.GREENHOUSE_TILES.end.x):
			if Map.farm_grid_config().blocked_rows[y][x]=="2" and World.TileMaps.walkable("greenhouse",Map.tile_center(Vector2i(x,y))): cells+=1
	check(cells==48,"every bed is greenhouse soil you can stand on inside")
	var door=""
	for e in World.TileMaps.facts("farm").exits:
		if e.to=="greenhouse": door=e.name
	var front=(Vector2(World.TileMaps.facts("farm").exits.filter(func(e): return e.name==door)[0].cells[0])+Vector2(0.5,1.5))*16
	goto(s,"farm",front)
	check(s.travel_tile(door).get("error","")=="greenhouse_locked","the greenhouse door stays shut before repair")
	goto(s,"farm",Map.tile_center(tile))
	reject(s,"till",{"plot_id":plot},"greenhouse soil is locked before repair")
	check(s.view().greenhouse.repaired==false,"view shows an unrepaired greenhouse")
	until(s,540); goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	check(s.greenhouse_status().blocked_reason=="greenhouse_key_required","repair needs the greenhouse key")
	reject(s,"repair_greenhouse",{},"no key, no repair")
	museum_desk(s)
	for item in ["wild_onion","wild_berry","mushroom",Config.item_id_by_name("松茸")]: run(s,"naturalist_donate",{"item_id":item})
	run(s,"naturalist_claim",{"chapter":"wild"})
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	var offer=s.greenhouse_status()
	check(offer.can_commit and int(offer.cost.money)==8000,"source repair cost offered")
	var money=int(s.view().money)
	var request=identified(s,{},"repair_greenhouse_once")
	run(s,"repair_greenhouse",request)
	check(int(s.view().money)==money-8000 and s._quantity("wood")==0 and s._quantity("stone")==0 and s._quantity("iron_ore")==0,"exact repair fee paid")
	check(s.view().greenhouse.repaired and s.achievements_status().filter(func(a):return a.id=="greenhouse")[0].done_day>0,"repaired greenhouse and its achievement")
	reject(s,"repair_greenhouse",{},"repair once")
	goto(s,"farm",front)
	check(s.travel_tile(door).ok and s._area=="greenhouse","the repaired greenhouse opens from the farm")
	goto(s,"farm",Map.tile_center(tile))
	check(s.command("till",{"plot_id":plot}).get("error","")=="greenhouse_inside_required","beds are worked from inside")
	goto(s,"greenhouse",Map.tile_center(tile))
	run(s,"till",{"plot_id":plot})
	run(s,"sow",{"plot_id":plot,"crop_id":"corn"})
	check(s.view().season=="spring" and not s._snapshot().farm.plots[plot].crop.is_empty(),"summer corn grows in the spring greenhouse")
	var save=temp_root+"/greenhouse.json"
	check(s.save_game(save).ok,"save repaired greenhouse")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok and loaded.view().greenhouse.repaired,"repair survives load")
	var bad=JSON.parse_string(s.ledger.to_json()).state.domains.game
	bad.naturalist.claimed.erase("wild")
	check(not s._valid_greenhouse(bad.greenhouse,bad,int(s.view().day)),"a repaired greenhouse needs the key in the save")

func test_greenhouse_machines() -> void:
	var s=new_session()
	var barrel=Config.item_id_by_name("雨水桶")
	var rot_sprinkler=Config.item_id_by_name("旋转洒水器")
	var drying_rack="drying_rack"
	ingredients(s,{
		"wood":100,"stone":100,"iron_ore":10,
		"wild_onion":1,"wild_berry":1,"mushroom":3,Config.item_id_by_name("松茸"):1,
		"corn_seed":4,"turnip_seed":4,"sprinkler":2,"advanced_sprinkler":1,rot_sprinkler:1,
		"chest":1,drying_rack:1,barrel:1,"insect_box_sand_s":1
	},9000)
	museum_desk(s)
	for item in ["wild_onion","wild_berry","mushroom",Config.item_id_by_name("松茸")]: run(s,"naturalist_donate",{"item_id":item})
	run(s,"naturalist_claim",{"chapter":"wild"})
	until(s,540); goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	run(s,"repair_greenhouse")
	# 1. From outside farm: cannot place into greenhouse beds
	goto(s,"farm",Map.tile_center(Vector2i(11, 11)))
	check(s.command("machine_place",{"plot_id":Map.plot_id(Vector2i(14, 11)),"item_id":"sprinkler"}).get("error","")=="placement_denied","farm side cannot place into greenhouse bed")
	# Outdoor 5x5 sprinkler at (23, 11) reaches x=21 mathematically, but must NOT water greenhouse bed (21, 11) across wall
	var out_sp_tile := Vector2i(23, 11)
	if Map.cultivable(out_sp_tile, s._cleared(s._snapshot())) and Map.walkable(Map.tile_center(out_sp_tile), s._cleared(s._snapshot())):
		goto(s,"farm",Map.tile_center(out_sp_tile))
		run(s,"machine_place",{"plot_id":Map.plot_id(out_sp_tile),"item_id":rot_sprinkler})
	# 2. Enter greenhouse
	var door := ""
	for e in World.TileMaps.facts("farm").exits:
		if e.to == "greenhouse": door = e.name
	var front := (Vector2(World.TileMaps.facts("farm").exits.filter(func(e): return e.name==door)[0].cells[0])+Vector2(0.5,1.5))*16
	goto(s,"farm",front)
	check(s.travel_tile(door).ok and s._area=="greenhouse","entered repaired greenhouse")
	# Bed till + sow beside an untilled bed sprinkler
	var sp_bed := Vector2i(16, 11)
	var crop_a := Vector2i(16, 10)
	var crop_b := Vector2i(17, 11)
	goto(s,"greenhouse",Map.tile_center(crop_a))
	run(s,"till",{"plot_id":Map.plot_id(crop_a)}); run(s,"sow",{"plot_id":Map.plot_id(crop_a),"crop_id":"corn"})
	goto(s,"greenhouse",Map.tile_center(crop_b))
	run(s,"till",{"plot_id":Map.plot_id(crop_b)}); run(s,"sow",{"plot_id":Map.plot_id(crop_b),"crop_id":"corn"})
	# Cannot place sprinkler on already-tilled bed
	reject(s,"machine_place",{"plot_id":Map.plot_id(crop_b),"item_id":"sprinkler"},"cannot place on tilled greenhouse bed")
	# Can place sprinkler on untilled greenhouse bed
	goto(s,"greenhouse",Map.tile_center(sp_bed))
	run(s,"machine_place",{"plot_id":Map.machine_plot_id("greenhouse",sp_bed),"item_id":"sprinkler"})
	# Can place sprinkler on walkable stone floor border beside beds without wasting bed tiles!
	var border_tile := Vector2i(13, 13)
	var border_crop := Vector2i(14, 13)
	goto(s,"greenhouse",Map.tile_center(border_crop))
	run(s,"till",{"plot_id":Map.plot_id(border_crop)}); run(s,"sow",{"plot_id":Map.plot_id(border_crop),"crop_id":"turnip"})
	goto(s,"greenhouse",Map.tile_center(border_tile))
	var border_pid := Map.machine_plot_id("greenhouse",border_tile)
	check(border_pid=="greenhouse:tile:13:13","border spot uses greenhouse:tile prefix")
	run(s,"machine_place",{"plot_id":border_pid,"item_id":"advanced_sprinkler"})
	# Cross-check: edge crop (21, 11) inside greenhouse must NOT be watered by outdoor 5x5 sprinkler at (23,11)
	var east_edge := Vector2i(21, 11)
	goto(s,"greenhouse",Map.tile_center(east_edge))
	run(s,"till",{"plot_id":Map.plot_id(east_edge)}); run(s,"sow",{"plot_id":Map.plot_id(east_edge),"crop_id":"turnip"})
	# Cannot block greenhouse entrance/exit cells
	goto(s,"greenhouse",Map.tile_center(Vector2i(18, 17)))
	reject(s,"machine_place",{"plot_id":Map.machine_plot_id("greenhouse",Vector2i(18, 17)),"item_id":"chest"},"cannot block greenhouse entrance")
	# Insect box still denied inside greenhouse
	goto(s,"greenhouse",Map.tile_center(Vector2i(12, 12)))
	check(s.command("machine_place",{"plot_id":Map.machine_plot_id("greenhouse",Vector2i(12, 12)),"item_id":"insect_box_sand_s"}).get("error","")=="insect_box_area","insect boxes stay farm-only")
	# Place chest + drying rack + rain barrel on open greenhouse floor
	var chest_pid := Map.machine_plot_id("greenhouse",Vector2i(11, 10))
	goto(s,"greenhouse",Map.tile_center(Vector2i(11, 10)))
	run(s,"machine_place",{"plot_id":chest_pid,"item_id":"chest"})
	run(s,"chest_put",{"plot_id":chest_pid,"item_id":"corn_seed","quality":0,"quantity":2})
	var barrel_tile := Vector2i(12, 14)
	goto(s,"greenhouse",Map.tile_center(barrel_tile))
	run(s,"machine_place",{"plot_id":Map.machine_plot_id("greenhouse",barrel_tile),"item_id":barrel})
	# Refill watering can from greenhouse rain barrel
	var doc=JSON.parse_string(s.ledger.to_json())
	for slot in doc.state.slots:
		if slot.id=="water": slot.quantity=1
	var cand=s._ledger(); check(cand.load_json(JSON.stringify(doc)).get("ok",false),"low water fixture"); s.ledger=cand
	goto(s,"greenhouse",Map.tile_center(barrel_tile)+Vector2(0,16))
	run(s,"refill",{})
	check(s._quantity("water")==int(s.view().get("water_capacity",20)),"greenhouse rain barrel refills watering can")
	# Check watering_coverage before sleep & overnight crop growth
	var pa: Dictionary = s.view().plots.filter(func(p): return str(p.id)==Map.plot_id(crop_a))[0]
	var pb: Dictionary = s.view().plots.filter(func(p): return str(p.id)==Map.plot_id(border_crop))[0]
	var pe: Dictionary = s.view().plots.filter(func(p): return str(p.id)==Map.plot_id(east_edge))[0]
	check(pa.watering_coverage.sprinkler and pb.watering_coverage.sprinkler,"sprinkler covers both bed-placed and border-placed greenhouse crops")
	check(not pe.watering_coverage.sprinkler,"outdoor sprinkler never waters greenhouse beds across wall")
	var ga := int(pa.growth); var gb := int(pb.growth); var ge := int(pe.growth)
	# Save & reload keeps greenhouse machines and sprinkler coverage
	var save_path := temp_root + "/greenhouse_machines.json"
	check(s.save_game(save_path).ok,"save with greenhouse machines")
	var loaded := Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(save_path).ok and loaded._area=="greenhouse","reload inside greenhouse with machines")
	check(loaded.view().machines.any(func(m): return str(m.plot_id)==border_pid and str(m.area)=="greenhouse"),"loaded view preserves greenhouse machine & area")
	home(loaded); run(loaded,"sleep")
	var pa2: Dictionary = loaded.view().plots.filter(func(p): return str(p.id)==Map.plot_id(crop_a))[0]
	var pb2: Dictionary = loaded.view().plots.filter(func(p): return str(p.id)==Map.plot_id(border_crop))[0]
	var pe2: Dictionary = loaded.view().plots.filter(func(p): return str(p.id)==Map.plot_id(east_edge))[0]
	check(int(pa2.growth)==ga+1 and int(pb2.growth)==gb+1,"both greenhouse sprinklers advance crop growth overnight")
	check(int(pe2.growth)==ge,"unwatered east greenhouse crop does not grow")
	# Tampering: greenhouse machine without greenhouse unlocked must be rejected by _valid_machines
	var bad_snap: Dictionary = JSON.parse_string(loaded.ledger.to_json()).state.domains.game
	bad_snap.erase("greenhouse")
	check(not loaded._valid_machines(bad_snap.machines,bad_snap,int(loaded.view().day)),"greenhouse machines rejected if greenhouse missing in save")
	var bad_key: Dictionary = bad_snap.machines.duplicate(true)
	bad_key["greenhouse:tile:15:11"] = {"device":"sprinkler","job":{}}
	var ok_snap: Dictionary = JSON.parse_string(loaded.ledger.to_json()).state.domains.game
	check(not loaded._valid_machines(bad_key,ok_snap,int(loaded.view().day)),"greenhouse:tile prefix on bed rejected")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_greenhouse()
	test_greenhouse_machines()
	print("Clear farm greenhouse: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
