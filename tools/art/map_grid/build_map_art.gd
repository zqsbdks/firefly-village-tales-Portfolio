extends SceneTree
## 正式地图的美术（2026-11-08，用户：先做地图上固定的装饰、背景、地面；能砍的树、能敲的石头、采集物先不做；每张图自己设计）。
## 读灰盒布局（layouts/<编号>.json）和灰盒场景（scenes/<编号>.tscn），把能出图的格换成美术，存回同一个场景：
## - 地面、水岸、耕地用村中心 C 定稿的纹理（assets/map_village_c/<季节>/，换季自动换）；
## - 林子按美术标准 §12.2 一片只用一种树，按交错的行密排，越往里越暗、越偏蓝绿，最外一排带影子、林缘底下一排灌木；
## - 装饰树、灌木、芦苇、桥、房子、设施按格子位置摆单件图（ART 表），地面影子由程序画（art_shadows.gd）；
## - 还没画的（能砍的树、惊蛰宫废墟、没出图的房子和设施……）仍是灰盒色块，格子线和名字都去掉。
## 不改地面数据、点位、触发点、能耕、能放置，地图指纹不变；挡路按摆上的东西补（2026-11-09，见 _collide），整张挡路表写进 walk_grids.json。
## 可以反复跑：先清掉上次加的“美术_”节点再加（布局改了要先重跑灰盒，挡路改写从布局重新来）。
## Godot_console --headless --path . --script res://tools/art/map_grid/build_map_art.gd [-- map=<编号>]

const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const World := preload("res://runtime/clear_world.gd")
const MapObject := preload("res://tools/art/map_format/map_object.gd")
const Shadows := preload("res://tools/art/map_grid/art_shadows.gd")
const Bridge := preload("res://tools/art/map_grid/art_bridge.gd")
const Strip := preload("res://tools/art/map_grid/art_strip.gd")
const Ruler := preload("res://ui/components/outdoor_scale.gd")
const Fill := preload("res://tools/art/map_grid/art_fill.gd")
## 云隐温泉（2026-11-12 重做）：泉池、沉积、木槽、热气这些另外画，见 tools/art/onsen_v2/onsen_art.gd
const OnsenArt := preload("res://tools/art/onsen_v2/onsen_art.gd")
## 户外改版的每图专用摆图（2026-11-22 商店街起，做法见 docs/gameplay/户外改版做法.md）：有 tools/art/map_grid/art_<图编号>.gd 就用它
## （林子按片挑树种、新灌木篱笆设施、石垣石阶、整张桥、逐件手摆、地面过渡层），没有的图照旧。新图只加自己的 art_<图编号>.gd，不用改这里。
static func _map_art(id: String):
	var p := "res://tools/art/map_grid/art_%s.gd" % id
	return load(p) if ResourceLoader.exists(p) else null
## 空气墙检查的遮盖算法（能砍的树格空着的补树用，见 _bare_wild_trees）。
const AirWalls := preload("res://tools/qa/air_walls.gd")
const HouseFx := preload("res://tools/art/map_format/house_fx.gd")
## 房子动画（2026-11-08）：图名 → [种类, 横向位置, 纵向位置, 冒烟口宽]，位置、宽度都是占原图宽高的比例（读网格图定的）。
## 烟只配给图上没画烟的房子；铁匠铺、护林员小屋图上原来画了烟，2026-11-13 从图上抹掉了（art_work/house_smoke_fix_20261113/），位置对准烟囱口。
const HOUSE_FX := {
	"house_餐馆": [["smoke", 0.80, 0.05, 0.03]], "house_铁匠铺": [["smoke", 0.88, 0.12, 0.04]], "house_诊所": [["smoke", 0.79, 0.02, 0.03]],
	"house_牧场主屋": [["smoke", 0.75, 0.08, 0.04]], "house_护林员小屋": [["smoke", 0.87, 0.06, 0.04]], "house_村长家": [["smoke", 0.38, 0.21, 0.04]],
	"later_农舍_2级": [["smoke", 0.83, 0.01, 0.03]], "later_农舍_3级": [["smoke", 0.84, 0.04, 0.03]],
	"house_汤屋": [["steam", 0.84, 0.02, 0.40]], "house_灯塔": [["lamp", 0.50, 0.17, 0.0]],
}
const LAYOUTS := "res://tools/art/map_grid/layouts/"
const SCENES := "res://tools/art/map_grid/scenes/"
const VC := "res://assets/map_village_c/spring/"
const ART := "res://assets/map_world/spring/"
const T := 16.0

## 只是地面（纹理已经画出来了）的格子种类。
const GROUND_ONLY := ["草地", "土路", "深水（河、池塘）", "海", "浅水", "石板路、广场", "节日、早市用地", "门前格、出口格",
	"隐藏地点、隐藏小路", "石阶", "捕虫草地（高草）", "别人家的菜园、花圃、稻田", "沙滩", "温泉池", "芦苇"]
const BUILDINGS := ["公共建筑", "空屋（预留）", "住家", "店铺", "工坊、棚子", "门"]
## 房子：布局里的名字 → 图（村中心 C 定稿的 19 栋在 VC，新画的在 ART）。
const HOUSES := {"候车亭": VC + "house_tiles_bus_stop.png", "高桥家": VC + "house_tiles_takahashi.png", "杂货店": VC + "house_tiles_grocery.png",
	"餐馆": VC + "house_tiles_restaurant.png", "斗虫用品店": VC + "house_tiles_bug_shop.png", "铁匠铺": VC + "house_tiles_smith.png",
	"集会所": VC + "house_tiles_hall.png", "木工坊": VC + "house_tiles_carpenter.png", "久野家": VC + "house_tiles_kuno.png",
	"青年合租屋": VC + "house_tiles_share_house.png", "片山家": VC + "house_tiles_katayama.png", "织部染织工坊": VC + "house_tiles_dyehouse.png",
	"野村家": VC + "house_tiles_nomura.png", "小学校": VC + "house_tiles_school.png", "柏木家": VC + "house_tiles_kashiwagi.png",
	"研究住处": VC + "house_tiles_lab.png", "诊所": VC + "house_tiles_clinic.png", "邮务站": VC + "house_tiles_post.png",
	"村长家": VC + "house_tiles_fujino.png", "主角的家": FARM_ART + "house_tiles_farmhouse.png", "旧温室": FARM_ART + "house_tiles_greenhouse.png",
	# 农场开局送的牧棚（2026-11-11 摆上；扩建后的 later_牧棚_2级 由界面按扩建记录换，还没接）
	"牧棚": ART + "later_牧棚_1级.png",
	# 云隐温泉汤屋（2026-11-12 重做，门口蓝红门帘）
	"汤屋": ART + "onsen/house_onsen_bathhouse.png"}
## 设施：标签里有这个词 → 摆什么（宽的地方按间隔摆几件）。
## 告示板 2026-11-16 换成两格宽、比人高的大板（tools/art/order_board/，有新委托时界面换成钉满便签的那张，见 farm.gd 的 _hook_order_board）。
const PROPS := [["告示板", VC + "notice_board_big_h248.png", 0], ["水井", VC + "well_h149.png", 0], ["长椅", "res://assets/map_shop_street/spring/park_bench.png", 3],
	["小公园", "res://assets/map_shop_street/spring/park_bench.png", 3], ["站牌", VC + "signpost_h171.png", 0], ["村牌", VC + "village_gate_sign_h247.png", 0], ["水车", ART + "prop_水车.png", 0],
	["稻荷小祠", ART + "prop_稻荷小祠.png", 0], ["地藏小祠", ART + "prop_地藏小祠.png", 0], ["路边地藏", ART + "prop_路边地藏.png", 0],
	["石碑", ART + "prop_石碑.png", 0], ["警示石", ART + "prop_警示石.png", 0], ["发光苔", ART + "prop_发光苔.png", 0],
	["邮筒", VC + "mailbox_h116.png", 0], ["出货箱", FARM_ART + "shipping_bin.png", 0], ["柴垛", VC + "lumber_logs_h127.png", 0],
	["晒衣竿", ART + "prop_晒衣竿.png", 0], ["屋后小祠", ART + "prop_稻荷小祠.png", 0],
	# 2026-11-11 商店街改版：路灯（夜里亮，见 _props）、花坛、雨水桶、木箱（村中心 C 定稿的现成图）
	["路灯", VC + "iron_lamp_h258.png", 0], ["花坛", VC + "planter_round_h134.png", 0], ["雨水桶", VC + "rain_barrel_h115.png", 0],
	["木箱", VC + "crates_h93.png", 0],
	# 2026-11-15 地图检查 地图-27：潮音滩中部的搁浅渔船、鱼箱、系船桩（现成的海边摆设图）
	["渔船", ART + "prop_渔船.png", 0], ["鱼箱", ART + "prop_鱼箱.png", 0], ["系船桩", ART + "prop_系船桩.png", 0]]
## 没写名字的设施格按地图和大小摆：御岳参道两边、竹林里百鬼夜行的灯点是石灯笼，御岳那块 4×3 的是手水舍；
## 御岳遗址旁 5×4 的是祭坛（标签“祭坛”写在它下面三格，够不着）；汐音海滩三处 3×1 的是晾网架；
## 地藏小路另一处 2×1 是又一座地藏小祠；地下水脉警示石刻旁 3×1 的是水源旧记（石碑），别的是洞里的大石。
const UNLABELED := {"misake": {Vector2i(1, 1): ART + "prop_石灯笼.png", Vector2i(4, 3): ART + "prop_手水舍.png", Vector2i(5, 4): ART + "prop_祭坛.png"},
	"shionone_beach": {Vector2i(3, 1): ART + "prop_渔网架.png"},
	"bamboo_grove": {Vector2i(1, 1): ART + "prop_石灯笼.png"}, "jizo_path": {Vector2i(2, 1): ART + "prop_地藏小祠.png"},
	"underground_stream": {Vector2i(3, 1): ART + "prop_石碑.png", Vector2i(2, 2): ART + "rock_round.png", Vector2i(2, 1): ART + "rock_flat.png"}}
## 沙滩为主的海边图，土路、沙滩都用沙地纹理（地面脚本的“泥路”那一套过渡）；地下水脉的土路用洞穴地面。
const DIRT_AS := {"shionone_beach": ART + "ground_sand.png", "shiomi_harbor": ART + "ground_sand.png", "sea_slope": ART + "ground_sand.png", "underground_stream": ART + "cave_floor.png",
	"cloud_onsen": ART + "onsen/ground_volcanic_gravel.png"}
## 另外摆的（格坐标是脚底中点，不挡路）：御岳参道南口的大鸟居。
## 汐见港：两道栈桥旁停着小渔船，码头边缘几根系船桩，鱼具摊旁一堆鱼箱，沙滩上一个晾网架。
const EXTRA := {"misake": [[ART + "prop_鸟居.png", 38.0, 96.0]],
	"shiomi_harbor": [[ART + "prop_渔船.png", 48.0, 50.0], [ART + "prop_渔船.png", 54.5, 47.0], [ART + "prop_渔船.png", 65.0, 50.5],
		[ART + "prop_系船桩.png", 46.5, 43.0], [ART + "prop_系船桩.png", 57.5, 43.0], [ART + "prop_系船桩.png", 61.5, 43.0],
		[ART + "prop_鱼箱.png", 44.5, 36.0], [ART + "prop_渔网架.png", 38.0, 41.5]]}
