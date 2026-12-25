extends RefCounted
## 流萤村博物馆（2026-11-13 用户确认、主管派工，设计见 docs/gameplay/博物馆.md）：村中心广场旁修好的旧村立资料馆，馆长佐伯史郎。
## 收的范围和图鉴一样（鱼、虫、9 类物品）；同一种只捐一次，变体算基础物品（图鉴的 base_of）。
## 这里只放展厅、展柜、奖励这些资料和不改存档的计算；存档在会话 s.museum = {编号: 捐的日子}（鱼、物品是物品编号，虫是虫种编号）。
const CodexBook = preload("res://runtime/codex_book.gd")
const RuleTables = preload("rule_tables.gd")

## [展厅, 名字, 楼层区域, 展柜点位前缀, 展柜几个, 每个摆几件, 收哪几类（图鉴分类）]。展柜点位名“<前缀>_<两位序号>”由地图会话放进室内图。
const HALLS := [
	["fish", "鱼厅", "museum_aquarium", "fish", 0, 4, ["fish"]],   # 2026-11-16 鱼改在水族馆的缸里展（config/museum_exhibits.json），没有单格展柜点
	["insect", "虫厅", "museum_1f", "insect", 10, 10, ["insect"]],
	["crop", "农作物与花厅", "museum_1f", "crop", 14, 8, ["crop", "fruit", "flower"]],
	["forage", "山野采集厅", "museum_1f", "forage", 4, 8, ["forage"]],
	["mineral", "矿石宝石厅", "museum_2f", "mineral", 10, 8, ["mineral"]],
	["relic", "化石古物厅", "museum_2f", "relic", 10, 4, ["relic"]],
	["food", "料理与加工品厅", "museum_2f", "food", 20, 8, ["food", "artisan", "product"]],
]
const AREAS := ["museum_1f", "museum_2f", "museum_aquarium"]   # 2026-11-16 加水族馆（参观式展区，docs/gameplay/博物馆展区.md）
const DESK := "服务台"             # 一楼佐伯史郎站的点（地图会话放，在柜台后）
const DESK_FRONT := "服务台前"      # 玩家站的点（柜台前）；展柜点是展柜那一格本身，玩家站在前一格，都在 REACH 以内
const KEEPER := "npc.saeki_shiro"
const THANKS := 10                 # 每捐一件，佐伯史郎好感加这么多（照宝物殿的 TREASURY_THANKS，暂定）
## 开馆时间（2026-11-13 和村民会话排的佐伯史郎日程对齐，暂定）：10:00～17:00，周一闭馆，节日当天闭馆（他去节日会场）。
## 只在从外面进门时卡；人在馆里到点不赶出来（同村民的屋子）。
const OPEN_MINUTE := 600
const CLOSE_MINUTE := 1020
const CLOSED_WEEKDAYS := [0]       # (第几天-1)%7，0 是周一
const HOURS_TEXT := "10:00～17:00，周一和节日闭馆"
const REACH := 40.0                # 离展柜、服务台多近能按 E（世界单位，暂定）

## 捐满总数的奖励（全部暂定，现金合计 9500G）：[件数, 钱, {物品编号: 数量}]，在 config/story_rules.json 的 museum（2026-11-15 规则表统一第二轮）。
static var TOTAL_REWARDS: Array = RuleTables.whole(RuleTables.story().museum.TOTAL_REWARDS)
## 一个展厅集齐给一件主题小摆件（暂定，先用已有家具）。
static var HALL_REWARDS: Dictionary = RuleTables.whole(RuleTables.story().museum.HALL_REWARDS)


static func open_at(minute: int, weekday: int, festival: bool) -> bool:
	return not festival and not weekday in CLOSED_WEEKDAYS and minute >= OPEN_MINUTE and minute < CLOSE_MINUTE


static func hall(id: String) -> Array:
	for h in HALLS:
		if h[0] == id: return h
	return []


## 一个展厅收哪些（按图鉴的顺序）：鱼、虫由会话给全名单，物品按图鉴分类。
static func entries(id: String, fish_ids: Array, insect_ids: Array) -> Array:
	var out: Array = []
	for group in hall(id)[6] if not hall(id).is_empty() else []:
		if group == "fish": out.append_array(fish_ids.map(func(x): return str(x)))
		elif group == "insect": out.append_array(insect_ids.map(func(x): return str(x)))
		else: out.append_array(CodexBook.entries(str(group)))
	return out


## 编号 → 展厅（算一次存起来；鱼、虫名单变了重算）。
static var _index := {}
static var _index_sig := ""


static func index(fish_ids: Array, insect_ids: Array) -> Dictionary:
	var sig := "%d|%d" % [fish_ids.size(), insect_ids.size()]
	if sig != _index_sig:
		_index = {}
		for h in HALLS:
			for key in entries(str(h[0]), fish_ids, insect_ids): _index[str(key)] = str(h[0])
		_index_sig = sig
	return _index


## 一件物品（或一只虫的虫种）属于哪个展厅；不收的返回 ""。
static func hall_of(key: String, fish_ids: Array, insect_ids: Array) -> String:
	return str(index(fish_ids, insect_ids).get(key, ""))


## 捐进去时记的编号：变异作物、按主料分的成品都算基础物品。
static func donation_key(item: String) -> String:
	return CodexBook.base_of(item)


static func total(fish_ids: Array, insect_ids: Array) -> int:
	return index(fish_ids, insect_ids).size()


## 第几号展柜、柜里第几格（按展厅里的顺序排，一个柜摆满了接下一个）。
static func slot_of(id: String, index: int) -> Vector2i:
	var h := hall(id)
	if h.is_empty(): return Vector2i(-1, -1)
	return Vector2i(index / int(h[5]) + 1, index % int(h[5]))


static func case_point(id: String, number: int) -> String:
	return "%s_%02d" % [str(hall(id)[3]), number]


## 捐到第 count 件时该发的总数奖励（刚好跨过的那一档；没有返回空）。
static func total_reward(count: int) -> Array:
	for row in TOTAL_REWARDS:
		if int(row[0]) == count: return row
	return []
