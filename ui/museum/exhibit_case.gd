extends Node2D
## 地图上的一个展柜（2026-11-16，水族馆试点；设计 docs/gameplay/博物馆展区.md）：画缸（地图版缸图，没图时画占位框）、
## 缸里已捐的展品按动法游（core/museum_swimmer.gd）、气泡和水面光、缸框底边一排铜牌（亮 = 已捐）。
## 节点放在展柜脚底（下沿正中），和别的摆设一起按脚底排前后；只画，不改任何状态。展品数据由 exhibit_view.gd 准备好传进来。

const Ruler = preload("res://ui/components/outdoor_scale.gd")
const Swimmer = preload("res://core/museum_swimmer.gd")
const Exhibit = preload("res://core/museum_exhibit.gd")

var case_id := ""
var rect_size := Vector2(160, 48)      # 展柜占的格子（世界单位）
var art: Texture2D = null              # 地图版缸图（整张缸，含造景）
var water_box := [0.05, 0.22, 0.95, 0.82]
var water_color := Color("3a8ea0")
var deep_color := Color("1d5470")
var plaque_states: Array = []
var fish: Array = []                   # [{id, tex, swimmer, length}]
var _bubbles: Array = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(case: Dictionary, size: Vector2, texture: Texture2D, items: Array, plaques: Array) -> void:
	case_id = str(case.id)
	rect_size = size
	art = texture
	water_box = Exhibit.water_box(case)
	var th := Exhibit.theme(case)
	water_color = Color(str(th.get("water", "3a8ea0")))
	deep_color = Color(str(th.get("deep", "1d5470")))
	plaque_states = plaques
	_rng.seed = hash(case_id)
	var water := _water_rect()
	for it in items:
		var length: float = it.length
		fish.append({"id": it.id, "tex": it.tex, "length": length, "source": Ruler.bounds(it.tex),
			"swimmer": Swimmer.new(str(it.id), str(it.motion), float(it.depth), water.size, length)})
	for i in int(water.size.x / 18.0) + 2:
		_bubbles.append(_new_bubble(water, true))
	set_meta("exhibit_case", case_id)
	set_meta("shown", fish.size())


## 缸图画在哪（相对脚底）：宽等于占地宽，高按图的比例，底边贴脚底。
func _art_rect() -> Rect2:
	var w := rect_size.x
	var h := rect_size.y * 1.2
	if art != null: h = w * art.get_height() / float(art.get_width())
	return Rect2(-w * 0.5, -h, w, h)


func _water_rect() -> Rect2:
	var r := _art_rect()
	return Rect2(r.position.x + r.size.x * water_box[0], r.position.y + r.size.y * water_box[1],
		r.size.x * (water_box[2] - water_box[0]), r.size.y * (water_box[3] - water_box[1]))


func _new_bubble(water: Rect2, anywhere := false) -> Dictionary:
	# 气泡从缸底几处气泡石冒出来，往上走、左右轻摆，到水面消失。
	var sources := maxi(1, int(water.size.x / 60.0))
	var src := (float(_rng.randi() % sources) + 0.5) / sources
	return {"x": water.position.x + water.size.x * src + _rng.randf_range(-2.0, 2.0),
		"y": water.end.y - 2.0 - (_rng.randf() * water.size.y if anywhere else 0.0),
		"r": _rng.randf_range(0.5, 1.2), "v": _rng.randf_range(6.0, 12.0), "p": _rng.randf() * TAU}


func _process(delta: float) -> void:
	_t += delta
	for f in fish: f.swimmer.step(delta)
	var water := _water_rect()
	for i in _bubbles.size():
		var b: Dictionary = _bubbles[i]
		b.y -= b.v * delta
		if b.y < water.position.y + 1.0: _bubbles[i] = _new_bubble(water)
	queue_redraw()


func _draw() -> void:
	var r := _art_rect()
	var water := _water_rect()
	if art != null:
		draw_texture_rect(art, r, false)
	else:
		# 还没有缸图：深色木框 + 由浅到深的水，和正式图同一个水面位置
		draw_rect(r, Color("4a2c1c"))
		draw_rect(r.grow(-1.0), Color("6b3f26"))
		var steps := 6
		for i in steps:
			var y0 := water.position.y + water.size.y * i / steps
			draw_rect(Rect2(water.position.x, y0, water.size.x, water.size.y / steps + 0.5), water_color.lerp(deep_color, float(i) / (steps - 1)))
		draw_rect(Rect2(water.position.x, water.end.y - 3.0, water.size.x, 3.0), Color("d8c39a"))
	# 水面光：顶上几道慢慢移动的淡光带
	for i in 3:
		var x := water.position.x + fposmod(_t * 4.0 + i * water.size.x / 3.0, water.size.x)
		var band := PackedVector2Array([Vector2(x, water.position.y), Vector2(x + 5.0, water.position.y),
			Vector2(x - 3.0, water.end.y - 2.0), Vector2(x - 6.0, water.end.y - 2.0)])
		draw_colored_polygon(band, Color(1, 1, 0.9, 0.05 + 0.03 * sin(_t * 0.8 + i)))
	# 鱼：先远（偏下、偏小的）后近，按深度排
	var order := fish.duplicate()
	order.sort_custom(func(a, b): return a.swimmer.depth < b.swimmer.depth)
	for f in order:
		_draw_fish(f, water.position)
	for b in _bubbles:
		draw_circle(Vector2(b.x + sin(_t * 3.0 + b.p) * 0.8, b.y), b.r, Color(0.9, 1, 1, 0.55))
	_draw_plaques(r)


func _draw_fish(f: Dictionary, origin: Vector2) -> void:
	var tex: Texture2D = f.tex
	if tex == null: return
	var s = f.swimmer
	var length: float = f.length
	var source := Rect2(f.source)
	if not source.has_area(): return
	var size := source.size * Ruler.fit(source.size,Vector2.ONE*length)
	draw_set_transform(origin + s.pos, 0.0, Vector2(s.x_scale(), s.y_scale()))
	if s.motion == "eel":
		# 扭动：身子竖着切几段，每段上下错一点
		var parts := 5
		for i in parts:
			var along := (i + 0.5) / parts
			var src := Rect2(source.position + Vector2(source.size.x * i / parts,0),Vector2(source.size.x / parts,source.size.y))
			var dst := Rect2(-size.x * 0.5 + size.x * i / parts, -size.y * 0.5 + s.eel_offset(along), size.x / parts + 0.3, size.y)
			draw_texture_rect_region(tex, dst, src)
	else:
		draw_texture_rect_region(tex, Rect2(-size * 0.5, size), source)
	draw_set_transform(Vector2.ZERO)


func _draw_plaques(r: Rect2) -> void:
	# 缸框底边那条素面木条（约最下 9%）正中一排小铜牌：亮金 = 已捐，暗 = 还缺。
	var n := plaque_states.size()
	if n == 0: return
	var band_y := r.end.y - r.size.y * 0.055
	var gap := minf(4.0, (r.size.x * 0.8) / n)
	var x0 := -gap * (n - 1) * 0.5
	for i in n:
		var c := Vector2(x0 + gap * i, band_y)
		draw_circle(c, 1.3, Color("3a2416"))
		draw_circle(c, 1.0, Color("f0c75a") if plaque_states[i] else Color("6a4a2a"))
