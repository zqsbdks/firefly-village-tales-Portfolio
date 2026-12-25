extends SceneTree
const StartKit = preload("res://tests/support/start_kit.gd")  # 2026-11-12 起开局不给网、竿、鱼饵、种子，照老开局写的测试补回来
## 2026-11-09 审查复现：使用真实输入分发、移动和钓鱼生命周期。
const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")
var checks := 0
var failures := 0
var farm

class AudioProbe extends Node:
	var running := false
	func footstep(_surface: String, value: bool, _delta: float) -> void: running = value
	func foot_step(_surface: String, value: bool) -> void: running = value
	func swing() -> void: pass

class FarmProbe extends "res://ui/clear_farm/farm.gd":
	var picked := ""
	var used_mouse := false
	var intercept := true
	var audio_probe: Node
	func context_action() -> void:
		if intercept: picked = _nearby_npc()
		else: super.context_action()
	func act(tile: Vector2i) -> Dictionary:
		if not intercept: return super.act(tile)
		used_mouse = mouse_target
		return {"ok": true}
	func _audio() -> Node: return audio_probe
	func _update_audio() -> void: pass

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void: call_deferred("run")

func key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event

## 手柄键在地图上转成的键盘键（2026-11-09 改走统一动作表：按钮对应动作的第一个键盘键）。
func pad_key(button: int) -> int:
	var actions: Array = farm.binds.actions_of_pad("b:%d" % button)
	return int(farm.binds.keys[actions[0]][0]) if not actions.is_empty() and not farm.binds.keys[actions[0]].is_empty() else 0

func ready_world() -> void:
	farm._close_modal()
	farm.focused = true
	farm.story_check = false
	farm.held_keys.clear()
	farm.stick_keys.clear()
	farm._resume_guard = false
	farm.npc_refresh = 100.0
	farm.audio_tick = 100.0
	farm.state.weather = "sun"
	farm.state.buff = {}
	farm.state.movement_multiplier = 1.0

func test_inputs() -> void:
	ready_world()
	farm.player.position = Map.SPAWN + Vector2(0, 40)
	farm.session.set_player_position(farm.player.position)
	farm.player.facing = Vector2.RIGHT
	var at: Vector2 = farm.player.position + Vector2(32, 0)
	farm.characters = [{"id": "probe", "name": "测试村民", "area": "farm", "visible": true, "position": [at.x, at.y]}]
	farm.mouse_screen_position = farm.get_global_transform_with_canvas() * (at + Vector2(200, 0))
	farm.mouse_target = true
	check(farm._nearby_npc().is_empty(), "复现1前置：鼠标空地没有村民")
	farm._unhandled_input(key(KEY_X))
	check(farm.picked == "probe", "复现1：不移动角色，鼠标空地后键盘X仍与面前村民互动")
	farm.mouse_target = true
	farm.picked = ""
	farm._unhandled_input(key(pad_key(JOY_BUTTON_A)))
	check(farm.picked == "probe", "复现1：手柄A映射仍选面前村民")
	farm.mouse_target = true
	farm._unhandled_input(key(KEY_C))
	farm.finish_hero_action()  # 干活动作落下那一帧才结算（2026-11-10）
	check(not farm.used_mouse, "复现1：键盘C工具动作使用角色朝向")
	farm.mouse_target = true
	farm.player.position = at - Vector2(50, 0)
	farm.mouse_screen_position = farm.get_global_transform_with_canvas() * (at + Vector2(0, -12))
	check(farm._nearby_npc().is_empty(), "复现6：距离50时鼠标不能打开超出40交谈范围的菜单")
	farm.player.position = at - Vector2(40, 0)
	check(farm._nearby_npc() == "probe", "复现6：40边界仍可点击村民")
	farm.battle_id = "input_probe"
	farm.battle_speed = 1
	farm._unhandled_input(key(pad_key(JOY_BUTTON_X)))
	check(farm.battle_speed == 2, "复现2：手柄X映射C切换斗虫倍速")
	farm._unhandled_input(key(KEY_SPACE))
	check(farm.battle_speed == 3, "复现2：空格旧入口仍切换斗虫倍速")
	check(is_equal_approx(farm.battle_rate(), 2.4) and is_equal_approx(float(farm.BATTLE_SPEED_RATES[1]), 0.6) and is_equal_approx(float(farm.BATTLE_SPEED_RATES[2]), 1.2), "斗虫倍速档位：×1 是 0.6 倍、×2 是 1.2 倍、×3 是 2.4 倍")
	farm.battle_id = ""
	var probe := AudioProbe.new()
	root.add_child(probe)
	farm.audio_probe = probe
	for walking in [false, true]:
		ready_world()
		farm.player.position = Map.SPAWN + Vector2(0, 40)
		farm.session.set_player_position(farm.player.position)
		farm._foot_moving = false  # 先停下再起步：起步第一步就响（脚步声挂在动画帧上，2026-11-12）
		farm.held_keys[KEY_D] = true
		if walking: farm.held_keys[KEY_SHIFT] = true
		var before: Vector2 = farm.player.position
		farm._process(0.05)
		check(farm.player.position.x > before.x, "复现5前置：角色确实移动")
		check(farm.player.running == (not walking), "复现5：默认跑步、Shift走路动画一致")
		check(probe.running == (not walking), "复现5：默认跑步、Shift走路脚步声参数一致")
	farm.audio_probe = null
	probe.queue_free()
	var source := FileAccess.get_file_as_string("res://ui/clear_farm/farm.gd")
	check(not source.contains('hint+="  E '), "复现7：世界交互提示不再教玩家用E互动")

