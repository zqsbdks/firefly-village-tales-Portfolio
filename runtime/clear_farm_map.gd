extends RefCounted
## 农场的几何，会话和界面共用。2026-11-06 起农场是正式农场灰盒（tools/art/farm_formal/farm_formal_graybox.tscn，地图编号 farm，96×80，
## 生成脚本 build_farm_formal_graybox.gd；之前是测试农场 tools/art/farm_tilemap/）：哪里能走、能耕、是水都从地图读（runtime/tile_maps.gd）；这里只留按格子算的编号、
## 农场上各处的位置（和地图点位一致，测试核对）和各种表。旧农场的河、温泉、水塘、障碍物分布 2026-11-05 跟旧农场一起删了。
const TileMaps = preload("tile_maps.gd")
const DailySpots = preload("daily_spots.gd")
const MainStory = preload("main_story.gd")
const ID = "clear_farm"
## 图块版地图的编号（clear_world.gd 的区域编号也是它）。
const MAP = "farm"
const WORLD = Vector2(1536, 1280)
const TILE = 16
## 开场站在自己家门前（地图点位“开场·家门口”）；家门口（点位“家门口”）附近按互动键进屋，邮筒、宠物窝旁各自看信、照料宠物（2026-11-11）。
const SPAWN = Vector2(744, 282)
const HOME_DOOR = Vector2(744, 272)
const REACH = 45.0
const WIDTH = 96
const HEIGHT = 80
# Interaction sites by area (see clear_world.gd). 2026-11-06 正式农场上：出货箱在自己家门前右边（地图点位“出货箱”），
# 田所牧场在田所牧场那张图的牧场主屋门口，滨野渔具摊在汐见港的鱼具摊前（点位“鱼具摊”，界面画占位）。
# 2026-11-07 起五家店在各自屋里的柜台前（2026-11-09 室内重做格局后位置跟着新布局的“柜台前”）（室内点位“柜台前”，营业时间店主站在柜台后面，不在就买不了；位置和 config/villagers.json 的 shops 一致），
# 渔具摊在汐见港的摊前、周六早市在商店街广场南边的“早市”（都是室外，店主站在摊前）。
const SITES = {
	"shipping_bin": {"name": "出货箱", "area": "farm", "position": [816, 310], "reach": 40},
	"suhe_ranch": {"name": "田所牧场", "area": "room_ranch", "position": [56, 216], "reach": 40},
	"laozhou_fishing": {"name": "滨野渔具摊", "area": "shiomi_harbor", "position": [640, 592], "reach": 40},
	"mira_grocery": {"name": "松原杂货店", "area": "room_grocery", "position": [72, 216], "reach": 40},
	"laotie_blacksmith": {"name": "黑川铁匠铺", "area": "room_smithy", "position": [56, 216], "reach": 40},
	"ahu_insect_shop": {"name": "斗虫用品店", "area": "room_bug_shop", "position": [88, 200], "reach": 40},
	# 斗虫塔（用户 2026-11-13 确认：斗虫馆搬出用品店后屋，商店街单独一座十层的塔）：一楼大厅柜台和每层守关人。
	# 区域 bug_tower_1f～bug_tower_10f 由地图会话建室内图（2026-11-13 e9b56462e）；坐标运行时读地图点位（site_position），表里的是没有图时的占位。
	"tower_counter": {"name": "斗虫塔柜台", "area": "bug_tower_1f", "position": [96, 96], "reach": 48},
	"tower_keeper_1": {"name": "斗虫塔第 1 层守关人", "area": "bug_tower_1f", "position": [160, 96], "reach": 48},
	"tower_keeper_2": {"name": "斗虫塔第 2 层守关人", "area": "bug_tower_2f", "position": [160, 96], "reach": 48},
	"tower_keeper_3": {"name": "斗虫塔第 3 层守关人", "area": "bug_tower_3f", "position": [160, 96], "reach": 48},
	"tower_keeper_4": {"name": "斗虫塔第 4 层守关人", "area": "bug_tower_4f", "position": [160, 96], "reach": 48},
	"tower_keeper_5": {"name": "斗虫塔第 5 层守关人", "area": "bug_tower_5f", "position": [160, 96], "reach": 48},
	"tower_keeper_6": {"name": "斗虫塔第 6 层守关人", "area": "bug_tower_6f", "position": [160, 96], "reach": 48},
	"tower_keeper_7": {"name": "斗虫塔第 7 层守关人", "area": "bug_tower_7f", "position": [160, 96], "reach": 48},
	"tower_keeper_8": {"name": "斗虫塔第 8 层守关人", "area": "bug_tower_8f", "position": [160, 96], "reach": 48},
	"tower_keeper_9": {"name": "斗虫塔第 9 层守关人", "area": "bug_tower_9f", "position": [160, 96], "reach": 48},
	"tower_keeper_10": {"name": "斗虫塔第 10 层守关人", "area": "bug_tower_10f", "position": [160, 96], "reach": 48},
	"azhu_workshop": {"name": "森田木工坊", "area": "room_carpenter", "position": [56, 392], "reach": 40},
	# Opens on Saturdays once 风物志「天时篇」 is done (档案 §10); stall placement provisional.
	"saturday_market": {"name": "周六早市", "area": "shop_street", "position": [928, 753.6], "reach": 40},
	# 2026-11-11 主管定接进来（农牧检查报告第一节第 1 条）：花井餐馆、清源神社授与所的柜台前（同 config/villagers.json 的 shops）。
	"hanai_restaurant": {"name": "花井餐馆", "area": "room_restaurant", "position": [136, 184], "reach": 40},
	"shrine": {"name": "清源神社授与所", "area": "room_shrine_office", "position": [88, 200], "reach": 40},
	"boat_trader": {"name": "海风货船摊", "area": "shiomi_harbor", "position": [696, 800], "reach": 44},
}
# 六个果树位（暂定）在家西南边的空地上、畜栏在畜棚门前（同 build_farm_map.gd 的 ORCHARD、PEN）；果树位只是不让新开垦。
const ORCHARD_TILES = {
	"orchard_01": [26, 23], "orchard_02": [29, 23], "orchard_03": [32, 23],
	"orchard_04": [26, 26], "orchard_05": [29, 26], "orchard_06": [32, 26],
}
const PEN = Rect2i(68, 19, 6, 3)
## 开局农场不放牧棚（2026-12-01 用户：“农场不要畜棚”）；东北角草地开局可走可耕，在森田木工坊建起牧棚（barn_repair={"repaired_day":N}）后才占地、挡路。
const BARN_RECT := Rect2i(66, 11, 11, 7)
const BARN_WALL_RECT := Rect2i(66, 12, 11, 6)
const BARN_WORLD_POS := Vector2(1144, 288)
static func barn_tile(tile: Vector2i) -> bool:
	return BARN_RECT.has_point(tile)
static func barn_wall_tile(tile: Vector2i) -> bool:
	return BARN_WALL_RECT.has_point(tile)
## 九曲旧矿的矿口（用户 2026-11-08：在九曲山道；布局里还没有矿口点位，开发定放在山道第二道崖下面，2026-11-09）。
const OLD_MINE_SITE = {"name": "九曲旧矿", "area": "kyokyoku_trail", "position": [328, 392], "reach": 40}
static func near_old_mine(pos: Vector2) -> bool:
	return pos.distance_to(Vector2(OLD_MINE_SITE.position[0], OLD_MINE_SITE.position[1])) <= float(OLD_MINE_SITE.reach)
