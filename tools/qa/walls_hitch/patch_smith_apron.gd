extends SceneTree
## 铁匠铺门前的土路方块（2026-11-16 房子重新设计，主管：冬天门前一块方形雪地＋泥斑，像旧房子留下的地面没对上）：
## 布局里门前是 9 格宽 3 行的“土路”，比新铁匠铺窄还偏左。只留门正前方 3 格宽（接上往南的小路），两边改回草地；
## 再去掉门右边和斗虫塔门口的雨水桶（用户说过不要这个水桶）。能耕格变了就不存；跑完要重建地图资料缓存、walk_grids.json 商店街那一份。
## Godot_console --headless --path . -s res://tools/qa/walls_hitch/patch_smith_apron.gd
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const PATH := "res://tools/art/map_grid/scenes/shop_street.tscn"
const KEEP_X := [12, 13, 14]
const WALK_GRIDS := "res://tools/art/map_grid/walk_grids.json"


func _initialize() -> void:
	var m: Node = load(PATH).instantiate()
	var g: TileMapLayer = m.get_node("地面/地面数据")
	var till_before: PackedByteArray = m.till_grid()
	var grass := Defs.atlas_coords(Defs.find(Defs.GROUND, "grass"))
	var dirt := Defs.atlas_coords(Defs.find(Defs.GROUND, "dirt"))
	var n := 0
	for y in range(49, 52):
		for x in range(9, 18):
			if x in KEEP_X: continue
			if g.get_cell_atlas_coords(Vector2i(x, y)) == dirt:
				g.set_cell(Vector2i(x, y), g.get_cell_source_id(Vector2i(x, y)), grass)
				n += 1
	# 雨水桶（用户说过不要这个水桶）：铁匠铺右边、斗虫塔门口左下各一个；去掉后放开脚下那格的挡路改写
	var walk: TileMapLayer = m.get_node(m.PROPS + "/改写·走路")
	var barrels := []
	for o in m.get_node("摆设").get_children():
		if o is Sprite2D and o.texture != null and o.texture.resource_path.get_file().begins_with("rain_barrel"): barrels.append(o)
	for barrel in barrels:
		var c := Vector2i(floori(barrel.position.x / 16.0), floori((barrel.position.y - 1.0) / 16.0))
		barrel.get_parent().remove_child(barrel)
		barrel.free()
		print("去掉雨水桶 ", c)
		if m.tile_id(walk, c) == "block":
			walk.erase_cell(c)
			print("放开 ", c)
	if m.till_grid() != till_before:
		push_error("能耕格变了，不存")
		quit(1)
		return
	print("土路改草地 ", n, " 格")
	print(Builder.save(m, PATH))
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WALK_GRIDS))
	var grid: PackedByteArray = m.blocked_grid()
	var rows := []
	for y in m.size.y:
		var row := ""
		for x in m.size.x: row += "#" if grid[y * m.size.x + x] == 1 else "."
		rows.append(row)
	all.maps["shop_street"] = rows
	var f := FileAccess.open(WALK_GRIDS, FileAccess.WRITE)
	f.store_string(JSON.stringify(all, " ") + "\n")
	f.close()
	m.free()
	quit()
