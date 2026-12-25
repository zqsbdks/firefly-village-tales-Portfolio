extends RefCounted
## 惊蛰宫修复木牌、挡路关卡（2026-11-16 界面图形化，清单见 reports/ui_text_audit_20261116/报告.md）。
## 木牌：顶上一排 11 个小章是 11 处修复的进度（修好的盖章、这一处套框）；要交的钱和材料是图标小格（有几个/要几个，够了打勾）；
## 其余前置（试炼之窟层数、遗物、线索、前一处）一条一行，前面一个勾或沙漏；“修复”按钮照旧。
## 关卡：要的工具画成工具图标和“现在几级 → 要几级”，要交的材料同样是小格。只换表现，命令和规则不变。

const P = preload("res://ui/clear_farm/paper_cards.gd")
const Loc = preload("res://runtime/localization.gd")


## 11 处修复的进度条：每处一个小格，修好的盖章，这一处套朱红框；悬停写名字。
static func progress(farm, current: String) -> HBoxContainer:
	var line := P.row(3)
	line.name = "ruin_progress"
	line.tooltip_text = Loc.wrap("ui.ruin.order", "破败的惊蛰宫得按次序一处接一处仔细复原。")
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for row in farm.state.get("progression", {}).get("regions", []):
		var cell := Panel.new()
		cell.custom_minimum_size = Vector2(18, 18)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var here := str(row.id) == current
		var s := P.flat_box(Color(1, 1, 1, 0.45), Color("c0782a") if here else P.WELL_EDGE, 4)
		s.set_border_width_all(2 if here else 1)
		cell.add_theme_stylebox_override("panel", s)
		var ruin: Dictionary = farm.MainStory.RUINS.get(str(row.id), {})
		cell.tooltip_text = str(ruin.get("name", row.id))
		if row.restored:
			var mark := P.ui_pic("ur_stamp_done", Vector2(14, 14))
			mark.position = Vector2(2, 2)
			mark.size = Vector2(14, 14)
			cell.add_child(mark)
		elif not row.unlocked:
			cell.modulate.a = 0.5
		line.add_child(cell)
	return line


## 要交的东西：铜钱一格（不够写红）＋每样材料一格。
static func costs(farm, money: int, items: Dictionary) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = "repair_costs"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	if money > 0:
		var enough: bool = int(farm.state.get("money", 0)) >= money
		var line := P.row(2)
		line.add_child(P.ui_pic("icon_coin", Vector2(15, 15)))
		var n := P.ink(farm, str(money), 9, P.INK if enough else P.RED, true)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(n)
		if enough: line.add_child(P.ui_pic("ur_stamp_done", Vector2(11, 11)))
		var w := P.well(line, P.WELL, P.WELL_EDGE, 2)
		w.custom_minimum_size.x = 64
		grid.add_child(w)
	for item in items:
		var have: int = farm._quantity(str(item))
		grid.add_child(P.need_chip(farm, str(item), "%d/%d" % [mini(have, 999), int(items[item])], have >= int(items[item]), farm._item_name(str(item))))
	return grid


## 一条前置：前面一个勾（办好了）或沙漏（还没办），后面是原来那句话（Label，测试和读屏照旧能读到）。
static func condition(farm, text: String, done: bool, small := false) -> HBoxContainer:
	var line := P.row(4)
	line.name = "repair_need"
	line.add_child(P.ui_pic("ur_stamp_done" if done else "ur_ic_time", Vector2(12, 12), Color.WHITE if done else Color(1, 1, 1, 0.8)))
	var l: Label = farm._label(text, 10 if small else 11)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if done: l.add_theme_color_override("font_color", P.FADED)
	line.add_child(l)
	return line


## 关卡要的工具：工具图标、现在几级 → 要几级（够了打勾）。
static func tool_need(farm, tool_id: String, level: int, need: int, names: Array) -> HBoxContainer:
	var line := P.row(6)
	line.name = "gate_tool"
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(P.pic(farm._item_icon(tool_id), Vector2(30, 30)))
	line.add_child(P.ink(farm, str(names[mini(level, names.size() - 1)]), 12, P.INK if level >= need else P.RED, true))
	line.add_child(P.ui_pic("ur_arrow_r", Vector2(12, 12)))
	line.add_child(P.ink(farm, str(names[mini(need, names.size() - 1)]), 12, P.INK, true))
	if level >= need: line.add_child(P.ui_pic("ur_stamp_done", Vector2(16, 16)))
	return line


# ---------------------------------------------------------------- 第三轮（2026-11-16 主管：木牌还是大段字）
## 示意图：建筑类（山门、拜殿、本殿……）左边是修好图压暗的剪影（修好前），箭头，右边修好图；
## 参道、庭院、石灯笼列这种地面没有修好图：左边是废墟地面图，右边一个发芽小图标的空框。修好了只放修好图加一枚章。
const BUILDING_ART := "res://assets/map_world/spring/later_惊蛰宫%s.png"
const GROUND_ART := "res://assets/map_world/spring/ruin_惊蛰宫%s.png"
const THUMB_ART := "res://assets/ui/ur_ruin_%s.png"  # 修复卡里的 32×28 小图（ground 三处专画）


