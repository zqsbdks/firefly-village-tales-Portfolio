extends Control
const Loc = preload("res://runtime/localization.gd")
## 节日小游戏画面（2026-11-07；2026-11-08 换正式美术 assets/minigames/festival/）：春巡回马戏团的三项（软环、接球、纸花）和泉水花火祭的花火。
## 马戏团按策划第 3 节：软环看摆动指针按 E/点一下，甜区 10、外圈 5；接球喊“接！”后 1.5 秒内按得 10，提前按不算也不扣；
## 纸花看清在哪个杯子下，盖上换位三次后点杯子，对了 10。每项 3 次，共 90 分。分数交给 farm 提交 festival_game（练习不提交）。
## 时间在画面开着时停住（farm 把它当成 investigate_view 一类的全屏画面）。
const INK = Color("294d52")
const PAPER = Color("f4ecd1")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const ART := "res://assets/minigames/festival/"
const FW_KINDS := ["gold", "red", "silver", "sakura"]
const FW_GLOW := {"gold": Color(1.0, 0.72, 0.3), "red": Color(1.0, 0.38, 0.32), "silver": Color(0.85, 0.85, 1.0), "sakura": Color(1.0, 0.55, 0.78)}
## 计量条 gauge.png 宽 940：指针摆到头离中心 456 像素，这样图上橙区边落在 0.35、黄区边约 0.13，和计分的 0.35、0.12 对得上。
const GAUGE_W := 330.0
const GAUGE_RANGE := 456.0 / 940.0 * GAUGE_W
const STAGE := Vector2(320, 232)  # 舞台台面中间（640×360 画面，对 circus_bg.png）
const STATION_ICON := ["ring_1", "ball_2", "flower"]
## 成绩章三枚（金、银、暗铜，各 42 格）和接球闪光（借翻找近景的抓虫闪光），2026-11-15 美术画好
var medals: Texture2D = load(ART + "score_medals.png") if ResourceLoader.exists(ART + "score_medals.png") else null
var catch_flash: Texture2D = load("res://assets/minigames/investigate/catch_flash.png") if ResourceLoader.exists("res://assets/minigames/investigate/catch_flash.png") else null

var farm
var mode := "circus"
var formal := false
var scores: Array = []
var station := 0
var round_index := 0
var phase := ""
var t := 0.0
var wait := 0.0
var pointer := 0.0
var cups: Array = [0, 1, 2]
var flower := 0
var swaps: Array = []
var swap_t := 0.0
var message := ""
var bursts: Array = []  # 花火：{x, y, kind, t, w, rise}
var rng := RandomNumberGenerator.new()
var picked := -1  # 纸花：这一轮点了哪个位置（只用来揭杯子）
var fx: Control  # 花火的加亮层
var _tex := {}
## 无障碍（2026-11-09）：暂停键停住（正式挑战也能停，停着不计时）；“小游戏放慢”时时钟走慢，反应时间放宽，计分规则不变。
var paused := false
## 纸花猜杯用手柄、键盘挑杯子（2026-11-10 M3-01）：左右挑、确认键掀开；画金色箭头指着。
var cup_sel := 1


var _tune := ""  # 这场小游戏压进声音栈的曲子

func setup(owner_farm, game_mode: String, is_formal: bool) -> void:
	farm = owner_farm
	mode = game_mode
	formal = is_formal
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	rng.seed = hash("%s|%d" % [str(farm.session._save_id), Time.get_ticks_usec()])
	fx = Control.new()
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = add
	fx.draw.connect(_draw_fx)
	add_child(fx)
	var audio = farm.get_node_or_null("/root/Audio")  # 马戏团、看花火各放这场节日的专属曲子（2026-11-09，原来是通用节日曲和夜曲）
	if audio != null:
		_tune = audio.festival_tune("festival.spring_circus" if mode == "circus" else "festival.spring_water_fireworks")
		audio.push_music(_tune)
	if mode == "circus": _start_station(0)
	else:
		bursts.append(_new_burst(330.0))
		phase = "show"
		message = Loc.t("ui.festival.fireworks_start")


