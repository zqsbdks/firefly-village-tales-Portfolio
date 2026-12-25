extends RefCounted
## 斗虫战术 AI（用户 2026-11-01）：所有虫共用一套行为，靠“打法”（按种类）、“性格”（按个体）和手上技能的“手法”区分。
## 每只虫按自己的反应时间重新判断局势：给每种行动打分（局势 + 打法偏好 + 性格 + 一点随机），挑最高的执行；
## 执行期间每一步只管走位、朝向和速度。伤害、效果数值仍按技能表，由斗虫核心结算；
## 手法只决定在哪、怎么出手，以及命中后对方被击退、被夹住或被丝缠住多久。随机只用斗虫核心传入的随机数，同种子同结果。
const STEP := 0.01
const INTENTS := ["stalk", "press", "flank", "feint", "pounce", "ambush", "retreat", "dodge", "shove", "shoot"]
const TEMPER := ["aggression", "caution", "patience", "cunning", "tempo"]
## 近身招有一小段出招时间：起手后过这么久才咬到；那时对方已离开出手距离（或转出正面）就落空。
const STRIKE := 0.12
const HEAVY := ["ram", "horn", "clamp", "coil", "leap"]
## 技能手法（开发定（用户 2026-11-09 授权））：reach 出手距离（攻击距离的倍数），dash 冲刺起手距离，hold 定住对方的秒数，knock 击退倍率，
## bind 为真时被定住的一方不能还手（丝缠、卷住），否则只是动不了（被夹住还能咬回去）。
const MOVES := {
	"bite": {}, "ram": {"dash": 2.2, "knock": 1.6}, "horn": {"dash": 2.6, "knock": 2.6},
	"clamp": {"hold": 0.8, "knock": 0.3}, "slash": {"reach": 1.35}, "leap": {"dash": 2.6},
	"sting": {"reach": 1.1}, "flurry": {"reach": 1.1, "knock": 0.6}, "wing": {"reach": 1.15, "knock": 1.8},
	"gust": {"reach": 3.0, "knock": 2.2, "ranged": true}, "beam": {"reach": 4.0, "ranged": true}, "acid": {"reach": 1.0},
	"silk": {"reach": 3.0, "hold": 0.8, "bind": true, "ranged": true}, "dust": {"reach": 2.6, "ranged": true}, "glow": {"reach": 1.2},
	"chirp": {"reach": 3.0}, "mist": {"reach": 2.2}, "coil": {"hold": 0.8, "knock": 0.0, "bind": true},
	"harden": {}, "rally": {}, "rest": {},
	# 斗虫招表（2026-11-10 主管确认，数值暂定）新加的手法，见 runtime/battle_skills.gd。
	"toss": {"knock": 3.0}, "pincer": {"hold": 1.2, "knock": 0.3, "bind": true}, "uplift": {"dash": 2.6, "knock": 2.6},
	"push": {"knock": 3.0}, "sprint": {"dash": 3.0}, "probe": {"reach": 1.4}, "lock": {"hold": 0.8, "knock": 0.3, "bind": true},
	"kick": {"dash": 2.6, "knock": 2.0}, "dive": {"dash": 2.6}, "flap": {"reach": 1.15, "knock": 2.0},
	"clasp": {"hold": 1.0, "knock": 0.3, "bind": true}, "surge": {"dash": 3.0}, "dash": {"dash": 2.6, "knock": 1.4},
	"heavy_horn": {"dash": 2.6, "knock": 3.0}, "gale": {"reach": 3.2, "knock": 3.0, "ranged": true},
	"far_leap": {"dash": 3.4}, # 蛛类跳扑：从更远处起跳（2026-11-12）
	"thread": {"reach": 3.6, "ranged": true}, # 蛛类隔着距离甩一根丝（普通攻击的远程版，不缠住）
	"flare": {"reach": 3.8, "ranged": true}, "spray": {"reach": 3.8, "ranged": true}, "sand": {"reach": 3.0, "ranged": true},
	# 三层方案的专属招（2026-11-12）用的手法：sweep 长臂横扫（够得远、推得远）、lance 隔着距离刺（不算远程招）、whip 长鞭足探过去缠住。
	"sweep": {"reach": 1.6, "knock": 3.2}, "lance": {"reach": 2.2}, "whip": {"reach": 2.0, "hold": 0.8, "knock": 0.3, "bind": true},
}
## 远程招（主管 2026-11-10 确认）：离对方至少 1.2 个出手距离才用得出（被贴身用不了），朝向 120° 以内就能打（不用正对），耗精力 ×1.3。
const RANGED_MIN := 1.2
const RANGED_AIM := 120.0
const RANGED_COST := 1.3
## 特殊招挂在身上的效果名（不改属性，核心按名字处理）。
const SPECIAL_EFFECT := {"shell": "缩壳", "ball": "卷球", "still": "静伏", "eyespot": "假眼纹", "fakedeath": "偷袭",
	"gland": "毒腺", "last_hit": "绝地", "guard_limb": "护肢", "ride_wind": "乘风",
	"slip": "潜行", "lure": "诱光", "decoy": "迷足", "bloom": "花伪装", "feel": "探路",
	"submerge": "潜水", "hide": "隐身", "burrow": "钻地"}
## 学会后一直生效、不用出手的秘传招（回马枪、借力）。
const REACTIVE := ["counter_turn", "counter_flip", "click_up", "right_self", "bite_back", "spring"]
## 画面上显示的行动名。
const LABELS := {"stalk": "观察", "press": "压上", "flank": "绕后", "feint": "佯攻", "pounce": "猛扑", "windup": "蓄势",
	"ambush": "伏击", "strike": "出击", "retreat": "撤步", "dodge": "闪避", "shove": "角力", "shoot": "远攻", "held": "被制住"}
## 打法（开发定（用户 2026-11-09 授权）；用户 2026-11-01：种族决定打法，性格只在打法之内微调）：moves 为这类虫会用的行动，
## 不在其中的永不选（重伤时人人都会撤）；dodge 为看见对方起手时闪避的倾向倍率；weights 为各行动的偏好加分。
const STYLES := {
	"brawler": {"name": "硬拼", "moves": ["stalk", "press", "shove", "pounce"], "dodge": 0.25, "temper": {"aggression": 0.75, "caution": 0.25, "patience": 0.5, "cunning": 0.2, "tempo": 0.35},
		"weights": {"stalk": 0.1, "press": 0.6, "flank": -0.3, "feint": -0.3, "pounce": -0.1, "ambush": -0.5, "retreat": -0.2, "dodge": -0.3, "shove": 0.7, "shoot": -0.2}},
	"skirmisher": {"name": "游走", "moves": ["stalk", "press", "flank", "feint", "retreat", "dodge", "shoot", "pounce"], "dodge": 1.0, "temper": {"aggression": 0.45, "caution": 0.6, "patience": 0.5, "cunning": 0.8, "tempo": 0.75},
		"weights": {"stalk": 0.3, "press": -0.1, "flank": 0.7, "feint": 0.5, "pounce": 0.0, "ambush": -0.4, "retreat": 0.4, "dodge": 0.4, "shove": -0.7, "shoot": 0.4}},
	"ambusher": {"name": "伏击", "moves": ["stalk", "ambush", "press", "dodge", "retreat", "shoot", "pounce"], "dodge": 0.8, "temper": {"aggression": 0.5, "caution": 0.45, "patience": 0.9, "cunning": 0.6, "tempo": 0.6},
		"weights": {"stalk": 0.1, "press": -0.2, "flank": 0.0, "feint": 0.1, "pounce": 0.2, "ambush": 0.9, "retreat": 0.1, "dodge": 0.2, "shove": -0.5, "shoot": 0.0}},
	"pouncer": {"name": "跳扑", "moves": ["stalk", "pounce", "flank", "feint", "retreat", "dodge", "shoot", "press"], "dodge": 1.0, "temper": {"aggression": 0.65, "caution": 0.45, "patience": 0.4, "cunning": 0.5, "tempo": 0.85},
		"weights": {"stalk": 0.2, "press": -0.2, "flank": 0.1, "feint": 0.3, "pounce": 0.9, "ambush": -0.3, "retreat": 0.3, "dodge": 0.3, "shove": -0.6, "shoot": 0.3}},
	"scrapper": {"name": "缠斗", "moves": ["stalk", "press", "shove", "pounce", "flank", "dodge"], "dodge": 0.6, "temper": {"aggression": 0.85, "caution": 0.2, "patience": 0.2, "cunning": 0.35, "tempo": 0.65},
		"weights": {"stalk": -0.2, "press": 0.8, "flank": 0.2, "feint": 0.1, "pounce": 0.2, "ambush": -0.6, "retreat": -0.3, "dodge": 0.0, "shove": 0.3, "shoot": 0.0}},
}

## 类别（2026-11-12，三层方案第一层，docs/gameplay/斗虫三层方案.md；主管 2026-11-11 批准方案，数值开发定、暂定）：
## 16 类虫在本性之上各有一套走位，演员带 family 才生效，不带的和原来一样。
##   weights 加在本性的偏好上；block 是这类虫不做的行动（重伤也不撤；玩家选的打法里有的照样能做）；allow 是本性之外还会做的行动；
##   stance 观察时站多远（× 双方出手距离里大的那个，不写是 1.3）；circle 观察时绕着对手走的速度倍率（0 是站定不动，不写是站定、偶尔挪一步）；
##   pace 平时走路的速度倍率（冲刺不算）；hit_run 出手之后拉开的倾向；keep_away 对手逼近时后退的倾向；flee 被贴身就远远换一处；
##   waits 这类虫习惯等对手先出手（两只都是这样的碰到一起就不等了，见 STALL_WAITERS）；
##   flies 平时飞着（常态飞行，见 cruise）；kite 保持距离打的倾向（对手逼近就退，冷却好了站远处放远程招；
##   会推粪球、放狐火的虫不管哪一类都算 0.7，2026-11-12 用户看视频后提“基本都是近身对拼”）；
##   cling 贴上、制住对手以后接着压的倾向；sway 站位忽远忽近的幅度；drift 飘着走的左右摆幅；perch 飘一阵落下歇一下；hop 一跳一停地走。
const FAMILIES := {
	"horned": {"name": "角斗", "weights": {"press": 0.3, "shove": 0.4}, "block": ["flank", "feint", "retreat"], "stance": 1.15},
	"shelled": {"waits": true, "name": "坚壳", "weights": {"stalk": 0.2, "ambush": 0.3}, "block": ["flank", "feint", "retreat"], "allow": ["ambush"], "stance": 1.1, "pace": 0.8},
	"runner": {"name": "疾走", "weights": {"flank": 0.3}, "allow": ["flank", "retreat"], "stance": 1.7, "circle": 1.3, "hit_run": 0.8},
	"sprayer": {"name": "喷液", "weights": {"shoot": 0.5, "press": -0.4}, "allow": ["shoot", "retreat"], "stance": 3.2, "keep_away": 0.8, "kite": 1.0},
	"glow": {"name": "萤光", "weights": {"feint": 0.4, "shoot": 0.4}, "allow": ["feint", "retreat", "shoot"], "stance": 2.8, "circle": 0.6, "sway": 0.4, "kite": 0.8},
	"water": {"name": "水虫", "weights": {"pounce": 0.5}, "allow": ["pounce", "retreat"], "block": ["feint"], "stance": 1.9, "hit_run": 0.5, "cling": 0.6},
	"moth": {"flies": true, "name": "蝶蛾", "weights": {"flank": 0.2}, "allow": ["flank", "retreat"], "stance": 1.7, "circle": 0.7, "drift": 0.6, "perch": true, "hit_run": 0.5},
	"hunter": {"flies": true, "name": "飞猎", "weights": {"pounce": 0.7}, "allow": ["pounce", "retreat"], "stance": 2.4, "circle": 1.1, "hit_run": 0.6},
	"cicada": {"waits": true, "name": "蝉", "weights": {"stalk": 0.3, "press": -0.3}, "allow": ["retreat"], "block": ["flank", "feint"], "stance": 2.0, "circle": 0.0, "flee": 1.2},
	"jumper": {"name": "鸣跳", "weights": {"pounce": 0.4}, "allow": ["pounce", "retreat"], "stance": 1.9, "hop": true},
	"lurker": {"waits": true, "name": "伏击", "weights": {"ambush": 0.5}, "allow": ["ambush", "retreat"], "block": ["flank"], "stance": 1.5, "circle": 0.0, "hit_run": 0.5},
	"wasp": {"flies": true, "name": "蜂", "weights": {"flank": 0.5}, "allow": ["flank", "retreat"], "stance": 1.8, "circle": 0.9, "hit_run": 0.8},
	"ant": {"name": "蚁", "weights": {"press": 0.5}, "block": ["retreat", "feint"], "stance": 1.0, "cling": 0.6},
	"spider": {"waits": true, "name": "蛛", "weights": {"ambush": 0.3, "shoot": 0.4, "pounce": 0.5}, "allow": ["ambush", "shoot", "retreat", "pounce"], "block": ["flank"], "stance": 3.0, "circle": 0.0, "kite": 0.5},
	"stinger": {"name": "毒螫", "weights": {"press": 0.3}, "block": ["flank", "feint", "retreat"], "stance": 1.2, "pace": 0.75, "cling": 0.5},
	"roller": {"waits": true, "name": "卷甲", "weights": {"stalk": 0.1}, "block": ["flank", "feint"], "stance": 1.2, "pace": 0.7},
}
## 保持距离的虫隔着距离用的普通攻击（2026-11-12：远程招要多花三成精力，放一两次就没精力了，只能贴上去打）：
## 喷液类喷一口、萤光类一道光、蛛类甩一根丝，会推粪球、放狐火的别的类踢一把沙。威力比近身的普通攻击低一点。
const POKE := {"sprayer": "spray", "glow": "beam", "spider": "thread"}
const POKE_POWER := 24.0
static func poke_move(actor: Dictionary) -> String:
	var fam_id := str(actor.get("family", ""))
	if POKE.has(fam_id): return str(POKE[fam_id])
	for skill in actor.get("skills", []):
		if str(skill.get("special", "")) in ["roll_ball", "foxfire"]: return "sand"
	return ""
