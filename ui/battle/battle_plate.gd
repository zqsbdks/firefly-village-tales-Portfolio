extends RefCounted
## 打斗时屏幕上方两只虫的状态栏（2026-11-16 用户：“状态栏和血条需要重新做一下，现在这个太小了。就做成左边是头像，右边是血条跟状态吧。
## 现在这个血条什么的有点不是很明显。”）。原来是圆章加弧形条，弧条细、绕在圆章下面，看不清剩多少。
##
## 布局（1280×720 下每块宽 384，约占屏幕宽三成；右边那块左右镜像，头像靠屏幕外侧）：
##   左边一个大圆章：虫的头像（离屏小视口，调用方给贴图）、外圈是这一方的颜色；圆章内侧下角贴类别小章，底下压一张等级小牌。
##   右边一张手撕纸签：第一行名字、标记、系别、体型；第二行体力条（带数字和分段刻度）；第三行精力条。
##   纸签下沿挂一排状态图标（强化、斗志、护壳、闪躲、中毒、减益、翻倒、累了），带剩余秒数，同一种叠了几层写在左上角。
## 体力条：
##   条框和槽是美术画的 plate/bar_hp、bar_energy（九宫格横着拉，圆头不拉伸），填充是程序拉伸的纯色条，画在框里的深色槽里。
##   掉血：掉下去的那一截先变白留 0.45 秒，再缓缓缩短；数值变化时填充带缓动。
##   血多是绿色，一半以下橙色，三成以下红色并轻轻一亮一暗（“减少闪烁”“减少动态效果”打开时只变色不闪）。
##   中毒时填充变紫、右端冒泡；回血时涨上来的那一截先是亮绿，再融进去。
## 动画：上场从屏幕外侧滑进来，离场滑出去，倒下变灰、往下一沉、歪一点、头像上盖一枚倒下章；挨打晃一下；
##   鼠标停上去放大一点、圆章外圈亮一圈金光；体力低时外圈一圈红光一亮一暗。“减少动态效果”打开时都不动，直接到位。
## 用到的图（2026-11-16 美术补齐，说明在 docs/art/斗虫界面补图_20261116.md）：
##   plate/ 的条框 bar_hp、bar_energy，圆章底 medal_base、框 medal_frame、外圈光 medal_glow（白的，程序染红或金）、倒下章 stamp_down，
##   纸签 name_tag、16 类类别小章；icons/ 的打法图标 tac_*、状态图标 st_*、爱心、闪电、等级牌、系别圆贴纸。
## 弧带（arc_band）是给弧形条画的，新布局是横条，用不上了。

