extends SceneTree
## 新农场（村子东边，2026-11-05）：用户删了旧农场、把商店街 C 图块版做成正式世界后，要第二张图块版地图和商店街连着，
## 定为村子东边的新农场（商店街东口本来就通往农场）。按地图格式（docs/systems/地图格式.md）生成场景 farm_map.tscn：
## 布局（格子坐标，全是暂定）写在下面的常量里；地面、林子、池塘、篱笆、点位、触发点、属性改写、区域由脚本生成；
## 自己家、温室、畜棚、出货箱用 art_work/farm_20261105/buildings/ 里处理好的图（prepare_farm_art.gd），还没画好的先空着；
## 树、灌木、篱笆、草叶、水岸、地面纹理照用商店街的素材（同一套画风）。新存的图块放 assets/map_farm/spring/。
## 以后可以直接在编辑器里改 farm_map.tscn；重跑这个会覆盖编辑器里的改动。
## Godot_console --headless --path . --script res://tools/art/farm_tilemap/build_farm_map.gd ，跑完再导入一次（--import）。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const MapObject := preload("res://tools/art/map_format/map_object.gd")
const OUT := "res://tools/art/farm_tilemap/farm_map.tscn"
const SIZE := Vector2i(80, 65)
const VIL := "res://assets/map_village_c/spring/"
const ART := "res://assets/map_farm/spring/"
const BUILDINGS := "res://art_work/farm_20261105/buildings/"
const TS := "res://tools/art/map_format/tilesets/"
const SHADOW := Color(0.05, 0.12, 0.08)

# ---------- 布局（格子坐标，暂定） ----------
## 西口（接商店街东口）和进来的泥路：路宽 3 格，从西边一直通到自己家门前。
const EXIT_WEST := Rect2i(0, 18, 1, 3)
## 西口进来的路往东一直通到畜棚，家门口、畜棚门口各接一段；畜棚那段再往南拐到东边田所牧场的门。
const PATHS := [Rect2i(0, 18, 57, 3), Rect2i(39, 14, 3, 4), Rect2i(54, 13, 3, 5), Rect2i(54, 21, 3, 8), Rect2i(54, 29, 26, 3)]
## 房子：door 是门所在的格（房子最下一排），frac 是门中线在图片宽度上的位置；图片底边对齐门那一行的下沿。
const HOUSES := [
	{"name": "自己家", "file": "farmhouse", "door": Vector2i(40, 13), "frac": 0.507, "yard": Rect2i(35, 13, 11, 2)},
	{"name": "温室", "file": "greenhouse", "door": Vector2i(20, 12), "frac": 0.502, "yard": Rect2i(16, 12, 9, 2)},
	{"name": "畜棚", "file": "animal_shed", "door": Vector2i(62, 12), "frac": 0.502, "yard": Rect2i(57, 12, 10, 2)},
]
## 温室苗床（温室作物不分季节，同旧农场的 GREENHOUSE_RECT）、畜栏、六个果树位、出货箱、邮筒（都同 runtime/clear_farm_map.gd）。
const GREENHOUSE_BEDS := Rect2i(16, 14, 8, 3)
const PEN := Rect2i(59, 14, 6, 3)
const ORCHARD := [Vector2i(26, 23), Vector2i(29, 23), Vector2i(32, 23), Vector2i(26, 26), Vector2i(29, 26), Vector2i(32, 26)]
const BIN_FOOT := Vector2(704, 238)
const MAILBOX := Vector2i(34, 14)
## 东边田所牧场的门（不是出口，牧场在林子外面）：门口的路和告示牌。
const RANCH_GATE := Vector2i(77, 30)
## 池塘（石岸，农场池塘的鱼）：椭圆加起伏。
const POND_CENTER := Vector2(14.0, 48.0)
const POND_RADIUS := Vector2(6.2, 4.2)

var m: Node2D
var ground: TileMapLayer
var walk: TileMapLayer
var use: TileMapLayer
var areas_layer: TileMapLayer
var world: Node2D
var shadows: Node2D
var rng := RandomNumberGenerator.new()
var _baked := {}
var _sway: ShaderMaterial
var _grad: GradientTexture2D
var _interior := PackedByteArray()
var _depth := PackedFloat32Array()
var _kind := PackedInt32Array()


