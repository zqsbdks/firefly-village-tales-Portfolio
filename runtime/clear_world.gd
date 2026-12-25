extends RefCounted
## Independent areas around the farm, switched at edge exits (Stardew-style screens).
## 2026-11-05: only the farm and the player's home remain; the other maps were deleted and will be rebuilt as tile maps.
## 2026-11-06 起世界是正式地图的色块灰盒：正式农场（farm）和村子三张（shop_street 流萤商店街、sakurazaka 樱坂、furinkoji 风铃巷），
## 走地图边上的出口来回（见 tile_maps.gd）；之前的测试村中心（village_center_c）和测试农场退出世界。同日其余 18 张也接进来，22 张齐了。
## area ids and exit ids are what the session and saves rely on.
const ClearMap = preload("clear_farm_map.gd")
const TileMaps = preload("tile_maps.gd")
const ItemNames = preload("item_names.gd")
const HomeLayout = preload("home_layout.gd")
const FARM = "farm"
## 2026-11-05 用户要求农场和自己家以外的地图全部删掉（以后用图块版重做），原来的商店街、森林等 22 张地图和它们的出入口、布局文件都已删除；
## 店、早市、告示板、村民、节日、惊蛰宫修复临时放在农场边上（见 clear_farm_map.gd）。
## 户外图的 tags（2026-11-15）：这张图是什么地方，画面上的小动静按标签放东西（map_tags()；tools/art/map_format/map_ambience.gd 的麻雀、海鸥），
## 加新图写上标签就行，不用改放东西的规则。词：village 村子（成片人家）、shops 商店街、farm 农场、fields 田野（成片的田、菜园、药草田）、
## ranch 牧场、coast 海边、harbor 渔港、beach 沙滩、forest 林子（森林、竹林）、mountain 山、slope 坡、lake 湖、wetland 湿地、gorge 峡谷、
## shrine 神社、onsen 温泉、path 过渡的路、cave 地下洞（另外室内自动带 indoor、标了 roof 的自动带 cave）。不进存档指纹（指纹只取地图编号）。
## 汤屋换浴巾（2026-11-16 用户：“怎么是穿着衣服下去的，然后变成了浴巾？”“跟星露谷一样，走进更衣室，屏幕一黑，出来已经换好了”）：
## 大堂和浴池之间那道门就是更衣室（男女各一间，进门照平时换图黑一下）。换装只看人在门的哪一侧，不靠计时：
## 在浴池一侧（BATH_ROOMS）裹浴巾，出了这道门就是平时的衣服；存读档、睡觉、被传送都按所在的图算，裹着浴巾出不了汤屋。
## 主角和村民同一条规则（会话 view 的 outfit、live_characters 每人的 outfit）；画面按它换成 walk_towel 走路图。
const BATH_ROOMS := ["room_onsen_men", "room_onsen_women"]
const BATH_OUTFIT := "towel"
static func outfit_in(area: String) -> String:
	return BATH_OUTFIT if area in BATH_ROOMS else ""


