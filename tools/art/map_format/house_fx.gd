extends Node2D
## 房子上的小动画（2026-11-08，用户要房子有四季变化和动画）：烟囱冒烟、汤屋热气、灯塔夜里的灯光。
## 由 build_map_art.gd 按 HOUSE_FX 表挂在房子贴图下面；房子整体缩 0.25，这里的坐标、大小都按房子原图像素算。
## 只画东西，不挡路、不碰游戏数据。夜里靠 ui/clear_farm/farm.gd 的昼夜压暗节点（分组 day_tint）判断。
## 2026-11-13（用户：图上画了烟又加了会动的烟，叠在一起；要能动的东西多一点）：烟只在早饭、晚饭时冒（map_env.gd 的 cooking），
## 下雨天冒得少、颜色淡，大风天被吹斜、散得快；“减少动态效果”开着时不冒烟。图上画死的烟已从房子图上抹掉（art_work/house_smoke_fix_20261113/）。

const Env := preload("res://tools/art/map_format/map_env.gd")
const DayNight := preload("res://tools/art/map_format/map_daynight.gd")
const LightKit := preload("res://tools/art/map_format/light_kit.gd")

## lantern：石灯笼里的火（2026-11-13），天黑亮、火光一跳一跳，比路灯小、偏橙。
@export_enum("smoke", "steam", "lamp", "lantern") var kind := "smoke"
## 冒烟口宽度（原图像素）；热气按这个宽度散开。
@export var spread := 0.0

var _puffs: Array = []  # 每团：[位置, 已过秒, 寿命, 起始半径, 结束半径, 横向速度]
var _acc := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _ground_light: PointLight2D


func _ready() -> void:
	_rng.seed = hash(str(position)) + hash(kind)
	if kind == "lamp" or kind == "lantern":
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m
		# 照地面的那一大片光（2026-11-17）：中心在灯下地面（这个节点在灯头，贴图底边是地面），路灯约 3.5 格、石灯笼约 2.5 格
		var ground := Vector2(0, -position.y + 12.0)
		_ground_light = LightKit.ground_light(self, ground, 56.0 if kind == "lamp" else 40.0, LightKit.LAMP if kind == "lamp" else LightKit.FIRE)
	else:
		for i in 40:
			_step(0.1)  # 先预热，进图时烟已经飘起来（不在饭点就不会有）


func _process(delta: float) -> void:
	_step(delta)
	queue_redraw()


func _step(delta: float) -> void:
	_t += delta
	if kind == "lamp" or kind == "lantern":
		if _ground_light != null:
			var on := _night()
			_ground_light.visible = on
			if on: _ground_light.energy = 1.1 if kind == "lamp" else 0.95 * LightKit.flicker(_t, position.x * 0.37 + position.y)
		return
	var rate := 1.4 if kind == "smoke" else 3.5
	if kind == "smoke":
		if Env.reduced or not Env.cooking(): rate = 0.0
		elif Env.raining(): rate *= 0.5
	elif Env.reduced:
		rate *= 0.4
	_acc += delta * rate
	while _acc >= 1.0:
		_acc -= 1.0
		var life := _rng.randf_range(2.8, 3.6) if kind == "smoke" else _rng.randf_range(1.6, 2.4)
		var r0 := _rng.randf_range(22.0, 30.0) if kind == "smoke" else _rng.randf_range(24.0, 34.0)
		_puffs.append([Vector2(_rng.randf_range(-spread * 0.5, spread * 0.5), 0.0), 0.0, life, r0, r0 * _rng.randf_range(2.4, 3.0), _rng.randf_range(4.0, 14.0)])
	var keep: Array = []
	for p in _puffs:
		p[1] += delta
		if p[1] >= p[2]:
			continue
		var rise := 58.0 if kind == "smoke" else 42.0
		# 风越大越往右斜、升得越慢（大风天 wind = 3：几乎横着走）
		var blow := (Env.wind - 1.0) * 30.0
		p[0] += Vector2(p[5] + blow + sin(_t * 1.3 + p[3]) * 4.0, -rise / (1.0 + (Env.wind - 1.0) * 0.4)) * delta
		if Env.wind > 1.5: p[1] += delta * 0.4  # 大风里散得快
		keep.append(p)
	_puffs = keep


func _night() -> bool:
	# 2026-11-15 傍晚改成渐变（地图-08），18:00 时色调还亮：到点就点灯，按时钟判断；洞里这类常暗的地方照旧看色调
	if Env.minute >= 1080 or Env.minute < 330: return true
	if DayNight.dark_factor(Env.minute, Env.season) >= 0.4: return true   # 秋冬天黑得早，按天黑程度点灯
	var t := get_tree().get_first_node_in_group("day_tint") if is_inside_tree() else null
	return t != null and t.color.v < 0.9


func _draw() -> void:
	if kind == "lamp":
		if not _night():
			return
		var t := get_tree().get_first_node_in_group("day_tint")
		var boost := Color(1.0 / maxf(t.color.r, 0.2), 1.0 / maxf(t.color.g, 0.2), 1.0 / maxf(t.color.b, 0.2))
		# 电灯：稳定不闪（原来整齐地一呼一吸）、暖黄偏白；一大团平滑衰减的光加一个亮一点的芯（2026-11-17 光照整改）
		# 灯头：一个小而亮的光晕带一点辉光；地面那一大片光由点光源照（_ground_light）
		var c := LightKit.LAMP
		LightKit.glow(self, Vector2.ZERO, 95.0, Color(c.r * boost.r, c.g * boost.g, c.b * boost.b), 0.3)
		LightKit.glow(self, Vector2.ZERO, 40.0, Color(1.0 * boost.r, 0.95 * boost.g, 0.82 * boost.b), 0.7)
		return
	if kind == "lantern":
		if not _night():
			return
		var t := get_tree().get_first_node_in_group("day_tint")
		var boost := Color(1.0 / maxf(t.color.r, 0.2), 1.0 / maxf(t.color.g, 0.2), 1.0 / maxf(t.color.b, 0.2))
		# 火光：亮度、半径跟着火苗不规则地跳（light_kit.gd 的 flicker），火袋里叠一小团跳动的火苗；减少动态效果时不跳
		var seed_ := position.x * 0.37 + position.y
		var f := LightKit.flicker(_t, seed_)
		var c := LightKit.FIRE
		LightKit.glow(self, Vector2.ZERO, 60.0 * (0.9 + 0.12 * f), Color(c.r * boost.r, c.g * boost.g, c.b * boost.b), 0.4 * f)
		LightKit.flame(self, Vector2(0, 8), 18.0, _t, seed_, boost, 0.9)
		return
	var base := Color(0.93, 0.93, 0.95) if kind == "smoke" else Color(1.0, 1.0, 1.0)
	for p in _puffs:
		var k: float = p[1] / p[2]
		var r: float = lerpf(p[3], p[4], k)
		var a: float = (0.62 if kind == "smoke" else 0.5) * (1.0 - k) * minf(1.0, k * 6.0)
		if Env.raining(): a *= 0.7
		draw_circle(p[0], r, Color(base, a * 0.55))
		draw_circle(p[0] + Vector2(-r * 0.15, -r * 0.15), r * 0.62, Color(base, a))