func _initialize() -> void:
	rng.seed = 20261105
	m = Builder.empty_map(SIZE, "farm", "农场")
	m.decor_rules = false   # 退出世界的旧测试农场：挡路照这里自己涂的，不按背景规则表补（2026-11-15）
	m.allow_till = true
	m.allow_place = true
	m.allow_build = true
	_setup_ground_nodes()
	ground = m.get_node("地面/地面数据")
	walk = m.get_node("属性/改写·走路")
	use = m.get_node("属性/改写·用途")
	areas_layer = m.get_node("区域")
	world = m.get_node("摆设")
	shadows = m.get_node("阴影")
	_sway = ShaderMaterial.new()
	_sway.shader = load("res://tools/art/map_format/tree_sway.gdshader")
	_sway.set_shader_parameter("amplitude_px", 3.0)
	_sway.set_shader_parameter("anchor_line", 0.74)
	_sway.set_shader_parameter("speed", 1.0)
	_grad = GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(SHADOW, 1.0))
	g.set_color(1, Color(SHADOW, 0.0))
	_grad.gradient = g
	_grad.fill = GradientTexture2D.FILL_RADIAL
	_grad.fill_from = Vector2(0.5, 0.5)
	_grad.fill_to = Vector2(1.0, 0.5)
	_layout_interior()
	_paint_ground()
	_buildings()
	_forest()
	_pond_reeds()
	_fences_and_props()
	_tufts()
	_overrides()
	_points_and_triggers()
	print("FARM ", Builder.save(m, OUT))
	quit()


## 地面、地砖、耕地三个节点换成商店街那一套纹理（草、泥路、石板、水、石岸，干湿耕地）。
func _setup_ground_nodes() -> void:
	for n in ["地面", "玩家地砖", "耕地"]:
		var g: Node = m.get_node(n)
		g.grass_tex = load(VIL + "ground_lawn.png")
		g.dirt_tex = load(VIL + "ground_dirt.png")
		g.stone_tex = load(VIL + "ground_paving_stone.png")
	var gr: Node = m.get_node("地面")
	gr.water_tex = load(VIL + "water_tile.png")
	gr.water_mask = load(VIL + "water_mask.png")
	gr.water_edge = load(VIL + "water_edge.png")
	gr.stone_water_mask = load(VIL + "stone_water_mask.png")
	gr.stone_water_edge = load(VIL + "stone_water_edge.png")
	var soil: Node = m.get_node("耕地")
	soil.soil_dry_tex = load(VIL + "soil_dry_tile.png")
	soil.soil_wet_tex = load(VIL + "soil_wet_tile.png")


# ---------- 能走的范围（四周成片林子，边缘起伏） ----------

func _top(x: int) -> int:
	return 4 + roundi(1.4 * sin(x * 0.35) + 0.9 * sin(x * 0.13 + 1.7))


func _bottom(x: int) -> int:
	return 59 - roundi(1.4 * sin(x * 0.29 + 0.5) + 1.0 * sin(x * 0.11 + 2.3))


func _left(y: int) -> int:
	if y >= EXIT_WEST.position.y - 1 and y <= EXIT_WEST.end.y:
		return 0
	return 4 + roundi(1.4 * sin(y * 0.31 + 0.9) + 0.9 * sin(y * 0.12))


func _right(y: int) -> int:
	if y >= RANCH_GATE.y - 1 and y <= RANCH_GATE.y + 1:
		return SIZE.x - 1
	return 75 - roundi(1.4 * sin(y * 0.27 + 2.1) + 0.9 * sin(y * 0.15 + 0.4))


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < SIZE.x and c.y < SIZE.y and _interior[c.y * SIZE.x + c.x] == 1


## 每格是不是能走的地（不是林子）；林子每格到能走的地有多远（单位）。
func _layout_interior() -> void:
	_interior.resize(SIZE.x * SIZE.y)
	for y in SIZE.y:
		for x in SIZE.x:
			_interior[y * SIZE.x + x] = 1 if x >= _left(y) and x <= _right(y) and y >= _top(x) and y <= _bottom(x) else 0
	# 林子里每格到最近能走格的距离（格，八邻域近似）
	_depth.resize(SIZE.x * SIZE.y)
	var q := []
	for i in SIZE.x * SIZE.y:
		_depth[i] = 0.0 if _interior[i] == 1 else INF
		if _interior[i] == 1:
			q.append(i)
	var head := 0
	while head < q.size():
		var i: int = q[head]
		head += 1
		var cx := i % SIZE.x
		var cy := i / SIZE.x
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var nx: int = cx + d.x
			var ny: int = cy + d.y
			if nx < 0 or ny < 0 or nx >= SIZE.x or ny >= SIZE.y:
				continue
			var j := ny * SIZE.x + nx
			var step := 1.414 if d.x != 0 and d.y != 0 else 1.0
			if _depth[j] > _depth[i] + step:
				_depth[j] = _depth[i] + step
				q.append(j)


