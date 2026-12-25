extends RefCounted
## 奶奶的持家手记一页的样子（2026-11-16 用户：界面不要全是文字、看着简陋）：
## 手写的字（现有楷体加轻微倾斜和墨色，不另下载字体）、旧纸（手账内页加一截胶带、右下折角、几点旧水渍）、
## 每页一排两三格小插图（专门的手绘插图缺图，先用物品、界面图标拼，规格见 docs/gameplay/祖父母线.md 第十一节）、
## 关键词和按键用红笔划出来。教程便签（farm.gd _show_tip）和手账“奶奶的手记”页（notebook.gd _handbook）共用。
const UiSkin = preload("res://ui/components/ui_skin.gd")
const Loc = preload("res://runtime/localization.gd")
const Guide = preload("res://ui/clear_farm/guide.gd")

const INK := Color("2f2a36")      # 墨色：偏蓝黑
const RED := "b8322a"             # 红笔
const FADED := Color("8a6a4a")
const SLANT := 0.18               # 字往右斜的程度
const TAPES := ["ur_tape_yellow", "ur_tape_mint", "ur_tape_pink"]

## 每页的小插图：物品编号（取物品图标）、"ui:<界面图名>"、"res:<图片路径>" 或 "pic:<手记插图名>"（assets/ui/handbook/pic_*.png，铅笔淡彩小速写）。
## 2026-11-16 用户：配图看不出意思——每页只放一张、和正文直接对应的手记插图（种子袋那页就是一只种子袋），不相关的不放。
const PICTURES := {
	"day1_farm": ["pic:hoe"], "prob_water": ["pic:watering_can"], "day1_tools": ["pic:axe"],
	"day1_seedbag": ["pic:seed_bag"], "day1_ship": ["pic:ship_box"],
	"week_rain": ["pic:rain_field"], "prob_season": ["pic:flower"], "prob_seeds": ["pic:seedbag_empty"],
	"day1_sleep": ["pic:bed_moon"], "week_stamina": ["pic:riceball"], "prob_stamina": ["pic:yawn"],
	"prob_bag_full": ["pic:bag_full"], "week_mail": ["pic:mailbox"], "prob_tool": ["pic:pickaxe"],
	"week_villager": ["pic:talk"], "week_journal": ["pic:notice_board"],
	"prob_keeper": ["pic:counter_empty"], "prob_closed": ["pic:door_closed"],
	"week_insects": ["pic:net_bug"], "pad_search": ["pic:gamepad"], "week_dojo": ["pic:battle_tower"], "battle_first": ["pic:bugs_duel"],
	"path_cage": ["pic:bug_box"], "path_detail": ["pic:bug_box"], "path_bag": ["pic:bug_box"], "path_practice": ["pic:bugs_duel"],
	"week_fishing": ["pic:rod_cast"], "week_cooking": ["pic:stove"], "week_old_mine": ["pic:mine_ladder"], "week_ranch": ["pic:hen"],
	"week_forage": ["pic:forage"], "week_trees": ["pic:tree_sapling"], "week_pet": ["pic:pet"], "week_decor": ["pic:decor"],
	"week_greenhouse": ["pic:greenhouse"], "week_museum": ["pic:museum"]}
const INK_MINE := Color("2a4a80")  # 主角的字：蓝墨水
const SLANT_MINE := 0.06           # 主角的字几乎不斜

static var _fonts := {}


## 手写体：现有的楷体（Notebook.title_font）斜一点。
static func hand_font(base: Font, slant: float = SLANT) -> Font:
	var key := [base, slant]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = base
		f.variation_transform = Transform2D(Vector2(1, 0), Vector2(-slant, 1), Vector2.ZERO)
		_fonts[key] = f
	return _fonts[key]


## 这页是奶奶写的还是主角接着写的：字迹（奶奶用楷体斜着写、墨色偏黑；主角用界面字体、蓝墨水）。
static func mine(id: String) -> bool:
	return not id in Guide.GRANDMA and id.begins_with("note.") == false


static func page_font(farm, id: String) -> Font:
	return hand_font(farm.font, SLANT_MINE) if mine(id) else hand_font(farm.Notebook.title_font())


