extends RefCounted
const Loc = preload("res://runtime/localization.gd")
## 设置的取值（2026-11-09，一流游戏基础品质）：画面、无障碍各项；和键位、音量、文字速度一起存在存档旁边的 settings.cfg，不进存档。
## 每项在手账“设置”里一改就生效并保存（ui/clear_farm/settings_page.gd 摆界面，farm 上的 _set_option 改值）。
## 小游戏放慢只放慢钓鱼、节日小游戏、翻石头拨草的画面时钟（判定时间相应放宽），不改鱼、虫、比赛本身的规则和数值。

## 地图缩放的范围（倍数，1 = 100%）
const VIEW_SCALE_MIN := 0.75
const VIEW_SCALE_MAX := 2.0
const WINDOW_SIZES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3200, 1800), Vector2i(3840, 2160)]
const UI_SCALES := [0.8, 0.9, 1.0]
const FPS_CAPS := [30, 60, 120, 144, 0]
const FONT_SCALES := [1.0, 1.15, 1.3]
const SLOW_SCALE := 0.7  # 小游戏放慢时画面时钟走 70%，反应时间约 1.4 倍
## 色弱友好：好 / 不行两种提示颜色（网格、钓鱼鱼线张力），另外在“不行”的格子上画叉，不只靠颜色。
const COLOR_MODES := {
	"normal": {"name": "标准", "good": Color(0.16, 0.75, 0.35), "bad": Color(0.9, 0.20, 0.18), "good_word": "绿", "bad_word": "红"},
	"red_green": {"name": "红绿色弱", "good": Color("3b8bd9"), "bad": Color("e8a33a"), "good_word": "蓝", "bad_word": "橙"},
	"blue_yellow": {"name": "蓝黄色弱", "good": Color("1f9e89"), "bad": Color("d6336c"), "good_word": "青", "bad_word": "品红"}}
const COLOR_ORDER := ["normal", "red_green", "blue_yellow"]

## 键名 -> [配置节, 默认值]
const DEFAULTS := {
	"window_size": ["display", Vector2i(1280, 720)], "ui_scale": ["display", 1.0], "pixel_snap": ["display", true],
	"vsync": ["display", true], "fps_cap": ["display", 0],
	"view_scale": ["display", 1.0],  # 地图缩放（2026-11-16 用户：“镜头远近可以做出星露谷物语一样可以缩放的”）：75%～200%，100% 是按分辨率取的整数倍（farm.gd pixel_multiple，2026-11-22）；设置页滑块和 Ctrl+滚轮共用、存这里；界面不跟着缩放
	"ui_font": ["access", 1.0], "dialog_font": ["access", 1.0], "screen_shake": ["access", true], "reduce_flash": ["access", false],
	"minigame_slow": ["access", false], "walk_toggle": ["access", false], "color_mode": ["access", "normal"],
	"key_help": ["access", false],
	"pad_rumble": ["access", true],  # 手柄震动（2026-11-14 钓鱼手感：钓鱼时手柄跟着鱼线震；接口在 ui/clear_farm/fishing_feel.gd 的 _rumble，别的玩法要震也走它）
	"show_cues": ["access", false],
	"skip_opening": ["progress", false],  # 开新游戏跳过开场动画（2026-11-12 用户：创建人物页的勾选框，记住上次选择，设置里也能改）
	"title_intro_seen": ["progress", false], "title_golden": ["progress", false],  # 标题画面（2026-11-12）：开机动画看过没有（第二次起放短版）、金色的虫抓到过没有（彩蛋，换存档也算）
	"insect_look": ["access", ""],  # 虫子画风（用户 2026-11-12）：""=还没选（第一次进游戏会问）、"real" 写实、"cute" 可爱  # 显示操作提示（用户 2026-11-12：默认关；打开时能互动的东西头顶出按键气泡）
	"reduce_motion": ["access", false]}  # 减少动态效果（2026-11-11 界面重设计）：关掉放大、扫光、翻页、弹出，只留很短的淡入  # 顶上的按键说明条常驻（默认只在开局、读档后显示一会儿，2026-11-11）