const Icons = preload("res://ui/battle/battle_icons.gd")
const Badges = preload("res://ui/components/insect_badges.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Fx = preload("res://ui/battle/battle_fx.gd")
const BattleText = preload("res://ui/battle/battle_text.gd")

const PLATE_ART := "res://assets/minigames/battle/plate/"
const FX_ART := "res://assets/minigames/battle/fx/"
const INK := Color("3c2a1c")
const SIDE := [Color("fff3a6"), Color("7fd6ff")] ## 我方暖黄、对方淡青
const WIDTH := 384.0 ## 1280×720 下整块的宽（屏幕宽的三成）
const MEDAL_R := 46.0
const HP_BAR_H := 30.0 ## 体力条连框的高；框里的槽占一半，填充高 15
const EN_BAR_H := 18.0
## 两种条框：[图名, 九宫格边距（左上右下，左右是圆头的半径，拉伸会把圆头拉扁）, 从外沿到深色槽的距离（贴图像素，填充画在槽里）]
const HP_BAR := ["bar_hp", [36, 30, 36, 30], Vector2(25.0, 18.0)]
const EN_BAR := ["bar_energy", [24, 20, 24, 20], Vector2(22.0, 14.0)]
const MEDAL_AT := Vector2(128.0, 121.0) ## 圆章底、框、外圈光三张图（256 见方）里圆心的位置：三张同心
const LOW_GLOW := Color("e8452f") ## 体力低时圆章外圈的红光
const HOVER_GLOW := Color("f2c255") ## 鼠标停上去时圆章外圈的金光
const HP_HIGH := Color("5fc64a")
const HP_MID := Color("f39a2c")
const HP_LOW := Color("e8402e")
const HP_POISON := Color("a763dc")
const HEAL := Color("c9ffd2")
const LOST := Color("fff4dc") ## 刚掉下去那一截的颜色
const ENERGY := Color("f4cb3c")
const ENERGY_LOW := Color("c98a3a")
const LOW_AT := 0.3
const MID_AT := 0.5
const HOLD := 0.45 ## 掉下去那一截先留多久
const SLIDE_IN := 0.42
const SLIDE_OUT := 0.3
const DOWN_TIME := 0.4
const POP := 0.32 ## 新状态图标弹出来用多久

## 状态图标：种类 → [图名, 第几帧]（fx/ 里的序列帧横排 6 帧）。排在前面的先画。
## 减速、定身（被夹住、抱住、缠住动不了）2026-11-16 从减益里分出来；斗志的图标是淡黄星光，不用火苗（用户：火像虫着火了）。
const STATUS_ORDER := ["poison", "held", "slow", "debuff", "dizzy", "tired", "buff", "spirit", "guard", "evade"]
const STATUS_ICON := {"poison": "st_poison", "held": "st_held", "slow": "st_slow", "debuff": "st_debuff", "dizzy": "st_dizzy", "tired": "st_tired",
	"buff": "st_buff", "spirit": "st_spirit", "guard": "st_guard", "evade": "st_evade"} ## 状态 → icons/ 里的图名（64×64 圆贴纸）
## 打法的图标（2026-11-16 美术画的 64×64 圆贴纸）：猛攻红橙的前冲弯颚、稳守青蓝的甲壳盾、游击绿的绕圈弧线、缠斗紫褐的合抱前足；
## 空的是没另选打法（照本性打，暖黄的虫简笔正面），"?" 是对方还没露出来的打法（灰的问号）。
const ICON_ART := "res://assets/minigames/battle/icons/"
const TACTIC_ICON := {"assault": "tac_assault", "guard": "tac_guard", "skirmish": "tac_skirmish", "grapple": "tac_grapple", "": "tac_nature", "?": "tac_unknown"}
const TACTIC_FLIP := 0.5 ## 换打法时小签翻一下用多久
const STATUS_FRAMES := 6
const ATTRS := ["血量", "攻击", "防御", "耐久", "速度", "敏捷"]
const GUARD_KEYS := ["护壳", "缩壳", "卷球"]
const EVADE_KEYS := ["闪避", "潜行", "假眼纹", "隐身", "诱光", "迷足", "钻地", "潜水"]
const DEBUFF_KEYS := ["命中", "精力", "畏缩"]

var force_hover := -1 ## 截图、测试用：把这一边当作鼠标停在上面
var _st := {} ## 序号 → 这一块的动画状态
static var _tex := {}
static var _pill: StyleBoxFlat


static func art(path: String) -> Texture2D:
	if not _tex.has(path): _tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


## 定身：被对方夹住、缠住动不了才算。静伏、装死是自己不动（核心里也记在 held 上，但 held_by 是 -1），不算——
## 2026-11-16 状态栏和虫身上的效果（battle_show.gd 的 _status_of）统一用这一个算法。
static func is_held(actor: Dictionary) -> bool:
	var ai: Dictionary = actor.get("ai", {}) if actor.get("ai", {}) is Dictionary else {}
	return float(actor.get("hp", 0.0)) > 0.0 and float(ai.get("held", 0.0)) > 0.0 and int(ai.get("held_by", -1)) >= 0


## 一只虫身上现在有哪些状态：[{kind, left 剩余秒数（没有是 0）, stacks 叠了几层}]，按 STATUS_ORDER 排。
static func statuses(actor: Dictionary) -> Array:
	var found := {}
	if float(actor.get("hp", 0.0)) <= 0.0: return []
	var effects: Dictionary = actor.get("effects", {}) if actor.get("effects", {}) is Dictionary else {}
	for key in effects:
		var e: Dictionary = effects[key] if effects[key] is Dictionary else {}
		var m := float(e.get("multiplier", 1.0))
		var kind := ""
		if key == "poison": kind = "poison"
		elif key == "斗志": kind = "spirit"
		elif key == "绝地": kind = "buff"
		elif key in GUARD_KEYS: kind = "guard"
		elif key in EVADE_KEYS: kind = "evade"
		elif key in DEBUFF_KEYS: kind = "debuff"
		elif key == "速度" and m < 1.0: kind = "slow"
		elif key in ATTRS: kind = "buff" if m > 1.0 else ("debuff" if m < 1.0 else "")
		if kind == "": continue
		var had: Dictionary = found.get(kind, {"kind": kind, "left": 0.0, "stacks": 0})
		had.left = maxf(float(had.left), float(e.get("remaining", 0.0)))
		had.stacks = int(had.stacks) + 1
		found[kind] = had
	var ai: Dictionary = actor.get("ai", {}) if actor.get("ai", {}) is Dictionary else {}
	if float(ai.get("flipped", 0.0)) > 0.0: found["dizzy"] = {"kind": "dizzy", "left": float(ai.get("flipped", 0.0)), "stacks": 1}
	if is_held(actor): found["held"] = {"kind": "held", "left": float(ai.get("held", 0.0)), "stacks": 1}
	if actor.get("tired", false): found["tired"] = {"kind": "tired", "left": 0.0, "stacks": 1}
	var out: Array = []
	for kind in STATUS_ORDER:
		if found.has(kind): out.append(found[kind])
	return out


## 体力条的颜色：标准绿/黄/红，色弱模式按对应安全色；中毒时紫/靛。
static func hp_color(ratio: float, poisoned: bool = false, color_mode: String = "normal") -> Color:
	if color_mode == "red_green":
		if poisoned: return Color("984ea3")
		if ratio < LOW_AT: return Color("d95f02")
		if ratio < MID_AT: return Color("e8a33a")
		return Color("3b8bd9")
	if color_mode == "blue_yellow":
		if poisoned: return Color("7570b3")
		if ratio < LOW_AT: return Color("d6336c")
		if ratio < MID_AT: return Color("e6ab02")
		return Color("1f9e89")
	if poisoned: return HP_POISON
	if ratio < LOW_AT: return HP_LOW
	if ratio < MID_AT: return HP_MID
	return HP_HIGH


## 体力条分几段刻度：按最大体力，每 25 点一段，最少 4 段、最多 10 段。
static func segments(hp_max: float) -> int:
	return clampi(roundi(hp_max / 25.0), 4, 10)


## 各部分的位置（左边那块的坐标；右边那块绘制时左右镜像）。
static func geo(view: Vector2, i: int) -> Dictionary:
	var k := clampf(view.y / 720.0, 0.7, 1.6)
	var R := MEDAL_R * k
	var c := Vector2(10.0 * k + R + 8.0 * k, 8.0 * k + R + 8.0 * k)
	var right := 10.0 * k + WIDTH * k
	var tag := Rect2(c.x + R * 0.5, 12.0 * k, right - (c.x + R * 0.5), 94.0 * k)
	var x0 := c.x + R + 16.0 * k
	var x1 := right - 16.0 * k
	var hp := Rect2(x0 + 20.0 * k, tag.position.y + 34.0 * k, x1 - x0 - 20.0 * k, HP_BAR_H * k)
	var en := Rect2(x0 + 20.0 * k, hp.end.y + 4.0 * k, (x1 - x0 - 20.0 * k) * 0.66, EN_BAR_H * k)
	var icon := 32.0 * k
	var status := Vector2(x0, tag.end.y - 4.0 * k)
	var bounds := Rect2(4.0 * k, 4.0 * k, right - 4.0 * k, status.y + icon)
	if i == 1: bounds.position.x = view.x - bounds.end.x
	return {"k": k, "R": R, "c": c, "tag": tag, "x0": x0, "x1": x1, "hp": hp, "en": en, "status": status, "icon": icon, "bounds": bounds}


## 整块在画面上占的范围（含下面那排状态图标）。
static func rect(view: Vector2, i: int) -> Rect2:
	return geo(view, i).bounds


func reset() -> void:
	_st.clear()


## 这一边的虫上场：从屏幕外侧滑进来。
func enter(i: int) -> void:
	_st.erase(i)


## 这一边的虫离场：滑出去，滑完不再画。
func leave(i: int) -> void:
	if _st.has(i) and not _st[i].get("gone", false): _st[i]["leaving"] = true


## 不带动画直接对齐到现在的数值：回放开始、放完时体力会整截跳回去，那不是掉血回血，不放白条和亮绿。
func settle(i: int) -> void:
	if _st.has(i): _st[i]["snap"] = true


func shown(i: int) -> bool:
	return _st.has(i) and not _st[i].get("gone", false)


## 测试、截图用：这一块现在的动画状态。
func state_of(i: int) -> Dictionary:
	return _st.get(i, {})


## 离场的那一块接着画完滑出去的动画（这一边已经没有虫、调用方不再画它的时候）。
func draw_leaving(ci: CanvasItem, font: Font, view: Vector2, now: float, drawn: Array = []) -> void:
	for i in _st.keys():
		if i in drawn or not _st[i].get("leaving", false) or _st[i].get("gone", false): continue
		draw(ci, font, view, i, _st[i].get("info", {}), now)


## 低血量时一亮一暗的程度（0～1）：三成以下才有；“减少闪烁”“减少动态效果”打开时一直是 0，只变色不闪。
static func low_pulse(ratio: float, beat: float, quiet: bool) -> float:
	if quiet or ratio <= 0.0 or ratio >= LOW_AT: return 0.0
	return 0.5 + 0.5 * sin(beat * TAU * 1.5)


## 推进这一块的动画状态（进出场、挨打晃、掉血那一截、回血、数值缓动、倒下、状态图标什么时候出现的），返回状态。
## 只算不画；draw 每次先调它。info 见 draw。
func tick(view: Vector2, i: int, info: Dictionary, now: float, mouse: Vector2 = Vector2(-1e6, -1e6)) -> Dictionary:
	var hp_max := maxf(float(info.get("hp_max", 1.0)), 0.01)
	var hp_ratio := clampf(float(info.get("hp", 0.0)) / hp_max, 0.0, 1.0)
	var en_ratio := clampf(float(info.get("energy", 0.0)), 0.0, 1.0)
	var calm: bool = UiMotion.reduced
	var st: Dictionary = _st.get(i, {})
	if not _st.has(i):
		st = {"slide": 1.0 if calm else 0.0, "hover": 0.0, "shake": 0.0, "hp": hp_ratio, "trail": hp_ratio, "hold": 0.0, "last_hp": hp_ratio,
			"heal_from": hp_ratio, "heal": 0.0, "en": en_ratio, "en_trail": en_ratio, "en_hold": 0.0, "last_en": en_ratio, "beat": 0.0, "down": 0.0,
			"seen": {}, "at": now, "leaving": false, "gone": false}
	if st.get("gone", false): return st
	var dt := clampf(now - float(st.at), 0.0, 0.1)
	st.at = now
	var leaving: bool = st.get("leaving", false)
	if not leaving: st["info"] = info
	# 进出场。
	if leaving:
		st.slide = 0.0 if calm else maxf(0.0, float(st.slide) - dt / SLIDE_OUT)
		if float(st.slide) <= 0.0:
			st.gone = true; _st[i] = st
			return st
	else: st.slide = 1.0 if calm else minf(1.0, float(st.slide) + dt / SLIDE_IN)
	var over: bool = (geo(view, i).bounds as Rect2).has_point(mouse) or force_hover == i
	st.hover = move_toward(float(st.hover), 1.0 if over and not calm else 0.0, dt * 6.0)
	if st.get("snap", false):
		st.erase("snap")
		st.hp = hp_ratio; st.trail = hp_ratio; st.last_hp = hp_ratio; st.heal = 0.0; st.hold = 0.0
		st.en = en_ratio; st.en_trail = en_ratio; st.last_en = en_ratio
	# 体力：挨打晃一下；掉下去的那一截先留着再缩；涨上来的那一截先亮绿。
	if hp_ratio < float(st.last_hp) - 0.002:
		st.shake = 0.0 if calm else 0.32
		st.hold = HOLD
		st.heal = 0.0
	elif hp_ratio > float(st.last_hp) + 0.002:
		if float(st.heal) <= 0.0: st.heal_from = float(st.hp)
		st.heal = 0.7
	st.last_hp = hp_ratio
	st.shake = maxf(0.0, float(st.shake) - dt)
	st.heal = maxf(0.0, float(st.heal) - dt)
	st.hp = hp_ratio if calm else lerpf(float(st.hp), hp_ratio, 1.0 - exp(-dt * 18.0))
	if absf(float(st.hp) - hp_ratio) < 0.001: st.hp = hp_ratio
	if float(st.trail) < float(st.hp): st.trail = float(st.hp)
	elif float(st.hold) > 0.0: st.hold = maxf(0.0, float(st.hold) - dt)
	else: st.trail = move_toward(float(st.trail), float(st.hp), dt * maxf(0.12, (float(st.trail) - float(st.hp)) * 2.6))
	if en_ratio < float(st.last_en) - 0.002: st.en_hold = 0.3
	st.last_en = en_ratio
	st.en = en_ratio if calm else lerpf(float(st.en), en_ratio, 1.0 - exp(-dt * 14.0))
	if float(st.en_trail) < float(st.en): st.en_trail = float(st.en)
	elif float(st.en_hold) > 0.0: st.en_hold = maxf(0.0, float(st.en_hold) - dt)
	else: st.en_trail = move_toward(float(st.en_trail), float(st.en), dt * 0.7)
	st.beat = float(st.beat) + dt
	var dead: bool = float(info.get("hp", 0.0)) <= 0.0 and info.get("fallen", true)
	st.down = (1.0 if dead else 0.0) if calm else move_toward(float(st.down), 1.0 if dead else 0.0, dt / DOWN_TIME)
	# 打法小签：打法变了（换打法、对方的打法露出来）翻一下，旧的翻走、新的翻出来。
	if info.has("tactic"):
		var tac: Dictionary = info.tactic
		if not st.has("tac_id"):
			st["tac_id"] = str(tac.get("id", "")); st["tac_name"] = str(tac.get("name", "")); st["tac_flip"] = 1.0
		elif str(tac.get("id", "")) != str(st.tac_id):
			st["tac_prev"] = str(st.tac_id); st["tac_prev_name"] = str(st.tac_name)
			st.tac_id = str(tac.get("id", "")); st.tac_name = str(tac.get("name", ""))
			st.tac_flip = 1.0 if calm else 0.0
		else: st.tac_name = str(tac.get("name", ""))
		st.tac_flip = minf(1.0, float(st.tac_flip) + dt / TACTIC_FLIP)
	# 状态图标：新出现的记下时刻（弹一下用），没了的忘掉（再出现再弹）。
	var seen: Dictionary = st.seen
	var live := {}
	for item in info.get("statuses", []):
		var kind := str(item.get("kind", ""))
		if not STATUS_ICON.has(kind) or dead: continue
		live[kind] = true
		if not seen.has(kind): seen[kind] = now
	for kind in seen.keys():
		if not live.has(kind): seen.erase(kind)
	_st[i] = st
	return st


## 画一块。info：{id, name, nick 玩家取的名字, tactic {id, name} 现在的打法（不给就不画打法小签）, level, size 体型档, badges, family, element, hp, hp_max, energy 比例, statuses, face 头像贴图, quiet 减少闪烁,
## hp_text 体力条上写的字（不给写“当前/最大”）}。
func draw(ci: CanvasItem, font: Font, view: Vector2, i: int, info: Dictionary, now: float, mouse: Vector2 = Vector2(-1e6, -1e6)) -> void:
	var st := tick(view, i, info, now, mouse)
	if st.get("gone", false): return
	var g := geo(view, i)
	var k: float = g.k
	var R: float = g.R
	var hp_max := maxf(float(info.get("hp_max", 1.0)), 0.01)
	var hp_ratio := clampf(float(info.get("hp", 0.0)) / hp_max, 0.0, 1.0)
	var en_ratio := clampf(float(info.get("energy", 0.0)), 0.0, 1.0)
	var calm: bool = UiMotion.reduced
	var leaving: bool = st.get("leaving", false)
	var dead: bool = float(info.get("hp", 0.0)) <= 0.0 and info.get("fallen", true)
	# 整块的变换：以圆章圆心为原点；右边那块左右镜像（mx 把左边的横坐标换成这一块的）。
	var mirror := 1.0 if i == 0 else -1.0
	var slide := _back_out(float(st.slide)) if not leaving else float(st.slide) * float(st.slide)
	var down := float(st.down)
	var c: Vector2 = g.c
	var off := Vector2(-(1.0 - slide) * (WIDTH + 40.0) * k + sin(float(st.shake) * 70.0) * 5.0 * k * (float(st.shake) / 0.32), down * 7.0 * k)
	var centre := Vector2(c.x + off.x if i == 0 else view.x - c.x - off.x, c.y + off.y)
	var grow := 1.0 + 0.03 * float(st.hover)
	var xf := Transform2D(0.035 * down * mirror, Vector2(grow, grow), 0.0, centre)
	ci.draw_set_transform_matrix(xf)
	var grey := Color(1, 1, 1).lerp(Color(0.62, 0.6, 0.6), down)
	var fade := 1.0 - 0.25 * down
	# 以下坐标都相对圆章圆心；lx 是左边那块里的横坐标，w 是这件东西的宽。
	var px := func(lx: float, w: float = 0.0) -> float: return lx - c.x if i == 0 else -(lx - c.x) - w
	var py := func(ly: float) -> float: return ly - c.y
	var tag: Rect2 = g.tag
	# 纸签（压在圆章底下）。
	var paper := art(PLATE_ART + "name_tag.png")
	var tag_l := Rect2(px.call(tag.position.x, tag.size.x), py.call(tag.position.y), tag.size.x, tag.size.y)
	if paper != null: nine(ci, paper, tag_l, [30, 30, 30, 30], 2.2 / k, xf, grey, i == 1)
	else: Icons.name_card(ci, tag_l, xf, grey)
	var x0: float = g.x0
	var x1: float = g.x1
	# 第一行：名字（左）、标记，系别和体型靠纸签外侧那头。
	var chip := 20.0 * k
	var lv := int(info.get("level", 0))
	var sz := int(info.get("size", 0))
	var element := str(info.get("element", ""))
	var row_y: float = tag.position.y + 9.0 * k
	var far := x1
	if sz > 0:
		far -= chip * 2.3
		Badges.draw_size(ci, font, Vector2(px.call(far, chip * 2.3), py.call(row_y)), sz, chip, fade)
		far -= 4.0 * k
	if element != "":
		far -= chip
		Icons.element_badge(ci, Vector2(px.call(far, chip) + chip * 0.5, py.call(row_y) + chip * 0.5), chip * 0.5, element, Fx.element_color(element).darkened(0.25), fade)
		far -= 6.0 * k
	# 玩家取了名字的写名字，后面小字带上虫种名（纸签只有一行的地方，放不下两行）。
	var nick := str(info.get("nick", ""))
	var species_text := BattleText.insect(str(info.get("name", "")))
	var who := nick if nick != "" else species_text
	var room := far - x0
	var fs := int(21.0 * k)
	while fs > int(13.0 * k) and font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room: fs -= 1
	var name_w := minf(room, font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var name_at := Vector2(px.call(x0, name_w), py.call(row_y) + 17.0 * k)
	ci.draw_string_outline(font, name_at, who, HORIZONTAL_ALIGNMENT_LEFT, room, fs, maxi(2, int(3.0 * k)), Color(1.0, 0.98, 0.9, fade))
	ci.draw_string(font, name_at, who, HORIZONTAL_ALIGNMENT_LEFT, room, fs, Color(INK, fade))
	if nick != "":
		var kfs := int(13.0 * k)
		var kind_w := minf(room - name_w - 6.0 * k, font.get_string_size(species_text, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs).x)
		if kind_w >= 24.0 * k:
			ci.draw_string(font, Vector2(px.call(x0 + name_w + 6.0 * k, kind_w), py.call(row_y) + 17.0 * k), species_text, HORIZONTAL_ALIGNMENT_LEFT, kind_w, kfs, Color(INK.lightened(0.28), fade))
			name_w += kind_w + 6.0 * k
	var badges: Array = info.get("badges", [])
	var mark_h := 17.0 * k
	var marks_room := room - name_w - 6.0 * k
	var fit := mini(badges.size(), int(floor(maxf(0.0, marks_room) / (mark_h * 1.18))))
	if fit > 0:
		var part := badges.slice(0, fit)
		var marks_w := Badges.width(part, mark_h)
		Badges.draw(ci, font, Vector2(px.call(x0 + name_w + 6.0 * k, marks_w), py.call(row_y) + 2.0 * k), part, mark_h, fade)
	# 第二行：体力条。
	var poisoned := false
	var list: Array = info.get("statuses", [])
	for s in list:
		if str(s.get("kind", "")) == "poison": poisoned = true
	var quiet: bool = calm or info.get("quiet", false)
	var low := hp_ratio > 0.0 and hp_ratio < LOW_AT
	var pulse := low_pulse(hp_ratio, float(st.beat), quiet)
	var color_mode := str(info.get("color_mode", "normal"))
	var hp_col := hp_color(hp_ratio, poisoned, color_mode).lerp(Color(1.0, 0.86, 0.7), 0.42 * pulse)
	var hp_r: Rect2 = g.hp
	var hp_l := Rect2(px.call(hp_r.position.x, hp_r.size.x), py.call(hp_r.position.y), hp_r.size.x, hp_r.size.y)
	var heal_from := float(st.heal_from) if float(st.heal) > 0.0 else -1.0
	var inner := gauge(ci, xf, hp_l, mirror, float(st.hp), float(st.trail), hp_col, grey, heal_from, clampf(float(st.heal) / 0.7, 0.0, 1.0), segments(hp_max))
	if low and not quiet: ci.draw_style_box(_pill_box(Color(1.0, 0.3, 0.2, 0.0), Color(1.0, 0.35, 0.25, 0.55 * pulse), maxf(2.0, 2.5 * k)), hp_l.grow(1.5 * k))
	if low and color_mode != "normal" and not dead:
		var warn_x := hp_l.end.x + 4.0 * k if i == 0 else hp_l.position.x - 10.0 * k
		ci.draw_string(font, Vector2(warn_x, hp_l.get_center().y + 5.0 * k), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13.0 * k), Color(hp_col, fade))
	var heart_c := Vector2(px.call(x0, 18.0 * k) + 9.0 * k, hp_l.get_center().y)
	Icons.heart(ci, heart_c, 9.5 * k * (1.0 + 0.28 * pulse + 0.35 * clampf(float(st.heal) / 0.7, 0.0, 1.0)), Color("c8463a"), fade)
	if poisoned and not dead:
		var bubble := art(FX_ART + "status_poison.png")
		if bubble != null:
			var tip_x := inner.position.x + inner.size.x * float(st.hp) if i == 0 else inner.end.x - inner.size.x * float(st.hp)
			var bob := 0.0 if calm else fmod(float(st.beat) * 0.9, 1.0)
			var bs := 15.0 * k
			ci.draw_texture_rect_region(bubble, Rect2(Vector2(tip_x - bs * 0.5, inner.position.y - bs * (0.2 + 0.5 * bob)), Vector2(bs, bs)), _frame(bubble, 2), Color(1, 1, 1, fade * (1.0 - bob * 0.7)))
	# 体力数字：当前 / 最大，写在条里靠外侧。
	var num := str(info.get("hp_text", "")) # 派虫画面台上那只只知道比例，写百分数
	if num == "": num = "%d/%d" % [ceili(maxf(0.0, float(info.get("hp", 0.0)))), ceili(hp_max)]
	var nfs := int(14.0 * k)
	var num_w := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
	var num_at := Vector2(inner.end.x - num_w - 6.0 * k if i == 0 else inner.position.x + 6.0 * k, inner.get_center().y + nfs * 0.36)
	ci.draw_string_outline(font, num_at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, maxi(3, int(4.0 * k)), Color(0.12, 0.08, 0.06, 0.9 * fade))
	ci.draw_string(font, num_at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(1, 1, 1, fade))
	# 第三行：精力条。
	var en_r: Rect2 = g.en
	var en_l := Rect2(px.call(en_r.position.x, en_r.size.x), py.call(en_r.position.y), en_r.size.x, en_r.size.y)
	gauge(ci, xf, en_l, mirror, float(st.en), float(st.en_trail), ENERGY if en_ratio >= 0.2 else ENERGY_LOW, grey, -1.0, 0.0, 0, true)
	Icons.bolt(ci, Vector2(px.call(x0, 18.0 * k) + 9.0 * k, en_l.get_center().y), 8.0 * k, Color("7fa02a"), fade)
	# 打法小签（精力条外侧那头的空位）：图标加名字，一直看得见现在用的是哪种打法；换打法时旧的翻走、新的翻出来，闪一圈金光。
	if info.has("tactic") and st.has("tac_id"):
		var flip := float(st.get("tac_flip", 1.0))
		var old_face := flip < 0.5 and st.has("tac_prev")
		var tac_id := str(st.tac_prev) if old_face else str(st.tac_id)
		var tac_name := str(st.tac_prev_name) if old_face else str(st.tac_name)
		var squash := absf(cos(flip * PI)) if flip < 1.0 else 1.0
		var ic := 22.0 * k
		var tfs := int(14.0 * k)
		var slot_x0: float = en_r.end.x + 8.0 * k
		var slot_w := x1 - slot_x0
		var text_room := slot_w - ic - 4.0 * k
		var text_w := minf(text_room, font.get_string_size(tac_name, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x)
		var whole := ic + 4.0 * k + text_w
		var left := slot_x0 + (slot_w - whole) # 靠纸签外侧那头排
		var mid := Vector2(px.call(left, whole) + whole * 0.5, en_l.get_center().y)
		ci.draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(1.0, maxf(0.05, squash)), 0.0, mid))
		var icon_x := -whole * 0.5 if i == 0 else whole * 0.5 - ic
		var text_x := -whole * 0.5 + ic + 4.0 * k if i == 0 else -whole * 0.5
		var icon_tex := tactic_texture(tac_id)
		if icon_tex != null: ci.draw_texture_rect(icon_tex, Rect2(icon_x, -ic * 0.5, ic, ic), false, Color(1, 1, 1, fade))
		ci.draw_string(font, Vector2(text_x, tfs * 0.36), tac_name, HORIZONTAL_ALIGNMENT_LEFT, text_room, tfs, Color(INK, fade))
		ci.draw_set_transform_matrix(xf)
		if flip < 1.0: ci.draw_arc(mid + Vector2((icon_x + ic * 0.5), 0.0), ic * (0.6 + 0.5 * flip), 0.0, TAU, 24, Color(Color("ffd866"), 0.9 * (1.0 - flip)), 2.5 * k, true)
	# 纸签下沿挂一排状态图标。
	var seen: Dictionary = st.seen
	var icon: float = g.icon
	var at: Vector2 = g.status
	var n := 0
	for s in list:
		var kind := str(s.get("kind", ""))
		if not seen.has(kind): continue
		var age := now - float(seen[kind])
		var pop := 1.0 if calm or age >= POP else _back_out(age / POP) * 1.0 + 0.45 * sin(clampf(age / POP, 0.0, 1.0) * PI)
		var ic := Vector2(px.call(at.x + n * (icon + 5.0 * k), icon) + icon * 0.5, py.call(at.y) + icon * 0.5)
		_status(ci, font, ic, icon * pop, kind, float(s.get("left", 0.0)), int(s.get("stacks", 1)), k, fade)
		n += 1
	# 圆章：底、头像、框（这一方的颜色）、外圈光（低血红光一亮一暗，鼠标停上去金光）、倒下章；内侧下角类别小章，底下等级牌。
	var glow := Color(0, 0, 0, 0)
	if low and not quiet: glow = Color(LOW_GLOW, 0.35 + 0.55 * pulse)
	elif low: glow = Color(LOW_GLOW, 0.6)
	if float(st.hover) > 0.01: glow = Color(HOVER_GLOW, maxf(glow.a, 0.95 * float(st.hover)))
	medal(ci, xf, Vector2.ZERO, R, k, SIDE[i], info.get("face", null), grey, glow, down)
	var family := str(info.get("family", ""))
	var fam := art(PLATE_ART + "fam_" + family + ".png") if family != "" else null
	if fam != null:
		var fr := 16.0 * k
		ci.draw_texture_rect(fam, Rect2(Vector2(R * 0.74 * mirror, R * 0.7) - Vector2.ONE * fr, Vector2.ONE * fr * 2.0), false, Color(1, 1, 1, fade) * grey)
	if lv > 0:
		var lh := 24.0 * k
		Icons.level(ci, font, Vector2(-lh * 0.8 - R * 0.42 * mirror, R - lh * 0.5), lv, lh, fade)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## 一个状态图标：圆贴纸，右下角剩余秒数，左上角叠了几层。
