extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 56 名村民（2026-11-07）：日程资料、站点、路线、屋子开门、店主在柜台、节日站位、交往和婚后去处、交谈存档，以及会话里的门锁、手环、交往命令。
## 规则见 docs/gameplay/村民日程设计.md；资料 config/villagers.json 由 tools/data/build_villagers.py 生成。
const Villagers = preload("res://runtime/villagers.gd")
const Routes = preload("res://runtime/villager_routes.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")


func ctx(day: int, minute: float, weather := "sun", extra := {}) -> Dictionary:
	var season: String = ["spring", "summer", "autumn", "winter"][((day - 1) / 28) % 4]
	var c := {"day": day, "minute": minute, "season": season, "weather": weather}
	c.merge(extra, true)
	return c


func who(view: Dictionary, name: String) -> Dictionary:
	for c in view.characters:
		if c.name == name: return c
	return {}


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_config()
	test_places()
	test_routes()
	test_days()
	test_night_reading()
	test_doors()
	test_shops()
	test_counter_handoffs()
	test_buy_through_shift_change()
	var village := Villagers.new()
	village.configure()
	for minute in [629.9,630.0,630.1]:
		var projected := village.view(ctx(41,minute))
		var father: Array = who(projected,"朝仓正臣").position
		var son: Array = who(projected,"朝仓直央").position
		check(Vector2i(father[0]/16,father[1]/16) != Vector2i(son[0]/16,son[1]/16), "御岳参拜点相邻两人各有站位")
	test_festivals()
	test_romance_rules()
	test_talk_and_save()
	test_dialogue_rotation_and_joint_festival()
	test_session()
	test_marriage()
	test_out_hours()
	test_life_tags()
	print("Clear farm villagers: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_config() -> void:
	var cfg := Villagers.config()
	check(cfg.people.size() == 56, "56 villagers")
	var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/npc_roster.json"))
	var roster_ids: Array = roster.people.map(func(p): return p.id)
	check(Villagers.ids() == roster_ids, "villagers follow the roster order")
	for p in roster.people:
		check(Villagers.romance(p.id) == bool(p.marriage_candidate), "romance flag matches the roster " + p.id)
	var v := Villagers.new()
	check(v.configure().ok, "schedule config is valid")
	check(cfg.relations.filter(func(r): return r.kind == "family").size() == 21, "21 households as family relations")
	check(cfg.relations.filter(func(r): return r.kind == "friend").size() == 66 and cfg.relations.filter(func(r): return r.kind.begins_with("romance_")).size() == 5, "新关系网：66 条朋友类关系、5 组可婚好感")
	check(cfg.rooms.size() == 28 and cfg.rooms.keys().all(func(r): return World.AREAS.has(r) and TileMaps.has(r)), "28 rooms are registered maps")
	# 每户住进自己那间屋子
	for id in cfg.people:
		var room := str(cfg.people[id].room)
		check(str(cfg.rooms[room].household) == str(cfg.people[id].household), "villager lives in the household room " + id)
	# 斗虫档位 1～10
	check(cfg.people.values().all(func(p): return int(p.duel.tier) >= 1 and int(p.duel.tier) <= 10 and not p.duel.favorites.is_empty()), "duel tiers 1-10")


func test_night_reading() -> void:
	var v := Villagers.new()
	check(v.configure().ok, "night reading schedule is valid")
	var readers := ["佐伯史郎", "南条律", "", "片山辰夫", "柏木美纪", "久野朔", ""]
	for i in readers.size():
		var day := 8 + i
		var minute := 1320 if i == 1 else 1190  # 2026-11-22 新稿南条律 22:30 睡，周二夜读挪到 21:30～22:25
		var opened := v.view(ctx(day, minute, "rain", {"flags": ["museum_built"]}))
		var inside: Array = opened.characters.filter(func(p): return p.area == "museum_1f")
		if readers[i] == "":
			check(inside.is_empty(), "no museum reader on night %d" % i)
			continue
		check(inside.size() == 1 and str(inside[0].name) == readers[i] and inside[0].activity == "看书" and not inside[0].walking,
			"the assigned reader is at the museum on night %d: %s" % [i, str(inside)])
		# 2026-11-22 新稿：博物馆没建好时这几位晚上照新稿各做各的（旧稿“在家看书”作废），只查不去博物馆。
		var unbuilt := v.view(ctx(day, minute, "rain"))
		check(str(who(unbuilt, readers[i]).area) != "museum_1f", "no museum visit before it is built on night %d" % i)
	var married_id := Villagers.id_by_name("南条律")
	var at_home := v.where(married_id, ctx(9, 1320, "rain", {"rel": {married_id: "married"}}))
	check(at_home.area == "home" and at_home.act == "看书", "a married reader uses their current home")
	var fireworks := Villagers.festival_on("summer", 16)
	var during := v.where(married_id, ctx(44, 1170, "sun", {"flags": ["museum_built"], "festival": fireworks}))
	check(during.act == Villagers.FESTIVAL_ACT, "the fireworks schedule keeps its evening slot")
	# 2026-11-22 新稿南条律 22:30 睡，夜读挪到 21:30，和花火祭夜场重叠，节日那晚不再去博物馆（不查散场后去看书）。


func test_places() -> void:
	var cfg := Villagers.config()
	for id in cfg.places:
		var p: Dictionary = cfg.places[id]
		if str(p.area) == "": continue
		var at := Vector2(p.at[0], p.at[1])
		check(World.AREAS.has(p.area) and Routes.walkable(str(p.area), at), "place is walkable " + id)
	# 店的交易点就是室内的柜台前，和地图点位表一致
	for sid in cfg.shops:
		var s: Dictionary = cfg.shops[sid]
		check(Map.SITES.has(sid) and str(Map.SITES[sid].area) == str(s.area) and Vector2(Map.SITES[sid].position[0], Map.SITES[sid].position[1]).distance_to(Vector2(s.position[0], s.position[1])) < 1.0, "shop site matches the counter " + sid)


func test_routes() -> void:
	# 室内到室外、跨图都走得通；不穿过玩家农场
	# 2026-11-09 室内按住户重做格局：屋里的起止点读布局的点位；卧室在二楼的要先下楼
	var desk: Vector2 = TileMaps.facts("room_school").points["课桌"]
	var a := Routes.route("room_kashiwagi", TileMaps.facts("room_kashiwagi").points["家里"], "room_school", desk)
	check(a.ok and a.legs.size() >= 3, "home to school goes through doors")
	var b := Routes.route("room_forester", TileMaps.facts("room_forester").points["家里"], "room_school", desk)
	check(b.ok and b.legs.all(func(l): return l.area != "farm"), "forest to school avoids the player's farm")
	var up := Routes.route("room_kashiwagi_2f", TileMaps.facts("room_kashiwagi_2f").points["床边·柏木铃"], "room_school", desk)
	check(up.ok and up.legs[0].area == "room_kashiwagi_2f" and up.legs.any(func(l): return l.area == "room_kashiwagi"), "upstairs bedroom to school goes down the stairs")
	var c := Routes.route("room_hamano", TileMaps.facts("room_hamano").points["家里"], "sakurazaka", Vector2(608, 800))
	check(c.ok and c.length > 30.0, "harbor to the park is a long walk")


func test_days() -> void:
	var v := Villagers.new()
	v.configure()
	# 第 2 天周二晴天：8 点孩子们去学校、10 点店主在柜台、23 点都在家
	var at8 := v.view(ctx(2, 600))
	check(who(at8, "柏木铃").area == "room_school", "child in school at 10:00")
	check(who(at8, "松原恒介").area == "room_grocery" and v.keeper_present("mira_grocery", ctx(2, 600)), "grocer at the counter")
	check(who(at8, "滨野凑").area == "" and not who(at8, "滨野凑").visible, "fisherman is out at sea")
	# 村民生活改造（用户 2026-11-12）：最晚 2:00 到家，夜猫子可以在外面待到 1:30；过了自己的睡觉时间都在屋里睡着
	var late := v.view(ctx(2, 1545))
	for ch in late.characters:
		check(str(ch.area).begins_with("room_") and not ch.available, "2:00 前人人到家睡下 " + str(ch.id))
	for ch in v.view(ctx(2, 1400)).characters:
		if float(Villagers.person(str(ch.id)).sleep) <= 1400.0:
			check(str(ch.area).begins_with("room_"), "23:20 前睡的人 23:20 在家 " + str(ch.id))
	# 同一个地方换件事不瞬移（2026-11-11 检查）：三枝航 16:30 从杂货店往家走，17:00 那段“在家”要等走到；
	# 全员一周里每段都不早于上一段走到的时候。
	var errand := v.view(ctx(1, 1030, "wind"))
	check(who(errand, "三枝航").walking, "wataru is still walking home from the grocery at 17:10")
	var early := []
	for day in range(1, 8):
		var c: Dictionary = v._ctx(ctx(day, 600))
		for id in Villagers.ids():
			var legs: Array = v._plan(id, c)
			for i in range(1, legs.size()):
				if legs[i].route.is_empty() and legs[i].area == legs[i - 1].area and legs[i].pos.distance_to(legs[i - 1].pos) < 0.5 and float(legs[i].dep) < float(legs[i - 1].arr):
					early.append("%s 第 %d 天 %s" % [Villagers.name_of(id), day, str(legs[i].act)])
	check(early.is_empty(), "nobody pops to a place before walking there: " + str(early.slice(0, 5)))
	# 雨天：渔夫在家补网，孩子放学直接回家
	var rain := v.view(ctx(2, 600, "rain"))
	check(who(rain, "滨野凑").area == "room_hamano", "fisherman mends nets at home in rain")
	var rain_after := v.view(ctx(2, 930, "rain"))
	check(str(who(rain_after, "柏木铃").area) in ["room_kashiwagi", "room_kashiwagi_2f", "sakurazaka", "room_school"], "child heads home after school in rain")  # 11-18 起孩子在家空闲时回二楼自己房间
	# 雪天打雪仗、周三晚片山家牌局是旧日程的安排，2026-11-22 换成村民新稿后不再查。
	# 周三杂货店休息：掌柜暂不在柜前
	var wed := v.view(ctx(3, 660))
	check(not v.keeper_present("mira_grocery", ctx(3, 660)), "grocer rests on Wednesday")
	# 惊蛰宫修好拜殿后，守一白天在拜殿；修好钟楼早晚敲钟
	var before := v.view(ctx(2, 700))
	check(who(before, "久世守一").location_id != "misake/惊蛰宫拜殿前", "priest is not in the unrepaired worship hall at the start")
	var hall := v.view(ctx(2, 700, "sun", {"repairs": 3, "repaired": ["ruin_01", "ruin_02", "ruin_03"]}))
	check(who(hall, "久世守一").location_id == "misake/惊蛰宫拜殿前", "priest in the worship hall once repaired")
	var bell := v.view(ctx(2, 370, "sun", {"repairs": 7, "repaired": ["ruin_01", "ruin_02", "ruin_03", "ruin_04", "ruin_05", "ruin_06", "ruin_07"]}))
	check(who(bell, "久世守一").activity in ["敲晨钟", "在路上", "赶路"], "priest rings the bell once the tower is repaired")
	# 被挡住的图打通前不去
	var day_rot := 3
	var cedar := v.view(ctx(day_rot, 660, "sun", {"unlocked": ["cedar_forest"]}))
	var closed := v.view(ctx(day_rot, 660))
	check(who(closed, "早濑诚一").area != "cedar_forest", "forester skips the blocked cedar forest")
	check(who(cedar, "早濑诚一").area in ["cedar_forest", "cicada_forest", "room_forester"], "forester patrols the cedar forest once unlocked")


func test_doors() -> void:
	check(Villagers.door_open("room_grocery", 600, 1, false), "grocery house open at 10:00")
	check(not Villagers.door_open("room_grocery", 1300, 1, false), "grocery house locked at 21:40")
	check(not Villagers.door_open("room_bug_shop", 700, 0, false), "insect shop locked on its rest day")
	check(not Villagers.door_open("room_school", 600, 5, false), "school locked on Saturday")
	check(not Villagers.door_open("room_bug_shop", 700, 2, true), "insect shop locked on festival days")
	# 斗虫馆在用品店后屋，周二到周日开到 21:00、周六擂台赛 18:00～21:00（2026-11-12）：门要开到 21:00，玩家才进得去
	check(Villagers.door_open("room_bug_shop", 1200, 5, false) and Villagers.door_open("room_bug_shop", 1250, 1, false), "斗虫馆开门的晚上（周六擂台赛 20:00、周二 20:50）用品店的门开着")
	check(not Villagers.door_open("room_bug_shop", 1265, 5, false) and not Villagers.door_open("room_bug_shop", 1200, 0, false), "21:00 以后、周一晚上用品店的门锁着")
	check(Villagers.door_open("room_mayor", 600, 2, true), "homes stay open on festival days")
	check(Villagers.hours_text("room_bug_shop").contains("周一"), "hours text names the closed weekday")
	# 店门和营业时间一样（2026-11-11 主管定，玩家体验报告第 7 条）：已接进游戏的店，屋门开、锁的时间就是店的营业时间
	var rooms: Dictionary = Villagers.config().rooms
	var shops: Dictionary = preload("res://runtime/game_economy.gd").shops()
	for id in preload("res://runtime/clear_farm_map.gd").SITES:
		var area := str(preload("res://runtime/clear_farm_map.gd").SITES[id].area)
		if not area.begins_with("room_") or not rooms.has(area) or not shops.has(id): continue
		# 斗虫用品店后屋是斗虫馆（2026-11-12）：门关得和柜台、斗虫馆里晚的那个一样
		var close := int(shops[id].close)
		if id == "ahu_insect_shop": close = maxi(close, preload("res://runtime/dojo_config.gd").CLOSE_MINUTE)
		check(int(rooms[area].open) == int(shops[id].open) and int(rooms[area].close) == close, "%s 的门 %d–%d 和营业 %d–%d 一样" % [id, int(rooms[area].open), int(rooms[area].close), int(shops[id].open), close])


func test_shops() -> void:
	var v := Villagers.new()
	v.configure()
	check(v.keeper_present("mira_grocery", ctx(2, 600)), "grocer at the counter on Tuesday 10:00")
	# 花井餐馆晚上开到 23:00（村民生活改造 2026-11-12）：佳乃唱歌、打牌时结衣顶柜台
	check(v.keeper_present("hanai_restaurant", ctx(1, 1350)) and v.keeper_present("hanai_restaurant", ctx(5, 1200)) and v.keeper_present("hanai_restaurant", ctx(3, 1140)), "餐馆周一 22:30、周五 20:00、周三 19:00 柜台都有人")
	check(Villagers.door_open("room_restaurant", 1370, 0, false) and not Villagers.door_open("room_restaurant", 1385, 0, false), "餐馆门开到 23:00")
	check(not v.keeper_present("hanai_restaurant", ctx(2, 1200)), "周二餐馆休息，柜台没人")
	check(not v.keeper_present("mira_grocery", ctx(3, 600)), "nobody at the grocery counter on Wednesday")
	check(v.keeper_present("mira_grocery", ctx(2, 735)), "someone covers the counter at lunch")
	check(v.keeper_present("laozhou_fishing", ctx(2, 600)), "fishing stall keeper on a sunny day")
	check(v.keeper_present("laozhou_fishing", ctx(2, 600, "fog")) and not v.keeper_present("laozhou_fishing", ctx(2, 600, "rain")), "fishing stall opens in fog, closes in rain")
	check(not v.keeper_present("ahu_insect_shop", ctx(1, 700)), "insect shop keeper rests on Monday")
	check(v.keeper_present("ahu_insect_shop", ctx(2, 700)), "insect shop keeper on Tuesday")
	check(not v.keeper_present("saturday_market", ctx(6, 600)), "market stall empty before the chapter opens")
	check(v.keeper_present("saturday_market", ctx(6, 600, "sun", {"flags": ["saturday_market"]})), "market stall on Saturday once opened")


func test_counter_handoffs() -> void:
	var village := Villagers.new()
	village.configure()
	for sid in ["laozhou_fishing","laotie_blacksmith","hanai_restaurant"]:
		var shop: Dictionary = Villagers.config().shops[sid]
		var hours: Dictionary = Villagers.Economy.Rules.SHOPS[sid]
		for weekday in 7:
			if weekday in shop.closed_weekdays.map(func(w): return int(w)): continue
			var day := 8 + weekday
			var c := village._ctx(ctx(day, hours.open))
			var probes := [float(hours.open),float(hours.close)-0.01]
			for keeper in shop.keepers:
				for leg in village._plan(keeper,c):
					for t in [leg.dep,leg.arr]:
						for offset in [-0.01,0.0,0.01]:
							if t+offset >= hours.open and t+offset < hours.close: probes.append(t+offset)
			for minute in probes:
				check(village.keeper_present(sid,ctx(day,minute)), "%s 日%d %.3f 营业可交易" % [sid,day,minute])


## 在三个实际柜台询价并购买。时钟按游戏自己的十分钟步长连同余数推进。
func test_buy_through_shift_change() -> void:
	for sid in ["laozhou_fishing", "laotie_blacksmith", "hanai_restaurant"]:
		var s = new_session()
		if sid == "hanai_restaurant":
			for i in 2:
				home(s)
				run(s, "sleep")
		fixture_resources(s, 100000, [])
		at_site(s, sid)
		var hours: Dictionary = Villagers.Economy.Rules.SHOPS[sid]
		var times := [float(hours.open)]
		if sid == "laotie_blacksmith": times.append_array([720.0, 721.0])
		if sid == "hanai_restaurant": times.append_array([1260.0, 1265.0])
		times.append(float(hours.close)-0.1)
		var previous := 360.0
		var offer := ""
		for t in times:
			var interval := float(s.Clock.SPEEDS[s.Clock.defaults().speed])
			check(s.advance_time((t-previous)*interval/10.0, false).ok, "营业时钟推进")
			previous = t
			if offer == "":
				for o in s.Economy.offers():
					if o.shop != sid: continue
					if s.quote_trade("buy", {"offer_id":o.reference_id,"quantity":1}).ok:
						offer = o.reference_id
						break
			var args := {"offer_id":offer,"quantity":1}
			check(offer != "" and s.quote_trade("buy",args).ok and s.command("buy",args).ok, "%s %.1f 能在柜台报价并购买" % [sid,t])


func test_festivals() -> void:
	var cfg := Villagers.config()
	check(cfg.festivals.size() == 10, "10 annual festivals")
	for id in cfg.festivals:
		var f: Dictionary = cfg.festivals[id]
		check(Villagers.festival_on(str(f.season), int(f.day)) == id, "festival date lookup " + id)
		for ph in f.phases:
			check(ph.positions.size() == 56, "everyone stands at %s" % id)
			var used := {}
			for pid in ph.positions:
				var p: Array = ph.positions[pid]
				var key := "%s:%d,%d" % [p[0], int(p[1]), int(p[2])]
				check(not used.has(key) and Routes.walkable(str(p[0]), Vector2(p[1], p[2])), "festival spot is free and walkable %s %s" % [id, pid])
				used[key] = true
	var v := Villagers.new()
	v.configure()
	var circus := v.view(ctx(8, 700, "sun", {"festival": "festival.spring_circus"}))
	check(circus.characters.all(func(c): return c.area == "bus_stop" and c.activity == "过节"), "everyone at the circus")
	var after := v.view(ctx(8, 1090, "sun", {"festival": "festival.spring_circus"}))
	check(who(after, "松原恒介").area == "room_grocery", "villagers go straight home after the festival")
	# 节日当天店铺全天休息（开场前店主也不在柜台）
	check(not v.keeper_present("mira_grocery", ctx(8, 560, "sun", {"festival": "festival.spring_circus"})), "shops closed on festival days")
	# 惊蛰宫完全修好后斗虫大会改在庭院；天镜湖打通后钓鱼大会改在湖边
	check(str(Villagers.festival_phases("festival.summer_insect_tournament", 11, [])[0].center[0]) == "misake", "bug cup moves to the temple garden")
	check(str(Villagers.festival_phases("festival.autumn_fishing", 0, [])[0].center[0]) == "shiomi_harbor", "fishing cup at the harbor before the lake opens")
	check(str(Villagers.festival_phases("festival.autumn_fishing", 0, ["mirror_lake"])[0].center[0]) == "mirror_lake", "fishing cup at the lake once it opens")


func test_romance_rules() -> void:
	var v := Villagers.new()
	v.configure()
	var yui := Villagers.id_by_name("花井结衣")
	var haruto := Villagers.id_by_name("松原晴人")
	# 旧日程的暧昧组（晴人和结衣周二傍晚散步）随旧关系网作废，2026-11-22 换成村民新稿后不再查。
	# 交往中每周两个傍晚在约会点等玩家
	var waits := 0
	for day in range(1, 8):
		var at := v.view(ctx(day, 1150, "sun", {"rel": {haruto: "dating"}}))
		if who(at, "松原晴人").activity == "等你约会": waits += 1
	check(waits == 2, "a partner waits for a date two evenings a week")
	# 婚后：在家的住农场院子，上班的照常上班、晚上回农场
	var home_spouse := v.view(ctx(2, 700, "sun", {"rel": {yui: "married"}}))
	check(who(home_spouse, "花井结衣").area == "farm", "stay-at-home spouse helps on the farm")
	var work_spouse := v.view(ctx(2, 700, "sun", {"rel": {haruto: "married"}}))
	check(who(work_spouse, "松原晴人").area == "room_grocery", "working spouse still works")
	var evening := v.view(ctx(2, 1300, "sun", {"rel": {haruto: "married"}}))
	check(who(evening, "松原晴人").area == "home", "working spouse sleeps at the farm house")
	# 婚后保留完整工作段：不能漏掉邮务员下午的两段工作，也不能让虫具店主提前一小时下班。
	var yuma := Villagers.id_by_name("橘悠真")
	var reiji := Villagers.id_by_name("榊怜司")
	var yuma_context := v._ctx(ctx(2, 870, "sun", {"rel": {yuma: "married"}}))
	check(v._engine.resolve(yuma, 870, yuma_context).place == "bus_stop/巴士站牌", "婚后邮务员下午仍去终点站接驳")
	check(v._engine.resolve(yuma, 990, yuma_context).place == "room_post/柜台后", "婚后邮务员下午回邮务站收件")
	check(v._engine.resolve(yuma, 1030, yuma_context).place == "home/家里", "婚后邮务员按原下班时刻回农场")
	check(v.keeper_present("ahu_insect_shop", ctx(2, 1050, "sun", {"rel": {reiji: "married"}})), "婚后虫具店主在17点半仍在柜台")
	var sunday := v._ctx(ctx(7, 990, "sun", {"rel": {yuma: "married"}}))
	check(v._engine.resolve(yuma, 990, sunday).place == "home/家里", "婚后保留原职业休息日")
	var holiday := v._ctx(ctx(8, 990, "sun", {"rel": {yuma: "married"}, "festival": "festival.spring_circus"}))
	check(v._engine.resolve(yuma, 990, holiday).place == "home/家里", "婚后工作规则在节日仍停用")
	var nao := Villagers.id_by_name("朝仓直央")
	var rainy := v._ctx(ctx(2, 660, "rain", {"rel": {nao: "married"}}))
	check(v._engine.resolve(nao, 660, rainy).place == "room_shrine_office/柜台后", "婚后保留坏天气室内工作规则")


func test_talk_and_save() -> void:
	var v := Villagers.new()
	v.configure()
	var id := Villagers.id_by_name("松原恒介")
	var first := v.register_talk(id, ctx(2, 600))
	check(first.ok and first.dialogue_key == "first" and str(first.text) != "", "first meeting line")
	var second := v.register_talk(id, ctx(2, 610))
	check(second.ok and str(second.text) != "", "daily line")
	var asleep := v.register_talk(id, ctx(2, 1400))
	check(not asleep.ok and asleep.error == "npc_unavailable", "cannot talk to someone asleep")
	var snap := v.snapshot()
	var w := Villagers.new()
	w.configure()
	check(w.restore(snap, ctx(2, 620)).ok and w.snapshot() == snap, "talk record round trip")
	var bad := snap.duplicate(true)
	bad.talks[id].met = false
	check(not w.restore(bad, ctx(2, 620)).ok, "inconsistent talk record rejected")


func test_dialogue_rotation_and_joint_festival() -> void:
	var v := Villagers.new()
	v.configure()
	var id := "npc.fujino_sohei"
	var heard := []
	for day in range(1, 29):
		for slot in [1, 2, 3]:
			var line := v.register_talk(id, ctx(day, 750))
			check(line.ok, "一季连续交谈成功")
			if slot < 3 and line.ok:
				check(not line.text in heard, "会话一季正文无重复")
				heard.append(line.text)
		var snapshot := v.snapshot()
		var loaded := Villagers.new()
		loaded.configure()
		check(loaded.restore(snapshot, ctx(day, 750)).ok, "一季避重记录可存读")
		var ending := v.register_talk(id, ctx(day, 750))
		check(loaded.register_talk(id, ctx(day, 750)).text == ending.text, "读档后收尾不重抽")
		for i in range(70): v.register_talk(id, ctx(day, 750))
		check(v.snapshot().talks[id].today.size() == snapshot.talks[id].today.size(), "反复交谈不追加重复ID")
	check(v.snapshot().talks[id].recent.size() == 27, "保存本季前27天说过的句子")
	var old := v.snapshot()
	old.talks[id].recent = old.talks[id].recent.slice(-3)
	check(v.restore(old, ctx(28, 750)).ok, "旧版三天记录继续兼容")
	var f := Villagers.festival("festival.joint_festival")
	check(f.get("dialogues", {}).size() == 56, "联合祭典导出全员台词")
	var during := ctx(30, 600, "sun", {"festival": "festival.joint_festival", "repairs": 11})
	var joint := Villagers.new()
	joint.configure()
	for npc in Villagers.ids():
		var first := joint.register_talk(npc, during)
		check(first.ok and first.dialogue_key == "first", "祭典初见仍先自我介绍 " + npc)
		var spoken := joint.register_talk(npc, during)
		# 祭典那天正好过生日的（朝仓千夏生日是第 30 天）先说生日的话、再说祭典的话（register_talk 里生日排在祭典前面）。
		if Villagers.is_birthday(npc, 30):
			check(spoken.ok and spoken.dialogue_key == "birthday", "祭典当天过生日先说生日的话 " + npc)
			spoken = joint.register_talk(npc, during)
		check(spoken.ok and spoken.dialogue_key == "festival" and spoken.text == "\n".join(f.dialogues[npc]), "普通交谈显示两句联合祭典正文 " + npc)
		check(joint.snapshot().talks[npc].count == 1, "祭典专句不占日常段数 " + npc)
		check(joint.register_talk(npc, during).dialogue_key != "festival", "祭典当天专句只说一次 " + npc)
	var saved := joint.snapshot()
	var restored := Villagers.new()
	restored.configure()
	check(restored.restore(saved, during).ok, "祭典已说状态可存读")
	check(restored.register_talk(id, during).dialogue_key != "festival", "读档不重播祭典专句")
	check(restored.register_talk(id, ctx(31, 750)).dialogue_key != "festival", "次日不残留祭典台词")
	var before := Villagers.new()
	before.configure()
	before.register_talk(id, ctx(30, 510, "sun", {"festival": "festival.joint_festival"}))
	check(before.register_talk(id, ctx(30, 510, "sun", {"festival": "festival.joint_festival"})).dialogue_key != "festival", "开场前不说正在会场的专句")
	check(before.register_talk(id, ctx(30, 1100, "sun", {"festival": "festival.joint_festival"})).dialogue_key != "festival", "散场后不说正在会场的专句")


func test_session() -> void:
	var s = new_session()
	# 门：村长家 8:00 开馆迎客，6:00 锁着；进屋落在“进门”，出门回到门口
	var lane: Dictionary = TileMaps.facts("sakurazaka")
	var door: Dictionary = lane.exits.filter(func(e): return e.kind == "门" and str(e.to) == "room_村长家")[0]
	goto(s, "sakurazaka", TileMaps.exit_rect(door).get_center() + Vector2(0, 16))
	check(World.tile_door_at("sakurazaka", s.player_position) == door.name, "standing at the door finds it")
	var locked = s.travel_tile(door.name)
	check(locked.get("error", "") == "door_locked" and str(locked.get("hours", "")).begins_with("8:00") and s.current_area() == "sakurazaka", "the house is locked at 6:00")
	while int(s.view().minute) < 540: check(s.advance_time(30.0, false).ok, "wait for the morning")
	check(s.travel_tile(door.name).ok and s.current_area() == "room_mayor" and s.player_position.distance_to(TileMaps.facts("room_mayor").points["进门"]) < 1.0, "the door opens at 8:00")
	var out: Dictionary = TileMaps.facts("room_mayor").exits[0]
	s.set_player_position(TileMaps.exit_rect(out).get_center())
	check(s.travel_tile(out.name).ok and s.current_area() == "sakurazaka" and s.player_position.distance_to(lane.points["村长家门口"]) < 1.0, "leaving returns to the door")
	# 竹编手环：森田木工坊照原件货单卖（营业、店主在柜台时）
	fixture_resources(s, 2000, [])
	at_site(s, "azhu_workshop")
	var offer := ""
	for o in Session.Economy.offers():
		if o.item == "bamboo_bracelet" and o.shop == "azhu_workshop": offer = o.reference_id
	check(offer != "", "the source offer sells the bamboo bracelet at the workshop")
	var bought = run(s, "buy", {"offer_id": offer, "quantity": 1})
	check(bought.get("ok", false) and s._quantity("bamboo_bracelet") == 1 and int(s.view().money) == 1000, "the bracelet costs the source price 1000G")
	# 交往：要 10 心（还有 9 心心愿），现在心愿还没接，送不出去；没手环、对不可结婚的人都不行
	var haruto = Villagers.id_by_name("松原晴人")
	var at := _at(s, haruto)
	goto(s, str(at.area), Vector2(at.position[0], at.position[1]))
	reject(s, "dating_start", {"npc_id": haruto}, "dating needs ten hearts")
	reject(s, "propose", {"npc_id": haruto}, "proposal needs dating first")
	var mayor_id = "npc.fujino_sohei"
	at = _at(s, mayor_id)
	goto(s, str(at.area), Vector2(at.position[0], at.position[1]))
	reject(s, "dating_start", {"npc_id": mayor_id}, "the mayor is not a marriage candidate")
	# 掌柜暂不在柜前就买不了：周三杂货店休息
	check(s.save_game(temp_root + "/villagers_session.json").ok, "save with villagers")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(temp_root + "/villagers_session.json").ok and loaded.view().characters.size() == 56, "villagers reload")