static func illustration(farm, id: String, restored: bool) -> HBoxContainer:
	var ruin: Dictionary = farm.MainStory.RUINS.get(id, {})
	var name := str(ruin.get("name", ""))
	var after: Texture2D = load(BUILDING_ART % name) if ResourceLoader.exists(BUILDING_ART % name) else null
	var before: Texture2D = load(GROUND_ART % name) if ResourceLoader.exists(GROUND_ART % name) else null
	var line := P.row(8)
	line.name = "ruin_picture"
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	if restored:
		var frame := _frame(after if after != null else before, Vector2(140, 76), Color.WHITE)
		P.stamp_on(frame, "ur_stamp_done", 28, Vector2(-1, -1), -10)
		line.add_child(frame)
		return line
	if after != null:
		line.add_child(_frame(after, Vector2(96, 48), Color(0.22, 0.18, 0.14, 0.55)))
	elif before != null:
		line.add_child(_frame(before, Vector2(96, 48), Color.WHITE))
	line.add_child(P.ui_pic("ur_arrow_r", Vector2(14, 14)))
	if after != null: line.add_child(_frame(after, Vector2(96, 48), Color.WHITE))
	else:
		var empty := _frame(null, Vector2(96, 48), Color.WHITE)
		var sprout := P.ui_pic("ur_ic_sprout", Vector2(28, 28))
		sprout.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		empty.add_child(sprout)
		line.add_child(empty)
	return line


static func _frame(tex: Texture2D, size: Vector2, tint: Color) -> PanelContainer:
	var f := PanelContainer.new()
	f.custom_minimum_size = size
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_theme_stylebox_override("panel", P.flat_box(Color(1, 1, 1, 0.5), P.WELL_EDGE, 6, 3))
	if tex != null: f.add_child(P.pic(tex, size - Vector2(6, 6), tint))
	return f


## 一排材料卡：每张大图标、“有几个 / 要几个”，够了盖勾；钱是一张铜钱卡。缺的特殊材料去哪找写在卡的悬停里。
static func material_cards(farm, money: int, items: Dictionary) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.name = "repair_costs"
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	if money > 0:
		var enough: bool = int(farm.state.get("money", 0)) >= money
		flow.add_child(_mat_card(farm, "cost_money", P.UiSkin.tex("icon_coin"), str(money), enough, Loc.wrap("ui.ruin.money", "工钱 {n} G（身上 {have} G）", {"n": money, "have": int(farm.state.get("money", 0))})))
	for item in items:
		var have: int = farm._quantity(str(item))
		var want := int(items[item])
		var tip := "%s %d / %d" % [farm._item_name(str(item)), have, want]
		if have < want and Loc.has("ui.ruin.where." + str(item)): tip += "\n" + Loc.t("ui.ruin.where." + str(item))
		flow.add_child(_mat_card(farm, "cost_" + str(item), farm._item_icon(str(item)), "%d/%d" % [mini(have, 999), want], have >= want, tip))
	return flow


static func _mat_card(farm, node_name: String, tex: Texture2D, text: String, ok: bool, tip: String) -> PanelContainer:
	var col := P.column(1)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var pic := P.pic(tex, Vector2(22, 22), Color.WHITE if ok else Color(1, 1, 1, 0.6))
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(pic)
	var n := P.ink(farm, text, 9, P.INK if ok else P.RED, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(n)
	var card := PanelContainer.new()
	card.name = node_name
	card.custom_minimum_size = Vector2(52, 44)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.tooltip_text = tip
	card.add_theme_stylebox_override("panel", P.skin("ur_slot"))
	card.add_child(col)
	if ok: P.stamp_on(card, "ur_stamp_done", 14, Vector2(38, -2), 10)
	return card


## 条件签：小图标 + 一句短话（够了的变淡打勾），完整原话（还要……、去哪办）在悬停里。
static func tag(farm, icon: Texture2D, short: String, full: String, done: bool) -> PanelContainer:
	var line := P.row(4)
	line.add_child(P.pic(icon, Vector2(14, 14), Color.WHITE if not done else Color(1, 1, 1, 0.5)))
	if not short.is_empty(): line.add_child(P.ink(farm, short, 10, P.FADED if done else P.INK))
	if done: line.add_child(P.ui_pic("ur_stamp_done", Vector2(12, 12)))
	else: line.add_child(P.ui_pic("ur_ic_time", Vector2(11, 11), Color(1, 1, 1, 0.7)))
	var card := PanelContainer.new()
	card.name = "repair_need_%d" % absi(full.hash())
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.tooltip_text = full
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.add_theme_stylebox_override("panel", P.flat_box(Color("fff4d8") if not done else Color(1, 1, 1, 0.3), Color("e0b060") if not done else P.WELL_EDGE, 9, 3))
	card.add_child(line)
	return card
