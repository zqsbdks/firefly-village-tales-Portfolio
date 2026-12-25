extends "res://tools/art/insect_motion/record_match_flow.gd"
## 录图形化切磋面板（2026-11-16 用户：邀请斗虫的界面全是文字太简陋）：真实键鼠走一遍
## 对话框 → 点右上角斗虫图标 → 切磋面板（鼠标停在虫卡、灰卡上看提示，方向键在卡之间挪）→ 点“开始切磋” → 摇签。
## 备存档沿用 record_match_flow.gd 的 prepare，再多放几只虫，好让面板上有合条件和不合条件的卡。
## 用法同 record_match_flow.gd，脚本换成本文件；加 -- shot=<png 路径> 时在面板开好后存一张截图。

const MORE := [["独角仙", 6], ["古马陆", 7], ["七星瓢虫", 4]]


func flow() -> void:
	seed(20261116)
	root.size = Vector2i(1280, 720)
	farm = FlowFarm.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://duel_panel_record/"
	root.add_child(farm)
	farm.set_process(false)
	farm.start_new_game()
	StartKit.give_old(farm.session)
	var who := prepare()
	if who.is_empty():
		note("没备好存档，不录")
		quit(1); return
	note("多放的虫：%d 只" % give_more(farm.session).size())
	farm._apply_area()
	farm._sync_view()
	farm.focused = true
	farm._close_modal()
	farm._hold_item("hoe")
	farm._sync_held(true)
	var top := CanvasLayer.new(); top.layer = 120; root.add_child(top)
	pointer = Sprite2D.new(); pointer.centered = false
	pointer.texture = UiSkinLib.tex("ur_cursor"); pointer.scale = Vector2(0.085, 0.085)
	pointer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pointer.position = Vector2(450, 260)
	top.add_child(pointer)
	farm.set_process(true)
	process_frame.connect(func():
		if is_instance_valid(farm): farm.focused = true
		if root.size != Vector2i(1280, 720):
			root.size = Vector2i(1280, 720)
			root.position = Vector2i(-6000, -6000))
	await seconds(0.6)
	# 走到村民面前按互动键（同 record_match_flow.gd）。
	var target: Vector2 = who.at
	for step in 2:
		var dist: Vector2 = target - farm.session.player_position
		var along_x: bool = absf(dist.x) > absf(dist.y)
		var far := absf(dist.x) if along_x else absf(dist.y)
		if far <= 18.0: continue
		var action := ("move_right" if dist.x > 0.0 else "move_left") if along_x else ("move_down" if dist.y > 0.0 else "move_up")
		var code := key_of(action)
		var from: Vector2 = farm.session.player_position
		key_event(code, true)
		await wait_for(func(): return farm.session.player_position.distance_to(from) >= far - 17.0, 2.0)
		key_event(code, false)
		await frames(4)
	await press(key_of("interact"))
	if not await wait_for(func(): return duel_icon() != null, 3.0):
		note("互动键没打开对话，直接打开")
		farm.show_npc(str(who.id), true)
		await wait_for(func(): return duel_icon() != null, 3.0)
	await seconds(2.0)
	await click(duel_icon(), 0.8)
	if not await wait_for(func(): return farm.modal_kind == "duel", 1.5):
		note("没点到斗虫图标，直接打开切磋面板")
		farm.show_duel(str(who.id))
	await seconds(1.2)
	var st: Dictionary = farm.session.duel_status(str(who.id))
	note("面板：条件 %s，合条件 %d 只，不合 %d 只，原因 %s" % [str(st.rule), st.eligible.size(), st.blocked.size(), str(st.get("why", {}))])
	for arg in OS.get_cmdline_user_args():
		if str(arg).begins_with("shot="):
			await seconds(0.6)
			root.get_texture().get_image().save_png(str(arg).trim_prefix("shot="))
			note("截图存好")
	var cards: Array = farm.modal.find_child("DuelCards", true, false).get_children() if is_instance_valid(farm.modal) else []
	# 鼠标停在几项上：难度签、第一张能上的卡、第一张灰卡。
	var tier: Control = farm.modal.find_child("DuelTier", true, false)
	await hover(tier, 1.0)
	for c in cards:
		if not c.disabled:
			await hover(c, 1.0); break
	for c in cards:
		if c.disabled:
			await hover(c, 1.4); break
	# 键盘：方向键在卡和按钮之间挪几下。
	for code in [KEY_RIGHT, KEY_RIGHT, KEY_DOWN]:
		await press(code)
		await seconds(0.45)
	var go: Button = farm.modal.find_child("DuelStart", true, false) if is_instance_valid(farm.modal) else null
	await click(go, 0.5)
	if not await wait_for(func(): return farm.match_active, 2.0):
		note("没点到开始切磋：" + str(farm.message))
	await seconds(2.5)
	note("结束")
	quit(0)


## 多放几只虫（同测试基类 give_bugs，编号段错开 prepare 用过的 900 起）。
func give_more(s) -> Array:
	var doc = JSON.parse_string(s.ledger.to_json()); var st = doc.state.domains[s.NS]; var d = s._domains(st); var ids = []
	for i in MORE.size():
		var sp = str(s.InsectLife.Catalog.species_id(str(MORE[i][0])))
		if sp == "": note("没有这种虫：" + str(MORE[i][0])); continue
		var got = s._dojo_prize_bug(st, d, "dojo_1", sp, int(MORE[i][1]), int(s.view().day), 950 + i, false)
		if not got.is_empty(): ids.append(str(got.id))
	st.insects = d.insects.snapshot()
	var patched = s._ledger()
	if patched.load_json(JSON.stringify(doc)).get("ok", false): s.ledger = patched
	else: note("多放的虫没写进存档")
	return ids


## 光标滑到控件上停一会儿（看悬停效果和提示），不按。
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
