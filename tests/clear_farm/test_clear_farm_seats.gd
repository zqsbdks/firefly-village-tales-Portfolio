extends "res://tests/clear_farm/test_clear_farm_decor.gd"
## 座位（2026-11-12 用户要求能坐、能躺；家园会话，方案 docs/gameplay/座位与坐下.md）：座位表（config/seats.json，tools/data/build_seats.py 生成）、
## 自家家具和地图上的座位、会话的占座表（玩家 sit、stand，给村民会话的 seats、free_seats、take_seat、leave_seat、seat_of、who_sits、seated_in）。
## 界面（右键坐下、方向键起身、上床、前挡）在 test_clear_farm_home_decor_ui.gd。
const Seats = preload("res://runtime/seats.gd")


## 座位表：能坐能躺的家具都在，四向家具四个方向都有；坐点、前挡在图里；朝右是朝左的镜像。
func test_table() -> void:
	var t: Dictionary = Seats.table()
	var Conf = Session.Config
	var want := 0
	for id in Conf.DECOR:
		var name := str(Conf.DECOR[id].name)
		var seat_like: bool = name.contains("椅") or name.contains("凳") or name.contains("沙发") or name.contains("卡座") or name.contains("坐垫") or Conf.is_bed(id)
		if not seat_like or str(Conf.DECOR[id].get("art", "")) == "": continue
		want += 1
		var found := Seats.art_family(Conf.decor_art(id))
		check(not found.is_empty(), "%s (%s) has seats" % [name, id])
		if found.is_empty(): continue
		for d in Conf.decor_dirs(id):
			check(t[found[0]].dirs.has(d), "%s faces %s" % [name, d])
	check(want >= 30, "chairs, benches, sofas, stools, cushions and beds are all covered (%d)" % want)
	for fam in t:
		for d in t[fam].dirs:
			var e: Dictionary = t[fam].dirs[d]
			for s in e.seats: check(s.at[0] >= 0 and s.at[0] <= e.size[0] and s.at[1] >= 0 and s.at[1] <= e.size[1], "%s %s: the seat point is on the picture" % [fam, d])
			for f in e.front: check(f[0] >= 0 and f[1] >= 0 and f[0] + f[2] <= e.size[0] and f[1] + f[3] <= e.size[1], "%s %s: the front piece is cut from the picture" % [fam, d])
		if t[fam].dirs.has("left") and t[fam].dirs.has("right"):
			var l: Dictionary = t[fam].dirs.left
			var r: Dictionary = t[fam].dirs.right
			check(int(r.seats[0].at[0]) == int(l.size[0]) - int(l.seats[0].at[0]), "%s: right is the mirror of left" % fam)
	check(t.f01_02.pose == "chair" and t.f01_02.face == "dir" and t.furn_19_1.face == "any" and t.furn_01_3.pose == "floor" and t.f02_05.pose == "lie", "chairs follow the furniture, stools the person, cushions kneel, beds lie")
	check(t.f07_05.dirs.down.seats.size() == 2 and t.f09_04.dirs.down.seats.size() == 2 and t.f02_05.dirs.down.seats.size() == 1, "a booth seats two, a double bed sleeps two")
	check(t.f02_01.dirs.down.front.size() == 2 and int(t.f02_01.dirs.up.front[0][2]) == 71 and int(t.f02_01.dirs.up.front[0][3]) == 99, "armrests are in front facing down; the tall back hides you from behind")
	check(t.f02_05.dirs.down.seats[0].h > 0.0, "the seat height is written down")
	check(Seats.face_for({"face": "any", "pose": "chair"}, "up") == "up" and Seats.face_for({"face": "any", "pose": "floor"}, "left") == "down", "a stool faces the way you sat; kneeling is only down or up")
	var flipped: Array = Seats.make("x", "x", "f01_02", "left", Vector2(100, 100), Rect2i(6, 5, 1, 1), "6,5", true)
	var plain: Array = Seats.make("x", "x", "f01_02", "left", Vector2(100, 100), Rect2i(6, 5, 1, 1), "6,5")
	check(flipped[0].face == "right" and is_equal_approx(flipped[0].pos.x - 100.0, 100.0 - plain[0].pos.x), "a mirrored chair on a map faces the other way")


