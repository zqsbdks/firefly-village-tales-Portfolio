extends SceneTree
## 录一段游戏里的真实斗虫（用户 2026-11-01）：新开一局、捉一只成虫，经存档把它升到 7 级（技能多些，便于看各种手法），
## 打三场练习赛（对手是随机野虫）和一场阿虎挑战。双方都用锹形虫部件骨架表现，名字栏是真实虫种。
## 需配合 --fixed-fps 30 运行，逐帧存图后由 reports/insect_rig_20261101/make_battle_video.py 合成视频。
const Map = preload("res://runtime/clear_farm_map.gd")
const OUT = "res://reports/insect_rig_20261101/battle_frames/"
const RIG = "res://art_work/insect_parts_20261101/stag_beetle_rig.json"
## 有部件图的虫种（测试用，待用户验收）；没有的仍用锹形虫骨架代替。
const RIGS = {"锹形虫": RIG, "跳蛛": "res://art_work/insect_parts_20261101/jumping_spider_rig.json", "螳螂": "res://art_work/insect_parts_20261101/mantis_rig.json",
	"蚂蚁": "res://art_work/insect_parts_20261101/ant_rig.json", "巨脉蜻蜓": "res://art_work/insect_parts_20261101/giant_dragonfly_rig.json"}
## 展示对局：用游戏真实的斗虫核心和斗虫画面，只是指定双方虫种（同为 7 级，属性、技能按各自虫种）。
const SHOWCASE = [["锹形虫", "跳蛛"], ["锹形虫", "螳螂"], ["跳蛛", "螳螂"]]
## 体型展示（加参数 sizes）：先五种体型并排，再打几场大小悬殊的对局。
const LINEUP = [["蚂蚁", "特小"], ["跳蛛", "小"], ["螳螂", "中"], ["锹形虫", "大"], ["巨脉蜻蜓", "特大"]]
const SIZE_SHOWCASE = [["蚂蚁", "锹形虫"], ["跳蛛", "巨脉蜻蜓"], ["螳螂", "锹形虫"], ["蚂蚁", "跳蛛"]]
## 同体型对决（加参数 same）：双方按大型尺度放大显示。
const SAME_SHOWCASE = [["蚂蚁", "蚂蚁"], ["跳蛛", "跳蛛"]]
const LEVEL = 7
var farm
var frame := 0

func _initialize() -> void:
	call_deferred("run")

func goto(area: String, pos: Vector2) -> void:
	farm.session._area = area
	farm.session.set_player_position(pos)
	farm._apply_area()
	farm.player.position = pos

func record(seconds: float) -> void:
	for f in int(seconds * 30):
		farm.focused = true
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + "%04d.png" % frame)
		frame += 1

## 改存档里的等级与经验并重算校验，再从这个槽读回（与融合测试同法）。
func level_up(id: String) -> void:
	var path = farm._slot_path(3)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	print("SAVE ", path, " ", farm.session.save_game(path))
	var doc = JSON.parse_string(FileAccess.get_file_as_string(path))
	var root_state = JSON.parse_string(doc.payload)
	var bug = root_state.state.domains.game.insects.bugs[id]
	bug["xp"] = farm.session.Insects.xp_for_level(LEVEL); bug.level = LEVEL
	doc.payload = JSON.stringify(root_state); doc.checksum = doc.payload.sha256_text()
	var out = FileAccess.open(path, FileAccess.WRITE); out.store_string(JSON.stringify(doc)); out.close()
	print("LOAD ", farm._load_slot(3).get("ok", false))

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.position = Vector2i(-5000, -3000)
	root.size = Vector2i(1920, 1080)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://battle_video_" + str(Time.get_ticks_usec()) + "/"
	root.add_child(farm)
	await process_frame
	farm.focused = true
	farm.start_new_game()
	var id := ""
	for attempt in 6:
		for point in farm.state.get("capture_points", []):
			if id != "" or not point.available: continue
			goto(Map.capture_area(point.id), Map.capture_spot(point.id))
			farm.context_action()
			for bug in farm.state.get("insects", []):
				if bug.get("adult", true): id = str(bug.id)
		if id != "": break
		farm.session.command("sleep")
		farm._sync_view()
	if id == "":
		push_error("没有捉到成虫"); quit(1); return
	farm._close_modal()
	level_up(id)
	await record(1.0)
	if OS.get_cmdline_user_args().has("same"):
		for pair in SAME_SHOWCASE: await showcase(id, pair[0], pair[1])
		print("RECORDED ", frame)
		quit()
		return
	if OS.get_cmdline_user_args().has("sizes"):
		await lineup()
		for pair in SIZE_SHOWCASE: await showcase(id, pair[0], pair[1])
		print("RECORDED ", frame)
		quit()
		return
	if OS.get_cmdline_user_args().has("showcase"):
		for pair in SHOWCASE: await showcase(id, pair[0], pair[1])
		print("RECORDED ", frame)
		quit()
		return
	for trainer in ["", "", "", "ahu"]:
		if trainer == "ahu": goto("farm", Vector2(72, 568)) # 挑战要站在阿虎虫具店前（2026-11-05 商店街删了，店临时在农场西边旧村口）
		var started = farm.start_battle(id, trainer)
		print("BATTLE ", trainer, " ", started.get("ok", false), " ", started.get("error", ""), " ", started.get("result", {}).get("practice", {}))
		if not started.get("ok", false): continue
		var rival = str(farm.session.battle_arena.snapshot().actors[1].id)
		var visuals = farm.battle_canvas.content_visuals.duplicate(true)
		visuals["rigs"] = {id: RIG, rival: RIG}
		farm.battle_canvas.set_content_visuals(visuals)
		while not farm.battle_id.is_empty() and frame < 30 * 200: await record(1.0 / 30.0)
		await record(1.5)
	print("RECORDED ", frame)
	quit()

