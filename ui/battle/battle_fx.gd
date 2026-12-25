extends Node2D
## 斗虫程序特效（2026-11-09 用户确认的《斗虫场景与特效》第四节）：全部用程序画（形状＋粒子），不用等出图。
## play(名字, 屏幕位置, 参数) 放一个特效，同一刻放 SOUNDS 里对应的音效（用户要求每个特效都配音效）。
## 时间只由 advance(秒) 推进：跟着斗虫倍速、慢放和回放走，逐帧录像结果固定。只管表现，不改对战状态。
## 参数：to 目标位置、dir 方向、color 颜色（属性克制时用攻击方的系色）、scale 大小倍数、actor 跟着哪只虫走
## （画面每帧调 track 更新位置）、off 跟随偏移、delay 延后几秒再放（声音也一起延后）、dur 改时长、text 文字。

## 特效 → 音效。命中、暴击、落空、硬壳减伤、掀翻沿用 2026-11-09 已有的五个，其余是新合成的（tools/audio/synth/sfx.mjs）。
const Icons = preload("res://ui/battle/battle_icons.gd") ## 不带字的图形（印章图形、系别图标）
const BattleText = preload("res://ui/battle/battle_text.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const SOUNDS := {
	"hit": "battle_hit", "heavy": "battle_heavy", "crit": "battle_crit", "block": "battle_block",
	"hit_sting": "battle_hit", "hit_sting_poison": "battle_hit", "hit_clamp": "battle_hit", "hit_lift": "battle_heavy",
	"hit_ram": "battle_heavy", "hit_bite": "battle_hit", "hit_spray": "battle_spray", "hit_dust": "battle_fan", "hit_wrap": "battle_silk",
	"pinch": "battle_pinch", "butt": "battle_butt", "stab": "battle_stab", "slash": "battle_slash", "fan": "battle_fan",
	"spray": "battle_spray", "splash": "battle_splash", "silk": "battle_silk", "glow": "battle_glow", "chirp": "battle_chirp",
	"poison": "battle_poison", "buff": "battle_buff", "debuff": "battle_debuff", "heal": "battle_heal",
	"dash": "battle_dash", "turn": "battle_turn", "fly": "battle_fly", "dodge": "battle_dodge",
	"flip": "battle_flip", "dizzy": "battle_dizzy", "rise": "battle_rise", "tease": "battle_tease", "tease_flick": "battle_tease", "tease_grass": "battle_tease", "spirit_aura": "battle_spirit",
	"spirit": "battle_spirit", "sever": "battle_sever", "gore": "battle_gore", "tired": "battle_pant", "super": "battle_super",
	"final": "battle_final", "pose": "battle_pose", "confetti": "battle_confetti", "gong": "battle_gong",
	"slow": "battle_slow", "rewind": "battle_rewind", "cheer": "battle_cheer", "sigh": "battle_sigh",
	"lots": "battle_lots", "enter": "battle_enter", "switch": "battle_switch", "recall": "battle_recall", "passive": "battle_passive",
	# 招表新手法和特殊招（2026-11-10）：甩、夹住不放、上挑、顶着推、疾冲、后腿蹬、俯冲、翅拍、暴风、闪光、扬沙、缩壳、屏息、假眼、结网、吸取、反击。
	"toss": "battle_toss", "grip": "battle_grip", "lift": "battle_lift", "shove": "battle_shove", "streak": "battle_dash", "kick": "battle_kick",
	"dive": "battle_dive", "wingslap": "battle_fan", "gale": "battle_gale", "flare": "battle_flare", "sand": "battle_sand",
	"shell": "battle_shell", "hush": "battle_hush", "eyespot": "battle_hush", "web": "battle_web", "drain": "battle_drain", "counter": "battle_counter",
	# 16 类招牌招的出图特效先借最接近的现成音效（用户要求每个特效都配音效）；斗虫画面里放了类特效就不再放招自己的手法特效（免得两层叠在一起把虫盖住）。
	# 以后有专门的音效再换。
	"cls_toss": "battle_toss", "cls_shell": "battle_shell", "cls_dash": "battle_dash", "cls_stink": "battle_spray", "cls_glow": "battle_flare", "cls_grab": "battle_grip", "cls_powder": "battle_sand", "cls_dive": "battle_dive", "cls_song": "battle_chirp", "cls_kick": "battle_kick", "cls_scythe": "battle_slash", "cls_sting": "battle_stab", "cls_swarm": "battle_pinch", "cls_web": "battle_web", "cls_tail": "battle_stab", "cls_roll": "battle_butt", "cls_burrow": "battle_sand", "cls_frost": "battle_debuff",
	# 10 个新专属招（2026-11-19）同样借最接近的现成音效。
	"cls_u_lasso": "battle_grip", "cls_u_swarmdance": "battle_chirp", "cls_u_thinmist": "battle_spray", "cls_u_honeydew": "battle_buff", "cls_u_frostwing": "battle_debuff",
	"cls_u_ripple": "battle_grip", "cls_u_spikeram": "battle_shove", "cls_u_migrate": "battle_dash", "cls_u_bubblestab": "battle_stab", "cls_u_icebite": "battle_pinch",
}
## 声音会话做的专门音效（2026-11-12，分支 claude/sound-audit-fb5e0c；对照表见 docs/systems/声音.md 斗虫曲一节）。
## 音效清单（assets/audio/audio_manifest.json）里有这个编号就用它，没有（声音会话的分支还没合进来）就照旧用 SOUNDS 里借的，
## 两个分支谁先合都不出错。每个编号有 3 个变体，播放端自己轮着挑。
const NEW_SOUNDS := {"cls_toss": "bfx_toss", "cls_shell": "bfx_shell", "cls_dash": "bfx_dash", "cls_stink": "bfx_stink", "cls_glow": "bfx_glow", "cls_grab": "bfx_grab", "cls_powder": "bfx_powder", "cls_dive": "bfx_dive", "cls_song": "bfx_song", "cls_kick": "bfx_kick", "cls_scythe": "bfx_scythe", "cls_sting": "bfx_sting", "cls_swarm": "bfx_swarm", "cls_web": "bfx_web", "cls_tail": "bfx_tail", "cls_roll": "bfx_roll", "cls_burrow": "bfx_burrow", "cls_frost": "bfx_frost"}
## 新机制用出来时的声音（特殊招 → 编号），和上面一样有就用；招牌招特写的慢放提示 bfx_slowmo。
const SPECIAL_SOUNDS := {"burrow": "bfx_burrow_in", "submerge": "bfx_submerge", "hide": "bfx_hide", "foxfire": "bfx_foxfire", "roll_ball": "bfx_dung_ball", "stink_cloud": "bfx_stinkcloud"}
static var _sfx_ids := {}
static var _sfx_loaded := false
## 音效清单里有没有这个编号（只读一次清单）。
static func has_sfx(id: String) -> bool:
	if id.is_empty(): return false
	if not _sfx_loaded:
		_sfx_loaded = true
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/audio_manifest.json")) if FileAccess.file_exists("res://assets/audio/audio_manifest.json") else null
		if data is Dictionary: _sfx_ids = data.get("sfx", {})
	return _sfx_ids.has(id)
## 一个特效放哪个音效：有专门做的就用专门的，没有就用借的。
static func sound_id(name: String) -> String:
	if NEW_SOUNDS.has(name) and has_sfx(str(NEW_SOUNDS[name])): return str(NEW_SOUNDS[name])
	return str(SOUNDS.get(name, ""))
## 音量微调（分贝），常出现的轻一点。
const SOUND_DB := {"dash": -4.0, "turn": -3.0, "fly": -3.0, "tired": -2.0, "tease": -2.0, "tease_flick": 0.0, "splash": -2.0}
const DUR := {
	"hit": 0.35, "heavy": 0.45, "crit": 0.6, "block": 0.4, "pinch": 0.4, "butt": 0.5, "stab": 0.3, "slash": 0.35, "fan": 0.6,
	"spray": 0.5, "splash": 0.45, "silk": 0.9, "glow": 0.7, "chirp": 0.8, "poison": 1.0, "buff": 1.0, "debuff": 1.0, "heal": 1.1,
	"dash": 0.4, "turn": 0.45, "fly": 0.5, "dodge": 0.45, "flip": 0.6, "dizzy": 1.6, "rise": 0.5, "tease": 1.4, "tease_flick": 0.5, "tease_grass": 1.5, "spirit_aura": 1.4,
	"spirit": 1.2, "sever": 0.5, "gore": 0.6, "tired": 1.2, "super": 0.6, "final": 1.2, "pose": 1.6, "confetti": 3.0, "gong": 1.1,
	"slow": 0.6, "rewind": 0.6, "cheer": 1.2, "sigh": 1.0,
	# 按出招方式的命中特效（2026-11-17，和按体形的出招动作配套）：刺蛰、带毒的刺蛰、夹、挑。
	"hit_sting": 0.4, "hit_sting_poison": 0.6, "hit_clamp": 0.5, "hit_lift": 0.6,
	"hit_ram": 0.45, "hit_bite": 0.45, "hit_spray": 0.6, "hit_dust": 0.7, "hit_wrap": 0.7,
	"lots": 1.8, "enter": 0.6, "switch": 1.0, "recall": 1.0, "passive": 0.9,
	"toss": 0.7, "grip": 0.8, "lift": 0.6, "shove": 0.7, "streak": 0.45, "kick": 0.4, "dive": 0.7, "wingslap": 0.45, "gale": 1.0, "flare": 0.6, "sand": 0.7,
	"shell": 1.0, "hush": 1.0, "eyespot": 1.1, "web": 1.4, "drain": 0.7, "counter": 0.7,
	# 16 类招牌招的出图特效（2026-11-12 接入，另加钻地土堆、霜粉；哪一招用哪一条见 runtime/battle_skills.gd 的 CLASS_FX）。
	"cls_toss": 0.8, "cls_shell": 0.8, "cls_dash": 0.8, "cls_stink": 0.8, "cls_glow": 0.8, "cls_grab": 0.8, "cls_powder": 0.8, "cls_dive": 0.8, "cls_song": 0.8, "cls_kick": 0.8, "cls_scythe": 0.8, "cls_sting": 0.8, "cls_swarm": 0.8, "cls_web": 0.8, "cls_tail": 0.8, "cls_roll": 0.8, "cls_burrow": 0.8, "cls_frost": 0.8,
	# 10 个新专属招的出图特效（2026-11-19；哪一招用哪一条见 runtime/battle_skills.gd 的 UNIQUE_FX）。
	"cls_u_lasso": 0.8, "cls_u_swarmdance": 0.9, "cls_u_thinmist": 0.9, "cls_u_honeydew": 0.9, "cls_u_frostwing": 0.9,
	"cls_u_ripple": 0.8, "cls_u_spikeram": 0.7, "cls_u_migrate": 0.8, "cls_u_bubblestab": 0.8, "cls_u_icebite": 0.7
}
## 技能手法 → 招式特效（夹、顶、刺、斩、扇翅、喷液、吐丝、发光、鸣叫）。核心事件里的 move 字段见 core/battle_tactics.gd。
const MOVE_FX := {"bite": "pinch", "clamp": "pinch", "horn": "butt", "ram": "butt", "leap": "butt", "sting": "stab", "flurry": "stab",
	"slash": "slash", "wing": "fan", "gust": "fan", "dust": "fan", "acid": "spray", "mist": "spray", "silk": "silk", "coil": "silk",
	"glow": "glow", "beam": "glow", "chirp": "chirp", "harden": "buff", "rally": "buff", "rest": "heal",
	# 斗虫招表（2026-11-10）的新手法：各有自己的特效（长吻刺沿用刺、喷液类沿用喷液）。
	"toss": "toss", "pincer": "grip", "uplift": "lift", "push": "shove", "sprint": "streak", "probe": "stab",
	"lock": "grip", "kick": "kick", "dive": "dive", "flap": "wingslap", "clasp": "grip", "surge": "streak", "dash": "streak", "heavy_horn": "lift", "sweep": "shove", "lance": "stab", "whip": "grip", "far_leap": "butt", "thread": "silk",
	"gale": "gale", "flare": "flare", "spray": "spray", "sand": "sand"}
## 特殊招（核心事件的 special 字段）→ 特效：缩壳、卷球、护肢是甲片合拢，静伏、装死是屏息，假眼纹亮出一对眼睛，织网在脚下铺网，
## 毒腺分泌冒毒泡，断肢逃生是闪躲，绝地反击是斗志，乘风是增益。
const SPECIAL_FX := {"shell": "shell", "ball": "shell", "guard_limb": "shell", "still": "hush", "fakedeath": "hush", "eyespot": "eyespot",
	"web": "web", "gland": "poison", "escape": "dodge", "last_hit": "spirit", "ride_wind": "buff",
	"slip": "dodge", "lure": "eyespot", "decoy": "dodge", "bloom": "hush", "feel": "buff", "spring": "dodge", "click_up": "counter", "right_self": "counter", "bite_back": "counter",
	"submerge": "shell", "hide": "hush", "burrow": "hush", "roll_ball": "shove", "foxfire": "flare", "stink_cloud": "poison"}
## 远程招：特效从攻击方飞到目标，命中特效晚 TRAVEL 秒（声音也晚）。
const RANGED := ["fan", "spray", "silk", "glow", "chirp", "gale", "flare", "sand"]
const TRAVEL := 0.22
## 四个系的颜色：属性克制时命中特效带上攻击方的系色。
const ELEMENT_COLORS := {"甲": Color("e0a040"), "刃": Color("c9e2f5"), "翅": Color("8fe3b9"), "毒": Color("c08ae8"), "neutral": Color("fff1c2")}
const FLUID := Color("9bd14a")
const SHELL := Color("6b4a2c")

