extends RefCounted
## Explicit vertical-slice defaults, not a complete/final source-data import.
const BoxLayout = preload("res://runtime/insect_box_layout.gd")
const InsectBoxes = preload("res://runtime/insect_boxes.gd")
const ID = "cloud_farm_fishing_bait_v14"
const SAVE_VERSION = 14
const Economy=preload("game_economy.gd")
const InsectLife=preload("game_insect_life.gd")
const FarmFishing=preload("game_fishing.gd")
const ItemNames=preload("item_names.gd")
## 规则表的统一读表入口（2026-11-15 规则表统一）：基础数值、矿洞、斗虫、奖励这些数字从 config/ 下的表取，见 config/rules_index.json。
const RuleTables=preload("rule_tables.gd")
## 2026-11-15 规则表统一第二轮：下面按名字写的各节（虫食、野生物产、肥料、博物笔记、季节订单、设备、护身符、摆设、宠物玩具、见面礼、
## 训练师、工具矿石、厨具、房子升级、惊蛰宫修复、祭坛……）在 config/game_rules.json（键名同这里）。
static func T(name: String) -> Variant: return RuleTables.typed_const(RuleTables.game(), name)
const WEEKDAY_NAMES=["周一","周二","周三","周四","周五","周六","周日"]
const MAX_HAY = 10000
const HOME_POSITION = [295,330]
const Village = preload("villagers.gd")
const ClearMap = preload("clear_farm_map.gd")
const NPC_REACH = 104.0
const ProgressRules = preload("../core/progression_domain.gd")
const Livestock = preload("../core/livestock_domain.gd")
const Insects = preload("../core/insect_domain.gd")
const Catalog = preload("item_catalog.gd")
const WorldObjects = preload("world_objects.gd")
static func items() -> Dictionary: return Economy.items()
static func has_item(id: Variant) -> bool: return Economy.has_item(id)
static func item(id: Variant) -> Dictionary: return Economy.item(id)
static func item_name(id: Variant, fallback: Variant = null) -> String: return Economy.item_name(id, fallback)
## 按新物品表（config/items_v2.json）的中文名字查运行编号，查不到返回空（2026-11-09，给别的会话按名字引用物品用；名字定了不再改）。
static func item_id_by_name(name: String) -> String: return Catalog.by_name(name)
static func interaction_sites() -> Dictionary:
	# Host-authored test-farm signs, not final geography or extra social characters.
	return {"mira_grocery":{"name":"松原杂货店","position":[1040,200],"reach":104},"suhe_ranch":{"name":"田所牧场","position":[1060,795],"reach":104},"laozhou_fishing":{"name":"滨野渔具摊","position":[1440,350],"reach":104},"azhu_workshop":{"name":"森田木工房","position":[1350,795],"reach":104},"ahu_insect_shop":{"name":"斗虫用品店","position":[80,795],"reach":104},"shipping_bin":{"name":"出货箱","position":[470,260],"reach":104}}
static func capture_sites() -> Dictionary: return InsectLife.sites()
static func insect_settings() -> Dictionary: return InsectLife.configuration()
## 名字换成新物品表的运行编号（游戏配置里的内容按名字写，读起来清楚；名字对不上会报错）。
static func _id(name: String) -> String:
	var r=Catalog.by_name(name)
	if r=="": push_error("游戏配置里的物品名在新物品表里找不到：" + name)
	return r
static func _ids(bundle: Dictionary) -> Dictionary:
	var out={}
	for k in bundle: out[_id(str(k))]=int(bundle[k])
	return out
## 总表里一样东西的合成材料（运行编号）。
static func _craft_cost(name: String) -> Dictionary:
	return Catalog.refs(Catalog.doc().get("craft",{}).get(Catalog.key_of(_id(name)),{}).get("in",{}))
## 不能喂虫的（毛、茧、蜡、油、碗、布、调味料这些）。
static var NOT_INSECT_FOOD: Array = T("NOT_INSECT_FOOD")
static func insect_foods() -> Dictionary:
	# 用户 2026-11-01：作物、料理、鱼都能喂虫，各练一项（暂定）：蔬菜和野菜血量、水果速度、鱼攻击、蛋奶防御、加工品耐久、料理耐久和敏捷。
	# 2026-11-09 换成新物品（开发定）：虫食各练一项：鲣节碎攻击、腐叶土防御、熟香蕉饵速度、蜂蜜水血量（STAT_JELLIES），
	# 虫用果冻和嫩桑叶攻击、黑糖水敏捷、黄瓜片耐久。
	var rules: Dictionary=T("INSECT_FOOD_RULES")
	var kinds: Dictionary=rules.by_category; var love=int(rules.affection)
	var d={}
	var defs=items()
	for id in defs:
		var kind=kinds.get(Economy.item_metadata(id).get("category",""))
		if id in rules.attack_feed: kind=rules.attack_feed_kind
		if kind==null or str(defs[id].name) in NOT_INSECT_FOOD: continue
		d[id]={"affection":love,"training":kind[0].duplicate(),"xp":kind[1],"provisional":true,"quality_scaling":false}
	for id in STAT_JELLIES: d[id]={"affection":love,"training":{STAT_JELLIES[id]:1},"xp":int(rules.jelly_xp),"provisional":true,"quality_scaling":false}
	for id in rules.extra: d[id]={"affection":love,"training":rules.extra[id][0].duplicate(),"xp":rules.extra[id][1],"provisional":true,"quality_scaling":false}
	return d
## 2026-11-15 起这些数都在 config/balance.json 的 STAMINA 一节（规则表统一），这里只按表取。
static var FOOD_STAMINA_SCALE: int = int(RuleTables.balance().STAMINA.food_scale)
## 体力上限成长（用户 2026-11-13 定，起点 300 封顶 1000）：技能每升一级 +5（7 项×10 级 +350）、惊蛰宫每修好一处 +20（11 处 +220）、
## 第一次吃到每道滋补料理 +10（+100）、黑川源藏 9 心谢礼 +30；不做“技能越高越省体力”。鱼谱集齐、秋季丰收粮仓订单不再加体力上限。
static var STAMINA_PER_SKILL_LEVEL: int = int(RuleTables.balance().STAMINA.per_skill_level)
static var STAMINA_PER_RUIN: int = int(RuleTables.balance().STAMINA.per_ruin)
static var STAMINA_PER_TONIC: int = int(RuleTables.balance().STAMINA.per_tonic)
## 10 道滋补料理：开局就会做的 10 道（白米饭、饭团、味噌汤、玉子烧、凉拌黄瓜、盐水毛豆、烤红薯、烤玉米、麦茶、绿茶），第一次吃到 +10。
static var TONIC_DISHES: Array = RuleTables.balance().STAMINA.tonic_dishes.duplicate()
static func foods() -> Dictionary:
	# 料理加体力（总表 energy）；回血是体力的一半（游戏档案 §1），不分品质。
	var out={}
	var dishes=dish_foods()
	# 2026-11-13 体力上限 100→300 后，吃东西回的体力同比放大（FOOD_STAMINA_SCALE），回血仍按原来的一半（health 单独写，不跟着翻倍）。
	for id in dishes: out[id]={"stamina":dishes[id].stamina,"health":float(dishes[id].stamina)/(2.0*FOOD_STAMINA_SCALE),"provisional":false}
	# 档案 §1“料理和部分野生物产可以吃来回体力”：能生吃的野菜、野果、菌菇（贝类、樱贝不能生吃）。
	for row in WILD_FOODS:
		if not out.has(row[0]): out[row[0]]={"stamina":int(row[1])*FOOD_STAMINA_SCALE,"health":float(row[1])/2.0,"provisional":false}
	return out
## 能生吃的野生物产回多少体力（开发定，用户 2026-11-09 授权：按个头和稀罕程度 5～50，生命照档案回一半）。
## [物品编号, 体力]（表里写的是当时按名字查到的编号）。
static var WILD_FOODS: Array = T("WILD_FOODS")
static var ANIMAL_TOOLS: Array = T("ANIMAL_TOOLS")
static func survival_items() -> Dictionary:
	# Metadata is intentionally separate from the inventory engine's closed schema.
	# Chicken eggs are produce, NOT protected insect eggs (source type "egg").
	var d={}
	for id in items(): d[id]={"type":"goods"}
	for id in ["hoe","net","watering_can","rod"]: d[id]={"type":"tool"}
	for id in ANIMAL_TOOLS: d[id]={"type":"animal_tool"}
	return d
## 肥料（2026-11-09 换成新物品，开发定）：品质概率（普通、银、金、紫）、多收一个、长出变异作物的概率。
## 草木灰便宜、稍好；堆肥、米糠肥中等（米糠肥多收）；鸡粪肥品质好；鱼粉肥多收最多。
## 变异作物（主管 2026-11-11 定照原件恢复，游戏档案 §3）：都是 1%；油渣饼照原件“奇异肥料”只提高变异（10%），品质、多收同不施肥。
static func fertilizers() -> Dictionary: return T("FERTILIZERS")
static func fertilizer_items() -> Dictionary: return T("FERTILIZER_ITEMS")
## 果树 20 种（总表 tree：结果季节、长成天数；树苗在周六早市卖）。每天结 1 个、最多挂 3 个，砍掉给 8～12 木材（游戏档案 §4）。
## 2026-11-15 起这几个数（每天结几个、最多挂几个、砍几下、掉多少木材、要几级斧头）从地上的东西总表 config/world_objects.json 的 fruit_tree 一行读，值没变。
static var _orchard_cache := {}
static func orchard() -> Dictionary:
	if _orchard_cache.is_empty():
		var doc=Catalog.doc()
		var rule=WorldObjects.fruit_tree()
		for key in doc.items:
			var e=doc.items[key]
			if e.cls!="sapling" or not doc.items.has(str(e.get("grows",""))): continue
			var fruit=doc.items[e.grows]
			if not fruit.has("tree"): continue
			_orchard_cache[str(fruit.rid)]={"sapling":str(e.rid),"fruit":str(fruit.rid),"seasons":fruit.tree.seasons.duplicate(),"growth_days":int(fruit.tree.grow_days),"daily_fruit":int(rule.per_day),"max_fruit":int(rule.max_fruit),"wood":str(rule.wood),"wood_min":int(rule.wood_min),"wood_max":int(rule.wood_max),"durability":int(rule.durability),"axe_level":int(rule.min_level),"quality":[1,0,0,0]}
	return _orchard_cache.duplicate(true)
# 档案 §17 博物笔记 (home bookshelf): one specimen of each item completes a chapter. 2026-11-09 换成新物品（开发定）：
# 各季挑四样当季作物，山野之章是四样野生物产；秋之章送冬季种子并解锁冬季种子（只在冬天长的作物的种子要它才卖），山野之章给温室钥匙。
static var NATURALIST_CHAPTERS: Dictionary = T("NATURALIST_CHAPTERS")
# 档案 §17 季节大订单: one of the season's two orders (fixed per save and season), handed in over
# the season. "stamina" raises the stamina cap. 2026-11-09 换成新物品（开发定，委托人和数量照旧）。
static var SEASON_ORDERS: Dictionary = T("SEASON_ORDERS")
# 档案 §1 大风: 3-6 branches fall beside each map's trees; empty ground may get junk, an apple or a pine
# 树枝对应木材1件（开发定（用户 2026-11-09 授权））；树枝总数量沿用已确认值。
# 掉落概率与权重为开发定（用户 2026-11-09 授权）：25%，垃圾/苹果/松果 6:1:3。
## 2026-11-14 总表：风吹落的树枝不再用手捡，改成在树旁补几根要斧头的树枝（总表“树枝”的 wind）；空地上的垃圾、苹果、松果照旧用手捡（总表“风吹落的东西”）。
static var WIND_BRANCHES: Array = load("res://runtime/world_objects.gd").row("twig").get("wind", [3, 6])
static var WIND_GROUND_CHANCE: float = float(load("res://runtime/world_objects.gd").row("wind_ground").get("chance", 0.25))
static var WIND_GROUND_ITEMS: Array = load("res://runtime/world_objects.gd").drops("wind_ground").map(func(d): return str(d[0]))
static var WIND_GROUND_WEIGHTS: Array = load("res://runtime/world_objects.gd").row("wind_ground").get("weights", [6, 1, 3])
## 同一确定性随机数按权重选下标；不另掷骰，读档和切图不会改变当天结果。
static func weighted_index(weights: Array, roll: float) -> int:
	var total=0
	for weight in weights: total+=int(weight)
	var target=clampf(roll,0.0,1.0)*total
	var cumulative=0
	for i in weights.size():
		cumulative+=int(weights[i])
		if target<cumulative: return i
	return weights.size()-1
