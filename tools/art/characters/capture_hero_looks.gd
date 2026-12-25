extends SceneTree
## 主角换装验收录像（2026-11-16 主角部件分层）：用游戏里画主角的 ui/clear_farm/prop.gd 播，一页一个动作，
## 三排：男主角默认、男主角新形象（黑短发、绿连帽卫衣、深灰工装裤、圆框眼镜）、女主角默认；从左到右朝下、朝上、朝左、朝右。
## 走、跑、举东西、裹浴巾、七种工具、吃、喝、钓鱼（抛竿、等、上钩、搏鱼、收）、矮凳、普通椅、高凳（坐下过程）、床（上床过程）、跪坐、泡汤。
## 凳子、床垫用色块示意（游戏里家具用家具自己的图）。帧存 .test_runs/hero_looks/，ffmpeg 合成 MP4。
## 用法：godot --path . --position -6000,-6000 --resolution 1280x720 --script res://tools/art/characters/capture_hero_looks.gd
const Prop = preload("res://ui/clear_farm/prop.gd")
const HitFx = preload("res://ui/components/hit_fx.gd")
const OUT := "res://.test_runs/hero_looks/"
const SIZE := Vector2i(1280, 720)
const ZOOM := 4.0
const FPS := 30.0
const DIRS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
const FACES := ["down", "up", "left", "right"]
const FX := {"hoe": "dirt", "axe": "wood", "pickaxe": "spark", "watering_can": "splash", "scythe": "grass"}
const NEW_LOOK := {"hair": {"id": "02", "color": ""}, "top": {"id": "02", "color": ""}, "bottom": {"id": "02", "color": ""}, "face": {"id": "01", "color": ""}}
const ROWS := [["male", {}], ["male", NEW_LOOK], ["female", {}]]
const PAGES := [["walk", "走路"], ["run", "跑步"], ["carry", "举着东西走"], ["towel", "裹浴巾走"],
	["hoe", "锄地"], ["axe", "砍树"], ["pickaxe", "敲石头"], ["watering_can", "浇水"], ["scythe", "割草"], ["net", "捕虫网"], ["rod", "挥钓竿"],
	["eat", "吃东西"], ["drink", "喝东西"], ["fish", "钓鱼：抛竿、等、上钩、搏鱼、收起来"],
	["low", "矮凳（坐下过程）"], ["mid", "普通椅（坐下过程）"], ["high", "高凳（坐下过程）"], ["bed", "床（上床过程）"], ["floor", "跪坐"], ["bath", "泡汤"]]
const SEAT_H := {"low": 5.0, "mid": 8.25, "high": 12.0}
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
	var shown := TextureRect.new()  # 真实窗口里也显示录的画面
	shown.texture = view.get_texture()
	root.add_child(shown)
	var bg := ColorRect.new()
	bg.color = Color("b7c98a")
	bg.size = Vector2(SIZE)
	view.add_child(bg)
	title = Label.new()
	title.position = Vector2(20, 10)
	title.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("2f3a22"))
	view.add_child(title)
	var dot := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	dot.fill(Color("d8432f"))
	var apple := ImageTexture.create_from_image(dot)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("page="): only = a.substr(5)
	for page in PAGES:
		if only == "" or only == page[0]:
			await _page(page[0], page[1], apple)
	quit()


func _block(at: Vector2, size: Vector2, color: Color) -> void:
	var r := Polygon2D.new()
	r.polygon = PackedVector2Array([at, at + Vector2(size.x, 0), at + size, at + Vector2(0, size.y)])
	r.color = color
	stage.add_child(r)


func _page(id: String, label: String, apple: Texture2D) -> void:
	if is_instance_valid(stage): stage.queue_free()
	stage = Node2D.new()
	stage.scale = Vector2(ZOOM, ZOOM)
	view.add_child(stage)
	title.text = "%s（上：男默认  中：男新形象  下：女默认；左起朝下、朝上、朝左、朝右）" % label
	var heroes := []
	var seat := id in ["low", "mid", "high", "bed", "floor", "bath"]
	for g in ROWS.size():
		for d in 4:
			var pos := Vector2(60 + d * 70, 60 + g * 52)
			if seat and id in SEAT_H:
				_block(pos + Vector2(-5, -SEAT_H[id]), Vector2(10, SEAT_H[id]), Color(0.55, 0.38, 0.22, 0.85))
			if id == "bed":
				var sz := Vector2(15, 28) if d < 2 else Vector2(28, 14)
				_block(pos - sz * 0.5 + Vector2(0, -8), sz, Color(0.86, 0.84, 0.95, 0.9))
			var p = Prop.new()
			p.kind = "farmer"
			p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
			p.position = pos
			stage.add_child(p)
			p.set_hero_gender(ROWS[g][0], ROWS[g][1])
			p.facing = DIRS[d]
			if id == "carry": p.overhead = apple
			if id == "towel": p.outfit = "towel"
			if seat:
				p.seat_face = FACES[d]
				p.seat_pose = "lie" if id == "bed" else ("chair" if id in SEAT_H else id)
				p.seat_cat = id if id in SEAT_H or id == "bed" else ""
				p.seat_point = Vector2(0, -SEAT_H.get(id, 0.0)) if id in SEAT_H else (Vector2(0, -8) if id == "bed" else Vector2.ZERO)
			heroes.append(p)
	var tool := id in ["hoe", "axe", "pickaxe", "watering_can", "scythe", "net", "rod", "eat", "drink"]
	var secs := 3.6 if tool or id == "fish" else (3.0 if seat else 2.4)
	var frames := int(FPS * secs)
	var gap := 0.0
	var fish_steps := [["cast", 0.6], ["wait", 0.6], ["hook", 0.4], ["fight", 1.2], ["stash", 0.8]]
	var t := 0.0
	for f in frames:
		var dt := 1.0 / FPS
		t += dt
		for p in heroes:
			if tool:
				if p.action == "":
					gap += dt / heroes.size()
					if gap >= 0.25:
						for q in heroes: q.play_action(id)
						gap = 0.0
				elif p.advance_action(dt) and FX.has(id):
					HitFx.spawn(stage, p.position + p.hit_point(id), FX[id], id)
			elif id == "fish":
				var acc := 0.0
				var tt := fmod(t, 3.6)
				for s in fish_steps:
					if tt >= acc and tt < acc + s[1]:
						if p.fish_pose != s[0]:
							p.fish_pose = s[0]
							p.fish_time = 0.0
						break
					acc += s[1]
				p.fish_time += dt
				p.fish_bend = 0.5 + 0.5 * sin(t * 9.0)
				p.queue_redraw()
			elif seat:
				p.seated_t = fmod(t, 1.5)  # 每 1.5 秒重新坐下一次，看过渡帧
				p.phase += dt
				p.queue_redraw()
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
