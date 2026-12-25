extends SceneTree
## 椅凳是单独的物件（2026-11-16，用户：椅子凳子得单独画素材，可以拉出来坐上去；docs/gameplay/座位与坐下.md 第十一节）：
## 桌子和椅凳是分开的两件（2026-11-16 美术拆开单画，地图上各摆各的；还没拆的图才走临时拆分表 config/seat_combos.json，现在表是空的）；村民按日程走到座位旁，椅凳拉出来、坐上去、带着人往里收，走了推回去；
## 朝上坐时椅凳画在人前面（前挡）；主角也能坐（照原来的 sit、stand），坐下、起身时椅凳一样拉出来、推回去；
## 座位有人坐别人不能坐；坐着不存档，读档后人站着、椅凳在原位。
const Seats = preload("res://runtime/seats.gd")
const Session = preload("res://runtime/game_session.gd")

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	call_deferred("_run")


func _goto(area: String, pos: Vector2) -> void:
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.session.player_position = pos


func _ticks(n: int, dt := 0.02) -> void:
	for i in n:
		for who in farm.npc_nodes: farm.npc_nodes[who]._process(dt)  # 看不见的也照常走（游戏里每帧都调）
		farm._tick_chairs(dt)


func _run() -> void:
	test_table()
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/seat_objects_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	test_split()
	test_player()
	test_player_animated()
	test_player_categories()
	test_villagers()
	test_sort_down()
	test_save_load()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm seat objects: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_table() -> void:
	check(Seats.combos().is_empty(), "课桌椅、餐馆桌凳换成单件以后，临时拆分表里没有条目了（%s）" % str(Seats.combos().keys()))
	for name in Seats.combos():
		var c: Dictionary = Seats.combos()[name]
		var tex: Texture2D = load("res://assets/map_interior/%s.png" % name)
		check(tex != null and Vector2(tex.get_size()) == Vector2(c.size[0], c.size[1]), "%s 的图和表里的大小一样" % name)
		for ch in c.chairs:
			var r := Rect2(ch.rect[0], ch.rect[1], ch.rect[2], ch.rect[3])
			check(Rect2(0, 0, c.size[0], c.size[1]).encloses(r) and r.has_point(Vector2(ch.seat[0], ch.seat[1])), "%s 的椅凳那一块在图里、坐点在椅凳上" % name)
			for t in c.table:
				check(not Rect2(t[0], t[1], t[2], t[3]).intersects(r), "%s 的桌子和椅凳不重叠" % name)
	var school: Array = _seats_of("room_school", "school_chair_up")  # 另有讲台边老师的椅子，是另一种
	var rest: Array = _seats_of("room_restaurant", "restaurant_stool")
	check(school.size() == 8 and school.all(func(s): return Seats.movable(s) and s.face == "up" and s.pose == "chair"), "教室 8 张课桌椅各一个座位，能拉出来、朝黑板坐（%d）" % school.size())
	check(rest.size() == 12 and rest.all(func(s): return Seats.movable(s) and s.face == "up"), "餐馆 6 张桌子 12 个凳子（%d）" % rest.size())
	# 2026-11-16 用户：人没坐在凳子上。有靠背的椅子朝上坐整把盖在人身上（照星露谷的前景图）；
	# 没靠背的凳子不切前挡，人画在凳子前面、屁股落在凳面上、只露出凳腿
	check(school[0].back and school[0].front.size() == 1 and school[0].front[0] == Rect2(Vector2.ZERO, school[0].size), "朝上坐的课桌椅整把当前挡（%s）" % [school[0].front])
	check(rest.all(func(s): return not s.back and s.front.is_empty()), "餐馆凳子没有靠背、没有前挡")
	var ids := {}
	for area in ["room_school", "room_restaurant", "room_office", "room_research", "room_ranch"]:
		for seat in Seats.map_seats(area): ids[seat.id] = int(ids.get(seat.id, 0)) + 1
	check(ids.values().all(func(n): return n == 1), "同一张图上每个座位的编号不重（桌边几只凳子落在不同的格）")
	var fixed: Array = Seats.make("x", "x", "mayor_chair", "down", Vector2(100, 100), Rect2i(6, 5, 1, 1), "6,5")
	check(not fixed.is_empty() and not Seats.movable(fixed[0]) and fixed[0].pose == "chair", "靠墙放的圈椅能坐、不拉出来")
	check(Seats.pull_dir("up") == Vector2.DOWN and Seats.pull_dir("left") == Vector2.RIGHT and Seats.CHAIR_TUCK < Seats.CHAIR_PULL, "椅凳往背离坐下朝向的那边拉，坐上去后收回一些")
	var bench: Array = Seats.make("x", "x", "park_bench_h100", "down", Vector2(100, 100), Rect2i(5, 5, 2, 1), "5,5")
	var chair: Array = Seats.make("x", "x", "f01_02", "up", Vector2(100, 100), Rect2i(6, 5, 1, 1), "6,5")
	check(not bench.is_empty() and not Seats.movable(bench[0]) and Seats.movable(chair[0]), "长椅不动，单独一件的椅子能拉出来")
	check(Seats.near(school, school[3].pos + Vector2(0, 14), 22.0).id == school[3].id and Seats.near(school, school[3].pos + Vector2(0, 60), 22.0).is_empty(), "按点找旁边的座位：近的找得到，远了没有")
	var ds: Array = _seats_of("room_mayor", "dresser_stool")
	var ps: Array = _seats_of("room_kashiwagi", "piano_stool")
	check(ds.size() == 1 and Seats.movable(ds[0]) and not ds[0].back and ds[0].front.is_empty(), "梳妆台凳能拉出来、无靠背无前挡")
	check(ps.size() == 1 and Seats.movable(ps[0]) and not ps[0].back and ps[0].front.is_empty(), "钢琴琴凳能拉出来、无靠背无前挡")


