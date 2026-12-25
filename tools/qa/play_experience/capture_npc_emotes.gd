extends SceneTree
## 村民头顶气泡录像（2026-11-16，用户：“村民头上的那个气泡，我好像没看到”）。全按第一天（周一、晴）的真实日程，游戏时钟照常走：
## ① 06:05 花井餐馆二楼：一家人还在睡，头上冒睡觉的气泡
## ② 09:05 樱坂公园：藤野春枝在散步，主角走近——这一段把她的好感临时当成 9 星（只改界面拿到的那份数据，不进存档），看走近熟人的反应
## ③ 18:40 花井餐馆：久野朔坐着吃晚饭，黑川源藏、森田哲夫收工喝一杯，佳乃、结衣、庄吾在忙
## ④ 19:10 樱坂公园：水泽修吾、奈绪饭后散步，两人闲聊一来一往
## 等人到位的那些帧也录进去了：每段的起止和说明写在 steps.srt，每段放大哪一块写在 crops.txt，
## 剪片：python -X utf8 tools/qa/play_experience/cut_video.py <play.avi> <steps.srt> <输出.mp4> $(cat crops.txt)
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_npc_emotes.gd -- out=<目录>
const TileMaps := preload("res://runtime/tile_maps.gd")
var farm
var args := {"out": "res://.test_runs/npc_emotes/"}
var frames := 0
var cues := []
var crops := []
var friend := ""   # 这一段把谁的好感临时当成 9 星
var lucky := false
var log_seen := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


func _tick() -> void:
	if farm != null and is_instance_valid(farm):
		farm.focused = true  # 窗口在屏幕外没焦点会被当成暂停，时钟不走
		if friend != "" and farm.state.get("social", {}).has(friend): farm.state.social[friend].stars = 9
		if lucky: farm.npc_emotes.rng.seed = 1   # 熟人反应只有七成机会：走近这一小段把随机数定在会冒的那一边
		for b in farm.emotes.snapshot():
			var key := "%s|%s|%d" % [b.actor_id, b.emote_id, int(frames / 90)]
			if not log_seen.has(key):
				log_seen[key] = true
				print("EMO 气泡 %s %s 第 %.1f 秒 %s" % [_name(str(b.actor_id)), b.emote_id, _now(), farm.session._area])
	frames += 1
	await process_frame


func _name(id: String) -> String:
	for c in farm.characters:
		if str(c.id) == id: return "%s（%s）" % [c.name, c.activity]
	return id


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


func _goto(area: String, pos: Vector2, facing := Vector2.UP) -> void:
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.player.facing = facing
	farm._set_zoom(farm.MAX_ZOOM)
	farm._update_camera()
	farm.story_check = false


func _who(id: String) -> Dictionary:
	for c in farm.session.live_characters():
		if str(c.id) == id: return c
	return {}


func _until(cond: Callable, limit: float) -> float:
	for i in int(limit * 30.0):
		if cond.call(): break
		await _tick()
	return _now()


## 以这几个人为中心，从画面里裁 800×450（剪片时再放大回 1280×720）。
func _crop_around(ids: Array) -> String:
	var mid := Vector2.ZERO
	var n := 0
	for id in ids:
		var node = farm.npc_nodes.get(id)
		if node == null or not is_instance_valid(node): continue
		mid += node.get_global_transform_with_canvas().origin
		n += 1
	if n == 0: return "800:450:240:135"
	mid = mid / float(n) * (1280.0 / farm.get_viewport().get_visible_rect().size.x)   # 画面逻辑大小 640×360，录出来是 1280×720
	return "800:450:%d:%d" % [int(clampf(mid.x - 400.0, 0.0, 480.0)), int(clampf(mid.y - 250.0, 0.0, 190.0))]   # 最下面是工具栏，不裁进来


