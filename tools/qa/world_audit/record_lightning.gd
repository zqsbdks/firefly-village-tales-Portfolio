extends SceneTree
## 雷雨闪电录像（2026-11-12，地图与世界会话）：商店街广场下雷雨，每 2.2 秒打一次雷（隔一次画一道劈下来的闪电），
## 后 4 秒进杂货店看窗外闪光。配合 --write-movie <文件>.avi --fixed-fps 30 用。
## 用法：Godot_console --path . --position -6000,-6000 --resolution 1280x720 --write-movie x.avi --fixed-fps 30 --script res://tools/qa/world_audit/record_lightning.gd

var farm
var n := 0
const OUTDOOR_FRAMES := 330
const TOTAL := 450


func _initialize() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://record_lightning/"
	root.add_child(farm)
	process_frame.connect(_tick)


func _go(map: String, cell: Vector2) -> void:
	var pos := (cell + Vector2(0.5, 0.9)) * 16.0
	farm.session._area = map
	farm.session.player_position = pos
	farm._arrive({"ok": true, "area": map, "position": pos})


func _tick() -> void:
	n += 1
	if n == 2:
		farm.start_new_game()
		_go("shop_street", Vector2(45, 43))
	if n > 2:
		farm.story_check = false
		if is_instance_valid(farm.story_view): farm.story_view.skip_all()
		if is_instance_valid(farm.tip_panel):
			farm.tip_panel.visible = false
			farm.tip_panel.modulate.a = 0.0  # 首周引导每帧又把它显示出来，录像时干脆调透明
		farm._close_modal()
		farm.state["weather"] = "storm"
		farm._update_weather_fx()
	if n == OUTDOOR_FRAMES: _go("room_grocery", Vector2(5, 10))
	# 每 66 帧（2.2 秒）打一次雷；屋外隔一次强制画闪电
	if n > 10 and n % 66 == 20:
		var fx = farm.weather_fx
		fx._flash_wait = 99.0
		fx.strike()
		if fx.outdoors and (n / 66) % 2 == 0 and fx._bolt.is_empty(): fx._bolt = fx._make_bolt()
	if n >= TOTAL: quit()
