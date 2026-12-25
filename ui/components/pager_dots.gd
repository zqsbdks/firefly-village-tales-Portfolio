class_name PagerDots
extends HBoxContainer
## 翻页小部件（2026-11-12，虫箱“翻箱子”方案第一节第 5 条，玩家体验会话做）：左右箭头加一排小圆点，第几个圆点亮表示在第几个。
## 用法：var p = PagerDots.new(); p.set_pages(总数, 当前序号); p.page_changed.connect(翻到第几个)。
## 点箭头翻一个，点圆点直接跳过去；step(-1 / +1) 给键盘、手柄翻页用。只有一个时整条隐藏。不带字。
const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")

signal page_changed(index: int)

const DOT_ON := Color("c0782a")
const DOT_OFF := Color(0.54, 0.48, 0.36, 0.45)

var count := 0
var index := 0
var wrap := false ## 翻到头要不要绕回另一头
var _prev: Button
var _next: Button
var _dots: HBoxContainer


func _init() -> void:
	name = "PagerDots"
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 6)
	_prev = _arrow(-1)
	add_child(_prev)
	_dots = HBoxContainer.new()
	_dots.name = "dots"
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 3)
	add_child(_dots)
	_next = _arrow(1)
	add_child(_next)


func set_pages(total: int, at: int = 0) -> void:
	count = maxi(0, total)
	index = clampi(at, 0, maxi(0, count - 1))
	for dot in _dots.get_children():
		_dots.remove_child(dot)
		dot.queue_free()
	for i in count:
		var dot := Dot.new()
		dot.name = "dot_%d" % i
		dot.pressed.connect(go.bind(i))
		_dots.add_child(dot)
	visible = count > 1
	_refresh()


## 翻 delta 个（-1 上一个、+1 下一个）；到头了不动（wrap 为真时绕回）。返回有没有翻动。
func step(delta: int) -> bool:
	if count <= 1: return false
	var to := index + delta
	if wrap: to = posmod(to, count)
	return go(clampi(to, 0, count - 1))


func go(to: int) -> bool:
	if to == index or to < 0 or to >= count: return false
	index = to
	_refresh()
	page_changed.emit(index)
	return true


func _refresh() -> void:
	for i in _dots.get_child_count():
		var dot: Dot = _dots.get_child(i)
		dot.on = i == index
		dot.queue_redraw()
	_prev.disabled = not wrap and index <= 0
	_next.disabled = not wrap and index >= count - 1
	_prev.modulate.a = 0.35 if _prev.disabled else 1.0
	_next.modulate.a = 0.35 if _next.disabled else 1.0


func _arrow(delta: int) -> Button:
	var b := Button.new()
	b.name = "prev" if delta < 0 else "next"
	b.icon = UiSkin.tex("ur_arrow_l" if delta < 0 else "ur_arrow_r")
	b.expand_icon = true
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(18, 18)
	b.pressed.connect(step.bind(delta))
	UiMotion.lively(b, false)
	return b


## 一个小圆点：当前那个大一点、亮橙色；鼠标停上去放大一点。
class Dot extends Button:
	var on := false

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(8, 8)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var r := 3.0 if on else (2.6 if is_hovered() else 2.0)
		draw_circle(size / 2.0, r, DOT_ON if on else DOT_OFF)
