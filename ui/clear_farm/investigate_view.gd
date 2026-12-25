extends Control
## Close-up search of a stone or a grass clump (user design): hold the mouse and slowly drag the stone
## aside, or part the grass clump by clump; a revealed insect must be clicked before it escapes.
## The session decides what is underneath (stone_flip / bush_search) and times the catch window
## (investigation_advance / investigate_catch); this view only presents and forwards input.
const ContentSprite = preload("res://ui/components/content_sprite.gd")
const Loc = preload("res://runtime/localization.gd")
const MOVE_RATE = 0.55
const STONE_CLEAR = 90.0
const CLUMP_CLEAR = 45.0
const CATCH_RADIUS = 30.0
## 挪得太快会把虫惊跑（用户 2026-11-09）：一次拖动超过这么多像素算猛了一下，猛了 FAST_LIMIT 下就不算小心（开发定）。
const FAST_STEP = 22.0
const FAST_LIMIT = 3
## 第 8 步新加的近景：落叶堆、朽木、树洞（没图先用色块）。
const COLORS = {"leaves": [Color("b5651d"), Color("d08a2e"), Color("8a4b1c")], "log": [Color("6b4a2b"), Color("4a3220")], "hollow": [Color("2a1d12"), Color("5b6b2e"), Color("7a5a36")]}
const PROMPTS = {"stone": "ui.investigate.prompt.stone", "bush": "ui.investigate.prompt.bush", "leaves": "ui.investigate.prompt.leaves", "log": "ui.investigate.prompt.log", "hollow": "ui.investigate.prompt.hollow"}
## 近景美术（2026-11-08，assets/minigames/investigate/，原图和记录在 art_work/minigames_20261108/）：
## 背景 bg、大石头 stone_big 压在湿泥 stone_soil 上，草丛 grass_a～d 压在草根泥地 grass_soil 上，尘土 dust_1～3，手形光标 hand_open/hand_grab。
## 图缺了就退回原来的纯色框和登记表里的小石块、草丛图。
const ART := "res://assets/minigames/investigate/"
## 落叶堆、朽木、树洞的近景图（2026-11-10，提示词 art_work/insect_scenes_20261110/，切图 tools/art/insect_scenes/prepare_insect_scenes.gd）：
## 一种近景要的图齐了就画图，缺哪张都退回色块。bg 整屏背景；soil 虫爬的地面 [图, 宽, 位置]；roll 整件滚开的 [图, 宽, 位置]；
## cover 一块块拨开的 [图名前缀, 几种, 宽, 往下挪多少]。宽和位置是界面坐标（画面 640×360），位置相对画面中心。
const SCENE := {
	"leaves": {"bg": "bg_forest", "soil": ["leaves_soil", 214.0, Vector2(0, 18)], "cover": ["leaves_brown_", 6, 72.0, 10.0], "bits": "bits_leaf_"},
	"log": {"bg": "bg_forest", "soil": ["log_soil", 214.0, Vector2(0, 18)], "roll": ["log_big", 228.0, Vector2(0, -4)], "bits": "bits_wood_"},
	"hollow": {"bg": "hollow_bg", "cover": ["hollow_cover_", 4, 172.0, 0.0], "bits": "bits_wood_"},
}
const STONE_W := 176.0  ## 大石头画多宽（界面坐标，画面 640×360）
const CLUMP_W := 92.0
const INTRO := 0.35  ## 打开时镜头推近、淡入的时长

