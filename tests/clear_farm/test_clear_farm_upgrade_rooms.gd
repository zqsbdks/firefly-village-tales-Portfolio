extends "res://tests/clear_farm/test_clear_farm_decor.gd"
## 升级与修复建筑的室内（2026-11-09，用户确认格局：art_work/upgrade_interiors_20261109/README.md）：
## 自己家各级格局（runtime/home_layout.gd）、升级时家具跟着挪、3 级二楼、旧档迁移；牧棚室内（扩建前后）。
const HomeLayout = preload("res://runtime/home_layout.gd")
const FURNITURE = ["decor_bed","decor_shelf","decor_storage","decor_workbench"]

func test_home_layouts() -> void:
	check(HomeLayout.size(0)==Vector2i(20,14) and HomeLayout.size(1)==Vector2i(30,14) and HomeLayout.size(2)==Vector2i(30,24) and HomeLayout.size(3)==Vector2i(30,24),"house sizes follow the confirmed plans")
	check(HomeLayout.size(2,"home_2f")==Vector2i.ZERO and HomeLayout.size(3,"home_2f")==Vector2i(28,14),"only the level-3 house has an upstairs")
	check(HomeLayout.door_rect(0)==Rect2(144,208,32,16) and HomeLayout.door_rect(2)==Rect2(144,368,32,16),"the front door stays in the middle of the south wall")
	check(not HomeLayout.stairs_rect(2).has_area() and HomeLayout.stairs_rect(3).has_area(),"stairs come with level 3")
	for level in 4:
		var stoves=HomeLayout.stoves(level)
		check(not stoves.is_empty() and stoves.all(func(st): return not HomeLayout.placeable(level,"home",st.rect) and not HomeLayout.walkable(level,"home",(Vector2(st.rect.position)+Vector2(0.5,0.5))*16)),"level %d: the stove is fixed and blocks" % level)
		var defaults=HomeLayout.defaults(level)
		check(defaults.values()==FURNITURE or defaults.values().all(func(i): return i in FURNITURE),"level %d has the four default pieces" % level)
		check(HomeLayout.walkable(level,"home",HomeLayout.arrive(level)) and HomeLayout.door_rect(level).has_point(HomeLayout.door_rect(level).get_center()),"level %d: you arrive on the floor" % level)
	check(HomeLayout.cell(1,"home",Vector2i(19,3))=="#" and HomeLayout.cell(1,"home",Vector2i(19,6))==",","the kitchen wall has a doorway")
	check(HomeLayout.cell(2,"home",Vector2i(5,11))=="," and HomeLayout.cell(2,"home",Vector2i(6,11))=="#","the back rooms open off the living room")

