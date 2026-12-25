extends Node2D
## 开局摇签定先后手（2026-11-16 用户先说开打前“决定先后顺序”的画面没有，做了转盘指针的小演出；看完录像又说：
## “开场决定先后顺序的时候就不要用这个转盘了，直接用那个摇签就行。摇出来就显示先手还是后手。”）。
## 全屏盖在擂台上面（这时派虫的卡片和说明先不出来），约 2.1 秒，按任意键跳过；时间由斗虫画面按真实时间推进（advance），放完发 done。
##   画面压暗，正中一只签筒左右摇几下、越摇越急，跳出一支签，落到正中放大：签上写“先手”或“后手”（盲派写“盲派”），底下一行小字说明。
## 设置里“减少动态效果”打开时不摇，签直接摆在正中。
## 图（2026-11-16 美术交了，登记在 assets/minigames/battle/lots/lots.json）：签筒 lots_tube.png（256 见方）、
##   摇动 lots_shake.png（一排 4 帧：左倾、右倾、左倾冒出一支签、右倾签冒得更高）、单支空白竹签 lots_stick.png（64×256，细长）。
##   竹签按原比例放大，字竖着写在签身上；签身细、字小，旁边再用大字写一遍。签跳出来时签筒让到左边，签落在右边。哪张图不在时的顶替：签筒用界面皮肤的木圆钮当俯视的筒口，签用收据纸条 ur_receipt。

signal done

