extends SceneTree
## 主角四个方向走、跑的带声音演示（2026-11-12，美术会话）：男女主角各绕一个方块走一圈、跑一圈（朝下、朝右、朝上、朝左），
## 换帧用游戏里的 ui/clear_farm/prop.gd（按走过的路换帧），哪一刻踩脚步用 prop.foot_steps（和 farm.gd 一样按着地帧），
## 每秒 30 帧存 .test_runs/hero_walk_video/f_*.png，踩脚步的时间存 steps.json，草地脚步声 stp_grass_l/r 导出成 wav；
## 再用 tools/art/characters/mix_steps.py 混成音轨、ffmpeg 合成 MP4（见 art_work/hero_motion_20261112/README.md）。
## 用法：godot --path . --position -6000,-6000 --fixed-fps 60 --script res://tools/art/characters/capture_hero_walk_sound.gd
const Prop = preload("res://ui/clear_farm/prop.gd")
const OUT := "res://.test_runs/hero_walk_video/"
const SIZE := Vector2i(1280, 720)
const ZOOM := 5.0
const FPS := 30.0
const PATH := [[Vector2.DOWN, "朝下"], [Vector2.RIGHT, "朝右"], [Vector2.UP, "朝上"], [Vector2.LEFT, "朝左"]]
const WALK_SPEED := 30.0  # config/control_feel.json：按住走路键 30，平常跑 75（2026-11-16 起）
const RUN_SPEED := 75.0
const SIDE := 80.0
var view: SubViewport
var title: Label
var n := 0
var steps := []
var foot_left := false


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for k in 3:
		for side in ["l", "r"]:
			var s = load("res://assets/audio/sfx/stp_grass_%s_%d.res" % [side, k])
			if s is AudioStreamWAV: s.save_to_wav(ProjectSettings.globalize_path(OUT + "stp_grass_%s_%d.wav" % [side, k]))
			else: print("NOT WAV ", side, k, " ", s)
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
	var stage := Node2D.new()
	stage.scale = Vector2(ZOOM, ZOOM)
	view.add_child(stage)
	for g in [["male", "男主角"], ["female", "女主角"]]:
		var p = Prop.new()
		p.kind = "farmer"
		p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
		stage.add_child(p)
		p.set_hero_gender(g[0])
		for mode in [["走路", false, WALK_SPEED], ["跑步", true, RUN_SPEED]]:
			p.position = Vector2(88, 40)
			p.walk_dist = 0.0
			p.running = mode[1]
			for leg in PATH:
				title.text = "%s · %s · %s（一圈：朝下、朝右、朝上、朝左）" % [g[1], mode[0], leg[1]]
				p.facing = leg[0]
				p.moving = true
				var left := SIDE
				while left > 0.0:
					var d: float = minf(left, mode[2] / FPS)
					var before: float = p.walk_dist
					p.position += leg[0] * d
					p.walk_dist += d
					left -= d
					for i in p.foot_steps(before, p.walk_dist, mode[1]):
						foot_left = not foot_left
						steps.append({"t": n / FPS, "side": "l" if foot_left else "r", "run": mode[1]})
					p.queue_redraw()
					await _shot()
			p.moving = false
			p.queue_redraw()
			for i in 10: await _shot()
		p.queue_free()
	var f := FileAccess.open(OUT + "steps.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"fps": FPS, "frames": n, "steps": steps}))
	f.close()
	print("FRAMES ", n, " STEPS ", steps.size())
	quit()


func _shot() -> void:
	await process_frame
	await process_frame
	view.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "f_%05d.png" % n))
	n += 1
