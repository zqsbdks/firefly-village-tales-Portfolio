@tool
extends Node2D
## 室内的暗边和墙脚影子（2026-11-09，docs/history/室内设计说明.md）：照星露谷屋里的画法，从屋里只看得到墙顶的左右墙、下墙和屋外都是暗色；
## 地板贴着里墙、隔墙、左右墙的地方有一道往里渐淡的影子（落地影子由程序画，美术标准 §5）。只画画面，不管挡路。
## floor：能走的屋里范围（格，左上和大小），wall_top：里墙画到地图外的那一排（格），door：出门那一格，shade_rows：隔墙所在的行（下沿画影子）。

const VOID := Color(0.075, 0.06, 0.055)
const SHADE := Color(0.05, 0.03, 0.02)
const T := 16.0

@export var size := Vector2i(14, 10)
@export var floor := Rect2i(1, 2, 12, 7)
@export var wall_top := -1
@export var door := Vector2i(7, 9)
@export var shade_rows := PackedInt32Array()
@export var partition_gaps := PackedInt32Array()
## 多房间（2026-11-09 新格局）：open 是不画暗的格（每间的地面、后墙墙带、门洞、大门），rooms 是每间的地面（画墙脚影子）；
## open 不空就按格画：其余的格（竖墙、外墙、屋外）全暗。
@export var trim: Texture2D
@export var open: Array[Rect2i] = []
@export var rooms: Array[Rect2i] = []
## 墙线（木板上梁收边）粗细，世界单位；2026-11-22 朝仓家样板加粗到 5.5，其余沿用 3.5。
@export var trim_width := 3.5
## 墙边木作收边件（2026-11-23，照星露谷墙顶收边）：给了目录就改用这套件画墙线——横边贴横梁、竖边贴竖梁（每格半节，两格一节），
## 凸角放外转角、凹角放内转角，一格宽的门洞里不贴梁，两边墙线在门口用端头收住。件按 2 倍整数放大（源 16 像素 → 8 单位粗），像素不糊。
## 目录里要有 beam_h、beam_v、corner_out、corner_in、end_cap 及其 _fh（左右翻）、_fv（上下翻）、_fhv 版本。
@export var trim_kit := ""
const KIT_TH := 8.0
## 画法清单（2026-11-23 卡顿修复）：收边件那套逐格算墙边、转角要几毫秒，读图时每张图还会重画好几次；
## 建图时 bake() 一次把要画的东西录成清单存进场景，运行时 _draw 只照单画（画面不变）。
## 每条：0 暗块 x y w h；1 渐淡影子 x y w h 方向x 方向y 浓度；2 收边件 件号 x y w h 源x 源y 源w 源h。
@export var baked := PackedFloat32Array()
const KIT_NAMES := ["beam_h", "beam_v", "corner_out", "corner_out_fh", "corner_out_fv", "corner_out_fhv",
	"corner_in", "corner_in_fh", "corner_in_fv", "corner_in_fhv", "end_cap", "end_cap_fh", "end_cap_fv", "end_cap_fhv"]
var _rec: PackedFloat32Array
var _recording := false

## 建图时调用：照现在的格局把整套画法录进 baked。
func bake() -> void:
	baked = PackedFloat32Array()
	if open.is_empty() or trim_kit == "": return
	_rec = PackedFloat32Array()
	_recording = true
	_draw_cells()
	_recording = false
	baked = _rec

func _replay() -> void:
	var i := 0
	var n := baked.size()
	while i < n:
		var op := int(baked[i])
		if op == 0:
			draw_rect(Rect2(baked[i + 1], baked[i + 2], baked[i + 3], baked[i + 4]), VOID)
			i += 5
		elif op == 1:
			_fade(Rect2(baked[i + 1], baked[i + 2], baked[i + 3], baked[i + 4]), Vector2(baked[i + 5], baked[i + 6]), baked[i + 7])
			i += 8
		else:
			draw_texture_rect_region(_kit(KIT_NAMES[int(baked[i + 1])]), Rect2(baked[i + 2], baked[i + 3], baked[i + 4], baked[i + 5]),
				Rect2(baked[i + 6], baked[i + 7], baked[i + 8], baked[i + 9]))
			i += 10

