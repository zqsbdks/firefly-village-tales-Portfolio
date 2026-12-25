extends Control
## 标题画面（2026-11-12 照 docs/gameplay/标题画面.md 第七节做成真正的动画）：分层的四季风景（assets/ui/title/<季>/，
## 素材 art_work/title_layers_20261112/，处理脚本 tools/art/title_layers/process.py）。
## - 开机进场（用户 2026-11-13 确认要 49e3564fd 那版，再加四季版本）：黑底，一个小亮点从上面掉下来 → 镜头从高处的天空慢慢往下移到村子，
##   各层速度不同（视差）→ 亮点到了村子上空变成这一季的东西（春樱花瓣飘落打旋、夏萤火虫、秋枫叶、冬雪花闪光），再冒出一群
##   飞上去聚成标题字（落点按标题字取样：有标题字图按图，没有按文本表的字），字从光点里显出来 → 菜单淡入。
##   每次都放完整版（约 10 秒，用户 2026-11-12 定），点一下或按任意键跳到停好的画面；“减少动态效果”或无界面运行时直接淡入。
## - 视差：天空、云、远山和惊蛰宫、村子和清源神社（加窗灯层）、稻田和小河、近景、树枝；鼠标轻移时各层按远近错开。
## - 一直在动的东西：云飘、鸟或流星飞过、萤火虫、涟漪、窗灯明灭、青蛙（冬天麻雀）、甲虫爬（按虫子画风选写实或可爱）、
##   红蜻蜓（秋）、落樱红叶黄叶雪、树枝摇。
## - 季节按最近玩的存档里的季节，没有存档按电脑日期（用户 2026-11-12 定）。
## - 彩蛋（只是表现，不改存档）：点萤火虫亮一下绕圈飞走；每次进标题 2%（1/50）出金色的虫，点到绕标题一圈洒金光，记设置 title_golden
##   （隐藏成就归主线会话）；点青蛙它跳进水里；点甲虫翻个跟头；停两分钟没人碰天上划过流星（冬天一阵大雪）。
## - 片尾标题卡模式（farm.play_title_card，开场动画结尾）：不移镜头、不出菜单和金色的虫，淡入、停一会儿、淡出后回调。
## 菜单还是 farm.gd 的标题弹窗（show_start_menu）；开机动画放的时候先藏起来，放完淡入。
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Loc = preload("res://runtime/localization.gd")
const InsectLook = preload("res://ui/components/insect_look.gd")
const DIR := "res://assets/ui/title/"
const SRC := Vector2(1672, 941)       ## 分层素材的画布（源像素）
const FULL_INTRO := 10.0
const IDLE_STAR := 120.0
const GOLDEN_ODDS := 50               ## 金色的虫：每次进标题 1/50（主管定）
const FIREFLIES := {"spring": 10, "summer": 40, "autumn": 4, "winter": 6}  # 夜里多、傍晚少；冬天是雪里的暖光点
## 青蛙蹲的荷叶（近景层源像素比例，2026-11-12 用户：青蛙要蹲在荷叶上）；冬天麻雀停在积雪的枯荷叶上。
const FROG_AT := {"spring": Vector2(0.17, 0.765), "summer": Vector2(0.20, 0.78), "autumn": Vector2(0.155, 0.74), "winter": Vector2(0.065, 0.64)}
## 甲虫沿左上角树枝爬（树枝层源像素比例，从细枝爬向粗枝；用户：不要在石头和草上爬）；冬天没有甲虫。
const BEETLE_PATH := {"spring": [Vector2(0.20, 0.10), Vector2(0.03, 0.22)], "summer": [Vector2(0.16, 0.075), Vector2(0.02, 0.22)],
	"autumn": [Vector2(0.17, 0.05), Vector2(0.02, 0.24)]}
## 各层：[文件, 镜头下移时往下推多少（源像素，开头那一刻）, 鼠标视差最多几像素（逻辑像素）]
## 各层：[文件, 镜头下移时往下推多少（源像素，开头那一刻）, 鼠标视差最多几像素（逻辑像素）]
const LAYERS := [["mountains", 420.0, 4.0], ["village", 640.0, 7.0], ["fields", 860.0, 11.0], ["foreground", 1100.0, 16.0], ["branch", -260.0, 20.0]]
const PAN_LEAD := 0.18                ## 镜头开始下移的时刻（开机动画的比例）
const PAN_END := 0.82
## 开机进场的几个时刻（开机动画的比例 0～1）：亮点开始往下掉 → 到村子上空变成这一季的东西 → 一群飞上去聚字 → 标题字亮 → 菜单。
const DROP_AT := 0.04
const LAND_AT := 0.5
const GATHER_AT := 0.55
const TITLE_AT := 0.78
const MENU_AT := 0.88
const TOKENS_MAX := 130        ## 聚字的最多几个
const TOKEN_FLY := 1.7         ## 每个飞到字上要几秒

var farm
var font: Font
var t := 0.0
var rng := RandomNumberGenerator.new()
var title_label: Label
var title_logo: TextureRect  # 设计好的标题字图（assets/ui/title/logo_<语言>.png，2026-11-13 主线会话转用户：标题字要有设计感）；没有图时用 title_label 的字
const LOGO_H := 80.0           ## 标题字图在画面上的高（逻辑像素）
var book_fade := 0.0            ## 本子打开时标题字淡出的进度（0 显示，1 藏起）
var season := "spring"
var tex := {}          # 层名 → 贴图（sky、clouds、lights、mountains…）
var sprite_tex := {}   # 精灵名 → 贴图
var frames := {}       # 精灵名 → [[Rect2…] 每行]
var bugs := []         # 萤火虫：{"p", "v", "phase", "r", "flash", "flee", "target"}
var drift := []        # 飘落物：[x, y, 相位, 大小, 第几帧]
var critters := {}     # 青蛙、麻雀、甲虫、鸟、红蜻蜓的状态
var ripples := []      # 涟漪：{"p", "t"}
var intro := 0.0
var intro_len := 0.0
var lead := Vector2.ZERO
var landed := false       # 掉下来的亮点落到中间、变成这一季的东西了没有
var tokens := []          # 聚字的那群（花瓣、萤火虫、枫叶、雪花）：{"p","v","from","target","go","rot","spin","size","kind","phase","fade"}
var title_points := []    # 标题字取样的落点（画面坐标）
var golden := {}       # 金色的虫：{"p", "v", "caught", "phase"}
var sparkles := []     # {"p", "v", "life"}
var idle := 0.0
var star := {}         # 流星：{"p", "v", "life"}
var mouse := Vector2(0.5, 0.5)  # 鼠标在画面里的位置（0～1），视差用，慢慢跟


