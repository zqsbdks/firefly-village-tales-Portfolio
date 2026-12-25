extends SceneTree
## 抓取每张户外地图 1:1（每格 64px）底图引导图：
## 1) base_master.png：关闭旧手绘底图（shop_street 保留原清晰手绘底图），仅保留 1:1 混合地面/水岸/海面（或暗河原生/温泉地面）作为色块与岸线布局引导；
## 2) guide_master.png：叠加需融进底图的静态结构（桥、码头、栈道、看台底台、石墙、洞壁、违和楼梯等）；
## 3) structures.json：记录每个被融合节点的场景相对路径、贴图与像素包围盒。

const SCENE_DIR := "res://tools/art/map_grid/scenes"
const DEFAULT_OUT := "res://.test_runs/backdrop_work"
const LAYER_HIDE := [
	"灰盒", "玩家地砖", "耕地", "高台", "桥码头", "阴影", "贴地",
	"墙身", "摆设", "屋顶", "最前", "属性", "区域", "房间", "标记", "点位", "触发点", "环境"
]
const BAKE_TEX_STEMS := {
	"bridge_h": true,
	"bridge_wood": true,
	"img_256x473_e14bd987": true,
	"dock": true,
	"deck_planks": true,
	"boardwalk_h": true,
	"boardwalk_deck": true,
	"boardwalk_deck_s": true,
	"lookout_deck": true,
	"wall_stone": true,
	"ledge_straight_loop": true,
	"cave_wall": true,
	"SM_stone_k3": true,
	"ledge_stairs": true,
	"stone_stair_top": true,
	"stone_stair_mid": true,
	"stone_stair_bottom": true,
	"paddy_tile": true,
	"paddy_ridge_n": true,
	"paddy_ridge_s": true,
	"paddy_ridge_e": true,
	"paddy_ridge_w": true,
	"paddy_ridge_out_sw": true,
	"paddy_ridge_out_nw": true,
	"paddy_ridge_out_ne": true,
	"paddy_ridge_out_se": true,
	"paddy_ridge_in_sw": true,
	"paddy_ridge_in_nw": true,
	"paddy_ridge_in_ne": true,
	"paddy_ridge_in_se": true,
	"ground_sand": true,
	"ruin_floor": true,
}

func _init() -> void:
	call_deferred("_run")


func _parse_args() -> Dictionary:
	var out := {"maps": [], "out": DEFAULT_OUT}
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_user_args())
	all_args.append_array(OS.get_cmdline_args())
	for a in all_args:
		var s := String(a)
		if s.begins_with("maps="):
			for part in s.substr(5).split(",", false):
				var id := part.strip_edges()
				if id != "" and not out["maps"].has(id):
					out["maps"].append(id)
		elif s.begins_with("map="):
			var id := s.substr(4).strip_edges()
			if id != "" and not out["maps"].has(id):
				out["maps"].append(id)
		elif s.begins_with("out="):
			out["out"] = s.substr(4).strip_edges()
	return out


func _run() -> void:
	var cfg := _parse_args()
	var maps: Array = cfg["maps"]
	if maps.is_empty():
		var tile_maps := preload("res://runtime/tile_maps.gd")
		for id in tile_maps.OUTDOOR_IDS:
			maps.append(String(id))
	var out_root := String(cfg["out"]).rstrip("/")
	for map_id in maps:
		await _capture_one(String(map_id), out_root)
	quit(0)


func _collect_baked_nodes(m: Node, map_id: String) -> Array:
	var res: Array = []
	for layer_name in ["桥码头", "贴地", "摆设"]:
		var layer := m.get_node_or_null(layer_name)
		if layer == null:
			continue
		_walk_collect(layer, map_id, res)
	return res


func _walk_collect(node: Node, map_id: String, res: Array) -> void:
	if _is_baked_structure(node, map_id):
		res.append(node)
		return
	for ch in node.get_children():
		_walk_collect(ch, map_id, res)


