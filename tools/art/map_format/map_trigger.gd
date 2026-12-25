@tool
extends Node2D
## 触发点：门（进屋）、出口（换地图）、查看（告示板、邮筒这类按键看的）、踩上（走进去就触发）。
## 位置对齐格子左上角，size 是占几格；target_map、target_point 是去哪张图、到那张图的哪个到达点，text 是查看时的文字。
## 编辑器里勾了地图的 show_data、游戏里按 F3 时画成带字的框。

const COLORS := {"门": Color(0.95, 0.55, 0.2), "出口": Color(0.3, 0.75, 1.0), "查看": Color(0.9, 0.9, 0.3), "踩上": Color(0.8, 0.4, 0.9)}

@export_enum("门", "出口", "查看", "踩上") var kind := "门":
	set(v):
		kind = v
		queue_redraw()
@export var size := Vector2i(1, 1):
	set(v):
		size = v
		queue_redraw()
@export var target_map := ""
@export var target_point := ""
@export var text := ""


func origin() -> Vector2i:
	return Vector2i((position / 16.0).floor())


func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var o := origin()
	for y in size.y:
		for x in size.x:
			out.append(o + Vector2i(x, y))
	return out


func _draw() -> void:
	var col: Color = COLORS.get(kind, Color.WHITE)
	var r := Rect2(Vector2.ZERO, Vector2(size) * 16.0)
	draw_rect(r, Color(col, 0.25))
	draw_rect(r, col, false, 0.8)
	var label := kind + ("→" + target_map if target_map != "" else ("：" + text if text != "" else ""))
	draw_set_transform(Vector2(1, 6), 0.0, Vector2.ONE * 0.25)
	draw_string_outline(ThemeDB.fallback_font, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color.BLACK)
	draw_string(ThemeDB.fallback_font, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
