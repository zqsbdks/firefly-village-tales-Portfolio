@tool
extends Node2D
## 点位：到达点（从门、出口进来站在哪）、地点（NPC 日程、剧情过场用的有名字的位置）、烟囱冒烟点、路灯和窗户亮灯的位置。
## 位置可以不在格子正中。编辑器里勾了地图的 show_data、游戏里按 F3 时画成带字的小圆点。

const COLORS := {"到达点": Color(0.25, 0.6, 1.0), "地点": Color(1.0, 0.8, 0.2), "烟囱": Color(0.85, 0.85, 0.85),
	"路灯光": Color(1.0, 0.95, 0.5), "窗户光": Color(1.0, 0.65, 0.3)}

@export_enum("到达点", "地点", "烟囱", "路灯光", "窗户光") var kind := "地点":
	set(v):
		kind = v
		queue_redraw()
@export var point_name := "":
	set(v):
		point_name = v
		queue_redraw()


func _draw() -> void:
	var col: Color = COLORS.get(kind, Color.WHITE)
	draw_circle(Vector2.ZERO, 2.5, col)
	draw_arc(Vector2.ZERO, 2.5, 0.0, TAU, 16, Color.BLACK, 0.6)
	# 字按 4 倍大小写、再缩回来，放大看时不糊。
	draw_set_transform(Vector2(3.5, -1.5), 0.0, Vector2.ONE * 0.25)
	var label := point_name if point_name != "" else kind
	draw_string_outline(ThemeDB.fallback_font, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color.BLACK)
	draw_string(ThemeDB.fallback_font, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
