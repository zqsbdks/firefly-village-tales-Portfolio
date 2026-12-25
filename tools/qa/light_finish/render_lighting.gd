extends SceneTree
## 图形验收。用 --position -6000,-6000 启动游戏窗口，参数 -- bench out=<文件> 或 -- shots out=<目录>。
## 计时口径同 tools/test/benchmark_frames.gd，另记完整帧间隔和画面内点光源。

const Map := preload("res://runtime/clear_farm_map.gd")
const FixedSession := preload("res://tests/support/deterministic_session.gd")
const SEASONS := ["spring", "summer", "autumn", "winter"]
const SCENARIOS := [
	["village_plaza", "shop_street", Vector2(720, 688), 1, 1240],
	["shop_street", "shop_street", Vector2(992, 555), 1, 1250],
	["festival_plaza", "shop_street", Vector2(720, 688), 80, 1120],
	["festival_bamboo", "bamboo_grove", Vector2(480, 672), 80, 1220],
	["farm_fire", "farm", Map.SPAWN, 81, 1240],
]

var farm


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): push_error("光照图形验收超时"); quit(1))
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("光照图形验收需要渲染窗口")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var out := ""
	for arg in args:
		if arg.begins_with("out="): out = arg.trim_prefix("out=")
	if out.is_empty():
		push_error("使用 out= 指定输出文件或截图目录")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = Vector2i(1280, 720)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.session = FixedSession.new()
	farm.session.fixture_seed = "light_finish_20261119"
	farm.save_root = "res://.test_runs/light_finish/save/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	await process_frame
	if not farm.start_new_game(farm.save_root.path_join("render_%d.json" % OS.get_process_id())).get("ok", false):
		push_error("光照验收无法开档")
		quit(1)
		return
	farm._close_modal()
	farm.story_check = false
	farm.focused = true
	print("LIGHT_READY new game")
	# 空闲预备和首次地图解码不计入稳态帧。
	for i in 1200:
		if farm._ui_warm_done: break
		await process_frame
	if not farm._ui_warm_done:
		push_error("光照验收开档预备未完成")
		quit(1)
		return
	if "shots" in args:
		await _capture(out)
	else:
		var report := {"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(),
			"adapter": RenderingServer.get_video_adapter_name(), "viewport": [root.size.x, root.size.y], "frames_per_case": 300, "cases": {}}
		for row in SCENARIOS:
			if not _arrive(row[1], row[2], row[3], row[4]):
				quit(1)
				return
			report.cases[row[0]] = await _measure(row)
			print("LIGHT_BENCH ", row[0], " ", JSON.stringify(report.cases[row[0]]))
		var file := FileAccess.open(out, FileAccess.WRITE)
		if file == null:
			push_error("无法写入帧耗时数据")
			quit(1)
			return
		file.store_string(JSON.stringify(report, "\t") + "\n")
	quit()


func _arrive(area: String, at: Vector2, day: int, minute: int) -> bool:
	# 使用固定种子的临时会话推进世界时钟，节日和村民均按正式规则投影。
	var s = farm.session
	var current: Array = s.clock_day_minute()
	while int(current[0]) < day:
		var advanced: Dictionary = s.advance_time(1200.0, false)
		if not advanced.get("ok", false):
			push_error("光照验收无法跨天 " + str(advanced))
			return false
		current = s.clock_day_minute()
	if int(current[1]) < minute:
		var advanced: Dictionary = s.advance_time(float(minute - int(current[1])), false)
		if not advanced.get("ok", false):
			push_error("光照验收无法推进时钟 " + str(advanced))
			return false
	s._area = area
	s.player_position = at
	farm.overview = false
	farm._sync_view()
	farm._arrive({"ok": true})
	farm._update_festival_marks()
	farm.story_check = false
	farm._update_camera()
	if int(farm.state.get("day", 0)) != day or int(farm.state.get("minute", 0)) != minute:
		push_error("光照验收时钟未到预定时刻 %s" % str(s.clock_day_minute()))
		return false
	if day == 80 and (not s.festival_status().get("open", false) or farm.festival_marks.is_empty()):
		push_error("节日夜场没有加载正式布置")
		return false
	return true