func _cue(text: String, start: float, crop: String) -> void:
	cues.append([maxf(0.0, start), _now(), text])
	crops.append(crop)
	print("EMO 段 ", cues.size(), " ", text, " ", crop)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_npc_emotes/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_npc_emotes/"))
	root.add_child(farm)
	await process_frame
	print("EMO 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	farm.focused = true
	farm.npc_emotes.rng.seed = 20261116
	# ① 清早：餐馆二楼一家人还在睡
	await _jump_to(6 * 60 + 3)
	_goto("room_restaurant_2f", Vector2(14.5, 7.6) * 16.0)
	var t := _now()
	await _wait(16.0)
	_cue("06:05 餐馆二楼：一家人还在睡，隔一阵冒睡觉的气泡", t + 1.0, _crop_around(["npc.hanai_yoshino", "npc.hanai_yui"]))
	# ② 走近熟人
	await _jump_to(9 * 60 + 3)
	var harue: Dictionary = _who("npc.fujino_harue")
	var hp := Vector2(harue.position[0], harue.position[1])
	print("EMO 春枝 ", harue.get("area", ""), " ", hp, " ", harue.get("activity", ""))
	friend = "npc.fujino_harue"
	_goto(str(harue.area), Vector2(31.5, 50.7) * 16.0, Vector2.RIGHT)   # 她南边是池塘、两旁是长椅：从西边沿池塘北岸走过去
	await _wait(3.0)
	t = _now()
	lucky = true
	farm.pad_held["move_right"] = true   # 按住“往右走”（和手柄按住方向一样），主角自己走过去
	farm.pad_held["walk"] = true      # 走，不跑
	await _until(func(): return farm.player.position.distance_to(Vector2(_who("npc.fujino_harue").position[0], _who("npc.fujino_harue").position[1])) <= 34.0, 8.0)
	lucky = false
	farm.pad_held.erase("move_right")
	farm.pad_held.erase("walk")
	print("EMO 主角走到 ", farm.player.position, " 离春枝 ", farm.player.position.distance_to(hp))
	await _wait(5.0)
	_cue("09:05 公园：主角走近熟人（录像里好感临时当 9 星）", t - 1.0, _crop_around(["npc.fujino_harue"]))
	friend = ""
	# ③ 傍晚餐馆：坐着吃饭的人
	await _jump_to(18 * 60 + 32)
	_goto("room_restaurant", Vector2(11.5, 14.6) * 16.0)
	await _until(func(): return str(_who("npc.kuno_saku").get("stance", "")) == "sit", 40.0)
	t = _now()
	await _wait(26.0)
	_cue("18:40 花井餐馆：坐着吃饭、喝酒的客人和忙着的店里人", t, _crop_around(["npc.kuno_saku", "npc.kurokawa_genzo", "npc.hanai_yoshino"]))
	# ④ 晚上公园：两人饭后散步闲聊
	await _jump_to(19 * 60 + 6)
	var shugo: Dictionary = _who("npc.mizusawa_shugo")
	print("EMO 修吾 ", shugo.get("area", ""), " ", shugo.get("position", []), " ", shugo.get("activity", ""), " 走 ", shugo.get("walking", false))
	_goto("sakurazaka", Vector2(36.6, 50.7) * 16.0, Vector2.RIGHT)
	await _until(func(): return not bool(_who("npc.mizusawa_shugo").get("walking", true)) and not bool(_who("npc.mizusawa_nao").get("walking", true)) and str(_who("npc.mizusawa_shugo").get("area", "")) == "sakurazaka", 60.0)
	t = _now()
	await _wait(22.0)
	_cue("19:10 公园：两人饭后散步闲聊，一来一往", t, _crop_around(["npc.mizusawa_shugo", "npc.mizusawa_nao"]))
	_write_out()
	print("EMO 完 ", _now(), " 秒")
	quit()


func _write_out() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("steps.srt")), FileAccess.WRITE)
	var stamp := func(t: float) -> String: return "%02d:%02d:%02d,%03d" % [int(t / 3600), int(t / 60) % 60, int(t) % 60, int(fmod(t, 1.0) * 1000)]
	for i in cues.size():
		f.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, stamp.call(cues[i][0]), stamp.call(cues[i][1]), cues[i][2]])
	f.close()
	var g := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("crops.txt")), FileAccess.WRITE)
	g.store_string(" ".join(crops))
	g.close()
