extends RefCounted
## 地上能碰的东西总表的读表模块（2026-11-14 用户确认“全部照办”，见 docs/gameplay/地上的东西总表.md）。
## 表在 config/world_objects.json：每种东西一行（名字走文本表 world.<编号>、图、怎么处理、敲几下、体力、掉什么、会不会再有、在哪类地方）。
## 开局障碍（ClearMap.OBSTACLES）、每天补的杂物（WildDebris.KINDS、MIX）、野树（WILD_TREE、WILD_SPECIES）、雷击焦木、
## 翻找点、矿洞石头都从这里取规则，不再各写一份。新加一种东西：表里加一行、文本表加名字、放一张图；只有全新的玩法才要写代码。
const PATH := "res://config/world_objects.json"
const Loc = preload("res://runtime/localization.gd")
const ANY_TOOLS := ["tool_05_1", "axe", "pickaxe", "hoe"]

static var _doc := {}


static func doc() -> Dictionary:
	if _doc.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_doc = data if data is Dictionary else {"objects": {}}
	return _doc


static func objects() -> Dictionary:
	return doc().get("objects", {})


static func has(id: String) -> bool:
	return objects().has(id)


## 一行（只读，别改）。没有这一行返回空表。
static func row(id: String) -> Dictionary:
	return objects().get(id, {})


## 名字（当前语言；文本表没有时用编号）。
static func name_of(id: String) -> String:
	var key := str(row(id).get("name", ""))
	if key == "": key = str(doc().get("wild_species", {}).get(id, {}).get("name", ""))
	return Loc.t(key) if key != "" and Loc.has(key) else id


## 能打它的工具（any 展开成四样）；用手捡、翻找的是空数组。
static func tools(id: String) -> Array:
	var out := []
	for t in row(id).get("tools", []):
		if str(t) == "any": out.append_array(ANY_TOOLS)
		elif not str(t) in out: out.append(str(t))
	return out


## 用户 2026-11-16 定（照星露谷）：工具五级（普通、铜、铁、金、铂），斧头、镐子不再“1+等级”，每种东西按等级直接写要敲几下 hits
## （0 = 这一级打不动、弹回）。会话内部把它换成一个血量（各级下数的最小公倍数）和每级每下的伤害，中途升级照样接着算。
static func hits(id: String) -> Array:
	var h: Variant = row(id).get("hits", [])
	return h.map(func(n): return int(n)) if h is Array and not h.is_empty() else [1]


## 下数表换成血量：各级下数（不算 0）的最小公倍数。
static func hp_of(table: Array) -> int:
	var out := 1
	for n in table:
		var k := int(n)
		if k <= 0: continue
		var a := out; var b := k
		while b != 0:
			var t := a % b; a = b; b = t
		out = out / a * k
	return out


## 这一级打一下扣多少血；bonus 是料理的“镐子力气”（每点少敲一下，至少一下）。打不动返回 0。
static func power_of(table: Array, level: int, bonus: int = 0) -> int:
	if table.is_empty(): return 0
	var n := int(table[clampi(level, 0, table.size() - 1)])
	if n <= 0: return 0
	n = maxi(1, n - maxi(bonus, 0))
	return int(ceil(float(hp_of(table)) / n))


## 界面用：已经扣了 damage 血，按这一级算 [已敲几下, 一共几下]。
static func hit_progress(table: Array, damage: int, level: int) -> Array:
	var p := power_of(table, level)
	if p <= 0: return [0, 0]
	var total := int(ceil(float(hp_of(table)) / p))
	var left := int(ceil(float(maxi(0, hp_of(table) - damage)) / p))
	return [total - left, total]


static func durability(id: String) -> int:
	return hp_of(hits(id))


static func min_level(id: String) -> int:
	var h := hits(id)
	for i in h.size():
		if int(h[i]) > 0: return i
	return h.size()


## 掉落 [[编号或名字, 最少, 最多], ...] 的副本（数量换成整数：JSON 读进来是小数）。
static func drops(id: String) -> Array:
	return row(id).get("drops", []).map(func(d): return [str(d[0]), int(d[1]), int(d[2])])


static func hand(id: String) -> bool:
	return str(row(id).get("how", "")) == "hand"


static func blocks(id: String) -> bool:
	return bool(row(id).get("blocks", false))


static func tool_stamina() -> Dictionary:
	return doc().get("tool_stamina", {}).duplicate()


## 物品写编号或中文名都行：换成当前物品表的编号，找不到为 ""。
static func item_id(value: String) -> String:
	var Config = load("res://runtime/game_config.gd")
	if Config.has_item(value): return value
	return str(load("res://runtime/item_names.gd").id(value))


