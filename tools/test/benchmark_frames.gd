extends SceneTree
## 帧基准（2026-11-12，找 bug 会话）：开真实的农场界面，在几张图上用真实按键走一圈，逐帧记耗时。
## 用户报“现在游戏玩着很卡”后写的；要开窗口（无头模式没有渲染，量不到绘制）。用法：
##   Godot_console --path . --position -6000,-6000 --script res://tools/test/benchmark_frames.gd -- [out=<json>] [frames=<每图帧数>] [only=<图名>] [night]
## 每张图记：平均帧间隔、一帧里“脚本处理（process_frame 到 frame_pre_draw）”和“绘制提交（到 frame_post_draw）”各多久、一帧里干活时间的第 95 百分位和最大、低于 30 帧的比例、每帧绘制次数、节点数。
## 机器上同时跑着别的东西时数字会偏差，看同机同时间对比；脚本处理时间和绘制次数不受机器忙闲影响多少。
const Map := preload("res://runtime/clear_farm_map.gd")
const MAPS := ["farm", "shop_street", "cloud_onsen", "room_grocery", "cicada_forest"]

var farm
var out_path := "res://.test_runs/benchmark_frames.json"
var frames := 240
var only := ""
var night := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_path = a.substr(4)
		elif a.begins_with("frames="): frames = int(a.substr(7))
		elif a.begins_with("only="): only = a.substr(5)
		elif a == "night": night = true
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = Vector2i(1280, 720)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://benchmark_frames/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	for i in 20: await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm.story_check = false
	if night:
		farm.session.advance_time(60.0 * 11)
		farm._sync_view()
	var report := {"engine": Engine.get_version_info().string, "night": night, "frames_per_map": frames, "maps": {}}
	for id in MAPS:
		if only != "" and id != only: continue
		report.maps[id] = await _walk_map(id)
	report["passed"] = true
	var f := FileAccess.open(ProjectSettings.globalize_path(out_path), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "\t")); f.close()
	for id in report.maps:
		var m: Dictionary = report.maps[id]
		print("BENCH %-13s 帧间隔%.1fms(%.0f帧) 脚本%.2fms+绘制提交%.2fms，一帧里干活 p95=%.1fms 最大=%.1fms 低于30帧=%.0f%% 绘制%d次 节点%d" % [id, m.avg_ms, 1000.0 / maxf(m.avg_ms, 0.001), m.script_ms, m.submit_ms, m.p95_ms, m.max_ms, m.below30 * 100.0, m.draw_calls, m.nodes])
	quit()


func _center(id: String) -> Vector2:
	var TileMaps := preload("res://runtime/tile_maps.gd")
	var World := preload("res://runtime/clear_world.gd")
	var spec = World.AREAS.get(id, {})
	var center := Vector2.ZERO
	if TileMaps.has(id):
		var f: Dictionary = TileMaps.facts(id)
		var size: Vector2i = f.size
		center = Vector2(size) * 8.0
		var best := 1e12; var at := center
		for y in size.y:
			for x in size.x:
				if f.blocked[y * size.x + x] != 0: continue
				var p := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
				var d := p.distance_to(center)
				if d < best: best = d; at = p
		return at
	return center


func _walk_map(id: String) -> Dictionary:
	farm._close_modal()
	var at := _center(id)
	if id == "farm": at = Map.SPAWN
	farm.session._area = id
	farm.session.player_position = at
	farm.player.position = at
	farm.overview = false
	farm._arrive({"ok": true})
	farm._update_camera()
	for i in 30: await process_frame  # 预热：着色器、纹理缓存
	var keys := [KEY_D, KEY_S, KEY_A, KEY_W]
	var samples: Array = []; var works: Array = []; var script_ms := 0.0; var submit_ms := 0.0; var draws := 0; var nodes := 0
	var last := Time.get_ticks_usec()
	for i in frames:
		var dir: int = (i / 40) % 4
		farm.held_keys.clear()
		farm.held_keys[keys[dir]] = true
		await process_frame
		var start := Time.get_ticks_usec()  # 这一帧脚本处理从这里开始
		await RenderingServer.frame_pre_draw
		var pre := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var post := Time.get_ticks_usec()
		samples.append((start - last) / 1000.0)
		works.append((post - start) / 1000.0)
		script_ms += (pre - start) / 1000.0
		submit_ms += (post - pre) / 1000.0
		last = start
		draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	farm.held_keys.clear()
	var sorted := works.duplicate(); sorted.sort()
	var total := 0.0; var slow := 0
	for v in samples:
		total += v
		if v > 33.4: slow += 1
	return {"avg_ms": total / samples.size(), "p95_ms": sorted[int(sorted.size() * 0.95)], "max_ms": sorted[-1],
		"below30": float(slow) / samples.size(), "script_ms": script_ms / samples.size(), "submit_ms": submit_ms / samples.size(),
		"draw_calls": draws / samples.size(), "nodes": nodes}
