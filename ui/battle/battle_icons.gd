extends RefCounted
## 斗虫画面里不带字的图形（2026-11-11 用户：游戏以后出多语言版，画面里尽量不出现文字，用图标、图形代替；
## 规定见 docs/systems/文本与输入接口.md 第七节）。出图的图标到了放 ICON_DIR/<名字>.png，有图就画图；
## 没图时用这里程序画的简单图形占位，也不用字。出图提示词在 art_work/battle_icons_20261111/。
## 都直接按给的坐标画，不改画布的变换（调用方可能正画在歪着的名牌上）。
##   体力 heart、精力 bolt；系别 el_shell 甲、el_blade 刃、el_wing 翅、el_venom 毒、el_none 无系；
##   按钮 btn_speed 快进、btn_skip 跳过；印章图形 emblem_duel 对决、emblem_start 开打、emblem_win 胜；等级 level；王冠 crown；
##   按钮左边的小图标 btn_grass 引草、btn_switch 换打法、btn_recall 收回、btn_concede 认输、btn_fight 开打、btn_next 下一步；
##   飘出来的小符号 sign_crit 会心、sign_edge 克制、sign_dodge 闪开、sign_counter 反击、sign_recall 收回、sign_replay 回放。
## 图标 2026-11-12 出好切进来了（tools/art/battle_icons/cut_battle_art.py），下面的程序图形只在缺图时兜底。

const UiSkin = preload("res://ui/components/ui_skin.gd")
const ICON_DIR := "res://assets/minigames/battle/icons/"
const INK := Color("3c2a1c")
const ELEMENT_ICON := {"甲": "el_shell", "刃": "el_blade", "翅": "el_wing", "毒": "el_venom"}
const SEAL_RED := Color("c0392b")


## 贴图留在这张表里不放：画布只记下贴图的编号，这边要是画完就松手，贴图马上被回收，画出来是一块白。
static var _textures := {}
static func texture(name: String) -> Texture2D:
	if not _textures.has(name):
		var path := ICON_DIR + name + ".png"
		_textures[name] = load(path) if ResourceLoader.exists(path) else null
	return _textures[name]


static func _tex(ci: CanvasItem, name: String, c: Vector2, r: float, alpha: float) -> bool:
	var t := texture(name)
	if t == null: return false
	ci.draw_texture_rect(t, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, alpha))
	return true


static func _poly(ci: CanvasItem, c: Vector2, r: float, pts: Array, col: Color, rot: float = 0.0) -> void:
	var out := PackedVector2Array()
	for p in pts: out.append(c + (p as Vector2).rotated(rot) * r)
	ci.draw_colored_polygon(out, col)


## 体力：心形。
static func heart(ci: CanvasItem, c: Vector2, r: float, col: Color = Color("c8463a"), alpha: float = 1.0) -> void:
	if _tex(ci, "heart", c, r, alpha): return
	var k := Color(col, alpha)
	ci.draw_circle(c + Vector2(-0.45, -0.3) * r, r * 0.52, k)
	ci.draw_circle(c + Vector2(0.45, -0.3) * r, r * 0.52, k)
	_poly(ci, c, r, [Vector2(-0.93, -0.08), Vector2(0.93, -0.08), Vector2(0, 0.95)], k)


## 精力：闪电。
static func bolt(ci: CanvasItem, c: Vector2, r: float, col: Color = Color("7fa02a"), alpha: float = 1.0) -> void:
	if _tex(ci, "bolt", c, r, alpha): return
	_poly(ci, c, r, [Vector2(0.25, -1.0), Vector2(-0.6, 0.15), Vector2(-0.05, 0.15), Vector2(-0.3, 1.0), Vector2(0.6, -0.2), Vector2(0.05, -0.2)], Color(col, alpha))


