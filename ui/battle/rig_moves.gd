extends RefCounted
## 斗虫骨架的招式动作（2026-11-09《斗虫场景与特效》第三节）：每类招各有一套动作，另有闪躲、冲刺、急转身、疲劳、
## 引草后斗志高涨、胜利亮相。部件图出来之前骨架是色块，换成部件图后同一套动作照用。
## 由 ui/components/insect_rig.gd 的 pose() 在自己不认识的动作名时转过来；和骨架一样只由时间决定姿态，方便逐帧录像。
## 带长度的动作 t 是秒数，按 LENGTHS 换成 0～1 的进度；循环动作（dash、tired、pose）直接用 t。

const MoveCurves = preload("res://ui/battle/move_curves.gd")
static var _curve_cache: Dictionary = {}

const LENGTHS := {"pinch": 0.6, "butt": 0.65, "stab": 0.4, "slash": 0.55, "fan": 0.8, "spray": 0.6, "silk": 0.8, "glow": 0.75,
	"chirp": 0.8, "dodge": 0.35, "turn": 0.3, "fired_up": 0.9,
	# 招表新手法和特殊招的动作（2026-11-10）。
	"throw": 0.7, "grip": 0.8, "uplift": 0.7, "shove": 0.8, "sprint": 0.5, "kick": 0.55, "dive": 0.8, "dig": 0.7,
	"tuck": 0.9, "still": 1.2, "eyespot": 1.0,
	# 三层方案的新动作（2026-11-12）。
	"toss_up": 0.8, "lift_slam": 0.9, "shell_ram": 0.8, "push_ball": 0.9, "sweep": 0.75, "skim_bite": 0.7, "tail_spray": 0.7, "blink": 0.8,
	"clasp_suck": 0.9, "submerge": 0.9, "powder": 0.8, "fold": 1.0, "swoop": 0.85, "drum": 0.9, "hop_kick": 0.75, "burrow": 1.0, "emerge": 0.8,
	"snatch": 0.6, "multi_sting": 0.7, "weave": 1.1, "tail_strike": 0.85, "roll": 0.9,
	# 按体形分套的出招动作（2026-11-17 试做四种：锹形虫颚夹、独角仙角挑、蜂腹刺、蝎钳住甩尾下蛰）。
	"stag_clamp": 0.9, "horn_lift": 0.95, "wasp_sting": 0.75, "wasp_flurry": 0.95, "scorpion_sting": 1.05,
	# 第一批铺开（甲虫、螳螂、蟋蟀、蝴蝶）
	"beetle_ram": 0.75, "beetle_bite": 0.6, "bombard": 1.1, "headstand_spray": 1.0, "beetle_probe": 0.6,
	"mantis_strike": 0.7, "mantis_clasp": 0.95, "mantis_pierce": 0.9, "hopper_kick": 0.85, "hopper_leap": 0.85, "hopper_bite": 0.6,
	"wing_beat": 0.8, "scale_dust": 0.9, "butterfly_sip": 0.8,
	# 第二批铺开（蜻蜓、蚂蚁、蜘蛛、蝉）
	"swim_ram": 0.85, "water_clasp": 0.95, "water_pierce": 0.95, "strider_skim": 0.9, "stick_lash": 0.85, "roller_ram": 0.85,
	"dragon_dive": 1.0, "ant_bite": 0.9, "ant_spray": 0.9, "earwig_pincer": 1.0, "spider_fang": 0.9, "spider_pounce": 0.9, "jump_pounce": 1.0,
	"centipede_coil": 1.0, "buzz_ram": 0.85}
## 体形（insect_motion.gd 的 KINDS）→ {通用动作: 这个体形自己的动作}。招先按招名、手法挑出通用动作，再按出招的虫换成它自己身上部位的打法；
## 没列的照旧用通用动作。同一招在不同体形用各自的动作，结算不变（发力那一拍仍对准打中事件）。
const BODY_ACTIONS := {
	"stag": {"pinch": "stag_clamp", "grip": "stag_clamp", "lift_slam": "stag_clamp", "uplift": "stag_clamp", "toss_up": "stag_clamp", "throw": "stag_clamp"},
	"horn": {"uplift": "horn_lift", "toss_up": "horn_lift"},
	"wasp": {"stab": "wasp_sting", "multi_sting": "wasp_flurry"},
	"beetle": {"butt": "beetle_ram", "uplift": "beetle_ram", "shell_ram": "beetle_ram", "pinch": "beetle_bite", "spray": "bombard", "tail_spray": "bombard", "stab": "beetle_probe"},
	"mantis": {"slash": "mantis_strike", "snatch": "mantis_strike", "grip": "mantis_clasp", "pinch": "mantis_clasp", "clasp_suck": "mantis_pierce", "stab": "mantis_pierce"},
	"hopper": {"kick": "hopper_kick", "hop_kick": "hopper_leap", "butt": "hopper_leap", "pinch": "hopper_bite", "slash": "hopper_bite"},
	"butterfly": {"fan": "wing_beat", "powder": "scale_dust", "stab": "butterfly_sip", "clasp_suck": "butterfly_sip"},
	"dragonfly": {"dive": "dragon_dive", "swoop": "dragon_dive", "fan": "wing_beat", "pinch": "hopper_bite"},
	"ant": {"pinch": "ant_bite", "slash": "ant_bite", "spray": "ant_spray", "tail_spray": "ant_spray", "toss_up": "stag_clamp", "uplift": "stag_clamp"},
	"spider": {"stab": "spider_fang", "pinch": "spider_fang", "butt": "spider_pounce", "hop_kick": "spider_pounce"},
	"cicada": {"stab": "beetle_probe", "pinch": "beetle_probe", "butt": "buzz_ram", "sprint": "buzz_ram", "uplift": "buzz_ram", "fan": "buzz_ram"},
	"waterbug": {"sprint": "swim_ram", "butt": "swim_ram", "uplift": "swim_ram", "grip": "water_clasp", "pinch": "water_clasp", "slash": "water_clasp", "clasp_suck": "water_pierce", "stab": "water_pierce"},
	"strider": {"sprint": "strider_skim", "grip": "water_clasp", "pinch": "water_clasp", "slash": "water_clasp", "clasp_suck": "water_pierce", "stab": "water_pierce"},
	"stick": {"snatch": "stick_lash", "slash": "stick_lash", "pinch": "beetle_bite", "butt": "stick_lash"},
	"roller": {"pinch": "beetle_bite", "butt": "roller_ram", "uplift": "roller_ram", "shell_ram": "roller_ram", "sprint": "swim_ram", "grip": "water_clasp"},
}
## 同体形里外形差太多的虫另有专属动作（虫名 → {通用动作: 专属动作}），比体形优先：蝎的毒刺在尾巴上，不在口器。
static var SPECIES_ACTIONS: Dictionary = preload("res://runtime/rule_tables.gd").battle().species_actions
## 按招名挑动作（三层方案的招牌招、专属招，比按手法挑优先）。没列的招照旧按手法（MOVE_ACTIONS）、特殊招（SPECIAL_ACTIONS）挑。
const SKILL_ACTIONS := {
	"掀翻": "toss_up", "叉角挑飞": "toss_up", "鹿角挑刺": "toss_up", "举重": "toss_up",
	"双戟钳举": "lift_slam", "锁颚": "lift_slam",
	"缩壳反撞": "shell_ram",
	"长臂扫": "sweep", "甩颈": "sweep",
	"疾驰连咬": "skim_bite", "追猎": "skim_bite",
	"喷臭液": "tail_spray", "倒立喷雾": "tail_spray", "毒液灼": "tail_spray", "喷热液": "tail_spray",
	"闪光": "blink", "明灭": "blink", "长鼻灯": "blink", "发光": "blink",
	"抱住刺吸": "clasp_suck", "注液": "clasp_suck", "刺吸": "clasp_suck", "悬停刺吸": "clasp_suck", "刺喙注毒": "clasp_suck", "呼吸管刺": "clasp_suck",
	"撒鳞粉": "powder", "霜粉": "powder", "臭角": "powder",
	"空中扑击": "swoop", "点水回旋": "swoop", "金属闪翅": "swoop",
	"蝉噪": "drum", "聒噪": "drum", "金声": "drum", "斗鸣": "drum", "铃音": "drum", "织机声": "drum", "雷鸣": "drum",
	"蹬腿跃击": "hop_kick", "蹬腿弹开": "hop_kick", "雪上跳": "hop_kick", "跳扑": "hop_kick", "凝视飞扑": "hop_kick",
	"钻地": "emerge",
	"尾铗夹": "earwig_pincer", # 蠼螋：掉头用尾铗夹（2026-11-17）
	"静伏突抓": "snatch", "小镰突刺": "snatch",
	"飞刺连击": "multi_sting", "连螫": "multi_sting", "舍身螫": "multi_sting", "蜂刺连击": "multi_sting",
	"织网": "weave",
	"钳住尾刺": "tail_strike", "晶尾刺": "tail_strike", "毒颚缠身": "tail_strike",
	"卷球滚撞": "roll", "滚球撞": "roll",
}
## 每类招对应的动作名（和 battle_fx.gd 的招式特效同名）。
const MOVE_ACTIONS := {"bite": "pinch", "clamp": "pinch", "horn": "butt", "ram": "butt", "leap": "butt", "sting": "stab", "flurry": "stab",
	"slash": "slash", "wing": "fan", "gust": "fan", "dust": "fan", "acid": "spray", "mist": "spray", "silk": "silk", "coil": "silk",
	"glow": "glow", "beam": "glow", "chirp": "chirp", "harden": "harden", "rally": "power", "rest": "rest",
	# 斗虫招表（2026-11-10）的新手法：夹摔甩出去、钳制和双镰锁和抱击夹住不放、挑角和千钧角上挑、角推顶着推、疾驰咬和划水冲和振翅冲疾冲、
	# 后腿蹬、空中扑击俯冲、刨土扬沙刨土；长吻刺沿用刺，拍翅和暴风翼沿用扇翅，闪光沿用发光，喷液类沿用喷液。
	"toss": "throw", "pincer": "grip", "uplift": "uplift", "push": "shove", "sprint": "sprint", "probe": "stab",
	"lock": "grip", "kick": "kick", "dive": "dive", "flap": "fan", "clasp": "grip", "surge": "sprint", "dash": "sprint", "heavy_horn": "uplift", "sweep": "shove", "lance": "stab", "whip": "grip", "far_leap": "butt", "thread": "silk",
	"gale": "fan", "flare": "glow", "spray": "spray", "sand": "dig"}
## 特殊招（核心事件的 special 字段）→ 动作：缩壳、卷球、护肢缩成一团，静伏伏着不动，装死四脚朝天，假眼纹张翅亮眼，
## 织网用吐丝的动作，毒腺分泌鼓腹，断肢逃生弹开，绝地反击咔咔示威，乘风扇翅。
const SPECIAL_ACTIONS := {"shell": "tuck", "ball": "tuck", "guard_limb": "tuck", "still": "still", "fakedeath": "dead", "eyespot": "eyespot",
	"web": "weave", "gland": "glow", "escape": "dodge", "last_hit": "fired_up", "ride_wind": "fan",
	"slip": "dodge", "lure": "eyespot", "decoy": "dodge", "bloom": "still", "feel": "glow", "spring": "dodge", "click_up": "fired_up", "right_self": "fired_up", "bite_back": "fired_up",
	"submerge": "submerge", "hide": "fold", "burrow": "burrow", "roll_ball": "push_ball", "foxfire": "blink", "stink_cloud": "tail_spray"}
## 发力那一拍在整段动作的几成处：之前是前摇。斗虫画面在核心的出手倒计时里慢慢摆前摇，打中事件到了从这一拍接着播，
## 所以动作改长改短都不影响判定时机。没列的动作没有前摇（事件到了从头播）。
const STRIKE_AT := {"pinch": 0.35, "grip": 0.22, "butt": 0.4, "uplift": 0.35, "throw": 0.3, "shove": 0.12, "sprint": 0.5, "stab": 0.3,
	"slash": 0.35, "kick": 0.3, "dive": 0.5, "fan": 0.25, "spray": 0.4, "silk": 0.15, "glow": 0.25, "chirp": 0.15, "dig": 0.15,
	"toss_up": 0.38, "lift_slam": 0.2, "shell_ram": 0.38, "push_ball": 0.3, "sweep": 0.35, "skim_bite": 0.45, "tail_spray": 0.4, "blink": 0.25,
	"clasp_suck": 0.22, "powder": 0.25, "swoop": 0.35, "drum": 0.15, "hop_kick": 0.3, "emerge": 0.3, "snatch": 0.4, "multi_sting": 0.2,
	"tail_strike": 0.22, "roll": 0.2,
	"stag_clamp": 0.33, "horn_lift": 0.4, "wasp_sting": 0.36, "wasp_flurry": 0.24, "scorpion_sting": 0.5,
	"beetle_ram": 0.38, "beetle_bite": 0.3, "bombard": 0.42, "headstand_spray": 0.45, "beetle_probe": 0.35,
	"mantis_strike": 0.4, "mantis_clasp": 0.28, "mantis_pierce": 0.28, "hopper_kick": 0.45, "hopper_leap": 0.4, "hopper_bite": 0.35,
	"wing_beat": 0.35, "scale_dust": 0.3, "butterfly_sip": 0.38,
	"swim_ram": 0.38, "water_clasp": 0.32, "water_pierce": 0.32, "strider_skim": 0.35, "stick_lash": 0.4, "roller_ram": 0.35,
	"dragon_dive": 0.42, "ant_bite": 0.3, "ant_spray": 0.42, "earwig_pincer": 0.42, "spider_fang": 0.38, "spider_pounce": 0.35, "jump_pounce": 0.45,
	"centipede_coil": 0.22, "buzz_ram": 0.4}