func _start_station(i: int) -> void:
	station = i
	round_index = 0
	_start_round()


func _start_round() -> void:
	t = 0.0
	picked = -1
	match station:
		0:
			phase = "ring"
			message = Loc.t("ui.festival.ring_prompt", {"round": round_index + 1, "key": _key("interact")})
		1:
			phase = "catch_wait"
			wait = rng.randf_range(0.8, 2.2)
			message = Loc.t("ui.festival.catch_prompt", {"round": round_index + 1})
		2:
			phase = "flower_show"
			flower = rng.randi_range(0, 2)
			cups = [0, 1, 2]
			swaps = []
			for k in 3:
				var a := rng.randi_range(0, 2)
				swaps.append([a, (a + rng.randi_range(1, 2)) % 3])
			message = Loc.t("ui.festival.flower_prompt", {"round": round_index + 1})


func _snd(id: String, db := 0.0) -> void:
	var audio = get_node_or_null("/root/Audio")
	if audio != null: audio.sfx(id, db)


func _exit_tree() -> void:
	var audio = get_node_or_null("/root/Audio")
	if audio != null and _tune != "": audio.pop_music(_tune)  # 压进去的是哪首就弹哪首（2026-11-09，原来弹的名字对不上，专属曲一直留在栈里）


func _score(points: int, note: String) -> void:
	_snd("festival_ring" if points >= 10 else ("festival_ball" if points > 0 else "bug_escape"))
	scores.append(points)
	message = Loc.t("ui.festival.score_line", {"note": note, "points": points})
	phase = "pause"
	t = 0.0


func _next() -> void:
	round_index += 1
	if round_index < 3:
		_start_round()
	elif station < 2:
		_start_station(station + 1)
	else:
		phase = "done"
		var total := 0
		for v in scores: total += int(v)
		message = Loc.t("ui.festival.total_formal" if formal else "ui.festival.total_practice", {"total": total})


func _process(delta: float) -> void:
	if paused:
		queue_redraw()
		return
	if farm != null and "settings" in farm: delta *= farm.settings.minigame_scale()
	t += delta
	match phase:
		"ring":
			pointer = sin(t * 3.2)
		"catch_wait":
			if t >= wait:
				phase = "catch"
				t = 0.0
				message = Loc.t("ui.festival.catch_go")
				_snd("ui_notify")
		"catch":
			if t > 1.5: _score(0, Loc.t("ui.festival.catch_miss"))
		"flower_show":
			if t > 1.2:
				phase = "flower_swap"
				t = 0.0
				swap_t = 0.0
		"flower_swap":
			swap_t += delta
			if swap_t > 0.45:
				swap_t = 0.0
				_snd("ui_page", -6.0)
				var s: Array = swaps.pop_front()
				var tmp = cups[s[0]]
				cups[s[0]] = cups[s[1]]
				cups[s[1]] = tmp
				if swaps.is_empty():
					phase = "flower_pick"
					cup_sel = 1
					message = _pick_hint()
		"pause":
			if t > 0.9: _next()
		"show":
			if bursts.size() < 10 and rng.randf() < delta * 1.4:
				bursts.append(_new_burst(rng.randf_range(90, 560)))
			for b in bursts:
				b.t += delta
				if b.t >= b.rise and not b.get("boomed", false):  # 升到顶炸开时“砰”一声
					b.boomed = true
					_snd("firework_boom", -2.0)
			bursts = bursts.filter(func(b): return b.t < b.rise + 2.2)
	queue_redraw()
	if fx != null: fx.queue_redraw()


func _new_burst(x: float) -> Dictionary:
	_snd("firework_launch", -6.0)
	return {"x": x, "y": rng.randf_range(55, 130), "kind": FW_KINDS[rng.randi() % FW_KINDS.size()], "t": 0.0,
		"w": rng.randf_range(95, 150), "rise": rng.randf_range(0.6, 0.9)}


