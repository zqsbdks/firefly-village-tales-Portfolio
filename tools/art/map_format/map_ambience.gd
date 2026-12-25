extends Node2D
## 地图上的小动静（2026-11-13，用户：地图上能动的东西多一点）：ui/clear_farm/farm.gd 给每张户外图块版地图挂一个，进图后自己看图摆。
## 只画东西，不挡路、不碰存档和结算；时间、天气、风、玩家位置、减少动态效果读 map_env.gd。只在镜头里冒，每样有上限（CAP）。
## - 水：池塘偶尔冒涟漪（鱼吐泡），下雨时所有水面都是雨点涟漪；河面、海面的流动是水面着色器本身（water_tile.gdshader）。
##   涟漪画在单独的水面层（_water，地图根节点下“玩家地砖”层前面），桥、码头、崖、影子都压在它上面；桥面、码头（水上能走的格）不刷涟漪
##   （2026-11-14 用户看钓鱼录像：商店街河上木桥的桥面上冒波纹——原来涟漪画在“贴地”层，比“桥码头”层高，桥下的水格也会刷）。
## - 草：长草、小草随风轻摆、人走过让开（grass_sway.gdshader）；边上的大灌木轻轻摇（tree_sway.gdshader 小幅度）。作物在 farm.gd 的作物画布上摇（crop_sway.gdshader）。
## - 小动物：白天草地、泥地上的麻雀，人走近就飞走。下雨不出来。（红蜻蜓、萤火虫 2026-11-14 用户不要了：看着像能捉的虫，同屏上限设 0，代码留着）
##   放不放鸟看地图标签 tags（farm.gd 挂节点时从 runtime/clear_world.gd 的 map_tags 给）：2026-11-15 用户看钓鱼录像“麻雀太多了，山洞里也都是麻雀”，
##   改成麻雀只在村子、商店街、农场、田野、牧场（SPARROW_TAGS），洞里、室内一只鸟都不放，海边不放麻雀放海鸥；一屏最多一小群（2～4 只挤在一起），
##   飞走以后隔一阵才来下一群，平均只数是原来的三分之一左右。加新图只在登记里写标签，不用改这里。
## - 灯：石灯笼天黑点火（house_fx.gd 的 lantern）。
## - 布帘：店门口画在房子图上的布帘随风摆（noren_sway.gdshader，NOREN 表框出布帘在图上的位置）。
## - 季节：春天樱树下飘花瓣，秋天枫树、银杏这些树下飘落叶，只在对应的树附近；风大飘得多、斜。
## - 随风转、摆的摆设（新图 assets/map_world/ambience/，切图 art_work/map_ambience_20261113/cut.py）：有小孩的人家门口、地藏前的纸风车，春天有小男孩的人家挂鲤鱼旗，
##   店门口、拜殿两边的竖旗；牧场的水车轮子一直转。风大转得快、摆得大。房子图上画了风铃的（风铃巷几栋），签纸随风摆（同布帘）。
## - 蝴蝶（2026-11-14 用户：不要装饰用的蝴蝶——看着像能捉的虫，同屏上限 CAP.butterfly 设成 0，代码留着）、海鸥（有海的图：天上飞过、岸上站着，人走近飞走）、海边浪花（海和陆地交界的横岸线上一层层涌上来再退）。
## 小图借标题画面的（assets/ui/title/sprites/，麻雀、蜻蜓、花瓣落叶）。

const Env := preload("res://tools/art/map_format/map_env.gd")
const HouseFx := preload("res://tools/art/map_format/house_fx.gd")
const GRASS_SHADER := preload("res://tools/art/map_format/grass_sway.gdshader")
const TREE_SHADER := preload("res://tools/art/map_format/tree_sway.gdshader")
const SPR := "res://assets/ui/title/sprites/"
## 同屏上限。
const CAP := {"ripple": 8, "rain_ripple": 22, "sparrow": 4, "dragonfly": 0, "firefly": 0, "petal": 40, "butterfly": 0, "gull_fly": 3, "gull_stand": 4}
## 按地图标签放鸟（2026-11-15）：有这些标签之一才放麻雀；有 BIRDLESS_TAGS 的一只鸟都不放；海边（coast）不放麻雀，有海岸线时放海鸥。
## 没写标签的图（工具里的预览图）不放麻雀，有海岸线照旧放海鸥。
const SPARROW_TAGS := ["village", "shops", "farm", "fields", "ranch"]
const BIRDLESS_TAGS := ["cave", "indoor"]
const COAST_TAG := "coast"
## 麻雀一群几只、待多久（秒）、飞走后隔多久来下一群（秒，再乘 0.6～1.4），都是暂定。改前一屏常年 5～6 只、分散成三四处。
const SPARROW_FLOCK := [2, 4]
const SPARROW_STAY := [14.0, 26.0]
const SPARROW_GAP := 14.0
var tags: Array = []  ## 这张图的标签（farm.gd 在加进地图前给）
const AMB := "res://assets/map_world/ambience/"
## 野鸟大小（比例尺 docs/art/比例尺.md：地图上的鸟约 0.7 格，用户 2026-11-21 同意；表在 config/outdoor_scale.json 的 wild_bird_tiles）：
## 麻雀、海鸥按第一帧看得见的像素量，长边 = 0.7 格（11.2 世界单位），同一种鸟各帧同一个倍数。
const Ruler = preload("res://ui/components/outdoor_scale.gd")
var _bird_k := {}  ## 鸟图名 -> 源像素到世界单位的倍数
## 门前插两只纸风车的人家（房子右前角）：纸风车是小孩的玩具，只插在家里有小孩的（2026-11-14 用户问放得合不合理后改：
## 原来十户都插，连主角家、村长家、没小孩的人家也有）。柏木家（铃）、滨野家（小凪）；野村家花盆里的两只按原画锚点摆。
const PINWHEEL_HOUSES := ["house_柏木家", "house_滨野家"]
const HousePinwheel := preload("res://tools/art/map_format/house_pinwheel.tscn")
const PinwheelRules := preload("res://assets/map_world/ambience/house_pinwheels.json")
## 地藏前插一排纸风车。
const JIZO := ["prop_路边地藏", "prop_地藏小祠"]
## 春天挂鲤鱼旗的人家：家里有小男孩的（2026-11-14 改：原来挂在高桥家、牧场主屋，这两家都没有小孩）。杂货店松原家的叶太。
const KOINOBORI_HOUSES := ["house_杂货店"]
## 店门口立竖旗：图名 → 每面旗用哪块布（1 靛蓝萤火虫、2 朱红稻穗）；一面立在房子左边，两面左右各一。
const NOBORI := {"house_杂货店": [2], "house_餐馆": [1], "house_斗虫用品店": [1], "house_鱼具摊": [1], "house_维修铺": [2], "house_拜殿": [1, 2]}
## 石灯笼：图名 → 火在图高的哪里（从上往下的比例）。
const LANTERNS := {"prop_石灯笼": 0.3, "ruin_石灯笼_1": 0.3, "ruin_石灯笼_2": 0.3, "ruin_石灯笼_3": 0.3}
## 店门口的布帘：房子图名 → 布帘在原图上的位置（源像素，最多两块）。2026-11-13 按深蓝色成片自动找、逐栋看过；绿布帘的高桥家、斗虫用品店没框准，先不摆。
## 2026-11-16 房子重新设计：换了新图的房子按新图重标（只有餐馆还挂暖帘；杂货店、铁匠铺、维修铺、木工坊、滨野家新图上没有暖帘，删掉）。
const NOREN := {"house_餐馆": [Rect2(405, 378, 130, 92)],
	"house_修船屋": [Rect2(368, 236, 320, 64)], "house_鱼具摊": [Rect2(112, 216, 192, 36)],
	# 风铃巷：布帘，加图上画的风铃下面的签纸（2026-11-13 按比例网格量）
	"house_织部染织工坊": [Rect2(272, 300, 100, 76), Rect2(370, 305, 40, 36)], "house_野村家": [Rect2(256, 256, 100, 72), Rect2(207, 276, 32, 41)],
	"house_片山家": [Rect2(343, 283, 103, 45), Rect2(283, 278, 33, 41)], "house_久野家": [Rect2(106, 176, 28, 33)],
	"house_青年合租屋": [Rect2(300, 340, 116, 44), Rect2(65, 339, 33, 44), Rect2(158, 339, 32, 44), Rect2(239, 339, 33, 44)]}