var sound_enabled := true
var sound_db := 0.0 ## 回放时整体压低
var gore := true ## 设置里可关：关掉后不溅体液（特效和声音都不放）
var unit := 40.0 ## 一只虫在屏幕上大约多宽（像素），特效按它缩放
var effects: Array = [] ## {name, at, to, dir, age, dur, color, k, actor, off, seed}
var particles: Array = [] ## {kind, p, v, age, life, size, color, rot, spin, g}
var shake := 0.0 ## 震屏强度（像素），镜头读走后自己衰减
var freeze := 0.0 ## 定格剩余秒数：画面按这个暂停对战，特效照常播
var flash_white := 0.0 ## 全屏闪白
var played: Array[String] = [] ## 最近放过的音效（测试和录像核对用）
var played_fx: Array[String] = []
var counts := {} ## 每种特效放过几次（不封顶，测试和录像核对用）
var _queued: Array = [] ## 延后的特效 {t, name, at, opts}
var _rng := RandomNumberGenerator.new()
var _font: Font
var _clock := 0.0
var _pool: Array = [] ## 用完的粒子（字典）留着下次复用，不每次命中都新建再丢（2026-11-11 打击感第 7 条）

# ---------- 打击感（2026-11-11，参考开源技能 game-feel；只动表现、不改结算）----------
## 两项修漏，新旧做法都生效：全屏闪白一秒内最多三次（防光敏）；设置里“减少闪烁”时闪白换成很淡的暖色（画面那边乘 flash_scale）。
## 其余做成可切换的新旧两套，feel_new 为 true 是新做法（用户 2026-11-11 定用新版，画面每帧把自己的 feel_new 给过来）：
##   轻中重三档统一配（_tier_hit），停顿按不受倍速影响的真实时间走（tick_real），震屏改冲击量（trauma_add 交给镜头累加）。
var feel_new := false
var real_time := 0.0 ## 真实时间（画面每帧 tick_real 推进），闪白限次和新做法的停顿用它
var trauma_add := 0.0 ## 新做法：这一帧要加给镜头的冲击量（画面读走后清零）
var _flash_times: Array = []
const FLASH_LIMIT := 3 ## 一秒内最多闪白几次
## 三档反馈：停顿秒数、火花粒数、碎片数、体液滴数、闪白、冲击量。
## 冲击量 2026-11-11 加大（用户看对比“没有太大的差别”：原来中档只震约 1 像素、重档约 5 像素，比旧做法的 9、15 还弱）：
## 配合镜头 TRAUMA_MAX 28，现在轻档约 0.4、中档约 4、重档约 14 像素，几下连着打会叠上去。闪白不动。
const TIERS := {
	"light": {"freeze": 0.0, "sparks": 5, "chips": 0, "fluid": 2, "flash": 0.0, "trauma": 0.12},
	"medium": {"freeze": 0.05, "sparks": 10, "chips": 4, "fluid": 4, "flash": 0.18, "trauma": 0.38},
	"heavy": {"freeze": 0.12, "sparks": 28, "chips": 10, "fluid": 8, "flash": 0.55, "trauma": 0.7},
}
const FINAL_FREEZE := 0.15 ## 新做法的最后一击停顿（用户 2026-11-11 定用新版；旧做法 0.4 秒）


## 全屏闪白：一秒内超过三次就不闪了。
func _flash(amount: float) -> void:
	_flash_times = _flash_times.filter(func(t): return real_time - float(t) < 1.0)
	if _flash_times.size() >= FLASH_LIMIT: return
	_flash_times.append(real_time)
	flash_white = maxf(flash_white, amount)


## 画面每帧用真实时间调一次：推进真实时钟；新做法的停顿在这里倒计时（不受倍速、慢放影响）。
## 两次停顿挨得近时取剩下的和新来的里长的那个，只由最后结束的那一次放开，前一次的计时不会把后一次提前打断。
func tick_real(dt: float) -> void:
	real_time += dt
	if feel_new: freeze = maxf(0.0, freeze - dt)


## 新做法的命中反馈：按档配火花、碎片、体液、停顿、闪白、冲击量。hit 的档由画面按伤害给（opts.tier），heavy 算中档，暴击和最后一击算重档。
func _tier_hit(e: Dictionary, u: float) -> void:
	var tier: String = {"hit": str(e.get("tier", "medium")), "heavy": "medium", "crit": "heavy", "final": "heavy"}[e.name]
	var t: Dictionary = TIERS[tier]
	var base_color: Color = e.color
	var hot: Color = Color("ffe27a") if tier == "heavy" else (Color("fff3c4") if tier == "medium" else base_color.lerp(Color.WHITE, 0.4))
	var art := has_sprite(e.name) # 出图的命中图里自带火花、碎甲片，不再另撒
	if not art: _sparks(e.at, int(t.sparks), u * (3.5 if tier == "light" else (5.0 if tier == "medium" else 7.0)), hot)
	if int(t.chips) > 0 and not art: _chips(e.at, int(t.chips), u * 3.5)
	if gore: _spurt(e.at, e.dir, int(t.fluid), u * (2.0 if tier == "light" else (2.8 if tier == "medium" else 3.4)))
	_tier_extra(tier)
	if e.name == "final": freeze = maxf(freeze, FINAL_FREEZE)


## 档位带来的停顿、闪白、冲击量（断肢、掀翻也算重档，单独调这个）。
func _tier_extra(tier: String) -> void:
	var t: Dictionary = TIERS[tier]
	freeze = maxf(freeze, float(t.freeze))
	if float(t.flash) > 0.0: _flash(float(t.flash))
	trauma_add += float(t.trauma)


func _ready() -> void:
	_rng.seed = 20261109
	_font = UiSkin.packed_font()


static func element_color(element: String) -> Color:
	return ELEMENT_COLORS.get(element, ELEMENT_COLORS.neutral)


static func move_fx(move: String) -> String:
	return MOVE_FX.get(move, "pinch")


## 放一个特效并同时放音效；返回特效记录（延后的返回空）。
func play(name: String, at: Vector2, opts: Dictionary = {}) -> Dictionary:
	if not DUR.has(name): return {}
	if name == "gore" and not gore: return {}
	if float(opts.get("delay", 0.0)) > 0.0:
		var later := opts.duplicate(); later.erase("delay")
		_queued.append({"t": _clock + float(opts.delay), "name": name, "at": at, "opts": later})
		return {}
	var to: Vector2 = opts.get("to", at)
	var dir: Vector2 = opts.get("dir", (to - at).normalized() if to.distance_to(at) > 0.5 else Vector2.UP)
	var e := {"name": name, "at": at, "to": to, "dir": dir, "age": 0.0, "dur": float(opts.get("dur", DUR[name])),
		"color": opts.get("color", Color.WHITE), "k": float(opts.get("scale", 1.0)), "actor": int(opts.get("actor", -1)),
		"off": opts.get("off", Vector2.ZERO), "seed": _rng.randi(), "text": str(opts.get("text", "")), "tier": str(opts.get("tier", "medium")),
		"body": float(opts.get("body", 0.0))} # 这只虫在画面上连腿带角有多长（舞台坐标；引草的草叶按它定长短和草尖位置，0 是没给）
	_start(e)
	effects.append(e)
	if effects.size() > 64: effects.pop_front()
	# opts.cue：这一下改放指定的音效（新机制、招牌招特写；清单里没有就照常放特效自己的）。
	# opts.db：这一下的音量加减几分贝（毒伤每跳一下轻一半用 -6）。
	if str(opts.get("cue", "")) != "" and has_sfx(str(opts.cue)): _cue(str(opts.cue), name, float(opts.get("db", 0.0)))
	elif not bool(opts.get("quiet", false)): _sound(name, float(opts.get("db", 0.0)))
	played_fx.append(name)
	counts[name] = int(counts.get(name, 0)) + 1
	if played_fx.size() > 64: played_fx.pop_front()
	return e


## 飘字（招名等），不带声音：声音跟着招式特效走。
## 2026-11-11（用户看第三版录像：大字挤在一起，“硬化”贴着“开打”章）：
##   “开打”章在屏幕上时飘字先不出来、也不计时，等章消失再飘（见 advance、_draw）；
##   同一时间最多 LABEL_MAX 个，再来就把最早的那个撤掉；后来的和还在的会压住时排到它上面、原地不动（先来的往上飘到它下面停住）；
##   字的大小按屏幕算，不跟着镜头拉近放大（view_zoom）。
const LABEL_MAX := 2
var view_zoom := 1.0 ## 镜头现在一共放大几倍（画面每帧给）
func say(text: String, at: Vector2, color: Color = Color("fff6dc"), size_scale: float = 1.0, element: String = "") -> void:
	var labels := effects.filter(func(e): return e.name == "label")
	while labels.size() >= LABEL_MAX: effects.erase(labels.pop_front())
	var e := {"name": "label", "at": at, "to": at, "dir": Vector2.UP, "age": 0.0, "dur": 1.1, "color": color,
		"k": size_scale, "actor": -1, "off": Vector2.ZERO, "seed": 0, "text": text, "el": element}
	var mine := _label_box(e)
	for other in labels:
		var theirs := _label_box(other)
		theirs = theirs.merge(Rect2(theirs.position - Vector2(0, _label_rise(other)), theirs.size)) # 它从现在的位置到飘完经过的地方
		if not mine.grow(mine.size.y * 0.15).intersects(theirs): continue
		e.at.y = theirs.position.y - mine.size.y * 0.75 # 排到它飘完以后的上面
		e["still"] = true
		mine = _label_box(e)
	effects.append(e)


## 飘字的字号（舞台坐标的像素；除过镜头倍数，屏幕上大小不变）。
func _label_px(e: Dictionary) -> float:
	return maxf(8.0, unit * float(e.k) * 0.42 * float(e.k) / maxf(1.0, view_zoom))


## 飘字还要往上飘多少（舞台坐标）：不动的是 0。
func _label_rise(e: Dictionary) -> float:
	if e.get("still", false): return 0.0
	return unit * float(e.k) * 0.6 / maxf(1.0, view_zoom)


## 飘字起点处占的方框（舞台坐标，不算往上飘）。
func _label_box(e: Dictionary) -> Rect2:
	var fs := _label_px(e)
	var w := _font.get_string_size(str(e.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x if _font != null else fs * str(e.text).length()
	return Rect2(Vector2(e.at.x - w * 0.5, e.at.y - fs * 0.65), Vector2(w, fs * 1.1))


## 盖在擂台上的印章还在不在（在的时候飘字先不出来）。开打的字牌 2026-11-16 去掉了，现在没有这种印章，一直是不在。
func sealing() -> bool:
	return false


## 跟着虫走的特效（晕星、喘气、斗志火苗）每帧更新位置。
func track(actor: int, pos: Vector2) -> void:
	for e in effects:
		if int(e.actor) == actor: e.at = pos + e.off


## keep_pieces：回放、跳过时断块照样躺在盆底，只有换下一对时才清。
func clear(keep_pieces: bool = false) -> void:
	effects.clear(); _queued.clear()
	_pool.append_array(particles); particles.clear()
	if ground != null: ground.queue_redraw()
	if keep_pieces: return
	for pc in _pieces:
		if is_instance_valid(pc.node): pc.node.queue_free()
	_pieces.clear()
	shake = 0.0; freeze = 0.0; flash_white = 0.0


func busy() -> bool: return not effects.is_empty() or not particles.is_empty() or not _queued.is_empty()


func _sound(name: String, extra_db: float = 0.0) -> void:
	var id: String = sound_id(name)
	if id.is_empty(): return
	_cue(id, name, extra_db)


## 按编号放一个音效（name 是特效名，只用来取音量微调）。
var last_extra_db := 0.0 ## 最近一个音效额外加减了几分贝（测试看）
func _cue(id: String, name: String = "", extra_db: float = 0.0) -> void:
	played.append(id)
	last_extra_db = extra_db
	if played.size() > 64: played.pop_front()
	if not sound_enabled or not is_inside_tree(): return
	var audio = get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("sfx"): audio.sfx(id, float(SOUND_DB.get(name, 0.0)) + sound_db + extra_db)


func advance(dt: float) -> void:
	_clock += dt
	var due := _queued.filter(func(q): return float(q.t) <= _clock)
	_queued = _queued.filter(func(q): return float(q.t) > _clock)
	for q in due: play(q.name, q.at, q.opts)
	if not feel_new: freeze = maxf(0.0, freeze - dt) # 新做法的停顿按真实时间走，见 tick_real
	flash_white = maxf(0.0, flash_white - dt * 2.5)
	var sealed := sealing()
	for e in effects:
		var before: float = e.age
		if sealed and e.name == "label": continue # 印章在屏幕上时飘字不出来、不计时
		e.age += dt
		if e.name == "spray" and before < TRAVEL and e.age >= TRAVEL:
			play("splash", e.to, {"color": e.color, "scale": e.k})
		elif e.name == "tired" and before < 0.15 and e.age >= 0.15: _breath(e)
	effects = effects.filter(func(e): return e.age < e.dur)
	_advance_pieces(dt)
	for p in particles:
		p.age += dt
		p.v += Vector2(0, p.g) * dt
		p.p += p.v * dt
		p.rot += p.spin * dt
		if p.kind in ["dust", "breath"]: p.v *= pow(0.12, dt)
		if p.kind == "confetti": p.v.x += sin(p.age * 6.0 + p.spin) * 30.0 * dt
		if p.kind == "drop" and p.age >= p.life and gore: _splat(p.p, p.size, p.v)
	# 原地挤掉用完的粒子，用完的放回池子复用（不每帧新建数组、不每次命中新建字典）；最多留 600 粒，多的从最早的丢。
	var keep := 0
	var drop_old := maxi(0, particles.size() - 600)
	for r in particles.size():
		var p2: Dictionary = particles[r]
		if r >= drop_old and p2.age < p2.life:
			particles[keep] = p2; keep += 1
		else: _pool.append(p2)
	particles.resize(keep)
	queue_redraw()
	if ground != null: ground.queue_redraw()


# ---------- 液体飞溅序列帧（2026-11-11：用户说程序画的液滴不好，出图换掉；没有图时退回程序画法）----------
## 图在 fx/splash_<颜色>_<甩出 fling／溅开 burst／液滴 bits>.png，一条 6 帧；帧大小和锚点在 splash.json（process.py 切的）。
## 体液是绿色；喷液招溅开用攻击方的系色（甲琥珀、刃冰蓝、翅薄荷、毒紫、无系奶黄）。
## 动画放完，最后一帧当地上的水渍留 STAIN_LIFE 秒（后一半慢慢变淡），画在虫子底下那层（ground）。
const SPLASH_DIR := "res://assets/minigames/battle/fx/"
const ELEMENT_FLUID := {"甲": "amber", "刃": "blue", "翅": "mint", "毒": "purple", "neutral": "cream"}
const FLING_STEP := 0.055 ## 甩出每帧几秒
const BURST_STEP := 0.06 ## 溅开每帧几秒
const STAIN_LIFE := 4.0
static var _splash := {} ## "颜色_排" → Texture2D（没有图记 null）；"meta" → splash.json
var ground: Node2D: ## 地上的水渍画在这层（画面放在虫子底下）；没有就画在特效层
	set(v):
		ground = v
		if v != null and not v.draw.is_connected(_draw_ground): v.draw.connect(_draw_ground)


static func _splash_tex(key: String, row: String) -> Texture2D:
	var id := key + "_" + row
	if not _splash.has(id):
		var path := SPLASH_DIR + "splash_%s.png" % id
		var tex: Texture2D = null
		if ResourceLoader.exists(path): tex = load(path)
		elif FileAccess.file_exists(path): tex = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))
		_splash[id] = tex
	return _splash[id]


