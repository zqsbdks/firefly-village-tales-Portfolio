extends RefCounted
## 弹窗的图形内容。按钮仍调用农场原有入口。

const P = preload("res://ui/clear_farm/paper_cards.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const Loc = preload("res://runtime/localization.gd")
const Dojo = preload("res://runtime/dojo_config.gd")
const RepairView = preload("res://ui/clear_farm/repair_view.gd")
const BattleIcons = preload("res://ui/battle/battle_icons.gd")
const DuelArt = preload("res://assets/minigames/battle/icons/emblem_duel.png")
const CageArt = preload("res://assets/map_interior/f_bugcage.png")
const OpenDoor = preload("res://assets/map_interior/doors/plank_front_2.png")
const ClosedDoor = preload("res://assets/map_interior/doors/plank_front_0.png")
const ClockArt = preload("res://assets/map_interior/f_wallclock.png")
const CraftArt = preload("res://assets/ui/icon_craft.png")
const RepairArt = preload("res://assets/ui/ur_act_repair.png")

static var _gray: ShaderMaterial
static var _raw_icons := {}


static func compact(farm) -> void:
	farm.modal_text.hide()
	var leave := farm.modal.find_child("ModalLeave", true, false) as Button
	leave.tooltip_text = leave.text
	leave.text = ""
	leave.icon = P.UiSkin.tex("ur_ic_back")
	leave.add_theme_constant_override("icon_max_width", 16)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leave.custom_minimum_size.x = 48
	var title := leave.get_parent().get_child(0) as Control
	_tip(title, farm.modal_text.text)


static func action(farm, icon: Texture2D, tip: String, pressed: Callable, enabled := true, number := "") -> Button:
	var button: Button = farm._button(number, pressed, 36)
	button.icon = icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 19)
	button.tooltip_text = tip
	button.disabled = not enabled
	return button


static func _tip(control: Control, words: String) -> Control:
	control.mouse_filter = Control.MOUSE_FILTER_PASS
	control.tooltip_text = words
	return control


static func _metric(farm, tex: Texture2D, number: String, tip: String, size := 18.0) -> Control:
	var line := P.row(4)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(P.pic(tex, Vector2(size, size)))
	if not number.is_empty():
		var value := P.ink(farm, number, 11, P.INK, true)
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(value)
	return _tip(P.well(line, P.WELL, P.WELL_EDGE, 4), tip)


static func _dim(pic: TextureRect) -> void:
	if _gray == null:
		var shader := Shader.new()
		shader.code = "shader_type canvas_item; void fragment() { float g = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)); COLOR.rgb = vec3(g); COLOR.a *= 0.65; }"
		_gray = ShaderMaterial.new()
		_gray.shader = shader
	pic.material = _gray


## 把一个控件里的图都变灰（未达成的章印等）。
static func dim_all(node: Control) -> Control:
	for child in node.find_children("*", "TextureRect", true, false): _dim(child)
	return node


static func _ui_icon(name: String) -> Texture2D:
	var texture := P.UiSkin.tex(name)
	if texture != null: return texture
	if not _raw_icons.has(name):
		var image := Image.load_from_file("res://assets/ui/" + name + ".png")
		if image != null and not image.is_empty(): _raw_icons[name] = ImageTexture.create_from_image(image)
	return _raw_icons.get(name)


static func _item(farm, id: String, size: float, tip: String, grade := 0, missing := false) -> Control:
	var art: Texture2D = farm._item_icon(id)
	var pic := P.pic(art if art != null else P.UiSkin.tex("ur_ic_box"), Vector2(size, size))
	if missing:
		_dim(pic)
		var cross := P.pic(_ui_icon("ur_close_mark_hot"), Vector2(13, 13))
		pic.add_child(cross)
		cross.position = Vector2(size - 11, 0)
	if grade > 0:
		var color_mark: bool = farm.settings.get_value("color_mode") != "normal"
		var star: Control = P.UiSkin.quality_node(grade, color_mark, farm.font, 12.0)
		if star == null: star = P.pic(_ui_icon(str(P.UiSkin.QUALITY_ICONS[grade])), Vector2(12, 12))
		pic.add_child(star)
		star.position.y = size - 12.0
	return _tip(pic, tip)