const InsectRig = preload("res://ui/components/insect_rig.gd")
const InsectMotion = preload("res://ui/components/insect_motion.gd")
const InsectFit = preload("res://ui/components/insect_fit.gd")
var farm
var bug_rig: Node2D = null   ## 这只虫自己的骨架（2026-11-10）：近景里会待机、会朝着走的方向迈步；没有骨架的虫照旧画整只图
var _bug_rig_name := ""
var _bug_prev := Vector2.INF
var _bug_gait := 0.0
## 察觉（2026-11-17 虫子动作四点④）：刚露出来、或手猛地凑近时，虫先一顿——触角竖起、头转向手，NOTICE 秒后才开跑。
## 只是表现：逃跑倒计时照旧由会话算（investigation_advance），一顿的时候倒计时也在走。
var _notice_t := 99.0
var _notice_cd := 0.0
var _last_pointer := Vector2.INF
const NOTICE_FREEZE := 0.55 ## 一顿多久（秒）
const NOTICE_NEAR := 70.0 ## 手离虫多近、动得多快算惊到（像素、像素每秒）
const NOTICE_FAST := 260.0
var kind := "stone"
var target := ""
var state := "covering"
var dragging := false
var stone_offset := Vector2.ZERO
var clumps: Array = []
var insect_at := Vector2.ZERO
var insect_name := ""
var note := ""
var elapsed := 0.0
var close_after := -1.0
var tex := {}
var dust: Array = []  ## {p, age, size}
var bug_vel := Vector2.ZERO
var caught_at := -1.0
var rough := 0  ## 拖得太猛的次数
## 手柄、键盘也能玩（2026-11-10，路线图 M3-01）：移动键（摇杆、十字键、WASD）挪“手”，按住确认键（用工具或查看互动）等于按住鼠标；
## 拖动时手跟着石头、草一起走；虫露出来时把手挪到虫上按确认键抓。
## 摇杆推多少走多快，推满（约 90% 以上）拖动就算“太猛”，和鼠标猛拉一样会把虫吓跑；十字键、方向键速度慢、不会太猛，慢是代价
## （开发定，主管 2026-11-10 定）。第一次用手柄翻时提示“轻推摇杆”（记在首周引导的看过记录里）。
const CURSOR_SPEED := 100.0         ## 十字键、方向键
const CURSOR_SPEED_CATCH := 220.0   ## 虫露出来后（十字键）
const STICK_SLOW := 60.0            ## 摇杆刚推过死区
const STICK_FULL := 300.0           ## 摇杆推满
const FULL_PUSH := 0.9              ## 推到这么多算推满
const ROUGH_EVERY := 0.15           ## 推满拖动时每隔这么久算猛一下（和鼠标一次猛拉一样累计）
var _full_push_time := 0.0
var _hinted := false
var cursor := Vector2.ZERO  ## 手的位置（相对画面中心）
var pointer := "mouse"      ## mouse：手跟鼠标；pad：手跟移动键
var key_held := {}          ## 近景开着时键盘按着的移动键（地图这时不记键）


## 按当季先找 <季节>/<名>.png（2026-11-15 美术画了秋、冬两季：背景、草丛、泥地、冬天的落叶堆），没有再用上一级的图（同地图换季的回退）。
func _tex(name: String) -> Texture2D:
	var season := str(farm._art_season()) if farm != null and farm.has_method("_art_season") else ""
	var key := season + "/" + name
	if not tex.has(key):
		var path := ART + season + "/" + name + ".png"
		if season == "" or not ResourceLoader.exists(path): path = ART + name + ".png"
		tex[key] = load(path) if ResourceLoader.exists(path) else null
	return tex[key]


func _enter_tree() -> void:
	if _tex("hand_open") != null: Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func setup(owner_farm, search_kind: String, target_id: String) -> void:
	farm = owner_farm; kind = search_kind; target = target_id
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if kind=="bush":
		for i in 5: clumps.append({"base":Vector2(-80+i*40,(i%2)*16-8),"offset":Vector2.ZERO})
	elif kind=="leaves":
		for i in 7: clumps.append({"base":Vector2(-84+i*28,(i%3)*12-12),"offset":Vector2.ZERO})
	elif kind=="hollow":
		# 洞口的青苔和树皮上中下叠三块，正好盖住整个洞（2026-11-11 接近景图时调，洞在背景图正中、约 160 见方）
		for i in 3: clumps.append({"base":Vector2([-12, 16, -6][i], -46 + i * 46),"offset":Vector2.ZERO})


func _center() -> Vector2:
	return get_viewport_rect().size/2.0