## 五种体型并排站着（同一种画法比例：与斗虫画面一样按 front 归一，再乘体型倍率）。
func lineup() -> void:
	var Rig = load("res://ui/components/insect_rig.gd")
	var layer = CanvasLayer.new(); layer.layer = 50; root.add_child(layer)
	layer.scale = Vector2.ONE * root.get_visible_rect().size.x / 1920.0 # 游戏窗口按低分辨率放大显示，按 1920 宽排版再缩回去
	var bg = ColorRect.new(); bg.color = Color("d9c99a"); bg.size = Vector2(1920, 1080); bg.z_index = -100; layer.add_child(bg)
	var font = load("res://assets/ChineseFont.ttc")
	var title = Label.new(); title.text = "斗虫体型（同等级、同一比例）"; title.position = Vector2(60, 40)
	title.add_theme_font_override("font", font); title.add_theme_font_size_override("font_size", 44); title.add_theme_color_override("font_color", Color("4a3b22"))
	layer.add_child(title)
	var rigs := []
	var xs := [190.0, 450.0, 760.0, 1130.0, 1600.0]
	for k in LINEUP.size():
		var name: String = LINEUP[k][0]
		var size = farm.session.Config.insect_size(name)
		var rig = Rig.new(); layer.add_child(rig)
		rig.setup({"rig": rig_for(name)})
		rig.scale = Vector2.ONE * 72.0 / float(rig.layout.get("front", 190.0)) * size
		rig.position = Vector2(xs[k], 560)
		rigs.append(rig)
		var tag = Label.new(); tag.text = "%s
%s（×%.2f）" % [name, LINEUP[k][1], size]
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tag.size = Vector2(300, 100); tag.position = Vector2(xs[k] - 150, 880)
		tag.add_theme_font_override("font", font); tag.add_theme_font_size_override("font_size", 34); tag.add_theme_color_override("font_color", Color("4a3b22"))
		layer.add_child(tag)
	for f in 150:
		for rig in rigs: rig.pose("idle", f / 30.0)
		await record(1.0 / 30.0)
	layer.queue_free()

func rig_for(name: String) -> String:
	var path: String = RIGS.get(name, RIG)
	return path if FileAccess.file_exists(path) else RIG

## 先按练习赛正常开打，再把对局换成指定虫种的一场（我方编号不变，结算照常）。
func showcase(id: String, mine: String, theirs: String) -> void:
	var started = farm.start_battle(id)
	if not started.get("ok", false): return
	var s = farm.session
	var me = s._rival_actor(s.InsectLife.Catalog.species_id(mine), LEVEL, "showcase", "showcase|" + mine)
	var them = s._rival_actor(s.InsectLife.Catalog.species_id(theirs), LEVEL, "showcase", "showcase|" + theirs)
	me.actor.id = id
	var arena = s.Arena.new()
	print("SHOWCASE ", mine, " vs ", theirs, " ", arena.configure(me.actor, them.actor, s.Config.arena(), int(frame) + 17))
	s.battle_arena = arena
	farm.battle_canvas.set_content_visuals({"names": {id: mine, "practice_rival": theirs}, "rigs": {id: rig_for(mine), "practice_rival": rig_for(theirs)}})
	while not farm.battle_id.is_empty() and frame < 30 * 300: await record(1.0 / 30.0)
	await record(1.5)