# Gateway to the bug-god temple ruins (修复牌和祭坛). 2026-11-06 在御岳惊蛰宫的祭坛前（点位“祭坛·试炼之窟入口”）。
const TEMPLE_SITE = {"name": "惊蛰宫遗址", "area": "misake", "position": [1520, 736], "reach": 40}
# Stand-ins for the villagers' schedule locations as [area, x, y] (placeholder geography;
# the village schedule and its saved fingerprint keep the original location ids).
# 2026-11-06 换成正式灰盒后：村长家、村务所在樱坂各自的门口，节日和碰面在商店街“广场”；神官、巫女、神庙门口和庭院
# 在御岳（神官住处门口、社务所门口、惊蛰宫山门、庭院）；田边散步点在农场东边路上。同类点彼此至少隔 48（按 E 的范围是 40）。
const NPC_SPOTS = {
	"mayor_home": ["sakurazaka", 1192, 920], "village_office": ["sakurazaka", 1016, 904], "village_square": ["shop_street", 744, 760],
	"priest_home": ["misake", 1352, 824], "maiden_home": ["misake", 360, 744], "temple_gate": ["misake", 1736, 880],
	"temple_garden": ["misake", 2000, 712], "meadow_path": ["farm", 968, 536],
}
const NPC_REACH = 40.0
# Sixteen capture points as [area, x, y]; the capture pools use these areas and coordinates.
# 2026-11-05 风铃巷、森林、千年杉林删了，那里的 10 个点 11-07 搬到新图（见 CAPTURE_PLACES），但虫池仍按旧地图编号取，
# 11-09 虫表换成新地图编号后这 10 个点永远没虫（2026-11-11 虫子检查）。11-11 换第三版名单、旧档作废，虫池改按点真正所在的地图。
const CAPTURE_SPOTS = {
	"meadow_0": ["farm", 392, 648], "meadow_1": ["farm", 552, 808], "meadow_2": ["farm", 744, 584],
	"meadow_3": ["farm", 1000, 712], "meadow_4": ["farm", 584, 488], "meadow_5": ["farm", 1064, 616],
	"meadow_6": ["furinkoji", 632, 520], "meadow_7": ["furinkoji", 1224, 952], "meadow_8": ["cicada_forest", 520, 728],
	"meadow_9": ["cicada_forest", 1624, 1320], "meadow_10": ["cicada_forest", 1480, 312], "meadow_11": ["cicada_forest", 216, 1192],
	"meadow_12": ["cicada_forest", 264, 696], "meadow_13": ["cicada_forest", 296, 1048], "meadow_14": ["cedar_forest", 904, 712],
	"meadow_15": ["cedar_forest", 104, 152],
}
const CAPTURE_REACH = 30.0
## 2026-11-07 捕虫点、采集点、石块、草丛按新图摆（路线最后一步，位置由开发侧从布局的草地、捕虫草地里挑，暂定）：
## 上面 10 个停用的捕虫点搬到新图（编号和生态里的栖息地不变，存档里的捕虫配置照旧，只是人在哪儿捉换成这里的位置）；
## 采集点每张室外图三处（镇上一处，青叶峡老树根多一处灵芝），石块、草丛每张室外图各两处。
const CAPTURE_PLACES = {
	"meadow_6": ["furinkoji", 632, 520], "meadow_7": ["furinkoji", 1224, 952], "meadow_8": ["cicada_forest", 520, 728],
	"meadow_9": ["cicada_forest", 1624, 1320], "meadow_10": ["cicada_forest", 1480, 312], "meadow_11": ["cicada_forest", 216, 1192],
	"meadow_12": ["cicada_forest", 264, 696], "meadow_13": ["cicada_forest", 296, 1048], "meadow_14": ["cedar_forest", 904, 712],
	"meadow_15": ["cedar_forest", 104, 152]
}
## 捕虫生态第 4 版（2026-11-15 鱼虫核对后主管定：虫表写了某图能网捉，那张图就要有捕虫点）新加的 24 个捕虫点，每张图两个。
## 坐标是地图上能刷点的格（草地；伏流洞没有草地，就固定在这两处）；每天的位置照旧由 DailySpots 在那张图的草地上重新挑。
## 第 3 版及以前的存档配置只认上面 16 个（InsectLife.sites(版本)），这里的点从迁移的第二天起才有。
const CAPTURE_SPOTS_V4 = {
	"meadow_16": ["hinata_slope", 344, 200], "meadow_17": ["hinata_slope", 520, 680],
	"meadow_18": ["jizo_path", 488, 200], "meadow_19": ["jizo_path", 936, 488],
	"meadow_20": ["tadokoro_ranch", 1000, 152], "meadow_21": ["tadokoro_ranch", 776, 552],
	"meadow_22": ["kyokyoku_trail", 216, 248], "meadow_23": ["kyokyoku_trail", 424, 648],
	"meadow_24": ["misake", 248, 648], "meadow_25": ["misake", 824, 1416],
	"meadow_26": ["bamboo_grove", 440, 184], "meadow_27": ["bamboo_grove", 552, 504],
	"meadow_28": ["aoba_gorge", 488, 248], "meadow_29": ["aoba_gorge", 696, 760],
	"meadow_30": ["mirror_lake", 1048, 248], "meadow_31": ["mirror_lake", 728, 1320],
	"meadow_32": ["reed_boardwalk", 664, 152], "meadow_33": ["reed_boardwalk", 408, 552],
	"meadow_34": ["shop_street", 1032, 120], "meadow_35": ["shop_street", 968, 936],
	"meadow_36": ["sakurazaka", 168, 232], "meadow_37": ["sakurazaka", 440, 888],
	"meadow_38": ["underground_stream", 1496, 344], "meadow_39": ["underground_stream", 1096, 664],
}
## 落叶堆（2026-11-15 同上）：有野树的图在树旁刷（会话 LEAF_PILE_AREAS），没有野树的图（农场、镇上两张、伏流洞）按这里的编号每天在空地上刷，
## 编号写成“图|s序号”（和树旁落叶堆的“图|树序号”同一种写法，来历按第一段认地图）；坐标是挑不到格子时的退路。
const LEAF_SPOTS = {
	"farm|s0": ["farm", 1176, 744], "farm|s1": ["farm", 392, 296], "farm|s2": ["farm", 1320, 712],
	"shop_street|s0": ["shop_street", 568, 168], "shop_street|s1": ["shop_street", 472, 600], "shop_street|s2": ["shop_street", 328, 264],
	"sakurazaka|s0": ["sakurazaka", 1016, 168], "sakurazaka|s1": ["sakurazaka", 408, 392], "sakurazaka|s2": ["sakurazaka", 1144, 792],
	"underground_stream|s0": ["underground_stream", 328, 488], "underground_stream|s1": ["underground_stream", 264, 904], "underground_stream|s2": ["underground_stream", 1096, 344],
}
const NEW_FORAGE_SPOTS = {
	"forage_tadokoro_ranch_1": ["tadokoro_ranch", 648, 520, "seasonal"], "forage_tadokoro_ranch_2": ["tadokoro_ranch", 1208, 952, "seasonal"],
	"forage_tadokoro_ranch_3": ["tadokoro_ranch", 88, 120, "seasonal"], "forage_cicada_forest_1": ["cicada_forest", 920, 1400, "seasonal"],
	"forage_cicada_forest_2": ["cicada_forest", 824, 120, "seasonal"], "forage_cicada_forest_3": ["cicada_forest", 1128, 824, "seasonal"],
	"forage_shiomi_harbor_1": ["shiomi_harbor", 904, 520, "seasonal"], "forage_shiomi_harbor_2": ["shiomi_harbor", 1736, 104, "seasonal"],
	"forage_shiomi_harbor_3": ["shiomi_harbor", 88, 136, "seasonal"], "forage_shionone_beach_1": ["shionone_beach", 968, 520, "seasonal"],
	"forage_shionone_beach_2": ["shionone_beach", 56, 136, "seasonal"], "forage_shionone_beach_3": ["shionone_beach", 1896, 168, "seasonal"],
	"forage_misake_1": ["misake", 1096, 712, "seasonal"], "forage_misake_2": ["misake", 56, 1512, "seasonal"],
	"forage_misake_3": ["misake", 2168, 1496, "seasonal"], "forage_hinata_slope_1": ["hinata_slope", 776, 584, "seasonal"],
	"forage_hinata_slope_2": ["hinata_slope", 1480, 1048, "seasonal"], "forage_hinata_slope_3": ["hinata_slope", 56, 1096, "seasonal"],
	"forage_bamboo_grove_1": ["bamboo_grove", 520, 456, "seasonal"], "forage_bamboo_grove_2": ["bamboo_grove", 136, 792, "seasonal"],
	"forage_bamboo_grove_3": ["bamboo_grove", 152, 104, "seasonal"], "forage_cloud_onsen_1": ["cloud_onsen", 648, 456, "seasonal"],
	"forage_cloud_onsen_2": ["cloud_onsen", 168, 232, "seasonal"], "forage_cloud_onsen_3": ["cloud_onsen", 1112, 696, "seasonal"],
	"forage_bus_stop_1": ["bus_stop", 520, 296, "seasonal"], "forage_bus_stop_2": ["bus_stop", 56, 120, "seasonal"],
	"forage_bus_stop_3": ["bus_stop", 968, 104, "seasonal"], "forage_sea_slope_1": ["sea_slope", 648, 328, "seasonal"],
	"forage_sea_slope_2": ["sea_slope", 88, 520, "seasonal"], "forage_sea_slope_3": ["sea_slope", 1176, 120, "seasonal"],
	"forage_jizo_path_1": ["jizo_path", 664, 312, "seasonal"], "forage_jizo_path_2": ["jizo_path", 72, 456, "seasonal"],
	"forage_jizo_path_3": ["jizo_path", 1144, 504, "seasonal"], "forage_kyokyoku_trail_1": ["kyokyoku_trail", 584, 408, "seasonal"],
	"forage_kyokyoku_trail_2": ["kyokyoku_trail", 136, 472, "seasonal"], "forage_kyokyoku_trail_3": ["kyokyoku_trail", 984, 248, "seasonal"],
	"forage_reed_boardwalk_1": ["reed_boardwalk", 616, 552, "seasonal"], "forage_reed_boardwalk_2": ["reed_boardwalk", 1080, 56, "seasonal"],
	"forage_reed_boardwalk_3": ["reed_boardwalk", 104, 120, "seasonal"], "forage_cedar_forest_1": ["cedar_forest", 104, 1256, "seasonal"],
	"forage_cedar_forest_2": ["cedar_forest", 1624, 1176, "seasonal"], "forage_cedar_forest_3": ["cedar_forest", 1528, 216, "seasonal"],
	"forage_mirror_lake_1": ["mirror_lake", 1000, 696, "seasonal"], "forage_mirror_lake_2": ["mirror_lake", 232, 1208, "seasonal"],
	"forage_mirror_lake_3": ["mirror_lake", 1688, 1256, "seasonal"], "forage_star_crater_1": ["star_crater", 872, 1096, "seasonal"],
	"forage_star_crater_2": ["star_crater", 632, 280, "seasonal"], "forage_star_crater_3": ["star_crater", 1208, 568, "seasonal"],
	"forage_aoba_gorge_1": ["aoba_gorge", 1048, 648, "seasonal"], "forage_aoba_gorge_2": ["aoba_gorge", 200, 136, "seasonal"],
	"forage_aoba_gorge_3": ["aoba_gorge", 232, 1144, "seasonal"], "forage_shop_street_1": ["shop_street", 424, 824, "seasonal"],
	"forage_sakurazaka_1": ["sakurazaka", 632, 520, "seasonal"], "forage_furinkoji_1": ["furinkoji", 88, 952, "seasonal"],
	"forage_aoba_gorge_lingzhi": ["aoba_gorge", 384, 1024, "lingzhi"]
}
const NEW_STONE_SPOTS = {
	"stone_tadokoro_ranch_1": ["tadokoro_ranch", 1192, 120], "stone_tadokoro_ranch_2": ["tadokoro_ranch", 136, 904],
	"stone_cicada_forest_1": ["cicada_forest", 104, 152], "stone_cicada_forest_2": ["cicada_forest", 1848, 808],
	"stone_shiomi_harbor_1": ["shiomi_harbor", 1496, 632], "stone_shiomi_harbor_2": ["shiomi_harbor", 360, 600],
	"stone_shionone_beach_1": ["shionone_beach", 1336, 88], "stone_shionone_beach_2": ["shionone_beach", 568, 136],
	# 2026-11-17：forage_cedar_forest_3、stone_misake_2 原位被 7af29b7fd 重摆的大障碍角落围墙盖住，挪到从入口走得到的最近一格
	"stone_misake_1": ["misake", 2168, 168], "stone_misake_2": ["misake", 152, 200], "stone_hinata_slope_1": ["hinata_slope", 104, 152],
	"stone_hinata_slope_2": ["hinata_slope", 1384, 168], "stone_bamboo_grove_1": ["bamboo_grove", 936, 168],
	"stone_bamboo_grove_2": ["bamboo_grove", 920, 744], "stone_cloud_onsen_1": ["cloud_onsen", 232, 712],
	"stone_cloud_onsen_2": ["cloud_onsen", 1048, 184], "stone_bus_stop_1": ["bus_stop", 872, 456], "stone_bus_stop_2": ["bus_stop", 200, 424],
	"stone_sea_slope_1": ["sea_slope", 232, 104], "stone_sea_slope_2": ["sea_slope", 1016, 552], "stone_jizo_path_1": ["jizo_path", 1032, 104],
	"stone_jizo_path_2": ["jizo_path", 296, 184], "stone_kyokyoku_trail_1": ["kyokyoku_trail", 792, 680],
	"stone_kyokyoku_trail_2": ["kyokyoku_trail", 360, 136], "stone_reed_boardwalk_1": ["reed_boardwalk", 88, 584],
	"stone_reed_boardwalk_2": ["reed_boardwalk", 1032, 440], "stone_cedar_forest_1": ["cedar_forest", 904, 72],
	"stone_cedar_forest_2": ["cedar_forest", 968, 1336], "stone_mirror_lake_1": ["mirror_lake", 232, 344],
	"stone_mirror_lake_2": ["mirror_lake", 1016, 1480], "stone_star_crater_1": ["star_crater", 200, 856],
	"stone_star_crater_2": ["star_crater", 456, 1224], "stone_aoba_gorge_1": ["aoba_gorge", 1592, 136], "stone_aoba_gorge_2": ["aoba_gorge", 1560, 1144],
	# 2026-11-15 鱼虫核对后补：虫表写了这几张图能翻石块（灶马、衣鱼、蚰蜒、蝼蛄、盲眼甲虫……），原来一块都没有。
	"stone_farm_1": ["farm", 568, 280], "stone_farm_2": ["farm", 1224, 968], "stone_shop_street_1": ["shop_street", 936, 152],
	"stone_shop_street_2": ["shop_street", 1160, 808], "stone_sakurazaka_1": ["sakurazaka", 888, 168], "stone_sakurazaka_2": ["sakurazaka", 552, 584],
	"stone_furinkoji_1": ["furinkoji", 792, 184], "stone_furinkoji_2": ["furinkoji", 264, 568],
	"stone_underground_stream_1": ["underground_stream", 1096, 664], "stone_underground_stream_2": ["underground_stream", 264, 904]
}
const NEW_BUSH_SPOTS = {
	"bush_tadokoro_ranch_1": ["tadokoro_ranch", 712, 968], "bush_tadokoro_ranch_2": ["tadokoro_ranch", 552, 104],
	"bush_cicada_forest_1": ["cicada_forest", 1096, 424], "bush_cicada_forest_2": ["cicada_forest", 776, 1032],
	"bush_shiomi_harbor_1": ["shiomi_harbor", 1224, 88], "bush_shiomi_harbor_2": ["shiomi_harbor", 600, 120],
	"bush_shionone_beach_1": ["shionone_beach", 952, 136], "bush_shionone_beach_2": ["shionone_beach", 1592, 328],
	"bush_misake_1": ["misake", 1096, 1528], "bush_misake_2": ["misake", 1848, 824], "bush_hinata_slope_1": ["hinata_slope", 600, 1080],
	"bush_hinata_slope_2": ["hinata_slope", 888, 72], "bush_bamboo_grove_1": ["bamboo_grove", 584, 120],
	"bush_bamboo_grove_2": ["bamboo_grove", 120, 440], "bush_cloud_onsen_1": ["cloud_onsen", 600, 824], "bush_cloud_onsen_2": ["cloud_onsen", 488, 120],
	"bush_bus_stop_1": ["bus_stop", 728, 120], "bush_bus_stop_2": ["bus_stop", 296, 136], "bush_sea_slope_1": ["sea_slope", 792, 56],
	"bush_sea_slope_2": ["sea_slope", 408, 552], "bush_jizo_path_1": ["jizo_path", 392, 568], "bush_jizo_path_2": ["jizo_path", 840, 552],
	"bush_kyokyoku_trail_1": ["kyokyoku_trail", 408, 680], "bush_kyokyoku_trail_2": ["kyokyoku_trail", 696, 104],
	"bush_reed_boardwalk_1": ["reed_boardwalk", 488, 104], "bush_reed_boardwalk_2": ["reed_boardwalk", 312, 392],
	"bush_cedar_forest_1": ["cedar_forest", 312, 680], "bush_cedar_forest_2": ["cedar_forest", 1640, 680],
	"bush_mirror_lake_1": ["mirror_lake", 1688, 472], "bush_mirror_lake_2": ["mirror_lake", 1176, 136], "bush_star_crater_1": ["star_crater", 360, 520],
	"bush_star_crater_2": ["star_crater", 1192, 936], "bush_aoba_gorge_1": ["aoba_gorge", 472, 632], "bush_aoba_gorge_2": ["aoba_gorge", 1048, 104],
	# 2026-11-15 鱼虫核对后补：虫表写了这几张图能割草、拨草丛（瓢虫、蟋蟀、蚱蜢……），原来没有草丛。
	"bush_farm_1": ["farm", 1128, 552], "bush_farm_2": ["farm", 824, 984], "bush_shop_street_1": ["shop_street", 952, 344],
	"bush_shop_street_2": ["shop_street", 1016, 600], "bush_sakurazaka_1": ["sakurazaka", 696, 408], "bush_sakurazaka_2": ["sakurazaka", 152, 808],
	"bush_furinkoji_1": ["furinkoji", 456, 184], "bush_furinkoji_2": ["furinkoji", 392, 824]
}
# 档案 §6 wild forage as [area, x, y, kind]. "seasonal" grows the season's forage (spring
# wild onion, summer wild berry, autumn mushroom, winter root); "lingzhi" is the valley's
# extra lingzhi. Spot count and positions are provisional; the source gives neither.
# 运行时的表（测试的旧世界 tests/clear_farm/legacy_world.gd 会整张换成删图前的旧点位；2026-11-14 只给旧存档用的旧位置表删了，旧存档已作废）。
static var FORAGE_SPOTS := NEW_FORAGE_SPOTS.duplicate(true)
const FORAGE_REACH = 30.0
# 档案 §17 season orders are handed in at a notice board; its place is not in the source (provisional).
# 2026-11-05 在商店街广场的告示板前（地图点位“告示板前”）。
# 2026-11-11 商店街改版：告示板挪到广场西北口（原位置是神木），站在告示板前一格。
# 2026-11-16 用户试玩嫌小牌子像路边装饰：换成两格宽、比人高的大告示板，挪到广场石板上神木东侧（占地 x51～53、y41，西边一盏路灯），站在板前一格。
# 2026-11-22 商店街重做：告示板在新广场神木东边（占地 x51～53、y40），站在板前一格。
const ORDER_BOARD = {"name": "季节大订单", "area": "shop_street", "position": [640, 729.6], "reach": 40}
# 地上能碰的东西的规则都在总表 config/world_objects.json（2026-11-14 用户确认，runtime/world_objects.gd 读），这里只是从表里取出来的样子：
# 开局障碍 {种类: {name, tool, tools, min_level, durability, drops, blocks}}；tool 是界面提示用的一个工具名，any 是什么工具都行。
# 开局的树按野树规则（oak 橡树、maple 枫树、cedar 杉树）：倒了留树桩、会掉种子；树苗就是野树的小苗，任何工具一下除掉。
const WorldObjects = preload("world_objects.gd")
static var OBSTACLES: Dictionary = WorldObjects.obstacles()
## 工具每下扣的体力（镰刀 1，斧、镐、锄 2）。
static var TOOL_STAMINA: Dictionary = WorldObjects.tool_stamina()
# 档案 §6 雷击焦木: a tree struck in a thunderstorm. Not a map object; the session keeps which trees burnt.
static var BURNT_TREE: Dictionary = WorldObjects.burnt_tree()
## 开局的树：障碍物种类（同野树树种编号）。
const TREE_KINDS = ["oak", "maple", "cedar"]
## 野树：大树、树桩的耐久和掉落，空地冒芽的机会和各段天数（参照星露谷，机会与天数暂定）。
static var WILD_TREE: Dictionary = WorldObjects.wild_tree()
## 10 种野树（树种 → 名字、种子、图）：大树倒下照 WILD_TREE 掉木材、纤维，再按表里 seed 掉自己的种子；
## 硬木树（hardwood）的树桩另按表里 hardwood 出硬木。art 是地图上用的图（assets/map_world/<季节>/wildtree_<art>.png），哪张图是哪种树见 clear_world.gd 的 GRID_WOOD。
static var WILD_SPECIES: Dictionary = WorldObjects.species()
## 地图上另掉的（不是树种子，如蝉时雨森林的大树顺带掉藤）：地上物件表 area_tree_extras（2026-11-15 搬进表）。
static var STUMP_EXTRAS: Array = WorldObjects.hardwood_extras()
## 采集点采东西时顺手捡到的（2026-11-10 补来源，开发定）：月影竹林地上有被风吹断的竹子，一次 1～2 根（暂定）。
## 同日主管定（开发定·暂定）：潮音滩的采集点顺手捡到冲上岸的海藻，一次 1 个（锦鲤池要 5 个，不靠钓鱼运气也造得出）；
## 蝉时雨森林、千年杉林秋天的采集点有 25% 机会顺手采到舞茸（原来只在旧采集点出，旧采集点 2026-11-03 起不在游戏里）。
## 每条在地上物件表 forage_extras（2026-11-15 搬进表）：{item 编号, min, max, seasons 哪几季（可省，省了四季都有）, chance 机会（可省，省了每次都有）}。

