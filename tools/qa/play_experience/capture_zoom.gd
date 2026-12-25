extends SceneTree
## 地图缩放演示录像（2026-11-16，用户：“镜头远近可以做出星露谷物语一样可以缩放的，走路速度要统一”）：
## 商店街里默认 100% 走一圈 → 打开设置，用缩放滑块一档档拖到 75%，关掉走几步 → 滑块拖到 200%，走几步 →
## Ctrl+滚轮（真的滚轮事件）缩到 75%、再放到 200%，每档走几步 → 回到 100%。速度全程不变（跑 75 单位/秒）。
## 用法：Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_zoom.gd

var farm
const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")


func _initialize() -> void:
	call_deferred("_start")


func _wait(n: int) -> void:
	for i in n: await process_frame


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_zoom/"
	root.add_child(farm)
	await _wait(3)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	farm.set_option("view_scale", 1.0)
	farm.set_insect_look("real")
	farm._close_modal()
	farm.session._area = "shop_street"
	var at := Vector2(640, 700)
	farm.session.player_position = at
	farm.player.position = at
	farm._arrive({"ok": true})
	await _wait(30)
	print("ZOOM 100%% 镜头 %.3f" % farm.view_zoom)
	await _walk_loop()
	# 滑块
	for target in [0.75, 2.0]:
		farm.show_menu("settings")
		farm.finish_rows()
		await _wait(20)
		var slider = farm.modal.find_child("view_scale_slider", true, false)
		if slider == null:
			print("ZOOM 找不到缩放滑块")
		else:
			while absf(slider.value - target) > 0.001:
				slider.value += 0.05 * signf(target - slider.value)
				await _wait(4)
			await _wait(20)
		farm._close_modal()
		await _wait(10)
		print("ZOOM 滑块到 %d%% 镜头 %.3f" % [roundi(target * 100), farm.view_zoom])
		await _walk_loop()
	# Ctrl+滚轮
	farm.set_option("view_scale", 1.0)
	await _wait(10)
	for dir in [-1, 1]:
		for i in 6:
			_wheel(dir)
			await _wait(12)
		print("ZOOM 滚轮到 %d%% 镜头 %.3f" % [roundi(farm.view_zoom / farm.DEFAULT_ZOOM * 100), farm.view_zoom])
		await _walk_loop()
	farm.set_option("view_scale", 1.0)
	await _wait(20)
	farm.queue_free()
	await _wait(2)
	quit(0)


## 按住 Ctrl 滚一格（往上放大、往下缩小）：真的鼠标滚轮事件，走游戏自己的 _input。
func _wheel(dir: int) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_UP if dir > 0 else MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = true
	e.ctrl_pressed = true
	e.position = Vector2(640, 360)
	Input.parse_input_event(e)


## 按住方向键走一个小方框（右、下、左、上各 0.8 秒）。
func _walk_loop() -> void:
	for k in [KEY_D, KEY_S, KEY_A, KEY_W]:
		farm.held_keys.clear()
		farm.held_keys[k] = true
		await _wait(24)
	farm.held_keys.clear()
	await _wait(10)
