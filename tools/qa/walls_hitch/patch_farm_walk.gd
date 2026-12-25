extends SceneTree
## 农场空气墙（2026-11-15）：农场不整张重出（农场还有温室、灰盒以外的手工改动，重出风险大），只去掉画面上空着的几格的“挡路”改写：
## 柴堆上面一格、主角家屋檐右上角外面一格（同时在背景规则表记了特例）、西南林子边上三格。这几格都不能耕，农场存档指纹不变
## （ClearMap.fingerprint 只看能耕格）。保存用出图工具同一个保存函数。跑完要重建地图资料缓存、walk_grids.json 的农场那一份。
## Godot_console --headless --path . -s res://tools/qa/walls_hitch/patch_farm_walk.gd
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const AirWalls := preload("res://tools/qa/air_walls.gd")
const PATH := "res://tools/art/farm_formal/farm_formal_graybox.tscn"
const CELLS := [Vector2i(37, 11), Vector2i(50, 11), Vector2i(64, 77), Vector2i(63, 78), Vector2i(63, 79)]


func _initialize() -> void:
	var m: Node = load(PATH).instantiate()
	var walk: TileMapLayer = m.get_node("属性/改写·走路")
	var till_before: PackedByteArray = m.till_grid()
	for c in CELLS:
		print(c, " 原来 ", m.tile_id(walk, c))
		walk.erase_cell(c)
	# 放开以后旁边的格也碰得到了：照出图脚本 _collide 3.5 一层层往里看，空着的接着放开
	var buckets := AirWalls.sprite_buckets(m, ["摆设", "最前"])
	var W: int = m.size.x
	var changed := true
	while changed:
		changed = false
		var grid: PackedByteArray = m.blocked_grid()
		for c in walk.get_used_cells():
			if grid[c.y * W + c.x] == 0 or m.tile_id(walk, c) != "block" or not m.camera_rect.has_point(c): continue
			var reach := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = c + d
				if m.in_map(q) and grid[q.y * W + q.x] == 0: reach = true
			if not reach or AirWalls.cover_of(c, buckets) >= AirWalls.EMPTY_BELOW: continue
			walk.erase_cell(c)
			if m.blocked_grid()[c.y * W + c.x] == 0:
				print(c, " 跟着放开")
				changed = true
			else:
				walk.set_cell(c, 0, Defs.override_coords("block"))
	if m.till_grid() != till_before:
		push_error("能耕格变了，不存")
		quit(1)
		return
	print(Builder.save(m, PATH))
	m.free()
	quit()
