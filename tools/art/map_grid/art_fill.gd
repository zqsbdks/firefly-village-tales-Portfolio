@tool
extends Node2D
## 地图美术的按格铺纹理（2026-11-08）：山岩顶面、木板桥面、补地面这类按格子铺的一片，按世界坐标从一张无缝纹理里取，
## 一格一块铺在给的格子上（cells 是格坐标），所以相邻格的纹理接得上。
## 和外面相邻的那几条边各画一道深色细线（edge_dark 深浅、edge_px 宽），让这一片和周围分开；
## lip 大于 0 时朝南的边下面再接一道同纹理压暗的厚边（桥沿、岩顶的侧面，四分之三俯视看得到的那一面）。
## 放在“贴地”或“桥码头”层（地面之上、人之下）。

@export var texture: Texture2D
@export var cells := PackedVector2Array()
## 纹理多少世界单位一循环（512 像素的纹理 = 128 单位）。
@export var period := 128.0
## 边线的深浅（0 = 不画）。
@export var edge_dark := 0.18
## 边线宽（世界单位）。
@export var edge_px := 2.0
## 朝南边下面的厚边（世界单位，0 = 不画）。
@export var lip := 0.0
## 整片乘上的颜色（不用 modulate，免得运行时被改掉）。
@export var tint := Color.WHITE


func _draw() -> void:
	if texture == null:
		return
	var tw := float(texture.get_width())
	var th := float(texture.get_height())
	var inside := {}
	for c in cells:
		inside[Vector2i(c)] = true
	var size := 16.0 / period * tw
	for c in cells:
		var cell := Vector2i(c)
		var p := Vector2(cell) * 16.0
		var u := fposmod(p.x, period) / period * tw
		var v := fposmod(p.y, period) / period * th
		draw_texture_rect_region(texture, Rect2(p, Vector2(16, 16)), Rect2(u, v, size, size), tint)
		if lip > 0.0 and not inside.has(cell + Vector2i(0, 1)):
			draw_texture_rect_region(texture, Rect2(p + Vector2(0, 16), Vector2(16, lip)), Rect2(u, v, size, size * lip / 16.0), tint * Color(0.55, 0.55, 0.55))
			draw_rect(Rect2(p + Vector2(0, 16 + lip - 1.0), Vector2(16, 1.0)), Color(0, 0, 0, 0.35))
	if edge_dark <= 0.0:
		return
	var line := Color(0, 0, 0, edge_dark)
	for c in cells:
		var cell := Vector2i(c)
		var p := Vector2(cell) * 16.0
		if not inside.has(cell + Vector2i(0, -1)): draw_rect(Rect2(p, Vector2(16, edge_px)), line)
		if not inside.has(cell + Vector2i(0, 1)): draw_rect(Rect2(p + Vector2(0, 16 - edge_px), Vector2(16, edge_px)), line)
		if not inside.has(cell + Vector2i(-1, 0)): draw_rect(Rect2(p, Vector2(edge_px, 16)), line)
		if not inside.has(cell + Vector2i(1, 0)): draw_rect(Rect2(p + Vector2(16 - edge_px, 0), Vector2(edge_px, 16)), line)
