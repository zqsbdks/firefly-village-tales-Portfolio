extends "res://tests/clear_farm/test_clear_farm_insect_roster.gd"
## 试炼之窟 (档案 §12): entry gate, floor layout, striking nodes, ladder, trials every ten floors.

const OldMine = preload("res://runtime/old_mine.gd")

## 草虫之坛供齐的夹具（省去捉四只虫；供虫本身见 test_altars）。2026-11-12 起试炼之窟修好山门就开，不再要祭坛。
func grass_altar(s) -> void:
	var doc=JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game["altars"]={str(Config.ALTARS[0][0]):Config.ALTARS[0][2].duplicate()}
	var candidate=s._ledger(); check(candidate.load_json(JSON.stringify(doc)).get("ok",false),"grass altar fixture"); s.ledger=candidate

func open_trial(s) -> void:
	ingredients(s,{"wood":20,"stone":15,"fiber":5},1000)
	at_temple(s); run(s,"temple_repair",{"id":"ruin_01"})
	grass_altar(s)

func at_old_mine(s) -> void:
	goto(s,Map.OLD_MINE_SITE.area,Vector2(Map.OLD_MINE_SITE.position[0],Map.OLD_MINE_SITE.position[1]))

func at_temple(s) -> void:
	goto(s,Map.TEMPLE_SITE.area,Vector2(Map.TEMPLE_SITE.position[0],Map.TEMPLE_SITE.position[1])+Vector2(0,12))

func test_mine() -> void:
	var s=new_session()
	at_temple(s)
	reject(s,"mine_enter",{"floor":1},"the cave is shut at first")
	ingredients(s,{"wood":20,"stone":15,"fiber":5},1000)
	at_temple(s)
	run(s,"temple_repair",{"id":"ruin_01"})
	# 2026-11-12 主管定：照档案 §2，修好山门就开试炼之窟，不再等草虫之坛。
	check(s.mine_status().open and s.mine_status().entries==[1],"修好山门就开探至试炼之窟第 1 层，不用先供祭坛")
	grass_altar(s); at_temple(s) # 本殿另要供齐草虫之坛（11-12 修复前置），后面修本殿用
	reject(s,"mine_enter",{"floor":5},"rest floors need a visit first")
	run(s,"mine_enter",{"floor":1})
	var status=s.mine_status()
	check(status.floor==1 and status.nodes.size()==20,"floor 1 has twenty nodes")
	var tier=Config.mine_tier(1)
	for node in status.nodes: check(tier.nodes.has(node.kind),"upper-tier node: "+node.kind)
	var layout=s._mine_layout(1,int(s._snapshot().mine.visit))
	check(layout.nodes[int(layout.ladder)]=="stone","the ladder hides under a stone")
	reject(s,"mine_descend",{},"no ladder yet")
	var stamina=int(s.view().stamina); var hits=0; var done={}
	while not done.get("result",{}).get("mine",{}).get("broken",false) and hits<10:
		done=run(s,"mine_hit",{"node":int(layout.ladder)}); hits+=1
	check(done.result.mine.ladder and int(s.view().stamina)==stamina-2*hits,"breaking the stone reveals the ladder at 2 stamina a strike")
	check(done.result.items.any(func(i):return i.id=="stone"),"a stone drops stone")
	reject(s,"mine_hit",{"node":int(layout.ladder)},"a broken node stays broken")
	run(s,"mine_descend",{})
	check(s.mine_status().floor==2 and s.mine_status().deepest==2 and s.mine_status().nodes.all(func(n):return not n.broken),"a fresh second floor")
	var file=temp_root+"/mine.json"
	check(s.save_game(file).ok,"save inside the cave")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(file).ok and loaded.mine_status().floor==2,"the cave run reloads")
	run(s,"mine_leave",{})
	check(s.mine_status().floor==0,"back on the surface")
	# Trials: jump the save to floor 10 with its ladder found (layout state is validated).
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(file)); var root=JSON.parse_string(envelope.payload)
	var mine=root.state.domains.game.mine
	var ten=s._mine_layout(10,7)
	mine.deepest=10; mine.floor=10; mine.visit=7; mine.broken={str(int(ten.ladder)):1}; mine.ladder=true  # 2026-11-16 普通石头各级 1 下
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	write_text(file,JSON.stringify(envelope))
	var deep=Session.new(); deep.configure_map("clear_farm")
	var deep_load=deep.load_game(file)
	check(deep_load.ok,"edited floor-10 save loads: "+str(deep_load))
	if not deep_load.ok: return
	check(deep.mine_status().trial=="trial_10" and deep.mine_status().entries==[1,5,10],"floor 10 shows its trial and rest floors")
	reject(deep,"mine_descend",{},"the trial must be won before going deeper")
	check(Config.TRAINERS.trial_10.team.size()==3 and Config.TRAINERS.trial_100.prize==10000,"source trial teams and final reward")
	check(not deep._trainer_rival("trial_10",2).is_empty(),"the crystal scorpion builds")
	var bad=mine.duplicate(true); bad.broken={str(int(ten.ladder)):99}
	check(not deep._valid_mine(bad),"impossible strike counts rejected")
	# Repairs gated by trial depth open once floor 10 is reached (本殿 needs 10).
	run(deep,"mine_leave",{})
	ingredients(deep,{"wood":200,"stone":200,"fiber":100,"quartz":3,"amber":2},5000)
	at_temple(deep)
	for id in ["ruin_02","ruin_03"]: run(deep,"temple_repair",{"id":id})
	# 2026-11-12 主线：本殿还要第 10 层考验者交出的木雕虫神像（MainStory.RUIN_NEEDS，暂定）；到了第 10 层没打赢也不能修。
	reject(deep,"temple_repair",{"id":"ruin_04"},"本殿 waits for the relic of the floor-10 trial")
	var relic_doc=JSON.parse_string(deep.ledger.to_json()); relic_doc.state.domains.game["trainers_beaten"]={"trial_10":1}
	var relic_ledger=deep._ledger(); check(relic_ledger.load_json(JSON.stringify(relic_doc)).get("ok",false),"trial relic fixture"); deep.ledger=relic_ledger
	run(deep,"temple_repair",{"id":"ruin_04"})
	reject(deep,"temple_repair",{"id":"ruin_05"},"西回廊 still needs limestone")
	# 铂级要到过试炼之窟 60 层；金级需黑川源藏 3 心心愿（档案 §11 老铁 4 星心愿，2026-11-09 接上）；1 心心愿后升级打八折。
	var smith=new_session()
	# 工具升级照档案 §11 用矿石（用户 2026-11-16 定五级）：铜、铁、金、铂矿石各 5 块，钱 2000、5000、12000、20000。
	check(Config.TOOL_LEVEL_NAMES==["普通","铜","铁","金","铂"] and Config.TOOL_UPGRADES.size()==4 and Config.TOOL_UPGRADES.map(func(r): return int(r[0]))==[2000,5000,12000,20000],"five tiers, four upgrades")
	check(Config.TOOL_UPGRADES.map(func(r): return str(r[1]))==[Config.item_id_by_name("铜矿石"),Config.item_id_by_name("铁矿石"),Config.item_id_by_name("金矿石"),Config.item_id_by_name("钛矿石")],"copper, iron, gold, titanium ore")
	ingredients(smith,{Config.item_id_by_name("铜矿石"):5,Config.item_id_by_name("铁矿石"):5,Config.item_id_by_name("金矿石"):5,Config.item_id_by_name("钛矿石"):5},80000)
	until(smith,560); at_site(smith,"laotie_blacksmith")
	for level in 2: run(smith,"upgrade_tool",{"tool_id":"pickaxe"})
	var ups=Config.TOOL_UPGRADES
	check(int(smith.view().money)==80000-int(ups[0][0])-int(ups[1][0]),"full price before the smith's wish")
	var no_gold: Dictionary=smith.command("upgrade_tool",{"tool_id":"pickaxe"})
	check(not no_gold.get("ok",false) and str(no_gold.get("error",""))=="gold_wish_required","gold waits for 黑川源藏's 3-heart wish")
	wishes_done(smith,"npc.kurokawa_genzo",[1,3])
	check(smith.view().wish_unlocks.gold_tools and smith.view().wish_unlocks.tool_discount,"his wishes open gold and the discount")
	var before_gold=int(smith.view().money)
	run(smith,"upgrade_tool",{"tool_id":"pickaxe"})
	check(smith._tool_level(smith._domains(smith._snapshot()),"pickaxe")==Config.GOLD_TOOL_LEVEL and int(smith.view().money)==before_gold-int(round(int(ups[2][0])*Config.TOOL_DISCOUNT)),"pickaxe reaches gold at 80%")
	reject(smith,"upgrade_tool",{"tool_id":"pickaxe"},"platinum waits for floor 60")
	# 档案 §11 锄头、水壶作用格（用户 2026-11-16 定，照星露谷）：1、一行 3、一行 5、3×3、3 宽 6 深。
	check([0,1,2,3,4].map(func(lv): return Config.tool_tiles(Vector2i(5,5),Vector2i(1,0),lv).size()+1)==[1,3,5,9,18],"hoe and can cover 1, 3, 5, 3×3, 6×3")
	check(Config.tool_tiles(Vector2i(5,5),Vector2i(1,0),2)[3]==Vector2i(9,5),"iron works five cells in a line")
	var square=Config.tool_tiles(Vector2i(5,5),Vector2i(0,1),3)
	check(square.size()==8 and Vector2i(4,7) in square and Vector2i(6,5) in square and not Vector2i(5,4) in square,"gold works the 3×3 in front")
	check(Vector2i(5,10) in Config.tool_tiles(Vector2i(5,5),Vector2i(0,1),4) and not Vector2i(5,11) in Config.tool_tiles(Vector2i(5,5),Vector2i(0,1),4),"platinum reaches six rows deep")
	# 2026-11-09 试炼之窟只有刻纹石和琥珀石（挖矿挪到九曲旧矿）。
	var drops=s._mine_drops(55,1,3,"amber_stone",s._domains(s._snapshot()))
	check(drops.size()==1 and drops[0].id=="amber","amber stones give amber")
	for floor_no in [1,40,99]: check(Config.mine_tier(floor_no).nodes.keys().all(func(k): return k in ["stone","amber_stone"]),"no ore in the trial cave: floor %d" % floor_no)

