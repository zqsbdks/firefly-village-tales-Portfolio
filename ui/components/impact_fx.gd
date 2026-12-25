extends Node2D
## 砍、敲、割的手感特效（2026-11-13，用户：砍树树晃掉叶、最后一下慢慢倒下扬尘；敲石头抖、飞石屑火星、敲碎裂开；割草飞草屑）。
## 工具打中那一帧的小特效图仍是 hit_fx.gd；这里管被打的东西本身：晃、闪白、掉叶子、碎屑、倒下、裂开、草被割开倒下、扬尘。
## 2026-11-15 打击手感（用户：砍树、敲石头、割草没有打击感；数值表 config/hit_feel.json，调度在 ui/clear_farm/hit_feel.gd）：
## 碎屑全用图（不画程序点）：新图在 assets/clear_farm/ 的 chip_wood、chip_stone、chip_grass、chip_leaf_<树种>_<季节>.png（一行若干正方格），
## 没有新图时用表里 chip_art.fallback 指定的现有图区域（工具打中特效图里的木片、石块、火星、草叶，调查小游戏的尘土团）；
## 碎屑带重力、随机方向、落地弹一下停住再淡掉。顿帧（hold）期间这里的特效全停住；“减少动态效果”打开时不晃不倒、碎屑少一半。
## 叶子：有这个树种这个季节的新图就用新图，没有就借标题画面的小图（assets/ui/title/sprites/petals.png：0 樱花瓣、1 红枫叶、2 黄银杏叶、3 雪片），
## 绿叶用银杏叶染绿；常绿树的针叶用兜底的细草叶染深绿。
const UiMotion = preload("res://ui/components/ui_motion.gd")
const RuleTables = preload("res://runtime/rule_tables.gd")
const MapObject = preload("res://tools/art/map_format/map_object.gd")
const SPR := "res://assets/ui/title/sprites/"
## 常绿树（冬天也掉针叶、不掉雪）。
const EVERGREEN := ["pine", "cedar", "camphor"]
const GREEN := Color(0.62, 0.95, 0.42)

static var _petals: Texture2D
static var _rows := []
static var _art := {}
static var _hold_until := 0
## 当前季节（草屑按季换图），由 farm 打中前设好。
static var season := "spring"
static var _chip_meta := {}

var mode := ""
var time := 0.0
var life := 1.0
var bits := []
var tex: Texture2D
var src := Rect2()
var tex_scale := Vector2.ONE
var tex_offset := Vector2.ZERO
var dir := 1.0
var tint := Color.WHITE
var on_land := Callable()


static func _load() -> void:
	if _petals != null or not ResourceLoader.exists(SPR + "petals.png"): return
	_petals = load(SPR + "petals.png")
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SPR + "sprites.json"))
	if parsed is Dictionary and parsed.has("petals"):
		_rows = (parsed.petals as Array).map(func(row): return (row as Array).map(func(r): return Rect2(r[0], r[1], r[2], r[3])))


static func cfg() -> Dictionary:
	return RuleTables.hit_feel()


## 顿帧：sec 秒内这里和 hit_fx.gd 的特效都停住（打中那一下画面一顿）。
static func hold(sec: float) -> void:
	if sec <= 0.0: return
	_hold_until = maxi(_hold_until, Time.get_ticks_msec() + int(sec * 1000.0))


static func held() -> bool:
	return Time.get_ticks_msec() < _hold_until


static func hold_left() -> float:
	return maxf(0.0, (_hold_until - Time.get_ticks_msec()) / 1000.0)


