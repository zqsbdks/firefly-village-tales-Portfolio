extends SceneTree
## 和村民互动（2026-11-16 用户：“点击村民的话，直接就对话了。送礼的话，就是举着物品跟村民对话。……在村民这个对话的界面上添加一个斗虫的标志”）：
## 对着村民按互动键直接对话、不弹村民面板；手上拿着能送的东西就是送礼，拿着工具照常对话，今天送过了再拿着东西去是对话；
## 贵重的先问一句；村民睡着只在提示栏说一句；对话框右上角斗虫图标的三种状态；有心愿时出标记、内容和选项；
## 对话框里键盘的键（虫箱键邀请斗虫、互动键继续、0.3 秒防连按）；聊天翻出的旧记等对话关了再弹；送礼列表没了。
## 审查后补：古物不论价钱都先问；今天送过了在话下面说一句；商店、节日窗口里“和××说话”只说话，另有“把手上的××给××”；
## 话没出完时按继续先把话出完、选项亮出来；角上的图标跟着面板走；斗虫、分帧命令没完时旧记不弹。
const Map = preload("res://runtime/clear_farm_map.gd")
const Names = preload("res://runtime/item_names.gd")
const FeelRules = preload("res://runtime/rule_tables.gd")
const SessionLib = preload("res://runtime/game_session.gd")

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/npc_talk_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	_stock()
	farm.session.advance_time(240.0, false)  # 到上午 10 点，村民都醒着
	farm._sync_view(true)
	farm._update_npcs()
	var people := _awake(3)
	check(people.size() == 3, "上午 10 点有三个醒着的村民：%d" % people.size())
	if people.size() == 3:
		test_talk_direct(people[0])
		test_gift_held(people[1])
		test_valuable_asks_first(people[2])
		test_asleep(people[0])
		test_wish_in_dialogue(people[2])
	if people.size() == 3: await test_pad(people[2])
	test_duel_states()
	test_no_gift_list()
	test_bottom_box()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm npc talk: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _stock() -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	var slots: Array = doc.state.slots.filter(func(slot): return slot != null)
	slots.append({"id": str(Names.id("芜菁")), "quantity": 5, "quality": 0})
	doc.state.slots = slots
	var candidate = s._ledger()
	candidate.load_json(JSON.stringify(doc))
	s.ledger = candidate
	farm._sync_view(true)


func _awake(n: int) -> Array:
	var out := []
	for c in farm.characters:
		if not c.available or c.get("walking", false) or out.size() >= n: continue
		# 2026-11-22 新稿日程里有人挨着站（如聚会），挑身边 40 像素内没别人的，免得“跟前的村民”认成旁边那位。
		var here := Vector2(c.position[0], c.position[1])
		if farm.characters.any(func(o): return o.id != c.id and str(o.area) == str(c.area) and Vector2(o.position[0], o.position[1]).distance_to(here) < 40.0): continue
		out.append(str(c.id))
	return out


## 站到这位村民跟前（测试摆位，玩家是走过去的）。
func _stand_by(id: String) -> void:
	farm._close_modal()
	var c: Dictionary = farm._character(id)
	farm.session._area = str(c.area)
	var here := Vector2(c.position[0], c.position[1])
	var at := here
	for step in [Vector2(0, 10), Vector2(0, 16), Vector2(10, 0), Vector2(-10, 0), Vector2(0, -10), Vector2(16, 0), Vector2(-16, 0), Vector2(0, -16)]:
		farm.session.set_player_position(here + step)  # 落脚点不能走时会话不认，换一个
		if farm.session.player_position.is_equal_approx(here + step):
			at = here + step
			break
	farm._apply_area()
	farm.player.position = at
	farm.player.facing = (here - at).normalized() if at != here else Vector2.UP
	farm.mouse_target = false
	farm._sync_view(true)
	farm._update_npcs()


func _hold(id: String) -> void:
	farm._hold_item(id)
	farm._sync_held(true)


func _texts(node: Node) -> Array:
	var out := []
	for n in [node] + node.find_children("*", "Label", true, false):
		if n is Label: out.append(str(n.text))
	return out


