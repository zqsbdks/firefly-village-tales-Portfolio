## 图块版地图格式的定义表（2026-11-05 用户决定：地图结构照像素版的做法——真图块分层——再补上每格属性、标记层、
## 能在编辑器里画、整张地图的属性、到达点和地点、地图补丁、四季换图、玩家改动单独存、装饰和可互动分开、地图指纹）。
## 编辑器里画的几层数据图块（地面数据、属性改写、区域、房间、标记）都按这里的顺序排：图块在图集里的位置 = (序号 % 8, 序号 / 8)，
## 属性改写按类各占一行。改了这里要重跑 build_format_tilesets.gd 重新生成图块表。数值、种类全是暂定。
## 说明文档：docs/history/illustrated_village_c_tilemap/地图格式.md

const TILE := 16.0  # 每格世界单位
const PX := 64  # 每格源像素
const PPU := 4.0
const COLS := 8  # 图块表每行几块
const TILESETS := "res://tools/art/map_format/tilesets/"

## 地面类型。draw：画在哪一层（base 草地底、lush 深草、dirt 泥路、stone 石板、water 水）。
## bank 水岸的样子（土岸、石岸，水面才有）、soft 软地面（草、深草、泥路、菜地：能铺路、能锄地；石板地和水面不能）、walk 能走、till 能耕、place 能放东西、
## build 能盖房、fish 能钓鱼、water 水域、step 脚步声。
const GROUND := [
	{"id": "grass", "name": "草", "glyph": "草", "color": Color("93c06c"), "draw": "base", "soft": true, "walk": true, "till": false, "place": true, "build": true, "fish": false, "water": "", "step": "草"},
	{"id": "lush", "name": "深草", "glyph": "深", "color": Color("4f8a3c"), "draw": "lush", "soft": true, "walk": true, "till": false, "place": true, "build": true, "fish": false, "water": "", "step": "草"},
	{"id": "dirt", "name": "泥路", "glyph": "泥", "color": Color("d8b070"), "draw": "dirt", "soft": true, "walk": true, "till": false, "place": true, "build": false, "fish": false, "water": "", "step": "土"},
	{"id": "soil", "name": "菜地", "glyph": "菜", "color": Color("9a6a3a"), "draw": "dirt", "soft": true, "walk": true, "till": true, "place": false, "build": false, "fish": false, "water": "", "step": "土"},
	{"id": "stone", "name": "石板", "glyph": "石", "color": Color("a8a49c"), "draw": "stone", "soft": false, "walk": true, "till": false, "place": true, "build": false, "fish": false, "water": "", "step": "石"},
	{"id": "river", "name": "河水", "glyph": "河", "color": Color("3f86c8"), "draw": "water", "soft": false, "walk": false, "till": false, "place": false, "build": false, "fish": true, "water": "河", "bank": "土", "step": "水"},
	{"id": "pond", "name": "池塘", "glyph": "塘", "color": Color("4fa0b8"), "draw": "water", "soft": false, "walk": false, "till": false, "place": false, "build": false, "fish": true, "water": "池塘", "bank": "石", "step": "水"},
	{"id": "sea", "name": "海水", "glyph": "海", "color": Color("2f6aa8"), "draw": "water", "soft": false, "walk": false, "till": false, "place": false, "build": false, "fish": true, "water": "海", "bank": "土", "step": "水"},
	# 温泉池（2026-11-15，云隐温泉的四种源泉池）：水域记温泉（钓温泉鱼），池子的样子由各图另画（云隐温泉 tools/art/onsen_v2/onsen_ground.gd），
	# 通用地面层只按泥路铺底，不画水面水岸（画了会从另画的池边露出来）。
	{"id": "hotspring", "name": "温泉", "glyph": "泉", "color": Color("a8dcd9"), "draw": "dirt", "soft": false, "walk": false, "till": false, "place": false, "build": false, "fish": true, "water": "温泉", "step": "水"},
]