## 一棵野树这一段（tree 大树、stump 树桩）倒下时掉什么：[[编号, 最少, 最多], ...]。species 是树种（WILD_SPECIES）；
## 不给树种时按这张图上有的所有树种合起来算（查物品来源的工具用）。
static func wild_drops(area: String, stage: String, species: String = "") -> Array:
	var rows: Array = WILD_TREE[stage].drops.duplicate(true)
	var kinds: Array = [species] if species != "" else load("res://runtime/clear_world.gd").wood(area).values()
	var extra: Array = []
	var seen := {}
	for kind in kinds:
		var row: Dictionary = WILD_SPECIES.get(str(kind), WILD_SPECIES.oak)
		if stage == "tree" and not seen.has(row.seed):
			seen[row.seed] = true
			var seeds := WorldObjects.seed_range()
			extra.append([row.seed, int(seeds[0]), int(seeds[1])])
		elif stage == "stump" and row.get("hardwood", false) and not seen.has("@hardwood"):
			seen["@hardwood"] = true
			extra += STUMP_EXTRAS
	if stage == "tree":
		extra += WorldObjects.area_tree_extras(area)
	for row in extra:
		var id := WorldObjects.item_id(str(row[0]))
		if id != "": rows.append([id, int(row[1]), int(row[2])])
	return rows


