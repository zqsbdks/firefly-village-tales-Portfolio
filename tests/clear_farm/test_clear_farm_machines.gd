extends "res://tests/clear_farm/test_clear_farm_wind.gd"
## 2026-11-09 机器换成新物品表（Config.MACHINES：总表 20 台机器，加饲养箱、融合台、养蛊瓮）：主料加配料、各样自己的天数；
## 开局就会做的是晒架、堆肥箱、木箱、草木灰这些，别的到技能等级才会（没到等级拒绝）。

func free_tile(s) -> Vector2i:
	var cleared=s._cleared(s._snapshot())
	for y in range(15,40):
		for x in range(50,75):
			var tile=Vector2i(x,y)
			if Map.walkable(Map.tile_center(tile),cleared) and not Map.reserved(tile) and not s._snapshot().farm.plots.has(Map.plot_id(tile)) and not s._snapshot().get("machines",{}).has(Map.plot_id(tile)) and Map.obstacle_at(tile,cleared).is_empty(): return tile
	return Vector2i(-1,-1)

func item(name: String) -> String: return Config.item_id_by_name(name)

func test_machines() -> void:
	var defs=Config.machines()
	check(defs.has("drying_rack") and defs.has("compost_bin") and defs.fusion_table.inputs.is_empty() and defs.chest.storage==24 and defs.sprinkler.range.size()==4 and defs.advanced_sprinkler.range.size()==8 and defs[item("旋转洒水器")].range.size()==24,"new machines, three sprinklers, chests")
	check(defs.fish_smoker.inputs.size()==60 and defs.fish_smoker.inputs.fish[0]=="smoked_fish","the smoker takes all sixty fish")
	for id in defs:
		check(Config.items().has(id) and (Config.production().recipes.has(id) or defs[id].get("decor",false)),"device item and home recipe: "+id)
		for input in defs[id].get("inputs",{}):
			var made=defs[id].inputs[input]
			check(Config.items().has(input) and (Config.items().has(made[0]) or made[0] in ["revived_insect","hatched_insect"]),"registered input and product for "+id+": "+input)
			if made.size()>2:
				for extra in made[2]: check(Config.items().has(extra),"registered extra ingredient for "+id+": "+extra)
	var s=new_session()
	# 2026-11-12 开局与玩法解锁：晒架改成采集 1 级才会，开局做不了；这里直接给一个接着测加工。
	ingredients(s,{"bamboo_pole":10,"wood":10,"rope":2,"mushroom":2,"turnip":1,item("梅子"):1,"fish":1,"drying_rack":1},1000)
	home(s)
	reject(s,"craft",{"recipe_id":"drying_rack"},"the drying rack waits for foraging level 1")
	check(Config.craft_learn("drying_rack")=="skill:foraging:1","drying rack is learned at foraging level 1")
	reject(s,"craft",{"recipe_id":"jam_jar"},"the jam pot waits for farming level 3")
	var tile=free_tile(s); var plot=Map.plot_id(tile)
	check(tile.x>=0,"found an empty farm tile")
	goto(s,"farm",Map.tile_center(tile))
	reject(s,"machine_load",{"plot_id":plot,"item_id":"mushroom"},"nothing placed yet")
	reject(s,"machine_place",{"plot_id":plot,"item_id":"wood"},"only devices can be placed")
	run(s,"machine_place",{"plot_id":plot,"item_id":"drying_rack"})
	check(s._quantity("drying_rack")==0 and s.view().machines.size()==1,"device placed on the farm")
	reject(s,"machine_place",{"plot_id":plot,"item_id":"drying_rack"},"one device per tile")
	reject(s,"till",{"plot_id":plot},"cannot till under a device")
	reject(s,"machine_load",{"plot_id":plot,"item_id":"turnip"},"the rack refuses turnips")
	reject(s,"machine_load",{"plot_id":plot,"item_id":item("梅子")},"pickled plums need salt too")
	run(s,"machine_load",{"plot_id":plot,"item_id":"mushroom"})
	check(s._quantity("mushroom")==1 and s.view().machines[0].busy and not s.view().machines[0].ready,"a mushroom goes onto the rack")
	reject(s,"machine_load",{"plot_id":plot,"item_id":"mushroom"},"busy device takes no more")
	reject(s,"machine_collect",{"plot_id":plot},"not ready on the same day")
	reject(s,"machine_take",{"plot_id":plot},"busy device cannot be picked up")
	home(s);run(s,"sleep")
	goto(s,"farm",Map.tile_center(tile))
	reject(s,"machine_collect",{"plot_id":plot},"dried mushrooms take two days")
	home(s);run(s,"sleep")
	goto(s,"farm",Map.tile_center(tile))
	check(s.view().machines[0].ready,"dried after two nights")
	run(s,"machine_collect",{"plot_id":plot})
	check(s._quantity(item("干香菇"))==1 and not s.view().machines[0].busy,"collect dried shiitake")
	var save=temp_root+"/machines.json"
	run(s,"machine_load",{"plot_id":plot,"item_id":"fish"})
	check(s.save_game(save).ok,"save a busy device")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok and loaded.view().machines[0].busy,"busy device survives load")
	var bad=JSON.parse_string(s.ledger.to_json()).state.domains.game
	bad.machines[plot].job.quantity=5
	check(not s._valid_machines(bad.machines,bad,int(s.view().day)),"tampered job quantity rejected")
	# 配料一起扣：梅子加盐，三天出梅干。
	var plum=new_session()
	ingredients(plum,{"drying_rack":1,item("梅子"):1,item("盐"):2},0)
	var at=free_tile(plum); goto(plum,"farm",Map.tile_center(at))
	run(plum,"machine_place",{"plot_id":Map.plot_id(at),"item_id":"drying_rack"})
	run(plum,"machine_load",{"plot_id":Map.plot_id(at),"item_id":item("梅子")})
	check(plum._quantity(item("梅子"))==0 and plum._quantity(item("盐"))==1,"the plum and one salt go in together")
	for night in 3:
		home(plum);run(plum,"sleep")
	goto(plum,"farm",Map.tile_center(at))
	run(plum,"machine_collect",{"plot_id":Map.plot_id(at)})
	check(plum._quantity(item("梅干"))==1,"pickled plums after three days")
	run(plum,"machine_take",{"plot_id":Map.plot_id(at)})
	check(plum._quantity("drying_rack")==1 and plum.view().machines.is_empty(),"empty device can be picked up again")

