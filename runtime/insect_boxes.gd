extends RefCounted
## 虫箱和捕虫笼的数据（2026-11-12，方案 docs/gameplay/虫箱.md；名字、价钱、来源都是开发定·暂定，交数值会话复核）。
## 虫箱是家具：屋里照家具摆、农场上照设备摆（家园会话接），摆下时会话登记一个箱子，收起时注销（箱里有虫收不了）。
## 每种箱子分小、中、大三档（用户 2026-11-12 定：8、16、30 只）；数量、总只数都不设上限。
## 住对箱子（按斗虫 16 类，runtime/battle_families.gd）喂食加的好感 ×FIT_AFFECTION。

const BattleFamilies = preload("res://runtime/battle_families.gd")

## 箱子种类：名字、小箱价钱（中、大按 TIERS 的倍数）、什么时候上架。
const KINDS := {
	"sand": {"name": "沙土箱", "price": 800, "unlock": "insect"},
	"kuchiki": {"name": "朽木箱", "price": 1000, "unlock": "insect"},
	"leaf": {"name": "枝叶笼", "price": 1000, "unlock": "family:lurker,moth"},
	"water": {"name": "水箱", "price": 1500, "unlock": "family:water"},
	"garden": {"name": "花园箱", "price": 1500, "unlock": "family:wasp"},
	"cave": {"name": "岩洞箱", "price": 1200, "unlock": "family:spider,stinger"},
	"bamboo": {"name": "竹笼", "price": 600, "unlock": "insect"},
	"amber": {"name": "琥珀箱", "price": 3000, "unlock": "feature:incubator"},
	"old": {"name": "旧虫箱", "price": 0, "unlock": "kit"},  # 捉虫解锁时送的，通用、没有住对加成
}
const TIERS := {
	"s": {"name": "小", "capacity": 8, "size": [1, 1], "price": 1},
	"m": {"name": "中", "capacity": 16, "size": [2, 1], "price": 2},
	"l": {"name": "大", "capacity": 30, "size": [3, 1], "price": 4},
}
## 斗虫类别 → 住对的箱子（第一个最合适，第二个也算住对）。远古虫一律琥珀箱；幼虫（还没有类别）沙土箱、朽木箱。
const FITS := {
	"horned": ["kuchiki"], "shelled": ["kuchiki", "sand"], "runner": ["sand"], "sprayer": ["kuchiki", "leaf"],
	"glow": ["leaf", "cave"], "water": ["water"], "moth": ["leaf", "garden"], "hunter": ["garden", "water"],
	"cicada": ["leaf", "bamboo"], "jumper": ["bamboo"], "lurker": ["leaf"], "wasp": ["garden"],
	"ant": ["sand", "kuchiki"], "spider": ["cave", "leaf"], "stinger": ["cave", "sand"], "roller": ["sand", "cave"],
}
const ANCIENT_BOX := "amber"
const LARVA_BOXES := ["sand", "kuchiki"]
const FIT_AFFECTION := 1.5

## 捕虫笼三档（背包里一只，买大的换掉旧的）。
const CAGES := {
	"small": {"name": "小捕虫笼", "capacity": 8, "price": 0},
	"medium": {"name": "中捕虫笼", "capacity": 16, "price": 1200},
	"large": {"name": "大捕虫笼", "capacity": 30, "price": 3500},
}
## 屋里、农场上的箱子按区域分组（主管 2026-11-12 定）：一楼、二楼、农场各一组。
const GROUPS := ["home", "home_2f", "farm"]
## 站在箱子多远以内算“在跟前”（世界单位，和储物箱、制作台差不多）。
const REACH := 40.0


static func capacity(tier: String) -> int:
	return int(TIERS.get(tier, {}).get("capacity", 0))


static func price(kind: String, tier: String) -> int:
	return int(KINDS.get(kind, {}).get("price", 0)) * int(TIERS.get(tier, {}).get("price", 0))


static func box_name(kind: String, tier: String) -> String:
	if kind == "old": return str(KINDS.old.name)
	return "%s%s" % [str(TIERS.get(tier, {}).get("name", "")), str(KINDS.get(kind, {}).get("name", kind))]


## 这种虫住哪几种箱子算住对（虫名、是不是远古虫、是不是幼虫）。
static func fit_kinds(insect_name: String, ancient: bool, adult: bool = true) -> Array:
	if ancient: return [ANCIENT_BOX]
	var family := BattleFamilies.of(insect_name)
	if family == "" or not adult: return LARVA_BOXES.duplicate()
	return FITS.get(family, []).duplicate()


static func fits(kind: String, insect_name: String, ancient: bool, adult: bool = true) -> bool:
	return kind in fit_kinds(insect_name, ancient, adult)


static func cage_capacity(cage: String) -> int:
	return int(CAGES.get(cage, {}).get("capacity", 0))


## 箱子记录合不合法（读档核对用）：{kind, tier, area, pos: [x, y], ids: [虫编号…]}。
static func valid_box(box: Variant) -> bool:
	if not box is Dictionary or box.size() != 5: return false
	if not KINDS.has(str(box.get("kind", ""))) or not TIERS.has(str(box.get("tier", ""))) or not str(box.get("area", "")) in GROUPS: return false
	var pos = box.get("pos")
	if not pos is Array or pos.size() != 2 or not (pos[0] is float or pos[0] is int) or not (pos[1] is float or pos[1] is int): return false
	var ids = box.get("ids")
	if not ids is Array or ids.size() > capacity(str(box.tier)): return false
	for id in ids:
		if not id is String or id.is_empty(): return false
	return true
