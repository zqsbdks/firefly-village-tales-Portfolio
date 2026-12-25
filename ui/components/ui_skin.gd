extends RefCounted
## 界面皮肤（2026-11-08，用户：界面美术也要做，不照搬星露谷）：assets/ui/ 里的手账风部件（ChatGPT 出图，
## tools/art/ui/prepare_ui_art.gd 切图）做成九宫格样式。只换外观，不碰界面逻辑；图缺了就返回 null，调用处退回原来的纯色框。

const DIR := "res://assets/ui/"
## 全游戏字体统一入口（Q05）：
## 一行切换候选字体：把 FONT_PRESET 改为 "default"（现有回退） 或 "candidate_a"（用户 11-19 选定）。
const FONT_PRESET := "candidate_a"  # 用户 2026-11-19 选定 A（清晰手账风）
const PACKED_FALLBACK_FONT_PATH := "res://assets/ChineseFont.ttc"
const FONT_PRESETS := {
	"default": {
		"body_system": ["Microsoft YaHei", "Noto Sans CJK SC"],
		"body_path": PACKED_FALLBACK_FONT_PATH,
		"title_system": ["LXGW WenKai", "KaiTi", "STKaiti", "Kaiti SC", "Microsoft YaHei", "Noto Sans CJK SC"],
		"title_path": PACKED_FALLBACK_FONT_PATH,
	},
	"candidate_a": {
		"body_path": "res://assets/ChineseFont.ttc",
		"title_path": "res://assets/fonts/LXGWWenKai-Medium.ttf",
	},
}
static var font_preset_override := ""
static var _fonts := {}


static func active_font_preset() -> String:
	if font_preset_override != "" and FONT_PRESETS.has(font_preset_override):
		return font_preset_override
	return FONT_PRESET if FONT_PRESETS.has(FONT_PRESET) else "default"


static func clear_font_cache() -> void:
	_fonts.clear()


static func _load_font_file(path: String) -> Font:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Font


static func _build_role_font(role: String) -> Font:
	var preset: Dictionary = FONT_PRESETS.get(active_font_preset(), FONT_PRESETS["default"])
	var sys_key := role + "_system"
	var path_key := role + "_path"
	var fallback := _load_font_file(PACKED_FALLBACK_FONT_PATH)
	var role_file := _load_font_file(str(preset.get(path_key, "")))
	if preset.has(sys_key):
		var sys := SystemFont.new()
		sys.font_names = PackedStringArray(preset[sys_key])
		var fb: Array[Font] = []
		if role_file != null:
			fb.append(role_file)
		elif fallback != null:
			fb.append(fallback)
		if not fb.is_empty():
			sys.fallbacks = fb
		return sys
	if role_file != null:
		if str(preset.get(path_key, "")) != PACKED_FALLBACK_FONT_PATH and fallback != null:
			var dup := role_file.duplicate() as Font
			if dup != null:
				dup.fallbacks = [fallback]
				return dup
		return role_file
	return fallback if fallback != null else ThemeDB.fallback_font


## 正文统一字体。
static func body_font() -> Font:
	var key := "body|" + active_font_preset()
	if not _fonts.has(key):
		_fonts[key] = _build_role_font("body")
	return _fonts[key]


## 标题与手写体统一字体。
static func title_font() -> Font:
	var key := "title|" + active_font_preset()
	if not _fonts.has(key):
		_fonts[key] = _build_role_font("title")
	return _fonts[key]


## 独立画布（斗虫、开场动画等）用字体：default 时维持原有打包字体，切到候选时随正文切换。
static func packed_font() -> Font:
	var key := "packed|" + active_font_preset()
	if not _fonts.has(key):
		if active_font_preset() == "default":
			var f := _load_font_file(PACKED_FALLBACK_FONT_PATH)
			_fonts[key] = f if f != null else ThemeDB.fallback_font
		else:
			_fonts[key] = body_font()
	return _fonts[key]