const AREAS = {
	# 农场（2026-11-06 换成正式农场灰盒 tools/art/farm_formal/farm_formal_graybox.tscn，96×80）：能走、能耕、水由 clear_farm_map.gd 读地图。
	"farm": {"name": "农场与田野", "tile": true, "tags": ["farm", "fields"]},
	# 村子三张（2026-11-06 换掉商店街 C 测试图，先是色块灰盒）：大小、挡路、水、门和出口都从地图场景读（tile_maps.gd）。
	# 22 张图按世界地图规划走地图边上的出口互通。
	"shop_street": {"name": "流萤商店街", "tile": true, "tags": ["village", "shops"]},
	"sakurazaka": {"name": "樱坂", "tile": true, "tags": ["village"]},
	"furinkoji": {"name": "风铃巷", "tile": true, "tags": ["village"]},
	# 其余 18 张（2026-11-06 同日接进来）。千年杉林、芦花栈道、天镜湖、落星山、青叶峡、伏流洞要先清开 GATES 里的关卡才进得去（2026-11-07 起算风物志足迹）。
	"tadokoro_ranch": {"name": "田所牧场", "tile": true, "tags": ["ranch", "fields"]},
	"cicada_forest": {"name": "蝉时雨森林", "tile": true, "tags": ["forest"]},
	"shiomi_harbor": {"name": "汐见港", "tile": true, "tags": ["coast", "harbor"]},
	"shionone_beach": {"name": "潮音滩", "tile": true, "tags": ["coast", "beach"]},
	"misake": {"name": "御岳", "tile": true, "tags": ["shrine", "mountain"]},
	"hinata_slope": {"name": "日向坡", "tile": true, "tags": ["fields", "slope"]},  # 三枝家，药草坡、果林成片
	"bamboo_grove": {"name": "月影竹林", "tile": true, "tags": ["forest", "lake"]},
	"cloud_onsen": {"name": "云隐温泉", "tile": true, "tags": ["onsen", "mountain"]},
	"bus_stop": {"name": "终点站", "tile": true, "tags": ["path"]},
	"sea_slope": {"name": "潮风坂", "tile": true, "tags": ["coast", "path"]},
	"jizo_path": {"name": "地藏小路", "tile": true, "tags": ["path"]},
	"kyokyoku_trail": {"name": "九曲山道", "tile": true, "tags": ["path", "mountain"]},
	"reed_boardwalk": {"name": "芦花栈道", "tile": true, "tags": ["path", "wetland"]},
	"cedar_forest": {"name": "千年杉林", "tile": true, "tags": ["forest"]},
	"mirror_lake": {"name": "天镜湖", "tile": true, "tags": ["lake"]},
	"star_crater": {"name": "落星山·星见湖", "tile": true, "tags": ["lake", "mountain"]},
	"aoba_gorge": {"name": "青叶峡", "tile": true, "tags": ["gorge", "mountain"]},
	# 伏流洞是地下洞（2026-11-11）：算户外（风物志足迹、捕虫、陷阱照户外），但头顶有岩顶，不下雨不起雾、冰雹不伤人、没有大风（roof，见 sheltered()）。
	# 洞里不分昼夜、不换季（2026-11-15 地图检查 地图-02、09）：ambient 是固定的洞里色调（farm.gd 的 _area_tint），seasonless 让换季跳过这张图。
	"underground_stream": {"name": "伏流洞", "tile": true, "roof": true, "tags": ["cave"], "ambient": "c8cde0", "seasonless": true},
	# 村民住家、店铺、学校等的色块室内（2026-11-07）：从外面的门按 E 进，门口一格出门；不算风物志足迹，不受天气。
	"room_grocery": {"name": "松原杂货店", "tile": true, "interior": true},
	"room_bug_shop": {"name": "斗虫用品店", "tile": true, "interior": true},
	"room_restaurant": {"name": "花井餐馆", "tile": true, "interior": true},
	"room_takahashi": {"name": "高桥家", "tile": true, "interior": true},
	"room_smithy": {"name": "黑川铁匠铺", "tile": true, "interior": true},
	"room_repair": {"name": "维修铺", "tile": true, "interior": true},
	"room_repair_2f": {"name": "维修铺·二楼", "tile": true, "interior": true},
	"room_hall": {"name": "集会所", "tile": true, "interior": true},
	"room_carpenter": {"name": "森田木工坊", "tile": true, "interior": true},
	"room_school": {"name": "樱坂小学校", "tile": true, "interior": true},
	"room_school_2f": {"name": "樱坂小学校·二楼", "tile": true, "interior": true},
	"room_kashiwagi": {"name": "柏木家", "tile": true, "interior": true},
	"room_clinic": {"name": "诊所", "tile": true, "interior": true},
	"room_research": {"name": "研究住处", "tile": true, "interior": true},
	"room_research_2f": {"name": "研究住处·二楼", "tile": true, "interior": true},
	"room_office": {"name": "村务所", "tile": true, "interior": true},
	"room_office_2f": {"name": "村务所·二楼", "tile": true, "interior": true},
	"room_mayor": {"name": "村长家", "tile": true, "interior": true},
	"room_post": {"name": "邮务站", "tile": true, "interior": true},
	# 云隐温泉汤屋（2026-11-12）：大堂、男汤、女汤
	"room_onsen_bath": {"name": "汤屋", "tile": true, "interior": true},
	"room_onsen_men": {"name": "汤屋·男汤", "tile": true, "interior": true},
	"room_onsen_women": {"name": "汤屋·女汤", "tile": true, "interior": true},
	# 更衣室（2026-11-16 用户定，照星露谷）：大堂 → 更衣室 → 浴场，必经；换图时黑一下，出来就换好了（换装逻辑在界面）
	"room_onsen_men_change": {"name": "汤屋·男更衣室", "tile": true, "interior": true},
	"room_onsen_women_change": {"name": "汤屋·女更衣室", "tile": true, "interior": true},
	# 流萤村博物馆（2026-11-13，外观在商店街广场西南；系统归虫子会话）
	"museum_1f": {"name": "流萤村博物馆 一楼", "tile": true, "interior": true},
	"museum_2f": {"name": "流萤村博物馆 二楼", "tile": true, "interior": true},
	"museum_aquarium": {"name": "流萤村博物馆 水族馆", "tile": true, "interior": true},  # 2026-11-16 参观式展区，从鱼厅进
	# 斗虫塔（2026-11-13，外观在商店街；一层一张图，系统归斗虫会话）
	"bug_tower_1f": {"name": "斗虫塔·一楼大厅", "tile": true, "interior": true},
	"bug_tower_2f": {"name": "斗虫塔·2 层木板间", "tile": true, "interior": true},
	"bug_tower_3f": {"name": "斗虫塔·3 层木板间", "tile": true, "interior": true},
	"bug_tower_4f": {"name": "斗虫塔·4 层木板间", "tile": true, "interior": true},
	"bug_tower_5f": {"name": "斗虫塔·5 层漆间", "tile": true, "interior": true},
	"bug_tower_6f": {"name": "斗虫塔·6 层漆间", "tile": true, "interior": true},
	"bug_tower_7f": {"name": "斗虫塔·7 层漆间", "tile": true, "interior": true},
	"bug_tower_8f": {"name": "斗虫塔·8 层石庭间", "tile": true, "interior": true},
	"bug_tower_9f": {"name": "斗虫塔·9 层石庭间", "tile": true, "interior": true},
	"bug_tower_10f": {"name": "斗虫塔·10 层名人战", "tile": true, "interior": true},
	"room_shared": {"name": "青年合租屋", "tile": true, "interior": true},
	"room_kuno": {"name": "久野家", "tile": true, "interior": true},
	"room_katayama": {"name": "片山家", "tile": true, "interior": true},
	"room_nomura": {"name": "野村家", "tile": true, "interior": true},
	"room_dyework": {"name": "织部染织工坊", "tile": true, "interior": true},
	"room_saegusa": {"name": "三枝家", "tile": true, "interior": true},
	"room_shrine_office": {"name": "社务所", "tile": true, "interior": true},
	"room_asakura": {"name": "朝仓家", "tile": true, "interior": true},
	"room_kuze": {"name": "神官住处", "tile": true, "interior": true},
	"room_hamano": {"name": "滨野家", "tile": true, "interior": true},
	"room_boat": {"name": "修船屋", "tile": true, "interior": true},
	"room_ranch": {"name": "牧场主屋", "tile": true, "interior": true},
	"room_forester": {"name": "护林员小屋", "tile": true, "interior": true},
	# 二楼、阁楼（2026-11-09 新格局，从一楼楼梯口上去）
	"room_asakura_2f": {"name": "朝仓家·二楼", "tile": true, "interior": true},
	"room_clinic_2f": {"name": "诊所·二楼", "tile": true, "interior": true},
	"room_dyework_2f": {"name": "织部染织工坊·二楼", "tile": true, "interior": true},
	"room_grocery_2f": {"name": "松原杂货店·二楼", "tile": true, "interior": true},
	"room_kashiwagi_2f": {"name": "柏木家·二楼", "tile": true, "interior": true},
	"room_nomura_2f": {"name": "野村家·二楼", "tile": true, "interior": true},
	"room_ranch_2f": {"name": "牧场主屋·二楼", "tile": true, "interior": true},
	"room_restaurant_2f": {"name": "花井餐馆·二楼", "tile": true, "interior": true},
	"room_shared_2f": {"name": "青年合租屋·二楼", "tile": true, "interior": true},
	"room_smithy_2f": {"name": "黑川铁匠铺·二楼", "tile": true, "interior": true},
	"room_takahashi_2f": {"name": "高桥家·二楼", "tile": true, "interior": true},
	# 2026-11-23 补做室内：风铃巷两栋空屋
	"room_vacant_tailor": {"name": "风铃巷空屋（裁缝）", "tile": true, "interior": true},
	"room_vacant_book": {"name": "风铃巷空屋（修书）", "tile": true, "interior": true},
	"room_vacant_book_2f": {"name": "风铃巷空屋（修书）·二楼", "tile": true, "interior": true},
	"room_vacant_puppet": {"name": "汐见港空屋（木偶艺人）", "tile": true, "interior": true},
	"room_fruit_store": {"name": "日向坡果仓", "tile": true, "interior": true},
	"room_ranch_barn": {"name": "田所牧场大畜舍", "tile": true, "interior": true},
	"room_hay_shed": {"name": "田所牧场干草棚", "tile": true, "interior": true},
	# 自己家（用户 2026-11-02，室内，色块占位）：从家门口菜单进屋，走到门口回农场；不算足迹篇，不受冰雹大风。
	"home": {"name": "自己家", "interior": true, "size": [320, 224], "bounds": [16, 32, 288, 176], "ground": "c8a878", "buildings": []},
	# 升级与修复建筑的室内（2026-11-09，用户确认格局：art_work/upgrade_interiors_20261109/README.md）。
	# 自己家 3 级的二楼（同自己家，色块；格局在 config/home_layouts.json，从起居室西北角的楼梯上下）。
	"home_2f": {"name": "自己家二楼", "interior": true, "size": [448, 224], "bounds": [16, 32, 416, 176], "ground": "c8a878", "buildings": []},
	# 温室（修好后从农场的温室门进）、牧棚（畜栏旁按 E 进，扩建后换大的那张）、惊蛰宫三殿（修好后在修复木牌前按 E 进）：
	# 图块版室内，布局 tools/art/map_grid/maps_upgrade_rooms.py。温室屋里的格子坐标和农场一样，苗床就是农场温室占地里的那 48 格。
	"greenhouse": {"name": "温室", "tile": true, "interior": true},
	"barn": {"name": "牧棚", "tile": true, "interior": true},
	"barn_big": {"name": "牧棚", "tile": true, "interior": true},
	"temple_haiden": {"name": "惊蛰宫拜殿", "tile": true, "interior": true},
	"temple_honden": {"name": "惊蛰宫本殿", "tile": true, "interior": true},
	"temple_treasury": {"name": "惊蛰宫宝物殿", "tile": true, "interior": true},
}
## 牧棚的两张室内（扩建前、扩建后）。
const BARNS := ["barn", "barn_big"]
## 惊蛰宫修好后能进去的三殿：修复编号 → 室内。修好前是废墟，进不去。
const HALLS := {"ruin_03": "temple_haiden", "ruin_04": "temple_honden", "ruin_08": "temple_treasury"}
## 三殿出门落在御岳哪里（御岳地图上没有这几个点，站在各殿修复木牌下面一格；格子坐标）。
const EXTRA_POINTS := {"misake": {"惊蛰宫拜殿前": [101.5, 36.5], "惊蛰宫本殿前": [99.5, 27.5], "惊蛰宫宝物殿前": [80.5, 26.5]}}
## 挡住 6 张图的关卡（2026-11-07）：倒木、落石、断桥在地图上是挡路格（cells 是格子矩形 [x, y, 宽, 高]，只列画成“坎”的格），
## 石门在灰盒里是出口（exit_to：没打开时走不进去）。走到跟前按 E 清开，清开后 opens 里的图算打通：挡路格能走、出口能进，
## 去这些图的村民日程、天镜湖的钓鱼大会跟着生效（会话的 unlocked）。
## 打通的条件（2026-11-09 定了正式的，开发定（用户 2026-11-09 授权），照世界地图规划原定的做法；原来交 1 个木头石头的占位不要了）：
## 倒木要铜斧以上（tool、level：哪件工具、至少几级）；落石要铜镐以上；断桥交材料和钱修好，数量照档案 §19 原来修桥的
## （木材 150、石头 100、铁矿石 10、5000G）；石门要先修好惊蛰宫宝物殿（region，主线里在那儿拿到“刻着水纹的石钥匙”）。
## 要交的东西（needs）在 config/story_rules.json 的 world_gates.GATE_NEEDS（2026-11-15 规则表统一第二轮，写物品编号），读进来放回各关卡的 needs。
const RuleTables = preload("rule_tables.gd")
const GATE_DEFS = {
	"cedar_log": {"name": "倒木", "area": "cicada_forest", "cells": [[116, 36, 1, 10], [117, 37, 1, 9]], "opens": ["cedar_forest", "reed_boardwalk", "mirror_lake"], "tool": "axe", "level": 1, "plan": "一棵倒下的老杉树横在路上，要铜斧以上的斧头才砍得动"},
	"crater_rocks": {"name": "落石", "area": "kyokyoku_trail", "cells": [[37, 3, 6, 2]], "opens": ["star_crater"], "tool": "pickaxe", "level": 1, "plan": "山上滚下来的大石头堵住了山道，要铜镐以上的镐子才敲得开"},
	"aoba_bridge": {"name": "断桥", "area": "misake", "cells": [[6, 37, 2, 2]], "opens": ["aoba_gorge"], "money": 5000, "plan": "过峡谷的旧桥断了，备齐木材、石头、铁矿石和工钱就能修好"},
	"stream_door": {"name": "石门", "area": "aoba_gorge", "cells": [[25, 7, 3, 1]], "exit_to": "underground_stream", "opens": ["underground_stream"], "region": "ruin_08", "plan": "一扇很旧的石门，门上的锁孔刻着水纹"},
}
static var GATES: Dictionary = _with_needs()
static func _with_needs() -> Dictionary:
	var out: Dictionary = GATE_DEFS.duplicate(true)
	var needs: Dictionary = RuleTables.story().get("world_gates", {}).get("GATE_NEEDS", {})
	for id in needs:
		if out.has(id): out[id]["needs"] = RuleTables.whole(needs[id])
	return out
