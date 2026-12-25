extends "res://tests/clear_farm/test_clear_farm_animal_tools.gd"

func test_expansion() -> void:
	var s=new_session();ingredients(s,{"wood":100,"stone":80,"hay":8},40000)
	check(s.view().livestock.capacity==8,"new barn has source eight slots")
	pen(s);run(s,"animal_grazing",{"enabled":false})
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	reject(s,"expand_barn",{},"workshop closed before eight")
	check(s.barn_upgrade_status().blocked_reason=="shop_closed","closed workshop disables expansion")
	until(s,540);home(s)
	reject(s,"expand_barn",{},"expansion requires workshop")
	at_site(s,"suhe_ranch")
	for i in 8:run(s,"animal_buy",{"species":"chicken"})
	reject(s,"animal_buy",{"species":"chicken"},"ninth animal blocked before expansion")
	check(s.save_game(temp_root+"/barn_before.json").ok,"save actual eight animal barn without expansion marker")
	check(not s._snapshot().livestock.has("expanded"),"unexpanded snapshot keeps legacy shape")
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	var before=s.ledger.to_json();var offer=s.barn_upgrade_status()
	check(offer.can_commit and offer.cost.money==4000 and s.ledger.to_json()==before,"read only expansion offer")
	reject(s,"expand_barn",{"capacity":99},"caller cannot choose capacity")
	var animals=s._snapshot().livestock.animals.duplicate(true)
	var money=int(s.view().money)
	var request=identified(s,{},"expand_once")
	run(s,"expand_barn",request)
	# 按存档写盘的规整方式比（整数值的小数当整数）：2026-11-14 起命令提交分轻量规整和整份转文本读回两条路，
	# 同一只动物内存里的 serial 可能是 1.0 也可能是 1，Dictionary == 会判不等，存档文本和数值都一样。
	check(s.view().livestock.capacity==12 and Inventory._canonical(s._snapshot().livestock.animals)==Inventory._canonical(animals),"expansion preserves every existing animal")
	check(s.view().money==money-4000 and s._quantity("wood")==0 and s._quantity("stone")==0,"exact expansion fee paid")
	before=s.ledger.to_json()
	check(s.command("expand_barn",request).get("replayed",false) and s.ledger.to_json()==before,"same request replays without repeat fee")
	reject(s,"expand_barn",{},"cannot expand twice")
	check(s.barn_upgrade_status().blocked_reason=="barn_expanded","completed expansion is unavailable")
	at_site(s,"suhe_ranch")
	for i in 4:run(s,"animal_buy",{"species":"chicken"})
	reject(s,"animal_buy",{"species":"chicken"},"thirteenth animal blocked")
	check(s.view().livestock.animals.size()==12,"real purchases fill expanded barn")
	pen(s);run(s,"animal_grazing",{"enabled":false});run(s,"animal_feed",{"quantity":12})
	home(s);run(s,"sleep")
	check(s.view().livestock.capacity==12 and s.view().livestock.hay==0,"twelve animals consume twelve hay at day end")
	check(s.view().livestock.animals.all(func(a):return a.ready),"all twelve fed animals produce")
	check(s.save_game(temp_root+"/barn_after.json").ok,"save expanded barn after settlement")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	var reloaded=loaded.load_game(temp_root+"/barn_after.json")
	check(reloaded.ok,"load expanded save: "+str(reloaded))
	check(reloaded.ok and Inventory._encode(loaded._snapshot().livestock)==Inventory._encode(s._snapshot().livestock) and loaded.view().livestock.capacity==12 and loaded.view().livestock.hay==0,"expanded herd and feeding survive reload")
	check(loaded.load_game(temp_root+"/barn_before.json").ok and loaded.view().livestock.capacity==8 and loaded.view().livestock.animals.size()==8,"older unexpanded save still loads with eight")
	for missing in ["money","wood","stone"]:
		var poor=new_session()
		ingredients(poor,{"wood":99 if missing=="wood" else 100,"stone":79 if missing=="stone" else 80},3999 if missing=="money" else 4000)
		until(poor,480);goto(poor,"village",Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
		check(not poor.barn_upgrade_status().can_commit,"shortage disables expansion: "+missing)
		reject(poor,"expand_barn",{},"missing resource rolls back expansion: "+missing)
		check(poor.view().livestock.capacity==8,"shortage preserves eight capacity")
	var original=Session.new();check(original.new_game().ok,"standalone session starts")
	reject(original,"expand_barn",{},"expansion is clear farm content")

## 羊（档案 §16 田所澄江心愿，暂定在牧场直接交）：交 5 瓶牛奶后牧场开始卖羊；读档后还在。
func test_sheep() -> void:
	var s=new_session();ingredients(s,{"milk":5},10000)
	until(s,540); at_site(s,"suhe_ranch")
	reject(s,"animal_buy",{"species":"sheep"},"sheep are not sold at first")
	run(s,"sheep_unlock",{})
	check(s._quantity("milk")==0 and s.view().livestock.sheep,"five bottles of milk start the sheep trade")
	reject(s,"sheep_unlock",{},"once")
	run(s,"animal_buy",{"species":"sheep"})
	var file=temp_root+"/sheep.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded.view().livestock.sheep,"the sheep trade survives a reload")
## 2026-11-11（主管定）：羊照新物品总表 3 天出一次毛（吃饱一天记一天，畜栏写“再吃饱 N 天”）；
## 主分支 a29de2d5（合并农牧分支前）的旧档（畜牧快照是没有产出间隔、大号产物的旧配置）按旧指纹升级后照常读进来，动物一只不少。
func test_wool_interval_and_old_save() -> void:
	var s=new_session();ingredients(s,{"milk":5,"hay":6},20000)
	until(s,540); at_site(s,"suhe_ranch")
	run(s,"sheep_unlock",{})
	var sheep=run(s,"animal_buy",{"species":"sheep"}).result.animal_id
	buy_tool(s,"shears",1000)
	pen(s);run(s,"animal_grazing",{"enabled":false});run(s,"animal_feed",{"quantity":6})
	for night in 3:
		home(s);run(s,"sleep")
		var row=s.view().livestock.animals[0]
		if night<2: check(not row.ready and int(row.wait)==2-night,"wool not due after %d fed nights (wait %s)" % [night+1,str(row.get("wait"))])
	check(s.view().livestock.animals[0].ready,"wool on the third fed night")
	pen(s);run(s,"animal_collect",{"animal_id":sheep})
	check(s._quantity("wool")==1 and not s.view().livestock.animals[0].ready,"shearing collects one wool")
	var path=temp_root+"/old_livestock.json"
	check(s.save_game(path).ok,"save a herd")
	# 测试夹具：把正文的畜牧快照换成主分支旧配置（没有 every、没有大号产物）的哈希、去掉新字段，配主分支合并前的指纹，走旧档升级。
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(path))
	var root=JSON.parse_string(envelope.payload)
	var old_cfg=preload("res://core/livestock_domain.gd").defaults()
	for id in old_cfg.species:
		old_cfg.species[id].erase("every"); old_cfg.species[id].large=""
	var herd=root.state.domains.game.livestock
	herd.config_hash=Inventory._encode(Inventory._canonical(old_cfg)).sha256_text()
	for id in herd.animals: herd.animals[id].erase("since")
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	envelope.config_hash="7a489a9a576e53c71f3ac01540b05281c5149237da457365533ee4fc917d8a2f"
	write_text(path,JSON.stringify(envelope))
	var loaded=Session.new();loaded.configure_map("clear_farm")
	var result=loaded.load_game(path)
	check(result.get("ok",false) and loaded.view().livestock.animals.size()==1 and loaded.view().livestock.animals[0].species=="sheep","main-branch save with the old herd configuration upgrades: "+str(result))