func _cup_x(slot: int) -> float:
	return 220.0 + slot * 100.0


func press(slot: int = -1) -> void:
	match phase:
		"ring":
			var off := absf(pointer)
			_score(10 if off < 0.12 else 5 if off < 0.35 else 0, Loc.t("ui.festival.ring_bull" if off < 0.12 else ("ui.festival.ring_outer" if off < 0.35 else "ui.festival.ring_miss")))
		"catch":
			_score(10, Loc.t("ui.festival.catch_ok"))
		"flower_pick":
			if slot < 0: return
			picked = slot
			_score(10 if cups[slot] == flower else 0, Loc.t("ui.festival.flower_ok" if cups[slot] == flower else "ui.festival.flower_miss"))
		"done":
			_finish()
		"show":
			if t > 2.0: _finish()


func _finish() -> void:
	if is_instance_valid(farm): farm.festival_game_done(mode, formal, scores)
	queue_free()


func _gui_input(event: InputEvent) -> void:
	if paused: return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var slot := -1
		if phase == "flower_pick":
			for i in 3:
				if absf(event.position.x - _cup_x(i)) < 34 and absf(event.position.y - 210) < 40: slot = i
		press(slot)
		accept_event()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key: int = event.physical_keycode
	if _is("pause", key) and phase != "done": paused = not paused
	elif paused: pass
	elif phase == "flower_pick" and key >= KEY_1 and key <= KEY_3: press(key - KEY_1)
	elif phase == "flower_pick" and (_is("move_left", key) or _is("move_right", key)): input_action("move_left" if _is("move_left", key) else "move_right", true)
	elif (key == KEY_ESCAPE or _is("menu", key)) and phase != "done" and not formal: _finish()
	elif key in [KEY_X, KEY_C, KEY_E, KEY_SPACE, KEY_ENTER] or _is("interact", key) or _is("use_tool", key): press(cup_sel if phase == "flower_pick" else -1)
	get_viewport().set_input_as_handled()


## 手柄的动作（farm 先交给这里）：暂停、离开、挑杯子、确认。
func input_action(action: String, pressed: bool) -> bool:
	if not pressed: return false
	if action == "pause":
		if phase != "done": paused = not paused
		return true
	if paused: return action in ["use_tool", "interact", "menu", "move_left", "move_right"]
	match action:
		"move_left", "move_right":
			if phase != "flower_pick": return false
			cup_sel = clampi(cup_sel + (1 if action == "move_right" else -1), 0, 2)
			queue_redraw()
			return true
		"use_tool", "interact":
			press(cup_sel if phase == "flower_pick" else -1)
			return true
		"menu":
			if phase != "done" and not formal: _finish()
			return true
	return false


func _pick_hint() -> String:
	if farm != null and "binds" in farm and farm.binds.last_device == "pad":
		return Loc.t("ui.festival.pick_pad", {"left": farm.binds.key_only("move_left"), "right": farm.binds.key_only("move_right"), "pick": farm.binds.key_only("interact")})
	return Loc.t("ui.festival.pick_kb")


func _draw() -> void:
	var vs := get_viewport_rect().size
	var f: Font = farm.font
	var bg := _t("fireworks_bg" if mode == "fireworks" else "circus_bg")
	if bg != null: draw_texture_rect(bg, Rect2(Vector2.ZERO, vs), false)
	else: draw_rect(Rect2(Vector2.ZERO, vs), Color(0.03, 0.05, 0.08, 0.86))
	if mode == "fireworks":
		_note(f, message, 336.0)
		return
	_draw_header(f)
	match station:
		0: _draw_rings()
		1: _draw_catch(f)
		2: _draw_cups(f)
	_note(f, message, 336.0)
	if paused: _note(f, Loc.t("ui.festival.paused", {"key": _key("pause")}), 180.0)


func _key(action: String) -> String:
	return farm.binds.key_only(action) if farm != null and "binds" in farm else action


