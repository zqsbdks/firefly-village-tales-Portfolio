extends SceneTree
## 占位图换新图录像（2026-11-15，清查 docs/art/占位与程序画面清查_20261115.md，接入表 art_work/placeholder_art_20261115/README.md）：开新档，
## ① 野外砍两种野树到倒下，看各树种自己的树桩（原来全是借的樱桃树桩）② 农场开局的树砍倒留橡、枫、杉的树桩，倒木换新图
## ③ 锄头开四格、拿水壶朝下、左、右、上各浇一格，看水流序列帧 ④ 换到冬天，看杂物、大树桩、倒木的冬天版
## ⑤ 全屏钓鱼：池塘里鱼缠进水草，磨线毛刺、碎叶越来越多，最后断线、弹出断线图标；再看温泉、地下河自己的水草和海边漂的海藻。
## 段落写进 steps.srt（make_video.py 画字幕条）。
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_placeholder_art.gd -- out=<目录>
const World := preload("res://runtime/clear_world.gd")
const Loc := preload("res://runtime/localization.gd")
var farm
var args := {"out": "res://.test_runs/placeholder_art/"}
var frames := 0
var cues := []


class OptStub:
	var v := {}
	func get_value(k: String) -> Variant: return v.get(k, false)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		frames += 1
		await process_frame


func _cue(text: String, start: float) -> void:
	cues.append([start, frames / 30.0, text])


func _goto(area: String, pos: Vector2, facing: Vector2) -> void:
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.player.facing = facing
	farm._update_camera()


