extends Control
## 斗虫全屏近景（2026-11-09 用户确认的《斗虫场景与特效》，用户 11-08 说斗虫界面要重做）：
## 场地背景和斗盆（battle_venue）、两只部件骨架虫（insect_rig + rig_moves）、程序特效和音效（battle_fx）、
## 关键时刻慢放推近（battle_camera）、打完回放最精彩的一下（battle_replay）、手账风格的信息、片山文解说和榊怜司战报。
## 用法和 activity_canvas 的斗虫部分一样：set_content_visuals({names, rigs})，每帧 present("battle", 快照, 暂停, 事件)。
## 只管表现：不改对战状态、不结算。慢放和定格时接入方按 sim_scale() 放慢对战推进；引草、收虫、倍速、跳过只发信号。
## 接口说明见 docs/systems/斗虫画面.md。

## 按钮只发信号，规则都在斗虫流程（runtime/game_session.gd 的 match_*）里。
signal grass_pressed(kind: String) ## 引草：rally 开打前提斗志、flip 翻身、rest 回气
signal switch_pressed(style: String) ## 换打法（每一对开打后一次）
signal recall_pressed ## 收虫（这一对算输、不再受伤）
signal speed_pressed
signal skip_pressed
signal dispatch_pressed(insect_id: String, style: String) ## 派一只上台，style 是暗中选的打法（空为不选）
signal concede_pressed ## 认输（整场算输）
signal continue_pressed ## 战报看完点“继续”
signal finished ## 回放和战报都放完了
signal coach_started ## 第一次斗虫的短教程开始了（接入方记进存档：只出一次）

const Fx = preload("res://ui/battle/battle_fx.gd")
const RigMoves = preload("res://ui/battle/rig_moves.gd")
const STANDOFF := 2.4 ## 两只虫隔多近算对峙（出手距离的倍数）
const Venue = preload("res://ui/battle/battle_venue.gd")
const Camera = preload("res://ui/battle/battle_camera.gd")
const Replay = preload("res://ui/battle/battle_replay.gd")
const Commentary = preload("res://ui/battle/battle_commentary.gd")
const BattleLog = preload("res://ui/battle/battle_log.gd")
const InsectRig = preload("res://ui/components/insect_rig.gd")
const Tactics = preload("res://core/battle_tactics.gd")
const Motion = preload("res://ui/components/insect_motion.gd")
const Fit = preload("res://ui/components/insect_fit.gd") ## 按整只外框定大小
const Badges = preload("res://ui/components/insect_badges.gd") ## 体型图标和标记图标
const UiSkin = preload("res://ui/components/ui_skin.gd") ## 通用界面组件（玩家体验会话 2026-11-12）：按钮四态、底板
const UiMotion = preload("res://ui/components/ui_motion.gd") ## 通用界面动画：悬停放大扫光、按下回弹
const Icons = preload("res://ui/battle/battle_icons.gd") ## 不带字的图形（体力、精力、系别、等级、快进、跳过）
const BattleSkills = preload("res://runtime/battle_skills.gd") ## 招牌招和它的出图特效（只读这两张表）
const BattleText = preload("res://ui/battle/battle_text.gd")
const Card = preload("res://ui/battle/battle_card.gd") ## 派虫画面的虫卡
const Lots = preload("res://ui/battle/battle_lots.gd") ## 开局抽签定先后手的小演出
const Coach = preload("res://ui/battle/battle_coach.gd") ## 第一次斗虫的短教程（按钮旁边贴便签）
const Plate = preload("res://ui/battle/battle_plate.gd") ## 打斗时上方两只虫的状态栏（头像、体力条、精力条、状态图标） ## 必须写的字（虫名、招名、提示条、按钮）走文本表
const GRASS_FX := {"rally": "spirit", "flip": "right", "rest": "energy"}
const BUTTON_KEYS := ["grass", "switch", "recall", "speed", "skip", "concede", "fight", "send", "continue"]
## 按钮左边贴的不带字的小图标（字照旧走文本表）；倍速、跳过是整个图标按钮，见 _draw_icon_button。
const BUTTON_ICON := {"grass": "btn_grass", "switch": "btn_switch", "recall": "btn_recall", "concede": "btn_concede", "fight": "btn_fight", "send": "btn_next", "continue": "btn_next"}
const CALLOUT_TIME := 1.6
const STEP := 0.01 ## 和 core/battle_arena.gd 的 STEP 一致：快照 ticks × STEP 是对局时间
const DEFAULT_RIG := "res://assets/minigames/battle/rigs/stag_beetle_rig.json"
const RIG_FRONT := 190.0
const DASH_SPEED := 2.4 ## 每秒走多少攻击距离算快速移动（拖残影、扬尘）
const TURN_RATE := 5.0 ## 每秒转多少弧度算急转身
const TIRED := 0.2 ## 精力低于这个比例算累了
const REPLAY_SPEED := 0.45
const PORTRAITS := {"片山文": "res://assets/characters/katayama_fumi/portrait_happy.png", "榊怜司": "res://assets/characters/sakaki_reiji/portrait_normal.png"}
const PAPER := Color("f3ead1")
const INK := Color("3c2a1c")
const HP := Color("c8463a")
const ENERGY := Color("9fbf3a")

var venue_kind := "hall"
var ground := "plaza"
## 设置里的“震屏”“减少闪烁”（2026-11-11 接上，原来斗虫画面不听）：农场接入时按设置给，切设置时也会改。
var shake_scale := 1.0
var flash_scale := 1.0 ## 减少闪烁时 0.15：全屏闪白换成很淡的暖色
## 打击感新做法（2026-11-11 试做，用户看新旧对比视频再定，默认旧的）：冲击量震屏、轻中重三档、受击挤压回弹、出重招前后缩蓄力、
## 位移都用缓动、停顿按真实时间。详见 battle_fx.gd 的 TIERS 和《斗虫场景与特效》第四节。
const FEEL_NEW_DEFAULT := true ## 用户 2026-11-11 定用新版打击感；旧做法留着做开关
var feel_new := FEEL_NEW_DEFAULT
const SQUASH := Vector2(1.22, 0.82) ## 受击那一下：横向拉宽、纵向压扁（2026-11-11 从 1.15×0.88、0.18 秒加深加长，原来一闪就过看不出）
const SQUASH_TIME := 0.24
const WIND_PULL := Vector2(0.18, 0.09) ## 出招前往后缩几个身长：重招、其余（2026-11-11 从 0.14、0.07 加大）
const KNOCK_BACK := 0.1 ## 被打退多少个特效单位（2026-11-11 从 0.075 加大）
var _squash := {} ## 序号 → {age, k}
var arena_radius := 12.0 ## 和 Config.arena() 一致：半径 12、攻击距离 3.5（接入时照旧由接入方赋值）
var melee_range := 3.5
var time_scale := 1.0 ## 倍速
## 两只同一刻倒下（双倒）时算哪边赢（0 左、1 右，-1 不管，照先后认）：开瓮回放由农场给开瓮记下的胜者，
## 那只撑着站起来亮相，免得画面上两只都倒、和开瓮的结果对不上（2026-11-12）。
var draw_winner := -1
var _wing_players := {} ## 序号 → 飞猎类飞着时的翅膀嗡声（循环，单独一台播放器）
var gore := true
var sound_enabled := true
var state: Dictionary = {}
var paused := false
var content_visuals: Dictionary = {}
var names := ["", ""]
var nicks := ["", ""] ## 玩家给虫取的名字（2026-11-16，没取是空的）：接入方放在 content_visuals 的 nicks、派虫信息的 nick 里
var roster := {"mine": [], "theirs_left": -1} ## 派虫信息：自己这边每只的名字和伤情，对方只给还剩几只
var phase := "fight" ## dispatch 派虫、prefight 开打前、fight 打斗、ending 最后一击后、replay 回放、report 战报
var match_mode := false ## 对战流程（2026-11-10 接入）：引草、换打法、收虫、认输都在画面里操作
## 这一场开打时出第一次斗虫的短教程（battle_coach.gd）：接入方按“这个存档看过没有”给；出过一次就放下。
var coach_pending := false
var coach: Coach
var speed_level := 1 ## 倍速按钮上显示的档（time_scale 是实际倍率）
var skipping := false ## 跳过：不放特效、不慢放，只记录
var continue_label := "" ## 空着就是文本表的“继续”
var ui_font_scale := 1.0 ## 无障碍界面字号缩放（由 farm 传入）
var color_mode := "normal" ## 无障碍色弱模式（由 farm 传入）
var my_styles: Array = [] ## 我方台上这只练过的打法 [{id, name, level}]
var dispatch_info: Dictionary = {}
var pair_report: Dictionary = {} ## 会话给的这一对的战后小结（core/battle_insight.gd）
var report_extra: Array = [] ## 战报最上面加的几句（这一对谁留台、整场结果）

var venue: Venue
var stage: Node2D
var debris: Node2D ## 打断飞出去的部件
var fx: Fx
var hud: Node2D
var camera := Camera.new()
var replay := Replay.new()
var battle_log := BattleLog.new()
var talk: Commentary
var rigs := {} ## 序号 → 骨架
var ghosts := {} ## 序号 → [残影骨架]
var _trail := {} ## 序号 → [{pos, rot, scale, action, t}]
var _trail_until := {} ## 序号 → 残影显示到哪个时刻
var _act := {} ## 序号 → {action, age, len}
var _gait := {} ## 序号 → 步态走到哪了（跟着实际走过的路和转过的角度推进，不是按时间）
var _wind := {} ## 序号 → 这一帧正在摆哪个招的前摇（打中事件到了从发力那一拍接着播）
var _stand := {} ## 序号 → 对峙了多久（秒）
var _hurt := {}
var _flip_age := {}
var _prev := {}
var _cool := {}
var _energy_max := [0.0, 0.0]
var _anim := 0.0
var _clock := 0.0
var _real := 0.0
var _gong := false
var _winner := -1
var _end_age := 0.0
var _posed := false
var _clip: Dictionary = {}
var _replay_i := 0
var _replay_t := 0.0
var _final_state: Dictionary = {}
var _bubble := {} ## {who, text, age}
var _report: Array[String] = []
var _report_who := ""
var _font: Font
var _portraits := {}
var _buttons := {}
var _pick := "" ## 派虫时选中的虫
var _pick_style := "" ## 派虫时暗中选的打法
var _pre_shown := 0 ## 开打前已经放过的我方提斗志（核心在第一步才报这个事件，不重复放）
var _switch_open := false
var _switch_pick := -1 ## 打法卡那一排里，键盘、手柄停在第几张（-1 是没停）
var _switch_t := 0.0 ## 那一排展开了多久（滑出来的动画）
var _switch_dim: Node2D ## 那一排展开、对局照走时压的一层很淡的暗底
var _callouts: Array = []
var _withdrawn := -1
var _fight_age := 0.0
## 试探期的周旋（2026-11-16 用户：“我怎么感觉开打之后，一开始这两只虫动的都比较慢呀，后面才变快了”）。
## 规则里开头 probe_seconds 秒是试探期：出手间隔长、伤害打折（11-12 为了拉长对局定的，不改）。两只虫在两次出手之间大段时间站着，看着像发呆。
## 只改表现：试探期里没在出招、没挨打、没翻倒的虫，在核心给的位置上叠一点画面上的动作——往一侧绕半步、试探着前扑又撤回、撑高身子威吓，
## 一个接一个轮着做。不动核心的位置、出手和结算；核心一出招，这点偏移很快收回去。花样的顺序是固定的，不用随机数，回放、录像每次一样。
var probe_seconds := 25.0 ## 试探期多长（接入方按场地参数 pace_open_for 给）
const PROBE_MOVES := [["side", 0.95], ["lunge", 0.55], ["threat", 0.85], ["side", 0.9], ["lunge", 0.5], ["side", 1.0], ["threat", 0.8]]
const PROBE_LUNGE := 0.42 ## 试探性前扑扑出去几个身长
const PROBE_SIDE := 0.36 ## 往一侧绕出去几个身长
var _feints := {} ## 序号 → {kind, t, len, wait, n, dir, w}
var _dyn: Array = [] ## 派虫卡片、打法签、换打法签这些临时按钮
var _stage_rigs := {} ## 派虫时台上的虫（序号 → 骨架）
var _stage_ids := ["", ""]
var _button_sig := ""
## 开场对决画面（用户 2026-11-11 重做：“开场动画要做成两只虫子分别在屏幕两边做出一个动作，然后中间用一个闪电……把它分开，
## 两边颜色不一样，对决的感觉”）：开打前先放全屏对决画面（battle_cutscene.gd，约 2.6 秒），期间对局不走（sim_scale 为 0）；
## 放完直接开打的盖“开打”章、锣响开打；对战流程的开打前放完停在擂台上，点“开打”再盖章。按任意键、点一下跳过。
## 胜利画面（同日用户：“结束胜利的时候也要单独做一个画面”）：最后一击后 VICTORY_AT 秒放全屏胜利画面，放完再回放、出战报。
const Cutscene = preload("res://ui/battle/battle_cutscene.gd")
const VICTORY_AT := 2.0
var cutscene: Cutscene
var _intro_t := -1.0 ## 开场对决画面放了几秒；小于 0 是没有或已经放完
var _intro_fight := true ## 放完马上开打（对战流程的开打前放完停住，等点“开打”）
var _held: Array = [] ## 开场第一帧就报出来的事件，开场放完再放
var _victory_shown := false
## 斗虫曲（2026-11-11）：music_tier 由接入方给（final 大会决赛、boss 远古虫或强敌）。曲子不随血量变化（2026-11-19 起）。
## 红血警报：任一方体力低于 Plate.LOW_AT 响警报，回到 LOW_AT + ALARM_RELEASE 以上才停；只记这一对虫的状态。
const ALARM_RELEASE := 0.04
var music_tier := ""
var _alarm := false
## 最后一击（2026-11-11 用户要“最后击败的处决动画”）：快打完时（挨打一方体力不到 BRINK）对方一蓄力就慢放推近；
## 打中时按攻击方的系放终结特效（Fx._finisher），停顿后输的一方被顶开、翻倒、蹬几下不动，赢的亮相、头上盖“胜”。
const BRINK := 0.2
const KNOCK_OFF := 0.9 ## 输的一方被顶开多远（特效单位），碰到打斗区边就停
var _knock := {} ## 序号 → 被顶开的方向
## 看得清（2026-11-11 用户看第三版录像：小虫看不清；主管定）：镜头跟着两只虫的中点、按距离拉近拉远（battle_camera.follow），
## 两只脚下各一圈淡色光圈（我方暖色、对方冷色），在屏幕上体长不到画面高度十二分之一的再加一圈白色细描边。
const RING_COLORS := [Color("fff3a6"), Color("7fd6ff")] ## 我方淡黄、对方淡青（各种擂台底色上都要看得出来，外面再压一道很淡的深色线）
const HALO_BELOW := 1.0 / 12.0 ## 屏幕上体长小于画面高度的这个比例就描边
const HALO_COPIES := 8
const VIEW_PAD := Vector4(36.0, 138.0, 36.0, 28.0) ## 跟拍时两只虫要留在这圈里面：左、上（名牌下面）、右、下
var rings: Node2D
var _base_scale := {} ## 序号 → 这一帧骨架的基本缩放（不算腾跃、受击挤压）
var _halo := {} ## 序号 → [描边用的白色骨架副本]
var aura: Node2D ## 虫身上的状态小粒子（加强化往上飘的光点、中毒冒的泡、减益往下滴），在虫子上面
var _alt := {} ## 序号 → 飞起来的高度（0 在地上、1 飞在空中）：俯冲出手时很快落下，打完慢慢升回去
var _drop := {} ## 序号 → 影子这一帧往屏幕下方落了多少（舞台像素，含上下浮动）
var _status_mat := {} ## 序号 → 虫身上状态用的材质（光泽扫过、发暗）
var _status_look := {} ## 序号 → 这一帧身上有哪些状态（_status_of 的结果，加上 tired）
var _status_state := {} ## 序号 → {t 上一帧的 _anim, poison 中毒累计到第几秒, jolt 毒伤那一抖还剩几秒, sink 累了下沉到几成}
var _status_marks := {} ## 序号 → [这一帧摆在虫身上、脚下的序列帧]（_status_marks_of）
var _under: Node2D ## 虫子脚下那一层的状态图（减速的拖痕、护壳的壳圈、粘住的网），第一次用到时建
var _glow := {} ## 序号 → [加强化时外圈发光用的骨架副本]；"shell序号" → [护壳描边用的骨架副本]
static var _glow_shader: Shader
static var _status_shader: Shader
const GLOW_COPIES := 8
const GLOW_LIFT := 0.25 ## 强化那圈光的颜色往白里提多少
const FLY_SCALE := 0.25 ## 飞在空中时虫身放大多少
const FLY_SHADOW := 0.85 ## 飞在空中时影子往屏幕下方落多远（按这一档虫身长）
const BUFF_COLORS := {"攻击": Color("ff7a3c"), "防御": Color("ffc93a"), "速度": Color("5fd0ff"), "敏捷": Color("7fdc5a"), "耐久": Color("ff9ccc"), "血量": Color("ff6070"), "斗志": Color("ffe98a"), "绝地": Color("ff4a3a")}
const STATUS_ATTRS := ["血量", "攻击", "防御", "耐久", "速度", "敏捷"]
## 虫身上的状态材质：光泽带从左上往右下扫过（sheen 是光带的位置，-1～1 扫过整只，离开这个范围就看不见）；tint_k 是发暗的程度；
## wash 是盖上去的一层颜色（透明度是盖多少）——深色的甲虫光乘暗看不出变色，中毒的紫、减速的蓝灰靠这一层。
const STATUS_SHADER := """shader_type canvas_item;
uniform float sheen = -9.0;
uniform vec4 sheen_color : source_color = vec4(1.0, 0.96, 0.8, 1.0);
uniform vec2 center = vec2(0.0);
uniform float radius = 60.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tint_k = 0.0;
uniform vec4 wash : source_color = vec4(0.0);
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	c.rgb = mix(c.rgb, c.rgb * tint.rgb, tint_k);
	c.rgb = mix(c.rgb, wash.rgb, wash.a);
	float u = dot(world - center, vec2(0.7071, 0.7071)) / radius;
	float band = 1.0 - smoothstep(0.0, 0.2, abs(u - sheen));
	c.rgb = mix(c.rgb, sheen_color.rgb, band * 0.65);
	COLOR = c;
}"""
var _rig_src := {} ## 序号 → [骨架路径, 虫名]（描边副本照它再建）
static var _halo_material: ShaderMaterial
var _callout_seen := {} ## 这一对里出过的提示（同一种只出一次）
var _rival_style_told := false


func _ready() -> void:
	_font = UiSkin.packed_font()
	clip_contents = true
	stage = Node2D.new(); add_child(stage)
	venue = Venue.new(); stage.add_child(venue)
	# 打断的部件躺在盆底：在场地上面、虫子下面。
	debris = Node2D.new(); debris.name = "debris"; debris.z_index = 5; stage.add_child(debris)
	# 虫子这层整体抬高：骨架里腿、后翅、腹部的层级是负的（压在身子下面），不抬高就落到场地背景底下被盖住（2026-11-10 对打录像里没脚就是这个）。
	var actors_layer := Node2D.new(); actors_layer.name = "actors"; actors_layer.z_index = 10; stage.add_child(actors_layer)
	# 脚下的光圈：在水渍、断块上面，虫子下面。
	rings = Node2D.new(); rings.name = "rings"; rings.z_index = 6; stage.add_child(rings)
	rings.draw.connect(_draw_rings)
	fx = Fx.new(); fx.z_index = 20; stage.add_child(fx)
	aura = Node2D.new(); aura.name = "aura"; aura.z_index = 15; stage.add_child(aura)
	aura.draw.connect(_draw_aura)
	# 地上的体液水渍：在场地上面、断块和虫子下面（2026-11-11 换成出图的序列帧后，溅完留下的一摊不再盖在虫身上）。
	var stains := Node2D.new(); stains.name = "stains"; stains.z_index = 4; stage.add_child(stains)
	fx.ground = stains
	hud = Node2D.new(); hud.z_index = 40; add_child(hud)
	hud.draw.connect(_draw_hud)
	# 开场对决画面、胜利画面：全屏盖在擂台、名牌和按钮上面。
	cutscene = Cutscene.new(); cutscene.z_index = 100; add_child(cutscene)
	cutscene.done.connect(_on_cutscene_done)
	# 开局抽签的小演出：盖在派虫画面上面。
	lots = Lots.new(); lots.z_index = 90; lots.visible = false; add_child(lots)
	lots.done.connect(_on_lots_done)
	# 第一次斗虫的短教程：盖在擂台、名牌、按钮上面，对决画面、胜利画面下面。
	coach = Coach.new(); coach.z_index = 95; coach.visible = false; add_child(coach)
	_switch_dim = Node2D.new(); _switch_dim.z_index = 45; add_child(_switch_dim)
	_switch_dim.draw.connect(_draw_switch_dim)
	for key in BUTTON_KEYS: _buttons[key] = _make_button("", _on_button.bind(key))
	for key in ["speed", "skip"]: _buttons[key].draw.connect(_draw_icon_button.bind(key))
	for key in BUTTON_ICON:
		var art := Icons.texture(str(BUTTON_ICON[key]))
		if art != null:
			_buttons[key].icon = art; _buttons[key].expand_icon = true
			_buttons[key].add_theme_constant_override("icon_max_width", 26)
	_refresh_buttons()
	_layout()


func _make_button(text: String, callback: Callable, font_size: int = 18) -> Button:
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.text = text; add_child(b)
	b.set_meta("base_font_size", font_size)
	b.add_theme_font_override("font", _font); b.add_theme_font_size_override("font_size", roundi(font_size * ui_font_scale))
	# 按钮四态用通用界面组件的铜钉按钮（旅行手账风），悬停、按下的动画也用通用的；缺图时才用下面程序画的纸片。
	var skinned := 0
	for st in ["normal", "hover", "pressed", "disabled"]:
		var skin = UiSkin.hi("ur_button" if st == "normal" else "ur_button_" + st)
		if skin != null:
			b.add_theme_stylebox_override(st, skin); skinned += 1
			continue
		var box := StyleBoxFlat.new()
		box.bg_color = PAPER.darkened(0.08 if st == "hover" else (0.16 if st == "pressed" else 0.0))
		if st == "disabled": box.bg_color = PAPER.darkened(0.3)
		box.border_color = INK; box.set_border_width_all(2); box.set_corner_radius_all(3)
		box.shadow_color = Color(0, 0, 0, 0.25); box.shadow_size = 3; box.shadow_offset = Vector2(2, 3)
		box.content_margin_left = 14; box.content_margin_right = 14; box.content_margin_top = 6; box.content_margin_bottom = 6
		b.add_theme_stylebox_override(st, box)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, INK)
	b.add_theme_color_override("font_disabled_color", INK.lightened(0.45))
	if skinned == 4: UiMotion.lively(b)
	b.pressed.connect(callback)
	return b


