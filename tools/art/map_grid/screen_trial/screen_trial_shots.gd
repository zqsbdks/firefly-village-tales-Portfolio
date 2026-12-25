extends SceneTree
## 一屏试做截图（2026-11-23）：离屏视口按指定像素渲染（做法同格子试验图 grid_trial_shots.gd）。
## 1080p、100% 时一源像素 = 一屏幕像素，离屏视口没有底图放大，所以镜头缩放 4（每格 16 世界单位 × 4 = 64 像素）。
## 拍：1080p 一屏（30×17 格）、和样张同框的 1536×1024（地图格 4..28、2..18）、只有地面的同框。
## 要开窗口跑：Godot_console --path . --script res://tools/art/map_grid/screen_trial/screen_trial_shots.gd -- out=<目录>/

const Builder := preload("res://tools/art/map_grid/screen_trial/screen_trial.gd")
var out_dir := "F:/gg_api/验收证据/20261123_一屏试做/"
var asset_dir := "res://tools/art/map_grid/screen_trial/assets"
var v2 := false                                # 加参数 v2：拍第二块（同一套件、弯河和两块广场，layout.build_cls2）


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="): out_dir = arg.substr(4)
		if arg.begins_with("assets="): asset_dir = arg.substr(7)
		if arg == "v2": v2 = true
		if arg == "full": full = true
		if arg.begins_with("only="): only = arg.substr(5).split(",")
	call_deferred("_run")


var cur_map := ""
var only: PackedStringArray = []              # 加参数 only=2_1,2_2：全图模式只拍这几屏（不拍缩小全图）
var full := false                              # 加参数 full：拍商店街全图（候选 A，assets/full）：缩小全图一张 + 1080p 一屏一屏切开


func _run_full() -> void:
	asset_dir = "res://tools/art/map_grid/screen_trial/assets/full"
	if only.is_empty():
		await _shot("全图_每格16像素", Vector2i(1536, 1216), Vector2(48, 38), 1.0)
		await _shot("全图_每格32像素", Vector2i(3072, 2432), Vector2(48, 38), 2.0)
	var cx := [15.0, 39.0, 63.0, 81.0]
	var cy := [8.5, 23.0, 38.0, 53.0, 67.5]
	for j in cy.size():
		for i in cx.size():
			if only.is_empty() or ("%d_%d" % [j + 1, i + 1]) in only:
				await _shot("屏_%d_%d" % [j + 1, i + 1], Vector2i(1920, 1080), Vector2(cx[i], cy[j]), 4.0)
	if only.is_empty() and FileAccess.file_exists(asset_dir.path_join("map_market.json")):      # 周六早市开市时的广场
		cur_map = "map_market.json"
		await _shot("屏_周六早市", Vector2i(1920, 1080), Vector2(48, 41), 4.0)
		cur_map = ""
	print("截图完成 ", out_dir)
	quit()


func _shot(nm: String, size: Vector2i, center_cells: Vector2, zoom: float, ground_only := false) -> void:
	var vp := SubViewport.new()
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.snap_2d_transforms_to_pixel = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(vp)
	var m = Builder.new()
	if v2: m.map_name = "map2.json"
	if cur_map != "": m.map_name = cur_map
	m.build(ProjectSettings.globalize_path(asset_dir), ground_only)
	vp.add_child(m)
	var cam := Camera2D.new()
	cam.zoom = Vector2(zoom, zoom)
	cam.position = (center_cells * 16.0 * zoom).round() / zoom
	vp.add_child(cam)
	cam.make_current()
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))
	vp.queue_free()
	await process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	if full:
		await _run_full()
		return
	if v2:
		await _shot("第二块_1080p", Vector2i(1920, 1080), Vector2(16, 9.5), 4.0)
		print("截图完成 ", out_dir)
		quit()
		return
	await _shot("一屏_1080p", Vector2i(1920, 1080), Vector2(16, 9.5), 4.0)
	await _shot("和样张同框", Vector2i(1536, 1024), Vector2(16, 10), 4.0)
	await _shot("和样张同框_只有地面", Vector2i(1536, 1024), Vector2(16, 10), 4.0, true)
	print("截图完成 ", out_dir)
	quit()