func _seats_of(area: String, art: String) -> Array:
	return Seats.map_seats(area).filter(func(s): return str(s.art).get_file().get_basename() == art)


## 地图上桌子和椅凳是两件：教室 8 张课桌、8 把学生椅，各是摆设层里的一张图；椅子收在课桌下（同一格），排在课桌前面。
func test_split() -> void:
	var layer: Node = farm.tile_maps["room_school"].get_node("摆设")
	var desks := []
	var chairs := []
	var made := 0
	for o in layer.get_children():
		if String(o.name).ends_with("_桌") or (o is Sprite2D and o.region_enabled): made += 1
		if not (o is Sprite2D) or o.texture == null: continue
		var file: String = o.texture.resource_path.get_file().get_basename()
		if o.texture.resource_path.contains("/seating/") and file.begins_with("school_desk_"): desks.append(o)
		if file == "school_chair_up": chairs.append(o)
	check(desks.size() == 8 and chairs.size() == 8 and made == 0, "教室摆着 8 张课桌、8 把学生椅，都是单独的图，不用再临时拆（%d/%d/%d）" % [desks.size(), chairs.size(), made])
	var paired := 0
	for c in chairs:
		for d in desks:
			if absf(c.position.x - d.position.x) < 2.0 and c.position.y > d.position.y and c.position.y - d.position.y < 1.0: paired += 1
	check(paired == 8, "每把椅子收在一张课桌下、排在课桌前面（%d）" % paired)
	var seat: Dictionary = _seats_of("room_school", "school_chair_up")[0]
	var found: Array = farm._chair_node(seat)
	check(found.size() == 3 and found[0] in chairs and (found[1] as Vector2).distance_to(seat.foot) < 0.1, "座位找得到自己那把椅子（就是摆设层里那张椅子图）")
	check(not load("res://runtime/tile_maps.gd").walkable("room_school", seat.pos), "椅子收在课桌那一格里，那格挡路")


func _stool() -> Dictionary:
	return _seats_of("room_restaurant", "restaurant_stool")[7]


