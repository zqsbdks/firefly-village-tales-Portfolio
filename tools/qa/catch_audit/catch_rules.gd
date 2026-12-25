extends RefCounted
## 鱼和虫抓不抓得到（2026-11-15 主管派；用户问“鱼啊、虫子啊，它们的捕捉条件是下雨还是时间还是地点这些规则的”）。
## 用游戏实际的读法逐条查 60 种鱼、100 种虫：
##   1. 出没的图、鱼表的 spot 在现在的世界里有没有（spot 写地图编号，2026-11-15 前是 shrine 这类旧地名）；
##   2. 那张图上有没有这种水（clear_world.gd 的 FISHING_POOLS + 地图逐格水面：站在走得到的岸上，照 fishing_sites_near 查面前是哪个钓场），
##      有没有这种捉法的点位（捕虫点、石块、草丛、积水、能摇的树、树洞、朽木、落叶堆、岸边浅水、割草的高草；诱虫灯、陷阱杯能放的地方）；
##   3. 季节、时段、天气能不能凑到一起（各季天气权重、固定天气日照 weather_calendar.gd；一天的钟点是 6:00～次日 2:00）；
##   4. 别的条件（关卡、修旧船、修惊蛰宫、要带的东西、稀有虫条件、超自然虫、五星鱼只能钓一次）。
## 走不走得到：从农场出生点出发，按地图逐格挡路表和出口、门走一遍全世界（同 tools/qa/world_audit/world_audit.gd），
## 四处关卡（GATES）和天镜湖的旧船按“开没开”组合各走一遍，每处点位记下最少要开哪几处。
## 每种虫各捉法的虫池照会话的写法：网捉照 InsectLife.capture_rules(3) 的虫池和捕虫点；翻石块、拨草丛、摇树等照
## InsectLife.found_species 挑虫（同一张图、同一季、捉法对得上），再照会话 _found_species 过天气、_rare_ok 过稀有条件。
## 只读不改。结果：fish、insects 每种一行（ways 是每一种抓法：哪几张图、哪几季、几点到几点、什么天气），抓不到的写进 problems，
## 不算抓不到、但表、图鉴和游戏对不上的写进 notes；写明理由、不算对不上的写进 exceptions（EXCEPTIONS、稀有条件）。
## 2026-11-15 主管定“表、图鉴、游戏三者一致”：虫表写的每张图、每种捉法，那张图上都要有这种捉法的点位；图鉴写的出没时段就是游戏卡的时段
## （所有捉法都按虫的时段出，陷阱杯埋一整夜不看钟点）。notes 不空测试就报。报告和总览用的表由 tools/qa/catch_audit/run_catch_audit.gd 写；
## 测试 tests/clear_farm/test_clear_farm_catch_audit.gd 拦抓不到的、写错的地名和对不上的。
const World = preload("res://runtime/clear_world.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const ClearMap = preload("res://runtime/clear_farm_map.gd")
const FarmFishing = preload("res://runtime/game_fishing.gd")
const FishEcology = preload("res://runtime/fishing_ecology_catalog.gd")
const InsectCatalog = preload("res://runtime/insect_ecology_catalog.gd")
const InsectLife = preload("res://runtime/game_insect_life.gd")
const WeatherCalendar = preload("res://runtime/weather_calendar.gd")
const WildDebris = preload("res://runtime/wild_debris.gd")
const Session = preload("res://runtime/game_session.gd")
const Catalog = preload("res://runtime/item_catalog.gd")
const ItemNames = preload("res://runtime/item_names.gd")
const Config = preload("res://runtime/game_config.gd")

const T := 16.0
## 一天的钟点（会话时钟的分钟数，6:00 起床、次日 2:00 必须睡）。
const DAY_START := 360
const DAY_END := 1560
const NIGHT := 1140
const SEASONS := ["spring", "summer", "autumn", "winter"]
const WEATHERS := ["sun", "rain", "storm", "snow", "hail", "wind", "fog"]
const SEASON_CN := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
const WEATHER_CN := {"sun": "晴", "rain": "雨", "storm": "雷雨", "snow": "雪", "hail": "冰雹", "wind": "大风", "fog": "雾"}
const N4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const SKIP_MAPS := ["interior_demo"]
## 进去靠命令、不靠门的室内（牧棚从畜栏窗口进，三殿从修复木牌进），从它们的“进门”点算起。
const SPECIAL_ENTRY := ["barn", "barn_big", "temple_haiden", "temple_honden", "temple_treasury"]
## 天镜湖湖心岛要坐的旧船，和四处关卡一起算“要先开哪几处”。
const BOAT := "boat"
## 每天随机刷的点位（捕虫点、石块、草丛、积水）按这个存档种子挑几天的位置查够不够得着（点位每天换地方）。
const SPOT_SEED := 20261115
const SPOT_DAYS := 14
## 水域：鱼表写法 → 中文。
const WATER_CN := {"pond": "池塘", "river": "河", "lake": "湖", "sea": "海", "stream": "溪流", "hotspring": "温泉", "underground": "地下河"}
## 捉法（这里的叫法 → 中文）。虫子总表的捉法代码见 insect_ecology_catalog.gd 的 METHODS。
const METHOD_CN := {"net": "网捉（捕虫点）", "stone": "翻石块", "bush": "拨草丛（白天）", "bush_night": "夜里循声拨草丛", "grass": "镰刀割高草",
	"hoe": "锄地", "tree": "摇树", "honey": "抹诱饵", "lamp": "诱虫灯", "puddle": "积水捞虫", "shallow": "岸边浅水", "hollow": "看树洞",
	"log": "滚朽木", "leaves": "翻落叶堆", "trap": "陷阱杯", "spirit": "请出（超自然虫）"}
## 发现类捉法从总表哪几种捉法里挑虫（照 InsectLife.found_species：拨草丛出会“割草”的虫，滚朽木出会钻树洞、落叶的，陷阱杯出会翻石块、钻落叶的）。
const WANTED := {"stone": ["stone"], "bush": ["grass"], "bush_night": ["grass"], "grass": ["grass"], "hoe": ["hoe"], "tree": ["tree"],
	"honey": ["honey"], "lamp": ["lamp"], "puddle": ["puddle"], "shallow": ["shallow"], "hollow": ["hollow"], "log": ["hollow", "leaves"],
	"leaves": ["leaves"], "trap": ["stone", "leaves"]}
## 发现类捉法传给会话 _rare_ok 的捉法名（摇树、看树洞夏天傍晚换成 tree_evening、hollow_night，规则一样）。
const RARE_METHOD := {"stone": "stone", "bush": "bush", "bush_night": "bush_night", "grass": "grass", "hoe": "hoe", "tree": "tree", "honey": "honey",
	"lamp": "lamp", "puddle": "puddle_v2", "shallow": "shallow", "hollow": "hollow", "log": "log", "leaves": "leaves", "trap": "trap"}
## 每种捉法自己的钟点（会话里卡的）：诱虫灯 19 点后才有虫（lamp_catch）；19 点后拨草丛只出鸣虫（bush_night），之前是白天那一种。
## 网捉的钟点照捕虫规则（capture_rules 的 hours），这里不写。
const METHOD_WINDOWS := {"lamp": [[NIGHT, DAY_END]], "bush": [[DAY_START, NIGHT]], "bush_night": [[NIGHT, DAY_END]]}
## 每种捉法要用的东西、怎么做（写进说明）。
const METHOD_HOW := {
	"net": "拿捕虫网走近地图上的捕虫点（每天换位置，有虫的点才捉得到）",
	"stone": "翻地上的小石块（每张图每天几块，换位置）",
	"bush": "拨开地上的草丛（每张图每天几丛）",
	"bush_night": "19 点后循着虫鸣找到在叫的草丛拨开（只出鸣虫）",
	"grass": "用镰刀割野外补杂物区的高草（2% 蹦出一只；割了几天后长回，冬天不长）",
	"hoe": "在农场锄地（4% 挖出一只）",
	"tree": "空手摇树（每棵每天一次；夏天 18 点后更容易）",
	"honey": "往树上抹熟香蕉饵，当晚 19 点后或第二天起去看",
	"lamp": "放诱虫灯，19 点后灯旁有两只",
	"puddle": "下雨、雷雨天和雨后第二天地上有积水，拿网捞",
	"shallow": "站在岸上摸面前的浅水（每张图每天两处，不算海）",
	"hollow": "看老树的树洞（每张林子图固定三棵；夏天 19 点后更容易）",
	"log": "滚开树旁的朽木（林子图每天两根）",
	"leaves": "翻落叶堆（有野树的图每天三堆在树旁；农场、镇上、伏流洞每天三堆在空地上）",
	"trap": "户外地上埋陷阱杯放饵，第二天起去收",
}
## 虫表写的捉法（总表代码）在一张图上要有哪种点位（这里的叫法，有一种就算）。
const METHOD_SPOTS := {"net": ["net"], "stone": ["stone"], "grass": ["bush", "grass", "grass_farm_start"], "tree": ["tree"], "honey": ["honey"],
	"lamp": ["lamp"], "puddle": ["puddle"], "shallow": ["shallow"], "hollow": ["hollow"], "leaves": ["leaves"], "hoe": ["hoe"]}
## 写明理由、不算对不上的（“捉法|地图”）：表里写了，但那张图按规划就没有这种点位。只能写在这里，别的缺点位测试会报。
const TOWN_TREES := "镇上的地图布局没摆能砍的野树，只有装饰树（装饰树不能摇、不能砍，见世界地图规划“能砍的树和装饰树”一节），靠树的捉法（摇树、抹诱饵、看树洞）没有点位；表里写在这儿的虫在这张图用网捉等别的捉法捉得到"
const EXCEPTIONS := {
	"tree|shop_street": TOWN_TREES, "tree|sakurazaka": TOWN_TREES, "honey|shop_street": TOWN_TREES, "honey|sakurazaka": TOWN_TREES,
	"hollow|shop_street": TOWN_TREES, "hollow|sakurazaka": TOWN_TREES,
	"hollow|farm": "农场只有开局地上那几棵树（砍了就没了），不设树洞老树；表里写在农场的虫在农场用网捉、割草等别的捉法捉得到",
}
## 虫表 where 里不是地图编号、但游戏认得的写法（InsectCatalog.SPECIAL_WHERE：试炼之窟、九曲旧矿、琥珀复苏）。
const SPECIAL_WHERE_CN := {"trial_cave": "试炼之窟", "old_mine": "九曲旧矿", "amber": "琥珀复苏"}

var fish: Array = []
var insects: Array = []
## 户外图：{编号: {"name", "req"（最少要开哪几处关卡）, "req_text"}}。
var maps: Dictionary = {}
## 抓不到的：[{kind, id, name, category, text}]。category 见 CATEGORIES。
var problems: Array = []
## 不算抓不到、但要知道的：[{kind, id, name, category, text}]。
var notes: Array = []
## 写明理由的特例（不算对不上）：{kind, id, name, text}
var exceptions: Array = []
var summary: Dictionary = {}
## 捉法 → {图: {"n": 几处, "req": 关卡组合序号, "where": 说明}}（网捉的图是捕虫点的虫池图）。
var spots: Dictionary = {}
## 图 → {钓场(水域): {"cells": 能站的格数, "req": 关卡组合序号, "at": 一处能站的格}}。
var waters: Dictionary = {}
const CATEGORIES := ["地名对不上", "图上没有这种水", "图上没有这种捉法的点位", "季节天气时段凑不到一起", "别的条件挡着"]

var _gates: Array = []        # 关卡编号（World.GATES 的，加上 BOAT）
var _map_gates := {}          # 图 -> [这张图上挡路格的关卡]
var _labels := {}             # 图 -> {开着的关卡: 连通标号}
var _subsets: Array = []      # 关卡组合，按个数从少到多
var _reached: Array = []      # 和 _subsets 对应：{"图#开着的关卡#块": true}
var _season_w := {}
var _fixed := {}
var _ledger := {}             # 物品名 -> {"get": 怎么得到, "ok": 总账写可达}


func run() -> void:
	_weather_tables()
	_read_ledger()
	_world()
	_fish_waters()
	_insect_spots()
	_fish_rows()
	_insect_rows()
	_summarize()


# ---------------------------------------------------------------- 天气、钟点

func _weather_tables() -> void:
	var c: Dictionary = WeatherCalendar.template()
	for s in SEASONS:
		var w := {}
		for i in WEATHERS.size(): w[WEATHERS[i]] = int(c.weights[s][i])
		_season_w[s] = w
	_fixed = c.get("fixed", {}).duplicate(true)


## 这一季第 day 天可能是什么天气（固定天气日只有那一种）。
func day_weathers(season: String, day: int) -> Array:
	var f := str(_fixed.get(season, {}).get(str(day), ""))
	if f != "": return [f]
	var out := []
	for w in WEATHERS:
		if int(_season_w[season][w]) > 0: out.append(w)
	return out


## 这一季可能有哪些天气（days 给了就只看这几天）。
func season_weathers(season: String, days: Array = []) -> Array:
	var out := []
	for d in (days if not days.is_empty() else range(1, 29)):
		for w in day_weathers(season, int(d)):
			if not w in out: out.append(w)
	return ordered(out, WEATHERS)


## 有积水的日子里今天可能是什么天气（会话 _puddle_day：今天或昨天下雨、雷雨）。
func puddle_weathers(season: String, days: Array = []) -> Array:
	var out := []
	for d in (days if not days.is_empty() else range(1, 29)):
		var today := day_weathers(season, int(d))
		var prev := day_weathers(season, int(d) - 1) if int(d) > 1 else day_weathers(SEASONS[(SEASONS.find(season) + 3) % 4], 28)
		var wet_before := "rain" in prev or "storm" in prev
		for w in today:
			if (wet_before or w in ["rain", "storm"]) and not w in out: out.append(w)
	return ordered(out, WEATHERS)


static func ordered(list: Array, order: Array) -> Array:
	var out := []
	for x in order:
		if x in list: out.append(x)
	for x in list:
		if not x in out: out.append(x)
	return out


## 时段并起来（[开始, 结束) 分钟），重叠、相接的合成一段。
static func merge_windows(list: Array) -> Array:
	var sorted := list.duplicate(true)
	sorted.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	var out := []
	for w in sorted:
		if int(w[1]) <= int(w[0]): continue
		if not out.is_empty() and int(w[0]) <= int(out[-1][1]): out[-1][1] = maxi(int(out[-1][1]), int(w[1]))
		else: out.append([int(w[0]), int(w[1])])
	return out


static func cut_windows(a: Array, b: Array) -> Array:
	var out := []
	for x in a:
		for y in b:
			var lo := maxi(int(x[0]), int(y[0]))
			var hi := mini(int(x[1]), int(y[1]))
			if lo < hi: out.append([lo, hi])
	return merge_windows(out)


## 鱼表的时段（0～1440 分钟，过了半夜的已拆成两段）换成会话时钟的钟点（360～1560）：时钟到 1440 以后按“分钟 % 1440”比。
static func clock_windows(windows: Array) -> Array:
	var out := []
	for w in windows:
		var a := int(w[0])
		var b := int(w[1])
		if maxi(a, DAY_START) < mini(b, 1440): out.append([maxi(a, DAY_START), mini(b, 1440)])
		if maxi(a, 0) < mini(b, DAY_END - 1440): out.append([maxi(a, 0) + 1440, mini(b, DAY_END - 1440) + 1440])
	return merge_windows(out)


## 会话时钟的分钟数写成钟点：1440 作结束是“24点”，过了半夜是“次日几点”。
static func clock_text(m: int, is_end: bool = false) -> String:
	var h := m / 60
	var mm := m % 60
	var t := ("%d点" % h) if h < 24 or (h == 24 and mm == 0 and is_end) else ("次日%d点" % (h - 24))
	return t if mm == 0 else t + "%d分" % mm


static func windows_text(list: Array) -> String:
	if list.size() == 1 and int(list[0][0]) <= DAY_START and int(list[0][1]) >= DAY_END: return "全天（6点～次日2点）"
	var parts := []
	for w in list: parts.append("%s～%s" % [clock_text(int(w[0])), clock_text(int(w[1]), true)])
	return "、".join(parts) if not parts.is_empty() else "（没有）"


static func seasons_text(list: Array) -> String:
	if list.size() == 4: return "四季"
	return "".join(ordered(list, SEASONS).map(func(s): return SEASON_CN.get(s, s)))


static func weather_text(list: Array) -> String:
	if list.size() >= WEATHERS.size(): return "天气不限"
	return "、".join(ordered(list, WEATHERS).map(func(w): return WEATHER_CN.get(w, w)))


# ---------------------------------------------------------------- 物品总账（要带的东西、道具从哪来）

func _read_ledger() -> void:
	var path := "res://docs/systems/内容与解锁依赖_物品总账.csv"
	if not FileAccess.file_exists(path): return
	var f := FileAccess.open(path, FileAccess.READ)
	var head := f.get_csv_line()
	var i_name := head.find("名称")
	var i_get := head.find("获取")
	var i_made := head.find("配方和加工")
	var i_reward := head.find("奖励")
	var i_ok := head.find("可达")
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() <= maxi(i_name, i_ok): continue
		var bits := []
		for i in [i_get, i_made, i_reward]:
			if i >= 0 and str(row[i]) != "": bits.append(str(row[i]))
		if not _ledger.has(row[i_name]): _ledger[row[i_name]] = {"from": "；".join(bits), "ok": str(row[i_ok]) == "是"}


## 一样东西有没有、从哪来：{"id", "ok"（物品表里有、总账写可达）, "from"（总账的获取、配方、奖励）}。
func item_info(name: String) -> Dictionary:
	var id := ItemNames.id(name)
	var row: Dictionary = _ledger.get(name, {})
	return {"id": id, "ok": id != "" and bool(row.get("ok", true)), "from": str(row.get("from", ""))}


## “要带××（从哪来）”。
func need_text(name: String) -> String:
	var info := item_info(name)
	return "要%s（%s）" % [name, str(info.from)] if str(info.from) != "" else "要" + name


# ---------------------------------------------------------------- 走一遍全世界

func _world() -> void:
	_gates = World.GATES.keys()
	_gates.sort()
	_gates.append(BOAT)
	for g in World.GATES:
		var spec: Dictionary = World.GATES[g]
		if spec.has("exit_to"): continue
		if not _map_gates.has(spec.area): _map_gates[spec.area] = []
		_map_gates[spec.area].append(g)
	var n := _gates.size()
	for mask in range(1 << n):
		var subset := []
		for i in n:
			if mask & (1 << i): subset.append(_gates[i])
		_subsets.append(subset)
	_subsets.sort_custom(func(a, b): return a.size() < b.size() if a.size() != b.size() else str(a) < str(b))
	for subset in _subsets: _reached.append(_walk(subset))
	for id in World.AREAS:
		var spec: Dictionary = World.spec(id)
		if spec.get("interior", false) or not TileMaps.has(id): continue
		var req := _map_req(id)
		maps[id] = {"name": World.area_name(id), "req": _subsets[req] if req >= 0 else null, "req_text": req_text(req) if req >= 0 else "走不到"}


func _label(map: String, open_gates: Array) -> Dictionary:
	var f: Dictionary = TileMaps.facts(map)
	var size: Vector2i = f.size
	var open := PackedByteArray()
	open.resize(size.x * size.y)
	for i in open.size(): open[i] = 1 if f.blocked[i] == 0 else 0
	for gid in open_gates:
		for r in World.GATES[gid].cells:
			for y in range(r[1], r[1] + r[3]):
				for x in range(r[0], r[0] + r[2]):
					if x >= 0 and y >= 0 and x < size.x and y < size.y: open[y * size.x + x] = 1
	var lab := PackedInt32Array()
	lab.resize(open.size())
	lab.fill(-1)
	var count := 0
	for start in open.size():
		if open[start] == 0 or lab[start] >= 0: continue
		var todo := [start]
		lab[start] = count
		while not todo.is_empty():
			var i: int = todo.pop_back()
			var c := Vector2i(i % size.x, i / size.x)
			for d in N4:
				var m: Vector2i = c + d
				if m.x < 0 or m.y < 0 or m.x >= size.x or m.y >= size.y: continue
				var j := m.y * size.x + m.x
				if open[j] == 1 and lab[j] < 0:
					lab[j] = count
					todo.append(j)
		count += 1
	return {"label": lab, "size": size, "key": ",".join(open_gates)}


## 这张图在这组关卡开着时的连通标号（只有关卡所在的图才分开没开）。
func _lab(map: String, subset: Array) -> Dictionary:
	var here := []
	for g in _map_gates.get(map, []):
		if g in subset: here.append(g)
	var key := ",".join(here)
	if not _labels.has(map): _labels[map] = {}
	if not _labels[map].has(key): _labels[map][key] = _label(map, here)
	return _labels[map][key]


func _lab_at(L: Dictionary, c: Vector2i) -> int:
	var size: Vector2i = L.size
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y: return -1
	return L.label[c.y * size.x + c.x]


func _seed(reached: Dictionary, todo: Array, map: String, pos: Vector2, subset: Array) -> void:
	if not TileMaps.has(map) or map in SKIP_MAPS: return
	var L := _lab(map, subset)
	var l := _lab_at(L, Vector2i((pos / T).floor()))
	if l < 0: return
	var key := "%s#%s#%d" % [map, L.key, l]
	if reached.has(key): return
	reached[key] = true
	todo.append([map, l])


## 门、出口从哪几个连通块碰得到（出口站进格子里，门站在门格四周 8 格里；同 world_audit.gd）。
func _touches(L: Dictionary, e: Dictionary, l: int) -> bool:
	for c in e.cells:
		var cc := Vector2i(c)
		var around := [cc] if e.kind == "出口" else [cc + Vector2i(0, 1), cc + Vector2i(0, -1), cc + Vector2i(1, 0), cc + Vector2i(-1, 0), cc + Vector2i(1, 1), cc + Vector2i(-1, 1), cc + Vector2i(1, -1), cc + Vector2i(-1, -1)]
		for a in around:
			if _lab_at(L, a) == l: return true
	return false


func _walk(subset: Array) -> Dictionary:
	var reached := {}
	var todo := []
	_seed(reached, todo, "farm", ClearMap.SPAWN, subset)
	_seed(reached, todo, "farm", World.exit_arrive("home_to_farm"), subset)
	for m in SPECIAL_ENTRY:
		if TileMaps.has(m) and TileMaps.facts(m).get("points", {}).has("进门"): _seed(reached, todo, m, TileMaps.facts(m).points["进门"], subset)
	while not todo.is_empty():
		var cur: Array = todo.pop_back()
		var map: String = cur[0]
		var l: int = cur[1]
		var L := _lab(map, subset)
		for e in TileMaps.facts(map).get("exits", []):
			if not _touches(L, e, l): continue
			var t := World.tile_target(e)
			if t.is_empty() or not TileMaps.has(str(t.area)): continue
			var locked := false
			for g in World.GATES:
				var spec: Dictionary = World.GATES[g]
				if spec.has("exit_to") and spec.area == map and str(spec.exit_to) == str(t.area) and not g in subset: locked = true
			if locked: continue
			_seed(reached, todo, str(t.area), Vector2(t.position), subset)
		if BOAT in subset and map == str(World.BOAT.area):
			for a in ["dock", "island"]:
				if _near_lab(map, World.boat_at(a), World.BOAT_REACH, L, l): _seed(reached, todo, map, World.boat_at("island" if a == "dock" else "dock"), subset)
	return reached


func _near_lab(_map: String, pos: Vector2, reach: float, L: Dictionary, l: int) -> bool:
	var c := Vector2i((pos / T).floor())
	var r := int(ceil(reach / T)) + 1
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cc := c + Vector2i(dx, dy)
			if _lab_at(L, cc) == l and ((Vector2(cc) + Vector2(0.5, 0.5)) * T).distance_to(pos) <= reach: return true
	return false


## 这一格最少要开哪组关卡才走得到（_subsets 的序号；走不到为 -1）。
var _sub_labs := {}  # 图 -> [每组关卡对应的连通标号]
func cell_req(map: String, c: Vector2i) -> int:
	if not TileMaps.has(map) or map in SKIP_MAPS: return -1
	if not _sub_labs.has(map): _sub_labs[map] = _subsets.map(func(subset): return _lab(map, subset))
	var labs: Array = _sub_labs[map]
	for i in labs.size():
		var l := _lab_at(labs[i], c)
		if l >= 0 and _reached[i].has("%s#%s#%d" % [map, labs[i].key, l]): return i
	return -1


## 站在 pos 周围 reach 以内（格子中心算）最少要开哪组关卡；够不着为 -1。
func near_req(map: String, pos: Vector2, reach: float) -> int:
	var c := Vector2i((pos / T).floor())
	var r := int(ceil(reach / T)) + 1
	var best := -1
	var low := _map_req(map)
	if low < 0: return -1
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cc := c + Vector2i(dx, dy)
			if ((Vector2(cc) + Vector2(0.5, 0.5)) * T).distance_to(pos) > reach: continue
			var q := cell_req(map, cc)
			if q >= 0 and (best < 0 or q < best): best = q
			if best == low: return best
	return best


## 这张图最少要开哪组关卡才进得去（走不到为 -1）。
var _map_req_cache := {}
func _map_req(map: String) -> int:
	if not _map_req_cache.has(map):
		_map_req_cache[map] = -1
		for i in _subsets.size():
			if _reached[i].keys().any(func(key): return str(key).begins_with(map + "#")):
				_map_req_cache[map] = i
				break
	return int(_map_req_cache[map])


## 关卡组合的说明（空的为“开局就能去”）。
func req_text(index: int) -> String:
	if index < 0: return "走不到"
	var parts := []
	for g in _subsets[index]: parts.append(gate_text(g))
	return "开局就能去" if parts.is_empty() else "；".join(parts)


func req_gates(index: int) -> Array:
	return _subsets[index].duplicate() if index >= 0 else []


## 一处关卡怎么打通（动词开头，前面能接“要先”）。
func gate_text(g: String) -> String:
	if g == BOAT:
		var cost := []
		for k in World.BOAT.needs[0]: cost.append("%s %d" % [ItemNames.name_of(str(k)), int(World.BOAT.needs[0][k])])  # 表里写编号（2026-11-15）
		return "修好天镜湖码头的旧船、坐船上湖心岛（%s、%dG，找浦田岩男）" % ["、".join(cost), int(World.BOAT.money)]
	var spec: Dictionary = World.GATES[g]
	var where := World.area_name(str(spec.area))
	if spec.has("tool"):
		return "%s%s的%s（%s%s以上）" % ["砍开" if str(spec.tool) == "axe" else "敲开", where, spec.name, Config.TOOL_LEVEL_NAMES[int(spec.level)], World.TOOL_NAMES.get(str(spec.tool), str(spec.tool)).substr(0, 1)]
	if spec.has("needs"):
		var cost := []
		for k in spec.needs: cost.append("%s %d" % [ItemNames.name_of(str(k)), int(spec.needs[k])])
		return "修好%s的%s（%s、%dG）" % [where, spec.name, "、".join(cost), int(spec.get("money", 0))]
	if spec.has("region"):
		return "打开%s的%s（先修好惊蛰宫%s）" % [where, spec.name, region_name(str(spec.region))]
	return "打通%s的%s" % [where, spec.name]


static func region_name(id: String) -> String:
	for row in Config.TEMPLE_REGIONS:
		if str(row[0]) == id: return str(row[1])
	return id


# ---------------------------------------------------------------- 钓鱼的水

func _fish_waters() -> void:
	for map in World.FISHING_POOLS:
		if not TileMaps.has(map): continue
		var f: Dictionary = TileMaps.facts(map)
		var size: Vector2i = f.size
		var near := {}
		for i in f.water.size():
			if f.water[i] == 0: continue
			var c := Vector2i(i % size.x, i / size.x)
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					near[c + Vector2i(dx, dy)] = true
		var found := {}
		for c in near:
			if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y or f.blocked[c.y * size.x + c.x] != 0: continue
			var sites := World.fishing_sites_near(map, (Vector2(c) + Vector2(0.5, 0.5)) * T)
			if sites.is_empty(): continue
			var q := cell_req(map, c)
			if q < 0: continue
			for site in sites:
				if not found.has(site): found[site] = {"cells": 0, "req": q, "at": [c.x, c.y]}
				found[site].cells = int(found[site].cells) + 1
				if q < int(found[site].req): found[site].req = q; found[site].at = [c.x, c.y]
		waters[map] = found


# ---------------------------------------------------------------- 捉虫的点位

func _add_spot(method: String, map: String, req: int, where: String = "") -> void:
	if req < 0 or map == "": return
	if not spots.has(method): spots[method] = {}
	if not spots[method].has(map): spots[method][map] = {"n": 0, "req": req, "where": where}
	spots[method][map].n = int(spots[method][map].n) + 1
	if req < int(spots[method][map].req): spots[method][map].req = req
	if where != "" and str(spots[method][map].where) == "": spots[method][map].where = where


## 每天换位置的点：看几天里够不够得着，取最少要开的关卡。
func _daily_req(area: String, reach: float, at: Callable) -> int:
	var best := -1
	for day in range(1, SPOT_DAYS + 1):
		ClearMap.daily_context(SPOT_SEED, day)
		var pos: Vector2 = at.call()
		if pos.x < 0: continue
		var q := near_req(area, pos, reach)
		if q >= 0 and (best < 0 or q < best): best = q
		if best == 0: break
	return best


func _insect_spots() -> void:
	# 农场开局地上的杂物（树、杂草、高草……）是游戏界面开局摆上的（farm.gd 调 ClearMap.use_farm_debris(true)），这里照摆，算完放回原样。
	var had_debris := not ClearMap.objects().is_empty()
	ClearMap.use_farm_debris(true)
	_insect_spots_here()
	if not had_debris: ClearMap.use_farm_debris(false)


func _insect_spots_here() -> void:
	# 网捉：捕虫点（停用的不算）；虫池按捕虫点的虫池图（capture_habitat），人站在 capture_area。
	for id in ClearMap.capture_ids():
		if ClearMap.capture_retired(id): continue
		var area := ClearMap.capture_area(id)
		_add_spot("net", ClearMap.capture_habitat(id), _daily_req(area, ClearMap.CAPTURE_REACH, func(): return ClearMap.capture_spot(id)), World.area_name(area))
	for id in ClearMap.STONE_SPOTS:
		_add_spot("stone", ClearMap.stone_area(id), _daily_req(ClearMap.stone_area(id), ClearMap.STONE_REACH, func(): return ClearMap.stone_spot(id)))
	for id in ClearMap.BUSH_SPOTS:
		var q := _daily_req(ClearMap.bush_area(id), ClearMap.STONE_REACH, func(): return ClearMap.bush_spot(id))
		_add_spot("bush", ClearMap.bush_area(id), q)
		_add_spot("bush_night", ClearMap.bush_area(id), q)
	for id in ClearMap.PUDDLE_SPOTS:
		var area := ClearMap.puddle_area(id)
		if not maps.has(area): continue
		_add_spot("puddle", area, _daily_req(area, ClearMap.STONE_REACH, func(): return ClearMap.puddle_spot(id)))
	ClearMap.daily_context(0, 1)
	# 摇树、抹诱饵：会话 _lightning_trees 的树（农场开局的树，加上每张图的野树）。
	var farm_objects := ClearMap.objects()
	for tile in farm_objects:
		if ClearMap.TREE_KINDS.has(farm_objects[tile].kind):
			var q := near_req("farm", ClearMap.tile_center(tile), Session.HONEY_REACH)
			_add_spot("tree", "farm", q)
			_add_spot("honey", "farm", q)
	for area in maps:
		var best := -1
		var list: Array = World.trees(area)
		for p in list:
			var q := near_req(area, Vector2(p[0], p[1]), Session.HONEY_REACH)
			if q >= 0 and (best < 0 or q < best): best = q
			if best >= 0 and best == _map_req(area): break
		if best >= 0:
			_add_spot("tree", area, best)
			_add_spot("honey", area, best)
			spots.tree[area].n = list.size()
			spots.honey[area].n = list.size()
	# 树洞：林子图固定三棵老树；每张图排第一的那棵是“最老的树”（叶䗛这类只待在它上面）。
	var first := {}
	for key in Session._hollow_trees():
		var area := str(key).get_slice("|", 0)
		var tree: Array = World.trees(area)[int(str(key).get_slice("|", 1))]
		var q := near_req(area, Vector2(tree[0], tree[1]) + Vector2(0, 16), ClearMap.STONE_REACH)
		_add_spot("hollow", area, q)
		if not first.has(area):
			# 最老的树：看树洞（站树下一格 30 以内）或摇它（40 以内）都算。
			first[area] = true
			var shake := near_req(area, Vector2(tree[0], tree[1]), Session.HONEY_REACH)
			_add_spot("old_tree", area, q if shake < 0 else (shake if q < 0 else mini(q, shake)))
	for area in Session.WOOD_AREAS:
		for i in Session._open_tree_spots(area, Vector2(-26, 14)):
			var tree: Array = World.trees(area)[i]
			_add_spot("log", area, near_req(area, Vector2(tree[0], tree[1]) + Vector2(-26, 14), ClearMap.STONE_REACH))
	for area in Session.LEAF_PILE_AREAS:
		for i in Session._open_tree_spots(area, Vector2(18, 10)):
			var tree: Array = World.trees(area)[i]
			_add_spot("leaves", area, near_req(area, Vector2(tree[0], tree[1]) + Vector2(18, 10), ClearMap.STONE_REACH))
	# 没有野树的图上的落叶堆（ClearMap.LEAF_SPOTS，每天换位置）。
	for id in ClearMap.LEAF_SPOTS:
		var area := str(ClearMap.LEAF_SPOTS[id][0])
		_add_spot("leaves", area, _daily_req(area, ClearMap.STONE_REACH, func(): return ClearMap.leaf_spot(id)))
	ClearMap.daily_context(0, 1)
	for area in InsectLife.method_areas("shallow"):
		for p in Session._shore_spots(str(area)):
			_add_spot("shallow", str(area), near_req(str(area), p, ClearMap.STONE_REACH))
	# 诱虫灯、陷阱杯：放在走得到的地上就行（诱虫灯只能放 LAMP_AREAS，陷阱杯户外哪张图都行）。
	for area in maps:
		var req := _map_req(area)
		if req < 0: continue
		if area in Session.LAMP_AREAS: _add_spot("lamp", area, req)
		_add_spot("trap", area, req)
		if area == World.FARM: _add_spot("hoe", area, req)
	# 镰刀割高草：每天补杂物的区里会长高草的格（冬天不长）；农场开局地上的草、杂草也算（割完就没了）。
	for area in WildDebris.areas():
		var cells: Dictionary = WildDebris.cells(area)
		for zone in cells:
			if not WildDebris.MIX.get(zone, []).any(func(r): return str(r[0]) == "tallgrass"): continue
			var best := -1
			for c in cells[zone]:
				var q := cell_req(area, c)
				if q >= 0 and (best < 0 or q < best): best = q
				if best == 0: break
			_add_spot("grass", area, best, "补杂物区的高草")
	# 农场开局的杂草、高草：镰刀割障碍（会话 clear_obstacle，种类看 SICKLE_FIND_KINDS）也按“割草”找虫。
	var objects := ClearMap.objects()
	for tile in objects:
		if str(objects[tile].kind) in Session.SICKLE_FIND_KINDS:
			_add_spot("grass_farm_start", "farm", near_req("farm", ClearMap.tile_center(tile), ClearMap.REACH))
			if int(spots.grass_farm_start.farm.req) == _map_req("farm"): break


# ---------------------------------------------------------------- 鱼

func _fish_rows() -> void:
	var eco: Dictionary = FarmFishing.ecology()
	for id in eco.get("ordered_ids", []):
		var sp: Dictionary = eco.species[id]
		var e: Dictionary = sp.ecology
		var item: Dictionary = Catalog.item(str(id))
		var key := str(sp.get("reference_id", "")).trim_prefix("items_v2:")
		var raw: Dictionary = Catalog.doc().items.get(key, {}).get("fish", {})
		var row := {"kind": "fish", "id": str(id), "key": key, "name": str(sp.name), "stars": int(sp.difficulty_stars), "price": int(sp.source_sale_price),
			"icon": str(item.get("icon", Catalog.doc().items.get(key, {}).get("icon", ""))), "source": "wild", "ways": [], "special": [], "problems": [], "notes": [],
			"table": {"waters": e.locations_any.duplicate(), "seasons": e.seasons_any.duplicate(), "windows": clock_windows(e.minute_windows_any), "weather": e.weather_any.duplicate(),
				"spot": str(raw.get("spot", "")), "day": int(e.get("day_of_season", 0))}}
		var area := str(e.get("area", ""))
		var day := int(e.get("day_of_season", 0))
		var days := [day] if day > 0 else []
		var windows := clock_windows(e.minute_windows_any)
		if raw.has("spot"):
			if area == "" or not maps.has(area):
				_problem(row, "地名对不上", "鱼表写只在“%s”出，现在的世界里没有这张户外图（spot 要写 clear_world.gd 的 AREAS 编号）" % str(raw.spot))
			else:
				row.special.append("只在%s出" % World.area_name(area))
		for w in e.locations_any:
			if not WATER_CN.has(w): _problem(row, "地名对不上", "鱼表的水域“%s”游戏里没有" % str(w))
		if day > 0: row.special.append("只在每季第 %d 天（%s）" % [day, "惊蛰" if day == 6 else "满月" if day == 15 else "固定日子"])
		if int(sp.difficulty_stars) == 5: row.special.append("五星鱼每种只能钓一次（钓到过就不再上钩）")
		if windows.is_empty(): _problem(row, "季节天气时段凑不到一起", "时段 %s 不在一天的钟点里（6点～次日2点）" % str(e.minute_windows_any))
		for w in e.locations_any:
			var where := []
			var req := {}
			for map in waters:
				if area != "" and map != area: continue
				if waters[map].has(w):
					where.append(map)
					req[map] = int(waters[map][w].req)
			if where.is_empty():
				var text := "%s里没有%s（%s）" % [World.area_name(area), WATER_CN.get(w, w), _water_kinds_text(area)] if area != "" else "哪张图都没有能钓的%s" % WATER_CN.get(w, w)
				row.notes.append(text)
				continue
			var way := _way(w, WATER_CN.get(w, w), where, req, e.seasons_any, windows, days)
			for s in e.seasons_any:
				var ws := []
				for x in season_weathers(s, days):
					if x in e.weather_any: ws.append(x)
				if not ws.is_empty(): way.weather[s] = ws
			_finish_way(row, way)
		if row.ways.is_empty() and row.problems.is_empty():
			if row.notes.is_empty(): _problem(row, "季节天气时段凑不到一起", "%s的天气（%s）在它出没的季节（%s）%s里碰不到" % [str(sp.name), weather_text(e.weather_any), seasons_text(e.seasons_any), "那天" if day > 0 else ""])
			else:
				_problem(row, "图上没有这种水", "；".join(row.notes))
				row.notes = []
		_status(row)
		fish.append(row)


func _water_kinds_text(area: String) -> String:
	var have: Array = waters.get(area, {}).keys()
	return "这张图能钓的是" + "、".join(have.map(func(w): return WATER_CN.get(w, w))) if not have.is_empty() else "这张图没有能钓的水"


# ---------------------------------------------------------------- 虫

func _insect_rows() -> void:
	var all: Dictionary = InsectLife.species()
	var ids := all.keys()
	ids.sort_custom(func(a, b): return str(all[a].get("reference_id", a)) < str(all[b].get("reference_id", b)))
	var net_pool := {}
	var rules: Dictionary = InsectLife.capture_rules(InsectLife.CAPTURE_VERSION)
	for entry in rules.net.pool: net_pool[str(entry.id)] = entry
	var net_hours: Array = rules.net.get("hours", [[DAY_START, 1440]])
	for id in ids:
		var m: Dictionary = all[id]
		var key := str(m.get("reference_id", "")).trim_prefix("items_v2:")
		var raw: Dictionary = Catalog.doc().items.get(key, {})
		var data: Dictionary = raw.get("insect", {})
		var name := str(m.name)
		var row := {"kind": "insect", "id": str(id), "key": key, "name": name, "stars": int(m.stars), "price": int(m.get("source_sale_price", 0)),
			"icon": str(raw.get("icon", "")), "source": "wild", "ways": [], "special": [], "problems": [], "notes": [],
			"table": {"where": data.get("where", []).duplicate(), "seasons": data.get("seasons", []).duplicate(), "windows": merge_windows(m.get("species_hours", [])),
				"weather": m.get("species_weather", []).duplicate(), "methods": data.get("methods", []).duplicate(), "rare": InsectLife.rare_condition(str(id))}}
		for w in data.get("where", []):
			if not maps.has(str(w)) and not str(w) in InsectCatalog.SPECIAL_WHERE:
				_problem(row, "地名对不上", "虫表写它在“%s”出没，现在的世界里没有这个地名（地图编号见 clear_world.gd 的 AREAS）" % str(w))
		if InsectLife.supernatural_name(name) and not InsectLife.SUPERNATURAL[name].get("altar", false):
			_spirit_row(row, name)
		elif str(m.get("acquisition_kind", "")) == "amber_revival":
			_amber_row(row, name)
		elif str(m.get("acquisition_kind", "")) == "altar_reward":
			pass  # 金蝉：等别的虫都算完再看珍虫之坛（见下面）
		else:
			_wild_row(row, m, net_pool.get(str(id), {}), net_hours)
		insects.append(row)
	for row in insects:
		if str(row.source) == "wild" and str(InsectLife.metadata(row.id).get("acquisition_kind", "")) == "altar_reward": _altar_row(row)
		_status(row)


func _wild_row(row: Dictionary, m: Dictionary, net_entry: Dictionary, net_hours: Array) -> void:
	var id := str(row.id)
	var methods: Array = m.get("capture_methods", [])
	var weather: Array = m.get("species_weather", [])
	var rare := InsectLife.rare_condition(id)
	var habitats: Array = m.get("habitat_alternatives", [])
	if habitats.is_empty():
		_problem(row, "地名对不上", "虫表写的出没地图（%s）没有一张是野外的图" % "、".join(row.table.where))
		return
	if rare != "": row.special.append("稀有：" + str(InsectLife.CONDITION_TEXT[rare]) + "才出现")
	for habitat in habitats:
		var hmaps: Array = habitat.source_location_names
		var hseasons: Array = habitat.seasons
		# 网捉（捕虫点）：虫池照 capture_rules(3)；稀有条件照会话 _capture_projection 里的 _rare_ok(…, "net", …)。
		if "net" in methods and not net_entry.is_empty() and not rare in ["bait", "old_tree"]:
			var where := []
			var req := {}
			for map in spots.get("net", {}):
				if map in net_entry.maps and map in hmaps:
					where.append(map)
					req[map] = int(spots.net[map].req)
			var allowed := []
			for w in WEATHERS:
				if w in net_entry.weather or (w == "storm" and "rain" in net_entry.weather): allowed.append(w)
			_wild_way(row, "net", where, req, net_entry.seasons, merge_windows(net_hours), allowed, rare)
		for k in WANTED:
			if not methods.any(func(x): return x in WANTED[k]): continue
			if k == "bush_night" and not str(row.name) in InsectLife.SINGERS: continue
			if rare == "bait" and not RARE_METHOD[k] in ["honey", "trap"]: continue
			if rare == "old_tree" and not k in ["tree", "hollow"]: continue
			var table: Dictionary = spots.get("old_tree" if rare == "old_tree" else k, {})
			var where := []
			var req := {}
			for map in table:
				if map in hmaps:
					where.append(map)
					req[map] = int(table[map].req)
			if k == "grass":
				# 野外补杂物区的高草冬天不长；农场开局地上的杂草、高草一年四季都能割（割完就没了），分成两条写。
				var wild := where.filter(func(a): return a != "farm")
				var wild_req := {}
				for a in wild: wild_req[a] = req[a]
				_wild_way(row, k, wild, wild_req, hseasons.filter(func(s): return s != "winter"), METHOD_WINDOWS.get(k, [[DAY_START, DAY_END]]), weather, rare)
				if "farm" in hmaps and spots.get("grass_farm_start", {}).has("farm"):
					_wild_way(row, k, ["farm"], {"farm": int(spots.grass_farm_start.farm.req)}, hseasons.duplicate(), METHOD_WINDOWS.get(k, [[DAY_START, DAY_END]]), weather, rare)
				continue
			_wild_way(row, k, where, req, hseasons.duplicate(), METHOD_WINDOWS.get(k, [[DAY_START, DAY_END]]), weather, rare)
	# 表、图鉴、游戏三者一致（2026-11-15 主管定）：虫表写的每张图、每种捉法，那张图上都要有这种捉法的点位；
	# 稀有条件盖过的捉法（只吃诱饵、只待在最老的树上）和 EXCEPTIONS 里按规划就没有的，写成特例。对不上的记成提醒，测试会报。
	var used_maps := {}
	for way in row.ways:
		for map in way.maps: used_maps[map] = true
	for code in methods:
		if not METHOD_SPOTS.has(code): continue
		if (rare == "bait" and code != "honey") or (rare == "old_tree" and not code in ["tree", "hollow"]):
			_exception(row, "虫表写了“%s”，但%s（稀有条件盖过表里的捉法，开发定；图鉴只写%s）" % [_method_name(code), _why_no_method(code, row, rare), "抹诱饵" if rare == "bait" else "摇树、看树洞"])
			continue
		for habitat in habitats:
			for map in habitat.source_location_names:
				if _has_spot(str(code), str(map), rare): continue
				var reason := str(EXCEPTIONS.get("%s|%s" % [code, map], ""))
				if reason != "": _exception(row, "虫表写它在%s能“%s”，%s没有这种点位：%s" % [World.area_name(str(map)), _method_name(code), World.area_name(str(map)), reason])
				else: row.notes.append("虫表写它在%s能“%s”，但%s没有这种捉法的点位（%s）" % [World.area_name(str(map)), _method_name(code), World.area_name(str(map)), _spot_list(str(map))])
	for habitat in habitats:
		for map in habitat.source_location_names:
			if not used_maps.has(map): row.notes.append("虫表写它在%s出没，但在%s用它的捉法都抓不到（%s）" % [World.area_name(str(map)), World.area_name(str(map)), _spot_list(str(map))])
	# 时段：图鉴写的就是游戏卡的（陷阱杯埋一整夜不看钟点，不算）。
	var shown := merge_windows(row.table.windows)
	var actual := []
	for way in row.ways:
		if str(way.key) != "trap": actual.append_array(way.windows)
	actual = merge_windows(actual)
	if not actual.is_empty() and str(shown) != str(actual):
		row.notes.append("图鉴写的出没时段是 %s，捉的时候游戏卡的是 %s" % [windows_text(shown), windows_text(actual)])
	if row.ways.is_empty() and row.problems.is_empty():
		var reasons := []
		for line in row.notes:
			if str(line).begins_with("虫表写它在") and "点位" in str(line): reasons.append(line)
		_problem(row, "图上没有这种捉法的点位" if not reasons.is_empty() else "季节天气时段凑不到一起", "；".join(reasons) if not reasons.is_empty() else "季节、天气、时段凑不到一起")


func _method_name(code: String) -> String:
	for k in InsectCatalog.METHODS:
		if InsectCatalog.METHODS[k] == code: return str(k)
	return code


func _maps_text(list: Array) -> String:
	return "、".join(list.map(func(a): return World.area_name(str(a)) if maps.has(str(a)) else SPECIAL_WHERE_CN.get(str(a), str(a))))


func _why_no_method(code: String, row: Dictionary, rare: String) -> String:
	var where := "它出没的图（%s）都" % _maps_text(row.table.where)
	if rare == "bait" and not code in ["honey"]: return "它是稀有虫，只来吃抹在树上的诱饵、掉进陷阱杯（会话 _rare_ok），这样找不到"
	if rare == "old_tree" and not code in ["tree", "hollow"]: return "它是稀有虫，只待在最老的那棵树上，这样找不到"
	match code:
		"net": return where + "没有捕虫点（捕虫点只在%s）" % _maps_text(spots.get("net", {}).keys())
		"lamp": return where + "放不了诱虫灯（只能放在%s）" % _maps_text(Session.LAMP_AREAS)
		"leaves": return where + "没有落叶堆（只在%s）" % _maps_text(Session.LEAF_PILE_AREAS)
		"hollow": return where + "没有树洞老树（只在%s）" % _maps_text(Session.HOLLOW_AREAS)
		"honey": return where + "没有能抹诱饵的树"
		"tree": return where + ("没有能摇的树" if rare != "old_tree" else "没有“最老的那棵树”（只有%s的树洞老树）" % _maps_text(Session.HOLLOW_AREAS))
		"stone": return where + "没有翻得到的石块（石块在%s）" % _maps_text(spots.get("stone", {}).keys())
		"grass": return where + "没有能拨的草丛、能割的高草"
		"shallow": return where + "没有岸边浅水"
		"puddle": return where + "不出积水"
		"hoe": return where + "不能锄地（只有农场能锄）"
	return "用不了"


func _spot_list(map: String) -> String:
	var have := []
	for k in ["net", "stone", "bush", "tree", "hollow", "log", "leaves", "shallow", "lamp", "puddle", "grass"]:
		if spots.get(k, {}).has(map): have.append(METHOD_CN[k])
	return "这张图有：" + "、".join(have) if not have.is_empty() else "这张图没有捉虫的点位"


## 这张图上有没有虫表这种捉法的点位（只待在最老那棵树上的稀有虫要那张图有“最老的树”）。
func _has_spot(code: String, map: String, rare: String) -> bool:
	var keys: Array = ["old_tree"] if rare == "old_tree" and code in ["tree", "hollow"] else METHOD_SPOTS.get(code, [])
	return keys.any(func(k): return spots.get(k, {}).has(map))


func _exception(row: Dictionary, text: String) -> void:
	for e in exceptions:
		if e.id == row.id and e.text == text: return
	exceptions.append({"kind": row.kind, "id": row.id, "name": row.name, "text": text})


func _wild_way(row: Dictionary, k: String, where: Array, req: Dictionary, seasons: Array, windows: Array, weather: Array, rare: String) -> void:
	if where.is_empty() or seasons.is_empty(): return
	var days := [14, 15, 16] if rare == "full_moon" else []
	var win: Array = windows.duplicate(true)
	# 出没时段（会话 _rare_ok 照 InsectLife.active_at 卡）：陷阱杯埋一整夜，不看钟点。
	if not k in InsectLife.TIME_FREE_METHODS: win = cut_windows(win, merge_windows(row.table.windows))
	if rare == "night": win = cut_windows(win, [[NIGHT, DAY_END]])
	var allowed := weather.duplicate()
	if rare == "sun": allowed = allowed.filter(func(w): return w == "sun")
	if rare == "storm": allowed = allowed.filter(func(w): return w == "storm")
	var farm_grass := k == "grass" and where == ["farm"]
	var way := _way(k, "镰刀割草（农场开局）" if farm_grass else METHOD_CN[k], where, req, seasons, win, days)
	way.how = "用镰刀割农场开局地上的杂草、高草（2% 蹦出一只；割完就没了）" if farm_grass else METHOD_HOW.get(k, "")
	for s in seasons:
		var ws := []
		var possible := puddle_weathers(s, days) if k == "puddle" else season_weathers(s, days)
		for w in possible:
			if k == "puddle" or w in allowed: ws.append(w)
		if not ws.is_empty(): way.weather[s] = ws
	if rare == "old_tree": way.notes.append("只在每张林子图最老的那棵树上（%s）" % "、".join(where.map(func(a): return World.area_name(str(a)))))
	if k == "honey": way.notes.append(need_text(Session.LURE_BAIT))
	if k == "lamp": way.notes.append(need_text("诱虫灯"))
	if k == "trap": way.notes.append("要陷阱杯和饵（%s里任一样）" % "、".join(Session.TRAP_BAITS))
	if k == "grass": way.notes.append("要镰刀")
	if k in ["tree", "honey"] and "farm" in where: way.notes.append("农场只有开局地上那几棵树（砍倒就没了）")
	_finish_way(row, way)


func _way(key: String, label: String, where: Array, req: Dictionary, seasons: Array, windows: Array, days: Array) -> Dictionary:
	var sorted := where.duplicate()
	sorted.sort_custom(func(a, b): return int(req.get(a, 0)) < int(req.get(b, 0)) if int(req.get(a, 0)) != int(req.get(b, 0)) else str(a) < str(b))
	var needs := {}
	for map in sorted:
		if int(req.get(map, 0)) > 0: needs[map] = req_text(int(req[map]))
	return {"key": key, "label": label, "maps": sorted, "needs": needs, "seasons": ordered(seasons, SEASONS), "windows": windows, "days": days, "weather": {}, "how": "", "notes": []}


## 去掉凑不齐的季节；一季都不剩、或时段为空的这条抓法不算。
func _finish_way(row: Dictionary, way: Dictionary) -> void:
	var seasons := []
	for s in way.seasons:
		if way.weather.has(s) and not way.weather[s].is_empty(): seasons.append(s)
	way.seasons = seasons
	if seasons.is_empty() or way.windows.is_empty() or way.maps.is_empty(): return
	row.ways.append(way)


## 发现类捉法 k 在这张图、这一季的虫池（照 InsectLife.found_species 挑：捉法对得上、出没图和季节对得上；
## 天气、稀有条件、超自然虫是挑出来以后会话再拦的，这里不管）。测试拿它和 found_species 的实际结果对。
static func found_pool(k: String, map: String, season: String) -> Array:
	var out := []
	var all: Dictionary = InsectLife.configuration(3).get("species", {})
	for id in all:
		var m: Dictionary = all[id]
		if not m.capture_methods.any(func(x): return x in WANTED[k]): continue
		if k == "bush_night" and not str(m.name) in InsectLife.SINGERS: continue
		for habitat in m.habitat_alternatives:
			if map in habitat.source_location_names and season in habitat.seasons:
				out.append(str(id))
				break
	return out


# ---------------------------------------------------------------- 不在野外捉的虫：超自然虫、远古虫、金蝉

func _spirit_row(row: Dictionary, name: String) -> void:
	row.source = "spirit"
	var rule: Dictionary = InsectLife.SUPERNATURAL[name]
	row.special.append("超自然虫：要先修好惊蛰宫%s；每种只有一只，捉到后不再出现；捕虫点、翻找、诱饵、陷阱都不出它" % region_name(InsectLife.SPIRIT_UNLOCK))
	row.special.append("条件（游戏里不直接写，靠电视、爷爷残页、村民传说透露）：" + str(rule.get("text", "")))
	var area := str(rule.get("area", ""))
	var point := str(rule.get("point", ""))
	var where := []
	var req := {}
	if point == "burnt":
		# 雷雨天每张户外图的树每小时有机会被雷劈成焦木（会话 _lightning_trees），站到焦木旁 32 以内。
		for map in spots.get("tree", {}):
			where.append(map)
			req[map] = int(spots.tree[map].req)
	elif not maps.has(area):
		_problem(row, "地名对不上", "超自然虫条件写的地图“%s”现在的世界里没有" % area)
		return
	else:
		var at: Variant = TileMaps.facts(area).get("points", {}).get(point)
		if not at is Vector2:
			_problem(row, "图上没有这种捉法的点位", "%s没有叫“%s”的点位（超自然虫要站在那儿）" % [World.area_name(area), point])
			return
		var q := near_req(area, at, InsectLife.SPIRIT_REACH)
		if q < 0:
			_problem(row, "图上没有这种捉法的点位", "%s的“%s”走不到（站不到 %d 以内）" % [World.area_name(area), point, int(InsectLife.SPIRIT_REACH)])
			return
		where.append(area)
		req[area] = q
	var item := ItemNames.name_of(str(rule.get("item", ""))) if str(rule.get("item", "")) != "" else ""  # 表里写物品编号（2026-11-15）
	if item != "":
		var info := item_info(item)
		if not bool(info.ok):
			_problem(row, "别的条件挡着", "要带的“%s”物品表里没有或拿不到" % item)
			return
		row.special.append("要带%s%s（%s）" % [item, "，用掉" if rule.get("use", false) else "", str(info.from) if str(info.from) != "" else "来源见物品总账"])
	var windows := [[DAY_START, DAY_END]]
	match str(rule.get("time", "")):
		"night": windows = [[NIGHT, DAY_END]]
		"dawn": windows = [[DAY_START, 540]]
		"late": windows = [[1320, DAY_END]]
	var days := [14, 15, 16] if rule.get("full_moon", false) else []
	var seasons := [str(rule.season)] if rule.has("season") else SEASONS.duplicate()
	var way := _way("spirit", METHOD_CN.spirit, where, req, seasons, windows, days)
	way.how = "站在那儿按互动键，它现身后用网当场罩住（要带捕虫网）"
	if point == "burnt": way.notes.append("要站在被雷劈焦的树旁（雷雨天树会被劈成焦木）")
	elif point != "": way.notes.append("地点：%s的“%s”" % [World.area_name(area), point])
	for s in seasons:
		var ws := []
		for w in season_weathers(s, days):
			if not rule.has("weather") or w in rule.weather: ws.append(w)
		if not ws.is_empty(): way.weather[s] = ws
	_finish_way(row, way)
	if row.ways.is_empty(): _problem(row, "季节天气时段凑不到一起", "超自然虫的条件（%s）凑不到一起" % str(rule.get("text", "")))


func _amber_row(row: Dictionary, name: String) -> void:
	row.source = "amber"
	var weights: Dictionary = InsectLife.ancient_weights()
	if not weights.has(name) or not InsectLife.ANCIENT_PIECES.has(name):
		_problem(row, "别的条件挡着", "远古虫不在琥珀复苏的名单里（ANCIENT_WEIGHTS / ANCIENT_PIECES），挖不到碎块")
		return
	var parts: Array = InsectLife.ANCIENT_PIECES[name].parts
	row.special.append("不在野外捉：修好惊蛰宫%s后进试炼之窟挖琥珀石，有时挖出它的%s（%s，越深越常见），凑齐 %d 块（%s）放进古虫复苏箱复苏" % [
		region_name("ruin_01"), "化石块" if InsectLife.ANCIENT_PIECES[name].fossil else "含虫琥珀", "第 1 层约一成、第 100 层约三成", parts.size(), "、".join(parts)])


func _altar_row(row: Dictionary) -> void:
	row.source = "altar"
	var altar := []
	for a in Config.ALTARS:
		if str(a[0]) == "rare": altar = a
	if altar.is_empty():
		_problem(row, "别的条件挡着", "珍虫之坛（Config.ALTARS 的 rare）没了，金蝉没地方给")
		return
	var stuck := []
	for want in altar[2]:
		var got := insects.filter(func(r): return str(r.name) == str(want))
		if got.is_empty() or (got[0].ways.is_empty() and str(got[0].source) == "wild"): stuck.append(str(want))
	if not stuck.is_empty():
		_problem(row, "别的条件挡着", "珍虫之坛要供的%s抓不到，金蝉给不出来" % "、".join(stuck))
		return
	row.special.append("不在野外捉：修好惊蛰宫%s后，在御岳祭坛前的%s供齐%s（供掉），坛给一只 %d 级金蝉（只给一次）" % [region_name("ruin_01"), str(altar[1]), "、".join(altar[2]), int(Config.ALTAR_GOLDEN_CICADA_LEVEL)])


# ---------------------------------------------------------------- 汇总

func _problem(row: Dictionary, category: String, text: String) -> void:
	row.problems.append({"category": category, "text": text})
	problems.append({"kind": row.kind, "id": row.id, "name": row.name, "category": category, "text": text})


func _status(row: Dictionary) -> void:
	if not row.problems.is_empty(): row.status = "blocked"
	elif str(row.source) in ["amber", "altar"]: row.status = "special"
	elif row.ways.is_empty():
		row.status = "blocked"
		_problem(row, "季节天气时段凑不到一起", "一种能抓的办法都没有")
	else: row.status = "ok"
	for line in row.notes: notes.append({"kind": row.kind, "id": row.id, "name": row.name, "text": str(line)})


func _summarize() -> void:
	var by := {}
	for c in CATEGORIES: by[c] = 0
	for p in problems: by[str(p.category)] = int(by.get(str(p.category), 0)) + 1
	var count := func(list: Array, status: String) -> int: return list.filter(func(r): return str(r.status) == status).size()
	summary = {"fish": fish.size(), "fish_ok": count.call(fish, "ok"), "fish_blocked": count.call(fish, "blocked"),
		"insects": insects.size(), "insects_ok": count.call(insects, "ok"), "insects_special": count.call(insects, "special"), "insects_blocked": count.call(insects, "blocked"),
		"spirit": insects.filter(func(r): return str(r.source) == "spirit").size(), "problems": problems.size(), "by_category": by, "notes": notes.size(), "exceptions": exceptions.size()}


## 给报告、总览用的整份结果（JSON 能存的）。JSON 里字典的键会按字母排，要按顺序用的另给数组（*_order）。
func to_dict() -> Dictionary:
	var names := {}
	for id in maps: names[id] = maps[id].name
	var reqs := {}
	for id in maps: reqs[id] = maps[id].req_text
	return {"summary": summary, "maps": names, "map_order": maps.keys(), "map_req": reqs, "fish": fish, "insects": insects, "problems": problems, "notes": notes, "exceptions": exceptions,
		"seasons": SEASON_CN, "season_order": SEASONS, "weathers": WEATHER_CN, "weather_order": WEATHERS, "waters": WATER_CN, "methods": METHOD_CN,
		"weather_odds": _season_w, "fixed_weather": _fixed}
