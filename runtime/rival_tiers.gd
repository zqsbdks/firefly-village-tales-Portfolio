extends RefCounted
## NPC 对手能用的虫种类跟着玩家的惊蛰宫修复进度走（用户 2026-11-13 定，先做、玩过再调；docs/gameplay/斗虫馆.md 第〇节之二）：
##   本殿（ruin_04，融合，试炼第 10 层开放修）修好前只有普通虫；宝物殿（ruin_08，远古复苏，第 30 层）修好前没有远古虫；
##   后山小祠（ruin_11，超自然虫，第 50 层）修好前没有超自然虫。玩家没解锁的 NPC 也不用。
## 村民切磋、斗虫大会、斗虫塔、试炼之窟都按这里分级；各自什么时候用哪一级见 game_session.gd 的 _duel_pool、_duel_team、
## _dojo_lineup、_trial_team。

## 2026-11-15 规则表统一：这些名单和数值在 config/battle_rules.json 的 rival_tiers 一节（键名同这里），这里按表取。
const RuleTables = preload("rule_tables.gd")
static var T: Dictionary = RuleTables.typed(RuleTables.battle().get("rival_tiers", {}), RuleTables.battle().get("rival_tiers", {}).get("float_fields", []))
static var FUSED_REGION: String = str(T.FUSED_REGION)
static var ANCIENT_REGION: String = str(T.ANCIENT_REGION)
static var SUPER_REGION: String = str(T.SUPER_REGION)
## 超自然虫：原来的 10 种幻想虫（虫子会话 2026-11-13 在改；虫种资料里有 supernatural 标记就按标记，没有就按这张名单）。
static var SUPERNATURAL: Array = T.SUPERNATURAL


## 一种虫是哪一级：super 超自然、ancient 远古、normal 普通（融合不是虫种，是给一只普通虫配一只另一半）。
static func tier_of(meta: Dictionary) -> String:
	if meta.get("supernatural", false) or str(meta.get("kind", "")) == "supernatural" or str(meta.get("name", "")) in SUPERNATURAL: return "super"
	if meta.get("ancient", false): return "ancient"
	return "normal"


## 只用普通虫的村民（不管解锁到哪一步）：孩子和不碰虫的——切磋 1～2 档的（几乎不碰虫的大人和小孩），
## 加上身份写着儿童、青少年的（松原叶太、花井悠、早濑树这几位档位高些也算孩子）。person 是 villagers.json 里的一人。
static func normal_only(person: Dictionary) -> bool:
	if int(person.get("duel", {}).get("tier", 5)) <= 2: return true
	var role := str(person.get("role", ""))
	return role.contains("儿童") or role.contains("青少年")


## 修好了哪几处：regions 是进度里修好的地方（键是 ruin_xx）。
static func unlocks(regions: Variant) -> Dictionary:
	var has := func(id: String) -> bool: return (regions is Dictionary and regions.has(id)) or (regions is Array and id in regions)
	return {"fused": has.call(FUSED_REGION), "ancient": has.call(ANCIENT_REGION), "super": has.call(SUPER_REGION)}


## 解锁了几级（0 只有普通虫，1 加融合，2 加远古，3 加超自然）——斗虫大会按这个换阵容和强弱。
static func stage(u: Dictionary) -> int:
	return 3 if u.get("super", false) else (2 if u.get("ancient", false) else (1 if u.get("fused", false) else 0))


## 试炼之窟第 floor 层的台里能出哪几级：1～10 层普通虫；11～30 层加融合；31～50 层加远古；51～100 层加超自然；第 100 层整队超自然。
static func trial_tiers(floor: int) -> Dictionary:
	if floor >= 100: return {"tiers": ["super"], "fused": true}
	if floor > 50: return {"tiers": ["normal", "ancient", "super"], "fused": true}
	if floor > 30: return {"tiers": ["normal", "ancient"], "fused": true}
	if floor > 10: return {"tiers": ["normal"], "fused": true}
	return {"tiers": ["normal"], "fused": false}
