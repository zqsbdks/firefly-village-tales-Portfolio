extends "res://tests/clear_farm/test_clear_farm_session.gd"
## Shared session fixtures; only the cooking scenarios below run in this suite.
const Config = preload("res://runtime/game_config.gd")
const Fish = preload("res://runtime/game_fishing.gd")
const Capture = preload("res://core/capture_sources.gd")
const NpcMail = preload("res://runtime/npc_mail.gd")

func ingredients(s, items: Dictionary, money: int = 100000) -> void:
	var slots=[]
	for id in items:
		var left=int(items[id])
		while left>0:
			var amount=mini(left,99)
			slots.append({"id":id,"quantity":amount,"quality":0})
			left-=amount
	fixture_resources(s,money,slots)

func until(s, minute: int) -> void:
	for i in 500:
		if int(s.view().minute)>=minute: return
		check(s.advance_time(10.0,false).get("ok",false),"advance cooking clock")
	check(false,"target time reached")

## 2026-11-09 料理换成新物品表：按条件从 Config.DISHES 挑菜（[编号, 材料, 厨具, 体力, 效果, 开局就会]），不写死旧菜名。
func dish(pred: Callable) -> Array:
	for row in Config.DISHES:
		if pred.call(row): return row
	return []
func buff_dish(effect: String, minutes: int) -> Array:
	return dish(func(r): return r[1]!=null and not r[4].is_empty() and r[4][0]==effect and int(r[4][2])==minutes)
func has_fish(r: Array) -> bool:
	if r[1]==null: return false
	for id in r[1]:
		if Config.Catalog.item(str(id)).get("cls","")=="fish": return true
	return false

## 用系统信实际寄达日开灶，同时覆盖只有做菜计数的旧档。
func after_first_harvest(s) -> void:
	patch_game(s,func(g): g.first_harvest_day=1)
	home(s)
	run(s,"sleep")

func test_cooking_letter() -> void:
	var s=new_session()
	ingredients(s,{Config.item_id_by_name("味噌"):2,"turnip":2})
	home(s)
	check(not s.view().kitchen.open,"新档开局灶台关闭")
	patch_game(s,func(g): g.first_harvest_day=1)
	reject(s,"cook",{"recipe_id":"miso_soup"},"收获当天仍未收到信")
	run(s,"sleep")
	check(s.view().kitchen.open and s.letters_status().letters.any(func(l): return l.id=="matsubara_cooking" and not l.read),"首收次晨收到系统信，未读也可开灶")
	run(s,"cook",{"recipe_id":"miso_soup"})
	var old=new_session();patch_game(old,func(g): g["stats"]={"cooked":3})
	check(old.view().kitchen.open,"已经用过灶台的旧档保留资格")
	patch_game(old,func(g): g.erase("stats"); g.festival_crafted={"miso_soup":{"0":true}})
	check(old.view().kitchen.open,"早期只有自制料理来源也保留灶台")