## 林子的橡树，一种树两种高度（美术标准 §12.2）；粉花树只当镇里的单棵装饰树。
const FOREST_TREES := [VC + "img_287x320_8a5e7bb1.png", VC + "img_316x352_8d6c52f7.png"]
const BLOSSOM := VC + "img_272x288_4e475173.png"
const TOWNS := ["shop_street", "sakurazaka", "furinkoji", "misake", "bus_stop", "sea_slope", "shiomi_harbor", "cloud_onsen"]
const SHRUBS := [VC + "shrub_round_h142.png", VC + "shrub_azalea_h132.png", VC + "shrub_hydrangea_h143.png"]
const TUFTS := [VC + "tuft_grass_a_h44.png", VC + "tuft_grass_b_h44.png", VC + "tuft_clover_h44.png", VC + "tuft_flower_white_h44.png"]
## 正式农场（地图编号 farm）：布局在 tools/art/farm_formal/，格式只有字符和颜色（farm_formal_layout.py 的 CODE），这里对到上面通用的格子名字；
## 家、温室、出货箱用旧测试农场定稿的图（assets/map_farm/spring/）。宠物窝位置（q）先当草地，宠物窝以后随宠物出现。
const FARM_LAYOUT := "res://tools/art/farm_formal/farm_formal_layout.json"
const FARM_SCENE := "res://tools/art/farm_formal/farm_formal_graybox.tscn"
const FARM_ART := "res://assets/map_farm/spring/"
const FARM_CODES := {"g": "草地", "p": "草地", "q": "草地", "d": "土路", "l": "捕虫草地（高草）", "o": "门前格、出口格", "e": "门前格、出口格",
	"s": "浅水", "w": "深水（河、池塘）", "f": "林子（装饰，砍不动）", "b": "灌木、石头", "r": "礁石、岩石", "H": "住家", "G": "工坊、棚子", "N": "公共建筑",
	"S": "设施、装饰（告示板、水井、长椅……）", "X": "设施、装饰（告示板、水井、长椅……）", "P": "设施、装饰（告示板、水井、长椅……）",
	"D": "装饰树", "h": "隐藏地点、隐藏小路", "v": "隐藏地点、隐藏小路"}
## 御岳惊蛰宫遗址（修复进度 0/11 的那几处，布局里是“空屋（预留）”）：开局是废墟——旧石基铺满占地、四周隔几格一根断柱或空柱础，
## 里面散几堆碎瓦、大的那几处横一根倒梁。修复后的样子以后随修复进度另画。
const RUIN_FLOOR := ART + "ruin_floor.png"
const RUIN_PILLARS := [ART + "prop_断柱.png", ART + "prop_柱础.png"]
const RUIN_RUBBLE := ART + "prop_碎瓦.png"
const RUIN_BEAM := ART + "prop_倒梁.png"
## 海面层要知道礁石在哪（2026-11-17，用户：浪拍在石头上没效果，石头像贴在浪上的图）：每块礁石底边一个椭圆
## （中心 x、中心 y、半宽、半高，世界单位），海面着色器按它让浪绕开石头、拍上去起白沫溅水花、退浪留湿痕、浅水里一圈波纹。
func _sea_rocks(ctx: Dictionary, m: Node2D) -> void:
	var out := PackedVector4Array()
	for o in ctx.reefs:
		if not is_instance_valid(o): continue
		var w: float = o.texture.get_width() * o.scale.x
		var h: float = o.texture.get_height() * o.scale.y
		# 只记挨着水的（石脚两格内有海或浅水），岬角里面的石头碰不到浪
		var fc := Vector2i(floori(o.position.x / T), floori((o.position.y - 1.0) / T))
		var near := false
		for dy in range(-2, 3):
			for dx in range(-3, 4):
				if _name(ctx, fc + Vector2i(dx, dy)) in ["海", "浅水"]: near = true
		if not near: continue
		out.append(Vector4(o.position.x, o.position.y - h * 0.17, w * 0.40, h * 0.19))
	m.get_node("地面").sea_rocks = out
	_counts["海边礁石"] = out.size()


## 碰撞（2026-11-09，见 _collide）。
## 整张挡路表（每张图一行一串，"#" 挡、"." 能走），村民生成脚本 tools/data/build_villagers.py 用它定地点、节日站位能不能站。
const WALK_GRIDS := "res://tools/art/map_grid/walk_grids.json"
## 矮的东西：整个底面挡路。
const LOW := ["灌木", "林缘灌木", "大石", "礁石", "设施", "另摆", "碎瓦", "倒梁", "断柱"]
## 细长或贴地薄的（按图名开头）只挡脚下一行。
const THIN := ["notice_board", "signpost", "park_bench", "mailbox", "shipping_bin", "iron_lamp", "prop_石碑", "prop_警示石", "prop_晒衣竿", "prop_石灯笼",
	"prop_渔网架", "prop_系船桩", "prop_鱼箱", "prop_发光苔", "prop_断柱", "prop_柱础"]
## 不另外挡路的：渔船停在水上（水本来就挡）。
const NO_BLOCK := ["prop_渔船"]
## 海边单块礁石最多几格（布局里一块礁石画成的小椭圆）；更大的是岬角、礁石带，照旧逐格摆、整片挡。
const ROCK_ONE := 12
## 画面上空着就放开的布局格（_collide 3.5，2026-11-15 空气墙）：纯装饰、整块挡的几种。能砍的树格补树（_bare_wild_trees），
## 坎、水、温泉沉积、惊蛰宫遗址（空屋预留）、门这些不在这里（画面上本来看得出，或另有规则）。房子格是占地比图大的那几格
## （屋后、二楼两侧），背景规则表里这些房子同样不挡（config/decor_rules.json，tools/qa/walls_hitch/fit_house_cells.gd 算的）。
const OPEN_IF_BARE := ["林子（装饰，砍不动）", "灌木、石头", "设施、装饰（告示板、水井、长椅……）", "礁石、岩石", "草地", "土路", "沙滩",
	"公共建筑", "住家", "店铺", "工坊、棚子"]
## 树干（按图名）：脚底往左、往右各多少世界单位算树干（量的是图最下 8% 那一行不透明的宽度，收了两三成），树干占几行。
## 一格和这段重叠 6 单位以上就挡；没列的树按左右各 6 单位、一行。
const TRUNKS := {"tree_camphor_h372": [13.0, 14.0, 1], "tree_willow_h397": [8.0, 3.0, 1], "img_272x288_4e475173": [5.0, 7.0, 1],
	"img_287x320_8a5e7bb1": [7.0, 8.0, 1], "img_316x352_8d6c52f7": [10.0, 10.0, 1], "tree_sacred": [28.0, 27.0, 2]}
## 鸟居只挡两根柱子（脚底往左右多少世界单位）。
const TORII := "prop_鸟居"
const TORII_PILLARS := [[-40.0, -21.5], [21.5, 40.0]]
## 终点站村口大牌坊（2026-11-19）同样只挡两根立柱的石墩（图宽 96 世界单位，墩在两端往里 4～17 单位）。
const GATE_SIGN := "village_gate_sign_h247"
const GATE_PILLARS := [[-44.0, -30.0], [30.0, 44.0]]
## 房子最上面这么多成的行（屋顶）放开，人能走到屋顶后面（变淡照旧）。
const ROOF_OPEN := 0.2
## 矮东西的底面不压这些格（路、门口、出口、桥、广场、隐藏小路；点位、触发点所在的格另算）：压到了左右挪开（不缩小，比例尺定了大小）。
const PROTECT := ["土路", "石板路、广场", "石阶", "门前格、出口格", "桥", "节日、早市用地", "隐藏地点、隐藏小路"]
## 农场的原始格子代码里另外要让开的：宠物窝位置（q）。
const FARM_PROTECT := "q"

var _sway := {}
var _tex := {}
var _counts := {}


func _initialize() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="): only = a.substr(4)
	for f in DirAccess.get_files_at(LAYOUTS):
		if not f.ends_with(".json") or f.begins_with("room_"): continue
		var id := f.get_basename()
		if only != "" and id != only: continue
		if FileAccess.file_exists("res://tools/art/map_grid/%s_v2_art.json" % id):   # 第二版正式格式的地图由 build_outdoor_v2.gd 摆，这里不碰
			print("ART %s：第二版用 build_outdoor_v2.gd，跳过" % id)
			continue
		_build(id)
	if only == "" or only == "farm": _build("farm")
	quit()


func _t(path: String) -> Texture2D:
	if not _tex.has(path): _tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


func _h(key: String) -> float:
	return float(key.sha256_text().substr(0, 8).hex_to_int()) / 4294967296.0


func _sway_mat(amplitude: float) -> ShaderMaterial:
	if not _sway.has(amplitude):
		var m := ShaderMaterial.new()
		m.shader = load("res://tools/art/map_format/tree_sway.gdshader")
		m.set_shader_parameter("amplitude_px", amplitude)
		_sway[amplitude] = m
	return _sway[amplitude]


func _build(id: String) -> void:
	var farm := id == "farm"
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FARM_LAYOUT if farm else LAYOUTS + id + ".json"))
	var path := FARM_SCENE if farm else SCENES + id + ".tscn"
	if not ResourceLoader.exists(path): return
	var m: Node2D = load(path).instantiate()
	_counts = {}
	var rows: Array = data.rows
	var codes: Dictionary = data.get("codes", {})
	var W := int(data.size[0])
	var H := int(data.size[1])
	var names := PackedStringArray()
	names.resize(W * H)
	for y in H:
		var row: String = rows[y]
		for x in W:
			names[y * W + x] = str(FARM_CODES.get(row[x], "草地")) if farm else str(codes[row[x]].get("name", row[x]))
	for layer in ["摆设", "阴影", "桥码头", "贴地"]:
		for c in m.get_node(layer).get_children():
			if String(c.name).begins_with("美术"): c.free()
	_ground(m, id)
	var cover := PackedByteArray()
	cover.resize(W * H)
	for i in W * H:
		if names[i] in GROUND_ONLY: cover[i] = 1
	var shadows := []
	var objects: Node2D = m.get_node("摆设")
	var flat: Node2D = m.get_node("贴地")
	var bridges: Node2D = m.get_node("桥码头")
	var ctx := {"id": id, "W": W, "H": H, "names": names, "cover": cover, "shadows": shadows, "objects": objects, "flat": flat, "bridges": bridges, "data": data, "tall": [], "m": m, "reefs": [], "art": _map_art(id)}
	_forests(ctx)
	OnsenArt.build(ctx, self)
	_wild_trees(ctx)
	_deco_trees(ctx)
	_shrubs(ctx)
	_rocks(ctx)
	_reeds_and_tufts(ctx)
	_bridges(ctx)
	_cliffs(ctx)
	_houses(ctx)
	_ruins(ctx)
	_fences(ctx)
	_props(ctx)
	if ctx.art != null:
		ctx.art.dressing(ctx, self)
		ctx.art.ground_smooth(ctx, self)
	_fit_models(ctx)
	if ctx.art != null and ctx.art.has_method("declutter"): ctx.art.declutter(ctx, self)
	for e in EXTRA.get(id, []):
		if _t(e[0]) != null: _add(objects, _t(e[0]), Vector2(float(e[1]) * T, float(e[2]) * T), "另摆")
	_bare_wild_trees(ctx, m)
	_collide(ctx, m)
	_sea_rocks(ctx, m)
	var sh := Node2D.new()
	sh.name = "美术_影子"
	sh.set_script(Shadows)
	var shapes := PackedVector4Array()
	var alphas := PackedFloat32Array()
	for s in shadows:
		shapes.append(s[0])
		alphas.append(s[1])
	sh.shapes = shapes
	sh.alphas = alphas
	m.get_node("阴影").add_child(sh)
	# 灰盒色块：画了美术的格透明，名字、虚线框、格子线都去掉。
	var view: Node2D = m.get_node("灰盒")
	var cells: PackedByteArray = view.cells
	var palette: Dictionary = view.palette.duplicate()
	palette[32] = Color(0, 0, 0, 0)
	for i in mini(cells.size(), cover.size()):
		if cover[i] == 1: cells[i] = 32
	view.cells = cells
	view.palette = palette
	view.labels = []
	view.dashed = []
	view.grid = false
	var left := 0
	var left_kinds := {}
	for i in cover.size():
		if cover[i] == 0:
			left += 1
			left_kinds[names[i]] = int(left_kinds.get(names[i], 0)) + 1
	print("ART %s：%s；还是色块的格 %d %s" % [id, JSON.stringify(_counts), left, JSON.stringify(left_kinds)])
	print(Builder.save(m, path))
	m.free()


