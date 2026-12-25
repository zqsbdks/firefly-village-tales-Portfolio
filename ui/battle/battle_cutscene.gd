extends Node2D
## 斗虫的开场对决画面和胜利画面（用户 2026-11-11：“开场动画要做成两只虫子分别在屏幕两边做出一个动作，然后中间用一个闪电
## 或者什么线把它分开，两边颜色不一样，对决的感觉。结束胜利的时候也要单独做一个画面，这个虫放在正中间，然后做个什么动作，
## 然后放个烟花或者彩花什么的。”）。全屏盖在擂台上面，屏幕坐标；只管表现，时间由斗虫画面按真实时间推进（advance），
## 按键跳过由画面转过来调 skip()。放完发 done(种类)。不加整屏闪白。
##   duel 对决（DUEL_LEN 秒）：左暖（朱红、橙）右冷（靛蓝、青）两半从两边合上，带往中间收的速度线；
##        0.3 秒一道锯齿闪电沿斜线劈下、雷响；两只虫各占一半、放大、面朝对方做本体形的威吓；名牌（名字、系、等级）滑进来；
##        0.9 秒正中盖“对决”章；最后两半往两边拉开，露出擂台。
##   victory 胜利（VICTORY_LEN 秒）：底色是赢家的系色加慢慢转的放射光，赢的虫放大在正中，先原地转一圈再做胜利动作，
##        四周放烟花、撒彩纸，盖“胜”章，下面一行名字；最后淡出。
## 出图的特效（烟花、闪电、印章）到了以后换掉这里的程序画法（见 art_work/battle_art_20261110/README.md 的战斗特效一节）。

signal done(kind: String)

