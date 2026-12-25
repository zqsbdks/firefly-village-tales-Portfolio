extends "res://tests/clear_farm/test_clear_farm_insect_roster.gd"
## 装饰品（用户 2026-11-02，色块占位）：森田木工房买；从家门口进屋，在家里按格子摆放、收回；墙纸地板整屋替换；
## 室外装饰像设备一样摆在农场空地；家里不算足迹篇；读档后还在。

func test_decor() -> void:
	var s=new_session()
	ingredients(s,{},20000)
	until(s,540); goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	for id in ["decor_table","decor_rug","wall_bamboo","decor_fence"]: run(s,"decor_buy",{"item_id":id})
	check(s._quantity("decor_table")==1 and int(s.view().money)==20000-["decor_table","decor_rug","wall_bamboo","decor_fence"].reduce(func(a,id): return a+int(Config.DECOR[id].price),0),"decorations are bought at the workshop")
	reject(s,"decor_place",{"item_id":"decor_table","x":2,"y":3},"indoor decorations go inside the house")
	home(s)
	check(s.enter_home().ok and s._area=="home","the home menu leads inside")
	check(not "home" in s._footprints_missing(),"the house is not a map to explore")
	# 床、书架、储物箱、制作台是能挪的家具，新档照默认位置摆好；只有灶台和墙不能动（用户 2026-11-09）。
	check(s.view().decor.home.values().filter(func(i): return i in ["decor_bed","decor_shelf","decor_storage","decor_workbench"]).size()==4,"a new house comes with its bed, shelf, storage box and workbench")
	run(s,"decor_place",{"item_id":"decor_table","x":4,"y":5})
	reject(s,"decor_place",{"item_id":"decor_rug","x":19,"y":3},"not through the wall")
	reject(s,"decor_place",{"item_id":"decor_rug","x":16,"y":2},"not on the stove")
	reject(s,"decor_place",{"item_id":"decor_rug","x":9,"y":11},"the doorway stays clear")
	run(s,"decor_place",{"item_id":"decor_rug","x":3,"y":4})
	check(s.view().decor.home.get("3,4,r")=="decor_rug","a rug can lie under the table")
	run(s,"decor_style",{"item_id":"wall_bamboo"})
	check(s.view().decor.wall=="wall_bamboo" and s.view().decor.home.size()==6,"the room keeps its furniture and wallpaper")
	run(s,"decor_take",{"x":4,"y":5})
	check(s._quantity("decor_table")==1 and s.view().decor.home.size()==5,"furniture can be picked up again")
	run(s,"decor_take",{"x":1,"y":2})
	run(s,"decor_place",{"item_id":"decor_bed","x":10,"y":5})
	check(s.view().decor.home.get("10,5")=="decor_bed","the bed moves like any other furniture")
	var file=temp_root+"/decor.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded.view().decor==s.view().decor,"the room survives a reload")
	# 出门，室外装饰摆在农场空地。
	s.player_position=Vector2(160,214); check(s.travel("home_to_farm").ok and s._area=="farm","the door leads back to the farm")
	var tile=free_tile(s); var plot=Map.plot_id(tile)
	goto(s,"farm",Map.tile_center(tile))
	run(s,"machine_place",{"plot_id":plot,"item_id":"decor_fence"})
	run(s,"machine_take",{"plot_id":plot})
	check(s._quantity("decor_fence")==1,"outdoor decorations are placed and picked up like devices")
	home(s); reject(s,"craft",{"recipe_id":"decor_fence"},"decorations are bought, not crafted")

