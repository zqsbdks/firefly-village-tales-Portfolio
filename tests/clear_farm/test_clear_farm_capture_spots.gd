extends "res://tests/clear_farm/clear_farm_world_base.gd"
## Capture point placement across maps; ecology v2 owns the matching saved configuration.
const InsectLife = preload("res://runtime/game_insect_life.gd")

func test_spots() -> void:
	var areas = {}
	var habitats = {}
	for id in Map.capture_ids():
		var area = Map.capture_area(id)
		areas[area] = areas.get(area,0)+1
		habitats[Map.capture_habitat(id)] = habitats.get(Map.capture_habitat(id),0)+1
		check(not Map.capture_retired(id) and World.walkable(area,Map.capture_spot(id)) and World.walkable(area,Map.capture_home_spot(id)),id+" stands on walkable ground in "+area)
	# 2026-11-07 停用的 10 个点搬到新图：风铃巷 2、蝉时雨森林 6、千年杉林 2；2026-11-11 换第三版名单、旧档作废，虫池也按所在地图（原来按已删地图，永远没虫）。
	# 2026-11-15 捕虫生态第 4 版：虫表写了能网捉的另 12 张图各两个。
	var want={"farm":6,"cicada_forest":6,"furinkoji":2,"cedar_forest":2}
	for area in ["hinata_slope","jizo_path","tadokoro_ranch","kyokyoku_trail","misake","bamboo_grove","aoba_gorge","mirror_lake","reed_boardwalk","shop_street","sakurazaka","underground_stream"]: want[area]=2
	check(areas==want,"placement spread: %s" % str(areas))
	check(habitats==areas,"each point's pool follows the map it stands on: %s" % str(habitats))
	check(Map.capture_ids().size()==InsectLife.sites(4).size() and InsectLife.sites(3).size()==16 and InsectLife.sites(4).size()==40,"one placement per saved capture point; version 3 keeps its sixteen")
	check(InsectLife.capture_points(2).meadow_8=={"source":"net","map":"cicada_forest","x":520,"y":728},"the capture configuration uses the point's real map and coordinates")
	check(InsectLife.capture_points(4).meadow_34.map=="shop_street" and not InsectLife.capture_points(3).has("meadow_34"),"version 4 adds the new points, version 3 does not")

func test_capture_off_farm() -> void:
	var s=new_session()
	check(s._save_fingerprint()==CURRENT_FINGERPRINT,"current capture configuration fingerprint "+s._save_fingerprint())
	check(s.view().capture_points.size()==40,"all forty capture spots are in play")
	var spot=Map.capture_spot("meadow_8")
	goto(s,"cicada_forest",spot)
	var point={}
	for p in s.view().capture_points:
		if str(p.id)=="meadow_8": point=p
	check(not point.is_empty() and Vector2(point.position[0],point.position[1])==spot and point.get("nearby",false),"the moved spot is where the player stands in 蝉时雨森林")

## 新图的采集点、石块、草丛（2026-11-07）：都站在能走的格上；采集点能采到当季的东西；石块每天有几处出现在新图上。
func test_map_points() -> void:
	var bad=[]
	for table in [Map.NEW_FORAGE_SPOTS,Map.NEW_STONE_SPOTS,Map.NEW_BUSH_SPOTS]:
		for id in table:
			if not World.AREAS.has(str(table[id][0])) or not World.walkable(str(table[id][0]),Vector2(table[id][1],table[id][2])): bad.append(id)
	check(bad.is_empty(),"new points stand on walkable ground: "+str(bad))
	# 2026-11-15 鱼虫核对后补：石块加 10（农场、商店街、樱坂、风铃巷、伏流洞各 2），草丛加 8（农场、商店街、樱坂、风铃巷各 2）。
	check(Map.NEW_FORAGE_SPOTS.size()==55 and Map.NEW_STONE_SPOTS.size()==44 and Map.NEW_BUSH_SPOTS.size()==42,"55 forage spots, 44 stones, 42 grass clumps")
	for id in Map.LEAF_SPOTS:
		if not World.walkable(str(Map.LEAF_SPOTS[id][0]),Map.leaf_spot(id)): bad.append(id)
	check(bad.is_empty(),"leaf piles on treeless maps stand on walkable ground: "+str(bad))
	var s=new_session()
	var id="forage_hinata_slope_1"
	goto(s,"hinata_slope",Map.forage_spot(id))
	# 2026-11-09 野生物产按地图季节出；2026-11-11 主管定：每天在这张图这一季能长的几样里随机出一样（Config.forage_today），没有就照配置的那样。
	var cfg=preload("res://runtime/game_config.gd")
	var item=str(cfg.forage_today(id,"spring",s._save_id,int(s.view().day)))
	if item=="": item=str(cfg.forage()[cfg.forage_point(id,"spring")].item)
	var before=s._quantity(item)
	run(s,"forage_gather",{"spot_id":id})
	check(s._quantity(item)==before+1,"spring forage on 日向坡 gives its seasonal item")
	reject(s,"forage_gather",{"spot_id":id},"picked once")
	check(s.view().stones.any(func(st): return str(st.area)!="farm"),"stones turn up on the new maps")

