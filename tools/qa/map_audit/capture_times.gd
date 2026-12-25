extends SceneTree
## 游戏里分季节、分时段截图（2026-11-15 全面检查·地图）：开新档，把人放到每张图的落脚点（户外图再加一个离地图中心最近、
## 走得到的格），春夏秋冬 × 白天 10:00、傍晚 18:30、夜里 22:00 各截一张，看缺图、遮挡、季节没换、夜里灯不亮、比例。
## 时间、季节只改界面拿到的那份状态（farm.state 的 minute、season）和地图的季节，不改存档；村民位置照当前时间，不跟着变。
## 用法（要出画面）：Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##   --script res://tools/qa/map_audit/capture_times.gd -- [map=<编号,编号>] [out=<目录>]（默认 .test_runs/qa_maps/times/，每张 640×360 JPG）
##   [times=<分钟,分钟>]（如 960,1080,1200，文件名里写成 16-00）[seasons=<季节,季节>]（2026-11-15 地图修复加，复查傍晚过渡、冬天）
## 拼图用 tools/qa/map_audit/sheet_times.py。

const TileMaps = preload("res://runtime/tile_maps.gd")
const MapEnv = preload("res://tools/art/map_format/map_env.gd")
const World = preload("res://runtime/clear_world.gd")
const SEASONS := ["spring", "summer", "autumn", "winter"]
const TIMES := [[600, "白天"], [1110, "傍晚"], [1320, "夜里"]]

var farm
var queue := []
var waiting := 0
var current: Dictionary = {}
var out_dir := "res://.test_runs/qa_maps/times/"
var only := ""
var times: Array = TIMES
var seasons: Array = SEASONS


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		if a.begins_with("map="): only = a.substr(4)
		if a.begins_with("times="): times = Array(a.substr(6).split(",")).map(func(m): return [int(m), "%02d-%02d" % [int(m) / 60, int(m) % 60]])
		if a.begins_with("seasons="): seasons = Array(a.substr(8).split(","))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://qa_maps_times/"
	root.add_child(farm)
	await process_frame
	print("TIMES 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	var spots := _spots()
	for m in spots:
		if only != "" and not m in only.split(","): continue
		for i in spots[m].size():
			for s in seasons:
				for t in times:
					queue.append({"map": m, "pos": spots[m][i], "tag": "%s_%d_%s_%s" % [m, i, s, t[1]], "season": s, "minute": t[0]})
	print("TIMES 共 ", queue.size(), " 张")
	process_frame.connect(_step)
	_next()


## 每张图的取景点：第一个落脚点；户外图再加离中心最近、和落脚点连通的能走格。
func _spots() -> Dictionary:
	var arr := {}
	for m in TileMaps.MAPS:
		if m == "interior_demo": continue
		for e in TileMaps.facts(m).exits:
			var t := World.tile_target(e)
			if t.is_empty() or not TileMaps.has(str(t.area)): continue
			if not arr.has(t.area): arr[t.area] = []
			arr[t.area].append(Vector2(t.position))
	for m in ["barn", "barn_big", "temple_haiden", "temple_honden", "temple_treasury"]:
		if not arr.has(m) and TileMaps.facts(m).points.has("进门"): arr[m] = [TileMaps.facts(m).points["进门"]]
	var out := {}
	for m in TileMaps.MAPS:
		if m == "interior_demo" or not arr.has(m): continue
		var first: Vector2 = arr[m][0]
		out[m] = [first]
		if World.AREAS.get(m, {}).get("interior", false): continue
		var f: Dictionary = TileMaps.facts(m)
		var size: Vector2i = f.size
		var mid := Vector2(size) * 8.0
		var best := Vector2.INF
		for y in size.y:
			for x in size.x:
				if f.blocked[y * size.x + x] != 0: continue
				var p := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
				if p.distance_to(mid) < best.distance_to(mid): best = p
		if best != Vector2.INF and best.distance_to(first) > 160.0: out[m].append(best)
	return out


func _next() -> void:
	if queue.is_empty():
		print("TIMES 完")
		quit()
		return
	current = queue.pop_front()
	var m: String = current.map
	# 每张都重新进一次图：窗光、灯火进图时直接到位（不然要 2 秒渐变）
	farm.state["minute"] = int(current.minute)
	farm.state["season"] = str(current.season)
	farm._update_weather_fx()
	# 地上的杂草、开局障碍物也按季节换图（2026-11-15 地图修复，地图-31；同游戏换季时 _sync_view_apply_a 那一段）
	for p in farm.obstacle_props.values():
		if is_instance_valid(p) and p.kind in ["weeds", "grass", "tallgrass"]: farm._apply_farm_weed_art(p)
	farm._sync_debris()
	farm.session._area = m
	farm.session.player_position = current.pos
	farm._arrive({"ok": true, "area": m, "position": current.pos})
	farm._close_modal()
	if farm.tile_maps.has(m): farm.tile_maps[m].set_season("spring" if World.AREAS.get(m, {}).get("seasonless", false) else str(current.season))  # 同游戏：洞里不换季
	# 界面每帧按会话时钟改回时间、换季，截图时停掉界面的帧处理，时间、季节、镜头由这里每帧设
	farm.set_process(false)
	waiting = 12


func _step() -> void:
	if waiting <= 0: return
	farm.state["minute"] = int(current.minute)
	farm.state["season"] = str(current.season)
	farm.state["weather"] = "sun"
	MapEnv.minute = int(current.minute)
	MapEnv.season = str(current.season)
	MapEnv.weather = "sun"
	MapEnv.player = farm.player.position
	farm._update_camera()
	# 换景时一次走完整个两秒窗光渐变，再留渲染帧给截图。
	var tm = farm.tile_maps.get(str(current.map))
	if waiting == 12:
		if not is_instance_valid(tm):
			_fail("找不到地图节点")
			return
		if tm.has_node("动静"): tm.get_node("动静").window_lights.update(2.0)
	if farm.tint != null: farm.tint.color = farm._area_tint(int(current.minute))
	farm.story_check = false
	if is_instance_valid(farm.story_view): farm.story_view.skip_all()
	farm._hide_tip()
	waiting -= 1
	if waiting == 1: farm._close_modal()
	if waiting == 0:
		if OS.get_environment("QA_DEBUG") != "": print("TINT ", farm.tint.color, " vis ", farm.tint.visible, " in ", farm.tint.is_inside_tree(), " n ", root.get_tree().get_nodes_in_group("day_tint").size())
		var img := root.get_texture().get_image()
		if img == null or img.is_empty():
			_fail("没有画面")
			return
		img.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		var err := img.save_jpg(ProjectSettings.globalize_path(out_dir.path_join(str(current.tag) + ".jpg")), 0.85)
		if err != OK:
			_fail(error_string(err))
			return
		_next()


func _fail(reason: String) -> void:
	waiting = 0
	push_error("TIMES %s（%s 分）：%s" % [current.tag, current.minute, reason])
	quit(1)