## 图名 → 九宫格边距 [左, 上, 右, 下]（按图里胶带、圆角、描边的大小定）。
const MARGINS := {
	"ui_panel": [30, 28, 30, 28], "ui_label": [22, 8, 22, 8], "ui_dialogue": [82, 22, 16, 10],
	"ui_button": [11, 11, 11, 11], "ui_button_hover": [11, 11, 11, 11], "ui_button_pressed": [11, 11, 11, 11],
	"ui_slot": [10, 10, 10, 10], "ui_slot_selected": [14, 14, 14, 14],
	"ui_book_cover": [24, 24, 24, 24], "ui_book_page": [18, 14, 14, 14], "ui_book_spine": [2, 31, 2, 5],
	"ui_fish_frame": [18, 18, 18, 18], "ui_fish_meter": [8, 9, 8, 9], "ui_hp_frame": [12, 7, 12, 7], "ui_name_teal": [14, 12, 14, 12], "ui_name_red": [14, 12, 14, 12],
	"ui_tab_0": [4, 10, 14, 10], "ui_tab_1": [4, 10, 14, 10], "ui_tab_2": [4, 10, 14, 10], "ui_tab_3": [4, 10, 14, 10], "ui_tab_4": [4, 10, 14, 10],
}

## 竖向平铺而不是拉伸的（纸页左边的装订孔、封皮缝线拉长了难看）。
const TILE_V := ["ui_book_page", "ui_book_cover"]

static var _tex := {}


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		var path := DIR + name + ".png"
		_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _tex[name]


## 九宫格样式；content 是内容离边的距离（不写就用九宫格边距的一半）。
static var _boxes := {}


