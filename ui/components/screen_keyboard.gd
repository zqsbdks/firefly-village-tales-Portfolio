extends PanelContainer
## 屏幕键盘（2026-11-10，路线图 M3-01）：手柄起名字（建人物的名字、农场名，宠物改名）用。
## 在输入框上按“查看互动”键（默认手柄 A）打开；十字键挪、A 打字、X 退格、B 关上。
## 两页：常用字（名字里常见的字）、字母数字；中文名字只能用常用字拼，键盘、鼠标照旧直接打字（开发定·暂定）。
const FocusNav = preload("res://ui/components/focus_nav.gd")
const Loc = preload("res://runtime/localization.gd")
const COMMON := "小阿大明春夏秋冬花月星光林森山川雨雪风云晴安乐宁欣悦子一心青白朝海远文舒晨曦暖美佳丽芳华天阳梅竹兰菊樱桃杏叶草田溪湖村家禾苗"
const LATIN := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const COLUMNS := 10

var farm
var target: LineEdit
var page := 0
var grid: GridContainer


func setup(owner_farm, edit: LineEdit) -> void:
	farm = owner_farm
	target = edit
	name = "ScreenKeyboard"
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f3ead2")
	style.border_color = Color("9c8460")
	style.set_border_width_all(2)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	position = Vector2(170, 150)
	_build()


func _build() -> void:
	for child in get_children(): child.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	add_child(box)
	var title: Label = farm._label("%s · %s" % [Loc.t("ui.keyboard.page_common" if page == 0 else "ui.keyboard.page_alnum"), _hint()], 9)
	title.add_theme_color_override("font_color", Color("3b3326"))
	box.add_child(title)
	grid = GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	box.add_child(grid)
	for ch in (COMMON if page == 0 else LATIN):
		var key: Button = farm._button(ch, type_char.bind(ch), 24)
		key.name = "kb_" + str(ch.unicode_at(0))
		key.custom_minimum_size = Vector2(24, 20)
		grid.add_child(key)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	box.add_child(row)
	for spec in [["kb_page", Loc.t("ui.keyboard.page_alnum" if page == 0 else "ui.keyboard.page_common"), switch_page], ["kb_back", Loc.t("ui.keyboard.backspace"), backspace], ["kb_clear", Loc.t("ui.keyboard.clear"), clear], ["kb_done", Loc.t("ui.keyboard.done"), done]]:
		var b: Button = farm._button(spec[1], spec[2], 60)
		b.name = spec[0]
		row.add_child(b)
	reset_size()
	position = Vector2((640.0 - size.x) * 0.5, clampf(360.0 - size.y - 8.0, 8.0, 150.0))


## 键位提示随设备：手柄写手柄键，键鼠写“也能直接打字”。
func _hint() -> String:
	if farm == null or not "binds" in farm: return ""
	if farm.binds.last_device == "pad":
		return Loc.t("ui.keyboard.hint_pad", {"type": farm.binds.pad_label("interact"), "back": farm.binds.pad_label("use_tool"), "close": farm.binds.pad_label("menu")})
	return Loc.t("ui.keyboard.hint_kb")


func type_char(ch: String) -> void:
	if not is_instance_valid(target): return
	if target.max_length > 0 and target.text.length() >= target.max_length: return
	target.text += ch
	target.caret_column = target.text.length()
	target.text_changed.emit(target.text)


func backspace() -> void:
	if not is_instance_valid(target) or target.text.is_empty(): return
	target.text = target.text.left(target.text.length() - 1)
	target.caret_column = target.text.length()
	target.text_changed.emit(target.text)


func clear() -> void:
	if not is_instance_valid(target): return
	target.text = ""
	target.text_changed.emit(target.text)


func switch_page() -> void:
	page = 1 - page
	_build()
	await get_tree().process_frame
	if is_instance_valid(self) and farm.binds.last_device == "pad": FocusNav.focus_index(self, 0)


func done() -> void:
	if farm != null: farm.close_screen_keyboard()