## 古虫复苏箱（用户 2026-11-09）：修好惊蛰宫宝物殿后学会；普通琥珀不再能复苏，要凑齐同一种远古虫的整套含虫碎块。
func test_incubator() -> void:
	var s=new_session()
	ingredients(s,{"glass_shard":4,"gold_ingot":1,"thunder_wood":10,"amber":1},0)
	home(s)
	reject(s,"craft",{"recipe_id":"incubator"},"the recipe is learned after the treasure hall repair")
	check(Config.UNLOCKS.get("incubator","")=="ruin_08","the treasure hall unlocks it")
	Session.unlock_all=true
	home(s); run(s,"craft",{"recipe_id":"incubator"})
	var tile=free_tile(s); var plot=Map.plot_id(tile)
	goto(s,"farm",Map.tile_center(tile))
	run(s,"machine_place",{"plot_id":plot,"item_id":"incubator"})
	reject(s,"machine_load",{"plot_id":plot,"item_id":"amber"},"plain amber no longer revives")
	var ant=RosterLife.ancient_id("琥珀蚁"); var set=RosterLife.amber_set(ant)
	check(set.size()==3 and RosterLife.amber_piece(set[0]).name=="琥珀蚁·头（含虫琥珀）","an amber ant comes in three pieces")
	reject(s,"amber_revive",{"plot_id":plot,"species":ant},"an incomplete set does not revive")
	var file=temp_root+"/incubator.json"
	check(s.save_game(file).ok,"save before the pieces")
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(file)); var root=JSON.parse_string(envelope.payload)
	var pieces={}
	for key in set: pieces[key]=1
	pieces[set[0]]=3
	root.state.domains.game["amber_pieces"]=pieces
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	write_text(file,JSON.stringify(envelope))
	s=Session.new(); s.configure_map("clear_farm")
	check(s.load_game(file).ok,"pieces load")
	var shelf=s.view().amber_pieces.filter(func(r): return r.species==ant)
	check(shelf.size()==1 and shelf[0].complete and int(shelf[0].parts["头"])==3,"the collection shows which ant pieces are in hand")
	reject(s,"amber_sell",{"piece":set[1],"quantity":1},"the last piece of a kind is kept")
	var money=int(s.view().money)
	run(s,"amber_sell",{"piece":set[0],"quantity":2})
	check(int(s.view().money)==money+2*int(Config.AMBER_PIECE_PRICE) and int(s._snapshot().amber_pieces[set[0]])==1,"duplicates sell")
	goto(s,"farm",Map.tile_center(tile))
	run(s,"amber_revive",{"plot_id":plot,"species":ant})
	check(not s._snapshot().has("amber_pieces"),"the set goes into the box")
	for night in 4:
		home(s); run(s,"sleep")
	goto(s,"farm",Map.tile_center(tile))
	reject(s,"machine_collect",{"plot_id":plot},"reviving takes five days")
	home(s); run(s,"sleep"); goto(s,"farm",Map.tile_center(tile))
	var done=run(s,"machine_collect",{"plot_id":plot})
	check(done.result.get("revived",{}).get("species","")==ant and s._snapshot().insect_ecology.origins[done.result.insect_id].kind=="restored","the ant whose set went in wakes up")
	var saved=s.save_game(file)
	check(saved.ok,"save after revival "+str(saved.get("error","")))
	var again=Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok,"revived insect re-validates on load")
	var bad=JSON.parse_string(s.ledger.to_json()).state.domains.game
	bad.insect_ecology.origins[done.result.insect_id].species=RosterLife.ancient_id("原蜚蠊")
	check(not RosterLife.valid_state(bad.insect_ecology,bad.insects,bad.capture,s._save_id,int(s.view().day)),"a forged revived species is rejected")
	check(RosterLife.dig_piece(1,[0.05,0.5,0.5])!="" and RosterLife.dig_piece(1,[0.2,0.5,0.5])=="" and RosterLife.dig_piece(100,[0.2,0.5,0.5])!="","pieces get commoner deeper")
	# 2026-11-11 第三版名单：远古虫 8 种都在物品表里（古马陆、巨型古跳蚤、奇虾不再是占位）。
	check(RosterLife.ancient_weights().size()==8 and RosterLife.ANCIENT_PIECES.size()==8 and RosterLife.NEW_ANCIENTS.is_empty(),"eight ancient insects")
	for name in RosterLife.ANCIENT_PIECES:
		var meta=RosterLife.metadata(RosterLife.ancient_id(name))
		check(meta.get("ancient",false) and meta.name==name and RosterLife.core_config().species_data.has(RosterLife.ancient_id(name)),"ancient in the table "+name)
	Session.unlock_all=false

