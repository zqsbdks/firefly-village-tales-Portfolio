extends RefCounted
## 物品来源推导（2026-11-13 从 source_check.gd 挪出来，source_check.gd 和测试 clear_farm_item_sources 共用）。
## 原说明：物品来源静态分析（整年自动试玩的配套）：从玩家开局就能做的事出发（商店、作物、四季采集点、砍树清障、旧矿第 1 段、钓鱼、
## 捉虫、牲畜、果树、4 心以内的心愿谢礼），再按机器、合成、料理配方反复往下推，算出每件物品第一年有没有常规来源。
## 第二遍再加上难拿的来源（宠物好感 1000 才挖宝、5 心以上心愿谢礼、试炼之窟琥珀石），区分“只有难来源”和“完全没有来源”。
## 不跑游戏、不碰存档，只读配置。用法：
##   godot --headless --path . --script res://tools/qa/year_bot/source_check.gd -- --out <目录>
## 输出 <目录>/物品来源.json：{rid: {name, cls, level: "常规"|"难"|"无", via, blocked:[推不出来的路]}}。
## 局限：委托板、信件附件没算；学会条件（技能等级、商店图纸）当作一年内能满足。
## 2026-11-13 补准（用户要查“物品是不是都能拿到”，主管派野外）：开局自带和见面礼、工具升级、钓鱼宝箱、鱼谱奖励、试炼之窟古物、牲畜大号产物、
## 加工品按主料的变体（腌菜（芜菁）这类）、变异作物、节日奖品、斗虫馆和斗虫大会奖品、爷爷奶奶的遗物、成就和风物志奖励、捉虫套件的旧虫箱都算进去；
## 不是物品的（水壶里的水）标“不算”。还推不出的才是真缺口（level "无"）。

const Config = preload("res://runtime/game_config.gd")
const Economy = preload("res://runtime/game_economy.gd")
const ClearMap = preload("res://runtime/clear_farm_map.gd")
const Catalog = preload("res://runtime/item_catalog.gd")
const Village = preload("res://runtime/villagers.gd")
const OldMine = preload("res://runtime/old_mine.gd")
const WorldMap = preload("res://runtime/clear_world.gd")
const HARD_WISH_STAR := 5
const Session = preload("res://runtime/game_session.gd")
const Fishing = preload("res://runtime/game_fishing.gd")
const Dojo = preload("res://runtime/dojo_config.gd")
const Grandparents = preload("res://runtime/grandparents.gd")
const Achievements = preload("res://runtime/game_achievements.gd")
const BoatTraderConfig = preload("res://runtime/boat_trader_config.gd")
## 不是要拿的东西（不算缺口）：水是水壶里装的水。
const NOT_ITEMS := {"water": "水壶里装的水，在水边或水井补"}
## 按物品编号写死的几样事件来源（找不到常量表的）。
const EVENT_ITEMS := {"decor_storage": "家里自带（一楼储物箱）", "decor_workbench": "家里自带（制作台）",
	"insect_box_old_s": "捉虫套件（第一次在斗虫用品店见榊怜司）", "keepsake_magnifier": "爷爷奶奶的遗物（主线）",
	"decor_harvest_monument": "三年生活评价纪念品", "decor_memorial_clock": "三年生活评价纪念品", "decor_village_bench": "三年生活评价纪念品", "decor_village_painting": "三年生活评价纪念品"}

var reach := {}      # rid -> 第一条来源说明
var producers := {}  # rid -> [说明…]（含推不出来的）


func base(id: String, how: String) -> void:
	if id == "": return
	if not how in producers.get(id, []): producers[id] = producers.get(id, []) + [how]
	if not reach.has(id): reach[id] = how


func want(id: String, how: String) -> void:
	if id != "" and not how in producers.get(id, []): producers[id] = producers.get(id, []) + [how]


func have_all(cost: Dictionary) -> bool:
	for id in cost:
		if str(id).begins_with("wish_"): continue  # 商量、约定、在家这类心愿要的是 wish_talk 之类，不交东西
		if not reach.has(str(id)): return false
	return true


func missing(cost: Dictionary) -> Array:
	var out := []
	for id in cost:
		if not reach.has(str(id)): out.append(label(str(id)))
	return out


func label(id: String) -> String:
	return Catalog.name_of(id) if Catalog.name_of(id) != "" else id


func names(cost: Dictionary) -> Array:
	var out := []
	for id in cost: out.append("%s×%d" % [label(str(id)), int(cost[id])])
	return out