## 碎屑的图：kind 是 wood、stone、grass、spark、dust、needle，或 leaf:<树种>:<季节>。
## 返回 {tex, rects, tint, new}（new 为真是美术新图，按源像素除以 4 显示）；叶子没有新图返回空（用花瓣图）。
static func art(kind: String) -> Dictionary:
	var key := kind + (":" + season if kind == "grass" else "")
	if _art.has(key): return _art[key]
	var c: Dictionary = cfg().get("chip_art", {})
	var name := ""
	if kind.begins_with("leaf:"):
		var p := kind.split(":")
		name = "chip_leaf_%s_%s" % [str(c.get("leaf_alias", {}).get(p[1], p[1])), p[2]]
	elif kind == "grass":
		name = "chip_grass_%s" % season
	elif kind == "spark":
		name = "chip_stone_spark"
	elif kind in ["wood", "stone", "dust"]:
		name = "chip_%s" % kind
	var out := {}
	var dir := str(c.get("dir", ""))
	if _chip_meta.is_empty() and FileAccess.file_exists(dir + "chips.json"):
		_chip_meta = JSON.parse_string(FileAccess.get_file_as_string(dir + "chips.json"))
	var meta: Dictionary = _chip_meta.get(name, {}) if name != "" else {}
	var path := str(meta.get("path", dir + name + ".png"))
	if name != "" and ResourceLoader.exists(path):
		var t: Texture2D = load(path)
		var cell: Array = meta.get("cell_px", [t.get_height(), t.get_height()])
		var rects := []
		for i in maxi(1, int(meta.get("cells", meta.get("frames", t.get_width() / maxi(1, int(cell[0])))))):
			rects.append(Rect2(i * int(cell[0]), 0, int(cell[0]), int(cell[1])))
		out = {"tex": t, "rects": rects, "tint": Color.WHITE, "new": true}
	else:
		var fb: Dictionary = c.get("fallback", {}).get(kind, {})
		if not fb.is_empty() and ResourceLoader.exists(str(fb.image)):
			out = {"tex": load(str(fb.image)), "rects": (fb.rects as Array).map(func(r): return Rect2(r[0], r[1], r[2], r[3])), "tint": Color(str(fb.get("tint", "ffffff"))), "new": false}
	_art[key] = out
	return out


static func _add(parent: Node, at: Vector2, m: String, l: float) -> Node2D:
	if parent == null: return null
	var fx = load("res://ui/components/impact_fx.gd").new()
	fx.mode = m
	fx.life = l
	fx.position = at
	fx.z_index = 6
	parent.add_child(fx)
	return fx


## 树叶的样子：[花瓣图的行, 染色, 树种, 季节]；行 -1 是针叶。species 是树种（oak、maple、pine、ginkgo……），season 季节。
static func leaf_look(species: String, season: String) -> Array:
	var s := species.to_lower()
	if s in EVERGREEN or s.contains("pine") or s.contains("cedar"): return [-1, Color.WHITE, s, season]
	match season:
		"winter": return [3, Color.WHITE, s, season]
		"autumn":
			if s.contains("ginkgo") or s.contains("birch") or s.contains("willow") or s.contains("alder"): return [2, Color.WHITE, s, season]
			return [1, Color.WHITE, s, season]
		_:
			if s.contains("sakura") and season == "spring": return [0, Color.WHITE, s, season]
			return [2, GREEN, s, season]


## 被打的东西晃一下：树按脚底来回歪（Sprite2D、杂物节点的原点都是脚底），石头左右抖。顿帧期间先停着，顿完再晃。
static func wobble(node: Node2D, kind := "tree", strength := 1.0) -> void:
	if node == null or not is_instance_valid(node) or UiMotion.reduced or kind == "none" or strength <= 0.0: return
	var old: Tween = node.get_meta("impact_tween") if node.has_meta("impact_tween") else null
	if old != null and old.is_valid(): old.kill()
	var t := node.create_tween()
	node.set_meta("impact_tween", t)
	var wait := hold_left()
	if wait > 0.0: t.tween_interval(wait)
	if kind == "tree":
		node.rotation = 0.0
		var a := 0.07 * strength
		for k in [a, -a * 0.6, a * 0.3, -a * 0.12, 0.0]:
			t.tween_property(node, "rotation", k, 0.08)
	else:
		var x0: float = node.get_meta("impact_x") if node.has_meta("impact_x") else node.position.x
		node.set_meta("impact_x", x0)
		for k in [1.2, -1.0, 0.6, -0.3, 0.0]:
			t.tween_property(node, "position:x", x0 + k * strength, 0.035)


## 被打中闪白一下（sec 秒退回原色，顿帧期间一直亮着）；用 self_modulate，不碰别处管的 modulate（遮挡变透明等）。“减少闪烁”由调用的一方判断。
static func flash(node: CanvasItem, sec: float) -> void:
	if node == null or not is_instance_valid(node) or sec <= 0.0: return
	var old: Tween = node.get_meta("flash_tween") if node.has_meta("flash_tween") else null
	if old != null and old.is_valid(): old.kill()
	var base: Color = node.get_meta("flash_base") if node.has_meta("flash_base") else node.self_modulate
	node.set_meta("flash_base", base)
	node.self_modulate = Color(base.r * 1.8, base.g * 1.8, base.b * 1.8, base.a)
	var t := node.create_tween()
	node.set_meta("flash_tween", t)
	t.tween_property(node, "self_modulate", base, sec).set_delay(hold_left())