static func temple(farm, main: Dictionary, mine: Dictionary, unlocks: Dictionary) -> void:
	compact(farm)
	farm.modal_panel.position.x = 51
	farm.modal_panel.size.x = 538
	farm.modal_scroll.custom_minimum_size.x = 508
	var strip := HFlowContainer.new()
	strip.alignment = FlowContainer.ALIGNMENT_CENTER
	farm.modal_body.add_child(strip)
	if not main.is_empty():
		var days := int(main.days_left)
		var date := {"date": str(main.deadline_text), "days": days}
		var deadline := Loc.t("ui.temple.deadline_left" if days > 1 else ("ui.temple.deadline_today" if days == 1 else "ui.temple.deadline_passed"), date)
		var countdown := str(maxi(0, days))
		if int(main.restored_day) > 0:
			deadline = Loc.t("ui.temple.all_done_ontime" if main.on_time else "ui.temple.all_done", {"date": farm.MainStory.date_text(int(main.restored_day))})
			countdown = ""
		strip.add_child(_metric(farm, P.UiSkin.tex("icon_calendar"), countdown, deadline))
	var mine_icon: Texture2D = farm._item_icon("pickaxe")
	if mine.get("open", false):
		strip.add_child(_metric(farm, mine_icon, str(int(mine.deepest)), Loc.t("ui.temple.mine_section", {"floor": int(mine.deepest)})))
		if int(mine.floor) > 0:
			strip.add_child(action(farm, P.UiSkin.tex("ur_act_door"), Loc.t("ui.temple.mine_return", {"floor": int(mine.floor)}), farm.open_mine, true, str(int(mine.floor))))
		else:
			for floor in mine.entries:
				strip.add_child(action(farm, P.UiSkin.tex("ur_act_door"), Loc.t("ui.temple.mine_enter", {"floor": int(floor)}), farm._enter_mine.bind(int(floor)), true, str(int(floor))))
	else:
		strip.add_child(_feature(mine_icon, Loc.t("ui.temple.mine_locked"), false))
	var features: Dictionary = preload("res://runtime/rule_tables.gd").presentation().temple_features
	for feature in features:
		var row: Dictionary = unlocks.get(feature, {})
		if row.is_empty(): continue
		var icon: Texture2D = DuelArt
		var art: String = features[feature]
		if art.begins_with("item:"): icon = farm._item_icon(art.trim_prefix("item:"))
		elif art != "": icon = P.UiSkin.tex(art)
		var tip := Loc.t("ui.popup.feature_open", {"name": row.name}) if row.open else Loc.t("ui.temple.unlock_after", {"need": row.need, "name": row.name})
		strip.add_child(_feature(icon, tip, bool(row.open)))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 4)
	farm.modal_body.add_child(grid)
	for region in farm.state.get("progression", {}).get("regions", []):
		grid.add_child(_building(farm, region, int(mine.get("deepest", 0))))


static func _feature(icon: Texture2D, tip: String, enabled: bool) -> Control:
	var line := P.row(2)
	var pic := P.pic(icon, Vector2(18, 18))
	line.add_child(pic)
	if not enabled:
		_dim(pic)
		line.add_child(P.ui_pic("ur_slot_locked", Vector2(12, 12)))
	return _tip(P.well(line), tip)


