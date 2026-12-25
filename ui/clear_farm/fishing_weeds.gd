extends RefCounted
## 全屏钓鱼画面左右边上的水草（2026-11-15 钓鱼玩法深化第一版，docs/gameplay/钓鱼玩法深化方案.md 第九节）。
## 引擎（core/fishing_session.gd，bite 5）说哪边有水草（快照 signature.weeds）、从哪儿算进了水草（weed_edge），这里照着画。
## 2026-11-15 换画好的图（art_work/fishing_v1_art_20261115/README.md）：assets/minigames/fishing/weeds/<套>_leaf_<1..8>.png 一片片叶子
## （叶根中点是 root、叶尖朝上）加 <套>_base.png 叶根基座。每边几丛，每丛挑几片叶子从画面边外扇开往里伸，最长那片伸到鱼会被缠住的那条线再往里一点；
## 程序只管摆放和动：每片绕叶根轻轻晃（各自相位）；钻窝的鱼要钻过来时那边沙沙晃（rustle）；鱼游到叶子旁边，叶子往两边让开（被拨开）；
## 鱼缠在里面时离鱼近的几片使劲抖、往缠线那一点倒（贴着线）。左边原样画、右边水平翻。按叠在水下的样子留一点半透明。
## 图没读到时才用原来的程序画（_blade）兜底。鱼画在下面一层，水草盖在鱼上面：鱼钻进去就被叶子挡住一截。

const DIR := "res://assets/minigames/fishing/weeds/"
## 各处的水用哪一套（温泉、地下河 2026-11-15 有了自己的一套：温泉黄绿橙褐矿物藻、地下河暗青水苔，原来借池塘、湖的）
const SETS := {"pond": "pond", "river": "river", "stream": "stream", "lake": "lake", "sea": "sea", "cave": "cave", "onsen": "onsen"}
const FILL := Color(0.29, 0.6, 0.3)        ## 兜底：叶子中间色
const LIGHT := Color(0.55, 0.8, 0.35)      ## 兜底：亮的那一半
const LINE := Color(0.18, 0.40, 0.21)      ## 兜底：描边
const CLUMPS := 3           ## 每边几丛
const BLADES := [3, 4]      ## 兜底：每丛几片
const LEAVES := [4, 5]      ## 贴图：每丛几片叶子
const REACH := 14.0         ## 最长的叶尖伸过缠线那条线几像素
const ALPHA := 0.78         ## 兜底的程序叶子
const TEX_ALPHA := 0.86     ## 画好的叶子不透明，叠在水下留一点透
const PUSH := 0.42          ## 鱼贴着叶子时叶子让开多少（弧度）
const PUSH_R := 70.0        ## 鱼离叶子多近开始让

var sides := [false, false]  ## 左、右有没有
var set_name := ""           ## 用的哪一套图（空＝兜底程序画）
var _clumps: Array = []      ## 贴图：{side, y, leaves: [{tex, root, h, fan, phase, dy, push}]}；兜底：{side, y, blades}
var _rng := RandomNumberGenerator.new()
var _rustle := [0.0, 0.0]    ## 两边晃得多厉害（0 平时，1 沙沙晃）
var _snag_shake := 0.0       ## 缠住那边抖多厉害
var _snag_side := 0
var _snag_y := 0.0
var _t := 0.0
var _built_for := Vector2.ZERO
var _fish := Vector2.INF     ## 鱼这一刻在哪（屏幕坐标，不算屏幕晃；INF 不在）
var _edge := 0.78
static var _tex := {}
static var _meta := {}


## 换一竿（或第一次知道水草在哪）时调：按画面大小排好每丛的位置和叶子。scene 是这处水（pond、river……），挑哪一套图。
func setup(weeds: Array, view: Vector2, seed_value: int, scene: String = "pond") -> void:
	sides = [bool(weeds[0]), bool(weeds[1])] if weeds.size() >= 2 else [false, false]
	_rng.seed = seed_value
	_clumps.clear()
	_built_for = view
	set_name = str(SETS.get(scene, "pond"))
	var pics := _set_leaves(set_name)
	if pics.is_empty(): set_name = ""
	for s in [-1, 1]:
		if not sides[0 if s < 0 else 1]: continue
		for i in CLUMPS:
			var y := lerpf(70.0, view.y - 120.0, (float(i) + _rng.randf_range(0.15, 0.85)) / CLUMPS)
			if set_name != "":
				_clumps.append({"side": s, "y": y, "leaves": _pick_leaves(pics)})
				continue
			var blades := []
			var nb := _rng.randi_range(BLADES[0], BLADES[1])
			for b in nb:
				# 一丛里的叶子扇开（-0.45～0.45 弧度），最长那片伸到缠线那条线，别的短一些
				var fan := lerpf(-0.45, 0.45, (float(b) + _rng.randf_range(0.2, 0.8)) / nb)
				blades.append({"ang": fan, "len": 1.0 if b == nb / 2 else _rng.randf_range(0.55, 0.9), "w": _rng.randf_range(11.0, 16.0),
					"curve": signf(fan + 0.001) * _rng.randf_range(0.18, 0.38), "phase": _rng.randf() * TAU, "lit": -1.0 if _rng.randf() < 0.5 else 1.0})
			_clumps.append({"side": s, "y": y, "blades": blades})