## 2026-11-11 田所澄江的两个牧场心愿（主管定补上原件苏禾心愿）：她 6 心交 3 份羊毛 → 自动喂食器；8 心交大鸡蛋、大牛奶 → 小牛、好感翻倍。
func test_ranch_wishes() -> void:
	var s=new_session();ingredients(s,{"wool":3,"large_egg":1,"large_milk":1},5000)
	until(s,540); at_site(s,"suhe_ranch")
	reject(s,"ranch_wish",{"wish":"feeder"},"she asks only at six hearts")
	var doc=JSON.parse_string(s.ledger.to_json())
	var sumie=doc.state.domains.game.social.npcs["npc.tadokoro_sumie"]
	sumie.points=850; sumie.wishes=[1,3,5,7]
	var candidate=s._ledger(); check(candidate.load_json(JSON.stringify(doc)).get("ok",false),"澄江 at eight hearts"); s.ledger=candidate
	run(s,"ranch_wish",{"wish":"feeder"})
	check(s._quantity("wool")==0 and s.view().livestock.feeder,"three wool bring the feeder")
	reject(s,"ranch_wish",{"wish":"feeder"},"the feeder wish only once")
	run(s,"animal_buy",{"species":"chicken"})
	run(s,"ranch_wish",{"wish":"love"})
	check(s.view().livestock.love and s.view().livestock.animals.size()==2 and s._quantity("large_egg")==0 and s._quantity("large_milk")==0,"a calf joins and affection doubles")
	pen(s);run(s,"animal_grazing",{"enabled":false})
	home(s);run(s,"sleep")
	check(s.view().livestock.animals.all(func(a): return a.ready) and int(s.view().livestock.hay)==0,"the feeder feeds both without hay")
	var path=temp_root+"/ranch_wishes.json"
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(s.save_game(path).ok and loaded.load_game(path).ok and loaded.view().livestock.feeder and loaded.view().livestock.love,"both wishes survive a reload")