func _buttons(prefix: String) -> Array:
	return farm.dialogue_buttons().filter(func(n): return str(n.text).begins_with(prefix)) if is_instance_valid(farm.modal) else []  # 2026-11-16 对话框改成下方一条：选项在框上方那一列


## 2026-11-22 界面文字换成新稿：下面几处提示按文本表的现行文字核对，不写死句子。
func test_talk_direct(id: String) -> void:
	_stand_by(id)
	_hold("hoe")
	check(farm._nearby_npc() == id, "站在村民跟前")
	farm.context_action()
	check(farm.modal_kind == "dialogue", "拿着工具对着村民按互动键：直接对话，不弹村民面板（%s）" % farm.modal_kind)
	check(farm._quantity("hoe") == 1, "工具不会被当礼物送掉")
	check(_buttons("交谈").is_empty() and _buttons("送礼").is_empty(), "没有交谈、送礼按钮了")
	# 右上角斗虫图标：开局没修惊蛰宫，是灰的，点了把原因写在话下面，不进切磋面板
	var icon = farm.modal.find_child("duel_invite", true, false)
	check(icon is TextureButton and icon.tooltip_text.contains(preload("res://runtime/localization.gd").t("ui.duel.locked").get_slice("{need}", 1).left(4)) and icon.modulate.a < 1.0, "斗虫图标在、没解锁是灰的、悬停说原因")
	if icon != null:
		icon.pressed.emit()
		check(farm.modal_kind == "dialogue" and farm.modal_body.get_node_or_null("duel_note") != null, "点灰的斗虫图标不进切磋面板，原因写在话下面")
	# 键盘：虫箱键等于点斗虫图标；互动键是“继续”，刚开 0.3 秒内不算
	check(farm._dialogue_key("insects", KEY_K, false) and farm.modal_kind == "dialogue", "对话框里按虫箱键等于点斗虫图标")
	farm._modal_opened_ms = Time.get_ticks_msec()
	check(farm._dialogue_key("interact", KEY_X, false) and farm.modal_kind == "dialogue" and is_instance_valid(farm.modal), "刚开对话 0.3 秒内按互动键不关")
	# 2026-11-22 新稿的初见话有几屏：互动键先翻页，翻到最后一屏再按才关。
	for page in 10:
		if not is_instance_valid(farm.modal) or farm.modal.is_queued_for_deletion(): break
		farm._modal_opened_ms = Time.get_ticks_msec() - 1000
		farm._dialogue_key("interact", KEY_X, false)
	check(not is_instance_valid(farm.modal) or farm.modal.is_queued_for_deletion(), "对话框里按互动键是继续（关掉）")
	farm._close_modal()
	# 聊天翻出的旧记等对话关了再弹
	farm._records_hold = true
	farm._records_later([{"kind": "memory", "who": "测试", "title": "", "text": "一段旧事"}], {}, {})
	farm._records_hold = false
	farm._new_modal("对话", "……", "dialogue", farm._close_modal)
	farm._records_step()
	check(farm.modal_kind == "dialogue" and not is_instance_valid(farm.records_toast), "对话开着时旧记的小纸条不出")
	farm._close_modal()
	farm.match_active = true
	farm._records_step()
	check(not is_instance_valid(farm.records_toast), "斗虫中旧记的小纸条不出")
	farm.match_active = false
	farm._records_step()
	check(is_instance_valid(farm.records_toast) and not is_instance_valid(farm.modal), "对话关了旧记才出小纸条，不弹窗（2026-11-16）")