## card：片尾标题卡模式（开场动画演完接这里，主线会话调 farm.play_title_card）：不放开机动画、不出金色的虫、不管菜单，季节用这一局现在的季节。
func setup(owner_farm, card := false) -> void:
	farm = owner_farm
	card_mode = card
	font = farm.font if owner_farm != null and "font" in owner_farm else null
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.randomize()
	season = season_of(int(Time.get_datetime_dict_from_system().month))
	if card and farm != null and farm.state is Dictionary and str(farm.state.get("season", "")) in ["spring", "summer", "autumn", "winter"]: season = str(farm.state.season)
	elif not card and farm != null and farm.has_method("latest_save_season") and farm.latest_save_season() != "": season = farm.latest_save_season()
	_load_sprites()
	title_label = Label.new()
	if font != null: title_label.add_theme_font_override("font", font)
	title_label.add_theme_font_size_override("font_size", 40)
	title_label.add_theme_color_override("font_color", Color("fffbea"))
	title_label.add_theme_color_override("font_outline_color", Color("2b4a4e"))
	title_label.add_theme_constant_override("outline_size", 8)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.text = Loc.t("ui.title.name")  # 游戏名《流萤村物语》（用户 2026-11-12 定；英文、日文名待定）
	add_child(title_label)
	title_logo = TextureRect.new()
	title_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	title_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_child(title_logo)
	refresh_title()
	set_season(season)
	if card:
		intro_len = 0.0
		return
	if rng.randi() % GOLDEN_ODDS == 0: _golden_start()
	_start_intro()


## 标题字：当前语言有设计好的标题字图就用图（标题画面和片尾标题卡同一张），没有就显示文本表 ui.title.name 的字。换语言时 farm 调一次。
func refresh_title() -> void:
	title_label.text = Loc.t("ui.title.name")
	var path := "res://assets/ui/title/logo_%s.png" % Loc.language
	var logo: Texture2D = load(path) if ResourceLoader.exists(path) else null
	title_logo.texture = logo
	title_logo.visible = logo != null
	title_label.self_modulate.a = 0.0 if logo != null else 1.0  # 有图时字藏起来（图是字的子节点，跟着淡入、浮动）


static func season_of(month: int) -> String:
	return "spring" if month in [3, 4, 5] else "summer" if month in [6, 7, 8] else "autumn" if month in [9, 10, 11] else "winter"


## 换季节（平时按最近存档；截图、测试也用）：换这一季的分层图，萤火虫、飘落物、小动物按这季重摆。
func set_season(value: String) -> void:
	season = value
	tex.clear()
	for layer in ["sky", "clouds", "mountains", "village", "lights", "fields", "foreground", "branch"]:
		var path: String = DIR + season + "/" + layer + ".png"
		if ResourceLoader.exists(path): tex[layer] = load(path)
	bugs = bugs.filter(func(b): return b.get("temp", false))
	drift.clear()
	var vp := _vp()
	for i in int(FIREFLIES.get(season, 0)): bugs.append(_firefly(Vector2(rng.randf_range(0, vp.x), rng.randf_range(vp.y * 0.4, vp.y * 0.95))))
	for i in {"spring": 40, "summer": 0, "autumn": 32, "winter": 90}.get(season, 0):
		drift.append([rng.randf(), rng.randf(), rng.randf_range(0, TAU), rng.randf_range(0.6, 1.3), rng.randi() % 6])
	critters = {
		"frog": {"state": "sit", "t": 0.0, "next": rng.randf_range(6, 12), "spot": 0},
		"beetle": {"x": -1.0, "next": rng.randf_range(3, 8), "flip": -1.0},
		"birds": {"x": -1.0, "next": rng.randf_range(3, 8)},
		"fly": {"phase": 0.0},
	}
	ripples.clear()
	if not card_mode and farm != null and farm.has_method("title_ambient") and farm.title_view == self: farm.title_ambient()  # 虫鸣跟着季节换


func _load_sprites() -> void:
	var path := DIR + "sprites/sprites.json"
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			for k in parsed:
				frames[k] = (parsed[k] as Array).map(func(row): return (row as Array).map(func(r): return Rect2(r[0], r[1], r[2], r[3])))
	for k in frames:
		var p: String = DIR + "sprites/" + str(k) + ".png"
		if ResourceLoader.exists(p): sprite_tex[k] = load(p)


func _vp() -> Vector2:
	return get_viewport_rect().size


func _firefly(p: Vector2) -> Dictionary:
	return {"p": p, "v": Vector2.ZERO, "phase": rng.randf_range(0, TAU), "r": rng.randf_range(0.8, 1.6), "flash": 0.0, "flee": 0.0, "target": Vector2.INF}


# ---------------------------------------------------------------- 镜头和层的位置
## 分层素材铺满画面的缩放（比画面大一圈，留出视差余量）。
func _scale() -> float:
	var vp := _vp()
	return maxf(vp.x / SRC.x, vp.y / SRC.y) * 1.06


