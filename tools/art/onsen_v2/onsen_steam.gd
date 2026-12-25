@tool
extends Node2D
## 云隐温泉的白汽（2026-11-12）：每个冒汽点一直往上冒半透明的白色软团，冒起、变大、变淡后消失，程序画，不用图。
## emitters 每项 Vector3(x, y, 种类)，世界坐标；种类 0 喷气孔（急、高、密）、1 泉池（缓、贴着水面横飘）、2 木槽（缓、低）、3 泥泉（少）。
## 冒汽点都在挡路格上（人走不到底下），白团很淡，不挡人。放在“最前”层。

@export var emitters := PackedVector3Array()
## 整体浓淡（下雨、下雪时可以调大）。
@export var strength := 1.0

const COUNT := [7, 5, 4, 2]
const LIFE := [3.0, 4.6, 4.0, 3.4]
const RISE := [72.0, 44.0, 38.0, 22.0]
const SIZE0 := [8.5, 10.5, 8.5, 6.0]
const ALPHA := [1.0, 0.9, 0.85, 0.6]
const DRIFT := [4.0, 6.0, 4.0, 2.0]

var _time := 0.0
var _puff: Texture2D


func _ready() -> void:
	_puff = puff_texture()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


static func puff_texture() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2(x + 0.5 - 16.0, y + 0.5 - 16.0).length() / 16.0
			var a := clampf(1.0 - r, 0.0, 1.0)
			# 中间白、外圈一道淡蓝灰（叠在白黄色的硫磺地、钙华上也看得出一团团汽）
			var rim := clampf((r - 0.45) / 0.4, 0.0, 1.0)
			var c := Color(1, 1, 1).lerp(Color(0.58, 0.64, 0.74), rim * 0.9)
			c.a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _draw() -> void:
	if _puff == null: _puff = puff_texture()
	for i in emitters.size():
		var e: Vector3 = emitters[i]
		var kind := clampi(int(e.z), 0, 3)
		var n: int = COUNT[kind]
		for k in n:
			var ph: float = fposmod(_time / LIFE[kind] + float(k) / n + float(i) * 0.37, 1.0)
			var drift: float = sin(_time * 0.6 + i * 1.3 + k * 2.1) * DRIFT[kind] * ph
			var pos := Vector2(e.x + drift, e.y - RISE[kind] * ph)
			var s: float = SIZE0[kind] * (1.0 + 1.6 * ph)
			var a: float = ALPHA[kind] * sin(ph * PI) * strength
			draw_texture_rect(_puff, Rect2(pos - Vector2(s, s), Vector2(s, s) * 2.0), false, Color(1, 1, 1, a))