func _is(action: String, key: int) -> bool:
	return farm != null and "binds" in farm and farm.binds.has_key(action, key)


func _t(name: String) -> Texture2D:
	if not _tex.has(name):
		var p := ART + name + ".png"
		_tex[name] = load(p) if ResourceLoader.exists(p) else null
	return _tex[name]


## 以 center 为中心按宽 w 画一张图（高按比例），sx、sy 为负就翻转；返回画出来的高。
func _spr(name: String, center: Vector2, w: float, angle := 0.0, tint := Color.WHITE, sy := 1.0, ci: CanvasItem = null, sx := 1.0) -> float:
	var tex := _t(name)
	if tex == null: return 0.0
	var c: CanvasItem = ci if ci != null else self
	var h := w * tex.get_height() / tex.get_width()
	c.draw_set_transform(center, angle, Vector2(sx, sy))
	c.draw_texture_rect(tex, Rect2(-w / 2.0, -h / 2.0, w, h), false, tint)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return h


## 脚底（下边中点）放在 at。
func _foot(name: String, at: Vector2, w: float, flip := false) -> void:
	var tex := _t(name)
	if tex == null: return
	var h := w * tex.get_height() / tex.get_width()
	_spr(name, at - Vector2(0, h / 2.0), w, 0.0, Color.WHITE, 1.0, null, -1.0 if flip else 1.0)


func _panel(r: Rect2) -> Color:
	if UiSkin.draw_panel(self, r): return INK
	draw_rect(r, Color(0.05, 0.06, 0.08, 0.7))
	return PAPER


func _note(f: Font, text: String, y: float) -> void:
	if text == "": return
	var w := clampf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 48.0, 160.0, 600.0)
	var r := Rect2(320.0 - w / 2.0, y - 16.0, w, 30.0)
	var ink := _panel(r)
	draw_string(f, Vector2(r.position.x, y + 4.0), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, ink)