func _swing_once(gap := 0.4) -> void:
	farm.state["stamina"] = 300
	if farm.is_paused():
		farm.focused = true
		farm._close_modal()
	farm.swing(farm.target_tile())
	for i in 40:
		if farm.player.action == "" and not farm._hero_hit.is_valid(): break
		frames += 1
		await process_frame
	await _wait(gap)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_placeholder_art/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_placeholder_art/"))
	root.add_child(farm)
	await process_frame
	print("ART 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	farm.focused = true
	farm.session.advance_time(240.0, false)
	await _wait(0.3)
	await _wild_stumps()
	await _farm_stumps()
	await _watering()
	await _winter()
	await _fishing()
	_write_srt()
	quit()


## ① 野外：蝉时雨森林挑两种单独站着的树（48 单位内没有别的能砍的树）
func _wild_stumps() -> void:
	var done := 0
	var seen := {}
	var wood: Dictionary = World.wood("cicada_forest")
	for index in wood:
		if done >= 2: break
		var sp := str(wood[index])
		if seen.has(sp): continue
		var key := "cicada_forest|%d" % int(index)
		var at: Vector2 = farm.session.tree_place(key).position
		var crowded := false
		for other in wood:
			if other != index and farm.session.tree_place("cicada_forest|%d" % int(other)).position.distance_to(at) < 48.0: crowded = true; break
		if crowded or not farm._walkable(at + Vector2(-20, 0)): continue
		_goto("cicada_forest", at + Vector2(-20, 0), Vector2.RIGHT)
		farm.tool = 0
		if farm._wild_target() != key: continue
		seen[sp] = true
		await _wait(0.5)
		var s0 := frames / 30.0
		for i in 14:
			await _swing_once(0.3)
			if str(farm.state.get("wild", {}).get(key, {}).get("stage", "tree")) != "tree": break
		await _wait(2.2)
		_cue("砍%s：倒下后留下%s自己的树桩（新图，原来都借樱桃树桩）" % [Loc.t("world.tree_" + sp), Loc.t("world.tree_" + sp)], s0)
		print("ART 野树 ", key, " ", sp, " ", farm.state.get("wild", {}).get(key, {}))
		done += 1


## ② 农场开局的树：砍倒留这种树的树桩；顺带看倒木新图
func _farm_stumps() -> void:
	var tree := Vector2i(-1, -1)
	var log := Vector2i(-1, -1)
	for tile in farm.obstacle_props:
		var k := str(farm.Map.obstacle_at(tile, farm.cleared))
		if k in ["oak", "maple", "cedar"] and (tree.x < 0 or Vector2(tile).distance_to(Vector2(25, 20)) < Vector2(tree).distance_to(Vector2(25, 20))): tree = tile
		if k == "log" and (log.x < 0 or Vector2(tile).distance_to(Vector2(25, 20)) < Vector2(log).distance_to(Vector2(25, 20))): log = tile
	if tree.x >= 0:
		farm.tool = 0
		_goto(farm.World.FARM, farm.Map.tile_center(tree) + Vector2(-16, 0), Vector2.RIGHT)
		await _wait(0.5)
		var s0 := frames / 30.0
		for i in 22:
			await _swing_once(0.3)
			if farm.state.get("farm_stumps", {}).has(farm.Map.plot_id(tree)): break
		await _wait(2.2)
		_cue("农场开局的%s：倒下留下同种树的树桩" % str(farm.Map.obstacle_at(tree, farm.cleared)), s0)
	if log.x >= 0:
		_goto(farm.World.FARM, farm.Map.tile_center(log) + Vector2(-24, 6), Vector2.RIGHT)
		var s1 := frames / 30.0
		await _wait(2.0)
		_cue("农场开局的倒木：按格子换成橡、枫、杉的倒木新图", s1)


## ③ 浇水：找一格四周都能耕的地，锄头开四格，再朝四个方向各浇一下
func _watering() -> void:
	var dirs := [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]
	var spot := Vector2i(-1, -1)
	for y in range(14, 40):
		for x in range(14, 40):
			var t := Vector2i(x, y)
			if not farm.Map.cultivable(t, farm.cleared) or not farm._walkable(farm.Map.tile_center(t)): continue
			if dirs.all(func(d): return farm.Map.cultivable(t + d, farm.cleared) and not farm.plots.has(farm.Map.plot_id(t + d))):
				spot = t
				break
		if spot.x >= 0: break
	if spot.x < 0: return
	_goto(farm.World.FARM, farm.Map.tile_center(spot), Vector2.DOWN)
	farm.tool = 2
	for d in dirs:
		farm.player.facing = Vector2(d)
		await _swing_once(0.15)
	farm.tool = 3
	await _wait(0.4)
	var s0 := frames / 30.0
	for d in dirs:
		farm.player.facing = Vector2(d)
		await _swing_once(0.6)
	await _wait(0.4)
	_cue("浇水：朝下、左、右、上，水流换成画好的序列帧（原来是程序画的一串蓝点）", s0)


## ④ 冬天：画面换季看杂物冬天版（这一段不再同步会话，只换画面）
func _winter() -> void:
	farm.set_process(false)
	farm.state["season"] = "winter"
	for id in farm.tile_maps: farm.tile_maps[id].set_season("winter")
	farm._debris_look = ""
	farm._sync_debris()
	for prop in farm.obstacle_props.values():
		if not is_instance_valid(prop): continue
		if farm.FARM_TREE_ART.has(prop.kind): farm._apply_farm_tree_art(prop)
		elif prop.kind == "sapling": farm._apply_farm_sapling_art(prop)
		elif prop.has_meta("stump_species"): farm._apply_farm_stump_art(prop)
		else: farm._apply_farm_weed_art(prop)
	for prop in farm.farm_stump_props.values(): farm._apply_farm_stump_art(prop)
	# 找一块小石头、树枝或大树桩多的地方
	var best := Vector2i(25, 20)
	var best_n := -1
	for tile in farm.obstacle_props:
		if not str(farm.Map.obstacle_at(tile, farm.cleared)) in ["pebble", "twig", "big_stump", "log"]: continue
		var n := 0
		for other in farm.obstacle_props:
			if Vector2(other).distance_to(Vector2(tile)) < 6.0 and str(farm.Map.obstacle_at(other, farm.cleared)) in ["pebble", "twig", "big_stump", "log"]: n += 1
		if n > best_n: best_n = n; best = tile
	farm.player.position = farm.Map.tile_center(best) + Vector2(0, 24)
	farm._update_camera()
	var s0 := frames / 30.0
	await _wait(4.0)
	_cue("冬天：小石头、树枝、大树桩、倒木换上盖雪的冬天版（原来四季同一张）", s0)


## ⑤ 全屏钓鱼（画面单独摆出来，快照照引擎的样子手搭，同 test_clear_farm_outdoor_view 的钓鱼段）
func _fishing() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	root.add_child(layer)
	var fid := str(load("res://runtime/game_fishing.gd").ecology().ordered_ids[0])
	for scene in ["pond", "onsen", "cave", "sea"]:
		var c = load("res://ui/clear_farm/fishing_screen.gd").new()
		c.kind = "fish"
		c.fishing_scene = scene
		c.season = "winter" if scene == "pond" else "summer"
		c.size = Vector2(1280, 720)
		c.feel = load("res://ui/clear_farm/fishing_feel.gd").new(null, OptStub.new())
		layer.add_child(c)
		c.setup_fish(fid, true, "rush", "bamboo", "")
		var s0 := frames / 30.0
		var secs := 7.0 if scene == "pond" else 4.0
		var n := int(secs * 30.0)
		for i in n:
			var wear := clampf(float(i) / n * 1.05, 0.0, 1.0) if scene == "pond" else 0.35
			c.state = _fish_state({"snag": -1, "snag_wear": wear, "event": {"id": 1, "kind": "snag"}}, {"x": -0.8})
			frames += 1
			await process_frame
		if scene == "pond":
			_cue("钓鱼缠水草：磨线毛刺越来越多、池塘碎叶飘开（都换成画好的图），冬天水面漂碎冰", s0)
			var s1 := frames / 30.0
			c.state = _fish_state({"snag": -1, "snag_wear": 1.0}, {"x": -0.8, "swim_direction": -1})
			c.state.state = "TERMINAL"
			c.state.result = {"reason": "line_broken", "caught": false}
			print("ART 断线 ", c.start_break_show())
			await _wait(2.2)
			_cue("断线：线弹回、弹出断线图标 hint_line_broken（不写字）", s1)
		else:
			_cue({"onsen": "温泉：自己的一套矿物藻水草（原来借池塘的），漂几片夏叶", "cave": "地下河：暗青水苔（原来借湖的），不漂东西", "sea": "海边：水面漂海藻碎片"}[scene], s0)
		c.queue_free()
		await process_frame


func _fish_state(sg_over := {}, extra := {}) -> Dictionary:
	var sg := {"kind": "leap", "active": true, "omen": false, "action": "", "opening": false, "weeds": [true, false], "weed_edge": 0.78, "snag": 0,
		"snag_free": 0.0, "snag_wear": 0.0, "snags": 0, "left": 0.5, "event": {}}
	sg.merge(sg_over, true)
	var s := {"state": "FIGHT", "tension": 0.5, "depth": 0.5, "x": 0.0, "swim_direction": 1, "phase": "steady", "result": {}, "signature": sg,
		"precision": {"window_used": false, "window_open": false, "window_id": 2}}
	s.merge(extra, true)
	return s


func _write_srt() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("steps.srt")), FileAccess.WRITE)
	var stamp := func(t: float) -> String: return "%02d:%02d:%02d,%03d" % [int(t / 3600), int(t / 60) % 60, int(t) % 60, int(fmod(t, 1.0) * 1000)]
	for i in cues.size():
		f.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, stamp.call(cues[i][0]), stamp.call(cues[i][1]), cues[i][2]])
	f.close()