## 镜头还要往下移多少（1 = 在最高处的天空，0 = 停好）。
func _pan() -> float:
	if card_mode or not intro_running() or intro_len < 3.0: return 0.0
	var u := clampf((intro_u() - PAN_LEAD) / (PAN_END - PAN_LEAD), 0.0, 1.0)
	return 1.0 - (1.0 - pow(1.0 - u, 3.0))  # 先快后慢地停下


## 一层的左上角（逻辑像素）：push 是镜头在最高处时这一层往下推多少源像素；par 是鼠标视差最多几像素。
func _layer_origin(push: float, par: float) -> Vector2:
	var vp := _vp()
	var s := _scale()
	var base := (vp - SRC * s) / 2.0
	var m := (mouse - Vector2(0.5, 0.5)) * -2.0 * par
	return base + Vector2(0, push * s * _pan()) + m


## 源像素坐标（在某一层上）→ 画面坐标。
func _at(src: Vector2, push: float, par: float) -> Vector2:
	return _layer_origin(push, par) + src * _scale()


# ---------------------------------------------------------------- 开机小动画
func _start_intro() -> void:
	intro_len = 0.8 if DisplayServer.get_name() == "headless" or UiMotion.reduced else FULL_INTRO
	intro = 0.0
	landed = false
	tokens.clear()
	lead = _vp() * Vector2(0.5, -0.02)
	if intro_len > 3.0: _sample_title()


func intro_running() -> bool:
	return intro < intro_len


func skip_intro() -> void:
	intro = intro_len


func _finish_intro() -> void:
	# 跳过或放完：聚在字上的那群散开、慢慢淡掉（萤火虫往四处飞，花瓣枫叶往下飘，雪花闪一下化掉）
	for k in tokens:
		k["go"] = INF
		k["v"] = Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(15, 40) + (Vector2(0, 25) if season in ["spring", "autumn"] else Vector2.ZERO)
		k["fade"] = minf(float(k.get("fade", 1.0)), 1.0)


## 标题字取样：有标题字图按图的不透明处取点，没有按文本表的字（在一个小的离屏画布里画一遍再读回来）；读不到时退回标题位置的一条光带。
func _sample_title() -> void:
	var vp := _vp()
	var img: Image = null
	var rect := Rect2(0, vp.y * 0.08, vp.x, 56)
	if title_logo.visible and title_logo.texture != null:
		img = title_logo.texture.get_image()
		var w := minf(LOGO_H * title_logo.texture.get_width() / title_logo.texture.get_height(), vp.x * 0.8)
		rect = Rect2((vp.x - w) / 2.0, vp.y * 0.08 + 28.0 - LOGO_H / 2.0, w, LOGO_H)
	else:
		var sv := SubViewport.new()
		sv.size = Vector2i(maxi(1, int(vp.x)), 56)
		sv.transparent_bg = true
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE
		var l := Label.new()
		if font != null: l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 40)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text = title_label.text
		l.size = Vector2(sv.size)
		sv.add_child(l)
		add_child(sv)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_instance_valid(sv): return
		img = sv.get_texture().get_image()
		sv.queue_free()
	var pts := []
	if img != null and not img.is_empty():
		if img.is_compressed(): img.decompress()
		var kx := img.get_width() / rect.size.x
		var ky := img.get_height() / rect.size.y
		for y in range(0, int(rect.size.y), 3):
			for x in range(0, int(rect.size.x), 3):
				if img.get_pixel(mini(int(x * kx), img.get_width() - 1), mini(int(y * ky), img.get_height() - 1)).a > 0.5:
					pts.append(rect.position + Vector2(x, y))
	pts.shuffle()
	title_points = pts.slice(0, TOKENS_MAX)


## 开机动画这一刻到哪一步了（0～1）。
func intro_u() -> float:
	return clampf(intro / maxf(0.01, intro_len), 0.0, 1.0)


# ---------------------------------------------------------------- 彩蛋
func _golden_start() -> void:
	var vp := _vp()
	golden = {"p": Vector2(-20, vp.y * 0.2), "v": Vector2(vp.x / 26.0, 0), "caught": -1.0, "phase": 0.0}


## 强制出金色的虫（截图、测试用）。
func force_golden() -> void:
	_golden_start()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if card_mode:
		if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed() and card_t >= 0.3:
			end_card()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		idle = 0.0
		if intro_running() and event.is_pressed():
			skip_intro()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion: idle = 0.0
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT): return
	if _on_menu(): return
	click(get_local_mouse_position())


## 点在 at（本层坐标）：金色的虫、萤火虫、青蛙、甲虫。点到了返回 true。
func click(at: Vector2) -> bool:
	if not golden.is_empty() and float(golden.caught) < 0.0 and at.distance_to(golden.p) <= 12.0:
		golden.caught = 0.0
		_sound("ui_confirm")
		if farm != null and farm.settings != null:
			farm.settings.set_value("title_golden", true)
			if farm.has_method("save_settings"): farm.save_settings()
		return true
	for b in bugs:
		if float(b.get("fade", 1.0)) <= 0.0 or b.get("temp", false) and b.target != Vector2.INF: continue
		if at.distance_to(b.p) <= 10.0:
			b.flash = 1.0
			b.flee = 1.4
			b.v = (b.p - at).normalized() * 70.0 if b.p != at else Vector2.UP * 70.0
			_sound("ui_click")
			return true
	var frog: Dictionary = critters.get("frog", {})
	if season != "winter" and str(frog.get("state", "")) == "sit" and at.distance_to(_frog_at()) <= 14.0:
		frog.state = "jump"
		frog.t = 0.0
		return true
	var beetle: Dictionary = critters.get("beetle", {})
	if float(beetle.get("x", -1.0)) >= 0.0 and float(beetle.get("flip", -1.0)) < 0.0 and at.distance_to(_beetle_at()) <= 12.0:
		beetle.flip = 0.0
		return true
	return false


