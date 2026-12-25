extends SceneTree
## 真实日程、正式场景与贴图的坐卧验收；仅关闭 HUD、固定镜头，不替换人物或家具。
## Godot --path . --resolution 1600x1000 --script res://tools/qa/seats/capture_seat_fix.gd
var farm
var out := "res://reports/seat_fix_20261117/"
var evidence := []


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): out = args[0].trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	farm = load(args[1]).new() if args.size() > 1 else load("res://clear_farm.tscn").instantiate()
	farm.save_root = "res://.test_runs/seat_fix/capture_save/"
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1600, 1000)
	farm.session.advance_time(140.0, false)  # 第一日 8:20
	await shot("01_花井悠_坐椅", "room_school", ["npc.hanai_yu"])
	await shot("02_松原叶太_坐椅", "room_school", ["npc.matsubara_yota"])
	await shot("03_柏木铃_坐椅", "room_school", ["npc.kashiwagi_suzu"])
	farm.session.advance_time(float(25 * 60 - int(farm.session.view().minute)), false)
	await shot("04_朝仓千夏_躺床", "room_asakura_2f", ["npc.asakura_chinatsu"])
	await shot("05_松原恒介与纪子_同睡", "room_grocery_2f", ["npc.matsubara_kosuke", "npc.matsubara_noriko"])
	var file := FileAccess.open(out + "截图场景.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(evidence, "\t"))
	quit()


func shot(title: String, area: String, people: Array) -> void:
	farm.session._area = area
	farm._apply_area()
	farm._sync_view()
	farm._update_npcs()
	for i in 100:
		for n in farm.npc_nodes.values(): n._process(0.02)
		farm._tick_chairs(0.02)
	for tween in get_processed_tweens(): tween.kill()
	for n in farm.npc_nodes.values(): n.set_process(false)
	farm.canvas.hide()
	farm.grid_overlay.hide()
	farm.grid_target.hide()
	var lead = farm.npc_nodes[people[0]]
	var seat: Dictionary = farm.session._seat_by_id(lead.seat_id)
	assert(not seat.is_empty(), "截图对象必须使用真实日程座位")
	farm.camera.zoom = Vector2(4, 4)
	farm.camera.position = seat.foot - Vector2(0, 18)
	farm.camera.position_smoothing_enabled = false
	farm.camera.force_update_scroll()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var path := out + title + ".png"
	assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path)) == OK)
	var row := {"截图": path, "地图": area, "分钟": farm.session.view().minute, "座位": seat.id, "家具底边": [seat.foot.x, seat.foot.y], "人物": []}
	for who in people:
		var n = farm.npc_nodes[who]
		var part: Array = n.layer_part()
		row["人物"].append({"编号": who, "座位": n.seat_id, "人物层": part[0].resource_path if not part.is_empty() else ""})
	evidence.append(row)
	print("截图保存：", path)
