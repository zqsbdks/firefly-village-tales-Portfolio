extends SceneTree
## 幼虫蠕动测试（用户 2026-11-01）：四格对比——毛毛虫四帧整只动画、毛毛虫分节波浪蠕动、蛴螬四帧蜷动、蝉若虫部件骨架爬行。
## 逐帧截图到 reports/larva_20261101/frames/，再用 make_video.py 合成视频。只做测试，不进游戏。
const Rig = preload("res://ui/components/insect_rig.gd")
const DIR = "res://art_work/larva_20261101/"
const OUT = "res://reports/larva_20261101/frames/"
const FPS = 30
const SECONDS = 8.0
const CELL = Vector2(640, 540)
var view: SubViewport
var font: Font
var crawl_frames := []
var grub_frames := []
var segments := [] # [Sprite2D, 自然长度, 是否头]
var seg_root: Node2D
var crawl_sprite: Sprite2D
var grub_sprite: Sprite2D
var nymph

func _initialize() -> void:
	call_deferred("run")

func tex(name: String) -> Texture2D:
	var image = Image.load_from_file(ProjectSettings.globalize_path(DIR + name))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func label(text: String, at: Vector2) -> void:
	var l = Label.new(); l.text = text; l.position = at
	l.add_theme_font_override("font", font); l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", Color("4a3b22"))
	view.add_child(l)

func cell_bg(k: int) -> void:
	var bg = ColorRect.new(); bg.color = Color("d9c99a") if k % 2 == 0 else Color("d3c290")
	bg.position = Vector2((k % 2) * CELL.x, int(k / 2) * CELL.y); bg.size = CELL; bg.z_index = -20
	view.add_child(bg)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var layout = JSON.parse_string(FileAccess.get_file_as_string(DIR + "larva_layout.json"))
	font = load("res://assets/ChineseFont.ttc")
	view = SubViewport.new(); view.size = Vector2i(CELL * 2); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(view)
	for k in 4: cell_bg(k)
	label("毛毛虫 · 四帧整只动画", Vector2(20, 14)); label("毛毛虫 · 分节波浪蠕动", Vector2(CELL.x + 20, 14))
	label("蛴螬 · 四帧蜷动", Vector2(20, CELL.y + 14)); label("蝉若虫 · 部件骨架爬行", Vector2(CELL.x + 20, CELL.y + 14))
	for f in layout.crawl_frames: crawl_frames.append(tex(f))
	for f in layout.grub_frames: grub_frames.append(tex(f))
	crawl_sprite = Sprite2D.new(); crawl_sprite.scale = Vector2.ONE * float(layout.crawl_scale); view.add_child(crawl_sprite)
	grub_sprite = Sprite2D.new(); grub_sprite.scale = Vector2.ONE * float(layout.grub_scale); grub_sprite.position = Vector2(CELL.x * 0.5, CELL.y * 1.55); view.add_child(grub_sprite)
	# 分节：头在最前、压在上面；各节按自然长度从头往后排。
	seg_root = Node2D.new(); view.add_child(seg_root)
	var order: Array = layout.segments
	for i in order.size():
		var sprite = Sprite2D.new(); sprite.texture = tex(order[i].file); sprite.z_index = order.size() - i
		sprite.scale = Vector2.ONE * float(layout.segment_scale)
		seg_root.add_child(sprite)
		segments.append([sprite, float(order[i].length) * float(layout.segment_scale)])
	nymph = Rig.new(); view.add_child(nymph)
	nymph.setup({"rig": DIR + "nymph_rig.json"})
	nymph.scale = Vector2.ONE * float(layout.nymph_scale)
	for f in int(SECONDS * FPS):
		var t := float(f) / FPS
		pose(t)
		await process_frame; await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(OUT + "%04d.png" % f)
	print("LARVA FRAMES ", int(SECONDS * FPS))
	quit()

func pose(t: float) -> void:
	# 四帧整只：每帧 0.15 秒，身体缓缓往前爬（到顶再从底下出来）。
	var k := int(t / 0.15) % crawl_frames.size()
	crawl_sprite.texture = crawl_frames[k]
	crawl_sprite.position = Vector2(CELL.x * 0.5, CELL.y * 0.62 - fmod(t * 14.0, 120.0))
	# 蛴螬四帧蜷动：慢一些，每帧 0.3 秒。
	grub_sprite.texture = grub_frames[int(t / 0.3) % grub_frames.size()]
	# 分节波浪：收缩波从尾往头传，收缩处节间距变小、节略宽；整条轻轻左右摆。
	var period := 1.2
	var wave := fmod(t, period) / period
	var n := segments.size()
	var y := 0.0
	var head := Vector2(CELL.x * 1.5, CELL.y * 0.28 - fmod(t * 14.0, 120.0) + 60.0)
	for i in n:
		var sprite: Sprite2D = segments[i][0]
		var place := 1.0 - float(i) / maxf(1.0, n - 1.0) # 头 1，尾 0
		var bump := exp(-pow((place - wave) * 5.0, 2.0)) # 波峰所在处
		var squeeze := 1.0 - 0.38 * bump
		if i > 0: y += segments[i - 1][1] * 0.5 * squeeze + segments[i][1] * 0.5 * squeeze
		sprite.position = head + Vector2(5.0 * sin(TAU * t / 2.4 + i * 0.45), y)
		sprite.scale = Vector2.ONE * sprite.scale.y
		sprite.scale.x = sprite.scale.y * (1.0 + 0.12 * bump)
	# 蝉若虫：用成虫同一套骨架爬行，原地慢慢转一圈方向。
	nymph.position = Vector2(CELL.x * 1.5, CELL.y * 1.5)
	nymph.rotation = 0.35 * sin(TAU * t / 8.0)
	nymph.pose("crawl", t * 0.8)
