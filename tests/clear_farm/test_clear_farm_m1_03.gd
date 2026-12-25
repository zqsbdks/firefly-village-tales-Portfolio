extends "res://tests/clear_farm/test_clear_farm_pet.gd"
## 路线图 M1-03（畜牧、宠物与建筑功能）整条走通（2026-11-10）：动物购买、照料、放牧、产物；宠物跟着进出建筑；
## 牧棚、温室进出，在里面存档、过夜；房屋三次升级和牧棚扩建前后家具、动物一件不少，门口到床、灶台、楼梯都走得通。
## 各项单独的规则在 barn、animal_tools、pet、greenhouse、upgrade_rooms 这几组里，这里查它们连起来走不走得通。
const HomeLayout = preload("res://runtime/home_layout.gd")
const Livestock = preload("res://core/livestock_domain.gd")


func workshop(s) -> void:
	goto(s, Map.SITES.azhu_workshop.area, Vector2(Map.SITES.azhu_workshop.position[0], Map.SITES.azhu_workshop.position[1]))


func herd(s) -> Array:
	return s.view().livestock.animals


## 牧棚里有谁（编号和种类；吃没吃草、摸没摸这些每天会变，不比）。
func roll(s) -> Array:
	var out := []
	for id in s._snapshot().livestock.animals: out.append([id, s._snapshot().livestock.animals[id].species])
	out.sort()
	return out


## 走出图块室内的大门（牧棚、温室）。
func leave_room(s) -> Dictionary:
	var out: Dictionary = World.TileMaps.facts(s._area).exits.filter(func(e): return e.kind == "出口")[0]
	goto(s, s._area, (Vector2(out.cells[0]) + Vector2(0.5, 0.5)) * 16)
	return s.travel_tile(out.name)


## 熬到半夜累倒换天（不走睡觉命令）。
func pass_out(s) -> void:
	var day := int(s.view().day)
	for i in 900:
		if int(s.view().day) > day: return
		s.advance_time(10.0, false)
	check(false, "the day rolls over on its own")


## 家里两层加背包里的家具一共几件（升级前后要一样多）。
func furniture_total(s) -> int:
	var total := 0
	var decor: Dictionary = s.view().decor
	for floor in ["home", HomeLayout.UPSTAIRS]: total += decor.get(floor, {}).size()
	for id in Config.DECOR:
		if Config.DECOR[id].get("place", "") == "indoor": total += s._quantity(id)
	return total


## 这一层的家具摆得合规、不压进门和楼梯落脚的格，门口走得到每张床、灶台和楼梯。
func home_open(s, level: int, floor: String = "home") -> bool:
	var pieces: Array = Config.decor_pieces(s.view().decor.get(floor, {}))
	var beds: Array = pieces.filter(func(p): return Config.is_bed(str(p.value))).map(func(p): return p.rect)
	var entries: Array = HomeLayout.entry_cells(level, floor)
	var clear: bool = not pieces.any(func(p): return HomeLayout.layer_of(str(p.kind)) == "floor" and entries.any(func(c): return p.rect.has_point(c)))
	return clear and HomeLayout.reachable(level, floor, pieces, beds)


