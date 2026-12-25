extends RefCounted
## 广场告示板和手账委托页（2026-11-16 界面图形化，样张 reports/ui_text_audit_20261116/samples/01_委托板.png）。
## 一张委托一张便签：委托人头像、期限沙漏、要的东西（图标、数量、进度条）、报酬铜钱；接下的盖章。
## 季节大订单是底下一条长卡：每样东西一格（点一格交手上有的），右边奖励图标。
## 只换表现：接取、交付、领奖还是原来的命令（quest_accept、order_deliver、quest_deliver、quest_claim），规则和数值不动。

const P = preload("res://ui/clear_farm/paper_cards.gd")
const Loc = preload("res://runtime/localization.gd")
const GameConfig = preload("res://runtime/game_config.gd")
const Village = preload("res://runtime/villagers.gd")

const NOTE_SIZE := Vector2(142, 118)
const SEASON_ICONS := {"spring": "ur_ic_spring", "summer": "ur_ic_summer", "autumn": "ur_ic_autumn", "winter": "ur_ic_winter"}


## 告示板委托用运行编号查名册，练习委托没有委托人。
static func client_of(quest_id: String) -> String:
	var npc := str(GameConfig.board_quests().get(quest_id, {}).get("npc", ""))
	return Village.name_of(npc)


static func reward_of(quest_id: String) -> Dictionary:
	var q: Dictionary = GameConfig.progression_readonly().get("rules", {}).get("quests", {}).get(quest_id, {})
	return q.get("reward", {})


static func _days_text(days: int) -> String:
	return Loc.wrap("ui.board.today", "今天") if days <= 0 else Loc.wrap("ui.board.days", "{n} 天", {"n": days})


## 一张便签的内容：头像和名字、期限、要的东西、报酬。needs 是 {物品: 要几个}，have 是 {物品: 已有/已交几个}。
static func _note_body(farm, who: String, days: int, needs: Dictionary, have: Dictionary, reward: Dictionary) -> Control:
	var margin := MarginContainer.new()
	for side in ["left", "right"]: margin.add_theme_constant_override("margin_" + side, 9)
	margin.add_theme_constant_override("margin_top", 15)  # 便签图顶上自带一条胶带
	margin.add_theme_constant_override("margin_bottom", 4)
	var col := P.column(3)
	margin.add_child(col)
	var top := P.row(4)
	top.add_child(P.avatar(farm, who, 22.0) if who != "" else P.ui_pic("ur_act_order", Vector2(22, 22)))
	var who_col := P.column(0)
	who_col.add_child(P.ink(farm, Loc.content(who) if who != "" else Loc.wrap("ui.board.villager", "村里"), 10, P.INK, true))
	var when := P.row(2)
	when.add_child(P.ui_pic("ur_ic_time", Vector2(10, 10)))
	when.add_child(P.ink(farm, _days_text(days), 8, P.RED if days <= 0 else P.FADED))
	who_col.add_child(when)
	top.add_child(who_col)
	col.add_child(top)
	for item in needs:
		var n := int(needs[item])
		var got := mini(n, int(have.get(item, 0)))
		var line := P.row(5)
		line.add_child(P.pic(P.Notebook.item_icon(farm, str(item)), Vector2(30, 30)))
		var right := P.column(1)
		right.add_child(P.ink(farm, "×%d" % n, 13, P.INK, true))
		right.add_child(P.bar(float(got) / maxf(1.0, float(n)), 56, P.GREEN))
		right.add_child(P.ink(farm, "%d / %d" % [got, n], 8, P.GREEN if got >= n else P.FADED))
		line.add_child(right)
		col.add_child(P.well(line, P.WELL, P.WELL_EDGE, 3))
	var pay := P.row(6)
	if int(reward.get("money", 0)) > 0: pay.add_child(P.money(farm, int(reward.money), 10))
	for item in reward.get("items", {}): pay.add_child(P.item_chip(farm, str(item), "×%d" % int(reward.items[item]), 14.0))
	col.add_child(pay)
	return margin


static func _note(farm, index: int, body: Control, callback: Callable, tip: String) -> Button:
	var note := P.card("ur_note", NOTE_SIZE, callback, body)
	note.tooltip_text = tip
	note.rotation = deg_to_rad([-1.2, 0.9, -0.5][index % 3])
	return note


static func _pins(farm, taken: int) -> HBoxContainer:
	var pins := P.row(1)
	pins.name = "board_pins"
	pins.tooltip_text = Loc.wrap("ui.board.pins", "已接 {n} / 3", {"n": taken})
	pins.mouse_filter = Control.MOUSE_FILTER_PASS
	for i in 3: pins.add_child(P.ui_pic("ur_ic_pin", Vector2(12, 12), Color.WHITE if i < taken else Color(1, 1, 1, 0.3)))
	return pins


static func _active_commissions(farm) -> Array:
	return farm.state.get("progression", {}).get("quests", []).filter(func(q): return not q.claimed and not q.expired)