const GATE_REACH := 28.0
const TOOL_NAMES := {"axe": "斧头", "pickaxe": "镐子"}

## 清开这个关卡要交的钱和东西：{"money": 金额, "items": {编号: 数量}}（不用交的为 0 和空）。
static func gate_cost(id: String) -> Dictionary:
	var g: Dictionary = GATES.get(id, {})
	return {"money": int(g.get("money", 0)), "items": ItemNames.pick(g.get("needs", {}))}

## 天镜湖的旧船（2026-11-07，世界地图规划：湖心岛要坐船去，码头边泊着一条旧船，收集材料请汐见港修船屋的浦田岩男修好）。
## 码头在栈桥尽头，岛上的小码头在岛南岸（格坐标；2026-11-09 浅水不能走，岛上那头从岸边浅水挪到岸上一格）。修船要的东西（2026-11-09，开发定（用户 2026-11-09 授权））：换船底的木板 30、
## 钉子 20、上漆防水的生漆 2，外加浦田岩男的工钱 1500G；旧物品表没有钉子、生漆，用钢钉和塞缝的麻绳。要交的东西在 config/story_rules.json 的 world_gates.BOAT_NEEDS（写编号）。
static var BOAT: Dictionary = {"area": "mirror_lake", "dock": [75, 66], "island": [66, 44], "keeper": "npc.urata_iwao", "needs": RuleTables.whole(RuleTables.story().get("world_gates", {}).get("BOAT_NEEDS", [])), "money": 1500, "plan": "船底漏了，要换木板、钉牢、上漆"}
const BOAT_REACH = 28.0

## 修旧船要交的钱和东西：{"money": 金额, "items": {编号: 数量}}。
static func boat_cost() -> Dictionary:
	return {"money": int(BOAT.get("money", 0)), "items": ItemNames.pick(BOAT.needs)}

static func boat_at(end: String) -> Vector2:
	var c: Array = BOAT[end]
	return Vector2((float(c[0]) + 0.5) * 16.0, (float(c[1]) + 0.5) * 16.0)


## 站在哪头的码头（"dock" 是湖边栈桥，"island" 是湖心岛；都不是为 ""）。
static func boat_end(area: String, pos: Vector2) -> String:
	if area != str(BOAT.area): return ""
	for end in ["dock", "island"]:
		if pos.distance_to(boat_at(end)) <= BOAT_REACH: return end
	return ""

## 这一点在不在某个关卡的格子里（opened 只看已清开的；不给就看全部），在就给关卡编号。
static func gate_at(area: String, pos: Vector2, opened: Variant = null) -> String:
	var cell := Vector2i((pos / 16.0).floor())
	for id in GATES:
		var g: Dictionary = GATES[id]
		if g.area != area or (opened is Array and not id in opened): continue
		for r in g.cells:
			if Rect2i(r[0], r[1], r[2], r[3]).has_point(cell): return id
	return ""

## 站在 pos 够得着的关卡（离挡路格不到 GATE_REACH），没有为 ""。
static func gate_near(area: String, pos: Vector2) -> String:
	for id in GATES:
		var g: Dictionary = GATES[id]
		if g.area != area: continue
		for r in g.cells:
			if Rect2(Vector2(r[0], r[1]) * 16.0, Vector2(r[2], r[3]) * 16.0).grow(GATE_REACH).has_point(pos): return id
	return ""

## 去这张图要先清开的关卡（不用为 ""）。
static func gate_for(area: String) -> String:
	for id in GATES:
		if area in GATES[id].opens: return id
	return ""

## 清开的关卡打通了哪些图。
static func unlocked_maps(opened: Array) -> Array:
	var out := []
	for id in opened:
		if GATES.has(id): out.append_array(GATES[id].opens)
	return out

# Each exit: trigger rect in its area, destination area and arrival point there.
const EXITS = {
	"home_to_farm": {"area": "home", "rect": [144, 208, 32, 16], "to": "farm", "arrive": [744, 288]},
	# 自己家的门、楼梯按房子等级在 HomeLayout 里（2026-11-09）：这里的 rect、arrive 只是 0 级的样子，用 exit_rect()、exit_arrive() 取。
	"home_up": {"area": "home", "rect": [0, 0, 0, 0], "to": "home_2f", "arrive": [56, 168]},
	"home_down": {"area": "home_2f", "rect": [16, 144, 32, 32], "to": "home", "arrive": [56, 216]},
}

## 图块版地图的门和出口指向的不是图块版地图时（target_map 写的是中文图名），对到正式世界的区域和到达位置。
## 农场、商店街都是图块版地图，它们之间走触发点；自己家还是色块占位的室内，农场门口的“门”对到这里。
## 村民的屋子（2026-11-07）：外面的门写的是“room_<房子名>”，对到室内的编号。
const TILE_TARGETS = {"农场": "farm", "farm_formal": "farm", "自己家": "home",
	"room_杂货店": "room_grocery", "room_斗虫用品店": "room_bug_shop", "room_餐馆": "room_restaurant", "room_高桥家": "room_takahashi", "room_铁匠铺": "room_smithy", "room_维修铺": "room_repair", "room_集会所": "room_hall", "room_木工坊": "room_carpenter", "room_小学校": "room_school", "room_柏木家": "room_kashiwagi", "room_诊所": "room_clinic", "room_研究住处": "room_research", "room_村务所": "room_office", "room_村长家": "room_mayor", "room_邮务站": "room_post", "room_青年合租屋": "room_shared", "room_久野家": "room_kuno", "room_片山家": "room_katayama", "room_野村家": "room_nomura", "room_织部染织工坊": "room_dyework", "room_三枝家": "room_saegusa", "room_社务所": "room_shrine_office", "room_朝仓家": "room_asakura", "room_神官住处": "room_kuze", "room_滨野家": "room_hamano", "room_修船屋": "room_boat", "room_牧场主屋": "room_ranch", "room_护林员小屋": "room_forester", "room_汤屋": "room_onsen_bath", "room_裁缝空屋": "room_vacant_tailor", "room_修书空屋": "room_vacant_book", "room_空屋": "room_vacant_puppet", "room_果仓": "room_fruit_store", "room_大畜舍": "room_ranch_barn", "room_干草棚": "room_hay_shed"}
