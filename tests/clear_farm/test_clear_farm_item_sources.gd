extends SceneTree
## 物品来源可达（2026-11-10，整年试玩查出踏鞴炉要铜锭、铜锭只能踏鞴炉炼的死循环后加）：
## 从开局就能拿到的来源出发——商店、种子和树苗、采集点、砍野树和雷击焦木、杂草、风吹来的东西、钓鱼、捉虫、九曲旧矿、
## 试炼之窟、牲畜——一步步用机器加工、合成、料理做出来；所有配方和机器、工具升级、房子升级、关卡、修船、修温室、农场建筑、
## 惊蛰宫修复、委托、心愿、季节大订单、风物志要的东西都要拿得到，不能有死循环，也不能没有来源。
## 镐子等级挡矿点、关卡挡地图、厨具和房子等级挡料理都算进去；钱当作够用，技能等级当作练得到。
## 宠物挖宝、钓鱼宝箱、邮件附件和各种奖励是碰运气或一次性的，不算正常来源。
## 2026-11-10 推导挪到 tools/data/content_sources.gd（和内容与依赖总账 tools/data/build_content_ledger.gd 共用），这里只查结果；
## 另查总账里的稳定编号没有悄悄消失。
const Sources = preload("res://tools/data/content_sources.gd")
const Ledger = preload("res://tools/data/build_content_ledger.gd")
const Config = preload("res://runtime/game_config.gd")
const World = preload("res://runtime/clear_world.gd")
const ItemNames = preload("res://runtime/item_names.gd")
const Catalog = preload("res://runtime/item_catalog.gd")
const FarmFishing = preload("res://runtime/game_fishing.gd")
## 已知还没有来源、要等别的系统接上的（物品名 → 原因）。补上来源后测试会提醒把这一条删掉。
## 2026-11-10 海藻有了来源（钓鱼杂物、潮音滩采集点），删掉。
const KNOWN_GAPS = {}
## 第一年（2026-11-10 主管转达整年试玩第二轮）：1～4 心心愿、委托、惊蛰宫修复要的东西，第一年要有常规来源——
## 不算试炼之窟（要先修好惊蛰宫山门，2026-11-12 前要供齐草虫之坛 4 种虫，算难来源），工具最多升到铁级（Sources.FIRST_YEAR_TOOL）。
## 整年试玩第二轮报告（reports/year_bot_20261110/物品来源.md）里“游戏里没有任何产出途径”的 24 件，都要有来源。
const REPORT_ROOTS = ["樱贝", "珍珠", "土佐珊瑚", "竹子", "稻草", "藤", "沙子", "玻璃", "蜂蜡", "竹篾", "乌骨鸡蛋", "鹌鹑蛋", "鸭蛋", "鹅蛋",
	"山羊奶", "兔毛", "蚕茧", "杉果", "枫树翅果", "涩柿", "白果", "桤木果", "榉树种子", "桦树皮"]
var checks := 0
var failures := 0
var g  # 来源图
var have := {}  # 拿得到的物品（全年口径）→ 第一次拿到它的那条路
var can := {}  # 做得到的事：tool:<工具>:<级>、gate:<关卡>、region:<惊蛰宫>、house:<级>、machine:<机器>
var items := {}

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func _all(need: Dictionary) -> bool:
	for id in need:
		if not have.has(str(id)): return false
	return true

func _name(id: String) -> String:
	return g.name_of(id)

func _from(id: String) -> String:
	return str(have[id].label) if have.has(id) else "没有来源"