func sprinkler_pair(s) -> Array:
	var cleared=s._cleared(s._snapshot())
	for y in range(10,60):
		for x in range(5,75):
			var tile=Vector2i(x,y); var crop=tile+Vector2i(1,0)
			if Map.walkable(Map.tile_center(tile),cleared) and not Map.reserved(tile) and Map.obstacle_at(tile,cleared).is_empty() and Map.cultivable(tile,cleared) and Map.cultivable(crop,cleared) and not Map.reserved(crop): return [tile,crop]
	return []

func test_sprinkler() -> void:
	var s=new_session()
	ingredients(s,{"bamboo_pole":10,"copper_ingot":1,"sprinkler":1,"turnip_seed":1},0)
	home(s)
	reject(s,"craft",{"recipe_id":"sprinkler"},"the bamboo sprinkler waits for farming level 2")
	var pair=sprinkler_pair(s)
	check(not pair.is_empty(),"found a sprinkler spot beside farmland")
	var crop=at(s,pair[1])
	run(s,"till",{"plot_id":crop});run(s,"sow",{"plot_id":crop,"crop_id":"turnip"})
	at(s,pair[0])
	run(s,"machine_place",{"plot_id":Map.plot_id(pair[0]),"item_id":"sprinkler"})
	reject(s,"machine_load",{"plot_id":Map.plot_id(pair[0]),"item_id":"turnip_seed"},"a sprinkler takes no input")
	var view=plot(s,crop)
	check(s.view().weather in ["rain","storm","snow"] or view.watering_coverage.source=="sprinkler","sprinkler covers the plot beside it")
	var growth=int(view.growth)
	home(s);run(s,"sleep")
	check(int(plot(s,crop).growth)==growth+1,"sprinkled crop grows overnight without manual watering")