## 种子物品编号 → 树种（不是野树种子为 ""）。
static func seed_species(item_id: String) -> String:
	for kind in WILD_SPECIES:
		if WorldObjects.item_id(str(WILD_SPECIES[kind].seed)) == item_id: return kind
	return ""

## 采集点顺手捡到的：[编号, 最少, 最多, 机会]，没有为 []。给了季节就只算这一季有的（不给四季都算）。
static func forage_extra(spot: String, season: String = "") -> Array:
	var row: Array = NEW_FORAGE_SPOTS.get(spot, FORAGE_SPOTS.get(spot, []))
	var e: Dictionary = {} if row.is_empty() else WorldObjects.forage_extras(str(row[0]))
	if e.is_empty(): return []
	if season != "" and e.has("seasons") and not season in e.seasons: return []
	var id := WorldObjects.item_id(str(e.item))
	return [] if id == "" else [id, int(e.min), int(e.max), float(e.get("chance", 1.0))]
static var _objects: Dictionary = {}
# 2026-11-03 用户要求地图上只留不可互动的东西：农场开局不再有树、石头、杂草等障碍物（耕地照样能种）。
# 旧分布留在 _legacy_objects，只用来校验旧存档里清理过的格子；测试可以 use_legacy_objects(true) 临时放回，继续检验清障规则。
static var _legacy_objects: Dictionary = {}
static var _grid: Dictionary = {}
static var _fingerprint = ""
static var _populated = false

