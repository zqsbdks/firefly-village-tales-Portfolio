extends "res://tools/art/map_format/map_play.gd"
## 崖套件样例的试玩：两块 L 形高台（北沿、东西两侧、南面石壁、凸角、内凹角）。按键同 map_play.gd，8 换季看崖的四季。


func _init() -> void:
	map_scene = "res://tools/art/map_format/demo/cliff_demo.tscn"
	start_cell = Vector2(14.5, 15.5)
	title = "崖套件样例"
