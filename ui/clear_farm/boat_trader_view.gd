extends RefCounted
## 海运杂货船商久住航一窗口（docs/gameplay/船商.md）：
## 两个页签：「这趟的货」现货货架与数量购买；「订货」下单/取货/取消。

const P = preload("res://ui/clear_farm/paper_cards.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Loc = preload("res://runtime/localization.gd")
const Config = preload("res://runtime/boat_trader_config.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")

static var active_tab := "shop"
static var picked_offer := ""
static var buy_qty := 1
static var picked_order_item := ""
static var order_qty := 1
static var _expired_banner := {}
static var _expired_banner_day := -1


static func reset_session() -> void:
	active_tab = "shop"
	picked_offer = ""
	buy_qty = 1
	picked_order_item = ""
	order_qty = 1
	_expired_banner = {}
	_expired_banner_day = -1


static func _on_close(farm) -> void:
	active_tab = "shop"
	_expired_banner = {}
	_expired_banner_day = -1
	farm._close_modal()


static func show_shop(farm) -> void:
	if farm == null or farm.session == null or not farm.started:
		return
	var status: Dictionary = farm.session.boat_trader_status()
	if status.is_empty() or not bool(status.get("docked", false)):
		return
	var day := int(status.get("day", 0))
	var expired: Dictionary = status.get("expired", {})
	if not expired.is_empty():
		_expired_banner = expired.duplicate(true)
		_expired_banner_day = day
		if bool(status.get("near", false)):
			farm._command("trader_ack", {})
			status = farm.session.boat_trader_status()
	elif _expired_banner_day != day:
		_expired_banner = {}

	var rt := str(status.get("route", "north"))
	var route_text := Loc.t(str(status.get("route_name_key", "")))
	farm._new_modal(Loc.t("ui.boat.stall_title"), "", "shop", _on_close.bind(farm))
	if is_instance_valid(farm.modal):
		farm.modal.set_meta("boat_trader_view", true)
	if is_instance_valid(farm.modal_text) and farm.modal_text.text == "":
		farm.modal_text.visible = false
	if is_instance_valid(farm.modal_body):
		farm.modal_body.add_theme_constant_override("separation", 3)

	farm.modal_body.add_child(_header_card(farm, status, rt, route_text))
	farm.modal_body.add_child(_tab_bar(farm, status))

	if active_tab == "order":
		_build_order_tab(farm, status)
	else:
		_build_shop_tab(farm, status)


static func _header_card(farm, status: Dictionary, _rt: String, route_text: String) -> PanelContainer:
	var col := P.column(2)
	var row := P.row(6)

	# 久住航一立绘框
	var portrait_box := PanelContainer.new()
	portrait_box.custom_minimum_size = Vector2(38, 42)
	var pstyle: StyleBox = UiSkin.hi("ur_portrait_frame")
	if pstyle != null:
		portrait_box.add_theme_stylebox_override("panel", pstyle)
	else:
		portrait_box.add_theme_stylebox_override("panel", P.flat_box(Color("e8d8b5"), Color("8f7349"), 4, 2))
	var ppath := str(status.get("npc_portrait", Config.art("npc_portrait")))
	if ppath != "" and ResourceLoader.exists(ppath):
		var ptex: Texture2D = load(ppath)
		portrait_box.add_child(P.pic(ptex, Vector2(34, 38)))
	row.add_child(portrait_box)

	var text_col := P.column(2)
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var meta_row := P.row(5)
	meta_row.add_child(P.ink(farm, Loc.t("ui.boat.trader_name"), 11, P.INK, true))
	var flag_path := str(status.get("flag_art", ""))
	if flag_path != "" and ResourceLoader.exists(flag_path):
		var ftex: Texture2D = load(flag_path)
		meta_row.add_child(P.pic(ftex, Vector2(20, 10)))
	meta_row.add_child(P.ink(farm, route_text, 10, P.FADED, false))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(spacer)
	meta_row.add_child(P.money(farm, int(farm.state.get("money", 0)), 10))
	text_col.add_child(meta_row)

	var speech := ""
	var speech_color := P.INK
	if not _expired_banner.is_empty():
		speech = Loc.t("ui.boat.expired_notice", {
			"item": str(_expired_banner.get("item_name", "")),
			"qty": int(_expired_banner.get("qty", 1)),
			"refund": int(_expired_banner.get("refund", 0)),
		})
		speech_color = P.RED
	elif not bool(status.get("open", false)):
		speech = Loc.t("ui.boat.not_open")
		speech_color = P.RED
	else:
		var dlg: Dictionary = status.get("dialogues", {})
		var greet := Loc.t(str(dlg.get("greeting_key", ""))) if str(dlg.get("greeting_key", "")) != "" else ""
		var lore := Loc.t(str(dlg.get("lore_key", ""))) if str(dlg.get("lore_key", "")) != "" else ""
		speech = (greet + " " + lore).strip_edges()

	var line: Label = farm._label(speech, 9)
	line.add_theme_color_override("font_color", speech_color)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_child(line)

	row.add_child(text_col)
	col.add_child(row)
	return P.well(col, Color(1, 1, 1, 0.42), P.WELL_EDGE, 4)


static func _tab_bar(farm, status: Dictionary) -> HBoxContainer:
	var bar := P.row(6)
	bar.name = "boat_tabs"

	var shop_btn: Button = farm._button(Loc.t("ui.boat.tab_shop"), _switch_tab.bind(farm, "shop"), 92)
	shop_btn.name = "boat_tab_shop"
	shop_btn.custom_minimum_size = Vector2(92, 21)
	shop_btn.toggle_mode = true
	shop_btn.set_pressed_no_signal(active_tab == "shop")
	_style_tab(shop_btn, active_tab == "shop")
	bar.add_child(shop_btn)

	var order_title := Loc.t("ui.boat.tab_order")
	var order: Dictionary = status.get("order", {})
	if not order.is_empty():
		order_title += (" ★" if bool(order.get("ready", false)) else " ·1")
	var order_btn: Button = farm._button(order_title, _switch_tab.bind(farm, "order"), 104)
	order_btn.name = "boat_tab_order"
	order_btn.custom_minimum_size = Vector2(104, 21)
	order_btn.toggle_mode = true
	order_btn.set_pressed_no_signal(active_tab == "order")
	_style_tab(order_btn, active_tab == "order")
	bar.add_child(order_btn)

	if not order.is_empty() and UiSkin.tex("ur_act_order") != null:
		bar.add_child(P.ui_pic("ur_act_order", Vector2(13, 13)))
		var summary := Loc.t("ui.boat.order_pending" if bool(order.get("ready", false)) else "ui.boat.order_ordered", {
			"item": str(order.get("item_name", "")),
			"qty": int(order.get("qty", 1)),
			"balance": int(order.get("balance", 0)),
		})
		var hint := P.ink(farm, summary, 8, P.GREEN if bool(order.get("ready", false)) else P.FADED)
		bar.add_child(hint)
	return bar


static func _style_tab(btn: Button, on: bool) -> void:
	var skin_name := "ur_tab_on" if on else "ur_tab_0"
	var st := UiSkin.hi(skin_name)
	if st != null:
		for k in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(k, st)
	if not on:
		btn.modulate = Color(0.92, 0.90, 0.86, 0.92)


static func _switch_tab(farm, tab: String) -> void:
	active_tab = tab
	show_shop(farm)


static func _build_shop_tab(farm, status: Dictionary) -> void:
	var offers: Array = status.get("offers", [])
	if offers.is_empty():
		farm.modal_body.add_child(P.ink(farm, Loc.t("ui.shop.no_season_offers"), 11, P.FADED))
		return

	var valid_ids: Array = offers.map(func(o): return str(o.get("item", "")))
	if picked_offer == "" or not picked_offer in valid_ids:
		picked_offer = str(offers[0].get("item", ""))
		buy_qty = 1

	var chosen: Dictionary = offers[0]
	for o in offers:
		if str(o.get("item", "")) == picked_offer:
			chosen = o
			break

	var shelf := HBoxContainer.new()
	shelf.name = "boat_shop_shelf"
	shelf.add_theme_constant_override("separation", 8)

	var grid := GridContainer.new()
	grid.name = "boat_offer_grid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	var money := int(farm.state.get("money", 0))
	for o in offers:
		grid.add_child(_offer_slot(farm, o, str(o.get("item", "")) == picked_offer, bool(status.get("open", false)), money))
	shelf.add_child(grid)
	shelf.add_child(_offer_detail_card(farm, status, chosen))
	farm.modal_body.add_child(shelf)


static func _offer_slot(farm, offer: Dictionary, is_picked: bool, is_open: bool, money: int) -> Button:
	var id := str(offer.get("item", ""))
	var price := int(offer.get("buy", 0))
	var left := int(offer.get("left", 0))
	var can := is_open and left > 0 and money >= price

	var cell := Button.new()
	cell.name = "boat_offer_" + id
	cell.focus_mode = Control.FOCUS_NONE
	cell.custom_minimum_size = Vector2(50, 46)
	cell.tooltip_text = "%s (%dG)" % [Loc.content(str(offer.get("name", id))), price]

	var style := UiSkin.hi("ur_slot", -1, Color("ffe9a0") if is_picked else Color.WHITE)
	if style != null:
		for key in ["normal", "hover", "pressed", "disabled"]:
			cell.add_theme_stylebox_override(key, style)

	var icon: Texture2D = Notebook.item_icon(farm, id)
	if icon != null:
		var pic: TextureRect = Notebook._pic(icon, Vector2(20, 20))
		pic.position = Vector2(15, 2)
		pic.size = Vector2(20, 20)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(pic)
	else:
		var short: Label = farm._label(Loc.content(str(offer.get("name", id))).left(2), 9)
		short.position = Vector2(3, 5)
		short.size = Vector2(44, 15)
		short.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		short.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(short)

	# 可订货商品角落小标志（docs/gameplay/船商.md）
	if bool(offer.get("orderable", false)):
		var badge_tex := UiSkin.tex("ur_act_order")
		if badge_tex != null:
			var badge := Notebook._pic(badge_tex, Vector2(9, 9))
			badge.name = "orderable_badge"
			badge.position = Vector2(38, 2)
			badge.size = Vector2(9, 9)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(badge)

	var p_lbl: Label = farm._label(Loc.t("ui.boat.sold_out") if left <= 0 else "%dG" % price, 8)
	p_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_lbl.position = Vector2(1, 22)
	p_lbl.size = Vector2(48, 10)
	p_lbl.add_theme_color_override("font_color", P.INK if can else P.RED)
	cell.add_child(p_lbl)

	var s_lbl: Label = farm._label(Loc.t("ui.boat.stock_left", {"left": left, "max": int(offer.get("max_stock", 1))}), 7)
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_lbl.position = Vector2(1, 32)
	s_lbl.size = Vector2(48, 9)
	s_lbl.add_theme_color_override("font_color", P.FADED)
	cell.add_child(s_lbl)

	if left <= 0 or not is_open:
		cell.modulate = Color(1, 1, 1, 0.62)
	cell.pressed.connect(_pick_offer.bind(farm, id))
	UiMotion.lively(cell, false)
	return cell


static func _offer_detail_card(farm, status: Dictionary, offer: Dictionary) -> PanelContainer:
	var id := str(offer.get("item", ""))
	var price := int(offer.get("buy", 0))
	var left := int(offer.get("left", 0))
	var max_stock := int(offer.get("max_stock", 1))
	var money := int(farm.state.get("money", 0))
	var is_open := bool(status.get("open", false))
	var is_near := bool(status.get("near", false))
	var order: Dictionary = status.get("order", {})

	var card := PanelContainer.new()
	card.name = "boat_detail_card"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style := UiSkin.hi("ur_item_card")
	if style != null:
		card.add_theme_stylebox_override("panel", style)
	else:
		card.add_theme_stylebox_override("panel", P.flat_box(Color("f8f1dc"), P.WELL_EDGE, 4, 5))

	var box := P.column(3)
	card.add_child(box)

	var head := P.row(5)
	var icon: Texture2D = Notebook.item_icon(farm, id)
	if icon != null:
		head.add_child(Notebook._pic(icon, Vector2(24, 24)))
	var words := P.column(1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(P.ink(farm, Loc.content(str(offer.get("name", id))), 12, P.INK, true))

	var price_row := P.row(4)
	var coin := UiSkin.tex("icon_coin")
	if coin != null:
		price_row.add_child(Notebook._pic(coin, Vector2(10, 10)))
	price_row.add_child(P.ink(farm, str(price) if coin != null else "%d G" % price, 10, P.INK))
	var owned := int(farm._quantity(id))
	if owned > 0:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		price_row.add_child(sp)
		price_row.add_child(P.ink(farm, Loc.t("ui.shop.owned", {"count": owned}), 9, P.FADED))
	words.add_child(price_row)
	head.add_child(words)
	box.add_child(head)

	var stock_text := Loc.t("ui.boat.sold_out") if left <= 0 else Loc.t("ui.boat.stock_left", {"left": left, "max": max_stock})
	if bool(offer.get("orderable", false)):
		stock_text += " · " + Loc.t("ui.boat.orderable_hint")
	else:
		stock_text += " · " + Loc.t("ui.boat.order_unavailable")
	var meta_lbl: Label = farm._label(stock_text, 8)
	meta_lbl.add_theme_color_override("font_color", P.FADED if left > 0 else P.RED)
	box.add_child(meta_lbl)

	var max_q := maxi(1, left)
	buy_qty = clampi(buy_qty, 1, max_q)
	var buy_row := P.row(4)
	var less: Button = farm._button("−", _step_buy_qty.bind(farm, -1), 22)
	less.custom_minimum_size = Vector2(22, 22)
	less.disabled = buy_qty <= 1 or left <= 0
	var q_lbl := P.ink(farm, str(buy_qty), 10, P.INK)
	q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q_lbl.custom_minimum_size = Vector2(16, 0)
	var more: Button = farm._button("+", _step_buy_qty.bind(farm, 1), 22)
	more.custom_minimum_size = Vector2(22, 22)
	more.disabled = buy_qty >= max_q or left <= 0
	for part in [less, q_lbl, more]:
		if part is Button and part.disabled:
			part.modulate.a = 0.45
		buy_row.add_child(part)

	var total := price * buy_qty
	var can_buy := is_open and is_near and left > 0 and money >= total
	var buy_btn: Button = farm._button(Loc.t("ui.shop.buy_n", {"count": buy_qty, "total": total}), _do_buy.bind(farm, id, buy_qty))
	buy_btn.name = "boat_buy_btn"
	buy_btn.custom_minimum_size.y = 22
	buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_btn.disabled = not can_buy
	if buy_btn.disabled:
		buy_btn.modulate.a = 0.45
	buy_row.add_child(buy_btn)
	box.add_child(buy_row)

	if bool(offer.get("orderable", false)):
		var quote: Dictionary = offer.get("order_quote", {})
		var ord_row := P.row(4)
		var ord_hint := P.ink(farm, Loc.t("ui.boat.order_price", {
			"price": int(quote.get("total", price)),
			"deposit": int(quote.get("deposit", 0)),
			"balance": int(quote.get("balance", 0)),
		}), 8, P.FADED)
		ord_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ord_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ord_row.add_child(ord_hint)
		var can_jump_order := order.is_empty()
		var ord_btn: Button = farm._button(Loc.t("ui.cmd.trader_order"), _jump_to_order.bind(farm, id), 62)
		ord_btn.name = "boat_go_order_btn"
		ord_btn.custom_minimum_size = Vector2(62, 20)
		ord_btn.disabled = not can_jump_order
		if ord_btn.disabled:
			ord_btn.modulate.a = 0.45
		ord_row.add_child(ord_btn)
		box.add_child(ord_row)

	return card


static func _build_order_tab(farm, status: Dictionary) -> void:
	var order: Dictionary = status.get("order", {})
	var is_open := bool(status.get("open", false))
	var is_near := bool(status.get("near", false))
	var money := int(farm.state.get("money", 0))

	if not order.is_empty():
		var card := PanelContainer.new()
		card.name = "boat_active_order"
		var style := UiSkin.hi("ur_item_card")
		card.add_theme_stylebox_override("panel", style if style != null else P.flat_box(Color("f8f1dc"), P.WELL_EDGE, 4, 8))
		var box := P.column(5)
		card.add_child(box)

		var oid := str(order.get("item", ""))
		var oqty := int(order.get("qty", 1))
		var ototal := int(order.get("total", 0))
		var odep := int(order.get("deposit", 0))
		var obal := int(order.get("balance", 0))
		var ready := bool(order.get("ready", false))
		var visits := int(order.get("visits", 0))

		var top := P.row(8)
		var icon: Texture2D = Notebook.item_icon(farm, oid)
		if icon != null:
			top.add_child(Notebook._pic(icon, Vector2(32, 32)))
		var info := P.column(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(P.ink(farm, "%s ×%d" % [Loc.content(str(order.get("item_name", oid))), oqty], 12, P.INK, true))
		var status_key := "ui.boat.order_pending" if ready else "ui.boat.order_ordered"
		var st_lbl: Label = farm._label(Loc.t(status_key, {
			"item": Loc.content(str(order.get("item_name", oid))),
			"qty": oqty,
			"balance": obal,
		}), 9)
		st_lbl.add_theme_color_override("font_color", P.GREEN if ready else P.FADED)
		info.add_child(st_lbl)
		info.add_child(P.ink(farm, Loc.t("ui.boat.order_price", {
			"price": ototal, "deposit": odep, "balance": obal
		}), 9, P.FADED))
		if visits >= 3:
			info.add_child(P.ink(farm, Loc.t("ui.boat.cal_order_ready"), 9, P.RED))
		top.add_child(info)
		box.add_child(top)

		var btn_row := P.row(8)
		var collect_btn: Button = farm._button(Loc.t("ui.boat.collect_btn", {"balance": obal}), _do_collect.bind(farm))
		collect_btn.name = "boat_collect_btn"
		collect_btn.custom_minimum_size.y = 22
		collect_btn.disabled = not (is_open and is_near and ready and money >= obal)
		if collect_btn.disabled:
			collect_btn.modulate.a = 0.45
		btn_row.add_child(collect_btn)

		var refund := int(odep / 2)
		var cancel_btn: Button = farm._button(Loc.t("ui.boat.cancel_btn", {"refund": refund}), _do_cancel.bind(farm))
		cancel_btn.name = "boat_cancel_btn"
		cancel_btn.custom_minimum_size.y = 22
		cancel_btn.disabled = not (is_open and is_near)
		if cancel_btn.disabled:
			cancel_btn.modulate.a = 0.45
		btn_row.add_child(cancel_btn)
		box.add_child(btn_row)

		farm.modal_body.add_child(card)
		return

	# 无进行中订单：从本趟可订商品里挑选数量预订
	farm.modal_body.add_child(farm._label(Loc.t("ui.boat.order_empty"), 9))
	var orderable: Array = status.get("offers", []).filter(func(o): return bool(o.get("orderable", false)))
	if orderable.is_empty():
		return
	var o_ids: Array = orderable.map(func(o): return str(o.get("item", "")))
	if picked_order_item == "" or not picked_order_item in o_ids:
		picked_order_item = str(orderable[0].get("item", ""))
		order_qty = 1

	var chosen: Dictionary = orderable[0]
	for o in orderable:
		if str(o.get("item", "")) == picked_order_item:
			chosen = o
			break

	var row_box := HBoxContainer.new()
	row_box.add_theme_constant_override("separation", 6)

	var left_col := GridContainer.new()
	left_col.columns = 2
	left_col.add_theme_constant_override("h_separation", 3)
	left_col.add_theme_constant_override("v_separation", 2)
	for o in orderable:
		var oid := str(o.get("item", ""))
		var oname := Loc.content(str(o.get("name", oid)))
		var picked_me := oid == picked_order_item
		var obtn: Button = farm._button("%s(≤%d)" % [oname.left(5), int(o.get("max_stock", 1))], _pick_order_item.bind(farm, oid), 104)
		obtn.name = "boat_ordpick_" + oid
		obtn.tooltip_text = "%s (≤%d)" % [oname, int(o.get("max_stock", 1))]
		obtn.custom_minimum_size = Vector2(104, 21)
		obtn.add_theme_font_size_override("font_size", farm.settings.ui_size(9))
		obtn.toggle_mode = true
		obtn.set_pressed_no_signal(picked_me)
		if picked_me:
			obtn.modulate = Color("fff0be")
		left_col.add_child(obtn)
	row_box.add_child(left_col)

	var right_card := PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var rstyle := UiSkin.hi("ur_item_card")
	right_card.add_theme_stylebox_override("panel", rstyle if rstyle != null else P.flat_box(Color("f8f1dc"), P.WELL_EDGE, 4, 5))
	var rbox := P.column(3)
	right_card.add_child(rbox)

	var cid := str(chosen.get("item", ""))
	var cmax := maxi(1, int(chosen.get("max_stock", 1)))
	var cbuy := int(chosen.get("buy", 0))
	order_qty = clampi(order_qty, 1, cmax)
	var cfg: Dictionary = Config.all()
	var rules: Dictionary = cfg.get("order_rules", {})
	var rnum := int(rules.get("rate_num", 11))
	var rden := maxi(1, int(rules.get("rate_den", 10)))
	var dnum := int(rules.get("deposit_num", 3))
	var dden := maxi(1, int(rules.get("deposit_den", 10)))
	var ototal := int(round(float(cbuy * order_qty * rnum) / float(rden)))
	var odep := int(round(float(ototal * dnum) / float(dden)))
	var obal := ototal - odep

	var rhead := P.row(5)
	var cicon: Texture2D = Notebook.item_icon(farm, cid)
	if cicon != null:
		rhead.add_child(Notebook._pic(cicon, Vector2(24, 24)))
	rhead.add_child(P.ink(farm, Loc.content(str(chosen.get("name", cid))), 12, P.INK, true))
	rbox.add_child(rhead)
	rbox.add_child(farm._label(Loc.t("ui.boat.order_price", {"price": ototal, "deposit": odep, "balance": obal}), 8))

	var act_row := P.row(4)
	var less: Button = farm._button("−", _step_order_qty.bind(farm, -1), 22)
	less.custom_minimum_size = Vector2(22, 22)
	less.disabled = order_qty <= 1
	var qlbl := P.ink(farm, Loc.t("ui.boat.order_qty", {"qty": order_qty}), 9, P.INK)
	var more: Button = farm._button("+", _step_order_qty.bind(farm, 1), 22)
	more.custom_minimum_size = Vector2(22, 22)
	more.disabled = order_qty >= cmax
	for part in [less, qlbl, more]:
		if part is Button and part.disabled:
			part.modulate.a = 0.45
		act_row.add_child(part)

	var can_order := is_open and is_near and money >= odep
	var order_btn: Button = farm._button(Loc.t("ui.boat.order_btn", {"deposit": odep}), _do_order.bind(farm, cid, order_qty))
	order_btn.name = "boat_order_btn"
	order_btn.custom_minimum_size.y = 22
	order_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_btn.disabled = not can_order
	if order_btn.disabled:
		order_btn.modulate.a = 0.45
	act_row.add_child(order_btn)
	rbox.add_child(act_row)

	row_box.add_child(right_card)
	farm.modal_body.add_child(row_box)


static func _pick_offer(farm, item_id: String) -> void:
	if picked_offer != item_id:
		buy_qty = 1
	picked_offer = item_id
	show_shop(farm)


static func _step_buy_qty(farm, delta: int) -> void:
	buy_qty = maxi(1, buy_qty + delta)
	show_shop(farm)


static func _jump_to_order(farm, item_id: String) -> void:
	active_tab = "order"
	picked_order_item = item_id
	order_qty = 1
	show_shop(farm)


static func _pick_order_item(farm, item_id: String) -> void:
	if picked_order_item != item_id:
		order_qty = 1
	picked_order_item = item_id
	show_shop(farm)


static func _step_order_qty(farm, delta: int) -> void:
	order_qty = maxi(1, order_qty + delta)
	show_shop(farm)


static func _do_buy(farm, item_id: String, qty: int) -> void:
	var res: Dictionary = farm._command("trader_buy", {"item_id": item_id, "quantity": qty})
	if res.get("ok", false):
		buy_qty = 1
		farm.tell(Loc.t("ui.boat.buy_ok", {"item": farm._item_name(item_id)}))
		show_shop(farm)


static func _do_order(farm, item_id: String, qty: int) -> void:
	var res: Dictionary = farm._command("trader_order", {"item_id": item_id, "quantity": qty})
	if res.get("ok", false):
		var ord: Dictionary = res.get("result", {})
		farm.tell(Loc.t("ui.boat.order_ok", {
			"item": farm._item_name(item_id),
			"qty": int(ord.get("quantity", qty)),
			"deposit": int(ord.get("deposit", 0)),
		}))
		show_shop(farm)


static func _do_collect(farm) -> void:
	var res: Dictionary = farm._command("trader_collect", {})
	if res.get("ok", false):
		var col: Dictionary = res.get("result", {})
		farm.tell(Loc.t("ui.boat.collect_ok", {
			"item": farm._item_name(str(col.get("item", ""))),
			"qty": int(col.get("quantity", 1)),
			"balance": int(col.get("balance", 0)),
		}))
		show_shop(farm)


static func _do_cancel(farm) -> void:
	var res: Dictionary = farm._command("trader_cancel", {})
	if res.get("ok", false):
		var canc: Dictionary = res.get("result", {})
		farm.tell(Loc.t("ui.boat.cancel_ok", {
			"item": farm._item_name(str(canc.get("item", ""))),
			"refund": int(canc.get("refund", 0)),
		}))
		show_shop(farm)