## 系别：甲画甲壳、刃画刀刃、翅画翅膀、毒画毒滴，无系一个小圆点。底下的圆和描边由调用方画，这里只画白色图形。
static func element(ci: CanvasItem, c: Vector2, r: float, kind: String, col: Color = Color.WHITE, alpha: float = 1.0) -> void:
	var k := Color(col, alpha)
	match kind:
		"甲": # 甲壳：上圆下尖的盾形，中间一道缝
			_poly(ci, c, r, [Vector2(-0.7, -0.75), Vector2(0.7, -0.75), Vector2(0.8, 0.05), Vector2(0, 0.95), Vector2(-0.8, 0.05)], k)
			ci.draw_line(c + Vector2(0, -0.7) * r, c + Vector2(0, 0.85) * r, Color(0, 0, 0, 0.35 * alpha), maxf(1.0, r * 0.14))
		"刃": # 刀刃：斜着的一把弯刀
			_poly(ci, c, r, [Vector2(-0.85, 0.75), Vector2(-0.55, 0.9), Vector2(0.9, -0.55), Vector2(0.75, -0.95), Vector2(0.1, -0.35)], k)
			_poly(ci, c, r, [Vector2(-0.95, 0.45), Vector2(-0.45, 0.95), Vector2(-0.3, 0.8), Vector2(-0.8, 0.3)], k)
		"翅": # 翅膀：三片往右上展开的羽片
			for i in 3:
				_poly(ci, c, r, [Vector2(-0.85, 0.7), Vector2(-0.2 + i * 0.3, -0.85 + i * 0.3), Vector2(0.9 - i * 0.05, -0.55 + i * 0.5), Vector2(-0.35, 0.75)], Color(col, alpha * (1.0 - i * 0.12)))
		"毒": # 毒滴：水滴形
			ci.draw_circle(c + Vector2(0, 0.28) * r, r * 0.62, k)
			_poly(ci, c, r, [Vector2(-0.52, 0.02), Vector2(0.52, 0.02), Vector2(0, -0.98)], k)
		_:
			ci.draw_circle(c, r * 0.4, k)


## 在自己画的画布上画通用界面组件的底板（UiSkin.hi 登记的高清九宫格图，如 ur_card 小卡片、ur_label 标签条）。
## base 是画布这时候的变换（歪着的名牌传它的变换，不歪的不用传）：HiStyle 自己画会把画布变换冲成没有变换，
## 所以这里照它的算法自己画，画完把变换放回 base。没有这张图返回 false，调用方画原来的纸。
## margins 给了就用它当贴图边距（[左,上,右,下] 贴图像素），不给用通用表里登记的。
static func plate(ci: CanvasItem, name: String, rect: Rect2, base: Transform2D = Transform2D(), tint: Color = Color.WHITE, margins: Array = []) -> bool:
	var style = UiSkin.hi(name)
	if style == null or style.texture == null or rect.size.x <= 0.0 or rect.size.y <= 0.0: return false
	var k := maxf(float(style.texels), 0.01)
	var m: Array = margins if margins.size() == 4 else style.margins
	var squeeze := minf(1.0, minf(rect.size.x * k / maxf(1.0, float(m[0] + m[2])), rect.size.y * k / maxf(1.0, float(m[1] + m[3]))))
	if squeeze < 1.0: k /= squeeze
	var rid := ci.get_canvas_item()
	RenderingServer.canvas_item_add_set_transform(rid, base * Transform2D(0.0, Vector2(1.0 / k, 1.0 / k), 0.0, Vector2.ZERO))
	RenderingServer.canvas_item_add_nine_patch(rid, Rect2(rect.position * k, rect.size * k), Rect2(Vector2.ZERO, style.texture.get_size()), style.texture.get_rid(),
		Vector2(m[0], m[1]), Vector2(m[2], m[3]), RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, tint)
	RenderingServer.canvas_item_add_set_transform(rid, base)
	return true


## 名牌的底板：通用界面组件的小卡片 ur_card（左上角一条胶带）。rect 是名牌放内容的矩形。
## 卡片贴图里胶带从上沿一直伸到 88 像素处，通用表登记的上边距只有 64，名牌一高胶带就被拉长，所以这里用自己的边距把整条胶带收进角块；
## 卡片比内容矩形往左、往上多出一点，胶带落在虫名的左上方，不压字。
const CARD_MARGINS := [170, 92, 46, 46]
static func name_card(ci: CanvasItem, rect: Rect2, base: Transform2D = Transform2D(), tint: Color = Color.WHITE) -> bool:
	return plate(ci, "ur_card", rect.grow_individual(8.0, 12.0, 2.0, 4.0), base, tint, CARD_MARGINS)


