extends RefCounted
## 标题之后的三页（2026-11-12 用户通过第二版样张 art_work/title_flow_20261112/raw/flow2_saves.png、flow2_hero.png、flow2_create.png）：
## 读取存档（farm.modal_kind "load"）→ 选人物（"hero"）→ 创建人物（"create"）。
## 和《流萤手记》同一本本子（皮封、两页纸、装订孔），不带页签；版面简洁、留白多；人物用地图上的小人放大画；创建页可选发型、上衣、下装、眼镜（2026-11-16 换装试做，部件见 parts.json）；
## 按钮尽量用图标（字走文本表，悬停有提示）。返回键（farm.cancel_action）一层层往回退。

const Notebook = preload("res://ui/clear_farm/notebook.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Loc = preload("res://runtime/localization.gd")
const HeroFigure = preload("res://ui/clear_farm/hero_preview.gd")
const Glyph = preload("res://ui/clear_farm/start_glyph.gd")
const HeartEvents = preload("res://runtime/heart_events.gd")
const Prop = preload("res://ui/clear_farm/prop.gd")
const PER_PAGE := 4  ## 读档页左边一页四张卡（最后一张可能是“＋”新建）
const KINDS := ["load", "hero", "create", "recovery"]
const INK := Color("3b3326")
const FADED := Color("8a7a5c")

static var save_pick := ""          ## 读档页选中的存档
static var recovery_pick := ""      ## 恢复页选中的备份路径
static var hero_back := Callable()  ## 选人物页的返回：从读档页来回读档页，从标题来回标题


## 翻开本子（或在本子里翻到另一页）：返回 [左页正文, 右页正文]。
static func _book(farm, kind: String, on_cancel: Callable) -> Array:
	var old_kind: String = farm.modal_kind if is_instance_valid(farm.modal) else ""
	var was_open := old_kind in KINDS
	farm._close_modal()
	farm.held_keys.clear()
	farm.mouse_target = false
	farm.modal_kind = kind
	farm.cancel_action = on_cancel
	var modal := Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	farm.canvas.add_child(modal)
	farm.modal = modal
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.06, 0.03, 0.2)  # 标题背景只压暗一点，本子像摊在画面上
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(shade)
	var cover := PanelContainer.new()
	cover.name = "StartBook"
	cover.position = Vector2(34, 14)
	cover.size = Vector2(572, 332)
	cover.add_theme_stylebox_override("panel", Notebook._skin_hi("ur_book_cover", Notebook._skin("ui_book_cover", 11, Notebook._box(Notebook.COVER, Notebook.COVER_EDGE, 2, 5))))
	modal.add_child(cover)
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 5)
	cover.add_child(spread)
	var left := Notebook._sheet(farm, spread, 1.0, "", "", true)
	var right := Notebook._sheet(farm, spread, 1.0, "", "", false)
	for body in [left, right]:
		var scroll: ScrollContainer = body.get_parent()
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED  # 2026-11-12 用户：开场界面不要滚动条
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	farm.modal_body = left
	farm.settings.fit_window(modal)
	var papers := [left.get_meta("paper"), right.get_meta("paper")]
	if not was_open: UiMotion.open_book(cover, papers)
	elif old_kind != kind: UiMotion.flip(papers[0], papers[1], KINDS.find(kind) > KINDS.find(old_kind))
	return [left, right]


