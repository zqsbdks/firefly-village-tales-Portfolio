extends Control
## 开场视频（2026-11-22 接进游戏；成片是 11-19 用 Gemini 图生视频做的，40 秒四段：深夜萤火虫飞过鸟居、树桩上两只独角仙较劲、
## 黎明小巴开向村子、车窗萤火虫落在窗沿后渐黑。做法和定稿记录在 F:/gg_api/gemini_work/opening_sample/全片/分段计划.md）。
## 取代原来的插画胶片（城里读爷爷的信、旅程 12 镜）：用户 11-22 定“删掉，只放新片”，旧胶片的代码、图、配乐、字幕已删，
## 原件在 F:/gg_api/美术原图备份_20261122/开场旧胶片/（清单.txt 列了每个文件）。换视频的做法见 docs/gameplay/开场动画分镜_重做.md。
## 接口和原来一样：setup(farm)；放完发 finished(false)，到村子以后那段由 farm 在游戏里演（opening_village.gd 的到站）；
## 点一下屏幕或按任意键跳过整段开场，发 finished(true)；开头 0.5 秒内不认，免得开新档那一下顺带跳了。
## 视频是 Ogg Theora（Godot 自带只能放这个格式），声音在视频里（Vorbis，已统一配好音乐、虫鸣、引擎、车门声），走 Music 总线，
## 跟着设置里的音量；放的时候游戏的音乐、环境声停掉，放完放回来。画面等比放进窗口，多出来的地方黑边。
signal finished(skipped: bool)

const Loc = preload("res://runtime/localization.gd")
const VIDEO := "res://assets/opening/video/opening_1080p.ogv"
const LENGTH := 40.1  # 成片长度（秒）：视频没按时发放完的信号时，多等 3 秒自己收尾
const HINT_SHOW := 6.0  # 角落的“怎么跳过”先亮 6 秒，再用 1 秒淡掉，不一直压在画面上；淡掉以后照样能点一下跳过
const HOLD_MUSIC := "op_video"  # 音频表里没有这首：压在曲子栈顶上，游戏音乐就停着（_play_track 认不出曲子时只把正在放的淡出）

var farm
var t := 0.0
var done := false
var player: VideoStreamPlayer
var hint_label: Label


func setup(owner_farm) -> void:
	farm = owner_farm
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	var frame := AspectRatioContainer.new()
	frame.ratio = 16.0 / 9.0
	frame.stretch_mode = AspectRatioContainer.STRETCH_FIT
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	player = VideoStreamPlayer.new()
	player.expand = true
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if AudioServer.get_bus_index("Music") != -1: player.bus = "Music"
	frame.add_child(player)
	hint_label = Label.new()
	var font: Font = farm.font if owner_farm != null and "font" in owner_farm else null
	if font != null: hint_label.add_theme_font_override("font", font)
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	hint_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08, 0.85))
	hint_label.add_theme_constant_override("outline_size", 8)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.text = Loc.t("ui.opening.skip")
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint_label)
	_layout()
	var audio = _audio()
	if audio != null:
		audio.push_music(HOLD_MUSIC)
		audio.ambient([], 0.6)
	var stream = load(VIDEO) if ResourceLoader.exists(VIDEO) else null
	if stream == null:
		# 视频读不出来：不卡住，直接当放完，接着演到站
		_finish.call_deferred(false)
		return
	player.stream = stream
	player.finished.connect(_finish.bind(false))
	player.play()


func _audio() -> Node:
	return get_node_or_null("/root/Audio") if is_inside_tree() else null


func _layout() -> void:
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	hint_label.position = Vector2(vp.x - 330, vp.y - 30)
	hint_label.size = Vector2(316, 22)


func _process(delta: float) -> void:
	if done: return
	t += delta
	_layout()
	hint_label.modulate.a = clampf(HINT_SHOW + 1.0 - t, 0.0, 1.0)
	if t > LENGTH + 3.0: _finish(false)


func _finish(skipped: bool) -> void:
	if done: return
	done = true
	if player != null and player.is_playing(): player.stop()
	var audio = _audio()
	if audio != null: audio.pop_music(HOLD_MUSIC)
	finished.emit(skipped)


## 点一下屏幕或按任意键直接跳过（用户 2026-11-12 定）；开头 0.5 秒内不认，免得开新档那一下顺带跳了。
func _input(event: InputEvent) -> void:
	if done: return
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventJoypadButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if press:
		if is_inside_tree(): get_viewport().set_input_as_handled()
		if t > 0.5: _finish(true)
