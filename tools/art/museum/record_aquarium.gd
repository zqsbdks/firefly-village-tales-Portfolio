extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 水族馆走查录像（2026-11-16，docs/gameplay/博物馆展区.md）：真实窗口、真实按键。
## 先备好存档（捐好 30 条鱼，分在各缸），从鱼厅拱门走进水族馆 → 沿墙缸、各排缸走一圈看鱼游 → 切到服务台捐一条石斑鱼（服务台流程不变）
## → 回到礁岩缸前看它出现 → 走到外洋墙缸前按互动键切高清特写 → 点一条鱼看卡片 → 取消键返回地图。
## 用法：Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##   --write-movie <目录>/aquarium.avi --fixed-fps 30 --script res://tools/art/museum/record_aquarium.gd
## 不加 --write-movie 只跑一遍检查流程。
const Museum = preload("res://runtime/museum.gd")
const MuseumView = preload("res://ui/clear_farm/museum_view.gd")
const Cat = preload("res://runtime/item_catalog.gd")
const UiSkinLib = preload("res://ui/components/ui_skin.gd")
const FPS := 30
const T := 16.0
const SHOWN := [35, 33, 30, 31, 32, 43, 40, 42, 26, 27, 38, 49, 60, 36, 39, 41, 51, 14, 9, 59, 10, 1, 2, 55, 21, 20, 19, 57, 56, 58]
const NEW_FISH := 52   # 石斑鱼，录像里现捐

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


func key_of(action: String) -> int:
	var keys: Array = farm.binds.keys.get(action, [])
	return int(keys[0]) if not keys.is_empty() else 0


func fish(n: int) -> String:
	return Cat.rid("fish_%02d_1" % n)


## 沿格子路点走（每段只走一个方向），到了停一下。
func walk(cells: Array) -> void:
	for c in cells:
		var target := Vector2(c[0] + 0.5, c[1] + 0.5) * T
		for axis in 2:
			var gap: float = target[axis] - farm.session.player_position[axis]
			if absf(gap) < 3.0: continue
			var action: String = ("move_right" if gap > 0 else "move_left") if axis == 0 else ("move_down" if gap > 0 else "move_up")
			var code := key_of(action)
			key_event(code, true)
			await wait_for(func(): return absf(target[axis] - farm.session.player_position[axis]) < 3.0 or signf(target[axis] - farm.session.player_position[axis]) != signf(gap), 6.0)
			key_event(code, false)
			await frames(3)


func move_pointer(spot: Vector2) -> void:
	var to_window: Transform2D = root.get_final_transform()
	var from := pointer.position
	for k in 16:
		var u := float(k + 1) / 16.0
		pointer.position = from.lerp(spot, 1.0 - (1.0 - u) * (1.0 - u))
		var move := InputEventMouseMotion.new()
		move.position = to_window * pointer.position; move.global_position = move.position
		Input.parse_input_event(move)
		await process_frame


## 光标跟着这条鱼走过去，追上了再点（鱼在游，点之前每帧都按它现在的位置）。
func click_fish(stage, item_id: String) -> void:
	var tw: Transform2D = root.get_final_transform()
	for k in 24:
		var spot: Vector2 = stage.get_global_transform_with_canvas() * stage.screen_pos(item_id)
		pointer.position = pointer.position.lerp(spot, 0.25 if k < 20 else 1.0)
		var move := InputEventMouseMotion.new()
		move.position = tw * pointer.position; move.global_position = move.position
		Input.parse_input_event(move)
		await process_frame
	var at: Vector2 = tw * (stage.get_global_transform_with_canvas() * stage.screen_pos(item_id))
	pointer.position = stage.get_global_transform_with_canvas() * stage.screen_pos(item_id)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down; b.position = at; b.global_position = at
		Input.parse_input_event(b)
	await frames(2)


func click_at(spot: Vector2) -> void:
	await move_pointer(spot)
	await frames(4)
	var to: Vector2 = root.get_final_transform() * spot
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down; b.position = to; b.global_position = to
		Input.parse_input_event(b)
		await frames(3)


## 按住左键拖动（真实鼠标事件）：从 start 拖过 by，用时 t 秒。
func drag(start: Vector2, by: Vector2, t: float) -> void:
	await move_pointer(start)
	var tw: Transform2D = root.get_final_transform()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT; down.pressed = true; down.position = tw * start; down.global_position = down.position
	Input.parse_input_event(down)
	await frames(2)
	var n := int(t * FPS)
	var last := start
	for k in n:
		var u := float(k + 1) / n
		var p := start + by * (u * u * (3.0 - 2.0 * u))
		pointer.position = p
		var move := InputEventMouseMotion.new()
		move.position = tw * p; move.global_position = move.position
		move.relative = (p - last) * tw.get_scale(); move.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(move)
		last = p
		await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT; up.pressed = false; up.position = tw * last; up.global_position = up.position
	Input.parse_input_event(up)
	await frames(2)


func wheel(at: Vector2, button: int) -> void:
	var tw: Transform2D = root.get_final_transform()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button; e.pressed = down; e.position = tw * at; e.global_position = e.position
		Input.parse_input_event(e)
	await process_frame


func teleport(area: String, at: Vector2) -> void:
	goto(farm.session, area, at)
	farm._apply_area()
	farm._sync_view()
	await frames(2)