static func page_ink(id: String) -> Color:
	return INK_MINE if mine(id) else INK


## 页眉：只写这页的标题（2026-11-16 用户：“奶奶的持家手记 · 我记的 · 种子袋”看不懂；出处靠字迹和纸张区分）。
static func head(id: String) -> String:
	return Guide.title(id)


## 一格插图的图（没有就是 null，那一格不画）。
static func icon(farm, entry: String) -> Texture2D:
	if entry.begins_with("pic:"):
		var path := "res://assets/ui/handbook/pic_%s.png" % entry.substr(4)
		return load(path) if ResourceLoader.exists(path) else null
	if entry.begins_with("ui:"): return UiSkin.tex(entry.substr(3))
	if entry.begins_with("res:"): return load(entry.substr(4)) if ResourceLoader.exists(entry.substr(4)) else null
	var tex = farm.Notebook.item_icon(farm, entry)
	if tex == null and ResourceLoader.exists("res://assets/items/tool/%s_icon.png" % entry): tex = load("res://assets/items/tool/%s_icon.png" % entry)  # 工具没进物品美术表
	return tex


## 一排小插图：每格一张贴在纸上的小画（白边、左右歪一点）。
static func strip(farm, id: String, cell: float, vertical := false) -> BoxContainer:
	var row: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	row.name = "GrandmaPictures"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(cell * 0.35))
	var i := 0
	for entry in PICTURES.get(id, []):
		var tex := icon(farm, str(entry))
		if tex == null: continue
		var frame := PanelContainer.new()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := StyleBoxFlat.new()
		box.bg_color = Color("fbf6e8")
		box.border_color = Color("cbb68c")
		box.set_border_width_all(1)
		box.set_content_margin_all(2)
		box.shadow_color = Color(0.3, 0.2, 0.1, 0.18)
		box.shadow_size = 1
		box.shadow_offset = Vector2(1, 1)
		frame.add_theme_stylebox_override("panel", box)
		var pic := TextureRect.new()
		pic.texture = tex
		pic.custom_minimum_size = Vector2(cell, cell)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(pic)
		frame.pivot_offset = Vector2(cell + 4.0, cell + 4.0) / 2.0
		frame.rotation = deg_to_rad(-3.0 if i % 2 == 0 else 2.5)
		row.add_child(frame)
		i += 1
	return row


## 这一页的字（BBCode）：按键（{use_tool} 这些占位换成当前键位）和这页的关键词（文本表 guide.kw.<编号>，| 隔开）用红笔划出来。
static func ink(farm, id: String) -> String:
	var raw := Loc.t("guide." + id)
	# 主角后补、原文没写跟谁学的（捉虫到练习赛一路那几步本来是界面提示），开头补一句“跟××学的：”
	if Guide.TEACHER.has(id) and not raw.begins_with(Loc.t("guide.ui.learned_from", {"who": Guide.TEACHER[id]}).substr(0, 1)):
		raw = Loc.t("guide.ui.learned_from", {"who": Guide.TEACHER[id]}) + raw
	var out := ""
	var at := 0
	var re := RegEx.create_from_string("\\{[^}]+\\}")
	for m in re.search_all(raw):
		out += _esc(raw.substr(at, m.get_start() - at))
		out += _red(_esc(str(farm.binds.fill(m.get_string()))).replace(" ", char(0xA0)))  # 按键名不在中间折行
		at = m.get_end()
	out += _esc(raw.substr(at))
	var kw := Loc.t("guide.kw." + id)
	if kw.begins_with("【"): kw = ""
	for word in kw.split("|", false):
		var w := _esc(word)
		var pos := out.find(w)
		if pos >= 0 and not _inside_tag(out, pos): out = out.substr(0, pos) + _red(w) + out.substr(pos + w.length())
	return out


static func _esc(text: String) -> String:
	return text.replace("[", "[lb]")


static func _red(text: String) -> String:
	return "[color=#%s][u]%s[/u][/color]" % [RED, text]


## 这个位置是不是在已经划过的红字里（免得一个词套两层）。
static func _inside_tag(text: String, pos: int) -> bool:
	return text.substr(0, pos).count("[color=") > text.substr(0, pos).count("[/color]")