const Plate = preload("res://ui/battle/battle_plate.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const BattleText = preload("res://ui/battle/battle_text.gd")

const ART := "res://assets/minigames/battle/lots/"
const LEN := 2.1
const BLIND_LEN := 2.1
const SHAKE_END := 0.85 ## 摇完、签跳出来的时刻
const LAND := 1.15 ## 签落定、看得清字的时刻
const FADE_IN := 0.15
const FADE_OUT := 0.25
const INK := Color("3c2a1c")
const PAPER := Color("fcedcc")
const SEAL_RED := Color("a2352b")
const STICK_MARGINS := [32, 44, 32, 96] ## 收据纸条的九宫格边距（上面的锯齿边、下面的小山）
const SHAKE_FRAMES := 4
const TUBE_W := 300.0 ## 签筒那张图画多宽（1280×720 下；图四周留了空，筒身约占一半多）
const STICK_H := 440.0 ## 跳出来的竹签放大以后多高

var view := Vector2(1280, 720)
var font: Font
var first := 0 ## 谁先派：0 我方（先手）、1 对方（我方后手）
var blind := false
var sound_on := true
var _t := -1.0
var _settled := false
var _xf := Transform2D() ## 现在的绘制变换（画签的九宫格时要在它上面再叠一层缩放）


func start(who_first: int, is_blind: bool, size: Vector2, with_font: Font) -> void:
	first = who_first; blind = is_blind; view = size; font = with_font
	_t = 0.0; _settled = false
	visible = true
	queue_redraw()


func active() -> bool:
	return _t >= 0.0


func length() -> float:
	return BLIND_LEN if blind else LEN


## 签上写什么（文本表 battle.ui 下的键）：先手、后手、盲派。
func result_key() -> String:
	return "lots_blind" if blind else ("lots_first" if first == 0 else "lots_second")


## 签落定了没有（斗虫画面在这一刻放一声音效）。
func settled() -> bool:
	return _t >= 0.0 and (UiMotion.reduced or _t >= LAND)


## 返回 true 表示这一步签刚落定。
func advance(delta: float) -> bool:
	if _t < 0.0: return false
	_t += delta
	var just := not _settled and settled()
	if just: _settled = true
	if _t >= length(): _finish()
	queue_redraw()
	return just


func skip() -> void:
	if _t >= 0.0: _finish()


func _finish() -> void:
	_t = -1.0
	visible = false
	queue_redraw()
	done.emit()


## 签筒现在歪了多少（弧度）：越摇越急，摇完回正；“减少动态效果”时不摇。
func shake() -> float:
	if UiMotion.reduced or _t < 0.0 or _t >= SHAKE_END: return 0.0
	var u := _t / SHAKE_END
	return sin(_t * (16.0 + 22.0 * u)) * 0.2 * (0.35 + 0.65 * u)


## 跳出来的那支签飞到哪了：0 还在筒里，1 落在正中。
func fly() -> float:
	if UiMotion.reduced: return 1.0
	return clampf((_t - SHAKE_END) / (LAND - SHAKE_END), 0.0, 1.0)


static func _art(name: String) -> Texture2D:
	return Plate.art(ART + name + ".png")


func _use(xform: Transform2D) -> void:
	_xf = xform
	draw_set_transform_matrix(xform)


func _draw() -> void:
	if _t < 0.0 or font == null: return
	var k := clampf(view.y / 720.0, 0.7, 1.6)
	var fade := clampf(_t / FADE_IN, 0.0, 1.0) * clampf((length() - _t) / FADE_OUT, 0.0, 1.0)
	_use(Transform2D.IDENTITY)
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.12, 0.08, 0.05, 0.62 * fade))
	var calm: bool = UiMotion.reduced
	var come := 1.0 if calm else Plate._back_out(clampf(_t / 0.25, 0.0, 1.0))
	var tilt := shake()
	var flown := fly()
	var out := flown > 0.0
	var tube := _art("lots_tube")
	var stick := _art("lots_stick")
	# 竹签放大以后很高：签跳出来时签筒让到左边，签落在右边，两样不叠在一起。
	var aside := (1.0 - pow(1.0 - flown, 3.0)) if tube != null and stick != null else 0.0
	var tube_at := Vector2(view.x * lerpf(0.5, 0.35, aside), view.y * 0.62 + (1.0 - come) * 120.0 * k) # 签筒的底
	var spare := stick if stick != null else UiSkin.tex("ur_receipt")
	# 签筒和筒里的签（跳出来的那支不算）。
	_use(Transform2D(tilt, tube_at))
	var mouth := Vector2(-13.0 * k, -150.0 * k) # 筒口相对筒底在哪（签从这里跳出来）
	if tube != null:
		var tw := TUBE_W * k
		var th := tw * float(tube.get_height()) / float(tube.get_width())
		mouth = Vector2(0.0, -th * 0.72)
		var sheet := _art("lots_shake")
		if sheet != null and not calm and _t < SHAKE_END:
			# 摇的时候用摇动的帧：图里筒身已经是歪的，程序只再带一点摆动；后四成换成冒出一支签的两帧。
			var cell := float(sheet.get_width()) / SHAKE_FRAMES
			var frame := (1 if tilt > 0.0 else 0) + (2 if _t >= SHAKE_END * 0.6 else 0)
			_use(Transform2D(tilt * 0.3, tube_at))
			draw_texture_rect_region(sheet, Rect2(-tw * 0.5, -th, tw, th), Rect2(cell * frame, 0.0, cell, sheet.get_height()), Color(1, 1, 1, fade))
		else:
			draw_texture_rect(tube, Rect2(-tw * 0.5, -th, tw, th), false, Color(1, 1, 1, fade))
	else:
		# 顶替：木圆钮当俯视的筒口，里面插着几支签。
		var disc := UiSkin.tex("ur_round")
		var r := 104.0 * k
		if disc != null: draw_texture_rect(disc, Rect2(-r, -r * 1.55, r * 2.0, r * 2.0 * float(disc.get_height()) / float(disc.get_width())), false, Color(1, 1, 1, fade))
		if spare != null:
			for n in 4:
				if n == 1 and out: continue # 这一支跳出去了
				var lean := (n - 1.5) * 0.2 + (0.0 if calm or _t >= SHAKE_END else sin(_t * 23.0 + n * 1.7) * 0.07)
				_use(Transform2D(tilt, tube_at) * Transform2D(lean, Vector2((n - 1.5) * 26.0 * k, -r * 0.62)))
				_stick(spare, stick != null, Rect2(-17.0 * k, -96.0 * k, 34.0 * k, 96.0 * k), Color(1, 1, 1, fade), k * 0.3)
	# 跳出来的那支：从筒口飞到正中，放大，落定后写着结果。
	if out and spare != null:
		var eased := 1.0 - pow(1.0 - flown, 3.0)
		var from := tube_at + mouth
		var to := Vector2(view.x * 0.5, view.y * 0.35)
		if tube != null and stick != null: to = Vector2(view.x * 0.54, view.y * 0.44)
		var at := from.lerp(to, eased) + Vector2(0.0, -sin(flown * PI) * 70.0 * k)
		var bounce := 1.0 if calm or flown < 1.0 else 1.0 + 0.06 * exp(-(_t - LAND) * 9.0) * sin((_t - LAND) * 24.0)
		var grow := lerpf(0.3, 1.0, eased) * bounce
		var size := Vector2(160.0, 300.0) * k
		if stick != null: size = Vector2(STICK_H * float(stick.get_width()) / float(stick.get_height()), STICK_H) * k # 竹签细长，按原比例放大
		_use(Transform2D(lerpf(-0.9, -0.05, eased), Vector2(grow, grow), 0.0, at))
		_stick(spare, stick != null, Rect2(-size * 0.5, size), Color(1, 1, 1, fade), k)
		# 签上的字：竖着写，一个字一行。
		if flown >= 0.55:
			var head := BattleText.ui(result_key())
			var alpha := fade * clampf((flown - 0.55) / 0.3, 0.0, 1.0)
			var fs := int((68.0 if head.length() <= 2 else 52.0) * k)
			if stick != null: fs = int(minf(float(fs), size.x * 0.36)) # 竹签的签身只有图宽的四成不到
			var step := fs * 1.16
			var top := -step * head.length() * 0.5 - 12.0 * k
			if stick != null: top = -step * head.length() * 0.5 - size.y * 0.06
			var ink := INK if stick != null else SEAL_RED
			for n in head.length():
				var ch := head[n]
				var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(font, Vector2(-w * 0.5, top + step * n + fs * 0.86), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, alpha))
			if stick != null:
				# 竹签细，签上的字小：旁边再用大字写一遍结果，一眼看得清。
				_use(Transform2D.IDENTITY)
				var hfs := int(92.0 * k)
				var hat := Vector2(to.x + size.x * 0.5 + 30.0 * k, to.y + hfs * 0.36)
				draw_string_outline(font, hat, head, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, maxi(6, int(10.0 * k)), Color(0.12, 0.08, 0.05, 0.9 * alpha))
				draw_string(font, hat, head, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, Color(1.0, 0.93, 0.72, alpha))
	_use(Transform2D.IDENTITY)
	# 底下一行小字说明（落定后出来）。
	if settled():
		var since := maxf(0.0, _t - (0.0 if calm else LAND))
		var tip := BattleText.ui("lots_blind_tip" if blind else ("lots_me_tip" if first == 0 else "lots_them_tip"))
		var tfs := int(20.0 * k)
		var tw2 := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
		var a2 := fade * clampf(since / 0.2, 0.0, 1.0)
		var at2 := Vector2(view.x * 0.5 - tw2 * 0.5, view.y * 0.9)
		draw_string_outline(font, at2, tip, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, maxi(4, int(5.0 * k)), Color(0.12, 0.08, 0.05, 0.9 * a2))
		draw_string(font, at2, tip, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color(1.0, 0.96, 0.84, a2))


## 画一支签。专门的签图整张画；顶替用的收据纸条只画四边（中间印着虚线，拉长了难看），中间填纸色。
func _stick(tex: Texture2D, whole: bool, r: Rect2, tint: Color, k: float) -> void:
	if whole:
		draw_texture_rect(tex, r, false, tint)
		return
	draw_rect(r.grow(-3.0 * k), Color(PAPER, tint.a))
	var tex_k := float(tex.get_width()) / maxf(1.0, r.size.x)
	var keep := _xf
	draw_set_transform_matrix(keep * Transform2D(0.0, Vector2(1.0 / tex_k, 1.0 / tex_k), 0.0, r.position))
	RenderingServer.canvas_item_add_nine_patch(get_canvas_item(), Rect2(Vector2.ZERO, r.size * tex_k), Rect2(Vector2.ZERO, tex.get_size()), tex.get_rid(),
		Vector2(STICK_MARGINS[0], STICK_MARGINS[1]), Vector2(STICK_MARGINS[2], STICK_MARGINS[3]), RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, false, tint)
	draw_set_transform_matrix(keep)