const NOREN_SHADER := preload("res://tools/art/map_format/noren_sway.gdshader")
## 切了层的房子（2026-11-16，灯笼、布帘、晾衣、炉火、屋顶的猫，见 house_motion.gd）：挂 house_motion，不再走上面 NOREN 的原地挪像素。
const HouseMotion := preload("res://tools/art/map_format/house_motion.gd")
## 会掉叶子的树：图名 → [季节, 花瓣图的行（0 樱花瓣、1 红枫叶、2 黄银杏叶）]。
## 村中心 C 的装饰树：img_272x288_4e475173 是开花的樱树，另两种是林子里的阔叶树（build_map_art.gd 的 BLOSSOM、FOREST_TREES）。
const FALL_TREES := {"img_272x288_4e475173": ["spring", [0]], "img_287x320_8a5e7bb1": ["autumn", [1, 2]], "img_316x352_8d6c52f7": ["autumn", [2, 1]],
	"wildtree_sakura": ["spring", [0]], "wildtree_maple": ["autumn", [1]], "wildtree_ginkgo": ["autumn", [2]],
	"wildtree_sawtooth_oak": ["autumn", [1, 2]], "wildtree_zelkova": ["autumn", [2, 1]], "wildtree_chestnut": ["autumn", [1, 2]],
	"wildtree_persimmon": ["autumn", [1]], "wildtree_birch": ["autumn", [2]], "wildtree_alder": ["autumn", [2]], "wildtree_willow": ["autumn", [2]]}
## 地面格子的种类（_grid 里的值）。
enum { NONE, GRASS, GROUND, RIVER, POND, SEA }

var map: Node2D
var _grid := PackedByteArray()
var _walk := PackedByteArray()
var _size := Vector2i.ZERO
var _tex := {}       # 小图名 → 贴图
var _frames := {}    # 小图名 → 行 → [Rect2]
var _trees := []     # [树冠矩形, 落地的 y, 图名, 树冠里的出生点（世界坐标）]
var _trees_now := [] # 这一季会掉东西的那些树（换季时重筛）：[树冠矩形, 落地的 y, 行, 冷却, 出生点]
static var _canopy_cache := {}  # 贴图路径 → 树冠里的出生点（源像素）
var _trees_season := ""
var _ripples := []   # [位置, 已过, 寿命, 大小]
var _sparrows := []  # 字典
var _flyers := []    # 蜻蜓、飞走的麻雀
var _fireflies := []
var _petals := []
var _cool := {}
var _spinners := []  # [节点, 快慢]：纸风车叶片、水车轮子
var _carps := []     # [鲤鱼, 相位, 第几条]
var _seasonal := []  # [节点, 季节]：只在那一季出来的摆设（鲤鱼旗）
var _pendulums := [] # 挂饰、风铃、秋千、跷跷板等受风/重力摆动的子节点
var _banners := []   # 染布与街市旗帜子节点
var _water_spouts := [] # 手水舍、石槽、饮水泉等流水子节点
var _clock_hours := []   # 广场钟楼时针
var _clock_minutes := [] # 广场钟楼分针
var _butterflies := []
var _gulls := []
var _foam := []      # 海岸线：[左端 x, 右端 x, y]（世界像素）
var _foam_v := []    # 竖着的海岸线：[岸线 x, 上端 y, 下端 y, 陆地在哪边（-1 左、1 右）]（世界像素）
var _amb_tex := {}
const LightKit := preload("res://tools/art/map_format/light_kit.gd")
var window_lights := preload("res://tools/art/map_format/window_lights.gd").new()
var _halo: Node2D
var _water: Node2D  # 水面层：涟漪（在桥码头、高台、阴影、贴地这些层下面）
var _low: Node2D
var _high: Node2D
var _glow: Node2D
var _rng := RandomNumberGenerator.new()
var _t := 0.0


func _ready() -> void:
	map = get_parent()
	_rng.seed = hash(str(map.name))
	_load_sprites()
	_water = _water_layer()
	_water.draw.connect(_draw_water)
	_low = _layer("贴地", "动静_地面", false)
	_high = _layer("最前", "动静_空中", false)
	_glow = _layer("最前", "动静_萤火", true)
	_halo = _layer("贴地", "动静_窗下光", false)
	_low.draw.connect(_draw_low)
	_high.draw.connect(_draw_high)
	_glow.draw.connect(_draw_glow)
	_scan.call_deferred()


func _layer(parent: String, n: String, add: bool) -> Node2D:
	var p: Node = map.get_node_or_null(parent)
	if p == null: p = map
	var node := Node2D.new()
	node.name = n
	if add:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		node.material = m
	p.add_child(node)
	return node


## 水面层：挂在地图根节点下、“玩家地砖”层前面（地面、灰盒之后），后面的高台、桥码头、阴影、贴地、摆设都画在它上面。
## 不能放进“贴地”：贴地在桥码头之上，涟漪会画到桥面上（2026-11-14）。
func _water_layer() -> Node2D:
	var node := Node2D.new()
	node.name = "动静_水面"
	var before: Node = map.get_node_or_null("玩家地砖")
	if before == null: before = map.get_node_or_null("桥码头")
	map.add_child(node)
	if before != null: map.move_child(node, before.get_index())
	return node


func _load_sprites() -> void:
	var path := SPR + "sprites.json"
	if not FileAccess.file_exists(path): return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary: return
	for k in ["sparrow", "dragonfly", "petals"]:
		if not parsed.has(k) or not ResourceLoader.exists(SPR + k + ".png"): continue
		_tex[k] = load(SPR + k + ".png")
		_frames[k] = (parsed[k] as Array).map(func(row): return (row as Array).map(func(r): return Rect2(r[0], r[1], r[2], r[3])))


## 看一遍图：地面种类、能不能走、会掉叶子的树、石灯笼、草丛和灌木。
func _scan() -> void:
	_size = map.size
	_grid.resize(_size.x * _size.y)
	var ground: Node = map.ground() if map.has_method("ground") else null
	for y in _size.y:
		for x in _size.x:
			var t: Dictionary = ground.type_at(Vector2i(x, y)) if ground != null else {}
			var id := str(t.get("id", ""))
			_grid[y * _size.x + x] = GRASS if id in ["grass", "lush"] else GROUND if id in ["dirt", "stone", "soil"] else RIVER if id == "river" \
				else POND if id == "pond" else SEA if id == "sea" else NONE
	_walk = map.blocked_grid() if map.has_method("blocked_grid") else PackedByteArray()
	var objects: Node = map.get_node_or_null("摆设")
	var bush: ShaderMaterial = null  # 大灌木共用一个材质
	if objects != null:
		for o in objects.get_children():
			_scan_moving_parts(o)
			if not (o is Sprite2D) or o.texture == null: continue
			var base := str(o.texture.resource_path).get_file().get_basename()
			_place_props(objects, o, base)
			window_lights.add(o, base, _halo)
			var size: Vector2 = o.texture.get_size() * o.scale
			if FALL_TREES.has(base):
				_trees.append([Rect2(o.position.x - size.x * 0.4, o.position.y - size.y * 0.95, size.x * 0.8, size.y * 0.5), o.position.y, base, _canopy_world(o)])
			elif LANTERNS.has(base) and o.get_node_or_null("动画_lantern") == null:
				var fire := Node2D.new()
				fire.set_script(HouseFx)
				fire.name = "动画_lantern"
				fire.set("kind", "lantern")
				fire.position = Vector2(0.0, (float(LANTERNS[base]) - 1.0) * o.texture.get_height())
				o.add_child(fire)
			elif HouseMotion.covers(base):
				if o.get_node_or_null("动静_房子细节") == null:
					HouseMotion.attach(o, base, window_lights.service_lit.bind(base))
			elif NOREN.has(base) and o.material == null:
				var m := ShaderMaterial.new()
				m.shader = NOREN_SHADER
				var full: Vector2 = o.texture.get_size()
				var rects: Array = NOREN[base]
				for i in rects.size():
					var r: Rect2 = rects[i]
					m.set_shader_parameter(["rect_a", "rect_b", "rect_c", "rect_d"][i], Vector4(r.position.x / full.x, r.position.y / full.y, r.size.x / full.x, r.size.y / full.y))
				o.material = m
			elif base == "prop_水车" and not o.has_meta("amb_wheel") and o.get_node_or_null("动件_watermill_wheel") == null:
				_waterwheel(o)
			elif base.begins_with("bush_dense") and o.material == null:
				if bush == null:
					bush = ShaderMaterial.new()
					bush.shader = TREE_SHADER
					bush.set_shader_parameter("amplitude_px", 1.6)
					bush.set_shader_parameter("anchor_line", 0.85)
				o.material = bush
	var front: Node = map.get_node_or_null("最前")
	if front != null:
		for o in front.get_children():
			_scan_moving_parts(o)
	_find_shore()
	# 长草、小草：贴地层里的，共用一个材质
	var flat: Node = map.get_node_or_null("贴地")
	if flat != null:
		var tuft := ShaderMaterial.new()  # 全图共用一个材质，不打断合批
		tuft.shader = GRASS_SHADER
		for o in flat.get_children():
			if o is Sprite2D and o.material == null and (String(o.name).begins_with("美术_长草") or String(o.name).begins_with("美术_小草")):
				o.material = tuft


