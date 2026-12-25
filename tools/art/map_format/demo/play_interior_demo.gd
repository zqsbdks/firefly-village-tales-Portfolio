extends "res://tools/art/map_format/map_play.gd"
## 室内样例的试玩：Q 换脚下这一半屋子的墙纸，E 换地板（青竹、海蓝、蔷薇墙纸；深色木地板、石板地、竹席地轮流）。
## 其余按键同 map_play.gd（9 换时间：屋里夜里只稍微偏暖）。

const Defs := preload("res://tools/art/map_format/map_defs.gd")


func _init() -> void:
	map_scene = "res://tools/art/map_format/demo/interior_demo.tscn"
	start_cell = Vector2(8.0, 8.5)
	title = "室内样例（Q 换墙纸　E 换地板）"


func _unhandled_input(event: InputEvent) -> void:
	if input_enabled and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_Q:
			cycle_style("wall")
			return
		if event.physical_keycode == KEY_E:
			cycle_style("floor")
			return
	super(event)


## 换脚下这一半屋子（左边 1 区、右边 2 区）的墙纸或地板，返回换成了哪种。
func cycle_style(kind: String) -> String:
	var half := 1 if player.position.x < map.size.x * TILE * 0.5 else 2
	var region := "%s_%d" % [kind, half]
	var table: Array = Defs.WALLPAPERS if kind == "wall" else Defs.INDOOR_FLOORS
	var i := Defs.find(table, map.room_style(region))
	var next: String = table[(i + 1) % table.size()].id
	map.set_room_style(region, next)
	return next
