@tool
extends Node2D
## 云隐温泉整张图的淡雾（2026-11-12）：两层程序生成的无缝噪声雾，白色、很淡，速度不同慢慢横着飘。
## 放在“贴地”层：画在地面之上、摆设和人之下，人和互动点始终看得清。area 是铺满的范围（世界坐标）。

@export var area := Rect2(0, 0, 1280, 896)
@export var strength := 0.34

var _time := 0.0
var _tex: Texture2D


func _ready() -> void:
	_tex = fog_texture()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


static func fog_texture() -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.012
	n.fractal_octaves = 3
	var img := n.get_seamless_image(256, 256)
	img.convert(Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var v := clampf((img.get_pixel(x, y).r - 0.42) * 2.4, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, v))
	return ImageTexture.create_from_image(img)


func _draw() -> void:
	if _tex == null: _tex = fog_texture()
	for layer in 2:
		var speed := 5.0 if layer == 0 else -3.5
		var off := Vector2(fposmod(_time * speed + layer * 90.0, 256.0), fposmod(_time * speed * 0.3 + layer * 40.0, 256.0))
		var r := Rect2(area.position - Vector2(256, 256) + off, area.size + Vector2(512, 512))
		draw_texture_rect(_tex, r, true, Color(1, 1, 1, strength * (1.0 if layer == 0 else 0.7)))