## 比例尺（docs/art/比例尺.md，2026-11-22 用户：“石灯笼一个大一个小，之前不是已经把比例尺定好了吗”）：
## 摆设层里图名对得上 config/outdoor_scale.json 的 map_object_models 的（石灯笼、路灯、告示板、长椅、小木牌、稻草人、条凳……），
## 一律按型号装框（ui/components/outdoor_scale.gd 的 fit_model，宽高进 ±8%），同型号画面一样大；之后去重叠、让路只挪不缩。
func _fit_models(ctx: Dictionary) -> void:
	var models: Dictionary = Ruler.TABLE.data.get("map_object_models", {})
	if models.is_empty(): return
	for o in ctx.objects.get_children():
		if not o is Sprite2D or o.texture == null: continue
		var file: String = o.texture.resource_path.get_file().get_basename()
		for prefix in models:
			if file.begins_with(prefix):
				var k := Ruler.texture_scale(o.texture, String(models[prefix]))
				_refit(ctx, o, k / 0.25, 0.0)
				o.set_meta("model_fit", true)   # 挡路底面按实际大小算（_foot_rect），之后让路只平移
				_counts["按型号"] = int(_counts.get("按型号", 0)) + 1
				break


## 地面、水岸、耕地的纹理：村中心 C 定稿的（spring 目录，换季时地图把 /spring/ 换成季节名）。
func _ground(m: Node2D, id: String) -> void:
	var g: Node = m.get_node("地面")
	g.grass_tex = _t(VC + "ground_lawn.png")
	g.dirt_tex = _t(VC + "ground_dirt.png")
	if DIRT_AS.has(id) and _t(DIRT_AS[id]) != null: g.dirt_tex = _t(DIRT_AS[id])
	# 洞里没有草：草地那套也换成洞穴地面（岩体边、摆设底下的格子数据是草地）。
	if id == "underground_stream" and _t(ART + "cave_floor.png") != null: g.grass_tex = _t(ART + "cave_floor.png")
	g.stone_tex = _t(VC + "ground_paving_stone.png")
	g.water_tex = _t(VC + "water_tile.png")
	g.water_mask = _t(VC + "water_mask.png")
	g.water_edge = _t(VC + "water_edge.png")
	g.stone_water_mask = _t(VC + "stone_water_mask.png")
	g.stone_water_edge = _t(VC + "stone_water_edge.png")
	for n in ["玩家地砖", "耕地"]:
		var l: Node = m.get_node(n)
		l.grass_tex = g.grass_tex
		l.dirt_tex = g.dirt_tex
		l.stone_tex = g.stone_tex
	var soil: Node = m.get_node("耕地")
	soil.soil_dry_tex = _t(VC + "soil_dry_tile.png")
	soil.soil_wet_tex = _t(VC + "soil_wet_tile.png")


func _add(parent: Node2D, tex: Texture2D, foot: Vector2, name: String, sway := 0.0, tint := Color.WHITE, flip := false, fade := false) -> Sprite2D:
	var s := Sprite2D.new()
	s.set_script(MapObject)
	s.name = "美术_%s_%d" % [name, parent.get_child_count()]
	s.texture = tex
	s.centered = false
	s.scale = Vector2(0.25, 0.25)
	s.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	s.position = foot.round()
	s.flip_h = flip
	s.modulate = tint
	if sway > 0.0: s.material = _sway_mat(sway)
	if fade:
		var w := tex.get_width() / 4.0
		var h := tex.get_height() / 4.0
		s.fade_rect = Rect2(-w * 0.45, -h, w * 0.9, h - 6.0)
	parent.add_child(s)
	_counts[name] = int(_counts.get(name, 0)) + 1
	return s


## 某种格子的连通块：[[格子...], x0, y0, x1, y1]。
func _comps(ctx: Dictionary, kinds: Array) -> Array:
	var W: int = ctx.W
	var H: int = ctx.H
	var names: PackedStringArray = ctx.names
	var seen := {}
	var out := []
	for y in H:
		for x in W:
			var i := y * W + x
			if seen.has(i) or not names[i] in kinds: continue
			var stack := [Vector2i(x, y)]
			seen[i] = true
			var cells := []
			var lo := Vector2i(x, y)
			var hi := Vector2i(x, y)
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				cells.append(c)
				lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
				hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = c + d
					var j := n.y * W + n.x
					if n.x >= 0 and n.y >= 0 and n.x < W and n.y < H and not seen.has(j) and names[j] in kinds:
						seen[j] = true
						stack.append(n)
			out.append([cells, lo.x, lo.y, hi.x + 1, hi.y + 1])
	return out


func _name(ctx: Dictionary, c: Vector2i) -> String:
	if c.x < 0 or c.y < 0 or c.x >= int(ctx.W) or c.y >= int(ctx.H): return ""
	return ctx.names[c.y * int(ctx.W) + c.x]


## 林子（美术标准 §12.2）：一片只用一种树，横 40、竖 24 单位一棵交错密排（抖动 ±11、±6）；
## 越往里越暗、越偏蓝绿：k = clamp((深度 − 10) / 60, 0, 1)，颜色乘到 (0.5, 0.62, 0.62)，k > 0.3 的一半左右翻转；
## 最外一排带影子、人走到后面变淡；朝南的林缘底下一排灌木盖住树脚。
func _forests(ctx: Dictionary) -> void:
	var W: int = ctx.W
	var H: int = ctx.H
	var kind := "林子（装饰，砍不动）"
	# 每格离林子外面有几格（四向走）。
	var dist := PackedInt32Array()
	dist.resize(W * H)
	var queue := []
	for y in H:
		for x in W:
			var i := y * W + x
			if ctx.names[i] == kind:
				dist[i] = 999
			else:
				dist[i] = 0
				queue.append(Vector2i(x, y))
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= W or n.y >= H: continue
			var j := n.y * W + n.x
			if dist[j] > dist[c.y * W + c.x] + 1:
				dist[j] = dist[c.y * W + c.x] + 1
				queue.append(n)
	var k_comp := 0
	for comp in _comps(ctx, [kind]):
		var inside := {}
		for c in comp[0]:
			inside[c] = true
			ctx.cover[c.y * W + c.x] = 1
		k_comp += 1
		var bamboo := _t(ART + "bamboo_clump.png") if ctx.id == "bamboo_grove" else null
		var step := Vector2(30.0, 18.0) if bamboo != null else Vector2(40.0, 24.0)
		var shop: bool = ctx.art != null and not ctx.data.get("forests", []).is_empty()
		var r := 0
		var y := float(comp[2]) * T + 10.0
		while y <= float(comp[4]) * T + 4.0:
			var x := float(comp[1]) * T + (step.x / 2.0 if r % 2 == 1 else 0.0)
			while x <= float(comp[3]) * T + 8.0:
				var key := "%s|%d|%d" % [ctx.id, int(x), int(y)]
				var foot := Vector2(x + (_h(key + "x") - 0.5) * 22.0, y + (_h(key + "y") - 0.5) * 12.0)
				var cell := Vector2i(floori(foot.x / T), floori((foot.y - 1.0) / T))
				# 脚底只压进这一格上沿几个单位时，树干其实画在上面一格，挡的（脚下这格，背景规则表 foot）却是一块空草地，
				# 林子边上就是空气墙（2026-11-15）。往下挪到落进这格 6 单位（最多挪 5 单位，看不出来），挡的格不变。
				var into := fposmod(foot.round().y - 1.0, T) + 1.0
				if into < 6.0: foot.y += 6.0 - into
				if inside.has(cell):
					var depth := float(dist[cell.y * W + cell.x]) * T
					var k := clampf((depth - 10.0) / 60.0, 0.0, 1.0)
					var tint := Color.WHITE.lerp(Color(0.5, 0.62, 0.62), k)
					var front := not inside.has(cell + Vector2i(0, 1))
					var tex := _t(FOREST_TREES[0 if _h(key + "s") < 0.6 else 1])
					# 月影竹林的林子是竹子（一片只用一种，美术标准 §12.2 的竹丛只用竹）。
					if bamboo != null: tex = bamboo
					# 商店街：按这棵树落在哪片林子挑树种（扁柏、山毛榉、椎、朴、梅、竹），竹林里隔一行少种一半，竹丛比树窄
					if shop:
						var sp: String = ctx.art.forest_species(ctx, cell)
						if sp == "bamboo" and _h(key + "b") < 0.35:
							x += step.x
							continue
						var st: Texture2D = ctx.art.forest_tex(sp, _h(key + "s"))
						if st != null: tex = st
					_add(ctx.objects, tex, foot, "林子", 3.0, tint, k > 0.3 and _h(key + "f") < 0.5, front)
					if front:
						ctx.shadows.append([Vector4(foot.x, foot.y - 2.0, tex.get_width() / 4.0 * 0.55 / 2.0, 7.0), 0.3])
				x += step.x
			y += step.y
			r += 1
		# 朝南的林缘（下面一格能走、不是水）底下一排灌木盖住树脚，约三格一丛。
		var bush := _t(VC + "bush_dense_h116.png")
		for c in comp[0]:
			var below := _name(ctx, c + Vector2i(0, 1))
			if inside.has(c + Vector2i(0, 1)) or below == "" or below in ["深水（河、池塘）", "海"]: continue
			if posmod(c.x, 3) != 0: continue
			_add(ctx.objects, bush, Vector2(c.x * T + 8.0, (c.y + 1) * T + 2.0), "林缘灌木")


## 能砍的野树（2026-11-09，开发定，用户 2026-11-09 授权；美术标准 §12.1、§24）：物品批次画的树做成的四季图
## （prepare_wild_trees.gd，assets/map_world/<季节>/wildtree_<树种>.png），树种按地方定（见下面 WILD_TREES、_tree_species），一片一种树，
## 单棵（两三格以内）一格一棵；成片的按交错行密排（横 32、竖 20 单位，抖动 ±6、±3），脚落在这片的格里，
## 朝南的边上每格附近都要有一棵（不露出空草地却挡路的格）。每棵挂 item_id（以后接砍树玩法用），会摇（3 像素）、人走到后面变淡，
## 朝南那排有影子。砍树玩法在新地图还没接上，这里只换画面，挡路照旧是这些格。
## 2026-11-12 晚主管定：樱→柿树 persimmon、柳→桤木 alder、樟→白桦 birch（装饰树和能砍的树必须不同品种，一眼分得开）；下面的说明里柳、樟、樱照此读。
## 能砍的树不贴着林子边摆（榉、橡和林子的圆阔叶树靠位置分开）。
## 2026-11-12 野树扩成 10 种（主管定：杉 cedar、松 pine、橡 sawtooth_oak、枫 maple、樱 sakura、银杏 ginkgo、栗 chestnut、柳 willow、榉 zelkova、樟 camphor），
## 按地方分：山上、高处多杉松；村里、神社附近樱、银杏；河边湖边柳；森林里橡、榉、栗、枫；樟零散（单棵的才可能是樟）。
## 每片林子只挑一种（这张图的树种表里按位置挑），离水两格内的那片换成柳（山上的图除外）。松、柳、樟的图美术会话在画，先用缩小的农场松树、村里柳树和樟树图占位。
const WILD_TREES := {"cicada_forest": ["sawtooth_oak", "zelkova", "chestnut", "maple"], "cedar_forest": ["cedar", "cedar", "pine"],
	"star_crater": ["cedar", "pine"], "kyokyoku_trail": ["cedar", "pine", "maple"], "bamboo_grove": ["maple"], "cloud_onsen": ["maple", "pine"],
	"aoba_gorge": ["pine", "cedar", "maple"], "mirror_lake": ["zelkova", "maple", "sawtooth_oak"], "reed_boardwalk": ["zelkova", "chestnut"],
	"jizo_path": ["pine", "cedar"], "hinata_slope": ["chestnut", "pine"], "sea_slope": ["pine", "persimmon"], "shionone_beach": ["pine"],
	"shiomi_harbor": ["pine"], "bus_stop": ["persimmon", "ginkgo"], "shop_street": ["persimmon", "ginkgo"], "sakurazaka": ["persimmon", "ginkgo"],
	"furinkoji": ["persimmon", "ginkgo"], "misake": ["ginkgo", "persimmon", "cedar"], "tadokoro_ranch": ["chestnut", "zelkova"]}
const MOUNTAIN_MAPS := ["star_crater", "kyokyoku_trail", "cedar_forest", "aoba_gorge", "jizo_path"]