## 新家具装饰（2026-11-10，物品表 config/items_v2.json）：54 件家具、27 件装饰进物品总表；木工坊开局卖三套，别的按房屋、好感、换季、节日上架；
## 一部分装饰在别的店卖；新床能睡；挂件只能摆在贴着后墙的格子。
func test_style_furniture() -> void:
	var table: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://config/items_v2.json"))
	var items: Dictionary=table.items
	var style=items.keys().filter(func(k): return items[k].has("style"))
	check(style.size()==81 and style.filter(func(k): return str(k).begins_with("furn_")).size()==54,"54 new furniture and 27 decorations are in the item table")
	check(style.all(func(k): return Config.DECOR.has(k) and ResourceLoader.exists(str(Config.DECOR[k].art)) and FileAccess.file_exists("res://"+str(items[k].icon))),"every new piece has its map art and icon")
	check(table.shops.mira_grocery.offers.has("decor_d02") and table.shops.laotie_blacksmith.offers.has("decor_d13") and not table.shops.azhu_workshop.offers.has("furn_f01_01"),"some decorations sell in other shops; workshop pieces go through its shelf")
	var none=func(_n): return 0
	var fond=func(n): return 4 if n=="花井佳乃" else 0
	var cafe=str(Config.DECOR.furn_f07_01.unlock)
	check(not Session.decor_rule_open("house:2",1,none,"spring",{}) and Session.decor_rule_open("house:2",2,none,"spring",{}),"house upgrades open more sets")
	check(not Session.decor_rule_open(cafe,0,fond,"spring",{}) and Session.decor_rule_open(cafe,0,none,"spring",{},{"catalog_cafe":30}),"the cafe set opens once its catalog letter is read")
	var Letters=preload("res://runtime/game_letters.gd")
	var sent=func(stars): return Letters.delivered(10,{"stars":stars},{}).map(func(l): return str(l.id))
	check(not "catalog_cafe" in sent.call({}) and "catalog_cafe" in sent.call({"npc.hanai_shogo":4}) and "catalog_cafe" in sent.call({"npc.hanai_kano":4}),"either Hanai at four hearts sends the cafe catalog")
	check("catalog_iron" in sent.call({"npc.kurokawa_genzo":4}) and "catalog_retro" in sent.call({"npc.tachibana_yuma":4}) and not "catalog_retro" in sent.call({"npc.tachibana_yuma":3}),"the iron and retro catalogs come at four hearts too")
	check(Session.decor_rule_open("season:summer",0,none,"summer",{}) and not Session.decor_rule_open("season:summer",0,none,"spring",{}),"the seasonal catalog changes with the season")
	check(not Session.decor_rule_open("festival:spring",0,none,"spring",{}) and Session.decor_rule_open("festival:spring",0,none,"spring",{"festival.spring_circus":{}}),"festival pieces open after joining that season's festival")
	var s=new_session()
	ingredients(s,{},40000)
	until(s,540); goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	var shelf=s.decor_shelf()
	check(shelf.furn_f01_01 and shelf.furn_f03_04 and shelf.furn_f06_06 and not shelf.furn_f02_05 and not shelf.furn_f09_04 and not shelf.furn_f07_03 and not shelf.has("decor_d25"),"a new game's workshop sells three sets")
	reject(s,"decor_buy",{"item_id":"decor_d25"},"festival keepsakes are not sold")
	var snap=s._snapshot(); snap["festival_games"]={"festival.spring_stamp_rally:1":{"done":true},"festival.spring_circus:1":{"done":true},"festival.autumn_fishing:1":{"started":600}}
	var prizes=s._letters_delivered(snap,s._domains(snap),20).filter(func(l): return str(l.id).begins_with("festival_prize_"))
	check(prizes.size()==1 and prizes[0].id=="festival_prize_spring_y1" and int(prizes[0].day)==9 and prizes[0].attachments.has("decor_d25"),"the first spring festival game sends the spring keepsake the next day")
	reject(s,"decor_buy",{"item_id":"furn_f09_04"},"later sets are not on the shelf yet")
	reject(s,"decor_buy",{"item_id":"decor_d02"},"grocery decorations are not sold at the workshop")
	for id in ["furn_f01_04","furn_f03_06","decor_d18","furn_f03_03","furn_f03_01","furn_f03_01","furn_f03_01","furn_f03_02","decor_d01"]: run(s,"decor_buy",{"item_id":id})
	check(Config.is_bed("furn_f01_04") and not Config.is_bed("furn_f02_04"),"new beds count as beds, the bed bench does not")
	home(s)
	check(s.enter_home().ok,"inside")
	reject(s,"decor_place",{"item_id":"decor_d18","x":6,"y":6},"hanging pieces need the back wall")
	var hung=false
	for x in range(2,16):
		if s.command("decor_place",{"item_id":"decor_d18","x":x,"y":2}).get("ok",false):
			hung=true; break
	check(hung,"hanging pieces go on the back wall")
	run(s,"decor_place",{"item_id":"furn_f03_06","x":6,"y":6})
	check(s.view().decor.home.get("6,6,r")=="furn_f03_06","the rug takes its 3x2 footprint on its own layer")
	run(s,"decor_place",{"item_id":"furn_f01_04","x":8,"y":7})
	check(s.view().decor.home.get("8,7")=="furn_f01_04","furniture can stand on a rug")
	reject(s,"decor_place",{"item_id":"furn_f03_06","x":7,"y":7},"rugs do not overlap each other")
	# 落地家具挡路、不能堵死去床的路；小件摆在桌柜上；椅子、床、卡座能转方向（2026-11-10）。
	run(s,"decor_place",{"item_id":"furn_f03_03","x":1,"y":5})
	run(s,"decor_place",{"item_id":"furn_f03_01","x":3,"y":2})
	run(s,"decor_place",{"item_id":"furn_f03_01","x":3,"y":3})
	reject(s,"decor_place",{"item_id":"furn_f03_01","x":3,"y":4},"furniture cannot wall the bed in")
	check(s.command("decor_place",{"item_id":"furn_f03_01","x":3,"y":4}).get("error","")=="decor_blocks_path","the path check names the problem")
	reject(s,"decor_place",{"item_id":"furn_f03_02","x":12,"y":6,"dir":"left"},"tables do not turn")
	run(s,"decor_place",{"item_id":"furn_f03_02","x":12,"y":6})
	reject(s,"decor_place",{"item_id":"decor_d01","x":15,"y":6},"small pieces need a table")
	run(s,"decor_place",{"item_id":"decor_d01","x":13,"y":7})
	check(s.view().decor.home.get("13,7,t")=="decor_d01","small pieces sit on the table")
	reject(s,"decor_take",{"x":12,"y":6},"clear the table before moving it")
	run(s,"decor_take",{"x":13,"y":7})
	check(s._quantity("decor_d01")==1 and s.view().decor.home.has("12,6"),"the small piece comes off first")
	run(s,"decor_place",{"item_id":"decor_d01","x":12,"y":6})
	run(s,"decor_place",{"item_id":"furn_f03_01","x":15,"y":8,"dir":"left"})
	check(s.view().decor.home.get("15,8")=="furn_f03_01@left","chairs remember which way they face")
	check(Config.decor_size("furn_f07_05@left")==Vector2i(1,2) and Config.decor_art("furn_f07_05@left").ends_with("f07_05_left_map.png"),"a turned booth is one wide and uses its side art")
	var stand=s.player_position
	s.set_player_position(Vector2(13*16+8,6*16+8))
	check(s.player_position==stand,"furniture blocks the way")
	s.set_player_position(Vector2(11*16+8,9*16+8))
	check(s.player_position==Vector2(11*16+8,9*16+8),"the floor around it is still walkable")
	s.set_player_position(Vector2(7*16+8,6*16+8))
	check(s.player_position==Vector2(7*16+8,6*16+8),"rugs do not block")
	check(Session._decor_rekey({"6,6":"decor_rug","4,5":"decor_table"})=={"6,6,r":"decor_rug","4,5":"decor_table"},"old saves get layer keys for rugs")
	# 上一批的挂钟、挂画、吊灯改成挂墙（2026-11-10，wall_items.json）：只能挂后墙、不挡路；神龛、穿衣镜照旧落地；旧档摆在地上的读档挪到后墙。
	check(Config.decor_kind("furn_06_5")=="wall" and Config.decor_kind("furn_07_3")=="wall" and Config.decor_kind("decor_village_painting")=="wall" and Config.decor_kind("furn_04_1")=="block" and Config.decor_kind("furn_12_5")=="block","old clocks, paintings and hanging lamps hang on the wall; the shrine and the mirror stand")
	ingredients(s,{"furn_06_5":1},40000)
	reject(s,"decor_place",{"item_id":"furn_06_5","x":9,"y":8},"a wall clock does not stand on the floor")
	var clock=-1
	for x in range(8,16):
		if s.command("decor_place",{"item_id":"furn_06_5","x":x,"y":2}).get("ok",false):
			clock=x; break
	check(clock>=0 and s.view().decor.home.get("%d,2,w" % clock)=="furn_06_5","the wall clock hangs on the back wall")
	s.set_player_position(Vector2(clock*16+8,2*16+8))
	check(s.player_position==Vector2(clock*16+8,2*16+8),"hanging pieces do not block")
	var level=int(s._snapshot().get("production",{}).get("house",0))
	var moved=Session._decor_rehang(Session._decor_rekey({"9,8":"furn_12_4"}),level,"home")
	check(moved.left.is_empty() and moved.home.size()==1 and str(moved.home.keys()[0]).ends_with(",w") and moved.home.keys()[0]!="9,8,w","an old save's standing painting moves up onto the back wall")
	check(Session._decor_rehang({"%d,2,w" % clock:"furn_06_5"},level,"home").home=={"%d,2,w" % clock:"furn_06_5"},"a piece already on the wall stays put")
	var file=temp_root+"/style_decor.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded.view().decor==s.view().decor,"new furniture survives a reload")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_decor()
	test_style_furniture()
	print("Clear farm decor: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
