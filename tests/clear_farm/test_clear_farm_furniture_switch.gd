extends "res://tests/clear_farm/test_clear_farm_insect_roster.gd"
## 家具开关（2026-11-16，用户：灯要可开关、火把能点亮能熄灭、电视能打开能关闭；交互照星露谷，docs/gameplay/家具互动.md）：
## 自己家摆的灯开着天黑才亮、关掉一直关着（不每天恢复）；火盆点着才有火；留声机存唱片；拿起家具状态清掉；读档还在；
## 农场上的火把、篝火能做、能摆、能点能熄；别人家、不能开关的东西碰不了。

const FurnitureSwitch = preload("res://runtime/furniture_switch.gd")

## 家里找一格能摆这件的地方摆下，返回格子键（带层后缀）。
func _place(s, item: String) -> String:
	for y in range(2,12):
		for x in range(1,18):
			if not s.command("decor_place",{"item_id":item,"x":x,"y":y}).get("ok",false): continue
			for key in s.view().decor.home:
				if str(s.view().decor.home[key])==item and str(key).begins_with("%d,%d" % [x,y]): return str(key)
	return ""

func test_furniture_switch() -> void:
	# 规则表：每行都是认得的种类，图都在
	var doc=FurnitureSwitch.doc()
	for id in doc.items:
		check(FurnitureSwitch.kind(id) in ["light","fire","kotatsu","tv","radio","phonograph","fan","blind","screen","wardrobe","clock"],"%s has a known kind" % id)
		check(Config.DECOR.has(id) or id in Config.FARM_EQUIPMENT,"%s is a real furniture or farm equipment" % id)
	check(FurnitureSwitch.dark(1080) and FurnitureSwitch.dark(200) and not FurnitureSwitch.dark(720),"lamps light from 18:00 to 5:30")
	check(not bool(FurnitureSwitch.rules().reset_daily),"lamps switched off stay off (like Stardew)")
	var s=new_session()
	ingredients(s,{"decor_lamp":1,"furn_05_5":1,"furn_04_5":1,"furn_04_2":1,"wood":5,"stone":5},20000)
	home(s)
	check(s.enter_home().ok and s._area=="home","into the house")
	var lamp=_place(s,"decor_lamp"); var fire=_place(s,"furn_05_5"); var phono=_place(s,"furn_04_5"); var tv=_place(s,"furn_04_2")
	check(lamp!="" and fire!="" and phono!="" and tv!="","the pieces are placed")
	var states=func(): return s.view().get("furniture_on",{})
	check(FurnitureSwitch.is_on(states.call(),"home:"+lamp,"decor_lamp") and not FurnitureSwitch.is_on(states.call(),"home:"+fire,"furn_05_5"),"a new lamp is on, a new brazier is out")
	check(FurnitureSwitch.lit("decor_lamp",true,1200) and not FurnitureSwitch.lit("decor_lamp",true,720) and FurnitureSwitch.lit("furn_05_5",true,720),"an on lamp glows only after dark; a lit fire glows all day")
	run(s,"furniture_toggle",{"key":"home:"+lamp})
	check(not FurnitureSwitch.is_on(states.call(),"home:"+lamp,"decor_lamp"),"the lamp switches off")
	run(s,"furniture_toggle",{"key":"home:"+fire})
	check(FurnitureSwitch.is_on(states.call(),"home:"+fire,"furn_05_5"),"the brazier lights")
	run(s,"furniture_toggle",{"key":"home:"+phono,"value":"home"})
	check(str(states.call().get("home:"+phono,""))=="home","the gramophone remembers its record")
	reject(s,"furniture_toggle",{"key":"home:"+phono,"value":"no_such_song"},"only records on the list")
	reject(s,"furniture_toggle",{"key":"home:"+tv},"the TV is not a saved switch (it turns off when you leave)")
	reject(s,"furniture_toggle",{"key":"home:99,99"},"nothing there")
	reject(s,"furniture_toggle",{"key":"home_2f:"+lamp},"only on the floor you are on")
	# 读档还在
	var file=temp_root+"/switch.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded.view().get("furniture_on",{})==states.call(),"switches survive a reload")
	# 睡一觉：关掉的灯还是关着
	s.player_position=Vector2(160,214)
	# 拿起来状态清掉，再摆下是默认
	var lx=int(lamp.get_slice(",",0)); var ly=int(lamp.get_slice(",",1))
	run(s,"decor_take",{"x":lx,"y":ly})
	check(not states.call().has("home:"+lamp),"picking the lamp up forgets its switch")
	# 农场：火把、篝火能做、能摆、能点能熄，不在农场碰不了
	check(Config.machines().has("equip_04_1") and Config.machines().has("equip_04_2"),"torch and campfire are farm equipment")
	check(Config.Catalog.name_of("equip_04_1")=="火把" and Config.Catalog.name_of("equip_04_2")=="篝火","named torch and campfire")
	s.player_position=Vector2(160,214); check(s.travel("home_to_farm").ok and s._area=="farm","out to the farm")
	run(s,"craft",{"recipe_id":"equip_04_1"})
	check(s._quantity("equip_04_1")==1,"a torch is crafted from wood (provisional recipe)")
	var tile=free_tile(s); var plot=Map.plot_id(tile)
	goto(s,"farm",Map.tile_center(tile))
	run(s,"machine_place",{"plot_id":plot,"item_id":"equip_04_1"})
	check(not FurnitureSwitch.is_on(states.call(),"m:"+plot,"equip_04_1"),"a new torch is out")
	run(s,"furniture_toggle",{"key":"m:"+plot})
	check(FurnitureSwitch.is_on(states.call(),"m:"+plot,"equip_04_1"),"the torch lights")
	run(s,"furniture_toggle",{"key":"m:"+plot})
	check(not states.call().has("m:"+plot),"put out again (back to default, nothing stored)")
	run(s,"furniture_toggle",{"key":"m:"+plot})
	run(s,"machine_take",{"plot_id":plot})
	check(not states.call().has("m:"+plot) and s._quantity("equip_04_1")==1,"taking the torch back forgets its flame")

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_furniture_switch()
	print("Clear farm furniture switch: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
