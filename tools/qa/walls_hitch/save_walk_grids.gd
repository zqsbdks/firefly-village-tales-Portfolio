extends SceneTree
## 按地图场景现在的挡路重写 walk_grids.json 里这几张图的那一份（村民生成脚本按它挑能站的格）。改了地图挡路后跑。
## Godot_console --headless --path . -s res://tools/qa/walls_hitch/save_walk_grids.gd -- 地图1 地图2 ...
const TileMaps := preload("res://runtime/tile_maps.gd")
const WALK_GRIDS := "res://tools/art/map_grid/walk_grids.json"


func _initialize() -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WALK_GRIDS))
	for id in OS.get_cmdline_user_args():
		var m: Node = load(TileMaps.MAPS[id].scene).instantiate()
		var grid: PackedByteArray = m.blocked_grid()
		var rows := []
		for y in m.size.y:
			var row := ""
			for x in m.size.x: row += "#" if grid[y * m.size.x + x] == 1 else "."
			rows.append(row)
		all.maps[id] = rows
		m.free()
		print(id)
	var f := FileAccess.open(WALK_GRIDS, FileAccess.WRITE)
	f.store_string(JSON.stringify(all, " ") + "\n")
	f.close()
	quit()
