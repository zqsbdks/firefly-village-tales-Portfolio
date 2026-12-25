extends RefCounted
## 虫子详情面板（2026-11-12，界面重设计第十一节 11.3；虫箱“真的箱子”方案第三、七节）。
## 虫子会话的箱子内部场景里点一只虫时调 farm.show_insect_detail(insect_id, on_close)：面板单独一层盖在箱子场景上，不占 farm.modal。
## 左页：活的虫（斗虫骨架待机，鼠标停上去转头看过来）、名字、等级、体型和标记印章、好感心、体长、经验、专属特性便利贴、习性被动、伤、住得合不合适。
## 右页：六项数值（天生深色、喂出来浅色、喂养上限一道刻度）、喂食（一排食物图标，点了食物飞到嘴边、虫咬几下、冒心）、一生 30 次小格、
## 招式卡（专属招盖朱红章）、学招、打法熟练度、底下一排操作（练习赛、锻炼、进出虫包、搬到同组别的箱子、装回捕虫笼、放走）。
## 面板自己调会话命令、做完刷新；虫离开这个箱子（搬走、装笼、放走）后自动关。关掉后 call_deferred 调 on_close(changed)，有命令成功时 changed 为 true。
## 字段都按“有就读”：box_id、box_fit、injured、insect_boxes 是虫子会话新加的（分支合并前缺了也不报错）。界面里的字全走文本表 ui.insect_detail.*。
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const InsectBadges = preload("res://ui/components/insect_badges.gd")
const InsectFit = preload("res://ui/components/insect_fit.gd")
const InsectMotion = preload("res://ui/components/insect_motion.gd")
const BattleText = preload("res://ui/battle/battle_text.gd")
const Loc = preload("res://runtime/localization.gd")
const GameConfig = preload("res://runtime/game_config.gd")
const ActivityCanvas = preload("res://ui/components/activity_canvas.gd")
const ContentSprite = preload("res://ui/components/content_sprite.gd")
const InsectDomain = preload("res://core/insect_domain.gd")
const InsectRig = preload("res://ui/components/insect_rig.gd")

const INK = Color("3b3326")
const FADED = Color("8a7a5c")
const RED = Color("b8432e")
## 属性 → 文本表键（ui.insect_detail.stat.<键>）和图标名（assets/ui/ur_stat_<键>.png，出图前没有就写简称）。
const STAT_KEYS := {"血量": "hp", "攻击": "attack", "防御": "defense", "耐久": "endurance", "速度": "speed", "敏捷": "agility"}
const NATURAL = Color("5a4a32")
const FED = Color("c9a25a")
const FEEDS_LIFE := 30
const STYLES := ["assault", "guard", "skirmish", "grapple"]


## 锻炼按钮按器材配图（2026-11-19）：对练木桩→猛攻、负重台→稳守、跑轮→游击、角力绳→缠斗（GameConfig.BATTLE_DECOR 的 train）。
const TRAIN_ICONS := {"assault": "ur_train_post", "guard": "ur_train_weight", "skirmish": "ur_train_wheel", "grapple": "ur_train_rope"}

## 打开（已经开着就换成这只）。返回面板那一层；找不到这只虫返回 null。
static func open(farm, insect_id: String, on_close: Callable = Callable()) -> Control:
	var keep_changed := false
	if is_instance_valid(farm.insect_detail):
		keep_changed = bool(farm.insect_detail.get_meta("changed", false))
		_drop(farm, false)
	if _bug(farm, insect_id).is_empty(): return null
	var layer := Control.new()
	layer.name = "InsectDetail"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.set_meta("insect_id", insect_id)
	layer.set_meta("on_close", on_close)
	layer.set_meta("changed", keep_changed)
	# 从虫箱内部场景里点虫打开时，面板要盖在箱子上面：箱子画在更高的一层（2026-11-16 修：原来面板加在界面层，
	# 被箱子整个盖住，看不见也点不到）。箱子关掉时这一层连同面板一起收掉。
	var host: Node = farm.canvas
	if is_instance_valid(farm.insect_box_view) and farm.insect_box_view.get_parent() is CanvasLayer:
		host = farm.insect_box_view.get_parent()
		layer.z_index = 100 # 箱子里爬着的虫画得比普通控件高，面板要压过它们
	host.add_child(layer)
	farm.insect_detail = layer
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.07, 0.04, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: close(farm))
	layer.add_child(shade)
	var cover := PanelContainer.new()
	cover.name = "DetailCover"
	cover.position = Vector2(40, 16)
	cover.size = Vector2(560, 328)
	cover.add_theme_stylebox_override("panel", Notebook._skin_hi("ur_book_cover", Notebook._box(Notebook.COVER, Notebook.COVER_EDGE, 2, 5)))
	layer.add_child(cover)
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 5)
	cover.add_child(spread)
	var left: VBoxContainer = Notebook._sheet(farm, spread, 1.0, "", "", true)
	var right: VBoxContainer = Notebook._sheet(farm, spread, 1.08, "", "", false)
	left.name = "DetailLeft"
	right.name = "DetailRight"
	layer.set_meta("left", left)
	layer.set_meta("right", right)
	# 右页底下固定一排操作（2026-11-16）：原来这排按钮排在滚动区的最后，招式卡一多就要往下滚才看得到“练习赛”“放进虫包”。
	# 页面是 纸 > 竖排 > 滚动区 > 正文：页脚加在竖排里、滚动区下面。
	var foot := VBoxContainer.new()
	foot.name = "DetailFoot"
	foot.add_theme_constant_override("separation", 2)
	right.get_parent().get_parent().add_child(foot)
	layer.set_meta("foot", foot)
	var stage := Stage.new()
	stage.name = "DetailStage"
	stage.farm = farm
	layer.set_meta("stage", stage)
	farm.settings.fit_window(layer)
	_fill(farm)
	UiMotion.open_panel(cover, shade)
	return layer