## 林子外（地图外）的点到能走的地的距离（单位），按最近的格算。
func _forest_depth(p: Vector2) -> float:
	var c := Vector2i((p / Defs.TILE).floor())
	if c.x >= 0 and c.y >= 0 and c.x < SIZE.x and c.y < SIZE.y:
		return _depth[c.y * SIZE.x + c.x] * Defs.TILE
	var cl := Vector2i(clampi(c.x, 0, SIZE.x - 1), clampi(c.y, 0, SIZE.y - 1))
	return _depth[cl.y * SIZE.x + cl.x] * Defs.TILE + (Vector2(c) - Vector2(cl)).length() * Defs.TILE


# ---------- 地面 ----------

const G_GRASS := 0
const G_LUSH := 1
const G_DIRT := 2
const G_SOIL := 3
const G_POND := 6


func _in_pond(c: Vector2i) -> bool:
	var p := Vector2(c) + Vector2(0.5, 0.5) - POND_CENTER
	var a := atan2(p.y, p.x)
	var r := 1.0 + 0.12 * sin(a * 3.0 + 0.7) + 0.08 * sin(a * 5.0 + 2.0)
	return (p / POND_RADIUS).length() < r


func _paint_ground() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.09
	_kind.resize(SIZE.x * SIZE.y)
	for y in SIZE.y:
		for x in SIZE.x:
			var c := Vector2i(x, y)
			var k := G_GRASS
			if not inside(c):
				k = G_LUSH
			elif _in_pond(c):
				k = G_POND
			elif noise.get_noise_2d(x, y) > 0.28 or _depth_near_forest(c) <= 1:
				k = G_LUSH
			_kind[y * SIZE.x + x] = k
	for r in PATHS:
		_fill_kind(r, G_DIRT)
	for h in HOUSES:
		_fill_kind(h.yard, G_DIRT)
	_fill_kind(GREENHOUSE_BEDS, G_SOIL)
	# 果树位画成一小块菜地（种树的坑），一眼看得出在哪种
	for c in ORCHARD:
		_kind[c.y * SIZE.x + c.x] = G_SOIL
	for y in SIZE.y:
		for x in SIZE.x:
			ground.set_cell(Vector2i(x, y), 0, Defs.atlas_coords(_kind[y * SIZE.x + x]))


func _fill_kind(r: Rect2i, k: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if x >= 0 and y >= 0 and x < SIZE.x and y < SIZE.y and inside(Vector2i(x, y)):
				_kind[y * SIZE.x + x] = k


## 能走的格离林子几格（贴着林子为 1）。
func _depth_near_forest(c: Vector2i) -> int:
	for r in range(1, 3):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if n.x >= 0 and n.y >= 0 and n.x < SIZE.x and n.y < SIZE.y and not inside(n):
					return r
	return 9


# ---------- 贴图 ----------

func _bake_img(img: Image, tname: String) -> Texture2D:
	if _baked.has(tname):
		return _baked[tname]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ART))
	var path := ART + tname + ".png"
	img.save_png(ProjectSettings.globalize_path(path))
	var t := ImageTexture.create_from_image(img)
	t.take_over_path(path)
	_baked[tname] = t
	return t


## 摆设层的单件小图：position 是脚底，offset 让图片底边中点落在脚底（同商店街）。
func _object(tex: Texture2D, foot: Vector2, block := Rect2i(), parent: Node = null, tname := "") -> Sprite2D:
	var s := Sprite2D.new()
	s.set_script(MapObject)
	s.name = "%s_%d" % [tname if tname != "" else tex.resource_path.get_file().get_basename(), (parent if parent != null else world).get_child_count()]
	s.texture = tex
	s.centered = false
	s.scale = Vector2.ONE / Defs.PPU
	s.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height() + 1.0)
	s.position = foot
	s.block = block
	(parent if parent != null else world).add_child(s)
	return s


