extends SceneTree
## 和村民互动的演示录像（2026-11-16，用户：“你点击村民的话，直接就对话了。然后送礼的话，就是举着物品跟村民对话。
## ……在村民这个对话的界面上添加一个……斗虫的标志，点一下就可以邀请斗虫了。”）：
## 走到一位村民跟前 → 手上拿着锄头按互动键：直接对话 → 换成芜菁再按：送礼 → 再按：对话，鼠标移到右上角斗虫图标上（悬停说明）、
## 点一下进切磋面板 → 点“开始切磋”进斗虫。全程是真的键盘、鼠标事件，走游戏自己的输入。
## 夹具（只为录像）：背包里放 5 个芜菁和捕虫网、先在野外捉成虫、打开全部解锁（村民斗虫本来要修好断阶参道）。
## 不挑惊蛰宫里的村民（第一次进去会演主线过场）。
## 用法：Godot_console --path . --rendering-method gl_compatibility --resolution 1280x720 --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_npc_talk.gd

var farm
const Map = preload("res://runtime/clear_farm_map.gd")
const Names = preload("res://runtime/item_names.gd")
const Session = preload("res://runtime/game_session.gd")


func _initialize() -> void:
	call_deferred("_start")


func _wait(n: int) -> void:
	for i in n:
		if is_instance_valid(farm): farm.focused = true  # 窗口在屏幕外会失焦暂停
		await process_frame


func _key(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(2)


## 控件中心在窗口里的位置（鼠标事件用窗口坐标）。
func _window_point(c: Control) -> Vector2:
	return c.get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))


func _mouse_to(at: Vector2, frames: int = 18) -> void:
	var from: Vector2 = root.get_mouse_position() * root.get_final_transform().get_scale()
	for i in frames:
		var e := InputEventMouseMotion.new()
		e.position = from.lerp(at, float(i + 1) / frames)
		e.global_position = e.position
		Input.parse_input_event(e)
		await _wait(1)


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await _wait(3)