static func box(name: String, content: int = -1, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var key := "%s|%d|%s" % [name, content, tint.to_html()]
	if _boxes.has(key):
		return _boxes[key]
	var t := tex(name)
	if t == null:
		return null
	var m: Array = MARGINS.get(name, [8, 8, 8, 8])
	var s := StyleBoxTexture.new()
	s.texture = t
	s.texture_margin_left = m[0]
	s.texture_margin_top = m[1]
	s.texture_margin_right = m[2]
	s.texture_margin_bottom = m[3]
	s.modulate_color = tint
	if name in TILE_V:
		s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	var sides := [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]
	for i in 4:
		s.set_content_margin(sides[i], content if content >= 0 else maxf(4.0, m[i] * 0.5))
	_boxes[key] = s
	return s


## 新手账皮肤（2026-11-11 界面重设计，共用）：图按原图大小存在 assets/ui/ur_*.png，用 HiStyle 画（见 hi_style.gd）。
## 图名 → [贴图边距 [左,上,右,下]（贴图像素）, 几个贴图像素算一个界面像素, 默认内容边距 [左,上,右,下]（界面像素）]。
const HiStyle = preload("res://ui/components/hi_style.gd")
const HI := {
	"ur_panel": [[170, 124, 170, 124], 3.6, [18, 14, 18, 14]],
	"ur_card": [[156, 64, 46, 46], 4.4, [9, 5, 9, 5]],
	"ur_note": [[46, 88, 68, 68], 3.4, [9, 17, 11, 10]],
	"ur_label": [[72, 32, 72, 32], 4.4, [20, 3, 20, 3]],
	"ur_receipt": [[32, 44, 32, 96], 2.6, [9, 13, 9, 32], "fcedcc"],
	"ur_dialogue": [[310, 90, 120, 80], 3.0, [30, 11, 16, 12]],  # 对话框：左上角木牌（名字写在牌上）、右上叶子、左下青海波  # 第四项：中间填的纸色（不拉贴图中间印的虚线）
	"ur_dialogue_narration": [[150, 90, 100, 90], 3.0, [30, 14, 16, 12]],  # 旁白对白框（2026-11-16）：无名字牌和樱花
	"handbook/handbook_paper": [[240, 48, 80, 48], 4.5, [10, 6, 8, 6]],  # 奶奶手记手写页纸（2026-11-16）：左边留红竖线装订区
	"ur_item_card": [[46, 100, 46, 46], 3.6, [10, 28, 10, 9]],
	"ur_button": [[74, 54, 74, 64], 6.2, [11, 3, 11, 5]],
	"ur_button_hover": [[74, 56, 74, 66], 6.2, [11, 3, 11, 5]],
	"ur_button_pressed": [[72, 48, 72, 48], 6.2, [11, 4, 11, 4]],
	"ur_button_disabled": [[72, 52, 72, 62], 6.2, [11, 3, 11, 5]],
	# 读档、选人物、创建人物三页的大木牌按钮（2026-11-12，art_work/start_book_assets_20261112）：384×128，按钮高约 30
	"ur_wood_button": [[56, 42, 56, 48], 4.2, [14, 3, 14, 5]], "ur_wood_button_hover": [[56, 42, 56, 48], 4.2, [14, 3, 14, 5]],
	"ur_wood_button_pressed": [[56, 42, 56, 48], 4.2, [14, 4, 14, 4]], "ur_wood_button_disabled": [[56, 42, 56, 48], 4.2, [14, 3, 14, 5]],
	"ur_tab_0": [[60, 52, 62, 52], 6.5, [9, 2, 4, 2]], "ur_tab_1": [[60, 52, 62, 52], 6.5, [9, 2, 4, 2]], "ur_tab_2": [[60, 52, 62, 52], 6.5, [9, 2, 4, 2]],
	"ur_tab_3": [[60, 52, 62, 52], 6.5, [9, 2, 4, 2]], "ur_tab_4": [[60, 52, 62, 52], 6.5, [9, 2, 4, 2]], "ur_tab_5": [[60, 52, 62, 52], 6.5, [9, 2, 4, 2]],
	"ur_tab_on": [[78, 46, 100, 46], 6.2, [11, 2, 12, 2]],
	"ur_slot": [[74, 74, 74, 74], 9.6, [2, 2, 2, 2]],
	"ur_slot_locked": [[74, 74, 74, 74], 9.6, [2, 2, 2, 2]],
	"ur_portrait_frame": [[100, 100, 100, 100], 7.6, [7, 7, 7, 7]],
	"ur_person_card": [[180, 66, 156, 66], 6.6, [6, 4, 8, 4]],
	"ur_specimen": [[44, 74, 44, 96], 6.9, [4, 9, 4, 4]],
	"ur_book_page": [[76, 46, 46, 46], 1.72, [31, 12, 12, 10]],
	"ur_book_cover": [[0, 0, 0, 0], 1.58, [15, 13, 24, 13]],
	"ur_bubble": [[62, 62, 62, 96], 6.0, [7, 4, 7, 11]],
	"ur_bar": [[38, 32, 38, 32], 6.0, [3, 2, 3, 2]],
	"ur_status": [[300, 60, 60, 60], 3.6, [70, 8, 10, 8]],
	"ur_meter_frame": [[22, 20, 22, 20], 5.0, [1, 1, 1, 1]],  # 体力、水的量槽边框（2026-11-16，Codex 出图 F:/gg_codex/hud_panel_s1）
	"ur_hotbar": [[110, 70, 110, 70], 5.0, [14, 6, 14, 6]],
}
static var _hi := {}


## 取新皮肤的九宫格样式；content 不写用表里的默认内容边距，写了四边都用这个数。没有这张图返回 null。
static func hi(name: String, content: int = -1, tint: Color = Color.WHITE) -> StyleBox:
	var key := "%s|%d|%s" % [name, content, tint.to_html()]
	if _hi.has(key): return _hi[key]
	var t := tex(name)
	if t == null or not HI.has(name): return null
	var row: Array = HI[name]
	var s := HiStyle.new()
	s.texture = t
	s.margins = row[0]
	s.texels = float(row[1])
	s.tint = tint
	if row.size() > 3: s.center_fill = Color(str(row[3]))
	var sides := [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]
	for i in 4: s.set_content_margin(sides[i], float(content) if content >= 0 else float(row[2][i]))
	_hi[key] = s
	return s


## 横着翻过来用的新皮肤样式（左页的纸：装订孔在右边）；左右内容边距跟着对调。
static func hi_flipped(name: String) -> StyleBox:
	var key := name + "|flip"
	if _hi.has(key): return _hi[key]
	var base = hi(name)
	if base == null: return null
	var s := HiStyle.new()
	s.texture = base.texture
	s.margins = base.margins
	s.texels = base.texels
	s.tint = base.tint
	s.flip_h = true
	s.center_fill = base.center_fill
	s.set_content_margin(SIDE_LEFT, base.get_content_margin(SIDE_RIGHT))
	s.set_content_margin(SIDE_RIGHT, base.get_content_margin(SIDE_LEFT))
	s.set_content_margin(SIDE_TOP, base.get_content_margin(SIDE_TOP))
	s.set_content_margin(SIDE_BOTTOM, base.get_content_margin(SIDE_BOTTOM))
	_hi[key] = s
	return s


## 物品品质角标（2026-11-16，docs/art/界面补图_20261116.md）：普通不画，1 银星、2 金星、3 紫星。
const QUALITY_ICONS := {1: "ur_quality_silver", 2: "ur_quality_gold", 3: "ur_quality_iridium"}
const QUALITY_MARKS := {1: "1", 2: "2", 3: "3"}


static func quality_tex(quality: int) -> Texture2D:
	return tex(str(QUALITY_ICONS.get(quality, ""))) if QUALITY_ICONS.has(quality) else null


## 在 CanvasItem 上画品质星；色弱模式下另加数字标记 1/2/3，不单靠银/金/紫区分。
static func draw_quality(ci: CanvasItem, rect: Rect2, quality: int, marks_bad := false, font: Font = null) -> void:
	var q := clampi(quality, 1, 3)
	var q_tex := quality_tex(q)
	if q_tex != null: ci.draw_texture_rect(q_tex, rect, false)
	if marks_bad and font != null:
		var mark := str(QUALITY_MARKS.get(q, ""))
		var pos := rect.end - Vector2(4, 0)
		ci.draw_string_outline(font, pos, mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, 2, Color("294d52"))
		ci.draw_string(font, pos, mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("fff8e6"))


## 控件版品质星；色弱模式下附带 QualityMark 子标签 1/2/3。
static func quality_node(quality: int, marks_bad := false, font: Font = null, px := 10.0) -> Control:
	var q := clampi(quality, 1, 3)
	var q_tex := quality_tex(q)
	if q_tex == null: return null
	var pic := TextureRect.new()
	pic.name = "quality_star"
	pic.texture = q_tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(px, px)
	pic.size = Vector2(px, px)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if marks_bad:
		var lbl := Label.new()
		lbl.name = "QualityMark_%d" % q
		lbl.text = str(QUALITY_MARKS.get(q, ""))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if font != null: lbl.add_theme_font_override("font", font)
		lbl.add_theme_font_size_override("font_size", 7)
		lbl.add_theme_color_override("font_color", Color("fff8e6"))
		lbl.add_theme_color_override("font_outline_color", Color("294d52"))
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.position = Vector2(px - 4.0, px - 7.0)
		pic.add_child(lbl)
	return pic


## HUD 里直接画一个框：放得下胶带角的（高 64 以上）用大面板，矮的用标签条。优先用新手账皮肤，画不出来返回 false。
static func draw_panel(ci: CanvasItem, rect: Rect2) -> bool:
	var big := rect.size.y >= 64.0 and rect.size.x >= 72.0
	var s: StyleBox = hi("ur_panel" if big else "ur_label")
	if s == null: s = box("ui_panel" if big else "ui_label")
	if s == null:
		return false
	ci.draw_style_box(s, rect)
	return true