static func _gap(parent: Control, h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


static func _fill(parent: Control) -> Control:
	var c := _gap(parent, 0)
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func _center(parent: Control, child: Control) -> CenterContainer:
	var box := CenterContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(child)
	parent.add_child(box)
	return box


## 小圆木纽扣按钮（返回、删除）：图标在中间，悬停提示写它是做什么的。
static func _round(farm, name: String, glyph: String, tip: String, callback: Callable) -> Button:
	var b := Button.new()
	b.name = name
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE  # 手柄第一次导航时 FocusNav 才设成可聚焦
	b.custom_minimum_size = Vector2(28, 26)
	for key in ["normal", "hover", "pressed", "disabled"]:
		var style := UiSkin.hi({"hover": "ur_round_hover", "pressed": "ur_round_pressed", "disabled": "ur_round_disabled"}.get(key, "ur_round"))
		if style == null:
			style = Notebook._box(Color("efe2c2") if key != "hover" else Color("f6ead0"), Color("b39c74"), 1, 2)
			style.set_corner_radius_all(6)
		b.add_theme_stylebox_override(key, style)
	b.pressed.connect(callback)
	var g := Glyph.make(glyph, 14)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP]: g.set_offset(side, 6)
	for side in [SIDE_RIGHT, SIDE_BOTTOM]: g.set_offset(side, -6)
	b.add_child(g)
	UiMotion.lively(b, false)
	return b


## 大木牌按钮（继续、开始）：图标加一个短词。
static func _wood(farm, name: String, glyph: String, text: String, callback: Callable, width := 112.0) -> Button:
	var b: Button = farm._button(text, callback, width)
	b.name = name
	b.focus_mode = Control.FOCUS_NONE  # 手柄第一次导航时 FocusNav 才设成可聚焦
	b.custom_minimum_size = Vector2(width, 30)
	b.add_theme_font_override("font", Notebook.title_font())
	b.add_theme_font_size_override("font_size", farm.settings.ui_size(13))
	b.icon = _glyph_texture(glyph)
	b.add_theme_constant_override("icon_max_width", 16)
	# 大木牌（2026-11-12 出图）：四种状态各一张，没有图退回普通按钮样子
	for key in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := UiSkin.hi({"hover": "ur_wood_button_hover", "focus": "ur_wood_button_hover", "pressed": "ur_wood_button_pressed", "disabled": "ur_wood_button_disabled"}.get(key, "ur_wood_button"))
		if style != null: b.add_theme_stylebox_override(key, style)
	UiMotion.lively(b)
	return b


## 图标做成贴图给按钮用：有美术图用图，没有用替身线条图标先画成一张小图。
static var _glyph_cache := {}
static func _glyph_texture(glyph: String) -> Texture2D:
	var art := UiSkin.tex("ur_ic_" + glyph)
	if art != null: return art
	if _glyph_cache.has(glyph): return _glyph_cache[glyph]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	match glyph:
		"play":
			for y in 32:
				for x in 32:
					if x >= 9 and x <= 26 and absf(y - 16.0) <= (26.0 - x) * 0.62: img.set_pixel(x, y, Color("7a4a22"))
		"sprout":
			var g := Color("5f9a3a")
			for y in range(13, 28): for x in range(15, 18): img.set_pixel(x, y, g)
			for y in 32:
				for x in 32:
					var a := Vector2(x - 10.0, y - 13.0).rotated(0.5)
					var c := Vector2(x - 22.0, y - 11.0).rotated(-0.5)
					if (a.x * a.x) / 49.0 + (a.y * a.y) / 12.0 <= 1.0 or (c.x * c.x) / 56.0 + (c.y * c.y) / 14.0 <= 1.0: img.set_pixel(x, y, g)
	var tex := ImageTexture.create_from_image(img)
	_glyph_cache[glyph] = tex
	return tex


## 卡片底：纸色圆角小卡，选中的那张浅黄底、橙边。
static func _card_style(picked: bool, hover := false) -> StyleBoxFlat:
	var bg := Color("fff2cc") if picked else Color("efe5c9")
	if hover: bg = bg.lightened(0.25)
	var s := Notebook._box(bg, Color("e0a63a") if picked else Color("cdb98f"), 2 if picked else 1, 4)
	s.set_corner_radius_all(6)
	s.shadow_color = Color(0.35, 0.25, 0.12, 0.18)
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 1)
	return s


static func _quiet(node: Node) -> void:
	for c in node.get_children():
		if c is Control: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quiet(c)