## 主角坐凳子（画面不在跑：直接坐好）、起身，椅凳收到位、推回去；前挡在人前面，凳子在人后面一层也画着。
func test_player() -> void:
	var seat := _stool()
	_goto("room_restaurant", seat.pos + Vector2(0, 22))
	farm.player.facing = Vector2.UP
	check(farm._sit_on(seat), "主角坐上餐馆的凳子")
	_ticks(3)
	var id := str(seat.id)
	var found: Array = farm._chair_node(seat)
	check(farm.player.seat_pose == "chair" and farm.player.seat_face == "up" and farm._chair_off.get(id, Vector2.ZERO) == Vector2.DOWN * Seats.CHAIR_TUCK, "坐好了，凳子带着人收在往外 %.1f 的位置" % Seats.CHAIR_TUCK)
	check((found[0] as Node2D).position == (found[1] as Vector2) + Vector2.DOWN * Seats.CHAIR_TUCK, "凳子那件东西挪过去了")
	var sat_at: Vector2 = farm.player.position + farm.player.seat_point
	check(sat_at.distance_to(seat.pos + Vector2.DOWN * Seats.CHAIR_TUCK) < 0.01, "人坐在凳子的坐点上、跟着凳子挪")
	var fronts: Array = farm.seat_fronts.filter(func(n): return is_instance_valid(n) and str(n.get_meta("seat").id) == id)
	check(fronts.is_empty() and (found[0] as Node2D).position.y < farm.player.position.y, "凳子没有靠背：不切前挡，人画在凳子前面")
	# 主角坐椅子的姿势图（美术 11-16 交的 chair_<层>.png + chair_anchors.json）：凳子是椅子类，用新图；坐垫共用四向图
	check(farm.player.seat_pose == "chair" and farm.player.hero.has("chair") and farm.player.chair_sit(), "主角坐凳子：用坐椅子的图（chair_<层>.png）")
	var ca: Dictionary = farm.player.hero.chair_anchors
	check(Vector2(ca.chair_up.seat[0], ca.chair_up.seat[1]) == Vector2(48, 109) and int(ca.chair_side.feet) == 125 and str(ca.chair_side.faces) == "left" and float(ca.scale) == 1.0, "主角对位点转成三格各一份（屁股底边 109、脚底 125、侧面朝左）")
	farm.player.seat_pose = "floor"
	check(farm.player.chair_sit(), "坐垫使用四向坐姿")
	farm.player.seat_pose = "chair"
	var keep_chair = farm.player.hero["chair"]
	farm.player.hero.erase("chair")
	check(not farm.player.chair_sit(), "图不在照旧用 pose")
	farm.player.hero["chair"] = keep_chair
	var table: Node2D = null
	for o in farm.tile_maps["room_restaurant"].get_node("摆设").get_children():
		if o is Sprite2D and o.texture != null and o.texture.resource_path.ends_with("seating/restaurant_table.png") and o.position.distance_to(seat.foot) < 24.0: table = o
	check(table != null and table.position.y < farm.player.position.y, "桌子在人后面（按前后遮挡）")
	check(farm.session.sit(id).get("ok", false) and farm.session.take_seat("npc.kuno_saku", id).get("error", "") == "seat_taken", "主角坐着，别人占不了这个座")
	farm._stand_up()
	check(farm.player.seat_pose == "" and farm.session.seat_of("player") == "", "按方向键起身：人站回去")
	_ticks(20)
	check(not farm._chair_off.has(id) and (found[0] as Node2D).position == (found[1] as Vector2) and farm._player_chair.is_empty(), "凳子推回桌下")
	check(farm.seat_fronts.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion()).is_empty(), "没人坐，前挡撤掉")


## 画面在跑时：先拉出来（人还站着），再坐上去、往里收。
func test_player_animated() -> void:
	var seat := _stool()
	var id := str(seat.id)
	_goto("room_restaurant", seat.pos + Vector2(0, 22))
	farm.set_process(true)
	check(farm._sit_on(seat) and str(farm._player_chair.phase) == "pull" and farm.player.seat_pose == "", "先把凳子拉出来，人还站着")
	check(farm.session.seat_of("player") == id, "会话里已经算坐下（别人占不了）")
	farm._tick_chairs(farm.CHAIR_PULL_TIME * 0.5)
	var half: Vector2 = farm._chair_off.get(id, Vector2.ZERO)
	check(half.y > 0.0 and half.y < Seats.CHAIR_PULL and farm.player.seat_pose == "", "凳子在往外滑")
	farm._tick_chairs(farm.CHAIR_PULL_TIME)
	check(farm.player.seat_pose == "chair" and is_equal_approx(farm._chair_off[id].y, Seats.CHAIR_PULL), "拉到头，人坐上去")
	farm._tick_chairs(farm.CHAIR_SETTLE_TIME + 0.01)
	farm._tick_chairs(0.02)
	check(str(farm._player_chair.phase) == "hold" and is_equal_approx(farm._chair_off[id].y, Seats.CHAIR_TUCK), "带着人往里收一点")
	farm._stand_up()
	farm._tick_chairs(farm.CHAIR_PUSH_TIME * 0.5)
	check(farm.player.seat_pose == "" and farm._chair_off.get(id, Vector2.ZERO).y > 0.0 and farm._chair_off[id].y < Seats.CHAIR_TUCK, "起身后凳子往回推")
	farm._tick_chairs(farm.CHAIR_PUSH_TIME)
	farm._tick_chairs(0.02)
	check(not farm._chair_off.has(id), "推回原位")
	# 还在拉的时候就按方向键：不坐了，凳子推回去
	farm._sit_on(seat)
	farm._tick_chairs(farm.CHAIR_PULL_TIME * 0.5)
	farm._stand_up()
	check(farm.session.seat_of("player") == "" and farm.player.seat_pose == "", "拉到一半不坐了")
	for i in 20: farm._tick_chairs(0.02)
	check(not farm._chair_off.has(id) and farm._player_chair.is_empty(), "凳子推回去")
	farm.set_process(false)


