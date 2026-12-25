extends RefCounted
## 物品来源图（2026-11-10，路线图 M0-01）：把游戏里每条“拿到东西的路”逐条列出来——商店、种地、果树、采集点、砍树、清障、杂草、
## 风吹来的、钓鱼、捉虫、九曲旧矿、试炼之窟、牲畜、机器、合成、料理、工具升级，以及奖励（心愿谢礼、风物志、季节大订单、成就、
## 来信附件、节日奖品）和难来源（宠物挖宝）。每条路写明要先拿得到哪些东西、先做得到哪些事（工具等级、房子等级、惊蛰宫修复、
## 关卡、机器），再从开局反复往下推，算出拿得到的东西和第一次从哪条路拿到。
## 共用：来源可达测试 tests/clear_farm/test_clear_farm_item_sources.gd、内容与依赖总账 tools/data/build_content_ledger.gd。
## 只读配置，不跑游戏、不碰存档、不改任何定值。
## 口径（沿用来源可达测试）：钱当作够用；商店上架、学会配方的条件当作满足；试炼之窟深度当作下得去；捉虫不分捉法；
## 第一年不算试炼之窟、工具最多升到铁级、5 心以上的心愿谢礼；奖励和难来源默认不算常规来源（solve 的参数打开才算）。
const Config = preload("res://runtime/game_config.gd")
const Economy = preload("res://runtime/game_economy.gd")
const World = preload("res://runtime/clear_world.gd")
const ClearMap = preload("res://runtime/clear_farm_map.gd")
const OldMine = preload("res://runtime/old_mine.gd")
const FarmFishing = preload("res://runtime/game_fishing.gd")
const InsectLife = preload("res://runtime/game_insect_life.gd")
const ItemNames = preload("res://runtime/item_names.gd")
const Session = preload("res://runtime/game_session.gd")
const Catalog = preload("res://runtime/item_catalog.gd")
const Village = preload("res://runtime/villagers.gd")
const Achievements = preload("res://runtime/game_achievements.gd")
const Mail = preload("res://runtime/npc_mail.gd")
const Dojo = preload("res://runtime/dojo_config.gd")
const MainStory = preload("res://runtime/main_story.gd")
const BoatTraderConfig = preload("res://runtime/boat_trader_config.gd")
const SEASON_NAMES = {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
const TOOLS = ["hoe", "watering_can", "axe", "pickaxe", "net", "rod"]
## 总表里工具的中文名 → 会话里的工具编号（钓竿、刷子、剪刀、挤奶桶、镰刀在店里买，不走升级）。
const TOOL_OF = {"锄头": "hoe", "镐子": "pickaxe", "斧头": "axe", "水壶": "watering_can", "捕虫网": "net"}
## 第一年工具最多升到铁级（暂定：第一年升铜、铁两级；2026-11-10 主管转达整年试玩第二轮）。
const FIRST_YEAR_TOOL := 2
## 第一年拿得到的心愿谢礼、来信附件最高到几心（5 心以上算后期）。
const FIRST_YEAR_HEART := 4
## 开局背包里的东西（game_session.gd new_game；工具另算成“做得到的事”）。
const START_ITEMS = ["axe", "pickaxe", "hoe", "net", "watering_can", "rod", "water", "turnip_seed", "potato_seed", "bait"]

## 路：{kind 类别, label 说明, out [编号], items {编号: 数量} 要先拿得到的, can [要先做得到的事], keep [不消耗的（厨具、牲畜工具）],
## late 第一年走不了, reward 奖励, hard 难来源}
var routes: Array = []
## 做得到的事（tool:<工具>:<级>、house:<级>、region:<编号>、gate:<编号>、machine:<编号>）→ [做法 {label, items, can, late}]
var steps: Dictionary = {}
var have: Dictionary = {}  # 推得到的东西 → 第一次拿到它的那条路
var can: Dictionary = {}  # 推得到的事 → 第一次做到它的那个做法
var items: Dictionary = {}
var _quest_titles: Dictionary = {}  # Config.items()（背包物品；虫子不在里面）

func _init() -> void:
	items = Config.items()
	_build()

func name_of(id: String) -> String:
	if items.has(id): return str(items[id].get("name", id))
	var key := Catalog.key_of(id)
	if key != "": return str(Catalog.doc().items[key].get("name", id))
	return id

## 委托的标题（游戏里显示的，Config.progression_display()）；没有标题的用编号。
func quest_title(id: String) -> String:
	if _quest_titles.is_empty(): _quest_titles = Config.progression_display().get("quests", {})
	return str(_quest_titles.get(id, {}).get("title", id)).replace("】委托：", "】").trim_prefix("委托：")  # “委托·委托：某某”去重

func _area_name(area: String) -> String:
	return str(World.AREAS.get(area, {}).get("name", area))

## 去这张图要先清开的关卡（一张图可能有几道关卡挡着，都要清开）。
func gates_of(area: String) -> Array:
	var out := []
	for g in World.GATES:
		if area in World.GATES[g].get("opens", []): out.append("gate:" + str(g))
	return out

func _route(kind: String, label: String, out: Array, need: Dictionary = {}, need_can: Array = [], extra: Dictionary = {}) -> void:
	var outs := []
	for id in out:
		if str(id) != "" and not str(id) in outs: outs.append(str(id))
	if outs.is_empty(): return
	var r := {"kind": kind, "label": label, "out": outs, "items": need, "can": need_can, "keep": [], "late": false, "reward": false, "hard": false}
	r.merge(extra, true)
	routes.append(r)

func _step(key: String, label: String, need: Dictionary = {}, need_can: Array = [], late := false) -> void:
	if not steps.has(key): steps[key] = []
	steps[key].append({"label": label, "items": need, "can": need_can, "late": late})

func _build() -> void:
	# —— 做得到的事 ——
	# 工具：每级要上一级和这一级的锭（金级还要黑川源藏的心愿、铂级要到过试炼之窟 60 层，这里只看锭）。
	for t in TOOLS:
		_step("tool:%s:0" % t, "开局自带")
		for lv in range(1, Config.TOOL_UPGRADES.size() + 1):
			var row: Array = Config.TOOL_UPGRADES[lv - 1]
			_step("tool:%s:%d" % [t, lv], "工具升级·" + str(Config.TOOL_LEVEL_NAMES[lv]), {str(row[1]): int(row[2])}, ["tool:%s:%d" % [t, lv - 1]], lv > FIRST_YEAR_TOOL)
	# 房子：一级一级升。
	_step("house:0", "开局")
	for lv in range(1, Config.HOUSE_UPGRADES.size() + 1):
		_step("house:%d" % lv, "房子升级·%d 级" % lv, Config.HOUSE_UPGRADES[lv - 1].items, ["house:%d" % (lv - 1)])
	# 惊蛰宫：按顺序修（钱当作够用；试炼之窟深度当作下得去）。
	for r in Config.progression().rules.regions:
		var need := []
		for req in r.get("requires", []): need.append("region:" + str(req))
		_step("region:" + str(r.id), "惊蛰宫修复·" + Config.temple_name(str(r.id)), r.cost.items, need)
	# 关卡：要工具等级、交东西，或者修好某处惊蛰宫。
	for g in World.GATES:
		var gate: Dictionary = World.GATES[g]
		var need := []
		if gate.has("tool"): need.append("tool:%s:%d" % [gate.tool, int(gate.level)])
		if gate.has("region"): need.append("region:" + str(gate.region))
		_step("gate:" + str(g), "关卡·" + str(gate.name), World.gate_cost(g).items if gate.has("needs") else {}, need)
	var machines: Dictionary = Config.machines()
	for m in machines: _step("machine:" + str(m), "做机器·" + name_of(str(m)), machines[m].cost)
	# —— 拿东西的路 ——
	_route("开局", "开局自带", START_ITEMS)
	for o in Economy.offers(): _route("商店", "商店·" + str(o.get("source_shop_name", o.shop)), [o.item])
	var bt: Dictionary = BoatTraderConfig.all()
	for rt in bt.get("routes", {}):
		var rdoc: Dictionary = bt.routes[rt]
		var outs := []
		for cat in ["seeds", "furniture", "baits", "charms", "insect_foods"]:
			for row in rdoc.get(cat, []):
				var bid := str(row.get("item", ""))
				if items.has(bid): outs.append(bid)
		if not outs.is_empty(): _route("商店", "船商·" + ("北线·朔风港" if rt == "north" else "南线·暖濑岛"), outs)
	var sp_egg := str(bt.get("special_egg", {}).get("item", ""))
	if items.has(sp_egg): _route("商店", "船商·罕见船货", [sp_egg])
	# 家具、装饰在森田木工坊的装修菜单买（不在商店报价里；奖励和另有店卖的除外；有上架批次的当作已经上架）。
	for id in Config.DECOR:
		var info: Dictionary = Config.DECOR[id]
		if not info.get("reward", false) and not info.has("shop"):
			var unlock := str(info.get("unlock", "start"))
			var when := ""
			var need_can := []
			if unlock.begins_with("house:"):
				when = "（房子 %s 级后）" % unlock.trim_prefix("house:")
				need_can.append(unlock)
			elif unlock.begins_with("letter:"): when = "（读过目录信后）"
			elif unlock.begins_with("season:"): when = "（%s季上架）" % SEASON_NAMES.get(unlock.trim_prefix("season:"), unlock)
			_route("商店", "森田木工坊·装修" + when, [id], {}, need_can)
	# 工具升级后的工具（总表里铜锄头、铁斧头……）：游戏里升级只提高等级（_tool_level），这几件是各级的样子。
	# 运行时目录里工具只标 tool: true，工具名和等级从总表读。
	var doc_items: Dictionary = Catalog.doc().items
	for key in doc_items:
		var e: Dictionary = doc_items[key]
		if str(e.get("cls", "")) == "tool" and TOOL_OF.has(str(e.get("tool", ""))) and int(e.get("tier", 0)) > 0:
			_route("工具升级", "工具升级·%s级" % str(e.name).substr(0, 1), [str(e.rid)], {}, ["tool:%s:%d" % [TOOL_OF[str(e.tool)], int(e.tier)]])
	# 家里自带的家具（config/home_layouts.json 的 defaults：床、架子、储物箱、制作台）。
	var homes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/home_layouts.json"))
	for row in homes.get("0", {}).get("defaults", []): _route("开局", "家里自带", [str(row[0])])
	# 种子种作物、树苗种果树。
	var crops: Dictionary = Config.crops()
	for id in crops: _route("种地", "种" + name_of(str(crops[id].seed_item)), [crops[id].product], {str(crops[id].seed_item): 1})
	var orchard: Dictionary = Config.orchard()
	for id in orchard: _route("果树", "果树·" + name_of(str(orchard[id].sapling)), [orchard[id].fruit, orchard[id].wood], {str(orchard[id].sapling): 1})
	# 采集点（按地图开没开）。Config.forage() 连旧采集点一起算，旧采集点 2026-11-03 起不在游戏里（只用来校验旧存档），跳过。
	var forage: Dictionary = Config.forage()
	for key in forage:
		var spot := str(key).split(".")[0]
		if not ClearMap.NEW_FORAGE_SPOTS.has(spot): continue
		var area := str(ClearMap.NEW_FORAGE_SPOTS[spot][0])
		_route("采集", "采集点·" + _area_name(area), [forage[key].item], {}, gates_of(area))
	for spot in ClearMap.NEW_FORAGE_SPOTS:
		var extra: Array = ClearMap.forage_extra(str(spot))
		if not extra.is_empty():
			var area := str(ClearMap.NEW_FORAGE_SPOTS[spot][0])
			_route("采集", "采集点顺手捡·" + _area_name(area), [extra[0]], {}, gates_of(area))
	# 砍野树（按地图掉树种）、雷击焦木、清障、杂草、风吹来的东西。
	for d in ClearMap.BURNT_TREE.drops: _route("砍树", "雷击焦木", [d[0]])
	for area in World.AREAS:
		if World.wood(str(area)).is_empty(): continue
		for stage in ["tree", "stump"]:
			var outs := []
			for d in ClearMap.wild_drops(str(area), stage): outs.append(str(d[0]))
			_route("砍树", ("砍野树·" if stage == "tree" else "挖树桩·") + _area_name(str(area)), outs, {}, gates_of(str(area)))
	for k in ClearMap.OBSTACLES:
		var ob = ClearMap.OBSTACLES[k]
		if ob is Dictionary and ob.has("drops"):
			var outs := []
			for d in ob.drops: outs.append(str(d[0]))
			_route("清障", "清障·" + str(ob.get("name", k)), outs)
	# 每天补的杂物（总表 config/world_objects.json：刮大风在树旁多补的树枝也在这里）
	var world_objects = load("res://runtime/world_objects.gd")
	for k in world_objects.debris_kinds():
		var debris_outs := []
		for d in world_objects.drop_ids(k): debris_outs.append(str(d[0]))
		_route("杂草", "每天补的杂物·" + world_objects.name_of(k), debris_outs)
	_route("风", "风吹来的", Array(Config.WIND_GROUND_ITEMS))
	# 钓鱼：每张图有哪几种水，就钓得到住在这种水里的鱼。
	var species: Dictionary = FarmFishing.ecology().get("species", {})
	for area in World.FISHING_POOLS:
		var waters := {}
		for w in World.FISHING_POOLS[area].values(): waters[str(w)] = true
		var outs := []
		for id in species:
			for w in species[id].get("ecology", {}).get("locations_any", []):
				if waters.has(str(w)):
					outs.append(str(id))
					break
		_route("钓鱼", "钓鱼·" + _area_name(str(area)), outs, {}, gates_of(str(area)))
		# 钓到的杂物（2026-11-10 主管定：每次上钩约 5%，海水、淡水各有几样）。
		var junk := {}
		for w in waters:
			for id in FarmFishing.junk_pool(str(w)): junk[str(id)] = true
		if not junk.is_empty(): _route("钓鱼", "钓鱼杂物·" + _area_name(str(area)), junk.keys(), {}, gates_of(str(area)))
	# 捉虫（虫子各有捉法，这里不细分）。
	_route("捉虫", "捉虫", InsectLife.species().keys())
	# 九曲旧矿：每段每种矿点（镐子等级够才敲得开）用 300 组随机数敲，掉过的都算（直接用游戏的掉落函数）。
	for seg in OldMine.SEGMENTS.size():
		var depth: int = seg * 10 + 1
		for kind in OldMine.segment(depth).nodes:
			var outs := []
			for i in 300:
				var roll := func(salt: String) -> float: return float(("%s|%d|%s" % [salt, i, kind]).hash() % 10000) / 10000.0
				for d in OldMine.drops(str(kind), depth, roll, {}):
					if not str(d.id) in outs: outs.append(str(d.id))
			_route("旧矿", "九曲旧矿第 %d 段·%s" % [seg + 1, str(OldMine.rule(str(kind)).name)], outs, {}, ["tool:pickaxe:%d" % int(OldMine.rule(kind).level)])
	# 石头里偶尔带出来的（config/mine_rules.json 的 stone_extras，几率低的抽样可能抽不到，直接按表算）。
	for ex in OldMine.TABLE.get("stone_extras", []):
		var id := str(ex.item)
		for seg in ex.segments: _route("旧矿", "九曲旧矿第 %d 段·石头（偶尔带出）" % (int(seg) + 1), [id], {}, ["tool:pickaxe:%d" % int(OldMine.rule("stone").level)])
	# 试炼之窟（石头、琥珀石、古物）：第一年不算。
	var trial := [str(Config.MINE_RULES.stone.item), str(Config.MINE_RULES.amber_item), str(Config.MINE_RULES.amber_stone.insect_amber)]
	for id in Config.TRIAL_RELICS: trial.append(str(id))
	_route("试炼之窟", "试炼之窟", trial, {}, [], {"late": true})
	# 牲畜（买得到动物；要工具的有工具）。
	var animals: Dictionary = Config.livestock().get("species", {})
	for sp in animals:
		var tool := str(animals[sp].get("tool", ""))
		_route("牲畜", "养" + str(Config.animal_names().get(sp, sp)), [animals[sp].product], {tool: 1} if tool != "" else {}, [], {"keep": [tool]})
	# 机器加工：机器做得出来，放的东西拿得到。
	for m in machines:
		for main in machines[m].inputs:
			var row: Array = machines[m].inputs[main]
			var need := {str(main): 1}
			if row.size() > 2:
				for k in row[2]: need[str(k)] = row[2][k]
			_route("机器", "机器·" + name_of(str(m)), [row[0]], need, ["machine:" + str(m)])
	# 合成、料理（料理要厨具，厨具要房子等级）。
	var recipes: Dictionary = Config.production().recipes
	for id in recipes:
		var r: Dictionary = recipes[id]
		var need: Dictionary = r.cost.items.duplicate()
		var need_can := []
		var kitchen := str(r.get("kitchen", ""))
		if kitchen != "":
			need[kitchen] = 1
			need_can.append("house:%d" % int(Config.COOKWARE.get(kitchen, 0)))
		var cook := str(r.kind) == "cook"
		_route("料理" if cook else "合成", ("料理·" if cook else "合成·") + name_of(str(id)), r.reward.items.keys(), need, need_can, {"keep": [kitchen]})
	# —— 奖励（默认不算常规来源） ——
	# 心愿谢礼：交了心愿要的东西（几样里挑一样）才给；5 心以上第一年不算。
	for npc in Config.WISH_INFO:
		var wishes: Dictionary = Village.person(npc).get("wishes", {})
		for star in Config.WISH_INFO[npc]:
			var prize: Dictionary = Config.WISH_INFO[npc][star][1]
			var outs: Array = prize.get("items", {}).keys()
			var w: Dictionary = wishes.get(star, wishes.get(int(star), {}))
			var needs: Array = w.get("needs", [])
			var label := "心愿谢礼·%s %s心" % [Village.name_of(npc), str(star)]
			var flags := {"reward": true, "late": int(star) > FIRST_YEAR_HEART}
			if needs.is_empty(): _route("奖励", label, outs, {}, [], flags)
			for alt in needs:
				if alt is Dictionary: _route("奖励", label, outs, _wish_need(ItemNames.pick([alt])), [], flags)  # 聊天、见面这类（wish_ 记号）不用交东西
	for ch in Config.NATURALIST_CHAPTERS.values():
		var need := {}
		for id in ch.items: need[str(id)] = 1
		_route("奖励", "风物志·" + str(ch.name), ch.reward.keys(), need, [], {"reward": true})
	for season in Config.SEASON_ORDERS:
		for o in Config.SEASON_ORDERS[season]: _route("奖励", "季节大订单·" + str(o.name), o.reward.keys(), o.items, [], {"reward": true})
	var quests: Dictionary = Config.progression().rules.quests
	for id in quests:
		_route("奖励", "委托·" + quest_title(str(id)), quests[id].get("reward", {}).get("items", {}).keys(), quests[id].get("needs", {}), [], {"reward": true})
	for row in Achievements.LIST:
		if row.size() > 5: _route("奖励", "成就·" + str(row[1]), ItemNames.pick(row[5]).keys(), {}, [], {"reward": true})
	for l in Mail.config().get("letters", []):
		if not l.get("attachments", {}).is_empty():
			_route("奖励", "来信·" + str(l.get("signoff", l.get("npc", ""))), l.attachments.keys(), {}, [], {"reward": true, "late": int(l.get("hearts", 0)) > FIRST_YEAR_HEART})
	for id in Config.DECOR:
		if Config.DECOR[id].has("prize"):
			var season := str(Config.DECOR[id].prize).trim_prefix("festival:")
			_route("奖励", "节日纪念品·%s季头一场节日" % SEASON_NAMES.get(season, season), [id], {}, [], {"reward": true})
	# 斗虫馆段位奖励、挑战赛奖杯、九项挑战赛都到 10 级的金斗盆，斗虫大会前三名（runtime/dojo_config.gd）；三年评价四档（runtime/main_story.gd）。
	for row in Dojo.REWARDS: _route("奖励", "斗虫馆段位·" + str(row.title), row.items.keys(), {}, [], {"reward": true})
	for c in Dojo.CHALLENGES.values(): _route("奖励", "斗虫馆挑战赛·" + str(c.name), [str(c.trophy)], {}, [], {"reward": true})
	_route("奖励", "斗虫馆·九项挑战赛都到 10 级", [Dojo.HALL_TROPHY], {}, [], {"reward": true})
	for placing in Dojo.CUP_PRIZES: _route("奖励", "斗虫大会第 %d 名" % int(placing), Dojo.CUP_PRIZES[placing].get("items", {}).keys(), {}, [], {"reward": true})
	for tier in MainStory.TIER_REWARDS: _route("奖励", "三年评价第 %d 档" % int(tier), [str(MainStory.TIER_REWARDS[tier])], {}, [], {"reward": true})
	# —— 难来源 ——
	for id in Config.PET_TREASURE_ITEMS: _route("难来源", "宠物挖宝（宠物好感 1000）", [id], {}, [], {"hard": true})
	for row in FarmFishing.treasure_pool(FarmFishing.TREASURE_POOL_VERSION): _route("难来源", "钓鱼宝箱（碰运气）", [str(row[0])], {}, [], {"hard": true})

func _has(id: String) -> bool:
	if not id.begins_with("@"): return have.has(id)
	for h in have:
		if Catalog.matches(id, str(h)): return true
	return false

func is_open(x: Dictionary) -> bool:
	for id in x.items:
		if not _has(str(id)): return false
	for key in x.can:
		if not can.has(str(key)): return false
	return true

func allowed(r: Dictionary, first_year: bool, rewards: bool, hard: bool) -> bool:
	return not (first_year and r.late) and (rewards or not r.reward) and (hard or not r.hard)

## 从开局往下推，返回推了几轮。first_year：第一年口径；rewards：算上奖励；hard：算上难来源。
## 推完后 have[编号] 是第一次拿到它的那条路（字典），can[事] 是第一次做到它的做法。
func solve(first_year := false, rewards := false, hard := false) -> int:
	have = {}
	can = {}
	var rounds := 0
	var changed := true
	while changed and rounds < 200:
		changed = false
		rounds += 1
		for key in steps:
			if can.has(key): continue
			for req in steps[key]:
				if (first_year and req.late) or not is_open(req): continue
				can[key] = req
				changed = true
				break
		for r in routes:
			if not allowed(r, first_year, rewards, hard) or not is_open(r): continue
			for id in r.out:
				if not have.has(id):
					have[id] = r
					changed = true
	return rounds

## 第一次从哪来（说明文字）。
func via(id: String) -> String:
	return str(have[id].label) if have.has(id) else ""

## 每样要求：[说明, {编号: 数量}, 类别]。
func goals() -> Array:
	var out := []
	var recipes: Dictionary = Config.production().recipes
	for id in recipes: out.append([("料理·" if recipes[id].kind == "cook" else "合成·") + name_of(str(id)), recipes[id].cost.items, "配方"])
	# 机器本身要做得出来；机器里放的原料多是几样里挑一样，只要求做得出别处要的东西。
	var machines: Dictionary = Config.machines()
	for m in machines: out.append(["机器·" + name_of(str(m)), machines[m].cost, "机器"])
	var greenhouse := {}
	for row in Session.GREENHOUSE_COST.items: greenhouse[str(row.id)] = int(row.quantity)
	out.append(["修温室", greenhouse, "建筑"])
	# 农场建筑（总表 buildings：鸡舍、蚕室、塑料大棚等；2026-11-10 还没接进游戏，先查材料，接上后照样要拿得到）。
	var doc: Dictionary = Catalog.doc()
	for nm in doc.get("buildings", {}):
		var b: Dictionary = doc.buildings[nm]
		out.append(["建造·" + str(nm), Catalog.refs(b.get("in", {})), "建筑"])
		for up in b.get("upgrades", []): out.append(["建造·%s 扩建" % str(nm), Catalog.refs(up.get("in", {})), "建筑"])
	for lv in range(1, Config.TOOL_UPGRADES.size() + 1):
		out.append(["工具升级·" + str(Config.TOOL_LEVEL_NAMES[lv]), {str(Config.TOOL_UPGRADES[lv - 1][1]): int(Config.TOOL_UPGRADES[lv - 1][2])}, "升级"])
	for lv in range(1, Config.HOUSE_UPGRADES.size() + 1):
		out.append(["房子升级·%d 级" % lv, Config.HOUSE_UPGRADES[lv - 1].items, "升级"])
	for g in World.GATES:
		out.append(["关卡·" + str(World.GATES[g].name), World.gate_cost(g).items, "关卡"])
	out += early_goals().filter(func(goal): return goal[2] != "心愿")
	var npcs: Dictionary = Config.social().get("npcs", {})
	for npc in npcs:
		var wishes: Dictionary = npcs[npc].get("wishes", {})
		for star in wishes: out.append(["心愿·%s %s心" % [Village.name_of(str(npc)), str(star)], _wish_need(wishes[star]), "心愿"])
	for season in Config.SEASON_ORDERS:
		for o in Config.SEASON_ORDERS[season]: out.append(["季节大订单·" + str(o.name), o.items, "订单"])
	for ch in Config.NATURALIST_CHAPTERS.values():
		var need := {}
		for id in ch.items: need[str(id)] = 1
		out.append(["风物志·" + str(ch.name), need, "风物志"])
	return out

func _wish_need(wish: Dictionary) -> Dictionary:
	var need := {}
	for id in wish:
		if not str(id).begins_with("wish_"): need[str(id)] = wish[id]
	return need

## 第一年要做得到的：惊蛰宫修复、委托、1～4 心心愿。
func early_goals() -> Array:
	var out := []
	for r in Config.progression().rules.regions:
		out.append(["惊蛰宫修复·" + Config.temple_name(str(r.id)), r.cost.items, "主线修复"])
	var quests: Dictionary = Config.progression().rules.quests
	for id in quests:
		out.append(["委托·" + quest_title(str(id)), quests[id].get("needs", {}), "委托"])
	var npcs: Dictionary = Config.social().get("npcs", {})
	for npc in npcs:
		var wishes: Dictionary = npcs[npc].get("wishes", {})
		for star in wishes:
			if int(star) <= FIRST_YEAR_HEART: out.append(["心愿·%s %s心" % [Village.name_of(str(npc)), str(star)], _wish_need(wishes[star]), "心愿"])
	return out