func test_lamp() -> void:
	var s=new_session()
	# 2026-11-12 开局与玩法解锁：诱虫灯改成捕虫 1 级才会，开局做不了；这里直接给一盏接着测。
	ingredients(s,{"bamboo_pole":10,"glass_shard":1,Config.item_id_by_name("矿灯油"):1,"lure_lamp":1},0)
	home(s); reject(s,"craft",{"recipe_id":"lure_lamp"},"the lure lamp waits for catching level 1")
	check(s._quantity("lure_lamp")==1,"one lure lamp to place")
	goto(s,"home",Vector2(160,120))
	reject(s,"lamp_place",{},"no lamps indoors (2026-11-05 lamps go on the farm until wild maps return)")
	while int(s.view().day)<29:
		home(s); run(s,"sleep")
	var spot=Map.tile_center(free_tile(s))
	goto(s,"farm",spot)
	var placed=run(s,"lamp_place",{})
	var id=str(placed.result.lamp_id)
	check(s.view().lamps.size()==1 and s.view().lamps[0].insects.all(func(b):return b.species==""),"no insects before 19:00")
	reject(s,"lamp_catch",{"lamp_id":id,"slot":0},"lamps work at night")
	while int(s.view().minute)<1150: check(s.advance_time(10.0,false).ok,"advance to night")
	goto(s,"farm",spot)
	var bugs=s.view().lamps[0].insects
	# 2026-11-05 森林删了，农场没有诱虫灯能招的虫：夜里两个位子都空着，照样能网一次（网不到东西）；灯下有虫等有野外地图再测。
	# 2026-11-09 新虫：农场夜里也有趋光的虫（会“诱虫灯”捉法的）；空位照样能网一次。
	check(bugs.size()==2 and bugs.all(func(b):return b.species=="" or "lamp" in RosterLife.metadata(b.species).capture_methods),"only light-lovers come to the lamp")
	var before=s._snapshot().insects.bugs.size()
	var done=run(s,"lamp_catch",{"lamp_id":id,"slot":0})
	check(done.result.has("found_insect")==(s._snapshot().insects.bugs.size()==before+1),"a netted insect joins the box")
	reject(s,"lamp_catch",{"lamp_id":id,"slot":0},"each insect once a night")
	var file=temp_root+"/lamp.json"
	check(s.save_game(file).ok,"save with a lamp")
	var again=Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok,"lamp and its catch re-validate on load")
	run(s,"lamp_take",{"lamp_id":id})
	check(s._quantity("lure_lamp")==1 and s.view().lamps.is_empty(),"the lamp can be taken back")

