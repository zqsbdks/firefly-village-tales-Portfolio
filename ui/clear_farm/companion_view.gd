extends RefCounted
## 第三批图形化（2026-11-16，清单剩下的）：博物笔记、宠物、签运。只换表现，命令和规则不变；新文字在文本表 ui.json。

const P = preload("res://ui/clear_farm/paper_cards.gd")
const Loc = preload("res://runtime/localization.gd")
const CreatureArt = preload("res://ui/clear_farm/farm_creature_art.gd")
const UNLOCK_ICONS := {"winter_seeds": "ur_ic_winter", "greenhouse_key": "ur_ic_sprout"}


# ---------------------------------------------------------------- 博物笔记
## 一章一张卡：章名（领过的盖章）、四样标本一格一样（交过的盖勾；背包里有、在服务台能交的亮着能点，右下角写背包里有几个；没有的变淡）、
## 下面一排奖励小图（铜钱、物品、解锁），交齐了出“领取”。名字、奖励原话都在悬停里。
static func naturalist(farm, at_desk: bool) -> void:
	var grid := GridContainer.new()
	grid.name = "naturalist_chapters"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for chapter in farm.session.naturalist_status().get("chapters", []):
		grid.add_child(_chapter(farm, chapter, at_desk))
	farm.modal_body.add_child(grid)


static func _chapter(farm, chapter: Dictionary, at_desk: bool) -> PanelContainer:
	var col := P.column(3)
	var head := P.row(4)
	var title := P.ink(farm, str(chapter.name), 11, P.INK, true)
	title.name = "chapter_title"
	head.add_child(title)
	if chapter.claimed: head.add_child(P.ui_pic("ur_stamp_done", Vector2(14, 14)))
	col.add_child(head)
	var specimens := P.row(3)
	for item in chapter.items:
		var body := Control.new()
		var can: bool = not item.donated and int(item.owned) > 0 and at_desk
		var pic := P.pic(farm._item_icon(str(item.id)), Vector2(24, 24), Color.WHITE if item.donated or int(item.owned) > 0 else Color(0.25, 0.2, 0.15, 0.5))
		pic.position = Vector2(5, 4)
		pic.size = Vector2(24, 24)
		body.add_child(pic)
		if not item.donated and int(item.owned) > 0:
			var n := P.ink(farm, str(int(item.owned)), 8, P.GREEN, true)
			n.position = Vector2(22, 21)
			n.add_theme_color_override("font_outline_color", Color("fff8e6"))
			n.add_theme_constant_override("outline_size", 3)
			body.add_child(n)
		var cell := P.card("ur_slot", Vector2(34, 34), farm._donate_specimen.bind(str(item.id)) if can else Callable(), body)
		cell.name = "specimen_" + str(item.id)
		cell.tooltip_text = "%s：%s" % [str(item.name), Loc.wrap("ui.naturalist.donated", "已交") if item.donated else Loc.wrap("ui.naturalist.owned", "包里目前存着 {n} 个", {"n": int(item.owned)})]
		if not can: cell.disabled = true
		if item.donated: P.stamp_on(cell, "ur_stamp_done", 14, Vector2(22, -3), 10)
		specimens.add_child(cell)
	col.add_child(specimens)
	var reward := P.row(4)
	reward.name = "chapter_reward"
	var r: Dictionary = chapter.reward
	if int(r.get("money", 0)) > 0: reward.add_child(P.money(farm, int(r.money), 9))
	for item in r.get("items", []):
		var chip := P.item_chip(farm, str(item.id), "×%d" % int(item.quantity), 16.0)
		chip.name = "reward_" + str(item.id)
		chip.tooltip_text = "%s×%d" % [farm._item_name(str(item.id)), int(item.quantity)]
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		reward.add_child(chip)
	var unlock := str(chapter.get("unlock", ""))
	if UNLOCK_ICONS.has(unlock):
		var u := P.ui_pic(UNLOCK_ICONS[unlock], Vector2(16, 16))
		u.mouse_filter = Control.MOUSE_FILTER_PASS
		u.tooltip_text = Loc.wrap("ui.naturalist.winter_seeds", "开放过冬用种子") if unlock == "winter_seeds" else Loc.wrap("ui.naturalist.greenhouse_key", "温室钥匙")
		reward.add_child(u)
	col.add_child(reward)
	if chapter.ready and at_desk:
		var claim: Button = farm._button(Loc.wrap("ui.naturalist.claim", "领取"), farm._claim_naturalist.bind(str(chapter.id)))
		claim.name = "claim_" + str(chapter.id)
		claim.icon = P.UiSkin.tex("icon_coin")
		col.add_child(claim)
	var card := PanelContainer.new()
	card.name = "chapter_" + str(chapter.id)
	card.custom_minimum_size = Vector2(196, 0)
	card.add_theme_stylebox_override("panel", P.flat_box(Color("fff4d8") if chapter.ready else Color(1, 1, 1, 0.4), Color("c0782a") if chapter.ready else P.WELL_EDGE, 6, 5))
	card.add_child(col)
	return card


# ---------------------------------------------------------------- 宠物
## 上面一张名片：宠物头像（走路图第一格）、名字、好感条（条上七个小刻度是好感解锁的能力，悬停写解锁什么）、现在在哪；
## 中间“今天照料”三张卡（摸摸、喂粮、喂水），“训练”一排（只列手上有的玩具，练过盖章）；下面跟着出门、小背包、跑腿、改名几个按钮照旧。
const ABILITIES := [[200, "ui.pet.ab_follow", "跟着出门"], [300, "ui.pet.ab_fetch", "叼东西回家"], [400, "ui.pet.ab_pick", "捡拾"], [500, "ui.pet.ab_herd", "帮忙放牧"], [600, "ui.pet.ab_pack", "小背包"], [800, "ui.pet.ab_errand", "跑腿送礼"], [1000, "ui.pet.ab_treasure", "寻宝"]]


