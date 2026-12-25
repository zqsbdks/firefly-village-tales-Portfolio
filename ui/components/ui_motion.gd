extends RefCounted
## 界面动画（2026-11-11 界面重设计，共用组件；每种动画的时长和缓动见 docs/gameplay/界面重设计.md 第四节）。
## 全是静态函数，拿一个 Control 来加效果，手账、弹窗、商店、斗虫画面都能直接用：
##   UiMotion.lively(按钮或卡片)    悬停（或手柄、键盘焦点落上去）放大到 1.05 倍并扫一道光，按下缩到 0.95、松开回弹
##   UiMotion.open_panel(面板)      弹窗从下面滑进来
##   UiMotion.open_book(本子)       手账翻开
##   UiMotion.flip(纸页, 往前翻)    翻页
##   UiMotion.stagger(列表容器)     列表逐条进场
##   UiMotion.roll(标签, 旧, 新)    数字滚动
##   UiMotion.stamp(印章)           盖章落下
##   UiMotion.pop(图标)             获得物品时弹一下
## reduced 为真（设置“减少动态效果”）时放大、位移、翻页、扫光都不做，只留很短的淡入，数字直接跳到结果。
## 动画不挡输入：都是补间，点击照样生效。

static var reduced := false

const HOVER_SCALE := 1.05
const PRESS_SCALE := 0.95


static func lively(c: Control, sheen := true) -> void:
	if c == null or c.has_meta("ui_lively"): return
	c.set_meta("ui_lively", true)
	c.mouse_entered.connect(_hover.bind(c, true, sheen))
	c.mouse_exited.connect(_hover.bind(c, false, sheen))
	c.focus_entered.connect(_hover.bind(c, true, sheen))
	c.focus_exited.connect(_hover.bind(c, false, sheen))
	if c is BaseButton:
		c.button_down.connect(_press.bind(c, true))
		c.button_up.connect(_press.bind(c, false))


static func _usable(c: Control) -> bool:
	return is_instance_valid(c) and c.is_inside_tree() and not (c is BaseButton and c.disabled)


static func _tween(c: Control, key: String) -> Tween:
	if c.has_meta("ui_tween_" + key):
		var old = c.get_meta("ui_tween_" + key)
		if old is Tween and old.is_valid(): old.kill()
	var t := c.create_tween()
	c.set_meta("ui_tween_" + key, t)
	return t


