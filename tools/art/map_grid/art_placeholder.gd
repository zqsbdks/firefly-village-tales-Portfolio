@tool
extends Node2D
## 还没画的家具、墙上挂件、楼梯的色块占位（2026-11-09，用户：没有美术的地方先用色块代替，同样的占地、碰撞和位置，以后换图不用再挪）。
## 放在摆设层（position 是脚底：占的格下沿正中），按 kind 定颜色和高矮，画一个正面加顶面的方块，上面写名字；
## 墙上的（wall = true）放在贴地层，position 是底边正中，画一块平的。挡路由布局的“L”格管，这里只画画面。
## 正式图画好后换成图（build_room_art.gd 按 maps_interiors.py 的 furniture 摆），位置不用动。

const KINDS := {
	"床": [Color("9fc3e0"), 8.0], "柜": [Color("b58a5a"), 22.0], "桌": [Color("d9b77a"), 10.0], "椅": [Color("d98c7a"), 10.0],
	"专属": [Color("c792c9"), 14.0], "厨": [Color("e0a060"), 14.0], "家电": [Color("9aa6b2"), 16.0], "植物": [Color("7fb069"), 18.0],
	"杂物": [Color("c8b27a"), 8.0], "墙饰": [Color("d8b4e0"), 0.0], "门": [Color("7a5a3a"), 0.0], "楼梯": [Color("a09a90"), 0.0],
}

@export var cells := Vector2i(1, 1)
@export var kind := "柜"
@export var label := ""
@export var wall := false
@export var wall_size := Vector2(1, 1)


func _draw() -> void:
	var c: Color = KINDS.get(kind, KINDS["柜"])[0]
	var edge := c.darkened(0.45)
	var font := ThemeDB.fallback_font
	if kind == "楼梯":
		_stairs(c, edge, font)
		return
	if wall:
		var r := Rect2(-wall_size.x * 8.0, -wall_size.y * 16.0, wall_size.x * 16.0, wall_size.y * 16.0)
		draw_rect(r, c)
		draw_rect(r, edge, false, 0.5)
		if kind == "门":
			draw_rect(r.grow(-1.5), c.lightened(0.12), false, 0.5)
			draw_circle(Vector2(r.end.x - 3.0, r.get_center().y), 0.8, Color("e8d090"))
		_text(font, label, Vector2(0, r.get_center().y), r.size.x)
		return
	var w := cells.x * 16.0 - 2.0
	var d := cells.y * 16.0 * 0.55
	var hgt: float = KINDS.get(kind, KINDS["柜"])[1]
	var front := Rect2(-w / 2.0, -hgt - 1.0, w, hgt)
	var top := Rect2(-w / 2.0, -hgt - 1.0 - d, w, d)
	draw_rect(Rect2(-w / 2.0 + 1.0, -1.5, w, 2.0), Color(0, 0, 0, 0.18))
	draw_rect(top, c.lightened(0.18))
	draw_rect(front, c)
	draw_rect(Rect2(top.position, Vector2(w, d + hgt)), edge, false, 0.5)
	draw_line(front.position, Vector2(front.end.x, front.position.y), edge, 0.5)
	_text(font, label, Vector2(0, top.get_center().y + (hgt * 0.5 if d < 8.0 else 0.0)), w)


func _stairs(c: Color, edge: Color, font: Font) -> void:
	var w := cells.x * 16.0
	var up := label == "上楼"
	# 上楼：从脚下这格往上画进墙面，台阶一级比一级高；下楼：在地上开一个口，台阶往下变暗
	var r := Rect2(-w / 2.0, -16.0 - (24.0 if up else 0.0), w, 16.0 + (24.0 if up else 0.0))
	draw_rect(r, c.darkened(0.0 if up else 0.35))
	var steps := 6 if up else 4
	for i in steps:
		var y := r.end.y - (i + 1) * r.size.y / steps
		var shade := c.lightened(0.05 * i) if up else c.darkened(0.08 * i + 0.3)
		draw_rect(Rect2(r.position.x + 1.0, y, w - 2.0, r.size.y / steps - 0.6), shade)
		draw_line(Vector2(r.position.x + 1.0, y), Vector2(r.end.x - 1.0, y), edge, 0.5)
	draw_rect(r, edge, false, 0.8)
	_text(font, label, Vector2(0, r.end.y - 6.0), w)


func _text(font: Font, s: String, center: Vector2, width: float) -> void:
	if s == "":
		return
	var size := 5
	var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	while tw > width - 1.0 and size > 3:
		size -= 1
		tw = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var lines := [s]
	if tw > width - 1.0 and s.length() > 3:
		var half := s.length() / 2
		lines = [s.substr(0, half), s.substr(half)]
	# 镜头放大 4 倍看，字按 4 倍字号画再缩回来，免得糊
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.25, 0.25))
	for i in lines.size():
		var lw := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size * 4).x
		var y := center.y + (i - (lines.size() - 1) / 2.0) * (size + 0.5) + size * 0.35
		draw_string(font, Vector2(center.x * 4.0 - lw / 2.0, y * 4.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size * 4, Color("2a1e14"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
