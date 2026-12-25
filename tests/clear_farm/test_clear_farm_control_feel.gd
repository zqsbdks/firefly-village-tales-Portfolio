extends SceneTree
## 操作手感（2026-11-15 玩家体验，清单见 docs/gameplay/操作手感检查_20261115.md，数值在 config/control_feel.json）：
## 面前那格按脚下格 + 正四向取、框和挥打同一格；顶墙停在墙边；路口差几个单位自动擦角滑入、整面墙不滑；
## 换图后还按着的方向键接着算；挥的过程中轻点补挥一下、换格播完再换；摇杆按推的长度过死区、8 方向等分。
const Map = preload("res://runtime/clear_farm_map.gd")
const InputBindings = preload("res://ui/clear_farm/input_bindings.gd")

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/control_feel_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	test_front_tile()
	test_wall_contact_and_nudge()
	test_keys_kept_on_arrive()
	test_tool_buffer()
	test_stick_sectors()
	test_view_presets()
	test_aim_frame_everywhere()
	test_right_click_empty()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm control feel: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_front_tile() -> void:
	var p = farm.player
	farm.mouse_target = false
	var t := Vector2i(20, 20)
	# 斜着走过来停下：人物图朝下，打的也是正下那格（原来打斜对角）
	p.position = Vector2(t) * 16 + Vector2(8, 8)
	p.facing = Vector2(1, 1).normalized()
	check(farm.target_tile() == t + Vector2i(0, 1), "斜朝向时打正下那格：%s" % [farm.target_tile()])
	# 站在格子靠右边朝右：打紧挨的那格（原来越过一格）
	p.position = Vector2(t) * 16 + Vector2(15, 8)
	p.facing = Vector2.RIGHT
	check(farm.target_tile() == t + Vector2i(1, 0), "格子靠右边朝右打紧挨的格：%s" % [farm.target_tile()])
	p.position = Vector2(t) * 16 + Vector2(8, 1)
	p.facing = Vector2.UP
	check(farm.target_tile() == t + Vector2i(0, -1), "格子靠上边朝上打紧挨的格：%s" % [farm.target_tile()])
	# 鼠标指得太远：框和挥都落在面前那格
	farm._hold_item("hoe")
	farm._sync_held(true)
	farm.mouse_target = true
	farm.mouse_screen_position = Vector2(-5000, -5000)
	check(farm._frame_tile() == t + Vector2i(0, -1) and farm._swing_tile() == t + Vector2i(0, -1), "鼠标够不着时框画在面前那格（同挥打的格）")
	farm.mouse_target = false


## 在农场上找一处（按脚底框算，2026-11-15 第三批）：正上方是墙、往旁边 offset 单位就能往上走（offset 为 0 表示找整面墙）。
func _find_spot(offset: float) -> Vector2:
	var ok := func(p: Vector2) -> bool: return farm._walkable_body(p)
	for ty in range(4, Map.HEIGHT - 4):
		for x in range(64, Map.WIDTH * 16 - 64, 2):
			var p := Vector2(x, ty * 16 + 5.0)
			if not ok.call(p) or ok.call(p + Vector2(0, -2)): continue
			if offset == 0.0:
				var wall := true
				for o in range(-10, 11):
					if ok.call(p + Vector2(o, -3)) or not ok.call(p + Vector2(o, 0)): wall = false
				if wall: return p
			else:
				var good := true
				for o in range(0, int(offset)):
					if ok.call(p + Vector2(o, -2)) or not ok.call(p + Vector2(o, 0)): good = false
				for y in range(0, 12):
					if good and not ok.call(p + Vector2(offset, -y)): good = false
				if good: return p
	return Vector2.INF