static func plot_id(tile: Vector2i) -> String:
	if tile.x < 0 or tile.y < 0 or tile.x >= WIDTH or tile.y >= HEIGHT: return ""
	return ID + ":tile:" + str(tile.x) + ":" + str(tile.y)

static func tile_from_id(id: String) -> Vector2i:
	var prefix = ID + ":tile:"
	if not id.begins_with(prefix): return Vector2i(-1, -1)
	var parts = id.substr(prefix.length()).split(":", false)
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int(): return Vector2i(-1, -1)
	var tile = Vector2i(int(parts[0]), int(parts[1]))
	return tile if plot_id(tile) == id else Vector2i(-1, -1)

const GREENHOUSE_PREFIX := "greenhouse:tile:"
static var _gh_reserved_cells := {}

static func _greenhouse_reserved_cells() -> Dictionary:
	if _gh_reserved_cells.is_empty():
		var f: Dictionary = TileMaps.facts("greenhouse")
		for e in f.get("exits", []):
			for c in e.get("cells", []):
				var cell := Vector2i(c)
				_gh_reserved_cells[cell] = true
				_gh_reserved_cells[cell + Vector2i.UP] = true
		var pts: Dictionary = f.get("points", {})
		for k in ["进门", "旧养虫箱"]:
			if pts.has(k):
				_gh_reserved_cells[Vector2i((Vector2(pts[k]) / TILE).floor())] = true
	return _gh_reserved_cells

static func machine_plot_id(area: String, tile: Vector2i) -> String:
	if area == "greenhouse":
		var size: Vector2i = TileMaps.facts("greenhouse").get("size", Vector2i.ZERO)
		if tile.x < 0 or tile.y < 0 or tile.x >= size.x or tile.y >= size.y: return ""
		return plot_id(tile) if greenhouse_tile(tile) else GREENHOUSE_PREFIX + str(tile.x) + ":" + str(tile.y)
	if area == "farm" or area == ID:
		return plot_id(tile)
	return ""

static func machine_spot(id: String) -> Dictionary:
	if id.begins_with(GREENHOUSE_PREFIX):
		var parts := id.substr(GREENHOUSE_PREFIX.length()).split(":", false)
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int(): return {}
		var tile := Vector2i(int(parts[0]), int(parts[1]))
		var size: Vector2i = TileMaps.facts("greenhouse").get("size", Vector2i.ZERO)
		if tile.x < 0 or tile.y < 0 or tile.x >= size.x or tile.y >= size.y or greenhouse_tile(tile): return {}
		return {"area": "greenhouse", "tile": tile}
	var tile := tile_from_id(id)
	if tile.x < 0: return {}
	return {"area": "greenhouse" if greenhouse_tile(tile) else "farm", "tile": tile}

static func greenhouse_placeable(tile: Vector2i) -> bool:
	if not TileMaps.walkable("greenhouse", tile_center(tile)): return false
	return not _greenhouse_reserved_cells().has(tile)

static func tile_center(tile: Vector2i) -> Vector2:
	return Vector2(tile) * TILE + Vector2(TILE / 2.0, TILE / 2.0)

## 地图上能走（不看障碍物）。
static func terrain_walkable(pos: Vector2) -> bool:
	return TileMaps.walkable(MAP, pos)

## 房子、温室、畜棚一带（家门前到畜栏东边）不撒旧障碍物，同旧农场的院子。
const FREE_YARD = Rect2i(10, 8, 72, 20)

## 新农场开局的杂物（2026-11-12 用户确认，主管派：像荒了很久的地）：在能耕的格上按噪声成片撒杂草、草丛，
## 零星的树枝、小石头、树苗、树桩、倒木和几棵小树；房子、温室、畜棚一带（FREE_YARD）、采集点和捕虫点一圈留空，路本来就不能耕。
## 规则沿用 OBSTACLES（镰刀割杂草、草丛、树苗，1 点体力）；清掉的记在存档的 cleared 里（同旧障碍物）。
## 游戏界面（ui/clear_farm/farm.gd）开局打开（use_farm_debris）；只建会话的测试不打开，地上照旧是空的。数量、比例暂定。
## art：同一种用哪张图（ui/clear_farm/asset_catalog.gd 的素材名），不写就用种类名。
static var _debris := {}
static var _debris_ready := false
static func _populate_debris() -> void:
	if _debris_ready: return
	_debris_ready = true
	var rng = RandomNumberGenerator.new()
	rng.seed = 20261112
	var noise := FastNoiseLite.new()
	noise.seed = 1112
	noise.frequency = 0.08
	for y in range(2, 76):
		for x in range(2, 94):
			var tile = Vector2i(x, y)
			if not _cultivable(tile) or reserved(tile) or _near_spot(tile) or FREE_YARD.has_point(tile): continue
			var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var roll = rng.randf()
			var kind := ""
			# 2026-11-14 总表合并：草丛并进高草、石头并进小石头、松树改杉树、树桩是大树桩（种类名照总表）；随机数照旧，分布不变
			if x % 4 == 0 and y % 4 == 0 and n < 0.38 and roll < 0.12: kind = TREE_KINDS[rng.randi_range(0, 2)]
			elif roll < 0.018: kind = "twig"
			elif roll < 0.05: kind = "pebble"
			elif roll < 0.065: kind = "sapling"
			elif roll < 0.073: kind = "big_stump"
			elif roll < 0.078: kind = "log"
			elif n > 0.6: kind = "weeds" if roll < 0.62 else ("tallgrass" if roll < 0.8 else "")
			elif n > 0.45: kind = "weeds" if roll < 0.3 else ("tallgrass" if roll < 0.36 else "")
			elif roll < 0.15: kind = "weeds"
			if kind == "": continue
			var art := ""
			if kind == "weeds": art = ["weeds", "weeds_2"][rng.randi_range(0, 1)]
			elif kind == "tallgrass": art = ["grass", "grass_2", "grass_3"][rng.randi_range(0, 2)]
			# 小石头、树枝和每天补的同一套图，按格子挑，不动随机数
			elif kind in ["pebble", "twig"]: art = str(WorldObjects.row(kind).art[posmod(x + y, 2)])
			_debris[tile] = {"kind": kind, "art": art} if art != "" else {"kind": kind}
	_claim_big(_debris)

## 游戏界面开局调：true 摆上新农场开局的杂物，false 清空（测试用）。
static func use_farm_debris(on: bool) -> void:
	_populate()
	_populate_debris()
	_objects = _debris.duplicate(true) if on else {}
	reset_daily_cache()
## 旧农场开局障碍物的分布（只给测试放回，见 use_legacy_objects）：2026-11-05 起在新农场能耕的格上按同样的比例撒。
static func _populate() -> void:
	if _populated: return
	_populated = true
	var rng = RandomNumberGenerator.new()
	rng.seed = 2401
	for y in range(6, 74):
		for x in range(6, 90):
			var tile = Vector2i(x, y)
			if not _cultivable(tile) or reserved(tile) or _near_spot(tile) or FREE_YARD.has_point(tile): continue
			var roll = rng.randf()
			var kind = ""
			if x % 3 == 0 and y % 4 == 0 and roll < 0.62:
				kind = TREE_KINDS[rng.randi_range(0, 2)]
			elif roll < 0.035: kind = "big_stump"
			elif roll < 0.12: kind = "pebble"
			elif roll < 0.17: kind = "log"
			elif roll < 0.27: kind = "weeds"
			elif roll < 0.29: kind = "sapling"
			# 田里三块草丛区（旧农场也有三块），大多是可割的草
			var pos = tile_center(tile)
			var grass_patch = pow((pos.x - 400) / 130, 2) + pow((pos.y - 600) / 75, 2) < 1 or pow((pos.x - 820) / 185, 2) + pow((pos.y - 700) / 100, 2) < 1 or pow((pos.x - 600) / 125, 2) + pow((pos.y - 860) / 83, 2) < 1
			if grass_patch and roll < 0.7 and kind not in TREE_KINDS: kind = "tallgrass"
			if kind != "": _legacy_objects[tile] = {"kind": kind}
	_claim_big(_legacy_objects)