func test_kitchen() -> void:
	var s=new_session()
	after_first_harvest(s)
	var row=dish(func(r): return r[1]!=null and r[2]=="frying_pan" and not r[5] and not has_fish(r))
	check(not row.is_empty(),"a learnable frying-pan dish exists")
	var id=str(row[0]); var page="recipe_"+id
	var stock={page:2,"frying_pan":2,"wood":150}
	for ing in row[1]: stock[ing]=int(row[1][ing])*2
	ingredients(s,stock)
	home(s)
	reject(s,"cook",{"recipe_id":id},"unlearned recipe")
	var request=identified(s,{"recipe_id":id},"learn_dish")
	run(s,"learn_recipe",request)
	run(s,"learn_recipe",request)
	check(s._quantity(page)==1,"replayed learning consumes one recipe only")
	reject(s,"learn_recipe",{"recipe_id":id},"already learned")
	reject(s,"cook",{"recipe_id":id},"missing pan")
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	run(s,"install_cookware",{"cookware_id":"frying_pan"})
	reject(s,"upgrade_house",{},"closed workshop")
	home(s)
	reject(s,"install_cookware",{"cookware_id":"frying_pan"},"duplicate pan")
	reject(s,"cook",{"recipe_id":id},"level zero kitchen")
	reject(s,"upgrade_house",{},"remote workshop")
	until(s,480)
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	run(s,"upgrade_house")
	check(s.view().kitchen.house==1 and s.view().money==95000 and s._quantity("wood")==0,"first upgrade costs source amounts")
	reject(s,"upgrade_house",{},"missing second upgrade materials")
	home(s)
	run(s,"cook",{"recipe_id":id})
	var exact=s._quantity(id)==1
	for ing in row[1]: exact=exact and s._quantity(ing)==int(row[1][ing])
	check(exact,"cooking consumes exact ingredients")
	check(s.save_game(temp_root+"/kitchen.json").ok,"save kitchen")
	var loaded=Session.new()
	loaded.configure_map("clear_farm")
	var restored=loaded.load_game(temp_root+"/kitchen.json")
	check(restored.ok, str(restored)+"reload cooked dish and acquisition history")
	check(loaded.view().kitchen==s.view().kitchen and loaded._quantity(id)==1,"house cookware recipe persist")
	ingredients(s,{"wood":300,"stone":150,"iron_ore":20})
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	# 房子 2、3 级（档案 house_lv2、house_lv3，2026-11-09 开发定）：先完成森田哲夫的 3 心、7 心心愿。
	# 家里按用户确认的格局变大（2026-11-09，runtime/home_layout.gd）；下面同时检查解锁条件和扩建范围。
	var locked2: Dictionary=s.command("upgrade_house",{})
	check(not locked2.get("ok",false) and str(locked2.get("error",""))=="house_lv2_locked","level 2 waits for 森田哲夫's 3-heart wish")
	wishes_done(s,"npc.morita_tetsuo",[1,3])
	run(s,"upgrade_house")
	check(s.view().kitchen.house==2 and s.view().money==85000,"second upgrade costs 15000")
	ingredients(s,{"wood":500,"stone":300,"gold_ore":20})
	var locked3: Dictionary=s.command("upgrade_house",{})
	check(not locked3.get("ok",false) and str(locked3.get("error",""))=="house_lv3_locked","level 3 waits for his 7-heart wish")
	wishes_done(s,"npc.morita_tetsuo",[1,3,5,7])
	run(s,"upgrade_house")
	check(s.view().kitchen.house==3 and s.view().money==60000,"third upgrade costs 40000")
	reject(s,"upgrade_house",{},"maximum house level")
	check(World.spec("home").size==[480,384] and Config.home_tiles(3)==Vector2i(30,24),"the level-3 house is 30×24 tiles with back rooms")
	goto(s,"home",Vector2(440,120))
	check(s.player_position.x>400,"the bathroom in the new back rooms is walkable")
	check(s.save_game(temp_root+"/house3.json").ok,"save the big house")
	var big=Session.new(); big.configure_map("clear_farm")
	check(big.load_game(temp_root+"/house3.json").ok,"house phases reload")