static func _splash_meta(key: String, row: String) -> Dictionary:
	if not _splash.has("meta"):
		var text := FileAccess.get_file_as_string(SPLASH_DIR + "splash.json") if FileAccess.file_exists(SPLASH_DIR + "splash.json") else ""
		var parsed = JSON.parse_string(text) if text != "" else null
		_splash["meta"] = parsed if parsed is Dictionary else {}
	return _splash.meta.get(key, {}).get(row, {})


static func has_splash() -> bool:
	return _splash_tex("green", "fling") != null and not _splash_meta("green", "fling").is_empty()


static func fluid_key(c: Color) -> String:
	if c == Color.WHITE or c.is_equal_approx(FLUID): return "green"
	for el in ELEMENT_COLORS:
		if c.is_equal_approx(ELEMENT_COLORS[el]): return ELEMENT_FLUID[el]
	return "green"


## 放一段序列帧：width 是画出来多宽（像素），rot 是朝向（甩出的图朝右画），fixed ≥ 0 时只画那一帧、直接当水渍。
func _seq(row: String, key: String, at: Vector2, rot: float, width: float, step: float, delay: float = 0.0, fixed: int = -1) -> void:
	var m := _splash_meta(key, row)
	if m.is_empty() or _splash_tex(key, row) == null: return
	var shown := 0.0 if fixed >= 0 else step * 5.0
	_particle("seq", at, Vector2.ZERO, shown + STAIN_LIFE, width / maxf(float(m.size[0]), 1.0), Color.WHITE, 0.0, delay)
	var d: Dictionary = particles[-1]
	d.rot = rot; d.row = row; d.key = key; d.step = step; d.fixed = fixed
	d.flip = cos(rot) < 0.0 # 朝左甩时上下翻过来，高光留在上面


func _draw_seq(ci: CanvasItem, p: Dictionary) -> void:
	var tex := _splash_tex(p.key, p.row)
	var m := _splash_meta(p.key, p.row)
	var fw: float = m.size[0]
	var fh: float = m.size[1]
	var f: int = int(p.fixed) if int(p.fixed) >= 0 else mini(5, int(p.age / float(p.step)))
	var stain: float = p.age - (0.0 if int(p.fixed) >= 0 else float(p.step) * 5.0)
	var a := 1.0 if stain < 0.0 else 0.9 * (1.0 - maxf(0.0, stain - STAIN_LIFE * 0.5) / (STAIN_LIFE * 0.5))
	var anchor := Vector2(float(m.anchor[0]), float(m.anchor[1]))
	# 擂台是斜着看的：朝上下甩时把屏幕上的竖向压扁（越接近竖直压得越多），不然转 90 度的溅痕像竖着的草叶。
	var tf := Transform2D(float(p.rot), Vector2(p.size, p.size * (-1.0 if p.flip else 1.0)), 0.0, Vector2.ZERO)
	tf = tf.scaled(Vector2(1.0, lerpf(1.0, 0.65, absf(sin(float(p.rot))))))
	tf.origin = p.p
	ci.draw_set_transform_matrix(tf)
	ci.draw_texture_rect_region(tex, Rect2(-anchor, Vector2(fw, fh)), Rect2(f * fw, 0, fw, fh), Color(1, 1, 1, a))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## 序列帧还在动时画在特效层（液体飞在空中）；放完变成水渍后画在 ground（虫子底下）。
func _seq_on_ground(p: Dictionary) -> bool:
	return ground != null and p.age >= (0.0 if int(p.fixed) >= 0 else float(p.step) * 5.0)


func _draw_ground() -> void:
	for p in particles:
		if p.kind == "seq" and p.age >= 0.0 and _seq_on_ground(p): _draw_seq(ground, p)
	# 出图的终结特效画在地面层（虫子底下），像地上裂开的冲击波：最后一击推近 1.6 倍时画在上层会把输的虫整个盖住。
	for e in effects:
		if e.name in GROUND_SPRITES and float(e.age) >= 0.0: _draw_sprite(e, clampf(float(e.age) / float(e.dur), 0.0, 1.0), unit * float(e.k), ground)


# ---------- 起手：粒子、震屏、定格 ----------

func _start(e: Dictionary) -> void:
	var u: float = unit * e.k
	var at: Vector2 = e.at
	if feel_new and e.name in ["hit", "heavy", "crit", "final"]:
		_tier_hit(e, u)
		return
	if feel_new and e.name in ["sever", "flip"]: _tier_extra("heavy")
	match e.name:
		# 受击溅体液（2026-11-10 用户问对打怎么没飞溅了：换新画面时只留了火花，接回来）：顺着挨打的方向喷，重击、暴击喷得多。
		"hit":
			_sparks(at, 8, u * 4.0, e.color.lerp(Color.WHITE, 0.4)); shake = maxf(shake, 3.0)
			if gore: _spurt(at, e.dir, 3, u * 2.2)
		"heavy":
			_sparks(at, 12, u * 5.0, Color("fff3c4")); _chips(at, 7, u * 3.0); shake = maxf(shake, 9.0)
			if gore: _spurt(at, e.dir, 6, u * 2.8)
		"crit":
			_sparks(at, 20, u * 7.0, Color("ffe27a")); _chips(at, 10, u * 4.0)
			freeze = maxf(freeze, 0.14); _flash(0.55); shake = maxf(shake, 15.0)
			if gore: _spurt(at, e.dir, 9, u * 3.4)
		"final":
			_sparks(at, 28, u * 8.0, Color("fff0a0")); _chips(at, 12, u * 4.5)
			freeze = maxf(freeze, 0.4); _flash(0.9); shake = maxf(shake, 20.0)
		"hit_sting", "hit_sting_poison", "hit_clamp", "hit_lift", "hit_ram", "hit_bite", "hit_spray", "hit_dust", "hit_wrap":
			# 按出招方式的命中特效：照普通命中震一下；会心一击（tier heavy）再定格、闪白一下。
			_sparks(at, 6, u * 3.0, Color("fff3c4")); shake = maxf(shake, 4.0)
			if str(e.tier) == "heavy":
				freeze = maxf(freeze, 0.14); _flash(0.45); shake = maxf(shake, 12.0)
		"gong": # 开打盖章落定：轻轻一震（不闪白）
			if feel_new: trauma_add += 0.3
			else: shake = maxf(shake, 6.0)
		"block": _sparks(at, 6, u * 3.0, Color("e8f2ff"), e.dir.rotated(PI))
		"super": _sparks(at, 14, u * 6.0, e.color); _shards(at, 8, u * 3.5, e.color); shake = maxf(shake, 6.0)
		"splash": _drops(at, 10, u * 2.5, e.color if e.color != Color.WHITE else FLUID, 0.35)
		"poison": for k in 9: _particle("bubble", at + Vector2(_rng.randf_range(-0.5, 0.5) * u, _rng.randf_range(-0.2, 0.3) * u), Vector2(_rng.randf_range(-8, 8), -u * _rng.randf_range(0.6, 1.2)), _rng.randf_range(0.5, 1.0), u * _rng.randf_range(0.07, 0.14), Color("a35ad6"), 0.0, k * 0.07)
		"heal": for k in 12: _particle("mote", at + Vector2(_rng.randf_range(-0.6, 0.6) * u, _rng.randf_range(-0.1, 0.4) * u), Vector2(0, -u * _rng.randf_range(0.5, 1.0)), _rng.randf_range(0.7, 1.1), u * _rng.randf_range(0.05, 0.1), Color("8cf08a"), 0.0, k * 0.05)
		"dash", "turn", "rise", "flip":
			var n: int = {"dash": 6, "turn": 14, "rise": 6, "flip": 10}[e.name]
			for k in n:
				var a: float = (TAU * k / n) if e.name != "dash" else (e.dir.angle() + PI + _rng.randf_range(-0.7, 0.7))
				_particle("dust", at + Vector2.from_angle(a) * u * 0.3, Vector2.from_angle(a) * u * _rng.randf_range(1.0, 2.2), _rng.randf_range(0.45, 0.7), u * _rng.randf_range(0.18, 0.3), Color("cdb98f"))
		"sever": _chips(at, 6, u * 3.0); if gore: _drops(at, 4, u * 2.5, FLUID, 0.3)
		"gore": _drops(at, 7, u * 3.0, FLUID, 0.35)
		# 斗志气流（没有图时）：脚边往上飘的淡黄光点，不是火。
		"spirit_aura": for k in 14: _particle("mote", at + Vector2(_rng.randf_range(-0.6, 0.6) * u, _rng.randf_range(0.0, 0.45) * u), Vector2(0, -u * _rng.randf_range(0.45, 0.9)), _rng.randf_range(0.8, 1.2), u * _rng.randf_range(0.05, 0.1), Color("fff0a0"), 0.0, k * 0.05)
		"spirit": for k in 16: _particle("ember", at + Vector2(_rng.randf_range(-0.5, 0.5) * u, _rng.randf_range(0.0, 0.4) * u), Vector2(_rng.randf_range(-10, 10), -u * _rng.randf_range(1.0, 2.0)), _rng.randf_range(0.5, 0.9), u * _rng.randf_range(0.08, 0.16), Color("ff8a2a"), 0.0, k * 0.05)
		"confetti":
			for k in 90:
				var colors := [Color("e85a5a"), Color("f2c94c"), Color("6fcf97"), Color("56ccf2"), Color("bb6bd9"), Color("ffffff")]
				_particle("confetti", Vector2(_rng.randf_range(-0.5, 0.5) * unit * 30.0, -_rng.randf_range(0.0, 1.0) * unit * 4.0) + at, Vector2(_rng.randf_range(-40, 40), _rng.randf_range(60, 140)), _rng.randf_range(2.2, 3.0), _rng.randf_range(5.0, 9.0), colors[k % colors.size()], _rng.randf_range(-6, 6), 0.0, 20.0)
		"enter": for k in 10: _particle("dust", at + Vector2.from_angle(TAU * k / 10.0) * u * 0.35, Vector2.from_angle(TAU * k / 10.0) * u * 1.6, 0.5, u * 0.22, Color("cdb98f"))
		"passive": for k in 10: _particle("mote", at + Vector2.from_angle(TAU * k / 10.0) * u * 0.5, Vector2.from_angle(TAU * k / 10.0) * u * 0.9, 0.7, u * 0.06, e.color.lerp(Color.WHITE, 0.4), 0.0, k * 0.02)
		"toss", "lift", "dive":
			for k in 8: _particle("dust", e.to + Vector2.from_angle(TAU * k / 8.0) * u * 0.3, Vector2.from_angle(TAU * k / 8.0) * u * 1.8, 0.5, u * 0.22, Color("cdb98f"), 0.0, 0.3 if e.name != "lift" else 0.1)
			_chips(e.to, 5, u * 3.0); shake = maxf(shake, 7.0 if e.name != "lift" else 9.0)
		"shove", "streak", "kick":
			for k in 6: _particle("dust", at + Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.2, 0.2)) * u, -e.dir.rotated(_rng.randf_range(-0.6, 0.6)) * u * _rng.randf_range(1.0, 2.0), _rng.randf_range(0.4, 0.6), u * _rng.randf_range(0.16, 0.26), Color("cdb98f"))
			if e.name == "kick": shake = maxf(shake, 5.0)
		"sand":
			for k in 18: _particle("dust", at + e.dir * u * 0.3, (e.to - at).rotated(_rng.randf_range(-0.35, 0.35)) * _rng.randf_range(1.6, 2.6), _rng.randf_range(0.4, 0.7), u * _rng.randf_range(0.12, 0.26), Color("d9c08a"), 0.0, k * 0.01)
		"gale":
			for k in 10: _particle("mote", at + Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.5, 0.5)) * u, (e.to - at).rotated(_rng.randf_range(-0.3, 0.3)) * _rng.randf_range(1.2, 2.0), _rng.randf_range(0.5, 0.8), u * _rng.randf_range(0.06, 0.1), e.color.lerp(Color.WHITE, 0.5), 0.0, k * 0.04)
		"flare": _flash(0.35)
		"shell": for k in 6: _particle("mote", at + Vector2.from_angle(TAU * k / 6.0) * u * 0.9, -Vector2.from_angle(TAU * k / 6.0) * u * 0.8, 0.5, u * 0.07, e.color.lerp(Color.WHITE, 0.5))
		"drain": for k in 8: _particle("mote", at + Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3)) * u, (e.to - at) / 0.5, 0.5, u * _rng.randf_range(0.06, 0.1), Color("8cf08a"), 0.0, k * 0.03)
		"counter": _sparks(at, 10, u * 5.0, Color("ffe27a")); shake = maxf(shake, 6.0)
		"pose": for k in 10: _particle("mote", at + Vector2.from_angle(TAU * k / 10.0) * u * 0.8, Vector2.from_angle(TAU * k / 10.0) * u * 0.6 + Vector2(0, -u * 0.5), 1.0, u * 0.07, Color("fff2a8"), 0.0, k * 0.08)


