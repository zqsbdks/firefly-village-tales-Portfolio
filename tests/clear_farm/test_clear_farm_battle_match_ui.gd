extends "res://tests/clear_farm/test_clear_farm_battle_ai.gd"
## 对战流程接进新斗虫画面（2026-11-10）：农场里开练习赛→画面里派虫（暗选打法）→开打前引草→开打→最后一击、回放、战报→继续收场；
## 跳过时不放回放，直接收场并弹战后小结。全程走 farm.gd 的真实接线和会话命令。
const ShowScript = preload("res://ui/battle/battle_show.gd")

class MatchFarm extends "res://ui/clear_farm/farm.gd":
	pass

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("match_ui")

func match_ui() -> void:
	seed(20261110)
	var farm = MatchFarm.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	root.add_child(farm)
	farm.set_process(false)
	farm.save_root = "user://battle_match_ui/"
	check(farm.start_new_game().get("ok", false), "新局")
	check(StartKit.give_old(farm.session), "补回老开局的捕虫网（2026-11-12 起开局不给）")
	var bug = one_insect(farm.session)
	check(bug != "", "抓到一只成虫")
	if bug == "":
		_done(farm); return
	farm._sync_view()
	farm.focused = true
	farm._close_modal()
	# 一、正常看完：派虫、引草、开打、战报、继续。
	farm.start_match("practice")
	var show = farm.battle_canvas
	check(show is ShowScript and farm.battle_id == "match" and show.phase == "dispatch", "开练习赛进新画面的派虫")
	check(show.fx.counts.has("lots"), "开局抽签有特效")
	check(show.dispatch_info.get("cards", []).any(func(c): return str(c.id) == bug), "派虫卡片里有这只虫")
	# 2026-11-16：开局抽签是一段小演出，虫卡上有头像、类别、系、体型；键盘、手柄的方向和确认经 farm 转给画面。
	var mine_card: Dictionary = show.dispatch_info.cards.filter(func(c): return str(c.id) == bug)[0]
	check(str(mine_card.get("rig", "")) != "" and mine_card.has("family") and str(mine_card.get("element", "")) != "" and float(mine_card.get("size", 0.0)) > 0.0, "虫卡拿到骨架、类别、系、体型 " + str(mine_card.keys()))
	check(show.lots.active() and farm._battle_nav("interact") and not show.lots.active() and show._pick == "", "抽签的演出放着时按互动键是跳过")
	check(farm._battle_nav("move_right") and show._pick == bug, "方向键选虫")
	check(farm._battle_nav("", KEY_ENTER), "回车派上台")
	check(show.phase == "prefight" and farm.session.battle_arena != null and farm.battle_id != "match", "派上场后进开打前，斗盆建好")
	# 2026-11-11 修：开场名牌写等级（原来没传给画面，名牌只有名字和系）。
	check(int(show.content_visuals.get("levels", {}).get(bug, 0)) == int(farm._insect_entry(bug).get("level", -1)) and int(farm._insect_entry(bug).get("level", 0)) > 0, "开场名牌拿到我方虫的等级")
	show._on_button("grass")
	check(int(farm.session.battle_arena.snapshot().actors[0].grass_left) == 1, "画面上的引草按钮走会话命令（提斗志用掉一次）")
	show._on_button("fight")
	check(show.phase == "fight", "点开打")
	for frame in 4000:
		farm._advance_battle(0.1)
		show._process(0.1)
		if show.phase == "report": break
	check(show.phase == "report" and farm.battle_pair_done and farm.session.battle_arena == null, "打完马上结算，画面放完回放出战报")
	check(show._buttons.continue.visible and show._buttons.continue.text == "结束" and not show._report.is_empty(), "一只对一只打完整场结束，战报有内容")
	var ended := int(show._winner) # 0 我方赢、1 对方赢、其余平局
	show._on_button("continue")
	check(farm.battle_id.is_empty() and not is_instance_valid(farm.battle_overlay) and not farm.match_active, "点结束收起斗虫画面")
	# 2026-11-16 修：练习赛输了也提示“练习胜利”。真打完的这一场，提示要和结果对得上。
	var said := "练习胜利！" if ended == 0 else ("练手赛吃个闷亏，改天调稳阵脚再来。" if ended == 1 else "平局。")
	check(str(farm.message).begins_with(said) or (ended == 0 and "升到了" in str(farm.message)), "练习赛打完的提示和结果对得上（胜方 %d）：%s" % [ended, str(farm.message)])
	# 二、跳过：直接收场，弹战后小结。
	farm.start_match("practice")
	show = farm.battle_canvas
	if show is ShowScript and show.phase == "dispatch":
		# 手柄（2026-11-16）：确认键跳过抽签，方向键选虫，再按确认派上台。
		farm._pad_action("interact", true)
		farm._pad_action("move_right", true)
		check(not show.lots.active() and show._pick == bug, "手柄的确认键跳过抽签、方向键选虫")
		farm._pad_action("interact", true)
		check(show.phase == "prefight", "手柄的确认键派上台")
		show._on_button("fight")
		show._on_button("skip")
		for frame in 4000:
			if farm.battle_id.is_empty(): break
			farm._advance_battle(0.1)
		check(farm.battle_id.is_empty() and farm.modal_kind == "battle_report", "跳过直接收场，弹战后小结")
	else: check(false, "第二场练习赛开得起来")
	practice_result_text(farm, bug)
	await first_bout_coach(farm, bug)
	cup_menu(farm)
	_done(farm)


