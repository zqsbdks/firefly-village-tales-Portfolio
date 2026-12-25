extends RefCounted
## 斗虫招表（用户 2026-11-09 确认的斗虫技能，2026-11-10 主管确认招表；数值暂定，用模拟对战调），见 docs/gameplay/斗虫招表.md。
## 这里只放每一招在斗盆里怎么算（给斗虫核心用的条目）和按类分的名单；逐种分招等新虫表（98 种）进 main 再做，
## 到时在 game_insect_life.gd 的招表里对上（疾风、鳞粉、吐丝改名为扇翅起风、撒鳞粉、喷丝）。
## 条目字段：kind（physical 近身/magic 远程伤害/buff/debuff/poison/heal/special）、element、power、move（手法，见 battle_tactics.gd 的 MOVES），
## 另有：time（增减益秒数）、attrs（一次加减几项）、on_hit_poison（打中让对方中毒几秒）、on_hit_debuff（打中附带减益）、
## always_back（必算背击）、def_pierce（按对方防御的几成算）、lifesteal（回复造成伤害的几成）、flip_mult（掀翻几率倍数，99 为必掀翻）、
## stun（打中后对方失衡几秒）、wall_stun（顶到盆壁再失衡几秒）、retreat（打中后后撤）、ally_power（每只同伴加的威力）、
## rush_mult（冲势倍数）、strike_scale（出招时间倍数）、self_energy（用招自己回精力）、special（特殊效果）、secret（秘传招，只能从秘传书学）。
## 2026-11-15 规则表统一：招表、按类分的名单、逐种招单都在 config/battle_rules.json 的 skills 一节（键名同这里），这里按表取。
const RuleTables = preload("rule_tables.gd")
static var T: Dictionary = RuleTables.typed(RuleTables.battle().get("skills", {}), RuleTables.battle().get("skills", {}).get("float_fields", []))
static var SKILLS: Dictionary = T.SKILLS
## 远程招（18，后 8 个是 2026-11-12 的专属招）：不用贴身、不用正对，隔一段距离就能打；耗精力多三成；被贴身就用不出来（核心按手法的 ranged 判断）。
static var RANGED: Array = T.RANGED
## 原有招改名（新虫表进来时在虫子招表里一起换）。
static var RENAMED: Dictionary = T.RENAMED
## 本类特色招（按习性分给本类里合适的种，不合习性的不给；分完不够 6 招用本系通用招补）。
static var CLASSES: Dictionary = T.CLASSES
## 同系通用招（每种 2～3 招）。
static var COMMON: Dictionary = T.COMMON
## 稀有招：本系 10 级学到；绝地反击给蛊王，王者之吼给斗虫馆第 10 段。
static var RARE: Dictionary = T.RARE
static var SECRET: Array = T.SECRET

## 类招牌招（三层方案第一层）：类别 → 招名。类别见 runtime/battle_families.gd。条目交给斗虫核心时带 signature。
static var SIGNATURE: Dictionary = T.SIGNATURE
## 招牌招放哪一条出图特效（assets/minigames/battle/fx/cls_<名>.png；另有钻地的土堆、霜粉两条）：招名 → 特效名，斗虫画面用。
static var CLASS_FX: Dictionary = T.CLASS_FX
## 专属招的出图特效（2026-11-19 补图，缺图总表五）：招名 → 特效名（assets/minigames/battle/fx/cls_u_<名>.png），画法同招牌招，放了就不再放手法特效。
static var UNIQUE_FX: Dictionary = T.get("UNIQUE_FX", {})
## 专属招（三层方案第二层）：虫名 → 招名，一种虫一个；条目交给斗虫核心时带 unique。远古虫的专属招在 game_insect_life.gd 的旧表里（exclusive），也带 unique。
## 还没有的（要新机制的、特性类的）二期补。
static var UNIQUE: Dictionary = T.UNIQUE
## 专属特性（三层方案第二层里不是招的那 14 种）：虫名 → 特性编号，怎么算见 core/battle_arena.gd 的 TRAITS。
static var TRAITS: Dictionary = T.TRAITS
## 2026-11-12 三层方案重配：按学会的先后是 基础招、区分招、类招牌招、专属招（还没做的先放区分招）、区分招或通用招、本系稀有招。
## 10 级只留最后学的四招，所以招牌招和专属招排在后面不会被挤掉。通用招（基础招、本系第二通用招、硬化、休息）一种虫最多两个；
## “休息”只留给蝼蛄、冬尺蛾、石蛾、圣甲虫、穴居马陆五种耐力型的虫。
## （以下是 2026-11-10 第一次分招时的说明，习性上的取舍照旧）
## 逐种分招（2026-11-10，按招表第五节和主管意见，开发定）：按学会的先后排，第 6 招是本系 10 级的稀有招（等级 1、3、5、7、9、10 各学一招）。
## 本类特色招只给合习性的：苦汁只给瓢虫；假眼纹只给翅上有眼斑的凤蝶、蛱蝶、灰蝶和大蚕蛾；织网只给结网的络新妇、金蛛；
## 盲蛛不吐丝、不上毒，会装死、断足；蝇虎不结网；鼠妇、三叶虫会卷球，不分泌毒液（古马陆是马陆，两样都会）；拟态的虫学原来那一类的招（中华剑角蝗学直翅招、蟪蛄学蝉招）；
## 蝽类（田鳖、红娘华、水黾、仰泳蝽、赤条蝽）都是刺吸口器，学刺吸；跳的虫学跃击。没有对应的虫：喷热液（屁步甲）、撒毒毛（毒蛾）、毒腺分泌（马陆）。
## 分完不够 6 招的用本系通用招和休息、撞击补，蠼螋、蜉蝣、草蛉没有合适的特色招，只有 5 招。远古虫另有专属招（不占这里的名额）。
## 2026-11-11 换成第三版名单 100 种（虫子会话）：同一种虫改名照搬原来那条；新加的虫照长相、习性最近的旧虫套用（开发定·暂定，斗虫会话可再调；套来的旧虫属性不同的，第 6 招换成本系秘传招），对照见 reports/insect_audit_20261111/第三版名单换进游戏方案.md。
static var SPECIES: Dictionary = T.SPECIES

## 2026-11-12 重配以前的招表：只用来认旧存档里写好的招（读档校验不拒），游戏里不再按它学招。
## 旧招怎么换成新招见 game_insect_life.gd 的 current_skills。
static var PRIOR_SPECIES: Dictionary = T.PRIOR_SPECIES
## 不在本种招表里、另外得来的招（绝地反击给蛊王，王者之吼给斗虫馆第 10 段）：招表重算时留着。
static var GRANTED: Array = T.GRANTED

## 给斗虫核心的条目（带 id；没写 policy 的减益、增益补上 refresh）。
static func entry(name: String) -> Dictionary:
	if not SKILLS.has(name): return {}
	var out: Dictionary = SKILLS[name].duplicate(true)
	out["id"] = name
	if out.kind in ["buff", "debuff", "poison"] and not out.has("policy"): out["policy"] = "refresh"
	if name in SIGNATURE.values(): out["signature"] = true
	if name in UNIQUE.values(): out["unique"] = true
	return out
