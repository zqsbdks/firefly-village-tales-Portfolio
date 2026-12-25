extends RefCounted
## 虫子的体型图标和标记图标（共用组件，2026-11-11 用户看斗虫录像后要：名牌上有体型，带上远古、融合、异色、蛊王、精养、传说这些标记）。
## 斗虫的对决画面、打斗名牌、胜利画面先用；虫箱、图鉴、派虫界面以后接同一个（接法见 docs/systems/斗虫画面.md“体型和标记”一节）。
## 出处（游戏档案 §14）：标记「蛊王」养蛊瓮里活到最后的那只、「精养」六项都喂满；异色：新得到的虫小概率颜色不同；
## 远古虫：琥珀碎块复苏的那一类；融合虫：两只融合出来的；传说虫：虫表里标了传说的（金蝉）。
## 全部是不带字的图形（用户同日：以后出多语言版，画面里尽量不出现文字）：
##   传说 月桂环、远古 琥珀里的虫、融合 两股旋涡合成一个、异色 闪光星、蛊王 瓮上一顶小王冠、精养 盛满的食碗；
##   体型是一只虫的剪影加五格刻度（特小 1 格 … 特大 5 格）。
## 出图的图标到了放 ICON_DIR/<编号>.png、size_<1～5>.png，有图就画图；没图时用这里程序画的简单图形占位。
## 鼠标停上去的全名和说明走文本表（battle.badge.<编号>.name / .text、battle.size.<1～5>）。
## 画的时候不改画布的变换（调用方可能正画在歪着的名牌上）。

const Loc = preload("res://runtime/localization.gd")
const ICON_DIR := "res://assets/ui/insect_badges/"
## 编号 → 底色。ORDER 是并排显示的顺序。
const BADGES := {
	"legendary": Color("b8862b"), "ancient": Color("8a5a2b"), "fused": Color("6a4c93"),
	"shiny": Color("2f8f83"), "gu_king": Color("a2352b"), "well_fed": Color("5d8a2f"), "pedigree": Color("3f5f8a"),
}
const ORDER := ["legendary", "ancient", "fused", "shiny", "gu_king", "well_fed", "pedigree"] ## 名门（2026-11-12 补）：连续繁殖到第 5 代起的血统
const SIZE_STEPS := [0.55, 0.75, 1.0, 1.25, 1.5] ## 特小、小、中、大、特大
const INK := Color("3c2a1c")
const PAPER := Color("f3ead1")


## 体型第几档（1 特小 … 5 特大；按虫表的体型倍率，不是斗盆里换算过视距的大小）。
static func size_level(size: float) -> int:
	var best := 3; var gap := 9.0
	for i in SIZE_STEPS.size():
		if absf(float(SIZE_STEPS[i]) - size) < gap: gap = absf(float(SIZE_STEPS[i]) - size); best = i + 1
	return best


## 体型的叫法（文本表 battle.size.<档>；说明、鼠标提示用，画面上用图标）。
static func size_name(size: float) -> String:
	return Loc.t("battle.size." + str(size_level(size)))


## 这只虫带哪些标记（编号，按 ORDER 排）。info 认这些字段，有哪个算哪个：
## ancient、legendary（虫种资料）、shiny、fused（或有 parts：融合虫）、marks（个体标记编号 gu_king、well_fed）。
static func of(info: Dictionary) -> Array:
	var got := {}
	if info.get("legendary", false): got["legendary"] = true
	if info.get("ancient", false): got["ancient"] = true
	if info.get("fused", false) or info.has("parts") or str(info.get("partner", "")) != "": got["fused"] = true
	if info.get("shiny", false): got["shiny"] = true
	for m in info.get("marks", []):
		if BADGES.has(str(m)): got[str(m)] = true
	if info.get("pedigree", false) or "名门" in info.get("mark_names", []) or int(info.get("generation", 0)) >= 5: got["pedigree"] = true
	return ORDER.filter(func(id): return got.has(id))


static func name_of(id: String) -> String: return Loc.t("battle.badge." + id + ".name") if BADGES.has(id) else id
static func text_of(id: String) -> String: return Loc.t("battle.badge." + id + ".text") if BADGES.has(id) else ""


## 贴图留在这张表里不放（画布只记贴图的编号，画完就松手的话贴图被回收，画出来是一块白）。
static var _textures := {}
static func _icon(name: String) -> Texture2D:
	if _textures.has(name): return _textures[name]
	var path := ICON_DIR + name + ".png"
	_textures[name] = load(path) if ResourceLoader.exists(path) else null
	return _textures[name]


