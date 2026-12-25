extends Node
## 昼夜：整张图按时间调色（CanvasModulate，界面不受影响），傍晚、夜里点亮地图里标好的路灯光、窗户光
## （点位种类“路灯光”“窗户光”，用 Godot 的 2D 点光源，光是程序画的柔和圆斑，不是美术素材）。
## 屋里的地图（indoor）不压暗，只在夜里稍微偏暖。时间段和颜色暂定，接正式游戏时按游戏时钟连续变化。

const PHASES := [
	{"name": "白天", "tint": Color(1.0, 1.0, 1.0), "light": 0.0},
	{"name": "傍晚", "tint": Color(1.0, 0.74, 0.5), "light": 0.55},
	{"name": "夜里", "tint": Color(0.27, 0.32, 0.52), "light": 1.0},
]
## 户外一天的色调（2026-11-17 用户：要有慢慢变暗的过程，晚上还不够暗、不用灯也看得见；照星露谷最黑时的黑度）。
## 规则照星露谷 Game1.UpdateGameClock 的做法（数值见 docs/art/光源清单_20261117.md 附录），按分钟连续算、不一步到底：
## - 开始变暗：春夏 18:00、秋 17:00、冬 15:00；两小时后“真黑”；
## - 变暗系数 f：开始时 0.3，每游戏分钟 +0.00375，到真黑 0.75；之后每分钟 +0.00104，到 0.93 封顶（春夏约 22:50），一直到 4:30；
## - 压暗量 a = f²（星露谷是把 f×傍晚色 的平方从画面上减掉；我们是乘色，换算成：红绿压掉 a×0.95、蓝只压 a×0.5，冬天傍晚色偏暖灰、蓝也压多些），
##   最暗时红绿约 0.18、蓝约 0.57，整体亮度约两成：不带灯只看得清近处的路和轮廓，靠路灯、窗光、篝火、随身灯才看得清；
## - 天黑前后一小时叠一层渐强渐弱的橙金（傍晚）；4:30～6:00 渐亮，5:30 前后带粉橙晨光（星露谷没有晨光，这是我们加的）；
## - 下雨：白天也压暗一点（星露谷是环境色×0.3），夜里偏灰不偏蓝。
const DARK_START := {"spring": 1080, "summer": 1080, "autumn": 1020, "fall": 1020, "winter": 900}
static func dark_factor(minute: int, season := "spring") -> float:
	var s := int(DARK_START.get(season, 1080))
	var t := minute % 1440
	if t < 360: t += 1440   # 0:00～6:00 算前一天夜里
	if t < s: return 0.0
	if t < s + 120: return 0.3 + (t - s) * 0.00375
	return minf(0.93, 0.75 + (t - s - 120) * 0.00104)


static func outdoor_tint(minute: int, season := "spring", rain := false) -> Color:
	var m := minute % 1440
	var s := int(DARK_START.get(season, 1080))
	var f := dark_factor(m, season)
	var a := f * f
	# 4:30～6:00 渐亮：从深夜那一档平滑退到 0
	if m >= 270 and m < 360:
		var u := (m - 270) / 90.0
		a = 0.865 * (1.0 - u * u * (3.0 - 2.0 * u))
	var k := Vector3(0.95, 0.95, 0.5)
	if season == "winter": k = Vector3(0.92, 0.85, 0.64)   # 星露谷冬天傍晚色 (245,225,170)，蓝也压
	if rain: k = Vector3(0.9, 0.9, 0.78)
	var c := Color(1.0 - a * k.x, 1.0 - a * k.y, 1.0 - a * k.z)
	# 傍晚的橙金：天黑前一小时渐强、天黑后一小时渐弱
	var g := 0.0
	if m >= s - 60 and m < s: g = (m - (s - 60)) / 60.0
	elif m >= s and m < s + 90: g = 1.0 - (m - s) / 90.0
	if rain: g *= 0.3
	c *= Color.WHITE.lerp(Color(1.0, 0.82, 0.6), g * 0.8)
	# 5:30 前后的粉橙晨光
	var p := clampf(1.0 - absf(m - 330) / 30.0, 0.0, 1.0)
	c *= Color.WHITE.lerp(Color(1.0, 0.8, 0.78), p * 0.7)
	if rain and f <= 0.0: c *= Color(0.86, 0.87, 0.9)   # 雨天白天也阴一点
	return Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0))
const INDOOR_TINT := [Color(1.0, 1.0, 1.0), Color(1.0, 0.94, 0.86), Color(0.92, 0.86, 0.8)]
## 路灯、窗户的光：颜色、强度、半径（世界单位）。
const LAMP := {"color": Color(1.0, 0.82, 0.5), "energy": 1.25, "radius": 46.0}
const WINDOW := {"color": Color(1.0, 0.74, 0.42), "energy": 0.9, "radius": 30.0}

var phase := 0
var _mod: CanvasModulate
var _lights: Array = []
var _indoor := false
static var _glow: Texture2D


func setup(map: Node2D, host: Node) -> void:
	_indoor = map.indoor
	_mod = CanvasModulate.new()
	host.add_child(_mod)
	for p in map.get_node("点位").get_children():
		if p.kind != "路灯光" and p.kind != "窗户光":
			continue
		var spec: Dictionary = LAMP if p.kind == "路灯光" else WINDOW
		var l := PointLight2D.new()
		l.texture = preload("res://tools/art/map_format/light_kit.gd").light_texture()
		l.texture_scale = spec.radius * 2.0 / float(l.texture.get_width())
		l.color = spec.color
		l.set_meta("energy", spec.energy)
		l.position = p.position
		map.add_child(l)
		_lights.append(l)
	apply()


func next_phase() -> void:
	phase = (phase + 1) % PHASES.size()
	apply()


func set_phase(i: int) -> void:
	phase = clampi(i, 0, PHASES.size() - 1)
	apply()


func phase_name() -> String:
	return PHASES[phase].name


func apply() -> void:
	var p: Dictionary = PHASES[phase]
	_mod.color = INDOOR_TINT[phase] if _indoor else p.tint
	for l in _lights:
		l.energy = float(l.get_meta("energy")) * float(p.light)
		l.visible = p.light > 0.0


static func _glow_texture() -> Texture2D:
	return soft_glow()


## 灯光、窗下光圈、灯笼地上光圈共用的光斑（2026-11-17 用户：路灯的光一圈一圈、由深变浅看得出断层）：
## 256 像素、按距离平滑衰减（(1-d²)² ，边缘自然淡到 0），每个像素加一点点抖动，放大、叠加后看不出一圈圈的色带。
static func soft_glow() -> Texture2D:
	return preload("res://tools/art/map_format/light_kit.gd").SOFT