func _process(delta: float) -> void:
	# 无障碍“小游戏放慢”（2026-11-09）：虫子跑得慢一些，好点中；捉不捉得到的规则不变。
	if farm != null and "settings" in farm: delta *= farm.settings.minigame_scale()
	elapsed += delta
	_move_pointer(delta)
	for puff in dust: puff.age += delta
	dust = dust.filter(func(puff): return puff.age < 0.6)
	_notice_t += delta; _notice_cd -= delta
	if state=="revealed":
		# 手猛地凑过来：虫一顿、转头看手（隔 1.5 秒最多一次）。
		var hand := _pointer_at()
		if _last_pointer != Vector2.INF and _notice_cd <= 0.0 and delta > 0.0:
			var bug_screen := _center() + insect_at
			if hand.distance_to(bug_screen) < NOTICE_NEAR and hand.distance_to(_last_pointer) / delta > NOTICE_FAST:
				_notice_t = 0.0; _notice_cd = 1.5
		_last_pointer = hand
	if state=="revealed":
		# 虫子在泥地上乱爬：随机拐弯，碰到泥地边就折回（点它的判定跟着走）；察觉时一顿不动（逃跑倒计时照走）。
		if _notice_t >= NOTICE_FREEZE:
			if bug_vel == Vector2.ZERO or randf() < delta * 2.5:
				bug_vel = Vector2.from_angle(randf() * TAU) * randf_range(28.0, 60.0)
			insect_at += bug_vel * delta
		if insect_at.length() > 46.0:
			insect_at = insect_at.limit_length(46.0)
			bug_vel = -bug_vel
		if kind in ["stone", "log"] and stone_offset != Vector2.ZERO:  # 不钻回石头底下
			var away := stone_offset.normalized()
			insect_at -= away * maxf(0.0, insect_at.dot(away) + 4.0)
			bug_vel -= away * 2.0 * maxf(0.0, bug_vel.dot(away))
		var timer = farm.session.investigation_advance(delta)
		if timer.get("escaped",false):
			_noise_at = -1.0
			_rustle("bug_escape")
			farm.session.investigation_cancel()
			_finish(Loc.t("ui.investigate.escaped", {"name": Loc.insect(insect_name)}))
	if close_after>=0:
		close_after -= delta
		if close_after<0: _close()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed and state=="revealed" and event.position.distance_to(_center()+insect_at)<=CATCH_RADIUS:
			_catch()
		elif event.pressed and state=="done":
			_close()
		else:
			dragging = event.pressed and state=="covering"
		accept_event()
	elif event is InputEventMouseMotion:
		pointer = "mouse"
		cursor = event.position - _center()
		if dragging and state=="covering":
			_drag(event.position,event.relative)
			accept_event()

## 离开键：手账键（默认 E、Esc，跟改键走）。
func _leave_key() -> String:
	return farm.binds.key_only("menu") if farm != null and "binds" in farm else "Esc"

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.keycode==KEY_ESCAPE:
		farm.session.investigation_cancel()
		_close()
		return
	if farm == null or not "binds" in farm or event.echo: return
	var action: String = farm.binds.action_of_key(event.physical_keycode)
	if action in ["move_up", "move_down", "move_left", "move_right"]:
		if event.pressed: key_held[action] = true
		else: key_held.erase(action)
		pointer = "pad"
		accept_event()
	elif input_action(action, event.pressed):
		accept_event()


## 手柄、键盘的动作（farm 把手柄动作先交给这里，键盘键在上面换成动作）。移动不在这里吃掉：farm 照样记成按住，_move_pointer 去读。
func input_action(action: String, pressed: bool) -> bool:
	match action:
		"use_tool", "interact":
			pointer = "pad"
			_pad_first_hint()
			if pressed:
				if state == "revealed":
					if cursor.distance_to(insect_at) <= CATCH_RADIUS: _catch()
				elif state == "done": _close()
				else: dragging = state == "covering"
			else: dragging = false
			return true
		"menu":
			if pressed:
				farm.session.investigation_cancel()
				_close()
			return true
		"move_up", "move_down", "move_left", "move_right":
			pointer = "pad"
			_pad_first_hint()
	return false


## 第一次用手柄翻石头、拨草：提示轻推摇杆（关了新手提示就不提；看过的记在设置文件里，不再提）。
func _pad_first_hint() -> void:
	if _hinted or farm == null or not "guide" in farm: return
	_hinted = true
	if farm.binds.last_device != "pad" or not farm.guide.enabled or farm.guide.seen.has("pad_search"): return
	farm.guide.seen["pad_search"] = true
	farm._guide_mark("tip", "pad_search")
	farm.save_settings()
	note = Loc.t("guide.pad_search")


func _analog(action: String) -> float:
	return farm.binds.analog(action) if farm != null and "binds" in farm and farm.binds.has_method("analog") else 0.0


func _held(action: String) -> bool:
	return key_held.has(action) or (farm != null and farm.has_method("_action_down") and farm._action_down(action))


