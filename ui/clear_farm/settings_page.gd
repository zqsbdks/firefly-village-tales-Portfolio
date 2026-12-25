extends RefCounted
## 手账的“设置”页（2026-11-09 补全）：左页是六栏（画面、声音、键盘、手柄、无障碍、其他）和当前主要按键，右页是这一栏的选项。
## 照手账的纸面风格，用现有界面美术（纸色按钮），不另画图。每项一改就生效并存进 settings.cfg（farm 上的 set_option 等入口）。
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const Guide = preload("res://ui/clear_farm/guide.gd")
const Loc = preload("res://runtime/localization.gd")
const InsectLook = preload("res://ui/components/insect_look.gd")  # 可爱版暂停时不显示画风开关（2026-11-22）
const InputBindings = preload("res://ui/clear_farm/input_bindings.gd")
const GameSettings = preload("res://ui/clear_farm/game_settings.gd")

const SECTIONS := [["display", "ui.settings.section.display"], ["sound", "ui.settings.section.sound"], ["keys", "ui.settings.section.keys"], ["pad", "ui.settings.section.pad"], ["access", "ui.settings.section.access"], ["other", "ui.settings.section.other"], ["help", "ui.settings.section.help"]]
const VOLUMES := [["Master", "ui.settings.vol.master"], ["Music", "ui.settings.vol.music"], ["Ambient", "ui.settings.vol.ambient"], ["SFX", "ui.settings.vol.sfx"], ["UI", "ui.settings.vol.ui"]]
const ALERT := Color("b0452c")


static func render(farm) -> void:
	var left: VBoxContainer = farm.book_left
	var right: VBoxContainer = farm.modal_body
	var pick: String = farm.book_pick
	if not pick in SECTIONS.map(func(s): return s[0]): pick = "display"
	if not pick in ["keys", "pad"] and not farm.rebinding.is_empty():
		farm.rebinding = {}
		farm.bind_conflict = {}
	for s in SECTIONS:
		left.add_child(Notebook._btn(farm, Loc.t(s[1]), farm._book_pick.bind("settings", s[0]), s[0] == pick))
	left.add_child(Notebook._ink(farm, Loc.t("ui.settings.current_keys"), 12))
	for line in help_lines(farm): left.add_child(Notebook._ink(farm, line, 9, Notebook.FADED))
	right.add_child(Notebook._ink(farm, Loc.t(SECTIONS[SECTIONS.map(func(s): return s[0]).find(pick)][1]), 13))
	match pick:
		"display": _display(farm, right)
		"sound": _sound(farm, right)
		"keys": _bindings(farm, right, "keys")
		"pad": _bindings(farm, right, "pad")
		"access": _access(farm, right)
		"other": _other(farm, right)
		"help": _help(farm, right)


## 按键说明从实际键位生成（旧的写死文字有旧键位，2026-11-09 换掉）。
static func help_lines(farm) -> Array:
	var b = farm.binds
	return [
		b.fill(Loc.t("ui.settings.help_move")),
		b.fill(Loc.t("ui.settings.help_tool")),
		b.fill(Loc.t("ui.settings.help_menus")),
		b.fill(Loc.t("ui.settings.help_tools")),
		b.fill(Loc.t("ui.settings.help_hotbar", {"slots": _slot_range(b)})),
		b.fill(Loc.t("ui.settings.help_misc"))]


static func _slot_range(b) -> String:
	return Loc.t("ui.settings.slot_range", {"first": b.key_label("slot_1"), "last": b.key_label("slot_12")})