## 关掉（关闭按钮、点面板外、取消键）：之后调 on_close(changed)。
static func close(farm) -> void:
	_drop(farm, true)


static func _drop(farm, notify: bool) -> void:
	var layer: Control = farm.insect_detail
	if not is_instance_valid(layer): return
	farm.insect_detail = null
	var done: Callable = layer.get_meta("on_close", Callable())
	var changed := bool(layer.get_meta("changed", false))
	layer.queue_free()
	if notify and done.is_valid(): done.call_deferred(changed)


static func _bug(farm, id: String) -> Dictionary:
	for row in farm.state.get("insects", []):
		if str(row.get("id", "")) == id: return row
	if farm.session!=null:
		var info: Dictionary = farm.session.fusion_information(id)
		if not info.is_empty(): info.stored = true
		return info
	return {}


## 重画两页（命令做完、换语言后）。活的虫那一块不重建，动作接着放。
static func _fill(farm) -> void:
	var layer: Control = farm.insect_detail
	if not is_instance_valid(layer): return
	var id := str(layer.get_meta("insect_id"))
	var bug := _bug(farm, id)
	if bug.is_empty():
		close(farm)
		return
	var left: VBoxContainer = layer.get_meta("left")
	var right: VBoxContainer = layer.get_meta("right")
	var foot: VBoxContainer = layer.get_meta("foot")
	var stage: Stage = layer.get_meta("stage")
	if stage.get_parent() != null: stage.get_parent().remove_child(stage)
	for page in [left, right, foot]:
		for child in page.get_children():
			page.remove_child(child)
			child.queue_free()
	_left(farm, left, bug, stage)
	if bug.has("fusion_plan"):
		_harmony(farm,right,farm.session.fusion_information(id))
	if bug.get("stored",false):
		right.add_child(_skills(farm,bug))
		return
	_right(farm, right, bug)
	foot.add_child(Notebook._rule())
	foot.add_child(_actions(farm, bug))


