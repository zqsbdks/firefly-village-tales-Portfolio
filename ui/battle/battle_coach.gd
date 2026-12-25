extends Node2D
## 第一次斗虫的短教程（2026-11-16 玩家体验走查：第一次斗虫全程没一句说明。主管定：只出一次，讲清引草、换打法、收虫、认输，
## 一两句一条，可以跳过；不照星露谷的样子做，用本作的手账便签）。
## 第一次开打那一刻（打斗用的按钮都出来了）由斗虫画面开始：画面压暗、对局停住（斗虫画面的 sim_scale 给 0），
## 按顺序在每个按钮旁边贴一张黄便利贴（界面皮肤 ur_note，顶上一截胶带），一支笔尖指着这个按钮，按钮外一圈淡金光。
## 点一下或按确认键看下一条；便签右上角“跳过”、或按取消键（Esc、手柄 B）全部跳过。放完发 done(skipped)。
## 这一对里没出现的按钮（比如没练过别的打法就没有“换打法”）不讲。
## 设置里“减少动态效果”打开时便签不滑、笔尖不晃、金光不闪。只管画和接输入；出不出、记没记过由接入方管。

signal done(skipped: bool)

const Plate = preload("res://ui/battle/battle_plate.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const BattleText = preload("res://ui/battle/battle_text.gd")

const ORDER := ["grass", "switch", "recall", "concede"] ## 讲的顺序（按钮的键名，和斗虫画面的 _buttons 一样）
const NOTE_MARGINS := [46, 88, 68, 68] ## ur_note 的九宫格边距（胶带、卷角不拉伸）
const NOTE_TEXELS := 1.7 ## 便签纸一个画布像素对几个贴图像素（斗虫画面按 1280×720 画、整体缩一半显示，和界面上的便签一样大）
const NOTE_W := 360.0
const PAD := [22.0, 40.0, 28.0, 26.0] ## 字到纸边：左、上（胶带下面）、右、下（右下角是卷角）
const INK := Color("3b3326")
const SOFT := Color("8a7a5c")
const GOLD := Color("f2c255")
const DIM := Color(0.09, 0.06, 0.04, 0.5)
const SLIDE := 0.22 ## 一张便签贴出来用多久

var view := Vector2(1280, 720)
var font: Font
var rect_of: Callable ## 按钮键名 → 按钮在斗虫画面里的矩形（按钮会重新排，每帧现取）
var keys: Array = []
var at := -1
var _t := 0.0


func start(which: Array, size: Vector2, with_font: Font, where: Callable) -> void:
	keys = which.duplicate(); view = size; font = with_font; rect_of = where
	at = 0 if not keys.is_empty() else -1
	_t = 0.0
	visible = active()
	queue_redraw()


func active() -> bool:
	return at >= 0 and at < keys.size()


## 现在讲的是哪个按钮（没在讲就是空）。
func current() -> String:
	return str(keys[at]) if active() else ""


func next() -> void:
	if not active(): return
	at += 1; _t = 0.0
	if at >= keys.size(): _finish(false)
	else: queue_redraw()


func skip() -> void:
	if active(): _finish(true)


func advance(real: float) -> void:
	if not active(): return
	_t += real
	queue_redraw()


## 这一点（斗虫画面里的坐标）在不在“跳过”上。
func hits_skip(p: Vector2) -> bool:
	return active() and skip_rect().grow(4.0).has_point(p)


## 便签右上角“跳过”那颗小按钮的矩形（便签贴定以后的位置）。
func skip_rect() -> Rect2:
	var r := note_rect()
	if r.size == Vector2.ZERO: return Rect2()
	var sw := font.get_string_size(BattleText.ui("coach_skip"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 22.0
	return Rect2(Vector2(r.end.x - PAD[2] - sw, r.position.y + PAD[1] - 4.0), Vector2(sw, 26.0))


func _finish(skipped: bool) -> void:
	at = -1
	visible = false
	queue_redraw()
	done.emit(skipped)


## 这一条便签的字：[标题（第几条）, 正文, 底下一行操作说明]。
func texts() -> Array:
	if not active(): return []
	var last := at == keys.size() - 1
	return [BattleText.ui("coach_title", {"n": at + 1, "all": keys.size()}), BattleText.ui("coach_" + current()), BattleText.ui("coach_last" if last else "coach_next")]


## 便签在画面上的矩形（测试也用）：按钮在右边就贴在按钮左边，否则贴在按钮上面；不出画面。
func note_rect() -> Rect2:
	if not active() or font == null: return Rect2()
	var b: Rect2 = rect_of.call(current())
	var words := texts()
	var body_w := NOTE_W - PAD[0] - PAD[2]
	var body_h := font.get_multiline_string_size(str(words[1]), HORIZONTAL_ALIGNMENT_LEFT, body_w, 19).y
	var h := PAD[1] + 22.0 + 8.0 + body_h + 10.0 + 18.0 + PAD[3]
	var r := Rect2(Vector2.ZERO, Vector2(NOTE_W, h))
	if b.get_center().x > view.x * 0.62:
		r.position = Vector2(b.position.x - 78.0 - NOTE_W, b.get_center().y - h * 0.5)
	else:
		r.position = Vector2(b.get_center().x - NOTE_W * 0.5, b.position.y - 66.0 - h)
	r.position.x = clampf(r.position.x, 16.0, view.x - NOTE_W - 16.0)
	r.position.y = clampf(r.position.y, 16.0, view.y - h - 16.0)
	return r


func _draw() -> void:
	if not active() or font == null or not rect_of.is_valid(): return
	var calm: bool = UiMotion.reduced
	var b: Rect2 = (rect_of.call(current()) as Rect2).grow(8.0)
	# 压暗：按钮那一块留亮。
	for piece in [Rect2(0, 0, view.x, b.position.y), Rect2(0, b.end.y, view.x, view.y - b.end.y),
			Rect2(0, b.position.y, b.position.x, b.size.y), Rect2(b.end.x, b.position.y, view.x - b.end.x, b.size.y)]:
		if piece.size.x > 0.0 and piece.size.y > 0.0: draw_rect(piece, DIM)
	# 按钮外一圈淡金光（一亮一暗）。
	var ring := StyleBoxFlat.new()
	ring.draw_center = false; ring.anti_aliasing = true
	ring.set_corner_radius_all(10); ring.set_border_width_all(3)
	ring.border_color = Color(GOLD, 0.85 if calm else 0.55 + 0.4 * sin(_t * 5.0))
	draw_style_box(ring, b)
	# 便签：从按钮那边滑出来一点、淡入。
	var r := note_rect()
	var u := 1.0 if calm else clampf(_t / SLIDE, 0.0, 1.0)
	var ease := 1.0 - (1.0 - u) * (1.0 - u)
	var toward := (b.get_center() - r.get_center()).normalized()
	r.position += toward * 18.0 * (1.0 - ease)
	var note := UiSkin.tex("ur_note")
	var a := Color(1, 1, 1, ease)
	if note != null: Plate.nine(self, note, r, NOTE_MARGINS, NOTE_TEXELS, Transform2D.IDENTITY, a)
	else: draw_rect(r, Color(Color("f6e7a8"), ease))
	var words := texts()
	var x0: float = r.position.x + PAD[0]
	var y := r.position.y + PAD[1]
	draw_string(font, Vector2(x0, y + 15.0), str(words[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(SOFT, ease))
	# 右上角“跳过”：一颗小按钮（界面皮肤的铜钉按钮）。
	var skip_box := skip_rect()
	skip_box.position += r.position - note_rect().position # 跟着便签一起滑
	var skin = UiSkin.hi("ur_button")
	if skin is StyleBox: draw_style_box(skin, skip_box)
	draw_string(font, Vector2(skip_box.position.x + 11.0, skip_box.position.y + 18.0), BattleText.ui("coach_skip"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, ease))
	y += 22.0 + 8.0
	var body_w := NOTE_W - PAD[0] - PAD[2]
	draw_multiline_string(font, Vector2(x0, y + 17.0), str(words[1]), HORIZONTAL_ALIGNMENT_LEFT, body_w, 19, -1, Color(INK, ease))
	var foot_y := r.end.y - PAD[3] - 4.0
	draw_string(font, Vector2(x0, foot_y), str(words[2]), HORIZONTAL_ALIGNMENT_LEFT, body_w, 13, Color(SOFT, ease))
	# 笔尖从便签那边指着按钮（和派虫时指着虫卡的是同一支）。
	var pen := UiSkin.tex("ur_cursor")
	if pen != null:
		var bb: Rect2 = rect_of.call(current())
		var side_note := r.end.x <= bb.position.x
		var dir := Vector2.RIGHT if side_note else Vector2.DOWN
		var tip := Vector2(bb.position.x - 6.0, bb.get_center().y) if side_note else Vector2(bb.get_center().x, bb.position.y - 6.0)
		var bob := 0.0 if calm else (0.5 + 0.5 * sin(_t * 6.0)) * 8.0
		tip -= dir * bob
		var ph := 54.0
		var pw := ph * float(pen.get_width()) / float(pen.get_height())
		# 笔尖图的尖在左上角、朝左上；转到朝 dir。
		draw_set_transform(tip, dir.angle() + PI * 0.75, Vector2.ONE)
		draw_texture_rect(pen, Rect2(Vector2.ZERO, Vector2(pw, ph)), false, a)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