## 测试放回旧障碍物时要让开的几处（旧世界的积水位，tests/clear_farm/legacy_world.gd 设好再放回旧障碍物）；游戏里是空的。
static var keep_clear: Array = []
## 农场上的捕虫点、积水点一圈不放旧障碍物（测试放回旧障碍物时这些点照样站得上去）。
static func _near_spot(tile: Vector2i) -> bool:
	for id in CAPTURE_SPOTS:
		if CAPTURE_SPOTS[id][0] == "farm" and (Vector2i((capture_home_spot(id) / TILE).floor()) - tile).length_squared() <= 2: return true
	for at in keep_clear:
		if (Vector2i((Vector2(at) / TILE).floor()) - tile).length_squared() <= 2: return true
	return false

## 钓鱼用：这一点是哪种水（池塘是 "pond"），不是水为 ""。
static func water_kind_at(pos: Vector2) -> String:
	return TileMaps.water_kind_at(MAP, pos)

static func objects() -> Dictionary:
	_populate()
	return _objects.duplicate(true)

static func walkable(pos: Vector2, cleared: Dictionary = {}) -> bool:
	if not terrain_walkable(pos): return false
	_populate()
	var tile = Vector2i((pos / TILE).floor())
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nearby = tile + Vector2i(dx, dy)
			if not _objects.has(nearby) or not OBSTACLES.get(str(_objects[nearby].kind), {}).get("blocks", false): continue
			if cleared.has(plot_id(obstacle_main(nearby))): continue
			var center = tile_center(nearby)
			if absf(pos.x - center.x) < 10 and absf(pos.y - center.y) < 8: return false
	return true

## 地图上能耕（不看障碍物）：地图的能耕表（属性改写“可耕”的田、温室苗床；挡路的格不算）。
static func _cultivable(tile: Vector2i) -> bool:
	if plot_id(tile).is_empty(): return false
	var till: PackedByteArray = TileMaps.facts(MAP).get("till", PackedByteArray())
	return till.size() == WIDTH * HEIGHT and till[tile.y * WIDTH + tile.x] == 1

static func _ensure_grid() -> void:
	if not _grid.is_empty(): return
	var rows: Array = []
	for y in HEIGHT:
		var row = ""
		# 温室苗床在屋顶下面，农场的能耕表里只有原来那 8×3；48 格都算能耕（只能在温室屋里耕）。
		for x in WIDTH: row += "0" if _cultivable(Vector2i(x, y)) or GREENHOUSE_TILES.has_point(Vector2i(x, y)) else "1"
		rows.append(row)
	_grid = {"map_id": ID, "width": WIDTH, "height": HEIGHT, "tile_size": TILE, "blocked_rows": rows}
	_fingerprint = JSON.stringify(_grid).sha256_text()

static func terrain_cultivable(tile: Vector2i) -> bool:
	if plot_id(tile).is_empty(): return false
	_ensure_grid()
	return _grid.blocked_rows[tile.y][tile.x] == "0"

static func cultivable(tile: Vector2i, cleared: Dictionary = {}) -> bool:
	return terrain_cultivable(tile) and obstacle_at(tile, cleared).is_empty()

## Kind of the uncleared obstacle on tile, or "".
static func legacy_obstacle_at(tile: Vector2i) -> String:
	_populate()
	return str(_legacy_objects.get(tile, {}).get("kind", ""))

## 存档核对用：这一格开局有什么（现在摆着的，没有就看新农场开局的杂物、测试的旧障碍物），没有为 ""。
static func start_obstacle_at(tile: Vector2i) -> String:
	if _objects.has(tile): return str(_objects[tile].kind)
	_populate()
	_populate_debris()
	return str(_debris.get(tile, _legacy_objects.get(tile, {})).get("kind", ""))

## 测试用：true 把旧障碍物放回运行时，false 清空。重设 keep_clear 后传 refresh 重新撒。
static func use_legacy_objects(on: bool, refresh: bool = false) -> void:
	if refresh:
		_populated = false
		_legacy_objects = {}
	_populate()
	_objects = _legacy_objects.duplicate(true) if on else {}
	reset_daily_cache()

static func obstacle_at(tile: Vector2i, cleared: Dictionary = {}) -> String:
	_populate()
	if not _objects.has(tile) or cleared.has(plot_id(obstacle_main(tile))): return ""
	return str(_objects[tile].kind)

## 占好几格的障碍（大树桩 2×2，总表的 size）：这一格属于哪一格的那件（左下角那格，清理记录、伤痕都记在它名下）；一格的就是自己。
static func obstacle_main(tile: Vector2i) -> Vector2i:
	var rec = _objects.get(tile, {})
	return rec.main if rec is Dictionary and rec.get("main") is Vector2i else tile

## 总表里写了 size 的（大树桩 2×2）：从左下角那格往右、往上占满；占不下（旁边不能耕、是院子、留空的点）的就不摆。
## 撒完再占，不动撒的随机数；占到的格原来有别的杂物就让给它。
static func _claim_big(objs: Dictionary) -> void:
	for tile in objs.keys():
		if not objs.has(tile) or objs[tile].has("main"): continue
		var size: Array = WorldObjects.row(str(objs[tile].kind)).get("size", [1, 1])
		if int(size[0]) <= 1 and int(size[1]) <= 1: continue
		var parts := []
		for dy in int(size[1]):
			for dx in int(size[0]):
				if dx != 0 or dy != 0: parts.append(tile + Vector2i(dx, -dy))
		if parts.any(func(c): return not _cultivable(c) or reserved(c) or _near_spot(c) or FREE_YARD.has_point(c) or (objs.has(c) and objs[c].has("main"))):
			objs.erase(tile)
			continue
		for c in parts: objs[c] = {"kind": str(objs[tile].kind), "main": tile}

## 这种开局障碍能不能用这把工具打（总表的 tools；镰刀只能割杂草、高草、树苗，谷物收割走 harvest，不在这里）。
static func tool_fits(kind: String, tool: String) -> bool:
	if not OBSTACLES.has(kind) or not TOOL_STAMINA.has(tool): return false
	return tool in OBSTACLES[kind].tools

# 档案 §3 旧温室：温室门前的苗床（同 build_farm_map.gd 的 GREENHOUSE_BEDS，暂定）；这几格不分季节。
# 存档指纹照用 grid_config()，只有种田规则看 farm_grid_config()。
const GREENHOUSE_RECT = Rect2i(14, 11, 8, 3)
## 温室苗床（2026-11-09，用户同意加大：24 → 48 格，开发定（用户 2026-11-09 同意加大））：在农场温室占地（12..22, 9..15）里、被屋顶盖住的 8×6 格，
## 修好后从温室门进屋耕种（温室室内 greenhouse 的格子坐标和农场一样）。原来露天的 8×3（GREENHOUSE_RECT）在里面，旧档的苗床编号不变。
const GREENHOUSE_TILES = Rect2i(14, 9, 8, 6)
# 档案 §14 翻石块: small stones in the wild, a new batch each day. Positions, count and the daily
# three per map are provisional (test maps).
static var STONE_SPOTS := NEW_STONE_SPOTS.duplicate(true)
const STONE_REACH = 30
# Grass clumps to search by parting them (user design: close-up, part the grass, click the insect).
# Positions, counts and three per map a day are provisional.
static var BUSH_SPOTS := NEW_BUSH_SPOTS.duplicate(true)
static func bush_spot(id: String) -> Vector2:
	var row: Array = BUSH_SPOTS.get(id, ["", -1, -1])
	return _daily("bush", id, bush_area(id), Vector2(row[1], row[2]))