## 出招时整只往前扑多远（按攻击距离的比例），远程招几乎不动。
const REACH := {"pinch": 0.22, "butt": 0.32, "stab": 0.26, "slash": 0.14, "fan": 0.0, "spray": 0.03, "silk": 0.0, "glow": 0.0, "chirp": 0.0,
	"throw": 0.2, "grip": 0.24, "uplift": 0.34, "shove": 0.42, "sprint": 0.5, "kick": 0.28, "dive": 0.45, "dig": 0.0,
	"toss_up": 0.34, "lift_slam": 0.24, "shell_ram": 0.4, "push_ball": 0.05, "sweep": 0.18, "skim_bite": 0.5, "tail_spray": 0.03, "blink": 0.0,
	"clasp_suck": 0.24, "submerge": 0.0, "powder": 0.0, "fold": 0.0, "swoop": 0.45, "drum": 0.0, "hop_kick": 0.4, "burrow": 0.0, "emerge": 0.1,
	"snatch": 0.3, "multi_sting": 0.26, "weave": 0.0, "tail_strike": 0.24, "roll": 0.45,
	"stag_clamp": 0.26, "horn_lift": 0.36, "wasp_sting": 0.34, "wasp_flurry": 0.3, "scorpion_sting": 0.22,
	"beetle_ram": 0.34, "beetle_bite": 0.2, "bombard": 0.0, "headstand_spray": 0.0, "beetle_probe": 0.22,
	"mantis_strike": 0.2, "mantis_clasp": 0.22, "mantis_pierce": 0.2, "hopper_kick": 0.08, "hopper_leap": 0.45, "hopper_bite": 0.2,
	"wing_beat": 0.25, "scale_dust": 0.0, "butterfly_sip": 0.2,
	"swim_ram": 0.45, "water_clasp": 0.24, "water_pierce": 0.24, "strider_skim": 0.5, "stick_lash": 0.12, "roller_ram": 0.34,
	"dragon_dive": 0.45, "ant_bite": 0.24, "ant_spray": 0.0, "earwig_pincer": 0.06, "spider_fang": 0.24, "spider_pounce": 0.48, "jump_pounce": 0.55,
	"centipede_coil": 0.22, "buzz_ram": 0.4}


static func handles(action: String) -> bool:
	return LENGTHS.has(action) or action in ["dash", "tired", "pose", "hover"]


## 一招用哪个动作：先看招名（SKILL_ACTIONS），再看特殊招、手法；fallback 是都对不上时用的。
static func action_for(skill_id: String, move: String, special: String = "", fallback: String = "pinch") -> String:
	if SKILL_ACTIONS.has(skill_id): return str(SKILL_ACTIONS[skill_id])
	if special != "" and SPECIAL_ACTIONS.has(special): return str(SPECIAL_ACTIONS[special])
	return str(MOVE_ACTIONS.get(move, fallback))


## 通用动作换成这只虫自己的打法：先看虫名的专属动作，再看体形；都没有就原样。
static func for_body(action: String, kind: String, species: String = "") -> String:
	if action == "": return action
	var own: Dictionary = SPECIES_ACTIONS.get(species, {})
	if own.has(action): return str(own[action])
	return str(BODY_ACTIONS.get(kind, {}).get(action, action))


static func length(action: String) -> float:
	return float(LENGTHS.get(action, 0.5))


static func pose(rig, action: String, t: float) -> bool:
	var u := clampf(t / length(action), 0.0, 1.0)
	if rig.curves_enabled:
		var curve_path := str(rig.layout.get("move_curves", {}).get(action, ""))
		if curve_path != "":
			var profile: Resource = _load_curves(curve_path)
			if profile != null:
				_pose_curve(rig, profile, u, t)
				return true
	match action:
		"pinch": _pinch(rig, u)
		"butt": _butt(rig, u)
		"stab": _stab(rig, u)
		"slash": _slash(rig, u)
		"fan": _fan(rig, u)
		"spray": _spray(rig, u)
		"silk": _silk(rig, u)
		"glow": _glow(rig, u)
		"chirp": _chirp(rig, u)
		"dodge": _dodge(rig, u)
		"turn": _turn(rig, u)
		"fired_up": _fired_up(rig, u)
		"throw": _throw(rig, u)
		"grip": _grip(rig, u)
		"uplift": _uplift(rig, u)
		"shove": _shove(rig, u)
		"sprint": _sprint(rig, u)
		"kick": _kick(rig, u)
		"dive": _dive(rig, u)
		"dig": _dig(rig, u)
		"tuck": _tuck(rig, u)
		"still": _still(rig, u)
		"eyespot": _eyespot(rig, u)
		"toss_up": _toss_up(rig, u)
		"lift_slam": _lift_slam(rig, u)
		"shell_ram": _shell_ram(rig, u)
		"push_ball": _push_ball(rig, u)
		"sweep": _sweep(rig, u)
		"skim_bite": _skim_bite(rig, u)
		"tail_spray": _tail_spray(rig, u)
		"blink": _blink(rig, u)
		"clasp_suck": _clasp_suck(rig, u)
		"submerge": _submerge(rig, u)
		"powder": _powder(rig, u)
		"fold": _fold(rig, u)
		"swoop": _swoop(rig, u)
		"drum": _drum(rig, u)
		"hop_kick": _hop_kick(rig, u)
		"burrow": _burrow(rig, u)
		"emerge": _emerge(rig, u)
		"snatch": _snatch(rig, u)
		"multi_sting": _multi_sting(rig, u)
		"weave": _weave(rig, u)
		"tail_strike": _tail_strike(rig, u)
		"roll": _roll(rig, u)
		"stag_clamp": _stag_clamp(rig, u)
		"horn_lift": _horn_lift(rig, u)
		"wasp_sting": _wasp_sting(rig, u, [0.36])
		"wasp_flurry": _wasp_sting(rig, u, [0.24, 0.47, 0.7])
		"scorpion_sting": _scorpion_sting(rig, u)
		"beetle_ram": _beetle_ram(rig, u)
		"beetle_bite": _beetle_bite(rig, u)
		"bombard": _bombard(rig, u)
		"headstand_spray": _headstand_spray(rig, u)
		"beetle_probe": _beetle_probe(rig, u)
		"mantis_strike": _mantis_strike(rig, u)
		"mantis_clasp": _mantis_clasp(rig, u)
		"mantis_pierce": _mantis_clasp(rig, u, true)
		"hopper_kick": _hopper_kick(rig, u)
		"hopper_leap": _hopper_leap(rig, u)
		"hopper_bite": _hopper_bite(rig, u)
		"wing_beat": _wing_beat(rig, u)
		"scale_dust": _scale_dust(rig, u)
		"butterfly_sip": _butterfly_sip(rig, u)
		"dragon_dive": _dragon_dive(rig, u)
		"ant_bite": _ant_bite(rig, u)
		"ant_spray": _ant_spray(rig, u)
		"earwig_pincer": _earwig_pincer(rig, u)
		"spider_fang": _spider_fang(rig, u)
		"spider_pounce": _spider_pounce(rig, u)
		"jump_pounce": _spider_pounce(rig, u, true)
		"centipede_coil": _centipede_coil(rig, u)
		"buzz_ram": _buzz_ram(rig, u)
		"swim_ram": _swim_ram(rig, u)
		"water_clasp": _water_clasp(rig, u)
		"water_pierce": _water_clasp(rig, u, true)
		"strider_skim": _strider_skim(rig, u)
		"stick_lash": _stick_lash(rig, u)
		"roller_ram": _roller_ram(rig, u)
		"hover": _hover(rig, t)
		"dash": _dash(rig, t)
		"tired": _tired(rig, t)
		"pose": _victory(rig, t)
		_: return false
	return true


static func _load_curves(path: String) -> Resource:
	if _curve_cache.has(path): return _curve_cache[path]
	if not ResourceLoader.exists(path):
		_curve_cache[path] = null
		return null
	var res := ResourceLoader.load(path)
	_curve_cache[path] = res
	return res


static func _pose_curve(rig, profile, u: float, t: float) -> void:
	rig.Motion.alive(rig, t, 0.3)
	var lunge_y: float = MoveCurves.sample(profile.lunge_y, u, 0.0)
	var body_lift: float = MoveCurves.sample(profile.body_lift, u, 0.0)
	var squash_x: float = MoveCurves.sample(profile.squash_x, u, 0.0)
	var twist: float = MoveCurves.sample(profile.body_twist, u, 0.0)
	var head_yaw: float = MoveCurves.sample(profile.head_yaw, u, 0.0)
	var head_thrust: float = MoveCurves.sample(profile.head_thrust, u, 0.0)
	var jaw_l: float = MoveCurves.sample(profile.jaw_left, u, 0.0)
	var jaw_r: float = MoveCurves.sample(profile.jaw_right, u, 0.0)
	var brace: float = MoveCurves.sample(profile.leg_brace, u, 0.0)
	var wing_flare: float = MoveCurves.sample(profile.wing_flare, u, 0.0)
	var ant_pitch: float = MoveCurves.sample(profile.antenna_pitch, u, 0.0)

	var sx: float = maxf(0.5, 1.0 + squash_x)
	var sy: float = 1.0 / sx
	var lift_scale: float = 1.0 + body_lift
	rig.body.position.y += lunge_y
	rig.body.scale = rig.body.scale * Vector2(sx * lift_scale, sy * lift_scale)
	rig.body.rotation += twist

	var up_amt: float = maxf(0.0, body_lift)
	var down_amt: float = maxf(0.0, -body_lift)
	if up_amt > 0.0:
		rig.shadow.scale = Vector2.ONE * maxf(0.5, 1.0 - 1.6 * up_amt)
		rig.shadow.modulate.a = clampf(1.0 - 1.8 * up_amt, 0.35, 1.0)
		rig.shadow.position = Vector2(0.0, 26.0 * up_amt)
		rig.abdomen.scale.y *= maxf(0.65, 1.0 - 0.65 * up_amt)
	elif down_amt > 0.0:
		rig.shadow.scale = Vector2.ONE * (1.0 + 0.4 * down_amt)

	rig.head.rotation += head_yaw
	rig.head.position.y += head_thrust - 6.0 * up_amt
	rig.jaw(-1, jaw_l)
	rig.jaw(1, jaw_r)
	rig.head.set_meta("ant", ant_pitch)

	if brace < -0.001:
		var c: float = -brace
		for leg in rig.legs.values():
			var idx: int = int(leg.get_meta("i"))
			if leg.get_meta("last"): rig.leg_set(leg, 12.0 * c, 14.0 * c)
			elif idx == 0: rig.leg_set(leg, -8.0 * c, 18.0 * c)
			else: rig.leg_set(leg, 3.0 * c, 15.0 * c)
	elif brace > 0.001:
		var r: float = brace
		for leg in rig.legs.values():
			var idx: int = int(leg.get_meta("i"))
			if leg.get_meta("last"): rig.leg_set(leg, 26.0 * r, -12.0 * r)
			elif idx == 0: rig.leg_set(leg, -12.0 * r, 22.0 * r, 0.6 * clampf(r, 0.0, 1.0))
			else: rig.leg_set(leg, 6.0 * r, 6.0 * r)

	if wing_flare > 0.005:
		rig.wings_open(wing_flare, 0.0)
	rig._curve_25d = Vector3(
		MoveCurves.sample(profile.pitch_deg, u, 0.0),
		MoveCurves.sample(profile.roll_deg, u, 0.0),
		MoveCurves.sample(profile.front_leg_lift, u, 0.0)
	)


## 有捕捉足的虫（螳螂类）出击时镰的动法：前摇折紧，发力那一拍（at）三节甩开伸到最前，紧接着刀扣回来抓住，最后收回折好。
static func _claw_strike(rig, u: float, at: float) -> void:
	if str(rig.look.get("horn", {}).get("kind", "")) != "claw": return
	var reach := 0.0; var grab := 0.0
	if u < at: reach = -0.25 * u / at
	elif u < at + 0.07: reach = lerpf(-0.25, 1.0, (u - at) / 0.07)
	elif u < at + 0.2: reach = 1.0; grab = (u - at - 0.07) / 0.13
	else:
		var back := clampf((u - at - 0.2) / (0.8 - at), 0.0, 1.0)
		reach = 1.0 - back; grab = 1.0 - back
	rig.Motion.claws(rig, reach, grab)


## 夹击（主管 2026-11-10 转用户意见：要有前冲和收回，合上那一下要快、有顿挫）：
## 前摇（到 0.35）：颚越张越大，身子往后坐、压低；发力（0.35～0.41）：整只前冲拉长，颚极快合上（左片先、右片晚半拍）；
## 顿（0.41～0.5）：合死了定住，身子压扁一下；甩头两下（0.5～0.8）；松开、退回原位并过头一点再站稳（0.8～1）。
static func _pinch(rig, u: float) -> void:
	rig._crawl(u * 0.5)
	var m = rig.Motion
	if u < 0.35:
		var k: float = m.smooth(u / 0.35)
		rig.jaw(-1, -12.0 - 40.0 * k); rig.jaw(1, -12.0 - 40.0 * minf(1.0, k * 1.15))
		rig.body.position.y = 5.0 * k
		rig.body.scale = Vector2(1.0 + 0.05 * k, 1.0 - 0.05 * k)
		rig.head.position.y += 2.0 * k
		rig.head.set_meta("ant", -22.0 * k)
	elif u < 0.41:
		var k2 := (u - 0.35) / 0.06
		rig.jaw(-1, lerpf(-52.0, 26.0, minf(1.0, k2 * 2.0)))
		rig.jaw(1, lerpf(-52.0, 26.0, clampf(k2 * 2.0 - 0.5, 0.0, 1.0)))
		rig.body.position.y = lerpf(5.0, -11.0, k2)
		rig.body.scale = Vector2(lerpf(1.05, 0.94, k2), lerpf(0.95, 1.1, k2))
		rig.head.position.y -= 3.0 * k2
		rig.head.set_meta("ant", -30.0)
	elif u < 0.5:
		var k3 := (u - 0.41) / 0.09
		rig._jaws(26.0)
		rig.body.position.y = -11.0 + 1.5 * k3
		rig.body.scale = Vector2(lerpf(0.94, 1.06, k3), lerpf(1.1, 0.95, k3)) # 撞上后压扁的一顿
		rig.head.position.y -= 3.0
		rig.head.set_meta("ant", -30.0 + 20.0 * k3)
	elif u < 0.8:
		var k4 := (u - 0.5) / 0.3
		rig._jaws(26.0 - 3.0 * absf(sin(k4 * TAU)))
		rig.body.position.y = -9.5
		rig.body.rotation = 0.24 * sin(k4 * TAU * 2.0) * (1.0 - 0.4 * k4)
		rig.head.rotation += 0.2 * sin(k4 * TAU * 2.0 + 0.5)
		rig.head.set_meta("ant", -14.0)
	else:
		var k5: float = m.smooth((u - 0.8) / 0.2)
		rig.jaw(-1, lerpf(26.0, -10.0, k5)); rig.jaw(1, lerpf(26.0, -10.0, k5))
		rig.body.position.y = lerpf(-9.5, 0.0, k5) + 1.5 * sin(k5 * PI)
		rig.head.set_meta("ant", -14.0 * (1.0 - k5))
	_claw_strike(rig, u, 0.35)