func _status(ci: CanvasItem, font: Font, c: Vector2, size: float, kind: String, left: float, stacks: int, k: float, alpha: float) -> void:
	var icon := art(ICON_ART + str(STATUS_ICON[kind]) + ".png")
	if icon == null: return
	ci.draw_texture_rect(icon, Rect2(c - Vector2.ONE * size * 0.5, Vector2.ONE * size), false, Color(1, 1, 1, alpha))
	var fs := maxi(8, int(12.0 * k))
	if left > 0.05:
		var t := str(ceili(left))
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := c + Vector2(size * 0.5 - w + 1.0 * k, size * 0.5)
		ci.draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, int(4.0 * k)), Color(0.12, 0.08, 0.06, 0.92 * alpha))
		ci.draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, alpha))
	if stacks >= 2:
		var t2 := "×%d" % stacks
		var at2 := c + Vector2(-size * 0.5 - 1.0 * k, -size * 0.5 + fs * 0.8)
		ci.draw_string_outline(font, at2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, int(4.0 * k)), Color(0.12, 0.08, 0.06, 0.92 * alpha))
		ci.draw_string(font, at2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.93, 0.6, alpha))


## 打法图标的贴图；没有这种打法或缺图返回 null。按钮上、打法签上也用它。
static func tactic_texture(id: String) -> Texture2D:
	return art(ICON_ART + str(TACTIC_ICON[id]) + ".png") if TACTIC_ICON.has(id) else null