## 这片林子种什么（一片一种）：离水两格内的换成柳（山上的图除外）；两三格以内的单棵有三成是樟；别的按位置在这张图的树种表里挑。
func _tree_species(ctx: Dictionary, comp: Array) -> String:
	var key := "%s|树种|%d|%d" % [ctx.id, comp[1], comp[2]]
	# 布局里指定了树种的林子（wood 表，键是这片最左、最上格；同运行时 clear_world._grid_wood_species）
	var forced: Dictionary = ctx.data.get("wood", {})
	# 布局 wood 表写的是运行时的树种名（clear_world.GRID_WOOD），橡树运行时叫 oak、图叫 sawtooth_oak：要换回图名，
	# 不然找不到 wildtree_oak.png 整片不画、格子照样挡路（2026-11-15 蝉时雨森林 143 片橡树丛成了空气墙）。
	if forced.has("%d,%d" % [comp[1], comp[2]]):
		var sp := str(forced["%d,%d" % [comp[1], comp[2]]])
		return "sawtooth_oak" if sp == "oak" else sp
	var single: bool = comp[0].size() <= 3
	if single and _h(key + "樟") < 0.3: return "birch"
	var wet := false
	for c in comp[0]:
		if _water_count(ctx, Rect2i(c.x - 3, c.y - 3, 7, 7)) > 0: wet = true
	# 村里另外摆的单棵野树（2026-11-12）：离水三格内的是柳，别的是樟
	if single and ctx.id in TOWNS: return "alder" if wet else "birch"
	if not ctx.id in MOUNTAIN_MAPS:
		for c in comp[0]:
			if _water_count(ctx, Rect2i(c.x - 2, c.y - 2, 5, 5)) > 0: return "alder"
	var list: Array = WILD_TREES.get(ctx.id, ["zelkova", "maple"])
	return str(list[int(_h(key) * list.size()) % list.size()])


func _wild_trees(ctx: Dictionary) -> void:
	for comp in _comps(ctx, ["能砍的树"]):
		var inside := {}
		for c in comp[0]:
			inside[c] = true
			ctx.cover[c.y * int(ctx.W) + c.x] = 1
		var single: bool = comp[0].size() <= 3
		var sp: String = _tree_species(ctx, comp)
		var tex := _t(ART + "wildtree_%s.png" % sp)
		if tex == null: continue
		var placed := {}
		if single:
			for c in comp[0]:
				_wild(ctx, tex, Vector2((c.x + 0.5) * T, (c.y + 1) * T - 2.0), sp, true)
			continue
		var r := 0
		var y := float(comp[2]) * T + 12.0
		while y <= float(comp[4]) * T + 2.0:
			var x := float(comp[1]) * T + 8.0 + (16.0 if r % 2 == 1 else 0.0)
			while x <= float(comp[3]) * T:
				var key := "%s|野树|%d|%d" % [ctx.id, int(x), int(y)]
				var foot := Vector2(x + (_h(key + "x") - 0.5) * 12.0, y + (_h(key + "y") - 0.5) * 6.0)
				var cell := Vector2i(floori(foot.x / T), floori((foot.y - 1.0) / T))
				foot = Vector2(
					clampf(foot.x, float(cell.x * int(T) + 1), float((cell.x + 1) * int(T) - 1)),
					clampf(foot.y, float(cell.y * int(T) + 2), float((cell.y + 1) * int(T) - 1))
				)
				if inside.has(cell) and not placed.has(cell):
					placed[cell] = true
					_wild(ctx, tex, foot, sp, not inside.has(cell + Vector2i(0, 1)))
				x += 32.0
			y += 20.0
			r += 1
		# 朝南的边：这格和左右一格都没树就补一棵，免得露出挡路的空草地。
		for c in comp[0]:
			if inside.has(c + Vector2i(0, 1)): continue
			if placed.has(c) or placed.has(c + Vector2i(1, 0)) or placed.has(c - Vector2i(1, 0)): continue
			placed[c] = true
			_wild(ctx, tex, Vector2((c.x + 0.5) * T, (c.y + 1) * T - 2.0), sp, true)


func _wild(ctx: Dictionary, tex: Texture2D, foot: Vector2, sp: String, shadow: bool) -> Sprite2D:
	var s := _add(ctx.objects, tex, foot, "能砍的树", 3.0, Color.WHITE, false, true)
	s.item_id = "wild_tree_" + sp
	MapObject.anchor_tree(s)  # 图里的树根正好落在脚底（2026-11-15，游戏载入时也会按图再摆一次）
	if shadow: ctx.shadows.append([Vector4(foot.x, foot.y - 2.0, tex.get_width() / 4.0 * 0.55 / 2.0, 7.0), 0.3])
	return s


## 能砍的树格画面上空着的补一棵（2026-11-15，用户：蝉时雨森林很多空气墙，明明什么都没有却走不过去）：运行时每个够得着的
## “能砍的树”格都是一棵能砍的树、照样挡路（clear_world._grid_trees，一格一棵）；上面按交错的行摆的树丛，边上有的格自己没树、
## 旁边的树冠也没盖到，画面上是一块空草地。等别的东西都摆完，按空气墙检查（tools/qa/air_walls.gd）同一套遮盖算法，
## 够得着、不透明像素不到一成的格在格子中间补一棵同种的树；从下往上补（下面补的树冠会盖住上面的格）。
func _bare_wild_trees(ctx: Dictionary, m: Node2D) -> void:
	var W: int = ctx.W
	var codes: Dictionary = ctx.data.get("codes", {})
	var walk_names := {}
	for k in codes: walk_names[str(codes[k].get("name", k))] = bool(codes[k].get("walk", false))
	var buckets := AirWalls.sprite_buckets(m, ["摆设", "最前"])
	var n := 0
	for comp in _comps(ctx, ["能砍的树"]):
		var sp: String = _tree_species(ctx, comp)
		var tex := _t(ART + "wildtree_%s.png" % sp)
		if tex == null: continue
		var cells: Array = comp[0].duplicate()
		cells.sort_custom(func(a, b): return a.y > b.y or (a.y == b.y and a.x < b.x))
		for c in cells:
			var reach := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = c + d
				if _in(ctx, q) and walk_names.get(ctx.names[q.y * W + q.x], false): reach = true
			if not reach or AirWalls.cover_of(c, buckets) >= AirWalls.EMPTY_BELOW: continue
			var s := _wild(ctx, tex, Vector2((c.x + 0.5) * T, (c.y + 1) * T - 2.0), sp, true)
			AirWalls.add_sprite(buckets, s, m)
			n += 1
	if n > 0: print("  能砍的树格空着的补了 %d 棵" % n)


## 装饰树：大块（4×4 以上）是地标樟树，水边的是柳树，单格的是小一号的阔叶树。
func _deco_trees(ctx: Dictionary) -> void:
	for comp in _comps(ctx, ["装饰树"]):
		for c in comp[0]: ctx.cover[c.y * int(ctx.W) + c.x] = 1
		var w: int = comp[3] - comp[1]
		var foot := Vector2((comp[1] + comp[3]) / 2.0 * T, comp[4] * T - 2.0)
		var near_water := false
		for c in comp[0]:
			for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, 1)]:
				if _name(ctx, c + d) in ["深水（河、池塘）", "浅水"]: near_water = true
		var path := VC + "tree_willow_h397.png" if near_water else (VC + "tree_camphor_h372.png" if w >= 4 else (BLOSSOM if ctx.id in TOWNS else FOREST_TREES[0]))
		# 御岳最大的那棵是清源神社的御神木（剧情里神木下的石碑就在它跟前，美术标准 §12.3：神木只在剧情点单独用）。
		if ctx.id == "misake" and w >= 6 and ResourceLoader.exists(ART + "tree_sacred.png"): path = ART + "tree_sacred.png"
		# 商店街广场的神木（2026-11-11 主管定广场地标）：专画的 tree_plaza_shinboku（老樟树、石围栏、小祠）到了就用它，之前用御岳的神木图占位。
		if ctx.id == "shop_street" and w >= 6:
			path = ART + "tree_plaza_shinboku.png" if ResourceLoader.exists(ART + "tree_plaza_shinboku.png") else ART + "tree_sacred.png"
		# 农场那棵标的是装饰樟树。
		if ctx.id == "farm": path = VC + "tree_camphor_h372.png"
		var tex := _t(path)
		var tree := _add(ctx.objects, tex, foot, "装饰树", 7.0 if near_water else 4.0, Color.WHITE, _h("%s|%d|%d" % [ctx.id, comp[1], comp[2]]) < 0.5, true)
		ctx.tall.append({"kind": "tree", "node": tree, "cells": comp[0]})
		ctx.shadows.append([Vector4(foot.x, foot.y - 2.0, tex.get_width() / 4.0 * 0.55 / 2.0, 7.0), 0.3])


## 灌木、石头：先都用开花灌木和圆灌木（石头的图还没画）；连成一排的隔一格一丛。
func _shrubs(ctx: Dictionary) -> void:
	var stones := [_t(ART + "rock_round.png"), _t(ART + "rock_grass.png")]
	for comp in _comps(ctx, ["灌木、石头"]):
		var kind := int(_h("%s|丛|%d|%d" % [ctx.id, comp[1], comp[2]]) * SHRUBS.size()) % SHRUBS.size()
		var tex := _t(SHRUBS[kind])
		if ctx.art != null:
			var st: Texture2D = ctx.art.tex(ctx.art.SHRUBS[int(_h("%s|丛|%d|%d" % [ctx.id, comp[1], comp[2]]) * ctx.art.SHRUBS.size()) % ctx.art.SHRUBS.size()])
			if st != null: tex = st
		# 野外的“灌木、石头”约三成是大石（只是风景，不能敲；能敲的小石块是别的东西）。
		if not ctx.id in TOWNS and stones[0] != null and _h("%s|石|%d|%d" % [ctx.id, comp[1], comp[2]]) < 0.3:
			tex = stones[int(_h("%s|石种|%d" % [ctx.id, comp[1]]) * 2.0) % 2]
		for c in comp[0]:
			ctx.cover[c.y * int(ctx.W) + c.x] = 1
			if comp[0].size() > 1 and posmod(c.x + c.y, 2) == 1: continue
			var foot := Vector2(c.x * T + 8.0, (c.y + 1) * T - 1.0)
			_add(ctx.objects, tex, foot, "灌木", 2.0)
			ctx.shadows.append([Vector4(foot.x, foot.y - 1.0, tex.get_width() / 4.0 * 0.4, 3.0), 0.2])


## 紧挨着水（周围八格有水）的格：长草、小草丛的叶子会伸到水面上、盖住岸边的卵石（用户 2026-11-12 试玩截图），这些格不撒。
func _by_water(ctx: Dictionary, c: Vector2i) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var n: String = _name(ctx, c + Vector2i(dx, dy))
			if n in ["浅水", "深水（河、池塘）", "海", "温泉池"]: return true
	return false


## 芦苇格一半摆一丛芦苇（能走、随风摆）；捕虫草地多撒长草，草地上零星撒贴地小草丛（美术标准 §7、§13：低对比、不描边）。
func _reeds_and_tufts(ctx: Dictionary) -> void:
	var W: int = ctx.W
	var reeds := _t(VC + "reeds_tall_h128.png")
	for i in ctx.names.size():
		var c := Vector2i(i % W, i / W)
		var key := "%s|草|%d" % [ctx.id, i]
		match ctx.names[i]:
			"芦苇":
				if _h(key) < 0.55: _add(ctx.objects, reeds, Vector2(c.x * T + 8.0 + (_h(key + "x") - 0.5) * 8.0, (c.y + 1) * T - 1.0), "芦苇", 4.0)
			"捕虫草地（高草）":
				if _h(key) < 0.35 and not _by_water(ctx, c): _add(ctx.flat, _t(VC + "tuft_grass_b_h68.png"), Vector2(c.x * T + 8.0, (c.y + 1) * T - 2.0), "长草")
			"草地":
				if _h(key) < 0.03 and not _by_water(ctx, c): _add(ctx.flat, _t(TUFTS[int(_h(key + "t") * TUFTS.size()) % TUFTS.size()]), Vector2(c.x * T + 8.0, (c.y + 1) * T - 2.0), "小草")