## 落地影子（§12.4）：横向椭圆往外渐隐。
func _shadow(foot: Vector2, width: float, height: float, alpha: float, lift := 0.0) -> void:
	var s := Sprite2D.new()
	s.texture = _grad
	s.scale = Vector2(width, height) / 64.0
	s.position = foot - Vector2(0, lift)
	s.modulate.a = alpha
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shadows.add_child(s)


# ---------- 房子（墙身进墙身层挡路，上面几行进屋顶层盖住人） ----------

func _buildings() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(Defs.PX, Defs.PX)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "block")
	ts.set_custom_data_layer_type(0, TYPE_BOOL)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(1, "name")
	ts.set_custom_data_layer_type(1, TYPE_STRING)
	var walls: TileMapLayer = m.get_node("墙身")
	var roofs: TileMapLayer = m.get_node("屋顶")
	walls.tile_set = ts
	roofs.tile_set = ts
	var sid := 1
	for h in HOUSES:
		var file := ProjectSettings.globalize_path(BUILDINGS + h.file + ".png")
		if not FileAccess.file_exists(file):
			print("FARM 还没有 %s 的图，先空着" % h.name)
			continue
		var img := Image.load_from_file(file)
		var door: Vector2i = h.door
		var left_px := door.x * Defs.PX + Defs.PX / 2 - roundi(float(h.frac) * img.get_width())
		var bottom_px := (door.y + 1) * Defs.PX
		var top_px := bottom_px - img.get_height()
		var c0 := floori(left_px / float(Defs.PX))
		var r0 := floori(top_px / float(Defs.PX))
		var cols := ceili((left_px + img.get_width() - c0 * Defs.PX) / float(Defs.PX))
		var rows := door.y + 1 - r0
		var canvas := Image.create_empty(cols * Defs.PX, rows * Defs.PX, false, Image.FORMAT_RGBA8)
		canvas.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(left_px - c0 * Defs.PX, top_px - r0 * Defs.PX))
		var wall := maxi(2, ceili(rows * 0.55))
		var src := TileSetAtlasSource.new()
		src.texture = _bake_img(canvas, "house_tiles_" + str(h.file))
		src.texture_region_size = Vector2i(Defs.PX, Defs.PX)
		ts.add_source(src, sid)
		for r in rows:
			for c in cols:
				var block_img := canvas.get_region(Rect2i(c * Defs.PX, r * Defs.PX, Defs.PX, Defs.PX))
				if block_img.is_invisible():
					continue
				var is_wall := r >= rows - wall
				src.create_tile(Vector2i(c, r))
				var td := src.get_tile_data(Vector2i(c, r), 0)
				td.set_custom_data("block", is_wall and _cover(block_img) > 0.4)
				td.set_custom_data("name", str(h.name))
				(walls if is_wall else roofs).set_cell(Vector2i(c0 + c, r0 + r), sid, Vector2i(c, r))
		_house_shadow(canvas, Vector2(c0, r0) * Defs.TILE, str(h.file))
		sid += 1
	# 出货箱（能互动：出货），邮筒
	var bin := ProjectSettings.globalize_path(BUILDINGS + "shipping_bin.png")
	if FileAccess.file_exists(bin):
		var t := _bake_img(Image.load_from_file(bin), "shipping_bin")
		var o := _object(t, BIN_FOOT, Rect2i(-1, 0, 2, 1), null, "出货箱")
		o.item_id = "shipping_bin"
		_shadow(BIN_FOOT, t.get_width() / 4.0 * 0.8, 5.0, 0.2)
	_object(load(VIL + "mailbox_h116.png"), Vector2(MAILBOX) * Defs.TILE + Vector2(8, 15), Rect2i(0, 0, 1, 1), null, "邮筒")


func _cover(img: Image) -> float:
	var n := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			if img.get_pixel(x, y).a > 0.5:
				n += 1
	return n / float((img.get_width() / 2) * (img.get_height() / 2))