func test_leaves() -> void:
	var s=new_session(); var day=int(s.view().day)
	var piles=s.view().leaf_piles
	# 2026-11-09 正式地图的林子接上了树，蝉时雨森林、千年杉林每天各 3 堆；2026-11-15 虫表写了能翻落叶的图都有（没有野树的图按登记的点）。
	check(piles.size()==s._leaf_piles_today(day).size() and piles.size()>6 and piles.filter(func(p): return p.area=="cicada_forest").size()==3,"leaf piles on every map the table lists, three in each forest")
	if piles.is_empty(): return
	var target=""
	for pile in piles:
		var place=s._leaf_pile(pile.id)
		# 2026-11-15 起虫按图鉴时段和天气出（会话 _found_species 把关），挑此刻真翻得出虫的那堆。
		if target=="" and s._found_species("leaves",pile.area,day,pile.id,s._domains_for_tick())!="" and World.walkable(pile.area,place.position): target=pile.id
	check(target!="","a leaf pile hides an insect today")
	if target=="": return
	var place=s._leaf_pile(target)
	goto(s,place.area,place.position)
	var done=run(s,"leaves_search",{"pile_id":target})
	# 第 8 步（用户 2026-11-09）：落叶堆改进近景，翻开露出虫再点。
	check(done.result.has("revealed"),"the leaves reveal an insect in close-up")
	var caught=run(s,"investigate_catch",{})
	check(caught.result.has("found_insect") and s._snapshot().insects.bugs.has(caught.result.insect_id),"the insect in the leaves is taken")
	reject(s,"leaves_search",{"pile_id":target},"each pile once a day")
	var file=temp_root+"/leaves.json"
	check(s.save_game(file).ok,"save after the leaves")
	var again=Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok and not again.view().leaf_piles.filter(func(p):return p.id==target)[0].available,"leaf search reloads")

func test_hail() -> void:
	var s=new_session(); var clock=s._domains(s._snapshot()).clock; var hail_day=-1
	for day in range(1,60):
		if hail_day<0 and clock._weather_for(day)=="hail": hail_day=day
	check(hail_day>0,"a hail day comes within two seasons")
	if hail_day<0: return
	var tile=free_tile(s); var plot=Map.plot_id(tile)
	goto(s,"farm",Map.tile_center(tile))
	run(s,"till",{"plot_id":plot})
	while int(s.view().day)<hail_day:
		home(s); run(s,"sleep")
	home(s)
	var night=run(s,"sleep")
	check(night.result.has("hail_damage") and night.result.hail_damage is Array,"a hail night reports crop damage")

func test_rare_egg() -> void:
	var s=new_session()
	ingredients(s,{"wood":30,"stone":10,"fiber":10,"rare_egg":1},0)
	home(s); run(s,"craft",{"recipe_id":"breeding_box"})
	var tile=free_tile(s); var plot=Map.plot_id(tile)
	goto(s,"farm",Map.tile_center(tile))
	run(s,"machine_place",{"plot_id":plot,"item_id":"breeding_box"})
	run(s,"machine_load",{"plot_id":plot,"item_id":"rare_egg"})
	var loaded_day=int(s.view().day)
	for night in 3:
		home(s); run(s,"sleep")
	goto(s,"farm",Map.tile_center(tile))
	var done=run(s,"machine_collect",{"plot_id":plot})
	var species=done.result.get("revived",{}).get("species","")
	check(species==RosterLife.hatched_species(s._save_id,plot,loaded_day) and int(RosterLife.metadata(species).stars) in [2,3,4],"a rare egg hatches a 2-4 star insect after 3 days")
	check(s._snapshot().insect_ecology.origins[done.result.insect_id].kind=="hatched","hatching recorded")
	var file=temp_root+"/egg.json"
	check(s.save_game(file).ok,"save after hatching")
	var again=Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok,"hatched insect re-validates on load")

func test_insect_xp() -> void:
	check(RosterInsects.xp_for_level(2)==20 and RosterInsects.level_for_xp(199)==4 and RosterInsects.level_for_xp(200)==5 and RosterInsects.level_for_xp(999999)==10,"level curve 10×L×(L−1), cap 10")
	var s=new_session(); var bug=""
	for attempt in 6:
		for point in s.view().capture_points:
			if bug=="" and point.available:
				goto(s,point.area,Map.capture_spot(point.id))
				var got=s.command("capture",{"point_id":point.id})
				if got.get("ok",false) and got.result.has("insect_id") and s._snapshot().insects.bugs[got.result.insect_id].adult: bug=got.result.insect_id
		if bug!="": break
		home(s); run(s,"sleep")
	check(bug!="","caught an insect to train")
	if bug=="": return
	at_site(s,"ahu_insect_shop")
	var gained=0
	for round in 6:
		var done=fight(s,bug,"amin")
		if not done.get("ok",false): break
		gained+=int(done.result.get("insect_xp",{}).get("gained",0))
	var trained=s._snapshot().insects.bugs.get(bug,{})
	check(gained==0 or (int(trained.get("xp",0))==gained and int(trained.level)==RosterInsects.level_for_xp(gained)),"wins add experience and levels")
	var file=temp_root+"/xp.json"
	check(s.save_game(file).ok,"save a trained insect")
	var again=Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok,"a levelled insect re-validates on load")
	var bad=JSON.parse_string(s.ledger.to_json()).state.domains.game
	if bad.insects.bugs[bug].has("xp"):
		bad.insects.bugs[bug].level=int(bad.insects.bugs[bug].level)+1
		check(not RosterLife.valid_state(bad.insect_ecology,bad.insects,bad.capture,s._save_id,int(s.view().day)),"a level that does not match its experience is rejected")

func test_skills() -> void:
	check(RosterLife.SKILLS.size()==35,"twenty-one source active skills plus fourteen ancient ones (eight new ancients, 2026-11-10)")
	# 2026-11-10 新虫按斗虫招表逐种分招（runtime/battle_skills.gd 的 SPECIES）学，按表里的顺序随等级学会。
	var pillbug=RosterLife.Catalog.species_id("鼠妇"); var mantis=RosterLife.Catalog.species_id("螳螂")
	check(RosterLife.skills_for(pillbug,1).size()==1 and RosterLife.skills_for(pillbug,1)[0]=="撞击","a level-1 pill bug knows its first table skill")
	var deep=RosterLife.skills_for(mantis,10)
	check(deep.size()<=4 and not deep.is_empty() and deep.all(func(n):return n in RosterLife.BattleSkills.SPECIES["螳螂"]),"at most four, all from the mantis's own move list")
	for name in RosterLife.SKILLS:
		var arena=load("res://core/battle_arena.gd")
		var actor={"id":"a","element":"甲","stats":{"血量":50,"攻击":10,"防御":10,"耐久":10,"速度":10,"敏捷":10},"affection":0,"passive":"none","skills":RosterLife.battle_skills([name])}
		check(arena.validate_actor(actor)=="","battle core accepts skill "+name)
	var s=new_session()
	check(not s._trainer_rival("trial_10",0).actor.skills.is_empty(),"trial rivals fight with their skills")

