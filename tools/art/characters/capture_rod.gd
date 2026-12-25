extends SceneTree
## 钓竿演示（2026-11-16 钓竿改成人和竿分开）：四列各拿一种竿（竹竿、和竿、玻璃钢竿、碳素竿），
## 每个方向依次 抛竿 → 等鱼 → 提竿 → 搏鱼，竿尖拉一条鱼线到前方水面；speed=0.25 是四分之一速。
## 用法：godot --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##        --write-movie out.avi --fixed-fps 30 --script res://tools/art/characters/capture_rod.gd -- [speed=0.25]
## look=new：男主角新造型（黑发、绿卫衣、工装裤、眼镜）
var LOOK: Dictionary = {"hair": {"id": "02", "color": ""}, "top": {"id": "02", "color": ""}, "bottom": {"id": "02", "color": ""}, "face": {"id": "01", "color": ""}} if "look=new" in OS.get_cmdline_user_args() else {}
var GENDER := "female" if "gender=female" in OS.get_cmdline_user_args() else "male"  # gender=female：女主角
const Prop = preload("res://ui/clear_farm/prop.gd")
const DIRS := {"down": Vector2.DOWN, "up": Vector2.UP, "left": Vector2.LEFT, "right": Vector2.RIGHT}
const RODS := [["bamboo", "tool_06_1"], ["wa", "tool_06_2"], ["glass", "tool_06_3"], ["carbon", "tool_06_4"]]
var title: Label
var lines := []


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var size := root.get_visible_rect().size
	var speed := 0.25
	for a in OS.get_cmdline_user_args():
		if a.begins_with("speed="): speed = float(a.substr(6))
	var bg := ColorRect.new()
	bg.color = Color("b7c98a")
	bg.size = size
	root.add_child(bg)
	for i in RODS.size():
		var icon := TextureRect.new()
		icon.texture = load("res://assets/items/tool/%s_icon.png" % RODS[i][1])
		icon.size = Vector2(80, 80)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.position = Vector2(size.x * (i + 0.5) / RODS.size() - 40, 50)
		root.add_child(icon)
	title = Label.new()
	title.position = Vector2(24, 14)
	title.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("2f3a22"))
	root.add_child(title)
	var zoom := size.y * 0.36 / 30.0
	for d in ["down", "right", "up", "left"]:
		var stage := Node2D.new()
		stage.scale = Vector2(zoom, zoom)
		root.add_child(stage)
		var line_layer := Node2D.new()
		stage.add_child(line_layer)
		var heroes := []
		for i in RODS.size():
			var p = Prop.new()
			p.kind = "farmer"
			p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
			p.position = Vector2(size.x / zoom * (i + 0.5) / RODS.size(), size.y / zoom * 0.74)
			stage.add_child(p)
			p.set_hero_gender(GENDER, LOOK)
			p.facing = DIRS[d]
			p.rod_kind = RODS[i][0]
			heroes.append(p)
		var name: String = {"down": "朝下", "up": "朝上", "left": "朝左", "right": "朝右"}[d]
		# 抛竿 → 等鱼 → 提竿 → 搏鱼（各段秒数是游戏里的时长，按 speed 放慢）
		for seg in [["cast", Prop.CAST_TIME, "抛竿"], ["wait", 0.6, "等鱼"], ["hook", 0.3, "提竿"]]:  # 搏鱼在全屏小游戏里，地图上看不到
			title.text = "%s　%s（%s 倍速）" % [name, seg[2], str(speed)]
			var n := int(float(seg[1]) / speed * 30.0)
			for f in n:
				var t := float(f) / 30.0 * speed
				for p in heroes:
					p.fish_pose = seg[0]
					p.fish_time = t
					p.fish_bend = 0.5 + 0.5 * sin(t * 9.0) if seg[0] == "fight" else 0.0
					p.queue_redraw()
				_draw_lines(line_layer, heroes, d, seg[0])
				await process_frame
		stage.queue_free()
		await process_frame
	quit()


## 鱼线：竿尖到前方水面一点（抛竿前两帧还没出线）
func _draw_lines(layer: Node2D, heroes: Array, d: String, seg: String) -> void:
	for c in layer.get_children(): c.queue_free()
	for p in heroes:
		if seg == "cast" and p.fish_time < Prop.CAST_TIME * 0.5: continue
		var tip: Vector2 = p.position + p.rod_tip()
		var water: Vector2 = p.position + DIRS[d] * 26.0 + Vector2(0, 2)
		var l := Line2D.new()
		l.width = 0.25
		l.default_color = Color(1, 1, 1, 0.8)
		var mid := (tip + water) * 0.5 + Vector2(0, 3)
		l.points = PackedVector2Array([tip, tip.lerp(mid, 0.5), mid, mid.lerp(water, 0.5), water])
		layer.add_child(l)
		var bob := ColorRect.new()
		bob.color = Color("e8453a")
		bob.size = Vector2(1.6, 1.6)
		bob.position = water - bob.size * 0.5
		layer.add_child(bob)
