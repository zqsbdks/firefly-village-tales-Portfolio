extends "res://tests/clear_farm/test_clear_farm_battle_ai.gd"
## 录“给虫子取名字”（2026-11-16 用户要的功能）：回家走到虫箱前按互动键 → 箱子里点“笼里的放进来” → 第一次进虫箱的三只合成一张列表问要不要取名
## （第一行打字取名、回车跳到下一行；第二行留空再回车；第三行取个英文名，点“好了”）→ 箱子里取了名字的虫脚边挂着名字
## → 点取了名字的那只看详情（名字下面小字是虫种名）→ 点名字旁边的笔改名
## → 详情里点“放进虫包”、再点“练习赛” → 派虫的虫卡、对决名牌、打斗状态栏、战报里都是取的名字。
## 走 farm.gd 的真实界面；程序只备存档（领捉虫套件、捉两只虫）、发真实的键盘鼠标事件、画一支笔尖当光标。用法同 record_match_flow.gd：
##   Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##     --write-movie <目录>/name.avi --fixed-fps 30 --script res://tools/art/insect_motion/record_insect_name.gd
const ShowScript = preload("res://ui/battle/battle_show.gd")
const UiSkinLib = preload("res://ui/components/ui_skin.gd")
const FPS := 30
const OLD_BOX := Vector2(184, 200) ## 家里那只旧虫箱跟前
const BOX_ID := "home:11,11"

class NameFarm extends "res://ui/clear_farm/farm.gd":
	pass

var farm
var pointer: Sprite2D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("flow")


func note(text: String) -> void:
	print("录像：", text)


func frames(n: int) -> void:
	for k in n: await process_frame


func seconds(t: float) -> void:
	await frames(int(round(t * FPS)))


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


## 一个字一个字打进输入框（带字符的按键事件，汉字也一样）。
func type_text(text: String) -> void:
	for k in text.length():
		var e := InputEventKey.new()
		e.unicode = text.unicode_at(k); e.pressed = true
		Input.parse_input_event(e)
		await seconds(0.24)


func key_of(action: String) -> int:
	var keys: Array = farm.binds.keys.get(action, [])
	return int(keys[0]) if not keys.is_empty() else 0


## 光标滑到画面上这一点（画面坐标），按一下左键。
func click_at(spot: Vector2) -> void:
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


## 点一个按钮；鼠标事件没点中就直接按它（照样走按钮接的界面逻辑），记一笔。
func click(control: Control) -> void:
	if not is_instance_valid(control): return note("要点的按钮不在")
	var hit := [false]
	var mark := func(): hit[0] = true
	if control is BaseButton: control.pressed.connect(mark)
	await click_at(control.get_global_transform_with_canvas() * (control.size * 0.5))
	if is_instance_valid(control) and control is BaseButton:
		control.pressed.disconnect(mark)
		if not hit[0]:
			note("鼠标事件没点中“%s”，直接按下这个按钮" % str(control.get("text")))
			control.pressed.emit()
			await frames(2)


func find_button(under: Node, text: String) -> Button:
	if not is_instance_valid(under): return null
	for child in under.get_children():
		if child is Button and str(child.text) == text and child.is_visible_in_tree(): return child
		var deeper := find_button(child, text)
		if deeper != null: return deeper
	return null


func catch_one(s) -> String:
	for attempt in 6:
		for point in s.view().capture_points:
			if not point.available: continue
			goto(s, point.area, Map.capture_spot(point.id))
			var got: Dictionary = s.command("capture", {"point_id": point.id})
			if got.get("ok", false) and got.result.has("insect_id"): return str(got.result.insect_id)
		home(s); s.command("sleep", {})
	return ""


func named_bug(nick: String) -> String:
	for row in farm.state.get("insects", []):
		if str(row.get("nickname", "")) == nick: return str(row.id)
	return ""