## 加工设备（2026-11-09 换成新物品，开发定：总表 machines、craft）：在家做好摆到农场，按 E 放原料，过几天来收。
## 一台机器能做几样时按放进去的主料分：配方里的类别写法（@veg 蔬菜、@fruit 水果和果蔬、@fish 鱼、@ore 矿石）展开成每一样当主料，
## 没有类别写法的取第一样；同台机器主料重复的往后取下一样。其余原料一起从背包扣。
## inputs 的值是 [成品, 个数, {配料: 个数}, 主料个数, 天数]；加工小时数按天收（不满一天算一天，0 小时当天就能收）。
## 古虫复苏箱放琥珀出远古虫；饲养箱、融合台、养蛊瓮是斗虫的设备（放虫，不放物品）。
static var MACHINES := _build_machines()
static func _build_machines() -> Dictionary:
	var doc=Catalog.doc(); var out={}
	for key in doc.get("machines",{}):
		var id=Catalog.rid(key)
		var m={"days":0,"cost":Catalog.refs(doc.get("craft",{}).get(key,{}).get("in",{})),"inputs":{}}
		for row in doc.machines[key]:
			var days=int(ceil(float(row.hours)/24.0))
			m.days=maxi(m.days,days)
			var ings: Dictionary=row["in"]
			var out_key=str(row.out)
			var token=""
			for k in ings:
				if str(k).begins_with("@"): token=str(k)
			if token!="":
				var extras={}
				for k in ings:
					if str(k)!=token: extras[Catalog.ref(str(k))]=int(ings[k])
				for item in Catalog.items():
					if Catalog.matches(token,item) and not m.inputs.has(item):
						m.inputs[item]=[_machine_output(out_key,item),_machine_yield(out_key),extras.duplicate(),int(ings[token]),days]
			elif ings.is_empty():
				# 重箱蜂巢不放东西：开着花的地方采蜜；这里放一朵花当引子（开发定）。
				for item in Catalog.of_cls(["flower"]):
					if not m.inputs.has(item): m.inputs[item]=[Catalog.ref(out_key),1,{},1,days]
			else:
				var main=""
				for k in ings:
					if not m.inputs.has(Catalog.ref(str(k))):
						main=str(k)
						break
				if main=="": continue
				var extras={}
				for k in ings:
					if str(k)!=main: extras[Catalog.ref(str(k))]=int(ings[k])
				m.inputs[Catalog.ref(main)]=[_machine_output(out_key,""),_machine_yield(out_key),extras,int(ings[main]),days]
		out[id]=m
	# 饲养箱（档案 §7/§14，放两只虫、稀有虫卵 3 天孵出）、融合台（旧档里摆着的只能收回）、养蛊瓮：表 EXTRA_MACHINES。
	var extra: Dictionary=T("EXTRA_MACHINES")
	for id in extra: out[id]=extra[id]
	return out
## 一台机器放这种主料实际做出来的东西（2026-11-11 加工成品按主料定价）：机器表（MACHINES）里记的还是原成品（“腌菜”），
## 写类别的配方按主料出各自的成品（“腌菜（芜菁）”，见 item_catalog.gd 的 _build_made）；made 是机器表里那一行 [成品, 个数, …]。
static func machine_product(made: Array, input: String) -> String:
	return Catalog.made_variant(str(made[0]),input)
static func _machine_output(out_key: String, main: String) -> String:
	if out_key=="@ancient_insect": return "revived_insect"
	if out_key=="@ingot": return _id(Catalog.name_of(main).replace("矿石","锭"))
	return Catalog.ref(out_key)
## 肥料一次出 5 份（同旧的合成肥料），别的出 1 个。
static func _machine_yield(out_key: String) -> int:
	return 5 if not out_key.begins_with("@") and Catalog.doc().items.get(out_key,{}).get("cls","")=="fertilizer" else 1
# 档案 §6/§7 洒水器: placed like a device; every day it waters the tilled plots around it
# (竹筒: the four in a cross, 铁皮: all eight around, 旋转: the 5×5 around). Offsets are [dx, dy] in tiles.
static var SPRINKLERS := _sprinklers()
static func _sprinklers() -> Dictionary:
	var out={}; var rows: Dictionary=T("SPRINKLERS")
	for id in rows: out[id]={"cost":_craft_cost(Catalog.name_of(str(rows[id].craft))),"range":rows[id].range}
	return out
## 储物箱（格数开发定）：木箱、竹编箱 24 格，铁皮箱 36 格，桐木衣箱 48 格。
static var CHESTS: Dictionary = T("CHESTS")
## 箱子一格最多叠几个、一键堆叠的规则（2026-11-16，见 game_rules.json 的 CHEST_STACK）。
static var CHEST_STACK: Dictionary = T("CHEST_STACK")
## 床按比例尺加长以前的占地（2026-11-21，game_rules.json 的 OLD_BED_FOOTPRINTS）：只给读旧档时收回摆不下的床用。
static var OLD_BED_FOOTPRINTS: Dictionary = T("OLD_BED_FOOTPRINTS")
static func chest_slot_max() -> int: return int(CHEST_STACK.get("slot_max", 999))
## 畜栏草槽用的饲料（2026-11-16，game_rules.json 的 PEN_FEED）。
static var PEN_FEED: String = str(T("PEN_FEED"))
## 农用设备（竹架、苗床箱、驱鸟风车、雨水桶、防霜罩、稻草人）：摆在农场空地上，作用见 EQUIPMENT_EFFECTS。
static var FARM_EQUIPMENT: Array = T("FARM_EQUIPMENT")
## 护身符（清源神社授与所 1000G，也是心愿谢礼；主管 2026-11-11 定做出效果，原件没有，开发定·暂定）：拿在手上用掉一个，当天有效（第二天就没了），
## 同时只戴一个，新的换掉旧的。harvest：收获多收一个的概率；silver：收获银星以上的概率；forage：采集多捡一个的概率；
## fishing：钓鱼收线时张力少涨几成（同烤鱼的“收线张力”）；capture：捕虫成功率。
static var CHARMS: Dictionary = T("CHARMS")
## 农用设备的作用（主管 2026-11-11 定照名字做出作用；范围和数值开发定·暂定）。radius：以设备为中心的方形半径（1 = 紧挨着的 8 格）；
## bonus：收获时多收一个的概率；silver：银星以上的概率（从普通里挪）；climbing：只管攀爬作物；head_start：新播的种子先长几天；
## refill：水壶对着它能补满水；shelter：换季不枯萎（不合季节时停着不长）。同一种作用几台设备不叠加，取最大的。
static var CLIMBING_CROPS: Array = T("CLIMBING_CROPS")
static var EQUIPMENT_EFFECTS: Dictionary = T("EQUIPMENT_EFFECTS")
## Every placeable farm device: processing devices plus sprinklers (no inputs, a watering range).
static var _machines_cache := {}
static func machines() -> Dictionary:
	if _machines_cache.is_empty():
		var out=MACHINES.duplicate(true)
		for id in SPRINKLERS: out[id]={"days":0,"cost":SPRINKLERS[id].cost.duplicate(),"inputs":{},"range":SPRINKLERS[id].range.duplicate(true)}
		for id in CHESTS: out[id]={"days":0,"cost":_craft_cost(Catalog.name_of(id)),"inputs":{},"storage":int(CHESTS[id])}
		for id in FARM_EQUIPMENT: out[id]={"days":0,"cost":_craft_cost(Catalog.name_of(id)),"inputs":{},"equipment":true}
		for id in DECOR:
			if DECOR[id].place=="outdoor" or DECOR[id].get("box",false): out[id]={"days":0,"cost":{},"inputs":{},"decor":true}
		_machines_cache=out
	return _machines_cache.duplicate(true)
## 只读取用，不复制（调用方不能改；2026-11-14 卡顿修复）。
static func machines_readonly() -> Dictionary:
	if _machines_cache.is_empty(): machines()
	return _machines_cache
## 一种储物箱有几格（不是储物箱返回 0）。
static func chest_slots(device: String) -> int: return int(CHESTS.get(device,0))
# 档案 §7 箱子: placed storage; CHEST_SLOTS is the largest chest (see CHESTS).
const CHEST_SLOTS=48
static var STAT_JELLIES: Dictionary = T("STAT_JELLIES")
## 属性果冻补齐到六种（用户 2026-11-09）：每种加一项，什么食性的虫都能吃，一份 4 点、好感 +2（暂定）。
## 新表里四种是 STAT_JELLIES（鲣节碎攻击、腐叶土防御、熟香蕉饵速度、蜂蜜水血量）；耐久、敏捷两种是物品会话新加的
## 耐力果冻 stamina_jelly、灵巧果冻 agile_jelly（2026-11-10，表里有了才能喂）。
static var ATTR_JELLIES: Dictionary = T("ATTR_JELLIES")
static var JELLY_POINTS: int = T("JELLY_POINTS")
## 吸花蜜的虫吃的（用户 2026-11-09）：花（总表 cls 是 flower）和蜂蜜；蜂蜜水是血量果冻，不算花蜜。
static var NECTAR_NAMES: Array = T("NECTAR_NAMES")
## 吃肉的虫吃的虫肉（物品会话 2026-11-10 新加 insect_meat，表里有了才能喂）。
static var INSECT_MEAT: String = T("INSECT_MEAT")
static func jelly_attr(id: String) -> String:
	if STAT_JELLIES.has(id): return str(STAT_JELLIES[id])
	return str(ATTR_JELLIES.get(id,""))
## 合成（2026-11-09 换成新物品，开发定：总表 craft）：机器、洒水器、储物箱、农用设备在上面单列，这里是肥料、鱼饵、虫食、
## 消耗品、路面、篱笆。learn：start 开局就会；skill:<技能>:<级> 到这一级学会；shop:carpenter 在森田木工坊买图纸。
## 星石戒指（游戏档案 §17：红宝石 + 金矿石，14 心送给交往对象求婚）和再生液（用户 2026-11-01：治好斗虫断掉的足、翅、颚）照旧。
static var CRAFT_RECIPES := _craft_recipes()
static func _craft_recipes() -> Dictionary:
	var doc=Catalog.doc(); var out={}
	var placed=MACHINES.keys()+SPRINKLERS.keys()+CHESTS.keys()+FARM_EQUIPMENT
	for key in doc.get("craft",{}):
		var id=Catalog.rid(key)
		if id in placed: continue
		var cls=str(doc.items[key].cls)
		# 配方写了 yield 的照它（2026-11-12：竹节浮子、红白穗子、藤编小鱼出 1 个，物品表 craft 一节的 yield）。
		var yield_count=int(doc.craft[key].get("yield",5 if cls in ["fertilizer","path","bait","decor"] else 1))
		out[id]={"cost":Catalog.refs(doc.craft[key]["in"]),"yield":yield_count,"learn":str(doc.craft[key].get("learn","start"))}
	var extra: Dictionary=T("EXTRA_CRAFT")
	for id in extra: out[id]=extra[id]
	return out
## 合成、机器图纸什么时候学会（总表 craft 的 learn）。
static func craft_learn(id: String) -> String:
	var key=Catalog.key_of(id)
	if key=="": return "start"
	return str(Catalog.doc().get("craft",{}).get(key,{}).get("learn","start"))