func test_gift_held(id: String) -> void:
	var turnip := str(Names.id("芜菁"))
	_stand_by(id)
	_hold(turnip)
	check(farm.tool < 0 and farm.session._gift_allowed(turnip), "手上拿着能送的东西")
	var had: int = farm._quantity(turnip)
	# 头顶提示：拿着能送的东西、今天还能送，写“把××送给××”；拿着工具写交谈（2026-11-16 主管：送礼收尾）
	var today: Dictionary = farm.session.gift_today(id)
	check(today.get("ok", false) and today.can and int(today.left) == 2 and str(today.reason) == "", "会话只读查询：今天还能送、这周还剩两次 %s" % str(today))
	check(farm._hand_gift(id) == turnip and farm._world_hint().contains("把芜菁送给") and str(farm._world_cue().get("icon_item", "")) == turnip, "头顶提示写送给：%s" % farm._world_hint())
	_hold("hoe")
	check(farm._hand_gift(id) == "" and farm._world_hint().contains("交谈"), "拿着工具写交谈：%s" % farm._world_hint())
	_hold(turnip)
	farm.context_action()
	check(farm.modal_kind == "dialogue" and farm._quantity(turnip) == had - 1, "举着东西对着村民按互动键就是送礼：少了一个，出回应的话（%s，%d → %d）" % [farm.modal_kind, had, farm._quantity(turnip)])
	check(farm.modal.find_child("duel_invite", true, false) == null, "送礼的回应不带斗虫图标")
	farm._close_modal()
	# 今天送过了：再举着东西去是照常对话，不再送
	farm._sync_view(true)
	var after: Dictionary = farm.session.gift_today(id)
	check(not after.can and str(after.reason) == "gift_daily_limit" and int(after.left) == 1, "送过以后：今天不能再送、这周还剩一次 %s" % str(after))
	check(farm._hand_gift(id) == "" and farm._world_hint().contains("交谈") and not farm._world_cue().has("icon_item"), "今天送过了，头顶提示写回交谈：%s" % farm._world_hint())
	# 手账名册的人物页写今天能不能送礼
	for p in farm.state.characters:
		if str(p.id) == id: p["met"] = true
	farm.show_menu("social")
	farm._book_open_detail(id)
	var line = farm.modal.find_child("person_gift_today", true, false) if is_instance_valid(farm.modal) else null
	check(line != null and _texts(line).any(func(t): return t.contains(preload("res://runtime/localization.gd").t("ui.notebook.person.gift_done_today"))), "名册人物页：今日已经送过礼啦 %s" % str(_texts(line) if line != null else []))
	farm._close_modal()
	farm.context_action()
	check(farm.modal_kind == "dialogue" and farm._quantity(turnip) == had - 1, "今天送过了，再举着东西去是对话，东西不少")
	check(farm.modal.find_child("duel_invite", true, false) != null, "这次是对话（带斗虫图标）")
	var why = farm.modal_body.get_node_or_null("talk_note")
	check(why != null and farm.modal_body.get_child(0) == why and str(why.text).length() > 2, "今天送过了：话下面第一行说为什么没送")
	farm._close_modal()
	# 商店、节日窗口里的按钮：“和××说话”只说话；手上拿着给得出去的东西另有一颗
	var rows: Array = farm._npc_buttons(id)
	check(rows.size() == 2 and str(rows[0][0]).begins_with("和") and str(rows[1][0]).begins_with(preload("res://runtime/localization.gd").t("ui.npc.give_held_btn").get_slice("{item}", 0) + "芜菁"), "拿着芜菁：两颗按钮 %s" % str(rows.map(func(r): return r[0])))
	farm.show_npc(id, true)
	check(farm.modal_kind == "dialogue" and farm._quantity(turnip) == had - 1 and farm.modal_body.get_node_or_null("talk_note") == null, "“和××说话”只说话，不送东西")
	farm._close_modal()
	_hold("hoe")
	check(farm._npc_buttons(id).size() == 1, "拿着工具：只有“和××说话”")
	check(not farm._has_commitment(), "开局没有婚约")


