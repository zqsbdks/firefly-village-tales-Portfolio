extends "res://tests/clear_farm/test_clear_farm_injuries.gd"
## 斗虫虫包（用户 2026-11-01）：和普通背包分开；第一次得到虫子时送 3 格小虫包，新来的成虫有空位就自动放进去；
## 只有虫包里的虫能挑战训练师；榊怜司店可换更大的虫包（已放的虫留着）；幼虫不能放；读档后还在。

func test_bag() -> void:
	var s=new_session()
	check(s.view().insect_bag.is_empty(),"no insect bag before the first insect")
	var bug=adult(s)
	check(bug!="","caught an adult insect")
	if bug=="": return
	var bag=s.view().insect_bag
	check(int(bag.get("slots",0))==3 and bug in bag.get("ids",[]),"the first insect brings a small bag and goes into it")
	check(s.view().insects.filter(func(x): return x.id==bug)[0].in_bag,"the box view marks insects in the bag")
	run(s,"insect_bag",{"insect_id":bug,"put":false})
	check(not bug in s.view().insect_bag.ids,"taken out of the bag")
	at_site(s,"ahu_insect_shop")
	reject(s,"battle_start",{"insect_id":bug,"trainer_id":"amin"},"only insects in the bag can challenge a trainer")
	run(s,"insect_bag",{"insect_id":bug,"put":true})
	reject(s,"insect_bag",{"insect_id":bug,"put":true},"an insect goes into the bag once")
	reject(s,"insect_bag_buy",{"size":"small"},"the same size cannot be bought again")
	# 2026-11-07 起店主按日程站柜台：斗虫用品店周一休息，第 2 天（周二）再去买。
	home(s); run(s,"sleep"); at_site(s,"ahu_insect_shop")
	ingredients(s,{},100000)
	until(s,600)
	run(s,"insect_bag_buy",{"size":"medium"})
	check(int(s.view().insect_bag.slots)==5 and bug in s.view().insect_bag.ids and int(s.view().money)==100000-1500,"a bigger bag keeps its insects and costs money")
	reject(s,"insect_bag_buy",{"size":"small"},"a smaller bag is not sold to someone with a bigger one")
	# 换上更大的之后，挑战照常。
	var trial=s.command("battle_start",{"insect_id":bug,"trainer_id":"amin"})
	check(trial.get("ok",false),"an insect in the bag can challenge")
	if trial.get("ok",false):
		while s.battle_arena.snapshot().result.is_empty(): s.battle_arena.advance(0.5)
		run(s,"battle_finish",{"session_id":trial.session_id})
	# 读档后虫包还在。
	var file=temp_root+"/bag.json"
	check(s.save_game(file).ok,"save with an insect bag")
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	var reloaded=loaded.load_game(file)
	check(reloaded.ok,"a save with an insect bag loads "+str(reloaded.get("error","")))
	if reloaded.ok: check(loaded.view().insect_bag==s.view().insect_bag,"the bag survives a reload %s %s" % [loaded.view().insect_bag,s.view().insect_bag])
	# 核心：满了放不进，换不了更小的，删虫时一并从虫包去掉。
	var D=load("res://core/insect_domain.gd")
	check(not D.valid_bag({"slots":2,"ids":["a","b","c"]},{"a":{},"b":{},"c":{}}),"more insects than slots is invalid")
	check(not D.valid_bag({"slots":3,"ids":["ghost"]},{}),"an insect that is gone cannot stay in the bag")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_bag()
	print("Clear farm insect bag: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
