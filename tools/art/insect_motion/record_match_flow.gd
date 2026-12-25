extends "res://tests/clear_farm/test_clear_farm_battle_ai.gd"
## 从真实游戏流程录一整场斗虫（2026-11-16 用户：之前的录像只录了打斗，“开始斗虫之前选哪只虫上场、决定先后顺序”的画面没有）。
## 走的是 farm.gd 的真实界面（2026-11-16 村民互动改成直接对话以后的入口）：人走到村民面前按互动键 → 对话框
## → 点对话框右上角的斗虫图标 → 切磋面板点“开始切磋” → 摇签 → 派虫（键盘选虫、选打法、回车派上台）→ 对决画面
## → 开打前引草、开打 → 第一次斗虫的短教程（引草、换打法、收虫、认输各一张便签，一条条看；一条用鼠标点、其余按确认键）
## → 打（中间换一次打法，累了、翻倒了再引一次草）→ 回放、战报 → 对方还有虫就派下一只 …… → 整场结算。
## 存档是新开的，所以这是这个存档的第一次斗虫，开打时会出短教程。
## 程序只做两件事：开局前备好存档（放进络新妇、蜈蚣各一只并取名字、练打法、打开村民斗虫；络新妇会织网减速、剧毒针上毒，
## 真打起来虫身上看得到状态效果），录的时候发真实的键盘、鼠标事件（Input.parse_input_event），画面上加一支笔尖当鼠标光标
## （真实窗口在屏幕外，系统光标录不进去）。
## 用法（真实窗口放在屏幕外，带声音；写 .avi 再用 ffmpeg 压成 mp4）：
##   Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##     --write-movie <目录>/flow.avi --fixed-fps 30 --script res://tools/art/insect_motion/record_match_flow.gd [-- speed2]
## 加 speed2：每一对开打 30 秒后按倍速键换到 2 倍（也是真实按键），整段短一些。不加 --write-movie 时只在屏幕外跑一遍检查流程。
const ShowScript = preload("res://ui/battle/battle_show.gd")
const UiSkinLib = preload("res://ui/components/ui_skin.gd")
const FPS := 30

class FlowFarm extends "res://ui/clear_farm/farm.gd":
	pass

var farm
var pointer: Sprite2D
var speed2 := false


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	speed2 = "speed2" in OS.get_cmdline_user_args()
	call_deferred("flow")


func note(text: String) -> void:
	print("录像：", text)


func frames(n: int) -> void:
	for k in n: await process_frame


func seconds(t: float) -> void:
	await frames(int(round(t * FPS)))


## 等到条件成立，最多等 limit 秒；返回等到了没有。
func wait_for(cond: Callable, limit: float) -> bool:
	for k in int(limit * FPS):
		if cond.call(): return true
		await process_frame
	return cond.call()