func _shout(f: Font, text: String, at: Vector2, font_size: int) -> void:
	draw_string_outline(f, at - Vector2(100, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 200, font_size, 6, Color(0.24, 0.1, 0.06))
	draw_string(f, at - Vector2(100, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 200, font_size, Color("ffe27a"))


## 左上角题签、右上角三项九次的成绩点（金 10、银 5、暗 0）。
func _draw_header(f: Font) -> void:
	var r := Rect2(14, 10, 214, 30)
	var ink := _panel(r)
	draw_string(f, Vector2(r.position.x + 14, r.position.y + 20), Loc.t("ui.festival.header_formal" if formal else "ui.festival.header_practice"), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 12, ink)
	var s := Rect2(398, 10, 228, 30)
	var _ink := _panel(s)
	for k in 3:
		var x0 := s.position.x + 16 + k * 72
		_spr(STATION_ICON[k], Vector2(x0 + 8, s.position.y + 15), 18.0)
		for j in 3:
			var idx := k * 3 + j
			# 成绩章（2026-11-15 换成画好的 score_medals.png：金、银、暗铜三枚 42 格，原来程序画色点）；还没投的那次画一枚淡的暗铜
			var at := Vector2(x0 + 26 + j * 12, s.position.y + 15)
			var cell := 2
			var a := 0.35
			if idx < scores.size():
				var v := int(scores[idx])
				cell = 0 if v >= 10 else (1 if v > 0 else 2)
				a = 1.0
			if medals != null: draw_texture_rect_region(medals, Rect2(at - Vector2(5.5, 5.5), Vector2(11, 11)), Rect2(cell * 42, 0, 42, 42), Color(1, 1, 1, a))


## 软环：台上立着靶桩，扔出去的环落在桩上（10）、桩边（5）或台面外侧（0）；下面是计量条和摆动的指针。
func _draw_rings() -> void:
	_foot("post", STAGE + Vector2(0, 4), 62.0)
	var mine: Array = scores.slice(0, 3)
	var flying := phase == "pause" and t < 0.55
	for i in mine.size():
		if flying and i == mine.size() - 1: continue
		_foot("ring_%d" % (i % 3 + 1), _ring_spot(i, mine), 48.0)
	if flying:
		var n := mine.size() - 1
		var u := t / 0.55
		var p := Vector2(320, 330).lerp(_ring_spot(n, mine) - Vector2(0, 14), u) + Vector2(0, -70.0 * sin(PI * u))
		_spr("ring_%d" % (n % 3 + 1), p, lerpf(66.0, 48.0, u), (1.0 - u) * 2.4)
	for k in 3 - mine.size():  # 手边还没扔的环
		_foot("ring_%d" % ((mine.size() + k) % 3 + 1), Vector2(66 + k * 20, 304 - k * 7), 52.0)
	var gc := Vector2(320, 290)
	var gh := _spr("gauge", gc, GAUGE_W)
	_foot("pointer", Vector2(gc.x + pointer * GAUGE_RANGE, gc.y - gh * 0.22), 20.0)


func _ring_spot(i: int, mine: Array) -> Vector2:
	var pts := int(mine[i])
	if pts >= 10:
		var below := 0
		for k in i:
			if int(mine[k]) >= 10: below += 1
		return STAGE + Vector2(0, -4 - below * 5)
	var side := 1.0 if i % 2 == 0 else -1.0
	return STAGE + (Vector2(side * 38, 6) if pts > 0 else Vector2(side * 100, 12))


## 接球：小丑拿球晃着，喊“接！”时把球抛向镜头；接住了球停在眼前闪一下，没接住就掉下去。
func _draw_catch(f: Font) -> void:
	var thrown := phase == "catch" or (phase == "pause" and station == 1)
	var bob := sin(t * 6.0) * 2.0 if phase == "catch_wait" else 0.0
	_foot("clown_2" if thrown else "clown_1", STAGE + Vector2(0, 2 + bob), 76.0)
	var ball := "ball_%d" % (round_index % 3 + 1)
	var hand := STAGE + Vector2(34, -52)
	var front := Vector2(320, 262)
	if phase == "catch":
		var u := minf(t / 0.55, 1.0)
		var p := hand.lerp(front, u) + Vector2(0, -50.0 * sin(PI * u) + sin(t * 9.0) * 2.0 * u)
		_spr(ball, p, lerpf(14.0, 48.0, u), t * 5.0)
		_shout(f, Loc.t("ui.festival.catch_go"), STAGE + Vector2(0, -96), 28)
	elif phase == "pause" and station == 1:
		if not scores.is_empty() and int(scores.back()) >= 10:
			_spr(ball, front, 48.0)
			_sparkle(front, t)
		else:
			_spr(ball, front + Vector2(t * 40.0, t * t * 260.0), 48.0, t * 8.0)


## 接住球的闪光（2026-11-15 借翻找近景的抓虫闪光 catch_flash.png：4 帧、每帧 64 见方，原来程序画六个小十字）。
func _sparkle(at: Vector2, k: float) -> void:
	if catch_flash == null: return
	var cell := catch_flash.get_height()
	var w := 70.0 * (0.8 + 0.5 * k)
	draw_texture_rect_region(catch_flash, Rect2(at - Vector2(w, w) * 0.5, Vector2(w, w)), Rect2(mini(3, int(k * 4.0)) * cell, 0, cell, cell), Color(1, 1, 1, clampf(1.0 - k, 0.0, 1.0)))


## 纸花：三个铁皮杯摆在台上，先掀开给看纸花，盖上后两两换位（一个往后绕、一个往前让），点完揭开对的和点的那个。
func _draw_cups(f: Font) -> void:
	_foot("clown_2" if phase == "flower_swap" else "clown_1", STAGE + Vector2(178, 0), 62.0, true)
	var xs := [_cup_x(0), _cup_x(1), _cup_x(2)]
	var ys := [0.0, 0.0, 0.0]
	var lift := [0.0, 0.0, 0.0]
	var shown := -1
	match phase:
		"flower_show":
			var up := clampf(minf(t / 0.2, (1.2 - t) / 0.2), 0.0, 1.0)
			lift = [40.0 * up, 40.0 * up, 40.0 * up]
			shown = flower
		"flower_swap":
			if not swaps.is_empty():
				var s: Array = swaps[0]
				var u := smoothstep(0.0, 1.0, swap_t / 0.45)
				xs[s[0]] = lerpf(_cup_x(s[0]), _cup_x(s[1]), u)
				xs[s[1]] = lerpf(_cup_x(s[1]), _cup_x(s[0]), u)
				ys[s[0]] = -sin(PI * u) * 14.0
				ys[s[1]] = sin(PI * u) * 6.0
		"pause", "done":
			shown = cups.find(flower)
			var up := clampf(t / 0.2, 0.0, 1.0) if phase == "pause" else 1.0
			lift[shown] = 40.0 * up
			if picked >= 0: lift[picked] = 40.0 * up
	if shown >= 0: _foot("flower", Vector2(xs[shown], STAGE.y + 2), 34.0)
	var order := [0, 1, 2]
	order.sort_custom(func(a, b): return ys[a] < ys[b])  # 往后绕的先画
	for i in 3:  # 台面上的影子，杯子抬得越高越小
		draw_set_transform(Vector2(xs[i], STAGE.y + 1.0), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, 26.0 * (1.0 - lift[i] / 110.0), Color(0.25, 0.12, 0.05, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in order:
		_foot("cup", Vector2(xs[i], STAGE.y + ys[i] - lift[i]), 60.0)
		if phase == "flower_pick" and i == cup_sel:  # 手柄、键盘挑中的杯子：头上一个金色箭头
			var tip := Vector2(xs[i], STAGE.y + ys[i] - lift[i] - 46.0)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-8, -10), tip + Vector2(8, -10)]), Color("ffd27a"))
		if phase == "flower_pick":
			draw_string_outline(f, Vector2(xs[i] - 20, STAGE.y + 20), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 40, 13, 4, Color(0.2, 0.1, 0.06))
			draw_string(f, Vector2(xs[i] - 20, STAGE.y + 20), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 40, 13, PAPER)


