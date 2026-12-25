extends SceneTree
## 崖套件（高台的北沿、东西两侧、南面石壁、凸角、内凹角）的布局参考图和切图。不用窗口也能跑：
## Godot_console --headless --path . --script res://tools/art/map_format/cliff_kit.gd -- guide
##   画布局参考图 art_work/village_c_tilemap_20261105/guides/cliff_kit_guide.png：12×8 格（每格 128 像素）的 L 形高台。
## Godot_console --headless --path . --script res://tools/art/map_format/cliff_kit.gd -- cut <原图> [季节]
##   ChatGPT 照参考图画好的原图（台子以外和顶面中间是纯品红）→ 按 RECTS 切件，排成套件图
##   assets/map_format/cliff_kit/<季节>/cliff_kit.png（每格 64 像素，排法见 map_cliff.gd 的 KIT）。末尾加 debug 另存切框图到 .test_runs/。
## 高台形状（格）：上半块 1～3 行、1～10 列；左下块 4～5 行、1～5 列；南边下面两格是石壁。
## 这样北沿、西侧、东侧、西南凸角、东南凸角、南面直段、内凹角（石壁西头顶着左下块的东侧）都各有一处。

const Kit := preload("res://tools/art/map_format/map_cliff.gd")
const GUIDE := "res://art_work/village_c_tilemap_20261105/guides/cliff_kit_guide.png"
const OUT := "res://assets/map_format/cliff_kit/"
const G := 128
const COLS := 12
const ROWS := 8


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "guide":
		_guide()
	elif a[0] == "cut":
		_cut(a[1], a[2] if a.size() > 2 else "spring")
	quit()


## 顶面的格
static func top_cells() -> Dictionary:
	var out := {}
	for y in range(1, 4):
		for x in range(1, 11):
			out[Vector2i(x, y)] = true
	for y in range(4, 6):
		for x in range(1, 6):
			out[Vector2i(x, y)] = true
	return out


## 参考图：灰 = 台子外的低处，白 = 顶面中间（都要画成品红），黄 = 草沿，棕 = 石壁；细线是格子。
func _guide() -> void:
	var top := top_cells()
	var img := Image.create(COLS * G, ROWS * G, false, Image.FORMAT_RGBA8)
	img.fill(Color("9a9a9a"))
	for c in top:
		var rim := false
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			if not top.has(c + d):
				rim = true
		img.fill_rect(Rect2i(c * G, Vector2i(G, G)), Color("e8d36a") if rim else Color.WHITE)
		if not top.has(c + Vector2i.DOWN):
			img.fill_rect(Rect2i((c + Vector2i.DOWN) * G, Vector2i(G, 2 * G)), Color("a8743f"))
	for x in COLS + 1:
		img.fill_rect(Rect2i(x * G - 1, 0, 2, ROWS * G), Color(0, 0, 0, 0.35))
	for y in ROWS + 1:
		img.fill_rect(Rect2i(0, y * G - 1, COLS * G, 2), Color(0, 0, 0, 0.35))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GUIDE.get_base_dir()))
	img.save_png(ProjectSettings.globalize_path(GUIDE))
	print("GUIDE ", GUIDE)


## 切图：ChatGPT 没有严格照格子画（草沿宽窄、石壁高低和参考图有出入），所以每件按画上的实际位置切（RECTS），
## 统一缩到 0.55（画上 116 像素 = 游戏一格 64 像素）：石壁连草沿缩完正好 2.5 格高，和商店街的崖一样。
## 季节版先按有画的范围对齐到春天那张，再用同样的位置切。debug 时另存一张画了切框的图。
const P := 116
const SPRING_RAW := "res://art_work/village_c_tilemap_20261105/raw/cliff_kit_01.png"
const RECTS := {
	"nw": Rect2i(90, 150, P, P), "n": Rect2i(420, 150, 6 * P, P), "n_m": Rect2i(420, 150, 6 * P, P),
	"ne": Rect2i(1340, 150, P, P), "e": Rect2i(1340, 266, P, P),
	"e_c": Rect2i(408, 450, P, P), "w_c": Rect2i(408, 450, P, P),
	"sw": Rect2i(90, 517, P, 3 * P), "s": Rect2i(640, 382, 6 * P, 3 * P), "s_m": Rect2i(640, 382, 6 * P, 3 * P),
	"se": Rect2i(1340, 382, P, 3 * P), "cw": Rect2i(524, 382, P, 3 * P), "ce": Rect2i(524, 382, P, 3 * P),
	"w": Rect2i(90, 266, P, 2 * P),
}


func _cut(raw_path: String, season: String) -> void:
	var raw := _clean(raw_path)
	if season != "spring":
		raw = _align(raw, _clean(SPRING_RAW))
	var kit := Image.create(Kit.KIT_SIZE.x * Kit.PX, Kit.KIT_SIZE.y * Kit.PX, false, Image.FORMAT_RGBA8)
	for piece in Kit.KIT:
		var p: Dictionary = Kit.KIT[piece]
		var part := raw.get_region(RECTS[piece])
		part.resize(p.size.x * Kit.PX, p.size.y * Kit.PX, Image.INTERPOLATE_LANCZOS)
		if p.get("flip", false):
			part.flip_x()
		kit.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), p.at * Kit.PX)
	var path := OUT + season + "/cliff_kit.png"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	kit.save_png(ProjectSettings.globalize_path(path))
	print("KIT ", path, " ", kit.get_size())
	if OS.get_cmdline_user_args().has("debug"):
		var dbg := raw.duplicate()
		for piece in RECTS:
			var r: Rect2i = RECTS[piece]
			for x in range(r.position.x, r.end.x):
				for y in [r.position.y, r.end.y - 1]:
					dbg.set_pixel(x, y, Color.RED)
			for y in range(r.position.y, r.end.y):
				for x in [r.position.x, r.end.x - 1]:
					dbg.set_pixel(x, y, Color.RED)
		dbg.save_png(ProjectSettings.globalize_path("res://.test_runs/cliff_kit_debug.png"))


## 去掉品红底（边上混了品红的像素按品红含量估出透明度、减掉品红，同 prepare_season_art.gd）。
func _clean(path: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var s := minf(c.r, c.b) - c.g
			if c.r > 0.75 and c.b > 0.75 and c.g < 0.35:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif s >= 0.15:
				var a := clampf(1.0 - s, 0.05, 1.0)
				img.set_pixel(x, y, Color((c.r - s) / a, c.g / a, (c.b - s) / a, c.a * a))
	return img


## 季节版的有画范围缩放、平移到春天那张的有画范围。
func _align(img: Image, spring: Image) -> Image:
	var want := spring.get_used_rect()
	var art := img.get_region(img.get_used_rect())
	art.resize(want.size.x, want.size.y, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(spring.get_width(), spring.get_height(), false, Image.FORMAT_RGBA8)
	out.blit_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), want.position)
	return out
