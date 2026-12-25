extends RefCounted
## 钓竿卡片（用户 2026-11-12 定，docs/gameplay/钓鱼手感与画面重做.md 第五节）：背包里点钓竿，选“装饵、钓具、竿饰”打开。
## 上面一排格子（这根竿有几格就几个：竹竿没有；和竿饵；玻璃钢竿饵和浮漂钓具；碳素竿再加竿饰），空格子印着淡淡的提示，
## 点空格子列出背包里能装的东西，点一件装上；点装着东西的格子取下放回背包。东西装上就跟着竿走，钓鱼用手里拿的那根竿。
## 只管画和点；装上、取下是会话的 rod_equip、rod_unequip（farm.gd 的 _rod_equip、_rod_unequip）。
## 外观用旅行手账共用零件（ur_slot、ur_item_card），和背包页同一套，借 notebook.gd 的小函数。
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const Loc = preload("res://runtime/localization.gd")
const SLOT_NAMES := {"bait": "ui.rod.slot.bait", "tackle": "ui.rod.slot.tackle", "charm": "ui.rod.slot.charm"}
const SLOT_LISTS := {"bait": "baits", "tackle": "tackles", "charm": "charms"}
const SLOT_SOURCES := {"bait": "ui.rod.source.bait", "tackle": "ui.rod.source.tackle", "charm": "ui.rod.source.charm"}


## pick：正在挑东西的空格子（bait、tackle、charm），"" 是还没点格子。
static func open(farm, rod: String, pick: String = "") -> void:
	var gear: Dictionary = farm.state.get("fishing_gear", {})
	var row: Dictionary = gear.get("rods", {}).get(rod, {})
	if row.is_empty():
		farm.tell(Loc.t("ui.rod.not_owned"))
		return
	# 不放竿的大图：上面留给格子和挑东西的列表，不用往下滚。
	farm._new_modal(str(row.name), Loc.t("ui.rod.modal_desc"), "rod_card", farm._close_modal)
	var body: VBoxContainer = farm.modal_body
	var slots: Array = row.get("slots", [])
	if slots.is_empty():
		body.add_child(Notebook._ink(farm, Loc.t("ui.rod.bamboo_note"), 10))
		return
	var line := HBoxContainer.new()
	line.name = "rod_slots"
	line.add_theme_constant_override("separation", 14)
	for slot in slots:
		line.add_child(_slot(farm, rod, row, str(slot), pick == str(slot)))
	body.add_child(line)
	if pick in slots and not row.has(pick):
		_choices(farm, rod, pick, gear)
	else:
		body.add_child(Notebook._ink(farm, Loc.t("ui.rod.pick_hint"), 9, Notebook.FADED))


## 一格：上面是格子（装着的画它的图标，空的写淡淡的提示），下面写装着什么、还剩几个、还能用几竿。
static func _slot(farm, rod: String, row: Dictionary, slot: String, picked: bool) -> Control:
	var box := VBoxContainer.new()
	box.name = "slot_" + slot
	box.add_theme_constant_override("separation", 2)
	var cell := Button.new()
	cell.name = "cell"
	cell.custom_minimum_size = Vector2(48, 48)
	cell.focus_mode = Control.FOCUS_ALL
	var tint := Color(1.0, 0.93, 0.74) if picked else Color.WHITE
	for key in ["normal", "hover", "pressed", "focus"]:
		cell.add_theme_stylebox_override(key, Notebook._skin_hi("ur_slot", Notebook._box(Color("f8f2e0"), Color("b8a27a"), 1, 1), tint.darkened(0.05) if key == "hover" else tint))
	var on: Dictionary = row.get(slot, {})
	if on.is_empty():
		# 空格子印着淡淡的提示图案（饵、浮子、铃，fm_ui_2 第三排切的）；没有图就写字。
		var hint_path := "res://assets/minigames/fishing/ui/slot_%s.png" % slot
		if ResourceLoader.exists(hint_path):
			var hint := Notebook._pic(load(hint_path), Vector2(34, 34))
			hint.position = Vector2(7, 7)
			hint.size = Vector2(34, 34)
			hint.modulate = Color(1, 1, 1, 0.55)
			hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(hint)
		else:
			cell.text = Loc.t(SLOT_NAMES[slot])
			cell.add_theme_font_override("font", farm.font)
			cell.add_theme_font_size_override("font_size", 9)
			cell.add_theme_color_override("font_color", Notebook.FADED)
		cell.pressed.connect(farm.show_rod_card.bind(rod, "" if picked else slot))
	else:
		var icon := Notebook.item_icon(farm, str(on.id))
		if icon != null:
			var pic := Notebook._pic(icon, Vector2(36, 36))
			pic.position = Vector2(6, 6)
			pic.size = Vector2(36, 36)
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(pic)
		else:
			cell.text = str(on.name).left(2)
		cell.tooltip_text = Loc.t("ui.rod.unequip_tip", {"name": str(on.name), "note": str(on.note)})
		cell.pressed.connect(farm._rod_unequip.bind(rod, slot))
	box.add_child(cell)
	var words: String = Loc.t("ui.rod.slot_empty", {"slot": Loc.t(SLOT_NAMES[slot])})
	if not on.is_empty():
		words = "%s ×%d" % [str(on.name), int(on.count)] if slot == "bait" else str(on.name)
	box.add_child(Notebook._ink(farm, words, 9))
	if not on.is_empty() and int(on.get("uses", 1)) > 1:
		box.add_child(Notebook._ink(farm, Loc.t("ui.rod.uses_left", {"left": int(on.left)}), 8, Notebook.FADED))
	return box


## 点了空格子：列出背包里能装进这一格的东西（从便宜到贵），点一件装上；饵整摞挂上去。
static func _choices(farm, rod: String, slot: String, gear: Dictionary) -> void:
	var body: VBoxContainer = farm.modal_body
	body.add_child(Notebook._title(farm, Loc.t("ui.rod.choose_title", {"slot": Loc.t(SLOT_NAMES[slot])}), 12))
	var owned: Array = gear.get(SLOT_LISTS[slot], []).filter(func(r): return int(r.quantity) > 0)
	if owned.is_empty():
		body.add_child(Notebook._ink(farm, Loc.t("ui.rod.none_available", {"slot": Loc.t(SLOT_NAMES[slot]), "source": Loc.t(SLOT_SOURCES[slot])}), 10, Notebook.FADED))
		return
	for r in owned:
		var lasts := "" if int(r.get("uses", 1)) <= 1 else Loc.t("ui.rod.item_uses", {"uses": int(r.uses)})
		body.add_child(Notebook._btn(farm, "%s ×%d · %s%s" % [str(r.name), int(r.quantity), str(r.note), lasts], farm._rod_equip.bind(rod, slot, str(r.id))))