## 桥那块的外接长方形里不是桥的格：都是岸上能走的地（草、路、沙、门前、石阶）就返回这些格，有水、树、房子这些就返回 null。
const BRIDGE_BANK := ["草地", "土路", "石板路、广场", "石阶", "沙滩", "门前格、出口格", "捕虫草地（高草）", "芦苇"]
func _bridge_box_extra(ctx: Dictionary, comp: Array):
	var inside := {}
	for c in comp[0]: inside[c] = true
	var out := []
	for y in range(comp[2], comp[4]):
		for x in range(comp[1], comp[3]):
			var c := Vector2i(x, y)
			if inside.has(c): continue
			if not _name(ctx, c) in BRIDGE_BANK: return null
			out.append(c)
	return out


func _water_count(ctx: Dictionary, r: Rect2i) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if _name(ctx, Vector2i(x, y)) in ["浅水", "深水（河、池塘）", "海"]: n += 1
	return n


## 这一行（列）格子都是岸上能走的地：桥头能伸过去。
func _bank_line(ctx: Dictionary, r: Rect2i) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if not _name(ctx, Vector2i(x, y)) in BRIDGE_BANK: return false
	return true


## 桥：整整齐齐的长方形桥用整张桥图——南北向的用村中心定稿的木桥图（掐头去尾、中间接长），东西向的用横桥图
## （按桥面宽窄整体等比缩放，不压扁）；斜着一格格错开的、拐弯的桥和木栈道按格铺木板桥面（art_fill.gd，边上压暗当桥沿）。
func _bridges(ctx: Dictionary) -> void:
	var tex := _t(VC + "img_256x473_e14bd987.png")
	var across := _t(ART + "bridge_h.png")
	if ctx.art != null and ctx.art.tex("bridge_stone") != null: across = ctx.art.tex("bridge_stone")
	var planks := _t(ART + "deck_planks.png")
	for comp in _comps(ctx, ["桥"]):
		if ctx.art != null and ctx.art.bridge(ctx, self, comp): continue
		var w: int = comp[3] - comp[1]
		var h: int = comp[4] - comp[2]
		var rect: bool = comp[0].size() == w * h
		if ctx.art != null and ctx.art.tex("bridge_wood") != null and ctx.art.tex("bridge_stone") != null:
			across = ctx.art.tex("bridge_wood") if h <= 2 else ctx.art.tex("bridge_stone")
		# 布局里桥只铺在水格上（only=wh），河岸不齐时桥缺一角、多一截，按格铺木板就成了带豁口的木板（用户 2026-11-12）。
		# 缺的格都是岸上能走的地时，整块长方形当桥画（两头搭在岸上），盖住的岸上那几格也算桥（不再撒草、摆东西）。
		var box_extra = _bridge_box_extra(ctx, comp)
		if not rect and comp[0].size() * 2 >= w * h and mini(w, h) <= 5 and box_extra != null:
			rect = true
			for c in box_extra: ctx.cover[c.y * int(ctx.W) + c.x] = 1
		var b := Node2D.new()
		# 桥的走向看河往哪流（2026-11-12）：桥上下两头外面是水（河南北流）就是东西向的桥，左右两头外面是水就是南北向的桥；
		# 原来按长宽比定，路口宽的桥（商店街、御岳、潮风坂）画成了顺着河摆的竖桥。桥头往两岸各伸一格（那一格是能走的地才伸），石墩落在岸上。
		var ns := _water_count(ctx, Rect2i(comp[1], comp[2] - 1, w, 1)) + _water_count(ctx, Rect2i(comp[1], comp[4], w, 1))
		var ew := _water_count(ctx, Rect2i(comp[1] - 1, comp[2], 1, h)) + _water_count(ctx, Rect2i(comp[3], comp[2], 1, h))
		var east_west: bool = ns > ew if ns != ew else w > h
		var top: int = comp[2] - (1 if _bank_line(ctx, Rect2i(comp[1], comp[2] - 1, w, 1)) else 0)
		var bottom: int = comp[4] + (1 if _bank_line(ctx, Rect2i(comp[1], comp[4], w, 1)) else 0)
		var left: int = comp[1] - (1 if _bank_line(ctx, Rect2i(comp[1] - 1, comp[2], 1, h)) else 0)
		var right: int = comp[3] + (1 if _bank_line(ctx, Rect2i(comp[3], comp[2], 1, h)) else 0)
		# 横桥图两头的石墩各占图宽一成：桥太短（路宽、河窄的路口，如商店街）时两个石墩挤在一起，改铺整块木板桥面
		var k := clampf(h * T / (0.6 * across.get_height() / 4.0), 0.45, 1.3) if across != null else 1.0
		var caps: float = across.get_width() * 0.1 * 0.25 * k / T * 2.0 if across != null else 0.0
		if rect and not east_west and w <= 5 and bottom - top >= w:
			b.set_script(Bridge)
			b.texture = tex
			b.vertical = true
			b.length_px = ((bottom - top) * T + 8.0) * 4.0
			b.position = Vector2((comp[1] + comp[3]) / 2.0 * T - tex.get_width() / 8.0, top * T - 4.0)
		elif rect and east_west and h <= 5 and across != null and right - left >= caps + 1.5:
			# 横桥图里桥面约占高度的六成（上面是远处栏杆，下面是近处栏杆和桥沿），桥面对齐桥那几格。
			b.set_script(Bridge)
			b.texture = across
			b.vertical = false
			b.cap = int(across.get_width() * 0.1)
			b.scale = Vector2(k, k)
			b.length_px = ((right - left) * T + 8.0) * 4.0 / k
			b.position = Vector2(left * T - 4.0, (comp[2] + comp[4]) / 2.0 * T - across.get_height() / 8.0 * k)
		elif planks != null:
			b.set_script(Fill)
			b.texture = planks
			b.edge_dark = 0.45
			b.edge_px = 1.5
			b.lip = 3.0
			var cells := PackedVector2Array()
			for c in comp[0]: cells.append(Vector2(c))
			# 补成长方形的桥（缺角是岸上的地）木板也铺满长方形，不再带豁口
			if rect and box_extra != null:
				for c in box_extra: cells.append(Vector2(c))
			b.cells = cells
		else:
			b.free()
			continue
		b.name = "美术_桥_%d" % ctx.bridges.get_child_count()
		ctx.bridges.add_child(b)
		_counts["桥"] = int(_counts.get("桥", 0)) + 1
		for c in comp[0]: ctx.cover[c.y * int(ctx.W) + c.x] = 1


## 房子：按布局里的名字找图；底边对齐占地的底边、左右居中；人走到后面变淡；底下一道接触阴影（美术标准 §11 的简化）。
func _houses(ctx: Dictionary) -> void:
	var used := {}
	for comp in _comps(ctx, BUILDINGS):
		var labels := []
		for l in ctx.data.get("labels", []):
			if float(l[1]) >= comp[1] - 1 and float(l[1]) <= comp[3] + 1 and float(l[2]) >= comp[2] - 1 and float(l[2]) <= comp[4] + 2: labels.append(str(l[0]))
		for d in ctx.data.get("doors", []):
			if int(d.at[0]) >= comp[1] and int(d.at[0]) < comp[3] and int(d.at[1]) >= comp[2] and int(d.at[1]) < comp[4]: labels.append(str(d.text))
		var path := ""
		# 先找这张图专用的（house_<地图>_<名字>，如各图的空屋长得不一样），再找通用的。
		# 2026-11-08 建筑重新设计：新画的（assets/map_world/spring/house_*）优先，没有新图的才用村中心 C、旧农场定稿的。
		for l in labels:
			if ResourceLoader.exists(ART + "house_%s_%s.png" % [ctx.id, l]): path = ART + "house_%s_%s.png" % [ctx.id, l]
			elif ResourceLoader.exists(ART + "house_%s.png" % l): path = ART + "house_%s.png" % l
			elif HOUSES.has(l): path = HOUSES[l]
		if path == "" or _t(path) == null: continue
		# 同一张图里同名的第二栋（如风铃巷两栋空屋）有 _2 的图就用另一种样子。
		if used.has(path) and ResourceLoader.exists(path.get_basename() + "_2.png"): path = path.get_basename() + "_2.png"
		used[path] = true
		var tex := _t(path)
		var foot := Vector2((comp[1] + comp[3]) / 2.0 * T, comp[4] * T)
		var house := _add(ctx.objects, tex, foot, "房子", 0.0, Color.WHITE, false, true)
		ctx.tall.append({"kind": "house", "cells": comp[0], "top": comp[2], "bottom": comp[4]})
		for fx in HOUSE_FX.get(path.get_file().get_basename(), []):
			var n := Node2D.new()
			n.set_script(HouseFx)
			n.name = "动画_%s" % fx[0]
			n.set("kind", fx[0])
			n.set("spread", fx[3] * tex.get_width())
			n.position = Vector2((fx[1] - 0.5) * tex.get_width(), (fx[2] - 1.0) * tex.get_height())
			house.add_child(n)
		ctx.shadows.append([Vector4(foot.x, foot.y, tex.get_width() / 8.0 * 0.95, 9.0), 0.45])
		for c in comp[0]: ctx.cover[c.y * int(ctx.W) + c.x] = 1


## 惊蛰宫遗址（见 RUIN_FLOOR 的说明）：只画御岳还没有房子图的“空屋（预留）”。
func _ruins(ctx: Dictionary) -> void:
	if ctx.id != "misake" or _t(RUIN_FLOOR) == null: return
	var W: int = ctx.W
	for comp in _comps(ctx, ["空屋（预留）"]):
		if ctx.cover[comp[0][0].y * W + comp[0][0].x] == 1: continue
		var inside := {}
		for c in comp[0]: inside[c] = true
		var f := Node2D.new()
		f.set_script(Fill)
		f.texture = _t(RUIN_FLOOR)
		f.edge_dark = 0.4
		f.lip = 4.0
		var cells := PackedVector2Array()
		for c in comp[0]: cells.append(Vector2(c))
		f.cells = cells
		f.name = "美术_遗址_%d" % ctx.flat.get_child_count()
		ctx.flat.add_child(f)
		_counts["遗址"] = int(_counts.get("遗址", 0)) + 1
		# 四周一圈：隔三格一根断柱或空柱础（立在格子中间偏里一点）。
		var k := 0
		for c in comp[0]:
			var edge := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not inside.has(c + d): edge = true
			if not edge or posmod(c.x + c.y, 3) != 0: continue
			var key := "%s|柱|%d|%d" % [ctx.id, c.x, c.y]
			var tex := _t(RUIN_PILLARS[0 if _h(key) < 0.55 else 1])
			if tex == null: continue
			var foot := Vector2(c.x * T + 8.0, (c.y + 1) * T - 3.0)
			_add(ctx.objects, tex, foot, "断柱")
			ctx.shadows.append([Vector4(foot.x, foot.y - 1.0, tex.get_width() / 4.0 * 0.45, 3.0), 0.25])
			k += 1
		# 里面：约二十五格一堆碎瓦；六十格以上的横一根倒梁。
		var inner := []
		for c in comp[0]:
			var all_in := true
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not inside.has(c + d): all_in = false
			if all_in: inner.append(c)
		if inner.is_empty(): continue
		var rubble := _t(RUIN_RUBBLE)
		for i in maxi(1, inner.size() / 25):
			var c: Vector2i = inner[int(_h("%s|瓦|%d|%d|%d" % [ctx.id, comp[1], comp[2], i]) * inner.size()) % inner.size()]
			if rubble != null: _add(ctx.objects, rubble, Vector2(c.x * T + 8.0, (c.y + 1) * T - 2.0), "碎瓦", 0.0, Color.WHITE, _h("%d|%d" % [c.x, c.y]) < 0.5)
		var beam := _t(RUIN_BEAM)
		if beam != null and comp[0].size() >= 60:
			var c: Vector2i = inner[int(_h("%s|梁|%d|%d" % [ctx.id, comp[1], comp[2]]) * inner.size()) % inner.size()]
			_add(ctx.objects, beam, Vector2(c.x * T + 8.0, (c.y + 1) * T - 2.0), "倒梁", 0.0, Color.WHITE, _h("梁%d" % comp[1]) < 0.5)
		for c in comp[0]: ctx.cover[c.y * W + c.x] = 1