## 一块软木板底，三张便签横排。
static func _cork(notes: Array) -> PanelContainer:
	var cork := PanelContainer.new()
	cork.name = "board_cork"
	var s := P.flat_box(Color("c79a62"), Color("8a6034"), 4, 6)
	s.content_margin_top = 8
	cork.add_theme_stylebox_override("panel", s)
	var line := P.row(10)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for n in notes: line.add_child(n)
	cork.add_child(line)
	return cork


# ---------------------------------------------------------------- 广场告示板
static func show_board(farm) -> void:
	var order: Dictionary = farm.session.season_order_status()
	farm._new_modal(Loc.wrap("ui.board.title", "广场告示板"), Loc.wrap("ui.board.hint", "轻点纸签撕下委托；按 {key:journal} 翻开委托页交差。至多同时攒 3 张，加急的得当天交完。"), "season_order", farm._close_modal)
	var head := P.row(4)
	head.alignment = BoxContainer.ALIGNMENT_END
	head.add_child(_pins(farm, _active_commissions(farm).size()))
	farm.modal_body.add_child(head)
	var notes := []
	var board: Array = farm.state.get("board", [])
	for i in board.size():
		var request: Dictionary = board[i]
		var have := {}
		for item in request.needs: have[item] = farm._quantity(str(item))
		var body := _note_body(farm, client_of(str(request.id)), 0 if request.get("rush", false) else int(request.get("days", 3)), request.needs, have, request.reward)
		var note := _note(farm, i, body, farm._take_board.bind(str(request.id)) if not request.taken else Callable(), "%s\n%s" % [str(request.title), str(request.description)])
		note.name = "board_note_%d" % i
		if request.taken:
			note.disabled = false  # 盖了章的照样能悬停看说明，只是点了不接
			note.pressed.connect(func(): farm.tell(Loc.wrap("ui.board.taken", "这张早就接下了呀，按 {key:journal} 打开簿子去交货。")))
			P.stamp_on(note, "ur_stamp_done", 32, Vector2(-1, -1), -14)
		elif request.get("rush", false): P.stamp_on(note, "ur_stamp_rare", 32, Vector2(-1, -1), 12)
		notes.append(note)
	if notes.is_empty(): farm.modal_body.add_child(farm._label(Loc.wrap("ui.board.empty", "今儿板上干干净净，没贴委托。"), 11))
	else: farm.modal_body.add_child(_cork(notes))
	if not order.is_empty(): farm.modal_body.add_child(_order_strip(farm, order))


## 季节大订单：委托人头像＋季节图标，每样东西一格（点一下交手上有的），右边奖励。
static func _order_strip(farm, order: Dictionary) -> PanelContainer:
	var strip := PanelContainer.new()
	strip.name = "season_order_strip"
	strip.add_theme_stylebox_override("panel", P.skin("ur_card"))
	strip.tooltip_text = "%s · %s" % [str(order.get("name", "")), str(order.get("client", ""))]
	var line := P.row(6)
	strip.add_child(line)
	var who := P.column(2)
	who.add_child(P.avatar(farm, str(order.get("client", "")), 30.0))
	var season := str(order.get("key", "")).get_slice(":", 1)
	var tag := P.row(2)
	tag.add_child(P.ui_pic(SEASON_ICONS.get(season, "ur_ic_spring"), Vector2(11, 11)))
	tag.add_child(P.ink(farm, Loc.wrap("ui.board.season_order", "季节大订单"), 8, P.FADED))
	who.add_child(tag)
	line.add_child(who)
	var done: bool = order.get("completed", false)
	for item in order.get("items", []):
		var need := int(item.required)
		var got := int(item.delivered)
		var left := need - got
		var amount := mini(left, int(item.owned))
		var body := P.column(2)
		var top := P.row(4)
		top.add_child(P.pic(P.Notebook.item_icon(farm, str(item.id)), Vector2(26, 26)))
		var nums := P.column(0)
		nums.add_child(P.ink(farm, "%d/%d" % [got, need], 11, P.GREEN if left <= 0 else P.INK, true))
		nums.add_child(P.ink(farm, "+%d" % amount if amount > 0 and not done else "", 8, P.GREEN))
		top.add_child(nums)
		body.add_child(top)
		body.add_child(P.bar(float(got) / maxf(1.0, float(need)), 62, P.GREEN))
		var margin := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 4)
		margin.add_child(body)
		var cell := P.card("ur_slot", Vector2(84, 54), farm._deliver_order.bind(str(item.id), maxi(1, amount)) if left > 0 and amount > 0 and not done else Callable(), margin)
		cell.name = "order_" + str(item.id)
		cell.tooltip_text = "%s %d / %d" % [str(item.name), got, need]
		if left <= 0:
			cell.disabled = true
			P.stamp_on(cell, "ur_stamp_done", 20, Vector2(54, 22), 14)
		line.add_child(cell)
	var reward := P.column(2)
	reward.name = "order_reward"
	reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward.alignment = BoxContainer.ALIGNMENT_CENTER
	var r: Dictionary = order.get("reward", {})
	if int(r.get("money", 0)) > 0: reward.add_child(P.money(farm, int(r.money), 10))
	var gifts := P.row(2)
	for item in r.get("items", []): gifts.add_child(P.item_chip(farm, str(item.id), "×%d" % int(item.quantity), 16.0))
	if gifts.get_child_count() > 0:
		reward.add_child(gifts)
	else:
		gifts.queue_free()
	if int(order.get("stamina", 0)) > 0:
		var st := P.row(2)
		st.add_child(P.ui_pic("icon_stamina", Vector2(12, 12)))
		st.add_child(P.ink(farm, "+%d" % int(order.stamina), 10, P.GREEN, true))
		reward.add_child(st)
	line.add_child(reward)
	if done:
		strip.tooltip_text += "\n" + Loc.wrap("ui.board.order_done", "这季大单圆满清点完咯，多谢帮衬！")
		P.stamp_on(strip, "ur_stamp_done", 40, Vector2(-1, -1), -10)
	return strip