func test_home_upgrade() -> void:
	var s=new_session()
	ingredients(s,{"wood":950,"stone":450,"iron_ore":20,"gold_ore":20,"decor_plant":1},200000)
	check(s.view().decor.home.values().filter(func(i): return i in FURNITURE).size()==4,"new game: default furniture")
	until(s,480)
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	run(s,"upgrade_house")
	check(World.spec("home").size==[480,224],"level 1 adds the kitchen")
	home(s); check(s.enter_home().ok and s.player_position==HomeLayout.arrive(1),"enter the level-1 house")
	run(s,"decor_place",{"item_id":"decor_plant","x":27,"y":2})
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	wishes_done(s,"npc.morita_tetsuo",[1,3])
	run(s,"upgrade_house")
	var furniture: Dictionary=s.view().decor.home
	check(furniture.get("1,2")=="decor_bed" and not furniture.has("1,12") and furniture.get("6,12")=="decor_shelf","level 2 carries the bed into the new master bedroom and moves the rest of the front room ten tiles south")
	check(not furniture.has("27,12") and furniture.values().has("decor_plant"),"a plant standing where the oven goes is moved aside")
	check(furniture.keys().all(func(k): return HomeLayout.placeable(2,"home",Rect2i(int(k.get_slice(",",0)),int(k.get_slice(",",1)),int(Session.Config.DECOR[furniture[k]].size[0]),int(Session.Config.DECOR[furniture[k]].size[1])))),"every piece sits on free floor after the upgrade")
	home(s); check(s.enter_home().ok and s.player_position==HomeLayout.arrive(2) and World.walkable("home",s.player_position),"enter the level-2 house at the new front door")
	goto(s,"home",Vector2(5.5*16,6.5*16)); check(s.player_position==Vector2(5.5*16,6.5*16),"the master bedroom is walkable")
	reject(s,"decor_place",{"item_id":"decor_plant","x":22,"y":12},"the level-2 stove is fixed")
	goto(s,"home",HomeLayout.door_rect(2).get_center()+Vector2(0,-4))
	check(s.travel("home_up").get("error","")=="unknown_exit","no stairs before level 3")
	check(s.travel("home_to_farm").ok and s._area=="farm","the level-2 door leads out")
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	wishes_done(s,"npc.morita_tetsuo",[1,3,5,7])
	run(s,"upgrade_house")
	var upstairs: Dictionary=s.view().decor.get("home_2f",{})
	check(upstairs.get("17,2")=="furn_f09_02" and upstairs.get("17,3")=="furn_f09_01@up" and upstairs.get("19,2,w")=="furn_f09_06","level 3 comes with a desk, a chair and a wall lamp upstairs")
	home(s); s.enter_home()
	goto(s,"home",HomeLayout.stairs_rect(3).get_center())
	check(s.travel("home_up").ok and s._area=="home_2f" and World.walkable("home_2f",s.player_position),"the level-3 stairs lead upstairs")
	var plant_key: String=s.view().decor.home.keys().filter(func(k): return s.view().decor.home[k]=="decor_plant")[0]
	goto(s,"home",Vector2(int(plant_key.get_slice(",",0))*16+8,int(plant_key.get_slice(",",1))*16+8))
	run(s,"decor_take",{"x":int(plant_key.get_slice(",",0)),"y":int(plant_key.get_slice(",",1))})
	goto(s,"home_2f",Vector2(20.5*16,6.5*16))
	run(s,"decor_place",{"item_id":"decor_plant","x":20,"y":5})
	check(s.view().decor.get("home_2f",{}).get("20,5")=="decor_plant","upstairs keeps its own furniture")
	reject(s,"decor_place",{"item_id":"decor_bed","x":1,"y":9},"not on the stairs")
	goto(s,"home_2f",HomeLayout.stairs_rect(3,"home_2f").get_center())
	check(s.travel("home_down").ok and s._area=="home" and s.player_position==HomeLayout.stairs_arrive(3,"home"),"back down the stairs")
	var file=temp_root+"/house3_rooms.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded.view().decor==s.view().decor,"both floors survive a reload")

func test_home_migration() -> void:
	var s=new_session()
	var doc=JSON.parse_string(s.ledger.to_json())
	var game: Dictionary=doc.state.domains[s.NS]
	game.erase("home_layout"); game.production.house=2
	game.decor={"home":{"2,3":"decor_table","22,2":"decor_rug"}}
	game.area="home"; game.position=[100,100]
	var up: Dictionary=s._upgrade_clear_save(JSON.stringify(doc))
	check(up.get("ok",false),"old house upgrades")
	var after: Dictionary=JSON.parse_string(up.payload).state.domains[s.NS]
	check(int(after.get("home_layout",0))==1,"the house is marked as migrated")
	check(after.decor.home.get("2,13")=="decor_table","old furniture moves with the front rooms")
	check(not after.decor.home.has("22,12") and after.decor.home.values().has("decor_rug"),"furniture on the new stove is moved aside")
	check(FURNITURE.all(func(i): return after.decor.home.values().has(i)),"the four movable pieces are added at their default places")
	check(Vector2(after.position[0],after.position[1])==HomeLayout.arrive(2),"someone at home stands at the door")
	var again: Dictionary=s._upgrade_clear_save(up.payload)
	check(again.ok and JSON.parse_string(again.payload).state.domains[s.NS].decor==after.decor,"migrating twice changes nothing")

