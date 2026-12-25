extends RefCounted
## 手账（用户 2026-11-08）：主角随身带的本子。左页是列表，右页是详情，右边缘一排索引贴用来翻页。
## 原来的暂停菜单、背包、成就窗口、社交和日历都并进来了；界面不照搬星露谷（用户：做得一样一看就是抄袭）。
## 这里只摆界面：读 farm.state / farm.session 的视图，改东西一律走 farm 上已有的入口（_command、_toggle_gore 等）。
## 封皮、纸色、索引贴的颜色是占位，做美术时和地图用同一套画风换掉（用户 2026-11-08：布局这轮定，画风做美术时定）。
const Config = preload("res://runtime/game_config.gd")
const InsectBadges = preload("res://ui/components/insect_badges.gd")
const BattleText = preload("res://ui/battle/battle_text.gd")
const World = preload("res://runtime/clear_world.gd")
const Village = preload("res://runtime/villagers.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const SettingsPage = preload("res://ui/clear_farm/settings_page.gd")
const Loc = preload("res://runtime/localization.gd")
const FocusNav = preload("res://ui/components/focus_nav.gd")
const CodexBook = preload("res://runtime/codex_book.gd")
const MainStory = preload("res://runtime/main_story.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")

## notes 随手记（2026-11-13 教程与引导：主角自己记的小窍门和想做的事，就是“小贴士”页）
const JournalNotes = preload("res://ui/clear_farm/journal_notes.gd")
## handbook 奶奶的手记（2026-11-16 用户定：教程都是翻开奶奶持家手记的一页，看过的页收在这里随时能翻，替代设置·提示与帮助的回看；最后几页是奶奶的巫女日记）
const PaperCards = preload("res://ui/clear_farm/paper_cards.gd")
const PAGES = [["bag", "背包"], ["notes", "随手记"], ["handbook", "奶奶的手记"], ["skills", "技能"], ["social", "村民"], ["codex", "图鉴"], ["craft", "制作"], ["collection", "收集"],
	["achievements", "成就"], ["calendar", "日历"], ["map", "地图"], ["settings", "设置"], ["exit", "退出"]]
## 没有 icon_<页> 图的页签借现成图标（2026-11-12 爷爷的笔记用信纸图标）。
const TAB_ICONS := {"handbook": "handbook/icon_handbook"}  # 页签图标按 icon_<页>（2026-11-16 奶奶的手记专门图标 handbook/icon_handbook 接上）
const PAPER = Color("f3ead2")
const PAPER_EDGE = Color("d9c8a0")
const COVER = Color("6b4a32")
const COVER_EDGE = Color("3f2a1c")
const INK = Color("3b3326")
const FADED = Color("8a7a5c")
const PICKED = Color("fff1b8")
const TAB_COLORS = [Color("e9b8a8"), Color("e8d29a"), Color("b9d6a8"), Color("a8cfd6"), Color("c8b8e0")]
const SEASONS = {"spring": "ui.season.spring", "summer": "ui.season.summer", "autumn": "ui.season.autumn", "winter": "ui.season.winter"}
const CAPTURE = {"net": "ui.capture.net", "grass": "ui.capture.grass", "hoe": "ui.capture.hoe", "leaves": "ui.capture.leaves", "stone": "ui.capture.stone", "shake": "ui.capture.shake", "honey": "ui.capture.honey",
	"lamp": "ui.capture.lamp", "puddle": "ui.capture.puddle", "bush": "ui.capture.bush", "amber": "ui.capture.amber", "breed": "ui.capture.breed", "tree": "ui.capture.tree", "shallow": "ui.capture.shallow", "hollow": "ui.capture.hollow"}
## 世界地图的位置照世界地图规划的示意图（docs/gameplay/map_sketches/world_plan_20261105.py），单位是示意图的像素。
const MAP_LAYOUT = {
	"farm": [412, 362, 80, 65], "shop_street": [300, 330, 100, 80], "sakurazaka": [204, 334, 80, 64], "furinkoji": [308, 250, 80, 64],
	"tadokoro_ranch": [508, 360, 80, 64], "misake": [320, 130, 144, 104], "cicada_forest": [408, 250, 120, 96],
	"shiomi_harbor": [292, 474, 112, 64], "shionone_beach": [428, 470, 120, 64], "cloud_onsen": [404, 58, 80, 56],
	"hinata_slope": [96, 194, 96, 72], "bamboo_grove": [232, 256, 64, 56], "bus_stop": [124, 350, 64, 32], "sea_slope": [308, 418, 80, 40],
	"jizo_path": [140, 280, 80, 40], "kyokyoku_trail": [96, 130, 72, 48], "reed_boardwalk": [560, 194, 80, 40],
	"cedar_forest": [544, 250, 112, 88], "mirror_lake": [540, 82, 120, 96], "star_crater": [72, 18, 96, 96],
	"aoba_gorge": [184, 102, 112, 80], "underground_stream": [184, 6, 112, 80]}
const MAP_SCALE = 0.46
## 手绘地图纸（2026-11-19，Q06）：照 MAP_LAYOUT 布局出的整张图，22 区各画了一块空白小牌子。
## MAP_TAG 是每块牌子在地图板上的中心和大小（地图板 600×538，原点同 MAP_LAYOUT 的 x-66、y-2），
## 由 tools/art/notebook_map/find_tags.py 从图上量出；地名、问号和红图钉都叠在牌子上。换图要重新量。
const MAP_PAPER = "res://assets/ui/notebook/world_map.png"
const MAP_TAG = {
	"shop_street": [279, 384, 60, 16], "misake": [308, 183, 58, 16], "shionone_beach": [447, 520, 59, 15], "tadokoro_ranch": [529, 389, 57, 15],
	"shiomi_harbor": [185, 525, 56, 15], "farm": [406, 389, 54, 15], "mirror_lake": [518, 96, 56, 14], "sakurazaka": [166, 397, 52, 15],
	"furinkoji": [281, 267, 56, 14], "hinata_slope": [83, 241, 49, 14], "cloud_onsen": [322, 84, 47, 14], "aoba_gorge": [165, 182, 47, 14],
	"jizo_path": [85, 305, 47, 14], "underground_stream": [188, 43, 45, 14], "reed_boardwalk": [530, 159, 45, 14], "kyokyoku_trail": [78, 162, 45, 14],
	"bus_stop": [67, 387, 45, 14], "star_crater": [69, 55, 46, 13], "cedar_forest": [540, 266, 46, 13], "cicada_forest": [410, 269, 44, 13],
	"bamboo_grove": [160, 254, 42, 11], "sea_slope": [237, 423, 37, 11]}
## 地图格子里写的短名（全名在右页）。
const MAP_SHORT = {"farm": "ui.notebook.map.short.farm", "shop_street": "ui.notebook.map.short.shop_street", "sakurazaka": "ui.notebook.map.short.sakurazaka", "furinkoji": "ui.notebook.map.short.furinkoji", "tadokoro_ranch": "ui.notebook.map.short.tadokoro_ranch",
	"misake": "ui.notebook.map.short.misake", "cicada_forest": "ui.notebook.map.short.cicada_forest", "shiomi_harbor": "ui.notebook.map.short.shiomi_harbor", "shionone_beach": "ui.notebook.map.short.shionone_beach", "cloud_onsen": "ui.notebook.map.short.cloud_onsen",
	"hinata_slope": "ui.notebook.map.short.hinata_slope", "bamboo_grove": "ui.notebook.map.short.bamboo_grove", "bus_stop": "ui.notebook.map.short.bus_stop", "sea_slope": "ui.notebook.map.short.sea_slope", "jizo_path": "ui.notebook.map.short.jizo_path",
	"kyokyoku_trail": "ui.notebook.map.short.kyokyoku_trail", "reed_boardwalk": "ui.notebook.map.short.reed_boardwalk", "cedar_forest": "ui.notebook.map.short.cedar_forest", "mirror_lake": "ui.notebook.map.short.mirror_lake", "star_crater": "ui.notebook.map.short.star_crater",
	"aoba_gorge": "ui.notebook.map.short.aoba_gorge", "underground_stream": "ui.notebook.map.short.underground_stream"}


## 页名能一个字一行竖着排的语言（中文、日文）；别的语言索引贴用图标。
const VERTICAL_LANGUAGES := ["zh", "ja"]


## 页名按当前语言（文本键 ui.notebook.page.<页>，简中写在 PAGES 里）。
static func page_name(page: String) -> String:
	if page == "flyleaf": return Loc.t("ui.journal.name")
	for p in PAGES:
		if p[0] == page: return Loc.wrap("ui.notebook.page." + page, str(p[1]))
	return page


static func ids() -> Array:
	return PAGES.map(func(p): return p[0])


## 翻到某一页（同一页重画时，左页的列表停在原来滚到的位置）。
static func open(farm, page: String) -> void:
	if not page in ids() and page != "flyleaf": page = "bag"
	var keep := -1
	if page == farm.book_page and farm.modal_kind == "book" and is_instance_valid(farm.book_left) and farm.book_left.get_parent() is ScrollContainer:
		keep = int(farm.book_left.get_parent().scroll_vertical)
	# 右页同理（设置页改键时列表很长，2026-11-09）：同一页同一栏重画时停在原来的位置。
	var keep_right := -1
	if page == farm.book_page and farm.modal_kind == "book" and is_instance_valid(farm.modal_body) and farm.modal_body.get_parent() is ScrollContainer:
		keep_right = int(farm.modal_body.get_parent().scroll_vertical)
	if page != "settings" and not farm.rebinding.is_empty():
		farm.rebinding = {}
		farm.bind_conflict = {}
	if farm.book_page == "flyleaf" and page != "flyleaf": farm._journal_intro_finish()  # 从扉页翻到别的页也算看完
	if page != farm.book_page:
		farm.book_pick = ""
		farm.book_detail = ""
		farm.book_spread = 0
	farm.book_page = page
	_frame(farm, page)
	match page:
		"bag": _bag(farm)
		"skills": _skills(farm)
		"social": _social(farm)
		"codex": _codex(farm)
		"craft": _craft(farm)
		"notes": _notes(farm)
		"handbook": _handbook(farm)
		"collection": _collection(farm)
		"achievements": _achievements(farm)
		"calendar": _calendar(farm)
		"map": _map(farm)
		"flyleaf": _flyleaf(farm)
		"settings": _settings(farm)
		"exit": _exit(farm)
	if keep > 0:
		var scroll: ScrollContainer = farm.book_left.get_parent()
		scroll.get_v_scroll_bar().changed.connect(func(): scroll.scroll_vertical = keep, CONNECT_ONE_SHOT)
	# 用手柄时翻页、重画后焦点先落到第一个（点了某一项时 farm 再落回原位置）。
	if farm.binds.last_device == "pad": FocusNav.focus_index(farm.modal, 0)
	if keep_right > 0 and farm.modal_body.get_parent() is ScrollContainer:
		var right_scroll: ScrollContainer = farm.modal_body.get_parent()
		right_scroll.get_v_scroll_bar().changed.connect(func(): right_scroll.scroll_vertical = keep_right, CONNECT_ONE_SHOT)


static func turn(farm, step: int) -> void:
	if not farm.started: return  # 标题画面里的手记只有设置页，翻页键、左右键不翻到别的页
	var list := ids()
	open(farm, str(list[posmod(list.find(farm.book_page) + step, list.size())]))


## 本子（2026-11-11 界面重设计，方案见 docs/gameplay/界面重设计.md）：深棕皮封、左右两页纸，右边缘一列图标索引贴，
## 当前页的贴片伸出更长、底色更饱和；farm.book_left 是左页正文，farm.modal_body 是右页正文。
## 点本子外面或再按手账键合上（在详情页时先回列表）。刚打开时本子翻开，换页签时翻页，同一页重画不放动画。
const TAB_TINTS = [Color("ffd0da"), Color("ffe7a0"), Color("c9ecc9"), Color("c4e4f6"), Color("e1cff4"), Color("ffd6b8")]
static var _instant := false      # 关了马上再开（从详情回列表）：不重播翻开动画
static var _shown_page := ""      # 上一次画的是哪一页：换了才翻页
static var _turned := false       # 这次是刚打开或刚翻到这一页（墨水线进度条只在这时画一遍）


## 标题、人名、鱼虫名用的手写感字体（收拢到 UiSkin.title_font）。
static func title_font() -> Font:
	return UiSkin.title_font()


## 不关本子重画当前页（从详情回列表用）。
static func reopen(farm) -> void:
	_instant = true
	open(farm, farm.book_page)
	_instant = false


## 这一页是不是分面翻的（村民名册、图鉴的列表）：上下键翻面。
static func paged(farm) -> bool:
	return farm.book_page in ["social", "codex"] and str(farm.book_detail) == ""


static func _frame(farm, page: String) -> void:
	var was_open: bool = (farm.modal_kind == "book" and is_instance_valid(farm.modal)) or _instant
	farm._close_modal()
	farm.held_keys.clear()
	farm.mouse_target = false
	farm.modal_kind = "book"
	farm.cancel_action = Callable()
	var modal := Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	farm.canvas.add_child(modal)
	farm.modal = modal
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.07, 0.04, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(_shade_input.bind(farm))
	modal.add_child(shade)
	var cover := PanelContainer.new()
	cover.name = "BookCover"
	cover.position = Vector2(18, 14)
	cover.size = Vector2(572, 332)
	cover.add_theme_stylebox_override("panel", _skin_hi("ur_book_cover", _skin("ui_book_cover", 11, _box(COVER, COVER_EDGE, 2, 5))))
	modal.add_child(cover)
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 5)
	cover.add_child(spread)
	var title := page_name(page)
	farm.book_left = _sheet(farm, spread, 1.35 if page in ["bag", "map", "calendar"] else 1.0, title, "", true)
	farm.modal_body = _sheet(farm, spread, 1.0, "", Loc.t("ui.notebook.footer", {"close_key": farm.binds.key_only("menu"), "prev_key": farm.binds.key_only("page_prev"), "next_key": farm.binds.key_only("page_next")}), false)
	var tabs := VBoxContainer.new()
	tabs.name = "BookTabs"
	tabs.position = Vector2(584, 26)
	tabs.add_theme_constant_override("separation", 0)  # 2026-11-22：14 个书签原来每个 24 高、间隔 1，底边到 375，“退出”切出画面；改 23 高、不留间隔，底边 348
	modal.add_child(tabs)
	for i in PAGES.size():
		var id: String = PAGES[i][0]
		var on := id == page
		var tab := Button.new()
		tab.name = "tab_" + id
		# 页签一律用图标（2026-11-11 画面里少用文字），页名在鼠标提示和页眉里
		var icon := UiSkin.tex(str(TAB_ICONS.get(id, "icon_" + id)))
		if icon != null:
			tab.icon = icon
			tab.expand_icon = true
			tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tab.add_theme_constant_override("icon_max_width", 15)
		else:
			tab.text = page_name(id).left(1)
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(42 if on else 29, 23)
		tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tab.add_theme_font_override("font", farm.font)
		tab.add_theme_font_size_override("font_size", 9)
		for key in ["normal", "hover", "pressed", "disabled"]:
			var tint: Color = TAB_TINTS[i % TAB_TINTS.size()] if on else (Color(0.94, 0.94, 0.94) if key == "hover" else Color.WHITE)
			var flat := _box(TAB_COLORS[i % TAB_COLORS.size()] if not on else PAPER, COVER_EDGE, 1, 1)
			var style := UiSkin.hi("ur_tab_%d" % (i % 6), -1, tint)
			tab.add_theme_stylebox_override(key, style if style != null else flat)
			tab.add_theme_color_override("font_color" if key == "normal" else "font_" + key + "_color", INK)
		tab.disabled = on
		tab.tooltip_text = page_name(id)
		tab.pressed.connect(farm.show_menu.bind(id))
		UiMotion.lively(tab)
		tabs.add_child(tab)
	if not farm.started: tabs.visible = false  # 标题画面打开的设置页（开局前）：只有这一页，不出别的页签
	farm.settings.fit_window(modal)  # 界面缩放（2026-11-09）
	var papers := [farm.book_left.get_meta("paper"), farm.modal_body.get_meta("paper")]
	_turned = not was_open or _shown_page != page
	if not was_open:
		UiMotion.open_book(cover, papers)
		UiMotion.rise(tabs)
	elif _shown_page != page and _shown_page != "":
		UiMotion.flip(papers[0], papers[1], ids().find(page) > ids().find(_shown_page))
	_shown_page = page


static func _shade_input(event: InputEvent, farm) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and is_instance_valid(farm.modal) and farm.modal_kind == "book":
		farm._cancel_modal()


## 一页纸：页眉（可空）、能上下滚的正文、页脚（可空）；返回正文那一栏（它的 meta "paper" 是这页纸本身）。
## left_side：左页的装订孔在右边（贴着中缝），纸图横着翻过来用。
static func _sheet(farm, parent: Control, ratio: float, header: String, footer: String, left_side := false) -> VBoxContainer:
	var paper := PanelContainer.new()
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paper.size_flags_stretch_ratio = ratio
	var page_style: StyleBox = UiSkin.hi_flipped("ur_book_page") if left_side else UiSkin.hi("ur_book_page")
	if page_style == null:
		page_style = _skin("ui_book_page", 9, _box(PAPER, PAPER_EDGE, 1, 8))
		if page_style is StyleBoxTexture:
			page_style = page_style.duplicate()
			page_style.content_margin_left = 16  # 左边有一排装订孔
	paper.add_theme_stylebox_override("panel", page_style)
	parent.add_child(paper)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	paper.add_child(column)
	if header != "":
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 4)
		var icon: Texture2D = null
		for p in PAGES:
			if page_name(p[0]) == header: icon = UiSkin.tex(str(TAB_ICONS.get(p[0], "icon_" + p[0])))
		if icon != null: head.add_child(_pic(icon, Vector2(16, 16)))
		var title_label := _title(farm, header, 14)
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title_label)
		column.add_child(head)
		column.add_child(_rule())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 3)
	body.set_meta("paper", paper)
	scroll.add_child(body)
	if footer != "": column.add_child(_ink(farm, footer, 8, FADED))
	return body