## 村民按真实日程：周一 8:00 学生坐在教室，占着课桌椅；主角坐不了；椅子拉出来、收进去跟着村民坐下的过程；放学空出来、推回去。
func test_villagers() -> void:
	farm.session.advance_time(float(8 * 60 + 20 - int(farm.session.view().minute)), false)
	_goto("room_school", Vector2(168, 270))
	farm._sync_view()
	farm._update_npcs()
	var kid := {}
	for c in farm.session.live_characters():
		if str(c.id) == "npc.hanai_yu": kid = c
	check(str(kid.get("stance", "")) == "sit" and kid.has("seat") and str(kid.seat.id).begins_with("room_school:") and bool(kid.seat.movable) and str(kid.face) == "up", "花井悠 8:20 坐在教室的课桌椅上（%s）" % kid.get("seat", {}))
	var id := str(kid.get("seat", {}).get("id", ""))
	check(farm.session.who_sits(id) == "npc.hanai_yu", "这个座位是她占着")
	var seat: Dictionary = farm.session._seat_by_id(id)
	farm.session.set_player_position(seat.pos + Vector2(10, 20))
	check(farm.session.sit(id).get("error", "") == "seat_taken", "有人坐着，主角坐不了")
	var node = farm.npc_nodes["npc.hanai_yu"]
	check(node.seat_id == id and node.seat_bound and node.chair_pull == Vector2.DOWN and node.seat_shift.distance_to(seat.pos - node.position) < 0.01, "村民的画面知道坐哪把椅子、往哪拉")
	# 刚进这张图：已经坐好，椅子收在带人的位置
	_ticks(3)
	var found: Array = farm._chair_node(seat)
	check(node.chair_offset() == Vector2.DOWN * Seats.CHAIR_TUCK and (found[0] as Node2D).position == (found[1] as Vector2) + Vector2.DOWN * Seats.CHAIR_TUCK, "坐着：椅子带着人收在往外 %.1f 的位置" % Seats.CHAIR_TUCK)
	var fronts: Array = farm.seat_fronts.filter(func(n): return is_instance_valid(n) and str(n.get_meta("seat").id) == id)
	check(node.seat_sort_y() > found[0].position.y and fronts[0].position.y >= node.seat_sort_y(), "日程人物排在课桌与椅背之间")
	check((found[0] as CanvasItem).visible and node.layer_part()[0] == node._sit_sheet, "日程中的学生坐在自己的课桌椅上")
	check(fronts.size() == 1 and fronts[0].position.y > node.position.y and fronts[0].get_parent() == node.get_parent(), "面朝黑板，椅背排在学生前面")
	# 重新演一遍坐下：站着（转身）时椅子拉出来，拉到头最远，坐下后收一些
	node._held = ""; node._pose_amt = 0.0
	var peak := 0.0
	var first := 0.0
	for i in 60:
		node._process(0.02)
		farm._tick_chairs(0.02)
		var off: Vector2 = farm._chair_off.get(id, Vector2.ZERO)
		if i == 2: first = off.y
		peak = maxf(peak, off.y)
	check(first > 0.0 and first < Seats.CHAIR_PULL and peak > Seats.CHAIR_PULL * 0.9 and peak <= Seats.CHAIR_PULL + 0.01 and is_equal_approx(farm._chair_off[id].y, Seats.CHAIR_TUCK), "村民坐下：椅子先拉出来 %.1f，坐上去后收到 %.1f" % [peak, farm._chair_off.get(id, Vector2.ZERO).y])
	# 放学：会话空出座位，人起身完椅子推回去
	farm.session.advance_time(float(14 * 60 + 10 - int(farm.session.view().minute)), false)
	farm._sync_view()
	farm._update_npcs()
	check(farm.session.who_sits(id) == "", "放学了座位空出来")
	_ticks(3)
	check(farm._seat_leaving.has("npc.hanai_yu") or not node.posing(), "起身的那一小会儿前挡还留着")
	_ticks(80)
	farm._update_npcs()
	_ticks(3)
	check(not farm._chair_off.has(id) and (found[0] as Node2D).position == (found[1] as Vector2) and node.seat_id == "", "人站起来后椅子推回原位")
	check(farm.session.sit(id).get("ok", false), "空出来的座位主角能坐")
	farm.session.stand()