func test_barn_rooms() -> void:
	var s=new_session()
	ingredients(s,{"wood":100,"stone":80,"hay":4},20000)
	until(s,540); at_site(s,"suhe_ranch")
	run(s,"animal_buy",{"species":"chicken"})
	var rect=Map.pen_rect()
	goto(s,"farm",Vector2(rect.get_center().x,rect.end.y+24))
	var inside: Dictionary=s.enter_barn()
	check(inside.get("ok",false) and s._area=="barn" and World.walkable("barn",s.player_position),"the pen leads into the barn")
	run(s,"animal_grazing",{"enabled":false})
	run(s,"animal_feed",{"quantity":1})
	check(int(s.view().livestock.hay)==1 and not s.view().livestock.grazing,"hay and grazing are handled inside")
	var facts=World.TileMaps.facts("barn")
	check(range(1,9).all(func(n): return facts.points.has("栏位%d" % n)) and not facts.points.has("栏位9"),"eight stalls before the expansion")
	var out=facts.exits.filter(func(e): return e.kind=="出口")[0]
	goto(s,"barn",(Vector2(out.cells[0])+Vector2(0.5,0.5))*16)
	check(s.travel_tile(out.name).ok and s._area=="farm" and Map.near_pen(s.player_position),"the barn door leads back to the pen")
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	run(s,"expand_barn",identified(s,{},"barn_rooms_expand"))
	check(s.barn_room()=="barn_big","the expanded barn uses the long room")
	check(range(1,13).all(func(n): return World.TileMaps.facts("barn_big").points.has("栏位%d" % n)),"twelve stalls after the expansion")
	check(World.TileMaps.facts("barn_big").points["栏位1"]==facts.points["栏位1"] and World.TileMaps.facts("barn_big").points["进门"]==facts.points["进门"],"the door and the old stalls stay put")
	goto(s,"farm",Vector2(rect.get_center().x,rect.end.y+24))
	check(s.enter_barn().ok and s._area=="barn_big","enter the expanded barn")

## 灶台按互动键做料理、床按互动键睡觉（2026-11-09，不再走家门口菜单）；在床边睡的醒来还在床边。
func test_stove_and_bed() -> void:
	var s=new_session()
	after_first_harvest(s)
	## 2026-11-10 新物品表：照料理测试从 Config.DISHES 挑一道要平底锅、开局不会、不用鱼的菜，不写死旧菜名。
	var row=dish(func(r): return r[1]!=null and r[2]=="frying_pan" and not r[5] and not has_fish(r))
	check(not row.is_empty(),"a learnable frying-pan dish exists")
	var id=str(row[0])
	var stock={"recipe_"+id:1,"frying_pan":1,"wood":150}
	for ing in row[1]: stock[ing]=int(row[1][ing])
	ingredients(s,stock,200000)
	run(s,"learn_recipe",{"recipe_id":id})
	until(s,480)
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	run(s,"install_cookware",{"cookware_id":"frying_pan"})
	run(s,"upgrade_house")
	home(s); s.enter_home()
	goto(s,"home",Vector2(100,150))
	check(HomeLayout.stove_distance(1,"home",Vector2(100,150))==INF,"the middle of the room is away from the stove")
	reject(s,"cook",{"recipe_id":id},"cooking needs the stove")
	var stove: Rect2i=HomeLayout.stoves(1)[0].rect
	var by_stove=Vector2(stove.position.x*16+8,stove.end.y*16+8)
	goto(s,"home",by_stove)
	check(HomeLayout.stove_distance(1,"home",by_stove)<INF,"standing below the stove reaches it")
	run(s,"cook",{"recipe_id":id})
	check(s._quantity(id)==1,"cook at the stove")
	var day=int(s.view().day)
	goto(s,"home",Vector2(100,150))
	reject(s,"sleep",{"expected_day":day},"sleeping needs the bed")
	var bed_side=Vector2(40,88)
	goto(s,"home",bed_side)
	run(s,"sleep",{"expected_day":day})
	check(int(s.view().day)==day+1 and s._area=="home" and s.player_position==bed_side,"wake up by the bed")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(s.autosave_path).ok and loaded._area=="home" and loaded.player_position==bed_side,"the autosave remembers the bedroom")
	var bed_key: String=s.view().decor.home.keys().filter(func(k): return s.view().decor.home[k]=="decor_bed")[0]
	goto(s,"home",Vector2(int(bed_key.get_slice(",",0))*16+8,int(bed_key.get_slice(",",1))*16+8))
	run(s,"decor_take",{"x":int(bed_key.get_slice(",",0)),"y":int(bed_key.get_slice(",",1))})
	goto(s,"home",Vector2(200,180))
	run(s,"decor_place",{"item_id":"decor_bed","x":12,"y":7})
	goto(s,"home",Vector2(12*16+8,10*16+6))
	run(s,"sleep",{"expected_day":int(s.view().day)})
	check(s._area=="home","the bed sleeps wherever it is moved")