# 档案 §22 talents: pick one of two at levels 5 and 10, never changed. TALENT_WIRED lists those whose
# effect is in the game; the rest can be chosen but wait for their systems (stones, honey, breeding...).
const TALENTS={
	"farming":{"5":["diligent","bumper"],"10":["fine_seed","odd_seed"]},
	"foraging":{"5":["sharp_eye","herbalist"],"10":["botanist","tree_shaker"]},
	"ranching":{"5":["gentle","rancher"],"10":["prolific","tamer"]},
	"catching":{"5":["light_hand","lure_master"],"10":["veteran","expert"]},
	"raising":{"5":["good_keeper","quick_brood"],"10":["mentor","breeder"]},
	"fishing":{"5":["bait_saver","treasure_seeker"],"10":["big_fish","steady_hand"]},
	"mining":{"5":["prospector","gem_hunter"],"10":["archaeologist","iron_arm"]},
}
const TALENT_NAMES={"diligent":["勤快","锄头和水壶的体力消耗 -1"],"bumper":["丰收","收获时多收一个的概率 +15%"],"fine_seed":["良种","收获出金星、紫星的概率翻倍"],"odd_seed":["异种","长出变异作物的概率 ×3"],
	"sharp_eye":["眼尖","翻小石块找到虫子的概率 +20%"],"herbalist":["采药人","野外每天多长出 3 个野生物产"],"botanist":["植物学家","捡到的野生物产都是金星品质"],"tree_shaker":["摇树高手","摇树掉下虫子的概率 +20%"],
	"gentle":["温柔","抚摸动物、照顾宠物加的好感翻倍"],"rancher":["牧场主","动物好感 300 就能出大号产物"],"prolific":["丰产","收动物产物时有 25% 概率多一个"],"tamer":["驯兽师","训练宠物时训练度多 +5"],
	"light_hand":["轻手","挥捕虫网不耗体力"],"lure_master":["诱虫师","诱虫蜜引来虫子的概率 +20%"],"veteran":["老手","捉到的虫子等级 +2"],"expert":["行家","稀有的虫子更容易出现"],
	"good_keeper":["好饲主","喂食加的好感 +50%"],"quick_brood":["催产","饲养箱繁殖只要 2 天"],"mentor":["名师","斗虫得到的经验 +50%"],"breeder":["育种家","繁殖出的后代每项属性 +2（不超过上限）"],
	"bait_saver":["省饵","鱼饵有一半概率不消耗"],"treasure_seeker":["寻宝","搏鱼时出现宝箱的概率翻倍"],"big_fish":["大鱼","更容易钓到大个头的鱼"],"steady_hand":["稳手","收线时张力涨得慢 15%"],
	"prospector":["探矿","敲出矿石时固定多掉 1 个"],"gem_hunter":["宝石猎人","挖到宝石时有一半概率多一颗"],"archaeologist":["考古","挖到化石和琥珀的概率翻倍"],"iron_arm":["铁臂","镐子的体力消耗 -1"]}
## 心愿说明（村民 → 星 → [说明, 谢礼, 完成时的话]）。56 人的 370 个心愿照原件文字；要交的东西和谢礼 2026-11-09 定了正式的
## （开发定，用户 2026-11-09 授权，tools/data/wish_content.py）。谢礼：money、items（名字按当前物品表换成编号，找不到的不给）、
## 可选 stamina（体力上限）、unlock（完成后开放的东西，见 WISH_UNLOCKS）、note（说明）。
static var WISH_INFO := _wish_info()
static func _wish_info() -> Dictionary:
	var out := {}
	for id in Village.ids():
		var rows := {}
		var wishes: Dictionary = Village.person(id).get("wishes", {})
		for star in wishes:
			var raw: Dictionary = wishes[star].get("reward", {})
			var prize := {"money": int(raw.get("money", 0)), "items": Village.ItemNames.pick(raw.get("items", []))}
			for key in ["stamina", "unlock", "note"]:
				if raw.has(key): prize[key] = int(raw[key]) if key == "stamina" else str(raw[key])
			rows[str(star)] = [str(wishes[star].text), prize, str(wishes[star].complete)]
		out[id] = rows
	return out
## 心愿谢礼里的开放项（2026-11-09，开发定，用户 2026-11-09 授权）：编号 → [村民, 心级]。档案 §11：老铁（→ 黑川源藏）的心愿后工具升级八折、
## 4 星心愿后开放金级；档案的 house_lv2、house_lv3 原件没写来源，定成森田哲夫 3 心、7 心心愿。会话 _wish_unlocked() 按心愿完成记录判断。
const WISH_UNLOCKS := {"tool_discount": ["npc.kurokawa_genzo", 1], "gold_tools": ["npc.kurokawa_genzo", 3], "house_lv2": ["npc.morita_tetsuo", 3], "house_lv3": ["npc.morita_tetsuo", 7]}
const TOOL_DISCOUNT := 0.8
const TALENT_WIRED=["diligent","bumper","fine_seed","odd_seed","sharp_eye","herbalist","botanist","tree_shaker","gentle","rancher","prolific","tamer","light_hand","lure_master","veteran","expert","good_keeper","quick_brood","mentor","breeder","bait_saver","treasure_seeker","big_fish","steady_hand","prospector","gem_hunter","archaeologist","iron_arm"]
# Per-level skill bonuses wired so far (档案 §22 "每级加成" × level).
const FORAGE_EXTRA_PER_LEVEL=0.03
const FARM_SILVER_PER_LEVEL=0.01
const CAPTURE_RATE_PER_LEVEL=0.01
# 档案 §12 试炼之窟（惊蛰宫祭坛下）。用户 2026-11-08 定：试炼之窟主要是斗虫试炼和挖琥珀，挖矿挪到九曲旧矿（runtime/old_mine.gd）。
# 每层按存档、层数、第几次下来生成 20 个点（数量开发定），梯子在某块石头下；每 5 层休息点、每 10 层考验者照档案。
# 2026-11-09 起点只有两种（开发定，用户 2026-11-09 授权）：青黑色带刻纹的石头（石头 1～3，偶尔古物）和琥珀石（琥珀，十分之一是虫珀）；
# 越深琥珀石、古物越多；石头里另有档案的琥珀概率（1%～5%，考古翻倍）。
## 2026-11-15 规则表统一：层数、每层点数、各段的点权重和古物琥珀几率、古物池都在 config/mine_rules.json 的 trial 一节。
static var MINE_RULES: Dictionary = RuleTables.mine().get("trial", {})
static var MINE_FLOORS: int = int(MINE_RULES.get("floors", 100))
static var MINE_NODES_PER_FLOOR: int = int(MINE_RULES.get("nodes_per_floor", 20))
static var MINE_REST_EVERY: int = int(MINE_RULES.get("rest_every", 5))
static var MINE_TIERS: Array = _mine_tiers()
static func _mine_tiers() -> Array:
	var out := []
	for t in MINE_RULES.get("tiers", []): out.append({"to":int(t.to),"nodes":RuleTables.whole(t.nodes),"relic":float(t.relic),"amber":float(t.amber)})
	return out
## 试炼之窟的石头（名字、镐子等级、耐久、图）在总表 config/world_objects.json（trial_ 开头的两行）。
static var MINE_NODE_RULES: Dictionary = load("res://runtime/world_objects.gd").mine_nodes("trial")
static var INSECT_AMBER_CHANCE: float = float(MINE_RULES.get("amber_stone", {}).get("insect_amber_chance", 0.1))
## 试炼之窟的古物（新物品总表的古物、虫的化石）：物品编号，表里 relics。
static var TRIAL_RELICS: Array = MINE_RULES.get("relics", []).map(func(id): return str(id))
static func mine_tier(floor: int) -> Dictionary:
	for tier in MINE_TIERS:
		if floor<=int(tier.to): return tier
	return MINE_TIERS[-1]
# Story gifts of insects from NPCs (user-requested acquisition route). Who, where and which insect are
# provisional until the user assigns them; each gift is given once per save.
## 村民斗虫（用户 2026-11-01，难度档与偏爱的虫开发定（用户 2026-11-09 授权））：每位村民每周可挑战一次。
## 难度档 tier 1～10 固定，代表村民的虫的培养程度：1～2 档是野外随手抓的低个体，10 档个体、喂养、技能、被动都顶尖；
## 等级跟着玩家的虫与剧情走，属性再按玩家的虫的强度用隐藏系数微调。出场条件每周换（见 DUEL_RULE_OPTIONS）。
## 2026-11-07 起对手是 56 名村民（档位和偏爱的虫开发定（用户 2026-11-09 授权），写在 config/villagers.json 的 duel）。
static var VILLAGER_DUELS := _villager_duels()
static func _villager_duels() -> Dictionary:
	var out := {}
	for id in Village.ids(): out[id] = Village.person(id).duel.duplicate(true)
	return out
const DUEL_TIER_NAMES=["","轻松","轻松","比较容易","比较容易","势均力敌","有些困难","有些困难","比较难","比较难","非常难"]
## 档位系数（隐藏，用户 2026-11-01）：村民的虫的属性总量＝同种同级、没培养过的野虫 × 系数。1～5 档按模拟标定：
## 刚抓的同种同级野虫胜率约 90%、70%、40%、20%、2%；6～10 档按新喂食规则标定（7 级）：没培养的野虫赢不了，
## 中等培养（个体七成、每项喂一半）对 6 档约三成、7 档约一成；满培养对 6～10 档约 97%、88%、64%、40%、13%。
## 开发定：11-10 按原目标重新标定（主管 2026-11-10，用户把待定事项交主管定；原件写的 0.89、0.96、1.06、1.09、1.22、1.28、1.34、1.40、1.46、1.52
## 在招表、打法、习性被动、喂养上限改过之后已经不准）。模拟口径（tools/test/battle_tier_calib.gd，7 级、16 种虫、每格 128 局）：
## 中等培养＝个体七成、每项喂上限的一半（7 点上限下轮流 4、3 点）、本种打法熟练度一半；满培养＝个体满、每项喂到上限 7 点、打法熟练度满。
## 实测：野虫对 1～5 档 91%、71%、40%、18%、2%，打 6 档 2%；中等培养对 6、7、8 档 18%、13%、7%；满培养对 5～10 档 94%、90%、90%、61%、36%、11%。
## 5 档 1.12 和 1.16 野虫都是 2%，取 1.12 给 6 档以上腾出递增的余地；满培养对 5 档就只有 94%，6 档要 97%、中等培养要三成，在系数递增下做不到，
## 6 档取 5 档之上最低的 1.13：6 档实测满培养 90%、中等 18%，低于原目标，受逐档递增限制，开发定接受（主管 2026-11-10）。7 档两个目标都对上。高档对手个体、喂养、打法熟练度都更高，同系数下更强，所以 6～9 档系数挨得近。
## 见 reports/battle_depth_20261109/20_难度档重新标定.md。
const DUEL_TIER_FACTORS=[1.0,0.90,0.95,0.99,1.03,1.12,1.13,1.155,1.165,1.20,1.27]
## 每周出场条件（开发定（用户 2026-11-09 授权））：抽一/二/三项为 60%/30%/10%；种类为普通70%、远古15%、融合15%。
const DUEL_RULE_OPTIONS={"kinds":[["normal"],["ancient"],["fused"]],"size":[{"size_max":0.55},{"size_max":0.75},{"size_min":1.0,"size_max":1.0},{"size_min":1.25}],"count":[1,2,3]}
const DUEL_KIND_WEIGHTS=[70,15,15]
## 全胜奖金（开发定（用户 2026-11-09 授权））：(100 + 60 × 难度档) × 出场只数。
static func duel_prize(tier: int, count: int) -> int: return (100+60*tier)*count
const DUEL_KIND_NAMES={"normal":"普通虫","ancient":"远古虫","fused":"融合虫"}
const SIZE_NAMES={0.55:"特小",0.75:"小型",1.0:"中型",1.25:"大型",1.5:"特大"}
## 喂虫（数值开发定（用户 2026-11-09 授权））：农场里只有蔬菜、水果、鱼三类能喂，每类负责两项（蔬菜血量、防御，水果速度、敏捷，
## 鱼攻击、耐久）。每种食物加两项：主属性是本类两项之一，副属性是其余五项之一，都由这种食物自己的编号定（以后加新食物，
## 老食物的效果不变）；点数看品质：普通 2、
## 银星 3、金星 4、紫星 5，主属性拿多的一半；变异作物都算紫星再多 1 点，6 点分三项各 2 点（第三项取下一项）。
## 每只虫一生最多喂 30 次、每项最多 Insects.NOURISH_CAP 点（主管 2026-11-10 改为 7 点）、1 点＝这项属性的 2%；喂食只加属性和好感，不给经验。
static var FEED_ATTRS: Array = T("FEED_ATTRS")
static var FEED_MAIN: Dictionary = T("FEED_MAIN")
static var FEED_POINTS: Array = T("FEED_POINTS")
## 2026-11-09 换成新物品：水果和果蔬（草莓、西瓜……）、野木莓、野葡萄算水果；蔬菜、谷物、山菜菌子算蔬菜；花和蜂蜜算花蜜；鱼算鱼。
static var FRUITY_FORAGE: Array = T("FRUITY_FORAGE")
static func feed_class(id: String) -> String:
	var meta=Economy.item_metadata_readonly(id)  # 只读（2026-11-15：界面数据每次重建都逐格查）
	var cls=str(meta.get("cls",""))
	if jelly_attr(id)!="": return "果冻"
	# 吸花蜜的虫吃花和蜂蜜（用户 2026-11-09）。
	if cls=="flower" or str(meta.get("name","")) in NECTAR_NAMES: return "花蜜"
	if cls=="fish": return "鱼"
	if id==INSECT_MEAT: return "虫肉"
	if cls in ["fruit","fruitveg"] or str(meta.get("name","")) in FRUITY_FORAGE: return "水果"
	if cls in ["veg","grain","forage"]: return "蔬菜"
	return ""