## 心愿（2026-11-07）：白村长的五个心愿随旧角色一起删了；56 人的 370 个心愿照原件文字，要交的东西暂定（木材、石头、纤维各 1 个）。
## 好感到心愿星就停住，交了东西才往上走（多出的好感存着）。
func test_wish() -> void:
	var s=new_session()
	ingredients(s,{"turnip":16,"wood":3,"stone":3,"fiber":15,"rope":2},1000)
	var id="npc.fujino_sohei"
	for day in 8:
		while int(s.view().minute)<600: s.advance_time(10.0,false)  # 2026-11-22 新稿村长 6:30 起床、8:30 到村务所
		var m=_villager(s,id); goto(s,str(m.area),Vector2(m.position[0],m.position[1]))
		run(s,"talk",{"npc_id":id})
		if int(s.view().social[id].stars)<1: run(s,"gift",{"npc_id":id,"item_id":"turnip","quality":0})
		home(s); run(s,"sleep")
	var status=s.view().social[id]
	check(int(status.stars)==1 and int(status.npc.points)==100,"friendship stops at the 1-heart wish: "+str(status.npc.points))
	while int(s.view().minute)<600: s.advance_time(10.0,false)  # 2026-11-22 新稿村长 6:30 起床
	var m=_villager(s,id); goto(s,str(m.area),Vector2(m.position[0],m.position[1]))
	reject(s,"wish_complete",{"npc_id":id,"star":3},"the 3-heart wish is not open yet")
	var need: Dictionary=Session.Config.social().npcs[id].wishes["1"]
	var money=int(s.view().money)
	# 2026-11-11（主管定，文本检查第 2 条甲方案）：藤野宗平 1 心“手账·整理”原件是请玩家给建议，改回商量类、不交东西；谢礼照档案白村长 2 星心愿给 500G。
	check(need=={"wish_talk":1} and str(Session.Config.WISH_INFO[id]["1"][0])!="","the mayor's first wish is a talk wish: "+str(need))
	run(s,"wish_complete",{"npc_id":id,"star":1})
	check(int(s.view().money)==money+500 and int(s.view().social[id].npc.points)>100,"answering it pays 500G and lets the banked friendship flow on")
	reject(s,"wish_complete",{"npc_id":id,"star":1},"a wish is done once")
	var file=temp_root+"/wish.json"
	check(s.save_game(file).ok,"save after a wish")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(file).ok and loaded.view().social[id].npc.wishes.size()==1,"the wish re-validates on load")

func _villager(s, id: String) -> Dictionary:
	for c in s.live_characters():
		if str(c.id)==id: return c
	return {}

## 传艺 was removed (用户 2026-11-01): the command no longer exists.
func test_teaching() -> void:
	var s=new_session()
	reject(s,"teach_start",{"plot_id":"x","insect_a":"a","insect_b":"b"},"teaching is gone")

## 档案 §19 委托板: two or three requests a day at the square board, taken once, finished within 3 days.
func test_board() -> void:
	var s=new_session(); run(s,"sleep")
	var board=s.view().board
	check(board.size()>=2 and board.size()<=3,"two or three requests today")
	var request=board[0]; var id=str(request.id)
	reject(s,"quest_accept",{"quest_id":id},"requests are taken at the notice board")
	goto(s,Map.ORDER_BOARD.area,Vector2(Map.ORDER_BOARD.position[0],Map.ORDER_BOARD.position[1])+Vector2(0,12))
	var off_board: Array=Session.Config.board_quests().keys().filter(func(key): return not s._board_today(int(s.view().day)).has(key))
	reject(s,"quest_accept",{"quest_id":off_board[0]},"只能接当天贴出的委托")
	var taken=run(s,"quest_accept",{"quest_id":id})
	check(s.view().board[0].taken,"the board shows it as taken")
	reject(s,"quest_accept",{"quest_id":id},"each request is taken once")
	var item=str(request.needs.keys()[0]); var n=int(request.needs[item])
	ingredients(s,{item:n},0)
	var instance=str(taken.result.instance_id); var before=int(s.view().money)
	run(s,"quest_deliver",{"instance_id":instance,"item_id":item,"quantity":n})
	run(s,"quest_claim",{"instance_id":instance})
	check(int(s.view().money)==before+int(request.reward.money),"the reward is paid")
	var file=temp_root+"/board.json"
	check(s.save_game(file).ok,"save after a board request")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(file).ok,"board requests re-validate on load")
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(file))
	var payload=JSON.parse_string(envelope.payload)
	var game: Dictionary=payload.state.domains.game
	var progress: Dictionary=game.progression.progress
	var current: Dictionary=s._progression_runtime(str(game.progression.save_id)).runtime._load(game.progression)
	check(current.ok,"读取现行委托进度，准备检查点迁移夹具")
	var folded: Dictionary=current.progress.prepare_checkpoint(int(progress.revision),int(progress.committed_seq)-1)
	check(folded.ok and folded.candidate.checkpoint.view.quests.has(instance),"接取和交付进入检查点，尾部保留领奖事件")
	var rewritten := false
	for entry in progress.tail:
		var event: Dictionary=entry.envelope.event
		if event.get("action")=="accept" and event.get("instance")==instance:
			event.id="board_0_0_0"
			rewritten=true
	check(rewritten,"旧委托夹具包含待迁移的接取与交付、领奖记录")
	game.erase("board_revision")
	game.progression.config_hash="旧进度指纹"
	progress.config_hash="旧进度规则指纹"
	envelope.config_hash=Session.INTERIOR_BATCH_FOUR_HASH
	envelope.payload=JSON.stringify(payload)
	envelope.checksum=envelope.payload.sha256_text()
	write_text(file,JSON.stringify(envelope))
	var legacy=Session.new(); legacy.configure_map("clear_farm")
	var migrated: Dictionary=legacy.load_game(file)
	check(migrated.ok,"旧编号委托存档能迁移：%s" % str(migrated))
	if migrated.ok:
		check(not legacy._progress_view_now().quests.has(instance) and int(legacy.view().money)==int(loaded.view().money),"只去掉旧委托，已入账的报酬保留")
		check(legacy.save_game(file).ok,"迁移后的存档能续存")
	var newer: Dictionary=folded.candidate
	var checkpoint: Dictionary=newer.checkpoint
	checkpoint.view.quests[instance].id="board_retired_example_0_0"
	newer.checkpoint=current.progress.make_checkpoint(int(checkpoint.through_seq),int(checkpoint.generation),checkpoint.view)
	newer.config_hash="上批委托规则指纹"
	game.progression.progress=newer
	game["board_revision"]="a".repeat(64)
	envelope.config_hash=s._save_fingerprint()
	envelope.payload=JSON.stringify(payload)
	envelope.checksum=envelope.payload.sha256_text()
	var refreshed_file=temp_root+"/board_refreshed.json"
	write_text(refreshed_file,JSON.stringify(envelope))
	var refreshed=Session.new(); refreshed.configure_map("clear_farm")
	var recovered: Dictionary=refreshed.load_game(refreshed_file)
	check(recovered.ok and not refreshed._progress_view_now().quests.has(instance) and int(refreshed.view().money)==int(loaded.view().money),"替换稿表后可读档，检查点中的退役委托清掉：%s" % str(recovered))