func _node_tex(node: Node) -> Texture2D:
	if node is Sprite2D:
		return (node as Sprite2D).texture
	var v: Variant = node.get("texture")
	if v is Texture2D:
		return v
	return null


func _is_baked_structure(node: Node, map_id: String) -> bool:
	var tex := _node_tex(node)
	if tex == null:
		return false
	var path := String(tex.resource_path)
	if path == "":
		return false
	var stem := path.get_file().get_basename()
	if BAKE_TEX_STEMS.has(stem):
		return true
	if map_id == "sea_slope" and stem == "gate_post_stone":
		return true
	return false


func _world_aabb(node: CanvasItem) -> Array:
	# 返回 [总Rect2(像素 coords), 子Rect2数组(像素 coords)]
	var xform := node.get_global_transform()
	var sub_rects: Array = []
	if "cells" in node:
		var cells: PackedVector2Array = node.get("cells")
		var lip := float(node.get("lip")) if "lip" in node else 0.0
		var total := Rect2()
		var has_any := false
		for c in cells:
			var lr := Rect2(Vector2(c) * 16.0, Vector2(16.0, 16.0 + lip))
			var wr := _xform_rect(xform, lr)
			var pr := Rect2(wr.position * 4.0, wr.size * 4.0)
			sub_rects.append(pr)
			total = pr if not has_any else total.merge(pr)
			has_any = true
		return [total, sub_rects]
	var local_r := Rect2()
	if node is Sprite2D:
		local_r = (node as Sprite2D).get_rect()
	elif "length_px" in node and "vertical" in node:
		var tex := _node_tex(node)
		var lpx := float(node.get("length_px"))
		if bool(node.get("vertical")):
			local_r = Rect2(Vector2.ZERO, Vector2(float(tex.get_width()) * 0.25, lpx * 0.25))
		else:
			local_r = Rect2(Vector2.ZERO, Vector2(lpx * 0.25, float(tex.get_height()) * 0.25))
	elif "length_px" in node:
		var tex := _node_tex(node)
		var lpx := float(node.get("length_px"))
		var h := float(tex.get_height()) * 0.25
		local_r = Rect2(Vector2(0.0, -h), Vector2(lpx * 0.25, h))
	var wr := _xform_rect(xform, local_r)
	var pr := Rect2(wr.position * 4.0, wr.size * 4.0)
	return [pr, [pr]]


func _xform_rect(xform: Transform2D, r: Rect2) -> Rect2:
	var p0 := xform * r.position
	var p1 := xform * Vector2(r.end.x, r.position.y)
	var p2 := xform * Vector2(r.position.x, r.end.y)
	var p3 := xform * r.end
	var minx := minf(minf(p0.x, p1.x), minf(p2.x, p3.x))
	var miny := minf(minf(p0.y, p1.y), minf(p2.y, p3.y))
	var maxx := maxf(maxf(p0.x, p1.x), maxf(p2.x, p3.x))
	var maxy := maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y))
	return Rect2(Vector2(minx, miny), Vector2(maxx - minx, maxy - miny))


func _rect_to_arr(r: Rect2) -> Array:
	return [r.position.x, r.position.y, r.size.x, r.size.y]


func _hide_all_canvas_descendants(n: Node) -> void:
	for ch in n.get_children():
		if ch is CanvasItem:
			(ch as CanvasItem).visible = false
		_hide_all_canvas_descendants(ch)


func _show_with_parents(n: Node, stop_at: Node) -> void:
	var cur: Node = n
	while cur != null and cur != stop_at:
		if cur is CanvasItem:
			(cur as CanvasItem).visible = true
		cur = cur.get_parent()


func _show_subtree_canvas(n: Node) -> void:
	if n is CanvasItem:
		(n as CanvasItem).visible = true
	for ch in n.get_children():
		_show_subtree_canvas(ch)


