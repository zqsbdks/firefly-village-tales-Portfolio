extends SceneTree
## 从正式地图上取实际叶片，按源像素 1 倍、3 倍在透明视口逐角度计数。
const Ambience := preload("res://tools/art/map_format/map_ambience.gd")
const Wheel := preload("res://tools/art/map_format/house_pinwheel.gd")
const Env := preload("res://tools/art/map_format/map_env.gd")
const SIDE := 168
const COLS := 9
const SEASONS := ["spring", "summer", "autumn", "winter"]
var checks := 0
var failures := 0
var samples := {}
var board := SubViewport.new()
var stage := SubViewport.new()


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		var output := []
		var args := ["--path", ProjectSettings.globalize_path("res://"), "--position", "-6000,-6000",
			"--audio-driver", "Dummy", "--rendering-method", "gl_compatibility", "--script", get_script().resource_path]
		var code := OS.execute(OS.get_executable_path(), args, output, true)
		for line in output: print(line)
		board.free()
		stage.free()
		quit(0 if code == 0 else 1)
		return
	for viewport in [board, stage]:
		viewport.transparent_bg = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
	board.size = Vector2i(COLS, COLS) * SIDE
	stage.size = Vector2i(64, 64)
	Env.reduced = true
	for area in ["bus_stop", "furinkoji"]:
		var map = load("res://tools/art/map_grid/scenes/%s.tscn" % area).instantiate()
		stage.add_child(map)
		map.add_child(Ambience.new())
		await process_frame
		await process_frame
		var objects: Node2D = map.get_node("摆设")
		var wheels := objects.get_children().filter(func(o): return o.get_script() == Wheel)
		check(wheels.size() == (1 if area == "bus_stop" else 2), "%s 独立风车数量 %d" % [area, wheels.size()])
		for season in SEASONS:
			map.set_season(season)
			await process_frame
			await process_frame
			for wheel in wheels:
				var id := "%s/%s/%d" % [area, season, wheel.layout.blade]
				await _check_wheel(wheel, id, season)
		map.free()
	var out := OS.get_cmdline_user_args()
	if not out.is_empty():
		var file := FileAccess.open(out[0].path_join("逐角度有效像素.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"degrees":range(0,361,5), "alpha_min":0.5, "counts":samples}, "\t"))
	print("Windmill angles: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check_wheel(wheel, id: String, season: String) -> void:
	var blade: Sprite2D = wheel.get_node("叶片")
	var rod: Sprite2D = wheel.get_node("杆")
	var hub: Vector2 = Vector2(wheel.layout[season].hub[0], wheel.layout[season].hub[1])
	var expected: Vector2 = wheel.house.to_global(wheel.house.get_rect().position + hub)
	check(blade.global_position.is_equal_approx(expected), id + " 轮毂对准原图")
	check(rod.to_global(rod.get_rect().get_center() - Vector2(0, rod.texture.get_height()/2.0)).distance_to(expected) < 0.01, id + " 杆顶接轴")
	check(blade.material == null and blade.centered and not blade.region_enabled and wheel.clip_children == CanvasItem.CLIP_CHILDREN_DISABLED, id + " 整张叶片，无着色器或裁框")
	var angle := blade.rotation
	var rod_angle := rod.rotation
	wheel._process(0.25)
	check(is_equal_approx(blade.rotation, angle), id + " 减少动态时停转")
	Env.reduced = false
	for wind in [1.0, 3.0]:
		Env.wind = wind
		angle = blade.rotation
		wheel._process(0.125)
		var rate: float = (0.5 if season == "winter" else 1.2) * (1.2 + 0.8 * wind) * 3.0
		check(is_equal_approx(blade.rotation - angle, rate * 0.125) and rod.rotation == rod_angle, id + " 风速、冬季速度、杆固定")
	Env.wind = 1.0
	Env.reduced = true
	await _check_sort(wheel, blade, id)
	for magnification in [1, 3]:
		await _count_angles(blade, id, magnification)


# 探针顶点覆盖轴心，脚点前后移动一世界单位，读回实际渲染的像素。
func _check_sort(wheel, blade: Sprite2D, id: String) -> void:
	var center := Vector2(32,32)
	var hub := blade.global_position
	stage.canvas_transform = Transform2D(0, Vector2(4,4), 0, center - hub * 4.0)
	var marker := Polygon2D.new()
	marker.color = Color.MAGENTA
	wheel.get_parent().add_child(marker)
	for front in [false, true]:
		marker.position = Vector2(hub.x, wheel.house.position.y + (1 if front else -1))
		var offset := marker.to_local(hub)
		marker.polygon = PackedVector2Array([offset+Vector2(-2,-2), offset+Vector2(2,-2), offset+Vector2(2,2), offset+Vector2(-2,2)])
		await RenderingServer.frame_post_draw
		var c := stage.get_texture().get_image().get_pixel(32,32)
		check((c.r > 0.9 and c.b > 0.9 and c.g < 0.1) == front, id + " 人物脚点排序")
	marker.free()
	# 同一轮毂分别显示、隐藏叶片，防止风车被房图盖住也通过前后测试。
	blade.hide()
	await RenderingServer.frame_post_draw
	var wall := stage.get_texture().get_image().get_pixel(32,32)
	blade.show()
	await RenderingServer.frame_post_draw
	check(wall != stage.get_texture().get_image().get_pixel(32,32), id + " 轮毂画在房图前方")


func _count_angles(blade: Sprite2D, id: String, magnification: int) -> void:
	for degree in range(0,361,5):
		var tile := degree / 5
		var sprite := blade.duplicate() as Sprite2D
		sprite.position = Vector2(tile % COLS + 0.5, tile / COLS + 0.5) * SIDE
		sprite.scale *= magnification
		sprite.rotation_degrees = degree
		board.add_child(sprite)
	await RenderingServer.frame_post_draw
	var frame := board.get_texture().get_image()
	var counts := []
	var first: Image
	for tile in 73:
		var rect := Rect2i(Vector2i(tile % COLS, tile / COLS) * SIDE, Vector2i(SIDE,SIDE))
		var cell := frame.get_region(rect)
		if tile == 0: first = cell
		if tile == 9: check(cell.get_data() != first.get_data(), id + " 45° 画面确实转动")
		var count := 0
		var used := cell.get_used_rect()
		for y in range(used.position.y, used.end.y):
			for x in range(used.position.x, used.end.x):
				if cell.get_pixel(x,y).a >= 0.5: count += 1
		counts.append(count)
		check(counts[0] > 0 and absf(count - counts[0]) <= counts[0] * 0.02,
			"%s %dx %d°：%d / %d" % [id, magnification, tile*5, count, counts[0]])
	samples[id + "/%dx" % magnification] = counts
	for sprite in board.get_children(): sprite.free()