## 一丛挑几片：最长的一片朝正里（伸到缠线那条线），别的长短交替往上下扇开；画的时候长的在后、短的在前。
func _pick_leaves(pics: Array) -> Array:
	var pool := pics.duplicate()
	for i in range(pool.size() - 1, 0, -1):  # 用自己的随机数洗牌（不动全局随机）
		var j := _rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var n := mini(pool.size(), _rng.randi_range(LEAVES[0], LEAVES[1]))
	var chosen := pool.slice(0, n)
	chosen.sort_custom(func(a, b): return float(a.h) > float(b.h))
	var out := []
	for i in chosen.size():
		# 0、+1、-1、+2、-2……档往外扇（每档约 0.24 弧度），带一点乱
		var slot := 0.0 if i == 0 else (float((i + 1) / 2) * (1.0 if i % 2 == 1 else -1.0))
		var fan := slot * 0.24 + _rng.randf_range(-0.07, 0.07)
		out.append({"tex": chosen[i].tex, "root": chosen[i].root, "h": float(chosen[i].h), "fan": fan, "phase": _rng.randf() * TAU,
			"dy": _rng.randf_range(-10.0, 10.0), "push": 0.0, "rate": _rng.randf_range(0.85, 1.2)})
	return out


## 一套的叶子图：[{tex, root, h}]，读不到为空。
static func _set_leaves(name: String) -> Array:
	if _tex.has(name): return _tex[name]
	var out := []
	var meta := _weeds_meta()
	for i in range(1, 9):
		var key := "%s_leaf_%d" % [name, i]
		var m: Dictionary = meta.get(key, {})
		if m.is_empty() or not ResourceLoader.exists(DIR + key + ".png"): continue
		out.append({"tex": load(DIR + key + ".png"), "root": Vector2(float(m.root[0]), float(m.root[1])), "h": float(m.size[1])})
	_tex[name] = out
	var bkey := name + "_base"
	var bm: Dictionary = meta.get(bkey, {})
	_tex[bkey] = {"tex": load(DIR + bkey + ".png"), "center": Vector2(float(bm.center[0]), float(bm.center[1]))} if not bm.is_empty() and ResourceLoader.exists(DIR + bkey + ".png") else {}
	return out


static func _weeds_meta() -> Dictionary:
	if _meta.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DIR + "weeds.json")) if FileAccess.file_exists(DIR + "weeds.json") else null
		_meta = parsed if parsed is Dictionary else {"_": {}}
	return _meta


func has_any() -> bool:
	return sides[0] or sides[1]


## 每步：rustle_side 是要沙沙晃的那边（钻窝的鱼要钻过来，0 不晃），snag_side、snag_y 是鱼缠在哪边、多高（0 没缠），
## fish 是鱼这一刻在哪（屏幕坐标、不算屏幕晃；Vector2.INF 不在水里）——叶子给鱼让路。
func step(dt: float, rustle_side: int, snag_side: int, snag_y: float, calm: bool, fish: Vector2 = Vector2.INF) -> void:
	_t += dt * (0.5 if calm else 1.0)
	_fish = fish
	for i in 2:
		var want := 1.0 if rustle_side == (-1 if i == 0 else 1) else 0.0
		_rustle[i] = move_toward(_rustle[i], want, dt * (3.0 if want > _rustle[i] else 1.2))
	_snag_shake = move_toward(_snag_shake, 1.0 if snag_side != 0 else 0.0, dt * (5.0 if snag_side != 0 else 1.5))
	if snag_side != 0:
		_snag_side = snag_side
		_snag_y = snag_y
	if set_name == "" or _built_for == Vector2.ZERO: return
	# 鱼贴着哪片叶子，那片往背着鱼的那边让（慢慢让开、慢慢回来，鱼从叶子中间穿过去时不来回跳）
	for c in _clumps:
		var s: int = c.side
		var root := _root(s, float(c.y), _built_for)
		var S := _scale(s, root, _built_for)
		for l in c.leaves:
			var want := 0.0
			if fish != Vector2.INF:
				var a := _base_angle(s, float(l.fan))
				var dir := Vector2(0.0, -1.0).rotated(a)
				var r0 := root + Vector2(0.0, float(l.dy))
				var along := clampf((fish - r0).dot(dir), 0.0, float(l.h) * S)
				var off := fish - (r0 + dir * along)
				var near := 1.0 - clampf(off.length() / PUSH_R, 0.0, 1.0)
				if near > 0.0 and along > float(l.h) * S * 0.25:
					var away := -signf(dir.cross(off) + 0.0001)  # 叶子往鱼的另一边转（转正角度叶尖往 cross 为正的那边去）
					want = away * PUSH * near * near
			l.push = move_toward(float(l.push), want, dt * 1.6)


