extends SceneTree
## 运行：Godot_console --path . --fixed-fps 144 --script res://tools/art/map_format/check_judder.gd [-- <试玩场景>]
## （用户 2026-11-05：人走路时有点模糊。移动写在物理帧里、镜头按画面帧跟，高刷新率屏幕上人会来回抖。）
## 走路抖动测试：模拟按住 D（向右走），逐帧记录人物在屏幕上的位置。匀速走时屏幕位置应平稳；
## 抖动 = 相邻三帧位置的二阶差（|x[i+1] - 2x[i] + x[i-1]|）的平均和最大值，单位屏幕像素。
## 不写场景时测商店街 C 图块版（原插画版的同名检查 2026-11-05 搬来，改成按图块版试玩外壳的 WASD 走）。
var game
var path := "res://tools/art/village_c_tilemap/play_village_c_tilemap.tscn"
var xs := []
var start_x := 0.0
var frame := 0

func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		path = OS.get_cmdline_user_args()[0]
	game = load(path).instantiate()
	root.add_child(game)
	game.player.position = (Vector2(46, 45) + Vector2(0.5, 0.9)) * 16.0
	game.camera.reset_smoothing()
	process_frame.connect(_step)

func _key(pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_D
	e.physical_keycode = KEY_D
	e.pressed = pressed
	Input.parse_input_event(e)

func _step() -> void:
	frame += 1
	if frame == 10:
		start_x = game.player.position.x
		_key(true)
	if frame > 10:
		xs.append(game.player.get_global_transform_with_canvas().origin.x)
	if frame == 10 + 200:
		_key(false)
		var s := 0.0
		var m := 0.0
		var n := 0
		for i in range(80, xs.size() - 1):
			var j := absf(xs[i + 1] - 2.0 * xs[i] + xs[i - 1])
			s += j
			m = maxf(m, j)
			n += 1
		var moved: float = xs[xs.size() - 1] - xs[0]
		print("JUDDER ", path.get_file(), "：平均抖动 %.3f 像素，最大 %.3f 像素（人物屏幕位置共移动 %.1f 像素，在地图上走了 %.1f 格）" % [s / n, m, moved, (game.player.position.x - start_x) / 16.0])
		quit()
