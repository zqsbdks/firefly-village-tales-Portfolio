extends SceneTree
## 换房子图以后的空气墙（2026-11-16 房子重新设计）：新图比旧图小的地方，地图“改写·走路”层里按旧图写死的挡路格画面上成了草地。
## 照 patch_farm_walk.gd 的做法：只去掉 air_walls.gd 报出来、来源是“改写·走路”、布局是房子（店铺、住家、公共建筑……）的格，
## 放开后旁边空着的格也跟着放开；能耕格变了就不存。存场景用出图工具同一个保存函数，再把这张图的挡路表写回 walk_grids.json。
## Godot_console --headless --path . -s res://tools/qa/walls_hitch/clear_house_walk.gd -- 地图1 地图2 ...
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const AirWalls := preload("res://tools/qa/air_walls.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const WALK_GRIDS := "res://tools/art/map_grid/walk_grids.json"
const HOUSE_LAYOUTS := ["店铺", "住家", "公共建筑", "神社", "工坊", "工坊、棚子", "空屋", "牧场建筑", "神社建筑"]


func _initialize() -> void:
	for id in OS.get_cmdline_user_args():
		_fix(id)
	quit()


func _fix(id: String) -> void:
	var rep := AirWalls.scan(id)
	var path: String = TileMaps.MAPS[id].scene
	var m: Node = load(path).instantiate()
	var walk: TileMapLayer = m.get_node(m.PROPS + "/改写·走路")
	var till_before: PackedByteArray = m.till_grid()
	var n := 0
	for e in rep.cells:
		if not str(e.source).contains("改写·走路") or not str(e.layout) in HOUSE_LAYOUTS: continue
		walk.erase_cell(e.cell)
		n += 1
	# 放开以后旁边的格也碰得到了：一层层往里看，画面空着的接着放开（同 patch_farm_walk.gd）
	var buckets := AirWalls.sprite_buckets(m, ["摆设", "最前"])
	var layout := AirWalls._layout(id)  # 跟着放开也只放房子布局格里的（御岳遗址那种贴地画的大片挡路不能顺着放开）
	var W: int = m.size.x
	var changed := n > 0
	while changed:
		changed = false
		var grid: PackedByteArray = m.blocked_grid()
		for c in walk.get_used_cells():
			if grid[c.y * W + c.x] == 0 or m.tile_id(walk, c) != "block" or not m.camera_rect.has_point(c): continue
			if not str(layout.get(c, "")) in HOUSE_LAYOUTS: continue
			var reach := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = c + d
				if m.in_map(q) and grid[q.y * W + q.x] == 0: reach = true
			if not reach or AirWalls.cover_of(c, buckets) >= AirWalls.EMPTY_BELOW: continue
			walk.erase_cell(c)
			if m.blocked_grid()[c.y * W + c.x] == 0:
				n += 1
				changed = true
			else:
				walk.set_cell(c, 0, Defs.override_coords("block"))
	if m.till_grid() != till_before:
		push_error("%s 能耕格变了，不存" % id)
		m.free()
		return
	print(id, " 放开 ", n, " 格")
	if n > 0:
		print(Builder.save(m, path))
		_save_walk(id, m.blocked_grid(), m.size.x, m.size.y)
	m.free()


func _save_walk(id: String, grid: PackedByteArray, W: int, H: int) -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WALK_GRIDS))
	var rows := []
	for y in H:
		var row := ""
		for x in W: row += "#" if grid[y * W + x] == 1 else "."
		rows.append(row)
	all.maps[id] = rows
	var f := FileAccess.open(WALK_GRIDS, FileAccess.WRITE)
	f.store_string(JSON.stringify(all, " ") + "\n")
	f.close()