## 顶：头压低蓄力，再整只往前上方一挑（身体放大像抬起前半身），角往上扬。
static func _butt(rig, u: float) -> void:
	if u < 0.4:
		var k := u / 0.4
		rig._crouch(u)
		rig.head.position.y += 6.0 * k
		rig.body.scale = Vector2(1.05, 0.94)
	else:
		var k2 := sin(clampf((u - 0.4) / 0.45, 0.0, 1.0) * PI)
		rig.body.position.y = -9.0 * k2
		rig.body.scale = Vector2.ONE * (1.0 + 0.12 * k2)
		rig.head.position.y -= 7.0 * k2
		rig._jaws(-30.0 * k2)
		for leg in rig.legs.values():
			leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) + (20.0 if leg.get_meta("last") else -15.0) * k2)
	rig.head.set_meta("ant", -24.0)


## 刺：往后缩，再直直地猛刺出去（身子拉长），停一下收回。
static func _stab(rig, u: float) -> void:
	rig._idle(u)
	if u < 0.3:
		rig.body.position.y = 4.0 * u / 0.3
		rig.body.scale = Vector2(1.04, 0.95)
	elif u < 0.45:
		var k := (u - 0.3) / 0.15
		rig.body.position.y = lerpf(4.0, -10.0, k)
		rig.body.scale = Vector2(lerpf(1.04, 0.9, k), lerpf(0.95, 1.14, k))
		rig.head.position.y -= 6.0 * k
	else:
		var k2 := (u - 0.45) / 0.55
		rig.body.position.y = lerpf(-10.0, 0.0, k2)
		rig.body.scale = Vector2(lerpf(0.9, 1.0, k2), lerpf(1.14, 1.0, k2))
		rig.head.position.y -= 6.0 * (1.0 - k2)
	rig._jaws(10.0)
	rig.head.set_meta("ant", -20.0)


## 斩：前肢（大颚、镰刀）高举，身子从一侧扭到另一侧横扫过去。
static func _slash(rig, u: float) -> void:
	rig._idle(u)
	var swing := 0.0
	if u < 0.35: swing = -0.5 * u / 0.35
	elif u < 0.55: swing = lerpf(-0.5, 0.55, (u - 0.35) / 0.2)
	else: swing = lerpf(0.55, 0.0, (u - 0.55) / 0.45)
	rig.body.rotation = swing
	rig.body.position.y = -3.0 * sin(u * PI)
	rig._jaws(-45.0 if u < 0.35 else (25.0 if u < 0.6 else 5.0))
	rig.head.set_meta("ant", -10.0)
	_claw_strike(rig, u, 0.35)


## 扇翅：前翅掀开、后翅大幅快速扇动，身子微微离地往后一顿。
static func _fan(rig, u: float) -> void:
	rig._idle(u)
	var k := sin(u * PI)
	var flap := sin(TAU * u * 9.0)
	for s in rig.wings:
		if rig.look.get("wings", {}).get("kind", "") == "membrane" or rig.spread: rig.wings[s].scale.x = s * (0.6 + 0.4 * flap)
		else: rig.wings[s].rotation = s * deg_to_rad(-40.0 * k)
	for s in rig.hind:
		rig.hind[s].visible = k > 0.15
		rig.hind[s].scale.x = s * (0.45 + 0.5 * k * (0.5 + 0.5 * flap))
		if not rig.layout.is_empty() and not rig.spread: rig.hind[s].rotation = s * deg_to_rad(-55.0)
	rig.body.position.y = 3.0 * k
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.15 * k)
	rig.head.set_meta("ant", 20.0 * k)


## 喷液：腹部一缩一缩往前挤，头往后仰，最后猛地一喷身子往后一顿。
static func _spray(rig, u: float) -> void:
	rig._idle(u)
	if u < 0.4:
		rig.abdomen.scale.y = 1.0 + 0.12 * u / 0.4
		rig.head.position.y += 5.0 * u / 0.4
	else:
		var k := sin(clampf((u - 0.4) / 0.35, 0.0, 1.0) * PI)
		rig.abdomen.scale.y = 1.12 - 0.25 * k
		rig.body.position.y = 4.0 * k
		rig._jaws(-35.0 * k)
	rig.head.set_meta("ant", -12.0)


## 吐丝：前半身抬起左右摆，腿轮流往回拉丝。
static func _silk(rig, u: float) -> void:
	rig._idle(u)
	rig.body.rotation = 0.12 * sin(u * TAU * 2.0)
	rig.body.position.y = -3.0 * sin(u * PI)
	for leg in rig.legs.values():
		var s = leg.get_meta("s"); var i = leg.get_meta("i")
		if i == 0: leg.rotation = s * deg_to_rad(rig._base(leg) - 25.0 + 20.0 * sin(u * TAU * 3.0 + (0.0 if s > 0 else PI)))
	rig._jaws(-20.0)
	rig.head.set_meta("ant", 10.0 * sin(u * TAU * 4.0))


## 发光：伏低不动，身子一下下鼓起（光由特效画）。
static func _glow(rig, u: float) -> void:
	rig._crouch(u)
	var k := sin(u * PI)
	rig.body.scale = Vector2.ONE * (1.0 + 0.08 * k * (0.6 + 0.4 * sin(u * TAU * 4.0)))
	rig.abdomen.scale.y = 1.0 + 0.15 * k
	rig.head.set_meta("ant", 30.0 * k)


## 鸣叫：蟋蟀螽斯抬翅摩擦、蝉鼓腹，见 Motion.sing。
static func _chirp(rig, u: float) -> void:
	rig._idle(u)
	rig.Motion.sing(rig, sin(u * PI), u * LENGTHS["chirp"])


## 闪躲：一下往侧面弹开，身子侧倾，腿撑开。
static func _dodge(rig, u: float) -> void:
	var k := sin(clampf(u / 0.6, 0.0, 1.0) * PI * 0.5) * (1.0 - maxf(0.0, (u - 0.6) / 0.4))
	rig.body.position.x = 14.0 * k
	rig.body.rotation = 0.35 * k
	for leg in rig.legs.values():
		leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) * 1.2)
		leg.scale.x = leg.get_meta("s") * 1.1
	rig._jaws(-25.0)
	rig.head.set_meta("ant", -25.0 * k)


## 急转身：身子先甩出去，腿往一边刨。
static func _turn(rig, u: float) -> void:
	rig._crawl(u * 2.0)
	rig.body.rotation = 0.45 * sin(u * PI) * (1.0 - u * 0.5)
	rig.body.scale = Vector2(1.04, 0.97)


## 冲刺：贴着地面快速爬，腿频率加倍，触角往后贴。
static func _dash(rig, t: float) -> void:
	rig._crawl(t * 3.2)
	rig.body.scale = Vector2(0.97, 1.04)
	rig.head.set_meta("ant", -28.0)
	rig._jaws(-18.0)


## 疲劳：爬得慢、腹部大口起伏喘气，头低下来，触角耷拉。
static func _tired(rig, t: float) -> void:
	rig._crawl(t * 0.45)
	rig.abdomen.scale.y = 1.0 + 0.11 * sin(TAU * t * 1.8)
	rig.body.scale = Vector2(1.0 + 0.02 * sin(TAU * t * 1.8), 1.0)
	rig.head.position.y += 2.5
	rig.head.set_meta("ant", 30.0 + 6.0 * sin(TAU * t * 0.7))
	rig._jaws(-6.0)


## 引草后斗志高涨：大颚连着咔咔开合，身子一抖一抖。
static func _fired_up(rig, u: float) -> void:
	rig._idle(u)
	rig._jaws(-40.0 * absf(sin(u * PI * 4.0)))
	rig.body.position.y = -2.0 * absf(sin(u * PI * 6.0))
	rig.body.scale = Vector2.ONE * (1.0 + 0.04 * sin(u * PI))
	rig.head.set_meta("ant", -20.0 + 20.0 * sin(u * TAU * 3.0))


## 胜利亮相：撑着威吓的架势一下一下往上挺，按体形举颚、昂角、举镰展翅、扇翅、鸣叫，见 Motion.win。
static func _victory(rig, t: float) -> void:
	rig.Motion.win(rig, t)


## 甩（夹摔）：张颚扑上去夹住，整只猛地一拧把对方甩出去，再转回来。
static func _throw(rig, u: float) -> void:
	rig._crawl(u * 0.6)
	if u < 0.3:
		rig._jaws(-48.0 * u / 0.3)
		rig.body.position.y = -4.0 * u / 0.3
	elif u < 0.4:
		rig._jaws(lerpf(-48.0, 24.0, (u - 0.3) / 0.1))
		rig.body.position.y = -5.0
	else:
		var k := (u - 0.4) / 0.6
		rig._jaws(24.0 - 30.0 * maxf(0.0, (k - 0.6) / 0.4))
		rig.body.rotation = -1.0 * sin(minf(1.0, k / 0.45) * PI * 0.5) * (1.0 - maxf(0.0, (k - 0.45) / 0.55))
		rig.body.scale = Vector2.ONE * (1.0 + 0.1 * sin(k * PI))
		rig.body.position.y = lerpf(-5.0, 0.0, k)
	rig.head.set_meta("ant", -20.0)


## 夹住不放（钳制、双镰锁、抱击）：扑上去合拢，然后压低身子一下一下使劲，前足往里收。
static func _grip(rig, u: float) -> void:
	rig._idle(u)
	var close := clampf(u / 0.25, 0.0, 1.0)
	rig._jaws(lerpf(-45.0, 22.0, close))
	rig.body.position.y = -4.0 * close
	if u > 0.25:
		var squeeze := absf(sin((u - 0.25) * TAU * 3.0))
		rig.body.scale = Vector2(1.0 + 0.03 * squeeze, 1.0 - 0.04 * squeeze)
		rig.body.rotation = 0.05 * sin((u - 0.25) * TAU * 6.0)
	for leg in rig.legs.values():
		if leg.get_meta("i") == 0: leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) - 28.0 * close)
	rig.head.set_meta("ant", -14.0)


## 上挑（挑角、千钧角）：头压到最低蓄力，猛地往上一挑并顶住一会儿，后足撑直。
static func _uplift(rig, u: float) -> void:
	if u < 0.35:
		var k := u / 0.35
		rig._crouch(u)
		rig.head.position.y += 8.0 * k
		rig.body.scale = Vector2(1.06, 0.92)
		rig._jaws(-10.0 * k)
	else:
		var k2 := clampf((u - 0.35) / 0.12, 0.0, 1.0) * (1.0 - maxf(0.0, (u - 0.75) / 0.25))
		rig.body.position.y = -12.0 * k2
		rig.body.scale = Vector2.ONE * (1.0 + 0.16 * k2)
		rig.head.position.y -= 10.0 * k2
		rig._jaws(-36.0 * k2)
		for leg in rig.legs.values():
			leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) + (26.0 if leg.get_meta("last") else -12.0) * k2)
	rig.head.set_meta("ant", -26.0)


## 顶着推（角推）：低头抵住，腿飞快地蹬地，一步一步往前拱。
static func _shove(rig, u: float) -> void:
	rig._crawl(u * 4.0)
	var k := sin(u * PI)
	rig.head.position.y += 4.0 * k
	rig.body.scale = Vector2(1.0 + 0.05 * k, 1.0 - 0.05 * k)
	rig.body.position.y = -6.0 * u * (1.0 - maxf(0.0, (u - 0.8) / 0.2)) - 1.5 * absf(sin(u * TAU * 4.0))
	rig._jaws(-12.0)
	rig.head.set_meta("ant", -30.0)


## 疾冲（疾驰咬、划水冲、振翅冲）：贴地窜出去，身子拉长，到头咬一口。
static func _sprint(rig, u: float) -> void:
	rig._crawl(u * 5.0)
	rig.body.scale = Vector2(0.94, 1.1) if u < 0.7 else Vector2(lerpf(0.94, 1.0, (u - 0.7) / 0.3), lerpf(1.1, 1.0, (u - 0.7) / 0.3))
	rig.body.position.y = -8.0 * sin(clampf(u / 0.7, 0.0, 1.0) * PI * 0.5) * (1.0 - maxf(0.0, (u - 0.7) / 0.3))
	rig._jaws(-32.0 if u < 0.6 else lerpf(-32.0, 20.0, minf(1.0, (u - 0.6) / 0.1)))
	rig.head.set_meta("ant", -32.0)


## 后腿蹬：一下转过身去，后足收紧再猛地蹬直，然后转回来。
static func _kick(rig, u: float) -> void:
	rig._idle(u)
	var turn := clampf(u / 0.3, 0.0, 1.0) if u < 0.6 else 1.0 - clampf((u - 0.6) / 0.4, 0.0, 1.0)
	rig.body.rotation = PI * 0.92 * turn
	var out := 0.0
	if u > 0.3 and u < 0.6: out = sin((u - 0.3) / 0.3 * PI)
	rig.body.position.y = 5.0 * out
	for leg in rig.legs.values():
		if leg.get_meta("last"):
			leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) + (-25.0 * turn + 55.0 * out))
			leg.scale.x = leg.get_meta("s") * (1.0 + 0.35 * out)
	rig.head.set_meta("ant", 10.0)


## 俯冲（空中扑击）：振翅飞起（越高越大、影子越小），收翅砸下来。
static func _dive(rig, u: float) -> void:
	if u < 0.5:
		rig._fly(u * 1.6)
		var k := sin(u / 0.5 * PI * 0.5)
		rig.body.scale = Vector2.ONE * (1.0 + 0.28 * k)
		rig.shadow.scale = Vector2.ONE * (1.0 - 0.4 * k)
		rig.body.position.y = 4.0 * k
	else:
		var k2 := clampf((u - 0.5) / 0.15, 0.0, 1.0)
		var settle := clampf((u - 0.65) / 0.35, 0.0, 1.0)
		rig._idle(u)
		rig.body.scale = Vector2.ONE * (lerpf(1.28, 0.94, k2) + 0.06 * settle)
		rig.shadow.scale = Vector2.ONE * lerpf(0.6, 1.0, k2)
		rig.body.position.y = lerpf(4.0, -11.0, k2) * (1.0 - settle)
		rig._jaws(-30.0 * (1.0 - settle))
	rig.head.set_meta("ant", -22.0)


## 刨土（刨土扬沙）：身子往后坐，两只前足轮流飞快地往前刨。
static func _dig(rig, u: float) -> void:
	rig._idle(u)
	var k := sin(u * PI)
	rig.body.position.y = 3.0 * k
	rig.head.position.y += 3.0 * k
	for leg in rig.legs.values():
		if leg.get_meta("i") == 0:
			var s = leg.get_meta("s")
			leg.rotation = s * deg_to_rad(rig._base(leg) - 20.0 + 34.0 * k * sin(u * TAU * 7.0 + (0.0 if s > 0 else PI)))
	rig.head.set_meta("ant", 24.0 * k)