# ---------------------------------------------------------------- 手账委托页（按委托键打开）
static func show_board_journal(farm) -> void:
	var progression: Dictionary = farm.state.get("progression", {})
	farm._new_modal(Loc.wrap("ui.journal.title", "手记 · 委托"), Loc.wrap("ui.journal.hint", "点中便签把带在身上的货清点交上；交齐后再点一记就能收下报酬。委托有日子限制。"), "journal", farm._close_modal)
	var head := P.row(6)
	var skills: Button = farm._button(Loc.wrap("ui.journal.skills", "技能与图鉴"), farm.show_records)
	skills.name = "journal_skills"
	skills.icon = P.UiSkin.tex("icon_skills")
	skills.expand_icon = false
	skills.add_theme_constant_override("icon_max_width", 14)
	skills.custom_minimum_size.x = maxf(skills.custom_minimum_size.x, 96.0)
	head.add_child(skills)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var active := _active_commissions(farm)
	head.add_child(_pins(farm, active.filter(func(q): return str(q.quest_id).begins_with("board_")).size()))
	farm.modal_body.add_child(head)
	var notes := []
	var day := int(farm.state.get("day", 1))
	for quest in active:
		var have := {}
		var can_give := false
		for item in quest.needs:
			have[item] = int(quest.delivered.get(item, 0))
			if int(quest.needs[item]) - have[item] > 0 and farm._quantity(str(item)) > 0: can_give = true
		var body := _note_body(farm, client_of(str(quest.quest_id)), int(quest.deadline) - day, quest.needs, have, reward_of(str(quest.quest_id)))
		var act := Callable()
		if quest.can_claim: act = _claim.bind(farm, str(quest.instance_id))
		elif can_give: act = _deliver.bind(farm, quest)
		var note := _note(farm, notes.size(), body, act, str(quest.title))
		note.name = "quest_note_%d" % notes.size()
		if quest.can_claim: P.stamp_on(note, "ur_stamp_paid", 32, Vector2(-1, -1), -10, true)
		elif can_give: P.stamp_on(note, "ur_act_ship", 20, Vector2(-1, -1), 0)
		notes.append(note)
	for quest in progression.get("available_quests", []):
		var body := _note_body(farm, client_of(str(quest.id)), int(quest.days), quest.needs, {}, quest.get("reward", {}))
		var note := _note(farm, notes.size(), body, _accept.bind(farm, str(quest.id)) if quest.can_accept else Callable(), "%s\n%s" % [str(quest.title), str(quest.description)])
		note.name = "quest_offer_%d" % notes.size()
		notes.append(note)
	if notes.is_empty():
		farm.modal_body.add_child(farm._label(Loc.wrap("ui.journal.empty", "眼下还没接啥委托呢。去村广场告示板瞅一眼今日有没有差事吧。"), 11))
		return
	# 三张一排；多了往下排，滚动区滚
	for start in range(0, notes.size(), 3): farm.modal_body.add_child(_cork(notes.slice(start, start + 3)))


static func _deliver(farm, quest: Dictionary) -> void:
	for item in quest.needs:
		var amount := mini(int(quest.needs[item]) - int(quest.delivered.get(item, 0)), farm._quantity(str(item)))
		if amount > 0: farm._command("quest_deliver", {"instance_id": str(quest.instance_id), "item_id": str(item), "quantity": amount})
	show_board_journal(farm)


static func _claim(farm, instance_id: String) -> void:
	farm._command("quest_claim", {"instance_id": instance_id})
	show_board_journal(farm)


static func _accept(farm, quest_id: String) -> void:
	farm._command("quest_accept", {"quest_id": quest_id})
	show_board_journal(farm)
