extends SceneTree
## 镰刀新挥法小动图（2026-11-16）：游戏里画主角的 prop.gd 播。每个方向一段：男女两人并排、人占画面一半高，
## 先 0.5 倍慢放挥一次，再正常速度挥两次；开挥时放破风声 net_swing（和游戏里同一个时机：帧表的 swish 事件）。
## 用法：godot --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##        --write-movie out.avi --fixed-fps 30 --script res://tools/art/characters/capture_scythe_swing.gd -- [dirs=down,right] [look=new]
const Prop = preload("res://ui/clear_farm/prop.gd")
const DIRS := {"down": Vector2.DOWN, "up": Vector2.UP, "left": Vector2.LEFT, "right": Vector2.RIGHT}
const NEW_LOOK := {"hair": {"id": "02", "color": ""}, "top": {"id": "02", "color": ""}, "bottom": {"id": "02", "color": ""}, "face": {"id": "01", "color": ""}}
var swish: AudioStreamPlayer
var title: Label


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var size := root.get_visible_rect().size
	var dirs := ["down", "right", "up", "left"]
	var rows := [["male", {}], ["female", {}]]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dirs="): dirs = Array(a.substr(5).split(","))
		elif a == "look=new": rows = [["male", {}], ["male", NEW_LOOK], ["female", {}]]
	var bg := ColorRect.new()
	bg.color = Color("b7c98a")
	bg.size = size
	root.add_child(bg)
	swish = AudioStreamPlayer.new()
	root.add_child(swish)
	title = Label.new()
	title.position = Vector2(24, 14)
	title.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("2f3a22"))
	root.add_child(title)
	var zoom := size.y * 0.5 / 30.0  # 人约 30 世界单位高，占画面一半
	for d in dirs:
		var stage := Node2D.new()
		stage.scale = Vector2(zoom, zoom)
		root.add_child(stage)
		root.move_child(title, -1)
		var heroes := []
		for g in rows.size():
			var p = Prop.new()
			p.kind = "farmer"
			p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
			p.position = Vector2(size.x / zoom * (g + 1) / (rows.size() + 1), size.y / zoom * 0.72)
			stage.add_child(p)
			p.set_hero_gender(rows[g][0], rows[g][1])
			p.facing = DIRS[d]
			if g == 0: p.action_event.connect(_on_event)
			heroes.append(p)
		var name: String = {"down": "朝下", "up": "朝上", "left": "朝左", "right": "朝右"}[d]
		await _swing(heroes, 0.5, 1, name + "（0.5 倍慢放）")
		await _swing(heroes, 1.0, 2, name)
		stage.queue_free()
	quit()


## speed 倍速挥 times 次：每次前后各留一点站着
func _swing(heroes: Array, speed: float, times: int, label: String) -> void:
	title.text = label
	for n in times:
		for p in heroes: p.play_action("scythe")
		var frames := int(0.55 / speed * 30.0)
		for f in frames - int(0.2 / speed * 30.0) + 6:
			for p in heroes:
				if p.action != "": p.advance_action(speed / 30.0)
				p.queue_redraw()
			await process_frame


func _on_event(tool_id: String, event: String) -> void:
	if event == "swish":
		swish.stream = load("res://assets/audio/sfx/net_swing_%d.res" % (randi() % 3))
		swish.play()