static func family_of(actor: Dictionary) -> Dictionary:
	return FAMILIES.get(str(actor.get("family", "")), {})

## 常态飞行（三层方案新机制，主管 2026-11-11 补充：要耗精力、精力低了必须落地、地面虫要打得到）：飞猎类平时飞着（ai.cruising）。
##   - 飞着的时候地面虫的近身招够不着（2026-11-12 用户：地面虫只有对方俯冲下来、或者用跳、喷、吐丝才打得到它）；
##     跳的、扑的、够得远的招（AIR_REACH）和远程招、网照常打中；两只都飞着时互相打得着。地面虫的电脑不白咬，等它俯冲下来再还手。
##   - 飞着每秒耗 FLY_DRAIN 点精力，但精力低了也不落地（2026-11-12 用户：会飞的平时离地飞着；原来精力两成以下落地，
##     出手很快把精力花到底，开打三秒后就一直在地上）；被掀翻、被制住时在地上，翻回来、挣开了再飞起来。
##   - 自己出手时落下来：从起手到打完后半秒（ai.swoop）算在地上，这时候近身招都打得着。
static var FLIGHT: Dictionary = preload("../config/battle_rules.json").data.flight
static func cruise(a: Dictionary, eff: Dictionary) -> void:
	if not family_of(a).get("flies", false) or not flight_rules(a).cruise: return
	var ai: Dictionary = a.ai
	ai["swoop"] = maxf(0.0, float(ai.get("swoop", 0.0)) - STEP)
	if ai.flipped > 0.0 or ai.held > 0.0 or a.hp <= 0.0:
		if ai.has("cruising"): ai["cruising"] = false
		return
	ai["cruising"] = true
	a.energy = maxf(0.0, a.energy - float(FLIGHT.cruise_drain) * STEP)
	if not ai.strike.is_empty(): ai["swoop"] = maxf(float(ai.swoop), float(ai.strike.get("t", 0.0)) + float(FLIGHT.swoop_recovery))
## 这一招打不打得着飞在空中的 b（a 自己也飞着、远程招、AIR_REACH 里的手法打得着）。
static func air_shy(a: Dictionary, b: Dictionary, skill: Dictionary) -> bool:
	if not aloft(b) or (a.has("ai") and a.ai.get("cruising", false)): return false
	return not move(skill).get("ranged", false) and not str(skill.get("move", "bite")) in FLIGHT.air_reach
## 这只虫这会儿是不是飞在空中（常态飞行，没在出手）。
static func aloft(actor: Dictionary) -> bool:
	return actor.has("ai") and actor.ai.get("cruising", false) and float(actor.ai.get("swoop", 0.0)) <= 0.0

## 习性被动（用户 2026-11-09 改定：每个虫种都有生效的被动，照真实习性设计，每种虫挑一种配自己的参数，每种都有克制办法；
## 数值开发定（用户 2026-11-09 授权），用模拟对战调）。p、t 是默认参数，虫种在 runtime/battle_passive_adapter.gd 里可带自己的
## passive_p、passive_t。防守：硬壳、装死、鳞粉、晶甲、坚忍；进攻：毒刺、镰刀、角挑、大颚、群居、鸣唱、炫光、狂暴；
## 机动：弹跳、飞行、伏击；其他：刺毛、耐力、耐寒、远古之力、金蝉脱壳。
const PASSIVE_DEFAULTS := {
	"hard_shell": {"p": 0.15}, # 硬壳：受到的物理伤害 −p（怕远程招、毒）
	"play_dead": {"t": 1.2}, # 装死：一场一次，致命伤留 1 点体力，原地装死 t 秒，这期间打不着它，它也不动（怕毒、连击）
	"scales": {"p": 0.15}, # 鳞粉（拟态）：近身攻击它 p 几率打偏（怕远程招、毒）
	"crystal_armor": {"p": 0.1}, # 晶甲：受到的所有伤害 −p，中毒除外（怕毒）
	"grit": {"p": 0.3}, # 坚忍：体力低于三成防御 +p（怕毒、一口气打完）
	"venom": {"p": 0.25, "t": 4.0}, # 毒刺：近身物理打中 p 几率让对方中毒 t 秒（怕耐寒、回血、速攻）
	"scythe": {"p": 0.5}, # 镰刀：背击时会心率 +p（怕正面对峙、转身快的虫）
	"horn_toss": {"p": 0.6}, # 角挑：掀翻几率 ×(1+p)，被它掀翻多躺 0.3 秒（怕耐久高起身快、会闪的虫）
	"jaw_lock": {"p": 0.2, "t": 0.6}, # 大颚：近身物理打中 p 几率夹住对方 t 秒，动不了但还能咬（怕弹跳、飞行、远程）
	"colony": {"p": 0.06}, # 群居：每只还能战斗的同伴攻击 +p（怕先打掉、防御高）
	"song": {"p": 0.8, "t": 8.0}, # 鸣唱：开场对方攻击 ×p，t 秒（怕开场先拖）
	"flash": {"p": 0.64, "t": 6.0}, # 炫光（荧光）：开场对方命中 ×p，t 秒，打偏几率 1−p（怕开场先拖）
	"frenzy": {"p": 0.3}, # 狂暴：体力低于一半敏捷 +p（怕一口气打完）
	"bounce": {"p": 0.12}, # 弹跳：p 几率闪开，闪开后马上能反击（怕远程、毒、出手多）
	"ambush": {}, # 伏击：打中的第一击必定算背击（怕硬壳、血厚、开场不冒进）
	"spines": {"p": 0.1}, # 刺毛（熔岩、臭腺）：近身攻击它的对手受这一下 p 的反伤（怕远程招、毒）
	"vigor": {"p": 0.4}, # 耐力：精力恢复 +p（怕速攻）
	"cold_resist": {"p": 0.5}, # 耐寒：中毒伤害 −p（怕物理硬打）
	"ancient_power": {}, # 远古之力（档案 §14）：全属性 +8%，非远古对手攻击、速度 −5%
	"golden_molt": {"p": 0.5}} # 金蝉脱壳：一场一次，倒下以 p 的血量复活
static func flight_rules(actor: Dictionary) -> Dictionary:
	return FLIGHT.tiers[actor.get("flight_tier","full")]

static func flight_blocked(ai: Dictionary) -> bool:
	return ai.held > 0.0 and ai.bind and not ai.held_move in FLIGHT.clamps

static func escape_chance(bug: Dictionary, melee_hit: bool, grip: bool, was_bound: bool) -> float:
	if bug.get("passive") != "flight" or bug.hp <= 0 or was_bound or flight_blocked(bug.ai): return 0.0
	if not (melee_hit or grip) or bug.ai.get("flight_cd",0.0) > 0.0: return 0.0
	return passive_arg(bug,"p")

static func passive_arg(actor: Dictionary, key: String) -> float:
	if actor.get("passive") == "flight":
		var multiplier: float = flight_rules(actor)["chance" if key == "p" else "duration"]
		return float(actor.get("passive_" + key, FLIGHT.default[key])) * multiplier
	if actor.has("passive_" + key): return float(actor["passive_" + key])
	return float(PASSIVE_DEFAULTS.get(str(actor.get("passive", "none")), {}).get(key, 0.0))

## 打法（用户 2026-11-09 改定：锻炼练出来，派虫时暗中选，影响斗盆里的行为；倾向和机制数值开发定（用户 2026-11-09 授权））。
## 和虫种自带的身法（STYLES：硬拼、游走……）叠加：打法加上自己的拿手行动、调整出手倾向，再带一个机制，都按熟练度（0～1）生效。
## 克制圈：稳守（重甲硬拼）< 游击（绕背）< 缠斗（消耗战）< 猛攻（连击爆发）< 稳守。
const PLAYSTYLES := {
	"assault": {"name": "猛攻", "moves": ["press", "pounce"], "temper": {"aggression": 0.3, "tempo": 0.25, "caution": -0.2},
		"weights": {"press": 0.7, "pounce": 0.5, "stalk": -0.5, "retreat": -0.5, "ambush": -0.4, "flank": -0.2}}, # 出手间隔 −15%、出手耗精力 +20%；连击：连续打中伤害逐级 +12%（最多三级），被打中就断
	"guard": {"name": "稳守", "moves": ["stalk", "shove", "retreat"], "temper": {"caution": 0.25, "patience": 0.2, "aggression": -0.1},
		"weights": {"stalk": 0.5, "shove": 0.4, "press": -0.2, "pounce": -0.3, "flank": -0.4, "ambush": -0.3}}, # 站定顶住：正面挨打 −15% 并马上还手，不容易被掀翻
	"skirmish": {"name": "游击", "moves": ["flank", "feint", "retreat"], "temper": {"cunning": 0.3, "caution": 0.15},
		"weights": {"flank": 0.9, "feint": 0.5, "retreat": 0.5, "shoot": 0.4, "press": -0.4, "shove": -0.6}}, # 背击角度再宽 10°，冲刺耗精力 −25%
	"grapple": {"name": "缠斗", "moves": ["press", "shove"], "temper": {"aggression": 0.15, "patience": 0.2},
		"weights": {"press": 0.5, "shove": 0.8, "stalk": -0.3, "retreat": -0.5, "flank": -0.4}}} # 贴身缠住：对方精力恢复 −60%、每秒再耗 1.5 点、移动 −20%