## 一份食物加哪几项、各几点；不能喂的返回空。
static func feed_profile(id: String, quality: int) -> Dictionary:
	var cls=feed_class(id)
	if cls=="": return {}
	if cls=="果冻": return {"class":cls,"points":{jelly_attr(id):JELLY_POINTS},"variant":false,"affection":2}
	var variant=str(Economy.item_metadata_readonly(id).get("category",""))=="crop_variant"
	var base=id.trim_prefix("mutant_") if variant else id
	# 2026-11-15 买卖卡顿修复：原来 items().has(base)，每格能喂的东西都把 1600 多件的物品表深拷贝一遍（界面数据重建约 2 毫秒）。
	if not Economy.has_item(base): return {}
	var at=base.sha256_text().substr(0,8).hex_to_int()
	var main=FEED_MAIN[cls][at%2]; var others=FEED_ATTRS.filter(func(a): return a!=main); var points={}
	var turn=int(at/2)
	if variant:
		points[main]=2; points[others[turn%5]]=2; points[others[(turn+1)%5]]=2
	else:
		var total=int(FEED_POINTS[clampi(quality,0,3)])
		points[main]=total-int(total/2); points[others[turn%5]]=int(total/2)
	return {"class":cls,"points":points,"variant":variant,"affection":feed_affection(id)}
## 喂食加的好感（开发定（用户 2026-11-09 授权））：价钱不影响点数，只影响好感——本类售价排在后三分之一 +2、中间 +3、
## 前三分之一 +5；变异作物算贵的。
static var _feed_prices := {}
static func feed_affection(id: String) -> int:
	var cls=feed_class(id)
	if cls=="": return 0
	if str(Economy.item_metadata(id).get("category",""))=="crop_variant": return 5
	if not _feed_prices.has(cls):
		var prices=[]
		for item in items():
			if feed_class(item)==cls and str(Economy.item_metadata(item).get("category",""))!="crop_variant": prices.append(int(Economy.item_metadata(item).get("source_sale_price",0)))
		_feed_prices[cls]=prices
	var price=int(Economy.item_metadata(id).get("source_sale_price",0)); var prices: Array=_feed_prices[cls]
	var share=float(prices.filter(func(p): return p<price).size())/maxf(1.0,float(prices.size()))
	return 5 if share>=2.0/3.0 else (3 if share>=1.0/3.0 else 2)
## 装饰品（用户 2026-11-02；2026-11-09 换成新物品，开发定）：家具 100 件摆在家里，室外装饰 40 件和路面 12 种摆在农场空地（像设备一样可收回），
## 墙纸 20、地板 20 整屋替换（换下的退回背包，默认样子不退）。在森田木工坊买（价格见总表）；路面、篱笆也能自己做。落地家具挡路（2026-11-10，见 decor_kind）。
## 占地按名字定（床、地毯 2×2，桌、柜、架、沙发、屏风 2×1，别的 1×1）；地图上的家具图还没缩好，先用色块，背包和商店用新图标。
## 三年生活评价的四档纪念品（世界观 §七.4，2026-11-07；不卖）和虫子标本框照旧。
const DECOR_COLORS={"furniture":"8a5a3a","decor":"9a7a4a","wallpaper":"ece4d4","floor":"b88a5a","path":"b0a890"}
const DECOR_PLACES={"furniture":"indoor","decor":"outdoor","wallpaper":"wall","floor":"floor","path":"outdoor"}
static var DECOR_RUG_IDS: Array = T("DECOR_RUG_IDS")
static var BED_PREFIX: String = T("BED_PREFIX")
static var DECOR_WALL_IDS: Array = T("DECOR_WALL_IDS")
static var DECOR_SIZE_WORDS: Array = T("DECOR_SIZE_WORDS")
static var DECOR := _decor()
## 床按比例尺加长（2026-11-21）：旧家具在物品表写了占地的照表（木床、双层床、被褥 2×3），其余按名字。
static func _pair_size(s: Array) -> Array: return [int(s[0]),int(s[1])]
static func _decor_size(name: String) -> Array:
	for row in DECOR_SIZE_WORDS:
		for w in row[0]:
			if w in name: return row[1].duplicate()
	return [1,1]
static func _decor() -> Dictionary:
	var out={}
	var doc=Catalog.doc()
	for key in doc.items:
		var e=doc.items[key]
		if not DECOR_PLACES.has(e.cls): continue
		if e.has("style"):
			# 新家具装饰（2026-11-10，物品表 config/items_v2.json）：占地、摆放层、地图版照索引；unlock 是木工坊上架批次，shop 是在别的店卖。
			var row={"name":str(e.name),"price":int(e["buy"]),"place":"outdoor" if e.get("outdoor",false) else "indoor","size":[int(e["size"][0]),int(e["size"][1])],
				"color":DECOR_COLORS[e.cls],"art":"res://"+str(e["map"]),"layer":str(e["layer"]),"set":str(e.get("set_name","")),"dirs":int(e.get("dirs",1))}
			if e.has("unlock"): row.unlock=str(e.unlock)
			if e.has("shop"): row.shop=str(e.shop)
			if e.has("prize"): row.reward=true; row.prize=str(e.prize)
			out[str(e.rid)]=row
			continue
		out[str(e.rid)]={"name":str(e.name),"price":int(e.get("buy",int(e.get("price",0))*2)),"place":DECOR_PLACES[e.cls],"size":[1,1] if e.cls!="furniture" else (_pair_size(e["size"]) if e.has("size") else _decor_size(str(e.name))),"color":DECOR_COLORS[e.cls]}
		if e.has("layer"): out[str(e.rid)]["layer"]=str(e["layer"])
		# 上一批家具、装饰的地图版（2026-11-10，母版按 tools/art/items_20261110/old_map_widths.json 的宽缩的）：有图就画图，占地、摆放层、价格不动。
		if e.has("map") and e.cls in ["furniture","decor"]: out[str(e.rid)]["art"]="res://"+str(e["map"])
	# 虫子标本框、三年生活评价的纪念品、自己家原来固定的储物箱和制作台（不卖，新档旧档照默认位置送一件）：表 EXTRA_DECOR。
	var extra: Dictionary=T("EXTRA_DECOR")
	for id in extra: out[id]=extra[id].duplicate(true)
	# 锻炼器材（用户 2026-11-09 确认：一种器材练一种打法，摆在家里对着它让虫每天练一次；价格、大小、颜色暂定）和
	# 斗虫奖杯摆件（斗虫馆、斗虫大会、限定挑战的奖励；不卖）。名字在物品总表 Catalog.BATTLE_DECOR，色块占位等出图。
	# 祖父母线的遗物摆件（2026-11-12）：屋里摆的 1 格小件，不卖；图是 assets/items/keepsake/<编号>_map.png。
	for id in Catalog.KEEPSAKE_DECOR:
		out[id]={"name":Catalog.name_of(id),"price":0,"place":"indoor","size":[1,1],"color":"9a7a5a","reward":true,"art":"res://assets/items/keepsake/%s_map.png" % id}
	for id in BATTLE_DECOR:
		var info: Dictionary=BATTLE_DECOR[id].duplicate()
		info["name"]=Catalog.name_of(id); info["place"]="indoor"
		if not info.has("size"): info["size"]=[1,1]
		if not info.has("price"): info["price"]=0; info["reward"]=true
		out[id]=info
	# 虫箱（2026-11-12，runtime/insect_boxes.gd）：家具，屋里按占地摆、农场按设备摆（box 标记；machines() 里也登记）；没有图先画色块。
	for box in BoxLayout.all_items():
		var size: Array = InsectBoxes.TIERS[box.tier].size
		var buy: int = InsectBoxes.price(str(box.kind), str(box.tier))
		var row := {"name":Catalog.name_of(str(box.id)),"price":buy,"place":"indoor","size":[int(size[0]),int(size[1])],"color":str(BoxLayout.COLORS.get(box.kind,"9a8060")),"box":true}
		# 外观图（虫子会话切的，assets/items/insect_boxes/<编号>_map.png，宽按每格 64 源像素、底边对齐占地下沿）；旧虫箱 2026-11-15 有了自己的
		# insect_box_old_map.png（原来借沙土小箱的）；没有图画色块
		var art_name: String = "insect_box_old" if box.kind=="old" else str(box.id)
		var art_path := "res://assets/items/insect_boxes/%s_map.png" % art_name
		if ResourceLoader.exists(art_path): row["art"]=art_path
		if buy>0: row["shop"]="ahu_insect_shop"
		else: row["reward"]=true
		out[str(box.id)]=row
	# 色块占位换成补画的摆设图（2026-11-10，art_work/items_20261110；主管定）：还没有图的按 Catalog.legacy_art 找地图版，
	# 同名同位置换掉色块，占地、摆放层、价格都不动；找不到的照旧画色块。
	for id in out:
		if out[id].has("art"): continue
		var legacy_map=str(Catalog.legacy_art(str(id)).get("map",""))
		if legacy_map!="": out[id]["art"]=Catalog.ITEMS_DIR+legacy_map
	for id in out: out[id]["kind"]=_decor_kind_of(str(id),out[id])
	return out
## 家具在家里怎么摆（2026-11-10）：block 落地、挡路；surface 落地、挡路，上面能放小件（桌、柜、几、架、台）；
## rug 地毯（不挡路，能压在落地家具下面）；wall 挂在后墙（不挡路）；top 摆在桌柜上的小件。旧家具没有摆放层的按名字认地毯、桌柜。
static func _decor_kind_of(id: String, info: Dictionary) -> String:
	var layer=str(info.get("layer","")); var n=str(info.get("name",""))
	if id in DECOR_WALL_IDS: return "wall"
	if layer=="贴地" or (layer=="" and (id in DECOR_RUG_IDS or "毯" in n or "地席" in n)): return "rug"
	if layer in DECOR_WALL_LAYERS: return "wall"
	if layer in ["桌面摆设","家具表面"]: return "top"
	if layer=="矮桌": return "surface"
	if id.begins_with(BED_PREFIX) or n.ends_with("床") or n.ends_with("床台") or n.ends_with("灯"): return "block"
	for w in ["桌","柜","几","架","台","箪笥"]:
		if w in n: return "surface"
	return "block"
## 家里格子上存的是编号，转了向的后面带“@方向”（left、right、up；朝下不带）。
static func decor_item(value: Variant) -> String: return str(value).get_slice("@",0)
static func decor_dir(value: Variant) -> String:
	var v=str(value)
	return v.get_slice("@",1) if v.contains("@") else "down"
static func decor_kind(value: Variant) -> String: return str(DECOR.get(decor_item(value),{}).get("kind","block"))
## 能转的方向：有四向地图版的（椅子、床、卡座）四个方向，别的只朝下。
static func decor_dirs(id: String) -> Array: return ["down","up","left","right"] if int(DECOR.get(id,{}).get("dirs",1))>=4 else ["down"]
## 占地（格）：转向左右的宽深对调。
static func decor_size(value: Variant) -> Vector2i:
	var s: Array=DECOR.get(decor_item(value),{}).get("size",[1,1])
	return Vector2i(int(s[1]),int(s[0])) if decor_dir(value) in ["left","right"] else Vector2i(int(s[0]),int(s[1]))