func key_event(code: int, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code; e.keycode = code; e.pressed = pressed
	Input.parse_input_event(e)


func press(code: int, hold: float = 0.1) -> void:
	key_event(code, true)
	await seconds(hold)
	key_event(code, false)
	await frames(2)


func key_of(action: String) -> int:
	var keys: Array = farm.binds.keys.get(action, [])
	return int(keys[0]) if not keys.is_empty() else 0


## 光标滑到画面上这一点（画面坐标），按一下左键。
func tap(spot: Vector2) -> void:
	var to_window: Transform2D = root.get_final_transform()
	var from := pointer.position
	for k in 12:
		var u := float(k + 1) / 12.0
		pointer.position = from.lerp(spot, 1.0 - (1.0 - u) * (1.0 - u))
		var move := InputEventMouseMotion.new()
		move.position = to_window * pointer.position; move.global_position = move.position
		Input.parse_input_event(move)
		await process_frame
	await frames(6)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down; b.position = to_window * spot; b.global_position = b.position
		Input.parse_input_event(b)
		await frames(3)


## 第一次斗虫的短教程：每张便签看 3 秒多；第二张用鼠标点便签，其余按确认键。
func read_coach(show) -> void:
	var n := 0
	while show.coach.active() and n < 8:
		note("教程第 %d 张：讲%s" % [n + 1, show.coach.current()])
		await seconds(3.4)
		if n == 1:
			var on_note: Vector2 = show.get_global_transform_with_canvas() * show.coach.note_rect().get_center()
			await tap(on_note)
		else:
			await press(KEY_ENTER)
		await seconds(0.3)
		n += 1
	note("教程看完了" if not show.coach.active() else "教程还没看完")


## 光标滑到这个控件正中，按一下左键。linger：滑到以后先停几秒再按（看得到悬停的提示）。
func click(control: Control, linger: float = 0.0) -> void:
	if not is_instance_valid(control): return
	# 游戏把画面按 640×360 画再整倍放大到窗口：光标（画在画面里）用画面坐标，鼠标事件用窗口坐标。
	var spot: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	var to_window: Transform2D = root.get_final_transform()
	var to: Vector2 = to_window * spot
	var from := pointer.position
	for k in 12:
		var u := float(k + 1) / 12.0
		pointer.position = from.lerp(spot, 1.0 - (1.0 - u) * (1.0 - u))
		var move := InputEventMouseMotion.new()
		move.position = to_window * pointer.position; move.global_position = move.position
		Input.parse_input_event(move)
		await process_frame
	await frames(6)
	if linger > 0.0: await seconds(linger)
	if not is_instance_valid(control): return
	var hit := [false]
	var mark := func(): hit[0] = true
	if control is BaseButton: control.pressed.connect(mark)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down; b.position = to; b.global_position = to
		Input.parse_input_event(b)
		await frames(3)
	if is_instance_valid(control) and control is BaseButton:
		control.pressed.disconnect(mark)
		if not hit[0]:
			note("鼠标事件没点中“%s”（光标在 %s），直接按下这个按钮" % [str(control.get("text")), str(to)])
			control.pressed.emit()
			await frames(2)


func modal_button(text: String, under: Node = null) -> Button:
	if under == null:
		if not is_instance_valid(farm.modal): return null
		under = farm.modal
	for child in under.get_children():
		if child is Button and str(child.text) == text and child.is_visible_in_tree() and not child.disabled: return child
		var deeper := modal_button(text, child)
		if deeper != null: return deeper
	return null


## 在一个字典里一层层找带这个键的那一层。
func holder_of(data: Variant, key: String) -> Variant:
	if data is Dictionary:
		if data.has(key): return data
		for k in data:
			var found = holder_of(data[k], key)
			if found != null: return found
	return null


## 给几只虫各记一种练过的打法（家里要摆对应的器材才能练，录像不演这一段）：直接往账本里写熟练度，和 give_bugs 放虫是同一个办法
## （放进来的虫不是正常得来的，走存档读回会被来源核对拦下）。
func give_styles(s, bugs: Array) -> void:
	var doc: Dictionary = JSON.parse_string(s.ledger.to_json())
	var st: Dictionary = doc.state.domains[s.NS]
	var book: Dictionary = st.get("insect_training", {})
	var day := int(s.view().get("day", 1))
	var plan := [{"assault": 24, "guard": 9}, {"skirmish": 16}, {"guard": 20, "grapple": 12}]
	for k in bugs.size(): book[bugs[k]] = {"day": maxi(1, day - 1), "styles": plan[k % plan.size()]}
	st["insect_training"] = book
	var patched = s._ledger()
	var ok: bool = patched.load_json(JSON.stringify(doc)).get("ok", false)
	if ok: s.ledger = patched
	note("打法写进账本：" + ("成了" if ok else "没成"))


const LEAD := [["络新妇", 8, "阿织"], ["蜈蚣", 8, "百足"]] ## 放进存档的虫：[虫种, 等级, 取的名字]。第一只是这场要派的。


## 备好存档：络新妇、蜈蚣各一只（取了名字、各练一种打法）、打开村民斗虫，找一位这周条件合得上、现在方便说话的村民，
## 把人放在他旁边几步远。先挑络新妇上得了场的、在户外的、对方只出一只的（一对打完就是整场）。
func prepare() -> Dictionary:
	var s = farm.session
	var bugs: Array = give_bugs(s, LEAD.map(func(row): return [row[0], row[1]]))
	note("放进存档的成虫 %d 只" % bugs.size())
	if bugs.is_empty(): return {}
	for k in bugs.size():
		var named: Dictionary = s.command("insect_name", {"insect_id": bugs[k], "name": str(LEAD[k][2])})
		note("给%s取名“%s”：%s" % [str(LEAD[k][0]), str(LEAD[k][2]), "成了" if named.get("ok", false) else "没成 " + str(named.get("error", ""))])
	give_styles(s, bugs)
	Session.unlock_all = true
	var pick := {}
	for attempt in 40:
		for c in s.view().characters:
			var st: Dictionary = s.duel_status(str(c.id))
			if st.is_empty() or st.get("done", false) or not c.get("available", false) or c.get("walking", false): continue
			var able: Array = bugs.filter(func(b): return b in st.eligible)
			if able.is_empty(): continue
			var outdoors: bool = not str(c.area).begins_with("room_") and str(c.area) != "home"
			var score := (8 if bugs[0] in st.eligible else 0) + (4 if outdoors else 0) + (2 if int(st.count) == 1 else 0)
			if pick.is_empty() or score > int(pick.score):
				pick = {"id": str(c.id), "name": str(c.name), "area": str(c.area), "at": Vector2(c.position[0], c.position[1]), "count": int(st.count), "able": able.size(), "rule": str(st.rule), "score": score, "lead": str(bugs[0]) if bugs[0] in st.eligible else str(able[0])}
		if not pick.is_empty() and int(pick.score) >= 14: break
		# 没有合适的：把钟往后拨一会儿再找（村民按时间表出门）。
		home(s)
		for k in 6: s.advance_time(10.0)
		if attempt < 39 and int(pick.get("score", 0)) < 12: pick = {}
	if pick.is_empty(): return {}
	note("现在 %s" % str(s.view().get("clock", s.view().get("time", ""))))
	note("找 %s 切磋：这周条件 %s，对方出 %d 只，我方能上 %d 只，在 %s（挑人得分 %d）" % [pick.name, pick.rule, pick.count, pick.able, pick.area, int(pick.score)])
	# 把人放在村民旁边两三格远、能走的地方（先试正下方，好往上走过去）。
	var target: Vector2 = pick.at
	var spots: Array = [Vector2(0, 44), Vector2(0, 30), Vector2(-44, 0), Vector2(44, 0), Vector2(0, -44)]
	for radius in [36.0, 24.0, 52.0]:
		for k in 16: spots.append(Vector2.from_angle(k * TAU / 16.0) * radius)
	for off in spots:
		goto(s, pick.area, target + off)
		if s.player_position.distance_to(target + off) < 1.0: break
	pick["from"] = s.player_position
	return pick


## 对话框右上角的斗虫图标（没有对话框、村民不能斗虫时是 null）。
func duel_icon() -> Control:
	if not is_instance_valid(farm.modal): return null
	return farm.modal.find_child("duel_invite", true, false) as Control


func flow() -> void:
	seed(20261116)
	root.size = Vector2i(1280, 720)
	farm = FlowFarm.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://battle_flow_record/" # 先设再进场景：设置（窗口大小之类）读这个目录的，不读也不改玩家自己的
	root.add_child(farm)
	farm.set_process(false)
	farm.start_new_game()
	StartKit.give_old(farm.session)
	var who := prepare()
	if who.is_empty():
		note("没备好存档（没抓到虫或没有合条件的村民），不录")
		quit(1); return
	farm._apply_area()
	farm._sync_view()
	farm.focused = true
	farm._close_modal()
	farm._hold_item("hoe") # 手上拿着工具：按互动键是说话（举着能送的东西是送礼）
	farm._sync_held(true)
	# 光标：真实窗口在屏幕外，系统光标录不进去，画一支笔尖代替。
	var top := CanvasLayer.new(); top.layer = 120; root.add_child(top)
	pointer = Sprite2D.new(); pointer.centered = false
	pointer.texture = UiSkinLib.tex("ur_cursor"); pointer.scale = Vector2(0.085, 0.085)
	pointer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pointer.position = Vector2(450, 260)
	top.add_child(pointer)
	farm.set_process(true)
	# 真实窗口在屏幕外、拿不到焦点，游戏会当成切到后台而暂停：录的时候一直当它在前台。
	# 游戏的画面设置会把窗口改成设置里的大小并挪到屏幕正中：录像要 1280×720、留在屏幕外。
	process_frame.connect(func():
		if is_instance_valid(farm): farm.focused = true
		if root.size != Vector2i(1280, 720):
			root.size = Vector2i(1280, 720)
			root.position = Vector2i(-6000, -6000))
	await seconds(1.5)
	# 一、走到村民面前，按互动键。
	var target: Vector2 = who.at
	for step in 2:
		var gap: Vector2 = target - farm.session.player_position
		var along_x: bool = absf(gap.x) > absf(gap.y)
		var far := absf(gap.x) if along_x else absf(gap.y)
		if far <= 18.0: continue
		var action := ("move_right" if gap.x > 0.0 else "move_left") if along_x else ("move_down" if gap.y > 0.0 else "move_up")
		var code := key_of(action)
		var start: Vector2 = farm.session.player_position
		note("往村民那边走：%s（键码 %d），还差 %.0f" % [action, code, far])
		key_event(code, true)
		await wait_for(func(): return farm.session.player_position.distance_to(start) >= far - 17.0, 2.0)
		key_event(code, false)
		await frames(4)
	note("走到村民旁边，离 %.0f（人在 %s）" % [farm.session.player_position.distance_to(target), str(farm.player.position)])
	await seconds(0.4)
	await press(key_of("interact"))
	if not await wait_for(func(): return duel_icon() != null, 3.0):
		note("互动键没打开对话（窗口 %s，提示 %s），直接打开" % [str(farm.modal_kind), str(farm.message)])
		farm.show_npc(str(who.id), true)
		await wait_for(func(): return duel_icon() != null, 3.0)
	note("对话框：窗口 %s，斗虫图标%s" % [str(farm.modal_kind), "有，提示“%s”" % str(duel_icon().tooltip_text) if duel_icon() != null else "没有"])
	await seconds(2.4) # 看对话
	await click(duel_icon(), 1.3) # 光标停在斗虫图标上看一眼提示，再点
	if not await wait_for(func(): return farm.modal_kind == "duel", 1.5):
		note("没点到斗虫图标，直接打开切磋面板")
		farm.show_duel(str(who.id))
	await seconds(1.8)
	var go: Button = null
	if is_instance_valid(farm.modal_body):
		for n in farm.modal_body.get_children():
			if n is Button and str(n.text).begins_with("开始切磋"): go = n
	await click(go, 0.4)
	if not await wait_for(func(): return farm.battle_canvas is ShowScript and farm.match_active, 2.0):
		note("没点到开始切磋，直接开始；画面上的提示：" + str(farm.message))
		farm.start_match("duel", str(who.id))
		note("直接开始后：%s，提示：%s" % ["开赛了" if farm.match_active else "没开成", str(farm.message)])
	if "probe" in OS.get_cmdline_user_args(): # 只走到摇签放完（检查入口和摇签用）
		await seconds(3.6)
		quit(0); return
	# 二、一对一对打，到整场结束。
	for pair in 8:
		if not farm.match_active or not (farm.battle_canvas is ShowScript): break
		var show = farm.battle_canvas
		if show.phase == "dispatch":
			if show.lots.active(): note("抽签的小演出")
			await wait_for(func(): return not show.lots.active(), 6.0)
			await seconds(1.2)
			await send_one(show, str(who.lead) if pair == 0 else "")
		if not await wait_for(func(): return not farm.match_active or (farm.battle_canvas is ShowScript and farm.battle_canvas.phase in ["prefight", "fight"]), 4.0):
			note("没进开打前，停在 " + str(show.phase))
			break
		if not farm.match_active: break
		show = farm.battle_canvas
		await wait_for(func(): return not show.cutscene.active(), 5.0) # 对决画面放完
		await seconds(0.7)
		if show.phase == "prefight":
			if show._buttons.grass.visible and not show._buttons.grass.disabled:
				await click(show._buttons.grass) # 引草提斗志
				await seconds(1.3)
			await press(KEY_ENTER) # 开打
		await wait_for(func(): return show.phase != "prefight", 2.0)
		note("第 %d 对开打" % (pair + 1))
		if show.coach.active(): await read_coach(show)
		var grass_left := 1
		var fought := 0
		var switched := false
		while show.phase in ["fight", "ending", "replay"] and fought < 200 * FPS:
			fought += 1
			# 翻倒了、累了就引一次草（真实点按钮）。
			if show.phase == "fight" and grass_left > 0 and fought % 15 == 0 and show._grass_kind() != "" and not show._buttons.grass.disabled:
				grass_left -= 1
				await click(show._buttons.grass)
			# 开打 8 秒后换一次打法（真实点按钮、点打法签；只在第一对换）。
			if pair == 0 and not switched and show.phase == "fight" and fought >= 8 * FPS and show._buttons.switch.visible and not show._buttons.switch.disabled:
				switched = true
				await click(show._buttons.switch)
				await seconds(1.6)
				var chips: Array = show._dyn.filter(func(b): return is_instance_valid(b) and b.has_meta("tactic") and not b.disabled)
				note("能换的打法签 %d 个" % chips.size())
				if not chips.is_empty() and show.phase == "fight": await click(chips[0], 0.3)
				await seconds(0.3)
				if show.phase == "fight": note("换完，我方打法：%s，按钮：%s" % [str(show._tactic_of(0, show.state.actors[0]).name), str(show._buttons.switch.text)])
			if show.phase == "fight" and fought % FPS == 0: seen_status(show)
			if speed2 and show.phase == "fight" and fought == 30 * FPS and farm.battle_speed == 1: await press(key_of("use_tool"))
			await process_frame
		note("第 %d 对打完，画面到 %s，用了 %.0f 秒；虫身上出现过的状态：%s" % [pair + 1, show.phase, fought / float(FPS), str(status_seen)])
		if speed2 and farm.battle_speed != 1: farm.set_battle_speed(1)
		await wait_for(func(): return not is_instance_valid(show) or show.phase == "report", 12.0)
		await seconds(3.2) # 看战报
		await press(KEY_ENTER) # 继续：派下一只，或者整场结束
		await seconds(0.8)
	await wait_for(func(): return not farm.match_active, 3.0)
	note("整场结束" if not farm.match_active else "到上限还没打完")
	await seconds(3.5)
	farm.queue_free()
	await process_frame
	quit(0)


## 记下这一刻两只虫身上各有哪些状态（核对真实对局里状态效果出没出现）。
var status_seen := {}
func seen_status(show) -> void:
	var acts: Array = show.state.get("actors", [])
	for i in acts.size():
		var names: Array = []
		for key in acts[i].get("effects", {}): names.append(str(key))
		if float(acts[i].get("ai", {}).get("held", 0.0)) > 0.0: names.append("held")
		for name in names:
			var tag := "%s方 %s" % ["我" if i == 0 else "对", name]
			status_seen[tag] = int(status_seen.get(tag, 0)) + 1


## 派虫：键盘左右把几只都看一遍，停在要派的那只上（lead 空着就派第一只），下到打法那一排选一种，回车派上台。
func send_one(show, lead: String = "") -> void:
	var cards: Array = show.dispatch_info.get("cards", [])
	note("派虫：能派 %d 只（%s），对方%s" % [cards.size(), "、".join(cards.map(func(c): return str(c.nick) if str(c.get("nick", "")) != "" else str(c.name))), "已经派了" if not show.dispatch_info.stage[1].is_empty() else "还没派"])
	await press(KEY_RIGHT)
	await seconds(0.9)
	for k in cards.size() - 1:
		await press(KEY_RIGHT)
		await seconds(0.9)
	for k in cards.size():
		if lead == "" or str(show._pick) == lead: break
		await press(KEY_RIGHT)
		await seconds(0.7)
	if lead == "" and cards.size() >= 2:
		await press(KEY_RIGHT) # 转回第一只
		await seconds(0.5)
	await press(KEY_DOWN)
	await seconds(0.5)
	await press(KEY_RIGHT)
	await seconds(1.0)
	note("派上台：%s，打法 %s" % [str(show._pick), str(show._pick_style)])
	await press(KEY_ENTER)
