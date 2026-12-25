extends RefCounted
## Deterministic, render-free two-insect arena. Positions are simulation units.
signal finished(result: Dictionary)
const STEP := 0.01
const ATTRS := ["血量", "攻击", "防御", "耐久", "速度", "敏捷"]
const ELEMENTS := ["甲", "刃", "翅", "毒"]
const Tactics = preload("battle_tactics.gd")
## 习性被动（用户 2026-11-09 改定，取代档案原来的 23 种被动表）：效果与默认参数见 battle_tactics.gd 的 PASSIVE_DEFAULTS，
## 虫种挑哪种、带什么参数见 runtime/battle_passive_adapter.gd。只有带会掷几率的被动时才多掷随机数，别的对局随机数顺序不变。
const PASSIVES := ["none", "hard_shell", "play_dead", "scales", "crystal_armor", "grit", "venom", "scythe", "horn_toss", "jaw_lock",
	"colony", "song", "flash", "frenzy", "bounce", "flight", "ambush", "spines", "vigor", "cold_resist", "ancient_power", "golden_molt"]
const ENTRY := {"song": "攻击", "flash": "命中"} ## 开场削弱对手的哪一项
## 战况统计（只记录、不影响结算）：每一步在核心里累计，加速、跳过、正常播放得到同一份，战后说明据此生成。
const TALLY_KEYS := ["dealt", "hits", "attacks", "whiffs", "blinded", "evaded", "crits", "crit_bonus", "backs", "back_bonus",
	"adv_hits", "adv_bonus", "weak_hits", "rush_hits", "flips", "flip_bonus", "size_flips", "severs", "holds", "poison",
	"heal", "reflect", "prevented", "passive_bonus", "venom", "skill_hits", "magic_dealt", "tired_time"]
const MAX_MOMENTS := 12
## 精力与疲劳（用户 2026-11-09 改定：普通攻击也耗少量精力，精力见底进入疲劳，出手变慢、伤害降低；数值开发定）。
## 精力上限 20 + 耐久 × 0.8、每秒回 1.5 + 耐久 × 0.02 照原件；冲刺、闪避耗的精力在战术 AI 里扣。
const BASIC_COST := 4.0 ## 普通攻击耗 4 点（原来回 4 点）
const TIRED_AT := 0.2 ## 精力低于上限两成进入疲劳
const RESTED_AT := 0.5 ## 回到五成才缓过来
const TIRED_PACE := 1.35 ## 疲劳时出手间隔 ×1.35
const TIRED_HIT := 0.8 ## 疲劳时造成的伤害 ×0.8
const TIRED_SPEED := 0.85 ## 疲劳时速度 ×0.85
## 引草（用户 2026-11-09 确认的对战流程：照斗蟋蟀用草撩虫，每一对 2 次；数值开发定）：开打前用提斗志（前 10 秒出手间隔 ×(1−0.3×k)），
## 被掀翻时用立刻翻身，累了用回一截精力（上限的 25%＋35%×k）。k = 0.5 + 0.5 × 好感/100（好感越高越管用，0.5～1）。
## 特殊招（招表 2026-11-10 主管确认，数值暂定）：缩壳、卷球、静伏、假眼纹、织网、装死偷袭、断肢逃生、毒腺分泌/毒血、绝地反击、
## 护肢、乘风，以及学会后一直生效的回马枪（一场 3 次）、借力（一场 2 次）。
const SPECIALS := ["shell", "ball", "still", "eyespot", "web", "fakedeath", "escape", "gland", "last_hit", "guard_limb", "ride_wind", "counter_turn", "counter_flip",
	# 2026-11-12 专属招二期：slip 扁身潜行、lure 灯笼光、decoy 抖足迷惑、bloom 花伪装、feel 触须探路是用出去挂在身上的；
	# click_up 叩弹、right_self 尾剑撑翻、bite_back 大颚回咬、spring 弹尾是不用出手、条件到了自己触发的（次数看招的 uses）。
	"slip", "lure", "decoy", "bloom", "feel", "click_up", "right_self", "bite_back", "spring",
	# 新机制：submerge 憋气（短时近身打不着）、hide 合翅隐身（对手找不到它）、burrow 钻地（钻进土里再从对手脚下拱出）。
	"submerge", "hide", "burrow",
	# 留在场上的东西：roll_ball 推粪球（直着滚的球）、foxfire 狐火（三团晃着飘向对手的火）、stink_cloud 臭气弹（地上一团臭气）。
	"roll_ball", "foxfire", "stink_cloud"]
const WEB_SLOW := 0.64 ## 织网：踩进来速度降两级
const WEB_TIME := 3.0
const COUNTER_TURNS := 3
## 专属特性（2026-11-12 三层方案第二层，不是招，天生带着；哪种虫带哪个见 runtime/battle_skills.gd 的 TRAITS，数值暂定）：
## spiny 满身刺、hardy 耐寒、slender 细身穿梭、mayfly 朝生暮死、thorn_mimic 拟刺、skater 点水、water_dish 河童水盘、swarm_flight 群飞、
## feelers 长须感应、glider 薄翅滑翔、leg_drop 长腿断足、slippery 滑鳞、ice_relic 耐寒活化石（场地参数 cold 为真时才生效）、many_legs 十五对足。
const TRAITS := ["spiny", "hardy", "slender", "mayfly", "thorn_mimic", "skater", "water_dish", "swarm_flight", "feelers", "glider", "leg_drop", "slippery", "ice_relic", "many_legs"]
const COUNTER_FLIPS := 2
const GRASS := ["rally", "flip", "rest"]
const GRASS_PER_PAIR := 2
const RALLY_TIME := 10.0
var _actors: Array = []
var _tally: Array = []
var _moments: Array = []
var _opening: Array = []
var _leader := -1
var _queued: Array = [] ## 两步之间玩家做的事（引草、换打法）报的事件，下一步一起发出
var _options: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _ticks := 0
var _accum := 0.0
var _ready := false
var _result: Dictionary = {}
var _claimed := false
var _calm := 0.0 ## 距上一次造成伤害的秒数，战术 AI 用来打破僵持