## 移动键挪手：拖着的时候手跟着石头、草走（拖动量照鼠标一样交给 _drag）；没拖的时候手自己挪，虫露出来时挪得快一点。
func _move_pointer(delta: float) -> void:
	if pointer != "pad" or farm == null: return
	var dt := minf(delta, 0.1)
	var stick := Vector2(_analog("move_right") - _analog("move_left"), _analog("move_down") - _analog("move_up"))
	var step := Vector2.ZERO
	var full := false
	if stick != Vector2.ZERO:
		# 摇杆：推多少走多快；推满算猛
		var push := minf(stick.length(), 1.0)
		full = push >= FULL_PUSH
		step = stick.normalized() * lerpf(STICK_SLOW, STICK_FULL, push) * dt
	else:
		var dir := Vector2(float(_held("move_right")) - float(_held("move_left")), float(_held("move_down")) - float(_held("move_up")))
		if dir == Vector2.ZERO:
			_full_push_time = 0.0
			return
		step = dir.normalized() * (CURSOR_SPEED_CATCH if state == "revealed" else CURSOR_SPEED) * dt
	if dragging and state == "covering":
		if full:
			var scale: float = farm.settings.minigame_scale() if "settings" in farm else 1.0
			_full_push_time += dt
			while _full_push_time >= ROUGH_EVERY / maxf(scale, 0.3):
				_full_push_time -= ROUGH_EVERY / maxf(scale, 0.3)
				_jerk()
		else: _full_push_time = 0.0
		_drag(_center() + cursor, step)
		cursor += step * MOVE_RATE
	else:
		cursor += step
	var half := get_viewport_rect().size * 0.45
	cursor = cursor.clamp(-half, half)


## 手画在哪：用手柄、键盘时在 cursor，用鼠标时跟鼠标。
func _pointer_at() -> Vector2:
	return _center() + cursor if pointer == "pad" else get_local_mouse_position()


## 提示随设备：手柄写“摇杆挪手、按住 A 拖”，键鼠照旧写“按住鼠标”。
func _prompt() -> String:
	if farm != null and "binds" in farm and farm.binds.last_device == "pad":
		var hold: String = farm.binds.pad_label("use_tool")
		return Loc.t("ui.investigate.pad_hint", {"move": farm.binds.prompt("move_up"), "hold1": hold, "hold2": hold})
	return Loc.t(str(PROMPTS.get(kind, "ui.investigate.prompt.stone")))

## 挪石头、拨草的声音（隔一会儿响一下，不连成一片）。
var _noise_at := -1.0
func _rustle(id: String) -> void:
	if elapsed - _noise_at < 0.32: return
	_noise_at = elapsed
	var audio = get_node_or_null("/root/Audio")
	if audio != null: audio.sfx(id, -4.0)

## 猛了一下（鼠标一次猛拉，或摇杆推满拖了一会儿）：猛够 FAST_LIMIT 下就不算小心，先提醒一句。
func _jerk() -> void:
	rough += 1
	if rough == FAST_LIMIT: note = Loc.t("ui.investigate.too_rough")


## Only the part under the cursor moves, and slowly, so the search reads as careful work.
func _drag(at: Vector2, relative: Vector2) -> void:
	if state!="covering": return
	var local = at-_center()
	# 挪太快会惊跑（无障碍“小游戏放慢”时放宽）。
	var scale: float = farm.settings.minigame_scale() if farm != null and "settings" in farm else 1.0
	if relative.length() > FAST_STEP / maxf(scale, 0.3): _jerk()
	var rolling := kind in ["stone", "log"]
	if not rolling and relative.length() > 0.5: _rustle("grass_rustle")
	if rolling:
		if local.distance_to(stone_offset)<=(70.0 if kind=="stone" else 100.0):
			stone_offset += relative*MOVE_RATE
			if relative.length() > 0.5: _rustle("stone_lift")
			# 石头蹭着地走：后沿隔一会儿扬一小团土
			if relative.length() > 0.5 and (dust.is_empty() or dust[-1].age > 0.08):
				dust.append({"p": stone_offset - relative.normalized() * STONE_W * 0.42 + Vector2(randf_range(-10, 10), randf_range(8, 22)), "age": 0.0, "size": randf_range(0.7, 1.1)})
		if stone_offset.length()>=STONE_CLEAR: _reveal()
		return
	var cleared = 0
	for clump in clumps:
		if local.distance_to(clump.base+clump.offset)<=30.0:
			clump.offset += Vector2(relative.x,relative.y*0.3)*MOVE_RATE
			if relative.length() > 0.5 and randf() < 0.15:
				dust.append({"p": clump.base + clump.offset + Vector2(0, 24), "age": 0.0, "size": 0.6})
		if clump.offset.length()>=CLUMP_CLEAR: cleared += 1
	if cleared==clumps.size(): _reveal()