## 树冠里掉几片叶子（canopy 树冠范围，ground 落地的 y，look 是 leaf_look 的结果）。
static func leaves(parent: Node, canopy: Rect2, ground: float, look: Array, count := 5) -> void:
	_load()
	var fx := _add(parent, Vector2.ZERO, "leaves", 2.6)
	if fx == null: return
	var n := count / (2 if UiMotion.reduced else 1)
	var own := art("leaf:%s:%s" % [str(look[2]), str(look[3])]) if look.size() >= 4 else {}
	if own.is_empty() and int(look[0]) < 0: own = art("needle")
	var size: Dictionary = cfg().get("chip_art", {}).get("size", {})
	for i in n:
		var p := Vector2(randf_range(canopy.position.x, canopy.end.x), randf_range(canopy.position.y, canopy.end.y))
		var b := {"p": p, "v": Vector2(randf_range(-10.0, 10.0), randf_range(-6.0, 4.0)), "row": int(look[0]), "col": randi() % 6,
			"tint": look[1], "rot": randf() * TAU, "ph": randf() * TAU, "land": ground + randf_range(-4.0, 10.0), "rest": 0.0}
		if not own.is_empty():
			b.art = own
			b.rect = own.rects[randi() % own.rects.size()]
			b.tint = own.tint
			b.size = _chip_size(own, b.rect, float(size.get("needle" if int(look[0]) < 0 else "leaf", 4.0)))
		fx.bits.append(b)


## 一片碎屑画多大：新图按源像素除以 4，兜底图按长边 long 个世界单位，都带一点大小变化。
static func _chip_size(a: Dictionary, rect: Rect2, long: float, scale := 1.0) -> Vector2:
	var k := randf_range(0.8, 1.15)
	if a.get("new", false): return rect.size / 4.0 * k * scale
	return rect.size * (long * k / maxf(1.0, maxf(rect.size.x, rect.size.y)))


## 碎屑：wood 木屑、stone 石屑、grass 草屑、spark 火星、dust 尘土。at 是打中点，drop 是地面比打中点低多少（再加 physics.ground 的随机），
## bias 是往哪边多飞一点（1 往右、-1 往左，背离主角）。
static func chips(parent: Node, at: Vector2, kind: String, count := 6, spread := 1.0, drop := 0.0, bias := 0.0) -> void:
	if count <= 0: return
	var a := art(kind)
	if a.is_empty(): return
	var c := cfg()
	var ph: Dictionary = c.get("physics", {})
	var fx := _add(parent, at, "chips", float(ph.get("life", 1.6)) if kind != "spark" else 0.4)
	if fx == null: return
	var long := float(c.get("chip_art", {}).get("size", {}).get(kind, 3.0))
	var scale := float(c.get("chip_art", {}).get("scale", {}).get(kind, 1.0))  # 新图再缩（2026-11-16 木屑太大）
	var fly := float(c.get("chip_art", {}).get("fly", {}).get(kind, 1.0))  # 飞多远跟着缩
	var speed: Array = ph.get("speed", [24.0, 48.0])
	var ground: Array = ph.get("ground", [-1.0, 7.0])
	var n := count / (2 if UiMotion.reduced else 1)
	for i in maxi(1, n):
		var rect: Rect2 = a.rects[randi() % a.rects.size()]
		var b := {"art": a, "rect": rect, "size": _chip_size(a, rect, long, scale), "rot": randf() * TAU, "spin": randf_range(-12.0, 12.0), "kind": kind,
			"rest": 0.0, "bounced": false, "age": 0.0}
		if kind == "dust":
			b.p = Vector2(randf_range(-8.0, 8.0) * spread, randf_range(-2.0, 1.0))
			b.v = Vector2(randf_range(-12.0, 12.0) * spread, randf_range(-9.0, -3.0))
			b.spin = randf_range(-1.0, 1.0)
		else:
			var ang := randf_range(-PI * 0.92, -PI * 0.08)
			b.p = Vector2.ZERO
			b.v = Vector2.from_angle(ang) * randf_range(float(speed[0]), float(speed[1])) * spread * fly * (0.7 if UiMotion.reduced else 1.0)
			b.v.x += bias * 10.0
			if kind == "spark": b.v *= 1.4
			b.land = drop + randf_range(float(ground[0]), float(ground[1]))
		fx.bits.append(b)