## 配偶房（2026-11-09，开发定·暂定）：结婚当天起，2 级起后屋的配偶房按配偶摆三件；原来摆着家具的那格不摆；玩家家具不能再摆上去。
func test_spouse_room() -> void:
	var cfg=HomeLayout.spouse_config()
	check(cfg.people.size()==18 and cfg.people.values().all(func(v): return v.size()==3),"every marriage candidate has three pieces")
	for level in [2,3]:
		check(cfg.slots.all(func(sl): return HomeLayout.placeable(level,"home",Rect2i(sl[0],sl[1],sl[2],sl[3])) and Rect2i(cfg.room[0],cfg.room[1],cfg.room[2],cfg.room[3]).encloses(Rect2i(sl[0],sl[1],sl[2],sl[3]))),"level %d: the pieces stand on the spouse room floor" % level)
	check(HomeLayout.spouse_pieces(1,"npc.kuno_saku").is_empty() and HomeLayout.spouse_pieces(2,"").is_empty(),"no spouse room before level 2 or before the wedding")
	var s=new_session()
	var snap={"social":{"npcs":{"npc.kuno_saku":{"relationship":"married","wedding_day":5}}},"farm":{"day":5},"production":{"house":2},"decor":{"home":HomeLayout.defaults(2)}}
	var pieces: Array=s._spouse_room(snap)
	check(pieces.size()==3 and pieces[0].name=="测量仪三脚架" and pieces[0].npc=="npc.kuno_saku","the wedding day brings 朔's things")
	snap.farm.day=4
	check(s._spouse_room(snap).is_empty(),"nothing before the wedding")
	snap.farm.day=6; snap.decor.home["12,2"]="decor_plant"
	check(s._spouse_room(snap).size()==2,"a piece of furniture already there keeps its place")
	# 真的升到 2 级；婚姻状态照好感校验造（求婚后第三天婚礼），睡到婚礼那天。
	ingredients(s,{"wood":950,"stone":450,"iron_ore":20,"gold_ore":20,"decor_plant":1},200000)
	until(s,480)
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	run(s,"upgrade_house")
	wishes_done(s,"npc.morita_tetsuo",[1,3])
	run(s,"upgrade_house")
	for i in 3:
		home(s); run(s,"sleep",{"expected_day":int(s.view().day)})
	var doc=JSON.parse_string(s.ledger.to_json())
	var game: Dictionary=doc.state.domains[s.NS]
	var proposal=int(s.view().day)-3
	game.social.npcs["npc.kuno_saku"].merge({"points":1400,"wishes":[1,3,5,7,9,11,13],"relationship":"married","proposal_day":proposal,"wedding_day":proposal+3},true)
	var ledger=s._ledger()
	var loaded_ok: bool=ledger.load_json(JSON.stringify(doc)).ok
	check(loaded_ok,"married level-2 fixture")
	if not loaded_ok: return
	s.ledger=ledger
	check(s.view().get("spouse_room",[]).size()==3,"the view lists the spouse room from the wedding day")
	goto(s,"home",Vector2(16*16+8,4*16+8))
	reject(s,"decor_place",{"item_id":"decor_plant","x":17,"y":2},"not on the spouse's things")
	run(s,"decor_place",{"item_id":"decor_plant","x":15,"y":5})

## 后屋最下一排不能摆家具（2026-11-11 主管定）：摆不进去；以前摆在那排的读档时就近挪开。
func test_hidden_row() -> void:
	var s=new_session()
	ingredients(s,{"wood":950,"stone":450,"iron_ore":20,"gold_ore":20,"decor_plant":1},200000)
	until(s,480)
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	run(s,"upgrade_house")
	wishes_done(s,"npc.morita_tetsuo",[1,3])
	run(s,"upgrade_house")
	home(s); s.enter_home()
	goto(s,"home",Vector2(3.5*16,8.5*16))
	check(s.command("decor_place",{"item_id":"decor_plant","x":3,"y":10}).get("error","")=="decor_behind_wall","the hidden row says why")
	run(s,"decor_place",{"item_id":"decor_plant","x":3,"y":9})
	# 旧档：那排摆着一盆花（读档校验照旧认），存一份再读
	patch_game(s,func(g): g.decor.home.erase("3,9"); g.decor.home["3,10"]="decor_plant")
	check(s.view().decor.home.get("3,10")=="decor_plant","an old save may have a plant in the hidden row")
	var file=temp_root+"/hidden_row.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok,"the old save loads")
	var home: Dictionary=loaded.view().decor.home
	var key: String=home.keys().filter(func(k): return home[k]=="decor_plant")[0] if home.values().has("decor_plant") else ""
	check(key!="" and key!="3,10" and not HomeLayout.hidden_spot(2,"home",Rect2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)),1,1)),"loading moves it out of the hidden row")
	check(home.size()==s.view().decor.home.size(),"nothing else is lost")