## 从交往到结婚走一遍（用户 2026-11-07：心愿先给占位条件，好让结婚能走到）：前面的心愿和心级用存档改好，
## 手环、戒指、过夜都走真的命令。
func test_marriage() -> void:
	var s = new_session()
	var id = Villagers.id_by_name("松原晴人")
	_patch_social(s, id, {"points": 1000, "wishes": [1, 3, 5, 7, 9]})
	fixture_resources(s, 1000, [{"id": "bamboo_bracelet", "quantity": 1, "quality": 0}, {"id": "star_ring", "quantity": 1, "quality": 0}])
	while int(s.view().minute) < 420: check(s.advance_time(30.0, false).ok, "wait until he is up")
	var at := _at(s, id)
	goto(s, str(at.area), Vector2(at.position[0], at.position[1]))
	run(s, "dating_start", {"npc_id": id})
	check(str(s.view().social[id].npc.relationship) == "dating" and s._quantity("bamboo_bracelet") == 0, "the bracelet starts dating")
	reject(s, "propose", {"npc_id": id}, "a proposal needs fourteen hearts")
	_patch_social(s, id, {"points": 1400, "wishes": [1, 3, 5, 7, 9, 11, 13]})
	at = _at(s, id)
	goto(s, str(at.area), Vector2(at.position[0], at.position[1]))
	var proposed = run(s, "propose", {"npc_id": id})
	check(str(s.view().social[id].npc.relationship) == "engaged" and int(proposed.result.romance.wedding_day) == int(s.view().day) + 3 and s._quantity("star_ring") == 0, "the ring is accepted, the wedding in three days")
	for i in 3:
		home(s); run(s, "sleep")
	check(str(s.view().social[id].npc.relationship) == "married" and int(s.view().social[id].npc.wedding_day) == int(s.view().day), "married on the third morning")
	while int(s.view().minute) < 700: check(s.advance_time(30.0, false).ok, "wait for noon")
	check(str(_at(s, id).area) == "room_grocery", "the spouse still works at the grocery")
	while int(s.view().minute) < 1380: check(s.advance_time(30.0, false).ok, "wait for the night")
	check(str(_at(s, id).area) == "home", "the spouse sleeps in the player's house")
	check(s.save_game(temp_root + "/married.json").ok, "save married")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(temp_root + "/married.json").ok and str(loaded.view().social[id].npc.relationship) == "married", "marriage survives a reload")