const ACTIONS = {"stone": ["stone_flip", "stone_id"], "bush": ["bush_search", "bush_id"], "leaves": ["leaves_search", "pile_id"], "log": ["log_roll", "log_id"], "hollow": ["hollow_peek", "tree_key"]}
func _reveal() -> void:
	state = "waiting"; dragging = false
	var done = farm._command(ACTIONS[kind][0],{ACTIONS[kind][1]:target,"careful":rough < FAST_LIMIT})
	if not done.get("ok",false):
		_close()
		return
	var result = done.get("result",{})
	var revealed = result.get("revealed",{})
	if result.has("scared"):
		_rustle("bug_escape")
		_finish(Loc.t("ui.investigate.scared", {"name": str(farm.session.InsectLife.metadata(str(result.scared)).get("name", Loc.t("ui.investigate.bug_default")))}))
		return
	if revealed.is_empty():
		var items: Array = result.get("items",[])
		_finish(Loc.t("ui.investigate.found_item", {"item": farm._item_name(str(items[0].id))}) if not items.is_empty() else Loc.t("ui.investigate.found_nothing"))
		return
	insect_name = str(revealed.get("name", Loc.t("ui.investigate.bug_default")))
	var angle = float(abs(target.hash())%628)/100.0
	insect_at = Vector2(cos(angle),sin(angle))*40.0
	if kind in ["stone", "log"] and stone_offset != Vector2.ZERO:  # 露在石头挪开的那一边，不压在石头底下
		insect_at = -stone_offset.normalized() * 22.0
	for k in 5: dust.append({"p": insect_at + Vector2.from_angle(k * TAU / 5.0) * 14.0, "age": 0.0, "size": 0.55})
	state = "revealed"
	_notice_t = 0.0; _notice_cd = 1.0; _last_pointer = Vector2.INF # 刚露出来先察觉一下
	note = Loc.t("ui.investigate.revealed", {"name": Loc.insect(insect_name)})

func _catch() -> void:
	state = "waiting"
	caught_at = elapsed
	var caught = farm._command("investigate_catch",{})
	_finish(Loc.t("ui.investigate.caught", {"name": Loc.insect(insect_name)}) if caught.get("ok",false) else Loc.t("ui.investigate.fled", {"name": Loc.insect(insect_name)}))

func _finish(text: String) -> void:
	state = "done"; note = Loc.t("ui.investigate.done_close", {"text": text})
	farm.tell(text)
	close_after = 2.5

func _close() -> void:
	if is_instance_valid(farm): farm._sync_view()
	queue_free()

## 画一张图：中心在 at，宽 w（高按比例），可带透明度和旋转。
func _pic(name: String, at: Vector2, w: float, alpha: float = 1.0, angle: float = 0.0, tint: Color = Color.WHITE) -> void:
	var t := _tex(name)
	if t == null: return
	var size := Vector2(w, w * t.get_height() / t.get_width())
	draw_set_transform(at, angle, Vector2.ONE)
	draw_texture_rect(t, Rect2(-size * 0.5, size), false, Color(tint.r, tint.g, tint.b, alpha))
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if _tex("bg") != null and _tex("stone_big") != null:
		_draw_art()
		return
	var c = _center(); var panel = get_viewport_rect().size*0.8
	draw_rect(Rect2(Vector2.ZERO,get_viewport_rect().size),Color(0,0,0,0.6))
	draw_rect(Rect2(c-panel/2.0,panel),Color("3b5b2e"))
	draw_rect(Rect2(c-panel/2.0,panel),Color("e8d8a8"),false,2.0)
	var font = get_theme_default_font()
	var line = note if not note.is_empty() else Loc.t("ui.investigate.footer", {"prompt": _prompt(), "leave": _leave_key()})
	draw_string(font,Vector2(c.x-panel.x/2.0,c.y-panel.y/2.0+18),line,HORIZONTAL_ALIGNMENT_CENTER,panel.x,11,Color.WHITE)
	if pointer == "pad": draw_arc(_pointer_at(), 10.0, 0.0, TAU, 16, Color.WHITE, 2.0)  # 没有手形图时用圈表示手柄的手
	if COLORS.has(kind):
		_c = c; _z = 1.0
		_draw_blocks(Vector2.INF if state != "revealed" else c + insect_at)
		return
	if not farm._art_loaded: return
	if state=="revealed":
		var bug_art = farm._art_id_by_name(insect_name,"insect")
		var visual = farm._art_visual(bug_art,{"usage":"map"})
		var wobble = Vector2(sin(elapsed*9.0),cos(elapsed*7.0))*3.0
		ContentSprite.draw_variant(self,c+insect_at+wobble+Vector2(0,16),visual,elapsed,1.5)
	if kind=="stone":
		ContentSprite.draw_variant(self,c+stone_offset+Vector2(0,60),farm.art.visual("scenery:small_stone",{"usage":"map"}),elapsed,4.0)
	else:
		for clump in clumps:
			ContentSprite.draw_variant(self,c+clump.base+clump.offset+Vector2(0,40),farm.art.visual("scenery:grass_clump",{"usage":"map"}),elapsed,2.0)


