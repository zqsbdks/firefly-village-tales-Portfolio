extends Node2D
## 房前固定的纸风车。整件按房前沿排序，杆端、轮毂按当季原图的源像素定位。
const Env := preload("res://tools/art/map_format/map_env.gd")
const RULES := preload("res://assets/map_world/ambience/house_pinwheels.json")

var house: Sprite2D
var layout: Dictionary
var map: Node
var season := ""
var speed := 0.0


func _ready() -> void:
	map = get_parent().get_parent()
	$叶片.texture = load("res://assets/map_world/ambience/pinwheel_blades_%d.png" % int(layout.blade))
	_place(map.season)


func _place(s: String) -> void:
	season = s
	var points: Dictionary = layout[s]
	var hub := Vector2(points.hub[0], points.hub[1])
	var foot := Vector2(points.foot[0], points.foot[1])
	var origin := house.get_rect().position
	# 杆底在房图内。排序原点与房子脚线同高，紧随房子绘制，人物可从前后经过。
	position = house.position + Vector2((origin.x + foot.x) * house.scale.x, 0.0)
	scale = house.scale
	$杆.position = Vector2(0, origin.y + foot.y)
	$杆.rotation = Vector2.UP.angle_to(hub - foot)
	$杆.scale = Vector2.ONE * hub.distance_to(foot) / $杆.texture.get_height()
	$叶片.position = $杆.position + hub - foot
	$叶片.scale = Vector2.ONE * float(points.width) / $叶片.texture.get_width()
	speed = RULES.data.winter_speed if s == "winter" else RULES.data.speed


func _process(delta: float) -> void:
	if map.season != season:
		_place(map.season)
	modulate = house.modulate
	visible = house.visible
	if visible and not Env.reduced:
		$叶片.rotation += delta * speed * (1.2 + 0.8 * Env.wind) * 3.0