## 动物：买、放牧、进棚照料喂草、过夜出产物、在棚里收；晚上和不放牧时都在棚里。
func test_livestock_loop() -> void:
	var s = new_session()
	ingredients(s, {"hay": 12, "milker": 1}, 30000)
	until(s, 540); at_site(s, "suhe_ranch")
	var chicken: String = run(s, "animal_buy", {"species": "chicken"}).result.animal_id
	var cow: String = run(s, "animal_buy", {"species": "cow"}).result.animal_id
	check(herd(s).size() == 2 and int(s.view().livestock.capacity) == 8, "two animals move into the eight-stall barn")
	pen(s)
	if not s.view().livestock.grazing: run(s, "animal_grazing", {"enabled": true})
	s.advance_time(10.0, false)   # 刚买来的先在棚里，过一会儿才跟着出去
	var fine: bool = not str(s.view().weather) in Livestock.UNSAFE
	check(herd(s).all(func(a): return a.outdoors == fine), "grazing animals are out by day unless the weather is bad")
	check(s.enter_barn().get("ok", false) and s._area == "barn", "the pen leads into the barn")
	run(s, "animal_grazing", {"enabled": false})
	check(herd(s).all(func(a): return not a.outdoors), "without grazing everyone stays in the barn")
	run(s, "animal_care", {"animal_id": chicken})
	run(s, "animal_care", {"animal_id": cow})
	check(herd(s).all(func(a): return a.touched), "care works inside the barn")
	run(s, "animal_feed", {"quantity": 2})
	check(int(s.view().livestock.hay) == 2, "hay goes into the trough from inside")
	var file := temp_root + "/m1_03_barn.json"
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded._area == "barn" and World.walkable("barn", loaded.player_position), "a save made inside the barn loads inside the barn")
	check(leave_room(loaded).get("ok", false) and loaded._area == "farm", "and the loaded game can walk out")
	check(leave_room(s).get("ok", false) and s._area == "farm" and Map.near_pen(s.player_position) and herd(s).size() == 2, "leaving the barn keeps the herd")
	home(s); run(s, "sleep")
	check(herd(s).all(func(a): return a.ready), "fed animals have produce in the morning")
	pen(s); s.enter_barn()
	run(s, "animal_collect", {"animal_id": chicken})
	run(s, "animal_collect", {"animal_id": cow})
	check(s._quantity("egg") == 1 and s._quantity("milk") == 1 and herd(s).all(func(a): return not a.ready), "eggs and milk are collected inside the barn")
	reject(s, "animal_collect", {"animal_id": cow}, "nothing to collect twice")
	run(s, "animal_grazing", {"enabled": true})
	until(s, 1090)
	check(herd(s).all(func(a): return not a.outdoors), "everyone is back in the barn after 18:00")
	# 在牧棚里熬到累倒：第二天在家门口醒，动物一只不少
	pass_out(s)
	check(s._area == "farm" and s.player_position == Map.SPAWN and herd(s).size() == 2, "passing out in the barn wakes you at home with the herd intact")


## 宠物：领养、照料，跟着主人进出牧棚、温室、自己家，状态不变；回家门口照旧能照料。
func test_pet_through_doors() -> void:
	var s = new_session(); adopt(s)
	s = loving(s, 400)
	home(s); run(s, "pet_follow", {"on": true})
	var before: Dictionary = s.view().livestock.pet.duplicate(true)
	pen(s)
	check(s.enter_barn().get("ok", false) and s.view().livestock.pet.follow, "the pet keeps following into the barn")
	check(leave_room(s).get("ok", false), "out of the barn with the pet")
	home(s)
	check(s.enter_home().get("ok", false) and s._area == "home", "into the house with the pet")
	goto(s, "home", HomeLayout.door_rect(0).get_center() + Vector2(0, -4))
	check(s.travel("home_to_farm").get("ok", false) and s._area == "farm", "and out again")
	var after: Dictionary = s.view().livestock.pet
	check(after.name == before.name and int(after.affection) == int(before.affection) and after.follow, "going through doors changes nothing about the pet")
	home(s); run(s, "pet_care", {"care": "touch"})
	check(int(s.view().livestock.pet.affection) >= int(before.affection), "care at the doorstep still works afterwards")