## 倍速、跳过按钮上的图形（不写字）：快进是两个三角，跳过是一个三角加一道竖线。
func _draw_icon_button(key: String) -> void:
	var b: Button = _buttons[key]
	var c := Vector2(24.0 if key == "speed" else b.size.x * 0.5, b.size.y * 0.5)
	if key == "speed": Icons.fast_forward(b, c, 9.0)
	else: Icons.skip(b, c, 9.0)


## 场地：venue 是 hall/spar/festival/trial/practice，村民切磋时 ground 是当时所在地点的地面。
func set_venue(kind: String, ground_kind: String = "") -> void:
	venue_kind = kind; ground = ground_kind
	talk = Commentary.new(kind, hash(kind + ground))
	if is_inside_tree(): _layout()


func set_content_visuals(visuals: Dictionary) -> void:
	content_visuals = visuals.duplicate(true)
	for i in rigs: rigs[i].queue_free()
	for i in ghosts:
		for g in ghosts[i]: g.queue_free()
	for i in _halo:
		for h in _halo[i]: h.queue_free()
	for i in _glow:
		for g in _glow[i]: g.queue_free()
	for i in _faces: _faces[i].vp.queue_free()
	_faces.clear()
	rigs.clear(); ghosts.clear(); _halo.clear(); _glow.clear(); _status_mat.clear(); _rig_src.clear()


## 每帧由接入方调用。events 是核心这一帧放出的事件。
func present(activity: String, snapshot: Dictionary, is_paused: bool, events: Array = []) -> void:
	if activity != "battle" or snapshot.is_empty(): return
	paused = is_paused
	if phase in ["dispatch", "replay", "report"]: return
	var first := state.is_empty()
	if first: _begin(snapshot)
	# 开场期间接入方照 sim_scale 不推进对局；万一推进了、来了事件，就不演了直接开打。
	if not first and _intro_t >= 0.0 and not events.is_empty(): skip_intro()
	if phase == "prefight":
		state = snapshot
		return
	var t := float(snapshot.get("ticks", 0)) * STEP
	var dt := maxf(0.0, t - _clock); _clock = t
	battle_log.consume(events, snapshot, dt)
	var old := state
	state = snapshot
	if skipping:
		if phase == "fight" and not snapshot.get("result", {}).is_empty(): _transitions(old)
		return
	replay.record(t, snapshot, events)
	if first and _intro_t >= 0.0: _held.append_array(events)
	else: for e in events: _on_event(e, false)
	_transitions(old)


## 接入方推进对局时乘这个：派虫、开打前、定格、回放、战报、第一次斗虫的教程开着时 0，慢放时小于 1；倍速另算。
func sim_scale() -> float:
	if phase in ["dispatch", "prefight", "replay", "report"] or fx.freeze > 0.0 or _intro_t >= 0.0 or _lead > 0.0 or coach.active(): return 0.0
	return camera.speed


## 现在该放的斗虫曲：场地、场次定曲子，不随血量变。
## 2026-11-11（用户要求对战曲开头两小节冲击引子对上开场闪电分屏）：这一场第一对虫上台（放开场对决画面）之前不给曲子，
## 派虫时还听地图的曲子；上台那一刻起曲子，引子正好压在对决画面上。原来另放的 bt_duel 乐句不要了。
var _music_on := false
var _music_t0 := -1.0 ## 这一场斗虫曲起曲的真实时间（对引子用）
var _lead := 0.0 ## 对决画面放完后还要对峙几秒，等引子放完再开打
static var _intro_len := {}
func music_track() -> String:
	if not _music_on:
		if phase == "dispatch" or state.is_empty(): return ""
		_music_on = true  # 不经派虫直接开打的（观赛、回放）一有对局就起
	var base: String = venue.music(music_tier) if venue != null else "bt_hall"
	if _music_t0 < 0.0: _music_t0 = _real
	return base


## 红血警报该不该响；这一对没开始或已收尾（收虫、出结果、跳过）时为 false，音频管理器立刻淡掉。
func alarm_on() -> bool:
	return _alarm and phase == "fight" and not skipping and not state.is_empty() and state.get("result", {}).is_empty()


## 警报音色编号（al_<场地>），跟场地走；塔的三个专属编排用各自的。
func alarm_id() -> String:
	return "al_" + (venue.alarm_profile(music_tier) if venue != null else "hall")


func _read_alarm(actors: Array) -> void:
	var hp := 1.0
	for a in actors:
		hp = minf(hp, float(a.get("hp", 0.0)) / maxf(0.01, float(a.get("stats", {}).get("血量", 1.0))))
	_alarm = hp < Plate.LOW_AT or (_alarm and hp <= snappedf(Plate.LOW_AT + ALARM_RELEASE, 0.01))


func _jingle(id: String) -> void:
	if not sound_enabled or skipping or not is_inside_tree(): return
	var audio = get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("jingle"): audio.jingle(id)


## 跳过开场对决画面（直接开打的马上盖章开打）。
func skip_intro() -> void:
	if _intro_t < 0.0: return
	cutscene.skip()


func _start_duel(then_fight: bool) -> void:
	_intro_t = 0.0; _intro_fight = then_fight
	var acts: Array = state.get("actors", [])
	var vrigs: Dictionary = content_visuals.get("rigs", {})
	var levels: Dictionary = content_visuals.get("levels", {})
	var info := []
	for i in mini(2, acts.size()):
		var id := str(acts[i].get("id", ""))
		var entry := {"name": names[i], "nick": nicks[i], "element": str(acts[i].get("element", "neutral")), "level": int(levels.get(id, 0)), "rig": str(vrigs.get(id, DEFAULT_RIG)),
			"scale": float(acts[i].get("size", 1.0))}
		entry.merge(_tag_of(id)); entry.merge(_style_of(i, acts[i]))
		info.append(entry)
	cutscene.sound_enabled = sound_enabled
	cutscene.start_duel(info, size)


## 斗虫曲开头那段只放一次的引子有多长（声音清单里的 loop_start，秒；没有就是 0）。
static func intro_length(track: String) -> float:
	if not _intro_len.has(track):
		var len := 0.0
		var f := FileAccess.open("res://assets/audio/audio_manifest.json", FileAccess.READ)
		if f != null:
			var doc = JSON.parse_string(f.get_as_text())
			if doc is Dictionary: len = float(doc.get("music", {}).get(track, {}).get("loop_start", 0.0))
		_intro_len[track] = len
	return float(_intro_len[track])


func _on_cutscene_done(kind: String) -> void:
	if kind == "duel":
		_intro_t = -1.0
		# 2026-11-12 用户：BGM 在开场对决画面就起，开打时正好进主段落。对决画面放完时引子还没放完的话，两只虫多对峙一会儿再开打。
		var left := intro_length(music_track()) - (_real - _music_t0) if _music_t0 >= 0.0 else 0.0
		if left > 0.03 and left < 2.0 and _intro_fight and phase == "fight" and not skipping:
			_lead = left
			return
		_after_intro()
	elif kind == "victory" and phase == "ending":
		_start_replay()


## 对决画面（和等引子的那一小会儿）结束：盖“开打”章，放出压着的事件。
func _after_intro() -> void:
	_lead = 0.0
	if _intro_fight and phase == "fight": _stamp()
	# 第一帧就报出来的事件（比如开场就用的增益）压到这时才放，免得开场画面还盖着特效就放完了。
	var held := _held; _held = []
	for e in held: _on_event(e, false)


func _input(event: InputEvent) -> void:
	if coach.active() and is_visible_in_tree():
		if event is InputEventMouseMotion: return
		var down := (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch) and event.is_pressed()
		if down and not (event is InputEventKey and event.is_echo()):
			var cancel: bool = (event is InputEventKey and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B)
			var on_skip: bool = event is InputEventMouseButton and coach.hits_skip((make_input_local(event) as InputEventMouseButton).position)
			if cancel or on_skip: coach.skip()
			else: coach.next()
		get_viewport().set_input_as_handled()
		return
	if _switch_open and is_visible_in_tree():
		var cancel: bool = event.is_pressed() and ((event is InputEventKey and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B))
		var away: bool = event is InputEventMouseButton and event.is_pressed() and not _over_switch((make_input_local(event) as InputEventMouseButton).position)
		if cancel or away:
			_close_switch()
			if cancel: get_viewport().set_input_as_handled() # 点空白处只收起，这一下不吃掉（点在别的按钮上照样按得到）
			return
	if not (cutscene.active() or lots.active()) or not is_visible_in_tree(): return
	var pressed := (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch) and event.is_pressed()
	if pressed and not (event is InputEventKey and event.is_echo()):
		if lots.active(): lots.skip()
		else: cutscene.skip()
		get_viewport().set_input_as_handled()


## 开打：锣响一声、画面轻轻一震，对局直接开始。原来还盖一张“开打”字牌，2026-11-16 用户说不要了（fx 里 gong 不再画东西）。
func _stamp() -> void:
	fx.play("gong", _center() + Vector2(0, -_radius() * 0.5), {"scale": 1.0})
	_gong = true


func _intro_step(real: float) -> void:
	_intro_t += real
	cutscene.advance(real)


## 引草的画面和声音（规则由斗虫流程定）。purpose：spirit 开打前提斗志、right 翻身、energy 回精力。
func play_tease(side: int, purpose: String = "spirit") -> void:
	var p := _pos(side)
	if purpose == "right":
		fx.play("tease_flick", p, {"scale": _size(side)})
	else:
		# 2026-11-16 用户：引草后虫脚下一团火，像着火了。改成一束草从这只虫自己那一侧伸进来撩它的头，虫抖一下、挺身；
		# 提斗志之后是脚边往上飘的淡黄气流（spirit_aura），回气是绿色的光点（heal），都不是火。
		var body := 0.0
		if rigs.has(side) and is_instance_valid(rigs[side]): body = rigs[side].body_length() * float(_base_scale.get(side, rigs[side].scale.x))
		fx.play("tease_grass", p, {"actor": side, "scale": _size(side), "dur": 1.5, "body": body})
		fx.play("spirit_aura" if purpose == "spirit" else "heal", p, {"actor": side, "scale": _size(side), "delay": 0.7})
		_set_act(side, "fired_up" if purpose == "spirit" else "power")
	battle_log.tease(side)
	_say(Commentary.FUMI, talk.shout("rest" if purpose == "energy" else "tease", _clock))


## 对战流程里引草成功后：开打前提斗志由接入方马上调（核心要到第一步才报事件，那时不再重放）；翻身、回气等核心事件来了再放。
func grass_shown(side: int, kind: String) -> void:
	if phase == "prefight" and side == 0 and kind == "rally": _pre_shown += 1
	play_tease(side, str(GRASS_FX.get(kind, "spirit")))


## 一对打完、派下一只时调用：清掉这一对的画面状态（场地、名字、骨架照旧由 set_content_visuals 换）。
func reset() -> void:
	for hum in _wing_players.values(): hum.stop()
	state = {}; phase = "fight"; _winner = -1; draw_winner = -1; _end_age = 0.0; _posed = false; _gong = false; _withdrawn = -1; _fight_age = 0.0
	_act.clear(); _hurt.clear(); _flip_age.clear(); _prev.clear(); _trail.clear(); _trail_until.clear(); _cool.clear()
	_gait.clear(); _wind.clear(); _stand.clear(); _squash.clear(); _knock.clear(); _feints.clear(); _status_state.clear(); _status_marks.clear()
	_intro_t = -1.0; _lead = 0.0; _held = []; _victory_shown = false; _alarm = false
	if cutscene != null: cutscene.skip_silent()
	_bubble = {}; _report = []; _report_who = ""; _clip = {}; _final_state = {}; _clock = 0.0
	replay.clear(); battle_log = BattleLog.new(); camera.reset(); camera.enabled = true; fx.clear(); fx.sound_db = 0.0
	pair_report = {}; report_extra = []; continue_label = ""; skipping = false; _pre_shown = 0; _switch_open = false; _callouts.clear()
	_callout_seen.clear(); _rival_style_told = false; _base_scale.clear()
	_clear_dyn()
	_refresh_buttons()


func set_roster(mine: Array, theirs_left: int) -> void:
	roster = {"mine": mine.duplicate(true), "theirs_left": theirs_left}


## 一对开打前：换上双方的骨架。对战流程先进“开打前”（可以引草提斗志，点开打才开始），其他直接开打。
## styles 是我方这只练过的打法 [{id, name, level}]，开打后能换一次。
func begin_pair(visuals: Dictionary, prefight: bool, styles: Array = []) -> void:
	reset()
	_music_on = true
	set_content_visuals(visuals)
	my_styles = styles.duplicate(true)
	phase = "prefight" if prefight else "fight"
	_refresh_buttons()


## 跳过：之后不放特效、不慢放，等对局出结果。
func set_skipping(on: bool) -> void:
	skipping = on
	if on:
		if cutscene.active(): cutscene.skip_silent()
		if _intro_t >= 0.0: _intro_t = -1.0; _held = []; _gong = true
		camera.reset(); camera.enabled = false; fx.clear(true); _callouts.clear()


## 抽签定先后手（对战流程开局）：全屏小演出（battle_lots.gd），转盘指针停在先派的一方，写谁先派和一句说明。
## blind 盲派（试炼台等规则）不抽签，每一对双方同时暗中派虫。演出放完，底下的提示条再说一遍。
var lots: Lots
var _lots_tip := ""
func announce_first(first: int, blind := false) -> void:
	_lots_tip = BattleText.ui("lots_blind_tip" if blind else ("lots_me_tip" if first == 0 else "lots_them_tip"))
	fx.counts["lots"] = int(fx.counts.get("lots", 0)) + 1
	fx._sound("lots")
	lots.sound_on = sound_enabled
	lots.start(first, blind, size, _font)
	fx.clear(true) # 台上的虫落地的扬尘先不放（会从压暗的画面底下透出来），抽签放完再扬
	_nav_on = false
	_build_cards(); _refresh_buttons() # 抽签放着时卡片、按钮先收起来


func _on_lots_done() -> void:
	if phase == "dispatch":
		_build_cards(true); _refresh_buttons() # 谁先派、该怎么做，上面的说明卡片里写着，不再另出提示条
		var staged: Array = dispatch_info.get("stage", [])
		for i in mini(2, staged.size()):
			if str(_stage_ids[i]) != "": fx.play("enter", _stage_pos(i), {"scale": float(staged[i].get("size", 1.0))})
	_lots_tip = ""


## 会话结算完这一对后给的战后小结；extra 是战报最上面加的几句（谁留台、整场结果）。
func set_pair_report(report: Dictionary, extra: Array = [], next_label: String = "") -> void:
	pair_report = report.duplicate(true); report_extra = extra.duplicate(); continue_label = next_label
	if phase == "report": _report = _report_lines()
	_refresh_buttons()


## 派虫（对战流程）：info = {caption, left: [我方, 对方还能上几只], stage: [台上的虫 {id,name,rig,hp,element,size}|{}, …],
## cards: [能派的虫 {id,name,level,hp,injured,styles:[{id,name,level}]}], last: 上一对结果一句}。
## 后派的一方看得到先派上台的虫；对手没上台时只显示还剩几只。
func show_dispatch(info: Dictionary) -> void:
	var was: Array = _stage_ids.duplicate()
	reset()
	set_content_visuals({})
	phase = "dispatch"
	dispatch_info = info.duplicate(true)
	_pick = ""; _pick_style = ""; _nav_row = 0; _nav_on = false
	var stage_list: Array = info.get("stage", [{}, {}])
	for i in 2:
		var entry: Dictionary = stage_list[i] if i < stage_list.size() else {}
		var id := str(entry.get("id", ""))
		if _stage_rigs.has(i) and (id == "" or _stage_ids[i] != id):
			_stage_rigs[i].queue_free(); _stage_rigs.erase(i)
		if id != "" and not _stage_rigs.has(i):
			var path := str(entry.get("rig", ""))
			_stage_rigs[i] = _make_rig(path if path != "" else DEFAULT_RIG, 1.0, str(entry.get("name", "")))
		_stage_ids[i] = id
		if id != "" and was[i] != id:
			fx.play("enter", _stage_pos(i), {"scale": float(entry.get("size", 1.0))})
			plates.enter(i)
		elif id == "": plates.leave(i) # 输的、收回去的那只：状态栏滑出去
	if not str(info.get("last", "")).is_empty(): _say("", str(info.last))
	_build_cards(true)
	_refresh_buttons()


func _clear_stage_rigs() -> void:
	for i in _stage_rigs: _stage_rigs[i].queue_free()
	_stage_rigs.clear()


func _stage_pos(i: int) -> Vector2:
	return _center() + Vector2(-1.0 if i == 0 else 1.0, 0.0) * arena_radius * 0.5 * _ppu()


func _clear_dyn() -> void:
	for b in _dyn:
		if is_instance_valid(b): b.queue_free()
	_dyn.clear()


## 派虫的虫卡（battle_card.gd：头像、类别、等级、体力、伤势、体型、系、标记）和选中后底下那排打法签。
## 打法签：第一个是“本性”（不另选打法），后面猛攻、稳守、游击、缠斗四种，这只虫练过的写熟练度、能点，没练过的灰着。
## 键盘、手柄：左右选虫，下到打法那一排、左右选打法，上回到虫卡，确认键派上台（nav）。鼠标一动笔尖就收起来。
const STYLE_IDS := ["assault", "guard", "skirmish", "grapple"]
var _cards := {} ## 虫的编号 → 虫卡
var _chips: Array = [] ## 打法签 [{id, button, on}]
var _nav_row := 0 ## 键盘、手柄现在在哪一排：0 虫卡、1 打法签
var _nav_on := false ## 正在用键盘、手柄选（显示笔尖）
func _build_cards(animate: bool = false) -> void:
	_clear_dyn()
	_cards.clear(); _chips.clear()
	if phase != "dispatch" or lots.active(): return
	var cards: Array = dispatch_info.get("cards", [])
	var n := maxi(1, cards.size())
	var gap := 14.0
	var w := minf(Card.CARD_SIZE.x, (size.x - 200.0) / n - gap)
	var h := w * Card.CARD_SIZE.y / Card.CARD_SIZE.x
	var x := size.x * 0.5 - (w + gap) * n * 0.5 + gap * 0.5
	var y := size.y - h - 74.0
	var live := {}
	for card in cards:
		var id := str(card.get("id", ""))
		var c := Card.new()
		c.font = _font
		c.info = {"id": id, "name": str(card.get("name", "")), "nick": str(card.get("nick", "")), "level": int(card.get("level", 0)), "hp": float(card.get("hp", 1.0)), "injured": card.get("injured", false),
			"family": str(card.get("family", "")), "element": str(card.get("element", "")), "size": Badges.size_level(float(card.size)) if card.has("size") else 0,
			"badges": card.get("badges", [])}
		var rig := str(card.get("rig", ""))
		c.face = _bug_face("card:" + id, [rig if rig != "" else DEFAULT_RIG, str(card.get("name", ""))])
		live["card:" + id] = true
		add_child(c)
		c.position = Vector2(x, y); c.size = Vector2(w, h)
		c.selected = id == _pick
		c.pressed.connect(_on_pick.bind(id))
		c.mouse_entered.connect(_nav_off)
		if card.get("injured", false): c.tooltip_text = BattleText.ui("card_injured").trim_prefix("·")
		if animate: c.appear(0.07 * _cards.size())
		_dyn.append(c); _cards[id] = c
		x += w + gap
	# 用不到的头像小视口收掉。
	for key in _faces.keys():
		if key is String and str(key).begins_with("card:") and not live.has(key):
			_faces[key].vp.queue_free(); _faces.erase(key)
	_build_chips()


## 选中那只虫的打法签。
func _build_chips() -> void:
	for chip in _chips:
		if is_instance_valid(chip.button):
			_dyn.erase(chip.button); chip.button.queue_free()
	_chips.clear()
	if phase != "dispatch" or _pick == "" or lots.active(): return _mark_nav()
	var picked := {}
	for card in dispatch_info.get("cards", []):
		if str(card.get("id", "")) == _pick: picked = card
	var trained := {}
	for st in picked.get("styles", []): trained[str(st.id)] = st
	var list: Array = [{"id": "", "text": BattleText.ui("style"), "on": true}]
	var ids: Array = STYLE_IDS.duplicate()
	for sid in trained:
		if not sid in ids: ids.append(sid)
	for sid in ids:
		if trained.has(sid): list.append({"id": sid, "text": "%s %d" % [str(trained[sid].name), int(trained[sid].get("level", 0))], "on": true})
		else: list.append({"id": sid, "text": BattleText.playstyle(sid), "on": false})
	var cw := 126.0
	var cx := size.x * 0.5 - (cw + 8.0) * list.size() * 0.5 - 96.0
	for item in list:
		var b := _make_button(str(item.text), _on_pick_style.bind(str(item.id)), 16)
		b.position = Vector2(cx, size.y - 58.0); b.size = Vector2(cw, 40)
		b.disabled = not item.on
		if not item.on: b.tooltip_text = BattleText.ui("style_untrained")
		b.mouse_entered.connect(_nav_off)
		_dyn.append(b); _chips.append({"id": str(item.id), "button": b, "on": item.on, "text": str(item.text)})
		cx += cw + 8.0
	_mark_nav()


## 把“选中、笔尖停在哪”照现在的状态标到虫卡和打法签上。
func _mark_nav() -> void:
	for id in _cards:
		if not is_instance_valid(_cards[id]): continue
		_cards[id].selected = id == _pick
		_cards[id].pointed = _nav_on and _nav_row == 0 and id == _pick and not lots.active()
	for chip in _chips:
		var b: Button = chip.button
		if not is_instance_valid(b): continue
		var on: bool = str(chip.id) == _pick_style
		b.modulate = Color(1.0, 0.88, 0.62) if on else Color.WHITE
		b.text = str(chip.get("text", b.text)) + (" ✓" if on else "") # 选中的变暖色、字后面打个勾
		b.icon = Plate.tactic_texture(str(chip.id)) # 每种打法自己的图标
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 20)


func _nav_off() -> void:
	if not _nav_on: return
	_nav_on = false
	_mark_nav()


func _on_pick(id: String) -> void:
	_pick = id; _pick_style = ""
	if has_node("/root/Audio"): get_node("/root/Audio").sfx("ui_click")
	_build_chips(); _refresh_buttons()


func _on_pick_style(style: String) -> void:
	_pick_style = style
	if has_node("/root/Audio"): get_node("/root/Audio").sfx("ui_click")
	_mark_nav()


