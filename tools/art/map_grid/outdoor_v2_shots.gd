extends SceneTree
## 通用户外地图第二版截图脚本（2026-11-24 从 shop_street_v2_shots.gd 抽离）：
## 只摆地图场景，不进游戏；自动按地图尺寸拍缩小全图一张（每格 16 像素）+ 1080p 一屏一屏（每格 64 像素，覆盖全图）。
## 用法：
##   Godot_console --path . --script res://tools/art/map_grid/outdoor_v2_shots.gd -- map=<图编号> "out=<目录>/" [only=1_1,2_1] [full=0]

var map_id := "shop_street"
var out_dir := ""
var only: PackedStringArray = []
var full := true
var screens := true


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("map="): map_id = arg.substr(4)
		if arg.begins_with("out="): out_dir = arg.substr(4)
		if arg.begins_with("only="): only = arg.substr(5).split(",")
		if arg == "full=0": full = false
		if arg == "screens=0": screens = false
	if out_dir == "":
		out_dir = "res://.test_runs/%s_v2/" % map_id
	call_deferred("_run")


func _centers(total: float, view: float) -> Array:
	if total <= view:
		return [total * 0.5]
	var half := view * 0.5
	var n := int(ceil((total - view) / (view * 0.8))) + 1
	var res := []
	for i in n:
		var t := float(i) / float(n - 1)
		res.append(snappedf(lerpf(half, total - half, t), 0.5))
	return res


func _run() -> void:
	var scene_path := "res://tools/art/map_grid/scenes/%s.tscn" % map_id
	DirAccess.make_dir_recursive_absolute(out_dir)
	var probe: Node2D = load(scene_path).instantiate()
	var sz: Vector2i = probe.size
	probe.free()
	if full and only.is_empty():
		await _shot(scene_path, "全图_每格16像素", Vector2i(sz.x * 16, sz.y * 16), Vector2(sz.x * 0.5, sz.y * 0.5), 1.0)
	var cx := _centers(float(sz.x), 30.0)
	var cy := _centers(float(sz.y), 17.0)
	# 商店街保持与既有 20 屏验收坐标完全一致，方便逐像素比对
	if map_id == "shop_street" and sz == Vector2i(96, 76):
		cx = [15.0, 39.0, 63.0, 81.0]
		cy = [8.5, 23.0, 38.0, 53.0, 67.5]
	if not screens:
		print("截图完成 ", map_id, " -> ", out_dir, " (仅全图)")
		quit()
		return
	for j in cy.size():
		for i in cx.size():
			var k := "%d_%d" % [j + 1, i + 1]
			if only.is_empty() or k in only:
				await _shot(scene_path, "屏_" + k, Vector2i(1920, 1080), Vector2(cx[i], cy[j]), 4.0)
	print("截图完成 ", map_id, " -> ", out_dir, " (", cx.size(), "x", cy.size(), " 屏)")
	quit()


func _shot(scene_path: String, nm: String, size: Vector2i, center_cells: Vector2, zoom: float) -> void:
	var vp := SubViewport.new()
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.snap_2d_transforms_to_pixel = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(vp)
	var m: Node2D = load(scene_path).instantiate()
	vp.add_child(m)
	var cam := Camera2D.new()
	cam.zoom = Vector2(zoom, zoom)
	cam.position = (center_cells * 16.0 * zoom).round() / zoom
	vp.add_child(cam)
	cam.make_current()
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))
	vp.queue_free()
	await process_frame
