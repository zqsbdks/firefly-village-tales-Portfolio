extends "res://tests/clear_farm/test_clear_farm_session.gd"
const WorldObjects = preload("res://runtime/world_objects.gd")

func plant(s,plot_id:String="orchard_01") -> String:
	goto(s,"farm",Map.orchard_center(plot_id)+Vector2(0,16))
	var made=run(s,"tree_plant",{"plot_id":plot_id,"species":"peach"})
	return made.result.tree_id

## 2026-11-15 照星露谷：刚种下的树苗（长到三成多以前，28 天的树是前 10 天）斧头、锄头一下就挖起来、还回树苗；
## 要测斧头一下下砍，先睡几觉让树长过树苗那一段（有杂物长在旁边那夜不长，所以按长到几天为止睡）。
func grow(s,id:String,days:int,plot_id:String="orchard_01") -> void:
	for i in 40:
		var tree=s.view().trees.filter(func(t): return str(t.id)==id)
		if tree.is_empty() or int(tree[0].growth)>=days: break
		home(s);run(s,"sleep")
	goto(s,"farm",Map.orchard_center(plot_id)+Vector2(0,16))

func test_chop() -> void:
	var s=new_session();var id=plant(s)
	check(s.view().trees[0].hp==120,"fruit tree hp: 10/8/6/4/2 hits → 120 hp (2026-11-16 five tiers)")
	reject(s,"tree_chop",{"tree_id":id,"power":10},"client power rejected")
	goto(s,"home",Vector2(160,120))
	reject(s,"tree_chop",{"tree_id":id},"same coordinates on another map")
	home(s);reject(s,"tree_chop",{"tree_id":id},"distant fruit tree")
	grow(s,id,10)
	check(int(s.view().trees[0].growth)>=10,"tree grew past the sapling stage")
	var first=identified(s,{"tree_id":id},"first_axe_hit")
	var stamina=int(s.view().stamina)
	run(s,"tree_chop",first);run(s,"tree_chop",first)
	check(s.view().trees[0].hp==108 and s.view().stamina==stamina-2,"ordinary axe takes a tenth (10 hits) and costs two once")
	check(s.save_game(temp_root+"/chop_partial.json").ok,"save partial damage")
	var loaded=Session.new();loaded.configure_map("clear_farm")
	check(loaded.load_game(temp_root+"/chop_partial.json").ok and loaded.view().trees[0].hp==108,"partial damage survives reload")
	for i in 8:run(loaded,"tree_chop",{"tree_id":id})
	check(loaded.view().trees[0].hp==12,"tree persists until the tenth hit")
	var predicted=loaded._domains(loaded._snapshot()).orchard.plan_chop(id,{"kind":"axe","level":0,"damage":12}).reward.items[0].quantity
	var slots=loaded.ledger.resource_snapshot().slots;var full=[]
	for i in 48:full.append({"id":"turnip_seed","quantity":99,"quality":0})
	# 2026-11-14 照星露谷：砍倒时木头先掉在地上，背包满也能砍；捡的时候装不下就留在地上，腾出地方再捡。
	fixture_slots(loaded,full)
	var chopped=run(loaded,"tree_chop",{"tree_id":id})
	check(chopped.result.tree_chop.removed and loaded.view().trees.is_empty(),"last hit removes tree even with a full bag")
	check(loaded.pick_ground_drops().get("error","")=="inventory_full" and not loaded.view().ground_drops.is_empty(),"full bag leaves the wood on the ground")
	fixture_slots(loaded,slots)
	var wood=loaded._quantity("wood"); var saplings=loaded._quantity("peach_sapling")
	check(loaded.pick_ground_drops().get("ok",false) and loaded.view().ground_drops.is_empty(),"pick up the wood after making room")
	check(predicted>=8 and predicted<=12 and loaded._quantity("wood")==wood+predicted,"source wood drop stays fixed after failed collection")
	check(loaded._quantity("peach_sapling")==saplings+1,"a felled fruit tree also gives its sapling back (Stardew 1.6)")
	reject(loaded,"tree_chop",{"tree_id":id},"removed tree cannot pay twice")
	check(loaded.save_game(temp_root+"/chop_done.json").ok,"save removed tree and first wood acquisition")
	check(s.load_game(temp_root+"/chop_done.json").ok and s.view().trees.is_empty(),"wood provenance and removed tree reload")
	# 2026-11-15 照星露谷（主管定）：砍倒留树桩，按 tree_stump 那一行再用斧头砍掉才空出来，砍掉前这一格不能种、不能耕
	var stump: Dictionary=s.view().get("fruit_stumps",{}).get("orchard_01",{})
	check(stump.get("species","")=="peach" and int(stump.get("hits",-1))==0,"砍倒的果树原地留下桃树树桩，存读档还在")
	fixture_resources(s,int(s.view().money),[{"id":"peach_sapling","quantity":1,"quality":0}])
	goto(s,"farm",Map.orchard_center("orchard_01")+Vector2(0,16))
	reject(s,"tree_plant",{"plot_id":"orchard_01","species":"peach"},"树桩没砍掉不能再种")
	var stump_plot:String=Map.plot_id(Map.fruit_tile("orchard_01"))
	reject(s,"till",{"plot_id":stump_plot},"树桩上不能耕")
	reject(s,"clear_obstacle",{"plot_id":stump_plot,"tool_id":"pickaxe"},"树桩要用斧头")
	# 2026-11-16 五级：普通斧头砍树桩要 hits[0] 下，内部按血量累计。
	var need:int=int(WorldObjects.hits("tree_stump")[0]); var per:int=WorldObjects.power_of(WorldObjects.hits("tree_stump"),0)
	var wood_before=s._quantity("wood")
	for i in need-1: run(s,"clear_obstacle",{"plot_id":stump_plot,"tool_id":"axe"})
	check(int(s.view().fruit_stumps.orchard_01.hits)==(need-1)*per,"树桩砍了几下记在存档里")
	check(s.save_game(temp_root+"/stump_partial.json").ok and s.load_game(temp_root+"/stump_partial.json").ok and int(s.view().fruit_stumps.orchard_01.hits)==(need-1)*per,"砍到一半的树桩存读档还在")
	goto(s,"farm",Map.orchard_center("orchard_01")+Vector2(0,16))
	var last=run(s,"clear_obstacle",{"plot_id":stump_plot,"tool_id":"axe"})
	check(last.result.clearing.cleared and s.view().get("fruit_stumps",{}).is_empty(),"最后一下树桩没了")
	s.pick_ground_drops()
	var got:int=s._quantity("wood")-wood_before
	check(got>=3 and got<=5,"树桩掉 3～5 个木材（总表 tree_stump），这次 %d" % got)
	var replacement=plant(s)
	check(replacement!=id and s.view().trees[0].hp==120,"cleared orchard site accepts a new tree with a fresh identity")