## 键盘、手柄的操作（接入方把动作转过来）：move_left / move_right / move_up / move_down / confirm。用掉了返回 true。
## 抽签、对决、胜利画面放着时任何一下都是跳过。派虫：左右选虫，下到打法、左右选打法，上回虫卡，确认派上台。开打前：确认开打。
func nav(action: String) -> bool:
	if not action in ["move_left", "move_right", "move_up", "move_down", "confirm"]: return false
	if lots.active():
		lots.skip()
		return true
	if coach.active():
		if action == "confirm": coach.next()
		return true
	if cutscene.active():
		cutscene.skip()
		return true
	if phase == "prefight":
		if action == "confirm": _on_button("fight")
		return action == "confirm"
	if phase == "fight":
		# 打斗中：确认键打开换打法那一排；开着时左右选、确认换，上下收起。
		if _switch_open:
			match action:
				"move_left", "move_right": _step_switch(-1 if action == "move_left" else 1)
				"confirm":
					var picked := _switch_cards()
					if _switch_pick >= 0 and _switch_pick < picked.size(): _on_switch(str(picked[_switch_pick].get_meta("tactic")))
				_: _close_switch()
			return true
		if action == "confirm" and _buttons.switch.visible and not _buttons.switch.disabled:
			_on_button("switch")
			_step_switch(0)
			return true
		return false
	if phase != "dispatch": return false
	var cards: Array = dispatch_info.get("cards", [])
	if cards.is_empty(): return false
	_nav_on = true
	match action:
		"move_left", "move_right":
			var d := -1 if action == "move_left" else 1
			if _nav_row == 0 or _pick == "": _step_card(d)
			else: _step_style(d)
		"move_down":
			if _pick == "": _step_card(0)
			else: _nav_row = 1
		"move_up": _nav_row = 0
		"confirm":
			if _pick == "": _step_card(0)
			else: _on_button("send")
	_mark_nav()
	return true


func _step_card(d: int) -> void:
	var cards: Array = dispatch_info.get("cards", [])
	var at := -1
	for k in cards.size():
		if str(cards[k].get("id", "")) == _pick: at = k
	_nav_row = 0
	var to := 0 if at < 0 else posmod(at + d, cards.size())
	if at >= 0 and to == at: return
	_on_pick(str(cards[to].get("id", "")))


func _step_style(d: int) -> void:
	var usable: Array = []
	for chip in _chips:
		if chip.on: usable.append(str(chip.id))
	if usable.is_empty(): return
	var at := maxi(0, usable.find(_pick_style))
	_on_pick_style(str(usable[posmod(at + d, usable.size())]))


## 换打法（2026-11-16 用户：“切换模式的时候，这弹出来的选项都把另外的给遮住了”——原来打法签叠在换打法按钮正上方，盖住了右边那列按钮）：
## 点“换打法”后，在按钮那一列左边横着展开一排打法卡，不压任何按钮；底下一排会挡住虫的话挪到状态栏下面那一排。
## 每张卡：打法图标、名字和熟练、一句话说这种打法怎么打（文本表 battle.ui.tactic_desc_*）；现在用的那张描金边、标“当前”、点不了。
## 点卡就换、这一排收起；点空白处、再点一次“换打法”、按取消键（Esc、手柄 B）也收起。键盘、手柄：确认键打开，左右选、确认换，上下收起。
## 对局照常走，展开时整个画面压一层很淡的暗底；“减少动态效果”时不滑出。
const SWITCH_CARD := Vector2(162.0, 184.0)
const SWITCH_GAP := 12.0
func _build_switch_chips() -> void:
	_clear_dyn()
	_switch_dim.queue_redraw()
	if not _switch_open or phase != "fight": return
	var acts: Array = state.get("actors", [])
	var now := str(acts[0].get("tactic", {}).get("id", "")) if not acts.is_empty() else ""
	# 现在用的那种也列出来（标“当前”、点不了），一眼看得出是从哪种换到哪种。没另选打法时“本性”就是当前那张。
	var rows: Array = []
	if now == "": rows.append({"id": "", "now": true, "name": BattleText.ui("style"), "level": 0})
	for s in my_styles:
		rows.append({"id": str(s.id), "now": str(s.id) == now, "name": str(s.name), "level": int(s.get("level", 0))})
	var at := _switch_spot(rows.size())
	for k in rows.size():
		var row: Dictionary = rows[k]
		var c := Button.new()
		c.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "disabled", "focus"]: c.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		c.custom_minimum_size = SWITCH_CARD; c.size = SWITCH_CARD
		c.position = at + Vector2(k * (SWITCH_CARD.x + SWITCH_GAP), 0.0)
		c.z_index = 50
		c.disabled = row.now
		c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		c.set_meta("tactic", str(row.id)); c.set_meta("row", row); c.set_meta("order", k)
		c.pressed.connect(_on_switch.bind(str(row.id)))
		c.draw.connect(_draw_tactic_card.bind(c))
		add_child(c); _dyn.append(c)
	_switch_t = 0.0
	_switch_pick = -1


## 那一排能点的打法卡（不含“当前”那张），从左到右。
func _switch_cards() -> Array:
	return _dyn.filter(func(b): return is_instance_valid(b) and b.has_meta("tactic") and not b.disabled)


func _step_switch(d: int) -> void:
	var picked := _switch_cards()
	if picked.is_empty(): return
	_switch_pick = 0 if _switch_pick < 0 else posmod(_switch_pick + d, picked.size())


func _close_switch() -> void:
	_switch_open = false; _switch_pick = -1
	_clear_dyn()
	_switch_dim.queue_redraw()


## 这一点在不在打法卡或“换打法”按钮上（点别处就收起那一排）。
func _over_switch(p: Vector2) -> bool:
	if Rect2(_buttons.switch.position, _buttons.switch.size).has_point(p): return true
	return _dyn.any(func(b): return is_instance_valid(b) and b.has_meta("tactic") and Rect2(b.position, b.size).grow(4.0).has_point(p))


## 那一排摆在哪（左上角）：按钮竖着一列在右边时，贴在这一列左边、靠画面底下；按钮横着一排在底下时，摆在按钮上面、居中。
## 底下那个位置会挡住虫的话，换到状态栏下面那一排；两处都挡就还放底下。
func _switch_spot(count: int) -> Vector2:
	var total := count * SWITCH_CARD.x + maxi(0, count - 1) * SWITCH_GAP
	var shown: Array = BUTTON_KEYS.filter(func(k): return _buttons[k].visible).map(func(k): return _buttons[k])
	var col_left := size.x
	var row_top := size.y
	for b in shown:
		col_left = minf(col_left, b.position.x); row_top = minf(row_top, b.position.y)
	var spots: Array = []
	var top_y: float = Plate.rect(size, 0).end.y + 10.0
	if venue != null and venue.has_arena():
		var x := maxf(16.0, col_left - 18.0 - total)
		spots = [Vector2(x, size.y - 16.0 - SWITCH_CARD.y), Vector2(x, top_y)]
	else:
		var x2 := clampf(size.x * 0.5 - total * 0.5, 16.0, size.x - 16.0 - total)
		spots = [Vector2(x2, row_top - 14.0 - SWITCH_CARD.y), Vector2(x2, top_y)]
	for spot in spots:
		var area := Rect2(spot, Vector2(total, SWITCH_CARD.y))
		if not _bugs_in(area): return spot
	return spots[0]


## 两只虫现在在画面上有没有压进这块地方。
func _bugs_in(area: Rect2) -> bool:
	var to_me := get_global_transform_with_canvas().affine_inverse()
	for i in rigs:
		var rig = rigs[i]
		if not is_instance_valid(rig) or not rig.visible: continue
		var at: Vector2 = to_me * rig.get_global_transform_with_canvas().origin
		var r := _body_px(_size(i)) * 0.6 * maxf(1.0, camera.total_zoom())
		if area.grow(r).has_point(at): return true
	return false


## 一张打法卡：卡片纸、图标、名字和熟练、一句说明；现在用的那张描金边、右上角标“当前”；鼠标停上去、键盘停着的往上浮一点。
func _draw_tactic_card(c: Button) -> void:
	var row: Dictionary = c.get_meta("row")
	var calm: bool = UiMotion.reduced
	var u := 1.0 if calm else clampf((_switch_t - 0.04 * int(c.get_meta("order"))) / 0.2, 0.0, 1.0)
	var ease := 1.0 - (1.0 - u) * (1.0 - u)
	var picked := _switch_cards()
	var pointed: bool = _switch_pick >= 0 and _switch_pick < picked.size() and picked[_switch_pick] == c
	var lift := -8.0 if (c.is_hovered() or pointed) and not c.disabled else 0.0
	var off := Vector2(0.0, lift + (1.0 - ease) * 26.0)
	var r := Rect2(off, c.size)
	var a := Color(1, 1, 1, ease)
	Icons.name_card(c, r, Transform2D.IDENTITY, a)
	var gold := Color(Color("f2c255"), ease)
	if bool(row.now) or pointed or (c.is_hovered() and not c.disabled):
		var ring := StyleBoxFlat.new()
		ring.draw_center = false; ring.anti_aliasing = true
		ring.set_corner_radius_all(8); ring.set_border_width_all(4 if bool(row.now) else 3)
		ring.border_color = gold if bool(row.now) else Color(gold, 0.8 * ease)
		c.draw_style_box(ring, r.grow(3.0))
	var icon := Plate.tactic_texture(str(row.id))
	if icon != null: c.draw_texture_rect(icon, Rect2(off + Vector2(c.size.x * 0.5 - 26.0, 16.0), Vector2(52.0, 52.0)), false, a)
	var name := str(row.name)
	var nfs := 20
	var nw := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
	c.draw_string(_font, off + Vector2(c.size.x * 0.5 - nw * 0.5, 92.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(INK, ease))
	if int(row.level) > 0:
		var lv := BattleText.ui("switch_card_level", {"level": int(row.level)})
		var lw := _font.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		c.draw_string(_font, off + Vector2(c.size.x * 0.5 - lw * 0.5, 108.0), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK.lightened(0.3), ease))
	var desc := BattleText.ui("tactic_desc_" + (str(row.id) if str(row.id) != "" else "nature"))
	c.draw_multiline_string(_font, off + Vector2(14.0, 128.0), desc, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 28.0, 13, 3, Color(INK, ease))
	if bool(row.now):
		var tag := BattleText.ui("switch_card_now")
		var tw := _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14.0
		var tr := Rect2(off + Vector2(c.size.x - tw - 8.0, 8.0), Vector2(tw, 22.0))
		c.draw_style_box(Plate._pill_box(Color(Color("c9473a"), ease)), tr)
		c.draw_string(_font, tr.position + Vector2(7.0, 16.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.97, 0.9, ease))


## 那一排展开、对局照走时，整个画面压一层很淡的暗底（打法卡在它上面），让人注意到正在选。
func _draw_switch_dim() -> void:
	if _switch_open and phase == "fight" and sim_scale() > 0.0:
		_switch_dim.draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.05, 0.03, 0.2))


func _on_switch(style: String) -> void:
	_close_switch()
	switch_pressed.emit(style)


func _on_button(key: String) -> void:
	match key:
		"grass":
			var kind := _grass_kind()
			if kind != "": grass_pressed.emit(kind)
		"switch":
			if _switch_open: _close_switch()
			else:
				_switch_open = true; _build_switch_chips()
		"recall": recall_pressed.emit()
		"speed": speed_pressed.emit()
		"skip": skip_pressed.emit()
		"concede": concede_pressed.emit()
		"fight": _start_fight()
		"send":
			if _pick != "": dispatch_pressed.emit(_pick, _pick_style)
		"continue": continue_pressed.emit()


## 这时候引草能做什么：开打前提斗志，翻倒了翻身，累了回气，否则不能引。
func _grass_kind() -> String:
	if phase == "prefight": return "rally"
	if phase != "fight": return ""
	var acts: Array = state.get("actors", [])
	if acts.is_empty(): return ""
	if float(acts[0].get("ai", {}).get("flipped", 0.0)) > 0.0 and float(acts[0].get("hp", 0.0)) > 0.0: return "flip"
	if acts[0].get("tired", false): return "rest"
	return ""


func _refresh_buttons() -> void:
	if _buttons.is_empty(): return
	for b in _buttons.values():
		if b is Button and b.has_meta("base_font_size"):
			b.add_theme_font_size_override("font_size", roundi(int(b.get_meta("base_font_size")) * ui_font_scale))
	var acts: Array = state.get("actors", [])
	var me: Dictionary = acts[0] if not acts.is_empty() else {}
	var left := int(me.get("grass_left", 0))
	var kind := _grass_kind()
	_buttons.grass.text = BattleText.ui("btn_grass_kind", {"kind": BattleText.ui("grass_" + kind), "n": left}) if kind != "" else BattleText.ui("btn_grass", {"n": left})
	_buttons.grass.disabled = kind == "" or left <= 0
	var switched: bool = me.get("switched", false)
	_buttons.switch.text = BattleText.ui("btn_switched_to" if switched else "btn_switch_now", {"name": str(_tactic_of(0, me).name)})
	_buttons.switch.disabled = switched or my_styles.is_empty()
	_buttons.recall.text = BattleText.ui("btn_recall")
	# 倍速、跳过是图标按钮（快进、跳过的图形，见 _draw_icon_button），倍速旁边只有数字；鼠标停上去才有字。
	_buttons.speed.text = "      ×%d" % speed_level
	_buttons.skip.text = "      "
	_buttons.speed.tooltip_text = BattleText.ui("btn_speed"); _buttons.skip.tooltip_text = BattleText.ui("btn_skip")
	_buttons.concede.text = BattleText.ui("btn_concede")
	_buttons.fight.text = BattleText.ui("btn_fight")
	_buttons.send.text = BattleText.ui("btn_send")
	_buttons.send.disabled = _pick == ""
	_buttons.continue.text = continue_label if continue_label != "" else BattleText.ui("btn_continue")
	var on := {
		"grass": match_mode and phase in ["prefight", "fight"],
		"switch": match_mode and phase == "fight" and not my_styles.is_empty(),
		"recall": match_mode and phase == "fight",
		"speed": phase == "fight", "skip": phase == "fight",
		"concede": match_mode and phase in ["dispatch", "prefight", "fight"] and not lots.active(),
		"fight": phase == "prefight", "send": phase == "dispatch" and not lots.active(), "continue": phase == "report",
	}
	for k in _buttons: _buttons[k].visible = on.get(k, false)
	if _switch_open and (not _buttons.switch.visible or _buttons.switch.disabled): _close_switch() # 打完这一对、已经换过了：那一排收起
	_button_sig = _sig()
	if is_inside_tree(): _layout_buttons()


func _sig() -> String:
	var acts: Array = state.get("actors", [])
	var me: Dictionary = acts[0] if not acts.is_empty() else {}
	return "%s|%s|%d|%s|%d|%s" % [phase, _grass_kind(), int(me.get("grass_left", 0)), str(me.get("switched", false)), speed_level, str(_tactic_of(0, me).id)]


func _layout_buttons() -> void:
	var shown: Array = []
	for k in BUTTON_KEYS:
		if _buttons[k].visible: shown.append(_buttons[k])
	var w := 0.0
	for b in shown:
		b.reset_size(); w += b.size.x + 12
	if phase == "dispatch":
		# 派虫：按钮横排在最底下右边，和打法签一排，不压上面的虫卡。
		var x2 := size.x - 14.0
		for k in range(shown.size() - 1, -1, -1):
			var b3: Control = shown[k]
			x2 -= b3.size.x
			b3.position = Vector2(x2, size.y - b3.size.y - 14.0)
			x2 -= 8.0
		return
	if venue != null and venue.has_arena():
		# 擂台图撑满画面时，按钮竖排在右下角（擂台外），不压住打斗区底部。
		var y := size.y - 14.0
		for k in range(shown.size() - 1, -1, -1):
			var b2: Control = shown[k]
			y -= b2.size.y
			b2.position = Vector2(size.x - b2.size.x - 14.0, y)
			y -= 8.0
		return
	var x := size.x * 0.5 - w * 0.5
	for b in shown:
		b.position = Vector2(x, size.y - b.size.y - 14)
		x += b.size.x + 12


## 点“开打”：锣响，开始推进对局。
func _start_fight() -> void:
	if phase != "prefight": return
	phase = "fight"; _fight_age = 0.0
	if cutscene.active(): cutscene.skip_silent()
	_intro_t = -1.0
	_stamp()
	_say(Commentary.FUMI, talk.shout("opening", _clock, {}, true))
	_refresh_buttons()
	_maybe_coach()


## 第一次斗虫的短教程：开打这一刻按钮都出来了，按顺序讲这一对里看得见的几个；讲的时候对局停住（sim_scale）。
func _maybe_coach() -> void:
	if not coach_pending or not match_mode or skipping: return
	var which: Array = Coach.ORDER.filter(func(k): return _buttons.has(k) and _buttons[k].visible)
	if which.is_empty(): return
	coach_pending = false
	coach.start(which, size, _font, func(k: String) -> Rect2: return Rect2(_buttons[k].position, _buttons[k].size))
	coach_started.emit()


# ---------- 开场和布局 ----------

func _begin(snapshot: Dictionary) -> void:
	state = snapshot
	if talk == null: talk = Commentary.new(venue_kind, 1)
	var actors: Array = snapshot.get("actors", [])
	var vnames: Dictionary = content_visuals.get("names", {})
	var vrigs: Dictionary = content_visuals.get("rigs", {})
	for i in actors.size():
		var id := str(actors[i].get("id", ""))
		names[i] = str(vnames.get(id, id))
		nicks[i] = str(content_visuals.get("nicks", {}).get(id, ""))
		_energy_max[i] = float(actors[i].get("energy", 1.0))
		var path := str(vrigs.get(id, DEFAULT_RIG))
		rigs[i] = _make_rig(path, 1.0, names[i])
		_rig_src[i] = [path, names[i]]
		ghosts[i] = []
		for k in 3: ghosts[i].append(_make_rig(path, 0.32 - k * 0.08, names[i]))
		# 留台的虫带着上一对断掉的部位（核心的 injuries）：一上来就不显示。
		var hurt: Dictionary = actors[i].get("injuries", {}) if actors[i].get("injuries", {}) is Dictionary else {}
		for part in ["legs", "wings", "jaws"]:
			for key in hurt.get(part, []):
				for r in [rigs[i]] + ghosts[i]: r.severed[part + ":" + str(key)] = true
	fx.gore = gore
	fx.sound_enabled = sound_enabled
	_layout()
	if phase == "prefight":
		# 开打前：先放开场对决画面（放完停在擂台上等点“开打”）；新上台的虫落地扬尘；带着上一对的伤留台的写一句（对战流程：赢的留台不回血）。
		for i in actors.size():
			var id2 := str(actors[i].get("id", ""))
			if _stage_ids[i] != id2:
				fx.play("enter", _pos(i), {"scale": _size(i)})
				plates.enter(i)
			_stage_ids[i] = id2
			var ratio := float(actors[i].get("hp", 0)) / maxf(1.0, float(actors[i].get("stats", {}).get("血量", 1.0)))
			if ratio < 0.995:
				fx.say(BattleText.ui("label_carry", {"percent": roundi(ratio * 100.0)}), _pos(i) + Vector2(0, -fx.unit * 1.2), Color("ffd2b0"), 0.9)
				if i == 0: _say(Commentary.FUMI, talk.shout("carry", _clock, {"a": shown_name(0)}, true))
		if not skipping: _start_duel(false)
		_clear_stage_rigs()
		if not _bubble.has("text"): _say("", BattleText.ui("prefight_tip"))
		_refresh_buttons()
		return
	_clear_stage_rigs()
	for i in actors.size(): plates.enter(i)
	if skipping: _stamp()
	else:
		_start_duel(true) # 开场对决画面放完再盖“开打”章开打
	var before: String = talk.rival_line("before")
	if not before.is_empty(): _say(shown_name(1) if venue_kind == "spar" else "", before)
	else: _say(Commentary.FUMI, talk.shout("opening", _clock, {}, true))


## 让骨架里每一层节点都用上一层的材质（2026-11-16 修）：状态染色、强化的光泽和轮廓光、小虫的白描边，材质都挂在骨架根节点上，
## 部件的图片节点也写了“用上一层的材质”，但中间那层骨骼节点没写，传到那儿就断了——所以虫身上其实从来没变过色。
static func _share_material(node: Node) -> void:
	for child in node.get_children():
		if child is CanvasItem: (child as CanvasItem).use_parent_material = true
		_share_material(child)


## insect_name：虫名，用来定它按哪类体形动（骨架里写了 motion 的以骨架为准）。
func _make_rig(path: String, alpha: float, insect_name: String = "") -> Node2D:
	var rig = InsectRig.new()
	stage.get_node("actors").add_child(rig)
	rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var look := {"rig": path}
	var kind := Motion.kind_for(insect_name.replace("（异色）", ""))
	if kind != "": look["motion"] = kind
	rig.setup(look)
	Fit.measure(rig) # 静止姿态的整只外框（含腿、触角、尾须），大小按它对齐体型档
	_share_material(rig) # 染色、描边、光圈的材质挂在骨架根节点上：一层层传到每个部件
	if rig.shadow is CanvasItem: rig.shadow.use_parent_material = false # 影子不跟着染色
	if alpha < 1.0:
		rig.modulate = Color(0.75, 0.88, 1.0, alpha)
		rig.z_index = -1
		rig.visible = false
	return rig


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready(): _layout()


func _layout() -> void:
	# 没有擂台图时斗盆摆在这里；有擂台图（大树桩）时场地按图里的绳圈定中心和半径。
	venue.setup(venue_kind, ground, size, Vector2(size.x * 0.5, size.y * 0.53), minf(size.y * 0.37, size.x * 0.3))
	fx.unit = _body_px(1.0) * FX_UNIT
	fx.bowl_center = _center(); fx.bowl_radius = _floor_r(); fx.bowl_aspect = _aspect()
	_layout_buttons()
	if phase == "dispatch": _build_cards()


# 画面布局（用户 2026-11-11 定）：照 11-09 上午那版，大树桩加麻绳圈的整张擂台图铺满画面，绳圈以内是打斗区；没有观众；
# 体力精力名牌在上方两角，倍速、跳过在下方。场地中心、半径、打斗区由 battle_venue 按擂台图的绳圈给（没有擂台图时退回斗盆）。
# 虫比原来放大（主管 2026-11-11 定）：两只里大的按大型 1.25，体长约占打斗区内径的五分之一到四分之一；整只（含张开的颚、腿、展开的翅）
# 一直在打斗区里，边界是硬的，掀翻、击退、冲撞都不越过（见 _contain）。
const FLOOR := 0.83 ## 斗盆的盆底平面占斗盆半径的几成（五种斗盆贴图量的）；擂台图用 battle_venue 给的 floor_k
## 大型（×1.25）的虫体长（头前缘到腹末，不算颚和角）占绳圈横向内径的比例：主管 2026-11-11 定约八分之一（比 11-09 那版大七成左右）。
## 之前按打斗区竖向内径的 0.22 算，配上整张缩小的擂台，虫太大、没地方活动。
const BODY_SHARE := 0.125
const WALK := 0.8 ## 核心场地边缘对应盆底平面半径的几成（走到边上时再按整只的外形收进来）
const CONTACT := 0.85 ## 两只虫贴身时头和头可以叠进去多少（1.0 正好碰上，小一点颚能交错）
const FX_UNIT := 1.15 ## 特效的尺度是体型 1.0 的虫体长的几倍