## 缩成一团（缩壳、卷球、护肢）：腿和触角收到身下，头缩进去，整只缩小一圈，快结束时再伸开。
static func _tuck(rig, u: float) -> void:
	var k := clampf(u / 0.25, 0.0, 1.0) * (1.0 - clampf((u - 0.85) / 0.15, 0.0, 1.0))
	rig.body.scale = Vector2.ONE * (1.0 - 0.1 * k)
	rig.abdomen.scale.y = 1.0 - 0.14 * k
	rig.head.position.y += 6.0 * k
	for leg in rig.legs.values():
		leg.scale.x = leg.get_meta("s") * (1.0 - 0.55 * k)
		leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) * (1.0 - 0.5 * k))
	rig._jaws(18.0 * k)
	rig.head.set_meta("ant", 55.0 * k)


## 静伏：伏低，一动不动，只有触角偶尔抖一下。
static func _still(rig, u: float) -> void:
	rig._crouch(0.0)
	rig.body.scale = Vector2(1.03, 0.96)
	rig._jaws(0.0)
	rig.head.set_meta("ant", 40.0 + (8.0 * sin(u * TAU * 6.0) if u > 0.45 and u < 0.6 else 0.0))


## 亮假眼（假眼纹）：翅膀猛地张开亮出眼斑，撑住不动，身子挺起来。
static func _eyespot(rig, u: float) -> void:
	rig._idle(u)
	var k := clampf(u / 0.15, 0.0, 1.0) * (1.0 - clampf((u - 0.85) / 0.15, 0.0, 1.0))
	for s in rig.wings:
		if rig.look.get("wings", {}).get("kind", "") == "membrane" or rig.spread: rig.wings[s].scale.x = s * (1.0 + 0.12 * k)
		else: rig.wings[s].rotation = s * deg_to_rad(-62.0 * k)
	for s in rig.hind:
		rig.hind[s].visible = k > 0.1
		rig.hind[s].scale.x = s * (0.5 + 0.5 * k)
	rig.body.scale = Vector2.ONE * (1.0 + 0.1 * k)
	rig.body.position.y = -2.0 * k
	rig.head.set_meta("ant", -30.0 * k)


# ---------- 三层方案的新动作（2026-11-12，斗虫三层方案第六节“约 22 个骨架动作”） ----------
# 都只由进度 u（0～1）决定姿态；发力那一拍见 STRIKE_AT，往前扑多远见 REACH。哪一招用哪个动作见 SKILL_ACTIONS。

## 上挑甩飞（角斗类：掀翻、叉角挑飞）：头压到贴地蓄力，猛地往上挑、身子一拧把对手甩到身后，再落回来。
static func _toss_up(rig, u: float) -> void:
	if u < 0.38:
		var k: float = rig.Motion.smooth(u / 0.38)
		rig._crouch(u)
		rig.head.position.y += 10.0 * k
		rig.body.scale = Vector2(1.08, 0.9)
		rig._jaws(-12.0 * k)
	else:
		var up := clampf((u - 0.38) / 0.1, 0.0, 1.0)
		var fling := clampf((u - 0.5) / 0.22, 0.0, 1.0)
		var back := clampf((u - 0.75) / 0.25, 0.0, 1.0)
		rig.body.position.y = -16.0 * up * (1.0 - back)
		rig.body.scale = Vector2.ONE * (1.0 + 0.2 * up * (1.0 - back))
		rig.body.rotation = -0.7 * sin(fling * PI) * (1.0 - back)
		rig.head.position.y -= 12.0 * up * (1.0 - back)
		rig._jaws(-40.0 * up * (1.0 - back))
		for leg in rig.legs.values():
			leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) + (30.0 if leg.get_meta("last") else -14.0) * up * (1.0 - back))
	rig.head.set_meta("ant", -30.0)


## 钳举砸下（双戟钳举、锁颚）：扑上去夹住，整只挺起把对手举高，停一下，再狠狠砸下去，压扁一下后松开。
static func _lift_slam(rig, u: float) -> void:
	rig._idle(u)
	var close := clampf(u / 0.2, 0.0, 1.0)
	rig._jaws(lerpf(-48.0, 24.0, close) if u < 0.8 else lerpf(24.0, -10.0, (u - 0.8) / 0.2))
	if u < 0.2: rig.body.position.y = -4.0 * close
	elif u < 0.55:
		var k: float = rig.Motion.smooth((u - 0.2) / 0.35)
		rig.body.position.y = -4.0 - 14.0 * k
		rig.body.scale = Vector2.ONE * (1.0 + 0.18 * k)
		rig.head.position.y -= 8.0 * k
	elif u < 0.66:
		var k2 := (u - 0.55) / 0.11
		rig.body.position.y = lerpf(-18.0, 6.0, k2)
		rig.body.scale = Vector2(lerpf(1.18, 1.1, k2), lerpf(1.18, 0.86, k2))
	else:
		var k3: float = rig.Motion.smooth((u - 0.66) / 0.34)
		rig.body.position.y = lerpf(6.0, 0.0, k3)
		rig.body.scale = Vector2(lerpf(1.1, 1.0, k3), lerpf(0.86, 1.0, k3))
	for leg in rig.legs.values():
		if leg.get_meta("i") == 0: leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) - 24.0 * close)
	rig.head.set_meta("ant", -20.0)


## 缩壳弹撞（坚壳类：缩壳反撞）：腿脚收进壳下缩成一团，壳一震，猛地弹出去撞，再伸开。
static func _shell_ram(rig, u: float) -> void:
	if u < 0.38:
		_tuck(rig, u / 0.38 * 0.5)
		rig.body.scale *= 1.0 + 0.04 * sin(u / 0.38 * TAU * 3.0) * clampf((u - 0.25) / 0.13, 0.0, 1.0)
	else:
		var go := clampf((u - 0.38) / 0.12, 0.0, 1.0)
		var back := clampf((u - 0.6) / 0.4, 0.0, 1.0)
		rig._crawl(u * 2.0)
		rig.body.scale = Vector2(lerpf(0.9, 0.92, go), lerpf(0.9, 1.14, go)).lerp(Vector2.ONE, back)
		rig.body.position.y = -10.0 * go * (1.0 - back)
		rig._jaws(-18.0 * (1.0 - back))
	rig.head.set_meta("ant", 40.0 * (1.0 - clampf((u - 0.5) / 0.3, 0.0, 1.0)))


## 推粪球（圣甲虫）：转过身去头抵地，后足一下一下往后推球。
static func _push_ball(rig, u: float) -> void:
	var turn := clampf(u / 0.2, 0.0, 1.0) * (1.0 - clampf((u - 0.85) / 0.15, 0.0, 1.0))
	rig._crawl(u * 3.0)
	rig.body.rotation = PI * 0.95 * turn
	rig.head.position.y += 6.0 * turn
	var shove := absf(sin(u * TAU * 3.0)) * turn
	for leg in rig.legs.values():
		if leg.get_meta("last"):
			leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) + 40.0 * shove)
			leg.scale.x = leg.get_meta("s") * (1.0 + 0.3 * shove)
	rig.body.position.y = 2.0 * shove
	rig.head.set_meta("ant", 30.0 * turn)


## 长臂横扫（长臂扫、甩颈）：前足（长颈）往一边收，整只猛地横甩过去，扫完回正。
static func _sweep(rig, u: float) -> void:
	rig._idle(u)
	var wind := clampf(u / 0.35, 0.0, 1.0)
	var swing := clampf((u - 0.35) / 0.15, 0.0, 1.0)
	var back := clampf((u - 0.65) / 0.35, 0.0, 1.0)
	var a := lerpf(-0.45 * wind, 0.55, swing) * (1.0 - back)
	rig.body.rotation = a
	rig.head.rotation += 0.4 * a
	for leg in rig.legs.values():
		if leg.get_meta("i") == 0:
			leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) - 30.0 + 50.0 * swing * (1.0 - back))
			leg.scale.x = leg.get_meta("s") * (1.0 + 0.25 * swing * (1.0 - back))
	rig.head.set_meta("ant", -20.0)


## 贴地疾跑掠咬（疾走类：疾驰连咬、追猎）：贴地窜出去，掠过时连咬两口，跑开。
static func _skim_bite(rig, u: float) -> void:
	rig._crawl(u * 6.0)
	rig.body.scale = Vector2(0.93, 1.1)
	rig.body.position.y = -7.0 * sin(clampf(u / 0.8, 0.0, 1.0) * PI)
	var bite := 0.0
	for at in [0.45, 0.6]:
		if u > at and u < at + 0.1: bite = sin((u - at) / 0.1 * PI)
	rig._jaws(lerpf(-34.0, 22.0, bite))
	rig.head.set_meta("ant", -34.0)


## 翘腹喷射（喷液类：喷臭液、倒立喷雾、毒液灼，臭气弹）：头往下压、腹部翘起憋一下，猛地一喷，身子往前一顿。
static func _tail_spray(rig, u: float) -> void:
	rig._idle(u)
	if u < 0.4:
		var k: float = rig.Motion.smooth(u / 0.4)
		rig.head.position.y += 6.0 * k
		rig.abdomen.scale.y = 1.0 + 0.2 * k
		rig.abdomen.position.y -= 6.0 * k
		rig.body.scale = Vector2(1.0, 1.0 + 0.04 * k)
	else:
		var k2 := sin(clampf((u - 0.4) / 0.3, 0.0, 1.0) * PI)
		var rest := clampf((u - 0.7) / 0.3, 0.0, 1.0)
		rig.abdomen.scale.y = lerpf(1.2, 0.9, k2) * (1.0 - rest) + rest
		rig.abdomen.position.y -= 6.0 * (1.0 - rest)
		rig.body.position.y = -4.0 * k2
		rig.head.position.y += 6.0 * (1.0 - rest)
	rig.head.set_meta("ant", 20.0)


## 腹部明灭（萤光类：闪光、明灭、灯笼光、长鼻灯，狐火）：伏低，腹部一鼓一鼓亮三下，最后一下最大。
static func _blink(rig, u: float) -> void:
	rig._crouch(u)
	var pulse := 0.0
	for at in [0.1, 0.35, 0.6]:
		if u > at and u < at + 0.2: pulse = maxf(pulse, sin((u - at) / 0.2 * PI) * (1.4 if at == 0.6 else 1.0))
	rig.abdomen.scale = Vector2.ONE * (1.0 + 0.16 * pulse)
	rig.body.scale = Vector2.ONE * (1.0 + 0.04 * pulse)
	rig.head.set_meta("ant", 25.0 + 10.0 * pulse)


## 合抱扎吸（水虫类：抱住刺吸、注液，刺吸、悬停刺吸、刺喙注毒、呼吸管刺）：前足合抱住，头一下下往里扎，腹部跟着一吸一吸。
static func _clasp_suck(rig, u: float) -> void:
	rig._idle(u)
	var close := clampf(u / 0.22, 0.0, 1.0)
	for leg in rig.legs.values():
		if leg.get_meta("i") == 0: leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) - 34.0 * close)
	rig._jaws(lerpf(-30.0, 20.0, close))
	rig.body.position.y = -5.0 * close
	if u > 0.22:
		var suck := absf(sin((u - 0.22) * TAU * 2.5))
		rig.head.position.y -= 4.0 * suck
		rig.abdomen.scale.y = 1.0 + 0.1 * suck
	rig.head.set_meta("ant", -24.0)


## 潜下去（龙虱憋气）：腿收拢、整只往下沉变小（画面另把它淡掉），快结束时一冒头。
static func _submerge(rig, u: float) -> void:
	var k: float = rig.Motion.smooth(clampf(u / 0.5, 0.0, 1.0))
	var pop := clampf((u - 0.8) / 0.2, 0.0, 1.0)
	rig.body.scale = Vector2.ONE * (1.0 - 0.18 * k + 0.12 * sin(pop * PI))
	rig.body.position.y = 6.0 * k
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.3 * k)
	for leg in rig.legs.values():
		leg.scale.x = leg.get_meta("s") * (1.0 - 0.45 * k)
		leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) * (1.0 - 0.4 * k) + 10.0 * sin(u * TAU * 4.0))
	rig.head.set_meta("ant", 50.0 * k)


## 飘飞撒粉（蝶蛾类：撒鳞粉、霜粉，臭角）：扇着翅膀飘起来，左右轻摆，翅膀抖几下把粉撒下去。
static func _powder(rig, u: float) -> void:
	rig._fly(u * 1.2)
	var k := sin(u * PI)
	rig.body.scale = Vector2.ONE * (1.0 + 0.12 * k)
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.2 * k)
	rig.body.rotation = 0.18 * sin(u * TAU * 2.0)
	if u > 0.25 and u < 0.7:
		var shake := sin((u - 0.25) * TAU * 10.0)
		for s in rig.wings: rig.wings[s].scale.x = s * (0.8 + 0.2 * shake)
	rig.head.set_meta("ant", 15.0)


## 合翅落地（枯叶蝶合翅隐身）：翅膀慢慢合拢竖起，落下来伏着不动，像一片枯叶。
static func _fold(rig, u: float) -> void:
	rig._crouch(0.0)
	var k: float = rig.Motion.smooth(clampf(u / 0.4, 0.0, 1.0))
	for s in rig.wings:
		if rig.look.get("wings", {}).get("kind", "") == "membrane" or rig.spread: rig.wings[s].scale.x = s * (1.0 - 0.7 * k)
		else: rig.wings[s].rotation = 0.0
	for s in rig.hind:
		rig.hind[s].scale.x = s * (1.0 - 0.8 * k)
		rig.hind[s].visible = k < 0.9
	rig.body.scale = Vector2(1.0 - 0.06 * k, 1.0)
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.15 * k)
	rig.head.set_meta("ant", 45.0 * k)


## 盘旋（飞猎类常态飞行，循环）：翅膀一直扇，身子绕着小圈晃，忽高忽低。
static func _hover(rig, t: float) -> void:
	rig._fly(t)
	rig.body.rotation = 0.12 * sin(t * 1.7)
	rig.body.position = Vector2(3.0 * cos(t * 2.3), -3.0 + 3.0 * sin(t * 2.3))
	rig.shadow.scale = Vector2.ONE * (0.82 + 0.05 * sin(t * 2.3))
	rig.head.set_meta("ant", -10.0)