## 房子的接触阴影（§11）：按房子图每一列最下面的不透明像素往下渐隐，墙脚两侧淡一些。
func _house_shadow(canvas: Image, at: Vector2, file: String) -> void:
	var w := canvas.get_width()
	var h := canvas.get_height()
	var extra := 14 * 4
	var img := Image.create_empty(w + 2 * extra, h + extra, false, Image.FORMAT_RGBA8)
	for x in w:
		var bottom := -1
		for y in range(h - 1, -1, -1):
			if canvas.get_pixel(x, y).a > 0.5:
				bottom = y
				break
		if bottom < 0:
			continue
		for d in range(0, extra + (h - 1 - bottom)):
			var du := d / 4.0
			var a := 0.6 * (1.0 - smoothstep(0.0, 5.0, du)) + 0.16 * (1.0 - smoothstep(0.0, 13.0, du))
			var y := bottom + 1 + d
			if y < img.get_height():
				img.set_pixel(x + extra, y, Color(SHADOW, a))
	var s := Sprite2D.new()
	s.texture = _bake_img(img, "shadow_" + file)
	s.centered = false
	s.scale = Vector2.ONE / Defs.PPU
	s.position = at - Vector2(extra / 4.0, 0)
	shadows.add_child(s)


# ---------- 林子（§12.2：一种树、两种高度，交错密排，越往里越暗越偏蓝绿） ----------

func _forest() -> void:
	var big: Texture2D = load(VIL + "img_316x352_8d6c52f7.png")
	var small: Texture2D = load(VIL + "img_287x320_8a5e7bb1.png")
	var row := 0
	var y := -10.0
	while y < SIZE.y * Defs.TILE + 40:
		var x := -20.0 + (20.0 if row % 2 == 1 else 0.0)
		while x < SIZE.x * Defs.TILE + 40:
			var p := Vector2(x + rng.randf_range(-11, 11), y + rng.randf_range(-6, 6))
			var depth := _forest_depth(p)
			if depth >= 10.0:
				var tex: Texture2D = big if rng.randf() < 0.5 else small
				var tree := _object(tex, p, Rect2i(), null, "林子")
				tree.material = _sway
				var k := clampf((depth - 10.0) / 60.0, 0.0, 1.0)
				tree.modulate = Color(1, 1, 1).lerp(Color(0.5, 0.62, 0.62), k)
				tree.flip_h = k > 0.3 and rng.randf() < 0.5
				if depth < 34.0:
					_shadow(p, tex.get_width() / 4.0 * 0.55, 14.0, 0.3, 2.0)
			x += 40.0
		y += 24.0
		row += 1
	# 林缘底下一排灌木盖住树脚（在林子那一侧，本来就挡路）
	var shrubs: Array = [load(VIL + "shrub_round_h142.png"), load(VIL + "bush_dense_h116.png")]
	for cy in SIZE.y:
		for cx in SIZE.x:
			var c := Vector2i(cx, cy)
			if inside(c) or _depth[cy * SIZE.x + cx] > 1.0 or (cx + cy * 3) % 3 != 0:
				continue
			var foot := Vector2(c) * Defs.TILE + Vector2(8 + rng.randf_range(-3, 3), 14)
			var tex: Texture2D = shrubs[rng.randi() % shrubs.size()]
			_object(tex, foot, Rect2i(), null, "林缘灌木")
			_shadow(foot, tex.get_width() / 4.0 * 0.8, 5.0, 0.2)


func _pond_reeds() -> void:
	var reeds: Texture2D = load(VIL + "reeds_tall_h128.png")
	var placed := 0
	for c in [Vector2i(9, 44), Vector2i(17, 45), Vector2i(19, 50), Vector2i(8, 51)]:
		if inside(c) and not _in_pond(c):
			_object(reeds, Vector2(c) * Defs.TILE + Vector2(8, 15), Rect2i(), null, "芦苇")
			placed += 1


# ---------- 篱笆、路牌 ----------

