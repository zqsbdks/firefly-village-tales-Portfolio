extends RefCounted
## 九曲旧矿（用户 2026-11-08 定：矿口在九曲山道，是昭和年间停掉的矿，专门挖矿石、宝石、矿物、化石；
## 按层随机生成，暂定 60 层，每 10 层一段）。下面的数值是开发定（用户 2026-11-09 授权）：
## - 第 k 段（每段 10 层）开始出升到 k 级工具要的锭所用的矿石（Config.tool_ore(k)：铜、铁、银、金、钨、钛），
##   敲第 k 种矿要 k-1 级的镐子（物品重新设计：铁矿要铜镐……），越深好矿越多；
## - 矿点：石头、矿石、煤石、宝石点、晶洞、化石石（最后一段）、大石头（后两段，要升过一级的镐子）；每层 20 个，梯子藏在一块石头下；
## - 每 5 层是休息点，下次能从矿口直接下到那一层（同试炼之窟）；体力耗尽送回矿口；
## - 宝石 18 种（珍珠、土佐珊瑚是海里的，不在矿里）、矿物 50 种、化石按段分布，名字照新物品总表，查不到时用现有编号兜底，再没有就换成同段兜底表里的旧矿物。
const ItemNames = preload("item_names.gd")
const RuleTables = preload("rule_tables.gd")
const Loc = preload("localization.gd")
## 2026-11-15 规则表统一：层数、每段的矿点权重、宝石、矿物、化石、石头里顺带的东西、各种矿点掉多少，都在 config/mine_rules.json 的 old_mine 一节
## （物品写编号，原来按中文名查的换成了当时查到的编号，敲出来的东西一样）；这里只留怎么抽、怎么算。
static var TABLE: Dictionary = RuleTables.mine().get("old_mine", {})
static var FLOORS: int = int(TABLE.get("floors", 60))
static var NODES_PER_FLOOR: int = int(TABLE.get("nodes_per_floor", 20))
static var REST_EVERY: int = int(TABLE.get("rest_every", 5))
static var SEGMENTS: Array = _segments()
## 矿点：名字、要几级镐子、要敲几下（每下 1+镐子等级）、给画面用的图，在总表 config/world_objects.json（mine_ 开头的几行）。矿石点见 rule。
static var NODE_RULES: Dictionary = load("res://runtime/world_objects.gd").mine_nodes("old_mine")

## 每段：名字和样子（文本表）、矿点权重（整数）。
static func _segments() -> Array:
	var out := []
	for s in TABLE.get("segments", []):
		out.append({"name": Loc.t(str(s.name)), "look": Loc.t(str(s.look)), "nodes": RuleTables.whole(s.nodes)})
	return out

static func segment_index(depth: int) -> int:
	return clampi((depth - 1) / 10, 0, SEGMENTS.size() - 1)

static func segment(depth: int) -> Dictionary:
	return SEGMENTS[segment_index(depth)]

## 第 k 种矿石（1～6）的物品编号：升到 k 级工具要的锭用的那种矿石（新物品表：铜、铁、银、金、钨、钛，见 Config.tool_ore）。
static func ore_id(k: int) -> String:
	return str(load("res://runtime/game_config.gd").tool_ore(k))

## 一个矿点的规则（名字、镐子等级、耐久、图）。
static func rule(kind: String) -> Dictionary:
	if kind.begins_with("ore"):
		var k = int(kind.substr(3))
		var id = ore_id(k)
		var item_name = ItemNames.name_of(id) if id != "" else "矿石"
		# 用户 2026-11-16 定五级：按镐子等级要敲几下见 mine_rules.json 的 ore_hits（门槛、血量由下数表换算，同地上的东西总表）。
		var hits: Array = TABLE.get("ore_hits", {}).get(str(k), [1]).map(func(n): return int(n))
		var level := 0
		while level < hits.size() and int(hits[level]) <= 0: level += 1
		return {"name": item_name.trim_suffix("石") + "点" if item_name.ends_with("矿石") else item_name, "level": level, "durability": int(load("res://runtime/world_objects.gd").hp_of(hits)), "hits": hits, "art": str(TABLE.ore_art.get(id, TABLE.ore_art_default))}
	return NODE_RULES.get(kind, NODE_RULES.stone)

## 这一层的矿点（20 个）和藏梯子的那块石头。roll(salt) 由会话给（按存档、层数、第几次下来定）。
static func layout(depth: int, roll: Callable) -> Dictionary:
	var weights: Dictionary = segment(depth).nodes
	var total = 0
	for kind in weights: total += int(weights[kind])
	var nodes = []
	for i in NODES_PER_FLOOR:
		var pick = float(roll.call("node|%d" % i)) * total
		var chosen = "stone"
		for kind in weights:
			pick -= int(weights[kind])
			if pick < 0:
				chosen = kind
				break
		nodes.append(chosen)
	var stones = []
	for i in nodes.size():
		if nodes[i] == "stone": stones.append(i)
	if stones.is_empty():
		nodes[0] = "stone"
		stones = [0]
	return {"nodes": nodes, "ladder": stones[mini(stones.size() - 1, int(float(roll.call("ladder")) * stones.size()))]}

static func _pick(rows: Array, r: float) -> String:
	var total = 0
	for row in rows: total += int(row[1])
	var pick = r * total
	for row in rows:
		pick -= int(row[1])
		if pick < 0: return str(row[0])
	return str(rows[-1][0]) if not rows.is_empty() else ""