func test_wall_contact_and_nudge() -> void:
	var p = farm.player
	# 整面墙：顶上去停在墙边（脚底框离墙 0.25 单位内），左右不乱滑
	var spot := _find_spot(0.0)
	check(spot != Vector2.INF, "农场上找得到一面横着的墙")
	if spot != Vector2.INF:
		p.position = spot + Vector2(0, 2.5)
		for i in 10: farm._move_hero(Vector2(0, -1.25))
		check(absf(p.position.x - spot.x) < 0.01, "顶着整面墙不往旁边滑")
		check(farm._walkable_body(p.position) and not farm._walkable_body(p.position + Vector2(0, -0.3)), "顶墙停在墙边：%s" % [p.position - spot])
	# 墙角：往旁边 4 单位就能过，按住上自动滑进去
	spot = _find_spot(4.0)
	check(spot != Vector2.INF, "农场上找得到差 4 单位的墙角")
	if spot != Vector2.INF:
		p.position = spot
		for i in 30: farm._move_hero(Vector2(0, -1.25))
		check(p.position.y < spot.y - 4.0, "差 4 单位没对准，按住上能擦角滑过去：%s" % [p.position - spot])
	# 脚底框：往左贴着竖墙走，停下时脚底点离墙约半个框宽，身子不陷进墙里
	var side := Vector2.INF
	for ty in range(4, Map.HEIGHT - 4):
		for x in range(64, Map.WIDTH * 16 - 64, 2):
			var q := Vector2(x, ty * 16 + 8)
			if side == Vector2.INF and farm._walkable_body(q) and not farm._walkable(q + Vector2(-14, 0)) and farm._walkable(q + Vector2(-4, 0)) and farm._walkable_body(q + Vector2(-2, 0)):
				side = q
	check(side != Vector2.INF, "农场上找得到一面竖着的墙")
	if side != Vector2.INF:
		p.position = side
		for i in 16: farm._move_hero(Vector2(-1.25, 0))
		var hw: float = farm.FeelRules.control_feel().foot_box.half_width
		check(farm._walkable(p.position + Vector2(-hw + 0.5, 0)) and not farm._walkable(p.position + Vector2(-hw - 0.6, 0)), "贴着左边的墙停在脚底框边上（脚底点离墙约半个框宽）")
	# 本来就卡在墙边（脚底框压着墙）时照样能走开
	var stuck := Vector2.INF
	for ty in range(4, Map.HEIGHT - 4):
		for x in range(64, Map.WIDTH * 16 - 64, 3):
			var q := Vector2(x, ty * 16 + 1)
			if stuck == Vector2.INF and farm._walkable(q) and not farm._walkable_body(q) and farm._walkable_body(q + Vector2(0, 6)) and farm._walkable_body(q + Vector2(0, 12)):
				stuck = q
	check(stuck != Vector2.INF, "农场上找得到脚底框压着墙的落脚点")
	if stuck != Vector2.INF:
		p.position = stuck
		for i in 10: farm._move_hero(Vector2(0, 1.25))
		check(p.position.y > stuck.y + 3.0, "脚底框压着墙的落脚点照样能走开")


func test_keys_kept_on_arrive() -> void:
	var press := func(code: int, down: bool):
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	press.call(KEY_D, true)
	farm.held_keys = {KEY_D: true, KEY_W: true, KEY_C: true}
	farm._arrive({"ok": true})
	check(farm.held_keys.has(KEY_D), "换图后还按着的方向键接着算")
	check(not farm.held_keys.has(KEY_W) and not farm.held_keys.has(KEY_C), "已经松开的键、用工具键清掉")
	press.call(KEY_D, false)
	farm.held_keys = {}


func test_tool_buffer() -> void:
	var p = farm.player
	farm.mouse_target = false
	p.position = Vector2(30 * 16 + 8, 30 * 16 + 8)
	p.facing = Vector2.DOWN
	farm._hold_item("axe")
	farm._sync_held(true)
	farm._use_pressed()
	check(p.action == "axe", "按下就挥")
	farm._use_pressed()  # 挥的过程中轻点一下（马上松开）
	farm._select_slot(farm.hotbar_index + 1)  # 挥的过程中换格
	var restarts := 0
	var was: String = p.action
	for i in 80:
		farm._advance_hero(0.02)
		var ended: bool = was != "" and p.action == ""
		farm._tick_swing(0.02)
		if ended and p.action != "": restarts += 1
		was = p.action
	check(restarts == 1, "挥的过程中轻点，播完补挥一下（只补一下）：%d" % restarts)
	check(farm._slot_pending == -1, "挥的过程中换格，播完换上")
	farm.finish_hero_action()


