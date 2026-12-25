extends SceneTree
## 站着的村民不发呆（2026-11-16，用户走进杂货店：“他们不应该干点什么事吗？买东西也好、看货也好、聊天也好”）：
## 规则表 config/villager_idle.json，逻辑 runtime/villager_idle.gd，村民日程 runtime/villagers.gd 的 _locate、_unclash 接上。
## 核对：表里各店的看货站、结账站都能走、在卖场里；按在做的事分对类；同样的输入算出同样的位置；只在原地附近几格、能走的格上走；
## 真的会动、不同人迈步的时刻不一样；客人会去柜台前、面朝店主；店主不挪、平常朝着柜台前；坐着的人不动；同一刻没人踩同一格；
## view 和 where 给的位置一样。
const Idle = preload("res://runtime/villager_idle.gd")
const Routes = preload("res://runtime/villager_routes.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const Session = preload("res://runtime/game_session.gd")

var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	test_table()
	test_kinds()
	test_stroll()
	test_shop()
	test_keeper()
	test_village()
	print("Clear farm villager idle: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _cell_pos(c: Array) -> Vector2:
	return (Vector2(c[0], c[1]) + Vector2(0.5, 0.5)) * 16.0


func test_table() -> void:
	var t := Idle.rules()
	var rows: Array = t.get("kinds", {}).get("rows", [])
	check(not rows.is_empty() and str(rows[-1].id) == "stand", "规则表读得到，最后一类是其余站着的")
	for room in t.shops:
		if room == "note": continue
		var s: Dictionary = t.shops[room]
		var r: Array = s.rect
		check(_cell_pos(s.counter) == TileMaps.facts(room).points["柜台前"], "%s 的结账站跟随柜台前点位" % room)
		var cells: Array = s.browse + [s.counter]
		for c in cells:
			var inside: bool = c[0] >= r[0] and c[0] <= r[2] and c[1] >= r[1] and c[1] <= r[3]
			check(TileMaps.has(room) and TileMaps.walkable(room, _cell_pos(c)) and inside, "%s 的站位 %s 能走、在卖场里" % [room, c])
			check(str(c[2]) in Idle.DIRS, "%s 的站位 %s 有朝向" % [room, c])


func test_kinds() -> void:
	var shop_base: Vector2 = TileMaps.facts("room_grocery").points["店里"]
	check(str(Idle.kind_of("room_grocery", shop_base, "room_grocery/店里", "买东西").get("id", "")) == "shop", "杂货店卖场里买东西：看货、结账")
	check(str(Idle.kind_of("room_grocery", TileMaps.facts("room_grocery").points["柜台后"], "room_grocery/柜台后", "看店").get("id", "")) == "keeper", "柜台后：店主")
	check(str(Idle.kind_of("room_grocery", TileMaps.facts("room_grocery").points["家里"], "room_grocery/家里", "拼旧盒子").get("id", "")) == "stand", "杂货店后屋的家里不算卖场")
	check(str(Idle.kind_of("shop_street", _cell_pos([45, 43]), "shop_street/广场", "散步").get("id", "")) == "stroll", "广场散步：沿一段路慢走")
	check(str(Idle.kind_of("shop_street", _cell_pos([45, 43]), "shop_street/广场", "等你约会").get("id", "")) == "wait", "等人：来回踱步")
	check(str(Idle.kind_of("sakurazaka", _cell_pos([40, 40]), "sakurazaka/花坛", "看花").get("id", "")) == "flower", "看花：换地方再看")
	check(str(Idle.kind_of("shop_street", _cell_pos([45, 43]), "shop_street/广场", "和晴人闲聊").get("id", "")) == "chat", "闲聊：聊几句换位置")
	check(Idle.kind_of("shiomi_harbor", _cell_pos([40, 36]), "shiomi_harbor/码头", "钓鱼").is_empty(), "钓鱼有固定动作，不动")
	check(Idle.kind_of("room_smithy", _cell_pos([12, 4]), "room_smithy/炉子前", "打铁").is_empty(), "炉子前打铁不动")


## 散步：只在原地 3 格左右、能走的格上；真的会走、会停；同样输入同样结果；两个人迈步的时刻不一样。
func test_stroll() -> void:
	var base := _cell_pos([45, 43])
	var row := Idle.kind_of("shop_street", base, "shop_street/广场", "散步")
	var stops := {}
	var moving := 0
	var far := 0.0
	var bad := []
	var a_moves := []
	var b_moves := []
	var last_a := Vector2.INF
	var last_b := Vector2.INF
	var same := true
	for i in 480:
		var m := i * 0.5
		var d := Idle.drift("npc.hanai_shogo", 1, "shop_street", base, "shop_street/广场", "散步", m)
		var e := Idle.drift("npc.katayama_tatsuo", 1, "shop_street", base, "shop_street/广场", "散步", m)
		if i % 60 == 0 and d != Idle.drift("npc.hanai_shogo", 1, "shop_street", base, "shop_street/广场", "散步", m): same = false
		var p: Vector2 = d.pos
		if not Routes.walkable("shop_street", p): bad.append(p)
		far = maxf(far, p.distance_to(base))
		if bool(d.moving): moving += 1
		else: stops[Vector2i((p / 16.0).floor())] = true
		if last_a != Vector2.INF and p != last_a and a_moves.size() < 3: a_moves.append(m)
		if last_b != Vector2.INF and e.pos != last_b and b_moves.size() < 3: b_moves.append(m)
		last_a = p
		last_b = e.pos
	check(same, "同样的输入算出同样的位置")
	check(bad.is_empty(), "走的每一步都在能走的格上（%s）" % str(bad.slice(0, 3)))
	check(far <= (float(row.radius) * 1.5 + 1.5) * 16.0, "只在原地附近走（最远 %.1f 格）" % (far / 16.0))
	check(stops.size() >= 4 and moving > 10 and moving < 400, "四个小时里换了 %d 处停下、走了 %d 刻" % [stops.size(), moving])
	check(Idle.drift("npc.hanai_shogo", 1, "shop_street", base, "shop_street/广场", "散步", 0.0).pos == base, "刚到时就在点上")
	check(a_moves != b_moves, "两个人迈步的时刻不一样（%s / %s）" % [a_moves, b_moves])


## 店里：客人在看货站之间走、面朝货架，偶尔走到柜台前面朝店主；店里帮忙整理的家人不去柜台。
func test_shop() -> void:
	var base: Vector2 = TileMaps.facts("room_grocery").points["店里"]
	var shop: Dictionary = Idle.rules().shops.room_grocery
	var shelf_faces := {}
	for s in shop.browse: shelf_faces[Vector2i(s[0], s[1])] = str(s[2])
	var counter := Vector2i(shop.counter[0], shop.counter[1])
	var at_counter := 0
	var counter_ok := true
	var shelf_ok := 0
	var shelf_bad := 0
	var helper_counter := 0
	for i in 800:
		var m := i * 0.5
		var d := Idle.drift("npc.fujino_harue", 2, "room_grocery", base, "room_grocery/店里", "买东西", m)
		var c := Vector2i((Vector2(d.pos) / 16.0).floor())
		if not bool(d.moving) and str(d.at) == "counter":
			at_counter += 1
			if c != counter or str(d.face) != "up": counter_ok = false
		if not bool(d.moving) and str(d.at) == "shelf":
			if str(shelf_faces.get(c, "")) == str(d.face): shelf_ok += 1
			else: shelf_bad += 1
		var h := Idle.drift("npc.matsubara_noriko", 2, "room_grocery", base, "room_grocery/店里", "整理陈列", m)
		if str(h.at) == "counter": helper_counter += 1
	check(at_counter > 0 and counter_ok, "买东西的客人去过柜台前，站在结账站、面朝店主（%d 刻）" % at_counter)
	check(shelf_ok > 50 and shelf_bad == 0, "看货时站在看货站、面朝货架（%d 刻，朝向不对 %d）" % [shelf_ok, shelf_bad])
	check(helper_counter == 0, "店里整理陈列的家人不去柜台前结账")


## 店主：不挪地方，平常朝着柜台前，偶尔转身整理身后的货架，转一会儿就转回来。
func test_keeper() -> void:
	var base: Vector2 = TileMaps.facts("room_grocery").points["柜台后"]
	var down := 0
	var up := 0
	var moved := false
	for i in 600:
		var d := Idle.drift("npc.matsubara_kosuke", 1, "room_grocery", base, "room_grocery/柜台后", "看店", i * 0.5)
		if Vector2(d.pos) != base: moved = true
		if str(d.face) == "down": down += 1
		if str(d.face) == "up": up += 1
	check(not moved, "店主不离开柜台后")
	check(down > 400 and up > 10, "店主平常朝着柜台前（%d 刻），偶尔转身朝货架（%d 刻）" % [down, up])


## 真实日程：坐着的人不动；同一刻站着的人不踩同一格；view 和 where 一样。
func test_village() -> void:
	var s = Session.new()
	s.configure_map("clear_farm")
	s.autosave_path = "user://villager_idle_test/auto.json"
	check(s.new_game().get("ok", false), "开新档")
	s.live_characters()
	var cache: Dictionary = s._live_village_cache
	var ctx: Dictionary = s._village_context(cache.clock, cache.social, true, s._live_social_context)
	var clash := []
	var drifted := 0
	var sit_bad := []
	var where_bad := []
	for minute in [500, 560, 620, 700, 900, 1000, 1130]:
		ctx.minute = float(minute)
		var v: Dictionary = cache.village.view(ctx)
		var taken := {}
		for c in v.characters:
			var at := Vector2(c.position[0], c.position[1])
			if minute == 620:
				var w: Dictionary = cache.village.where(str(c.id), ctx)
				if w.pos != at: where_bad.append(c.name)
			if str(c.area) == "" or bool(c.walking): continue
			if str(c.get("stance", "")) != "":
				if str(c.get("idle_kind", "")) != "": sit_bad.append(c.name)
				continue
			if str(c.get("idle_kind", "")) != "": drifted += 1
			var key := "%s|%s" % [c.area, Vector2i((at / 16.0).floor())]
			if taken.has(key): clash.append("%d %s %s" % [minute, c.name, taken[key]])
			taken[key] = c.name
	check(where_bad.is_empty(), "view 和 where 给的位置一样（%s）" % str(where_bad))
	check(sit_bad.is_empty(), "坐着、泡汤的人没有小动作（%s）" % str(sit_bad))
	check(drifted > 40, "站着的人大多有小动作（%d 人次）" % drifted)
	check(clash.is_empty(), "同一刻站着的人不踩同一格（%s）" % str(clash.slice(0, 5)))