## 电视前不能堵死（2026-11-12 主管定，家园检查报告第 14 条）：电视下面够得着的那几格至少留一格走得到；
## 旧档里已经全挡住的，读档把挡路的收回背包。
func test_tv_front() -> void:
	var front: Array=HomeLayout.tv_cells(0)
	check(front==[Vector2i(13,2),Vector2i(14,2),Vector2i(15,2),Vector2i(13,3),Vector2i(14,3),Vector2i(15,3)],"the two rows under the television are where you can watch it from")
	check(HomeLayout.tv_cells(2).size()==6 and HomeLayout.tv_cells(2).has(Vector2i(14,12)) and HomeLayout.tv_cells(3)==HomeLayout.tv_cells(2),"from level 2 the television hangs in the living room")
	for c in front: check((Vector2(c)+Vector2(0.5,0.5)).distance_to(HomeLayout.tv_spot(0)/16.0)*16.0<=World.HOME_TV_REACH,"standing in the middle of %s reaches the television" % c)
	var plants=func(cells: Array) -> Array: return cells.map(func(c): return {"rect":Rect2i(c,Vector2i.ONE),"kind":"block","value":"decor_plant","key":"%d,%d" % [c.x,c.y]})
	check(HomeLayout.reachable(0,"home",plants.call(front.slice(0,5)),[]) and not HomeLayout.reachable(0,"home",plants.call(front),[]),"one free spot in front is enough; none is not")
	check(not HomeLayout.reachable(0,"home",plants.call([Vector2i(12,2),Vector2i(12,3),Vector2i(13,4),Vector2i(14,4),Vector2i(15,4)]),[]),"fencing the television in does not count as free")
	check(HomeLayout.reachable(3,HomeLayout.UPSTAIRS,[],[]),"upstairs has no television to keep clear")
	var s=new_session()
	ingredients(s,{"decor_plant":6},0)
	home(s); s.enter_home()
	goto(s,"home",Vector2(10.5*16,7.5*16))
	for i in 5: run(s,"decor_place",{"item_id":"decor_plant","x":front[i].x,"y":front[i].y})
	check(s.command("decor_place",{"item_id":"decor_plant","x":front[5].x,"y":front[5].y}).get("error","")=="decor_blocks_path","the last spot in front of the television stays free")
	# 旧档：六格全摆了花，存一份再读
	patch_game(s,func(g): g.decor.home["%d,%d" % [front[5].x,front[5].y]]="decor_plant")
	check(s.view().decor.home.values().count("decor_plant")==6,"an old save may have the television walled off")
	var file=temp_root+"/tv_front.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok,"the old save loads")
	var home: Dictionary=loaded.view().decor.home
	check(home.values().count("decor_plant")==5 and loaded._quantity("decor_plant")==2 and home.size()==s.view().decor.home.size()-1,"loading hands one plant back to the bag")
	check(front.any(func(c): return not home.has("%d,%d" % [c.x,c.y])),"and the television can be reached again")