var _z := 1.0
var _c := Vector2.ZERO


## 近景美术画法：背景、湿泥、石头或草丛、虫子乱爬、尘土、抓住时的闪光、手形光标；打开时镜头推近淡入。
func _draw_art() -> void:
	if bug_rig != null: bug_rig.visible = false # 这一帧画到虫子时再显示
	var view := get_viewport_rect().size
	_c = _center()
	var t := clampf(elapsed / INTRO, 0.0, 1.0)
	var fade := 1.0 - pow(1.0 - t, 3.0)
	_z = lerpf(1.12, 1.0, fade)
	var bg_size := view * _z
	var scene := _scene_art()
	draw_texture_rect(_tex(str(scene.bg)) if not scene.is_empty() else _tex("bg"), Rect2(_c - bg_size * 0.5, bg_size), false)
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.05, 0.07, 0.04, 0.12))
	var bug := Vector2.INF
	if state == "revealed" or (state == "waiting" and caught_at < 0.0 and insect_name != ""):
		bug = _c + insect_at
	if not scene.is_empty():
		_draw_scene(scene, bug)
	elif COLORS.has(kind):
		_draw_blocks(bug)
	elif kind == "stone":
		_soil_shadow(_c + Vector2(0, 12), STONE_W * 0.5)
		_zpic("stone_soil", _c + Vector2(0, 10), STONE_W * 0.92, 1.0, 0.0, Color(0.72, 0.66, 0.6))  # 石头底下的湿泥压暗，和周围泥地分开
		if bug != Vector2.INF: _draw_bug(bug)
		var lift := Vector2(0, -3) if dragging else Vector2.ZERO
		_zpic("stone_big", _c + stone_offset + lift, STONE_W * (1.03 if dragging else 1.0))
	else:
		_soil_shadow(_c + Vector2(0, 28), 110.0)
		_zpic("grass_soil", _c + Vector2(0, 26), 210.0, 1.0, 0.0, Color(0.74, 0.7, 0.64))
		if bug != Vector2.INF: _draw_bug(bug)
		for i in clumps.size():
			var clump = clumps[i]
			_zpic(["grass_a", "grass_b", "grass_c", "grass_d"][i % 4], _c + clump.base + clump.offset + Vector2(0, 12), CLUMP_W, 1.0, clump.offset.x * 0.004)
	# 扬起来的东西：石头、草丛是尘土；落叶堆是碎叶，朽木、树洞是木屑（有图时）
	var bits := str(scene.get("bits", "dust_"))
	if _tex(bits + "1") == null or _tex(bits + "2") == null or _tex(bits + "3") == null: bits = "dust_"
	for puff in dust:
		var frame := bits + ("1" if puff.age < 0.18 else ("2" if puff.age < 0.36 else "3"))
		# 碎叶、木屑三帧是同一比例切的、宽度各不同：按图宽换算，帧之间不忽大忽小（尘土三帧照旧）
		var k := 1.0 if bits == "dust_" else float(_tex(frame).get_width()) / float(_tex(bits + "2").get_width())
		_zpic(frame, _c + puff.p, 34.0 * puff.size * (1.0 + puff.age) * k, clampf((0.6 - puff.age) / 0.25, 0.0, 1.0))
	if caught_at >= 0.0 and elapsed - caught_at < 0.6:
		# 抓到虫的闪光（2026-11-15 换成画好的 catch_flash.png：4 帧、每帧 64 见方、中心锚点；原来程序画一圈弧线和六道短线）
		var k := (elapsed - caught_at) / 0.6
		var flash := _tex("catch_flash")
		if flash != null:
			var cell := flash.get_height()
			var w := 64.0 * (0.8 + 0.5 * k)
			draw_texture_rect_region(flash, Rect2(_c + insect_at - Vector2(w, w) * 0.5, Vector2(w, w)), Rect2(mini(3, int(k * 4.0)) * cell, 0, cell, cell), Color(1, 1, 1, 1.0 - maxf(0.0, k - 0.6) / 0.4))
	var font = get_theme_default_font()
	var line = note if not note.is_empty() else Loc.t("ui.investigate.footer", {"prompt": _prompt(), "leave": _leave_key()})
	var tw: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_rect(Rect2(Vector2(view.x * 0.5 - tw * 0.5 - 12, 14), Vector2(tw + 24, 22)), Color(0.1, 0.12, 0.08, 0.62))
	draw_string(font, Vector2(view.x * 0.5 - tw * 0.5, 30), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("fff6dc"))
	if _tex("hand_open") != null:
		var m := _pointer_at()
		_pic("hand_grab" if dragging else "hand_open", m + Vector2(4, 12), 30.0)
	if fade < 1.0:
		draw_rect(Rect2(Vector2.ZERO, view), Color(0, 0, 0, (1.0 - fade) * 0.85))


