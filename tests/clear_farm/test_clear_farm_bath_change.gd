extends SceneTree
## 泡汤先换浴巾（2026-11-16，用户：“怎么是穿着衣服下去的，然后变成了浴巾？”“跟星露谷一样，走进更衣室，屏幕一黑，出来已经换好了”；
## docs/gameplay/座位与坐下.md 第十二节）：汤屋是 大堂 → 更衣室 → 浴场（必经），换装在更衣室通浴场那道门：
## 更衣室里还是衣服，过门到浴场是浴巾，回来换回。只看人在门的哪一侧，不靠计时；存读档、被传送、过夜都按所在的图。
## 主角和村民同一条规则；村民过这道门画面上藏一小会儿、从门口出现。浴巾走路图已到（6 位村民、男女主角各一张整图）。
const World = preload("res://runtime/clear_world.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const Session = preload("res://runtime/game_session.gd")
const CharacterArt = preload("res://ui/clear_farm/character_art.gd")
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
		for who in farm.npc_nodes: farm.npc_nodes[who]._process(dt)
		farm._tick_chairs(dt)


func _run() -> void:
	test_rules()
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/bath_change_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	test_player()
	test_save_load()
	test_villager_rule()
	test_villager_schedule()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm bath change: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## 规则：只看在哪张图；浴巾版走路图的取图和退回。
func test_rules() -> void:
	check(World.outfit_in("room_onsen_men") == "towel" and World.outfit_in("room_onsen_women") == "towel", "男汤、女汤里裹浴巾")
	check(World.outfit_in("room_onsen_bath") == "" and World.outfit_in("room_onsen_men_change") == "" and World.outfit_in("room_onsen_women_change") == "" and World.outfit_in("farm") == "" and World.outfit_in("home") == "" and World.outfit_in("") == "", "大堂、更衣室、农场、家里穿衣服")
	var dir := "res://assets/characters/x/"
	var with_towel := func(p: String) -> bool: return p.ends_with("walk_towel.png") or p.ends_with("walk_summer.png") or p.ends_with("run_summer.png")
	var no_towel := func(p: String) -> bool: return p.ends_with("walk_summer.png") or p.ends_with("run_summer.png")
	var a: Array = CharacterArt.sprite_paths(dir, "towel", "summer", with_towel)
	check(str(a[0]) == dir + "walk_towel.png" and str(a[1]) == dir + "walk_towel.png", "有 walk_towel.png：走、跑都用它")
	var b: Array = CharacterArt.sprite_paths(dir, "towel", "summer", no_towel)
	check(str(b[0]) == dir + "walk_summer.png" and str(b[1]) == dir + "run_summer.png", "没有 walk_towel.png：退回季节版")


func _exit_to(area: String, to: String) -> Dictionary:
	for e in TileMaps.facts(area).exits:
		if str(World.tile_target(e).get("area", "")) == to: return e
	return {}


func _pass(from: String, to: String) -> Dictionary:
	var door := _exit_to(from, to)
	if door.is_empty(): return {"ok": false, "error": "no_door"}
	farm.session.set_player_position(TileMaps.exit_rect(door).get_center())
	var went: Dictionary = farm.session.travel_tile(str(door.name))
	farm._apply_area()
	farm._sync_view()
	return went


## 主角：大堂 → 更衣室（还是衣服）→ 浴场（浴巾）→ 更衣室（衣服）→ 大堂；女汤那边进不去；被传送回家就是衣服。
func test_player() -> void:
	const LOBBY := "room_onsen_bath"
	const CHANGE := "room_onsen_men_change"
	const BATH := "room_onsen_men"
	_goto(LOBBY, Vector2(152, 84))
	farm._sync_view()
	check(str(farm.session.view().get("outfit", "x")) == "" and farm.player.outfit == "", "在大堂穿着衣服")
	check(_exit_to(LOBBY, BATH).is_empty() and not _exit_to(LOBBY, CHANGE).is_empty(), "大堂不直通浴场，先进更衣室")
	check(_pass(LOBBY, "room_onsen_women_change").get("error", "") == "wrong_bath", "男主角进不了女更衣室")
	var went := _pass(LOBBY, CHANGE)
	check(went.get("ok", false) and farm.session.current_area() == CHANGE, "从大堂进男更衣室（%s）" % went.get("error", ""))
	check(str(farm.session.view().outfit) == "" and farm.player.outfit == "" and farm.player.sheet_now() == "walk", "更衣室里还是衣服")
	went = _pass(CHANGE, BATH)
	check(went.get("ok", false) and farm.session.current_area() == BATH, "过更衣室通浴场的门（%s）" % went.get("error", ""))
	check(str(farm.session.view().outfit) == "towel" and farm.player.outfit == "towel", "过了这道门：裹浴巾")
	# 分层图（walk_towel_<层>.png，2026-11-16 美术补齐）优先，跟玩家选的颜色变；分层不齐时退回整张 walk_towel.png（不换色）
	check(farm.player.hero.has("walk_towel") and farm.player.sheet_now() == "walk_towel", "主角画裹浴巾的走路图")
	check(not farm.player.hero["walk_towel"].has("flat") and farm.player.hero["walk_towel"].has("top"), "浴巾图用的是分层的，按层换色")
	farm.player.running = true
	farm.player.moving = true
	check(farm.player.sheet_now() == "walk_towel", "跑也用这一张")
	farm.player.running = false
	farm.player.moving = false
	farm.player.set_hero_gender("female")
	check(farm.player.hero.has("walk_towel") and farm.player.sheet_now() == "walk_towel", "女主角也有裹浴巾的走路图")
	farm.player.set_hero_gender("male")
	went = _pass(BATH, CHANGE)
	check(went.get("ok", false) and farm.session.current_area() == CHANGE, "从浴场回更衣室")
	check(str(farm.session.view().outfit) == "" and farm.player.outfit == "" and farm.player.sheet_now() == "walk", "回到更衣室：换回衣服")
	check(_pass(CHANGE, LOBBY).get("ok", false) and farm.player.outfit == "", "回大堂穿着衣服")
	# 浴场只通自己那边的更衣室：裹着浴巾出不了汤屋，也到不了大堂
	var outs := {}
	for room in World.BATH_ROOMS:
		for e in TileMaps.facts(room).exits: outs[str(World.tile_target(e).get("area", ""))] = room
	check(outs.size() == 2 and outs.get("room_onsen_men_change", "") == "room_onsen_men" and outs.get("room_onsen_women_change", "") == "room_onsen_women", "男汤、女汤只通各自的更衣室，裹着浴巾出不去（%s）" % [outs])
	# 被传送：在浴场里直接回家
	_goto(BATH, Vector2(120, 216))
	farm._sync_view()
	check(farm.player.outfit == "towel", "回到男汤又是浴巾")
	_goto("home", Vector2(80, 80))
	farm._sync_view()
	check(str(farm.session.view().outfit) == "" and farm.player.outfit == "", "到家是衣服")


## 在浴池一侧存档：读回来还在浴池一侧、还是浴巾；过夜后在家、是衣服。
func test_save_load() -> void:
	_goto("room_onsen_men", Vector2(120, 216))
	var path: String = str(farm.save_root) + "bath_mid.json"
	check(farm.session.save_game(path).ok, "在男汤里存档")
	var fresh = Session.new()
	fresh.configure_map("clear_farm")
	check(fresh.load_game(path).ok and fresh.current_area() == "room_onsen_men" and str(fresh.view().get("outfit", "")) == "towel", "读档：还在男汤、裹着浴巾")
	_goto("farm", Map.SPAWN)
	farm._sync_view()
	check(farm.player.outfit == "", "走开后是衣服")
	check(farm.session.load_game(path).ok, "界面这边读档")
	farm._apply_area()
	farm._sync_view()
	check(farm.session.current_area() == "room_onsen_men" and farm.player.outfit == "towel", "界面读档后主角裹着浴巾")
	# 过夜：睡觉后人在家里
	farm.session._area = "farm"
	farm._apply_area()
	farm.session.set_player_position(Map.SPAWN)
	farm.player.position = Map.SPAWN
	var slept: Dictionary = farm._command("sleep", {"expected_day": int(farm.session.view().get("day", 1))})
	farm._apply_area()
	farm._sync_view()
	for i in 4: farm._close_modal()
	check(slept.get("ok", false) and farm.player.outfit == World.outfit_in(farm.session.current_area()) and farm.player.outfit == "", "睡到第二天：穿着衣服")


## 村民同一条规则：会话给在浴池一侧的人 outfit，别处没有；不改原来的数据。
func test_villager_rule() -> void:
	var raw := [{"id": "npc.a", "area": "room_onsen_men", "stance": "soak", "position": [100, 100]}, {"id": "npc.b", "area": "room_onsen_bath", "stance": "", "position": [100, 100]}, {"id": "npc.c", "area": "room_onsen_women", "stance": "", "position": [100, 100]}, {"id": "npc.d", "area": "room_onsen_men_change", "stance": "", "position": [56, 56]}]
	var out: Array = farm.session._seat_villagers(raw)
	check(str(out[0].get("outfit", "")) == "towel" and str(out[2].get("outfit", "")) == "towel" and not out[1].has("outfit") and not out[3].has("outfit"), "浴场里的村民裹浴巾（泡着、走着都算），大堂、更衣室里的穿衣服")
	check(not raw[0].has("outfit") and not raw[2].has("outfit"), "给的是副本，不动原来的数据")
	farm._sync_view()
	farm._update_npcs()
	var node = farm.npc_nodes.get("npc.asakura_masaomi")
	check(node != null, "朝仓正臣有画面节点")
	if node == null: return
	var keep: String = node.outfit
	node.outfit = "yukata"
	check(node.has_outfit_art(), "有 walk_yukata.png：这套衣服算换上了")
	node.outfit = "towel"
	check(node.has_outfit_art(), "朝仓正臣有 walk_towel.png：裹浴巾的走路图换上了")
	node.outfit = keep
	var other = farm.npc_nodes.get("npc.hanai_yu")
	if other != null:
		keep = other.outfit
		other.outfit = "towel"
		check(not other.has_outfit_art(), "没有 walk_towel.png 的村民（不去泡汤的）算没换上，退回原来的图")
		other.outfit = keep


func _char(id: String) -> Dictionary:
	for c in farm.characters:
		if str(c.id) == id: return c
	return {}


func _at(minute: int) -> void:
	var now := int(farm.session.view().minute)
	if minute > now: farm.session.advance_time(float(minute - now), false)
	farm._sync_view()
	farm._update_npcs()


## 按真实日程：等到有人去男汤泡汤（周二 19:00、周三 15:00，坏天气不去就看下一个备选日）。
## 大堂 → 更衣室（更衣处站 10 分钟，还是衣服）→ 过门到浴场（裹浴巾走到池边、下水、泡）→ 回更衣室（衣服）→ 出汤屋。
func test_villager_schedule() -> void:
	const CHANGE := "room_onsen_men_change"
	const BATH := "room_onsen_men"
	var found := false
	# 每次开档天气不一样，坏天气没人泡汤：往后八周的周二、周三都算备选（没人来的那天两步就跳过），不看运气
	var plans := []
	for week in 8:
		plans.append([2 + week * 7, 19 * 60, 20 * 60 + 30])
		plans.append([3 + week * 7, 15 * 60, 16 * 60 + 30])
	for plan in plans:
		while int(farm.session.view().get("day", 1)) < int(plan[0]):
			farm.session._area = "farm"
			farm._apply_area()
			farm.session.set_player_position(Map.SPAWN)
			farm.player.position = Map.SPAWN
			farm._command("sleep", {"expected_day": int(farm.session.view().get("day", 1))})
			farm._apply_area()
			farm._sync_view()
			for i in 4: farm._close_modal()
		_goto(CHANGE, Vector2(104, 88))
		_at(int(plan[1]) - 40)  # 先看一眼：这时人还在外面
		_at(int(plan[1]) + 5)   # 更衣处
		var who := ""
		for c in farm.characters:
			if str(c.get("area", "")) == CHANGE and "更衣处" in str(c.get("location_id", "")): who = str(c.id)
		if who == "": continue
		found = true
		var node = farm.npc_nodes[who]
		var c := _char(who)
		check(not c.has("outfit") and node.outfit != "towel" and node.visible and bool(c.get("visible", true)) and not farm._npc_changing.has(who), "%s 在更衣室的更衣处：还穿着衣服，看得到、能搭话" % who)
		# 过门到浴场：裹浴巾
		_goto(BATH, Vector2(40, 216))
		var minute := int(plan[1]) + 5
		for i in 20:
			minute += 1
			_at(minute)
			if str(_char(who).get("area", "")) == BATH: break
		c = _char(who)
		check(str(c.get("area", "")) == BATH and str(c.get("outfit", "")) == "towel" and node.outfit == "towel" and node.has_outfit_art() and not node.instant_pose, "%s 过门到了浴场：裹浴巾的走路图" % who)
		check(farm._npc_changing.has(who) and not node.visible, "过更衣室通浴场那道门：画面上藏一小会儿")
		var door: Vector2 = farm._npc_change_from.get(who, Vector2.INF)
		check(door.distance_to(TileMaps.facts(BATH).points["进门"]) < 0.01, "记下的是浴场这边的门口")
		_ticks(int(farm.CHANGE_HIDE / 0.02) + 2)
		farm._update_npcs()
		c = _char(who)
		check(node.visible and bool(c.get("visible", true)) and not farm._npc_change_from.has(who), "藏完出来：裹着浴巾、看得到、能搭话")
		# 泡着：是走到池边、下水的过程，不是直接摆好
		_at(int(plan[1]) + 30)
		c = _char(who)
		check(str(c.get("stance", "")) == "soak" and str(c.get("outfit", "")) == "towel", "%s %d 分时泡着（%s）" % [who, int(plan[1]) + 30, c.get("location_id", "")])
		_ticks(1)  # 时间是跳过去的，人一下挪了老远，这一帧会直接摆好；下面从站着重演一遍
		node._held = ""
		node._pose_amt = 0.0
		node._lag = Vector2.ZERO
		_ticks(3)
		check(node._held == "soak" and node._pose_amt > 0.0 and node._pose_amt < 1.0, "下水是个过程（裹着浴巾走到池里再往下蹲）")
		_ticks(120)
		check(node.visible and node._held == "soak" and node._pose_amt == 1.0 and node.z_index == 1, "泡好了")
		# 泡完回更衣室：过门换回衣服
		_goto(CHANGE, Vector2(104, 88))
		minute = int(plan[2]) - 14
		_at(minute)
		for i in 20:
			if str(_char(who).get("area", "")) == CHANGE: break
			minute += 1
			_at(minute)
		c = _char(who)
		check(str(c.get("area", "")) == CHANGE and not c.has("outfit") and node.outfit != "towel", "%s 回到更衣室：穿着衣服" % who)
		check(farm._npc_changing.has(who) and not node.visible, "回程过这道门也藏一小会儿")
		door = farm._npc_change_from.get(who, Vector2.INF)
		check(door.distance_to(TileMaps.facts(CHANGE).points["浴场口"]) < 0.01, "记下的是更衣室这边的浴场口")
		_ticks(int(farm.CHANGE_HIDE / 0.02) + 2)
		farm._update_npcs()
		check(not farm._npc_changing.has(who) and not farm._npc_change_from.has(who) and node.visible, "藏完从浴场口出来")
		break
	check(found, "头八周里有人按日程去泡汤")
