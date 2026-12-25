extends SceneTree
## 四把工具并排对比（2026-11-16 用户：镰刀、锄头、斧头、镐子的动画放在一起比）：男主角默认形象四列同时挥，
## 每列上方是该工具的物品图标；按方向分四段，每段 0.5 倍慢放一次再正常速度两次；带各工具的声音。
## 用法：godot --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##        --write-movie out.avi --fixed-fps 30 --script res://tools/art/characters/capture_tool_compare.gd
## look=new：男主角新造型（黑发、绿卫衣、工装裤、眼镜）
var LOOK: Dictionary = {"hair": {"id": "02", "color": ""}, "top": {"id": "02", "color": ""}, "bottom": {"id": "02", "color": ""}, "face": {"id": "01", "color": ""}} if "look=new" in OS.get_cmdline_user_args() else {}
var GENDER := "female" if "gender=female" in OS.get_cmdline_user_args() else "male"  # gender=female：女主角
const Prop = preload("res://ui/clear_farm/prop.gd")
const HitFx = preload("res://ui/components/hit_fx.gd")
const FX := {"scythe": "grass", "hoe": "dirt", "axe": "wood", "pickaxe": "spark", "watering_can": "splash"}
const DIRS := {"down": Vector2.DOWN, "up": Vector2.UP, "left": Vector2.LEFT, "right": Vector2.RIGHT}
const ALL_TOOLS := {"scythe": "tool_05_1", "hoe": "tool_01_1", "axe": "tool_03_1", "pickaxe": "tool_02_1", "watering_can": "tool_04_1", "net": "tool_06_5"}
## tools=a,b：只录这几把（默认四把）；只录一把时人放大、站中间
var TOOLS := [["scythe", "tool_05_1"], ["hoe", "tool_01_1"], ["axe", "tool_03_1"], ["pickaxe", "tool_02_1"]]
## 镰刀开挥放破风声；其他三把在打中那帧放各自的声音
const HIT_SFX := {"hoe": ["hoe_dig", 3], "axe": ["chop", 5], "pickaxe": ["rock_hit", 5], "watering_can": ["water_pour", 3], "net": ["bug_catch", 1]}
var players := []
var heroes_now := []
var title: Label


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var size := root.get_visible_rect().size
	var bg := ColorRect.new()
	bg.color = Color("b7c98a")
	bg.size = size
	root.add_child(bg)
	for i in 4:
		var a := AudioStreamPlayer.new()
		root.add_child(a)
		players.append(a)
	var zoom := size.y * 0.36 / 30.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("level="): level_now = int(a.substr(6))
		elif a == "five": Prop.five_tiers = true  # 五级图（演示用）
		elif a.begins_with("tools="):
			TOOLS = []
			for t in a.substr(6).split(","): TOOLS.append([t, ALL_TOOLS[t]])
	if TOOLS.size() == 1: zoom = size.y * 0.5 / 30.0
	for i in TOOLS.size():
		var icon := TextureRect.new()
		icon.texture = load("res://assets/items/tool/%s_icon.png" % str(TOOLS[i][1]).replace("_1", "_%d" % [1, 2, 3, 5, 7][clampi(level_now, 0, 4)]))  # 五级物品编号 _1 _2 _3 _5 _7
		icon.size = Vector2(96, 96)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.position = Vector2(size.x * (i + 0.5) / TOOLS.size() - 48, 60)
		root.add_child(icon)
	title = Label.new()
	title.position = Vector2(24, 14)
	title.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("2f3a22"))
	root.add_child(title)
	var dirs := ["down", "right", "up", "left"]
	var quarter := false  # quarter：每个方向只放一遍 0.25 倍慢放；level=N：工具等级（0 是 1 级），图标和挥动图都取这一级
	var level := level_now
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dirs="): dirs = Array(a.substr(5).split(","))
		elif a == "quarter": quarter = true
	for d in dirs:
		var stage := Node2D.new()
		stage.scale = Vector2(zoom, zoom)
		root.add_child(stage)
		var heroes := []
		for i in TOOLS.size():
			var p = Prop.new()
			p.kind = "farmer"
			p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
			p.position = Vector2(size.x / zoom * (i + 0.5) / TOOLS.size(), size.y / zoom * 0.78)
			stage.add_child(p)
			p.set_hero_gender(GENDER, LOOK)
			p.facing = DIRS[d]
			p.action_event.connect(_on_event.bind(i))
			p.action_hit.connect(_on_hit.bind(i))
			heroes.append(p)
		heroes_now = heroes
		var name: String = {"down": "朝下", "up": "朝上", "left": "朝左", "right": "朝右"}[d]
		if quarter:
			await _swing(heroes, 0.25, 1, name + "（0.25 倍慢放）" + ("　%d 级" % (level + 1) if level > 0 else ""))
		else:
			await _swing(heroes, 1.0, 2, name)
		stage.queue_free()
	quit()


## speed 倍速挥 times 次：等四把都挥完再停一下
var level_now := 0
func _swing(heroes: Array, speed: float, times: int, label: String) -> void:
	title.text = label
	for n in times:
		for i in heroes.size(): heroes[i].play_action(TOOLS[i][0], level_now)
		var busy := true
		while busy:
			busy = false
			for p in heroes:
				if p.action != "":
					p.advance_action(speed / 30.0)
					busy = true
				p.queue_redraw()
			await process_frame
		for f in int(0.25 / speed * 30.0):
			await process_frame


func _play(i: int, sfx: String, count: int) -> void:
	players[i].stream = load("res://assets/audio/sfx/%s_%d.res" % [sfx, randi() % count])
	players[i].play()


func _on_event(tool_id: String, event: String, i: int) -> void:
	if event == "swish": _play(i, "net_swing", 3)


func _on_hit(tool_id: String, i: int) -> void:
	var p = heroes_now[i]
	# 和游戏里一样：特效出在面前那一格（格中心往下 4）；朝上时那格在人后面，特效画在人后面
	if FX.get(tool_id, "") != "": HitFx.spawn(p.get_parent(), p.position + p.facing * 16.0 + Vector2(0, -4), FX[tool_id], tool_id, p)
	if HIT_SFX.has(tool_id): _play(i, HIT_SFX[tool_id][0], HIT_SFX[tool_id][1])
