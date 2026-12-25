extends SceneTree
## 操作手感走查截图（2026-11-15 玩家体验，清单见 docs/gameplay/操作手感检查_20261115.md）：开新档在农场里
## ① 拿锄头往右下斜着走一段再停下：框画在人正下方那格（原来画在斜对角）；锄一下，耕的就是框那格。
## ② 找一处“正上方是墙、往旁边几个单位就能往上走”的墙角，按住上：人擦着墙角滑过去（截起步、滑过两张）。
## 每步打印人站在哪、框在哪格。
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --script res://tools/qa/play_experience/capture_control_feel.gd -- out=res://reports/game_feel_20261115/

var farm
var args := {"out": "res://reports/game_feel_20261115/"}
const Map = preload("res://runtime/clear_farm_map.gd")


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


func _frames(n: int) -> void:
	for i in n: await process_frame


func _shot(name: String) -> void:
	await _frames(2)
	var path: String = ProjectSettings.globalize_path(args.out + name + ".png")
	root.get_texture().get_image().save_png(path)
	print("截图 %s  人 %s  框 %s" % [path, farm.player.position, farm._frame_tile()])


func _hold(keys: Array, frames: int) -> void:
	for k in keys: farm.held_keys[k] = true
	await _frames(frames)
	for k in keys: farm.held_keys.erase(k)
	await _frames(2)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/control_feel_capture/"
	root.add_child(farm)
	await _frames(3)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	farm.mouse_target = false
	farm._hold_item("hoe")
	farm._sync_held(true)
	# ① 在一块能耕的空地上斜着走、停下
	var start: Vector2 = _open_ground()
	farm.player.position = start
	farm.session.set_player_position(start)
	farm._update_camera()
	await _frames(5)
	await _hold([KEY_D, KEY_S], 10)
	await _shot("1_斜走停下_框在正下方")
	var aim: Vector2i = farm._frame_tile()
	farm._use_pressed()
	await _frames(25)
	await _shot("2_锄下去_耕的是框那格")
	print("框那格耕了：%s" % farm.plots.get(Map.plot_id(aim), {}).get("cultivated", false))
	# ② 墙角擦角滑入
	var spot: Vector2 = _corner()
	if spot == Vector2.INF:
		print("没找到墙角")
	else:
		farm._hold_item("")
		farm.player.position = spot
		farm.session.set_player_position(spot)
		farm.player.facing = Vector2.UP
		farm._update_camera()
		await _frames(5)
		await _shot("3_墙角起步_差几个单位没对准")
		await _hold([KEY_W], 4)
		await _shot("4_按住上_擦着墙角滑过去")
		print("起点 %s → 现在 %s" % [spot, farm.player.position])
	farm.queue_free()
	await _frames(2)
	quit(0)


func _open_ground() -> Vector2:
	for ty in range(20, Map.HEIGHT - 10):
		for tx in range(20, Map.WIDTH - 10):
			var ok := true
			for dy in range(0, 4):
				for dx in range(0, 4):
					var t := Vector2i(tx + dx, ty + dy)
					if not Map.cultivable(t, farm.cleared) or not Map.obstacle_at(t, farm.cleared).is_empty() or not farm._walkable(Map.tile_center(t)): ok = false
			if ok: return Map.tile_center(Vector2i(tx, ty))
	return Map.tile_center(Vector2i(30, 30))


func _corner() -> Vector2:
	# 墙下沿往下 1 单位逐个单位找：正上方挡着，往右 5 单位那一列往上 40 单位都能走
	for ty in range(4, Map.HEIGHT - 4):
		for x in range(64, Map.WIDTH * 16 - 64):
			var p := Vector2(x, ty * 16 + 1.0)
			if farm._walkable(p + Vector2(0, -2)) or not farm._walkable(p) or not farm._walkable(p + Vector2(5, -2)): continue
			var ok := true
			for o in range(0, 5):
				if farm._walkable(p + Vector2(o, -2)) or not farm._walkable(p + Vector2(o, 0)): ok = false
			for y in range(0, 41):
				if ok and not farm._walkable(p + Vector2(5, -y)): ok = false
			if ok: return p
	return Vector2.INF
