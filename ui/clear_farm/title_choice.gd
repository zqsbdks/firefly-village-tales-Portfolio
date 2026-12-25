extends Button
## 标题画面中间的三个按钮（2026-11-13 用户拍板选乙“浮字”，纸灯笼和旧书签两套删掉）：没有按钮框，字直接浮在画面上
## （柔和描边加一圈淡光晕）；悬停时当季的东西聚到字旁（春樱花瓣、夏萤火虫、秋枫叶、冬雪花闪光）、字变亮、略放大。字走文本表。
const UiMotion = preload("res://ui/components/ui_motion.gd")
const INK := Color("3b3326")

var label := ""
var season := "summer"  # 按标题当前季节换点缀和光（2026-11-12 用户问四季怎么办）
var font_ref: Font
var seed := 0
var on := 0.0          # 悬停、选中的程度（0～1）
var t := 0.0


func setup(text_value: String, font_value: Font, season_value: String, seed_value: int) -> void:
	label = text_value
	text = text_value  # 给测试、读屏找；画面上自己画
	font_ref = font_value
	season = season_value
	seed = seed_value
	flat = true
	clip_text = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(130, 30)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: add_theme_color_override(k, Color(0, 0, 0, 0))
	for k in ["normal", "hover", "pressed", "focus", "disabled"]: add_theme_stylebox_override(k, StyleBoxEmpty.new())
	button_down.connect(_press)


func _press() -> void:
	if not UiMotion.reduced:
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(0.96, 0.96), 0.05)
		tw.tween_property(self, "scale", Vector2.ONE, 0.12)


func _process(delta: float) -> void:
	t += delta
	pivot_offset = size / 2.0
	var want := 1.0 if (is_hovered() or has_focus()) else 0.0
	on = move_toward(on, want, delta * (20.0 if UiMotion.reduced else 5.0))
	queue_redraw()


func _draw() -> void:
	_draw_text()


func _petal(at: Vector2, ang: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * i / 10.0
		pts.append(at + Vector2(cos(a) * 2.6, sin(a) * 1.6).rotated(ang))
	draw_colored_polygon(pts, col)


func _leaf(at: Vector2, ang: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * i / 10.0
		var r := 4.0 if i % 2 == 0 else 1.8
		pts.append(at + Vector2(cos(a), sin(a)).rotated(ang) * r)
	draw_colored_polygon(pts, col)


func _draw_text() -> void:
	var c := size / 2.0
	# 悬停：聚过来的东西随季节——春花瓣、夏萤火虫、秋落叶打旋、冬雪花闪光
	if on > 0.01:
		var tw := _label_width(18)
		for k in 7:
			var a := t * (0.9 + k * 0.17) + k * 0.9
			var r := Vector2(tw * 0.6 + 8.0 + 6.0 * sin(t * 2.0 + k), 12.0 + 3.0 * cos(t * 1.7 + k))
			var p := c + Vector2(cos(a) * r.x, sin(a) * r.y) * lerpf(2.2, 1.0, on)
			match season:
				"spring":
					_petal(p, a * 2.0, Color(1.0, 0.82, 0.88, on))
				"autumn":
					_leaf(p, a * 3.0, Color(0.82, 0.38, 0.16, on) if k % 2 == 0 else Color(0.89, 0.64, 0.17, on))
				"winter":
					var tw2 := 0.5 + 0.5 * sin(t * 6.0 + k * 1.7)
					draw_circle(p, 3.0, Color(1, 1, 1, 0.18 * on))
					for d in [Vector2(2.6, 0), Vector2(0, 2.6)]:
						draw_line(p - d * tw2, p + d * tw2, Color(1, 1, 1, 0.9 * on), 1.0, true)
				_:
					draw_circle(p, 5.0, Color(0.85, 1.0, 0.45, 0.25 * on))
					draw_circle(p, 1.6, Color(0.95, 1.0, 0.7, 1.0 * on))
	_draw_label(c + Vector2(0, 5), 18, 1.0 + 0.1 * on)


func _label_width(fs: int) -> float:
	return font_ref.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if font_ref != null else 0.0


## 浮字：一圈淡光晕、柔和的深色描边，中间是浅色字；on 越大越亮。
func _draw_label(center: Vector2, fs: int, grow: float) -> void:
	if font_ref == null or label == "": return
	var size_px := int(round(fs * grow))
	var tw := font_ref.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var at := center - Vector2(tw / 2.0, -size_px * 0.35)
	var glow := Color(1.0, 0.95, 0.75, 0.10 + 0.18 * on)
	for k in 8:
		var o := Vector2.from_angle(TAU * k / 8.0) * 2.5
		draw_string(font_ref, at + o, label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, glow)
	draw_string_outline(font_ref, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color(0.13, 0.2, 0.22, 0.75))
	draw_string(font_ref, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color("f4ecd6").lerp(Color("fffbe8"), on))
