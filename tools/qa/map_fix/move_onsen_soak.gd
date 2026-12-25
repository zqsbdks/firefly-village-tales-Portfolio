extends SceneTree
## 汤屋男汤、女汤的村民泡汤点挪进池水里（2026-11-16 主管：原来在池子最前一排石沿上，村民泡汤姿势只在水里才用）：
## 只把这两张室内图里“男汤·N”“女汤·N”点往上挪一格，不整张重出（室内另有美术、家具，重出风险大）。
## 布局 JSON 和 maps_interiors.py 的 ONSEN_SOAK 同步改了；跑完要重建地图资料缓存、村民资料。
## Godot_console --headless --path . -s res://tools/qa/map_fix/move_onsen_soak.gd
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")


func _initialize() -> void:
	for id in ["room_onsen_men", "room_onsen_women"]:
		var path := "res://tools/art/map_grid/scenes/%s.tscn" % id
		var m: Node = load(path).instantiate()
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % id))
		var n := 0
		for p in m.get_node("点位").get_children():
			var name := str(p.point_name)
			if not (name.begins_with("男汤·") or name.begins_with("女汤·")) or not layout.spots.has(name): continue
			var want := Vector2(float(layout.spots[name][0]), float(layout.spots[name][1])) * 16.0
			print(id, " ", name, " ", p.position, " → ", want)
			p.position = want
			n += 1
		print(id, " 挪了 ", n, " 个：", Builder.save(m, path))
		m.free()
	quit()