func test_valuable_asks_first(id: String) -> void:
	var turnip := str(Names.id("芜菁"))
	check(not farm._gift_needs_confirm(turnip), "普通东西不问")
	check(farm._gift_needs_confirm("relic_01_1"), "古物不论价钱都先问（物品的 cls 是 relic）")
	# 木材、石头、纤维这类基础材料先问一句（规则在 control_feel.json 的 gift_confirm.disliked）
	for plain in ["wood", "stone", "fiber", "copper_ore", "hay"]:
		check(farm._gift_confirm_reason(plain) == "disliked", "%s 送之前先问一句" % plain)
	check(farm._gift_confirm_reason(turnip) == "" and farm._gift_confirm_reason("relic_01_1") == "valuable", "作物不问，古物算贵重")
	var rule: Dictionary = FeelRules.control_feel().get("gift_confirm", {})
	var keep = rule.get("min_price", 500)
	rule["min_price"] = 1  # 把门槛降到 1，芜菁就算“贵重”
	check(farm._gift_needs_confirm(turnip), "单价过了门槛算贵重")
	_stand_by(id)
	_hold(turnip)
	var had: int = farm._quantity(turnip)
	# 柜台附近按 E 会开店。点村民本人，走举物送礼的交互入口。
	var at: Array = farm._character(id).position
	farm.mouse_screen_position = farm.get_global_transform_with_canvas() * Vector2(at[0], at[1])
	farm.mouse_target = true
	farm.context_action()
	check(farm.modal_kind == "confirm" and farm._quantity(turnip) == had, "贵重的东西先问一句，没点确认前不送")
	var yes = farm.modal.find_child("ConfirmYes", true, false) if is_instance_valid(farm.modal) else null
	if yes != null: yes.pressed.emit()
	check(farm.modal_kind == "dialogue" and farm._quantity(turnip) == had - 1, "点了确认才送出去")
	rule["min_price"] = keep
	farm._close_modal()


func test_asleep(id: String) -> void:
	_stand_by(id)
	_hold("hoe")
	var c: Dictionary = farm._character(id)
	var was = [c.available, c.get("asleep", false)]
	c["available"] = false
	c["asleep"] = true
	farm.message = ""
	farm.show_npc(id)
	check(not is_instance_valid(farm.modal) and str(farm.message).contains("睡着了"), "村民睡着：不弹窗，提示栏说一句（%s）" % farm.message)
	c["asleep"] = false
	farm.show_npc(id)
	check(not is_instance_valid(farm.modal) and str(farm.message).contains(preload("res://runtime/localization.gd").t("ui.npc.unavailable").get_slice("{name}", 1).left(4)), "村民不方便：不弹窗，提示栏说一句")
	c["available"] = was[0]
	c["asleep"] = was[1]


func test_wish_in_dialogue(id: String) -> void:
	# 把好感放到 1 心：第一个心愿开了
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game.social.npcs[id]["points"] = 100  # 1 心的心愿没完成前好感封在 100
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "好感状态放好")
	s.ledger = candidate
	farm._sync_view(true)
	var wish: Dictionary = farm._open_wish(id)
	check(not wish.is_empty(), "1 心的心愿开了")
	if wish.is_empty(): return
	_stand_by(id)
	_hold("hoe")
	farm._show_dialogue(id, {"text": "……", "gain": 0}, true)
	var labels = farm.modal_body.get_children().filter(func(n): return n is Label).map(func(n): return str(n.text))
	check(labels.any(func(t): return t.contains("心心愿：")), "对话里写着心愿内容：%s" % str(labels))
	check(farm.modal.find_child("wish_mark", true, false) != null, "有进行中的心愿：对话框上有小标记")
	var kind: String = farm._wish_kind(id, int(wish.star))
	var rows: Array = farm._wish_rows(id, farm._character(id), wish)
	check(rows.any(func(r): return str(r[0]) == "button"), "%s 类心愿在对话里有选项" % kind)
	farm._close_modal()


