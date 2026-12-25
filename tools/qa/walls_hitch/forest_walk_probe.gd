extends SceneTree
## 蝉时雨森林走一圈的逐帧耗时（2026-11-15，用户试玩：“从农场往上走到蝉时雨森林……有时候会卡一下”）。
## 要开窗口（无头没有渲染）：Godot_console --path . --position -6000,-6000 --script res://tools/qa/walls_hitch/forest_walk_probe.gd -- [out=<json>] [secs=<森林里走几秒>] [load]
## 开新档（加 load 则读 user://forest_walk_probe/ 里上次的档），从农场站到通往森林的出口南边、按住上键走进森林（真实换图），
## 然后在森林里按“上右下左”轮流按住方向键走（碰墙就换方向），时钟照常走。逐帧记：帧间隔、脚本（process_frame→frame_pre_draw）、
## 绘制提交（→frame_post_draw），以及这一帧在做什么（换图、刻度分帧第几步、会话空闲活、界面预读、村民刷新、声音……）。
## 只打出超过 16 毫秒的帧和汇总；完整逐帧数据写进 out。
const World := preload("res://runtime/clear_world.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")

var farm
var out_path := "res://.test_runs/forest_walk_probe.json"
var secs := 60.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_path = a.substr(4)
		elif a.begins_with("secs="): secs = float(a.substr(5))
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = Vector2i(1280, 720)
	for i in 3: await process_frame
	var t0 := Time.get_ticks_msec()
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://forest_walk_probe/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	for i in 5: await process_frame
	farm.set_process(false)   # 由 _record 每帧手动调、单独计时
	farm.start_new_game()
	farm._close_modal()
	farm.story_check = false
	print("PROBE 开档 %d ms" % (Time.get_ticks_msec() - t0))
	# 空闲预备做完（新档约 250 帧）再走，和真玩家开档后先看看四周一样；这段也记下来
	var frames: Array = []
	await _record(frames, "空闲", 300, func(_i): return 0)
	# 站到农场通往森林的出口南边一格
	var exit := {}
	for e in TileMaps.facts("farm").exits:
		if str(e.to) == "cicada_forest": exit = e
	var cell: Vector2i = exit.cells[0]
	var bottom := cell
	for c in exit.cells:
		if c.y > bottom.y: bottom = c
	var start := (Vector2(bottom) + Vector2(0.5, 0.0)) * 16.0 + Vector2(0, 16.0 * 3)
	farm.player.position = start
	farm.session.set_player_position(start)
	for i in 10: await process_frame
	await _record(frames, "走向出口", 600, func(_i): return KEY_W, func(): return farm.area == "cicada_forest")
	print("PROBE 进森林：%s" % farm.area)
	# 森林里绕圈：每 2.5 秒换一个方向
	var n := int(secs * 60.0)
	var keys := [KEY_W, KEY_D, KEY_S, KEY_A]
	var t_start := Time.get_ticks_msec()
	await _record(frames, "森林里走", n * 4, func(_i): return keys[int((Time.get_ticks_msec() - t_start) / 2500) % 4], func(): return Time.get_ticks_msec() - t_start > secs * 1000.0)
	farm.held_keys.clear()
	# 脚步声的两步单独量（森林里站着，各调 30 次）
	var audio = farm._audio()
	var worst := [0.0, 0.0]
	var total := [0.0, 0.0]
	for i in 30:
		var t1 := Time.get_ticks_usec()
		var surface: String = farm._step_surface()
		var t2 := Time.get_ticks_usec()
		if audio != null: audio.foot_step(surface, true)
		var t3 := Time.get_ticks_usec()
		worst = [maxf(worst[0], (t2 - t1) / 1000.0), maxf(worst[1], (t3 - t2) / 1000.0)]
		total = [total[0] + (t2 - t1) / 1000.0, total[1] + (t3 - t2) / 1000.0]
		await process_frame
	print("PROBE 脚步声：脚下地面 平均 %.2f 最慢 %.2f ms；放声音 平均 %.2f 最慢 %.2f ms" % [total[0] / 30, worst[0], total[1] / 30, worst[1]])
	var f := FileAccess.open(ProjectSettings.globalize_path(out_path), FileAccess.WRITE)
	f.store_string(JSON.stringify(frames, " "))
	f.close()
	_summary(frames)
	quit()