func _void(r: Rect2) -> void:
	if _recording: _rec.append_array([0.0, r.position.x, r.position.y, r.size.x, r.size.y])
	else: draw_rect(r, VOID)

func _kit_draw(name: String, r: Rect2, src: Rect2) -> void:
	if _recording: _rec.append_array([2.0, float(KIT_NAMES.find(name)), r.position.x, r.position.y, r.size.x, r.size.y, src.position.x, src.position.y, src.size.x, src.size.y])
	else: draw_texture_rect_region(_kit(name), r, src)


func _draw() -> void:
	if not baked.is_empty():
		_replay()
		return
	if not open.is_empty():
		_draw_cells()
		return
	var big := 4000.0
	var fl := Rect2(Vector2(floor.position) * T, Vector2(floor.size) * T)
	var top := wall_top * T
	# 屋外：里墙（含地图外那一排）和地板以外全暗。
	draw_rect(Rect2(-big, -big, big * 2 + size.x * T, big + top), VOID)
	draw_rect(Rect2(-big, top, big + fl.position.x, big * 2), VOID)
	draw_rect(Rect2(fl.end.x, top, big, big * 2), VOID)
	# 下墙：出门那格露出地板（门口地垫画在上面），左右和它下面暗。
	var dx := door.x * T
	draw_rect(Rect2(fl.position.x, fl.end.y, dx - fl.position.x, big), VOID)
	draw_rect(Rect2(dx + T, fl.end.y, fl.end.x - dx - T, big), VOID)
	draw_rect(Rect2(dx, (door.y + 1) * T, T, big), VOID)
	# 墙脚影子：里墙下沿 7 单位、左右墙 4 单位，往里渐淡。
	_fade(Rect2(fl.position.x, fl.position.y, fl.size.x, 7.0), Vector2.DOWN, 0.30)
	_fade(Rect2(fl.position.x, fl.position.y, 4.0, fl.size.y), Vector2.RIGHT, 0.22)
	_fade(Rect2(fl.end.x - 4.0, fl.position.y, 4.0, fl.size.y), Vector2.LEFT, 0.22)
	for r in shade_rows:
		_fade(Rect2(fl.position.x, (r + 1) * T, fl.size.x, 6.0), Vector2.DOWN, 0.26)


func _draw_cells() -> void:
	var big := 4000.0
	var top := wall_top * T
	_void(Rect2(-big, -big, big * 2 + size.x * T, big + top))
	_void(Rect2(-big, top, big, big * 2))
	_void(Rect2(size.x * T, top, big, big * 2))
	_void(Rect2(0, size.y * T, size.x * T, big))
	# 不画暗的格以外全暗；同一行连着的暗格并成一段画
	for y in range(wall_top, size.y):
		var run := -1
		for x in size.x + 1:
			var c := Vector2i(x, y)
			var dark := x < size.x and not open.any(func(r: Rect2i) -> bool: return r.has_point(c))
			if dark and run < 0: run = x
			elif not dark and run >= 0:
				_void(Rect2(run * T, y * T, (x - run) * T, T))
				run = -1
	if trim_kit != "":
		_draw_kit()
		return
	if trim != null:
		_draw_trim()
		return
	for r in rooms:
		var fl := Rect2(Vector2(r.position) * T, Vector2(r.size) * T)
		_fade(Rect2(fl.position.x, fl.position.y, fl.size.x, 7.0), Vector2.DOWN, 0.30)
		_fade(Rect2(fl.position.x, fl.position.y, 4.0, fl.size.y), Vector2.RIGHT, 0.22)
		_fade(Rect2(fl.end.x - 4.0, fl.position.y, 4.0, fl.size.y), Vector2.LEFT, 0.22)