var values := {}


func _init() -> void:
	reset()


func reset() -> void:
	values.clear()
	for k in DEFAULTS: values[k] = DEFAULTS[k][1]


func get_value(key: String):
	return values.get(key, DEFAULTS.get(key, [null, null])[1])


## 设一个值（不合法的值退回默认），返回实际存下的值。
func set_value(key: String, value):
	if not DEFAULTS.has(key): return null
	values[key] = _clean(key, value)
	return values[key]


static func _clean(key: String, value):
	var fallback = DEFAULTS[key][1]
	match key:
		"window_size":
			return value if value is Vector2i and value in WINDOW_SIZES else fallback
		"ui_scale":
			return float(value) if (value is float or value is int) and _near(float(value), UI_SCALES) else fallback
		"fps_cap":
			return int(value) if (value is float or value is int) and int(value) in FPS_CAPS else fallback
		"ui_font", "dialog_font":
			return float(value) if (value is float or value is int) and _near(float(value), FONT_SCALES) else fallback
		"color_mode":
			return value if value is String and COLOR_MODES.has(value) else fallback
		"insect_look":
			return value if value is String and value in ["", "real", "cute"] else fallback
		"view_scale":
			return clampf(snappedf(float(value), 0.05), VIEW_SCALE_MIN, VIEW_SCALE_MAX) if (value is float or value is int) else fallback
		_:
			return value if value is bool else fallback


static func _near(v: float, list: Array) -> bool:
	for x in list:
		if absf(float(x) - v) < 0.01: return true
	return false


func load_from(cfg: ConfigFile) -> void:
	reset()
	for k in DEFAULTS:
		if cfg.has_section_key(DEFAULTS[k][0], k): set_value(k, cfg.get_value(DEFAULTS[k][0], k))


func save_to(cfg: ConfigFile) -> void:
	for k in DEFAULTS: cfg.set_value(DEFAULTS[k][0], k, values[k])


## 屏幕分辨率以内的窗口大小（比屏幕大的不列）。无界面运行（测试）全列；一个都放不下时只留最小一档。
## 2026-11-23 用户：“我玩其他的游戏是可以设置这个 2560×1440 的”——原来按扣掉任务栏的可用区域筛，和屏幕一样大的那档被筛掉了；
## 现在和屏幕一样大的档开成无边框铺满整屏的窗口（apply_display）。
static func available_window_sizes() -> Array:
	if DisplayServer.get_name() == "headless": return WINDOW_SIZES
	var screen := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var fit := WINDOW_SIZES.filter(func(v): return v.x <= screen.x and v.y <= screen.y)
	return fit if not fit.is_empty() else [WINDOW_SIZES[0]]


## 列表里的下一档 / 上一档（到头停住）。
static func step_in(list: Array, now, direction: int):
	var at := 0
	for i in list.size():
		if list[i] == now or ((now is float or now is int) and (list[i] is float or list[i] is int) and absf(float(list[i]) - float(now)) < 0.01): at = i
	return list[clampi(at + direction, 0, list.size() - 1)]


func good_color() -> Color: return COLOR_MODES[get_value("color_mode")].good
func bad_color() -> Color: return COLOR_MODES[get_value("color_mode")].bad
func good_word() -> String: return Loc.wrap("ui.color.%s.good" % get_value("color_mode"), COLOR_MODES[get_value("color_mode")].good_word)
func bad_word() -> String: return Loc.wrap("ui.color.%s.bad" % get_value("color_mode"), COLOR_MODES[get_value("color_mode")].bad_word)
func marks_bad() -> bool: return get_value("color_mode") != "normal"
func minigame_scale() -> float: return SLOW_SCALE if get_value("minigame_slow") else 1.0


## 文字的字号：界面字号乘在按钮、标签上，对话字号乘在对话框、剧情字幕上。
func ui_size(size: int) -> int: return roundi(size * float(get_value("ui_font")))
func dialog_size(size: int) -> int: return roundi(size * float(get_value("dialog_font")))