func _center() -> Vector2: return venue.center if venue != null else Vector2(size.x * 0.5, size.y * 0.53)
func _radius() -> float: return venue.radius if venue != null else minf(size.y * 0.37, size.x * 0.3)
## 打斗区的竖向半径（像素）：虫整只都要在这里面；横向再乘 venue.aspect（擂台的绳圈是椭圆）。
func _floor_r() -> float: return _radius() * (venue.floor_k if venue != null else FLOOR)
func _aspect() -> float: return venue.aspect if venue != null else 1.0
## 核心场地一个单位在屏幕上多少像素（只管位置；虫的大小按 _body_px）。
func _ppu() -> float: return _floor_r() * WALK / arena_radius
## 体型 sz 的虫在画面上的体长（像素）：体型 1.25 的体长 = 绳圈（或盆底）横向内径 × BODY_SHARE。
func _body_px(sz: float = 1.0) -> float: return _radius() * _aspect() * 2.0 * BODY_SHARE / 1.25 * sz


## 核心坐标直接换算的位置（没做贴身分开）。
func _base_pos(i: int) -> Vector2:
	var actors: Array = state.get("actors", [])
	if i < 0 or i >= actors.size(): return _center()
	var p: Array = actors[i].get("position", [0, 0])
	return _center() + Vector2(float(p[0]), float(p[1])) * _ppu()


## 画面上的位置：虫画得比核心的攻击距离大（体长约两倍攻击距离），贴身时按两只朝向的身长把它们推开到刚好头碰头，
## 不叠在一起；再收在盆底里面。只改画面，不改核心。
func _pos(i: int) -> Vector2:
	var actors: Array = state.get("actors", [])
	if i < 0 or i >= actors.size(): return _center()
	if actors.size() < 2: return _keep_in(i, _base_pos(i))[0]
	var p := [_base_pos(0), _base_pos(1)]
	var walled := [false, false]
	for _round in 3:
		var d: Vector2 = p[1] - p[0]
		var dist := d.length()
		var dir := d / dist if dist > 0.001 else Vector2.from_angle(float(actors[0].get("heading", 0.0)))
		var need := (_extent(0, dir) + _extent(1, -dir)) * CONTACT
		if dist >= need: break
		# 贴着盆壁的那只推不动，差多少都让另一只让开。
		var share0 := 0.0 if walled[0] and not walled[1] else (1.0 if walled[1] and not walled[0] else 0.5)
		p[0] -= dir * (need - dist) * share0
		p[1] += dir * (need - dist) * (1.0 - share0)
		for k in 2:
			var kept: Array = _keep_in(k, p[k])
			p[k] = kept[0]; walled[k] = walled[k] or kept[1]
	return p[i]


## 收在盆底里：虫身朝外伸出的那一头（头或尾）不压到盆壁。返回 [位置, 是否顶到了盆壁]。
func _keep_in(i: int, at: Vector2) -> Array:
	var off := at - _center()
	if off.length() < 0.001: return [at, false]
	var lim := _floor_r() - _extent(i, off.normalized())
	if off.length() <= lim: return [at, false]
	return [_center() + off.normalized() * maxf(lim, 0.0), true]


## 虫 i 从身体原点往 dir 方向伸出多远（像素）：朝前是头前缘（含颚、角），朝后是腹末，朝侧面按半个身宽。
func _extent(i: int, dir: Vector2) -> float:
	var actors: Array = state.get("actors", [])
	var body := _body_px(_size(i))
	var front := 0.6
	if rigs.has(i) and rigs[i] != null:
		var rig = rigs[i]
		body *= Fit.factor(rig) # 身体实际画出来多长（按整只外框对齐后）
		front = clampf(float(rig.layout.get("front", rig.body_length() * 0.6)) / maxf(rig.body_length(), 0.01), 0.3, 0.8)
	var c := cos(angle_difference(float(actors[i].get("heading", 0.0)), dir.angle()))
	var along := body * (front if c > 0.0 else 1.0 - front)
	return lerpf(body * 0.22, along, absf(c))


func _size(i: int) -> float:
	var actors: Array = state.get("actors", [])
	return float(actors[i].get("size", 1.0)) if i >= 0 and i < actors.size() else 1.0


# ---------- 事件 → 动作、特效、声音、镜头、解说 ----------

func _set_act(i: int, action: String) -> void:
	action = _body_act(i, action)
	_act[i] = {"action": action, "age": 0.0, "len": RigMoves.length(action) if RigMoves.handles(action) else float({"power": 0.85, "harden": 0.8, "rest": 1.2}.get(action, 0.6))}
	# 前摇已经在出手倒计时里摆过了：从发力那一拍接着播。
	if str(_wind.get(i, "")) == action: _act[i].age = float(_act[i].len) * float(RigMoves.STRIKE_AT.get(action, 0.0))
	_wind.erase(i)


## 核心正在倒计时的这一招，画面上用哪个动作（和打中事件里的选法一致）；没有前摇的给空。
## 通用招式动作换成这只虫自己身上部位的打法（按体形、个别虫名，2026-11-17）。
func _body_act(i: int, action: String) -> String:
	if action == "" or not rigs.has(i) or not is_instance_valid(rigs[i]): return action
	var species := str(_rig_src.get(i, ["", ""])[1]).replace("（异色）", "")
	# 出招按虫种归的体形（物品表 shape 加更正，和招名显示一致）；查不到才用骨架里写的体形（骨架的 motion 管走路样子，
	# 有的为了步态写成别的，比如蜈蚣写卷甲、龙虱写甲虫）。
	var kind := Motion.kind_for(species)
	return RigMoves.for_body(action, kind if kind != "" else Motion.kind(rigs[i]), species)


## 这一下出招用的是哪种按体形配命中特效的动作：sting（蜂蛰）、scorpion（蝎钳住再蛰）、clamp（颚夹）、lift（角挑）；别的给空。
const BODY_HIT_FX := {"wasp_sting": "sting", "wasp_flurry": "sting", "scorpion_sting": "scorpion", "stag_clamp": "clamp", "horn_lift": "lift",
	"beetle_ram": "ram", "beetle_bite": "bite", "bombard": "spray", "headstand_spray": "spray", "beetle_probe": "sting",
	"mantis_strike": "clamp", "mantis_clasp": "clamp", "mantis_pierce": "sting", "hopper_kick": "ram", "hopper_leap": "ram", "hopper_bite": "bite",
	"wing_beat": "ram", "scale_dust": "dust", "butterfly_sip": "sting",
	"dragon_dive": "bite", "ant_bite": "bite", "ant_spray": "spray", "earwig_pincer": "clamp", "spider_fang": "bite", "spider_pounce": "bite", "jump_pounce": "bite",
	"centipede_coil": "wrap", "buzz_ram": "ram",
	"swim_ram": "ram", "water_clasp": "clamp", "water_pierce": "sting", "strider_skim": "ram", "stick_lash": "ram", "roller_ram": "ram"}
## 远程的（喷、撒粉）还留着招式自己飞过去的那一段特效，只换命中那一下。
const BODY_RANGED_FX := ["spray", "dust"]
func _body_hit_fx(i: int, e: Dictionary) -> String:
	var move := str(e.get("move", ""))
	if move.is_empty(): move = "glow" if str(e.get("kind", "physical")) == "magic" else "bite"
	var action := _body_act(i, RigMoves.action_for(str(e.get("skill", "")), move))
	if not BODY_HIT_FX.has(action) or not Fx.has_sprite("hit_" + ("sting" if BODY_HIT_FX[action] in ["sting", "scorpion"] else str(BODY_HIT_FX[action]))): return ""
	return str(BODY_HIT_FX[action])


func _windup_action(skill: Dictionary, i: int = -1) -> String:
	var kind := str(skill.get("kind", "physical"))
	var move := str(skill.get("move", ""))
	var action := ""
	if kind == "special": action = RigMoves.action_for(str(skill.get("id", "")), "", str(skill.get("special", "")), "")
	elif kind in ["heal", "buff"]: action = ""
	elif move.is_empty(): action = RigMoves.action_for(str(skill.get("id", "")), "", "", "glow" if kind == "magic" else "pinch")
	else: action = RigMoves.action_for(str(skill.get("id", "")), move)
	action = _body_act(i, action)
	return action if RigMoves.STRIKE_AT.has(action) else ""


func _on_event(e: Dictionary, replaying: bool) -> void:
	var acts: Array = state.get("actors", [])
	var b := int(e.get("target", -1))
	if not replaying: _callout(e)
	# 对战流程的事件（核心在两步之间排队报出）：引草、换打法。
	if e.has("grass") and b >= 0:
		if b == 0 and str(e.grass) == "rally" and _pre_shown > 0:
			_pre_shown -= 1
		else: play_tease(b, str(GRASS_FX.get(str(e.grass), "spirit")))
		return
	if e.has("tactic") and b >= 0:
		var style_name := BattleText.playstyle(str(e.tactic))
		fx.play("switch", _pos(b), {"text": preload("res://runtime/localization.gd").t("battle.show.switch_style", {"style": style_name}), "scale": _size(b), "color": Color("ffd34a")})
		if not replaying: _say(Commentary.FUMI, talk.shout("switch", _clock, {"style": style_name}, true))
		return
	if e.has("passive_trigger"):
		var who := clampi(int(e.get("owner", 0)), 0, 1)
		var element := str(acts[who].get("element", "neutral")) if who < acts.size() else "neutral"
		fx.play("passive", _pos(who), {"text": BattleText.passive_name(str(e.passive_trigger)), "scale": _size(who), "color": Fx.element_color(element)})
		return
	# 粪球、狐火打中（没有出手方，和织网一样）：在挨打的虫身上放个命中特效，虫闪一下。
	if e.has("shot") and not e.has("attacker") and b >= 0 and b < acts.size():
		fx.play("shove" if str(e.shot) == "ball" else "flare", _pos(b), {"scale": _size(b)}); _hurt[b] = 0.25
		return
	# 织网的提示事件（没有出手方）：对方踩进网里被粘住。
	if e.get("web", false) and not e.has("attacker") and b >= 0 and b < acts.size():
		fx.play("web", _pos(b), {"scale": _size(b)}); fx.say(BattleText.ui("label_webbed"), _pos(b) + Vector2(0, -fx.unit), Color("f2f2f2"), 1.0)
		return
	if e.get("last_stand", false) and b >= 0:
		fx.play("glow", _pos(b), {"scale": _size(b)}); fx.say(BattleText.ui("label_last_stand"), _pos(b) + Vector2(0, -fx.unit), Color("ffd34a"), 1.3)
		return
	var a := int(e.get("attacker", -1))
	if a < 0 or b < 0 or a >= acts.size() or b >= acts.size(): return
	var pa := _pos(a); var pb := _pos(b)
	var kind := str(e.get("kind", "physical"))
	var move := str(e.get("move", ""))
	var label := "" if str(e.get("skill", "basic")) == "basic" else str(e.get("skill", ""))
	# 专属图优先，命中点留给它，不再叠体形命中图或通用火花。
	var landed: bool = not e.get("miss", false)
	var unique_fx := str(BattleSkills.UNIQUE_FX.get(label, ""))
	var unique_shown := landed and unique_fx != ""
	var body_fx := "" if unique_shown else _body_hit_fx(a, e)
	var skill_fx := unique_fx if unique_fx != "" else str(BattleSkills.CLASS_FX.get(label, ""))
	var has_skill_fx := landed and skill_fx != ""
	var suppress_move := has_skill_fx or (body_fx != "" and body_fx not in BODY_RANGED_FX)
	if has_skill_fx and body_fx == "":
		fx.play(skill_fx, pa, {"to": pb, "dir": (pb - pa).normalized() if pa.distance_to(pb) > 0.5 else Vector2.RIGHT, "scale": maxf(_size(a), _size(b))})
		if label in BattleSkills.SIGNATURE.values() and phase == "fight" and not skipping and _cooldown("signature%d" % a, 6.0):
			if camera.trigger("signature", (pa + pb) * 0.5): fx.play("slow", pb, {"cue": "bfx_slowmo"})
	var color := Fx.element_color(_skill_element(a, str(e.get("skill", ""))))
	var k := _size(a)
	if not label.is_empty(): fx.say(BattleText.skill_as(label, str(_rig_src.get(a, ["", ""])[1])), pa + Vector2(0, -fx.unit * 1.1 * k), Color("fff6dc"), 1.0, _skill_element(a, label))
	match kind:
		"heal":
			_set_act(a, "power"); fx.play("heal", pa, {"actor": a, "scale": k}); return
		"buff":
			# 悬停是飞在原地，别的增益照手法摆。
			_set_act(a, "fly" if str(e.get("skill", "")) == "悬停" else RigMoves.action_for(str(e.get("skill", "")), move, "", "power")); fx.play("buff", pa, {"actor": a, "scale": k}); return
		"special":
			# 特殊招（缩壳、卷球、静伏、假眼纹、织网、装死偷袭、断肢逃生、毒腺分泌、绝地反击、护肢、乘风）：各有动作和特效。
			var special := str(e.get("special", ""))
			_set_act(a, RigMoves.action_for(str(e.get("skill", "")), "", special, "harden"))
			fx.play(Fx.SPECIAL_FX.get(special, "buff"), pa, {"actor": a, "scale": k, "color": color, "dir": (pb - pa).normalized() if pb != pa else Vector2.RIGHT, "cue": str(Fx.SPECIAL_SOUNDS.get(special, ""))})
			if e.has("sever"):
				# 断肢逃生：自己甩掉一条足，往身后丢。
				fx.play("sever", pa, {"scale": k})
				_cut(a, e.sever, -Vector2.from_angle(float(acts[a].get("heading", 0.0))), pa, 0.0, replaying)
			return
		"debuff", "poison":
			var mfx := Fx.move_fx(move) if not move.is_empty() else ("spray" if kind == "poison" else "chirp")
			_set_act(a, RigMoves.action_for(str(e.get("skill", "")), move, "", mfx))
			if not suppress_move: fx.play(mfx, pa, {"to": pb, "color": color, "scale": k})
			if e.get("miss", false): _dodged(a, b, pa, pb, Fx.TRAVEL, replaying)
			else:
				fx.play("poison" if kind == "poison" else "debuff", pb, {"actor": b, "scale": _size(b), "delay": Fx.TRAVEL})
				if body_fx != "" and Fx.has_sprite("hit_" + body_fx): fx.play("hit_" + body_fx, pb, {"dir": (pb - pa).normalized(), "scale": _size(b), "delay": Fx.TRAVEL})
			return
	if move.is_empty(): move = "glow" if kind == "magic" else "bite"
	var mfx2 := Fx.move_fx(move)
	var ranged := mfx2 in Fx.RANGED
	_set_act(a, RigMoves.action_for(str(e.get("skill", "")), move))
	if not suppress_move: fx.play(mfx2, pa, {"to": pb, "color": color, "scale": k})
	var delay := Fx.TRAVEL if ranged else 0.0
	if e.get("miss", false):
		_dodged(a, b, pa, pb, delay, replaying)
		return
	var dmg := float(e.get("damage", 0.0))
	var hp_max := float(acts[b].get("stats", {}).get("血量", 100.0))
	var hit_at := pb - (pb - pa).normalized() * fx.unit * 0.25 * _size(b)
	var adv := BattleLog.advantage(e, state)
	if dmg > 0.0:
		var heavy := dmg > hp_max * 0.12
		if e.get("critical", false):
			if body_fx != "":
				# 按体形出招的会心一击：放大一号的自己的命中特效，不放大星（大星会把两只虫都盖住）。
				var poison_crit: bool = e.get("poisoned", false) or str(e.get("element", "")) == "毒"
				if body_fx == "scorpion": fx.play("hit_clamp", hit_at, {"dir": (pb - pa).normalized(), "scale": _size(b) * 1.15})
				var crit_name := ("hit_sting_poison" if poison_crit else "hit_sting") if body_fx in ["sting", "scorpion"] else "hit_" + body_fx
				fx.play(crit_name, hit_at, {"delay": delay, "dir": (pb - pa).normalized(), "scale": _size(b) * 1.15, "tier": "heavy"})
			elif not unique_shown: fx.play("crit", hit_at, {"delay": delay, "color": color, "scale": _size(b), "dir": (pb - pa).normalized()})
			_moment("crit", hit_at, 3.0 + (1.0 if adv > 1.01 else 0.0) + dmg / hp_max * 3.0, replaying)
			if not replaying: _say(Commentary.FUMI, talk.shout("crit", _clock))
		else:
			# 新做法按伤害分档：擦边、小招（不到血量 4%）是轻档，其余普通命中是中档（重击 heavy 也算中档）。
			var tier := "light" if dmg < hp_max * 0.04 else "medium"
			if body_fx != "":
				var poison_hit: bool = e.get("poisoned", false) or str(e.get("element", "")) == "毒"
				if body_fx == "scorpion": fx.play("hit_clamp", hit_at, {"dir": (pb - pa).normalized(), "scale": _size(b)})
				var hit_name := ("hit_sting_poison" if poison_hit else "hit_sting") if body_fx in ["sting", "scorpion"] else "hit_" + body_fx
				fx.play(hit_name, hit_at, {"delay": delay, "dir": (pb - pa).normalized(), "scale": _size(b), "tier": tier})
			elif not unique_shown: fx.play("heavy" if heavy else "hit", hit_at, {"delay": delay, "color": color, "scale": _size(b), "dir": (pb - pa).normalized(), "tier": tier})
			if not replaying: replay.mark(_clock, "hit", 1.0 + dmg / hp_max * 5.0, hit_at)
		if adv > 1.01:
			fx.play("super", hit_at, {"delay": delay, "color": color, "scale": _size(b)})
			if not replaying and not e.get("critical", false): _say(Commentary.FUMI, talk.shout("advantage", _clock))
		elif not replaying and ranged: _say(Commentary.FUMI, talk.shout("ranged", _clock))
		if e.has("mitigation"): fx.play("block", pb, {"dir": (pb - pa).normalized(), "delay": delay, "scale": _size(b)})
		_hurt[b] = 0.25
		# 新做法：受击挤压回弹，轻档压得浅，暴击压得深。
		if feel_new: _squash[b] = {"age": 0.0, "k": 1.3 if e.get("critical", false) else (0.5 if dmg < hp_max * 0.04 else 1.0)}
		var hp_ratio_a := float(acts[a].get("hp", 0)) / maxf(1.0, float(acts[a].get("stats", {}).get("血量", 1.0)))
		if not replaying and hp_ratio_a < 0.2 and heavy: _say(Commentary.FUMI, talk.shout("comeback", _clock))
	# 招表带来的后果：吸血的光点飞回来、打中带毒、咬到毒腺自己中毒、回马枪和借力的反击。
	if float(e.get("drain", 0.0)) > 0.0: fx.play("drain", pb, {"to": pa, "delay": delay + 0.1, "scale": k})
	if e.get("poisoned", false) and body_fx == "": fx.play("poison", pb, {"actor": b, "scale": _size(b), "delay": delay + 0.15})
	if e.get("gland", false): fx.play("poison", pa, {"actor": a, "scale": k, "delay": delay + 0.2})
	if e.get("counter_turn", false) or e.get("counter_flip", false): fx.play("counter", pb, {"scale": _size(b), "delay": delay})
	if e.has("flip"):
		fx.play("flip", pb, {"delay": delay, "scale": _size(b)})
		fx.play("dizzy", pb, {"actor": b, "off": Vector2(0, -fx.unit * 0.6 * _size(b)), "delay": delay + 0.5, "scale": _size(b)})
		_flip_age[b] = 0.0
		_moment("flip", pb, 3.0, replaying)
		if not replaying: _say(Commentary.FUMI, talk.shout("butt_flip" if move in ["horn", "ram", "uplift", "heavy_horn", "toss"] else "flip", _clock, {}, true))
	if e.has("sever"):
		fx.play("sever", pb, {"dir": (pb - pa).normalized(), "delay": delay, "scale": _size(b)})
		_cut(b, e.sever, (pb - pa).normalized(), pb, delay, replaying)
		_moment("sever", pb, 4.0, replaying)
		if not replaying: _say(Commentary.FUMI, talk.shout("sever", _clock, {}, true))


## 断肢（2026-11-10 接回新骨架）：骨架把断的部位复制一块，从断口喷体液、断块飞出去落地；这个部位之后一直不显示。
## 回放、已经断过的只记下不显示，不再飞一块（盆底那块还在）。
func _cut(i: int, cut: Dictionary, away: Vector2, at: Vector2, delay: float, replaying: bool) -> void:
	if not rigs.has(i): return
	var tag := str(cut.get("part", "")) + ":" + str(cut.get("key", ""))
	var rig = rigs[i]
	if replaying or rig.severed.has(tag):
		rig.severed[tag] = true
		return
	var piece: Node2D = rig.cut_off(str(cut.get("part", "")), str(cut.get("key", "")), debris)
	fx.play("gore", piece.position if piece != null else at, {"delay": delay, "scale": _size(i)})
	if piece != null: fx.throw_piece(piece, away, _size(i))


func _dodged(_a: int, b: int, pa: Vector2, pb: Vector2, delay: float, replaying: bool) -> void:
	_set_act(b, "dodge")
	_trail_until[b] = _anim + 0.35
	fx.play("dodge", pb, {"dir": (pb - pa).normalized(), "delay": delay * 0.5, "scale": _size(b)})
	if not replaying:
		replay.mark(_clock, "dodge", 1.0, pb)
		if b == 0 or randf() < 0.5: _say(Commentary.FUMI, talk.shout("dodge", _clock))


func _moment(kind: String, at: Vector2, score: float, replaying: bool) -> void:
	if not replaying: replay.mark(_clock, kind, score, at)
	if camera.trigger(kind, at) and kind != "final": fx.play("slow", at)


func _skill_element(i: int, skill_id: String) -> String:
	var acts: Array = state.get("actors", [])
	if i < 0 or i >= acts.size(): return "neutral"
	for s in acts[i].get("skills", []):
		if str(s.get("id", "")) == skill_id: return str(s.get("element", "neutral"))
	return "neutral"


## 快照前后对比：翻倒后起身、血量见底（最后一击）。
func _transitions(old: Dictionary) -> void:
	var now: Array = state.get("actors", [])
	if phase == "fight": _read_alarm(now)
	var before: Array = old.get("actors", [])
	for i in mini(now.size(), before.size()):
		var was := float(before[i].get("ai", {}).get("flipped", 0.0))
		var is_now := float(now[i].get("ai", {}).get("flipped", 0.0))
		if was > 0.0 and is_now <= 0.0 and float(now[i].get("hp", 0)) > 0.0 and not skipping:
			fx.play("rise", _pos(i), {"scale": _size(i)})
			_say(Commentary.FUMI, talk.shout("right", _clock))
		if float(before[i].get("hp", 1)) > 0.0 and float(now[i].get("hp", 1)) <= 0.0 and _winner < 0:
			# 双倒：这一步两只都倒下，给了 draw_winner 就按它收尾（输的是另一只）。
			var both_down: bool = now.size() > 1 and float(now[1 - i].get("hp", 1)) <= 0.0
			_finish(1 - draw_winner if both_down and draw_winner in [0, 1] else i)
	var result: Dictionary = state.get("result", {})
	if _winner < 0 and not result.is_empty() and phase == "fight":
		battle_log.consume([], state, 0.0)
		if str(result.get("reason", "")) == "withdrawn" and now.size() >= 2:
			_recall(1 if str(result.get("winner", "")) == str(now[0].get("id", "")) else 0)
			return
		_finish(1 - battle_log.winner if battle_log.winner >= 0 else 1)


