extends RefCounted
## Derived capability, never persisted and never accepts caller-provided passive names.
## Caller must supply current authoritative Domain bug.species after stats/validation.
## 习性被动（用户 2026-11-09 改定）：每个虫种都有生效的被动，照真实习性从斗虫核心的机制里挑一种，配自己的参数和叫法
## （机制与默认参数见 core/battle_tactics.gd 的 PASSIVE_DEFAULTS）。分配和参数开发定（用户 2026-11-09 授权），
## 2026-11-10 已对到新虫表 98 种。表里没有的虫种按原件被动名退回旧对照（BY_NAME）。
const Catalog = preload("insect_ecology_catalog.gd")
const Life = preload("game_insect_life.gd")
## 习性被动表在 config/battle_rules.json 的 passives 一节（2026-11-15 规则表统一第二轮，原来这里的 TABLE、BY_NAME 改成带字段名的写法搬过去）：
## species：虫名 → kind 机制、p 和 t 参数（没写就用机制默认）、name 叫法；by_name：表里没有的虫种按原件被动名退回的机制。
const RuleTables = preload("rule_tables.gd")
static var TABLE: Dictionary = RuleTables.battle().get("passives", {}).get("species", {})
static var BY_NAME: Dictionary = RuleTables.battle().get("passives", {}).get("by_name", {})

## 被动名 → 斗虫核心的被动（2026-11-09 换成新虫，开发定）；别的被动效果还没做，先按没有。
const PASSIVE_KINDS = {"硬壳": "hard_shell", "铁颚": "iron_jaw", "鳞翅": "scale_wings", "虹彩": "rainbow", "晶甲": "crystal_armor", "远古之力": "ancient_power", "伏击": "ambush"}
static func resolve(canonical_species_id: String) -> Dictionary:
	var source := Life.metadata(canonical_species_id)
	var name := str(source.get("name", "")) if not source.is_empty() else ""
	var out := {"passive": "none", "passive_name": "", "passive_source_name": source.get("passive_source_name", ""), "passive_effect_implemented": false}
	if source.is_empty(): return out
	if TABLE.has(name):
		var row: Dictionary = TABLE[name]
		out.passive = str(row.kind); out.passive_name = str(row.name)
		if row.has("p"): out.passive_p = float(row.p)
		if row.has("t"): out.passive_t = float(row.t)
	else:
		var old := str(source.get("passive_source_name", ""))
		out.passive = BY_NAME.get(old, "none"); out.passive_name = old
	out.passive_effect_implemented = out.passive != "none"
	return out

## 把被动和参数写进斗虫的一方（开打、村民、训练师、练习对手、养蛊瓮都用这一个）。
static func apply(actor: Dictionary, canonical_species_id: String) -> void:
	var cap := resolve(canonical_species_id)
	actor["passive"] = cap.passive
	for key in ["passive_p", "passive_t"]:
		if cap.has(key): actor[key] = cap[key]
		else: actor.erase(key)
	if str(cap.passive_name) != "": actor["passive_name"] = cap.passive_name
