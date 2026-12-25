extends Control
## 大场景共用镜头：整景适配、边界、定点缩放、鼠标点拖判定、键盘和手柄。
## 内容由子类绘制；clicked 只在左键按下后未拖动的松开时发出。
signal clicked(at: Vector2)
signal view_changed

const PAN_SPEED := 900.0
var world := Vector2(1280, 720)
var zoom := -1.0
var center := world * 0.5
var maximum_zoom := 2.2
var _whole_view := true
var _pressed := false
var _dragging := false
var _drag_from := Vector2.ZERO
var _intro := 0.0
var _intro_tween: Tween


func _ready() -> void:
	clip_contents = true
	resized.connect(_resize_view)
	_resize_view()


func min_zoom() -> float:
	return minf(size.x / world.x, size.y / world.y) if size.x > 0 and size.y > 0 else 1.0


func fit_zoom() -> float:
	return maxf(min_zoom(), size.y / world.y) if size.y > 0 else 1.0


func max_zoom() -> float:
	return maxf(min_zoom(), maximum_zoom * fit_zoom())


func set_view(new_zoom: float, new_center: Vector2) -> void:
	zoom = clampf(new_zoom, min_zoom(), max_zoom())
	var half := size / zoom * 0.5
	center.x = clampf(new_center.x, half.x, world.x - half.x) if half.x * 2.0 < world.x else world.x * 0.5
	center.y = clampf(new_center.y, half.y, world.y - half.y) if half.y * 2.0 < world.y else world.y * 0.5
	_whole_view = is_equal_approx(zoom, min_zoom())
	view_changed.emit()
	queue_redraw()


func _resize_view() -> void:
	if zoom < 0.0 or _whole_view: show_all()
	else: set_view(zoom, center)


func show_all() -> void:
	set_view(min_zoom(), world * 0.5)
	reset_pointer()


func _offset() -> Vector2:
	return size * 0.5 - center * zoom


func to_screen(p: Vector2) -> Vector2:
	return _offset() + p * zoom


func to_world(p: Vector2) -> Vector2:
	return (p - _offset()) / zoom


func _stop_intro() -> void:
	_intro = 0.0
	if _intro_tween != null: _intro_tween.kill(); _intro_tween = null


func zoom_at(screen: Vector2, factor: float) -> void:
	_stop_intro()
	var before := to_world(screen)
	var z := clampf(zoom * factor, min_zoom(), max_zoom())
	set_view(z, before - (screen - size * 0.5) / z)


func pan(screen_delta: Vector2) -> void:
	_stop_intro()
	set_view(zoom, center - screen_delta / zoom)


func _process(delta: float) -> void:
	if not is_visible_in_tree(): reset_pointer(); return
	if zoom < 0.0: show_all()
	elif _intro > 0.0:
		_intro -= delta
		if _intro <= 0.0:
			_intro_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_intro_tween.tween_method(func(z): set_view(z, world * 0.5), zoom, fit_zoom(), 1.6)
	var move := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if move.length() < 0.2: move = Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT): move.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT): move.x += 1.0
	if Input.is_key_pressed(KEY_UP): move.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN): move.y += 1.0
	var zin := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	if Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_KP_ADD) or Input.is_key_pressed(KEY_PAGEUP): zin += 1.0
	if Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT) or Input.is_key_pressed(KEY_PAGEDOWN): zin -= 1.0
	navigate(move, zin, delta)


## 独立入口也供输入回归验证；方向按屏幕速度移动，不随缩放加速。
func navigate(move: Vector2, zin: float, delta: float) -> void:
	if move != Vector2.ZERO: pan(-move.limit_length() * PAN_SPEED * delta)
	if absf(zin) > 0.2: zoom_at(size * 0.5, pow(2.0, zin * delta * 1.5))


func reset_pointer() -> void:
	_pressed = false
	_dragging = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT: reset_pointer()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(event.position, 1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
			accept_event(); return
		if event.button_index != MOUSE_BUTTON_LEFT: return
		accept_event()
		if event.pressed:
			_stop_intro()
			_pressed = true; _dragging = false; _drag_from = event.position
			return
		var tap: bool = _pressed and not _dragging and event.position.distance_to(_drag_from) <= 6.0
		reset_pointer()
		if tap: clicked.emit(event.position)
	elif event is InputEventMouseMotion and _pressed:
		if not _dragging and event.position.distance_to(_drag_from) > 6.0: _dragging = true
		if _dragging: pan(event.relative); accept_event()