## 缠线那条线在屏幕上的 x（engine 的 weed_edge 换成屏幕坐标，和 fishing_screen.gd 的 fishing_fish_position 同一个换法）。
static func edge_x(side: int, edge: float, view: Vector2) -> float:
	return lerpf(110.0, view.x - 130.0, (1.0 + side * edge) * 0.5)


## 叶根贴在画面边外一点。
static func _root(s: int, y: float, view: Vector2) -> Vector2:
	return Vector2(-8.0 if s < 0 else view.x + 8.0, y)


## 左边一片叶子朝正里（+x）时转多少：图上叶尖朝上，转 +90 度朝右；fan 往上下扇开。右边的画的时候翻。
static func _base_angle(s: int, fan: float) -> float:
	return (PI * 0.5 + fan) if s < 0 else -(PI * 0.5 + fan)


## 这一套叶子画多大：最长那片从叶根伸到缠线那条线再往里 REACH（整套同一个缩放，保住各片原来的长短）。
func _scale(s: int, root: Vector2, view: Vector2) -> float:
	var tallest := 1.0
	for p in _set_leaves(set_name): tallest = maxf(tallest, float(p.h))
	return (absf(edge_x(s, _edge, view) - root.x) + REACH) / tallest


## 画：off 是这一刻的屏幕晃，light 是天色（傍晚偏金、夜里偏蓝暗），water 是水色（叶子在水下，叠一点水色）。
func draw(on: CanvasItem, view: Vector2, edge: float, off: Vector2, light: Color, water: Color) -> void:
	if _clumps.is_empty(): return
	_edge = edge
	if set_name != "":
		_draw_pics(on, view, edge, off, light, water)
		return
	var under := 0.12  # 往水色里偏几成（只偏一点，不压暗）
	var fill := FILL.lerp(water, under) * light
	var lit := LIGHT.lerp(water, under) * light
	var line := LINE * light
	fill.a = ALPHA
	lit.a = ALPHA
	line.a = 0.7
	for c in _clumps:
		var s: int = c.side
		var root := Vector2(-14.0 if s < 0 else view.x + 14.0, float(c.y)) + off
		var inner := edge_x(s, edge, view) + off.x
		var base_len := absf(inner - root.x) + REACH
		var rustle: float = _rustle[0 if s < 0 else 1]
		var near_snag := _near_snag(s, float(c.y))
		for b in c.blades:
			_blade(on, root, s, b, base_len, rustle, near_snag, fill, lit, line)


func _near_snag(s: int, y: float) -> float:
	if _snag_shake <= 0.0 or s != _snag_side: return 0.0
	return _snag_shake * clampf(1.0 - absf(y - _snag_y) / 140.0, 0.0, 1.0)


