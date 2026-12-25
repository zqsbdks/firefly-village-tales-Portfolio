extends Control
## 主角小人（2026-11-09 新建人物页；2026-11-12 读档、选人物、创建人物三页通用，样张 art_work/title_flow_20261112/raw/flow2_*.png）：
## 地图上那个小人放大画（地图上一格 24×32，zoom 是放大倍数；zoom 4 就是原图大小），衣服按换装选择（look）画，没选是默认那身。
## 2026-11-22 起默认那身改画高清图（见下面 HD_FILE），大小、位置不变。
## walking：原地走还是站着；ground：脚下一小片草地；glow：草地一圈暖光（选中的那个），渐亮渐暗。
## 草地先程序画，等美术出图（ur_grass_patch）就换成图。
const Prop = preload("res://ui/clear_farm/prop.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")

var hero := {}
var tints := {}
var phase := 0.0
var walking := true
var zoom := 4.0
var ground := false
var glow := 0.0
var glow_target := 0.0
var lamp_tex: Texture2D
var facing := 0  ## 朝向（走路图的行）：0 下、1 上、2 左、3 右（装扮页转着看，2026-11-17）
## 像素清楚（2026-11-22 用户：创建页小人模糊，照星露谷）：小人用最近邻，按屏幕上实际的放大倍数取整数倍（四舍五入、至少 1 倍）、左上角对齐整像素；
## 实际倍数不到 0.9 的（720p 读档卡片上的小头像）保持原大小、平滑缩小。草地、暖光在身后的子节点画，照旧柔和。
var _ground_layer: Node2D
var _pixel_zoom := 4.0  ## 这一帧小人实际按多少 zoom 画（取整后的）
## 高清图（2026-11-22 用户：创建页、读档页、选人物页的小人用高清大图画，像旁边木牌一样细腻）：默认那身、朝下走或站着时，
## 画 assets/characters/<主角>/preview_hd.png（tools/art/characters/build_hero_hd.py 从走路图原图切，每格是游戏一格 96×128 的 3.75 倍；
## 第 1 行朝下走 8 帧，第 2 行站姿：朝下、朝上、朝左、朝右，四张站姿已经对齐成一样高），按实际大小平滑缩小，不取整数倍。
## 没有高清图的情况（换了装、朝别的方向走）照旧画地图上那套像素图。地图上的小人不用这张图。
const HD_FILE := "preview_hd.png"
const HD_COLS := 8
static var use_hd := true  ## 截对比图时关掉，看原来的像素版
var hd: Texture2D


func _init() -> void:
	custom_minimum_size = Prop.HERO_CELL - Vector2(0, 20)  # 格子头顶有留白，框矮一点、人物贴底画
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground_layer = Node2D.new()
	_ground_layer.show_behind_parent = true
	_ground_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ground_layer.draw.connect(func(): if ground and hero.has("walk"): _draw_ground(_ground_layer, _foot(), Prop.HERO_CELL.x / 4.0 * zoom))
	add_child(_ground_layer)



## 一次设好：哪个主角、放大几倍、走不走、要不要草地。返回自己方便连写。
func setup(gender: String, zoom_value: float, walking_value := true, ground_value := true, look := {}) -> Control:
	zoom = zoom_value
	walking = walking_value
	ground = ground_value
	var cell := Prop.HERO_CELL / 4.0 * zoom
	custom_minimum_size = Vector2(cell.x * (1.5 if ground else 1.0), cell.y * 0.86 + (_ground_h() if ground else 0.0))
	show_gender(gender, look)
	return self


## look：换装选择（同 prop.gd 的 look，2026-11-16），空就是默认那身
func show_gender(gender: String, look := {}) -> void:
	hero = Prop.load_hero(gender, look)
	# 随身灯（2026-11-17）：戴了就在腰间画那件物品的地上图，和地图上 ui/clear_farm/carry_lamp.gd 同一张、同一个位置
	var lamp_id := str(look.get("lamp", {}).get("id", ""))
	var spec: Dictionary = load("res://core/carry_lamps.gd").lamp(lamp_id) if lamp_id != "" else {}
	var path := "res://assets/items/icon/%s_map.png" % str(spec.get("item", ""))
	lamp_tex = load(path) if not spec.is_empty() and ResourceLoader.exists(path) else null
	tints = Prop.look_tints(gender, look)
	var hd_path: String = (Prop.HERO_FEMALE_DIR if gender == "female" else Prop.HERO_DIR) + HD_FILE
	hd = load(hd_path) if _default_look(look) and ResourceLoader.exists(hd_path) else null
	queue_redraw()


## 是不是默认那身（高清图只有默认形象）：发型、上衣、下装、鞋是 01 号或没选、没改颜色，没戴眼镜
static func _default_look(look: Dictionary) -> bool:
	for slot in Prop.LOOK_SLOTS:
		var pick = look.get(slot, {})
		if not pick is Dictionary: continue
		var id := str(pick.get("id", ""))
		if str(pick.get("color", "")) != "": return false
		if id != "" and (slot == "face" or id != "01"): return false
	return true


func set_glow(on: bool) -> void:
	glow_target = 1.0 if on else 0.0


func _ground_h() -> float:
	return Prop.HERO_CELL.x / 4.0 * zoom * 0.2 + 2.0


func _process(delta: float) -> void:
	phase += delta
	glow = move_toward(glow, glow_target, delta * 4.0)
	queue_redraw()
	_ground_layer.queue_redraw()


func _foot() -> Vector2:
	return Vector2(size.x * 0.5, size.y - (_ground_h() if ground else 0.0))