const ARRIVALS = {"home": {"进门": [160, 190]}}
## 自己家墙上的电视（用户 2026-11-08：天气预报改成在家看电视，档案 §1）：画在墙上，站到它下面按 E 看今天和明天的天气。
## 2 级起挂在起居室北边的隔墙上（home_tv()）；HOME_TV 是 0、1 级的位置。
const HOME_TV := Rect2(216, 8, 32, 20)
static func home_tv() -> Rect2:
	return HomeLayout.tv(home_level)
const HOME_TV_REACH := HomeLayout.TV_REACH

# 农场以外的钓场：钓场编号 -> [地图, 该地图“water”里的第几块]（测试摆人用）。2026-11-05 别的地图都删了，暂时没有。
const FISHING_WATERS = {}

## 钓鱼（用户 2026-11-03）：面前是水就能钓。2026-11-09 改成按水域分（开发定，鱼见 fishing_ecology_catalog.gd）：
## 池塘 pond、河 river、湖 lake、海 sea、溪流 stream、温泉 hotspring、地下河 underground；"*" 是这张图其余的水。
## 农场的河是河、池塘是池塘；村里三张图的水是泉川（河）；渔港和海边坡道除了海都是泉川；田所牧场、日向坡、千年杉林的是池塘；
## 蝉时雨森林、御岳、青叶峡是溪流；竹林小湖、芦花栈道、天镜湖、落星山的星见湖是湖；伏流洞是地下河；云隐温泉能钓温泉鱼。
const FISHING_POOLS = {
	"farm": {"river": "river", "*": "pond"},
	"shop_street": {"*": "river"},
	"sakurazaka": {"*": "river"},
	"furinkoji": {"*": "river"},
	"shiomi_harbor": {"sea": "sea", "*": "river"},
	"sea_slope": {"sea": "sea", "*": "river"},
	"shionone_beach": {"*": "sea"},
	"misake": {"*": "stream"},
	"tadokoro_ranch": {"*": "pond"},
	"cicada_forest": {"*": "stream"},
	"bamboo_grove": {"*": "lake"},
	"reed_boardwalk": {"*": "lake"},
	"mirror_lake": {"*": "lake"},
	"star_crater": {"*": "lake"},
	"cedar_forest": {"*": "pond"},
	"aoba_gorge": {"*": "stream"},
	"underground_stream": {"*": "underground"},
	"hinata_slope": {"*": "pond"},
	"cloud_onsen": {"*": "hotspring"},
}

## 自己家按房子等级变大（档案 §12“房间变大”；格局 2026-11-09 用户确认，见 home_layout.gd）：0 级 20×14、1 级 30×14、2/3 级 30×24、3 级加二楼。
## 会话建域、出视图、升级后调 set_home_level；能走、门、楼梯、摆家具的范围都跟着 HomeLayout 走，spec("home") 的大小、地板范围同步。
const HOME_LEVELS := 4
static var home_level := 0
static var _home_specs := {}
static func set_home_level(level: int) -> void:
	home_level = clampi(level, 0, HOME_LEVELS - 1)

## 区域定义；没有这张图为空。
static func spec(area: String) -> Dictionary:
	if area in ["home", HomeLayout.UPSTAIRS]:
		var key := "%s|%d" % [area, home_level]
		if not _home_specs.has(key):
			var d: Dictionary = AREAS[area].duplicate(true)
			var tiles := HomeLayout.size(home_level, area)
			if tiles.x > 0:
				d.size = [tiles.x * 16, tiles.y * 16]; d.bounds = [16, 32, (tiles.x - 2) * 16, (tiles.y - 3) * 16]
			_home_specs[key] = d
		return _home_specs[key]
	return AREAS.get(area, {})

## 地图标签（见 AREAS 上面的说明）：登记里写的 tags，室内补 indoor、标了 roof 的补 cave；没登记的图为空。
static func map_tags(area: String) -> Array:
	var s := spec(area)
	var out: Array = (s.get("tags", []) as Array).duplicate()
	if bool(s.get("interior", false)) and not "indoor" in out: out.append("indoor")
	if bool(s.get("roof", false)) and not "cave" in out: out.append("cave")
	return out

## 头顶有遮挡、不受天气的地方（2026-11-11）：室内，加上标了 roof 的户外图（伏流洞）。天气画面、雾、大风走路、冰雹扣血都看它；
## 风物志足迹、捕虫地名、陷阱这些照旧看 interior（伏流洞仍算户外）。
static func sheltered(area: String) -> bool:
	var s := spec(area)
	return bool(s.get("interior", false)) or bool(s.get("roof", false))

## 这一点是哪种水（sea 海、lake 湖、river 河、pond 池塘），不是水为 ""。农场看河段与池塘画面，其余看布局的逐格水面表。
static func water_kind_at(area: String, pos: Vector2) -> String:
	if area == FARM: return ClearMap.water_kind_at(pos)
	if TileMaps.has(area): return TileMaps.water_kind_at(area, pos)
	if not spec(area).has("layout"): return ""
	var cells: Dictionary = layout(area).get("water_cells", {})
	var rows: Array = cells.get("rows", [])
	var tile := Vector2i((pos / 16.0).floor())
	if tile.y < 0 or tile.y >= rows.size() or tile.x < 0 or tile.x >= str(rows[tile.y]).length(): return ""
	var c := str(rows[tile.y])[tile.x]
	return "" if c == "." else str(cells.get("legend", {}).get(c, ""))

## 这一点是不是桥面、码头：图块版地图上水上能走的格（桥下、码头下的格子水种照算，钓场分鱼不变）。
## 浮漂不落在上面、水面涟漪不冒在上面（2026-11-14 用户看钓鱼录像：桥面上冒波纹）。
static func deck_at(area: String, pos: Vector2) -> bool:
	return TileMaps.has(area) and TileMaps.water_kind_at(area, pos) != "" and TileMaps.walkable(area, pos)

## 钓鱼画面用哪一版水（用户 2026-11-08：在海里钓就显示海，在湖里钓就显示湖）：pond 池塘、river 河、lake 湖、sea 海、stream 溪流、onsen 温泉、cave 地下河，
## 图在 assets/minigames/fishing/water_<版>.png。按“地图＋格子水种”对，"*" 是这张图其余的水；没列的按格子水种（sea 海、river 河、pond 池塘）。
## 天镜湖、星见湖、竹林小湖按格子分是河或池塘，画面算湖；潮音滩的潮池也算海，渔港和海边坡道除了海都是泉川（算河）；
## 御岳的小溪和青叶峡算溪流；伏流洞算地下河；云隐温泉算温泉。用了 "*" 的图，海要单独写上。
const FISHING_SCENES = {
	"shionone_beach": {"*": "sea"},
	"shiomi_harbor": {"sea": "sea", "*": "river"},
	"sea_slope": {"sea": "sea", "*": "river"},
	"misake": {"river": "stream"},
	"bamboo_grove": {"*": "lake"},
	"mirror_lake": {"*": "lake"},
	"star_crater": {"*": "lake"},
	"reed_boardwalk": {"pond": "lake"},
	"aoba_gorge": {"*": "stream"},
	"underground_stream": {"*": "cave"},
	"cloud_onsen": {"*": "onsen"},
}

## 人物面前（facing 方向 14～38 单位内）第一处水的格子水种；不给朝向就看四周八个方向；没有水为 ""。
## 2026-11-15 起只给水壶补水用（会话 refill）；钓鱼按下面的 cast_target（正前方最远 3 格，能隔着矮东西抛）。
## 浅水 2026-11-09 起不能走（用户改），人只能站在岸上对着岸边一圈浅水（池塘种类）：浅水后面再往前 12、24 单位是河或海的，
## 算那片河、海（原来站进浅水里对着深水钓的那一种）。整片都是池塘的（农场池塘）照旧是池塘。
static func _water_near(area: String, pos: Vector2, facing: Vector2) -> String:
	var dirs := [facing.normalized()] if facing.length() > 0.1 else [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2(1, 1).normalized(), Vector2(-1, 1).normalized(), Vector2(1, -1).normalized(), Vector2(-1, -1).normalized()]
	for dir in dirs:
		for reach in [14.0, 26.0, 38.0]:
			var kind := water_kind_at(area, pos + dir * reach)
			if kind == "pond":
				for further in [12.0, 24.0]:
					var behind := water_kind_at(area, pos + dir * (reach + further))
					if behind != "" and behind != "pond": return behind
			if kind != "": return kind
	return ""

