extends SceneTree
## 砍、敲、走过田里的手感录像（2026-11-13，玩家体验会话）：开新档，① 野外砍一棵树到倒下、再砍两下树桩；
## ② 农场用镐子敲一块石头到碎；③ 农场摆一片作物（只是画面），人先走后跑穿过去。每段前后截图。
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_impact.gd -- out=res://.test_runs/impact/ [wood=cicada_forest] [season=spring]
## 只截图不录像就去掉 --write-movie。

const World := preload("res://runtime/clear_world.gd")
var farm
var args := {"out": "res://.test_runs/impact/", "wood": "cicada_forest", "season": ""}
var shot_i := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		if args.season != "" and farm != null and farm.started: farm.state["season"] = str(args.season)
		await process_frame


func shot(n: String) -> void:
	shot_i += 1
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(str(args.out).path_join("%02d_%s.png" % [shot_i, n])))
	print("IMP 截图 ", n)


func _goto(area: String, pos: Vector2, facing: Vector2) -> void:
	farm.session._area = area
	farm._apply_area()
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.player.facing = facing
	farm._update_camera()


func _swing(times: int, gap := 0.7) -> void:
	for i in times:
		farm.swing(farm.target_tile())
		await _wait(gap)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_impact/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_impact/"))
	root.add_child(farm)
	await process_frame
	print("IMP 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.session.advance_time(240.0, false)  # 到 10 点
	await _wait(0.3)
	# ① 砍树：这张图第一棵能砍的树，人站在它左边一格半、面朝右
	var area: String = args.wood
	var key := ""
	# 挑一棵长成的大树（图看得见、不是树桩），左边一格半能站人，离开场地方近的优先
	_goto(area, Vector2(200, 200), Vector2.RIGHT)
	await _wait(0.2)
	var sprites: Dictionary = farm._wild_sprites_of(area)
	var best_d := INF
	for index in World.wood(area):
		var k := "%s|%d" % [area, index]
		var sp = sprites.get(index)
		if sp == null or not sp.visible or str(farm.state.get("wild", {}).get(k, {}).get("stage", "tree")) != "tree": continue
		var at0: Vector2 = farm.session.tree_place(k).position
		if not farm._walkable(at0 + Vector2(-20, 0)) or not farm._walkable(at0 + Vector2(-36, 0)): continue
		var d := at0.distance_to(Vector2(800, 600))
		if d < best_d: best_d = d; key = k
	if key != "":
		var at: Vector2 = farm.session.tree_place(key).position
		_goto(area, at + Vector2(-20, 0), Vector2.RIGHT)
		farm.tool = 0
		await _wait(0.8)
		shot("砍树前")
		for i in 14:
			farm.swing(farm.target_tile())
			await _wait(0.7)
			var st := str(farm.state.get("wild", {}).get(key, {}).get("stage", "tree"))
			if st != "tree": break
		shot("树倒下")
		await _wait(1.6)
		shot("变成树桩")
		await _swing(2)
		print("IMP 砍树 ", key, " 现在 ", farm.state.get("wild", {}).get(key, {}))
	# ② 敲石头：农场离出生点最近的一块石头
	var best := Vector2i(-1, -1)
	for tile in farm.obstacle_props:
		if str(farm.Map.obstacle_at(tile, farm.cleared)) != "pebble": continue
		if best.x < 0 or Vector2(tile).distance_to(Vector2(25, 20)) < Vector2(best).distance_to(Vector2(25, 20)): best = tile
	if best.x >= 0:
		_goto(farm.World.FARM, farm.Map.tile_center(best) + Vector2(-16, 0), Vector2.RIGHT)
		farm.tool = 1
		await _wait(0.8)
		shot("敲石前")
		for i in 8:
			farm.swing(farm.target_tile())
			await _wait(0.7)
			if not farm.obstacle_props.has(best) or str(farm.Map.obstacle_at(best, farm.cleared)) != "pebble": break
		await _wait(0.2)
		shot("石头碎了")
		await _wait(1.0)
	# ③ 走过作物：摆一片作物，先走后跑穿过去
	farm.tool = -1
	var c0 := Vector2i(14, 47)
	_goto(farm.World.FARM, farm.Map.tile_center(Vector2i(11, 48)), Vector2.RIGHT)
	var walker := func() -> void:
		farm.plots.clear()
		for dy in 3:
			for dx in 6:
				farm.plots[farm.Map.plot_id(c0 + Vector2i(dx, dy))] = {"cultivated": true, "crop": ["turnip", "corn", "tomato"][dy], "stage": ["seed", "growing", "harvestable"][dx % 3], "watering_coverage": {"covered_today": true}}
		farm._index_crops()
		farm._crops_dirty = true
	process_frame.connect(walker)
	await _wait(0.6)
	# 先往右走 2.2 秒（每帧 2 像素），再往左跑 1.4 秒（每帧 3.6 像素）
	for leg in [[Vector2(2.0, 0), false, 2.2], [Vector2(-3.6, 0), true, 1.4]]:
		farm.player.running = leg[1]
		for f in int(30 * leg[2]):
			farm.player.position += leg[0]
			farm.player.moving = true
			farm.session.set_player_position(farm.player.position)
			farm._update_camera()
			await process_frame
		shot("走过作物" if not leg[1] else "跑过作物")
		await _wait(0.8)
	quit()