## 一个标记图标：r 是方框（边长 r.size.x）。7 种标记都有出图了（2026-11-15 名门 pedigree 到齐），程序画的底色方块加白色图形已删；没图不画。
static func draw_one(ci: CanvasItem, id: String, r: Rect2, alpha: float = 1.0) -> void:
	if not BADGES.has(id): return
	var icon := _icon(id)
	if icon != null: ci.draw_texture_rect(icon, r, false, Color(1, 1, 1, alpha))


## 并排占多宽（像素）：h 是图标边长。
static func width(badges: Array, h: float) -> float:
	return badges.size() * (h + h * 0.18)


## 在自己画的画布上画一排标记图标，从 at（左上角）往右排；返回画了多宽。font 留着兼容旧调用，不用。
static func draw(ci: CanvasItem, _font: Font, at: Vector2, badges: Array, h: float, alpha: float = 1.0) -> float:
	var x := at.x
	for id in badges:
		if not BADGES.has(str(id)): continue
		draw_one(ci, str(id), Rect2(Vector2(x, at.y), Vector2(h, h)), alpha)
		x += h + h * 0.18
	return x - at.x


## 体型图标：一只虫的剪影加五格刻度，亮几格就是第几档（特小 1 … 特大 5）。size 可以是档数 1～5，也可以是体型倍率。
## at 是左上角、h 是高；返回画了多宽。font 留着兼容旧调用，不用。
static func draw_size(ci: CanvasItem, _font: Font, at: Vector2, size: Variant, h: float, alpha: float = 1.0) -> float:
	var lv := 0
	if size is int: lv = int(size)
	elif size is float: lv = size_level(float(size))
	if lv <= 0: return 0.0
	var icon := _icon("size_%d" % lv)
	var w := h * 2.3
	if icon != null:
		ci.draw_texture_rect(icon, Rect2(at, Vector2(w, h)), false, Color(1, 1, 1, alpha)); return w
	var ink := Color(INK, alpha)
	ci.draw_rect(Rect2(at, Vector2(w, h)), Color(PAPER.darkened(0.06), alpha))
	ci.draw_rect(Rect2(at, Vector2(w, h)), Color(INK, 0.75 * alpha), false, 1.5)
	# 虫的剪影：头、身两个椭圆加三对短足。
	var c := at + Vector2(h * 0.5, h * 0.5)
	ci.draw_circle(c + Vector2(0, -0.2) * h, h * 0.13, ink)
	ci.draw_circle(c + Vector2(0, 0.1) * h, h * 0.2, ink)
	for s in [-1.0, 1.0]:
		for dy in [-0.1, 0.08, 0.26]:
			ci.draw_line(c + Vector2(s * 0.12, dy) * h, c + Vector2(s * 0.36, dy + 0.06) * h, ink, maxf(1.0, h * 0.06))
	# 五格刻度：从矮到高，亮的实心、没亮的只有一圈线。
	for i in 5:
		var bh := h * (0.24 + 0.11 * i)
		var bar := Rect2(at + Vector2(h * 1.0 + i * h * 0.24, h * 0.86 - bh), Vector2(h * 0.17, bh))
		if i < lv: ci.draw_rect(bar, ink)
		else: ci.draw_rect(bar, Color(INK, 0.35 * alpha), false, 1.0)
	return w


## 一个标记的小控件（自己画图形，鼠标停上去显示全名和说明）。
class Chip extends Control:
	var badge := ""
	var level := 0
	func _draw() -> void:
		var owner_script = load("res://ui/components/insect_badges.gd")
		if level > 0: owner_script.draw_size(self, null, Vector2.ZERO, level, size.y)
		else: owner_script.draw_one(self, badge, Rect2(Vector2.ZERO, Vector2(size.y, size.y)))


## 给用控件搭的界面（虫箱、图鉴、派虫列表）：一排标记小控件，鼠标停上去显示全名和说明。font 留着兼容旧调用，不用。
static func chips(badges: Array, _font: Font = null, h: int = 18) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	for id in badges:
		if not BADGES.has(str(id)): continue
		var chip := Chip.new()
		chip.badge = str(id); chip.custom_minimum_size = Vector2(h, h)
		chip.tooltip_text = name_of(str(id)) + "
" + text_of(str(id))
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(chip)
	return row


## 体型的小控件（剪影加五格刻度），鼠标停上去显示体型的叫法。
static func size_chip(size: float, h: int = 18) -> Control:
	var chip := Chip.new()
	chip.level = size_level(size); chip.custom_minimum_size = Vector2(h * 2.3, h)
	chip.tooltip_text = size_name(size)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	return chip
