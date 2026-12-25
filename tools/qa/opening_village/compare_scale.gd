extends SceneTree
## 对比截图（2026-11-16）：同一比例下并排画男女主角的“走路、站立、举着东西”，和村长的“平时站着、剧情动作合抱、伸手递”，
## 看大小、脚底线是不是一致。脚底画一条横线。
## 用法：Godot --path <工程> --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720 \
##   --script res://tools/qa/opening_village/compare_scale.gd -- <输出 png>
const Prop = preload("res://ui/clear_farm/prop.gd")
const NpcSprite = preload("res://ui/clear_farm/npc_sprite.gd")
var nodes := []
var line_y := [62.0, 112.0, 162.0]


func _initialize() -> void:
	call_deferred("_start")


func _hero(gender: String, at: Vector2, mode: String) -> void:
	var p = Prop.new()
	p.kind = "farmer"
	p.texture = load("res://assets/characters/protagonist/walk_body.png")
	root.add_child(p)
	p.set_hero_gender(gender)
	p.position = at
	p.facing = Vector2.DOWN
	if mode == "walk":
		p.moving = true
		p.walk_dist = 7.0
	elif mode == "carry":
		p.overhead = load("res://assets/items/keepsake/keepsake_letter_icon.png")
	p.queue_redraw()
	nodes.append(p)


func _npc(id: String, at: Vector2, pose: int) -> void:
	var n = NpcSprite.new()
	root.add_child(n)
	n.setup(id, Color.WHITE, "", ThemeDB.fallback_font)
	n.position = at
	n.pose = pose
	n.queue_redraw()
	nodes.append(n)


func _start() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.45, 0.58, 0.42)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	root.add_child(bg)
	var x := 30.0
	for g in ["male", "female"]:
		var y: float = line_y[0] if g == "male" else line_y[1]
		_hero(g, Vector2(30, y), "walk")
		_hero(g, Vector2(70, y), "stand")
		_hero(g, Vector2(110, y), "carry")
	_npc("npc.fujino_sohei", Vector2(30, line_y[2]), -1)
	_npc("npc.fujino_sohei", Vector2(70, line_y[2]), 6)
	_npc("npc.fujino_sohei", Vector2(110, line_y[2]), 13)
	var lines := Line2D.new()
	root.add_child(lines)
	for y in line_y:
		var l := Line2D.new()
		l.points = PackedVector2Array([Vector2(5, y), Vector2(135, y)])
		l.width = 0.4
		l.default_color = Color(1, 0.2, 0.2, 0.8)
		root.add_child(l)
	var cam := Camera2D.new()
	root.add_child(cam)
	cam.position = Vector2(70, 110)
	cam.zoom = Vector2(4.6, 4.6)
	cam.make_current()
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var args := OS.get_cmdline_user_args()
	img.save_png(args[0] if args.size() > 0 else "user://compare_scale.png")
	print("CMP 存好")
	quit()