func _on_menu() -> bool:
	if farm == null or not is_instance_valid(farm.modal): return false
	for c in farm.modal.get_children():
		if c is Control and c.visible and c.get_global_rect().has_point(c.get_global_mouse_position()): return true  # 书签、角落按钮、语言卡
	return false


func _sound(name: String) -> void:
	var a = farm._audio() if farm != null and farm.has_method("_audio") else null
	if a != null: a.ui(name)


# ---------------------------------------------------------------- 每帧
func _process(delta: float) -> void:
	t += delta
	var vp := _vp()
	if card_mode: _card_tick(delta)
	if not card_mode and season == "winter" and farm != null and farm.has_method("title_chirp_tick") and farm.title_view == self and not intro_running(): farm.title_chirp_tick(delta)
	var was_running := intro_running()
	intro += delta
	if was_running and not intro_running(): _finish_intro()
	var u := intro_u()
	var want := get_local_mouse_position() / vp if vp.x > 0 else Vector2(0.5, 0.5)
	if UiMotion.reduced or idle > 6.0: want = Vector2(0.5, 0.5)
	mouse = mouse.lerp(Vector2(clampf(want.x, 0, 1), clampf(want.y, 0, 1)), minf(1.0, delta * 2.0))
	# 标题字：那群东西聚到字上以后，字从光点里显出来
	var title_alpha := 1.0 if not was_running else clampf((u - TITLE_AT) / 0.14, 0.0, 1.0)
	if card_mode: title_alpha = clampf((card_t - 1.2) / 1.0, 0.0, 1.0) * (1.0 - clampf(card_end / CARD_FADE_OUT, 0.0, 1.0) if card_end >= 0.0 else 1.0)
	# 读档、选人物、创建人物这几页的本子（高 332）盖住画面上方的标题字，只能盖住一半很难看：本子打开时标题字淡出，回到标题菜单再淡入（2026-11-22 用户试玩）
	var book_over: bool = not card_mode and farm != null and is_instance_valid(farm.modal) and str(farm.modal_kind) in ["load", "hero", "create", "recovery"]
	book_fade = move_toward(book_fade, 1.0 if book_over else 0.0, delta * 6.0)
	title_alpha *= 1.0 - book_fade
	title_label.modulate.a = title_alpha
	title_label.position = Vector2(0, vp.y * 0.08 + sin(t * 0.8) * 1.5)
	title_label.size = Vector2(vp.x, 56)
	if title_logo.visible and title_logo.texture != null:
		var w := LOGO_H * title_logo.texture.get_width() / title_logo.texture.get_height()
		title_logo.size = Vector2(minf(w, vp.x * 0.8), LOGO_H)
		title_logo.position = Vector2((vp.x - title_logo.size.x) / 2.0, 28.0 - LOGO_H / 2.0)
	# 菜单：动画放完再淡入
	if farm != null and is_instance_valid(farm.modal) and str(farm.modal_kind) == "start":
		farm.modal.modulate.a = 1.0 if not was_running else clampf((u - MENU_AT) / 0.12, 0.0, 1.0)
	if was_running and not card_mode: _move_drop(u)
	if not tokens.is_empty(): _move_tokens(delta, title_alpha)
	_move_bugs(delta, u, was_running)
	_move_golden(delta)
	_move_critters(delta)
	for s in sparkles:
		s.p += s.v * delta
		s.v *= 0.96
		s.life -= delta
	sparkles = sparkles.filter(func(s): return s.life > 0.0)
	for r in ripples: r.t += delta
	ripples = ripples.filter(func(r): return r.t < 1.2)
	if rng.randf() < delta * 1.4 and ripples.size() < 7:  # 小河、稻田水面不定时冒涟漪
		ripples.append({"p": Vector2(rng.randf_range(0.25, 0.85) * SRC.x, rng.randf_range(0.66, 0.86) * SRC.y), "t": 0.0})
	if not was_running and not card_mode:
		idle += delta
		if idle >= IDLE_STAR and star.is_empty():
			idle = 0.0
			star = {"p": Vector2(vp.x * rng.randf_range(0.55, 0.95), vp.y * rng.randf_range(0.03, 0.15)), "v": Vector2(-vp.x * 0.9, vp.y * 0.28), "life": 0.9}
	if not star.is_empty():
		star.p += star.v * delta
		star.life -= delta
		if star.life <= 0.0: star = {}
	queue_redraw()


## 掉下来的那个亮点：从画面上方慢慢往下掉、左右轻轻摆（镜头同时往下移），到村子上空停住；那一刻变成这一季的东西，再冒出一群一起去聚字。
func _move_drop(u: float) -> void:
	var vp := _vp()
	var k := clampf((u - DROP_AT) / (LAND_AT - DROP_AT), 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 2.0)  # 先快后慢地落定
	lead = Vector2(vp.x * 0.5 + sin(k * PI * 2.0) * vp.x * 0.03, lerpf(-vp.y * 0.02, vp.y * 0.42, e))
	if u >= LAND_AT and not landed:
		landed = true
		_spawn_tokens()


func _spawn_tokens() -> void:
	var vp := _vp()
	var pts: Array = title_points
	if pts.is_empty():  # 取样没读到：标题位置一条光带
		for i in 90: pts.append(Vector2(vp.x * 0.5 + rng.randf_range(-100, 100), vp.y * 0.08 + 28 + rng.randf_range(-12, 12)))
	var start := intro
	for i in pts.size():
		var target: Vector2 = pts[i]
		# 第一个就是落下来的那个；别的从它身边散开，再有一些从四周飘进来（春花瓣从树上、秋叶从风里、冬雪从天上、夏萤火虫从草里）
		var from := lead
		if i > 0:
			from = lead + Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(4, 30) if i % 3 != 0 else Vector2(rng.randf_range(-0.05, 1.05) * vp.x, rng.randf_range(0.35, 1.0) * vp.y if season == "summer" else rng.randf_range(-0.1, 0.4) * vp.y)
		tokens.append({"p": from, "v": Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(20, 70), "from": from, "target": target,
			"go": start + (GATHER_AT - LAND_AT) * intro_len + (target.x / maxf(1.0, vp.x)) * 1.1 + rng.randf_range(0.0, 0.5),
			"rot": rng.randf_range(0, TAU), "spin": rng.randf_range(-3.0, 3.0), "size": rng.randf_range(0.8, 1.2), "kind": rng.randi() % 6,
			"phase": rng.randf_range(0, TAU), "fade": 1.0, "fly": -1.0})