func _fake(w: int, h: int) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 0, 0, 1))
	return ImageTexture.create_from_image(img)


func test_player_categories() -> void:
	var school: Array = _seats_of("room_school", "school_chair_up")
	var bed: Dictionary = farm.session.seats("room_asakura_2f").filter(func(seat): return seat.pose == "lie")[0]
	var stool := _stool()
	var unscaled: Dictionary = Seats.make("preview", "preview", "school_chair", "up", Vector2.ZERO, Rect2i(0, 0, 1, 1), "0,0")[0]
	check(Seats.category(unscaled) == "low" and Seats.category(school[0]) == "high", "学生椅按原尺寸和实景型号分别选坐姿")
	check(Seats.category(stool) == "mid" and Seats.category(bed) == "bed", "餐馆木凳与床的坐卧类别")
	_goto("room_restaurant", stool.pos + Vector2(0, 22))
	var p = farm.player
	var layers := ["body", "hair", "top", "bottom", "shoes"]
	p._cat_cache[p.hero_dir + "cat_anchors.json"] = {"layers": layers, "cell": [96, 128], "mid": {"up": {"seat": [48, 100], "feet": 124}}}
	var fin := {}
	var into := {}
	for l in layers:
		fin[l] = _fake(384, 128)
		into[l] = _fake(384, 120)
	p._cat_cache[p.hero_dir + "sit_mid"] = fin
	p._cat_cache[p.hero_dir + "sit_mid_in"] = into
	farm._sit_on(stool)
	_ticks(3)
	check(p.seat_cat == "mid" and p.cat_ready() and p.cat_frame() == "sit_mid_in", "主角刚坐下：普通椅类，正在坐下那张（%s）" % p.cat_frame())
	_ticks(12)
	check(p.cat_frame() == "sit_mid", "0.15 秒后：坐好那张")
	var pg: Array = p._cat_geom()
	var hip: Vector2 = p.position + (pg[0] as Transform2D) * ((pg[1] as Rect2).position + Vector2(48, 100) / 4.0)
	check(hip.distance_to(stool.pos + farm._chair_off.get(str(stool.id), Vector2.ZERO)) < 0.6, "屁股底边对到凳面坐点（差 %.2f）" % hip.distance_to(stool.pos + farm._chair_off.get(str(stool.id), Vector2.ZERO)))
	check((pg[2] as Rect2).position.x == 96.0, "朝上用第 1 格")
	var stool_node: Array = farm._chair_node(stool)
	check((stool_node[0] as CanvasItem).visible, "家具照旧画（不藏）")
	farm._stand_up()
	_ticks(30)
	p._cat_cache.erase(p.hero_dir + "cat_anchors.json")
	p._cat_cache.erase(p.hero_dir + "sit_mid")
	p._cat_cache.erase(p.hero_dir + "sit_mid_in")
	check(not p.cat_ready(), "图拿掉：照旧用 chair 分层图")


