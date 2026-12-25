extends BaseButton
## 派虫画面的一张虫卡（2026-11-16 用户：开打前要有“选择哪只虫上场”的画面）。原来是一个写两行字的按钮。
## 卡面是美术画的 plate/card_bug.png（2026-11-16）：纸色底、四角小花叶，上面一个名字凹格、中间一个圆形头像凹印、
## 两条细凹槽、底下一排四个小圆凹印。内容对着这些凹印摆（位置量的是卡面图上的像素，写在 SLOT_* 里）：
##   名字凹格写名字（取了名字的，凹格下面一行小字写虫种）；头像凹印里放圆章（和打斗状态栏同一个圆章、类别小章、等级牌）；
##   第一条凹槽是体力（左头一颗心、右头写百分数），第二条是体型五格（左头是体型牌）；四个小圆凹印放系别和标记，空着的就空着。
##   带伤的在圆章右上角贴一张绷带贴纸（icons/st_injured）。
## 出现时从下面滑上来（一张一张错开）。
## 鼠标停上去往上浮一点、放大一点；选中的浮得更高，右上角盖一枚红勾章；键盘、手柄停在这张上时，上面有一支笔尖指着。
## 设置里“减少动态效果”打开时不浮不弹，直接到位。只管画和动，选哪只由斗虫画面记。