func test_crafting() -> void:
	var s=new_session()
	ingredients(s,{item("糖"):2,"wood":3,"egg":1,"fiber":5},0)
	home(s)
	# 2026-11-12 开局与玩法解锁：开局只会木箱、竹篾、草木灰、石板路、碎石路、竹篱笆、竹篱笆门，其余挂生活技能 1 级。
	reject(s,"craft",{"recipe_id":"insect_honey"},"brown sugar water waits for catching level 1")
	for name in ["木箱","竹篾","草木灰","石板路","碎石路","竹篱笆","竹篱笆门"]: check(Config.craft_learn(item(name))=="start","known from the start: "+name)
	var later={"晒架":"skill:foraging:1","堆肥箱":"skill:farming:1","稻草人":"skill:farming:1","竹架":"skill:farming:1","木栅栏":"skill:foraging:1","木栅栏门":"skill:foraging:1","诱虫灯":"skill:insects:1","陷阱杯":"skill:insects:1","黑糖水":"skill:insects:1","蚊香":"skill:insects:1"}
	for name in later: check(Config.craft_learn(item(name))==later[name],"learned at level 1: "+name)
	run(s,"craft",{"recipe_id":item("草木灰")})
	check(s._quantity(item("草木灰"))==5 and s._quantity("wood")==0,"three wood make five wood ash")
	reject(s,"craft",{"recipe_id":"fertilizer_advanced"},"chicken manure waits for farming level 1")
	reject(s,"craft",{"recipe_id":"insect_jelly"},"insect jelly waits for catching level 5")
	for id in Config.STAT_JELLIES: check(Config.insect_foods().get(id,{}).get("training",{}).has(Config.STAT_JELLIES[id]),"stat food trains its stat: "+id)

func test_chest() -> void:
	var s=new_session()
	ingredients(s,{"wood":51,"turnip":5},0)
	home(s);run(s,"craft",{"recipe_id":"chest"})
	check(s._quantity("chest")==1 and s._quantity("wood")==1,"a wooden chest costs wood 50")
	var tile=free_tile(s); var plot=Map.plot_id(tile)
	goto(s,"farm",Map.tile_center(tile))
	run(s,"machine_place",{"plot_id":plot,"item_id":"chest"})
	run(s,"chest_put",{"plot_id":plot,"item_id":"turnip","quality":0,"quantity":3})
	check(s._quantity("turnip")==2 and s.view().machines[0].contents.size()==1 and s.view().machines[0].contents[0].id=="turnip" and int(s.view().machines[0].contents[0].quantity)==3,"three turnips stored")
	reject(s,"chest_put",{"plot_id":plot,"item_id":"hoe","quality":0,"quantity":1},"tools stay in the backpack")
	reject(s,"chest_put",{"plot_id":plot,"item_id":"wood","quality":2,"quantity":1},"needs that quality in the backpack")
	reject(s,"machine_take",{"plot_id":plot},"a chest with items cannot be picked up")
	reject(s,"machine_load",{"plot_id":plot,"item_id":"turnip"},"a chest is not a processing device")
	var save=temp_root+"/chest.json"
	check(s.save_game(save).ok,"save chest contents")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(save).ok and loaded.view().machines[0].contents.size()==1,"chest contents survive load")
	run(s,"chest_take",{"plot_id":plot,"item_id":"turnip","quality":0,"quantity":99})
	check(s._quantity("turnip")==5 and s.view().machines[0].contents.is_empty(),"taking returns only what was stored")
	reject(s,"chest_take",{"plot_id":plot,"item_id":"turnip","quality":0,"quantity":1},"empty chest gives nothing")
	run(s,"machine_take",{"plot_id":plot})
	check(s._quantity("chest")==1,"empty chest can be picked up")
	check(Config.chest_slots(item("铁皮箱"))==36 and Config.chest_slots(item("桐木衣箱"))==48 and Config.chest_slots("turnip")==0,"bigger chests hold more")