func test_stick_sectors() -> void:
	var b := InputBindings.new()
	var push := func(x: float, y: float) -> Dictionary:
		var on := {}
		for axis_value in [[JOY_AXIS_LEFT_X, x], [JOY_AXIS_LEFT_Y, y]]:
			var e := InputEventJoypadMotion.new()
			e.axis = axis_value[0]
			e.axis_value = axis_value[1]
			b.pad_codes(e)
		for code in b._axis_on: on[code] = true
		return on
	var right := InputBindings.ax(JOY_AXIS_LEFT_X, 1)
	var down := InputBindings.ax(JOY_AXIS_LEFT_Y, 1)
	var on: Dictionary = push.call(0.42, 0.42)
	check(on.has(right) and on.has(down), "轻推约六成斜着推也能走（原来两轴各过 0.5 才走）")
	on = push.call(0.97, 0.26)
	check(on.has(right) and not on.has(down), "推 15°（离正右不到 22.5°）只算正右")
	on = push.call(0.2, 0.2)
	check(on.is_empty(), "推得很轻不算")


## 地图缩放和统一速度（2026-11-16 用户定）：速度一套（跑 75、走 30），不跟镜头变；缩放 75%～200%，
## Ctrl+滚轮（_change_zoom）和设置项 view_scale 联动、存起来；设置页滑块改值就生效；旧设置里的 view_preset 不认。
func test_view_presets() -> void:
	check(is_equal_approx(farm._move_speed(false), 75.0) and is_equal_approx(farm._move_speed(true), 30.0), "跑 75、走 30（约 4.7、1.9 格/秒）")
	farm._set_zoom(farm.DEFAULT_ZOOM)
	farm._change_zoom(1)
	check(is_equal_approx(float(farm.settings.get_value("view_scale")), 1.25), "Ctrl+滚轮放大一档，设置里的缩放跟着变成 125%%：%s" % [farm.settings.get_value("view_scale")])
	check(is_equal_approx(farm._move_speed(false), 75.0), "放大以后速度不变")
	farm.set_option("view_scale", 2.0)
	check(is_equal_approx(farm.view_zoom, farm.MAX_ZOOM), "设置调到 200%，镜头到最大")
	farm.set_option("view_scale", 0.5)
	check(is_equal_approx(float(farm.settings.get_value("view_scale")), 0.75) and is_equal_approx(farm.view_zoom, farm.MIN_ZOOM), "低于 75% 按 75% 算")
	farm.set_option("view_scale", 1.07)
	check(is_equal_approx(float(farm.settings.get_value("view_scale")), 1.05), "滑块按 5% 一档")
	check(farm.settings.set_value("view_preset", "B") == null, "旧的 view_preset 设置项不认")
	# 存盘、重读恢复
	farm._set_zoom(farm.DEFAULT_ZOOM)
	farm._change_zoom(1)
	var c := ConfigFile.new()
	c.load(farm.save_root + "settings.cfg")
	check(is_equal_approx(float(c.get_value("display", "view_scale", 0.0)), 1.25), "Ctrl+滚轮调的缩放写进了设置文件")
	farm.view_zoom = farm.DEFAULT_ZOOM
	farm._load_settings()
	check(is_equal_approx(farm.view_zoom, farm.DEFAULT_ZOOM * 1.25), "重新读设置后缩放恢复成 125%")
	# 全图里按放大：只退出全图，不改记住的缩放
	farm.overview = true
	farm._change_zoom(1)
	check(not farm.overview and is_equal_approx(float(farm.settings.get_value("view_scale")), 1.25), "全图里按放大只退出全图，缩放还是 125%")
	# 设置页的滑块：在、不吃滚轮、改值就生效
	farm.show_menu("settings")
	var slider = farm.modal.find_child("view_scale_slider", true, false) if is_instance_valid(farm.modal) else null
	check(slider is HSlider and not slider.scrollable and is_equal_approx(slider.value, 1.25), "设置页“画面”有缩放滑块，值是现在的缩放，滚轮不改它")
	if slider != null:
		slider.value = 1.5
		check(is_equal_approx(farm.view_zoom, farm.DEFAULT_ZOOM * 1.5) and is_instance_valid(slider) and slider.is_inside_tree(), "拖滑块到 150% 马上生效，设置页不重画（滑块还在）")
		# 手柄：焦点在滑块上按住右，连发时接着调值，不把焦点挪走
		farm.FocusNav.focus(slider)
		farm._pad_ui("move_right")
		farm.pad_nav.wait = -0.01
		farm._pad_nav_repeat(0.0)
		check(is_equal_approx(slider.value, 1.6) and farm.FocusNav.current(farm.modal) == slider, "手柄在滑块上按住右：连续调值，焦点不跳走（%s）" % slider.value)
		farm.pad_nav = {}
	farm._close_modal()
	farm.set_option("view_scale", 1.0)
	check(is_equal_approx(farm.view_zoom, farm.DEFAULT_ZOOM), "回到 100%")
	# 步频跟着新速度：慢走每秒约 2.5 步（一圈两步），跑每秒约 3.6 步
	var walk_steps: float = farm._move_speed(true) / farm.player.WALK_STRIDE * 2.0
	var run_steps: float = farm._move_speed(false) / farm.player.RUN_STRIDE * 2.0
	check(walk_steps > 2.2 and walk_steps < 3.0 and run_steps > 3.0 and run_steps < 4.5, "慢走每秒 %.1f 步、跑每秒 %.1f 步（不像慢放、不像小碎步）" % [walk_steps, run_steps])
	# 累倒（移动倍率 0.3）用走路图
	var keep = farm.state.get("movement_multiplier", 1.0)
	farm.state["movement_multiplier"] = 0.3
	check(not farm._running(), "累倒时用走路图和走路脚步声")
	farm.state["movement_multiplier"] = keep
	check(farm._running(), "平时不按走路键是跑")
	# 整年试玩器估走路时间用的速度和表一致
	var Bot = load("res://tools/qa/year_bot/bot_player.gd")
	check(is_equal_approx(float(Bot.WALK_SPEED), farm._move_speed(false)), "整年试玩器的赶路速度和表里的跑速一致")