func test_reachable() -> void:
	g = Sources.new()
	items = g.items
	var rounds: int = g.solve()
	have = g.have
	can = g.can
	var who := {}  # 拿不到的物品 → 要它的目标
	var unknown := {}
	for goal in g.goals():
		for id in goal[1]:
			if not items.has(str(id)): unknown[str(id)] = unknown.get(str(id), []) + [goal[0]]
			elif not have.has(str(id)): who[str(id)] = who.get(str(id), []) + [goal[0]]
	for id in unknown:
		check(false, "不在物品表里：%s，要它的：%s" % [id, "、".join(unknown[id].slice(0, 4))])
	for id in who:
		if KNOWN_GAPS.has(_name(id)):
			print("已知缺来源：%s（%s），要它的：%s" % [_name(id), KNOWN_GAPS[_name(id)], "、".join(who[id].slice(0, 4))])
			continue
		check(false, "拿不到：%s（%s），要它的（%d 处）：%s" % [_name(id), id, who[id].size(), "、".join(who[id].slice(0, 4))])
	for n in KNOWN_GAPS:
		check(not have.has(ItemNames.id(n)), "%s已经有来源了，把它从 KNOWN_GAPS 删掉" % n)
	# 修船：两套材料（新物品名、旧物品名）有一套齐就行。
	var boat_ok := false
	for alt in World.BOAT.needs:
		var picked: Dictionary = ItemNames.pick(alt)
		if picked.size() == alt.size() and _all(picked): boat_ok = true
	check(boat_ok, "修船的材料拿得到")
	for t in Sources.TOOLS:
		check(can.has("tool:%s:%d" % [t, Config.TOOL_UPGRADES.size()]), "工具升得到最高级：" + t)
	check(can.has("house:%d" % Config.HOUSE_UPGRADES.size()), "房子升得到最高级")
	for gate in World.GATES: check(can.has("gate:" + gate), "关卡清得开：" + str(World.GATES[gate].name))
	for r in Config.progression().rules.regions: check(can.has("region:" + str(r.id)), "惊蛰宫修得好：" + Config.temple_name(str(r.id)))
	print("拿得到 %d 件，推了 %d 轮" % [have.size(), rounds])

## 踏鞴炉不能要锭（锭只能踏鞴炉炼）；沙子、黏土不靠宠物挖宝也拿得到，玻璃、红砖、铜锭做得出来。
func test_furnace_and_clay() -> void:
	var furnace := ItemNames.id("踏鞴炉", "furnace")
	var cost: Dictionary = Config.machines().get(furnace, {}).get("cost", {})
	check(not cost.is_empty(), "踏鞴炉有配方")
	for id in cost: check(not _name(str(id)).ends_with("锭"), "踏鞴炉不要锭：" + _name(str(id)))
	for n in ["沙子", "黏土", "玻璃", "红砖", "铜锭"]:
		var id := ItemNames.id(n)
		check(have.has(id), "%s拿得到（%s）" % [n, _from(id)])
	for n in REPORT_ROOTS:
		var id := ItemNames.id(n)
		check(id != "" and have.has(id), "报告里没有来源的%s现在拿得到（%s）" % [n, _from(id)])
	# 虫子养成要的（2026-11-10 加进总表）：耐力果冻、灵巧果冻、虫肉、陷阱杯。
	for n in ["耐力果冻", "灵巧果冻", "虫肉", "陷阱杯"]:
		var id := ItemNames.id(n)
		check(id != "" and have.has(id), "虫子养成要的%s拿得到（%s）" % [n, _from(id)])

## 第一年：只用第一年拿得到的常规来源重推一遍，查早期目标。
func test_first_year() -> void:
	var rounds: int = g.solve(true)
	var year: Dictionary = g.have
	var who := {}
	for goal in g.early_goals():
		for id in goal[1]:
			if items.has(str(id)) and not year.has(str(id)): who[str(id)] = who.get(str(id), []) + [goal[0]]
	for id in who:
		check(false, "第一年拿不到：%s（%s），要它的（%d 处）：%s" % [_name(id), id, who[id].size(), "、".join(who[id].slice(0, 4))])
	print("第一年拿得到 %d 件，推了 %d 轮" % [year.size(), rounds])