# ---------------------------------------------------------------- 左页
static func _left(farm, page: VBoxContainer, bug: Dictionary, stage: Stage) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	var back := _icon_button(farm, "ur_arrow_l", Loc.t("ui.insect_detail.close"), close.bind(farm))
	back.name = "detail_close"
	top.add_child(back)
	# 名字（2026-11-16 能取名字）：取了名字写名字，底下一行小字带虫种名；旁边一支笔是改名。
	var nick := str(bug.get("nickname", ""))
	var name_label := Notebook._title(farm, farm._bug_shown(bug), 15)
	name_label.name = "detail_name"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	top.add_child(name_label)
	var rename := _icon_button(farm, "ur_act_pen", Loc.t("ui.insect_detail.rename"), farm.show_insect_rename.bind(str(bug.get("id", ""))))
	rename.name = "detail_rename"
	rename.focus_mode = Control.FOCUS_ALL
	top.add_child(rename)
	var level := Notebook._ink(farm, Loc.t("ui.insect_detail.level", {"level": int(bug.get("level", 1))}), 10, RED)
	level.name = "detail_level"
	level.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(level)
	page.add_child(top)
	if nick != "":
		var kind := Notebook._ink(farm, Loc.insect(str(bug.get("name", ""))), 9, INK.lightened(0.3))
		kind.name = "detail_species"
		page.add_child(kind)
	stage.show_bug(bug)
	page.add_child(stage)
	# 体型、标记印章（和斗虫名牌同一套），鼠标停上去看名字和说明
	var tags: Array = farm._insect_tags(bug)
	var size_value := float(GameConfig.insect_size(str(bug.get("name", ""))))
	if bug.has("fusion_plan"): size_value = farm.session.InsectLife.FusionEngine.SCALES[int(bug.fusion_plan.grade)-1]
	var marks := HFlowContainer.new()
	marks.name = "detail_badges"
	marks.add_theme_constant_override("h_separation", 4)
	marks.add_theme_constant_override("v_separation", 2)
	if InsectBadges.size_level(size_value) > 0: marks.add_child(InsectBadges.size_chip(size_value, farm.settings.ui_size(14)))
	if not tags.is_empty(): marks.add_child(InsectBadges.chips(tags, farm.font, farm.settings.ui_size(14)))
	for word in bug.get("mark_names", []).filter(func(m): return str(m) == "名门"):
		var mark := Notebook._ink(farm, str(word), 9, FADED)
		mark.autowrap_mode = TextServer.AUTOWRAP_OFF
		marks.add_child(mark)
	if bug.get("in_bag", false):
		var bag := Notebook._pic(UiSkin.tex("icon_bag"), Vector2(13, 13))
		bag.tooltip_text = Loc.t("ui.insect_detail.in_bag")
		bag.mouse_filter = Control.MOUSE_FILTER_STOP
		marks.add_child(bag)
	var flight := Notebook._ink(farm, Loc.t("ui.insect_detail.flight_" + str(bug.get("flight_tier", "none"))), 9, INK)
	flight.name = "detail_flight"
	flight.autowrap_mode = TextServer.AUTOWRAP_OFF
	var paper := Notebook._box(Color("f4e7c4"), Color("aa895b"), 1, 0)
	paper.set_corner_radius_all(3)
	paper.content_margin_left = 3
	paper.content_margin_right = 3
	flight.add_theme_stylebox_override("normal", paper)
	marks.add_child(flight)
	for badge in marks.get_children():
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	page.add_child(marks)
	# 好感心（满 100 是 10 颗）、体长、经验
	var love := HBoxContainer.new()
	love.name = "detail_affection"
	love.add_theme_constant_override("separation", 4)
	var stars := int(round(float(bug.get("affection", 0)) / 10.0))
	love.add_child(Notebook.hearts(clampi(stars, 0, 10), 9.0))
	love.tooltip_text = Loc.t("ui.insect_detail.affection", {"value": int(bug.get("affection", 0))})
	love.mouse_filter = Control.MOUSE_FILTER_STOP
	page.add_child(love)
	if bug.has("length"):
		page.add_child(Notebook._fact(farm, "ur_ic_ruler", Loc.t("ui.insect_detail.length", {"mm": "%.1f" % (int(bug.length) / 10.0)}), 9))
	page.add_child(_xp_row(farm, bug))
	# 专属特性：一张黄便利贴
	var trait_id := str(farm.session.InsectLife.own_kit(str(bug.get("species", ""))).get("trait", "")) if farm.session != null else ""
	if trait_id != "" and not bug.has("parts"):
		var note := PanelContainer.new()
		note.name = "detail_trait"
		note.add_theme_stylebox_override("panel", Notebook._skin_hi("ur_note", Notebook._box(Color("fbe9a6"), Color("d9b860"), 1, 5)))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		col.add_child(Notebook._ink(farm, Loc.t("battle.trait." + trait_id + ".name"), 10, INK))
		col.add_child(Notebook._ink(farm, Loc.t("battle.trait." + trait_id + ".text"), 8, FADED))
		note.add_child(col)
		page.add_child(note)
	if str(bug.get("passive_name", "")) != "":
		var passive := Notebook._fact(farm, "ur_ic_leaf", Loc.habit(str(bug.passive_name)), 9)
		passive.name = "detail_passive"
		passive.tooltip_text = BattleText.habit_text(bug)
		passive.mouse_filter = Control.MOUSE_FILTER_STOP
		page.add_child(passive)
	# 伤：断了哪里、还要几晚长回；有再生液能马上治
	var hurt: Dictionary = bug.get("injuries", {})
	if not hurt.is_empty():
		var nights := Loc.t("ui.insect_detail.regen_on", {"nights": int(bug.regen)}) if bug.has("regen") else Loc.t("ui.insect_detail.regen_off")
		var row := Notebook._fact(farm, "ur_stat_injury", "%s · %s" % [farm._injury_text(hurt), nights], 9, RED)
		row.name = "detail_injury"
		page.add_child(row)
		if farm._quantity("regen_fluid") > 0:
			page.add_child(_action(farm, "ur_act_pickup", Loc.t("ui.insect_detail.regen"), _run.bind(farm, "insect_regen", {"insect_id": str(bug.id)}), true, "detail_regen"))
	# 住得合不合适（新虫箱才有）
	if bug.has("box_fit") and str(bug.get("box_id", "")) != "":
		var fit := bool(bug.box_fit)
		var home := Notebook._fact(farm, "ur_heart_full" if fit else "ur_heart_empty", Loc.t("ui.insect_detail.box_fit" if fit else "ui.insect_detail.box_unfit"), 9, INK if fit else FADED)
		home.name = "detail_box_fit"
		page.add_child(home)