func _scan_moving_parts(parent: Node) -> void:
	var base_phase: float = fmod(absf((parent.position.x * 0.037 + parent.position.y * 0.053) if parent is Node2D else 0.0), TAU)
	for child in parent.get_children():
		if not (child is Sprite2D): continue
		var nm := String(child.name)
		if not nm.begins_with("动件_"): continue
		var phase: float = fmod(base_phase + absf(child.position.x * 0.13 + child.position.y * 0.19), TAU)
		if nm == "动件_watermill_wheel":
			_spinners.append([child, -0.35])
		elif nm == "动件_clock_hand_hour":
			_clock_hours.append(child)
		elif nm == "动件_clock_hand_minute":
			_clock_minutes.append(child)
		elif nm == "动件_furin_bell":
			_pendulums.append({"node": child, "speed": 2.1, "amp": 0.045, "gust": 0.045, "phase": base_phase, "skew": 0.0})
		elif nm == "动件_furin_strip":
			_pendulums.append({"node": child, "speed": 2.1, "amp": 0.095, "gust": 0.09, "phase": base_phase - 0.5, "skew": 0.08})
		elif nm == "动件_ranch_sign_hanging":
			_pendulums.append({"node": child, "speed": 1.35, "amp": 0.018, "gust": 0.025, "phase": phase, "skew": 0.0})
		elif nm == "动件_park_swing_seat_a":
			_pendulums.append({"node": child, "speed": 1.15, "amp": 0.022, "gust": 0.028, "phase": phase, "skew": 0.0})
		elif nm == "动件_park_swing_seat_b":
			_pendulums.append({"node": child, "speed": 1.05, "amp": 0.020, "gust": 0.026, "phase": phase + 1.8, "skew": 0.0})
		elif nm == "动件_park_seesaw_plank":
			_pendulums.append({"node": child, "speed": 0.85, "amp": 0.045, "gust": 0.015, "phase": phase, "skew": 0.0})
		elif nm.begins_with("动件_dye_cloth_") or nm.begins_with("动件_banner_cloth_"):
			var is_banner := nm.begins_with("动件_banner_cloth_")
			_banners.append({"node": child, "phase": phase, "amp": 0.022 if is_banner else 0.032, "skew": 0.055 if is_banner else 0.075})
		elif nm in ["动件_temizuya_water", "动件_drinking_fountain_water", "动件_stone_trough_water"]:
			_water_spouts.append({"node": child, "phase": phase, "rise": nm == "动件_drinking_fountain_water", "base_scale": child.scale})


func _amb(n: String) -> Texture2D:
	if not _amb_tex.has(n): _amb_tex[n] = load(AMB + n + ".png") if ResourceLoader.exists(AMB + n + ".png") else null
	return _amb_tex[n]


## 一张小图：缩成四分之一（源像素→世界）；centered 时图心是原点，否则默认脚底中点是原点（或 offset 指定，源像素）。
func _part(parent: Node, tex: Texture2D, pos: Vector2, centered := false, offset := Vector2.INF, k := 1.0) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.scale = Vector2(0.25, 0.25) * k
	sp.centered = centered
	if not centered: sp.offset = offset if offset != Vector2.INF else Vector2(-tex.get_width() / 2.0, -tex.get_height())
	sp.position = pos
	parent.add_child(sp)
	return sp


## 摆设层里加一个按脚底排前后的节点（人走到它后面会被挡住）。
func _holder(objects: Node, foot: Vector2, n: String) -> Node2D:
	var h := Node2D.new()
	h.name = "动静_" + n
	h.position = foot.round()
	objects.add_child(h)
	return h


var _phase2_scanned := false
var _strip_anims: Array = []
var _glow_nodes: Array = []
var _bin_lids: Array = []
var _sway_buntings: Array = []


func _scan_phase2() -> void:
	if _phase2_scanned: return
	_phase2_scanned = true
	var root := get_parent()
	if root == null: return
	for layer_name in ["摆设", "最前", "贴地"]:
		var layer := root.get_node_or_null(layer_name)
		if layer != null: _scan_phase2_tree(layer)


func _scan_phase2_tree(parent: Node) -> void:
	for child in parent.get_children():
		if child is Sprite2D:
			var s := child as Sprite2D
			var nm := String(s.name)
			var pos := s.global_position if s.is_inside_tree() else s.position
			var phase := fmod(absf(pos.x * 0.037 + pos.y * 0.053), TAU)
			if nm.begins_with("动件_waterfall_") or nm.begins_with("动件_cave_waterfall_") or nm.begins_with("动件_steam_"):
				var is_steam := nm.begins_with("动件_steam_")
				var fps := 8.0 if is_steam else (12.0 if nm.begins_with("动件_cave_waterfall_") else 11.0)
				_strip_anims.append({"node": s, "fps": fps, "phase": phase, "steam": is_steam, "count": maxi(1, s.hframes), "base_pos": s.position, "base_alpha": s.modulate.a})
			elif nm.begins_with("动件_bunting"):
				_sway_buntings.append({"node": s, "phase": phase, "base_rot": s.rotation, "base_skew": s.skew})
			elif nm.begins_with("动件_glow_"):
				var always := nm.begins_with("动件_glow_always_")
				var day_min := 0.35 if nm.contains("meteor") else 0.0
				_glow_nodes.append({"node": s, "phase": phase, "always": always, "day_min": day_min, "base_alpha": s.modulate.a, "base_scale": s.scale})
			elif nm == "动件_shipping_bin_lid":
				_bin_lids.append({"node": s, "base_pos": s.position, "base_rot": s.rotation, "open": 0.0})
		if child.get_child_count() > 0:
			_scan_phase2_tree(child)