## 地图版（按方向）：没有图的为 ""。
static func decor_art(value: Variant) -> String:
	var art=str(DECOR.get(decor_item(value),{}).get("art",""))
	return art.replace("_down_map","_%s_map" % decor_dir(value)) if art!="" and decor_dir(value)!="down" else art
## 一层楼的家具：[{key, value, id, rect（格子）, kind}]。
static func decor_pieces(home: Variant) -> Array:
	var out=[]
	if not home is Dictionary: return out
	for key in home:
		var k=str(key)
		out.append({"key":k,"value":str(home[key]),"id":decor_item(home[key]),"kind":decor_kind(home[key]),
			"rect":Rect2i(Vector2i(int(k.get_slice(",",0)),int(k.get_slice(",",1))),decor_size(home[key]))})
	return out
## 这季节日的纪念品（节日小游戏做完后随信寄来，2026-11-10）：没有为 ""。
static func festival_prize(season: String) -> String:
	for id in DECOR:
		if str(DECOR[id].get("prize",""))=="festival:"+season: return str(id)
	return ""
## 能睡的床：原来的 decor_bed，加上名字以“床”“床台”结尾的家具（新家具 8 张床；床尾凳不算）。
static func is_bed(value: String) -> bool:
	var id=decor_item(value)
	if id.begins_with(BED_PREFIX): return true
	var n=str(DECOR.get(id,{}).get("name",""))
	return DECOR.get(id,{}).get("place","")=="indoor" and (n.ends_with("床") or n.ends_with("床台"))
## 挂在后墙上的新装饰（墙面、吊挂、门面）：只能摆在贴着后墙的那格，画在墙上。
const DECOR_WALL_LAYERS=["墙面","吊挂","门面"]
## 上一批家具里该挂墙的（2026-11-10，清单 tools/art/items_20261110/wall_items.json；开发定·暂定）：物品表没有摆放层，按编号判成挂墙，
## 只能挂在后墙那一排、不挡路、画在墙面上。吊灯、风铃、吊兰也按挂墙算（贴着后墙从上面吊下来），屋子中间吊的以后要做再另加一层。
## 神龛、蚊帐、穿衣镜、小黑板的图是落地的（村民屋里的神龛也是落地摆），照旧落地。
## （挂墙的编号清单在表的 DECOR_WALL_IDS，变量在 DECOR 前面声明：静态变量按顺序初始化，_decor() 要用。）
const BATTLE_DECOR={
	"train_post":{"price":800,"color":"8d6a43","train":"assault"},"train_weight":{"price":800,"color":"6f6a62","train":"guard"},
	"train_wheel":{"price":800,"color":"b0905c","train":"skirmish"},"train_rope":{"price":800,"color":"9b7b52","train":"grapple"},
	"trophy_master":{"color":"d9b648"},"trophy_cup_gold":{"color":"e2c24a"},"trophy_cup_silver":{"color":"c7ccd2"},"trophy_cup_bronze":{"color":"b07a45"},
	"trophy_ch_tiny":{"color":"a8c28a"},"trophy_ch_shell":{"color":"8a6a48"},"trophy_ch_blade":{"color":"9aa6b0"},"trophy_ch_wing":{"color":"8ab6d8"},
	"trophy_ch_venom":{"color":"8a6aa8"},"trophy_ch_native":{"color":"7a9a5a"},"trophy_ch_solo":{"color":"c89a6a"},"trophy_ch_kin":{"color":"b8a07a"},
	"trophy_ch_fused":{"color":"a07ab8"},"trophy_golden_tub":{"color":"e8c84a","size":[2,1]}}
const HOME_DEFAULT={"wall":"d8c8a8","floor":"c8a878"}
## 宠物训练玩具（价格开发定（用户 2026-11-09 授权））：田所牧场卖；皮球（原宠物玩具）走商店原有的货架。
## 寻宝（开发定（用户 2026-11-09 授权））：每张户外地图每天埋东西的概率随嗅嗅布袋训练度 0→100 从 10% 到 25%；物品按下面权重抽取。
## 2026-11-15 规则表统一：几率和挖出的东西在 config/reward_rules.json 的 pet_dig。
static var PET_TREASURE_CHANCE: Array = RuleTables.rewards().pet_dig.chance.map(func(x): return float(x))
# 2026-11-10 主管定（开发定·暂定）：面子、玻璃弹珠、铁皮玩具车（旧时的小玩具，原来没有来源）也能被宠物刨出来，权重各 1；钓鱼宝箱另给。
static var PET_TREASURE_ITEMS: Array = RuleTables.rewards().pet_dig.items.map(func(r): return str(r.item))
static var PET_TREASURE_WEIGHTS: Array = RuleTables.rewards().pet_dig.items.map(func(r): return int(r.weight))
## 2026-11-09：逗猫棒（原信封玩具）、嗅嗅布袋的名字和价格跟新物品表。
static var PET_TOYS := _pet_toys()
## 名字空着的照物品表的名字和 buy。
static func _pet_toys() -> Dictionary:
	var out={}; var rows: Dictionary=T("PET_TOYS")
	for id in rows: out[id]=[str(rows[id][0]),int(rows[id][1])] if str(rows[id][0])!="" else [Catalog.name_of(id),int(Catalog.item(id).get("buy",int(rows[id][1])))]
	return out
const HOME_TILES=Vector2i(20,14) ## 0 级家里 20×14 格；各级的格局在 runtime/home_layout.gd（2026-11-09 起，home_tiles 只给旧代码估大小用）
static func home_tiles(level: int) -> Vector2i:
	return preload("home_layout.gd").size(clampi(level,0,3))
## 房子 2、3 级的前置（档案 house_lv2、house_lv3）由解锁条件那边接；这里只管按顺序升级、当场完工、家变宽。
## 玩法随惊蛰宫修复逐步开放（用户 2026-11-02，顺序暂定，以后再调）：玩法 → 要先修好的那一处。
## 开局就有：捕捉、喂食、练习赛、斗虫馆、繁殖；山门开祭坛与试炼之窟、试炼之窟第 20 层学古虫复苏箱（原有）。
## 古虫复苏箱（用户 2026-11-09）：修好惊蛰宫宝物殿（古时候的琥珀和标本收在这里）后学会，原来是打过试炼之窟第 20 层。
static var UNLOCKS: Dictionary = T("UNLOCKS")
static var UNLOCK_NAMES: Dictionary = T("UNLOCK_NAMES")
## 重复的含虫碎块卖的钱（暂定）。
const AMBER_PIECE_PRICE=300
static func temple_name(id: String) -> String:
	for row in TEMPLE_REGIONS:
		if row[0]==id: return str(row[1])
	return id
## 养蛊瓮（封瓮3天为开发定（用户 2026-11-09 授权），资格与成长照原件）：同体型、同类（普通、远古、融合）、都是 1 级的成虫 min～max 只，封 days 天；
## 活下来的那只成长加速 15%、得「蛊王」标记；一只虫一生只能进一次瓮。
const GU_JAR={"min":3,"max":6,"days":3}
## 虫子标记（用户 2026-11-01）：以后的标记加在这里。
const INSECT_MARKS={"gu_king":["蛊王","在养蛊瓮里斗到最后的那只"],"well_fed":["精养","六项都喂满了"]}
## 异色（概率开发定（用户 2026-11-09 授权））：新得到的虫（融合除外）有这么大的机会是异色。
const SHINY_CHANCE=0.005
## 斗虫虫包（用户 2026-11-01，格数与价格开发定（用户 2026-11-09 授权），斗虫用品店卖；商店也暂定）：第一次得到虫子时送小虫包。
## 虫箱容量（2026-11-11 主管定，开发定·暂定）：虫箱最多放这么多只，多出来的新虫自动进仓库（不参与每天的计算），在虫箱界面和仓库互换。
## 第三版 100 种，集齐每种一只要用到仓库。
const INSECT_BOX_CAP=60
const INSECT_BAGS={"small":{"name":"小虫包","slots":3,"price":500},"medium":{"name":"中虫包","slots":5,"price":1500},"large":{"name":"大虫包","slots":8,"price":4000}}
## 见面礼（2026-11-12 开局与玩法解锁：捉虫从这里解锁）：第一次在店里见到店主时送。items 顺带的东西（已有的不重复给），
## insect_kit 同时给捉虫套件（会话 _grant_insect_kit）。台词暂定，村民会话之后润色。
## insect_bag 当面一并送随身虫包（用户 2026-11-13：原来是第一次捉到虫时悄悄自动送；已有虫包的不重复给，没领网先捉到虫的照旧自动送）。
static var NPC_GIFTS: Dictionary = T("NPC_GIFTS")
# 档案 §15 斗虫馆训练师 (at Ahu's shop) and §18 斗虫大会 (summer 20, the three rounds run back to back
# as one seven-insect ladder). Rival IVs, quality and nature follow capture generation and 2-4 star growth
# is interpolated (both provisional); a prize is paid once a day (provisional). 试炼之窟 trials (档案 §12)
# are fought on their floor; floor 100 pays the final reward (10000G, ruby ×3).
## 训练师、斗虫大会、试炼考验者的难度档（用户 2026-11-02 重调，暂定）：与村民斗虫同一套（培养程度＋隐藏系数），
## 等级照设定（超过 10 级按 10 级）；斗虫大会按出场顺序（小林、阿紫、老金）；试炼第 n 层为 2+n/10 档，最高 10 档。
static var TRAINER_TIERS: Dictionary = T("TRAINER_TIERS")
static func trainer_tier(trainer: String, index: int) -> int:
	if TRAINERS.get(trainer,{}).has("trial"): return mini(10,2+int(TRAINERS[trainer].trial)/10)
	var tier=TRAINER_TIERS.get(trainer,5)
	return int(tier[clampi(index,0,tier.size()-1)]) if tier is Array else int(tier)
## 训练师的出招倾向（开发定（用户 2026-11-09 授权））：只调这位训练师的虫在斗盆里的战术 AI 倾向（0～1 之间截断），
## 不是虫的性格，也不进存档；斗虫大会按出场顺序：小林（0～1）、阿紫（2～3）、老金（4～6）。以后段位赛取代训练师时改用打法。
## 锻炼（用户 2026-11-09 确认，数值暂定）：每只虫每天练一次，和喂食互不影响；练一次给少量经验，再加这种打法的熟练度（0～100）。
## 打法要练过（熟练度 > 0）才能在斗虫时选，熟练度越高越管用（斗虫核心按熟练度 ÷ 100 生效）。
## 数在 config/balance.json 的 INSECT_TRAINING（2026-11-15 规则表统一）。
static var TRAIN_GAIN: int = int(RuleTables.balance().INSECT_TRAINING.gain)
static var TRAIN_XP: int = int(RuleTables.balance().INSECT_TRAINING.xp)
const PLAYSTYLE_NAMES={"assault":"猛攻","guard":"稳守","skirmish":"游击","grapple":"缠斗"}
static func train_gear(style: String) -> String:
	for id in DECOR:
		if str(DECOR[id].get("train",""))==style: return id
	return ""
static var TRAINER_LEAN: Dictionary = T("TRAINER_LEAN")
static func trainer_temper(trainer: String, index: int) -> Dictionary:
	var lean=TRAINER_LEAN.trial if TRAINERS.get(trainer,{}).has("trial") else TRAINER_LEAN.get(trainer,{})
	if lean is Array: return lean[clampi(index,0,lean.size()-1)].duplicate() if not lean.is_empty() else {}
	return lean.duplicate()
