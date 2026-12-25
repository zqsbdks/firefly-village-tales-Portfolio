extends "res://tests/clear_farm/test_clear_farm_cooking.gd"

## 2026-11-09 肥料换成新物品：开局就会合成的是草木灰（木材 3 → 5 份，多收一个的概率 25%）；鱼粉肥改用堆肥箱做。
func test_harvest_fertilizer() -> void:
	var s=new_session()
	var ash=Config.item_id_by_name("草木灰")
	ingredients(s,{"wood":2,"fertilizer_normal":2},500)
	home(s)
	var initial=s.ledger.to_json()
	var quote=s.quote_craft({"recipe_id":ash})
	check(quote.ok and not quote.can_commit and s.ledger.to_json()==initial,"missing wood quote is read only")
	reject(s,"craft",{"recipe_id":ash},"crafting needs every material")
	until(s,540);at_site(s,"azhu_workshop")
	var offer=""; var price=0
	for merchant in s.view().merchants:
		if merchant.id=="azhu_workshop":
			for entry in merchant.offers:
				if entry.item_id=="wood": offer=entry.offer_id; price=int(entry.price)
	check(offer!="" and price>0,"wood is sold at the workshop")
	run(s,"buy",{"offer_id":offer,"quantity":1})
	check(s._quantity("wood")==3 and int(s.view().money)==500-price,"one wood bought at the shelf price")
	reject(s,"craft",{"recipe_id":ash},"crafting still requires home")
	home(s)
	quote=s.quote_craft({"recipe_id":ash})
	check(quote.ok and quote.can_commit and quote.recipe_id==ash,"recipe quotes correct identity")
	var request=identified(s,{"recipe_id":ash},"make_ash")
	run(s,"craft",request);run(s,"craft",request)
	check(s._quantity(ash)==5 and s._quantity("wood")==0,"three wood make five ash once")
	check(s._quantity("fertilizer_normal")==2,"crafting preserves other fertilizer")
	var id=at(s,Vector2i(65,20));run(s,"till",{"plot_id":id})
	run(s,"fertilize",{"plot_id":id,"fertilizer_id":"ash"})
	check(s._quantity(ash)==4 and plot(s,id).fertilizer=="ash","application consumes selected fertilizer")
	reject(s,"fertilize",{"plot_id":id,"fertilizer_id":"normal"},"cannot replace applied fertilizer")
	run(s,"sow",{"plot_id":id,"crop_id":"turnip"})
	check(s.save_game(temp_root+"/harvest_fertilizer.json").ok,"save recipe receipt and applied fertilizer")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(temp_root+"/harvest_fertilizer.json").ok and plot(loaded,id).fertilizer=="ash","reload crafting acquisition and applied fertilizer")
	# 2026-11-11 变异作物照原件恢复（主管定）：都是 1%，油渣饼（原件奇异肥料）10%。
	check(is_equal_approx(Config.fertilizers().ash.bonus_chance,0.25) and is_equal_approx(Config.fertilizers().ash.mutation_chance,0.01) and is_equal_approx(Config.fertilizers().strange.mutation_chance,0.10) and is_equal_approx(Config.fertilizers().harvest.bonus_chance,0.60),"ash gives a quarter extra, fish meal sixty percent, one percent mutation, oil cake ten")
	for day in 10:
		if plot(loaded,id).stage=="harvest":break
		at(loaded,Vector2i(65,20));run(loaded,"water",{"plot_id":id})
		home(loaded);run(loaded,"sleep")
	check(plot(loaded,id).stage=="harvest","fertilized crop grows through actual days")
	at(loaded,Vector2i(65,20));run(loaded,"harvest",{"plot_id":id})
	check(plot(loaded,id).fertilizer=="none","harvest consumes field fertilizer effect")
	var full=[]
	for i in 48:full.append({"id":["wood","stone","fiber"][i%3],"quantity":99,"quality":0})
	fixture_slots(s,full);home(s)
	quote=s.quote_craft({"recipe_id":ash})
	check(quote.ok and not quote.can_commit and quote.commit_error=="inventory_full","full bag quote explains capacity")
	reject(s,"craft",{"recipe_id":ash},"full bag retains all crafting ingredients")