## 委托板的畜产品看玩家有没有这种动物（2026-11-11 主管定）：没有鸡不抽鸡蛋、没有牛不抽牛奶、没有羊不抽羊毛；
## 当天买的动物从第二天起才算（这一天的板第一次算出来就定了）。
func test_board_animals() -> void:
	check(Session.Config.board_animal("egg")=="chicken" and Session.Config.board_animal("milk")=="cow" and Session.Config.board_animal("wool")=="sheep" and Session.Config.board_animal("turnip")=="","鸡蛋、牛奶、羊毛对上鸡、牛、羊，作物不要动物")
	var s=new_session()
	var products={"egg":"chicken","milk":"cow","wool":"sheep"}
	var seen={"none":{},"chicken":{},"all":{}}
	for day in range(1,113):
		for setup in [["none",[]],["chicken",["chicken"]],["all",["chicken","cow","sheep"]]]:
			for id in s._board_today_pick(day,setup[1]):
				for item in Session.Config.board_quests()[id].def.needs:
					if products.has(item): seen[setup[0]][item]=true
	check(seen.none.is_empty(),"没有动物的一年里不出鸡蛋、牛奶、羊毛：%s" % str(seen.none.keys()))
	check(seen.chicken.keys()==["egg"],"只有鸡就只出鸡蛋：%s" % str(seen.chicken.keys()))
	# 只查委托表里真有的畜产品（2026-11-22 新稿没有羊毛委托）。
	var listed={}
	for id in Session.Config.board_quests():
		for item in Session.Config.board_quests()[id].def.needs:
			if products.has(item): listed[item]=true
	check(not listed.is_empty() and seen.all.size()==listed.size(),"鸡牛羊都有，表里有的畜产品都会出：%s / %s" % [str(seen.all.keys()),str(listed.keys())])
	# 会话里：新档没有动物；第一天先看了板，买了鸡当天不变，第二天起算上鸡。
	ingredients(s,{},5000)
	var day=int(s.view().day)
	check(s._board_species(null).is_empty() and s.view().board.size()>=2,"新档牧场里没有动物")
	var before=s._board_today(day)
	until(s,540);at_site(s,"suhe_ranch")
	run(s,"animal_buy",{"species":"chicken"})
	check(s._board_species(null)==["chicken"] and s._board_today(day)==before,"买了鸡，这一天的板不变")
	home(s);run(s,"sleep")
	var next=int(s.view().day)
	check(s._board_today(next)==s._board_today_pick(next,["chicken"]),"第二天的板按有鸡来抽")

## 档案 §17: finishing a request raises the client's friendship (+30, rush +50)；2026-11-07 起好感给委托人自己，原白村长的委托由村长藤野宗平发。
func test_board_friendship() -> void:
	# 委托人取表里第一位发布人（2026-11-22 新稿起村长不发告示板委托）。
	var client=str(Session.Config.board_requests()[0].npc)
	var s=new_session(); var request={}
	for day in 30:
		run(s,"sleep")
		for entry in s.view().board:
			if request.is_empty() and str(entry.npc)==client: request=entry
		if not request.is_empty(): break
	check(not request.is_empty(),"a request from %s appears within a month" % client)
	if request.is_empty(): return
	goto(s,Map.ORDER_BOARD.area,Vector2(Map.ORDER_BOARD.position[0],Map.ORDER_BOARD.position[1])+Vector2(0,12))
	var taken=run(s,"quest_accept",{"quest_id":str(request.id)})
	var item=str(request.needs.keys()[0]); var n=int(request.needs[item])
	ingredients(s,{item:n},0)
	var instance=str(taken.result.instance_id); var before=int(s.view().social[client].npc.points)
	run(s,"quest_deliver",{"instance_id":instance,"item_id":item,"quantity":n})
	var done=run(s,"quest_claim",{"instance_id":instance})
	var gain=50 if request.rush else 30
	check(int(s.view().social[client].npc.points)==before+gain and int(done.result.friendship.gain)==gain,"%s friendship +%d" % [client,gain])
	var file=temp_root+"/board_friend.json"
	check(s.save_game(file).ok,"save after the request")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(file).ok and int(loaded.view().social[client].npc.points)==before+gain,"friendship kept on load")

