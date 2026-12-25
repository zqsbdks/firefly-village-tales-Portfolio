extends SceneTree
## 主角四向大小对比图（2026-11-22 用户试玩：四个方向站着、跑步时大小都不一样）：用游戏里画主角的 ui/clear_farm/prop.gd 画，
## 同一镜头、同一放大倍数。每个主角一张：第一排站立（朝下、朝上、朝左、朝右），下面四排是跑步 8 帧（朝下、朝上、朝左、朝右各一排）。
## 每排画两条线：红线＝脚底（站姿脚底），蓝线＝头顶（站姿身高 stand_src × 整体缩放）。
## 用法：Godot_console --path . --position -6000,-6000 --script res://tools/art/characters/capture_hero_sizes.gd -- out=<目录> [tag=<文件名后缀>]
const Prop = preload("res://ui/clear_farm/prop.gd")
const Heights = preload("res://runtime/character_heights.gd")
const SIZE := Vector2i(1320, 1180)
const ZOOM := 4.5
const DIRS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
var out_dir := "res://.test_runs/hero_sizes/"
var tag := ""  ## 文件名后缀（tag=修复前：临时换回旧 anchors.json 截对照图时用）


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		if a.begins_with("tag="): tag = "_" + a.substr(4)
	call_deferred("run")


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	for g in ["male", "female"]:
		await _sheet(g)
	quit()


func _sheet(gender: String) -> void:
	var view := SubViewport.new()
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.add_child(view)
	var bg := ColorRect.new()
	bg.color = Color("d9caa0")
	bg.size = Vector2(SIZE)
	view.add_child(bg)
	var stage := Node2D.new()
	stage.scale = Vector2(ZOOM, ZOOM)
	view.add_child(stage)
	var who := "protagonist_female" if gender == "female" else "protagonist"
	var k := Heights.body_scale(who)
	var stand := float(Heights.data().get("stand_src", {}).get(who, 104.0))
	# 站姿脚底：量走路图朝下站立帧（第 3 帧）身体、鞋层最低的像素离格子底多少（格子底在节点 y=0.5）；身高 stand 源像素；一个世界单位 = 4 源像素
	var gap := 128
	for l in ["body", "shoes"]:
		var im: Image = load("res://assets/characters/%s/walk_%s.png" % [who, l]).get_image()
		if im.is_compressed(): im.decompress()
		for y in range(127, -1, -1):
			var hit := false
			for x in range(3 * 96, 4 * 96):
				if im.get_pixel(x, y).a > 0.5:
					hit = true
					break
			if hit:
				gap = mini(gap, 127 - y)
				break
	var foot_off := 0.5 - float(gap) / 4.0 * k
	var head_off := foot_off - stand / 4.0 * k
	var rows := 5
	for r in rows:
		var y := 40.0 + r * 50.0
		var line := Line2D.new()
		line.width = 0.25
		line.default_color = Color("d8432f")
		line.points = [Vector2(4, y + foot_off), Vector2(SIZE.x / ZOOM - 4, y + foot_off)]
		stage.add_child(line)
		var top := Line2D.new()
		top.width = 0.25
		top.default_color = Color("2f6fd8")
		top.points = [Vector2(4, y + head_off), Vector2(SIZE.x / ZOOM - 4, y + head_off)]
		stage.add_child(top)
		var n := 4 if r == 0 else 8
		for c in n:
			var p = Prop.new()
			p.kind = "farmer"
			p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
			p.position = Vector2(22 + c * (68.0 if r == 0 else 34.0), y)
			stage.add_child(p)
			p.set_hero_gender(gender)
			if r == 0:
				p.facing = DIRS[c]
				p.moving = false
			else:
				p.facing = DIRS[r - 1]
				p.moving = true
				p.running = true
				p.walk_dist = 0.0
			p.set_meta("frame", c)
	await process_frame
	# 跑步帧：把每个人的走路距离调到第 c 帧
	for p in stage.get_children():
		if p is Line2D or not p.moving: continue
		var want: int = p.get_meta("frame")
		for i in 400:
			if p.walk_frame("run") == want: break
			p.walk_dist += 0.5
		p.queue_redraw()
	for i in 4: await process_frame
	var img := view.get_texture().get_image()
	var path := out_dir.path_join("四向大小_%s%s.png" % ["女" if gender == "female" else "男", tag])
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("存 ", path, " 整体缩放 ", k, " 站姿 ", stand)
	view.queue_free()