## 系别徽：圆底加图形，r 是圆徽的半径。有出图的圆贴纸就画贴纸（自带圆底和描边），没有就画圆底、描边和白色图形。
static func element_badge(ci: CanvasItem, c: Vector2, r: float, kind: String, base: Color, alpha: float = 1.0) -> void:
	if _tex(ci, str(ELEMENT_ICON.get(kind, "el_none")), c, r * 1.06, alpha): return
	ci.draw_circle(c, r, Color(base, alpha))
	ci.draw_arc(c, r, 0.0, TAU, 28, Color(INK, alpha), maxf(1.0, r * 0.1))
	element(ci, c, r * 0.6, kind, Color.WHITE, alpha)


## 王冠（胜者名字条前面，不写“胜者”）：c 是中心，r 是半径。
static func crown(ci: CanvasItem, c: Vector2, r: float, alpha: float = 1.0) -> void:
	if _tex(ci, "crown", c, r, alpha): return
	var gold := Color(Color("c8922b"), alpha)
	_poly(ci, c, r, [Vector2(-0.8, 0.5), Vector2(-0.95, -0.6), Vector2(-0.4, -0.1), Vector2(0, -0.8), Vector2(0.4, -0.1), Vector2(0.95, -0.6), Vector2(0.8, 0.5)], gold)
	ci.draw_rect(Rect2(c + Vector2(-0.8, 0.6) * r, Vector2(1.6, 0.25) * r), gold)


## 快进（倍速按钮）：两个朝右的三角。
static func fast_forward(ci: CanvasItem, c: Vector2, r: float, col: Color = INK) -> void:
	if _tex(ci, "btn_speed", c, r * 1.35, 1.0): return
	for dx in [-0.5, 0.4]:
		_poly(ci, c + Vector2(dx, 0) * r, r, [Vector2(-0.45, -0.75), Vector2(0.5, 0), Vector2(-0.45, 0.75)], col)


## 跳过：一个朝右的三角加一道竖线。
static func skip(ci: CanvasItem, c: Vector2, r: float, col: Color = INK) -> void:
	if _tex(ci, "btn_skip", c, r * 1.35, 1.0): return
	_poly(ci, c + Vector2(-0.2, 0) * r, r, [Vector2(-0.6, -0.75), Vector2(0.45, 0), Vector2(-0.6, 0.75)], col)
	ci.draw_rect(Rect2(c + Vector2(0.45, -0.75) * r, Vector2(0.28, 1.5) * r), col)