static func _number(v: Variant, lo: float, hi: float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and v >= lo and v <= hi

static func validate_actor(a: Variant) -> String:
	if not a is Dictionary: return "actor_not_dictionary"
	if not a.get("id") is String or a.id.strip_edges().is_empty() or a.id.length() > 128: return "invalid_id"
	if a.id == "draw": return "reserved_actor_id"
	if not a.get("element") in ELEMENTS: return "invalid_element"
	if a.has("secondary_element") and (not a.secondary_element in ELEMENTS or a.secondary_element == a.element): return "invalid_secondary_element"
	if not a.get("stats") is Dictionary: return "invalid_stats"
	for attr in ATTRS:
		if not _number(a.stats.get(attr), 1 if attr in ["血量", "防御"] else 0, 100000): return "invalid_stat_" + attr
	if not _number(a.get("affection", 0), 0, 1000): return "invalid_affection"
	if not a.get("passive", "none") in PASSIVES: return "unsupported_passive"
	if not Tactics.FLIGHT.tiers.has(a.get("flight_tier","full")): return "invalid_flight_tier"
	if a.has("style") and not a.style in Tactics.STYLES: return "invalid_style"
	if a.has("temper") and not Tactics.valid_temper(a.temper): return "invalid_temper"
	if a.has("family") and not Tactics.FAMILIES.has(a.family): return "invalid_family"
	if a.has("trait") and not a.trait in TRAITS: return "invalid_trait"
	if a.has("body") and not Tactics.valid_body(a.body, a.get("fusion_demo", false) == true): return "invalid_body"
	if a.has("size") and not _number(a.size, 0.4, 2.0): return "invalid_size"
	if a.has("injuries") and not Tactics.valid_injuries(a.injuries, Tactics.body_of(a)): return "invalid_injuries"
	if a.has("allies") and (not _number(a.allies, 0, 12) or int(a.allies) != a.allies): return "invalid_allies"
	for key in ["passive_p", "passive_t"]:
		if a.has(key) and not _number(a[key], 0, 10): return "invalid_" + key
	if a.has("tactic") and not Tactics.valid_playstyle(a.tactic): return "invalid_tactic"
	if a.has("hp_ratio") and not _number(a.hp_ratio, 0.0001, 1.0): return "invalid_hp_ratio"
	if a.has("auto_grass") and not a.auto_grass is bool: return "invalid_auto_grass"
	if a.has("no_grass") and not a.no_grass is bool: return "invalid_no_grass"
	if not a.get("skills", []) is Array or a.get("skills", []).size() > 4: return "invalid_skills"
	var ids := {}
	for skill in a.get("skills", []):
		if not skill is Dictionary: return "invalid_skill"
		if not skill.get("requires_flight", false) is bool: return "invalid_flight_requirement"
		if skill.has("flight_cost"): return "unexpected_flight_cost"
		if not skill.get("id") is String or skill.id.is_empty() or skill.id == "basic" or ids.has(skill.id): return "invalid_skill_id"
		ids[skill.id] = true
		if skill.has("move") and not skill.move in Tactics.MOVES: return "invalid_skill_move"
		if not skill.get("kind") in ["physical", "magic", "poison", "heal", "buff", "debuff", "special"]: return "unsupported_skill_kind"
		if skill.has("time") and not _number(skill.time, STEP, 60): return "invalid_skill_time"
		if skill.kind == "special":
			if not skill.get("special") in SPECIALS: return "invalid_special"
		elif skill.kind in ["physical", "magic"]:
			if not skill.get("element") in ELEMENTS + ["neutral"]: return "invalid_skill_element"
			if not _number(skill.get("power"), 1, 1000): return "invalid_skill_power"
		elif skill.kind == "heal":
			if not _number(skill.get("amount"), 0.001, 100000): return "invalid_heal"
		else:
			if not skill.get("policy") in ["refresh", "replace"]: return "explicit_status_policy_required"
			if skill.kind == "poison":
				if not _number(skill.get("duration"), STEP, 60): return "explicit_poison_duration_required"
			else:
				var hit_ok: bool = skill.kind == "debuff" and skill.get("attribute") in ["命中", "精力"] # 撒鳞粉、闪光、刨土扬沙降对方命中
				if not hit_ok and (not skill.get("attribute") in ATTRS or skill.attribute == "血量"): return "invalid_modifier_attribute"
				for key in skill.get("attrs", []):
					if not key in ATTRS or key == "血量": return "invalid_modifier_attribute"
				if not _number(skill.get("multiplier"), 0.1, 3.0): return "invalid_modifier_multiplier"
				if skill.kind == "buff" and skill.multiplier < 1: return "invalid_buff"
				if skill.kind == "debuff" and skill.multiplier > 1: return "invalid_debuff"
	return ""

static func validate_options(o: Variant) -> String:
	if not o is Dictionary: return "options_not_dictionary"
	for key in ["radius", "melee_range", "move_scale", "turn_scale"]:
		if not _number(o.get(key), 0.0001, 100): return "invalid_option_" + key
	if o.melee_range >= o.radius * 2: return "invalid_melee_range"
	if o.has("hp_scale") and not _number(o.hp_scale, 0.1, 100): return "invalid_option_hp_scale"
	if o.has("ratio_curve") and not _number(o.ratio_curve, 0.2, 1.0): return "invalid_option_ratio_curve"
	if o.has("pace_open") and not _number(o.pace_open, 0.2, 1.0): return "invalid_option_pace_open"
	if o.has("pace_open_for") and not _number(o.pace_open_for, 0.0, 30.0): return "invalid_option_pace_open_for"
	if o.has("pace_late_from") and not _number(o.pace_late_from, 0.0, 200.0): return "invalid_option_pace_late_from"
	if o.has("pace_late_rate") and not _number(o.pace_late_rate, 0.0, 1.0): return "invalid_option_pace_late_rate"
	if o.has("cold") and not o.cold is bool: return "invalid_option_cold"
	if o.has("pace_special_floor") and not _number(o.pace_special_floor, 0.0, 1.0): return "invalid_option_pace_special_floor"
	if o.has("pace_min_ko") and not _number(o.pace_min_ko, 0.0, 120.0): return "invalid_option_pace_min_ko"
	if o.has("pace_entry_scale") and not _number(o.pace_entry_scale, 1.0, 5.0): return "invalid_option_pace_entry_scale"
	if o.has("time_limit") and not _number(o.time_limit, 10.0, 300.0): return "invalid_option_time_limit"
	if o.has("pace_damage") and not _number(o.pace_damage, 0.1, 2.0): return "invalid_option_pace_damage"
	if o.has("pace_tempo") and not _number(o.pace_tempo, 0.5, 3.0): return "invalid_option_pace_tempo"
	if o.has("pace_brink_hp") and not _number(o.pace_brink_hp, 0.0, 1.0): return "invalid_option_pace_brink_hp"
	if o.has("pace_brink") and not _number(o.pace_brink, 0.3, 1.0): return "invalid_option_pace_brink"
	if o.has("ai") and not o.ai in ["direct", "tactics"]: return "invalid_option_ai"
	if o.has("same_size_scale") and not _number(o.same_size_scale, 0.4, 2.0): return "invalid_option_same_size_scale"
	for side in ["left", "right"]:
		var p = o.get(side + "_position")
		if not p is Array or p.size() != 2 or not _number(p[0], -100, 100) or not _number(p[1], -100, 100): return "invalid_position"
		if Vector2(p[0], p[1]).length() > o.radius: return "outside_arena"
		if not _number(o.get(side + "_heading"), -TAU, TAU): return "invalid_heading"
	return ""

func configure(left: Variant, right: Variant, options: Variant, seed_value: int = 1) -> Dictionary:
	if _ready: return {"ok": false, "error": "arena_single_use"}
	for actor in [left, right]:
		var error := validate_actor(actor)
		if error != "": return {"ok": false, "error": error}
	if left.id == right.id: return {"ok": false, "error": "duplicate_actor_id"}
	var error := validate_options(options)
	if error != "": return {"ok": false, "error": error}
	for actor in [left, right]:
		for skill in actor.get("skills", []):
			if skill.kind == "heal" and (not options.get("healing_resolution", "") is String or options.get("healing_resolution", "") != "net"): return {"ok": false, "error": "explicit_net_healing_resolution_required"}
	_options = options.duplicate(true)
	_rng.seed = seed_value
	for side in ["left", "right"]:
		var source: Dictionary = left if side == "left" else right
		var actor := source.duplicate(true)
		var flight := Tactics.flight_rules(actor)
		for skill in actor.get("skills", []).duplicate():
			if not skill.get("requires_flight", false): continue
			if flight.skill_cost == 0: actor.skills.erase(skill)
			elif flight.skill_cost != 1: skill.flight_cost = flight.skill_cost
		actor.stats = actor.stats.duplicate(true)
		if actor.get("passive", "none") == "ancient_power":
			for attr in ATTRS: actor.stats[attr] *= 1.08
		actor.hp = float(actor.stats["血量"]) * float(actor.get("hp_ratio", 1.0)) # 对战流程：上一对留下的血（体力不回满）
		actor["grass_left"] = 0 if actor.get("no_grass", false) else GRASS_PER_PAIR; actor["switched"] = false # 熔心台：不能引草
		actor.energy = 20.0 + actor.stats["耐久"] * 0.8
		# 斗虫视距（用户 2026-11-01 定同体型都按大型；2026-11-09 改成通用规则）：两只里大的那只按 same_size_scale（大型 1.25）的尺度，
		# 小的乘同一个倍数（0.75 对 1 → 0.94 对 1.25；一样大就都是 1.25），大小差别还看得出来，画面也不会小得看不清。
		# 双方乘同一个倍数，打和显示都按这个尺度，大小对比不变。
		if options.has("same_size_scale"):
			var big := maxf(Tactics.size_of(left), Tactics.size_of(right))
			actor.size = Tactics.size_of(actor) * float(options.same_size_scale) / big
		actor.position = options[side + "_position"].duplicate()
		actor.heading = float(options[side + "_heading"])
		actor.cooldown = 0.0
		actor.skill_cursor = 0
		actor.attacks = 0
		actor.effects = {}
		if _options.get("ai", "direct") == "tactics": actor.ai = Tactics.fresh(actor, _rng)
		_actors.append(actor)
		var tally := {"passives": {}}
		for key in TALLY_KEYS: tally[key] = 0.0
		_tally.append(tally)
	# 出场被动：鸣唱、荧光、炫光开场就削弱对手（第一步的事件里报出来）。
	for i in 2:
		var p: String = _actors[i].get("passive", "none")
		if ENTRY.has(p):
			_actors[1 - i].effects[ENTRY[p]] = {"remaining": Tactics.passive_arg(_actors[i], "t") * _open_scale(), "multiplier": Tactics.passive_arg(_actors[i], "p")}
			_opening.append(_trigger(i, 1 - i, p)); _note_passive(i, p)
	_ready = true
	return {"ok": true}

static func interval(agility: float) -> float:
	return clampf(2.4 * 60.0 / (60.0 + agility), 0.35, 2.4)

static func element_multiplier(attack_element: String, defense_element: String) -> float:
	var ring := {"甲": "刃", "刃": "翅", "翅": "毒", "毒": "甲"}
	if ring.get(attack_element, "") == defense_element: return 1.5
	if ring.get(defense_element, "") == attack_element: return 0.67
	return 1.0

static func defense_multiplier(attack_element: String, defender: Dictionary) -> float:
	var first := element_multiplier(attack_element, str(defender.get("element", "")))
	if defender.has("secondary_element"):
		return first * element_multiplier(attack_element, defender.secondary_element)
	return first

## 对局节奏（场地参数，不设就是 1 倍）：开头 pace_open_for 秒里直接伤害从 pace_open 倍匀速升到 1 倍（先试探），
## 过了 pace_late_from 秒每秒再加 pace_late_rate（越打越急）。双方同乘，不改谁强谁弱，只把太快和太慢的局往中间收。
## 招牌招、专属招（招条目带 signature、unique）不吃满开头的打折，最低按 pace_special_floor 倍算（主管 2026-11-12：免得特写时伤害只有三四成）。
func _pace(skill: Dictionary = {}) -> float:
	var t := _ticks * STEP
	var m := 1.0
	var open_for := float(_options.get("pace_open_for", 0.0))
	if open_for > 0.0 and t < open_for:
		m = lerpf(float(_options.get("pace_open", 1.0)), 1.0, t / open_for)
		if skill.get("signature", false) or skill.get("unique", false): m = maxf(m, float(_options.get("pace_special_floor", 0.0)))
	var late_from := float(_options.get("pace_late_from", 0.0))
	if late_from > 0.0 and t > late_from: m *= 1.0 + float(_options.get("pace_late_rate", 0.0)) * (t - late_from)
	return m * float(_options.get("pace_damage", 1.0))

## 按时间掉血、回血的效果（中毒、满身刺、朝生暮死、河童水盘）的节奏倍率（2026-11-13 数值会话发现几种虫偏得厉害：对局拉长、
## 直接伤害降到 0.42 倍以后，这些按“每秒几成体力”算的没跟着缩，一场越长影响越大——古马陆的毒腺一局毒伤两百多、蜉蝣白掉一半血）。
func _over_time() -> float:
	return float(_options.get("pace_damage", 1.0))

## 开场类效果（鸣唱、荧光压对手、耐寒、朝生暮死的开场加成）的时长倍数。原来按 10 秒试探期、一场十几秒定的，对局拉长后跟着放大。
## 2026-11-16 试探期从 25 秒缩到 10 秒，这几样的时长不跟着缩（一场还是一分钟、出手间隔还是 ×1.6，缩回 8 秒只够对手出两三下）：
## 场地参数 pace_entry_scale 单独给倍数；没给时照旧按试探期长短算。
func _open_scale() -> float:
	if _options.has("pace_entry_scale"): return float(_options.pace_entry_scale)
	return maxf(1.0, float(_options.get("pace_open_for", 10.0)) / 10.0)

## 出手间隔的节奏倍率（场地参数 pace_tempo；2026-11-12 用户：一场太快，BGM 还没听到就打完了，要拉长到平均 45 秒左右、过程有来回）：
## 出手间隔整体拉长，中间留出走位、拉开、远程试探、回精力的时间；体力低于 pace_brink_hp 时再乘 pace_brink（残血时出手更急）。
## 双方同一规则，不改谁强谁弱。
func _tempo(a: Dictionary) -> float:
	var m := float(_options.get("pace_tempo", 1.0))
	if a.hp < float(a.stats["血量"]) * float(_options.get("pace_brink_hp", 0.0)): m *= float(_options.get("pace_brink", 1.0))
	return m

## curve：攻防比的指数（场地参数 ratio_curve，主管 2026-11-11 定，暂定）。1 是原件的公式；小于 1 时把攻防比往 1 压，
## 攻高防低不至于两三下打死、攻低防高不至于打不动。原件公式的其余部分不动。
static func damage(attacker: Dictionary, defender: Dictionary, skill: Dictionary, back: bool, critical: bool, scale: float = 1.0, curve: float = 1.0) -> float:
	var magic: bool = skill.kind == "magic"
	var attack: float = attacker.stats["攻击"]
	var defense: float = defender.stats["防御"]
	if curve != 1.0 and attack > 0.0 and defense > 0.0: attack = defense * pow(attack / defense, curve)
	# scale: the optional hp_scale option, applied first so passive multipliers stay exact.
	var power: float = float(skill.power) + float(skill.get("ally_power", 0.0)) * float(attacker.get("allies", 0)) # 群咬：每只同伴 +10 威力
	var value: float = (power * attack / defense * 0.12 + 1.0) * scale
	value *= defense_multiplier(skill.element, defender)
	if skill.element == attacker.element or skill.element == attacker.get("secondary_element"): value *= 1.25
	if back: value *= 1.3
	if critical: value *= 1.5
	if attacker.get("passive", "none") == "colony": value *= 1.0 + Tactics.passive_arg(attacker, "p") * float(attacker.get("allies", 0))
	value *= guard_of(defender, skill, back)
	return value

## 守方被动对这一下的减伤倍率：硬壳减物理，晶甲减全部（back 参数留给以后的部位规则，现在不影响）。
static func guard_of(defender: Dictionary, skill: Dictionary, _back: bool = false) -> float:
	match defender.get("passive", "none"):
		"hard_shell": return 1.0 if skill.kind == "magic" else 1.0 - Tactics.passive_arg(defender, "p")
		"crystal_armor": return 1.0 - Tactics.passive_arg(defender, "p")
	return 1.0

func advance(delta: float) -> Dictionary:
	if not _ready: return {"ok": false, "error": "not_configured"}
	if not _number(delta, 0, 60): return {"ok": false, "error": "invalid_delta"}
	if not _result.is_empty(): return {"ok": true, "events": [], "result": _result.duplicate(true)}
	_accum += delta
	var events: Array = []
	while _accum + 0.000000001 >= STEP and _result.is_empty():
		_accum = maxf(0, _accum - STEP)
		events.append_array(_tick())
	return {"ok": true, "events": events, "result": _result.duplicate(true)}

func _pos(actor: Dictionary) -> Vector2:
	return Vector2(actor.position[0], actor.position[1])

## 血脉压制（用户 2026-11-02，5% 开发定（用户 2026-11-09 授权））：远古虫（带远古之力）和非远古虫对打时，对手的攻击和速度降低。
const BLOODLINE = 0.95
func _effective(actor: Dictionary) -> Dictionary:
	var a := actor.duplicate(true)
	if a.get("passive", "none") != "ancient_power":
		for other in _actors:
			if other.id != a.id and other.get("passive", "none") == "ancient_power":
				a.stats["攻击"] *= BLOODLINE; a.stats["速度"] *= BLOODLINE
	for key in a.effects:
		if key in ATTRS: a.stats[key] *= a.effects[key].multiplier # 只有六项属性改数值；中毒、命中、斗志和特殊招效果另算
	if a.effects.has("卷球"): a.stats["防御"] *= 2.0 # 卷球：防御 ×2
	if a.has("injuries"): Tactics.injured_stats(a, a.stats)
	# 专属特性里改属性的几个。
	var clock: float = float(_options.get("now", 0.0))
	match str(a.get("trait", "")):
		"hardy":
			if clock < 8.0 * _open_scale(): a.stats["速度"] *= 1.2 # 耐寒：开场前 8 秒速度 +20%（跟着试探期放大）
		"mayfly":
			if clock < 10.0 * _open_scale(): # 朝生暮死：开场 10 秒攻击和速度 +30%（跟着试探期放大）
				a.stats["攻击"] *= 1.3; a.stats["速度"] *= 1.3
		"swarm_flight": a.stats["速度"] *= 1.0 + 0.3 * clampf(1.0 - a.hp / a.stats["血量"], 0.0, 1.0) # 群飞：体力越低越快
		"ice_relic":
			if _options.get("cold", false): # 耐寒活化石：冷天里五项各 +10%
				for attr in ["攻击", "防御", "耐久", "速度", "敏捷"]: a.stats[attr] *= 1.1
	if a.get("tired", false): a.stats["速度"] *= TIRED_SPEED
	for other in _actors:
		if other.id != a.id and _ready: a.stats["速度"] *= 1.0 - 0.2 * _clinch(a, other) # 被缠住跑不开
	match a.get("passive", "none"):
		"grit": if a.hp < a.stats["血量"] * 0.3: a.stats["防御"] *= 1.0 + Tactics.passive_arg(a, "p") # 坚忍：体力低于三成防御 +p
		"frenzy": if a.hp < a.stats["血量"] * 0.5: a.stats["敏捷"] *= 1.0 + Tactics.passive_arg(a, "p") # 狂暴：体力低于一半敏捷 +p
	return a

## 被动触发的提示事件：没有 attacker，不算一次出手；owner 是带被动的一方，target 是受影响的一方。
static func _trigger(owner: int, target: int, passive: String) -> Dictionary:
	return {"owner": owner, "target": target, "passive_trigger": passive}

func _note(side: int, key: String, amount: float = 1.0) -> void:
	_tally[side][key] = float(_tally[side][key]) + amount

func _note_passive(side: int, passive: String) -> void:
	_tally[side].passives[passive] = int(_tally[side].passives.get(passive, 0)) + 1

func _moment(side: int, kind: String, detail: String = "") -> void:
	if _moments.size() >= MAX_MOMENTS: return
	_moments.append({"t": snappedf(_ticks * STEP, 0.01), "side": side, "kind": kind, "detail": detail})

## 这一下为什么没打中（只有带相关效果或被动时才多掷随机数）：命中降低打偏、对方装死或飞起来了、鳞粉打偏、弹跳闪开。
func _evasion(a: Dictionary, b: Dictionary, skill: Dictionary) -> String:
	if b.effects.has("钻地"): return "burrowed" # 钻进土里：什么招都打不着
	if Tactics.melee(skill) and b.effects.has("潜水"): return "submerged" # 憋气潜下去：近身招打不着
	if skill.get("sure", false): return "" # 晶尾刺：这一下必中
	if a.effects.has("探路"): # 触须探路：这一下不受降命中影响，对方也闪不开
		a.effects.erase("探路")
		return ""
	if a.effects.has("命中") and _rng.randf() >= float(a.effects["命中"].multiplier): return "blind"
	# 臭气弹：站在对方留下的臭气里出手，四分之一打不准（只有场上有臭气团时才多掷一次随机数）。
	if b.has("cloud") and Vector2(b.cloud.pos[0], b.cloud.pos[1]).distance_to(_pos(a)) <= float(b.cloud.r) and _rng.randf() < 0.25: return "blind"
	var melee := Tactics.melee(skill)
	if b.has("ai") and float(b.ai.get("playing_dead", 0.0)) > 0.0: return "play_dead"
	if melee and b.effects.has("假眼纹"): # 假眼纹：下一次被近身攻击必定落空
		b.effects.erase("假眼纹")
		return "eyespot"
	if melee and b.effects.has("潜行"): # 扁身潜行：下一次被近身攻击闪开（闪开后绕到对方侧面，在出手结算里做）
		b.effects.erase("潜行")
		return "slip"
	if melee and b.effects.has("诱光"): # 灯笼光：引对手冲过来再侧闪，对手扑空失衡
		b.effects.erase("诱光")
		return "lure"
	if melee and b.effects.has("迷足"): return "decoy" # 抖足迷惑：这几秒近身招都打在抽动的断腿上
	if melee and b.has("ai") and float(b.ai.get("airborne", 0.0)) > 0.0: return "flight"
	# 常态飞行的虫飞在空中：跳的、扑的、够得远的招照常打中，地面虫别的近身招够不着。
	if melee and Tactics.air_shy(a, b, skill): return "cruise"
	if b.effects.has("闪避") and _rng.randf() < float(b.effects["闪避"].multiplier): return "twig" # 化枝：装成树枝，几成闪开
	match str(b.get("trait", "")): # 专属特性里闪开攻击的几个（只有带这个特性的虫才多掷一次随机数）
		"slender":
			if _rng.randf() < 0.12: return "slender" # 细身穿梭
		"many_legs":
			if _rng.randf() < 0.15: return "many_legs" # 十五对足
		"feelers": # 长须感应：背后来的攻击三成闪开
			if absf(angle_difference(b.heading, (_pos(a) - _pos(b)).angle())) > PI * 0.6 and _rng.randf() < 0.3: return "feelers"
	match b.get("passive", "none"):
		"scales": if melee and _rng.randf() < Tactics.passive_arg(b, "p"): return "scales"
		"bounce": if _rng.randf() < Tactics.passive_arg(b, "p"): return "bounce"
	return ""

## 被缠斗的虫缠住的程度（对方练过缠斗、贴在出手距离 1.3 倍以内时为它的熟练度，否则 0）。
func _clinch(a: Dictionary, b: Dictionary) -> float:
	var clinch := Tactics.playstyle_power(b, "grapple")
	if clinch <= 0.0 or not b.has("position") or not a.has("position"): return 0.0
	if _pos(a).distance_to(_pos(b)) >= Tactics.reach_of(b, a, _options) * 1.3: return 0.0
	return clinch * (1.0 - 0.5 * Tactics.playstyle_power(a, "assault")) # 猛攻打得凶，缠不太住

func _cost(skill: Dictionary) -> float:
	return Tactics.cost(skill)

func _tick() -> Array:
	var events: Array = []
	_options["now"] = _ticks * STEP # 对局时间（电脑选招用）
	if _ticks == 0: events.append_array(_opening)
	# 自动引草（对手一直自动；我方跳过时自动）：开打前提斗志，被掀翻立刻翻身，累了回精力。
	for i in 2:
		if _actors[i].get("auto_grass", false): _auto_grass(i)
	events.append_array(_queued); _queued.clear()
	for i in 2: _web_step(i, events)
	var deltas := [0.0, 0.0]
	var previous := [_effective(_actors[0]), _effective(_actors[1])]
	for i in range(2):
		var a: Dictionary = _actors[i]
		var effective: Dictionary = previous[i]
		var b: Dictionary = previous[1-i]
		if a.effects.has("poison"):
			var elapsed: float = minf(STEP, a.effects.poison.remaining)
			var sting: float = a.stats["血量"] / 24.0 * elapsed * (1.0 - Tactics.passive_arg(a, "p") if a.get("passive", "none") == "cold_resist" else 1.0) * _pace({"unique": true}) # 耐寒；乘节奏倍率（2026-11-13）
			deltas[i] -= sting
			_note(1 - i, "poison", sting)
		var regen: float = (1.5 + effective.stats["耐久"] * 0.02) * (1.0 + Tactics.passive_arg(a, "p") if a.get("passive", "none") == "vigor" else 1.0) # 耐力
		# 缠斗：被练过缠斗的虫贴身缠住时，精力恢复 −60%、每秒再耗 1.5 点（按熟练度；打法，开发定）。
		var clinch := _clinch(a, b)
		if clinch > 0.0: regen = regen * (1.0 - 0.6 * clinch) - 1.5 * clinch
		a.energy = clampf(a.energy + regen * STEP, 0.0, 20.0 + effective.stats["耐久"] * 0.8)
		if a.effects.has("精力"): a.energy = maxf(0.0, a.energy - float(a.effects["精力"].get("rate", 2.0)) * STEP) # 腐气、织机声：精力往下掉
		# 锁颚：被夹着的时候每 0.4 秒再伤一下，松开就停。
		if a.has("grip_tick"):
			var tick: Dictionary = a.grip_tick
			if not a.has("ai") or float(a.ai.held) <= 0.0 or int(a.ai.held_by) != int(tick.by): a.erase("grip_tick")
			else:
				tick.t = float(tick.t) - STEP
				if float(tick.t) <= 0.0:
					tick.t = float(tick.every)
					var biter: Dictionary = _actors[int(tick.by)]
					var nip2: float = damage(_effective(biter), _effective(a), {"kind": "physical", "element": str(biter.element), "power": float(tick.power)}, false, false, float(_options.get("hp_scale", 1.0)), float(_options.get("ratio_curve", 1.0))) * _pace({"unique": true})
					deltas[i] -= nip2; _note(int(tick.by), "dealt", nip2)
		# 专属特性里按时间走的几个。
		match str(a.get("trait", "")):
			"mayfly":
				if float(_options.get("now", 0.0)) >= 10.0 * _open_scale(): deltas[i] -= a.stats["血量"] * 0.01 * _over_time() * STEP # 朝生暮死：开场过后每秒掉 1% 体力（乘节奏倍率）
			"water_dish":
				if a.hp < a.stats["血量"] * 0.5: deltas[i] += a.stats["血量"] * 0.01 * _over_time() * STEP # 河童水盘：体力低于一半每秒回 1%（乘节奏倍率）
			"spiny": # 满身刺：被抱住、夹住时，抓着它的对手每 0.5 秒被扎一下（对手最大体力的 2%）
				if a.has("ai") and float(a.ai.held) > 0.0 and int(a.ai.held_by) == 1 - i:
					a["prick"] = float(a.get("prick", 0.0)) + STEP
					if float(a.prick) >= 0.5:
						a["prick"] = 0.0; deltas[1 - i] -= _actors[1 - i].stats["血量"] * 0.02 * _pace({"unique": true})
		a.cooldown = maxf(0, a.cooldown - STEP)
		if a.has("ai"):
			Tactics.step(a, effective, b, _options, _rng, {"calm": _calm, "my_interval": interval(effective.stats["敏捷"]), "their_interval": interval(b.stats["敏捷"])})
			continue
		var p := _pos(a)
		var other := _pos(b)
		var target := other
		if effective.stats["速度"] > b.stats["速度"] * 1.15:
			target = other - Vector2.from_angle(b.heading) * _options.melee_range * 0.8
		var desired := (other-p).angle()
		if (other-p).length() > _options.melee_range * 0.8: desired = (target-p).angle()
		a.heading = rotate_toward(a.heading, desired, effective.stats["速度"] * _options.turn_scale * STEP)
		if p.distance_to(target) > _options.melee_range * 0.65:
			p += Vector2.from_angle(a.heading) * minf(effective.stats["速度"] * _options.move_scale * STEP, p.distance_to(target))
		if p.length() > _options.radius: p = p.normalized() * _options.radius
		a.position = [p.x, p.y]
	if _actors[0].has("ai"): Tactics.separate(_actors[0], _actors[1], _options)
	var pending: Array = []
	for i in range(2):
		var a: Dictionary = _actors[i]
		var b: Dictionary = _actors[1-i]
		var effective := _effective(a)
		var diff := _pos(b)-_pos(a)
		# 花伪装：对手一进到出手距离，自己马上能出手（先手）。
		if a.effects.has("花伪装") and a.cooldown > 0.0 and a.has("ai") and diff.length() <= Tactics.reach_of(a, b, _options) * 1.2:
			a.cooldown = 0.0; a.effects.erase("花伪装")
		# 弹尾：被对手制住时一弹，跳到场地另一侧（次数看招的 uses）。
		if a.has("ai") and float(a.ai.held) > 0.0 and int(a.ai.held_by) >= 0 and not _reactive(a, "spring").is_empty():
			var away := -_pos(b).normalized() if _pos(b).length() > 0.5 else Vector2.from_angle(a.heading + PI)
			var spot := away * float(_options.radius) * 0.7
			a.position = [spot.x, spot.y]; a.ai.held = 0.0; a.ai.held_by = -1; a.ai.held_move = ""; a.ai.bind = false; a.ai.vel = [0.0, 0.0]; a.ai.think = 0.0
			events.append({"attacker": i, "target": i, "skill": "弹尾", "kind": "special", "special": "spring", "move": "leap"})
			diff = _pos(b)-_pos(a)
		# 大蚊长腿断足：被抓住时必断一足逃脱（每场 3 次）。
		if a.get("trait", "") == "leg_drop" and a.has("ai") and float(a.ai.held) > 0.0 and int(a.ai.held_by) >= 0 and int(a.get("legs_dropped", 0)) < 3:
			var dropped := Tactics.shed_leg(a)
			if dropped != "":
				var gone := Tactics.injuries_of(a); gone.legs.append(dropped); a.injuries = gone
				a["legs_dropped"] = int(a.get("legs_dropped", 0)) + 1
				a.ai.held = 0.0; a.ai.held_by = -1; a.ai.held_move = ""; a.ai.bind = false; a.ai.think = 0.0
				events.append({"attacker": i, "target": i, "skill": "长腿断足", "kind": "special", "special": "escape", "move": "harden", "sever": {"part": "legs", "key": dropped}, "escape": true})
		# 钻地：钻在土里这一步不出手；时间到了从对手脚下拱出来，撞一下，体型不比自己大出一档的对手被掀翻。
		if a.has("burrow_t"):
			a["burrow_t"] = float(a.burrow_t) - STEP
			if float(a.burrow_t) > 0.0: continue
			a.erase("burrow_t"); a.effects.erase("钻地")
			var under := _pos(b) - Vector2.from_angle(b.heading) * float(_options.melee_range) * 0.3
			if under.length() > float(_options.radius) * 0.95: under = under.normalized() * float(_options.radius) * 0.95
			a.position = [under.x, under.y]; a.heading = (_pos(b) - under).angle()
			var heave: float = damage(_effective(a), _effective(b), {"kind": "physical", "element": "刃", "power": 55.0}, false, false, float(_options.get("hp_scale", 1.0)), float(_options.get("ratio_curve", 1.0))) * _pace({"unique": true})
			# 对手飞在空中（常态飞行）：从土里拱出来够不太着，只打一半、掀不翻（2026-11-12 挑录像种子时发现蝼蛄 1.9 秒打死红蜻蜓）。
			var airborne_foe := Tactics.aloft(b)
			if airborne_foe: heave *= 0.5
			deltas[1 - i] -= heave; _note(i, "dealt", heave); _note(i, "hits")
			var burst := {"attacker": i, "target": 1 - i, "skill": "钻地", "kind": "physical", "damage": heave, "move": "uplift", "burrow": true}
			if b.has("ai") and b.ai.flipped <= 0.0 and not airborne_foe and Tactics.size_of(b) <= Tactics.size_of(a) + 0.3:
				b.ai.flipped = Tactics.flip_time(b); b.ai.vel = [0.0, 0.0]; b.ai.strike = {}; burst["flip"] = true; _note(i, "flips")
			events.append(burst)
			continue
		# 战术 AI 的近身招：起手时付能量、进冷却，出招时间到了才结算，那时够不着就落空。
		var resolving := false
		if a.has("ai") and not a.ai.strike.is_empty():
			a.ai.strike.t -= STEP
			if a.ai.strike.t > 0.000000001: continue
			resolving = true
		elif a.cooldown > 0: continue
		var facing: bool = diff.length() <= _options.melee_range and absf(angle_difference(a.heading, diff.angle())) <= deg_to_rad(50)
		var skill := {"id": "basic", "kind": "physical", "power": 30.0, "element": "neutral"}
		var skills: Array = a.get("skills", [])
		var rush := false
		if resolving:
			skill = a.ai.strike.skill
			rush = bool(a.ai.strike.get("rush", false))
			a.ai.strike = {}
		elif a.has("ai"):
			# 战术 AI 自己挑招：每招按手法有各自的出手距离；蓄势、被丝缠住时不出手。
			# 保持距离的虫隔着距离时，普通攻击换成远程的那一下（Tactics.POKE）。
			var poke := Tactics.poke_move(a)
			if poke != "" and diff.length() > Tactics.reach_of(a, b, _options) * Tactics.RANGED_MIN:
				skill = {"id": "basic", "kind": "magic", "power": Tactics.POKE_POWER, "element": str(a.element), "move": poke}
			skill = Tactics.choose(a, _effective(b), diff, _options, skill, element_multiplier)
			if skill.is_empty(): continue
		else:
			for j in range(skills.size()):
				var index: int = (a.skill_cursor + j) % skills.size()
				var candidate: Dictionary = skills[index]
				if a.energy >= _cost(candidate) and (facing or candidate.kind in ["heal", "buff"]):
					skill = candidate
					a.skill_cursor = (index + 1) % skills.size()
					break
			if not facing and not skill.kind in ["heal", "buff"]: continue
		if not resolving:
			# 猛攻：出手间隔 −15%、每次出手耗精力 +20%（按熟练度，打法开发定）。
			var rush_power := Tactics.playstyle_power(a, "assault")
			if skill.id == "basic": a.energy = maxf(0.0, a.energy - BASIC_COST * (1.0 + 0.2 * rush_power))
			else: a.energy -= _cost(skill) * (1.0 + 0.2 * rush_power)
			a.energy += float(skill.get("self_energy", 0.0)) # 蝉噪：自己精力 +10
			a.cooldown = interval(effective.stats["敏捷"]) * (TIRED_PACE if a.get("tired", false) else 1.0) * (1.0 - 0.15 * rush_power) * _tempo(a)
			if a.effects.has("斗志"): a.cooldown *= float(a.effects["斗志"].multiplier) # 引草提起的斗志
			a.attacks += 1
			if a.effects.has("隐身"): a.effects.erase("隐身") # 一出手就现身
			if skill.id != "basic": # 这一场用过哪些招（电脑选招看招牌招、专属招放过没有）
				var used: Dictionary = a.get("used", {})
				used[skill.id] = int(used.get(skill.id, 0)) + 1; a["used"] = used
				# 缩壳反撞、卷球滚撞这类招：出手以后壳还护着身子一会儿（self_guard 秒），这期间挨打 −40%，照样能动能出手。
				if skill.has("self_guard"): a.effects["护壳"] = {"remaining": float(skill.self_guard), "multiplier": 1.0 - float(skill.get("guard_cut", 0.4))}
				# 化枝：用完以后一段时间闪避加几成；螳臂威吓：对手几秒不敢上前；点水回旋、鞭须探扫：几秒内下一击必背击、必中。
				if skill.has("self_dodge"): a.effects["闪避"] = {"remaining": float(skill.get("time", 4.0)), "multiplier": float(skill.self_dodge)}
				if skill.has("scare"): b.effects["畏缩"] = {"remaining": float(skill.scare), "multiplier": 1.0}
			if a.has("ai") and Tactics.melee(skill):
				a.ai.strike = {"skill": skill, "t": Tactics.strike_time(skill), "rush": Tactics.rushing(a, effective, diff, _options)}
				continue
		var target_index: int = i if skill.kind in ["heal", "buff", "special"] else 1-i
		var event := {"attacker": i, "target": target_index, "skill": skill.id, "kind": skill.kind}
		# 战术 AI 的扑咬：对方退开或闪开到出手距离外就落空，收势时间缩短一些。
		var missed: bool = resolving and not Tactics.connects(a, b, skill, diff, _options)
		if missed: _note(i, "whiffs")
		elif skill.kind in ["physical", "magic"]:
			var dodge := _evasion(a, b, skill)
			if dodge == "blind":
				missed = true; event.blind = true; _note(i, "blinded")
			elif dodge != "":
				missed = true; event.evade = dodge; _note(i, "evaded")
				if dodge in PASSIVES: _note_passive(1 - i, dodge) # 假眼纹是招，不记成被动
				if dodge == "bounce":
					b.cooldown = 0.0; event.counter = true # 弹跳：闪开后马上能反击
				if dodge == "slip" and b.has("ai"): # 扁身潜行：闪开并绕到对方侧面
					var side := _pos(a) + Vector2.from_angle(a.heading + PI * 0.5) * float(_options.melee_range) * 0.9
					if side.length() > float(_options.radius) * 0.95: side = side.normalized() * float(_options.radius) * 0.95
					b.position = [side.x, side.y]; b.heading = (_pos(a) - side).angle(); b.cooldown = minf(b.cooldown, 0.2)
				if dodge == "lure" and a.has("ai"): a.ai.stun = maxf(a.ai.stun, 0.5) # 灯笼光：扑空失衡 0.5 秒
		if skill.kind in ["physical", "magic"]: _note(i, "attacks")
		if missed:
			event.miss = true
			a.cooldown *= 0.6
		elif skill.kind in ["physical", "magic"]:
			var defender_view := _effective(b)
			var back := absf(angle_difference(b.heading, (-diff).angle())) > Tactics.back_cone(effective, defender_view)
			if skill.get("always_back", false): back = true # 空中扑击、无影斩：必算背击
			if a.effects.has("绕背"): # 点水回旋之后的下一击：必算背击
				back = true; a.effects.erase("绕背")
			if a.effects.has("隐击"): # 合翅隐身后的第一击：必算背击
				back = true; a.effects.erase("隐击"); event.from_hiding = true
			# 比对方快：没从正背后打中也有机会绕到侧后方（只在比对方快时才多掷一次随机数）。
			var flank_chance := Tactics.back_chance(effective, defender_view)
			if not back and flank_chance > 0.0 and _rng.randf() < flank_chance:
				back = true; event.flank = true
			# 伏击：打中的第一击必定算背击。
			if a.get("passive", "none") == "ambush" and not a.get("struck", false):
				if not back: event.ambush = true
				back = true
				_note_passive(i, "ambush")
			a["struck"] = true
			# 镰刀：背击时会心率 +p（同一次随机数，只改门槛）。
			var scythe: bool = back and a.get("passive", "none") == "scythe"
			var crit_rate: float = 0.05 + a.get("affection", 0) / 2000.0 + (Tactics.passive_arg(a, "p") if scythe else 0.0)
			crit_rate += float(skill.get("crit_bonus", 0.0)) # 晶尾刺：会心率 +30%
			var critical: bool = _rng.randf() < minf(1.0, crit_rate)
			if critical and scythe:
				_note_passive(i, "scythe"); event.scythe = true
			if a.effects.has("偷袭"): # 装死偷袭：起来的第一击必暴击
				critical = true; a.effects.erase("偷袭"); event.sneak = true
			# Optional hp_scale: stat tables with larger health scale damage and healing alike (default 1).
			var push := float(skill.get("rush_mult", Tactics.RUSH)) if rush else 1.0 # 冲势加成（只有战术 AI 的冲刺出招会有；划水冲 ×1.3）
			var on_back: bool = b.has("ai") and b.ai.flipped > 0.0
			if on_back: push *= 1.3 # 翻倒的虫露着肚子，挨打加三成
			push *= _pace(skill)
			if a.get("tired", false): push *= TIRED_HIT; event.tired = true # 累了，打得没劲
			# 稳守：正面（对方在自己朝向 60° 以内）挨打 −15%（按熟练度）。
			var hold_power := Tactics.playstyle_power(b, "guard")
			if hold_power > 0.0 and not back and absf(angle_difference(b.heading, (-diff).angle())) < deg_to_rad(60):
				push *= 1.0 - 0.15 * hold_power; event.guarded = true
				b.cooldown *= 1.0 - 0.25 * hold_power # 顶住再还手：下一次出手提前一些
			# 猛攻的连击：连续打中伤害逐级 +12%（最多三级，按熟练度），被对方打中就断。
			var combo_power := Tactics.playstyle_power(a, "assault")
			if combo_power > 0.0 and int(a.get("combo", 0)) > 0:
				push *= 1.0 + 0.12 * combo_power * int(a.combo); event.combo = int(a.combo)
			if a.effects.has("冒头") and not a.effects.has("潜水"): # 憋气后冒头的第一击 ×1.4
				push *= 1.4; a.effects.erase("冒头"); event.surfaced = true
			if b.effects.has("缩壳"): push *= 0.5; event.shell = true # 缩壳：受到的伤害 −50%
			elif b.effects.has("护壳"): push *= float(b.effects["护壳"].multiplier); event.shell = true # 出招后的护壳：受到的伤害 −40%（虹光壳 −10%）
			if skill.has("vs_element"): push *= float(skill.vs_element.get(str(b.element), 1.0)) # 蛀蚀：打甲系 ×1.3
			if int(skill.get("hits", 1)) > 1: # 连螫、毒颚缠身、巨螯乱剪：一下打几段，第二段起每段三成五
				push *= 1.0 + 0.35 * (int(skill.hits) - 1); event.hits = int(skill.hits)
			if a.effects.has("静伏") and (not a.has("ai") or float(a.ai.held) <= 0.0): # 静伏站定后：下一击 ×1.6
				push *= 1.6; a.effects.erase("静伏"); event.still = true
			if a.effects.has("绝地"): push *= 2.0; a.effects.erase("绝地"); event.last_hit = true # 绝地反击：下一击 ×2
			var defender := defender_view
			if skill.has("def_pierce"): defender.stats["防御"] *= float(skill.def_pierce) # 破甲啃：按对方防御的七成算
			var amount := damage(effective, defender, skill, back, critical, float(_options.get("hp_scale", 1.0)), float(_options.get("ratio_curve", 1.0))) * push
			if combo_power > 0.0: a["combo"] = mini(3, int(a.get("combo", 0)) + 1)
			b["combo"] = 0
			deltas[target_index] -= amount
			event.merge({"damage": amount, "back": back, "critical": critical})
			if rush: event.rush = true
			_tally_hit(i, a, b, skill, amount, back, critical, rush, on_back, event)
			_on_hit(i, a, b, skill, amount, back, diff, event, deltas, pending)
			# 刺毛（熔岩、臭腺）：近身攻击它的对手受这一下 p 的反伤。
			if b.get("passive", "none") == "spines" and Tactics.melee(skill) and amount > 0.0:
				var burn := amount * Tactics.passive_arg(b, "p")
				deltas[i] -= burn; event.reflect = burn
				_note(1 - i, "reflect", burn); _note_passive(1 - i, "spines")
			# 熔壳：缩着壳的时候近身打它的被烫（招条目的 reflect）。
			if b.effects.has("缩壳") and b.effects["缩壳"].has("reflect") and Tactics.melee(skill) and amount > 0.0:
				var scald: float = amount * float(b.effects["缩壳"].reflect)
				deltas[i] -= scald; event.reflect = float(event.get("reflect", 0.0)) + scald; _note(1 - i, "reflect", scald)
			# 专属特性：刺铁甲满身刺（近身打它的受两成反伤，原有刺毛被动的那部分算在里面）、角蝉拟刺（对手第一次近身打它受两成反伤）。
			if Tactics.melee(skill) and amount > 0.0:
				var prick_back := 0.0
				if b.get("trait", "") == "spiny": prick_back = amount * maxf(0.0, 0.2 - (Tactics.passive_arg(b, "p") if b.get("passive", "none") == "spines" else 0.0))
				elif b.get("trait", "") == "thorn_mimic" and not b.get("thorn_used", false):
					b["thorn_used"] = true; prick_back = amount * 0.2
				if prick_back > 0.0:
					deltas[i] -= prick_back; event.reflect = float(event.get("reflect", 0.0)) + prick_back; _note(1 - i, "reflect", prick_back)
			# 毒刺：近身物理打中 p 几率让对方中毒 t 秒。
			if a.get("passive", "none") == "venom" and skill.kind == "physical" and Tactics.melee(skill) and amount > 0.0 and _rng.randf() < Tactics.passive_arg(a, "p"):
				pending.append({"target": 1 - i, "skill": {"kind": "poison", "duration": Tactics.passive_arg(a, "t"), "policy": "refresh"}})
				event.venom = true; _note(i, "venom"); _note_passive(i, "venom")
			# Observational only: computed damage is not actual HP loss (overkill/net healing).
			# Preserve damage(), RNG draws, and simultaneous resolution exactly.
			if skill.kind == "physical" and b.get("passive", "none") == "hard_shell":
				var unarmored := _effective(b)
				unarmored.passive = "none"
				var damage_before := damage(effective, unarmored, skill, back, critical, float(_options.get("hp_scale", 1.0)), float(_options.get("ratio_curve", 1.0))) * push
				event.mitigation = {"passive": "hard_shell", "multiplier": 1.0 - Tactics.passive_arg(b, "p"),
					"damage_before": damage_before, "prevented_damage": damage_before - amount}
		elif skill.kind == "heal":
			deltas[i] += skill.amount * float(_options.get("hp_scale", 1.0))
			event.healing = skill.amount * float(_options.get("hp_scale", 1.0))
			_note(i, "heal", event.healing)
		elif skill.kind == "special":
			_special(a, skill, event)
		else:
			if skill.get("not_bigger", false) and Tactics.size_of(b) > Tactics.size_of(a) + 0.001: event.miss = true # 眼柄比试：只压得住不比自己大的对手
			else: pending.append({"target": target_index, "skill": skill})
			if skill.get("interrupt", false) and b.has("ai") and not b.ai.strike.is_empty(): # 聒噪：打断对手的起手
				b.ai.strike = {}; event.interrupt = true
			if skill.get("blink", false) and a.has("ai"): # 明灭：灭的那一下绕到对手背后
				var behind := _pos(b) - Vector2.from_angle(b.heading) * float(_options.melee_range) * 0.8
				if behind.length() > float(_options.radius) * 0.95: behind = behind.normalized() * float(_options.radius) * 0.95
				a.position = [behind.x, behind.y]; a.heading = (_pos(b) - behind).angle(); a.ai.vel = [0.0, 0.0]; event.blink = true
			if skill.has("aura_poison") and diff.length() <= float(_options.melee_range) * 1.3: # 嗡震：贴身的对手被烫
				pending.append({"target": 1 - i, "skill": {"kind": "poison", "duration": float(skill.aura_poison), "policy": "refresh"}}); event.aura = true
			if skill.has("on_hit_debuff"): pending.append({"target": target_index, "skill": _rider(skill.on_hit_debuff)}) # 撒毒毛：中毒再降攻击
		if a.has("ai"):
			# 手法带来的后果：击退、夹住、丝缠；画面按 move 出对应动作。
			event.move = skill.get("move", "harden" if skill.kind == "special" else "bite")
			if target_index == i or missed: a.ai.attacked = true
			else:
				var bound_before := Tactics.flight_blocked(b.ai)
				Tactics.land(a, i, b, skill, float(event.get("damage", 0.0)), bool(event.get("critical", false)), _options)
				# 衣鱼滑鳞：被夹住、抱住时六成几率滑脱。
				if b.get("trait", "") == "slippery" and float(b.ai.held) > 0.0 and int(b.ai.held_by) == i and _rng.randf() < 0.6:
					b.ai.held = 0.0; b.ai.held_by = -1; b.ai.held_move = ""; b.ai.bind = false; event.slipped = true
				event.merge(Tactics.wound(a, b, skill, float(event.get("damage", 0.0)), bool(event.get("critical", false)), bool(event.get("back", false)), _rng))
				# 叉角挑飞：掀翻的对手甩到自己身后。
				if event.has("flip") and skill.get("toss_behind", false):
					var behind_me := _pos(a) - Vector2.from_angle(a.heading) * float(_options.melee_range) * 0.9
					if behind_me.length() > float(_options.radius) * 0.95: behind_me = behind_me.normalized() * float(_options.radius) * 0.95
					b.position = [behind_me.x, behind_me.y]; event.toss_behind = true
				# 叩头虫的叩弹、鲎的尾剑撑翻：被掀翻时马上翻回来（次数看招的 uses）；叩弹还顺势撞对手一下。
				if event.has("flip") and b.ai.flipped > 0.0:
					for react in ["click_up", "right_self"]:
						if _reactive(b, react).is_empty(): continue
						b.ai.flipped = 0.0; b.ai.stun = 0.0; event[react] = true
						if react == "click_up":
							var bump: float = damage(_effective(b), _effective(a), {"kind": "physical", "element": "甲", "power": 45.0}, false, false, float(_options.get("hp_scale", 1.0)), float(_options.get("ratio_curve", 1.0))) * _pace()
							deltas[i] -= bump; event.click_damage = bump; a.ai.stun = maxf(a.ai.stun, 0.4)
						break
				# 大颚：近身物理打中 p 几率夹住对方 t 秒（动不了，还能咬回来）。
				var hit_amount := float(event.get("damage", 0.0))
				if a.get("passive", "none") == "jaw_lock" and hit_amount > 0.0 and skill.kind == "physical" and Tactics.melee(skill) and b.hp > 0.0 and b.ai.held <= 0.0 and _rng.randf() < Tactics.passive_arg(a, "p"):
					b.ai.held = Tactics.passive_arg(a, "t"); b.ai.held_by = i; b.ai.held_move = "clamp"; b.ai.bind = false; b.ai.vel = [0.0, 0.0]
					event.jaw = true; _note_passive(i, "jaw_lock")
				# 飞行：贴身挨打或被夹住时 p 几率飞起脱离（被丝缠住飞不了）。
				var close_hit := hit_amount > 0.0 and Tactics.melee(skill)
				var clamped: bool = b.ai.held_by == i and (event.has("jaw") or skill.get("move","") in Tactics.FLIGHT.clamps)
				var escape := Tactics.escape_chance(b,close_hit,clamped,bound_before)
				if escape > 0.0 and _rng.randf() < escape:
					Tactics.take_off(b, a, _options)
					event.flight = true; _note_passive(1 - i, "flight")
				if b.ai.held > 0.0 and b.ai.held_by == i:
					event.hold = b.ai.held; _note(i, "holds")
				if event.has("sever"):
					_note(i, "severs"); _moment(1 - i, "sever", str(event.sever.part))
				if event.has("flip"):
					_note(i, "flips")
					# 体型压制：大一档以上、又更重的一方把对手掀翻（只是说明，翻倒概率仍按体重算）。
					if Tactics.size_of(a) > Tactics.size_of(b) * 1.1 and Tactics.mass(effective) > Tactics.mass(_effective(b)) * 1.15:
						event.overpower = true; _note(i, "size_flips")
					_moment(1 - i, "flip", "overpower" if event.has("overpower") else "")
		events.append(event)
	for i in 2: _field_step(i, events, deltas, pending)
	# Existing effects apply for this complete step, then expire. New effects start next step.
	for i in range(2):
		var a: Dictionary = _actors[i]
		for key in a.effects.keys():
			a.effects[key].remaining = maxf(0, a.effects[key].remaining - STEP)
			if a.effects[key].remaining <= 0.000000001: a.effects.erase(key)
		a.hp = clampf(a.hp + deltas[i], 0, a.stats["血量"])
		# 原蜚蠊「不死」：带这招的虫一场一次，血量归零时留 1 点。
		if a.hp <= 0 and not a.get("stood", false) and a.get("skills", []).any(func(k): return k.get("last_stand", false)):
			a.hp = 1.0; a["stood"] = true
			events.append({"target": i, "last_stand": true})
			_moment(i, "passive", "last_stand")
		# 装死：每场一次致命伤留 1 点体力，原地装死 t 秒；金蝉脱壳：每场一次倒下时以 p 的血量复活。
		var own: String = a.get("passive", "none")
		if a.hp <= 0 and own == "play_dead" and not a.get("molted", false):
			a.hp = 1.0; a["molted"] = true
			if a.has("ai"): Tactics.play_dead(a, Tactics.passive_arg(a, "t"))
			events.append(_trigger(i, i, own)); _note_passive(i, own); _moment(i, "passive", own)
		if a.hp <= 0 and own == "golden_molt" and not a.get("revived", false):
			a.hp = a.stats["血量"] * Tactics.passive_arg(a, "p"); a["revived"] = true
			events.append(_trigger(i, i, own)); _note_passive(i, own); _moment(i, "passive", own)
		# 坚忍、狂暴：体力第一次掉到线下时报一次（效果在 _effective 里按当时体力算）。
		if own in ["grit", "frenzy"] and a.hp > 0 and not a.get("roused", false) and a.hp < a.stats["血量"] * (0.3 if own == "grit" else 0.5):
			a["roused"] = true
			events.append(_trigger(i, i, own)); _note_passive(i, own); _moment(i, "passive", own)
	# 领先易手（双方剩余血量比例差到一成半以上才算）：记成“逆转”的关键时刻。
	var ratios := [_actors[0].hp / _actors[0].stats["血量"], _actors[1].hp / _actors[1].stats["血量"]]
	if absf(ratios[0] - ratios[1]) >= 0.15:
		var lead := 0 if ratios[0] > ratios[1] else 1
		if lead != _leader:
			if _leader != -1: _moment(lead, "lead")
			_leader = lead
	for effect in pending:
		var a: Dictionary = _actors[effect.target]
		if a.hp <= 0: continue
		var skill: Dictionary = effect.skill
		# 增减益持续时间按招上写的（没写为 8 秒）；警报素、王者之吼一次改几项。
		var keys: Array = ["poison"] if skill.kind == "poison" else skill.get("attrs", [skill.attribute])
		var duration: float = float(skill.duration) if skill.kind == "poison" else float(skill.get("time", 8.0))
		if skill.kind == "poison" and Tactics.has_special(a, "right_self"): duration *= 0.5 # 鲎：中毒时间减半
		for key in keys:
			if not a.effects.has(key) or skill.policy == "replace":
				a.effects[key] = {"remaining": duration, "multiplier": skill.get("multiplier", 1.0)}
				if skill.has("rate"): a.effects[key]["rate"] = float(skill.rate) # 腐气、织机声：每秒掉几点精力
			else:
				a.effects[key].remaining = duration
				if skill.has("stack_min"): a.effects[key].multiplier = maxf(float(skill.stack_min), float(a.effects[key].multiplier) * float(skill.get("multiplier", 1.0))) # 蛀蚀：叠两层
	for i in 2:
		var actor: Dictionary = _actors[i]
		var top: float = 20.0 + _effective(actor).stats["耐久"] * 0.8
		actor.energy = clampf(actor.energy, 0.0, top)
		# 疲劳：精力掉到两成以下累了，回到五成才缓过来（只在变化时报一次）。
		if actor.hp > 0.0 and not actor.get("tired", false) and actor.energy < top * TIRED_AT:
			actor["tired"] = true; events.append({"target": i, "fatigue": true}); _moment(i, "fatigue")
		elif actor.get("tired", false) and actor.energy >= top * RESTED_AT:
			actor["tired"] = false; events.append({"target": i, "fatigue": false})
		if actor.get("tired", false): _note(i, "tired_time", STEP)
	_calm = 0.0 if events.any(func(e): return float(e.get("damage", 0.0)) > 0.0) else _calm + STEP
	_ticks += 1
	# 悬殊局保底（场地参数 pace_min_ko，2026-11-12 用户：强弱悬殊的也不短于 30 秒）：开打这么多秒内被打到 0 的一方留一丝体力（5%），
	# 进残血阶段（出手加快、心跳红光），到时间后再挨一下才倒。
	var min_ko := float(_options.get("pace_min_ko", 0.0))
	if min_ko > 0.0 and _ticks * STEP < min_ko:
		for a in _actors:
			if a.hp <= 0.0: a.hp = float(a.stats["血量"]) * 0.05
	if _actors[0].hp <= 0 or _actors[1].hp <= 0:
		_end("knockout")
	elif _ticks >= int(round(float(_options.get("time_limit", 60.0)) / STEP)): # 时长上限（场地参数 time_limit，没设是 60 秒；2026-11-12 拉长对局后 120 秒）
		_end("timeout")
	return events

## 打中后招上带的效果（招表 2026-11-10，数值暂定）：吸血、上毒、附带减益；守方的毒腺/毒血、回马枪、借力。
func _on_hit(i: int, a: Dictionary, b: Dictionary, skill: Dictionary, amount: float, back: bool, diff: Vector2, event: Dictionary, deltas: Array, pending: Array) -> void:
	if amount <= 0.0: return
	if skill.has("lifesteal"): # 刺吸：回复造成伤害的一半
		var drain: float = amount * float(skill.lifesteal)
		deltas[i] += drain; event.drain = drain; _note(i, "heal", drain)
	if skill.has("on_hit_poison"): # 毒螫、喷热液、剧毒针……打中上毒
		pending.append({"target": 1 - i, "skill": {"kind": "poison", "duration": float(skill.on_hit_poison), "policy": "refresh"}}); event.poisoned = true
	if skill.has("on_hit_debuff"): pending.append({"target": 1 - i, "skill": _rider(skill.on_hit_debuff)}) # 苦汁、剧毒针
	if skill.has("next_back"): a.effects["绕背"] = {"remaining": float(skill.next_back), "multiplier": 1.0}
	if skill.has("next_sure"): a.effects["探路"] = {"remaining": float(skill.next_sure), "multiplier": 1.0}
	if skill.has("grip_tick"): b["grip_tick"] = {"by": i, "every": float(skill.grip_tick), "t": float(skill.grip_tick), "power": float(skill.get("tick_power", 18.0))}
	if skill.has("self_damage"): # 舍身螫：螫针留在对手身上，自己掉一截体力（不会掉光）
		var cost_hp: float = minf(maxf(0.0, a.hp - 1.0), float(a.stats["血量"]) * float(skill.self_damage))
		deltas[i] -= cost_hp; event.self_damage = cost_hp
	if b.effects.has("毒腺") and Tactics.melee(skill): # 毒腺分泌、毒血：近身打它的对手中毒 1.5 秒（2026-11-13：3 秒时每下都续上，对手几乎全场中毒）
		pending.append({"target": i, "skill": {"kind": "poison", "duration": 1.5, "policy": "refresh"}}); event.gland = true
	if not b.has("ai") or b.hp <= 0.0: return
	# 回马枪：被从背后打中时立刻转身反击（一场 3 次）。
	if back and Tactics.has_special(b, "counter_turn") and int(b.get("counter_turns", 0)) < COUNTER_TURNS and b.ai.flipped <= 0.0:
		b["counter_turns"] = int(b.get("counter_turns", 0)) + 1
		b.heading = (-diff).angle(); b.cooldown = 0.0; b.ai.think = 0.0
		event.counter_turn = true
	# 借力：被冲撞、角顶时顺势把对方掀翻（一场 2 次）。
	if skill.get("move", "bite") in ["ram", "horn", "uplift", "heavy_horn"] and Tactics.has_special(b, "counter_flip") and int(b.get("counter_flips", 0)) < COUNTER_FLIPS and a.has("ai") and a.ai.flipped <= 0.0:
		b["counter_flips"] = int(b.get("counter_flips", 0)) + 1
		a.ai.flipped = Tactics.flip_time(a); a.ai.vel = [0.0, 0.0]; a.ai.strike = {}
		event.counter_flip = true; _note(1 - i, "flips")
	# 大颚回咬：被近身打中后立刻回咬一口（每 4 秒一次）。
	var clock_now: float = float(_options.get("now", 0.0))
	if Tactics.melee(skill) and Tactics.has_special(b, "bite_back") and b.ai.flipped <= 0.0 and clock_now >= float(b.get("bite_back_at", -99.0)):
		b["bite_back_at"] = clock_now + 6.0 # 全量复跑后调（2026-11-12）：原来每 4 秒、威力 40，蝈蝈 2★ 胜率 65%
		var nip: float = damage(_effective(b), _effective(a), {"kind": "physical", "element": "刃", "power": 25.0}, false, false, float(_options.get("hp_scale", 1.0)), float(_options.get("ratio_curve", 1.0))) * _pace()
		deltas[i] -= nip; event.bite_back = nip; _note(1 - i, "reflect", nip)

static func _rider(debuff: Dictionary) -> Dictionary:
	var out := debuff.duplicate(true)
	out["kind"] = "debuff"; out["policy"] = "refresh"
	return out

func _foe(actor: Dictionary) -> Dictionary:
	for other in _actors:
		if other.id != actor.id: return other
	return actor

func _add_shot(owner: Dictionary, kind: String, skill_id: String, element: String, at: Vector2, vel: Vector2, life: float, phase: float) -> void:
	var shots: Array = owner.get("shots", [])
	shots.append({"kind": kind, "skill": skill_id, "element": element, "pos": [at.x, at.y], "vel": [vel.x, vel.y], "t": life, "phase": phase})
	owner["shots"] = shots

## 留在场上的东西（新机制，2026-11-12）：粪球、狐火是会动的投射物（挂在放出它的虫身上的 shots），臭气团是地上的一片（cloud）。
## 每步：臭气团到时间散掉；投射物往前走（粪球直着滚，狐火晃着朝对手飘），碰到对手就结算，出了场地或到时间就没了。
## 命中的事件没有出手方（owner 是放出它的虫），和织网的提示事件一样。
func _field_step(i: int, events: Array, deltas: Array, pending: Array) -> void:
	var a: Dictionary = _actors[i]; var b: Dictionary = _actors[1 - i]
	if a.has("cloud"):
		a.cloud.t = float(a.cloud.t) - STEP
		if float(a.cloud.t) <= 0.0: a.erase("cloud")
		# 站在臭气里的对手被熏得中毒（全量复跑后加，2026-11-12：原来只降命中，椿象胜率掉到 5%）。
		elif b.hp > 0.0 and Vector2(a.cloud.pos[0], a.cloud.pos[1]).distance_to(_pos(b)) <= float(a.cloud.r):
			pending.append({"target": 1 - i, "skill": {"kind": "poison", "duration": 1.0, "policy": "refresh"}})
	if not a.has("shots"): return
	var kept := []
	for shot in a.shots:
		shot.t = float(shot.t) - STEP
		var at := Vector2(shot.pos[0], shot.pos[1]); var vel := Vector2(shot.vel[0], shot.vel[1])
		if str(shot.kind) == "fire":
			vel = vel.lerp((_pos(b) - at).normalized() * vel.length(), 2.5 * STEP)
			at += vel.orthogonal().normalized() * sin(float(shot.t) * 6.0 + float(shot.phase)) * float(_options.melee_range) * 0.6 * STEP
		at += vel * STEP
		shot.pos = [at.x, at.y]; shot.vel = [vel.x, vel.y]
		if float(shot.t) <= 0.0 or at.length() > float(_options.radius): continue
		if b.hp > 0.0 and not b.effects.has("钻地") and at.distance_to(_pos(b)) <= float(_options.melee_range) * 0.45 * Tactics.size_of(b):
			var power := 50.0 if str(shot.kind) == "ball" else 22.0
			var hit: float = damage(_effective(a), _effective(b), {"kind": "magic", "element": str(shot.element), "power": power}, false, false, float(_options.get("hp_scale", 1.0)), float(_options.get("ratio_curve", 1.0))) * _pace({"unique": true})
			deltas[1 - i] -= hit; _note(i, "dealt", hit); _note(i, "hits")
			if str(shot.kind) == "ball": # 粪球：撞得失衡 0.6 秒
				if b.has("ai"):
					b.ai.stun = maxf(b.ai.stun, 0.6); b.ai.strike = {}
			else: pending.append({"target": 1 - i, "skill": {"kind": "debuff", "attribute": "命中", "multiplier": 0.8, "time": 3.0, "policy": "refresh"}}) # 狐火：晃了眼，命中 −20% 3 秒
			events.append({"owner": i, "target": 1 - i, "shot": str(shot.kind), "skill": str(shot.skill), "damage": hit})
			continue
		kept.append(shot)
	if kept.is_empty(): a.erase("shots")
	else: a.shots = kept

## 不用出手、条件到了自己触发的特殊招（叩弹、尾剑撑翻、弹尾）：这只虫会这招、次数还没用完，就记一次并返回招的条目；否则返回空。
func _reactive(actor: Dictionary, special: String) -> Dictionary:
	for skill in actor.get("skills", []):
		if skill.get("special", "") != special: continue
		var count: Dictionary = actor.get("reacted", {})
		if int(count.get(special, 0)) >= int(skill.get("uses", 2)): return {}
		count[special] = int(count.get(special, 0)) + 1; actor["reacted"] = count
		return skill
	return {}

## 特殊招用出去马上生效，挂在自己身上（效果名见 Tactics.SPECIAL_EFFECT）。
func _special(a: Dictionary, skill: Dictionary, event: Dictionary) -> void:
	var special: String = skill.special
	event.special = special
	match special:
		"web": # 织网：在脚下结网
			a["web"] = {"pos": [a.position[0], a.position[1]], "t": float(skill.get("time", 8.0))}
		"escape": # 断肢逃生：自断一足立刻脱身
			var leg := Tactics.shed_leg(a)
			if leg == "" or not a.has("ai"): return
			var hurt := Tactics.injuries_of(a); hurt.legs.append(leg); a.injuries = hurt
			a.ai.held = 0.0; a.ai.held_by = -1; a.ai.held_move = ""; a.ai.bind = false; a.ai.think = 0.0
			event.sever = {"part": "legs", "key": leg}; event.escape = true
		"counter_turn", "counter_flip", "click_up", "right_self", "bite_back", "spring": pass
		"roll_ball": # 推粪球：一个球直着滚向对手，打中失衡
			var foe := _foe(a)
			var aim := (_pos(foe) - _pos(a)).normalized() if _pos(foe).distance_to(_pos(a)) > 0.01 else Vector2.from_angle(a.heading)
			_add_shot(a, "ball", str(skill.id), "甲", _pos(a) + aim * float(_options.melee_range) * 0.6, aim * float(_options.melee_range) * 2.4, 3.0, 0.0)
		"foxfire": # 狐火：三团磷火从身边散开，晃晃悠悠朝对手飘
			for k in 3:
				var out := Vector2.from_angle(a.heading + (k - 1) * 0.9)
				_add_shot(a, "fire", str(skill.id), "neutral", _pos(a) + out * float(_options.melee_range) * 0.7, out * float(_options.melee_range) * 1.3, 5.0, k * 2.1)
		"stink_cloud": # 臭气弹：在脚下留一团臭气
			a["cloud"] = {"pos": [a.position[0], a.position[1]], "t": float(skill.get("time", 4.0)), "r": float(_options.melee_range)}
		"submerge": # 憋气：潜下去 time 秒，近身招打不着，自己也不出手；冒头后的下一击 ×1.4
			a.effects["潜水"] = {"remaining": float(skill.get("time", 2.0)), "multiplier": 1.0}
			a.effects["冒头"] = {"remaining": float(skill.get("time", 2.0)) + 2.0, "multiplier": 1.0}
		"hide": # 合翅隐身：time 秒里对手找不到它不出手；自己的下一击必算背击（一出手就现身）
			a.effects["隐身"] = {"remaining": float(skill.get("time", 2.0)), "multiplier": 1.0}
			a.effects["隐击"] = {"remaining": float(skill.get("time", 2.0)) + 3.0, "multiplier": 1.0}
		"burrow": # 钻地：钻进土里 time 秒（什么招都打不着），时间到了从对手脚下拱出（在出手那一段里做）
			a.effects["钻地"] = {"remaining": float(skill.get("time", 1.5)) + 0.5, "multiplier": 1.0}
			a["burrow_t"] = float(skill.get("time", 1.5))
			if a.has("ai"): a.ai.vel = [0.0, 0.0]; a.ai.strike = {}
		"decoy": # 抖足迷惑：自断一足，断下的腿还在抽动，对手这几秒的近身招都打在断腿上
			var limb := Tactics.shed_leg(a)
			if limb == "": return
			var lost := Tactics.injuries_of(a); lost.legs.append(limb); a.injuries = lost
			event.sever = {"part": "legs", "key": limb}
			a.effects["迷足"] = {"remaining": float(skill.get("time", 2.0)), "multiplier": 1.0}
		"feel": # 触须探路：甩掉降命中，下一击必中
			a.effects.erase("命中")
			a.effects["探路"] = {"remaining": float(skill.get("time", 6.0)), "multiplier": 1.0}
		_:
			var key: String = Tactics.SPECIAL_EFFECT.get(special, "")
			if key != "": a.effects[key] = {"remaining": float(skill.get("time", 3.0)), "multiplier": 1.0}
			if key != "" and skill.has("reflect"): a.effects[key]["reflect"] = float(skill.reflect) # 熔壳：缩着的时候烫人
			if skill.get("anchor", false): a.effects["贴地"] = {"remaining": float(skill.get("time", 3.0)), "multiplier": 1.0} # 贴地盾：不会被掀翻、击退
			if special == "still" and a.has("ai"): # 静伏：先站定 2 秒
				a.ai.held = 2.0; a.ai.held_by = -1; a.ai.held_move = "still"; a.ai.bind = true; a.ai.vel = [0.0, 0.0]
			if special == "fakedeath": # 装死偷袭：倒地装死 1 秒
				a["feigned"] = true
				if a.has("ai"): Tactics.play_dead(a, 1.0)

## 织网：网在 8 秒内留在原地，对方踩进来速度降两级 3 秒（每次踩进去报一次）。
func _web_step(i: int, events: Array) -> void:
	var a: Dictionary = _actors[i]
	if not a.has("web"): return
	a.web.t = float(a.web.t) - STEP
	var b: Dictionary = _actors[1 - i]
	if a.web.t <= 0.0:
		a.erase("web"); b.erase("webbed")
		return
	var inside: bool = Vector2(a.web.pos[0], a.web.pos[1]).distance_to(_pos(b)) <= float(_options.melee_range) * Tactics.size_of(b)
	if inside:
		var was: float = float(b.effects.get("速度", {}).get("multiplier", 1.0))
		b.effects["速度"] = {"remaining": WEB_TIME, "multiplier": minf(WEB_SLOW, was)}
		if not b.get("webbed", false): events.append({"owner": i, "target": 1 - i, "web": true})
	b["webbed"] = inside

func _end(reason: String, forfeiter: int = -1) -> void:
	if not _result.is_empty(): return
	var l: float = _actors[0].hp / _actors[0].stats["血量"]
	var r: float = _actors[1].hp / _actors[1].stats["血量"]
	var winner := "draw"
	if reason == "cancelled": pass
	elif forfeiter >= 0: winner = _actors[1-forfeiter].id # 认输、收虫
	elif absf(l-r) > 0.000000001: winner = _actors[0].id if l > r else _actors[1].id
	_result = {"reason": reason, "winner": winner, "seconds": _ticks * STEP, "remaining_ratios": [l, r]}
	finished.emit(_result.duplicate(true))

## 引草：每一对每方 2 次；开打前（第一步之前）才能提斗志，被掀翻时才能翻身，累了才能回精力。
func grass(side: int, kind: String) -> Dictionary:
	if not _ready or not _result.is_empty(): return {"ok": false, "error": "not_active"}
	if not side in [0, 1] or not kind in GRASS: return {"ok": false, "error": "invalid_grass"}
	var a: Dictionary = _actors[side]
	if int(a.get("grass_left", 0)) <= 0: return {"ok": false, "error": "no_grass_left"}
	match kind:
		"rally": if _ticks > 0: return {"ok": false, "error": "rally_before_start"}
		"flip": if not (a.has("ai") and float(a.ai.flipped) > 0.0): return {"ok": false, "error": "not_flipped"}
		"rest": if not a.get("tired", false): return {"ok": false, "error": "not_tired"}
	_apply_grass(side, kind)
	return {"ok": true, "left": int(a.grass_left)}

static func grass_power(actor: Dictionary) -> float:
	return 0.5 + 0.5 * clampf(float(actor.get("affection", 0)) / 100.0, 0.0, 1.0)

func _apply_grass(side: int, kind: String) -> void:
	var a: Dictionary = _actors[side]
	a.grass_left = int(a.grass_left) - 1
	var k := grass_power(a)
	match kind:
		"rally": a.effects["斗志"] = {"remaining": RALLY_TIME, "multiplier": 1.0 - 0.3 * k}
		"flip":
			a.ai.flipped = 0.0; a.ai.think = 0.0
		"rest": a.energy = minf(20.0 + _effective(a).stats["耐久"] * 0.8, a.energy + (20.0 + _effective(a).stats["耐久"] * 0.8) * (0.25 + 0.35 * k))
	_queued.append({"target": side, "grass": kind})
	_note_passive(side, "grass_" + kind)

## 自动引草的时机（跳过时的我方、对手一直用）：开打前提斗志；被掀翻还要躺 0.4 秒以上就翻身；累了回精力。
func _auto_grass(side: int) -> void:
	var a: Dictionary = _actors[side]
	if int(a.get("grass_left", 0)) <= 0 or a.hp <= 0.0: return
	if _ticks == 0 and not a.effects.has("斗志"): _apply_grass(side, "rally"); return
	if a.has("ai") and float(a.ai.flipped) > 0.4: _apply_grass(side, "flip"); return
	if a.get("tired", false): _apply_grass(side, "rest")

## 跳过时把我方也交给自动引草（对战流程：跳过只跳过打斗，引草按一般时机自动用、不换打法）。
func set_auto(side: int, on: bool) -> Dictionary:
	if not _ready or not side in [0, 1]: return {"ok": false, "error": "not_active"}
	_actors[side]["auto_grass"] = on
	return {"ok": true}

## 换打法：每一对开打后每方能换一次（只能换成练过的打法，熟练度由调用方给）。
func switch_tactic(side: int, tactic: Dictionary) -> Dictionary:
	if not _ready or not _result.is_empty(): return {"ok": false, "error": "not_active"}
	if not side in [0, 1] or not Tactics.valid_playstyle(tactic): return {"ok": false, "error": "invalid_tactic"}
	var a: Dictionary = _actors[side]
	if a.get("switched", false): return {"ok": false, "error": "already_switched"}
	a["switched"] = true; a["tactic"] = tactic.duplicate()
	if a.has("ai"): Tactics.apply_playstyle(a)
	_queued.append({"target": side, "tactic": str(tactic.id)})
	return {"ok": true}

## 收虫：把自己的虫收回来，这一对算输，但不再受伤（和认输不同，后面的虫还能接着打）。
func withdraw(side: int) -> Dictionary:
	if not _ready or not side in [0, 1] or not _result.is_empty(): return {"ok": false, "error": "invalid_withdraw"}
	_end("withdrawn", side)
	return {"ok": true, "result": _result.duplicate(true)}

func concede(side: int) -> Dictionary:
	if not _ready or side not in [0, 1] or not _result.is_empty(): return {"ok": false, "error": "invalid_concession"}
	_end("conceded", side)
	return {"ok": true, "result": _result.duplicate(true)}

func cancel() -> Dictionary:
	if not _ready or not _result.is_empty(): return {"ok": false, "error": "not_active"}
	_end("cancelled")
	return {"ok": true}

func snapshot() -> Dictionary:
	return {"configured": _ready, "actors": _actors.duplicate(true), "ticks": _ticks, "accumulator": _accum, "result": _result.duplicate(true),
		"tally": _tally.duplicate(true), "moments": _moments.duplicate(true)}

## 一次命中的统计：暴击、背击、属性克制、冲势、打翻倒的虫各多打了多少，攻守双方被动各起了多少作用。
func _tally_hit(i: int, a: Dictionary, b: Dictionary, skill: Dictionary, amount: float, back: bool, critical: bool, rush: bool, on_back: bool, event: Dictionary) -> void:
	_note(i, "dealt", amount); _note(i, "hits")
	if skill.id != "basic": _note(i, "skill_hits")
	if critical: _note(i, "crits"); _note(i, "crit_bonus", amount / 3.0)
	if back:
		_note(i, "backs"); _note(i, "back_bonus", amount * (1.0 - 1.0 / 1.3))
	var mult := defense_multiplier(skill.element, b)
	if mult > 1.0: _note(i, "adv_hits"); _note(i, "adv_bonus", amount / 3.0)
	elif mult < 1.0: _note(i, "weak_hits")
	if rush: _note(i, "rush_hits")
	if on_back: _note(i, "flip_bonus", amount * 0.3 / 1.3)
	var magic: bool = skill.kind == "magic"
	if magic: _note(i, "magic_dealt", amount)
	if a.get("passive", "none") == "colony":
		var allies := float(a.get("allies", 0))
		if allies > 0.0:
			_note(i, "passive_bonus", amount * (1.0 - 1.0 / (1.0 + Tactics.passive_arg(a, "p") * allies))); _note_passive(i, "colony")
	var bp: String = b.get("passive", "none")
	var guard := guard_of(b, skill, back)
	if guard < 1.0:
		var saved := amount / guard - amount
		_note(1 - i, "prevented", saved); _note_passive(1 - i, bp)
		event.guard = {"passive": bp, "prevented": saved}

func take_result() -> Dictionary:
	if _result.is_empty() or _claimed: return {}
	_claimed = true
	return _result.duplicate(true)
