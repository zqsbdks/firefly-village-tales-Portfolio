extends RefCounted
## 料理（2026-11-16 界面图形化，样张 reports/ui_text_audit_20261116/samples/03_料理.png）。
## 左边菜谱卡格子：一张卡一道菜（菜的大图标，下面一排材料小图标，缺的变淡加红点；现在就能做的盖章）；
## 没学会的菜是这道菜的剪影＋“？”。右边是选中那道菜的详情便签：体力、效果、卖价、每样材料有几个要几个、厨具、做。
## 背包里的菜谱、厨具在最上面一排，点一下学会、装进厨房。
## 只换表现：学会、装厨具、做菜还是 learn_recipe、install_cookware、cook 命令，能不能做的条件照原规则。

const P = preload("res://ui/clear_farm/paper_cards.gd")
const Loc = preload("res://runtime/localization.gd")
const GameConfig = preload("res://runtime/game_config.gd")

const COLUMNS := 4
const CARD := Vector2(60, 66)
static var picked := ""


static func show_cooking(farm) -> void:
	var kitchen: Dictionary = farm.state.get("kitchen", {})
	farm._new_modal(Loc.wrap("ui.cooking.title", "料理"), Loc.wrap("ui.cooking.hint", "点中那道菜核对配料，够了按“做”。买着新菜谱也会在这儿现学出来。"), "cooking", farm._close_modal)
	var head := P.row(6)
	head.name = "cooking_head"
	for item in farm.state.get("inventory", []):
		var id := str(item.id)
		if id.begins_with("recipe_"):
			head.add_child(_chip_button(farm, id, "learn_" + id.trim_prefix("recipe_"), Loc.wrap("ui.cooking.learn", "学会：{name}", {"name": str(item.name)}), _learn.bind(farm, id.trim_prefix("recipe_")), "ur_stamp_new"))
		if GameConfig.COOKWARE.has(id):
			head.add_child(_chip_button(farm, id, "install_" + id, Loc.wrap("ui.cooking.install", "装进厨房：{name}", {"name": str(item.name)}), _install.bind(farm, id), "ur_act_decor"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(_kitchen_level(farm, int(kitchen.get("house", 0))))
	farm.modal_body.add_child(head)
	var rows := []
	for row in GameConfig.DISHES:
		if row[1] == null: continue
		rows.append(row)
	var known := rows.filter(func(r): return r[5] or r[0] in kitchen.get("learned", []))
	if picked == "" or not known.any(func(r): return r[0] == picked): picked = str(known[0][0]) if not known.is_empty() else ""
	var line := P.row(8)
	var scroll := ScrollContainer.new()
	scroll.name = "dish_scroll"
	scroll.custom_minimum_size = Vector2(COLUMNS * (CARD.x + 3) + 8, 186 if head.get_child_count() > 2 else 200)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.name = "dish_grid"
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	# 学会的排前面（原来的顺序），没学会的剪影排后面
	for row in known: grid.add_child(_dish_card(farm, row, kitchen, true))
	for row in rows:
		if not row in known: grid.add_child(_dish_card(farm, row, kitchen, false))
	scroll.add_child(grid)
	line.add_child(scroll)
	for row in known:
		if str(row[0]) == picked: line.add_child(_detail(farm, row, kitchen))
	farm.modal_body.add_child(line)


## 这道菜现在能不能做，和不能做的原因（给详情页用）。和原来窗口的判断一样。
static func check(farm, row: Array, kitchen: Dictionary) -> Dictionary:
	var can := true
	var cookware := str(row[2])
	var ware_ok := true
	var level_ok := true
	for need in row[1]:
		if farm._quantity(str(need)) < int(row[1][need]): can = false
	if cookware != "" and not cookware in kitchen.get("cookware", []):
		ware_ok = false
		can = false
	if cookware != "" and int(kitchen.get("house", 0)) < int(GameConfig.COOKWARE[cookware]):
		level_ok = false
		can = false
	return {"can": can, "ware_ok": ware_ok, "level_ok": level_ok}


static func _dish_card(farm, row: Array, kitchen: Dictionary, learned: bool) -> Button:
	var id := str(row[0])
	var body := Control.new()
	var icon: Texture2D = P.Notebook.item_icon(farm, id)
	if not learned:
		# 没学会：菜的剪影（同一张图压成深色）＋问号
		var shadow := P.pic(icon, Vector2(34, 34), Color(0.22, 0.17, 0.12, 0.78))
		shadow.position = Vector2(13, 8)
		shadow.size = Vector2(34, 34)
		body.add_child(shadow)
		var q := P.ink(farm, "?", 12, P.FADED, true)
		q.position = Vector2(26, 42)
		body.add_child(q)
		var card := P.card("ur_specimen", CARD, Callable(), body, Color(0.82, 0.78, 0.72))
		card.name = "dish_" + id
		card.tooltip_text = Loc.wrap("ui.cooking.unknown", "还没摸着门道的料理")
		card.disabled = false  # 能悬停看提示，点了没反应
		return card
	var state := check(farm, row, kitchen)
	var pic := P.pic(icon, Vector2(34, 34), Color.WHITE if state.can else Color(1, 1, 1, 0.6))
	pic.position = Vector2(13, 5)
	pic.size = Vector2(34, 34)
	body.add_child(pic)
	var n := 0
	for need in row[1]:
		if n >= 3: break
		var ok: bool = farm._quantity(str(need)) >= int(row[1][need])
		var small := P.pic(P.Notebook.item_icon(farm, str(need)), Vector2(14, 14), Color.WHITE if ok else Color(1, 1, 1, 0.38))
		small.position = Vector2(6 + n * 17, 44)
		small.size = Vector2(14, 14)
		body.add_child(small)
		if not ok:
			var dot := Panel.new()
			dot.add_theme_stylebox_override("panel", P.flat_box(P.RED, Color.TRANSPARENT, 3))
			dot.position = Vector2(17 + n * 17, 43)
			dot.size = Vector2(4, 4)
			body.add_child(dot)
		n += 1
	var card := P.card("ur_specimen", CARD, _pick.bind(farm, id), body, Color("fff2c8") if id == picked else Color.WHITE)
	card.name = "dish_" + id
	card.tooltip_text = farm._item_name(id)
	if state.can: P.stamp_on(card, "ur_stamp_new", 18, Vector2(42, -2), 14)
	if id == picked:
		var ring := Panel.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := P.flat_box(Color(0, 0, 0, 0), Color("c0782a"), 6)
		s.set_border_width_all(2)
		ring.add_theme_stylebox_override("panel", s)
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.add_child(ring)
	return card


## 右边详情便签：大图标、名字、体力和效果、卖价、材料一行一样、厨具、做。
static func _detail(farm, row: Array, kitchen: Dictionary) -> PanelContainer:
	var id := str(row[0])
	var state := check(farm, row, kitchen)
	var note := PanelContainer.new()
	note.name = "dish_detail"
	note.custom_minimum_size = Vector2(150, 0)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.add_theme_stylebox_override("panel", P.skin("ur_note"))
	var col := P.column(2)
	note.add_child(col)
	var big := P.pic(P.Notebook.item_icon(farm, id), Vector2(34, 34))
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(big)
	var name := P.ink(farm, farm._item_name(id), 11, P.INK, true)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name)
	var stats := P.row(10)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	var energy := P.row(2)
	energy.add_child(P.ui_pic("icon_stamina", Vector2(13, 13)))
	energy.add_child(P.ink(farm, "+%d" % int(row[3]), 10, P.GREEN, true))
	stats.add_child(energy)
	var price: Dictionary = GameConfig.Economy.quote_price(id, 0, 1)
	if price.get("ok", false): stats.add_child(P.money(farm, int(price.shipping_unit), 10))
	col.add_child(stats)
	if row[4] is Array and row[4].size() >= 3:
		var buff := P.row(2)
		buff.alignment = BoxContainer.ALIGNMENT_CENTER
		buff.add_child(P.ui_pic("ur_ic_time", Vector2(10, 10)))
		buff.add_child(P.ink(farm, "%s · %d h" % [farm._buff_name(str(row[4][0]), float(row[4][1])), int(row[4][2]) / 60], 8, P.FADED))
		col.add_child(buff)
	# 材料和厨具：两个一行的小格（图标、有几个/要几个，够了打勾）
	var flow := GridContainer.new()
	flow.name = "dish_needs"
	flow.columns = 2
	flow.add_theme_constant_override("h_separation", 3)
	flow.add_theme_constant_override("v_separation", 3)
	for need in row[1]:
		var have: int = farm._quantity(str(need))
		var want := int(row[1][need])
		flow.add_child(P.need_chip(farm, str(need), "%d/%d" % [mini(have, 99), want], have >= want, farm._item_name(str(need))))
	var ware := str(row[2])
	if ware != "":
		var words := "%s · %s" % [farm._item_name(ware), Loc.wrap("ui.cooking.level", "厨房 {n} 级", {"n": int(GameConfig.COOKWARE[ware])})]
		flow.add_child(P.need_chip(farm, ware, "Lv%d" % int(GameConfig.COOKWARE[ware]), state.ware_ok and state.level_ok, words))
	col.add_child(flow)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)
	var cook: Button = farm._button(Loc.wrap("ui.cooking.cook", "做"), _cook.bind(farm, id))
	cook.name = "cook_button"
	cook.icon = P.Notebook.item_icon(farm, id)
	cook.expand_icon = false
	cook.add_theme_constant_override("icon_max_width", 14)
	cook.custom_minimum_size = Vector2(56, 22)
	cook.disabled = not state.can
	P.UiMotion.lively(cook, true)
	col.add_child(cook)
	return note