func _measure(row: Array) -> Dictionary:
	if row[0] == "farm_fire":
		var lanterns := []
		var switches := {}
		var tile := Vector2i((farm.player.position / Map.TILE).floor())
		for i in 12:
			var id := Map.plot_id(tile + Vector2i(i % 4 * 2 - 3, i / 4 * 2 + 1))
			lanterns.append({"plot_id": id, "device": "equip_04_1" if i % 2 else "equip_04_2",
				"busy": false, "ready": false, "quantity": 0, "output": ""})
			switches["m:" + id] = 1
		farm.state["machines"] = lanterns
		farm.state["furniture_on"] = switches
		farm._sync_machines()
		farm._farm_glows_dirty = true
	for i in 60: await process_frame
	var all_times := []
	var script_times := []
	var draw_times := []
	var work_times := []
	var calls := 0
	var lights := 0
	var near := 0
	for i in 300:
		var previous := Time.get_ticks_usec()
		await process_frame
		var start := Time.get_ticks_usec()
		# 相同的 80 单位镜头路线，逐帧采样，避免帧率差改变两次测量的走位。
		var at: Vector2 = row[2] + Vector2(sin(float(i) * TAU / 300.0) * 40.0, 0)
		farm.player.position = at
		farm.session.player_position = at
		farm._update_camera()
		await RenderingServer.frame_pre_draw
		var pre := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var post := Time.get_ticks_usec()
		script_times.append((pre - start) / 1000.0)
		draw_times.append((post - pre) / 1000.0)
		work_times.append((post - start) / 1000.0)
		all_times.append((post - previous) / 1000.0)
		calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		# 计数在绘制计时结束后进行，避免算进被测帧。
		if i % 30 == 0:
			var counts := _lights()
			lights = maxi(lights, counts.x)
			near = maxi(near, counts.y)
	return {"script": _stats(script_times), "submit": _stats(draw_times), "work": _stats(work_times),
		"frame": _stats(all_times), "draw_calls_mean": calls / 300.0, "active_lights_max": lights,
		"screen_lights_max": near, "festival_marks": farm.festival_marks.size(), "weather": farm.state.weather,
		"fire_glows": farm._farm_glows.filter(func(g): return g.fire).size()}


func _lights() -> Vector2i:
	var view: Rect2 = farm.get_global_transform_with_canvas().affine_inverse() * farm.get_viewport_rect()
	var count := Vector2i.ZERO
	for light: PointLight2D in farm.find_children("*", "PointLight2D", true, false):
		if not light.enabled or not light.is_visible_in_tree() or light.energy <= 0.0 or light.texture == null: continue
		count.x += 1
		var half := light.texture.get_size() * light.texture_scale * light.global_scale.abs() * 0.5
		if Rect2(light.global_position - half, half * 2.0).intersects(view): count.y += 1
	return count


func _stats(samples: Array) -> Dictionary:
	samples.sort()
	var sum := 0.0
	for value: float in samples: sum += value
	return {"mean_ms": sum / samples.size(), "p95_ms": samples[ceili(samples.size() * 0.95) - 1],
		"max_ms": samples[-1], "over_16_7": samples.filter(func(ms): return ms > 16.7).size(),
		"over_33_3": samples.filter(func(ms): return ms > 33.3).size()}


func _capture(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for layer in farm.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	var weather_layer := CanvasLayer.new()
	weather_layer.layer = farm.canvas.layer
	farm.add_child(weather_layer)
	farm.weather_fx.reparent(weather_layer)
	farm.view_zoom = 1.15
	for i in SEASONS.size():
		var day := 15 + 28 * i
		for shot in [["dusk", [1120, 1120, 1060, 960][i]], ["late", 1460]]:
			if not _arrive("shop_street", Vector2(880, 545), day, shot[1]):
				quit(1)
				return
			# 复用运行时的天气呈现：夏雨、冬雪，其余晴。时钟与村民仍从会话投影。
			farm.state.weather = ["sun", "rain", "sun", "snow"][i]
			farm.tint.color = farm._area_tint(shot[1])
			await create_timer(2.4).timeout # 完整等过窗灯的两秒淡入／淡出。
			await RenderingServer.frame_post_draw
			var path := out.path_join("%s_%s.png" % [SEASONS[i], shot[0]])
			if root.get_texture().get_image().save_png(path) != OK:
				push_error("无法保存 " + path)
				quit(1)
				return
			print("LIGHT_SHOT ", ProjectSettings.globalize_path(path))