## 收虫（对战流程）：一只手把虫收走，这一对算输；不慢放、不回放，直接看战报。
func _recall(side: int) -> void:
	_winner = 1 - side; _withdrawn = side
	phase = "ending"; _end_age = 0.0
	_final_state = state
	fx.play("recall", _pos(side), {"scale": _size(side)})
	plates.leave(side)
	_say(Commentary.FUMI, talk.shout("recall", _clock, {}, true))
	_refresh_buttons()


## 关键事件的提示条（被动触发、断肢、掀翻、闪开、暴击、累了等；句子沿用斗虫策略深化定的 callout_for）。
func _callout(e: Dictionary) -> void:
	var c: Dictionary = BattleText.callout(e)
	if c.is_empty(): return
	# 同一对里同一种提示只出一次（主管 2026-11-11：提示条太多太挤）；“累了”“缓过来了”这类按整句算同一种。
	if _callout_seen.has(str(c.text)): return
	_callout_seen[str(c.text)] = true
	# 同一时刻只显示一条，新的顶掉旧的（主管 2026-11-11：暴击时两条提示条压在虫身上）。
	_callouts = [{"text": str(c.text), "good": bool(c.get("good", true)), "life": CALLOUT_TIME}]


func _finish(loser: int) -> void:
	_winner = 1 - loser
	phase = "ending"; _end_age = 0.0
	_final_state = state
	var p := _pos(loser)
	# 终结特效按攻击方（赢的一方）的系：甲六角甲纹、刃交叉刀光、翅旋风、毒毒泡、无系星芒。输的一方顺着这一击被顶开。
	var acts: Array = state.get("actors", [])
	var element := str(acts[_winner].get("element", "neutral")) if _winner < acts.size() else "neutral"
	_knock[loser] = (p - _pos(_winner)).normalized() if _winner < acts.size() and p.distance_to(_pos(_winner)) > 0.5 else Vector2.DOWN
	fx.play("final", p, {"scale": _size(loser), "color": Fx.element_color(element), "text": element, "dir": _knock[loser]})
	_jingle("bt_finish")
	replay.mark(_clock, "final", 5.0, p)
	camera.trigger("final", p)
	_say(Commentary.FUMI, talk.shout("final_player" if _winner == 0 else "final_rival", _clock, {"a": shown_name(0), "b": shown_name(1)}, true))
	_refresh_buttons()


# ---------- 每帧 ----------

func _process(delta: float) -> void:
	var real := clampf(delta, 0.0, 0.1)
	_real += real
	for staged in _stage_rigs.values(): staged.visible = not lots.active() # 抽签放着时台上的虫先不露面
	if lots.active() and lots.advance(real) and sound_enabled and has_node("/root/Audio"): get_node("/root/Audio").sfx("ui_click") # 指针停住那一下
	coach.advance(real)
	if _switch_open:
		_switch_t += real
		for b in _dyn:
			if is_instance_valid(b) and b.has_meta("tactic"): b.queue_redraw()
		_switch_dim.queue_redraw()
	fx.feel_new = feel_new; camera.feel_new = feel_new; camera.shake_scale = shake_scale; fx.zoom_comp = camera.zoom
	fx.tick_real(real)
	camera.step(real)
	var k := 0.0 if paused else time_scale * camera.speed
	var step := real * k
	if fx.freeze > 0.0: step = 0.0
	_anim += step
	fx.advance(real * 0.6 if fx.freeze > 0.0 else step)
	venue.advance(real)
	if feel_new:
		# 冲击量：命中给的档位冲击量，加上其他特效原来写的震屏像素折算过来（小招几乎不动）。
		camera.add_trauma(fx.trauma_add + fx.shake / 30.0); fx.trauma_add = 0.0; fx.shake = 0.0
	else:
		camera.shake = maxf(camera.shake, fx.shake); fx.shake = 0.0; fx.trauma_add = 0.0
	for i in _squash: _squash[i].age = float(_squash[i].age) + step
	for i in _act: _act[i].age += step * _status_pace(i) # 减速、累了招式动作放慢（只是画面上的动作，出手时机照核心的）
	for i in _hurt: _hurt[i] = maxf(0.0, _hurt[i] - step)
	for key in _cool: _cool[key] = maxf(0.0, _cool[key] - step)
	if _bubble.has("age"): _bubble.age += real
	for c in _callouts: c.life -= real
	_callouts = _callouts.filter(func(c): return c.life > 0.0)
	if _intro_t >= 0.0: _intro_step(real)
	elif _lead > 0.0:
		_lead -= real
		if _lead <= 0.0: _after_intro()
	elif phase == "fight":
		_fight_age += real
		_tell_rival_style()
	_phases(real)
	if not state.is_empty(): _pose_all(step)
	elif phase == "dispatch": _pose_stage()
	if _sig() != _button_sig: _refresh_buttons()
	_follow()
	fx.view_zoom = camera.total_zoom()
	stage.transform = camera.transform(size * 0.5)
	fx.label_top = (stage.transform.affine_inverse() * Vector2(0.0, _plate_rect(0).end.y + 12.0)).y
	rings.queue_redraw(); aura.queue_redraw()
	hud.queue_redraw()


func _phases(real: float) -> void:
	match phase:
		"ending":
			_end_age += real
			if _withdrawn >= 0:
				if _end_age >= 1.4: _show_report()
				return
			if _end_age >= 1.0 and not _posed:
				_posed = true
				fx.play("pose", _pos(_winner), {"actor": _winner, "dur": 2.4, "scale": _size(_winner)})
				if venue.has_crowd():
					if _winner == 0: venue.cheer(); fx.play("cheer", Vector2(size.x * 0.5, size.y * 0.16))
					else: venue.sigh(); fx.play("sigh", Vector2(size.x * 0.5, size.y * 0.16))
				if venue_kind == "festival" and _winner == 0: fx.play("confetti", Vector2(size.x * 0.5, 0))
				var after: String = talk.rival_line("lose" if _winner == 0 else "win")
				if not after.is_empty(): _say(shown_name(1) if venue_kind == "spar" else "", after)
			# 胜利画面：终结动画演完放全屏胜利画面，放完（_on_cutscene_done）再回放；跳过整场时不放，照旧 3.4 秒回放。
			if _end_age >= VICTORY_AT and not _victory_shown and not skipping and _winner >= 0:
				_victory_shown = true
				var acts: Array = state.get("actors", [])
				var id := str(acts[_winner].get("id", "")) if _winner < acts.size() else ""
				cutscene.sound_enabled = sound_enabled
				_jingle("bt_win" if _winner == 0 else "bt_lose")
				var won := {"name": names[_winner], "nick": nicks[_winner], "element": str(acts[_winner].get("element", "neutral")) if _winner < acts.size() else "neutral",
					"level": int(content_visuals.get("levels", {}).get(id, 0)), "rig": str(content_visuals.get("rigs", {}).get(id, DEFAULT_RIG))}
				won.merge(_tag_of(id))
				cutscene.start_victory(won, size)
			if cutscene.kind == "victory": cutscene.advance(real)
			elif _end_age >= 3.4 and not _victory_shown: _start_replay()
		"replay":
			_replay_t += real * REPLAY_SPEED
			var frames: Array = _clip.get("frames", [])
			var t0 := float(frames[0].t) if not frames.is_empty() else 0.0
			while _replay_i < frames.size() and float(frames[_replay_i].t) - t0 <= _replay_t:
				var f: Dictionary = frames[_replay_i]
				state = f.state
				for e in f.events: _on_event(e, true)
				_replay_i += 1
			if frames.is_empty() or (_replay_i >= frames.size() and _replay_t > float(frames[-1].t) - t0 + 0.8):
				_show_report()
		"report":
			pass


func _start_replay() -> void:
	replay.finish()
	_clip = replay.best()
	if _clip.is_empty() or _clip.frames.is_empty():
		_show_report(); return
	phase = "replay"
	for i in 2: plates.settle(i) # 体力跳回那一段开头的数：状态栏直接对齐，不当成回血
	_replay_i = 0; _replay_t = 0.0
	_flip_age.clear(); _act.clear(); _hurt.clear(); _prev.clear(); _trail.clear(); _posed = false
	for r in rigs.values(): r.reset_blend()
	fx.clear(true); fx.sound_db = -5.0
	camera.reset()
	fx.play("rewind", _center())
	_refresh_buttons()


func _show_report() -> void:
	phase = "report"
	state = _final_state
	for i in 2: plates.settle(i)
	fx.sound_db = 0.0
	camera.reset()
	_act.clear(); _prev.clear(); _trail.clear()
	for r in rigs.values(): r.reset_blend()
	if _withdrawn < 0: _flip_age[1 - _winner] = 9.0 # 输的一方已经躺着，不再重播掀飞
	_posed = true
	fx.play("pose", _pos(_winner), {"actor": _winner, "dur": 3.0, "scale": _size(_winner)})
	_report = _report_lines()
	_report_who = Commentary.REIJI if talk.announced() else ""
	_refresh_buttons()
	finished.emit()


## 战报内容：最上面是接入方给的几句（谁留台、整场结果）；斗虫馆、大会是榊怜司的战报，其他场合是会话给的战后小结。
func _report_lines() -> Array[String]:
	var out: Array[String] = []
	for s in report_extra: out.append(str(s))
	if talk.announced():
		out.append_array(talk.report(battle_log, [shown_name(0), shown_name(1)]))
		if str(pair_report.get("tip", "")) != "": out.append(BattleText.ui("report_tip", {"tip": str(pair_report.tip)}))
	elif not pair_report.is_empty():
		out.append(BattleText.ui("report_head", {"result": BattleText.ui("result_won" if pair_report.get("won", false) else ("result_draw" if pair_report.get("draw", false) else "result_lost")), "headline": str(pair_report.get("headline", ""))}))
		if str(pair_report.get("why", "")) != "": out.append(str(pair_report.why))
		for r in pair_report.get("reasons", []).slice(0, 3): out.append("· " + str(r))
		if str(pair_report.get("tip", "")) != "": out.append(BattleText.ui("report_tip", {"tip": str(pair_report.tip)}))
	return out


## 派虫时台上的虫：站在自己那边，面朝对面，待机。
func _pose_stage() -> void:
	var stage_list: Array = dispatch_info.get("stage", [{}, {}])
	for i in _stage_rigs:
		var rig = _stage_rigs[i]
		var entry: Dictionary = stage_list[i] if i < stage_list.size() else {}
		rig.rotation = (0.0 if i == 0 else PI) + PI * 0.5
		rig.pose("idle", _real + i * 0.7)
		rig.scale = Vector2.ONE * Fit.scale_for(rig, _body_px(float(entry.get("size", 1.0))))
		rig.position = _stage_pos(i)
		_contain(rig)


## 盆底内圈是硬边界（主管 2026-11-11 定）：整只虫（每张部件图的四个角，含张开的颚、腿、展开的翅、触角）都要在盆底平面里，
## 哪个角出了界就把整只往里推回来；掀翻、击退、冲撞的位移都在这之前加好了，所以都越不过去。只改画面位置，不改核心。
func _contain(rig) -> void:
	var c := _center()
	var lim := _floor_r()
	var ax := _aspect()
	var parts: Array = rig.find_children("*", "Sprite2D", true, false)
	if parts.is_empty(): return
	for _round in 3:
		var to_stage: Transform2D = rig.get_parent().get_global_transform().affine_inverse()
		var far := 0.0
		var out := Vector2.ZERO
		for sp in parts:
			if not sp.is_visible_in_tree() or sp.texture == null: continue
			var t: Transform2D = to_stage * sp.get_global_transform()
			var rect: Rect2 = sp.get_rect()
			for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
				var q: Vector2 = t * corner - c
				q.x /= ax # 椭圆的打斗区按横向比例压成圆来比
				var d := q.length()
				if d > far:
					far = d; out = q / maxf(d, 0.001)
		if far <= lim: return
		rig.position -= Vector2(out.x * ax, out.y) * (far - lim + 0.5)


func _say(who: String, text: String) -> void:
	# 片山文的旁白解说不要了（用户 2026-11-11：“这个旁白解说不要了，这个解说不太行”）；对手村民说话、操作提示照旧，赛后榊怜司战报照旧。
	if text.is_empty() or who == Commentary.FUMI: return
	_bubble = {"who": who, "text": text, "age": 0.0}


# ---------- 骨架摆姿 ----------

func _apply_pose(rig, action: String, t: float, step: float) -> void:
	if rig.blend_enabled and step > 0.0: rig.pose_blended(action, t, step)
	else: rig.pose(action, t)


func _pose_all(step: float) -> void:
	var actors: Array = state.get("actors", [])
	var ppu := _ppu()
	for i in actors.size():
		if not rigs.has(i): continue
		var actor: Dictionary = actors[i]
		var rig = rigs[i]
		var ai: Dictionary = actor.get("ai", {})
		var pos := _pos(i)
		var heading := float(actor.get("heading", 0.0))
		var forward := Vector2.from_angle(heading)
		var offset := Vector2.ZERO
		var lift := 0.0
		var speed := 0.0
		var turn := 0.0
		var veer := 0.0 # 带方向的转向快慢（弧度每秒，正是往右转）
		if _prev.has(i) and step > 0.0:
			speed = pos.distance_to(_prev[i].pos) / step / ppu / maxf(melee_range, 0.01)
			veer = angle_difference(float(_prev[i].heading), heading) / step
			turn = absf(veer)
		# 步子跟着实际走过的路和转过的角度走；转弯时外侧足迈大步；头一直盯着对手。
		_gait[i] = float(_gait.get(i, 0.0)) + (speed * 0.9 + turn * 0.22) * step * _status_pace(i) # 减速、累了步子放慢
		rig.set_meta("turn", clampf(veer / 3.0, -1.0, 1.0))
		var gap := 99.0
		if actors.size() > 1 and rigs.has(1 - i):
			var to_other := _pos(1 - i) - pos
			gap = (_base_pos(1 - i) - _base_pos(i)).length() / ppu / maxf(melee_range, 0.01) # 按核心距离算，不算贴身推开
			rig.set_meta("look", rad_to_deg(angle_difference(heading, to_other.angle())))
		_prev[i] = {"pos": pos, "heading": heading}
		rig.rotation = heading + PI * 0.5
		rig.set_meta("alive_world_pos", pos)
		var down := float(actor.get("hp", 0.0)) <= 0.0 and not (i == _winner and i == draw_winner)
		var energy_ratio := float(actor.get("energy", 1.0)) / maxf(_energy_max[i], 0.01)
		var tired := energy_ratio < TIRED and not down
		var act: Dictionary = _act.get(i, {})
		var acting := not act.is_empty() and float(act.age) < float(act.len)
		var other: Dictionary = actors[1 - i].get("ai", {}) if actors.size() > 1 else {}
		var holding := float(other.get("held", 0.0)) > 0.0 and int(other.get("held_by", -1)) == i
		var trailing := false
		# 试探期的周旋：闲着（没出招、没前摇、没被夹住、没翻倒、没累）时做侧移、虚扑、威吓；偏移叠在画面位置上。
		var idle_now: bool = phase == "fight" and _gong and not skipping and _winner < 0 and _clock < probe_seconds and not down and not acting and not tired \
			and ai.get("strike", {}).is_empty() and float(ai.get("flipped", 0.0)) <= 0.0 and float(ai.get("held", 0.0)) <= 0.0 and not holding and str(ai.get("intent", "")) != "pounce"
		var feint := _feint_step(i, idle_now, gap, step)
		if float(feint.fwd) != 0.0 or float(feint.side) != 0.0:
			offset += (forward * float(feint.fwd) + forward.orthogonal() * float(feint.side)) * _body_px(_size(i))
		# 飞猎类飞着的时候垫一层很轻的翅膀嗡声，落地、倒下、打完、快进时停。
		_wing_hum(i, bool(ai.get("cruising", false)) and not down and phase == "fight" and not skipping)
		if down or float(ai.get("flipped", 0.0)) > 0.0:
			var age := float(_flip_age.get(i, 0.0)); _flip_age[i] = age + step
			# 最后一击：输的一方顺着这一击被顶开（缓出），之后就躺在那里；碰到打斗区边就停（下面 _contain）。
			if down and _knock.has(i): offset += _knock[i] * fx.unit * KNOCK_OFF * Fx._out(age / InsectRig.TOSS)
			if age < InsectRig.TOSS:
				_apply_pose(rig, "toss", age, step); offset.y -= sin(age / InsectRig.TOSS * PI) * fx.unit * 0.3
			elif down: _apply_pose(rig, "dead", age - InsectRig.TOSS, step)
			else: _apply_pose(rig, "on_back", age, step)
		elif _flip_age.has(i) and float(_flip_age[i]) >= 0.0:
			_flip_age[i] = -InsectRig.RIGHT; _apply_pose(rig, "right", 0.0, step)
		elif float(_flip_age.get(i, 0.0)) < 0.0:
			_flip_age[i] = float(_flip_age[i]) + step
			_apply_pose(rig, "right", InsectRig.RIGHT + float(_flip_age[i]), step)
			if float(_flip_age[i]) >= 0.0: _flip_age.erase(i)
		elif phase in ["ending", "report"] and i == _winner and _posed:
			_apply_pose(rig, "pose", _anim, step)
		elif phase in ["ending", "report"] and i != _winner and _winner >= 0:
			# 输了没倒下（收虫、判输）：缩低、触角后贴，倒退两步再掉头背过去（2026-11-17 虫子动作四点②）。
			_apply_pose(rig, "retreat", _end_age, step)
		elif float(ai.get("held", 0.0)) > 0.0: _apply_pose(rig, "struggle", _anim, step)
		elif holding: _apply_pose(rig, "clamp", _anim, step)
		elif not acting and not ai.get("strike", {}).is_empty() and _windup_action(ai.strike.get("skill", {}), i) != "":
			# 前摇：核心的出手倒计时走到哪，前摇就摆到哪；倒计时结束打中事件到，从发力那一拍接着播。
			var wind := _windup_action(ai.strike.skill, i)
			var total := maxf(Tactics.strike_time(ai.strike.skill), 0.01)
			var wu := clampf(1.0 - float(ai.strike.get("t", 0.0)) / total, 0.0, 1.0)
			_apply_pose(rig, wind, RigMoves.length(wind) * float(RigMoves.STRIKE_AT[wind]) * wu, step)
			_wind[i] = wind
			# 最后一击前：对方体力不到 BRINK 时一蓄力就慢放推近（这一下不一定打死，打不死就照常回来）。
			if phase == "fight" and not skipping and actors.size() > 1 and _winner < 0:
				var them: Dictionary = actors[1 - i]
				if float(them.get("hp", 0.0)) / maxf(1.0, float(them.get("stats", {}).get("血量", 1.0))) < BRINK and _cooldown("brink", 1.5):
					if camera.trigger("brink", (pos + _pos(1 - i)) * 0.5): fx.play("slow", pos)
			# 新做法：出招前身子往后缩一点蓄力（重招缩得多），用缓动。
			if feel_new:
				var pull := WIND_PULL.x if float(RigMoves.REACH.get(wind, 0.0)) >= 0.3 else WIND_PULL.y
				offset -= forward * _body_px(_size(i)) * pull * float(Tween.interpolate_value(0.0, 1.0, wu, 1.0, Tween.TRANS_QUAD, Tween.EASE_OUT))
		elif acting:
			_apply_pose(rig, str(act.action), float(act.age), step)
			var u := float(act.age) / float(act.len)
			var reach := float(RigMoves.REACH.get(str(act.action), 0.0)) * _body_px(1.0) / 0.7 # 和改布局前一样按虫身算
			offset += forward * reach * sin(clampf(u, 0.0, 1.0) * PI)
			trailing = str(act.action) in ["dodge", "butt", "stab"]
		elif str(ai.get("intent", "")) == "pounce" and str(ai.get("phase", "")) == "windup": _apply_pose(rig, "crouch", _anim, step)
		elif str(ai.get("intent", "")) == "pounce":
			var flyer: bool = not rig.layout.is_empty() and bool(rig.layout.get("wings_spread", false))
			_apply_pose(rig, "fly" if flyer else "leap", _anim, step)
			lift = 0.2 * sin(clampf((float(ai.get("age", 0.0)) - float(ai.get("windup", 0.0))) / 0.45, 0.0, 1.0) * PI)
			trailing = true
			if _cooldown("leap%d" % i, 0.8): fx.play("fly" if flyer else "dash", pos, {"dir": forward, "scale": _size(i)})
		elif bool(ai.get("cruising", false)) and float(ai.get("swoop", 0.0)) <= 0.0 and not rig.layout.is_empty():
			# 会飞的类平时飞着（常态飞行：飞猎、蝶蛾、蜂）：摆飞行的姿势、扇翅膀；放大、影子落远、上下浮动见下面 _alt。
			_apply_pose(rig, "hover", _anim + i * 0.7, step)
		elif speed > DASH_SPEED:
			_apply_pose(rig, "dash", _anim, step); trailing = true
			if _cooldown("dash%d" % i, 0.9): fx.play("dash", pos, {"dir": forward, "scale": _size(i)})
		elif tired: _apply_pose(rig, "tired", _anim, step)
		elif str(feint.pose) == "threat": _apply_pose(rig, "threat", float(feint.t), step)
		elif str(feint.pose) == "crawl":
			_gait[i] = float(_gait[i]) + step * 2.4 # 侧移、虚扑时腿跟着快步倒
			_apply_pose(rig, "crawl", float(_gait[i]), step)
			if str(feint.kind) == "lunge" and float(feint.t) < 0.1 and _cooldown("probe%d" % i, 1.5): fx.play("dash", pos, {"dir": forward, "scale": _size(i)})
		elif speed > 0.15 or turn > 0.8: _apply_pose(rig, "crawl", float(_gait[i]), step)
		elif gap < STANDOFF and phase == "fight":
			# 贴近了又没动手：撑高身子对峙（张颚、举镰、展翅，按体形）。
			_stand[i] = float(_stand.get(i, 0.0)) + step
			_apply_pose(rig, "threat", float(_stand[i]), step)
		else: _apply_pose(rig, "idle", _anim, step)
		if not (gap < STANDOFF and speed <= 0.15 and turn <= 0.8): _stand.erase(i)
		if ai.get("strike", {}).is_empty() and not acting: _wind.erase(i)
		if turn > TURN_RATE and not down and _cooldown("turn%d" % i, 1.0): fx.play("turn", pos, {"scale": _size(i)})
		if tired and _cooldown("tired%d" % i, 2.2):
			fx.play("tired", pos, {"actor": i, "dir": forward, "scale": _size(i)})
			if phase == "fight": _say(Commentary.FUMI, talk.shout("tired", _clock))
		var hurt := float(_hurt.get(i, 0.0))
		rig.body.modulate = Color(1.0 + hurt * 4.0, 1.0 + hurt * 4.0, 1.0 + hurt * 4.0) if hurt > 0.0 and not down else Color.WHITE
		if hurt > 0.0:
			if feel_new: offset -= forward * fx.unit * KNOCK_BACK * pow(hurt / 0.25, 2.0) # 新做法：被打退一下再缓缓回位（缓动，不匀速）
			else: offset -= forward * hurt * fx.unit * 0.3
		_base_scale[i] = Fit.scale_for(rig, _body_px(_size(i)))
		rig.scale = Vector2.ONE * float(_base_scale[i]) * (1.0 + lift) # 累了缩低、定身时挣扎的抖在 _update_status 里
		if feel_new and _squash.has(i):
			# 受击挤压回弹：横向拉宽、纵向压扁，SQUASH_TIME 秒内带一点回弹恢复（TRANS_BACK、EASE_OUT）。
			var sq: Dictionary = _squash[i]
			if float(sq.age) >= SQUASH_TIME: _squash.erase(i)
			else:
				var left := float(Tween.interpolate_value(1.0, -1.0, float(sq.age), SQUASH_TIME, Tween.TRANS_BACK, Tween.EASE_OUT))
				rig.scale *= Vector2.ONE + (SQUASH - Vector2.ONE) * left * float(sq.k)
		# 飞在空中（2026-11-12 用户：飞的和地面的要一眼分得开）：虫身放大、上下浮动、影子落在屏幕下方远处、变小变淡；
		# 出手俯冲时很快落到地上（影子贴回脚下），打完慢慢升回空中。
		var up := 1.0 if bool(ai.get("cruising", false)) and float(ai.get("swoop", 0.0)) <= 0.0 and not down and float(ai.get("flipped", 0.0)) <= 0.0 else 0.0
		var was := float(_alt.get(i, up))
		var alt := move_toward(was, up, step * (5.0 if up < was else 1.4))
		_alt[i] = alt
		var drop := 0.0
		if alt > 0.001:
			rig.scale *= 1.0 + FLY_SCALE * alt
			var bob := sin(_anim * 2.4 + i) * _body_px(_size(i)) * 0.05 * alt
			offset.y -= bob
			drop = _body_px(_size(i)) * FLY_SHADOW * alt + bob
			rig.shadow.position = Vector2(0.0, drop).rotated(-rig.rotation) / maxf(absf(rig.scale.x), 0.001)
			rig.shadow.scale = Vector2.ONE * (1.0 - 0.3 * alt); rig.shadow.modulate.a = 1.0 - 0.4 * alt
		_drop[i] = drop
		rig.z_index = 6 if alt > 0.3 else 0 # 飞在空中的画在地面虫上面
		rig.position = pos + offset
		if i == _withdrawn:
			var gone := clampf((_end_age - 0.35) / 0.5, 0.0, 1.0)
			rig.modulate.a = 1.0 - gone
			rig.position.y -= gone * fx.unit * 1.5
		else:
			_contain(rig)
			# 钻进土里看不见；憋气潜下去、合翅隐身时只剩个淡影（专属招的新机制，先用淡出表现）。
			var states: Dictionary = actor.get("effects", {})
			var seen := 0.0 if states.has("钻地") else (0.3 if states.has("潜水") else (0.35 if states.has("隐身") else 1.0))
			rig.modulate.a = move_toward(rig.modulate.a, seen, step * 5.0)
		fx.track(i, pos)
		_update_status(i, rig, actor) # 会挪一点位置、缩一点大小（挣扎的抖、累了缩下去），所以排在拖影、描边前面
		_update_trail(i, rig, trailing)
		_update_evade(i, rig)
		_update_halo(i, rig)


