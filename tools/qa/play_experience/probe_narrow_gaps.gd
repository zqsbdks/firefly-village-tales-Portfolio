extends SceneTree
## 一格宽的路口能不能走过去（2026-11-15 脚底框加宽后自查）：在几张图上找所有“这一格能走、左右两格挡着、上下两格能走”的竖向一格宽口子
## （和横向的），人从口子外面 1.5 格、偏开 0～6 单位的地方按住方向键往里走，看能不能穿过去。打印每张图通过几个、没过的位置。
## 用法：Godot_console --headless --path . --script res://tools/qa/play_experience/probe_narrow_gaps.gd [-- maps=farm,shop_street]
var farm
const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var maps := ["farm", "shop_street", "sakurazaka", "furinkoji", "cicada_forest", "tadokoro_ranch"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("maps="): maps = a.substr(5).split(",")
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://probe_gaps/"
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	var total := 0
	var passed := 0
	for area in maps:
		farm.session._area = area
		farm._apply_area()
		var size: Vector2i = Vector2i(World.size(area) / 16.0)
		var ok := func(t: Vector2i) -> bool: return farm._walkable(Map.tile_center(t))
		var here := 0
		var good := 0
		var bad := []
		for y in range(2, size.y - 2):
			for x in range(2, size.x - 2):
				var t := Vector2i(x, y)
				if not ok.call(t): continue
				for dir in [Vector2i(0, -1), Vector2i(1, 0)]:
					var side := Vector2i(absi(dir.y), absi(dir.x))
					if ok.call(t + side) or ok.call(t - side): continue
					if not (ok.call(t + dir) and ok.call(t - dir) and ok.call(t + dir * 2) and ok.call(t - dir * 2)): continue
					for off in [0.0, 3.0, -3.0, 6.0, -6.0]:
						here += 1
						var start: Vector2 = Map.tile_center(t - dir) + Vector2(side) * off - Vector2(dir) * 8.0
						if not farm._walkable_body(start) and not farm._walkable(start): continue
						farm.player.position = start
						var goal: Vector2 = Map.tile_center(t + dir)
						for i in 40:
							farm._move_hero(Vector2(dir) * 1.9)
						var through: bool = (farm.player.position - goal).dot(Vector2(dir)) > -6.0
						if through: good += 1
						else: bad.append([t, off])
		total += here
		passed += good
		print("GAPS %s：一格宽口子试了 %d 次，过去 %d 次%s" % [area, here, good, "" if bad.is_empty() else "；没过：" + str(bad.slice(0, 8))])
	print("GAPS 合计 %d / %d" % [passed, total])
	quit(0)
