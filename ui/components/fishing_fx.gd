extends RefCounted
## 钓鱼特效序列帧（2026-11-11 钓鱼打磨）：地图上的钓鱼画面（ui/clear_farm/fishing_view.gd）和钓鱼小游戏（activity_canvas.gd）共用。
## 正式图放 assets/minigames/fishing/fx/<编号>.png（art_work/fishing_20261111 出图后切），一条 6 帧横排，fx.json 记 {编号: {frames, size, anchor}}；
## 编号：plop 浮漂落水、ripple 水面涟漪、nibble 试探小涟漪、bite 咬钩大水花、thrash 挣扎溅水、burst 出水水花、sparkle 举鱼闪光、sparkle_rare 稀有闪光、drops 水珠甩落。
## 没有正式图时水花先借斗虫的蓝色液体序列帧（BORROW），涟漪、闪光由调用方用程序画（has() 为 false）。
## 2026-11-14 钓鱼手感第三轮（docs/gameplay/钓鱼手感方案.md 4.2）换新图（art_work/fishing_feel_20261114/）：帧数一律照 fx.json；
## 新图的水画成中性水白带一点青绿暗部，按水的种类染色（TINTS，乘上去）；水珠是程序发射的小颗粒（emit_drops、step_drops、draw_drops，
## 图是 drop_<大小>.png 横排的 3 个形状）。地图那套按显示大小预先缩好（4 源像素 = 1 世界单位），全屏那套是显示大小的 2 倍，画多宽用 native_width()。

const DIR := "res://assets/minigames/fishing/fx/"
const BLUE := "res://assets/minigames/battle/fx/"
const BORROW := {"plop": "burst", "bite": "burst", "burst": "burst", "thrash": "fling", "drops": "bits"}
## 各处的水把中性水白染成什么颜色（乘上去，暂定）：取各处全屏背景水面的颜色往白里调两成多——池塘青绿、湖和河青蓝、海蓝、温泉乳白、地下河暗青。
const TINTS := {
	"pond": Color(0.80, 0.97, 0.94),
	"lake": Color(0.78, 0.94, 0.99),
	"river": Color(0.80, 0.95, 1.0),
	"stream": Color(0.84, 0.97, 1.0),
	"sea": Color(0.74, 0.90, 1.0),
	"onsen": Color(0.97, 0.99, 0.95),
	"cave": Color(0.60, 0.78, 0.86),
}
static var _cache := {}
static var _json_cache := {}


## 这处水的染色（没有登记的按池塘）。
static func tint(kind: String) -> Color:
	return TINTS.get(kind, TINTS.pond)


## 这一条有几帧（照 fx.json；没有图为 0）。
static func frames(name: String) -> int:
	var d := _load(name)
	return 0 if d.is_empty() else int(d.meta.get("frames", 6))


## 一帧画布按原大画多宽：地图 px_per_unit = 4（4 源像素一个世界单位），全屏 2（全屏那套按显示大小的 2 倍出图）。没有图为 0。
static func native_width(name: String, px_per_unit: float) -> float:
	var d := _load(name)
	return 0.0 if d.is_empty() else float(d.meta.size[0]) / maxf(0.001, px_per_unit)


