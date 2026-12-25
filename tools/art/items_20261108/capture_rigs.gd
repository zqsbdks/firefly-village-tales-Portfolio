extends SceneTree
## 新虫骨架验收图（2026-11-09）：每只一格，左边是部件表里“整只背面”那张（ChatGPT 画的整只样子），右边是拼好的骨架。
## 要真渲染，不能加 --headless（会开一个窗口几秒）：
## Godot_console --path . --script res://tools/art/items_20261108/capture_rigs.gd -- [起始编号 只数 [动作 秒]]
## 骨架按 whole_q 缩到和左边整只同一个比例（没有就按头到腹尾约 105 像素）。
## 动作照 insect_rig.gd 的 pose（idle 待机、crawl 爬、attack 攻击、fly 飞、on_back 翻倒……），默认 idle 0 秒。
## → .test_runs/items_qa/rigs_<起始>_<动作>.png
const Rig = preload("res://ui/components/insect_rig.gd")
const PARTS := "res://assets/items/insect_parts/"
const CELL := Vector2i(240, 160)
const COLS := 5


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var start := int(args[0]) if args.size() > 0 else 1
	var count := int(args[1]) if args.size() > 1 else 25
	var action := str(args[2]) if args.size() > 2 else "idle"
	var t := float(args[3]) if args.size() > 3 else 0.0
	var view := SubViewport.new()
	view.size = Vector2i(CELL.x * COLS, CELL.y * ceili(count / float(COLS)))
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var bg := ColorRect.new()
	bg.color = Color("dfe8c4")
	bg.size = Vector2(view.size)
	bg.z_index = -50
	view.add_child(bg)
	var rigs := []
	for k in count:
		var no := start + k
		var cell := Vector2((k % COLS) * CELL.x, (k / COLS) * CELL.y)
		var label := Label.new()
		label.text = "%03d" % no
		label.position = cell + Vector2(4, 2)
		label.add_theme_color_override("font_color", Color(0.2, 0.2, 0.2))
		view.add_child(label)
		var whole := PARTS + "insect_%03d_parts_1_whole.png" % no
		var s := 0.0
		if FileAccess.file_exists(whole):
			var img := Image.load_from_file(ProjectSettings.globalize_path(whole))
			var spr := Sprite2D.new()
			spr.texture = ImageTexture.create_from_image(img)
			s = 120.0 / maxf(img.get_width(), img.get_height())
			spr.scale = Vector2(s, s)
			spr.position = cell + Vector2(66, 86)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			view.add_child(spr)
		var path := PARTS + "insect_%03d_rig.json" % no
		if not FileAccess.file_exists(path):
			continue
		var rig = Rig.new()
		view.add_child(rig)
		rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		rig.setup({"rig": path})
		# 按头顶到腹尾的长度缩到约 110 像素高
		var p: Dictionary = rig.layout.parts
		var top := float(p.head.at[1]) - float(p.head.pivot[1]) * float(p.head.scale)
		var abd: Texture2D = rig.sprites.get("abdomen")
		var bottom := float(p.abdomen.at[1]) + (abd.get_height() - float(p.abdomen.pivot[1])) * float(p.abdomen.scale)
		var sc := 105.0 / maxf(1.0, bottom - top)
		if s > 0.0 and float(rig.layout.get("whole_q", 0.0)) > 0.0:
			sc = s / float(rig.layout.whole_q)  # 和左边整只同一个比例
		rig.scale = Vector2(sc, sc)
		rig.position = cell + Vector2(180, 86 - (top + bottom) * 0.5 * sc)
		rigs.append(rig)
	for rig in rigs:
		rig.pose(action, t)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.test_runs/items_qa/"))
	view.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://.test_runs/items_qa/rigs_%03d_%s.png" % [start, action]))
	print("CAPTURE %d 只" % rigs.size())
	quit()