func flow() -> void:
	seed(20261116)
	root.size = Vector2i(1280, 720)
	farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://aquarium_record/"
	root.add_child(farm)
	farm.set_process(false)
	farm.start_new_game()
	farm.story_check = false
	var s = farm.session
	var stock: Array = SHOWN.map(func(n): return {"id": fish(n), "quantity": 1, "quality": 0})
	stock.append({"id": fish(NEW_FISH), "quantity": 1, "quality": 0})
	fixture_resources(s, 5000, stock)
	goto(s, "museum_1f", s.TileMaps.facts("museum_1f").points[Museum.DESK_FRONT])
	for n in SHOWN: run(s, "museum_donate", {"item_id": fish(n)})
	note("捐好 %d 条" % s._snapshot().museum.size())
	await teleport("museum_1f", Vector2(6.5, 4.5) * T)
	farm.focused = true
	farm._close_modal()
	var top := CanvasLayer.new(); top.layer = 120; root.add_child(top)
	pointer = Sprite2D.new(); pointer.centered = false
	pointer.texture = UiSkinLib.tex("ur_cursor"); pointer.scale = Vector2(0.085, 0.085)
	pointer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pointer.position = Vector2(1300, 760)
	top.add_child(pointer)
	farm.set_process(true)
	process_frame.connect(func():
		if is_instance_valid(farm): farm.focused = true
		if root.size != Vector2i(1280, 720):
			root.size = Vector2i(1280, 720)
			root.position = Vector2i(-6000, -6000))
	await seconds(1.0)
	# 一、鱼厅（前厅）往北走进拱门
	note("鱼厅往拱门走")
	await walk([[6, 3], [6, 2]])
	if not await wait_for(func(): return farm.area == "museum_aquarium", 3.0):
		note("没走进水族馆（在 %s），直接进" % farm.area)
		await teleport("museum_aquarium", Vector2(16.5, 17.5) * T)
	await seconds(1.0)
	# 二、绕一圈：门口 → 中间过道 → 墙缸前从左走到右
	note("水族馆里走一圈")
	await walk([[16, 14], [18, 14], [18, 10], [13, 10], [13, 6], [4, 5]])
	await seconds(1.0)
	await walk([[27, 5]])
	await seconds(1.0)
	await walk([[27, 4], [26, 4], [26, 10], [21, 10]])   # 大河缸前
	await seconds(1.5)
	await walk([[21, 14], [5, 14]])                         # 溪流、湖、池塘缸前
	await seconds(1.5)
	# 三、去服务台捐一条石斑鱼
	note("服务台捐石斑鱼")
	await teleport("museum_1f", s.TileMaps.facts("museum_1f").points[Museum.DESK_FRONT])
	await seconds(0.6)
	MuseumView.show_hall(farm, "fish")
	await seconds(1.6)
	MuseumView._donate_item(farm, fish(NEW_FISH), "fish")
	await seconds(1.6)
	farm._close_modal()
	note("捐了：%s" % str(s._snapshot().museum.has(fish(NEW_FISH))))
	# 四、回礁岩缸前看新来的石斑鱼
	await teleport("museum_aquarium", s.TileMaps.facts("museum_aquarium").points["exhibit_reef"])
	await seconds(3.5)
	# 五、外洋墙缸前按互动键切特写
	await walk([[6, 10], [12, 10], [12, 6], [16, 5]])
	await seconds(0.5)
	await press(key_of("interact"))
	if not await wait_for(func(): return farm.modal_kind == "exhibit", 2.0):
		note("互动键没切到特写（窗口 %s），直接打开" % farm.modal_kind)
		MuseumView.show_hall(farm, "exhibit:ocean")
	await seconds(4.5)   # 先看全缸，再自己推近到一屏高
	var stage = farm.modal.get_node_or_null("Stage") if is_instance_valid(farm.modal) else null
	if stage != null:
		# 墙缸是长卷：按住鼠标往左拖，看右边；再拖回来一点
		await drag(Vector2(1000, 360), Vector2(-700, 0), 1.6)
		await seconds(1.0)
		await drag(Vector2(300, 360), Vector2(1100, 0), 1.8)
		await seconds(1.0)
		# 滚轮在金枪鱼上推近、再拉远看全缸
		var target: Vector2 = stage.get_global_transform_with_canvas() * stage.screen_pos(fish(35))
		await move_pointer(target)
		for k in 6:
			await wheel(target, MOUSE_BUTTON_WHEEL_UP)
			await seconds(0.12)
		await seconds(1.5)
		for k in 14:
			await wheel(Vector2(640, 360), MOUSE_BUTTON_WHEEL_DOWN)
			await seconds(0.08)
		await seconds(1.5)
		for k in 5:
			await wheel(Vector2(640, 360), MOUSE_BUTTON_WHEEL_UP)
			await seconds(0.1)
		await seconds(1.0)
		stage.set_view(stage.fit_zoom(), stage.to_world(stage.screen_pos(fish(35))))   # 镜头先对上金枪鱼（录像里看得清点的是谁）
		await seconds(0.3)
		await click_fish(stage, fish(35))
		await seconds(3.0)
		note("卡片：%s" % str(farm.modal.get_node("Card").visible))
	await press(KEY_ESCAPE)
	await wait_for(func(): return farm.modal_kind != "exhibit", 2.0)
	await seconds(2.0)
	note("录完，窗口 %s" % farm.modal_kind)
	quit(0)
