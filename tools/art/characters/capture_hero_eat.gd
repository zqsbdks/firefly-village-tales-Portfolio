extends SceneTree
## 主角吃、喝的带声音演示（2026-11-13，美术会话）：男女主角并排，先吃饭团、再喝麦茶，各播一遍 prop.gd 的 eat、drink 动作。
## 帧表、手上食物位置都用游戏里的 prop.gd；每秒 30 帧存 .test_runs/hero_eat_video/f_*.png，
## 动作发出的 bite、swallow 和“打中”（farm 在这一刻结算、调 eat_done）的时间存 cues.json，音效 bite_soft、bite_drink、swallow、eat_done 导出成 wav；
## 再用 tools/art/characters/mix_eat.py 混成音轨、ffmpeg 合成 MP4。
## 用法：godot --path . --position -6000,-6000 --fixed-fps 60 --script res://tools/art/characters/capture_hero_eat.gd
const Prop = preload("res://ui/clear_farm/prop.gd")
const OUT := "res://.test_runs/hero_eat_video/"
const SIZE := Vector2i(1280, 720)
const ZOOM := 6.0
const FPS := 30.0
var view: SubViewport
var title: Label
var n := 0
var cues := []


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for id in ["bite_soft_0", "bite_drink_0", "swallow_0", "eat_done"]:
		var s = load("res://assets/audio/sfx/%s.res" % id)
		if s is AudioStreamWAV: s.save_to_wav(ProjectSettings.globalize_path(OUT + id + ".wav"))
		else: print("NOT WAV ", id)
	view = SubViewport.new()
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
	var heroes := []
	for g in ["male", "female"]:
		var p = Prop.new()
		p.kind = "farmer"
		p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
		stage.add_child(p)
		p.set_hero_gender(g)
		p.facing = Vector2.DOWN
		p.position = Vector2(70 if g == "male" else 143, 90)
		heroes.append(p)
	for step in [["eat", "food_01_2_map.png", "吃饭团"], ["drink", "food_18_5_map.png", "喝麦茶"]]:
		title.text = "男女主角 · %s（按使用键吃喝，动作播完才加体力）" % step[2]
		var icon := ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path("res://assets/items/icon/" + step[1])))
		for p in heroes:
			p.eat_icon = icon
			p.queue_redraw()
		for i in 9: await _shot()
		var start := n
		var hero = heroes[0]
		var on_event := func(tool_id: String, event: String): cues.append({"t": n / FPS, "kind": tool_id, "cue": event})
		hero.action_event.connect(on_event)
		for p in heroes: p.play_action(step[0])
		cues.append({"t": n / FPS, "kind": step[0], "cue": "start"})
		while hero.action != "":
			var hit: bool = hero.advance_action(1.0 / FPS)
			heroes[1].advance_action(1.0 / FPS)
			if hit: cues.append({"t": n / FPS, "kind": step[0], "cue": "done"})
			for p in heroes: p.queue_redraw()
			await _shot()
		hero.action_event.disconnect(on_event)
		print(step[0], " 长 ", (n - start) / FPS, " 秒")
		for p in heroes:
			p.eat_icon = null
			p.queue_redraw()
		for i in 18: await _shot()
	var f := FileAccess.open(OUT + "cues.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"fps": FPS, "frames": n, "cues": cues}))
	f.close()
	print("FRAMES ", n, " CUES ", JSON.stringify(cues))
	quit()


func _shot() -> void:
	await process_frame
	await process_frame
	view.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "f_%05d.png" % n))
	n += 1
