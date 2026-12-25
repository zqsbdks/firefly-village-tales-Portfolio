extends SceneTree
## 掉落物落地、走近吸到身上的演示录像和自查（2026-11-14，照星露谷）：开新档在农场里
## ① 镰刀割草（站在旁边，掉落弹出后直接吸过来）② 斧头砍树到倒下，人先走开、看掉落躺在地上，再走回去吸起来
## ③ 镐子敲石头。每段打印背包变化和地上还剩几样，连声音录下。
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_drops.gd -- out=res://.test_runs/drops_video/

var farm
var args := {"out": "res://.test_runs/drops_video/"}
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


func _stand(tile: Vector2i, side := Vector2(-16, 0), facing := Vector2.RIGHT) -> void:
	var pos: Vector2 = farm.Map.tile_center(tile) + side
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.player.facing = facing
	farm._update_camera()


## 一格一格走（每帧 1.8 单位），走路动作照常播。
func _walk_to(pos: Vector2) -> void:
	while farm.player.position.distance_to(pos) > 2.0:
		var step: Vector2 = (pos - farm.player.position).limit_length(1.8)
		farm.player.facing = step.normalized().round() if absf(step.x) != absf(step.y) else Vector2.RIGHT
		farm.player.moving = true
		farm.player.position += step
		farm.session.set_player_position(farm.player.position)
		farm._update_camera()
		frames += 1
		await process_frame
	farm.player.moving = false


func _hold(id: String) -> void:
	farm._hold_item(id)
	farm._sync_held(true)


func _nearest(kinds: Array, count: int) -> Array:
	var found := []
	for tile in farm.obstacle_props:
		if str(farm.Map.obstacle_at(tile, farm.cleared)) in kinds: found.append(tile)
	found.sort_custom(func(a, b): return Vector2(a).distance_to(Vector2(25, 20)) < Vector2(b).distance_to(Vector2(25, 20)))
	return found.slice(0, count)


func _report(label: String, before: Dictionary) -> void:
	var after: Dictionary = farm._bag_totals()
	var gains := []
	for id in after:
		var g := int(after[id]) - int(before.get(id, 0))
		if g > 0: gains.append("%s+%d" % [farm._item_name(id), g])
	print("DROPS %s 背包：%s 地上还剩 %d 样" % [label, "、".join(gains) if not gains.is_empty() else "没变", farm.state.get("ground_drops", []).size()])


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_drops/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_drops/"))
	root.add_child(farm)
	await process_frame
	print("DROPS 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.session.advance_time(240.0, false)
	farm.view_zoom = farm.MAX_ZOOM
	await _wait(0.5)
	# ① 镰刀割草
	_hold(farm.SICKLE)
	var before: Dictionary = farm._bag_totals()
	_cue("镰刀割草：掉落从草里弹出，人在旁边就直接吸过来", 6.0)
	for tile in _nearest(["tallgrass", "weeds"], 3):
		_stand(tile)
		await _wait(0.5)
		farm.swing(farm.target_tile())
		await _wait(1.4)
	await _wait(0.6)
	_report("割草", before)
	# ② 斧头砍树：砍倒后先走开，掉落留在地上；再走回去吸起来
	_hold("axe")
	var trees := _nearest(["oak", "maple", "cedar"], 1)
	if not trees.is_empty():
		before = farm._bag_totals()
		_cue("斧头砍树：砍倒后木头掉在地上", 8.0)
		_stand(trees[0])
		await _wait(0.5)
		var home: Vector2 = farm.player.position
		farm._drops_blocked_key = str(farm._bag_totals())  # 演示：砍的时候先不吸，走开后再放开
		for i in 12:
			farm.swing(farm.target_tile())
			await _wait(0.75)
			if str(farm.Map.obstacle_at(trees[0], farm.cleared)) == "": break
		# 砍倒后先往左走开 5 格，掉落留在地上
		await _walk_to(home + Vector2(-80, 0))
		farm._drops_blocked_key = ""
		print("DROPS 走开后地上 %d 样" % farm.state.get("ground_drops", []).size())
		_cue("走回去：2 格内掉落飞向人、进背包", 5.0)
		await _wait(1.2)
		await _walk_to(home + Vector2(-8, 0))
		await _wait(1.5)
		_report("砍树", before)
	# ③ 镐子敲石头
	_hold("pickaxe")
	var rocks := _nearest(["pebble"], 1)
	if not rocks.is_empty():
		before = farm._bag_totals()
		_cue("镐子敲石头", 5.0)
		_stand(rocks[0])
		await _wait(0.5)
		for i in 6:
			farm.swing(farm.target_tile())
			await _wait(0.75)
			if str(farm.Map.obstacle_at(rocks[0], farm.cleared)) == "": break
		await _wait(1.5)
		_report("敲石头", before)
	var srt := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("drops.srt")), FileAccess.WRITE)
	for i in cues.size():
		if i + 1 < cues.size(): cues[i][1] = minf(cues[i][1], cues[i + 1][0] - 0.05)
		srt.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, _ts(cues[i][0]), _ts(cues[i][1]), cues[i][2]])
	srt.close()
	print("DROPS 完成 共 %.1f 秒" % (frames / 30.0))
	quit()


func _ts(sec: float) -> String:
	var ms := int(round(sec * 1000.0))
	return "%02d:%02d:%02d,%03d" % [ms / 3600000, (ms / 60000) % 60, (ms / 1000) % 60, ms % 1000]
