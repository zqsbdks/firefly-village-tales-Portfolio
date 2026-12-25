extends Control
## 好感剧情的演出（2026-11-07，色块占位）：开场标题，底部对话框一句一句放旁白、台词、画外音，换场时黑幕写地点，
## 选项一行一个按钮；点一下或按 E、空格、回车往下，按数字键选选项。时间在演出时停住，出场的人由 farm 摆到玩家身边。
## 剧情数据见 runtime/heart_events.gd；演完把选过的选项交给 farm 提交 story_finish（看完才记，中途退出下回重演）。
const HeartEvents = preload("res://runtime/heart_events.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const FocusNav = preload("res://ui/components/focus_nav.gd")
const INK = Color("294d52")
const PAPER = Color("f4ecd1")
const NARRATION = Color("6b5a3e")

var farm
var event_id := ""
var data := {}
var queue: Array = []
var choices: Array = []
var chosen: Array = []
var current := {}
var waiting_choice := false
var shown_options: Array = []  # 这次排出来的选项（原始序号）：选项带条件（if_seen 等）时只排满足的，存档里记的仍是原始序号
var curtain := ""
var shade: ColorRect
var curtain_label: Label
var box: PanelContainer
var face: TextureRect
var name_label: Label
var text_label: Label
var hint_label: Label
var options: VBoxContainer
var shown := 0
## 演出里摆着动作的人：编号 → 还剩几句收回（-1：摆到站起来、换场或演完）。
var posed := {}
## 演出时的曲子（2026-11-08）：好感剧情温馨曲，开场标题曲，联合祭典节日曲，隐藏结局神秘曲；剧情数据里写了 music 就用它的。
var music_id := ""
## 逐字出字（2026-11-08，像星露谷那样）：一秒约 32 个字，边出边“嘀嘀”响；没出完时点一下先出完整句，再点才往下。
const TYPE_SPEED := 32.0
var typing := false
var type_t := 0.0
## 整段跳过（2026-11-11 主线报告：开场 23 句、隐藏结局 34 句只能一句句点）：右上角“跳过”点两下，或长按 Esc（手柄长按 Back）。
## 一直翻到下一个选项或演完；碰到选项停下让玩家自己选，不替你选。
const SKIP_HOLD := 0.8
var skip_button: Button
var skip_armed := 0.0       # 点了一下“跳过”，这么多秒内再点一下就跳
var skip_held := -1.0       # 长按跳过键按了多久；<0 是没按着
var skip_key := ""          # 正按着的是哪个：键盘 Esc 记 "esc"，手柄 Back 记 "pad"
## 剧情数据没标表情（2026-11-08 查过：6000 多句都没有 face），按这句台词和前一句旁白里的字认：换立绘表情、头上冒泡泡。
const FACE_WORDS := [
	["surprised", ["惊", "吓", "愣住", "瞪大", "什么？", "诶？", "咦", "欸？"]],
	["angry", ["生气", "气鼓鼓", "瞪了", "哼", "怒", "可恶"]],
	["shy", ["脸红", "害羞", "不好意思", "低下头", "耳朵红", "小声"]],
	["happy", ["哈哈", "大笑", "笑出声", "开心", "高兴", "太好了", "欢呼"]],
	["smile", ["笑", "抿嘴", "温柔"]],
]
const SAD_WORDS := ["哭", "泪", "难过", "叹了口气", "叹气", "低落", "哽咽"]
const EMOTE_OF := {"surprised": "surprise", "angry": "angry", "shy": "heart", "happy": "happy"}
## 旁白提到这些就配音效（只配第一处，压低一点）。
const NARR_SFX := [
	[["推开门", "拉开门", "门开了", "开门", "拉门"], "door_open"], [["关上门", "关门"], "door_close"], [["敲门", "敲了敲"], "door_knock"],
	[["风铃"], "furin_ring"], [["铃铛", "摇铃"], "shrine_bell"], [["钟声", "敲响了钟", "敲了一下钟"], "temple_bell"], [["烟花", "花火"], "firework_boom"], [["打雷", "雷声"], "thunder"],
	[["猫"], "cat_meow"], [["狗", "汪汪"], "dog_bark"], [["鸡叫", "母鸡"], "chicken"], [["拍手", "鼓掌", "合掌"], "clap"],
	[["倒茶", "倒水", "斟"], "water_pour"], [["咬了一口", "吃了一口"], "eat_crunch"], [["喝了一口", "一口喝"], "drink_gulp"],
	[["扑通", "落水", "水花"], "splash"], [["拆开信", "信封", "翻开", "纸页"], "letter_open"], [["锤", "敲打"], "hammer"],
	[["抛竿", "甩竿"], "rod_cast"], [["萤火虫"], "item_pickup"],
]
var last_narr := ""
var _say_style: StyleBox
var _narr_style: StyleBox
var _name_gap: Control


func _audio() -> Node:
	return farm._audio() if is_instance_valid(farm) and farm.has_method("_audio") else null


func _snd(id: String, ui := true) -> void:
	var audio = _audio()
	if audio == null: return
	if ui: audio.ui(id)
	else: audio.sfx(id)


## data：剧情数据（heart_events.json 的一段，或婚礼这类现编的过场）；backdrop 为 true 时整段压暗背景（剧情不在眼前这张图时用）。
func setup(owner_farm, id: String, event_data: Dictionary) -> void:
	farm = owner_farm
	event_id = id
	data = event_data
	queue = data.get("lines", []).duplicate(true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	music_id = str(data.get("music", "heart" if int(data.get("heart", 0)) > 0 else ("title" if "opening" in id else ("festival" if "joint" in id else ("mystery" if "hidden" in id else "heart")))))
	var audio = _audio()
	if audio != null: audio.push_music(music_id)
	if audio != null and id == "wedding": audio.jingle("love_wed")  # 婚礼开场的短乐句（2026-11-11）
	if int(data.get("heart", 0)) <= 0:
		_curtain("%s\n%s" % [str(data.get("title", "")), str(farm.session.Village.name_of(str(data.get("npc", ""))))])
		return
	_curtain(preload("res://runtime/localization.gd").t("ui.story.curtain_heart", {"npc": str(farm.session.Village.name_of(str(data.get("npc", "")))), "heart": int(data.get("heart", 0)), "title": str(data.get("title", ""))}))


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", farm.font)
	# 无障碍“对话字号”（2026-11-09）：剧情字幕跟着设置放大
	label.add_theme_font_size_override("font_size", farm.settings.dialog_size(size) if farm != null and "settings" in farm else size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _build() -> void:
	shade = ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.05, 0.92)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	curtain_label = _label(15, Color("fff2cc"))
	curtain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	curtain_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	curtain_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(curtain_label)
	# 说话人的半身立绘立在对话框左上方，胸口截断处压在框后面（farm.portrait()；画外音、旁白、选项时不显示）。
	face = TextureRect.new()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_SCALE
	face.position = Vector2(52, 146)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(face)
	box = PanelContainer.new()
	box.position = Vector2(40, 262)
	box.size = Vector2(560, 90)
	# 界面美术（2026-11-16 换新手账对白框 ur_dialogue / 旁白框 ur_dialogue_narration；图缺了退回旧框或纯色框）。
	_say_style = UiSkin.hi("ur_dialogue")
	_narr_style = UiSkin.hi("ur_dialogue_narration")
	var use_hi := _say_style != null
	var style: StyleBox = _say_style
	if style == null:
		style = UiSkin.box("ui_dialogue", 12)
		if style != null:
			style = style.duplicate()
			style.content_margin_top = 22
			style.content_margin_bottom = 8
		else:
			style = StyleBoxFlat.new()
			style.bg_color = PAPER
			style.border_color = Color("34585a")
			style.set_border_width_all(3)
			for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]: style.set_content_margin(side, 9)
		_say_style = style
	if _narr_style == null: _narr_style = _say_style
	box.add_theme_stylebox_override("panel", style)
	add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	box.add_child(column)
	if use_hi:
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(holder)
		name_label = _label(10, Color("3b2a1a"))
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.position = Vector2(2, -2)
		name_label.size = Vector2(56, 16)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(name_label)
		_name_gap = Control.new()
		_name_gap.custom_minimum_size = Vector2(0, 16)
		_name_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(_name_gap)
	elif style is StyleBoxTexture:
		# 名字写在框左上角的名字牌里（2026-11-09）：牌子在贴图的上边距里，用一个不占位的空节点挂着，跟着框一起显示、藏起。
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(holder)
		name_label = _label(10, Color("fffbea"))
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_label.add_theme_color_override("font_outline_color", Color("2b4a4e"))
		name_label.add_theme_constant_override("outline_size", 3)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.position = Vector2(22 - style.content_margin_left, 3 - style.content_margin_top)
		name_label.size = Vector2(52, 14)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(name_label)
	else:
		name_label = _label(12, INK)
		column.add_child(name_label)
	text_label = _label(11, INK)
	text_label.custom_minimum_size = Vector2(540, 34)
	column.add_child(text_label)
	options = VBoxContainer.new()
	options.add_theme_constant_override("separation", 3)
	column.add_child(options)
	hint_label = _label(8, NARRATION)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label.text = _continue_hint()
	column.add_child(hint_label)
	skip_button = Button.new()
	skip_button.name = "StorySkip"
	skip_button.text = preload("res://runtime/localization.gd").t("ui.story.skip")
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.add_theme_font_size_override("font_size", 9)
	skip_button.position = Vector2(572, 6)
	skip_button.custom_minimum_size = Vector2(60, 16)
	skip_button.pressed.connect(_skip_pressed)
	add_child(skip_button)


## 黑幕：开场标题、换场写地点；点一下撤掉，接着演。
func _curtain(text: String) -> void:
	_snd("scene_change", false)
	curtain = text
	curtain_label.text = text
	shade.visible = true
	box.visible = false
	face.texture = null


func _visible_line(line: Dictionary) -> bool:
	if line.has("if_chose") and not chosen.any(func(t): return str(line.if_chose) in str(t)): return false
	if line.has("if_seen") and not farm.session.story_seen(str(line.if_seen)): return false
	if line.has("if_unseen") and farm.session.story_seen(str(line.if_unseen)): return false
	return true


func _start_typing() -> void:
	if DisplayServer.get_name() == "headless" or _speed() <= 0.0:  # 自动测试里、设置成“一下全出”时整句直接出，一点一句
		text_label.visible_characters = -1
		return
	text_label.visible_characters = 0
	typing = true
	type_t = 0.0


func _process(delta: float) -> void:
	_skip_tick(delta)
	if not typing: return
	type_t += delta
	var n := int(type_t * _speed())
	if n >= text_label.get_total_character_count():
		text_label.visible_characters = -1
		typing = false
		return
	if n > text_label.visible_characters and n % 3 == 0: _snd("dialog_blip")
	text_label.visible_characters = n


## 逐字出字的速度跟设置走（farm.text_speed，2026-11-09），没有就用默认。
func _speed() -> float:
	return float(farm.text_speed) if farm != null and "text_speed" in farm else TYPE_SPEED


## 按字认表情：返回立绘表情（normal/smile/happy/angry/shy/surprised）。
static func face_of(text: String) -> String:
	for row in FACE_WORDS:
		for w in row[1]:
			if w in text: return row[0]
	return "normal"


static func sound_of(text: String) -> String:
	for row in NARR_SFX:
		for w in row[0]:
			if w in text: return row[1]
	return ""


func advance() -> void:
	if waiting_choice: return
	if typing:  # 没出完先出完整句
		text_label.visible_characters = -1
		typing = false
		return
	if curtain != "":
		curtain = ""
		shade.visible = data.get("backdrop", false)
		curtain_label.text = ""
		box.visible = true
	var line := _next_line()
	if not line.is_empty():
		_show(line)
	else:
		_finish()


## 正常翻页和跳过共用：展开当前关系的一支，随后接回公共后文。
func _next_line() -> Dictionary:
	while not queue.is_empty():
		var line: Dictionary = queue.pop_front()
		if not _visible_line(line): continue
		if not line.has("if"): return line
		var branch := "lines" if farm.session.story_partner_matches(line["if"]) else "else"
		queue = line.get(branch, []) + queue
	return {}


## 旁白标了动作（heart_events.json 的 acts，tools/data/build_heart_events.py 按动作词标的，2026-11-08）：让出场的人照着摆；
## 一下子的动作（once）摆这句和下一句，其余摆到站起来、换场或演完。
func _act(line: Dictionary) -> void:
	for who in posed.keys():
		if int(posed[who]) > 0:
			posed[who] = int(posed[who]) - 1
			if int(posed[who]) == 0: _pose(who, -1, -1)
	if str(line.get("t", "")) == "scene":
		for who in posed.keys(): _pose(who, -1, -1)
		return
	for act in line.get("acts", []):
		var who := str(act.get("who", ""))
		var pose := int(act.get("pose", -1))
		var prop := int(act.get("prop", -1))
		_pose(who, pose, prop)
		if pose >= 0 or prop >= 0: posed[who] = 2 if act.get("once", false) else -1


func _pose(who: String, pose: int, prop: int) -> void:
	if is_instance_valid(farm) and farm.has_method("story_pose"): farm.story_pose(who, pose, prop)
	if pose < 0 and prop < 0: posed.erase(who)


func _exit_tree() -> void:
	for who in posed.keys(): _pose(who, -1, -1)
	var audio = _audio()
	if audio != null and music_id != "": audio.pop_music(music_id)


func _show(line: Dictionary) -> void:
	current = line
	shown += 1
	_act(line)
	for child in options.get_children():
		options.remove_child(child)
		child.queue_free()
	text_label.visible = str(line.get("t", "")) != "choice"
	_fit_box.call_deferred()
	face.texture = null
	var mood := ""
	if str(line.get("t", "")) == "say":
		var said := HeartEvents.text(str(line.get("text", "")))
		mood = str(line.get("face", face_of(said + "|" + last_narr)))
		var who_id := str(line.get("who", ""))
		var emote := str(EMOTE_OF.get(mood, ""))
		for w in SAD_WORDS:
			if w in said or w in last_narr: emote = "sad"
		if emote != "" and who_id != "" and "emotes" in farm and farm.emotes != null: farm.emotes.trigger(who_id, emote, 1)
		last_narr = ""
	elif str(line.get("t", "")) == "narr":
		last_narr = HeartEvents.text(str(line.get("text", "")))
		var cue := sound_of(last_narr)
		var audio = _audio()
		if cue != "" and audio != null: audio.sfx(cue, -6.0)
	if str(line.get("t", "")) == "say" and not line.get("off", false) and str(line.get("who", "")) != "":
		face.texture = farm.portrait(str(line.who), mood if mood != "" else "normal")
		face.modulate.a = 0.0
		create_tween().tween_property(face, "modulate:a", 1.0, 0.18)
		if face.texture != null:  # 高 124，按图的宽高比定宽，底边压进框里 8
			face.size = Vector2(124.0 * face.texture.get_width() / face.texture.get_height(), 124.0)
	const Loc = preload("res://runtime/localization.gd")
	match str(line.get("t", "")):
		"scene":
			_curtain(Loc.t("ui.story.curtain_text", {"text": str(line.text)}))
		"choice":
			_snd("ui_notify")
			waiting_choice = true
			name_label.text = Loc.t("ui.story.player_name")
			_sync_box_style(true)
			_fit_name()
			text_label.text = ""
			shown_options = range(line.options.size()).filter(func(i): return _visible_line(line.options[i]))
			hint_label.text = _choice_hint(shown_options.size())
			for k in shown_options.size():
				var i: int = shown_options[k]
				var option: Button = farm._button("%d. %s" % [k + 1, HeartEvents.text(str(line.options[i].text))], choose.bind(i))
				option.name = "option_%d" % k
				options.add_child(option)
			# 用手柄时焦点先落到第一句（2026-11-10 M3-01）：十字键挑、A 选定
			if farm != null and "binds" in farm and farm.binds.last_device == "pad": FocusNav.focus_index(options, 0)
		"say":
			_snd("dialog_next")
			var who := str(line.get("name", ""))
			if line.get("off", false): who = Loc.t("ui.story.offscreen", {"who": who})
			name_label.text = who
			_sync_box_style(who != "")
			_fit_name()
			text_label.add_theme_color_override("font_color", INK)
			text_label.text = HeartEvents.text(str(line.text))
			_start_typing()
			hint_label.text = _continue_hint()
		_:
			name_label.text = ""
			_sync_box_style(false)
			text_label.add_theme_color_override("font_color", NARRATION)
			text_label.text = Loc.t("ui.story.narr_paren", {"text": HeartEvents.text(str(line.get("text", "")))})
			_start_typing()
			hint_label.text = _continue_hint()


func _sync_box_style(has_speaker: bool) -> void:
	if is_instance_valid(box) and _say_style != null and _narr_style != null:
		box.add_theme_stylebox_override("panel", _say_style if has_speaker else _narr_style)
	if is_instance_valid(_name_gap): _name_gap.visible = has_speaker


## 对话框底边贴着画面下沿：选项多了框往上长，不出画面（2026-11-09）；立绘底边跟着压进框里 8。
func _fit_box() -> void:
	if not is_instance_valid(box): return
	box.size = Vector2(560, 0)
	box.size = box.get_combined_minimum_size().max(Vector2(560, 90))
	box.position.y = 352.0 - box.size.y
	face.position.y = box.position.y + 8.0 - 124.0


## 名字牌只有四个字宽：名字长了（加“画外”）字号往下缩，最小 7。
func _fit_name() -> void:
	if name_label.get_parent() is VBoxContainer: return
	var n := name_label.text.length()
	name_label.add_theme_font_size_override("font_size", 10 if n <= 5 else maxi(7, int(52.0 / n)))


func choose(index: int) -> void:
	if not waiting_choice or index < 0 or index >= current.options.size() or not index in shown_options: return
	waiting_choice = false
	choices.append(index)
	chosen.append(str(current.options[index].text))
	for child in options.get_children(): child.queue_free()
	queue = current.options[index].get("lines", []).duplicate(true) + queue
	advance()


func _finish() -> void:
	var done := true
	if is_instance_valid(farm): done = farm.finish_story(event_id, choices)
	if done: queue_free()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()


## 翻到下一个选项或演完（碰到选项停下，不替玩家选）。
func skip_all() -> void:
	_skip_reset()
	if waiting_choice: return
	typing = false
	text_label.visible_characters = -1
	if curtain != "":
		curtain = ""
		shade.visible = data.get("backdrop", false)
		curtain_label.text = ""
		box.visible = true
	var line := _next_line()
	while not line.is_empty():
		if str(line.get("t", "")) == "choice":
			_show(line)
			return
		line = _next_line()
	_finish()


func _skip_pressed() -> void:
	if skip_armed > 0.0:
		skip_all()
		return
	skip_armed = 2.0
	skip_button.text = preload("res://runtime/localization.gd").t("ui.story.skip_confirm")


func _skip_reset() -> void:
	skip_held = -1.0
	skip_key = ""
	skip_armed = 0.0
	if is_instance_valid(skip_button): skip_button.text = preload("res://runtime/localization.gd").t("ui.story.skip")


func _skip_tick(delta: float) -> void:
	if skip_armed > 0.0:
		skip_armed -= delta
		if skip_armed <= 0.0: _skip_reset()
	if skip_held < 0.0: return
	skip_held += delta
	if skip_held >= SKIP_HOLD:
		skip_all()
		return
	var filled := int(skip_held / SKIP_HOLD * 5.0)
	skip_button.text = preload("res://runtime/localization.gd").t("ui.story.skip_hold", {"bar": "■".repeat(filled) + "□".repeat(5 - filled)})


## 每句下面的小字：怎么翻下一句、怎么跳过，按当前设备写。
func _continue_hint() -> String:
	const Loc = preload("res://runtime/localization.gd")
	if farm != null and "binds" in farm and farm.binds.last_device == "pad":
		return Loc.t("ui.story.continue_pad", {"key": farm.binds.key_only("interact")})
	# 继续认互动键（改过键也认），跳过固定长按 Esc（2026-11-15 界面检查 UI-07：原来“E”写死）
	var go: String = farm.binds.key_only("interact") if farm != null and "binds" in farm else "E"
	return Loc.t("ui.story.continue_kb", {"key": go})


## 改过键的“查看互动”“用工具”“手账”键也能翻下一句（2026-11-09 统一动作表）。
func _bound(key: int) -> bool:
	if farm == null or not "binds" in farm: return false
	return farm.binds.has_key("interact", key) or farm.binds.has_key("use_tool", key) or farm.binds.has_key("menu", key)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo: return
	var key: int = event.physical_keycode
	# Esc：点一下照旧翻下一句，长按跳过整段（松开时没到时间才算点一下）
	if key == KEY_ESCAPE:
		if event.pressed:
			skip_held = 0.0
			skip_key = "esc"
		elif skip_key == "esc":
			var tapped := skip_held >= 0.0 and skip_held < SKIP_HOLD
			_skip_reset()
			if tapped and not waiting_choice: advance()
		get_viewport().set_input_as_handled()
		return
	if not event.pressed: return
	var action: String = farm.binds.action_of_key(key) if farm != null and "binds" in farm else ""
	if waiting_choice and key >= KEY_1 and key <= KEY_9:
		if key - KEY_1 < shown_options.size(): choose(shown_options[key - KEY_1])
	elif waiting_choice and (action in ["move_up", "move_down", "move_left", "move_right"] or key in [KEY_UP, KEY_DOWN]):
		input_action(action if action != "" else ("move_up" if key == KEY_UP else "move_down"), true)
	elif waiting_choice and FocusNav.current(options) != null and (key in [KEY_E, KEY_X, KEY_C, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] or _bound(key)):
		FocusNav.activate(options)
	elif key in [KEY_E, KEY_X, KEY_C, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] or _bound(key):
		advance()
	get_viewport().set_input_as_handled()


## 手柄、键盘的动作（2026-11-10 M3-01）：有选项时上下挑、确认选定；没选项时确认翻下一句。
func input_action(action: String, pressed: bool) -> bool:
	if action == "journal":  # 手柄 Back 长按跳过整段
		if pressed:
			skip_held = 0.0
			skip_key = "pad"
		elif skip_key == "pad": _skip_reset()
		return true
	if not pressed: return false
	if waiting_choice:
		if action in ["move_up", "move_left", "move_down", "move_right"]:
			# 选项按顺序挑（选项一行排开、也可能折行，不按屏幕方向找）
			var count := FocusNav.focusables(options).size()
			var at := FocusNav.index_of(options, FocusNav.current(options))
			var step := -1 if action in ["move_up", "move_left"] else 1
			FocusNav.focus_index(options, 0 if at < 0 else clampi(at + step, 0, count - 1))
			return true
		if action in ["interact", "use_tool"]:
			if FocusNav.current(options) == null: FocusNav.focus_index(options, 0)
			else: FocusNav.activate(options)
			return true
		return action == "menu"  # 有选项时返回键不替你选，也不跳过
	if action in ["interact", "use_tool", "menu"]:
		advance()
		return true
	return false


## 选项提示随设备：手柄写“十字键挑、A 选”，键鼠写数字键。
func _choice_hint(count: int) -> String:
	const Loc = preload("res://runtime/localization.gd")
	if farm != null and "binds" in farm and farm.binds.last_device == "pad":
		return Loc.t("ui.story.choice_pad", {"move": farm.binds.prompt("move_up"), "pick": farm.binds.key_only("interact")})
	return Loc.t("ui.story.choice_kb", {"count": count})
