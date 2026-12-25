extends SceneTree
## 玩家墙纸变体自查（2026-11-22）：开新档在家里醒来，把家里的墙依次换成各种墙纸截图，看主条和 _v2、_v3 混铺的效果。
## 墙纸一列一列按 tools/art/map_format/map_room.gd 的 column_path 随机取主条或变体（同一张图同一列固定）。
## 用法：Godot_console --path . --position -6000,-6000 --resolution 1920x1080 --script res://tools/art/map_format/capture_home_wallpapers.gd -- out=<目录> [ids=tile_01_2,tile_05_4] [zoom=2.5]
## zoom：镜头在游戏原有放大上再放大几倍拍近景（看列与列的交界），文件名加“_近景”。
const IDS := ["tile_01_2", "tile_01_3", "tile_01_4", "tile_02_2", "tile_02_3", "tile_02_4", "tile_03_1", "tile_03_2", "tile_03_4",
	"tile_04_1", "tile_04_2", "tile_04_3", "tile_04_4", "tile_05_1", "tile_05_2", "tile_05_3", "tile_05_4"]
var farm
var out_dir := "res://.test_runs/home_wallpapers/"
var ids: Array = IDS.duplicate()
var zoom := 1.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		if a.begins_with("ids="): ids = Array(a.substr(4).split(","))
		if a.begins_with("zoom="): zoom = float(a.substr(5))
	call_deferred("_start")


func _start() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	root.size = Vector2i(1920, 1080)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://home_wallpaper_shot/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	for i in 10: await process_frame
	farm.guide.enabled = false
	farm.pending_profile = {"name": "小满", "gender": "female", "farm": ""}
	print("SHOT 开新档 ", farm.start_new_game().get("ok", false), " 在 ", farm.area)
	farm._close_modal()
	farm.insect_look_due = false
	farm.insect_look_asked = true
	if farm.area != "home": farm._enter_home()
	for i in 40: await process_frame
	farm._close_modal()
	# 人挪到北墙根下（镜头跟人走，墙才在画面里），面朝上
	var spot := Vector2(farm.player.position.x, 40.0)
	farm.session.set_player_position(spot)
	farm.player.position = spot
	farm.player.facing = Vector2.UP
	for i in 20:
		root.size = Vector2i(1920, 1080)
		await process_frame
	print("SHOT 进家 ", farm.area, " 人在 ", farm.player.position)
	# 截图只看墙：界面藏起来，镜头往上挪，让整面墙（墙顶木线到踢脚线）都在画面里
	farm.canvas.visible = false
	farm.camera.limit_top = -100000
	farm.camera.offset.y = -60.0
	if zoom != 1.0:
		farm.set_process(false)  # 停掉每帧的镜头更新（_update_camera 会把放大改回去）
		farm.camera.zoom *= zoom
		farm.camera.offset = Vector2.ZERO
		farm.camera.position = Vector2(farm.player.position.x, 8.0)  # 墙在世界坐标 y -16～32（墙顶在地图外一排）
	for id in ids:
		var decor: Dictionary = farm.state.get("decor", {}).duplicate(true)
		decor["wall"] = id
		farm.state["decor"] = decor
		var home = farm.area_roots.get("home")
		home.set_decor(decor)
		home.queue_redraw()
		for i in 20:
			root.size = Vector2i(1920, 1080)
			home.set_decor(decor)
			await process_frame
		print("SHOT ", id, " 墙画的是 ", home.style_art("wall"))
		var path: String = out_dir.path_join("墙纸_%s%s.png" % [id, "_近景" if zoom != 1.0 else ""])
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	quit()