## 收翅俯冲拉起（飞猎类：空中扑击、点水回旋、金属闪翅）：振翅升高，收翅直扑下来，撞一下马上张翅拉起。
static func _swoop(rig, u: float) -> void:
	if u < 0.35:
		var k := sin(u / 0.35 * PI * 0.5)
		rig._fly(u * 2.0)
		rig.body.scale = Vector2.ONE * (1.0 + 0.3 * k)
		rig.shadow.scale = Vector2.ONE * (1.0 - 0.45 * k)
	elif u < 0.52:
		var k2 := (u - 0.35) / 0.17
		rig._idle(u)
		for s in rig.wings:
			if rig.look.get("wings", {}).get("kind", "") == "membrane" or rig.spread: rig.wings[s].scale.x = s * lerpf(1.0, 0.45, k2)
		rig.body.scale = Vector2(lerpf(1.3, 0.92, k2), lerpf(1.3, 1.12, k2))
		rig.shadow.scale = Vector2.ONE * lerpf(0.55, 1.0, k2)
		rig.body.position.y = -10.0 * k2
		rig._jaws(-30.0)
	else:
		var k3 := clampf((u - 0.52) / 0.3, 0.0, 1.0)
		var settle := clampf((u - 0.82) / 0.18, 0.0, 1.0)
		rig._fly(u * 2.0)
		rig.body.scale = Vector2.ONE * (lerpf(0.95, 1.15, sin(k3 * PI * 0.5)) * (1.0 - settle) + settle)
		rig.shadow.scale = Vector2.ONE * lerpf(1.0, 0.8, k3 * (1.0 - settle))
		rig.body.position.y = lerpf(-10.0, 0.0, k3)
	rig.head.set_meta("ant", -26.0)


## 鼓腹鸣叫（蝉类：蝉噪、聒噪、金声；鸣跳类：斗鸣、铃音、织机声、雷鸣）：腹部飞快地鼓动（蝉）或抬翅摩擦（蟋蟀），身子跟着微颤。
static func _drum(rig, u: float) -> void:
	rig._idle(u)
	var k := sin(u * PI)
	rig.Motion.sing(rig, k, u * LENGTHS["drum"])
	rig.abdomen.scale.y = 1.0 + 0.14 * k * absf(sin(u * TAU * 9.0))
	rig.body.position.x = 1.2 * k * sin(u * TAU * 14.0)
	rig.head.set_meta("ant", 18.0 * k)


## 蹲伏起跳蹬腿（鸣跳类：蹬腿跃击、蹬腿弹开、雪上跳；蛛类：跳扑、凝视飞扑）：蹲下蓄力，弹起扑出（越高越大、影子越小），落在对手身上后腿一蹬弹开。
static func _hop_kick(rig, u: float) -> void:
	if u < 0.3:
		var k: float = rig.Motion.smooth(u / 0.3)
		rig._crouch(u)
		rig.body.scale = Vector2(1.06, 0.9 + 0.0 * k)
		rig.body.position.y = 4.0 * k
		for leg in rig.legs.values():
			if leg.get_meta("last"): leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) - 20.0 * k)
	elif u < 0.55:
		var air := sin((u - 0.3) / 0.25 * PI)
		rig._idle(u)
		rig.body.scale = Vector2.ONE * (1.0 + 0.26 * air)
		rig.shadow.scale = Vector2.ONE * (1.0 - 0.4 * air)
		rig.body.position.y = -6.0 * air
		rig._jaws(-36.0)
		for leg in rig.legs.values():
			if leg.get_meta("last"): leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) + 30.0 * air)
	else:
		var out := sin(clampf((u - 0.55) / 0.2, 0.0, 1.0) * PI)
		var settle := clampf((u - 0.75) / 0.25, 0.0, 1.0)
		rig._idle(u)
		rig._jaws(lerpf(22.0, -6.0, settle))
		rig.body.position.y = 3.0 * out
		for leg in rig.legs.values():
			if leg.get_meta("last"):
				leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) + 50.0 * out)
				leg.scale.x = leg.get_meta("s") * (1.0 + 0.35 * out)
	rig.head.set_meta("ant", -22.0)


## 钻地（蝼蛄钻进土里）：前足飞快地往两边刨，整只一边转一边往下沉（画面另把它淡掉）。
static func _burrow(rig, u: float) -> void:
	_dig(rig, u)
	var k: float = rig.Motion.smooth(clampf((u - 0.2) / 0.8, 0.0, 1.0))
	rig.body.scale = Vector2.ONE * (1.0 - 0.35 * k)
	rig.body.rotation = 0.3 * sin(u * TAU * 3.0) * (1.0 - k)
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.6 * k)


## 拱出（蝼蛄从对手脚下钻出来）：从地里冒出来越拱越大，前足和颚张开把对手顶起来，再落稳。
static func _emerge(rig, u: float) -> void:
	var up: float = rig.Motion.smooth(clampf(u / 0.35, 0.0, 1.0))
	var settle := clampf((u - 0.6) / 0.4, 0.0, 1.0)
	rig._idle(u)
	rig.body.scale = Vector2.ONE * (lerpf(0.55, 1.18, up) * (1.0 - settle) + settle)
	rig.body.position.y = -10.0 * up * (1.0 - settle)
	rig.shadow.scale = Vector2.ONE * lerpf(0.4, 1.0, up)
	rig._jaws(-40.0 * up * (1.0 - settle))
	for leg in rig.legs.values():
		if leg.get_meta("i") == 0: leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) - 30.0 * up * (1.0 - settle))
	rig.head.set_meta("ant", -30.0)


## 举镰静伏突抓（伏击类：静伏突抓、小镰突刺）：前半身抬起、镰举在胸前一动不动，对手一进圈闪电般甩出去抓住，再收回。
static func _snatch(rig, u: float) -> void:
	rig._crouch(0.0)
	var hold := clampf(u / 0.15, 0.0, 1.0)
	rig.body.position.y = -3.0 * hold
	rig.body.scale = Vector2(1.0, 1.0 + 0.04 * hold)
	if str(rig.look.get("horn", {}).get("kind", "")) == "claw":
		var reach := -0.3 * hold; var grab := 0.0
		if u >= 0.4 and u < 0.47: reach = lerpf(-0.3, 1.0, (u - 0.4) / 0.07)
		elif u >= 0.47 and u < 0.62: reach = 1.0; grab = (u - 0.47) / 0.15
		elif u >= 0.62: reach = 1.0 - (u - 0.62) / 0.38; grab = reach
		rig.Motion.claws(rig, reach, grab)
	else:
		var strike := 0.0
		if u >= 0.4 and u < 0.55: strike = sin((u - 0.4) / 0.15 * PI)
		rig._jaws(lerpf(-40.0 * hold, 26.0, strike))
		rig.body.position.y -= 8.0 * strike
	rig.head.set_meta("ant", 30.0 * (1.0 - clampf((u - 0.4) / 0.1, 0.0, 1.0)))


## 弯腹连螫（蜂类：飞刺连击、连螫、舍身螫，蜂刺连击）：腹部往前弯，连着往前扎三下，最后一下最狠。
static func _multi_sting(rig, u: float) -> void:
	rig._idle(u)
	var jab := 0.0
	var at_list := [0.2, 0.42, 0.64]
	for n in at_list.size():
		var at: float = at_list[n]
		if u > at and u < at + 0.16: jab = maxf(jab, sin((u - at) / 0.16 * PI) * (1.3 if n == 2 else 1.0))
	rig.abdomen.scale.y = 1.0 - 0.18 * minf(1.0, u / 0.15) + 0.22 * jab
	rig.body.position.y = -7.0 * jab
	rig.body.scale = Vector2(1.0, 1.0 + 0.05 * jab)
	rig.head.set_meta("ant", -18.0)


## 吐丝布网（络新妇：金丝大网、织网）：原地慢慢转一圈，腹部抬着，后足轮流往外拉丝。
static func _weave(rig, u: float) -> void:
	rig._idle(u)
	rig.body.rotation = TAU * rig.Motion.smooth(u) * 0.9
	rig.abdomen.scale.y = 1.05
	for leg in rig.legs.values():
		if leg.get_meta("last") or int(leg.get_meta("i")) == 2:
			var s = leg.get_meta("s")
			leg.rotation = s * deg_to_rad(rig._base(leg) + 25.0 * sin(u * TAU * 4.0 + (0.0 if s > 0 else PI)))
	rig.head.set_meta("ant", 10.0)


## 钳住尾刺下扎（毒螫类：钳住尾刺、晶尾刺、毒颚缠身）：扑上去用钳（颚）夹住，腹部（尾）往上卷起，从上面狠狠扎下去。
static func _tail_strike(rig, u: float) -> void:
	rig._idle(u)
	var close := clampf(u / 0.22, 0.0, 1.0)
	rig._jaws(lerpf(-46.0, 24.0, close) if u < 0.85 else lerpf(24.0, -8.0, (u - 0.85) / 0.15))
	for leg in rig.legs.values():
		if leg.get_meta("i") == 0: leg.rotation = leg.get_meta("s") * deg_to_rad(rig._base(leg) - 26.0 * close)
	var curl := clampf((u - 0.22) / 0.25, 0.0, 1.0)
	var stab := sin(clampf((u - 0.47) / 0.15, 0.0, 1.0) * PI)
	var back := clampf((u - 0.7) / 0.3, 0.0, 1.0)
	rig.abdomen.scale.y = lerpf(1.0, 0.62, curl) * (1.0 - back) + back + 0.4 * stab
	rig.abdomen.position.y -= 8.0 * curl * (1.0 - back)
	rig.body.position.y = -4.0 * close - 5.0 * stab
	rig.head.set_meta("ant", -24.0)


## 卷起滚动展开（卷甲类：卷球滚撞、滚球撞）：卷成一团，滚着转两圈撞过去，再展开站好。
static func _roll(rig, u: float) -> void:
	var curl := clampf(u / 0.2, 0.0, 1.0) * (1.0 - clampf((u - 0.8) / 0.2, 0.0, 1.0))
	_tuck(rig, 0.5 * curl)
	var spin := clampf((u - 0.2) / 0.55, 0.0, 1.0)
	rig.body.rotation = TAU * 2.0 * rig.Motion.smooth(spin)
	rig.body.scale = Vector2.ONE * (1.0 - 0.18 * curl)
	rig.body.position.y = -2.0 * absf(sin(spin * TAU * 2.0)) * curl


# ---------- 按体形分套的出招动作（2026-11-17 试做） ----------