## 围栏（村中心 C 的拼法）：标签写着放牧、栅栏、篱笆的设施格是一圈围栏——横的一段按 fence_wood 一节节等分接，
## 竖的一段按 fence_v（一节约 3 格高）上下首尾相接；脚底在格子底边，按底边和人前后排。
## 围起来的“别人家的菜园”格是草场：地面数据仍是菜地（不能放东西），画面上铺一层草地纹理（和地面草同一张、同一比例）。
func _fences(ctx: Dictionary) -> void:
	var piece := _t(VC + "fence_wood_h116.png")
	var post := _t(VC + "fence_v_h192.png")
	if ctx.art != null and ctx.art.tex("fence_picket_h") != null:
		piece = ctx.art.tex("fence_picket_h")
		post = ctx.art.tex("fence_picket_v")
	var W: int = ctx.W
	var kind := "设施、装饰（告示板、水井、长椅……）"
	for comp in _comps(ctx, [kind]):
		var fenced := false
		for l in ctx.data.get("labels", []):
			if float(l[1]) >= comp[1] - 2 and float(l[1]) <= comp[3] + 2 and float(l[2]) >= comp[2] - 2 and float(l[2]) <= comp[4] + 2:
				for k in ["放牧", "栅栏", "篱笆", "围栏"]:
					if String(l[0]).contains(k): fenced = true
		if not fenced: continue
		var inside := {}
		for c in comp[0]: inside[c] = true
		var pw := piece.get_width() / 4.0
		var ph := post.get_height() / 4.0
		for y in range(comp[2], comp[4]):
			var x: int = comp[1]
			while x < comp[3]:
				if not inside.has(Vector2i(x, y)) or not inside.has(Vector2i(x + 1, y)):
					x += 1
					continue
				var x0 := x
				while inside.has(Vector2i(x, y)): x += 1
				var left := x0 * T
				var right := x * T
				var n := maxi(1, ceili((right - left) / (pw - 1.0)))
				# 有专用摆图的图（2026-11-22 返工：篱笆一节节叠着、立柱成双）：按整段长度均分，每节横向缩放正好接上，不叠
				if ctx.art != null: n = maxi(1, roundi((right - left) / pw))
				for i in n:
					var o := _add(ctx.objects, piece, Vector2(left + (right - left) * (i + 0.5) / n, (y + 1) * T - 1.0), "围栏")
					if ctx.art != null: o.scale.x = 0.25 * ((right - left) / n) / pw
		for x in range(comp[1], comp[3]):
			var y: int = comp[2]
			while y < comp[4]:
				if not inside.has(Vector2i(x, y)) or not inside.has(Vector2i(x, y + 1)):
					y += 1
					continue
				var y0 := y
				while inside.has(Vector2i(x, y)): y += 1
				var top := y0 * T + T * 0.5
				var bottom := y * T - 1.0
				var foot := top + ph
				if ctx.art != null:   # 竖段：按长度均分成几节，每节竖向缩放正好首尾相接（2026-11-22 返工）
					var m := maxi(1, roundi((bottom - top) / ph))
					for k in m:
						var o := _add(ctx.objects, post, Vector2(x * T + 8.0, top + (bottom - top) * (k + 1) / m), "围栏")
						o.scale.y = 0.25 * ((bottom - top) / m) / ph
					continue
				while true:
					_add(ctx.objects, post, Vector2(x * T + 8.0, minf(foot, bottom)), "围栏")
					if foot >= bottom: break
					foot += ph - 2.0
		for c in comp[0]: ctx.cover[c.y * W + c.x] = 1
		var lawn: Array = comp[0].duplicate()
		for y in range(comp[2], comp[4]):
			for x in range(comp[1], comp[3]):
				if not inside.has(Vector2i(x, y)) and _name(ctx, Vector2i(x, y)) == "别人家的菜园、花圃、稻田": lawn.append(Vector2i(x, y))
		_paint(ctx, lawn, _t(VC + "ground_lawn.png"), ["草地"], "草场")


## 补地面：摆设、草场这类格子的地面数据和四周不一样（如沙滩上的晾网架底下是草地），在“贴地”层按格铺一层和四周
## 一样的纹理（同一张图、同一世界比例，和地面接得上）；连外面一圈 ring_kinds 的格一起铺，盖住地面过渡漏出来的边。
func _paint(ctx: Dictionary, cells: Array, tex: Texture2D, ring_kinds: Array, name: String) -> void:
	if tex == null or cells.is_empty(): return
	var all := {}
	for c in cells: all[c] = true
	for c in cells:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var n: Vector2i = c + Vector2i(dx, dy)
				if not all.has(n) and _name(ctx, n) in ring_kinds: all[n] = true
	var arr := PackedVector2Array()
	for c in all: arr.append(Vector2(c))
	var f := Node2D.new()
	f.set_script(Fill)
	f.texture = tex
	f.edge_dark = 0.0
	f.cells = arr
	f.name = "美术_补地_%s_%d" % [name, ctx.flat.get_child_count()]
	ctx.flat.add_child(f)
	_counts[name + "格"] = int(_counts.get(name + "格", 0)) + arr.size()


## 沙滩图上，四周大半是沙滩、土路的一块摆设格，底下补成沙地。
func _sand_under(ctx: Dictionary, comp: Array) -> void:
	if not ctx.id in ["shionone_beach", "shiomi_harbor"]: return
	var sand := 0
	var all := 0
	for c in comp[0]:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := _name(ctx, c + d)
			if n == "" or comp[0].has(c + d): continue
			all += 1
			if n in ["沙滩", "土路"]: sand += 1
	if all > 0 and sand * 2 >= all: _paint(ctx, comp[0], _t(DIRT_AS[ctx.id]), ["沙滩", "土路"], "沙地")


## 设施：标签里有告示板、水井、长椅……就摆对应的摆设（宽的地方按间隔摆几件），别的先留色块。
func _props(ctx: Dictionary) -> void:
	for comp in _comps(ctx, ["设施、装饰（告示板、水井、长椅……）"]):
		var labels := []
		for l in ctx.data.get("labels", []):
			if float(l[1]) >= comp[1] - 2 and float(l[1]) <= comp[3] + 2 and float(l[2]) >= comp[2] - 2 and float(l[2]) <= comp[4] + 2: labels.append(str(l[0]))
		if ctx.cover[comp[0][0].y * int(ctx.W) + comp[0][0].x] == 1: continue
		# 几件设施挨得近时，附近会有好几个标签：取离这块最近、又认得出是什么的那个（2026-11-11，原来按 PROPS 的先后取，花坛会被认成路灯）
		var hit := []
		var best := INF
		var mid := Vector2((comp[1] + comp[3]) / 2.0, (comp[2] + comp[4]) / 2.0)
		for l in ctx.data.get("labels", []):
			if not str(l[0]) in labels: continue
			for p in PROPS:
				if String(l[0]).contains(p[0]):
					var d := mid.distance_to(Vector2(float(l[1]), float(l[2])))
					if d < best:
						best = d
						hit = p
					break
		var size := Vector2i(comp[3] - comp[1], comp[4] - comp[2])
		if hit.is_empty() and labels.is_empty() and UNLABELED.get(ctx.id, {}).has(size): hit = ["", UNLABELED[ctx.id][size], 0]
		if hit.is_empty() or _t(hit[1]) == null: continue
		var tex := _t(hit[1])
		if ctx.art != null and ctx.art.PROPS.has(hit[0]) and ctx.art.tex(ctx.art.PROPS[hit[0]]) != null: tex = ctx.art.tex(ctx.art.PROPS[hit[0]])
		var w: int = comp[3] - comp[1]
		var step: int = int(hit[2])
		var n := 1 if step == 0 else maxi(1, w / step)
		for k in n:
			var x: float = (float(comp[1]) + (w * (k + 0.5) / n)) * T
			var o := _add(ctx.objects, tex, Vector2(x, comp[4] * T - 1.0), "设施")
			if hit[0] == "路灯":
				# 路灯夜里亮（同灯塔夜灯 house_fx.gd 的 lamp，按贴图像素算，光晕约两格半）：灯头在图最上面一成处
				var glow := Node2D.new()
				glow.set_script(HouseFx)
				glow.name = "动画_lamp"
				glow.set("kind", "lamp")
				glow.position = Vector2(0.0, (0.1 - 1.0) * tex.get_height())
				o.add_child(glow)
		for c in comp[0]: ctx.cover[c.y * int(ctx.W) + c.x] = 1
		_sand_under(ctx, comp)


## 坎、石垣、山崖（美术标准 §10 的简化）：每一行里朝南的一段边（这格是坎、下面一格不是）沿底边接一段石垣横条（art_strip.gd），
## 相邻段从图上不同位置接起，看不出重复；一格厚的坎整段盖住；粗的崖（峡谷壁、台地）顶面铺山岩纹理（art_fill.gd），
## 没有山岩图时仍是色块。
func _cliffs(ctx: Dictionary) -> void:
	var wall := _t(ART + "wall_stone.png")
	var rock := _t(ART + "rock_top.png")
	# 地下水脉：岩体用洞穴岩体纹理、岩壁用洞穴岩壁横条；还没画的时候先把地上的那套压暗。
	var cave: bool = ctx.id == "underground_stream"
	var dim := Color.WHITE
	if cave:
		dim = Color(0.5, 0.5, 0.55)
		if _t(ART + "cave_wall.png") != null: wall = _t(ART + "cave_wall.png")
		if _t(ART + "cave_rock.png") != null:
			rock = _t(ART + "cave_rock.png")
			dim = Color.WHITE
	if ctx.art != null and ctx.art.tex("ledge_straight") != null:
		wall = ctx.art.tex("ledge_straight")
		if ctx.art.tex("ledge_straight_loop") != null: wall = ctx.art.tex("ledge_straight_loop")   # 无缝循环版（两头不带圆角收口）
		ctx.art.ledge_extras(ctx, self)
	if wall == null: return
	var W: int = ctx.W
	var H: int = ctx.H
	var kind := "坎、石垣、山崖"
	var fill := []
	for y in H:
		var x := 0
		while x < W:
			if ctx.names[y * W + x] == kind and _name(ctx, Vector2i(x, y + 1)) != kind:
				var x0 := x
				while x < W and ctx.names[y * W + x] == kind and _name(ctx, Vector2i(x, y + 1)) != kind:
					ctx.cover[y * W + x] = 1
					x += 1
				var s := Node2D.new()
				s.set_script(Strip)
				s.texture = wall
				s.length_px = (x - x0) * 64.0 + 16.0
				s.start_px = x0 * 64.0 + y * 37.0
				s.position = Vector2(x0 * T - 2.0, (y + 1) * T)
				if cave and _t(ART + "cave_wall.png") == null: s.tint = Color(0.5, 0.5, 0.55)
				s.name = "美术_石垣_%d_%d" % [x0, y]
				ctx.objects.add_child(s)
				_counts["石垣段"] = int(_counts.get("石垣段", 0)) + 1
			else:
				if ctx.names[y * W + x] == kind: fill.append(Vector2i(x, y))
				x += 1
	if rock != null and not fill.is_empty():
		var f := Node2D.new()
		f.set_script(Fill)
		f.texture = rock
		f.tint = dim
		f.edge_dark = 0.35
		var cells := PackedVector2Array()
		for c in fill:
			cells.append(Vector2(c))
			ctx.cover[c.y * W + c.x] = 1
		f.cells = cells
		f.name = "美术_山岩"
		ctx.flat.add_child(f)
		_counts["山岩格"] = fill.size()


