extends Node2D
## 随身灯（2026-11-17 装扮页“随身灯”格）：挂在人物腰间、不占手。白天是一盏不亮的小纸灯笼；
## 夜里、洞里亮起一圈暖光（和惊蛰宫石灯笼、餐馆灯笼同一张程序光晕图 map_daynight._glow_texture，PointLight2D），
## 火光轻轻闪、走路时灯笼前后轻晃。光的半径、颜色、亮度、闪动、晃动幅度都在 config/carry_lamp_rules.json 的 lamps。
## 手电筒（kind=flashlight）先留接口：朝面前一束光，后期再出图。
## 灯笼图用物品表里这件的地上图（assets/items/icon/<物品>_map.png），没有图才程序画。人物原点在脚底，腰在脚上 11 像素。

const LightKit = preload("res://tools/art/map_format/light_kit.gd")

var spec: Dictionary = {}
var dark := 0.0  ## 0 白天～1 深夜或洞里（farm 每帧按地图色调算好设进来）
var _t := 0.0
var _light: PointLight2D


func setup(lamp_spec: Dictionary) -> void:
	spec = lamp_spec
	if _light == null:
		_light = PointLight2D.new()
		_light.name = "随身灯光"
		_light.texture = LightKit.light_texture()
		add_child(_light)
	var lt: Dictionary = spec.get("light", {})
	_light.color = Color(str(lt.get("color", "ffd08a")))
	visible = not spec.is_empty()
	queue_redraw()


func _process(delta: float) -> void:
	if spec.is_empty(): return
	_t += delta
	var host := get_parent()
	var facing: Vector2 = host.get("facing") if host != null and host.get("facing") != null else Vector2.DOWN
	var moving: bool = bool(host.get("moving")) if host != null and host.get("moving") != null else false
	# 挂在哪边的腰上：朝右挂右边、朝左挂左边、朝下挂右手边；朝上在身后（画在人后面）
	var side := 1.0
	if absf(facing.x) > absf(facing.y): side = signf(facing.x)
	elif facing.y < 0: side = -1.0
	position = Vector2(5.5 * side, -11.0)
	show_behind_parent = facing.y < 0 and absf(facing.y) >= absf(facing.x)
	var lt: Dictionary = spec.get("light", {})
	var flick := float(lt.get("flicker", 0.06))
	var on := dark > 0.04
	_light.visible = on
	if on:
		var wobble := 1.0 + flick * (0.6 * sin(_t * 13.0) + 0.4 * sin(_t * 7.3 + 1.1))
		_light.energy = float(lt.get("energy", 0.9)) * clampf(dark, 0.0, 1.0) * wobble
		_light.texture_scale = float(lt.get("radius", 56)) * 2.0 / float(_light.texture.get_width()) * (1.0 + 0.02 * sin(_t * 5.0))
		_light.position = Vector2(0, 5)
	queue_redraw()


## 灯笼：挂钩→一小截绳→灯身（亮着时里面透出暖光），绕挂钩轻晃
func _draw() -> void:
	if spec.is_empty(): return
	var host := get_parent()
	var moving: bool = bool(host.get("moving")) if host != null and host.get("moving") != null else false
	var sway_deg := float(spec.get("light", {}).get("sway", 1.5))
	var ang := deg_to_rad(sway_deg * (6.0 * sin(_t * 9.0) if moving else 2.0 * sin(_t * 2.2)))
	draw_set_transform(Vector2.ZERO, ang)
	if host != null and str(host.get("seat_pose")) != "": return  # 坐着、躺着不画灯笼（光照旧）
	var lit := dark > 0.04
	# 有物品图就挂物品图（和背包里那盏同一张，缩到约 8 像素高；亮着时偏暖、轻轻一明一暗），没有才程序画
	var tex: Texture2D = _tex()
	if tex != null:
		var h := 8.0
		var w := h * tex.get_width() / tex.get_height()
		var glow := Color(1.0, 0.93, 0.78).lerp(Color(1.0, 1.0, 0.92), 0.5 + 0.5 * sin(_t * 11.0)) if lit else Color(0.92, 0.9, 0.86)
		draw_texture_rect(tex, Rect2(Vector2(-w / 2, 0.6), Vector2(w, h)), false, glow)
		draw_set_transform(Vector2.ZERO)
		return
	var ink := Color("4a2e1e")
	draw_line(Vector2(0, 0), Vector2(0, 1.6), ink, 0.6)
	var body := Color(1.0, 0.78, 0.45).lerp(Color(1.0, 0.92, 0.7), 0.5 + 0.5 * sin(_t * 11.0)) if lit else Color("eadcbc")
	_ellipse(Vector2(0, 4.6), 2.6, 3.1, ink)
	_ellipse(Vector2(0, 4.6), 2.1, 2.6, body)
	if lit: _ellipse(Vector2(0, 4.6), 1.1, 1.5, Color(1.0, 0.97, 0.85))
	draw_line(Vector2(-2.0, 3.6), Vector2(2.0, 3.6), Color(ink, 0.35), 0.3)
	draw_line(Vector2(-2.0, 5.6), Vector2(2.0, 5.6), Color(ink, 0.35), 0.3)
	draw_rect(Rect2(-1.4, 1.4, 2.8, 0.9), ink)
	draw_rect(Rect2(-1.2, 7.4, 2.4, 0.8), ink)
	draw_set_transform(Vector2.ZERO)


var _tex_cache: Texture2D
var _tex_item := ""


func _tex() -> Texture2D:
	var item := str(spec.get("item", ""))
	if item != _tex_item:
		_tex_item = item
		var path := "res://assets/items/icon/%s_map.png" % item
		_tex_cache = load(path) if item != "" and ResourceLoader.exists(path) else null
	return _tex_cache


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)