func test_buffs() -> void:
	var s=new_session()
	var soup=str(buff_dish("tool_stamina",120)[0]); var sweet=str(buff_dish("move_speed",120)[0])
	ingredients(s,{soup:2,sweet:1,"grilled_fish":1,"turnip":1})
	run(s,"eat",{"item_id":soup,"quality":0})
	check(s.view().stamina==300 and s.view().buff.effect=="tool_stamina" and s.view().buff.remaining==120,"buff food works at full stamina and health")
	var tile=Vector2i(65,20)
	var id=at(s,tile)
	var before=int(s.view().stamina)
	run(s,"till",{"plot_id":id})
	check(s.view().stamina==before-1,"soup discounts hoe cost")
	before=int(s.view().stamina)
	run(s,"water",{"plot_id":id})
	check(s.view().stamina==before,"soup discounts watering to zero")
	run(s,"restore_soil",{"plot_id":id})
	check(s.view().stamina==before-1 and plot(s,id).is_empty(),"soup discounts pickaxe soil restoration cost")
	before=int(s.view().stamina)
	s.set_player_position(water_position())
	var cast=run(s,"fish_start",{"site_id":"pond","bait":false})
	check(s.view().stamina==before-1,"soup discounts fishing cost")
	run(s,"activity_discard",{"session_id":cast.session_id})
	run(s,"eat",{"item_id":sweet,"quality":0})
	check(s.view().buff.effect=="move_speed" and s.view().buff.remaining==120,"new buff replaces previous buff")
	check(s.save_game(temp_root+"/buff.json").ok,"save active buff")
	var loaded=Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(temp_root+"/buff.json").ok and loaded.view().buff==s.view().buff,"buff persists through save")
	until(s,370)
	check(s.view().buff.remaining==110,"buff countdown tracks game minutes")
	until(s,480)
	check(s.view().buff.is_empty(),"buff expires at deadline")
	run(s,"eat",{"item_id":soup,"quality":0})
	home(s)
	run(s,"sleep",{"expected_day":1})
	check(s.view().buff.is_empty(),"sleep clears buff")
	reject(s,"eat",{"item_id":"turnip","quality":0},"unbuffed food at full health")

func test_fishing_food() -> void:
	var s=new_session()
	ingredients(s,{"grilled_fish":1})
	run(s,"eat",{"item_id":"grilled_fish","quality":0})
	s.set_player_position(water_position())
	var started=cast_for_fish(s)
	if s.fishing_session==null: return
	var context=s._snapshot().fishing_state.active
	context.cast_context.day=int(context.cast_context.day)
	context.cast_context.minute=int(context.cast_context.minute)
	# 2026-11-15 系统-08：钓鱼难度分层（bite 6）以后张力还按鱼的难度、钓鱼等级调，对照要用这一竿同样的参数、只去掉料理
	# （原来用 bite 3 的旧配置对照，两边底子不同）。料理在 apply_player 里照旧让张力涨得慢两成。
	var c=context
	var base=Fish.prepare_context(c.cast_context,s._save_id,int(c.start_seq),c.bait.used,0.0,int(c.get("rod_level",0)),int(c.version),c.get("fishing_level",0),c.get("steady_hand",false),c.has("size_cm"),c.get("big_fish",false),c.get("treasure_seeker",false),c.get("rod_boost",false),c.get("treasure_pool",1),int(c.get("tuning_version",1)),c.get("junk_rule",0),c.get("legend_excluded",[]),c.get("gear",{}),c.get("fish_pool",1),c.get("bite",1))
	check(is_equal_approx(s.fishing_session._config.tension_gain,base.engine_config.tension_gain*0.8),"grilled fish reduces reel tension by twenty percent")
	var plain=load("res://core/fishing_session.gd").new()
	# 咬钩随机（2026-11-12）以后会话这一竿的等待和试探是随机的，对照引擎沿用同样的等待、试探，只比收线张力。
	var matched=base.engine_config.duplicate(true)
	# 2026-11-14 拉扯手感（bite 4）：对照引擎也带同样的 tug；拉力 0.15 秒才升满，先拉满再量一步张力底子涨多少
	for key in ["wait_seconds","tease_count","tease_gaps","start_depth","escape_grace","treasure_decay","tug","precision","signature"]:
		if s.fishing_session._config.has(key): matched[key]=s.fishing_session._config[key]
	plain.configure(matched,Fish.seed_for(s._save_id,int(context.start_seq)),context.session_id)
	for i in 10000:
		if plain.snapshot().state=="BITE": break
		plain.advance(0.01); s.fishing_session.advance(0.01)
	check(plain.pull_hook() and s.fishing_session.pull_hook(),"matched fish simulations reach fight")
	for i in 20:
		plain.advance(0.01,true,false); s.fishing_session.advance(0.01,true,false)
	var tension=plain._tension
	var fed=s.fishing_session._tension
	plain.advance(0.01,true,false); s.fishing_session.advance(0.01,true,false)
	check(is_equal_approx(s.fishing_session._tension-fed,(plain._tension-tension)*0.8),"food reduces actual reel tension rise")
	check(Fish.validate_context(context,s._save_id,int(context.start_seq)),"buffed cast context validates")
	var changed=context.duplicate(true)
	changed.food_tension=0.3
	check(not Fish.validate_context(changed,s._save_id,int(context.start_seq)),"altered buff cannot reuse engine hash")
	s.fishing_session.cancel()
	run(s,"fish_finish",{"session_id":started.session_id})
	check(s.save_game(temp_root+"/food_fish.json").ok,"save buffed fishing history")
	var loaded=Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(temp_root+"/food_fish.json").ok,"reload buffed fishing history")
	var steak=Fish.prepare_context(c.cast_context,s._save_id,int(c.start_seq),c.bait.used,0.3,int(c.get("rod_level",0)),int(c.version),c.get("fishing_level",0),c.get("steady_hand",false),c.has("size_cm"),c.get("big_fish",false),c.get("treasure_seeker",false),c.get("rod_boost",false),c.get("treasure_pool",1),int(c.get("tuning_version",1)),c.get("junk_rule",0),c.get("legend_excluded",[]),c.get("gear",{}),c.get("fish_pool",1),c.get("bite",1))
	check(steak.ok and is_equal_approx(steak.engine_config.tension_gain,base.engine_config.tension_gain*0.7),"a thirty percent food reduction is still accepted")
	check(Fish.validate_context(base.context,s._save_id,int(context.start_seq)),"existing unbuffed cast remains valid")