func _patch_social(s, id: String, fields: Dictionary) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	for k in fields: doc.state.domains.game.social.npcs[id][k] = fields[k]
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "social fixture valid")
	s.ledger = candidate


func _at(s, id: String) -> Dictionary:
	for c in s.live_characters():
		if str(c.id) == id: return c
	return {}


## 最早 6:00 从家里出门、最晚 2:00 到家（用户 2026-11-12 定）：一天的第一段在自己家里，早起干活的从家走过去（不跑）；
## 最后一段在自己家里。春夏秋冬各挑一个工作日、一个休息日，晴天和雨天都看。
func test_out_hours() -> void:
	var v := Villagers.new()
	v.configure()
	var first_bad := []
	var last_bad := []
	var walked := true
	for day in [3, 6, 31, 34, 59, 62, 87, 90]:
		for weather in ["sun", "rain"]:
			var c: Dictionary = v._ctx(ctx(day, 600, weather))
			for id in Villagers.ids():
				var legs: Array = v._plan(id, c)
				if legs.is_empty(): continue
				if not v._in_own_house(id, str(legs[0].place)): first_bad.append("%s 第%d天 %s" % [Villagers.name_of(id), day, str(legs[0].place)])
				if not v._in_own_house(id, str(legs[-1].place)): last_bad.append("%s 第%d天 %s" % [Villagers.name_of(id), day, str(legs[-1].place)])
				var opening_shift: bool = id == Villagers.id_by_name("滨野庄吉") and legs.size() > 1 and legs[1].place == Villagers.config().shops.laozhou_fishing.keeper_place
				if opening_shift: check(is_equal_approx(legs[1].arr, 360.0), "开摊前从家步行，六点准时到柜")
				if not opening_shift and legs.size() > 1 and float(legs[1].dep) < 360.0: first_bad.append("%s 第%d天 %.0f 分就出门" % [Villagers.name_of(id), day, float(legs[1].dep)])
	for name in ["滨野庄吉", "田所仁", "田所澄江"]:
		var id := Villagers.id_by_name(name)
		var legs: Array = v._plan(id, v._ctx(ctx(3, 600)))
		if legs.size() < 2 or float(legs[1].get("speed", 3.75)) > float(Villagers.config().get("walk", 3.75)): walked = false
	check(first_bad.is_empty(), "一天的第一段都在自己家里、6:00 以后才出门：%s" % str(first_bad.slice(0, 6)))
	check(last_bad.is_empty(), "一天的最后一段都在自己家里：%s" % str(last_bad.slice(0, 6)))
	check(walked, "早起干活的庄吉、仁、澄江从家里步行，不跑")