## 旧牧棚（2026-11-12 开局与玩法解锁，主管定）：新档开局牧棚是旧的，在森田木工坊修好后田所牧场才卖动物、牧棚才能扩建。
func test_old_barn() -> void:
	var s=new_session();ingredients(s,{"wood":100,"stone":50},2000)
	patch_game(s,func(g): g["barn_repair"]={"old":true})
	check(s.view().barn_old and s.barn_repair_status().get("available",false) and not s.barn_repair_status().repaired,"a new game starts with the old barn")
	check(not s.barn_upgrade_status().get("available",true),"an old barn offers no expansion")
	until(s,540)
	at_site(s,"suhe_ranch")
	reject(s,"animal_buy",{"species":"chicken"},"no animals before the barn is repaired")
	check(s.quote_trade("animal_buy",{"species":"cow"}).get("error","")=="barn_not_repaired","the ranch quote says the barn is old")
	goto(s,Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	reject(s,"expand_barn",{},"cannot expand an old barn")
	var offer=s.barn_repair_status()
	check(offer.can_commit and offer.cost.money==2000,"workshop offers the barn repair: "+str(offer))
	run(s,"repair_barn",identified(s,{},"repair_once"))
	check(not s.view().barn_old and int(s.view().money)==0 and s._quantity("wood")==0 and s._quantity("stone")==0,"repair pays 2000 G, wood 100, stone 50")
	check(s._snapshot().barn_repair.has("repaired_day"),"repair day saved")
	reject(s,"repair_barn",{},"cannot repair twice")
	check(s.save_game(temp_root+"/barn_repaired.json").ok,"save the repaired barn")
	var loaded=new_session();check(loaded.load_game(temp_root+"/barn_repaired.json").ok and not loaded.view().barn_old,"repaired barn survives a reload")
	at_site(s,"suhe_ranch");fixture_resources(s,1000,[])
	run(s,"animal_buy",{"species":"chicken"})
	check(s.view().livestock.animals.size()==1,"the ranch sells animals once the barn is repaired")
	check(s._valid_barn_repair({"old":true},5) and s._valid_barn_repair({"repaired_day":3},5) and not s._valid_barn_repair({"old":false},5) and not s._valid_barn_repair({"repaired_day":9},5) and not s._valid_barn_repair({"old":true,"repaired_day":3},5),"barn marker validation")

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(124))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_expansion()
	test_pasture_feeding()
	test_old_barn()
	test_sheep()
	test_wool_interval_and_old_save()
	test_ranch_wishes()
	test_open_barn_site_and_build()
	print("Clear farm barn: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func test_pasture_feeding() -> void:
	var s=new_session()
	ingredients(s,{"hay":1},5000)
	# 先买牲畜、关闭放牧，再把草量固定成只够一只。
	pen(s)
	run(s,"animal_grazing",{"enabled":false})
	run(s,"animal_feed",{"quantity":1})
	until(s,540)
	at_site(s,"suhe_ranch")
	for i in 2: run(s,"animal_buy",{"species":"chicken"})
	patch_game(s,func(g):
		var keep := ""
		for key in g.debris.spots.keys():
			if g.debris.spots[key].kind!="pasture_grass": continue
			if keep=="": keep=key
			else: g.debris.spots.erase(key))
	pen(s)
	run(s,"animal_grazing",{"enabled":true})
	var herd: Dictionary=s._snapshot().livestock.animals
	check(herd.values().filter(func(a): return a.grazed).size()==1, "两只动物只够一丛，只有一只吃过牧草")
	var debris: Dictionary=s._snapshot().debris
	check(debris.pasture_stubble.size()==1 and not debris.spots.values().any(func(spot): return spot.kind=="pasture_grass"), "畜栏放牧当场扣掉一丛实体牧草")
	var path=temp_root+"/pasture.json"
	check(s.save_game(path).ok and s.load_game(path).ok, "放牧中存读档")
	until(s,1080)
	check(s._snapshot().debris.pasture_stubble.size()==1 and s._snapshot().livestock.animals.values().filter(func(a): return a.grazed).size()==1, "读档及当日时钟推进不重复扣草")
	home(s)
	run(s,"sleep")
	check(s.view().livestock.animals.all(func(a): return a.ready) and int(s.view().livestock.hay)==0, "没吃到牧草的动物消耗槽里一份干草，两只都出产")

func test_open_barn_site_and_build() -> void:
	var raw = FixedSession.new()
	raw.fixture_seed = "test_clear_farm_barn#open_site"
	raw.quiet = true
	check(raw.configure_map("clear_farm").get("ok", false), "raw session configured")
	raw.autosave_path = temp_root + "/auto_open_barn.json"
	check(raw.new_game().get("ok", false), "raw new game ok")
	var barn_cell := Vector2i(70, 14)
	var barn_pos := Map.tile_center(barn_cell)
	var barn_plot := Map.plot_id(barn_cell)
	check(raw.view().barn_old, "raw new game starts without barn")
	raw.set_player_position(barn_pos)
	check(raw.player_position.distance_to(barn_pos) < 1.0, "Day-1 northeast yard (70, 14) is walkable")
	var pre_debris: Dictionary = raw.view().get("debris", {})
	check(not pre_debris.values().any(func(spot): return spot.kind == "pasture_grass"), "no pasture grass before barn is built")
	run(raw, "till", {"plot_id": barn_plot})
	check(raw._snapshot().farm.plots.has(barn_plot), "Day-1 northeast yard (70, 14) is tillable")
	pen(raw)
	check(str(raw.enter_barn().get("error", "")) == "barn_not_repaired", "cannot enter barn before building")
	until(raw, 540)
	ingredients(raw, {"wood": 120, "stone": 60}, 5000)
	goto(raw, Map.SITES.azhu_workshop.area, Vector2(Map.SITES.azhu_workshop.position[0], Map.SITES.azhu_workshop.position[1]))
	check(raw.barn_repair_status().blocked_reason == "barn_site_blocked", "tilled plot blocks building barn")
	reject(raw, "repair_barn", identified(raw, {}, "blocked_barn"), "repair_barn rejected when site occupied")
	goto(raw, World.FARM, barn_pos)
	run(raw, "restore_soil", {"plot_id": barn_plot})
	goto(raw, Map.SITES.azhu_workshop.area, Vector2(Map.SITES.azhu_workshop.position[0], Map.SITES.azhu_workshop.position[1]))
	check(raw.barn_repair_status().can_commit, "clearing site allows building barn")
	run(raw, "repair_barn", identified(raw, {}, "build_barn_once"))
	check(not raw.view().barn_old, "barn built clears barn_old")
	var post_debris: Dictionary = raw._snapshot().get("debris", {}).get("spots", {})
	check(post_debris.values().any(func(spot): return spot.kind == "pasture_grass"), "pasture grass spawns immediately on build")
	goto(raw, World.FARM, Map.tile_center(Vector2i(70, 18)))
	raw.set_player_position(barn_pos)
	check(raw.player_position.distance_to(barn_pos) > 1.0, "built barn blocks (70, 14)")
	pen(raw)
	check(raw.enter_barn().get("ok", false), "can enter barn after building")