## 这种近景的图齐不齐：齐了返回 SCENE 里那一项（秋天的落叶堆换成红黄落叶，那套不齐就还用褐色的），不齐返回空。
func _scene_art() -> Dictionary:
	if not SCENE.has(kind): return {}
	var scene: Dictionary = SCENE[kind]
	if _tex(str(scene.bg)) == null: return {}
	for part in ["soil", "roll"]:
		if scene.has(part) and _tex(str(scene[part][0])) == null: return {}
	if scene.has("cover"):
		for i in int(scene.cover[1]):
			if _tex(str(scene.cover[0]) + str(i + 1)) == null: return {}
		if kind == "leaves" and farm != null and farm.has_method("_art_season") and str(farm._art_season()) == "autumn":
			var all := true
			for i in int(scene.cover[1]):
				if _tex("leaves_autumn_" + str(i + 1)) == null: all = false
			if all:
				scene = scene.duplicate()
				scene.cover = ["leaves_autumn_", scene.cover[1], scene.cover[2], scene.cover[3]]
	return scene


## 落叶堆、朽木、树洞的近景图：虫爬的地面、盖在上面的一把把落叶（青苔树皮）或整根朽木、虫。树洞的洞画在背景里，不另画地面。
## 虫只在露出来以后才画，画在最上面：落叶、盖片拨开的方向各不相同，朽木横着滚开时一头还压在中间，画在底下会被挡住。
func _draw_scene(scene: Dictionary, bug: Vector2) -> void:
	if scene.has("soil"):
		var at: Vector2 = _c + scene.soil[2]
		_soil_shadow(at + Vector2(0, 2), float(scene.soil[1]) * 0.5)
		_zpic(str(scene.soil[0]), at, float(scene.soil[1]))
	if scene.has("roll"):
		var lift := Vector2(0, -3) if dragging else Vector2.ZERO
		_zpic(str(scene.roll[0]), _c + stone_offset + scene.roll[2] + lift, float(scene.roll[1]) * (1.02 if dragging else 1.0))
	if scene.has("cover"):
		for i in clumps.size():
			var clump = clumps[i]
			_zpic(str(scene.cover[0]) + str(i % int(scene.cover[1]) + 1), _c + clump.base + clump.offset + Vector2(0, float(scene.cover[3])), float(scene.cover[2]), 1.0, clump.offset.x * 0.003)
	if bug != Vector2.INF: _draw_bug(bug)


## 落叶堆、朽木、树洞的色块（图没到齐时用，开发定）：泥地、虫、盖在上面的落叶、朽木或青苔树皮。
func _draw_blocks(bug: Vector2) -> void:
	var colors: Array = COLORS[kind]
	if kind == "hollow":
		draw_rect(Rect2(_c + Vector2(-90, -110) * _z, Vector2(180, 220) * _z), Color("5a4630"))  # 树干
		_soil_shadow(_c, 48.0)
		_ellipse(_c, Vector2(46, 34), colors[0])  # 黑乎乎的洞
	else:
		_soil_shadow(_c + Vector2(0, 20), 110.0)
		_ellipse(_c + Vector2(0, 18), Vector2(100, 42), Color("4a3a28"))
	if bug != Vector2.INF: _draw_bug(bug)
	if kind == "log":
		var at := _c + (stone_offset + Vector2(0, -4)) * _z
		draw_rect(Rect2(at - Vector2(110, 26) * _z, Vector2(220, 52) * _z), colors[0])
		draw_rect(Rect2(at - Vector2(110, 26) * _z, Vector2(220, 10) * _z), Color("7d8a3a"))  # 青苔
		_ellipse(at + Vector2(110, 0) * _z, Vector2(12, 26), colors[1])
		return
	for i in clumps.size():
		var clump = clumps[i]
		_ellipse(_c + (clump.base + clump.offset + Vector2(0, 10)) * _z, Vector2(30, 18) if kind == "leaves" else Vector2(22, 16), colors[1 + i % 2] if kind == "hollow" else colors[i % colors.size()])


