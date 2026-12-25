extends SceneTree
## 上下床睡觉录像（2026-11-19，用户要看 NPC 和主角怎么上床、躺下、起床；只录现状，不改游戏）。
## 新档第 1 天按真实日程，游戏时钟照常走（每秒 1 分钟），镜头固定在那张床上（主角那段跟主角）：
## ① 20:00 野村桃（小孩）回卧室上床；② 21:00 片山辰夫（老人）上床；③ 22:00 野村圭介、野村美穗（夫妻同屋）上床，桃在自己房间；
## ④ 24:08 片山文（老人，辰夫的妻子）上床；⑤ 主角回家走到床边→上床→问睡不睡→睡→第 2 天早上起床走开；
## ⑥ 6:30 野村桃起床；⑦ 7:30 片山文起床。
## 每段起止和人名写在 steps.srt（剪片时做字幕标人名），每段以床为中心的裁剪框写在 crops.txt（放大 2 倍看清动作）。
## 剪片：python -X utf8 tools/qa/play_experience/cut_video.py <play.avi> <steps.srt> <输出.mp4> $(cat crops.txt)
## 用法：Godot_console --path . --position 100,100 --resolution 1280x720 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_bed_sleep.gd -- out=<目录>
const Map := preload("res://runtime/clear_farm_map.gd")

class Follow extends Node:
	var farm
	var goal = null
	func _init() -> void:
		process_priority = 1000
	func _process(_d: float) -> void:
		if farm == null or goal == null: return
		farm.camera.position = farm._camera_clamped(goal - Vector2(0, 8))
		farm.camera.force_update_scroll()

var farm
var follow
var args := {"out": "res://.test_runs/bed_sleep/"}
var frames := 0
var gm := 360.0
var cues := []
var crops := []
var crop_now := ""
var watch := []  # 每帧记录这些村民的位置、姿势
var log_lines := PackedStringArray(["frame,minute,id,area,x,y,stance,walking,asleep,seat"])


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


func _tick() -> void:
	if farm != null and is_instance_valid(farm):
		farm.focused = true  # 窗口没焦点会被当成暂停
		farm._tools_hover_until = -1.0
		farm._show_tools(false)
		for c in farm.session.live_characters():
			if watch.has(str(c.id)):
				log_lines.append("%d,%.1f,%s,%s,%.1f,%.1f,%s,%s,%s,%s" % [frames, gm, c.id, c.area, c.position[0], c.position[1], c.get("stance", ""), c.get("walking", false), c.get("asleep", false), str(c.get("seat", {}).get("id", ""))])
	frames += 1
	gm += 1.0 / 30.0
	await process_frame


func _wait(sec: float) -> void:
	for i in int(sec * 30.0): await _tick()


func _now() -> float:
	return frames / 30.0


func _jump_to(minute: float) -> void:
	while gm < minute - 0.01:
		var dt := minf(30.0, minute - gm)
		farm.session.advance_time(dt, false)
		gm += dt
	await _wait(0.1)


func _until(cond: Callable, limit: float) -> float:
	for i in int(limit * 30.0):
		if cond.call(): break
		await _tick()
	return _now()


func _who(id: String) -> Dictionary:
	for c in farm.session.live_characters():
		if str(c.id) == id: return c
	return {}


func _cue(text: String, start: float) -> void:
	if not cues.is_empty(): start = maxf(start, float(cues[-1][1]))
	cues.append([maxf(0.0, start), _now(), text])
	crops.append(crop_now)


## 以世界坐标 at 为中心裁 640×360（剪片时放大回 1280×720，看得清上床动作）。
func _crop_at(at: Vector2) -> void:
	var scr: Vector2 = (at - farm.camera.get_screen_center_position()) * farm.camera.zoom + Vector2(640, 360)
	var x := clampi(int(scr.x) - 320, 0, 640)
	var y := clampi(int(scr.y) - 200, 0, 360)
	crop_now = "640:360:%d:%d" % [x, y]


## 这位村民的床位（床边点按 bed_plan 配的床）中心。
func _bed_pos(area: String, name: String) -> Vector2:
	var seat_id := str(farm.session.bed_plan(area).get("%s/床边·%s" % [area, name], ""))
	for s in farm.session.seats(area):
		if str(s.id) == seat_id: return s.pos
	print("BED 找不到床 ", area, " ", name)
	return Vector2.ZERO


## 镜头固定到村民卧室的床上，主角藏起来放到屋角。
func _room(area: String, focus: Vector2) -> void:
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	var hide := Vector2(-4000, -4000)  # 主角放到图外，免得村民给他让路、卡在门口
	farm.session.set_player_position(hide)
	farm.player.position = hide
	farm.player.visible = false
	farm._set_zoom(farm.MAX_ZOOM)
	follow.goal = focus


func _stance(id: String) -> String:
	return str(_who(id).get("stance", ""))


## 夜里上床：提前 lead 分钟进屋等着，上床前 before 秒开始算一段，躺好后再录 after 秒。
func _night(area: String, ids: Array, names: Array, minute: float, label: String, before := 6.0, after := 5.0, limit := 45.0) -> void:
	watch = ids
	await _jump_to(minute - 10.0)
	var focus := Vector2.ZERO
	for n in names: focus += _bed_pos(area, n)
	_room(area, focus / names.size())
	await _wait(0.1)
	_crop_at(focus / names.size())
	var lie_t := await _until(func():
		for id in ids:
			if _stance(id) != "lie": return false
		return true, limit)
	await _wait(after)
	print("BED %s 躺好 %.1f 秒 %s" % [label, lie_t, ids.map(func(id): return _stance(id))])
	_cue(label, lie_t - before)