func flow() -> void:
	seed(20261116)
	root.size = Vector2i(1280, 720)
	farm = NameFarm.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://insect_name_record/" # 先设再进场景：设置（窗口大小之类）读这个目录的，不读也不改玩家自己的
	root.add_child(farm)
	# 游戏的画面设置会把窗口改成设置里的大小并挪到屏幕正中：录像要 1280×720、留在屏幕外。
	process_frame.connect(func():
		if root.size != Vector2i(1280, 720):
			root.size = Vector2i(1280, 720)
			root.position = Vector2i(-6000, -6000))
	farm.set_process(false)
	farm.start_new_game()
	# 备存档：第二天去斗虫用品店领捉虫套件（小捕虫笼、家里一只旧虫箱、一只瓢虫），再捉两只，回家站到虫箱前面。
	var s = farm.session
	s.autosave_path = temp_root + "/insect_name_auto.json" # 过夜要写自动存档，这里的农场存档目录没建
	home(s)
	if not s.command("sleep", {}).get("ok", false): note("第一晚没睡成")
	at_site(s, "ahu_insect_shop")
	var gift := {}
	for k in 40: # 店主早上不在：把钟一点点往后拨，到领得到为止
		s.advance_time(120.0, false)
		at_site(s, "ahu_insect_shop")
		gift = s.command("npc_gift", {"gift_id": "ahu_welcome"})
		if gift.get("ok", false): break
	if not gift.get("ok", false) or not s._cage_mode(s._snapshot()):
		note("没领到捉虫套件：" + str(gift.get("error", "")))
		quit(1); return
	for n in 2: catch_one(s)
	note("笼里 %d 只" % s._snapshot().get("insect_storage", {}).size())
	for off in [Vector2(0, 30), Vector2(0, 22), Vector2(0, 40), Vector2(-24, 24), Vector2(24, 24), Vector2.ZERO]:
		goto(s, "home", OLD_BOX + off)
		if s.player_position.distance_to(OLD_BOX + off) < 1.0: break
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
	await seconds(1.5)
	# 一、走到虫箱前，按互动键打开箱子。
	var gap: float = s.player_position.y - OLD_BOX.y
	if gap > 6.0:
		key_event(key_of("move_up"), true)
		await wait_for(func(): return farm.session.player_position.y - OLD_BOX.y <= 4.0, 1.5)
		key_event(key_of("move_up"), false)
		await frames(4)
	await seconds(0.4)
	await press(key_of("interact"))
	if not await wait_for(func(): return is_instance_valid(farm.insect_box_view), 1.5):
		note("互动键没打开虫箱，直接打开")
		farm.show_insect_box(BOX_ID)
	await seconds(1.8)
	# 二、笼里的放进来：第一次进虫箱的三只合成一张列表，每只一行，都能留空。
	await click(find_button(farm.insect_box_view, "笼里的放进来"))
	if not await wait_for(func(): return farm.modal_kind == "insect_rename", 2.0): note("没弹取名窗口：" + str(farm.message))
	await seconds(2.0)
	if farm.modal_kind == "insect_rename":
		note("列表里 %d 行" % farm.modal.find_children("insect_name_input_*", "LineEdit", true, false).size())
		await type_text("小黑") # 第一行
		await seconds(0.8)
		await press(KEY_ENTER) # 回车跳到第二行
		await seconds(1.2)
		await press(KEY_ENTER) # 第二行留空，再回车到第三行
		await seconds(0.8)
		await type_text("Rex")
		await seconds(1.0)
		await click(farm.modal.find_child("insect_name_save", true, false))
		await seconds(1.0)
	if farm.modal_kind == "insect_rename": note("点了“好了”窗口还在：" + str(farm.message))
	await wait_for(func(): return is_instance_valid(farm.insect_box_view) and farm.insect_box_view.visible, 2.0)
	await seconds(1.8)
	# 三、点取了名字的那只：详情里名字下面小字是虫种名；点笔改名。
	var named := named_bug("小黑")
	note("取了名字的虫：" + ("有" if named != "" else "没找到"))
	var view = farm.insect_box_view
	if is_instance_valid(view) and view.bugs.has(named): await click_at(view.get_global_transform_with_canvas() * (view.bugs[named].pos as Vector2))
	if not await wait_for(func(): return is_instance_valid(farm.insect_detail), 1.5):
		note("没点中箱子里的虫，直接打开详情")
		farm.show_insect_detail(named)
	await seconds(2.4)
	await click(farm.insect_detail.find_child("detail_rename", true, false))
	await wait_for(func(): return farm.modal_kind == "insect_rename", 1.5)
	await seconds(0.9)
	await type_text("大将") # 原来的名字整个选中着，直接打字就换掉
	await seconds(0.7)
	await press(KEY_ENTER)
	await wait_for(func(): return is_instance_valid(farm.insect_detail), 1.5)
	await seconds(2.2)
	# 四、详情里点“放进虫包”，再点“练习赛”（箱子自己关上）：派虫虫卡、对决名牌、状态栏、战报都叫它的名字。
	named = named_bug("大将")
	var bag_button = farm.insect_detail.find_child("detail_bag", true, false) if is_instance_valid(farm.insect_detail) else null
	if bag_button != null and not farm._insect_entry(named).get("in_bag", false):
		await click(bag_button)
		await seconds(1.4)
	if not farm._insect_entry(named).get("in_bag", false):
		var bagged: Dictionary = farm.session.command("insect_bag", {"insect_id": named, "put": true})
		note("详情里没放进虫包，直接发命令：" + str(bagged.get("error", "成了")))
		farm._sync_view()
	var practice = farm.insect_detail.find_child("detail_practice", true, false) if is_instance_valid(farm.insect_detail) else null
	if practice != null:
		await click(practice)
	if not await wait_for(func(): return farm.battle_canvas is ShowScript and farm.match_active, 2.0):
		note("详情里的练习赛没开起来，合上详情和箱子直接开：" + str(farm.message))
		if is_instance_valid(farm.insect_detail): preload("res://ui/clear_farm/insect_detail.gd").close(farm)
		if is_instance_valid(farm.insect_box_view): farm.insect_box_view.queue_free()
		await frames(2)
		farm.start_match("practice")
		if not await wait_for(func(): return farm.battle_canvas is ShowScript and farm.match_active, 2.0):
			var why: Dictionary = farm.session.command("match_start", {"mode": "practice"})
			note("练习赛没开起来：%s；直接发命令：%s" % [str(farm.message), str(why.get("error", "成了"))])
			quit(1); return
	var show = farm.battle_canvas
	await wait_for(func(): return not show.lots.active(), 6.0)
	await seconds(1.2)
	var cards: Array = show.dispatch_info.get("cards", [])
	var index := 0
	for k in cards.size():
		if str(cards[k].get("id", "")) == named: index = k
	for k in index + 1:
		await press(KEY_RIGHT)
		await seconds(0.5)
	await seconds(1.0)
	await press(KEY_ENTER)
	await wait_for(func(): return farm.battle_canvas is ShowScript and farm.battle_canvas.phase in ["prefight", "fight"], 4.0)
	show = farm.battle_canvas
	await wait_for(func(): return not show.cutscene.active(), 5.0)
	await seconds(0.9)
	if show.phase == "prefight": await press(KEY_ENTER)
	await seconds(8.0)
	for k in 2: # 倍速按两下到 3 倍
		if show.phase == "fight": await press(key_of("use_tool"))
		await seconds(0.3)
	await wait_for(func(): return not is_instance_valid(show) or show.phase == "report", 70.0)
	note("打完，画面到 " + (str(show.phase) if is_instance_valid(show) else "关了"))
	farm.set_battle_speed(1)
	await seconds(4.0)
	await press(KEY_ENTER)
	await seconds(3.0)
	farm.queue_free()
	await process_frame
	quit(0)