## 锹形虫颚夹：侧头瞄准、两片大颚越张越开（左右错开），身子后坐；前冲时两颚交错猛合（左先右后），
## 夹住后整只挺起把对手抬离地面（放大），左右拧两下，再往一侧一甩松开，退回站稳。
static func _stag_clamp(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	if u < 0.33:
		var k: float = m.smooth(u / 0.33)
		rig.jaw(-1, -10.0 - 48.0 * k); rig.jaw(1, -10.0 - 48.0 * minf(1.0, k * 1.2))
		rig.head.rotation += 0.22 * k * sin(k * PI * 1.5)
		rig.body.position.y = 6.0 * k
		rig.body.scale = Vector2(1.05, 0.94)
		rig.head.set_meta("ant", -26.0 * k)
		for leg in rig.legs.values(): rig.leg_set(leg, 10.0 * k if leg.get_meta("last") else -6.0 * k, 12.0 * k)
	elif u < 0.4:
		var k2 := (u - 0.33) / 0.07
		rig.jaw(-1, lerpf(-58.0, 28.0, minf(1.0, k2 * 1.8)))
		rig.jaw(1, lerpf(-58.0, 28.0, clampf(k2 * 1.8 - 0.6, 0.0, 1.0)))
		rig.body.position.y = lerpf(6.0, -12.0, k2)
		rig.body.scale = Vector2(lerpf(1.05, 0.93, k2), lerpf(0.94, 1.12, k2))
		rig.head.set_meta("ant", -32.0)
	elif u < 0.78:
		var k3 := (u - 0.4) / 0.38
		var lift := sin(clampf(k3 / 0.4, 0.0, 1.0) * PI * 0.5)
		rig._jaws(28.0 - 3.0 * absf(sin(k3 * TAU * 1.5)))
		rig.body.position.y = -12.0 - 6.0 * lift
		rig.body.scale = Vector2.ONE * (1.0 + 0.14 * lift)
		rig.head.position.y -= 5.0 * lift
		rig.body.rotation = 0.3 * sin(k3 * TAU * 1.5) * lift
		rig.abdomen.scale.y *= 1.0 - 0.1 * lift # 前半身挺起，腹部看着短一点
		rig.head.set_meta("ant", -18.0)
		for leg in rig.legs.values():
			if leg.get_meta("last"): rig.leg_set(leg, 24.0 * lift, -10.0 * lift)
			elif int(leg.get_meta("i")) == 0: rig.leg_set(leg, -8.0, 20.0 * lift, 0.6 * lift)
	else:
		var k4: float = m.smooth((u - 0.78) / 0.22)
		var fling := sin(clampf(k4 / 0.4, 0.0, 1.0) * PI)
		rig.jaw(-1, lerpf(28.0, -20.0, minf(1.0, k4 * 2.0))); rig.jaw(1, lerpf(28.0, -14.0, minf(1.0, k4 * 2.0)))
		rig.body.rotation = -0.45 * fling
		rig.body.position.y = lerpf(-18.0, 0.0, k4)
		rig.body.scale = Vector2.ONE * lerpf(1.14, 1.0, k4)
		rig.head.set_meta("ant", -18.0 * (1.0 - k4))


## 独角仙角挑：低头把角铲到地面（头往前探、整只压扁），后足蹬直；发力时前半身猛地立起——前面放大、腹部透视变短、
## 头角往上翻，前足离地举着；在最高处顶住一顿，再落回压一下站稳。
static func _horn_lift(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var rear := 0.0
	if u < 0.4:
		var k: float = m.smooth(u / 0.4)
		rig.body.position.y = 4.0 * k
		rig.body.scale = Vector2(1.08 * (1.0 + 0.0 * k), 1.0 - 0.1 * k)
		rig.head.position.y -= 7.0 * k # 角往前铲
		rig.head.scale = Vector2.ONE * (1.0 - 0.06 * k) # 头低下去离镜头远一点
		rig.head.set_meta("ant", -12.0 * k)
		for leg in rig.legs.values():
			if leg.get_meta("last"): rig.leg_set(leg, 18.0 * k, -8.0 * k)
			else: rig.leg_set(leg, -6.0 * k, 16.0 * k)
	else:
		var up := clampf((u - 0.4) / 0.09, 0.0, 1.0)
		var down: float = m.smooth(clampf((u - 0.74) / 0.18, 0.0, 1.0))
		rear = up * (1.0 - down)
		var settle := sin(clampf((u - 0.88) / 0.12, 0.0, 1.0) * PI) * down
		rig.body.position.y = -18.0 * rear + 3.0 * settle
		rig.body.scale = Vector2.ONE * (1.0 + 0.2 * rear) + Vector2(0.04, -0.06) * settle
		rig.head.position.y -= 7.0 * (1.0 - up) + 12.0 * rear
		rig.head.scale = Vector2.ONE * (1.0 + 0.16 * rear)
		rig.abdomen.scale.y *= 1.0 - 0.28 * rear # 立起来了：从上往下看腹部缩短
		rig.body.rotation = 0.05 * sin((u - 0.4) * TAU * 6.0) * rear # 顶住时使劲的小颤
		rig.head.set_meta("ant", -34.0 * rear)
		for leg in rig.legs.values():
			if leg.get_meta("last"): rig.leg_set(leg, 30.0 * rear, -16.0 * rear)
			elif int(leg.get_meta("i")) == 0: rig.leg_set(leg, -22.0 * rear, 30.0 * rear, rear)
			else: rig.leg_set(leg, 10.0 * rear, 0.0, 0.3 * rear)
	if rig.horns.has(0):
		var horn: Node2D = rig.horns[0]
		if not horn.has_meta("rest_scale"): horn.set_meta("rest_scale", horn.scale)
		horn.scale = horn.get_meta("rest_scale") * (1.0 + 0.12 * rear)


## 蜂蛰：翅膀嗡嗡振起（翅膀扇成虚影）、整只离地（放大、影子留在地上和身体分开），腿收到身下；腹部往身下弯过去，
## 有“腹部前勾”专用图（abdomen_tucked）就换上它：胸后只剩一小截短腹、尾针从头前探出。发力时整只前倾往前下方一扎
## （头低下去、身子往前送），尾针再往前顶，停一下抽回，腹部翻回身后、落下。at 是每一刺发力的位置。
static func _wasp_sting(rig, u: float, at: Array) -> void:
	var m = rig.Motion
	rig._idle(u)
	var first: float = at[0]
	var last: float = at[at.size() - 1]
	var hover: float = m.smooth(clampf(u / (first * 0.7), 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - last - 0.16) / 0.18, 0.0, 1.0)))
	var curl: float = m.smooth(clampf((u - first * 0.25) / (first * 0.7), 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - last - 0.12) / 0.2, 0.0, 1.0)))
	var jab := 0.0
	for n in at.size():
		var a: float = at[n]
		if u >= a and u < a + 0.14: jab = maxf(jab, sin(clampf((u - a) / 0.14, 0.0, 1.0) * PI * 0.5) if u < a + 0.04 else 1.0 - (u - a - 0.04) / 0.1)
	rig.wings_open(0.8 * hover, sin(u * TAU * 26.0))
	for group in [rig.wings, rig.hind]:
		for side in group:
			if group[side].has_node("skin"): group[side].get_node("skin").modulate.a = 1.0 - 0.5 * hover # 扇快了只剩虚影
	# 离地：身体放大，影子留在地上（变小变淡、往后下方错开），扎下去时离地近、影子靠回来。
	var lift := hover * (1.0 - 0.6 * jab)
	rig.body.scale = Vector2.ONE * (1.0 + 0.16 * lift)
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.3 * lift); rig.shadow.modulate.a = 1.0 - 0.45 * lift
	rig.shadow.position = Vector2(0.0, 14.0 * lift)
	rig.body.position.y = 3.0 * curl * (1.0 - jab) - 16.0 * jab
	# 前倾：头低下去（缩小、往前探），身子拉长一点。
	rig.head.scale = Vector2.ONE * (1.0 - 0.1 * jab)
	rig.head.position.y -= 4.0 * jab
	rig.body.scale.y *= 1.0 + 0.06 * jab
	var tuck = rig.alt_part(rig.abdomen, "abdomen_tucked", curl > 0.45)
	if tuck != null:
		rig.abdomen.scale.y = (lerpf(1.0, 0.55, curl / 0.45) if curl <= 0.45 else 0.8 + 0.2 * m.smooth((curl - 0.45) / 0.55)) * (1.0 + 0.3 * jab)
	else:
		rig.abdomen.scale.y = lerpf(1.0, -0.7, curl) - 0.55 * jab * curl # 没有专用图：整段翻到胸下往前指
		rig.abdomen.scale.x = 1.0 - 0.12 * curl
	rig.head.set_meta("ant", -20.0 - 10.0 * jab)
	# 腿收到身下：抬起、膝折紧，后腿往后贴着腹下，前、中腿往里收。
	for leg in rig.legs.values():
		var back := 22.0 if leg.get_meta("last") else 6.0
		rig.leg_set(leg, back * hover, 38.0 * hover, hover)


## 蝎蛰：双钳张开扑上去钳住对手（钳合上后一直夹着），尾巴从身后高高卷起翻过背上（尾尖指向前方、举在头顶），
## 瞄两下，猛地往下一扎（身子跟着一沉），尾刺扎住停一下注毒（尾巴一抽一抽），再拔出来，尾巴放回身后，松钳退回。
static func _scorpion_sting(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var grab: float = clampf(u / 0.2, 0.0, 1.0)
	var release: float = m.smooth(clampf((u - 0.84) / 0.16, 0.0, 1.0))
	rig._jaws(lerpf(-40.0, 34.0, m.smooth(grab)) * (1.0 - release) - 12.0 * release) # 两钳合拢夹在对手身上
	for side in rig.horns:
		rig.horns[side].position = rig.horns[side].get_meta("rest") + Vector2(0.0, -14.0 * sin(grab * PI * 0.5) * (1.0 - release))
	for leg in rig.legs.values():
		if int(leg.get_meta("i")) == 0: rig.leg_set(leg, -10.0 * grab * (1.0 - release), 8.0 * grab)
	rig.body.position.y = -6.0 * sin(grab * PI * 0.5) * (1.0 - release)
	var raise: float = m.smooth(clampf((u - 0.12) / 0.3, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.74) / 0.2, 0.0, 1.0)))
	var strike := 0.0
	if u >= 0.5 and u < 0.56: strike = (u - 0.5) / 0.06
	elif u >= 0.56 and u < 0.72: strike = 1.0 - 0.15 * absf(sin((u - 0.56) * TAU * 6.0))
	elif u >= 0.72: strike = maxf(0.0, 1.0 - (u - 0.72) / 0.08)
	var aim := 0.12 * sin(clampf((u - 0.3) / 0.2, 0.0, 1.0) * TAU) * (1.0 - strike)
	rig.tail_fold(raise * (0.95 + 0.5 * strike), rad_to_deg(aim))
	rig.abdomen.scale.y *= 1.0 - 0.1 * raise + 0.08 * strike
	rig.body.position.y += 5.0 * strike
	rig.body.scale = Vector2(1.0 + 0.04 * strike, 1.0 - 0.05 * strike)
	rig.head.set_meta("ant", -18.0)


# ---------- 第一批铺开（2026-11-17）：甲虫、螳螂、蟋蟀、蝴蝶 ----------

## 一段 0→1→0 的小拍子：从 a 开始，len 长，前 rise 成是冲上去（快），后面是回落（慢）。
static func _beat(u: float, a: float, span: float, rise: float = 0.3) -> float:
	if u < a or u > a + span: return 0.0
	var x := (u - a) / span
	return x / rise if x < rise else 1.0 - (x - rise) / (1.0 - rise)


## 甲虫壳撞：低头把头缩进前胸、鞘翅微掀、六足蹬住压扁蓄力；整只弹出去用前胸背板撞上，撞上那一下壳被压扁回弹，退半步站稳。
static func _beetle_ram(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	if u < 0.38:
		var k: float = m.smooth(u / 0.38)
		rig.body.position.y = 5.0 * k
		rig.body.scale = Vector2(1.0 + 0.07 * k, 1.0 - 0.09 * k)
		rig.head.position.y += 5.0 * k
		rig.wings_open(0.12 * k)
		for leg in rig.legs.values(): rig.leg_set(leg, (14.0 if leg.get_meta("last") else -4.0) * k, 16.0 * k)
	elif u < 0.46:
		var k2 := (u - 0.38) / 0.08
		rig.body.position.y = lerpf(5.0, -14.0, k2)
		rig.body.scale = Vector2(lerpf(1.07, 0.93, k2), lerpf(0.91, 1.12, k2))
		rig.wings_open(0.25)
		for leg in rig.legs.values(): rig.leg_set(leg, (26.0 if leg.get_meta("last") else 10.0) * k2, -6.0 * k2)
	else:
		var k3: float = m.smooth((u - 0.46) / 0.54)
		var squash := sin(clampf((u - 0.46) / 0.12, 0.0, 1.0) * PI)
		rig.body.position.y = lerpf(-14.0, 0.0, k3) + 3.0 * sin(k3 * PI)
		rig.body.scale = Vector2(1.0 + 0.1 * squash, 1.0 - 0.1 * squash)
		rig.wings_open(0.25 * (1.0 - k3))
	rig.head.set_meta("ant", -22.0)


## 小颚啃：伸头往前连啃两口（颚一张一合），身子跟着往前点两下。
static func _beetle_bite(rig, u: float) -> void:
	rig._idle(u)
	var nip := maxf(_beat(u, 0.3, 0.2, 0.25), _beat(u, 0.52, 0.2, 0.25))
	var open: float = rig.Motion.smooth(clampf(u / 0.3, 0.0, 1.0)) * (1.0 - clampf((u - 0.75) / 0.2, 0.0, 1.0))
	rig._jaws(-42.0 * open * (1.0 - nip) + 24.0 * nip)
	rig.head.position.y -= 14.0 * nip
	rig.head.scale = Vector2.ONE * (1.0 + 0.08 * nip)
	rig.body.position.y = 3.0 * open * (1.0 - nip) - 10.0 * nip
	rig.head.set_meta("ant", -16.0)


## 掉头炮击（甲虫喷热液、喷臭液、毒液灼）：原地掉头把屁股对准对手，腹部一鼓一鼓瞄准，“砰”地喷出去、身子被反冲往前一窜，
## 腹部回弹，再掉回头来。
static func _bombard(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var turn: float = m.smooth(clampf(u / 0.25, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.72) / 0.25, 0.0, 1.0)))
	rig.body.rotation = PI * turn
	var aim := 0.08 * sin(clampf((u - 0.25) / 0.17, 0.0, 1.0) * TAU * 2.0)
	var fire := _beat(u, 0.42, 0.22, 0.15)
	rig.abdomen.scale = Vector2(1.0 + aim * 0.6 - 0.06 * fire, 1.0 + aim + 0.14 * fire)
	rig.body.position.y = 7.0 * fire # 掉过头了：反冲把身子往远离对手那边推
	for leg in rig.legs.values(): rig.leg_set(leg, 8.0 * sin(turn * TAU * 1.5) * (1.0 - fire), 14.0 * fire)
	rig.head.set_meta("ant", 20.0 * turn)


## 倒立喷雾（拟步甲）：头压低、屁股高高翘起（腹部离镜头近所以放大），腹端一鼓一鼓，喷两下，再放下。
static func _headstand_spray(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var up: float = m.smooth(clampf(u / 0.35, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.78) / 0.2, 0.0, 1.0)))
	var puff := maxf(_beat(u, 0.45, 0.14, 0.2), _beat(u, 0.6, 0.14, 0.2))
	rig.head.scale = Vector2.ONE * (1.0 - 0.1 * up)
	rig.head.position.y += 4.0 * up
	rig.abdomen.scale = Vector2.ONE * (1.0 + 0.16 * up) + Vector2(0.0, 0.08 * puff)
	rig.body.position.y = 3.0 * up
	for leg in rig.legs.values():
		if leg.get_meta("last"): rig.leg_set(leg, 10.0 * up, -14.0 * up)
		else: rig.leg_set(leg, -6.0 * up, 18.0 * up)
	rig.head.set_meta("ant", 24.0 * up)


## 长吻刺（象鼻虫、叩头虫）：头低下瞄准，长吻猛地往前扎（头前伸、拉长），停一下拔回。
static func _beetle_probe(rig, u: float) -> void:
	rig._idle(u)
	var aim: float = rig.Motion.smooth(clampf(u / 0.35, 0.0, 1.0))
	var stab := _beat(u, 0.35, 0.4, 0.15)
	rig.head.position.y += 3.0 * aim * (1.0 - stab) - 12.0 * stab
	rig.head.scale = Vector2(1.0, 1.0 + 0.12 * stab)
	rig.body.position.y = 3.0 * aim * (1.0 - stab) - 6.0 * stab
	rig.head.set_meta("ant", -20.0)


## 螳螂镰往前伸：reach 1 是两镰整个转到正前方、伸直越过头，负值是折紧收在胸前；grab 是刀节扣回来抓住。
## （主管 11-17：原来只靠第二节往外张，两镰往身体两侧张开像摊手。）
static func _mantis_reach(rig, reach: float, grab: float) -> void:
	if str(rig.look.get("horn", {}).get("kind", "")) != "claw": return
	for side in [-1, 1]:
		if not rig.horns.has(side): continue
		var node: Node2D = rig.horns[side]
		var r := maxf(reach, 0.0)
		node.rotation = -side * deg_to_rad(MANTIS_TURN * r)
		node.position = node.get_meta("rest") + Vector2(0.0, -MANTIS_PUSH * r + 4.0 * minf(reach, 0.0))
		rig.claw(side, -MANTIS_FOLD2 * r, -MANTIS_FOLD3 * r * (1.0 - grab) + 25.0 * grab * r) # 蓄力时保持自然折起的样子，不往外张
## 探针量出来的（.test_runs/mantis_probe.gd）：基节转 90 度、第二节 -35、刀节 -100 时两镰正好伸到头前。
const MANTIS_TURN := 90.0
const MANTIS_PUSH := 26.0
const MANTIS_FOLD2 := 35.0
const MANTIS_FOLD3 := 100.0