static var TRAINERS: Dictionary = T("TRAINERS")
## 档案 §6 wild forage as orchard-domain points: one point per spot and season ("<spot>.<season>").
## 野生物产按地方分池（2026-11-09 换成新物品，开发定，用户 2026-11-09 授权）：名单是新物品总表的 30 种野外采集，
## 每件能长在哪些地图、哪几季写在总表 forage（季节照日本实况）；每个点每季固定出一种，
## 从这张图这一季能长的里按点位编号挑（同一张图几处点出的不一样），这一季一样都没有就不出；一次捡 1 个、普通品质。
## 旧档的灵芝点照旧全年出灵芝。
static var _forage_cache := {}
static var _forage_cache_size := -1
static var _forage_options_cache := {}
## 这张图这一季能长的野外采集（编号排好序）。
static func forage_options(area: String, season: String) -> Array:
	var key=area+"|"+season
	if not _forage_options_cache.has(key):
		var doc=Catalog.doc(); var options=[]
		for k in doc.items:
			var e=doc.items[k]
			if e.cls=="forage" and e.has("forage") and area in e.forage.areas and season in e.forage.seasons: options.append(str(e.rid))
		options.sort()
		_forage_options_cache[key]=options
	return _forage_options_cache[key]
static func _forage_choice(area: String, season: String, spot: String) -> String:
	var options=forage_options(area,season)
	if options.is_empty(): return ""
	return options[(spot+"|"+season).sha256_text().substr(0,8).hex_to_int()%options.size()]
## 采集点今天出什么（2026-11-11 主管定：每天在这张图这一季能长的几样里随机出一样，原来一个点一季固定一样）：
## 按存档、点位、日子定，同一天读档不变。forage() 里登记的那一样只用来认点位和季节（存档核对按它），采到的换成这一样；
## 这张图这一季一样都没有、或是灵芝点和旧采集点，为 ""（照旧出登记的那一样）。
static func forage_today(spot: String, season: String, identity: String, day: int) -> String:
	var row: Array=ClearMap.NEW_FORAGE_SPOTS.get(spot,[])
	if row.is_empty() or str(row[3])=="lingzhi": return ""
	var options=forage_options(str(row[0]),season)
	if options.is_empty(): return ""
	return str(options[("%s|forage_day|%s|%d" % [identity,spot,day]).sha256_text().substr(0,8).hex_to_int()%options.size()])
## 一个采集点这一季出什么（这张图这一季没有能长的为 ""）。
static func forage_item(spot: String, area: String, season: String) -> String:
	return _forage_choice(area,season,spot)
static func forage() -> Dictionary:
	# 运行时的采集点表（测试的旧世界会换成旧点位，第 5 项是它原来在哪张图，按那张图挑东西）；表换了就重算。
	if _forage_cache.is_empty() or _forage_cache_size!=ClearMap.FORAGE_SPOTS.size():
		_forage_cache={}; _forage_cache_size=ClearMap.FORAGE_SPOTS.size()
		for table in [ClearMap.FORAGE_SPOTS,ClearMap.NEW_FORAGE_SPOTS]:
			for spot in table:
				if str(table[spot][3])=="lingzhi":
					var herb=ItemNames.id("灵芝","lingzhi")
					if herb!="":
						_forage_cache[spot]={"item":herb,"seasons":["spring","summer","autumn","winter"],"quantity":1,"quality":[1,0,0,0]}
						continue
				for season in ["spring","summer","autumn","winter"]:
					var item=forage_item(spot,str(table[spot][4] if table[spot].size()>4 else table[spot][0]),season)
					if item!="": _forage_cache[spot+"."+season]={"item":item,"seasons":[season],"quantity":1,"quality":[1,0,0,0]}
	return _forage_cache.duplicate(true)
static func forage_point(spot: String, season: String) -> String:
	var row=ClearMap.FORAGE_SPOTS.get(spot,ClearMap.NEW_FORAGE_SPOTS.get(spot,[]))
	if row.is_empty(): return ""
	return spot+"."+season
static func orchard_plots() -> Array:
	# Six host-authored, separated orchard sites, not client placement claims.
	return ["orchard_01","orchard_02","orchard_03","orchard_04","orchard_05","orchard_06"]
static func livestock() -> Dictionary:
	# Source §5: 8 animals, chicken800/cow1500, sheep remains locked.
	# 抚摸好感+15为开发定（用户 2026-11-09 授权）；随机种子策略不在本清单范围。
	# 2026-11-09 新物品表没有大号鸡蛋、大号牛奶：核心默认值里大号产物已去掉（core/livestock_domain.gd）。
	return Livestock.defaults()
static func animal_names() -> Dictionary: return {"chicken":"鸡","cow":"牛","sheep":"羊"}
static func crops() -> Dictionary: return Economy.crops()
static func plots() -> Dictionary:
	var d={}
	for i in 24: d["plot_%02d" % (i+1)]={"cultivable":true}
	return d
static func commerce() -> Dictionary: return Economy.commerce()
# 档案 §11 工具升级（用户 2026-11-16 定：七级改五级，照星露谷）：普通、铜、铁、金、铂（用户 2026-11-18 统一显示名；原来的银、钨级去掉，
# 银矿石、钨矿石留着卖钱和做东西）。每级要钱和 5 块矿石（铜、铁、金、钛矿石，见总表 tool_upgrades）。
# 金级（第 3 级）要先完成黑川源藏的 3 心心愿（WISH_UNLOCKS 的 gold_tools）；铂级（最高级）要到过试炼之窟第 60 层
# （都由会话核对，常量名沿用 PLATINUM_TOOL_FLOOR）。旧档的银级读档时降成铁、钨级降成金（GameSession 存档迁移）。
static var TOOL_UPGRADES := _tool_upgrade_rows()
static func _tool_upgrade_rows() -> Array:
	var rows=[]
	var ups=Catalog.doc().get("tool_upgrades",{})
	for lv in range(1,TOOL_LEVEL_NAMES.size()):
		var u=ups.get(str(lv),{})
		rows.append([int(u.get("gold",0)),Catalog.ref(str(u.get("material",""))),int(u.get("count",5))])
	return rows
const TOOL_LEVEL_NAMES=["普通","铜","铁","金","铂"]
## 旧七级（普通、铜、铁、银、金、钨、钛）→ 新五级：银降成铁、钨降成金（用户 2026-11-16：向下归并）。
const TOOL_LEVEL_FROM_SEVEN=[0,1,2,2,3,3,4]
## 金级是第几级（升到这一级要黑川源藏的心愿）。
const GOLD_TOOL_LEVEL=3
## 九曲旧矿第 k 段（1～6）出的矿石：铜、铁、银、金、钨、钛（runtime/old_mine.gd）；升级工具用其中的铜、铁、金、钛。
static var TOOL_ORES: Array = T("TOOL_ORES")
static func tool_ore(k: int) -> String:
	return str(TOOL_ORES[clampi(k,1,TOOL_ORES.size())-1])
const PLATINUM_TOOL_FLOOR=60
## 档案 §11 锄头、水壶作用格（用户 2026-11-16 定，照星露谷）：普通 1 格、铜一行 3 格、铁一行 5 格、金面前 3×3、铂面前 3 宽 6 深。
## 实际游戏里按住蓄力打（charge_tiles，最多蓄到工具等级那一档）；这里给出某一级满蓄时除了面前那格以外的格子。
static func tool_tiles(tile: Vector2i, step: Vector2i, level: int) -> Array:
	if step==Vector2i.ZERO: return []
	return charge_tiles(tile,step,clampi(level,0,CHARGE_SHAPES.size()-1)).slice(1)
static func tool_area_is_square(level: int) -> bool:
	return int(CHARGE_SHAPES[clampi(level,0,CHARGE_SHAPES.size()-1)][0])>1
## 工具手感（2026-11-12 用户要参考星露谷：能空挥、升级后按住蓄力扩大范围、镰刀割一片；开发定·暂定，交数值会话复核）。
## 蓄力范围：锄头、水壶第 c 档 [宽, 深]——1 格、一行 3 格、一行 5 格、3×3、3 宽 6 深（用户 2026-11-16 定五级，照星露谷）；
## 最多能蓄到工具等级那一档（普通工具不能蓄）。
const CHARGE_SHAPES=[[1,1],[1,3],[1,5],[3,3],[3,6]]
const CHARGE_TOOLS=["hoe","watering_can"]
const CHARGE_TIME=0.6  ## 按住多久升一档（秒）
static func max_charge(tool_id: String, level: int) -> int:
	return clampi(level,0,CHARGE_SHAPES.size()-1) if tool_id in CHARGE_TOOLS else 0
## 蓄力第 charge 档打到哪些格：从 tile 开始沿面朝方向 step 往前排，起点那格排第一个。
static func charge_tiles(tile: Vector2i, step: Vector2i, charge: int) -> Array:
	if step==Vector2i.ZERO: return [tile]
	var shape: Array=CHARGE_SHAPES[clampi(charge,0,CHARGE_SHAPES.size()-1)]
	var side=Vector2i(absi(step.y),absi(step.x))
	var out=[tile]
	for row in int(shape[1]):
		for col in range(-(int(shape[0])/2),int(shape[0])/2+1):
			var t=tile+step*row+side*col
			if not t in out: out.append(t)
	return out
## 挥一下扣多少体力：空挥（前面没东西）锄头、斧头、镐子照样扣，镰刀、捕虫网、水壶空挥不扣；蓄力每多一档再加一份。
static var SWING_STAMINA: Dictionary = T("SWING_STAMINA")
static var CHARGE_STAMINA: Dictionary = T("CHARGE_STAMINA")
## 镰刀割一片：人站的那格往面前数第 1、2 排，每排左中右 3 格（约 3×2 的扇形）。
static func sickle_tiles(player_tile: Vector2i, step: Vector2i) -> Array:
	if step==Vector2i.ZERO: step=Vector2i.DOWN
	var side=Vector2i(absi(step.y),absi(step.x))
	var out=[]
	for row in [1,2]:
		for col in [0,-1,1]: out.append(player_tile+step*row+side*col)
	return out
static func tool_upgrades() -> Dictionary:
	var tools={}
	for id in ["hoe","watering_can","axe","pickaxe","net","rod"]:
		tools[id]=[]
		for row in TOOL_UPGRADES: tools[id].append({"money":row[0],"items":{row[1]:row[2]}})
	return tools
# 料理（2026-11-09 换成新物品，开发定）：总表 100 道菜，做法 82 道（开局会 10 道，其余在松原杂货店买菜谱纸，村民来信也会附），
# 17 道只在花井餐馆点（买来就吃，不能自己做），刨冰用刨冰机做。体力是总表的 energy。
# 厨具（游戏档案 §8，房子等级）：炸、煎、炒、天妇罗、饺子用平底锅，蒸用蒸笼，焗、派、面包、蛋糕用烤箱，锅物、炖菜用砂锅，甜点用甜品台；开局会的不用厨具。
# 料理效果（开发定）：有鱼的收线稳（张力 -0.2），有蛋、肉、豆腐的镐子力气 +1，有菌子、山菜的捕虫成功率 +10%，甜的走路快 10%，
# 别的锄头、水壶体力 -1；体力 60 以上的持续 4 小时，其余 2 小时；开局会的家常菜没有效果。
static var COOKWARE: Dictionary = T("COOKWARE")
static var COOKWARE_WORDS: Array = T("COOKWARE_WORDS")
static var SWEET_WORDS: Array = T("SWEET_WORDS")
static var PROTEIN_WORDS: Array = T("PROTEIN_WORDS")
static var DISHES := _dishes()
static func _dish_buff(name: String, ings: Dictionary, energy: int) -> Array:
	var minutes=240 if energy>=60 else 120
	var cls={}
	for r in ings:
		var e=Catalog.item(str(r))
		cls[str(e.get("cls",""))]=true
		if str(e.get("name","")) in SWEET_WORDS: cls["sweet"]=true
	if cls.has("fish"): return ["fishing_tension",-0.2,minutes]
	if cls.has("product") or PROTEIN_WORDS.any(func(w): return w in name): return ["pickaxe_power",1,minutes]
	if cls.has("forage"): return ["capture_rate",0.1,minutes]
	if cls.has("sweet") or cls.has("fruit") or cls.has("fruitveg"): return ["move_speed",0.1,minutes]
	return ["tool_stamina",-1,minutes]
static func _dishes() -> Array:
	var rows=[]
	var doc=Catalog.doc()
	for key in doc.items:
		var e=doc.items[key]
		if e.cls!="food": continue
		var recipe=doc.get("recipes",{}).get(key,{})
		var ings=Catalog.refs(recipe.get("in",{})) if not recipe.is_empty() else null
		var learn=str(e.get("learn","start"))
		var cookware=""
		if ings!=null and learn!="start":
			for row in COOKWARE_WORDS:
				for w in row[1]:
					if cookware=="" and w in str(e.name): cookware=row[0]
		var buff=[] if learn=="start" or ings==null else _dish_buff(str(e.name),ings,int(e.get("energy",30)))
		if learn in ["restaurant","machine"]: ings=null
		rows.append([str(e.rid),ings,cookware,int(e.get("energy",30)),buff,learn=="start"])
	return rows
