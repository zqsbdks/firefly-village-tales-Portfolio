@tool
extends Node2D
## 正式农场灰盒的显示（2026-11-05）：按格子画色块，再画虚线框、写名字。只管看，挡路、能不能锄地等都在地图的数据层里。
## 放在“地面”下面一层之上、玩家地砖和耕地之下，试玩时锄地、铺地砖照样看得见。以后正式出图了，删掉这个节点就行。

const TILE := 16.0

@export var cols := 96
## 每格一个字节，是 farm_formal_layout.json 里的格子代码（一个字母）。
@export var cells := PackedByteArray()
## 格子代码 → 颜色。
@export var palette := {}
## [文字, 格坐标 x, 格坐标 y, 字号（世界单位）]
@export var labels: Array = []
## [[x0, y0, x1, y1], 颜色]
@export var dashed: Array = []
## 画不画格子线（2026-11-08 出了美术的地图关掉，只剩还没画的色块）。
@export var grid := true


func _draw() -> void:
	if cols <= 0 or cells.is_empty():
		return
	var rows := cells.size() / cols
	for i in cells.size():
		var c: Color = palette.get(cells[i], Color.MAGENTA)
		if c.a > 0.0: draw_rect(Rect2((i % cols) * TILE, (i / cols) * TILE, TILE, TILE), c)
	for x in (cols + 1 if grid else 0):
		draw_line(Vector2(x * TILE, 0), Vector2(x * TILE, rows * TILE), Color(0, 0, 0, 0.16 if x % 8 == 0 else 0.05), 0.5)
	for y in (rows + 1 if grid else 0):
		draw_line(Vector2(0, y * TILE), Vector2(cols * TILE, y * TILE), Color(0, 0, 0, 0.16 if y % 8 == 0 else 0.05), 0.5)
	for d in dashed:
		var r: Array = d[0]
		var a := Vector2(r[0], r[1]) * TILE
		var b := Vector2(r[2], r[3]) * TILE
		var c := Color(d[1])
		for seg in [[a, Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [b, Vector2(a.x, b.y)], [Vector2(a.x, b.y), a]]:
			draw_dashed_line(seg[0], seg[1], c, 1.5, 5.0)
	# 字按 4 倍字号画再缩回去：游戏镜头放大 4 倍时正好一比一，不会糊
	var font := ThemeDB.fallback_font
	for l in labels:
		var text: String = l[0]
		var size := float(l[3])
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * 4)).x / 4.0
		var p := Vector2(float(l[1]) * TILE - w / 2.0, float(l[2]) * TILE)
		draw_rect(Rect2(p + Vector2(-1.5, -size), Vector2(w + 3, size + 2.5)), Color(1, 1, 1, 0.78))
		draw_set_transform(p, 0.0, Vector2(0.25, 0.25))
		draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * 4), Color(0.12, 0.1, 0.08))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
