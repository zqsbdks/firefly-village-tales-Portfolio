extends "res://tools/art/map_grid/build_outdoor_v2.gd"
## 流萤商店街第二版美术入口（2026-11-24 改为调用通用脚本 build_outdoor_v2.gd，保留旧命令兼容）。
## Godot_console --headless --path . --script res://tools/art/map_grid/build_shop_street_v2.gd

func _initialize() -> void:
	build_map("shop_street")
	quit()