func _record(frames: Array, phase: String, max_frames: int, key_of: Callable, done := Callable()) -> void:
	var last := Time.get_ticks_usec()
	var area_was: String = farm.area
	for i in max_frames:
		farm.held_keys.clear()
		var k: int = key_of.call(i)
		if k != 0: farm.held_keys[k] = true
		if farm.is_processing(): farm.set_process(false)
		var stage_before: int = farm._tick_sync_stage
		var minute_before := int(farm.state.get("minute", -1))
		var ledger_before: int = farm.session.ledger.get_instance_id() if farm.session != null and farm.session.ledger != null else 0
		await process_frame
		var start := Time.get_ticks_usec()
		# 农场界面的 _process 由这里手动调（process_frame 信号在各节点 _process 之前发），单独计时；整帧脚本减去它是别的节点
		var dt := clampf((start - last) / 1000000.0, 0.0, 0.1)
		farm._process(dt)
		var farm_us := Time.get_ticks_usec() - start
		# 当前地图的“动静”（鸟、落叶……）和声音管理器的 _process 也接管过来单独计时
		var others := {}
		for key in ["动静", "声音"]:
			var n: Node = farm._audio() if key == "声音" else (farm.tile_maps[farm.area].get_node_or_null("动静") if farm.tile_maps.has(farm.area) else null)
			if n == null or not n.has_method("_process"): continue
			if n.is_processing(): n.set_process(false)
			var t1 := Time.get_ticks_usec()
			n._process(dt)
			others[key] = (Time.get_ticks_usec() - t1) / 1000.0
		await RenderingServer.frame_pre_draw
		var pre := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var post := Time.get_ticks_usec()
		var tags := []
		if farm.area != area_was: tags.append("换图→" + str(farm.area))
		if stage_before > 0: tags.append("刻度第%d步" % stage_before)
		if int(farm.state.get("minute", -1)) != minute_before: tags.append("分钟变")
		if farm.session != null and farm.session.ledger != null and farm.session.ledger.get_instance_id() != ledger_before: tags.append("账本换了")
		if farm.get("_slow_stage") != null and int(farm._slow_stage) > 0: tags.append("慢活第%d段" % int(farm._slow_stage))
		frames.append({"phase": phase, "i": i, "area": farm.area, "dt": (start - last) / 1000.0, "script": (pre - start) / 1000.0, "farm": farm_us / 1000.0, "others": others,
			"submit": (post - pre) / 1000.0, "draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), "tags": tags,
			"pos": [snappedf(farm.player.position.x, 0.1), snappedf(farm.player.position.y, 0.1)]})
		area_was = farm.area
		last = start
		if done.is_valid() and done.call(): break


func _summary(frames: Array) -> void:
	var by := {}
	for fr in frames:
		var p: String = fr.phase
		if not by.has(p): by[p] = {"n": 0, "sum": 0.0, "max": 0.0, "slow": 0}
		by[p].n += 1
		by[p].sum += fr.dt
		by[p].max = maxf(by[p].max, fr.dt)
		if fr.dt > 16.7: by[p].slow += 1
	for p in by:
		print("PROBE %s：%d 帧，平均 %.1f ms，最慢 %.1f ms，超过 16.7 ms 的 %d 帧" % [p, by[p].n, by[p].sum / by[p].n, by[p].max, by[p].slow])
	for i in frames.size():
		var fr: Dictionary = frames[i]
		if fr.dt > 16.7 and i > 0:
			# 帧间隔记在下一帧开头：慢的是上一帧在做的事
			var prev: Dictionary = frames[i - 1]
			print("SLOW %s #%d 间隔 %.1f ms（上一帧脚本 %.1f，其中界面 _process %.1f；提交 %.1f，绘制 %d）上一帧：%s 本帧：%s" % [fr.phase, fr.i, fr.dt, prev.script, prev.farm, prev.submit, prev.draws, prev.tags, fr.tags])
