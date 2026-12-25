extends SceneTree
## 摆设图接入后的截图自查（2026-11-10）：开真实的游戏场景，只换显示用的摆设表，不动存档、不发命令。
##   家里：把摆设资料里有图的家具、摆件按占地一件件排进自己家的显示表，一屏排不下就分几张；
##   院子：把摆在户外的装饰、设备塞进显示用的设备表，排在农场空地上。
## 用法（要开窗口渲染，不能加 --headless；窗口放在屏幕外）：
##   Godot_console --path . --script res://tools/art/items_20261110/capture_decor.gd
## 截图存 reports/items_20261110/shots/home_<n>.png、yard_<n>.png（1920×1080，一格 64 屏幕像素）。
const Config = preload("res://runtime/game_config.gd")
const World = preload("res://runtime/clear_world.gd")
const HomeLayout = preload("res://runtime/home_layout.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const OUT := "res://reports/items_20261110/shots/"

var farm


func _initialize() -> void:
	call_deferred("run")


func shoot(name: String) -> void:
	farm._update_camera()
	farm.queue_redraw()
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("SHOT ", name)


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.position = Vector2i(-5000, -3000)
	root.size = Vector2i(1920, 1080)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://ii_capture_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	print("NEW ", farm.start_new_game().get("ok", false))
	farm.message_time = 0
	# ---- 院子：户外装饰和设备 ----
	var outdoor := []
	for id in Config.DECOR:
		if str(Config.DECOR[id].place) == "outdoor" and str(Config.DECOR[id].get("art", "")) != "":
			outdoor.append(str(id))
	for id in ["fusion_table", "gu_jar"]:
		outdoor.append(id)
	outdoor.sort()
	var per := 24
	for page in range(0, outdoor.size(), per):
		var machines := []
		var k := 0
		for id in outdoor.slice(page, page + per):
			var tile := Vector2i(54 + (k % 8) * 3, 14 + (k / 8) * 4)
			machines.append({"plot_id": Map.plot_id(tile), "device": id, "content_id": farm.session.item_content_id(id), "ready": false})
			k += 1
		farm.state["machines"] = machines
		farm._sync_machines()
		farm.player.position = Vector2((54 + 11) * 16, (14 + 5) * 16)
		await shoot("yard_%d" % (page / per + 1))
	farm.state["machines"] = []
	farm._sync_machines()
	# ---- 家里 ----
	farm._enter_home()
	farm.message_time = 0
	var tiles := HomeLayout.size(World.home_level, "home")
	var indoor := []
	for id in Config.DECOR:
		var info: Dictionary = Config.DECOR[id]
		if str(info.place) == "indoor" and str(info.get("art", "")) != "" and not info.has("layer"):
			indoor.append(str(id))
	indoor.sort()
	print("INDOOR ", indoor.size(), " OUTDOOR ", outdoor.size(), " 房间格数 ", tiles)
	var page := 1
	var x := 1
	var y := 3
	var row_h := 1
	var home := {}
	for id in indoor:
		var size: Array = Config.DECOR[id].size
		if x + int(size[0]) > tiles.x - 1:
			x = 1
			y += row_h + 2
			row_h = 1
		if y + int(size[1]) > tiles.y - 1:
			farm.area_roots["home"].set_decor({"home": home})
			await shoot("home_%d" % page)
			page += 1
			home = {}
			x = 1
			y = 3
			row_h = 1
		home["%d,%d" % [x, y]] = id
		x += int(size[0]) + 1
		row_h = maxi(row_h, int(size[1]))
	if not home.is_empty():
		farm.area_roots["home"].set_decor({"home": home})
		await shoot("home_%d" % page)
	farm.queue_free()
	await process_frame
	quit()