func _draw() -> void:
	if not hero.has("walk"): return
	var foot := _foot()
	# 屏幕上一个本地单位占几个屏幕像素（界面放大、手账缩放、本子翻开的动画都算进去）
	var xf := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var px: float = xf.get_scale().x
	if use_hd and hd != null and (facing == 0 or not walking):
		_draw_hd(foot, xf, px)
		return
	var shown := zoom / 4.0 * px  # 原来一个源像素占几个屏幕像素
	var whole := maxf(1.0, roundf(shown))
	var crisp := shown >= 0.9 and px > 0.0  # 0.9～1 倍的（1080p 读档卡片小头像 0.975 倍）也按 1 倍画
	var want_filter := CanvasItem.TEXTURE_FILTER_NEAREST if crisp else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if texture_filter != want_filter: texture_filter = want_filter
	_pixel_zoom = whole * 4.0 / px if crisp else zoom
	var cell := Prop.HERO_CELL / 4.0 * _pixel_zoom
	var body: Texture2D = hero.walk.body
	var n := maxi(1, int(round(body.get_width() / Prop.HERO_CELL.x)))
	var frame := int(phase * 7.0) % n if walking else 0
	var at := Vector2(foot.x - cell.x * 0.5, foot.y - cell.y + cell.y * 0.04)
	if crisp: at = ((xf * at).round() - xf.origin) / px  # 左上角对齐整屏幕像素
	else: at = at.round()
	var dest := Rect2(at, cell)
	if facing == 1: _draw_lamp(foot)  # 朝上：灯笼在身后
	for layer in Prop.HERO_LAYERS:
		if hero.walk.has(layer): draw_texture_rect_region(hero.walk[layer], dest, Rect2(Vector2(frame, facing) * Prop.HERO_CELL, Prop.HERO_CELL), tints.get(layer, Color.WHITE))
	if facing != 1: _draw_lamp(foot)


## 高清图：和像素版同一个位置、同一个大小（格子按 zoom 算），从 3.75 倍的大图平滑缩小（屏幕上最大 3.6 倍：2560×1440 的选人物页）；左上角对齐整屏幕像素，免得半个像素的偏移把线条抹糊
func _draw_hd(foot: Vector2, xf: Transform2D, px: float) -> void:
	if texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS: texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_pixel_zoom = zoom
	var cell := Prop.HERO_CELL / 4.0 * zoom
	var src_cell := Vector2(hd.get_width() / float(HD_COLS), hd.get_height() / 2.0)
	var at := Vector2(foot.x - cell.x * 0.5, foot.y - cell.y + cell.y * 0.04)
	if px > 0.0: at = ((xf * at).round() - xf.origin) / px
	var src := Vector2(int(phase * 7.0) % HD_COLS, 0) if walking else Vector2(clampi(facing, 0, 3), 1)
	if facing == 1: _draw_lamp(foot)  # 朝上：灯笼在身后
	draw_texture_rect_region(hd, Rect2(at, cell), Rect2(src * src_cell, src_cell))
	if facing != 1: _draw_lamp(foot)


## 腰间的灯笼：脚底往上 11、往挂的那一边 5.5 个世界单位（一个世界单位 = zoom 像素），高 8 单位，走路时轻晃
func _draw_lamp(foot: Vector2) -> void:
	if lamp_tex == null: return
	var side := -1.0 if facing in [1, 2] else 1.0
	var hook := foot + Vector2(4.2 * side, -12.0) * _pixel_zoom  # 挂在腰带上、灯笼垂到胯边
	var h := 6.5 * _pixel_zoom
	var w := h * lamp_tex.get_width() / lamp_tex.get_height()
	draw_set_transform(hook, deg_to_rad(1.5 * (6.0 * sin(phase * 9.0) if walking else 2.0 * sin(phase * 2.2))))
	draw_texture_rect(lamp_tex, Rect2(Vector2(-w / 2, 0.6 * _pixel_zoom), Vector2(w, h)), false)
	draw_set_transform(Vector2.ZERO)


## 脚下的一小片草地（椭圆、边上几簇草）；选中时外面一圈暖光。
func _draw_ground(ci: CanvasItem, foot: Vector2, w: float) -> void:
	var rx := w * 0.62
	var ry := w * 0.17
	var art := UiSkin.tex("ur_grass_patch")
	if glow > 0.01:
		for k in 4:
			_ellipse(ci, foot, rx * (1.18 + k * 0.1), ry * (1.5 + k * 0.25), Color(1.0, 0.86, 0.45, 0.12 * glow * (4 - k) * (0.85 + 0.15 * sin(phase * 3.0))))
	if art != null:
		var h := rx * 2.0 * art.get_height() / art.get_width()
		ci.draw_texture_rect(art, Rect2(foot - Vector2(rx, h * 0.5), Vector2(rx * 2.0, h)), false)
		return
	_ellipse(ci, foot + Vector2(0, 1), rx, ry, Color(0.36, 0.5, 0.2, 0.35))
	_ellipse(ci, foot, rx, ry, Color("9cc46a"))
	_ellipse(ci, foot - Vector2(0, ry * 0.15), rx * 0.86, ry * 0.7, Color("b2d37c"))
	var green := Color("6f9a3f")
	for i in 9:
		var a := PI * (0.08 + 0.84 * i / 8.0)
		var at := foot + Vector2(-cos(a) * rx * 0.96, sin(a) * ry * 0.7)
		var tall := ry * (0.55 + 0.35 * float((i * 7) % 3) / 2.0)
		ci.draw_line(at, at + Vector2(-tall * 0.3, -tall), green, maxf(1.0, w / 40.0), true)
		ci.draw_line(at, at + Vector2(tall * 0.3, -tall * 0.85), green, maxf(1.0, w / 40.0), true)


func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)