func _sync_phase2(view: Rect2, delta: float) -> void:
	if not _phase2_scanned: _scan_phase2()
	var is_night := Env.minute >= 1050 or Env.minute < 390
	if Env.reduced:
		for st in _strip_anims:
			var n: Sprite2D = st.node
			if not is_instance_valid(n): continue
			n.frame = 0
			n.position = st.base_pos
			n.modulate.a = st.base_alpha
		for sb in _sway_buntings:
			var n: Sprite2D = sb.node
			if not is_instance_valid(n): continue
			n.rotation = sb.base_rot
			n.skew = sb.base_skew
		for gl in _glow_nodes:
			var n: Sprite2D = gl.node
			if not is_instance_valid(n): continue
			n.scale = gl.base_scale
			n.modulate.a = float(gl.base_alpha) if (gl.always or is_night) else float(gl.day_min)
			n.visible = n.modulate.a > 0.01
		for lid in _bin_lids:
			var n: Sprite2D = lid.node
			if not is_instance_valid(n): continue
			n.visible = false
			n.position = lid.base_pos
			n.rotation = lid.base_rot
		return
	for st in _strip_anims:
		var n: Sprite2D = st.node
		if not is_instance_valid(n): continue
		if view.size.x < 10000.0 and n.is_inside_tree() and not view.grow(160.0).has_point(n.global_position): continue
		n.frame = posmod(int(floor(_t * float(st.fps) + float(st.phase))), int(st.count))
		if st.steam:
			var bob := sin(_t * 1.6 + float(st.phase))
			n.position = st.base_pos + Vector2(bob * 1.2 * clampf(Env.wind, 0.5, 2.5), -1.0 + cos(_t * 1.2 + float(st.phase)) * 1.0)
			n.modulate.a = clampf(float(st.base_alpha) * (0.85 + 0.15 * sin(_t * 1.8 + float(st.phase))), 0.1, 1.0)
	for sb in _sway_buntings:
		var n: Sprite2D = sb.node
		if not is_instance_valid(n): continue
		if view.size.x < 10000.0 and n.is_inside_tree() and not view.grow(140.0).has_point(n.global_position): continue
		var wind := clampf(Env.wind, 0.35, 3.0)
		var sw := sin(_t * 2.4 + float(sb.phase)) * 0.025 * wind + sin(_t * 4.3 + float(sb.phase)) * 0.009 * wind
		n.rotation = float(sb.base_rot) + sw * 0.45
		n.skew = float(sb.base_skew) + sw * 1.2
	for gl in _glow_nodes:
		var n: Sprite2D = gl.node
		if not is_instance_valid(n): continue
		var active := bool(gl.always) or is_night
		var target_a := float(gl.base_alpha) if active else float(gl.day_min)
		if target_a <= 0.01:
			n.visible = false
			continue
		n.visible = true
		var pulse := 0.86 + 0.14 * sin(_t * 2.3 + float(gl.phase))
		n.modulate.a = target_a * pulse
		n.scale = Vector2(gl.base_scale) * (0.96 + 0.04 * sin(_t * 2.3 + float(gl.phase)))
	for lid in _bin_lids:
		var n: Sprite2D = lid.node
		if not is_instance_valid(n): continue
		var bin_pos := (n.get_parent() as Node2D).position if n.get_parent() is Node2D else n.position
		var near := Env.player != Vector2.INF and Env.player.distance_to(bin_pos) < 42.0
		var target := 1.0 if near else 0.0
		lid.open = move_toward(float(lid.open), target, delta * 6.0)
		var o: float = lid.open
		n.visible = o > 0.02
		n.modulate.a = clampf(o * 1.4, 0.0, 1.0)
		n.position = Vector2(lid.base_pos) + Vector2(0.0, -14.0 * o)
		n.rotation = float(lid.base_rot) - 0.16 * o


## 按房子、地藏摆纸风车、鲤鱼旗、竖旗（站的那格要能走）。
func _place_props(objects: Node, o: Sprite2D, base: String) -> void:
	var w: float = o.texture.get_width() * o.scale.x
	var foot: Vector2 = o.position
	for layout in PinwheelRules.data.houses.get(base, []):
		var wheel = HousePinwheel.instantiate()
		wheel.house = o
		wheel.layout = layout
		o.add_sibling(wheel)
	if base in PINWHEEL_HOUSES:
		for k in 2:
			_pinwheel(objects, foot + Vector2(w * 0.42 + k * 7.0, 5.0 + k * 3.0), k)
	if base in JIZO:
		for k in 3:
			_pinwheel(objects, foot + Vector2((k - 1) * 7.0, 4.0 + (k % 2) * 2.0), k)
	if base in KOINOBORI_HOUSES:
		# 店门口左边立了竖旗（杂货店）就再往左挪，鱼往右飘时停在旗杆前面，不和旗、隔壁店门口叠在一起
		var out := 35.0 if NOBORI.has(base) else 10.0
		_koinobori(objects, foot + Vector2(-w * 0.5 - out, 3.0))
	if NOBORI.has(base):
		var flags: Array = NOBORI[base]
		for i in flags.size():
			var x := -w * 0.5 - 7.0 if i == 0 else w * 0.5 + 7.0
			_nobori(objects, foot + Vector2(x, 4.0), int(flags[i]))


func _pinwheel(objects: Node, at: Vector2, k: int) -> void:
	var stick := _amb("pinwheel_stick")
	var blades := _amb("pinwheel_blades_%d" % (k % 3 + 1))
	if stick == null or blades == null or not _free(at): return
	var h := _holder(objects, at, "纸风车")
	_part(h, stick, Vector2.ZERO)
	var b := _part(h, blades, Vector2(0.0, -stick.get_height() * 0.25 + 1.0), true)
	_spinners.append([b, _rng.randf_range(0.8, 1.25) * (1.0 if k % 2 == 0 else -1.0)])


func _koinobori(objects: Node, at: Vector2) -> void:
	var pole := _amb("koinobori_pole")
	if pole == null or not _free(at): return
	var h := _holder(objects, at, "鲤鱼旗")
	_part(h, pole, Vector2.ZERO, false, Vector2(-31.0, -pole.get_height()))  # 竖杆在图上 x 22～40
	var i := 0
	for c in ["black", "red", "blue"]:
		var t := _amb("koinobori_" + c)
		if t == null: continue
		# 鱼头挂在杆右边，原点在鱼头（图的左边中间）
		var fish := _part(h, t, Vector2(2.3, -(pole.get_height() - 72.0 - i * 46.0) * 0.25), false, Vector2(0.0, -t.get_height() / 2.0))
		_carps.append([fish, _rng.randf() * TAU, i])
		i += 1
	_seasonal.append([h, "spring"])
	h.visible = Env.season == "spring"


func _nobori(objects: Node, at: Vector2, cloth_i: int) -> void:
	var pole := _amb("nobori_pole")
	var cloth := _amb("nobori_cloth_%d" % cloth_i)
	if pole == null or cloth == null or not _free(at): return
	var h := _holder(objects, at, "竖旗")
	_part(h, pole, Vector2.ZERO, false, Vector2(-17.0, -pole.get_height()))  # 竖杆在图上 x 11～23，横杆在 y 11
	# 旗布挂在横杆下、靠着竖杆右边，宽缩到横杆那么长；布按上边固定随风鼓（同布帘着色器，整块都算布）
	var k := 54.0 / cloth.get_width()
	var c := _part(h, cloth, Vector2(1.5, -(pole.get_height() - 9.0) * 0.25), false, Vector2.ZERO, k)
	var m := ShaderMaterial.new()
	m.shader = NOREN_SHADER
	m.set_shader_parameter("rect_a", Vector4(0.0, 0.05, 1.0, 0.95))
	m.set_shader_parameter("amplitude_px", 9.0)
	c.material = m


## 牧场的水车：原图轮子和架子画在一起转不了，换成新画的三件——架子（原位）、轮子（转）、前柱（压在轮子前面）。位置见 waterwheel.json。
func _waterwheel(o: Sprite2D) -> void:
	var frame := _amb("waterwheel_frame")
	var wheel := _amb("waterwheel_wheel")
	var front := _amb("waterwheel_front")
	if frame == null or wheel == null or front == null or not FileAccess.file_exists(AMB + "waterwheel.json"): return
	var lay = JSON.parse_string(FileAccess.get_file_as_string(AMB + "waterwheel.json"))
	if not lay is Dictionary: return
	o.set_meta("amb_wheel", true)
	var size := Vector2(lay.size[0], lay.size[1])
	o.texture = frame
	o.offset = Vector2(-size.x / 2.0, -size.y)
	var w := Sprite2D.new()
	w.texture = wheel
	w.position = o.offset + Vector2(lay.wheel_center[0], lay.wheel_center[1])
	o.add_child(w)
	var f := Sprite2D.new()
	f.texture = front
	f.centered = false
	f.position = o.offset + Vector2(lay.front_pos[0], lay.front_pos[1])
	o.add_child(f)
	_spinners.append([w, -0.35])


## 横着的海岸线：海水格的上一格是陆地（沙滩、草地、路），连成一段一段。
func _find_shore() -> void:
	for y in range(1, _size.y):
		var start := -1
		for x in _size.x + 1:
			var on := x < _size.x and _grid[y * _size.x + x] == SEA and not _grid[(y - 1) * _size.x + x] in [SEA, RIVER, POND]
			if on and start < 0: start = x
			if not on and start >= 0:
				if x - start >= 2: _foam.append([start * 16.0, x * 16.0, y * 16.0])
				start = -1
	# 竖着的海岸线（2026-11-13）：海水格左边或右边一格是陆地，按列连成一段一段
	for side in [-1, 1]:
		for x in _size.x:
			if x + side < 0 or x + side >= _size.x: continue
			var start := -1
			for y in _size.y + 1:
				var on := y < _size.y and _grid[y * _size.x + x] == SEA and not _grid[y * _size.x + x + side] in [SEA, RIVER, POND]
				if on and start < 0: start = y
				if not on and start >= 0:
					if y - start >= 2: _foam_v.append([(x + (1 if side > 0 else 0)) * 16.0, start * 16.0, y * 16.0, side])
					start = -1
	if not _foam.is_empty() or not _foam_v.is_empty(): _low.draw.connect(_draw_foam)
	_low.draw.connect(_draw_gulls_ground)
	_high.draw.connect(_draw_wings)