## 第一次斗虫的短教程（2026-11-16）：这个存档第一次开打时出，开始就记进存档；第二场不再出；提示关了不出。
func first_bout_coach(farm, bug: String) -> void:
	farm.battle_coach_on = true
	farm.guide.enabled = true
	farm.guide.seen.erase("battle_first")
	farm.start_match("practice")
	var show = farm.battle_canvas
	check(show is ShowScript and show.coach_pending, "这个存档还没看过：这一场要出教程")
	farm._battle_nav("interact")
	farm._battle_nav("move_right")
	farm._battle_nav("", KEY_ENTER)
	check(show.phase == "prefight" and not show.coach.active(), "派虫、开打前不出")
	farm._battle_nav("", KEY_ENTER)
	check(show.phase == "fight" and show.coach.active() and farm.guide.seen.has("battle_first"), "开打：教程出来，记成看过了")
	check(farm._guide_pending.has(["tip", "battle_first"]), "看过的记进存档（下一条命令时写进去）")
	var ticks: int = int(farm.session.battle_arena.snapshot().ticks)
	for k in 20:
		farm._advance_battle(0.1)
		show._process(0.1)
	check(int(farm.session.battle_arena.snapshot().ticks) == ticks, "教程开着时对局一点没走")
	for k in 6: farm._battle_nav("", KEY_ENTER)
	check(not show.coach.active(), "按确认键一条条看完")
	for k in 3:
		farm._advance_battle(0.1)
		show._process(0.1)
	check(int(farm.session.battle_arena.snapshot().ticks) > ticks, "看完对局接着走")
	show._on_button("concede")
	farm._concede_match()
	for k in 30:
		if farm.battle_id.is_empty(): break
		show._process(0.1)
		if show.phase == "report": show._on_button("continue")
		await process_frame
	farm._close_modal()
	farm.start_match("practice")
	check(farm.battle_canvas is ShowScript and not farm.battle_canvas.coach_pending, "第二场不再出")
	farm._battle_nav("interact")
	farm._battle_nav("move_right")
	farm._battle_nav("", KEY_ENTER)
	farm._battle_nav("", KEY_ENTER)
	check(not farm.battle_canvas.coach.active(), "第二场开打没有教程")
	farm._concede_match()
	for k in 30:
		if farm.battle_id.is_empty(): break
		farm.battle_canvas._process(0.1)
		if farm.battle_canvas.phase == "report": farm.battle_canvas._on_button("continue")
		await process_frame
	farm._close_modal()
	farm.battle_coach_on = false

## 练习赛的结果提示（2026-11-16 修：对手编号不止 practice_rival 一种，输了也写“练习胜利”）：赢、输、平三种各说各的；
## 整场结算带 match_result 时按它算，没有时看赢的是不是自己的虫。
func practice_result_text(farm, bug: String) -> void:
	for row in [
		[{"winner": bug}, "练习胜利！", "赢的是自己的虫"],
		[{"winner": "practice_rival"}, "练手赛吃个闷亏，改天调稳阵脚再来。", "赢的是练习对手"],
		[{"winner": "wild:rival:7"}, "练手赛吃个闷亏，改天调稳阵脚再来。", "赢的是别的编号的对手（原来这种也写胜利）"],
		[{"winner": "draw"}, "平局。", "平局"],
		[{"winner": bug, "match_result": {"won": true}}, "练习胜利！", "整场结算写赢"],
		[{"winner": "practice_rival", "match_result": {"won": false}}, "练手赛吃个闷亏，改天调稳阵脚再来。", "整场结算写输"],
		[{"winner": "draw", "match_result": {"won": false}}, "平局。", "整场结算是平局"],
	]:
		farm._tell_match_result(row[0])
		check(str(farm.message) == str(row[1]), "练习赛提示：%s → %s（实际：%s）" % [str(row[2]), str(row[1]), str(farm.message)])