static func _json(path: String) -> Dictionary:
	if not _json_cache.has(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_json_cache[path] = parsed if parsed is Dictionary else {}
	return _json_cache[path]


static func _load(name: String) -> Dictionary:
	if _cache.has(name): return _cache[name]
	var out := {}
	var meta: Dictionary = _json(DIR + "fx.json").get(name, {})
	if not meta.is_empty() and ResourceLoader.exists(DIR + name + ".png"):
		out = {"tex": load(DIR + name + ".png"), "meta": meta, "own": true}
	elif BORROW.has(name):
		var row: String = BORROW[name]
		var m: Dictionary = _json(BLUE + "splash.json").get("blue", {}).get(row, {})
		if not m.is_empty() and ResourceLoader.exists(BLUE + "splash_blue_%s.png" % row):
			out = {"tex": load(BLUE + "splash_blue_%s.png" % row), "meta": m, "own": false}
	_cache[name] = out
	return out


## 这个特效有没有序列帧（正式图或借来的水滴）。
static func has(name: String) -> bool:
	return not _load(name).is_empty()


## 有没有这个特效自己的正式图（不是借来的水滴）。
static func own(name: String) -> bool:
	return bool(_load(name).get("own", false))


## 鱼线贴图（2026-11-12 用户：鱼线不要程序画的像素线）：沿着折线一段段贴画好的线 ui/line_<kind>.png（slack 平常、taut 绷紧、danger 快断，
## 左右接得上，art_work/fishing_minigame_20261112/cut_fm4.py 切），width 是线宽。没有图返回 false，调用方不画。
static func line_texture(kind: String) -> Texture2D:
	var key := "line_" + kind
	if not _cache.has(key):
		var path := "res://assets/minigames/fishing/ui/%s.png" % key
		_cache[key] = {"tex": load(path) if ResourceLoader.exists(path) else null}
	return _cache[key].tex


## tint：乘上去的颜色（2026-11-15 缠水草快磨断时线发红）。
static func draw_line(ci: CanvasItem, pts: PackedVector2Array, kind: String, width: float, alpha: float = 1.0, tint: Color = Color.WHITE) -> bool:
	var tex := line_texture(kind)
	if tex == null or pts.size() < 2: return false
	var period := float(tex.get_width()) * width / float(tex.get_height())  # 贴一遍图盖多长
	var c := Color(tint.r, tint.g, tint.b, alpha)
	var col := PackedColorArray([c, c, c, c])
	var u := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var seg := pts[i + 1] - a
		var seg_len := seg.length()
		if seg_len < 0.001: continue
		var n := Vector2(-seg.y, seg.x) / seg_len * width * 0.5
		var done := 0.0
		while done < seg_len - 0.0001:
			var step := minf((1.0 - u) * period, seg_len - done)
			var p0 := a + seg * (done / seg_len)
			var p1 := a + seg * ((done + step) / seg_len)
			var u1 := u + step / period
			# 四点直接画（draw_primitive 不做三角化；线很细时 draw_polygon 会把小四边形判成退化报错）
			if step > 0.05: ci.draw_primitive(PackedVector2Array([p0 - n, p1 - n, p1 + n, p0 + n]), col, PackedVector2Array([Vector2(u, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u, 1)]), tex)
			done += step
			u = 0.0 if u1 >= 0.9999 else u1
	return true


## 画 progress（0～1）那一帧：at 是锚点（水花底部中心、甩出的起点），width 画多宽，flip 左右翻，squash 竖向压扁（四分之三俯视的水面），
## tint 染色（乘上去，TINTS），rot 绕锚点转（尾迹、V 纹顺着鱼游的方向）。
static func draw(ci: CanvasItem, name: String, at: Vector2, width: float, progress: float, flip: bool = false, alpha: float = 1.0, squash: float = 1.0, tint: Color = Color.WHITE, rot: float = 0.0) -> bool:
	var d := _load(name)
	if d.is_empty(): return false
	var m: Dictionary = d.meta
	var fw := float(m.size[0])
	var fh := float(m.size[1])
	var n := int(m.get("frames", 6))
	var f := clampi(int(progress * n), 0, n - 1)
	var k := width / maxf(1.0, fw)
	ci.draw_set_transform(at, rot, Vector2(k * (-1.0 if flip else 1.0), k * squash))
	ci.draw_texture_rect_region(d.tex, Rect2(-Vector2(float(m.anchor[0]), float(m.anchor[1])), Vector2(fw, fh)), Rect2(f * fw, 0, fw, fh), Color(tint.r, tint.g, tint.b, alpha * tint.a))
	ci.draw_set_transform(Vector2.ZERO)
	return true


## 程序发射的水珠（方案 4.2）：带重力、往随机方向飞，每次都不一样。一颗是 {p 底下水面上的位置, h 离水面多高, v 水面上的速度,
## vh 往上的速度, g 重力, size 用哪种大小的图, shape 第几个形状, rot, spin, age}；四分之三俯视，画在 p 往上 h 的地方，落回水面（h 回到 0）就没了。
## opts：n 几颗、sizes 挑哪几种大小（drop_<大小>）、up [最低, 最高] 往上蹦多高、side 往旁边飞多快（每秒）、depth 前后方向压扁成几成、
## bias 整片往哪边偏（每秒）、gravity 重力（每秒²）、spread 从多大一片水里冒出来、scale 图画多大（全屏远处的鱼缩小）。
## 单位跟调用方的坐标走（地图世界单位、全屏界面像素）。
static func emit_drops(list: Array, rng: RandomNumberGenerator, at: Vector2, opts: Dictionary) -> void:
	var g := float(opts.get("gravity", 200.0))
	var scale_by := float(opts.get("scale", 1.0))
	var up: Array = opts.get("up", [6.0, 10.0])
	var sizes: Array = opts.get("sizes", [6])
	var side := float(opts.get("side", 10.0))
	var depth := float(opts.get("depth", 0.4))
	var bias: Vector2 = opts.get("bias", Vector2.ZERO)
	var spread := float(opts.get("spread", 1.0))
	for i in int(opts.get("n", 4)):
		var a := rng.randf() * TAU
		var height := rng.randf_range(float(up[0]), float(up[1]))
		list.append({"p": at + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.4, 0.4)) * spread, "h": rng.randf_range(0.0, spread * 0.5),
			"v": Vector2(cos(a), sin(a) * depth) * side * rng.randf_range(0.35, 1.0) + bias, "vh": sqrt(2.0 * g * height), "g": g,
			"size": int(sizes[rng.randi() % sizes.size()]), "shape": rng.randi() % 3, "rot": rng.randf_range(-0.5, 0.5), "spin": rng.randf_range(-3.0, 3.0), "age": 0.0, "scale": scale_by})


