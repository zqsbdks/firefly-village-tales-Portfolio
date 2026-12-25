extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 地图通行和村民过关卡（2026-11-11，“地图与世界”全面检查）：
## 1. 关卡（倒木、落石、断桥）打通后，村民去关卡后面那几张图的路线走得通（以前找路时关卡格一直算挡路，人直接闪现过去）；
## 2. 22 张户外图的每扇门、每个出口都能从这张图的落脚点走到（关卡全开时）；
## 3. 屋里和伏流洞（有岩顶）不受天气：冰雹不扣血（天气画面、雾、大风走路在界面里同样看 World.sheltered）；
## 4. 门后还没有屋子的六扇门（原来七扇，温泉汤屋 2026-11-12 做了室内），按互动键提示“门锁着。”（主管 2026-11-11 定）；
## 5. 樱坂两道石垣开了口子，出入口两两之间找路不超过直线的 1.5 倍（主管 2026-11-11 定）；
## 6. 商店街改版：广场神木的树干挡路、树冠底下能走，主街有路灯（夜里亮），告示板、广场、早市的点位站得住；
## 7. 农场改版：牧棚摆上了（挡路、不能耕），门前的路和畜栏走得到；池塘岸边照旧能钓。
## 8. 村民生活改造的点位（2026-11-12）：汤屋男汤、女汤泡汤处（村民能站的池子格）、足汤、长椅座位、看星处、季节小摊空地。
## 完整的检查（室内、互动点、每天随机点、56 人一年的日程）在 tools/qa/world_audit/world_audit.gd，报告在 reports/world_audit_20261111/。
const Villagers = preload("res://runtime/villagers.gd")
const WorldObjects = preload("res://runtime/world_objects.gd")
const Routes = preload("res://runtime/villager_routes.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const Loc = preload("res://runtime/localization.gd")
const LAYOUTS :="res://tools/art/map_grid/layouts/"
## 已知挡住、暂时不查的门（现在没有：风铃巷野村家门口 2026-11-11 遗留问题会话已打通）。
const KNOWN_BLOCKED := []


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	test_gate_routes()
	test_outdoor_doors_reachable()
	test_shelter()
	test_shut_doors()
	test_sakurazaka_detour()
	test_shop_street_plaza()
	test_farm_barn_and_ponds()
	test_village_life_spots()
	test_farm_debris()
	test_wild_groves()
	await test_shut_doors_ui()
	print("Clear farm world routes: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _place(id: String) -> Dictionary:
	var p := Villagers.place(id)
	return {"area": str(p.area), "pos": Vector2(p.at[0], p.at[1])}


func test_gate_routes() -> void:
	# 每个关卡挑一段日程里真有的路（关卡后面那张图都要带“打通了”的条件才去）
	var pairs := [
		["cicada_forest/苗圃", "cedar_forest/林中池", "cedar_log"],
		["room_boat/船架前", "mirror_lake/小船码头", "cedar_log"],
		["room_research/家里", "star_crater/看星石", "crater_rocks"],
		["room_kuno/家里", "aoba_gorge/吊桥", "aoba_bridge"],
	]
	Routes.clear_cache()
	for pair in pairs:
		var a := _place(pair[0])
		var b := _place(pair[1])
		check(not a.is_empty() and not b.is_empty(), "%s 和 %s 都是村民地点" % [pair[0], pair[1]])
		for dir in [[a, b], [b, a]]:
			var r: Dictionary = Routes.route(dir[0].area, dir[0].pos, dir[1].area, dir[1].pos)
			check(r.ok, "关卡%s打通后村民走得过去：%s → %s" % [World.GATES[pair[2]].name, dir[0].area, dir[1].area])
			# 一路上每半格都踩在能走的格或关卡格上
			var bad := 0
			var dist := 0.0
			while r.ok and dist <= float(r.length):
				var at: Dictionary = Routes.along(r, dist)
				if not Routes.walkable(str(at.area), at.position) and World.gate_at(str(at.area), at.position) == "": bad += 1
				dist += 0.5
			check(bad == 0, "路线不穿墙、不下水：%s → %s" % [dir[0].area, dir[1].area])
	# 不经过关卡的路照旧：关卡格只对村民放开，玩家没清开时照样挡
	var g: Dictionary = World.GATES.cedar_log
	var cell := Vector2(g.cells[0][0] + 0.5, g.cells[0][1] + 0.5) * 16.0
	check(not World.walkable("cicada_forest", cell, {}, []), "倒木没清开时玩家走不过去")
	check(World.walkable("cicada_forest", cell, {}, ["cedar_log"]), "倒木清开后玩家能走")


## 户外图：挡路表按上下左右连通，从落脚点（别的图的出口进来站的地方、农场出生点）能碰到每扇门、每个出口。
func test_outdoor_doors_reachable() -> void:
	var outdoor := ["farm"]
	for id in World.AREAS:
		if TileMaps.has(id) and not World.AREAS[id].get("interior", false) and FileAccess.file_exists(LAYOUTS + id + ".json"): outdoor.append(id)
	var arrivals := {"farm": [Map.SPAWN]}
	for m in outdoor:
		for e in TileMaps.facts(m).exits:
			var to := str(World.TILE_TARGETS.get(str(e.to), e.to))
			if not to in outdoor: continue
			var at: Variant = TileMaps.facts(to).points.get(str(e.point))
			if at is Vector2:
				if not arrivals.has(to): arrivals[to] = []
				arrivals[to].append(at)
	var doors := 0
	for m in outdoor:
		var f: Dictionary = TileMaps.facts(m)
		var size: Vector2i = f.size
		var open := PackedByteArray()
		open.resize(size.x * size.y)
		for i in open.size(): open[i] = 1 if f.blocked[i] == 0 else 0
		for gid in World.GATES:
			if World.GATES[gid].area != m: continue
			for r in World.GATES[gid].cells:
				for y in range(r[1], r[1] + r[3]):
					for x in range(r[0], r[0] + r[2]): open[y * size.x + x] = 1
		var seen := PackedByteArray()
		seen.resize(open.size())
		var todo := []
		for p in arrivals.get(m, []):
			var c := Vector2i((p / 16.0).floor())
			var i := c.y * size.x + c.x
			check(open[i] == 1, "%s 的落脚点 %s 能站" % [m, c])
			if open[i] == 1 and seen[i] == 0:
				seen[i] = 1
				todo.append(i)
		while not todo.is_empty():
			var i: int = todo.pop_back()
			var c := Vector2i(i % size.x, i / size.x)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y: continue
				var j := n.y * size.x + n.x
				if open[j] == 1 and seen[j] == 0:
					seen[j] = 1
					todo.append(j)
		for e in f.exits:
			if "%s|%s" % [m, e.name] in KNOWN_BLOCKED: continue
			var ok := false
			for c in e.cells:
				var around := [Vector2i(c)] if e.kind == "出口" else []
				if e.kind == "门":
					for dy in range(-1, 2):
						for dx in range(-1, 2): around.append(Vector2i(c) + Vector2i(dx, dy))
				for a in around:
					if a.x >= 0 and a.y >= 0 and a.x < size.x and a.y < size.y and seen[a.y * size.x + a.x] == 1: ok = true
			doors += 1
			check(ok, "%s 的%s“%s”（去 %s）从落脚点走得到" % [m, e.kind, e.name, e.to])
	check(doors >= 80, "户外图的门和出口都查到了（%d）" % doors)


## 屋里和伏流洞不受天气（2026-11-11）：伏流洞是地下洞，仍算户外（风物志足迹、捕虫、陷阱），但有岩顶；冰雹天在洞里待着不扣血，露天照扣。
func test_shelter() -> void:
	check(World.sheltered("underground_stream"), "伏流洞有岩顶，不受天气")
	check(World.sheltered("room_grocery") and World.sheltered("home"), "屋里不受天气")
	check(not World.sheltered("farm") and not World.sheltered("misake") and not World.sheltered("aoba_gorge"), "农场、御岳、青叶峡是露天")
	check(not World.AREAS.underground_stream.get("interior", false), "伏流洞仍算户外（风物志足迹、捕虫、陷阱）")
	var s = new_session()
	var clock = s._domains(s._snapshot()).clock
	var hail_day := -1
	for day in range(1, 60):
		if hail_day < 0 and clock._weather_for(day) == "hail": hail_day = day
	check(hail_day > 0, "两季内有冰雹天")
	if hail_day < 0: return
	while int(s.view().day) < hail_day:
		home(s)
		run(s, "sleep")
	check(str(s.view().weather) == "hail", "到了冰雹天")
	var cave := Vector2(-1, -1)
	for p in TileMaps.facts("underground_stream").points.values():
		if cave.x < 0 and TileMaps.walkable("underground_stream", p): cave = p
	check(cave.x >= 0, "伏流洞里有能站的点")
	goto(s, "underground_stream", cave)
	var hp := float(s.view().hp)
	s.advance_time(70.0)
	check(is_equal_approx(float(s.view().hp), hp), "伏流洞里下冰雹不扣血（%s → %s）" % [hp, s.view().hp])
	home(s)
	s.advance_time(70.0)
	check(float(s.view().hp) < hp, "露天下冰雹扣血（%s → %s）" % [hp, s.view().hp])


## 门后还没有屋子的门（2026-11-23 补做 5 处未做室内后：全图 6 扇门已全部接上室内，不再有锁着的空门）。
const SHUT_DOORS := []
const NEW_INDOOR_DOORS := {
	"furinkoji|门_16_49": "room_vacant_book",
	"furinkoji|门_49_58": "room_vacant_tailor",
	"hinata_slope|门_29_50": "room_fruit_store",
	"shiomi_harbor|门_19_17": "room_vacant_puppet",
	"tadokoro_ranch|门_53_18": "room_ranch_barn",
	"tadokoro_ranch|门_64_15": "room_hay_shed",
}
func test_shut_doors() -> void:
	var found := []
	for m in World.AREAS:
		if not TileMaps.has(m) or World.AREAS[m].get("interior", false): continue
		for e in TileMaps.facts(m).exits:
			var below := (Vector2(e.cells[0]) + Vector2(0.5, 1.5)) * 16.0
			var shut := World.tile_shut_door_at(m, below)
			if e.kind == "门" and World.tile_target(e).is_empty():
				found.append("%s|%s" % [m, e.name])
				check(shut == str(e.name), "%s 的%s门后没有屋子，查得到" % [m, e.name])
			elif e.kind == "门" and World.tile_door_at(m, below) == str(e.name):
				check(shut == "", "%s 能进的门%s不算锁着" % [m, e.name])
				var key := "%s|%s" % [m, e.name]
				if NEW_INDOOR_DOORS.has(key):
					check(str(World.tile_target(e).get("area", "")) == NEW_INDOOR_DOORS[key], "%s 门通往新室内 %s" % [key, NEW_INDOOR_DOORS[key]])
	found.sort()
	check(found == SHUT_DOORS, "全图所有户外门都已接上室内：%s" % [found])
	check(World.shut_door_hint("furinkoji", "no_such_door") == "world.door.shut" and Loc.has("world.door.shut") and Loc.has("world.door.vacant"), "锁门默认提示与空宅提示键仍在文本表里")


func test_shut_doors_ui() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v17/world_routes_ui_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.start_new_game()
	farm._close_modal()
	for key in ["furinkoji|门_16_49", "furinkoji|门_49_58", "shiomi_harbor|门_19_17", "hinata_slope|门_29_50", "tadokoro_ranch|门_53_18", "tadokoro_ranch|门_64_15"]:
		var m: String = key.get_slice("|", 0)
		var door_name: String = key.get_slice("|", 1)
		var door: Dictionary = {}
		for e in TileMaps.facts(m).exits:
			if str(e.name) == door_name: door = e
		farm.session._area = m
		farm.session.set_player_position((Vector2(door.cells[0]) + Vector2(0.5, 1.5)) * 16.0)
		farm._sync_view()
		farm._apply_area()
		check(farm.session.travel_tile(door_name).get("area", "") == NEW_INDOOR_DOORS[key], "%s 进得去新室内 %s" % [key, NEW_INDOOR_DOORS[key]])
	# 云隐温泉汤屋（2026-11-12）：汤屋门进得去大堂；开局默认男，走红门帘（女汤）进不去、蓝门帘（男汤）进得去
	var bath := ""
	for e in TileMaps.facts("cloud_onsen").exits:
		if e.kind == "门": bath = str(e.name)
	var bath_door: Dictionary = {}
	for e in TileMaps.facts("cloud_onsen").exits:
		if str(e.name) == bath: bath_door = e
	farm.session._area = "cloud_onsen"
	farm.session.set_player_position((Vector2(bath_door.cells[0]) + Vector2(0.5, 1.5)) * 16.0)
	check(farm.session.travel_tile(bath).get("area", "") == "room_onsen_bath", "温泉汤屋的门进得去大堂")
	var gender := str(farm.session.profile().get("gender", "male"))
	# 2026-11-16 加了更衣室（照星露谷）：大堂的门帘只通更衣室，更衣室后墙的门帘才通浴场，浴场南口回更衣室——绕不过去
	var lobby_to: Array = TileMaps.facts("room_onsen_bath").exits.map(func(e): return str(e.to))
	check(not "room_onsen_men" in lobby_to and not "room_onsen_women" in lobby_to, "大堂不能直接进浴场：%s" % [lobby_to])
	for e in TileMaps.facts("room_onsen_bath").exits:
		if not str(e.to) in ["room_onsen_men_change", "room_onsen_women_change"]: continue
		farm.session._area = "room_onsen_bath"
		farm.session.set_player_position((Vector2(e.cells[0]) + Vector2(0.5, 0.5)) * 16.0)
		var r: Dictionary = farm.session.travel_tile(str(e.name))
		var mine: bool = (str(e.to) == "room_onsen_men_change") == (gender == "male")
		check(r.get("ok", false) == mine and (mine or r.get("error", "") == "wrong_bath"), "%s 走 %s：%s" % [gender, e.to, r])
		if not mine: continue
		# 自己那边：更衣室 → 浴场 → 回更衣室 → 回大堂，一路走得通
		var bath_map := str(e.to).trim_suffix("_change")
		for hop in [[str(e.to), bath_map], [bath_map, str(e.to)], [str(e.to), "room_onsen_bath"]]:
			var door: Dictionary = {}
			for x in TileMaps.facts(hop[0]).exits:
				if str(x.to) == hop[1]: door = x
			check(not door.is_empty(), "%s 有去 %s 的门" % hop)
			if door.is_empty(): break
			farm.session.set_player_position((Vector2(door.cells[0]) + Vector2(0.5, 0.5)) * 16.0)
			check(farm.session.travel_tile(str(door.name)).get("area", "") == hop[1], "%s → %s 走得通" % hop)
		var bath_exits: Array = TileMaps.facts(bath_map).exits.map(func(x): return str(x.to))
		check(bath_exits == [str(e.to)], "浴场只有回更衣室一个出口：%s" % [bath_exits])
	farm.queue_free()
	await process_frame


## 樱坂（2026-11-11）：两道石垣原来东段、西段整段封死，柏木家、研究住处上下坡要绕 2～4.5 倍；开了三个口子后，
## 出口、门前两两之间（直线 12 格以上）找路长度都不超过直线的 1.5 倍。
func test_sakurazaka_detour() -> void:
	Routes.clear_cache()
	var ps: Array = Routes.portals("sakurazaka")
	var pairs := 0
	var worst := 0.0
	for i in ps.size():
		for j in range(i + 1, ps.size()):
			var a: Vector2 = ps[i].at
			var b: Vector2 = ps[j].at
			var straight := a.distance_to(b) / 16.0
			if straight < 12.0: continue
			var pts := Routes._local("sakurazaka", a, b)
			check(not pts.is_empty(), "樱坂 %s 和 %s 之间走得通" % [ps[i].to, ps[j].to])
			if pts.is_empty(): continue
			var ratio := Routes._length(pts) / 16.0 / straight
			pairs += 1
			worst = maxf(worst, ratio)
			check(ratio <= 1.5, "樱坂 %s → %s 绕路 %.2f 倍（不超过 1.5）" % [ps[i].to, ps[j].to, ratio])
	check(pairs >= 30, "樱坂查了 %d 对出入口，最多绕 %.2f 倍" % [pairs, worst])


## 流萤商店街改版（2026-11-11，主管定广场地标是神木）：神木在广场北半边，树干两行挡路、绕得过去，树冠底下（北边主街）能走；
## 主街、广场、去风铃巷和潮风坂的路边有路灯，每盏带夜灯；告示板前、广场、早市三个点位站得住，季节大订单在告示板前。
func test_shop_street_plaza() -> void:
	var f: Dictionary = TileMaps.facts("shop_street")
	var cell := func(x: int, y: int) -> Vector2: return (Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0
	# 2026-11-23 用户：神木挪到广场正中（脚底 46.5, 46），树干挡 45～47 列、44～45 行；告示板在神木西边
	check(not TileMaps.walkable("shop_street", cell.call(45, 44)) and not TileMaps.walkable("shop_street", cell.call(47, 45)), "神木的树干挡路")
	check(TileMaps.walkable("shop_street", cell.call(46, 42)) and TileMaps.walkable("shop_street", cell.call(46, 47)), "神木北边、南边的广场能走")
	check(TileMaps.walkable("shop_street", cell.call(43, 45)) and TileMaps.walkable("shop_street", cell.call(49, 45)), "神木两边绕得过去")
	for pname in ["告示板前", "广场", "早市"]:
		check(f.points.has(pname) and TileMaps.walkable("shop_street", f.points[pname]), "商店街点位“%s”站得住" % pname)
	check(Vector2(Map.ORDER_BOARD.position[0], Map.ORDER_BOARD.position[1]) == f.points["告示板前"], "季节大订单在新告示板前")
	var m: Node = load(TileMaps.MAPS.shop_street.scene).instantiate()
	var lamps := 0
	var sacred := 0
	for o in m.get_node("摆设").get_children():
		if not "texture" in o or o.texture == null: continue
		var tex_name: String = o.texture.resource_path.get_file()
		if tex_name.begins_with("iron_lamp"):
			lamps += 1
			check(o.has_node("动画_lamp"), "路灯带夜灯：%s" % o.name)
		if tex_name.begins_with("tree_plaza_shinboku") or tex_name.begins_with("tree_sacred"): sacred += 1
	m.free()
	# 2026-11-23 用户：“路灯也给清理清理，不需要的”“位置要对称，不要放在路的正中间”——只留广场四角、南石阶口一对、南石板路一对，共 8 盏。
	check(lamps == 8, "商店街的路灯有 %d 盏（广场四角、南石阶口一对、南石板路一对）" % lamps)
	check(sacred == 1, "广场上一棵神木")


## 农场开局不要畜棚（2026-12-01）：东北角（x 66～76、y 11～17）开局为空草地、可走可耕，没有预摆牧棚与死路；
## 门前畜栏坐标与两个池塘轮廓保留，池塘岸边照旧能钓，“池塘边”点位站得住。
func test_farm_barn_and_ponds() -> void:
	var cell := func(x: int, y: int) -> Vector2: return (Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0
	for c in [Vector2i(66, 14), Vector2i(71, 17), Vector2i(76, 13)]:
		check(TileMaps.walkable("farm", cell.call(c.x, c.y)) and Map.terrain_cultivable(c), "开局拆除牧棚后 %s 可走可耕" % c)
	for x in [60, 66, 71, 76]:
		check(TileMaps.walkable("farm", cell.call(x, 18)), "原牧棚前空地 (%d, 18) 可走" % x)
	check(Map.terrain_cultivable(Vector2i(70, 20)), "牧草位置照旧能耕")
	var pen := Map.pen_rect()
	check(pen.position.y >= 18.0 * 16.0 and Map.near_pen(cell.call(71, 20)), "后期建成牧棚后畜栏坐标站在门前草地上够得着")
	var m: Node = load(TileMaps.MAPS.farm.scene).instantiate()
	var barns := 0
	for o in m.get_node("摆设").get_children():
		if "texture" in o and o.texture != null and o.texture.resource_path.get_file().begins_with("later_牧棚"): barns += 1
	var spot: Vector2 = TileMaps.facts("farm").points["池塘边"]
	m.free()
	check(barns == 0, "开局农场场景里不再预先摆设牧棚")
	check(TileMaps.walkable("farm", spot) and World.fishing_site_near("farm", spot - Vector2(0, 40)) == "pond", "西南池塘岸边“池塘边”照旧能钓")
	# 两个池塘都不是规整的椭圆：椭圆每一行水面的中点都在同一列，不规则的池塘各行中点左右错开
	var f: Dictionary = TileMaps.facts("farm")
	var size: Vector2i = f.size
	for box in [Rect2i(2, 50, 30, 22), Rect2i(70, 44, 20, 14)]:
		var lo := 9999
		var hi := -9999
		for y in range(box.position.y, box.end.y):
			var xs := []
			for x in range(box.position.x, box.end.x):
				if f.water[y * size.x + x] != 0: xs.append(x)
			if xs.size() >= 2:
				lo = mini(lo, int(xs[0]) + int(xs[-1]))
				hi = maxi(hi, int(xs[0]) + int(xs[-1]))
		check(hi - lo >= 2, "池塘 %s 的轮廓不规则（各行中点错开 %.1f 格）" % [box, (hi - lo) / 2.0])


## 村民生活改造要的地图点位（2026-11-12，村民与节日会话提的，方案在 docs/gameplay/村民生活改造.md）：
## 温泉泡汤处是水格，玩家进不去、村民能站、从池边走得到；长椅座位在长椅正后面一格（下一格是长椅、挡路）；
## 看星的点站得住；季节小摊 3×2 的空地都能走（摊子图到了再按开摊的日子摆），摊主站摊后一格。
const LIFE_SEATS := {"shop_street": 4, "sakurazaka": 4, "sea_slope": 4, "cloud_onsen": 2}
const LIFE_STALLS := {"shop_street": Rect2i(51, 48, 3, 2), "sakurazaka": Rect2i(47, 51, 3, 2), "furinkoji": Rect2i(39, 40, 3, 2),
	"shionone_beach": Rect2i(30, 32, 3, 2)}


func test_village_life_spots() -> void:
	var cell := func(c: Vector2i) -> Vector2: return (Vector2(c) + Vector2(0.5, 0.5)) * 16.0
	# 2026-11-12 温泉重做：村民进汤屋泡（男汤、女汤，池子前沿格，玩家进不去、村民能站、从更衣处走得到）；户外泉池只看
	for side in [["room_onsen_men", "男"], ["room_onsen_women", "女"]]:
		var map: String = side[0]
		var pts: Dictionary = TileMaps.facts(map).points
		for i in range(1, 7):
			var pname := "%s汤·%d" % [side[1], i]
			check(pts.has(pname), "%s有“%s”" % [map, pname])
			if not pts.has(pname): continue
			var at: Vector2 = pts[pname]
			var c := Vector2i((at / 16.0).floor())
			check(not TileMaps.walkable(map, at) and Routes.walkable(map, at), "%s在池子里：玩家进不去、村民能站" % pname)
			var edge := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if TileMaps.walkable(map, cell.call(c + d)): edge = true
			# 2026-11-16 点挪进池水里：室内浴池的点隔一格池沿（只有村民能走）才到岸上
			if Routes.walkable(map, cell.call(c + Vector2i(0, 1))) and TileMaps.walkable(map, cell.call(c + Vector2i(0, 2))): edge = true
			check(edge, "%s在池水里，一两步上岸" % pname)
			# 2026-11-16 更衣处在单独的更衣室那张图
			var change: Dictionary = TileMaps.facts(map + "_change").points
			check(change.has(side[1] + "更衣处") and Routes.route(map + "_change", change.get(side[1] + "更衣处", Vector2.ZERO), map, at).get("ok", false), "从更衣室的更衣处走得到%s" % pname)
	var outside: Dictionary = TileMaps.facts("cloud_onsen").points
	for i in range(1, 7):
		check(TileMaps.walkable("cloud_onsen", outside.get("足汤·%d" % i, Vector2(-99, -99))), "足汤·%d 站得住" % i)
	# 2026-11-16 按日程走一遍：周三晴天久世守一 16:00 泡在男汤的池水格里（姿势泡汤），16:25 回到更衣室
	var vv = Villagers.new()
	vv.configure()
	for probe in [[960, "room_onsen_men", "soak", true], [985, "room_onsen_men_change", "", false]]:
		var who: Dictionary = {}
		for c in vv.view({"day": 3, "minute": probe[0], "season": "spring", "weather": "sun"}).characters:
			if str(c.id) == "npc.kuze_moriichi": who = c
		var at_cell := Vector2i((Vector2(who.position[0], who.position[1]) / 16.0).floor())
		check(str(who.area) == probe[1] and str(who.stance) == probe[2] and Routes.bath_cells(str(who.area)).has(at_cell) == probe[3],
			"久世守一 %d 分在 %s（%s，姿势“%s”，格 %s）" % [probe[0], who.area, who.location_id, who.stance, at_cell])
	check(Routes.villager_only("cloud_onsen").is_empty() and not Routes.villager_only("room_onsen_men").is_empty(), "只有汤屋的浴池有村民专用的格")
	for map in LIFE_SEATS:
		var pts: Dictionary = TileMaps.facts(map).points
		for i in range(1, int(LIFE_SEATS[map]) + 1):
			var pname := "长椅·%d" % i
			check(pts.has(pname), "%s有“%s”" % [map, pname])
			if not pts.has(pname): continue
			var c := Vector2i((pts[pname] / 16.0).floor())
			check(TileMaps.walkable(map, pts[pname]) and not TileMaps.walkable(map, cell.call(c + Vector2i(0, 1))), "%s %s在长椅正后面一格" % [map, pname])
	check(TileMaps.walkable("sakurazaka", TileMaps.facts("sakurazaka").points.get("看星草坪", Vector2(-99, -99))), "樱坂公园看星草坪站得住")
	check(TileMaps.walkable("furinkoji", TileMaps.facts("furinkoji").points.get("河边看星处", Vector2(-99, -99))), "风铃巷河边看星处站得住")
	for map in LIFE_STALLS:
		var r: Rect2i = LIFE_STALLS[map]
		var pts: Dictionary = TileMaps.facts(map).points
		var ok := true
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if not TileMaps.walkable(map, cell.call(Vector2i(x, y))): ok = false
		check(ok, "%s季节小摊的空地 %s 都能走" % [map, r])
		check(pts.has("季节小摊") and r.has_point(Vector2i((pts["季节小摊"] / 16.0).floor())), "%s“季节小摊”在摊位上" % map)
		var keeper := Vector2i((pts.get("季节小摊后", Vector2(-99, -99)) / 16.0).floor())
		check(keeper.y == r.position.y - 1 and keeper.x >= r.position.x and keeper.x < r.end.x and TileMaps.walkable(map, cell.call(keeper)), "%s摊主站摊后一格" % map)


## 新农场开局的杂物（2026-11-12 用户确认）：成片杂草、草丛，零星树枝、小石头、树苗、树桩、倒木、几棵小树；
## 都在能耕的格上，房子一带（FREE_YARD）留空；杂草、草丛、树苗镰刀能割（1 点体力），树枝不能（2026-11-14）；只建会话时地上是空的。
func test_farm_debris() -> void:
	check(Map.objects().is_empty(), "只建会话时农场上没有杂物")
	Map.use_farm_debris(true)
	var objs: Dictionary = Map.objects()
	var count := {}
	var ok := true
	for tile in objs:
		var kind: String = objs[tile].kind
		count[kind] = int(count.get(kind, 0)) + 1
		if Map.FREE_YARD.has_point(tile) or not Map.terrain_cultivable(tile) or not Map.OBSTACLES.has(kind): ok = false
	check(ok, "杂物都在能耕的格上，房子一带留空")
	check(objs.size() > 600 and int(count.get("weeds", 0)) > int(count.get("pebble", 0)) and count.has("twig") and count.has("sapling")
		and count.has("big_stump") and count.has("tallgrass") and count.get("oak", 0) + count.get("maple", 0) + count.get("cedar", 0) >= 3, "杂物种类和数量：%s" % [count])
	# 2026-11-14 用户：镰刀只能割草、小树苗（和谷物），树枝不能；2026-11-16 用户改：只有刚冒出来的小苗镰刀能割，树苗及以上只能斧头
	for kind in ["weeds", "tallgrass"]:
		check(Map.tool_fits(kind, "tool_05_1"), "镰刀能割%s" % kind)
	check(not Map.tool_fits("sapling", "tool_05_1") and Map.tool_fits("sapling", "axe"), "开局树苗镰刀割不动，斧头可以")
	check(WorldObjects.wild_stage_rule("sprout").tools.has("tool_05_1") and not WorldObjects.wild_stage_rule("sapling").tools.has("tool_05_1"), "刚冒出来的小苗镰刀能割，树苗以上不行")
	check(not Map.tool_fits("twig", "tool_05_1") and Map.tool_fits("twig", "axe"), "镰刀不能割树枝，斧头可以")
	check(not Map.tool_fits("pebble", "tool_05_1") and Map.TOOL_STAMINA["tool_05_1"] == 1, "镰刀不能敲石头，每次 1 点体力")
	Map.use_farm_debris(false)


## 野外图的能砍树和补杂物区（2026-11-13，tools/art/map_grid/wild_wood.py）：成片的林子拆成小树丛，能砍的树几乎都够得着；
## 海边的图不成堆（松树零星几处）；每张野外图都有补杂物区，区里每格都能走，海边有 beach 区、洞里是 cave 区。
const WILD_GROVE_MAPS := ["cicada_forest", "mirror_lake", "reed_boardwalk", "bamboo_grove", "aoba_gorge", "kyokyoku_trail", "cedar_forest",
	"star_crater", "jizo_path", "hinata_slope", "tadokoro_ranch", "misake", "bus_stop", "cloud_onsen", "sea_slope", "shiomi_harbor", "shionone_beach"]


func test_wild_groves() -> void:
	var cell := func(c: Vector2i) -> Vector2: return (Vector2(c) + Vector2(0.5, 0.5)) * 16.0
	for map in WILD_GROVE_MAPS + ["underground_stream"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUTS + map + ".json"))
		var cs := 0
		for row in data.rows: cs += str(row).count("c")
		if map != "underground_stream":
			check(cs > 0 and World.trees(map).size() >= cs * 0.85, "%s 能砍的树几乎都够得着：%d / %d" % [map, World.trees(map).size(), cs])
		var zones: Array = World.refill_zones(map)
		var ok := not zones.is_empty()
		for z in zones:
			for y in range(z.rect.position.y, z.rect.end.y):
				for x in range(z.rect.position.x, z.rect.end.x):
					if not TileMaps.walkable(map, cell.call(Vector2i(x, y))): ok = false
		check(ok, "%s 有补杂物区、区里每格都能走：%d 块" % [map, zones.size()])
	for map in ["sea_slope", "shiomi_harbor", "shionone_beach"]:
		check(World.trees(map).size() <= 12 and World.wood(map).values().all(func(k): return k in ["pine", "persimmon", "alder"]), "%s 海边的树不成堆：%d 棵" % [map, World.trees(map).size()])
	check(World.refill_zones("shionone_beach").any(func(z): return z.kind == "beach") and World.refill_zones("underground_stream").all(func(z): return z.kind == "cave"), "海边有 beach 区、洞里是 cave 区")