## 档案 §19 祭坛: offer one insect of each listed species; a full altar's blessing applies.
func test_altars() -> void:
	var s=new_session(); var offer={}
	for attempt in 10:
		for point in s.view().capture_points:
			if not point.available or s.view().stamina<5: continue
			goto(s,point.area,Map.capture_spot(point.id))
			s.command("capture",{"point_id":point.id})
		for bug in s.view().insects:
			for altar in s.view().altars:
				if offer.is_empty() and str(bug.name) in altar.species: offer={"altar":altar.id,"insect":bug.id,"name":str(bug.name)}
		if not offer.is_empty(): break
		home(s); run(s,"sleep")
	check(not offer.is_empty(),"a caught insect is wanted at an altar")
	if offer.is_empty(): return
	at_temple(s)
	reject(s,"altar_offer",{"altar_id":offer.altar,"insect_id":offer.insect},"altars open with the temple gate")
	ingredients(s,{"wood":20,"stone":15,"fiber":5},1000)
	at_temple(s); run(s,"temple_repair",{"id":"ruin_01"})
	var wrong="night" if offer.altar!="night" else "grass"
	if not offer.name in Config.ALTARS.filter(func(r): return r[0]==wrong)[0][2]: reject(s,"altar_offer",{"altar_id":wrong,"insect_id":offer.insect},"other altars do not want it")
	var done=run(s,"altar_offer",{"altar_id":offer.altar,"insect_id":offer.insect})
	check(not s._snapshot().insects.bugs.has(offer.insect) and not s._snapshot().insect_ecology.origins.has(offer.insect),"the offered insect leaves the box")
	check(s.view().altars.filter(func(a): return a.id==offer.altar)[0].offered==[offer.name] and not done.result.altar.complete,"the altar records the species")
	var file=temp_root+"/altar.json"
	check(s.save_game(file).ok,"save after an offering")
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(file)); var root=JSON.parse_string(envelope.payload)
	root.state.domains.game.altars["grass"]=Config.ALTARS[0][2].duplicate()
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	write_text(file,JSON.stringify(envelope))
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(file).ok and loaded._altar_done(loaded._snapshot(),"grass"),"a full altar loads and its blessing is on")
	check(loaded.view().altars[0].complete,"the temple shows the blessing")
	root.state.domains.game.altars["grass"]=["蚂蚁","蚂蚁"]
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	write_text(file,JSON.stringify(envelope))
	var forged=Session.new(); forged.configure_map("clear_farm")
	var refused=forged.load_game(file)
	check(not refused.get("ok",false) and str(refused.get("error",""))=="invalid_altars","a forged altar record is rejected: "+str(refused.get("error","")))

## 交付处是店铺就走到店门口，是日程点位就走到点位上（2026-11-22 新稿的小事多数交到点位）。
func at_errand_site(s, errand: Dictionary) -> void:
	if str(errand.site)=="":
		goto(s,str(errand.hand_in.area),Vector2(errand.hand_in.x,errand.hand_in.y)); return
	var site=Map.SITES[str(errand.site)]
	for offset in [Vector2(0,14),Vector2(0,36),Vector2(0,-36),Vector2(36,0),Vector2(-36,0),Vector2(30,30)]:
		var at=Vector2(site.position[0],site.position[1])+offset
		if World.walkable(site.area,at): goto(s,site.area,at); return

## 档案 §25 每日街坊小事: one errand on some mornings; find it (or bring materials), hand it in at the shop.
func test_errands() -> void:
	var s=new_session(); var found={}; var delivered={}
	for day in 40:
		run(s,"sleep")
		var errand=s.view().errand
		if errand.is_empty(): continue
		if errand.has("find") and found.is_empty():
			found=errand
			reject(s,"errand_complete",{},"nothing to hand back before it is found")
			goto(s,str(errand.find.area),Vector2(errand.find.x,errand.find.y))
			run(s,"errand_search",{})
			check(s.view().errand.found,"the lost thing is found")
			reject(s,"errand_search",{},"found once")
			at_errand_site(s,errand)
			var money=int(s.view().money)
			var client=str(errand.npc)
			var liked=int(s.view().social[client].npc.points)
			run(s,"errand_complete",{})
			check(int(s.view().money)==money+100 and s.view().errand.done,"handed back for 100 G")
			check(int(s.view().social[client].npc.points)==liked+25,"档案 §25：委托人好感 +25（2026-11-09）")
			reject(s,"errand_complete",{},"paid once")
			var file=temp_root+"/errand.json"
			check(s.save_game(file).ok,"save after an errand")
			var loaded=Session.new(); loaded.configure_map("clear_farm")
			check(loaded.load_game(file).ok and loaded.view().errand.done,"the errand record re-validates on load")
		elif not errand.has("find") and delivered.is_empty():
			delivered=errand
			at_errand_site(s,errand)
			reject(s,"errand_complete",{},"the materials are needed")
			ingredients(s,errand.items,500)
			at_errand_site(s,errand)
			run(s,"errand_complete",{})
			for item in errand.items: check(s._quantity(item)==0,"materials handed over: "+str(item))
		if not found.is_empty() and not delivered.is_empty(): break
		home(s)
	check(not found.is_empty() and not delivered.is_empty(),"both kinds of errand appear within forty days")

func test_named_errand_points() -> void:
	var table: Dictionary=Config.RuleTables.doc(Config.STREET_ERRANDS_PATH)
	var saved_rows: Array=table.errands
	table.errands=[{"id":"test_named_points","npc":"npc.matsubara_rio","title":"点位验收","clue":"点位验收","kind":"find",
		"place":"farm/院子","hand_in":"shop_street/告示板前","seasons":["spring"]}]
	Config._street_errands_cache=null
	var s=new_session()
	for day in range(2,29):
		run(s,"sleep")
		if not s.view().errand.is_empty(): break
	var errand: Dictionary=s.view().errand
	check(not errand.is_empty(),"春季能抽到找东西小事")
	if not errand.is_empty():
		var point: Dictionary=s.Village.place("farm/院子")
		var hand: Dictionary=s.Village.place("shop_street/告示板前")
		check(errand.find.area==point.area and [errand.find.x,errand.find.y]==point.at,"按日程点位定位失物")
		check(errand.site=="" and errand.hand_in.area==hand.area and [errand.hand_in.x,errand.hand_in.y]==hand.at,"按日程点位定位交付处")
		goto(s,point.area,Vector2(point.at[0],point.at[1]))
		run(s,"errand_search",{})
		reject(s,"errand_complete",{},"搜到后仍须走到交付点")
		goto(s,hand.area,Vector2(hand.at[0],hand.at[1]))
		var result=run(s,"errand_complete",{})
		check(s.view().errand.done and result.result.friendship.npc_id==errand.npc,"交给点位时好感归表中的村民")
	var domains: Dictionary=s._domains(s._snapshot())
	check(range(29,57).all(func(day): return s._errand_today(domains,day)==""),"夏季无符合季节的条目，抽取返回空")
	table.errands=saved_rows
	Config._street_errands_cache=null

