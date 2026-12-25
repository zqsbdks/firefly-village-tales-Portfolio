extends "res://tests/clear_farm/test_clear_farm_animal_tools.gd"
const Economy = preload("res://runtime/game_economy.gd")

func foraging(s) -> int:
	for skill in s.view().progression.skills:
		if skill.id=="foraging": return int(skill.xp)
	return -1

func forage_view(s, spot: String) -> Dictionary:
	for point in s.view().get("forage_points",[]):
		if point.id==spot: return point
	return {}

func test_spots() -> void:
	for spot in Map.FORAGE_SPOTS:
		check(World.walkable(Map.forage_area(spot),Map.forage_spot(spot)),"forage spot is walkable: "+spot)
	var points=Config.forage()
	# 2026-11-09 野生物产按地图和季节出（新表 forage）：每个点每季一样，都是这张图、这个季节能长的。
	check(points.size()>0,"seasonal forage points exist")
	for key in points:
		var spot=str(key).get_slice(".",0); var season=str(key).get_slice(".",1)
		var item=Config.Catalog.item(str(points[key].item))
		var row: Array=Map.NEW_FORAGE_SPOTS.get(spot,Map.FORAGE_SPOTS.get(spot,[""]))
		var area=str(row[4] if row.size()>4 else row[0])  # 测试旧世界挪到农场的点记着原来在哪张图
		check(item.get("cls","")=="forage" and season in item.forage.seasons and area in item.forage.areas,"point grows a forage of its map and season: "+str(key))
	for key in points:
		var id=str(points[key].item)
		check(Economy.item_metadata(id).get("category","")=="forage" and int(Config.commerce().items.get(id,{}).get("base_price",0))==int(Config.Catalog.item(id).price),"forage item and price from the table "+id)

func test_gather() -> void:
	var s=new_session()
	var spring_item=str(Config.forage()[Config.forage_point("forage_forest_1","spring")].item)
	var spring=s.view().get("forage_points",[])
	check(spring.size()==Map.FORAGE_SPOTS.size(),"every spot shows today")
	check(forage_view(s,"forage_forest_1").item==spring_item and forage_view(s,"forage_forest_1").available,"spring wild onion available")
	reject(s,"forage_gather",{"spot_id":"forage_forest_1"},"gather requires the spot's map")
	goto(s,Map.forage_area("forage_forest_1"),Map.forage_spot("forage_forest_1")+Vector2(60,0))
	reject(s,"forage_gather",{"spot_id":"forage_forest_1"},"gather requires reach")
	reject(s,"forage_gather",{"spot_id":"no_such_spot"},"unknown spot")
	goto(s,Map.forage_area("forage_forest_1"),Map.forage_spot("forage_forest_1")+Vector2(10,0))
	var xp=foraging(s);var stamina=int(s.view().stamina)
	var request=identified(s,{"spot_id":"forage_forest_1"},"forage_once")
	var done=run(s,"forage_gather",request)
	check(s._quantity(spring_item)==1 and foraging(s)==xp+5 and int(s.view().stamina)==stamina,"one wild onion, five foraging XP, no stamina")
	check(done.get("result",{}).get("items",[]).size()==1,"receipt lists the picked item")
	var before=s.ledger.to_json()
	check(s.command("forage_gather",request).get("replayed",false) and s.ledger.to_json()==before,"gather receipt replay is idempotent")
	check(not forage_view(s,"forage_forest_1").available,"picked spot is empty for the day")
	reject(s,"forage_gather",{"spot_id":"forage_forest_1"},"once per day")
	var save=temp_root+"/forage.json"
	check(s.save_game(save).ok,"save after forage")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok and not forage_view(loaded,"forage_forest_1").available and loaded._quantity(spring_item)==1,"claim survives save and load")
	home(s);run(s,"sleep")
	check(forage_view(s,"forage_forest_1").available,"spot regrows next morning")

func test_cooking_sources() -> void:
	# 2026-11-09 新料理：做法里的材料都是物品，有的要野生物产；什锦锅用砂锅。
	var recipes=Config.cooking_recipes()
	var uses_forage=false
	for id in recipes:
		for ing in recipes[id].cost.items:
			check(Config.items().has(ing),"recipe ingredient is an item: "+id+" "+ing)
			if Economy.item_metadata(ing).get("category","")=="forage": uses_forage=true
	check(uses_forage,"some dishes use wild forage")
	check(recipes.mixed_casserole.get("kitchen","")=="clay_pot","the hot pot is made in the clay pot")

## 2026-11-09：野生物产按地方分池、能生吃的回体力（新物品总表的名字没登记时用原来的季节野菜兜底）。
func test_wild_pools() -> void:
	var foods=Config.foods()
	for id in ["wild_onion","wild_berry","mushroom","winter_root","lingzhi"]:
		check(not Config.items().has(id) or (foods.has(id) and int(foods[id].stamina)>=5),"wild produce %s can be eaten for stamina" % id)
	check(not foods.has("pine_cone"),"pine cones are not food")
	for season in ["spring","summer","autumn","winter"]:
		for area in ["cicada_forest","shiomi_harbor","mirror_lake","bamboo_grove","hinata_slope"]:
			var item=Config.forage_item("probe_"+area,area,season)
			check(item=="" or Config.items().has(item),"forage pool resolves to a registered item: %s %s %s" % [area,season,item])
	var table=Config.forage()
	check(table.size()>=Map.NEW_FORAGE_SPOTS.size(),"every new spot still grows something")
	var s=new_session()
	check(s.view().foods.any(func(f): return str(f.id)=="mushroom"),"the view lists wild produce as food")

func _initialize() -> void:
	# 2026-11-03 地图上已去掉可破坏、可拾取的点；这里临时放回删除前的点位，继续检验这些系统的规则。
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_spots();test_gather();test_cooking_sources();test_wild_pools()
	print("Clear farm forage: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