func test_capture_food() -> void:
	var s=new_session()
	var row=dish(func(r): return r[1]!=null and not r[4].is_empty() and r[4][0]=="capture_rate")
	check(not row.is_empty(),"a dish raises the capture rate")
	var bonus=float(row[4][1])
	until(s,540)
	## 2026-11-10：到 9 点再吃。新菜单里体力不到 60 的菜效果只有 2 小时，6 点吃到 9 点已经过了，会话按没有加成算，和下面按有加成算的核对偶尔对不上。
	ingredients(s,{str(row[0]):1})
	run(s,"eat",{"item_id":str(row[0]),"quality":0})
	var difference=false
	# Same deterministic rolls on either side of the catch threshold.
	for seed_value in range(100):
		var rules=Capture.defaults()
		rules.net.pool=[{"id":"cricket","kind":"insect","weight":1,"catch_chance":0.5}]
		var points={"grass":{"source":"net","map":"farm","x":0,"y":0}}
		var plain=Capture.new()
		var boosted=Capture.new()
		plain.configure(seed_value,rules,points); boosted.configure(seed_value,rules,points)
		plain.begin_day(1,"spring","sun"); boosted.begin_day(1,"spring","sun")
		var a=plain.interact("grass",540,"net",540,1)
		var b=boosted.interact("grass",540,"net",540,1,bonus)
		check(a.event.result.is_empty() or not b.event.result.is_empty(),"capture bonus never worsens same roll")
		if a.event.result.is_empty() and not b.event.result.is_empty(): difference=true
	check(difference,"food bonus changes actual catch outcomes alongside net level")
	for point in s.view().capture_points:
		if not point.available: continue
		goto(s,point.area,Map.capture_spot(point.id))
		var probe=Capture.new()
		probe.restore(s._snapshot().capture)
		var expected=probe.interact(point.id,540,"net",540,0,bonus)
		var caught=run(s,"capture",{"point_id":point.id})
		check(caught.result.capture.caught==not expected.event.result.is_empty(),"session passes food bonus to capture rules")
		break