static func cooking_recipes() -> Dictionary:
	var out={}
	for row in DISHES:
		if row[1]==null: continue
		var recipe={"kind":"cook","basic":row[5],"cost":{"items":row[1].duplicate()},"reward":{"items":{row[0]:1}}}
		if row[2]!="": recipe["kitchen"]=row[2]
		out[row[0]]=recipe
	return out
static var _dish_foods_cache := {}
static func dish_foods() -> Dictionary:
	if _dish_foods_cache.is_empty():
		for row in DISHES:
			_dish_foods_cache[row[0]]={"stamina":int(row[3])*FOOD_STAMINA_SCALE,"buff":{} if row[4].is_empty() else {"effect":row[4][0],"value":row[4][1],"minutes":row[4][2]}}
		# 按主料分的成品里能吃的（“刨冰（草莓）”）和原成品一样吃。
		for base in _dish_foods_cache.keys():
			for made in Catalog.made_family(str(base)):
				if not _dish_foods_cache.has(made): _dish_foods_cache[made]=_dish_foods_cache[base].duplicate(true)
	return _dish_foods_cache.duplicate(true)
# 档案 §10 森田木工房房子升级 1–3 级（料理台等级 = 房子等级）.
static var HOUSE_UPGRADES: Array = T("HOUSE_UPGRADES")
static var _production_cache := {}
static func production() -> Dictionary:
	if _production_cache.is_empty():
		var kitchen={}
		for id in COOKWARE: kitchen[id]={"level":COOKWARE[id],"cost":{"items":{id:1}}}
		var recipes=cooking_recipes()
		for machine in MACHINES: recipes[machine]={"kind":"craft","basic":not craft_learn(machine).begins_with("shop"),"cost":{"items":MACHINES[machine].cost.duplicate()},"reward":{"items":{machine:1}}}
		for id in CRAFT_RECIPES: recipes[id]={"kind":"craft","basic":not str(CRAFT_RECIPES[id].learn).begins_with("shop"),"cost":{"items":CRAFT_RECIPES[id].cost.duplicate()},"reward":{"items":{id:int(CRAFT_RECIPES[id].yield)}}}
		for id in CHESTS: recipes[id]={"kind":"craft","basic":not craft_learn(id).begins_with("shop"),"cost":{"items":_craft_cost(Catalog.name_of(id))},"reward":{"items":{id:1}}}
		for id in FARM_EQUIPMENT: recipes[id]={"kind":"craft","basic":not craft_learn(id).begins_with("shop"),"cost":{"items":_craft_cost(Catalog.name_of(id))},"reward":{"items":{id:1}}}
		for sprinkler in SPRINKLERS: recipes[sprinkler]={"kind":"craft","basic":not craft_learn(sprinkler).begins_with("shop"),"cost":{"items":SPRINKLERS[sprinkler].cost.duplicate()},"reward":{"items":{sprinkler:1}}}
		# 没有材料的（饲养箱这些旧设备照旧开局就会）；空材料的配方去掉。
		for id in recipes.keys():
			if recipes[id].cost.get("items",{}).is_empty(): recipes.erase(id)
		_production_cache={"items":items().keys(),"house":HOUSE_UPGRADES.duplicate(true),"tools":tool_upgrades(),"kitchen":kitchen,"devices":{},"foods":dish_foods(),"recipes":recipes}
	return _production_cache.duplicate(true)
## 只读取用，不复制（调用方不能改；2026-11-14 卡顿修复）。
static func production_readonly() -> Dictionary:
	if _production_cache.is_empty(): production()
	return _production_cache
static func village() -> Dictionary: return Village.config()
## 存档指纹里只算村民名单和资料版本（2026-11-07）：存档只记交谈记录，日程、地点、站位改了不该让旧档作废。
static func village_fingerprint() -> Dictionary: return {"version":int(village().get("version",1)),"people":Village.ids()}
static func social() -> Dictionary: return Village.social_config()
static func gift_policy() -> Dictionary:
	# 能送的物品类别（开发定，用户 2026-11-09 授权）：照礼物类别表（config/villagers.json 的 gift_rules，新表 cls、旧表 category 都列着），
	# 工具、机器、家具、种子、衣服不能送；items 是以前就能送、不在这些类别里的几样（新物品表没有通用的“饭”meal）。
	return {"categories":Village.gift_classes(),"items":T("GIFT_ITEMS"),"status":"gift_rules_categories","provisional_items":[]}
## Record shape of an insect (part of the save fingerprint).
static func bug(uid: String) -> Dictionary:
	var b={"id":uid,"species":InsectLife.species().keys()[0] if not InsectLife.species().is_empty() else "","element":"刃","adult":true,"level":1,"affection":0,"stars":1,"stats":{},"fed":{},"growth":{},"skills":[]}
	for a in Insects.ATTRS:
		b.stats[a]=10; b.fed[a]=0; b.growth[a]=1.0
	return b
static func fishing_rules() -> Dictionary: return FarmFishing.configuration()
static func fishing_sites() -> Dictionary: return FarmFishing.sites()
## 通用钓鱼参数为开发定（用户 2026-11-09 授权）；下方历史策略标识保留兼容，生活经验改读已确认难度星。
static func fishing_policy() -> Dictionary:
	var precision={}
	for difficulty in range(1,6):
		precision[str(difficulty)]={}
		for style in ["endurance","rush","cunning"]:precision[str(difficulty)][style]=FarmFishing.precision_profile(difficulty,style)
	return {"precision_policy":"v14_provisional_five_skills","precision_profiles":precision,"reel_speeds":[0.12,0.07,0.05,0.037,0.035],"bait":FarmFishing.bait_policy(),"rank":1,"rank_status":"provisional_not_source_rarity","quest_carp_requires_exact_catalog_id":"fish","legacy_result":"strict_seven_fields_with_separate_context","identity_reveal":"terminal_caught","acquisition":"only_atomic_success"}
static func fishing() -> Dictionary:
	return {"style":"endurance","wait_seconds":1.0,"tease_seconds":0.6,"tease_count":2,"hook_window":1.5,"start_x":0.0,"start_depth":0.5,"start_tension":0.1,"swim_speed":0.08,"escape_speed":0.025,"control_speed":0.12,"reel_speed":0.12,"pause_reel_scale":0.5,"tension_gain":0.08,"release_rate":0.25,"cycle_seconds":2.0,"warning_seconds":0.2,"surge_seconds":0.3,"pause_seconds":0.2,"surge_scale":2.0,"treasure_chance":0.0,"treasure_safe_limit":0.7,"treasure_seconds":1.0}
## 斗虫打法、身体、体型（2026-11-09 换成新虫，开发定）：每只虫的打法（brawler 等）、足几对、有没有翅和颚、体型五档都在总表 insect
## （物品表 config/items_v2.json）；融合虫按主体（第一个部件来源）的种类。
const SIZE_SCALE={"tiny":0.55,"small":0.75,"medium":1.0,"large":1.25,"huge":1.5}
static var _insect_by_name := {}
static func _insect_data(name: String) -> Dictionary:
	if _insect_by_name.is_empty():
		var doc=Catalog.doc()
		for key in doc.items:
			if doc.items[key].cls=="insect": _insect_by_name[str(doc.items[key].name)]=doc.items[key].get("insect",{})
	return _insect_by_name.get(name,{})
static func insect_size(name: String) -> float:
	return float(_insect_data(name).get("size_scale",SIZE_SCALE.medium))
static func insect_body(name: String) -> Dictionary:
	var body=_insect_data(name).get("body",{})
	return {"legs":int(body.get("legs",3)),"wings":bool(body.get("wings",true)),"jaws":bool(body.get("jaws",true))}
static func insect_style(name: String) -> String:
	return str(_insect_data(name).get("style",""))
## 斗虫的攻防比指数和对局节奏（主管 2026-11-12 定“节奏丙”当暂定默认，全量复跑后再定；游戏档案 §15“对局节奏”）。
## 不放进 arena()：那张表在存档指纹里，改了旧存档读不了。关掉某一项：从这张表里删掉（指数不写是 1，节奏不写是不打折、不加伤）。
## 2026-11-12 用户：一场太快，BGM 还没听到就打完了；又补充：时间可以更长，有加速按钮。目标平均 1 分钟左右、大多数 45～100 秒、
## 悬殊局不短于 30 秒；不单靠加血（血量在存档指纹里也不动）：出手间隔 ×1.6（中间留出走位、拉开、远程试探、回精力的时间）、
## 伤害 ×0.42，开头 25 秒从 0.25 倍升到满（先试探），45 秒后每秒再加 6%（越打越急），体力低于三成的一方出手间隔 ×0.75（残血更激烈），
## 开打 30 秒内打不倒（留 5% 进残血），一场最多 150 秒。
## 2026-11-16 用户看完整一场录像：开头两只虫都慢、试探期太长（×1 档按 0.6 倍播放，25 秒要看 42 秒）。试探期缩到 10 秒（约看 17 秒）、
## 起点从 0.25 倍提到 0.4 倍（开头几下也看得出效果）；少掉的那段用伤害 ×0.42 → ×0.38 补回来，一场平均仍是 1 分钟；
## 打不倒的保底 30 秒 → 25 秒；开场类效果（鸣唱、炫光、耐寒、朝生暮死）的时长不跟着缩，单独给 pace_entry_scale 2.5 倍（和原来一样长）。
## 出手间隔、越打越急、残血加快、上限都没动。试跑对比见 docs/gameplay/斗虫三层方案.md“时长试验”。
## 数值 2026-11-16 起写在 config/battle_rules.json 的 pace 一节（规则表统一：数写在表里），这里按表取；试跑工具 tools/qa/battle_pace/。
static var BATTLE_PACE: Dictionary = _battle_pace()
static func _battle_pace() -> Dictionary:
	var out := {}
	var table: Dictionary = RuleTables.battle().get("pace", {})
	for key in table:
		if key != "note": out[key] = float(table[key])
	return out
## 开一场斗虫用的全部场地参数：arena() 加上面的指数和节奏。开赛、重演、模拟工具都用这个；旧地图的直冲打法不加。
static func battle_options(tactics: bool = true) -> Dictionary:
	var out := arena(tactics)
	if tactics: out.merge(BATTLE_PACE)
	return out
static func arena(tactics: bool = true) -> Dictionary:
	# 旧地图仍用原来的小场地与直冲打法。
	if not tactics: return {"healing_resolution":"net","hp_scale":3.5,"radius":10.0,"melee_range":1.0,"move_scale":0.1,"turn_scale":0.1,"left_position":[-2.0,0.0],"right_position":[2.0,0.0],"left_heading":0.0,"right_heading":PI}
	# 战术 AI 与放大的场地（用户 2026-11-01）：半径 12、攻击距离 3.5（约一个虫身），移动与转身按速度、敏捷算。
	# 同体型对决按大型（×1.25）的尺度打和显示（用户 2026-11-01）：小虫放大看得清，双方对称不影响强弱。
	return {"healing_resolution":"net","hp_scale":3.5,"ai":"tactics","same_size_scale":1.25,"radius":12.0,"melee_range":3.5,"move_scale":0.25,"turn_scale":0.1,"left_position":[-7.0,0.0],"right_position":[7.0,0.0],"left_heading":0.0,"right_heading":PI}
# [id, name, wood, stone, fiber, extra materials, money, trial depth reached]
static var TEMPLE_REGIONS: Array = T("TEMPLE_REGIONS")
## 档案 §19 委托板。模板、委托人和物品池从独立资料表读，数量档和报酬照档案计算。
const BOARD_REQUESTS_PATH = "res://config/board_requests.json"
const STREET_ERRANDS_PATH = "res://config/street_errands.json"
const BOARD_PAY=2.0
const BOARD_MIN_PAY=100
const BOARD_DAYS=3
## 委托板这一天能出的数量档有几档（第一季 1 档、第一年 2 档、以后全部）。
static func board_amount_tiers(day: int, total: int) -> int:
	return mini(total, 1 if day<=28 else 2 if day<=112 else total)
