extends SceneTree
## 北路石阶口试做第三关录像（2026-11-22，主管：带人上下台阶的录像，--write-movie 逐帧录）。
## 正式游戏里固定上午九点、春天，进商店街，在内存里套上试做改动（north_stairs_trial.gd 第一关的高台和石阶通行、north_stairs_stage2.gd 的新图块），
## 主角从台下土路走上石阶、到台上北池边看一眼，再原路走下来；镜头照游戏里跟随。路线按试做后的挡路表逐格核对，撞到挡路格会打印出来。
## 要开窗口跑：Godot_console --path . --resolution 1920x1080 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/art/map_grid/samples/north_stairs_record.gd
## 开头几帧是开档和进图，打印的“开始走”帧号之前的可以剪掉。

const Trial := preload("res://tools/art/map_grid/samples/north_stairs_trial.gd")
const Stage2 := preload("res://tools/art/map_grid/samples/north_stairs_stage2.gd")
const T := 16.0
const SPEED := 64.0                       # 每秒 4 格
## 路线（格坐标，格心）：台下土路 → 石阶脚 → 石阶顶 → 台上往东到北池西南边 → 停一下 → 原路回来走下石阶
const ROUTE := [Vector2(36.5, 29.5), Vector2(36.5, 25.0), Vector2(36.5, 19.5), Vector2(44.5, 19.5), Vector2(51.5, 18.5),
	"停", Vector2(44.5, 19.5), Vector2(36.5, 19.5), Vector2(36.5, 25.0), Vector2(36.5, 29.5), "停"]
var farm
var frames := 0
var walk_from := -1
var leg := 0
var wait := 0
var blocked: PackedByteArray
var W := 0


func _initialize() -> void:
	process_frame.connect(func(): frames += 1)
	call_deferred("_run")


func _run() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "res://.test_runs/north_stairs/save_record/"
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(float(540 - farm.session.view().minute), false)
	farm._sync_view()
	load("res://tools/art/map_format/map_env.gd").minute = 540
	for tween in get_processed_tweens(): tween.kill()
	var pos: Vector2 = ROUTE[0] * T
	farm.session._area = "shop_street"
	farm.session.player_position = pos
	farm._apply_area()
	farm.player.position = pos
	farm._update_npcs()
	farm.canvas.hide()
	farm.grid_overlay.hide()
	farm.grid_target.hide()
	farm.aim_target.modulate = Color(1, 1, 1, 0)   # 目标格的框不录进去（游戏每帧会重新打开它，只能调透明）
	var m: Node2D = farm.tile_maps["shop_street"]
	var rep: Dictionary = Trial.apply(m, false)
	print("第三关录像 ", Stage2.apply(m))
	blocked = rep.blocked
	W = m.size.x
	farm.camera.zoom = Vector2(4, 4)
	farm.camera.position_smoothing_enabled = false
	farm._update_camera()
	for i in 10: await process_frame
	walk_from = frames
	print("RECORD 开始走，帧号 ", walk_from)
	process_frame.connect(_step)


func _step() -> void:
	if leg >= ROUTE.size():
		print("RECORD 录完，走了 %d 帧" % (frames - walk_from))
		quit()
		return
	var goal = ROUTE[leg]
	if goal is String:
		farm.player.moving = false
		wait += 1
		if wait >= 45:
			wait = 0
			leg += 1
		return
	var target: Vector2 = goal * T
	var d: Vector2 = target - farm.player.position
	var step := SPEED / 30.0
	if d.length() <= step:
		farm.player.position = target
		leg += 1
	else:
		farm.player.position += d.normalized() * step
		farm.player.facing = Vector2(signf(d.x), 0) if absf(d.x) > absf(d.y) else Vector2(0, signf(d.y))
	farm.player.moving = true
	var c := Vector2i((farm.player.position / T).floor())
	if blocked[c.y * W + c.x] == 1: print("RECORD 撞到挡路格 ", c)
	farm.session.set_player_position(farm.player.position)
	farm._update_camera()