## 抛竿（2026-11-15 主管定，照星露谷）：从人站的那格往正前方（上下左右）一格一格找水，最远 CAST_TILES 格（原来界面的
## CAST_REACH 是 48 单位，就是 3 格；原来钓场、会话核对只看到 38 单位，隔两格的够不着）。所有水边通用。
## - 找到的是第一格水面。桥面、码头（水上能走的格）不算水面，往前接着找（2026-11-14 桥上冒波纹那次定的，浮漂不落在上面）。
##   钓哪片水、画面用哪版按这一格算：岸边一圈浅水（池塘种类）后面一两格是河、海、温泉的，算那片（同原来）。
## - 中间隔着能走的格照常抛过去。隔着不能走的格：矮的（岸边石壳、钙华、硫磺沉积、木槽、灌木岩石、礁石、设施、矮栏……）能抛过去，
##   高的（CAST_TALL：林子、树、房子和门、坎石垣山崖、墙）挡住。按灰盒布局的格子名认，同地图美术 build_map_art.gd 的分法
##   （矮的东西整个底面挡路；树只挡树干、房子挡墙身，树冠、屋顶底下能走，不算在中间）；正式农场的布局只有字符，见 FARM_CAST_TALL。
##   农场开局的树（ClearMap.TREE_KINDS）立着时也算高的。没有布局的图（室内、测试图）不能走的格一律算挡住。
## - 会变的高格：野树砍倒后是树桩、长回来先是小苗（CAST_LOW_TREE_STAGES，矮的），农场开局的树砍倒留树桩，关卡的坎清开后能走——
##   这些由 opened（会话、界面给的“这格此刻矮了、通了没有”）回答，只在碰到高的格时才问（会话那边要读存档，平时不用算）。
## - 浮漂落在找到的那片水上：第一格水离人两三格就落在这一格；紧挨着人时往前多落一格（星露谷最近也抛出两格；紧挨着朝上抛，
##   浮漂会被人挡住），那一格不是水面（对岸、桥面）就落在第一格。落点在那一格正中、人正前方那条线上（不斜）。
const CAST_TILES := 3
const TILE := 16.0
const CAST_TALL := ["林子（装饰，砍不动）", "能砍的树", "装饰树", "公共建筑", "空屋（预留）", "住家", "店铺", "工坊、棚子", "门", "坎、石垣、山崖", "墙"]
## 正式农场的布局（字符见 build_map_art.gd 的 FARM_CODES）：f 林子、H 住家、G 工坊棚子、N 公共建筑、D 装饰树算高的。
const FARM_LAYOUT := "res://tools/art/farm_formal/farm_formal_layout.json"
const FARM_CAST_TALL := "fHGND"
## 野树这几段是矮的，抛竿能隔着抛过去（砍光、冒芽本来就能走）；小树 young、大树 tree 挡住。
const CAST_LOW_TREE_STAGES := ["empty", "sprout", "sapling", "stump"]
static var _cast_tall := {}

## 朝向归到上下左右（同界面 farm.gd 的 _facing4：横竖一样多时算竖的；没朝向算朝下）。
static func facing4(v: Vector2) -> Vector2:
	if v.length() < 0.1: return Vector2.DOWN
	return Vector2(signf(v.x), 0) if absf(v.x) > absf(v.y) else Vector2(0, signf(v.y))

## 这一格是不是挡住抛竿的高东西（只对不能走的格问）：{size, tall（每格 1 高）}，没有布局的图为空字典（不能走的格都算挡住）。
static func _cast_tall_grid(area: String) -> Dictionary:
	if _cast_tall.has(area): return _cast_tall[area]
	var out := {}
	var rows: Array = []
	var tall := {}
	var path := FARM_LAYOUT if area == FARM else GRID_LAYOUT_DIR + area + ".json"
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if data is Dictionary and data.get("rows") is Array:
		rows = data.rows
		if area == FARM:
			for ch in FARM_CAST_TALL: tall[ch] = true
		else:
			var codes: Dictionary = data.get("codes", {})
			for ch in codes:
				if str(codes[ch].get("name", "")) in CAST_TALL: tall[str(ch)] = true
	if not rows.is_empty():
		var w := str(rows[0]).length()
		var grid := PackedByteArray()
		grid.resize(w * rows.size())
		for y in rows.size():
			var row := str(rows[y])
			for x in mini(w, row.length()):
				if tall.has(row[x]): grid[y * w + x] = 1
		out = {"size": Vector2i(w, rows.size()), "tall": grid}
	_cast_tall[area] = out
	return out

static func cast_tall_at(area: String, cell: Vector2i) -> bool:
	var g := _cast_tall_grid(area)
	if g.is_empty(): return true
	var size: Vector2i = g.size
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y: return true
	return g.tall[cell.y * size.x + cell.x] == 1

## 这一格是水面（是水、又不是桥面码头）。
static func _cast_water(area: String, cell: Vector2i) -> bool:
	var at := (Vector2(cell) + Vector2(0.5, 0.5)) * TILE
	return water_kind_at(area, at) != "" and not deck_at(area, at)

## 站在 pos 面朝 dir（归到上下左右）抛竿（规则见上面“抛竿”一节）：返回 {cell 落点格, at 落点, first 第一格水, tiles 第一格水在第几格,
## kind 水种}；正前方抛不到水为 {}。opened(格子正中) 回答高格此刻矮了、通了没有，不给就按地图算（野树都是大树、关卡都没清开）。
static func cast_target(area: String, pos: Vector2, dir: Vector2, opened: Callable = Callable()) -> Dictionary:
	if not pos.is_finite() or dir.length() < 0.1: return {}
	var step := Vector2i(facing4(dir))
	var from := Vector2i((pos / TILE).floor())
	for k in range(1, CAST_TILES + 1):
		var cell: Vector2i = from + step * k
		var center := (Vector2(cell) + Vector2(0.5, 0.5)) * TILE
		var kind := water_kind_at(area, center)
		if kind == "":
			if walkable(area, center): continue
		elif deck_at(area, center): continue
		else:
			if kind == "pond":
				for further in [1, 2]:
					var behind := water_kind_at(area, (Vector2(cell + step * further) + Vector2(0.5, 0.5)) * TILE)
					if behind != "" and behind != "pond":
						kind = behind
						break
			var land := cell
			if k == 1 and _cast_water(area, cell + step): land = cell + step
			var mid := (Vector2(land) + Vector2(0.5, 0.5)) * TILE
			var at := Vector2(mid.x, pos.y) if step.x != 0 else Vector2(pos.x, mid.y)
			return {"cell": land, "at": at, "first": cell, "tiles": k, "kind": kind}
		# 不能走、不是水：矮的接着往前找，高的挡住
		var tall := cast_tall_at(area, cell) or (area == FARM and ClearMap.TREE_KINDS.has(ClearMap.obstacle_at(cell)))
		if tall and not (opened.is_valid() and bool(opened.call(center))): return {}
	return {}

## 正前方（facing 归到上下左右，见 cast_target）抛得到水就返回那片水的钓鱼地点；不给朝向就看下、上、左、右，取第一处。
## 没有水、或这张图的水还不能钓为 ""。opened 见 cast_target。
static func fishing_site_near(area: String, pos: Vector2, facing: Vector2 = Vector2.ZERO, opened: Callable = Callable()) -> String:
	var pools: Dictionary = FISHING_POOLS.get(area, {})
	if pools.is_empty(): return ""
	for dir in ([facing4(facing)] if facing.length() > 0.1 else [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]):
		var t := cast_target(area, pos, dir, opened)
		if not t.is_empty(): return str(pools.get(str(t.kind), pools.get("*", "")))
	return ""

## 站在 pos 往上下左右抛竿能钓的全部钓点（2026-11-11 野外检查，2026-11-15 起照抛竿只看正前方的四个方向）：界面按面朝方向挑一个，
## 会话核对挑的那个在不在里面。原来会话只取“下、上、左、右、斜”里第一处水，河海交界的岸边（汐见港 74 处、潮风坂 12 处）
## 面朝河抛竿会被当成在海边，报够不着。
static func fishing_sites_near(area: String, pos: Vector2, opened: Callable = Callable()) -> Array:
	var out := []
	if FISHING_POOLS.get(area, {}).is_empty(): return out
	for dir in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
		var site := fishing_site_near(area, pos, dir, opened)
		if site != "" and not site in out: out.append(site)
	return out

