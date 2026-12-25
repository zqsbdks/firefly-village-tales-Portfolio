extends RefCounted
## 日常小窗图形化第二批（2026-11-16，清单见 reports/ui_text_audit_20261116/报告.md 第三节）：
## 电视（天气预报、当天节目）、天气、选种子、选肥料、出货箱的物品格子。只换表现，命令和规则不变；新文字在文本表 ui.json。

const P = preload("res://ui/clear_farm/paper_cards.gd")
const Loc = preload("res://runtime/localization.gd")
const PopupView = preload("res://ui/clear_farm/popup_view.gd")
const BattleIcons = preload("res://ui/battle/battle_icons.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const GameConfig = preload("res://runtime/game_config.gd")

const WEATHER_ICONS := {"sun": "icon_weather_sun", "rain": "icon_weather_rain", "storm": "icon_weather_storm", "snow": "icon_weather_snow", "wind": "icon_weather_wind", "fog": "icon_weather_fog", "hail": "icon_weather_hail"}
const SEASON_ICONS := {"spring": "ur_ic_spring", "summer": "ur_ic_summer", "autumn": "ur_ic_autumn", "winter": "ur_ic_winter"}
const SCREEN := Color("24343a")
const SCREEN_INK := Color("eef3e6")


static func weather_icon(kind: String) -> String:
	return WEATHER_ICONS.get(kind, "ur_ic_weather")


# ---------------------------------------------------------------- 电视
## 一块深色屏幕（木框圆角）：天气是今天、明天两张卡（大天气图标、天气名），节目是节目说到的那样东西的大图标；
## 播报文字在屏幕悬停提示里，屏幕下面亮着的小灯指向今天的节目。
static func tv(farm, shown: Dictionary, kind: String) -> void:
	var screen := PanelContainer.new()
	screen.name = "tv_screen"
	var s := P.flat_box(SCREEN, Color("6b4a32"), 8, 8)
	s.set_border_width_all(4)
	screen.add_theme_stylebox_override("panel", s)
	var inside := P.column(6)
	screen.add_child(inside)
	if kind == "tv_weather":
		inside.add_child(_two_days(farm, str(farm.state.get("weather", "sun")), str(farm.state.get("forecast", "sun")), true))
	else:
		var icon_id := str(shown.get("icon", ""))
		var big := P.pic(farm._item_icon(icon_id) if icon_id != "" else P.UiSkin.tex("ur_ic_film"), Vector2(56, 56))
		big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inside.add_child(big)
	farm.modal_body.add_child(screen)
	screen.tooltip_text = "\n".join(shown.get("lines", []))
	screen.mouse_filter = Control.MOUSE_FILTER_PASS
	if kind == "tv_show":
		var dial := P.row(4)
		dial.name = "tv_channels"
		dial.alignment = BoxContainer.ALIGNMENT_CENTER
		var today := (int(farm.state.get("day", 1)) - 1) % 7
		for i in 7:
			var dot := Panel.new()
			dot.custom_minimum_size = Vector2(7, 7)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.add_theme_stylebox_override("panel", P.flat_box(Color("e0a030") if i == today else Color("8f7f66", 0.35), Color.TRANSPARENT, 4))
			dial.add_child(dot)
		farm.modal_body.add_child(dial)


## 今明两日各用天气图和日期，名称及提醒留在天气卡的悬停提示里。
static func _two_days(farm, today: String, tomorrow: String, on_screen: bool, notes: Dictionary = {}) -> HBoxContainer:
	var line := P.row(8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var day := int(farm.state.get("day", 1))
	var forecast := [today, tomorrow]
	for i in forecast.size():
		var flag := "ui.weather.today_tag" if i == 0 else "ui.weather.tomorrow_tag"
		var when := Loc.t(flag) + " · " + str(farm._date_text(day + i))
		var weather_name := Loc.t("ui.weather." + forecast[i]) if Loc.has("ui.weather." + forecast[i]) else str(farm.WEATHER.get(forecast[i], forecast[i]))
		var tip := when + " · " + weather_name
		var note := str(notes.get(forecast[i], ""))
		if note != "": tip += "\n" + note
		var col := P.column(2)
		var icon := P.ui_pic(weather_icon(forecast[i]), Vector2(48, 48))
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(icon)
		var date := P.ink(farm, PopupView.date_code(day + i), 11, SCREEN_INK if on_screen else P.INK, true)
		date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(date)
		var card := P.well(col, Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.18), 6) if on_screen else P.well(col)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.tooltip_text = tip
		line.add_child(card)
	return line


static func weather(farm) -> void:
	farm.modal_body.add_child(_two_days(farm, str(farm.state.get("weather", "sun")), str(farm.state.get("forecast", "sun")), false, farm.WEATHER_NOTES))


# ---------------------------------------------------------------- 选种子、选肥料
## 一格一种：图标、右下角粒数；当季的左上角一个季节小图标，不当季的整格变淡（照旧能看，按不了）。
static func seeds(farm) -> void:
	var grid := _grid("seed_grid", 6)
	var season := str(farm.state.get("season", "spring"))
	for choice in farm.state.get("crop_choices", []):
		if int(choice.quantity) <= 0: continue
		var crop := str(choice.crop_id)
		var body := Control.new()
		var icon := P.pic(farm._item_icon(crop + "_seed"), Vector2(30, 30), Color.WHITE if choice.in_season else Color(1, 1, 1, 0.45))
		icon.position = Vector2(8, 5)
		icon.size = Vector2(30, 30)
		body.add_child(icon)
		_count(farm, body, str(int(choice.usable_quantity)), Vector2(46, 46))
		if choice.in_season:
			var tag := P.ui_pic(SEASON_ICONS.get(season, "ur_ic_spring"), Vector2(12, 12))
			tag.position = Vector2(3, 3)
			body.add_child(tag)
		var cell := P.card("ur_slot", Vector2(46, 46), farm._select_seed.bind(crop) if choice.available else Callable(), body, Color("ffe9a0") if crop == str(farm.selected_crop) else Color.WHITE)
		cell.name = "seed_" + crop
		cell.tooltip_text = "%s · %s" % [str(choice.name), Loc.wrap("ui.seeds.in_season", "当季") if choice.in_season else Loc.wrap("ui.seeds.off_season", "眼下不合节气，撒不进土")]
		grid.add_child(cell)
	if grid.get_child_count() == 0:
		grid.queue_free()
		_empty(farm, "ur_act_pickup", Loc.wrap("ui.seeds.empty", "行囊里颗粒种子也没带着。"))
		return
	farm.modal_body.add_child(grid)


## 肥料：一格一种，图标、数量，下面“多收 +N%”（芽的小图标加数字）。
static func fertilizers(farm) -> void:
	var grid := _grid("fertilizer_grid", 5)
	for entry in farm.state.get("fertilizers", []):
		if int(entry.quantity) <= 0: continue
		var body := Control.new()
		var icon := P.pic(farm._item_icon(str(entry.item_id)), Vector2(30, 30))
		icon.position = Vector2(14, 4)
		icon.size = Vector2(30, 30)
		body.add_child(icon)
		_count(farm, body, str(int(entry.quantity)), Vector2(58, 40))
		var bonus := P.row(1)
		bonus.position = Vector2(12, 38)
		bonus.add_child(P.ui_pic("ur_ic_sprout", Vector2(10, 10)))
		bonus.add_child(P.ink(farm, "+%d%%" % roundi(float(entry.bonus_chance) * 100), 9, P.GREEN, true))
		body.add_child(bonus)
		var cell := P.card("ur_slot", Vector2(58, 54), farm._select_fertilizer.bind(str(entry.id)), body, Color("ffe9a0") if str(entry.id) == str(farm.selected_fertilizer) else Color.WHITE)
		cell.name = "fertilizer_" + str(entry.id)
		cell.tooltip_text = Loc.wrap("ui.fertilizer.tip", "{name} · 多收概率 {n}%", {"name": str(entry.name), "n": roundi(float(entry.bonus_chance) * 100)})
		grid.add_child(cell)
	if grid.get_child_count() == 0:
		grid.queue_free()
		_empty(farm, "icon_craft", Loc.wrap("ui.fertilizer.empty", "包里寻不见半份肥料，回家现沤一些呗。"))
		return
	farm.modal_body.add_child(grid)


static func _grid(node_name: String, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.name = node_name
	g.columns = columns
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	return g


static func _count(farm, body: Control, text: String, cell: Vector2) -> void:
	var n := P.ink(farm, text, 9, P.INK, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.position = Vector2(2, cell.y - 15)
	n.size = Vector2(cell.x - 6, 11)
	n.add_theme_color_override("font_outline_color", Color("fff8e6"))
	n.add_theme_constant_override("outline_size", 3)
	body.add_child(n)


## 空着时：一个淡色大图标加一句话。
static func _empty(farm, icon: String, words: String) -> void:
	var col := P.column(6)
	col.name = "empty_hint"
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var pic := P.ui_pic(icon, Vector2(40, 40), Color(1, 1, 1, 0.45))
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(pic)
	var l: Label = farm._label(words, 11)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	farm.modal_body.add_child(col)


# ---------------------------------------------------------------- 出货箱
## 顶上一张卡：出货箱图标、待结算铜钱、今天已放进去的东西（小图标加数量）。sig 里放全部内容，没变就不重建。
static func shipping_head(farm, pending: int, lines: Array) -> Control:
	var card := PanelContainer.new()
	card.name = "shipping_head"
	card.add_theme_stylebox_override("panel", P.skin("ur_card"))
	var line := P.row(8)
	card.add_child(line)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(22, 0)  # 卡片左上角有一截装饰丝带
	line.add_child(gap)
	line.add_child(P.ui_pic("ur_act_ship", Vector2(26, 26)))
	var money := P.column(0)
	money.add_child(P.ink(farm, Loc.wrap("ui.shipping.pending", "明早结算"), 8, P.FADED))
	money.add_child(P.money(farm, pending, 13))
	line.add_child(money)
	var put := HFlowContainer.new()
	put.name = "shipping_put"
	put.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	put.add_theme_constant_override("h_separation", 2)
	for l in lines:
		var chip := P.item_chip(farm, str(l.get("item_id", l.get("id", ""))), "×%d" % int(l.quantity), 18.0)
		chip.tooltip_text = str(l.name)
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		put.add_child(chip)
	line.add_child(put)
	return card


## 背包里能出货的东西：一格一件（图标、数量、单价）。点一下整组放进去，右键放一个。rows 是 [[编号, 品质, 数量, 单价, 能不能放, 名字]...]。
static func shipping_grid(farm, rows: Array) -> Control:
	var col := P.column(3)
	col.name = "shipping_grid_box"
	var tip := P.ink(farm, Loc.wrap("ui.shipping.tip", "单点整堆投进箱，右键塞单件；丢落箱底便再掏不回啦。"), 9, P.FADED)
	tip.name = "shipping_tip"
	var grid := _grid("shipping_grid", 8)
	for r in rows:
		var id := str(r[0])
		var body := Control.new()
		var icon := P.pic(farm._item_icon(id), Vector2(26, 26), Color.WHITE if r[4] else Color(1, 1, 1, 0.45))
		icon.position = Vector2(8, 2)
		icon.size = Vector2(26, 26)
		body.add_child(icon)
		if int(r[1]) > 0:
			var q_pic: Control = P.UiSkin.quality_node(int(r[1]), farm.settings.marks_bad(), farm.font, 10.0)
			if q_pic != null:
				q_pic.position = Vector2(2, 2)
				body.add_child(q_pic)
			else:
				var star := P.ink(farm, "★", 8, [Color.WHITE, Color("8fa3b8"), Color("d9a520"), Color("a05ad0")][clampi(int(r[1]), 0, 3)])
				star.position = Vector2(2, 0)
				body.add_child(star)
		_count(farm, body, str(int(r[2])), Vector2(42, 32))
		var price := P.ink(farm, str(int(r[3])), 8, P.INK if r[4] else P.RED)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.position = Vector2(0, 31)
		price.size = Vector2(42, 10)
		body.add_child(price)
		var all_args := {"item_id": id, "quality": int(r[1]), "quantity": int(r[2])}
		var one_args := {"item_id": id, "quality": int(r[1]), "quantity": 1}
		var cell := P.card("ur_slot", Vector2(42, 44), farm._trade.bind("ship", all_args, farm.show_shipping) if r[4] else Callable(), body)
		cell.name = "ship_%s_%d" % [id, int(r[1])]
		var words := "%s ×%d · %s" % [str(r[5]), int(r[2]), Loc.wrap("ui.shipping.unit", "单价 {n} G", {"n": int(r[3])})]
		cell.tooltip_text = words
		if r[4]: cell.gui_input.connect(_ship_one.bind(farm, one_args))
		grid.add_child(cell)
	col.add_child(grid)
	col.add_child(tip)
	return col


static func _ship_one(event: InputEvent, farm, args: Dictionary) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		farm._trade("ship", args, farm.show_shipping)


# ---------------------------------------------------------------- 畜栏
## 上面一排动作卡：进牧棚、放干草（干草图标加数量）、放牧开关；右边容量（几只 / 几只）和草槽。
## 下面一只动物一张卡：动物头像（走路图第一格）、名字、好感条、状态（有产物的产物小图、今天照料过的小章），两个图标按钮：照料、收集（缺工具变灰）。
const CreatureArt = preload("res://ui/clear_farm/farm_creature_art.gd")


static func animal_face(species: String) -> Texture2D:
	var art: Dictionary = CreatureArt.animal(species)
	if not art.has("walk"): return null
	var a := AtlasTexture.new()
	a.atlas = art.walk
	a.region = Rect2(Vector2.ZERO, art.walk_cell)
	return a


static func pen(farm) -> void:
	var livestock: Dictionary = farm.state.get("livestock", {})
	var top := P.row(6)
	top.name = "pen_actions"
	if farm.area == farm.World.FARM:
		top.add_child(_action_card(farm, "pen_barn", "ur_act_door", "", Loc.wrap("ui.pen.barn", "进牧棚"), _barn.bind(farm)))
	var hay: int = farm._quantity(GameConfig.PEN_FEED)
	top.add_child(_action_card(farm, "pen_hay", "", "×%d" % hay, Loc.wrap("ui.pen.hay", "往槽里填干草（随身剩 {n} 捆）", {"n": hay}), _feed.bind(farm, hay) if hay > 0 else Callable(), farm._item_icon(GameConfig.PEN_FEED)))
	var grazing: bool = livestock.get("grazing", false)
	top.add_child(_action_card(farm, "pen_grazing", "ur_switch_on" if grazing else "ur_switch_off", "", Loc.wrap("ui.pen.grazing_on", "放牧正开着：晴日白昼牲口自己出棚吃草，点一下关") if grazing else Loc.wrap("ui.pen.grazing_off", "放牧暂闭：点一下打开（晴天白天自个儿出棚吃草）"), _graze.bind(farm, not grazing)))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var stat := P.column(2)
	var count := P.row(3)
	count.add_child(P.ui_pic("ur_act_pen", Vector2(14, 14)))
	var animals: Array = livestock.get("animals", [])
	count.add_child(P.ink(farm, "%d / %d" % [animals.size(), int(livestock.get("capacity", 8))], 11, P.INK, true))
	stat.add_child(count)
	stat.add_child(P.bar(float(animals.size()) / maxf(1.0, float(livestock.get("capacity", 8))), 60, Color("8a6a3a")))
	var trough := P.row(3)
	trough.tooltip_text = Loc.wrap("ui.pen.feeder", "自动喂食草槽（省去人工添干草）") if livestock.get("feeder", false) else Loc.wrap("ui.pen.trough", "草槽里备着的干草")
	trough.mouse_filter = Control.MOUSE_FILTER_PASS
	trough.add_child(P.pic(farm._item_icon(GameConfig.PEN_FEED), Vector2(12, 12)))
	trough.add_child(P.ink(farm, "∞" if livestock.get("feeder", false) else str(int(livestock.get(GameConfig.PEN_FEED, 0))), 10, P.INK, true))
	stat.add_child(trough)
	top.add_child(stat)
	farm.modal_body.add_child(top)
	if animals.is_empty():
		_empty(farm, "ur_act_pen", Loc.wrap("ui.pen.empty", "栏里头还没进住牲畜呢，去田所牧场挑几头买。"))
		return
	var grid := _grid("animal_grid", 3)
	for animal in animals: grid.add_child(_animal_card(farm, animal))
	farm.modal_body.add_child(grid)


static func _animal_card(farm, animal: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "animal_" + str(animal.id)
	card.custom_minimum_size = Vector2(132, 0)
	card.add_theme_stylebox_override("panel", P.flat_box(Color(1, 1, 1, 0.4), P.WELL_EDGE, 6, 4))
	var line := P.row(4)
	card.add_child(line)
	var face := animal_face(str(animal.species))
	line.add_child(P.pic(face if face != null else farm._item_icon(str(animal.product)), Vector2(30, 30)))
	var mid := P.column(1)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := P.ink(farm, str(animal.name), 10, P.INK, true)
	name.name = "animal_name"
	mid.add_child(name)
	mid.add_child(P.bar(clampf(float(animal.affection) / 1000.0, 0.0, 1.0), 44, Color("d0556a"), 3))
	var marks := P.row(2)
	if animal.ready: marks.add_child(P.pic(farm._item_icon(str(animal.product)), Vector2(12, 12)))
	elif int(animal.get("wait", 0)) > 0: marks.add_child(P.ink(farm, Loc.wrap("ui.pen.wait", "{n} 天", {"n": int(animal.wait)}), 8, P.FADED))
	if animal.touched: marks.add_child(P.ui_pic("ur_stamp_talked", Vector2(12, 12)))
	mid.add_child(marks)
	line.add_child(mid)
	var buttons := P.column(2)
	var care := _icon_button("care", "ur_heart_full", farm._care_animal.bind(str(animal.id), str(animal.species)), not animal.touched)
	care.tooltip_text = Loc.wrap("ui.pen.care", "照管安抚（今儿伸手摸摸、顺顺毛刷）") if not animal.touched else Loc.wrap("ui.pen.cared", "今天早就亲热伺候过啦")
	buttons.add_child(care)
	var can_collect: bool = animal.ready and animal.tool_owned
	var collect := _icon_button("collect", "", farm._pen_collect.bind(str(animal.id)), can_collect, farm._item_icon(str(animal.tool)) if str(animal.tool) != "" else farm._item_icon(str(animal.product)))
	if not animal.tool_owned: collect.tooltip_text = Loc.wrap("ui.pen.need_tool", "手头少{tool}（去田所牧场铺里买）", {"tool": farm._item_name(str(animal.tool))})
	elif animal.ready: collect.tooltip_text = Loc.wrap("ui.pen.collect", "收集{item}", {"item": farm._item_name(str(animal.product))})
	else: collect.tooltip_text = Loc.wrap("ui.pen.not_ready", "这会儿还没出产东西")
	buttons.add_child(collect)
	line.add_child(buttons)
	card.tooltip_text = str(animal.name)
	return card


static func _icon_button(node_name: String, icon_name: String, callback: Callable, enabled: bool, tex: Texture2D = null) -> Button:
	var body := Control.new()
	var pic := P.pic(tex if tex != null else P.UiSkin.tex(icon_name), Vector2(14, 14), Color.WHITE if enabled else Color(1, 1, 1, 0.4))
	pic.position = Vector2(4, 3)
	pic.size = Vector2(14, 14)
	body.add_child(pic)
	var b := P.card("ur_slot", Vector2(22, 20), callback if enabled else Callable(), body)
	b.name = node_name
	if not enabled: b.disabled = true
	return b


## 一张动作卡：大图标（或物品图），右下角一个数字；说明在悬停里。
static func _action_card(farm, node_name: String, icon_name: String, count: String, words: String, callback: Callable, tex: Texture2D = null) -> Button:
	var body := Control.new()
	var pic := P.pic(tex if tex != null else P.UiSkin.tex(icon_name), Vector2(28, 28), Color.WHITE if callback.is_valid() else Color(1, 1, 1, 0.45))
	pic.position = Vector2(8, 6)
	pic.size = Vector2(28, 28)
	body.add_child(pic)
	if count != "": _count(farm, body, count, Vector2(44, 40))
	var b := P.card("ur_slot", Vector2(44, 40), callback, body)
	b.name = node_name
	b.tooltip_text = words
	return b


static func _barn(farm) -> void:
	farm._enter_room(farm.session.enter_barn())


static func _feed(farm, hay: int) -> void:
	farm._close_modal()
	farm._split_command("animal_feed", {"quantity": hay})


static func _graze(farm, on: bool) -> void:
	farm._close_modal()
	farm._split_command("animal_grazing", {"enabled": on})


# ---------------------------------------------------------------- 池塘
## 三张动作卡：补满水壶（水壶图标、水量条）、用鱼饵钓（鱼饵图标，写剩几个）、不用鱼饵钓（钓竿图标）。按键说明留在说明行。
static func pond(farm) -> void:
	var on_farm: bool = farm.area == farm.World.FARM
	var line := P.row(10)
	line.name = "pond_actions"
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var gear: Dictionary = farm.state.get("fishing_gear", {})
	var rod := str(gear.get("rod", ""))
	if on_farm:
		var capacity := int(farm.state.get("water_capacity", 20))
		var water: int = farm._quantity("water")
		var refill := _big_action(farm, "pond_refill", farm._item_icon("watering_can"), Loc.wrap("ui.pond.refill", "补满水壶"), _refill.bind(farm), water < capacity)
		refill.get_node("margin/box").add_child(P.bar(float(water) / maxf(1.0, float(capacity)), 54, Color("3f8fb0")))
		line.add_child(refill)
	var bait: int = farm._quantity("bait")
	line.add_child(_big_action(farm, "pond_bait", farm._item_icon("bait"), Loc.wrap("ui.pond.bait", "挂着鱼饵下竿（余 {n}）", {"n": bait}), farm.start_fishing.bind(true), bait > 0 and rod != "" and gear.get("can_bait", false)))
	line.add_child(_big_action(farm, "pond_plain", farm._item_icon(rod) if rod != "" else P.UiSkin.tex("ur_act_fish"), Loc.wrap("ui.pond.plain", "不用鱼饵钓"), farm.start_fishing.bind(false), rod != ""))
	farm.modal_body.add_child(line)


static func _refill(farm) -> void:
	farm._close_modal()
	farm._command("refill")


## 大动作卡：图标在上，一行短字在下（窗口里只有三张，字留着让人一眼知道是干什么）。
static func _big_action(farm, node_name: String, tex: Texture2D, words: String, callback: Callable, enabled: bool) -> Button:
	var box := P.column(3)
	box.name = "box"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var pic := P.pic(tex, Vector2(34, 34), Color.WHITE if enabled else Color(1, 1, 1, 0.45))
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(pic)
	var l := P.ink(farm, words, 10, P.INK if enabled else P.FADED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	var margin := MarginContainer.new()
	margin.name = "margin"
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 6)
	margin.add_child(box)
	var b := P.card("ur_slot", Vector2(110, 76), callback if enabled else Callable(), margin)
	b.name = node_name
	b.tooltip_text = words
	if not enabled: b.disabled = true
	return b


# ---------------------------------------------------------------- 斗虫塔大厅的楼层榜
## 一层一格：守关人头像、层数；登上过的盖章，还没开的变淡，要先修好惊蛰宫某处的挂锁。整句原话在悬停提示里。
static func tower_floor(farm, row: Dictionary, words: String, current := false) -> Control:
	var box := P.column(1)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var face: Control = P.avatar(farm, str(row.keeper), 24.0) if row.available or row.beaten else P.ui_pic("ur_slot_locked", Vector2(24, 24))
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(face)
	var n := P.ink(farm, str(int(row.rank)), 10, P.INK, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(n)
	var card := PanelContainer.new()
	card.name = "tower_floor_%d" % int(row.rank)
	card.custom_minimum_size = Vector2(38, 46)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	# 已登上的亮（暖色底），现在该打的这一层套粗朱红框，没开的变淡画锁
	var fs := P.flat_box(Color("fff0c8") if row.beaten else Color(1, 1, 1, 0.45), Color("c0482a") if current else (Color("c0782a") if row.beaten else P.WELL_EDGE), 5, 3)
	fs.set_border_width_all(2 if current else 1)
	card.add_theme_stylebox_override("panel", fs)
	card.tooltip_text = (words + (" · " + Loc.wrap("ui.tower.beaten", "已登上") if row.beaten else "")) if row.available or row.beaten else Loc.wrap("ui.tower.locked", "第 {n} 层：先赢通底下一层才能踏足", {"n": int(row.rank)})
	card.add_child(box)
	if not row.available: card.modulate = Color(1, 1, 1, 0.5)
	if row.beaten: P.stamp_on(card, "ur_stamp_done", 16, Vector2(22, -2), 12)
	return card



## 现在该挑战的那一层：第一层还没登上、已经开放的；都登上了就是最高层。
static func tower_current(hall: Dictionary) -> int:
	var top := 0
	for row in hall.get("ranks", []):
		top = maxi(top, int(row.rank))
		if not row.beaten and row.available: return int(row.rank)
	return top


## 大厅顶上一排（2026-11-16 第三轮）：开门时钟签（开着亮、关着灰）、已登上签、要先捉虫签，右边“？”，规则收在悬停里。
static func tower_lobby_head(farm, hall: Dictionary, need: bool, rules: String) -> void:
	if is_instance_valid(farm.modal_text): farm.modal_text.visible = false
	var line := P.row(6)
	line.name = "tower_head"
	var open: bool = hall.get("open", false)
	line.add_child(_tag(farm, "tower_clock", P.UiSkin.tex("ur_ic_time"), str(hall.get("hours", "")), Loc.wrap("ui.tower.open", "开着") if open else Loc.wrap("ui.tower.closed", "眼下并没开门迎客"), Color("e6f2d8") if open else Color("ece6da"), P.GREEN if open else P.FADED))
	var title := str(hall.get("title", "")) if int(hall.get("rank", 0)) > 0 else Loc.wrap("ui.tower.no_rank", "还没登上")
	line.add_child(_tag(farm, "tower_rank", P.UiSkin.tex("ur_stamp_done"), str(int(hall.get("rank", 0))), Loc.wrap("ui.tower.rank_tip", "历来攀登上的最高一层") + " · " + title, Color("fff4d8"), P.INK))
	if need: line.add_child(_tag(farm, "tower_need", P.UiSkin.tex("ur_ic_net"), "0", Loc.wrap("ui.tower.need_tip", "虫包里空空如也或者没合要求的虫，报名台按下没反应；纯看戏照样放行。"), Color("fbe3dc"), P.RED))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(spacer)
	var help := Button.new()
	help.name = "tower_rules"
	help.icon = P.UiSkin.tex("icon_notes")
	help.expand_icon = true
	help.add_theme_constant_override("icon_max_width", 16)
	help.focus_mode = Control.FOCUS_NONE
	help.custom_minimum_size = Vector2(22, 22)
	help.add_theme_font_override("font", P.Notebook.title_font())
	help.add_theme_font_size_override("font_size", farm.settings.ui_size(12))
	help.add_theme_color_override("font_color", P.INK)
	var hs := P.flat_box(Color("fff4d8"), Color("c0782a"), 11)
	hs.set_border_width_all(1)
	for key in ["normal", "hover", "pressed", "focus"]: help.add_theme_stylebox_override(key, hs)
	help.tooltip_text = rules
	P.UiMotion.lively(help, false)
	line.add_child(help)
	farm.modal_body.add_child(line)


static func _tag(farm, node_name: String, icon: Texture2D, text: String, tip: String, bg: Color, ink: Color) -> PanelContainer:
	var r := P.row(3)
	r.add_child(P.pic(icon, Vector2(12, 12)))
	r.add_child(P.ink(farm, text, 10, ink, true))
	var tag := PanelContainer.new()
	tag.name = node_name
	tag.mouse_filter = Control.MOUSE_FILTER_PASS
	tag.tooltip_text = tip
	tag.add_theme_stylebox_override("panel", P.flat_box(bg, Color(0, 0, 0, 0.12), 9, 3))
	tag.add_child(r)
	return tag


## 练习赛一排卡（陪练虫的打法名，网图标）、观赛一排卡（两位村民头像对打，解说在悬停里）。
static func tower_lobby_cards(farm, hall: Dictionary, ready: bool) -> void:
	var spar := P.row(5)
	spar.name = "tower_spar"
	spar.add_child(_section(farm, P.UiSkin.tex("ur_ic_net"), Loc.wrap("ui.tower.spar", "练习"), Loc.wrap("ui.tower.spar_tip", "练习赛：跟陪练虫过手，既不落伤也不掏钱")))
	for kind in hall.get("spar", {}):
		var icon := BattleIcons.texture("tac_" + str(kind))
		var picture := P.pic(icon if icon != null else BattleIcons.texture("tac_unknown"), Vector2(22, 22), Color.WHITE if ready else Color(1, 1, 1, 0.45))
		var card := P.card("ur_slot", Vector2(44, 30), farm.start_match.bind("spar", str(kind)) if ready else Callable(), picture)
		card.name = "spar_" + str(kind)
		card.tooltip_text = Loc.wrap("ui.tower.spar_card", "陪{name}套路的陪练虫来过一局", {"name": str(hall.spar[kind])})
		spar.add_child(card)
	farm.modal_body.add_child(spar)
	var bouts: Array = hall.get("watch", [])
	if bouts.is_empty(): return
	var watch := P.row(5)
	watch.name = "tower_watch"
	watch.add_child(_section(farm, P.UiSkin.tex("ur_ic_film"), Loc.wrap("ui.tower.watch", "观赛"), Loc.wrap("ui.tower.watch_tip", "凑边瞧乡亲打斗，听{host}在旁拆招解说，只当看客不结账", {"host": str(hall.get("watch_host", ""))})))
	for i in bouts.size():
		var r := P.row(2)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		r.add_child(P.avatar(farm, str(bouts[i].a), 18.0))
		r.add_child(P.pic(BattleIcons.texture("emblem_duel"), Vector2(15, 15)))
		r.add_child(P.avatar(farm, str(bouts[i].b), 18.0))
		var card := P.card("ur_slot", Vector2(70, 30), farm.watch_dojo_bout.bind(i) if hall.get("open", false) else Callable(), r)
		card.name = "watch_%d" % i
		card.tooltip_text = preload("res://runtime/localization.gd").t("ui.chores.bout_tip", {"a": str(bouts[i].a), "b": str(bouts[i].b)})
		watch.add_child(card)
	farm.modal_body.add_child(watch)


static func _section(farm, icon: Texture2D, text: String, tip: String) -> Control:
	var col := P.column(0)
	col.custom_minimum_size.x = 34
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	col.tooltip_text = tip
	var pic := P.pic(icon, Vector2(14, 14))
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(pic)
	var l := P.ink(farm, text, 9, P.FADED, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	return col