static func _icon_line(farm, icon: String, text: String, size := 10, icon_side := 12.0, fill := true) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var tex := UiSkin.tex(icon)
	if tex != null: row.add_child(Notebook._pic(tex, Vector2(icon_side, icon_side)))
	var label := Notebook._ink(farm, text, size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if fill:
		label.clip_text = true
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


# ───────────── 读取存档 ─────────────
## 左页：一页四张卡（人物小人、名字、农场名，季节·钱·存的时间三个小图标），最后一张“＋”是新的物语；多了底下左右箭头加圆点翻。
## 右页：选中那份的人物站在草地上、三行详情；左下返回，右下删除和大木牌“继续”。
static func saves(farm) -> void:
	var pages: Array = _book(farm, "load", farm.show_start_menu)
	var left: VBoxContainer = pages[0]
	var right: VBoxContainer = pages[1]
	var list: Array = farm._save_list()
	var cards: Array = list.duplicate()
	cards.append({})  # 最后一张“＋”
	var count := maxi(1, ceili(cards.size() / float(PER_PAGE)))
	farm._save_page = clampi(farm._save_page, 0, count - 1)
	var shown: Array = cards.slice(farm._save_page * PER_PAGE, (farm._save_page + 1) * PER_PAGE)
	if save_pick == "" or not shown.any(func(e): return str(e.get("path", "")) == save_pick):
		save_pick = str(shown[0].get("path", "")) if not shown.is_empty() else ""
	var head := Notebook._title(farm, Loc.t("ui.saves.title"), 13)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(head)
	left.add_child(Notebook._rule())
	var cards_box := VBoxContainer.new()
	cards_box.name = "save_cards"
	cards_box.add_theme_constant_override("separation", 5)
	left.add_child(cards_box)
	for entry in shown:
		cards_box.add_child(_new_card(farm) if entry.is_empty() else _save_card(farm, entry))
	farm.modal_body = cards_box
	_fill(left)
	if count > 1:
		var pager := PagerDots.new()
		pager.name = "save_pager"
		pager.set_pages(count, farm._save_page)
		pager.page_changed.connect(func(i): farm._save_page = i; save_pick = ""; saves(farm))
		_center(left, pager)
	_save_detail(farm, right, list)
	UiMotion.stagger(cards_box)


static func _save_card(farm, entry: Dictionary) -> Button:
	var path := str(entry.path)
	var info: Dictionary = farm._save_info(path)
	var b := Button.new()
	b.name = "save_" + path.get_file().get_basename()
	b.focus_mode = Control.FOCUS_NONE  # 手柄第一次导航时 FocusNav 才设成可聚焦
	b.custom_minimum_size = Vector2(0, 52)
	var picked := path == save_pick
	for key in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(key, _card_style(picked, key == "hover" or key == "focus"))
	b.pressed.connect(_pick_save.bind(farm, path))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -6
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	var face = HeroFigure.new().setup(str(info.gender), 1.4, picked, false)
	face.custom_minimum_size = Vector2(34, 46)
	_center(row, face)
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	if not info.ok:
		text.add_child(Notebook._ink(farm, Loc.t("ui.saves.broken"), 10, FADED))
	else:
		var nm := Notebook._title(farm, str(info.name) if str(info.name) != "" else Loc.t("ui.saves.unnamed"), 11)
		nm.clip_text = true
		text.add_child(nm)
		var facts := HBoxContainer.new()
		facts.add_theme_constant_override("separation", 6)
		facts.add_child(_icon_line(farm, "ur_ic_" + str(info.season), str(info.date), 8, 10, false))
		facts.add_child(_icon_line(farm, "icon_coin", str(info.money), 8, 10, false))
		facts.add_child(_icon_line(farm, "ur_ic_time", str(info.short_when), 8, 10, false))
		text.add_child(facts)
	_quiet(b)
	UiMotion.lively(b, false)
	return b


static func _new_card(farm) -> Button:
	var b := Button.new()
	b.name = "save_new"
	b.tooltip_text = Loc.t("ui.saves.new")
	b.focus_mode = Control.FOCUS_NONE  # 手柄第一次导航时 FocusNav 才设成可聚焦
	b.custom_minimum_size = Vector2(0, 40)
	for key in ["normal", "hover", "pressed", "focus"]:
		var s := _card_style(false, key == "hover" or key == "focus")
		s.bg_color.a = 0.6
		s.border_color = Color(0.7, 0.62, 0.45, 0.6)
		b.add_theme_stylebox_override(key, s)
	b.pressed.connect(farm.request_new_game)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	var plate := PanelContainer.new()
	var ps := Notebook._box(Color("f3ead2"), Color("cdb98f"), 1, 3)
	ps.set_corner_radius_all(5)
	plate.add_theme_stylebox_override("panel", ps)
	plate.add_child(Glyph.make("plus", 22))
	_center(row, plate)
	var words := Notebook._ink(farm, Loc.t("ui.saves.new"), 10, FADED)
	words.autowrap_mode = TextServer.AUTOWRAP_OFF
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	_quiet(b)
	UiMotion.lively(b, false)
	return b


static func _pick_save(farm, path: String) -> void:
	if path == save_pick:
		if not farm._save_info(path).ok:
			var rec: Dictionary = farm.session.save_recovery(path)
			if rec.get("status", "") != "unsupported" and not rec.get("backups", []).is_empty():
				farm.show_save_recovery(path)
				return
		farm.request_load(path)  # 再点一下选中的那张＝继续
		return
	save_pick = path
	var a = farm._audio()
	if a != null: a.ui("ui_page")
	saves(farm)


static func _save_detail(farm, right: VBoxContainer, list: Array) -> void:
	_gap(right, 14)
	if save_pick == "":
		_fill(right)
		var none := Notebook._ink(farm, Loc.t("ui.saves.empty"), 11, FADED)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		right.add_child(none)
		_fill(right)
		var bottom := HBoxContainer.new()
		bottom.add_child(_round(farm, "book_back", "back", Loc.t("ui.notebook.back"), farm.show_start_menu))
		right.add_child(bottom)
		return
	var info: Dictionary = farm._save_info(save_pick)
	var figure = HeroFigure.new().setup(str(info.gender), 2.3, true, true)
	figure.name = "save_figure"
	_center(right, figure)
	_gap(right, 12)
	var facts := VBoxContainer.new()
	facts.add_theme_constant_override("separation", 7)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_child(facts)
	right.add_child(pad)
	var rec := {}
	if info.ok:
		var who := str(info.name) if str(info.name) != "" else Loc.t("ui.saves.unnamed")
		var nm := Notebook._title(farm, who + "  ·  " + HeartEvents.farm_display(str(info.farm)), 13)
		nm.clip_text = true
		facts.add_child(nm)
		facts.add_child(_icon_line(farm, "ur_ic_" + str(info.season), Loc.t("ui.saves.year_date", {"year": info.year, "date": info.date}), 11, 15))
		facts.add_child(_icon_line(farm, "icon_coin", "%s G" % str(info.money), 11, 15))
		facts.add_child(_icon_line(farm, "ur_ic_time", Loc.t("ui.saves.saved_at", {"time": info.when}), 11, 15))
	else:
		rec = farm.session.save_recovery(save_pick)
		if rec.get("status", "") == "unsupported" and str(rec.get("message", "")) != "":
			facts.add_child(Notebook._ink(farm, str(rec.message), 10, FADED))
		else:
			facts.add_child(Notebook._ink(farm, Loc.t("ui.saves.broken"), 11, FADED))
			if not rec.get("backups", []).is_empty():
				facts.add_child(Notebook._ink(farm, Loc.t("ui.saves.recoverable"), 10, Color("8c4d1e")))
	_fill(right)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	bottom.add_child(_round(farm, "book_back", "back", Loc.t("ui.notebook.back"), farm.show_start_menu))
	_fill(bottom)
	bottom.add_child(_round(farm, "save_delete", "trash", Loc.t("ui.saves.delete"), farm.request_delete_save.bind(save_pick)))
	if not info.ok and rec.get("status", "") != "unsupported" and not rec.get("backups", []).is_empty():
		bottom.add_child(_wood(farm, "save_recover", "play", Loc.t("ui.saves.recover"), farm.show_save_recovery.bind(save_pick), 96))
	else:
		var go := _wood(farm, "save_continue", "play", Loc.t("ui.saves.continue"), farm.request_load.bind(save_pick), 96)
		go.disabled = not info.ok
		bottom.add_child(go)
	right.add_child(bottom)
	UiMotion.stagger(facts)


# ───────────── 坏档恢复 ─────────────
## 左页：出错原因与可用备份列表（日结备份 / 升级前备份，按时间从新到旧）；右页：选中备份的预览与恢复按钮。
static func recovery(farm, path: String, load_result: Dictionary = {}) -> void:
	var pages: Array = _book(farm, "recovery", farm.show_load_menu)
	var left: VBoxContainer = pages[0]
	var right: VBoxContainer = pages[1]
	var rec: Dictionary = farm.session.save_recovery(path)
	var backups: Array = rec.get("backups", [])
	if recovery_pick == "" or not backups.any(func(b): return str(b.get("path", "")) == recovery_pick):
		recovery_pick = str(backups[0].get("path", "")) if not backups.is_empty() else ""
	var head := Notebook._title(farm, Loc.t("ui.recovery.title"), 13)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(head)
	left.add_child(Notebook._rule())
	left.add_child(Notebook._ink(farm, Loc.t("ui.recovery.subtitle"), 10, INK))
	var status := str(rec.get("status", ""))
	var reason_key := "ui.recovery.reason_missing" if status == "missing" else ("ui.recovery.reason_damaged" if status == "damaged" else "ui.recovery.reason_load")
	left.add_child(Notebook._ink(farm, Loc.t(reason_key), 9, Color("9a4228")))
	_gap(left, 4)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(scroll)
	var cards_box := VBoxContainer.new()
	cards_box.name = "recovery_cards"
	cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_box.add_theme_constant_override("separation", 5)
	scroll.add_child(cards_box)
	if backups.is_empty():
		cards_box.add_child(Notebook._ink(farm, Loc.t("ui.recovery.no_backups"), 10, FADED))
	else:
		for entry in backups:
			cards_box.add_child(_backup_card(farm, path, entry, load_result))
	farm.modal_body = cards_box
	var diag_hint := Notebook._ink(farm, Loc.t("ui.recovery.diag_saved"), 8, FADED)
	diag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(diag_hint)
	_recovery_detail(farm, right, path, backups)
	UiMotion.stagger(cards_box)


static func _backup_card(farm, save_path: String, entry: Dictionary, load_result: Dictionary) -> Button:
	var b_path := str(entry.get("path", ""))
	var info: Dictionary = farm._save_info(b_path)
	var kind := str(entry.get("kind", "day"))
	var b := Button.new()
	b.name = "backup_" + b_path.get_file().get_basename()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 48)
	var picked := b_path == recovery_pick
	for key in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(key, _card_style(picked, key == "hover" or key == "focus"))
	b.pressed.connect(func():
		if b_path == recovery_pick:
			farm.request_save_recovery(save_path, b_path)
			return
		recovery_pick = b_path
		var a = farm._audio()
		if a != null: a.ui("ui_page")
		recovery(farm, save_path, load_result))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -6
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	var face = HeroFigure.new().setup(str(info.gender), 1.3, picked, false)
	face.custom_minimum_size = Vector2(32, 42)
	_center(row, face)
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 1)
	row.add_child(text)
	var kind_label := Loc.t("ui.recovery.kind." + ("migrate" if kind == "migrate" else "day"))
	var title_line := Notebook._title(farm, "%s · %s" % [kind_label, Loc.t("ui.saves.year_date", {"year": info.year, "date": info.date})], 10)
	title_line.clip_text = true
	text.add_child(title_line)
	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", 6)
	facts.add_child(_icon_line(farm, "icon_coin", "%s G" % str(info.money), 8, 10, false))
	facts.add_child(_icon_line(farm, "ur_ic_time", str(info.short_when), 8, 10, false))
	text.add_child(facts)
	_quiet(b)
	UiMotion.lively(b, false)
	return b


