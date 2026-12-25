extends "res://tools/art/map_format/map_play.gd"
## 正式农场灰盒的试玩（2026-11-05）：按键同 map_play.gd。F3 看每格属性（能不能走、能不能锄地等）；
## 面前一格 1 锄地、2 铺石板地砖、3 铺碎石路、4 恢复原样、5 放下或拿起木箱、6 浇水；7 过一天；8 换季；9 换时间。不存盘。


func _init() -> void:
	map_scene = "res://tools/art/farm_formal/farm_formal_graybox.tscn"
	start_cell = Vector2(46.5, 18.6)
	title = "流萤村农场·正式版灰盒"