## 对方的打法是暗中选的：开打一秒后在提示条里说一次（原来写在名牌下面那行小字里，2026-11-11 那行去掉了）。
func _tell_rival_style() -> void:
	if _rival_style_told or not _gong or _fight_age <= 1.0: return
	_rival_style_told = true
	var acts: Array = state.get("actors", [])
	if acts.size() < 2 or not acts[1].get("tactic", {}) is Dictionary: return
	var ps := str(acts[1].get("tactic", {}).get("id", ""))
	if ps != "": _callouts = [{"text": BattleText.ui("rival_tactic", {"name": BattleText.playstyle(ps)}), "good": false, "life": 2.6}]


## 镜头（2026-11-12 用户看视频后要求：原来一直拉近到两只虫身边，整个斗虫台看不到，台子白设计了）：
## 开打头 CAM_OPEN 秒给全景，看清整个台子；两只缠斗（离得近）时拉近，最多 CAM_CLOSE 倍，周围还留一截台子；
## 拉开距离、绕走、远程出招、场上有投射物或臭气团时拉远，同时看得到两只和台子。拉远时画面中心往台子中心挪。
## 怎么拉都保证两只（整只外框）留在画面里；变化由 battle_camera.gd 的跟拍缓动（FOLLOW_EASE）做平滑。派虫、战报、跳过时不跟。
const CAM_OPEN := 2.2
const CAM_CLOSE := 1.55
var _cam_near := 0.0 ## 平滑过的“缠斗程度”（0 拉远看全场，1 拉近看缠斗），免得距离一抖镜头跟着抖
func _follow() -> void:
	var on: bool = phase in ["prefight", "fight", "ending", "replay"] and not skipping and rigs.has(0) and rigs.has(1) and not state.is_empty()
	if not on:
		camera.unfollow(); _cam_near = 0.0; return
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for i in 2:
		var rig = rigs[i]
		var k := float(_base_scale.get(i, rig.scale.x))
		var half := Fit.longest(rig) * k * 0.55
		lo = Vector2(minf(lo.x, rig.position.x - half), minf(lo.y, rig.position.y - half))
		hi = Vector2(maxf(hi.x, rig.position.x + half), maxf(hi.y, rig.position.y + half))
	var room := Vector2(size.x - VIEW_PAD.x - VIEW_PAD.z, size.y - VIEW_PAD.y - VIEW_PAD.w)
	var box := hi - lo
	var fit := minf(room.x / maxf(box.x, 1.0), room.y / maxf(box.y, 1.0))
	# 缠斗程度：两只离得越近越高；有一方在绕走、退开、远程出招，或场上有投射物、臭气团时往下压。
	var reach_px := arena_radius * _ppu()
	var gap: float = rigs[0].position.distance_to(rigs[1].position)
	var near := clampf((0.62 * reach_px - gap) / (0.36 * reach_px), 0.0, 1.0)
	for actor in state.get("actors", []):
		var ai: Dictionary = actor.get("ai", {})
		if str(ai.get("intent", "")) in ["shoot", "retreat", "flank"] or actor.has("shots") or actor.has("cloud"): near *= 0.45
		if bool(ai.get("cruising", false)): near *= 0.8
	if phase == "prefight" or (phase == "fight" and _fight_age < CAM_OPEN): near = 0.0
	_cam_near = move_toward(_cam_near, near, get_process_delta_time() * 1.2)
	var zoom := lerpf(1.0, minf(CAM_CLOSE, maxf(1.0, fit)), _cam_near)
	# 拉远时画面中心往台子中心挪（看全场），拉近时对着两只的中点。
	var focus := _center().lerp((lo + hi) * 0.5, clampf((zoom - 1.0) / maxf(0.01, CAM_CLOSE - 1.0), 0.0, 1.0))
	camera.follow(zoom, focus, Vector2(VIEW_PAD.x + room.x * 0.5, VIEW_PAD.y + room.y * 0.5) if zoom > 1.001 else size * 0.5)


## 翅膀嗡声（声音会话 2026-11-12 做的 bfx_wing_loop，首尾相接的循环）：音效清单里没有就不出声。
func _wing_hum(i: int, on: bool) -> void:
	if not on or not sound_enabled:
		if _wing_players.has(i) and _wing_players[i].playing: _wing_players[i].stop()
		return
	if not _wing_players.has(i):
		var audio = get_node_or_null("/root/Audio")
		if audio == null or not audio.has_method("stream_of"): return
		var stream = audio.stream_of("sfx", "bfx_wing_loop")
		if stream == null: return
		var player := AudioStreamPlayer.new(); player.stream = stream; player.bus = "SFX"; player.volume_db = -4.0
		add_child(player); _wing_players[i] = player
	if not _wing_players[i].playing: _wing_players[i].play()


## 场上留着的东西的图：一排 6 帧、每帧 256 见方，fps 帧每秒循环（0 不播、停在第一帧；粪球不播帧、按滚的角度转），画在 rings 层。
static var _field_tex := {}
func _field_fx(name: String, at: Vector2, w: float, alpha: float, rot: float, fps: float) -> void:
	if not _field_tex.has(name):
		var path := "res://assets/minigames/battle/fx/%s.png" % name
		_field_tex[name] = load(path) if ResourceLoader.exists(path) else null
	var tex: Texture2D = _field_tex[name]
	if tex == null or alpha <= 0.01: return
	var cell := float(tex.get_height())
	var n := maxi(1, int(round(tex.get_width() / cell)))
	var f := int(_real * fps) % n if fps > 0.0 else 0
	rings.draw_set_transform(at, rot, Vector2.ONE)
	rings.draw_texture_rect_region(tex, Rect2(-w * 0.5, -w * 0.5, w, w), Rect2(f * cell, 0, cell, cell), Color(1, 1, 1, alpha))
	rings.draw_set_transform_matrix(Transform2D.IDENTITY)


## 脚下这一层：场上留着的东西（臭气团、粪球、狐火），和分清哪边是哪边的软影子。
## 2026-11-12 用户：脚下的大圆圈看不懂、多余，区分双方什么都不加（我方的虫一直在左边、名牌也在左边）；只有飞在空中的虫在屏幕下方远处垫一个深色影子。
func _draw_rings() -> void:
	if state.is_empty() or phase in ["dispatch", "report"] or skipping: return
	var z := maxf(1.0, camera.total_zoom())
	var calm: bool = UiMotion.reduced
	var unit := _body_px(1.0)
	# 斗志（引草提起来的那 10 秒）：脚边往上飘的淡黄气流。美术在画循环帧 fx_spirit_aura，图到了这里就画；
	# 图没到时只有虫身上往上飘的淡黄光点和一圈淡黄的光（_draw_aura、_status_of）。
	var fighters: Array = state.get("actors", [])
	for i in fighters.size():
		var fx_now = fighters[i].get("effects", {})
		if fx_now is Dictionary and fx_now.has("斗志") and float(fighters[i].get("hp", 0.0)) > 0.0 and rigs.has(i):
			_field_fx("fx_spirit_aura", _pos(i), _body_px(_size(i)) * 2.2, 0.85, 0.0, 0.0 if calm else 8.0)
	# 臭气团、粪球、狐火（2026-11-15 换成美术画的循环序列帧 fx/field_cloud、field_ball、field_foxfire.png：一排 6 帧、每帧 256 见方；原来程序画）。
	for owner in state.get("actors", []):
		if owner.has("cloud"):
			var cloud_at := _center() + Vector2(float(owner.cloud.pos[0]), float(owner.cloud.pos[1])) * _ppu()
			var cloud_r := float(owner.cloud.r) * _ppu()
			var thin := clampf(float(owner.cloud.t) / 0.6, 0.0, 1.0)
			_field_fx("field_cloud", cloud_at, cloud_r * 2.5, thin, 0.0, 7.0 if not calm else 0.0)
		for shot in owner.get("shots", []):
			var shot_at := _center() + Vector2(float(shot.pos[0]), float(shot.pos[1])) * _ppu()
			var vel := Vector2(float(shot.get("vel", [0.0, 0.0])[0]), float(shot.get("vel", [0.0, 0.0])[1]))
			if str(shot.kind) == "ball":
				_field_fx("field_ball", shot_at, unit * 0.17 * 3.2, 1.0, (shot_at.x + shot_at.y) / maxf(unit * 0.17, 1.0) if not calm else 0.0, 0.0)
			else:
				_field_fx("field_foxfire", shot_at, unit * 0.16 * 4.4, 1.0, (vel.angle() + PI * 0.5) * 0.25 if vel.length() > 0.01 else 0.0, 10.0 if not calm else 0.0)
	for i in rigs:
		var rig = rigs[i]
		if not rig.visible or rig.modulate.a < 0.5: continue
		var alt := float(_alt.get(i, 0.0))
		# 飞着的：再垫一个顺着虫身方向的深色长椭圆，像虫的影子落在下面地上（编织垫、草地上光有一片软影子看不出来）。
		if alt > 0.05:
			var body_len := _body_px(_size(i)) * 0.9
			rings.draw_set_transform(rig.position + Vector2(0.0, float(_drop.get(i, 0.0))), rig.rotation, Vector2(0.45, 1.0))
			for k in 4:
				rings.draw_circle(Vector2.ZERO, body_len * 0.5 * (1.0 - 0.16 * k), Color(0.12, 0.08, 0.04, 0.13 * alt))
		rings.draw_set_transform_matrix(Transform2D.IDENTITY)


## 虫身上的状态（2026-11-12 用户：特效太粗糙，加强化、中毒、减益都要在虫身上表现；
## 2026-11-16 用户：“这些虫子身上有没有这个特效呢？……只是一个图标吗？”——不看状态栏图标，只看虫身上也要认得出）：
##   中毒：身子盖一层紫、缓缓明暗，身上两处冒紫色毒泡；毒伤每 POISON_TICK 秒跳一下，虫抖一下、毒泡迸开。
##   减速：身子偏蓝灰，步子和招式动作放慢（_status_pace）；背上方一个慢慢转的蓝灰螺旋（像蜗牛壳纹），身后脚下两三道淡灰拖影线。
##     （2026-11-16 用户：原来身后那滩蓝灰水渍 status_drag 看着像一滩水，看不出“慢”，不再放；螺旋 status_slow、拖影线 status_slow_trail 美术在画，图在才画，图到之前只有染色和放慢。）
##   减益：往下落的小箭头一直跟着，降哪一项就是哪一项的颜色（DOWN_COLORS，和强化同一项同色）；精力往下掉是水滴。
##   定身：被丝缠住是一圈丝一松一紧绕在身上，被夹住、钳住是一对颚一紧一松夹着（从夹它的那只那边伸过来）；虫挣扎着抖、来回拧。
##   踩进对方的网里（核心里是减速）：照减速，脚下多一张网。
##   强化：光泽扫过甲壳、轮廓外一圈对应颜色的光（一呼一吸）、两处往上飘的光点。
##   护壳：身上罩一层半透明的壳罩（高光慢慢游过，挨打那一下整片亮起来）、轮廓一道细的青白描边、甲壳上一道慢慢移过的反光；挨打时描边亮一下、变粗。
## 标记用的图（2026-11-16 美术画的专用图，说明在 docs/art/斗虫状态专用图_20261116.md；原来借的扬沙、蛛网、夹击这些招式特效图不再用）：
##   减速 status_slow、status_slow_trail（美术在画）、护壳 status_shell（前 5 帧循环、第 6 帧是挨打）、缠丝 status_bind_silk、夹颚 status_bind_jaw、
##   脚下的网 status_web、减益箭头 status_down（白的，按项染色）、毒泡 status_poison；强化的光点 status_spark、精力的水滴 status_drip 是原来就有的。
##   闪躲：身子两侧各一只淡残影，来回晃；真闪开的那一下残影更实（_update_evade）。
##   累了：喘气之外身子缩下去一点、动作变慢，没有别的染色时略发暗。翻倒照旧（转圈的星）。斗志照旧。
## 染色只取最要紧的一种：定身、翻倒（翻倒本身不染色）、中毒、减速、减益、累了；粒子各放各的位置。
## 设置里“减少闪烁”或“减少动态效果”打开时只留染色和不动的标记：不明暗、不扫光、不抖、不晃，序列帧停在一帧上（_status_calm）。
## 这些全是表现：只读快照，不改对局。
const DOWN_COLORS := {"攻击": Color("ff7a3c"), "防御": Color("ffc93a"), "敏捷": Color("7fdc5a"), "耐久": Color("ff9ccc"), "血量": Color("ff6070"), "命中": Color("e6e6f2"), "畏缩": Color("c79bff"), "精力": Color("8fd0ff")}
const SILK_MOVES := ["silk", "coil", "whip", "web"] ## 这些手法定住对方是丝缠，别的是颚夹
const POISON_TICK := 1.2 ## 毒伤几秒跳一下（核心里毒是连续掉血，这里只是表现）
const POISON_JOLT := 0.3 ## 跳那一下虫抖多久
const POISON_TICK_DB := -6.0 ## 毒伤跳那一下的音效比刚中毒时轻一半（一场里要响很多次）
const GUARD_GLOW := Color("a6ecff") ## 护壳的描边、反光用的青白色（和防御强化的黄光分得开，木头擂台上也看得清）
const STATUS_MIN_R := 32.0 ## 状态效果按半个虫身算大小；小虫至少按屏幕上这么多像素算，不会小到看不见
const SLOW_PACE := 0.72 ## 减速时步子、招式动作放慢到几成
const TIRED_PACE := 0.85 ## 累了放慢到几成
const TIRED_SINK := 0.06 ## 累了身子缩下去多少
## 不动的时候各停在第几帧（从 0 数）：毒泡停在鼓得最满的一帧，箭头停在落到中间最大的一帧，丝和颚停在收紧的一帧。
const STATUS_STILL := {"status_spark": 2, "status_drip": 1, "status_poison": 2, "status_down": 2, "status_slow": 0, "status_slow_trail": 0, "status_bind_silk": 3, "status_bind_jaw": 3, "status_web": 0, "status_shell": 0}
const SHELL_LOOP_FRAMES := 5 ## 壳罩那张图前 5 帧是循环的高光，第 6 帧是挨打
const SHELL_ALPHA := 0.45 ## 壳罩半透明叠在虫身上（美术按这个透明度看的样张）
const STATUS_PHASES := ["prefight", "fight", "ending", "replay"]


func _status_of(actor: Dictionary) -> Dictionary:
	var look := {"buff": Color(0, 0, 0, 0), "poison": false, "debuff": false, "slow": false, "held": "", "web": false, "guard": false, "evade": false, "dizzy": false, "tired": false, "down": [], "tint": ""}
	if float(actor.get("hp", 0.0)) <= 0.0: return look
	var best := 1.0
	var states: Dictionary = actor.get("effects", {}) if actor.get("effects", {}) is Dictionary else {}
	for key in states:
		var m := float(states[key].get("multiplier", 1.0)) if states[key] is Dictionary else 1.0
		var strength := 0.0
		if key == "poison": look.poison = true
		elif key in Plate.GUARD_KEYS: look.guard = true
		elif key in Plate.EVADE_KEYS: look.evade = true
		elif key == "速度" and m < 1.0: look.slow = true # 减速从减益里单独出来
		elif key in STATUS_ATTRS and m > 1.0: strength = m
		elif key == "斗志": strength = 1.2
		elif key == "绝地": strength = 1.3
		elif (key in STATUS_ATTRS or key == "命中") and m < 1.0: look.down.append(key)
		elif key in ["精力", "畏缩"]: look.down.append(key)
		if strength > best and BUFF_COLORS.has(key):
			best = strength; look.buff = BUFF_COLORS[key]
	look.down.sort()
	look.debuff = not look.down.is_empty()
	var ai: Dictionary = actor.get("ai", {}) if actor.get("ai", {}) is Dictionary else {}
	look.dizzy = float(ai.get("flipped", 0.0)) > 0.0
	# 定身只算被对方定住的（静伏、装死是自己不动，不算；状态栏 Plate.statuses 同一个算法）。
	if Plate.is_held(actor): look.held = "silk" if str(ai.get("held_move", "")) in SILK_MOVES else "jaw"
	# 踩进对方织的网里：核心里是减速（不是定身），所以染色、图标都照减速，只在脚下多一张网。
	look.web = bool(actor.get("webbed", false))
	look.tint = "held" if look.held != "" else ("dizzy" if look.dizzy else ("poison" if look.poison else ("slow" if look.slow else ("debuff" if look.debuff else ""))))
	return look


## 设置里“减少闪烁”（flash_scale 小于 1）或“减少动态效果”打开、或正在快进：身上的状态只留染色和不动的标记。
func _status_calm() -> bool: return UiMotion.reduced or flash_scale < 1.0 or skipping


## 状态让动作变慢到几成（减速、累了）：步子（_pose_all 里的步态）和招式动作（_process 里的动作进度）都乘它。
func _status_pace(i: int) -> float:
	var look: Dictionary = _status_look.get(i, {})
	return (SLOW_PACE if look.get("slow", false) else 1.0) * (TIRED_PACE if look.get("tired", false) else 1.0)