func _particle(kind: String, p: Vector2, v: Vector2, life: float, size: float, color: Color, spin: float = 0.0, delay: float = 0.0, g: float = 0.0) -> void:
	var d: Dictionary = _pool.pop_back() if not _pool.is_empty() else {}
	d.clear()
	d.kind = kind; d.p = p; d.v = v; d.age = -delay; d.life = life; d.size = size; d.color = color
	d.rot = _rng.randf() * TAU; d.spin = spin; d.g = g
	particles.append(d)


func _sparks(at: Vector2, n: int, speed: float, color: Color, bias: Vector2 = Vector2.ZERO) -> void:
	for k in n:
		var a := TAU * k / n + _rng.randf_range(-0.3, 0.3)
		var d := Vector2.from_angle(a)
		if bias != Vector2.ZERO: d = (d * 0.6 + bias * 0.8).normalized()
		_particle("spark", at, d * speed * _rng.randf_range(0.5, 1.0), _rng.randf_range(0.18, 0.32), unit * 0.05, color)


func _chips(at: Vector2, n: int, speed: float) -> void:
	for k in n:
		var d := Vector2.from_angle(_rng.randf() * TAU)
		_particle("chip", at, d * speed * _rng.randf_range(0.4, 1.0), _rng.randf_range(0.4, 0.6), unit * _rng.randf_range(0.05, 0.09), SHELL.lightened(_rng.randf() * 0.3), _rng.randf_range(-14, 14), 0.0, unit * 6.0)


func _shards(at: Vector2, n: int, speed: float, color: Color) -> void:
	for k in n:
		var d := Vector2.from_angle(TAU * k / n)
		_particle("shard", at, d * speed, 0.45, unit * 0.12, color, _rng.randf_range(-8, 8))


func _drops(at: Vector2, n: int, speed: float, color: Color, life: float) -> void:
	if has_splash(): # 溅开：一团液体砸在地上向四周溅，最后一帧留成水渍
		_seq("burst", fluid_key(color), at, 0.0, speed * (0.18 + 0.018 * n), BURST_STEP)
		return
	for k in n:
		var d := Vector2.from_angle(_rng.randf() * TAU)
		_particle("drop", at, d * speed * _rng.randf_range(0.4, 1.0), life * _rng.randf_range(0.7, 1.0), unit * _rng.randf_range(0.025, 0.045), color)


## 顺着 dir 喷出一股体液（扇面 ±50°），落地留一摊。
func _spurt(at: Vector2, dir: Vector2, n: int, speed: float) -> void:
	var d0 := dir.normalized() if dir.length() > 0.01 else Vector2.UP
	if has_splash(): # 甩出：伤口挤出一团、拉长、断成液滴往外飞、落地拉成溅痕；伤得重甩出两三股
		var count := 1 if n <= 4 else (2 if n <= 7 else 3)
		# 只分朝左、朝右，上下最多斜 35 度：转成竖直的溅痕在斜着看的擂台上像一丛草叶（录像里看出来的）。
		var a0 := d0.angle()
		var side := 0.0 if cos(a0) >= 0.0 else PI
		var tilt := clampf(wrapf(a0 - side, -PI, PI), -0.6, 0.6)
		# 起点顺着甩的方向挪出虫身、整股缩小（宽 0.3 倍速度）：原来从命中点起甩、宽 0.42 倍，方向又是攻击方往挨打方，
		# 整股横穿挨打的虫，暴击推近时把虫盖住了（2026-11-11 加强打击感的录像里看出来的）。
		for k in count:
			var rot := side + tilt + (k - (count - 1) * 0.5) * 0.45 + _rng.randf_range(-0.12, 0.12)
			var from := at + Vector2.from_angle(rot) * speed * 0.18
			_seq("fling", "green", from, rot, speed * 0.3 * (1.0 if k == 0 else 0.75), FLING_STEP, k * 0.03)
		return
	for k in n:
		var d := d0.rotated(_rng.randf_range(-0.9, 0.9))
		_particle("drop", at, d * speed * _rng.randf_range(0.5, 1.0), _rng.randf_range(0.25, 0.4), unit * _rng.randf_range(0.025, 0.045), FLUID if k % 3 else FLUID.darkened(0.25))


## 断下来的部件（骨架 cut_off 复制出来的那块）：从断口飞出去、转着落地、弹一下，之后一直躺在盆底（这一对打完清掉）。
## 落地处溅一摊体液。断块节点由画面放在虫子底下那层（和特效同一坐标）。
var _pieces: Array = [] ## {node, p 地面上的位置, v, spin, age, k, r 断块从断口到最远一角多远}
const PIECE_FLIGHT := 0.55
const PIECE_HOP := 0.25
## 断块只能落在盆底里（主管 2026-11-11：有时飞出盆外落到长凳上）：碰到盆壁就停下。bowl_radius 为 0 时不限。
var bowl_center := Vector2.ZERO
var bowl_radius := 0.0 ## 竖向半径
var bowl_aspect := 1.0 ## 横向比竖向宽多少（擂台的绳圈是椭圆）

func throw_piece(piece: Node2D, dir: Vector2, k: float = 1.0) -> void:
	var d := (dir.normalized() if dir.length() > 0.01 else Vector2.UP).rotated(_rng.randf_range(-0.5, 0.5))
	var r := 0.0
	for sp in piece.find_children("*", "Sprite2D", true, false):
		if sp.texture == null: continue
		var t: Transform2D = piece.get_global_transform().affine_inverse() * sp.get_global_transform()
		var rect: Rect2 = sp.get_rect()
		for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]: r = maxf(r, (t * corner).length())
	_pieces.append({"node": piece, "p": piece.position, "v": d * unit * k * _rng.randf_range(2.6, 3.4), "spin": _rng.randf_range(7.0, 12.0) * (1.0 if _rng.randf() < 0.5 else -1.0), "age": 0.0, "k": k, "base": piece.scale, "r": r})


func _advance_pieces(dt: float) -> void:
	for pc in _pieces:
		var node: Node2D = pc.node
		if not is_instance_valid(node): continue
		var before: float = pc.age
		pc.age += dt
		var t: float = pc.age
		if t > PIECE_FLIGHT + PIECE_HOP + 0.4: continue # 躺着不动
		pc.p += pc.v * dt
		pc.v *= pow(0.25 if t < PIECE_FLIGHT else 0.02, dt)
		if bowl_radius > 0.0:
			var off: Vector2 = pc.p - bowl_center
			off.x /= bowl_aspect
			var lim := maxf(0.0, bowl_radius - float(pc.r))
			if off.length() > lim:
				var back := off.normalized() * lim
				pc.p = bowl_center + Vector2(back.x * bowl_aspect, back.y)
				pc.v = Vector2.ZERO; pc.spin = float(pc.spin) * 0.3
		node.rotation += pc.spin * dt * (1.0 if t < PIECE_FLIGHT else 0.35)
		var h := 0.0
		if t < PIECE_FLIGHT: h = sin(t / PIECE_FLIGHT * PI) * unit * pc.k * 0.9
		elif t < PIECE_FLIGHT + PIECE_HOP: h = sin((t - PIECE_FLIGHT) / PIECE_HOP * PI) * unit * pc.k * 0.18
		node.position = pc.p + Vector2(0, -h)
		node.scale = pc.base * (1.0 + h / maxf(unit * pc.k, 1.0) * 0.35)
		if before < PIECE_FLIGHT and t >= PIECE_FLIGHT:
			if gore:
				_drops(pc.p, 4, unit * pc.k * 1.4, FLUID, 0.25)
				_splat(pc.p, unit * pc.k * 0.12)
			_chips(pc.p, 3, unit * pc.k * 1.5)
			node.modulate = Color(0.82, 0.8, 0.76)


## 落地溅痕：dir 是落下来时的速度方向（没有就是一摊圆的）；留 4 秒，后一半慢慢变淡。
func _splat(p: Vector2, r: float, dir: Vector2 = Vector2.ZERO) -> void:
	if has_splash(): return # 有序列帧时溅开的最后一帧就是水渍
	_particle("splat", p, Vector2.ZERO, 4.0, r * 1.1, FLUID.darkened(0.15))
	var mark: Dictionary = particles[-1]
	if dir.length() > 1.0:
		mark.rot = dir.angle(); mark["stretch"] = 2.4
	else: mark["stretch"] = 1.2


func _breath(e: Dictionary) -> void:
	var u: float = unit * e.k
	for k in 3:
		_particle("breath", e.at + e.dir * u * 0.3, (e.dir * 0.8 + Vector2(_rng.randf_range(-0.4, 0.4), -0.3)) * u * 1.2, 0.8, u * (0.12 + k * 0.05), Color(1, 1, 1, 0.75), 0.0, k * 0.12)
	_particle("sweat", e.at + Vector2(u * 0.35, -u * 0.25), Vector2(u * 0.2, -u * 0.3), 0.6, u * 0.08, Color("bfe6ff"), 0.0, 0.1, u * 4.0)


# ---------- 画 ----------

func _draw() -> void:
	for p in particles:
		if p.age < 0.0: continue
		_draw_particle(p)
	var sealed := sealing()
	for e in effects:
		if sealed and e.name == "label": continue
		var u: float = clampf(e.age / maxf(e.dur, 0.001), 0.0, 1.0)
		_draw_effect(e, u)


func _draw_particle(p: Dictionary) -> void:
	var t: float = clampf(p.age / maxf(p.life, 0.001), 0.0, 1.0)
	var c: Color = p.color
	match p.kind:
		"seq":
			if not _seq_on_ground(p): _draw_seq(self, p)
		"spark":
			var tail: Vector2 = p.v * 0.04
			draw_line(p.p - tail, p.p, Color(c, 1.0 - t), maxf(1.0, p.size * (1.0 - t) * 2.0), true)
		"chip":
			var s: float = p.size
			var pts := PackedVector2Array([Vector2(-s, -s * 0.6), Vector2(s, -s * 0.3), Vector2(s * 0.6, s * 0.7), Vector2(-s * 0.7, s * 0.5)])
			draw_set_transform(p.p, p.rot, Vector2.ONE)
			draw_colored_polygon(pts, Color(c, 1.0 - t * t))
			draw_set_transform_matrix(Transform2D.IDENTITY)
		"shard":
			var s2: float = p.size * (1.0 - t * 0.5)
			draw_set_transform(p.p, p.rot, Vector2.ONE)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -s2), Vector2(s2 * 0.4, 0), Vector2(0, s2), Vector2(-s2 * 0.4, 0)]), Color(c, 1.0 - t))
			draw_set_transform_matrix(Transform2D.IDENTITY)
		"dust":
			draw_circle(p.p, p.size * (0.6 + t * 0.9), Color(c, 0.55 * (1.0 - t)))
		"breath":
			draw_circle(p.p, p.size * (0.7 + t), Color(c, c.a * (1.0 - t)))
		"drop":
			# 体液小液滴（主管 2026-11-11：原来是扁平的大圆点，像色块）：前头圆、后面拖尖，顺着飞的方向拉长，左上一点高光。
			var sp: float = p.v.length()
			var dir: Vector2 = p.v / sp if sp > 1.0 else Vector2.DOWN
			var s4: float = p.size
			var tail: float = clampf(sp * 0.02, s4 * 1.0, s4 * 2.6)
			for layer in 2: # 先画深一档的边，再画浅一点的液体，看着是一颗有厚度的水珠
				var r4: float = s4 * (1.0 if layer == 0 else 0.7)
				var pts2 := PackedVector2Array()
				for k in 7: pts2.append(p.p + dir.rotated(deg_to_rad(-90.0 + k * 30.0)) * r4)
				pts2.append(p.p - dir * tail * (1.0 if layer == 0 else 0.75))
				draw_colored_polygon(pts2, c.darkened(0.3) if layer == 0 else Color(c.lightened(0.15), 0.9))
			draw_circle(p.p + dir * s4 * 0.25 + Vector2(-0.3, -0.3) * s4, s4 * 0.3, Color(1, 1, 1, 0.85))
		"splat":
			# 落地的溅痕：顺着落下来的方向拉长，前面甩出一两颗小点；先留一会儿，再慢慢变淡。
			var a2: float = 0.7 * (1.0 - maxf(0.0, t - 0.5) / 0.5)
			var st: float = float(p.get("stretch", 1.2))
			draw_set_transform(p.p, p.rot, Vector2(st, 1.0))
			draw_circle(Vector2.ZERO, p.size, Color(c.darkened(0.2), a2))
			draw_circle(Vector2(p.size * 0.85, 0), p.size * 0.6, Color(c.darkened(0.2), a2))
			draw_circle(Vector2(p.size * 0.1, 0), p.size * 0.65, Color(c.lightened(0.2), a2 * 0.8)) # 中间浅一点，像一摊有厚度的液体
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_circle(p.p + Vector2(-0.3, -0.35) * p.size, p.size * 0.22, Color(1, 1, 1, a2 * 0.7))
			if st > 1.5: draw_circle(p.p + Vector2.from_angle(p.rot) * p.size * (st + 1.6), p.size * 0.32, Color(c, a2))
		"bubble":
			var r: float = p.size * (1.0 + t * 0.5)
			var a := 1.0 if t < 0.85 else (1.0 - t) / 0.15
			draw_circle(p.p, r, Color(c, 0.45 * a))
			draw_arc(p.p, r, 0, TAU, 16, Color(c.lightened(0.4), a), 1.5, true)
			draw_circle(p.p + Vector2(-r, -r) * 0.35, r * 0.25, Color(1, 1, 1, 0.7 * a))
		"mote", "ember":
			var glow := Color(c, 0.35 * (1.0 - t))
			draw_circle(p.p, p.size * 2.2, glow)
			draw_circle(p.p, p.size * (1.0 - t * 0.5), Color(c.lightened(0.5), 1.0 - t))
			if p.kind == "mote" and c.g > c.r:
				draw_line(p.p + Vector2(-p.size * 1.6, 0), p.p + Vector2(p.size * 1.6, 0), Color(1, 1, 1, 0.8 * (1.0 - t)), 1.5)
				draw_line(p.p + Vector2(0, -p.size * 1.6), p.p + Vector2(0, p.size * 1.6), Color(1, 1, 1, 0.8 * (1.0 - t)), 1.5)
		"sweat":
			var s3: float = p.size
			draw_colored_polygon(PackedVector2Array([p.p + Vector2(0, -s3 * 1.6), p.p + Vector2(s3, 0), p.p + Vector2(0, s3), p.p + Vector2(-s3, 0)]), Color(c, 1.0 - t))
		"confetti":
			draw_set_transform(p.p, p.rot, Vector2(1.0, absf(sin(p.age * 5.0 + p.spin)) * 0.8 + 0.2))
			draw_rect(Rect2(Vector2(-p.size * 0.5, -p.size * 0.3), Vector2(p.size, p.size * 0.6)), Color(c, minf(1.0, (p.life - p.age) * 2.0)))
			draw_set_transform_matrix(Transform2D.IDENTITY)



