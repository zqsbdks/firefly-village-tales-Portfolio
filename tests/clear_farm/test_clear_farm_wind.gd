extends "res://tests/clear_farm/test_clear_farm_lightning.gd"

func windy_session():
	var s=new_session()
	for i in 60:
		if s.view().weather=="wind": return s
		home(s);run(s,"sleep")
	check(false,"reached a windy day")
	return s

func test_wind() -> void:
	var calm=new_session()
	check(calm.view().weather=="wind" or calm.view().wind_drops.is_empty(),"no wind drops on a calm day")
	var s=windy_session()
	var drops=s.view().wind_drops
	var per_area={}
	for drop in drops:
		per_area[drop.area]=per_area.get(drop.area,[])+[drop]
		check(World.walkable(drop.area,Vector2(drop.x,drop.y),s._cleared(s._snapshot())),"wind drop lies on walkable ground: "+drop.id)
	for area in per_area:
		var branches=per_area[area].filter(func(d): return d.kind=="branch")
		var ground=per_area[area].filter(func(d): return d.kind=="ground")
		check(branches.is_empty(),"风吹落的树枝不再用手捡（2026-11-14 改成树旁补树枝杂物）："+area)
		check(ground.size()<=1 and (ground.is_empty() or ground[0].item in Config.WIND_GROUND_ITEMS),"at most one junk, apple or pine cone on "+area)
	check(per_area.keys().all(func(a): return World.AREAS.has(a) and a!="home"),"wind drops only on outdoor maps")
	var again=s.view().wind_drops
	check(JSON.stringify(again)==JSON.stringify(drops),"drops are fixed for the day")
	# 刮大风那天在农场的树旁补了要斧头的树枝（总表“树枝”的 wind，3～6 根）
	var today=int(s.view().day); var twigs=[]
	for key in s.view().get("debris",{}):
		var rec=s.view().debris[key]
		if str(key).begins_with("farm|") and str(rec.kind)=="twig" and int(rec.day)==today: twigs.append(str(key))
	var planned=s._wind_twig_keys(s._snapshot(),today).filter(func(k): return str(k).begins_with("farm|"))
	check(not planned.is_empty() and planned.size()<=6,"刮风天农场树旁补 3～6 根树枝：%d" % planned.size())
	check(not twigs.is_empty() and twigs.all(func(k): return k in planned),"补的树枝在今天的杂物里：%s" % [twigs])
	if not twigs.is_empty():
		var key=twigs[0]; var cell=WildDebris.parse_key(key).cell
		goto(s,"farm",Vector2(cell)*16.0+Vector2(8,8))
		reject(s,"debris_hit",{"key":key,"tool_id":"hand"},"树枝不能用手捡")
		run(s,"debris_hit",{"key":key,"tool_id":"axe"})
		check(not s.view().debris.has(key),"斧头砍掉树枝")
		check(not s.view().debris.has(key),"砍掉的树枝当天不再补回来")
	if not ground_drop(per_area).is_empty():
		var drop=ground_drop(per_area)
		goto(s,str(drop.area),Vector2(drop.x,drop.y))
		run(s,"wind_pick",{"drop_id":drop.id})
		reject(s,"wind_pick",{"drop_id":drop.id},"each drop once")
		var save=temp_root+"/wind.json"
		check(s.save_game(save).ok,"save wind pick")
		var loaded=Session.new();loaded.configure_map("clear_farm")
		check(loaded.load_game(save).ok and not loaded.view().wind_drops.any(func(d): return d.id==drop.id),"picked drop stays picked after load")
	check(not s._valid_wind_drops({"day":int(s.view().day),"picked":{"farm|branch|99":true}},s._snapshot(),s._domains(s._snapshot()).clock,s._save_id),"unknown drop rejected")
	home(s);run(s,"sleep")
	check(s.view().weather=="wind" or s.view().wind_drops.is_empty(),"drops are gone after the windy day")

const WildDebris = preload("res://runtime/wild_debris.gd")
func ground_drop(per_area: Dictionary) -> Dictionary:
	for area in per_area:
		for d in per_area[area]:
			if d.kind=="ground": return d
	return {}

func _initialize() -> void:
	# 2026-11-03 地图上已去掉可破坏、可拾取的点；这里临时放回删除前的点位，继续检验这些系统的规则。
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_wind()
	print("Clear farm wind: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
