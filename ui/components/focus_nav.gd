extends RefCounted
## 窗口里的焦点（2026-11-10，路线图 M0-03 焦点接口）：手柄在窗口、手账里用十字键或摇杆移动焦点，按“查看互动”键确认。
## 平时按钮不抢焦点（focus_mode 仍是 NONE，免得鼠标点过的按钮被空格再按一次）；第一次用手柄导航时才把这个窗口里的控件设成可聚焦。
## 移动按屏幕位置找最近的一个（不依赖引擎自动邻居，窗口每次重画都能用）；控件在滚动区里时滚到看得见。

## 窗口里能聚焦的控件（看得见、没禁用的按钮和输入框），按树的顺序。
static func focusables(root: Control) -> Array:
	var out := []
	if root == null or not is_instance_valid(root): return out
	for node in root.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree(): continue
		if c is BaseButton and not (c as BaseButton).disabled: out.append(c)
		elif c is LineEdit and (c as LineEdit).editable: out.append(c)
		elif c is Slider and (c as Slider).editable: out.append(c)  # 滑块（2026-11-16 缩放）：焦点落上去后左右键调值
	return out


static func enable(root: Control) -> void:
	for c in focusables(root): c.focus_mode = Control.FOCUS_ALL


## 当前焦点在不在这个窗口里；在就返回它，不在返回 null。
static func current(root: Control) -> Control:
	if root == null or not is_instance_valid(root): return null
	var owner := root.get_viewport().gui_get_focus_owner()
	return owner if owner != null and root.is_ancestor_of(owner) else null


static func index_of(root: Control, control: Control) -> int:
	return focusables(root).find(control) if control != null else -1


static func focus(control: Control) -> void:
	if control == null: return
	control.focus_mode = Control.FOCUS_ALL
	control.grab_focus()
	var parent := control.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			(parent as ScrollContainer).ensure_control_visible(control)
			break
		parent = parent.get_parent()


## 焦点落到第 index 个（窗口重画后按原来的位置接着）；超出就落到最后一个。
static func focus_index(root: Control, index: int) -> void:
	var list := focusables(root)
	if list.is_empty(): return
	enable(root)
	focus(list[clampi(index, 0, list.size() - 1)])


## 往 side 方向挪一格；窗口里还没有焦点时落到第一个。返回挪到的控件。
static func move(root: Control, side: int) -> Control:
	var list := focusables(root)
	if list.is_empty(): return null
	enable(root)
	var now := current(root)
	if now == null:
		focus(list[0])
		return list[0]
	var from := now.get_global_rect().get_center()
	var best: Control = null
	var best_score := INF
	for c in list:
		if c == now: continue
		var d: Vector2 = c.get_global_rect().get_center() - from
		var along: float
		var across: float
		match side:
			SIDE_TOP: along = -d.y; across = absf(d.x)
			SIDE_BOTTOM: along = d.y; across = absf(d.x)
			SIDE_LEFT: along = -d.x; across = absf(d.y)
			_: along = d.x; across = absf(d.y)
		if along <= 1.0: continue
		var score := along + across * 2.5
		if score < best_score:
			best_score = score
			best = c
	if best != null: focus(best)
	return best if best != null else now


## 按下焦点上的按钮（开关按钮先切换）；输入框、没有焦点时返回 false。
static func activate(root: Control) -> bool:
	var now := current(root)
	if now is BaseButton and not (now as BaseButton).disabled:
		var b := now as BaseButton
		if b.toggle_mode: b.button_pressed = not b.button_pressed
		b.pressed.emit()
		return true
	return false