static func valid_playstyle(value: Variant) -> bool:
	return value is Dictionary and value.size() == 2 and PLAYSTYLES.has(value.get("id")) and (value.get("skill") is int or value.get("skill") is float) and is_finite(float(value.skill)) and value.skill >= 0 and value.skill <= 1
## 这只虫用的打法和熟练度（没选打法时返回 ["", 0]）。
static func playstyle_of(actor: Dictionary) -> Array:
	var ps = actor.get("tactic", {})
	return [str(ps.id), float(ps.skill)] if valid_playstyle(ps) else ["", 0.0]
static func playstyle_power(actor: Dictionary, id: String) -> float:
	var ps := playstyle_of(actor)
	return float(ps[1]) if ps[0] == id else 0.0

## 体型：几对足、有没有翅、有没有颚（或镰刀前足、螯肢）。没给时按一般昆虫：3 对足、有翅、有颚。
static func valid_body(value: Variant, fused: bool = false) -> bool:
	if not value is Dictionary or value.size() != 3: return false
	var legs = value.get("legs")
	return (legs is int or legs is float) and legs >= (0 if fused else 1) and legs <= (21 if fused else 6) and int(legs) == legs and value.get("wings") is bool and value.get("jaws") is bool

static func body_of(actor: Dictionary) -> Dictionary:
	var body = actor.get("body", {})
	return body if valid_body(body, actor.get("fusion_demo", false)) else {"legs": 3, "wings": true, "jaws": true}

## 伤势：断了的足（"L0"、"R2" 这样的左右与序号）、翅（"L"/"R"）、颚（"L"/"R"）。
static func valid_injuries(value: Variant, body: Dictionary) -> bool:
	if not value is Dictionary or value.size() != 3: return false
	for key in ["legs", "wings", "jaws"]:
		var list = value.get(key)
		if not list is Array or list.size() > (int(body.legs) * 2 if key == "legs" else 2): return false
		for item in list:
			if not item is String: return false
			if key == "legs":
				var index := str(item).substr(1)
				if item.length() < 2 or not item[0] in ["L", "R"] or index != str(index.to_int()) or index.to_int() < 0 or index.to_int() >= int(body.legs): return false
			elif not item in ["L", "R"]: return false
		if key == "wings" and not body.wings and not list.is_empty(): return false
		if key == "jaws" and not body.jaws and not list.is_empty(): return false
	return true

static func injuries_of(actor: Dictionary) -> Dictionary:
	var hurt = actor.get("injuries", {})
	return hurt if valid_injuries(hurt, body_of(actor)) else {"legs": [], "wings": [], "jaws": []}

## 断肢的影响（开发定（用户 2026-11-09 授权））：每断一足速度 −8%，每断一翅敏捷 −10%，每断一颚攻击 −15%。
static func injured_stats(actor: Dictionary, stats: Dictionary) -> void:
	var hurt := injuries_of(actor)
	var slowed: int = hurt.legs.size()
	if actor.get("trait", "") == "many_legs" and slowed <= 3: slowed = 0 # 蚰蜒十五对足：断三条足以内不掉速
	stats["速度"] *= pow(0.92, slowed)
	stats["敏捷"] *= pow(0.9, hurt.wings.size())
	stats["攻击"] *= pow(0.85, hurt.jaws.size())

## 断了翅不能用翅膀发力的招，断了颚（镰刀）不能夹、不能斩。
static func usable(actor: Dictionary, skill: Dictionary) -> bool:
	var hurt := injuries_of(actor)
	var how: String = skill.get("move", "bite")
	if how in ["wing", "gust", "flap", "dash", "dive", "gale"] and not hurt.wings.is_empty(): return false
	if how in ["clamp", "slash", "toss", "pincer", "lock"] and not hurt.jaws.is_empty(): return false
	return true

## 断肢逃生能断的足（每侧至少留一半；按左、右，序号从小到大取第一只，不掷随机数）；没有可断的返回空。
static func shed_leg(actor: Dictionary) -> String:
	var body := body_of(actor); var hurt := injuries_of(actor)
	for side in ["L", "R"]:
		if hurt.legs.filter(func(k): return k[0] == side).size() >= int(body.legs) / 2: continue
		for i in int(body.legs):
			if not "%s%d" % [side, i] in hurt.legs: return "%s%d" % [side, i]
	return ""

static func has_special(actor: Dictionary, special: String) -> bool:
	return actor.get("skills", []).any(func(k): return k.get("special", "") == special)

## 命中后的断肢与翻倒（开发定（用户 2026-11-09 授权））：暴击加 15%、背击加 10%、重招加 5%，伤害占血量的比例乘 0.3（最多再加 10%），
## 再乘“韧性”：攻方攻击 ÷（攻方攻击 + 守方耐久）× 2（0.5～1.5 倍，耐久越高越难断，用户 2026-11-01）；
## 最终断肢概率限定在 0～50%；断一处时足六成、翅两成、颚两成；
## 单次伤害超过血量上限一成或被角顶、冲撞时可能被掀翻，硬拼型（甲虫）不易被翻、更会掀翻别人。
## 每侧足至少留一半；翻倒 1 秒，每断一足多 0.15 秒；翻倒时受到的伤害加三成（在核心结算）。
const FLIP_TIME := 1.0
## 被掀翻后起身的快慢看耐久（用户 2026-11-09 改定，数值开发定）：耐久 30 时 1 秒，每多 10 点快 0.2 秒，0.5～1.4 秒；每断一足再多 0.15 秒。
static func flip_time(target: Dictionary) -> float:
	return clampf(1.6 - float(target.stats["耐久"]) / 50.0, 0.5, 1.4) + 0.15 * injuries_of(target).legs.size()
## 冲刺（绕后、佯攻、猛扑、伏击出手）每秒耗的精力、闪避一下耗的精力（用户 2026-11-09 改定“耐久管持久战”，数值开发定）。
const SPRINT_DRAIN := 2.5
const DODGE_COST := 2.0
## 对峙破局（主管 2026-11-11 定）：两只都在等对手出手（坚壳、伏击这类）会打不完。久无交手超过 STALL_ONE 秒，
## 耐性低的一方主动压上；超过 STALL_BOTH 秒，双方都强制上前。按“距上一次有人受伤过了多久”算。
const STALL_ONE := 4.0
const STALL_BOTH := 8.0
const STALL_WAITERS := 1.0 ## 两只都是等待型的类时，耐性低的一方等这么久就上（2.5 倍时两只都上）
## 电脑选招（主管 2026-11-11 定，docs/gameplay/斗虫三层方案.md 第五节）：
## 招牌招、专属招（招的条目带 signature、unique）这一场还没用过时加分 ×FRESH；开打 MUST_AT 秒后还没放过招牌招，条件一满足就放；
## 开打 RESERVE_UNTIL 秒内给没放过的招牌招留着精力，别的耗精力的招先不用。附带上毒、减益的加分从固定加分改成 ×RIDER。
const FRESH := 1.5
const MUST_AT := 10.0
const RESERVE_UNTIL := 20.0
const RIDER := 1.15
## 韧性：攻方攻击 ÷（攻方攻击 + 守方耐久）× 2，限制在 0.5～1.5。
static func toughness(attacker: Dictionary, target: Dictionary) -> float:
	var hit: float = attacker.stats["攻击"]
	return clampf(hit / maxf(1.0, hit + target.stats["耐久"]) * 2.0, 0.5, 1.5)
