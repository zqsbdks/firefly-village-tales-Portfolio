@tool
extends Node2D
## 地图美术的地面影子（美术标准 §12.4，2026-11-08）：树、灌木、房子落到地上的影子由程序画，素材里不画。
## 一个节点画整张图的影子：每个影子是一个横向椭圆，往外渐隐；颜色统一 (0.05, 0.12, 0.08)。
## shapes 每项 Vector4(中心 x, 中心 y, 半宽, 半高)，alphas 是各自的浓度。

const COLOR := Color(0.05, 0.12, 0.08)

@export var shapes := PackedVector4Array()
@export var alphas := PackedFloat32Array()


func _draw() -> void:
	for i in shapes.size():
		var s: Vector4 = shapes[i]
		var a: float = alphas[i] if i < alphas.size() else 0.3
		# 三圈由外往里叠，边上淡、中间浓。
		for k in 3:
			var f := 1.0 - k * 0.22
			_ellipse(Vector2(s.x, s.y), s.z * f, s.w * f, a * 0.34)


func _ellipse(c: Vector2, rx: float, ry: float, a: float) -> void:
	var pts := PackedVector2Array()
	for k in 20:
		var t := TAU * k / 20.0
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	draw_colored_polygon(pts, Color(COLOR, a))