## 玩家铺的地砖、耕的地：存在存档里，不写进地图文件（地图里只留空层）。
## 这两样按格子画成圆角方块（星露谷的小径、耕地都是一格一块），相邻的连成一片：形状和正式农场的耕地
## （ui/clear_farm/soil_hd.gdshader）同一套算法，见 map_ground.gd 的 patch_sd。木板路这类要整齐端头的以后补手画图块。
const FLOOR := [
	{"id": "floor_stone", "name": "石板地砖", "glyph": "砖", "color": Color("b8b0a0"), "draw": "stone", "step": "石", "item": "decor_path", "tex": "res://assets/items/tile/tile_11_1_texture.png"},
	{"id": "floor_gravel", "name": "碎石路", "glyph": "碎", "color": Color("c8a878"), "draw": "dirt", "step": "土", "item": "tile_11_2", "tex": "res://assets/items/tile/tile_11_2_texture.png"},
	{"id": "tile_11_3", "name": "木板路", "glyph": "木", "color": Color("b88048"), "draw": "stone", "step": "木", "item": "tile_11_3", "tex": "res://assets/items/tile/tile_11_3_texture.png"},
	{"id": "tile_11_4", "name": "踏脚石", "glyph": "踏", "color": Color("a6a298"), "draw": "stone", "step": "石", "item": "tile_11_4", "tex": "res://assets/items/tile/tile_11_4_texture.png"},
	{"id": "tile_12_1", "name": "红砖路", "glyph": "红", "color": Color("b85a48"), "draw": "stone", "step": "石", "item": "tile_12_1", "tex": "res://assets/items/tile/tile_12_1_texture.png"},
	{"id": "tile_12_2", "name": "鹅卵石路", "glyph": "卵", "color": Color("9a9690"), "draw": "stone", "step": "石", "item": "tile_12_2", "tex": "res://assets/items/tile/tile_12_2_texture.png"},
	{"id": "tile_12_3", "name": "枕木路", "glyph": "枕", "color": Color("8a5e38"), "draw": "stone", "step": "木", "item": "tile_12_3", "tex": "res://assets/items/tile/tile_12_3_texture.png"},
	{"id": "tile_12_4", "name": "白砂路", "glyph": "砂", "color": Color("ded8c8"), "draw": "dirt", "step": "土", "item": "tile_12_4", "tex": "res://assets/items/tile/tile_12_4_texture.png"},
	{"id": "tile_13_1", "name": "水泥路", "glyph": "泥", "color": Color("9c9e9c"), "draw": "stone", "step": "石", "item": "tile_13_1", "tex": "res://assets/items/tile/tile_13_1_texture.png"},
	{"id": "tile_13_2", "name": "青石板路", "glyph": "青", "color": Color("7e8a90"), "draw": "stone", "step": "石", "item": "tile_13_2", "tex": "res://assets/items/tile/tile_13_2_texture.png"},
	{"id": "tile_13_3", "name": "竹排路", "glyph": "竹", "color": Color("90a858"), "draw": "stone", "step": "木", "item": "tile_13_3", "tex": "res://assets/items/tile/tile_13_3_texture.png"},
	{"id": "tile_13_4", "name": "瓦片拼花路", "glyph": "瓦", "color": Color("767a84"), "draw": "stone", "step": "石", "item": "tile_13_4", "tex": "res://assets/items/tile/tile_13_4_texture.png"},
]
## 耕地：干、湿两种（浇过水的是湿的，第二天早上变回干的）。画法同正式农场：凸起的土埂，上沿亮边、下沿土壁、两侧暗边。
const TILLED := [
	{"id": "tilled", "name": "耕地", "glyph": "耕", "color": Color("8a5a32"), "draw": "till", "step": "土"},
	{"id": "tilled_wet", "name": "湿耕地", "glyph": "湿", "color": Color("4a2e1a"), "draw": "till", "step": "土"},
]