## 画好的叶子：每片绕自己的叶根转（扇开角＋晃＋给鱼让路＋缠住时往缠线那一点倒），叶根上压基座。
func _draw_pics(on: CanvasItem, view: Vector2, edge: float, off: Vector2, light: Color, water: Color) -> void:
	var mod := Color.WHITE.lerp(water, 0.25) * light
	mod.a = TEX_ALPHA
	var base: Dictionary = _tex.get(set_name + "_base", {})
	for c in _clumps:
		var s: int = c.side
		var root := _root(s, float(c.y), view)
		var S := _scale(s, root, view)
		var rustle: float = _rustle[0 if s < 0 else 1]
		var snag := _near_snag(s, float(c.y))
		var amp := 0.035 + 0.07 * rustle + 0.1 * snag
		var speed := 1.1 + 4.0 * rustle + 10.0 * snag
		# 缠住时往缠线那一点倒：线卡在水草边上鱼那一高（和 fishing_screen.gd 的 _snag_contact 同一处）
		var contact := Vector2(edge_x(s, edge - 0.04, view), _snag_y - 8.0)
		for l in c.leaves:
			var r0 := root + Vector2(0.0, float(l.dy))
			var a := _base_angle(s, float(l.fan))
			if snag > 0.0:
				# 叶尖方向是 (0,-1) 转 a（左右两边同一个算法，右边只是图翻过来），朝缠线那一点就是 to 的角度加 90 度
				a = lerp_angle(a, (contact - r0).angle() + PI * 0.5, 0.55 * snag)
			a += sin(_t * speed * float(l.rate) + float(l.phase)) * amp + float(l.push)
			_leaf(on, l.tex, l.root, r0 + off, a, S, s, mod)
		if not base.is_empty():
			# 基座横着压在这丛叶根上（图是平放的，转 90 度贴着画面边）
			var bt: Texture2D = base.tex
			on.draw_set_transform(root + off, PI * 0.5 if s < 0 else -PI * 0.5, Vector2(S * (1.0 if s < 0 else -1.0), S))
			on.draw_texture_rect(bt, Rect2(-Vector2(base.center), Vector2(bt.get_size())), false, mod)
	on.draw_set_transform(Vector2.ZERO)


## 一片叶：叶根对准 at，绕叶根转 a（左边的角度；右边的整片水平翻）。
func _leaf(on: CanvasItem, tex: Texture2D, root_px: Vector2, at: Vector2, a: float, S: float, s: int, mod: Color) -> void:
	on.draw_set_transform(at, a, Vector2(S * (1.0 if s < 0 else -1.0), S))
	on.draw_texture_rect(tex, Rect2(-root_px, Vector2(tex.get_size())), false, mod)


func _blade(on: CanvasItem, root: Vector2, s: int, b: Dictionary, base_len: float, rustle: float, snag: float, fill: Color, lit: Color, line: Color) -> void:
	var length := maxf(40.0, base_len * float(b.len))
	var ang := float(b.ang) * (1.0 - 0.35 * snag)
	var dir := Vector2(float(s) * -1.0, 0.0).rotated(ang * float(-s))
	var perp := Vector2(-dir.y, dir.x)
	var ph := float(b.phase)
	var amp := 5.0 + 9.0 * rustle + 14.0 * snag
	var speed := 1.3 + 4.5 * rustle + 11.0 * snag
	var n := 9
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var mid := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		var sway := sin(_t * speed + ph + t * 2.2) * amp * t * t + float(b.get("curve", 0.0)) * length * t * t
		var c := root + dir * length * t + perp * sway
		var w := float(b.w) * (0.6 + 0.4 * sin(minf(t * 2.2, 1.0) * PI * 0.5)) * (1.0 - 0.6 * t)
		left.append(c + perp * w * 0.5)
		right.append(c - perp * w * 0.5)
		mid.append(c + perp * w * 0.12 * float(b.lit))
	for i in n:
		var ca := lit if b.lit > 0 else fill
		var cb := fill if b.lit > 0 else lit
		on.draw_primitive(PackedVector2Array([left[i], left[i + 1], mid[i + 1], mid[i]]), PackedColorArray([ca, ca, ca, ca]), PackedVector2Array())
		on.draw_primitive(PackedVector2Array([mid[i], mid[i + 1], right[i + 1], right[i]]), PackedColorArray([cb, cb, cb, cb]), PackedVector2Array())
	var tip_r := left[n].distance_to(right[n]) * 0.5
	var tip_c := (left[n] + right[n]) * 0.5
	var tip_dir := (mid[n] - mid[n - 1]).normalized()
	var cap := PackedVector2Array()
	for j in 9:
		var a := -PI * 0.5 + PI * j / 8.0
		cap.append(tip_c + tip_dir.rotated(a) * tip_r)
	on.draw_colored_polygon(cap, lit if b.lit > 0 else fill)
	var outline := left.duplicate()
	outline.append_array(cap if (cap[0].distance_to(left[n]) < cap[8].distance_to(left[n])) else _reversed(cap))
	for i in range(n, -1, -1): outline.append(right[i])
	on.draw_polyline(outline, line, 1.4, true)
	on.draw_polyline(mid.slice(0, n - 1), Color(line, line.a * 0.3), 1.2, true)


static func _reversed(a: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(a.size() - 1, -1, -1): out.append(a[i])
	return out
