extends SceneTree
## 图块版树摇检查（商店街 C 图块版，tree_sway.gdshader。用户 2026-11-04 说树不动了：着色器编译失败，没被发现）：在池塘公园看点隔 0.75 秒截两帧，
## 按每棵会摇的树在屏幕上的位置，分别量树冠（贴图上部四成）和树干（贴图底部一成半）两帧之间的平均像素变化。
## 树冠要明显在变、树干要几乎不变才算对；同时数树冠里“相邻两行变化差得很多”的比例，看有没有一行一行的条纹。
## 不撒落叶（关掉 _process），免得落叶算进变化里。运行要窗口：
## Godot_console --path . --resolution 1920x1080 --script res://tools/art/map_format/check_sway.gd
func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var game = load("res://tools/art/village_c_tilemap/play_village_c_tilemap.tscn").instantiate()
	game.input_enabled = false
	root.add_child(game)
	game.set_process(false)
	await _frames(2)
	game.hud.visible = false
	game.player.position = (Vector2(90, 38) + Vector2(0.5, 0.9)) * 16.0
	game.camera.reset_smoothing()
	await _frames(10)
	var a := root.get_texture().get_image()
	await _frames(22)  # 约 0.75 秒（录像以外按实际帧率）
	var b := root.get_texture().get_image()
	var screen := Rect2(Vector2.ZERO, Vector2(1920, 1080))
	var rows := []
	for s in game.world.get_children():
		if not (s is Sprite2D and s.material is ShaderMaterial):
			continue
		var tr: Transform2D = s.get_global_transform_with_canvas()
		var size: Vector2 = s.texture.get_size()
		var top_left: Vector2 = tr * (s.offset)
		var bottom_right: Vector2 = tr * (s.offset + size)
		var r := Rect2(top_left, bottom_right - top_left).abs()
		if not screen.encloses(r):
			continue
		var canopy := Rect2(r.position + Vector2(r.size.x * 0.25, r.size.y * 0.05), Vector2(r.size.x * 0.5, r.size.y * 0.35))
		var trunk := Rect2(r.position + Vector2(r.size.x * 0.4, r.size.y * 0.85), Vector2(r.size.x * 0.2, r.size.y * 0.12))
		var c := _diff(a, b, canopy)
		var k := _diff(a, b, trunk)
		rows.append("振幅 %s 像素：树冠平均变化 %.4f（行间突变占 %.1f%%），树干 %.4f" % [s.material.get_shader_parameter("amplitude_px"), c[0], c[1] * 100.0, k[0]])
	print("SWAY 屏幕里整棵在画面内的摇摆树 ", rows.size(), " 棵")
	for r in rows.slice(0, 8):
		print("SWAY ", r)
	quit()


## 返回 [平均亮度变化, 相邻两行平均变化相差超过 0.04 的比例]。
func _diff(a: Image, b: Image, r: Rect2) -> Array:
	var x0 := int(r.position.x)
	var y0 := int(r.position.y)
	var x1 := int(r.end.x)
	var y1 := int(r.end.y)
	var total := 0.0
	var n := 0
	var row_means := []
	for y in range(y0, y1):
		var rs := 0.0
		var rn := 0
		for x in range(x0, x1, 2):
			var d := absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance())
			rs += d
			rn += 1
		total += rs
		n += rn
		row_means.append(rs / maxf(1.0, rn))
	var jumps := 0
	for i in range(1, row_means.size()):
		if absf(row_means[i] - row_means[i - 1]) > 0.04:
			jumps += 1
	return [total / maxf(1.0, n), float(jumps) / maxf(1.0, row_means.size() - 1)]