static func wound(attacker: Dictionary, target: Dictionary, skill: Dictionary, amount: float, critical: bool, back: bool, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	if amount <= 0.0 or not target.has("ai"): return out
	var how: String = skill.get("move", "bite")
	var heavy: bool = how in ["horn", "ram", "clamp", "slash", "toss", "pincer", "uplift", "heavy_horn", "lock"]
	var chance := (0.15 if critical else 0.0) + (0.10 if back else 0.0) + (0.05 if heavy else 0.0) + clampf(amount / target.stats["血量"] * 0.3, 0.0, 0.1)
	chance = clampf(chance * toughness(attacker, target), 0.0, 0.5)
	chance = clampf(chance * float(skill.get("sever_mult", 1.0)), 0.0, 0.75) # 断枝咬、剪齿、巨螯乱剪：断肢几率加倍
	if target.get("effects", {}).has("护肢"): chance = 0.0 # 护肢：这段时间不会被打断肢（仍掷一次，随机序列不变）
	if rng.randf() < chance:
		var body := body_of(target)
		var hurt := injuries_of(target)
		var options := []
		for side in ["L", "R"]:
			var lost_side: int = hurt.legs.filter(func(k): return k[0] == side).size()
			if lost_side < int(body.legs) / 2:
				for i in int(body.legs):
					if not "%s%d" % [side, i] in hurt.legs: options.append(["legs", "%s%d" % [side, i], 0.6 / int(body.legs)])
			if body.wings and not side in hurt.wings: options.append(["wings", side, 0.2])
			if body.jaws and not side in hurt.jaws: options.append(["jaws", side, 0.2])
		var total := 0.0
		for o in options: total += o[2]
		var roll := rng.randf() * total
		for o in options:
			roll -= o[2]
			if roll <= 0.0:
				hurt[o[0]].append(o[1]); target.injuries = hurt
				out.sever = {"part": o[0], "key": o[1]}
				break
	if target.ai.flipped <= 0.0 and target.hp > 0.0:
		# 翻倒看体重差：重的不易被翻、更会掀人（0.5～1.6 倍）；硬壳再稳一些。
		var flip := (0.15 if amount > target.stats["血量"] * 0.1 else 0.0) + (0.20 if how in ["horn", "ram", "uplift", "heavy_horn"] else 0.0)
		flip *= clampf(mass(attacker) / maxf(1.0, mass(target)), 0.5, 1.6) * float(skill.get("flip_mult", 1.0)) # 挑角 ×2，千钧角必掀翻
		if target.get("effects", {}).has("卷球") or target.get("effects", {}).has("贴地"): flip = 0.0 # 卷球、贴地盾：不会被掀翻
		if target.get("passive", "none") == "hard_shell": flip *= 0.7
		flip *= 1.0 - 0.3 * playstyle_power(target, "guard") # 稳守：重心低，不容易被掀翻
		if attacker.get("passive", "none") == "horn_toss": flip *= 1.0 + passive_arg(attacker, "p") # 角挑
		if flip > 0.0 and rng.randf() < flip:
			target.ai.flipped = flip_time(target) + (0.3 if attacker.get("passive", "none") == "horn_toss" else 0.0)
			target.ai.vel = [0.0, 0.0]; target.ai.strike = {}
			out.flip = target.ai.flipped
	return out

## 体型（用户 2026-11-01，倍率开发定（用户 2026-11-09 授权））：特小 0.55、小 0.75、中 1、大 1.25、特大 1.5。不改属性和伤害，
## 只改空间上的事：出手距离、身体间距、体重、转身快慢、闪避、被击退远近、画面大小。现实里小虫打不过大虫，
## 小虫偏弱是允许的，但靠难打中、转身快、易绕后保留以小胜大的机会。
static func size_of(actor: Dictionary) -> float:
	var size = actor.get("size", 1.0)
	if not (size is int or size is float) or not is_finite(float(size)): return 1.0
	# 合法输入归一化后最小为 0.4 * 0.4 / 2.0；保持画面、距离和质量的同一尺度。
	return clampf(float(size), 0.08, 2.0)

## a 咬到 b 的距离：自己的个头决定能伸多远，对方的个头决定身子多大（两只都是中型时等于攻击距离）。
static func reach_of(a: Dictionary, b: Dictionary, opts: Dictionary) -> float:
	return opts.melee_range * (0.55 * size_of(a) + 0.45 * size_of(b))

static func valid_temper(value: Variant) -> bool:
	if not value is Dictionary or value.size() != TEMPER.size(): return false
	for key in TEMPER:
		var v = value.get(key)
		if not (v is int or v is float) or not is_finite(float(v)) or v < 0 or v > 1: return false
	return true

## 技能的手法参数（没写手法的按普通咬）。
static func move(skill: Dictionary) -> Dictionary:
	var out := {"reach": 1.0, "dash": 0.0, "hold": 0.0, "knock": 1.0, "bind": false, "ranged": false}
	out.merge(MOVES.get(skill.get("move", "bite"), {}), true)
	return out

static func melee(skill: Dictionary) -> bool:
	var m := move(skill)
	return skill.kind in ["physical", "magic"] and not m.ranged and m.reach < 1.8

static func ranged(skill: Dictionary) -> bool:
	return move(skill).ranged

## 甲虫的冲撞、角顶、铁颚夹蓄力最明显（开发定（用户 2026-11-09 授权））：出招时间是普通招的 2 倍，灵巧的虫更容易看见、闪开；
## 其余重招（跃击、卷身）1.5 倍。招表新招（暂定）：挑角、千钧角、夹摔、钳制按蓄力招，后腿蹬、空中扑击、划水冲、角推按重招；刃风出招快一半。
const TELEGRAPH := ["ram", "horn", "clamp", "uplift", "heavy_horn", "toss", "pincer"]
const HEAVY_EXTRA := ["kick", "dive", "surge", "push"]
static func strike_time(skill: Dictionary) -> float:
	var how: String = skill.get("move", "bite")
	return STRIKE * (2.0 if how in TELEGRAPH else (1.5 if how in HEAVY or how in HEAVY_EXTRA else 1.0)) * float(skill.get("strike_scale", 1.0))

## 冲势：起手时正朝对方猛冲（迎面速度超过最高速度 1.5 倍），这一下加两成伤害（开发定（用户 2026-11-09 授权））。
const RUSH := 1.2
static func rushing(a: Dictionary, eff: Dictionary, diff: Vector2, opts: Dictionary) -> bool:
	var closing := Vector2(a.ai.vel[0], a.ai.vel[1]).dot(diff.normalized())
	return closing > eff.stats["速度"] * opts.move_scale * 1.5

## 出招时间结束时还咬不咬得到：对方仍在出手距离（留一点余量）内，且大致在正前方。
static func connects(a: Dictionary, b: Dictionary, skill: Dictionary, diff: Vector2, opts: Dictionary) -> bool:
	return diff.length() <= reach_of(a, b, opts) * move(skill).reach * 1.02 and (skill.get("any_angle", false) or absf(angle_difference(a.heading, diff.angle())) <= deg_to_rad(70))

## 背击的角度（用户 2026-11-09 改定：去掉“快 15% 才绕背”的门槛，改成渐进；背击仍 ×1.3）：速度不比对方快时，
## 要打在对方正背后两侧各 50° 以内（朝向差 130° 以上）；每快 10% 放宽 3°，快一倍以上时侧后方（100° 以上）都算（开发定）。
static func back_cone(attacker: Dictionary, defender: Dictionary) -> float:
	var ratio := float(attacker.stats["速度"]) / maxf(1.0, float(defender.stats["速度"]))
	return deg_to_rad(130.0 - 30.0 * clampf(ratio - 1.0, 0.0, 1.0) - 10.0 * playstyle_power(attacker, "skirmish")) # 游击再宽 10°

## 绕背几率（用户 2026-11-09 改定“速度比越高绕背机会越大”，数值开发定）：比对方快时，没从正背后打中的一下也有机会算绕到了侧后方
## （背击 ×1.3 不变）：快 10% 多 8%，最多 40%；练过游击本身就有 50% 机会（按熟练度，不比对方快也有），两样相加。
static func back_chance(attacker: Dictionary, defender: Dictionary) -> float:
	var ratio := float(attacker.stats["速度"]) / maxf(1.0, float(defender.stats["速度"]))
	return clampf(0.8 * (ratio - 1.0), 0.0, 0.4) + 0.5 * playstyle_power(attacker, "skirmish") + (0.3 if attacker.get("effects", {}).has("乘风") else 0.0) # 乘风 +30%

## 转身速度（弧度/秒）：虫子原地转身都快，速度高的再快一些（用户 2026-11-09 改定：敏捷只管出手快慢，转身只看速度；
## 系数按原来“速度＋敏捷各半”的量级换成速度一项）。
static func turn_rate(stats: Dictionary, opts: Dictionary, size: float = 1.0) -> float:
	return opts.turn_scale * (6.0 + 1.0 * stats["速度"]) * pow(size, -0.35) # 小虫转身快

static func cost(skill: Dictionary) -> float:
	var base := 0.0
	match skill.kind:
		"buff", "debuff", "special": base = 12.0
		"poison": base = 18.0
		"heal": base = 25.0
		_: base = skill.power * 0.3
	return base * (RANGED_COST if ranged(skill) else 1.0) * float(skill.get("flight_cost",1.0))

## 没给打法时按属性推：灵活远胜力量为游走，力量远胜灵活为硬拼，否则缠斗。
static func style_from_stats(stats: Dictionary) -> String:
	var mobility: float = stats["速度"] + stats["敏捷"]
	var power: float = (stats["攻击"] + stats["防御"]) * 0.6
	if mobility > power * 1.3: return "skirmisher"
	if power > mobility * 1.3: return "brawler"
	return "scrapper"

## 个体性格：打法基准值上按虫的编号固定浮动 ±0.12，同一只虫每次一样，不同个体略有不同。
static func temper_for(identity: String, style: String) -> Dictionary:
	var base: Dictionary = STYLES[style].temper
	var digest := identity.sha256_text()
	var out := {}
	for i in TEMPER.size():
		var roll := float(digest.substr(i * 2, 2).hex_to_int()) / 255.0
		out[TEMPER[i]] = clampf(base[TEMPER[i]] + (roll - 0.5) * 0.24, 0.0, 1.0)
	return out

## 打法改了（开打时选、开打后换一次）：在虫原本的倾向上重新叠上打法。
static func _styled_temper(base: Dictionary, actor: Dictionary) -> Dictionary:
	var temper := base.duplicate()
	var ps := playstyle_of(actor)
	if ps[0] != "":
		for key in PLAYSTYLES[ps[0]].temper: temper[key] = clampf(float(temper[key]) + float(PLAYSTYLES[ps[0]].temper[key]) * (0.5 + 0.5 * float(ps[1])), 0.0, 1.0)
	return temper
static func apply_playstyle(actor: Dictionary) -> void:
	var ps := playstyle_of(actor)
	actor.ai.playstyle = ps[0]; actor.ai.ps_skill = float(ps[1])
	actor.ai.temper = _styled_temper(actor.ai.base_temper, actor); actor.ai.think = 0.0

static func fresh(actor: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var style: String = actor.get("style", "")
	if not STYLES.has(style): style = style_from_stats(actor.stats)
	var temper: Dictionary = actor.get("temper", {})
	if not valid_temper(temper): temper = STYLES[style].temper.duplicate()
	var ps := playstyle_of(actor)
	return {"style": style, "playstyle": ps[0], "ps_skill": float(ps[1]), "base_temper": temper.duplicate(), "temper": _styled_temper(temper, actor), "intent": "stalk", "phase": "", "age": 0.0, "len": 0.6,
		"think": 0.2 + rng.randf() * 0.3, "orbit": 1.0 if rng.randf() < 0.5 else -1.0, "side": 1.0,
		"vel": [0.0, 0.0], "stun": 0.0, "hit": false, "windup": 0.4, "attacked": false,
		"held": 0.0, "held_by": -1, "held_move": "", "bind": false, "tired": {}, "strike": {}, "saw": false, "idle": 0.0, "behind": 0.0, "whip": 0.0, "flipped": 0.0, "clock": 0.0}

static func label(ai: Dictionary) -> String:
	if ai.flipped > 0.0: return "翻倒"
	if ai.held > 0.0: return LABELS.held
	if ai.intent in ["pounce", "ambush"] and ai.phase in ["windup", "strike"]: return LABELS[ai.phase]
	if not ai.strike.is_empty(): return "出招"
	return LABELS.get(ai.intent, "")

## 每一步：感知局势 → 需要时重新决定 → 按当前行动走位。ctx 由斗虫核心给出（双方出手间隔、久无交手的秒数）。
static func step(a: Dictionary, eff: Dictionary, b: Dictionary, opts: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> void:
	var ai: Dictionary = a.ai
	ai.age += STEP; ai.think -= STEP
	ai.stun = maxf(0.0, ai.stun - STEP)
	ai["airborne"] = maxf(0.0, float(ai.get("airborne", 0.0)) - STEP); ai["flight_cd"] = maxf(0.0, float(ai.get("flight_cd", 0.0)) - STEP)
	ai["playing_dead"] = maxf(0.0, float(ai.get("playing_dead", 0.0)) - STEP)
	cruise(a, eff)
	if ai.has("wall_t"): ai.wall_t = maxf(0.0, ai.wall_t - STEP) # 角推后一小段时间里撞上盆壁才算
	if ai.flipped > 0.0:
		ai.flipped = maxf(0.0, ai.flipped - STEP); ai.vel = [0.0, 0.0]
		if ai.flipped <= 0.0: ai.think = 0.0
		return
	for intent in ai.tired: ai.tired[intent] = maxf(0.0, ai.tired[intent] - STEP)
	if ai.held > 0.0:
		_held(a, b, opts)
		return
	var s := _sense(a, eff, b, opts, ctx)
	# 看到对手起手咬过来：机灵、谨慎的虫可能立刻闪开（每次起手只判断一次）。自己正在出招时躲不了。
	if s.incoming and not ai.saw and ai.strike.is_empty():
		ai.saw = true
		# 闪避交给速度和体型（用户 2026-11-09 改定，敏捷不再管闪避）：比对方快得越多越闪得开，小虫好闪；数值开发定。
		var chance := clampf(0.06 + 0.25 * ai.temper.caution + 0.45 * (s.speed_ratio - 1.0), 0.03, 0.4) * float(STYLES[ai.style].dodge) * pow(size_of(a), -0.5) # 小虫身子小，好闪
		if s.telegraph: chance *= 1.4 # 对方蓄力的重招看得见（开发定）
		if rng.randf() < chance:
			_begin(ai, "dodge", s, rng, true)
			ai.think = 0.3
			# 闪避是一下弹开：侧后方向直接给出速度，越敏捷弹得越快。
			var hop: Vector2 = (Vector2.from_angle(s.d.angle() + PI * 0.5 * ai.side) * 0.5 - s.d.normalized()).normalized()
			a.energy = maxf(0.0, a.energy - DODGE_COST)
			var burst: float = eff.stats["速度"] * opts.move_scale * (2.4 + 0.8 * clampf(s.speed_ratio - 1.0, 0.0, 1.0)) # 比对方快得越多弹得越远（用户 2026-11-09 改定：看速度）
			ai.vel = [hop.x * burst, hop.y * burst]
	elif not s.incoming: ai.saw = false
	# 攻击好了却一直没用上的时间：越久越想进攻，别白白浪费出手机会。
	ai.idle = ai.idle + STEP if a.cooldown <= 0.0 else 0.0
	var finished := _done(ai, s)
	if ai.think <= 0.0 or finished:
		_decide(a, s, rng, finished)
	_move(a, eff, s, _plan(a, s), opts)

## 被夹住时贴在对方颚前被拖着走，被丝缠、卷住时原地挣扎；只能慢慢转身。
static func _held(a: Dictionary, b: Dictionary, opts: Dictionary) -> void:
	var ai: Dictionary = a.ai
	ai.held = maxf(0.0, ai.held - STEP)
	ai.vel = [0.0, 0.0]
	var p := Vector2(a.position[0], a.position[1]); var o := Vector2(b.position[0], b.position[1])
	if ai.held_move == "clamp":
		p = o + Vector2.from_angle(b.heading) * reach_of(b, a, opts) * 0.78
		a.position = [p.x, p.y]
	a.heading = rotate_toward(a.heading, (o - p).angle(), 0.8 * STEP)
	if ai.held <= 0.0:
		ai.held_by = -1; ai.held_move = ""; ai.bind = false; ai.think = 0.0

static func _sense(a: Dictionary, eff: Dictionary, b: Dictionary, opts: Dictionary, ctx: Dictionary) -> Dictionary:
	var p := Vector2(a.position[0], a.position[1]); var o := Vector2(b.position[0], b.position[1])
	var d := o - p
	var reach: float = reach_of(a, b, opts) # 我咬得到它的距离
	var guard: float = reach_of(b, a, opts) # 它咬得到我的距离
	var rel := (p - o).angle()
	# 手上能用的手法：远攻射程、冲刺起手距离、能不能夹住对方、有没有可加的增益和治疗。
	var shot := 0.0; var dash := 0.0; var grip := false; var buff_ready := false; var heal_ready := false; var lob := false
	for skill in a.get("skills", []):
		if a.energy < cost(skill): continue
		var m := move(skill)
		# 推粪球、狐火：特殊招，但也是隔着距离打的（用完次数、场上已经有了就不算）。
		if str(skill.get("special", "")) in ["roll_ball", "foxfire"] and not a.has("shots") and int(a.get("used", {}).get(skill.id, 0)) < int(skill.get("uses", 99)):
			shot = maxf(shot, 4.0); lob = true
		match skill.kind:
			"buff": buff_ready = buff_ready or not a.effects.has(skill.attribute)
			"heal": heal_ready = true
			"poison": if not b.effects.has("poison"): shot = maxf(shot, m.reach if m.reach >= 1.8 else 0.0)
			"debuff": if not b.effects.has(skill.attribute): shot = maxf(shot, m.reach if m.reach >= 1.8 else 0.0)
			_:
				if m.reach >= 1.8: shot = maxf(shot, m.reach)
				dash = maxf(dash, m.dash)
				grip = grip or m.hold > 0.0
	return {"p": p, "o": o, "d": d, "dist": maxf(d.length(), 0.0001), "reach": reach, "guard": guard, "rel": rel,
		# off：我离对方背后的角度（0 为正背后）；exposed：对方离我背后的角度（0 为它在我正背后）。
		"off": angle_difference(b.heading + PI, rel), "exposed": angle_difference(a.heading + PI, d.angle()),
		"aiming": absf(angle_difference(a.heading, d.angle())) < deg_to_rad(50),
		"facing_me": absf(angle_difference(b.heading, rel)) < deg_to_rad(50),
		"my_hp": a.hp / a.stats["血量"], "their_hp": b.hp / b.stats["血量"],
		# “快好了”：冷却剩余时间不超过走进攻击距离所需的时间，就该动身了，到时正好能出手。
		"ready": a.cooldown <= maxf(0.2, (d.length() - reach * 0.9) / maxf(0.1, eff.stats["速度"] * opts.move_scale)),
		"their_ready": b.cooldown <= 0.3,
		"pounce_ready": a.cooldown <= 0.6, # 猛扑在冷却最后一段就开始逼近、伏低，扑到时正好能咬
		"flank_ready": a.cooldown <= 1.2, # 绕后要花时间，冷却还剩一秒多就开始绕，绕到时正好能咬
		"recovering": b.cooldown > float(ctx.their_interval) * 0.45,
		"just_attacked": a.cooldown > float(ctx.my_interval) * 0.55,
		"speed_ratio": eff.stats["速度"] / maxf(1.0, b.stats["速度"]),
		"mass_ratio": mass(eff) / maxf(1.0, mass(b)),
		# 绕后可行度：我绕着对方冲刺的角速度 ÷ 对方转身速度（对方刚出手收势时转得慢）。
		"flank_odds": (eff.stats["速度"] * opts.move_scale * 2.0 / (guard * 1.1)) / maxf(0.01, turn_rate(b.stats, opts, size_of(b)) * (0.3 if not b.ai.strike.is_empty() else (0.4 if b.ai.stun > 0.0 else (0.5 if b.cooldown > float(ctx.their_interval) * 0.6 else 1.0)))),
		"pinned": b.has("ai") and b.ai.held > 0.0,
		"incoming": b.has("ai") and not b.ai.strike.is_empty() and d.length() < guard * 1.4,
		"telegraph": b.has("ai") and not b.ai.strike.is_empty() and str(b.ai.strike.skill.get("move", "bite")) in TELEGRAPH,
		# 对方正守着伏击（站定等人送上门）；我中了毒（等不起）。
		"their_ambush": b.has("ai") and b.ai.intent == "ambush" and b.ai.phase == "wait",
		"their_windup": b.has("ai") and b.ai.intent == "pounce" and b.ai.phase == "windup",
		"poisoned": a.effects.has("poison"),
		"tired": a.get("tired", false), "their_tired": b.get("tired", false),
		"kite": b.effects.has("poison") and not a.effects.has("poison"),
		"shot": shot, "dash": dash, "grip": grip, "buff_ready": buff_ready, "heal_ready": heal_ready,
		"calm": float(ctx.calm), "radius": float(opts.radius),
		# 对峙破局用：我是不是两只里耐性低的那只（一样就都算）。
		"impatient": not b.has("ai") or float(a.ai.temper.patience) <= float(b.ai.temper.patience),
		"fam": family_of(a), "lob": lob, "both_wait": family_of(a).get("waits", false) and family_of(b).get("waits", false)}

## 体重：防御与血量越高越重，角力时推得动对方。
## 2026-11-09 开发定（用户 2026-11-09 授权）：体重主要看体型，防御和血量开方后再算（原来按原值，喂防御血量会顺带大幅提高推挤和掀翻，
## 喂养实验里“防御血量流”对每种虫都是最好的喂法）；乘 7 让数值和原来同一量级（只比大小，不影响结果）。
static func mass(actor: Dictionary) -> float:
	return sqrt(maxf(0.0, actor.stats["防御"] + actor.stats["血量"] * 0.1)) * 7.0 * size_of(actor) # 体重随体型（暂定，原先 1.5 次方太强）

## 当前行动是否该结束（提前重新判断）。
static func _done(ai: Dictionary, s: Dictionary) -> bool:
	if ai.hit:
		if ai.intent == "ambush" and ai.phase != "strike": ai.tired["ambush"] = 3.0
		return true
	match ai.intent:
		"press": return ai.attacked or ai.age > 2.2
		"flank":
			if ai.age > 2.5 or (ai.age > 0.8 and s.flank_odds < 0.9): ai.tired["flank"] = 4.0 # 绕不过去，过一阵再试
			if ai.attacked: ai.tired["flank"] = 4.0 # 绕成一次也歇一阵，免得一直转圈
			return (absf(s.off) < 0.7 and s.ready) or ai.attacked or ai.tired.get("flank", 0.0) > 0.0
		"pounce": return ai.attacked or (ai.phase == "leap" and ai.age > 0.5) or (ai.phase == "approach" and ai.age > ai.len)
		"shoot": return ai.attacked or ai.age > ai.len or s.shot <= 0.0
		"ambush":
			if ai.phase == "strike": return ai.attacked or ai.age > ai.len + 0.5
			if ai.age > ai.len: ai.tired["ambush"] = 3.0 # 等不到人，换个打法
			# 守着的时候被远程、毒打中：位置暴露了，得出来打（开发定（用户 2026-11-09 授权））。
			if s.poisoned: ai.tired["ambush"] = 3.0; return true
			return ai.age > ai.len
	return ai.age > ai.len

static func _decide(a: Dictionary, s: Dictionary, rng: RandomNumberGenerator, finished: bool) -> void:
	var ai: Dictionary = a.ai; var t: Dictionary = ai.temper; var w: Dictionary = STYLES[ai.style].weights
	# 久无交手：越拖越想进攻，避免一直绕圈。
	var calm := clampf(s.calm / 5.0, 0.0, 1.6)
	var reach: float = s.reach
	var guard: float = s.guard
	var lunge: float = maxf(s.dash, 2.0) * reach
	var mid: bool = s.dist > reach * 1.4 and s.dist < lunge * 1.3
	var score := {
		"stalk": 0.3 + 0.4 * t.caution + (0.5 if not s.ready else 0.0) + (0.4 if s.buff_ready else 0.0) - calm * (0.3 + 0.5 * t.aggression),
		"press": 0.1 + 0.6 * t.aggression + (0.5 if s.ready else -0.9) + (0.7 if s.recovering else 0.0) + (0.4 if s.grip else 0.0) + (0.6 if s.pinned else 0.0) + 0.4 * (s.my_hp - s.their_hp) + calm * 0.5,
		# 绕后：要有破绽（对方在收势、被制住，或比我慢得多）才绕，绕完一次歇一阵，不贴着背跟转。
		# 速度比越高越想绕、越容易绕成（用户 2026-11-09 改定：渐进，不再是门槛）。
		"flank": (-0.4 + 0.6 * t.cunning + 1.2 * clampf(s.flank_odds - 1.3, -1.0, 0.8) + 0.8 * clampf(s.speed_ratio - 1.0, 0.0, 1.0) + (0.4 if s.flank_ready else -1.0) + (0.6 if s.recovering or s.pinned else 0.0) - (1.0 if absf(s.off) < 0.8 else 0.0)) if s.recovering or s.pinned or s.flank_odds > 2.0 or s.speed_ratio > 1.2 else -9.0,
		# 佯攻：比对方灵活时，钻进它的攻击距离引它出手，再抽身让它咬空。
		"feint": -0.3 + 0.6 * t.cunning + (0.4 + 0.8 * clampf(s.speed_ratio - 1.0, 0.0, 0.8) if s.their_ready and s.dist < guard * 1.8 else -0.6) - (0.8 if ai.intent == "feint" else 0.0),
		"pounce": -0.2 + 0.4 * t.aggression + 0.3 * t.tempo + (0.4 if s.pounce_ready else -1.2) + (0.4 if s.recovering else 0.0) + (0.5 if s.dash > 0.0 else 0.0) + (0.4 if mid else -0.7) + (0.5 if s.pinned else 0.0) + calm * 0.3,
		# 伏击：耐心的虫守着等对方送上门；慢虫遇上快得多的对手也宁可站定转身迎击，不去追。
		"ambush": -0.2 + 0.7 * t.patience + 1.4 * clampf(0.85 - s.speed_ratio, 0.0, 0.5) + (0.3 if s.ready else -0.8) + (0.3 if s.their_ready else 0.0) - calm * 0.9 - (0.6 if ai.intent == "ambush" else 0.0),
		"retreat": -0.3 + 0.5 * t.caution + (1.0 + 0.6 * clampf(s.speed_ratio - 1.0, 0.0, 1.0) if s.just_attacked else 0.0) - (0.9 if not s.facing_me else 0.0) + 1.4 * maxf(0.0, 0.45 - s.my_hp) + (0.5 if s.kite else 0.0) + (0.7 if s.heal_ready and s.my_hp < 0.45 else 0.0) - 0.4 * t.aggression - (0.6 if s.ready and s.recovering else 0.0),
		# 只在对方随时要咬到我、我又没法先出手时才考虑闪避；只在贴身正面时才考虑角力。
		"dodge": (0.4 + 0.6 * t.caution + 0.6 * clampf(s.speed_ratio - 1.0, -0.5, 0.8)) if s.facing_me and s.their_ready and s.dist < guard * 1.45 and not s.ready else -9.0,
		"shove": (-0.1 + 0.5 * t.aggression + 0.7 * clampf(s.mass_ratio - 1.0, -0.6, 1.0)) if s.dist < reach * 1.15 and s.aiming else -9.0,
		# 有远攻技能：在射程里周旋找角度，对方被定住时更要趁机。
		"shoot": (0.9 + 0.4 * t.cunning + (0.4 if s.dist > reach * 1.3 else -0.2) + (0.4 if s.pinned else 0.0)) if s.shot > 0.0 and s.ready else -9.0,
	}
	# 看穿伏击（开发定（用户 2026-11-09 授权））：对方站定守着时不直接送上门，改用佯攻引它出手、远程骚扰；拖久了照样要上。
	if s.their_ambush and s.dist > guard * 1.2:
		var wary := clampf(1.0 - calm * 0.6, 0.0, 1.0)
		score.press -= 0.7 * wary; score.pounce -= 0.4 * wary
		score.feint += 0.6 * wary; score.shoot += 0.4 * wary; score.stalk += 0.2 * wary
	if s.poisoned: score.ambush -= 0.8 # 中了毒等不起
	# 累了先缓口气，对方累了就压上（用户 2026-11-09 改定的疲劳，倾向数值开发定）。
	if s.tired: score.retreat += 0.6; score.stalk += 0.3; score.press -= 0.4; score.flank -= 0.6
	if s.their_tired: score.press += 0.4; score.pounce += 0.2
	# 看见对方伏低蓄势要扑：比它灵巧的虫提前撤开，让它扑空（开发定（用户 2026-11-09 授权））。
	if s.their_windup and s.dist < guard * 3.0: score.retreat += 0.3 + 0.6 * clampf(s.speed_ratio - 1.0, 0.0, 1.0)
	for intent in ai.tired:
		if ai.tired[intent] > 0.0: score[intent] -= 1.5
	var idle := clampf(ai.idle / 0.8, 0.0, 1.5)
	score.stalk -= 1.0 * idle; score.retreat -= 0.8 * idle; score.flank -= 0.4 * idle
	score.press += 0.8 * idle; score.pounce += 0.4 * idle
	# 背后正暴露：优先闪开或正面迎上。
	if absf(s.exposed) < 0.9 and s.dist < reach * 2.0:
		score.dodge = maxf(score.dodge, 0.6 + 0.4 * t.caution); score.press += 0.3
	# 类别的走位（三层方案第一层）：出手后拉开、对手逼近就退、被贴身就换一处、贴上就不松。
	var fam: Dictionary = s.get("fam", {})
	if s.just_attacked: score.retreat += float(fam.get("hit_run", 0.0))
	if s.facing_me and s.dist < guard * 1.6: score.retreat += float(fam.get("keep_away", 0.0))
	if s.dist < guard * 1.3: score.retreat += float(fam.get("flee", 0.0))
	if s.pinned or s.dist < reach * 1.1: score.press += float(fam.get("cling", 0.0))
	# 保持距离（kite）：手上有远程招、冷却好了就站远处放；对手逼近、自己还没好就退开；不往前压。
	var kite := float(fam.get("kite", 0.0))
	if s.get("lob", false): kite = maxf(kite, 0.7)
	if kite > 0.0:
		if s.shot > 0.0 and s.ready: score.shoot += 1.2 * kite
		if s.dist < guard * 2.4 and not (s.ready and s.dist < reach * 1.05): score.retreat += 1.3 * kite
		score.press -= 0.7 * kite; score.shove -= 0.5 * kite
		if s.shot > 0.0: score.pounce -= 0.5 * kite
	# 会飞的飞在空中（2026-11-12 用户：俯冲打一下就拉回空中）：没准备好出手就飞开、在对手斜上方绕着，准备好了再俯冲下去；不贴着对手顶、推。
	if fam.get("flies", false) and ai.get("cruising", false):
		if float(a.cooldown) > 0.35: score.retreat += 1.6 # 还没缓过来（不按离得远近算“来得及”）：先飞开
		else: score.pounce += 0.5
		score.press -= 0.6; score.shove -= 0.8
	var fw: Dictionary = fam.get("weights", {})
	var blocked: Array = fam.get("block", []).duplicate()
	var allowed: Array = STYLES[ai.style].moves.duplicate()
	allowed.append_array(fam.get("allow", []))
	if kite > 0.0: # 保持距离的（含会推粪球、放狐火的坚壳虫）：本性里没有也要会远攻、后退
		allowed.append_array(["shoot", "retreat"]); blocked.erase("retreat")
	var pw: Dictionary = {}
	var pk := 0.0
	if PLAYSTYLES.has(str(ai.get("playstyle", ""))):
		allowed.append_array(PLAYSTYLES[ai.playstyle].moves)
		for intent in PLAYSTYLES[ai.playstyle].moves: blocked.erase(intent) # 玩家选的打法说了算
		pw = PLAYSTYLES[ai.playstyle].weights; pk = 0.5 + 0.5 * float(ai.get("ps_skill", 0.0))
	var best := "stalk"; var top := -1e9
	for intent in INTENTS:
		if intent in blocked: continue
		if not intent in allowed and not (intent == "retreat" and s.my_hp < 0.3): continue
		var value: float = score[intent] + w[intent] * 1.5 + float(fw.get(intent, 0.0)) * 1.5 + float(pw.get(intent, 0.0)) * 1.5 * pk + rng.randf() * 0.3
		if value > top: top = value; best = intent
	# 对峙破局：久无交手，耐性低的一方（再久就是双方）不管本性都压上去。
	# 保持距离、手上有远程招的不受这条逼：冷却好了就远攻，没好就站着等（打中会清零对峙计时）。
	if s.calm > STALL_BOTH or (s.calm > STALL_ONE and s.impatient):
		if kite > 0.0 and s.shot > 0.0: best = "shoot" if s.ready else "stalk"
		else: best = "press"
	# 两只都是等对手先出手的类（坚壳对坚壳、伏击对蛛）：没什么可等的，耐性低的一方很快就上，再久两只都上。
	if s.get("both_wait", false) and (s.calm > STALL_WAITERS * 2.5 or (s.calm > STALL_WAITERS and s.impatient)): best = "press"
	if a.get("effects", {}).has("畏缩") and best in ["press", "pounce", "shove", "flank", "feint"]: best = "stalk" # 被螳臂威吓：几秒不敢上前
	_begin(ai, best, s, rng, finished)
	ai.think = lerpf(0.65, 0.2, t.tempo) * (0.7 + 0.6 * rng.randf())

static func _begin(ai: Dictionary, intent: String, s: Dictionary, rng: RandomNumberGenerator, finished: bool) -> void:
	var t: Dictionary = ai.temper
	# 换了行动或上一个已结束才重新计时；想法没变就接着做。
	if not finished and intent == ai.intent: return
	ai.age = 0.0; ai.phase = ""
	ai.intent = intent; ai.hit = false; ai.attacked = false
	match intent:
		"stalk":
			ai.len = 1.0 + rng.randf() * 1.2
			if rng.randf() < 0.15: ai.orbit = -ai.orbit
		"press": ai.len = 2.2
		"flank":
			if absf(s.off) > 2.6: ai.side = ai.orbit
			else: ai.side = -signf(s.off)
			ai.len = 3.2
		"feint": ai.len = 0.8; ai.phase = "in"
		"pounce":
			ai.windup = lerpf(0.65, 0.3, t.tempo) * (0.8 + 0.4 * rng.randf()); ai.phase = "approach"; ai.len = 3.0
		"ambush": ai.len = lerpf(1.2, 3.0, t.patience) * (0.8 + 0.4 * rng.randf()); ai.phase = "wait"
		"retreat": ai.len = 0.6 + rng.randf() * 0.6; ai.orbit = ai.orbit if rng.randf() < 0.7 else -ai.orbit
		"dodge": ai.len = 0.35; ai.side = 1.0 if rng.randf() < 0.5 else -1.0
		"shove": ai.len = 0.8 + rng.randf() * 0.6
		"shoot": ai.len = 1.6 + rng.randf() * 0.8; ai.orbit = ai.orbit if rng.randf() < 0.6 else -ai.orbit

## 执行当前行动：返回目标点、速度倍率、转身倍率。
static func _plan(a: Dictionary, s: Dictionary) -> Dictionary:
	var ai: Dictionary = a.ai
	var fam: Dictionary = s.get("fam", {})
	var reach: float = s.reach; var guard: float = s.guard; var o: Vector2 = s.o; var p: Vector2 = s.p; var rel: float = s.rel
	var at := func(angle: float, distance: float) -> Vector2: return o + Vector2.from_angle(angle) * distance
	match ai.intent:
		"press": return {"goal": at.call(rel, reach * 0.7), "speed": 1.0}
		"flank":
			var turn: float = ai.side * 1.1 if absf(s.off) > 2.6 else clampf(-s.off, -1.1, 1.1)
			# 贴着攻击距离外冲刺兜过去。
			return {"goal": at.call(rel + turn, clampf(s.dist * 0.8, guard * 1.1, guard * 2.5)), "speed": 2.0}
		"feint":
			# 冲进攻击距离，对方一起手（或冲了 0.3 秒）就抽身。
			if ai.phase == "in" and (s.incoming or ai.age > 0.3): ai.phase = "out"
			if ai.phase == "in": return {"goal": at.call(rel, guard * 0.85), "speed": 2.2}
			return {"goal": at.call(rel + ai.orbit * 0.12, guard * 1.7), "speed": 1.8}
		"pounce":
			var lunge: float = maxf(s.dash, 2.0) * reach
			if ai.phase == "approach":
				# 先摸到冲刺距离，到了才开始伏低蓄势。
				if s.dist > lunge: return {"goal": at.call(rel, lunge * 0.85), "speed": 0.8}
				ai.phase = "windup"; ai.age = 0.0
			if ai.phase == "windup":
				if ai.age < ai.windup: return {"goal": p, "speed": 0.0, "turn": 1.8}
				ai.phase = "leap"; ai.age = 0.0
			return {"goal": at.call(rel, reach * 0.6), "speed": 2.7, "turn": 0.4}
		"ambush":
			if ai.phase != "strike" and s.ready and s.aiming and s.dist < reach * 1.45: ai.phase = "strike"
			if ai.phase == "strike": return {"goal": at.call(rel, reach * 0.6), "speed": 2.4}
			# 守着不动，只微调到攻击距离外一点。
			return {"goal": at.call(rel, maxf(s.dist, guard * 1.5)), "speed": 0.25, "turn": 1.3}
		"retreat":
			# 蝉被贴身：飞开，远远换一处。打一口就走的几类：斜着撤开，撤得快些。
			if fam.has("flee"): return {"goal": at.call(rel + ai.orbit * 0.9, guard * 3.6), "speed": 1.45} # 2026-11-13：原来 2.0 是冲刺，每次飞开都耗精力，一场七成时间累着、出手慢放不出招
			if fam.get("flies", false) and ai.get("cruising", false): return {"goal": at.call(rel + ai.orbit * 0.9, guard * 2.4), "speed": 1.6} # 飞开、在对手斜上方绕着
			if fam.has("kite") or s.get("lob", false): return {"goal": at.call(rel + ai.orbit * 0.4, guard * 3.4), "speed": 1.7} # 保持距离的：退到远处好放远程招
			if fam.has("hit_run"): return {"goal": at.call(rel + ai.orbit * 0.6, guard * (1.8 if s.my_hp > 0.4 else 2.6)), "speed": 1.5}
			return {"goal": at.call(rel + ai.orbit * 0.15, guard * (1.8 if s.my_hp > 0.4 else 2.6)), "speed": 1.1}
		"dodge":
			var side := Vector2.from_angle(s.d.angle() + PI * 0.5 * ai.side)
			return {"goal": p + side * guard * 0.5 - s.d.normalized() * guard * 0.9, "speed": 2.1, "turn": 0.5}
		"shove": return {"goal": o, "speed": 0.9}
		"shoot":
			# 守在射程七成处侧移找角度，瞄准时转身更快。
			return {"goal": at.call(rel + ai.orbit * 0.12, clampf(s.dist, reach * 1.6, s.shot * reach * 0.85)), "speed": 1.2 if s.dist < reach * 1.6 else 0.5, "turn": 1.4} # 被贴近了边退边打
	# 观察：在攻击距离外对峙。没归类的站定、只偶尔小幅侧移一下；归了类的按类别：站多远、绕不绕、歇不歇。
	var far: float = maxf(reach, guard) * float(fam.get("stance", 1.3))
	var clock: float = float(ai.get("clock", 0.0))
	if fam.has("sway"): far *= 1.0 + float(fam.sway) * sin(clock * 1.8)
	if fam.has("circle"):
		if float(fam.circle) <= 0.0: return {"goal": p, "speed": 0.0, "turn": 1.2}
		if fam.get("perch", false) and fmod(clock, 3.2) > 2.4: return {"goal": p, "speed": 0.0}
		return {"goal": at.call(rel + ai.orbit * 0.5, far), "speed": float(fam.circle)}
	var pause := fmod(ai.age, 1.6) > 0.5
	return {"goal": at.call(rel + ai.orbit * 0.1, far), "speed": 0.0 if pause else 0.4}

## 加速度式移动：目标速度按方向打折（侧移、后退慢），速度逐步逼近目标速度；转身速度看速度与敏捷。
static func _move(a: Dictionary, eff: Dictionary, s: Dictionary, plan: Dictionary, opts: Dictionary) -> void:
	var ai: Dictionary = a.ai
	var fam: Dictionary = s.get("fam", {})
	ai["clock"] = float(ai.get("clock", 0.0)) + STEP
	var p: Vector2 = s.p
	var top: float = eff.stats["速度"] * opts.move_scale
	if float(plan.speed) <= 1.5: top *= float(fam.get("pace", 1.0))
	var turn: float = turn_rate(eff.stats, opts, size_of(a)) * float(plan.get("turn", 1.0))
	if float(plan.speed) > 1.5: a.energy = maxf(0.0, a.energy - SPRINT_DRAIN * (1.0 - 0.25 * playstyle_power(a, "skirmish")) * (0.5 if a.get("trait", "") == "skater" else 1.0) * STEP) # 冲刺耗精力，练过游击的省一些
	# 被对方贴在背后超过 0.8 秒：猛地甩身回头（0.35 秒内三倍转身），慢虫也有机会回咬。
	ai.behind = ai.behind + STEP if absf(s.exposed) < 1.2 and s.dist < s.reach * 1.8 else 0.0
	ai.whip = maxf(0.0, ai.whip - STEP)
	if ai.behind > 0.8 and ai.strike.is_empty():
		ai.whip = 0.35; ai.behind = 0.0
	if ai.whip > 0.0: turn *= 3.0
	elif not ai.strike.is_empty(): turn *= 0.3 # 正在咬，顾不上转身
	elif ai.stun > 0.0: turn *= 0.4 # 挨了一下失衡
	elif s.just_attacked: turn *= 0.5 # 刚出过手还在收势，转身慢
	elif absf(s.exposed) < 1.4 and s.dist < s.reach * 2.0: turn *= 1.6 # 对方在身侧或背后：原地急转身
	var goal: Vector2 = plan.goal
	# 退让、周旋时不往墙边缩，留在场地里圈七成以内。
	var room: float = 0.7 if ai.intent in ["stalk", "retreat", "shoot"] else 0.92
	var kiting: bool = (fam.has("kite") or s.get("lob", false)) and ai.intent in ["retreat", "shoot"]
	if kiting: room = 0.85 # 保持距离的退得开一些
	if goal.length() > s.radius * room: goal = goal.normalized() * s.radius * room
	var go := goal - p
	var desired := Vector2.ZERO
	if go.length() > 0.03 and plan.speed > 0.0:
		var factor := 0.75 + 0.25 * cos(angle_difference(a.heading, go.angle()))
		if a.get("trait", "") == "many_legs": factor = 1.0 # 蚰蜒十五对足：急转不减速
		desired = go.normalized() * minf(top * plan.speed * factor, go.length() / 0.12)
		# 蝶蛾飘着走：前进方向上叠一个左右摆。
		if fam.has("drift"): desired += desired.orthogonal() * float(fam.drift) * sin(float(ai.clock) * 5.0)
	# 鸣跳一跳一停：一小段时间里窜出去，其余时间蹲着（平均下来和走差不多快）。
	var hopping: bool = fam.get("hop", false) and float(plan.speed) <= 1.5 and ai.strike.is_empty()
	if hopping: desired *= 2.6 if fmod(float(ai.clock) + (0.4 if float(ai.orbit) < 0.0 else 0.0), 0.8) < 0.28 else 0.08
	if ai.stun > 0.0: desired *= 0.3
	var vel := Vector2(ai.vel[0], ai.vel[1])
	vel = vel.move_toward(desired, top * (9.0 if plan.speed > 1.5 else 6.0) * (3.0 if hopping else 1.0) * STEP)
	# 近身或蓄势时盯着对方；远处朝前进方向走。
	var face: float = s.d.angle()
	if s.dist > s.reach * 2.8 and vel.length() > top * 0.3 and ai.intent != "pounce" and not kiting: face = vel.angle() # 保持距离的倒着退、一直盯着对手
	a.heading = rotate_toward(a.heading, face, turn * STEP)
	p += vel * STEP
	if p.length() > s.radius:
		p = p.normalized() * s.radius
		vel -= p.normalized() * maxf(0.0, vel.dot(p.normalized()))
		# 角推：被顶到撞上盆壁，再失衡一下。
		if float(ai.get("wall_t", 0.0)) > 0.0:
			ai.stun = maxf(ai.stun, float(ai.get("wall_stun", 0.0))); ai.wall_t = 0.0; ai["walled"] = true
	a.position = [p.x, p.y]
	ai.vel = [vel.x, vel.y]

## 飞行：飞起脱离，朝远离对方的方向猛退，t 秒内近身打不着它、它也不出手；挣开夹住。
static func take_off(b: Dictionary, a: Dictionary, opts: Dictionary) -> void:
	var ai: Dictionary = b.ai
	ai["airborne"] = passive_arg(b, "t"); ai["flight_cd"] = flight_rules(b).cooldown
	ai.held = 0.0; ai.held_by = -1; ai.held_move = ""; ai.bind = false; ai.strike = {}
	var away := Vector2(b.position[0] - a.position[0], b.position[1] - a.position[1])
	var n := away.normalized() if away.length() > 0.0001 else Vector2.RIGHT
	var burst: float = float(b.stats["速度"]) * float(opts.move_scale) * float(FLIGHT.escape_speed)
	ai.vel = [n.x * burst, n.y * burst]
	ai.intent = "retreat"; ai.phase = ""; ai.age = 0.0; ai.len = float(ai.airborne); ai.think = float(ai.airborne)

## 装死：原地不动 t 秒，这期间打不着它，它也不出手。
static func play_dead(a: Dictionary, t: float) -> void:
	var ai: Dictionary = a.ai
	ai["playing_dead"] = t; ai.held = t; ai.held_by = -1; ai.held_move = "dead"; ai.bind = true; ai.vel = [0.0, 0.0]; ai.strike = {}

## 能不能出手：蓄势时不出手；被丝缠、卷住时不能还手。
static func may_attack(a: Dictionary) -> bool:
	var ai: Dictionary = a.ai
	if ai.flipped > 0.0 or float(ai.get("airborne", 0.0)) > 0.0: return false
	if a.get("effects", {}).has("缩壳") or a.get("effects", {}).has("卷球"): return false # 缩壳、卷球时不能出手
	if a.get("effects", {}).has("潜水") or a.get("effects", {}).has("钻地"): return false # 憋气潜着、钻在土里时不出手
	if ai.held > 0.0: return not ai.bind
	return not (ai.intent == "pounce" and ai.phase == "windup")

## 佯攻扑进时是在引对方出手，对方还没起手就先不咬；对方已在出招、或还在收势时照咬不误。
## （绕后途中进了对方攻击距离，躲不开对换，就跟它同时咬。）
static func holding_fire(ai: Dictionary, b: Dictionary, diff: Vector2) -> bool:
	if not (ai.intent == "feint" and ai.phase == "in"): return false
	return b.cooldown <= 0.3 and b.ai.strike.is_empty() and absf(angle_difference(b.heading, (-diff).angle())) < deg_to_rad(60)

## 挑招：血少先治疗，没加过的增益先加，对方没中的毒和减益先上；冲刺、伏击出手与背后空当用威力最大的招，
## 远攻时用远程招。每招要在自己的出手距离内并对准对方；都不行时返回空，这一步不出手。multiplier 为属性克制倍率。
static func choose(a: Dictionary, b: Dictionary, diff: Vector2, opts: Dictionary, basic: Dictionary, multiplier: Callable) -> Dictionary:
	# 断肢逃生：被对方夹住、缠住时自断一足脱身（这时别的招都用不了）。
	if a.ai.held > 0.0 and int(a.ai.held_by) >= 0 and shed_leg(a) != "":
		for skill in a.get("skills", []):
			if skill.get("special", "") == "escape" and a.energy >= cost(skill): return skill
	if not may_attack(a): return {}
	if b.get("effects", {}).has("隐身") or b.get("effects", {}).has("钻地"): return {} # 对手合翅隐身、钻进土里：找不到它，不出手
	var ai: Dictionary = a.ai
	var angle := absf(angle_difference(a.heading, diff.angle()))
	var aimed := angle <= deg_to_rad(50)
	var back := absf(angle_difference(b.heading, (-diff).angle())) > back_cone(a, b)
	# 静伏站定后、绝地反击挂着时，下一击用威力最大的招。
	var burst: bool = ai.phase in ["leap", "strike"] or back or a.effects.has("绝地") or (a.effects.has("静伏") and ai.held <= 0.0)
	var reach := reach_of(a, b, opts); var guard := reach_of(b, a, opts); var dist := diff.length()
	var best := {}; var best_score := -1.0
	# 没放过的招牌招：记下它要多少精力（开打头 RESERVE_UNTIL 秒给它留着）。
	var now := float(opts.get("now", 0.0))
	var used: Dictionary = a.get("used", {})
	var reserve := 0.0
	if now < RESERVE_UNTIL:
		for skill in a.get("skills", []):
			if skill.get("signature", false) and not used.has(skill.id): reserve = maxf(reserve, cost(skill))
	for skill in [basic] + a.get("skills", []):
		if skill.id != "basic" and a.energy < cost(skill): continue
		# 一场只能用几次的招（舍身螫）用完了不再选；自损的招体力不够不用；只压得住不比自己大的对手的招，对手更大就不用。
		if skill.has("uses") and int(used.get(skill.id, 0)) >= int(skill.uses): continue
		if skill.has("self_damage") and a.hp / a.stats["血量"] <= float(skill.self_damage) + 0.15: continue
		if skill.get("not_bigger", false) and size_of(b) > size_of(a) + 0.001: continue
		if reserve > 0.0 and skill.id != "basic" and not skill.get("signature", false) and a.energy - cost(skill) < reserve: continue
		if not usable(a, skill): continue
		var m := move(skill)
		var in_reach: bool = (aimed or skill.get("any_angle", false)) and dist <= reach * m.reach
		if m.ranged: in_reach = angle <= deg_to_rad(RANGED_AIM) and dist <= reach * m.reach and dist >= reach * RANGED_MIN # 远程：不用正对，被贴身用不了
		if in_reach and m.reach < 1.8 and holding_fire(ai, b, diff): in_reach = false
		if in_reach and air_shy(a, b, skill): in_reach = false # 对方飞在空中，地面近身招够不着：等它俯冲下来
		var score := -1.0
		match skill.kind:
			"heal": score = 10.0 * (1.0 - a.hp / a.stats["血量"]) if a.hp < a.stats["血量"] * 0.45 else -1.0
			"buff": score = -1.0 if a.effects.has(skill.attribute) else 4.0
			"debuff": score = 5.0 if in_reach and not b.effects.has(skill.attribute) else -1.0
			"poison": score = 6.0 if in_reach and not b.effects.has("poison") else -1.0
			"special": score = _special_score(a, b, skill, dist, reach, guard)
			_:
				if in_reach:
					var power: float = float(skill.power) + float(skill.get("ally_power", 0.0)) * float(a.get("allies", 0))
					score = (power / 30.0 + (0.0 if skill.id == "basic" else 0.1)) * float(multiplier.call(skill.element, b.element))
					if b.has("secondary_element"): score *= float(multiplier.call(skill.element, b.secondary_element))
					if burst: score *= 1.6
					if m.hold > 0.0 and ai.intent in ["press", "shove"]: score *= 1.4
					if m.reach >= 1.8 and ai.intent == "shoot": score *= 2.0
					if skill.get("always_back", false) and not back: score *= 1.3
					if skill.has("def_pierce"): score *= 1.0 + (1.0 - float(skill.def_pierce)) * 0.8
					# 附带上毒、减益：乘一点（原来固定加 1.5、1.0 分，比招本身的分还高，苦汁这种小招每局被用六七次）。
					if skill.has("on_hit_poison") and not b.effects.has("poison"): score *= RIDER
					if skill.has("on_hit_debuff") and not b.effects.has(skill.on_hit_debuff.attribute): score *= RIDER
					if skill.has("lifesteal") and a.hp < a.stats["血量"] * 0.6: score *= 1.3
		if score > 0.0: score *= _habit(a, skill, m)
		# 招牌招、专属招这一场还没用过：多想用一些；开打 MUST_AT 秒后还没放过的招牌招，能放就放。
		if score > 0.0 and (skill.get("signature", false) or skill.get("unique", false)) and not used.has(skill.id):
			score *= FRESH
			if skill.get("signature", false) and now >= MUST_AT: score += 50.0
		if score > best_score: best = skill; best_score = score
	return best

## 打法的用招习惯（招表 2026-11-10，倍率暂定）：猛攻多用攻击招，稳守多用硬化、缩壳、卷球和休息，
## 游击多用远程招和跃击、空中扑击，缠斗多用减益、中毒和夹、抱、锁一类定身招（按熟练度）。
static func _habit(a: Dictionary, skill: Dictionary, m: Dictionary) -> float:
	var out := 1.0
	var kind: String = skill.kind
	var how: String = skill.get("move", "bite")
	if kind in ["physical", "magic"] and skill.id != "basic": out *= 1.0 + 0.2 * playstyle_power(a, "assault")
	if how in ["harden", "rest"] or skill.get("special", "") in ["shell", "ball"]: out *= 1.0 + 0.5 * playstyle_power(a, "guard")
	if m.ranged or how in ["leap", "dive"]: out *= 1.0 + 0.3 * playstyle_power(a, "skirmish")
	if kind in ["debuff", "poison"] or m.hold > 0.0: out *= 1.0 + 0.3 * playstyle_power(a, "grapple")
	return out

## 特殊招什么时候用（AI，暂定）：缩壳、卷球在对方出招打过来时；静伏在对峙距离；假眼纹、毒腺、护肢在快贴身时；
## 装死偷袭一场一次、血掉到六成以下；绝地反击血低于两成；回马枪、借力不用出手。
static func _special_score(a: Dictionary, b: Dictionary, skill: Dictionary, dist: float, reach: float, guard: float) -> float:
	var special: String = skill.get("special", "")
	var key: String = SPECIAL_EFFECT.get(special, "")
	if key != "" and a.effects.has(key): return -1.0
	var ratio: float = a.hp / a.stats["血量"]
	match special:
		"shell", "ball": return 7.0 if b.has("ai") and not b.ai.strike.is_empty() and dist <= guard * 1.3 else -1.0
		"still": return 3.5 if a.ai.intent in ["stalk", "ambush"] and dist > reach * 1.6 and dist < reach * 3.0 else -1.0
		"gland": return 1.2 if dist < guard * 1.8 else -1.0 # 毒腺分泌（2026-11-13）：分比攻击招低，不再一过期就重挂（古马陆原来一局挂十来次，毒伤占了大半）
		"eyespot", "guard_limb": return 4.0 if dist < guard * 1.8 else -1.0
		"ride_wind": return 4.0 if dist < reach * 2.5 else -1.0
		"web": return 4.0 if not a.has("web") and dist < reach * 2.5 else -1.0
		"fakedeath": return 5.0 if not a.get("feigned", false) and ratio < 0.6 and dist < guard * 1.5 else -1.0
		"last_hit": return 8.0 if ratio < 0.2 else -1.0
		# 专属招二期：扁身潜行、灯笼光在快贴身时先挂上；抖足迷惑在被逼近、还有足可断时；花伪装在对峙距离；触须探路在自己被降了命中时。
		"slip", "lure": return 4.0 if dist < guard * 1.8 else -1.0
		"decoy": return 4.5 if dist < guard * 1.4 and shed_leg(a) != "" and ratio < 0.8 else -1.0
		"bloom": return 3.5 if dist > reach * 1.3 and dist < reach * 3.0 else -1.0
		"feel": return 6.0 if a.effects.has("命中") else -1.0
		# 新机制的三个：憋气在对方出招打过来时潜下去；合翅隐身在对峙距离；钻地在离得不远、还没贴身时。
		"submerge": return 7.0 if b.has("ai") and not b.ai.strike.is_empty() and dist <= guard * 1.3 else -1.0
		"hide": return 3.5 if dist > reach * 1.3 and dist < reach * 3.5 else -1.0
		"burrow": return 5.0 if dist > reach * 1.2 and dist < reach * 4.0 else -1.0
		# 留在场上的东西：粪球隔着一段距离推；狐火在不太远时放；臭气弹在对手逼近时放。场上已经有了就不再放。
		"roll_ball": return 5.0 if not a.has("shots") and dist > reach * 1.5 and dist < reach * 5.0 else -1.0
		"foxfire": return 4.5 if not a.has("shots") and dist < reach * 5.0 else -1.0
		"stink_cloud": return 4.5 if not a.has("cloud") and dist < guard * 2.2 else -1.0
	return -1.0

## 两虫身体相碰：按体重分开（角力的一方算加倍体重），重的把轻的顶退。
static func separate(a: Dictionary, b: Dictionary, opts: Dictionary) -> void:
	var pa := Vector2(a.position[0], a.position[1]); var pb := Vector2(b.position[0], b.position[1])
	var gap := pb - pa
	var least: float = opts.melee_range * 0.8 * (size_of(a) + size_of(b)) * 0.5
	if gap.length() >= least: return
	var n := gap.normalized() if gap.length() > 0.0001 else Vector2.RIGHT
	var ma := mass(a) * (2.0 if a.ai.intent == "shove" else 1.0) * (6.0 if a.ai.held > 0.0 else 1.0)
	var mb := mass(b) * (2.0 if b.ai.intent == "shove" else 1.0) * (6.0 if b.ai.held > 0.0 else 1.0)
	var overlap := least - gap.length()
	pa -= n * overlap * mb / (ma + mb); pb += n * overlap * ma / (ma + mb)
	for pair in [[a, pa], [b, pb]]:
		var p: Vector2 = pair[1]
		if p.length() > opts.radius: p = p.normalized() * opts.radius
		pair[0].position = [p.x, p.y]

## 命中后：击退（伤害占血量越多、暴击越远，按手法倍率），短暂失衡并马上重新判断；手法带定身的再把对方定住。
static func land(attacker: Dictionary, attacker_index: int, target: Dictionary, skill: Dictionary, amount: float, critical: bool, opts: Dictionary) -> void:
	attacker.ai.attacked = true
	if target.hp <= 0.0: return
	var m := move(skill)
	var p := Vector2(target.position[0], target.position[1]); var from := Vector2(attacker.position[0], attacker.position[1])
	var n := (p - from).normalized() if (p - from).length() > 0.0001 else Vector2.RIGHT
	if amount > 0.0:
		var push: float = opts.melee_range * (2.0 + 6.0 * clampf(amount / target.stats["血量"], 0.0, 0.5)) * (1.5 if critical else 1.0) * m.knock / sqrt(size_of(target))
		if target.get("effects", {}).has("贴地"): push = 0.0 # 贴地盾：贴紧地面，不会被击退
		var vel := Vector2(target.ai.vel[0], target.ai.vel[1]) + n * push
		target.ai.vel = [vel.x, vel.y]
		target.ai.stun = 0.3 if critical else 0.18
		target.ai.hit = true
		if skill.has("stun"): target.ai.stun = maxf(target.ai.stun, float(skill.stun)) # 夹摔：摔开后失衡
		if target.get("trait", "") == "glider": target.ai.stun = 0.0 # 草蛉薄翅滑翔：被击退顺势飞开，不失衡
		if skill.has("wall_stun"): target.ai["wall_stun"] = float(skill.wall_stun); target.ai["wall_t"] = 1.0 # 角推：1 秒内撞上盆壁再失衡
		if skill.get("retreat", false): # 咬了就跑：打中马上撤开
			attacker.ai.intent = "retreat"; attacker.ai.phase = ""; attacker.ai.age = 0.0; attacker.ai.len = 0.8; attacker.ai.think = 0.8
	if m.hold > 0.0:
		target.ai.held = m.hold; target.ai.held_by = attacker_index
		target.ai.held_move = skill.get("move", "bite"); target.ai.bind = m.bind
		target.ai.vel = [0.0, 0.0]
		# 夹住对方的一方顺势角力，拖着它走。
		if target.ai.held_move == "clamp":
			attacker.ai.intent = "shove"; attacker.ai.age = 0.0; attacker.ai.len = m.hold; attacker.ai.think = m.hold