## 那群东西怎么动：还没轮到时在原地飘（花瓣打旋、叶子翻、雪慢慢落、萤火虫游）；轮到了沿弯弯的路飞到字上；到了停住、微微闪，字亮起来时慢慢隐进字里。
func _move_tokens(delta: float, title_alpha: float) -> void:
	for k in tokens:
		k.phase += delta
		k.rot += k.spin * delta
		var go: float = k.go
		if go == INF:  # 散开
			k.v += (Vector2(0, 10) if season in ["spring", "autumn", "winter"] else Vector2.ZERO) * delta
			k.p += k.v * delta + Vector2(sin(k.phase * 2.0) * 8.0, 0) * delta
			k.fade -= delta * 0.45
			continue
		if intro < go:
			k.v *= pow(0.25, delta)
			var sway := Vector2(sin(k.phase * 1.7) * 14.0, 6.0 if season != "summer" else cos(k.phase * 1.3) * 8.0)
			k.p += (k.v + sway) * delta
			k.from = k.p
			continue
		var f := clampf((intro - go) / TOKEN_FLY, 0.0, 1.0)
		var e := f * f * (3.0 - 2.0 * f)
		var line: Vector2 = k.target - k.from
		var side := Vector2(-line.y, line.x).normalized() * sin(f * PI) * (38.0 if season == "spring" else 24.0 if season == "autumn" else 14.0)
		var swirl := Vector2(cos(k.phase * 6.0), sin(k.phase * 6.0)) * 6.0 * sin(f * PI) if season == "spring" else Vector2.ZERO
		k.p = k.from.lerp(k.target, e) + side * (1.0 if int(k.kind) % 2 == 0 else -1.0) + swirl
		if f >= 1.0:
			k.p = k.target + Vector2(0, sin(k.phase * 2.0) * 0.6)
			k.spin = lerpf(float(k.spin), 0.0, delta * 3.0)
			k.fade = 1.0 - title_alpha * 0.85
	tokens = tokens.filter(func(k): return float(k.fade) > 0.0)


func _move_bugs(delta: float, u: float, running: bool) -> void:
	var vp := _vp()
	for b in bugs:
		b.phase += delta
		b.flash = maxf(0.0, b.flash - delta * 1.8)
		if b.get("temp", false):
			if running and b.target != Vector2.INF:
				var go := clampf((u - 0.4) / 0.35, 0.0, 1.0)
				if go > 0.0: b.p = b.p.lerp(b.target, minf(1.0, delta * (1.5 + go * 4.0)))
				continue
			b.fade = maxf(0.0, float(b.get("fade", 1.0)) - delta * 0.6)
		if b.flee > 0.0:
			b.flee -= delta
			b.v = b.v.rotated(delta * 4.0)  # 绕个小圈飞走
		else:
			b.v = b.v.lerp(Vector2(sin(b.phase * 0.7) * 9.0, cos(b.phase * 0.9) * 6.0), delta * 1.5)
		b.p += b.v * delta
		b.p.x = fposmod(b.p.x, vp.x)
		b.p.y = clampf(b.p.y, vp.y * 0.25, vp.y * 0.98)
	bugs = bugs.filter(func(b): return not b.get("temp", false) or float(b.get("fade", 1.0)) > 0.0)


func _move_golden(delta: float) -> void:
	if golden.is_empty(): return
	var vp := _vp()
	golden.phase += delta
	if float(golden.caught) >= 0.0:
		golden.caught += delta
		var centre := Vector2(vp.x * 0.5, vp.y * 0.08 + 28)
		var a: float = golden.caught * 3.2
		golden.p = centre + Vector2(cos(a) * 120.0, sin(a) * 30.0)
		if rng.randf() < 0.6: sparkles.append({"p": golden.p, "v": Vector2(rng.randf_range(-20, 20), rng.randf_range(10, 40)), "life": 1.0})
		if golden.caught > 2.2: golden = {}
		return
	golden.p += golden.v * delta + Vector2(0, sin(golden.phase * 2.0) * 0.4)
	if golden.p.x > vp.x + 30: golden = {}


## 青蛙（冬天换麻雀）：蹲着眨眼，偶尔跳进水里、过一会儿从水里探头再回到荷叶上。
func _move_critters(delta: float) -> void:
	var frog: Dictionary = critters.get("frog", {})
	if not frog.is_empty():
		frog.t += delta
		match str(frog.state):
			"sit":
				frog.next -= delta
				if frog.next <= 0.0:
					frog.state = "jump" if rng.randf() < 0.4 else "sit"
					frog.t = 0.0
					frog.next = rng.randf_range(6, 12)
			"jump":
				if frog.t > 0.9:
					frog.state = "under"
					frog.t = 0.0
			"under":
				if frog.t > 2.5:
					frog.state = "peek"
					frog.t = 0.0
			"peek":
				if frog.t > 1.6:
					frog.state = "sit"
					frog.t = 0.0
	var beetle: Dictionary = critters.get("beetle", {})
	if not beetle.is_empty():
		if float(beetle.x) < 0.0:
			beetle.next -= delta
			if beetle.next <= 0.0 and BEETLE_PATH.has(season): beetle.x = 0.0
		elif float(beetle.flip) >= 0.0:
			beetle.flip += delta
			if beetle.flip > 1.2: beetle.flip = -2.0  # 翻回来以后加快爬走
		else:
			beetle.x += delta * (0.06 if float(beetle.flip) > -1.5 else 0.14)
			if float(beetle.x) > 1.0:
				beetle.x = -1.0
				beetle.flip = -1.0
				beetle.next = rng.randf_range(6, 12)
	var birds: Dictionary = critters.get("birds", {})
	if not birds.is_empty() and season != "summer":
		if float(birds.x) < 0.0:
			birds.next -= delta
			if birds.next <= 0.0: birds.x = 0.0
		else:
			birds.x += delta * 0.06
			if float(birds.x) > 1.2:
				birds.x = -1.0
				birds.next = rng.randf_range(6, 12)
	critters.fly.phase += delta