## 温室：修好后进出，在里面种、存档、累倒；农场上不能往温室占地里摆设备。
func test_greenhouse_stay() -> void:
	var s = new_session()
	ingredients(s, {"wood": 100, "stone": 100, "iron_ore": 10, "wild_onion": 1, "wild_berry": 1, "mushroom": 1, Config.item_id_by_name("松茸"): 1, "corn_seed": 2, "sprinkler": 1}, 9000)
	museum_desk(s)
	for item in ["wild_onion", "wild_berry", "mushroom", Config.item_id_by_name("松茸")]: run(s, "naturalist_donate", {"item_id": item})
	run(s, "naturalist_claim", {"chapter": "wild"})
	until(s, 540); workshop(s)
	run(s, "repair_greenhouse")
	var door: Dictionary = World.TileMaps.facts("farm").exits.filter(func(e): return e.to == "greenhouse")[0]
	goto(s, "farm", (Vector2(door.cells[0]) + Vector2(0.5, 1.5)) * 16)
	check(s.travel_tile(door.name).get("ok", false) and s._area == "greenhouse", "the repaired greenhouse opens")
	var tile := Map.GREENHOUSE_TILES.position + Vector2i(3, 2)
	var plot := Map.plot_id(tile)
	goto(s, "greenhouse", Map.tile_center(tile))
	run(s, "till", {"plot_id": plot})
	run(s, "sow", {"plot_id": plot, "crop_id": "corn"})
	var file := temp_root + "/m1_03_greenhouse.json"
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded._area == "greenhouse" and World.walkable("greenhouse", loaded.player_position), "a save made inside the greenhouse loads inside it")
	check(leave_room(loaded).get("ok", false) and loaded._area == "farm", "and the loaded game can walk out")
	pass_out(s)
	check(s._area == "farm" and s.player_position == Map.SPAWN and not str(s._snapshot().farm.plots[plot].crop).is_empty(), "passing out in the greenhouse wakes you at home; the crop is still there")
	# 农场这边：温室占地里的格不能摆设备（苗床在屋里；直接站到那格旁边试）
	s._area = "farm"; s.player_position = Map.tile_center(tile + Vector2i(1, 0))
	check(s.command("machine_place", {"plot_id": Map.plot_id(tile + Vector2i(2, 0)), "item_id": "sprinkler"}).get("error", "") == "placement_denied", "no machine goes onto a greenhouse bed from the farm side")
	goto(s, "greenhouse", Map.tile_center(tile + Vector2i(1, 0)))
	var gh_plot := Map.plot_id(tile + Vector2i(2, 0))
	check(s.command("machine_place", {"plot_id": gh_plot, "item_id": "sprinkler"}).get("ok", false), "sprinkler can now be placed inside the repaired greenhouse")
	check(s.command("machine_take", {"plot_id": gh_plot}).get("ok", false), "and picked back up from inside the greenhouse")


