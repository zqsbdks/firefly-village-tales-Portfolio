extends "res://tools/qa/home_audit/capture_home.gd"
## 主角家整间截图（2026-11-23 用户：“我们主角家呢，也给我看看”）：开新档，0～3 级各拍一张整间（3 级加拍二楼），
## 镜头缩到整间入镜、藏起界面层，人也藏起来。升级、进家的夹具照 capture_home.gd。
## Godot_console --path . --resolution 1920x1080 --position -6000,-6000 --script res://tools/qa/home_audit/capture_home_full.gd -- out=<目录>


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_home_full/"
	root.add_child(farm)
	await process_frame
	print("SHOT 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	s = farm.session
	give({"wood": 950, "stone": 450, "iron_ore": 20, "gold_ore": 20}, 300000)
	enter_home()
	await whole("home", "主角家_0级")
	upgrade([])
	enter_home()
	await whole("home", "主角家_1级（加厨房）")
	upgrade([1, 3])
	enter_home()
	await whole("home", "主角家_2级（加后屋）")
	upgrade([1, 3, 5, 7])
	enter_home()
	await whole("home", "主角家_3级_1楼")
	place("home", HomeLayout.stairs_rect(3).get_center())
	var up: Dictionary = s.travel("home_up")
	farm.player.position = s.player_position
	farm._arrive(up); farm._sync_view(); farm._update_camera()
	await whole("home_2f", "主角家_3级_2楼")
	quit()


## 整间入镜：按这一级这层的格数算镜头缩放，界面层（CanvasLayer）和人都藏起来再拍。
func whole(area: String, name: String) -> void:
	farm._close_modal()
	await _frames(20)
	root.size = Vector2i(1920, 1080)
	await _frames(3)
	var cells := Vector2(HomeLayout.size(World.home_level, area))
	var vp := root.get_visible_rect().size   # 游戏画面按小尺寸画再整数放大，镜头缩放按这个算
	var z := minf(vp.x / (cells.x * 16.0 + 32.0), vp.y / (cells.y * 16.0 + 32.0))
	farm.set_process(false)
	farm.camera.zoom = Vector2(z, z)
	farm.camera.offset = Vector2.ZERO
	farm.camera.drag_horizontal_enabled = false
	farm.camera.drag_vertical_enabled = false
	for k in ["limit_left", "limit_top"]: farm.camera.set(k, -100000)
	for k in ["limit_right", "limit_bottom"]: farm.camera.set(k, 100000)
	farm.camera.global_position = cells * 8.0
	farm.camera.reset_smoothing()
	farm.player.visible = false
	var hidden := []
	for c in farm.get_children():
		if c is CanvasLayer and c.visible:
			c.visible = false
			hidden.append(c)
	await _frames(10)
	await RenderingServer.frame_post_draw
	# 新做法正式场景从墙顶（y = -16）画到最南排下沿：镜头略微缩小居中，整间（含北墙顶与大门/阳台）完整入镜
	farm.camera.zoom = Vector2(z, z) * 0.85
	farm.camera.global_position = cells * 8.0 + Vector2(0, -4)
	farm.camera.reset_smoothing()
	await _frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")) if out_dir.begins_with("res://") else out_dir.path_join(name + ".png"))
	print("SHOT ", name, " 格数 ", cells, " 级 ", World.home_level)
	for c in hidden: c.visible = true
	farm.player.visible = true
	farm.set_process(true)