static func pet_face(kind: String) -> Texture2D:
	var art: Dictionary = CreatureArt.pet(kind)
	if not art.has("walk"): return null
	var a := AtlasTexture.new()
	a.atlas = art.walk
	a.region = Rect2(Vector2.ZERO, art.walk_cell)
	return a


static func pet_card(farm, pet: Dictionary) -> PanelContainer:
	var line := P.row(8)
	var face := pet_face(str(pet.kind))
	line.add_child(P.pic(face if face != null else P.UiSkin.tex("emotes_heart"), Vector2(40, 40)))
	var mid := P.column(2)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := P.row(4)
	name.add_child(P.ink(farm, str(pet.name), 13, P.INK, true))
	name.add_child(P.ink(farm, Loc.wrap("ui.pet.cat", "猫") if str(pet.kind) == "cat" else Loc.wrap("ui.pet.dog", "狗"), 9, P.FADED))
	mid.add_child(name)
	var love := int(pet.affection)
	var bar_box := Control.new()
	bar_box.custom_minimum_size = Vector2(220, 10)
	bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := P.bar(float(love) / 1000.0, 220, Color("d0556a"), 5)
	bar.position = Vector2(0, 3)
	bar_box.add_child(bar)
	for ab in ABILITIES:
		var tick := Panel.new()
		var got: bool = love >= int(ab[0])
		tick.add_theme_stylebox_override("panel", P.flat_box(Color("d0556a") if got else Color("fff8e6"), Color("8a6034"), 4))
		tick.position = Vector2(220.0 * float(ab[0]) / 1000.0 - 4, 1)
		tick.size = Vector2(8, 8)
		tick.mouse_filter = Control.MOUSE_FILTER_PASS
		tick.tooltip_text = "%d · %s" % [int(ab[0]), Loc.wrap(str(ab[1]), str(ab[2]))]
		bar_box.add_child(tick)
	mid.add_child(bar_box)
	var where: String = Loc.wrap("ui.pet.indoors", "外头天色晦气，乖乖蹲屋里躲闲呢") if pet.get("indoors", false) else (Loc.wrap("ui.pet.following", "正跟着你") if pet.get("follow", false) else Loc.wrap("ui.pet.in_bed", "团在暖乎乎小窝里等主人回家"))
	mid.add_child(P.ink(farm, "%d / 1000 · %s" % [love, where], 9, P.FADED))
	line.add_child(mid)
	var card := PanelContainer.new()
	card.name = "pet_card"
	card.add_theme_stylebox_override("panel", P.skin("ur_card"))
	var gap := P.row(0)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(18, 0)
	gap.add_child(pad)
	gap.add_child(line)
	card.add_child(gap)
	return card


## 一张照料、训练卡：图标在左，短字在右；做过的盖章变灰。
static func care_button(farm, node_name: String, icon: Texture2D, text: String, callback: Callable, enabled: bool, done: bool) -> Button:
	var b: Button = farm._button(text, callback)
	b.name = node_name
	b.icon = icon
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 16)
	b.disabled = not enabled or done
	if done: P.stamp_on(b, "ur_stamp_done", 14, Vector2(-1, -1), 10)
	return b


static func section(farm, text: String) -> Label:
	return P.ink(farm, text, 9, P.FADED, true)


# ---------------------------------------------------------------- 签运
## 一张签纸：上面朱红圆章里写吉凶（大吉、中吉……取签文第一句），中间签诗，下面天气小图标加明天的一句。
static func fortune(farm, luck_text: String, verse: String, weather_text: String, forecast: String) -> void:
	var col := P.column(8)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var head := luck_text.get_slice("。", 0)
	var rest := luck_text.substr(head.length() + 1).strip_edges()
	var seal := PanelContainer.new()
	seal.name = "fortune_luck"
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ss := P.flat_box(Color(0, 0, 0, 0), Color("b8432f"), 26, 8)
	ss.set_border_width_all(3)
	seal.add_theme_stylebox_override("panel", ss)
	var big := P.ink(farm, head, 22, Color("b8432f"), true)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal.add_child(big)
	col.add_child(seal)
	if rest != "": col.add_child(_center(farm, rest, 10, P.FADED))
	var poem := PanelContainer.new()
	poem.add_theme_stylebox_override("panel", P.flat_box(Color(1, 1, 1, 0.45), P.WELL_EDGE, 4, 8))
	poem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	poem.add_child(_center(farm, verse, 13, P.INK, true))
	col.add_child(poem)
	var w := P.row(4)
	w.alignment = BoxContainer.ALIGNMENT_CENTER
	w.add_child(P.ui_pic(preload("res://ui/clear_farm/chores_view.gd").weather_icon(forecast), Vector2(18, 18)))
	w.add_child(P.ink(farm, weather_text, 10, P.INK))
	col.add_child(w)
	var slip := PanelContainer.new()
	slip.name = "fortune_slip"
	slip.custom_minimum_size = Vector2(260, 0)
	slip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slip.add_theme_stylebox_override("panel", P.skin("ur_note"))
	slip.add_child(col)
	farm.modal_body.add_child(slip)


static func _center(farm, text: String, size: int, color: Color, title := false) -> Label:
	var l: Label = farm._label(text, size)
	l.add_theme_color_override("font_color", color)
	if title: l.add_theme_font_override("font", P.Notebook.title_font())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 220
	return l