func _frog_at() -> Vector2:
	return _at(Vector2(FROG_AT.get(season, Vector2(0.17, 0.77))) * SRC, 1100.0, 16.0)


func _beetle_at() -> Vector2:
	var b: Dictionary = critters.get("beetle", {})
	var path: Array = BEETLE_PATH.get(season, [Vector2(0.1, 0.1), Vector2(0.02, 0.2)])
	return _at(Vector2(path[0]).lerp(path[1], clampf(float(b.get("x", 0.0)), 0, 1)) * SRC, -260.0, 20.0)


## 甲虫沿树枝的方向（画的时候按这个角度转，头朝爬的方向）。
func _beetle_angle() -> float:
	var path: Array = BEETLE_PATH.get(season, [Vector2(0.1, 0.1), Vector2(0.02, 0.2)])
	return (Vector2(path[1]) - Vector2(path[0])).angle()


# ---------------------------------------------------------------- 画
func _draw() -> void:
	var vp := _vp()
	var s := _scale()
	_draw_sky(vp, s)
	_draw_clouds(vp, s)
	if not star.is_empty(): _draw_star()
	_draw_birds()
	for row in LAYERS:
		var layer: String = row[0]
		if not tex.has(layer): continue
		var o := _layer_origin(float(row[1]), float(row[2]))
		if layer == "branch":
			# 树枝随风轻轻摇：以左上角为轴转一两度
			draw_set_transform(o, sin(t * 0.7) * 0.012, Vector2(s, s))
			draw_texture(tex[layer], Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)
			_draw_beetle(s)
			continue
		draw_texture_rect(tex[layer], Rect2(o, SRC * s), false)
		if layer == "village" and tex.has("lights"):
			var glow := 0.78 + 0.22 * sin(t * 1.3) + 0.06 * sin(t * 4.1)
			draw_texture_rect(tex["lights"], Rect2(o, SRC * s), false, Color(1, 1, 1, clampf(glow, 0, 1)))
		if layer == "fields": _draw_ripples(o, s)
		if layer == "foreground": _draw_critters(s)
	_draw_drift(vp)
	for b in bugs: _draw_firefly(b)
	if not golden.is_empty(): _draw_golden()
	for sp in sparkles: draw_circle(sp.p, 1.3, Color(1.0, 0.88, 0.4, clampf(sp.life, 0, 1)))
	if card_mode:
		var dark := clampf(1.0 - card_t / 1.0, 0.0, 1.0) if card_end < 0.0 else clampf(card_end / CARD_FADE_OUT, 0.0, 1.0)
		if dark > 0.0: draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.05, dark))
	# 开机进场（49e3564fd 那版）：黑底，亮点往下掉；镜头开始下移时黑幕慢慢退开
	if intro_running() and not card_mode:
		var u := intro_u()
		var dark := 1.0 if u < PAN_LEAD else lerpf(1.0, 0.0, clampf((u - PAN_LEAD) / 0.15, 0.0, 1.0))
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.05, dark))
		if not landed and u >= DROP_AT * 0.5: _draw_drop(u)
	for k in tokens: _draw_token(k)


## 掉下来的小亮点：一个呼吸的光点，后面拖一道很淡的光；快落地时颜色往这一季的颜色变。
func _draw_drop(u: float) -> void:
	var grow := clampf(u / DROP_AT, 0.0, 1.0)
	var k := clampf((u - DROP_AT) / (LAND_AT - DROP_AT), 0.0, 1.0)
	var col := Color(1.0, 1.0, 0.92).lerp(_season_glow(), k * k)
	var breathe := 0.6 + 0.4 * sin(t * 3.0)
	for i in 5:
		var back := lead - Vector2(0, (i + 1) * 4.0)
		draw_circle(back, 1.6 - i * 0.25, Color(col.r, col.g, col.b, 0.18 * (5 - i) / 5.0 * grow))
	draw_circle(lead, 12.0 * grow, Color(col.r, col.g, col.b, 0.1 * breathe * grow))
	draw_circle(lead, 4.0 * grow, Color(col.r, col.g, col.b, 0.3 * grow))
	draw_circle(lead, 1.8 * grow, Color(1.0, 1.0, 0.95, grow))


## 这一季那群东西的光色。
func _season_glow() -> Color:
	return {"spring": Color(1.0, 0.78, 0.86), "summer": Color(0.88, 1.0, 0.5), "autumn": Color(1.0, 0.6, 0.3), "winter": Color(0.85, 0.93, 1.0)}.get(season, Color(0.9, 1.0, 0.6))