## 村民生活改造的场合标签（2026-11-12）：补充台词按这些挑。
func test_life_tags() -> void:
	var v := Villagers.new()
	v.configure()
	var osamu := Villagers.id_by_name("高桥修")
	var shogo := Villagers.id_by_name("花井庄吾")
	var friday := 5  # 第 5 天是周五
	var bar := {"place": "room_restaurant/餐桌", "area": "room_restaurant", "act": "喝一杯"}
	var t1: Array = v._place_tags(osamu, bar, ctx(friday, 1170))
	check("restaurant_evening" in t1 and "friday_party" in t1, "周五晚上修在餐馆：餐馆晚上、周五小聚")
	check(not "friday_party" in v._place_tags(osamu, bar, ctx(3, 1170)), "周三晚上在餐馆不算周五小聚")
	check("evening_shop" in v._place_tags(shogo, {"place": "room_restaurant/灶台后", "area": "room_restaurant", "act": "做菜"}, ctx(3, 1200)) and not "restaurant_evening" in v._place_tags(shogo, {"place": "room_restaurant/灶台后", "area": "room_restaurant", "act": "做菜"}, ctx(3, 1200)), "花井一家晚上在店里是看店，不是客人")
	check("evening_out" in v._place_tags(osamu, {"place": "shop_street/广场", "area": "shop_street", "act": "乘凉"}, ctx(3, 1200)) and not "evening_out" in v._place_tags(osamu, {"place": "shop_street/广场", "area": "shop_street", "act": "乘凉"}, ctx(3, 900)), "18:00 后在广场算晚上在外，下午不算")
	var home_act: Array = v._place_tags(osamu, {"place": "room_takahashi/家里", "area": "room_takahashi", "act": "做模型"}, ctx(3, 900))
	check("at_home" in home_act and "home_activity" in home_act and not "home_activity" in v._place_tags(osamu, {"place": "room_takahashi/家里", "area": "room_takahashi", "act": "在家"}, ctx(3, 900)), "在家做模型算在家做事，干站着“在家”不算")
	check("onsen" in v._place_tags(osamu, {"place": "cloud_onsen/露天温泉池", "area": "cloud_onsen", "act": "泡温泉"}, ctx(3, 900)), "在云隐温泉")
	for place in ["room_onsen_men_change/男更衣处", "cloud_onsen/入口"]:
		check("onsen" not in v._place_tags(osamu, {"place": place, "act": "换衣服"}, ctx(3, 900)), "换衣、过路时不会说泡汤对白")
	check("stall_keeper" in v._place_tags(osamu, {"place": "furinkoji/共用水井", "area": "furinkoji", "act": "摆关东煮摊"}, ctx(3, 1150)), "摆季节小摊")
	# 便宜的假坐法、泡汤姿势 11-12 停用（用户不满意）；2026-11-15 56 位村民的正式姿势图到了（npc_sprite.gd 画 pose.png），重新打开
	check(Villagers.stance_of("room_restaurant", "room_restaurant/座位3", "喝一杯") == "sit" and Villagers.stance_of("cloud_onsen", "cloud_onsen/露天温泉池", "泡温泉") == "soak"
		and Villagers.stance_of("shop_street", "shop_street/广场", "乘凉") == "", "座位上坐着、露天温泉池里泡汤，别处站着")
	var sit_face: Dictionary = v._seg(osamu, {"at": 1170, "place": "room_restaurant/座位1", "act": "喝一杯"})
	var bar_face: Dictionary = v._seg(osamu, {"at": 1170, "place": "room_restaurant/吧台座2", "act": "喝一杯"})
	# 2026-11-16：座位在凳子南边一格，人对着北边的桌子坐到凳子上（背对镜头）；吧台座照旧背对着
	check(sit_face.face == "up" and bar_face.face == "up", "座位、吧台座都朝北边的桌子、柜台坐")