## 委托板这样东西这一季出不出（季节空着是一年四季）。
static func board_requests() -> Array:
	return RuleTables.doc(BOARD_REQUESTS_PATH).get("requests", [])

static func board_id(request: String, item_index: int, tier: int, rush: bool = false) -> String:
	return "board_%s_%d_%d%s" % [request, item_index, tier, "_rush" if rush else ""]

static func request_item(value: String) -> String:
	return value if ItemNames.known(value) else ItemNames.id(value)
## 委托板这样东西是哪种动物产的（2026-11-11 主管定：没有鸡不抽鸡蛋、没有牛不抽牛奶、没有羊不抽羊毛）：
## 按牧场动物的产物表对，是谁的产物就要先有这种动物；不是畜产品为 ""。
static func board_animal(item: String) -> String:
	var species: Dictionary=livestock().species
	for id in species:
		if item!="" and (str(species[id].product)==item or str(species[id].large)==item): return str(id)
	return ""
# 档案 §19 惊蛰宫祭坛: offer one of each listed insect; a full altar grants its blessing.
## 2026-11-09 换成新虫（开发定）；用户 2026-11-09 定去掉幼虫，林虫之坛的独角仙幼虫换成栗实象（同是 1 星甲虫、林子里翻落叶找得到）。
## 2026-11-11 换成第三版名单（虫子会话，开发定·暂定）：每座坛的虫都要现在的点位捉得到；夜虫之坛的大水青蛾换成灯笼蛾（诱虫灯），珍虫之坛的大锹形虫换成长戟大兜虫（诱饵）。
static var ALTARS: Array = T("ALTARS")
static var ALTAR_RENAMES: Dictionary = T("ALTAR_RENAMES")
const ALTAR_GOLDEN_CICADA_LEVEL=10
## 档案 §25 每日街坊小事，从第 2 天起每天有 34% 概率出现。
const ERRAND_CHANCE=0.34
# 背包升级价格为开发定（用户 2026-11-09 授权）：2000/8000/20000G；12→24→36→48格不变。2026-11-11 起新档开局就是 24 格（1 级），只剩 8000、20000 两次升级。
const BACKPACK_PRICES=[2000,8000,20000]
const ERRAND_MONEY=100
const ERRAND_FRIENDSHIP=25

static func _errand_place(key: String) -> Dictionary:
	var point := Village.place(key)
	if point.is_empty() or str(point.area).is_empty(): return {}
	return {"area":point.area,"position":point.at,"name":point.name,"reach":30.0}

static var _street_errands_cache: Variant = null
static func street_errands() -> Dictionary:
	if _street_errands_cache != null: return _street_errands_cache
	var out := {}
	for row in RuleTables.doc(STREET_ERRANDS_PATH).get("errands", []):
		var errand: Dictionary = row.duplicate(true)
		var hand_in := str(row.hand_in)
		var shop: bool = Village.config().shops.has(hand_in) and ClearMap.SITES.has(hand_in)
		errand.target = ClearMap.SITES[hand_in] if shop else _errand_place(hand_in)
		if errand.target.is_empty(): continue
		errand.site = hand_in if shop else ""
		if row.kind == "find":
			var place: Variant = row.place
			if place is String:
				var point := _errand_place(place)
				if point.is_empty(): continue
				place = [point.area, point.position[0], point.position[1]]
			errand.find = {"area":place[0],"x":float(place[1]),"y":float(place[2])}
		else:
			errand.items = {}
			for ref in row.items:
				var item_id := request_item(ref)
				if item_id == "":
					errand.items.clear()
					break
				errand.items[item_id] = int(errand.items.get(item_id, 0)) + int(row.items[ref])
			if errand.items.is_empty(): continue
		out[row.id] = errand
	_street_errands_cache = out
	return out

const BOARD_RUSH_CHANCE=0.35
## 委托编号用稳定模板编号和从零开始的物品、数量档序号。
## 委托表只按固定模板生成，建一次就够（2026-11-07 卡顿修复；调用方只读）。
static var _board_quests_cache := {}
static func board_quests() -> Dictionary:
	if _board_quests_cache.is_empty(): _board_quests_cache = _build_board_quests()
	return _board_quests_cache
static func _build_board_quests() -> Dictionary:
	var out={}
	for row in board_requests():
		var client := Village.name_of(str(row.npc))
		for i in row.items.size():
			var item := request_item(str(row.items[i].item))
			if item=="": continue # 当前物品表里没有这样东西：这一项不出
			var animal := board_animal(item)
			for k in row.amounts.size():
				var n=int(row.amounts[k])
				var price=int(Economy.item_metadata(item).get("source_sale_price",20))
				var money=maxi(BOARD_MIN_PAY,int(round(price*n*BOARD_PAY/10.0))*10)
				var text=str(row.text).replace("{n}",str(n)).replace("{item}",str(items()[item].name))
				for rush in [false,true]:
					out[board_id(row.id,i,k,rush)]={"def":{"kind":"commission","days":0 if rush else BOARD_DAYS,"needs":{item:n},"conditions":{},"reward":{"money":money*(2 if rush else 1),"items":{}}},
						"title":"%s委托：%s" % ["【加急】" if rush else "",client],"description":"「%s」" % text,"rush":rush,"npc":row.npc,"animal":animal}
	return out
## 进度配置只建一次（2026-11-07 卡顿修复：每过 10 分钟都要重建十几毫秒）；给出去的是副本，调用方改了也不影响缓存。
static var _progression_cache := {}
static func progression() -> Dictionary:
	if _progression_cache.is_empty(): _progression_cache = _build_progression()
	return _progression_cache.duplicate(true)
## 只读取用，不复制（调用方不能改；2026-11-14 卡顿修复，重建进度视图时用）。
static func progression_readonly() -> Dictionary:
	if _progression_cache.is_empty(): _progression_cache = _build_progression()
	return _progression_cache

static var _board_revision := ""
static func board_revision() -> String:
	if _board_revision == "":
		_board_revision = JSON.stringify(progression_readonly().rules.quests, "", true).sha256_text()
	return _board_revision
static var TEMPLE_BASE_ITEMS: Array = T("TEMPLE_BASE_ITEMS")
## 温室修复花费、凑齐一套含虫碎块给的标本框（原在会话里）。
static var GREENHOUSE_COST: Dictionary = T("GREENHOUSE_COST")
static var SPECIMEN_FRAME: String = T("SPECIMEN_FRAME")
static func _build_progression() -> Dictionary:
	# 档案 §22 等级阈值不变；清单172～189的行动经验为开发定（用户 2026-11-09 授权），不涉及矿洞、捕法、委托或剧情。
	var rules={"items":items().keys(),"facts":["trial_depth","chronicle_complete","at_altar","fish_species","insect_species"],"skills":{},"catalog":{},"quests":{},"regions":[],"hidden":{"chronicle_complete":1,"at_altar":1},"templates":{"quiet":"[练习日记] 今日没有记录到主要活动。","practice_harvest":"[练习日记] 今日完成了作物或水果收获。","practice_fish":"[练习日记] 今日钓到了鱼。","practice_insect":"[练习日记] 今日捉到了虫。","practice_animal":"[练习日记] 今日照料了动物或收集了畜产品。","unavailable_repair":"未开放的修复记录。"}}
	for skill in ProgressRules.SKILLS:
		rules.skills[skill]={"thresholds":RuleTables.whole(RuleTables.balance().SKILLS.thresholds),"talents":{"5":TALENTS[skill]["5"].duplicate(),"10":TALENTS[skill]["10"].duplicate()}}
	for id in items():
		# 变异作物（2026-11-11 照原件恢复）也记进作物图鉴，收获变异写一条日记（mutation_templates）。
		if Economy.item_metadata(id).get("category","") in ["crop","fruit","crop_variant"]: rules.catalog[id]="crop"
	for id in Catalog.of_cls(["product"]): rules.catalog[id]="animal_product"
	var species={}
	for id in FarmFishing.MAP_IDS:
		rules.catalog[id]="fish";species[id]={"category":"fish","rank":int(FarmFishing.ecology().species[id].difficulty_stars)}
	for id in InsectLife.species():
		rules.catalog[id]="insect"; species[id]={"category":"insect","rank":int(InsectLife.metadata(id).stars)}
	# Two transparent, provisional practice contracts; not named NPC requests.
	var practice: Dictionary=T("PRACTICE_QUESTS")
	rules.quests["practice_turnips"]=practice.practice_turnips
	var board=board_quests()
	for id in board: rules.quests[id]=board[id].def
	rules.quests["practice_carp"]=practice.practice_carp
	# Eleven temple restorations, copied from the source table (S1:74-84). Values are
	# source-provisional and unbalanced; order is a strict chain.
	for i in TEMPLE_REGIONS.size():
		var row=TEMPLE_REGIONS[i]
		var needs={}
		for k in 3: needs[str(TEMPLE_BASE_ITEMS[k])]=row[2+k]
		needs.merge(row[5])
		rules.regions.append({"id":row[0],"requires":[] if i==0 else [TEMPLE_REGIONS[i-1][0]],"cost":{"money":row[6],"items":needs},"trial_depth":row[7]})
	rules.templates["temple_repair"]="[日记] 修好了惊蛰宫的一处建筑，村里的人气上升了。"
	var mutation_templates={}
	for crop in crops().values():
		var mutant=crop.mutant
		if mutant=="": continue
		var template="harvest_mutation:"+mutant
		rules.templates[template]="[练习日记] 今天收获了紫星"+items()[mutant].name+"。"
		mutation_templates[mutant]={"quality":3,"template":template}
	return JSON.parse_string(JSON.stringify({"rules":rules,"species":species,"diary_templates":{"harvest":"practice_harvest","fish":"practice_fish","insect":"practice_insect","animal":"practice_animal","repair":"temple_repair"},"mutation_templates":mutation_templates}))
static func progression_display(include_board: bool = true) -> Dictionary:
	var shown={"skills":{"farming":"种田","foraging":"采集","ranching":"畜牧","catching":"捕虫","raising":"养虫","fishing":"钓鱼","mining":"采矿"},"quests":{"practice_turnips":{"title":"练习委托：交付萝卜","description":"交付2个萝卜。用于验证委托流程；期限与奖励均为临时练习设置，不是正式村民任务。"},"practice_carp":{"title":"练习委托：登记鲤鱼","description":"成功钓到并领取鲤鱼，在图鉴登记后领取练习奖励。不是正式剧情或成就。"}}}
	if include_board:
		var board=board_quests()
		for id in board: shown.quests[id]={"title":board[id].title,"description":board[id].description}
	return shown
static func acquisition_policy() -> Dictionary:
	return {"version":1,"legacy_baseline":11,"net_item_count":true,"quality_budget":"highest_first_provisional_presentation","initial":"silent_known","legacy_unknown":"short_stow_then_known","metamorphosis":"silent_species_fact","audio":false}
static func fingerprint() -> String:
	# 告示板会换整批内容，内层进度负责核对委托规则。外层指纹只包含其余进度配置。
	var progress := progression()
	for id in board_quests(): progress.rules.quests.erase(id)
	return JSON.stringify({"id":ID,"acquisition_policy":acquisition_policy(),"items":items(),"insect_foods":insect_foods(),"interaction_sites":interaction_sites(),"weekdays":WEEKDAY_NAMES,"foods":foods(),"survival_items":survival_items(),"home_position":HOME_POSITION,"crops":crops(),"fertilizers":fertilizers(),"fertilizer_items":fertilizer_items(),"plots":plots(),"orchard":orchard(),"orchard_plots":orchard_plots(),"livestock":livestock(),"max_hay":MAX_HAY,"progression":progress,"progression_display":progression_display(false),"commerce":commerce(),"social":social(),"gift_policy":gift_policy(),"village":village_fingerprint(),"npc_reach":NPC_REACH,"production":production(),"fishing":fishing(),"fishing_rules":fishing_rules(),"fishing_policy":fishing_policy(),"arena":arena(),"bug":bug("template"),"insect_life":InsectLife.configuration(),"capture_sites":capture_sites()}).sha256_text()
