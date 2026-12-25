extends SceneTree
## 空气墙（2026-11-15，用户试玩：“蝉时雨森林很多地方有空气墙，明明什么东西都没有，却走不过去”）。
## ① 22 张户外图：挡路、玩家碰得到、画面上又几乎没有不透明像素的格（tools/qa/air_walls.gd）一格都没有，保留的写明理由；
##    以后新加装饰、改布局、换图，没摆上东西的挡路格都会在这里报出来。
## ② 地图上能砍的树对得上现在的图：脚底在图底边正中（出图脚本 _add 的摆法）。换了树的图（11-15 野树统一放大到 4 格高）要重出地图，
##    不然树画歪了，挡路的格和画出来的树干对不上。
## ③ 布局指定的树种（wood 表，运行时的名字）出图脚本都找得到图（oak 的图叫 sawtooth_oak，原来找不到整片不画）。
const AirWalls := preload("res://tools/qa/air_walls.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const MapObject := preload("res://tools/art/map_format/map_object.gd")

var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	test_no_air_walls()
	test_wild_trees_aligned()
	test_wood_species_art()
	print("Clear farm air walls: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func test_no_air_walls() -> void:
	for id in AirWalls.OUTDOOR:
		var r := AirWalls.scan(id)
		var cells: Array = r.cells.map(func(e): return "%s %s（%s｜布局：%s，遮盖 %.2f）" % [id, e.cell, e.source, e.layout, e.cover])
		check(cells.is_empty(), "%s：挡路但画面上看不见东西的格 %d 处：%s" % [id, cells.size(), cells.slice(0, 6)])
	for m in AirWalls.ALLOWED:
		for k in AirWalls.ALLOWED[m]:
			check(str(AirWalls.ALLOWED[m][k]).length() >= 10, "保留的空气墙 %s %s 写了理由" % [m, k])


func test_wild_trees_aligned() -> void:
	var bad := []
	var n := 0
	for id in AirWalls.OUTDOOR:
		var root: Node = load(TileMaps.MAPS[id].scene).instantiate()
		for o in root.get_node("摆设").get_children():
			if not (o is Sprite2D and String(o.name).begins_with("美术_能砍的树")) or o.texture == null: continue
			n += 1
			# 2026-11-15 起能砍的树按图里的树根摆（打击感返工，MapObject.anchor_tree），不再是底边正中
			var want: Vector2 = -MapObject.root_of(o.texture)
			if not o.offset.is_equal_approx(want): bad.append("%s %s 偏移 %s，图要 %s" % [id, o.name, o.offset, want])
		root.free()
	check(n > 1000, "户外图上的能砍的树都查了（%d 棵）" % n)
	check(bad.is_empty(), "能砍的树按现在的图摆（树根落在脚底），%d 棵对不上（换了图要重出地图）：%s" % [bad.size(), bad.slice(0, 5)])


func test_wood_species_art() -> void:
	var bad := []
	for f in DirAccess.get_files_at("res://tools/art/map_grid/layouts/"):
		if not f.ends_with(".json"): continue
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/" + f))
		if not d is Dictionary: continue
		for k in d.get("wood", {}):
			var sp := str(d.wood[k])
			var art := "sawtooth_oak" if sp == "oak" else sp
			if not ResourceLoader.exists("res://assets/map_world/spring/wildtree_%s.png" % art): bad.append("%s %s %s" % [f, k, sp])
	check(bad.is_empty(), "布局指定的树种都有大树的图：%s" % str(bad.slice(0, 6)))