static func bush_area(id: String) -> String:
	return str(BUSH_SPOTS.get(id, [""])[0])
# 档案 §14 积水：雨、雷雨天空地上出积水，雨停后还留一天。2026-11-08 起不只在农场：每张户外图都有（农场 4 滩、别的图各 2 滩，暂定），
# 位置每天随机（DailySpots）；农场上开垦过的地不出。编号 "puddle|地图|序号"；旧的 puddle_1～7 只留给旧存档的捞虫记录。
const PUDDLES_PER_MAP = {"farm": 4}
const NO_PUDDLE_MAPS = ["underground_stream", "interior_demo"]
static var PUDDLE_SPOTS := _puddle_ids()
static func _puddle_ids() -> Dictionary:
	var out := {}
	for area in TileMaps.MAPS:
		if area.begins_with("room_") or area in NO_PUDDLE_MAPS: continue
		for i in int(PUDDLES_PER_MAP.get(area, 2)): out["puddle|%s|%d" % [area, i]] = area
	return out
static func puddle_area(id: String) -> String:
	# 表里的值是图名；测试里的旧世界（legacy_world.gd）把表换成旧的农场积水坐标，那些都在农场。
	var v = PUDDLE_SPOTS.get(id, null)
	if v is String: return v
	return "farm" if v != null else ""
static func puddle_spot(id: String) -> Vector2:
	var v = PUDDLE_SPOTS.get(id, null)
	if v is Array: return Vector2(v[0], v[1])
	return _daily("puddle", id, puddle_area(id), Vector2(-1000, -1000))
static func stone_spot(id: String) -> Vector2:
	var row: Array = STONE_SPOTS.get(id, ["", -1, -1])
	return _daily("stone", id, stone_area(id), Vector2(row[1], row[2]))
static func stone_area(id: String) -> String:
	return str(STONE_SPOTS.get(id, [""])[0])
static func greenhouse_tile(tile: Vector2i) -> bool:
	return GREENHOUSE_TILES.has_point(tile)
static func farm_grid_config() -> Dictionary:
	var grid = grid_config()
	for y in range(GREENHOUSE_TILES.position.y, GREENHOUSE_TILES.end.y):
		var row: String = grid.blocked_rows[y]
		for x in range(GREENHOUSE_TILES.position.x, GREENHOUSE_TILES.end.x):
			if row[x] == "0": row = row.substr(0, x) + "2" + row.substr(x + 1)
		grid.blocked_rows[y] = row
	return grid
static func grid_config() -> Dictionary:
	_ensure_grid()
	return _grid.duplicate(true)

static func fingerprint() -> String:
	_ensure_grid()
	return _fingerprint

static func near_home(pos: Vector2, cleared: Dictionary = {}) -> bool:
	return walkable(pos, cleared) and pos.distance_to(HOME_DOOR) <= REACH

## 家门口一带的物件（2026-11-11 主管定：去掉家门口的“家”菜单，信箱、宠物在各自的物件旁按互动键）：
## 位置取农场地图的点位“邮筒”“宠物窝”；离家门都超过 REACH，不和“进屋”抢。地图上没有这个点时返回很远的地方。
const OBJECT_REACH = 28.0
static func farm_point(point_name: String) -> Vector2:
	var at = TileMaps.facts(MAP).get("points", {}).get(point_name)
	return at if at is Vector2 else Vector2(-100000, -100000)

static func near_mailbox(pos: Vector2) -> bool:
	return pos.distance_to(farm_point("邮筒")) <= OBJECT_REACH

static func near_pet_bed(pos: Vector2) -> bool:
	return pos.distance_to(farm_point("宠物窝")) <= OBJECT_REACH

## 家门口的水井能给水壶打水（2026-11-11 主管定，玩家体验报告第 14 条）：站在井边 REACH 以内。
static func near_well(pos: Vector2) -> bool:
	return pos.distance_to(farm_point("水井")) <= REACH

## 这一格是不是水井（拿水壶对着它用）：井的点位在井底座，井身往上约两格高、左右一格多宽。
static func well_tile(tile: Vector2i) -> bool:
	var d := tile_center(tile) - farm_point("水井")
	return absf(d.x) <= 20.0 and d.y >= -36.0 and d.y <= 12.0

## 站的地方能走、身边 REACH 以内有水（补水、钓鱼的提示用）。
static func near_water(pos: Vector2, cleared: Dictionary = {}) -> bool:
	if not walkable(pos, cleared): return false
	for r in [12.0, 24.0, 36.0, REACH]:
		for k in 8:
			if water_kind_at(pos + Vector2.RIGHT.rotated(k * TAU / 8.0) * r) != "": return true
	return false

## 斗虫塔的互动点按地图里的点位放（地图会话 2026-11-13：tower_1f 的“柜台前”、tower_nf 的“守关人”），地图改了不用再对；
## 没有这张图时用表里的占位坐标。
const TOWER_POINTS := {"tower_counter": "柜台前"}
static var _tower_spots := {}
static func site_position(id: String) -> Vector2:
	var site: Dictionary = SITES.get(id, {})
	if site.is_empty(): return Vector2.ZERO
	if id.begins_with("tower_"):
		if not _tower_spots.has(id):
			var spot := Vector2(site.position[0], site.position[1])
			if TileMaps.has(str(site.area)):
				var p = TileMaps.facts(str(site.area)).get("points", {}).get(TOWER_POINTS.get(id, "守关人"))
				if p is Vector2: spot = p
				elif p is Array and p.size() >= 2: spot = Vector2(p[0], p[1])
			_tower_spots[id] = spot
		return _tower_spots[id]
	return Vector2(site.position[0], site.position[1])
static func sites() -> Dictionary:
	var out := SITES.duplicate(true)
	for id in out:
		if str(id).begins_with("tower_"):
			var p := site_position(str(id)); out[id].position = [p.x, p.y]
	return out

static func npc_spot(location_id: String) -> Vector2:
	var spot = NPC_SPOTS.get(location_id, ["farm", SPAWN.x, SPAWN.y])
	return Vector2(spot[1], spot[2])

static func npc_area(location_id: String) -> String:
	return str(NPC_SPOTS.get(location_id, ["farm"])[0])

## 果树位的中心：六个默认果树位（orchard_0N）或农场上任意一格的果树（格编号，2026-11-15）。认不得的编号在地图外。
static func orchard_center(plot: String) -> Vector2:
	return tile_center(fruit_tile(plot))

## ── 种树的地（2026-11-15 用户问种树规则，照星露谷：果树、野树种子都能种在农场空地上）───────────────
## 一格只对应一个果树位编号：六个默认果树位照旧用 orchard_0N（旧存档里的树照旧认得），别的格用格编号 clear_farm:tile:x:y。
static func fruit_plot_at(tile: Vector2i) -> String:
	for plot in ORCHARD_TILES:
		if Vector2i(ORCHARD_TILES[plot][0], ORCHARD_TILES[plot][1]) == tile: return plot
	return plot_id(tile)

## 果树位编号在哪一格；认不得（或者是默认果树位那格却写成格编号）为 (-1, -1)。
static func fruit_tile(plot: String) -> Vector2i:
	if ORCHARD_TILES.has(plot): return Vector2i(ORCHARD_TILES[plot][0], ORCHARD_TILES[plot][1])
	var tile := tile_from_id(plot)
	return tile if tile.x >= 0 and fruit_plot_at(tile) == plot else Vector2i(-1, -1)

static func valid_fruit_plot(plot: String) -> bool:
	return fruit_tile(plot).x >= 0

## 能种树的地（只看地，上面有没有东西由会话另查）：农场能耕的软地面和六个默认果树位；温室占地、畜栏、出货箱这类摆摊位不行。
## 星露谷：果树、野树种子都种在农场的空地上（野树种子在野外种在能耕的地上，我们野外照旧种回砍光的树坑）。
static func tree_ground(tile: Vector2i) -> bool:
	if fruit_plot_at(tile) != plot_id(tile): return true
	if not terrain_cultivable(tile) or GREENHOUSE_TILES.has_point(tile) or PEN.has_point(tile): return false
	for id in SITES:
		if SITES[id].area == "farm" and Vector2i((Vector2(SITES[id].position[0], SITES[id].position[1]) / TILE).floor()) == tile: return false
	return true