## 地图上：村民家、店里的椅子按图认出来，长椅两个座位。
func test_map_seats() -> void:
	# 2026-11-16：餐馆另有 12 只桌边的木凳、4 只吧台凳（和桌子、柜台分开单画），这里只看那两把单独的餐椅
	var all_restaurant: Array = Seats.map_seats("room_restaurant")
	var restaurant: Array = all_restaurant.filter(func(x): return not str(x.art).get_file() in ["restaurant_stool.png", "restaurant_bar_stool.png"])
	var bar: Array = all_restaurant.filter(func(x): return str(x.art).get_file() == "restaurant_bar_stool.png")
	check(bar.size() == 4 and bar.all(func(x): return x.face == "up" and Seats.movable(x)), "four bar stools face the counter and pull out (%d)" % bar.size())
	check(all_restaurant.size() == 18 and restaurant.size() == 2 and restaurant.map(func(x): return x.face).has("left") and restaurant.map(func(x): return x.face).has("right"), "the restaurant's two dining chairs face each other")
	var street: Array = Seats.map_seats("shop_street")
	# 2026-11-23 商店街第二版：广场两张、北台一张，照 8 区效果图又加了四张（店前、广场南沿、博物馆前两张），共七张长椅
	check(street.size() == 14 and street.all(func(x): return x.face == "down" and x.pose == "chair"), "seven park benches on the shop street, two seats each")
	var hall: Array = Seats.map_seats("room_hall")
	var folding := hall.filter(func(s): return str(s.art).ends_with("chair_ladder_up.png") and s.face == "up")
	var bench := hall.filter(func(s): return str(s.art).ends_with("onsen_lobby_bench.png"))
	# 2026-11-22 主管：散放的椅子改成两张茶桌下面各一排三把，朝上对着桌子，中间空给活动
	check(hall.size() == 8 and folding.size() == 6 and bench.size() == 2, "大厅两张茶桌各一排三把椅子对着桌子，玄关长凳另有两席")
	var total := 0
	for id in Session.TileMaps.MAPS: total += Seats.map_seats(id).size()
	check(total >= 81, "chairs and benches across the maps are found without marking them (%d)" % total)
	# 玩家坐上餐馆的椅子
	var s = new_session()
	var seat: Dictionary = restaurant[0]
	var stand := Vector2.ZERO
	for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
		var c: Vector2i = (seat.cells as Rect2i).position + d
		var p := (Vector2(c) + Vector2(0.5, 0.5)) * 16.0
		if Session.TileMaps.walkable("room_restaurant", p) and stand == Vector2.ZERO: stand = p
	goto(s, "room_restaurant", stand)
	check(stand != Vector2.ZERO and s.player_position == stand, "standing next to the chair")
	check(s.sit(seat.id).get("ok", false) and s.seat_of("player") == seat.id, "sit down in the restaurant")
	check(s.seated_in("room_restaurant").player.face == seat.face and s.seated_in("shop_street").is_empty(), "the seat shows on that map only")
	check(s.free_seats("room_restaurant").size() == 17 and s.free_seats("room_restaurant", "room_restaurant").size() == 17 and s.free_seats("room_restaurant", "nowhere").is_empty(), "free seats leave out the one taken; groups filter")
	s._area = "shop_street"
	check(s.seat_of("player") == "", "changing maps stands you up")
	for area in ["room_mayor", "room_ranch_2f", "room_grocery_2f", "room_dyework_2f", "room_katayama", "room_nomura_2f"]:
		var ds := Seats.map_seats(area).filter(func(x): return str(x.art).ends_with("dresser_stool.png"))
		check(ds.size() == 1 and ds[0].pose == "chair" and ds[0].face == "up" and not ds[0].back and Seats.movable(ds[0]), "%s 梳妆台凳可坐可拉（%d）" % [area, ds.size()])
	var ps := Seats.map_seats("room_kashiwagi").filter(func(x): return str(x.art).ends_with("piano_stool.png"))
	check(ps.size() == 1 and ps[0].pose == "chair" and ps[0].face == "up" and not ps[0].back and Seats.movable(ps[0]), "柏木家琴凳可坐可拉（%d）" % ps.size())
	var card_table := Rect2i()
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/room_katayama.json"))
	for item in layout.furniture:
		if item[0] == "f" and item[1] == "npc/ni_f15_katayama_1_1":
			card_table = Rect2i(item[2], item[3], item[4], item[5])
	var card_point: Vector2 = Session.TileMaps.facts("room_katayama").points["牌桌"]
	check(card_table.grow(1).has_point(Vector2i(card_point / 16)), "牌桌作息点在桌旁")
	var faces := []
	for card_chair in Seats.map_seats("room_katayama"):
		if not str(card_chair.art).get_file().begins_with("chair_cushion_"): continue
		var facing := -Vector2i(Seats.pull_dir(card_chair.face))
		if card_table.has_point(card_chair.cells.position + facing): faces.append(card_chair.face)
	faces.sort()
	check(faces == ["down","left","right","up"], "片山家牌桌四边各有一把朝桌的椅子 %s" % [faces])


