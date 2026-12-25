extends RefCounted
## 村民切磋面板（“和××斗虫”，2026-11-16 用户：原来全是文字太简陋，改成图形界面）。
## 上：对手立绘框 + 名字木牌，旁边三枚小签——难度（五道闪电，每道两档）、奖金（钱币加数）、对方出几只（几个问号虫影）。
## 中：本周条件签（种类、体型、出场数各一张，图标加一句短字）。
## 下：虫包里的虫排成虫卡（和斗虫派虫同一种卡 battle_card.gd）：合条件的亮、悬停上浮；不合的压暗、卡角贴原因图标。
##     卡排上方一排出场格：要出几只、合条件的够不够（不够的格子是空的、红边）。
## 最后是带斗虫图标的大按钮“开始切磋”。哪只先上仍在每场开打前的派虫画面挑（会话按虫包里合条件的虫开局）。
## 文字全走文本表 ui.duel.*；图都是现成的（斗虫 icons/、plate/，界面皮肤，标记图标），图里不带字。
## 只管画，开局、条件判定都在会话（duel_status 的 spec、why 两项给条件明细和不合原因）。

const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Loc = preload("res://runtime/localization.gd")
const BattleIcons = preload("res://ui/battle/battle_icons.gd")
const Card = preload("res://ui/battle/battle_card.gd")
const Badges = preload("res://ui/components/insect_badges.gd")
const InsectRig = preload("res://ui/components/insect_rig.gd")
const Motion = preload("res://ui/components/insect_motion.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const FocusNav = preload("res://ui/components/focus_nav.gd")
const GameConfig = preload("res://runtime/game_config.gd")

const PLATE := "res://assets/minigames/battle/plate/"
const BADGE := "res://assets/ui/insect_badges/"
const INK := Color("3c2a1c")
const CARD := Vector2(72.0, 91.0)
const FACE_PX := 96
const DEFAULT_RIG := "res://assets/minigames/battle/rigs/stag_beetle_rig.json"


static func _tex(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


static func _pic(t: Texture2D, sz: Vector2, tint: Color = Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.custom_minimum_size = sz
	r.modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _text(farm, text: String, size: int, color: Color = INK) -> Label:
	var l: Label = farm._label(text, size)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## 一张小纸签（ur_label 九宫格），里面横排 parts；tip 是鼠标提示。
static func _chip(parts: Array, tip: String, _skin: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	var style = UiSkin.hi("ur_label")
	if style == null: style = UiSkin.box("ui_label", 3)
	if style != null: p.add_theme_stylebox_override("panel", style)
	p.tooltip_text = tip
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in parts:
		if n is Control: n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(n)
	p.add_child(row)
	return p


## 种类图标：普通虫用虫章（team_dot），远古、融合用标记图标。
static func kind_icon(kind: String) -> Texture2D:
	if kind in ["ancient", "fused"]: return _tex(BADGE + kind + ".png")
	return _tex(PLATE + "team_dot.png")


## 本周条件写成短句（文本表）。
static func kind_text(kinds: Array) -> String:
	return Loc.t("ui.duel.rule.kind", {"kinds": Loc.t("ui.duel.kind_sep").join(kinds.map(func(k): return Loc.t("ui.duel.kind." + str(k))))})


static func size_text(spec: Dictionary) -> String:
	if spec.has("size_min") and spec.has("size_max"): return Loc.t("ui.duel.rule.size_only", {"size": Badges.size_name(float(spec.size_max))})
	if spec.has("size_max"):
		return Loc.t("ui.duel.rule.size_only" if float(spec.size_max) < 0.6 else "ui.duel.rule.size_max", {"size": Badges.size_name(float(spec.size_max))})
	return Loc.t("ui.duel.rule.size_min", {"size": Badges.size_name(float(spec.size_min))})


## 搭整个面板，加进 farm.modal_body。st 是 session.duel_status。
static func build(farm, id: String, who: String, st: Dictionary) -> void:
	var body: VBoxContainer = farm.modal_body
	body.add_theme_constant_override("separation", 6)
	body.add_child(_header(farm, id, who, st))
	if st.get("done", false):
		body.add_child(farm._label(Loc.t("ui.duel.done", {"name": who}), 11))
		return
	var bugs := {}
	for bug in farm.state.get("insects", []): bugs[str(bug.id)] = bug
	var eligible: Array = st.get("eligible", [])
	var blocked: Array = st.get("blocked", [])
	# 条件签和出场格同一行（一屏放得下，“开始切磋”不被挤到滚动区下面）
	var rules := _rules(farm, st)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules.add_child(gap)
	rules.add_child(_slots(farm, eligible.size(), int(st.count)))
	body.add_child(rules)
	var start: Button = null
	if not eligible.is_empty():
		start = farm._button(Loc.t("ui.duel.start"), farm.start_match.bind("duel", id))
		start.name = "DuelStart"
	# 下面一行：左边虫卡，右边大按钮。
	var play := HBoxContainer.new()
	play.name = "DuelPlay"
	play.add_theme_constant_override("separation", 8)
	var flow := HFlowContainer.new()
	flow.name = "DuelCards"
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 8)
	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 10)  # 卡片悬停往上浮，留出地方
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(flow)
	play.add_child(top)
	body.add_child(play)
	var n := 0
	for uid in eligible + blocked:
		if not bugs.has(uid): continue
		var card := _card(farm, bugs[uid], st.get("why", {}).get(uid, []) if uid in blocked else null, st.get("spec", {}))
		flow.add_child(card)
		card.custom_minimum_size = CARD  # _ready 里会设成派虫画面的大小，挂上后再改
		card.appear(0.05 * n)
		n += 1
		if uid in eligible and start != null: card.pressed.connect(func(): FocusNav.focus(start))
	if eligible.is_empty():
		body.add_child(farm._label(Loc.t("ui.duel.none", {"key": farm.binds.key_only("insects")}), 10))
		return
	# 显眼的大按钮：斗虫图标在上、大字在下，竖着放在虫卡右边。
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 4)
	start.custom_minimum_size = Vector2(116, 62)
	start.add_theme_font_size_override("font_size", farm.settings.ui_size(15))
	start.icon = BattleIcons.texture("btn_fight")
	start.expand_icon = false
	start.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	start.add_theme_constant_override("icon_max_width", 26)
	start.tooltip_text = Loc.t("ui.duel.pick_later")
	side.add_child(start)
	play.add_child(side)


## 上方：立绘框 + 名字木牌 + 三枚小签（难度、奖金、对方几只）+ 每周一次的小字。
static func _header(farm, id: String, who: String, st: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.name = "DuelHeader"
	row.add_theme_constant_override("separation", 8)
	var frame := PanelContainer.new()
	var fs = UiSkin.hi("ur_portrait_frame", 3)
	if fs != null: frame.add_theme_stylebox_override("panel", fs)
	var face: Texture2D = farm.portrait(id)
	frame.add_child(_pic(face, Vector2(58, 58)))
	row.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 名字木牌（plate/name_tag：左上角一截胶带的纸签）
	var tag := PanelContainer.new()
	var tag_style = UiSkin.hi("ur_label")
	if tag_style != null: tag.add_theme_stylebox_override("panel", tag_style)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var name_label := _text(farm, who, 15)
	name_label.add_theme_font_override("font", Notebook.title_font())
	tag.add_child(name_label)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	name_row.add_child(tag)
	var weekly := _text(farm, Loc.t("ui.duel.weekly"), 9, INK.lightened(0.3))
	name_row.add_child(weekly)
	if int(st.get("round", 0)) > 0:
		name_row.add_child(_chip([_pic(_tex(PLATE + "team_dot.png"), Vector2(14, 14)), _text(farm, "%d/%d" % [int(st.round) + 1, int(st.count)], 10)],
			Loc.t("ui.duel.round", {"i": int(st.round) + 1, "n": int(st.count)})))
	col.add_child(name_row)
	var stats := HBoxContainer.new()
	stats.name = "DuelStats"
	stats.add_theme_constant_override("separation", 6)
	# 难度：五道闪电，每道两档（1～10 档）
	var tier := int(st.get("tier", 1))
	var bolts := []
	for i in 5:
		var lit := tier >= (i + 1) * 2
		var half := not lit and tier == i * 2 + 1
		bolts.append(_pic(BattleIcons.texture("bolt"), Vector2(13, 15), Color.WHITE if lit else (Color(1, 1, 1, 0.65) if half else Color(0.35, 0.3, 0.25, 0.28))))
	bolts.append(_text(farm, str(st.get("tier_name", "")), 10))
	var diff := _chip(bolts, Loc.t("ui.duel.tier", {"tier": tier, "name": str(st.get("tier_name", ""))}))
	diff.name = "DuelTier"
	stats.add_child(diff)
	# 奖金：钱币 + 数
	var prize := _chip([_pic(UiSkin.tex("icon_coin"), Vector2(14, 14)), _text(farm, str(int(st.get("prize", 0))), 12)], Loc.t("ui.duel.prize", {"money": int(st.get("prize", 0))}))
	prize.name = "DuelPrize"
	stats.add_child(prize)
	# 对方几只：问号虫影（虫章压成剪影，右下角一个问号章）
	var shadows := []
	for i in int(st.get("count", 1)):
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(17, 17)
		var dot := _pic(_tex(PLATE + "team_dot.png"), Vector2(17, 17), Color(0.22, 0.17, 0.13, 0.85))
		dot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.add_child(dot)
		var q := _pic(BattleIcons.texture("tac_unknown"), Vector2(11, 11))
		q.position = Vector2(3, 3); q.size = Vector2(11, 11)
		holder.add_child(q)
		shadows.append(holder)
	var team := _chip(shadows, Loc.t("ui.duel.team", {"n": int(st.get("count", 1))}))
	team.name = "DuelTeam"
	stats.add_child(team)
	col.add_child(stats)
	row.add_child(col)
	return row


## 本周条件签：种类、体型、出场数各一张（只有出场数时就一张）。
static func _rules(farm, st: Dictionary) -> Control:
	var spec: Dictionary = st.get("spec", {})
	var row := HBoxContainer.new()
	row.name = "DuelRules"
	row.add_theme_constant_override("separation", 6)
	var lead := _pic(UiSkin.tex("ur_stamp_new"), Vector2(26, 26))  # 一枚小印章领头，表示“本周”
	lead.tooltip_text = Loc.t("ui.duel.this_week")
	lead.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(lead)
	if spec.has("kinds"):
		var parts := []
		for k in spec.kinds: parts.append(_pic(kind_icon(str(k)), Vector2(16, 16)))
		parts.append(_text(farm, kind_text(spec.kinds), 10))
		var chip := _chip(parts, kind_text(spec.kinds), "ur_note")
		chip.name = "RuleKind"
		row.add_child(chip)
	if spec.has("size_min") or spec.has("size_max"):
		var size := float(spec.get("size_max", spec.get("size_min", 1.0)))
		var chip := _chip([_pic(_tex(BADGE + "size_%d.png" % Badges.size_level(size)), Vector2(34, 15)), _text(farm, size_text(spec), 10)], size_text(spec), "ur_note")
		chip.name = "RuleSize"
		row.add_child(chip)
	var count := int(st.get("count", 1))
	var dots := []
	for i in count: dots.append(_pic(_tex(PLATE + "team_dot.png"), Vector2(14, 14)))
	dots.append(_text(farm, Loc.t("ui.duel.rule.count", {"n": count}), 10))
	var cc := _chip(dots, Loc.t("ui.duel.rule.count", {"n": count}), "ur_note")
	cc.name = "RuleCount"
	row.add_child(cc)
	return row


## 出场格：要出几只就几格，合条件的虫够几只亮几格；不够的格子空着、红边。
static func _slots(farm, have: int, need: int) -> Control:
	var row := HBoxContainer.new()
	row.name = "DuelSlots"
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	var short := maxi(0, need - have)
	row.tooltip_text = Loc.t("ui.duel.slots", {"n": need, "m": have}) + ("" if short == 0 else "\n" + Loc.t("ui.duel.short", {"k": short}))
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	for i in need:
		var on := i < have
		var slot := PanelContainer.new()
		var sb = UiSkin.hi("ur_slot", 1, Color.WHITE if on else Color(1.0, 0.72, 0.68))
		if sb != null: slot.add_theme_stylebox_override("panel", sb)
		slot.custom_minimum_size = Vector2(22, 22)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(_pic(_tex(PLATE + "team_dot.png"), Vector2(16, 16), Color.WHITE if on else Color(1, 1, 1, 0.18)))
		row.add_child(slot)
	var note := _text(farm, Loc.t("ui.duel.slots_short", {"m": have, "n": need}) if short == 0 else Loc.t("ui.duel.short", {"k": short}), 10, INK if short == 0 else Color("a3392c"))
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(note)
	return row


## 一张虫卡。why 为 null 是合条件的；否则是不合的原因（"kind"、"size"、"element"），卡压暗、右下贴原因图标。
static func _card(farm, bug: Dictionary, why, spec: Dictionary) -> BaseButton:
	var nm := str(bug.get("name", ""))
	var c := Card.new()
	c.font = farm.font
	c.info = {"id": str(bug.get("id", "")), "name": nm, "nick": str(bug.get("nickname", "")), "level": int(bug.get("level", 1)), "hp": 1.0,
		"injured": not bug.get("injuries", {}).is_empty(), "family": farm._bug_family(nm), "element": str(bug.get("element", "")),
		"size": Badges.size_level(GameConfig.insect_size(nm)), "badges": farm._bug_badges(nm, bug)}
	c.face = _face(c, farm._battle_rig(nm), nm)
	c.name = "bug_" + str(bug.get("id", ""))
	var size_word := Badges.size_name(GameConfig.insect_size(nm))
	var tip := Loc.t("ui.duel.card", {"name": str(bug.get("nickname", "")) if str(bug.get("nickname", "")) != "" else nm, "level": int(bug.get("level", 1)), "size": size_word})
	if why == null:
		c.tooltip_text = tip
		c.focus_entered.connect(func(): c.pointed = true)
		c.focus_exited.connect(func(): c.pointed = false)
		return c
	c.disabled = true
	c.self_modulate = Color(0.55, 0.52, 0.5, 0.8)
	var reasons := []
	for w in why:
		match str(w):
			"kind": reasons.append(Loc.t("ui.duel.why.kind", {"rule": kind_text(spec.get("kinds", []))}))
			"size": reasons.append(Loc.t("ui.duel.why.size", {"size": size_word, "rule": size_text(spec)}))
			_: reasons.append(Loc.t("ui.duel.why.other"))
	c.tooltip_text = tip + "\n" + "\n".join(reasons)
	# 卡右下角：原因图标（这只虫的种类或体型），压一道红斜杠。
	var marks := HBoxContainer.new()
	marks.name = "Why"
	marks.add_theme_constant_override("separation", 1)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for w in why:
		var t: Texture2D = null
		var sz := Vector2(18, 18)
		if str(w) == "kind": t = kind_icon("fused" if bug.has("parts") else ("ancient" if "ancient" in farm._bug_badges(nm, bug) else "normal"))
		elif str(w) == "size":
			t = _tex(BADGE + "size_%d.png" % Badges.size_level(GameConfig.insect_size(nm))); sz = Vector2(34, 15)
		if t == null: continue
		marks.add_child(_Barred.make(t, sz))
	c.add_child(marks)
	marks.anchor_left = 1.0; marks.anchor_right = 1.0
	marks.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	marks.offset_right = -5.0; marks.offset_left = -5.0; marks.offset_top = 5.0
	return c


## 卡上圆章里的虫头像：一个小视口里摆这只虫的骨架（同斗虫派虫卡），挂在卡下面跟着卡一起收掉。
static func _face(owner: Node, rig_path: String, nm: String) -> Texture2D:
	if DisplayServer.get_name() == "headless": return null
	var vp := SubViewport.new()
	vp.size = Vector2i(FACE_PX, FACE_PX); vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	owner.add_child(vp)
	var mask := Polygon2D.new()
	var pts := PackedVector2Array()
	for n in 40: pts.append(Vector2.ONE * FACE_PX * 0.5 + Vector2.from_angle(TAU * n / 40.0) * FACE_PX * 0.5)
	mask.polygon = pts; mask.color = Color("fbf4e2"); mask.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	vp.add_child(mask)
	var rig = InsectRig.new()
	mask.add_child(rig)
	rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var look := {"rig": rig_path if rig_path != "" else DEFAULT_RIG}
	var kind := Motion.kind_for(nm.replace("（异色）", ""))
	if kind != "": look["motion"] = kind
	rig.setup(look)
	rig.pose("idle", 0.0)
	rig.shadow.visible = false
	var body: float = maxf(1.0, rig.body_length())
	var sc := FACE_PX * 0.95 / body
	rig.scale = Vector2.ONE * sc
	rig.position = Vector2(FACE_PX * 0.5, FACE_PX * 0.5 + body * sc * 0.16)
	return vp.get_texture()


## 原因图标：图标上压一道红斜杠，底下一块小圆纸。
class _Barred extends Control:
	var tex: Texture2D
	static func make(t: Texture2D, sz: Vector2) -> Control:
		var b := _Barred.new()
		b.tex = t
		b.custom_minimum_size = sz + Vector2(4, 4)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return b
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r.grow(-0.5), Color(0.98, 0.95, 0.88, 0.95))
		draw_rect(r.grow(-0.5), Color(0.64, 0.22, 0.17, 0.9), false, 1.2)
		if tex != null: draw_texture_rect(tex, r.grow(-2.0), false)
		draw_line(r.position + Vector2(2, size.y - 2), r.end - Vector2(2, size.y - 2), Color(0.75, 0.16, 0.12, 0.92), 2.0)