## 农场以外的图上拿工具也有目标格的框（清单第 15 条）。
func test_aim_frame_everywhere() -> void:
	farm.session._area = "shop_street"
	farm.session.player_position = Vector2(640, 700)
	farm.player.position = Vector2(640, 700)
	farm._arrive({"ok": true})
	farm._hold_item("axe")
	farm._sync_held(true)
	farm.mouse_target = false
	farm._update_camera()
	check(farm.aim_target != null and farm.aim_target.visible and farm.aim_target.get_parent() == farm.tile_maps.get("shop_street"), "商店街拿斧头画目标格的框")
	farm._select_slot(11)  # 开局最后一格是空的
	farm._update_camera()
	check(farm.tool < 0 and not farm.aim_target.visible, "空手不画框")
	farm.session._area = "farm"
	farm._arrive({"ok": true})


## 对着空地右键（2026-11-16 用户试玩：右键卡好一会儿；用户：“对着空气按右键是没有反应的”）：不弹提示、不开窗口、不换图，
## 一帧内处理完。原来每次都走 session.honey_tree_near，把 22 张图的树全算一遍、每格深拷贝一次农场物件表，要两秒多。
func test_right_click_empty() -> void:
	var empty := Vector2i(-1, -1)
	for y in range(20, 60):
		for x in range(10, 70):
			var t := Vector2i(x, y)
			if empty.x >= 0 or not Map.cultivable(t, farm.cleared): continue
			var ok := true
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if not Map.cultivable(t + Vector2i(dx, dy), farm.cleared): ok = false
			if ok and not Map.near_home(Map.tile_center(t), farm.cleared): empty = t
	check(empty.x >= 0, "农场上找得到一块空地")
	farm.session._area = "farm"
	farm.session.player_position = Map.tile_center(empty)
	farm.player.position = Map.tile_center(empty)
	farm._arrive({"ok": true})
	farm._select_slot(11)
	farm.message = ""
	farm.context_action()  # 先跑一次，排除第一次读表
	var t0 := Time.get_ticks_usec()
	for i in 5: farm.context_action()
	var ms := (Time.get_ticks_usec() - t0) / 5000.0
	check(ms < 16.0, "空地右键一次一帧内处理完（%.2f 毫秒）" % ms)
	check(farm.message == "" and not is_instance_valid(farm.modal) and farm.area == "farm", "空地右键没有反应：不弹提示、不开窗口、不换图（提示：%s）" % farm.message)
	t0 = Time.get_ticks_usec()
	farm.session.honey_tree_near("farm", farm.player.position)
	check((Time.get_ticks_usec() - t0) / 1000.0 < 16.0, "找身边的树不再把全部地图算一遍")