# ---------- 出图的特效序列帧（2026-11-11，art_work/battle_art_20261110 的 queue_fx 那 17 张）----------
## 用户说特效“都是像素做的，没有去生成素材”，换成出图。fx_<名>.png 一排 6 帧，帧大小在 fx/fx.json，一格（cell）= 128 源像素；
## 有图就画图，按 SPRITES 定位置、大小和朝向，没有图照旧用程序画法。有图的命中类不再另撒程序火花和碎片（图里自带）。
## 配置：[画在哪（at 起点／to 目标／mid 中间）, 一格画多宽（几个特效单位）, 朝向（none 不转／dir 图里朝右的转到 dir／dir90 图里朝上的转到 dir）, 按系上色]
## 按系上色的图是白灰色画的，乘上系色（淡一点）。
const SPRITES := {
	"hit": ["at", 1.5, "none", false], "heavy": ["at", 1.8, "none", false], "crit": ["at", 2.2, "none", false], # 中心有实心星，推近时别太大
	"block": ["at", 1.8, "dir", false], "super": ["at", 1.6, "none", true], "sever": ["at", 2.2, "none", false],
	"pinch": ["to", 1.8, "dir90", true], "butt": ["to", 2.0, "dir90", true], "stab": ["mid", 2.4, "dir", true],
	"slash": ["to", 2.2, "dir", true], "fan": ["mid", 2.6, "dir", true], "silk": ["to", 2.0, "none", false],
	"glow": ["at", 2.4, "none", false], "chirp": ["at", 2.8, "none", true], "lift": ["to", 2.0, "none", true],
	"grip": ["to", 1.8, "dir90", true], "shove": ["to", 2.0, "dir", true], "kick": ["to", 1.6, "none", true],
	"dive": ["to", 2.4, "none", true], "gale": ["to", 3.0, "none", true], "sand": ["mid", 2.6, "dir", false],
	"poison": ["at", 1.2, "none", false], "buff": ["at", 1.8, "none", false], "debuff": ["at", 1.8, "none", false],
	"heal": ["at", 1.8, "none", false], "dizzy": ["at", 1.2, "none", false], "tired": ["at", 1.0, "none", false],
	"shell": ["at", 2.0, "none", false], "web": ["at", 2.6, "none", false], "flare": ["at", 2.6, "none", false],
	"dash": ["at", 1.8, "dir", false], "turn": ["at", 2.0, "none", false], "dodge": ["at", 1.8, "dir", true],
	"flip": ["at", 2.2, "none", false], "rise": ["at", 1.8, "none", false], "enter": ["at", 2.0, "none", false],
	"final": ["at", 3.6, "none", false], ## 画在地面层、虫子底下（_draw_ground），不挡虫
	# 16 类招牌招的出图特效：图是 cls_<名>.png，一排 6 帧、每帧 256×256（两格）。
	"cls_toss": ["to", 0.98, "none", false],
	"cls_shell": ["to", 0.98, "none", false],
	"cls_dash": ["mid", 1.04, "dir", false],
	"cls_stink": ["to", 1.04, "none", false],
	"cls_glow": ["at", 1.14, "none", false],
	"cls_grab": ["to", 0.94, "none", false],
	"cls_powder": ["to", 1.04, "none", false],
	"cls_dive": ["to", 1.14, "none", false],
	"cls_song": ["at", 1.25, "none", false],
	"cls_kick": ["to", 0.98, "none", false],
	"cls_scythe": ["to", 0.98, "none", false],
	"cls_sting": ["to", 0.94, "none", false],
	"cls_swarm": ["to", 1.04, "none", false],
	"cls_web": ["to", 1.04, "none", false],
	"cls_tail": ["to", 0.98, "none", false],
	"cls_roll": ["to", 1.04, "none", false],
	"cls_burrow": ["to", 1.04, "none", false],
	"cls_frost": ["to", 1.04, "none", false],
	# 10 个新专属招（2026-11-19，cls_u_<名>.png，同招牌招一排 6 帧、每帧 256×256）：增益类画在自己身上（at），其余画在对方身上；刺、残影图里从左往右，按出招方向转。
	"cls_u_lasso": ["to", 1.0, "none", false], "cls_u_swarmdance": ["to", 1.04, "none", false], "cls_u_thinmist": ["to", 1.04, "none", false],
	"cls_u_honeydew": ["at", 1.04, "none", false], "cls_u_frostwing": ["at", 1.1, "none", false], "cls_u_ripple": ["to", 1.04, "none", false],
	"cls_u_spikeram": ["to", 0.98, "none", false], "cls_u_migrate": ["at", 1.1, "dir", false], "cls_u_bubblestab": ["mid", 1.04, "dir", false],
	"cls_u_icebite": ["to", 0.94, "none", false],
	# 2026-11-15 美术第二批：招式、事件特效（fx_<名>.png，一排 6 帧、每帧 256×256 两格，art_work/placeholder_art_20261115/），原来都是程序画的。
	# 换打法 switch（纸签翻面，画在虫的上方）、收回 recall（绿环往虫身上收拢）2026-11-16 美术重切后也用图了（原来切出来是空的）。
	# 图不带字：反击、开局锣、抽签上的字由 _draw_effect 按文本表另叠（battle.ui.fx_counter、battle.ui.fx_gong，抽签、换打法写 e.text）。
	"toss": ["to", 1.04, "none", false], "streak": ["mid", 1.2, "dir", false], "wingslap": ["to", 1.0, "dir", false],
	"hush": ["at", 1.0, "none", false], "eyespot": ["at", 1.0, "none", false], "drain": ["mid", 1.1, "dir", false],
	"counter": ["at", 1.0, "none", false], "spray": ["mid", 1.2, "dir", false], "fly": ["at", 1.0, "dir", false],
	"tease": ["to", 1.0, "none", false], "spirit": ["at", 1.0, "none", false], "pose": ["at", 1.2, "none", false],
	"tease_grass": ["at", 0.83, "none", false], "spirit_aura": ["at", 1.8, "none", false], # 2026-11-16 引草撩拨、斗志气流（摆法见 _draw_sprite 里 tease_grass 那段）
	"cheer": ["at", 1.4, "none", false], "sigh": ["at", 1.4, "none", false], # 开局锣 gong 2026-11-16 起不画（用户：开打的那个“开打”字样不要了），只响锣声
	"lots": ["at", 1.1, "none", false], "switch": ["at", 1.1, "none", false], "recall": ["at", 1.1, "none", false],
	"passive": ["at", 1.0, "none", true],
	# 按出招方式的命中特效（2026-11-17）：图是 fx_hit_<名>.png，一排 6 帧；刺光图里从左下刺向右上，按出招方向转（dir45）。
	"hit_sting": ["at", 0.6, "dir45", false], "hit_sting_poison": ["at", 0.65, "dir45", false],
	"hit_clamp": ["at", 0.6, "dir90", false], "hit_lift": ["at", 0.75, "none", false],
	# 撞、咬、喷、喷粉、缠（喷和喷粉图里从左往右喷，按出招方向转）。
	"hit_ram": ["at", 0.6, "none", false], "hit_bite": ["at", 0.55, "dir90", false], "hit_spray": ["at", 0.65, "dir", false],
	"hit_dust": ["at", 0.7, "dir", false], "hit_wrap": ["at", 0.6, "none", false]
}
## 贴地的出图特效画在地面层、虫子底下（终结冲击、扬尘、尘圈、蛛网）：最后一击推近 1.6 倍时画在上层会把虫盖住（2026-11-11 录像）。
const GROUND_SPRITES := ["final", "flip", "dash", "turn", "rise", "enter", "web"]
const FINAL_SPRITE := {"甲": "final_jia", "刃": "final_ren", "翅": "final_chi", "毒": "final_du", "neutral": "final_neutral"}
static var _fx_meta := {}
var label_top := -INF ## 飘字能飘到的最高处（舞台坐标）：顶上名牌的下沿，斗虫画面每帧按镜头算好给
var zoom_comp := 1.0 ## 镜头推近倍数（画面每帧给）：出图特效不跟着推近放大，屏幕上保持原尺寸，免得最后一击推近 1.6 倍时罩住虫
static var _fx_tex := {}


static func sprite_meta(name: String) -> Dictionary:
	if _fx_meta.is_empty():
		var path := SPLASH_DIR + "fx.json"
		var m = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_fx_meta = m if m is Dictionary else {"_": {}}
	return _fx_meta.get("fx_" + name, _fx_meta.get(name, {}))


static func sprite_tex(name: String) -> Texture2D:
	if _fx_tex.has(name): return _fx_tex[name]
	var file := name if name.begins_with("seal_") or name.begins_with("cls_") else "fx_" + name
	var path := SPLASH_DIR + file + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path): tex = load(path)
	elif FileAccess.file_exists(path): tex = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))
	_fx_tex[name] = tex
	return tex


static func has_sprite(name: String) -> bool:
	return SPRITES.has(name) and sprite_tex(name if name != "final" else "final_neutral") != null


## 引草草叶图（fx_tease_grass，6 帧）每一帧草根在格子里的位置（以格子正中为原点、按格宽算）：从左边进来、偏下。
const GRASS_ROOT := [Vector2(-0.46, 0.22), Vector2(-0.44, 0.30), Vector2(-0.45, 0.30), Vector2(-0.45, 0.26), Vector2(-0.47, 0.22), Vector2(-0.47, 0.16)]
const GRASS_REACH := 0.85 ## 草叶从草根伸到草尖最长有多长（按格宽算）


## 画一个特效的出图序列帧；没图返回 false（调用方照旧用程序画）。
## 出图特效上要叠的字（图本身不带字，字走文本表；2026-11-15）：反击、开局锣“开打”、抽签抽出谁先派、被动名、换打法的新打法名。
func _sprite_words(e: Dictionary, u: float, s: float) -> void:
	var at: Vector2 = e.at
	var fade := 1.0 - u
	match e.name:
		"counter": _big_text(BattleText.ui("fx_counter"), at + Vector2(0, -s * 1.1), s * 0.5, Color("ffd34a"), u)
		"lots":
			if u > 0.45: _big_text(str(e.text), at + Vector2(0, -s * 1.15), s * 0.75, Color("ffe08a"), (u - 0.45) / 0.55)
		"passive":
			if not str(e.text).is_empty(): _text_at("「%s」" % e.text, at + Vector2(0, -s * 1.5), s * 0.36, Color(1, 0.97, 0.88, minf(1.0, fade * 2.5)))
		"switch":
			# 纸签翻过来以后写新打法（text，文本表里的打法名）
			if u > 0.6 and not str(e.text).is_empty(): _text_at(str(e.text), at + Vector2(0, -s * 1.3), s * 0.26, Color(0.24, 0.16, 0.1, minf(1.0, fade * 4.0)))
		"recall":
			# 收回的图形标记（不写字）照旧飘在上面
			if u > 0.4: _sign("recall", at + Vector2(0, -s * 1.2 - u * s * 0.4), s * 0.22, Color(1, 0.96, 0.85, fade * 2.0), 0.3)