func _capture_one(map_id: String, out_root: String) -> void:
	var scene_path := "%s/%s.tscn" % [SCENE_DIR, map_id]
	if not ResourceLoader.exists(scene_path):
		push_error("missing scene: %s" % scene_path)
		return
	var packed := load(scene_path) as PackedScene
	var m := packed.instantiate()
	var sz: Vector2i = m.get("size") if "size" in m else Vector2i(80, 40)

	# 在进树前标记 baked_in_backdrop，阻止 _ready 里的合批逻辑把待融合贴地节点合并掉
	var baked_nodes := _collect_baked_nodes(m, map_id)
	for bn in baked_nodes:
		bn.set_meta("baked_in_backdrop", true)

	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.size = sz * 64

	var cam := Camera2D.new()
	cam.position = Vector2(sz) * 8.0
	cam.zoom = Vector2(4.0, 4.0)
	cam.position_smoothing_enabled = false
	cam.enabled = true

	get_root().add_child(vp)
	vp.add_child(m)
	vp.add_child(cam)
	cam.make_current()

	await process_frame
	await process_frame

	var hp := m.get_node_or_null("地面/手绘底图")
	if hp != null:
		if map_id == "shop_street":
			(hp as CanvasItem).visible = true
		else:
			(hp as CanvasItem).visible = false
		if hp.has_method("_sync_fallback_visibility"):
			hp.call("_sync_fallback_visibility")

	var ground := m.get_node_or_null("地面")
	if map_id != "shop_street" and ground != null and ground.get_node_or_null("混合地面") == null and ground.has_method("rebuild"):
		ground.call("rebuild")
		await process_frame

	# 隐藏所有非地面层（包括运行期挂载的环境节点）
	for ch in m.get_children():
		if ch.name == "地面":
			continue
		if map_id == "cloud_onsen" and ch.name == "美术_温泉地面":
			continue
		if ch is CanvasItem:
			(ch as CanvasItem).visible = false

	# 隐藏地面数据层（以防未在场景里隐藏）
	var gdata := m.get_node_or_null("地面/地面数据")
	if gdata is CanvasItem:
		(gdata as CanvasItem).visible = false

	await process_frame
	await process_frame

	var dir_path := "%s/%s" % [out_root, map_id]
	var abs_dir := ProjectSettings.globalize_path(dir_path)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var base_img := vp.get_texture().get_image()
	base_img.save_png("%s/base_master.png" % abs_dir)

	# 第二步：叠加静态待融合结构 -> guide_master.png
	for layer_name in ["桥码头", "贴地", "摆设"]:
		var layer := m.get_node_or_null(layer_name)
		if layer is CanvasItem:
			_hide_all_canvas_descendants(layer)
			(layer as CanvasItem).visible = true

	var entries: Array = []
	for bn in baked_nodes:
		_show_subtree_canvas(bn)
		_show_with_parents(bn, m)
		var tex := _node_tex(bn)
		var aabb := _world_aabb(bn as CanvasItem)
		var sub_arr: Array = []
		for sr in aabb[1]:
			sub_arr.append(_rect_to_arr(sr))
		entries.append({
			"path": String(m.get_path_to(bn)),
			"name": String(bn.name),
			"tex": String(tex.resource_path) if tex != null else "",
			"stem": String(tex.resource_path).get_file().get_basename() if tex != null else "",
			"rect_px": _rect_to_arr(aabb[0]),
			"sub_rects_px": sub_arr,
		})

	await process_frame
	await process_frame

	var guide_img := vp.get_texture().get_image()
	guide_img.save_png("%s/guide_master.png" % abs_dir)

	var meta := {
		"map_id": map_id,
		"size_tiles": [sz.x, sz.y],
		"size_px": [sz.x * 64, sz.y * 64],
		"count": entries.size(),
		"structures": entries,
	}
	var f := FileAccess.open("%s/structures.json" % abs_dir, FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "\t") + "\n")
	f.close()

	print("[capture_backdrop_guide] %s: %dx%d px, %d baked structures" % [map_id, sz.x * 64, sz.y * 64, entries.size()])
	vp.queue_free()
	await process_frame