## 手柄：第一下确认只把焦点落在“继续”上（连按不会按到话下面的选项），再按才关；背包键等于点斗虫图标。
func test_pad(id: String) -> void:
	_stand_by(id)
	_hold("hoe")
	farm._show_dialogue(id, {"text": "……", "gain": 0}, true)
	check(not _buttons("").is_empty(), "这位村民的对话下面有选项（心愿）")
	farm._modal_opened_ms -= 1000
	farm._pad_action("interact", true)
	farm._pad_action("interact", false)
	var focus = farm.FocusNav.current(farm.modal)
	check(focus != null and str(focus.name) == "ModalLeave", "手柄第一下确认：焦点落在“继续”上，不落在选项上")
	check(not farm.FocusNav.focusables(farm.modal).any(func(n): return str(n.name) == "wish_mark"), "心愿标记只是看的，焦点不落上去")
	check(farm.FocusNav.focusables(farm.modal).any(func(n): return str(n.name) == "duel_invite"), "斗虫图标能用方向键挪到")
	farm.binds.set_device("pad")
	check(farm._duel_key_hint().contains(preload("res://runtime/localization.gd").t("ui.duel.hint_key").get_slice("{key}", 1).strip_edges().left(3)), "手柄的邀请斗虫提示：%s" % farm._duel_key_hint())
	farm._pad_action("inventory", true)
	farm._pad_action("inventory", false)
	var note = farm.modal_body.get_node_or_null("duel_note")
	check(farm.modal_kind == "dialogue" and note != null and farm.modal_body.get_child(0) == note, "手柄背包键等于点斗虫图标（没解锁：原因写在话下面第一行）")
	# 角上的图标跟着面板走（开窗动画、收回面板）
	var icon = farm.modal.find_child("duel_invite", true, false)
	farm.modal_panel.scale = Vector2.ONE
	farm.modal_panel.modulate.a = 0.5
	farm.modal_panel.position.y += 12.0
	farm._fit_modal_panel()
	check(icon.position.is_equal_approx(farm.modal_panel.position + Vector2(24.0, 4.0)), "斗虫图标跟着面板走：%s" % str(icon.position - farm.modal_panel.position))
	check(icon.modulate.a < 0.5, "面板淡入时图标一起淡入（没解锁的图标本来就半灰）：%.2f" % icon.modulate.a)
	farm.modal_panel.position.y -= 12.0
	farm.modal_panel.modulate.a = 1.0
	# 话还在逐字出、选项没亮出来：按继续先把话出完，再按才关（无头模式不逐字，这里摆一个在跑的补间）
	var hidden: Array = _buttons("")
	for n in hidden: n.visible = false
	farm._dialogue_late = hidden
	farm._dialogue_typing = farm.create_tween()
	farm._dialogue_typing.tween_interval(30.0)
	farm._cancel_modal()
	check(is_instance_valid(farm.modal) and farm.modal_kind == "dialogue" and hidden.all(func(n): return n.visible), "话没出完时按继续：不关，先把选项亮出来")
	farm._pad_action("interact", true)
	farm._pad_action("interact", false)
	await process_frame
	check(not is_instance_valid(farm.modal) or farm.modal.is_queued_for_deletion(), "焦点在“继续”上再按确认：关掉")
	farm.binds.set_device("keyboard")
	farm._close_modal()


func test_duel_states() -> void:
	check(farm._duel_state_of({}, {}, "某人").is_empty(), "不斗虫的人不出图标")
	var locked: Dictionary = farm._duel_state_of({"done": false}, {"open": false, "need": "参道"}, "某人")
	check(not locked.can and str(locked.tip).contains("参道"), "没解锁：灰的，说要修好哪里")
	var used: Dictionary = farm._duel_state_of({"done": true}, {"open": true}, "某人")
	check(not used.can and (str(used.tip).contains(preload("res://runtime/localization.gd").t("ui.duel.done").get_slice("{name}", 1).left(4)) or str(used.tip).contains(preload("res://runtime/localization.gd").t("ui.duel.done_this_week").get_slice("{name}", 1).left(4))), "这周斗过：灰的，说下周再来")
	var open: Dictionary = farm._duel_state_of({"done": false}, {"open": true}, "某人")
	check(open.can and str(open.tip).begins_with("邀请某人斗虫"), "能斗：亮的，提示邀请斗虫")
	# 没解锁时直接调切磋面板也进不去
	var id: String = str(farm.characters[0].id)
	farm._close_modal()
	farm.show_duel(id)
	check(not is_instance_valid(farm.modal) or farm.modal_kind != "duel", "没解锁进不了切磋面板")
	farm._close_modal()
	# 解锁后是图形面板（2026-11-16）：立绘名牌和三枚小签、本周条件签、出场格
	var duelist := ""
	for c in farm.characters:
		if not farm.session.duel_status(str(c.id)).is_empty(): duelist = str(c.id); break
	if duelist != "":
		SessionLib.unlock_all = true
		farm.show_duel(duelist)
		var parts := ["DuelHeader", "DuelTier", "DuelPrize", "DuelTeam", "DuelRules", "RuleCount", "DuelSlots"]
		check(farm.modal_kind == "duel" and parts.all(func(n): return farm.modal.find_child(n, true, false) != null), "切磋面板是图形的：%s" % str(parts.filter(func(n): return is_instance_valid(farm.modal) and farm.modal.find_child(n, true, false) == null)))
		SessionLib.unlock_all = false
		farm._close_modal()


