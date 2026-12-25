extends SceneTree
## 能砍的树按图里的树根摆（2026-11-15 打击感返工）：11-15 换过的野树新图画布变了，场景里 `美术_能砍的树*` 节点的 offset 还是旧图的，
## 树根比节点原点（会话认的树位、砍倒后的树桩）低 15～30 单位。这里只改场景文本里这些节点的 offset 和 fade_rect 两行
## （算法 map_object.gd 的 root_of / anchor_tree，同 build_map_art.gd 的 _wild），不重跑整张图。游戏载入时也会按图再摆一次，
## 以后换图不跑这个也不会错位，跑它只是让场景文件和编辑器里看到的一致。改完要重建地图资料缓存（build_facts_cache.gd）。
## 用法：Godot_console --headless --path . --script res://tools/art/map_grid/fix_wild_tree_roots.gd

const MapObject := preload("res://tools/art/map_format/map_object.gd")
const DIR := "res://tools/art/map_grid/scenes/"


func _init() -> void:
	var total := 0
	for f in DirAccess.get_files_at(DIR):
		if not f.ends_with(".tscn"): continue
		total += _fix(DIR + f)
	print("改了 %d 棵树" % total)
	quit()


func _fix(path: String) -> int:
	var text := FileAccess.get_file_as_string(path)
	if not text.contains("item_id = \"wild_tree_"): return 0
	var res := {}
	var re := RegEx.create_from_string("\\[ext_resource type=\"Texture2D\"[^\\]]*path=\"([^\"]+)\" id=\"([^\"]+)\"\\]")
	for m in re.search_all(text):
		res[m.get_string(2)] = m.get_string(1)
	var parts := text.split("\n[node ")
	var n := 0
	for i in range(1, parts.size()):
		var block: String = parts[i]
		if not block.contains("item_id = \"wild_tree_"): continue
		var tm := RegEx.create_from_string("texture = ExtResource\\(\"([^\"]+)\"\\)").search(block)
		if tm == null or not res.has(tm.get_string(1)): continue
		var s := Sprite2D.new()
		s.set_script(MapObject)
		s.texture = load(res[tm.get_string(1)])
		s.scale = Vector2(0.25, 0.25)
		s.fade_rect = Rect2(0, 0, 1, 1)
		MapObject.anchor_tree(s)
		var lines := block.split("\n")
		for j in lines.size():
			if lines[j].begins_with("offset = "): lines[j] = "offset = " + var_to_str(s.offset)
			elif lines[j].begins_with("fade_rect = "): lines[j] = "fade_rect = " + var_to_str(s.fade_rect)
		var fixed := "\n".join(lines)
		if fixed != block:
			parts[i] = fixed
			n += 1
		s.free()
	if n > 0:
		var out := FileAccess.open(path, FileAccess.WRITE)
		out.store_string("\n[node ".join(parts))
		out.close()
		print("%s：%d 棵" % [path.get_file(), n])
	return n