## 2026-11-11 变异作物、大号畜产品照原件恢复（主管定）：每种作物一种“变异××”（售价 3 倍，紫星出货再翻倍），出货算种田、杂货店收；
## 大鸡蛋 95G、大牛奶 200G。收获出变异的概率在核心测试里查（test_farming_domain）。
func test_mutants() -> void:
	var items=preload("res://runtime/item_catalog.gd").items(); var crops=Config.crops()
	check(crops.turnip.mutant=="mutant_turnip" and items.has("mutant_turnip") and int(items.mutant_turnip.price)==3*int(items.turnip.price) and str(items.mutant_turnip.name)=="变异"+str(items.turnip.name),"a mutant turnip worth three turnips")
	check(crops.keys().all(func(c): return items.has(str(crops[c].mutant)) and str(preload("res://runtime/game_economy.gd").item_metadata(str(crops[c].mutant)).category)=="crop_variant"),"all %d crops have a registered mutant" % crops.size())
	check(items.has("large_egg") and int(items.large_egg.price)==95 and items.has("large_milk") and int(items.large_milk.price)==200,"large egg 95G, large milk 200G")
	var s=new_session()
	fixture_resources(s,0,[{"id":"mutant_turnip","quantity":2,"quality":3},{"id":"large_egg","quantity":1,"quality":0}])
	at_site(s,"shipping_bin")
	var shipped=s.quote_trade("ship",{"item_id":"mutant_turnip","quality":3,"quantity":1})
	check(shipped.get("ok",false) and int(shipped.unit_price)==2*int(items.mutant_turnip.price),"a purple mutant ships at twice its price: "+str(shipped))
	check(s.quote_trade("ship",{"item_id":"large_egg","quality":0,"quantity":1}).get("ok",false),"large eggs ship")
	until(s,600); at_site(s,"mira_grocery")
	check(s.quote_trade("sell",{"shop_id":"mira_grocery","item_id":"mutant_turnip","quality":3,"quantity":1}).get("ok",false),"the grocery buys mutants")

## 2026-11-11 主管定：花井餐馆、清源神社授与所接进来（柜台、店主、休息日），护身符做出效果（开发定·暂定，Config.CHARMS）：
## 用掉一个当天有效，新的换掉旧的，第二天就没了；存读档照样认。
func test_charms_and_new_shops() -> void:
	var s=new_session()
	var harvest=Config.item_id_by_name("丰收护身符"); var luck=Config.item_id_by_name("好运护身符")
	fixture_resources(s,0,[{"id":harvest,"quantity":1,"quality":0},{"id":luck,"quantity":1,"quality":0}])
	run(s,"charm_use",{"item_id":harvest})
	check(s._quantity(harvest)==0 and s.view().charm==harvest and is_equal_approx(float(s._charm(s._snapshot(),int(s.view().day)).get("harvest",0.0)),0.20),"the harvest charm is worn today")
	run(s,"charm_use",{"item_id":luck})
	check(s.view().charm==luck,"a new charm replaces the old one")
	reject(s,"charm_use",{"item_id":"turnip"},"only charms can be worn")
	var path=temp_root+"/charm.json"
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(s.save_game(path).ok and loaded.load_game(path).ok and loaded.view().charm==luck,"the worn charm survives a reload")
	home(s);run(s,"sleep")
	check(s.view().charm=="" and s._charm(s._snapshot(),int(s.view().day)).is_empty(),"a charm lasts one day")
	check(Config.CHARMS.size()==4,"four shrine charms have effects")
	check(Map.SITES.has("hanai_restaurant") and Map.SITES.has("shrine"),"the restaurant and the shrine office have counters")
	var offers={}
	for m in s.view().merchants: offers[m.id]=m.offers.size()
	check(int(offers.get("hanai_restaurant",0))==17 and int(offers.get("shrine",0))==6,"17 dishes at the restaurant, 6 charms at the shrine office: "+str(offers))