## 纸风车、水车转，鲤鱼旗随风飘；风大转得快、鱼飘得平，没风时鱼往下垂；减少动态效果时都停住。
## 蝴蝶、海鸥也在这里冒、动。
func _move_props(view: Rect2, delta: float) -> void:
	_sync_phase2(view, delta)
	for e in _seasonal:
		if is_instance_valid(e[0]): e[0].visible = Env.season == e[1]
	var hour_rot := fmod(float(Env.minute) / 720.0, 1.0) * TAU
	var min_rot := fmod(float(Env.minute % 60) / 60.0, 1.0) * TAU
	for ch in _clock_hours:
		if is_instance_valid(ch) and ch.is_visible_in_tree(): ch.rotation = hour_rot
	for cm in _clock_minutes:
		if is_instance_valid(cm) and cm.is_visible_in_tree(): cm.rotation = min_rot
	if Env.reduced:
		for ws in _water_spouts:
			var wnode: Node2D = ws.node
			if is_instance_valid(wnode):
				wnode.scale = ws.base_scale
				wnode.modulate.a = 1.0
		_butterflies.clear(); _gulls.clear()
		return
	for sp in _spinners:
		var node: Node2D = sp[0]
		if not is_instance_valid(node) or not node.is_visible_in_tree(): continue
		var rate: float = sp[1]
		node.rotation += delta * (rate * (1.5 + 3.0 * Env.wind) if absf(rate) > 0.5 else rate * (2.0 + 0.4 * Env.wind))
	for p in _pendulums:
		var pnode: Node2D = p.node
		if not is_instance_valid(pnode) or not pnode.is_visible_in_tree(): continue
		var wind_boost: float = maxf(0.0, Env.wind - 1.0) * 0.5
		pnode.rotation = sin(_t * float(p.speed) + float(p.phase)) * (float(p.amp) + float(p.gust) * wind_boost)
		var sk: float = float(p.skew)
		if sk > 0.0: pnode.skew = cos(_t * float(p.speed) * 1.3 + float(p.phase)) * (sk * (0.7 + 0.3 * Env.wind))
	for b in _banners:
		var bnode: Node2D = b.node
		if not is_instance_valid(bnode) or not bnode.is_visible_in_tree(): continue
		var lean: float = clampf((Env.wind - 1.0) * 0.055, 0.0, 0.14)
		var wfreq: float = 1.8 + 0.7 * Env.wind
		bnode.rotation = lean + sin(_t * wfreq + float(b.phase)) * (float(b.amp) * (0.7 + 0.35 * Env.wind))
		bnode.skew = sin(_t * (wfreq * 1.45) + float(b.phase) + 0.8) * (float(b.skew) * (0.75 + 0.3 * Env.wind))
	for ws in _water_spouts:
		var wnode: Node2D = ws.node
		if not is_instance_valid(wnode) or not wnode.is_visible_in_tree(): continue
		var wave := sin(_t * 6.5 + float(ws.phase))
		var bs: Vector2 = ws.base_scale
		wnode.scale = Vector2(bs.x * (1.0 - 0.03 * wave), bs.y * (1.0 + (0.075 if ws.rise else 0.06) * wave))
		wnode.modulate.a = 0.86 + 0.14 * cos(_t * 5.2 + float(ws.phase))
	for c in _carps:
		var fish: Node2D = c[0]
		if not is_instance_valid(fish) or not fish.is_visible_in_tree(): continue
		var droop := clampf(1.0 - (Env.wind - 0.6) / 2.0, 0.0, 1.0) * 0.7
		fish.rotation = droop + sin(_t * (2.0 + Env.wind) + c[1]) * (0.08 + 0.05 * Env.wind)
		fish.skew = sin(_t * 3.4 + c[1] + 1.0) * 0.12
	var day := Env.minute >= 420 and Env.minute < 1050
	var rain := Env.raining()
	var area := view.grow(-10.0)
	# 蝴蝶：春夏秋白天，不下雨；在草地边上一扑一扑地乱飞，偶尔停一下
	if day and not rain and Env.season != "winter" and _amb("butterfly_white") != null and _butterflies.size() < CAP.butterfly and _ready_to("butterfly", 3.5, delta):
		var p := _pick(area, [GRASS], true, 50.0)
		if p == Vector2.INF: _retry("butterfly")
		else: _butterflies.append({"p": p + Vector2(0, -8), "home": p, "v": Vector2.ZERO, "kind": "butterfly_yellow" if _rng.randf() < 0.35 else "butterfly_white",
			"ph": _rng.randf() * TAU, "rest": 0.0, "life": _rng.randf_range(16.0, 30.0)})
	var keep := []
	for b in _butterflies:
		b.life -= delta
		if b.rest > 0.0:
			b.rest -= delta
		else:
			var to: Vector2 = b.home + Vector2(sin(_t * 0.7 + b.ph) * 26.0, cos(_t * 0.5 + b.ph * 1.3) * 12.0 - 8.0)
			b.v = b.v.lerp((to - b.p) * 1.4 + Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-24, 24)), delta * 3.0)
			b.p += b.v * delta + Vector2((Env.wind - 1.0) * 6.0 * delta, 0.0)
			if _rng.randf() < delta * 0.12: b.rest = _rng.randf_range(0.8, 2.0)
		if b.life > 0.0 and view.grow(40.0).has_point(b.p): keep.append(b)
	_butterflies = keep
	# 海鸥：海边的图白天。天上飞过镜头；岸上（离海两格内的陆地）站几只，人走近就飞走
	if birds("gull") and day and _amb("gull") != null:
		var flying := 0
		var standing := 0
		for g in _gulls:
			if g.fly: flying += 1
			else: standing += 1
		if flying < CAP.gull_fly and _ready_to("gull_fly", 5.0, delta):
			var left := _rng.randf() < 0.5
			var y := _rng.randf_range(view.position.y + 20.0, view.end.y - 40.0)
			_gulls.append({"fly": true, "p": Vector2(view.position.x - 20.0 if left else view.end.x + 20.0, y),
				"v": Vector2((1.0 if left else -1.0) * _rng.randf_range(34.0, 48.0), _rng.randf_range(-6.0, 6.0)), "ph": _rng.randf() * TAU, "life": 30.0})
		if not rain and standing < CAP.gull_stand and _ready_to("gull_stand", 4.0, delta):
			var p := _pick(area, [GRASS, GROUND], true, 80.0)
			if p != Vector2.INF and _near_sea(p): _gulls.append({"fly": false, "p": p, "f": _rng.randf() < 0.5, "pose": 4, "act": 1.0, "life": _rng.randf_range(20.0, 40.0)})
			else: _retry("gull_stand")
	keep = []
	for g in _gulls:
		g.life -= delta
		if g.fly:
			g.p += g.v * delta + Vector2((Env.wind - 1.0) * 10.0 * delta, sin(_t * 1.3 + g.ph) * 4.0 * delta)
			if view.grow(60.0).has_point(g.p) and g.life > 0.0: keep.append(g)
			continue
		g.act -= delta
		if g.act <= 0.0:
			g.pose = 5 if g.pose == 4 and _rng.randf() < 0.5 else 4
			g.act = _rng.randf_range(0.6, 1.8)
		if (Env.player != Vector2.INF and g.p.distance_to(Env.player) < 60.0) or g.life <= 0.0:
			var away: Vector2 = (g.p - Env.player).normalized() if Env.player != Vector2.INF else Vector2.RIGHT
			keep.append({"fly": true, "p": g.p + Vector2(0, -4), "v": Vector2(signf(away.x + 0.01) * 50.0, -36.0), "ph": 0.0, "life": 4.0})
			continue
		keep.append(g)
	_gulls = keep


## 这张图放不放这种鸟（sparrow 麻雀、gull 海鸥），只看标签和有没有海岸线，不看地图编号。
func birds(kind: String) -> bool:
	for t in tags:
		if t in BIRDLESS_TAGS: return false
	match kind:
		"sparrow":
			if COAST_TAG in tags: return false
			for t in tags:
				if t in SPARROW_TAGS: return true
			return false
		"gull":
			return not _foam.is_empty() and (tags.is_empty() or COAST_TAG in tags)
	return false