## 圆章（状态栏、派虫的虫卡、派虫时还空着的那一格共用）：底盘、头像、框（染成这一方的颜色）。
## base 是画布现在的变换（盖章时要在它上面再转一下）；tint 整个乘的颜色（倒下变灰）；
## glow 外圈光的颜色（透明就不画）；down 倒下的程度：头像变灰，1 的时候盖一枚倒下章（先大后小落下来）。
static func medal(ci: CanvasItem, base: Transform2D, c: Vector2, R: float, k: float, side: Color, face: Texture2D,
		tint: Color = Color.WHITE, glow: Color = Color(0, 0, 0, 0), down: float = 0.0) -> void:
	var outer := R + 9.0 * k # 框的外沿；三张图里框的外沿正好是图宽的一半
	var s := outer * 2.0 / 256.0
	var box := Rect2(c - MEDAL_AT * s, Vector2(256.0, 256.0) * s)
	if glow.a > 0.0:
		var ring := art(PLATE_ART + "medal_glow.png")
		if ring != null: ci.draw_texture_rect(ring, box, false, glow)
	var plate := art(PLATE_ART + "medal_base.png")
	if plate != null: ci.draw_texture_rect(plate, box, false, tint)
	if face != null: ci.draw_texture_rect(face, Rect2(c - Vector2.ONE * R * 0.97, Vector2.ONE * R * 1.94), false, Color(1, 1, 1).lerp(Color(0.5, 0.5, 0.5), down))
	var frame := art(PLATE_ART + "medal_frame.png")
	if frame != null: ci.draw_texture_rect(frame, box, false, side.lightened(0.3) * tint)
	if down > 0.5:
		var stamp := art(PLATE_ART + "stamp_down.png")
		if stamp != null:
			var u := clampf((down - 0.5) / 0.5, 0.0, 1.0)
			var grow := 1.0 + 0.8 * (1.0 - u) * (1.0 - u)
			var ss := R * 1.55 * grow
			ci.draw_set_transform_matrix(base * Transform2D(-0.22, c))
			ci.draw_texture_rect(stamp, Rect2(-Vector2.ONE * ss * 0.5, Vector2.ONE * ss), false, Color(1, 1, 1, minf(1.0, u * 1.6)))
			ci.draw_set_transform_matrix(base)