func test_home_seats() -> void:
	var s = new_session()
	ingredients(s, {"furn_f01_02": 1, "furn_f07_05": 1, "furn_19_1": 1, "furn_01_3": 1, "furn_f02_01": 1}, 0)
	home(s); s.enter_home()
	goto(s, "home", Vector2(10.5 * 16, 7.9 * 16))
	run(s, "decor_place", {"item_id": "furn_f01_02", "x": 10, "y": 8, "dir": "left"})
	var chair: Array = s.seats("home").filter(func(x): return x.get("key", "") == "10,8")
	check(chair.size() == 1 and chair[0].face == "left" and chair[0].pose == "chair" and chair[0].cells == Rect2i(10, 8, 1, 1), "a chair at home is a seat facing the way it was turned")
	check(s.seats("home").any(func(x): return x.pose == "lie"), "the bed is somewhere to lie down")
	var id: String = chair[0].id
	var before: Vector2 = s.player_position
	check(s.sit(id).get("ok", false) and s.seat_of("player") == id and s.who_sits(id) == "player", "sit down")
	check(s.player_position == before, "sitting does not move where you stand")
	check(not s.free_seats("home").any(func(x): return x.id == id), "a taken seat is not free")
	check(s.take_seat("npc.morita_tetsuo", id).get("error", "") == "seat_taken", "nobody else can sit on you")
	check(s.command("decor_take", {"x": 10, "y": 8}).get("error", "") == "seat_in_use", "a chair someone sits on cannot be picked up")
	check(s.stand().ok and s.seat_of("player") == "" and s.player_position == before, "standing up puts you back where you were")
	check(s.take_seat("npc.morita_tetsuo", id).get("ok", false) and s.sit(id).get("error", "") == "seat_taken", "a villager sitting there keeps the seat")
	s.leave_seat("npc.morita_tetsuo")
	check(s.who_sits(id) == "", "the villager gets up")
	goto(s, "home", Vector2(3.5 * 16, 7.9 * 16))
	check(s.sit(id).get("error", "") == "seat_out_of_reach", "too far to sit")
	# 凳子跟人朝向，坐垫跪坐只朝下或朝上
	goto(s, "home", Vector2(10.5 * 16, 7.9 * 16))
	run(s, "decor_take", {"x": 10, "y": 8})
	run(s, "decor_place", {"item_id": "furn_19_1", "x": 10, "y": 8})
	var stool: String = s.seats("home").filter(func(x): return x.get("key", "") == "10,8")[0].id
	check(s.sit(stool, "up").ok and s.seated_in("home").player.face == "up", "a stool faces the way you sat down")
	s.stand(); run(s, "decor_take", {"x": 10, "y": 8})
	run(s, "decor_place", {"item_id": "furn_01_3", "x": 10, "y": 8})
	var cushion: String = s.seats("home").filter(func(x): return x.get("key", "") == "10,8")[0].id
	check(s.sit(cushion, "left").ok and s.seated_in("home").player.face == "down" and s.seated_in("home").player.pose == "floor", "kneeling on a cushion faces down")
	s.stand(); run(s, "decor_take", {"x": 10, "y": 8})
	# 卡座两个人
	run(s, "decor_place", {"item_id": "furn_f07_05", "x": 10, "y": 8})
	var booth: Array = s.seats("home").filter(func(x): return x.get("key", "") == "10,8")
	check(booth.size() == 2, "the booth seats two")
	check(s.sit(booth[0].id).ok and s.take_seat("npc.morita_fumie", booth[1].id).ok and s.seated_in("home").size() == 2, "you and a villager side by side")
	check(s.take_seat("npc.morita_fumie", booth[0].id).get("error", "") == "seat_taken" and s.seat_of("npc.morita_fumie") == booth[1].id, "a taken seat stays taken")
	# 被挪了位置（过场、睡觉）就算站起来了
	s.set_player_position(Vector2(4.5 * 16, 7.9 * 16))
	check(s.seat_of("player") == "", "being moved stands you up")
	check(s.sit(booth[0].id).get("error", "") == "seat_out_of_reach", "and the seat is far now")
	goto(s, "home", Vector2(10.5 * 16, 7.9 * 16))
	check(s.sit(booth[0].id).ok, "sit again")
	# 坐着不存档：读档是站着的
	var file := temp_root + "/seats.json"
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok, "save while sitting")
	check(loaded.seat_of("player") == "" and loaded.player_position == s.player_position, "loading finds you standing where you stood")
	check(loaded.view().decor.home.get("10,8") == "furn_f07_05", "the booth itself is saved")