static func _recovery_detail(farm, right: VBoxContainer, save_path: String, backups: Array) -> void:
	_gap(right, 10)
	var picked_entry := {}
	for b in backups:
		if str(b.get("path", "")) == recovery_pick:
			picked_entry = b
			break
	if picked_entry.is_empty():
		_fill(right)
		var none := Notebook._ink(farm, Loc.t("ui.recovery.no_backups"), 11, FADED)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		right.add_child(none)
		_fill(right)
	else:
		var b_path := str(picked_entry.get("path", ""))
		var info: Dictionary = farm._save_info(b_path)
		var figure = HeroFigure.new().setup(str(info.gender), 2.1, true, true)
		figure.name = "recovery_figure"
		_center(right, figure)
		_gap(right, 8)
		var facts := VBoxContainer.new()
		facts.add_theme_constant_override("separation", 5)
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 16)
		pad.add_theme_constant_override("margin_right", 14)
		pad.add_child(facts)
		right.add_child(pad)
		var who := str(info.name) if str(info.name) != "" else Loc.t("ui.saves.unnamed")
		var nm := Notebook._title(farm, who + "  ·  " + HeartEvents.farm_display(str(info.farm)), 12)
		nm.clip_text = true
		facts.add_child(nm)
		var kind := str(picked_entry.get("kind", "day"))
		facts.add_child(Notebook._ink(farm, Loc.t("ui.recovery.kind." + ("migrate" if kind == "migrate" else "day")), 10, FADED))
		facts.add_child(_icon_line(farm, "ur_ic_" + str(info.season), Loc.t("ui.saves.year_date", {"year": info.year, "date": info.date}), 10, 14))
		facts.add_child(_icon_line(farm, "icon_coin", "%s G" % str(info.money), 10, 14))
		facts.add_child(_icon_line(farm, "ur_ic_time", Loc.t("ui.saves.saved_at", {"time": info.when}), 10, 14))
		var warn := Notebook._ink(farm, Loc.t("ui.recovery.warning"), 9, Color("9a4228"))
		facts.add_child(warn)
		_fill(right)
		UiMotion.stagger(facts)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	bottom.add_child(_round(farm, "book_back", "back", Loc.t("ui.notebook.back"), farm.show_load_menu))
	_fill(bottom)
	var restore := _wood(farm, "recovery_restore", "play", Loc.t("ui.recovery.restore"), farm.request_save_recovery.bind(save_path, recovery_pick), 116)
	restore.disabled = picked_entry.is_empty()
	bottom.add_child(restore)
	right.add_child(bottom)


