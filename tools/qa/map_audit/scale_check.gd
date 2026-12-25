extends SceneTree
## 比例检查（2026-11-15 全面检查·地图）：户外图里能砍的树、装饰树、房子的画面高度（格，一格 16 世界单位），
## 看大树是不是约 4 格高、同类东西各图是否一致。只读场景，不改文件。
## 用法：Godot_console --headless --path . --script res://tools/qa/map_audit/scale_check.gd

const TileMaps = preload("res://runtime/tile_maps.gd")
const World = preload("res://runtime/clear_world.gd")
const KINDS := ["美术_能砍的树", "美术_装饰树", "美术_房子"]


func _initialize() -> void:
	var all := {}
	for m in TileMaps.MAPS:
		if m == "interior_demo" or World.AREAS.get(m, {}).get("interior", false): continue
		var map: Node = load(TileMaps.MAPS[m].scene).instantiate()
		for o in map.get_node("摆设").get_children():
			if not o is Sprite2D or o.texture == null: continue
			var n := String(o.name)
			for k in KINDS:
				if not n.begins_with(k): continue
				var h: float = (o.region_rect.size.y if o.region_enabled else float(o.texture.get_height())) * absf(o.scale.y) / 16.0
				var w: float = (o.region_rect.size.x if o.region_enabled else float(o.texture.get_width())) * absf(o.scale.x) / 16.0
				var tex: String = o.texture.resource_path.get_file()
				var key := "%s|%s" % [k, tex]
				if not all.has(key): all[key] = {"h": h, "w": w, "maps": {}}
				all[key].maps[m] = true
		map.free()
	var keys := all.keys()
	keys.sort()
	for key in keys:
		var v: Dictionary = all[key]
		print("SCALE %s 高%.1f格 宽%.1f格 %s" % [key, v.h, v.w, ",".join(v.maps.keys())])
	quit()