## 属性改写：按类各一层，一格每类只放一块；set 是改成什么（盖过地面类型的默认值和整张地图的开关）。
const OVERRIDE_LAYERS := ["改写·走路", "改写·用途", "改写·声音", "改写·刷新"]
const OVERRIDES := [
	[
		{"id": "block", "name": "挡路", "glyph": "挡", "color": Color("d04040"), "set": {"walk": false}},
		{"id": "pass", "name": "可走", "glyph": "走", "color": Color("40b060"), "set": {"walk": true}},
	],
	[
		{"id": "till", "name": "可耕", "glyph": "耕", "color": Color("8a5a2a"), "set": {"till": true}},
		{"id": "no_till", "name": "不可耕", "glyph": "禁耕", "color": Color("6a6a6a"), "set": {"till": false}},
		{"id": "place", "name": "可放置", "glyph": "放", "color": Color("4a8ad0"), "set": {"place": true}},
		{"id": "no_place", "name": "不可放置", "glyph": "禁放", "color": Color("7a5a8a"), "set": {"place": false, "build": false}},
		{"id": "build", "name": "可盖房", "glyph": "盖", "color": Color("c08a3a"), "set": {"build": true}},
		{"id": "no_build", "name": "不可盖房", "glyph": "禁盖", "color": Color("8a6a4a"), "set": {"build": false}},
		{"id": "none", "name": "都不行", "glyph": "禁", "color": Color("505050"), "set": {"till": false, "place": false, "build": false}},
	],
	[
		{"id": "step_grass", "name": "草声", "glyph": "沙", "color": Color("6aa04a"), "set": {"step": "草"}},
		{"id": "step_dirt", "name": "土声", "glyph": "土", "color": Color("b08a5a"), "set": {"step": "土"}},
		{"id": "step_stone", "name": "石声", "glyph": "嗒", "color": Color("9a9a9a"), "set": {"step": "石"}},
		{"id": "step_wood", "name": "木声", "glyph": "咚", "color": Color("a0703a"), "set": {"step": "木"}},
		{"id": "step_water", "name": "水声", "glyph": "哗", "color": Color("4a8ac8"), "set": {"step": "水"}},
	],
	[
		{"id": "no_spawn", "name": "不刷新", "glyph": "空", "color": Color("909090"), "set": {"spawn": false}},
	],
]

## 区域：刷虫、刷采集物、环境声按区域分。
const AREAS := [
	{"id": "meadow", "name": "草地", "glyph": "草地", "color": Color("8ac060")},
	{"id": "forest", "name": "林地", "glyph": "林", "color": Color("2f6a3a")},
	{"id": "waterside", "name": "水边", "glyph": "水边", "color": Color("4aa0d0")},
	{"id": "town", "name": "镇里", "glyph": "镇", "color": Color("c0a080")},
	{"id": "field", "name": "田地", "glyph": "田", "color": Color("a07040")},
	{"id": "coast", "name": "海边", "glyph": "海边", "color": Color("d0c080")},
]

## 房间：屋里的墙纸区、地板区编号（换墙纸地板按区换；室外地图不用）。
const ROOMS := [
	{"id": "wall_1", "name": "墙纸区 1", "glyph": "墙1", "color": Color("c07070")},
	{"id": "wall_2", "name": "墙纸区 2", "glyph": "墙2", "color": Color("c07070")},
	{"id": "wall_3", "name": "墙纸区 3", "glyph": "墙3", "color": Color("c07070")},
	{"id": "wall_4", "name": "墙纸区 4", "glyph": "墙4", "color": Color("c07070")},
	{"id": "floor_1", "name": "地板区 1", "glyph": "地1", "color": Color("7090c0")},
	{"id": "floor_2", "name": "地板区 2", "glyph": "地2", "color": Color("7090c0")},
	{"id": "floor_3", "name": "地板区 3", "glyph": "地3", "color": Color("7090c0")},
	{"id": "floor_4", "name": "地板区 4", "glyph": "地4", "color": Color("7090c0")},
	{"id": "wall_5", "name": "墙纸区 5", "glyph": "墙5", "color": Color("c07070")},
	{"id": "wall_6", "name": "墙纸区 6", "glyph": "墙6", "color": Color("c07070")},
	{"id": "wall_7", "name": "墙纸区 7", "glyph": "墙7", "color": Color("c07070")},
	{"id": "wall_8", "name": "墙纸区 8", "glyph": "墙8", "color": Color("c07070")},
	{"id": "floor_5", "name": "地板区 5", "glyph": "地5", "color": Color("7090c0")},
	{"id": "floor_6", "name": "地板区 6", "glyph": "地6", "color": Color("7090c0")},
	{"id": "floor_7", "name": "地板区 7", "glyph": "地7", "color": Color("7090c0")},
	{"id": "floor_8", "name": "地板区 8", "glyph": "地8", "color": Color("7090c0")},
]

