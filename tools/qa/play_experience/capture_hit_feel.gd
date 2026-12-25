extends SceneTree
## 打击感录像（2026-11-15，用户：砍树、敲石头、割草没有打击感；ui/clear_farm/hit_feel.gd）：开新档，
## ① 野外砍几种不同的树到倒下（再砍一下树桩）② 农场用镐子敲几块小石头到碎 ③ 农场用镐子敲开局的树桩 ④ 拿镰刀割一片草。
## 每一下打印顿帧、震屏、声音层，段落写进 steps.srt（make_video.py 画字幕条）。
## 2026-11-15 返工：也能放到打击感以前的版本（fba9b83b3）里跑同一套动作录原版对比——没有 hit_feel 时按状态变没变判断打中没有。
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_hit_feel.gd -- out=res://.test_runs/hit_feel/
const World := preload("res://runtime/clear_world.gd")
const Loc := preload("res://runtime/localization.gd")
const ImpactFx := preload("res://ui/components/impact_fx.gd")
var farm
var args := {"out": "res://.test_runs/hit_feel/", "trees": "3"}
var frames := 0
var cues := []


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


func _cue(text: String, sec: float) -> void:
	cues.append([frames / 30.0, frames / 30.0 + sec, text])


func _goto(area: String, pos: Vector2, facing: Vector2) -> void:
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.player.facing = facing
	farm._update_camera()


func _log_hit(label: String) -> void:
	if not "hit_feel" in farm: return
	var f = farm.hit_feel
	if f == null or f.last.is_empty(): return
	print("HIT %s 帧%d 类=%s 最后=%s 顿=%.3f 震=%.2f 声=%s" % [label, frames, f.last.get("target", ""), f.last.get("final", false), float(f.last.get("hitstop", 0.0)), float(f.last.get("shake", 0.0)), f.last.get("sound", "")])


## 挥一下，等动作播完再停 gap 秒；返回打没打中东西。
func _swing_once(gap := 0.45) -> bool:
	farm.state["stamina"] = 300
	if farm.is_paused():  # 窗口在屏幕外没焦点、或有弹窗挡着都算暂停（原版录像里一下都没挥），当成有焦点、关掉弹窗再挥
		print("HIT 暂停中 焦点=%s 弹窗=%s" % [farm.focused, is_instance_valid(farm.modal)])
		farm.focused = true
		farm._close_modal()
	var feel: bool = "hit_feel" in farm
	if feel and farm.hit_feel != null: farm.hit_feel.last = {}
	var before = [farm.state.get("wild", {}).duplicate(true), farm.cleared.duplicate(), farm.state.get("farm_stumps", {}).duplicate()]
	farm.swing(farm.target_tile())
	for i in 40:
		if farm.player.action == "" and not farm._hero_hit.is_valid(): break
		frames += 1
		await process_frame
	var hit: bool = (farm.hit_feel != null and not farm.hit_feel.last.is_empty()) if feel else 		before != [farm.state.get("wild", {}), farm.cleared, farm.state.get("farm_stumps", {})]
	if hit: _log_hit("挥")
	await _wait(gap)
	return hit