# ---------------------------------------------------------------- 小部件
## 一行：名字在左，右边“< 值 >”；dec / inc 无效时那一边的按钮变灰。
static func _stepper(farm, parent: Control, label: String, value: String, dec: Callable, inc: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var name_label := Notebook._ink(farm, label, 10)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # 字号大、日文时折行，不切掉（2026-11-15 界面检查 UI-21）
	row.add_child(name_label)
	var minus := _small(farm, "<", dec, 20)
	minus.disabled = not dec.is_valid()
	row.add_child(minus)
	var v := Notebook._ink(farm, value, 10)
	v.custom_minimum_size = Vector2(72, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(v)
	var plus := _small(farm, ">", inc, 20)
	plus.disabled = not inc.is_valid()
	row.add_child(plus)
	parent.add_child(row)
	return row


## 一行滑块：名字在左，中间滑块，右边写百分比（2026-11-16 缩放）。拖、点、键盘手柄左右键都能调；松手（或每次改值）才存。
static func _slider(farm, parent: Control, label: String, value: float, lo: float, hi: float, step: float, apply: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var name_label := Notebook._ink(farm, label, 10)
	name_label.custom_minimum_size = Vector2(60, 0)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE  # 手柄、键盘第一次导航时 FocusNav 才设成可聚焦
	slider.scrollable = false  # 滚轮只滚页面，不顺带改值（设置页右页在滚动框里）
	row.add_child(slider)
	var shown := Notebook._ink(farm, "%d%%" % roundi(value * 100.0), 10)
	shown.custom_minimum_size = Vector2(40, 0)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(shown)
	slider.value_changed.connect(func(v):
		shown.text = "%d%%" % roundi(v * 100.0)
		apply.call(v))
	parent.add_child(row)
	return slider


## 一行开关：名字在左，右边一个按钮写当前状态，点一下换。
static func _switch(farm, parent: Control, label: String, value: String, toggle: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var name_label := Notebook._ink(farm, label, 10)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # 字号大、日文时折行，不切掉（2026-11-15 界面检查 UI-21）
	row.add_child(name_label)
	var b := _small(farm, value, toggle, 116)
	# 2026-11-12 界面重设计：开 / 关的开关带一枚小拨片图标（文字留着：不只靠颜色认）
	if value == _onoff(true) or value == _onoff(false):
		var knob: Texture2D = Notebook.UiSkin.tex("ur_switch_on" if value == _onoff(true) else "ur_switch_off")
		if knob != null:
			b.icon = knob
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 24)
	row.add_child(b)
	parent.add_child(row)
	return b


static func _small(farm, text: String, callback: Callable, width: float, picked := false) -> Button:
	var b: Button = Notebook._btn(farm, text, callback if callback.is_valid() else func(): pass, picked)
	b.custom_minimum_size = Vector2(width, 20)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 字放不下按钮宽就缩字号（最小 6），不切掉（2026-11-15 界面检查 UI-21、UI-22：“PageDown”、日文手柄键名被截断）
	var size: int = farm.settings.ui_size(9)
	var font: Font = b.get_theme_font("font")
	var room := width - 8.0 - (28.0 if b.icon != null else 0.0)
	while size > 6 and font != null and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room: size -= 1
	b.add_theme_font_size_override("font_size", size)
	return b


static func _note(farm, parent: Control, text: String, color: Color = Notebook.FADED) -> void:
	parent.add_child(Notebook._ink(farm, text, 9, color))


static func _choice(farm, key: String, choices: Array, direction: int) -> Callable:
	var now = farm.settings.get_value(key)
	var next = GameSettings.step_in(choices, now, direction)
	if next == now or (next is float and absf(float(next) - float(now)) < 0.01): return Callable()
	return farm.step_option.bind(key, choices, direction)


static func _onoff(v: bool) -> String: return Loc.t("ui.settings.on" if v else "ui.settings.off")


# ---------------------------------------------------------------- 各栏
static func _display(farm, right: VBoxContainer) -> void:
	var s = farm.settings
	_switch(farm, right, Loc.t("ui.settings.display_mode"), Loc.t("ui.settings.fullscreen" if farm.fullscreen else "ui.settings.windowed"), farm._toggle_fullscreen)
	var size_row := _stepper(farm, right, Loc.t("ui.settings.window_size"), GameSettings.size_name(s.get_value("window_size")),
		_choice(farm, "window_size", GameSettings.available_window_sizes(), -1) if not farm.fullscreen else Callable(),
		_choice(farm, "window_size", GameSettings.available_window_sizes(), 1) if not farm.fullscreen else Callable())
	if farm.fullscreen: size_row.modulate = Color(1, 1, 1, 0.6)
	_stepper(farm, right, Loc.t("ui.settings.ui_scale"), "%d%%" % roundi(float(s.get_value("ui_scale")) * 100.0),
		_choice(farm, "ui_scale", GameSettings.UI_SCALES, -1), _choice(farm, "ui_scale", GameSettings.UI_SCALES, 1))
	# 地图缩放（2026-11-16 用户：照星露谷能缩放）：滑块每档 5%，75%～200%，和 Ctrl+滚轮联动；界面不跟着缩放
	_slider(farm, right, Loc.t("ui.settings.view_scale"), float(s.get_value("view_scale")), GameSettings.VIEW_SCALE_MIN, GameSettings.VIEW_SCALE_MAX, 0.05,
		func(v): farm.set_option_quiet("view_scale", v)).name = "view_scale_slider"
	_switch(farm, right, Loc.t("ui.settings.pixel_snap"), _onoff(s.get_value("pixel_snap")), farm.toggle_option.bind("pixel_snap"))
	_note(farm, right, Loc.t("ui.settings.pixel_snap_note"))
	_switch(farm, right, Loc.t("ui.settings.vsync"), _onoff(s.get_value("vsync")), farm.toggle_option.bind("vsync"))
	_stepper(farm, right, Loc.t("ui.settings.fps_cap"), GameSettings.fps_name(int(s.get_value("fps_cap"))),
		_choice(farm, "fps_cap", GameSettings.FPS_CAPS, -1), _choice(farm, "fps_cap", GameSettings.FPS_CAPS, 1))
	right.add_child(Notebook._btn(farm, Loc.t("ui.settings.reset_display"), farm.reset_display_access.bind("display")))


static func _sound(farm, right: VBoxContainer) -> void:
	var audio = farm.get_node_or_null("/root/Audio")
	if audio == null:
		_note(farm, right, Loc.t("ui.settings.sound_missing"))
		return
	for row in VOLUMES:
		var v := float(audio.volumes.get(row[0], 0.8))
		_stepper(farm, right, Loc.t(row[1]), "%d%%" % roundi(v * 100.0),
			farm.step_volume.bind(row[0], -1) if v > 0.001 else Callable(), farm.step_volume.bind(row[0], 1) if v < 0.999 else Callable())
	_note(farm, right, Loc.t("ui.settings.sound_note"))
	right.add_child(Notebook._btn(farm, Loc.t("ui.settings.reset_sound"), farm.reset_sound))


static func _bindings(farm, right: VBoxContainer, device: String) -> void:
	var b = farm.binds
	var r: Dictionary = farm.rebinding
	var c: Dictionary = farm.bind_conflict
	if not c.is_empty():
		var name: String = InputBindings.key_name(int(c.code)) if device == "keys" else InputBindings.pad_name(str(c.code), b.pad_family)
		_note(farm, right, Loc.t("ui.settings.bind_conflict", {"key": name, "action": InputBindings.action_name(str(c.other))}), ALERT)
		var choose := HBoxContainer.new()
		choose.add_theme_constant_override("separation", 4)
		choose.add_child(_small(farm, Loc.t("ui.settings.swap"), farm.resolve_conflict.bind(true), 70, true))
		choose.add_child(_small(farm, Loc.t("ui.settings.cancel"), farm.resolve_conflict.bind(false), 70))
		right.add_child(choose)
	elif not r.is_empty() and str(r.device) == device:
		_note(farm, right, Loc.t("ui.settings.rebind_keys" if device == "keys" else "ui.settings.rebind_pad", {"action": InputBindings.action_name(str(r.action))}), ALERT)
		right.add_child(_small(farm, Loc.t("ui.settings.cancel"), farm.cancel_rebind, 70))
	elif farm.settings_note != "":
		_note(farm, right, farm.settings_note)
	else:
		_note(farm, right, Loc.t("ui.settings.rebind_hint"))
	for clash in b.conflicts():
		if str(clash[2]) != device: continue
		var cname: String = InputBindings.key_name(int(clash[3])) if device == "keys" else InputBindings.pad_name(str(clash[3]), b.pad_family)
		_note(farm, right, Loc.t("ui.settings.bind_clash", {"a": InputBindings.action_name(clash[0]), "b": InputBindings.action_name(clash[1]), "key": cname}), ALERT)
	var group := ""
	for a in InputBindings.ACTIONS:
		if a[2] != group:
			group = a[2]
			right.add_child(Notebook._ink(farm, InputBindings.group_name(group), 10, Notebook.FADED))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		var label := Notebook._ink(farm, InputBindings.action_name(a[0]), 9)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		for slot in InputBindings.SLOTS:
			var waiting: bool = not r.is_empty() and str(r.device) == device and str(r.action) == a[0] and int(r.slot) == slot
			var cell := _small(farm, Loc.t("ui.settings.press_new_key") if waiting else b.slot_name(device, a[0], slot), farm.begin_rebind.bind(device, a[0], slot), 64, waiting)
			cell.name = "bind_%s_%s_%d" % [device, a[0], slot]
			row.add_child(cell)
		right.add_child(row)
	if device == "keys":
		_note(farm, right, Loc.t("ui.settings.mouse_fixed"))
		right.add_child(Notebook._btn(farm, Loc.t("ui.settings.reset_keys"), farm.reset_bindings.bind("keys")))
	else:
		_stepper(farm, right, Loc.t("ui.settings.deadzone"), "%d%%" % roundi(b.deadzone * 100.0),
			farm.step_deadzone.bind(-1) if b.deadzone > 0.25 else Callable(), farm.step_deadzone.bind(1) if b.deadzone < 0.75 else Callable())
		_note(farm, right, Loc.t("ui.settings.deadzone_note"))
		right.add_child(Notebook._btn(farm, Loc.t("ui.settings.reset_pad"), farm.reset_bindings.bind("pad")))


static func _access(farm, right: VBoxContainer) -> void:
	var s = farm.settings
	_stepper(farm, right, Loc.t("ui.settings.ui_font"), GameSettings.font_name(float(s.get_value("ui_font"))),
		_choice(farm, "ui_font", GameSettings.FONT_SCALES, -1), _choice(farm, "ui_font", GameSettings.FONT_SCALES, 1))
	_stepper(farm, right, Loc.t("ui.settings.dialog_font"), GameSettings.font_name(float(s.get_value("dialog_font"))),
		_choice(farm, "dialog_font", GameSettings.FONT_SCALES, -1), _choice(farm, "dialog_font", GameSettings.FONT_SCALES, 1))
	_switch(farm, right, Loc.t("ui.settings.screen_shake"), _onoff(s.get_value("screen_shake")), farm.toggle_option.bind("screen_shake"))
	_switch(farm, right, Loc.t("ui.settings.reduce_flash"), _onoff(s.get_value("reduce_flash")), farm.toggle_option.bind("reduce_flash"))
	_switch(farm, right, Loc.t("ui.settings.pad_rumble"), _onoff(s.get_value("pad_rumble")), farm.toggle_option.bind("pad_rumble")).name = "pad_rumble_toggle"  # 2026-11-14：钓鱼时手柄跟着鱼线震
	_switch(farm, right, Loc.t("ui.settings.reduce_motion"), _onoff(s.get_value("reduce_motion")), farm.toggle_option.bind("reduce_motion")).name = "reduce_motion_toggle"
	_note(farm, right, Loc.t("ui.settings.reduce_motion_note"))
	_switch(farm, right, Loc.t("ui.create.skip_opening"), _onoff(s.get_value("skip_opening")), farm.toggle_option.bind("skip_opening")).name = "skip_opening_toggle"  # 2026-11-12：创建人物页那个勾选框，这里也能改
	# 虫子画风（用户 2026-11-12）：写实 / 可爱，随时能改，改了立刻生效
	var cute: bool = str(s.get_value("insect_look")) == "cute"
	if InsectLook.enabled: _switch(farm, right, Loc.t("ui.insect_look.setting"), Loc.t("ui.insect_look.cute" if cute else "ui.insect_look.real"), farm.set_insect_look.bind("real" if cute else "cute")).name = "insect_look_toggle"
	if InsectLook.enabled: _note(farm, right, Loc.t("ui.insect_look.setting_note"))  # 可爱版暂停时不显示（2026-11-22）
	_switch(farm, right, Loc.t("ui.settings.minigame_slow"), _onoff(s.get_value("minigame_slow")), farm.toggle_option.bind("minigame_slow"))
	_note(farm, right, farm.binds.fill(Loc.t("ui.settings.minigame_slow_note")))
	_switch(farm, right, Loc.t("ui.settings.walk_key"), Loc.t("ui.settings.walk_toggle" if s.get_value("walk_toggle") else "ui.settings.walk_hold"), farm.toggle_option.bind("walk_toggle"))
	var mode: String = s.get_value("color_mode")
	_stepper(farm, right, Loc.t("ui.settings.color_mode"), GameSettings.color_mode_name(mode),
		_choice(farm, "color_mode", GameSettings.COLOR_ORDER, -1), _choice(farm, "color_mode", GameSettings.COLOR_ORDER, 1))
	var sample := HBoxContainer.new()
	sample.add_theme_constant_override("separation", 8)
	for part in [[Loc.t("ui.settings.color_good"), s.good_color()], [Loc.t("ui.settings.color_bad", {"mark": "✕" if s.marks_bad() else "■"}), s.bad_color()]]:
		var swatch := Notebook._ink(farm, part[0], 10, part[1].darkened(0.15))
		swatch.autowrap_mode = TextServer.AUTOWRAP_OFF
		sample.add_child(swatch)
	right.add_child(sample)
	_note(farm, right, Loc.t("ui.settings.color_note"))
	right.add_child(Notebook._btn(farm, Loc.t("ui.settings.reset_access"), farm.reset_display_access.bind("access")))


static func _other(farm, right: VBoxContainer) -> void:
	_stepper(farm, right, Loc.t("ui.settings.text_speed"), farm.text_speed_name(), farm.step_text_speed.bind(-1) if farm.text_speed_name() != "慢" else Callable(),
		farm.step_text_speed.bind(1) if farm.text_speed_name() != "一下全出" else Callable())
	_switch(farm, right, Loc.t("ui.settings.gore"), Loc.t("ui.settings.show" if farm.show_gore else "ui.settings.hide"), farm._toggle_gore)
	_note(farm, right, Loc.t("ui.settings.time_note"))
	_note(farm, right, Loc.t("ui.settings.save_note"))
	right.add_child(Notebook._btn(farm, Loc.t("ui.settings.reset_other"), farm.reset_other))


## 提示与帮助（2026-11-10 首周引导）：新手提示开关（关掉就全部跳过）、翻到手账“奶奶的手记”回看（2026-11-16）、重新显示。
static func _help(farm, right: VBoxContainer) -> void:
	var g = farm.guide
	var toggle := _switch(farm, right, Loc.t("guide.ui.toggle"), Loc.t("guide.ui.on") if g.enabled else Loc.t("guide.ui.off"), farm.toggle_guide)
	toggle.name = "guide_toggle"
	# 顶上的按键说明条（2026-11-11）：默认开局、读档后显示一会儿就收起，可改成常驻
	var keys := _switch(farm, right, Loc.t("ui.settings.key_help"), Loc.t("ui.settings.key_help_always" if farm.settings.get_value("key_help") else "ui.settings.key_help_start"), farm.toggle_option.bind("key_help"))
	keys.name = "key_help_toggle"
	# 显示操作提示（用户 2026-11-12：星露谷也不提示按什么键，默认关；需要的人打开，能互动的东西头顶出“鼠标哪个键 + 做什么”的小气泡）
	var cues := _switch(farm, right, Loc.t("ui.settings.show_cues"), _onoff(bool(farm.settings.get_value("show_cues"))), farm.toggle_option.bind("show_cues"))
	cues.name = "show_cues_toggle"
	_note(farm, right, Loc.t("ui.settings.show_cues_note"))
	_note(farm, right, Loc.t("guide.ui.skip_note"))
	if farm.guide_note != "": _note(farm, right, farm.guide_note)
	# 看过的页回看搬到手账“奶奶的手记”（2026-11-16 用户定），这里留一个入口翻过去
	var open: Button = Notebook._btn(farm, Loc.t("guide.ui.open_handbook"), farm.show_menu.bind("handbook"))
	open.name = "guide_open_handbook"
	if farm.started: right.add_child(open)  # 标题画面的手记只有设置页
	else: open.free()
	var again: Button = Notebook._btn(farm, Loc.t("guide.ui.reset"), farm.reset_guide)
	again.name = "guide_reset"
	right.add_child(again)
