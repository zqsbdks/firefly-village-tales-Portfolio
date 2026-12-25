extends "res://tests/clear_farm/clear_farm_world_base.gd"
const Config = preload("res://runtime/game_config.gd")
const FarmFishing = preload("res://runtime/game_fishing.gd")
## 野外玩法（2026-11-11 野外检查后补）：河海交界岸边面朝哪片水就钓哪片水。
const TileMapsOutdoor = preload("res://runtime/tile_maps.gd")
const DIRS8 = [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]

## 这张图上一处“面朝某个方向是一种水、按老办法（四周第一处水）算是另一种水”的岸边：[位置, 面朝那边的钓点]；找不到为 []。
func border_shore(area: String) -> Array:
	var f: Dictionary = TileMapsOutdoor.facts(area)
	for y in f.size.y:
		for x in f.size.x:
			if f.blocked[y * f.size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			var first := World.fishing_site_near(area, pos)
			for dir in DIRS8:
				var faced := World.fishing_site_near(area, pos, dir)
				if faced != "" and first != "" and faced != first: return [pos, faced, first]
	return []

func test_fishing_border() -> void:
	var s = new_session()
	for area in ["shiomi_harbor", "sea_slope"]:
		var spot := border_shore(area)
		check(not spot.is_empty(), "%s 有河海交界的岸边" % area)
		if spot.is_empty(): continue
		check(World.fishing_sites_near(area, spot[0]).has(spot[1]) and World.fishing_sites_near(area, spot[0]).has(spot[2]), "%s 岸边四周两种水都算得到" % area)
		goto(s, area, spot[0])
		var start = s.command("fish_start", {"site_id": spot[1], "bait": false})
		check(start.get("ok", false), "%s 岸边面朝%s抛竿不再报够不着：%s" % [area, spot[1], start])
		if start.get("ok", false): run(s, "activity_discard", {"session_id": start.session_id})
		reject(s, "fish_start", {"site_id": "pond", "bait": false}, "%s 岸边没有池塘，钓池塘照样报够不着" % area)

## 云隐温泉的源泉池（2026-11-15 登记成温泉水；原来地图上一格水都没有，钓不到温泉鱼）：池子格都是温泉水、照旧不能走；
## 站在岸上面朝池子能抛竿，钓的是温泉、记在云隐温泉（汤主只出在这张图）；钓鱼画面用温泉那一版；对着池子钓池塘照样报够不着。
func test_onsen_water() -> void:
	var area := "cloud_onsen"
	var f: Dictionary = TileMapsOutdoor.facts(area)
	var water := 0
	var bad := []
	for i in f.water.size():
		if f.water[i] == 0: continue
		water += 1
		var at := (Vector2(i % f.size.x, i / f.size.x) + Vector2(0.5, 0.5)) * 16.0
		if World.water_kind_at(area, at) != "hotspring" or World.walkable(area, at): bad.append(at / 16.0)
	check(water > 0 and bad.is_empty(), "云隐温泉的泉池登记成温泉水（%d 格）、都不能走 %s" % [water, str(bad.slice(0, 4))])
	var spot := Vector2.INF
	var dir := Vector2.ZERO
	for y in f.size.y:
		for x in f.size.x:
			if spot != Vector2.INF or f.blocked[y * f.size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			for d in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				if spot == Vector2.INF and World.fishing_site_near(area, pos, d) == "hotspring":
					spot = pos
					dir = d
	check(spot != Vector2.INF, "温泉边找得到面朝池子的岸")
	if spot == Vector2.INF: return
	check(World.water_kind_at(area, World.cast_target(area, spot, dir).get("at", Vector2.INF)) == "hotspring", "正前方抛得到温泉水")
	check(World.fishing_scene_near(area, spot, dir) == "onsen", "钓鱼画面用温泉那一版")
	var s = new_session()
	goto(s, area, spot)
	var start := cast_for_fish(s, {"site_id": "hotspring", "bait": false})
	if start.get("ok", false):
		var active: Dictionary = s._snapshot().fishing_state.active
		check(str(active.get("encounter", {}).get("source_location", "")) == "hotspring" and str(active.get("cast_context", {}).get("area", "")) == area,
			"温泉岸边抛竿钓的是温泉、记在云隐温泉（上钩的是 %s）" % str(active.get("encounter", {}).get("name", "")))
		run(s, "activity_discard", {"session_id": start.session_id})
	reject(s, "fish_start", {"site_id": "pond", "bait": false}, "温泉岸边钓池塘")

## 抛竿照星露谷（2026-11-15 主管定，规则在 World.cast_target）：正前方最远 3 格；隔着矮的挡路格（岸边石壳、钙华、灌木岩石……）
## 能抛过去，隔着高的（墙、石垣、林子、树、房子）不行；浮漂落在找到的那片水上，不落在桥面、码头上。下面几个测试找格子用的小工具。
var _layouts := {}
## 灰盒布局里这一格叫什么（tools/art/map_grid/layouts/<图>.json）；没有布局为 ""。
func layout_name(area: String, c: Vector2i) -> String:
	if not _layouts.has(area):
		var path: String = World.GRID_LAYOUT_DIR + area + ".json"
		_layouts[area] = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	var d = _layouts[area]
	if not d is Dictionary or not d.get("rows") is Array: return ""
	var rows: Array = d.rows
	if c.y < 0 or c.y >= rows.size() or c.x < 0 or c.x >= str(rows[c.y]).length(): return ""
	return str(d.codes.get(str(rows[c.y])[c.x], {}).get("name", ""))

## 站在 stand 格往 dir 看（不管高的挡不挡，一直看到 3 格）：[第一格水面在第几格（没有为 0）, 中间不能走的格 [[格, 名字, 高不高]...]]。
func ahead(area: String, stand: Vector2i, dir: Vector2i) -> Array:
	var between := []
	for k in range(1, World.CAST_TILES + 1):
		var c: Vector2i = stand + dir * k
		var at := (Vector2(c) + Vector2(0.5, 0.5)) * 16.0
		if World.water_kind_at(area, at) != "" and not World.deck_at(area, at): return [k, between]
		if World.deck_at(area, at) or World.walkable(area, at): continue
		between.append([c, layout_name(area, c), World.cast_tall_at(area, c)])
	return [0, between]

## 站人的位置（格里偏下，同各测试）。
func stand_pos(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.9)) * 16.0

## 云隐温泉七个泉池（汤畑碧蓝、汤畑乳白、地狱谷翠绿、东南乳白大池、碧蓝小池、赭红铁泉、林子里的秘汤）：每个都至少有一处
## 站着正面朝池子抛得到（隔着一圈钙华），会话照样认、钓的是温泉。地狱谷翠绿池四周是烫的硫磺沉积，从木栈道上面朝池子抛，
## 隔一格沉积、一格钙华，第 3 格就是池水（原来只能从木栈道斜着够到）。
func test_onsen_every_pool() -> void:
	var area := "cloud_onsen"
	var f: Dictionary = TileMapsOutdoor.facts(area)
	var pool_of := {}
	var pools := []
	for i in f.water.size():
		var c := Vector2i(i % f.size.x, i / f.size.x)
		if f.water[i] == 0 or pool_of.has(c): continue
		var comp := [c]
		pool_of[c] = pools.size()
		var head := 0
		while head < comp.size():
			var p: Vector2i = comp[head]
			head += 1
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = p + d
				if n.x < 0 or n.y < 0 or n.x >= f.size.x or n.y >= f.size.y or pool_of.has(n) or f.water[n.y * f.size.x + n.x] == 0: continue
				pool_of[n] = pools.size()
				comp.append(n)
		pools.append(comp)
	check(pools.size() == 7, "云隐温泉 7 个泉池（%d）" % pools.size())
	var spots := {}  # 池子序号 → [[站的格, 面朝, 第几格是水], ...]
	for y in f.size.y:
		for x in f.size.x:
			if f.blocked[y * f.size.x + x] == 1: continue
			for d in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				var t := World.cast_target(area, stand_pos(Vector2i(x, y)), d)
				if t.is_empty() or not pool_of.has(t.first): continue
				var k: int = pool_of[t.first]
				if not spots.has(k): spots[k] = []
				spots[k].append([Vector2i(x, y), d, int(t.tiles)])
	var s = new_session()
	for k in pools.size():
		var name := layout_name(area, pools[k][0])
		check(spots.has(k), "%s（%s 一带）有站着正面抛得到的地方" % [name, str(pools[k][0])])
		if not spots.has(k): continue
		var spot: Array = spots[k][0]
		goto(s, area, stand_pos(spot[0]))
		check(World.fishing_sites_near(area, s.player_position).has("hotspring"), "%s：会话认得站在 %s 抛得到温泉" % [name, str(spot[0])])
		var start := cast_for_fish(s, {"site_id": "hotspring", "bait": false})
		if start.get("ok", false):
			check(str(s._snapshot().fishing_state.active.get("encounter", {}).get("source_location", "")) == "hotspring", "%s 钓的是温泉" % name)
			run(s, "activity_discard", {"session_id": start.session_id})
		if name == "源泉池·翠绿":
			var deck: Array = spots[k].filter(func(sp): return layout_name(area, sp[0]) == "木栈道")
			check(not deck.is_empty(), "地狱谷翠绿池：站在木栈道上正面朝池子抛得到 %s" % str(spots[k]))
			for sp in deck:
				var seen: Array = ahead(area, sp[0], Vector2i(sp[1]))
				var names: Array = seen[1].map(func(b): return b[1])
				check(int(sp[2]) == 3 and names == ["硫磺、钙华沉积（烫）", "钙华台阶、池边岩"], "木栈道 %s 朝池子：隔一格沉积、一格钙华，第 3 格是池水 %s" % [str(sp[0]), str(names)])

## 隔一格石壳能抛：温泉岸上和池水之间隔一格钙华（不能走），正前方第 2 格是水，抛得到、会话认；别的图隔着灌木岩石、礁石这类矮东西也一样。
## 第一格水紧挨着人时浮漂往前多落一格（不被人挡住），往前一格不是水就落在第一格。
func test_cast_over_low() -> void:
	var area := "cloud_onsen"
	var f: Dictionary = TileMapsOutdoor.facts(area)
	var crust := []
	for y in f.size.y:
		for x in f.size.x:
			if not crust.is_empty() or f.blocked[y * f.size.x + x] == 1: continue
			for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
				var seen: Array = ahead(area, Vector2i(x, y), d)
				if crust.is_empty() and int(seen[0]) == 2 and seen[1].size() == 1 and seen[1][0][1] == "钙华台阶、池边岩": crust = [Vector2i(x, y), d]
	check(not crust.is_empty(), "温泉找得到隔一格钙华的岸")
	if not crust.is_empty():
		var pos := stand_pos(crust[0])
		var t := World.cast_target(area, pos, Vector2(crust[1]))
		check(not World.walkable(area, (Vector2(crust[0] + crust[1]) + Vector2(0.5, 0.5)) * 16.0), "中间那格钙华不能走")
		check(not t.is_empty() and int(t.tiles) == 2 and World.water_kind_at(area, t.at) == "hotspring" and not World.deck_at(area, t.at), "隔一格钙华抛得到，落在温泉水上 %s" % str(t))
		check(World.fishing_site_near(area, pos, Vector2(crust[1])) == "hotspring", "钓场是温泉")
		var s = new_session()
		goto(s, area, pos)
		var start = run(s, "fish_start", {"site_id": "hotspring", "bait": false})
		if start.get("ok", false): run(s, "activity_discard", {"session_id": start.session_id})
	# 别的图：隔着矮东西（灌木岩石、礁石、设施）
	var low := []
	for other in ["shiomi_harbor", "shionone_beach", "shop_street", "misake", "mirror_lake", "sakurazaka"]:
		var g: Dictionary = TileMapsOutdoor.facts(other)
		for y in g.size.y:
			for x in g.size.x:
				if not low.is_empty() or g.blocked[y * g.size.x + x] == 1: continue
				for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
					var seen: Array = ahead(other, Vector2i(x, y), d)
					if low.is_empty() and int(seen[0]) > 0 and not seen[1].is_empty() and seen[1].all(func(b): return b[1] in ["灌木、石头", "礁石、岩石", "设施、装饰（告示板、水井、长椅……）"]): low = [other, Vector2i(x, y), d, seen[1][0][1]]
	check(not low.is_empty(), "别的图找得到隔着矮东西的岸")
	if not low.is_empty():
		check(World.fishing_site_near(low[0], stand_pos(low[1]), Vector2(low[2])) != "", "%s %s 隔着%s抛得到" % [low[0], str(low[1]), low[3]])
	# 落点：第一格水紧挨着人
	var near2 := false
	var near1 := false
	for other in ["farm", "cloud_onsen", "shop_street", "mirror_lake"]:
		var g: Dictionary = TileMapsOutdoor.facts(other)
		for y in g.size.y:
			for x in g.size.x:
				if g.blocked[y * g.size.x + x] == 1: continue
				for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
					var t := World.cast_target(other, stand_pos(Vector2i(x, y)), Vector2(d))
					if t.is_empty() or int(t.tiles) != 1: continue
					var two: Vector2i = Vector2i(x, y) + d * 2
					var water2 := World.water_kind_at(other, (Vector2(two) + Vector2(0.5, 0.5)) * 16.0) != "" and not World.deck_at(other, (Vector2(two) + Vector2(0.5, 0.5)) * 16.0)
					if water2:
						near2 = true
						if t.cell != two: check(false, "%s %s：紧挨着是水、往前一格也是水，浮漂落在第 2 格 %s" % [other, str(Vector2i(x, y)), str(t)])
					else:
						near1 = true
						if t.cell != t.first: check(false, "%s %s：往前一格不是水，浮漂落在紧挨着的那格 %s" % [other, str(Vector2i(x, y)), str(t)])
	check(near2 and near1, "紧挨着水的两种落法都找得到（%s，%s）" % [near2, near1])

## 隔着墙不能抛：正前方 3 格内有水，但人和水之间隔着石垣、山崖（坎、石垣、山崖）这类高的，抛不过去；
## 四面都抛不到水的，会话照样报够不着。林子、树也挡（各图找得到就查）。
func test_cast_blocked_by_tall() -> void:
	var found := {}  # 名字 → [图, 格, 面朝, 后面那片水的钓场, 四面都抛不到]
	for area in World.FISHING_POOLS:
		var g: Dictionary = TileMapsOutdoor.facts(area)
		if g.is_empty() or area == "farm": continue
		for y in g.size.y:
			for x in g.size.x:
				if g.blocked[y * g.size.x + x] == 1: continue
				for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
					var seen: Array = ahead(area, Vector2i(x, y), d)
					if int(seen[0]) == 0: continue
					var tall: Array = seen[1].filter(func(b): return b[2])
					if tall.is_empty(): continue
					var name: String = tall[0][1]
					var water: Vector2i = Vector2i(x, y) + d * int(seen[0])
					var kind := World.water_kind_at(area, (Vector2(water) + Vector2(0.5, 0.5)) * 16.0)
					var site := str(World.FISHING_POOLS[area].get(kind, World.FISHING_POOLS[area].get("*", "")))
					var alone := World.fishing_sites_near(area, stand_pos(Vector2i(x, y))).is_empty()
					if not found.has(name) or (alone and not found[name][4]): found[name] = [area, Vector2i(x, y), d, site, alone]
	check(found.has("坎、石垣、山崖"), "找得到隔着石垣、山崖的岸 %s" % str(found.keys()))
	for name in found:
		var c: Array = found[name]
		var pos := stand_pos(c[1])
		check(World.cast_target(c[0], pos, Vector2(c[2])).is_empty() and World.fishing_site_near(c[0], pos, Vector2(c[2])) == "", "%s %s 隔着%s抛不过去" % [c[0], str(c[1]), name])
	var wall: Array = found.get("坎、石垣、山崖", [])
	check(not wall.is_empty() and wall[4], "隔着石垣、山崖的岸里有四面都抛不到水的 %s" % str(wall))
	if not wall.is_empty() and wall[4]:
		var s = new_session()
		goto(s, wall[0], stand_pos(wall[1]))
		check(s.player_position == stand_pos(wall[1]), "站得上去")
		var before: String = s.ledger.to_json()
		var r: Dictionary = s.command("fish_start", {"site_id": wall[3], "bait": false})
		check(not r.get("ok", false) and str(r.get("error", "")) == "site_out_of_reach" and s.ledger.to_json() == before, "%s %s 隔着石垣钓%s：会话报够不着 %s" % [wall[0], str(wall[1]), wall[3], str(r.get("error", ""))])

## 野树砍倒成树桩就矮了，隔着树桩能抛（大树、小树挡）；会话按存档里的野树阶段算（World.CAST_LOW_TREE_STAGES）。
## 农场开局的树也一样：立着挡，砍倒成树桩或清掉了就能隔着抛。
func test_cast_over_stump() -> void:
	var pick := []
	for area in World.FISHING_POOLS:
		if not pick.is_empty() or area == "farm": continue
		var g: Dictionary = TileMapsOutdoor.facts(area)
		for y in g.size.y:
			for x in g.size.x:
				if not pick.is_empty() or g.blocked[y * g.size.x + x] == 1: continue
				for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
					var seen: Array = ahead(area, Vector2i(x, y), d)
					if not pick.is_empty() or int(seen[0]) == 0 or seen[1].size() != 1: continue
					var c: Vector2i = seen[1][0][0]
					var i := World.tree_index_at(area, (Vector2(c) + Vector2(0.5, 0.5)) * 16.0)
					if c == Vector2i(x, y) + d and i >= 0 and World.wood(area).has(i): pick = [area, Vector2i(x, y), d, "%s|%d" % [area, i]]
	check(not pick.is_empty(), "找得到紧挨着水边的野树（人、树、水一条线）")
	if not pick.is_empty():
		var area: String = pick[0]
		var pos := stand_pos(pick[1])
		var s = new_session()
		set_tool_level(s, "axe", 3)
		goto(s, area, pos)
		check(World.cast_target(area, pos, Vector2(pick[2]), s._cast_opened).is_empty(), "%s %s：隔着大树抛不过去" % [area, str(pick[1])])
		var r := {}
		for i in 12:
			r = run(s, "wild_chop", {"tree_key": pick[3]})
			if str(r.get("result", {}).get("wild", {}).get("state", "")) == "stump": break
		check(str(r.get("result", {}).get("wild", {}).get("state", "")) == "stump", "砍倒成树桩")
		var t := World.cast_target(area, pos, Vector2(pick[2]), s._cast_opened)
		check(not t.is_empty(), "隔着树桩抛得到")
		check(World.cast_target(area, pos, Vector2(pick[2])).is_empty(), "不给野树状态时照旧按大树挡（别的地方不受影响）")
		if not t.is_empty():
			var site := World.fishing_site_near(area, pos, Vector2(pick[2]), s._cast_opened)
			var start := cast_for_fish(s, {"site_id": site, "bait": false})
			if start.get("ok", false): run(s, "activity_discard", {"session_id": start.session_id})
	# 农场开局的树（测试放回的旧障碍物里树多，找一棵在人和水之间的）
	Map.use_legacy_objects(true)
	var farm_pick := []
	var objs: Dictionary = Map.objects()
	for tile in objs:
		if not farm_pick.is_empty() or not str(objs[tile].kind) in Map.TREE_KINDS: continue
		for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			var stand: Vector2i = tile - d
			if not farm_pick.is_empty() or not World.walkable("farm", (Vector2(stand) + Vector2(0.5, 0.5)) * 16.0): continue
			var seen: Array = ahead("farm", stand, d)
			if int(seen[0]) > 0 and seen[1].size() == 1: farm_pick = [stand, d, Map.plot_id(tile)]
	check(not farm_pick.is_empty(), "农场找得到挡在人和水之间的开局的树")
	if not farm_pick.is_empty():
		var pos := stand_pos(farm_pick[0])
		check(World.cast_target("farm", pos, Vector2(farm_pick[1])).is_empty(), "农场开局的树立着：抛不过去")
		check(not World.cast_target("farm", pos, Vector2(farm_pick[1]), func(_p): return true).is_empty(), "砍倒成树桩、清掉了：抛得过去")
		var s = new_session()
		s._area = "farm"
		check(not s._cast_opened((Vector2(farm_pick[0] + farm_pick[1]) + Vector2(0.5, 0.5)) * 16.0), "会话：树还立着")
		patch_game(s, func(g): g["farm_stumps"] = {farm_pick[2]: 1})
		check(s._cast_opened((Vector2(farm_pick[0] + farm_pick[1]) + Vector2(0.5, 0.5)) * 16.0), "会话：砍倒成树桩就算矮的")
	Map.use_legacy_objects(false)

## 浮漂不落在桥面、码头上（2026-11-14 桥上冒波纹修过，别弄回去）：各图桥、码头一带每个能站的格往上下左右抛，
## 落点都是水面、不是桥面；隔着桥面往前找水的也算上。
func test_cast_not_on_deck() -> void:
	var casts := 0
	var over := 0
	var bad := []
	for area in World.FISHING_POOLS:
		var g: Dictionary = TileMapsOutdoor.facts(area)
		if g.is_empty(): continue
		var decks := {}
		for y in g.size.y:
			for x in g.size.x:
				if World.deck_at(area, (Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0): decks[Vector2i(x, y)] = true
		if decks.is_empty(): continue
		var near := {}
		for c in decks:
			for dy in range(-4, 5):
				for dx in range(-4, 5): near[c + Vector2i(dx, dy)] = true
		for c in near:
			if c.x < 0 or c.y < 0 or c.x >= g.size.x or c.y >= g.size.y or g.blocked[c.y * g.size.x + c.x] == 1 and not decks.has(c): continue
			for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
				var t := World.cast_target(area, stand_pos(c), Vector2(d))
				if t.is_empty(): continue
				casts += 1
				for k in range(1, int(t.tiles)):
					if decks.has(c + d * k): over += 1
				if decks.has(t.cell) or decks.has(t.first) or World.water_kind_at(area, t.at) == "" or World.deck_at(area, t.at) or Vector2i((t.at / 16.0).floor()) != t.cell: bad.append([area, c, d])
	check(casts > 500 and bad.is_empty(), "桥、码头一带抛了 %d 竿，浮漂都落在水面上、不在桥面码头上 %s" % [casts, str(bad.slice(0, 4))])
	check(over > 0, "隔着桥面、码头往前找到水的也查到了（%d 竿）" % over)

## 砍倒的野树让路（2026-11-11）：大树、树桩挡路，砍光成空地后那一格能走进去。
func test_felled_tree_path() -> void:
	var s = new_session()
	set_tool_level(s, "axe", 3)
	var area := "cicada_forest"
	var trees: Array = World.trees(area)
	var hollow: Array = s._hollow_trees()
	var key := ""; var stand := Vector2.ZERO; var cell := Vector2.ZERO
	for i in trees.size():
		if hollow.has("%s|%d" % [area, i]): continue
		var c := Vector2(trees[i][0], trees[i][1])
		for d in [Vector2(0, 16), Vector2(16, 0), Vector2(-16, 0), Vector2(0, -16)]:
			if key == "" and World.walkable(area, c + d): key = "%s|%d" % [area, i]; stand = c + d; cell = c
		if key != "": break
	check(key != "", "蝉时雨森林有站得到旁边的野树")
	if key == "": return
	goto(s, area, stand)
	check(not World.walkable(area, cell) and World.tree_index_at(area, cell) == int(key.get_slice("|", 1)), "大树那一格挡路，认得出是第几棵")
	s.set_player_position(cell)
	check(s.player_position == stand, "大树那一格走不进去")
	var r: Dictionary = {}
	for i in 10:
		r = run(s, "wild_chop", {"tree_key": key})
		if str(r.get("result", {}).get("wild", {}).get("state", "")) == "stump": break
	s.set_player_position(cell)
	check(s.player_position == stand and not key in s._current_open_trees(), "树桩照旧挡路")
	for i in 10:
		r = run(s, "wild_chop", {"tree_key": key})
		if str(r.get("result", {}).get("wild", {}).get("state", "")) == "empty": break
	check(key in s._current_open_trees() and World.walkable(area, cell, {}, [], s._current_open_trees()), "砍光后那一格算能走")
	s.set_player_position(cell)
	check(s.player_position == cell, "砍光的树格走得进去")
	check(not World.walkable(area, cell), "不带野树状态时照旧按地图挡路（别的图、村民不受影响）")
	# 2026-12-01 蝉时雨森林 (57..59, 31)：只有真摆了树的 (58, 31) 随阶段挡路，旁边的无树草地 (57, 31)/(59, 31) 全阶段都能走且不能对着空气砍或种树。
	var c57 := Vector2(57.5, 31.5) * 16.0
	var c58 := Vector2(58.5, 31.5) * 16.0
	var c59 := Vector2(59.5, 31.5) * 16.0
	var i57 := World.tree_index_at(area, c57)
	var i58 := World.tree_index_at(area, c58)
	var i59 := World.tree_index_at(area, c59)
	check(i58 >= 0 and World.active_wild_tree(area, i58), "蝉时雨 (58, 31) 真有树节点")
	check(i57 >= 0 and not World.active_wild_tree(area, i57) and i59 >= 0 and not World.active_wild_tree(area, i59), "蝉时雨 (57, 31)/(59, 31) 没有树节点（不被当成实体树）")
	var sc = new_session()
	goto(sc, area, c57)
	check(sc.player_position == c57 and World.walkable(area, c57) and World.walkable(area, c59) and not World.walkable(area, c58), "(57, 31)/(59, 31) 大树还在时就能站能走，只挡 (58, 31)")
	var k57 := "%s|%d" % [area, i57]
	var k58 := "%s|%d" % [area, i58]
	reject(sc, "wild_chop", {"tree_key": k57}, "无树格 (57, 31) 不能对着空气挥斧砍树")
	for hit in 12:
		var cr: Dictionary = run(sc, "wild_chop", {"tree_key": k58})
		if str(cr.get("result", {}).get("wild", {}).get("state", "")) == "stump": break
	check(not World.walkable(area, c58, {}, [], sc._current_open_trees()), "(58, 31) 砍成树桩时树桩格仍挡路")
	sc.set_player_position(c59)
	check(sc.player_position == c59, "树桩旁 (59, 31) 能站能走，不再是空气墙")
	for hit in 12:
		var cr2: Dictionary = run(sc, "wild_chop", {"tree_key": k58})
		if str(cr2.get("result", {}).get("wild", {}).get("state", "")) == "empty": break
	check(World.walkable(area, c58, {}, [], sc._current_open_trees()), "(58, 31) 砍光后可走")
	sc.set_player_position(c58)
	check(sc.player_position == c58, "砍光的 (58, 31) 能走上去")
	var acorn := str(preload("res://runtime/clear_farm_map.gd").WILD_SPECIES.oak.seed)
	var doc_s = JSON.parse_string(sc.ledger.to_json())
	doc_s.state.slots.append({"id": acorn, "quantity": 2, "quality": 0})
	var cand_s = sc._ledger(); check(cand_s.load_json(JSON.stringify(doc_s)).ok, "oak seed fixture"); sc.ledger = cand_s
	sc.set_player_position(c57)
	reject(sc, "wild_plant", {"tree_key": k57, "item_id": acorn}, "无树草地 (57, 31) 不能当野树坑种树")
	run(sc, "wild_plant", {"tree_key": k58, "item_id": acorn})
	check(sc._wild_stage(sc._snapshot(), k58, 1) == "sprout" and World.walkable(area, c58, {}, [], sc._current_open_trees()), "(58, 31) 刚冒芽时能走过去")
	check(sc._wild_stage(sc._snapshot(), k58, 5) == "sapling" and not k58 in sc._open_trees(sc._snapshot(), 5), "(58, 31) 长成小苗后挡路")
	check(sc._wild_stage(sc._snapshot(), k58, 10) == "young" and not k58 in sc._open_trees(sc._snapshot(), 10), "(58, 31) 长成小树后挡路")

## 矿里时间照常走（2026-11-11）：在矿里撑到半夜累倒，第二天人不在矿里，试炼之窟、九曲旧矿都从入口重新下。
func test_mine_overnight() -> void:
	var s = new_session()
	goto(s, Map.OLD_MINE_SITE.area, Vector2(Map.OLD_MINE_SITE.position[0], Map.OLD_MINE_SITE.position[1]))
	run(s, "old_mine_enter", {"floor": 1})
	goto(s, Map.TEMPLE_SITE.area, Vector2(Map.TEMPLE_SITE.position[0], Map.TEMPLE_SITE.position[1]) + Vector2(0, 12))
	Session.unlock_all = true  # 试炼之窟 2026-11-12 起修好山门才开（主线 2e6382f9b，照档案 §2）；这里只测矿里时间，临时全解锁进矿，进完关回
	run(s, "mine_enter", {"floor": 1})
	Session.unlock_all = false
	check(s.mine_status().floor == 1 and s.old_mine_status().floor == 1, "两个矿洞都下到第 1 层")
	var day := int(s.view().day)
	for i in 300:
		s.advance_time(10.0, false)
		if int(s.view().day) != day: break
	check(int(s.view().day) == day + 1, "撑到半夜累倒，到了第二天")
	check(s.mine_status().floor == 0 and s.old_mine_status().floor == 0, "第二天人不在矿里")
	check(s.mine_status().deepest == 1 and s.old_mine_status().entries == [1], "到过的层数照旧记着")

## 背包里扔东西（2026-11-11 主管定）：扔几个、整格扔，工具、空格扔不了；背包满了敲不碎梯子石，扔掉一格就敲得碎。
func test_discard() -> void:
	var s = new_session()
	var slots: Array = s.view().bag.slots
	var tool_at := -1; var item_at := -1; var empty_at := -1
	for i in slots.size():
		if slots[i] == null:
			if empty_at < 0: empty_at = i
		elif slots[i].tool:
			if tool_at < 0: tool_at = i
		elif int(slots[i].quantity) > 1 and item_at < 0: item_at = i
	check(tool_at >= 0 and item_at >= 0 and empty_at >= 0, "开局背包有工具、有一摞东西、有空格")
	if tool_at < 0 or item_at < 0 or empty_at < 0: return
	var picked: Dictionary = slots[item_at]
	var r = run(s, "item_discard", {"slot": item_at, "quantity": 1})
	check(r.get("result", {}).get("discarded", {}) == {"id": str(picked.id), "quantity": 1, "quality": int(picked.quality)}, "结果写明扔了什么")
	check(int(s.view().bag.slots[item_at].quantity) == int(picked.quantity) - 1, "扔掉 1 个，少 1 个")
	run(s, "item_discard", {"slot": item_at, "quantity": 999})
	check(s.view().bag.slots[item_at] == null, "整格扔掉，格子空了")
	reject(s, "item_discard", {"slot": tool_at, "quantity": 1}, "工具不能扔")
	reject(s, "item_discard", {"slot": empty_at, "quantity": 1}, "空格没东西扔")
	reject(s, "item_discard", {"slot": 99, "quantity": 1}, "背包外没有格子")
	reject(s, "item_discard", {"slot": tool_at, "quantity": 0}, "扔 0 个不行")
	# 背包塞满，往九曲旧矿里走，第 1 层的梯子石敲不碎；扔掉一格再敲就碎了。
	var full = new_session()
	var held := {}
	var cells: Array = full.view().bag.slots
	for c in cells:
		if c != null: held[str(c.id)] = true
	var fill := []
	for id in Config.items():
		# 账本最多 48 摞，水壶里的水也占一摞：按账本的摞数塞满
		if fill.size() >= 48 - JSON.parse_string(full.ledger.to_json()).state.slots.size(): break
		if Config.items()[id].get("tool", false) or held.has(str(id)) or str(id) in ["stone", "coal", "water", "clay"]: continue
		fill.append({"id": str(id), "quantity": 1, "quality": 0})
	var doc = JSON.parse_string(full.ledger.to_json())
	doc.state.slots.append_array(fill)
	var candidate = full._ledger()
	var loaded = candidate.load_json(JSON.stringify(doc))
	check(loaded.get("ok", false), "塞满背包的夹具有效：%s" % str(loaded).left(300))
	if not loaded.get("ok", false): return
	full.ledger = candidate
	check(full.view().bag.slots.filter(func(c): return c == null).size() <= 1, "背包塞满了（水占一摞，最多空着一格）")
	goto(full, Map.OLD_MINE_SITE.area, Vector2(Map.OLD_MINE_SITE.position[0], Map.OLD_MINE_SITE.position[1]))
	run(full, "old_mine_enter", {"floor": 1})
	var ladder := int(full._old_mine_layout(1, int(full._snapshot().old_mine.visit)).ladder)
	var last: Dictionary = {}
	for i in 6:
		last = full.command("old_mine_hit", {"node": ladder})
		if not last.get("ok", false): break
	check(str(last.get("error", "")) == "inventory_full", "背包满了，梯子石敲碎那一下报背包已满：%s" % last)
	# 一块石头一次可能掉好几种（石头、黏土、煤……），每种占一格：腾出三格
	var after: Array = full.view().bag.slots
	var spare := []
	for i in after.size():
		if spare.size() < 3 and after[i] != null and not after[i].tool and not str(after[i].id) in ["bait"]: spare.append(i)
	for i in spare: run(full, "item_discard", {"slot": i, "quantity": 99})
	var hit = run(full, "old_mine_hit", {"node": ladder})
	check(hit.get("result", {}).get("mine", {}).get("ladder", false), "扔掉几格再敲，梯子露出来了")

## 采集点每天在这一季能长的几样里随机出（2026-11-11 主管定）：一季里天天不一样，都在能长的里面；采到的就是视图里写的。
func test_forage_daily() -> void:
	var spot := "forage_cicada_forest_1"
	var area: String = Map.NEW_FORAGE_SPOTS[spot][0]
	var options: Array = Config.forage_options(area, "spring")
	check(options.size() >= 3, "蝉时雨森林春天能长好几样：%d" % options.size())
	var seen := {}
	for day in range(1, 29):
		var item := Config.forage_today(spot, "spring", "outdoor_test", day)
		check(item in options, "第 %d 天出的是这一季能长的" % day)
		seen[item] = true
	check(seen.size() >= 3, "一季 28 天里出了 %d 样，不再一季固定一样" % seen.size())
	check(Config.forage_today(spot, "spring", "outdoor_test", 5) == Config.forage_today(spot, "spring", "outdoor_test", 5), "同一天读档不变")
	check(Config.forage_today("forage_aoba_gorge_lingzhi", "spring", "outdoor_test", 5) == "", "灵芝点照旧出登记的那一样")
	var s = new_session()
	var view: Dictionary = s.view()
	var point: Dictionary = {}
	for p in view.forage_points:
		if p.id == spot: point = p
	check(not point.is_empty() and str(point.item) == Config.forage_today(spot, str(view.season), s._save_id, int(view.day)), "视图里写的是今天这一样")
	if point.is_empty(): return
	goto(s, area, Vector2(point.x, point.y))
	var got = run(s, "forage_gather", {"spot_id": spot})
	check(str(got.get("result", {}).get("items", [{}])[0].get("id", "")) == str(point.item), "采到的就是视图里写的那一样")

## 五星鱼每种只能钓一次（2026-11-11 主管定，像传说鱼）：钓到过的五星鱼不再上钩，这一竿的记录写明排除了哪些，读档照着核对。
func _fish_id(eco: Dictionary, name: String) -> String:
	for id in eco.species:
		if str(eco.species[id].original_name) == name: return str(id)
	return ""

func _cast(host: Dictionary, seq: int, legends: Array) -> Dictionary:
	return FarmFishing.prepare_context(host, "outdoor_test", seq, false, 0.0, 0, 3, 0, false, true, false, false, true, FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, legends, {}, FarmFishing.FISH_POOL_VERSION)

func test_legend_fish() -> void:
	var eco: Dictionary = FarmFishing.ecology()
	var legends := []
	for id in eco.species:
		if int(eco.species[id].difficulty_stars) == 5: legends.append(str(id))
	check(legends.size() >= 5, "五星鱼有 %d 种" % legends.size())
	var star := _fish_id(eco, "星纹鱼")
	check(star in legends, "星纹鱼是五星")
	# 星见湖晴天夜里：星纹鱼和别的湖鱼都会上钩。
	var host := {"runtime_map_id": "functional_farm", "site_id": "lake", "day": 3, "season": "spring", "minute": 21 * 60, "weather": "sun",
		"player_position": [0, 0], "verified_gates": {"bridge_repaired": false}, "area": "star_crater"}
	var hit_seq := -1
	for seq in range(2, 600):
		var plain := _cast(host, seq, [])
		if plain.get("ok", false) and str(plain.context.encounter.species_id) == star: hit_seq = seq; break
	check(hit_seq > 0, "没钓到过时星纹鱼会上钩")
	if hit_seq < 0: return
	var with_rule := _cast(host, hit_seq, [star])
	check(with_rule.get("ok", false) and str(with_rule.context.encounter.species_id) != star, "钓到过以后同一竿换成别的鱼：%s" % str(with_rule.get("context", {}).get("encounter", {}).get("name", with_rule)))
	check(with_rule.get("context", {}).get("legend_excluded", []) == [star], "这一竿的记录写明排除了星纹鱼")
	var ever := false
	for seq in range(2, 300):
		var r := _cast(host, seq, [star])
		if r.get("ok", false) and str(r.context.encounter.species_id) == star: ever = true
	check(not ever, "钓到过以后 300 竿里再也没上钩")
	check(FarmFishing.validate_context(with_rule.context, "outdoor_test", 100000), "带排除名单的记录读档核对得过")
	var tampered: Dictionary = with_rule.context.duplicate(true)
	tampered.erase("legend_excluded")
	check(not FarmFishing.validate_context(tampered, "outdoor_test", 100000), "删掉排除名单就核对不过（重算会是星纹鱼）")
	check(FarmFishing.validate_context(_cast(host, hit_seq, []).context, "outdoor_test", 100000), "没有排除名单的旧记录照原样核对")
	# 云隐温泉冬天有汤主，也有鲤鱼、金鱼（2026-11-11 数值会话补，原来只有汤主，钓过一次后全年没鱼）：钓到过汤主以后照样有鱼。
	var onsen := {"runtime_map_id": "functional_farm", "site_id": "hotspring", "day": 87, "season": "winter", "minute": 600, "weather": "sun",
		"player_position": [0, 0], "verified_gates": {"bridge_repaired": false}, "area": "cloud_onsen"}
	var lord := _fish_id(eco, "汤主")
	var lord_seq := -1
	var onsen_fish := {}
	for seq in range(2, 400):
		var r := _cast(onsen, seq, [])
		if not r.get("ok", false): continue
		onsen_fish[str(r.context.encounter.name)] = true
		if lord_seq < 0 and str(r.context.encounter.species_id) == lord: lord_seq = seq
	check(lord_seq > 0 and onsen_fish.has("鲤鱼") and onsen_fish.has("金鱼"), "温泉冬天白天有汤主、鲤鱼、金鱼：%s" % str(onsen_fish.keys()))
	var after_lord := _cast(onsen, lord_seq, [lord])
	check(after_lord.get("ok", false) and str(after_lord.context.encounter.species_id) != lord, "钓到过汤主以后温泉照样有鱼：%s" % str(after_lord.get("context", {}).get("encounter", {}).get("name", after_lord)))
	var spring_onsen: Dictionary = onsen.duplicate(true)
	spring_onsen.day = 3; spring_onsen.season = "spring"
	check(_cast(spring_onsen, 5, []).get("ok", false), "温泉春天也有鱼")
	# 伏流洞不再每竿都是灯盲鱼
	var cave := {"runtime_map_id": "functional_farm", "site_id": "underground", "day": 3, "season": "spring", "minute": 600, "weather": "sun",
		"player_position": [0, 0], "verified_gates": {"bridge_repaired": false}, "area": "underground_stream"}
	var cave_fish := {}
	for seq in range(2, 300):
		var r := _cast(cave, seq, [])
		if r.get("ok", false): cave_fish[str(r.context.encounter.name)] = int(cave_fish.get(str(r.context.encounter.name), 0)) + 1
	check(cave_fish.has("灯盲鱼") and cave_fish.has("鲤鱼") and cave_fish.has("泥鳅") and int(cave_fish.get("灯盲鱼", 0)) < int(cave_fish.get("鲤鱼", 0)), "伏流洞春天白天：%s" % str(cave_fish))
	# 名单要是五星鱼、排好序、不重复。
	var common := _fish_id(eco, "鲤鱼")
	check(not _cast(host, hit_seq, [common]).get("ok", false), "不是五星的鱼不能放进名单")
	check(not _cast(host, hit_seq, ["no_such_fish"]).get("ok", false), "不认识的编号不行")
	var two: Array = legends.slice(0, 2)
	two.sort()
	two.reverse()
	check(not _cast(host, hit_seq, two).get("ok", false), "没排好序的不行")
	# 会话从鱼谱里挑出钓到过的五星鱼。
	var s = new_session()
	check(s._caught_legends({"progression_view": {"catalog": {star: {}, common: {}, lord: {}}}}) == ([lord, star] if lord < star else [star, lord]), "会话只把钓到过的五星鱼算进去，排好序")
	check(s._caught_legends({}) == [], "鱼谱是空的就不排除")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_legend_fish()
	test_forage_daily()
	test_fishing_border()
	test_onsen_water()
	test_onsen_every_pool()
	test_cast_over_low()
	test_cast_blocked_by_tall()
	test_cast_over_stump()
	test_cast_not_on_deck()
	test_felled_tree_path()
	test_mine_overnight()
	test_discard()
	print("Clear farm outdoor: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
