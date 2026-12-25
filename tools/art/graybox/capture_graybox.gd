extends SceneTree
## 可走灰盒的连通检查与实机截图（1080p 四处 + 720p 一处），不改项目配置。需图形后端。
const OUT := "res://reports/graybox_20261104/"
const SHOTS := [["c_plaza_1080.png", Vector2(52, 45)], ["c_upper_1080.png", Vector2(40, 17)],
	["c_lower_1080.png", Vector2(60, 68)], ["c_park_1080.png", Vector2(90, 40)], ["c_behind_roof_1080.png", Vector2(30, 33)]]


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _shot(game: Node, tile: Vector2, file: String) -> void:
	game.player.position = (tile + Vector2(0.5, 0.9)) * 16.0
	game.camera.reset_smoothing()
	for i in 30:
		game.update_occlusion(1.0 / 30.0)
		await process_frame
	game._update_hud()
	await _frames(2)
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + file))
	print("GRAYBOX_CAPTURE ", file)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1920, 1080)
	var game = load("res://tools/art/graybox/play_graybox.tscn").instantiate()
	game.input_enabled = false
	root.add_child(game)
	await _frames(4)
	print("GRAYBOX_UNREACHABLE ", game.unreachable())
	for s in SHOTS:
		await _shot(game, s[1], s[0])
	root.size = Vector2i(1280, 720)
	await _frames(3)
	await _shot(game, Vector2(52, 45), "c_plaza_720.png")
	quit()