## 螳螂双镰：前身立起（放大）、双镰折紧收在胸前，身子像叶子一样晃一下；猛地两镰同时甩出，扣住拉回胸前，落下。
static func _mantis_strike(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var rear: float = m.smooth(clampf(u / 0.4, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.75) / 0.25, 0.0, 1.0)))
	rig.body.scale = Vector2.ONE * (1.0 + 0.08 * rear)
	rig.body.rotation = 0.06 * sin(clampf(u / 0.4, 0.0, 1.0) * TAU) * (1.0 - clampf((u - 0.38) / 0.04, 0.0, 1.0))
	var lunge := _beat(u, 0.4, 0.35, 0.15)
	rig.body.position.y = 3.0 * rear * (1.0 - lunge) - 12.0 * lunge
	rig.abdomen.scale.y *= 1.0 - 0.1 * rear
	# 镰：折紧收在胸前 → 0.4 猛地往前伸出越过头 → 刀节扣回 → 收回胸前。
	var reach := -0.5 * rear
	var grab := 0.0
	if u >= 0.4 and u < 0.45: reach = lerpf(-0.5, 1.1, (u - 0.4) / 0.05)
	elif u >= 0.45 and u < 0.56: reach = 1.1 - 0.1 * (u - 0.45) / 0.11 # 伸直停一下，看得清越过头
	elif u >= 0.56 and u < 0.66: reach = 1.0; grab = (u - 0.56) / 0.1
	elif u >= 0.66: reach = lerpf(1.0, -0.3, m.smooth((u - 0.66) / 0.34)); grab = 1.0 - clampf((u - 0.66) / 0.34, 0.0, 1.0)
	_mantis_reach(rig, reach, grab)
	if str(rig.look.get("horn", {}).get("kind", "")) != "claw":
		rig._jaws(lerpf(-36.0 * rear, 24.0, minf(1.0, lunge * 2.0)))
	rig.head.set_meta("ant", -26.0 * rear)


## 抱住啃（螳螂类啃咬、抱击，田鳖类抱住刺吸）：双镰甩出抱住对手不放，拉近，头一下一下啃；最后松开退回。
## pierce：口针刺（猎蝽、田鳖），头往前顶住不动、腹部一鼓一鼓地吸。
static func _mantis_clasp(rig, u: float, pierce: bool = false) -> void:
	var m = rig.Motion
	rig._idle(u)
	var out: float = m.smooth(clampf(u / 0.3, 0.0, 1.0))
	var shoot := clampf((u - 0.28) / 0.06, 0.0, 1.0)
	var let_go: float = m.smooth(clampf((u - 0.84) / 0.16, 0.0, 1.0))
	if str(rig.look.get("horn", {}).get("kind", "")) == "claw":
		# 往前扣住，再一点点把对手拉近到嘴前（伸出的长度慢慢收短）。
		var pull: float = m.smooth(clampf((u - 0.46) / 0.3, 0.0, 1.0)) # 先伸直扣住停一下，再拉近
		var reach := -0.5 * out * (1.0 - shoot) + shoot * (1.0 - 0.6 * pull) * (1.0 - let_go) - 0.3 * let_go
		_mantis_reach(rig, reach, clampf((u - 0.4) / 0.06, 0.0, 1.0) * (1.0 - let_go))
	else:
		rig._jaws(lerpf(-40.0 * out, 26.0, shoot) * (1.0 - let_go))
		for leg in rig.legs.values():
			if int(leg.get_meta("i")) == 0: rig.leg_set(leg, -30.0 * shoot * (1.0 - let_go), 26.0 * shoot)
	var hold := shoot * (1.0 - let_go)
	rig.body.position.y = 4.0 * out * (1.0 - shoot) - 10.0 * hold
	var chew := absf(sin(clampf((u - 0.36) / 0.46, 0.0, 1.0) * PI * 3.0)) * hold
	if pierce:
		rig.head.position.y -= 7.0 * hold
		rig.head.scale = Vector2(1.0, 1.0 + 0.1 * hold)
		rig.abdomen.scale.y *= 1.0 + 0.06 * chew
	else:
		rig.head.position.y -= 3.0 * chew
		rig.head.rotation += 0.12 * sin(u * TAU * 5.0) * hold
	rig.head.set_meta("ant", -18.0 * hold)


## 后腿蹬（蟋蟀、蝗虫）：掉过身把屁股对着对手，两条后腿收到最紧（膝折起、往前收），猛地往后蹬直，身子被反推往前一窜，再掉回来。
static func _hopper_kick(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var turn: float = m.smooth(clampf(u / 0.28, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.75) / 0.25, 0.0, 1.0)))
	rig.body.rotation = PI * 0.92 * turn
	var coil: float = m.smooth(clampf((u - 0.2) / 0.25, 0.0, 1.0))
	var kick := clampf((u - 0.45) / 0.05, 0.0, 1.0) * (1.0 - clampf((u - 0.62) / 0.15, 0.0, 1.0))
	for leg in rig.legs.values():
		if leg.get_meta("last"): rig.leg_set(leg, lerpf(-14.0 * coil, 34.0, kick), lerpf(40.0 * coil, -12.0, kick))
		else: rig.leg_set(leg, 6.0 * kick, 12.0 * coil)
	rig.body.position.y = 6.0 * kick
	rig.body.scale = Vector2(1.0 + 0.04 * coil * (1.0 - kick), 1.0 - 0.05 * coil * (1.0 - kick))
	rig.head.set_meta("ant", 26.0 * turn)


## 跃击（蟋蟀、蝗虫、跳蚤）：伏低、后腿折紧；一蹬整只跳起扑过去（放大、影子留在地上），在空中后腿伸直、前足张开，砸下压扁回弹。
static func _hopper_leap(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var coil: float = m.smooth(clampf(u / 0.4, 0.0, 1.0))
	var air := sin(clampf((u - 0.4) / 0.3, 0.0, 1.0) * PI)
	var land := _beat(u, 0.68, 0.22, 0.25)
	var flying := u >= 0.4 and u < 0.7
	# 主管 11-17：跳起要明显——最高处放大到约 1.3 倍，影子留在地上变小变淡，落地压扁回弹。
	rig.body.scale = Vector2.ONE * (1.0 + 0.32 * air) + Vector2(0.06, -0.08) * coil * (1.0 - clampf((u - 0.4) / 0.04, 0.0, 1.0)) + Vector2(0.12, -0.14) * land
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.45 * air); rig.shadow.modulate.a = 1.0 - 0.5 * air
	rig.shadow.position = Vector2(0.0, 22.0 * air)
	rig.body.position.y = 4.0 * coil * (1.0 - clampf((u - 0.4) / 0.05, 0.0, 1.0)) - 14.0 * air
	for leg in rig.legs.values():
		if leg.get_meta("last"): rig.leg_set(leg, 40.0 if flying else -12.0 * coil, -28.0 if flying else 42.0 * coil) # 空中后腿往后蹬直
		elif flying: rig.leg_set(leg, -18.0, -6.0, 0.4)
		else: rig.leg_set(leg, 0.0, 14.0 * (coil + land))
	rig.head.set_meta("ant", 30.0 if flying else -14.0)


## 大颚咬（蟋蟀、螽斯啃咬、无影斩）：头往一侧一偏、颚张开，扑上去咬住扯一下，再咬一口，退回。
static func _hopper_bite(rig, u: float) -> void:
	rig._idle(u)
	var lean: float = rig.Motion.smooth(clampf(u / 0.35, 0.0, 1.0)) * (1.0 - clampf((u - 0.8) / 0.2, 0.0, 1.0))
	var bite := maxf(_beat(u, 0.35, 0.22, 0.2), 0.7 * _beat(u, 0.58, 0.2, 0.2))
	rig.head.rotation += 0.2 * lean * (1.0 - bite)
	rig._jaws(-46.0 * lean * (1.0 - bite) + 26.0 * bite)
	rig.head.position.y -= 15.0 * bite # 头明显往前一探
	rig.head.scale = Vector2.ONE * (1.0 + 0.08 * bite)
	rig.body.position.y = 2.0 * lean - 12.0 * bite
	rig.body.rotation = -0.12 * _beat(u, 0.45, 0.25, 0.3) # 咬住往一侧扯
	rig.head.set_meta("ant", -24.0 * lean)


## 翅扑（蝶蛾拍翅、翅击）：飞起（放大、影子留地上），双翅高举合到背上，猛地往下拍开扑向对手，再举起拍第二下，落回。
static func _wing_beat(rig, u: float) -> void:
	var m = rig.Motion
	var up: float = m.smooth(clampf(u / 0.25, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.8) / 0.2, 0.0, 1.0)))
	var slap := maxf(_beat(u, 0.35, 0.18, 0.2), _beat(u, 0.56, 0.18, 0.2))
	var raise: float = up * (1.0 - slap)
	rig.wings_open(raise, 1.0 - 2.0 * slap)
	rig.body.scale = Vector2.ONE * (1.0 + 0.12 * up)
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.25 * up); rig.shadow.modulate.a = 1.0 - 0.35 * up
	rig.shadow.position = Vector2(0.0, 12.0 * up)
	rig.body.position.y = 2.0 * raise - 10.0 * slap
	rig.abdomen.scale.y *= 1.0 + 0.05 * sin(u * TAU * 3.0)
	for leg in rig.legs.values(): rig.leg_set(leg, 10.0 * up, 20.0 * up, up)
	rig.head.set_meta("ant", 20.0 * up)


## 撒鳞粉（蝶蛾）：飞起悬在对手上方，翅膀连着快扇几下抖落粉，身子一上一下。
static func _scale_dust(rig, u: float) -> void:
	var m = rig.Motion
	var up: float = m.smooth(clampf(u / 0.2, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.82) / 0.18, 0.0, 1.0)))
	var shake := clampf((u - 0.25) / 0.05, 0.0, 1.0) * (1.0 - clampf((u - 0.75) / 0.05, 0.0, 1.0))
	rig.wings_open(up * (0.5 + 0.5 * shake), sin(u * TAU * (3.0 + 9.0 * shake)))
	rig.body.scale = Vector2.ONE * (1.0 + 0.14 * up)
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.3 * up); rig.shadow.modulate.a = 1.0 - 0.4 * up
	rig.shadow.position = Vector2(0.0, 14.0 * up)
	rig.body.position.y = -3.0 * up + 2.0 * sin(u * TAU * 4.0) * shake
	for leg in rig.legs.values(): rig.leg_set(leg, 10.0 * up, 20.0 * up, up)
	rig.head.set_meta("ant", 14.0 * up)


## 伸喙刺吸（蝶蛾悬停刺吸、刺吸）：悬停、卷着的喙伸直扎下去，吸两下，卷回。没有喙的部件就头往前探。
static func _butterfly_sip(rig, u: float) -> void:
	var m = rig.Motion
	var up: float = m.smooth(clampf(u / 0.25, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.8) / 0.2, 0.0, 1.0)))
	rig.wings_open(up * 0.6, sin(u * TAU * 8.0))
	rig.body.scale = Vector2.ONE * (1.0 + 0.1 * up)
	rig.shadow.position = Vector2(0.0, 10.0 * up)
	var stab := clampf((u - 0.38) / 0.06, 0.0, 1.0) * (1.0 - clampf((u - 0.75) / 0.1, 0.0, 1.0))
	var sip := 0.1 * absf(sin(clampf((u - 0.44) / 0.3, 0.0, 1.0) * PI * 2.0)) * stab
	if rig.head.has_meta("mouth"):
		var mouth: Node2D = rig.head.get_meta("mouth")
		mouth.scale = Vector2(1.0, 1.0 + 1.2 * stab + sip)
	else:
		rig.head.position.y -= 6.0 * stab
	rig.body.position.y = -6.0 * stab + 3.0 * sip
	for leg in rig.legs.values(): rig.leg_set(leg, 10.0 * up, 20.0 * up, up)
	rig.head.set_meta("ant", -12.0 * stab)


# ---------- 第二批铺开（2026-11-17）：蜻蜓、蚂蚁、蜘蛛（跳蛛、蜈蚣）、蝉 ----------

## 离地的通用摆法：整只放大、影子留在地上（变小变淡、往后下方错开）。h 是 0～1 的离地高度。
static func _airborne(rig, h: float, rise: float = 0.16) -> void:
	rig.body.scale *= 1.0 + rise * h
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.3 * h); rig.shadow.modulate.a = 1.0 - 0.4 * h
	rig.shadow.position = Vector2(0.0, 14.0 * h)


## 蜻蜓足篮扑（空中扑击、点水回旋）：拔高悬停（四翅扇成虚影），瞄准一顿，急俯冲下去，六足往前张成篮兜住、大颚咬一口，拉起回到原处。
static func _dragon_dive(rig, u: float) -> void:
	var m = rig.Motion
	var up: float = m.smooth(clampf(u / 0.3, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.78) / 0.22, 0.0, 1.0)))
	var dive := clampf((u - 0.4) / 0.08, 0.0, 1.0) * (1.0 - clampf((u - 0.6) / 0.18, 0.0, 1.0))
	rig.wings_open(0.5 + 0.5 * up, sin(u * TAU * 24.0))
	for group in [rig.wings, rig.hind]:
		for side in group:
			if group[side].has_node("skin"): group[side].get_node("skin").modulate.a = 1.0 - 0.45 * up
	rig.body.scale = Vector2.ONE
	_airborne(rig, up * (1.0 - 0.6 * dive), 0.2)
	rig.body.position.y = 4.0 * up * (1.0 - dive) - 16.0 * dive
	rig.abdomen.scale.y *= 1.0 + 0.08 * dive # 俯冲时身子拉直
	for leg in rig.legs.values():
		if leg.get_meta("last"): rig.leg_set(leg, 10.0 * up, 30.0 * up, up)
		else: rig.leg_set(leg, lerpf(12.0 * up, -34.0, dive), lerpf(28.0 * up, 6.0, dive), up * (1.0 - dive)) # 前、中足往前张成篮
	var bite := _beat(u, 0.46, 0.2, 0.25)
	rig._jaws(-22.0 * dive * (1.0 - bite) + 20.0 * bite)
	rig.head.set_meta("ant", 0.0)