func _update_status(i: int, rig, actor: Dictionary) -> void:
	var look := _status_of(actor)
	look.tired = float(actor.get("hp", 0.0)) > 0.0 and float(actor.get("energy", 1.0)) / maxf(float(_energy_max[i]), 0.01) < TIRED
	if look.tint == "" and look.tired: look.tint = "tired"
	_status_look[i] = look
	var calm: bool = _status_calm()
	var shown: bool = rig.visible and rig.modulate.a >= 0.5 and not skipping and phase in STATUS_PHASES
	var z := maxf(1.0, camera.total_zoom())
	# 毒伤跳一下、累了缩下去：按对局里走过的时间算（暂停、定格时不走）。
	var st: Dictionary = _status_state.get(i, {"t": _anim, "poison": 0.0, "jolt": 0.0, "sink": 0.0})
	var dt := clampf(_anim - float(st.t), 0.0, 0.1); st.t = _anim
	st.jolt = maxf(0.0, float(st.jolt) - dt)
	if look.poison:
		st.poison = float(st.poison) + dt
		if float(st.poison) >= POISON_TICK:
			st.poison = 0.0
			if shown and not calm:
				st.jolt = POISON_JOLT
				fx.play("poison", rig.position, {"actor": i, "scale": _size(i), "db": POISON_TICK_DB})
				if feel_new: _squash[i] = {"age": 0.0, "k": 0.45} # 身子挤一下再弹回（和挨打同一套，轻一点）
	else:
		st.poison = 0.0; st.jolt = 0.0
	var sink_to := 1.0 if look.tired else 0.0
	st.sink = sink_to if calm else move_toward(float(st.sink), sink_to, dt * 2.5)
	_status_state[i] = st
	if not _status_mat.has(i):
		if _status_shader == null:
			_status_shader = Shader.new(); _status_shader.code = STATUS_SHADER
		var made := ShaderMaterial.new(); made.shader = _status_shader
		_status_mat[i] = made
	var mat: ShaderMaterial = _status_mat[i]
	if rig.material != mat:
		rig.material = mat # 材质一层层传到部件图是 _make_rig 里 _share_material 做的
	var buffed: bool = look.buff.a > 0.0
	var sweep := -9.0
	var sheen_col: Color = look.buff.lerp(Color.WHITE, 0.55) if buffed else Color.WHITE
	if buffed and not calm:
		var t := fmod(_real + i * 0.6, 1.5)
		if t < 0.55: sweep = lerpf(-1.3, 1.3, t / 0.55)
	elif look.guard:
		# 护壳的反光：一道亮带慢慢移过甲壳；不动的时候停在偏上的位置。
		sheen_col = GUARD_GLOW.lerp(Color.WHITE, 0.4)
		sweep = -0.25 if calm else lerpf(-1.3, 1.3, fmod(_real * 0.45 + i * 0.4, 1.0))
	# 染色只取最要紧的一种（look.tint）：定身、翻倒（不染色）、中毒、减速、减益。
	var dark := 0.0; var tint := Color.WHITE; var wash := Color(0, 0, 0, 0)
	match str(look.tint):
		"held":
			if look.held == "jaw": tint = Color(0.8, 0.72, 0.68); dark = 0.4
			else: wash = Color(0.93, 0.93, 0.97, 0.24)
		"poison":
			tint = Color(0.5, 0.36, 0.66); dark = 0.6; wash = Color(0.68, 0.34, 0.92, 0.3 + (0.0 if calm else 0.1 * sin(_real * 3.0)))
		"slow":
			tint = Color(0.5, 0.56, 0.72); dark = 0.55; wash = Color(0.5, 0.64, 0.92, 0.42)
		"debuff":
			tint = Color(0.62, 0.6, 0.66); dark = 0.45
		"tired":
			tint = Color(0.66, 0.63, 0.58); dark = 0.36
	# 身子的大小和位置：累了缩下去一点；定身时挣扎着抖、毒伤跳那一下抖（不动的设置下都不抖）。
	if float(st.sink) > 0.0: rig.scale *= 1.0 - TIRED_SINK * float(st.sink)
	var shake := Vector2.ZERO
	if shown and not calm:
		var amp := maxf(_body_px(_size(i)) * 0.022, 1.5 / z)
		if look.held != "":
			shake += Vector2(sin(_anim * 47.0 + i), cos(_anim * 39.0 + i * 2.0)) * amp
			rig.rotation += sin(_anim * 37.0 + i) * 0.06 # 身子跟着来回拧
		if float(st.jolt) > 0.0: shake += Vector2(sin(_anim * 70.0), 0.0) * amp * 2.4 * float(st.jolt) / POISON_JOLT
	rig.position += shake
	st["shake"] = shake
	var xf: Transform2D = rig.get_global_transform()
	mat.set_shader_parameter("sheen", sweep)
	mat.set_shader_parameter("sheen_color", sheen_col)
	mat.set_shader_parameter("center", xf.origin)
	mat.set_shader_parameter("radius", maxf(1.0, rig.body_length() * xf.get_scale().x * 0.6))
	mat.set_shader_parameter("tint", tint); mat.set_shader_parameter("tint_k", dark); mat.set_shader_parameter("wash", wash)
	st["tint"] = tint; st["tint_k"] = dark; st["wash"] = wash; st["sheen"] = sweep
	_update_glow(i, rig, look.buff, calm)
	# 护壳的描边：细、实、青白色；挨打那一下亮成白的、变粗（不闪的设置下不变）。
	var hit := 0.0 if calm else clampf(float(_hurt.get(i, 0.0)) / 0.25, 0.0, 1.0)
	_ring("shell%d" % i, i, rig, Color(GUARD_GLOW.lerp(Color.WHITE, 0.3 + 0.7 * hit), 0.85 + 0.15 * hit) if look.guard else Color(0, 0, 0, 0), 2.4 + 2.6 * hit, -3)
	_status_marks[i] = _status_marks_of(i, rig, look) if shown else []
	if _under == null:
		_under = Node2D.new(); _under.name = "under"; _under.z_index = 7; stage.add_child(_under)
		_under.draw.connect(_draw_status_layer.bind(_under, true))
	_under.queue_redraw()


## 加强化时轮廓外一圈对应颜色的光：和白色细描边一样垫几只错开的骨架副本，只是换成这一色、错开得多一点、一呼一吸；
## 只描身子（头、胸、腹、角），腿、翅膀不描（描了像一圈毛刺）。
func _update_glow(i: int, rig, col: Color, calm: bool) -> void:
	var breath := 0.75 if calm else 0.6 + 0.4 * sin(_real * 5.0)
	# 颜色往白里提一点、比原来实一些：橙色的光在木头擂台上、红褐的虫身边原来几乎看不出来。
	_ring(i, i, rig, Color(col.lerp(Color.WHITE, GLOW_LIFT), 0.6 * breath) if col.a > 0.0 else Color(0, 0, 0, 0), 5.0 + (0.0 if calm else 1.5 * sin(_real * 5.0)), -4)


## 轮廓外的一圈色（强化的光、护壳的描边共用）：key 是这一圈在 _glow 里的名字，col 透明就收起来，px 是屏幕上错开几像素（越大越粗越虚）。
func _ring(key: Variant, i: int, rig, col: Color, px: float, z_off: int) -> void:
	var want: bool = col.a > 0.0 and rig.visible and rig.modulate.a > 0.5 and not skipping and phase in STATUS_PHASES
	if not want:
		for g in _glow.get(key, []): g.visible = false
		return
	if not _glow.has(key):
		if _glow_shader == null:
			_glow_shader = Shader.new()
			_glow_shader.code = "shader_type canvas_item;\nuniform vec4 glow : source_color = vec4(1.0);\nvoid fragment() { COLOR = vec4(glow.rgb, smoothstep(0.75, 0.95, texture(TEXTURE, UV).a) * COLOR.a * glow.a); }"
		var made := ShaderMaterial.new(); made.shader = _glow_shader
		_glow[key] = []
		for k in GLOW_COPIES:
			var copy = _make_rig(str(_rig_src[i][0]), 1.0, str(_rig_src[i][1]))
			copy.material = made; copy.z_index = z_off
			_glow[key].append(copy)
	var z := maxf(1.0, camera.total_zoom())
	(_glow[key][0].material as ShaderMaterial).set_shader_parameter("glow", col)
	var thick := px / z
	for k in GLOW_COPIES:
		var g = _glow[key][k]
		g.visible = true; g.modulate.a = rig.modulate.a; g.z_index = rig.z_index + z_off
		g.position = rig.position + Vector2.from_angle(TAU * k / GLOW_COPIES) * thick
		g.rotation = rig.rotation; g.scale = rig.scale
		_mirror(rig, g)
		g.shadow.visible = false
		for part in g.legs.values() + g.wings.values() + g.hind.values(): if part is CanvasItem: part.visible = false


## 闪躲状态（闪避、潜行、假眼纹这些）持续期间：身子两侧各垫一只淡残影、来回晃；真闪开的那一下（_dodged）残影更实。
## 借拖影用的那几只残影骨架：拖影正在用的不动它，空着的两只拿来摆在两侧。在 _update_trail 之后调。
func _update_evade(i: int, rig) -> void:
	var look: Dictionary = _status_look.get(i, {})
	var on: bool = bool(look.get("evade", false)) and rig.visible and rig.modulate.a >= 0.5 and not skipping and phase in STATUS_PHASES
	var dodging := _anim < float(_trail_until.get(i, -1.0))
	var calm := _status_calm()
	var gs: Array = ghosts.get(i, [])
	var side := Vector2.from_angle(rig.rotation) # 骨架的朝向是 heading + 90°，这个方向正好是身子的侧面
	for k in gs.size():
		var g = gs[k]
		g.modulate.a = (0.32 - k * 0.08) * (1.7 if on and dodging else 1.0)
		if not on or g.visible or k >= 2: continue
		var sway := 1.0 if calm else 0.7 + 0.3 * sin(_real * 6.0 + k * 2.1)
		g.visible = true
		g.position = rig.position + side * (1.0 if k == 0 else -1.0) * _body_px(_size(i)) * 0.2 * sway
		g.rotation = rig.rotation; g.scale = rig.scale
		_mirror(rig, g)


## 这一帧摆在虫身上、脚下的状态序列帧（都是 fx/ 里美术画的图，一排 6 帧）。每个：
##   {kind 哪种状态, name 图名, at 中心, w 整帧（256 像素那一格）画多宽, tint, under 在虫子脚下那一层, rot 转多少,
##    frame 停在第几帧（没有就是循环）, solid 一直循环不空（没有就是隔一会儿从头放一遍）, frames 循环用前几帧, loop 放一遍几秒, offset 错开多少遍}
## 各放各的位置：强化的光点在上方两侧，毒泡在身上左右，减益的箭头在下方两侧和正下，拖痕在身后，丝、颚、壳罩在正中，网在脚下。
const STATUS_FX_LOOP := 1.2 ## 放一遍几秒（6 帧放 0.8 秒，再空 0.4 秒）
const DOWN_SLOTS := [Vector2(0.85, 0.3), Vector2(-0.85, 0.4), Vector2(0.1, 0.95)]
func _status_marks_of(i: int, rig, look: Dictionary) -> Array:
	var marks: Array = []
	var z := maxf(1.0, camera.total_zoom())
	var r := maxf(_body_px(_size(i)) * 0.5 * (1.0 + FLY_SCALE * float(_alt.get(i, 0.0))), STATUS_MIN_R / z)
	var c: Vector2 = rig.position
	var calm := _status_calm()
	var col: Color = look.buff
	if col.a > 0.0:
		var spark := col.lerp(Color.WHITE, 0.45)
		marks.append({"kind": "buff", "name": "status_spark", "at": c + Vector2(-0.55, -0.7) * r, "w": r * 1.9, "tint": spark, "offset": i * 0.31})
		marks.append({"kind": "buff", "name": "status_spark", "at": c + Vector2(0.6, -0.6) * r, "w": r * 1.4, "tint": spark, "offset": i * 0.31 + 0.5})
	if look.poison:
		marks.append({"kind": "poison", "name": "status_poison", "at": c + Vector2(-0.5, -0.05) * r, "w": r * 1.7, "offset": 0.4 + i * 0.27})
		marks.append({"kind": "poison", "name": "status_poison", "at": c + Vector2(0.3, -0.1) * r, "w": r * 1.5, "offset": 0.9 + i * 0.27})
	var downs: Array = look.down
	for k in mini(downs.size(), DOWN_SLOTS.size()):
		var key := str(downs[k])
		marks.append({"kind": "debuff", "key": key, "name": "status_drip" if key == "精力" else "status_down", "at": c + DOWN_SLOTS[k] * r, "w": r * 1.25,
			"tint": _down_tint(key), "offset": 0.8 + i * 0.19 + k * 0.33})
	if look.slow:
		# 背上方一个慢慢转的蓝灰螺旋（图本身带颜色，不染色）；身后脚下两三道淡灰拖影线（照水渍那样按“朝右画”转到身后，图到了再核对）。图不在就不放。
		if _status_art("status_slow"):
			marks.append({"kind": "slow", "name": "status_slow", "solid": true, "at": c + Vector2(0.0, -0.8) * r, "w": r * 1.3, "loop": 1.8, "offset": i * 0.4,
				"rot": 0.0 if calm else _real * 0.9})
		if _status_art("status_slow_trail"):
			var back := -Vector2.from_angle(rig.rotation - PI * 0.5)
			marks.append({"kind": "slow", "name": "status_slow_trail", "under": true, "solid": true, "at": c + back * r * 1.4, "w": r * 2.4, "rot": back.angle(), "loop": 1.2, "offset": i * 0.4})
	match str(look.held):
		"silk":
			# 一圈丝绕在身上，一松一紧（图里 6 帧循环），跟着虫的挣扎轻轻晃。
			marks.append({"kind": "held", "name": "status_bind_silk", "solid": true, "at": c, "w": r * 3.0, "loop": 0.9, "rot": 0.0 if calm else sin(_anim * 9.0) * 0.1})
		"jaw":
			# 一对颚夹在身上，从夹它的那只虫那边伸过来（图里颚尖朝下，转到颚尖背着对方）；一紧一松（6 帧循环）。
			# 美术说这张略偏大：按虫的体长收了一点（整帧宽从 2.8 个半身长收到 2.1，张开时和虫身差不多宽）。
			var from: Vector2 = c - rigs[1 - i].position if rigs.has(1 - i) else Vector2.DOWN
			marks.append({"kind": "held", "name": "status_bind_jaw", "solid": true, "at": c, "w": r * 2.1, "loop": 0.7, "rot": from.angle() - PI * 0.5})
	if look.web:
		marks.append({"kind": "web", "name": "status_web", "under": true, "solid": true, "at": c, "w": r * 3.4, "loop": 1.4})
	if look.guard:
		# 壳罩半透明叠在虫身上：前 5 帧循环（一道高光游过），挨打那一下换成第 6 帧、亮一截。
		var struck: bool = not calm and float(_hurt.get(i, 0.0)) > 0.0
		var shell := {"kind": "guard", "name": "status_shell", "solid": true, "frames": SHELL_LOOP_FRAMES, "at": c, "w": r * 2.8, "loop": 1.6, "tint": Color(1.0, 1.0, 1.0, SHELL_ALPHA)}
		if struck:
			shell["frame"] = SHELL_LOOP_FRAMES; shell["tint"] = Color(1.0, 1.0, 1.0, 0.8)
		marks.append(shell)
	if calm:
		for m in marks:
			if not m.has("frame"): m["frame"] = int(STATUS_STILL.get(str(m.name), 1))
	return marks


## 减益标记的颜色：箭头那张图是白的，直接乘属性色；精力的水滴那张图本身是淡蓝的，乘了会发暗，所以提亮一截。
const DROP_BRIGHT := 1.6
func _down_tint(key: String) -> Color:
	var col: Color = DOWN_COLORS.get(key, Color.WHITE)
	return Color(col.r * DROP_BRIGHT, col.g * DROP_BRIGHT, col.b * DROP_BRIGHT) if key == "精力" else col


func _draw_aura() -> void: _draw_status_layer(aura, false)


## 画状态序列帧：under 为真是虫子脚下那一层，否则是虫子上面那一层。
func _draw_status_layer(layer: CanvasItem, under: bool) -> void:
	if state.is_empty() or skipping or not phase in STATUS_PHASES: return
	for i in rigs:
		for m in _status_marks.get(i, []):
			if bool(m.get("under", false)) == under: _status_fx(layer, m)
	layer.draw_set_transform_matrix(Transform2D.IDENTITY)


## 这一刻该画第几帧；-1 是这一遍放完了、空着。solid 的一直循环、中间不空（缠着的丝、夹着的颚、壳罩、网、拖痕），
## frames 是循环里用前几帧（壳罩只循环前 5 帧）。
func _status_frame(m: Dictionary, n: int) -> int:
	if m.has("frame"): return clampi(int(m.frame), 0, n - 1)
	var loop := float(m.get("loop", STATUS_FX_LOOP))
	if bool(m.get("solid", false)):
		var count := clampi(int(m.get("frames", n)), 1, n)
		return mini(count - 1, int(fposmod(_real + float(m.get("offset", 0.0)) * loop, loop) / loop * count))
	var t := fposmod(_real + float(m.get("offset", 0.0)) * loop, loop) / (loop * 0.67)
	return -1 if t >= 1.0 else mini(n - 1, int(t * n))


## 这张状态图在不在（美术还没交的图不排进标记，测试、录像里看到的就是画面上有的）。
func _status_art(name: String) -> bool:
	if not _field_tex.has(name):
		var path := "res://assets/minigames/battle/fx/%s.png" % name
		_field_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _field_tex[name] != null


func _status_fx(layer: CanvasItem, m: Dictionary) -> void:
	var name := str(m.name)
	if not _status_art(name): return
	var tex: Texture2D = _field_tex[name]
	if tex == null: return
	var n: int = Plate.STATUS_FRAMES
	var f := _status_frame(m, n)
	if f < 0: return
	var cell := Vector2(float(tex.get_width()) / n, float(tex.get_height())) # 一排 6 帧，每帧不一定是方的
	var box := cell * (float(m.w) / maxf(cell.x, cell.y))
	layer.draw_set_transform(m.at, float(m.get("rot", 0.0)), Vector2.ONE)
	layer.draw_texture_rect_region(tex, Rect2(-box * 0.5, box), Rect2(f * cell.x, 0.0, cell.x, cell.y), m.get("tint", Color.WHITE))


## 小虫的白色细描边：屏幕上体长不到画面高度十二分之一时，在骨架底下垫八个错开一点的纯白副本（照主骨架这一帧的姿势）。
func _update_halo(i: int, rig) -> void:
	var z := maxf(1.0, camera.total_zoom())
	var on_screen: float = rig.body_length() * float(_base_scale.get(i, rig.scale.x)) * z
	var want: bool = phase in ["prefight", "fight", "ending", "replay"] and not skipping and rig.visible and on_screen < size.y * HALO_BELOW and float(state.get("actors", [{}, {}])[i].get("hp", 1.0)) > 0.0
	if not want:
		for h in _halo.get(i, []): h.visible = false
		return
	if not _halo.has(i):
		if _halo_material == null:
			_halo_material = ShaderMaterial.new()
			var sh := Shader.new()
			sh.code = "shader_type canvas_item;
void fragment() { COLOR = vec4(1.0, 1.0, 1.0, smoothstep(0.75, 0.95, texture(TEXTURE, UV).a) * COLOR.a); }" # 半透明的翅膀底下不垫白
			_halo_material.shader = sh
		_halo[i] = []
		for k in HALO_COPIES:
			var copy = _make_rig(str(_rig_src[i][0]), 1.0, str(_rig_src[i][1]))
			copy.material = _halo_material; copy.z_index = -3
			_halo[i].append(copy)
	var thick := 2.2 / z # 屏幕上约两像素
	for k in HALO_COPIES:
		var h = _halo[i][k]
		h.visible = true; h.modulate.a = rig.modulate.a * 0.9; h.z_index = rig.z_index - 3
		h.position = rig.position + Vector2.from_angle(TAU * k / HALO_COPIES) * thick
		h.rotation = rig.rotation; h.scale = rig.scale
		_mirror(rig, h)


## 把 from 这棵骨架各节点这一帧的摆法照抄到 to（两棵是同一份布局建的，节点一一对应）。
static func _mirror(from: Node, to: Node) -> void:
	for k in mini(from.get_child_count(), to.get_child_count()):
		var a := from.get_child(k); var b := to.get_child(k)
		if a is Node2D and b is Node2D:
			b.transform = a.transform; b.visible = a.visible; b.z_index = a.z_index
			b.self_modulate = a.self_modulate
			if a is Sprite2D and b is Sprite2D:
				b.texture = a.texture; b.offset = a.offset; b.flip_h = a.flip_h; b.flip_v = a.flip_v
				b.region_enabled = a.region_enabled; b.region_rect = a.region_rect
			elif a is Polygon2D and b is Polygon2D:
				b.texture = a.texture; b.polygon = a.polygon; b.vertex_colors = a.vertex_colors
		_mirror(a, b)


func _cooldown(key: String, seconds: float) -> bool:
	if float(_cool.get(key, 0.0)) > 0.0: return false
	_cool[key] = seconds
	return true


## 快速移动、闪躲、腾跃时拖出残影：记下最近几个时刻的位置和姿势，残影骨架按旧姿势画在旧位置上。
func _update_trail(i: int, rig, trailing: bool) -> void:
	if trailing: _trail_until[i] = maxf(float(_trail_until.get(i, 0.0)), _anim + 0.12)
	var trail: Array = _trail.get(i, [])
	var on := _anim < float(_trail_until.get(i, -1.0))
	if on and (trail.is_empty() or _anim - float(trail[-1].t) >= 0.045):
		trail.append({"pos": rig.position, "rot": rig.rotation, "scale": rig.scale, "t": _anim})
		if trail.size() > 4: trail.pop_front()
	elif not on and not trail.is_empty() and _anim - float(trail[-1].t) > 0.2: trail.clear()
	_trail[i] = trail
	var gs: Array = ghosts.get(i, [])
	for k in gs.size():
		var g = gs[k]
		var idx := trail.size() - 2 - k
		if idx < 0 or not on and trail.is_empty():
			g.visible = false; continue
		var entry: Dictionary = trail[idx]
		g.visible = true
		g.position = entry.pos; g.rotation = entry.rot; g.scale = entry.scale
		g.pose("crawl", _anim)


# ---------- 手账风格的信息 ----------

func _draw_hud() -> void:
	var actors: Array = state.get("actors", [])
	# 全屏闪白；设置里“减少闪烁”时换成很淡的暖色。
	if fx.flash_white > 0.0: hud.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, fx.flash_white * 0.7) if flash_scale >= 1.0 else Color(1.0, 0.95, 0.85, fx.flash_white * 0.7 * flash_scale))
	if camera.busy() or camera.zoom > 1.05: _vignette(clampf((camera.zoom - 1.0) / 0.4, 0.0, 1.0))
	_plates_drawn.clear()
	if phase == "dispatch" and not lots.active(): _dispatch_hud() # 抽签放着时先不出来
	for i in mini(2, actors.size()): _plate(i, actors[i], false, _tag_of(str(actors[i].get("id", ""))))
	plates.draw_leaving(hud, _font, size, _real, _plates_drawn)
	_roster()
	_callout_strip()
	if phase == "replay": _replay_tag()
	_bubble_card()
	if phase == "report": _report_card()


## 状态栏（2026-11-16 用户：原来的名牌太小、血条不明显，改成左边头像、右边体力条和状态）：画法和动画都在 battle_plate.gd，
## 这里只把这只虫的名字、等级、体型、标记、体力、精力、状态和头像交给它。右边那块左右镜像。
## 上场、离场由 show_dispatch、_begin、_recall 告诉它（滑进来、滑出去）；倒下它自己看体力。
const PORTRAIT_PX := 160 ## 头像小视口的边长
const PLATE_ART := "res://assets/minigames/battle/plate/"
var plates := Plate.new()
var _plates_drawn: Array = [] ## 这一帧画过哪几边的状态栏（没画的那边要是正在离场，接着画完滑出去）
var _faces := {} ## 键 → {key, vp}：圆章里的虫头像小视口（键是 0、1 两边，派虫卡片用 "card:编号"）
var force_hover := -1: ## 截图、测试用：把这一边（0、1）的状态栏当作鼠标停在上面
	set(v):
		force_hover = v
		plates.force_hover = v
static var _plate_tex := {}


## 名字纸签图 name_tag.png 九宫格拉到 rect（四边各留 28 源像素）。画了返回 true。
var _tag_box: StyleBoxTexture
func _name_tag(rect: Rect2, flip: bool) -> bool:
	var tex := _plate_art("name_tag")
	if tex == null: return false
	if _tag_box == null:
		_tag_box = StyleBoxTexture.new()
		_tag_box.texture = tex
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]: _tag_box.set_texture_margin(side, 28.0)
	hud.draw_style_box(_tag_box, rect)  # 两边都不翻（胶带一律在左上）
	return true


## 弧形纸带图 arc_band.png（320×240，U 形贴顶边，纸带外沿半径约画布半宽）：圆心对 o，外沿半径 outer。
func _arc_band(o: Vector2, outer: float, flip: bool) -> bool:
	var tex := _plate_art("arc_band")
	if tex == null: return false
	var k := outer / (tex.get_width() * 0.5)
	var size := tex.get_size() * k
	var r := Rect2(o + Vector2(-size.x * 0.5, 0.0), size)
	if flip: r = Rect2(Vector2(r.end.x, r.position.y), Vector2(-r.size.x, r.size.y))
	hud.draw_texture_rect(tex, r, false)
	return true