func test_low_stamina() -> void:
	var s=new_session()
	var soup=str(buff_dish("tool_stamina",120)[0])
	until(s,540)
	# 2026-11-05 只剩农场的捕虫点，当天不一定有两处能捕：睡到有为止。
	for i in 20:
		if s.view().capture_points.filter(func(p): return p.available).size()>=2: break
		home(s); run(s,"sleep"); until(s,540)
	ingredients(s,{soup:1})
	run(s,"eat",{"item_id":soup,"quality":0})
	# Explicit exhaustion fixture, keeping the resource ledger and clock in sync.
	var doc=JSON.parse_string(s.ledger.to_json())
	var clock=Session.Clock.new()
	clock.load_json(doc.state.domains.game.clock)
	clock.spend_stamina(299)
	doc.state.domains.game.clock=clock.to_json()
	doc.state.stamina=1
	var ledger=s._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok,"low stamina fixture valid")
	s.ledger=ledger
	s.set_player_position(water_position())
	var cast=run(s,"fish_start",{"site_id":"pond","bait":false})
	check(s.view().stamina==0,"discounted cast can spend last stamina point")
	run(s,"activity_discard",{"session_id":cast.session_id})
	var points=[]
	for point in s.view().capture_points:
		if point.available: points.append(point)
	check(points.size()>=2,"two capture points available for cost boundary")
	if points.size()<2: return
	goto(s,points[0].area,Map.capture_spot(points[0].id))
	run(s,"capture",{"point_id":points[0].id})
	check(s.view().stamina==0,"discounted net costs zero even when exhausted")
	until(s,660)
	goto(s,points[1].area,Map.capture_spot(points[1].id))
	reject(s,"capture",{"point_id":points[1].id},"expired soup restores net cost")

func test_new_fish_dishes() -> void:
	var row=dish(func(r): return has_fish(r) and r[2]=="frying_pan" and not r[5])
	check(not row.is_empty(),"a learnable fried fish dish exists")
	if row.is_empty(): return
	var id=str(row[0]); var fish_id=""
	for ing in row[1]:
		if Config.Catalog.item(str(ing)).get("cls","")=="fish": fish_id=str(ing)
	var s=new_session()
	after_first_harvest(s)
	var stock={"fish":3,"recipe_"+id:1,"frying_pan":1,"wood":150}
	for ing in row[1]:
		if str(ing)!=fish_id: stock[ing]=int(row[1][ing])*2
	ingredients(s,stock)
	home(s)
	reject(s,"cook",{"recipe_id":id},"dish needs learned recipe")
	run(s,"learn_recipe",{"recipe_id":id})
	check(s._quantity("recipe_"+id)==0,"recipe page consumed")
	reject(s,"cook",{"recipe_id":id},"dish needs frying pan")
	run(s,"install_cookware",{"cookware_id":"frying_pan"})
	reject(s,"cook",{"recipe_id":id},"dish needs level one kitchen")
	until(s,480)
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	run(s,"upgrade_house")
	home(s)
	reject(s,"cook",{"recipe_id":id},"carp cannot substitute for the dish's own fish")
	ingredients(s,{fish_id:int(row[1][fish_id])+1})
	run(s,"cook",{"recipe_id":id})
	check(s._quantity(fish_id)==1 and s._quantity(id)==1 and s._quantity("fish")==3,"dish consumes exactly its own fish")
	check(s.save_game(temp_root+"/fish_dishes.json").ok,"save fish dish")
	var loaded=Session.new()
	loaded.configure_map("clear_farm")
	var restored=loaded.load_game(temp_root+"/fish_dishes.json")
	check(restored.ok, str(restored)+"reload new recipes and cooked acquisition history")
	check(loaded._quantity(id)==1 and loaded.view().kitchen==s.view().kitchen,"dish, learned recipe and kitchen survive reload")
	run(loaded,"eat",{"item_id":id,"quality":0})
	check(loaded.view().buff.effect=="fishing_tension" and is_equal_approx(loaded.view().buff.value,float(row[4][1])) and loaded.view().buff.remaining==int(row[4][2]),"fish dish grants its tension reduction for its minutes")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_cooking_letter()
	test_kitchen()
	test_buffs()
	test_fishing_food()
	test_capture_food()
	test_low_stamina()
	test_new_fish_dishes()
	print("Clear farm cooking: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