## 页眉下面、分节之间的一道淡墨线。
static func _rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(0.54, 0.48, 0.36, 0.45)
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## 手写感的标题字（页名、人名、鱼虫名）。
static func _title(farm, text: String, size: int = 13, color: Color = INK) -> Label:
	var label := _ink(farm, text, size, color)
	label.add_theme_font_override("font", title_font())
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


## 一张图，按给的大小等比放进去（图标、印章、头像）。
static func _pic(texture: Texture2D, size: Vector2) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = texture
	pic.custom_minimum_size = size
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 大图缩小显示时用多级缩小图（没生成的贴图 Godot 自动退回普通线性），不出锯齿
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return pic


## 新皮肤的高清样式，没有图退回 fallback。
static func _skin_hi(name: String, fallback: StyleBox, tint: Color = Color.WHITE) -> StyleBox:
	var s := UiSkin.hi(name, -1, tint)
	return s if s != null else fallback


## 图标 + 一行字（详情页里的生日、今天在哪、出没地点……）。
static func _fact(farm, icon_name: String, text: String, size: int = 10, color: Color = INK) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var icon := UiSkin.tex(icon_name)
	if icon != null: row.add_child(_pic(icon, Vector2(12, 12)))
	var label := _ink(farm, text, size, color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


## 详情页左上角的“返回”（箭头图标 + 字），按手账键也是返回。
static func _back_button(farm) -> Button:
	var b: Button = farm._button("‹ " + Loc.t("ui.notebook.back"), farm._book_back)
	b.name = "book_back"
	b.custom_minimum_size = Vector2(0, 20)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	farm.cancel_action = farm._book_back
	return b


## 列表分面翻的那一行：左右箭头和“第几面 / 共几面”。
static func _pager(farm, spread: int, spreads: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "book_pager"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 4)
	for step in [-1, 1]:
		var b := Button.new()
		b.name = "pager_prev" if step < 0 else "pager_next"
		b.icon = UiSkin.tex("ur_arrow_l" if step < 0 else "ur_arrow_r")
		b.expand_icon = true
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(18, 18)
		b.disabled = (step < 0 and spread <= 0) or (step > 0 and spread >= spreads - 1)
		if b.disabled: b.modulate.a = 0.35
		b.pressed.connect(farm._book_spread_turn.bind(step))
		UiMotion.lively(b, false)
		if step > 0:
			var at := _ink(farm, "%d / %d" % [spread + 1, spreads], 9, FADED)
			at.autowrap_mode = TextServer.AUTOWRAP_OFF
			row.add_child(at)
		row.add_child(b)
	return row


## 有手账皮肤图（assets/ui/）就用图，没有就用给的纯色框。
static func _skin(name: String, content: int, fallback: StyleBox, tint: Color = Color.WHITE) -> StyleBox:
	var s := UiSkin.box(name, content, tint)
	return s if s != null else fallback


static func _box(bg: Color, edge: Color, border: int, margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(border)
	s.set_content_margin_all(margin)
	return s


static func _ink(farm, text: String, size: int = 11, color: Color = INK) -> Label:
	var label: Label = farm._label(text, size)
	label.add_theme_color_override("font_color", color)
	return label


## 纸面上的按钮（和别的窗口同一套按钮，只换成纸色）。
static func _btn(farm, text: String, callback: Callable, picked := false) -> Button:
	var b: Button = farm._button(text, callback)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	var base: Color = PICKED if picked else Color("ebdfbf")
	for key in ["normal", "hover", "pressed", "disabled"]:
		var bg: Color = base if key == "normal" else base.darkened(0.06) if key == "hover" else base.darkened(0.14) if key == "pressed" else Color("e9e1cb")
		var s := _box(bg, Color("c0782a") if picked else Color("b39c74"), 2 if picked else 1, 0)
		s.content_margin_left = 6
		s.content_margin_right = 6
		# 2026-11-11 界面重设计：纸面上的条目是一张张小纸片——圆角、底下一道淡影
		s.set_corner_radius_all(4)
		s.shadow_color = Color(0.35, 0.25, 0.12, 0.22)
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, 1)
		b.add_theme_stylebox_override(key, s)
		b.add_theme_color_override("font_color" if key == "normal" else "font_" + key + "_color", FADED if key == "disabled" else INK)
	UiMotion.lively(b, false)
	return b


## 小方格（背包格子、图鉴格子、日历的日子）；callback 无效时只是个格子，点不了。
static func _cell(farm, text: String, callback: Callable, size: Vector2, bg: Color, edge: Color, border := 1) -> Button:
	var cell := Button.new()
	cell.text = text
	cell.focus_mode = Control.FOCUS_NONE
	cell.custom_minimum_size = size
	cell.clip_text = true
	cell.add_theme_font_override("font", farm.font)
	cell.add_theme_font_size_override("font_size", 8)
	cell.add_theme_constant_override("line_spacing", -2)
	for key in ["normal", "hover", "pressed", "disabled"]:
		var cell_style := _box(bg.darkened(0.06) if key == "hover" else bg, edge, border, 1)
		cell_style.set_corner_radius_all(3)
		cell.add_theme_stylebox_override(key, cell_style)
		cell.add_theme_color_override("font_color" if key == "normal" else "font_" + key + "_color", INK if bg.get_luminance() > 0.3 else PAPER)
	if callback.is_valid(): cell.pressed.connect(callback)
	else: cell.disabled = true
	return cell


static func season_name(s: String) -> String:
	return Loc.t(SEASONS[s]) if SEASONS.has(s) else s


static func _stars(n: int) -> String:
	return "★".repeat(n) if n > 0 else Loc.t("ui.notebook.stars_none")


# ---------------------------------------------------------------- 背包
static func _bag(farm) -> void:
	var bag: Dictionary = farm.state.get("bag", {})
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	# UI-18：快捷栏那一行画成皮带，不一定在最上面；换行键跟键位；钱写“数字 空格 G”（UI-35）
	left.add_child(_ink(farm, Loc.t("ui.notebook.bag.subtitle", {"cap": int(bag.get("capacity", 0)), "key": farm.binds.key_only("hotbar_row"), "money": int(farm.state.get("money", 0))}), 9, FADED))
	# 2026-11-11 界面重设计：格子里放物品图标（和快捷栏同一套），数量在右下角；选中的套朱红印章圈。
	# 2026-11-12 用户：“背包界面下面放快捷栏，然后可以自由拖拽物品到快捷栏”——快捷栏那一行从格子里拿出来，单独放在下面一条快捷栏底板上
	# （和屏幕底部的快捷栏同样的格子、顺序、1～=编号）；格子之间能拖：背包↔快捷栏、快捷栏内、背包内，拖到格子外面放手就回原处。
	# 原来“点一格再点另一格换位置”照旧，手柄照旧。
	var grid := GridContainer.new()
	grid.name = "bag_grid"
	grid.columns = 12
	grid.add_theme_constant_override("h_separation", 1)
	grid.add_theme_constant_override("v_separation", 2)
	var slots: Array = bag.get("slots", [])
	var hot_row := int(farm.hotbar_row)
	for i in slots.size():
		if i / 12 == hot_row: continue
		grid.add_child(_bag_cell(farm, i, slots[i]))
	left.add_child(grid)
	var bar := PanelContainer.new()
	bar.name = "bag_hotbar"
	bar.add_theme_stylebox_override("panel", _skin_hi("ur_hotbar", _box(Color("8a5a36"), Color("5a3a22"), 2, 3)))
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 1)
	for i in range(hot_row * 12, mini(hot_row * 12 + 12, slots.size())):
		var cell := _bag_cell(farm, i, slots[i])
		var digit := _ink(farm, "1234567890-="[i % 12], 8, INK)
		digit.autowrap_mode = TextServer.AUTOWRAP_OFF
		digit.position = Vector2(2, 0)
		digit.size = Vector2(8, 8)
		cell.add_child(digit)
		strip.add_child(cell)
	bar.add_child(strip)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(bar)
	left.add_child(_ink(farm, Loc.t("ui.notebook.bag.swap_tip"), 9, FADED))
	# 背包满了（2026-11-13，28 天试玩：矿石塞满背包、玩家找不到清理办法）：说清三条路，选中一格后能直接扔、能出货。
	if farm.bag_is_full():
		left.add_child(_ink(farm, Loc.t("ui.notebook.bag.full_tip"), 9, Color("a23c2a")))
	var picked = slots[farm.bag_pick] if farm.bag_pick >= 0 and farm.bag_pick < slots.size() else null
	if picked == null:
		right.add_child(_title(farm, Loc.t("ui.notebook.bag.right_title"), 13))
		right.add_child(_ink(farm, Loc.t("ui.notebook.bag.right_empty"), 9, FADED))
	else:
		# 物品卡：大图标、名字、数量和品质
		var card := PanelContainer.new()
		card.name = "item_card"
		card.add_theme_stylebox_override("panel", _skin_hi("ur_item_card", _box(PAPER, PAPER_EDGE, 1, 6)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		var big := item_icon(farm, str(picked.id))
		if big != null: row.add_child(_pic(big, Vector2(40, 40)))
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", 1)
		words.add_child(_title(farm, Loc.content(str(picked.name)), 14))
		if int(picked.quality) > 0:
			words.add_child(_ink(farm, Loc.t("ui.notebook.bag.qty_qual", {"count": int(picked.quantity), "quality": farm.QUALITY_NAMES[clampi(int(picked.quality), 0, 3)]}), 10))
		else:
			words.add_child(_ink(farm, Loc.t("ui.notebook.bag.qty", {"count": int(picked.quantity)}), 10))
		# 能出货的写出货单价（2026-11-15 界面检查 UI-19；物品表还没有说明文字，说明等文本会话补）
		if not picked.get("tool", false):
			var price: Dictionary = farm.session.quote_trade("ship", {"item_id": str(picked.id), "quality": int(picked.quality), "quantity": 1})
			if price.get("ok", false): words.add_child(_ink(farm, Loc.t("ui.notebook.bag.ship_price", {"price": int(price.get("unit_price", 0))}), 10, FADED))
		row.add_child(words)
		right.add_child(card)
		right.add_child(_ink(farm, Loc.t("ui.notebook.bag.swap_hint"), 9, FADED))
		_fishing_gear(farm, right, picked)
		# 扔东西（2026-11-11 野外，主管定：背包满时能打开背包扔掉）：先问一句再扔，工具不能扔。
		if not picked.get("tool", false):
			if farm.discard_ask == farm.bag_pick:
				right.add_child(_ink(farm, Loc.t("ui.notebook.bag.discard_confirm", {"name": picked.name, "count": farm.discard_count}), 10))
				right.add_child(_btn(farm, Loc.t("ui.notebook.bag.discard"), farm._discard_slot.bind(true)))
				right.add_child(_btn(farm, Loc.t("ui.notebook.bag.cancel_discard"), farm._discard_slot.bind(false)))
			else:
				right.add_child(_btn(farm, Loc.t("ui.notebook.bag.discard_one"), farm._ask_discard.bind(farm.bag_pick, 1)))
				if int(picked.quantity) > 1: right.add_child(_btn(farm, Loc.t("ui.notebook.bag.discard_all", {"count": int(picked.quantity)}), farm._ask_discard.bind(farm.bag_pick, int(picked.quantity))))
		# 站在出货箱旁、这件能出货：直接放进去，不用先走进出货箱界面（2026-11-13）。
		if not picked.get("tool", false) and farm.session.quote_trade("ship", {"item_id": str(picked.id), "quality": int(picked.quality), "quantity": int(picked.quantity)}).get("ok", false):
			if farm.near_shipping_bin():
				right.add_child(_btn(farm, Loc.t("ui.notebook.bag.ship_all", {"count": int(picked.quantity)}), farm._ship_from_bag.bind(str(picked.id), int(picked.quality), int(picked.quantity))))
			else:
				right.add_child(_ink(farm, Loc.t("ui.notebook.bag.ship_near_tip"), 9, FADED))
	# 选种子、肥料只在没选格子、选中种子、肥料或锄头时出（UI-19：原来对什么格子都显示）
	var pid := str(picked.get("id", "")) if picked is Dictionary else ""
	if pid == "" or pid.ends_with("_seed") or pid == "hoe" or Config.fertilizer_items().values().has(pid):
		right.add_child(_btn(farm, Loc.t("ui.notebook.bag.pick_seeds"), farm.show_seeds))
		right.add_child(_btn(farm, Loc.t("ui.notebook.bag.pick_fert"), farm.show_fertilizers))
	for item in farm.state.get("inventory", []):
		if str(item.id).begins_with("recipe_"):
			# 档案 §8 拿着配方学会；没有单独的手持栏时由背包代替（暂定）。
			right.add_child(_btn(farm, Loc.t("ui.notebook.bag.learn_recipe", {"name": item.name}), farm._learn_from_backpack.bind(str(item.id).trim_prefix("recipe_"))))


## 背包一格（格子区和下面快捷栏共用）：图标、数量、竿上的饵、选中圈；点一下选、再点另一格换位置；能拖到别的格子。
static func _bag_cell(farm, i: int, item) -> Button:
	var cell := Button.new()
	cell.name = "slot_%d" % i
	cell.focus_mode = Control.FOCUS_NONE
	cell.custom_minimum_size = Vector2(23, 23)
	var base: Color = Color(1.0, 0.93, 0.74) if i / 12 == farm.hotbar_row else Color.WHITE
	for key in ["normal", "hover", "pressed", "disabled"]:
		cell.add_theme_stylebox_override(key, _skin_hi("ur_slot", _box(Color("f8f2e0"), Color("b8a27a"), 1, 1), base.darkened(0.05) if key == "hover" else base))
	if i == farm.bag_pick:
		var ring := _pic(UiSkin.tex("ur_slot_selected"), Vector2(29, 29))
		ring.name = "picked_ring"
		ring.position = Vector2(-3, -3)
		ring.size = Vector2(29, 29)
		cell.add_child(ring)
	if item != null:
		var icon := item_icon(farm, str(item.id))
		if icon != null:
			var pic := _pic(icon, Vector2(17, 17))
			pic.position = Vector2(3, 3)
			pic.size = Vector2(17, 17)
			cell.add_child(pic)
		else:
			cell.text = str(item.name).left(2)
			cell.add_theme_font_override("font", farm.font)
			cell.add_theme_font_size_override("font_size", 8)
			cell.add_theme_color_override("font_color", INK)
		# 竿上挂着饵（2026-11-12）：右下角一个饵的小图标。
		var on_rod: Dictionary = farm.state.get("fishing_gear", {}).get("rods", {}).get(str(item.id), {})
		if on_rod.has("bait"):
			var bait_icon := item_icon(farm, str(on_rod.bait.id))
			if bait_icon != null:
				var badge := _pic(bait_icon, Vector2(9, 9))
				badge.name = "rod_bait"
				badge.position = Vector2(13, 13)
				badge.size = Vector2(9, 9)
				cell.add_child(badge)
		if not item.get("tool", false) and int(item.get("quality", 0)) > 0:
			var q_pic := UiSkin.quality_node(int(item.quality), farm.settings.marks_bad(), farm.font, 9.0)
			if q_pic != null:
				q_pic.position = Vector2(1, 13)
				cell.add_child(q_pic)
		if not item.get("tool", false) and int(item.quantity) > 1:
			var amount := _ink(farm, str(int(item.quantity)), 8)
			amount.autowrap_mode = TextServer.AUTOWRAP_OFF
			amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			amount.position = Vector2(2, 13)
			amount.size = Vector2(19, 9)
			amount.add_theme_color_override("font_outline_color", Color("fff8e6"))
			amount.add_theme_constant_override("outline_size", 3)
			cell.add_child(amount)
	cell.tooltip_text = Loc.t("ui.notebook.bag.empty_slot") if item == null else Loc.t("ui.notebook.bag.slot_tip", {"name": item.name, "count": int(item.quantity)})
	cell.pressed.connect(farm._pick_bag_slot.bind(i))
	UiMotion.lively(cell, false)
	cell.set_drag_forwarding(_drag_from.bind(farm, i, cell), _drop_ok.bind(cell), _drop_on.bind(farm, i))
	cell.mouse_exited.connect(_drop_hint.bind(cell, false))
	return cell


## 拖起：格子里有东西才能拖，物品图标跟着鼠标。
static func _drag_from(_at: Vector2, farm, i: int, cell: Button) -> Variant:
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	if i >= slots.size() or slots[i] == null: return null
	var icon := item_icon(farm, str(slots[i].id))
	var preview := Control.new()
	if icon != null:
		var pic := _pic(icon, Vector2(20, 20))
		pic.size = Vector2(20, 20)
		pic.position = Vector2(-10, -10)
		pic.modulate = Color(1, 1, 1, 0.85)
		preview.add_child(pic)
	preview.scale = cell.get_global_transform_with_canvas().get_scale()
	cell.set_drag_preview(preview)
	cell.modulate = Color(1, 1, 1, 0.45)
	preview.tree_exited.connect(_drag_done.bind(cell))  # 拖完（放下或拖到外面松手）预览图就没了，原格子恢复
	return {"bag_slot": i}


static func _drag_done(cell) -> void:
	if is_instance_valid(cell): cell.modulate = Color.WHITE


## 拖到格子上：是背包格子拖来的就能放，这一格亮一下。
static func _drop_ok(_at: Vector2, data: Variant, cell: Button) -> bool:
	var ok: bool = data is Dictionary and data.has("bag_slot")
	_drop_hint(cell, ok)
	return ok


static func _drop_hint(cell: Button, on: bool) -> void:
	if not is_instance_valid(cell) or cell.modulate.a < 0.9: return
	cell.self_modulate = Color(1.15, 1.05, 0.75) if on else Color.WHITE


## 放下：和点两下换位置走同一个命令（slot_move），然后重画背包。拖到格子外面放手什么都不发生，东西留在原处（重画时恢复）。
static func _drop_on(_at: Vector2, data: Variant, farm, i: int) -> void:
	var from := int(data.get("bag_slot", -1))
	farm.bag_pick = -1
	farm.discard_ask = -1
	if from >= 0 and from != i:
		farm._command("slot_move", {"from": from, "to": i})
		farm._sync_held(true)
	farm.show_inventory()


## 背包里选中钓竿、饵、浮漂钓具、竿饰时（2026-11-12 起装在竿上，用户定）：竿写装着什么，出“装饵、钓具、竿饰”入口打开钓竿卡片
## （ui/clear_farm/rod_card.gd）；饵、钓具、竿饰写它管什么用、怎么装。
static func _fishing_gear(farm, right: VBoxContainer, picked: Dictionary) -> void:
	var gear: Dictionary = farm.state.get("fishing_gear", {})
	var id := str(picked.id)
	var row: Dictionary = gear.get("rods", {}).get(id, {})
	if not row.is_empty():
		var on := PackedStringArray()
		for slot in row.get("slots", []):
			if row.has(slot): on.append("%s ×%d" % [str(row[slot].name), int(row[slot].count)] if slot == "bait" else str(row[slot].name))
		var words := Loc.t("ui.notebook.rod.bamboo") if row.get("slots", []).is_empty() else (Loc.t("ui.notebook.rod.equipped", {"items": "、".join(on)}) if not on.is_empty() else Loc.t("ui.notebook.rod.empty"))
		right.add_child(_ink(farm, Loc.t("ui.notebook.rod.summary", {"status": words}), 9, FADED))
		if not row.get("slots", []).is_empty(): right.add_child(_btn(farm, Loc.t("ui.notebook.rod.manage"), farm.show_rod_card.bind(id)))
		return
	for pair in [["baits", "ui.notebook.rod.baits"], ["tackles", "ui.notebook.rod.tackles"], ["charms", "ui.notebook.rod.charms"]]:
		for r in gear.get(pair[0], []):
			if str(r.id) != id: continue
			var lasts := "" if int(r.get("uses", 1)) <= 1 else Loc.t("ui.notebook.rod.uses_left", {"uses": int(r.uses), "left": int(r.left)})
			right.add_child(_ink(farm, Loc.t("ui.notebook.rod.item_line", {"kind": Loc.t(pair[1]), "note": str(r.note), "uses": lasts}), 9, FADED))
			right.add_child(_ink(farm, Loc.t("ui.notebook.rod.tip"), 9, FADED))
			return


# ---------------------------------------------------------------- 技能
static func _skills(farm) -> void:
	var skills: Array = farm.state.get("progression", {}).get("skills", [])
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	if farm.book_pick == "" and not skills.is_empty(): farm.book_pick = str(skills[0].id)
	# 2026-11-12 界面重设计：每个技能一张小卡——等级写在左边方格里，右边名字、经验和一道墨水线进度条。
	for skill in skills: left.add_child(_skill_card(farm, skill, str(skill.id) == farm.book_pick))
	for skill in skills:
		if str(skill.id) != farm.book_pick: continue
		var full := int(skill.next_xp) <= 0
		right.add_child(_title(farm, "%s · Lv.%d" % [Loc.content(str(skill.name)), int(skill.level)], 15))
		right.add_child(_ink_bar(1.0 if full else float(skill.xp) / maxf(1.0, float(skill.next_xp)), 6))
		right.add_child(_ink(farm, Loc.t("ui.notebook.skills.max") if full else Loc.t("ui.notebook.skills.xp", {"xp": int(skill.xp), "next": int(skill.next_xp)}), 9, FADED))
		for tier in ["5", "10"]:
			var chosen := str(skill.get("talents", {}).get(tier, ""))
			if chosen != "":
				right.add_child(_fact(farm, "ur_stamp_legend", Loc.t("ui.notebook.skills.talent_chosen", {"tier": tier, "name": Config.TALENT_NAMES[chosen][0]}), 11))
				right.add_child(_ink(farm, str(Config.TALENT_NAMES[chosen][1]) + ("" if Config.TALENT_WIRED.has(chosen) else Loc.t("ui.notebook.skills.talent_wip")), 9, FADED))
			elif int(skill.level) >= int(tier):
				right.add_child(_ink(farm, Loc.t("ui.notebook.skills.talent_pick", {"tier": tier}), 10))
				for choice in Config.TALENTS[str(skill.id)][tier]:
					right.add_child(_btn(farm, Loc.t("ui.notebook.skills.talent_btn", {"name": Config.TALENT_NAMES[choice][0], "desc": Config.TALENT_NAMES[choice][1], "wip": "" if Config.TALENT_WIRED.has(choice) else Loc.t("ui.notebook.skills.talent_wip")}),
						farm._choose_talent.bind(str(skill.id), tier, choice)))
			else:
				right.add_child(_ink(farm, Loc.t("ui.notebook.skills.talent_lock", {"tier": tier}), 10, FADED))


## 技能小卡：左边方格里是等级，右边名字、经验数、墨水线进度条；选中的底色偏黄。
static func _skill_card(farm, skill: Dictionary, picked: bool) -> Button:
	var full := int(skill.next_xp) <= 0
	var card := Button.new()
	card.name = "skill_" + str(skill.id)
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0, 33)
	for key in ["normal", "hover", "pressed", "disabled"]:
		var tint := Color(1.0, 0.92, 0.62) if picked else Color(1.0, 0.97, 0.80) if key == "hover" else Color(0.96, 0.92, 0.82) if key == "pressed" else Color.WHITE
		card.add_theme_stylebox_override(key, _skin_hi("ur_person_card", _box(PICKED if picked else PAPER, PAPER_EDGE, 1, 4), tint))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -10
	row.offset_top = 4
	row.offset_bottom = -4
	row.add_theme_constant_override("separation", 7)
	card.add_child(row)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = Vector2(27, 25)
	frame.add_theme_stylebox_override("panel", _skin_hi("ur_slot", _box(Color("f8f2e0"), PAPER_EDGE, 1, 1)))
	var level := _title(farm, str(int(skill.level)), 13)
	level.name = "level"
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(level)
	row.add_child(frame)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := _title(farm, Loc.content(str(skill.name)), 11)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(name_label)
	var xp := _ink(farm, "MAX" if full else "%d / %d" % [int(skill.xp), int(skill.next_xp)], 8, FADED)
	xp.autowrap_mode = TextServer.AUTOWRAP_OFF
	xp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(xp)
	words.add_child(top)
	words.add_child(_ink_bar(1.0 if full else float(skill.xp) / maxf(1.0, float(skill.next_xp)), 4))
	row.add_child(words)
	card.pressed.connect(farm._book_pick.bind("skills", str(skill.id)))
	UiMotion.lively(card, false)
	return card


## 墨水线进度条：淡色槽上一道墨线；刚翻到这页时从左画到位（“减少动态效果”开着就直接画好）。
static func _ink_bar(ratio: float, height: int = 5, ink: Color = Color("3f6f8a")) -> ColorRect:
	var groove := ColorRect.new()
	groove.color = Color(0.54, 0.48, 0.36, 0.26)
	groove.custom_minimum_size = Vector2(0, height)
	groove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	groove.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.name = "fill"
	fill.color = ink
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.anchor_bottom = 1.0
	fill.anchor_right = clampf(ratio, 0.0, 1.0)
	groove.add_child(fill)
	if _turned and not UiMotion.reduced and ratio > 0.0:
		fill.anchor_right = 0.0
		groove.ready.connect(func(): fill.create_tween().tween_property(fill, "anchor_right", clampf(ratio, 0.0, 1.0), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT), CONNECT_ONE_SHOT)
	return groove


# ---------------------------------------------------------------- 村民
## 村民名册（2026-11-11 界面重设计）：每人一张卡片——头像、名字、身份、好感心；今天聊过盖小章、今天生日贴蛋糕贴纸；
## 没见过的人是剪影和“？？？”，排在后面。一面 12 张（左右各 6），翻面用右下角箭头或上下键。点一张进这个人的详情页。
const ROSTER_ROWS := 6
const FishEcology = preload("res://runtime/fishing_ecology_catalog.gd")
static var _heads := {}


## 头像：立绘上半截正中的一块方图（头和肩）。
static func head(farm, id: String) -> Texture2D:
	var full: Texture2D = farm.portrait(id, "normal")
	if full == null: return null
	var key := "%s|%d" % [id, full.get_rid().get_id()]
	if not _heads.has(key):
		var side := minf(full.get_width(), full.get_height()) * 0.62
		var atlas := AtlasTexture.new()
		atlas.atlas = full
		atlas.region = Rect2((full.get_width() - side) / 2.0, full.get_height() * 0.03, side, side)
		_heads[key] = atlas
	return _heads[key]


## 好感心：满心、空心一排；超过 10 颗的（恋人、配偶）换成花形。
static func hearts(stars: int, size: float, total := 10) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in total:
		row.add_child(_pic(UiSkin.tex("ur_heart_full" if i < stars else "ur_heart_empty"), Vector2(size, size)))
	for i in maxi(0, stars - total):
		row.add_child(_pic(UiSkin.tex("ur_heart_flower"), Vector2(size, size)))
	return row


static func _person_card(farm, person: Dictionary, stars: int) -> Button:
	var met: bool = person.get("met", false)
	var id := str(person.id)
	var card := Button.new()
	card.name = "person_" + id.trim_prefix("npc.")
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0, 35)
	card.clip_contents = false
	for key in ["normal", "hover", "pressed", "disabled"]:
		var tint := Color(1.0, 0.97, 0.80) if key == "hover" else Color(0.96, 0.92, 0.82) if key == "pressed" else Color(0.82, 0.80, 0.76) if key == "disabled" else Color.WHITE
		card.add_theme_stylebox_override(key, _skin_hi("ur_person_card", _box(PAPER, PAPER_EDGE, 1, 4), tint))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -8
	row.offset_top = 4
	row.offset_bottom = -4
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = Vector2(29, 29)
	frame.add_theme_stylebox_override("panel", _skin_hi("ur_slot", _box(Color("f8f2e0"), PAPER_EDGE, 1, 1)))
	var face := _pic(head(farm, id), Vector2(25, 25))
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.clip_contents = true
	if not met: face.modulate = Color(0.0, 0.0, 0.0, 0.5)
	frame.add_child(face)
	row.add_child(frame)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -1)
	var name_label := _title(farm, Loc.content(str(person.name)) if met else Loc.t("ui.notebook.unknown_name"), 11, INK if met else FADED)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.clip_text = true
	words.add_child(name_label)
	if met:
		var role := _ink(farm, Loc.content(short_role(str(person.get("role", "")))), 8, FADED)
		role.autowrap_mode = TextServer.AUTOWRAP_OFF
		role.clip_text = true
		role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS  # 超出写省略号，不切在半个词上（UI-12）
		role.tooltip_text = str(person.get("role", ""))
		role.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(role)
	row.add_child(words)
	if met:
		var side := VBoxContainer.new()
		side.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.add_child(hearts(stars, 7.0))
		row.add_child(side)
		# 今天聊过：头像右下角一枚小章；今天生日：卡片右上角贴蛋糕贴纸
		if person.get("talked_today", false):
			var mark := _pic(UiSkin.tex("ur_stamp_talked"), Vector2(13, 13))
			mark.position = Vector2(24, 21)
			mark.rotation = -0.15
			card.add_child(mark)
		if person.get("birthday_known", false) and person.get("birthday") != null and farm._calendar_date(int(person.birthday)) == farm._calendar_date(int(farm.state.get("day", 1))):
			var cake := _pic(UiSkin.tex("ur_sticker_cake"), Vector2(15, 15))
			cake.position = Vector2(-4, -5)
			cake.rotation = -0.2
			card.add_child(cake)
		card.pressed.connect(farm._book_open_detail.bind(id))
		UiMotion.lively(card)
	else:
		card.disabled = true
	return card