## 早上起床：躺着的人起身（姿势不再是 lie）前 before 秒开始，起来后再录 after 秒。
func _morning(area: String, id: String, name: String, minute: float, label: String, before := 3.0, after := 6.0) -> void:
	watch = [id]
	await _jump_to(minute - 4.0)
	_room(area, _bed_pos(area, name))
	await _wait(0.1)
	_crop_at(_bed_pos(area, name))
	var up_t := await _until(func(): return _stance(id) != "lie", 20.0)
	await _wait(after)
	_cue(label, up_t - before)


func _key(code: int, on: bool) -> void:
	if on: farm.held_keys[code] = true
	else: farm.held_keys.erase(code)


func _hero() -> void:
	watch = []
	follow.goal = null
	farm.session._area = "farm"
	farm._apply_area()
	farm.session.set_player_position(Map.SPAWN)
	farm.player.position = Map.SPAWN
	farm.player.visible = true
	farm._enter_home()
	farm._set_zoom(farm.MAX_ZOOM)
	var home: Dictionary = farm.state.get("decor", {}).get("home", {})
	var bed := ""
	for k in home:
		if str(home[k]) == "decor_bed": bed = str(k)
	var b := Vector2i(int(bed.get_slice(",", 0)), int(bed.get_slice(",", 1)))
	var side := (Vector2(b.x + 2, b.y + 1) + Vector2(0.5, 0.9)) * 16.0  # 床右边能躺上去的那格
	var start := side + Vector2(5 * 16, 0)
	farm.session.set_player_position(start)
	farm.player.position = farm.session.player_position
	farm.player.facing = Vector2.LEFT
	farm._update_camera()
	await _wait(0.5)
	_crop_at(side + Vector2(-24, 0))
	var t := _now()
	# 走到床边（按住左键走过去）
	_key(KEY_LEFT, true)
	await _until(func(): return farm.player.position.x <= side.x + 1.0, 4.0)
	_key(KEY_LEFT, false)
	await _wait(0.4)
	farm.context_action()  # 同按互动键：上床
	var asked := await _until(func(): return is_instance_valid(farm.modal), 6.0)
	print("BED 主角躺下 ", farm.player.seat_pose, " 问睡不睡 ", is_instance_valid(farm.modal), " %.1f 秒" % (asked - t))
	await _wait(1.5)
	var yes = farm.modal.find_child("ConfirmYes", true, false) if is_instance_valid(farm.modal) else null
	if yes != null: yes.pressed.emit()
	await _wait(3.5)  # 黑幕、换天
	for i in 6:
		if is_instance_valid(farm.modal) or (farm.day_curtain != null and is_instance_valid(farm.day_curtain)):
			await _wait(0.6)
			farm._close_modal()
	gm = float(farm.session.view().get("minute", 360))
	print("BED 主角醒来 第 %s 天 %s 还躺着 %s" % [farm.session.view().get("day", 0), gm, farm.player.seat_pose])
	await _until(func(): return farm.player.seat_pose == "", 5.0)
	await _wait(1.2)
	_key(KEY_DOWN, true)
	await _wait(0.8)
	_key(KEY_DOWN, false)
	_key(KEY_RIGHT, true)
	await _wait(0.8)
	_key(KEY_RIGHT, false)
	await _wait(0.8)
	_cue("主角：走到床边→上床→问睡不睡→睡到第二天早上→起床走开", t)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_bed_sleep/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_bed_sleep/"))
	root.add_child(farm)
	await process_frame
	print("BED 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	farm.focused = true
	farm.story_check = false
	follow = Follow.new()
	follow.farm = farm
	farm.add_child(follow)
	await _wait(0.3)
	await _night("room_nomura_2f", ["npc.nomura_momo"], ["野村桃"], 20 * 60, "20:00 野村桃（小孩）回卧室上床")
	await _night("room_katayama", ["npc.katayama_tatsuo"], ["片山辰夫"], 21 * 60, "21:00 片山辰夫（老人）上床")
	await _night("room_nomura_2f", ["npc.nomura_keisuke", "npc.nomura_miho"], ["野村圭介", "野村美穗"], 22 * 60, "22:00 野村圭介、野村美穗（夫妻）在主卧上床")
	await _night("room_katayama", ["npc.katayama_fumi"], ["片山文"], 24 * 60 + 8, "深夜 片山文（老人，辰夫的妻子）上床，辰夫已睡着", 6.0, 5.0, 100.0)
	await _hero()
	await _morning("room_nomura_2f", "npc.nomura_momo", "野村桃", 6 * 60 + 30, "第二天 6:30 野村桃起床")
	await _morning("room_katayama", "npc.katayama_fumi", "片山文", 7 * 60 + 30, "第二天 7:30 片山文起床")
	var f := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("steps.srt")), FileAccess.WRITE)
	var stamp := func(t: float) -> String: return "%02d:%02d:%02d,%03d" % [int(t / 3600), int(t / 60) % 60, int(t) % 60, int(fmod(t, 1.0) * 1000)]
	for i in cues.size():
		f.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, stamp.call(cues[i][0]), stamp.call(cues[i][1]), cues[i][2]])
	f.close()
	var h := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("crops.txt")), FileAccess.WRITE)
	h.store_string(" ".join(crops))
	h.close()
	var g := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("bed_log.csv")), FileAccess.WRITE)
	g.store_string("\n".join(log_lines))
	g.close()
	print("BED 完 ", _now(), " 秒，剪出 ", cues.map(func(c): return "%.1f" % (c[1] - c[0])))
	quit()
