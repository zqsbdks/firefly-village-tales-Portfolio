extends SceneTree
## 正式农场灰盒截图（2026-11-05）：整张图一张；再按游戏镜头（每格 64 屏幕像素，1080p 一屏约 30×17 格）拍房子周围、
## 东边牧棚和小池塘、西南池塘三处。存到 reports/farm_formal_20261105/。
## 要窗口：Godot_console --path . --resolution 1920x1080 --script res://tools/art/farm_formal/capture_farm_formal_graybox.gd

const OUT := "res://reports/farm_formal_20261105/"
const SHOTS := {"graybox_house": Vector2(46.5, 20.0), "graybox_east": Vector2(76.0, 22.0), "graybox_pond": Vector2(20.0, 58.0)}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var map: Node2D = load("res://tools/art/farm_formal/farm_formal_graybox.tscn").instantiate()
	root.add_child(map)
	var cam := Camera2D.new()
	root.add_child(cam)
	cam.make_current()
	var world := Vector2(map.size) * 16.0
	var win := root.get_visible_rect().size
	var z := minf(win.x / world.x, win.y / world.y)
	await _shot(cam, Vector2(z, z), world / 2.0, "graybox_full")
	for name in SHOTS:
		await _shot(cam, Vector2(4, 4), SHOTS[name] * 16.0, name)
	quit()


func _shot(cam: Camera2D, zoom: Vector2, at: Vector2, name: String) -> void:
	cam.zoom = zoom
	cam.position = at
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("CAPTURE ", name)