## 写字的那块：自动折行、内容多高就多高。
static func ink_label(farm, id: String, size: int, width: float) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size = Vector2(width, 0)
	label.add_theme_font_override("normal_font", page_font(farm, id))
	label.add_theme_font_size_override("normal_font_size", int(farm.settings.ui_size(size)) if farm.settings.has_method("ui_size") else size)
	label.add_theme_color_override("default_color", page_ink(id))
	label.add_theme_constant_override("line_separation", 3)
	return label


## 弹页右上角的关闭图标（2026-11-16 用户：要明显、图标不写字）：一枚小圆纸片上画个墨叉，悬停时放大变红。
class CloseMark extends Control:
	var on_press: Callable
	var hot := false

	func _init(press: Callable) -> void:
		on_press = press
		custom_minimum_size = Vector2(16, 16)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(_hover.bind(true))
		mouse_exited.connect(_hover.bind(false))

	func _hover(on: bool) -> void:
		hot = on
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			on_press.call()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 * (1.12 if hot else 1.0)
		var mark: Texture2D = UiSkin.tex("ur_close_mark_hot" if hot else "ur_close_mark")  # 2026-11-18 正式图（常态深棕叉、悬停朱红叉）；缺图退回程序画
		if mark != null:
			draw_texture_rect(mark, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
			return
		draw_circle(c + Vector2(0.6, 0.8), r, Color(0.3, 0.2, 0.1, 0.22))
		draw_circle(c, r, Color("fbf6e8"))
		draw_arc(c, r - 0.5, 0.0, TAU, 24, Color("b49a6c"), 1.0, true)
		var k := r * 0.42
		var ink := Color("#" + RED) if hot else INK
		draw_line(c - Vector2(k, k), c + Vector2(k, k), ink, 1.8, true)
		draw_line(c + Vector2(-k, k), c + Vector2(k, -k), ink, 1.8, true)


## 旧纸的装饰：顶上一截胶带、右下折角、几点淡水渍（按页编号固定位置）。盖在纸上，不挡点击、不占排版。
class Deco extends Control:
	var key := ""
	var tape: Texture2D

	func _init(page_id: String) -> void:
		key = page_id
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		tape = UiSkin.tex(TAPES[posmod(page_id.hash(), TAPES.size())])

	func set_page(page_id: String) -> void:
		key = page_id
		tape = UiSkin.tex(TAPES[posmod(page_id.hash(), TAPES.size())])
		queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x < 20.0: return
		var rng := RandomNumberGenerator.new()
		rng.seed = key.hash()
		for i in 2:  # 旧水渍：几团叠在一起的淡黄褐色，不描边
			var c := Vector2(rng.randf_range(0.2, 0.85) * s.x, rng.randf_range(0.25, 0.8) * s.y)
			for j in 4:
				draw_circle(c + Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-5.0, 5.0)), rng.randf_range(4.0, 9.0), Color(0.62, 0.45, 0.2, 0.035))
		# 右下折角：一块翻起来的纸角和底下的阴影
		var k := minf(16.0, s.y * 0.25)
		var br := s + Vector2(4, 4)
		draw_colored_polygon(PackedVector2Array([br - Vector2(k, 0), br - Vector2(0, k), br]), Color("6b4a32").darkened(0.2) * Color(1, 1, 1, 0.35))
		draw_colored_polygon(PackedVector2Array([br - Vector2(k, 0), br - Vector2(0, k), br - Vector2(k, k)]), Color("e6d6b0"))
		draw_line(br - Vector2(k, 0), br - Vector2(0, k), Color("b49a6c"), 1.0)
		# 顶上一截胶带（斜贴）
		if tape != null:
			var w := 46.0
			var h := w * tape.get_height() / maxf(1.0, tape.get_width())
			draw_set_transform(Vector2(s.x * 0.62, -h * 0.55), deg_to_rad(-4.0), Vector2.ONE)
			draw_texture_rect(tape, Rect2(Vector2.ZERO, Vector2(w, h)), false, Color(1, 1, 1, 0.85))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
