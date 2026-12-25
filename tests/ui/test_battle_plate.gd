extends SceneTree
## 斗虫的状态栏、派虫虫卡、开局抽签（2026-11-16 用户：状态栏太小、血条不明显，要左边头像、右边血条和状态；开打前要有抽签和选虫的画面）：
## 状态栏够大、血条够高、右边镜像；状态归类和排序；掉血那一截先留着再缩、回血、倒下、进出场；“减少动态效果”时不动；
## 抽签的指针停在先派的一方、能跳过；派虫能用键盘手柄选虫、选打法、派上台，没练过的打法点不了，卡片不压按钮。
const Plate = preload("res://ui/battle/battle_plate.gd")
const Lots = preload("res://ui/battle/battle_lots.gd")
const Card = preload("res://ui/battle/battle_card.gd")
const Show = preload("res://ui/battle/battle_show.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const VIEW := Vector2(1280, 720)
var checks := 0
var failures := 0


const BattleText = preload("res://ui/battle/battle_text.gd")


func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures += 1; printerr("FAIL: " + label)


func _initialize() -> void: call_deferred("run")


func run() -> void:
	layout()
	status_list()
	tactic_tag()
	bar_motion()
	enter_leave()
	calm_mode()
	lots()
	await dispatch()
	await coach()
	UiMotion.reduced = false
	print("BATTLE_PLATE ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


func layout() -> void:
	var g := Plate.geo(VIEW, 0)
	var mine: Rect2 = Plate.rect(VIEW, 0)
	var theirs: Rect2 = Plate.rect(VIEW, 1)
	check(mine.size.x >= VIEW.x * 0.29 and mine.size.x <= VIEW.x * 0.34, "状态栏约占屏幕宽三成 %.0f" % mine.size.x)
	var fill_h: float = (g.hp as Rect2).size.y * (72.0 - (Plate.HP_BAR[2] as Vector2).y * 2.0) / 72.0
	check(fill_h >= 14.0, "体力条填充高至少 14 像素 %.1f" % fill_h)
	check((g.hp as Rect2).size.y > (g.en as Rect2).size.y and (g.hp as Rect2).size.x >= 220.0, "体力条比精力条粗，宽 %.0f" % (g.hp as Rect2).size.x)
	check((g.c as Vector2).x + float(g.R) < (g.hp as Rect2).position.x, "头像在左、条在右")
	check(is_equal_approx(theirs.end.x, VIEW.x - mine.position.x) and is_equal_approx(theirs.size.x, mine.size.x), "右边那块左右镜像，头像靠屏幕外侧")
	check(not mine.intersects(theirs) and theirs.position.x - mine.end.x >= 400.0, "两块中间留着擂台 %.0f" % (theirs.position.x - mine.end.x))
	check(float(g.status.y) >= (g.en as Rect2).end.y, "状态图标排在条的下面")
	for name in ["name_tag", "medal_frame", "medal_base", "medal_glow", "stamp_down", "bar_hp", "bar_energy", "card_bug", "team_dot"] + ["horned", "shelled", "runner", "sprayer", "glow", "jumper", "hunter", "lurker", "moth", "roller", "spider", "stinger", "wasp", "water", "ant", "cicada"].map(func(f): return "fam_" + f):
		check(FileAccess.file_exists(Plate.PLATE_ART + name + ".png"), "名牌图在：" + name)
	for kind in Plate.STATUS_ORDER:
		check(Plate.STATUS_ICON.has(kind) and Plate.art(Plate.ICON_ART + str(Plate.STATUS_ICON[kind]) + ".png") != null, "状态图标有图（美术画的圆贴纸）：" + kind)
	# 2026-11-16 美术补的条框：九宫格左右边距是圆头的半径（体力条 36、精力条 24），留少了圆头会被拉扁。
	check(int(Plate.HP_BAR[1][0]) == 36 and int(Plate.HP_BAR[1][2]) == 36 and int(Plate.EN_BAR[1][0]) == 24 and int(Plate.EN_BAR[1][2]) == 24, "条框九宫格左右留圆头：体力条 36、精力条 24")
	for spec in [Plate.HP_BAR, Plate.EN_BAR]:
		var bar_tex: Texture2D = Plate.art(Plate.PLATE_ART + str(spec[0]) + ".png")
		check(bar_tex != null and (spec[2] as Vector2).x < float(spec[1][0]) and (spec[2] as Vector2).y * 2.0 < bar_tex.get_height(), "条框的槽在图里面：" + str(spec[0]))
	check(Plate.segments(60.0) == 4 and Plate.segments(180.0) == 7 and Plate.segments(1000.0) == 10, "体力条按最大体力分段刻度")
	check(Plate.hp_color(0.8) == Plate.HP_HIGH and Plate.hp_color(0.4) == Plate.HP_MID and Plate.hp_color(0.2) == Plate.HP_LOW and Plate.hp_color(0.8, true) == Plate.HP_POISON, "体力条血多绿、一半以下橙、三成以下红，中毒紫")


func status_list() -> void:
	var actor := {"hp": 50.0, "tired": true, "ai": {"flipped": 1.5, "held": 2.5, "held_by": 1},
		"effects": {"poison": {"remaining": 4.2, "multiplier": 1.0}, "攻击": {"remaining": 6.0, "multiplier": 1.3}, "防御": {"remaining": 2.0, "multiplier": 1.2},
			"命中": {"remaining": 5.0, "multiplier": 0.8},
			"速度": {"remaining": 3.0, "multiplier": 0.7}, "护壳": {"remaining": 1.5, "multiplier": 0.6}, "斗志": {"remaining": 8.0, "multiplier": 0.8}, "闪避": {"remaining": 4.0, "multiplier": 0.5}}}
	var list: Array = Plate.statuses(actor)
	var kinds: Array = list.map(func(s): return str(s.kind))
	check(kinds == ["poison", "held", "slow", "debuff", "dizzy", "tired", "buff", "spirit", "guard", "evade"], "状态归类、按固定顺序排（减速、定身从减益里分出来）" + str(kinds))
	var held: Dictionary = list.filter(func(s): return str(s.kind) == "held")[0]
	var slow: Dictionary = list.filter(func(s): return str(s.kind) == "slow")[0]
	check(is_equal_approx(float(held.left), 2.5) and is_equal_approx(float(slow.left), 3.0), "定身、减速带剩余秒数")
	check(str(Plate.STATUS_ICON.spirit) == "st_spirit", "斗志的图标是淡黄气流（用户：像虫着火了，不要火苗）")
	var buff: Dictionary = list.filter(func(s): return str(s.kind) == "buff")[0]
	check(int(buff.stacks) == 2 and is_equal_approx(float(buff.left), 6.0), "两项强化叠成两层，剩余时间取长的")
	var dizzy: Dictionary = list.filter(func(s): return str(s.kind) == "dizzy")[0]
	check(is_equal_approx(float(list[0].left), 4.2) and is_equal_approx(float(dizzy.left), 1.5), "中毒、翻倒带剩余秒数")
	actor.hp = 0.0
	check(Plate.statuses(actor).is_empty(), "倒下的虫不挂状态图标")
	check(Plate.statuses({"hp": 10.0}).is_empty(), "没有状态时是空的")
	# 静伏、装死是自己不动（held_by 是 -1），不挂“定身”图标；虫身上也不算定身（同一个算法 Plate.is_held）。
	check(Plate.statuses({"hp": 10.0, "ai": {"held": 2.0, "held_by": -1, "held_move": "still"}}).is_empty(), "静伏不算定身")
	check(Plate.statuses({"hp": 10.0, "ai": {"held": 1.0, "held_by": -1, "held_move": "dead"}}).is_empty(), "装死不算定身")
	check(Plate.is_held({"hp": 10.0, "ai": {"held": 1.0, "held_by": 0}}) and not Plate.is_held({"hp": 0.0, "ai": {"held": 1.0, "held_by": 0}}), "被对方定住才算，倒下的不算")


## 打法小签（2026-11-16 用户：换打法是一个按钮，换完不知道换成了哪种）：每种打法有图标；打法变了小签翻一下。
func tactic_tag() -> void:
	UiMotion.reduced = false
	for id in ["assault", "guard", "skirmish", "grapple", "", "?"]:
		check(Plate.TACTIC_ICON.has(id) and Plate.tactic_texture(id) != null, "打法有图标：" + (id if id != "" else "本性"))
	check(Plate.tactic_texture("assault") != Plate.tactic_texture("guard") and Plate.tactic_texture("nothing") == null, "各种打法图标不一样；没有的打法不给图")
	var p := Plate.new()
	var info := {"hp": 100.0, "hp_max": 100.0, "energy": 1.0, "statuses": [], "tactic": {"id": "assault", "name": "猛攻"}}
	var t := 0.0
	var st: Dictionary = p.tick(VIEW, 0, info, t)
	check(str(st.tac_id) == "assault" and is_equal_approx(float(st.tac_flip), 1.0) and not st.has("tac_prev"), "上场时直接写着现在的打法，不翻")
	info.tactic = {"id": "skirmish", "name": "游击"}
	t += 0.016
	st = p.tick(VIEW, 0, info, t)
	check(str(st.tac_prev) == "assault" and str(st.tac_prev_name) == "猛攻" and str(st.tac_id) == "skirmish" and float(st.tac_flip) < 0.5, "换打法：小签开始翻，先还是旧的那一面")
	for k in 14:
		t += 0.05
		st = p.tick(VIEW, 0, info, t)
	check(is_equal_approx(float(st.tac_flip), 1.0) and str(st.tac_id) == "skirmish" and str(st.tac_name) == "游击", "翻完是新打法")
	# 对方的打法露出来：从问号翻成那种打法。
	var foe := {"hp": 100.0, "hp_max": 100.0, "energy": 1.0, "statuses": [], "tactic": {"id": "?", "name": "？"}}
	p.tick(VIEW, 1, foe, t)
	foe.tactic = {"id": "guard", "name": "稳守"}
	st = p.tick(VIEW, 1, foe, t + 0.016)
	check(str(st.tac_prev) == "?" and str(st.tac_id) == "guard", "对方的打法露出来时，小签从问号翻过来")
	UiMotion.reduced = true
	info.tactic = {"id": "guard", "name": "稳守"}
	st = p.tick(VIEW, 0, info, t + 0.1)
	check(is_equal_approx(float(st.tac_flip), 1.0) and str(st.tac_id) == "guard", "减少动态效果：不翻，直接换")
	UiMotion.reduced = false
	var plain := Plate.new()
	st = plain.tick(VIEW, 0, {"hp": 1.0, "hp_max": 1.0, "energy": 1.0, "statuses": []}, 0.0)
	check(not st.has("tac_id"), "没给打法（派虫画面台上那只）不画打法小签")


func bar_motion() -> void:
	UiMotion.reduced = false
	var p := Plate.new()
	var info := {"hp": 100.0, "hp_max": 100.0, "energy": 1.0, "statuses": []}
	var t := 0.0
	var st: Dictionary = p.tick(VIEW, 0, info, t)
	check(is_zero_approx(float(st.slide)), "上场从屏幕外滑进来（开始在外面）")
	for k in 20:
		t += 0.05
		st = p.tick(VIEW, 0, info, t)
	check(is_equal_approx(float(st.slide), 1.0), "滑到位")
	info.hp = 60.0
	t += 0.016
	st = p.tick(VIEW, 0, info, t)
	check(float(st.shake) > 0.0 and float(st.hold) > 0.0 and float(st.trail) > 0.99, "挨打晃一下，掉下去的那一截先留着")
	for k in 5:
		t += 0.05
		st = p.tick(VIEW, 0, info, t)
	check(float(st.trail) > 0.99 and float(st.hp) < 0.66 and float(st.hp) >= 0.6, "填充带缓动先到位，白条还没动 %.2f %.2f" % [float(st.hp), float(st.trail)])
	for k in 60:
		t += 0.05
		st = p.tick(VIEW, 0, info, t)
	check(is_equal_approx(float(st.trail), 0.6) and is_equal_approx(float(st.hp), 0.6), "白条缓缓缩到现在的体力")
	info.hp = 80.0
	t += 0.016
	st = p.tick(VIEW, 0, info, t)
	check(float(st.heal) > 0.0 and is_equal_approx(float(st.heal_from), 0.6), "回血：涨上来的那一截先亮绿")
	info.statuses = [{"kind": "poison", "left": 3.0, "stacks": 1}]
	t += 0.016
	st = p.tick(VIEW, 0, info, t)
	check(st.seen.has("poison") and is_equal_approx(float(st.seen.poison), t), "新加的状态记下出现的时刻（弹一下）")
	info.statuses = []
	t += 0.016
	st = p.tick(VIEW, 0, info, t)
	check(not st.seen.has("poison"), "状态没了图标也没了")
	# 回放开始、放完时体力整截跳：直接对齐，不放白条和亮绿。
	info.hp = 30.0
	p.settle(0)
	t += 0.016
	st = p.tick(VIEW, 0, info, t)
	check(is_equal_approx(float(st.hp), 0.3) and is_equal_approx(float(st.trail), 0.3) and is_zero_approx(float(st.shake)), "回放跳体力：直接对齐，不晃、没有白条")
	info.hp = 90.0
	p.settle(0)
	t += 0.016
	st = p.tick(VIEW, 0, info, t)
	check(is_equal_approx(float(st.hp), 0.9) and is_zero_approx(float(st.heal)), "回放跳体力：不当成回血")
	info.hp = 0.0
	for k in 20:
		t += 0.05
		st = p.tick(VIEW, 0, info, t)
	check(is_equal_approx(float(st.down), 1.0), "倒下：状态栏变灰下沉")
	check(Plate.low_pulse(0.2, 0.1, false) > 0.0 and is_zero_approx(Plate.low_pulse(0.2, 0.1, true)) and is_zero_approx(Plate.low_pulse(0.6, 0.1, false)), "三成以下才闪；减少闪烁时不闪")


func enter_leave() -> void:
	UiMotion.reduced = false
	var p := Plate.new()
	var info := {"hp": 100.0, "hp_max": 100.0, "energy": 1.0, "statuses": []}
	var t := 0.0
	for k in 20:
		t += 0.05
		p.tick(VIEW, 1, info, t)
	check(p.shown(1), "滑进来后在场上")
	p.leave(1)
	t += 0.05
	var st: Dictionary = p.tick(VIEW, 1, info, t)
	check(float(st.slide) < 1.0 and not st.get("gone", false), "离场：往外滑")
	for k in 12:
		t += 0.05
		p.tick(VIEW, 1, info, t)
	check(not p.shown(1), "滑完不再画")
	p.enter(1)
	st = p.tick(VIEW, 1, info, t)
	check(p.shown(1) and is_zero_approx(float(st.slide)), "换虫上场重新滑进来")


func calm_mode() -> void:
	UiMotion.reduced = true
	var p := Plate.new()
	var info := {"hp": 100.0, "hp_max": 100.0, "energy": 1.0, "statuses": []}
	var st: Dictionary = p.tick(VIEW, 0, info, 0.0)
	check(is_equal_approx(float(st.slide), 1.0), "减少动态效果：不滑，直接到位")
	info.hp = 40.0
	st = p.tick(VIEW, 0, info, 0.05)
	check(is_zero_approx(float(st.shake)) and is_equal_approx(float(st.hp), 0.4), "减少动态效果：不晃，数值直接到位")
	p.leave(0)
	p.tick(VIEW, 0, info, 0.1)
	check(not p.shown(0), "减少动态效果：离场直接没")
	UiMotion.reduced = false


func lots() -> void:
	UiMotion.reduced = false
	var font: Font = ThemeDB.fallback_font
	var l = Lots.new()
	root.add_child(l)
	var ended := [0]
	l.done.connect(func(): ended[0] += 1)
	l.start(1, false, VIEW, font)
	check(l.active() and not l.settled() and l.result_key() == "lots_second", "摇签开始；对方先派，签上是后手")
	check(l.length() <= 2.3, "摇签约两秒 %.1f" % l.length())
	l.advance(0.3)
	check(not is_zero_approx(l.shake()) and is_zero_approx(l.fly()), "签筒在摇，签还没出来")
	check(not l.advance(Lots.SHAKE_END - 0.3 + 0.05) and l.fly() > 0.0 and is_zero_approx(l.shake()), "摇完签跳出来，签筒不摇了")
	check(l.advance(Lots.LAND - Lots.SHAKE_END), "签落定的那一步报出来")
	check(l.settled() and is_equal_approx(l.fly(), 1.0), "落定后看得清签上的字")
	l.advance(Lots.LEN)
	check(not l.active() and ended[0] == 1, "放完收起、发完成")
	l.start(0, false, VIEW, font)
	check(l.result_key() == "lots_first", "我方先派，签上是先手")
	l.skip()
	check(not l.active() and ended[0] == 2, "能跳过")
	l.start(0, true, VIEW, font)
	check(l.result_key() == "lots_blind", "盲派签上写盲派")
	l.skip()
	UiMotion.reduced = true
	l.start(1, false, VIEW, font)
	check(is_zero_approx(l.shake()) and is_equal_approx(l.fly(), 1.0) and l.settled(), "减少动态效果：不摇，签直接摆在正中")
	l.skip()
	UiMotion.reduced = false
	l.queue_free()
	# 2026-11-16 美术交的图接上了：签筒、摇动 4 帧、细长的竹签。
	for name in ["lots_tube", "lots_shake", "lots_stick"]:
		check(Lots._art(name) != null, "摇签的图在：" + name)
	var shake_sheet: Texture2D = Lots._art("lots_shake")
	check(shake_sheet != null and shake_sheet.get_width() == shake_sheet.get_height() * Lots.SHAKE_FRAMES, "摇动的图是一排 %d 帧方格" % Lots.SHAKE_FRAMES)
	for key in ["lots_first", "lots_second", "lots_blind"]:
		check(preload("res://ui/battle/battle_text.gd").ui(key) != "" and not preload("res://ui/battle/battle_text.gd").ui(key).begins_with("battle."), "签上的字在文本表里：" + key)


func dispatch() -> void:
	var show = Show.new(); show.size = VIEW
	show.sound_enabled = false
	root.add_child(show)
	show.set_venue("hall"); show.match_mode = true
	var sent := []
	show.dispatch_pressed.connect(func(id, style): sent.append([id, style]))
	var rival := {"id": "r0", "name": "螳螂", "rig": "", "hp": 0.6, "element": "刃", "size": 1.0, "label": "中·刃系", "family": "hunter", "level": 4}
	var cards := [{"id": "a", "name": "锹形虫", "level": 3, "hp": 0.7, "family": "horned", "element": "甲", "size": 1.25, "styles": [{"id": "assault", "name": "猛攻", "level": 2}]},
		{"id": "b", "name": "跳蛛", "level": 2, "hp": 1.0, "injured": true, "styles": []}, {"id": "c", "name": "瓢虫", "level": 1, "hp": 0.3, "styles": []}]
	show.show_dispatch({"caption": "对方已经派虫上台", "left": [3, 2], "stage": [{}, rival], "cards": cards})
	show.announce_first(1)
	check(show.lots.active(), "开局抽签的演出在放")
	# 2026-11-16：抽签放着时台上的虫落地的扬尘先不放（会从压暗的画面底下透出来），放完再扬。
	check(not show.fx.effects.any(func(e): return str(e.name) == "enter"), "抽签放着时没有上台的扬尘")
	check(show.nav("confirm") and not show.lots.active() and show._pick == "", "抽签时按确认只是跳过，不会误选虫")
	check(show.fx.effects.any(func(e): return str(e.name) == "enter"), "抽签放完，台上那只虫的扬尘才放")
	check(show._cards.size() == 3 and show._cards.values().all(func(c): return c is Card), "三只能派的虫各一张虫卡")
	check(str(show._cards["a"].info.family) == "horned" and int(show._cards["a"].info.level) == 3 and show._cards["b"].info.injured, "虫卡上有类别、等级、伤势")
	check(show._cards["a"].face != null, "虫卡上有头像")
	check(show.nav("move_right") and show._pick == "a" and show._cards["a"].selected and show._cards["a"].pointed, "方向键选第一只，卡片选中、笔尖指着")
	show.nav("move_right")
	check(show._pick == "b" and show._cards["b"].selected and not show._cards["a"].selected, "再按选下一只")
	show.nav("move_left")
	check(show._pick == "a", "往回选")
	var chips: Array = show._chips
	check(chips.size() == 5 and str(chips[0].id) == "" and chips.map(func(c): return str(c.id)).slice(1) == Show.STYLE_IDS, "打法签：本性加猛攻、稳守、游击、缠斗")
	check(not chips[1].button.disabled and chips[2].button.disabled and chips[3].button.disabled and chips[4].button.disabled, "练过的打法能点，没练过的灰着")
	show.nav("move_down")
	show.nav("move_right")
	check(show._nav_row == 1 and show._pick_style == "assault", "下到打法那一排，左右选打法")
	show.nav("move_right")
	check(show._pick_style == "", "没练过的打法跳过，转回本性")
	show.nav("move_left")
	check(show._pick_style == "assault", "再转回练过的打法")
	show.nav("move_up")
	check(show._nav_row == 0 and show._pick == "a" and show._pick_style == "assault", "回到虫卡那一排，选的打法还在")
	var send: Button = show._buttons.send
	var card_bottom := 0.0
	var card_right := 0.0
	for c in show._cards.values():
		card_bottom = maxf(card_bottom, c.position.y + c.size.y)
		card_right = maxf(card_right, c.position.x + c.size.x)
	check(send.visible and not send.disabled and send.position.y >= card_bottom, "派上台按钮在虫卡下面一排，不压卡片")
	check(chips.all(func(c): return c.button.position.x + c.button.size.x <= send.position.x and c.button.position.x + c.button.size.x <= show._buttons.concede.position.x), "打法签不压按钮")
	check(show.nav("confirm") and sent == [["a", "assault"]], "确认键派上台，带着暗选的打法")
	show._nav_off()
	check(not show._cards["a"].pointed, "鼠标一动笔尖收起来")
	# 六只虫也排得下。
	var many: Array = []
	for k in 6: many.append({"id": "m%d" % k, "name": "锹形虫", "level": 1, "hp": 1.0, "styles": []})
	show.show_dispatch({"caption": "", "left": [6, 2], "stage": [{}, {}], "cards": many})
	var left_edge := 1e6
	var right_edge := 0.0
	for c in show._cards.values():
		left_edge = minf(left_edge, c.position.x); right_edge = maxf(right_edge, c.position.x + c.size.x)
	check(show._cards.size() == 6 and left_edge >= 0.0 and right_edge <= VIEW.x, "六只虫的卡片都在画面里 %.0f～%.0f" % [left_edge, right_edge])
	check(not show.plates.shown(1) or show.plates.state_of(1).get("leaving", false), "对方那只下了台，状态栏滑出去")
	show.queue_free()
	await process_frame

## 第一次斗虫的短教程（2026-11-16 走查：第一次斗虫全程没一句说明）：开打那一刻按顺序讲引草、换打法、收虫、认输，
## 讲的时候对局停住；看下一条、跳过、取消键都行；只出一次；这一对里没有的按钮不讲。
func make_show(styles: Array) -> Node:
	var show = Show.new(); show.size = VIEW
	show.sound_enabled = false
	root.add_child(show)
	show.set_venue("hall"); show.match_mode = true
	var arena = preload("res://core/battle_arena.gd").new()
	var stats := {"血量": 180, "攻击": 14, "防御": 10, "速度": 20, "敏捷": 30, "耐久": 10}
	arena.configure({"id": "mine", "element": "甲", "stats": stats, "affection": 600, "passive": "none", "skills": []},
		{"id": "theirs", "element": "毒", "stats": stats.duplicate(), "affection": 0, "passive": "none", "skills": []}, preload("res://runtime/game_config.gd").arena(), 11)
	show.begin_pair({"names": {"mine": "独角仙", "theirs": "跳蛛"}, "rigs": {}}, true, styles)
	show.present("battle", arena.snapshot(), false, [])
	show.skip_intro()
	return show


func coach() -> void:
	UiMotion.reduced = false
	for key in ["coach_grass", "coach_switch", "coach_recall", "coach_concede", "coach_next", "coach_last", "coach_skip"]:
		check(not BattleText.ui(key).begins_with("battle."), "教程的字在文本表里：" + key)
	check(BattleText.ui("coach_title", {"n": 2, "all": 4}).contains("2/4"), "教程标题写第几条")
	var show = make_show([{"id": "guard", "name": "稳守", "level": 1}])
	var started := [0]
	show.coach_started.connect(func(): started[0] += 1)
	await process_frame
	check(show.phase == "prefight" and not show.coach.active(), "没开打时不出教程")
	show.coach_pending = true
	show._on_button("fight")
	check(show.coach.active() and started[0] == 1 and not show.coach_pending, "第一次开打：教程开始，接入方收到一次（记进存档）")
	check(show.coach.keys == ["grass", "switch", "recall", "concede"], "按顺序讲引草、换打法、收虫、认输 " + str(show.coach.keys))
	check(show.sim_scale() == 0.0, "讲的时候对局停住")
	for k in 4: show._process(0.05)
	var note: Rect2 = show.coach.note_rect()
	var btn: Rect2 = Rect2(show._buttons.grass.position, show._buttons.grass.size)
	check(note.size.x > 200.0 and Rect2(Vector2.ZERO, VIEW).encloses(note) and not note.intersects(btn), "便签在画面里、不压着它讲的那个按钮")
	check(show.coach.texts()[1] == BattleText.ui("coach_grass") and show.coach.texts()[2] == BattleText.ui("coach_next"), "第一条讲引草，底下写看下一条")
	check(show.nav("move_left") and show.coach.current() == "grass", "方向键不翻页，也不漏到下面去")
	check(show.nav("confirm") and show.coach.current() == "switch", "确认键看下一条")
	var key := InputEventKey.new(); key.keycode = KEY_SPACE; key.physical_keycode = KEY_SPACE; key.pressed = true
	show._input(key)
	check(show.coach.current() == "recall", "随便按一个键也是看下一条")
	var release := InputEventKey.new(); release.keycode = KEY_SPACE; release.pressed = false
	show._input(release)
	check(show.coach.current() == "recall", "松开键不算一下")
	show.coach.next()
	check(show.coach.current() == "concede" and show.coach.texts()[2] == BattleText.ui("coach_last"), "最后一条底下写开始打")
	var ended := [null]
	show.coach.done.connect(func(skipped): ended[0] = skipped)
	show.nav("confirm")
	check(not show.coach.active() and ended[0] == false and show.sim_scale() > 0.0, "看完对局接着打")
	show._start_fight()
	check(not show.coach.active(), "只出一次：再开打不出")
	show.queue_free()
	# 跳过：取消键、点“跳过”都是全部跳过。
	for how in ["esc", "click"]:
		var s2 = make_show([])
		await process_frame
		s2.coach_pending = true
		var skipped := [null]
		s2.coach.done.connect(func(v): skipped[0] = v)
		s2._on_button("fight")
		check(s2.coach.keys == ["grass", "recall", "concede"], "没练过别的打法（没有换打法按钮）就不讲换打法 " + str(s2.coach.keys))
		for k in 4: s2._process(0.05)
		if how == "esc":
			var esc := InputEventKey.new(); esc.keycode = KEY_ESCAPE; esc.physical_keycode = KEY_ESCAPE; esc.pressed = true
			s2._input(esc)
		else:
			check(s2.coach.hits_skip(s2.coach.skip_rect().get_center()) and not s2.coach.hits_skip(s2.coach.note_rect().position + Vector2(30, 120)), "点得中便签上的“跳过”，点便签别处不算")
			s2.coach.skip()
		check(not s2.coach.active() and skipped[0] == true and s2.sim_scale() > 0.0, "跳过教程（%s）：后面几条都不看，对局接着打" % how)
		s2.queue_free()
	# 没让出（这个存档看过了、提示关了）：开打不出。
	var s3 = make_show([])
	await process_frame
	s3._on_button("fight")
	check(not s3.coach.active() and s3.sim_scale() > 0.0, "接入方没让出就不出")
	s3.queue_free()
	# “减少动态效果”：便签直接到位。
	UiMotion.reduced = true
	var s4 = make_show([])
	await process_frame
	s4.coach_pending = true
	s4._on_button("fight")
	s4._process(0.0)
	check(s4.coach.active() and s4.coach.note_rect() == s4.coach.note_rect(), "减少动态效果时也出教程")
	s4.queue_free()
	UiMotion.reduced = false
	await process_frame
