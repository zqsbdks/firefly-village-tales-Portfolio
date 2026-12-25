extends RefCounted
## 家具开关的光晕（2026-11-16）：一张中间亮、往外平滑变暗的圆形渐变图，按半径缩放、按颜色和强度染色画（加亮混合）。
## 原来几圈实心圆叠出来的光边上一圈一圈的硬边，换成这张就是柔和的一团。

## 2026-11-17 光照整改：128 像素 4 级渐变放大后还看得出一圈圈，换成 light_kit.gd 的 256 像素平滑光斑（带抖动）。
const LightKit := preload("res://tools/art/map_format/light_kit.gd")

static func tex() -> Texture2D:
	return LightKit.soft_glow()

## 在 node 上画一团光：at 中心，r 半径，c 颜色，a 强度（0～1）。
static func draw(node: CanvasItem, at: Vector2, r: float, c: Color, a: float) -> void:
	node.draw_texture_rect(tex(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0)))