## 料理台等级：几个小圆点，点亮的是现在的等级（缺“小锅”图标，先用圆点）。
static func _kitchen_level(farm, level: int) -> HBoxContainer:
	var r := P.row(2)
	r.name = "kitchen_level"
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.tooltip_text = Loc.wrap("ui.cooking.kitchen", "灶台 {n} 级（找森田哲夫扩改大屋可升）", {"n": level})
	var top := 0
	for ware in GameConfig.COOKWARE: top = maxi(top, int(GameConfig.COOKWARE[ware]))
	for i in maxi(1, top):
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(9, 9)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := P.flat_box(Color("c0782a") if i < level else Color(0, 0, 0, 0), Color("c0782a"), 5)
		s.set_border_width_all(1)
		dot.add_theme_stylebox_override("panel", s)
		r.add_child(dot)
	return r


## 最上面一排：背包里的菜谱、厨具，一个图标格，点一下学会、装上。
static func _chip_button(farm, item_id: String, node_name: String, words: String, callback: Callable, badge: String) -> Button:
	var body := Control.new()
	var icon := P.pic(P.Notebook.item_icon(farm, item_id), Vector2(20, 20))
	icon.position = Vector2(4, 4)
	icon.size = Vector2(20, 20)
	body.add_child(icon)
	var b := P.card("ur_slot", Vector2(28, 28), callback, body)
	b.name = node_name
	b.tooltip_text = words
	P.stamp_on(b, badge, 12, Vector2(18, -3), 10)
	return b


static func _pick(farm, id: String) -> void:
	picked = id
	show_cooking(farm)


static func _learn(farm, recipe: String) -> void:
	farm._command("learn_recipe", {"recipe_id": recipe})
	picked = recipe
	show_cooking(farm)


static func _install(farm, id: String) -> void:
	farm._command("install_cookware", {"cookware_id": id})
	show_cooking(farm)


static func _cook(farm, id: String) -> void:
	farm._command("cook", {"recipe_id": id})
	show_cooking(farm)