func _wild_trees() -> Array:
	# 各图里长成的大树：[图, 序号, 树种]，左边一格半能站人；每个树种留一棵
	var seen := {}
	var out := []
	var areas: Array = [str(args.get("wood", "cicada_forest"))]
	for a in World.AREAS: if not a in areas: areas.append(a)
	for area in areas:
		var wood: Dictionary = World.wood(area)
		if wood.is_empty(): continue
		for index in wood:
			var sp := str(wood[index])
			if seen.has(sp): continue
			var key := "%s|%d" % [area, index]
			if str(farm.state.get("wild", {}).get(key, {}).get("stage", "tree")) != "tree": continue
			# 只挑单独一棵的（48 单位内没有别的能砍的树），成片林子里的树冠会盖住人
			var at: Vector2 = farm.session.tree_place(key).position
			var crowded := false
			for other in wood:
				if other != index and farm.session.tree_place("%s|%d" % [area, other]).position.distance_to(at) < 48.0: crowded = true; break
			if crowded: continue
			seen[sp] = true
			out.append([area, int(index), sp])
		if out.size() >= 10: break
	return out


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_hit_feel/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_hit_feel/"))
	root.add_child(farm)
	await process_frame
	print("HIT 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	farm.session.advance_time(240.0, false)  # 到 10 点
	await _wait(0.3)
	# ① 野外砍几种树到倒下
	var done_trees := 0
	for t in _wild_trees():
		if done_trees >= int(args.trees): break
		var area: String = t[0]
		var key := "%s|%d" % [area, t[1]]
		_goto(area, Vector2(200, 200), Vector2.RIGHT)
		await _wait(0.1)
		var sp = farm._wild_sprites_of(area).get(t[1])
		if sp == null or not sp.visible: continue
		var at: Vector2 = farm.session.tree_place(key).position
		if not farm._walkable(at + Vector2(-20, 0)): continue
		_goto(area, at + Vector2(-20, 0), Vector2.RIGHT)
		farm.tool = 0
		if farm._wild_target() != key: continue  # 斧头够到的最近一棵不是它
		await _wait(0.6)
		_cue("砍%s：每下顿一下、晃、木屑落叶；最后一下树倒、落地一震" % Loc.t("world.tree_" + str(t[2])), 0.1)
		var start_cue := cues.size() - 1
		for i in 14:
			await _swing_once(0.35)
			if str(farm.state.get("wild", {}).get(key, {}).get("stage", "tree")) != "tree": break
		await _wait(1.6)
		_log_hit("落地")
		await _swing_once(0.4)  # 砍一下树桩
		cues[start_cue][1] = frames / 30.0
		done_trees += 1
		print("HIT 砍树 ", key, " ", t[2], " 现在 ", farm.state.get("wild", {}).get(key, {}))
	# ② 农场敲小石头到碎（一下一块）
	farm.tool = 1
	var pebbles := []
	for tile in farm.obstacle_props:
		if str(farm.Map.obstacle_at(tile, farm.cleared)) == "pebble": pebbles.append(tile)
	pebbles.sort_custom(func(a, b): return Vector2(a).distance_to(Vector2(25, 20)) < Vector2(b).distance_to(Vector2(25, 20)))
	var s0 := frames / 30.0
	for tile in pebbles.slice(0, 4):
		_goto(farm.World.FARM, farm.Map.tile_center(tile) + Vector2(-16, 0), Vector2.RIGHT)
		await _wait(0.5)
		await _swing_once(0.6)
	cues.append([s0, frames / 30.0, "敲石头：清脆一声、石屑火星，碎开裂成几块"])
	# ③ 开局的树：斧头砍到倒下，再砍树桩到没
	var stump := Vector2i(-1, -1)
	for tile in farm.obstacle_props:
		if str(farm.Map.obstacle_at(tile, farm.cleared)) in ["oak", "maple", "cedar"]:
			if stump.x < 0 or Vector2(tile).distance_to(Vector2(25, 20)) < Vector2(stump).distance_to(Vector2(25, 20)): stump = tile
	if stump.x >= 0:
		farm.tool = 0
		_goto(farm.World.FARM, farm.Map.tile_center(stump) + Vector2(-16, 0), Vector2.RIGHT)
		await _wait(0.5)
		s0 = frames / 30.0
		for i in 22:
			await _swing_once(0.3)
			if farm.cleared.has(farm.Map.plot_id(stump)): break
		await _wait(0.8)
		cues.append([s0, frames / 30.0, "农场开局的树：砍倒、再把树桩砍掉"])
	# ④ 镰刀割一片草：找杂草、高草最多的一块，从左往右边走边割
	var best := Vector2i(-1, -1)
	var best_n := 0
	var grassy := {}
	for tile in farm.obstacle_props:
		if str(farm.Map.obstacle_at(tile, farm.cleared)) in ["weeds", "tallgrass"]: grassy[tile] = true
	for tile in grassy:
		var n := 0
		for dx in 4:
			for dy in range(-1, 2):
				if grassy.has(tile + Vector2i(dx, dy)): n += 1
		if n > best_n: best_n = n; best = tile
	if best.x >= 0:
		farm._hold_item("tool_05_1")
		farm._sync_held(true)
		s0 = frames / 30.0
		for step in 5:
			_goto(farm.World.FARM, farm.Map.tile_center(best + Vector2i(step - 1, 0)) + Vector2(-2, 0), Vector2.RIGHT)
			await _wait(0.25)
			await _swing_once(0.35)
		await _wait(0.8)
		cues.append([s0, frames / 30.0, "镰刀割草：唰的一声、草屑，草被割开倒下，高草留草茬"])
		print("HIT 割草 一片 %d 丛" % best_n)
	_write_srt()
	quit()


func _write_srt() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("steps.srt")), FileAccess.WRITE)
	var stamp := func(t: float) -> String: return "%02d:%02d:%02d,%03d" % [int(t / 3600), int(t / 60) % 60, int(t) % 60, int(fmod(t, 1.0) * 1000)]
	for i in cues.size():
		f.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, stamp.call(cues[i][0]), stamp.call(cues[i][1]), cues[i][2]])
	f.close()