## 一个：底下一团柔光（字从光点里显出来），上面是这一季的东西（飘落物那张图里的樱花瓣、枫叶、雪花；夏天是萤火虫）。
func _draw_token(k: Dictionary) -> void:
	var a := clampf(float(k.fade), 0.0, 1.0)
	if a <= 0.0: return
	var p: Vector2 = k.p
	var glow := _season_glow()
	var breathe := 0.6 + 0.4 * sin(float(k.phase) * 3.0)
	draw_circle(p, 6.0 * float(k.size), Color(glow.r, glow.g, glow.b, 0.13 * breathe * a))
	if season == "summer":
		draw_circle(p, 2.0 * float(k.size), Color(0.95, 1.0, 0.7, (0.6 + 0.4 * breathe) * a))
		return
	var row: int = {"spring": 0, "winter": 3}.get(season, 1 if int(k.kind) % 2 == 0 else 2)
	var f := _frame("petals", row, int(k.kind))
	var size: float = {"spring": 6.5, "autumn": 7.5, "winter": 4.5}.get(season, 6.0) * float(k.size)
	if f.is_empty():
		draw_circle(p, size * 0.4, Color(glow.r, glow.g, glow.b, a))
	else:
		var src: Rect2 = f[1]
		var sz := Vector2(src.size.x * size / src.size.y, size)
		draw_set_transform(p, float(k.rot), Vector2.ONE)
		draw_texture_rect_region(f[0], Rect2(-sz / 2.0, sz), src, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)
	if season == "winter":  # 雪花一闪一闪
		var tw := maxf(0.0, sin(float(k.phase) * 4.0 + float(k.kind)))
		if tw > 0.3:
			for d in [Vector2(3.5, 0), Vector2(0, 3.5)]:
				draw_line(p - d * tw, p + d * tw, Color(1, 1, 1, 0.9 * tw * a), 1.0, true)


## 天空：竖长图，镜头在最高处时看它的上面，停好时看它的下面（底边对齐其他层的底边）。
func _draw_sky(vp: Vector2, s: float) -> void:
	if not tex.has("sky"):
		draw_rect(Rect2(Vector2.ZERO, vp), Color("1d2c4f"))
		return
	var sky: Texture2D = tex["sky"]
	var size := Vector2(sky.get_width(), sky.get_height()) * s
	var base := _layer_origin(0.0, 2.0)
	var settled_y := base.y + SRC.y * s - size.y  # 停好时：天空底边和画布底边对齐
	var y := lerpf(settled_y, minf(0.0, settled_y + (size.y - vp.y)), _pan())
	draw_texture_rect(sky, Rect2(Vector2(base.x, y), size), false)


## 云：云那张图里 6 朵云，整张慢慢往右飘、出去从左边接上；画在天空上半部。
func _draw_clouds(vp: Vector2, s: float) -> void:
	if not tex.has("clouds"): return
	var c: Texture2D = tex["clouds"]
	var w := vp.x * 1.1
	var h := w * c.get_height() / c.get_width() * 0.55
	var y := -h * 0.1 + _pan() * vp.y * 0.6 + (mouse.y - 0.5) * -6.0
	var x := fposmod(t * 4.0 + (mouse.x - 0.5) * -6.0, w)
	for k in [-1, 0]:
		draw_texture_rect(c, Rect2(Vector2(x + k * w, y), Vector2(w, h)), false, Color(1, 1, 1, 0.85))


func _frame(name: String, row: int, col: int) -> Array:
	if not frames.has(name) or not sprite_tex.has(name): return []
	var rows: Array = frames[name]
	if rows.is_empty(): return []
	var r: Array = rows[clampi(row, 0, rows.size() - 1)]
	if r.is_empty(): return []
	return [sprite_tex[name], r[posmod(col, r.size())]]


## 画一格精灵帧：中心在 at，高 h（逻辑像素），flip 左右翻。
func _sprite(name: String, row: int, col: int, at: Vector2, h: float, flip := false, tint := Color.WHITE) -> void:
	var f := _frame(name, row, col)
	if f.is_empty(): return
	var src: Rect2 = f[1]
	var size := Vector2(src.size.x * h / src.size.y, h)
	var rect := Rect2(at - size / 2.0, size)
	if flip:
		draw_set_transform(at, 0.0, Vector2(-1, 1))
		rect.position = -size / 2.0
	draw_texture_rect_region(f[0], rect, src, tint)
	if flip: draw_set_transform(Vector2.ZERO)


func _draw_critters(s: float) -> void:
	var frog: Dictionary = critters.get("frog", {})
	var at := _frog_at()
	var big := 34.0 * s / 0.4
	if season == "winter":
		var hop := int(t * 2.0) % 6
		_sprite("sparrow", 0, hop if int(t / 3.0) % 3 == 0 else 0, at + Vector2(0, -4), big * 0.8)
	elif not frog.is_empty():
		match str(frog.state):
			"sit": _sprite("frog", 0, int(frog.t * 3.0) % 6 if fposmod(frog.t, 4.0) < 2.0 else 0, at, big)
			"jump": _sprite("frog", 1, mini(5, int(frog.t / 0.15)), at + Vector2(-6 * frog.t, 0), big)
			"peek": _sprite("frog", 2, mini(5, int(frog.t / 0.27)), _at((Vector2(FROG_AT.get(season, Vector2(0.17, 0.77))) + Vector2(0.06, 0.08)) * SRC, 1100.0, 16.0), big)
	if season in ["autumn", "spring"]:  # 红蜻蜓在河面上空盘旋（春秋傍晚）
		var ph: float = critters.fly.phase
		var p := _at(Vector2(0.55 + 0.12 * cos(ph * 0.5), 0.62 + 0.04 * sin(ph * 0.9)) * SRC, 860.0, 11.0)
		_sprite("dragonfly", 0, int(t * 14.0) % 6, p, 16.0 * s / 0.4, sin(ph * 0.5) > 0)


## 甲虫在树枝上爬（侧面图，转到树枝的方向；点它翻个跟头再加快爬走），按虫子画风选写实或可爱版。
func _draw_beetle(s: float) -> void:
	var beetle: Dictionary = critters.get("beetle", {})
	if float(beetle.get("x", -1.0)) < 0.0 or not BEETLE_PATH.has(season): return
	var name := "beetle_cute" if InsectLook.cute() else "beetle_real"
	var flipping := float(beetle.get("flip", -1.0)) >= 0.0
	var col := int(float(beetle.flip) / 0.2) if flipping else int(t * 8.0) % 6
	var f := _frame(name, 1 if flipping else 0, col)
	if f.is_empty(): return
	var src: Rect2 = f[1]
	var h := 20.0 * s / 0.4
	var size := Vector2(src.size.x * h / src.size.y, h)
	var ang := _beetle_angle()
	var left := absf(ang) > PI / 2.0  # 往左爬：图左右翻过来，角度跟着转
	draw_set_transform(_beetle_at() + Vector2(0, -h * 0.35), ang + (PI if left else 0.0), Vector2(-1 if left else 1, 1))
	draw_texture_rect_region(f[0], Rect2(-size / 2.0, size), src)
	draw_set_transform(Vector2.ZERO)