## 一条渐淡的影子：从 dir 反方向的那条边最浓，往 dir 方向淡到 0。
func _fade(r: Rect2, dir: Vector2, a: float) -> void:
	if _recording:
		_rec.append_array([1.0, r.position.x, r.position.y, r.size.x, r.size.y, dir.x, dir.y, a])
		return
	var c0 := Color(SHADE, a)
	var c1 := Color(SHADE, 0.0)
	var p := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var cols: PackedColorArray
	if dir == Vector2.DOWN:
		cols = PackedColorArray([c0, c0, c1, c1])
	elif dir == Vector2.RIGHT:
		cols = PackedColorArray([c0, c1, c1, c0])
	else:
		cols = PackedColorArray([c1, c0, c0, c1])
	draw_polygon(p, cols)

## 用木板墙带的上梁裁出边框。相邻矩形先并成一间，门洞也在开口集合里。
func _draw_trim() -> void:
	var visible_cells := {}
	var floor_cells := {}
	for r in open:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): visible_cells[Vector2i(x, y)] = true
	for r in rooms:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): floor_cells[Vector2i(x, y)] = true
	for c: Vector2i in floor_cells:
		if not floor_cells.has(c + Vector2i.UP):
			_fade(Rect2(Vector2(c) * T, Vector2(T, 4)), Vector2.DOWN, 0.22)
	for c: Vector2i in visible_cells:
		var center := (Vector2(c) + Vector2(0.5,0.5)) * T
		for side in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			if visible_cells.has(c + side): continue
			var normal := Vector2(side)
			draw_set_transform(center + normal * (T / 2.0), normal.angle() + PI / 2.0)
			draw_texture_rect_region(trim, Rect2(-T/2.0 - 1.0, 0.5 - trim_width, T + 2.0, trim_width), Rect2(0, 0, 64, 14))
	draw_set_transform(Vector2.ZERO)


var _kit_tex := {}   # 收边件贴图要留住引用：_draw 里临时 load 的贴图画完就被释放，渲染时只剩白块


func _kit(name: String) -> Texture2D:
	if not _kit_tex.has(name): _kit_tex[name] = load(trim_kit.path_join(name + ".png"))
	return _kit_tex[name]


## 角件、端头的朝向：基础版是左上，右边左右翻、下边上下翻。
func _piece_name(base: String, right: bool, bottom: bool) -> String:
	var suffix := ""
	if right and bottom: suffix = "_fhv"
	elif right: suffix = "_fh"
	elif bottom: suffix = "_fv"
	return base + suffix