## 三、斗虫大会菜单（2026-11-11 修）：写新赛制（8 人签、三轮单败、每轮 3 只）和名次奖金，不再读旧训练师表“连赢到底”；
## 今年名次出来后不再给上场按钮。
func cup_menu(farm) -> void:
	var s = farm.session
	s.autosave_path = temp_root + "/battle_match_ui_auto.json" # 过夜要写自动存档，界面测试的农场存档目录没建
	for n in 80:
		if int(s.view().day) >= 34: break
		var adv = s.advance_time(1200.0, false)
		if not adv.get("ok", false):
			check(false, "推进到斗虫大会那天 第 %d 天 %s" % [int(s.view().day), str(adv)]); return
	for n in 80:
		if int(s.view().minute) >= 600: break
		s.advance_time(10.0, false)
	var f = s.festival_status()
	check(str(f.get("id", "")) == "bug_cup", "第 34 天是斗虫大会")
	goto(s, str(f.area), Vector2(float(f.center[0]), float(f.center[1])))
	farm.player.position = s.player_position # 界面发命令前会把小人位置写回会话，小人也要站到会场中心
	farm._sync_view()
	farm.show_festival()
	var texts := _tooltips(farm.modal_body)
	check(texts.any(func(t): return "8 人签" in t and "冠军 2500" in t) and not texts.any(func(t): return "连赢到底" in t or "连赢七只" in t), "大会菜单写新赛制和奖金，节日说明也不写旧赛制 " + str(texts))
	check(texts.has("上场比赛"), "还没比完有上场按钮")
	farm._close_modal()
	var bracket = s._cup_bracket_now(s._snapshot(), int(s.view().day))
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains[s.NS]["dojo"] = {"cup": {"year": 1, "bracket": bracket.snapshot(), "history": {"1": 5}}}
	var patched = s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok", false), "今年已出局的大会夹具")
	s.ledger = patched
	farm._sync_view()
	farm.show_festival()
	texts = _tooltips(farm.modal_body)
	check(not texts.has("上场比赛") and texts.any(func(t): return "今岁比试最终落定名次：参赛" in t), "出局后不给上场按钮，写今年名次 " + str(texts))
	farm._close_modal()
	doc.state.domains[s.NS].erase("dojo")
	var audience = s._ledger()
	check(audience.load_json(JSON.stringify(doc)).ok, "使用未检录状态测试只观赛")
	s.ledger = audience
	farm._sync_view()
	farm.show_festival()
	var spectate: Button = _button_with_tip(farm.modal_body, "今年只观赛")
	check(spectate != null and s.festival_status().cup.watch.size() == 3, "首轮菜单提供只观赛入口")
	if spectate == null: return
	spectate.pressed.emit()
	check(farm.modal_kind == "confirm", "让出名额要先确认")
	farm.cancel_action.call()
	check(not s.festival_status().cup.done, "取消后仍可参赛")
	var cutoff: int = int(f.cutoff)
	for n in 80:
		if int(s.view().minute) >= cutoff: break
		s.advance_time(10.0, false)
	farm._sync_view()
	farm.show_festival()
	check(not s.festival_status().registration_open and _button_with_tip(farm.modal_body, "上场比赛") == null, "截止后未检录不能参赛")
	spectate = _button_with_tip(farm.modal_body, "今年只观赛")
	check(spectate != null, "截止后仍可只观赛")
	if spectate == null: return
	var money := int(s.view().money)
	spectate.pressed.emit()
	var yes: Button = farm.modal.find_child("ConfirmYes", true, false)
	yes.pressed.emit()
	var cup: Dictionary = s.festival_status().cup
	check(cup.done and cup.placing == 0 and cup.watch.map(func(b): return int(b.round)) == [1, 1, 1, 2, 2, 3], "空签晋级后开放六场村民比赛，无玩家名次")
	check(int(s.view().money) == money and s._snapshot().get("festival_album", {}).is_empty(), "选观赛本身不发奖金或纪念页")
	reject(s, "festival_point", {"point": "cup_spectate", "choice": 0}, "本年不能重复放弃席位")
	reject(s, "match_start", {"mode": "cup"}, "只观赛后不能再上场")
	var last: int = cup.watch.size() - 1
	check(s.cup_watch(last).get("ok", false), "会场可打开决赛回放")
	run(s, "festival_point", {"point": "cup_watch", "choice": last})
	check(s._snapshot().get("festival_album", {}).has(s.CUP_FESTIVAL), "看完决赛登记大会纪念页")
	var path := temp_root + "/cup_spectate.json"
	var restored = s.get_script().new()
	restored.configure_map("clear_farm")
	check(s.save_game(path).ok and restored.load_game(path).ok and restored.festival_status().cup.watch == cup.watch, "读档保留相同签表和观赛顺序")

func _button_with_tip(node: Node, label: String) -> Button:
	for child in node.get_children():
		if child is Button and child.icon != null and child.tooltip_text == label: return child
		var found := _button_with_tip(child, label)
		if found != null: return found
	return null

func _tooltips(node: Node) -> Array:
	var out := []
	for child in node.get_children():
		if child is Control and not child.tooltip_text.is_empty(): out.append(child.tooltip_text)
		out.append_array(_tooltips(child))
	return out

func _done(farm) -> void:
	farm.queue_free()
	await process_frame
	print("CLEAR FARM BATTLE MATCH UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
