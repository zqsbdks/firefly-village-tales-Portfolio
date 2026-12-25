extends RefCounted
## 纸面小部件（2026-11-16 界面图形化：告示板、委托页、储物箱、料理、制作页共用）。
## 样张和清单见 reports/ui_text_audit_20261116/报告.md。全是静态函数，拿 farm 借字体、图标、头像。
## 悬停放大、扫光走 UiMotion.lively（设置里“减少动态效果”时自动不做）。

const Notebook = preload("res://ui/clear_farm/notebook.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Loc = preload("res://runtime/localization.gd")

const INK := Color("3b2a1c")
const FADED := Color("8f7f66")
const RED := Color("b8432f")
const GREEN := Color("4f7a3a")
const WELL := Color(1, 1, 1, 0.35)
const WELL_EDGE := Color("d9c8a0")


## 九宫格皮肤：高清皮肤优先，没有退回旧皮肤，再没有画一块纸色圆角。
static func skin(name: String, tint := Color.WHITE) -> StyleBox:
	var s: StyleBox = UiSkin.hi(name, -1, tint)
	if s == null: s = UiSkin.box(name, -1, tint)
	if s == null: s = flat_box(Color("f3ead2") * tint, Color("b39c74"), 4)
	return s


static func flat_box(bg: Color, edge := Color.TRANSPARENT, radius := 3, margin := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(1 if edge.a > 0.0 else 0)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


## 一张图，固定大小（图标、头像、印章）。
static func pic(texture: Texture2D, size: Vector2, tint := Color.WHITE) -> TextureRect:
	var p: TextureRect = Notebook._pic(texture, size)
	p.modulate = tint
	return p


static func ui_pic(name: String, size: Vector2, tint := Color.WHITE) -> TextureRect:
	return pic(UiSkin.tex(name), size, tint)


## 一行字（不折行）；title 用手账标题字体。
static func ink(farm, text: String, size := 10, color := INK, title := false) -> Label:
	var l: Label = farm._label(text, size)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if title: l.add_theme_font_override("font", Notebook.title_font())
	return l


## 一块底（内凹的浅纸框、卡片底……），里面放一个容器。
static func well(child: Control, bg := WELL, edge := WELL_EDGE, margin := 4) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat_box(bg, edge, 4, margin))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(child)
	return p


static func row(gap := 3) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func column(gap := 2) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## 能点的一张卡（便签、菜谱卡、格子……）：整张是按钮，里面放 content（不挡鼠标）。悬停放大扫光。
static func card(skin_name: String, size: Vector2, callback: Callable, content: Control = null, tint := Color.WHITE) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size
	var s := skin(skin_name, tint)
	for key in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(key, s if key != "focus" else _focus_ring())
	if content != null:
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_ignore_mouse(content)
		b.add_child(content)
	if callback.is_valid(): b.pressed.connect(callback)
	else: b.disabled = true
	UiMotion.lively(b, true)
	return b


## 手柄焦点框：一圈朱红细线（鼠标点的时候按钮不抢焦点，不会出现）。
static func _focus_ring() -> StyleBoxFlat:
	var s := flat_box(Color(0, 0, 0, 0), Color("c0782a"), 5)
	s.set_border_width_all(2)
	s.expand_margin_left = 2
	s.expand_margin_right = 2
	s.expand_margin_top = 2
	s.expand_margin_bottom = 2
	return s


static func _ignore_mouse(node: Node) -> void:
	if node is Control: (node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children(): _ignore_mouse(c)


## 进度条：浅槽 + 墨色填充。
static func bar(ratio: float, width := 60.0, color := GREEN, height := 4) -> Control:
	var groove := Panel.new()
	groove.custom_minimum_size = Vector2(width, height)
	groove.mouse_filter = Control.MOUSE_FILTER_IGNORE
	groove.add_theme_stylebox_override("panel", flat_box(Color("dccfae"), Color.TRANSPARENT, 2))
	if ratio > 0.0:
		var fill := Panel.new()
		fill.name = "fill"
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.add_theme_stylebox_override("panel", flat_box(color, Color.TRANSPARENT, 2))
		fill.anchor_bottom = 1.0
		fill.anchor_right = clampf(ratio, 0.0, 1.0)
		groove.add_child(fill)
	return groove


## 村民头像（圆框）：按名字找人；找不到给空。
static func head_by_name(farm, npc_name: String) -> Texture2D:
	for p in farm.state.get("characters", []):
		if str(p.get("name", "")) == npc_name: return Notebook.head(farm, str(p.id))
	return null


static func avatar(farm, npc_name: String, size := 28.0) -> Control:
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", flat_box(Color("fbf5e4"), Color("b39c74"), int(size / 2.0), 1))
	var face := head_by_name(farm, npc_name)
	frame.add_child(pic(face, Vector2(size, size)) if face != null else ui_pic("ur_ic_person", Vector2(size, size)))
	return frame


## 铜钱 + 数字。
static func money(farm, amount: int, size := 11) -> HBoxContainer:
	var r := row(2)
	r.add_child(ui_pic("icon_coin", Vector2(size + 2, size + 2)))
	r.add_child(ink(farm, str(amount), size, INK, true))
	return r


## 物品小格：图标 + 右下角数字；ok=false 时变淡。
static func item_chip(farm, item_id: String, count_text: String, size := 16.0, ok := true) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(size + 4, size + 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := pic(Notebook.item_icon(farm, item_id), Vector2(size, size), Color.WHITE if ok else Color(1, 1, 1, 0.42))
	box.add_child(p)
	if count_text != "":
		var n := ink(farm, count_text, 8, INK if ok else RED, true)
		n.position = Vector2(size - 6, size - 9)
		box.add_child(n)
	return box


## 印章（不写字的图）：放在 parent 的右下角，歪一点；新盖的（fresh）播盖章动画。
static func stamp_on(parent: Control, name: String, size := 34.0, at := Vector2(-1, -1), tilt := -12.0, fresh := false) -> TextureRect:
	# 容器会把孩子拉满：容器上先垫一层铺满、不排版的透明层，印章放在这层上（2026-11-16）
	if parent is Container:
		var layer := parent.get_node_or_null("stamp_layer") as Control
		if layer == null:
			layer = Control.new()
			layer.name = "stamp_layer"
			layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			parent.add_child(layer)
		parent = layer
	var mark := ui_pic(name, Vector2(size, size))
	mark.name = "stamp"
	if at.x < 0.0:
		mark.anchor_left = 1.0
		mark.anchor_top = 1.0
		mark.anchor_right = 1.0
		mark.anchor_bottom = 1.0
		mark.offset_left = -size - 4
		mark.offset_top = -size - 4
		mark.offset_right = -4
		mark.offset_bottom = -4
	else:
		mark.position = at
		mark.size = Vector2(size, size)
	mark.pivot_offset = Vector2(size, size) / 2.0
	mark.rotation = deg_to_rad(tilt)
	parent.add_child(mark)
	if fresh: mark.ready.connect(func(): UiMotion.stamp(mark, tilt), CONNECT_ONE_SHOT)
	return mark


## 纸胶带：贴在卡片顶上正中。
static func tape_on(parent: Control, name: String, width := 46.0) -> void:
	var t := ui_pic(name, Vector2(width, 14))
	t.anchor_left = 0.5
	t.anchor_right = 0.5
	t.offset_left = -width / 2.0
	t.offset_right = width / 2.0
	t.offset_top = -7
	t.offset_bottom = 7
	parent.add_child(t)


## 一样材料的小格：图标、有几个/要几个（不够写红），够了打勾；名字在悬停提示里（料理、制作页共用）。
static func need_chip(farm, item_id: String, text: String, ok: bool, words: String) -> PanelContainer:
	var line := row(2)
	line.add_child(pic(Notebook.item_icon(farm, item_id), Vector2(15, 15), Color.WHITE if ok else Color(1, 1, 1, 0.5)))
	var count := ink(farm, text, 9, INK if ok else RED, true)
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(count)
	if ok: line.add_child(ui_pic("ur_stamp_done", Vector2(11, 11)))
	var w := well(line, WELL, WELL_EDGE, 2)
	w.custom_minimum_size.x = 64
	w.tooltip_text = words
	w.mouse_filter = Control.MOUSE_FILTER_PASS
	return w