const Fx = preload("res://ui/battle/battle_fx.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const InsectRig = preload("res://ui/components/insect_rig.gd")
const Motion = preload("res://ui/components/insect_motion.gd")
const Fit = preload("res://ui/components/insect_fit.gd") ## 按整只外框定大小
const Badges = preload("res://ui/components/insect_badges.gd") ## 体型图标和标记图标
const Icons = preload("res://ui/battle/battle_icons.gd") ## 不带字的图形（系别、等级、印章图形）
const BattleText = preload("res://ui/battle/battle_text.gd") ## 必须写的字走文本表
const DUEL_LEN := 2.6
const VICTORY_LEN := 3.0
const PAPER := Color("f3ead1")
const INK := Color("3c2a1c")
const CONFETTI_COLORS := [Color("e85a44"), Color("ffd34a"), Color("5aa8e8"), Color("8fd45a"), Color("f29ac0"), Color("fff6dc")]
## 胜利画面的烟花：[几秒炸开, 画面上的位置（比例）, 金色还是彩色]
const FIREWORKS := [[0.35, Vector2(0.2, 0.26), true], [0.7, Vector2(0.8, 0.22), false], [1.1, Vector2(0.27, 0.72), false],
	[1.5, Vector2(0.76, 0.7), true], [1.9, Vector2(0.5, 0.15), false], [2.3, Vector2(0.14, 0.45), true]]

var kind := ""
var t := 0.0
var view := Vector2(1280, 720)
var sound_enabled := true
var _font: Font
var _rigs: Array = []
var _info: Array = [] ## 每只 {name, element, level, rig}
var _reach: Array = [] ## 每只静止和威吓两种姿势里，整只外框离中心最远多少（骨架自己的单位）
var _bg: Node2D
var _fg: Node2D
var _cued := {}


func _ready() -> void:
	_font = UiSkin.packed_font()
	_bg = Node2D.new(); add_child(_bg); _bg.draw.connect(_draw_bg)
	_fg = Node2D.new(); add_child(_fg); _fg.draw.connect(_draw_fg)
	_fg.z_index = 20 # 闪电、名牌、印章、烟花在虫上面
	visible = false


func active() -> bool: return kind != ""


## info：两只 [{name, element, level, rig}]，0 是我方（左、暖色），1 是对手（右、冷色）。
func start_duel(info: Array, size: Vector2) -> void:
	_begin("duel", info, size)


## info：赢的那只 {name, element, level, rig}。
func start_victory(info: Dictionary, size: Vector2) -> void:
	_begin("victory", [info], size)


func skip() -> void:
	if kind != "": _finish()


## 不发 done 直接收掉（跳过整场、换下一对时用）。
func skip_silent() -> void:
	_clear()


func advance(dt: float) -> void:
	if kind == "": return
	var before := t
	t += dt
	_cues(before)
	_pose()
	_bg.queue_redraw(); _fg.queue_redraw()
	if t >= (DUEL_LEN if kind == "duel" else VICTORY_LEN): _finish()


func _begin(k: String, info: Array, size: Vector2) -> void:
	_clear()
	kind = k; t = 0.0; view = size; _info = info
	for d in info:
		var rig = InsectRig.new()
		add_child(rig)
		rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# 虫整只抬高：骨架里腿、后翅、腹部的层级是负的，不抬高就落到底色下面被盖住（用户 2026-11-11：“这个虫子都没有脚”，和对打画面 11-10 那次一样）。
		rig.z_index = 10
		var look := {"rig": str(d.get("rig", ""))}
		var mk := Motion.kind_for(str(d.get("name", "")).replace("（异色）", ""))
		if mk != "": look["motion"] = mk
		rig.setup(look)
		_rigs.append(rig)
		Fit.measure(rig)
		rig.pose("threat", 1.0) # 威吓、胜利动作举足张颚，比静止时伸得远：不越线、不出画按这个姿势量
		_reach.append(maxf(Fit.reach(rig), _measure(rig)))
	move_child(_fg, -1)
	visible = true
	_pose()
	_bg.queue_redraw(); _fg.queue_redraw()


func _finish() -> void:
	var k := kind
	_clear()
	done.emit(k)


func _clear() -> void:
	kind = ""
	for r in _rigs: r.queue_free()
	_rigs.clear(); _cued.clear(); _reach.clear()
	visible = false


## 到点放声音：对决的雷声、盖章；胜利的亮相、彩纸、每朵烟花。
func _cues(before: float) -> void:
	var cues: Array = [[0.3, "thunder"], [0.9, "battle_final"]] if kind == "duel" else [[0.0, "battle_pose"], [0.3, "battle_confetti"], [0.8, "battle_final"]]
	if kind == "victory":
		for f in FIREWORKS: cues.append([float(f[0]) - 0.05, "firework_boom"])
	for c in cues:
		if before <= float(c[0]) and t > float(c[0]) or (before == 0.0 and float(c[0]) == 0.0): _sound(str(c[1]))


func _sound(id: String) -> void:
	if not sound_enabled or not is_inside_tree(): return
	var audio = get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("sfx"): audio.sfx(id, 0.0)


# ---------- 虫 ----------

func _pose() -> void:
	if kind == "duel":
		var body := view.y * 0.42
		var come := Motion.smooth((t - 0.1) / 0.35)
		var away := Motion.smooth((t - (DUEL_LEN - 0.3)) / 0.3)
		for i in _rigs.size():
			var rig = _rigs[i]
			var side := -1.0 if i == 0 else 1.0
			# 各占一半、面朝对方（左边的头朝右，右边的头朝左），从外侧滑进来，最后跟着两半往外拉开。
			rig.position = Vector2(view.x * (0.5 + side * 0.25), view.y * (0.56 if i == 0 else 0.46)) + Vector2(side * view.x * (0.45 * (1.0 - come) + 0.6 * away), 0)
			rig.rotation = PI * 0.5 * -side
			rig.scale = Vector2.ONE * _fit(i, body, minf(view.x * 0.22, view.y * 0.43))
			rig.pose("threat", maxf(0.0, t - 0.3))
	elif kind == "victory" and not _rigs.is_empty():
		var rig = _rigs[0]
		var body := view.y * 0.48
		rig.position = view * Vector2(0.5, 0.5)
		rig.scale = Vector2.ONE * _fit(0, body, view.y * 0.47) * (0.8 + 0.2 * Motion.smooth(t / 0.3))
		# 先原地转一圈（0.2～1.0 秒），再做胜利动作（按体形昂角、张颚、举镰、振翅）。
		var spin := Motion.smooth((t - 0.2) / 0.8)
		rig.rotation = TAU * spin
		if t < 1.0:
			rig.set_meta("turn", 1.0)
			rig.pose("crawl", t * 3.0)
		else:
			rig.set_meta("turn", 0.0)
			rig.pose("pose", t - 1.0)
		rig.modulate.a = 1.0 - Motion.smooth((t - (VICTORY_LEN - 0.3)) / 0.3)


## 放多大（2026-11-11 用户：盲蛛在开场、胜利画面几乎占满屏幕）：和打斗时同一条规则，按整只外框对齐（insect_fit.gd）——
## 普通虫的身长放到 body 像素，长腿长触角的缩小、让整只外框和普通虫差不多大；两只里体型小的那只按比例小一些
## （info 里的 scale 是斗盆里的大小，体型压制看得出来；最小不低于大的那只的一半，免得看不清）；
## 整只转起来也不超过 room 像素（开场不越过中线，胜利画面不出画）。
func _fit(i: int, body: float, room: float) -> float:
	var top := 0.0
	for d in _info: top = maxf(top, float(d.get("scale", 1.0)))
	var rel := clampf(float(_info[i].get("scale", 1.0)) / maxf(top, 0.01), 0.5, 1.0) if i < _info.size() else 1.0
	var k := Fit.scale_for(_rigs[i], body * rel)
	if i < _reach.size() and float(_reach[i]) > 0.0: k = minf(k, room / float(_reach[i]))
	return k


## 骨架现在这个姿势下，各部件图四个角离骨架中心最远多少（骨架自己的单位，不算缩放；测试用它查不越线、不出画）。
func _measure(rig) -> float:
	var b := Fit.box(rig)
	var far := 0.0
	for c in [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]: far = maxf(far, c.length())
	return far


# ---------- 底：两色对半、放射光 ----------

func _split_x(y: float) -> float:
	return lerpf(view.x * 0.56, view.x * 0.44, y / view.y)


func _draw_bg() -> void:
	if kind == "duel": _duel_bg()
	elif kind == "victory": _victory_bg()


func _duel_bg() -> void:
	var come := Motion.smooth(t / 0.25)
	var away := Motion.smooth((t - (DUEL_LEN - 0.3)) / 0.3)
	var dl := Vector2(-view.x * (1.0 - come) - view.x * 0.6 * away, 0)
	var dr := Vector2(view.x * (1.0 - come) + view.x * 0.6 * away, 0)
	# 深色底：一开始就盖住擂台，两半合上前不露出后面；最后跟着两半拉开淡掉。
	_bg.draw_rect(Rect2(Vector2.ZERO, view), Color(0.09, 0.07, 0.06, 1.0 - away))
	# 2026-11-15 换成美术画的满幅底纹 cutscene/duel_warm.png（左半暖橙红纸面、集中线、云纹）、duel_cold.png（右半冷青蓝），
	# 两张各跟着自己那一半滑进来、拉开；程序画的两块渐变色已删。速度线（动的那一层）照旧画在上面。
	var warm := _cut_pic("duel_warm")
	var cold := _cut_pic("duel_cold")
	# 两张都是满幅图：沿闪电那条分界各取自己那一半（按屏幕位置取图里同一处），跟着那一半滑动
	var top := _split_x(0.0); var bot := _split_x(view.y); var h := view.y
	if warm != null: _half(warm, PackedVector2Array([Vector2(0, 0), Vector2(top, 0), Vector2(bot, h), Vector2(0, h)]), dl)
	if cold != null: _half(cold, PackedVector2Array([Vector2(top, 0), Vector2(view.x, 0), Vector2(view.x, h), Vector2(bot, h)]), dr)
	# 速度线：从外侧往闪电那边收，一层淡色细线，像漫画的集中线。
	for k in 18:
		var y := view.y * (k + 0.5) / 18.0 + 9.0 * sin(k * 2.3)
		var ph := fposmod(t * 1.4 + k * 0.37, 1.0)
		var len := view.x * (0.12 + 0.06 * (k % 3))
		var sx := _split_x(y)
		var xl := lerpf(-len, sx - len - 30.0, ph)
		_bg.draw_line(Vector2(xl, y) + dl, Vector2(minf(xl + len, sx - 30.0), y) + dl, Color(1.0, 0.85, 0.6, 0.18), 3.0 + (k % 2) * 2.0, true)
		var xr := lerpf(view.x + len, sx + len + 30.0, ph)
		_bg.draw_line(Vector2(xr, y) + dr, Vector2(maxf(xr - len, sx + 30.0), y) + dr, Color(0.7, 0.9, 1.0, 0.18), 3.0 + (k % 2) * 2.0, true)


## 满幅底纹图按屏幕上的一块多边形贴（图按画面大小拉满，取多边形那一块），整体挪 off。
func _half(tex: Texture2D, pts: PackedVector2Array, off: Vector2) -> void:
	var uvs := PackedVector2Array()
	var moved := PackedVector2Array()
	for p in pts:
		uvs.append(Vector2(p.x / view.x, p.y / view.y))
		moved.append(p + off)
	_bg.draw_polygon(moved, PackedColorArray([Color.WHITE]), uvs, tex)


static var _cut_tex := {}
static func _cut_pic(name: String) -> Texture2D:
	if not _cut_tex.has(name):
		var path := "res://assets/minigames/battle/cutscene/%s.png" % name
		_cut_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _cut_tex[name]


func _victory_bg() -> void:
	var a := Motion.smooth(t / 0.25) * (1.0 - Motion.smooth((t - (VICTORY_LEN - 0.3)) / 0.3))
	var c: Color = _element_color(0)
	var base := c.darkened(0.55)
	_bg.draw_rect(Rect2(Vector2.ZERO, view), Color(base, a))
	# 2026-11-15 换成美术画的 cutscene/victory_rays.png（灰白放射光束加纸纹，按胜方系色着色，慢慢转一点），程序画的 16 道光束和纸纹已删
	var rays := _cut_pic("victory_rays")
	if rays == null: return
	var grow := view.length() / view.x
	_bg.draw_set_transform(view * 0.5, t * 0.12, Vector2(grow, grow))
	_bg.draw_texture_rect(rays, Rect2(-view * 0.5, view), false, Color(c.lightened(0.35), 0.9 * a))
	_bg.draw_set_transform_matrix(Transform2D.IDENTITY)


# ---------- 上层：闪电、名牌、印章、烟花、彩纸 ----------

func _draw_fg() -> void:
	if kind == "duel": _duel_fg()
	elif kind == "victory": _victory_fg()


func _duel_fg() -> void:
	var away := Motion.smooth((t - (DUEL_LEN - 0.3)) / 0.3)
	var fade := 1.0 - away
	# 锯齿闪电：沿两半的分界从上劈到下（0.3～0.42 秒劈完），之后慢慢变细；不画整屏闪白。
	var reveal := clampf((t - 0.3) / 0.12, 0.0, 1.0)
	var bolt := Fx.sprite_tex("bolt")
	var bm := Fx.sprite_meta("bolt")
	if bolt != null and not bm.is_empty() and t >= 0.3 and fade > 0.01:
		# 出图的闪电（6 帧：劈下一段、劈到一半、劈到底带分叉、最粗、变细、一道细线）；图里顶端偏左，左右翻过来对上分界的斜向。
		var f := 0 if t < 0.36 else (1 if t < 0.42 else (2 if t < 0.5 else (3 if t < 0.62 else (4 if t < 2.0 else 5))))
		var bw := float(bm.size[0]); var bh := float(bm.size[1])
		var bk := view.y * 1.08 / bh
		_fg.draw_set_transform(view * 0.5, 0.0, Vector2(-bk, bk))
		_fg.draw_texture_rect_region(bolt, Rect2(-bw * 0.5, -bh * 0.5, bw, bh), Rect2(f * bw, 0, bw, bh), Color(1, 1, 1, fade))
		_fg.draw_set_transform_matrix(Transform2D.IDENTITY)
	elif reveal > 0.0 and fade > 0.01:
		var pts := PackedVector2Array()
		var n := 14
		for k in n + 1:
			var y := lerpf(-10.0, view.y + 10.0, float(k) / n)
			var jag := 0.0 if k == 0 or k == n else (1.0 if k % 2 == 0 else -1.0) * (16.0 + 14.0 * fposmod(k * 0.618, 1.0))
			pts.append(Vector2(_split_x(y) + jag, y))
		var shown := int(ceil(reveal * n)) + 1
		var cut := pts.slice(0, mini(shown, pts.size()))
		var thick := (1.3 if t > 0.42 and t < 0.5 else 1.0) * lerpf(1.0, 0.6, clampf((t - 0.6) / 1.0, 0.0, 1.0))
		_fg.draw_polyline(cut, Color(0.88, 0.69, 0.29, fade), 20.0 * thick, true)
		_fg.draw_polyline(cut, Color(1.0, 0.96, 0.76, fade), 11.0 * thick, true)
		_fg.draw_polyline(cut, Color(1, 1, 1, fade), 4.5 * thick, true)
		# 几根细分叉
		for k in [3, 6, 9, 11]:
			if k < cut.size():
				var p: Vector2 = pts[k]
				var sg := 1.0 if k % 2 == 0 else -1.0
				var q := p + Vector2(sg * 46.0, 34.0)
				_fg.draw_polyline(PackedVector2Array([p, p + Vector2(sg * 22.0, 12.0), q]), Color(1.0, 0.96, 0.76, fade * 0.9), 4.0 * thick, true)
	# 名牌：左下是我方，右上是对手，从两边滑进来（0.45～0.75 秒）。
	var slide := Motion.smooth((t - 0.45) / 0.3)
	for i in _info.size():
		var w := minf(view.x * 0.32, 400.0)
		var r := Rect2(Vector2(36, view.y - 184) if i == 0 else Vector2(view.x - w - 36, 36), Vector2(w, 148))
		r.position.x += (-1.0 if i == 0 else 1.0) * ((1.0 - slide) * (w + 60.0) + away * view.x * 0.6)
		_plate(r, i, -0.02 if i == 0 else 0.02)
	# 上方正中盖“对决”章（0.9 秒落下），不压住中间对着的两只虫。
	if t >= 0.9:
		var drop := clampf((t - 0.9) / 0.12, 0.0, 1.0)
		Fx.draw_seal(_fg, _font, view * Vector2(0.5, 0.19), "duel", view.y * 0.2 * lerpf(1.8, 1.0, drop * drop), -0.06 - 0.06 * (1.0 - drop), fade * minf(1.0, 0.3 + drop))


func _plate(r: Rect2, i: int, rot: float) -> void:
	var d: Dictionary = _info[i]
	var c: Color = _element_color(i)
	_fg.draw_set_transform(r.get_center(), rot, Vector2.ONE)
	var rr := Rect2(-r.size * 0.5, r.size)
	# 底板用通用界面组件的小卡片（自带胶带）；缺图才画原来的纸和和纸胶带。
	if not Icons.name_card(_fg, rr, Transform2D(rot, r.get_center())):
		_fg.draw_rect(Rect2(rr.position + Vector2(5, 6), rr.size), Color(0, 0, 0, 0.25))
		_fg.draw_rect(rr, PAPER)
		_fg.draw_rect(rr, INK, false, 2.0)
		_fg.draw_rect(Rect2(Vector2(-34, rr.position.y - 10), Vector2(68, 20)), Color(c.lightened(0.3), 0.75))
	var x := rr.position.x + 18
	# 玩家取了名字的写名字，后面小字带上虫种名（2026-11-16）。
	var nick := str(d.get("nick", ""))
	var species_text := BattleText.insect(str(d.get("name", "")))
	_text(nick if nick != "" else species_text, Vector2(x, rr.position.y + 46), 30, INK)
	if nick != "": _text(species_text, Vector2(x + _font.get_string_size(nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 8.0, rr.position.y + 46), 15, INK.lightened(0.3))
	# 系别：圆底上画图形（甲壳、刀刃、翅膀、毒滴），不写字。
	var el := str(d.get("element", "neutral"))
	var badge := Vector2(rr.end.x - 40, rr.position.y + 36)
	Icons.element_badge(_fg, badge, 22.0, el, c.darkened(0.25))
	# 第二行：等级（只有数字）、体型（虫的剪影加五格刻度）、标记图标（远古、融合、异色、蛊王、精养、传说）。
	var cx := x
	cx += Icons.level(_fg, _font, Vector2(cx, rr.position.y + 62), int(d.get("level", 0)), 24.0) + (8.0 if int(d.get("level", 0)) > 0 else 0.0)
	cx += Badges.draw_size(_fg, _font, Vector2(cx, rr.position.y + 62), d.get("size", 0), 24.0) + 8.0
	Badges.draw(_fg, _font, Vector2(cx, rr.position.y + 62), d.get("badges", []), 24.0)
	# 本性和打法（2026-11-11 从打斗名牌下面那行小字挪到这里，用大字写；字走文本表）：对方的打法暗中选，开打前写“？”。
	var how := ""
	if str(d.get("style", "")) != "": how = BattleText.ui("style") + " " + str(d.style)
	if str(d.get("tactic", "")) != "": how += ("   " if how != "" else "") + BattleText.ui("tactic") + " " + str(d.tactic)
	if how != "":
		_fg.draw_line(Vector2(x, rr.position.y + 98), Vector2(rr.end.x - 18, rr.position.y + 98), Color(INK, 0.25), 1.5)
		_text(how, Vector2(x, rr.position.y + 130), 26, INK)
	_fg.draw_set_transform_matrix(Transform2D.IDENTITY)


func _victory_fg() -> void:
	var fade := 1.0 - Motion.smooth((t - (VICTORY_LEN - 0.3)) / 0.3)
	# 烟花：十几道光线射出，末端一圈星点，再往外散、往下垂。
	for f in FIREWORKS:
		var age := t - float(f[0])
		if age < 0.0 or age > 1.1: continue
		var at: Vector2 = view * f[1]
		var fw_tex := Fx.sprite_tex("firework_gold" if bool(f[2]) else "firework_color")
		var fwm := Fx.sprite_meta("firework_gold" if bool(f[2]) else "firework_color")
		if fw_tex != null and not fwm.is_empty():
			# 出图的烟花（6 帧：亮点、射线、绽开最大、散开下垂、变小、稀疏星点），1.1 秒放完。
			var fwf := clampi(int(age / 1.1 * 6.0), 0, 5)
			var ww := float(fwm.size[0]); var hh := float(fwm.size[1])
			var kk := view.y * 0.36 / float(fwm.get("cell", 128))
			_fg.draw_set_transform(at, 0.0, Vector2(kk, kk))
			_fg.draw_texture_rect_region(fw_tex, Rect2(-ww * 0.5, -hh * 0.5, ww, hh), Rect2(fwf * ww, 0, ww, hh), Color(1, 1, 1, fade))
			_fg.draw_set_transform_matrix(Transform2D.IDENTITY)
			continue
		var grow := Fx._out(age / 0.5)
		var alpha := fade * (1.0 - clampf((age - 0.55) / 0.55, 0.0, 1.0))
		var rad := view.y * 0.16
		for k in 14:
			var dir := Vector2.from_angle(TAU * k / 14.0 + float(f[0]))
			var col: Color = Color("ffd34a") if bool(f[2]) else CONFETTI_COLORS[k % 4]
			var tip := at + dir * rad * grow + Vector2(0, 30.0 * age * age)
			if age < 0.45: _fg.draw_line(at + dir * rad * grow * 0.35, tip, Color(col, alpha), 3.0, true)
			_fg.draw_circle(tip, 5.0 * (1.0 - 0.5 * clampf(age, 0.0, 1.0)), Color(col.lightened(0.3), alpha))
	# 彩纸：从上面飘下来，边转边左右晃。
	if t > 0.3:
		var rng := RandomNumberGenerator.new(); rng.seed = 20261111
		for k in 70:
			var x0 := rng.randf() * view.x
			var y0 := -30.0 - rng.randf() * view.y * 0.6
			var vy := 140.0 + rng.randf() * 160.0
			var spin := rng.randf_range(-6.0, 6.0)
			var col: Color = CONFETTI_COLORS[k % CONFETTI_COLORS.size()]
			var tt := t - 0.3
			var p := Vector2(x0 + 26.0 * sin(tt * 2.6 + k), y0 + vy * tt + 40.0 * tt * tt)
			if p.y > view.y + 20.0: continue
			var cf := Fx.sprite_tex("confetti")
			var cm := Fx.sprite_meta("confetti")
			if cf != null and not cm.is_empty():
				# 出图的彩纸：六种单片轮着用，翻转时压扁。
				var cw := float(cm.size[0]); var ch := float(cm.size[1])
				var ck := 26.0 / float(cm.get("cell", 128))
				_fg.draw_set_transform(p, spin * tt + k, Vector2(ck, ck * absf(cos(tt * 4.0 + k))))
				_fg.draw_texture_rect_region(cf, Rect2(-cw * 0.5, -ch * 0.5, cw, ch), Rect2((k % 6) * cw, 0, cw, ch), Color(1, 1, 1, fade))
			else:
				_fg.draw_set_transform(p, spin * tt + k, Vector2(1.0, absf(cos(tt * 4.0 + k))))
				_fg.draw_rect(Rect2(-7, -4, 14, 8), Color(col, fade))
			_fg.draw_set_transform_matrix(Transform2D.IDENTITY)
	# “胜”章（0.8 秒落下，放在虫的右上方，不压住虫）和下面一行名字。
	if t >= 0.8:
		var drop := clampf((t - 0.8) / 0.12, 0.0, 1.0)
		Fx.draw_seal(_fg, _font, view * Vector2(0.5, 0.5) + Vector2(view.y * 0.36, -view.y * 0.24), "win", view.y * 0.2 * lerpf(1.8, 1.0, drop * drop), 0.08, fade * minf(1.0, 0.3 + drop))
	var slide := Motion.smooth((t - 0.5) / 0.3)
	if slide > 0.0 and not _info.is_empty():
		var d: Dictionary = _info[0]
		var name := BattleText.insect(str(d.get("name", "")))
		if str(d.get("nick", "")) != "": name = "%s（%s）" % [str(d.nick), name] # 玩家取了名字的：名字在前，虫种名带在后面
		var fs := 30
		var lv := int(d.get("level", 0))
		var name_w := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# 名字条：前面一顶小王冠（不写“胜者”），名字，等级数字，体型和标记图标。
		var extra := (56.0 if lv > 0 else 0.0) + (72.0 if int(d.get("size", 0)) > 0 else 0.0) + Badges.width(d.get("badges", []), 28.0)
		var w := 60.0 + 44.0 + name_w + (extra + 12.0 if extra > 0.0 else 0.0)
		var r := Rect2(Vector2(view.x * 0.5 - w * 0.5, view.y - 96 + 40.0 * (1.0 - slide)), Vector2(w, 56))
		var a2 := fade * slide
		# 名字条用通用界面组件的标签条（两头燕尾）；缺图才画原来的纸条。
		if not Icons.plate(_fg, "ur_label", r.grow_individual(26, 2, 26, 2), Transform2D(), Color(1, 1, 1, a2)):
			_fg.draw_rect(r, Color(PAPER, a2))
			_fg.draw_rect(r, Color(INK, a2), false, 2.0)
		var cc := r.position + Vector2(44, 30)
		Icons.crown(_fg, cc, 20.0, a2)
		_text(name, Vector2(r.position.x + 74, r.position.y + 39), fs, Color(INK, a2))
		var cx := r.position.x + 74 + name_w + 12.0
		cx += Icons.level(_fg, _font, Vector2(cx, r.position.y + 14), lv, 28.0, a2) + (8.0 if lv > 0 else 0.0)
		cx += Badges.draw_size(_fg, _font, Vector2(cx, r.position.y + 14), d.get("size", 0), 28.0, a2) + 8.0
		Badges.draw(_fg, _font, Vector2(cx, r.position.y + 14), d.get("badges", []), 28.0, a2)


func _element_color(i: int) -> Color:
	if i >= _info.size(): return Fx.element_color("neutral")
	var c: Color = Fx.element_color(str(_info[i].get("element", "neutral")))
	# 刃系、无系的系色太淡，当底色时压深一点才看得出是那个色。
	return c.darkened(0.25) if str(_info[i].get("element", "")) in ["刃", "neutral"] else c


func _text(s: String, at: Vector2, size: int, col: Color) -> void:
	if _font == null or s.is_empty(): return
	_fg.draw_string(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
