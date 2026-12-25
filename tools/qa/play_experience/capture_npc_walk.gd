extends SceneTree
## NPC 走路录像（2026-11-19，用户想看村民走路的样子）：商店街（村中心图块版）新档第 1 天（周一）按真实日程，游戏时钟照常走，
## 主角藏到地图角落不动，镜头平滑跟着村民走，依次拍：小孩野村桃、野村圭介、广场上几位散步的人、两位老人片山辰夫和片山文、野村美穗、藤野春枝。
## 每一帧把被跟拍村民的位置、朝向、是否在走写进 walk_log.csv，方便事后查滑步和方向。
## 用法：Godot_console --path . --position 100,100 --resolution 1920x1080 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_npc_walk.gd -- out=<目录>
class Follow extends Node:
	var farm
	var finder: Callable
	var cur := Vector2.ZERO
	var snap := true
	var goal := Vector2.ZERO
	var n := 0
	func _init() -> void:
		process_priority = 1000
	func _process(_d: float) -> void:
		if farm == null or finder.is_null(): return
		var t = finder.call()
		if t != null: goal = t
		var want: Vector2 = farm._camera_clamped(goal - Vector2(0, 8))
		cur = want if snap else cur.lerp(want, 0.08)
		snap = false
		farm.camera.position = cur
		farm.camera.force_update_scroll()

var farm
var follow
var args := {"out": "res://.test_runs/npc_walk/"}
var frames := 0
var log_lines := PackedStringArray(["frame,minute,id,name,x,y,face,walking,activity"])
var cur_ids := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


var gm := 360.0  # 自己数的游戏分钟（开局 6:00，每 1 秒一分钟）
var goal_cache = null
func _tick() -> void:
	if farm != null and is_instance_valid(farm): farm.focused = true  # 窗口在屏幕外没焦点会被当成暂停
	frames += 1
	gm += 1.0 / 30.0
	farm._tools_hover_until = -1.0  # 不要缩放读数那一排悬停提示盖在画面上
	farm._show_tools(false)
	_sample()
	await process_frame


func _wait(sec: float) -> void:
	for i in int(sec * 30.0): await _tick()


func _jump_to(minute: int) -> void:
	while gm < float(minute) - 0.01:
		var dt := minf(30.0, (float(minute) - gm))
		farm.session.advance_time(dt, false)
		gm += dt
	await _wait(0.1)


func _sample() -> void:
	goal_cache = null
	if cur_ids.is_empty(): return
	var sum := Vector2.ZERO
	var n := 0
	for c in farm.session.live_characters():
		if cur_ids.has(str(c.id)) and str(c.area) == "shop_street":
			sum += Vector2(c.position[0], c.position[1])
			n += 1
			log_lines.append("%d,%.1f,%s,%s,%.1f,%.1f,%s,%s,%s" % [frames, gm, c.id, c.name, c.position[0], c.position[1], str(c.get("face", "")), str(c.get("walking", false)), str(c.get("activity", ""))])
	if n > 0: goal_cache = sum / n


var static_cam := false
func _targets() -> Variant:
	return null if static_cam else goal_cache


## 一分钟一分钟往后跳，直到这位村民在商店街上开始走（才开拍，镜头一开始就在他身上）。
func _seek(id: String, from_min: int, limit_min := 120) -> void:
	cur_ids = []
	await _jump_to(from_min)
	for i in limit_min:
		for c in farm.session.live_characters():
			if str(c.id) == id and str(c.area) == "shop_street" and bool(c.get("walking", false)):
				await _wait(0.05)
				return
		farm.session.advance_time(1.0, false)
		gm += 1.0
	print("WALK 没等到 ", id)


func _shot(minute: int, ids: Array, secs: float, zoom: float, fix := Vector2.ZERO) -> void:
	if minute > 0:
		cur_ids = []
		await _jump_to(minute)
	cur_ids = ids
	_sample()
	farm._set_zoom(zoom)
	farm._update_camera()
	static_cam = fix != Vector2.ZERO
	var t = _targets()
	follow.snap = true
	if t != null: follow.goal = t
	if static_cam: follow.goal = fix * 16.0
	await _wait(secs)
	print("WALK 镜头 %02d:%02d %s 帧 %d" % [minute / 60, minute % 60, ids, frames])


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_npc_walk/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_npc_walk/"))
	root.add_child(farm)
	await process_frame
	print("WALK 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	farm.focused = true
	farm.session._area = "shop_street"
	farm._apply_area()
	var hide := Vector2(2.5, 2.5) * 16.0
	farm.session.set_player_position(hide)
	farm.player.position = hide
	farm.player.visible = false
	follow = Follow.new()
	follow.farm = farm
	follow.finder = _targets
	farm.add_child(follow)
	await _wait(0.5)
	var Z: float = farm.MAX_ZOOM
	await _seek("npc.nomura_momo", 7 * 60 + 10)
	await _shot(-1, ["npc.nomura_momo"], 6.0, Z)
	await _seek("npc.nomura_keisuke", 7 * 60 + 40)
	await _shot(-1, ["npc.nomura_keisuke"], 6.0, Z)
	await _seek("npc.matsubara_kosuke", 8 * 60 + 2)
	await _shot(-1, ["npc.katayama_tatsuo", "npc.hanai_shogo", "npc.matsubara_kosuke", "npc.nomura_keisuke"], 7.0, 2.0, Vector2(44, 42))
	await _seek("npc.katayama_fumi", 12 * 60)
	await _shot(-1, ["npc.katayama_tatsuo", "npc.katayama_fumi"], 7.0, Z)
	await _seek("npc.nomura_miho", 16 * 60)
	await _shot(-1, ["npc.nomura_miho"], 6.0, Z)
	await _seek("npc.fujino_harue", 17 * 60)
	await _shot(-1, ["npc.fujino_harue"], 6.0, Z)
	var f := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("walk_log.csv")), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	print("WALK 完 ", frames / 30.0, " 秒")
	quit()