## 镰刀（2026-11-12 主管定，数值暂定）：谷物成熟后要用镰刀收，割一下收 3×3 一片；牧棚修好后割杂草、草丛得干草存进饲料槽。
func test_sickle() -> void:
	var wheat=Config.item_id_by_name("小麦"); var turnip="turnip"
	var s=new_session()
	check(s.is_grain_crop(wheat) and not s.is_grain_crop(turnip),"wheat is a grain, turnip is not")
	var centre=Vector2i(65,20)
	var ids=[]
	for dx in range(-2,3):
		for dy in range(-1,2): ids.append(Map.plot_id(centre+Vector2i(dx,dy)))
	var grown={"tilled":true,"crop":wheat,"growth":99,"watered":true,"withered":false,"empty_nights":0,"fertilizer":"none","regrowing":false,"regrow_progress":0}
	var total=0
	for st in Config.crops()[wheat].stage_days: total+=int(st)
	grown.growth=total
	patch_game(s,func(g):
		for id in ids: g.farm.plots[id]=grown.duplicate(true)
		g.farm.plots[Map.plot_id(centre+Vector2i(0,1))]["crop"]=turnip
		g.farm.plots[Map.plot_id(centre+Vector2i(0,1))]["growth"]=total)
	# 2026-11-12 工具手感：镰刀挥一下割面前一片（Config.sickle_tiles：往前 2 排、每排 3 格），不再以点中那格为中心收 3×3。
	at(s,centre+Vector2i(0,-2))
	var before=s._quantity(wheat)
	var stamina_before=float(s.view().stamina)  # 存档里的时钟是 JSON 字符串，体力从视图读（2026-11-12 修）
	var cut=s.sickle_swing(Vector2i.DOWN)
	check(cut.get("ok",false) and cut.cut.size()==6,"one sickle swing reaps the 3x2 fan in front: "+str(cut.get("cut",[]).size()))
	check(s._quantity(wheat)>=before+6 and plot(s,Map.plot_id(centre+Vector2i(0,1))).stage=="harvest","the turnip behind the fan is left alone")
	check(plot(s,Map.plot_id(centre+Vector2i(2,0))).stage=="harvest","grain outside the fan is left standing")
	check(int(s._snapshot().stats.harvested)>=6,"swept grain counts as harvested")
	check(is_equal_approx(float(s.view().stamina),stamina_before),"the sickle costs no stamina")
	# 没有镰刀不能收谷物，别的作物不受影响
	var bare=new_session()
	patch_game(bare,func(g):
		g.farm.plots[ids[0]]=grown.duplicate(true)
		g.farm.plots[ids[1]]=grown.duplicate(true); g.farm.plots[ids[1]]["crop"]=turnip)
	var lost=JSON.parse_string(bare.ledger.to_json())
	var kept=[]
	for slot in lost.state.slots:
		if slot.id!="tool_05_1": kept.append(slot)
	lost.state.slots=kept
	var candidate=bare._ledger();check(candidate.load_json(JSON.stringify(lost)).get("ok",false),"sickle removed fixture");bare.ledger=candidate
	at(bare,Map.tile_from_id(ids[0]))
	reject(bare,"harvest",{"plot_id":ids[0]},"grain needs the sickle")
	at(bare,Map.tile_from_id(ids[1]))
	run(bare,"harvest",{"plot_id":ids[1]})
	# 割草得干草
	Map.use_legacy_objects(true)
	var grass=Vector2i(-1,-1); var weeds=Vector2i(-1,-1)
	for tile in Map.objects():
		if Map.objects()[tile].kind=="grass" and grass.x<0: grass=tile
		if Map.objects()[tile].kind=="weeds" and weeds.x<0: weeds=tile
	if grass.x>=0:
		var old=new_session()
		patch_game(old,func(g): g["barn_repair"]={"old":true})
		var hay=int(old._snapshot().hay_store); var bag_hay=old._quantity("hay")
		run(old,"clear_obstacle",{"plot_id":at(old,grass),"tool_id":"tool_05_1"})
		check(int(old._snapshot().hay_store)==hay and old._quantity("hay")==bag_hay,"an old barn gives no hay from grass")
		var fixed=new_session()
		var stored=int(fixed._snapshot().hay_store)
		var made=run(fixed,"clear_obstacle",{"plot_id":at(fixed,grass),"tool_id":"tool_05_1"})
		check(int(made.result.get("hay_stored",0))>=1 and int(fixed._snapshot().hay_store)==stored+int(made.result.hay_stored),"grass gives 1-2 hay into the feed store once the barn is repaired")
		patch_game(fixed,func(g): g.hay_store=Config.MAX_HAY)
		if weeds.x>=0: run(fixed,"clear_obstacle",{"plot_id":at(fixed,weeds),"tool_id":"tool_05_1"})
		check(int(fixed._snapshot().hay_store)==Config.MAX_HAY,"a full feed store never overflows")
	Map.use_legacy_objects(false)

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_harvest_fertilizer()
	test_mutants()
	test_charms_and_new_shops()
	test_sickle()
	print("Clear farm harvest fertilizer: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