## 蚂蚁咬扯（啃咬、群咬、无影斩）：张颚冲上去咬住，往后猛扯两下（身子往后坐、左右拧），松口退回。
static func _ant_bite(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var open: float = m.smooth(clampf(u / 0.3, 0.0, 1.0))
	var shut := clampf((u - 0.3) / 0.05, 0.0, 1.0)
	var release: float = m.smooth(clampf((u - 0.82) / 0.18, 0.0, 1.0))
	rig._jaws(lerpf(-40.0 * open, 26.0, shut) * (1.0 - release) - 6.0 * release)
	var tug := absf(sin(clampf((u - 0.36) / 0.44, 0.0, 1.0) * PI * 2.0)) * shut * (1.0 - release)
	rig.body.position.y = 3.0 * open * (1.0 - shut) - 10.0 * shut * (1.0 - release) + 7.0 * tug
	rig.body.rotation = 0.14 * sin(clampf((u - 0.36) / 0.44, 0.0, 1.0) * PI * 2.0) * shut * (1.0 - release)
	rig.head.position.y -= 12.0 * shut * (1.0 - release) # 头往前探咬住
	rig.head.scale = Vector2.ONE * (1.0 + 0.08 * shut * (1.0 - release))
	for leg in rig.legs.values(): rig.leg_set(leg, (-8.0 if int(leg.get_meta("i")) == 0 else 12.0) * tug, 14.0 * tug)
	rig.head.set_meta("ant", -24.0 * open)


## 喷蚁酸：前半身撑高，腹部从胯下往前弯（俯视看腹部缩短到身下），腹端一鼓一鼓瞄准，喷两下，收回。
static func _ant_spray(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var curl: float = m.smooth(clampf(u / 0.35, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.78) / 0.22, 0.0, 1.0)))
	var puff := maxf(_beat(u, 0.42, 0.14, 0.2), 0.8 * _beat(u, 0.58, 0.14, 0.2))
	var tuck = rig.alt_part(rig.abdomen, "abdomen_tucked", curl > 0.45)
	if tuck != null: rig.abdomen.scale.y = (lerpf(1.0, 0.55, curl / 0.45) if curl <= 0.45 else 0.85) * (1.0 + 0.2 * puff)
	else: rig.abdomen.scale.y = lerpf(1.0, 0.45, curl) - 0.12 * puff # 往身下弯，从上面看变短
	rig.body.scale = Vector2.ONE * (1.0 + 0.06 * curl)
	rig.body.position.y = 2.0 * curl - 3.0 * puff
	for leg in rig.legs.values():
		if int(leg.get_meta("i")) == 0: rig.leg_set(leg, -10.0 * curl, -8.0 * curl)
		else: rig.leg_set(leg, 6.0 * curl, 10.0 * curl)
	rig.head.set_meta("ant", -26.0 * curl)


## 蠼螋尾铗夹：掉头把尾铗对准对手，尾铗张开（腹末左右一张），往后一戳夹住拧两下，松开再掉回来。
static func _earwig_pincer(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var turn: float = m.smooth(clampf(u / 0.28, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.75) / 0.25, 0.0, 1.0)))
	rig.body.rotation = PI * turn
	var jab := _beat(u, 0.4, 0.38, 0.12)
	rig.abdomen.scale = Vector2(1.0 + 0.18 * turn * (1.0 - jab) - 0.08 * jab, 1.0 + 0.16 * jab)
	rig.abdomen.rotation = 0.2 * sin(clampf((u - 0.46) / 0.3, 0.0, 1.0) * PI * 2.0) * jab
	rig.body.position.y = 6.0 * jab
	rig.head.set_meta("ant", 18.0 * turn)


## 蜘蛛毒牙咬（毒螫、剧毒针、啃咬）：前两对足高高举起、前身抬起，扑下去用螯肢往下一扎咬住，一下一下注毒，松开退回。
static func _spider_fang(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var rear: float = m.smooth(clampf(u / 0.38, 0.0, 1.0)) * (1.0 - clampf((u - 0.38) / 0.06, 0.0, 1.0))
	var hold: float = clampf((u - 0.38) / 0.06, 0.0, 1.0) * (1.0 - m.smooth(clampf((u - 0.82) / 0.18, 0.0, 1.0)))
	var pump: float = absf(sin(clampf((u - 0.46) / 0.34, 0.0, 1.0) * PI * 3.0)) * hold
	rig.body.scale = Vector2.ONE * (1.0 + 0.1 * rear - 0.04 * hold)
	rig.body.position.y = 4.0 * rear - 12.0 * hold
	rig.abdomen.scale.y *= 1.0 - 0.1 * rear + 0.05 * pump
	rig._jaws(-30.0 * rear + 24.0 * hold)
	for leg in rig.legs.values():
		var i := int(leg.get_meta("i"))
		if i <= 1: rig.leg_set(leg, lerpf(-36.0 * rear, -18.0, hold), lerpf(-10.0 * rear, 30.0, hold), rear) # 举起，扑下抱住
		else: rig.leg_set(leg, 8.0 * rear, 12.0 * rear)
	rig.head.set_meta("ant", -20.0 * rear)


## 弹射扑咬（跳扑、凝视飞扑、跃击）：先盯住（头转正、身子一顿），伏低，后足一弹整只飞扑过去（放大、影子留地上、前足张开），
## 落在对手身上抱住咬一口，退回。stare：跳蛛专属，先多盯一会儿、身子左右挪一下对准。
static func _spider_pounce(rig, u: float, stare: bool = false) -> void:
	var m = rig.Motion
	rig._idle(u)
	var at := 0.45 if stare else 0.35
	if stare and u < 0.3: rig.body.position.x = 4.0 * sin(u / 0.3 * TAU) # 左右挪一下对准
	var crouch: float = m.smooth(clampf((u - at + 0.15) / 0.15, 0.0, 1.0)) * (1.0 - clampf((u - at) / 0.04, 0.0, 1.0))
	var air := sin(clampf((u - at) / 0.22, 0.0, 1.0) * PI)
	var grab: float = clampf((u - at - 0.18) / 0.05, 0.0, 1.0) * (1.0 - m.smooth(clampf((u - 0.8) / 0.2, 0.0, 1.0)))
	rig.body.scale = Vector2(1.0 + 0.05 * crouch, 1.0 - 0.07 * crouch)
	_airborne(rig, air, 0.24)
	rig.body.position.y = 3.0 * crouch - 14.0 * air - 10.0 * grab
	rig._jaws(-26.0 * air + 24.0 * grab)
	for leg in rig.legs.values():
		var i := int(leg.get_meta("i"))
		if air > 0.05: rig.leg_set(leg, -24.0 if i <= 1 else 26.0, -8.0, 0.5) # 空中：前足往前张、后足往后伸直
		else: rig.leg_set(leg, (-16.0 * grab) if i <= 1 else 0.0, 16.0 * crouch + 24.0 * grab * float(i <= 1))
	rig.head.set_meta("ant", -14.0)


## 蜈蚣缠咬（毒颚缠身）：毒颚夹住对手，长身往一侧甩过去绕半圈缠住，勒紧两下，再松开展直。
static func _centipede_coil(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var bite: float = clampf((u - 0.22) / 0.05, 0.0, 1.0) * (1.0 - m.smooth(clampf((u - 0.84) / 0.16, 0.0, 1.0)))
	var wrap: float = m.smooth(clampf((u - 0.28) / 0.22, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.8) / 0.2, 0.0, 1.0)))
	var squeeze := absf(sin(clampf((u - 0.5) / 0.3, 0.0, 1.0) * PI * 2.0)) * wrap
	rig._jaws(lerpf(-34.0 * clampf(u / 0.22, 0.0, 1.0), 26.0, bite))
	rig.body.position.y = -10.0 * bite
	rig.body.rotation = -0.35 * wrap
	rig.abdomen.rotation = 1.25 * wrap # 身子往一侧甩过去绕
	rig.tail(55.0 * wrap)
	rig.abdomen.scale = Vector2(1.0 + 0.06 * squeeze, 1.0 - 0.08 * squeeze)
	rig.head.set_meta("ant", -20.0)


## 蝉振翅撞（振翅冲、甲壳冲撞、千钧角）：翅膀嗡地张开、笨重地离地一冲，整只撞上去（压扁一下），掉下来收翅。
static func _buzz_ram(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var buzz: float = m.smooth(clampf(u / 0.3, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.7) / 0.2, 0.0, 1.0)))
	var hop := sin(clampf((u - 0.3) / 0.2, 0.0, 1.0) * PI)
	var smack := _beat(u, 0.42, 0.22, 0.2)
	rig.wings_open(0.7 * buzz, sin(u * TAU * 20.0))
	rig.body.scale = Vector2(1.0 + 0.08 * smack, 1.0 - 0.1 * smack)
	_airborne(rig, hop * 0.8, 0.14)
	rig.body.position.y = 3.0 * buzz * (1.0 - hop) - 14.0 * hop
	rig.abdomen.scale.y *= 1.0 + 0.1 * sin(u * TAU * 8.0) * buzz # 腹部嗡嗡鼓动
	for leg in rig.legs.values(): rig.leg_set(leg, 8.0 * hop, 18.0 * hop, hop)
	rig.head.set_meta("ant", -10.0)


# ---------- 第三批铺开（2026-11-17）：水生虫、竹节虫、水黾、卷球虫 ----------

## 划水冲（龙虱、豉甲、仰泳蝽的划水冲、撞击）：两条后足同步往前收、身子压低，猛地一起往后划（不是三足步态），整只滑出去撞上，
## 再划一下收住。
static func _swim_ram(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var gather: float = m.smooth(clampf(u / 0.38, 0.0, 1.0)) * (1.0 - clampf((u - 0.38) / 0.05, 0.0, 1.0))
	var stroke: float = clampf((u - 0.38) / 0.07, 0.0, 1.0) * (1.0 - m.smooth(clampf((u - 0.55) / 0.3, 0.0, 1.0)))
	var glide := _beat(u, 0.38, 0.4, 0.2)
	for leg in rig.legs.values():
		var i := int(leg.get_meta("i"))
		if i >= 1: rig.leg_set(leg, lerpf(-28.0 * gather, 34.0, stroke), lerpf(20.0 * gather, -10.0, stroke)) # 中后足同步划
		else: rig.leg_set(leg, -10.0 * glide, 18.0 * glide)
	rig.body.position.y = 3.0 * gather - 14.0 * glide
	rig.body.scale = Vector2(1.0 + 0.04 * gather - 0.03 * glide, 1.0 - 0.05 * gather + 0.07 * glide)
	rig.head.set_meta("ant", -18.0)


## 前足抱住（抱击、啃咬；pierce：抱住刺吸、仰泳突刺，抱住后口针扎下去吸）：两条前足往前张开扑上去，一合抱住对手，
## 身子贴上去，抱紧两下（或口针一抽一抽地吸），松开退回。
static func _water_clasp(rig, u: float, pierce: bool = false) -> void:
	var m = rig.Motion
	rig._idle(u)
	var reach: float = m.smooth(clampf(u / 0.32, 0.0, 1.0))
	var hug: float = clampf((u - 0.32) / 0.06, 0.0, 1.0) * (1.0 - m.smooth(clampf((u - 0.84) / 0.16, 0.0, 1.0)))
	var squeeze := absf(sin(clampf((u - 0.4) / 0.42, 0.0, 1.0) * PI * 2.0)) * hug
	for leg in rig.legs.values():
		if int(leg.get_meta("i")) == 0: rig.leg_set(leg, lerpf(-62.0 * reach, -26.0, hug), lerpf(-14.0 * reach, 58.0, hug) + 10.0 * squeeze) # 前足大大张开再合抱
	if str(rig.look.get("horn", {}).get("kind", "")) == "claw": _mantis_reach(rig, lerpf(0.6 * reach, 0.5, hug), hug)
	else: rig._jaws(-30.0 * reach * (1.0 - hug) + 22.0 * hug)
	rig.body.position.y = 2.0 * reach * (1.0 - hug) - 11.0 * hug
	if pierce:
		rig.head.position.y -= 8.0 * hug
		rig.head.scale = Vector2(1.0, 1.0 + 0.1 * hug)
		rig.abdomen.scale.y *= 1.0 + 0.07 * squeeze
	else: rig.body.scale = Vector2(1.0 - 0.04 * squeeze, 1.0 + 0.03 * squeeze)
	rig.head.set_meta("ant", -16.0 * hug)


## 水黾滑行（划水冲）：两条长中足同时往后一撑，整只在水面上滑出去一大段（身子不动、腿伸直），前足伸出抱住，再收腿。
static func _strider_skim(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var push: float = clampf((u - 0.35) / 0.06, 0.0, 1.0) * (1.0 - m.smooth(clampf((u - 0.6) / 0.3, 0.0, 1.0)))
	var coil: float = m.smooth(clampf(u / 0.35, 0.0, 1.0)) * (1.0 - clampf((u - 0.35) / 0.05, 0.0, 1.0))
	var grab := _beat(u, 0.42, 0.4, 0.15)
	for leg in rig.legs.values():
		var i := int(leg.get_meta("i"))
		if i == 1: rig.leg_set(leg, lerpf(-24.0 * coil, 30.0, push), 0.0)
		elif i == 0: rig.leg_set(leg, -24.0 * grab, 30.0 * grab)
		else: rig.leg_set(leg, 8.0 * push, 0.0)
	rig.body.position.y = 2.0 * coil - 16.0 * _beat(u, 0.35, 0.5, 0.2)
	rig.head.set_meta("ant", -12.0)


## 竹节虫长足鞭（静伏突抓、无影斩）：先像树枝一样僵着前后晃两下，猛地把长前足横着抽过去（身子扭向一侧再甩到另一侧），收回僵住。
static func _stick_lash(rig, u: float) -> void:
	var m = rig.Motion
	var sway := 0.06 * sin(clampf(u / 0.35, 0.0, 1.0) * TAU * 2.0)
	var wind: float = m.smooth(clampf((u - 0.2) / 0.2, 0.0, 1.0))
	var lash := clampf((u - 0.4) / 0.08, 0.0, 1.0)
	var back: float = m.smooth(clampf((u - 0.6) / 0.4, 0.0, 1.0))
	rig.body.rotation = sway + (-0.35 * wind * (1.0 - lash) + 0.4 * lash) * (1.0 - back)
	for leg in rig.legs.values():
		if int(leg.get_meta("i")) == 0:
			var side: int = leg.get_meta("s")
			rig.leg_set(leg, (-20.0 * wind * (1.0 - lash) - 40.0 * lash * (1.0 if side > 0 else 0.6)) * (1.0 - back), -20.0 * lash * (1.0 - back))
	rig.body.position.y = -8.0 * lash * (1.0 - back)
	rig.head.set_meta("ant", -10.0)


## 卷甲拱撞（鼠妇、马陆、三叶虫的撞击、千钧角）：身子压低、一节节的足从后往前波浪似地蹬，低头拱上去顶住，再退回。
static func _roller_ram(rig, u: float) -> void:
	var m = rig.Motion
	rig._idle(u)
	var low: float = m.smooth(clampf(u / 0.35, 0.0, 1.0)) * (1.0 - m.smooth(clampf((u - 0.75) / 0.25, 0.0, 1.0)))
	var shove := _beat(u, 0.35, 0.4, 0.2)
	rig.body.scale = Vector2(1.0 + 0.06 * low, 1.0 - 0.06 * low + 0.06 * shove)
	rig.body.position.y = 3.0 * low * (1.0 - shove) - 17.0 * shove
	rig.head.position.y += 4.0 * low
	for leg in rig.legs.values():
		var i := int(leg.get_meta("i"))
		rig.leg_set(leg, 18.0 * sin(u * TAU * 3.0 - float(i) * 0.9) * low, 12.0 * low) # 足从后往前一波一波地蹬
	rig.head.set_meta("ant", -14.0)