static func _xp_row(farm, bug: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "detail_xp"
	row.add_theme_constant_override("separation", 4)
	var level := int(bug.get("level", 1))
	var top := 10
	var ratio := 1.0
	if level < top and bug.has("xp"):
		var now := 10 * level * (level - 1)
		var next := 10 * (level + 1) * level
		ratio = clampf(float(int(bug.xp) - now) / float(maxi(1, next - now)), 0.0, 1.0)
		row.tooltip_text = Loc.t("ui.insect_detail.xp", {"now": int(bug.xp) - now, "need": next - now})
	elif level < top:
		ratio = 0.0
	var word := Notebook._ink(farm, Loc.t("ui.insect_detail.xp_short"), 8, FADED)
	word.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(word)
	var bar := Notebook._ink_bar(ratio, 4, Color("6a8f4a"))
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	return row


# ---------------------------------------------------------------- 右页
static func _slot_label(slot: String) -> String:
	if slot.begins_with("L"): return Loc.t("ui.fusion.leg",{"n":slot.substr(1)})
	return Loc.t("ui.fusion.slot."+slot.to_lower())

static func _harmony(farm, page: VBoxContainer, info: Dictionary) -> void:
	var heading := Notebook._title(farm,Loc.t("ui.fusion.score",{"score":int(info.harmony.total)}),13)
	page.add_child(heading)
	var keys := ["ratio","outline","color","balance","retained"]
	var weights: Array = farm.session.InsectLife.fusion_engine().settings.weights
	for i in keys.size():
		var points = info.harmony["items"][i]
		var amount := Loc.t("ui.fusion.unrated") if points==null else "%d / %d" % [int(points),int(weights[i])]
		var line := Notebook._ink(farm,Loc.t("ui.fusion."+keys[i])+"   "+amount,10,INK)
		line.name = "Harmony"+str(i)
		page.add_child(line)
	var sources := VBoxContainer.new()
	var button: Button = farm._button(Loc.t("ui.fusion.sources"),func(): sources.visible = not sources.visible,100)
	page.add_child(button)
	sources.name = "FusionSources"
	sources.hide()
	page.add_child(sources)
	var slots := ["body","head","H","C","A","W1","W2","T","D"]
	var legs: Array = info.fusion_plan.parts.keys().filter(func(k): return str(k).begins_with("L"))
	legs.sort_custom(func(a,b): return int(a.substr(1))<int(b.substr(1)))
	slots.append_array(legs)
	for slot in slots:
		if not info.fusion_plan.parts.has(slot): continue
		var part: Dictionary = info.fusion_plan.parts[slot]
		if part.source==null: continue
		var donor := int(part.donor)
		var label := Loc.t("ui.fusion.source",{"slot":_slot_label(slot),"side":donor+1,"name":farm._bug_shown(info.parents[donor]),"part":_slot_label(str(part.source))})
		sources.add_child(Notebook._ink(farm,label,9,FADED))
	page.add_child(Notebook._rule())

static func _right(farm, page: VBoxContainer, bug: Dictionary) -> void:
	page.add_child(_stats(farm, bug))
	page.add_child(Notebook._rule())
	page.add_child(_feed(farm, bug))
	page.add_child(Notebook._rule())
	page.add_child(_skills(farm, bug))
	var trained: Dictionary = bug.get("training", {})
	if not trained.is_empty():
		var styles := GridContainer.new()
		styles.name = "detail_training"
		styles.columns = 2
		styles.add_theme_constant_override("h_separation", 8)
		for key in STYLES:
			var cell := HBoxContainer.new()
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_theme_constant_override("separation", 3)
			var nm := Notebook._ink(farm, Loc.t("battle.playstyle." + key), 8, FADED)
			nm.autowrap_mode = TextServer.AUTOWRAP_OFF
			cell.add_child(nm)
			var line := Notebook._ink_bar(clampf(float(trained.get(key, 0)) / 10.0, 0.0, 1.0), 3, Color("3f6f8a"))
			line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cell.add_child(line)
			cell.tooltip_text = "%s %d" % [Loc.t("battle.playstyle." + key), int(trained.get(key, 0))]
			cell.mouse_filter = Control.MOUSE_FILTER_STOP
			styles.add_child(cell)
		page.add_child(styles)


## 六项数值：天生的深色、喂出来的浅色，喂养到上限会到哪画一道刻度，后面写数字。
static func _stats(farm, bug: Dictionary) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = "detail_stats"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 1)
	var values: Dictionary = bug.get("stats", {})
	var cap := int(InsectDomain.NOURISH_CAP)
	var rate := float(InsectDomain.NOURISH_RATE)
	var rows := []
	var top := 1.0
	for attr in GameConfig.FEED_ATTRS:
		var total := float(values.get(attr, 0))
		var growth := float(bug.get("growth", {}).get(attr, 0))
		var nourished := float(mini(cap, int(bug.get("nourish", {}).get(attr, 0))))
		var fed := float(bug.get("fed", {}).get(attr, 0)) + nourished * rate * growth
		var full := total - nourished * rate * growth + float(cap) * rate * growth
		rows.append([attr, total, clampf(fed, 0.0, total), full])
		top = maxf(top, maxf(total, full))
	for row in rows:
		var key: String = STAT_KEYS.get(row[0], "hp")
		var icon := UiSkin.tex("ur_stat_" + key)
		var head: Control
		if icon != null: head = Notebook._pic(icon, Vector2(11, 11))
		else:
			head = Notebook._ink(farm, Loc.t("ui.insect_detail.stat_short." + key), 8, FADED)
			head.autowrap_mode = TextServer.AUTOWRAP_OFF
		head.tooltip_text = Loc.t("ui.insect_detail.stat." + key)
		head.mouse_filter = Control.MOUSE_FILTER_STOP
		grid.add_child(head)
		var bar := StatBar.new()
		bar.name = "stat_" + key
		bar.natural = (row[1] - row[2]) / top
		bar.fed = row[2] / top
		bar.cap = row[3] / top
		bar.custom_minimum_size = Vector2(0, 7)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.tooltip_text = Loc.t("ui.insect_detail.stat_tip", {"stat": Loc.t("ui.insect_detail.stat." + key), "value": int(row[1]), "fed": int(round(row[2]))})
		grid.add_child(bar)
		var number := Notebook._ink(farm, str(int(row[1])), 8, INK)
		number.autowrap_mode = TextServer.AUTOWRAP_OFF
		number.custom_minimum_size = Vector2(20, 0)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(number)
	return grid


