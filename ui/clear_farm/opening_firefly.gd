extends Node2D
## 开场到站那只萤火虫（2026-11-19）：复用钓鱼画面的 s_firefly 身子（翅膀两帧轮换）和 s_firefly_glow 柔光（加色叠在尾灯上），
## 在世界地图上飞；位置由 opening_village.gd 每帧挪，这里只管画、翅膀和一亮一灭。图没读到时画个程序光点。

const FishFx = preload("res://ui/components/fishing_fx.gd")
const FX_PX := 4.0 ## 地图世界：4 源像素 = 1 世界单位
const BODY_W := 6.5  ## 身子画多宽（世界单位）
const GLOW_W := 17.0
const TAIL := 0.3

var t := 0.0
var flip := false
var glow_node: Node2D


func _ready() -> void:
	z_index = 30
	glow_node = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_node.material = m
	glow_node.draw.connect(_draw_glow)
	add_child(glow_node)


func tick(delta: float) -> void:
	t += delta
	queue_redraw()
	if glow_node != null: glow_node.queue_redraw()


func _blink() -> float:
	return 0.7 + 0.3 * sin(t * 5.0)


func _draw() -> void:
	if FishFx.own("s_firefly"):
		var n := maxi(1, FishFx.frames("s_firefly"))
		var pose := 1 + int(t * 14.0) % 2
		FishFx.draw(self, "s_firefly", Vector2.ZERO, BODY_W, (6.0 + pose + 0.5) / n, flip)
	else:
		draw_circle(Vector2.ZERO, 1.2, Color(1.0, 1.0, 0.8))


func _draw_glow() -> void:
	var b := _blink()
	if FishFx.own("s_firefly_glow"):
		FishFx.draw(glow_node, "s_firefly_glow", Vector2(0.0, BODY_W * TAIL), GLOW_W * (0.7 + 0.75 * b), 0.75, false, 0.4 * b)
	else:
		glow_node.draw_circle(Vector2.ZERO, 5.0, Color(0.82, 1.0, 0.42, 0.35 * b))
