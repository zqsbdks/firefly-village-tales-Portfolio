extends SceneTree
## 地图上会动的东西的检查截图、录像（2026-11-13，玩家体验会话）：开新档，把人放到某张图的某一格，改好时间、天气，停一会儿按间隔截图。
## 用法：Godot_console --path . --resolution 1920x1080 --position -6000,-6000 --script res://tools/qa/play_experience/capture_ambience.gd --
##   out=res://.test_runs/ambience/<目录> map=shop_street cell=38,20 minute=420 weather=sun secs=10 shots=3 [find=动画_smoke] [name=前缀]
## crops=x,y：农场从这格起摆 6×3 格作物（只是画面，不进存档），看作物摇。
## ambience=off：去掉地图动静节点（对比帧率用）。
## walk=dx,dy：录像时人慢慢走（每秒多少格），看草让人、麻雀飞走。
## find=节点名或图名：不给 cell 时找这张图里第一个叫这个名字的节点，人站到它脚下往下两格（站在它前面，镜头对着它）。
## 录像：再加 --write-movie <输出.avi> --fixed-fps 30，ffmpeg 转 MP4。原片放 .test_runs/，不进仓库。

var farm
var args := {"out": "res://.test_runs/ambience/", "map": "shop_street", "cell": "", "minute": "420", "weather": "sun", "secs": "6", "shots": "2", "find": "", "name": "shot", "season": "", "walk": "", "ambience": "on", "crops": ""}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		_hold()
		await process_frame


## 每帧把天气、季节拉回指定的（会话每帧会重写画面用的状态）。
func _hold() -> void:
	if farm == null or not farm.started: return
	farm.state["weather"] = str(args.weather)
	if args.season != "": farm.state["season"] = str(args.season)
	if args.crops != "" and farm.plots.size() < 18:
		var c: PackedStringArray = str(args.crops).split(",")
		for dy in 3:
			for dx in 6:
				var tile := Vector2i(int(c[0]) + dx, int(c[1]) + dy)
				farm.plots[farm.Map.plot_id(tile)] = {"cultivated": true, "crop": ["turnip", "corn", "tomato"][dy], "stage": "harvestable", "watering_coverage": {"covered_today": true}}
		farm._index_crops()
		farm._crops_dirty = true


func _find(n: Node, name: String) -> Node2D:
	if n is Node2D and (n.name == name or (n is Sprite2D and n.texture != null and str(n.texture.resource_path).get_file().get_basename() == name)): return n
	for c in n.get_children():
		var f := _find(c, name)
		if f != null: return f
	return null


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_ambience/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_ambience/"))
	root.add_child(farm)
	await process_frame
	print("AMB 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	if farm.has_method("_skip_opening"): farm._skip_opening()
	await _wait(0.5)
	var map: String = args.map
	var pos := Vector2.ZERO
	if args.cell != "":
		var c: PackedStringArray = str(args.cell).split(",")
		pos = (Vector2(float(c[0]), float(c[1])) + Vector2(0.5, 0.9)) * 16.0
	# 2026-11-13 起开场改版：先把开场剧情记成看过、在家醒来，再推进时间（不然时间会被拨回第一天早上）
	if farm.has_method("_finish_opening_story"): farm._finish_opening_story()
	if farm.has_method("_wake_at_home"): farm._wake_at_home()
	var now := int(farm.session.view().minute)
	if int(args.minute) > now: print("AMB 推进时间 ", farm.session.advance_time(float(int(args.minute) - now), false).get("ok", false), " 从 ", now)
	farm._sync_view()
	farm.state["weather"] = str(args.weather)
	if args.season != "": farm.state["season"] = str(args.season)
	farm.session._area = map
	farm._apply_area()
	if args.find != "":
		var n := _find(farm.tile_maps[map], str(args.find))
		if n != null and args.cell == "":
			pos = farm.tile_maps[map].get_node("摆设").to_local(n.global_position) + Vector2(0, 30)
		print("AMB 找到 ", args.find, " ", n != null, " ", pos)
	if args.ambience == "off":
		for id in farm.tile_maps:
			var a = farm.tile_maps[id].get_node_or_null("动静")
			if a != null: a.free()
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm._update_camera()
	var secs := float(args.secs)
	var shots := int(args.shots)
	if args.walk != "":
		var w: PackedStringArray = str(args.walk).split(",")
		var step := Vector2(float(w[0]), float(w[1])) * 16.0 / 30.0
		var walker := func() -> void:
			farm.player.position += step
			farm.session.set_player_position(farm.player.position)
			farm._update_camera()
		process_frame.connect(walker)
	for k in shots:
		await _wait(secs / shots)
		var file: String = ProjectSettings.globalize_path(str(args.out).path_join("%s_%d.png" % [args.name, k + 1]))
		root.get_texture().get_image().save_png(file)
		print("AMB 截图 ", file, " 帧率 ", Engine.get_frames_per_second())
		print("AMB 昼夜色 ", farm.tint.color if farm.tint != null else "无", " 分钟 ", farm.state.get("minute"))
		var amb = farm.tile_maps[map].get_node_or_null("动静")
		if amb != null and is_instance_valid(amb):
			print("AMB 动静 涟漪 %d 麻雀 %d 飞的 %d 萤火 %d 花瓣 %d 会掉叶的树 %d 季节 %s 天气 %s" % [amb._ripples.size(), amb._sparrows.size(), amb._flyers.size(), amb._fireflies.size(), amb._petals.size(), amb._trees.size(), amb.Env.season, amb.Env.weather])
			var kinds := [0, 0, 0, 0, 0, 0]
			for v in amb._grid: kinds[v] += 1
			print("AMB 格子 无 %d 草 %d 地 %d 河 %d 塘 %d 海 %d" % kinds, " 挡路 ", Array(amb._walk).count(1), "/", amb._walk.size(), " 镜头 ", amb._view())
			var v: Rect2 = amb._view()
			var ok := 0
			var tot := 0
			for y in range(int(v.position.y / 16), int(v.end.y / 16)):
				for x in range(int(v.position.x / 16), int(v.end.x / 16)):
					var q := Vector2(x * 16 + 8, y * 16 + 8)
					tot += 1
					if amb._cell(q) in [1, 2] and amb._free(q): ok += 1
			print("AMB 镜头里能落麻雀的格 ", ok, "/", tot, " 冷却 ", amb._cool)
	quit()