## 敲碎：把这张图切成几块，各自往外蹦、转着落下淡掉（foot 脚底，size 显示大小，region 图上那一块）；chip 是顺带的碎屑种类。
static func shatter(parent: Node, texture: Texture2D, foot: Vector2, size: Vector2, region := Rect2(), chip := "stone", chip_count := 8) -> void:
	if texture == null: return
	var fx := _add(parent, foot, "shatter", 0.75)
	if fx == null: return
	fx.tex = texture
	var full: Rect2 = region if region.size != Vector2.ZERO else Rect2(Vector2.ZERO, texture.get_size())
	var cols := 3
	var rows := 2
	for y in rows:
		for x in cols:
			var piece := Rect2(full.position + full.size * Vector2(float(x) / cols, float(y) / rows), full.size / Vector2(cols, rows))
			var dest := Rect2(Vector2(-size.x * 0.5 + size.x * x / cols, -size.y + size.y * y / rows), size / Vector2(cols, rows))
			var out := (dest.get_center() - Vector2(0, -size.y * 0.4)).normalized()
			fx.bits.append({"src": piece, "dest": dest, "v": (out * randf_range(18.0, 34.0) + Vector2(0, -16.0)) * (0.5 if UiMotion.reduced else 1.0),
				"rot": 0.0, "spin": randf_range(-6.0, 6.0)})
	chips(parent, foot + Vector2(0, -size.y * 0.3), chip, chip_count)
	chips(parent, foot, "dust", 4, size.x / 20.0)


## 草、小苗被割开倒下：照它的样子（贴图、缩放、偏移）把割口以上那截朝 direction 歪倒、往下一沉、淡掉，割口以下那截留一会儿再淡。
static func topple(parent: Node, texture: Texture2D, foot: Vector2, scale: Vector2, offset: Vector2, direction: float, region := Rect2(), cut := 0.3) -> void:
	if texture == null: return
	var fx := _add(parent, foot, "topple", 0.65)
	if fx == null: return
	fx.tex = texture
	fx.src = region if region.size != Vector2.ZERO else Rect2(Vector2.ZERO, texture.get_size())
	fx.tex_scale = scale
	fx.tex_offset = offset
	fx.dir = direction
	fx.set_meta("cut", cut)


## 树倒下：照被砍那棵树的样子（贴图、缩放、偏移）画一棵，朝 direction（1 往右、-1 往左）先慢后快倒下，落地弹一下，扬尘、掉叶子，再淡掉。
## landed 在落地那一刻调（hit_feel 放落地的闷响、震一下）；落地时刻是表里 fell.land_at（默认 0.95 秒，顿帧不算）。
## cut_px：断口离树根几个源像素（farm 按这种树当季树桩图的切口算，见 farm.gd 的 _stump_cut_px）；不给用表里的 fell.cut。
static func fell(parent: Node, texture: Texture2D, foot: Vector2, scale: Vector2, offset: Vector2, direction: float, look: Array, region := Rect2(), landed := Callable(), cut_px := -1.0) -> void:
	if texture == null: return
	var size := (region.size if region.size != Vector2.ZERO else texture.get_size()) * scale
	if UiMotion.reduced:
		chips(parent, foot, "dust", 4, size.x / 24.0)
		if landed.is_valid(): landed.call()
		return
	var fx := _add(parent, foot, "fell", 2.2)
	if fx == null: return
	fx.tex = texture
	fx.src = region if region.size != Vector2.ZERO else Rect2(Vector2.ZERO, texture.get_size())
	fx.tex_scale = scale
	fx.tex_offset = offset
	fx.dir = direction
	fx.on_land = landed
	fx.set_meta("look", look)
	fx.set_meta("size", size)
	fx.set_meta("base", base_of(texture, fx.src))
	# 落地扬尘、落叶的位置按树根算
	fx.set_meta("root", offset * scale + base_of(texture, fx.src) * scale)
	# 倒下的只是树桩断口以上那段（2026-11-15 返工，用户：树倒下怎么从树桩下面开始倒）：断口离树根 cut 个世界单位，
	# 原地的树桩图（砍倒后同步出来，和树根同一点）留着；倒到横过来再多转一点，让树梢碰到地面。
	var cut: float = cut_px if cut_px > 0.0 else float(cfg().get("fell", {}).get("cut", 8.0)) / maxf(scale.y, 0.001)
	fx.set_meta("cut", minf(cut, base_of(texture, fx.src).y * 0.5))


