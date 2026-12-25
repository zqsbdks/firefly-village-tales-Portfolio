extends RefCounted
## 斗虫类别表（2026-11-12，三层方案第一层，docs/gameplay/斗虫三层方案.md）：100 种成虫各归 16 类里的一类，
## 类别决定走位（core/battle_tactics.gd 的 FAMILIES）。本文件由 .test_runs 里的一次性脚本按方案的编号表生成，之后手改。
## 2026-11-15 规则表统一：这些名单和数值在 config/battle_rules.json 的 families 一节（键名同这里），这里按表取。
const RuleTables = preload("rule_tables.gd")
static var T: Dictionary = RuleTables.typed(RuleTables.battle().get("families", {}), RuleTables.battle().get("families", {}).get("float_fields", []))
static var FAMILY: Dictionary = T.FAMILY
## 这种虫的类别；没归类的（幼虫、旧数据）给空串，走位只按本性。
static func of(name: String) -> String:
	return str(FAMILY.get(name, ""))