func test_upgraded_axe_and_food() -> void:
	var s=new_session()
	# 2026-11-09 新物品：工具升级用铜锭；减体力的汤换成有“工具体力 -1”效果的菜（按表挑）。
	var soup=""
	for row in preload("res://runtime/game_config.gd").DISHES:
		if soup=="" and row[1]!=null and not row[4].is_empty() and row[4][0]=="tool_stamina": soup=str(row[0])
	fixture_resources(s,3000,[{"id":"copper_ore","quantity":5,"quality":0},{"id":soup,"quantity":1,"quality":0}])
	check(s.advance_time(180.0,false).ok,"workshop opening time")
	at_site(s,"laotie_blacksmith")
	run(s,"upgrade_tool",{"tool_id":"axe"})
	var id=plant(s)
	grow(s,id,10)
	run(s,"eat",{"item_id":soup,"quality":0})
	var stamina=int(s.view().stamina)
	# 2026-11-16 五级：铜斧砍果树 8 下（血量 120，每下 15）。
	for i in 7:run(s,"tree_chop",{"tree_id":id})
	check(s.view().trees[0].hp==15 and s.view().stamina==stamina-7,"copper axe does an eighth, soup discounts each use by one")
	run(s,"tree_chop",{"tree_id":id})
	check(s.view().trees.is_empty() and s.view().stamina==stamina-8,"copper axe fells tree in eight blows")

## 2026-11-15 照星露谷：刚种下的树苗斧头、锄头一下挖起、还回树苗，不掉木头；镐子挖不动；长过树苗那一段以后锄头也挖不动了。
func test_dig_up_sapling() -> void:
	var s=new_session();var id=plant(s)
	reject(s,"tree_chop",{"tree_id":id,"tool_id":"pickaxe"},"a pickaxe cannot dig up a fruit sapling")
	var wood=s._quantity("wood")
	var dug=run(s,"tree_chop",{"tree_id":id,"tool_id":"hoe"})
	check(dug.result.tree_chop.removed and dug.result.tree_chop.dug_up and s.view().trees.is_empty(),"a hoe digs up a freshly planted fruit sapling in one go")
	s.pick_ground_drops()
	check(s._quantity("peach_sapling")==1 and s._quantity("wood")==wood,"the sapling comes back and no wood drops")
	id=plant(s)
	var axed=run(s,"tree_chop",{"tree_id":id})
	check(axed.result.tree_chop.dug_up and s.view().trees.is_empty(),"an axe also digs up a freshly planted sapling (Stardew: growth stage 1 drops the sapling)")
	s.pick_ground_drops()
	id=plant(s)
	grow(s,id,10)
	reject(s,"tree_chop",{"tree_id":id,"tool_id":"hoe"},"a hoe cannot dig up a tree past the sapling stage")
	var hit=run(s,"tree_chop",{"tree_id":id})
	check(not hit.result.tree_chop.removed and int(s.view().trees[0].hp)==108,"past the sapling stage the axe chops it down blow by blow")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_chop();test_upgraded_axe_and_food();test_dig_up_sapling()
	print("Clear farm orchard chop: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