func _draw_ripples(o: Vector2, s: float) -> void:
	for r in ripples:
		_sprite("ripple", 0, mini(5, int(r.t / 0.2)), o + Vector2(r.p) * s, 14.0 * s / 0.4, false, Color(1, 1, 1, 0.85))


func _draw_birds() -> void:
	var birds: Dictionary = critters.get("birds", {})
	if birds.is_empty() or float(birds.get("x", -1.0)) < 0.0 or season == "summer": return
	var vp := _vp()
	for k in 4:
		var p := Vector2(lerpf(-0.1, 1.1, float(birds.x)) * vp.x - k * 14.0, vp.y * (0.16 + 0.02 * sin(k * 1.7)) + k * 3.0)
		_sprite("birds", 0, int(t * 9.0 + k) % 6, p, 7.0)


func _draw_star() -> void:
	var f := _frame("star", 0, mini(5, int((0.9 - float(star.life)) / 0.15)))
	if f.is_empty():
		var tail: Vector2 = star.p - star.v.normalized() * 60.0
		draw_line(tail, star.p, Color(1, 1, 0.92, 0.9 * clampf(star.life, 0, 1)), 2.0)
		return
	_sprite("star", 0, mini(5, int((0.9 - float(star.life)) / 0.15)), star.p, 26.0)


func _draw_golden() -> void:
	var glow := 0.6 + 0.4 * sin(golden.phase * 5.0)
	draw_circle(golden.p, 10.0, Color(1.0, 0.85, 0.3, 0.16 * glow))
	if _frame("golden", 0, 0).is_empty(): draw_circle(golden.p, 3.0, Color(1.0, 0.85, 0.3))
	else: _sprite("golden", 0, int(t * 12.0) % 6, golden.p, 14.0)


func _draw_firefly(b: Dictionary) -> void:
	var a := float(b.get("fade", 1.0))
	if a <= 0.0: return
	var breathe := 0.55 + 0.45 * sin(b.phase * 2.6)
	var r: float = b.r * (1.0 + b.flash * 1.5)
	var warm := season == "winter"  # 冬天是雪里零星的暖光点
	var col := Color(1.0, 0.85, 0.55) if warm else Color(0.92, 1.0, 0.6)
	draw_circle(b.p, r * 6.0, Color(col.r, col.g, col.b, 0.08 * breathe * a + 0.25 * b.flash))
	draw_circle(b.p, r * 1.4, Color(col.r, col.g, col.b, (0.55 + 0.45 * breathe) * a))


## 飘落物：春天樱花瓣（第 1 排）、秋天红叶黄叶（第 2、3 排）、冬天雪（第 4 排，发呆两分钟时一阵大雪）。
func _draw_drift(vp: Vector2) -> void:
	var row: int = int({"spring": 0, "autumn": 1, "winter": 3}.get(season, -1))
	if row < 0: return
	var gust := 2.2 if season == "winter" and not star.is_empty() else 1.0
	for q in drift:
		var speed: float = q[3]
		var x: float = fposmod(float(q[0]) * vp.x + t * (14.0 if season != "winter" else 4.0) * speed * gust + sin(t * 1.1 + q[2]) * 12.0, vp.x)
		var y: float = fposmod(float(q[1]) * vp.y + t * (22.0 if season != "winter" else 18.0) * speed * gust, vp.y)
		var r: int = row if season != "autumn" else (1 if int(q[4]) % 2 == 0 else 2)
		var size := (6.5 if season != "winter" else 3.6) * speed
		if _frame("petals", r, int(q[4])).is_empty():
			draw_circle(Vector2(x, y), size * 0.4, Color(1, 1, 1, 0.8))
			continue
		draw_set_transform(Vector2(x, y), t * speed + q[2] if season != "winter" else 0.0, Vector2.ONE)
		var f := _frame("petals", r, int(q[4]))
		var src: Rect2 = f[1]
		var sz := Vector2(src.size.x * size / src.size.y, size)
		draw_texture_rect_region(f[0], Rect2(-sz / 2.0, sz), src)
		draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- 片尾标题卡（开场动画结尾，主线会话 2026-11-12 定的接法）
const CARD_FADE_OUT := 0.8
var card_mode := false
var card_t := 0.0          # 放了多久
var card_len := 7.0        # 停多久（配 op_title 结尾那段）
var card_end := -1.0       # 开始淡出后走了多久；-1 是还没开始淡出
var card_done := Callable()


## 当片尾标题卡放：黑里淡入分层标题画面、1.2 秒后标题字亮起，停 seconds 秒（含淡入），然后淡到黑、调 on_done。
## 点一下或按任意键提前结束（放了 0.3 秒以后才认，免得跳过开场的那一下顺带把它也跳了）。
func play_card(seconds: float, on_done: Callable) -> void:
	card_mode = true
	card_len = maxf(1.5, seconds)
	card_t = 0.0
	card_end = -1.0
	card_done = on_done


func end_card() -> void:
	if card_end < 0.0: card_end = 0.0


func _card_tick(delta: float) -> void:
	card_t += delta
	if card_end < 0.0 and card_t >= card_len: card_end = 0.0
	if card_end >= 0.0:
		card_end += delta
		if card_end >= CARD_FADE_OUT and card_done.is_valid():
			var done := card_done
			card_done = Callable()
			done.call()
