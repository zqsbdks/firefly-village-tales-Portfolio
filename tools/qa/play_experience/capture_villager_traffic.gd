extends SceneTree
## 村民让路录像（2026-11-16，用户：“现在的 NPC 是没有碰撞体积的吗？有 NPC 都重叠到一起了，直接从他身上穿过去了”）。
## 新档按真实日程，游戏时钟照常走，主角站着不动：
## ① 第 1 天早上商店街：找一个正走过来的村民，主角站到这个人前面两格挡住，看这个人停下、冒“借过”、从旁边绕过去
## ② 第 2 天（周二）15:20 松原杂货店：主角站在货架之间，家里人、客人在货架间走，看店里的人怎么停下、绕开
## 每段起止写在 steps.srt（字幕写实际时刻），裁剪框写在 crops.txt；每 0.5 秒在日志里记一次谁在等、谁离谁太近。
## 剪片：python -X utf8 tools/qa/play_experience/cut_video.py <play.avi> <steps.srt> <输出.mp4> $(cat crops.txt)
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_villager_traffic.gd -- out=<目录> [secs=20] [only=street]
const Map := preload("res://runtime/clear_farm_map.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
var farm
var args := {"out": "res://.test_runs/villager_traffic/", "secs": "20"}
var frames := 0
var cues := []
var crops := []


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


func _stand(area: String, at: Vector2, zoom: float) -> void:
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	farm.session.set_player_position(at)
	farm.player.position = at
	farm.player.facing = Vector2.DOWN
	farm._set_zoom(zoom)
	farm._update_camera()
	farm.story_check = false


## 这段录多久，每 0.5 秒记一次：谁在等、谁和谁靠得太近（叠在一起）、谁离主角太近。
func _watch(area: String, secs: float) -> void:
	for i in int(secs * 2.0):
		await _wait(0.5)
		var waits := []
		var close := []
		var here := []
		for c in farm.session.live_characters():
			if str(c.get("area", "")) != area or str(c.get("stance", "")) != "": continue
			here.append(c)
			if str(c.get("traffic", "")) == "wait": waits.append("%s（被%s挡）" % [c.name, farm.session._traffic._st.get(str(c.id), {}).get("by", "")])
			if Vector2(c.position[0], c.position[1]).distance_to(farm.player.position) < 9.0: close.append("%s贴着主角" % c.name)
			var rel: Vector2 = Vector2(c.position[0], c.position[1]) - farm.player.position
			if rel.length() < 64.0: close.append("（%s在主角 %+.0f,%+.0f%s）" % [c.name, rel.x, rel.y, " 走着" if bool(c.get("walking", false)) else ""])
		for a in here:
			for b in here:
				if str(a.id) < str(b.id) and Vector2(a.position[0], a.position[1]).distance_to(Vector2(b.position[0], b.position[1])) < 8.0: close.append("%s和%s" % [a.name, b.name])
		print("TRAFFIC %.1f 秒 %02d:%02d 在等：%s 太近：%s" % [_now(), _minute() / 60, _minute() % 60, "、".join(waits), "、".join(close)])


func _cue(text: String, start: float) -> void:
	cues.append([start, _now(), "第 %d 天 %s" % [int(farm.state.get("day", 1)), text]])
	crops.append("1280:720:0:0")


## 找一个正走过来的人，主角站到这个人一会儿以后会走到的地方（日程上的路线），录 secs 秒。
func _block_once(secs: float) -> void:
	var block := Vector2.ZERO
	var who := ""
	var ses = farm.session
	for i in 300:
		await _wait(0.2)
		ses.live_characters()
		var cache: Dictionary = ses._live_village_cache
		var ctx: Dictionary = ses._village_context(cache.clock, cache.social, true, ses._live_social_context)
		var village = cache.village
		var vc: Dictionary = village._ctx(ctx)
		for c in ses.live_characters():
			if str(c.get("area", "")) != "shop_street" or not bool(c.get("walking", false)): continue
			var p := Vector2(c.position[0], c.position[1])
			# 按日程取这个人一会儿以后会走到哪（一定在路线上，不会拐弯错过），主角站在那里等
			var ahead: Dictionary = village._locate(str(c.id), vc, float(ctx.minute) + 0.8)
			if str(ahead.get("area", "")) != "shop_street" or not bool(ahead.get("walking", false)): continue
			var at: Vector2 = ahead.pos
			if at.distance_to(p) < 32.0: continue
			var open := true   # 主角周围都是空地（别站在路灯、摆设后面被挡住看不清）
			for d in [Vector2(-16, 0), Vector2(16, 0), Vector2(0, -16), Vector2(0, 16)]:
				if not TileMaps.walkable("shop_street", at + d): open = false
			if open:
				block = at
				who = str(c.name)
				break
		if block != Vector2.ZERO: break
	print("TRAFFIC 挡 %s 在 %s" % [who, block])
	if block == Vector2.ZERO: return
	_stand("shop_street", block, farm.MAX_ZOOM)
	var t := _now()
	var clock := "%02d:%02d" % [_minute() / 60, _minute() % 60]   # 字幕写这段开始的时刻
	await _watch("shop_street", secs)
	_cue("%s 商店街：主角挡在%s前面，%s停下等、从旁边绕过去" % [clock, who, who], t)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_villager_traffic/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_villager_traffic/"))
	root.add_child(farm)
	await process_frame
	print("TRAFFIC 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	farm.focused = true
	# ① 商店街：等一个正走过来的人，站到这个人前面挡住，挡两个人，各录一半时长
	await _jump_to(8 * 60 + 5)
	_stand("shop_street", (Vector2(48, 38) + Vector2(0.5, 0.5)) * 16.0, farm.DEFAULT_ZOOM)
	for k in 2:
		await _block_once(float(args.secs) / 2.0)
	# ② 杂货店：主角站在货架之间（only=street 只录商店街这一段）
	if str(args.get("only", "")) == "street":
		_finish()
		return
	await _sleep()
	await _jump_to(15 * 60 + 15)
	_stand("room_grocery", (Vector2(13, 10) + Vector2(0.5, 0.5)) * 16.0, farm.MAX_ZOOM)   # 货架上方的过道，家里人在货架间来回常走这里
	await _wait(0.5)
	var t2 := _now()
	var clock2 := "%02d:%02d" % [_minute() / 60, _minute() % 60]
	await _watch("room_grocery", float(args.secs))
	_cue("%s 杂货店：主角站在货架之间，店里的人停下、绕开" % clock2, t2)
	_finish()


func _finish() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("steps.srt")), FileAccess.WRITE)
	var stamp := func(x: float) -> String: return "%02d:%02d:%02d,%03d" % [int(x / 3600), int(x / 60) % 60, int(x) % 60, int(fmod(x, 1.0) * 1000)]
	for i in cues.size():
		f.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, stamp.call(cues[i][0]), stamp.call(cues[i][1]), cues[i][2]])
	f.close()
	var g := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("crops.txt")), FileAccess.WRITE)
	g.store_string(" ".join(crops))
	g.close()
	print("TRAFFIC 完 ", _now(), " 秒")
	quit()
