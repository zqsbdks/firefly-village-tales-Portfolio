extends RefCounted
## 展柜的高清特写（2026-11-16，水族馆试点；设计 docs/gameplay/博物馆展区.md 第七节）：在展柜前调查，画面淡出淡入切到这个展柜的全屏特写。
## 背景是这个展柜的高清画（没有图时画水的渐变），已捐的展品用高清母版图按同一套动法游（core/museum_swimmer.gd），叠气泡和水面光；
## 底部一排铜牌和地图上一致。点一件展品浮出卡片（名字、在哪找到、一句说明，文字走文本表）；返回键 / 取消键 / 右键淡出回地图。
## 和别的窗口一样占 farm.modal（开着时游戏照常按窗口规矩停住），不改任何状态。只认展柜数据，不认“鱼”，以后虫、作物展区照用。

const Exhibit = preload("res://core/museum_exhibit.gd")
const Swimmer = preload("res://core/museum_swimmer.gd")
const Loc = preload("res://runtime/localization.gd")
const FADE := 0.3


## items: [{id, tex, motion, depth, size_cm, name, where, note}]（exhibit_view.gd 准备）。
static func open(farm, case: Dictionary, background: Texture2D, items: Array, plaques: Array) -> Control:
	farm._close_modal()
	farm.held_keys.clear()
	farm.mouse_target = false
	farm.modal_kind = "exhibit"
	var modal := Control.new()
	modal.name = "ExhibitCloseup"
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	farm.canvas.add_child(modal)
	farm.modal = modal
	var stage := Stage.new()
	stage.name = "Stage"
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.setup(case, background, items, plaques)
	modal.add_child(stage)
	var card := _card(farm)
	modal.add_child(card)
	stage.picked.connect(_show_card.bind(farm, card))
	var back := Button.new()
	back.name = "Back"
	back.text = Loc.wrap("ui.museum.exhibit_back", "返回")
	back.focus_mode = Control.FOCUS_NONE
	back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
	back.pressed.connect(close.bind(farm))
	modal.add_child(back)
	farm.cancel_action = close.bind(farm)
	# 切画面：黑幕从不透明淡到透明
	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.color = Color(0, 0, 0, 1)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(veil)
	modal.create_tween().tween_property(veil, "color:a", 0.0, FADE)
	var audio = farm._audio()
	if audio != null: audio.ui("ui_open")
	return modal


## 回地图：黑幕淡入后关掉窗口（人还站在展柜前）。
static func close(farm) -> void:
	var modal: Control = farm.modal
	if not is_instance_valid(modal) or farm.modal_kind != "exhibit":
		return
	if modal.has_meta("closing"): return
	modal.set_meta("closing", true)
	var veil: ColorRect = modal.get_node_or_null("Veil")
	if veil == null or not modal.is_inside_tree():
		farm._close_modal()
		return
	modal.move_child(veil, -1)
	var tw := modal.create_tween()
	tw.tween_property(veil, "color:a", 1.0, FADE)
	tw.tween_callback(func(): if farm.modal == modal: farm._close_modal())


static func _card(farm) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Card"
	card.visible = false
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.98, 0.95, 0.86, 0.94)
	box.border_color = Color("6b4a2e")
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.content_margin_left = 10; box.content_margin_right = 10; box.content_margin_top = 6; box.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", box)
	var col := VBoxContainer.new()
	col.name = "Col"
	col.add_theme_constant_override("separation", 3)
	card.add_child(col)
	for part in ["Name", "Where", "Note"]:
		var label: Label = farm._label("", 14 if part == "Name" else 10)
		label.name = part
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(200, 0)
		label.add_theme_color_override("font_color", Color("3a2a1c"))
		col.add_child(label)
	return card


static func _show_card(info: Dictionary, at: Vector2, farm, card: PanelContainer) -> void:
	if info.is_empty():
		card.visible = false
		return
	card.get_node("Col/Name").text = str(info.get("name", ""))
	card.get_node("Col/Where").text = str(info.get("where", ""))
	card.get_node("Col/Note").text = str(info.get("note", ""))
	card.get_node("Col/Note").visible = str(info.get("note", "")) != ""
	card.visible = true
	card.reset_size()
	var host: Control = card.get_parent()
	var pos := at + Vector2(18, -card.size.y * 0.5)
	if pos.x + card.size.x > host.size.x - 6: pos.x = at.x - 18 - card.size.x
	card.position = Vector2(clampf(pos.x, 6, maxf(6, host.size.x - card.size.x - 6)), clampf(pos.y, 6, maxf(6, host.size.y - card.size.y - 6)))
	var audio = farm._audio()
	if audio != null: audio.ui("dialog_next")