## 2026-11-09：翻石块、拨草丛、摇树、诱虫灯、落叶堆在正式世界的户外图按地图名找虫（以前只认旧地图编号，一只都翻不到）。
func test_found_on_formal_maps() -> void:
	# 2026-11-09 新虫表的出没地点直接写地图编号（物品表 config/items_v2.json），所以按编号找。
	check(InsectLife.found_place("cicada_forest")=="cicada_forest" and InsectLife.found_place("farm")=="farm","found methods use the map's own place")
	check(InsectLife.found_place("room_grocery")=="" and InsectLife.found_place("nowhere")=="","rooms and unknown maps have no wild insects")
	var seen={}
	for method in ["stone","bush","tree","honey","leaves"]:
		for day in range(1,113):
			var bug=InsectLife.found_species("formal_found_probe",method,"cicada_forest",day,"cicada_forest|probe|%d" % day)
			if bug!="": seen[method]=true; break
	check(seen.has("stone") and seen.has("bush") and seen.has("tree") and seen.has("honey"),"stones, grass, shaking and honey find insects in the forest: "+str(seen.keys()))
	var lamp_bug=""
	for day in range(29,57):
		lamp_bug=InsectLife.found_species("formal_found_probe","lamp","cicada_forest",day,"cicada_forest|lamp_1|0")
		if lamp_bug!="": break
	check(lamp_bug!="","summer lamps in the forest draw insects")
	check("cicada_forest" in Session.LAMP_AREAS and "cedar_forest" in Session.LEAF_PILE_AREAS,"lamps and leaf piles are back in the forests")
	check(World.trees("cicada_forest").size()>50 and World.trees("kyokyoku_trail").size()>=1,"formal maps list their choppable trees")
	# 2026-11-12 起野树 10 种按地方挑（千年杉林是杉和松），只查每棵都有表里的树种
	check(World.wood("cedar_forest").values().all(func(k): return Map.WILD_SPECIES.has(k)) and World.wood("cedar_forest").values().has("cedar") and World.wood("hinata_slope").size()==World.trees("hinata_slope").size(),"every grid tree is a wild tree with a species")
	var s=new_session()
	# 2026-11-15：虫表写了能翻落叶的图都有落叶堆（有野树的每张最多三堆在树旁，没有野树的按 LEAF_SPOTS 三堆）。
	var piles=Map.LEAF_SPOTS.size()
	for area in Session.LEAF_PILE_AREAS: piles+=mini(3,Session._open_tree_spots(area,Vector2(18,10)).size())
	check(s._leaf_piles_today(3).size()==piles and s._leaf_piles_today(3).has("shop_street|s0"),"leaf piles on every map the table lists: %d" % piles)
	check(not s._leaf_pile("shop_street|s1").is_empty() and str(s._leaf_pile("shop_street|s1").area)=="shop_street","a treeless map's pile is found by its id")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_spots()
	test_capture_off_farm()
	test_map_points()
	test_found_on_formal_maps()
	print("Clear farm capture spots: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