## 农场上按设备摆的户外长椅也能坐；有人坐着收不了。
func test_farm_bench() -> void:
	var s = new_session()
	ingredients(s, {"decor_03_4": 1}, 0)
	var tile = free_tile(s); var plot = Map.plot_id(tile)
	goto(s, "farm", Map.tile_center(tile))
	run(s, "machine_place", {"plot_id": plot, "item_id": "decor_03_4"})
	var bench: Array = s.seats("farm").filter(func(x): return str(x.id).begins_with("farm:m%d,%d#" % [tile.x, tile.y]))
	check(bench.size() == 1 and bench[0].face == "down", "the garden bench on the farm is a seat")
	goto(s, "farm", Map.tile_center(tile + Vector2i.DOWN))
	check(s.sit(bench[0].id).get("ok", false), "sit on the garden bench")
	check(s.command("machine_take", {"plot_id": plot}).get("error", "") == "seat_in_use", "the bench cannot be picked up while someone sits on it")
	s.stand()
	run(s, "machine_take", {"plot_id": plot})
	check(s.seats("farm").filter(func(x): return str(x.id).begins_with("farm:m")).is_empty(), "picked up, no seat left")


func test_tower_cushion_and_festival_seats() -> void:
	# 1. 室内散落坐垫（f_cushion）与斗虫塔观众席（bench / cushions）
	var asakura_cushions: Array = Seats.map_seats("room_asakura").filter(func(x): return x.pose == "floor")
	# 2026-11-22 朝仓家加密样板：客间茶桌 4（11-22 第二轮撤掉残局那套），正臣卧室 2，玄关矮桌 3，一楼共 9 个坐垫。
	check(asakura_cushions.size() == 9, "朝仓家一楼 9 个坐垫可跪坐（%d）" % asakura_cushions.size())
	var tower2: Array = Seats.map_seats("bug_tower_2f")
	var tower5: Array = Seats.map_seats("bug_tower_5f")
	check(tower2.size() == 6 and tower2.all(func(x): return x.pose == "chair" and not bool(x.get("back", true))), "斗虫塔 2 层 2 张长椅共 6 个座位（%d）" % tower2.size())
	check(tower5.size() == 6 and tower5.all(func(x): return x.pose == "floor"), "斗虫塔 5 层 2 排坐垫共 6 个跪坐点（%d）" % tower5.size())
	var s = new_session()
	# 长椅两人同坐（同一张长椅前两个座位）
	var b0: Dictionary = tower2[0]
	var b1: Dictionary = tower2[1]
	check(s.take_seat("npc.katayama_fumi", b0.id).ok and s.take_seat("npc.sakaki_reiji", b1.id).ok, "斗虫塔同一长椅可两人同坐")
	check(s.seated_in("bug_tower_2f").size() == 2, "两人同时显示在斗虫塔 2 层座位上")
	s.leave_seat("npc.katayama_fumi"); s.leave_seat("npc.sakaki_reiji")
	# 2. 节日会场：非节日无节日长凳，春 8 马戏团（bus_stop）有长凳且可两人同坐
	check(s.seats("bus_stop").filter(func(x): return str(x.id).find(":fest_") >= 0).is_empty(), "非节日 bus_stop 无节日布置座位")
	while int(s.view().day) < 8:
		check(s.advance_time(1200.0, false).ok, "推进到春 8 日")
	var fest_benches: Array = s.seats("bus_stop").filter(func(x): return str(x.id).find(":fest_bench_") >= 0)
	check(fest_benches.size() == 28, "春 8 巡回马戏团 14 张长凳共 28 个座位（长凳 11-21 改 3 格宽）（%d）" % fest_benches.size())
	check(s.take_seat("npc.fujino_sohei", fest_benches[0].id).ok and s.take_seat("npc.hamano_shokichi", fest_benches[1].id).ok, "节日长凳同一张可两人同坐")
	s.leave_seat("npc.fujino_sohei"); s.leave_seat("npc.hamano_shokichi")
	# 3. 夏 24 海上舟宴（shiomi_harbor）：3 张岸上宴席长桌共 24 个跪坐垫，散场后消失
	while int(s.view().day) < 52:
		check(s.advance_time(1200.0, false).ok, "推进到夏 24 日")
	var banquets: Array = s.seats("shiomi_harbor").filter(func(x): return str(x.id).find(":fest_banquet_table_") >= 0)
	check(banquets.size() == 24 and banquets.all(func(x): return x.pose == "floor" and str(x.art).ends_with("banquet_cushion.png")), "海上舟宴 3 张宴席长桌共 24 个独立 banquet_cushion 跪坐位（%d）" % banquets.size())
	check(banquets[0].face == "down" and banquets[4].face == "up", "宴席坐垫上排朝下、下排朝上")
	banquets[0].face = "right"
	var reread: Array = s.seats("shiomi_harbor").filter(func(x): return str(x.id).find(":fest_banquet_table_") >= 0)
	check(reread[0].face == "down", "节日座位的查询结果可独立修改，缓存不受影响")
	check(s.take_seat("npc.katayama_fumi", banquets[0].id).ok and s.take_seat("npc.hanai_kano", banquets[4].id).ok, "宴席长桌上下两排坐垫可同坐")
	s.leave_seat("npc.katayama_fumi"); s.leave_seat("npc.hanai_kano")
	while int(s.view().minute) < 1210:
		check(s.advance_time(20.0, false).ok, "推进到舟宴散场")
	check(s.seats("shiomi_harbor").filter(func(x): return str(x.id).find(":fest_") >= 0).is_empty(), "节日散场后节日座位撤下")


