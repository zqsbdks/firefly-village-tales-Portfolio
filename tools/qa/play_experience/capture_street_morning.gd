extends SceneTree
## 商店街上午录像（2026-11-16，玩家体验走查：“前两天上午商店街户外一个村民都没有，新玩家进村第一眼是空街”）。
## 新档第 1 天（周一、晴）按真实日程，游戏时钟照常走，主角站在广场东北边不动、镜头拉到最远（一屏约 40 格宽，广场、告示板、集会所门口都在画面里）：
## 8:05、9:00、10:15、10:50 各录一段，看街上有谁、在做什么。每段起止写在 steps.srt，裁剪框写在 crops.txt。
## 剪片：python -X utf8 tools/qa/play_experience/cut_video.py <play.avi> <steps.srt> <输出.mp4> $(cat crops.txt)
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_street_morning.gd -- out=<目录> [day=1] [stand=50,40] [secs=14]
var farm
var args := {"out": "res://.test_runs/street_morning/", "day": "1", "stand": "50,40", "secs": "14"}
var frames := 0
var cues := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


func _tick() -> void:
	if farm != null and is_instance_valid(farm): farm.focused = true  # 窗口在屏幕外没焦点会被当成暂停，时钟不走
	frames += 1
	await process_frame


func _wait(sec: float) -> void:
	for i in int(sec * 30.0): await _tick()


func _now() -> float:
	return frames / 30.0


func _minute() -> int:
	return int(farm.session.view().get("minute", 0))


func _jump_to(minute: int) -> void:
	for i in 200:
		var now := _minute()
		if now >= minute: break
		farm.session.advance_time(minf(60.0, float(minute - now) * 1.5), false)
	await _wait(0.3)


func _stand() -> void:
	var at := Vector2(float(str(args.stand).get_slice(",", 0)) + 0.5, float(str(args.stand).get_slice(",", 1)) + 0.5) * 16.0
	if farm.session._area != "shop_street":
		farm.session._area = "shop_street"
		farm._apply_area()
	farm.session.set_player_position(at)
	farm.player.position = at
	farm.player.facing = Vector2.DOWN
	farm._set_zoom(farm.MIN_ZOOM)
	farm._update_camera()
	farm.story_check = false


func _street() -> String:
	var who := []
	for c in farm.session.live_characters():
		if str(c.get("area", "")) == "shop_street": who.append("%s·%s(%d,%d)" % [c.get("name", c.id), c.get("activity", ""), int(c.position[0] / 16.0), int(c.position[1] / 16.0)])
	return "、".join(who)


func _segment(minute: int, label: String) -> void:
	await _jump_to(minute)
	_stand()
	await _wait(1.0)
	var t := _now()
	var clock := "第 %s 天 %02d:%02d" % [args.day, _minute() / 60, _minute() % 60]   # 字幕写实际时刻（跳时间会多走几分钟）
	print("STREET %s %s" % [clock, _street()])
	await _wait(float(args.secs))
	cues.append([t, _now(), clock + " " + label])


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_street_morning/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_street_morning/"))
	root.add_child(farm)
	await process_frame
	print("STREET 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	farm.focused = true
	for d in range(1, int(args.day)):   # day=2：先睡到第二天
		farm.session._area = "farm"
		farm._apply_area()
		farm._command("sleep", {"expected_day": int(farm.state.get("day", 1))})
		farm._sync_view()
		for i in 4:
			farm._close_modal()
			await _wait(0.2)
	await _segment(8 * 60, "商店街上午")
	await _segment(9 * 60, "商店街上午")
	await _segment(10 * 60, "商店街上午")
	await _segment(10 * 60 + 40, "商店街上午")
	var f := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("steps.srt")), FileAccess.WRITE)
	var stamp := func(t: float) -> String: return "%02d:%02d:%02d,%03d" % [int(t / 3600), int(t / 60) % 60, int(t) % 60, int(fmod(t, 1.0) * 1000)]
	for i in cues.size():
		f.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, stamp.call(cues[i][0]), stamp.call(cues[i][1]), cues[i][2]])
	f.close()
	var g := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("crops.txt")), FileAccess.WRITE)
	g.store_string(" ".join(cues.map(func(_c): return "1280:720:0:0")))
	g.close()
	print("STREET 完 ", _now(), " 秒")
	quit()