func _ellipse(at: Vector2, r: Vector2, color: Color) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0, r.y / r.x))
	draw_circle(Vector2.ZERO, r.x * _z, color)
	draw_set_transform(Vector2.ZERO)


## 按镜头推近的倍数画图（以画面中心为准缩放位置和大小）。
func _zpic(name: String, at: Vector2, w: float, alpha: float = 1.0, angle: float = 0.0, tint: Color = Color.WHITE) -> void:
	_pic(name, _c + (at - _c) * _z, w * _z, alpha, angle, tint)


## 虫子：登记表里这只虫的地图图，爬的时候一抖一抖；没有图就画个小黑点。
func _draw_bug(at: Vector2) -> void:
	var wobble := Vector2(sin(elapsed * 23.0), cos(elapsed * 19.0)) * 1.2
	var pos := _c + (at - _c) * _z + wobble
	draw_set_transform(pos + Vector2(2, 5), 0.0, Vector2(1, 0.4))
	draw_circle(Vector2.ZERO, 9.0, Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO)
	if _rig_ready():
		var still := _c + (at - _c) * _z
		var moved := (at - _bug_prev) if _bug_prev != Vector2.INF else Vector2.ZERO
		_bug_prev = at
		bug_rig.visible = true
		bug_rig.position = still
		# 大小按整只外框定（共用规则 insect_fit.gd，2026-11-11）：原来只按身体长，盲蛛这类身子小、腿特别长的，腿撑出去半个画面。
		bug_rig.scale = Vector2.ONE * _bug_scale()
		if state == "revealed" and _notice_t < InsectMotion.NOTICE + 0.3:
			# 察觉：头转向手（骨架按 look 转头），触角竖起、身子一顿。
			var to_hand := _pointer_at() - still
			bug_rig.set_meta("look", rad_to_deg(angle_difference(bug_rig.rotation - PI * 0.5, to_hand.angle())))
			bug_rig.pose("notice", _notice_t)
			bug_rig.remove_meta("look")
		elif moved.length() > 0.25:
			bug_rig.rotation = lerp_angle(bug_rig.rotation, moved.angle() + PI * 0.5, 0.35)
			_bug_gait += moved.length() * 0.03
			bug_rig.pose("crawl", _bug_gait)
		else: bug_rig.pose("idle", elapsed)
		return
	if farm != null and farm._art_loaded:
		var visual = farm._art_visual(farm._art_id_by_name(insect_name, "insect"), {"usage": "map"})
		if not visual.is_empty():
			ContentSprite.draw_variant(self, pos + Vector2(0, 8), visual, elapsed, 1.6)
			return
	draw_circle(pos, 5.0, Color("2b2118"))


## 近景里虫的骨架缩放：这一档的虫体长画 43 像素（再乘镜头推近的倍数），按整只外框修正。
func _bug_scale() -> float:
	return InsectFit.scale_for(bug_rig, 43.0 * _z)


## 这只虫有自己的骨架就建一个（换了虫就重建）。
func _rig_ready() -> bool:
	if farm == null or insect_name == "": return false
	if _bug_rig_name != insect_name:
		_bug_rig_name = insect_name
		if bug_rig != null: bug_rig.queue_free(); bug_rig = null
		var path: String = farm._own_rig(insect_name)
		if path != "":
			bug_rig = InsectRig.new()
			bug_rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			add_child(bug_rig)
			var look := {"rig": path}
			var motion := InsectMotion.kind_for(insect_name)
			if motion != "": look["motion"] = motion
			bug_rig.setup(look)
			bug_rig.z_index = 1
			InsectFit.measure(bug_rig)
			_bug_prev = Vector2.INF
	return bug_rig != null


## 湿泥下面垫一层暗影（椭圆），让它像是陷下去一点。
func _soil_shadow(at: Vector2, r: float) -> void:
	var pos := _c + (at - _c) * _z
	draw_set_transform(pos, 0.0, Vector2(1.0, 0.55))
	draw_circle(Vector2.ZERO, r * _z, Color(0.08, 0.05, 0.03, 0.35))
	draw_set_transform(Vector2.ZERO)