## 礁石、岩石：挨着海、沙滩的摆礁石，别处摆大石；连成一片的隔一格一块（美术标准 §12.1：装饰石头不画成能翻的小石块）。
func _rocks(ctx: Dictionary) -> void:
	var reefs := [_t(ART + "reef_big.png"), _t(ART + "reef_small.png")]
	var land := [_t(ART + "rock_round.png"), _t(ART + "rock_flat.png"), _t(ART + "rock_grass.png")]
	if reefs[0] == null or land[0] == null: return
	for comp in _comps(ctx, ["礁石、岩石"]):
		var sea := false
		for c in comp[0]:
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(0, 2)]:
				if _name(ctx, c + d) in ["海", "沙滩"]: sea = true
		var pool: Array = reefs if sea else land
		var W: int = ctx.W
		# 挡路只留石头底边（2026-11-17 用户：石头边上一圈透明空气墙）：礁石格的灰盒挡路先去掉，石头图按底边一行另外挡（THIN）。
		# 海边的单块礁石（≤ ROCK_ONE 格）只摆一块、摆在这块格子的底边正中；靠水那边的格改成海（海面一直画到石头脚下），靠岸的格放开。
		var one: bool = sea and comp[0].size() <= ROCK_ONE
		var land_cells := []
		for c in comp[0]:
			var wet := 0
			var dry := 0
			var like := Vector2i(-1, -1)
			var like_dry := Vector2i(-1, -1)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n := _name(ctx, c + d)
				if n == "" or comp[0].has(c + d): continue
				if n in ["海", "浅水"]:
					wet += 1
					like = c + d
				else:
					dry += 1
					if like_dry.x < 0 or n == "沙滩": like_dry = c + d
			if one:
				# 地面改成旁边的海或沙（数据层），海面层和地面按真的海、沙画，不另贴沙图
				var to := like if wet > dry else like_dry
				if to.x >= 0:
					var gd: TileMapLayer = ctx.m.get_node("地面/地面数据")
					gd.set_cell(c, 0, gd.get_cell_atlas_coords(to))
					ctx.names[c.y * W + c.x] = _name(ctx, to)
				if wet > dry: continue
				ctx.m.get_node("属性/改写·走路").erase_cell(c)
			land_cells.append(c)
		if not one: _sand_under(ctx, [land_cells])
		if one:
			var x0 := 9999
			var x1 := -1
			var yb := -1
			for c in comp[0]:
				ctx.cover[c.y * W + c.x] = 1
				yb = maxi(yb, c.y)
			for c in comp[0]:
				if c.y >= yb - 1:
					x0 = mini(x0, c.x)
					x1 = maxi(x1, c.x)
			var key1 := "%s|岩|%d|%d" % [ctx.id, x0, yb]
			var tex1: Texture2D = reefs[0] if x1 - x0 >= 2 else reefs[1]
			var foot1 := Vector2((x0 + x1 + 1) * T / 2.0, (yb + 1) * T - 1.0)
			var o1 := _add(ctx.objects, tex1, foot1, "礁石", 0.0, Color.WHITE, _h(key1 + "f") < 0.5)
			ctx.shadows.append([Vector4(foot1.x, foot1.y - 1.0, tex1.get_width() / 4.0 * 0.4, 3.0), 0.2])
			ctx.reefs.append(o1)
			continue
		for c in comp[0]:
			ctx.cover[c.y * W + c.x] = 1
			if comp[0].size() > 1 and posmod(c.x + c.y, 2) == 1: continue
			var key := "%s|岩|%d|%d" % [ctx.id, c.x, c.y]
			var tex: Texture2D = pool[int(_h(key) * pool.size()) % pool.size()]
			var foot := Vector2(c.x * T + 8.0, (c.y + 1) * T - 1.0)
			var o := _add(ctx.objects, tex, foot, "礁石" if sea else "大石", 0.0, Color.WHITE, _h(key + "f") < 0.5)
			if sea: ctx.reefs.append(o)
			ctx.shadows.append([Vector4(foot.x, foot.y - 1.0, tex.get_width() / 4.0 * 0.4, 3.0), 0.2])


## 碰撞（2026-11-09，用户：地图上很多东西没有碰撞，能走到岩石、灌木丛后面去；照四分之三俯视的规矩补）：
## - 高的东西只挡底下一截：装饰树只留树干那几格（TRUNKS），树冠底下的格放开；房子最上面两成的行（屋顶，ROOF_OPEN）放开；
##   鸟居只挡两根柱子。放开就是去掉灰盒在这些格上的“挡路”改写（地面本来是草，能走；能不能放东西不变）。
## - 矮的东西（LOW）整个底面挡路：图宽中间 76%、图高下面 80% 盖住的格心都挡（THIN 只挡脚下一行），挂在这件东西的 block 上。
##   底面会压到路、门口、出口、桥、广场、隐藏小路或点位、触发点所在的格时，依次试着把图缩到 0.88、0.76、0.64 倍、左右挪 3、6 单位，
##   找到不压的就这样摆；都不行就只挡不压路的那部分（路不堵）。桥的“可走”改写本来就盖过东西的挡路。
## - 林子里树冠伸到能走的格上的树补上遮挡变淡（原来只有林子最前面一排有）。
## - 最后从点位、门和出口往外走一遍（关卡格当能走），走不到的能走格封上（被浅水、灌木围住的零碎格）。
## 只改挡路，不改能耕、能放置，图块地图指纹（runtime/tile_maps.gd）不变；农场能耕的格被挡住后不能再耕。
func _collide(ctx: Dictionary, m: Node2D) -> void:
	var W: int = ctx.W
	var H: int = ctx.H
	var walk: TileMapLayer = m.get_node("属性/改写·走路")
	for wy in H:
		for wx in W:
			var wc := Vector2i(wx, wy)
			if ctx.names[wy * W + wx] == "能砍的树" and m.tile_id(walk, wc) == "block":
				walk.erase_cell(wc)
	var n := {"放开": 0, "挡": 0, "让路": 0, "只挡一部分": 0, "变淡": 0, "封零碎": 0}
	# 1) 高的东西：只留树干、墙脚挡路
	for t in ctx.tall:
		var keep := {}
		if t.kind == "tree":
			var o: Sprite2D = t.node
			var tr: Array = TRUNKS.get(o.texture.resource_path.get_file().get_basename(), [6.0, 6.0, 1])
			var left: float = tr[1] if o.flip_h else tr[0]
			var right: float = tr[0] if o.flip_h else tr[1]
			var foot: Vector2i = o.foot_cell()
			for c in t.cells:
				if c.y > foot.y or c.y <= foot.y - int(tr[2]): continue
				if minf((c.x + 1) * T, o.position.x + right) - maxf(c.x * T, o.position.x - left) >= 6.0: keep[c] = true
			# 脚底那一格总挡；脚底正好在两格交界上（占地偶数宽）时左边那格也挡，树干不会只挡半边。
			var at := [foot]
			if is_zero_approx(fposmod(o.position.x, T)): at.append(foot + Vector2i(-1, 0))
			for c in at:
				if c in t.cells: keep[c] = true
			# 占地不规整、脚底不在占地里时，挡最下一行离脚底最近的那格（总要有一截树干挡路）。
			if keep.is_empty():
				var best: Vector2i = t.cells[0]
				for c in t.cells:
					if c.y > best.y or (c.y == best.y and absf(c.x * T + T / 2.0 - o.position.x) < absf(best.x * T + T / 2.0 - o.position.x)): best = c
				keep[best] = true
		else:
			var open := floori((int(t.bottom) - int(t.top)) * ROOF_OPEN)
			for c in t.cells:
				if c.y >= int(t.top) + open: keep[c] = true
		for c in t.cells:
			if not keep.has(c) and walk.get_cell_source_id(c) >= 0:
				walk.erase_cell(c)
				n["放开"] += 1
	# 2) 矮的东西：整个底面挡路
	# 算底图时关掉背景规则表的默认挡路（2026-11-15）：这些矮东西还没涂 block，开着会把它们没缩没挪的底面先算成“本来就挡”，
	# 让路、只挡一部分都失效（灌木把蝉时雨森林北出口挤窄一格）。都涂好 block 以后再打开，后面按游戏里的挡路算。
	var rules_on: bool = m.decor_rules
	m.decor_rules = false
	var base: PackedByteArray = m.blocked_grid()
	var protect := _protected(ctx, m)
	for o in ctx.objects.get_children():
		if not o is Sprite2D or not String(o.name).begins_with("美术_"): continue
		if not String(o.name).get_slice("_", 1) in LOW: continue
		var file: String = o.texture.resource_path.get_file().get_basename()
		if file in NO_BLOCK: continue
		if file == TORII or file == GATE_SIGN:
			var foot: Vector2i = o.foot_cell()
			for p in (TORII_PILLARS if file == TORII else GATE_PILLARS):
				for x in range(floori((o.position.x + p[0]) / T), floori((o.position.x + p[1]) / T) + 1):
					var c := Vector2i(x, foot.y)
					if minf((x + 1) * T, o.position.x + p[1]) - maxf(x * T, o.position.x + p[0]) < 6.0 or not _in(ctx, c) or base[c.y * W + c.x] == 1: continue
					walk.set_cell(c, 0, Defs.override_coords("block"))
					n["挡"] += 1
					print("  鸟居柱子 %s：%s" % [c, ctx.names[c.y * W + c.x]])
			continue
		var thin := false
		for p in THIN:
			if file.begins_with(p): thin = true
		var pick := {}
		for k in [1.0]:   # 2026-11-22 比例尺：只挪不缩（原来会缩成 0.88/0.76/0.64 倍，同一种东西摆出来一大一小）
			for dx in [0.0, -3.0, 3.0, -6.0, 6.0, -9.0, 9.0, -12.0, 12.0]:
				var cand := _foot_rect(o, thin, k, dx)
				if _conflicts(ctx, cand, protect, base) == 0:
					pick = {"k": k, "dx": dx, "r": cand}
					break
			if not pick.is_empty(): break
		if pick.is_empty():
			pick = {"k": 1.0, "dx": 0.0, "r": _trim(ctx, _foot_rect(o, thin, 1.0, 0.0), protect, base)}
			n["只挡一部分"] += 1
		elif pick.k != 1.0 or pick.dx != 0.0:
			_refit(ctx, o, pick.k * (absf(o.scale.x) / 0.25 if o.has_meta("model_fit") else 1.0), pick.dx, o.has_meta("model_fit"))
			n["让路"] += 1
		var r: Rect2i = pick.r
		if r.size.x <= 0 or r.size.y <= 0: continue
		o.block = Rect2i(r.position - o.foot_cell(), r.size)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if _in(ctx, Vector2i(x, y)) and base[y * W + x] == 0: n["挡"] += 1
	# 3) 林子里树冠伸到能走的格上的树补上遮挡变淡
	m.decor_rules = rules_on
	var grid: PackedByteArray = m.blocked_grid()
	for o in ctx.objects.get_children():
		if not o is Sprite2D or not String(o.name).begins_with("美术_林子") or o.fade_rect.size != Vector2.ZERO: continue
		var tw: float = o.texture.get_width() * o.scale.x
		var th: float = o.texture.get_height() * o.scale.y
		var crown := Rect2(o.position.x - tw * 0.4, o.position.y - th, tw * 0.8, th - T)
		var over := false
		for y in range(floori(crown.position.y / T), floori(crown.end.y / T) + 1):
			for x in range(floori(crown.position.x / T), floori(crown.end.x / T) + 1):
				if _in(ctx, Vector2i(x, y)) and grid[y * W + x] == 0 and crown.has_point(Vector2(x + 0.5, y + 0.5) * T): over = true
		if over:
			o.fade_rect = Rect2(-tw * 0.45, -th, tw * 0.9, th - 6.0)
			n["变淡"] += 1
	# 3.5) 画面上空着的装饰格放开（2026-11-15，用户：明明什么都没有却走不过去）：布局按格整块挡的林子、灌木石头、设施、礁石格，
	# 东西缩小挪开让路以后、或者一片林子最边上没有树的格，画面上是空地。人碰得到（上下左右有能走的格）、按空气墙检查
	# （tools/qa/air_walls.gd）同一套遮盖算法不透明像素不到一成的，去掉这格的“挡路”改写；放开后旁边的格也碰得到了，再看一遍。
	n["空着放开"] = 0
	n["林子补灌木"] = 0
	var forest_fill := {}
	var zone_cells := {}   # 补杂物区的格（区里每格都要能走，灌木不能压进去）
	for z in ctx.data.get("debris_zones", []):
		for zy in range(int(z.rect[1]), int(z.rect[1]) + int(z.rect[3])):
			for zx in range(int(z.rect[0]), int(z.rect[0]) + int(z.rect[2])): zone_cells[Vector2i(zx, zy)] = true
	var buckets := AirWalls.sprite_buckets(m, ["摆设", "最前"])
	var changed := true
	while changed:
		changed = false
		for y in H:
			for x in W:
				var c := Vector2i(x, y)
				if grid[y * W + x] == 0 or walk.get_cell_source_id(c) < 0 or not ctx.names[y * W + x] in OPEN_IF_BARE: continue
				if Defs.override_def(m.tile_id(walk, c)).get("set", {}).get("walk", true): continue
				var reach := false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = c + d
					if _in(ctx, q) and grid[q.y * W + q.x] == 0: reach = true
				if not reach or AirWalls.cover_of(c, buckets) >= AirWalls.EMPTY_BELOW: continue
				# 林子格空着不放开，补一丛林缘灌木盖住（2026-11-16 地图检查 地图-20、21：原来放开后林缘最外一排、图边的林子格
				# 能钻进去、走到地图最边上）。灌木脚底落在这一格里，挡路按背景规则表（脚底这一行），这一格本来就挡着。
				# 灌木按表挡它的底面（约三格宽、两格高）：底面压到能走的路、出口前、点位、补杂物区的不补，照旧放开；
				# 压到的是普通草地、沙地的可以，灌木顺带盖住那几格
				if ctx.names[y * W + x] == "林子（装饰，砍不动）" and protect[y * W + x] == 0:
					if forest_fill.has(c): continue
					var fb := _add(ctx.objects, _t(VC + "bush_dense_h116.png"), Vector2(c.x * T + 8.0, (c.y + 1) * T - 1.0), "林缘灌木")
					var fill_ok := true
					var fr := _foot_rect(fb, false, 1.0, 0.0)
					for qy in range(fr.position.y, fr.end.y):
						for qx in range(fr.position.x, fr.end.x):
							var q := Vector2i(qx, qy)
							if q == c or not _in(ctx, q) or grid[q.y * W + q.x] != 0 or ctx.names[q.y * W + q.x] == "林子（装饰，砍不动）": continue
							if not ctx.names[q.y * W + q.x] in ["草地", "捕虫草地（高草）", "沙滩"] or protect[q.y * W + q.x] == 1 or zone_cells.has(q): fill_ok = false
					# 有专用摆图的图（2026-11-22 返工：补的灌木压到装饰树、篱笆、石垣）：会压到别的东西就不补，这格放开
					if fill_ok and ctx.art != null and ctx.art.clashes(ctx, fb): fill_ok = false
					if fill_ok:
						forest_fill[c] = true
						AirWalls.add_sprite(buckets, fb, m)
						n["林子补灌木"] += 1
						continue
					fb.free()
					# 灌木放不下（底面会压到路、补杂物区……）就补一棵同片林子的树：林子树只挡脚下这一格，树冠盖在上面不挡路
					var near: Sprite2D = null
					for o in ctx.objects.get_children():
						if o is Sprite2D and String(o.name).begins_with("美术_林子") and o.position.distance_to(Vector2(c) * T) < 8.0 * T:
							if near == null or o.position.distance_to(Vector2(c) * T) < near.position.distance_to(Vector2(c) * T): near = o
					if near != null:
						var ft := _add(ctx.objects, near.texture, Vector2(c.x * T + 8.0, (c.y + 1) * T - 4.0), "林子", 3.0, near.modulate, near.flip_h, true)
						if ctx.art != null and ctx.art.clashes(ctx, ft):
							ft.free()
						else:
							forest_fill[c] = true
							AirWalls.add_sprite(buckets, ft, m)
							n["林子补树"] = int(n.get("林子补树", 0)) + 1
							continue
				walk.erase_cell(c)
				grid = m.blocked_grid()
				if grid[y * W + x] == 0:
					n["空着放开"] += 1
					changed = true
	# 3.6) 林子边一格宽的缝（2026-11-16 地图检查 地图-21）：左右（或上下）都挡、一侧是林子，两头能走的一格草地，
	# 画面上被树冠、灌木盖着（不透明到一成以上）的封上；点位、出口前、补杂物区不封。能砍的树丛之间的走道两边都不是林子，不动。
	n["封林边缝"] = 0
	grid = m.blocked_grid()
	var blk := func(q: Vector2i) -> bool: return not _in(ctx, q) or grid[q.y * W + q.x] != 0
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var c := Vector2i(x, y)
			if grid[y * W + x] != 0 or protect[y * W + x] == 1 or zone_cells.has(c) or ctx.names[y * W + x] == "能砍的树": continue
			var lr: bool = blk.call(c + Vector2i(-1, 0)) and blk.call(c + Vector2i(1, 0))
			var ud: bool = blk.call(c + Vector2i(0, -1)) and blk.call(c + Vector2i(0, 1))
			if lr == ud: continue
			var dd := Vector2i(0, 1) if lr else Vector2i(1, 0)
			if blk.call(c + dd) or blk.call(c - dd): continue
			var sides := [c + Vector2i(-1, 0), c + Vector2i(1, 0)] if lr else [c + Vector2i(0, -1), c + Vector2i(0, 1)]
			if not sides.any(func(q): return _in(ctx, q) and ctx.names[q.y * W + q.x] == "林子（装饰，砍不动）"): continue
			if AirWalls.cover_of(c, buckets) < AirWalls.EMPTY_BELOW: continue
			walk.set_cell(c, 0, Defs.override_coords("block"))
			n["封林边缝"] += 1
	grid = m.blocked_grid()
	# 4) 走不到的能走格封上（关卡格当能走：倒木、落石清开后那边照样走得到）
	var gates := {}
	for gid in World.GATES:
		if World.GATES[gid].area != ctx.id: continue
		for g in World.GATES[gid].cells:
			for y in range(int(g[1]), int(g[1]) + int(g[3])):
				for x in range(int(g[0]), int(g[0]) + int(g[2])): gates[Vector2i(x, y)] = true
	var seen := PackedByteArray()
	seen.resize(W * H)
	var todo: Array[Vector2i] = []
	for p in m.get_node("点位").get_children(): todo.append(Vector2i((p.position / T).floor()))
	for t in m.get_node("触发点").get_children():
		for c in t.cells():
			todo.append(c)
			todo.append(c + Vector2i(0, 1))   # 门在房子最下一排，人站在门下一格
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if not _in(ctx, c) or seen[c.y * W + c.x] == 1 or (grid[c.y * W + c.x] == 1 and not gates.has(c) and ctx.names[c.y * W + c.x] != "能砍的树"): continue
		seen[c.y * W + c.x] = 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: todo.append(c + d)
	for i in W * H:
		if grid[i] == 0 and seen[i] == 0:
			walk.set_cell(Vector2i(i % W, i / W), 0, Defs.override_coords("block"))
			n["封零碎"] += 1
	# 后续摆上的封闭竹篱内是别人家的菜畦；风铃巷南沿还有两格被林带隔离。
	var enclosed := {"sakurazaka":[Rect2i(8,34,4,3),Rect2i(15,34,4,3)], "furinkoji":[Rect2i(33,55,4,3),Rect2i(32,62,1,2)]}
	for rect: Rect2i in enclosed.get(ctx.id, []):
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				walk.set_cell(Vector2i(x,y), 0, Defs.override_coords("block"))
	_save_walk(ctx.id, m.blocked_grid(), W, H)
	print("COLLIDE %s：%s" % [ctx.id, JSON.stringify(n)])