## 储物箱能存东西、制作台旁能制作（2026-11-11 主管定）。
func test_storage_and_bench() -> void:
	var s=new_session()
	var ash=Session.Config.item_id_by_name("草木灰")
	ingredients(s,{"wood":20},1000)
	home(s); s.enter_home()
	var storage: String=s.view().decor.home.keys().filter(func(k): return s.view().decor.home[k]=="decor_storage")[0]
	var at=Vector2i(int(storage.get_slice(",",0)),int(storage.get_slice(",",1)))
	goto(s,"home",(Vector2(at)+Vector2(0.5,-0.5))*16)
	var wood=s._quantity("wood")
	run(s,"chest_put",{"plot_id":HomeLayout.STORAGE,"item_id":"wood","quality":0,"quantity":5})
	var box: Array=s.view().home_storage
	check(box.size()==1 and box[0].id=="wood" and int(box[0].quantity)==5 and s._quantity("wood")==wood-5,"the storage box keeps what you put in")
	reject(s,"decor_take",{"x":at.x,"y":at.y},"a storage box with things in it cannot be picked up")
	var file=temp_root+"/home_storage.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	var saved_ok: bool=s.save_game(file).ok and loaded.load_game(file).ok
	var flat=func(stacks: Array) -> Array: return stacks.map(func(t): return [str(t.id),int(t.quality),int(t.quantity)])
	check(saved_ok and flat.call(loaded.view().get("home_storage",[]))==flat.call(box),"the box survives a reload")
	goto(s,"home",Vector2(5.5,6.5)*16)
	check(s.command("chest_take",{"plot_id":HomeLayout.STORAGE,"item_id":"wood","quality":0,"quantity":5}).get("error","")=="storage_out_of_reach","you have to stand by the box")
	reject(s,"craft",{"recipe_id":ash},"no crafting in the middle of the room")
	var bench: String=s.view().decor.home.keys().filter(func(k): return s.view().decor.home[k]=="decor_workbench")[0]
	var b=Vector2i(int(bench.get_slice(",",0)),int(bench.get_slice(",",1)))
	goto(s,"home",(Vector2(b)+Vector2(0.5,-0.5))*16)
	run(s,"craft",{"recipe_id":ash})
	check(s._quantity(ash)>0,"the workbench crafts")
	goto(s,"home",(Vector2(at)+Vector2(0.5,-0.5))*16)
	run(s,"chest_take",{"plot_id":HomeLayout.STORAGE,"item_id":"wood","quality":0,"quantity":5})
	check(s.view().home_storage.is_empty(),"taken out again")
	run(s,"decor_take",{"x":at.x,"y":at.y})
	check(s._quantity("decor_storage")==1,"an empty box can be picked up")

## 顺手归堆（2026-11-16 用户要，主管定；规则 config/game_rules.json 的 CHEST_STACK）：同种同品质叠进箱子、品质不同不叠、
## 那格满了另开一格、箱子满了放不下的留背包、工具和手上举着的那一种不动、箱子里没有的不动。
func test_chest_stack() -> void:
	var GC = preload("res://runtime/game_config.gd")
	var cap_before = GC.CHEST_STACK.get("slot_max", 999)
	check(int(cap_before)==GC.chest_slot_max() and int(cap_before)>0,"the per-slot cap comes from the rule table")
	var s=new_session()
	ingredients(s,{"wood":5},1000)
	home(s); s.enter_home()
	var storage: String=s.view().decor.home.keys().filter(func(k): return s.view().decor.home[k]=="decor_storage")[0]
	var at=Vector2i(int(storage.get_slice(",",0)),int(storage.get_slice(",",1)))
	goto(s,"home",(Vector2(at)+Vector2(0.5,-0.5))*16)
	run(s,"chest_put",{"plot_id":HomeLayout.STORAGE,"item_id":"wood","quality":0,"quantity":5})
	# 背包：木材 30、芜菁普通 4 和银星 3、石头 6（箱子里没有）
	_bag_add(s,[["wood",30,0],["turnip",4,0],["turnip",3,1],["stone",6,0]])
	if not s.view().home_storage.any(func(t): return t.id=="turnip"):
		run(s,"chest_put",{"plot_id":HomeLayout.STORAGE,"item_id":"turnip","quality":0,"quantity":1})
	var tools_before=s.view().inventory.filter(func(i): return i.get("tool",false)).size()
	var stone=s._quantity("stone"); var silver=s._quantity_at("turnip",1)
	var done=run(s,"chest_stack",{"plot_id":HomeLayout.STORAGE,"keep_item":"","keep_quality":0})
	var box: Array=s.view().home_storage
	var count=func(id,q): return s.view().home_storage.filter(func(t): return t.id==id and int(t.quality)==q).reduce(func(a,t): return a+int(t.quantity),0)
	check(count.call("wood",0)==35 and s._quantity("wood")==0,"same kind stacks onto its slot")
	check(count.call("turnip",0)>=4 and s._quantity_at("turnip",0)==0,"every same-quality turnip goes in")
	check(s._quantity_at("turnip",1)==silver and count.call("turnip",1)==0,"a different quality is a different kind and stays")
	check(s._quantity("stone")==stone and count.call("stone",0)==0,"things the box doesn't have stay in the bag")
	check(s.view().inventory.filter(func(i): return i.get("tool",false)).size()==tools_before,"tools stay")
	check(int(done.result.chest_stack.kinds)==2,"two kinds were stacked: "+str(done.result.chest_stack))
	# 手上举着的那一种不动
	_bag_add(s,[["wood",7,0]])
	reject(s,"chest_stack",{"plot_id":HomeLayout.STORAGE,"keep_item":"wood","keep_quality":0},"only the held kind matches: nothing to stack")
	check(s._quantity("wood")==7,"the held kind is not stacked")
	# 那格满了另开一格：把每格上限临时调成 10
	GC.CHEST_STACK["slot_max"]=10
	_bag_add(s,[["wood",8,0]])
	var before_slots=s.view().home_storage.size()
	run(s,"chest_stack",{"plot_id":HomeLayout.STORAGE,"keep_item":"","keep_quality":0})
	box=s.view().home_storage
	# 背包里的 15 个木材（上面举着没放的 7 个 + 刚加的 8 个）：原来那格已经超过 10 放不进，另开两格 10、5
	check(box.size()==before_slots+2 and count.call("wood",0)==50 and int(box[box.size()-2].quantity)==10 and int(box[box.size()-1].quantity)==5,"a full slot opens a new one: "+str(box))
	# 箱子满了放不下的留在背包：用满格木材把箱子填到只剩一格
	var room=HomeLayout.STORAGE_SLOTS-box.size()
	var filler=[]
	for i in room+1: filler.append(["wood",10,0])
	_bag_add(s,filler)
	var space=(HomeLayout.STORAGE_SLOTS-box.size())*10
	for t in box:
		if t.id=="wood": space+=maxi(0,10-int(t.quantity))
	var expect_left=s._quantity("wood")-space
	run(s,"chest_stack",{"plot_id":HomeLayout.STORAGE,"keep_item":"","keep_quality":0})
	box=s.view().home_storage
	var left=s._quantity("wood")
	check(box.size()==HomeLayout.STORAGE_SLOTS and expect_left>0 and left==expect_left,"the box fills up and what doesn't fit stays in the bag (%d left, expected %d)" % [left,expect_left])
	reject(s,"chest_stack",{"plot_id":HomeLayout.STORAGE,"keep_item":"","keep_quality":0},"a full box takes nothing")
	check(s._quantity("wood")==left,"nothing moves once the box is full")
	# 存档读回来：同一种占好几格也读得进
	var file=temp_root+"/chest_stack.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded.view().home_storage.size()==HomeLayout.STORAGE_SLOTS,"several slots of one kind survive a reload")
	GC.CHEST_STACK["slot_max"]=cap_before


