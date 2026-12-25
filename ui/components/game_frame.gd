extends RefCounted
## 小游戏统一外框和结果卡（2026-11-12 界面重设计，共用组件）：钓鱼、翻石头、斗虫、节日小游戏都用这一套，不要各画各的。
## 方案见 docs/gameplay/界面重设计.md 第三节“各小游戏面板”；用法见 docs/systems/界面组件.md。
##   GameFrame.frame(画面, Rect2(...))                         画面四周一圈深棕皮带外框（白缝线、四角铜包角），中间空着露出画面
##   GameFrame.corner_buttons(外框, 暂停回调, 放弃回调)          外框右上角两个圆角标（图标，鼠标停上去写字）；回调给 Callable() 就不放那一个
##   GameFrame.result_card(字体, 标题, 行, 合计, "%+d G", 章)     结果卡：和每日结算同一张收据纸，逐行进场、合计数字滚动、最后盖章

const UiSkin = preload("res://ui/components/ui_skin.gd")
const HiStyle = preload("res://ui/components/hi_style.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Loc = preload("res://runtime/localization.gd")

const INK := Color("3b3326")
const FADED := Color("8a7a5c")


## 外框样式：快捷栏那条皮带（ur_hotbar）的九宫格，中间空着。边宽约左右 22、上下 14 界面像素。
static func frame_style() -> StyleBox:
	var t := UiSkin.tex("ur_hotbar")
	if t == null: return null
	var s := HiStyle.new()
	s.texture = t
	s.margins = [110, 70, 110, 70]
	s.texels = 5.0
	s.hollow = true
	return s


## 给一块画面套外框：在 parent 里放一个铺满 rect 的面板（不挡鼠标），返回它（暂停、放弃角标挂在它上面）。
static func frame(parent: Control, rect: Rect2) -> Panel:
	var p := Panel.new()
	p.name = "GameFrame"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = rect.position
	p.size = rect.size
	var style := frame_style()
	if style != null: p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	return p


## 外框右上角的圆角标：暂停（齿轮）、放弃（门）。没图标的地方不写字，鼠标停上去才有说明（文本表 ui.game.pause / ui.game.quit）。
static func corner_buttons(frame_node: Control, on_pause: Callable, on_quit: Callable, size := 20.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "GameCorner"
	row.add_theme_constant_override("separation", 3)
	for pair in [[on_pause, "icon_settings", "ui.game.pause", "game_pause"], [on_quit, "icon_exit", "ui.game.quit", "game_quit"]]:
		var callback: Callable = pair[0]
		if not callback.is_valid(): continue
		var b := TextureButton.new()
		b.name = str(pair[3])
		b.focus_mode = Control.FOCUS_NONE
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.texture_normal = UiSkin.tex("ur_round")
		b.texture_hover = UiSkin.tex("ur_round_hover")
		b.texture_pressed = UiSkin.tex("ur_round_pressed")
		b.custom_minimum_size = Vector2(size, size)
		b.tooltip_text = Loc.t(str(pair[2]))
		var icon := TextureRect.new()
		icon.texture = UiSkin.tex(str(pair[1]))
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(size, size) * 0.2
		icon.size = Vector2(size, size) * 0.6
		b.add_child(icon)
		b.pressed.connect(callback)
		UiMotion.lively(b, false)
		row.add_child(b)
	frame_node.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 4)
	row.position.y = 2.0
	return row


## 结果卡：一张收据纸（ur_receipt，和每日结算同一套）。
##   rows：每行 {"icon": Texture2D 或 null, "text": "左边的字", "amount": "右边的数"}，逐行进场；
##   total：合计（整数）；total_format 是写法，如 "%+d G"、"%d 条"；空字符串就不写合计；
##   stamp：最后盖的章（ur_stamp_done 完成、ur_stamp_new 新纪录、ur_stamp_legend 传说……），空字符串不盖。
## 字都由调用方从文本表取好再传进来（界面里不写死中文）。返回的卡片自己放进窗口；节点名 result_card / result_total / result_stamp。
static func result_card(font: Font, title: String, rows: Array, total := 0, total_format := "", stamp := "ur_stamp_done", font_size := 11, title_font: Font = null) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "result_card"
	var paper := UiSkin.hi("ur_receipt")
	if paper != null: card.add_theme_stylebox_override("panel", paper)
	var lines := VBoxContainer.new()
	lines.name = "result_lines"
	lines.add_theme_constant_override("separation", 2)
	card.add_child(lines)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	var title_label := _ink(title_font if title_font != null else font, title, font_size + 3)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	if total_format != "":
		var number := _ink(font, total_format % total, font_size + 3)
		number.name = "result_total"
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(number)
		number.ready.connect(func(): UiMotion.roll(number, 0, total, total_format), CONNECT_ONE_SHOT)
	if stamp != "" and UiSkin.tex(stamp) != null:
		var mark := TextureRect.new()
		mark.name = "result_stamp"
		mark.texture = UiSkin.tex(stamp)
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mark.custom_minimum_size = Vector2(26, 26)
		mark.modulate.a = 0.0
		head.add_child(mark)
		# 数字滚完再盖章；补间挂在章自己身上，卡片提前关掉时跟着一起没了
		mark.ready.connect(func():
			var later := mark.create_tween()
			later.tween_interval(0.55)
			later.tween_property(mark, "modulate:a", 1.0, 0.0)
			later.tween_callback(UiMotion.stamp.bind(mark)), CONNECT_ONE_SHOT)
	lines.add_child(head)
	lines.add_child(HSeparator.new())
	for row in rows:
		if not row is Dictionary: continue
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		var icon = row.get("icon")
		if icon is Texture2D:
			var pic := TextureRect.new()
			pic.texture = icon
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			pic.custom_minimum_size = Vector2(14, 14)
			line.add_child(pic)
		var left := _ink(font, str(row.get("text", "")), font_size)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(left)
		if str(row.get("amount", "")) != "":
			var right := _ink(font, str(row.amount), font_size)
			right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			line.add_child(right)
		lines.add_child(line)
	lines.ready.connect(func(): UiMotion.stagger(lines), CONNECT_ONE_SHOT)
	return card


static func _ink(font: Font, text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if font != null: label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", INK)
	return label