## 房子三次升级、牧棚扩建：家具一件不少（挪不下的在背包里），进门和楼梯落脚处不被压住，门口到床、灶台、楼梯走得通；动物一只不少。
func test_buildings_keep_everything() -> void:
	var s = new_session()
	ingredients(s, {"wood": 1050, "stone": 530, "iron_ore": 20, "gold_ore": 20, "decor_plant": 4, "hay": 4}, 240000)
	until(s, 540); at_site(s, "suhe_ranch")
	run(s, "animal_buy", {"species": "chicken"}); run(s, "animal_buy", {"species": "cow"})
	var animals: Array = roll(s)
	home(s); s.enter_home()
	# 进门落脚的那一格不能摆落地家具
	var entry: Vector2i = HomeLayout.entry_cells(0)[0]
	goto(s, "home", Vector2(40, 150))
	check(s.command("decor_place", {"item_id": "decor_plant", "x": entry.x, "y": entry.y}).get("error", "") == "decor_blocks_path", "nothing stands on the spot where you step in")
	# 摆在以后会变成墙、灶台、楼梯的地方：1 级厨房的门洞旁、2 级烤箱的位置、3 级楼梯的位置
	run(s, "decor_place", {"item_id": "decor_plant", "x": 17, "y": 9})
	var total := furniture_total(s)
	check(total == 8 and home_open(s, 0), "four default pieces and four plants to start with")
	for level in [1, 2, 3]:
		if level == 2: wishes_done(s, "npc.morita_tetsuo", [1, 3])
		if level == 3: wishes_done(s, "npc.morita_tetsuo", [1, 3, 5, 7])
		workshop(s)
		run(s, "upgrade_house")
		# 升 3 级送的二楼家具（2026-11-11）也算进去
		for floor in HomeLayout.upgrade_gifts(level): total += HomeLayout.upgrade_gifts(level)[floor].size()
		check(int(s.view().kitchen.house) == level and furniture_total(s) == total, "level %d keeps every piece of furniture" % level)
		check(home_open(s, level), "level %d: the door still reaches every bed, stove and the stairs" % level)
		home(s)
		check(s.enter_home().get("ok", false) and World.walkable("home", s.player_position), "level %d: you can walk in" % level)
		check(not HomeLayout.furniture_blocks(Config.decor_pieces(s.view().decor.get("home", {})), s.player_position), "level %d: you do not arrive inside furniture" % level)
		if level == 1:
			goto(s, "home", Vector2(27 * 16 + 8, 5 * 16 + 8))
			run(s, "decor_place", {"item_id": "decor_plant", "x": 27, "y": 3})
		if level == 2: check(s.view().decor.home.get("1,2") == "decor_bed" and not s.view().decor.home.has("1,12"), "level 2: the bed moves into the new master bedroom (2026-11-11)")
		goto(s, "home", HomeLayout.door_rect(level).get_center() + Vector2(0, -4))
		check(s.travel("home_to_farm").get("ok", false) and s._area == "farm", "level %d: and out again" % level)
		check(roll(s) == animals, "level %d: the herd is untouched" % level)
	check(not s.view().decor.home.has("1,12") and s.view().decor.home.values().has("decor_bed") and furniture_total(s) == total, "the bed is moved, not lost")
	workshop(s)
	run(s, "expand_barn")
	check(int(s.view().livestock.capacity) == 12 and roll(s) == animals, "the expansion keeps the herd")
	pen(s)
	check(s.enter_barn().get("ok", false) and s._area == "barn_big", "the pen now leads into the long barn")
	check(leave_room(s).get("ok", false) and Map.near_pen(s.player_position), "and back out by the pen")
	check(World.walkable("farm", Map.SPAWN) and Map.near_home(Map.SPAWN, s._cleared(s._snapshot())), "the way home is where it always was")
	var file := temp_root + "/m1_03_buildings.json"
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded.view().decor == s.view().decor and roll(loaded) == animals, "house, furniture and herd survive a reload")


## 升级挪家具后要是堵了路，挡路的还回背包（直接查 HomeLayout.open_path）。
func test_open_path() -> void:
	# 0 级：一排柜子把屋子横着封死（门在下面，床在上面），open_path 拿掉一件就通。
	var home := {}
	for x in range(1, 19): home["%d,6" % x] = "decor_plant"
	home["1,2"] = "decor_bed"
	var pieces: Array = Config.decor_pieces(home)
	var beds: Array = pieces.filter(func(p): return Config.is_bed(str(p.value))).map(func(p): return p.rect)
	check(not HomeLayout.reachable(0, "home", pieces, beds), "a wall of plants cuts the room in two")
	var opened: Dictionary = HomeLayout.open_path(0, "home", home, pieces, func(v): return Config.is_bed(v))
	var rest: Array = Config.decor_pieces(opened.home)
	check(opened.left == ["decor_plant"] and opened.home.size() == home.size() - 1 and HomeLayout.reachable(0, "home", rest, beds), "taking one plant away opens the way; it goes to the backpack")
	var fine: Dictionary = HomeLayout.open_path(0, "home", HomeLayout.defaults(0), Config.decor_pieces(HomeLayout.defaults(0)), func(v): return Config.is_bed(v))
	check(fine.left.is_empty() and fine.home == HomeLayout.defaults(0), "an open house is left alone")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_livestock_loop()
	test_pet_through_doors()
	test_greenhouse_stay()
	test_buildings_keep_everything()
	test_open_path()
	print("Clear farm M1-03: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
