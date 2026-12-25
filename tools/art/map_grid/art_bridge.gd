@tool
extends Node2D
## 地图美术的桥（美术标准 §9：桥画在水面之上、人之下，横平竖直；2026-11-08）。
## 一张定稿的木桥图掐头去尾：两头的石墩各取 cap 源像素，中间的桥板一段段接到需要的长度，不拉伸。
## vertical 为真是南北向的桥（图本身就是竖的），假时是东西向的桥（用横桥图，左右两头取石墩、中间接桥板）。

@export var texture: Texture2D
@export var length_px := 256.0
@export var cap := 64
@export var vertical := true


func _draw() -> void:
	if texture == null:
		return
	var w := float(texture.get_width())
	var h := float(texture.get_height())
	var s := 0.25
	if vertical:
		draw_texture_rect_region(texture, Rect2(0, 0, w * s, cap * s), Rect2(0, 0, w, cap))
		draw_texture_rect_region(texture, Rect2(0, (length_px - cap) * s, w * s, cap * s), Rect2(0, h - cap, w, cap))
		var mid := h - 2.0 * cap
		var y := float(cap)
		while y < length_px - cap - 0.5:
			var seg := minf(mid, length_px - cap - y)
			draw_texture_rect_region(texture, Rect2(0, y * s, w * s, seg * s), Rect2(0, cap, w, seg))
			y += seg
	else:
		draw_texture_rect_region(texture, Rect2(0, 0, cap * s, h * s), Rect2(0, 0, cap, h))
		draw_texture_rect_region(texture, Rect2((length_px - cap) * s, 0, cap * s, h * s), Rect2(w - cap, 0, cap, h))
		var mid := w - 2.0 * cap
		var x := float(cap)
		while x < length_px - cap - 0.5:
			var seg := minf(mid, length_px - cap - x)
			draw_texture_rect_region(texture, Rect2(x * s, 0, seg * s, h * s), Rect2(cap, 0, seg, h))
			x += seg