## 花火（加亮层）：火尾从山后升起，到顶后五帧绽放、慢慢往下飘着淡掉；天空跟着亮一下，河面上有淡淡的倒影。
func _draw_fx() -> void:
	if mode != "fireworks": return
	for b in bursts:
		var k: float = b.t
		var rise: float = b.rise
		if k < rise:
			var u := k / rise
			var y := lerpf(196.0, float(b.y), 1.0 - (1.0 - u) * (1.0 - u))
			var tr := _t("fw_trail_%d" % (int(k * 14.0) % 3 + 1))
			if tr != null:
				fx.draw_texture_rect(tr, Rect2(float(b.x) - 4.5, y, 9.0, 9.0 * tr.get_height() / tr.get_width()), false)
			continue
		var e := k - rise
		var name := "fw_%s_%d" % [b.kind, mini(4, int(e / 0.3)) + 1]
		var a := clampf(1.0 - (e - 1.5) / 0.7, 0.0, 1.0)
		var w: float = float(b.w) * (0.8 + 0.2 * minf(e / 0.4, 1.0))
		var at := Vector2(float(b.x), float(b.y) + e * 7.0)
		_spr(name, at, w, 0.0, Color(1, 1, 1, a), 1.0, fx)
		if e < 0.8:
			var g: Color = FW_GLOW[b.kind]
			for r in [1.4, 1.0, 0.6]:
				fx.draw_circle(at, w * float(r), Color(g.r, g.g, g.b, 0.05 * (1.0 - e / 0.8)))
		if at.x > 250.0:  # 左边是看花火的孩子，不画倒影
			_spr(name, Vector2(at.x, 296.0 + (at.y - 90.0) * 0.12), w * 0.75, 0.0, Color(1, 1, 1, a * 0.22), -0.28, fx)
