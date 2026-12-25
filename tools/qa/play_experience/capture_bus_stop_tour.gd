extends SceneTree
## 终点站转一圈录像（2026-11-19，用户想看整张终点站长什么样；只录现状，不改游戏）。
## 新档第 1 天白天，主角从回车场（下车处）出发，按方向键沿路走：候车亭（停 2 秒）→ 流萤村牌坊/站牌（停 2 秒）→
## 马戏团空地绕一圈 → 东口（往樱坂）前停下，最后切游戏自带的全图看 5 秒。镜头拉到最远、用游戏自带的跟随。
## 用法：Godot_console --path . --position 100,100 --resolution 1280x720 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_bus_stop_tour.gd -- [walk=1]
var farm
var args := {"walk": "1"}
var frames := 0

## 路线：格子坐标；第三项是到了以后停几秒、朝哪看。
const ROUTE := [
	[12, 18, 0.0], [12, 16, 0.0], [18, 16, 0.0],
	[23.5, 15, 2.5, Vector2.UP],      # 候车亭前
	[28, 15.5, 0.0],
	[32, 15, 2.5, Vector2.UP],        # 流萤村牌坊、站牌
	[36, 17, 0.0], [36, 21, 0.0], [44, 21, 0.0], [52, 21, 0.0], [52, 26, 0.0], [40, 26, 0.0], [34, 24, 0.0],  # 马戏团空地绕一圈
	[45, 19, 0.0], [55, 16, 0.0], [61, 15.5, 1.0, Vector2.RIGHT],  # 往樱坂的东口
]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	call_deferred("_start")


func _tick() -> void:
	if farm != null and is_instance_valid(farm):
		farm.focused = true  # 窗口没焦点会被当成暂停
		farm._tools_hover_until = -1.0
		farm._show_tools(false)
	frames += 1
	await process_frame


func _wait(sec: float) -> void:
	for i in int(sec * 30.0): await _tick()


func _keys(dir: Vector2) -> void:
	for k in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]: farm.held_keys.erase(k)
	if dir.x < 0: farm.held_keys[KEY_LEFT] = true
	if dir.x > 0: farm.held_keys[KEY_RIGHT] = true
	if dir.y < 0: farm.held_keys[KEY_UP] = true
	if dir.y > 0: farm.held_keys[KEY_DOWN] = true


## 按住方向键走到 cell（先斜着走，哪个轴到了就松开那个轴）；卡住 1.5 秒就跳过这个点。
func _walk_to(cell: Vector2) -> void:
	var goal := (cell + Vector2(0.5, 0.5)) * 16.0
	var last: Vector2 = farm.player.position
	var still := 0
	for i in 30 * 20:
		var d: Vector2 = goal - farm.player.position
		var dir := Vector2(signf(d.x) if absf(d.x) > 2.0 else 0.0, signf(d.y) if absf(d.y) > 2.0 else 0.0)
		if dir == Vector2.ZERO: break
		_keys(dir)
		await _tick()
		if farm.player.position.distance_to(last) < 0.3:
			still += 1
			if still > 45:
				print("TOUR 卡住 ", cell, " 停在 ", farm.player.position / 16.0)
				break
		else:
			still = 0
		last = farm.player.position
	_keys(Vector2.ZERO)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_bus_stop_tour/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_bus_stop_tour/"))
	root.add_child(farm)
	await process_frame
	print("TOUR 开新档 ", farm.start_new_game().get("ok", false))
	for i in 3:
		farm._close_modal()
		await _wait(0.1)
	farm.guide.enabled = false
	farm.story_check = false
	farm.focused = true
	farm.session.advance_time(float(9 * 60 - 360), false)  # 上午 9 点，天亮透
	farm.session._area = "bus_stop"
	farm._apply_area()
	var at := Vector2(12.5, 18.5) * 16.0
	farm.session.set_player_position(at)
	farm.player.position = at
	farm.player.facing = Vector2.UP
	farm._set_zoom(farm._min_zoom())  # 拉到最远，一屏看得多
	farm._update_camera()
	if str(args.walk) == "1": farm.held_keys[KEY_SHIFT] = true  # 按住走路键慢慢走（默认是跑）
	print("TOUR 天气 ", farm.session.view().get("weather", ""), " 时刻 ", farm.session.view().get("minute", 0))
	await _wait(1.5)
	for wp in ROUTE:
		await _walk_to(Vector2(wp[0], wp[1]))
		if wp.size() > 3: farm.player.facing = wp[3]
		print("TOUR 到 ", Vector2(wp[0], wp[1]), " 用时 %.1f 秒" % (frames / 30.0))
		if float(wp[2]) > 0.0: await _wait(float(wp[2]))
	await _wait(1.0)
	farm.overview = true  # 结尾看一眼全图（游戏自带的全图视角）
	farm._update_camera()
	await _wait(5.0)
	print("TOUR 完 %.1f 秒" % (frames / 30.0))
	quit()