func _fences_and_props() -> void:
	var fence_h: Texture2D = load(VIL + "fence_wood_h116.png")
	var fence_v: Texture2D = load(VIL + "fence_v_h192.png")
	# 畜栏：左右两道竖篱笆（畜栏那三行），下面一道横篱笆从左柱接到右柱（按篱笆图的实际宽度一段接一段），上面接畜棚门口
	var left := (PEN.position.x - 1) * Defs.TILE + 8.0
	var right := PEN.end.x * Defs.TILE + 8.0
	for x in [left, right]:
		_object(fence_v, Vector2(x, (PEN.end.y - 1) * Defs.TILE + 15), Rect2i(0, -2, 1, 3), null, "畜栏篱笆")
	var piece := fence_h.get_width() / Defs.PPU
	var n := ceili((right - left) / piece)
	for i in n:
		var cx := left + (right - left) * (i + 0.5) / n
		_object(fence_h, Vector2(cx, PEN.end.y * Defs.TILE + 15), Rect2i(-1, 0, 3, 1), null, "畜栏篱笆")
	# 东边牧场门：竖篱笆挡住路的尽头，旁边告示牌
	_object(fence_v, Vector2((SIZE.x - 1) * Defs.TILE + 8, (RANCH_GATE.y + 1) * Defs.TILE + 15), Rect2i(0, -2, 1, 3), null, "牧场门")
	var sign: Texture2D = load(VIL + "signpost_h171.png")
	_object(sign, Vector2(RANCH_GATE + Vector2i(-2, -2)) * Defs.TILE + Vector2(8, 15), Rect2i(0, 0, 1, 1), null, "牧场路牌")
	_object(sign, Vector2(3, 16) * Defs.TILE + Vector2(8, 15), Rect2i(0, 0, 1, 1), null, "商店街路牌")
	# 房前屋后按用途成组（§12.3），都放在本来不能耕的格上：家西墙边雨水桶，温室东边雨水桶，畜棚东边木箱和木料
	var barrel: Texture2D = load(VIL + "rain_barrel_h115.png")
	for c in [Vector2i(34, 12), Vector2i(25, 12)]:
		_object(barrel, Vector2(c) * Defs.TILE + Vector2(8, 15), Rect2i(0, 0, 1, 1), null, "雨水桶")
		_shadow(Vector2(c) * Defs.TILE + Vector2(8, 15), barrel.get_width() / 4.0 * 0.8, 5.0, 0.2)
	var crates: Texture2D = load(VIL + "crates_h93.png")
	_object(crates, Vector2(67, 12) * Defs.TILE + Vector2(8, 15), Rect2i(0, 0, 1, 1), null, "木箱")
	_shadow(Vector2(67, 12) * Defs.TILE + Vector2(8, 15), crates.get_width() / 4.0 * 0.8, 5.0, 0.2)
	var logs: Texture2D = load(VIL + "lumber_logs_h127.png")
	_object(logs, Vector2(67, 10) * Defs.TILE + Vector2(8, 15), Rect2i(-1, 0, 2, 1), null, "木料")
	_shadow(Vector2(67, 10) * Defs.TILE + Vector2(8, 15), logs.get_width() / 4.0 * 0.8, 5.0, 0.2)


# ---------- 草叶（§13：小、贴地、只撒在草上） ----------

func _tufts() -> void:
	var texs: Array = [load(VIL + "tuft_grass_a_h44.png"), load(VIL + "tuft_grass_b_h44.png"), load(VIL + "tuft_clover_h44.png"), load(VIL + "tuft_flower_white_h44.png")]
	var n := 0
	var tries := 0
	while n < 150 and tries < 5000:
		tries += 1
		var c := Vector2i(rng.randi_range(2, SIZE.x - 3), rng.randi_range(2, SIZE.y - 3))
		var k := _kind[c.y * SIZE.x + c.x]
		if not inside(c) or not (k == G_GRASS or k == G_LUSH) or _near_structure(c):
			continue
		# 放在贴地层：锄地、铺地砖时地图会把这格的草叶藏起来
		_object(texs[rng.randi() % texs.size()], Vector2(c) * Defs.TILE + Vector2(rng.randf_range(3, 13), rng.randf_range(8, 15)), Rect2i(), m.get_node("贴地"), "草叶")
		n += 1


func _near_structure(c: Vector2i) -> bool:
	for h in HOUSES:
		if Rect2i(h.yard).grow(2).has_point(c) or Rect2i(h.door - Vector2i(6, 8), Vector2i(13, 9)).has_point(c):
			return true
	return PEN.grow(2).has_point(c) or _in_pond(c) or _in_pond(c + Vector2i(0, 1))


# ---------- 属性改写、区域 ----------