## 同一处水在钓鱼画面里显示哪一版（见 FISHING_SCENES）；正前方抛不到水为 ""。不给朝向就看下、上、左、右，取第一处。
static func fishing_scene_near(area: String, pos: Vector2, facing: Vector2 = Vector2.ZERO, opened: Callable = Callable()) -> String:
	for dir in ([facing4(facing)] if facing.length() > 0.1 else [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]):
		var t := cast_target(area, pos, dir, opened)
		if t.is_empty(): continue
		var scenes: Dictionary = FISHING_SCENES.get(area, {})
		return str(scenes.get(str(t.kind), scenes.get("*", str(t.kind))))
	return ""

## 某个钓场岸边一处能站、能钓的地方（按格子扫，取离该钓场深水范围中心最近的一处）；找不到为 (-1, -1)。测试摆人用。
## 2026-11-15 抛竿能隔着矮东西抛到 3 格外以后，先挑紧挨着这片水的格（真在岸边，水壶也够得着补水），没有再挑离水近的。
static func fishing_shore(area: String, site: String) -> Vector2:
	var span := size(area)
	var target := span / 2.0
	if FISHING_WATERS.has(site) and FISHING_WATERS[site][0] == area: target = _rect(AREAS[area].water[FISHING_WATERS[site][1]]).get_center()
	var pools: Dictionary = FISHING_POOLS.get(area, {})
	var best := Vector2(-1, -1)
	var best_key := Vector2(INF, INF)
	for y in range(0, int(span.y), 16):
		for x in range(0, int(span.x), 16):
			var p := Vector2(x + 8, y + 8)
			if not walkable(area, p): continue
			var near := CAST_TILES + 1
			for dir in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				var t := cast_target(area, p, dir)
				if not t.is_empty() and str(pools.get(str(t.kind), pools.get("*", ""))) == site: near = mini(near, int(t.tiles))
			if near > CAST_TILES: continue
			var key := Vector2(near, p.distance_squared_to(target))
			if key.x < best_key.x or (key.x == best_key.x and key.y < best_key.y):
				best_key = key
				best = p
	return best

## 站在 pos 能钓的地点（正前方抛得到水，不给朝向看上下左右），或 ""。
static func fishing_site_at(area: String, pos: Vector2) -> String:
	return fishing_site_near(area, pos)

static func area_name(area: String) -> String:
	return str(spec(area).get("name", area))

static func size(area: String) -> Vector2:
	if area == FARM: return ClearMap.WORLD
	if TileMaps.has(area): return Vector2(TileMaps.facts(area).get("size", Vector2i.ZERO)) * 16.0
	var value = spec(area).size
	return Vector2(value[0], value[1])

static func _rect(value: Array) -> Rect2:
	return Rect2(value[0], value[1], value[2], value[3])

static func exit_rect(exit_id: String) -> Rect2:
	match exit_id:
		"home_to_farm": return HomeLayout.door_rect(home_level)
		"home_up": return HomeLayout.stairs_rect(home_level, "home")
		"home_down": return HomeLayout.stairs_rect(home_level, HomeLayout.UPSTAIRS)
	return _rect(EXITS[exit_id].rect)

## 走这个出口落在哪（自己家的楼梯按等级取）。
static func exit_arrive(exit_id: String) -> Vector2:
	match exit_id:
		"home_up": return HomeLayout.stairs_arrive(home_level, HomeLayout.UPSTAIRS)
		"home_down": return HomeLayout.stairs_arrive(home_level, "home")
	var a: Array = EXITS[exit_id].arrive
	return Vector2(a[0], a[1])

## 能砍的野树砍光（空地）、刚冒芽时那一格能走（2026-11-11 野外：原来砍倒了照旧挡路）；树桩、小苗、小树、大树照旧挡路。
const OPEN_TREE_STAGES = ["empty", "sprout"]
static var _tree_cells := {}
## 这一点所在的格是第几棵能砍的野树（trees() 的序号），不是为 -1。
static func tree_index_at(area: String, pos: Vector2) -> int:
	if not _tree_cells.has(area):
		var m := {}
		var list: Array = trees(area)
		for i in list.size(): m[Vector2i((Vector2(list[i][0], list[i][1]) / 16.0).floor())] = i
		_tree_cells[area] = m
	return int(_tree_cells[area].get(Vector2i((pos / 16.0).floor()), -1))

## 该序号对应的布局树格里场景上真有野树节点（区别于同片树丛旁已放开可走的无树草地格）。
static func active_wild_tree(area: String, index: int) -> bool:
	var list: Array = trees(area)
	if index < 0 or index >= list.size(): return false
	if not TileMaps.has(area): return true
	return TileMaps.has_wild_tree(area, Vector2(list[index][0], list[index][1]))

## open_trees：此刻能走过去的野树（"地图|序号"，会话和界面按野树的阶段算，见 OPEN_TREE_STAGES）。
static func tree_open_at(area: String, pos: Vector2, open_trees: Array) -> bool:
	if open_trees.is_empty(): return false
	var i := tree_index_at(area, pos)
	return i >= 0 and open_trees.has("%s|%d" % [area, i])

## gates：已清开的关卡（GATES 的编号），清开的挡路格能走；open_trees：砍光的野树格能走。
## big_cleared：打开过的固定大障碍（big_obstacles 的编号），没打开的占格挡路（2026-11-16）。
static func walkable(area: String, pos: Vector2, cleared: Dictionary = {}, gates: Array = [], open_trees: Array = [], big_cleared: Array = []) -> bool:
	if area == FARM: return ClearMap.walkable(pos, cleared)
	if TileMaps.has(area): return (TileMaps.walkable(area, pos) or (not gates.is_empty() and gate_at(area, pos, gates) != "") or tree_open_at(area, pos, open_trees)) and big_at(area, pos, big_cleared) == "" and not nook_block_at(area, pos)
	if area in ["home", HomeLayout.UPSTAIRS]: return HomeLayout.walkable(home_level, area, pos)
	if spec(area).is_empty() or not pos.is_finite(): return false
	if not _rect(spec(area).bounds).has_point(pos):
		# Edge exits extend past the bounds so the player can walk into them.
		var at_exit = false
		for id in EXITS:
			if EXITS[id].area == area and exit_rect(id).has_point(pos): at_exit = true
		if not at_exit: return false
	if spec(area).has("layout"):
		var rows: Array = layout(area).rows
		var cell := Vector2i(floori(pos.x / 16), floori(pos.y / 16))
		if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= str(rows[cell.y]).length(): return true
		return str(rows[cell.y])[cell.x] != "#"
	for water in spec(area).get("water", []):
		if _rect(water).has_point(pos): return false
	for building in buildings(area):
		if _rect(building.rect).grow(2).has_point(pos): return false
	return true

## 地图上的树（大风掉树枝、雷击焦木、摇树、抹蜜、砍伐共用编号 "<区域>|<序号>"）：正式地图取布局 points 里
## 可砍伐的野树（wood）、可摇树（tree）、抹蜜树（honey）、树洞树（hole）的脚底位置，其余地图取 AREAS 的 trees。
const TREE_POINTS = ["wood", "tree", "honey", "hole"]
static var _trees := {}
static func trees(area: String) -> Array:
	if not _trees.has(area):
		var out := []
		if spec(area).has("layout"):
			for p in layout(area).get("points", []):
				if p.kind in TREE_POINTS: out.append([p.pos[0], p.pos[1] + 6])
		elif area != FARM and spec(area).get("tile", false) and not spec(area).get("interior", false): out = _grid_trees(area)
		else: out = spec(area).get("trees", [])
		_trees[area] = out
	return _trees[area]

