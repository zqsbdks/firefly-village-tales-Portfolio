extends "res://tools/art/record_battle_show.gd"
## 红血警报演示。Movie Maker：--fixed-fps 30 --write-movie x.avi --script res://tools/art/record_battle_alarm.gd -- practice|festival|trial
## 核心演算的逐步快照：约 11 秒血量由满到黄、11～23 秒红血警报响、23 秒起血量回到绿色警报淡出，共 35 秒。音频走游戏管理器真实时钟。

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	call_deferred("record_alarm")


func record_alarm() -> void:
	var kind := str(OS.get_cmdline_user_args()[0])
	var pairs := {"practice": ["锹形虫", "跳蛛"], "festival": ["锹形虫", "巨脉蜻蜓"], "trial": ["螳螂", "蚂蚁"]}
	var pair: Array = pairs[kind]
	var session = Session.new()
	var mine: Dictionary = session._rival_actor(session.InsectLife.Catalog.species_id(pair[0]), 7, "showcase", "alarm-left")
	var theirs: Dictionary = session._rival_actor(session.InsectLife.Catalog.species_id(pair[1]), 7, "showcase", "alarm-right")
	if mine.is_empty() or theirs.is_empty(): printerr("无法创建演示虫"); quit(1); return
	mine.actor.id = "mine"
	theirs.actor.id = "theirs"
	var rows := []
	var low := -1
	var options: Dictionary = session.Config.arena()
	for seed_value in range(7, 60):
		var arena = session.Arena.new()
		if not arena.configure(mine.actor, theirs.actor, options, seed_value).ok: quit(1); return
		rows = [{"snap": arena.snapshot(), "events": []}]
		low = -1
		for tick in 2400:
			var step: Dictionary = arena.advance(0.1)
			var shot: Dictionary = arena.snapshot()
			rows.append({"snap": shot, "events": step.get("events", [])})
			if not shot.result.is_empty(): break
			var ratio := 1.0
			for actor in shot.actors: ratio = minf(ratio, float(actor.hp) / float(actor.stats["血量"]))
			if low < 0 and ratio < Show.Plate.LOW_AT: low = rows.size() - 1
		if low > 0 and rows.size() - low > 20 and not rows.back().snap.result.is_empty():
			break
	if low < 0:
		printerr("没有找到进入红血的对局"); quit(1); return
	var last := rows.size() - 2  # 结果出现前一格
	root.position = Vector2i(-4000, -3000)
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var rigs_for := {"锹形虫": "stag_beetle", "跳蛛": "jumping_spider", "螳螂": "mantis", "蚂蚁": "ant", "巨脉蜻蜓": "giant_dragonfly"}
	show = Show.new()
	show.size = Vector2(1280, 720)
	root.add_child(show)
	show.set_venue(kind, "")
	show.set_content_visuals({"names": {"mine": pair[0], "theirs": pair[1]}, "rigs": {
		"mine": RIGS + rigs_for[pair[0]] + "_rig.json", "theirs": RIGS + rigs_for[pair[1]] + "_rig.json"}})
	show.arena_radius = options.radius
	show.melee_range = options.melee_range
	var audio = root.get_node("Audio")
	var previous := -1
	var healed := {}
	for frame in 1050:
		var snap: Dictionary
		var index := 0
		if frame < 345:    # 满血到黄血边缘，无警报
			index = floori(lerpf(0, low - 1, frame / 345.0))
		elif frame < 690:  # 红血段：从刚进红到最后一击前
			index = floori(lerpf(low, last, (frame - 345) / 345.0))
		else:              # 回血：把红血段末的快照血量拉回七成，警报淡出
			index = last
		snap = rows[index].snap
		if frame >= 690:
			snap = snap.duplicate(true)
			for actor in snap.actors: actor.hp = float(actor.stats["血量"]) * 0.7
		var events := []
		for i in range(previous + 1, index + 1): events.append_array(rows[i].events)
		if previous != index or frame == 690: show.present("battle", snap, false, events if frame < 690 else [])
		previous = index
		if frame == 0: audio.push_music(show.music_track())
		audio.set_battle_alarm(show.alarm_id(), show.alarm_on())
		if frame % 345 == 0: print("ALARM ", kind, " ", frame, " ", show.alarm_on())
		await process_frame
	audio.pop_music(show.music_track())
	audio.enabled = false
	audio.stop_all()
	show.queue_free()
	for i in 12: await process_frame
	quit.call_deferred(0)