## 喂食：背包里能喂的一排图标（鼠标停上去写加哪几项），点一个就喂；下面 30 个小格是一生已喂几次。今天喂过整排变灰。
static func _feed(farm, bug: Dictionary) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "detail_feed"
	box.add_theme_constant_override("separation", 2)
	var row := HFlowContainer.new()
	row.name = "detail_foods"
	row.add_theme_constant_override("h_separation", 2)
	var fed_today := bool(bug.get("fed_today", false))
	var foods: Array = farm.state.get("insect_foods", [])
	for food in foods:
		var preview: Dictionary = farm.session.InsectLife.feed_preview(bug, food) if farm.session != null else {}
		var b := Button.new()
		b.name = "food_" + str(food.get("item_id", ""))
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(24, 24)
		b.icon = Notebook.item_icon(farm, str(food.get("item_id", "")))
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.text = "" if b.icon != null else farm._item_name(str(food.item_id)).left(2)
		b.add_theme_font_override("font", farm.font)
		b.add_theme_font_size_override("font_size", farm.settings.ui_size(8))
		for key in ["normal", "hover", "pressed", "disabled"]:
			var s = UiSkin.hi("ur_slot", -1, Color(0.85, 0.85, 0.85) if key == "disabled" else Color.WHITE)
			b.add_theme_stylebox_override(key, s if s != null else Notebook._box(Color("efe4c8"), Color("b39c74"), 1, 1))
		var count := Label.new()
		count.text = str(int(food.get("quantity", 0)))
		count.add_theme_font_override("font", farm.font)
		count.add_theme_font_size_override("font_size", farm.settings.ui_size(8))
		count.add_theme_color_override("font_color", INK)
		count.position = Vector2(15, 11)
		count.add_theme_color_override("font_outline_color", Color("fbf4e2"))
		count.add_theme_constant_override("outline_size", 3)
		b.add_child(count)
		b.tooltip_text = "%s\n%s · %s" % [farm._item_name(str(food.item_id)), farm._preview_points_text(preview), Loc.t("ui.insect_detail.likes" if preview.get("likes", false) else "ui.insect_detail.dislikes")]
		if fed_today: b.modulate = Color(1, 1, 1, 0.45)
		b.pressed.connect(_feed_with.bind(farm, str(bug.id), food, b))
		UiMotion.lively(b, false)
		row.add_child(b)
	if foods.is_empty():
		# 这行字要占满一行再折（2026-11-16）：原来放在横排里没撑开，被挤成一个字一行的竖条，把底下的操作按钮顶出了右页。
		var none := Notebook._ink(farm, Loc.t("ui.insect_detail.no_food"), 8, FADED)
		none.name = "detail_no_food"
		none.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(none)
	box.add_child(row)
	var ticks := HBoxContainer.new()
	ticks.name = "detail_feeds"
	ticks.add_theme_constant_override("separation", 1)
	var used := int(bug.get("feeds", 0))
	for i in FEEDS_LIFE:
		var t := ColorRect.new()
		t.custom_minimum_size = Vector2(4, 4)
		t.color = Color("c9a25a") if i < used else Color(0.54, 0.48, 0.36, 0.25)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ticks.add_child(t)
	ticks.tooltip_text = Loc.t("ui.insect_detail.feeds", {"used": mini(used, FEEDS_LIFE), "total": FEEDS_LIFE})
	ticks.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(ticks)
	return box


## 招式卡：最多四张，专属招盖朱红章；能学招时多一张“学招”卡。
static func _skills(farm, bug: Dictionary) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = "detail_skills"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 2)
	var kinds: Array = bug.get("parts", [bug.get("species", "")])
	var uniques: Array = kinds.map(func(s): return str(farm.session.InsectLife.own_kit(str(s)).get("unique", "")) if farm.session != null else "")
	for skill in bug.get("skill_names", []):
		var card := PanelContainer.new()
		card.name = "skill_" + str(skill)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", Notebook._skin_hi("ur_card", Notebook._box(Color("f8f0da"), Color("c8b48a"), 1, 3)))
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", 2)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 2)
		var nm := Notebook._ink(farm, BattleText.skill_as(str(skill), str(bug.get("species_name", bug.get("name", "")))), 9, INK) # 招名按体形显示
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.add_child(nm)
		if str(skill) in uniques:
			var stamp := Notebook._pic(UiSkin.tex("ur_stamp_rare"), Vector2(12, 12))
			stamp.name = "unique_stamp"
			stamp.modulate = Color(1.0, 0.55, 0.45)
			stamp.tooltip_text = Loc.t("ui.insect_detail.unique")
			stamp.mouse_filter = Control.MOUSE_FILTER_STOP
			line.add_child(stamp)
		body.add_child(line)
		var effect := BattleText.skill_effect(str(skill))
		if not effect.is_empty():
			var description := Notebook._ink(farm, effect, 8, FADED)
			description.name = "SkillEffect"
			description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_child(description)
		card.add_child(body)
		grid.add_child(card)
	var kit: Dictionary = farm.session.InsectLife.own_kit(str(bug.get("species", ""))) if farm.session != null else {}
	var known: Array = bug.get("skill_names", []).map(func(s): return str(s))
	if not bug.has("parts") and str(kit.get("unique", "")) != "" and not str(kit.unique) in known:
		var later := Notebook._ink(farm, Loc.t("ui.insect_detail.unique_at", {"skill": BattleText.skill(str(kit.unique)), "level": int(kit.get("unique_level", 0))}), 8, FADED)
		later.name = "unique_later"
		grid.add_child(later)
	if int(bug.get("learn", 0)) > 0:
		var learn := _action(farm, "ur_stamp_new", Loc.t("ui.insect_detail.learn", {"n": int(bug.learn)}), _learn.bind(farm, str(bug.id)), true, "detail_learn")
		grid.add_child(learn)
	return grid