static func color_mode_name(mode: String) -> String: return Loc.wrap("ui.settings.color_mode." + mode, str(COLOR_MODES.get(mode, COLOR_MODES["normal"]).name))
static func size_name(v: Vector2i) -> String: return "%d×%d" % [v.x, v.y]
static func fps_name(v: int) -> String: return Loc.t("ui.settings.fps_unlimited") if v <= 0 else "%d" % v
static func font_name(v: float) -> String: return Loc.t("ui.settings.font_normal") if v < 1.05 else (Loc.t("ui.settings.font_large") if v < 1.2 else Loc.t("ui.settings.font_xlarge"))


## 画面设置生效：窗口大小（窗口模式时）、界面缩放、整数缩放、垂直同步、帧率上限。无界面运行（测试）只改记录得到的部分。
func apply_display(farm) -> void:
	var window: Window = farm.get_window()
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if integer_scale(farm) else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	apply_ui_scale(farm)
	Engine.max_fps = int(get_value("fps_cap"))
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if get_value("vsync") else DisplayServer.VSYNC_DISABLED)
	# 不是玩家选的全屏时，全屏状态只会是下面“和屏幕一样大”那档开的，照窗口大小重新定
	if not farm.fullscreen and window.mode in [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
		var want: Vector2i = get_value("window_size")
		var full := DisplayServer.screen_get_size(window.current_screen)
		var screen := DisplayServer.screen_get_usable_rect(window.current_screen)
		if want.x >= full.x and want.y >= full.y:
			# 和屏幕一样大：带标题栏、任务栏放不下，开成无边框铺满整屏的窗口（引擎的 MODE_FULLSCREEN 就是这种，不是独占全屏），同别的游戏
			if window.mode != Window.MODE_FULLSCREEN: window.mode = Window.MODE_FULLSCREEN
		else:
			var was_full := window.mode != Window.MODE_WINDOWED
			if was_full: window.mode = Window.MODE_WINDOWED
			if want.x > screen.size.x or want.y > screen.size.y: want = screen.size
			if was_full or window.size != want:
				window.size = want
				window.position = screen.position + (screen.size - want) / 2


## 整数倍放大只在窗口（全屏时是屏幕）正好是 640×360 的整数倍时用（1280×720、1920×1080、2560×1440……）；
## 1600×900、1366×768 这类放大 2 倍会留一圈黑边，改成铺满（2026-11-15 主管定，界面检查 UI-28）。
func integer_scale(farm) -> bool:
	if not get_value("pixel_snap"): return false
	var size: Vector2i = get_value("window_size")
	if farm.fullscreen and DisplayServer.get_name() != "headless":
		size = DisplayServer.screen_get_size(farm.get_window().current_screen)
	return size.x >= 640 and size.y >= 360  # 2026-11-22 改成按比例扩展后，整数倍放大不再留黑边（多出来的地方多显示世界）


## 界面缩放：手账和各种窗口按比例缩小、居中摆放，后面的暗幕照样铺满整屏；开场、黑幕、小游戏画面、地图不跟着缩
## （地图远近用 Ctrl+滚轮）。
func apply_ui_scale(farm) -> void:
	if is_instance_valid(farm.modal): fit_window(farm.modal)


func fit_window(root: Control) -> void:
	var s := float(get_value("ui_scale"))
	# 窗口按 640×360 排版；非 16:9 窗口视口比 640×360 宽或高（2026-11-22），整块居中，暗幕照样铺满整个视口
	var view: Vector2 = root.get_viewport_rect().size if root.is_inside_tree() else Vector2(640, 360)
	var base := Vector2(640, 360)
	var off := ((view - base * s) / 2.0).round()
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.size = base
	root.scale = Vector2(s, s)
	root.position = off
	for child in root.get_children():
		if child is ColorRect and is_equal_approx(child.anchor_right, 1.0) and is_equal_approx(child.anchor_bottom, 1.0):
			child.offset_left = -off.x / s
			child.offset_top = -off.y / s
			child.offset_right = (view.x - off.x - base.x * s) / s
			child.offset_bottom = (view.y - off.y - base.y * s) / s