func _draw_sprite(e: Dictionary, u: float, s: float, ci: CanvasItem = null) -> bool:
	if ci == null: ci = self
	if not SPRITES.has(e.name): return false
	var key: String = e.name
	if key == "final": key = FINAL_SPRITE.get(str(e.text), "final_neutral")
	var tex := sprite_tex(key)
	var meta := sprite_meta(key)
	if tex == null or meta.is_empty(): return false
	var cfg: Array = SPRITES[e.name]
	var fw := float(meta.size[0]); var fh := float(meta.size[1])
	var cell := float(meta.get("cell", 128))
	var frame := clampi(int(u * 6.0), 0, 5)
	var at: Vector2 = e.at
	match str(cfg[0]):
		"to": at = e.to
		"mid": at = (e.at + e.to) * 0.5
	if e.name in ["dizzy", "tired"]: at += Vector2(0, -s * 0.55) # 头顶上
	elif e.name == "switch": at += Vector2(0, -s * 1.3) # 纸签在虫的上方翻
	elif e.name == "dash": at -= e.dir * s * 0.6 # 扬尘在身后
	var rot := 0.0
	match str(cfg[2]):
		"dir": rot = e.dir.angle()
		"dir90": rot = e.dir.angle() + PI * 0.5
		"dir45": rot = e.dir.angle() + PI * 0.25
	var col := Color.WHITE
	if bool(cfg[3]) and e.color != Color.WHITE: col = (e.color as Color).lerp(Color.WHITE, 0.25)
	var k := s * float(cfg[1]) / cell / maxf(1.0, zoom_comp)
	var flip := 1.0
	if e.name == "tease_grass":
		# 引草（2026-11-16 主管：草叶画得太大、盖住两只虫）：草叶约 1.25 个虫身长（接入方给 body：虫在画面上的身长），
		# 从这只虫自己那一侧伸进来，草尖刚到虫的外沿撩几下，再抽回去；不压在虫身上。
		# 图里草从左往右伸，6 帧里草尖伸出去的长短不一样（第 2～5 帧最长，约 0.85 格宽），所以按每一帧的草根对位：
		# 草根留在虫外面，伸得最长时草尖刚到虫的外沿（腿伸出去的地方，约 0.65 个身长）。
		var side := -1.0 if int(e.get("actor", 0)) == 0 else 1.0 # 我方的草从左边伸进来，对方的从右边
		var reach := _out(clampf(u / 0.2, 0.0, 1.0)) * (1.0 - _out(clampf((u - 0.82) / 0.18, 0.0, 1.0)))
		var body := float(e.get("body", 0.0))
		if body <= 0.0: body = s * 0.9
		var cw := body * 1.25 / GRASS_REACH # 一格画出来多宽
		k = cw / fw
		flip = -side
		var root: Vector2 = e.at + Vector2(side * (body * 0.65 + GRASS_REACH * cw + (1.0 - reach) * body * 0.9), cw * 0.15)
		var r_in: Vector2 = GRASS_ROOT[frame]
		at = root - Vector2(r_in.x * cw * flip, r_in.y * cw)
		col.a = minf(1.0, u * 10.0) * minf(1.0, (1.0 - u) * 8.0)
	ci.draw_set_transform(at, rot, Vector2(k * flip, k))
	ci.draw_texture_rect_region(tex, Rect2(-fw * 0.5, -fh * 0.5, fw, fh), Rect2(frame * fw, 0, fw, fh), col)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	return true