const Plate = preload("res://ui/battle/battle_plate.gd")
const Icons = preload("res://ui/battle/battle_icons.gd")
const Badges = preload("res://ui/components/insect_badges.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const Fx = preload("res://ui/battle/battle_fx.gd")
const BattleText = preload("res://ui/battle/battle_text.gd")

const CARD_SIZE := Vector2(170.0, 214.0)
const CARD_ART := Vector2(328.0, 416.0) ## 卡面图的大小
const CARD_MARGINS := [40, 40, 40, 40] ## 卡面九宫格：四角的花叶不拉伸（卡片和图的长宽比差不到 1%，几乎不拉）
const SLOT_NAME := Rect2(53.0, 34.0, 221.0, 30.0) ## 名字凹格
const SLOT_MEDAL := Vector3(164.0, 170.5, 76.0) ## 头像凹印：圆心 x、y，半径
const SLOT_HP := Rect2(35.0, 276.0, 257.0, 19.0) ## 第一条细凹槽
const SLOT_SIZE := Rect2(35.0, 307.0, 257.0, 19.0) ## 第二条细凹槽
const SLOT_DOTS := [Vector2(70.0, 360.0), Vector2(133.0, 360.0), Vector2(194.5, 360.0), Vector2(256.0, 360.0)] ## 四个小圆凹印的圆心
const SLOT_DOT_R := 24.0
const SIZE_STEP_COLOR := Color("a8651f") ## 体型那条凹槽里的颜色
const INK := Color("3c2a1c")

var info := {} ## {id, name, nick 玩家取的名字, level, hp 比例, injured, family, element, size 体型档, badges}
var face: Texture2D
var font: Font
var selected := false:
	set(v):
		if v and not selected: _stamp = 0.0
		selected = v
		queue_redraw()
var pointed := false: ## 键盘、手柄现在停在这张上
	set(v):
		pointed = v
		queue_redraw()
var _lift := 0.0
var _hover := 0.0
var _stamp := 1.0
var _t := 0.0
var _appear := 1.0
var _wait := 0.0


## 出现：等 delay 秒后从下面滑上来。
func appear(delay: float = 0.0) -> void:
	if UiMotion.reduced: return
	_appear = 0.0; _wait = delay
	modulate.a = 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = CARD_SIZE
	set_process(true)


func _process(delta: float) -> void:
	var calm: bool = UiMotion.reduced
	var want_lift := 1.0 if selected else 0.0
	var want_hover := 1.0 if (is_hovered() or pointed) and not disabled else 0.0
	_lift = want_lift if calm else move_toward(_lift, want_lift, delta * 7.0)
	_hover = want_hover if calm else move_toward(_hover, want_hover, delta * 9.0)
	_stamp = 1.0 if calm else minf(1.0, _stamp + delta / 0.28)
	if _wait > 0.0: _wait -= delta
	else: _appear = minf(1.0, _appear + delta / 0.3)
	modulate.a = clampf(_appear * 2.0, 0.0, 1.0)
	_t += delta
	queue_redraw()


## 这张卡现在往上浮了多少（测试用）。
func lift() -> float:
	return _lift


func _draw() -> void:
	if font == null: return
	var s := size
	var k := s.y / CARD_SIZE.y
	var up := 1.0 - (1.0 - _lift) * (1.0 - _lift)
	var rise := (-(18.0 * up + 7.0 * _hover * (1.0 - up)) + (1.0 - Plate._back_out(_appear)) * 70.0) * k
	var grow := 1.0 + 0.06 * up + 0.035 * _hover * (1.0 - up)
	var xf := Transform2D(0.0, Vector2(grow, grow), 0.0, s * 0.5 + Vector2(0.0, rise))
	draw_set_transform_matrix(xf)
	var r := Rect2(-s * 0.5, s)
	var card := Plate.art(Plate.PLATE_ART + "card_bug.png")
	var tex_k := CARD_ART.x / maxf(1.0, s.x)
	if card != null:
		# 影子：同一张卡面染黑、错开一点。浮得越高影子越远。
		Plate.nine(self, card, Rect2(r.position + Vector2(3.0, 5.0 + 9.0 * up) * k, r.size), CARD_MARGINS, tex_k, xf, Color(0, 0, 0, 0.22))
		Plate.nine(self, card, r, CARD_MARGINS, tex_k, xf, Color(1.0, 0.97, 0.88) if selected else Color.WHITE)
	var unit := Vector2(s.x / CARD_ART.x, s.y / CARD_ART.y) # 卡面图上一个像素在这里多大
	var on := func(p: Vector2) -> Vector2: return r.position + p * unit
	var box := func(q: Rect2) -> Rect2: return Rect2(r.position + q.position * unit, q.size * unit)
	# 名字凹格里写名字；取了名字的，凹格下面一行小字写虫种。
	var nick := str(info.get("nick", ""))
	var kind := BattleText.insect(str(info.get("name", "")))
	var who := nick if nick != "" else kind
	var name_box: Rect2 = box.call(SLOT_NAME)
	var room := name_box.size.x - 10.0 * k
	var fs := int(16.0 * k)
	while fs > int(10.0 * k) and font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room: fs -= 1
	var name_w := minf(room, font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	draw_string(font, Vector2(-name_w * 0.5, name_box.get_center().y + fs * 0.36), who, HORIZONTAL_ALIGNMENT_LEFT, room, fs, INK)
	if nick != "":
		var kfs := int(10.5 * k)
		var kind_w := minf(room, font.get_string_size(kind, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs).x)
		draw_string(font, Vector2(-kind_w * 0.5, name_box.end.y + kfs * 1.1), kind, HORIZONTAL_ALIGNMENT_LEFT, room, kfs, INK.lightened(0.28))
	# 头像凹印里放圆章（框的外沿贴着凹印的边）。
	var c: Vector2 = on.call(Vector2(SLOT_MEDAL.x, SLOT_MEDAL.y))
	var R: float = SLOT_MEDAL.z * unit.x - 10.0 * k
	Plate.medal(self, xf, c, R, k, Plate.SIDE[0], face)
	var family := str(info.get("family", ""))
	var fam := Plate.art(Plate.PLATE_ART + "fam_" + family + ".png") if family != "" else null
	if fam != null: draw_texture_rect(fam, Rect2(c + Vector2(R * 0.78, R * 0.66) - Vector2.ONE * 14.0 * k, Vector2.ONE * 28.0 * k), false)
	var lv := int(info.get("level", 0))
	if lv > 0: Icons.level(self, font, c + Vector2(-R * 1.55, R * 0.4), lv, 21.0 * k)
	if info.get("injured", false):
		var hurt := Plate.art(Plate.ICON_ART + "st_injured.png")
		var wob := 0.0 if UiMotion.reduced else sin(_t * 3.2) * 0.12
		if hurt != null:
			draw_set_transform_matrix(xf * Transform2D(wob, c + Vector2(R * 0.86, -R * 0.78)))
			draw_texture_rect(hurt, Rect2(-Vector2.ONE * 15.0 * k, Vector2.ONE * 30.0 * k), false)
			draw_set_transform_matrix(xf)
	# 第一条凹槽：体力。左头一颗心，填充从心的右边开始，右头写百分数。
	var hp := clampf(float(info.get("hp", 1.0)), 0.0, 1.0)
	var hp_box: Rect2 = box.call(SLOT_HP)
	var lane := hp_box.grow_individual(-hp_box.size.y * 1.35, -hp_box.size.y * 0.16, -hp_box.size.y * 0.16, -hp_box.size.y * 0.16)
	var inner := Plate.fill(self, lane, 1.0, hp, hp, Plate.hp_color(hp), Color.WHITE, -1.0, 0.0, 4)
	Icons.heart(self, Vector2(hp_box.position.x + hp_box.size.y * 0.6, hp_box.get_center().y), 8.0 * k)
	var num := "%d%%" % roundi(hp * 100.0)
	var nfs := int(12.0 * k)
	var num_at := Vector2(inner.end.x - font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x - 4.0 * k, inner.get_center().y + nfs * 0.36)
	draw_string_outline(font, num_at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, maxi(3, int(4.0 * k)), Color(0.12, 0.08, 0.06, 0.9))
	draw_string(font, num_at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color.WHITE)
	# 第二条凹槽：体型五格。左头是体型牌，后面五小段，到这一档的点亮。
	var sz := int(info.get("size", 0))
	var size_box: Rect2 = box.call(SLOT_SIZE)
	if sz > 0:
		var tag_h := 13.0 * k
		var tag_w := Badges.draw_size(self, font, Vector2(size_box.position.x + 2.0 * k, size_box.get_center().y - tag_h * 0.5), sz, tag_h)
		var steps := size_box.grow_individual(-(tag_w + 6.0 * k), -size_box.size.y * 0.2, -size_box.size.y * 0.25, -size_box.size.y * 0.2)
		var gap := 3.0 * k
		var seg_w := (steps.size.x - gap * 4.0) / 5.0
		for n in 5:
			var seg := Rect2(steps.position.x + n * (seg_w + gap), steps.position.y, seg_w, steps.size.y)
			if n < sz: draw_style_box(Plate._pill_box(SIZE_STEP_COLOR), seg)
	# 四个小圆凹印：系别、标记，按顺序放，空着的就空着。
	var chips: Array = []
	var element := str(info.get("element", ""))
	if element != "": chips.append({"element": element})
	for id in info.get("badges", []):
		if chips.size() < SLOT_DOTS.size(): chips.append({"badge": str(id)})
	for n in chips.size():
		var dc: Vector2 = on.call(SLOT_DOTS[n])
		var dr: float = SLOT_DOT_R * unit.x * 0.86
		if chips[n].has("element"): Icons.element_badge(self, dc, dr, element, Fx.element_color(element).darkened(0.25))
		else: Badges.draw_one(self, str(chips[n].badge), Rect2(dc - Vector2.ONE * dr, Vector2.ONE * dr * 2.0))
	# 选中：右上角盖一枚红勾章（先大后小落下来）。
	if selected:
		var done := UiSkin.tex("ur_stamp_done")
		if done != null:
			var drop := 1.0 + 0.9 * (1.0 - _stamp) * (1.0 - _stamp)
			var ds := 44.0 * k * drop
			draw_set_transform_matrix(xf * Transform2D(-0.2, r.position + Vector2(s.x - 20.0 * k, 22.0 * k)))
			draw_texture_rect(done, Rect2(-Vector2.ONE * ds * 0.5, Vector2.ONE * ds), false, Color(1, 1, 1, minf(1.0, _stamp * 2.0)))
			draw_set_transform_matrix(xf)
	# 键盘、手柄停在这张上：上面一支笔尖指着，上下轻轻动。
	if pointed:
		var pen := UiSkin.tex("ur_cursor")
		if pen != null:
			var bob := 0.0 if UiMotion.reduced else sin(_t * 5.0) * 3.0 * k
			var ph := 58.0 * k
			var pw := ph * float(pen.get_width()) / float(pen.get_height())
			draw_set_transform_matrix(xf * Transform2D(-PI * 0.75, Vector2(0.0, r.position.y - 26.0 * k + bob)))
			draw_texture_rect(pen, Rect2(-pw * 0.5, -ph * 0.5, pw, ph), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
