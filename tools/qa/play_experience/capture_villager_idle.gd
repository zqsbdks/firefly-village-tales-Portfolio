extends SceneTree
## 村民不站着发呆的录像（2026-11-16，用户走进杂货店：“他们不应该干点什么事吗？买东西也好、看货也好、聊天也好”）。
## 新档按真实日程，游戏时钟照常走，主角站着不动（商店街镜头拉到最远，杂货店用默认远近）：
## ① 第 1 天 9:05 商店街广场：散步的沿一段路慢走、巡查的、干杂活的在原地附近走两步、转向
## ② 第 2 天（周二）15:15 松原杂货店：家里人在货架间整理、来采购订货的客人看货、去柜台前结账，店主偶尔转身整理货架
## 每段起止写在 steps.srt（字幕写实际时刻），裁剪框写在 crops.txt。
## 剪片：python -X utf8 tools/qa/play_experience/cut_video.py <play.avi> <steps.srt> <输出.mp4> $(cat crops.txt)
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_villager_idle.gd -- out=<目录> [secs=20]
const Map := preload("res://runtime/clear_farm_map.gd")
var farm
var args := {"out": "res://.test_runs/villager_idle/", "secs": "20"}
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


func _sleep() -> void:
	farm.session._area = "farm"
	farm._apply_area()
	farm.session.set_player_position(Map.SPAWN)
	farm.player.position = Map.SPAWN
	farm._command("sleep", {"expected_day": int(farm.state.get("day", 1))})
	farm._sync_view()
	for i in 4:
		farm._close_modal()
		await _wait(0.2)


func _who(area: String) -> String:
	var who := []
	for c in farm.session.live_characters():
		if str(c.get("area", "")) == area:
			who.append("%s·%s(%d,%d)%s%s" % [c.get("name", c.id), c.get("activity", ""), int(c.position[0] / 16.0), int(c.position[1] / 16.0), c.get("idle_kind", ""), ":" + str(c.get("idle", "")) if str(c.get("idle", "")) != "" else ""])
	return "、".join(who)


func _segment(area: String, minute: int, stand: Vector2i, text: String, zoom: float) -> void:
	await _jump_to(minute)
	var at := (Vector2(stand) + Vector2(0.5, 0.5)) * 16.0
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	farm.session.set_player_position(at)
	farm.player.position = at
	farm.player.facing = Vector2.DOWN
	farm._set_zoom(zoom)
	farm._update_camera()
	farm.story_check = false
	await _wait(1.0)
	var t := _now()
	var clock := "第 %d 天 %02d:%02d" % [int(farm.state.get("day", 1)), _minute() / 60, _minute() % 60]
	print("IDLE %s %s 开始：%s" % [clock, area, _who(area)])
	for i in 4:
		await _wait(float(args.secs) / 4.0)
		print("IDLE   %02d:%02d %s" % [_minute() / 60, _minute() % 60, _who(area)])
	cues.append([t, _now(), clock + " " + text])


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_villager_idle/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_villager_idle/"))
	root.add_child(farm)
	await process_frame
	print("IDLE 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	farm.focused = true
	await _segment("shop_street", 9 * 60 + 5, Vector2i(50, 40), "商店街：散步、巡查的人在附近走动", farm.MIN_ZOOM)
	await _sleep()
	await _segment("room_grocery", 15 * 60 + 15, Vector2i(11, 13), "杂货店：看货、结账，店主转身整理货架", farm.DEFAULT_ZOOM)
	var f := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("steps.srt")), FileAccess.WRITE)
	var stamp := func(t: float) -> String: return "%02d:%02d:%02d,%03d" % [int(t / 3600), int(t / 60) % 60, int(t) % 60, int(fmod(t, 1.0) * 1000)]
	for i in cues.size():
		f.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, stamp.call(cues[i][0]), stamp.call(cues[i][1]), cues[i][2]])
	f.close()
	var g := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("crops.txt")), FileAccess.WRITE)
	g.store_string(" ".join(cues.map(func(_c): return "1280:720:0:0")))
	g.close()
	print("IDLE 完 ", _now(), " 秒")
	quit()