## 特写画面（2026-11-16 用户改：按缸的实际大小画）：世界高一屏（720），宽按缸型（墙缸好几屏的长卷、大缸比一屏宽、中小缸一屏），
## 鱼一律按同一个大小画（不随缸缩放）。镜头：鼠标拖动平移、滚轮缩放（最小看全缸、最大看清一条鱼）、方向键平移、+/- 缩放，
## 手柄右摇杆平移、左右扳机缩放；画面不出界。打开时先看全缸，再慢慢推近到中间。点展品发 picked(资料, 位置)，点空处发空资料。
class Stage extends "res://ui/components/closeup_view.gd":
	signal picked(info: Dictionary, at: Vector2)
	var background: Texture2D = null
	var water_color := Color("3a8ea0")
	var deep_color := Color("1d5470")
	var items: Array = []
	var plaques: Array = []
	var _bubbles: Array = []
	var _t := 0.0
	var _rng := RandomNumberGenerator.new()
	var _focus := ""

	func setup(case: Dictionary, bg: Texture2D, list: Array, plaque_states: Array) -> void:
		background = bg
		clicked.connect(_pick_item)
		var th := Exhibit.theme(case)
		water_color = Color(str(th.get("water", "3a8ea0")))
		deep_color = Color(str(th.get("deep", "1d5470")))
		world = Exhibit.closeup_world(case)
		center = world * 0.5
		plaques = plaque_states
		_rng.seed = hash(str(case.get("id", ""))) + 7
		mouse_filter = Control.MOUSE_FILTER_STOP
		var water := _water()
		for it in list:
			var length := Exhibit.closeup_length(it.get("size_cm", []))
			var row: Dictionary = it.duplicate()
			row["length"] = length
			row["swimmer"] = Swimmer.new(str(it.id), str(it.motion), float(it.depth), water.size, length, 1)
			items.append(row)
		for i in int(world.x / 50.0):
			_bubbles.append(_new_bubble(true))
		_intro = 1.0
		zoom = -1.0     # 第一帧按窗口大小定成看全缸

	## 缸里能游的水面（世界坐标）：四边留缸框，上面留水面光，下面留造景和铜牌。
	func _water() -> Rect2:
		return Rect2(60, 70, world.x - 120.0, world.y - 230.0)

	func _new_bubble(anywhere := false) -> Dictionary:
		var sources := maxi(3, int(world.x / 420.0))
		var src := (float(_rng.randi() % sources) + 0.5) / sources
		return {"x": world.x * src + _rng.randf_range(-8, 8), "y": world.y - 90.0 - (_rng.randf() * (world.y - 140.0) if anywhere else 0.0),
			"r": _rng.randf_range(2.5, 6.0), "v": _rng.randf_range(40.0, 80.0), "p": _rng.randf() * TAU}

	func _process(delta: float) -> void:
		_t += delta
		super._process(delta)
		for it in items: it.swimmer.step(delta)
		for i in _bubbles.size():
			_bubbles[i].y -= _bubbles[i].v * delta
			if _bubbles[i].y < 40.0: _bubbles[i] = _new_bubble()
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), deep_color.darkened(0.6))
		draw_set_transform(_offset(), 0.0, Vector2(zoom, zoom))
		if background != null:
			draw_texture_rect(background, Rect2(Vector2.ZERO, world), false)
		else:
			for i in 12:
				draw_rect(Rect2(0, world.y * i / 12.0, world.x, world.y / 12.0 + 1.0), water_color.lerp(deep_color, i / 11.0))
			draw_rect(Rect2(0, world.y - 70, world.x, 70), Color("d8c39a"))
		var bands := maxi(4, int(world.x / 320.0))
		for i in bands:
			var x := fposmod(_t * 18.0 + i * world.x / bands, world.x + 200.0) - 100.0
			draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 50, 0), Vector2(x - 60, world.y - 80), Vector2(x - 140, world.y - 80)]),
				Color(1, 1, 0.9, 0.035 + 0.02 * sin(_t * 0.6 + i)))
		var order := items.duplicate()
		order.sort_custom(func(a, b): return a.swimmer.depth < b.swimmer.depth)
		for it in order: _draw_item(it)
		for b in _bubbles:
			var c := Vector2(b.x + sin(_t * 2.5 + b.p) * 4.0, b.y)
			draw_circle(c, b.r, Color(0.85, 1, 1, 0.35))
			draw_circle(c - Vector2(b.r, b.r) * 0.3, b.r * 0.3, Color(1, 1, 1, 0.6))
		draw_set_transform(Vector2.ZERO)
		_draw_plaques()

	func _draw_item(it: Dictionary) -> void:
		var tex: Texture2D = it.tex
		if tex == null: return
		var sw = it.swimmer
		var length: float = it.length
		var sz := Vector2(length, length * tex.get_height() / float(tex.get_width()))
		var at: Vector2 = _water().position + sw.pos
		draw_set_transform(to_screen(at), 0.0, Vector2(sw.x_scale(), sw.y_scale()) * zoom)
		if sw.motion == "eel":
			# 分细段、每段多画一点重叠，段间不露缝
			var parts := 24
			for i in parts:
				var along := (i + 0.5) / parts
				var src := Rect2(tex.get_width() * i / float(parts), 0, tex.get_width() / float(parts) + 2.0, tex.get_height())
				draw_texture_rect_region(tex, Rect2(-sz.x * 0.5 + sz.x * i / parts, -sz.y * 0.5 + sw.eel_offset(along), sz.x / parts + 2.0 * sz.x / tex.get_width(), sz.y), src)
		else:
			draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, Color(1.08, 1.08, 1.0) if str(it.id) == _focus else Color.WHITE)
		draw_set_transform(_offset(), 0.0, Vector2(zoom, zoom))

	## 铜牌钉在屏幕底部正中（不跟着拖动），和地图上的一致。
	func _draw_plaques() -> void:
		var n := plaques.size()
		if n == 0: return
		var k := clampf(size.y / 720.0, 0.5, 2.0)
		var gap := 34.0 * k
		var x0 := size.x * 0.5 - gap * (n - 1) * 0.5
		var y := size.y - 28.0 * k
		draw_rect(Rect2(x0 - 26 * k, y - 16 * k, gap * (n - 1) + 52 * k, 32 * k), Color(0.24, 0.14, 0.08, 0.85))
		for i in n:
			var c := Vector2(x0 + gap * i, y)
			draw_circle(c, 11 * k, Color("3a2416"))
			draw_circle(c, 9 * k, Color("f0c75a") if plaques[i] else Color("6a4a2a"))
			if plaques[i]: draw_circle(c - Vector2(3, 3) * k, 3 * k, Color(1, 0.95, 0.75, 0.8))

	## 屏幕上这一点是哪件展品（排在前面的先算）。
	func item_at(screen: Vector2) -> Dictionary:
		var local := to_world(screen) - _water().position
		var order := items.duplicate()
		order.sort_custom(func(a, b): return a.swimmer.depth > b.swimmer.depth)
		for it in order:
			var sw = it.swimmer
			var tex: Texture2D = it.tex
			var h: float = it.length * (tex.get_height() / float(tex.get_width()) if tex != null else 0.5)
			if Rect2(sw.pos - Vector2(it.length, h) * 0.5, Vector2(it.length, h)).grow(6.0).has_point(local): return it
		return {}

	## 展品在屏幕上的位置（测试、录像用）。
	func screen_pos(item_id: String) -> Vector2:
		for it in items:
			if str(it.id) == item_id: return to_screen(_water().position + it.swimmer.pos)
		return Vector2(-1, -1)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			accept_event()
			var host = get_parent()
			if host != null and host.get_node_or_null("Back") != null: host.get_node("Back").pressed.emit()
			return
		super._gui_input(event)

	func _pick_item(at: Vector2) -> void:
		var it := item_at(at)
		_focus = str(it.get("id", ""))
		if not it.is_empty(): it.swimmer.hold(4.0)
		picked.emit({"name": it.get("name", ""), "where": it.get("where", ""), "note": it.get("note", ""), "id": _focus} if not it.is_empty() else {}, at)