## 图里树根在哪（源像素）：同 map_object.gd 的 root_of（最下面一排不透明像素的下沿、靠下几行中点的中位数）；
## 能砍的树 2026-11-15 起就按它摆（节点原点就是树根），农场的树按 anchor 摆、也落在这一点上。
static func base_of(texture: Texture2D, region: Rect2) -> Vector2:
	return MapObject.root_of(texture, region)


func _land_at() -> float:
	return float(cfg().get("fell", {}).get("land_at", 0.95))


func _process(delta: float) -> void:
	if held(): return  # 顿帧：整个停住
	time += delta
	if time >= life:
		queue_free()
		return
	match mode:
		"leaves":
			for b in bits:
				if b.rest > 0.0:
					b.rest += delta
					continue
				b.v.y = minf(b.v.y + 30.0 * delta, 11.0)
				b.v.x = lerpf(b.v.x, sin(time * 2.4 + b.ph) * 10.0, delta * 2.0)
				b.p += b.v * delta
				b.rot += delta * 2.4
				if b.p.y >= b.land: b.rest = 0.001
		"chips":
			var ph: Dictionary = cfg().get("physics", {})
			var g := float(ph.get("gravity", 230.0))
			var bounce := float(ph.get("bounce", 0.3))
			for b in bits:
				b.age += delta
				if b.kind == "dust":
					b.p += b.v * delta
					b.v *= pow(0.2, delta)
					b.rot += b.spin * delta
					continue
				if b.rest > 0.0:
					b.rest += delta
					continue
				b.v.y += g * (0.6 if b.kind == "spark" else 1.0) * delta
				b.p += b.v * delta
				b.rot += b.spin * delta
				if b.kind != "spark" and b.v.y > 0.0 and b.p.y >= b.land:
					b.p.y = b.land
					if not b.bounced and b.v.y > 40.0:
						b.v = Vector2(b.v.x * 0.45, -b.v.y * bounce)
						b.spin *= 0.4
						b.bounced = true
					else:
						b.rest = 0.001
		"shatter":
			for b in bits:
				b.p = b.get("p", Vector2.ZERO) + b.v * delta
				b.v.y += 110.0 * delta
				b.rot += b.spin * delta
		"fell":
			if not has_meta("landed") and time >= _land_at():
				set_meta("landed", true)
				var size: Vector2 = get_meta("size")
				var at: Vector2 = position + get_meta("root", Vector2.ZERO)
				var tip := Vector2(dir * size.y * 0.55, -2.0)
				chips(get_parent(), at + tip, "dust", 9, size.y / 18.0)
				chips(get_parent(), at + Vector2(dir * size.y * 0.25, 0), "dust", 5, size.y / 26.0)
				leaves(get_parent(), Rect2(at + Vector2(minf(0.0, dir) * size.y * 0.9 + dir * size.y * 0.1, -size.x * 0.3), Vector2(size.y * 0.8, size.x * 0.4)), at.y + 4.0, get_meta("look"), 9)
				if on_land.is_valid(): on_land.call()
	queue_redraw()


