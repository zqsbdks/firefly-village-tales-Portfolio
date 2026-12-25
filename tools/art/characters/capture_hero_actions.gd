extends SceneTree
## 主角干活动作和头顶举东西的检查截图（2026-11-10）：用游戏里画主角的 ui/clear_farm/prop.gd 渲染，不开编辑器。
## 出图到 reports/hero_actions_20261110/：男女主角锄地朝下、朝上、朝左、朝右各一张（每张 4 帧，第 3 帧是落下），
## 举着苹果走路一张（男女各四个方向 4 帧，用双手举起走路图），锄头七个等级的金属颜色一张。放大 4 倍＝素材原尺寸。
## 用法（会开一个小窗口渲染完自己关）：godot --path . --script res://tools/art/characters/capture_hero_actions.gd
const Prop = preload("res://ui/clear_farm/prop.gd")
const OUT := "res://reports/hero_actions_20261110/"
const ZOOM := 4.0
const DIRS := [["down", "朝下", Vector2.DOWN], ["up", "朝上", Vector2.UP], ["left", "朝左", Vector2.LEFT], ["right", "朝右", Vector2.RIGHT]]
const FRAMES := ["第 1 帧", "第 2 帧", "第 3 帧·落下", "第 4 帧"]
const TIERS := ["普通", "铜", "铁", "银", "金", "钨", "钛"]
var font: Font
var view: SubViewport


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	font = load("res://assets/ChineseFont.ttc")
	var apple: Texture2D = await _apple_icon()
	for g in [["male", "男主角"], ["female", "女主角"]]:
		for d in DIRS:
			_page(Vector2i(960, 280))
			_label("%s · 锄地 · %s（地在第 3 帧变）" % [g[1], d[1]], Vector2(10, 6))
			for f in 4:
				var p := _hero(g[0], Vector2(120 + f * 240, 262))
				p.facing = d[2]
				p.play_action("hoe")
				p.action_time = (f + 0.5) * Prop.WORK_FRAME_TIME
				_label(FRAMES[f], Vector2(100 + f * 240, 36))
			await _save("%s_hoe_%s.png" % [g[0], d[0]])
	_page(Vector2i(1920, 470))
	_label("举着苹果走路（左边男主角、右边女主角，上排朝下、朝上，下排朝左、朝右，各 4 帧）", Vector2(10, 6))
	for i in 32:
		# 每 4 帧一组：男下、男上、女下、女上 / 男左、男右、女左、女右
		var group := i / 4
		var p := _hero("male" if group % 4 < 2 else "female", Vector2(60 + (i % 16) * 120, 236 + (i / 16) * 220))
		p.facing = [Vector2.DOWN, Vector2.UP, Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.LEFT, Vector2.RIGHT][group]
		p.moving = true
		p.phase = (i % 4) / 8.0 + 0.01
		p.overhead = apple
	await _save("carry_apple_walk.png")
	_page(Vector2i(1260, 280))
	_label("锄头七个等级的金属颜色（男主角朝左、第 1 帧）", Vector2(10, 6))
	for lv in 7:
		var p := _hero("male", Vector2(90 + lv * 180, 262))
		p.facing = Vector2.LEFT
		p.play_action("hoe", lv)
		p.action_time = 0.05
		_label(TIERS[lv], Vector2(80 + lv * 180, 36))
	await _save("hoe_tiers.png")
	quit()


func _apple_icon() -> Texture2D:
	var farm = load("res://clear_farm.tscn").instantiate()
	root.add_child(farm)
	await process_frame
	var visual = farm._art_visual(farm._art_id("item", "apple"), {"usage": "icon"})
	var tex: Texture2D = preload("res://ui/components/content_sprite.gd").icon_texture(visual)
	farm.queue_free()
	await process_frame
	return tex


func _page(size: Vector2i) -> void:
	if is_instance_valid(view): view.queue_free()
	view = SubViewport.new()
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.add_child(view)
	var bg := ColorRect.new()
	bg.color = Color("b7c98a")
	bg.size = Vector2(size)
	view.add_child(bg)


func _hero(gender: String, foot: Vector2) -> Node2D:
	var p = Prop.new()
	p.kind = "farmer"
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	p.texture = ImageTexture.create_from_image(img)
	p.position = foot
	p.scale = Vector2(ZOOM, ZOOM)
	view.add_child(p)
	p.set_hero_gender(gender)
	return p


func _label(text: String, at: Vector2) -> void:
	var l := Label.new()
	l.text = text
	l.position = at
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color("2f3a22"))
	view.add_child(l)


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + file))
	print("截图 " + OUT + file)