func test_katayama_concurrent_villagers() -> void:
	var s = new_session()
	while int(s.view().day) < 7:
		check(s.advance_time(1200.0, false).ok, "推进到春 7 日周日")
	var cur_min: int = int(s.view().minute)
	if 870 > cur_min:
		check(s.advance_time(float(870 - cur_min), false).ok, "推进到周日 14:30")
	# 2026-11-22 新稿日程：周日 14:00～15:30 叶太、修吾到片山家看辰夫的纸偶戏（原来是航、悠和文围牌桌）。查同时在屋里的几个人不挤一张椅子。
	var v: Dictionary = s.view()
	var seated := {}
	var inside := 0
	for ch in v.get("characters", []):
		var cid := str(ch.get("id", ""))
		if str(ch.get("area", "")) != "room_katayama" or bool(ch.get("walking", false)): continue
		inside += 1
		var seat: Dictionary = ch.get("seat", {})
		if seat.is_empty(): continue
		var sid := str(seat.get("id", ""))
		check(not seated.has(sid), "%s 占用独立的椅子 (%s)" % [cid, sid])
		seated[sid] = cid
	check(inside >= 3, "周日 14:30 片山家里同时有几个人（%d）" % inside)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_table()
	test_map_seats()
	test_home_seats()
	test_farm_bench()
	test_tower_cushion_and_festival_seats()
	test_katayama_concurrent_villagers()
	print("Clear farm seats: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