## 推一遍；hard 为真时加上难拿的来源。
func run(hard: bool) -> void:
	reach = {}
	producers = {}
	for o in Economy.offers(): base(str(o.item), "商店·%s" % str(o.get("source_shop_name", o.shop)))
	var bt: Dictionary = BoatTraderConfig.all()
	for rt in bt.get("routes", {}):
		var rdoc: Dictionary = bt.routes[rt]
		var rlabel := "船商·%s" % ("北线·朔风港" if rt == "north" else "南线·暖濑岛")
		for cat in ["seeds", "furniture", "baits", "charms", "insect_foods"]:
			for row in rdoc.get(cat, []):
				var bid := str(row.get("item", ""))
				if bid != "": base(bid, rlabel)
	var sp_egg := str(bt.get("special_egg", {}).get("item", ""))
	if sp_egg != "": base(sp_egg, "船商·罕见船货")
	# 家具、装饰在森田木工坊的装修买（decor_buy，不在商店报价里；谢礼和另有店卖的除外）。
	for id in Config.DECOR:
		if not Config.DECOR[id].get("reward", false) and not Config.DECOR[id].has("shop"): base(str(id), "森田木工坊·装修")
	var fg: Dictionary = Config.forage()
	for spot in fg: base(str(fg[spot].item), "采集点（%s）" % "、".join(fg[spot].seasons))
	for k in ClearMap.OBSTACLES:
		if ClearMap.OBSTACLES[k] is Dictionary and ClearMap.OBSTACLES[k].has("drops"):
			for d in ClearMap.OBSTACLES[k].drops: base(str(d[0]), "清障·%s" % str(ClearMap.OBSTACLES[k].name))
	# 2026-11-14 每天补的杂物（地上的东西总表）：海边的樱贝、海螺、扇贝、漂流木等
	var WorldObjects = load("res://runtime/world_objects.gd")
	for k in WorldObjects.debris_kinds():
		for d in WorldObjects.drop_ids(k): base(str(d[0]), "每天补的杂物·%s" % WorldObjects.name_of(k))
	# 2026-11-14 雷击焦木（雷雨天劈焦的树，斧头砍）：木炭、雷击木；雷击木单独成一件后只从这里来（原来并在硬木里，树桩也掉）
	for d in WorldObjects.drop_ids("burnt_tree"): base(str(d[0]), "雷击焦木")
	# 2026-11-10 野树按地图另掉树种、藤，树桩出硬木（ClearMap.wild_drops）；月影竹林采集点顺手捡竹子；旧矿石头顺带黏土、沙子、琥珀。
	for area in WorldMap.AREAS:
		if WorldMap.wood(str(area)).is_empty(): continue
		for stage in ["tree", "stump"]:
			for d in ClearMap.wild_drops(str(area), stage): base(str(d[0]), "砍野树（%s）" % str(WorldMap.AREAS[area].get("name", area)))
	for spot in ClearMap.NEW_FORAGE_SPOTS:
		var extra: Array = ClearMap.forage_extra(str(spot))
		if not extra.is_empty(): base(str(extra[0]), "采集点顺手捡（%s）" % str(WorldMap.AREAS.get(str(ClearMap.NEW_FORAGE_SPOTS[spot][0]), {}).get("name", "")))
	for ex in OldMine.TABLE.get("stone_extras", []): base(str(ex.item), "旧矿石头（第 %s 段）" % "、".join(ex.segments.map(func(i): return str(int(i) + 1))))
	base("stone", "旧矿"); base("coal", "旧矿")
	base(Config.tool_ore(1), "旧矿（第 1 段起）")
	for k in range(2, 7): want(Config.tool_ore(k), "旧矿第 %d 段（要 %d 级镐子，镐子升级要锭）" % [k, k - 1])
	for g in OldMine.TABLE.get("gems", []):
		base(str(g.item), "旧矿宝石点（第 %d 段起）" % int(g.from_segment))
	for seg in OldMine.TABLE.get("minerals", []):
		for n in seg: base(str(n), "旧矿晶洞")
	for f in OldMine.fossil_pool(): want(str(f), "旧矿第 6 段化石石")
	for id in Catalog.items():
		var cls := str(Catalog.item(id).get("cls", ""))
		if cls == "fish": base(id, "钓鱼")
		elif cls == "insect": base(id, "捉虫")
		elif cls == "junk": base(id, "钓鱼钓到的杂物")
	var ls: Dictionary = Config.livestock().get("species", {})
	for sp in ls:
		var prod := str(ls[sp].get("product", ""))
		if sp == "sheep": base(prod, "养羊（先在苏和牧场交 5 瓶牛奶开放卖羊）")
		else: base(prod, "养%s" % Config.animal_names().get(sp, sp))
	# ---- 2026-11-13 补准：开局、见面礼、事件、奖品（不靠别的物品推）
	for id in Session.START_TOOLS: base(str(id), "开局自带")
	for gift in Config.NPC_GIFTS:
		for pair in Config.NPC_GIFTS[gift].get("items", []): base(str(pair[0]), "%s的见面礼" % str(Config.NPC_GIFTS[gift].npc))
	for pair in Session.ROD_GIFT.items: base(Catalog.by_name(str(pair[0])) if Catalog.by_name(str(pair[0])) != "" else str(pair[0]), "第 2 天起滨野渔具摊（滨野庄吉送）")
	for row in Fishing.treasure_pool(Fishing.TREASURE_POOL_VERSION):
		base(str(row[0]) if Catalog.items().has(str(row[0])) else Catalog.by_name(str(row[0])), "钓鱼小游戏的宝箱")
	for m in Session.FISH_BOOK_REWARDS:
		var prize = Session.FISH_BOOK_REWARDS[m]
		if prize.has("item"): base(Catalog.by_name(str(prize.item)), "鱼谱奖励（渔具摊，%s）" % ("第一次钓到惊蛰鲤" if m == "jingzhe" else "钓到 %s 种" % m))
	for r in Config.TRIAL_RELICS: base(str(r), "试炼之窟矿点（修好惊蛰宫山门后）")
	for sp in ls:
		if str(ls[sp].get("large", "")) != "": base(str(ls[sp].large), "养%s（好感高了有机会产大号）" % Config.animal_names().get(sp, sp))
	for id in Catalog.items():
		var prize := str(Catalog.item(id).get("prize", ""))
		if prize.begins_with("festival:"): base(id, "节日奖品（%s）" % {"festival:spring": "春", "festival:summer": "夏", "festival:autumn": "秋", "festival:winter": "冬"}.get(prize, prize))
	for row in Dojo.REWARDS:
		for id in row.get("items", {}): base(str(id), "斗虫馆登塔奖励（%s）" % str(row.get("title", "")))
	for k in Dojo.CHALLENGES:
		if str(Dojo.CHALLENGES[k].get("trophy", "")) != "": base(str(Dojo.CHALLENGES[k].trophy), "斗虫馆限定挑战（%s）" % str(Dojo.CHALLENGES[k].name))
	base(Dojo.HALL_TROPHY, "斗虫馆擂台赛")
	for place in Dojo.CUP_PRIZES:
		for id in Dojo.CUP_PRIZES[place].get("items", {}): base(str(id), "斗虫大会第 %d 名" % int(place))
	for key in Grandparents.KEEPSAKE_ITEMS: base(str(Grandparents.KEEPSAKE_ITEMS[key]), "爷爷奶奶的遗物（主线）")
	for row in Achievements.LIST:
		for n in row[5]: base(str(n), "成就奖励（%s）" % str(row[1]))  # 谢礼在表里写物品编号（2026-11-15）
	for ch in Config.NATURALIST_CHAPTERS:
		for n in Config.NATURALIST_CHAPTERS[ch].get("reward", {}): base(str(n), "风物志·%s" % str(Config.NATURALIST_CHAPTERS[ch].name))
	for id in EVENT_ITEMS: base(id, EVENT_ITEMS[id])
	if hard:
		for id in Config.PET_TREASURE_ITEMS: base(str(id), "宠物挖宝（宠物好感 1000）")
	else:
		for id in Config.PET_TREASURE_ITEMS: want(str(id), "宠物挖宝（宠物好感 1000）")
	base("amber", "试炼之窟琥珀石（修好惊蛰宫山门后）")
	var crops: Dictionary = Economy.crops()
	var orchard: Dictionary = Config.orchard()
	var recipes: Dictionary = Config.production().get("recipes", {})
	for round in 40:
		var grew := false
		for c in crops:
			var seed := str(crops[c].get("seed_item", crops[c].get("seed", "")))
			if seed == "" or reach.has(seed):
				if not reach.has(str(c)):
					base(str(c), "作物（%s）" % label(seed) if seed != "" else "作物"); grew = true
			else: want(str(c), "作物（种子 %s 拿不到）" % label(seed))
		for fruit in orchard:
			var how := "果树（%s，种 %d 天结果）" % [label(str(orchard[fruit].sapling)), int(orchard[fruit].growth_days)]
			if reach.has(str(orchard[fruit].sapling)):
				if not reach.has(str(fruit)):
					base(str(fruit), how); grew = true
			else: want(str(fruit), how + "：树苗拿不到")
		for npc in Config.WISH_INFO:
			var wishes: Dictionary = Village.person(npc).get("wishes", {})
			for star in Config.WISH_INFO[npc]:
				var prize: Dictionary = Config.WISH_INFO[npc][star][1]
				var w: Dictionary = wishes.get(star, wishes.get(int(star), {}))
				var needs: Array = w.get("needs", [])
				var ok := needs.is_empty()
				for alt in needs:
					if alt is Dictionary and have_all(Village.ItemNames.pick([alt])): ok = true
				var hard_wish := int(star) >= HARD_WISH_STAR
				for id in prize.get("items", {}):
					var how := "心愿谢礼·%s %s心" % [Village.name_of(npc), str(star)]
					if ok and (hard or not hard_wish) and not reach.has(str(id)):
						base(str(id), how); grew = true
					else: want(str(id), how)
		for m in Config.MACHINES:
			var mc: Dictionary = Config.MACHINES[m]
			var built := reach.has(m) or have_all(mc.get("cost", {}))
			if built and not reach.has(m):
				base(m, "合成（%s）" % "、".join(names(mc.get("cost", {})))); grew = true
			for inp in mc.get("inputs", {}):
				var row: Array = mc.inputs[inp]
				var outp := str(row[0])
				var extras: Dictionary = row[2] if row.size() >= 3 and row[2] is Dictionary else {}
				var how := "%s（放 %s%s）" % [label(m), label(str(inp)), "" if extras.is_empty() else "＋" + "、".join(names(extras))]
				if built and reach.has(str(inp)) and have_all(extras):
					if not reach.has(outp):
						base(outp, how); grew = true
					else: want(outp, how)  # 已经拿得到的也记下这条路（来源表里列第二条）
				else:
					var why := []
					if not built: why.append("机器做不出（缺 %s）" % "、".join(missing(mc.get("cost", {}))))
					if not reach.has(str(inp)): why.append("缺 %s" % label(str(inp)))
					why += missing(extras).map(func(n): return "缺 " + n)
					want(outp, how + "：" + "；".join(why))
		for r in recipes:
			var rec: Dictionary = recipes[r]
			var cost: Dictionary = rec.get("cost", {}).get("items", {})
			for id in rec.get("reward", {}).get("items", {}):
				var how := ("料理" if str(rec.get("kind", "")) == "cook" else "合成") + "（%s）" % "、".join(names(cost))
				if have_all(cost):
					if not reach.has(str(id)):
						base(str(id), how); grew = true
				else: want(str(id), how + "：缺 " + "、".join(missing(cost)))
		# 2026-11-10 镐子升级：有了上一级的锭就能升镐子、敲下一段的矿石（2026-11-13 起一直算到钛，不只第一年）。
		# 2026-11-16 工具五级：第 k 段矿石点要几级镐子看 OldMine.rule（mine_rules.json 的 ore_hits），升到那一级要的矿石到手才算。
		for k in range(2, 7):
			var need_lv := int(OldMine.rule("ore%d" % k).level)
			var ingot := str(Config.TOOL_UPGRADES[need_lv - 1][1]) if need_lv > 0 else ""
			if (ingot == "" or reach.has(ingot)) and not reach.has(Config.tool_ore(k)):
				base(Config.tool_ore(k), "旧矿第 %d 段（%d 级镐子%s）" % [k, need_lv, "，镐子用%s升级" % label(ingot) if ingot != "" else ""]); grew = true
		# 2026-11-13 补准：加工品按主料的变体、变异作物、工具升级
		for id in Catalog.items():
			var it: Dictionary = Catalog.item(id)
			if not it.has("made_of") or reach.has(id): continue
			var src := str(it.made_of)
			var prod := str(it.get("product_of", ""))
			if reach.has(src) and reach.has(prod):
				base(id, "%s（放 %s）" % [label(prod), label(src)]); grew = true
			else: want(id, "%s（放 %s）：缺 %s" % [label(prod), label(src), label(src) if not reach.has(src) else label(prod)])
		for c in crops:
			var mut := str(crops[c].get("mutant", ""))
			if mut == "" or reach.has(mut): continue
			# 不施肥也有 1% 机会（Config.fertilizers 的 none），油渣饼 10%
			if reach.has(str(c)):
				base(mut, "变异（种%s，收获时 1%% 机会，施油渣饼 10%%）" % label(str(c))); grew = true
			else: want(mut, "变异（种%s）：作物拿不到" % label(str(c)))
		for kind in range(1, 5):
			for lv in range(2, 8):
				var tid := "tool_0%d_%d" % [kind, lv]
				if reach.has(tid) or not Catalog.items().has(tid): continue
				var tier := int(Catalog.item(tid).get("tier", lv - 1))  # 2026-11-16 五级：编号跳号（去掉银、钨），按 tier 取升级档
				if tier < 1 or tier > Config.TOOL_UPGRADES.size(): continue
				var up: Array = Config.TOOL_UPGRADES[tier - 1]
				if reach.has(str(up[1])):
					base(tid, "黑川铁匠铺升级（%s×%d、%dG）" % [label(str(up[1])), int(up[2]), int(up[0])]); grew = true
				else: want(tid, "黑川铁匠铺升级：缺 %s" % label(str(up[1])))
		if reach.has(Config.tool_ore(6)):
			for f in OldMine.fossil_pool():
				var fid := str(f)
				if not reach.has(fid):
					base(fid, "旧矿第 6 段化石石（5 级镐子）"); grew = true
		if not grew: break