## 掉落换成编号：[[编号, 最少, 最多], ...]，找不到编号的那条跳过。
static func drop_ids(id: String) -> Array:
	var out := []
	for d in row(id).get("drops", []):
		var item := item_id(str(d[0]))
		if item != "": out.append([item, int(d[1]), int(d[2])])
	return out


## 图：约定的新图（art_planned）在 standard_v1 图册里有了就用它，没有就用 art 兜底。catalog 是图册里的图名表（{名: …}）。
static func art(id: String, catalog: Dictionary = {}) -> Array:
	var r := row(id)
	var planned := str(r.get("art_planned", ""))
	if planned != "" and catalog.has(planned): return [planned]
	return r.get("art", []).duplicate()


## 一种开局障碍的规则（同原来 ClearMap.OBSTACLES 的样子）：{name, tool, tools, min_level, durability, drops, blocks, row}。
## tool 是界面提示用的一个工具名（any 表示什么都行）。
static func obstacle_rule(id: String) -> Dictionary:
	var r := row(id)
	var raw: Array = r.get("tools", [])
	return {"name": name_of(id), "tool": "any" if "any" in raw else (str(raw[0]) if raw.size() == 1 else "any"), "tools": tools(id),
		"min_level": min_level(id), "durability": durability(id), "hits": hits(id), "drops": drops(id), "blocks": blocks(id), "row": id}


## 开局障碍的种类 → 规则。树按树种（oak、maple、cedar）登记，规则同表里的“树”。
static func obstacles() -> Dictionary:
	var out := {}
	for id in objects():
		if "farm_start" in row(id).get("where", []) and str(row(id).get("how", "")) == "tool" and not id in ["tree", "tree_stump", "burnt_tree"]:
			out[id] = obstacle_rule(id)
	for kind in farm_trees():
		out[kind] = obstacle_rule("tree")
	return out


## 开局的树：障碍物种类 → 野树树种。
static func farm_trees() -> Dictionary:
	return doc().get("farm_start_trees", {})


## 每天补的杂物（同原来 WildDebris.KINDS 的样子）：{种类: {name, tools, hand, drops, art, stubble}}。
static func debris_kinds() -> Dictionary:
	var out := {}
	for id in objects():
		var r := row(id)
		if not r.has("spawn") and not r.get("where", []).any(func(zone): return zone in ["wind", "pasture"]): continue
		var rec := {"name": name_of(id), "tools": tools(id), "hand": hand(id), "drops": drops(id), "art": r.get("art", []).duplicate()}
		if str(r.get("again", "")) == "stubble": rec["stubble"] = true
		out[id] = rec
	return out


## 各补杂物区补什么、各占几成：{区: [[种类, 成数], ...]}（按表里的顺序）。
static func debris_mix() -> Dictionary:
	var out := {}
	for id in objects():
		var spawn: Dictionary = row(id).get("spawn", {})
		for zone in spawn:
			if not out.has(zone): out[zone] = []
			out[zone].append([id, int(spawn[zone])])
	return out


## 高草割了几天长回。
static func stubble_days() -> int:
	return int(row("tallgrass").get("stubble_days", 3))


## 野树（同原来 ClearMap.WILD_TREE）：{tree: {name, durability, drops}, stump: {...}, sprout_chance, stages}。
## 2026-11-15 照星露谷加了：winter 冬天长不长、blocked_stage 旁边有大树时停在哪一段、blocked_by 哪几段算大树、
## stage_rows 各段用总表哪一行的规则除掉（冒芽、小苗、小树也能除掉了）、plant_spacing 种子离别的树至少隔几格（0 不查）。
static func wild_tree() -> Dictionary:
	var g: Dictionary = doc().get("wild_growth", {})
	return {"tree": {"name": name_of("tree"), "durability": durability("tree"), "hits": hits("tree"), "drops": drops("tree")},
		"stump": {"name": name_of("tree_stump"), "durability": durability("tree_stump"), "hits": hits("tree_stump"), "drops": drops("tree_stump")},
		"sprout_chance": float(g.get("sprout_chance", 0.12)), "stages": g.get("stages", []).duplicate(true),
		"winter": bool(g.get("winter", true)), "blocked_stage": str(g.get("blocked_stage", "")), "blocked_by": g.get("blocked_by", []).duplicate(),
		"stage_rows": g.get("stage_rows", {}).duplicate(), "plant_spacing": int(g.get("plant_spacing", 0))}


## 野树某一段（sprout、sapling、young、tree、stump）按总表哪一行除掉：{row, tools, durability, drops, seed_back, min_level}；
## 没写的段返回空表（除不掉）。tools 已展开 any。
static func wild_stage_rule(stage: String) -> Dictionary:
	var id := str(doc().get("wild_growth", {}).get("stage_rows", {}).get(stage, ""))
	if id == "" or not has(id): return {}
	return {"row": id, "tools": tools(id), "durability": durability(id), "hits": hits(id), "drops": drops(id), "seed_back": int(row(id).get("seed_back", 0)), "min_level": min_level(id)}


