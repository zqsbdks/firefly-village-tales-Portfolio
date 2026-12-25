extends SceneTree
## 捡东西的动作和声音验收录像（2026-11-17 用户：捡东西要有捡的动作、音效要有质感）：
## ① 男主角朝下、朝上、朝左、朝右各弯腰捡一次（手动采集那条路：_audio_command 成功 → 弯腰、最低点东西进包闪一下、按类别“啵”）
## ② 女主角同样四个方向 ③ 镰刀割一片杂草，掉的纤维吸过来：飞来先蹦一下、进包头顶闪一下、快捷栏那格鼓一下，连着捡音高一个比一个高（不弯腰）
## 用法：Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720 --fixed-fps 30
##   --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_pickup_1117.gd [-- --slow]（--slow 是四分之一速）
const World := preload("res://runtime/clear_world.gd")
var farm
var Map
var t0 := 0
var slow := false


func _initialize() -> void:
	slow = "--slow" in OS.get_cmdline_user_args()
	call_deferred("_start")


func _wait(n: int) -> void:
	for i in n:
		if is_instance_valid(farm): farm.focused = true
		t0 += 1
		await process_frame


func _secs(s: float) -> void:
	await _wait(int(ceil(s * 30.0 / (0.25 if slow else 1.0))))


func _mark(text: String) -> void:
	print("REC [%.1f 秒] %s" % [t0 / 30.0, text])


func _goto(pos: Vector2, facing: Vector2) -> void:
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.player.facing = facing
	farm._update_camera()


func _bend_four(gender: String, at: Vector2) -> void:
	farm.player.set_hero_gender(gender)
	var items := ["forage_01_1", "wood", "stone", "flower_01_1"]
	var dirs := [[Vector2.DOWN, "朝下"], [Vector2.UP, "朝上"], [Vector2.LEFT, "朝左"], [Vector2.RIGHT, "朝右"]]
	for i in 4:
		_goto(at, dirs[i][0])
		await _secs(0.5)
		_mark("%s %s 弯腰捡 %s" % ["男主角" if gender == "male" else "女主角", dirs[i][1], items[i]])
		farm._audio_command("forage_gather", {"ok": true, "result": {"items": [{"id": items[i], "quantity": 1}]}}, {})
		await _secs(0.9)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_pickup_1117/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	Map = farm.Map
	await _wait(3)
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(240.0, false)
	farm._close_modal()
	await _wait(20)
	if slow: Engine.time_scale = 0.25
	var spot: Vector2 = farm.player.position
	await _bend_four("male", spot)
	await _bend_four("female", spot)
	farm.player.set_hero_gender("male")
	# 镰刀割杂草：找离出生点最近的几丛杂草，挨个割，掉的东西吸过来
	var weeds := []
	for tile in farm.obstacle_props:
		if str(Map.obstacle_at(tile, farm.cleared)) in ["weeds", "grass", "tallgrass"]: weeds.append(tile)
	weeds.sort_custom(func(a, b): return Vector2(a).distance_to(Vector2(Map.SPAWN / 16.0)) < Vector2(b).distance_to(Vector2(Map.SPAWN / 16.0)))
	farm._hold_item("tool_05_1")
	farm._sync_held(true)
	_mark("割杂草：掉的东西飞过来、蹦一下、进包闪光、快捷栏那格鼓一下，连着捡音高递升（%d 丛）" % mini(weeds.size(), 5))
	farm.mouse_target = false
	for tile in weeds.slice(0, 5):
		_goto(Map.tile_center(tile) + Vector2(0, 16), Vector2.UP)
		await _secs(0.15)
		farm.state["stamina"] = 300
		farm.swing(tile)
		await _secs(0.35)
	_goto(farm.player.position, Vector2.DOWN)
	await _secs(2.5)
	Engine.time_scale = 1.0
	_mark("完")
	quit()