func test_more_machines() -> void:
	var s=new_session()
	ingredients(s,{"furnace":1,"compost_bin":1,item("陶窑"):1,"copper_ore":5,"coal":1,"fiber":10,"clay":5},0)
	var plan=[["furnace","copper_ore","copper_ingot",1],["compost_bin","fiber","fertilizer_normal",5],[item("陶窑"),"clay",item("陶碗"),1]]
	var tiles=[]
	for row in plan:
		var tile=free_tile(s); tiles.append(tile)
		goto(s,"farm",Map.tile_center(tile))
		run(s,"machine_place",{"plot_id":Map.plot_id(tile),"item_id":row[0]})
		run(s,"machine_load",{"plot_id":Map.plot_id(tile),"item_id":row[1]})
	check(s._quantity("copper_ore")==0 and s._quantity("coal")==0 and s._quantity("fiber")==0 and s._quantity("clay")==0,"five ore and a coal, ten fiber, five clay go in")
	for night in 3:
		home(s);run(s,"sleep")
	for i in plan.size():
		goto(s,"farm",Map.tile_center(tiles[i]))
		run(s,"machine_collect",{"plot_id":Map.plot_id(tiles[i])})
		check(s._quantity(plan[i][2])==plan[i][3],"%s turns %s into %s" % plan[i].slice(0,3))
	for offer in [["laotie_blacksmith","coal"],["azhu_workshop","plank"],["azhu_workshop","rope"],["azhu_workshop","wood"]]:
		check(Economy.offers().any(func(o):return o.get("shop","")==offer[0] and o.get("item","")==offer[1]),"material on sale: "+offer[1])

## 加工品保留原料品质（主管 2026-11-11 定）：金星芜菁腌出来是金星腌菜；不指定品质时放够数的最低一档；
## 成品是材料的（羊毛织成棉布）照旧普通；带品质的加工记录存读档照样认。
func test_machine_quality() -> void:
	var s=new_session()
	fixture_resources(s,0,[{"id":"pickle_jar","quantity":2,"quality":0},{"id":"loom","quantity":1,"quality":0},{"id":"turnip","quantity":1,"quality":2},
		{"id":"turnip","quantity":1,"quality":1},{"id":item("盐"),"quantity":2,"quality":0},{"id":"wool","quantity":1,"quality":2}])
	var tiles=[]
	for row in [["pickle_jar","turnip",2],["pickle_jar","turnip",-1],["loom","wool",2]]:
		var tile=free_tile(s); tiles.append(tile)
		goto(s,"farm",Map.tile_center(tile))
		run(s,"machine_place",{"plot_id":Map.plot_id(tile),"item_id":row[0]})
		var args={"plot_id":Map.plot_id(tile),"item_id":row[1]}
		if row[2]>=0: args["quality"]=row[2]
		if row[1]=="turnip" and row[2]<0: reject(s,"machine_load",{"plot_id":Map.plot_id(tile),"item_id":"turnip","quality":3},"no purple turnip to load")
		run(s,"machine_load",args)
	var jobs: Dictionary=s._snapshot().machines
	check(int(jobs[Map.plot_id(tiles[0])].job.get("quality",0))==2 and int(jobs[Map.plot_id(tiles[1])].job.get("quality",0))==1 and not jobs[Map.plot_id(tiles[2])].job.has("quality"),"gold turnip and the leftover silver one keep their stars; cloth does not")
	var path=temp_root+"/machine_quality.json"
	check(s.save_game(path).get("ok",false) and new_session().load_game(path).get("ok",false),"graded machine jobs save and load")
	for night in 3:
		home(s);run(s,"sleep")
	for tile in tiles:
		goto(s,"farm",Map.tile_center(tile))
		run(s,"machine_collect",{"plot_id":Map.plot_id(tile)})
	check(s._quantity_at("pickles__turnip",2)==1 and s._quantity_at("pickles__turnip",1)==1 and s._quantity("pickles")==2,"gold and silver pickled turnips come out")
	check(s._quantity(item("棉布"))==1 and s._quantity_at(item("棉布"),0)==1,"cloth from gold wool is plain")

