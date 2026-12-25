extends "res://tools/art/insect_motion/record_match_flow.gd"
## 录“引草和换打法”的一小段（2026-11-16 用户看完整场录像后问：换打法换完不知道换成了哪种；引草后虫脚下一团火像着火了）：
## 练习赛 → 派虫时选猛攻 → 开打前点“引草”（草从自己那一侧伸进来撩、脚边淡黄气流）→ 开打 → 打一会儿点“换打法”，
## 打法签里现在那种标着“当前”，点另一种 → 状态栏上的打法小签翻过来、按钮写着换成了哪种 → 打完看战报。
## 走真实界面、发真实的键盘鼠标事件（复用 record_match_flow.gd 的那一套）；练习赛是直接开的。用法和它一样，把脚本名换成这个。
## 2026-11-16 换打法改成按钮列左边横着展开一排打法卡（用户：弹出来的选项把别的按钮遮住了）：这只虫练了猛攻、稳守、游击、缠斗四种，
## 点“换打法”→ 一排卡展开 → 光标在几张上停一停 → 点稳守 → 生效。第一次斗虫的短教程先标成看过（这一段只录换打法）。
## 换打法那一刻的帧号打在输出里（“换打法开始于第 N 帧”），好剪出那十几秒。


func flow() -> void:
	seed(20261116)
	root.size = Vector2i(1280, 720)
	farm = FlowFarm.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://tactic_switch_record/" # 先设再进场景：设置（窗口大小之类）读这个目录的，不读也不改玩家自己的
	root.add_child(farm)
	# 游戏的画面设置会把窗口改成设置里的大小并挪到屏幕正中：录像要 1280×720、留在屏幕外。
	process_frame.connect(func():
		if root.size != Vector2i(1280, 720):
			root.size = Vector2i(1280, 720)
			root.position = Vector2i(-6000, -6000))
	farm.set_process(false)
	farm.start_new_game()
	StartKit.give_old(farm.session)
	var s = farm.session
	var bug := one_insect(s)
	if bug == "":
		note("没抓到虫，不录")
		quit(1); return
	give_styles(s, [bug]) # 先按共用的办法写一遍，下面换成四种都练过
	var doc: Dictionary = JSON.parse_string(s.ledger.to_json())
	doc.state.domains[s.NS]["insect_training"][bug]["styles"] = {"assault": 24, "guard": 9, "skirmish": 16, "grapple": 12}
	var patched = s._ledger()
	if patched.load_json(JSON.stringify(doc)).get("ok", false): s.ledger = patched
	farm.guide.seen["battle_first"] = true # 第一次斗虫的短教程这一段不录
	home(s)
	farm._apply_area()
	farm._sync_view()
	farm.focused = true
	farm._close_modal()
	var top := CanvasLayer.new(); top.layer = 120; root.add_child(top)
	pointer = Sprite2D.new(); pointer.centered = false
	pointer.texture = UiSkinLib.tex("ur_cursor"); pointer.scale = Vector2(0.085, 0.085)
	pointer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pointer.position = Vector2(450, 260)
	top.add_child(pointer)
	farm.set_process(true)
	process_frame.connect(func(): if is_instance_valid(farm): farm.focused = true)
	await seconds(1.0)
	farm.start_match("practice")
	if not await wait_for(func(): return farm.battle_canvas is ShowScript and farm.match_active, 2.0):
		note("练习赛没开起来：" + str(farm.message))
		quit(1); return
	var show = farm.battle_canvas
	await wait_for(func(): return not show.lots.active(), 6.0)
	await seconds(1.0)
	# 派虫：选这只，下到打法那排选猛攻，回车派上台。
	await press(KEY_RIGHT)
	await seconds(0.6)
	await press(KEY_DOWN)
	await seconds(0.4)
	await press(KEY_RIGHT)
	await seconds(1.0)
	await press(KEY_ENTER)
	await wait_for(func(): return farm.battle_canvas is ShowScript and farm.battle_canvas.phase in ["prefight", "fight"], 4.0)
	show = farm.battle_canvas
	await wait_for(func(): return not show.cutscene.active(), 5.0)
	await seconds(1.0)
	# 开打前引草：草伸进来撩，脚边淡黄气流。
	if show.phase == "prefight":
		await click(show._buttons.grass)
		await seconds(2.6)
		await press(KEY_ENTER)
	await wait_for(func(): return show.phase == "fight", 2.0)
	note("开打，我方打法：%s，对方：%s" % [str(show._tactic_of(0, show.state.actors[0]).name), str(show._tactic_of(1, show.state.actors[1]).name)])
	await seconds(6.0)
	# 换打法：点按钮，按钮列左边横着展开一排打法卡（现在那种描金边、标“当前”），光标在几张上停一停，点稳守。
	if show.phase == "fight":
		note("换打法开始于第 %d 帧" % Engine.get_frames_drawn())
		await click(show._buttons.switch)
		await seconds(1.4)
		var chips: Array = show._dyn.filter(func(b): return is_instance_valid(b) and b.has_meta("tactic") and not b.disabled)
		note("能换的打法卡 %d 张" % chips.size())
		for c in chips:
			if str(c.get_meta("tactic")) != "guard": await hover(c, 0.9)
		var pick: Array = chips.filter(func(c): return str(c.get_meta("tactic")) == "guard")
		if not pick.is_empty(): await click(pick[0], 0.6)
		await seconds(0.3)
		if show.phase == "fight": note("换完，我方打法：%s，按钮：%s" % [str(show._tactic_of(0, show.state.actors[0]).name), str(show._buttons.switch.text)])
	await seconds(5.0)
	# 后面翻倒了、累了就再引一次草（翻身、回气），然后加速打完。
	var used := false
	for k in 12 * FPS:
		if show.phase != "fight": break
		if not used and k % 15 == 0 and show._grass_kind() != "" and not show._buttons.grass.disabled:
			used = true
			note("再引一次草：" + show._grass_kind())
			await click(show._buttons.grass)
		await process_frame
	for k in 2:
		if show.phase == "fight": await press(key_of("use_tool"))
		await seconds(0.3)
	await wait_for(func(): return not is_instance_valid(show) or show.phase == "report", 80.0)
	farm.set_battle_speed(1)
	await seconds(3.5)
	await press(KEY_ENTER)
	await seconds(2.0)
	farm.queue_free()
	await process_frame
	quit(0)


## 光标滑到这个控件正中停一会儿（不按）：鼠标停上去那张卡会往上浮。
func hover(control: Control, linger: float) -> void:
	if not is_instance_valid(control): return
	var spot: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	var to_window: Transform2D = root.get_final_transform()
	var from := pointer.position
	for k in 12:
		var u := float(k + 1) / 12.0
		pointer.position = from.lerp(spot, 1.0 - (1.0 - u) * (1.0 - u))
		var move := InputEventMouseMotion.new()
		move.position = to_window * pointer.position; move.global_position = move.position
		Input.parse_input_event(move)
		await process_frame
	await seconds(linger)
