extends SceneTree
## 用户 11-16 试玩问题修完的验收录像（主管派的一批）：
## ① 空手走路无框 ② 拿锄头有框 ③ 拿种子有框 ④ 举着木材和空手比大小 ⑤ 走过大树桩上面那排（原来空气墙）
## ⑥ 拿镰刀走动没有范围格 ⑦ 鼠标指两格外，框退回面前那格 ⑧ 砍树看木屑 ⑨ 鼠标指树苗、杂草、小石头、树枝、大倒木看提示
## ⑩ 镰刀割树苗割不动、斧头砍树苗 ⑪ 种下的小苗镰刀割掉 ⑫ 樱花树、落叶树近景（花瓣落叶从树冠里飘出）
## 用法：Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720 --fixed-fps 30
##   --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_user_fixes_1116.gd
const World := preload("res://runtime/clear_world.gd")
const WorldObjects := preload("res://runtime/world_objects.gd")
var farm
var Map
var t0 := 0


func _initialize() -> void:
	call_deferred("_start")


func _wait(n: int) -> void:
	for i in n:
		if is_instance_valid(farm): farm.focused = true
		t0 += 1
		await process_frame


func _mark(text: String) -> void:
	print("REC [%.1f 秒] %s" % [t0 / 30.0, text])


func _key_hold(code: int, frames: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(frames)
	var u := InputEventKey.new()
	u.physical_keycode = code
	u.keycode = code
	u.pressed = false
	Input.parse_input_event(u)
	await _wait(4)


func _goto(pos: Vector2, facing: Vector2) -> void:
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.player.facing = facing
	farm._update_camera()


func _area(id: String, pos: Vector2) -> void:
	if farm.session._area != id:
		farm.session._area = id
		farm.session.set_player_position(pos)
		farm.player.position = pos
		farm._arrive({"ok": true})
	_goto(pos, Vector2.DOWN)


func _hold(id: String) -> void:
	if id == "":
		var slots: Array = farm.state.get("bag", {}).get("slots", [])
		for i in 12:
			var idx: int = farm.hotbar_row * 12 + i
			if idx >= slots.size() or slots[idx] == null:
				farm.hotbar_index = i
				break
	else:
		farm._hold_item(id)
	farm._sync_held(true)
	await _wait(2)
	print("REC   手上=%s tool=%d 画框=%s" % [farm.held_id, farm.tool, farm._tile_frame_shown()])


func _mouse_at(world: Vector2) -> void:
	var canvas: Vector2 = farm.get_global_transform_with_canvas() * world
	var at: Vector2 = root.get_final_transform() * canvas
	for i in 3:
		var e := InputEventMouseMotion.new()
		e.position = at + Vector2(i, 0)
		e.global_position = e.position
		e.relative = Vector2(1, 0)
		Input.parse_input_event(e)
		await _wait(2)


func _key_mode() -> void:
	farm.mouse_target = false


func _first(kinds: Array, near: Vector2i, skip := []) -> Vector2i:
	var best := Vector2i(-1, -1)
	for tile in farm.obstacle_props:
		if tile in skip or not str(Map.obstacle_at(tile, farm.cleared)) in kinds: continue
		if Map.objects().get(tile, {}).has("main"): continue
		if best.x < 0 or Vector2(tile).distance_to(Vector2(near)) < Vector2(best).distance_to(Vector2(near)): best = tile
	return best


func _give(items: Array) -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	var slots: Array = doc.state.slots
	for item in items:
		var put := false
		for i in slots.size():
			if slots[i] == null:
				slots[i] = item
				put = true
				break
		if not put: slots.append(item)
	doc.state.slots = slots
	var candidate = s._ledger()
	candidate.load_json(JSON.stringify(doc))
	s.ledger = candidate
	farm._sync_view(true)


func _swing() -> void:
	farm.state["stamina"] = 300
	farm.swing(farm.target_tile())
	for k in 40:
		if farm.player.action == "" and not farm._hero_hit.is_valid(): break
		await _wait(1)
	await _wait(10)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_user_fixes_1116/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	Map = farm.Map
	await _wait(3)
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(240.0, false)
	var oak_seed := str(WorldObjects.doc().wild_species.oak.seed)
	_give([{"id": "turnip_seed", "quantity": 10, "quality": 0}, {"id": "wood", "quantity": 5, "quality": 0}, {"id": oak_seed, "quantity": 3, "quality": 0}])
	farm._close_modal()
	_area(World.FARM, farm.player.position)
	await _wait(20)
	var stump := _first(["big_stump"], Vector2i(25, 20))
	var base := stump + Vector2i(-3, -3)
	_key_mode()
	_mark("① 空手走路：没有框")
	_goto(Map.tile_center(base), Vector2.RIGHT)
	await _hold("")
	await _wait(15)
	await _key_hold(KEY_D, 45)
	_mark("② 拿锄头：面前一格有框")
	await _hold("hoe")
	await _key_hold(KEY_A, 45)
	_mark("③ 拿种子：有框")
	await _hold("turnip_seed")
	await _key_hold(KEY_D, 45)
	_mark("④ 举着木材（不画框）和空手比大小")
	for i in 2:
		await _hold("wood")
		await _wait(40)
		await _hold("")
		await _wait(40)
	_mark("⑥ 拿镰刀走动：没有范围格")
	await _hold("tool_05_1")
	await _key_hold(KEY_A, 45)
	await _key_hold(KEY_S, 30)
	if stump.x >= 0:
		_mark("⑤ 大树桩上面那排从左走到右（原来是空气墙）")
		await _hold("")
		_goto(Map.tile_center(stump + Vector2i(-2, -1)) + Vector2(0, 2), Vector2.RIGHT)
		await _wait(20)
		var x0: float = farm.player.position.x
		await _key_hold(KEY_D, 70)
		print("REC   树桩上面一排走过 %.1f → %.1f（要过 %.1f）" % [x0, farm.player.position.x, Map.tile_center(stump + Vector2i(2, 0)).x])
		await _wait(15)
	_mark("⑦ 拿锄头，鼠标指两格外：框退回面前那格；指身边一格：框那格")
	await _hold("hoe")
	_goto(Map.tile_center(base), Vector2.RIGHT)
	await _wait(10)
	await _mouse_at(Map.tile_center(base + Vector2i(0, 3)))
	await _wait(40)
	print("REC   指 3 格外：框在 %s，面前 %s" % [farm._frame_tile(), farm._front_tile()])
	await _mouse_at(Map.tile_center(base + Vector2i(1, 1)))
	await _wait(40)
	print("REC   指斜下一格：框在 %s" % [farm._frame_tile()])
	_key_mode()
	_mark("⑧ 砍农场开局的树看木屑")
	var tree := _first(["oak", "maple", "cedar"], base)
	if tree.x >= 0:
		await _hold("axe")
		_goto(Map.tile_center(tree) + Vector2(-16, 0), Vector2.RIGHT)
		await _wait(20)
		for i in 24:
			await _swing()
			if farm.cleared.has(Map.plot_id(tree)): break
		await _wait(30)
	_mark("⑨ 鼠标指树苗、杂草、小石头、树枝、大倒木看提示")
	var logs := []
	for kind in [["sapling"], ["weeds"], ["pebble"], ["twig"], ["log"], ["log"]]:
		var t := _first(kind, base, logs)
		if t.x < 0: continue
		if kind[0] == "log": logs.append(t)
		await _hold("hoe")
		_goto(Map.tile_center(t) + Vector2(-20, 0), Vector2.RIGHT)
		await _wait(10)
		await _mouse_at(Map.tile_center(t))
		await _wait(45)
		var cue: Dictionary = farm._world_cue()
		print("REC   指着 %s：%s" % [kind[0], cue.text])
	_key_mode()
	_mark("⑩ 镰刀割树苗割不动，斧头一下砍掉")
	var sap := _first(["sapling"], base)
	if sap.x >= 0:
		_goto(Map.tile_center(sap) + Vector2(-16, 0), Vector2.RIGHT)
		await _hold("tool_05_1")
		await _wait(10)
		await _swing()
		print("REC   镰刀之后树苗还在：%s（提示：%s）" % [Map.obstacle_at(sap, farm.cleared) == "sapling", farm.message])
		await _wait(30)
		await _hold("axe")
		await _swing()
		print("REC   斧头之后树苗还在：%s" % [Map.obstacle_at(sap, farm.cleared) == "sapling"])
		await _wait(20)
	_mark("⑬ 开局斧头砍大树桩、大倒木：弹回、人抖、闷响、头顶冒斧头加向上箭头")
	for kind in ["big_stump", "log"]:
		var hard := _first([kind], base)
		if hard.x < 0: continue
		_goto(Map.tile_center(hard) + Vector2(-16, 0), Vector2.RIGHT)
		await _hold("axe")
		await _wait(15)
		for i in 2:
			await _swing()
			await _wait(15)
		print("REC   斧头砍%s：还在=%s 提示=%s" % [kind, Map.obstacle_at(hard, farm.cleared) == kind, farm.message])
		await _wait(20)
	_mark("⑪ 种一颗橡子，第二天冒出的小苗用镰刀割掉")
	var spot := Vector2i(-1, -1)
	for y in range(base.y - 4, base.y + 6):
		for x in range(base.x - 6, base.x + 6):
			var t := Vector2i(x, y)
			if spot.x < 0 and Map.cultivable(t, farm.cleared) and not farm.plots.has(Map.plot_id(t)): spot = t
	if spot.x >= 0:
		_goto(Map.tile_center(spot) + Vector2(-16, 0), Vector2.RIGHT)
		var planted = farm.session.command("wild_plant", {"tree_key": "farm|" + Map.plot_id(spot), "item_id": oak_seed})
		print("REC   种橡子：", planted.get("ok", false), " ", planted.get("error", ""))
		for d in 2:
			farm.session.advance_time(1440.0, false)
		farm._sync_view(true)
		_goto(Map.tile_center(spot) + Vector2(-16, 0), Vector2.RIGHT)
		await _wait(20)
		var key: String = "farm|" + Map.plot_id(spot)
		print("REC   现在是：", farm.state.get("wild", {}).get(key, {}).get("stage", ""))
		await _hold("tool_05_1")
		await _wait(10)
		await _swing()
		print("REC   镰刀之后：", farm.state.get("wild", {}).get(key, {}).get("stage", "empty"))
		await _wait(20)
	_mark("⑫ 樱花树、落叶树近景")
	for want in [["spring", ["wildtree_sakura", "img_272x288_4e475173"]], ["autumn", ["wildtree_maple", "wildtree_ginkgo", "wildtree_sawtooth_oak"]]]:
		farm.state["season"] = want[0]
		var found := false
		for id in ["sakurazaka", "shop_street", "cicada_forest", "hinata_slope", "furinkoji"]:
			if found: break
			_area(id, Vector2(200, 200))
			await _wait(5)
			var amb = farm.tile_maps[id].get_node_or_null("动静")
			if amb == null: continue
			for tr in amb._trees:
				if str(tr[2]) in want[1]:
					amb._trees_season = ""
					_goto(Vector2(float(tr[0].get_center().x) + 30.0, float(tr[1]) + 20.0), Vector2.LEFT)
					farm._update_camera()
					print("REC   %s 在 %s 拍 %s" % [want[0], id, tr[2]])
					await _wait(150)
					found = true
					break
	farm.queue_free()
	await _wait(2)
	quit(0)