## 走一步：返回刚落回水面的那几颗（调用方在那儿冒一圈小涟漪），list 里只留还在空中的。
static func step_drops(list: Array, dt: float) -> Array:
	var keep := []
	var landed := []
	for d in list:
		d.age += dt
		d.p += d.v * dt
		d.vh -= d.g * dt
		d.h += d.vh * dt
		d.rot += d.spin * dt
		if d.h <= 0.0 and d.vh < 0.0: landed.append(d)
		else: keep.append(d)
	list.clear()
	list.append_array(keep)
	return landed


## 画水珠：px_per_unit 同 native_width（地图 4、全屏 2），offset 整片挪多少（全屏画面的屏幕晃）。刚冒出来那 0.05 秒淡入。
static func draw_drops(ci: CanvasItem, list: Array, px_per_unit: float, tint: Color = Color.WHITE, offset: Vector2 = Vector2.ZERO) -> void:
	var k := 1.0 / maxf(0.001, px_per_unit)
	for d in list:
		var dd := _load("drop_%d" % int(d.size))
		if dd.is_empty(): continue
		var m: Dictionary = dd.meta
		var fw := float(m.size[0])
		var fh := float(m.size[1])
		var pos: Vector2 = d.p
		var kk := k * float(d.get("scale", 1.0))
		ci.draw_set_transform(pos + offset - Vector2(0.0, float(d.h)), float(d.rot), Vector2(kk, kk))
		ci.draw_texture_rect_region(dd.tex, Rect2(-Vector2(float(m.anchor[0]), float(m.anchor[1])), Vector2(fw, fh)), Rect2(int(d.shape) * fw, 0, fw, fh), Color(tint.r, tint.g, tint.b, clampf(float(d.age) / 0.05, 0.0, 1.0)))
	ci.draw_set_transform(Vector2.ZERO)


## 程序画的水面涟漪：横向扁椭圆一圈圈往外扩（没有 ripple、nibble 正式图时用）。
static func ring(ci: CanvasItem, at: Vector2, radius: float, alpha: float, width: float = 0.8, color: Color = Color(0.92, 0.98, 1.0)) -> void:
	ci.draw_set_transform(at, 0.0, Vector2(1.0, 0.36))
	ci.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, Color(color, alpha), width / 0.36 * 0.5, true)
	ci.draw_set_transform(Vector2.ZERO)


## 程序画的四角星（闪光占位）。
static func star(ci: CanvasItem, at: Vector2, r: float, color: Color, rot: float = 0.0) -> void:
	if r < 0.5 or color.a <= 0.01: return
	var pts := PackedVector2Array()
	for i in 8:
		var a := rot + TAU * i / 8.0
		pts.append(at + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.32))
	ci.draw_colored_polygon(pts, color)