static func pen_rect() -> Rect2:
	return Rect2(Vector2(PEN.position) * TILE, Vector2(PEN.size) * TILE)

static func near_pen(pos: Vector2) -> bool:
	return pen_rect().grow(REACH * 0.6).has_point(pos)

static func reserved(tile: Vector2i) -> bool:
	if PEN.has_point(tile): return true
	for id in SITES:
		if SITES[id].area == "farm" and Vector2i((Vector2(SITES[id].position[0], SITES[id].position[1]) / TILE).floor()) == tile: return true
	for plot in ORCHARD_TILES:
		if Vector2i(ORCHARD_TILES[plot][0], ORCHARD_TILES[plot][1]) == tile: return true
	return false

## 捕虫点摆在哪（2026-11-07 起停用的 10 个搬到新图，见 CAPTURE_PLACES）。
static func capture_spot(id: String) -> Vector2:
	return _daily("capture", id, capture_area(id), capture_home_spot(id))

## 捕虫点原来摆的位置（不随日子变；测试放回旧障碍物时让开它）。
static func capture_home_spot(id: String) -> Vector2:
	var spot = CAPTURE_PLACES.get(id, CAPTURE_SPOTS.get(id, CAPTURE_SPOTS_V4.get(id, ["", -1000, -1000])))
	return Vector2(spot[1], spot[2])

## 2026-11-05 农场以外的地图删了，那些地图上的点退役；2026-11-07 搬到新图后又能用了。第 4 版新加的点不退役。
static func capture_retired(id: String) -> bool:
	return CAPTURE_SPOTS.has(id) and capture_area(id) != "farm" and not CAPTURE_PLACES.has(id)

static func capture_area(id: String) -> String:
	return str(CAPTURE_PLACES.get(id, CAPTURE_SPOTS.get(id, CAPTURE_SPOTS_V4.get(id, [""])))[0])

## 存档里捕虫配置用的栖息地和坐标（生态 v2、v3 定下的，不跟着搬家变；v4 新加的点就是登记的位置）。
static func capture_habitat_spot(id: String) -> Vector2:
	var spot = CAPTURE_SPOTS.get(id, CAPTURE_SPOTS_V4.get(id, ["", -1000, -1000]))
	return Vector2(spot[1], spot[2])

static func capture_habitat(id: String) -> String:
	return str(CAPTURE_SPOTS.get(id, CAPTURE_SPOTS_V4.get(id, [""]))[0])

## 全部捕虫点编号（旧 16 个加第 4 版的）。
static func capture_ids() -> Array:
	return CAPTURE_SPOTS.keys() + CAPTURE_SPOTS_V4.keys()

## 没有野树的图上的落叶堆今天在哪（编号见 LEAF_SPOTS）。
static func leaf_spot(id: String) -> Vector2:
	var spot = LEAF_SPOTS.get(id, ["", -1000, -1000])
	return _daily("leaves", id, str(spot[0]), Vector2(spot[1], spot[2]))

static func forage_spot(id: String) -> Vector2:
	var spot = FORAGE_SPOTS.get(id, ["", -1000, -1000])
	return _daily("forage", id, forage_area(id), Vector2(spot[1], spot[2]))


## 每天随机刷新的点位（用户 2026-11-08，DailySpots）：会话每次算到今天时把存档种子和日子告诉这里，
## 捕虫点、野菜、小石块、草丛、积水的位置都按这一天挑；地图不是图块版、挑不到格子时用原来的位置。
static var spot_seed := 0
static var spot_day := 1
static var _groups := {}
static func daily_context(seed_value: int, day: int) -> void:
	spot_seed = seed_value
	spot_day = maxi(1, day)

static func _daily(kind: String, id: String, area: String, fallback: Vector2) -> Vector2:
	if area == "" or not TileMaps.has(area): return fallback
	var at = DailySpots.layout(area, daily_groups(area), spot_seed, spot_day, _avoid_for(area)).get(kind + "|" + id)
	return at if at is Vector2 else fallback

## 一张图上每天要摆的点：{种类: [编号…]}。
static func daily_groups(area: String) -> Dictionary:
	if _groups.has(area): return _groups[area]
	var g := {"capture": [], "forage": [], "bush": [], "stone": [], "puddle": [], "leaves": []}
	for id in capture_ids():
		if capture_area(id) == area and not capture_retired(id): g.capture.append(id)
	for id in LEAF_SPOTS:
		if str(LEAF_SPOTS[id][0]) == area: g.leaves.append(id)
	for id in FORAGE_SPOTS:
		if forage_area(id) == area: g.forage.append(id)
	for id in BUSH_SPOTS:
		if bush_area(id) == area: g.bush.append(id)
	for id in STONE_SPOTS:
		if stone_area(id) == area: g.stone.append(id)
	for id in PUDDLE_SPOTS:
		if puddle_area(id) == area: g.puddle.append(id)
	for k in g: g[k].sort()
	_groups[area] = g
	return g

## 测试换了点位表以后（tests/clear_farm/legacy_world.gd）清掉按图缓存的分组和当天位置。
static func reset_daily_cache() -> void:
	_groups.clear()
	_avoid.clear()
	_avoid_area.clear()
	DailySpots.clear_cache()

## 每天随机的点不出的格：农场上的障碍物格，和固定互动点（惊蛰宫遗址、遗址告示、线索点、店和出货箱、订单板）三格以内——
## 按 E 时捉虫点排在遗址前面，刷在跟前会把 E 抢走；摆在店门口、告示跟前也难看。
static var _avoid_area := {}
static func _avoid_for(area: String) -> Dictionary:
	var objs := _object_tiles() if area == MAP else {}
	var key := "%s|%d" % [area, objs.size()]
	if _avoid_area.has(key): return _avoid_area[key]
	var out := objs.duplicate()
	var sites := []
	if str(TEMPLE_SITE.area) == area: sites.append(Vector2(TEMPLE_SITE.position[0], TEMPLE_SITE.position[1]))
	if str(ORDER_BOARD.area) == area: sites.append(Vector2(ORDER_BOARD.position[0], ORDER_BOARD.position[1]))
	for id in SITES:
		if str(SITES[id].get("area", "")) == area: sites.append(Vector2(SITES[id].position[0], SITES[id].position[1]))
	# 家门、邮筒、宠物窝、水井旁边按互动键各有用处（2026-11-11），随机点不刷在旁边抢键。
	if area == MAP:
		sites.append(HOME_DOOR)
		for point in ["邮筒", "宠物窝", "水井"]:
			if farm_point(point).x > -1000.0: sites.append(farm_point(point))
	if area == MainStory.RUIN_AREA:
		for id in MainStory.RUINS: sites.append(MainStory.board_at(id))
	for id in MainStory.LORE:
		if str(MainStory.LORE[id].get("area", "")) == area: sites.append(MainStory.lore_at(id))
	for p: Vector2 in sites:
		var c := Vector2i((p / TILE).floor())
		for dy in range(-3, 4):
			for dx in range(-3, 4): out[c + Vector2i(dx, dy)] = true
	_avoid_area[key] = out
	return out

## 农场上摆着障碍物的格子（正式农场开局没有；测试的旧世界会放回旧障碍物）：每天随机的点不出在这些格上。
static var _avoid := {}
static func _object_tiles() -> Dictionary:
	_populate()
	if _avoid.size() != _objects.size():
		_avoid.clear()
		for tile in _objects: _avoid[tile] = true
	return _avoid

static func forage_area(id: String) -> String:
	return str(FORAGE_SPOTS.get(id, [""])[0])


static func near_temple(pos: Vector2) -> bool:
	return pos.distance_to(Vector2(TEMPLE_SITE.position[0], TEMPLE_SITE.position[1])) <= float(TEMPLE_SITE.reach)