## 正式世界的户外图（图块地图）：能砍的树是灰盒布局里的 c 格（tools/art/map_grid/layouts/<图>.json），一格一棵。
## 2026-11-09 补：以前只认旧布局的 wood 点，正式地图上一棵树都没有，摇树、抹蜜、落叶堆、雷击、砍野树、大风树枝都用不了。
## 只算人够得着的（上下左右有一格能走的）：成片林子里头的树走不到，也就不算。
const GRID_LAYOUT_DIR = "res://tools/art/map_grid/layouts/"
## 正式地图的野树树种（2026-11-12 起 10 种，ClearMap.WILD_SPECIES）：和地图出图脚本 tools/art/map_grid/build_map_art.gd 的 _tree_species
## 一模一样的挑法（同一套哈希、连片、离水判断），画面上画的什么树、砍下来就掉什么种子。出图脚本改了挑法，这里要一起改
## （测试 clear_farm_wild_species 拿地图场景里画的树逐棵核对）。出图脚本的 sawtooth_oak 在这里叫 oak。
const GRID_WOOD = {"cicada_forest": ["oak", "zelkova", "chestnut", "maple"], "cedar_forest": ["cedar", "cedar", "pine"],
	"star_crater": ["cedar", "pine"], "kyokyoku_trail": ["cedar", "pine", "maple"], "bamboo_grove": ["maple"], "cloud_onsen": ["maple", "pine"],
	"aoba_gorge": ["pine", "cedar", "maple"], "mirror_lake": ["zelkova", "maple", "oak"], "reed_boardwalk": ["zelkova", "chestnut"],
	"jizo_path": ["pine", "cedar"], "hinata_slope": ["chestnut", "pine"], "sea_slope": ["pine", "persimmon"], "shionone_beach": ["pine"],
	"shiomi_harbor": ["pine"], "bus_stop": ["persimmon", "ginkgo"], "shop_street": ["persimmon", "ginkgo"], "sakurazaka": ["persimmon", "ginkgo"],
	"furinkoji": ["persimmon", "ginkgo"], "misake": ["ginkgo", "persimmon", "cedar"], "tadokoro_ranch": ["chestnut", "zelkova"]}
const WOOD_TOWNS = ["shop_street", "sakurazaka", "furinkoji", "misake", "bus_stop", "sea_slope", "shiomi_harbor", "cloud_onsen"]
const WOOD_MOUNTAINS = ["star_crater", "kyokyoku_trail", "cedar_forest", "aoba_gorge", "jizo_path"]
const WOOD_WATER = ["浅水", "深水（河、池塘）", "海"]
static func _wood_hash(key: String) -> float:
	return float(key.sha256_text().substr(0, 8).hex_to_int()) / 4294967296.0
## 布局里每个“能砍的树”格是什么树：{格: 树种}。
static func _grid_wood_species(area: String) -> Dictionary:
	var path := GRID_LAYOUT_DIR + area + ".json"
	if not FileAccess.file_exists(path): return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("rows") is Array: return {}
	var rows: Array = data.rows
	var codes: Dictionary = data.get("codes", {})
	var name_at := func(c: Vector2i) -> String:
		if c.y < 0 or c.y >= rows.size() or c.x < 0 or c.x >= str(rows[c.y]).length(): return ""
		var ch := str(rows[c.y])[c.x]
		return str(codes.get(ch, {}).get("name", ch))
	var water_near := func(cells: Array, r: int) -> bool:
		for c in cells:
			for y in range(c.y - r, c.y + r + 1):
				for x in range(c.x - r, c.x + r + 1):
					if name_at.call(Vector2i(x, y)) in WOOD_WATER: return true
		return false
	var out := {}
	for y in rows.size():
		for x in str(rows[y]).length():
			var start := Vector2i(x, y)
			if out.has(start) or name_at.call(start) != "能砍的树": continue
			var cells := [start]
			var seen := {start: true}
			var lo := start
			var i := 0
			while i < cells.size():
				var c: Vector2i = cells[i]
				i += 1
				lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = c + d
					if seen.has(n) or name_at.call(n) != "能砍的树": continue
					seen[n] = true
					cells.append(n)
			var key := "%s|树种|%d|%d" % [area, lo.x, lo.y]
			var single := cells.size() <= 3
			var kind := ""
			# 布局里指定了树种的林子（2026-11-12，wood 表，同出图脚本 _tree_species）
			var forced: Dictionary = data.get("wood", {})
			if forced.has("%d,%d" % [lo.x, lo.y]): kind = str(forced["%d,%d" % [lo.x, lo.y]])
			elif single and _wood_hash(key + "樟") < 0.3: kind = "birch"
			elif single and area in WOOD_TOWNS: kind = "alder" if water_near.call(cells, 3) else "birch"
			elif not area in WOOD_MOUNTAINS and water_near.call(cells, 2): kind = "alder"
			else:
				var list: Array = GRID_WOOD.get(area, ["zelkova", "maple"])
				kind = str(list[int(_wood_hash(key) * list.size()) % list.size()])
			for c in cells: out[c] = kind
	return out

static func _grid_trees(area: String) -> Array:
	var path := GRID_LAYOUT_DIR + area + ".json"
	if not FileAccess.file_exists(path): return []
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("rows") is Array: return []
	var rows: Array = data.rows
	var codes: Dictionary = data.get("codes", {})
	var walk := func(x: int, y: int) -> bool:
		if y < 0 or y >= rows.size() or x < 0 or x >= str(rows[y]).length(): return false
		return bool(codes.get(str(rows[y])[x], {}).get("walk", false))
	var out := []
	for y in rows.size():
		var row := str(rows[y])
		for x in row.length():
			if row[x] != "c": continue
			if walk.call(x - 1, y) or walk.call(x + 1, y) or walk.call(x, y - 1) or walk.call(x, y + 1):
				out.append([x * 16 + 8, y * 16 + 8])
	return out

## 每天补杂物的区域（2026-11-13，地图会话划的，tools/art/map_grid/wild_wood.py）：[{kind, rect}]，rect 是格子 [x, y, 宽, 高]。
## 布局 JSON 的 debris_zones（野外会话 runtime/wild_debris.gd 也读它）。kind：land 补杂草、高草、树枝、小石头；beach 海边补漂流木、贝壳、小石头（不补杂草）；cave 洞里、gravel 云隐温泉砂砾地补小石头。补什么、补多少由野外会话定。
static var _refill := {}
static func refill_zones(area: String) -> Array:
	if not _refill.has(area):
		var out := []
		var path := GRID_LAYOUT_DIR + area + ".json"
		if FileAccess.file_exists(path):
			var data = JSON.parse_string(FileAccess.get_file_as_string(path))
			if data is Dictionary:
				for z in data.get("debris_zones", []):
					out.append({"kind": str(z.kind), "rect": Rect2i(int(z.rect[0]), int(z.rect[1]), int(z.rect[2]), int(z.rect[3]))})
		_refill[area] = out
	return _refill[area]

## 可砍伐的野树：trees() 里的序号 → 树种（ClearMap.WILD_SPECIES 的编号；种下的树按存档另记，见会话 _wild_species）。
static var _wood := {}
static func wood(area: String) -> Dictionary:
	if not _wood.has(area):
		var out := {}
		var i := 0
		if spec(area).has("layout"):
			for p in layout(area).get("points", []):
				if not p.kind in TREE_POINTS: continue
				if p.kind == "wood": out[i] = str(p.get("species", "oak"))
				i += 1
		elif area != FARM and spec(area).get("tile", false) and not spec(area).get("interior", false):
			var kinds := _grid_wood_species(area)
			var list := trees(area)
			for index in list.size():
				out[index] = str(kinds.get(Vector2i(int(list[index][0]) / 16, int(list[index][1]) / 16), "zelkova"))
		_wood[area] = out
	return _wood[area]