## 底下一排操作：图标加短字。
static func _actions(farm, bug: Dictionary) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.name = "detail_actions"
	row.add_theme_constant_override("h_separation", 3)
	row.add_theme_constant_override("v_separation", 2)
	var id := str(bug.id)
	var adult := bool(bug.get("adult", true))
	row.add_child(_action(farm, "icon_skills", Loc.t("ui.insect_detail.practice"), _practice.bind(farm), adult, "detail_practice"))
	for style in farm.state.get("train_gear", []):
		var label := Loc.t("ui.insect_detail.train", {"style": BattleText.playstyle(style)})
		row.add_child(_action(farm, TRAIN_ICONS.get(str(style), "ur_train_post"), label, _run.bind(farm, "insect_train", {"insect_id": id, "style": str(style)}), adult and not bug.get("trained_today", false), "detail_train_" + str(style)))
	var bag: Dictionary = farm.state.get("insect_bag", {})
	if not bag.is_empty():
		if bug.get("in_bag", false):
			row.add_child(_action(farm, "ur_bag_out", Loc.t("ui.insect_detail.bag_out"), _run.bind(farm, "insect_bag", {"insect_id": id, "put": false}), true, "detail_bag"))
		else:
			var room: bool = bag.get("ids", []).size() < int(bag.get("slots", 0))
			row.add_child(_action(farm, "ur_bag_in", Loc.t("ui.insect_detail.bag_in"), _run.bind(farm, "insect_bag", {"insect_id": id, "put": true}), adult and room, "detail_bag"))
	var box_id := str(bug.get("box_id", ""))
	if box_id != "" and not _neighbours(farm, box_id).is_empty():
		row.add_child(_action(farm, "ur_box_move", Loc.t("ui.insect_detail.move"), _move_menu.bind(farm, id, box_id), true, "detail_move"))
	var cage: Dictionary = farm.state.get("insect_cage", {})
	if box_id != "" and not cage.is_empty():
		var cage_room := int(cage.get("count", 0)) < int(cage.get("capacity", 0))
		row.add_child(_action(farm, "ur_ic_net", Loc.t("ui.insect_detail.to_cage"), _run.bind(farm, "insect_store", {"insect_id": id, "put": true}), cage_room, "detail_cage"))
	if box_id != "":
		row.add_child(_action(farm, "ur_ic_release", Loc.t("ui.insect_detail.release"), _ask_release.bind(farm, id), not bug.get("in_bag", false), "detail_release"))
	return row


## 同一组里别的还有空位的箱子。
static func _neighbours(farm, box_id: String) -> Array:
	var boxes: Array = farm.state.get("insect_boxes", [])
	var group := ""
	for box in boxes:
		if str(box.get("id", "")) == box_id: group = str(box.get("group", ""))
	if group == "": return []
	return boxes.filter(func(b): return str(b.get("id", "")) != box_id and str(b.get("group", "")) == group and b.get("insect_ids", []).size() < int(b.get("capacity", 0)))


static func _icon_button(farm, icon: String, tip: String, callback: Callable) -> Button:
	var b := Button.new()
	b.icon = UiSkin.tex(icon)
	b.expand_icon = true
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(18, 18)
	b.tooltip_text = tip
	b.pressed.connect(callback)
	UiMotion.lively(b, false)
	return b


static func _action(farm, icon: String, text: String, callback: Callable, enabled: bool, node_name: String) -> Button:
	var b: Button = Notebook._btn(farm, text, callback)
	b.name = node_name
	b.icon = UiSkin.tex(icon)
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 11)
	b.add_theme_font_size_override("font_size", farm.settings.ui_size(8))
	b.custom_minimum_size = Vector2(0, 16)
	b.clip_text = false
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.disabled = not enabled
	return b


# ---------------------------------------------------------------- 操作
## 调会话命令；成功就记“有改动”、刷新面板，失败把原因说出来（会话的错误文本）。
static func _run(farm, action: String, args: Dictionary) -> bool:
	var result: Dictionary = farm._command(action, args)
	var layer: Control = farm.insect_detail
	if not result.get("ok", false): return false
	if is_instance_valid(layer): layer.set_meta("changed", true)
	_fill(farm)
	return true