## 往背包里加东西（可以带品质）：直接改这一局的账本。
func _bag_add(s, rows: Array) -> void:
	var doc=JSON.parse_string(s.ledger.to_json())
	for r in rows:
		if int(r[1])>0: doc.state.slots.append({"id":r[0],"quantity":int(r[1]),"quality":int(r[2])})
	var ledger=s._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok,"bag fixture")
	s.ledger=ledger


## 摆家具的规则抽成 decor_place_error（2026-11-11，界面拿在手上的绿框红框也用它）：和命令的结果一样；
## 收起能只收某一层（撤销摆地毯用）；墙纸地板能换回默认（撤销换墙纸用）。
func test_place_rules() -> void:
	var s=new_session()
	ingredients(s,{"decor_plant":2,"decor_rug":1,"wall_white":1},1000)
	home(s); s.enter_home()
	goto(s,"home",Vector2(10.5,7.5)*16)
	var me=Vector2i(10,7)
	for spot in [[10,8,""],[10,7,"decor_on_player"],[10,1,"decor_out_of_room"],[1,2,"decor_occupied"],[HomeLayout.entry_cells(0)[0].x,HomeLayout.entry_cells(0)[0].y,"decor_blocks_path"]]:
		var why: String=Session.decor_place_error(0,"home",s.view().decor.home,"decor_plant",spot[0],spot[1],"down",me,[])
		check(why==spot[2],"plant at %d,%d: %s (got %s)" % [spot[0],spot[1],spot[2],why])
	check(Session.decor_place_error(0,"home",s.view().decor.home,"decor_plant",10,8,"left",me,[])=="decor_bad_dir","a plant does not turn")
	run(s,"decor_place",{"item_id":"decor_rug","x":9,"y":9})
	run(s,"decor_place",{"item_id":"decor_plant","x":9,"y":9})
	check(Session.decor_take_key(s.view().decor.home,Vector2i(9,9))=="9,9" and Session.decor_take_key(s.view().decor.home,Vector2i(9,9),"rug")=="9,9,r","the plant on top comes first, unless you ask for the rug")
	run(s,"decor_take",{"x":9,"y":9,"layer":"rug"})
	check(s.view().decor.home.get("9,9")=="decor_plant" and not s.view().decor.home.has("9,9,r") and s._quantity("decor_rug")==1,"taking just the rug leaves the plant")
	run(s,"decor_style",{"item_id":"wall_white"})
	reject(s,"decor_style",{"item_id":"","slot":"floor"},"no floor to change back")
	run(s,"decor_style",{"item_id":"","slot":"wall"})
	check(not s.view().decor.has("wall") and s._quantity("wall_white")==1,"the default wall comes back and the wallpaper returns to the bag")