static func _building(farm, region: Dictionary, deepest: int) -> Control:
	var id := str(region.id)
	var title := Loc.t("ui.popup.temple." + id)
	var restored := bool(region.restored)
	var unlocked := bool(region.unlocked)
	var depth := int(region.trial_depth)
	var ready := unlocked and deepest >= depth
	var art := (RepairView.GROUND_ART if farm.MainStory.RUINS[id].get("ground", false) else RepairView.BUILDING_ART) % region.name
	if ResourceLoader.exists(RepairView.THUMB_ART % id): art = RepairView.THUMB_ART % id  # 地面三处（参道、庭院、石灯笼列）用专画的小图
	var building: Texture2D = load(art) if ResourceLoader.exists(art) else P.UiSkin.tex("ur_act_sign")
	var status := Loc.t("ui.temple.region_done", {"name": title, "date": farm._date_text(int(region.restored_day))}) if restored else Loc.t("ui.popup.temple.available" if unlocked else "ui.ruin.previous_tip")
	var col := P.column(2)
	var top := P.row(3)
	var pic := P.pic(building, Vector2(32, 28))
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not unlocked: _dim(pic)
	top.add_child(_tip(pic, title))
	var info := P.column(0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := P.ink(farm, title, 9, P.INK, true)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.tooltip_text = title
	info.add_child(name)
	var mark := "ur_lamp_done" if restored else "ur_lamp_ready" if unlocked else "ur_lamp_locked"
	var badges := P.row(2)
	badges.add_child(_tip(P.ui_pic(mark, Vector2(13, 13)), status))
	if not restored and depth > 0:
		var tip := Loc.t("ui.temple.region_depth" if deepest >= depth else "ui.temple.region_depth_short", {"depth": depth, "left": depth - deepest})
		var trial := P.row(1)
		trial.add_child(P.pic(farm._item_icon("pickaxe"), Vector2(11, 11)))
		trial.add_child(P.ink(farm, str(depth), 8, P.INK if deepest >= depth else P.RED))
		badges.add_child(_tip(trial, tip))
	info.add_child(badges)
	top.add_child(info)
	if not restored:
		var repair := action(farm, RepairArt, Loc.t("ui.temple.repair_btn") + " · " + title, farm._repair.bind(id), ready)
		repair.custom_minimum_size = Vector2(25, 24)
		repair.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(repair)
	col.add_child(top)
	if not restored:
		var costs := HFlowContainer.new()
		costs.add_theme_constant_override("h_separation", 2)
		costs.add_theme_constant_override("v_separation", 2)
		var money := int(region.cost.money)
		var wallet := int(farm.state.get("money", 0))
		costs.add_child(_cost(farm, P.UiSkin.tex("icon_coin"), str(money), Loc.t("ui.ruin.money", {"n": money, "have": wallet}), wallet >= money))
		for key in region.cost.items:
			var want := int(region.cost.items[key])
			var have: int = farm._quantity(str(key))
			var tip := Loc.t("ui.popup.stock", {"item": farm._item_name(str(key)), "have": have, "need": want})
			if have < want and Loc.has("ui.ruin.where." + str(key)): tip += "\n" + Loc.t("ui.ruin.where." + str(key))
			costs.add_child(_cost(farm, farm._item_icon(str(key)), "%d/%d" % [have, want], tip, have >= want, float(have) / maxi(1, want)))
		col.add_child(costs)
	var card := P.well(col, Color("fff0cc") if unlocked and not restored else P.WELL, P.WELL_EDGE, 4)
	card.name = id
	card.custom_minimum_size.x = 119
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


static func _cost(farm, icon: Texture2D, value: String, tip: String, enough: bool, ratio := -1.0) -> Control:
	var col := P.column(0)
	col.custom_minimum_size.x = 20
	var pic := P.pic(icon if icon != null else P.UiSkin.tex("ur_ic_box"), Vector2(14, 14))
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(pic)
	var amount := P.ink(farm, value, 8, P.INK if enough else P.RED, true)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(amount)
	if ratio >= 0.0: col.add_child(P.bar(ratio, 0.0, P.GREEN, 3.0))
	return _tip(col, tip)


static func altar(farm, altar_view: Dictionary) -> Control:
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 5)
	var marks := []
	for species in altar_view.species:
		var offered: bool = species in altar_view.offered
		marks.append(("✓" if offered else "") + Loc.insect(species))
		var id: String = farm.session.InsectLife.Catalog.species_id(str(species))
		var tex := Notebook.species_icon(farm, "insect", id, str(species), "icon")
		var pic := P.pic(tex if tex != null else CageArt, Vector2(25, 25))
		if offered: pic.add_child(P.ui_pic("ur_stamp_done", Vector2(11, 11)))
		else: _dim(pic)
		line.add_child(_tip(pic, Loc.t("ui.popup.altar.offered" if offered else "ui.popup.altar.wanted", {"name": Loc.insect(species)})))
	var listed := []
	for bug in farm.state.get("insects", []):
		var species := str(bug.get("species_name", bug.get("name", "")))
		if species not in altar_view.species or species in altar_view.offered or species in listed: continue
		listed.append(species)
		var icon := Notebook.species_icon(farm, "insect", str(bug.species), species, "icon")
		var tip := Loc.t("ui.temple.offer_bug", {"name": farm._bug_shown(bug)})
		line.add_child(action(farm, icon if icon != null else CageArt, tip, farm._offer_altar.bind(str(altar_view.id), str(bug.id))))
	var altar_key := "insect.altar." + str(altar_view.id)
	var reward := {"name": Loc.insect(farm.session.InsectLife.Catalog.GOLDEN)} if altar_view.id == "rare" else {}
	var tip := Loc.t("ui.temple.altar_row_active" if altar_view.complete else "ui.temple.altar_row", {
		"name": Loc.t(altar_key + ".title"), "marks": "、".join(marks), "blessing": Loc.t(altar_key + ".blessing", reward)})
	return _tip(P.well(line), tip)