func shore() -> Vector2:
	for y in range(48, 56):
		for x in range(6, 24):
			var p := Map.tile_center(Vector2i(x, y))
			if Map.walkable(p, farm.cleared) and not World.fishing_site_near("farm", p).is_empty(): return p
	return Vector2(-1, -1)

func cast() -> bool:
	ready_world()
	farm.intercept = false
	farm.session._area = "farm"
	farm.session.set_player_position(shore())
	farm._apply_area()
	var result: Dictionary = farm.start_fishing()  # 2026-11-12 抛竿只往正前方：先转向有水那面
	check(result.get("ok", false), "复现10前置：真实抛竿成功 " + str(result))
	return result.get("ok", false)

func test_fishing_lifecycle() -> void:
	var p := shore()
	check(p.x >= 0, "复现10前置：找到可钓岸边")
	if p.x < 0: return
	var path := "user://review_fishing.json"
	var saved: Dictionary = farm.session.save_game(path)
	check(saved.get("ok", false), "复现10前置：正常存档 " + str(saved))
	if not saved.get("ok", false) or not cast(): return
	farm.show_pause_menu()
	farm.request_title()
	farm._return_to_title()
	check(farm.fishing_id.is_empty() and farm.session.fishing_session == null and not is_instance_valid(farm.bobber), "复现10：HUD返回标题同时丢弃权威钓鱼会话和浮漂")
	var loaded: Dictionary = farm._load_save(path)
	check(loaded.get("ok", false) and farm.fishing_id.is_empty(), "复现10：读档后无旧钓鱼标识")
	ready_world()
	var before: Vector2 = farm.player.position
	farm.held_keys[KEY_D] = true
	farm._process(0.05)
	check(farm.player.position != before, "复现10：读档后世界移动继续")
	farm._close_fishing()
	if not cast(): return
	check(farm.start_new_game().get("ok", false), "复现10：钓鱼期间新建正常新局")
	StartKit.give_old(farm.session); farm._sync_view(true)
	check(farm.fishing_id.is_empty() and farm.fishing_scene_kind.is_empty() and not is_instance_valid(farm.bobber), "复现10：新局清除旧浮漂、标识和水面元数据")
	farm._close_fishing()
	farm.fishing_id = "stale"
	farm.fishing_scene_kind = "lake"
	farm._advance_fishing(0.05)
	check(farm.fishing_id.is_empty() and farm.fishing_scene_kind.is_empty(), "复现10：空权威会话的防御性清理")

func run() -> void:
	seed(20261109)
	farm = FarmProbe.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	root.add_child(farm)
	farm.set_process(false)
	farm.save_root = "user://review_fixes/"
	check(farm.start_new_game().get("ok", false), "审查复现新局")
	StartKit.give_old(farm.session); farm._sync_view(true)
	test_inputs()
	farm._sync_view()
	test_fishing_lifecycle()
	farm.queue_free()
	await process_frame
	print("CLEAR FARM REVIEW FIXES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