static func _frame(sheet: Texture2D, index: int) -> Rect2:
	var w := float(sheet.get_width()) / STATUS_FRAMES
	return Rect2(w * clampi(index, 0, STATUS_FRAMES - 1), 0.0, w, float(sheet.get_height()))


static func _back_out(t: float) -> float:
	var u := clampf(t, 0.0, 1.0) - 1.0
	return 1.0 + 2.2 * u * u * u + 1.2 * u * u


static func _pill_box(fill: Color, border: Color = Color(0, 0, 0, 0), border_w: float = 0.0) -> StyleBoxFlat:
	if _pill == null:
		_pill = StyleBoxFlat.new(); _pill.anti_aliasing = true
	_pill.bg_color = fill
	_pill.border_color = border
	_pill.set_border_width_all(int(round(border_w)))
	_pill.set_corner_radius_all(64)
	_pill.draw_center = fill.a > 0.0
	return _pill


## 九宫格贴图：k 是一个画布像素对几个贴图像素；flip 左右镜像着画。画完把画布变换放回 base。
static func nine(ci: CanvasItem, tex: Texture2D, r: Rect2, margins: Array, k: float, base: Transform2D, tint: Color = Color.WHITE, flip: bool = false) -> void:
	var rid := ci.get_canvas_item()
	var squeeze := minf(1.0, minf(r.size.x * k / maxf(1.0, float(margins[0] + margins[2])), r.size.y * k / maxf(1.0, float(margins[1] + margins[3]))))
	var kk := k / squeeze if squeeze < 1.0 else k
	var local := Transform2D(Vector2((-1.0 if flip else 1.0) / kk, 0.0), Vector2(0.0, 1.0 / kk), Vector2(r.end.x if flip else r.position.x, r.position.y))
	RenderingServer.canvas_item_add_set_transform(rid, base * local)
	RenderingServer.canvas_item_add_nine_patch(rid, Rect2(Vector2.ZERO, r.size * kk), Rect2(Vector2.ZERO, tex.get_size()), tex.get_rid(),
		Vector2(margins[0], margins[1]), Vector2(margins[2], margins[3]), RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, tint)
	RenderingServer.canvas_item_add_set_transform(rid, base)