## 九曲旧矿（2026-11-09）：矿口在九曲山道，60 层，每段开始出升下一级工具的矿石，镐子不够敲不动。
func test_old_mine() -> void:
	var s=new_session()
	check(World.walkable(Map.OLD_MINE_SITE.area,Vector2(Map.OLD_MINE_SITE.position[0],Map.OLD_MINE_SITE.position[1])),"the mine mouth stands on walkable ground")
	reject(s,"old_mine_enter",{"floor":1},"enter at the mine mouth")
	at_old_mine(s)
	reject(s,"old_mine_enter",{"floor":5},"rest floors need a visit first")
	run(s,"old_mine_enter",{"floor":1})
	var status=s.old_mine_status()
	check(status.floor==1 and status.nodes.size()==20 and status.title=="九曲旧矿","floor 1 has twenty nodes")
	check(status.nodes.all(func(n): return OldMine.SEGMENTS[0].nodes.has(n.kind)),"first segment nodes only")
	var layout=s._old_mine_layout(1,int(s._snapshot().old_mine.visit))
	check(layout.nodes[int(layout.ladder)]=="stone","the ladder hides under a stone")
	var done={}; var hits=0
	while not done.get("result",{}).get("mine",{}).get("broken",false) and hits<10:
		done=run(s,"old_mine_hit",{"node":int(layout.ladder)}); hits+=1
	check(done.result.mine.ladder and done.result.items.any(func(i): return i.id=="stone"),"breaking the stone shows the ladder")
	run(s,"old_mine_descend",{})
	check(s.old_mine_status().floor==2 and s.old_mine_status().deepest==2,"down to floor 2")
	var file=temp_root+"/old_mine.json"
	check(s.save_game(file).ok,"save in the old mine")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(file).ok and loaded.old_mine_status().floor==2,"the old mine run reloads")
	run(s,"old_mine_leave",{})
	check(s.old_mine_status().floor==0 and s.mine_status().floor==0,"back at the mine mouth; the trial cave is untouched")
	for k in range(1,7):
		var rule=OldMine.rule("ore%d" % k)
		# 2026-11-16 五级：门槛照原七级按银→铁、钨→金归并（mine_rules.json 的 ore_hits）。
		check(int(rule.level)==[0,1,2,2,3,3][k-1] and OldMine.ore_id(k)==Config.tool_ore(k) and OldMine.ore_id(k)!="","ore %d is the tool chain's ore and needs pickaxe %d" % [k,[0,1,2,2,3,3][k-1]])
	var roll=func(_salt: String) -> float: return 0.4
	var ore=OldMine.drops("ore3",25,roll,{"mining":0})
	check(ore[0].id==Config.tool_ore(3) and int(ore[0].quantity)>=1,"an ore node drops its ore")
	var gem=OldMine.drops("gem",55,roll,{})
	check(gem.size()==1 and Config.items().has(gem[0].id),"gems resolve to registered items")
	# 2026-11-09 新物品表没有石灰岩，惊蛰宫西回廊、钟楼改要冰洲石（calcite）、黄铁矿（pyrite）：第一段就挖得到。
	check(OldMine.mineral_pool(5).has("calcite") and OldMine.mineral_pool(5).has("pyrite"),"the top segment yields the shrine's minerals")
	check(OldMine.drops("geode",5,func(_salt): return 0.5,{}).size()>=1,"geodes give minerals")
	check(OldMine.segment(60).name=="紫晶层" and OldMine.FLOORS==60,"sixty floors in six segments")

func _initialize() -> void:
	# 2026-11-03 地图上已去掉可破坏、可拾取的点；这里临时放回删除前的点位，继续检验这些系统的规则。
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_mine();test_incubator();test_lamp();test_leaves();test_hail();test_rare_egg();test_insect_xp();test_skills();test_wish();test_teaching();test_board();test_board_animals();test_board_friendship();test_altars();test_errands();test_named_errand_points();test_old_mine()
	print("Clear farm mine: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

## 用户 2026-11-16 定七级改五级：旧档（没有 tool_tiers 记号）读档时银降成铁、钨降成金，其余对应好；再升级一次不变。
func test_tool_tiers_migration() -> void:
	var s=new_session()
	var doc=JSON.parse_string(s.ledger.to_json())
	var game: Dictionary=doc.state.domains[s.NS]
	check(int(game.get("tool_tiers",0))==5,"new saves carry the five-tier mark")
	game.erase("tool_tiers")
	game.production.tools.hoe=3; game.production.tools.watering_can=6; game.production.tools.axe=5; game.production.tools.pickaxe=4; game.production.tools.net=1
	var up: Dictionary=s._upgrade_clear_save(JSON.stringify(doc))
	check(up.get("ok",false),"old seven-tier save upgrades")
	var after: Dictionary=JSON.parse_string(up.payload).state.domains[s.NS]
	var tools: Dictionary=after.production.tools
	check(int(tools.hoe)==2 and int(tools.watering_can)==4 and int(tools.axe)==3 and int(tools.pickaxe)==3 and int(tools.net)==1,"silver→iron, gold→gold, tungsten→gold, titanium→titanium, copper stays: %s" % [tools])
	check(int(after.get("tool_tiers",0))==5,"migrated save is marked")
	var again: Dictionary=s._upgrade_clear_save(up.payload)
	check(again.ok and JSON.parse_string(again.payload).state.domains[s.NS].production.tools==after.production.tools,"migrating twice changes nothing")
	check(s._water_capacity(s._domains(s._snapshot()))==20,"ordinary watering can holds 20")
