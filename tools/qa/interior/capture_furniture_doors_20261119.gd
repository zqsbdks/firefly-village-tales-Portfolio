extends SceneTree
## 2026-11-19 家具与室内门补图验收截图（批次 art_work/furniture_doors_20261119/）：
## 染坊、片山家、朝仓家二楼换上的新家具近景；洋式侧面门、浴室磨砂玻璃门（正面、侧面）、汤屋露天玻璃拉门的关、全开两帧。
## 输出 reports/furniture_doors_20261119/。
## Godot_console --path . --script res://tools/qa/interior/capture_furniture_doors_20261119.gd
var farm
var s
var out_dir := "res://reports/furniture_doors_20261119/"

## [图, 焦点（世界坐标）, 文件名]
const FURNITURE := [
	["room_dyework", Vector2(120, 240), "家具_染坊店面_展示长桌与悬挂架"],
	["room_dyework", Vector2(176, 80), "家具_染坊染场_染料瓶罐架"],
	["room_dyework_2f", Vector2(160, 250), "家具_染坊二楼_果物小托盘"],
	["room_katayama", Vector2(400, 90), "家具_片山家道具间_纸芝居道具架"],
	["room_katayama", Vector2(220, 360), "家具_片山家牌棋室_桌游收藏矮柜"],
	["room_asakura_2f", Vector2(100, 230), "家具_朝仓家二楼_未下完的围棋矮桌"],
	["room_asakura_2f", Vector2(300, 60), "家具_朝仓家二楼_千夏书桌小把戏盘"],
]
## [图, 门样式, 朝向]
const DOORS := [
	["room_kashiwagi", "panel", "side"],
	["room_asakura", "bath", "front"],
	["room_boat", "bath", "side"],
	["room_onsen_men", "onsenglass", "front"],
]


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func():
		push_error("capture_furniture_doors_20261119 watchdog timeout (300s)")
		OS.kill(OS.get_process_id())
	)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _snap(name: String, focus: Vector2, zoom_scale := 3.0) -> void:
	farm.canvas.hide()
	farm.grid_overlay.hide()
	farm.grid_target.hide()
	if is_instance_valid(farm.area_banner):
		farm.area_banner.queue_free()
	if is_instance_valid(farm.tip_panel):
		farm.tip_panel.visible = false
	farm.camera.zoom = Vector2(zoom_scale, zoom_scale)
	farm.camera.position = focus
	farm.camera.position_smoothing_enabled = false
	farm.camera.force_update_scroll()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("SHOT ", name)


func _go(area: String) -> void:
	s._area = area
	s.set_player_position(Vector2(8, 8))
	farm.player.position = Vector2(8, 8)
	farm._apply_area()
	farm._sync_view()


func _start() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.test_runs/furniture_doors_save/"))
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "res://.test_runs/furniture_doors_save/"
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.guide.enabled = false
	farm.story_check = false
	farm.start_new_game()
	farm._close_modal()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	s = farm.session
	for f in FURNITURE:
		_go(f[0])
		await _snap(f[2], f[1])
	for d in DOORS:
		_go(d[0])
		var hit = null
		for pair in farm.bedroom_door_views.get(d[0], []):
			if str(pair[1].get("style", "")) == d[1] and str(pair[1].face) == d[2]:
				hit = pair
				break
		if hit == null:
			push_error("DOOR NOT FOUND %s %s %s" % d)
			continue
		var node = hit[0]
		for v in [0.0, 0.5, 1.0]:
			node.open = v
			node.target = v
			node.queue_redraw()
			await _snap("门_%s_%s_%s_%d" % [d[1], d[2], d[0], int(v * 2)], node.position - Vector2(0, 20), 4.0)
	print("DONE")
	quit()