## 村民从座位北侧坐下，人物按椅面排在椅凳之前，家具原图留在原位。
func test_sort_down() -> void:
	var seat := {}
	for area in farm.tile_maps.keys():
		for s in farm.session.seats(str(area)):
			if str(s.face) == "up" or str(s.pose) != "chair" or not farm.session.who_sits(str(s.id)).is_empty(): continue
			var found: Array = farm._chair_node(s)
			if not found.is_empty() and found[0] is Sprite2D: seat = s
		if not seat.is_empty(): break
	check(not seat.is_empty(), "图块地图里有不是朝上坐的单独椅子")
	if seat.is_empty(): return
	_sort_case(seat)
	# 朝上坐的凳子（没靠背）也一样：人在凳子前面
	var stool := _stool()
	check(str(stool.face) == "up" and not stool.back, "餐馆凳子朝上坐、没靠背")
	_sort_case(stool)


func _sort_case(seat: Dictionary) -> void:
	_goto(str(seat.area), (seat.pos as Vector2) + Vector2(40, 40))
	farm._sync_view()
	farm._update_npcs()
	var chair: Sprite2D = farm._chair_node(seat)[0]
	var base: Vector2 = chair.position
	var base_offset: Vector2 = chair.offset
	var drawn_y := chair.position.y + chair.offset.y * absf(chair.scale.y)
	# 借一位村民的节点坐上去：他站的那一格在椅子北边
	var who := "npc.hanai_yu"
	var node = farm.npc_nodes[who]
	var keep := {"position": node.position, "visible": node.visible, "stance": node.stance, "area": node.area_id}
	check(farm.session.take_seat(who, str(seat.id)).get("ok", false), "村民占上这把椅子（%s，朝 %s）" % [seat.id, seat.face])
	node.visible = true
	node.position = Vector2((seat.pos as Vector2).x, base.y - 10.0)
	node._process(0.02)
	node.seat_id = str(seat.id)
	node.layer_seat = node.layer_for(seat)
	node.seat_pose = seat.pose
	node.chair_pull = Vector2.ZERO
	node.seat_bound = true
	node.seat_shift = (seat.pos as Vector2) - node.position
	node.stance = "sit"
	node.face = str(seat.face)
	node._pose_now()
	check(node.posing() and node.position.y < base.y, "村民的节点在椅子北边（不处理的话椅子会盖住他）")
	farm._tick_chairs(0.02)
	check(chair.position.y < node.seat_sort_y(), "%s：坐姿按椅面排序，椅凳在人后面" % seat.id)
	check(is_equal_approx(chair.position.y + chair.offset.y * absf(chair.scale.y), drawn_y) and is_equal_approx(chair.position.x, base.x), "椅子的图还在原位（只改了排序位置）")
	# 起身走了：排序还原
	farm.session.leave_seat(who)
	node.stance = ""
	node._pose_now()
	node.seat_id = ""
	node.layer_seat = {}
	node.seat_bound = false
	node.seat_shift = Vector2.ZERO
	farm._tick_chairs(0.02)
	farm._tick_chairs(0.02)
	check(chair.position == base and chair.offset == base_offset and farm._chair_lift.is_empty(), "%s：人走了椅凳的排序位置还原" % seat.id)
	node.position = keep.position
	node.visible = keep.visible
	node.stance = keep.stance
	farm._update_npcs()


## 坐着不存档：读档后人站着，椅凳在原位。
func test_save_load() -> void:
	var seat := _stool()
	var id := str(seat.id)
	_goto("room_restaurant", seat.pos + Vector2(0, 22))
	farm._sit_on(seat)
	_ticks(3)
	var path: String = str(farm.save_root) + "seat_mid.json"
	check(farm.session.save_game(path).ok, "坐着存档")
	var fresh = Session.new()
	fresh.configure_map("clear_farm")
	check(fresh.load_game(path).ok and fresh.seat_of("player") == "" and fresh.seated_in("room_restaurant").is_empty(), "读档后没人坐着")
	check(fresh.player_position.distance_to(seat.pos + Vector2(0, 22)) < 0.01, "存档里人的位置是坐下前站的那格")
	check(farm.session.load_game(path).ok, "界面这边读档")
	farm._sync_view()
	farm._apply_seat()
	_ticks(20)
	var found: Array = farm._chair_node(seat)
	check(farm.player.seat_pose == "" and not farm._chair_off.has(id) and (found[0] as Node2D).position == (found[1] as Vector2), "读档后人站着、凳子在原位")