func _draw_effect(e: Dictionary, u: float) -> void:
	var s: float = unit * e.k
	var at: Vector2 = e.at
	var to: Vector2 = e.to
	var dir: Vector2 = e.dir
	var c: Color = e.color
	var fade := 1.0 - u
	# 有出图的序列帧就画图（暴击的“会心”字、克制的“克制”字照旧另写）。
	if e.name in GROUND_SPRITES and ground != null and has_sprite(e.name): return # 贴地的出图特效在地面层画（_draw_ground）
	var drawn := _draw_sprite(e, u, s)
	if drawn: _sprite_words(e, u, s)
	if drawn and not e.name in ["crit", "super"]: return
	match e.name:
		"grip":
			# 夹住不放：两道月牙合拢后不松开，外面一圈紧箍一下一下收紧。
			var g_close := _out(minf(1.0, u / 0.3))
			var g_side := dir.orthogonal()
			for g_sg: float in [-1.0, 1.0]:
				var g_c: Vector2 = to + g_side * g_sg * s * lerpf(0.85, 0.28, g_close) - dir * s * 0.15
				var g_base := (g_side * -g_sg).angle()
				_blade(g_c, s * 0.5, g_base - 1.1, g_base + 1.1, s * 0.15 * fade, Color(c.lerp(Color("fff0c0"), 0.6), fade))
			if u > 0.3: _ring(to, s * (0.62 - 0.08 * absf(sin((u - 0.3) * TAU * 3.0))), s * 0.06, Color(1, 1, 1, 0.7 * fade))
		"lift":
			# 上挑：一道月牙从目标身下往上扬，上面几条上升线。
			var l_up := _out(minf(1.0, u / 0.5))
			_blade(to + Vector2(0, s * (0.5 - 1.3 * l_up)), s * 0.85, -PI * 0.85, -PI * 0.15, s * 0.24 * fade, Color(c.lerp(Color("fff0c0"), 0.5), fade))
			for l_k in 3:
				var l_x := (l_k - 1) * s * 0.4
				draw_line(to + Vector2(l_x, -s * 0.3 - s * 0.8 * l_up), to + Vector2(l_x, -s * 0.8 - s * 1.2 * l_up), Color(1, 1, 1, 0.8 * fade), s * 0.07, true)
		"shove":
			# 顶着推：一排人字纹贴着地面一道接一道往前推。
			var sh_n := dir.orthogonal()
			for sh_k in 4:
				var sh_d := fposmod(u * 1.6 - sh_k * 0.25, 1.0)
				var sh_p := at.lerp(to, 0.3) + dir * s * 1.3 * sh_d
				draw_polyline(PackedVector2Array([sh_p - sh_n * s * 0.45 - dir * s * 0.22, sh_p, sh_p + sh_n * s * 0.45 - dir * s * 0.22]), Color(1, 0.95, 0.8, (1.0 - sh_d) * fade), s * 0.11, true)
		"kick":
			# 后腿蹬：短促的一下，扇形蹬击线加半圈冲击弧。
			_burst(to - dir * s * 0.2, s * 0.15, s * (0.45 + 0.7 * _out(u)), 5, dir.angle() - 0.6, Color(1, 0.97, 0.85, fade), s * 0.13 * fade)
			draw_arc(to - dir * s * 0.2, s * (0.3 + 0.8 * _out(u)), dir.angle() - 1.0, dir.angle() + 1.0, 10, Color(c.lerp(Color.WHITE, 0.5), fade), s * 0.1 * fade, true)
		"dive":
			# 俯冲：一道尖锥从斜上方扎到目标，落地一圈压扁的冲击环。
			var d_from := to + Vector2(-s * 0.5, -s * 2.4)
			var d_tip := d_from.lerp(to, minf(1.0, u / 0.4))
			var d_n := (to - d_from).normalized().orthogonal()
			if u < 0.6 and d_tip.distance_to(d_from) > 2.0: draw_colored_polygon(PackedVector2Array([d_from + d_n * s * 0.22, d_tip, d_from - d_n * s * 0.22]), Color(c.lerp(Color.WHITE, 0.6), 0.75 * (1.0 - u / 0.6)))
			if u > 0.38:
				var d_u := (u - 0.38) / 0.62
				draw_set_transform(to, 0.0, Vector2(1.0, 0.5))
				draw_arc(Vector2.ZERO, s * (0.3 + 1.2 * _out(d_u)), 0, TAU, 32, Color(1, 0.95, 0.8, 1.0 - d_u), s * 0.12 * (1.0 - d_u), true)
				draw_set_transform_matrix(Transform2D.IDENTITY)
		"gale":
			# 暴风：三股旋风一边转一边卷向目标。
			for ga_k in 3:
				var ga_c := at.lerp(to, clampf(u * 1.3 - ga_k * 0.12, 0.0, 1.0))
				var ga_rot := u * 14.0 + ga_k * 2.1
				draw_arc(ga_c, s * (0.35 + 0.22 * ga_k), ga_rot, ga_rot + 4.2, 14, Color(c.lerp(Color.WHITE, 0.6), fade * (0.9 - 0.2 * ga_k)), s * 0.09, true)
				draw_arc(ga_c, s * (0.2 + 0.15 * ga_k), -ga_rot, -ga_rot + 3.0, 10, Color(1, 1, 1, fade * 0.5), s * 0.05, true)
		"flare":
			# 闪光：目标眼前炸开一颗十字星，一下就灭。
			draw_circle(to, s * (0.3 + 0.9 * _out(minf(1.0, u / 0.25))) * fade, Color(1, 1, 0.9, 0.5 * fade))
			_burst(to, 0.0, s * (0.7 + 1.5 * _out(u)), 4, PI * 0.25 + u * 0.4, Color(1, 1, 1, fade), s * 0.22 * fade)
			_burst(to, s * 0.2, s * (0.5 + 0.9 * _out(u)), 8, u * 0.8, Color(c.lerp(Color.WHITE, 0.7), fade * 0.8), s * 0.07 * fade)
		"sand":
			# 扬沙：一片扇形的沙尘泼向目标（沙粒是粒子）。
			var sa_n := (to - at).normalized().orthogonal()
			var sa_f := at.lerp(to, minf(1.0, u * 1.6))
			if sa_f.distance_to(at) > 2.0: draw_colored_polygon(PackedVector2Array([at, sa_f + sa_n * s * 0.7, sa_f - sa_n * s * 0.7]), Color(0.85, 0.75, 0.54, 0.28 * fade))
		"shell":
			# 缩壳、卷球、护肢：六块甲片从外往里合成一圈，合上时亮一下。
			var sl_k := _out(minf(1.0, u / 0.35))
			for sl_i in 6:
				_hex(at + Vector2.from_angle(TAU * sl_i / 6.0 + PI / 6.0) * s * lerpf(1.2, 0.62, sl_k), s * 0.26, Color(c.lerp(Color("f6e4b0"), 0.6), 0.85 * fade))
			_ring(at, s * lerpf(1.3, 0.78, sl_k), s * 0.06, Color(1, 1, 1, (0.9 if u > 0.3 and u < 0.5 else 0.4) * fade))
		"web":
			# 织网：脚下铺开一张八角的蛛网。
			var wb_k := _out(minf(1.0, u / 0.35))
			var wb_col := Color(1, 1, 1, 0.75 * minf(1.0, fade * 2.5))
			for wb_i in 8:
				draw_line(at, at + Vector2.from_angle(TAU * wb_i / 8.0) * s * 1.3 * wb_k, wb_col, s * 0.03, true)
			for wb_r in 3:
				var wb_pts := PackedVector2Array()
				for wb_i2 in 9: wb_pts.append(at + Vector2.from_angle(TAU * wb_i2 / 8.0) * s * 1.3 * wb_k * (wb_r + 1) / 3.0)
				draw_polyline(wb_pts, wb_col, s * 0.03, true)
		# 命中和暴击都不画实心圆，不压住虫身（主管 2026-11-11：暴击那一下特效太满，虫被挡住）：
		# 中间换成一圈细的白色冲击环往外扩；光线从虫身外侧开始画，虫身那一圈留空。
		"hit", "heavy":
			var big := 1.6 if e.name == "heavy" else 1.0
			_ring(at, s * (0.2 + 0.7 * _out(u)) * big, s * 0.08 * fade, Color(c.lerp(Color.WHITE, 0.5), fade))
			_burst(at, s * 0.45, s * (0.6 + 0.35 * _out(u)) * big, 6 if e.name == "hit" else 8, dir.angle(), Color(1, 0.98, 0.85, fade), s * 0.07 * fade)
			_ring(at, s * (0.25 + 0.8 * _out(minf(1.0, u * 1.6))), s * 0.03 * fade, Color(1, 1, 1, 0.9 * fade))
		"final":
			_finisher(at, s, u, fade, e.text, c, dir)
		"crit":
			var big2 := 1.0
			var rot := u * 0.6
			if not drawn:
				_burst(at, s * 0.75, s * (0.95 + 0.5 * _out(u)) * big2, 7, rot, Color(1, 0.93, 0.55, 0.85 * fade), s * 0.08 * fade)
				_ring(at, s * (0.6 + 1.0 * _out(u)) * big2, s * 0.07 * fade, Color(1, 0.85, 0.35, fade))
				_ring(at, s * (0.3 + 1.2 * _out(minf(1.0, u * 1.4))) * big2, s * 0.035 * fade, Color(1, 1, 1, fade))
			# “会心”缩小一半，放到虫子上方的空处（光线圈外面；太靠擂台上沿就放到下方），0.6 秒内淡出。
			# 不放擂台固定位置：暴击时镜头推近，擂台上沿会被推出画面。
			if e.name == "crit":
				var spot := at + Vector2(0, -s * 1.55)
				if bowl_radius > 0.0 and spot.y < bowl_center.y - bowl_radius * 0.92: spot = at + Vector2(0, s * 1.55)
				var alpha := 1.0 - clampf(float(e.age) / 0.6, 0.0, 1.0)
				if alpha > 0.0: _sign("crit", spot, s * 0.26 * (1.0 + 0.3 * maxf(0.0, 1.0 - float(e.age) / 0.1)), Color(Color("ffd34a"), alpha), 0.3)
		"block":
			var a0 := (-dir).angle()
			for k in 3:
				var r := s * (0.55 + 0.08 * k)
				draw_arc(at, r, a0 - 0.9, a0 + 0.9, 7, Color(0.85, 0.93, 1.0, fade * (1.0 - k * 0.25)), s * 0.07, true)
			_hex(at - dir * s * 0.55, s * 0.22 * (1.0 + 0.3 * u), Color(0.9, 0.96, 1.0, fade * 0.8))
		"super":
			if not drawn:
				_ring(at, s * (0.4 + 1.3 * _out(u)), s * 0.2 * fade, Color(c, fade))
				_ring(at, s * (0.2 + 0.9 * _out(u)), s * 0.1 * fade, Color(c.lightened(0.5), fade))
			_sign("edge", at + Vector2(s * 0.9, -s * 0.7), s * 0.3, c.lightened(0.15), u)
		"pinch":
			# 钳子合拢的弧光：两道月牙从两侧向目标合拢，合上时一闪。
			var close := _out(minf(1.0, u / 0.55))
			var side := dir.orthogonal()
			for sg: float in [-1.0, 1.0]:
				var center: Vector2 = to + side * sg * s * lerpf(0.9, 0.25, close) - dir * s * 0.2
				var base := (side * -sg).angle()
				_blade(center, s * 0.55, base - 1.1, base + 1.1, s * 0.16 * fade, Color(c.lerp(Color("fff0c0"), 0.6), fade))
			if u > 0.45 and u < 0.75:
				_burst(to, s * 0.1, s * 0.6, 6, dir.angle(), Color(1, 1, 1, 1.0 - (u - 0.45) / 0.3), s * 0.08)
		"butt":
			# 向上的冲击波：几道人字形冲击纹往前上方推出去。
			for k in 3:
				var d := clampf(u * 1.4 - k * 0.15, 0.0, 1.0)
				if d <= 0.0: continue
				var p := to - dir * s * 0.3 + dir * s * 1.2 * d + Vector2(0, -s * 0.9 * d)
				var w := s * (0.4 + 0.3 * k)
				var nrm := dir.orthogonal()
				draw_polyline(PackedVector2Array([p - nrm * w - dir * w * 0.5, p, p + nrm * w - dir * w * 0.5]), Color(1, 0.95, 0.8, (1.0 - d)), s * 0.12 * (1.0 - d * 0.5), true)
			draw_set_transform(to, 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, s * (0.3 + 0.9 * _out(u)), 0, TAU, 32, Color(0.95, 0.88, 0.7, fade), s * 0.1 * fade, true)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		"stab":
			# 直线刺光：从攻击方到目标的一道细长亮光，尖头一闪。
			var tip := at.lerp(to, minf(1.0, u / 0.35))
			var tail := at.lerp(to, maxf(0.0, (u - 0.25) / 0.6))
			var nrm2 := (to - at).normalized().orthogonal()
			if tip.distance_to(tail) > 2.0 and fade > 0.05: draw_colored_polygon(PackedVector2Array([tail + nrm2 * (s * 0.08 * fade + 1.0), tip, tail - nrm2 * (s * 0.08 * fade + 1.0)]), Color(1, 1, 0.92, fade))
			draw_line(tail, tip, Color(c.lerp(Color.WHITE, 0.7), fade), s * 0.06, true)
			if u > 0.3: _burst(to, s * 0.05, s * 0.45 * _out((u - 0.3) / 0.7), 4, (to - at).angle() + PI * 0.25, Color(1, 1, 1, fade), s * 0.07)
		"slash":
			# 弧形刀光：一道粗月牙横扫过目标。
			var sweep := _out(minf(1.0, u / 0.5))
			var a1 := dir.angle() + PI * 0.5
			_blade(to - dir * s * 0.4, s * 0.85, a1 - 1.4, a1 - 1.4 + 2.8 * sweep, s * 0.22 * fade, Color(c.lerp(Color("eaf6ff"), 0.7), fade))
			_blade(to - dir * s * 0.4, s * 0.7, a1 - 1.3, a1 - 1.3 + 2.6 * sweep, s * 0.08 * fade, Color(1, 1, 1, fade))
		"fan":
			# 风纹：几道弯曲的风线从攻击方吹向目标。
			var nrm3 := (to - at).normalized().orthogonal()
			for k in 4:
				var off := (k - 1.5) * s * 0.28
				var head := clampf(u * 1.5 - k * 0.08, 0.0, 1.0)
				var pts := PackedVector2Array()
				for j in 9:
					var f := head * j / 8.0
					var p2 := at.lerp(to, f) + nrm3 * (off + sin(f * 9.0 + k) * s * 0.12)
					pts.append(p2)
				if head > 0.05: draw_polyline(pts, Color(0.92, 0.98, 1.0, 0.75 * fade), s * 0.05, true)
		"splash":
			var col2 := c if c != Color.WHITE else FLUID
			draw_set_transform(at, 0.0, Vector2(1.0, 0.6))
			draw_arc(Vector2.ZERO, s * (0.2 + 0.6 * _out(u)), 0, TAU, 24, Color(col2.lightened(0.3), fade), s * 0.08 * fade, true)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		"silk":
			# 吐丝：丝线射向目标，然后一圈圈缠上去。
			var reach := minf(1.0, u / 0.3)
			for k in 3:
				var mid := at.lerp(to, 0.5) + (to - at).normalized().orthogonal() * s * (k - 1) * 0.25
				var end := at.lerp(to, reach)
				draw_polyline(_bezier(at, mid, end, 10), Color(0.96, 0.96, 0.92, 0.85 * fade), maxf(1.0, s * 0.025), true)
			if u > 0.3:
				var coil := (u - 0.3) / 0.7
				for k in 3:
					draw_set_transform(to + Vector2(0, (k - 1) * s * 0.18), 0.2 * k, Vector2(1.0, 0.35))
					draw_arc(Vector2.ZERO, s * 0.5, -PI * 0.5, -PI * 0.5 + TAU * minf(1.0, coil * 1.5 - k * 0.15), 24, Color(1, 1, 0.95, 0.8 * fade), maxf(1.0, s * 0.035), true)
					draw_set_transform_matrix(Transform2D.IDENTITY)
		"glow":
			# 发光：攻击方身上闪光圈，一道光射向目标。
			for k in 3:
				var d2 := clampf(u * 1.6 - k * 0.2, 0.0, 1.0)
				if d2 > 0.0: _ring(at, s * (0.3 + 1.2 * d2), s * 0.1 * (1.0 - d2), Color(1.0, 1.0, 0.7, 1.0 - d2))
			if u < 0.25: draw_circle(at, s * 0.5 * (1.0 - u / 0.25), Color(1, 1, 0.85, 0.9))
			var beam := minf(1.0, u / 0.3)
			draw_line(at, at.lerp(to, beam), Color(1, 1, 0.75, 0.6 * fade), s * 0.18 * fade, true)
			draw_line(at, at.lerp(to, beam), Color(1, 1, 1, fade), s * 0.06 * fade, true)
		"chirp":
			# 鸣叫：一圈圈声波弧从攻击方朝目标扩散。
			var a2 := (to - at).angle()
			for k in 4:
				var d3 := clampf(u * 1.5 - k * 0.15, 0.0, 1.0)
				if d3 <= 0.0 or d3 >= 1.0: continue
				draw_arc(at, s * 0.3 + at.distance_to(to) * d3, a2 - 0.6, a2 + 0.6, 16, Color(1.0, 0.95, 0.8, 1.0 - d3), s * 0.08, true)
		"poison":
			_ring(at, s * 0.6, s * 0.06, Color(0.65, 0.35, 0.85, 0.5 * fade))
		"buff", "debuff":
			var up: bool = e.name == "buff"
			var col3 := Color("ffd65a") if up else Color("7a8cff")
			draw_set_transform(at, 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, s * 0.75, 0, TAU, 32, Color(col3, 0.8 * fade), s * 0.1, true)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			for k in 4:
				var x := (k - 1.5) * s * 0.35
				var y := (-s * 0.2 - s * 0.9 * u) if up else (-s * 1.0 + s * 0.9 * u)
				_arrow(at + Vector2(x, y + (k % 2) * s * 0.2), s * 0.22, up, Color(col3, fade))
		"heal":
			draw_circle(at, s * (0.6 + 0.2 * sin(u * PI)), Color(0.55, 1.0, 0.55, 0.22 * fade))
			_ring(at, s * (0.4 + 0.5 * u), s * 0.06, Color(0.6, 1.0, 0.6, 0.6 * fade))
		"dash":
			# 速度线（残影由画面另画虫身）。
			var back := -dir
			var nrm4 := dir.orthogonal()
			for k in 5:
				var o := nrm4 * (k - 2) * s * 0.18
				var l := s * (0.6 + 0.3 * ((k * 7) % 3))
				var start := at + back * s * (0.4 + 0.3 * u) + o
				draw_line(start, start + back * l * fade, Color(1, 1, 1, 0.55 * fade), maxf(1.0, s * 0.04), true)
			if e.name == "fly":
				for sg2: float in [-1.0, 1.0]:
					draw_set_transform(at + nrm4 * sg2 * s * 0.4, dir.angle(), Vector2(1.0, 0.5))
					draw_arc(Vector2.ZERO, s * 0.35, 0, TAU, 20, Color(0.9, 0.97, 1.0, 0.35 * fade), s * 0.05, true)
					draw_set_transform_matrix(Transform2D.IDENTITY)
		"turn":
			draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
			draw_arc(Vector2.ZERO, s * (0.4 + 0.6 * _out(u)), 0, TAU, 32, Color(0.85, 0.75, 0.55, 0.6 * fade), s * 0.12 * fade, true)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		"dodge":
			# 空挥的风纹＋“闪”字。
			var nrm5 := dir.orthogonal()
			for k in 3:
				var c0 := at + nrm5 * (k - 1) * s * 0.25
				draw_arc(c0, s * 0.5, dir.angle() - 0.8 + u, dir.angle() + 0.2 + u, 10, Color(1, 1, 1, 0.7 * fade), s * 0.05, true)
			_sign("dodge", at + Vector2(0, -s * 0.9), s * 0.34, Color("bfe9ff"), u)
		"flip":
			_blade(at, s * 0.7, -PI * 0.9, -PI * 0.9 + PI * 1.6 * _out(u), s * 0.1 * fade, Color(1, 1, 1, 0.7 * fade))
		"dizzy":
			for k in 3:
				var a3 := float(e.age) * 4.0 + TAU * k / 3.0
				var p4 := at + Vector2(cos(a3) * s * 0.45, sin(a3) * s * 0.15)
				_star(p4, s * 0.12, Color(1.0, 0.92, 0.3, minf(1.0, (e.dur - e.age) / 0.3)))
		"rise":
			_arrow(at + Vector2(0, -s * (0.5 + 0.5 * u)), s * 0.25, true, Color(1, 1, 1, fade))
		"tease_flick":
			_grass(e, u, s)
		"tease_grass":
			_grass_blade(e, u, s)
		"sever":
			for k in 3:
				var a4 := dir.angle() + (k - 1) * 0.8
				var p5 := at + Vector2.from_angle(a4) * s * 0.45 # 从虫身外侧开始画，不压住虫（2026-11-11）
				var pts2 := PackedVector2Array([p5])
				for j in 4:
					p5 += Vector2.from_angle(a4 + (0.5 if j % 2 == 0 else -0.5)) * s * 0.15
					pts2.append(p5)
				draw_polyline(pts2, Color(1, 1, 1, fade), s * 0.03, true)
		"enter":
			# 上台：落地一圈尘土。
			draw_set_transform(at, 0.0, Vector2(1.0, 0.55))
			draw_arc(Vector2.ZERO, s * (0.3 + 0.9 * _out(u)), 0, TAU, 32, Color(0.85, 0.75, 0.55, 0.7 * fade), s * 0.1 * fade, true)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		"label":
			var y4 := -_label_rise(e) * _out(minf(1.0, u * 2.0))
			# 飘字最高只到顶上名牌的下沿（label_top，舞台坐标，画面每帧给），免得飘进名牌和录像字幕底下（用户 2026-11-12）。
			if at.y + y4 - _label_px(e) < label_top: y4 = label_top + _label_px(e) - at.y
			var la := minf(1.0, (1.0 - u) * 3.0) * minf(1.0, u * 12.0 + 0.2)
			_text_at(e.text, at + Vector2(0, y4), _label_px(e), Color(c, la))
			# 招名旁边的系别小图标（甲壳、刀刃、翅膀、毒滴），画在字的左边。
			if str(e.get("el", "")) in Icons.ELEMENT_ICON:
				var fs_l := _label_px(e)
				var half_w := (_font.get_string_size(str(e.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs_l)).x if _font != null else fs_l * str(e.text).length()) * 0.5
				var ic := at + Vector2(-half_w - fs_l * 0.62, y4)
				Icons.element_badge(self, ic, fs_l * 0.5, str(e.el), element_color(str(e.el)).darkened(0.25), la)


func _grass(e: Dictionary, u: float, s: float) -> void:
	# 引草：一根草茎从画面外伸进来，tease 撩动虫的头，tease_flick 往上一挑（翻身）。
	var root: Vector2 = e.at + Vector2(s * 2.6, s * 1.6)
	var tip: Vector2
	if e.name == "tease":
		var wig := sin(e.age * 11.0) * s * 0.25
		tip = e.at + Vector2(s * 0.15 + wig, -s * 0.35 + cos(e.age * 7.0) * s * 0.1)
	else:
		var flick := sin(minf(1.0, u * 1.8) * PI)
		tip = e.at + Vector2(-s * 0.2, s * 0.4 - flick * s * 0.9)
	var alpha := minf(1.0, (e.dur - e.age) / 0.25) * minf(1.0, e.age / 0.15)
	var mid := root.lerp(tip, 0.5) + Vector2(-s * 0.4, -s * 0.5)
	draw_polyline(_bezier(root, mid, tip, 12), Color(0.55, 0.62, 0.3, alpha), maxf(2.0, s * 0.06), true)
	for k in 6:
		var f := 0.78 + k * 0.04
		var p := _bez(root, mid, tip, f)
		var side := 1.0 if k % 2 == 0 else -1.0
		draw_line(p, p + Vector2(side * s * 0.12, -s * 0.12).rotated((tip - root).angle() * 0.3), Color(0.82, 0.78, 0.45, alpha), maxf(1.0, s * 0.03), true)