func _draw_bit(b: Dictionary, a: float, grow := 1.0) -> void:
	var ar: Dictionary = b.art
	var sz: Vector2 = b.size * grow
	draw_set_transform(b.p, b.rot, Vector2.ONE)
	draw_texture_rect_region(ar.tex, Rect2(-sz * 0.5, sz), b.rect, Color(ar.tint, a))
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var u := time / life
	match mode:
		"leaves":
			for b in bits:
				var a: float = 1.0 if b.rest <= 0.0 else clampf(1.0 - b.rest / 1.0, 0.0, 1.0)
				a *= clampf((life - time) / 0.4, 0.0, 1.0)
				if b.has("art"):
					_draw_bit(b, a)
				elif _petals != null and b.row >= 0 and b.row < _rows.size():
					var r: Rect2 = _rows[b.row][b.col % _rows[b.row].size()]
					var h := 4.4 if b.row == 0 else 5.0
					var sz := Vector2(r.size.x * h / r.size.y, h)
					draw_set_transform(b.p, b.rot, Vector2.ONE)
					draw_texture_rect_region(_petals, Rect2(-sz * 0.5, sz), r, Color(b.tint, a))
					draw_set_transform(Vector2.ZERO)
		"chips":
			var rest_time := float(cfg().get("physics", {}).get("rest", 0.45))
			for b in bits:
				var a := clampf((life - time) / 0.25, 0.0, 1.0)
				if b.kind == "dust":
					var k: float = clampf(b.age / 0.9, 0.0, 1.0)
					_draw_bit(b, 0.55 * (1.0 - k), 1.0 + k * 1.4)
					continue
				if b.kind == "spark": a = 1.0 - u * u
				elif b.rest > 0.0: a = minf(a, clampf(1.0 - b.rest / rest_time, 0.0, 1.0))
				if a > 0.0: _draw_bit(b, a)
		"shatter":
			var a := clampf((life - time) / 0.3, 0.0, 1.0)
			for b in bits:
				var c: Vector2 = b.dest.get_center() + b.get("p", Vector2.ZERO)
				draw_set_transform(c, b.rot, Vector2.ONE)
				draw_texture_rect_region(tex, Rect2(-b.dest.size * 0.5, b.dest.size), b.src, Color(1, 1, 1, a))
				draw_set_transform(Vector2.ZERO)
		"topple":
			var cut: float = get_meta("cut", 0.3)
			var whole := Rect2(tex_offset * tex_scale, src.size * tex_scale)
			var top_h := whole.size.y * (1.0 - cut)
			var pivot := Vector2(whole.get_center().x, whole.position.y + top_h)
			# 割口以下：留 0.35 秒再淡掉（高草另有草茬节点接上）
			var base_a := clampf(1.0 - (time - 0.2) / 0.3, 0.0, 1.0)
			draw_texture_rect_region(tex, Rect2(whole.position.x, pivot.y, whole.size.x, whole.size.y * cut), Rect2(src.position.x, src.position.y + src.size.y * (1.0 - cut), src.size.x, src.size.y * cut), Color(1, 1, 1, base_a))
			# 割口以上：先快后慢歪倒约 75 度、往下沉一点，0.25 秒起淡掉
			var k := clampf(time / 0.4, 0.0, 1.0)
			var out := 1.0 - (1.0 - k) * (1.0 - k)
			var ang := (0.15 if UiMotion.reduced else 1.3) * out * dir
			var top_a := clampf(1.0 - (time - 0.25) / 0.35, 0.0, 1.0)
			draw_set_transform(pivot + Vector2(dir * 1.5 * out, 2.0 * out), ang, Vector2.ONE)
			draw_texture_rect_region(tex, Rect2(whole.position - pivot, Vector2(whole.size.x, top_h)), Rect2(src.position, Vector2(src.size.x, src.size.y * (1.0 - cut))), Color(1, 1, 1, top_a))
			draw_set_transform(Vector2.ZERO)
		"fell":
			# 0～land_at 秒倒下（先慢后快），再 0.3 秒落地弹一下，之后停住、最后 0.6 秒淡掉
			var land := _land_at()
			var ang: float
			if time < land:
				var k := time / land
				ang = PI * 0.5 * 0.94 * k * k
			elif time < land + 0.3:
				var k := (time - land) / 0.3
				ang = PI * 0.5 * (0.94 - 0.05 * sin(k * PI))
			else:
				ang = PI * 0.5 * 0.94
			var a := clampf((life - time) / 0.6, 0.0, 1.0)
			# 绕树桩断口转：图里树根往上 cut 源像素那一排以上的部分（下面那截由原地的树桩图画）
			var base: Vector2 = get_meta("base", src.size * Vector2(0.5, 1.0))
			var cut: float = get_meta("cut", 0.0)
			var top := Rect2(src.position, Vector2(src.size.x, maxf(1.0, base.y - cut)))
			var rect := Rect2(tex_offset * tex_scale, top.size * tex_scale)
			var pivot: Vector2 = rect.position + Vector2(base.x, base.y - cut) * tex_scale
			var lean := asin(clampf(cut * tex_scale.y / maxf(rect.size.y, 1.0), 0.0, 0.5))
			draw_set_transform(pivot, ang * dir * (1.0 + lean / (PI * 0.5 * 0.94)), Vector2.ONE)
			draw_texture_rect_region(tex, Rect2(rect.position - pivot, rect.size), top, Color(1, 1, 1, a))
			draw_set_transform(Vector2.ZERO)