static func _hover(c: Control, on: bool, sheen: bool) -> void:
	if reduced or not is_instance_valid(c) or not c.is_inside_tree(): return
	if on and not _usable(c): return
	c.set_meta("ui_hovered", on)
	c.pivot_offset = c.size / 2.0
	c.z_index = 1 if on else 0
	if on:
		_tween(c, "scale").tween_property(c, "scale", Vector2.ONE * HOVER_SCALE, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if sheen: _sheen(c)
	else:
		_tween(c, "scale").tween_property(c, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


static func _press(c: Control, down: bool) -> void:
	if reduced or not _usable(c): return
	c.pivot_offset = c.size / 2.0
	if down:
		_tween(c, "scale").tween_property(c, "scale", Vector2.ONE * PRESS_SCALE, 0.06)
	else:
		var back := HOVER_SCALE if c.get_meta("ui_hovered", false) else 1.0
		_tween(c, "scale").tween_property(c, "scale", Vector2.ONE * back, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 一道斜 20 度、宽为高度一半的白色半透明光带从左扫到右（0.35 秒）。
static func _sheen(c: Control) -> void:
	var old := c.get_node_or_null("UiSheen")
	if old != null: old.queue_free()
	var clip := Control.new()
	clip.name = "UiSheen"
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.clip_contents = true
	clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var band := ColorRect.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.color = Color(1, 1, 1, 0.25)
	var h := maxf(c.size.y, 8.0)
	band.size = Vector2(h * 0.5, h * 2.2)
	band.rotation = deg_to_rad(20.0)
	band.position = Vector2(-h, -h * 0.5)
	clip.add_child(band)
	c.add_child(clip, false, Node.INTERNAL_MODE_BACK)
	var t := clip.create_tween()
	t.tween_property(band, "position:x", c.size.x + h * 0.6, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(clip.queue_free)


## 弹窗打开：从下方 12 像素、0.96 倍、透明滑到位（0.18 秒）；shade 是后面的暗幕，一起淡入。
static func open_panel(panel: Control, shade: Control = null) -> void:
	if not is_instance_valid(panel) or not panel.is_inside_tree(): return
	panel.modulate.a = 0.0
	var fade := panel.create_tween()
	fade.tween_property(panel, "modulate:a", 1.0, 0.12 if reduced else 0.18)
	if is_instance_valid(shade):
		var shade_to := shade.modulate.a
		shade.modulate.a = 0.0
		shade.create_tween().tween_property(shade, "modulate:a", shade_to, 0.12 if reduced else 0.18)
	if reduced or panel.has_meta("fit_content"): return  # 按内容收高的窗口每帧自己居中，只淡入不滑（2026-11-16）
	var home := panel.position
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2.ONE * 0.96
	panel.position = home + Vector2(0, 12)
	var t := panel.create_tween().set_parallel(true)
	t.tween_property(panel, "position", home, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 手账翻开：本子从中缝向两边展开（横向 0.86 → 1），里面的纸页晚一点淡入（0.25 秒）。
static func open_book(book: Control, pages: Array = []) -> void:
	if not is_instance_valid(book) or not book.is_inside_tree(): return
	book.modulate.a = 0.0
	book.create_tween().tween_property(book, "modulate:a", 1.0, 0.12 if reduced else 0.16)
	if reduced: return
	book.pivot_offset = book.size / 2.0
	book.scale = Vector2(0.86, 0.97)
	book.create_tween().tween_property(book, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for page in pages:
		if not is_instance_valid(page): continue
		page.modulate.a = 0.0
		var t: Tween = page.create_tween()
		t.tween_interval(0.05)
		t.tween_property(page, "modulate:a", 1.0, 0.2)


## 翻页（0.28 秒）：forward 为真是往后翻（右页掀到左边，左页从中缝展开），否则右页从中缝展开；纸面上压一道淡淡的影子。
static func flip(left: Control, right: Control, forward: bool) -> void:
	var page: Control = left if forward else right
	if reduced or not is_instance_valid(page) or not page.is_inside_tree(): return
	page.pivot_offset = Vector2(page.size.x if forward else 0.0, page.size.y / 2.0)
	page.scale = Vector2(0.05, 1.0)
	page.modulate = Color(0.78, 0.74, 0.68)
	var t := page.create_tween().set_parallel(true)
	t.tween_property(page, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(page, "modulate", Color.WHITE, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## 列表逐条进场：每条淡入并从 0.94 倍长到位（0.16 秒），相邻两条隔 0.03 秒，最多排 12 条，后面的一起出。
static func stagger(list: Node, limit := 12) -> void:
	if not is_instance_valid(list) or not list.is_inside_tree(): return
	var i := 0
	for child in list.get_children():
		if not child is Control or not child.visible: continue
		var c: Control = child
		c.modulate.a = 0.0
		var t := c.create_tween()
		t.tween_interval(0.03 * mini(i, limit))
		if reduced:
			t.tween_property(c, "modulate:a", 1.0, 0.1)
		else:
			t.tween_callback(_shrink.bind(c, 0.94))
			t.tween_property(c, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			t.parallel().tween_property(c, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		i += 1


## 数字滚动：从 from 滚到 to（0.4 秒，差得少时 0.2 秒）；format 里用 %d 放数字。
static func roll(label: Label, from: int, to: int, format := "%d") -> void:
	if not is_instance_valid(label): return
	if reduced or from == to or not label.is_inside_tree():
		label.text = format % to
		return
	label.text = format % from
	var t := label.create_tween()
	t.tween_method(_set_number.bind(label, format), float(from), float(to), 0.2 if absi(to - from) < 10 else 0.4).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


static func _set_number(value: float, label: Label, format: String) -> void:
	if is_instance_valid(label): label.text = format % roundi(value)


static func _shrink(c: Control, to: float) -> void:
	if not is_instance_valid(c): return
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2.ONE * to


## 盖章：从 1.4 倍、透明落到 1.0（0.18 秒），略歪几度像手盖的。
static func stamp(mark: Control, tilt_degrees := -6.0) -> void:
	if not is_instance_valid(mark) or not mark.is_inside_tree(): return
	mark.pivot_offset = mark.size / 2.0
	mark.rotation = deg_to_rad(tilt_degrees)
	if reduced: return
	mark.scale = Vector2.ONE * 1.4
	mark.modulate.a = 0.0
	var t := mark.create_tween().set_parallel(true)
	t.tween_property(mark, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(mark, "modulate:a", 1.0, 0.12)


## 弹一下（获得物品、选中格子）：0.7 → 1.1 → 1.0 倍（0.22 秒）。
static func pop(c: CanvasItem) -> void:
	if reduced or not is_instance_valid(c) or not c.is_inside_tree(): return
	if c is Control: c.pivot_offset = c.size / 2.0
	c.scale = Vector2.ONE * 0.7
	var t := c.create_tween()
	t.tween_property(c, "scale", Vector2.ONE * 1.1, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "scale", Vector2.ONE, 0.09)


## 淡入并上移 6 像素（提示、纸条，0.2 秒）。
static func rise(c: Control) -> void:
	if not is_instance_valid(c) or not c.is_inside_tree(): return
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.12 if reduced else 0.2)
	if reduced: return
	var home := c.position
	c.position = home + Vector2(0, 6)
	c.create_tween().tween_property(c, "position", home, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