## 果树（2026-11-15 照星露谷，总表 fruit_tree 一行）：砍几下、掉什么、砍倒还回几棵树苗、刚种下的树苗怎么挖起、
## 种的时候周围要空几圈、离别的树隔几格、冬天长不长、周围有东西挡着长不长、每天结几个最多挂几个。数量换成整数。
static func fruit_tree() -> Dictionary:
	var r := row("fruit_tree")
	var dig: Dictionary = r.get("dig_up", {})
	var plant: Dictionary = r.get("plant", {})
	var grow: Dictionary = r.get("grow", {})
	var fruit: Dictionary = r.get("fruit", {})
	var wood := drop_ids("fruit_tree")
	return {"durability": durability("fruit_tree"), "hits": hits("fruit_tree"), "min_level": min_level("fruit_tree"), "tools": tools("fruit_tree"),
		"wood": str(wood[0][0]) if not wood.is_empty() else "wood", "wood_min": int(wood[0][1]) if not wood.is_empty() else 0, "wood_max": int(wood[0][2]) if not wood.is_empty() else 0,
		"sapling_back": int(r.get("sapling_back", 0)), "dig_tools": dig.get("tools", []).duplicate(), "dig_before": float(dig.get("before", 0.0)),
		"clear": int(plant.get("clear", 0)), "spacing": int(plant.get("spacing", 0)),
		"winter": bool(grow.get("winter", true)), "needs_clear": bool(grow.get("needs_clear", false)),
		"per_day": int(fruit.get("per_day", 1)), "max_fruit": int(fruit.get("max", 3))}


## 10 种野树（同原来 ClearMap.WILD_SPECIES）：{树种: {name, seed, art, hardwood?}}。
static func species() -> Dictionary:
	var out := {}
	var raw: Dictionary = doc().get("wild_species", {})
	for kind in raw:
		var rec: Dictionary = raw[kind].duplicate(true)
		rec["name"] = name_of(kind)
		out[kind] = rec
	return out


## 大树倒下掉种子的数量范围、树桩额外掉的硬木。
static func seed_range() -> Array:
	return row("tree").get("seed", [0, 1]).duplicate()


## 这张图的大树倒下另掉的（2026-11-15 从 clear_farm_map.gd 搬进表 area_tree_extras）：[[编号, 最少, 最多], ...]。
static func area_tree_extras(area: String) -> Array:
	return doc().get("area_tree_extras", {}).get(area, []).map(func(d): return [str(d[0]), int(d[1]), int(d[2])])


## 采集点顺手捡到的（2026-11-15 从 clear_farm_map.gd 搬进表 forage_extras）：按采集点所在的图 {item, min, max, seasons?, chance?}。
static func forage_extras(kind: String) -> Dictionary:
	var e: Variant = doc().get("forage_extras", {}).get(kind, {})
	return e if e is Dictionary and e.has("item") else {}


static func hardwood_extras() -> Array:
	return row("tree_stump").get("hardwood", []).map(func(d): return [str(d[0]), int(d[1]), int(d[2])])


## 雷击焦木（同原来 ClearMap.BURNT_TREE）。
static func burnt_tree() -> Dictionary:
	return {"name": name_of("burnt_tree"), "tool": "axe", "durability": durability("burnt_tree"), "hits": hits("burnt_tree"), "drops": drops("burnt_tree")}


## 矿洞石头：where 是 "trial"（试炼之窟）或 "old_mine"（九曲旧矿）；返回 {种类: {name, level, durability, art}}，
## 种类去掉表里的前缀（trial_stone → stone，mine_big_stone → big_stone），和原来的矿点编号一样。
static func mine_nodes(where: String) -> Dictionary:
	var out := {}
	var prefix := "trial_" if where == "trial" else "mine_"
	for id in objects():
		var r := row(id)
		if str(r.get("how", "")) != "mine" or not where in r.get("where", []): continue
		out[str(id).trim_prefix(prefix)] = {"name": name_of(id), "level": min_level(id), "durability": durability(id), "hits": hits(id), "art": str(r.get("art", [""])[0])}
	return out


## 翻找点：扣几点体力、没找到虫时摸到东西的机会、摸到什么（[[编号, 最少, 最多], ...]）。
static func search_stamina(id: String) -> int:
	return int(row(id).get("stamina", 1))


static func search_chance(id: String) -> float:
	return float(row(id).get("chance", 0.0))


## 表的指纹（存档指纹带上它：表一改，旧档走升级，读档时去掉表里已经没有的东西）。
static func fingerprint() -> String:
	return JSON.stringify(doc()).sha256_text()