static func machine_result(farm, machine: Dictionary, collect: Button = null) -> void:
	var line := P.row(10)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var id := str(machine.output)
	var grade := int(machine.get("quality", 0))
	if collect != null:
		collect.tooltip_text = collect.text
		collect.text = str(int(machine.quantity))
		collect.icon = P.UiSkin.tex("ur_act_pickup")
		collect.add_theme_constant_override("icon_max_width", 17)
		line.add_child(_item(farm, id, 40, collect.tooltip_text, grade))
		line.add_child(collect)
	else:
		var day := int(machine.ready_day)
		var tip := Loc.t("ui.machine.processing", {"item": farm._item_name(id), "date": farm._date_text(day)})
		line.add_child(_item(farm, id, 40, tip, grade))
		line.add_child(_metric(farm, ClockArt, str(maxi(0, day - int(farm.state.day))), tip))
	farm.modal_body.add_child(P.well(line, P.WELL, P.WELL_EDGE, 8))


static func no_machine_inputs(farm, device: String) -> void:
	var line := P.row()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(_item(farm, device, 40, Loc.t(preload("res://runtime/rule_tables.gd").presentation().machine_empty_hint.get(device, "ui.machine.desc")), 0, true))
	farm.modal_body.add_child(P.well(line, P.WELL, P.WELL_EDGE, 8))


static func processing_recipe(farm, load_button: Button, input: String, product: String, grade: int, need: int, extras: Dictionary, days: int, worth: int) -> void:
	var line := P.row(10)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var have: int = farm._quantity_at(input, grade)
	var tip := Loc.t("ui.popup.stock", {"item": farm._item_name(input), "have": have, "need": need})
	tip += " · " + Loc.t("ui.quality." + str(clampi(grade, 0, 3)))
	line.add_child(_ingredient(farm, input, have, need, tip, grade, 40))
	line.add_child(_tip(P.ui_pic("ur_arrow_r", Vector2(20, 20)), load_button.text))
	line.add_child(_item(farm, product, 40, farm._item_name(product), grade))
	for item in extras:
		var count: int = farm._quantity(str(item))
		var required := int(extras[item])
		var extra_tip := Loc.t("ui.machine.extra_need", {"item": farm._item_name(str(item)), "n": required, "have": count})
		var ingredient := _ingredient(farm, str(item), count, required, extra_tip, 0, 28)
		ingredient.name = "Ingredient_" + str(item)
		line.add_child(ingredient)
	var duration := _metric(farm, ClockArt, str(days), Loc.t("ui.machine.same_day") if days <= 0 else Loc.t("ui.machine.days", {"days": days}))
	duration.name = "RecipeDays"
	line.add_child(duration)
	if worth > 0: line.add_child(_metric(farm, P.UiSkin.tex("icon_coin"), str(worth), Loc.t("ui.machine.worth", {"price": worth})))
	load_button.tooltip_text = load_button.text
	load_button.text = ""
	load_button.icon = P.UiSkin.tex("ur_act_place")
	load_button.add_theme_constant_override("icon_max_width", 18)
	line.add_child(load_button)
	farm.modal_body.add_child(P.well(line, P.WELL, P.WELL_EDGE, 8))


