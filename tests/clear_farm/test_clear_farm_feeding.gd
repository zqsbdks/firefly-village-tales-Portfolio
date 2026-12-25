extends "res://tests/clear_farm/test_clear_farm_insect_bag.gd"
## 喂虫新规则、标记与异色（用户 2026-11-02）：只有蔬菜、水果、鱼三类能喂，每类负责两项；每种食物加本类一项和自己的副属性，
## 点数看品质（普通 2、银 3、金 4、紫 5），变异作物 6 点分三项；每只一生 30 次、每项最多 NOURISH_CAP 点（主管 2026-11-10 改为 7），
## 1 点＝2%；喂食不给经验；六项喂满得「精养」标记；异色是新得到的虫的小概率开关。

## 经验存档改一只虫的字段再读回。
func edit(s, id: String, fields: Dictionary):
	var file=temp_root+"/edit.json"
	s.save_game(file)
	var doc=JSON.parse_string(FileAccess.get_file_as_string(file)); var root=JSON.parse_string(doc.payload)
	var bug=root.state.domains.game.insects.bugs[id]
	for key in fields: bug[key]=fields[key]
	doc.payload=JSON.stringify(root); doc.checksum=doc.payload.sha256_text()
	var out=FileAccess.open(file,FileAccess.WRITE); out.store_string(JSON.stringify(doc)); out.close()
	var again=Session.new(); again.configure_map("clear_farm")
	var loaded=again.load_game(file)
	check(loaded.ok,"an edited insect loads "+str(loaded.get("error","")))
	return again

func test_profiles() -> void:
	var C=load("res://runtime/game_config.gd")
	var turnip=C.feed_profile("turnip",0); var gold=C.feed_profile("turnip",3)
	check(turnip["class"]=="蔬菜" and turnip.points.size()==2 and turnip.points.values().reduce(func(a,b): return a+b,0)==2,"an ordinary vegetable gives 2 points over two attributes")
	check(gold.points.values().max()==3 and gold.points.values().reduce(func(a,b): return a+b,0)==5 and (gold.points.has("血量") or gold.points.has("防御")),"a purple-star one gives 5, the larger half to one of its class's two")
	check(C.feed_profile("turnip",1).points.values().reduce(func(a,b): return a+b,0)==3 and C.feed_profile("turnip",2).points.values().reduce(func(a,b): return a+b,0)==4,"silver 3, gold 4")
	# 2026-11-11 变异作物照原件恢复（主管定）：变异芜菁 6 点分三项，好感按贵的算。
	var mutant=C.feed_profile("mutant_turnip",0)
	check(mutant.get("variant",false) and mutant.points.size()==3 and mutant.points.values().reduce(func(a,b): return a+b,0)==6 and int(mutant.affection)==5,"a mutant turnip gives 6 points over three attributes")
	check(C.feed_profile("apple",0)["class"]=="水果" and C.feed_profile("strawberry",0)["class"]=="水果" and (C.feed_profile("apple",0).points.has("速度") or C.feed_profile("apple",0).points.has("敏捷")),"fruit trains speed or agility")
	check(C.feed_profile("fish",0)["class"]=="鱼" and (C.feed_profile("fish",0).points.has("攻击") or C.feed_profile("fish",0).points.has("耐久")),"fish trains attack or endurance")
	var mains={}; var seconds={}
	for id in C.items():
		if C.feed_class(id)!="蔬菜" or id.begins_with("mutant_"): continue
		var points=C.feed_profile(id,3).points
		for attr in points:
			if points[attr]==3: mains[attr]=true
			else: seconds[attr]=true
	check(mains.has("血量") and mains.has("防御") and mains.size()==2,"vegetables lead with health or defence")
	check(seconds.size()>=4,"vegetables differ in their second attribute")
	check(C.feed_profile("turnip",3)==C.feed_profile("turnip",3),"a food's effect depends only on itself")
	var fish=[]
	for id in C.items():
		if C.feed_class(id)=="鱼": fish.append(id)
	fish.sort_custom(func(a,b): return int(C.Economy.item_metadata(a).get("source_sale_price",0))<int(C.Economy.item_metadata(b).get("source_sale_price",0)))
	check(C.feed_profile(fish[0],0).affection==2 and C.feed_profile(fish[-1],0).affection==5,"dearer food gives more affection, not more points")
	check(C.feed_profile(fish[-1],0).points.values().reduce(func(a,b): return a+b,0)==2,"price never changes the points")
	check(C.feed_profile("wood",0).is_empty() and C.feed_profile("insect_jelly",0).is_empty() and C.feed_profile("pine_cone",0).is_empty(),"other things are not insect food")

