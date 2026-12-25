extends SceneTree
## 导出几张野外图每格在成图里能不能走（TileMaps.walkable）、有没有被树冠灌木这类摆设盖住，
## 给 tools/art/map_grid/place_big_nooks.py 选址用（布局格子和成图有出入，2026-11-17）。
## 每张图一串字符：0 挡路、1 能走看得见、2 能走但被摆设的图盖住（人和东西站进去看不见）。
## 用法：Godot_console --headless --path . -s res://tools/qa/big_obstacles/dump_walk.gd -- tools/art/map_grid/nook_walk.json
const AREAS := ["cicada_forest", "cedar_forest", "aoba_gorge", "misake", "star_crater"]


func _init() -> void:
	var TM = load("res://runtime/tile_maps.gd")
	var MapObject = load("res://tools/art/map_format/map_object.gd")
	var out := {}
	for area in AREAS:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % area))
		var w := int(d.size[0]); var h := int(d.size[1])
		var covered := {}
		var scene: Node = load(str(TM.MAPS[area].scene)).instantiate()
		root.add_child(scene)
		var stack: Array = [scene]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			if n.get_script() != MapObject or not (n is Sprite2D) or n.texture == null: continue
			var r: Rect2 = n.get_global_transform() * n.get_rect()
			var foot: float = (n as Node2D).global_position.y
			for cy in range(floori(r.position.y / 16.0), floori(r.end.y / 16.0) + 1):
				for cx in range(floori(r.position.x / 16.0), floori(r.end.x / 16.0) + 1):
					# 格子中心在图里、又在这件东西脚底以上（人站进去会被它盖住）
					if r.has_point(Vector2(cx * 16 + 8, cy * 16 + 8)) and cy * 16 + 8 < foot - 6: covered[Vector2i(cx, cy)] = true
		scene.queue_free()
		var rows := []
		for y in h:
			var line := ""
			for x in w:
				line += "0" if not TM.walkable(area, Vector2(x * 16 + 8, y * 16 + 8)) else ("2" if covered.has(Vector2i(x, y)) else "1")
			rows.append(line)
		out[area] = rows
	var f = FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("WALK done")
	quit()