## 一根条：框和深色槽（slim 是精力条那张矮的）、白的掉血那一截、亮绿的回血那一截、填充、高光、分段刻度。
## dir 是 1 从左往右填、-1 从右往左填；返回框里能填的那块矩形。
static func gauge(ci: CanvasItem, base: Transform2D, r: Rect2, dir: float, ratio: float, trail: float, col: Color, tint: Color = Color.WHITE,
		heal_from: float = -1.0, heal_k: float = 0.0, marks: int = 0, slim: bool = false) -> Rect2:
	var spec: Array = EN_BAR if slim else HP_BAR
	var frame := art(PLATE_ART + str(spec[0]) + ".png")
	var tex_k := float(frame.get_height() if frame != null else (48 if slim else 72)) / maxf(1.0, r.size.y)
	if frame != null: nine(ci, frame, r, spec[1], tex_k, base, tint)
	var inset: Vector2 = spec[2]
	var inner := r.grow_individual(-inset.x / tex_k, -inset.y / tex_k, -inset.x / tex_k, -inset.y / tex_k)
	return fill(ci, inner, dir, ratio, trail, col, tint, heal_from, heal_k, marks)


## 只画填充（槽是别人画好的，比如虫卡上的细凹槽）：白的掉血那一截、亮绿的回血那一截、填充、高光、分段刻度。返回 inner。
static func fill(ci: CanvasItem, inner: Rect2, dir: float, ratio: float, trail: float, col: Color, tint: Color = Color.WHITE,
		heal_from: float = -1.0, heal_k: float = 0.0, marks: int = 0) -> Rect2:
	var part := func(from: float, to: float) -> Rect2:
		var a := clampf(from, 0.0, 1.0) * inner.size.x
		var b := clampf(to, 0.0, 1.0) * inner.size.x
		return Rect2(inner.position.x + a, inner.position.y, b - a, inner.size.y) if dir > 0.0 else Rect2(inner.end.x - b, inner.position.y, b - a, inner.size.y)
	if trail > ratio + 0.002: ci.draw_style_box(_pill_box(LOST * tint), part.call(0.0, trail))
	if ratio > 0.002:
		ci.draw_style_box(_pill_box(col * tint), part.call(0.0, ratio))
		var top: Rect2 = part.call(0.0, ratio)
		if top.size.x > inner.size.y:
			ci.draw_style_box(_pill_box(Color(1, 1, 1, 0.3)), Rect2(top.position + Vector2(inner.size.y * 0.3, inner.size.y * 0.14), Vector2(top.size.x - inner.size.y * 0.6, inner.size.y * 0.26)))
			ci.draw_style_box(_pill_box(Color(0, 0, 0, 0.14)), Rect2(top.position + Vector2(inner.size.y * 0.3, inner.size.y * 0.7), Vector2(top.size.x - inner.size.y * 0.6, inner.size.y * 0.2)))
	if heal_from >= 0.0 and heal_k > 0.0 and ratio > heal_from + 0.002:
		var gained: Rect2 = part.call(heal_from, ratio)
		ci.draw_rect(gained.grow_individual(0.0, -inner.size.y * 0.08, 0.0, -inner.size.y * 0.08), Color(HEAL, 0.85 * heal_k))
	for m in range(1, marks):
		var x := inner.position.x + inner.size.x * float(m) / marks
		ci.draw_line(Vector2(x, inner.position.y + inner.size.y * 0.12), Vector2(x, inner.end.y - inner.size.y * 0.12), Color(0.1, 0.06, 0.04, 0.42), maxf(1.0, inner.size.y * 0.09))
	return inner
