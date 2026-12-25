extends CanvasLayer
## 手账纸片提示（2026-11-16 主管：引擎默认的悬停提示是一道横贯窗口的半透明黑条，太突兀）。
## 全游戏统一：鼠标停在（或手柄焦点落在）带 tooltip_text 的控件上一小会儿，旁边出一张米色小纸片（细描边、小一号字、最宽 180 自动换行），
## 贴在控件右边，放不下换到左边，再放不下放到下面或上面，不挡住控件本身；离开就收起。
## 引擎自带的提示用透明主题藏起来（hide_default），tooltip_text 照旧是说明文字的唯一来源（测试、读屏也读它）。
## 只是表现，不改任何规则。“减少动态效果”时直接出现，不淡入。

const P = preload("res://ui/clear_farm/paper_cards.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")

const DELAY := 0.35
const MAX_WIDTH := 180.0
const GAP := 4.0
const EDGE := 4.0

var farm
var panel: PanelContainer
var label: Label
var target: Control = null
var since := 0.0


## 引擎自带的提示：面板和字都透明（全局挂在根窗口的主题上，提示弹窗是根窗口的孩子）。
static func hide_default(root: Window) -> void:
	# 根窗口主题管不到提示弹窗（弹窗按默认主题画），所以两边都改：默认主题和根窗口主题
	for t in [ThemeDB.get_default_theme(), root.theme if root.theme != null else Theme.new()]:
		t.set_stylebox("panel", "TooltipPanel", StyleBoxEmpty.new())
		for key in ["font_color", "font_shadow_color", "font_outline_color"]: t.set_color(key, "TooltipLabel", Color(0, 0, 0, 0))
		t.set_constant("outline_size", "TooltipLabel", 0)
		t.set_constant("shadow_offset_x", "TooltipLabel", 0)
		t.set_constant("shadow_offset_y", "TooltipLabel", 0)
	if root.theme == null: root.theme = Theme.new()


func setup(owner_farm) -> void:
	farm = owner_farm
	layer = 118
	name = "PaperTip"
	panel = PanelContainer.new()
	panel.name = "paper_tip"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := P.flat_box(Color("fbf3dc"), Color("b39c74"), 4, 5)
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	s.shadow_color = Color(0.25, 0.18, 0.1, 0.25)
	s.shadow_size = 2
	s.shadow_offset = Vector2(0, 1)
	panel.add_theme_stylebox_override("panel", s)
	label = Label.new()
	label.add_theme_font_override("font", farm.font)
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", P.INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	panel.visible = false
	add_child(panel)


## 每帧（farm._process）调一次。
func tick(delta: float) -> void:
	var now := _owner()
	if now != target:
		target = now
		since = 0.0
		panel.visible = false
	if target == null: return
	since += delta
	if since >= DELAY and not panel.visible: _show()


## 现在指着的、带说明的控件：鼠标停着的（往上找两层，孩子多半不挡鼠标），用手柄时是焦点。
func _owner() -> Control:
	var vp := get_viewport()
	if vp == null: return null
	var c: Control = vp.gui_get_focus_owner() if farm != null and farm.binds.last_device == "pad" else vp.gui_get_hovered_control()
	for i in 3:
		if c == null or not c.is_visible_in_tree(): return null
		if str(c.tooltip_text) != "": return c
		c = c.get_parent() as Control
	return null


func _show() -> void:
	if not is_instance_valid(target): return
	label.text = str(target.tooltip_text)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x = 0
	var natural := label.get_minimum_size().x
	if natural > MAX_WIDTH:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = MAX_WIDTH
	panel.reset_size()
	panel.size = panel.get_combined_minimum_size()
	panel.position = place(_rect_of(target), panel.size, get_viewport().get_visible_rect().size)
	panel.visible = true
	if not UiMotion.reduced:
		panel.modulate.a = 0.0
		panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.1)


static func _rect_of(c: Control) -> Rect2:
	var xf := c.get_global_transform_with_canvas()
	return Rect2(xf.origin, c.size * xf.get_scale())


## 纸片放哪：先右边（上沿对齐），放不下左边，再不行下面，再不行上面；最后夹在屏幕里。
static func place(rect: Rect2, size: Vector2, screen: Vector2) -> Vector2:
	var y := clampf(rect.position.y, EDGE, screen.y - size.y - EDGE)
	if rect.end.x + GAP + size.x <= screen.x - EDGE: return Vector2(rect.end.x + GAP, y)
	if rect.position.x - GAP - size.x >= EDGE: return Vector2(rect.position.x - GAP - size.x, y)
	var x := clampf(rect.position.x, EDGE, screen.x - size.x - EDGE)
	if rect.end.y + GAP + size.y <= screen.y - EDGE: return Vector2(x, rect.end.y + GAP)
	return Vector2(x, maxf(EDGE, rect.position.y - GAP - size.y))