## 农用设备的作用（主管 2026-11-11 定）：苗床箱旁边播种先长一天；雨水桶旁边能补水；稻草人周围多收、竹架让攀爬作物品质好；
## 防霜罩罩着紧挨着的 8 格（换季规则在核心测试 test_farming_domain 里查）。
func test_equipment() -> void:
	var s=new_session()
	var seedbed=item("苗床箱"); var barrel=item("雨水桶"); var cover=item("防霜罩"); var trellis=item("竹架")
	ingredients(s,{seedbed:1,barrel:1,cover:1,trellis:1,"decor_scarecrow":1,"turnip_seed":2,"tomato_seed":1},0)
	var pair=sprinkler_pair(s)
	var crop=at(s,pair[1])
	at(s,pair[0]); run(s,"machine_place",{"plot_id":Map.plot_id(pair[0]),"item_id":seedbed})
	at(s,pair[1]); run(s,"till",{"plot_id":crop}); run(s,"sow",{"plot_id":crop,"crop_id":"turnip"})
	check(int(plot(s,crop).growth)==1,"a seed sown beside the seedbed box starts a day ahead")
	var fx=Config.EQUIPMENT_EFFECTS
	# 火把、篝火（2026-11-16 家具开关）是照明摆设，只能点能熄，没有农用作用
	var lights=preload("res://runtime/furniture_switch.gd")
	check(fx.size()==6 and Config.FARM_EQUIPMENT.all(func(id): return fx.has(id) or lights.saved(id)),"every farm device has an effect (lights only light)")
	# 雨水桶：离水远的地方，对着桶补水。
	var spot=free_tile(s)
	goto(s,"farm",Map.tile_center(spot)); run(s,"machine_place",{"plot_id":Map.plot_id(spot),"item_id":barrel})
	var doc=JSON.parse_string(s.ledger.to_json())
	for slot in doc.state.slots:
		if slot.id=="water": slot.quantity=1
	var candidate=s._ledger(); check(candidate.load_json(JSON.stringify(doc)).get("ok",false),"nearly empty can"); s.ledger=candidate
	check(not Map.near_water(Map.tile_center(spot)+Vector2(0,16)),"the barrel spot is away from the pond")
	goto(s,"farm",Map.tile_center(spot)+Vector2(0,16)); run(s,"refill",{})
	check(s._quantity("water")==int(s.view().get("water_capacity",20)),"the rain barrel fills the can")
	goto(s,"farm",Map.tile_center(spot)+Vector2(0,160)); reject(s,"refill",{},"too far from the barrel")
	# 稻草人、竹架：收获时的加成。
	var snap=s._snapshot()
	snap.machines={Map.plot_id(Vector2i(30,30)):{"device":"decor_scarecrow","job":{}},Map.plot_id(Vector2i(50,30)):{"device":trellis,"job":{}}}
	check(is_equal_approx(float(s._equipment_aid(snap,Map.plot_id(Vector2i(34,33)),"turnip").bonus),0.10) and is_equal_approx(float(s._equipment_aid(snap,Map.plot_id(Vector2i(37,30)),"turnip").bonus),0.0),"the scarecrow covers six tiles around it")
	check(is_equal_approx(float(s._equipment_aid(snap,Map.plot_id(Vector2i(51,31)),"tomato").silver),0.10) and is_equal_approx(float(s._equipment_aid(snap,Map.plot_id(Vector2i(51,31)),"turnip").silver),0.0),"the trellis helps climbing tomatoes, not turnips")
	# 防霜罩：紧挨着的有作物的地。
	snap.machines={Map.plot_id(pair[0]):{"device":cover,"job":{}}}
	check(s._sheltered(snap)==[crop],"the frost cover shelters the crop beside it")

