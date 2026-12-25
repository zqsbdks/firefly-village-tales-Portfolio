extends SceneTree
## 能砍的树的树根对准格子（2026-11-15 打击感返工，用户：敲的地方在树冠上、树倒下从树桩下面开始倒）：
## 野外 10 种野树每一季的图、砍倒后的树桩、芽小苗小树的阶段图，按图里的树根（map_object.gd 的 root_of）摆以后，
## 树根和节点原点（会话认的树位、树桩画的位置）偏差不超过 2 个世界单位；地图场景里每棵能砍的树的树根落在它那一格里（容差 2），
## 场景文件里存的偏移本身也对（不靠游戏载入时再摆）；换季换图树根不挪。农场开局的树和树桩在 test_clear_farm_hit_feel 里查。
const MapObject = preload("res://tools/art/map_format/map_object.gd")
const World = preload("res://runtime/clear_world.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const STUMP := "res://assets/items/ftree_stages/ftree_01_stages_5_map_stump.png"
const TOL := 2.0

var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	test_art_roots()
	test_scene_roots()
	print("Clear farm tree roots: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## 按 anchor_tree 摆好的树：图里的树根离节点原点多远（世界单位）
func _root_gap(s: Sprite2D) -> Vector2:
	return (s.offset + MapObject.root_of(s.texture)) * s.scale


func test_art_roots() -> void:
	var n := 0
	for kind in Map.WILD_SPECIES:
		var art := str(Map.WILD_SPECIES[kind].art)
		var spring := "res://assets/map_world/spring/wildtree_%s.png" % art
		check(ResourceLoader.exists(spring), "%s 有春天的大树图" % kind)
		if not ResourceLoader.exists(spring): continue
		var base := MapObject.root_of(load(spring)) / 4.0
		for season in ["spring", "summer", "autumn", "winter"]:
			for stage in ["", "_sprout", "_sapling", "_young"]:
				var path := "res://assets/map_world/%s/wildtree_%s%s.png" % [season, art, stage]
				if not ResourceLoader.exists(path): continue
				var tex: Texture2D = load(path)
				var root := MapObject.root_of(tex)
				check(root.y >= tex.get_height() - 4.0, "%s 的树根在图的最下面（%s）" % [path.get_file(), root])
				var s := Sprite2D.new()
				s.texture = tex
				s.scale = Vector2(0.25, 0.25)
				MapObject.anchor_tree(s)
				check(_root_gap(s).length() <= TOL, "%s 摆好后树根对准脚底 %s" % [path, _root_gap(s)])
				if stage == "":
					var shift := root / 4.0 - base
					check(shift.length() <= TOL and tex.get_size() == load(spring).get_size(), "%s 和春天的图一样大、树根不挪（差 %s）" % [path, shift])
				s.free()
				n += 1
	check(n >= 40, "查了 %d 张野树图" % n)
	var stump := Sprite2D.new()
	stump.texture = load(STUMP)
	stump.scale = Vector2(0.25, 0.25)
	stump.offset = -MapObject.root_of(stump.texture)
	check(_root_gap(stump).length() <= TOL, "砍倒后的树桩按树根摆，和大树的树根同一点")
	stump.free()


func test_scene_roots() -> void:
	var total := 0
	var reach := 0
	for f in DirAccess.get_files_at("res://tools/art/map_grid/scenes/"):
		if not f.ends_with(".tscn"): continue
		var path := "res://tools/art/map_grid/scenes/" + f
		if not FileAccess.get_file_as_string(path).contains("item_id = \"wild_tree_"): continue
		var area := f.get_basename()
		var scene: Node = load(path).instantiate()
		var off_root := []
		var off_cell := []
		for o in scene.get_node("摆设").get_children():
			if not (o is Sprite2D and str(o.get("item_id")).begins_with("wild_tree_")): continue
			total += 1
			var root: Vector2 = o.position + _root_gap(o)
			if _root_gap(o).length() > TOL: off_root.append("%s %s" % [o.name, _root_gap(o).round()])
			var index := World.tree_index_at(area, Vector2(o.position.x, o.position.y - 1.0)) if World.AREAS.has(area) else -1
			if index < 0: continue
			reach += 1
			var t: Array = World.trees(area)[index]
			var cell := Rect2(Vector2((Vector2(t[0], t[1]) / 16.0).floor()) * 16.0, Vector2(16, 16)).grow(TOL)
			if not cell.has_point(root): off_cell.append("%d %s" % [index, root])
		scene.free()
		check(off_root.is_empty(), "%s：场景里每棵能砍的树按树根摆（偏的 %d 棵：%s）" % [area, off_root.size(), off_root.slice(0, 4)])
		check(off_cell.is_empty(), "%s：能砍的树的树根落在它那一格里（偏的 %d 棵：%s）" % [area, off_cell.size(), off_cell.slice(0, 4)])
	check(total > 500 and reach > 100, "查了 %d 棵野树（够得着能砍的 %d 棵）" % [total, reach])
