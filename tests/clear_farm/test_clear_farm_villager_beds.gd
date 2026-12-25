extends SceneTree
## 村民夜里躺在自己床上睡（2026-11-16，用户：坐卧照星露谷；docs/gameplay/坐卧做法_对照星露谷.md、座位与坐下.md 第十四节）：
## 睡觉时段走到自己的床边，再走到床尾、躺进被子里（被子是床的前挡，盖在人上面只露头），冒睡觉气泡；早上起床有起身过程。
## 谁睡哪张床：同一间卧室里床边点和床位按离得近的配（暂定，会话 bed_plan）；双人床两个位子；床不够的照旧站在床边。
const Session = preload("res://runtime/game_session.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const Map = preload("res://runtime/clear_farm_map.gd")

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


func _ticks(n: int, dt := 0.02) -> void:
	for i in n:
		for who in farm.npc_nodes: farm.npc_nodes[who]._process(dt)
		farm._tick_chairs(dt)


func _char(id: String) -> Dictionary:
	for c in farm.characters:
		if str(c.id) == id: return c
	return {}


func _at(minute: int) -> void:
	var now := int(farm.session.view().minute)
	if minute > now: farm.session.advance_time(float(minute - now), false)
	farm._sync_view()
	farm._update_npcs()


func _run() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/villager_beds_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	test_plan()
	test_night()
	test_pair()
	test_morning()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm villager beds: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## 配床：一张床位只配一个人、配的是同一间卧室里的床；双人床两个位子能配两个人。
func test_plan() -> void:
	var plan: Dictionary = farm.session.bed_plan("room_asakura_2f")
	check(plan.get("room_asakura_2f/床边·朝仓千夏", "") != "" and plan.get("room_asakura_2f/床边·朝仓直央", "") != "", "朝仓家二楼两个孩子都配上床（%s）" % plan)
	check(plan.values().size() == {}.merged(_flip(plan)).size(), "一张床位只配一个人")
	for key in plan:
		var bed: Dictionary = farm.session._seat_by_id(str(plan[key]))
		check(str(bed.area) == "room_asakura_2f" and str(bed.pose) == "lie", "%s 配的是同一间卧室里的床" % key)
	var grocery: Dictionary = farm.session.bed_plan("room_grocery_2f")
	# 2026-11-16 d8537672c 把双人被褥、儿童小床登记成能躺（docs/art/村民睡哪张床_20261116.md）：松原家 5 人都有床
	check(grocery.size() == 5, "杂货店二楼 5 个人都配上床（%d）" % grocery.size())


func _flip(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d: out[d[k]] = k
	return out


## 夜里：睡着、到了床边的人都躺在配给他的床位上，被子盖在人上面；配不上床的站着。
func test_night() -> void:
	_goto("room_asakura_2f", Vector2(150, 100))
	_at(25 * 60)
	var lying := 0
	var standing := 0
	for c in farm.characters:
		if not bool(c.get("asleep", false)) or not str(c.get("location_id", "")).get_slice("/", 1).begins_with("床边·"): continue
		var has_bed: bool = farm.session.bed_plan(str(c.area)).has(str(c.location_id))
		if has_bed:
			lying += 1
			if not (str(c.get("stance", "")) == "lie" and str(c.get("seat", {}).get("pose", "")) == "lie" and farm.session.seat_of(str(c.id)) == str(c.seat.id)):
				check(false, "%s 有床却没躺下（%s）" % [c.id, c.get("stance", "")])
		else:
			standing += 1
			check(str(c.get("stance", "")) == "", "%s 没配上床：照旧站着" % c.id)
	check(lying >= 30, "凌晨一点：%d 个人躺在床上，%d 个没床站着" % [lying, standing])
	# 朝仓千夏：画面上先走到床尾，再躺进去
	var who := "npc.asakura_chinatsu"
	var c := _char(who)
	check(str(c.get("stance", "")) == "lie", "朝仓千夏躺在床上")
	var node = farm.npc_nodes[who]
	var bed: Dictionary = farm.session._seat_by_id(str(c.seat.id))
	var stand: Vector2 = farm.session.TileMaps.facts("room_asakura_2f").points["床边·朝仓千夏"]
	check(stand != Vector2.INF and node.position == stand, "人站在自己那一侧的床边站点（%s）" % node.position)
	_ticks(1)  # 刚建的画面节点第一帧直接摆好；下面从站着重演一遍
	node._held = ""
	node._pose_amt = 0.0
	node._lag = Vector2.ZERO
	_ticks(3)
	check(node._held == "lie" and node._pose_amt > 0.0 and node._pose_amt < 1.0, "躺下是个过程")
	_ticks(80)
	check(node._held == "lie" and node._pose_amt == 1.0 and node.seat_bound, "躺好了")
	var part: Array = node.layer_part()
	check(not part.is_empty() and part[0] == node._pose_sheet, "千夏只画本人 pose.png 的睡头")
	check(node.head_y() < node.layer_seat.point.y - node.position.y, "睡觉气泡在枕头上方")
	var furniture: CanvasItem = farm._chair_node(bed)[0]
	check(furniture.visible and _fronts(str(bed.id)).size() == 1, "原床、人物、被子三层都在")


func _fronts(id: String) -> Array:
	return farm.seat_fronts.filter(func(n): return str(n.get_meta("seat").id).get_slice("#",0) == id.get_slice("#",0))


func test_pair() -> void:
	_goto("room_clinic_2f", Vector2(150,100))
	farm._update_npcs()
	_ticks(80)
	var owner = farm.npc_nodes["npc.mizusawa_nao"]
	var mate = farm.npc_nodes["npc.mizusawa_shugo"]
	check(owner.seat_id != mate.seat_id and owner.seat_id.get_slice("#",0) == mate.seat_id.get_slice("#",0), "水泽夫妇同床不同床位")
	var bed: Dictionary = farm.session._seat_by_id(owner.seat_id)
	var furniture: CanvasItem = farm._chair_node(bed)[0]
	var fronts := _fronts(owner.seat_id)
	check(owner.layer_seat.point.distance_to(mate.layer_seat.point) > 8 and owner.layer_part()[0] != mate.layer_part()[0], "各用自己的睡头和枕位")
	check(furniture.visible and fronts.size() == 1 and fronts[0].get_meta("sitters").size() == 2, "同一张床和被子只画一次")
	check(fronts[0].position.y > maxf(owner.position.y, mate.position.y), "被子盖在两人上面")
	for first in [owner,mate]:
		var other = mate if first == owner else owner
		first.stance = ""
		first._pose_amt = 0.45
		farm._tick_chairs(0.02)
		check(first.layer_part()[3].position.x == 192 and other.layer_part()[3].position.x >= 288 and furniture.visible, "一人坐床边起身，另一个仍在自己枕头上")
		first.stance = "lie"
		first._pose_amt = 1.0


## 早上：到了起床的点，先在床上起身，再走开。
func test_morning() -> void:
	farm.session._area = "farm"
	farm._apply_area()
	farm.session.set_player_position(Map.SPAWN)
	farm.player.position = Map.SPAWN
	var slept: Dictionary = farm._command("sleep", {"expected_day": int(farm.session.view().get("day", 1))})
	farm._apply_area()
	farm._sync_view()
	for i in 4: farm._close_modal()
	check(slept.get("ok", false), "主角睡到第二天")
	farm._update_npcs()
	# 找一个 6:00 还在床上躺着的人
	var who := ""
	for c in farm.characters:
		if str(c.get("stance", "")) == "lie" and str(c.get("location_id", "")).begins_with("room_"): who = str(c.id)
	check(who != "", "6:00 还有人在床上睡")
	if who == "": return
	var c := _char(who)
	_goto(str(c.area), Vector2(150, 100))
	farm._update_npcs()
	var node = farm.npc_nodes[who]
	_ticks(3)
	check(node._held == "lie" and node._pose_amt == 1.0, "%s 躺着" % who)
	var minute := int(farm.session.view().minute)
	for i in 300:
		minute += 1
		_at(minute)
		if str(_char(who).get("stance", "")) != "lie": break
	check(str(_char(who).get("stance", "")) == "" and farm.session.seat_of(who) == "", "%s %d 分起床，空出床位" % [who, minute])
	_ticks(5)
	check(node._held == "lie" and node._pose_amt < 1.0 and node._pose_amt > 0.0, "起床是个过程：先在床上起身")
	_ticks(80)
	check(node._held == "", "起身完再走")
