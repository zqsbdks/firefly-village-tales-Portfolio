extends SceneTree
## 重建地图资料缓存 config/tile_map_facts.bin（地图或地图格式脚本改了以后要跑一次；原因见 runtime/tile_maps.gd 的“缓存”一节）。
## 用法：Godot_console --headless --path . --script res://tools/art/map_format/build_facts_cache.gd

func _initialize() -> void:
	var TileMaps = preload("res://runtime/tile_maps.gd")
	var cache: Dictionary = TileMaps.build_cache()
	var file := FileAccess.open(TileMaps.CACHE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("写不了 " + TileMaps.CACHE_PATH)
		quit(1)
		return
	file.store_buffer(var_to_bytes(cache))
	file.close()
	print("地图资料缓存已重建：%d 张图，%.2f MB（%s）" % [cache.maps.size(), FileAccess.get_file_as_bytes(TileMaps.CACHE_PATH).size() / 1048576.0, TileMaps.CACHE_PATH])
	quit()
