extends PointLight2D
## 会跳的火光点光源（2026-11-17 光照整改）：灯笼、石灯笼里是火，照亮的范围跟着火苗不规则地跳（light_kit.gd 的 flicker）。
## 用法：PointLight2D 设好 energy 后 set_script 换成这个，base 记下原来的强度。

const LightKit := preload("res://tools/art/map_format/light_kit.gd")

var base := -1.0
var _t := 0.0
var _seed := 0.0


func _ready() -> void:
	if base < 0.0: base = energy
	_seed = global_position.x * 0.37 + global_position.y


func _process(delta: float) -> void:
	if not visible or not enabled: return
	_t += delta
	energy = base * LightKit.flicker(_t, _seed)
