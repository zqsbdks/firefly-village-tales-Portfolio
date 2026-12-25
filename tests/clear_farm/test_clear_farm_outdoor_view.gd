extends SceneTree
const MapObject = preload("res://tools/art/map_format/map_object.gd")
const StartKit = preload("res://tests/support/start_kit.gd")  # 2026-11-12 起开局只有五样工具，补回老开局的网、竿、种子
## 野外玩法的画面（2026-11-11 野外检查后补）：图块地图上砍倒的野树换成树桩、砍光不画、芽小苗小树画阶段图（2026-11-15），能走的格跟着变。
const World = preload("res://runtime/clear_world.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const CursorHint = preload("res://ui/clear_farm/cursor_hint.gd")

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	call_deferred("_run_all")


func _run_all() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/outdoor_view_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	check(farm.start_new_game().get("ok", false), "开新档")
	StartKit.give_old(farm.session); farm._sync_view(true)
	farm._close_modal()
	test_outdoor_scale()
	test_remaining_scale()
	test_wild_sprites()
	test_wild_shadows()
	test_farm_saplings()
	test_shallow_spot()
	test_mine_clock()
	test_mine_bag()
	test_fishing_gear()
	test_cast_facing()
	test_fishing_screen()
	test_bridge_ripples()
	test_sparrows()
	test_onsen_cast()
	test_petals_from_canopy()
	test_cast_reach()
	test_moving_parts_and_market()
	test_cicada_neighbor_walk()
	print("Clear farm outdoor view: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## 抛竿只往正前方（用户 2026-11-12，照星露谷）：背对水抛不出去、只甩一下空竿；面向水能抛，浮漂落在正前方那条线上。
func test_cast_facing() -> void:
	var TileMaps = load("res://runtime/tile_maps.gd")
	farm._close_modal()
	farm.session._area = "farm"
	farm.session.set_player_position(Vector2(400, 400))
	farm._arrive({"ok": true})
	var f: Dictionary = TileMaps.facts("farm")
	var spot := Vector2.INF
	var to := Vector2.ZERO
	for y in f.size.y:
		if spot != Vector2.INF: break
		for x in f.size.x:
			if spot != Vector2.INF: break
			if f.blocked[y * f.size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			farm.player.position = pos
			for d in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				if farm._cast_spot(d) != Vector2.INF and farm._cast_spot(-d) == Vector2.INF and World.fishing_site_near("farm", pos, d) != "":
					spot = pos
					to = d
					break
	check(spot != Vector2.INF, "农场里找得到一处只有一面有水的岸边")
	if spot == Vector2.INF: return
	farm.player.position = spot
	farm.session.set_player_position(spot)
	farm.player.facing = -to
	var miss: Dictionary = farm.cast_rod()
	check(not miss.get("ok", false) and str(miss.get("error", "")) == "no_water_ahead" and farm.fishing_id.is_empty() and farm.session.fishing_session == null, "背对水：抛不出去、不进钓鱼")
	check(farm.player.fish_pose == "cast" and farm.player.facing == -to, "背对水：原地甩一下空竿，不转身")
	farm.player.set_fish_pose("")
	farm.player.facing = to
	var hit: Dictionary = farm.cast_rod()
	check(hit.get("ok", false) and is_instance_valid(farm.bobber), "面向水：抛得出去 %s" % str(hit.get("error", "")))
	if is_instance_valid(farm.bobber):
		var off: Vector2 = farm.bobber.target - spot
		# 2026-11-15 起最远 3 格（World.CAST_TILES），落在那一格正中那条线上：离人最多 3 格再加半格
		check(off.normalized().dot(to) > 0.999 and off.length() <= World.CAST_TILES * 16.0 + 8.0, "浮漂落在正前方那条线上（%s）" % str(off))
	farm._abandon_fishing()


## 全屏钓鱼小游戏（用户 2026-11-12 定）：拉竿后是整屏的水面、右上角齿轮和门、开局没钓到过的鱼画鱼影；收竿后镜头还原。
func test_fishing_screen() -> void:
	farm._close_modal()
	check(farm.start_fishing().get("ok", false), "全屏画面：抛竿")
	var s = farm.session
	var steps := 0
	while s.fishing_session != null and str(s.fishing_session.snapshot().state) != "BITE" and steps < 800:
		s.fishing_session.advance(0.05)
		steps += 1
	farm._pull_hook()
	var screen = farm.fishing_canvas
	check(is_instance_valid(screen) and str(screen.get_script().resource_path).ends_with("fishing_screen.gd") and screen.size == farm.get_viewport_rect().size, "拉竿后是全屏钓鱼画面")
	check(is_instance_valid(screen) and screen.find_child("GameCorner", true, false) != null and screen.find_child("game_quit", true, false) != null, "右上角有齿轮和门")
	check(is_instance_valid(screen) and not screen.known and str(screen.species) != "", "开局没钓到过：画鱼影（%s）" % str(screen.species if is_instance_valid(screen) else ""))
	check(is_instance_valid(screen) and screen.season == str(farm.state.get("season", "")) and screen.calm == bool(farm.settings.get_value("reduce_motion")), "全屏画面拿到季节和“减少动态效果”")
	check(is_instance_valid(screen) and screen.feel != null and screen.feel == farm.fishing_feel and not farm.fishing_feel.frozen(), "拉竿后有手感反馈；无界面运行不停帧")
	if s.fishing_session != null:
		var before := float(s.fishing_session.snapshot().get("depth", 0.0))
		farm._advance_fishing(0.1)
		check(s.fishing_session == null or float(s.fishing_session.snapshot().get("depth", 0.0)) != before, "无界面运行提竿后引擎照常推进")
	farm._abandon_fishing()
	check(farm.fishing_canvas == null and farm.fishing_feel == null and is_equal_approx(farm.camera.zoom.x, farm.view_zoom), "收竿后全屏画面关掉、手感反馈放手、镜头还原")
	test_fishing_water()
	test_fishing_feel()
	test_rod_side()
	test_rod_counter_strip()
	test_fishing_splash()
	test_fishing_catch_show()
	test_fishing_v1_visuals()
	test_fishing_v1_new_art()
	test_fishing_feedback_1115()


## 设置开关的替身（全屏画面经 feel.settings 现读“减少动态效果”“减少闪烁”）。
class OptStub:
	var v := {}
	func get_value(k: String) -> Variant: return v.get(k, false)


## 钓鱼玩法深化第一版（2026-11-15）：招牌动作的身姿和水花、破绽一闪、水草、天气时间、钓起庆祝和破纪录。快照照引擎 bite 5 的样子手搭。
func _v1_screen(scene := "pond", opts := {}):
	var c = load("res://ui/clear_farm/fishing_screen.gd").new()
	c.kind = "fish"
	c.fishing_scene = scene
	c.size = Vector2(1280, 720)
	var st := OptStub.new()
	st.v = opts
	c.feel = load("res://ui/clear_farm/fishing_feel.gd").new(null, st)
	root.add_child(c)
	return c


func _v1_state(phase: String, sg_over := {}, extra := {}) -> Dictionary:
	var sg := {"kind": "leap", "active": true, "omen": false, "action": "", "opening": false, "weeds": [true, false], "weed_edge": 0.78, "snag": 0,
		"snag_free": 0.0, "snag_wear": 0.0, "snags": 0, "left": 0.5, "event": {}}
	sg.merge(sg_over, true)
	var s := {"state": "FIGHT", "tension": 0.4, "depth": 0.5, "x": 0.0, "swim_direction": 1, "phase": phase, "result": {}, "signature": sg,
		"precision": {"window_used": false, "window_open": phase == "opening", "window_id": 2}}
	s.merge(extra, true)
	return s


func _v1_run(c, seconds: float) -> void:
	for i in int(seconds / 0.02): c._process(0.02)


func test_fishing_v1_visuals() -> void:
	var fid := str(load("res://runtime/game_fishing.gd").ecology().ordered_ids[0])
	var c = _v1_screen()
	c.setup_fish(fid, true, "rush", "bamboo", "")
	c.state = _v1_state("steady")
	_v1_run(c, 0.1)
	check(c._weeds_ready and c._weeds.sides == [true, false] and c._weeds.has_any(), "水草照引擎说的放在左边")
	check(c.get_child(0).name == "TintCopy" and c.get_child(1).name == "Tint" and c.get_child(2).name == "Glow" and c.get_child(3).name == "Hud", "天色、发光、界面三层排在最前（压在角上按钮下面）")
	var m: ShaderMaterial = c._fish_layer.material
	check(bool(m.get_shader_parameter("bend_on")) and float(m.get_shader_parameter("pad")) > 1.5, "认得的鱼交给着色器弯身子")
	# 跃出：预兆水面鼓包（小水面圈），跃出时鱼离开水面、不叠水色、整条拉直，落水冒水花、有破绽一闪
	c.state = _v1_state("warning", {"omen": true})
	_v1_run(c, 0.1)
	check(c._fx_live.any(func(f): return str(f.name) == "s_ring") and c._cue_icon == "cue_leap" and c._ui_pic("cue_leap") != null, "跃出预兆：水面鼓包、弹跃出的提示图标")
	var y0: float = c.fishing_fish_position().y
	c.state = _v1_state("leap", {"action": "leap", "left": 0.5})
	_v1_run(c, 0.24)
	check(float(c._bp.lift) > 30.0 and c.fishing_fish_position().y < y0 - 25.0, "跃出水：鱼离开水面 %.0f 像素" % float(c._bp.lift))
	check(float(m.get_shader_parameter("wet")) < 0.3 and float(c._bp.wave) < 0.2, "出了水不叠水色、整条拉直")
	check(c._fx_live.any(func(f): return str(f.name) == "s_breach"), "跃出那一下冒水花")
	c.state = _v1_state("opening", {"opening": true, "left": 0.6})
	_v1_run(c, 0.04)
	check(c._sig_phase == "opening" and float(m.get_shader_parameter("flash")) > 0.5, "破绽那一下鱼身一闪")
	check(c._fx_live.any(func(f): return str(f.name) == "s_bite") and c._fx_live.any(func(f): return str(f.name) == "s_open_ring" and f.tint == Color.WHITE), "落水溅水花、一圈画好的金色水面圈（不染色）")
	_v1_run(c, 0.4)
	check(float(c._bp.lift) < 1.0 and float(m.get_shader_parameter("flash")) > 0.1, "落回水里，破绽时轻轻一跳一跳地亮")
	# 装死：翻过来肚皮朝上、变白变淡；打转：身子卷、整条转
	c.state = _v1_state("feint", {"kind": "feint", "action": "feint"})
	_v1_run(c, 0.6)
	check(float(c._bp.belly) < -0.8 and float(c._bp.pale) > 0.4 and float(m.get_shader_parameter("belly")) < 0.0, "装死：翻白变淡")
	c.state = _v1_state("spin", {"kind": "spin", "action": "spin"}, {"swim_direction": 0})
	_v1_run(c, 0.4)
	check(float(c._bp.spin) > 2.0, "打转：整条转圈")
	# 缠进水草：线贴着水草边，水草使劲抖
	c.state = _v1_state("steady", {"kind": "burrow", "snag": -1, "event": {"id": 9, "kind": "snag"}}, {"x": -0.82, "swim_direction": -1})
	_v1_run(c, 0.3)
	var contact: Vector2 = c._snag_contact(-1, c.fishing_fish_position())
	check(contact.x > c.fishing_fish_position().x and contact.x < 260.0 and c._weeds._snag_shake > 0.5, "缠住：线从水草边上拐到鱼嘴，水草抖")
	c.free()
	# 天气和时间
	var cases := [["rain", 600, "spring", "pond"], ["sun", 1060, "summer", "lake"], ["sun", 1290, "summer", "stream"], ["snow", 1290, "winter", "lake"], ["rain", 1290, "summer", "cave"]]
	var got := {}
	for cs in cases:
		var w = _v1_screen(str(cs[3]))
		w.season = str(cs[2])
		w.set_scene_light(str(cs[0]), int(cs[1]), cs[3] == "cave")
		w.state = _v1_state("steady")
		_v1_run(w, 0.6)
		got[str(cs)] = {"rain": w._scenery.raining(), "rings": w._scenery._rings.size(), "light": w._light, "flies": w._scenery._flies.size(), "glints": w._scenery._glints.size(), "tint": w._tint_layer.visible, "flakes": w._scenery._flakes.size()}
		w.free()
	var r: Dictionary = got[str(cases[0])]
	check(r.rain and r.rings > 3 and r.tint, "雨天：水面落雨点、一圈圈小涟漪，天色暗一点")
	var ev: Dictionary = got[str(cases[1])]
	check(ev.light.r > ev.light.b + 0.15 and ev.glints > 10 and ev.flies == 0, "傍晚：偏金、水面一道反光")
	var nt: Dictionary = got[str(cases[2])]
	check(nt.light.b > nt.light.r + 0.15 and nt.flies >= 1 and nt.flies <= 4, "夏夜：偏蓝暗、萤火虫飞（2026-11-15 起少而精，同屏 1～4 只）")
	var wn: Dictionary = got[str(cases[3])]
	check(wn.flies == 0 and wn.flakes > 0, "冬夜下雪：没有萤火虫、雪片飘")
	var cv: Dictionary = got[str(cases[4])]
	check(not cv.rain and cv.light == Color.WHITE and not cv.tint, "地下河（有岩顶）：不下雨、不跟时间变")
	# “减少闪烁”：破绽只留淡淡一层、萤火虫不闪；“减少动态效果”：庆祝不拉镜头
	var soft = _v1_screen("pond", {"reduce_flash": true})
	soft.setup_fish(fid, true, "rush", "bamboo", "")
	soft.state = _v1_state("opening", {"opening": true})
	_v1_run(soft, 0.1)
	check(soft._scenery.soft_flash and float(soft._bp.flash) <= 0.35 + 0.001, "减少闪烁：破绽不闪")
	soft.free()
	# 钓起：破纪录（鱼谱里原来 40 厘米、这条 50）、四星大鱼庆祝；第一次钓到庆祝；杂物不庆祝
	for case in [["record", true, 4, 50, 40, "rush"], ["first", false, 1, 20, 0, "rush"], ["junk", false, 1, 0, 0, ""], ["calm", true, 4, 50, 40, "rush"]]:
		var k = _v1_screen("pond", {"reduce_motion": case[0] == "calm"})
		k.setup_fish(fid, bool(case[1]), str(case[5]), "bamboo", "")
		k.set_catch_info(int(case[2]), int(case[3]), int(case[4]))
		k.state = _v1_state("steady", {}, {"depth": 0.05})
		_v1_run(k, 0.04)
		k.state = {"state": "TERMINAL", "tension": 0.4, "depth": 0.0, "x": 0.0, "swim_direction": 1, "phase": "steady", "result": {"caught": true, "reason": "caught", "perfect": false}}
		k.start_catch_show()
		var zoom_max := 1.0
		var sparks := 0
		var t := 0.0
		while not k.catch_show_done() and t < 4.0:
			k._process(0.02)
			t += 0.02
			zoom_max = maxf(zoom_max, k.scale.x)
			sparks = maxi(sparks, k._sparks.size())
		match str(case[0]):
			"record": check(k._record and k._celebrate and is_equal_approx(k.catch_show_extra(), k.RECORD_HOLD) and zoom_max > 1.2 and sparks > 20 and k._hold_age >= 0.45, "破纪录：镜头拉近、量尺、盖章、金星（多演 %.1f 秒）" % k.catch_show_extra())
			"first": check(k._celebrate and not k._record and is_equal_approx(k.catch_show_extra(), k.CELEBRATE_HOLD) and zoom_max > 1.2 and sparks > 10, "第一次钓到：拉近、庆祝")
			"junk": check(not k._celebrate and not k._record and k.catch_show_extra() == 0.0 and zoom_max == 1.0, "杂物不庆祝")
			"calm": check(k._record and zoom_max == 1.0, "减少动态效果：庆祝不拉镜头")
		k.free()


## 钓鱼第一版新图接进全屏画面（2026-11-15，art_work/fishing_v1_art_20261115/README.md）：预兆、两键、量尺金章读得到；
## 各处水草用对的那一套、鱼贴着叶子时叶子让开；长跑一直拖一条尾迹；雨雪萤火虫、光芒金星都有自己的图。
## 2026-11-15 用户看完整版录像的反馈（方案第十一节）：萤火虫少而精；缠水草的代价看得见（碎屑、毛刺、吱吱、快断发红抖、张力条闪、断线那一段）；猛拽越狠反应越大。
func test_fishing_feedback_1115() -> void:
	var fid := str(load("res://runtime/game_fishing.gd").ecology().ordered_ids[0])
	# 萤火虫：夏夜同屏不超过表里的 4 只，从边上飘进来（刚出来在画面外），飘完就走；开场先有 1 只
	var w = _v1_screen("stream")
	w.season = "summer"
	w.set_scene_light("sun", 1290, false)
	w.state = _v1_state("steady")
	_v1_run(w, 0.1)
	var Sc = load("res://ui/clear_farm/fishing_scenery.gd")
	check(int(w._scenery.fly_max) == int(Sc.fly_config().max.summer) and int(w._scenery.fly_max) <= 4 and w._scenery._flies.size() == 1, "夏夜萤火虫最多 %d 只，开场 1 只" % int(w._scenery.fly_max))
	var most := 0
	var from_edge := true
	var seen_ids := {}
	var near := 0
	for i in 1500:  # 30 秒
		w._process(0.02)
		most = maxi(most, w._scenery._flies.size())
		for f in w._scenery._flies:
			var key := str(f.a)
			if not seen_ids.has(key):
				seen_ids[key] = true
				var a: Vector2 = f.a
				if a.x > 0.0 and a.x < 1280.0 and a.y > 0.0: from_edge = false
				if bool(f.near): near += 1
	check(most <= int(w._scenery.fly_max) and most >= 2 and seen_ids.size() >= 4, "30 秒里萤火虫一只只飘进飘出，同屏最多 %d 只、来过 %d 只" % [most, seen_ids.size()])
	check(from_edge, "萤火虫都从画面边外飘进来")
	w.free()
	# 缠水草：磨的那一点冒叶子碎屑；磨到六成多线发红、张力条闪；fishing_feel 越磨吱得越密
	var c = _v1_screen("pond")
	c.setup_fish(fid, true, "rush", "bamboo", "")
	c.state = _v1_state("steady", {"snag": -1, "snag_wear": 0.2, "event": {"id": 1, "kind": "snag"}}, {"x": -0.8})
	_v1_run(c, 1.0)
	check(c._fray_bits.size() > 0, "缠住：磨线那一点冒水草碎屑（叶子图切的小块）")
	var bits_low: int = c._fray_bits.size()
	check(c.gauge_hot() == 0.0 and c._hot_tint(0.2) == Color.WHITE, "刚缠住线不红、张力条不闪")
	c.state = _v1_state("steady", {"snag": -1, "snag_wear": 0.95, "event": {"id": 1, "kind": "snag"}}, {"x": -0.8})
	_v1_run(c, 1.0)
	check(c._fray_bits.size() > bits_low and c.gauge_hot() > 0.8 and c._hot_tint(0.95).g < 0.8, "快磨断：碎屑更密、线发红、张力条闪")
	var feel = load("res://ui/clear_farm/fishing_feel.gd").new()
	var snap := _v1_state("steady", {"snag": -1, "snag_wear": 0.1})
	for i in 100: feel.fight(0.02, snap, true, false)
	var slow: int = feel.fray_count
	var feel2 = load("res://ui/clear_farm/fishing_feel.gd").new()
	var snap2 := _v1_state("steady", {"snag": -1, "snag_wear": 0.95})
	for i in 100: feel2.fight(0.02, snap2, true, false)
	check(slow >= 2 and feel2.fray_count > slow * 2 and feel2.fray_level > 0.9, "磨线吱吱：越磨越密（2 秒里 %d 声 → %d 声）" % [slow, feel2.fray_count])
	# 断线那一段：线弹回、鱼拖着断线往外游走淡掉，演完 catch_show_done
	c.state = _v1_state("steady", {"snag": -1, "snag_wear": 1.0}, {"x": -0.8, "swim_direction": -1})
	c.state.state = "TERMINAL"
	c.state.result = {"reason": "line_broken", "caught": false}
	check(c.start_break_show() and not c.catch_show_done() and c._fish_showing(), "断线：开始演断线那一段，鱼还看得见")
	var x0: float = c.fishing_fish_position().x
	_v1_run(c, 0.8)
	check(c._ui_pic("hint_line_broken") != null, "断线专用提示图 hint_line_broken 可读取")
	check(c.fishing_fish_position().x < x0 - 40.0 and c._break_age > c.BREAK_HINT_AT, "断线：鱼拖着断线往外游走，断线图标弹出来")
	_v1_run(c, 1.0)
	check(c.catch_show_done() and not c._fish_showing(), "断线那一段演完")
	c.free()
	# 猛拽：拽得越狠，竿、屏幕、张力条反应越大
	var fa = load("res://ui/clear_farm/fishing_feel.gd").new()
	var fb = load("res://ui/clear_farm/fishing_feel.gd").new()
	var base := _v1_state("steady")
	base.tug = {"event": {"id": 0}}
	fa.fight(0.02, base, true, false)
	fb.fight(0.02, base, true, false)
	var s1: Dictionary = base.duplicate(true)
	s1.tug = {"event": {"id": 1, "kind": "surge", "size": 0.12}}
	var s2: Dictionary = base.duplicate(true)
	s2.tug = {"event": {"id": 1, "kind": "surge", "size": 0.9}}
	fa.fight(0.02, s1, true, false)
	fb.fight(0.02, s2, true, false)
	check(fb.impact > fa.impact + 0.3 and fb.jolt > fa.jolt + 0.3 and fb.rod_kick > fa.rod_kick + 2.0, "猛拽：难鱼拽得狠，屏幕晃、张力条一顿、竿压得都更大")
	var s3: Dictionary = base.duplicate(true)
	s3.tug = {"event": {"id": 2, "kind": "leap", "size": 0.9}}
	var before: float = fb.rod_kick
	fb.fight(0.02, s3, true, false)
	check(fb.rod_kick > before + 2.0, "跃出那一下的猛拽也接上了")


func test_fishing_v1_new_art() -> void:
	var fid := str(load("res://runtime/game_fishing.gd").ecology().ordered_ids[0])
	var c = _v1_screen()
	c.setup_fish(fid, true, "rush", "bamboo", "")
	for kind in c.SIG_CUES:
		check(c._ui_pic(c.SIG_CUES[kind]) != null, "预兆图标 %s 读得到" % kind)
	for pic in ["hint_mouse_both", "stamp_record", "record_ruler"]:
		check(c._ui_pic(pic) != null, "%s 读得到" % pic)
	var FishFx = load("res://ui/components/fishing_fx.gd")
	for fx in ["s_rain_ring", "s_rain", "s_snow", "s_firefly", "s_firefly_glow", "s_open_ring", "s_catch_rays", "s_catch_star", "s_run_trail"]:
		check(FishFx.own(fx), "特效 %s 有自己的图" % fx)
	# 装死醒来那一下也弹预兆图标
	c.state = _v1_state("warning", {"kind": "feint", "omen": true})
	_v1_run(c, 0.06)
	check(c._cue_icon == "cue_feint", "装死醒来：弹装死的预兆图标")
	# 长跑：一直拖一条尾迹，不再隔一会儿撒拖浪
	c.state = _v1_state("run", {"kind": "run", "action": "run"})
	_v1_run(c, 0.5)
	check(c._run_trail > 0.9 and not c._fx_live.any(func(f): return str(f.name) == "s_dash"), "长跑：尾迹淡入、不撒 s_dash")
	c.state = _v1_state("steady")
	_v1_run(c, 0.6)
	check(c._run_trail < 0.1, "跑完尾迹淡出")
	check(c._weeds.set_name == "pond" and c._weeds._clumps.size() == 3 and c._weeds._clumps.all(func(k): return k.has("leaves") and k.leaves.size() >= 4), "池塘：左边三丛画好的叶子")
	# 鱼贴着最长那片叶子：叶子往旁边让
	var W = load("res://ui/clear_farm/fishing_weeds.gd")
	var weeds = W.new()
	weeds.setup([true, false], Vector2(1280, 720), 7, "pond")
	var leaf: Dictionary = weeds._clumps[0].leaves[0]
	var r0: Vector2 = W._root(-1, float(weeds._clumps[0].y), Vector2(1280, 720)) + Vector2(0.0, float(leaf.dy))
	var tip_dir := Vector2(0.0, -1.0).rotated(W._base_angle(-1, float(leaf.fan)))
	var fish := r0 + tip_dir * 160.0 + tip_dir.rotated(PI * 0.5) * 12.0
	for i in 30: weeds.step(0.02, 0, 0, 0.0, false, fish)
	check(absf(float(leaf.push)) > 0.2 and signf(float(leaf.push)) == -signf(tip_dir.cross(fish - r0)), "鱼贴着叶子，叶子往另一边让开（%.2f 弧度）" % float(leaf.push))
	for i in 60: weeds.step(0.02, 0, 0, 0.0, false)
	check(absf(float(leaf.push)) < 0.01, "鱼走了，叶子回来")
	for sc in [["river", "river"], ["stream", "stream"], ["lake", "lake"], ["sea", "sea"], ["cave", "cave"], ["onsen", "onsen"]]:  # 2026-11-15 温泉、地下河有了自己的一套
		var w2 = W.new()
		w2.setup([true, true], Vector2(1280, 720), 3, str(sc[0]))
		check(w2.set_name == str(sc[1]) and w2._clumps.size() == 6, "%s 的水草用 %s 那一套" % sc)
	c.free()


## 拉扯的反馈（2026-11-14，钓鱼手感方案 3.3，ui/clear_farm/fishing_feel.gd）：停帧、屏幕晃、四边泛红、竿被拽一下；
## 设置“震屏”关掉、“减少动态效果”打开时不晃，“减少闪烁”时边框不闪；无界面运行不停帧。竿的弯度帧照 ui.json 读，没有就取最近的旧帧。
func test_fishing_feel() -> void:
	var Feel = load("res://ui/clear_farm/fishing_feel.gd")
	var GameSettings = load("res://ui/clear_farm/game_settings.gd")
	var gs = GameSettings.new()
	var f = Feel.new(null, gs)
	check(not f.live, "无界面运行：没有画面")
	f.hookset()
	check(not f.frozen(), "无界面运行提竿不停帧")
	f.live = true
	f.hookset()
	check(f.frozen(), "有画面时提竿停一下")
	f.tick(0.1)
	check(not f.frozen(), "停 0.06 秒就走")
	f.impact = 0.6
	f.tick(0.02)
	check(f.shake_offset().length() > 0.5, "冲击量大时画面晃")
	gs.set_value("screen_shake", false)
	check(f.shake_offset() == Vector2.ZERO, "震屏关掉不晃")
	gs.set_value("screen_shake", true)
	gs.set_value("reduce_motion", true)
	check(f.shake_offset() == Vector2.ZERO, "减少动态效果不晃不推")
	gs.set_value("reduce_motion", false)
	f.tick(2.0)
	check(f.impact == 0.0 and f.push == 0.0, "冲击量、往前冲按时间衰减完")
	# 张力过八成五四边泛红，浓淡随张力；减少闪烁时不跳
	var snap := {"state": "FIGHT", "depth": 0.5, "x": 0.0, "tension": 0.95, "phase": "steady", "swim_direction": 1, "tug": {"overload": 0.0, "event": {}}}
	f.fight(0.02, snap, true, false)
	f.tick(1.0)
	check(absf(f.danger - (0.95 - 0.85) / 0.15) < 0.02 and f.danger_alpha() > 0.0, "张力 0.95：四边泛红（%.2f）" % f.danger)
	gs.set_value("reduce_flash", true)
	var steady: float = f.danger_alpha()
	f.tick(0.13)
	check(is_equal_approx(f.danger_alpha(), steady) and steady < f.DANGER_MAX, "减少闪烁：边框只变浓淡、不跳（%.2f）" % steady)
	gs.set_value("reduce_flash", false)
	# 2026-11-14 第三轮：红边变薄变淡——顶在满格最浓，一下一下地闪，闪的那一下也看得清底下的水
	snap.tug = {"overload": 0.2, "event": {}}
	f.fight(0.02, snap, true, false)
	f.tick(1.0)
	var lo := 1.0
	var hi := 0.0
	for i in 40:
		f.tick(0.011)
		lo = minf(lo, f.danger_alpha())
		hi = maxf(hi, f.danger_alpha())
	check(f.overloaded and hi <= f.DANGER_FLASH + 0.001 and hi - lo > 0.1 and lo >= f.DANGER_MIN, "顶在满格：红边一下一下地闪（%.2f～%.2f），最浓不超过 %.2f" % [lo, hi, f.DANGER_FLASH])
	snap.tug = {"overload": 0.0, "event": {}}
	snap.tension = 0.5
	f.fight(0.02, snap, true, false)
	f.tick(1.0)
	check(f.danger == 0.0, "张力降下来边框退掉")
	# 鱼拽一下：竿一顿（冲量取一次清零）；冲刺猛拽：最弯那帧多留一会儿、屏幕晃
	snap.tug = {"overload": 0.0, "event": {"id": 1, "kind": "jerk", "size": 0.04}}
	f.fight(0.02, snap, true, false)
	var kick: float = f.take_rod_kick()
	check(kick > 0.5 and f.take_rod_kick() == 0.0, "鱼拽一下竿一顿（冲量 %.2f）" % kick)
	snap.tug = {"overload": 0.0, "event": {"id": 2, "kind": "surge", "size": 0.12}}
	f.fight(0.02, snap, true, false)
	check(f.take_rod_kick() >= 2.5 and f.rod_hold > 0.0 and f.impact > 0.2, "冲刺猛拽：竿压下去、屏幕晃")
	# 断线：停 0.08 秒、晃
	snap.state = "TERMINAL"
	snap.result = {"reason": "line_broken"}
	f.fight(0.02, snap, false, false)
	check(f.frozen() and f.impact >= 0.6, "断线停一下、晃一下")
	f.stop()
	# 竿的弯度帧：ui.json 有 8 帧那条就按张力每 0.12 换一帧；没有就取最近的旧帧
	var Screen = load("res://ui/clear_farm/fishing_screen.gd")
	var c = Screen.new()
	c.size = Vector2(1280, 720)
	c.rod_kind = "bamboo"
	root.add_child(c)
	c._bite_age = 9.0
	var strip: Dictionary = c._rod_strip()
	check(not strip.is_empty() and int(strip.meta.frames) == 8, "竹竿的 8 帧弯度图读到了（帧数照 ui.json）")
	var frames := []
	for t in [0.0, 0.3, 0.5, 0.95]:
		c.state = {"state": "FIGHT", "tension": t, "result": {}}
		frames.append(c._rod_strip_frame(8) if not strip.is_empty() else -1)
	check(frames == [0, 2, 4, 7], "张力 0、0.3、0.5、0.95 画第 %s 帧" % str(frames))
	var full: Dictionary = c._ui_meta
	c._ui_meta = full.duplicate()
	c._ui_meta.erase("rod_bamboo_bend")
	var old := []
	for t in [0.0, 0.3, 0.5, 0.75]:
		c.state = {"state": "FIGHT", "tension": t, "result": {}}
		old.append(c._rod_frame().trim_prefix("rod_bamboo_"))
	check(c._rod_strip().is_empty() and old == ["straight", "slight", "mid", "big"], "没有 8 帧时取最近的旧帧：%s" % str(old))
	c._ui_meta = full
	check(c._ui_pic("fm_danger_edge") != null, "危险边框图读到了")
	c.free()


## 竿往哪边摆（2026-11-15 用户看第四轮录像：鱼往右冲，竿应该往左、反方向拉）：按左时竿梢在竿根左边、按右时在右边，
## 没按方向键时竿梢指向鱼那边；换边一帧帧摆过去（过竖直那一下弯度收直），不一下跳过去；往左拉时鱼往右拽一下，竿梢被往鱼那边拽；弯度帧照旧跟张力。
func test_rod_side() -> void:
	var Screen = load("res://ui/clear_farm/fishing_screen.gd")
	var Feel = load("res://ui/clear_farm/fishing_feel.gd")
	var c = Screen.new()
	c.kind = "fish"
	c.fishing_scene = "pond"
	c.size = Vector2(1280, 720)
	c.rod_kind = "bamboo"
	c.feel = Feel.new(null, null)
	root.add_child(c)
	c._bite_age = 9.0
	c._seen_state = "FIGHT"  # 已经拉了一阵（不演上钩那一下的最弯帧）
	var snap := {"state": "FIGHT", "tension": 0.6, "depth": 0.5, "x": 0.6, "swim_direction": 1, "phase": "steady", "result": {}, "tug": {"overload": 0.0, "event": {}}}
	c.state = snap
	c.input_known = true
	for i in 30: c._process(1.0 / 60.0)
	var butt: Vector2 = c._rod_butt()
	var start: Vector2 = c._tip_now()
	check(start.x > butt.x + 200.0 and c._rod_sign() > 0.0, "没按方向键：竿梢指向右边的鱼（竿梢 %.0f，竿根 %.0f）" % [start.x, butt.x])
	var bent: int = c._rod_strip_frame(8)
	# 鱼往右冲，往左拉：竿从右边摆过竖直到左边（原来是一帧直接翻过去，竿梢一下挪几百像素）
	c.input_left = true
	var swing := _swing_rod(c)
	var tip: Vector2 = c._tip_now()
	var travel := start.distance_to(tip)
	check(tip.x < butt.x - 100.0 and c._rod_sign() < 0.0, "按左：竿梢在竿根左边（竿梢 %.0f，竿根 %.0f；第六轮起画 counter，竿梢弯回右边）" % [tip.x, butt.x])
	check(swing.frames >= 20 and swing.passed_up and swing.max_jump < travel / 6.0,
		"换到左边一帧帧摆过去：%d 帧、经过竖直、每帧竿梢最多挪 %.0f 像素（全程 %.0f）" % [swing.frames, swing.max_jump, travel])
	check(c._rod_strip_frame(8) == bent, "摆到左边后弯度帧照旧跟张力（第 %d 帧）" % c._rod_strip_frame(8))
	# 往左拉着，鱼往右拽一下：竿梢被往右（鱼那边）拽过去再弹回
	for i in 30: c._process(1.0 / 60.0)
	var before: float = c._tip_now().x
	c.feel.fight(0.02, snap, true, false)  # 第一次喂快照只记下当时的事件
	snap.tug = {"overload": 0.0, "event": {"id": 1, "kind": "jerk", "size": 0.05}}
	c.feel.fight(0.02, snap, true, false)
	var most := before
	for i in 8:
		c._process(1.0 / 60.0)
		most = maxf(most, c._tip_now().x)
	check(most > before + 6.0, "往左拉时鱼往右拽一下：竿梢被往鱼那边拽 %.0f 像素" % (most - before))
	# 往右拉：摆回右边
	c.input_left = false
	c.input_right = true
	swing = _swing_rod(c)
	check(c._tip_now().x > butt.x + 200.0 and c._rod_sign() > 0.0 and swing.frames >= 20 and swing.max_jump < travel / 6.0,
		"按右：竿梢在竿根右边（%.0f），%d 帧摆过去、每帧最多挪 %.0f 像素" % [c._tip_now().x, swing.frames, swing.max_jump])
	# 松开方向键、鱼在左边：竿梢指向鱼
	c.input_right = false
	snap.x = -0.8
	snap.swim_direction = -1
	_swing_rod(c)
	check(c._tip_now().x < butt.x - 200.0, "没按方向键、鱼在左边：竿梢指向左边的鱼（%.0f）" % c._tip_now().x)
	# 钓起那一段正好在换边途中开演：不再换边，摆完到现在这边，不停在半路
	c.input_right = true
	for i in 9: c._process(1.0 / 60.0)
	var mid: float = c._rod_side
	snap.state = "TERMINAL"
	snap.result = {"caught": true, "reason": "caught", "perfect": false}
	check(c.start_catch_show(), "钓起那一段开演")
	for i in 40: c._process(1.0 / 60.0)
	check(absf(mid) < 0.9 and absf(c._rod_side) == 1.0, "钓起时竿正摆到一半（%.2f）：摆完到一边（%.2f）" % [mid, c._rod_side])
	c.free()


## 背着鱼拉（2026-11-15 第六轮）：鱼在右按左画 rod_<竿>_counter 原图（竿梢在竿根左上、弯向右边的鱼），鱼在左按右画翻转的 counter，
## 没按方向键画 bend（竿梢指向鱼）；拉着时鱼游过竿根原地换套：先收直再换，竿梢不跳。四根竿都登记了 counter。
func test_rod_counter_strip() -> void:
	var Screen = load("res://ui/clear_farm/fishing_screen.gd")
	var c = Screen.new()
	c.kind = "fish"
	c.fishing_scene = "pond"
	c.size = Vector2(1280, 720)
	c.rod_kind = "bamboo"
	root.add_child(c)
	for rod in ["bamboo", "wazao", "glass", "carbon"]:
		c.rod_kind = rod
		check(not c._rod_strip("counter").is_empty(), "%s 的 counter 8 帧图和登记都在" % rod)
	c.rod_kind = "bamboo"
	c._bite_age = 9.0
	c._seen_state = "FIGHT"
	var snap := {"state": "FIGHT", "tension": 0.55, "depth": 0.5, "x": 0.6, "swim_direction": 1, "phase": "steady", "result": {}, "tug": {"overload": 0.0, "event": {}}}
	c.state = snap
	c.input_known = true
	for i in 30: c._process(1.0 / 60.0)
	var butt: Vector2 = c._rod_butt()
	var start: Vector2 = c._tip_now()
	check(str(c._rod_strip().get("key", "")) == "rod_bamboo_bend" and c._rod_flip() > 0.0 and start.x > butt.x + 200.0,
		"没按、鱼在右：画 bend 原图，竿梢指向右边的鱼")
	# 弯度帧相邻两帧竿梢最多差多少（屏幕像素）：换套没收直就换会差两百多像素，收直了只差一帧弯度的步长
	var frame_step := 0.0
	for which in ["bend", "counter"]:
		var tips: Array = c._rod_strip(which).meta.tips
		for k in tips.size() - 1:
			frame_step = maxf(frame_step, Vector2(float(tips[k + 1][0]) - float(tips[k][0]), float(tips[k + 1][1]) - float(tips[k][1])).length() * c._rod_scale())
	# 鱼在右，往左拉
	c.input_left = true
	var swing := _swing_rod(c)
	var bend := _rod_curl(c)
	var tip: Vector2 = c._tip_now()
	check(str(c._rod_strip().get("key", "")) == "rod_bamboo_counter" and c._rod_flip() > 0.0, "鱼在右、按左：画 counter 原图（%s，翻转 %.0f）" % [c._rod_strip().get("key", ""), c._rod_flip()])
	check(tip.x < butt.x - 100.0 and tip.y < butt.y - 300.0, "鱼在右、按左：竿梢在竿根左上方（竿梢 %s，竿根 %s）" % [tip, butt])
	check(c._rod_strip_frame(8) > 0 and bend > 0.0, "鱼在右、按左：第 %d 帧，竿梢弯向右边（%.0f）" % [c._rod_strip_frame(8), bend])
	var travel := start.distance_to(tip)
	check(swing.frames >= 20 and swing.max_jump < travel / 6.0, "从 bend 摆到 counter 一帧帧摆过去：%d 帧、每帧竿梢最多挪 %.0f 像素（全程 %.0f）" % [swing.frames, swing.max_jump, travel])
	# 鱼在左，往右拉
	snap.x = -0.8
	snap.swim_direction = -1
	c.input_left = false
	c.input_right = true
	swing = _swing_rod(c)
	tip = c._tip_now()
	check(str(c._rod_strip().get("key", "")) == "rod_bamboo_counter" and c._rod_flip() < 0.0, "鱼在左、按右：画翻转的 counter")
	check(tip.x > butt.x + 100.0 and tip.y < butt.y - 300.0 and _rod_curl(c) < 0.0, "鱼在左、按右：竿梢在竿根右上方、弯向左边的鱼（竿梢 %s）" % tip)
	check(swing.frames >= 20 and swing.max_jump < travel / 6.0, "换边摆过去：%d 帧、每帧竿梢最多挪 %.0f 像素" % [swing.frames, swing.max_jump])
	# 没按方向键：摆回指向左边的鱼，画翻转的 bend；30 帧每秒、张力快顶满也在过竖直那一下换套（不等摆完再收直）
	c.input_right = false
	snap.tension = 0.95
	var swapped_mid := false
	for i in 30:
		c._process(1.0 / 30.0)
		if str(c._rod_strip().get("key", "")) == "rod_bamboo_bend" and absf(c._rod_side) < 1.0: swapped_mid = true
	check(swapped_mid, "30 帧每秒换边：过竖直那一下就换回 bend")
	snap.tension = 0.55
	_swing_rod(c)
	check(str(c._rod_strip().get("key", "")) == "rod_bamboo_bend" and c._rod_flip() < 0.0 and c._tip_now().x < butt.x - 200.0,
		"没按、鱼在左：画翻转的 bend，竿梢指向左边的鱼")
	# 按着左拉（竿在左、鱼在左，bend），鱼游到右边：原地收直换 counter，竿梢不跳，换完弯回去
	c.input_left = true
	for i in 30: c._process(1.0 / 60.0)
	var frame: int = c._rod_strip_frame(8)
	snap.x = 0.8
	snap.swim_direction = 1
	var last: Vector2 = c._tip_now()
	var jump := 0.0
	var lowest := 9
	for i in 40:
		c._process(1.0 / 60.0)
		jump = maxf(jump, c._tip_now().distance_to(last))
		last = c._tip_now()
		lowest = mini(lowest, c._rod_strip_frame(8))
	check(str(c._rod_strip().get("key", "")) == "rod_bamboo_counter" and lowest == 0 and c._rod_strip_frame(8) == frame and jump <= frame_step + 10.0,
		"拉着时鱼游过竿根：收直到第 1 帧再换 counter、弯回第 %d 帧（原来第 %d 帧），每帧竿梢最多挪 %.0f 像素（一帧弯度最多 %.0f）" % [c._rod_strip_frame(8), frame, jump, frame_step])
	c.free()


## 竿梢往哪边弯：这一帧竿梢相对直的那帧（同一个转角、翻转）往顺时针（右，正）还是逆时针（左，负）偏。
func _rod_curl(c) -> float:
	var m: Dictionary = c._rod_strip().meta
	var b := Vector2(float(m.butt[0]), float(m.butt[1]))
	var f: int = c._rod_strip_frame(8)
	var d0 := (Vector2(float(m.tips[0][0]), float(m.tips[0][1])) - b) * Vector2(c._rod_flip(), 1.0)
	var d := (Vector2(float(m.tips[f][0]), float(m.tips[f][1])) - b) * Vector2(c._rod_flip(), 1.0)
	return d0.cross(d)


## 推 1.2 秒（每帧 1/60 秒）：竿摆了几帧、有没有经过竖直、每帧竿梢最多挪多远。
func _swing_rod(c) -> Dictionary:
	var last: Vector2 = c._tip_now()
	var out := {"frames": 0, "passed_up": false, "max_jump": 0.0}
	for i in 72:
		var side: float = c._rod_side
		c._process(1.0 / 60.0)
		var tip: Vector2 = c._tip_now()
		out.max_jump = maxf(out.max_jump, tip.distance_to(last))
		last = tip
		if c._rod_side != side: out.frames += 1
		if absf(tip.x - c._rod_butt().x) < 60.0: out.passed_up = true
	return out


## 水花换新图（2026-11-14 钓鱼手感第三轮，方案 4.2）：帧数照 fx.json、七种水各有染色、程序水珠先蹦起再落回水面；
## 地图上真咬的水花柱后几帧和余波（涟漪、泡沫）在水面层，头顶“！”是画好的图；全屏画面上钩、钓起有水花和水珠，鱼画在读水面的那一层。
func test_fishing_splash() -> void:
	var Fx = load("res://ui/components/fishing_fx.gd")
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/minigames/fishing/fx/fx.json"))
	var wrong := []
	for name in ["plop", "bite", "burst", "ripple", "ripple_2", "foam", "s_bite", "s_breach", "s_dash", "s_turn", "s_wake", "s_line_cut", "s_spray", "s_ring", "drop_6", "drop_32"]:
		if not Fx.own(name) or Fx.frames(name) != int(meta[name].frames): wrong.append(name)
	check(wrong.is_empty(), "新水花图都在、帧数照 fx.json %s" % str(wrong))
	check(is_equal_approx(Fx.native_width("bite", 4.0), 32.0) and is_equal_approx(Fx.native_width("s_bite", 2.0), 256.0), "地图 4 源像素一单位、全屏 2 倍图：按原大画")
	var tints := {}
	for kind in ["pond", "lake", "river", "stream", "sea", "onsen", "cave"]: tints[Fx.tint(kind)] = kind
	check(tints.size() == 7 and Fx.tint("") == Fx.tint("pond"), "七种水各有染色，没登记的按池塘")
	var drops := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	Fx.emit_drops(drops, rng, Vector2(100, 100), {"n": 12, "sizes": [6, 9], "up": [5.0, 10.0], "side": 12.0, "gravity": 220.0})
	var sides := {}
	for d in drops: sides[signf(d.v.x)] = true
	var top := 0.0
	var landed := 0
	for i in 200:
		for d in drops: top = maxf(top, float(d.h))
		landed += Fx.step_drops(drops, 0.01).size()
	check(drops.is_empty() and landed == 12 and top >= 4.0 and sides.size() >= 2, "水珠往两边飞、蹦起 %.1f 再全部落回水面" % top)
	# 地图：真咬
	farm._close_modal()
	check(farm.start_fishing().get("ok", false), "水花：抛竿")
	var view = farm.bobber
	if is_instance_valid(view):
		view.landed = true
		view.set_bite(true)
		var names: Array = view.fx.map(func(f): return str(f.name))
		var column: Array = view.fx.filter(func(f): return f.name == "bite")
		check(str(view.water_kind) != "" and "bite" in names and "ripple_2" in names and "foam" in names and not view.drops.is_empty(), "真咬：水花柱、余波涟漪和泡沫、一把水珠（%s，%s）" % [view.water_kind, str(names)])
		check(not column.is_empty() and float(column[0].surface) > 0.5 and float(column[0].surface) < 1.0, "水花柱落下去只剩水圈的那几帧挪到水面层")
		check(view.fx.filter(func(f): return f.name in ["ripple_2", "foam"]).all(func(f): return float(f.surface) == 0.0 and float(f.age) < 0.0), "余波整段画在水面层、等水花落下去才出来")
		check(view.exclaim_texture() != null, "头顶“！”是画好的图")
	farm._abandon_fishing()
	# 全屏：鱼那一层、上钩和钓起的水花
	var Screen = load("res://ui/clear_farm/fishing_screen.gd")
	var c = Screen.new()
	c.kind = "fish"
	c.fishing_scene = "river"
	c.size = Vector2(1280, 720)
	root.add_child(c)
	c._water_tick()
	c._fish_layer_tick()
	var water: Node = c.get_node_or_null("Water")
	var copy: Node = c.get_node_or_null("FishCopy")
	var fish: Node = c.get_node_or_null("Fish")
	check(water != null and copy is BackBufferCopy and fish != null and water.get_index() < copy.get_index() and copy.get_index() < fish.get_index() and fish.show_behind_parent, "鱼画在单独一层：背景水之后先拷屏幕再画鱼")
	check(fish != null and fish.material is ShaderMaterial and str(fish.material.shader.resource_path).ends_with("fishing_fish.gdshader"), "鱼那一层用读水面的着色器")
	c.state = {"state": "FIGHT", "tension": 0.3, "depth": 0.5, "x": 0.0, "swim_direction": 1, "phase": "steady", "result": {}}
	c._process(0.02)
	var live: Array = c._fx_live.map(func(f): return str(f.name))
	check("s_bite" in live and "s_ring" in live and not c._water_drops.is_empty(), "上钩：水花、余波水面圈、一把水珠（%s）" % str(live))
	c.state = {"state": "TERMINAL", "tension": 0.0, "depth": 0.2, "x": 0.0, "swim_direction": 1, "phase": "steady", "result": {"caught": true, "reason": "caught"}}
	c._process(0.02)
	live = c._fx_live.map(func(f): return str(f.name))
	check("s_breach" in live, "钓起：鱼跃出水面（%s）" % str(live))
	c.free()


## 钓起那一段（2026-11-15 钓鱼手感第四轮）：全屏画面里鱼跃出水、在最高点停一下（停帧）、再被提起吊到竿梢下面，出了水不叠水色，
## 水花从头放；演完不超过 CATCH_WAIT，连 0.25 秒淡出不超过 1.5 秒。farm 结算马上做，等这一段演完（或按键跳过）才回地图。
func test_fishing_catch_show() -> void:
	var Screen = load("res://ui/clear_farm/fishing_screen.gd")
	var Feel = load("res://ui/clear_farm/fishing_feel.gd")
	var c = Screen.new()
	c.kind = "fish"
	c.fishing_scene = "pond"
	c.size = Vector2(1280, 720)
	c.feel = Feel.new(null, null)
	c.feel.live = true  # 无界面运行本来不停帧，这里打开看最高点那一下
	root.add_child(c)
	c._water_tick()
	c._fish_layer_tick()
	c.state = {"state": "FIGHT", "tension": 0.5, "depth": 0.05, "x": 0.3, "swim_direction": 1, "phase": "steady", "result": {}}
	c._process(0.02)
	c.state = {"state": "TERMINAL", "tension": 0.5, "depth": 0.0, "x": 0.3, "swim_direction": 1, "phase": "steady", "result": {"caught": true, "reason": "caught", "perfect": true}}
	var start: Vector2 = c.fishing_fish_position()
	check(c.start_catch_show() and not c.start_catch_show(), "钓起那一段开演，只演一次")
	c._process(0.02)
	var breach: Array = c._fx_live.filter(func(f): return str(f.name) == "s_breach")
	check(not breach.is_empty() and float(breach[0].age) < 0.1, "水花从头放（鱼正从水里跃出去）")
	var top := start.y
	var froze := false
	var held_at := -1.0
	var t := 0.02
	var wet_at_top := 1.0
	while not c.catch_show_done() and t < 3.0:
		c._process(0.02)
		t += 0.02
		var at: Vector2 = c.fishing_fish_position()
		if at.y < top:
			top = at.y
			wet_at_top = float(c._catch_now().wet)
		if c.feel.frozen():
			froze = true
			if held_at < 0.0: held_at = float(c._catch_age)
			check(is_equal_approx(float(c._catch_age), c.CATCH_RISE), "停帧时鱼停在最高点")
	var tip: Vector2 = c._tip_now()
	var hang: Vector2 = c._catch_hang(tip, c.NEAR_LEN)
	var end: Vector2 = c.fishing_fish_position()
	check(end.y > tip.y + c.NEAR_LEN * 0.5 and absf(end.x - tip.x) < c.NEAR_LEN * 0.4, "吊在竿梢下面一截、偏外侧一点")
	check(start.y - top > c.CATCH_HIGH * 720.0 * 0.85, "鱼跃出水 %.0f 像素高" % (start.y - top))
	check(froze and is_equal_approx(held_at, c.CATCH_RISE), "跃到最高点停一下（停帧）")
	check(wet_at_top == 0.0 and is_equal_approx(float(c._fish_layer.material.get_shader_parameter("wet")), 0.0), "出了水不再叠水色")
	check(end.distance_to(hang) < 4.0, "最后被提起、吊到竿梢下面（差 %.1f 像素）" % end.distance_to(hang))
	check(c.catch_show_done() and t <= farm.CATCH_WAIT + 0.03 and farm.CATCH_WAIT + 0.25 <= 1.5, "一段演完 %.2f 秒，连淡出不超过 1.5 秒" % t)
	check(c._fx_live.any(func(f): return str(f.name) == "perfect") and c._lift_age > 0.0, "完美章、竿往上扬在停过以后")
	c.free()
	# farm：结算马上做，等演完（最多 CATCH_WAIT 秒）才回地图；按键跳过
	var FishHands = load("res://tools/qa/year_bot/fish_hands.gd")
	for skip in [false, true]:
		if not _catch_one(FishHands):
			check(false, "钓起那一段：用试玩器的拉法没钓上来")
			farm._abandon_fishing()
			continue
		farm._advance_fishing(0.02)
		var waiting: bool = not farm._catch_wait.is_empty() and not farm.fishing_id.is_empty() and is_instance_valid(farm.fishing_canvas) and farm.fishing_canvas._catch_age >= 0.0
		check(waiting and farm.session.fishing_session == null and bool(farm._catch_wait.result.get("ok", false)), "钓起：结算已经做了，全屏画面还在演（%s）" % ("跳过" if skip else "等演完"))
		if skip:
			var mine_view = farm.investigate_view  # 前面挖矿测试留着的近景会挡住按键，先挪开（真玩时钓鱼不会和它同时开着）
			farm.investigate_view = null
			farm._unhandled_input(_key(KEY_SPACE))
			farm.investigate_view = mine_view
			farm._advance_fishing(0.02)
			check(farm._catch_wait.is_empty() and farm.fishing_id.is_empty() and is_instance_valid(farm.fishing_show), "按键跳过：马上回地图举鱼")
		else:
			var mine_view = farm.investigate_view
			farm.investigate_view = null
			farm._unhandled_input(_key(KEY_A))  # 移动键不算跳过
			farm.investigate_view = mine_view
			farm._advance_fishing(0.5)
			farm._advance_fishing(0.5)
			check(not farm._catch_wait.is_empty() and not farm.fishing_id.is_empty(), "移动键不跳过，1 秒时还在演")
			# 大鱼、第一次钓到、破纪录（2026-11-15）多演一会儿：等的上限跟着加
			var extra: float = farm.fishing_canvas.catch_show_extra() if is_instance_valid(farm.fishing_canvas) else 0.0
			farm._advance_fishing(0.3)
			var waited := 1.3
			while extra > 0.0 and not farm._catch_wait.is_empty() and waited < farm.CATCH_WAIT + extra + 0.05:
				farm._advance_fishing(0.1)
				waited += 0.1
			check(farm._catch_wait.is_empty() and farm.fishing_id.is_empty() and farm.fishing_canvas == null and is_instance_valid(farm.fishing_show), "最多 %.2f 秒（庆祝多 %.2f 秒）回地图举鱼" % [farm.CATCH_WAIT, extra])
		farm._end_fishing_show()


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


## 抛竿、咬钩、拉竿，再用整年试玩器的拉法（tools/qa/year_bot/fish_hands.gd）把鱼拉到引擎结束；钓上来返回 true（farm 还没收尾）。
func _catch_one(FishHands) -> bool:
	farm._close_modal()
	if not farm.start_fishing().get("ok", false): return false
	var s = farm.session
	var steps := 0
	while s.fishing_session != null and str(s.fishing_session.snapshot().state) != "BITE" and steps < 800:
		s.fishing_session.advance(0.05)
		steps += 1
	farm._pull_hook()
	if s.fishing_session == null or not is_instance_valid(farm.fishing_canvas): return false
	var hands := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 9000:
		var snap: Dictionary = s.fishing_session.snapshot()
		if str(snap.state) == "TERMINAL": break
		var keys: Array = FishHands.ideal_keys(snap, hands, rng)  # 2026-11-15 bite 9：试玩器改普通玩家拉法后，这里用不出错的那版稳稳钓上
		s.fishing_session.advance(0.01, keys[0], keys[1])
	return str(s.fishing_session.snapshot().get("result", {}).get("reason", "")) == "caught"


## 拉鱼画面的背景水动起来（2026-11-14，钓鱼手感方案 4.1）：七处水都由着色器画、配了遮罩（石头水草不动）；
## 边上偶尔冒涟漪、春秋漂叶子，都只在上面一条和左边一条，不进中间玩法区，同屏有上限；减少动态效果时水只晃一半。
func test_fishing_water() -> void:
	var FishingScreen = load("res://ui/clear_farm/fishing_screen.gd")
	for place in ["pond", "river", "stream", "lake", "sea", "onsen", "cave"]:
		var c = FishingScreen.new()
		c.fishing_scene = place
		c.size = Vector2(1280, 720)
		root.add_child(c)
		c._water_tick()
		var water: TextureRect = c.get_node_or_null("Water")
		var mat = water.material if water != null else null
		check(water != null and water.show_behind_parent and water.texture != null and water.size == c.size, "%s：背景交给着色器节点画" % place)
		check(mat is ShaderMaterial and str(mat.shader.resource_path).ends_with("fishing_water.gdshader") and mat.get_shader_parameter("mask_tex") is Texture2D, "%s：着色器和遮罩都在" % place)
		c.free()
	var calm = FishingScreen.new()
	calm.fishing_scene = "river"
	calm.calm = true
	root.add_child(calm)
	calm._water_tick()
	check(is_equal_approx(float(calm.get_node("Water").material.get_shader_parameter("amp_px")), float(calm.WATER_MOTION.river.amp) * 0.5), "减少动态效果：水只晃一半")
	calm.free()
	for season in ["spring", "summer", "autumn", "winter"]:
		var c = FishingScreen.new()
		c.fishing_scene = "river"
		c.season = season
		c.size = Vector2(1280, 720)
		root.add_child(c)
		var max_rings := 0
		var max_leaves := 0
		var rows := {}
		var outside := 0
		for i in 800:
			c._ambient_tick(0.05)
			max_rings = maxi(max_rings, c._amb_rings.size())
			max_leaves = maxi(max_leaves, c._amb_leaves.size())
			for r in c._amb_rings:
				if not (r.at.y <= 70.0 or r.at.x <= 96.0): outside += 1
			for l in c._amb_leaves:
				rows[l.set] = true
				if l.p.y > 90.0: outside += 1
		check(max_rings > 0 and max_rings <= c.AMB_RING_CAP and max_leaves <= c.AMB_LEAF_CAP, "%s：边上冒涟漪，同屏有上限（涟漪最多 %d、叶子最多 %d）" % [season, max_rings, max_leaves])
		check(outside == 0, "%s：涟漪和叶子只在上面一条、左边一条" % season)
		# 2026-11-15 漂浮物换美术画的四季图（floaters/float_<季节>.png），河里四季都漂、只漂当季那套
		check(rows.keys() == [season] and c._amb_pic(season) != null, "%s：漂的东西对季节（%s）" % [season, str(rows.keys())])
		c.free()
	# 第四轮（2026-11-15）：池塘、湖冒一串串气泡，温泉冒热气，地下河从上面滴水（落下冒涟漪、溅小水珠）；只在边上、落在遮罩里是水的地方，
	# 同屏有上限；河里这三样都没有
	for place in ["pond", "lake", "onsen", "cave", "river"]:
		var c = FishingScreen.new()
		c.fishing_scene = place
		c.size = Vector2(1280, 720)
		root.add_child(c)
		var mask: Image = c._amb_mask()
		var most := {"bubble": 0, "steam": 0, "drip": 0, "splash": 0}
		var bad := 0
		for i in 1200:
			c._ambient_tick(0.05)
			most.bubble = maxi(most.bubble, c._amb_bubbles.size())
			most.steam = maxi(most.steam, c._amb_steam.size())
			most.drip = maxi(most.drip, c._amb_falls.filter(func(d): return d.get("drip", false)).size())
			most.splash = maxi(most.splash, c._amb_falls.filter(func(d): return not d.get("drip", false)).size())
			var spots := []
			for b in c._amb_bubbles:
				if b.age == 0.0: spots.append(b.base)  # 一串的落点（每颗再左右错开几像素）
			for p in c._amb_steam:
				if p.age == 0.0: spots.append(p.p)
			for d in c._amb_falls:
				if d.get("drip", false) and d.age <= 0.05: spots.append(d.p)
			for at in spots:
				var u: Vector2 = at / c.size
				var px := Vector2i(clampi(int(u.x * mask.get_width()), 0, mask.get_width() - 1), clampi(int(u.y * mask.get_height()), 0, mask.get_height() - 1))
				if not (at.y <= 74.0 or at.x <= 104.0) or (mask != null and mask.get_pixelv(px).r <= 0.5): bad += 1
		var label := "%s：气泡最多 %d、热气 %d、水滴 %d、溅起 %d" % [place, most.bubble, most.steam, most.drip, most.splash]
		match place:
			"pond", "lake": check(most.bubble > 0 and most.bubble <= c.AMB_BUBBLE_CAP and most.steam == 0 and most.drip == 0, label)
			"onsen": check(most.steam > 0 and most.steam <= c.AMB_STEAM_CAP and most.bubble == 0 and most.drip == 0, label)
			"cave": check(most.drip > 0 and most.drip <= c.AMB_DRIP_CAP and most.splash > 0 and most.bubble == 0 and most.steam == 0, label)
			_: check(most.bubble == 0 and most.steam == 0 and most.drip == 0, label)
		check(bad == 0, "%s：冒的地方都在边上、遮罩里是水（不对的 %d 处）" % [place, bad])
		c.free()


## 桥上不冒水面波纹（2026-11-14 用户看钓鱼录像：商店街河上木桥的桥面上冒波纹）。原因：地图涟漪画在“贴地”层（比“桥码头”层高），
## 桥下的格子地面种类也是河，涟漪会刷在桥下、画在桥面上。现在：地图涟漪和钓鱼涟漪都画在“桥码头”“高台”层下面的水面层；
## 桥面、码头（水上能走的格）不刷涟漪；浮漂不落在桥面上。
func test_bridge_ripples() -> void:
	var TileMaps = load("res://runtime/tile_maps.gd")
	var Env = load("res://tools/art/map_format/map_env.gd")
	farm._close_modal()
	var area := "shop_street"
	var f: Dictionary = TileMaps.facts(area)
	var decks := {}
	var lo := Vector2i(9999, 9999)
	var hi := Vector2i(-1, -1)
	for y in f.size.y:
		for x in f.size.x:
			var i: int = y * f.size.x + x
			if f.water[i] > 0 and f.blocked[i] == 0:
				decks[Vector2i(x, y)] = true
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	check(not decks.is_empty(), "商店街河上有桥（水上能走的格）")
	var map: Node = farm.tile_maps.get(area)
	var amb: Node = map.get_node_or_null("动静") if map != null else null
	check(amb != null, "商店街挂着地图小动静")
	if decks.is_empty() or amb == null: return
	farm.session._area = area
	farm.session.set_player_position((Vector2(lo.x - 2, hi.y + 1) + Vector2(0.5, 0.9)) * 16.0)
	farm._arrive({"ok": true})
	if amb._grid.is_empty(): amb._scan()
	var dock_at: int = map.get_node("桥码头").get_index()
	var cliff_at: int = map.get_node("高台").get_index()
	check(amb._water.get_parent() == map and amb._water.get_index() < mini(dock_at, cliff_at), "地图涟漪画在桥码头、高台层下面")
	# 镜头只框桥一带（桥面格占这一带水面的一大块）：雨天、晴天各刷几百次，涟漪一个都不落在桥面格上
	var near := Rect2(Vector2(lo) * 16.0, Vector2(hi - lo + Vector2i.ONE) * 16.0).grow(56.0)
	var weather: String = Env.weather
	var made := 0
	var on_deck := 0
	for w in ["rain", "sun"]:
		Env.weather = w
		for i in 300:
			amb._ripples.clear()
			amb._cool.clear()
			amb._spawn(near, 2.0)
			for r in amb._ripples:
				made += 1
				if decks.has(Vector2i((r[0] / 16.0).floor())): on_deck += 1
	Env.weather = weather
	amb._ripples.clear(); amb._sparrows.clear(); amb._flyers.clear(); amb._petals.clear()
	check(made > 200 and on_deck == 0, "桥面上不刷涟漪（刷了 %d 个，%d 个在桥面上）" % [made, on_deck])
	# 桥一带每个能站的格、四个方向抛竿：落点都不在桥面上
	var bad := []
	for y in range(lo.y - 4, hi.y + 5):
		for x in range(lo.x - 4, hi.x + 5):
			if x < 0 or y < 0 or x >= f.size.x or y >= f.size.y or f.blocked[y * f.size.x + x] == 1: continue
			farm.player.position = (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			for d in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				var at: Vector2 = farm._cast_spot(d)
				if at != Vector2.INF and decks.has(Vector2i((at / 16.0).floor())): bad.append([Vector2i(x, y), d])
	check(bad.is_empty(), "桥一带抛竿，浮漂不落在桥面上 %s" % str(bad.slice(0, 4)))
	# 真抛一竿（桥边岸上）：浮漂的涟漪画在水面层，也在桥码头下面
	var spot := Vector2.INF
	var dir := Vector2.ZERO
	for y in range(lo.y - 2, hi.y + 3):
		for x in range(lo.x - 3, hi.x + 4):
			if spot != Vector2.INF or f.blocked[y * f.size.x + x] == 1 or decks.has(Vector2i(x, y)): continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			farm.player.position = pos
			for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
				if spot == Vector2.INF and farm._cast_spot(d) != Vector2.INF and World.fishing_site_near(area, pos, d) != "":
					spot = pos
					dir = d
	check(spot != Vector2.INF, "桥边找得到能钓鱼的岸")
	if spot == Vector2.INF: return
	farm.player.position = spot
	farm.session.set_player_position(spot)
	farm.player.facing = dir
	var hit: Dictionary = farm.cast_rod()
	check(hit.get("ok", false) and is_instance_valid(farm.bobber), "桥边抛竿 %s" % str(hit.get("error", "")))
	if is_instance_valid(farm.bobber):
		var surface: Node = farm.bobber.surface
		check(is_instance_valid(surface) and surface.get_parent() == map and surface.get_index() < map.get_node("桥码头").get_index(), "钓鱼的涟漪画在桥码头层下面")
	farm._abandon_fishing()


## 云隐温泉的源泉池（2026-11-15 登记成温泉水；原来一格水都没有，钓不到温泉鱼、看不到温泉的拉鱼画面和热气）：
## 站在池边面朝池子抛得出去，浮漂落在温泉水上、这一竿记的是温泉；落点涟漪的水面层压在泉池上面（泉池那层挪到“玩家地砖”前面）；
## 拉竿后全屏画面是温泉那一版，冒热气。
## 地图上的麻雀（2026-11-15 用户看钓鱼录像：麻雀太多，山洞里也都是麻雀）：按地图标签放——山洞（伏流洞）、海边、森林这些一只都没有，
## 村子、农场、田野、牧场的图一屏最多 CAP.sparrow 只、挤成一小群；规则只看标签，换一组标签结果跟着变。
func test_sparrows() -> void:
	var Env = load("res://tools/art/map_format/map_env.gd")
	var saved := [Env.minute, Env.weather, Env.season, Env.player, Env.reduced]
	Env.minute = 600
	Env.weather = "sun"
	Env.season = "spring"
	Env.reduced = false
	var with_birds := []
	var no_birds := []
	var bad := []
	for id in farm.tile_maps:
		var map: Node = farm.tile_maps[id]
		var amb: Node = map.get_node_or_null("动静")
		if amb == null: continue
		check(amb.tags == World.map_tags(id), "%s 的小动静拿到了地图标签 %s" % [id, str(World.map_tags(id))])
		if amb._grid.is_empty(): amb._scan()
		var walk: PackedByteArray = map.blocked_grid()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		var most := 0
		var spread := 0.0
		var seen := 0
		var views := 0
		for i in 300:
			if views >= 3: break
			var c := Vector2i(rng.randi_range(0, map.size.x - 1), rng.randi_range(0, map.size.y - 1))
			if not walk.is_empty() and walk[c.y * map.size.x + c.x] != 0: continue
			views += 1
			var center := (Vector2(c) + Vector2(0.5, 0.5)) * 16.0
			var view := Rect2(center - Vector2(240, 135), Vector2(480, 270))
			Env.player = center
			amb._sparrows.clear(); amb._flyers.clear(); amb._cool.clear()
			for step in 600:
				amb._spawn(view, 0.1)
				amb._move(view, 0.1)
				var birds: Array = amb._sparrows
				seen += birds.size()
				most = maxi(most, birds.size())
				for a in birds:
					for b in birds: spread = maxf(spread, (a.p as Vector2).distance_to(b.p))
		amb._sparrows.clear(); amb._flyers.clear(); amb._petals.clear(); amb._ripples.clear(); amb._cool.clear()
		var tags: Array = World.map_tags(id)
		if amb.birds("sparrow"):
			with_birds.append(id)
			if seen == 0 or most > amb.CAP.sparrow or spread > 40.0: bad.append("%s 最多 %d 只、一群最散 %.0f 像素、总共 %d" % [id, most, spread, seen])
		else:
			no_birds.append(id)
			if seen > 0: bad.append("%s（%s）冒了麻雀" % [id, ",".join(tags)])
	check(bad.is_empty(), "麻雀只在该有的图上、数量在上限内、成一小群：%s" % str(bad))
	check("underground_stream" in no_birds and "shiomi_harbor" in no_birds and "shionone_beach" in no_birds and "cicada_forest" in no_birds,
		"山洞（伏流洞）、海边、森林没有麻雀：%s" % str(no_birds))
	check(with_birds.size() >= 5 and "farm" in with_birds and "shop_street" in with_birds and "tadokoro_ranch" in with_birds,
		"村子、农场、牧场有麻雀：%s" % str(with_birds))
	# 规则只看标签：同一个节点换标签，结果跟着变；洞里、室内不放鸟，海边不放麻雀
	var amb: Node = farm.tile_maps["farm"].get_node("动静")
	var own: Array = amb.tags
	var verdicts := []
	for t in [["village"], ["fields", "slope"], ["village", "cave"], ["farm", "indoor"], ["coast", "harbor"], ["forest"], []]:
		amb.tags = t
		verdicts.append(amb.birds("sparrow"))
	amb.tags = own
	check(verdicts == [true, true, false, false, false, false, false], "按标签判断放不放麻雀：%s" % str(verdicts))
	Env.minute = saved[0]; Env.weather = saved[1]; Env.season = saved[2]; Env.player = saved[3]; Env.reduced = saved[4]


func test_onsen_cast() -> void:
	var TileMaps = load("res://runtime/tile_maps.gd")
	var area := "cloud_onsen"
	farm._close_modal()
	var f: Dictionary = TileMaps.facts(area)
	farm.session._area = area
	farm.session.set_player_position(World.fishing_shore(area, "hotspring"))
	farm._arrive({"ok": true})
	var spot := Vector2.INF
	var to := Vector2.ZERO
	for y in f.size.y:
		for x in f.size.x:
			if spot != Vector2.INF or f.blocked[y * f.size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			farm.player.position = pos
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				if spot == Vector2.INF and farm._cast_spot(d) != Vector2.INF and World.fishing_site_near(area, pos, d) == "hotspring":
					spot = pos
					to = d
	check(spot != Vector2.INF, "温泉池边找得到面朝池子能抛竿的地方")
	if spot == Vector2.INF: return
	farm.player.position = spot
	farm.session.set_player_position(spot)
	var hit := {}
	for attempt in 10:  # 约 5% 上钩的是杂物（不进全屏），是杂物就收竿重抛
		farm.player.set_fish_pose("")
		farm.player.facing = to
		hit = farm.cast_rod()
		if not hit.get("ok", false) or str(farm.session._snapshot().fishing_state.active.get("junk", "")) == "": break
		farm._abandon_fishing()
	check(hit.get("ok", false) and is_instance_valid(farm.bobber), "温泉池边面朝池子抛得出去 %s" % str(hit.get("error", "")))
	if not is_instance_valid(farm.bobber): return
	var cast: Dictionary = farm.session._snapshot().fishing_state.active.get("cast_context", {})
	check(farm.fishing_scene_kind == "onsen" and World.water_kind_at(area, farm.bobber.target) == "hotspring" and str(cast.get("site_id", "")) == "hotspring" and str(cast.get("area", "")) == area,
		"浮漂落在温泉水上、钓场是温泉、画面用温泉那一版（%s，%s）" % [farm.fishing_scene_kind, str(cast.get("site_id", ""))])
	var map: Node = farm.tile_maps.get(area)
	var pools: Node = map.get_node_or_null("美术_温泉地面") if map != null else null
	var surface: Node = farm.bobber.surface
	check(pools != null and is_instance_valid(surface) and surface.get_parent() == map and surface.get_index() > pools.get_index(), "落点涟漪画在泉池上面，不被池面盖住")
	var s = farm.session
	var steps := 0
	while s.fishing_session != null and str(s.fishing_session.snapshot().state) != "BITE" and steps < 800:
		s.fishing_session.advance(0.05)
		steps += 1
	farm._pull_hook()
	var screen = farm.fishing_canvas
	check(is_instance_valid(screen) and screen.fishing_scene == "onsen", "拉竿后全屏画面是温泉那一版")
	if is_instance_valid(screen):
		var most := 0
		for i in 80:
			screen._ambient_tick(0.05)
			most = maxi(most, screen._amb_steam.size())
		check(most > 0, "温泉全屏画面冒热气（4 秒里最多 %d 团）" % most)
	farm._abandon_fishing()


## 灰盒布局里这一格叫什么（tools/art/map_grid/layouts/<图>.json）。
var _layouts := {}
func layout_name(area: String, c: Vector2i) -> String:
	if not _layouts.has(area): _layouts[area] = JSON.parse_string(FileAccess.get_file_as_string(World.GRID_LAYOUT_DIR + area + ".json"))
	var rows: Array = _layouts[area].rows
	if c.y < 0 or c.y >= rows.size() or c.x < 0 or c.x >= str(rows[c.y]).length(): return ""
	return str(_layouts[area].codes.get(str(rows[c.y])[c.x], {}).get("name", ""))


## 照正常玩法在 area 的 pos 面朝 d 抛一竿（farm.cast_rod，和左键、C 键同一条路），返回结果。
func cast_at(area: String, pos: Vector2, d: Vector2) -> Dictionary:
	if farm.fishing_id != "": farm._abandon_fishing()
	if farm.session.current_area() != area:
		farm.session._area = area
		farm.session.player_position = pos
		farm._arrive({"ok": true, "area": area, "position": pos})
	farm.player.position = pos
	farm.session.set_player_position(pos)
	farm.player.set_fish_pose("")
	farm.player.facing = d
	return farm.cast_rod()


## 抛竿照星露谷（2026-11-15 主管定，World.cast_target）：正前方最远 3 格，隔着矮的挡路格能抛、隔着高的不行。
## 云隐温泉：隔一格钙华面朝池子抛，浮漂落在钙华后面的池水上；地狱谷翠绿池站在木栈道上正面朝池子抛得到（原来只能斜着够）；
## 伏流洞隔着岩壁（坎、石垣、山崖）面朝后面的水抛不出去，只甩一下空竿。
func test_cast_reach() -> void:
	var TileMaps = load("res://runtime/tile_maps.gd")
	farm._close_modal()
	var area := "cloud_onsen"
	var f: Dictionary = TileMaps.facts(area)
	var crust := []
	var emerald := []
	for y in f.size.y:
		for x in f.size.x:
			if f.blocked[y * f.size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			for d in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				var t: Dictionary = World.cast_target(area, pos, d)
				if t.is_empty(): continue
				var mid: Vector2i = Vector2i(x, y) + Vector2i(d)
				if crust.is_empty() and int(t.tiles) == 2 and layout_name(area, mid) == "钙华台阶、池边岩": crust = [pos, d, t]
				if emerald.is_empty() and layout_name(area, t.first) == "源泉池·翠绿": emerald = [pos, d, t]
	check(not crust.is_empty() and not emerald.is_empty(), "温泉找得到隔一格钙华的岸、正面朝翠绿池的地方（%s，%s）" % [str(crust.slice(0, 2)), str(emerald.slice(0, 2))])
	for pick in [crust, emerald]:
		if pick.is_empty(): continue
		var hit := cast_at(area, pick[0], pick[1])
		check(hit.get("ok", false) and is_instance_valid(farm.bobber), "%s 面朝 %s 抛得出去 %s" % [str(pick[0] / 16.0), str(pick[1]), str(hit.get("error", ""))])
		if not is_instance_valid(farm.bobber): continue
		var cell := Vector2i((farm.bobber.target / 16.0).floor())
		check(cell == pick[2].cell and World.water_kind_at(area, farm.bobber.target) == "hotspring" and not World.deck_at(area, farm.bobber.target) and farm.fishing_scene_kind == "onsen",
			"浮漂落在池水上（格 %s，%s）" % [str(cell), layout_name(area, cell)])
		check((farm.bobber.target - pick[0]).normalized().dot(pick[1]) > 0.999, "浮漂在正前方那条线上")
		farm._abandon_fishing()
	if not emerald.is_empty():
		check(layout_name(area, Vector2i((emerald[0] / 16.0).floor())) == "木栈道" and layout_name(area, emerald[2].cell) == "源泉池·翠绿", "翠绿池：人站在木栈道上，浮漂落在翠绿池里")
	# 隔着岩壁：伏流洞
	var cave := "underground_stream"
	var g: Dictionary = TileMaps.facts(cave)
	var wall := []
	for y in g.size.y:
		for x in g.size.x:
			if not wall.is_empty() or g.blocked[y * g.size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			for d in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				if not wall.is_empty() or not World.cast_target(cave, pos, d).is_empty() or World.cast_target(cave, pos, d, func(_p): return true).is_empty(): continue
				if layout_name(cave, Vector2i(x, y) + Vector2i(d)) == "坎、石垣、山崖": wall = [pos, d]
	check(not wall.is_empty(), "伏流洞找得到隔着岩壁、后面 3 格内有水的地方")
	if not wall.is_empty():
		var miss := cast_at(cave, wall[0], wall[1])
		check(not miss.get("ok", false) and str(miss.get("error", "")) == "no_water_ahead" and farm.fishing_id.is_empty() and farm.session.fishing_session == null, "隔着岩壁抛不出去 %s" % str(miss))
		check(farm.player.fish_pose == "cast" and farm.player.facing == wall[1], "原地甩一下空竿")
		farm.player.set_fish_pose("")


## 夹具：改账本里的游戏状态和时钟（时钟是一段 JSON，体力账本、时钟各存一份）。
func patch(f: Callable) -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	var clock = JSON.parse_string(doc.state.domains.game.clock)
	f.call(doc.state.domains.game, clock.state)
	doc.state.domains.game.clock = JSON.stringify(clock)
	doc.state.stamina = clock.state.stamina
	var c = s._ledger()
	check(c.load_json(JSON.stringify(doc)).get("ok", false), "夹具存档有效")
	s.ledger = c
	farm._sync_view(true)


## 矿里时间照常走（2026-11-11 主管定）：矿层面板开着时钟也走，撑到 2 点累倒时面板关上、人出了矿洞。
func test_mine_clock() -> void:
	var ClearMap = load("res://runtime/clear_farm_map.gd")
	var at := Vector2(ClearMap.TEMPLE_SITE.position[0], ClearMap.TEMPLE_SITE.position[1]) + Vector2(0, 12)
	farm.session._area = str(ClearMap.TEMPLE_SITE.area)
	farm.session.set_player_position(at)
	farm._arrive({"ok": true})
	farm.player.position = at
	load("res://runtime/game_session.gd").unlock_all = true  # 试炼之窟 2026-11-12 起修好山门才开（主线 2e6382f9b，照档案 §2）；这里只测矿里时间，临时全解锁进矿，进完关回
	farm._enter_mine(1)
	load("res://runtime/game_session.gd").unlock_all = false
	check(is_instance_valid(farm.investigate_view) and int(farm.session.mine_status().floor) == 1, "进了探至试炼之窟第 1 层")
	if not is_instance_valid(farm.investigate_view): return
	var before := int(farm.state.get("minute", 0))
	for i in 20: farm._process(1.0)
	check(int(farm.state.get("minute", 0)) > before, "矿层面板开着时钟在走：%d → %d" % [before, int(farm.state.get("minute", 0))])
	check(is_instance_valid(farm.investigate_view), "没到半夜面板还开着")
	var day := int(farm.state.get("day", 0))
	patch(func(_g, c): c.minute = 1550)
	for i in 60:
		farm._process(1.0)
		if int(farm.state.get("day", 0)) != day: break
	check(int(farm.state.get("day", 0)) == day + 1, "撑到 2 点累倒，换了天")
	check(not is_instance_valid(farm.investigate_view) or farm.investigate_view.is_queued_for_deletion(), "累倒时矿层面板关上")
	check(int(farm.session.mine_status().floor) == 0, "第二天人不在矿里")


## 矿层面板里打开背包扔东西（2026-11-11 主管定）：点“背包”面板藏起来、背包打开；扔掉先问一句；背包关上面板回来。
func test_mine_bag() -> void:
	var ClearMap = load("res://runtime/clear_farm_map.gd")
	var at := Vector2(ClearMap.TEMPLE_SITE.position[0], ClearMap.TEMPLE_SITE.position[1]) + Vector2(0, 12)
	farm.session._area = str(ClearMap.TEMPLE_SITE.area)
	farm.session.set_player_position(at)
	farm._arrive({"ok": true})
	farm.player.position = at
	farm._close_modal()
	load("res://runtime/game_session.gd").unlock_all = true  # 同上
	farm._enter_mine(1)
	load("res://runtime/game_session.gd").unlock_all = false
	var view = farm.investigate_view
	check(is_instance_valid(view), "又进了试炼之窟")
	if not is_instance_valid(view): return
	check(view._buttons().any(func(b): return b[0] == "bag"), "矿层面板有“背包”按钮")
	view._press("bag")
	check(not view.visible and is_instance_valid(farm.modal), "点“背包”面板藏起来、背包打开")
	check(not view.input_action("menu", true), "背包开着时按键不交给藏起来的面板（不会误按回地面）")
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	var pick := -1
	for i in slots.size():
		if pick < 0 and slots[i] != null and not slots[i].get("tool", false): pick = i
	check(pick >= 0, "背包里有能扔的东西")
	if pick < 0: return
	var name := str(slots[pick].name)
	var count := int(slots[pick].quantity)
	farm._pick_bag_slot(pick)
	farm._ask_discard(pick, count)
	check(farm.discard_ask == pick, "先问一句扔不扔")
	farm._discard_slot(true)
	check(farm.state.get("bag", {}).get("slots", [])[pick] == null, "确认后%s ×%d 扔掉了" % [name, count])
	farm._close_modal()
	view._process(0.0)
	check(view.visible and int(farm.session.mine_status().floor) == 1, "背包关上，矿层面板回来，人还在第 1 层")
	view._press("leave")


## 钓竿、饵、浮漂钓具（2026-11-11 主管定）：拿哪根竿都能抛；背包里选中饵有“挂上这个饵”，选中钓具有“装上这个钓具”；
## 抛竿发给会话的参数跟着挑的走（自动、指定、不用）。
func _right_buttons() -> Array:
	var out := []
	var stack := [farm.modal_body]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if n is Button: out.append(n)
	return out

func _press_button(label: String) -> bool:
	for b in _right_buttons():
		if str(b.text) == label:
			b.pressed.emit()
			return true
	return false

func _slot_of(id: String) -> int:
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	for i in slots.size():
		if slots[i] != null and str(slots[i].id) == id: return i
	return -1

func test_fishing_gear() -> void:
	# 钓竿卡片（2026-11-12 用户定）：背包里点竿出“搭配饵、钓具与竿饰”，卡片里点空格挑东西装上、点装着的取下；抛竿带手里那根竿。
	var Names = load("res://runtime/item_names.gd")
	var rod: String = Names.id("和竿")
	var carbon: String = Names.id("碳素竿")
	var fly: String = Names.id("毛钩")
	var sinker: String = Names.id("铅坠")
	farm._close_modal()
	var held_before = farm.held_id
	check(farm._is_rod("rod") and not farm._is_rod("hoe") and not farm._is_rod(""), "竹竿是钓竿，锄头不是")
	farm.held_id = "rod"
	check(farm._cast_args("pond") == {"site_id": "pond", "bait": false, "rod": "rod"}, "抛竿带上手里拿的竹竿")
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game["backpack"] = 3
	for id in [rod, fly, sinker, carbon]: doc.state.slots.append({"id": id, "quantity": 2 if id == fly or id == sinker else 1, "quality": 0})
	var c = s._ledger()
	check(c.load_json(JSON.stringify(doc)).get("ok", false), "给和竿、碳素竿、毛钩、铅坠")
	s.ledger = c
	farm._sync_view(true)
	check(farm._is_rod(rod) and farm._is_rod(carbon), "和竿、碳素竿也是钓竿")
	# 背包里选中和竿：有打开钓竿卡片的入口
	farm.bag_pick = _slot_of(rod)
	farm.show_inventory()
	check(_right_buttons().any(func(b): return str(b.text) == "搭配饵、钓具与竿饰"), "选中和竿有“搭配饵、钓具与竿饰”")
	check(_press_button("搭配饵、钓具与竿饰") and farm.modal_kind == "rod_card", "点了打开钓竿卡片")
	var slots = farm.modal_body.find_child("rod_slots", true, false)
	check(slots != null and slots.get_child_count() == 1, "和竿卡片只有饵一格")
	# 点空的饵格：列出背包里的毛钩，点了整摞挂上
	farm.show_rod_card(rod, "bait")
	var pick: Array = farm.modal_body.find_children("*", "Button", true, false).filter(func(b): return str(b.text).begins_with("毛钩"))
	check(pick.size() == 1, "点空的饵格列出背包里的毛钩")
	if pick.size() == 1: pick[0].pressed.emit()
	check(int(farm.state.fishing_gear.rods[rod].get("bait", {}).get("count", 0)) == 2 and s._quantity(fly) == 0, "点了毛钩：整摞挂到和竿上")
	farm.held_id = rod
	check(farm._cast_args("pond") == {"site_id": "pond", "bait": false, "rod": rod}, "拿着和竿抛竿带上和竿")
	# 点装着的格子取下
	var cell = farm.modal_body.find_child("slot_bait", true, false)
	if cell != null: cell = cell.find_child("cell", true, false)
	check(cell != null, "卡片上有饵格")
	if cell != null: cell.pressed.emit()
	check(not farm.state.fishing_gear.rods[rod].has("bait") and s._quantity(fly) == 2, "点装着的格子：毛钩取下回背包")
	# 碳素竿三格，装上铅坠
	farm.show_rod_card(carbon)
	slots = farm.modal_body.find_child("rod_slots", true, false)
	check(slots != null and slots.get_child_count() == 3, "碳素竿卡片三格：饵、浮漂钓具、竿饰")
	farm._rod_equip(carbon, "tackle", sinker)
	check(str(farm.state.fishing_gear.rods[carbon].get("tackle", {}).get("id", "")) == sinker and s._quantity(sinker) == 1, "碳素竿装上一个铅坠")
	# 背包里选中毛钩：只写怎么装，不再有 11-11 的“挂上这个饵”
	farm._close_modal()
	farm.bag_pick = _slot_of(fly)
	farm.show_inventory()
	check(not _right_buttons().any(func(b): return str(b.text) == "挂上这个饵"), "背包里不再有“挂上这个饵”")
	farm.held_id = held_before
	farm._close_modal()


func test_wild_sprites() -> void:
	# 全是单棵的树（一格一棵），每棵都对得上画面。2026-11-12 潮音滩加了成片的防风松林（成片的按交错行摆、不是每格一棵，同蝉时雨森林），改用地藏小路
	var area := "jizo_path"
	var sprites: Dictionary = farm._wild_sprites_of(area)
	# 2026-11-13 野外图的能砍树改成小片、几排（tools/art/map_grid/wild_wood.py），成片的按交错行摆、不是每格一棵：查大部分对得上
	check(sprites.size() >= World.trees(area).size() * 0.6 and sprites.size() > 0, "地藏小路能砍的树大部分对得上地图里画的那棵：%d / %d" % [sprites.size(), World.trees(area).size()])
	check(farm._wild_sprites_of("shionone_beach").size() >= 3, "潮音滩零星的松树对得上")
	check(farm._wild_sprites_of("cicada_forest").size() > 100, "蝉时雨森林林子边上有一批对得上")
	var index: int = sprites.keys()[0]
	var key := "%s|%d" % [area, index]
	var tree: Sprite2D = sprites[index]
	var cell := Vector2(World.trees(area)[index][0], World.trees(area)[index][1])
	# 2026-11-15：芽、小苗、小树画这种树自己当季的阶段图（assets/map_world/<季节>/wildtree_<树种>_<阶段>.png，没种过的按 World.wood 的树种），
	# 地图上那棵大树不画、不再缩到 0.4、0.7；芽也不再借果树的芽图。
	var species := str(World.wood(area)[index])
	var stage_art := func(kind: String, stage: String, season: String) -> String:
		return "res://assets/map_world/%s/wildtree_%s_%s.png" % [season, Map.WILD_SPECIES[kind].art, stage]
	var season: String = farm._art_season()
	# 2026-11-15 树桩也画这种树自己当季的树桩图（wildtree_<树种>_stump.png），原来全借樱桃树桩 WILD_STUMP_ART
	var k: float = farm.Ruler.tree_scale(tree.texture)
	var cases := {"tree": [true, k, "", false], "stump": [false, k, stage_art.call(species, "stump", season), false], "empty": [false, k, "", true],
		"sprout": [false, k, stage_art.call(species, "sprout", season), true], "sapling": [false, k, stage_art.call(species, "sapling", season), false],
		"young": [false, k, stage_art.call(species, "young", season), false]}
	for stage in cases:
		var want: Array = cases[stage]
		farm.state["wild"] = {} if stage == "tree" else {key: {"stage": stage, "hits": 0}}
		farm._sync_wild()
		var mark = farm.wild_marks.get(key)
		var shown := "" if not is_instance_valid(mark) or not mark.visible else str(mark.get_meta("art", ""))
		check(tree.visible == want[0] and absf(tree.scale.x - float(want[1])) < 0.001, "%s：树%s，缩放 %.3f" % [stage, "画" if want[0] else "不画", tree.scale.x])
		check(shown == want[2], "%s：另画的是「%s」" % [stage, shown])
		check(farm.open_trees.has(key) == want[3], "%s：那一格%s" % [stage, "能走" if want[3] else "挡路"])
		check(World.walkable(area, cell, {}, [], farm.open_trees) == want[3], "%s：界面按这个算挡路" % stage)
		if not stage in ["sprout", "sapling", "young"] or not is_instance_valid(mark) or mark.texture == null: continue
		# 阶段图：按同种成熟树的比例画、图里的树根（MapObject.root_of，2026-11-15）对着那棵树的脚底；小苗、小树随风摆、人走到后面变淡，芽不摆
		check(mark.texture.resource_path == want[2] and mark.scale.is_equal_approx(Vector2.ONE*k) and mark.position == tree.position
			and mark.offset == -MapObject.root_of(mark.texture), "%s：阶段图的树根画在树脚上、与成熟树同比例" % stage)
		check((mark.material != null) == (stage != "sprout"), "%s：%s" % [stage, "芽不摆" if stage == "sprout" else "随风摆"])
		var fade: Array = farm._wild_mark_fades.get(key, [])
		check(not fade.is_empty() and fade[0] == mark and farm.tile_occluders.get(area, []).has(fade) and (fade[1].size != Vector2.ZERO) == (stage != "sprout"),
			"%s：%s" % [stage, "芽不变淡" if stage == "sprout" else "人走到后面会变淡"])
	# 种下的是别的树：画种的那种树的阶段图
	var other := "maple" if species != "maple" else "birch"
	farm.state["wild"] = {key: {"stage": "young", "hits": 0, "species": other}}
	farm._sync_wild()
	check(str(farm.wild_marks[key].get_meta("art", "")) == stage_art.call(other, "young", season), "种下的%s：画%s的小树" % [other, other])
	# 换季：跟着换当季的图
	var was = farm.state.get("season", "spring")
	farm.state["season"] = "winter" if season != "winter" else "summer"
	farm._sync_wild()
	check(farm.wild_marks[key].texture.resource_path == stage_art.call(other, "young", farm.state["season"]), "换季后换成%s的小树图" % farm.state["season"])
	farm.state["season"] = was
	farm.state["wild"] = {}
	farm._sync_wild()
	check(tree.visible and not farm.wild_marks[key].visible, "长回大树：画地图上的树，阶段图收起")
	var source := FileAccess.get_file_as_string("res://ui/clear_farm/farm.gd")
	check(not source.contains("WILD_STAGE_SCALE") and not source.contains("ftree_01_stages_1_map_sprout"), "不再缩小大树当小苗、不再借果树的芽")


## 开局农场的树苗（2026-11-15）：按格子挑一种野树，画它当季的小苗图（不再是 standard_v1/sapling 旧图），换季跟着换；规则照旧（任何工具一下除掉）。
func test_farm_saplings() -> void:
	var saplings := []
	for tile in farm.obstacle_props:
		var p = farm.obstacle_props[tile]
		if is_instance_valid(p) and p.kind == "sapling": saplings.append([tile, p])
	check(saplings.size() >= 10, "开局农场有树苗：%d 棵" % saplings.size())
	var kinds := {}
	var season: String = farm._art_season()
	for pair in saplings:
		var tile: Vector2i = pair[0]
		var p = pair[1]
		var kind: String = farm._farm_sapling_species(tile)
		kinds[kind] = true
		var want := "res://assets/map_world/%s/wildtree_%s_sapling.png" % [season, Map.WILD_SPECIES[kind].art]
		var ok: bool = p.texture != null and p.texture.resource_path == want and str(p.get_meta("sapling_species", "")) == kind
		check(ok, "格 %s 的树苗画%s的小苗：%s" % [tile, kind, p.texture.resource_path if p.texture != null else "没图"])
		if not ok: break
		check(p.anchor == Vector2(p.texture.get_width() / 2.0, p.texture.get_height() - 1.0) / 4.0 and p.position == Map.tile_center(tile), "格 %s 的树苗脚底在格子中心" % tile)
	check(kinds.size() >= 6, "树苗按格子分成好几种野树：%d 种" % kinds.size())
	check(Map.OBSTACLES.sapling.tools == ["axe"] and int(Map.OBSTACLES.sapling.durability) == 1, "树苗只能斧头、一下除掉（2026-11-16 用户定）")
	# 换季（界面同步视图时季节变了）：跟着换当季的小苗图
	var was = farm.state.get("season", "spring")
	var to := "winter" if was != "winter" else "summer"
	farm._sync_prev_season = was
	farm.state["season"] = to
	farm._sync_view_apply_a()
	var p0 = saplings[0][1]
	check(p0.texture.resource_path == "res://assets/map_world/%s/wildtree_%s_sapling.png" % [to, Map.WILD_SPECIES[farm._farm_sapling_species(saplings[0][0])].art], "换季后树苗换成%s的图" % to)
	farm._sync_prev_season = to
	farm.state["season"] = was
	farm._sync_view_apply_a()
	check(p0.texture.resource_path.contains("/%s/" % was), "换回来")


## 浅滩找虫点（2026-11-15）：画总表的新图 shallow_pool，不再画程序水纹；落在桥面、栈道（能走的水格）上的照旧画水纹。
func test_shallow_spot() -> void:
	var WorldObjects = load("res://runtime/world_objects.gd")
	check(WorldObjects.art("shallow", farm.catalog.assets) == ["shallow_pool"] and farm.catalog.texture("shallow_pool") != null, "浅滩点画 shallow_pool")
	var spot := {}
	var land := 0
	for s in farm.state.get("search_spots", []):
		if str(s.kind) != "shallow": continue
		if farm._shallow_pool_here(s): land += 1
		if spot.is_empty() and s.get("available", false): spot = s
	check(not spot.is_empty() and is_instance_valid(farm.spot_nodes.get(str(spot.get("id", "")))), "今天地图上有浅滩点，节点在")
	check(land > 0, "今天有岸上的浅滩点（画新图）：%d 处" % land)
	# 青叶峡的桥面（能走、脚下是河）：不画一汪水在木板上
	check(World.walkable("aoba_gorge", Vector2(776, 712)) and not farm._shallow_pool_here({"area": "aoba_gorge", "x": 776, "y": 712}), "桥面上的浅滩点照旧画水纹")


## 野树的地面影子跟着阶段走（2026-11-15）：砍光不画，树桩、芽、小苗、小树画比大树小的影子，长回大树恢复原样。
func test_wild_shadows() -> void:
	var area := "jizo_path"
	farm._wild_sprites_of(area)
	farm.state["wild"] = {}
	farm._sync_wild()
	var slots: Dictionary = farm._wild_shadow_slots.get(area, {})
	check(not slots.is_empty(), "地藏小路朝南那排的树认得出各自的影子：%d 棵" % slots.size())
	if slots.is_empty(): return
	var index: int = slots.keys()[0]
	var key := "%s|%d" % [area, index]
	var shade = farm.tile_maps[area].get_node("阴影/美术_影子")
	var i: int = slots[index][0]
	var orig: Vector4 = slots[index][1]
	for stage in ["empty", "stump", "sprout", "sapling", "young", "tree"]:
		farm.state["wild"] = {} if stage == "tree" else {key: {"stage": stage, "hits": 0}}
		farm._sync_wild()
		var s: Vector4 = shade.shapes[i]
		var a: float = shade.alphas[i]
		if stage == "empty": check(a == 0.0, "砍光：那块影子不画")
		elif stage == "tree": check(s == orig and is_equal_approx(a, float(slots[index][2])), "长回大树：影子恢复原样")
		else: check(a > 0.0 and s.z < orig.z and s.w <= orig.w and absf(s.x - orig.x) < 1.0, "%s：影子在树脚、比大树小（半宽 %.1f < %.1f）" % [stage, s.z, orig.z])
	farm.state["wild"] = {}
	farm._sync_wild()


## 花瓣、落叶从树冠里实际有叶子的地方出来（2026-11-16 用户：樱花瓣从树顶上方的空中冒出来），出生时淡入。
func test_petals_from_canopy() -> void:
	var Env = load("res://tools/art/map_format/map_env.gd")
	var trees := 0
	var bad := []
	for id in farm.tile_maps:
		var amb: Node = farm.tile_maps[id].get_node_or_null("动静")
		if amb == null: continue
		for tr in amb._trees:
			trees += 1
			var pts: Array = tr[3]
			if pts.is_empty(): bad.append("%s %s 没取到树冠点" % [id, tr[2]]); continue
			for q in pts:
				if (q as Vector2).y >= float(tr[1]) - 4.0: bad.append("%s %s 有出生点在树根以下" % [id, tr[2]]); break
	check(trees > 0 and bad.is_empty(), "会落叶落花的树都从树冠里取出生点（%d 棵）：%s" % [trees, str(bad.slice(0, 5))])
	for id in farm.tile_maps:
		var amb: Node = farm.tile_maps[id].get_node_or_null("动静")
		if amb == null or amb._trees.is_empty(): continue
		var tr: Array = amb._trees[0]
		amb._trees_now = [[tr[0], tr[1], [0], 0.0, tr[3]]]
		amb._trees_season = Env.season
		amb._petals.clear()
		var near: Rect2 = (tr[0] as Rect2).grow(40.0)
		amb._spawn(near, 0.1)
		var ok: bool = not amb._petals.is_empty() and float(amb._petals[0].age) == 0.0 and (tr[3] as Array).any(func(q): return (q as Vector2).distance_to(amb._petals[0].p) <= 2.2)
		check(ok, "%s 新冒的花瓣在树冠点上、从 0 开始淡入" % id)
		amb._petals.clear()
		break

## 用实际绘制入口的尺寸和素材可见区域，对照户外比例表，等比装框只要求先触框的一边达标。
func _fits(shown: Vector2, target: Vector2, label: String) -> void:
	var ratio := shown / target
	check(shown.x > 0 and shown.y > 0 and absf(maxf(ratio.x,ratio.y)-1.0) <= float(farm.Ruler.TABLE.data.tolerance),label+" "+str(shown))

func test_outdoor_scale() -> void:
	var ruler = farm.Ruler
	var small: Vector2 = ruler.frame_tiles("small")
	var types := {}
	for prop in farm.obstacle_props.values():
		if prop.kind in ["weeds","rock","pebble"]:
			_fits(Vector2(ruler.bounds(prop.texture).size)*prop.scale/4.0,small,str(prop.kind))
			types["weed" if prop.kind=="weeds" else "stone"] = true
	check(types.size()==2,"开局野草和小石头都有实物")
	for art_id in farm.catalog.assets:
		if not (str(art_id).begins_with("pebble") or str(art_id).begins_with("weeds")): continue
		var prop = farm._make_prop("rock" if str(art_id).begins_with("pebble") else "weeds",Vector2.ZERO,art_id)
		_fits(Vector2(ruler.bounds(prop.texture).size)*prop.scale/4.0,small,art_id)
		prop.free()
	var catalog: Dictionary = farm.Config.Catalog.doc()
	var found := 0
	for e in catalog.items.values():
		if e.get("cls")!="forage" or not e.has("forage"): continue
		var v: Dictionary = farm.art.visual_cached(farm.Config.Catalog.content_id(str(e.rid)),{"usage":"map","season":"spring"})
		var extent := Vector2(ruler.bounds(v.texture).size)
		_fits(extent * Vector2(v.display_size) / Vector2(v.canvas_px) * ruler.small_variant(v),small,str(e.name))
		found += 1
	check(found>0,"已检查野菜实际地图图")
	for item in ["wood","stone","fiber"]:
		var v: Dictionary = farm._art_visual(farm._art_id("item",item),{"usage":"icon"})
		check(v.get("texture") is Texture2D,"掉落图 "+item)
		_fits(farm._drop_size(v.get("texture")),small,item)
	for species in ["chicken","cat","dog"]:
		var a: Dictionary = farm.CreatureArt.animal(species) if species=="chicken" else farm.CreatureArt.pet(species)
		var target: Vector2 = ruler.frame_tiles("chicken" if species=="chicken" else "pet")
		for kind in ["walk","act"]:
			var cell := Vector2i(a[kind+"_cell"])
			for row in a[kind].get_height()/cell.y:
				for col in a[kind].get_width()/cell.x:
					var size: Vector2 = farm.CreatureArt.cell_size(a,kind,col,row)
					_fits(size,target,"%s %s %d,%d"%[species,kind,col,row])
					var src := Vector2(ruler.bounds(a[kind],Rect2i(Vector2i(col,row)*cell,cell)).size)
					check(is_equal_approx(size.aspect(),src.aspect()),"动物整帧等比")
					check(is_equal_approx(farm.CreatureArt.footprint(Vector2.ZERO,size).size.x,size.x),"脚下碰撞与画面同宽")
	var target_h := float(ruler.TABLE.data.tree_height_tiles)
	for area in farm.tile_maps:
		for tree in farm.area_roots[area].get_children():
			if tree.get_script()!=MapObject or not str(tree.item_id).begins_with("wild_tree_"): continue
			var h: float = ruler.bounds(tree.texture).size.y * float(tree.scale.y) / ruler.TILE
			check(absf(h/target_h-1.0)<=float(ruler.TABLE.data.tolerance),"%s/%s 高 %.2f 格"%[area,tree.name,h])
	var moves: Dictionary = preload("res://config/wild_tree_positions.json").data
	for area in moves:
		var trees := {}
		for tree in farm.area_roots[area].get_children():
			if tree.get_script()==MapObject and str(tree.item_id).begins_with("wild_tree_"):
				trees[Vector2i(tree.position)] = tree
		for old in moves[area]:
			var xy := str(old).split(",")
			var original_cell := Vector2i(floori(float(xy[0])/ruler.TILE),floori((float(xy[1])-1)/ruler.TILE))
			var at: Array = moves[area][old]
			var tree = trees.get(Vector2i(at[0],at[1]))
			check(tree!=null and tree.foot_cell()==original_cell,"%s/%s 调整后的树仍在原碰撞格"%[area,old])
	var heights := []
	for prop in farm.obstacle_props.values():
		if not farm.FARM_TREE_ART.has(prop.kind): continue
		var height: float = ruler.bounds(prop.texture).size.y * prop.scale.y / 4.0 / ruler.TILE
		heights.append(height)
		check(absf(height/target_h-1.0)<=float(ruler.TABLE.data.tolerance),"开局野树高度 "+str(height))
	check(not heights.is_empty(),"农场开局可砍树")
	var box = preload("res://ui/clear_farm/insect_box_view.gd").new()
	box.farm = farm
	var grades := {}
	for e in catalog.items.values():
		if not e.has("insect"): continue
		var grade := str(e.insect.size)
		if grades.has(grade) and str(e.name)!="盲蛛": continue
		var bug: Node2D = box._bug_node(str(e.name),{})
		var nominal := float(ruler.TABLE.data.box_body_px) * float(ruler.TABLE.data.box_grades[grade])
		if bug.has_method("body_length"):
			var actual: float = bug.body_length()*bug.scale.x/box.InsectFit.factor(bug)
			check(absf(actual/nominal-1.0)<=float(ruler.TABLE.data.tolerance),"%s %s 身长校正前 %.2f"%[e.name,grade,actual])
		else: check(false,"缺少骨架 "+str(e.name))
		grades[grade] = true
		bug.free()
	check(grades.size()==ruler.TABLE.data.box_grades.size(),"虫箱覆盖所有档")
	box.free()

func _fits_model(shown: Vector2, target: Vector2, label: String) -> void:
	_fits(shown,target,label)
	var ratio := shown / target
	var largest := maxf(ratio.x,ratio.y)
	var smallest := minf(ratio.x,ratio.y)
	var tolerance := float(farm.Ruler.TABLE.data.tolerance) + 0.00001
	if largest > 0 and (largest-smallest)/(largest+smallest) <= tolerance:
		check(smallest >= 1.0-tolerance and largest <= 1.0+tolerance,"型号宽高同时达标 "+label)

func test_remaining_scale() -> void:
	var ruler = farm.Ruler
	var seen := {}
	# 近似型号可以让宽高同时达标；长方形原图确实装不满时保持原比例。
	for extent in [Vector2(90,100),Vector2(100,90),Vector2(100,100)]:
		var actual: Vector2 = extent * ruler.fit_model(extent,Vector2.ONE)
		check(absf(actual.x-1.0)<=0.08 and absf(actual.y-1.0)<=0.08,"型号两边都在容差内 "+str(extent))
	check(is_equal_approx(ruler.fit_model(Vector2(60,90),Vector2(1,2)),1.0/60.0),"稻草人全图保持原比例")
	var previous_machines: Array = farm.state.machines
	var previous_trees: Array = farm.state.trees
	var tile := Vector2i(29,26)
	var plot: String = Map.plot_id(tile)
	farm.state.machines=[{"plot_id":plot,"device":"sprinkler","content_id":farm.session.item_content_id("sprinkler"),"busy":false,"ready":false}]
	farm.state.trees=[{"plot":"orchard_01","species":"persimmon","growth":10,"growth_days":10,"fruit":0}]
	farm._sync_machines()
	farm._sync_fruit_nodes()
	var base: Rect2 = farm._machine_bases[tile]
	check(base.size.x<=16*0.8*1.08 and farm._placed_blocks(base.get_center()) and not farm._placed_blocks(base.end+Vector2.ONE),"洒水器第一次绘制前脚底已经挡路，旁边能走")
	var trunk: Rect2 = farm._fruit_bases[Map.fruit_tile("orchard_01")]
	check(farm._placed_blocks(trunk.get_center()) and not farm._placed_blocks(trunk.get_center()-Vector2(0,28)),"成树只挡树干基部")
	farm.state.machines=previous_machines
	farm.state.trees=previous_trees
	farm._sync_machines()
	farm._sync_fruit_nodes()
	check(not farm._machine_bases.has(tile),"收回设备也收回碰撞")
	var fixtures := {}
	for area in farm.tile_maps:
		for obj in farm.area_roots[area].get_children():
			if obj.get_script()!=MapObject or obj.texture==null: continue
			var model := str(MapObject.FIXTURE_MODELS.get(obj.texture.resource_path.get_file().get_basename(),""))
			if model=="": continue
			_fits_model(Vector2(ruler.bounds(obj.texture).size)*obj.scale,ruler.frame_tiles(model),str(area)+" "+model)
			fixtures[model]=true
	for model in ["board","sign","streetlight","stone_lantern"]: check(fixtures.has(model),"地图上有代表实物 "+model)
	for entry in farm.Config.Catalog.doc().items.values():
		if entry.get("cls")=="insect" and entry.has("map"):
			var grade: String = entry.insect.size
			var shown: Array = farm._insect_map_visual(entry.name)
			var v: Dictionary = shown[0]
			check(v.get("texture") != null,"地图虫有可用纹理 "+entry.name)
			if not v.has("texture"): continue
			var extent := Vector2(ruler.bounds(v.texture,Rect2i(Vector2i.ZERO,Vector2i(v.canvas_px))).size)
			_fits(extent*Vector2(v.display_size)/Vector2(v.canvas_px)*float(shown[1]),Vector2.ONE*16*float(ruler.TABLE.data.map_insect_tiles[grade]),entry.name)
			seen[grade] = true
		var model: String = ruler.device_model(farm.Config.Catalog.key_of(str(entry.rid)))
		if model=="": continue
		var id: String = farm.Config.Catalog.content_id(str(entry.rid))
		var visual: Dictionary = farm.art.visual_cached(id,{"usage":"map","season":"spring"})
		if not visual.get("texture") is Texture2D: continue
		var extent := Vector2(ruler.bounds(visual.texture).size)*Vector2(visual.display_size)/Vector2(visual.canvas_px)
		_fits_model(extent*ruler.variant_scale(visual,ruler.frame_tiles(model)),ruler.frame_tiles(model),str(entry.name))
	check(seen.size()==5,"地图游虫覆盖五档")
	for grown in [0.0,0.4,0.7,1.0]:
		var model: String = ["sprout","sapling","young","mature"][[0.0,0.4,0.7,1.0].find(grown)]
		for season in ["spring","summer","autumn","winter"]:
			var tex: Texture2D = farm.CreatureArt.tree_texture("persimmon",grown,season)
			_fits_model(Vector2(ruler.bounds(tex).size)*farm.CreatureArt.tree_pixel_scale(tex,grown),ruler.frame_tiles(model),model+" "+season)
	for pair in [["twig","twig_1","small"],["grass","grass","small"],["driftwood","driftwood","small"],
			["big_stump","stump","obstacle"],["boulder","boulder_big","obstacle"],["thunder_log","thunder_log","log_obstacle"],["nook_chest","old_chest_closed","nook_chest"]]:
		var prop = farm._make_prop(pair[0],Vector2.ZERO,pair[1])
		var shown := Vector2(ruler.bounds(prop.texture).size)*Vector2(prop.scale)/4.0
		if pair[0]=="grass": _fits(shown,ruler.frame_tiles(pair[2]),pair[0])
		else: _fits_model(shown,ruler.frame_tiles(pair[2]),pair[0])
		prop.free()

func test_moving_parts_and_market() -> void:
	const Env = preload("res://tools/art/map_format/map_env.gd")
	const Ambience = preload("res://tools/art/map_format/map_ambience.gd")
	var prev_reduced := Env.reduced
	var prev_minute := Env.minute
	var prev_wind := Env.wind
	Env.reduced = false
	Env.wind = 2.0
	var seen_parts := {}
	for sc_name in ["shop_street", "furinkoji", "tadokoro_ranch", "misake", "sakurazaka"]:
		var map_node: Node2D = farm.tile_maps[sc_name]
		var was_vis := map_node.visible
		map_node.visible = true
		var amb = null
		for ch in map_node.get_children():
			if ch.get_script() == Ambience:
				amb = ch
				break
		check(amb != null, sc_name + " 已挂载 MapAmbience")
		if amb != null:
			if sc_name == "shop_street":
				check(amb._clock_hours.size() == 1 and amb._clock_minutes.size() == 1, "商店街钟楼扫描到时针分针")
				var h_hand: Sprite2D = amb._clock_hours[0]
				var m_hand: Sprite2D = amb._clock_minutes[0]
				Env.minute = 540
				amb._move_props(Rect2(-10000, -10000, 20000, 20000), 0.25)
				check(is_equal_approx(h_hand.rotation, 0.75 * TAU) and is_equal_approx(fmod(m_hand.rotation, TAU), 0.0), "09:00 时针指向9点分针指向12点")
				Env.minute = 195
				amb._move_props(Rect2(-10000, -10000, 20000, 20000), 0.25)
				check(is_equal_approx(h_hand.rotation, (195.0 / 720.0) * TAU) and is_equal_approx(m_hand.rotation, 0.25 * TAU), "03:15 时针和分针角度准确")
			amb._t = 0.0
			amb._move_props(Rect2(-10000, -10000, 20000, 20000), 0.25)
			amb._t = 0.9
			var spin_before: float = float(amb._spinners[0][0].rotation) if not amb._spinners.is_empty() else 0.0
			amb._move_props(Rect2(-10000, -10000, 20000, 20000), 0.25)
			if not amb._spinners.is_empty():
				check(not is_equal_approx(float(amb._spinners[0][0].rotation), spin_before), sc_name + " 水车/风车轮转动")
				seen_parts[sc_name + "_spinner"] = true
			if not amb._pendulums.is_empty():
				var pnode: Node2D = amb._pendulums[0].node
				check(not is_equal_approx(pnode.rotation, 0.0), sc_name + " 摆动动件随风摆动")
				seen_parts[sc_name + "_pendulum"] = true
			if not amb._banners.is_empty():
				var bnode: Node2D = amb._banners[0].node
				check(absf(bnode.rotation) > 0.001 or absf(bnode.skew) > 0.001, sc_name + " 旗帜/染布随风飘动")
				seen_parts[sc_name + "_banner"] = true
			if not amb._water_spouts.is_empty():
				var ws: Dictionary = amb._water_spouts[0]
				var wnode: Node2D = ws.node
				check(wnode.scale != ws.base_scale or not is_equal_approx(wnode.modulate.a, 1.0), sc_name + " 水流动件脉动")
				seen_parts[sc_name + "_water"] = true
			if not amb._spinners.is_empty() or not amb._pendulums.is_empty() or not amb._water_spouts.is_empty():
				Env.reduced = true
				var p_rot: float = float(amb._pendulums[0].node.rotation) if not amb._pendulums.is_empty() else 0.0
				var s_rot: float = float(amb._spinners[0][0].rotation) if not amb._spinners.is_empty() else 0.0
				amb._t = 2.1
				amb._move_props(Rect2(-10000, -10000, 20000, 20000), 0.25)
				if not amb._pendulums.is_empty(): check(is_equal_approx(float(amb._pendulums[0].node.rotation), p_rot), sc_name + " 减少动态停住摆动")
				if not amb._spinners.is_empty(): check(is_equal_approx(float(amb._spinners[0][0].rotation), s_rot), sc_name + " 减少动态停住转动")
				if not amb._water_spouts.is_empty(): check(amb._water_spouts[0].node.scale == amb._water_spouts[0].base_scale, sc_name + " 减少动态水流复位")
				Env.reduced = false
		map_node.visible = was_vis
	check(seen_parts.has("shop_street_pendulum") and seen_parts.has("shop_street_banner") and seen_parts.has("shop_street_water"), "商店街三类动件全命中")
	check(seen_parts.has("furinkoji_pendulum") and seen_parts.has("furinkoji_banner"), "风铃小路风铃与染布全命中")
	check(seen_parts.has("tadokoro_ranch_spinner") and seen_parts.has("tadokoro_ranch_pendulum") and seen_parts.has("tadokoro_ranch_water"), "田所牧场水车挂牌水槽全命中")
	check(seen_parts.has("misake_water") and seen_parts.has("sakurazaka_pendulum"), "神酒与樱坂动件命中")
	Env.reduced = prev_reduced
	Env.minute = prev_minute
	Env.wind = prev_wind
	var market: Node2D = farm.tile_maps["shop_street"].get_node("摆设/早市")
	var prev_area: String = farm.area
	var prev_pos: Vector2 = farm.player.position
	var prev_merchants = farm.state.get("merchants", [])
	farm.area = "shop_street"
	farm.player.position = Vector2(928, 753.6)
	farm.state["merchants"] = [{"id": "saturday_market", "open": false, "locked_reason": "need_weather"}]
	farm._sync_shop_street_market()
	check(not market.visible and farm._walkable(Vector2(893, 710)), "早市未开时隐藏且摊位可走")
	farm.state["merchants"] = [{"id": "saturday_market", "open": true, "locked_reason": ""}]
	farm._sync_shop_street_market()
	check(market.visible and not farm._walkable(Vector2(893, 710)) and not farm._walkable(Vector2(963, 768)) and farm._walkable(Vector2(928, 753.6)), "周六早市开市时显身并挡住摊位，站位仍可走")
	farm.state["merchants"] = [{"id": "saturday_market", "open": false, "locked_reason": ""}]
	farm._sync_shop_street_market()
	check(not market.visible and farm._walkable(Vector2(893, 710)), "早市收摊后重新隐藏并放行")
	farm.area = prev_area
	farm.player.position = prev_pos
	farm.state["merchants"] = prev_merchants
	farm._sync_view(true)

	# 第二批户外动画与夜光（2026-12-01）：瀑布/洞穴瀑布/蒸汽序列帧、广场彩旗随风、夜/洞光效、出货箱盖靠近掀开
	Env.reduced = false
	Env.wind = 2.0
	for sc_name in ["aoba_gorge", "underground_stream", "cloud_onsen", "bus_stop", "star_crater", "bamboo_grove", "cicada_forest", "farm"]:
		var map_node: Node2D = farm.tile_maps[sc_name]
		var amb = null
		for ch in map_node.get_children():
			if ch.get_script() == Ambience:
				amb = ch
				break
		check(amb != null, sc_name + " Phase2 已挂载 MapAmbience")
		if amb == null: continue
		amb._t = 0.0
		Env.minute = 720
		amb._move_props(Rect2(-10000, -10000, 20000, 20000), 0.25)
		amb._t = 1.4
		Env.minute = 1200
		amb._move_props(Rect2(-10000, -10000, 20000, 20000), 0.25)
		if sc_name in ["aoba_gorge", "underground_stream", "cloud_onsen"]:
			check(not amb._strip_anims.is_empty(), sc_name + " 扫描到序列帧动件")
			if not amb._strip_anims.is_empty():
				var st: Dictionary = amb._strip_anims[0]
				check(int(st.node.frame) >= 0 and int(st.count) == 12, sc_name + " 序列帧为 12 帧且可播放")
		if sc_name == "bus_stop":
			check(amb._sway_buntings.size() == 2 and not is_equal_approx(float(amb._sway_buntings[0].node.skew), 0.0), "公交站两串彩旗随风飘动")
		if sc_name in ["star_crater", "bamboo_grove", "cicada_forest"]:
			check(not amb._glow_nodes.is_empty() and amb._glow_nodes[0].node.visible, sc_name + " 入夜亮光")
			Env.minute = 720
			amb._move_props(Rect2(-10000, -10000, 20000, 20000), 0.25)
			if sc_name == "star_crater": check(amb._glow_nodes[0].node.visible, "陨石白天微光可见")
			else: check(not amb._glow_nodes[0].node.visible, sc_name + " 白天关灯")
		if sc_name == "underground_stream":
			check(amb._glow_nodes.size() >= 8 and amb._glow_nodes[0].node.visible, "伏流洞水晶、蘑菇与天光常亮微闪")
		if sc_name == "farm":
			check(amb._bin_lids.size() == 1, "农场出货箱盖子挂载成功")
			if not amb._bin_lids.is_empty():
				var lid: Sprite2D = amb._bin_lids[0].node
				var bin_pos: Vector2 = (lid.get_parent() as Node2D).position
				var prev_ep := Env.player
				Env.player = bin_pos + Vector2(180, 0)
				amb._move_props(Rect2(-10000, -10000, 20000, 20000), 1.0)
				check(not lid.visible, "远离出货箱时盖子合上")
				Env.player = bin_pos + Vector2(0, 16)
				amb._move_props(Rect2(-10000, -10000, 20000, 20000), 1.0)
				check(lid.visible, "走近出货箱时盖子掀开")
				Env.player = prev_ep
		Env.reduced = true
		amb._move_props(Rect2(-10000, -10000, 20000, 20000), 0.25)
		if not amb._strip_anims.is_empty(): check(int(amb._strip_anims[0].node.frame) == 0, sc_name + " 减少动态序列帧停在第 0 帧")
		Env.reduced = false
	Env.reduced = prev_reduced
	Env.minute = prev_minute
	Env.wind = prev_wind


## 蝉时雨森林 (57..59, 31) 动态阶段挡路与光标检查：只有 (58, 31) 按树阶段开合，(57, 31)/(59, 31) 始终可走且无砍树光标。
func test_cicada_neighbor_walk() -> void:
	var prev_area: String = farm.area
	var prev_pos: Vector2 = farm.player.position
	var prev_wild: Dictionary = farm.state.get("wild", {})
	var prev_open: Array = farm.open_trees.duplicate()
	var area := "cicada_forest"
	var c57 := Vector2(57.5, 31.5) * 16.0
	var c58 := Vector2(58.5, 31.5) * 16.0
	var c59 := Vector2(59.5, 31.5) * 16.0
	var i58 := World.tree_index_at(area, c58)
	var k58 := "%s|%d" % [area, i58]
	farm.session._area = area
	farm.area = area
	farm.player.position = c57
	for st in ["tree", "stump", "sapling", "young", "sprout", "empty"]:
		farm.state["wild"] = {} if st == "tree" else {k58: {"stage": st, "hits": 0}}
		farm.open_trees = [k58] if st in World.OPEN_TREE_STAGES else []
		farm._sync_wild()
		check(farm._walkable(c57) and farm._walkable(c59), "%s 阶段：旁边 (57, 31)/(59, 31) 在界面里都能走" % st)
		var expect58: bool = st in World.OPEN_TREE_STAGES
		check(farm._walkable(c58) == expect58, "%s 阶段：(58, 31) 界面可走=%s" % [st, str(expect58)])
		if st == "tree":
			check(CursorHint.pick(farm, c57).get("kind", "") == "" and CursorHint.pick(farm, c58).get("kind", "") == "axe", "(57, 31) 空草地不出斧头光标，(58, 31) 出斧头光标")
	farm.state["wild"] = prev_wild
	farm.open_trees = prev_open
	farm._sync_wild()
	farm.session._area = prev_area
	farm.area = prev_area
	farm.player.position = prev_pos
	farm._sync_view(true)


