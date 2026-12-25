extends "res://tools/art/map_grid/outdoor_v2_shots.gd"
## 商店街第二版截图入口（2026-11-24 改为继承通用脚本 outdoor_v2_shots.gd，保留旧命令兼容）。
## Godot_console --path . --script res://tools/art/map_grid/shop_street_v2_shots.gd -- "out=<目录>/" [only=2_1,4_1] [full=0]

func _initialize() -> void:
	map_id = "shop_street"
	super._initialize()