func _near_sea(p: Vector2) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if _cell(p + Vector2(dx, dy) * 16.0) == SEA: return true
	return false


## 若当前地图已启用手绘底图或程序化海面着色器，不再额外绘制贴格直线的旧版海浪泡沫带。
func _custom_sea_active() -> bool:
	if map == null or not map.has_method("ground"): return false
	var g: Node = map.ground()
	if g == null: return false
	var hp := g.get_node_or_null("手绘底图")
	if hp != null and hp.has_method("is_active") and hp.is_active(): return true
	for ch in g.get_children(true):
		if ch.name == "海面" and ch is CanvasItem and ch.visible: return true
	return false


## 浪花：每段海岸线上铺浪花带（四种轮着），一层层往岸上涌（往上 5 像素）再退下、淡掉；两层错开半拍。
func _draw_foam() -> void:
	if _custom_sea_active(): return
	var view := _view().grow(32.0)
	var w := 64.0
	for seg in _foam:
		if seg[2] < view.position.y - 20.0 or seg[2] > view.end.y + 20.0 or seg[1] < view.position.x or seg[0] > view.end.x: continue
		var x: float = seg[0] - 8.0
		var n := 0
		while x < seg[1] - 8.0:
			var pw := minf(w, seg[1] + 8.0 - x)  # 最后一块按剩下的长度铺，不伸进开阔水面
			for layer in 2:
				var ph := fmod(_t * 0.28 + layer * 0.5 + n * 0.13, 1.0)
				var t := _amb("foam_%d" % ((n + layer * 2) % 4 + 1))
				if t == null: continue
				var h := t.get_height() * w / t.get_width()
				var rise := sin(ph * PI) * 5.0
				var a := sin(ph * PI) * (0.85 if layer == 0 else 0.55)
				if Env.reduced: rise = 2.0; a = 0.7 if layer == 0 else 0.0
				_low.draw_texture_rect(t, Rect2(x - 6.0, seg[2] - h * 0.55 - rise + 3.0, pw + 12.0, h), false, Color(1, 1, 1, a))
			x += w
			n += 1
	# 竖着的岸：同一套浪花带转 90 度，往陆地那边涌
	for seg in _foam_v:
		if seg[0] < view.position.x - 20.0 or seg[0] > view.end.x + 20.0 or seg[2] < view.position.y or seg[1] > view.end.y: continue
		# 两端各收进 4 像素（图上画的岸在拐角处是圆的，伸出去会压到沙地）；段短就按段长铺
		var y: float = seg[1] + 4.0
		var n := 0
		var len := minf(w, seg[2] - seg[1] - 8.0)
		while y < seg[2] - 4.0 - 1.0:
			_low.draw_set_transform(Vector2(seg[0], y + len * 0.5), PI * 0.5 * seg[3])
			for layer in 2:
				var ph := fmod(_t * 0.28 + layer * 0.5 + n * 0.13 + 0.37, 1.0)
				var t := _amb("foam_%d" % ((n + layer * 2 + 1) % 4 + 1))
				if t == null: continue
				var h := t.get_height() * w / t.get_width() * 0.6  # 侧面的岸看过去窄，浪花带压薄
				var rise := sin(ph * PI) * 3.0
				var a := sin(ph * PI) * (0.75 if layer == 0 else 0.45)
				if Env.reduced: rise = 1.0; a = 0.6 if layer == 0 else 0.0
				_low.draw_texture_rect(t, Rect2(-len * 0.5, -h * 0.55 - rise + 2.0, len, h), false, Color(1, 1, 1, a))
			y += len
			n += 1
	_low.draw_set_transform(Vector2.ZERO)


func _draw_gulls_ground() -> void:
	var t := _amb("gull")
	if t == null: return
	var cw := t.get_width() / 6.0
	for g in _gulls:
		if g.fly: continue
		var size := Vector2(cw, t.get_height()) * _gull_k(t)
		_low.draw_set_transform(g.p, 0.0, Vector2(-1.0 if g.f else 1.0, 1.0))
		_low.draw_texture_rect_region(t, Rect2(Vector2(-size.x * 0.5, -size.y), size), Rect2(g.pose * cw, 0, cw, t.get_height()))
		_low.draw_set_transform(Vector2.ZERO)


## 空中的：飞的海鸥、蝴蝶（翅膀四帧）。
func _draw_wings() -> void:
	var gull := _amb("gull")
	for g in _gulls:
		if not g.fly or gull == null: continue
		var cw := gull.get_width() / 6.0
		var size := Vector2(cw, gull.get_height()) * _gull_k(gull)
		var f := int(_t * 7.0 + g.ph * 3.0) % 4
		_high.draw_set_transform(g.p, 0.0, Vector2(-1.0 if g.v.x < 0.0 else 1.0, 1.0))
		_high.draw_texture_rect_region(gull, Rect2(-size * 0.5, size), Rect2(f * cw, 0, cw, gull.get_height()))
		_high.draw_set_transform(Vector2.ZERO)
	for b in _butterflies:
		var t := _amb(b.kind)
		if t == null: continue
		var cw := t.get_width() / 4.0
		var size := Vector2(cw, t.get_height()) * 0.25
		var f := 2 if b.rest > 0.0 else int(_t * 12.0 + b.ph * 4.0) % 4
		_high.draw_set_transform(b.p, 0.0, Vector2(-1.0 if b.v.x < 0.0 else 1.0, 1.0))
		_high.draw_texture_rect_region(t, Rect2(-size * 0.5, size), Rect2(f * cw, 0, cw, t.get_height()))
		_high.draw_set_transform(Vector2.ZERO)


func _cell(p: Vector2) -> int:
	var c := Vector2i(floori(p.x / 16.0), floori(p.y / 16.0))
	if c.x < 0 or c.y < 0 or c.x >= _size.x or c.y >= _size.y or _grid.is_empty(): return NONE
	return _grid[c.y * _size.x + c.x]


func _free(p: Vector2) -> bool:
	var c := Vector2i(floori(p.x / 16.0), floori(p.y / 16.0))
	if c.x < 0 or c.y < 0 or c.x >= _size.x or c.y >= _size.y: return false
	return _walk.is_empty() or _walk[c.y * _size.x + c.x] == 0


## 镜头里看得到的范围（地图坐标）。
func _view() -> Rect2:
	return get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()


## 镜头里随机挑一点：地面是 kinds 里的一种；need_free 要能走的格；away 离人至少这么远；
## open_water 要露天的水面：水上能走的格是桥面、码头（桥下的格子地面种类照样是水），不挑（2026-11-14）。
func _pick(view: Rect2, kinds: Array, need_free := false, away := 0.0, open_water := false) -> Vector2:
	for i in 16:
		var p := Vector2(_rng.randf_range(view.position.x, view.end.x), _rng.randf_range(view.position.y, view.end.y))
		if _cell(p) in kinds and (not need_free or _free(p)) and (not open_water or not _free(p)) \
			and (away <= 0.0 or Env.player == Vector2.INF or p.distance_to(Env.player) > away): return p
	return Vector2.INF


## 没挑到地方：过一会儿再试，不用等一整轮。
func _retry(kind: String) -> void:
	_cool[kind] = 0.4


func _ready_to(kind: String, every: float, delta: float) -> bool:
	_cool[kind] = float(_cool.get(kind, _rng.randf_range(0.0, every))) - delta
	if _cool[kind] > 0.0: return false
	_cool[kind] = every * _rng.randf_range(0.6, 1.4)
	return true


func _process(delta: float) -> void:
	if _grid.is_empty(): return
	_t += delta
	var view := _view()
	if Env.reduced:
		_ripples.clear(); _sparrows.clear(); _flyers.clear(); _fireflies.clear(); _petals.clear()
	else:
		_spawn(view, delta)
	_move(view, delta)
	_move_props(view, delta)
	window_lights.update(delta, view)
	_water.queue_redraw()
	_low.queue_redraw()
	_high.queue_redraw()
	_glow.queue_redraw()