## 参数 page：只演示翻页。现有村民台词最长 43 字（两行），聊天里不会翻页；这里用一句演示长句（不是游戏里的台词），按互动键翻两页再关。
func _page_demo() -> void:
	var who: String = ""
	for c in farm.characters:  # 户外、不在惊蛰宫（第一次进去会演主线过场）
		if who == "" and c.available and not c.get("walking", false) and str(c.area) != "misake" and not str(c.area).begins_with("room_"): who = str(c.id)
	var c: Dictionary = farm._character(who)
	farm.session._area = str(c.area)
	farm.session.player_position = Vector2(c.position[0], c.position[1]) + Vector2(0, 24)
	farm.player.position = farm.session.player_position
	farm._arrive({"ok": true})
	farm._sync_view(true)
	await _wait(60)
	var long := "（演示用长句，不是游戏里的台词）这一句故意写得很长，用来看对话框怎么翻页：一页放三行，字一个个出；出完了右下角的小箭头在闪，按互动键翻到下一页，最后一页出完再按才关上。翻页时可以先按一下把这一页补全，再按一下翻页。"
	farm._show_dialogue(who, {"text": long, "gain": 0}, false)
	print("NPC 演示长句 %d 页" % farm._dialogue_pages.size())
	await _wait(110)
	for i in farm._dialogue_pages.size():
		await _key(KEY_X)
		await _wait(100)
	print("NPC 演示翻页后窗口：%s" % farm.modal_kind)
	farm.queue_free()
	await _wait(2)
	quit(0)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_npc_talk/"
	root.add_child(farm)
	await _wait(3)
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	farm.set_option("view_scale", 1.0)
	farm.set_insect_look("real")
	farm._close_modal()
	if "page" in OS.get_cmdline_user_args():
		farm.session.advance_time(240.0, false)
		farm._sync_view(true)
		farm._update_npcs()
		await _page_demo()
		return
	Session.unlock_all = true
	var s = farm.session
	# 背包里放芜菁
	var doc = JSON.parse_string(s.ledger.to_json())
	var slots: Array = doc.state.slots.filter(func(slot): return slot != null)
	slots.append({"id": str(Names.id("芜菁")), "quantity": 5, "quality": 0})
	if not slots.any(func(slot): return str(slot.id) == "net"): slots.append({"id": "net", "quantity": 1, "quality": 0})
	doc.state.slots = slots
	var candidate = s._ledger()
	candidate.load_json(JSON.stringify(doc))
	s.ledger = candidate
	# 捉一只成虫（斗虫要用）
	var bugs := []
	for point in s.view().capture_points:
		if bugs.size() >= 4 or not point.available: continue
		s._area = str(point.area)
		s.set_player_position(Map.capture_spot(point.id))
		var got = s.command("capture", {"point_id": point.id})
		if got.get("ok", false) and got.result.has("insect_id") and s._snapshot().insects.bugs[got.result.insect_id].adult: bugs.append(str(got.result.insect_id))
	print("NPC 捉到的成虫：", bugs)
	s.advance_time(240.0 - float(int(s.view().get("minute", 360)) - 360), false)
	farm._sync_view(true)
	farm._update_npcs()
	# 挑一位醒着、站着不走、这周条件合得上的村民，优先在户外
	var who := ""
	for outdoors in [true, false]:
		for c in farm.characters:
			if who != "" or not c.available or c.get("walking", false) or str(c.area) == "misake" or str(c.area).begins_with("room_") == outdoors: continue
			if not bugs.is_empty() and s.duel_status(str(c.id)).get("eligible", []).is_empty(): continue
			if str(s.Village.person(str(c.id)).get("wishes", {}).get("1", {}).get("kind", "")) != "talk": continue  # 1 心心愿是商量：说完话框上方出回答选项
			# 身边有店铺交易点的（店主在摊位上）按互动键是开店，不挑
			var spot := Vector2(c.position[0], c.position[1])
			if Map.SITES.values().any(func(site): return str(site.area) == str(c.area) and Map.site_position(str(Map.SITES.find_key(site))).distance_to(spot) < 80.0): continue
			who = str(c.id)
	if who == "":
		print("NPC 没找到合适的村民")
		quit(1)
		return
	var c: Dictionary = farm._character(who)
	var here := Vector2(c.position[0], c.position[1])
	var from := here
	var dir := Vector2.ZERO
	for step in [Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)]:
		s._area = str(c.area)
		s.set_player_position(here + step * 64.0)
		if dir == Vector2.ZERO and s.player_position.is_equal_approx(here + step * 64.0):
			from = here + step * 64.0
			dir = -step
	s._area = str(c.area)
	s.player_position = from
	farm.player.position = from
	farm._arrive({"ok": true})
	farm._sync_view(true)
	print("NPC 村民：%s 在 %s，从 %s 走过去" % [str(c.name), str(c.area), str(from)])
	# 好感放到 1 心（录像夹具）：1 心的心愿开了，聊天会说心愿开口的话，说完框上方出回答选项
	var sdoc = JSON.parse_string(s.ledger.to_json())
	sdoc.state.domains.game.social.npcs[who]["points"] = 100
	var sled = s._ledger()
	sled.load_json(JSON.stringify(sdoc))
	s.ledger = sled
	farm._sync_view(true)
	farm._hold_item("hoe")
	farm._sync_held(true)
	await _wait(20)
	# 走到跟前
	var walk_key: int = {Vector2.UP: KEY_W, Vector2.DOWN: KEY_S, Vector2.LEFT: KEY_A, Vector2.RIGHT: KEY_D}.get(dir, KEY_W)
	farm.held_keys[walk_key] = true
	for i in 120:
		if farm._nearby_npc() == who and farm.player.position.distance_to(here) < 26.0: break
		await _wait(1)
	farm.held_keys.clear()
	await _wait(25)
	print("NPC 走到了：离村民 %.0f，跟前的人 %s，窗口 %s，提示 %s" % [farm.player.position.distance_to(here), farm._nearby_npc(), farm.modal_kind, str(farm.message)])
	# 一、拿着锄头按互动键：直接对话；有第二页就按互动键翻页，最后一页出完框上方出选项
	await _key(KEY_X)
	await _wait(14)
	await _key(KEY_X)  # 字还在一个个出：按互动键先补全这一页（选项随后亮出来）
	await _wait(46)
	print("NPC 对话页数 %d" % farm._dialogue_pages.size())
	for page in farm._dialogue_pages.size() - 1:
		await _key(KEY_X)  # 这一页出完了：翻页
		await _wait(55)
	await _wait(25)
	print("NPC 话后选项 %d 个" % farm.dialogue_buttons().filter(func(b): return b.is_visible_in_tree()).size())
	print("NPC 第一段（拿着锄头按互动键）：窗口 %s，斗虫图标 %s" % [farm.modal_kind, str(is_instance_valid(farm.modal) and farm.modal.find_child("duel_invite", true, false) != null)])
	if "shot" in OS.get_cmdline_user_args(): root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://.test_runs/feel/dlg_shot.png"))
	await _key(KEY_X)
	await _wait(20)
	# 二、换成芜菁再按：送礼
	var turnip := str(Names.id("芜菁"))
	farm._hold_item(turnip)
	farm._sync_held(true)
	await _wait(20)
	var had: int = farm._quantity(turnip)
	await _key(KEY_X)
	await _wait(80)
	print("NPC 第二段（举着芜菁按互动键）：窗口 %s，芜菁 %d → %d" % [farm.modal_kind, had, farm._quantity(turnip)])
	await _key(KEY_X)
	await _wait(20)
	# 三、再按：对话；鼠标移到斗虫图标上，点一下进切磋面板，再点“开始切磋”
	await _key(KEY_X)
	await _wait(55)
	var icon = farm.modal.find_child("duel_invite", true, false) if is_instance_valid(farm.modal) else null
	if icon == null:
		print("NPC 第三段：没有斗虫图标（窗口 %s）" % farm.modal_kind)
	else:
		print("NPC 第三段：斗虫图标提示“%s”" % icon.tooltip_text)
		await _mouse_to(_window_point(icon))
		await _wait(40)
		await _click(_window_point(icon))
		await _wait(45)
		print("NPC 点了斗虫图标：窗口 %s" % farm.modal_kind)
		var go = null
		if is_instance_valid(farm.modal_body):
			for n in farm.modal_body.get_children():
				if n is Button and str(n.text).begins_with("开始切磋"): go = n
		if go != null:
			await _mouse_to(_window_point(go))
			await _wait(25)
			await _click(_window_point(go))
			await _wait(90)
			print("NPC 点了开始切磋：斗虫场次 %s" % ("开了" if str(farm.battle_id) != "" else "没开"))
		else:
			print("NPC 切磋面板里没有“开始切磋”（虫不合条件）")
			await _wait(60)
	Session.unlock_all = false
	farm.queue_free()
	await _wait(2)
	quit(0)
