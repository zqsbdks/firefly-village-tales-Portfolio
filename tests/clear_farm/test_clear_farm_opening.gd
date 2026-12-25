extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 开局（用户 2026-11-12 定，docs/gameplay/开局与玩法解锁.md）：清透农场开局只给镰刀、锄头、镐子、斧头、水壶；
## 种子在家里床边的种子袋里，打开一次给芜菁种子 8、土豆种子 4，打开后收起来；捕虫网、钓竿、鱼饵开局没有。
const HomeLayout = preload("res://runtime/home_layout.gd")
const Config = preload("res://runtime/game_config.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	old_start_kit = false
	roomy_bag = false
	call_deferred("_run_all")


func _run_all() -> void:
	test_start_kit()
	test_seed_bag()
	test_old_kit_helper()
	await test_seed_bag_ui()
	await test_opening_video()
	await test_opening_flow()
	await test_village_camera()
	test_guide_hints()
	test_arrival_2026_11_19()
	print("Clear farm opening: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## 2026-11-13 大模型 28 天试玩的卡点：拜殿的水晶没有来源提示、钓竿和捕虫网去哪拿没人说。
func test_guide_hints() -> void:
	var Letters = load("res://runtime/game_letters.gd")
	var Loc = load("res://runtime/localization.gd")
	var got: Array = Letters.delivered(8, {"events": {"ruin_02_restored": 6}}, {}).filter(func(l): return str(l.id) == "kuze_quartz")
	check(got.size() == 1 and int(got[0].day) == 6 and int(got[0].attachments.get("quartz", 0)) == 2, "参道修好的第二天久世守一来信，附两颗水晶：%s" % [got])
	check(Letters.delivered(8, {}, {}).all(func(l): return str(l.id) != "kuze_quartz"), "参道没修好不来这封信")
	check(Loc.has("ui.ruin.where.quartz") and Loc.t("ui.ruin.where.quartz").contains("旧矿"), "拜殿木牌缺水晶时写去旧矿找")
	check(Loc.t("err.fishing_rod_required").contains("滨野渔具摊") and Loc.t("err.capture_net_required").contains("斗虫用品店"), "没竿、没网的提示写清去哪拿")


func bag(s) -> Dictionary:
	var out := {}
	for stack in s.view().inventory:
		out[str(stack.id)] = int(out.get(str(stack.id), 0)) + int(stack.quantity)
	return out


func near_bag(s) -> void:
	s._area = "home"
	s.set_player_position(Vector2(s.seed_bag_spot()) * 16.0 + Vector2(8, 8))


func test_start_kit() -> void:
	var s = new_session()
	var have := bag(s)
	var tools := ["tool_05_1", "hoe", "pickaxe", "axe", "watering_can"]
	check(tools.all(func(id): return int(have.get(id, 0)) == 1), "开局有镰刀、锄头、镐子、斧头、水壶各一把：%s" % have)
	check(int(have.get("water", 0)) > 0, "水壶是满的")
	check(have.keys().all(func(id): return id in tools or id == "water"), "开局背包里只有这五样工具和水：%s" % have)
	for id in ["net", "rod", "bait", "turnip_seed", "potato_seed"]:
		check(not have.has(id), "开局没有 %s" % id)
	check(str(Config.items().get("tool_05_1", {}).get("name", "")) == "镰刀", "镰刀在物品表里")
	check(s.view().get("seed_bag", false), "家里的种子袋还没打开")


func test_seed_bag() -> void:
	var s = new_session()
	reject(s, "seed_bag_open", {}, "在农场上开不了家里的种子袋")
	s._area = "home"
	s.set_player_position(Vector2(s.seed_bag_spot()) * 16.0 + Vector2(120, 80))
	check(s.command("seed_bag_open", {}).get("error", "") == "seed_bag_out_of_reach", "离种子袋太远开不了")
	near_bag(s)
	var opened = run(s, "seed_bag_open")
	var have := bag(s)
	check(int(have.get("turnip_seed", 0)) == 8 and int(have.get("potato_seed", 0)) == 4, "种子袋里是芜菁种子 8、土豆种子 4：%s" % have)
	check(opened.get("result", {}).get("items", []).size() == 2, "结果里列出拿到的两样种子")
	check(not s.view().get("seed_bag", true), "打开后种子袋收起来")
	check(s.command("seed_bag_open", {}).get("error", "") == "seed_bag_opened", "种子袋只能开一次")
	# 没打开的种子袋进存档，读档后还在；打开过的读档后也不会再出来。
	var fresh = new_session()
	var file = temp_root + "/opening_unopened.json"
	check(fresh.save_game(file).ok, "存一份没开种子袋的档")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(file).get("ok", false) and loaded.view().get("seed_bag", false), "读档后种子袋还在")
	var file2 = temp_root + "/opening_opened.json"
	check(s.save_game(file2).ok, "存一份开过种子袋的档")
	var loaded2 = Session.new()
	loaded2.configure_map("clear_farm")
	check(loaded2.load_game(file2).get("ok", false) and not loaded2.view().get("seed_bag", true), "开过的种子袋读档后不再出来")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(file))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.seed_bag = 2
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var bad_file = temp_root + "/opening_bad.json"
	var f = FileAccess.open(bad_file, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
	var bad = Session.new()
	bad.configure_map("clear_farm")
	check(not bad.load_game(bad_file).get("ok", false), "种子袋记录不对的存档读不进")


func test_old_kit_helper() -> void:
	old_start_kit = true
	var s = new_session()
	old_start_kit = false
	var have := bag(s)
	check(int(have.get("net", 0)) == 1 and int(have.get("rod", 0)) == 1 and not have.has("bait") and int(have.get("turnip_seed", 0)) == 8 and int(have.get("potato_seed", 0)) == 4, "测试帮手补回老开局的网、竿、种子（鱼饵 main 也不送了）：%s" % have)


func test_seed_bag_ui() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/opening_ui_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm._start_with_opening()
	for i in 40:
		if not is_instance_valid(farm.story_view) or farm.story_view.is_queued_for_deletion(): break
		farm.story_view.advance()
	await process_frame
	farm.session._area = "home"
	farm.session.set_player_position(Vector2(farm.session.seed_bag_spot()) * 16.0 + Vector2(8, 8))
	farm._apply_area()
	farm.player.position = Vector2(farm.session.seed_bag_spot()) * 16.0 + Vector2(8, 8)
	farm._sync_view(true)
	await process_frame
	check(farm._area_holder("home").get_node_or_null("种子袋") != null, "家里床边画着种子袋")
	check(farm._home_spot() == "seed_bag", "站在种子袋旁按互动键是打开种子袋")
	farm.context_action()
	await process_frame
	check(farm.session._quantity("turnip_seed") == 8 and farm.session._quantity("potato_seed") == 4, "按互动键打开种子袋拿到种子")
	check(farm._area_holder("home").get_node_or_null("种子袋") == null, "打开后家里不再画种子袋")
	check(farm._home_spot() != "seed_bag", "打开后这里不再是种子袋")
	farm.queue_free()
	await process_frame


## 开场视频（2026-11-22 接进游戏，取代插画胶片；用户定“删掉，只放新片”，旧胶片已删）：视频文件在、能读成视频流；开新游戏用的是 opening_video.gd、
## 不再引用旧胶片；创建人物页“跳过开场动画”的判断还在；开头 0.5 秒不认按键，之后按一下跳过整段（finished(true)）；
## 放完（或超时）发 finished(false)，接着演到站。
func test_opening_video() -> void:
	var Video = load("res://ui/clear_farm/opening_video.gd")
	check(FileAccess.file_exists(Video.VIDEO) and ResourceLoader.exists(Video.VIDEO), "开场视频文件在：%s" % Video.VIDEO)
	check(load(Video.VIDEO) is VideoStream, "开场视频能读成视频流（Ogg Theora）")
	var src := FileAccess.get_file_as_string("res://ui/clear_farm/farm.gd")
	var at := src.find("func _start_with_opening()")
	var body := src.substr(at, src.find("func _after_opening_film(", at) - at)
	check(at >= 0 and body.contains("opening_video.gd") and not ResourceLoader.exists("res://ui/clear_farm/opening_view.gd"), "开新游戏放开场视频，旧的插画胶片已删")
	check(body.contains("skip_opening"), "创建人物页勾了“跳过开场动画”照旧不放")
	var view = Video.new()
	root.add_child(view)
	view.setup(null)
	var got := []
	view.finished.connect(func(skipped): got.append(skipped))
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	view._input(key)
	check(got.is_empty(), "开头 0.5 秒内按键不认（免得开新档那一下顺带跳了）")
	check(view.hint_label.text.contains("跳过"), "角落写着怎么跳过")
	view._process(0.6)
	view._input(key)
	check(got == [true], "过了 0.5 秒按一下跳过整段开场")
	view._input(key)
	check(got.size() == 1, "跳过只发一次")
	view.queue_free()
	var full = Video.new()
	root.add_child(full)
	full.setup(null)
	var done := []
	full.finished.connect(func(skipped): done.append(skipped))
	full._process(float(Video.LENGTH) + 3.5)
	check(done == [false], "放完（或超时）发 finished(false)，接着演到站")
	full.queue_free()
	await process_frame


func test_opening_flow() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/opening_flow_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm._start_with_opening()
	await process_frame
	var st: Dictionary = farm.session.main_story_status()
	check(st.seen.has("opening") and not st.read.has("note.grandpa_1") and not st.read.has("photo.01"), "开场看过；爷爷的旧笔记和第一张照片还在木桌抽屉里（2026-11-16 挪到第 1 天）")
	# 第 1 天自己拉开爷爷木桌的抽屉：离得远拉不开；走到桌边拉开，拿到旧笔记和夹着的第一张照片；只能拉一次
	check(farm.state.get("drawer", false), "新档抽屉还没拉开")
	var desk: Rect2i = farm.session.drawer_spot()
	check(desk.position == Vector2i(3, 6), "爷爷的木桌在 3,6")
	check(not farm._command("home_drawer_open").get("ok", false), "床边离木桌远，拉不开抽屉")
	var near := Vector2((desk.position.x + desk.size.x * 0.5) * 16.0, (desk.position.y + desk.size.y) * 16.0 + 7.0)  # 木桌正下方（右边那格摆着爷爷的椅子）
	farm.session.set_player_position(near)
	farm.player.position = near
	check(farm._home_spot() == "drawer", "站在木桌旁，互动点是抽屉")
	farm._open_drawer()
	st = farm.session.main_story_status()
	check(st.read.has("note.grandpa_1") and st.read.has("photo.01"), "拉开抽屉拿到爷爷的旧笔记和第一张照片")
	check(not farm.state.get("drawer", false) and farm._home_spot() != "drawer", "抽屉拉开以后不再是互动点")
	check(farm.modal_kind == "dialogue", "拉开抽屉出下方对话框说那两句")
	farm._close_modal()
	check(not farm._command("home_drawer_open").get("ok", false), "抽屉只能拉一次")
	check(st.read.has("letter.grandma"), "村长亲手交的奶奶的信记进文书")
	check(farm.area == "home" and farm.session._area == "home", "第 1 天早上在家里醒来")
	check(int(farm.session.view().day) == 1, "还是第 1 天")
	var home: Array = farm.session.view().decor.home.values()
	check(home.has("decor_table") and home.has("decor_chair") and home.has("decor_lamp") and home.has("decor_bed") and home.has("decor_shelf"), "第一晚屋里有爷爷留下的木桌、木椅、落地灯，默认家具也在")
	farm.queue_free()
	await process_frame


## 无头新档通常跳过演出。显式跑一次村子段，用非默认设置逐帧检查，黑场两边也要相等。
func test_village_camera() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = temp_root + "/village_camera/"
	root.add_child(farm)
	farm.settings.set_value("view_scale", 2.0)
	farm.start_new_game()
	var expected: float = farm._user_zoom()
	var film = preload("res://ui/clear_farm/opening_village.gd").new()
	farm.add_child(film)
	farm.opening_village = film
	var speed := Engine.time_scale
	Engine.time_scale = 8.0
	film.run(farm)
	var areas := {}
	var night_in_bed := false
	var max_delta := 0.0
	var min_clearance := INF
	var deadline := Time.get_ticks_msec() + 90000
	while is_instance_valid(film) and Time.get_ticks_msec() < deadline:
		await process_frame
		max_delta = maxf(max_delta, absf(farm.camera.zoom.x - expected))
		if not is_instance_valid(film): break
		if film.shade.color.a < 0.5:
			areas[farm.area] = true
			if farm.area == "home" and farm.player.seat_pose == "lie": night_in_bed = true
		if film.journal_open and farm.book_page == "flyleaf": farm._journal_intro_close()
		elif farm.modal_kind == "dialogue" and is_instance_valid(farm.modal):
			var feet_y: float = farm.player.get_global_transform_with_canvas().origin.y
			min_clearance = minf(min_clearance, farm.modal_panel.get_global_rect().position.y - feet_y)
			farm._cancel_modal()
	Engine.time_scale = speed
	check(areas.has_all(["bus_stop", "sakurazaka", "farm", "home"]) and night_in_bed, "亮画面覆盖到站、樱坂、递信和第一晚上床")
	check(not is_instance_valid(film) and farm.focused and farm.area == "home", "次日家中交回操作")
	check(max_delta < 0.00001 and is_equal_approx(farm.camera.zoom.x, expected), "演出及交接逐帧沿用玩家倍率 %.3f，最大偏差 %.6f" % [expected, max_delta])
	check(is_finite(min_clearance) and min_clearance > 0.0, "最大倍率下，对白框顶边仍在人物脚下")
	farm.queue_free()
	await process_frame


## 2026-11-19 到站改版：站姿取并脚帧、举东西时人的大小、农场门口不盖傍晚、候车亭风车叶片分层。
func test_arrival_2026_11_19() -> void:
	var Prop = load("res://ui/clear_farm/prop.gd")
	for gender in ["male", "female"]:
		var p = Prop.new()
		p.kind = "farmer"
		p.texture = load("res://assets/characters/protagonist/walk_body.png")
		p.set_hero_gender(gender)
		p.moving = false
		for face in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
			p.facing = face
			check(p.walk_frame("walk") == 3, "%s 站着朝 %s：取走路图第 3 帧（两脚并拢），不是迈步帧" % [gender, face])
		p.free()
		# 举东西（carry）、捧在胸前（hold_low）乘 sheet_scale 以后人体和站着一样大（用户：接东西时人变小）。
		# 只量人体：头发层顶到身体层底（举过头顶的双手不算），2026-11-19 换成统一的 sheet_scale（原 carry_scale 九五折撤掉）
		var dir := "res://assets/characters/%s/" % ("protagonist_female" if gender == "female" else "protagonist")
		var anchors = JSON.parse_string(FileAccess.get_file_as_string(dir + "anchors.json"))
		var walk_h := _body_height(dir, "walk", 3)
		for sheet in ["carry", "hold_low"]:
			var ratio: float = _body_height(dir, sheet, 2 if sheet == "carry" else 0) * _row0_scale(anchors.get("sheet_scale", {}).get(sheet, 1.0)) / maxf(1.0, walk_h)
			check(ratio >= 0.88 and ratio <= 1.12, "%s %s 人体身高是站着的 %.2f 倍，要在 0.88～1.12 之间" % [gender, sheet, ratio])
	# 农场门口：不再盖傍晚色调（_farm_gate 里不能调 _dusk）
	var src := FileAccess.get_file_as_string("res://ui/clear_farm/opening_village.gd")
	var gate_at := src.find("func _farm_gate()")
	var gate_end := src.find("
func ", gate_at + 10)
	check(gate_at >= 0 and src.substr(gate_at, gate_end - gate_at).find("_dusk()") < 0, "农场门口不盖傍晚色调")
	# 开场和普通地图共用这张整房图。左叶、轴心和杆原位都应是平缓的暖色墙面。
	for season in ["spring", "summer", "autumn", "winter"]:
		var wall: Image = load("res://assets/map_world/%s/house_候车亭.png" % season).get_image()
		for point in [Vector2i(290,166), Vector2i(305,166), Vector2i(305,198)]:
			var c := wall.get_pixelv(point)
			var low := c.g
			var high := c.g
			for y in range(-1, 2):
				for x in range(-3, 4):
					var green := wall.get_pixelv(point + Vector2i(x,y)).g
					low = minf(low, green)
					high = maxf(high, green)
			check(c.r > c.b and high - low < 0.12, "%s 候车亭 %s 木板内没有叶片、轮毂或竖杆的描边" % [season, point])


## sheet_scale 四行的表是 4 个数（2026-11-22 按朝向），这里量朝下那一行
func _row0_scale(v) -> float:
	return float(v[0]) if v is Array and not v.is_empty() else float(v)


## 一格里人物（不透明像素）的身高。
## 人体身高：头发层最上面到身体层最下面（第 col 格，朝下那一行）
func _body_height(dir: String, sheet: String, col: int) -> float:
	var top := _edge(dir + sheet + "_hair.png", col, true)
	var bottom := _edge(dir + sheet + "_body.png", col, false)
	return float(bottom - top)


func _edge(path: String, col: int, want_top: bool) -> int:
	var img: Image = load(path).get_image()
	if img.is_compressed(): img.decompress()
	var top := 128
	var bottom := 0
	for y in 128:
		for x in range(col * 96, col * 96 + 96):
			if img.get_pixel(x, y).a > 0.4:
				top = mini(top, y)
				bottom = maxi(bottom, y)
	return top if want_top else bottom