static func _plate_art(name: String) -> Texture2D:
	if not _plate_tex.has(name):
		var path := PLATE_ART + name + ".png"
		_plate_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _plate_tex[name]


func _plate_rect(i: int, _tall: bool = false) -> Rect2:
	return Plate.rect(size, i)


## 头像：离屏小视口里放一只这只虫的骨架（静止姿势、头朝上、只取头胸那一截），圆形裁边；换虫时重建。
## slot 是 0、1 两边或派虫卡片的键；src 是 [骨架路径, 虫名]，不给就用台上这一边的。
func _bug_face(slot: Variant, src: Array = []) -> Texture2D:
	if src.is_empty():
		if not _rig_src.has(slot): return null
		src = _rig_src[slot]
	var key := "%s|%s" % [str(src[0]), str(src[1])]
	if _faces.has(slot):
		if str(_faces[slot].key) == key: return _faces[slot].vp.get_texture()
		_faces[slot].vp.queue_free()
	var vp := SubViewport.new()
	vp.size = Vector2i(PORTRAIT_PX, PORTRAIT_PX); vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var mask := Polygon2D.new()
	var pts := PackedVector2Array()
	for n in 48: pts.append(Vector2.ONE * PORTRAIT_PX * 0.5 + Vector2.from_angle(TAU * n / 48.0) * PORTRAIT_PX * 0.5)
	mask.polygon = pts; mask.color = Color("fbf4e2"); mask.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW # 只裁不画时底是黑的
	vp.add_child(mask)
	var rig = InsectRig.new()
	mask.add_child(rig)
	rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var look := {"rig": str(src[0])}
	var kind := Motion.kind_for(str(src[1]).replace("（异色）", ""))
	if kind != "": look["motion"] = kind
	rig.setup(look)
	rig.pose("idle", 0.0)
	rig.shadow.visible = false
	var body: float = maxf(1.0, rig.body_length())
	var sc := PORTRAIT_PX * 0.95 / body
	rig.scale = Vector2.ONE * sc # 骨架不转时头朝上
	rig.position = Vector2(PORTRAIT_PX * 0.5, PORTRAIT_PX * 0.5 + body * sc * 0.16)
	_faces[slot] = {"key": key, "vp": vp}
	return vp.get_texture()


## 画一边的状态栏。actor 是快照里的虫（派虫画面台上那只只有名字、系、体力比例）；src 是头像用的 [骨架路径, 虫名]。
func _plate(i: int, actor: Dictionary, _tall: bool = false, tag: Dictionary = {}, src: Array = []) -> void:
	var hp_max := float(actor.get("stats", {}).get("血量", 1.0))
	var info := {"id": str(actor.get("id", "")), "name": str(names[i]), "nick": str(nicks[i]), "level": int(tag.get("level", 0)), "size": int(tag.get("size", 0)),
		"badges": tag.get("badges", []), "family": str(actor.get("family", "")), "element": str(actor.get("element", "")),
		"hp": float(actor.get("hp", 0)), "hp_max": hp_max, "energy": float(actor.get("energy", 0)) / maxf(_energy_max[i] if i < _energy_max.size() else 1.0, 0.01),
		"statuses": Plate.statuses(actor), "face": _bug_face(i, src), "quiet": flash_scale < 1.0, "color_mode": color_mode}
	if actor.has("hp_text"): info["hp_text"] = str(actor.hp_text)
	if phase != "dispatch": info["tactic"] = _tactic_of(i, actor) # 派虫画面台上那只还没开打，不写打法
	plates.draw(hud, _font, size, i, info, _real, get_local_mouse_position())
	_plates_drawn.append(i)


## 试探期里这只虫这一帧做什么（见 probe_seconds 上面的说明）。free 是它现在闲着；gap 是两只的距离（几个出手距离）。
## 返回 {fwd 往前几个身长, side 往一侧几个身长, pose 摆什么姿势（空的不管）, t 这个动作做了几秒, kind}。
func _feint_step(i: int, free: bool, gap: float, step: float) -> Dictionary:
	var f: Dictionary = _feints.get(i, {"kind": "", "t": 0.0, "len": 0.0, "wait": 0.3 + 0.35 * i, "n": i * 3, "dir": 1.0, "w": 0.0})
	f.w = move_toward(float(f.w), 1.0 if free else 0.0, step * 7.0)
	if not free:
		# 核心出招了、挨打了：手上的花样作罢，过一会儿再来。
		f.kind = ""; f.wait = maxf(float(f.wait), 0.4)
	elif str(f.kind) == "":
		f.wait = float(f.wait) - step
		if float(f.wait) <= 0.0:
			var pick: Array = PROBE_MOVES[posmod(int(f.n), PROBE_MOVES.size())]
			var kind := str(pick[0])
			if kind == "lunge" and gap < 1.3: kind = "side" # 已经贴着了就不往前扑，改成绕
			f.kind = kind; f.len = float(pick[1]); f.t = 0.0; f.n = int(f.n) + 1
			f.dir = 1.0 if (int(f.n) + i) % 2 == 0 else -1.0
	else:
		f.t = float(f.t) + step
		if float(f.t) >= float(f.len):
			f.kind = ""; f.wait = 0.35 + 0.2 * ((int(f.n) * 5 + i) % 3)
	_feints[i] = f
	var out := {"fwd": 0.0, "side": 0.0, "pose": "", "t": float(f.t), "kind": str(f.kind)}
	var u := clampf(float(f.t) / maxf(float(f.len), 0.01), 0.0, 1.0)
	match str(f.kind):
		"lunge": # 试探着前扑：很快扑出去，再慢一点撤回来
			out.fwd = (sin(u / 0.35 * PI * 0.5) if u < 0.35 else cos((u - 0.35) / 0.65 * PI * 0.5)) * PROBE_LUNGE
			out.pose = "crawl"
		"side": # 往一侧绕半步再回来，身子略往后收
			out.side = sin(u * PI) * PROBE_SIDE * float(f.dir)
			out.fwd = -sin(u * PI) * 0.08
			out.pose = "crawl"
		"threat": out.pose = "threat" # 撑高身子威吓（张颚、举镰、展翅，按体形）
	out.fwd = float(out.fwd) * float(f.w)
	out.side = float(out.side) * float(f.w)
	return out


## 这一边现在用的打法（状态栏的打法小签、换打法按钮用）：{id, name}。没另选打法就是照本性打；
## 对方的打法是暗中选的，开打一秒后才露出来（_tell_rival_style），在那之前是问号。
func _tactic_of(i: int, actor: Dictionary) -> Dictionary:
	if i == 1 and not _rival_style_told: return {"id": "?", "name": "？"}
	var ps := str(actor.get("tactic", {}).get("id", "")) if actor.get("tactic", {}) is Dictionary else ""
	return {"id": ps, "name": BattleText.playstyle(ps) if ps != "" else BattleText.ui("style")}


## 这一边的虫怎么称呼（解说、战报里用）：玩家取了名字用名字，没取用虫种名。
func shown_name(i: int) -> String:
	return str(nicks[i]) if str(nicks[i]) != "" else BattleText.insect(str(names[i]))


## 这只虫名牌上要写的：等级、体型字样、标记（接入方放在 content_visuals 的 levels、sizes、badges 里，按虫的编号）。
func _tag_of(id: String) -> Dictionary:
	var sizes: Dictionary = content_visuals.get("sizes", {})
	return {"level": int(content_visuals.get("levels", {}).get(id, 0)), "size": Badges.size_level(float(sizes[id])) if sizes.has(id) else 0,
		"badges": content_visuals.get("badges", {}).get(id, []).duplicate()}


## 本性和打法（对决画面上写）：对方的打法暗中选，开打前只写“？”。
func _style_of(i: int, actor: Dictionary) -> Dictionary:
	var ps := str(actor.get("tactic", {}).get("id", "")) if actor.get("tactic", {}) is Dictionary else ""
	return {"style": BattleText.style(str(actor.get("style", ""))), "tactic": "？" if i == 1 else BattleText.playstyle(ps)}


## 派虫画面：上面的标题和说明、台上双方的名牌（对方没上台只写还剩几只）。
func _dispatch_hud() -> void:
	# 正中上方：标题丝带，底下一张小卡片写这一步该做什么、双方还剩几只、怎么操作。
	var ribbon := Rect2(Vector2(size.x * 0.5 - 120.0, 12.0), Vector2(240.0, 46.0))
	if not Icons.plate(hud, "ur_label", ribbon): _paper(ribbon, 0.0, Color("f2d27a"))
	_text_mid(BattleText.ui("dispatch_title"), ribbon.get_center() + Vector2(0, 8), 23, INK)
	var w := minf(size.x * 0.36, 452.0)
	var r := Rect2(Vector2(size.x * 0.5 - w * 0.5, 64.0), Vector2(w, 86.0))
	if not Icons.name_card(hud, r): _paper(r, 0.0, Color("f2d27a"))
	var left: Array = dispatch_info.get("left", [0, 0])
	_text_mid(str(dispatch_info.get("caption", "")), Vector2(size.x * 0.5, r.position.y + 26.0), 15, INK, w - 28.0)
	_text_mid(BattleText.ui("dispatch_left", {"mine": int(left[0]), "theirs": int(left[1])}), Vector2(size.x * 0.5, r.position.y + 50.0), 15, INK.lightened(0.15), w - 28.0)
	_text_mid(BattleText.ui("dispatch_keys"), Vector2(size.x * 0.5, r.position.y + 72.0), 13, INK.lightened(0.35), w - 28.0)
	var stage_list: Array = dispatch_info.get("stage", [{}, {}])
	for i in 2:
		var entry: Dictionary = stage_list[i] if i < stage_list.size() else {}
		if entry.is_empty():
			if not plates.shown(i): _plate_wait(i) # 上一只还在滑出去时先不画
			continue
		names[i] = str(entry.get("name", ""))
		nicks[i] = str(entry.get("nick", ""))
		_energy_max[i] = 1.0
		var hp := float(entry.get("hp", 1.0))
		var rig_path := str(entry.get("rig", ""))
		var tag := _tag_of(str(entry.get("id", "")))
		if int(tag.level) <= 0: tag["level"] = int(entry.get("level", 0))
		if int(tag.size) <= 0 and entry.has("size"): tag["size"] = Badges.size_level(float(entry.size))
		if tag.badges.is_empty(): tag["badges"] = entry.get("badges", [])
		_plate(i, {"id": str(entry.get("id", "")), "element": str(entry.get("element", "")), "family": str(entry.get("family", "")), "hp": hp, "stats": {"血量": 1.0},
			"energy": 1.0, "hp_text": "%d%%" % roundi(hp * 100.0)}, true, tag, [rig_path if rig_path != "" else DEFAULT_RIG, names[i]])
		# 留台接着打的虫：状态栏下面写一句体力不回满。
		if hp < 0.995:
			var carry := BattleText.ui("dispatch_carry").trim_prefix("，")
			var pr := _plate_rect(i)
			var cw := _font.get_string_size(carry, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var at := Vector2(pr.position.x + 16.0 if i == 0 else pr.end.x - 16.0 - cw, pr.end.y + 14.0)
			hud.draw_string_outline(_font, at, carry, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0.12, 0.08, 0.06, 0.85))
			_text(carry, at, 15, Color("ffe7b8"))


## 还没派虫的那一边：和状态栏同一个位置、同样的圆章和纸签，圆章里是人形（我方）或问号（对方），纸签写还没派和一句说明。
func _plate_wait(i: int) -> void:
	var g := Plate.geo(size, i)
	var k: float = g.k
	var R: float = g.R
	var c: Vector2 = g.c
	var tag: Rect2 = g.tag
	tag.size.y = 70.0 * k
	if i == 1:
		c.x = size.x - c.x
		tag.position.x = size.x - tag.end.x
	var paper := Plate.art(Plate.PLATE_ART + "name_tag.png")
	if paper != null: Plate.nine(hud, paper, tag, [30, 30, 30, 30], 2.2 / k, Transform2D(), Color.WHITE, i == 1)
	else: Icons.name_card(hud, tag)
	var head := BattleText.ui("dispatch_wait_mine" if i == 0 else "dispatch_wait_theirs")
	var hint := BattleText.ui("dispatch_hint_mine" if i == 0 else "dispatch_hint_theirs")
	var x0: float = g.x0
	for row in [[head, 20, 30.0, INK], [hint, 15, 54.0, INK.lightened(0.25)]]:
		var tw := _font.get_string_size(str(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(row[1] * k)).x
		_text(str(row[0]), Vector2(x0 if i == 0 else size.x - x0 - tw, tag.position.y + float(row[2]) * k), int(row[1] * k), row[3])
	Plate.medal(hud, Transform2D.IDENTITY, c, R, k, Plate.SIDE[i], null)
	var mark := UiSkin.tex("ur_ic_person" if i == 0 else "emotes_question")
	if mark != null:
		var ms := R * 1.15
		hud.draw_texture_rect(mark, Rect2(c - Vector2(ms, ms * float(mark.get_height()) / float(mark.get_width())) * 0.5, Vector2(ms, ms * float(mark.get_height()) / float(mark.get_width()))), false)


## 关键事件提示条（画面上方正中，按真实时间消失）：对我方有利的青色、不利的橙色。
func _callout_strip() -> void:
	# 放在我方名牌下面（派虫名单那排圆点再往下），不压擂台中间。
	var y := 196.0
	for c in _callouts:
		var alpha := clampf(float(c.life) / 0.35, 0.0, 1.0)
		var w := minf(minf(size.x * 0.3, 380.0), maxf(220.0, str(c.text).length() * 17.0 + 30.0))
		var r := Rect2(Vector2(18, y - 20), Vector2(w, 30))
		hud.draw_rect(r, Color(PAPER, 0.92 * alpha))
		hud.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), Color(Color("3e9e86") if c.good else Color("d9763e"), alpha))
		hud.draw_rect(r, Color(INK, 0.5 * alpha), false, 1.5)
		_text(str(c.text), r.position + Vector2(16, 22), 16, Color(Color("1f5e4f") if c.good else Color("8a3d14"), alpha))
		y += 36.0


func _roster() -> void:
	var mine: Array = roster.get("mine", []) if phase != "dispatch" else [] # 派虫时虫卡上都有，不再画这排圆点
	var dot := Plate.art(Plate.PLATE_ART + "team_dot.png")
	var hurt_icon := Plate.art(Plate.ICON_ART + "st_injured.png")
	for k in mine.size():
		var c := Vector2(36 + k * 34, 152)
		var hp_left := float(mine[k].get("hp", 1.0))
		# 一枚小圆章（美术画的 team_dot），外圈的弧是剩下的体力；倒下的灰掉；带伤的右上角贴一张绷带贴纸。
		if dot != null: hud.draw_texture_rect(dot, Rect2(c - Vector2(13, 13), Vector2(26, 26)), false, Color.WHITE if hp_left > 0.0 else Color(0.55, 0.53, 0.52, 0.85))
		hud.draw_arc(c, 14, -PI * 0.5, -PI * 0.5 + TAU * clampf(hp_left, 0.0, 1.0), 20, HP if hp_left < 0.5 else ENERGY, 3.5)
		if mine[k].get("injured", false) and hurt_icon != null: hud.draw_texture_rect(hurt_icon, Rect2(c + Vector2(3, -17), Vector2(16, 16)), false)
	var left := int(roster.get("theirs_left", -1))
	if left >= 0: _text(BattleText.ui("roster_left", {"n": left}), Vector2(size.x - 170, 156), 16, PAPER)


func _bubble_card() -> void:
	if not _bubble.has("text"): return
	# 对打、最后一击、回放时不显示底下的文字条（用户 2026-11-11：“打斗的时候，为什么这个虫子还在下面说话呀？……这个没必要吧？”）：
	# 只剩派虫、开打前的操作提示；对手村民的话和战后点评看赛后战报。
	if phase in ["fight", "ending", "replay"] or lots.active(): return
	var age := float(_bubble.age)
	if age > 2.8: return
	var alpha := minf(1.0, age / 0.15) * minf(1.0, (2.8 - age) / 0.4)
	var w := minf(size.x * 0.56, 640.0)
	var r := Rect2(Vector2(size.x * 0.5 - w * 0.5, 160.0 if phase == "dispatch" else size.y - 128), Vector2(w, 58))
	hud.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_paper(r, 0.0, Color("f2d27a"), alpha, "ur_card")
	var x := r.position.x + 14
	var tex := _portrait(str(_bubble.who))
	if tex != null:
		hud.draw_texture_rect(tex, Rect2(r.position + Vector2(8, -18), Vector2(64, 64)), false, Color(1, 1, 1, alpha))
		x += 70
	if not str(_bubble.who).is_empty(): _text(str(_bubble.who), Vector2(x, r.position.y + 20), 15, Color(INK, alpha * 0.8))
	_text(str(_bubble.text), Vector2(x, r.position.y + 44), 20, Color(INK, alpha))


func _report_card() -> void:
	var w := minf(size.x * 0.56, 680.0)
	var lines: Array[String] = []
	var per := maxi(8, int((w - 40.0) / 17.0))
	for s in _report:
		var rest := str(s)
		while rest.length() > per:
			lines.append(rest.substr(0, per)); rest = "　" + rest.substr(per)
		lines.append(rest)
	var h := 70.0 + lines.size() * 28.0
	if lines.is_empty(): h = 96.0
	var r := Rect2(Vector2(size.x * 0.5 - w * 0.5, minf(size.y * 0.5 - h * 0.5, size.y - h - 80.0)), Vector2(w, h))
	_paper(r, -0.008, Color("c9d8a8"))
	var title := BattleText.ui("report_title_by", {"who": _report_who}) if not _report_who.is_empty() else BattleText.ui("report_title")
	_text(title, r.position + Vector2(20, 34), 22, INK)
	var tex := _portrait(_report_who)
	if tex != null: hud.draw_texture_rect(tex, Rect2(r.position + Vector2(w - 92, -26), Vector2(80, 80)), false)
	if lines.is_empty():
		var won := BattleText.ui("report_won" if _winner == 0 else "report_lost")
		_text(BattleText.ui("report_stats", {"result": won, "mine": roundi(float(battle_log.sides[0].damage)), "theirs": roundi(float(battle_log.sides[1].damage)), "dodges": int(battle_log.sides[0].dodges)}), r.position + Vector2(20, 72), 18, INK)
	for k in lines.size(): _text(lines[k], r.position + Vector2(20, 70 + k * 28), 17, INK)


func _replay_tag() -> void:
	var bar := size.y * 0.07
	hud.draw_rect(Rect2(0, 0, size.x, bar), Color(0, 0, 0, 0.75))
	hud.draw_rect(Rect2(0, size.y - bar, size.x, bar), Color(0, 0, 0, 0.75))
	var blink := fmod(_real, 1.0) < 0.6
	if blink: hud.draw_circle(Vector2(size.x * 0.5 - 52, bar * 0.5), 7, HP)
	# 不写“回放”两个字：一个逆时针转的圆箭头（图标到了用 sign_replay）。
	var rc := Vector2(size.x * 0.5, bar * 0.5)
	var replay_icon := Icons.texture("sign_replay")
	if replay_icon != null: hud.draw_texture_rect(replay_icon, Rect2(rc - Vector2(16, 16), Vector2(32, 32)), false)
	else:
		hud.draw_arc(rc, 11.0, deg_to_rad(-200), deg_to_rad(60), 16, PAPER, 3.5)
		hud.draw_colored_polygon(PackedVector2Array([rc + Vector2(-17, -7), rc + Vector2(-6, -6), rc + Vector2(-13, 3)]), PAPER)


func _vignette(k: float) -> void:
	if k <= 0.01: return
	var edge := 60.0 * k
	for j in 6:
		var a := 0.12 * k * (1.0 - j / 6.0)
		hud.draw_rect(Rect2(0, 0, size.x, edge * (1.0 - j / 6.0)), Color(0, 0, 0, a))
		hud.draw_rect(Rect2(0, size.y - edge * (1.0 - j / 6.0), size.x, edge * (1.0 - j / 6.0)), Color(0, 0, 0, a))
	# 慢放的速度线。
	for n in 16:
		var ang := TAU * n / 16.0 + _real * 0.3
		var p0 := size * 0.5 + Vector2.from_angle(ang) * size.length() * 0.42
		var p1 := size * 0.5 + Vector2.from_angle(ang) * size.length() * 0.6
		hud.draw_line(p0, p1, Color(1, 1, 1, 0.12 * k), 3.0)


## 手账纸签：浅色纸、细描边、一角贴一截和纸胶带。
## 一张纸片。skin 给了通用界面组件的底板名（名牌用 ur_card 小卡片，自带胶带）就画那张图，返回 true；没给或缺图画原来的纸和胶带。
func _paper(r: Rect2, tilt: float, tape: Color, alpha: float = 1.0, skin: String = "") -> bool:
	var c := r.get_center()
	hud.draw_set_transform(c, tilt, Vector2.ONE)
	var local := Rect2(-r.size * 0.5, r.size)
	if skin == "ur_card" and Icons.name_card(hud, local, Transform2D(tilt, c), Color(1, 1, 1, alpha)):
		hud.draw_set_transform_matrix(Transform2D.IDENTITY)
		return true
	hud.draw_rect(Rect2(local.position + Vector2(3, 4), local.size), Color(0, 0, 0, 0.22 * alpha))
	hud.draw_rect(local, Color(PAPER, alpha))
	hud.draw_rect(local, Color(INK, 0.6 * alpha), false, 2.0)
	hud.draw_set_transform(c + Vector2(-r.size.x * 0.5 + 34, -r.size.y * 0.5 + 2), tilt - 0.35, Vector2.ONE)
	hud.draw_rect(Rect2(-28, -9, 56, 18), Color(tape, 0.75 * alpha))
	hud.draw_set_transform_matrix(Transform2D.IDENTITY)
	return false


func _bar(r: Rect2, ratio: float, col: Color) -> void:
	hud.draw_rect(r, Color(INK, 0.15))
	hud.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), col)
	hud.draw_rect(r, Color(INK, 0.7), false, 1.5)


func _text(t: String, at: Vector2, fs: int, col: Color) -> void:
	hud.draw_string(_font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## 居中写一行；room 给了，写不下就把字号缩小到写得下。
func _text_mid(t: String, at: Vector2, fs: int, col: Color, room: float = -1.0) -> void:
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	while room > 0.0 and w > room and fs > 9:
		fs -= 1
		w = _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	hud.draw_string(_font, at - Vector2(w * 0.5, 0.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _portrait(who: String) -> Texture2D:
	if who.is_empty() or not PORTRAITS.has(who): return null
	if not _portraits.has(who):
		var path: String = PORTRAITS[who]
		_portraits[who] = load(path) if ResourceLoader.exists(path) else null
	return _portraits[who]