func _draw_kit() -> void:
	var vis := {}
	var floor_cells := {}
	for r in open:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): vis[Vector2i(x, y)] = true
	for r in rooms:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): floor_cells[Vector2i(x, y)] = true
	for c: Vector2i in floor_cells:
		if not floor_cells.has(c + Vector2i.UP):
			_fade(Rect2(Vector2(c) * T, Vector2(T, 4)), Vector2.DOWN, 0.22)
	# 一格宽的门洞：不是地面，左右（或上下）都是墙
	var gap := {}
	for c: Vector2i in vis:
		if floor_cells.has(c): continue
		var lr: bool = not vis.has(c + Vector2i.LEFT) and not vis.has(c + Vector2i.RIGHT)
		var ud: bool = not vis.has(c + Vector2i.UP) and not vis.has(c + Vector2i.DOWN)
		if lr or ud: gap[c] = true
	var th := KIT_TH
	var src := Rect2(0, 0, 0, 0)
	var edge := func(c: Vector2i, side: Vector2i) -> bool:
		return vis.has(c) and not gap.has(c) and not vis.has(c + side)
	var caps := []
	for c: Vector2i in vis:
		if gap.has(c): continue
		var p := Vector2(c) * T
		for side in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if vis.has(c + side): continue
			if side.y != 0:
				var y: float = p.y - th if side == Vector2i.UP else p.y + T
				src = Rect2(float(posmod(c.x, 2)) * 32.0, 0, 32, 16)
				_kit_draw("beam_h", Rect2(p.x, y, T, th), src)
				# 这条横边往左右走到门洞就收：门洞那格的同侧也是墙 → 端头
				for t in [Vector2i.LEFT, Vector2i.RIGHT]:
					if gap.has(c + t): caps.append([Vector2(p.x - th if t == Vector2i.LEFT else p.x + T, y), t == Vector2i.RIGHT, side == Vector2i.DOWN])
			else:
				var x: float = p.x - th if side == Vector2i.LEFT else p.x + T
				src = Rect2(0, float(posmod(c.y, 2)) * 32.0, 16, 32)
				_kit_draw("beam_v", Rect2(x, p.y, th, T), src)
				for t in [Vector2i.UP, Vector2i.DOWN]:
					if gap.has(c + t): caps.append([Vector2(x, p.y - th if t == Vector2i.UP else p.y + T), side == Vector2i.RIGHT, t == Vector2i.DOWN])
	# 上下两间贴着、中间没有一格厚的墙：上面那间的地面下边接着下面那间的后墙墙带，墙带顶上补一段横梁
	for c: Vector2i in floor_cells:
		var below := c + Vector2i.DOWN
		if vis.has(below) and not floor_cells.has(below) and not gap.has(below):
			var p2 := Vector2(c) * T
			_kit_draw("beam_h", Rect2(p2.x, p2.y + T, T, th), Rect2(float(posmod(c.x, 2)) * 32.0, 0, 32, 16))
	# 角：每个格点看四周四格
	var corners := {}
	for c: Vector2i in vis:
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]: corners[c + d] = true
	for q: Vector2i in corners:
		# 格点 q 四周：左上 a、右上 b、左下 l、右下 r（可见且不是门洞才算屋里）
		var inside := func(cell: Vector2i) -> bool: return vis.has(cell) and not gap.has(cell)
		var a: bool = inside.call(q + Vector2i(-1, -1))
		var b: bool = inside.call(q + Vector2i(0, -1))
		var l: bool = inside.call(q + Vector2i(-1, 0))
		var r: bool = inside.call(q + Vector2i(0, 0))
		var n := int(a) + int(b) + int(l) + int(r)
		var o := Vector2(q) * T
		if n == 1:   # 外转角：只有一格在屋里，角件放在它对角那一格的角上
			var right: bool = a or l   # 屋里那格在左边 → 角件在格点右侧
			var bottom: bool = a or b  # 屋里那格在上边 → 角件在格点下侧
			var pos := Vector2(o.x if right else o.x - th, o.y if bottom else o.y - th)
			if gap.has(q + Vector2i(-1 if right else 0, -1 if bottom else 0)): continue
			_kit_draw(_piece_name("corner_out", right, bottom), Rect2(pos, Vector2(th, th)), Rect2(0, 0, 16, 16))
		elif n == 3:   # 内转角：墙那一格的角上
			var wr: bool = not r
			var wl: bool = not l
			var wb: bool = not b
			var right: bool = wr or wb   # 墙在右侧（右上或右下）
			var bottom: bool = wr or wl  # 墙在下侧
			if gap.has(q + Vector2i(0 if right else -1, 0 if bottom else -1)): continue
			var pos := Vector2(o.x if right else o.x - th, o.y if bottom else o.y - th)
			_kit_draw(_piece_name("corner_in", right, bottom), Rect2(pos, Vector2(th, th)), Rect2(0, 0, 16, 16))
	for cap in caps:
		_kit_draw(_piece_name("end_cap", cap[1], cap[2]), Rect2(cap[0], Vector2(th, th)), Rect2(0, 0, 16, 16))