static func _ingredient(farm, id: String, have: int, need: int, tip: String, grade: int, size: float) -> Control:
	var row := P.row(2)
	row.add_child(_item(farm, id, size, tip, grade, have < need))
	var amount := P.ink(farm, str(need) if have >= need else "%d/%d" % [have, need], 10, P.RED if have < need else P.INK, true)
	amount.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(amount)
	return _tip(row, tip)


static func tower_floor(farm, hall: Dictionary, row: Dictionary, why: String, text: String, enabled: bool) -> void:
	var header := P.row(12)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	var keeper := str(row.keeper)
	var name := Loc.t("ui.popup.tower.keeper." + str(int(row.rank)))
	var face_id: String = farm.session.Village.id_by_name(keeper)
	var face: Texture2D = farm.portrait(face_id)
	var portrait := PanelContainer.new()
	portrait.add_theme_stylebox_override("panel", P.skin("ur_portrait_frame"))
	portrait.add_child(P.pic(face if face != null else P.UiSkin.tex("ur_ic_person"), Vector2(82, 82)))
	header.add_child(_tip(portrait, Loc.t("ui.tower.sub_floor", {"keeper": name})))
	var info := P.column(7)
	var name_tag: PanelContainer = farm._popup_card(P.ink(farm, name, 16, P.INK, true), "ur_label")
	name_tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	info.add_child(name_tag)
	var badges := P.row(5)
	badges.alignment = BoxContainer.ALIGNMENT_CENTER
	var hours := "%02d:%02d – %02d:%02d" % [Dojo.OPEN_MINUTE / 60, Dojo.OPEN_MINUTE % 60, Dojo.CLOSE_MINUTE / 60, Dojo.CLOSE_MINUTE % 60]
	badges.add_child(_metric(farm, ClockArt, hours, Loc.t("ui.popup.tower.hours", {"hours": hours})))
	var open := bool(hall.open)
	badges.add_child(_metric(farm, OpenDoor if open else ClosedDoor, "", Loc.t("ui.popup.tower.open" if open else "ui.popup.tower.closed"), 24))
	var cage: Texture2D = farm._item_icon("insect_cage_small")
	badges.add_child(_feature(cage if cage != null else CageArt, Loc.t("ui.tower.need_bug" if hall.need_insect else "ui.popup.tower.fighter"), not hall.need_insect))
	info.add_child(badges)
	var challenge := P.row(4)
	challenge.alignment = BoxContainer.ALIGNMENT_CENTER
	if not why.is_empty(): challenge.add_child(_feature(P.UiSkin.tex("ur_slot_locked"), why, false))
	var tip := text + "\n" + Loc.t("ui.tower.floor_row", {"rank": int(row.rank), "keeper": name, "note": str(row.note)})
	if not why.is_empty(): tip += "\n" + why
	var series: Dictionary = row.series
	var score := "" if series.is_empty() else "%d · %d/%d" % [int(series.game) + 1, int(series.wins), int(series.losses)]
	challenge.add_child(action(farm, DuelArt, tip, farm.start_match.bind("dojo", str(int(row.rank))), enabled, score))
	info.add_child(challenge)
	header.add_child(info)
	farm.modal_body.add_child(P.well(header, P.WELL, P.WELL_EDGE, 9))


## 图形弹窗沿用原有的焦点、关闭动作和按内容收高。
static func open(farm, title: String, description: String, kind: String, back: Callable, expand_inputs := true) -> void:
	farm._new_modal(title, description, kind, back, null, true, expand_inputs)
	compact(farm)


static func art(value: Variant) -> Texture2D:
	var texture: Texture2D = _ui_icon(value) if value is String else value
	return texture if texture != null else P.UiSkin.tex("ur_ic_box")


static func icon_button(button: Button, icon: Variant, number := "") -> Button:
	button.tooltip_text = button.text
	button.text = number
	button.icon = art(icon)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 19)
	return button


static func button(farm, icon: Variant, tip: String, pressed: Callable, enabled := true, number := "") -> Button:
	var control := action(farm, art(icon), farm.binds.fill(tip), pressed, enabled, number)
	control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	control.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if number.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	if not number.is_empty():
		var typeface := control.get_theme_font("font")
		var text_width := typeface.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x
		control.custom_minimum_size.x = maxf(36.0, ceilf(text_width) + 39.0)
	return control