# ───────────── 选人物 ─────────────
## 两页各站一个主角（左男右女），脚下草地；选中的那个原地走、草地亮一圈暖光。左下返回，右下往后翻到创建人物。
static func hero(farm) -> void:
	var pages: Array = _book(farm, "hero", hero_back if hero_back.is_valid() else farm.show_start_menu)
	var genders := ["male", "female"]
	for i in 2:
		var page: VBoxContainer = pages[i]
		var g: String = genders[i]
		var b := Button.new()
		b.name = "gender_" + g
		b.flat = true
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE  # 手柄第一次导航时 FocusNav 才设成可聚焦
		b.tooltip_text = Loc.t("ui.create.gender." + g)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.set_pressed_no_signal(farm.create_gender == g)
		var clear := StyleBoxEmpty.new()
		for key in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: b.add_theme_stylebox_override(key, clear)
		b.pressed.connect(_pick_hero.bind(farm, g))
		page.add_child(b)
		var figure = HeroFigure.new().setup(g, 3.6, farm.create_gender == g, true)
		figure.name = "hero_figure_" + g
		figure.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		figure.set_glow(farm.create_gender == g)
		figure.glow = figure.glow_target
		figure.modulate = Color.WHITE if farm.create_gender == g else Color(0.92, 0.9, 0.86)
		b.add_child(figure)
		b.resized.connect(func(): figure.position = (b.size - figure.custom_minimum_size) / 2.0 + Vector2(0, -6); figure.size = figure.custom_minimum_size)
		if not Prop.has_hero(g): b.disabled = true
		var bottom := HBoxContainer.new()
		if i == 0: bottom.add_child(_round(farm, "book_back", "back", Loc.t("ui.notebook.back"), hero_back if hero_back.is_valid() else farm.show_start_menu))
		else:
			_fill(bottom)
			var next := _round(farm, "hero_next", "play", Loc.t("ui.hero.next"), farm.show_create_character)
			bottom.add_child(next)
		page.add_child(bottom)


