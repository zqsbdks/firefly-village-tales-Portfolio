@tool
extends Node2D
## 室内光影（2026-11-22 朝仓家加密样板，build_room_art.gd 按布局填数据）：只画画面，不管挡路。摆在贴地层之后、摆设层之前。
## - 一直有：后墙墙根暗带、家具接地影；
## - 白天：窗户照到地板上的斜光柱；天黑前两小时渐弱，天黑（config/furniture_interact.json 的 dark_from）起没有；早上 dark_to 起渐强；
## - 夜里：窗玻璃压一层深蓝，窗外是暗的。
## 夜里屋里压暗和灯光晕不在这里：farm.gd 的 _area_tint 压暗，room_lights.gd 按 config/room_lights.json 登记的灯具亮灯、画光晕。
## 单位是世界单位（每格 16）。

const T := 16.0
const SHADE := Color(0.10, 0.05, 0.02)
const SUN := Color(1.0, 0.93, 0.74)
const NIGHT_PANE := Color(0.06, 0.08, 0.20)
const Env := preload("res://tools/art/map_format/map_env.gd")
const FurnitureSwitch := preload("res://runtime/furniture_switch.gd")

## 每间地面（格）：上沿没有同屋地面的格子画墙根暗带。
@export var rooms: Array[Rect2i] = []
## 家具脚底占地（格）：底排下沿画一道椭圆接地影。
@export var feet: Array[Rect2i] = []
## 窗户：x 为窗中点（世界单位），y 为这面墙和地面交界（世界单位），z 为窗宽（世界单位）。
@export var windows: PackedVector3Array = PackedVector3Array()
## 窗户画面所在的矩形（世界单位），夜里压暗。
@export var panes: Array[Rect2] = []

var _day := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## 白天程度 0～1：天黑前 120 分钟起渐弱，天黑后 0；早上 dark_to 起 120 分钟渐强。
static func daylight(minute: int) -> float:
	var r: Dictionary = FurnitureSwitch.rules()
	var dusk := int(r.get("dark_from", 1080))
	var dawn := int(r.get("dark_to", 330))
	var m := minute % 1440
	if m < dawn or m >= dusk: return 0.0
	return clampf(minf(float(m - dawn), float(dusk - m)) / 120.0, 0.0, 1.0)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree(): return
	var d := daylight(Env.minute)
	if absf(d - _day) > 0.01 or (d != _day and (d == 0.0 or d == 1.0)):
		_day = d
		queue_redraw()


func _draw() -> void:
	_wall_base()
	for f in feet:
		_contact(f)
	if _day > 0.0:
		for w in windows:
			_shaft(w, _day)
	if _day < 1.0:
		for p in panes:
			draw_rect(p.grow(-0.5), Color(NIGHT_PANE, 0.72 * (1.0 - _day)))


## 墙根：地面最上一排往下 10 单位渐淡，墙面最下 3 单位压一道深色。
func _wall_base() -> void:
	var cells := {}
	for r in rooms:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): cells[Vector2i(x, y)] = true
	for c: Vector2i in cells:
		if cells.has(c + Vector2i.UP): continue
		var p := Vector2(c) * T
		_grad(Rect2(p.x, p.y, T, 10.0), Color(SHADE, 0.34), Color(SHADE, 0.0))
		_grad(Rect2(p.x, p.y - 3.0, T, 3.0), Color(SHADE, 0.0), Color(SHADE, 0.30))


## 接地影：占地底排下沿一道扁椭圆，两层叠出柔边。
func _contact(f: Rect2i) -> void:
	var cx := (f.position.x + f.size.x / 2.0) * T
	var cy := f.end.y * T - 2.5
	var rx := f.size.x * T * 0.5 + 1.5
	for k in 2:
		var s := 1.0 - 0.18 * k
		_ellipse(Vector2(cx, cy), rx * s, 5.0 * s, Color(SHADE, 0.20 + 0.10 * k))


## 窗光：从墙根往前下方斜投的一块亮斑，近墙亮、远处淡。
func _shaft(w: Vector3, k: float) -> void:
	var half := w.z * 0.5
	var top := w.y + 1.0
	var length := 3.4 * T
	var skew := 0.9 * T
	var pts := PackedVector2Array([Vector2(w.x - half, top), Vector2(w.x + half, top),
		Vector2(w.x + half + skew, top + length), Vector2(w.x - half + skew, top + length)])
	var c0 := Color(SUN, 0.42 * k)
	var c1 := Color(SUN, 0.0)
	draw_polygon(pts, PackedColorArray([c0, c0, c1, c1]))
	# 窗格：中间两道竖向暗条，让光斑看得出是窗户投下来的。
	for side: float in [-1.0, 1.0]:
		var x: float = w.x + side * half / 3.0
		var bar := PackedVector2Array([Vector2(x - 0.6, top), Vector2(x + 0.6, top),
			Vector2(x + 0.6 + skew, top + length), Vector2(x - 0.6 + skew, top + length)])
		var b0 := Color(SHADE, 0.14 * k)
		draw_polygon(bar, PackedColorArray([b0, b0, Color(SHADE, 0.0), Color(SHADE, 0.0)]))


func _grad(r: Rect2, top: Color, bottom: Color) -> void:
	var p := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	draw_polygon(p, PackedColorArray([top, top, bottom, bottom]))


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)