func _in(ctx: Dictionary, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < int(ctx.W) and c.y < int(ctx.H)


## 矮东西摆成 k 倍、左右挪 dx 时底面盖住的格：格心落在图宽中间 76%、图高下面 80% 里的格（THIN 只算脚下一行），整格坐标的长方形。
func _foot_rect(o: Sprite2D, thin: bool, k: float, dx: float) -> Rect2i:
	var base := absf(o.scale.x) if o.has_meta("model_fit") else 0.25   # 按型号装框过的按实际大小
	var tw := o.texture.get_width() * base * k
	var th := o.texture.get_height() * base * k
	var foot := (o.position + Vector2(dx, 0.0)).round()
	var x0 := ceili((foot.x - tw * 0.38 - T / 2.0) / T)
	var x1 := floori((foot.x + tw * 0.38 - T / 2.0) / T)
	var y0 := ceili((foot.y - (T if thin else th * 0.8) - T / 2.0) / T)
	var y1 := floori((foot.y - T / 2.0) / T)
	if x1 < x0 or y1 < y0: return Rect2i()
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


## 长方形里压到几格要让开的格（还能走、属于 PROTECT 或点位、触发点所在的格）。
func _conflicts(ctx: Dictionary, r: Rect2i, protect: PackedByteArray, base: PackedByteArray) -> int:
	var W: int = ctx.W
	var hit := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if _in(ctx, Vector2i(x, y)) and base[y * W + x] == 0 and protect[y * W + x] == 1: hit += 1
	return hit


## 缩小、挪动都让不开时：从压得最多的那条边一行一列地削，直到不压（可能削没了）。
func _trim(ctx: Dictionary, r: Rect2i, protect: PackedByteArray, base: PackedByteArray) -> Rect2i:
	while r.size.x > 0 and r.size.y > 0 and _conflicts(ctx, r, protect, base) > 0:
		var best := Rect2i()
		var best_hit := 1000000
		for o in [Rect2i(r.position + Vector2i(1, 0), r.size - Vector2i(1, 0)), Rect2i(r.position, r.size - Vector2i(1, 0)),
				Rect2i(r.position + Vector2i(0, 1), r.size - Vector2i(0, 1)), Rect2i(r.position, r.size - Vector2i(0, 1))]:
			var hit := _conflicts(ctx, o, protect, base)
			if hit < best_hit or (hit == best_hit and o.get_area() > best.get_area()):
				best = o
				best_hit = hit
		r = best
	return r


## 矮东西改摆成 k 倍、左右挪 dx（地上的影子跟着改）。
func _refit(ctx: Dictionary, o: Sprite2D, k: float, dx: float, keep_shadow_size := false) -> void:
	var old := o.position
	o.position = (o.position + Vector2(dx, 0.0)).round()
	o.scale = Vector2(0.25, 0.25) * k
	for s in ctx.shadows:
		var v: Vector4 = s[0]
		if absf(v.x - old.x) < 1.0 and absf(v.y - old.y) < 2.5:
			s[0] = Vector4(o.position.x, v.y, v.z if keep_shadow_size else v.z * k, v.w)


## 要让开的格：PROTECT 那几种格子、农场的宠物窝位置、点位和触发点所在的格（门在房子最下一排，门下一格也算）。
func _protected(ctx: Dictionary, m: Node2D) -> PackedByteArray:
	var W: int = ctx.W
	var out := PackedByteArray()
	out.resize(W * int(ctx.H))
	for i in out.size():
		if ctx.names[i] in PROTECT: out[i] = 1
		elif ctx.id == "farm" and String(ctx.data.rows[i / W])[i % W] in FARM_PROTECT: out[i] = 1
	var cells: Array[Vector2i] = []
	for p in m.get_node("点位").get_children(): cells.append(Vector2i((p.position / T).floor()))
	for t in m.get_node("触发点").get_children():
		for c in t.cells():
			cells.append(c)
			cells.append(c + Vector2i(0, 1))
	for c in cells:
		if _in(ctx, c): out[c.y * W + c.x] = 1
	return out


## 整张挡路表写进 walk_grids.json（"#" 挡路、"." 能走），村民生成脚本按它挑能站的格。
func _save_walk(id: String, grid: PackedByteArray, W: int, H: int) -> void:
	var all := {}
	if FileAccess.file_exists(WALK_GRIDS):
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(WALK_GRIDS))
		if old is Dictionary: all = old
	if not all.get("maps") is Dictionary: all["maps"] = {}
	all["说明"] = "build_map_art.gd 生成：各张户外图和农场的挡路表，每行一串，“#”挡路、“.”能走（浅水、摆设底面、树干墙脚、封上的零碎格都算进去了）。tools/data/build_villagers.py 按它挑能站的格，别手改。"
	var rows := []
	for y in H:
		var row := ""
		for x in W: row += "#" if grid[y * W + x] == 1 else "."
		rows.append(row)
	all.maps[id] = rows
	var f := FileAccess.open(WALK_GRIDS, FileAccess.WRITE)
	f.store_string(JSON.stringify(all, " ") + "\n")
	f.close()
