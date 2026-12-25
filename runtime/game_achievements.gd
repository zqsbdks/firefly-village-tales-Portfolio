extends RefCounted
## 档案 §21 achievements. Counters start when this feature arrived (older saves begin at zero).
## 2026-11-09（开发定，用户 2026-11-09 授权）：26 项全部能达成——“流萤村的一员”按 56 名村民都到 4 星、“两本合一本”按钓齐当前鱼谱的全部鱼、
## “虫类大全”按当前虫子图鉴的全部虫种算；每项配一份谢礼，达成后第二天早上村务所来信附上（runtime/game_letters.gd）。
## 2026-11-11 加回原件的“通往溪谷”（主管定），共 27 项：原件 26 项去掉的修桥换成了断桥关卡，另加主线的“如期修复”。
## 2026-11-15 规则表统一第二轮：成就表在 config/story_rules.json 的 achievements.LIST（[编号, 名字, 条件说明, 计数项, 要到多少, 谢礼 {物品编号: 数量}]）。
const RuleTables = preload("rule_tables.gd")
static var LIST: Array = RuleTables.whole(RuleTables.story().achievements.LIST)

## Ids whose condition holds for facts（各项的计数，min_stars 是 56 人里最低的星数）。
static func met(facts: Dictionary) -> Array:
	var out = []
	for row in LIST:
		if row[3] != "unavailable" and facts.has(row[3]) and int(facts.get(row[3], 0)) >= int(row[4]): out.append(row[0])
	return out


## 这一项的名字和条件；找不到为空。
static func row_of(id: String) -> Array:
	for row in LIST:
		if row[0] == id: return row
	return []