## 等级：一个小纸签，里面只有数字（数字不算文字，各语言一样）。at 是左上角，返回画了多宽。
static func level(ci: CanvasItem, font: Font, at: Vector2, lv: int, h: float, alpha: float = 1.0) -> float:
	if lv <= 0: return 0.0
	var text := str(lv)
	var tag := texture("level")
	if tag != null:
		# 出图的纸签：左边是向上的箭头，右边留空叠数字。
		var tag_w := h * 1.6
		var tag_fs := maxi(8, int(h * 0.62))
		ci.draw_texture_rect(tag, Rect2(at, Vector2(tag_w, h)), false, Color(1, 1, 1, alpha))
		var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs).x
		ci.draw_string(font, at + Vector2(tag_w * 0.69 - text_w * 0.5, h * 0.5 + tag_fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs, Color(INK, alpha))
		return tag_w
	var fs := maxi(8, int(h * 0.78))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + h * 0.9
	var r := Rect2(at, Vector2(w, h))
	ci.draw_rect(r, Color(INK, 0.82 * alpha))
	# 左边一个向上的小箭头（升级的意思），右边数字。
	var c := at + Vector2(h * 0.38, h * 0.5)
	_poly(ci, c, h * 0.26, [Vector2(0, -1.0), Vector2(0.9, 0.2), Vector2(0.35, 0.2), Vector2(0.35, 1.0), Vector2(-0.35, 1.0), Vector2(-0.35, 0.2), Vector2(-0.9, 0.2)], Color(1.0, 0.86, 0.45, alpha))
	ci.draw_string(font, at + Vector2(h * 0.72, h * 0.5 + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, alpha))
	return w


## 三个印章图形（原来是带字的“对决”“开打”“胜”朱红印章）。kind：duel 对决、start 开打、win 胜。
## 都是朱红印泥色的圆角方印面，里面是白色图形：
##   duel 一道闪电把印面劈成两半；start 两把交叉相碰的武器，交点迸出星芒；win 一顶王冠，两边月桂枝。
static func emblem(ci: CanvasItem, at: Vector2, kind: String, h: float, rot: float = 0.0, alpha: float = 1.0) -> void:
	var name := "emblem_" + kind
	var t := texture(name)
	if t != null:
		ci.draw_set_transform(at, rot, Vector2.ONE)
		ci.draw_texture_rect(t, Rect2(Vector2(-h, -h) * 0.5, Vector2(h, h)), false, Color(1, 1, 1, alpha))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var r := h * 0.5
	var red := Color(SEAL_RED, alpha)
	var white := Color(1.0, 0.97, 0.9, alpha)
	_poly(ci, at, r, [Vector2(-0.9, -1), Vector2(0.9, -1), Vector2(1, -0.9), Vector2(1, 0.9), Vector2(0.9, 1), Vector2(-0.9, 1), Vector2(-1, 0.9), Vector2(-1, -0.9)], red, rot)
	var frame := PackedVector2Array()
	for p in [Vector2(-0.82, -0.82), Vector2(0.82, -0.82), Vector2(0.82, 0.82), Vector2(-0.82, 0.82), Vector2(-0.82, -0.82)]: frame.append(at + p.rotated(rot) * r)
	ci.draw_polyline(frame, Color(white, 0.7 * alpha), maxf(1.5, h * 0.025), true)
	match kind:
		"duel":
			_poly(ci, at, r, [Vector2(0.18, -0.78), Vector2(-0.32, 0.02), Vector2(-0.02, 0.02), Vector2(-0.2, 0.78), Vector2(0.32, -0.08), Vector2(0.03, -0.08)], white, rot)
			for s in [-1.0, 1.0]: # 两边各一个相对的尖角
				_poly(ci, at, r, [Vector2(s * 0.72, -0.3), Vector2(s * 0.42, 0.0), Vector2(s * 0.72, 0.3)], white, rot)
		"start":
			for s in [-1.0, 1.0]: # 两把交叉的武器
				_poly(ci, at, r, [Vector2(s * -0.7, 0.72), Vector2(s * -0.56, 0.8), Vector2(s * 0.62, -0.5), Vector2(s * 0.7, -0.74), Vector2(s * 0.46, -0.64)], white, rot)
			for k in 8: # 交点的星芒
				var d := Vector2.from_angle(TAU * k / 8.0)
				_poly(ci, at + Vector2(0, -0.02).rotated(rot) * r, r, [d * 0.5, d.rotated(0.32) * 0.16, d.rotated(-0.32) * 0.16], white, rot)
		"win":
			_poly(ci, at, r, [Vector2(-0.46, 0.3), Vector2(-0.56, -0.38), Vector2(-0.25, -0.05), Vector2(0, -0.55), Vector2(0.25, -0.05), Vector2(0.56, -0.38), Vector2(0.46, 0.3)], white, rot)
			_poly(ci, at, r, [Vector2(-0.48, 0.38), Vector2(0.48, 0.38), Vector2(0.48, 0.52), Vector2(-0.48, 0.52)], white, rot)
			for s in [-1.0, 1.0]: # 月桂枝：每边四片叶
				for k in 4:
					var a := 0.5 + k * 0.42
					var p := Vector2(s * 0.74 * cos(a - 0.9), 0.7 - 0.36 * k)
					_poly(ci, at + p.rotated(rot) * r, r, [Vector2(s * -0.02, 0.1), Vector2(s * 0.16, -0.02), Vector2(s * 0.06, -0.2), Vector2(s * -0.1, -0.06)], white, rot)