static func gem_pool(depth: int) -> Array:
	var out = []
	for row in TABLE.get("gems", []):
		if int(row.from_segment) > segment_index(depth) + 1: continue
		out.append([str(row.item), int(row.weight)])
	return out

## 这一段的矿物池（表里同一编号写几次就是几份机会）。
static func mineral_pool(depth: int) -> Array:
	var rows: Array = TABLE.get("minerals", [])
	return rows[segment_index(depth)].map(func(id): return str(id)) if segment_index(depth) < rows.size() else []

static func fossil_pool() -> Array:
	return TABLE.get("fossils", []).map(func(id): return str(id))

## 敲碎一个矿点掉的东西。talents：prospector 探矿（矿石固定多 1）、gem_hunter 宝石猎人（一半机会多一颗）、
## archaeologist 考古（化石翻倍）、mining 采矿等级（每级 3% 多一个矿石）。
static func drops(kind: String, depth: int, roll: Callable, talents: Dictionary) -> Array:
	var out = []
	var stone := str(TABLE.stone_item)
	var coal := str(TABLE.coal_item)
	var rule: Dictionary = TABLE.drops
	var amount = func(lo: int, hi: int, salt: String) -> int: return lo + int(floor(float(roll.call(salt)) * (hi - lo + 1)))
	var add = func(id: String, quantity: int) -> void:
		if id != "" and quantity > 0: out.append({"id": id, "quantity": quantity, "quality": 0})
	if kind.begins_with("ore"):
		var ore = ore_id(int(kind.substr(3)))
		var r: Dictionary = rule.ore
		var n = amount.call(int(r.min), int(r.max), "ore")
		if talents.get("prospector", false): n += int(r.prospector_extra)
		elif float(roll.call("ore_extra")) < float(r.mining_extra_per_level) * int(talents.get("mining", 0)): n += 1
		add.call(ore, n)
		if float(roll.call("ore_geode")) < float(r.mineral_chance):
			var minerals = mineral_pool(depth)
			if not minerals.is_empty(): add.call(str(minerals[int(float(roll.call("ore_mineral")) * minerals.size()) % minerals.size()]), 1)
		return out
	match kind:
		"stone":
			var r: Dictionary = rule.stone
			add.call(stone, amount.call(int(r.min), int(r.max), "stone"))
			var coal_chance = float(r.coal_chance_first_segment) if segment_index(depth) == 0 else float(r.coal_chance)
			if float(roll.call("stone_coal")) < coal_chance: add.call(coal, 1)
			# 石头里偶尔夹着这一段的矿物（一成）。
			elif float(roll.call("stone_mineral")) < float(r.mineral_chance):
				var minerals = mineral_pool(depth)
				if not minerals.is_empty(): add.call(str(minerals[int(float(roll.call("stone_mineral_kind")) * minerals.size()) % minerals.size()]), 1)
			for ex in TABLE.get("stone_extras", []):
				if float(segment_index(depth)) in ex.segments and float(roll.call(str(ex.salt))) < float(ex.chance):
					add.call(str(ex.item), amount.call(int(ex.min), int(ex.max), str(ex.salt) + "_n"))
		"big_stone":
			var r: Dictionary = rule.big_stone
			add.call(stone, amount.call(int(r.min), int(r.max), "big"))
			if float(roll.call("big_ore")) < float(r.ore_chance): add.call(ore_id(segment_index(depth) + 1), amount.call(int(r.ore_min), int(r.ore_max), "big_ore_n"))
		"coal":
			var n = amount.call(int(rule.coal.min), int(rule.coal.max), "coal")
			if talents.get("prospector", false): n += int(rule.coal.prospector_extra)
			add.call(coal, n)
		"gem":
			var gem = _pick(gem_pool(depth), float(roll.call("gem")))
			var n = int(rule.gem.count)
			if talents.get("gem_hunter", false) and float(roll.call("gem_extra")) < float(rule.gem.gem_hunter_extra_chance): n += 1
			add.call(gem, n)
		"geode":
			if float(roll.call("geode_gem")) < float(rule.geode.gem_chance):
				add.call(_pick(gem_pool(depth), float(roll.call("geode_gem_kind"))), 1)
			else:
				var minerals = mineral_pool(depth)
				if not minerals.is_empty():
					add.call(str(minerals[int(float(roll.call("geode_mineral")) * minerals.size()) % minerals.size()]), amount.call(int(rule.geode.mineral_min), int(rule.geode.mineral_max), "geode_n"))
		"fossil":
			var fossils = fossil_pool()
			if not fossils.is_empty():
				var n = int(rule.fossil.count)
				if talents.get("archaeologist", false) and float(roll.call("fossil_extra")) < float(rule.fossil.archaeologist_extra_chance): n += 1
				add.call(str(fossils[int(float(roll.call("fossil")) * fossils.size()) % fossils.size()]), n)
			add.call(stone, amount.call(int(rule.fossil.stone_min), int(rule.fossil.stone_max), "fossil_stone"))
	# 最后一段的普通石头“偶尔化石”（考古翻倍）。
	if kind == "stone" and segment_index(depth) == SEGMENTS.size() - 1 and float(roll.call("stone_fossil")) < float(rule.stone.last_segment_fossil_chance) * (float(rule.stone.archaeologist_scale) if talents.get("archaeologist", false) else 1.0):
		var fossils = fossil_pool()
		if not fossils.is_empty(): add.call(str(fossils[int(float(roll.call("stone_fossil_kind")) * fossils.size()) % fossils.size()]), 1)
	return out