static func _pick_hero(farm, g: String) -> void:
	if farm.create_gender == g and farm.modal_kind == "hero":
		farm.show_create_character()  # 再点一下选中的那个＝往下翻
		return
	farm._pick_gender(g)


## 换选中的主角：不重画整页，只换走动、暖光和按下状态。
static func refresh_hero(farm) -> void:
	if farm.modal_kind != "hero" or not is_instance_valid(farm.modal): return
	for g in ["male", "female"]:
		var on: bool = farm.create_gender == g
		var b = farm.modal.find_child("gender_" + g, true, false)
		if b != null: b.set_pressed_no_signal(on)
		var f = farm.modal.find_child("hero_figure_" + g, true, false)
		if f != null:
			f.walking = on
			f.set_glow(on)
			f.modulate = Color.WHITE if on else Color(0.92, 0.9, 0.86)


# ───────────── 创建人物 ─────────────
## 左页：选好的主角站在草地上，旁边一块木牌写农场名（边打边变）。2026-11-22 用户定删换装，换装选择去掉。
## 右页：名字、农场名两行（图标加一道下划线的输入框）；“跳过开场动画”勾选框（记住上次的选择，设置里也能改）；左下返回，右下大木牌“开始”。
static func create(farm) -> void:
	var pages: Array = _book(farm, "create", farm.show_choose_hero)
	var left: VBoxContainer = pages[0]
	var right: VBoxContainer = pages[1]
	_fill(left)
	var scene := HBoxContainer.new()
	scene.alignment = BoxContainer.ALIGNMENT_CENTER
	scene.add_theme_constant_override("separation", -10)
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(scene)
	farm.create_preview = HeroFigure.new().setup(farm.create_gender, 4.0, true, true)  # 2026-11-22 删换装后左页宽裕：zoom 4 在 720p、1080p、1440p、4K 正好 2、3、4、6 倍
	farm.create_preview.name = "create_figure"
	scene.add_child(farm.create_preview)
	# 写农场名的木牌（2026-11-12 出图 ur_farm_sign，343×360，板面在上部约 13%～45%）；没有图退回动作图标
	var board_tex := UiSkin.tex("ur_farm_sign")
	var has_board := board_tex != null
	var sign_size := Vector2(84, 88) if has_board else Vector2(64, 74)
	var sign_box := Control.new()
	sign_box.custom_minimum_size = sign_size
	sign_box.size_flags_vertical = Control.SIZE_SHRINK_END
	sign_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sign := Notebook._pic(board_tex if has_board else UiSkin.tex("ur_act_sign"), sign_size)
	sign.size = sign_size
	sign_box.add_child(sign)
	var sign_text := Notebook._ink(farm, "", 9 if has_board else 8)
	sign_text.name = "create_sign_text"
	sign_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sign_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	sign_text.clip_text = true
	sign_text.add_theme_font_override("font", Notebook.title_font())
	sign_text.add_theme_color_override("font_color", Color("4a2f1a"))
	sign_text.position = Vector2(8, 12) if has_board else Vector2(8, 14)
	sign_text.size = Vector2(68, 26) if has_board else Vector2(48, 20)
	sign_box.add_child(sign_text)
	scene.add_child(sign_box)
	_fill(left)
	# 右页
	_gap(right, 26)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 14)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_child(form)
	right.add_child(pad)
	farm.create_name_edit = _underline_edit(farm, 8, Loc.t("ui.create.name_hint"))
	farm.create_name_edit.name = "create_name"
	form.add_child(_form_line(farm.create_name_edit, Glyph.make("person", 18), Loc.t("ui.create.name_label", {"max": 8})))
	farm.create_farm_edit = _underline_edit(farm, 10, Loc.t("ui.create.farm_default"))
	farm.create_farm_edit.name = "create_farm"
	var sign_icon := Notebook._pic(board_tex if has_board else UiSkin.tex("ur_act_sign"), Vector2(18, 18))
	form.add_child(_form_line(farm.create_farm_edit, sign_icon, Loc.t("ui.create.farm_label", {"farm": Loc.t("ui.create.farm_default")})))
	var update_sign := func(_t: String):
		var t: String = farm.create_farm_edit.text.strip_edges()
		sign_text.text = t if t != "" else Loc.t("ui.create.farm_default")
	farm.create_farm_edit.text_changed.connect(update_sign)
	update_sign.call("")
	form.add_child(Notebook._rule())
	var skip := Button.new()
	skip.name = "create_skip_opening"
	skip.toggle_mode = true
	skip.flat = true
	skip.focus_mode = Control.FOCUS_NONE
	skip.custom_minimum_size = Vector2(20, 20)
	skip.button_pressed = bool(farm.settings.get_value("skip_opening"))
	skip.tooltip_text = Loc.t("ui.create.skip_opening")
	var box := Glyph.make("box_on" if skip.button_pressed else "box", 18)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skip.add_child(box)
	skip.toggled.connect(func(on):
		farm.set_option("skip_opening", on)
		box.kind = "box_on" if on else "box"
		box.queue_redraw())
	UiMotion.lively(skip, false)
	var skip_row := HBoxContainer.new()
	skip_row.add_theme_constant_override("separation", 6)
	skip_row.add_child(skip)
	skip_row.add_child(Glyph.make("film", 18))
	var skip_words := Notebook._ink(farm, Loc.t("ui.create.skip_opening"), 10, FADED)
	skip_words.autowrap_mode = TextServer.AUTOWRAP_OFF
	skip_words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skip_row.add_child(skip_words)
	_center(form, skip_row)
	farm.create_hint = Notebook._ink(farm, "", 10, Color("b0412e"))
	farm.create_hint.name = "create_hint"
	farm.create_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	form.add_child(farm.create_hint)
	# 什么时候存档（2026-11-15 界面检查 UI-42：退出页才写，开局前就该知道）
	var autosave := Notebook._ink(farm, Loc.t("ui.create.autosave"), 9, FADED)
	autosave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	form.add_child(autosave)
	_fill(right)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	bottom.add_child(_round(farm, "book_back", "back", Loc.t("ui.notebook.back"), farm.show_choose_hero))
	var start := _wood(farm, "create_start", "sprout", Loc.t("ui.create.start"), farm._confirm_create, 0)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(start)
	right.add_child(bottom)
	farm.create_name_edit.grab_focus()


## 输入框：只一道下划线，聚焦时下划线变橙、加粗。
static func _underline_edit(farm, max_len: int, hint: String) -> LineEdit:
	var input := LineEdit.new()
	input.max_length = max_len
	input.placeholder_text = hint
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.add_theme_font_override("font", Notebook.title_font())
	input.add_theme_font_size_override("font_size", farm.settings.ui_size(13))
	input.add_theme_color_override("font_color", INK)
	input.add_theme_color_override("font_placeholder_color", Color(0.54, 0.48, 0.36, 0.55))
	input.add_theme_color_override("caret_color", INK)
	for key in ["normal", "focus", "read_only"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0, 0, 0, 0)
		s.border_color = Color("d08a2e") if key == "focus" else Color(0.54, 0.48, 0.36, 0.7)
		s.border_width_bottom = 2 if key == "focus" else 1
		s.content_margin_left = 4
		s.content_margin_bottom = 2
		input.add_theme_stylebox_override(key, s)
	return input


static func _form_line(input: LineEdit, icon: Control, tip: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	icon.tooltip_text = tip
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	input.tooltip_text = tip
	row.add_child(input)
	return row