## 总表里做这种成品、带定价公式的那条机器配方的 {mul, add}。
func made_rule(base: String) -> Dictionary:
	var C=preload("res://runtime/item_catalog.gd")
	for key in C.doc().machines:
		for row in C.doc().machines[key]:
			if C.rid(str(row.out))==base and row.has("price"): return row.price
	return {}

## 加工成品按主料定价（数值会话定规则、主管 2026-11-11 交农牧实现，docs/systems/加工成品按原料定价.md）：
## 写类别的六条配方（腌菜、果酒、果酱、刨冰、熏鱼、鱼干）每种主料出一件自己的成品，价 = 主料价 × mul ＋ add 取整到 5G，
## 4 星以上的鱼熏、晒不加价；主料不同不叠放；要“腌菜”的地方任何主料的都算；旧档里正在做的原成品照旧。
## 数字都从总表读，数值会话改了公式里的数这里不用跟着改。
func test_made_pricing() -> void:
	var C=preload("res://runtime/item_catalog.gd")
	var items: Dictionary=C.items()
	var jar=made_rule("pickles")
	var made="pickles"+C.MADE_SEP+"turnip"
	check(not jar.is_empty() and items.has(made) and str(items[made].name)=="%s（%s）" % [str(items.pickles.name),str(items.turnip.name)],"pickled turnip carries its ingredient in the name")
	check(int(items[made].price)==int(round((int(items.turnip.price)*float(jar.mul)+float(jar.add))/5.0))*5,"priced from the turnip by the recipe formula (%d)" % int(items.get(made,{}).get("price",0)))
	check(str(items[made].category)==str(items.pickles.category) and C.product_of(made)=="pickles" and C.content_id(made)==C.content_id("pickles") and C.product_of("turnip")=="turnip","same class and art as plain pickles")
	var cheaper=[]; var families=0
	for base in ["pickles","berry_jam","smoked_fish","shaved_ice",item("果酒"),item("鱼干")]:
		var family: Array=C.made_family(base)
		if family.size()>20 and family[0]==base: families+=1
		for id in family.slice(1):
			if int(items[id].price)<int(items[str(items[id].made_of)].price): cheaper.append(str(items[id].name))
	check(families==6 and cheaper.is_empty(),"six product families, none worth less than its ingredient "+str(cheaper.slice(0,5)))
	var smoke=made_rule("smoked_fish"); var prized=""; var common=""
	for id in C.of_cls(["fish"]):
		if int(items[id].fish.stars)>=4 and prized=="": prized=id
		if int(items[id].fish.stars)<=2 and common=="": common=id
	check(int(items["smoked_fish"+C.MADE_SEP+prized].price)==int(items[prized].price) and int(items[item("鱼干")+C.MADE_SEP+prized].price)==int(items[prized].price),"smoking or drying a four-star fish adds nothing")
	check(int(items["smoked_fish"+C.MADE_SEP+common].price)==int(round(int(items[common].price)*float(smoke.mul)/5.0+float(smoke.add)/5.0))*5 and int(items["smoked_fish"+C.MADE_SEP+common].price)!=int(items["smoked_fish"+C.MADE_SEP+prized].price),"a common smoked fish follows the formula")
	check(Config.foods().has("shaved_ice"+C.MADE_SEP+"strawberry") and Config.machines().pickle_jar.inputs.turnip[0]=="pickles","flavoured shaved ice is still food; the machine table keeps the plain product")
	# 机器里：芜菁、土豆各腌一桶，出两样不叠放的腌菜。
	var s=new_session()
	fixture_resources(s,0,[{"id":"pickle_jar","quantity":3,"quality":0},{"id":"turnip","quantity":2,"quality":0},{"id":"potato","quantity":1,"quality":0},{"id":item("盐"),"quantity":3,"quality":0}])
	var tiles=[]
	for input in ["turnip","potato","turnip"]:
		var tile=free_tile(s); tiles.append(tile)
		goto(s,"farm",Map.tile_center(tile))
		run(s,"machine_place",{"plot_id":Map.plot_id(tile),"item_id":"pickle_jar"})
		run(s,"machine_load",{"plot_id":Map.plot_id(tile),"item_id":input})
	check(str(s._snapshot().machines[Map.plot_id(tiles[0])].job.output)==made,"the jar remembers it is pickling turnip")
	# 旧档：正在做的原成品（没有主料记录）照旧认、照固定价。
	var path=temp_root+"/made_old_job.json"
	check(s.save_game(path).get("ok",false),"save jars at work")
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(path))
	var root=JSON.parse_string(envelope.payload)
	root.state.domains.game.machines[Map.plot_id(tiles[2])].job.output="pickles"
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	write_text(path,JSON.stringify(envelope))
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(path).get("ok",false) and str(loaded._snapshot().machines[Map.plot_id(tiles[2])].job.output)=="pickles","an old job making plain pickles still loads")
	loaded.autosave_path=temp_root+"/made_old_job_auto.json"
	for night in 3:
		home(loaded);run(loaded,"sleep")
	for tile in tiles:
		goto(loaded,"farm",Map.tile_center(tile))
		run(loaded,"machine_collect",{"plot_id":Map.plot_id(tile)})
	var potato_made="pickles"+C.MADE_SEP+"potato"
	check(loaded._quantity_at(made,0)==1 and loaded._quantity_at(potato_made,0)==1 and loaded._quantity_at("pickles",0)==1 and loaded._quantity("pickles")==3,"three kinds of pickles, counted together when asked for pickles")
	# 要“腌菜”时先交便宜的；指定了品质的（玩家自己挑的那堆）不动。
	var slots: Array=loaded.ledger.resource_snapshot().slots
	var asked=loaded._family_costs({"items":[{"id":"pickles","quantity":2,"quality_policy":"lowest_first"},{"id":"turnip","quantity":1,"quality_policy":"lowest_first"}]},slots)
	var order=[made,potato_made,"pickles"]
	order.sort_custom(func(a,b): return int(items[a].price)<int(items[b].price) or (int(items[a].price)==int(items[b].price) and a<b))
	check(asked.items.size()==3 and str(asked.items[0].id)==order[0] and str(asked.items[1].id)==order[1] and int(asked.items[0].quality)==0 and str(asked.items[2].id)=="turnip","asking for pickles takes the cheapest kinds first "+str(asked.items))
	var chosen={"items":[{"id":"pickles","quantity":1,"quality":0}]}
	check(loaded._family_costs(chosen,slots)==chosen,"a stack the player picked is left alone")
	var short=loaded._family_costs({"items":[{"id":"pickles","quantity":9,"quality_policy":"lowest_first"}]},slots)
	check(short.items.size()==1 and str(short.items[0].id)=="pickles" and int(short.items[0].quantity)==9,"not enough: the request is left as it was")
	# 出货：贵的主料做的更值钱。
	at_site(loaded,"shipping_bin")
	var a=loaded.quote_trade("ship",{"item_id":made,"quality":0,"quantity":1}); var b=loaded.quote_trade("ship",{"item_id":potato_made,"quality":0,"quantity":1})
	check(a.get("ok",false) and b.get("ok",false) and int(a.unit_price)==int(items[made].price) and int(b.unit_price)==int(items[potato_made].price) and int(b.unit_price)>int(a.unit_price),"pickled potato ships for more than pickled turnip")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_machines();test_sprinkler();test_crafting();test_chest();test_more_machines();test_machine_quality();test_equipment();test_made_pricing()
	print("Clear farm machines: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
