extends RefCounted
## 图鉴的分类和点亮（2026-11-12 用户定，设计见 docs/gameplay/图鉴.md）：只读会话给的数据，不改存档。
## 物品拿到过一次就点亮（读存档里的 acquisition_history.known_items）；变体不单列，点亮它的基础物品。
const Cat = preload("res://runtime/item_catalog.gd")

## [分类编号, 名字, 物品类别]；鱼、虫、文书在手账里单独处理。
const GROUPS := [
	["crop", "作物", ["veg", "fruitveg", "grain"]],
	["flower", "花", ["flower"]],
	["fruit", "水果", ["fruit"]],
	["forage", "采集", ["forage"]],
	["mineral", "矿石", ["ore", "mineral", "gem"]],
	["relic", "古物", ["relic"]],
	["food", "料理", ["food"]],
	["artisan", "加工品", ["artisan", "processed", "seasoning", "ingot"]],
	["product", "畜产品", ["product"]],
]
## 手账图鉴页的分类按钮顺序：鱼、虫在前，文书在最后。
const TABS := ["fish", "insect", "crop", "flower", "fruit", "forage", "mineral", "relic", "food", "artisan", "product", "letters"]
const TAB_NAMES := {"fish": "鱼", "insect": "虫", "letters": "文书"}


static func is_item_group(kind: String) -> bool:
	return GROUPS.any(func(g): return g[0] == kind)


static func group_name(kind: String) -> String:
	for g in GROUPS:
		if g[0] == kind: return str(g[1])
	return str(TAB_NAMES.get(kind, kind))


## 一类里有哪些物品（运行编号）：只要有出图编号的基础物品，按类别的先后、再按出图编号排。
## 物品目录运行中不变，按类缓存（2026-11-13 卡顿修复：收集页每次打开都把各类重排一遍，约 16 毫秒）。
static var _entries_cache := {}
static func entries(kind: String) -> Array:
	if not _entries_cache.has(kind): _entries_cache[kind] = _entries_build(kind)
	return _entries_cache[kind].duplicate()
static func _entries_build(kind: String) -> Array:
	var classes: Array = []
	for g in GROUPS:
		if g[0] == kind: classes = g[2]
	var out: Array = []
	for rid in Cat.items():
		var row: Dictionary = Cat.items()[rid]
		if str(row.get("cls", "")) in classes and Cat.key_of(str(rid)) != "": out.append(str(rid))
	out.sort_custom(func(a, b):
		var ca := classes.find(str(Cat.items()[a].cls))
		var cb := classes.find(str(Cat.items()[b].cls))
		return ca < cb or (ca == cb and Cat.key_of(a) < Cat.key_of(b)))
	return out


## 一件东西算哪个图鉴格子：变异作物、大号畜产品、按主料分的成品都算它的基础物品。
static func base_of(rid: String) -> String:
	var row: Dictionary = Cat.item(rid)
	for field in ["mutant_of", "large_of"]:
		if row.has(field): return str(row[field])
	return Cat.product_of(rid)


## 点亮了哪些（运行编号 → true）：传入存档里拿到过的物品表。
static func lit(known: Dictionary) -> Dictionary:
	var out := {}
	for rid in known: out[base_of(str(rid))] = true
	return out


## 物产目录各类的完成度（收集页用）：[{kind, name, found, total}]。
static func progress(known: Dictionary) -> Array:
	var on := lit(known)
	var out: Array = []
	for g in GROUPS:
		var ids := entries(str(g[0]))
		out.append({"kind": str(g[0]), "name": str(g[1]), "found": ids.filter(func(id): return on.has(id)).size(), "total": ids.size()})
	return out
