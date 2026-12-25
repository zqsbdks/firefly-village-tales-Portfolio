extends Control
## 读档、选人物、创建人物三页上的小图标（2026-11-12）：有美术图（assets/ui/ur_ic_<名>.png）就画图，没有先用简单线条画个替身。
## 名：plus 新建、play 继续、trash 删除、person 名字、film 开场动画、sprout 开始、back 返回。
const UiSkin = preload("res://ui/components/ui_skin.gd")

var kind := ""
var tint := Color.WHITE


static func make(kind_value: String, side: float, tint_value := Color.WHITE) -> Control:
	var g = load("res://ui/clear_farm/start_glyph.gd").new()
	g.kind = kind_value
	g.tint = tint_value
	g.custom_minimum_size = Vector2(side, side)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return g


func _draw() -> void:
	var art := UiSkin.tex("ur_ic_" + kind)
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	if art != null:
		var k := s / maxf(art.get_width(), art.get_height())
		var wh := Vector2(art.get_width(), art.get_height()) * k
		draw_texture_rect(art, Rect2(o + (Vector2(s, s) - wh) / 2.0, wh), false, tint)
		return
	var w := maxf(1.2, s / 11.0)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match kind:
		"plus":
			var g := Color("78a548") * tint
			draw_line(p.call(0.5, 0.18), p.call(0.5, 0.82), g, w * 1.8, true)
			draw_line(p.call(0.18, 0.5), p.call(0.82, 0.5), g, w * 1.8, true)
		"play":
			draw_colored_polygon(PackedVector2Array([p.call(0.3, 0.2), p.call(0.3, 0.8), p.call(0.78, 0.5)]), Color("7a4a22") * tint)
		"trash":
			var c := Color("6b5a44") * tint
			draw_rect(Rect2(p.call(0.27, 0.32), Vector2(0.46, 0.52) * s), c, false, w)
			draw_line(p.call(0.18, 0.28), p.call(0.82, 0.28), c, w, true)
			draw_line(p.call(0.4, 0.2), p.call(0.6, 0.2), c, w, true)
			for x in [0.41, 0.5, 0.59]: draw_line(p.call(x, 0.42), p.call(x, 0.74), c, w * 0.7, true)
		"person":
			var c := Color("d39a45") * tint
			draw_circle(p.call(0.5, 0.33), s * 0.17, c)
			var body := PackedVector2Array()
			for i in 13:
				var a := PI + PI * i / 12.0
				body.append(p.call(0.5 + cos(a) * 0.3, 0.86 + sin(a) * 0.28))
			draw_colored_polygon(body, c)
		"film":
			var c := Color("6b5a44") * tint
			draw_rect(Rect2(p.call(0.12, 0.24), Vector2(0.76, 0.52) * s), c, false, w)
			for x in [0.2, 0.36, 0.52, 0.68]:
				draw_rect(Rect2(p.call(x, 0.29), Vector2(0.08, 0.06) * s), c)
				draw_rect(Rect2(p.call(x, 0.65), Vector2(0.08, 0.06) * s), c)
			draw_colored_polygon(PackedVector2Array([p.call(0.43, 0.41), p.call(0.43, 0.59), p.call(0.58, 0.5)]), c)
		"sprout":
			var g := Color("5f9a3a") * tint
			draw_line(p.call(0.5, 0.85), p.call(0.5, 0.45), g, w * 1.2, true)
			_leaf(p.call(0.36, 0.42), s * 0.17, -0.5, g)
			_leaf(p.call(0.64, 0.36), s * 0.19, 0.5, g)
		"box", "box_on":
			var c := Color("8a6a44") * tint
			var r := Rect2(p.call(0.14, 0.14), Vector2(0.72, 0.72) * s)
			draw_rect(r, Color(1, 0.98, 0.92, 0.9) * tint)
			draw_rect(r, c, false, w)
			if kind == "box_on":
				var red := Color("c0392b") * tint
				draw_polyline(PackedVector2Array([p.call(0.26, 0.5), p.call(0.44, 0.7), p.call(0.86, 0.16)]), red, w * 2.0, true)
		"back":
			var c := Color("6b4a2a") * tint
			draw_line(p.call(0.25, 0.5), p.call(0.78, 0.5), c, w * 1.4, true)
			draw_line(p.call(0.25, 0.5), p.call(0.45, 0.3), c, w * 1.4, true)
			draw_line(p.call(0.25, 0.5), p.call(0.45, 0.7), c, w * 1.4, true)


func _leaf(c: Vector2, r: float, ang: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(c + Vector2(cos(a) * r, sin(a) * r * 0.5).rotated(ang))
	draw_colored_polygon(pts, col)