func _spawn(view: Rect2, delta: float) -> void:
	var day := Env.minute >= 360 and Env.minute < 1080
	var rain := Env.raining()
	var s := Env.season
	var area := view.grow(-8.0)
	# 涟漪：下雨时满水面都是雨点；平时池塘偶尔冒一个（河里少）。只挑露天的水面（桥面、码头下面不冒）
	if rain:
		for i in 3:
			if _ripples.size() < CAP.rain_ripple and _ready_to("rain%d" % i, 0.05, delta):
				var p := _pick(area, [RIVER, POND, SEA], false, 0.0, true)
				if p != Vector2.INF: _ripples.append([p, 0.0, _rng.randf_range(0.6, 0.9), _rng.randf_range(2.5, 4.0)])
	elif _ripples.size() < CAP.ripple and _ready_to("ripple", 1.3, delta):
		var p := _pick(area, [POND, POND, RIVER], false, 0.0, true)
		if p == Vector2.INF: _retry("ripple")
		else: _ripples.append([p, 0.0, _rng.randf_range(1.6, 2.2), _rng.randf_range(5.0, 8.0)])
	# 麻雀：白天、不下雨，标签是村子、农场、田野、牧场的图；镜头里没有麻雀时隔一阵在空的草地、泥地上落一小群（2～4 只挤在一起）。
	# 冷却只在没有麻雀时走（有一群在就不调 _ready_to），一群飞走以后要等 SPARROW_GAP 秒上下才来下一群
	if day and not rain and _tex.has("sparrow") and birds("sparrow") and _sparrows.is_empty() and _ready_to("sparrow", SPARROW_GAP, delta):
		var p := _pick(area, [GRASS, GROUND], true, 90.0)
		if p == Vector2.INF: _retry("sparrow")
		else:
			var n := mini(_rng.randi_range(SPARROW_FLOCK[0], SPARROW_FLOCK[1]), CAP.sparrow)
			var stay := _rng.randf_range(SPARROW_STAY[0], SPARROW_STAY[1])
			_flock(p, n, stay)
			if _sparrows.is_empty(): _retry("sparrow")
	# 红蜻蜓：夏、秋的白天，不下雨，水边草地上
	if day and not rain and s in ["summer", "autumn"] and _tex.has("dragonfly") and _count("dragonfly") < CAP.dragonfly and _ready_to("dragonfly", 5.0, delta):
		var p := _pick(area, [POND, RIVER, GRASS], false, 40.0)
		if p == Vector2.INF: _retry("dragonfly")
		else:
			_flyers.append({"kind": "dragonfly", "p": p + Vector2(0, -10), "v": Vector2.ZERO, "aim": p, "rest": 0.0, "life": _rng.randf_range(14.0, 26.0), "f": false})
	# 萤火虫：夏夜（七点半到半夜两点），不下雨，草地、水边
	if s == "summer" and (Env.minute >= 1170 or Env.minute < 120) and not rain and _fireflies.size() < CAP.firefly and _ready_to("firefly", 0.25, delta):
		var p := _pick(view.grow(-4.0), [GRASS, POND, RIVER])
		if p != Vector2.INF:
			_fireflies.append({"p": p + Vector2(0, -_rng.randf_range(4.0, 14.0)), "v": Vector2.ZERO, "age": 0.0, "life": _rng.randf_range(6.0, 12.0), "ph": _rng.randf() * TAU})
	# 花瓣、落叶：对应季节，镜头里的那几棵树下；风大掉得多
	if s != _trees_season:
		_trees_season = s
		_trees_now = []
		for tr in _trees:
			var spec: Array = FALL_TREES[tr[2]]
			if spec[0] == s: _trees_now.append([tr[0], tr[1], spec[1], _rng.randf() * 2.0, tr[3]])
	if _petals.size() < CAP.petal and _tex.has("petals") and not _trees_now.is_empty():
		var every := (1.0 if s == "spring" else 2.2) / (0.6 + 0.4 * Env.wind)
		var near := view.grow(24.0)
		for tr in _trees_now:
			var rect: Rect2 = tr[0]
			if not near.intersects(rect): continue
			tr[3] -= delta
			if tr[3] > 0.0: continue
			tr[3] = every * _rng.randf_range(0.6, 1.4)
			var rows: Array = tr[2]
			# 从树冠里实际有叶子的地方出来（2026-11-16 用户：花瓣从树顶上方的空中冒出来）；没取到点的照旧用矩形
			var pts: Array = tr[4]
			var at := Vector2(_rng.randf_range(rect.position.x, rect.end.x), _rng.randf_range(rect.position.y, rect.end.y)) if pts.is_empty() else (pts[_rng.randi() % pts.size()] as Vector2) + Vector2(_rng.randf_range(-1.5, 1.5), _rng.randf_range(-1.5, 1.5))
			_petals.append({"p": at, "age": 0.0,
				"land": float(tr[1]) + _rng.randf_range(-4.0, 14.0), "row": rows[_rng.randi() % rows.size()], "col": _rng.randi() % 6,
				"ph": _rng.randf() * TAU, "rot": _rng.randf() * TAU, "ground": 0.0})


## 在 p 一带落一小群麻雀：n 只挤在一起（左右 12、上下 7 像素内，彼此隔开 5 像素），都落在能走的草地、泥地上；同一群待一样久。
func _flock(p: Vector2, n: int, stay: float) -> void:
	for i in 16:
		if _sparrows.size() >= n: return
		var q := p + Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-7.0, 7.0))
		if not _free(q) or not _cell(q) in [GRASS, GROUND]: continue
		var crowded := false
		for o in _sparrows:
			if (o.p as Vector2).distance_to(q) < 5.0: crowded = true
		if not crowded:
			_sparrows.append({"p": q, "home": p, "f": _rng.randf() < 0.5, "act": _rng.randf_range(0.0, 0.6), "pose": 0, "life": stay, "hop": Vector2.ZERO})


func _count(kind: String) -> int:
	var n := 0
	for f in _flyers:
		if f.kind == kind: n += 1
	return n


func _move(view: Rect2, delta: float) -> void:
	var wind := Env.wind
	var keep := []
	for r in _ripples:
		r[1] += delta
		if r[1] < r[2]: keep.append(r)
	_ripples = keep
	# 麻雀：站一会儿、啄两下、蹦一下；人走近（3.5 格内）任何一只、待够了、出了镜头，这一群就一起飞走
	keep = []
	var leave := false
	for b in _sparrows:
		b.life -= delta
		if (Env.player != Vector2.INF and b.p.distance_to(Env.player) < 56.0) or b.life <= 0.0 or not view.grow(40.0).has_point(b.p): leave = true
	for b in _sparrows:
		b.act -= delta
		if leave:
			var away: Vector2 = (b.p - Env.player).normalized() if Env.player != Vector2.INF else Vector2(1, 0)
			if away == Vector2.ZERO: away = Vector2(1, 0)
			var v := Vector2(signf(away.x + 0.01) * _rng.randf_range(55.0, 80.0), _rng.randf_range(-70.0, -50.0))
			_flyers.append({"kind": "sparrow", "p": b.p, "v": v, "life": 3.0, "f": v.x < 0.0, "rest": 0.0})
			continue
		if b.hop != Vector2.ZERO:
			var step: Vector2 = b.hop.limit_length(delta * 30.0)
			b.p += step
			b.hop -= step
		if b.act <= 0.0:
			var r := _rng.randf()
			b.pose = 2 if r < 0.4 else 4 if r < 0.55 else 0
			b.act = _rng.randf_range(0.5, 1.6)
			if r > 0.8:
				var to: Vector2 = b.p + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-5.0, 5.0))
				if _free(to) and to.distance_to(b.get("home", to)) < 16.0:  # 蹦也不离群
					b.hop = to - b.p
					b.f = b.hop.x < 0.0
		keep.append(b)
	_sparrows = keep
	# 飞的：蜻蜓一冲一停；飞走的麻雀往斜上方飞出去
	keep = []
	for f in _flyers:
		f.life -= delta
		if f.kind == "dragonfly":
			f.rest -= delta
			if f.rest <= 0.0:
				var to: Vector2 = f.aim + Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(-24.0, 24.0))
				f.v = (to - f.p) / _rng.randf_range(0.35, 0.6)
				f.f = f.v.x < 0.0
				f.rest = _rng.randf_range(0.8, 2.2)
			f.p += f.v * delta + Vector2((wind - 1.0) * 6.0 * delta, 0.0)
			f.v *= pow(0.02, delta)  # 冲一下就停住悬着
		else:
			f.p += f.v * delta
			f.v.y -= 10.0 * delta
		if f.life > 0.0 and view.grow(60.0).has_point(f.p): keep.append(f)
	_flyers = keep
	keep = []
	for b in _fireflies:
		b.age += delta
		b.v += Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * 26.0 * delta
		b.v = b.v.limit_length(9.0)
		b.p += b.v * delta + Vector2((wind - 1.0) * 5.0 * delta, 0.0)
		if b.age < b.life: keep.append(b)
	_fireflies = keep
	# 花瓣、落叶：左右飘着往下落、打转，落地停一会儿淡掉
	keep = []
	for p in _petals:
		if p.ground > 0.0:
			p.ground += delta
			if p.ground < 2.5: keep.append(p)
			continue
		var fall := 9.0 if p.row == 0 else 12.0
		p.age = float(p.get("age", 1.0)) + delta
		p.p += Vector2(sin(_t * 1.6 + p.ph) * 9.0 + (wind - 1.0) * 14.0 + 3.0, fall) * delta
		p.rot += delta * (1.2 + wind * 0.6)
		if p.p.y >= p.land: p.ground = 0.001
		if view.grow(40.0).has_point(p.p): keep.append(p)
	_petals = keep