func test_grandparents_altar() -> void:
	# 四个等级的起居室北墙正中都有爷爷奶奶的祭坛（固定件 F，挡路、不可摆家具、不可挪卖）
	for level in 4:
		var expected := Rect2i(9, 2 + (10 if level >= 2 else 0), 2, 1)
		var rect := HomeLayout.altar_rect(level, "home")
		check(rect == expected, "level %d: altar sits at %s (got %s)" % [level, expected, rect])
		check(not HomeLayout.placeable(level, "home", rect), "level %d: cannot place furniture on the altar" % level)
		check(not HomeLayout.walkable(level, "home", (Vector2(rect.position) + Vector2(0.5, 0.5)) * 16.0), "level %d: altar blocks movement" % level)
		check(HomeLayout.walkable(level, "home", (Vector2(rect.position) + Vector2(0.5, 1.5)) * 16.0), "level %d: front of altar stays walkable" % level)
	var parts := HomeLayout.altar_parts()
	check(ResourceLoader.exists(str(parts.get("base_art", ""))) and ResourceLoader.exists(str(parts.get("flame_art", ""))) and ResourceLoader.exists(str(parts.get("smoke_art", ""))), "altar base, flame and smoke textures exist")
	var vase_base := str(parts.get("vase_art", ""))
	for season in ["spring", "summer", "autumn", "winter"]:
		check(ResourceLoader.exists(vase_base if season == "spring" else vase_base.replace("/spring/", "/%s/" % season)), "altar seasonal vase exists for " + season)
	# 旧档兼容：模拟在祭坛位置 (9, 2) 摆了家具的旧档，读档迁移后家具挪到最近空位、不丢东西、不叠在祭坛上
	var s = new_session()
	var doc: Dictionary = JSON.parse_string(s.ledger.to_json())
	var game: Dictionary = doc.state.domains[s.NS]
	game.decor.home["9,2"] = "decor_table"
	game.area = "home"
	game.position = [9.5 * 16.0, 2.5 * 16.0]
	var settled: String = s._settle_relayout(JSON.stringify(doc))
	var after: Dictionary = JSON.parse_string(settled).state.domains[s.NS]
	var home_decor: Dictionary = after.decor.home
	check(not home_decor.has("9,2") and home_decor.values().has("decor_table"), "furniture on the altar spot is moved aside without losing it")
	for k in home_decor:
		var cell := Vector2i(int(str(k).get_slice(",", 0)), int(str(k).get_slice(",", 1)))
		var sz := Session.Config.decor_size(str(home_decor[k]))
		check(not HomeLayout.altar_rect(0, "home").intersects(Rect2i(cell, sz)), "no furniture overlaps the altar after migration: " + str(k))
	check(HomeLayout.walkable(0, "home", Vector2(after.position[0], after.position[1])), "player standing on the altar spot is moved to a walkable spot")
	check(Session.PRIOR_CLEAR_FINGERPRINTS.has("4205cde6710f8e6c95734ef4eca5447446d1c24fea5a2f71bb18b0539f33aeab"), "prior fingerprint is kept in compatibility table")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_place_rules()
	test_storage_and_bench()
	test_chest_stack()
	test_hidden_row()
	test_tv_front()
	test_home_layouts()
	test_home_upgrade()
	test_home_migration()
	test_grandparents_altar()
	test_barn_rooms()
	test_stove_and_bed()
	test_spouse_room()
	print("Clear farm upgrade rooms: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