## 室内的墙纸、地板（名字照游戏档案的家具墙纸：青竹墙纸、海蓝墙纸、蔷薇墙纸、深色木地板、石板地、竹席地）。
## 图在 assets/map_format/interior/<id>.png：墙纸是 64×192 的竖条（墙顶、墙面、带踢脚线的墙脚三块），地板是 512 的无缝方块。
const WALLPAPERS := [
	{"id": "wallpaper_bamboo", "name": "青竹墙纸"},
	{"id": "wallpaper_sea", "name": "海蓝墙纸"},
	{"id": "wallpaper_rose", "name": "蔷薇墙纸"},
	# 村民屋里的墙面（2026-11-09，docs/history/室内设计说明.md）；素白、樱花两种也给自己家用。
	{"id": "wall_earth", "name": "聚乐土墙"},
	{"id": "wall_plaster", "name": "白灰泥墙配木腰板"},
	{"id": "wall_boards", "name": "木板墙"},
	{"id": "wall_washi", "name": "和纸墙"},
	{"id": "wall_kitchen", "name": "厨房瓷砖墙"},
	{"id": "wall_white", "name": "素白墙"},
	{"id": "wall_sakura", "name": "樱花墙纸"},
	# 村民室内新格局（2026-11-09，art_work/npc_interiors_20261109/设计清单.md 第三节）；还没画，图是色块占位（prepare_room_art.gd placeholders）。
	{"id": "wall_brick", "name": "红砖墙"}, {"id": "wall_concrete", "name": "水泥灰墙"}, {"id": "wall_stripe", "name": "西洋竖条纹墙纸"},
	{"id": "wall_floral", "name": "小碎花墙纸"}, {"id": "wall_pine", "name": "浅松木板墙"}, {"id": "wall_log", "name": "圆木墙"},
	{"id": "wall_retro", "name": "复古几何墙纸"}, {"id": "wall_coastal", "name": "白蓝板条墙"}, {"id": "wall_shrine", "name": "朱柱白墙"},
	{"id": "wall_cafe", "name": "咖啡店奶白墙"}, {"id": "wall_grey", "name": "浅灰留白墙"}, {"id": "wall_kids", "name": "儿童动物墙纸"},
	{"id": "wall_timber", "name": "半木构奶白墙"},
	# 升级与修复建筑的室内（2026-11-10，art_work/upgrade_interiors_20261109/README.md 第七节）；图没到时是色块占位（slice_upgrade_art.gd placeholders）。
	{"id": "wall_greenhouse", "name": "温室玻璃墙"}, {"id": "wall_barn", "name": "牧棚木板墙"},
	{"id": "wall_jingzhe", "name": "惊蛰宫古木墙"}, {"id": "wall_azekura", "name": "宝物殿校仓墙"},
	{"id": "wall_tsuchi_light", "name": "浅土壁"},
	{"id": "wall_tsuchi_dark", "name": "深土壁"},
	{"id": "wall_bamboo_wainscot", "name": "竹编腰壁"},
	{"id": "wall_sugi_wainscot", "name": "杉板腰壁"},
	{"id": "wall_koshi_paper", "name": "格子和纸"},
	{"id": "wall_shoji_pattern", "name": "障子纹"},
	{"id": "wall_aizome", "name": "蓝染纹"},
	{"id": "wall_sakura_paper", "name": "樱花和纸"},
	{"id": "wall_stripe_green", "name": "绿竖条纹"},
	{"id": "wall_tiny_floral", "name": "细碎花"},
	{"id": "wall_gingham", "name": "小格纹"},
	{"id": "wall_redbrick", "name": "红砖"},
	{"id": "wall_plaster_wainscot", "name": "灰泥配木腰板"},
	{"id": "wall_wood_panel", "name": "木护墙板"},
	{"id": "wall_mosaic_tile", "name": "马赛克瓷砖"},
	{"id": "wall_shop_lattice", "name": "店铺格栅"},
]
const INDOOR_FLOORS := [
	{"id": "floor_darkwood", "name": "深色木地板"},
	{"id": "floor_slate", "name": "石板地"},
	{"id": "floor_tatami", "name": "竹席地"},
	# 村民屋里的地面（2026-11-09，物品批次画的地板做成 2 格一循环）。
	{"id": "floor_tatami_mat", "name": "榻榻米"},
	{"id": "floor_wood_light", "name": "浅色木地板"},
	{"id": "floor_wood_dark", "name": "胡桃木地板"},
	{"id": "floor_doma", "name": "土间"},
	{"id": "floor_tile_white", "name": "白瓷砖地"},
	# 新格局用到的（2026-11-09，色块占位，同上）
	{"id": "floor_concrete", "name": "水泥地"}, {"id": "floor_brick", "name": "红砖地"}, {"id": "floor_herringbone", "name": "人字拼木地板"},
	{"id": "floor_pine", "name": "浅松木地板"}, {"id": "floor_checker", "name": "黑白格地砖"}, {"id": "floor_lino", "name": "浅绿地胶"},
	{"id": "floor_oldplank", "name": "旧木板地"}, {"id": "floor_cork", "name": "软木地板"}, {"id": "floor_log", "name": "圆木地板"},
	{"id": "floor_carpet", "name": "满铺地毯"},
	{"id": "floor_straw", "name": "牧棚铺草泥地"},   # 升级与修复建筑的室内（2026-11-10，同上）
	{"id": "floor_wide_darkplank", "name": "宽深木板"},
	{"id": "floor_parquet", "name": "拼花木地"},
	{"id": "floor_bamboo", "name": "竹地板"},
	{"id": "floor_redbrick", "name": "红砖地"},
	{"id": "floor_flagstone", "name": "石板拼地"},
	{"id": "floor_tatami_new", "name": "新榻榻米"},
	{"id": "floor_tatami_old", "name": "旧榻榻米"},
	{"id": "floor_tile_grid", "name": "方格瓷砖"},
]

