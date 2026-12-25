extends SceneTree
## 主角动作加帧的演示录像（2026-11-12，美术会话）：用游戏里画主角的 ui/clear_farm/prop.gd 和打中特效 ui/components/hit_fx.gd 播，
## 节奏照 prop.gd 的帧表（advance_action），打中那一刻在 hit_point 出特效，和游戏里一样。
## 一页一个动作：上排男主角、下排女主角，从左到右朝下、朝上、朝左、朝右；锄头、斧头、镐子、浇水壶、镰刀、捕虫网、钓竿、走路、跑步、举物走路。
## 每秒 30 帧存到 .test_runs/hero_video/，再用 ffmpeg 合成 MP4（见 art_work/hero_motion_20261112/README.md）。
## 用法（开一个小窗口录完自己关）：godot --path . --position -6000,-6000 --script res://tools/art/characters/capture_hero_motion.gd
const Prop = preload("res://ui/clear_farm/prop.gd")
const HitFx = preload("res://ui/components/hit_fx.gd")
const OUT := "res://.test_runs/hero_video/"
const SIZE := Vector2i(1280, 720)
const ZOOM := 5.0
const FPS := 30.0
const DIRS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
const FX := {"hoe": "dirt", "axe": "wood", "pickaxe": "spark", "watering_can": "splash", "scythe": "grass"}
const PAGES := [["hoe", "锄头"], ["axe", "斧头"], ["pickaxe", "镐子"], ["watering_can", "浇水壶"], ["scythe", "镰刀"], ["net", "捕虫网"],
	["rod", "钓竿"], ["walk", "走路"], ["run", "跑步"], ["carry", "举着东西走路"]]
var view: SubViewport
var stage: Node2D
var title: Label
var n := 0


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	view = SubViewport.new()
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.add_child(view)
	var bg := ColorRect.new()
	bg.color = Color("b7c98a")
	bg.size = Vector2(SIZE)
	view.add_child(bg)
	title = Label.new()
	title.position = Vector2(20, 12)
	title.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("2f3a22"))
	view.add_child(title)
	var dot := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	dot.fill(Color("d8432f"))
	var apple := ImageTexture.create_from_image(dot)
	for page in PAGES:
		await _page(page[0], page[1], apple)
	quit()


func _page(id: String, label: String, apple: Texture2D) -> void:
	if is_instance_valid(stage): stage.queue_free()
	stage = Node2D.new()
	stage.scale = Vector2(ZOOM, ZOOM)
	view.add_child(stage)
	title.text = "%s（上排男主角、下排女主角；从左到右朝下、朝上、朝左、朝右）" % label
	var heroes := []
	for g in 2:
		for d in 4:
			var p = Prop.new()
			p.kind = "farmer"
			p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
			p.position = Vector2(34 + d * 60, 72 + g * 62)
			stage.add_child(p)
			p.set_hero_gender(["male", "female"][g])
			p.facing = DIRS[d]
			if id == "carry": p.overhead = apple
			heroes.append(p)
	var tool := id not in ["walk", "run", "carry"]
	var frames := int(FPS * (3.2 if tool else 2.2))
	var gap := 0.0
	for f in frames:
		var dt := 1.0 / FPS
		for p in heroes:
			if tool:
				if p.action == "":
					gap += dt / heroes.size()
					if gap >= 0.25:
						for q in heroes: q.play_action(id)
						gap = 0.0
				elif p.advance_action(dt) and FX.has(id):
					HitFx.spawn(stage, p.position + p.hit_point(id), FX[id], id)
			else:
				p.moving = true
				p.running = id == "run"
				p.walk_dist += (95.0 if id == "run" else 55.0) * dt
				p.queue_redraw()
		if f == 0 and tool:
			for q in heroes: q.play_action(id)
		await process_frame
		await process_frame
		view.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "f_%05d.png" % n))
		n += 1