func test_feeding() -> void:
	var s=new_session()
	var bug=adult(s)
	check(bug!="","caught an adult insect")
	if bug=="": return
	ingredients(s,{"turnip":3,"potato":1},1000)
	var before=s.view().insects.filter(func(x): return x.id==bug)[0]
	var plan=load("res://runtime/game_config.gd").feed_profile("turnip",0).points
	var trained=plan.keys()[0]
	run(s,"feed",{"insect_id":bug,"item_id":"turnip","quality":0})
	var after=s.view().insects.filter(func(x): return x.id==bug)[0]
	check(int(after.feeds)==1 and int(after.level)==int(before.level) and int(after.get("xp",0))==int(before.get("xp",0)),"feeding counts once and gives no experience")
	check(absf(float(after.stats[trained])-float(before.stats[trained])-int(plan[trained])*0.2*float(after.growth[trained]))<0.01,"one point is 2% of the species' middle value")
	reject(s,"feed",{"insect_id":bug,"item_id":"turnip","quality":0},"once a day")
	home(s); run(s,"sleep")
	reject(s,"feed",{"insect_id":bug,"item_id":"wood","quality":0},"wood is no insect food")
	run(s,"feed",{"insect_id":bug,"item_id":"potato","quality":0})
	check(s.view().insects.filter(func(x): return x.id==bug)[0].nourish.size()>=2,"another vegetable trains its own attributes")
	# 次数用完只加好感；每项封顶 NOURISH_CAP；六项都满得「精养」。
	s=edit(s,bug,{"feeds":30,"nourish":{"血量":10}})
	home(s); run(s,"sleep")
	var love=int(s.view().insects.filter(func(x): return x.id==bug)[0].affection)
	var spent=s.command("feed",{"insect_id":bug,"item_id":"turnip","quality":0})
	# 食性（用户 2026-11-09）：不合食性的不加好感。
	var likes_turnip: bool=spent.get("result",{}).get("food",{}).get("likes",false)
	check(spent.ok and spent.result.food.gained.is_empty() and (int(s.view().insects.filter(func(x): return x.id==bug)[0].affection)>love)==likes_turnip,"after 30 feeds only affection grows (if it likes the food)")
	# 每项喂养加成上限（主管 2026-11-10）：每项最多 cap 点，喂前预览写明哪项已满、这次实际能加几点。
	var cap=int(s.InsectLife.Insects.NOURISH_CAP)
	var last={"血量":cap,"攻击":cap,"防御":cap,"耐久":cap,"速度":cap,"敏捷":cap}; last[trained]=cap-1
	s=edit(s,bug,{"feeds":10,"nourish":last})
	var row=s.view().insects.filter(func(x): return x.id==bug)[0]
	var peek=s.InsectLife.feed_preview(row,load("res://runtime/game_config.gd").feed_profile("turnip",0))
	var others=plan.keys().filter(func(a): return a!=trained)
	check(int(peek.gain[trained])==1 and others.all(func(a): return a in peek.full and int(peek.gain[a])==0),"the preview shows which attributes are full and what still fits")
	home(s); run(s,"sleep")
	var full=s.command("feed",{"insect_id":bug,"item_id":"turnip","quality":0})
	var fed_bug=s.view().insects.filter(func(x): return x.id==bug)[0]
	check(full.ok and full.result.food.well_fed and int(fed_bug.nourish[trained])==cap and "精养" in fed_bug.mark_names,"filling all six earns the well-fed mark, capped per attribute")
	# 加上限以前的旧档：每项记到 30 点也读得进，超出上限的部分不算属性。
	var at_cap=float(fed_bug.stats[trained])
	s=edit(s,bug,{"nourish":{"血量":30,"攻击":30,"防御":30,"耐久":30,"速度":30,"敏捷":30}})
	check(absf(float(s.view().insects.filter(func(x): return x.id==bug)[0].stats[trained])-at_cap)<0.01,"points above the cap from an old save count only up to the cap")
	reject(s,"feed",{"insect_id":bug,"food_insect":bug},"insects are not food")

func test_marks_and_shiny() -> void:
	var s=new_session()
	var bug=adult(s)
	if bug=="": return
	s=edit(s,bug,{"marks":["gu_king"],"shiny":true})
	var row=s.view().insects.filter(func(x): return x.id==bug)[0]
	check(row.shiny and row.mark_names==["蛊王"],"marks and the shiny flag show in the box")
	check(s.Config.INSECT_MARKS.has("gu_king") and s.Config.INSECT_MARKS.has("well_fed") and s.Config.SHINY_CHANCE>0.0 and s.Config.SHINY_CHANCE<0.05,"marks are listed and shinies are rare")
	var started=s.command("battle_start",{"insect_id":bug})
	check(started.get("ok",false) and s.battle_arena.snapshot().actors[0].get("shiny",false),"a shiny insect fights shiny")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_profiles()
	test_feeding()
	test_marks_and_shiny()
	print("Clear farm feeding: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
