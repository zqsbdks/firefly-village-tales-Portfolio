extends SceneTree
## 地上的东西总表（2026-11-14）落实后的自查截图：开局农场（高草、小石头、树枝、大树桩……）、开局的树砍倒留树桩、
## 海边（漂流木、三种贝壳）、找虫点（灌木丛、翻石块）。新图（flip_slab 等）没到时是兜底的图。
## 用法：Godot_console --path . --script res://tools/qa/play_experience/capture_world_objects.gd -- out=res://.test_runs/world_objects_shots/

var farm
var out := "res://.test_runs/world_objects_shots/"
var n := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	call_deferred("_start")


func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		await process_frame


func shot(name: String) -> void:
	n += 1
	var path := ProjectSettings.globalize_path(out.path_join("%02d_%s.png" % [n, name]))
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)


func _go(area: String, pos: Vector2) -> void:
	farm.session._area = area
	farm._apply_area()
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm._sync_view()
	farm._update_camera()


func _nearest(kinds: Array, from: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	for tile in farm.obstacle_props:
		if str(farm.Map.obstacle_at(tile, farm.cleared)) in kinds and (best.x < 0 or Vector2(tile).distance_to(Vector2(from)) < Vector2(best).distance_to(Vector2(from))): best = tile
	return best


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_world_objects/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_world_objects/"))
	root.add_child(farm)
	await process_frame
	print("SHOT 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.session.advance_time(240.0, false)
	farm.view_zoom = farm.MAX_ZOOM
	await _wait(0.5)
	var spawn_tile: Vector2i = Vector2i((farm.Map.SPAWN / 16.0).floor())
	# ① 开局农场：离家最近的一片杂物
	var near := _nearest(["big_stump"], spawn_tile + Vector2i(0, 16))
	_go("farm", farm.Map.tile_center(near) + Vector2(0, 24))
	await _wait(0.8)
	shot("开局农场")
	# ② 开局的橡树砍倒留树桩
	var tree := _nearest(["oak", "maple", "cedar"], spawn_tile + Vector2i(0, 16))
	if tree.x >= 0:
		var plot: String = farm.Map.plot_id(tree)
		_go("farm", farm.Map.tile_center(tree) + Vector2(-16, 0))
		await _wait(0.4)
		for i in 10:
			farm.session.command("clear_obstacle", {"plot_id": plot, "tool_id": "axe"})
			if farm.session._snapshot().get("farm_stumps", {}).has(plot): break
		farm._sync_view()
		await _wait(0.8)
		print("SHOT 树桩 ", farm.state.get("farm_stumps", {}).has(plot), " 地上掉落 ", farm.state.get("ground_drops", []).size())
		shot("开局的树砍倒留树桩")
	# 睡几夜，让海边补满杂物
	for i in 5:
		farm.session._area = "farm"
		farm.session.set_player_position(farm.Map.SPAWN)
		farm.session.command("sleep", {})
	farm._sync_view()
	# ③ 海边
	var beach := ""
	var best := 0
	for key in farm.state.get("debris", {}):
		if not str(key).begins_with("shionone_beach|"): continue
		var kind := str(farm.state.debris[key].kind)
		var score := 3 if kind.begins_with("shell") else 2 if kind == "driftwood" else 1
		if score > best:
			best = score
			beach = str(key)
	if beach != "":
		var cell: Vector2i = farm.WildDebris.parse_key(beach).cell
		_go("shionone_beach", Vector2(cell) * 16.0 + Vector2(-34, 14))
		await _wait(0.8)
		var kinds := {}
		for key in farm.state.debris:
			if str(key).begins_with("shionone_beach|"): kinds[str(farm.state.debris[key].kind)] = int(kinds.get(str(farm.state.debris[key].kind), 0)) + 1
		print("SHOT 海边杂物 ", kinds)
		shot("海边")
	# ④ 找虫点：灌木丛、翻石块
	for pair in [["bush", "找虫灌木丛"], ["stone", "找虫翻石块"]]:
		var table: Dictionary = farm.Map.BUSH_SPOTS if pair[0] == "bush" else farm.Map.STONE_SPOTS
		for id in table:
			var ok: bool = (farm._bush_point(id) if pair[0] == "bush" else farm._stone_point(id)).get("available", false)
			var where: String = farm.Map.bush_area(id) if pair[0] == "bush" else farm.Map.stone_area(id)
			if not ok or not farm.area_roots.has(where): continue
			var at: Vector2 = farm.Map.bush_spot(id) if pair[0] == "bush" else farm.Map.stone_spot(id)
			_go(where, at + Vector2(-36, 12))
			await _wait(0.8)
			print("SHOT ", pair[1], " ", id, " ", where)
			shot(pair[1])
			break
	quit()
