extends SceneTree
## 四样工具的动作和声音录像（2026-11-14，给用户看镰刀第三版）：开新档，在农场里
## ① 镰刀割草 ② 锄头开垦 ③ 斧头砍树到倒下 ④ 镐子敲石头到碎，每段几下，连游戏声音一起录。
## 每段开始的时间写成字幕文件 <out>/tools.srt，再用 make_video.py 合成带字幕的 MP4。
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_tools.gd -- out=res://.test_runs/tools_video/

var farm
var args := {"out": "res://.test_runs/tools_video/"}
var frames := 0
var cues := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		frames += 1
		await process_frame


func _cue(text: String, sec: float) -> void:
	cues.append([frames / 30.0, frames / 30.0 + sec, text])


func _stand(tile: Vector2i) -> void:
	var pos: Vector2 = farm.Map.tile_center(tile) + Vector2(-16, 0)
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.player.facing = Vector2.RIGHT
	farm._update_camera()


## 慢放 4 倍挥一下（画面慢，声音照常速放）。
func _slow_swing() -> void:
	_cue("慢放 4 倍", 2.4)
	await _wait(0.4)
	Engine.time_scale = 0.25
	farm.swing(farm.target_tile())
	await _wait(2.0)
	Engine.time_scale = 1.0


func _hold(id: String) -> void:
	farm._hold_item(id)
	farm._sync_held(true)


## 离出生点最近的几处这类障碍物（kinds 里任一种）。
func _nearest(kinds: Array, count: int) -> Array:
	var found := []
	for tile in farm.obstacle_props:
		if str(farm.Map.obstacle_at(tile, farm.cleared)) in kinds: found.append(tile)
	found.sort_custom(func(a, b): return Vector2(a).distance_to(Vector2(25, 20)) < Vector2(b).distance_to(Vector2(25, 20)))
	return found.slice(0, count)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_tools/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_tools/"))
	root.add_child(farm)
	await process_frame
	print("TOOLS 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.session.advance_time(240.0, false)
	farm.view_zoom = farm.MAX_ZOOM  # 拉到玩家能调到的最近，手机上看得清动作
	await _wait(0.5)
	# ① 镰刀割草：最近的 4 处草丛、杂草，逐个站到左边挥一下
	_hold(farm.SICKLE)
	print("TOOLS 手上 ", farm.held_id, " 挥的是 ", farm._swing_tool())
	_cue("镰刀割草（第四版：大弯镰，一引一挥，约 0.3 秒，破风声）", 7.0)
	var grass := _nearest(["tallgrass", "weeds"], 4)
	for i in grass.size():
		_stand(grass[i])
		await _wait(0.6)
		if i == grass.size() - 1:
			await _slow_swing()
			continue
		farm.swing(farm.target_tile())
		await _wait(0.9)
	# ② 锄头开垦：站在空地旁连锄 3 格
	_hold("hoe")
	_cue("锄头开垦", 5.0)
	var start := Vector2i(-1, -1)
	for y in range(18, 40):
		for x in range(30, 60):
			var ok := true
			for dx in 3:
				var t := Vector2i(x + dx, y)
				if not farm.Map.cultivable(t, farm.cleared) or farm.Map.reserved(t) or farm.plots.has(farm.Map.plot_id(t)): ok = false
			if ok: start = Vector2i(x, y); break
		if start.x >= 0: break
	for dx in 3:
		_stand(start + Vector2i(dx, 0))
		await _wait(0.4)
		if dx == 2:
			await _slow_swing()
			continue
		farm.swing(farm.target_tile())
		await _wait(1.0)
	# ③ 斧头砍树：最近一棵树砍到倒下
	_hold("axe")
	_cue("斧头砍树", 9.0)
	var trees := _nearest(["oak", "maple", "cedar"], 1)
	if not trees.is_empty():
		_stand(trees[0])
		await _wait(0.6)
		await _slow_swing()
		_cue("斧头砍树", 6.0)
		for i in 12:
			farm.swing(farm.target_tile())
			await _wait(0.75)
			if str(farm.Map.obstacle_at(trees[0], farm.cleared)) == "": break
		await _wait(1.0)
	# ④ 镐子敲石头：最近一块石头敲到碎
	_hold("pickaxe")
	_cue("镐子敲石头", 5.0)
	var rocks := _nearest(["pebble"], 1)
	if not rocks.is_empty():
		_stand(rocks[0])
		await _wait(0.6)
		await _slow_swing()
		_cue("镐子敲石头", 4.0)
		for i in 6:
			farm.swing(farm.target_tile())
			await _wait(0.75)
			if str(farm.Map.obstacle_at(rocks[0], farm.cleared)) == "": break
		await _wait(1.0)
	var srt := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("tools.srt")), FileAccess.WRITE)
	for i in cues.size():
		if i + 1 < cues.size(): cues[i][1] = minf(cues[i][1], cues[i + 1][0] - 0.05)
		srt.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, _ts(cues[i][0]), _ts(cues[i][1]), cues[i][2]])
	srt.close()
	print("TOOLS 完成 共 %.1f 秒 草=%d 树=%d 石=%d" % [frames / 30.0, _nearest(["tallgrass", "weeds"], 99).size(), trees.size(), rocks.size()])
	quit()


func _ts(sec: float) -> String:
	var ms := int(round(sec * 1000.0))
	return "%02d:%02d:%02d,%03d" % [ms / 3600000, (ms / 60000) % 60, (ms / 1000) % 60, ms % 1000]