## 稳定编号（路线图 M0-01）：内容与依赖总账（docs/systems/内容与解锁依赖_物品总账.csv）里有过的编号不能悄悄消失——
## 存档里存的就是它；去掉或改名要在 tools/data/build_content_ledger.gd 的 RETIRED 写明去向，再重新生成总账。新加的编号不受影响。
func test_stable_ids() -> void:
	var now := {}
	for id in Catalog.items(): now[str(id)] = true
	for key in Catalog.doc().items: now[str(Catalog.doc().items[key].rid)] = true
	var ids: Array = Ledger.committed_ids()
	check(ids.size() > 1000, "内容与依赖总账读得到（%d 个编号）" % ids.size())
	for id in ids:
		check(now.has(id) or Ledger.RETIRED.has(id), "稳定编号丢了：%s（去掉或改名要在 tools/data/build_content_ledger.gd 的 RETIRED 写明去向）" % id)

## 主管 2026-11-10 定的（内容与依赖总账“交主管定”）：古物 7 件进九曲旧矿、钓鱼杂物、舞茸、特制营养饮料有常规来源；
## 面子、玻璃弹珠、铁皮玩具车靠宠物挖宝和钓鱼宝箱；镰刀退役。
func test_lead_decisions() -> void:
	for n in ["宽永通宝", "烟管", "漆碗", "古伊万里瓷片", "根付", "刀镡", "鬼瓦", "水草", "海藻", "弹珠汽水空瓶", "旧木屐", "破草鞋", "漂流瓶",
			"破渔网", "生锈的空罐", "舞茸", "特制营养饮料"]:
		var id := ItemNames.id(n)
		check(id != "" and have.has(id), "%s有常规来源（%s）" % [n, _from(id)])
	var chest: Array = FarmFishing.treasure_pool(FarmFishing.TREASURE_POOL_VERSION).map(func(r): return str(r[0]))
	for n in ["面子", "玻璃弹珠", "铁皮玩具车"]:
		var id := ItemNames.id(n)
		check(id != "" and id in Config.PET_TREASURE_ITEMS and id in chest, "%s宠物挖宝和钓鱼宝箱都出" % n)
	check(ItemNames.id("宽永通宝") in chest, "宽永通宝钓鱼宝箱也出")
	# 2026-11-12 普通镰刀加回来当开局工具，铜镰刀以上照旧退役。
	check(ItemNames.id("镰刀") == "tool_05_1" and not Ledger.RETIRED.has("tool_05_1") and ItemNames.id("铜镰刀") == "" and Ledger.RETIRED.has("tool_05_2"), "普通镰刀在物品表里，铜镰刀以上退役记在 RETIRED")
	check(FarmFishing.junk_pool("sea").has(ItemNames.id("海藻")) and not FarmFishing.junk_pool("pond").has(ItemNames.id("海藻")), "海藻只在海里钓得上来")
	check(FarmFishing.junk_chance(0) == 0.05 and FarmFishing.junk_chance(6) < FarmFishing.junk_chance(1), "杂物约 5%，鱼竿越好越少")

## 所有在用物品都要有来源（2026-11-13 用户要查“物品是不是都能拿到”）：物品表里每一件（含按主料分的加工品、变异作物），
## 按 tools/qa/year_bot/item_reach.gd 的推导（商店、种田、采集、钓鱼和宝箱、捉虫、牲畜、矿洞、加工合成料理、工具升级、心愿、节日、斗虫、主线、成就……）
## 都推得出至少一条来源；不是物品的（水）不算。这里连碰运气、一次性的奖励也算来源，所以比上面“正常来源”的口径宽。
const ItemReach = preload("res://tools/qa/year_bot/item_reach.gd")
func test_every_item() -> void:
	var r = ItemReach.new()
	r.run(true)
	var missing := []
	for id in Catalog.items():
		if ItemReach.NOT_ITEMS.has(str(id)): continue
		if not r.reach.has(str(id)): missing.append("%s（%s）" % [_name(str(id)), str(id)])
	check(missing.is_empty(), "物品表里没有来源的物品 %d 件：%s" % [missing.size(), "、".join(missing.slice(0, 12))])
	check(r.reach.size() > 1500, "推得出来源的物品 %d 件" % r.reach.size())

func _initialize() -> void:
	test_reachable()
	test_every_item()
	test_furnace_and_clay()
	test_lead_decisions()
	test_first_year()
	test_stable_ids()
	print("Item sources: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