## 标记：游戏里看不见，标出每天刷东西的位置。
## 高台：涂在“高台/高台数据”层，哪些格是高出来的台子顶面（崖套件按四周自动摆，见 map_cliff.gd）。
const HIGHLAND := [
	{"id": "highland", "name": "高台", "glyph": "台", "color": Color("b08a50")},
]
const MARKERS := [
	{"id": "weeds", "name": "杂草", "glyph": "杂", "color": Color("6a9a3a")},
	{"id": "sapling", "name": "长树", "glyph": "树", "color": Color("3a7a3a")},
	{"id": "forage", "name": "采集物", "glyph": "采", "color": Color("c06090")},
	{"id": "rock", "name": "翻石块", "glyph": "石", "color": Color("8a8a8a")},
	{"id": "bush", "name": "草丛", "glyph": "丛", "color": Color("5a8a2a")},
	{"id": "puddle", "name": "积水", "glyph": "积", "color": Color("5a9ad0")},
	{"id": "bug_lamp", "name": "诱虫灯位", "glyph": "灯", "color": Color("e0c040")},
	{"id": "leaf_pile", "name": "落叶堆", "glyph": "叶", "color": Color("c08030")},
]

## 点位（节点，位置可以不在格子正中）和触发点（节点，占整格）。
const POINT_KINDS := ["到达点", "地点", "烟囱", "路灯光", "窗户光"]
const TRIGGER_KINDS := ["门", "出口", "查看", "踩上"]

## 季节（名字同正式素材登记表 config/art_variants.json）：春天的图放在 .../spring/，其他季节放在同级的 summer/、autumn/、winter/，
## 文件名、尺寸相同，缺的照用春天的。
const SEASONS := ["spring", "summer", "autumn", "winter"]


static func atlas_coords(i: int) -> Vector2i:
	return Vector2i(i % COLS, i / COLS)


static func index_of(coords: Vector2i) -> int:
	return coords.y * COLS + coords.x


static func find(table: Array, id: String) -> int:
	for i in table.size():
		if table[i].id == id:
			return i
	return -1


## 属性改写图块在图块表里的位置：第几类就是第几行。
static func override_coords(id: String) -> Vector2i:
	for r in OVERRIDES.size():
		for c in OVERRIDES[r].size():
			if OVERRIDES[r][c].id == id:
				return Vector2i(c, r)
	return Vector2i(-1, -1)


static func override_def(id: String) -> Dictionary:
	for row in OVERRIDES:
		for e in row:
			if e.id == id:
				return e
	return {}


static func floor_for_item(item_id: String) -> String:
	for e in FLOOR:
		if e.get("item", "") == item_id:
			return str(e.id)
	return ""


static func item_for_floor(floor_id: String) -> String:
	for e in FLOOR:
		if e.id == floor_id:
			return str(e.get("item", ""))
	return ""


static func is_path_item(item_id: String) -> bool:
	return floor_for_item(item_id) != ""
