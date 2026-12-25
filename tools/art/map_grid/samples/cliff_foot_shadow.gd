extends Node2D
## 台地墙脚投影（2026-11-22 北阶试做第二关，主管：墙脚投影由程序按墙脚轮廓画，沿拐角走，在阶口断开；下层贴墙一格明显压暗）。
## 左上方受光：南面墙脚往南投一条（贴墙一格压暗四到七成，再大半格淡出），东侧边往东投一条窄的（背光那面），东南角用扇形接上；
## 西侧边受光面不投；石阶那几列断开，断口两边各淡出 0.3 格。画在“地面”节点最后（地面、池岸之上，人和摆设之下）。

@export var foot_y := 384.0              # 南面墙脚（世界单位）
@export var x0 := 64.0                   # 南面墙西头
@export var x1 := 1024.0                 # 南面墙东头（东侧边所在的竖线）
@export var east_top := -16.0            # 东侧边往北到哪
@export var gaps: Array[Vector2] = []    # 断开的区间（石阶）[x 起, x 止]
const DEEP := 0.74
const NEAR := 16.0                       # 贴墙一整格都明显压暗（世界单位）
const FAR := 26.0                        # 南面投影长度（贴墙一格明显压暗，再大半格淡出）
const SIDE := 22.0                       # 东侧边投影宽度（主管：转角影子边是硬的，加宽让它绕过转角慢慢淡出）
const TAPER := 5.0


func _draw() -> void:
	var c0 := Color(0.05, 0.07, 0.04, DEEP)
	var c1 := Color(0.05, 0.07, 0.04, DEEP * 0.62)
	var cz := Color(0.05, 0.07, 0.04, 0.0)
	# 南面：按 2 单位一竖条画，断口和两头淡出
	var x := x0
	while x < x1:
		var w := minf(2.0, x1 - x)
		var k := _fade(x + w * 0.5)
		if k > 0.0:
			var a := Color(c0.r, c0.g, c0.b, c0.a * k)
			var b := Color(c1.r, c1.g, c1.b, c1.a * k)
			_quad(Vector2(x, foot_y), Vector2(x + w, foot_y + NEAR), a, b)
			_quad(Vector2(x, foot_y + NEAR), Vector2(x + w, foot_y + FAR), b, cz)
		x += w
	# 东侧边：往东一条窄投影
	var pts := PackedVector2Array([Vector2(x1, east_top), Vector2(x1 + SIDE, east_top), Vector2(x1 + SIDE, foot_y), Vector2(x1, foot_y)])
	draw_polygon(pts, PackedColorArray([c1, cz, cz, c1]))
	# 东南角：扇形把两条接起来
	var fan := PackedVector2Array([Vector2(x1, foot_y)])
	var cols := PackedColorArray([c0])
	for i in 9:
		var t := i / 8.0 * PI * 0.5
		fan.append(Vector2(x1, foot_y) + Vector2(cos(t) * SIDE, sin(t) * FAR))
		cols.append(cz)
	draw_polygon(fan, cols)


func _fade(x: float) -> float:
	var k := clampf((x - x0) / TAPER, 0.0, 1.0)
	for g in gaps:
		if x > g.x - TAPER and x < g.y + TAPER:
			if x >= g.x and x <= g.y: return 0.0
			k = minf(k, clampf(minf(absf(x - g.x), absf(x - g.y)) / TAPER, 0.0, 1.0))
	return k


func _quad(a: Vector2, b: Vector2, top: Color, bottom: Color) -> void:
	var pts := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))
