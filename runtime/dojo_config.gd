extends RefCounted
## 斗虫馆（用户 2026-11-09 确认，docs/gameplay/斗虫馆.md）：段位赛十段、守关人、三套阵容、每段奖励、陪练、营业时间。
## 名单、数值、营业时间都是暂定，实际玩过再调。虫种按现在的虫表挑，新虫表 98 种进来后照“类”重新对上。
## 2026-11-15 规则表统一：下面这些名单和数值都在 config/battle_rules.json 的 dojo 一节（键名同这里），这里按表取，只留算法。
const RuleTables = preload("rule_tables.gd")
static var T: Dictionary = RuleTables.whole(RuleTables.battle().get("dojo", {}))
## 表里用数字当键的（层、名次、星级）读进来是字符串，换回整数。
static func _int_keys(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d: out[int(k)] = d[k]
	return out
static var OPEN_MINUTE: int = int(T.OPEN_MINUTE)
static var CLOSE_MINUTE: int = int(T.CLOSE_MINUTE)
static var CLOSED_WEEKDAY: int = int(T.CLOSED_WEEKDAY) ## 周一休（WEEKDAY_NAMES 下标）
static var TEAM_SIZE: int = int(T.TEAM_SIZE) ## 每套阵容几只（暂定）
static var SERIES_WINS: int = int(T.SERIES_WINS) ## 三局两胜

## 段 → 守关人（名单暂定）。pool：common 孩子用的普通虫、mixed 一只一种打法的花哨阵容、normal 照打法挑、rare 冷门虫种、ancient 远古虫。
## smart：派虫时总挑克制（片山文会针对你的阵容排顺序）。favorite：三套里一定有这一套（田所日和重甲硬拼）。
static var KEEPERS: Array = T.KEEPERS
## 后几段跟着惊蛰宫修复开放（原件“玩法随惊蛰宫修复开放”；哪段对应哪一处暂定）：打这一段前要修好的地方。
## 2026-11-13 用户定：第 8 层久世小澄（远古虫）修好宝物殿后开放，第 10 层名人战（带超自然虫）修好后山小祠后开放。
static var GATES: Dictionary = _int_keys(T.GATES)
## 四种阵容（对上四种打法；每套里的虫照这个打法练过）。2026-11-10 换成新虫表 98 种。
## 2026-11-13：10 种幻想虫改成超自然虫，只给名人战和后山小祠修好后用；打法池里的熔岩甲、霜蝶、月光天蚕蛾、晶石蝎换成同系同打法的普通虫。
static var ARCHETYPES: Dictionary = T.ARCHETYPES
static var ARCHETYPE_ORDER: Array = T.ARCHETYPE_ORDER
static var RARE: Array = T.RARE
## 2026-11-12 数值会话（主管让复核段位赛第 8 段）：远古虫是 4～5 星，基础总值比 3 星高 14%～38%，第一次打满培养的玩家虫逐对只赢 12%，
## 比第 9、10 段（74%、72%）难得多。久世小澄的远古虫“刚复苏、还没养熟”：属性总量按 star_cap 星算（STAR_TOTAL 的比例，4、5 星才压），
## 等级比守关人等级低 level_drop（第一次 9→7 级，最低 1 级）；体型、被动、招表照旧。新对局节奏下模拟（三天抽签、每段 432 场）：野虫、中等培养、满培养逐对 40%、61%、83%，
## 落在第 7 段（62%、83%、93%）和第 9 段（40%、56%、77%）之间。数值开发定（用户 2026-11-09 授权），暂定；见 docs/gameplay/斗虫馆.md。
## 第 6 段南条律反过来（主管 2026-11-12 定，暂定）：冷门虫池多是 1～2 星，原来没培养的玩家虫逐对就赢 81%～86%，比第 5 段还松；
## 星级比 star_floor 低的虫属性总量抬到 star_floor 星（养得好、底子厚）。两天抽签：野虫、中等、满培养 75%、90%、95%，
## 落在第 5 段（87%、96%、98%）和第 7 段（62%、83%、93%）之间。
## 2026-11-13 虫种平衡改了各虫种属性系数后复核：第 8 段 star_cap 3→3.2（等级仍低 2 级），两天抽签野虫、中等、满培养 46%、67%、86%；第 6 段 65%、83%（没动）。
## 星级总值和物品表 config/items_v2.json 里各虫 stats_base 的总量对应（原生成脚本的 TOTAL；2026-11-15 起直接改物品表），改了一起改。
static var STAR_TOTAL: Dictionary = _int_keys(T.STAR_TOTAL)
## 星级可以写小数（3.25 星 = 3 星和 4 星的总值按 0.25 插值），给守关人微调难度用。
static func star_total(star: float) -> float:
	var lo := clampi(int(floor(star)), 1, 5)
	var hi := mini(lo + 1, 5)
	return float(STAR_TOTAL[lo]) + (float(STAR_TOTAL[hi]) - float(STAR_TOTAL[lo])) * clampf(star - float(lo), 0.0, 1.0)
static var ANCIENT: Array = T.ANCIENT ## 新 8 种进虫表前查不到的会自动跳过
## 每升一段的奖励（暂定）：钱、东西、称号；第一次打过才给。器材从这里拿（也能在木工坊买）。
static var REWARDS: Array = T.REWARDS
## 陪练（练习赛）：不伤虫、不赢钱，可指定阵容类型。
static var SPAR: Dictionary = T.SPAR

## 守关人第 rank 段（1～10）的等级：第一次按段位（2～10 级），打过以后跟着玩家的虫变强。
static func keeper_level(rank: int, player_top: int = 0, beaten: bool = false) -> int:
	var base := clampi(rank + 1, 2, 10)
	return clampi(maxi(base, player_top), 1, 10) if beaten else base
## 第 rank 段三局用的阵容顺序（三套打法不同；有偏爱的那套排第一）。
static func lineup_order(rank: int) -> Array:
	var order := []
	for i in 4: order.append(ARCHETYPE_ORDER[(rank + i) % 4])
	var keeper: Dictionary = KEEPERS[clampi(rank, 1, 10) - 1]
	var favorite := str(keeper.get("favorite", ""))
	if favorite != "":
		order.erase(favorite); order.push_front(favorite)
	return order.slice(0, 3)
static func title_of(rank: int) -> String:
	return "" if rank <= 0 else str(REWARDS[clampi(rank, 1, 10) - 1].title)

## 限定挑战（用户 2026-11-09 确认）：普通段位到第 3 段开放；每条单独记段位，不能超过普通段位；双方同样受限；每段一局。
## rule 沿用村民切磋的出场条件（kinds、size_max、size_min、count），再加 element（系）和 same_species（一族）；solo 是独虫（玩家要用同一只打完全部段位）。
## 打通第 10 段给专属奖杯、称号和一只合条件的异色虫；九条都打通进名人堂、得金斗盆。每段第一次打过给 100×段 G（暂定）。
static var CHALLENGE_OPEN_RANK: int = int(T.CHALLENGE_OPEN_RANK)
static var CHALLENGES: Dictionary = T.CHALLENGES
static var HALL_TROPHY: String = str(T.HALL_TROPHY)
## 赌虫（原件保留，用户 2026-11-09 加两条保护）：带标记或异色的虫押上前要二次确认（界面）；输掉的虫 7 天内能找那位守关人赢回来。
static var WINBACK_DAYS: int = int(T.WINBACK_DAYS)

## 周六擂台赛（用户 2026-11-09 确认，数值暂定）：每周六晚上一场 8 人小淘汰赛，参赛的是会斗虫的村民（切磋档位 3 档以上）；
## 每周抽一条限定条件，抽法和村民切磋相同；按名次积分，春夏秋冬各算一个赛季，季末（每季第 22 天起的那场打完）前三名有奖。
static var ARENA_WEEKDAY: int = int(T.ARENA_WEEKDAY) ## 周六
static var ARENA_OPEN: int = int(T.ARENA_OPEN)
static var ARENA_CLOSE: int = int(T.ARENA_CLOSE)
static var ARENA_MIN_TIER: int = int(T.ARENA_MIN_TIER)
static var ARENA_POINTS: Dictionary = _int_keys(T.ARENA_POINTS)
static var SEASON_PRIZES: Array = T.SEASON_PRIZES

## 斗虫大会（用户 2026-11-09 确认；签表、赛制、参赛名单照原件 summer_insect_tournament.md）：8 人签、三轮单败，每人报 3 只；
## 对手每年变强（第一到第三年 3～6、5～8、7～10 档，名单按顺序从强到弱分档）；大会上受的伤不带走。奖金、奖杯暂定。
static var CUP_ENTRANTS: Array = T.CUP_ENTRANTS
static var CUP_TIERS: Array = T.CUP_TIERS
static var CUP_TEAM: int = int(T.CUP_TEAM)
static var CUP_PRIZES: Dictionary = _int_keys(T.CUP_PRIZES)
static var CUP_STREAK_TITLE: String = str(T.CUP_STREAK_TITLE)
## 斗虫大会按玩家的解锁进度（0 只有普通虫、1 加融合、2 加远古、3 加超自然）定强弱（2026-11-13 用户定：不按年份；决赛要拼尽全力才能赢）。
## 每档 [最弱的对手, 最强的对手]（排在签表前面的强），暂定，数值会话测胜率再调。
static var CUP_STAGE_TIERS: Array = T.CUP_STAGE_TIERS
static func cup_tier_stage(index: int, stage: int) -> int:
	var span: Array = CUP_STAGE_TIERS[clampi(stage, 0, 3)]
	return int(round(float(span[1]) - (float(span[1]) - float(span[0])) * float(index) / float(CUP_ENTRANTS.size() - 1)))
static func cup_tier(index: int, year: int) -> int:
	var span: Array = CUP_TIERS[clampi(year, 1, 3) - 1]
	return int(round(float(span[1]) - (float(span[1]) - float(span[0])) * float(index) / float(CUP_ENTRANTS.size() - 1)))

## 试炼之窟的斗虫台（用户 2026-11-09 确认）：不设 NPC，每 10 层一座古斗虫台，台上刻考验条件，双方同样受限；
## 对手是台里的虫（不能捕捉），虫种沿用原件考验者的队伍、按条件重配，档位照原设定（2+n/10）；奖励照原件。
## 输掉的虫当天不能再上。blind：盲派（每一对双方同时暗中派，赢的虫也回队里重选）；no_grass：不能引草、不能收虫；series：三局两胜。
static var TRIALS: Dictionary = _int_keys(T.TRIALS)
static func trial_text(floor: int) -> String:
	var spec: Dictionary = TRIALS.get(floor, {})
	if spec.is_empty(): return ""
	var rule: Dictionary = spec.rule
	var parts := []
	if rule.has("element"): parts.append("只用%s系" % str(rule.element))
	if rule.has("size_min"): parts.append("只用大型及以上")
	if "ancient" in rule.get("kinds", []): parts.append("只用远古虫")
	if int(rule.get("count", 3)) == 1: parts.append("只出 1 只")
	if spec.get("blind", false): parts.append("盲派：每一对双方同时暗中派虫，赢的虫也回队里重选")
	if spec.get("no_grass", false): parts.append("不能引草、不能收虫")
	if spec.get("series", false): parts.append("没有限制，三局两胜")
	return "、".join(parts)

## 斗虫塔各层守关人赛后点评对白（docs/gameplay/斗虫馆.md：每场打完点评胜负与阵容；开发定，暂定）。
const KEEPER_COMMENTS := {
	1: {"win": "哇，你赢啦！出招和站位都很稳呢。", "lose": "嘿嘿，这局我守住啦！明天再来找我练手吧。", "promoted": "好厉害，第一层过关！往楼上走吧！", "failed": "别灰心，多喂喂虫子再来挑战我！"},
	2: {"win": "这局让你占了上风，我得再跟姐姐学两招了。", "lose": "这下是我配合得更好一点哦。", "promoted": "第二层也让你打通了，真有两下子！", "failed": "今天到这儿啦，明天我再陪你练！"},
	3: {"win": "硬碰硬还赢了我，你的虫子很有劲啊！", "lose": "正面对撞还是我更耐扛吧！", "promoted": "服了服了，第三层归你了！", "failed": "不够硬气呀，回去多练练再来撞！"},
	4: {"win": "唔……这一招竟然被你看穿了！", "lose": "哼，奇招奏效了吧，这就是节奏差！", "promoted": "能破掉我三套奇阵，算你有点本事。", "failed": "还没摸透我的路数呢，明天再来吧！"},
	5: {"win": "出场顺序和打法都接得住，这局漂亮。", "lose": "看吧，针对弱点排阵就是这么管用。", "promoted": "能赢下我这三局，基本功和临场都过关了。", "failed": "别只顾着硬打，明天想想怎么应对克制再来。"},
	6: {"win": "冷门虫的组合也被你拆解了，记录下来。", "lose": "冷门虫只要底子养厚了，一样能赢。", "promoted": "第六层通过。看来你的虫种和打法配合得很扎实。", "failed": "样本还不够呢，回去调整下阵容明天再试。"},
	7: {"win": "数据不会骗人，这局你的有效输出确实更高。", "lose": "看面板就知道你吃亏在哪了，换个克制再来。", "promoted": "行，这一层归你了。算你摸清了斗虫塔的门道。", "failed": "差距都写在战报里了，回去补强短板明天再来。"},
	8: {"win": "这只远古虫刚复苏不久，但你这一局应对得很稳。", "lose": "远古虫的底子还是很厚吧，不能大意。", "promoted": "第八层过了！你能接住古虫的力道，真不简单。", "failed": "今天先这样吧，明天再来看看它们的状态。"},
	9: {"win": "这一局打得痛快，你的虫扛住了正面交锋！", "lose": "正面拼力量，我可不会轻易让步！", "promoted": "打赢我了啊，第九层通过！只剩最后一层了！", "failed": "气势不错，但还差一点火候，明天再来较量！"},
	10: {"win": "稳扎稳打，这一局看得出你和虫子的默契。", "lose": "急躁就会露破绽，古法讲究的是守住节奏。", "promoted": "好！十层全数登顶，你已是当之无愧的名人。", "failed": "胜败乃常事，养好精神，改日再来登顶。"},
}
static func keeper_comment(rank: int, won: bool, promoted: bool = false, failed: bool = false, report: Dictionary = {}) -> String:
	var row: Dictionary = KEEPER_COMMENTS.get(clampi(rank, 1, 10), {})
	var key := "promoted" if promoted else ("failed" if failed else ("win" if won else "lose"))
	var base := str(row.get(key, ""))
	var detail := str(report.get("why", ""))
	if detail == "": detail = str(report.get("headline", ""))
	if detail != "": return "%s（%s）" % [base, detail]
	return base
