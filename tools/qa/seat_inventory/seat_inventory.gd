extends SceneTree
## 桌椅和座位清点（2026-11-16 地图会话，给“桌椅拆开、村民拉椅子再坐”做准备，只读不改）：
## 每张图块版地图摆设层的家具（图、脚底、朝向翻转、占格、是不是座位系统认得的座位家族），
## 座位系统扫出的座位（坐点、朝向、姿势），场景里的点位。输出 JSON，由 seat_inventory.py 对上村民的座位点、出表。
## Godot_console --headless --path . -s res://tools/qa/seat_inventory/seat_inventory.gd -- [out=<文件>]
const TileMaps = preload("res://runtime/tile_maps.gd")
const Seats = preload("res://runtime/seats.gd")


func _initialize() -> void:
	var out_path := "res://.test_runs/seat_inventory.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_path = a.substr(4)
	var all := {}
	for id in TileMaps.MAPS:
		if not ResourceLoader.exists(TileMaps.MAPS[id].scene): continue
		var root: Node = load(TileMaps.MAPS[id].scene).instantiate()
		var items := []
		for layer_name in ["摆设", "贴地", "最前"]:
			var layer := root.get_node_or_null(layer_name)
			if layer == null: continue
			for o in layer.get_children():
				if not o is Sprite2D or o.texture == null: continue
				var path: String = o.texture.resource_path
				var fam: Array = Seats.art_family(path)
				var block: Variant = o.get("block")
				items.append({"layer": layer_name, "node": String(o.name), "art": path, "x": o.position.x, "y": o.position.y, "flip": o.flip_h,
					"w": o.texture.get_width() * absf(o.scale.x), "h": o.texture.get_height() * absf(o.scale.y),
					"block": [block.position.x, block.position.y, block.size.x, block.size.y] if block is Rect2i else [],
					"family": str(fam[0]) if not fam.is_empty() else "", "dir": str(fam[1]) if not fam.is_empty() else ""})
		var seats := []
		for s in Seats.scan(id, root):
			seats.append({"id": str(s.id), "pose": str(s.pose), "face": str(s.face), "x": s.pos.x, "y": s.pos.y, "art": str(s.get("art", ""))})
		var points := {}
		for p in root.get_node("点位").get_children(): points[str(p.point_name)] = [p.position.x, p.position.y, str(p.kind)]
		all[id] = {"items": items, "seats": seats, "points": points, "size": [TileMaps.facts(id).size.x, TileMaps.facts(id).size.y]}
		root.free()
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(all))
	f.close()
	print("SEATINV 写好 ", out_path, " 图 ", all.size())
	quit()