func _frame(n: String, row: int, col: int) -> Rect2:
	var rows: Array = _frames.get(n, [])
	if row >= rows.size(): return Rect2()
	var r: Array = rows[row]
	return r[col % r.size()] if not r.is_empty() else Rect2()


## 野鸟一格画多高（世界单位）：这一格的源像素高 × 这种鸟的倍数（第一帧看得见的长边量成 0.7 格）。
func _bird_h(n: String, row: int, col: int) -> float:
	var src := _frame(n, row, col)
	if not _bird_k.has(n):
		var first := _frame(n, 0, 0)
		var seen := Ruler.bounds(_tex.get(n), Rect2i(first)) if _tex.has(n) and first.size != Vector2.ZERO else Rect2i()
		var long_side := maxf(seen.size.x, seen.size.y) if seen.has_area() else maxf(first.size.x, first.size.y)
		_bird_k[n] = float(Ruler.TABLE.data.get("wild_bird_tiles", 0.7)) * Ruler.TILE / maxf(1.0, long_side)
	return src.size.y * float(_bird_k[n])


## 海鸥（一排 6 格的整张图）：第一格看得见的长边量成 0.7 格。
func _gull_k(t: Texture2D) -> float:
	if not _bird_k.has("gull"):
		var cw := int(t.get_width() / 6.0)
		var seen := Ruler.bounds(t, Rect2i(0, 0, cw, t.get_height()))
		_bird_k["gull"] = float(Ruler.TABLE.data.get("wild_bird_tiles", 0.7)) * Ruler.TILE / maxf(1.0, maxf(seen.size.x, seen.size.y))
	return float(_bird_k["gull"])


## 画一格小图：脚底在 at、高 h（世界像素），可左右翻。
func _sprite(c: CanvasItem, n: String, row: int, col: int, at: Vector2, h: float, flip := false, a := 1.0, rot := 0.0) -> void:
	var src := _frame(n, row, col)
	if src.size == Vector2.ZERO: return
	var size := Vector2(src.size.x * h / src.size.y, h)
	c.draw_set_transform(at, rot, Vector2(-1.0 if flip else 1.0, 1.0))
	c.draw_texture_rect_region(_tex[n], Rect2(Vector2(-size.x * 0.5, -size.y), size), src, Color(1, 1, 1, a))
	c.draw_set_transform(Vector2.ZERO)


## 涟漪画在水面层（桥、码头、崖压在上面）。
func _draw_water() -> void:
	for r in _ripples:
		var k: float = r[1] / r[2]
		var rad: float = r[3] * (0.25 + 0.75 * k)
		var a := (1.0 - k) * 0.55
		_water.draw_set_transform(r[0], 0.0, Vector2(1.0, 0.45))
		_water.draw_arc(Vector2.ZERO, rad, 0.0, TAU, 20, Color(1, 1, 1, a), 0.9, true)
		if r[3] > 4.5 and k > 0.3:
			_water.draw_arc(Vector2.ZERO, rad * 0.55, 0.0, TAU, 16, Color(1, 1, 1, a * 0.6), 0.7, true)
	_water.draw_set_transform(Vector2.ZERO)


func _draw_low() -> void:
	for b in _sparrows:
		var pose: int = b.pose
		if pose == 2 and fmod(_t * 4.0 + b.p.x, 2.0) < 1.0: pose = 3  # 啄：一上一下
		if b.hop != Vector2.ZERO: _sprite(_low, "sparrow", 1, 0, b.p - Vector2(0, 2), _bird_h("sparrow", 1, 0), b.f)
		else: _sprite(_low, "sparrow", 0, pose, b.p, _bird_h("sparrow", 0, pose), b.f)


func _draw_high() -> void:
	for f in _flyers:
		if f.kind == "dragonfly":
			_sprite(_high, "dragonfly", 0, int(_t * 18.0 + f.p.x) % 6, f.p, 8.0, f.f)
		else:
			_sprite(_high, "sparrow", 1, 2 + int(_t * 14.0) % 4, f.p, _bird_h("sparrow", 1, 2 + int(_t * 14.0) % 4), f.f)
	for p in _petals:
		var a: float = minf(1.0, float(p.get("age", 1.0)) / 0.5) if p.ground <= 0.0 else 1.0 - p.ground / 2.5  # 出生时半秒淡入
		_sprite(_high, "petals", p.row, p.col, p.p, 4.6 if p.row == 0 else 5.4, false, a, p.rot)


func _draw_glow() -> void:
	if _fireflies.is_empty(): return
	var tint := get_tree().get_first_node_in_group("day_tint") as CanvasModulate
	var boost := Color.WHITE
	if tint != null: boost = Color(1.0 / maxf(tint.color.r, 0.2), 1.0 / maxf(tint.color.g, 0.2), 1.0 / maxf(tint.color.b, 0.2))
	for b in _fireflies:
		var fade: float = minf(1.0, b.age / 0.8) * minf(1.0, (b.life - b.age) / 0.8)
		var blink: float = maxf(0.0, sin(_t * 2.2 + b.ph)) * fade
		if blink <= 0.02: continue
		# 萤火：偏青绿的冷光（2026-11-17 光照整改：和火光、电灯区分；三个实心圆换成平滑光斑）
		var cc := LightKit.COOL
		var c := Color(cc.r * boost.r, cc.g * boost.g, cc.b * boost.b)
		LightKit.glow(_glow, b.p, 7.0, c, 0.35 * blink)
		_glow.draw_circle(b.p, 1.0, Color(c, 0.9 * blink))


## 树冠里能出花瓣、落叶的点（世界坐标）：贴图不透明部分上面六成算树冠，按 4 像素取样，留偏树冠下半和边缘（旁边 6 像素透明）的点，
## 花瓣、落叶从叶丛里飘出来（2026-11-16 用户：樱花瓣从树顶上方的空中冒出来）。取不到时返回空，照旧用矩形。
func _canopy_world(o: Sprite2D) -> Array:
	var px := _canopy_points(o.texture)
	var out := []
	var size := o.texture.get_size()
	for q in px:
		var v: Vector2 = q
		if o.flip_h: v.x = size.x - 1.0 - v.x
		out.append(o.position + ((v - size * 0.5 if o.centered else v) + o.offset) * o.scale)
	return out


static func _canopy_points(tex: Texture2D) -> Array:
	if tex == null: return []
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_instance_id())
	if _canopy_cache.has(key): return _canopy_cache[key]
	var out := []
	var img := tex.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed(): img.decompress()
		var used := img.get_used_rect()
		var top := used.position.y
		var bottom := used.position.y + int(used.size.y * 0.6)
		var mid := top + int((bottom - top) * 0.45)
		var all := []
		var good := []
		var solid := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and img.get_pixel(x, y).a > 0.5
		for y in range(top, bottom, 4):
			for x in range(used.position.x, used.end.x, 4):
				if not solid.call(x, y): continue
				all.append(Vector2(x, y))
				var edge: bool = not solid.call(x - 6, y) or not solid.call(x + 6, y) or not solid.call(x, y + 6)
				if y >= mid or edge: good.append(Vector2(x, y))
		out = good if good.size() >= 8 else all
	_canopy_cache[key] = out
	return out
