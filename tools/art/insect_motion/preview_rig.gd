extends SceneTree
## 手工骨架预览（只显示布局，不推算任何接点或比例）：第一排是整只参考、拼好的静止姿势、两者叠在一起（参考半透明、骨架在上）；
## 第二排是几个姿势：走两步、张颚或昂角、展翅、威吓、翻过来露腹面。骨架单位就是整只参考图的像素。
## Godot --path . --rendering-method gl_compatibility --position -6000,-6000 --script res://tools/art/insect_motion/preview_rig.gd -- <骨架.json> <整只图> <输出.png>
const Rig = preload("res://ui/components/insect_rig.gd")
const POSES := [["crawl", 0.1, "走"], ["crawl", 0.35, "走"], ["threat", 0.8, "威吓"], ["fly", 0.06, "飞"], ["on_back", 1.0, "仰面"], ["pinch", 0.45, "夹"]]


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var whole := Image.load_from_file(ProjectSettings.globalize_path(args[1]))
	var origin := Vector2(layout.get("whole_origin", [whole.get_width() * 0.5, whole.get_height() * 0.5])[0], layout.get("whole_origin", [0, whole.get_height() * 0.5])[1])
	var cw := whole.get_width() + 40
	var ch := whole.get_height() + 60
	root.size = Vector2i(cw * 3, ch * 2)
	var bg := ColorRect.new(); bg.color = Color("ece6d6"); bg.size = Vector2(root.size); root.add_child(bg)
	var tex := ImageTexture.create_from_image(whole)
	for col in 3:
		if col == 1: continue
		var sp := Sprite2D.new(); sp.texture = tex; sp.centered = false; sp.position = Vector2(col * cw + 20, 40)
		if col == 2: sp.modulate = Color(1, 1, 1, 0.45)
		root.add_child(sp)
	for col in [1, 2]:
		var rig = Rig.new(); root.add_child(rig); rig.z_index = 10
		rig.setup({"rig": args[0]})
		rig.position = Vector2(col * cw + 20, 40) + origin
		rig.pose("idle", 0.0)
		if col == 2: rig.modulate = Color(1, 1, 1, 0.75)
	for k in POSES.size():
		var rig = Rig.new(); root.add_child(rig); rig.z_index = 10
		rig.setup({"rig": args[0]})
		var cell := Vector2(root.size.x / float(POSES.size()), ch)
		rig.position = Vector2(cell.x * (k + 0.5), ch + ch * 0.55)
		rig.scale = Vector2.ONE * 0.62
		rig.pose(str(POSES[k][0]), float(POSES[k][1]))
		var l := Label.new(); l.text = str(POSES[k][2]); l.position = Vector2(cell.x * k + 8, ch + 4)
		l.add_theme_color_override("font_color", Color("5a3a2a")); root.add_child(l)
	for col in 3:
		var l := Label.new(); l.text = ["整只参考", "手工骨架", "叠在一起"][col]; l.position = Vector2(col * cw + 20, 8)
		l.add_theme_color_override("font_color", Color("5a3a2a")); root.add_child(l)
	for wait in 4: await process_frame
	root.get_texture().get_image().save_png(args[2])
	print("预览：", args[2])
	quit()