static func _feed_with(farm, insect_id: String, food: Dictionary, from: Control) -> void:
	var layer: Control = farm.insect_detail
	if not is_instance_valid(layer): return
	var stage: Stage = layer.get_meta("stage")
	if bool(_bug(farm, insect_id).get("fed_today", false)):
		stage.refuse()
		UiMotion.pop(from)
		return
	var start: Vector2 = from.get_global_rect().get_center()
	var icon: Texture2D = from.icon
	var result: Dictionary = farm._command("feed", {"insect_id": insect_id, "item_id": str(food.get("item_id", "")), "quality": int(food.get("quality", 0))})
	if not result.get("ok", false): return
	layer.set_meta("changed", true)
	stage.feed_fly(icon, start)
	_fill(farm)


static func _practice(farm) -> void:
	close(farm)
	# 从虫箱里点的练习：斗虫画面在箱子下面那一层，先把箱子关上（2026-11-16）。
	if is_instance_valid(farm.insect_box_view): farm.insect_box_view.queue_free()
	farm.start_match("practice")


static func _learn(farm, insect_id: String) -> void:
	close(farm)
	farm.show_learn(insect_id, "")


## 搬家：同组别的箱子一张张列出来（名字、几只 / 几只），点一个就搬过去。
static func _move_menu(farm, insect_id: String, box_id: String) -> void:
	var layer: Control = farm.insect_detail
	if not is_instance_valid(layer): return
	var actions: Control = layer.get_meta("foot").get_node_or_null("detail_actions")
	if actions == null: return
	var old := layer.find_child("detail_move_list", true, false)
	if old != null:
		old.queue_free()
		return
	var list := HFlowContainer.new()
	list.name = "detail_move_list"
	list.add_theme_constant_override("h_separation", 3)
	for box in _neighbours(farm, box_id):
		var text := "%s %d/%d" % [str(box.get("name", box.get("kind", ""))), box.get("insect_ids", []).size(), int(box.get("capacity", 0))]
		list.add_child(_action(farm, "ur_box_in", text, _run.bind(farm, "insect_move", {"insect_id": insect_id, "box_id": str(box.id)}), true, "move_" + str(box.id).replace(":", "_").replace(",", "_")))
	actions.get_parent().add_child(list)
	UiMotion.rise(list)


## 放走前确认（面板里一张小卡，不动箱子场景）。
static func _ask_release(farm, insect_id: String) -> void:
	var layer: Control = farm.insect_detail
	if not is_instance_valid(layer) or layer.has_node("ReleaseConfirm"): return
	var card := PanelContainer.new()
	card.name = "ReleaseConfirm"
	card.add_theme_stylebox_override("panel", Notebook._skin_hi("ur_card", Notebook._box(Color("f8f0da"), Color("c8b48a"), 1, 8)))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	var ask := Notebook._ink(farm, Loc.t("ui.insect_detail.release_ask", {"name": farm._bug_shown(_bug(farm, insect_id))}), 10, INK)
	ask.custom_minimum_size = Vector2(190, 0)
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(ask)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 8)
	var yes := _action(farm, "ur_ic_release", Loc.t("ui.insect_detail.release"), _release.bind(farm, insect_id, card), true, "release_yes")
	yes.add_theme_color_override("font_color", RED)
	buttons.add_child(yes)
	buttons.add_child(_action(farm, "ur_arrow_l", Loc.t("ui.insect_detail.keep"), func(): card.queue_free(), true, "release_no"))
	col.add_child(buttons)
	card.add_child(col)
	layer.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	UiMotion.pop(card)


static func _release(farm, insect_id: String, card: Control) -> void:
	card.queue_free()
	_run(farm, "insect_release", {"insect_id": insect_id})


# ---------------------------------------------------------------- 小部件
## 一根数值条：天生的深色段、喂出来的浅色段，喂养上限处一道刻度。比例都相对这只虫最大的那一项。
class StatBar extends Control:
	var natural := 0.0
	var fed := 0.0
	var cap := 0.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.54, 0.48, 0.36, 0.22))
		draw_rect(Rect2(0, 0, w * clampf(natural, 0.0, 1.0), h), NATURAL)
		draw_rect(Rect2(w * clampf(natural, 0.0, 1.0), 0, w * clampf(fed, 0.0, 1.0 - natural), h), FED)
		if cap > natural + fed + 0.005:
			var x := w * clampf(cap, 0.0, 1.0)
			draw_line(Vector2(x, -1), Vector2(x, h + 1), Color(0.72, 0.26, 0.18, 0.8), 1.0)


