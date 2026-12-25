extends "res://tests/clear_farm/clear_farm_world_base.gd"
const TileMaps = preload("res://runtime/tile_maps.gd")
## 流萤风物志「足迹篇」: entering every existing map (2026-11-05 the farm and the village tile map), claimed from the mayor for 3000G.

func at_mayor(s) -> void:
	while int(s.view().minute)<600: s.advance_time(10.0,false)  # 2026-11-22 新稿村长 6:30 起床、8:30 到村务所
	var npc=mayor(s)
	goto(s,npc.area,Vector2(npc.position[0],npc.position[1]))

func test_footprints() -> void:
	var s=new_session()
	check(s._save_fingerprint()==CURRENT_FINGERPRINT,"chronicle leaves fingerprint unchanged")
	var page=s.chronicle_status().footprints
	# 22 张图（自己家、室内不算）：2026-11-07 起要先清开关卡的 6 张也算，其余 21 张都走进去才算走遍。
	check(page.visited==["farm"] and page.missing.size()==21 and page.missing.has("shop_street") and int(page.claimed_day)==0,"a new game still has the village to walk into")
	reject(s,"chronicle_claim",{"chapter":"seasons"},"unopened chapter")
	var money=int(s.view().money)
	at_mayor(s)
	reject(s,"chronicle_claim",{"chapter":"footprints"},"the village not walked into yet")
	var west=TileMaps.facts("farm").exits.filter(func(e): return e.kind=="出口")[0]
	s._area="farm"; s.player_position=TileMaps.exit_rect(west).get_center()
	check(s.travel_tile(west.name).ok and not s.chronicle_status().footprints.missing.has("shop_street"),"walking into the shop street counts")
	for to in ["sakurazaka","furinkoji"]:
		var e=TileMaps.facts("shop_street").exits.filter(func(x): return x.to==to)[0]
		s._area="shop_street"; s.player_position=TileMaps.exit_rect(e).get_center()
		check(s.travel_tile(e.name).ok and s.current_area()==to,"walk from the shop street into "+to)
	# 要先清开关卡的 6 张（2026-11-07 起算足迹，见 test_clear_farm_gates）；其余逐张走太长，这里直接记成去过。
	var later=World.unlocked_maps(World.GATES.keys())
	check(later.size()==6 and later.all(func(a): return s.chronicle_status().footprints.missing.has(a)),"the six maps behind gates count as footprints")
	for a in s.chronicle_status().footprints.missing: s._visited[a]=true
	check(s.chronicle_status().footprints.missing.is_empty(),"every reachable map walked into completes the footprints")
	goto(s,"farm",Map.SPAWN)
	reject(s,"chronicle_claim",{"chapter":"footprints"},"claim away from mayor")
	at_mayor(s)
	var claimed=run(s,"chronicle_claim",{"chapter":"footprints"})
	check(int(s.view().money)==money+3000 and int(claimed.result.chronicle.money)==3000,"source 3000G reward")
	check(not claimed.result.chronicle.has("popularity"),"no popularity any more (removed 2026-11-05)")
	check(int(s.chronicle_status().footprints.claimed_day)==int(s.view().day),"claim day recorded")
	reject(s,"chronicle_claim",{"chapter":"footprints"},"chapter claimed once")
	check(s.save_game(temp_root+"/chronicle.json").ok,"save claimed chapter")
	var again=Session.new()
	again.configure_map("clear_farm")
	check(again.load_game(temp_root+"/chronicle.json").ok and int(again.chronicle_status().footprints.claimed_day)>0,"claimed chapter persists")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_footprints()
	print("Clear farm chronicle: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
