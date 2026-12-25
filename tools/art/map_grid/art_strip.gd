@tool
extends Node2D
## 地图美术的横条（2026-11-08）：石垣这类能左右无缝相接的横条，沿一道坎一段段接到需要的长度，不拉伸。
## position 是这一段的左下角（坎那一行的底边），图往上画；放在“摆设”层按底边和人前后排。

@export var texture: Texture2D
@export var length_px := 256.0
## 从图的第几个像素开始接（相邻几段错开，看不出重复）。
@export var start_px := 0.0
## 画的时候乘上的颜色（洞里压暗用；不用 modulate，免得运行时被改掉）。
@export var tint := Color.WHITE


func _draw() -> void:
	if texture == null:
		return
	var w := float(texture.get_width())
	var h := float(texture.get_height())
	var s := 0.25
	var x := 0.0
	var u := fposmod(start_px, w)
	while x < length_px - 0.5:
		var seg := minf(w - u, length_px - x)
		draw_texture_rect_region(texture, Rect2(x * s, -h * s, seg * s, h * s), Rect2(u, 0, seg, h), tint)
		x += seg
		u = 0.0