# ---------- 画图小工具 ----------

static func _out(u: float) -> float: return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 3.0)


func _ring(c: Vector2, r: float, w: float, col: Color) -> void:
	if w <= 0.2 or col.a <= 0.01: return
	draw_arc(c, r, 0, TAU, 40, col, w, true)


func _burst(c: Vector2, r0: float, r1: float, n: int, rot: float, col: Color, w: float) -> void:
	# 太细、太短的尖刺不画（退化三角形会让渲染器报三角化失败）。
	if col.a <= 0.01 or w < 0.8 or r1 < r0 + 1.0: return
	for k in n:
		var d := Vector2.from_angle(rot + TAU * k / n)
		var l := r1 * (1.0 if k % 2 == 0 else 0.65)
		var nrm := d.orthogonal() * w * 0.5
		draw_colored_polygon(PackedVector2Array([c + d * r0 + nrm, c + d * l, c + d * r0 - nrm]), col)


## 月牙形刀光：外沿半径 r，从 a0 扫到 a1，中间最粗 w，两头尖。
func _blade(c: Vector2, r: float, a0: float, a1: float, w: float, col: Color) -> void:
	if w <= 1.0 or col.a <= 0.01 or absf(a1 - a0) < 0.05: return
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for j in 17:
		var f := j / 16.0
		var a := lerpf(a0, a1, f)
		outer.append(c + Vector2.from_angle(a) * r)
		inner.append(c + Vector2.from_angle(a) * (r - w * (0.06 + 0.94 * sin(f * PI)))) # 两头留一点厚度，免得首尾点重合
	inner.reverse()
	outer.append_array(inner)
	draw_colored_polygon(outer, col)


## 手账风的朱红印：淡纸底、外框加细内框，中间字描一圈同色边加粗（像毛笔字），再错开一点印第二遍淡墨。h 是印面高。
func _seal(at: Vector2, text: String, h: float, rot: float, alpha: float) -> void:
	draw_seal(self, _font, at, text, h, rot, alpha)


## 印章画在任意画布上（开场对决画面、胜利画面也用）。
## 印章图形（2026-11-11 用户：画面里尽量不出现文字）：原来是带字的朱红印章“对决”“开打”“胜”，换成不带字的图形
## （battle_icons.gd 的 emblem）。kind：duel 对决、start 开打、win 胜。font 留着兼容旧调用，不用。
static func draw_seal(ci: CanvasItem, _font: Font, at: Vector2, kind: String, h: float, rot: float, alpha: float) -> void:
	if alpha <= 0.01 or h < 4.0: return
	Icons.emblem(ci, at, kind, h, rot, alpha)


## 终结特效（2026-11-11 用户要“最后击败的处决动画或特效”）：按攻击方的系各一种，比暴击大一圈，但同样只画细线、
## 虫身那一圈留空（从 0.8 个单位往外画），不画实心圆、不另加闪白。
##   甲：两圈六角甲纹往外扩，六道折线裂纹；刃：两道交叉的长刀光；翅：三道旋风弧；毒：一圈毒泡往外迸开；无系：八角星芒。
func _finisher(at: Vector2, s: float, u: float, fade: float, element: String, c: Color, dir: Vector2) -> void:
	var r0 := s * 0.8
	var col := Color(c.lerp(Color.WHITE, 0.25), fade)
	_ring(at, s * (0.9 + 1.7 * _out(u)), s * 0.05 * fade, Color(c, fade))
	_ring(at, s * (0.7 + 2.3 * _out(minf(1.0, u * 1.3))), s * 0.025 * fade, Color(1, 1, 1, 0.8 * fade))
	match element:
		"甲":
			for k in 2:
				var hr := s * (1.0 + 1.0 * _out(u) + k * 0.4)
				var pts := PackedVector2Array()
				for j in 7: pts.append(at + Vector2.from_angle(TAU * j / 6.0 + PI / 6.0 + k * 0.2) * hr)
				draw_polyline(pts, Color(col, fade * (1.0 - 0.4 * k)), s * 0.05 * fade, true)
			for j in 6:
				var a := TAU * j / 6.0 + 0.3
				var p := at + Vector2.from_angle(a) * r0
				var crack := PackedVector2Array([p])
				for m in 3:
					p += Vector2.from_angle(a + (0.35 if m % 2 == 0 else -0.35)) * s * 0.45 * _out(minf(1.0, u * 2.0))
					crack.append(p)
				draw_polyline(crack, Color(1, 0.95, 0.8, fade), s * 0.035 * fade, true)
		"刃":
			for sg: float in [-1.0, 1.0]:
				var d := dir.rotated(sg * 0.65)
				var reach := s * 2.6 * _out(minf(1.0, u * 2.2))
				for side: float in [-1.0, 1.0]:
					var a0 := at + d * side * r0
					draw_line(a0, a0 + d * side * reach, col, s * 0.07 * fade, true)
					draw_line(a0, a0 + d * side * reach * 0.9, Color(1, 1, 1, fade), s * 0.025 * fade, true)
		"翅":
			var spin := u * 4.0
			for k in 3:
				var a1 := spin + TAU * k / 3.0
				draw_arc(at, s * (1.0 + 1.2 * _out(u) + k * 0.12), a1, a1 + 2.2, 24, col, s * 0.05 * fade, true)
				draw_arc(at, s * (1.3 + 1.4 * _out(u) + k * 0.12), a1 + 0.6, a1 + 1.8, 16, Color(1, 1, 1, 0.8 * fade), s * 0.025 * fade, true)
		"毒":
			for k in 10:
				var bd := Vector2.from_angle(TAU * k / 10.0 + 0.2 * (k % 2))
				var bp := at + bd * s * (1.0 + (1.4 + 0.3 * (k % 3)) * _out(u))
				var br := s * (0.16 if k % 2 == 0 else 0.1) * (1.0 - 0.6 * u)
				draw_arc(bp, br, 0, TAU, 14, col, s * 0.03 * fade, true)
				draw_circle(bp + Vector2(-br * 0.3, -br * 0.3), br * 0.25, Color(1, 1, 1, 0.7 * fade))
		_:
			_burst(at, r0, s * (1.7 + 0.9 * _out(u)), 8, u * 0.4 + dir.angle(), Color(1, 0.95, 0.7, 0.85 * fade), s * 0.07 * fade)


func _hex(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 7: pts.append(c + Vector2.from_angle(TAU * k / 6.0 + PI / 6.0) * r)
	draw_polyline(pts, col, maxf(1.0, r * 0.18), true)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10: pts.append(c + Vector2.from_angle(-PI * 0.5 + PI * k / 5.0) * (r if k % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)


func _arrow(c: Vector2, s: float, up: bool, col: Color) -> void:
	var d := -1.0 if up else 1.0
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, d * s), c + Vector2(s * 0.7, 0), c + Vector2(s * 0.28, 0), c + Vector2(s * 0.28, -d * s * 0.8),
		c + Vector2(-s * 0.28, -d * s * 0.8), c + Vector2(-s * 0.28, 0), c + Vector2(-s * 0.7, 0)]), col)


## 引草撩拨（2026-11-16 用户：“用了引草之后，这虫的下面有一团火……好像这个虫着火了一样，换一个特效吧”）：
## 一束草从这只虫自己那一侧的画面外伸进来，草尖在虫头上来回撩几下再抽走。美术在画 fx_tease_grass（6 帧），图到了由 SPRITES 接上；
## 这里是图到之前的顶替：拿现有的草叶图 fx_tease 的一帧，程序挪动、摆动。连草叶图也没有时退回程序画的草茎。
func _grass_blade(e: Dictionary, u: float, s: float) -> void:
	var tex := sprite_tex("tease")
	if tex == null:
		_grass(e, u, s)
		return
	var side := -1.0 if int(e.get("actor", 0)) == 0 else 1.0 # 我方的草从左边伸进来，对方的从右边
	var reach := _out(clampf(u / 0.22, 0.0, 1.0)) * (1.0 - _out(clampf((u - 0.8) / 0.2, 0.0, 1.0)))
	var tip: Vector2 = e.at + Vector2(side * s * 0.4, -s * 0.2)
	var root := tip + Vector2(side * s * (2.9 + (1.0 - reach) * 3.6), s * 1.1) # 根在自己那一侧三个身长外，没伸到时更远
	var length := maxf(1.0, root.distance_to(tip))
	var sway := sin(float(e.age) * 13.0) * 0.14 * reach
	var cell := float(tex.get_height())
	var alpha := minf(1.0, u * 8.0) * minf(1.0, (1.0 - u) * 6.0)
	draw_set_transform(root, (tip - root).angle() + PI * 0.5 + sway, Vector2.ONE) # 图里草朝上：根在下、叶尖在上
	draw_texture_rect_region(tex, Rect2(-length * 0.2, -length * 1.28, length * 0.4, length * 1.28), Rect2(0, 0, cell, cell), Color(1, 1, 1, alpha))
	draw_set_transform_matrix(Transform2D.IDENTITY)


static func _bez(a: Vector2, m: Vector2, b: Vector2, f: float) -> Vector2:
	return a.lerp(m, f).lerp(m.lerp(b, f), f)


static func _bezier(a: Vector2, m: Vector2, b: Vector2, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for j in n + 1: pts.append(_bez(a, m, b, float(j) / n))
	return pts


## 大字：先放大弹出再落定，最后淡出；描深色边，在任何背景上都看得清。
func _big_text(text: String, at: Vector2, size: float, col: Color, u: float) -> void:
	var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - u / 0.15)
	var alpha := minf(1.0, (1.0 - u) / 0.25)
	_text_at(text, at, size * pop / maxf(1.0, view_zoom), Color(col, alpha)) # 屏幕上大小不变，不跟镜头拉近放大


## 不带字的小符号（2026-11-11 用户：画面里不出现文字；原来是“会心”“克制”“闪”“反击”“收回”几个大字）：
##   crit 会心：四角星芒；edge 克制：两个向上的尖角（占上风）；dodge 闪：两道错开的弧；counter 反击：一个折回的箭头；recall 收回：向上的箭头。
## r 是符号的半径（舞台坐标，这里除过镜头倍数，屏幕上大小不变）；u 是 0～1 的进度（开头弹一下、结尾淡出）。
func _sign(kind: String, at: Vector2, r: float, col: Color, u: float) -> void:
	var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - u / 0.15)
	var k := Color(col, col.a * minf(1.0, (1.0 - u) / 0.25))
	var ink := Color(0.18, 0.11, 0.06, k.a)
	r = r * pop / maxf(1.0, view_zoom)
	# 出好的图标（自带颜色和描边）：有图画图，没图才画下面的程序图形。
	var art := Icons.texture("sign_" + kind)
	if art != null:
		draw_texture_rect(art, Rect2(at - Vector2(r, r) * 1.25, Vector2(r, r) * 2.5), false, Color(1, 1, 1, k.a))
		return
	var shape := func(pts: Array, c: Vector2, fill: Color) -> void:
		var out := PackedVector2Array()
		for p in pts: out.append(c + (p as Vector2) * r)
		draw_colored_polygon(out, fill)
	match kind:
		"crit":
			var star := [Vector2(0, -1), Vector2(0.22, -0.22), Vector2(1, 0), Vector2(0.22, 0.22), Vector2(0, 1), Vector2(-0.22, 0.22), Vector2(-1, 0), Vector2(-0.22, -0.22)]
			shape.call(star.map(func(p): return p * 1.18), at, ink); shape.call(star, at, k)
		"edge":
			for dy in [0.5, -0.35]:
				var chev := [Vector2(-0.8, dy + 0.35), Vector2(0, dy - 0.45), Vector2(0.8, dy + 0.35), Vector2(0.8, dy + 0.75), Vector2(0, dy), Vector2(-0.8, dy + 0.75)]
				shape.call(chev, at, k)
		"dodge":
			draw_arc(at + Vector2(-0.25, 0) * r, r * 0.8, deg_to_rad(110), deg_to_rad(250), 12, k, maxf(2.0, r * 0.26))
			draw_arc(at + Vector2(0.35, 0) * r, r * 0.8, deg_to_rad(110), deg_to_rad(250), 12, Color(k, k.a * 0.6), maxf(2.0, r * 0.2))
		"counter":
			draw_arc(at, r * 0.7, deg_to_rad(-200), deg_to_rad(40), 14, k, maxf(2.0, r * 0.26))
			shape.call([Vector2(0.25, 0.25), Vector2(0.95, 0.35), Vector2(0.6, 0.95)], at, k)
		"recall":
			shape.call([Vector2(0, -1), Vector2(0.8, 0), Vector2(0.3, 0), Vector2(0.3, 1), Vector2(-0.3, 1), Vector2(-0.3, 0), Vector2(-0.8, 0)], at, k)


func _text_at(text: String, at: Vector2, size: float, col: Color) -> void:
	if _font == null or text.is_empty() or col.a <= 0.01: return
	var fs := maxi(8, int(size))
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at + Vector2(-w * 0.5, fs * 0.35)
	draw_string_outline(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs / 6.0)), Color(0.18, 0.11, 0.06, col.a))
	draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