func _overrides() -> void:
	var block_id := _override_coords("block")
	var till_id := _override_coords("till")
	var no_till := _override_coords("no_till")
	var field := _area_coords("field")
	var wood := _area_coords("forest")
	var shore := _area_coords("waterside")
	for y in SIZE.y:
		for x in SIZE.x:
			var c := Vector2i(x, y)
			if not inside(c):
				walk.set_cell(c, 0, block_id)
				areas_layer.set_cell(c, 0, wood)
				continue
			var k := _kind[y * SIZE.x + x]
			if k == G_POND or _in_pond(c + Vector2i(1, 0)) or _in_pond(c - Vector2i(1, 0)) or _in_pond(c + Vector2i(0, 1)) or _in_pond(c - Vector2i(0, 1)):
				areas_layer.set_cell(c, 0, shore)
				continue
			if (k == G_GRASS or k == G_LUSH) and _depth_near_forest(c) > 1 and not _near_structure_for_till(c):
				use.set_cell(c, 0, till_id)
				areas_layer.set_cell(c, 0, field)
	for c in ORCHARD:
		use.set_cell(c, 0, no_till)
	for y in range(GREENHOUSE_BEDS.position.y, GREENHOUSE_BEDS.end.y):
		for x in range(GREENHOUSE_BEDS.position.x, GREENHOUSE_BEDS.end.x):
			use.set_cell(Vector2i(x, y), 0, till_id)
	# 西口那一列（地图最左边）留着能走，人走进去换图
	for y in range(EXIT_WEST.position.y, EXIT_WEST.end.y):
		walk.erase_cell(Vector2i(0, y))


## 房子四周一格、畜栏、果树位一圈不让耕（耕地离房子太近不好走）。
func _near_structure_for_till(c: Vector2i) -> bool:
	for h in HOUSES:
		if Rect2i(h.door - Vector2i(6, 8), Vector2i(13, 10)).has_point(c):
			return true
	if PEN.grow(1).has_point(c):
		return true
	for o in ORCHARD:
		if absi(o.x - c.x) <= 1 and absi(o.y - c.y) <= 1:
			return true
	return absi(c.x - MAILBOX.x) <= 1 and absi(c.y - MAILBOX.y) <= 1


func _override_coords(id: String) -> Vector2i:
	var c := Defs.override_coords(id)
	if c.x < 0:
		push_error("没有属性改写 " + id)
	return c


func _area_coords(id: String) -> Vector2i:
	return Defs.atlas_coords(Defs.find(Defs.AREAS, id))


# ---------- 点位、触发点 ----------

func _points_and_triggers() -> void:
	var house: Dictionary = HOUSES[0]
	var door_front := (Vector2(house.door) + Vector2(0.5, 1.6)) * Defs.TILE
	Builder.point(m, "到达点", "开场·家门口", door_front)
	Builder.point(m, "到达点", "从商店街来", Vector2(2.5, 19.5) * Defs.TILE)
	Builder.point(m, "到达点", "从家里出来", door_front)
	Builder.point(m, "地点", "家门口", (Vector2(house.door) + Vector2(0.5, 1.0)) * Defs.TILE)
	Builder.point(m, "地点", "出货箱", BIN_FOOT)
	Builder.point(m, "地点", "田所牧场门口", (Vector2(RANCH_GATE) + Vector2(0.5, 0.5)) * Defs.TILE)
	Builder.point(m, "地点", "畜栏", Rect2(Vector2(PEN.position) * Defs.TILE, Vector2(PEN.size) * Defs.TILE).get_center())
	Builder.point(m, "地点", "温室苗床", Rect2(Vector2(GREENHOUSE_BEDS.position) * Defs.TILE, Vector2(GREENHOUSE_BEDS.size) * Defs.TILE).get_center())
	Builder.point(m, "地点", "池塘边", (POND_CENTER + Vector2(0, POND_RADIUS.y + 1.2)) * Defs.TILE)
	for i in ORCHARD.size():
		Builder.point(m, "地点", "果树位%d" % (i + 1), (Vector2(ORCHARD[i]) + Vector2(0.5, 0.5)) * Defs.TILE)
	Builder.point(m, "烟囱", "自己家", (Vector2(house.door) + Vector2(3.4, -5.6)) * Defs.TILE)
	Builder.point(m, "窗户光", "自己家西窗", (Vector2(house.door) + Vector2(-2.3, -1.8)) * Defs.TILE)
	Builder.point(m, "窗户光", "自己家东窗", (Vector2(house.door) + Vector2(2.6, -1.8)) * Defs.TILE)
	Builder.trigger(m, "出口", EXIT_WEST.position, EXIT_WEST.size, "village_center_c", "农场入口", "")
	Builder.trigger(m, "门", house.door, Vector2i(1, 1), "自己家", "进门", "")
	Builder.trigger(m, "查看", MAILBOX, Vector2i(1, 1), "", "", "邮筒（暂定）")