## 活的虫：淡色底上用斗虫骨架一直放待机；鼠标停上去头转过来；喂食时食物沿弧线飞到嘴边，低头咬几下，冒一颗心。
## 没有骨架的虫用图标轻轻上下浮动。“减少动态效果”打开时停在静止姿势。
class Stage extends Control:
	var farm
	var rig: Node2D
	var icon: Texture2D
	var shown := ""
	var fusion_bounds := Rect2()
	var t := 0.0
	var eat_t := -1.0
	var no_t := -1.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 104)
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_PASS
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func show_bug(bug: Dictionary) -> void:
		var key := str(bug.get("id", "")) + "|" + str(bug.get("name", ""))
		if key == shown: return
		shown = key
		if rig != null: rig.queue_free(); rig = null
		icon = null
		fusion_bounds = Rect2()
		var path: String = farm._individual_rig(bug) if bug.has("fusion_plan") else farm._own_rig(str(bug.get("name", "")))
		if path != "":
			rig = InsectRig.new()
			rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			add_child(rig)
			var look := {"rig": path}
			var motion := InsectMotion.kind_for(str(bug.get("name", "")))
			if motion != "": look["motion"] = motion
			rig.setup(look)
			if bug.has("fusion_plan"):
				rig.pose("idle",0)
				fusion_bounds=InsectFit.box(rig)
			InsectFit.measure(rig)
			rig.scale = Vector2.ONE * InsectFit.scale_for(rig, 70.0)
			if bug.get("shiny", false): rig.material = ActivityCanvas.shiny_material(farm._shiny_turn(str(bug.get("name", ""))))
		else:
			var art_id: String = farm._art_id_by_name(str(bug.get("name", "")), "insect")
			var visual: Dictionary = farm._art_visual(art_id, {"usage": "codex"})
			if visual.is_empty(): visual = farm._art_visual(art_id, {"usage": "icon"})
			if not visual.is_empty(): icon = ContentSprite.icon_texture(visual)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree(): return
		t += 0.0 if UiMotion.reduced else delta
		if eat_t >= 0.0: eat_t += delta
		if no_t >= 0.0: no_t += delta
		if eat_t > 1.6: eat_t = -1.0
		if no_t > 0.7: no_t = -1.0
		if rig != null:
			rig.position = size / 2.0 + Vector2(0, 4)
			rig.rotation = -PI * 0.5
			if fusion_bounds.has_area():
				# 原点在胸部；以完整静姿外框居中，长角和末对足也留在画框内。
				var fit := minf((size.x-16)/fusion_bounds.size.x,(size.y-12)/fusion_bounds.size.y)
				rig.rotation = 0
				rig.scale = Vector2.ONE*maxf(0.001,fit)
				rig.position = size/2.0-fusion_bounds.get_center()*rig.scale
				return
			if eat_t > 0.45 and not UiMotion.reduced:
				rig.pose("eat", eat_t - 0.45)
			else:
				rig.pose("idle", t)
			var mouse := get_local_mouse_position()
			if Rect2(Vector2.ZERO, size).has_point(mouse) and rig.head != null:
				var look := (mouse - rig.position).angle() - rig.rotation + PI * 0.5
				rig.head.rotation += clampf(wrapf(look, -PI, PI), -0.35, 0.35)
			if no_t >= 0.0 and rig.head != null:
				rig.head.rotation += 0.3 * sin(no_t * TAU * 2.5)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(6, 2), size - Vector2(12, 4))
		draw_rect(r, Color(0.78, 0.86, 0.74, 0.35))
		draw_circle(size / 2.0 + Vector2(-20, 6), size.y * 0.42, Color(0.86, 0.92, 0.8, 0.45))
		draw_circle(size / 2.0 + Vector2(26, -4), size.y * 0.32, Color(0.92, 0.9, 0.78, 0.4))
		if rig == null and icon != null:
			var bob := 0.0 if UiMotion.reduced else 2.0 * sin(t * 2.0)
			var s := minf(size.y - 16.0, 72.0)
			draw_texture_rect(icon, Rect2(size / 2.0 - Vector2(s, s) / 2.0 + Vector2(0, bob), Vector2(s, s)), false)

	## 食物沿弧线飞到虫嘴边，到了虫低头咬几下，冒一颗心。
	func feed_fly(tex: Texture2D, from_global: Vector2) -> void:
		if tex == null: eat_t = 0.45; _heart(); return
		var food := TextureRect.new()
		food.texture = tex
		food.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		food.size = Vector2(14, 14)
		food.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var layer: Control = farm.insect_detail
		layer.add_child(food)
		var a: Vector2 = from_global - layer.get_global_rect().position - food.size / 2.0
		var b: Vector2 = get_global_rect().get_center() - layer.get_global_rect().position - food.size / 2.0 + Vector2(-14, 0)
		var top := Vector2((a.x + b.x) / 2.0, minf(a.y, b.y) - 40.0)
		eat_t = 0.0
		if UiMotion.reduced:
			food.queue_free()
			_heart()
			return
		var tw := food.create_tween()
		tw.tween_method(func(u: float): food.position = a.lerp(top, u).lerp(top.lerp(b, u), u), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE)
		tw.tween_property(food, "modulate:a", 0.0, 0.5)
		tw.tween_callback(food.queue_free)
		get_tree().create_timer(0.9).timeout.connect(_heart)

	func refuse() -> void:
		no_t = 0.0

	func _heart() -> void:
		if not is_inside_tree(): return
		var heart := TextureRect.new()
		heart.texture = UiSkin.tex("emotes_heart")
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.size = Vector2(14, 14)
		heart.position = size / 2.0 + Vector2(-7, -34)
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(heart)
		var tw := heart.create_tween()
		if UiMotion.reduced:
			tw.tween_interval(0.35)
			tw.tween_property(heart, "modulate:a", 0.0, 0.12)
		else:
			tw.tween_property(heart, "position:y", heart.position.y - 12.0, 0.8)
			tw.parallel().tween_property(heart, "modulate:a", 0.0, 0.8).set_delay(0.3)
		tw.tween_callback(heart.queue_free)