static func _social(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var social: Dictionary = farm.state.get("social", {})
	var people: Array = farm.state.get("characters", [])
	if str(farm.book_detail) != "":
		for person in people:
			if str(person.id) == str(farm.book_detail) and person.get("met", false):
				_person(farm, person, social)
				return
		farm.book_detail = ""
	var met := people.filter(func(p): return p.get("met", false))
	var order: Array = met + people.filter(func(p): return not p.get("met", false))
	var summary := _fact(farm, "ur_heart_full", Loc.t("ui.notebook.social.met", {"met": met.size(), "total": people.size()}), 9, FADED)
	summary.name = "social_summary"
	left.add_child(summary)
	var errand: Dictionary = farm.state.get("errand", {})
	if not errand.is_empty():
		var needs := []
		for item in errand.items: needs.append("%s ×%d" % [farm._item_name(str(item)), int(errand.items[item])])
		var step: String = Loc.t("ui.notebook.social.errand_done") if errand.done else (Loc.t("ui.notebook.social.errand_found", {"site": str(errand.site_name)}) if errand.found else (Loc.t("ui.notebook.social.errand_bring", {"items": "、".join(needs), "site": str(errand.site_name)}) if not errand.has("find") else Loc.t("ui.notebook.social.errand_find")))
		right.add_child(_ink(farm, Loc.t("ui.notebook.social.errand_title", {"title": errand.title, "client": errand.client}), 10))
		right.add_child(_ink(farm, Loc.t("ui.notebook.social.errand_detail", {"clue": errand.clue, "step": step, "money": int(errand.money)}), 9, FADED))
	if met.is_empty(): right.add_child(_ink(farm, farm.binds.fill(Loc.t("ui.notebook.social.no_met")), 10, FADED))
	var per := ROSTER_ROWS * 2
	var spreads := maxi(1, ceili(order.size() / float(per)))
	farm.book_spread = clampi(int(farm.book_spread), 0, spreads - 1)
	var from: int = int(farm.book_spread) * per
	for i in range(from, mini(order.size(), from + per)):
		var person: Dictionary = order[i]
		(left if i - from < ROSTER_ROWS else right).add_child(_person_card(farm, person, int(social.get(person.id, {}).get("stars", 0))))
	right.add_child(_pager(farm, int(farm.book_spread), spreads))
	UiMotion.stagger(left)
	UiMotion.stagger(right)


## 玩家已经知道的喜好：送过的礼和对方现在的档位。2026-11-12 起读会话的送礼记录 gift_log(村民)（主管定，
## [{item_id, name, tier, tier_name, day}]）；视图里 social[编号].gifts（旧的约定，测试也用）有的话一起算。
## likes 最爱和喜欢、dislikes 讨厌和最讨厌、given 送过的全部；notes 是每样东西的说明（名字 · 档位 · 第一次送的日子）。
static func known_tastes(farm, id: String) -> Dictionary:
	var out := {"likes": [], "dislikes": [], "given": [], "notes": {}}
	var rows: Array = []
	if farm.session != null and farm.session.has_method("gift_log"):
		var record: Dictionary = farm.session.gift_log(id)
		if record.get("ok", false): rows.append_array(record.get("gifts", []))
	rows.append_array(farm.state.get("social", {}).get(id, {}).get("gifts", []))
	for row in rows:
		if not row is Dictionary: continue
		var item := str(row.get("item_id", row.get("item", "")))
		if item == "": continue
		if not item in out.given: out.given.append(item)
		var tier := str(row.get("tier", ""))
		if tier in ["love", "like"] and not item in out.likes: out.likes.append(item)
		elif tier in ["dislike", "hate"] and not item in out.dislikes: out.dislikes.append(item)
		if row.has("day") and not out.notes.has(item):
			out.notes[item] = "%s · %s · %s" % [str(row.get("name", farm._item_name(item))), str(row.get("tier_name", "")), farm._date_text(int(row.day))]
	return out


## 一排小格：知道的放物品图标，不知道的是问号。
static func _taste_row(farm, items: Array, slots: int, notes: Dictionary = {}) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	for i in maxi(slots, items.size()):
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(24, 24)
		cell.add_theme_stylebox_override("panel", _skin_hi("ur_slot", _box(Color("f8f2e0"), PAPER_EDGE, 1, 1)))
		if i < items.size():
			var icon := item_icon(farm, str(items[i]))
			if icon != null: cell.add_child(_pic(icon, Vector2(18, 18)))
			else: cell.add_child(_ink(farm, farm._item_name(str(items[i])).left(2), 8))
			cell.tooltip_text = str(notes.get(str(items[i]), farm._item_name(str(items[i]))))
		else:
			var unknown := _ink(farm, "?", 12, FADED)
			unknown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			unknown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cell.add_child(unknown)
		row.add_child(cell)
	return row


## 物品的图标（和快捷栏同一套）；没有图返回 null。
static func item_icon(farm, item: String) -> Texture2D:
	var visual: Dictionary = farm._art_visual(farm._art_id("item", item), {"usage": "icon"})
	return farm.ContentSprite.icon_texture(visual) if not visual.is_empty() else null


## 村民详情页（二级页面）：左页头像、名字、身份、好感、生日、今天在哪；右页喜欢的、不喜欢的、送过的礼。
static func _person(farm, person: Dictionary, social: Dictionary) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var id := str(person.id)
	var stars := int(social.get(person.id, {}).get("stars", 0))
	left.add_child(_back_button(farm))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(96, 104)
	frame.add_theme_stylebox_override("panel", _skin_hi("ur_portrait_frame", _box(Color("f8f2e0"), PAPER_EDGE, 1, 4)))
	var bust := _pic(farm.portrait(id, "smile" if stars >= 4 else "normal"), Vector2(80, 88))
	bust.name = "person_portrait"
	frame.add_child(bust)
	top.add_child(frame)
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.add_theme_constant_override("separation", 3)
	facts.add_child(_title(farm, Loc.content(str(person.name)), 16))
	var role := _ink(farm, Loc.content(str(person.get("role", ""))), 9, FADED)
	facts.add_child(role)
	facts.add_child(hearts(stars, 10.0))
	var birthday: String = farm._calendar_date(int(person.birthday)) if person.get("birthday_known", false) and person.get("birthday") != null else Loc.t("ui.notebook.person.unknown")
	facts.add_child(_fact(farm, "ur_sticker_cake", birthday))
	top.add_child(facts)
	left.add_child(top)
	left.add_child(_rule())
	# 今天在哪、在做什么：只有此刻这个人的行程数据在才写
	var live: Dictionary = farm._character(id)
	if not live.is_empty() and str(live.get("location_name", "")) != "":
		var location := Loc.content(str(live.location_name))
		var activity := Loc.content(str(live.get("activity", "")))
		if str(live.get("location_id", "")) == Village.MUSEUM_READING_SPOT:
			location = Loc.t("ui.notebook.person.reading_place")
			if live.get("walking", false): location = Loc.t("ui.notebook.person.walking_to", {"place": location})
		if activity == Village.READING_ACT: activity = Loc.t("ui.notebook.person.reading")
		var where := location + (" · " + activity if activity != "" else "")
		var fact := _fact(farm, "ur_ic_pin", where)
		fact.name = "person_where"
		left.add_child(fact)
	left.add_child(_fact(farm, "ur_stamp_talked", Loc.t("ui.notebook.person.talked" if person.get("talked_today", false) else "ui.notebook.person.not_talked"), 10, INK if person.get("talked_today", false) else FADED))
	# 今天还能不能送礼（2026-11-16：送礼列表去掉后，这里是唯一看得到每天一次、每周两次还剩多少的地方）
	if farm.session != null and farm.session.has_method("gift_today"):
		var gift: Dictionary = farm.session.gift_today(id)
		if gift.get("ok", false):
			var words := Loc.t("ui.notebook.person.gift_birthday") if gift.can and gift.birthday else (Loc.t("ui.notebook.person.gift_can", {"left": int(gift.left)}) if gift.can else Loc.t("ui.notebook.person.gift_done_today" if str(gift.reason) == "gift_daily_limit" else "ui.notebook.person.gift_week_full"))
			var line := _fact(farm, "ur_sticker_gift", words, 10, INK if gift.can else FADED)
			line.name = "person_gift_today"
			left.add_child(line)
	var known := known_tastes(farm, id)
	right.add_child(_fact(farm, "ur_heart_full", Loc.t("ui.notebook.person.likes"), 11))
	var likes := _taste_row(farm, known.likes, 5, known.notes)
	likes.name = "person_likes"
	right.add_child(likes)
	right.add_child(_fact(farm, "ur_heart_empty", Loc.t("ui.notebook.person.dislikes"), 11))
	var dislikes := _taste_row(farm, known.dislikes, 5, known.notes)
	dislikes.name = "person_dislikes"
	right.add_child(dislikes)
	right.add_child(_rule())
	right.add_child(_fact(farm, "ur_sticker_gift", Loc.t("ui.notebook.person.gifts"), 11))
	if known.given.is_empty(): right.add_child(_ink(farm, Loc.t("ui.notebook.person.no_gifts"), 9, FADED))
	else:
		var given := _taste_row(farm, known.given, 0, known.notes)
		given.name = "person_given"
		right.add_child(given)
	UiMotion.stagger(right)


# ---------------------------------------------------------------- 图鉴（用户 2026-11-05：只放鱼和虫，没解锁的全黑）
## 2026-11-11 界面重设计：标本卡片——卡纸上贴着鱼或虫的图，下面写名字和编号，稀有的盖章；没登记的是同一张图的全黑剪影和“？？？”。
## 一面 24 张（左右各 12），点一张进详情页。
const CODEX_COLUMNS := 4
const CODEX_ROWS := 3


## 鱼、虫在图鉴里的图；没有图返回 null。
## usage：卡片和详情大图用 "codex"（512 像素母版缩下来的图鉴图，导入时带多级缩小图；2026-11-12 用户嫌图鉴大图糊——原来拿 128 像素的图标放大），
## 没有图鉴图的退回图标。
static func species_icon(farm, kind: String, id: String, species_name: String, usage := "codex") -> Texture2D:
	var art_id: String = farm._art_id("item", id) if kind == "fish" else str(farm.session.InsectLife.metadata(id).get("content_id", ""))
	if art_id == "" and kind != "fish": art_id = farm._art_id_by_name(species_name, "insect")
	var visual: Dictionary = farm._art_visual(art_id, {"usage": usage})
	if visual.is_empty() and usage != "icon": visual = farm._art_visual(art_id, {"usage": "icon"})
	return farm.ContentSprite.icon_texture(visual) if not visual.is_empty() else null


## 稀有度几星：鱼看难度星、虫看星级。
static func species_stars(farm, kind: String, id: String) -> int:
	if kind == "fish": return int(farm.session.FarmFishing.ecology().get("species", {}).get(id, {}).get("difficulty_stars", 1))
	return int(farm.session.InsectLife.metadata(id).get("stars", 1))


## 稀有度印章：3 星少见、4 星稀有、5 星传说，其余不盖（开发定·暂定）。
static func rarity_stamp(stars: int) -> Texture2D:
	return UiSkin.tex({3: "ur_stamp_uncommon", 4: "ur_stamp_rare", 5: "ur_stamp_legend"}.get(clampi(stars, 0, 5), ""))


static func _specimen_card(farm, kind: String, id: String, number: int, entry) -> Button:
	var known: bool = entry != null
	var species_name: String = str(entry.name) if known else str(farm.session.InsectLife.metadata(id).get("name", "")) if kind != "fish" else farm._item_name(id)
	var card := Button.new()
	card.name = "specimen_" + id
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(50, 66)
	for key in ["normal", "hover", "pressed", "disabled"]:
		var tint := Color(0.74, 0.70, 0.62) if not known else Color(1.0, 0.97, 0.80) if key == "hover" or id == str(farm.book_pick) else Color.WHITE
		card.add_theme_stylebox_override(key, _skin_hi("ur_specimen", _box(PAPER, PAPER_EDGE, 1, 2), tint))
	var icon := species_icon(farm, kind, id, species_name)
	if icon != null:
		var pic := _pic(icon, Vector2(30, 30))
		pic.position = Vector2(10, 11)
		pic.size = Vector2(30, 30)
		if not known: pic.modulate = Color(0.0, 0.0, 0.0, 0.82)  # 没登记：全黑剪影
		card.add_child(pic)
	# 2026-11-15 界面检查 UI-15：没登记的灰卡上“？？？”和编号原来用淡色（对比 1.4～1.8:1）、编号 6 号压在下边框上；
	# 改成深墨色、编号 8 号挪进卡里（图往上提 2）
	var label := _title(farm, Loc.content(species_name) if known else Loc.t("ui.notebook.unknown_name"), 8, INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.position = Vector2(3, 42)
	label.size = Vector2(44, 12)
	card.add_child(label)
	var no := _ink(farm, "№%03d" % number, 8, INK if known else Color(INK, 0.8))
	no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	no.autowrap_mode = TextServer.AUTOWRAP_OFF
	no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no.position = Vector2(3, 52)
	no.size = Vector2(44, 10)
	card.add_child(no)
	if known:
		var stamp := rarity_stamp(species_stars(farm, kind, id))
		if stamp != null:
			var mark := _pic(stamp, Vector2(15, 15))
			mark.position = Vector2(33, 9)
			mark.rotation = 0.12
			card.add_child(mark)
		card.pressed.connect(farm._book_open_detail.bind(id))
		_donated_mark(farm, card, id)
		UiMotion.lively(card)
	else:
		card.disabled = true
	return card


static func _codex(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	# 2026-11-12 用户定：图鉴收进游戏里能拿到的各类东西，再加“文书”（docs/gameplay/图鉴.md；分类和点亮在 codex_book.gd）。
	var kind := str(farm.codex_kind)
	if not kind in CodexBook.TABS:
		kind = "fish"
		farm.codex_kind = kind
	var got := {}
	for entry in farm.state.get("progression", {}).get("catalog", []): got[str(entry.id)] = entry
	var on: Dictionary = CodexBook.lit(farm.session.codex_known_items()) if CodexBook.is_item_group(kind) else {}
	var ids_now: Array = []
	if kind == "fish": ids_now = farm.session.FarmFishing.MAP_IDS
	elif kind == "insect": ids_now = farm.session.InsectLife.species().keys()
	elif kind != "letters": ids_now = CodexBook.entries(kind)
	var ids_text: Array = ids_now.map(func(x): return str(x))
	if str(farm.book_detail) != "" and kind != "letters":
		var at := ids_text.find(str(farm.book_detail))
		if at >= 0 and kind in ["fish", "insect"] and got.has(str(farm.book_detail)):
			_specimen(farm, kind, str(farm.book_detail), at + 1, got[str(farm.book_detail)])
			return
		if at >= 0 and on.has(str(farm.book_detail)):
			_item_page(farm, kind, str(farm.book_detail), at + 1)
			return
		farm.book_detail = ""
	_codex_tabs(farm, kind)
	if kind == "letters":
		_papers(farm)
		return
	var per_page := CODEX_COLUMNS * CODEX_ROWS
	var spreads := maxi(1, ceili(ids_now.size() / float(per_page * 2)))
	farm.book_spread = clampi(int(farm.book_spread), 0, spreads - 1)
	var from: int = int(farm.book_spread) * per_page * 2
	for side in 2:
		var grid := GridContainer.new()
		grid.name = "codex_grid_%d" % side
		grid.columns = CODEX_COLUMNS
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		for i in range(from + side * per_page, mini(ids_now.size(), from + (side + 1) * per_page)):
			var id := str(ids_now[i])
			if kind in ["fish", "insect"]: grid.add_child(_specimen_card(farm, kind, id, i + 1, got.get(id)))
			else: grid.add_child(_item_card(farm, id, i + 1, on.has(id)))
		(left if side == 0 else right).add_child(grid)
		UiMotion.stagger(grid)
	var found: int = ids_text.filter(func(id): return got.has(id) if kind in ["fish", "insect"] else on.has(id)).size()
	var head := _ink(farm, "%s  %d / %d" % [Loc.content(CodexBook.group_name(kind)), found, ids_now.size()], 9, INK)
	head.name = "codex_count"
	right.add_child(head)
	right.add_child(_ink(farm, Loc.t("ui.notebook.codex.progress", {"percent": int(round(100.0 * found / maxi(1, ids_now.size())))}), 8, FADED))
	right.add_child(_pager(farm, int(farm.book_spread), spreads))


## 图鉴的分类（2026-11-12 用户：左上角一堆文字不好看）：改成从书页上沿探出来的一排图标索引贴，不写字；
## 鼠标放上去才出分类名（文本表 ui.notebook.codex.tab.<分类>），选中的那张探得更高、颜色和纸页一样。
## 图标（CODEX_TAB_ART）：多数用各类代表物品的背包图；作物（嫩芽）、采集（竹篮）、古物（陶罐）是新画的、鱼用真鲷裁掉留白，
## 都在 assets/ui/codex_tab_*.png（tools/art/codex_tabs/cut_tabs.py 切，原图 art_work/codex_tabs_20261112/）。
const CODEX_TAB_ART := {"fish": "codex_tab_fish", "insect": "res://assets/items/insect_v3/insect_v3_001_icon.png",
	"crop": "codex_tab_crop", "flower": "res://assets/items/icon/flower_01_2_icon.png", "fruit": "res://assets/items/icon/fruit_01_4_icon.png",
	"forage": "codex_tab_forage", "mineral": "res://assets/items/icon/gem_02_1_icon.png", "relic": "codex_tab_relic",
	"food": "res://assets/items/icon/food_01_1_icon.png", "artisan": "res://assets/items/icon/product_03_1_icon.png", "product": "res://assets/items/icon/product_01_1_icon.png",
	"letters": "ur_act_mail"}
const CODEX_TAB_W := 26.0
static var _shown_codex := ""


static func codex_tab_name(kind: String) -> String:
	return Loc.wrap("ui.notebook.codex.tab." + kind, CodexBook.group_name(kind))


static func _tab_icon(art: String) -> Texture2D:
	if art.begins_with("res://"): return load(art) if ResourceLoader.exists(art) else null
	return UiSkin.tex(art)


static func _codex_tabs(farm, kind: String) -> void:
	var strip := Control.new()
	strip.name = "codex_switch"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.position = Vector2(46, 0)
	strip.size = Vector2(CODEX_TAB_W * CodexBook.TABS.size(), 20)
	farm.modal.add_child(strip)
	farm.modal.move_child(strip, 1)  # 夹在封皮后面：只露出上半截，像夹在书里的索引贴
	for i in CodexBook.TABS.size():
		var id := str(CodexBook.TABS[i])
		strip.add_child(_index_tab(farm, "codex_" + id, _tab_icon(str(CODEX_TAB_ART.get(id, ""))), codex_tab_name(id), id == kind,
			TAB_COLORS[i % TAB_COLORS.size()], Vector2(i * CODEX_TAB_W, 0), farm._book_codex_kind.bind(id), true))
	# 换分类时翻一页（同一类里点进详情、翻面不算）。
	var papers := [farm.book_left.get_meta("paper"), farm.modal_body.get_meta("paper")]
	if _shown_codex != "" and _shown_codex != kind and not _turned:
		UiMotion.flip(papers[0], papers[1], CodexBook.TABS.find(kind) > CodexBook.TABS.find(_shown_codex))
	_shown_codex = kind


## 一张图标索引贴：选中的高一截、和纸页同色；鼠标放上去探高一点、在下面出名字。
## from_top：从书页上沿探出来（藏在封皮后面）；否则是纸面上的小标签。
static func _index_tab(farm, node_name: String, icon: Texture2D, label: String, on: bool, color: Color, at: Vector2, callback: Callable, from_top: bool) -> Button:
	var tab := Button.new()
	tab.name = node_name
	tab.focus_mode = Control.FOCUS_NONE
	var h := (22.0 if on else 17.0) if from_top else (20.0 if on else 16.0)
	tab.size = Vector2(CODEX_TAB_W - 2.0, h + (6.0 if from_top else 0.0))
	tab.position = at + Vector2(0, (20.0 - h) if from_top else (20.0 - h))
	if icon != null:
		tab.icon = icon
		tab.expand_icon = true
		tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if from_top else VERTICAL_ALIGNMENT_CENTER
		tab.add_theme_constant_override("icon_max_width", 15 if on else 13)
	for key in ["normal", "hover", "pressed", "disabled"]:
		var bg: Color = PAPER if on else (color.lightened(0.25) if key == "hover" else color)
		var style := _box(bg, COVER_EDGE if from_top else PAPER_EDGE, 1, 1)
		style.corner_radius_top_left = 4
		style.corner_radius_top_right = 4
		if not from_top:
			style.corner_radius_bottom_left = 4
			style.corner_radius_bottom_right = 4
		style.content_margin_top = 2
		style.content_margin_bottom = 2
		tab.add_theme_stylebox_override(key, style)
	tab.pressed.connect(callback)
	# 名字只在鼠标放上去时出（索引贴上不写字）。
	var tip := Label.new()
	tip.name = "tab_name"
	tip.text = label
	tip.visible = false
	tip.z_index = 20
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.add_theme_font_override("font", farm.font)
	tip.add_theme_font_size_override("font_size", 9)
	tip.add_theme_color_override("font_color", INK)
	var paper := _box(Color("fffaf0"), PAPER_EDGE, 1, 3)
	paper.set_corner_radius_all(3)
	tip.add_theme_stylebox_override("normal", paper)
	tip.position = Vector2(0, tab.size.y + 2)
	tab.add_child(tip)
	tab.mouse_entered.connect(_tab_hover.bind(tab, true, on))
	tab.mouse_exited.connect(_tab_hover.bind(tab, false, on))
	return tab


static func _tab_hover(tab: Button, over: bool, on: bool) -> void:
	if not is_instance_valid(tab): return
	var tip := tab.get_node_or_null("tab_name") as Label
	if tip != null: tip.visible = over
	if on or not tab.is_inside_tree(): return
	if not tab.has_meta("home_y"): tab.set_meta("home_y", tab.position.y)
	var home: float = tab.get_meta("home_y")
	tab.create_tween().tween_property(tab, "position:y", home - 3.0 if over else home, 0.1)


## 图鉴解说（2026-11-12 主管定，文本会话写）：主角随手记的一段轻松口吻的话，放右页最后。
## 文本表 config/localization/codex.json，键 codex.note.<出图编号>（items_v2.json 的键：gem_01_1、fish_01_1、insect_v3_001……），没写的不显示。
static func Cat_key(rid: String) -> String:
	return CodexBook.Cat.key_of(rid) if rid != "" else ""


## 虫的出图编号：虫表的 content_id（item:insect_v3_001），没有再按名字在物品表里找。
static func insect_art_key(farm, species: String) -> String:
	var meta: Dictionary = farm.session.InsectLife.metadata(species)
	var content := str(meta.get("content_id", ""))
	if content.begins_with("item:"): return content.substr(5)
	return Cat_key(CodexBook.Cat.by_name(str(meta.get("name", ""))))


static func codex_note_key(art_key: String) -> String:
	return "codex.note." + art_key


static func _codex_note(farm, right: VBoxContainer, art_key: String) -> void:
	if art_key == "" or not Loc.has(codex_note_key(art_key)): return
	right.add_child(_rule())
	var note := _ink(farm, Loc.t(codex_note_key(art_key)), 10, Color("5a4a32"))
	note.name = "codex_note"
	right.add_child(note)


## 物品按用途取图，没有对应贴图时用背包图标。
static func item_picture(farm, rid: String, usage := "codex") -> Texture2D:
	var art_id: String = farm._art_id("item", rid)
	var visual: Dictionary = farm._art_visual(art_id, {"usage": usage})
	if visual.is_empty() and usage != "icon": visual = farm._art_visual(art_id, {"usage": "icon"})
	return farm.ContentSprite.icon_texture(visual) if not visual.is_empty() else null


## 已捐进博物馆的（2026-11-13）：卡片右下角一枚小印章；图鉴记“拿到过”，博物馆记“捐了实物”，分开记。
static func _donated_mark(farm, card: Control, key: String) -> void:
	if not farm.state.get("museum", {}).get("donated", {}).has(key): return
	var stamp := UiSkin.tex("ur_stamp_done")
	if stamp == null: return
	var mark := _pic(stamp, Vector2(13, 13))
	mark.name = "museum_mark"
	mark.position = Vector2(34, 46)
	mark.size = Vector2(13, 13)
	mark.tooltip_text = Loc.t("ui.notebook.codex.donated")
	card.add_child(mark)


## 物品的图鉴卡：和鱼、虫的标本卡同一个样子；没拿到过是全黑剪影、名字写“？？？”、点不开。
static func _item_card(farm, rid: String, number: int, known: bool) -> Button:
	var card := Button.new()
	card.name = "specimen_" + rid
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(50, 66)
	for key in ["normal", "hover", "pressed", "disabled"]:
		var tint := Color(0.74, 0.70, 0.62) if not known else Color(1.0, 0.97, 0.80) if key == "hover" else Color.WHITE
		card.add_theme_stylebox_override(key, _skin_hi("ur_specimen", _box(PAPER, PAPER_EDGE, 1, 2), tint))
	var icon := item_picture(farm, rid, "icon")
	if icon != null:
		var pic := _pic(icon, Vector2(30, 30))
		pic.position = Vector2(10, 11)
		pic.size = Vector2(30, 30)
		if not known: pic.modulate = Color(0.0, 0.0, 0.0, 0.82)
		card.add_child(pic)
	# 2026-11-15 界面检查 UI-15：没登记的灰卡上“？？？”和编号原来用淡色（对比 1.4～1.8:1）、编号 6 号压在下边框上；
	# 改成深墨色、编号 8 号挪进卡里（图往上提 2）
	var label := _title(farm, farm._item_name(rid) if known else Loc.t("ui.notebook.unknown_name"), 8, INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.position = Vector2(3, 42)
	label.size = Vector2(44, 12)
	card.add_child(label)
	var no := _ink(farm, "№%03d" % number, 8, INK if known else Color(INK, 0.8))
	no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	no.autowrap_mode = TextServer.AUTOWRAP_OFF
	no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no.position = Vector2(3, 52)
	no.size = Vector2(44, 10)
	card.add_child(no)
	if known:
		card.pressed.connect(farm._book_open_detail.bind(rid))
		_donated_mark(farm, card, rid)
		UiMotion.lively(card)
	else:
		card.disabled = true
	return card


## 物品详情：左页母版（未登记时用图标），等比居中并限制在原图像素内；右页显示物品资料。
static func _item_page(farm, kind: String, rid: String, number: int) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	left.add_child(_back_button(farm))
	var stage := Control.new()
	stage.name = "specimen_plate"
	stage.custom_minimum_size = Vector2(0, 206)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.draw.connect(_draw_specimen_shadow.bind(stage))
	left.add_child(stage)
	var picture := item_picture(farm, rid, "master")
	if picture != null:
		var big := _pic(picture, Vector2.ZERO)
		big.name = "specimen_picture"
		stage.add_child(big)
		var refit := func(): _fit_picture(stage, big, true)
		stage.resized.connect(refit)
		var window := stage.get_window()
		window.size_changed.connect(refit, CONNECT_DEFERRED)
		stage.tree_exiting.connect(func(): window.size_changed.disconnect(refit), CONNECT_ONE_SHOT)
		refit.call()
	var row: Dictionary = CodexBook.Cat.item(rid)  # 新物品总表（卖价、体力）
	var head_row := HBoxContainer.new()
	head_row.name = "CodexHead"
	head_row.add_theme_constant_override("separation", 6)
	head_row.add_child(_title(farm, farm._item_name(rid), 16))
	var number_label := _ink(farm, "№%03d" % number, 9, FADED)
	number_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	head_row.add_child(number_label)
	right.add_child(head_row)
	right.add_child(_rule())
	right.add_child(_fact(farm, "ur_ic_leaf", CodexBook.group_name(kind)))
	if int(row.get("price", 0)) > 0: right.add_child(_fact(farm, "ur_ic_counter", Loc.t("ui.notebook.codex.sell_price", {"price": int(row.price)})))
	if int(row.get("energy", 0)) > 0: right.add_child(_fact(farm, "ur_ic_time", Loc.t("ui.notebook.codex.energy", {"energy": int(row.energy)})))
	_codex_note(farm, right, Cat_key(rid))
	UiMotion.stagger(right)


## 文书（2026-11-12 用户定）：只分信件、旧记两块；左页列表，右页正文。没拆的信是封着的信封，没得到的旧记是空白纸页（不剧透）。
const PAPER_ICONS := {"letter": "ur_act_mail", "note": "ur_note", "clue": "ur_act_door", "stone": "ur_act_sign", "photo": "ur_portrait_frame",
	"memory": "ur_bubble", "keepsake": "ur_sticker_gift", "recipe": "ur_sticker_cake"}


static func _papers(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var part := str(farm.codex_docs)
	var letters: Array = farm.session.letters_status().get("letters", []).duplicate()
	letters.sort_custom(func(a, b): return int(a.day) < int(b.day) or (int(a.day) == int(b.day) and str(a.id) < str(b.id)))
	var lore: Array = farm.session.main_story_status().get("lore", [])
	# 信件、旧记两块：和分类同一种图标小标签（不写字，鼠标放上去出名字和数目）。
	var switch := Control.new()
	switch.name = "papers_switch"
	switch.custom_minimum_size = Vector2(0, 22)
	var parts := [["letters", "ur_act_mail", Loc.wrap("ui.notebook.codex.tab.papers.letters", "信件 {count}", {"count": letters.size()})],
		["lore", "ur_note", Loc.wrap("ui.notebook.codex.tab.papers.lore", "旧记 {count} / {total}", {"count": lore.size(), "total": MainStory.LORE.size()})]]
	for i in parts.size():
		var p: Array = parts[i]
		switch.add_child(_index_tab(farm, "papers_" + str(p[0]), UiSkin.tex(str(p[1])), str(p[2]), part == p[0], TAB_COLORS[(i + 2) % TAB_COLORS.size()],
			Vector2(i * (CODEX_TAB_W + 4.0), 0), farm._book_codex_docs.bind(str(p[0])), false))
	left.add_child(switch)
	var list := VBoxContainer.new()
	list.name = "papers_list"
	list.add_theme_constant_override("separation", 2)
	left.add_child(list)
	var picked := str(farm.book_pick)
	var shown := {}
	if part == "letters":
		for letter in letters:
			var id := "letter:" + str(letter.id)
			var open := bool(letter.get("read", false))
			list.add_child(_paper_row(farm, "letter", id, Loc.t("ui.notebook.letters.row", {"date": farm._date_text(int(letter.day)), "sender": str(letter.sender), "title": farm._letter_text(letter,"title")}) if open else Loc.t("ui.notebook.letters.unopened_row", {"date": farm._date_text(int(letter.day))}), open, picked == id))
			if picked == id and open: shown = {"title": Loc.t("ui.notebook.letters.title", {"title": farm._letter_text(letter,"title")}), "sub": Loc.t("ui.notebook.letters.sub", {"sender": str(letter.sender), "date": farm._date_text(int(letter.day))}), "text": farm._letter_text(letter,"body")}
		if letters.is_empty(): list.add_child(_ink(farm, Loc.t("ui.notebook.letters.empty"), 9, FADED))
	else:
		shown = _lore_group(farm, left, list, lore, picked)
	if shown.is_empty():
		right.add_child(_ink(farm, Loc.t("ui.notebook.letters.hint") if part == "letters" else Loc.t("ui.notebook.lore.hint." + str(farm.codex_lore)), 10, FADED))
		return
	var image := str(shown.get("image", ""))
	if shown.get("frame", false) and image != "" and ResourceLoader.exists(image):
		# 老照片、遗物的图（2026-11-12 主线会话加 LORE 的 image）：照片 960×720 铺满宽，遗物 128 图标按原像素放中间。
		var pic := TextureRect.new()
		pic.name = "paper_image"
		pic.texture = load(image)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(0, 150 if str(farm.codex_lore) == "photo" else 64)
		right.add_child(pic)
	elif shown.get("frame", false):
		# 图还没有时先放一个照片框占位。
		var frame := Panel.new()
		frame.name = "paper_frame"
		frame.custom_minimum_size = Vector2(0, 96)
		var skin := UiSkin.hi("ur_portrait_frame")
		frame.add_theme_stylebox_override("panel", skin if skin != null else _box(Color("e8dcc0"), COVER_EDGE, 2, 4))
		right.add_child(frame)
	var title := _title(farm, str(shown.title), 14)
	title.name = "paper_title"
	right.add_child(title)
	right.add_child(_ink(farm, str(shown.sub), 9, FADED))
	if shown.has("status"):
		var state := _fact(farm, "ur_sticker_gift", str(shown.status))
		state.name = "paper_status"
		right.add_child(state)
	right.add_child(_rule())
	var body := _ink(farm, str(shown.text), 10)
	body.name = "paper_text"
	right.add_child(body)


## 旧记分小组（2026-11-12 主线会话祖父母线，docs/gameplay/祖父母线.md 第七节）：按编号前缀分，用图标小标签切换。
## [小组, 名字, 标签图标, 编号前缀]；爷爷的笔记按页号排、没拿到的写“缺页”，其余按得到的先后排、没得到的是空白纸页。
const LORE_GROUPS := [
	["grandpa", "ui.notebook.lore.tab.grandpa", "ur_note", ["note.grandpa_"]],
	["tip", "ui.notebook.lore.tab.tip", "ur_act_pen", ["tip.grandpa."]],  # 功能开放时定点给的窍门页（2026-11-13）
	["grandma", "ui.notebook.lore.tab.grandma", "ur_heart_flower", ["note.grandma_", "letter.", "diary."]],  # 奶奶的信（开场村长交的）、四季日记也放这里
	["photo", "ui.notebook.lore.tab.photo", "ur_portrait_frame", ["photo."]],
	["memory", "ui.notebook.lore.tab.memory", "ur_bubble", ["memory."]],
	["keepsake", "ui.notebook.lore.tab.keepsake", "ur_sticker_gift", ["keepsake."]],
	["recipe", "ui.notebook.lore.tab.recipe", "ur_sticker_cake", ["grandma_recipe."]],
	["stone", "ui.notebook.lore.tab.stone", "ur_act_sign", ["stone.", "clue."]],
]


static func lore_group_of(id: String) -> String:
	for g in LORE_GROUPS:
		for prefix in g[3]:
			if id.begins_with(str(prefix)): return str(g[0])
	return "stone"


static func _page_no(id: String) -> int:
	return int(id.get_slice("_", id.get_slice_count("_") - 1))


## 旧记的一个小组：小组标签、这一组的条目；返回选中那条要在右页显示的东西。
static func _lore_group(farm, left: VBoxContainer, list: VBoxContainer, lore: Array, picked: String) -> Dictionary:
	var group := str(farm.codex_lore)
	if not LORE_GROUPS.any(func(g): return g[0] == group): group = "grandpa"
	var got := {}
	for row in lore: got[str(row.id)] = row
	var tabs := Control.new()
	tabs.name = "lore_switch"
	tabs.custom_minimum_size = Vector2(0, 22)
	for i in LORE_GROUPS.size():
		var g: Array = LORE_GROUPS[i]
		var ids: Array = MainStory.LORE.keys().filter(func(id): return lore_group_of(str(id)) == g[0])
		var have: int = ids.filter(func(id): return got.has(str(id))).size()
		tabs.add_child(_index_tab(farm, "lore_" + str(g[0]), UiSkin.tex(str(g[2])), "%s %d / %d" % [Loc.t(str(g[1])), have, ids.size()],
			group == g[0], TAB_COLORS[i % TAB_COLORS.size()], Vector2(i * (CODEX_TAB_W + 2.0), 0), farm._book_codex_lore.bind(str(g[0])), false))
	left.add_child(tabs)
	left.move_child(tabs, list.get_index())
	var spec: Array = LORE_GROUPS.filter(func(g): return g[0] == group)[0]
	var ids: Array = MainStory.LORE.keys().filter(func(id): return lore_group_of(str(id)) == group)
	var shown := {}
	if group == "grandpa":
		ids.sort_custom(func(a, b): return _page_no(str(a)) < _page_no(str(b)))
		for id in ids:
			var row = got.get(str(id))
			list.add_child(_paper_row(farm, "note", "lore:" + str(id), str(row.title) if row != null else Loc.t("ui.notebook.lore.missing_page", {"page": _page_no(str(id))}), row != null, picked == "lore:" + str(id)))
	else:
		var have: Array = lore.filter(func(r): return lore_group_of(str(r.id)) == group)
		for row in have:
			var title := str(row.title)
			var who := _lore_who(farm, str(row.id))
			if who != "": title = Loc.t("ui.notebook.lore.who_title", {"who": who, "title": title})
			list.add_child(_paper_row(farm, str(row.kind), "lore:" + str(row.id), title, true, picked == "lore:" + str(row.id)))
		for i in maxi(0, ids.size() - have.size()): list.add_child(_paper_row(farm, "blank", "", "", false, false))
	if ids.is_empty(): list.add_child(_ink(farm, Loc.t("ui.notebook.lore.empty"), 9, FADED))
	if picked.begins_with("lore:") and got.has(picked.substr(5)) and lore_group_of(picked.substr(5)) == group:
		var row: Dictionary = got[picked.substr(5)]
		var who := _lore_who(farm, str(row.id))
		var sub: String = Loc.t("ui.notebook.lore.told_by", {"who": who, "date": farm._date_text(int(row.day))}) if who != "" else farm._date_text(int(row.day))
		shown = {"title": str(row.title), "sub": sub, "text": str(row.text),
			"frame": group in ["photo", "keepsake"], "image": str(MainStory.LORE.get(str(row.id), {}).get("image", ""))}
		if group == "keepsake":
			# 遗物是物品（主线会话 2026-11-12）：main_story_status().keepsakes 是得到了、还在家里储物箱没拿的。
			var waiting: bool = farm.session.main_story_status().get("keepsakes", []).any(func(k): return str(k.get("id", "")) == str(row.id))
			shown["status"] = Loc.t("ui.notebook.lore.in_storage" if waiting else "ui.notebook.lore.in_bag")
	return shown


## 村民回忆是谁讲的（条目的 who：村民编号或名字）。
static func _lore_who(farm, id: String) -> String:
	var who := str(MainStory.LORE.get(id, {}).get("who", ""))
	if who == "": return ""
	var person: Dictionary = farm._character(who) if farm.has_method("_character") else {}
	return str(person.get("name", who)) if not person.is_empty() else who


## 文书的一行：前面一个小图标（信、笔记、神社线索、石刻，不写字）；没拆的信、没得到的旧记点不开。
static func _paper_row(farm, kind: String, id: String, text: String, open: bool, picked: bool) -> Button:
	var row := _btn(farm, text, farm._book_paper_pick.bind(id), picked)
	row.name = "paper_" + (id.replace(":", "_") if id != "" else "blank")
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.clip_text = true
	row.custom_minimum_size = Vector2(0, 18)
	var icon := UiSkin.tex(str(PAPER_ICONS.get(kind, "ur_note")))
	if icon != null:
		row.icon = icon
		row.expand_icon = true
		row.add_theme_constant_override("icon_max_width", 14)
	if not open:
		row.disabled = true
		row.modulate = Color(1, 1, 1, 0.55) if kind == "letter" else Color(1, 1, 1, 0.35)
		if kind == "blank": row.icon = null
	return row


## 图鉴详情页（二级页面）：左页大图、名字、编号、稀有度章、钓到（捉到）几次和最大尺寸；右页出没地点、季节、时段、天气……
## 图鉴详情（2026-11-12 用户：“左边就放一只东西的素材图就行，文字介绍都可以放在右边”）：左页只有返回和一张占满整页的大图（512 像素图鉴图，
## 显示尺寸按屏幕算、不超过原图），名字、编号、捉到几只、最大尺寸、体型、地点、季节、时间、天气、栖息、食性、特性全在右页。
static func _specimen(farm, kind: String, id: String, number: int, shown: Dictionary) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	left.add_child(_back_button(farm))
	# 用户 2026-11-12 再定：“左边就不要框了，直接放虫子什么的就行”——不要卡片框，图直接放在手账纸面上，底下一圈很淡的落地影子。
	var stage := Control.new()
	stage.name = "specimen_plate"
	stage.custom_minimum_size = Vector2(0, 206)  # 左页返回键下面整块，再高会出滚动条
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.draw.connect(_draw_specimen_shadow.bind(stage))
	var icon := species_icon(farm, kind, id, str(shown.name))
	if icon != null:
		var big := _pic(icon, Vector2(84, 84))
		big.name = "specimen_picture"
		big.custom_minimum_size = Vector2.ZERO
		stage.add_child(big)
		stage.resized.connect(_fit_picture.bind(stage, big))
	left.add_child(stage)
	var stars := species_stars(farm, kind, id)
	var stamp := rarity_stamp(stars)
	if stamp != null:
		var mark := _pic(stamp, Vector2(34, 34))
		mark.name = "specimen_stamp"
		mark.size = Vector2(34, 34)
		mark.rotation = 0.14
		stage.add_child(mark)
		mark.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 4)
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 6)
	head_row.add_child(_title(farm, Loc.content(str(shown.name)), 16))
	var number_label := _ink(farm, "№%03d" % number, 9, FADED)
	number_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	head_row.add_child(number_label)
	if kind != "fish":
		# 虫名后面跟标记印章（共用组件 insect_badges.gd，和斗虫名牌同一套；2026-11-11 虫子会话）：图鉴记的是虫种，只有远古、传说两种。
		head_row.name = "CodexHead"
		var bug_kind: Dictionary = farm.session.InsectLife.metadata(id)
		var tags: Array = InsectBadges.of({"ancient": bug_kind.get("ancient", false), "legendary": bug_kind.get("legendary", false)})
		if not tags.is_empty():
			var stamps := InsectBadges.chips(tags, farm.font, farm.settings.ui_size(16))
			stamps.name = "Badges"
			stamps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			head_row.add_child(stamps)
	right.add_child(head_row)
	right.add_child(_rule())
	var seasons_any: Array = []
	if kind == "fish":
		var sp: Dictionary = farm.session.FarmFishing.ecology().get("species", {}).get(id, {})
		var eco: Dictionary = sp.get("ecology", {})
		seasons_any = eco.get("seasons_any", [])
		right.add_child(_fact(farm, "ur_ic_counter", Loc.t("ui.notebook.codex.fish_count", {"count": int(shown.count)})))
		if int(shown.best_size) > 0: right.add_child(_fact(farm, "ur_ic_ruler", Loc.t("ui.notebook.codex.fish_best", {"size": int(shown.best_size)})))
		right.add_child(_fact(farm, "ur_ic_pin", "、".join(eco.get("locations_any", []).map(func(w): return Loc.content(str(FishEcology.LOCATION_NAMES.get(w, w)))))))
		right.add_child(_season_row(farm, seasons_any))
		right.add_child(_fact(farm, "ur_ic_time", _windows(eco.get("minute_windows_any", []))))
		var weather: Array = eco.get("weather_any", [])
		right.add_child(_fact(farm, "ur_ic_weather", Loc.t("ui.notebook.codex.any_weather") if weather.size() >= 7 else "、".join(weather.map(func(w): return Loc.content(str(farm.WEATHER.get(w, w)))))))
		var span: Array = sp.get("source_size_cm_range", [])
		if span.size() == 2: right.add_child(_fact(farm, "ur_ic_ruler", Loc.t("ui.notebook.codex.fish_range", {"low": int(span[0]), "high": int(span[1])})))
		var level: int = farm.session.FarmFishing.book_note_level(int(shown.count), int(shown.best_size), span)
		if Loc.has("tv.fish_note.habit." + id):
			if level >= 2:
				right.add_child(_fact(farm, "ur_ic_pin", Loc.t("tv.fish_note.habit." + id)))
			if level >= 3:
				right.add_child(_fact(farm, "ur_ic_counter", Loc.t("tv.fish_note.veteran." + id)))
	else:
		var meta: Dictionary = farm.session.InsectLife.metadata(id)
		# 体长最大纪录（用户 2026-11-09，存的是 0.1 毫米）。
		right.add_child(_fact(farm, "ur_ic_counter", Loc.t("ui.notebook.codex.insect_count", {"count": int(shown.count)})))
		if int(shown.best_size) > 0: right.add_child(_fact(farm, "ur_ic_ruler", Loc.t("ui.notebook.codex.insect_best", {"size": "%.1f" % (int(shown.best_size) / 10.0)})))
		# 体型（特小～特大，虫表的体型档，斗虫的出场条件按它算；2026-11-11 虫子会话加）。
		var size_text := InsectBadges.size_name(Config.insect_size(str(meta.get("name", shown.name))))
		if size_text != "":
			var size_row := _fact(farm, "ur_ic_ruler", Loc.t("ui.notebook.codex.insect_size", {"size": size_text}))
			size_row.name = "codex_size"
			right.add_child(size_row)
		# 图鉴写清在哪、什么时候、用什么办法找（用户 2026-11-09 虫子获取途径）。
		# 2026-11-11 虫子检查：远古虫、金蝉不是野外捉的，不写时段、天气，只写来历。
		var source := str(meta.get("acquisition_kind", "wild_capture"))
		var spirit_key: String = farm.session.InsectLife.spirit_codex_key(id)
		if spirit_key != "":
			# 超自然虫（2026-11-15 主管定）：只能按条件请出、每种一只，不写出没地、时段、天气、捉法，写请出条件。
			var spirit := _fact(farm, "ur_stamp_legend", Loc.t("ui.notebook.codex.spirit_note"))
			spirit.name = "codex_spirit"
			right.add_child(spirit)
			var call := _fact(farm, "ur_ic_pin", Loc.t(spirit_key))
			call.name = "codex_source"
			right.add_child(call)
		elif source in ["amber_revival", "altar_reward"]:
			var origin := _fact(farm, "ur_ic_pin", Loc.t("ui.notebook.codex.source_amber" if source == "amber_revival" else "ui.notebook.codex.source_altar"))
			origin.name = "codex_source"
			right.add_child(origin)
		else:
			for habitat in meta.get("habitat_alternatives", []):
				right.add_child(_fact(farm, "ur_ic_pin", "、".join(habitat.get("source_location_names", []).map(func(a): return Loc.content(farm.session.World.area_name(str(a)))))))
				for season in habitat.get("seasons", []):
					if not season in seasons_any: seasons_any.append(season)
			if not seasons_any.is_empty(): right.add_child(_season_row(farm, seasons_any))
			var hours := _fact(farm, "ur_ic_time", _windows(meta.get("species_hours", [])))
			hours.name = "codex_time"
			right.add_child(hours)
			var weather: Array = meta.get("species_weather", [])
			right.add_child(_fact(farm, "ur_ic_weather", Loc.t("ui.notebook.codex.any_weather") if weather.size() >= 7 else "、".join(weather.map(func(w): return Loc.content(str(farm.WEATHER.get(w, w)))))))
			var ways: Array = meta.get("capture_methods", [])
			# 稀有条件盖过表里的捉法（2026-11-15 鱼虫核对）：只吃诱饵的只写抹诱饵，只待在最老那棵树上的只写摇树、看树洞。
			match str(farm.session.InsectLife.rare_condition(id)):
				"bait": ways = ways.filter(func(w): return w == "honey")
				"old_tree": ways = ways.filter(func(w): return w in ["tree", "hollow"])
			if not ways.is_empty():
				var how := _fact(farm, "ur_ic_net", "、".join(ways.map(func(w): return Loc.t(CAPTURE[w]) if CAPTURE.has(w) else str(w))))
				how.name = "codex_ways"
				right.add_child(how)
			var condition: String = farm.session.InsectLife.rare_condition(id)
			if condition != "": right.add_child(_fact(farm, "ur_stamp_rare", Loc.t("ui.notebook.codex.rare_only", {"cond": Loc.t("insect.condition."+condition)})))
		right.add_child(_fact(farm, "ur_ic_leaf", Loc.content(farm.session.InsectLife.diet_of({"species": id}))))
		# 专属招、专属特性（2026-11-12 主管定，放右栏食性下面；数据由斗虫会话配，按 InsectLife.own_kit 读，不写死）。
		var kit: Dictionary = farm.session.InsectLife.own_kit(id)
		if str(kit.unique) != "":
			var skill_name := BattleText.skill(str(kit.unique))
			var own := _fact(farm, "ur_stamp_rare", Loc.t("ui.notebook.codex.unique_skill", {"skill": skill_name, "level": int(kit.unique_level)}) if int(kit.unique_level) > 0 else Loc.t("ui.notebook.codex.unique_skill_born", {"skill": skill_name}))
			own.name = "codex_unique"
			_top_icon(own)
			right.add_child(own)
		if str(kit.trait) != "":
			var gift := _fact(farm, "ur_stamp_legend", Loc.t("ui.notebook.codex.trait", {"name": Loc.t("battle.trait." + str(kit.trait) + ".name"), "text": Loc.t("battle.trait." + str(kit.trait) + ".text")}))
			gift.name = "codex_trait"
			_top_icon(gift)
			right.add_child(gift)
	_codex_note(farm, right, Cat_key(id) if kind == "fish" else insect_art_key(farm, id))
	UiMotion.stagger(right)


## 图鉴大图底下的落地影子：纸面上一个很淡的扁椭圆，宽度跟着图走。
static func _draw_specimen_shadow(stage: Control) -> void:
	var pic := stage.get_node_or_null("specimen_picture") as Control
	if pic == null: return
	var center := Vector2(stage.size.x / 2.0, pic.position.y + pic.size.y * 0.86)
	var rx := pic.size.x * 0.3
	for k in 8:  # 一层层叠出来、边上渐淡，像铅笔轻轻擦出的一团影子
		stage.draw_set_transform(center, 0.0, Vector2(1.0, 0.2))
		stage.draw_circle(Vector2.ZERO, rx * (1.0 - k * 0.1), Color(0.35, 0.27, 0.16, 0.022))
	stage.draw_set_transform(Vector2.ZERO)


## 图鉴大图等比居中，限制在图台和原图像素尺寸内。
static func _fit_picture(stage: Control, pic: TextureRect, use_viewport_transform := false) -> void:
	if not is_instance_valid(pic) or pic.texture == null: return
	var px_per_unit := 1.0
	if stage.is_inside_tree():
		var viewport_scale := stage.get_viewport_transform().get_scale().y
		if not use_viewport_transform:
			var view_height := maxf(1.0, stage.get_viewport_rect().size.y)
			viewport_scale = float(stage.get_window().size.y) / view_height
		px_per_unit = stage.get_global_transform_with_canvas().get_scale().y * viewport_scale
	var source := float(maxi(pic.texture.get_width(), pic.texture.get_height()))
	var side := clampf(minf(stage.size.x, stage.size.y) - 8.0, 0.0, source / maxf(0.01, px_per_unit))
	pic.size = Vector2(side, side)
	pic.position = (stage.size - pic.size) / 2.0
	stage.queue_redraw()


## 字会折行的一行：图标对齐第一行字（默认是上下居中）。
static func _top_icon(row: HBoxContainer) -> void:
	if row.get_child_count() > 1: row.get_child(0).size_flags_vertical = Control.SIZE_SHRINK_BEGIN


## 四季小图标一排：出没的季节亮着，别的发灰。
static func _season_row(farm, seasons: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "season_row"
	row.add_theme_constant_override("separation", 4)
	for season in ["spring", "summer", "autumn", "winter"]:
		var pic := _pic(UiSkin.tex("ur_ic_" + season), Vector2(14, 14))
		pic.tooltip_text = str(SEASONS.get(season, season))
		pic.mouse_filter = Control.MOUSE_FILTER_PASS
		if not season in seasons: pic.modulate = Color(0.55, 0.55, 0.55, 0.35)
		row.add_child(pic)
	return row


static func _season_list(seasons: Array) -> String:
	if seasons.size() >= 4: return Loc.t("ui.season.all")
	return "、".join(seasons.map(func(s): return season_name(str(s))))


static func _windows(windows: Array) -> String:
	var parts := []
	for w in windows:
		if w is Array and w.size() == 2:
			parts.append(Loc.t("ui.notebook.codex.all_day") if int(w[0]) <= 0 and int(w[1]) >= 1440 else Loc.t("ui.notebook.codex.time_range", {"from": _clock_text(int(w[0])), "to": _clock_text(int(w[1]))}))
	return "、".join(parts) if not parts.is_empty() else Loc.t("ui.notebook.codex.all_day")


## 时段里过了半夜的写“次日几点”（资料里夜虫写到 26 点，原来显示成“19:00～26:00”）；正好 24 点照写 24:00。
static func _clock_text(minute: int) -> String:
	if minute <= 1440: return "%d:%02d" % [minute / 60, minute % 60]
	return Loc.t("ui.notebook.codex.next_day", {"h": (minute - 1440) / 60, "m": "%02d" % (minute % 60)})


# ---------------------------------------------------------------- 制作（还是要站在家门口才能做；手账里随时能查配方）
static func recipe_groups() -> Array:
	var machines: Dictionary = Config.machines()
	var devices := []
	for id in machines:
		if id == "fusion_table" or machines[id].get("decor", false): continue # 融合在惊蛰宫做（用户 2026-11-02）；摆设是买的
		devices.append(id)
	# 2026-11-09 新物品：能合成的肥料（草木灰、鸡粪肥、米糠肥、油渣饼）单列，别的合成（虫食、鱼饵、消耗品、路面篱笆……）一组。
	var fertilizers := []
	var others := []
	for id in Config.CRAFT_RECIPES:
		if str(Config.Economy.item_metadata(id).get("category", "")) == "fertilizer": fertilizers.append(id)
		else: others.append(id)
	return [[Loc.t("ui.notebook.craft.group.fertilizer"), fertilizers], [Loc.t("ui.notebook.craft.group.other"), others], [Loc.t("ui.notebook.craft.group.device"), devices]]


## 这件还没学会时写怎么学（2026-11-11 农牧报告：制作页不写没学会的配方怎么学）；学会了返回 ""。
## 合成按技能等级学会（总表 craft 的 learn：skill:<技能>:<级>）；古虫复苏箱、养蛊瓮要修好惊蛰宫的某一处。
static func learn_text(farm, id: String) -> String:
	if Config.UNLOCKS.has(id):
		var status: Dictionary = farm.session.unlock_status().get(id, {})
		return Loc.t("ui.notebook.craft.locked_repair", {"need": str(status.get("need", ""))}) if not status.is_empty() and not status.get("open", true) else ""
	var learn := Config.craft_learn(id).split(":")
	if learn.size() != 3 or learn[0] != "skill": return ""
	var skill_id := str(Config.Catalog.SKILL_NAMES.get(learn[1], learn[1]))
	for skill in farm.state.get("progression", {}).get("skills", []):
		if str(skill.id) == skill_id and int(skill.level) < int(learn[2]):
			return Loc.t("ui.notebook.craft.locked_skill", {"skill": Loc.content(str(skill.name)), "need": int(learn[2]), "now": int(skill.level)})
	return ""


## 随手记页：左页按天记的随手记（第一次做成某事后主角写的，带着怎么做），右页想做的事（听说的，做了就划掉）。
static func _notes(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var book = farm.notes_book
	var ids: Array = book.notes.keys()
	ids.sort_custom(func(a, b): return int(book.notes[a]) > int(book.notes[b]) or (int(book.notes[a]) == int(book.notes[b]) and str(a) < str(b)))
	if ids.is_empty(): left.add_child(_wrap(_ink(farm, Loc.t("notes.ui.empty"), 10, FADED)))
	var last_day := -1
	for id in ids:
		var day := int(book.notes[id])
		if day != last_day:
			last_day = day
			left.add_child(_ink(farm, Loc.t("notes.ui.day", {"day": day}), 9, FADED))
		var line := _wrap(_ink(farm, JournalNotes.note_text(farm, str(id)), 10))
		line.name = "note_" + str(id)
		left.add_child(line)
	right.add_child(_title(farm, Loc.t("todo.ui.title"), 12))
	right.add_child(_rule())
	# 没做的在前，做完的划掉放后面
	var todos: Array = book.todo.keys().filter(func(t): return not book.done.has(t)) + book.todo.keys().filter(func(t): return book.done.has(t))
	if todos.is_empty(): right.add_child(_wrap(_ink(farm, Loc.t("todo.ui.empty"), 10, FADED)))
	for id in todos:
		var finished: bool = book.done.has(id)
		var line := _wrap(_ink(farm, ("✓ " if finished else "· ") + JournalNotes.todo_text(str(id)), 10, FADED if finished else INK))
		line.name = "todo_" + str(id)
		right.add_child(line)


## 奶奶的持家手记（2026-11-16 用户定）：别的游戏的教程、操作说明都在这里。左页目录按内容分九类（Guide.CATEGORIES），
## 谁写的不分区、靠字迹区分（奶奶的楷体墨字在前，主角后补的蓝墨水在后）；还没有条目的类不显示；有没看过的条目，那一类和那一条旁边亮小红点，
## 点开看过就灭（存档 guide 的 read）。奶奶的巫女日记是本子最后粘着的几页，修好神社才揭开，揭开了列在最后。右页是点开的那一页。
const HANDBOOK_LAST := ["note.grandma_1", "note.grandma_2", "note.grandma_3"]
static func _handbook_row(farm, id: String, text: String, picked: String, unread := false) -> Button:
	var row := _btn(farm, text, farm._book_pick.bind("handbook", id), id == picked)
	row.name = "guide_" + id.replace(".", "_")
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.custom_minimum_size = Vector2(0, 18)
	if not id.begins_with("note."):  # 目录里也靠字迹区分谁写的
		row.add_theme_font_override("font", farm.GrandmaPage.page_font(farm, id))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: row.add_theme_color_override(c, farm.GrandmaPage.page_ink(id))
	if unread: row.add_child(_red_dot(Vector2(-12, 6), "dot_" + row.name, true))
	return row


## 小红点（新条目）：画一个圆，不写字。right_side 为真时贴在父节点右边缘。
static func _red_dot(at: Vector2, node_name: String, right_side := false) -> Control:
	var dot := RedDot.new()
	dot.name = node_name
	if right_side:
		dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dot.position = Vector2(at.x, at.y)
	else: dot.position = at
	return dot


class RedDot extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(6, 6)

	func _draw() -> void:
		draw_circle(Vector2(3, 3), 3.0, Color("d0402f"))
		draw_arc(Vector2(3, 3), 3.0, 0.0, TAU, 12, Color("fff3e0", 0.8), 1.0)


static func _handbook(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var Guide = farm.Guide
	var g = farm.guide
	var lore := {}
	for row in farm.session.main_story_status().get("lore", []):
		if str(row.get("id", "")) in HANDBOOK_LAST: lore[str(row.id)] = row
	var pages: Array = []
	for cat in Guide.CATEGORIES: pages += g.pages_in(cat)
	pages += lore.keys()
	var picked := str(farm.book_pick)
	if not picked in pages: picked = str(pages[0]) if not pages.is_empty() else ""
	if picked != "" and not g.read.has(picked):
		g.read[picked] = true
		farm._guide_mark("read", picked)
	for cat in Guide.CATEGORIES:
		var rows: Array = g.pages_in(cat)
		if rows.is_empty(): continue
		var head := _ink(farm, Loc.t("guide.cat." + cat), 10, FADED)
		head.name = "handbook_cat_" + cat
		left.add_child(head)
		if rows.any(func(id): return not g.read.has(id)):
			var w: float = title_font().get_string_size(head.text, HORIZONTAL_ALIGNMENT_LEFT, -1, farm.settings.ui_size(10)).x if farm.settings.has_method("ui_size") else 30.0
			head.add_child(_red_dot(Vector2(w + 4.0, 5), "dot_cat_" + cat))
		for id in rows: left.add_child(_handbook_row(farm, id, Guide.title(id), picked, not g.read.has(id)))
	if not lore.is_empty():
		left.add_child(_ink(farm, Loc.t("guide.ui.last_pages"), 10, FADED))
		for id in HANDBOOK_LAST:
			if lore.has(id): left.add_child(_handbook_row(farm, id, str(lore[id].get("title", id)), picked))
	if picked == "":
		right.add_child(_wrap(_ink(farm, Loc.t("guide.ui.none"), 10, FADED)))
		return
	# 2026-11-16（用户：不要一页纯文字）：右页是奶奶手记的一页——旧纸装饰、手写斜体的页名、一排小插图、墨字里按键和关键词红笔划出
	var GrandmaPage = farm.GrandmaPage
	var is_lore := lore.has(picked)
	var page := PanelContainer.new()
	page.name = "handbook_page"
	var paper: StyleBox = UiSkin.hi("handbook/handbook_paper", 10)
	if paper == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color("f6ecd2")
		flat.border_color = Color("d8c49a")
		flat.set_border_width_all(1)
		flat.set_content_margin_all(10)
		flat.shadow_color = Color(0.3, 0.2, 0.1, 0.15)
		flat.shadow_size = 2
		flat.shadow_offset = Vector2(1, 2)
		paper = flat
	page.add_theme_stylebox_override("panel", paper)
	page.add_child(GrandmaPage.Deco.new(picked))
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	page.add_child(inner)
	right.add_child(page)
	var title := _title(farm, str(lore[picked].get("title", "")) if is_lore else Guide.title(picked), 13)
	title.add_theme_font_override("font", GrandmaPage.page_font(farm, picked))
	title.add_theme_color_override("font_color", GrandmaPage.FADED)
	inner.add_child(title)
	if not is_lore:
		var pics: BoxContainer = GrandmaPage.strip(farm, picked, 40.0)
		pics.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_child(pics)
	var words: RichTextLabel = GrandmaPage.ink_label(farm, picked, 11, 200.0)
	words.name = "handbook_text"
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.text = ("[lb]".join(str(lore[picked].get("text", "")).split("["))) if is_lore else GrandmaPage.ink(farm, picked)
	inner.add_child(words)


static func _wrap(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


static func _craft(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var recipes: Dictionary = Config.production().recipes
	var groups := recipe_groups()
	if farm.book_pick == "" and not groups[0][1].is_empty(): farm.book_pick = str(groups[0][1][0])
	# 2026-11-16 界面图形化：每组一个小标题，下面一格一件（成品图标；材料够、学会了的右上角盖章，没学会的变淡），点一格右页看详情
	for group in groups:
		left.add_child(_ink(farm, str(group[0]), 9, FADED))
		var grid := GridContainer.new()
		grid.name = "craft_grid_" + str(group[0])
		grid.columns = 6
		grid.add_theme_constant_override("h_separation", 2)
		grid.add_theme_constant_override("v_separation", 2)
		for id in group[1]:
			var cost: Dictionary = recipes.get(id, {}).get("cost", {}).get("items", {})
			var enough := cost.keys().all(func(item): return farm._quantity(str(item)) >= int(cost[item]))
			var locked := learn_text(farm, str(id)) != ""
			grid.add_child(_craft_cell(farm, str(id), int(recipes.get(id, {}).get("reward", {}).get("items", {}).get(id, 1)), enough and not locked, locked, str(id) == farm.book_pick))
		left.add_child(grid)
	var pick: String = farm.book_pick
	if not recipes.has(pick): return
	var recipe: Dictionary = recipes[pick]
	var made := HBoxContainer.new()
	made.name = "craft_product"
	made.add_theme_constant_override("separation", 6)
	var made_icon := item_icon(farm, pick)
	if made_icon != null: made.add_child(_pic(made_icon, Vector2(30, 30)))
	made.add_child(_title(farm, "%s ×%d" % [farm._item_name(pick), int(recipe.get("reward", {}).get("items", {}).get(pick, 1))], 14))
	right.add_child(made)
	var machine: Dictionary = Config.machines().get(pick, {})
	if machine.get("inputs", {}).size() > 0: right.add_child(_ink(farm, Loc.t("ui.notebook.craft.machine_days", {"days": int(machine.days)}), 9, FADED))
	elif machine.has("storage"): right.add_child(_ink(farm, Loc.t("ui.notebook.craft.chest_slots", {"slots": Config.chest_slots(pick)}), 9, FADED))
	elif pick.ends_with("sprinkler"): right.add_child(_ink(farm, Loc.t("ui.notebook.craft.sprinkler"), 9, FADED))
	elif Config.EQUIPMENT_EFFECTS.has(pick): right.add_child(_ink(farm, Loc.t("ui.notebook.craft.equip", {"note": str(Config.EQUIPMENT_EFFECTS[pick].note)}), 9, FADED))
	var how := learn_text(farm, pick)
	if how != "": right.add_child(_ink(farm, how, 10, Color("a0442c")))
	# 材料：两个一行的小格（图标、有几个/要几个，够了打勾；名字在悬停提示里）
	var cost: Dictionary = recipe.get("cost", {}).get("items", {})
	var needs := GridContainer.new()
	needs.name = "craft_needs"
	needs.columns = 2
	needs.add_theme_constant_override("h_separation", 3)
	needs.add_theme_constant_override("v_separation", 3)
	for item in cost:
		var have: int = farm._quantity(str(item))
		needs.add_child(PaperCards.need_chip(farm, str(item), "%d/%d" % [mini(have, 999), int(cost[item])], have >= int(cost[item]), farm._item_name(str(item))))
	right.add_child(needs)
	var at_home: bool = farm.craft_here()  # 家门口或家里的制作台旁（2026-11-11）
	var make := _btn(farm, Loc.t("ui.notebook.craft.make"), farm._craft_from_book.bind(pick))
	# 2026-11-13 性能：原来每次打开、每点一项都调 session.quote_craft（整份账本序列化再模拟提交，约 100 毫秒，用户感觉“卡一下”）。
	# 按钮能不能点只看在不在家、学没学会、材料够不够；真正按“制作”时会话照常完整检查，不满足的照样提示。
	var enough_all := cost.keys().all(func(item): return farm._quantity(str(item)) >= int(cost[item]))
	make.disabled = not at_home or how != "" or not enough_all
	right.add_child(make)
	if not at_home: right.add_child(_ink(farm, Loc.t("ui.notebook.craft.need_home"), 9, FADED))
	elif how == "" and not enough_all: right.add_child(_ink(farm, Loc.t("ui.notebook.craft.no_mat"), 9, FADED))


## 制作页左边的一格：成品图标，右下角做一次出几个；能做的盖小章，没学会的变淡。
static func _craft_cell(farm, id: String, makes: int, ready: bool, locked: bool, picked: bool) -> Button:
	var body := Control.new()
	var pic := _pic(item_icon(farm, id), Vector2(22, 22))
	pic.position = Vector2(4, 3)
	pic.size = Vector2(22, 22)
	if locked: pic.modulate = Color(0.25, 0.2, 0.15, 0.55)
	body.add_child(pic)
	if makes > 1:
		var n := _ink(farm, "×%d" % makes, 8)
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
		n.position = Vector2(14, 20)
		n.add_theme_color_override("font_outline_color", Color("fff8e6"))
		n.add_theme_constant_override("outline_size", 3)
		body.add_child(n)
	var cell := PaperCards.card("ur_slot", Vector2(30, 30), farm._book_pick.bind("craft", id), body, Color("ffe9a0") if picked else Color.WHITE)
	cell.name = "craft_" + id
	cell.tooltip_text = farm._item_name(id) + ("　" + Loc.wrap("ui.craft.locked", "（未学会）") if locked else "")
	if ready: PaperCards.stamp_on(cell, "ur_stamp_new", 12, Vector2(19, -2), 12)
	return cell


# ---------------------------------------------------------------- 收集
static func _collection(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	# 2026-11-12 用户定：图鉴就是风物志的“物产目录”，这里不再另列一份，只写各类记了多少（直接读图鉴），点一类翻到图鉴那一页。
	left.add_child(_title(farm, Loc.t("ui.notebook.collection.title"), 12))
	var got := {}
	for entry in farm.state.get("progression", {}).get("catalog", []): got[str(entry.id)] = true
	var rows: Array = [{"kind": "fish", "name": Loc.t("ui.notebook.collection.fish"), "found": farm.session.FarmFishing.MAP_IDS.filter(func(id): return got.has(str(id))).size(), "total": farm.session.FarmFishing.MAP_IDS.size()},
		{"kind": "insect", "name": Loc.t("ui.notebook.collection.insect"), "found": farm.session.InsectLife.species().keys().filter(func(id): return got.has(str(id))).size(), "total": farm.session.InsectLife.species().size()}]
	rows.append_array(CodexBook.progress(farm.session.codex_known_items()))
	var found := 0
	var total := 0
	for row in rows:
		found += int(row.found)
		total += int(row.total)
		var line := _btn(farm, "%s  %d / %d" % [Loc.content(str(row.name)), int(row.found), int(row.total)], farm._book_codex_jump.bind(str(row.kind)))
		line.name = "collected_" + str(row.kind)
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
		left.add_child(line)
	left.add_child(_ink(farm, Loc.t("ui.notebook.collection.total", {"found": found, "total": total, "pct": int(round(100.0 * found / maxi(1, total)))}), 9, FADED))
	right.add_child(_btn(farm, Loc.t("ui.notebook.collection.chronicle"), farm.show_chronicle))
	right.add_child(_btn(farm, Loc.t("ui.notebook.collection.naturalist"), farm.show_naturalist))
	var fish: Dictionary = farm.session.fish_book_status()
	if not fish.is_empty(): right.add_child(_ink(farm, Loc.t("ui.notebook.collection.fish_book", {"count": int(fish.count), "total": int(fish.total)}), 10))


# ---------------------------------------------------------------- 成就
## 2026-11-12 界面重设计：成就是一本盖章册——达成的盖朱红章，没达成的只有一个淡淡的印子；点一枚右页写是什么、怎么达成。
## 没达成的成就：一圈灰色虚线（墨色，alpha 是浓淡）。
static func _dashed_ring(alpha: float) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(28, 28)
	var stamp: Texture2D = UiSkin.tex("ur_stamp_empty")  # 2026-11-18 正式图：没盖章的淡墨虚线空印框；缺图退回程序画
	c.draw.connect(func():
		if stamp != null:
			c.draw_texture_rect(stamp, Rect2(Vector2.ZERO, c.size), false, Color(1, 1, 1, clampf(alpha + 0.35, 0.0, 1.0)))
			return
		var r := minf(c.size.x, c.size.y) * 0.5 - 2.0
		for i in 12:
			var a := TAU * i / 12.0
			c.draw_arc(c.size * 0.5, r, a, a + TAU / 24.0, 4, Color(0.36, 0.31, 0.25, alpha), 1.5, true))
	return c

## 名册卡片上的短身份（2026-11-15 主管定，界面检查 UI-13）：原件身份字段的前半句，到第一个逗号、顿号或分号；点开详情页再看全文。
static func short_role(role: String) -> String:
	var cut := role.length()
	for mark in ["，", "、", "；", ",", ";"]:
		var at := role.find(mark)
		if at > 0: cut = mini(cut, at)
	return role.substr(0, cut)

static func _achievements(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var rows: Array = farm.session.achievements_status()
	left.add_child(_fact(farm, "ur_stamp_done", "%d / %d" % [rows.filter(func(r): return int(r.done_day) > 0).size(), rows.size()], 10, FADED))
	if farm.book_pick == "" and not rows.is_empty(): farm.book_pick = str(rows[0].name)
	var grid := GridContainer.new()
	grid.name = "stamp_grid"
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	for index in rows.size():
		var row: Dictionary = rows[index]
		var done := int(row.done_day) > 0
		var cell := Button.new()
		cell.name = "stamp_%d" % index
		cell.focus_mode = Control.FOCUS_NONE
		cell.custom_minimum_size = Vector2(34, 34)
		cell.tooltip_text = str(row.name)
		var on: bool = str(row.name) == farm.book_pick
		for key in ["normal", "hover", "pressed", "disabled"]:
			var back := _box(PICKED if on else Color(1, 1, 1, 0.25 if key == "hover" else 0.0), Color("c0782a") if on else Color(0, 0, 0, 0), 1 if on else 0, 0)
			back.set_corner_radius_all(5)
			cell.add_theme_stylebox_override(key, back)
		# 没达成的画灰色虚线圈（2026-11-15 界面检查 UI-17：原来也画章、只调淡，看着像都拿到了；虚线圈的图还没出，先程序画）
		var mark: Control = _pic(UiSkin.tex("ur_stamp_done"), Vector2(28, 28)) if done else _dashed_ring(0.55 if row.get("available", true) else 0.28)
		mark.position = Vector2(3, 3)
		mark.size = Vector2(28, 28)
		cell.add_child(mark)
		cell.pressed.connect(farm._book_pick.bind("achievements", str(row.name)))
		UiMotion.lively(cell, false)
		grid.add_child(cell)
	left.add_child(grid)
	for row in rows:
		if str(row.name) != farm.book_pick: continue
		var done := int(row.done_day) > 0
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 6)
		var big: Control = _pic(UiSkin.tex("ur_stamp_done"), Vector2(34, 34)) if done else _dashed_ring(0.55)
		big.custom_minimum_size = Vector2(34, 34)
		head.add_child(big)
		var name_label := _title(farm, Loc.content(str(row.name)), 14)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.add_child(name_label)
		right.add_child(head)
		right.add_child(_rule())
		right.add_child(_ink(farm, Loc.content(str(row.condition)), 10))
		right.add_child(_ink(farm, Loc.t("ui.notebook.ach.done", {"date": farm._date_text(int(row.done_day))}) if done else (Loc.t("ui.notebook.ach.locked") if not row.available else Loc.t("ui.notebook.ach.undone")), 10, FADED))


# ---------------------------------------------------------------- 日历
static func day_marks(farm, start: int) -> Dictionary:
	var marks := {}
	var season: String = farm._season_of(start)
	var village = farm.session.Village
	for id in village.config().get("festivals", {}):
		var f: Dictionary = village.festival(id)
		if str(f.get("season", "")) != season: continue
		var day := start + int(f.day) - 1
		var phases: Array = f.get("phases", [])
		var from := int(phases[0].get("from", 0)) if not phases.is_empty() and phases[0] is Dictionary else 0
		marks[day] = marks.get(day, []) + [Loc.t("ui.notebook.calendar.festival_time", {"name": f.name, "h": from / 60, "m": "%02d" % (from % 60)}) if from > 0 else str(f.name)]
	for person in farm.state.get("characters", []):
		if person.get("birthday_known", false) and person.get("birthday") != null and farm._season_of(int(person.birthday)) == season:
			var day := start + (int(person.birthday) - 1) % 28
			marks[day] = marks.get(day, []) + [Loc.t("ui.notebook.calendar.birthday", {"name": person.name})]
	if farm.session != null:
		var boat_days: Dictionary = farm.session.boat_trader_calendar(start)
		for bday in boat_days:
			var info: Dictionary = boat_days[bday]
			marks[bday] = marks.get(bday, []) + [Loc.t("ui.boat.cal_storm_skip" if bool(info.get("storm_skip", false)) else "ui.boat.cal_label")]
			if bool(info.get("package", false)):
				var ptext := Loc.t("ui.boat.cal_order_ready") if bool(info.get("package_ready", false)) else Loc.t("ui.boat.cal_order_next", {"item": Loc.content(str(info.get("order_item", ""))), "qty": int(info.get("order_qty", 1))})
				marks[bday] = marks.get(bday, []) + [ptext]
	return marks


static func _calendar(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var today := int(farm.state.get("day", 1))
	var start := ((today - 1) / 28) * 28 + 1
	if farm.book_pick == "" or int(farm.book_pick) < start or int(farm.book_pick) >= start + 28: farm.book_pick = str(today)
	var marks := day_marks(farm, start)
	var boat_days: Dictionary = farm.session.boat_trader_calendar(start) if farm.session != null else {}
	var fests := {}
	for id in farm.session.Village.config().get("festivals", {}):
		var f: Dictionary = farm.session.Village.festival(id)
		if str(f.get("season", "")) == farm._season_of(start): fests[start + int(f.day) - 1] = true
	left.add_child(_ink(farm, Loc.t("ui.notebook.calendar.header", {"year": (today - 1) / 112 + 1, "season": season_name(farm._season_of(today))}), 11))
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	for i in range(1, 8):
		var head := _ink(farm, Loc.t("ui.weekday.short.%d" % i), 9, FADED)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.custom_minimum_size = Vector2(38, 0)
		grid.add_child(head)
	for i in 28:
		var day := start + i
		var bg: Color = PICKED if str(day) == farm.book_pick else Color("f4cfc0") if fests.has(day) else Color("e9e1cb") if day < today else Color("f8f2e0")
		# 2026-11-12 界面重设计：格子里只写日子；节日盖樱花章、有知道的生日贴蛋糕贴纸，今天套一个红圈。
		var cell := _cell(farm, str(i + 1), farm._book_pick.bind("calendar", str(day)), Vector2(38, 26), bg, Color("b8a27a"), 1)
		cell.name = "day_%d" % (i + 1)
		cell.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cell.add_theme_font_size_override("font_size", farm.settings.ui_size(9))
		var fests_has := fests.has(day)
		var stickers := []
		if fests_has: stickers.append("ur_stamp_rare")
		var bday_suffix := Loc.t("ui.notebook.calendar.birthday_suffix")
		if marks.get(day, []).any(func(t): return str(t).ends_with(bday_suffix)): stickers.append("ur_sticker_cake")
		var boat_info: Dictionary = boat_days.get(day, {})
		if not boat_info.is_empty(): stickers.append("ur_act_boat")
		if bool(boat_info.get("package", false)): stickers.append("ur_act_order")
		if day == today:
			var ring := _pic(UiSkin.tex("ur_slot_selected"), Vector2(44, 32))
			ring.name = "today_ring"
			ring.stretch_mode = TextureRect.STRETCH_SCALE
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ring.position = Vector2(-3, -3)
			ring.size = Vector2(44, 32)
			cell.add_child(ring)
			# 红圈的图中间带一块纸色，会盖住按钮自己的字：日子另写一个标签放在圈上面，贴纸也画在圈上面
			cell.text = ""
			var number := _ink(farm, str(i + 1), 9)
			number.name = "today_number"
			number.autowrap_mode = TextServer.AUTOWRAP_OFF
			number.mouse_filter = Control.MOUSE_FILTER_IGNORE
			number.position = Vector2(5, 6)
			cell.add_child(number)
		if stickers.size() == 1:
			var sticker: String = stickers[0]
			var tint := Color(0.58, 0.58, 0.58, 0.72) if sticker == "ur_act_boat" and bool(boat_info.get("storm_skip", false)) else Color.WHITE
			var pic := _pic(UiSkin.tex(sticker), Vector2(12, 12))
			pic.modulate = tint
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pic.name = sticker
			pic.position = Vector2(24, 7)
			pic.size = Vector2(12, 12)
			cell.add_child(pic)
		else:
			for si in stickers.size():
				var sticker: String = stickers[si]
				var tint := Color(0.58, 0.58, 0.58, 0.72) if sticker == "ur_act_boat" and bool(boat_info.get("storm_skip", false)) else Color.WHITE
				var pic := _pic(UiSkin.tex(sticker), Vector2(10, 10))
				pic.modulate = tint
				pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
				pic.name = sticker
				var col_idx := si / 2
				var row_idx := si % 2
				pic.position = Vector2(26 - col_idx * 11, 2 + row_idx * 11)
				pic.size = Vector2(10, 10)
				cell.add_child(pic)
		grid.add_child(cell)
	left.add_child(grid)
	var pick := int(farm.book_pick)
	right.add_child(_title(farm, "%s · %s%s" % [farm._calendar_date(pick), Loc.t("ui.weekday.short."+str((pick-1)%7+1)), Loc.t("ui.notebook.calendar.today") if pick == today else ""], 14))
	right.add_child(_rule())
	var bday_end := Loc.t("ui.notebook.calendar.birthday_suffix")
	var boat_label := Loc.t("ui.boat.cal_label")
	var storm_label := Loc.t("ui.boat.cal_storm_skip")
	var ready_label := Loc.t("ui.boat.cal_order_ready")
	for text in marks.get(pick, []):
		var s := str(text)
		var fact_icon := "ur_stamp_rare"
		if s.ends_with(bday_end): fact_icon = "ur_sticker_cake"
		elif s == boat_label or s == storm_label: fact_icon = "ur_act_boat"
		elif s == ready_label or bool(boat_days.get(pick, {}).get("package", false)): fact_icon = "ur_act_order"
		right.add_child(_fact(farm, fact_icon, s, 10))
	if not marks.has(pick): right.add_child(_ink(farm, Loc.t("ui.notebook.calendar.none"), 10, FADED))
	right.add_child(_ink(farm, Loc.t("ui.notebook.calendar.tip"), 9, FADED))


# ---------------------------------------------------------------- 地图
## 在屋里时算在门所在的那张户外图上。
static func outdoor_of(area: String) -> String:
	if MAP_LAYOUT.has(area): return area
	for id in MAP_LAYOUT:
		if not TileMaps.has(id): continue
		for e in TileMaps.facts(id).get("exits", []):
			if str(e.get("kind", "")) == "门" and str(World.tile_target(e).get("area", "")) == area: return id
	return ""


static func _map(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var visited := {}
	for a in farm.session.chronicle_status().get("footprints", {}).get("visited", []): visited[str(a)] = true
	var here := outdoor_of(str(farm.area))
	if farm.book_pick == "" or not MAP_LAYOUT.has(farm.book_pick): farm.book_pick = here if here != "" else "farm"
	# 挨着去过的地方先写上名字（2026-11-16 走查：第一天不知道商店街在哪边，没去过的地方全是问号）
	var near := {}
	for id in visited.keys() + [here]:
		if not TileMaps.has(str(id)): continue
		for e in TileMaps.facts(str(id)).get("exits", []):
			if str(e.kind) != "出口": continue
			var t: Dictionary = World.tile_target(e)
			var to := outdoor_of(str(t.get("area", e.to)) if not t.is_empty() else str(e.to))
			if MAP_LAYOUT.has(to): near[to] = true
	# 2026-11-19 Q06：底下铺手绘地图纸，每区的地名（没去过、也不挨着的写问号）写在图上那块空白小牌子上；缺图退回原来的色块。
	var paper: Texture2D = load(MAP_PAPER) if ResourceLoader.exists(MAP_PAPER) else null
	var board := _pic(paper, Vector2(600, 538) * MAP_SCALE) if paper != null else Control.new()
	board.name = "map_board"
	board.custom_minimum_size = Vector2(600 * MAP_SCALE, 538 * MAP_SCALE)
	if paper != null:
		(board as TextureRect).stretch_mode = TextureRect.STRETCH_SCALE
		board.mouse_filter = Control.MOUSE_FILTER_PASS
	left.add_child(board)
	for id in MAP_LAYOUT:
		var r: Array = MAP_LAYOUT[id]
		var seen: bool = visited.has(id) or id == here
		var cell: Button
		var text: String = (Loc.t(MAP_SHORT[id]) if MAP_SHORT.has(id) else id) if seen or near.has(id) else "？"
		if paper != null and MAP_TAG.has(id):
			var t: Array = MAP_TAG[id]
			# 牌子底色：你在这里橙、选中浅黄、去过米白、没去过灰米；字太长时牌子跟着变宽，中心不动
			var bg: Color = Color("f2b05e") if id == here else PICKED if id == farm.book_pick else Color("fbf1d8") if seen else Color("e6dcc4")
			# 按钮本身不写字（按钮的最小高度按字体行高算，会把小牌子撑得很高），字放在里面一个标签上，牌子按实际字宽定大小
			cell = _cell(farm, "", farm._book_pick.bind("map", id), Vector2.ZERO, bg, Color("c0782a") if id == farm.book_pick else Color("9c8460"), 2 if id == farm.book_pick else 1)
			var fs: int = farm.settings.ui_size(8)  # 不小于 8 号（UI-16）
			var ink := _ink(farm, text, fs, INK if seen else FADED)
			ink.name = "map_name"
			ink.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ink.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			ink.grow_horizontal = Control.GROW_DIRECTION_BOTH
			ink.grow_vertical = Control.GROW_DIRECTION_BOTH
			cell.add_child(ink)
			cell.tooltip_text = text
			var words: Vector2 = farm.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			cell.custom_minimum_size = Vector2(maxf(float(t[2]) * MAP_SCALE, words.x + 6.0), maxf(float(t[3] + 2) * MAP_SCALE, fs + 4.0))
			cell.size = cell.custom_minimum_size
			cell.position = Vector2(float(t[0]), float(t[1])) * MAP_SCALE - cell.size / 2.0
		else:
			var bg: Color = Color("f2b05e") if id == here else (PICKED if id == farm.book_pick else Color("cfe0b4")) if seen else Color("d6cdb8")
			cell = _cell(farm, text, farm._book_pick.bind("map", id), Vector2(r[2], r[3]) * MAP_SCALE, bg, Color("c0782a") if id == farm.book_pick else Color("9c8460"), 2 if id == farm.book_pick else 1)
			cell.position = Vector2(float(r[0]) - 66.0, float(r[1]) - 2.0) * MAP_SCALE
			cell.add_theme_font_size_override("font_size", farm.settings.ui_size(8))  # 原来 7 号（UI-16）
		cell.name = "map_" + id
		if id == here:
			# 2026-11-12 界面重设计：你在的那张图上扎一枚红图钉；2026-11-15 界面检查 UI-40：钉在格子右上角，不压地名
			var pin := _pic(UiSkin.tex("ur_ic_pin"), Vector2(11, 14))
			pin.name = "map_pin"
			pin.position = Vector2(maxf(cell.size.x, cell.custom_minimum_size.x) - 6.0, -11.0)
			pin.size = Vector2(11, 14)
			cell.clip_contents = false
			cell.add_child(pin)
		board.add_child(cell)
	var pick: String = farm.book_pick
	var known: bool = visited.has(pick) or pick == here
	right.add_child(_title(farm, Loc.content(str(World.AREAS.get(pick, {}).get("name", pick))) if known or near.has(pick) else Loc.t("ui.notebook.map.unknown_place"), 14))
	right.add_child(_rule())
	if pick == here: right.add_child(_fact(farm, "ur_ic_pin", Loc.t("ui.notebook.map.here") if here == str(farm.area) else Loc.t("ui.notebook.map.here_sub", {"name": str(World.AREAS.get(farm.area, {}).get("name", ""))}), 10))
	elif known: right.add_child(_ink(farm, Loc.t("ui.notebook.map.visited"), 10, FADED))
	elif near.has(pick): right.add_child(_ink(farm, Loc.t("ui.notebook.map.nearby"), 10, FADED))
	right.add_child(_ink(farm, Loc.t("ui.notebook.map.summary", {"visited": MAP_LAYOUT.keys().filter(func(a): return visited.has(a)).size(), "total": MAP_LAYOUT.size()}), 9, FADED))


# ---------------------------------------------------------------- 设置
## 2026-11-09 设置补全：画面、声音、键盘和手柄改键、无障碍、其他，界面在 settings_page.gd；按键说明从实际键位生成。
static func _settings(farm) -> void:
	SettingsPage.render(farm)


# ---------------------------------------------------------------- 退出
# ---------------------------------------------------------------- 爷爷的笔记、扉页（2026-11-12 主线会话转用户定：菜单是爷爷书桌抽屉里那本新笔记本）
## 这本手记叫《流萤手记》（文本表 ui.journal.name）：第一晚在爷爷书桌抽屉里找到的新笔记本，扉页是爷爷的字；背包、图鉴、村民、日记都算写在这本里。
## 爷爷的笔记、奶奶的日记不在手记里另开页签，统一收在图鉴·文书·旧记（主管 2026-11-12 拍板）。


## 扉页（第一晚开场里自动翻开，farm.open_journal_intro）：左页爷爷的字，右页一句引导和“开始记”按钮；合上手记或按按钮都算看完。
static func _flyleaf(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	left.add_child(gap)
	# 2026-11-16 用户定：扉页是爷爷写给孙辈的一段话（比原来两行长），改成靠左、自动折行
	var words := _wrap(_ink(farm, Loc.t("ui.journal.flyleaf"), 11))
	words.name = "flyleaf_words"
	words.add_theme_font_override("font", title_font())
	words.add_theme_constant_override("line_spacing", 4)
	left.add_child(words)
	var sign := _ink(farm, Loc.t("ui.journal.flyleaf_sign"), 10, FADED)
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sign.add_theme_font_override("font", title_font())
	left.add_child(sign)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 30)
	right.add_child(gap2)
	var line := _ink(farm, Loc.t("ui.journal.intro", {"key": farm.binds.key_only("menu")}), 11)
	line.name = "flyleaf_intro"
	right.add_child(line)
	# 2026-11-16 用户：“开始记”按钮没实际作用，去掉。整本盖一层看不见的按钮：点任意处或按确认键就翻过扉页、合上手记；
	# 右页右下角一个轻轻跳动的翻页小箭头（画出来的，不写字）。
	var turn := Button.new()
	turn.name = "flyleaf_begin"
	turn.flat = true
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: turn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	turn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	turn.pressed.connect(farm._journal_intro_close)
	farm.modal.add_child(turn)
	var arrow := TurnArrow.new()
	arrow.name = "flyleaf_arrow"
	turn.add_child(arrow)
	(func():
		if not is_instance_valid(arrow) or not is_instance_valid(farm.modal_body): return
		var page: Node = farm.modal_body
		while page != null and not page is PanelContainer: page = page.get_parent()  # 右页那张纸
		if page == null: page = farm.modal_body
		arrow.global_position = (page as Control).get_global_rect().end - Vector2(46, 44)
		arrow.start()).call_deferred()
	turn.grab_focus.call_deferred()
	farm.cancel_action = farm._journal_intro_close
	UiMotion.stagger(right)


## 扉页右下角的翻页小箭头：一个翻起的纸角加两道往右的折线，左右轻轻跳（减少动态效果时不动）。
class TurnArrow extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(22, 18)

	func start() -> void:
		if UiMotion.reduced: return
		var home := position
		var t := create_tween().set_loops()
		t.tween_property(self, "position", home + Vector2(4, 0), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(self, "position", home, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	func _draw() -> void:
		var corner: Texture2D = UiSkin.tex("ur_page_turn_arrow")  # 2026-11-18 正式图：卷起的纸角加双箭头；缺图退回程序画
		if corner != null:
			draw_texture_rect(corner, Rect2(Vector2(-4, -4), size + Vector2(8, 8)), false)
			return
		var ink := Color("8a6a4a")
		draw_colored_polygon(PackedVector2Array([Vector2(0, 18), Vector2(10, 18), Vector2(0, 8)]), Color("e6d6b0"))
		draw_line(Vector2(10, 18), Vector2(0, 8), Color("b49a6c"), 1.0)
		for x in [9.0, 15.0]:
			draw_polyline(PackedVector2Array([Vector2(x, 3), Vector2(x + 5, 8), Vector2(x, 13)]), ink, 2.0, true)


static func _exit(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	left.add_child(_ink(farm, Loc.t("ui.notebook.exit.title"), 12))
	left.add_child(_ink(farm, farm._save_summary(farm.current_save) if FileAccess.file_exists(farm.current_save) else Loc.t("ui.notebook.exit.no_save"), 10))
	left.add_child(_ink(farm, Loc.t("ui.notebook.exit.tip"), 9, FADED))
	right.add_child(_btn(farm, Loc.t("ui.notebook.exit.to_title"), farm.request_title))
	right.add_child(_btn(farm, Loc.t("ui.notebook.exit.quit"), farm.request_quit))
