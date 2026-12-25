extends SceneTree
## 根据 structures.json 将已融合进手绘底图的静态结构节点在 .tscn 中打上 metadata/baked_in_backdrop = true。
## 注意：不调用 add_child，避免 _ready() 写入运行期临时节点；节点在磁盘中保持 visible = true，
## 运行期由 map_handpainted_backdrop._sync_fallback_visibility() 在春季度底图激活时隐藏视觉，
## 且 map_root.objects() 与离线 air_walls 检查均保留碰撞。

const SCENE_DIR := "res://tools/art/map_grid/scenes"
const WORK_ROOT := "res://.test_runs/backdrop_work"


func _init() -> void:
	call_deferred("_run")


func _parse_maps() -> Array:
	var maps: Array = []
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_user_args())
	all_args.append_array(OS.get_cmdline_args())
	for a in all_args:
		var s := String(a)
		if s.begins_with("maps="):
			for part in s.substr(5).split(",", false):
				var id := part.strip_edges()
				if id != "" and not maps.has(id):
					maps.append(id)
		elif s.begins_with("map="):
			var id := s.substr(4).strip_edges()
			if id != "" and not maps.has(id):
				maps.append(id)
	return maps


func _parse_only() -> Array:
	var only: Array = []
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_user_args())
	all_args.append_array(OS.get_cmdline_args())
	for a in all_args:
		var s := String(a)
		if s.begins_with("only="):
			for part in s.substr(5).split(",", false):
				var rel := part.strip_edges()
				if rel != "" and not only.has(rel):
					only.append(rel)
	return only


func _run() -> void:
	var maps := _parse_maps()
	if maps.is_empty():
		printerr("[mark_baked_structures] pass map=<id> or maps=id1,id2")
		quit(1)
		return
	var only_filter := _parse_only()
	var err_cnt := 0
	for map_id in maps:
		if not _mark_one(String(map_id), only_filter):
			err_cnt += 1
	quit(1 if err_cnt > 0 else 0)


func _clear_stale_meta(n: Node) -> void:
	if n.has_meta("baked_in_backdrop"):
		n.remove_meta("baked_in_backdrop")
	for ch in n.get_children():
		_clear_stale_meta(ch)


func _mark_one(map_id: String, only_filter: Array = []) -> bool:
	var struct_path := ProjectSettings.globalize_path("%s/%s/structures.json" % [WORK_ROOT, map_id])
	if not FileAccess.file_exists(struct_path):
		printerr("[mark_baked_structures] missing %s" % struct_path)
		return false
	var json_txt := FileAccess.get_file_as_string(struct_path)
	var data: Variant = JSON.parse_string(json_txt)
	if not (data is Dictionary):
		printerr("[mark_baked_structures] bad json %s" % struct_path)
		return false

	var scene_path := "%s/%s.tscn" % [SCENE_DIR, map_id]
	var packed := load(scene_path) as PackedScene
	if packed == null:
		printerr("[mark_baked_structures] missing scene %s" % scene_path)
		return false
	var root := packed.instantiate()

	var fp_before: String = root.fingerprint() if root.has_method("fingerprint") else ""
	var grid_before: Array = root.blocked_grid() if root.has_method("blocked_grid") else []

	for layer_name in ["桥码头", "贴地", "摆设"]:
		var layer := root.get_node_or_null(layer_name)
		if layer != null:
			_clear_stale_meta(layer)

	var marked := 0
	var entries: Array = (data as Dictionary).get("structures", [])
	for s in entries:
		var rel_path := String((s as Dictionary).get("path", ""))
		if not only_filter.is_empty() and not only_filter.has(rel_path):
			continue
		var target := root.get_node_or_null(NodePath(rel_path))
		if target == null:
			printerr("[mark_baked_structures] %s: missing node %s" % [map_id, rel_path])
			root.free()
			return false
		target.set_meta("baked_in_backdrop", true)
		if target is CanvasItem:
			(target as CanvasItem).visible = true
		marked += 1

	if not only_filter.is_empty() and marked != only_filter.size():
		printerr("[mark_baked_structures] %s: only_filter expected %d, marked %d" % [map_id, only_filter.size(), marked])
		root.free()
		return false

	var fp_after: String = root.fingerprint() if root.has_method("fingerprint") else ""
	var grid_after: Array = root.blocked_grid() if root.has_method("blocked_grid") else []
	if fp_before != fp_after or grid_before != grid_after:
		printerr("[mark_baked_structures] %s: fingerprint or blocked_grid changed!" % map_id)
		root.free()
		return false

	var out_packed := PackedScene.new()
	var pack_err := out_packed.pack(root)
	if pack_err != OK:
		printerr("[mark_baked_structures] %s: pack failed %d" % [map_id, pack_err])
		root.free()
		return false
	var save_err := ResourceSaver.save(out_packed, scene_path)
	root.free()
	if save_err != OK:
		printerr("[mark_baked_structures] %s: save failed %d" % [map_id, save_err])
		return false

	print("[mark_baked_structures] %s: marked %d nodes, fp=%s unchanged" % [map_id, marked, fp_after.left(12)])
	return true