static func badge(farm, icon: Variant, tip: String, number := "", size := 24.0) -> Control:
	var token := _metric(farm, art(icon), number, farm.binds.fill(tip), size)
	token.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return token


static func date_code(day: int) -> String:
	var offset := maxi(0, day - 1)
	@warning_ignore("integer_division")
	return "%d/%02d/%02d" % [offset / 112 + 1, (offset / 28) % 4 + 1, offset % 28 + 1]


static func map_mark(name: String) -> Texture2D:
	var path := "res://assets/map_world/marks/%s.png" % name
	return load(path) if ResourceLoader.exists(path) else null


static func progress(farm, icon: Variant, done: int, total: int, tip: String) -> Control:
	var line := P.row(6)
	line.add_child(badge(farm, icon, tip, "%d/%d" % [done, total]))
	var bar := P.bar(float(done) / maxi(1, total), 0.0, P.GREEN, 7.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(bar)
	return _tip(P.well(line), tip)


## actions 保留旧行的提示、动作、可用状态，再追加图标和可选数字。
static func card(farm, icon: Variant, tip: String, actions: Array, number := "", name_tag := "") -> Control:
	var line := P.row(5)
	line.add_child(badge(farm, icon, tip, number, 28.0))
	if not name_tag.is_empty():
		var label := P.ink(farm, name_tag, 11, P.INK, true)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(_tip(label,tip))
	else:
		var spacer := Control.new()
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(spacer)
	for entry in actions:
		line.add_child(button(farm, entry[3], str(entry[0]), entry[1], bool(entry[2]), str(entry[4]) if entry.size() > 4 else ""))
	return _tip(P.well(line), farm.binds.fill(tip))


static func evaluation(farm, ev: Dictionary, rewards: Array) -> void:
	var icons := ["ur_ic_sprout", "ur_ic_person", "ur_ic_net", "ur_act_fish", "ur_act_sign", "ur_act_pen"]
	var categories: Array = ev.get("categories", [])
	farm.modal_body.add_child(badge(farm, "icon_achievements", farm.modal_text.text, "%d · %d" % [int(ev.get("total", 0)), int(ev.get("tier", 1))], 36.0))
	for i in categories.size():
		var row: Dictionary = categories[i]
		farm.modal_body.add_child(progress(farm, icons[i % icons.size()], int(row.score), int(row.max), str(row.name)))
	var tip := Loc.t("ui.eval.no_new") if rewards.is_empty() else Loc.t("ui.eval.got_stored" if ev.get("stored", false) else "ui.eval.got", {"items": "、".join(rewards)})
	var line := P.row(6)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	if rewards.is_empty(): line.add_child(badge(farm, "ur_ic_box", tip, "0"))
	for name in rewards:
		var id: String = farm.GameConfig.item_id_by_name(str(name))
		line.add_child(_item(farm, id, 38.0, tip))
	farm.modal_body.add_child(_tip(P.well(line), tip))


static func flow() -> HFlowContainer:
	var lane := HFlowContainer.new()
	lane.alignment = FlowContainer.ALIGNMENT_CENTER
	lane.add_theme_constant_override("h_separation", 5)
	lane.add_theme_constant_override("v_separation", 5)
	return lane


static func item_button(farm, id: String, grade: int, tip: String, pressed: Callable, enabled := true, number := "") -> Button:
	var select: Button = button(farm, farm._item_icon(id), tip, pressed, enabled, number)
	if grade > 0:
		var color_mark: bool = farm.settings.get_value("color_mode") != "normal"
		var mark := P.UiSkin.quality_node(grade, color_mark, farm.font, 10.0)
		if mark == null: mark = P.pic(_ui_icon(str(P.UiSkin.QUALITY_ICONS[grade])), Vector2(10, 10))
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		select.add_child(mark)
		mark.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		mark.position += Vector2(3, -12)
	return select


static func insect_art(farm, species: String, species_name := "") -> Texture2D:
	var tex := Notebook.species_icon(farm, "insect", species, species_name, "icon")
	return tex if tex != null else CageArt


static func insect_by_id(farm, uid: String) -> Texture2D:
	var bug: Dictionary = farm._name_entry(uid)
	return insect_art(farm, str(bug.get("species", "")), str(bug.get("species_name", bug.get("name", "")))) if not bug.is_empty() else CageArt


static func selected(button: Button, active: bool) -> Button:
	if active:
		var mark := P.ui_pic("ur_stamp_done", Vector2(12, 12))
		mark.name = "PopupSelected"
		button.add_child(mark)
		mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		mark.position += Vector2(-12, 0)
	return button


static func insect_button(farm, bug: Dictionary, tip: String, pressed: Callable, active := false, enabled := true) -> Button:
	var name := str(bug.get("species_name", bug.get("name", "")))
	var icon := insect_art(farm, str(bug.get("species", "")), name)
	return selected(button(farm, icon, tip, pressed, enabled, str(int(bug.get("level", 1)))), active)


static func skill_button(farm, skill: String, pressed: Callable, active := false, hint := "") -> Button:
	var moves: Array = farm.session.InsectLife.battle_skills([skill])
	var art_id := "el_none"
	if not moves.is_empty(): art_id = str(BattleIcons.ELEMENT_ICON.get(str(moves[0].get("element", "")), art_id))
	var button_node := button(farm, BattleIcons.texture(art_id), farm.BattleText.skill(skill) if hint.is_empty() else hint, pressed, true, farm.BattleText.skill(skill))
	return selected(button_node, active)


static func insect_overview(farm, bug: Dictionary, tip: String) -> HFlowContainer:
	var line := flow()
	line.add_child(card(farm, insect_art(farm, str(bug.species), str(bug.name)), tip, [], str(int(bug.level)), farm._bug_title(bug)))
	line.add_child(badge(farm, "ur_stamp_done" if bug.get("box_fit", false) else "ur_slot_locked", Loc.t("ui.insects.fit_good" if bug.get("box_fit", false) else "ui.insects.fit_bad")))
	line.add_child(badge(farm, "ur_act_cook" if bug.get("fed_today", false) else "ur_ic_time", Loc.t("ui.insects.fed_yes" if bug.get("fed_today", false) else "ui.insects.fed_no")))
	if bug.get("injured", false): line.add_child(badge(farm, farm._item_icon(preload("res://runtime/rule_tables.gd").presentation().injury_icon), Loc.t("ui.insects.hurt_tag")))
	if bug.get("in_bag", false): line.add_child(badge(farm, "icon_bag", Loc.t("ui.insects.in_bag_tag")))
	return line


static func insect_stats(farm, bug: Dictionary, tip: String) -> void:
	var numbers := flow()
	numbers.add_child(badge(farm, "icon_skills", tip, str(int(bug.level))))
	numbers.add_child(badge(farm, "ur_heart_full", tip, str(int(bug.affection))))
	if bug.has("length"): numbers.add_child(badge(farm, "ur_ic_ruler", tip, "%.1f" % (int(bug.length) / 10.0)))
	var values: Dictionary = bug.get("stats", {})
	for stat in [["血量","hp","ur_stat_hp"],["攻击","atk","ur_stat_attack"],["防御","def","ur_stat_defense"],["耐久","sta","ur_stat_endurance"],["速度","spd","ur_stat_speed"],["敏捷","agi","ur_stat_agility"]]:  # 与虫详情页同一套属性图
		var name := Loc.t("ui.insects.stat_short." + str(stat[1]))
		numbers.add_child(badge(farm, stat[2], name, str(int(values.get(stat[0], 0)))))
	farm.modal_body.add_child(numbers)


static func shop_card(farm, icon: Variant, tip: String, number: String, actions: Array, cost: int, materials: Dictionary) -> Control:
	var picture = farm._item_icon(icon.trim_prefix("item:")) if icon is String and icon.begins_with("item:") else icon
	if cost <= 0 and materials.is_empty(): return card(farm, picture, tip, actions, number)
	var content := P.column(3)
	content.add_child(card(farm, picture, tip, actions, number))
	content.add_child(RepairView.material_cards(farm, cost, materials))
	return content