func test_no_gift_list() -> void:
	check(not farm.has_method("show_gifts") and not farm.has_method("_wish_actions"), "送礼列表和面板上的心愿按钮都没了")
	check(farm.has_method("_npc_options") and farm.has_method("_dialogue_extras"), "对话后的选项在")


## 对话框贴在屏幕下方（2026-11-16 用户：原来的窗口太大、快占满屏幕）：宽约八成、居中、高不超过三分之一；
## 长话三行一页，按“继续”先翻页、最后一页才关；话后的选项在框上方一列；减少动态效果时整句直接出。
func test_bottom_box() -> void:
	var who: String = str(farm.characters[0].id)
	var long_text := "".join(range(12).map(func(i): return "这是一句比较长的话，用来看对话框会不会分页。"))
	farm._show_dialogue(who, {"text": long_text, "gain": 20}, true)
	var p: Control = farm.modal_panel
	check(p.size.y <= 120.5 and absf(p.get_meta("design_size").y - p.size.y) < 0.5 and farm.DIALOGUE_BOX.position.y + p.size.y <= 360.0, "对话框贴在下方、高不超过三分之一：%s %s" % [str(p.position), str(p.size)])
	check(absf(p.size.x - 512.0) < 1.0 and absf(p.position.x + p.size.x / 2.0 - 320.0) < 1.0, "宽约屏幕八成、居中")
	check(farm.modal.find_child("DialoguePortrait", true, false) != null and farm.modal.find_child("DialogueName", true, false) != null, "有头像、名字牌")
	check(farm._dialogue_pages.size() > 1 and str(farm.modal_text.text).count("
") <= 2, "长话三行一页：%d 页" % farm._dialogue_pages.size())
	var pages: int = farm._dialogue_pages.size()
	for i in pages - 1:
		farm._cancel_modal()
		check(is_instance_valid(farm.modal) and farm._dialogue_page == i + 1, "按继续翻到第 %d 页，不关" % (i + 2))
	farm._cancel_modal()
	check(not is_instance_valid(farm.modal) or farm.modal.is_queued_for_deletion(), "最后一页再按继续才关")
	# 话后的选项在框上方一列
	farm._show_dialogue(who, {"text": "……", "gain": 0}, true)
	var choices = farm.dialogue_choices
	if not farm.dialogue_buttons().filter(func(b): return choices.is_ancestor_of(b)).is_empty():
		farm._fit_modal_panel()
		check(choices.position.y + choices.size.y <= farm.modal_panel.position.y, "话后的选项在框上方")
	var leave = farm.modal.find_child("ModalLeave", true, false)
	check(leave != null and leave.position.y > farm.modal_panel.position.y + 60.0, "“继续”的小箭头在框右下角")
	farm._close_modal()
	# 减少动态效果：整句直接出
	var keep = farm.UiMotion.reduced
	farm.UiMotion.reduced = true
	var label := Label.new()
	label.text = "一句话"
	check(farm._type_out(label) == null, "减少动态效果时不逐字出")
	label.free()
	farm.UiMotion.reduced = keep