## 固定大障碍（用户 2026-11-16 定：工具五级，每升一级斧头、镐子都有一样新东西能开）：图块地图布局 JSON 的 big_obstacles
## [{n, kind, cell: [x, y]}]。kind 是地上的东西总表（config/world_objects.json）的一行（大石头、千年杉古根、雷击神木、黑曜岩、落星陨石），
## cell 是左下角脚下那一格，占总表 size [宽, 高] 格（往右、往上）。编号 "图|n"。挡路；按总表的下数用斧头、镐子打开，开了存档记住、不再刷。
const WORLD_SCALE = preload("res://config/outdoor_scale.json")
static var _big := {}
static func big_obstacles(area: String) -> Array:
	if not _big.has(area):
		var out := []
		var path := GRID_LAYOUT_DIR + area + ".json"
		if FileAccess.file_exists(path):
			var data = JSON.parse_string(FileAccess.get_file_as_string(path))
			if data is Dictionary:
				var WO = load("res://runtime/world_objects.gd")
				for b in data.get("big_obstacles", []):
					var kind := str(b.kind)
					if not WO.has(kind): continue
					var size: Array = WO.row(kind).get("size", [1, 1]).duplicate()
					# 可见宽决定入口占几列；纵深仍取脚下碰撞，避免把后面的宝箱也拦住。
					var model := str(WORLD_SCALE.data.obstacle_models.get(kind,""))
					if model!="": size[0] = roundi(float(WORLD_SCALE.data[model+"_tiles"][0]))
					var cell := Vector2i(int(b.cell[0]), int(b.cell[1]))
					var cells := []
					for dy in int(size[1]):
						for dx in int(size[0]): cells.append(cell + Vector2i(dx, -dy))
					# 2026-11-17 主管：障碍要真正挡住东西——三面用密灌木、岩块围出小角落（walls [[x, y, 图], ...]，一直挡路），
					# 障碍堵在唯一入口，里面一只一次性旧宝箱（chest {cell, items}，箱子那格也挡路）。生成脚本 tools/art/map_grid/place_big_nooks.py。
					var walls := []
					# 每格墙 [x, y, 图, 横偏移, 竖偏移]（偏移是画的位置，让围挡错落，不排成一条线；图是 "" 的只挡路不另画，如倒木的第二格）
					for w in b.get("walls", []): walls.append({"cell": Vector2i(int(w[0]), int(w[1])), "art": str(w[2]), "offset": Vector2(float(w[3]) if w.size() > 3 else 0.0, float(w[4]) if w.size() > 4 else 0.0)})
					var chest := {}
					if b.get("chest") is Dictionary:
						chest = {"cell": Vector2i(int(b.chest.cell[0]), int(b.chest.cell[1])), "items": b.chest.get("items", []).map(func(r): return [str(r[0]), int(r[1]), int(r[2])])}
					out.append({"id": "%s|%d" % [area, int(b.n)], "area": area, "kind": kind, "cell": cell, "cells": cells, "size": Vector2i(int(size[0]), int(size[1])), "walls": walls, "chest": chest})
		_big[area] = out
	return _big[area]

static func big_by_id(id: String) -> Dictionary:
	var area := id.get_slice("|", 0)
	if area == "" or not id.contains("|"): return {}
	for b in big_obstacles(area):
		if str(b.id) == id: return b
	return {}

## 这一点在不在一块还没打开的大障碍上：返回编号，没有返回 ""。cleared 是打开过的编号。
static func big_at(area: String, pos: Vector2, cleared: Variant = null) -> String:
	var cell := Vector2i((pos / 16.0).floor())
	for b in big_obstacles(area):
		if cleared is Array and str(b.id) in cleared: continue
		if cell in b.cells: return str(b.id)
	return ""

## 这一点在不在围角落的墙或宝箱那格上（一直挡路）。
static func nook_block_at(area: String, pos: Vector2) -> bool:
	var cell := Vector2i((pos / 16.0).floor())
	for b in big_obstacles(area):
		if not b.chest.is_empty() and b.chest.cell == cell: return true
		for w in b.walls:
			if w.cell == cell: return true
	return false

## 离这块大障碍最近的格子中心有多远（够不够得着用）。
static func big_distance(b: Dictionary, pos: Vector2) -> float:
	var best := INF
	for c in b.cells: best = minf(best, pos.distance_to(Vector2(c) * 16.0 + Vector2(8, 8)))
	return best

## 大障碍的脚底中点（画图、掉落起点）。
static func big_foot(b: Dictionary) -> Vector2:
	return Vector2((float(b.cell.x) + float(b.size.x) / 2.0) * 16.0, (float(b.cell.y) + 1.0) * 16.0 - 2.0)

static var _layouts := {}
## 正式地图的布局（config/maps/<区域>.json）：rows 逐格挡路（"#" 挡），其余为世界单位的建筑、道路、水、桥与摆设。
static func layout(area: String) -> Dictionary:
	if not _layouts.has(area):
		_layouts[area] = JSON.parse_string(FileAccess.get_file_as_string(spec(area).layout)) if spec(area).has("layout") else {}
	return _layouts[area]

## 区域里的建筑：正式地图取布局文件，其余取 AREAS 里的占位。
static func buildings(area: String) -> Array:
	if spec(area).has("layout"): return layout(area).buildings
	return spec(area).get("buildings", [])

static func exit_at(area: String, pos: Vector2) -> String:
	for id in EXITS:
		if EXITS[id].area == area and exit_rect(id).has_point(pos): return id
	return ""

## 图块版地图上人站进去就走的出口（只算能去的：去的是登记过的图块版地图，或 TILE_TARGETS 里的区域），没有为 ""。
## 门要按键进（室内还没接），这里只看出口。
static func tile_exit_at(area: String, pos: Vector2) -> String:
	if not TileMaps.has(area): return ""
	for e in TileMaps.facts(area).get("exits", []):
		if e.kind == "出口" and TileMaps.exit_rect(e).has_point(pos) and not tile_target(e).is_empty(): return str(e.name)
	return ""

## 图块版地图上人站在门口能进的门（2026-11-07：只算通到村民屋子的门；自己家的门照旧走家门口菜单），没有为 ""。
static func tile_door_at(area: String, pos: Vector2) -> String:
	if not TileMaps.has(area): return ""
	for e in TileMaps.facts(area).get("exits", []):
		if e.kind != "门" or not TileMaps.exit_rect(e).grow(12).has_point(pos): continue
		var to := tile_target(e)
		if not to.is_empty() and TileMaps.has(str(to.area)): return str(e.name)
	return ""

## 图块版地图上人站在门口、门后却还没有屋子的门（2026-11-11）：风铃巷、汐见港的空屋，云隐温泉汤屋，日向坡果仓，
## 田所牧场大畜舍、干草棚（门写的去处世界里没有）。主管定先提示“锁着”，不做室内；以后做了室内登记上就自动不算。没有为 ""。
static func tile_shut_door_at(area: String, pos: Vector2) -> String:
	if not TileMaps.has(area): return ""
	for e in TileMaps.facts(area).get("exits", []):
		if e.kind == "门" and TileMaps.exit_rect(e).grow(12).has_point(pos) and tile_target(e).is_empty(): return str(e.name)
	return ""

## 锁着的门的提示（2026-11-14）：门写的去处 → 按互动键时的那句话（文本表键）；没列的锁着的门说“门锁着。”（world.door.shut）。
## room_空屋：风铃巷两栋、汐见港一栋空屋。原件《游戏档案》地图表写明是“迁入者的预留空屋”（21 裁缝、22 修书、29 木偶艺人），
## 56 名村民里没有这三位、世界观也没写谁搬来，所以不做室内、门锁着（格局草稿 tools/art/map_grid/layouts/vacant_*.json 没生成场景）。
## 以后住户定了、室内登记进 TileMaps，tile_door_at 认得那扇门，这里就不再管它。
const LOCKED_DOORS := {"room_空屋": "world.door.vacant"}

## 锁着的门按互动键时的提示（文本表键）。door 是 tile_shut_door_at 给的门名。
static func shut_door_hint(area: String, door: String) -> String:
	if TileMaps.has(area):
		for e in TileMaps.facts(area).get("exits", []):
			if e.kind == "门" and str(e.name) == door: return str(LOCKED_DOORS.get(str(e.get("to", "")), "world.door.shut"))
	return "world.door.shut"

## 图块版地图的一个门或出口通到哪：{area, position}；去的图不认得或没有那个到达点为空。
static func tile_target(exit: Dictionary) -> Dictionary:
	var to := str(TILE_TARGETS.get(str(exit.get("to", "")), exit.get("to", "")))
	var point := str(exit.get("point", ""))
	if TileMaps.has(to):
		var at: Variant = TileMaps.facts(to).get("points", {}).get(point)
		var extra: Variant = EXTRA_POINTS.get(to, {}).get(point)
		if not at is Vector2 and extra is Array: at = Vector2(extra[0], extra[1]) * 16.0
		return {"area": to, "position": at} if at is Vector2 else {}
	if to == "home": return {"area": to, "position": HomeLayout.arrive(home_level)}
	var arrive: Variant = ARRIVALS.get(to, {}).get(point)
	return {"area": to, "position": Vector2(arrive[0], arrive[1])} if arrive is Array else {}
