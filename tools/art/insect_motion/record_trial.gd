extends SceneTree
## 试画虫子的动作录像（2026-11-10 用户要求）：11-01 老画法的绿锹形虫，和照老画法试画的日本独角仙、菜粉蝶、碧伟蜓，
## 每只依次演：待机小动作、行走、转弯、原地掉头、威吓、几个招式、受击、被掀翻后蹬腿翻身，会飞的再加起飞、飞行、落地；
## 最后锹形虫和独角仙用真实的斗虫核心对打十来秒。每段上方一行中文字幕。背景是斗虫馆场地。
## 逐帧出图（窗口不抢焦点：工作目录放不提交的 override.cfg，命令带 --position）：
## Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##   --write-movie <目录>/frame.png --fixed-fps 30 --script res://tools/art/insect_motion/record_trial.gd [-- 只录的虫序号…]
## 姿态只由时间决定、帧数固定，结果可重复。不加 --write-movie 时只在屏幕外跑一遍（检查用），不出声。
## 录影片时带声音（2026-11-11 用户：录的视频都没有声音）：打开斗虫音效、放场地曲子。
## 写 .avi 时声音在 avi 里，写 png 序列时另出一个同名 .wav；转 mp4 时用 ffmpeg 一起合进去（-c:a aac -b:a 128k）。
const Rig = preload("res://ui/components/insect_rig.gd")
const RigMoves = preload("res://ui/battle/rig_moves.gd")
const Fx = preload("res://ui/battle/battle_fx.gd")
const Venue = preload("res://ui/battle/battle_venue.gd")
const Show = preload("res://ui/battle/battle_show.gd")
const Session = preload("res://runtime/game_session.gd")
const FPS := 30.0
const VIEW := Vector2(1280, 720)
const BODY := 150.0 ## 录像里虫子的体长（像素）
const TRIAL := "res://art_work/insect_trial_rigs_20261110/"
const OLD_STAG := "res://assets/minigames/battle/rigs/stag_beetle_rig.json"
## 第三版名单（2026-11-11 换进游戏，斗虫会话改）：旧录像段里写的虫名按“长相最近”对到新名，取数值、显示都用新名；
## 骨架文件不在了（旧编号部件、别的会话的临时目录）就按新名从物品表的 rig 字段找第三版骨架，再没有就用 11-01 的锹形虫。
const V3 := {"绿锹形虫": "锹形虫", "锯锹形虫": "锹形虫", "日本独角仙": "独角仙", "大刀螳螂": "螳螂", "碧伟蜓": "红蜻蜓", "七星瓢虫": "瓢虫", "悦目金蛛": "跳蛛", "日本弓背蚁": "蚂蚁", "菜粉蝶": "凤蝶"}
static func v3_name(name: String) -> String: return str(V3.get(name, name))
static func rig_path(path: String, name: String) -> String:
	var rid := str(preload("res://runtime/insect_ecology_catalog.gd").species_id(v3_name(name.get_slice("（", 0))))
	var rel := str(preload("res://runtime/game_config.gd").Catalog.doc().get("items", {}).get(rid, {}).get("rig", ""))
	if rel != "" and FileAccess.file_exists("res://" + rel): return "res://" + rel # 有第三版骨架就用第三版的
	return path if path != "" and FileAccess.file_exists(path) else OLD_STAG
## 字幕里的旧虫名换成新名。
static func v3_text(text: String) -> String:
	for k in V3: text = text.replace(k, str(V3[k]))
	return text

## 每只虫：名字、骨架、体形、颜色（招式特效带的系色）、三个招式 [中文名, 动作, 特效]、会不会飞。
const INSECTS := [
	{"name": "绿锹形虫（11-01 的老画法）", "rig": OLD_STAG, "kind": "stag", "element": "甲",
		"moves": [["夹击", "pinch", "pinch"], ["上挑", "uplift", "lift"], ["甩抛", "throw", "toss"]], "fly": false},
	{"name": "日本独角仙（照老画法试画）", "rig": TRIAL + "001/insect_001_rig.json", "kind": "horn", "element": "甲",
		"moves": [["上挑", "uplift", "lift"], ["顶撞", "butt", "butt"], ["推挤", "shove", "shove"]], "fly": false},
	{"name": "菜粉蝶（照老画法试画）", "rig": TRIAL + "028/insect_028_rig.json", "kind": "butterfly", "element": "翅",
		"moves": [["扇翅起风", "fan", "fan"], ["拍翅", "fan", "wingslap"], ["撒鳞粉", "fan", "sand"]], "fly": true},
	{"name": "碧伟蜓（照老画法试画）", "rig": TRIAL + "039/insect_039_rig.json", "kind": "dragonfly", "element": "翅",
		"moves": [["空中扑击", "dive", "dive"], ["拍翅", "fan", "wingslap"], ["咬", "pinch", "pinch"]], "fly": true},
]

var frames := 0
var layer: CanvasLayer
var title: Label
var caption: Label
var venue
var fx
var rig
var pos := Vector2.ZERO
var heading := 0.0 ## 0 是头朝上
var gait := 0.0
var clock := 0.0
var body_px := BODY ## 单独表演的体长；断肢演示放大到 200
var sound := false ## 录影片时才出声


## 放场地曲子（游戏里由 farm.gd 按场地压入，这里没有农场，直接放）。
func _music(kind: String) -> void:
	var audio = root.get_node_or_null("Audio")
	if sound and audio != null: audio.music(str(Venue.MUSIC.get(kind, "battle")), 0.3)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size = Vector2i(VIEW)
	var want: Array = Array(OS.get_cmdline_user_args()).map(func(a): return int(a))
	venue = Venue.new(); root.add_child(venue)
	venue.setup("hall", "", VIEW, VIEW * 0.5 + Vector2(0, 20), VIEW.y * 0.37)
	sound = Engine.get_write_movie_path() != ""
	fx = Fx.new(); fx.sound_enabled = sound; fx.unit = BODY * 0.42; fx.z_index = 20; root.add_child(fx)
	_music("hall")
	layer = CanvasLayer.new(); layer.layer = 50; root.add_child(layer)
	title = _label(26, Vector2(0, 14))
	caption = _label(22, Vector2(0, 52))
	for i in INSECTS.size():
		if not want.is_empty() and not want.has(i): continue
		if not FileAccess.file_exists(str(INSECTS[i].rig)):
			print("没有骨架，跳过：", INSECTS[i].name, " ", INSECTS[i].rig)
			continue
		await show_insect(INSECTS[i])
	if want.is_empty() or want.has(9): await fight()
	if want.is_empty() or want.has(10): await sever_demo()
	if want.has(11): await duels()
	if want.has(12): await feel_compare()
	if want.has(13): await venues_tour()
	if want.has(14): await splash_demo()
	if want.has(15): await feel_check()
	if want.has(16): await jaw_idle()
	if want.has(17): await intro_demo()
	if want.has(18): await finisher_demo()
	if want.has(19): await showcase()
	if want.has(20): await duel_screen_demo()
	if want.has(21): await victory_screen_demo()
	if want.has(22): await legs_demo()
	if want.has(23): await music_tour()
	if want.has(24): await music_tour2()
	if want.has(25): await new_bugs_showcase()
	if want.has(26): await class_showcase()
	if want.has(27): await class_showcase(0, 4) # 分两段录（2026-11-12：一段录完 8 场，AVI 超过 500 MB 后半截会坏，画面反复跳回旧帧）
	if want.has(28): await class_showcase(4, 8)
	if want.has(29): await class_showcase(0, 3, FLY_SHOWS) # 飞的对地面的三场
	if want.has(30): await class_showcase(3, 6, FLY_SHOWS) # 远程对近身的三场
	if want.has(31): await class_showcase(0, 1, FULL_SHOW) # 拉长节奏后的完整一场
	if want.has(32): await class_showcase(0, 1, PICK_SHOW) # 2026-11-14 用户：挑几只虫打一架（分两次录，免得 AVI 太大）
	if want.has(33): await class_showcase(1, 2, PICK_SHOW)
	for k in LATEST_SHOW.size():
		if want.has(34 + k): await class_showcase(k, k + 1, LATEST_SHOW) # 2026-11-16 用户：再录一段最新的斗虫（新特效图接进来之后），一场一段
	print("FRAMES ", frames, " 约 %.1f 秒" % (frames / FPS))
	quit()


func _label(size: int, at: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("fff6dc"))
	l.add_theme_color_override("font_outline_color", Color("2a1a10")); l.add_theme_constant_override("outline_size", 9)
	l.position = at; l.size = Vector2(VIEW.x, size + 12)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(l)
	return l


## 推进一帧：特效、场地、时钟都走 1/30 秒。
func tick() -> void:
	fx.advance(1.0 / FPS)
	venue.advance(1.0 / FPS)
	clock += 1.0 / FPS
	await process_frame
	frames += 1


func place() -> void:
	rig.position = pos
	rig.rotation = heading
	rig.scale = Vector2.ONE * body_px / rig.body_length()


func forward() -> Vector2: return Vector2.UP.rotated(heading)


## 一只虫从头演到尾。
func show_insect(bug: Dictionary) -> void:
	if rig != null: rig.queue_free()
	rig = Rig.new()
	rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(rig); root.move_child(rig, venue.get_index() + 1)
	rig.z_index = 10 # 腿、翅的层级是负的，整只抬高，别被场地背景盖住
	rig.setup({"rig": rig_path(str(bug.rig), str(bug.name)), "motion": str(bug.kind)})
	pos = VIEW * 0.5 + Vector2(0, 70); heading = 0.0; gait = 0.0
	title.text = v3_text(str(bug.name))
	var color: Color = Fx.element_color(str(bug.element))
	# 一、待机
	var groom: bool = not str(bug.kind) in ["butterfly", "dragonfly"]
	var idle_text: String = {"stag": "开合大颚", "horn": "低头拱一下", "butterfly": "翅膀慢慢开合、快扇两下", "dragonfly": "腹部一翘一翘、头快速转动"}.get(str(bug.kind), "")
	await pose_for("待机：呼吸、触角各自探动、" + idle_text, "idle", 1.7, 2.2 if not str(bug.kind) == "butterfly" else 2.6)
	if groom: await pose_for("待机：用前足理触角", "idle", 4.85, 1.2)
	if str(bug.kind) == "butterfly": await pose_for("待机：翅膀快扇两下", "idle", 5.8, 1.0)
	# 二、行走、转弯、掉头
	await walk("行走：三足步态，抬腿、落脚、往后划" if not bool(bug.fly) else "扑翅移动", 1.8, 70.0, 0.0)
	await walk("转弯：外侧足迈大步、内侧足小步", 1.6, 55.0, 1.0)
	await about("原地掉头：三步转 180 度，前后足交替挪")
	await walk("走回来", 1.2, 70.0, -0.6)
	# 三、威吓和招式
	await pose_for("威吓：撑高身子" + {"stag": "、大颚张到最大", "horn": "、昂起角", "butterfly": "、翅膀猛地张开", "dragonfly": "、腹部翘起"}.get(str(bug.kind), ""), "threat", 0.0, 1.6)
	for m in bug.moves: await strike(str(m[0]), str(m[1]), str(m[2]), color)
	# 四、受击、掀翻
	await hit()
	await flipped()
	# 五、会飞的：起飞、飞一圈、落地
	if bool(bug.fly): await flight()
	await pose_for("", "idle", 0.0, 0.6)


func pose_for(text: String, action: String, t0: float, seconds: float) -> void:
	if text != "": caption.text = text
	for k in int(seconds * FPS):
		rig.pose(action, t0 + k / FPS)
		place()
		await tick()


## 走：speed 像素每秒，turn 是转向快慢（弧度每秒，正往右）。
func walk(text: String, seconds: float, speed: float, turn: float) -> void:
	caption.text = text
	for k in int(seconds * FPS):
		heading += turn / FPS
		pos += forward() * speed / FPS
		gait += (speed / BODY * 1.6 + absf(turn) * 0.22) / FPS
		rig.set_meta("turn", clampf(turn / 1.5, -1.0, 1.0))
		rig.pose("crawl", gait)
		place()
		await tick()
	rig.set_meta("turn", 0.0)


func about(text: String) -> void:
	caption.text = text
	for k in int(Rig.ABOUT * FPS) + 1:
		rig.pose("about", minf(k / FPS, Rig.ABOUT))
		place()
		await tick()
	heading += PI # 动作里身子转了半圈，换回到节点上
	await pose_for("", "idle", 0.0, 0.3)


## 出一招：前摇、发力、收招；发力那一拍放招式特效，打向前方一个虫身远的地方。
func strike(text: String, action: String, effect: String, color: Color) -> void:
	caption.text = "招式：" + text
	var length := RigMoves.length(action)
	var hit_at := length * float(RigMoves.STRIKE_AT.get(action, 0.0))
	var done := false
	for k in int(length * FPS) + 1:
		var t := minf(k / FPS, length)
		rig.pose(action, t)
		place()
		if not done and t >= hit_at:
			done = true
			var target := pos + forward() * BODY * 0.95
			fx.play(effect, pos + forward() * BODY * 0.35, {"to": target, "dir": forward(), "color": color, "scale": 1.0})
			if not effect in ["fan", "wingslap", "sand"]: fx.play("hit", target, {"dir": forward(), "color": color})
		await tick()
	await pose_for("", "idle", 0.0, 0.45)


func hit() -> void:
	caption.text = "受击：往后一挫、压扁、触角甩开，再弹回来站稳"
	fx.play("heavy", pos + forward() * BODY * 0.2, {"dir": -forward()})
	await pose_for("", "hit", 0.0, 0.6)
	await pose_for("", "idle", 0.0, 0.3)


func flipped() -> void:
	caption.text = "被掀翻：翻过去，仰面蹬腿，再借力翻回来"
	fx.play("flip", pos, {})
	await pose_for("", "toss", 0.0, Rig.TOSS)
	await pose_for("", "on_back", Rig.TOSS, 1.6)
	await pose_for("", "right", 0.0, Rig.RIGHT)
	await pose_for("", "idle", 0.0, 0.4)


## 起飞、飞一个弧、落地。
func flight() -> void:
	caption.text = "起飞"
	await pose_for("", "takeoff", 0.0, Rig.TAKEOFF)
	caption.text = "飞行"
	for k in int(2.0 * FPS):
		heading += 1.4 / FPS
		pos += forward() * 120.0 / FPS
		rig.pose("fly", k / FPS)
		place()
		await tick()
	caption.text = "落地"
	await pose_for("", "land", 0.0, Rig.LAND)


## 锹形虫对独角仙，真实斗虫核心打完整一场（2026-11-11 用户要求，约 50 秒）：新布局（观众在上沿、斗盆放大、虫子放大）。
## 演示调高：双方亲密度 600（暴击率 0.35）、攻击 ×1.3（更容易断肢），伤害倍率 1.5（一场约 50 秒），1.3 倍速；
## 种子 9 这场有开场暴击和掀翻、锹形虫断一边大颚和一条足、独角仙断一条足（种子是扫出来挑的，见 seed_search）。
const FIGHT_SEED := 9
func fight() -> void:
	var horn_rig := TRIAL + "001/insect_001_rig.json"
	if not FileAccess.file_exists(horn_rig): horn_rig = OLD_STAG
	if rig != null: rig.queue_free(); rig = null
	venue.visible = false
	var s = Session.new()
	var me: Dictionary = s._rival_actor(s.InsectLife.Catalog.species_id(v3_name("锯锹形虫")), 7, "showcase", "showcase|stag")
	var them: Dictionary = s._rival_actor(s.InsectLife.Catalog.species_id(v3_name("日本独角仙")), 7, "showcase", "showcase|horn")
	me.actor.id = "mine"; them.actor.id = "theirs"
	for a in [me.actor, them.actor]:
		a["affection"] = 600
		a.stats["攻击"] = float(a.stats["攻击"]) * 1.3
	var opts: Dictionary = s.Config.arena().duplicate(true)
	opts["hp_scale"] = 1.5
	var arena = s.Arena.new()
	arena.configure(me.actor, them.actor, opts, FIGHT_SEED)
	var show = Show.new(); show.size = VIEW
	root.add_child(show); root.move_child(show, 0)
	show.sound_enabled = sound
	show.set_venue("hall", ""); _music("hall")
	show.set_content_visuals({"names": {"mine": "绿锹形虫", "theirs": "日本独角仙"}, "rigs": {"mine": OLD_STAG, "theirs": horn_rig}})
	show.arena_radius = float(opts.get("radius", 10.0)); show.melee_range = float(opts.get("melee_range", 1.0))
	show.time_scale = 2.0
	# 字幕一行放左下角，不挡上面的名牌。
	title.text = "绿锹形虫对日本独角仙（演示：已调高伤害、暴击、断肢率，两倍速）"
	title.add_theme_font_size_override("font_size", 17)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector2(14, VIEW.y - 34)
	caption.text = ""
	var after := -1.0
	var counts := {}
	for k in int(66.0 * FPS):
		var res: Dictionary = arena.advance(1.0 / FPS * show.time_scale * show.sim_scale())
		for e in res.get("events", []):
			for key in ["critical", "flip", "sever"]:
				if e.has(key) and (key != "critical" or e.critical): counts[key] = int(counts.get(key, 0)) + 1
			if float(e.get("damage", 0.0)) > 0.0: counts["hit"] = int(counts.get("hit", 0)) + 1
		show.present("battle", arena.snapshot(), false, res.get("events", []))
		await process_frame
		frames += 1
		var dead := false
		for a2 in arena.snapshot().get("actors", []): if float(a2.get("hp", 1.0)) <= 0.0: dead = true
		if dead and after < 0.0: after = 0.0
		if after >= 0.0:
			after += 1.0 / FPS
			if after > 3.2: break # 最后一击定格、胜者亮相，回放之前收
	print("对打 %.1f 秒：" % (frames / FPS), counts)
	show.queue_free()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 14)
	title.add_theme_font_size_override("font_size", 26)


## 四场不同体形的对战（2026-11-11 用户要求“再录几个不同的虫对战的视频”）：大树桩擂台，正常数值（不调高），一倍速。
## 正常数值下一场核心只打 10～25 秒，两倍速太短，所以用一倍速、挑 15～22 秒打完的种子（.test_runs/seed_pairs.gd 扫的）。
## 图鉴里没有跳蛛：跳蛛用 11-01 的骨架、数值按悦目金蛛；绿锹形虫用 11-01 的骨架、数值按锯锹形虫。
## 大刀螳螂、七星瓢虫用手工拼骨架分支（claude/manual-rigs）的最新布局，录像前取到 .test_runs/rig063、rig009（布局里写了 parts_dir）。
const DUELS := [
	{"title": "大刀螳螂 对 绿锹形虫", "note": "镰刀对大颚；绿锹形虫用 11-01 骨架、数值按锯锹形虫",
		"a": ["大刀螳螂", "大刀螳螂", "res://.test_runs/rig063/insect_063_rig.json"], "b": ["锯锹形虫", "绿锹形虫", OLD_STAG], "seed": 1},
	{"title": "碧伟蜓 对 菜粉蝶", "note": "会飞的对会飞的",
		"a": ["碧伟蜓", "碧伟蜓", TRIAL + "039/insect_039_rig.json"], "b": ["菜粉蝶", "菜粉蝶", TRIAL + "028/insect_028_rig.json"], "seed": 4},
	{"title": "跳蛛 对 日本弓背蚁", "note": "小虫对小虫；图鉴里没有跳蛛，用 11-01 跳蛛骨架、数值按悦目金蛛；蚂蚁用 11-01 骨架",
		"a": ["悦目金蛛", "跳蛛", "res://assets/minigames/battle/rigs/jumping_spider_rig.json"], "b": ["日本弓背蚁", "日本弓背蚁", "res://assets/minigames/battle/rigs/ant_rig.json"], "seed": 112},
	{"title": "日本独角仙 对 七星瓢虫", "note": "大小差距按视距规则：大的按大型 1.25，小的同倍数",
		"a": ["日本独角仙", "日本独角仙", TRIAL + "001/insect_001_rig.json"], "b": ["七星瓢虫", "七星瓢虫", "res://.test_runs/rig009/insect_009_rig.json"], "seed": 49},
]
func duels() -> void:
	for n in DUELS.size():
		await _duel(DUELS[n], "第 %d 场：%s" % [n + 1, DUELS[n].title], "%s（正常数值，一倍速）" % DUELS[n].note, Show.FEEL_NEW_DEFAULT)
	_reset_captions()


## 打击感新旧对比（2026-11-11 主管转用户：做成新旧两套，同一场新旧各录一遍拼起来，用户看完再定）：
## 第 1 场（大刀螳螂对绿锹形虫，同一种子）先按现在的做法录、再按改后的做法录。
func feel_compare() -> void:
	var d: Dictionary = DUELS[0]
	await _duel(d, "现在的：%s" % d.title, "打击感：现在的做法（正常数值，一倍速）", false)
	await _duel(d, "改后的：%s" % d.title, "打击感：改后的做法——冲击量震屏、轻中重三档、受击挤压回弹、出招前后缩蓄力（同一场、同一种子）", true)
	_reset_captions()


func _reset_captions() -> void:
	caption.add_theme_font_size_override("font_size", 22)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0, 52)
	caption.text = ""


## 液体飞溅序列帧演示（2026-11-11 主管：出图的飞溅接进游戏后录一段有声短片）：先在空擂台上依次放受击甩出（轻、中、重）、
## 断口溅开、五种系色的喷液命中，水渍留在地上慢慢变淡；再接一段正常对打（新版打击感）。
const SPLASH_SPRAY := [["甲", "甲系（琥珀）"], ["刃", "刃系（冰蓝）"], ["翅", "翅系（薄荷）"], ["毒", "毒系（紫）"], ["neutral", "无系（奶黄）"]]
func splash_demo() -> void:
	if rig != null: rig.queue_free(); rig = null
	venue.visible = true
	var stains := Node2D.new(); stains.z_index = 4; root.add_child(stains)
	fx.ground = stains
	fx.feel_new = true
	fx.unit = 120.0 # 游戏里 1280×720 下大型虫体长约 105 像素，特效单位是它的 1.15 倍
	var c: Vector2 = venue.center
	title.text = "体液飞溅：出图的序列帧"
	_reset_captions()
	var hits := [["受击甩出（轻）", Vector2(-280, -40), Vector2.LEFT, "light"], ["受击甩出（中）", Vector2(280, -40), Vector2.RIGHT, "medium"],
		["受击甩出（重，甩出三股）", Vector2(-60, -150), Vector2.UP, "heavy"], ["受击甩出（重）", Vector2(60, 150), Vector2(0.4, 1.0).normalized(), "heavy"]]
	for h in hits:
		caption.text = h[0]
		fx.play("hit", c + h[1], {"dir": h[2], "tier": h[3]})
		await _hold(1.3)
	caption.text = "断口喷体液、断块落地溅开"
	fx.play("gore", c + Vector2(-140, 60))
	await _hold(1.3)
	for k in SPLASH_SPRAY.size():
		caption.text = "喷液命中：" + SPLASH_SPRAY[k][1]
		var to: Vector2 = c + Vector2(-300 + k * 150, 40 if k % 2 == 0 else -60)
		fx.play("spray", c + Vector2(-420, 230), {"to": to, "color": Fx.element_color(SPLASH_SPRAY[k][0])})
		await _hold(1.2)
	caption.text = "水渍留在地上，4 秒内慢慢变淡"
	await _hold(2.5)
	fx.clear(); fx.ground = null; stains.queue_free()
	await _duel(DUELS[0], "体液飞溅：正常对打", "%s（正常数值，一倍速，新版打击感）" % DUELS[0].title, true, "hall", "", 16.0)
	_reset_captions()


## 加强后的打击感（2026-11-11 主管：重击震屏约 14 像素等，录一段有声短片）：和对比视频同一场、同一种子，
## 每次命中在下方写出是哪一档、停多久、震多少，方便和对比视频后半段对着看。
var _tagging := false
func feel_check() -> void:
	_tagging = true
	await _duel(DUELS[0], "加强后的打击感：%s" % DUELS[0].title, "", true)
	_tagging = false
	_reset_captions()


func _tag_hits(events: Array, snap: Dictionary) -> void:
	if events.is_empty(): return
	caption.add_theme_font_size_override("font_size", 22)
	var acts: Array = snap.get("actors", [])
	for e in events:
		var dmg := float(e.get("damage", 0.0))
		var b := int(e.get("target", -1))
		if dmg <= 0.0 or e.get("miss", false) or b < 0 or b >= acts.size(): continue
		var hpm := float(acts[b].get("stats", {}).get("血量", 100.0))
		if float(acts[b].get("hp", 1.0)) <= 0.0: caption.text = "最后一击（重档）：停 0.15 秒、震屏约 14 像素、慢放推近"
		elif e.get("critical", false): caption.text = "暴击（重档）：停 0.12 秒、震屏约 14 像素、身体压得最扁"
		elif dmg > hpm * 0.12: caption.text = "重击（中档）：停 0.05 秒、震屏约 4 像素、被打退更远"
		elif dmg < hpm * 0.04: caption.text = "擦边（轻档）：小火花、不停顿、几乎不震"
		else: caption.text = "普通命中（中档）：停 0.05 秒、震屏约 4 像素"


## 开打前动画、终结动画（2026-11-11 用户：“要再做一个开打前的动画和最后击败的处决的一个动画”，还问甲虫怎么打不过螳螂）。
## 对局挑有代表性的种子（.test_runs/pair_scan.gd 扫的：打 5～10 秒、结果和 100 场的多数一样）。
const SHOWS := {
	"stag_mantis": {"title": "绿锹形虫 对 大刀螳螂", "note": "数值按锯锹形虫；真实核心 100 场里锯锹形虫赢六成多，这场它赢", "venue": ["hall", ""],
		"a": ["锯锹形虫", "绿锹形虫", OLD_STAG], "b": ["大刀螳螂", "大刀螳螂", "res://.test_runs/rig063/insect_063_rig.json"], "seed": 8},
	"horn_spider": {"title": "日本独角仙 对 跳蛛", "note": "跳蛛用 11-01 骨架、数值按悦目金蛛", "venue": ["spar", "forest"],
		"a": ["日本独角仙", "日本独角仙", TRIAL + "001/insect_001_rig.json"], "b": ["悦目金蛛", "跳蛛", "res://assets/minigames/battle/rigs/jumping_spider_rig.json"], "seed": 9},
	"dragonfly_butterfly": {"title": "碧伟蜓 对 菜粉蝶", "note": "会飞的对会飞的", "venue": ["spar", "river"],
		"a": ["碧伟蜓", "碧伟蜓", TRIAL + "039/insect_039_rig.json"], "b": ["菜粉蝶", "菜粉蝶", TRIAL + "028/insect_028_rig.json"], "seed": 36},
	"mantis_ant": {"title": "大刀螳螂 对 日本弓背蚁", "note": "蚂蚁用 11-01 骨架", "venue": ["festival", ""],
		"a": ["大刀螳螂", "大刀螳螂", "res://.test_runs/rig063/insect_063_rig.json"], "b": ["日本弓背蚁", "日本弓背蚁", "res://assets/minigames/battle/rigs/ant_rig.json"], "seed": 18},
}
const ELEMENT_NAMES := {"甲": "甲系：六角甲纹裂开", "刃": "刃系：交叉刀光", "翅": "翅系：旋风", "毒": "毒系：毒泡迸开", "neutral": "无系：星芒"}


func intro_demo() -> void:
	for key in ["stag_mantis", "dragonfly_butterfly", "horn_spider"]:
		var d: Dictionary = SHOWS[key]
		await _duel(d, "开打前动画：%s" % d.title, "两只从两边爬进来 → 按体形威吓（张颚、举镰、展翅、昂角）→ 名牌滑进来 → “开打”盖章、锣响（按任意键可跳过）", true, d.venue[0], d.venue[1], 5.2)
	_reset_captions()


## 终结动画：每场悄悄快进到打完前 2.5 秒再录。
func finisher_demo() -> void:
	var won := {"stag_mantis": "甲", "mantis_ant": "刃", "dragonfly_butterfly": "翅"}
	for key in won:
		var d: Dictionary = SHOWS[key]
		await _duel(d, "终结动画（%s）：%s" % [ELEMENT_NAMES[won[key]], d.title], "最后一击前慢放推近 → 按赢家的系出终结特效 → 输的被顶开、翻倒蹬腿 → 赢的亮相、头上盖“胜”", true, d.venue[0], d.venue[1], 32.0, 2.5)
	_reset_captions()


## 开场对决画面（2026-11-11 用户要重做：两边各一只做动作、中间闪电劈开、两边颜色不一样）：两场各录开场和刚开打。
func duel_screen_demo() -> void:
	for key in ["stag_mantis", "dragonfly_butterfly"]:
		var d: Dictionary = SHOWS[key]
		await _duel(d, "", "", true, d.venue[0], d.venue[1], 4.6)
	_reset_captions()


## 胜利画面（同日用户：赢的虫放正中做动作、放烟花彩纸）：两场各从打完前 1.2 秒录到胜利画面放完。
func victory_screen_demo() -> void:
	for key in ["horn_spider", "mantis_ant"]:
		var d: Dictionary = SHOWS[key]
		await _duel(d, "", "", true, d.venue[0], d.venue[1], 32.0, 1.2)
	_reset_captions()


## 开场、胜利画面里的腿（2026-11-11 用户：“最后的胜利画面跟一开始的开局画面，这个虫子都没有脚”）：两场开场、两场胜利画面。
func legs_demo() -> void:
	for key in ["stag_mantis", "horn_spider"]:
		var d: Dictionary = SHOWS[key]
		await _duel(d, "", "", true, d.venue[0], d.venue[1], 3.0)
	for key in ["horn_spider", "mantis_ant"]:
		var d: Dictionary = SHOWS[key]
		await _duel(d, "", "", true, d.venue[0], d.venue[1], 32.0, 0.8)
	_reset_captions()


## 斗虫曲（2026-11-11 用户嫌 BGM 太平淡、要按情况换曲）：每个场合放 12 秒，标题写是哪个场合；最后一场完整对打，危急时标题写出来。
var _tune := ""
var _tag_hot := false
var _tour_base := false ## 轮放各场合时只放原曲（12 秒的短局后半都会切危急版，听不清原样）
const MUSIC_TOUR := [["田园切磋（广场、田埂、草地）", "horn_spider", "spar", "plaza", ""], ["水边切磋（河边、沙滩）", "dragonfly_butterfly", "spar", "river", ""],
	["林地切磋", "horn_spider", "spar", "forest", ""], ["试炼之窟", "mantis_ant", "trial", "", ""], ["斗虫馆（段位赛、挑战）", "stag_mantis", "hall", "", ""],
	["夏斗虫大会", "mantis_ant", "festival", "", ""], ["斗虫大会·决赛", "stag_mantis", "festival", "", "final"], ["远古虫、强敌（试炼之窟深处）", "horn_spider", "trial", "", "boss"]]
func music_tour() -> void:
	_tour_base = true
	for m in MUSIC_TOUR:
		var d: Dictionary = SHOWS[m[1]].duplicate(); d["tier"] = m[4]
		await _duel(d, "场合：%s" % m[0], "", true, m[2], m[3], 12.0)
	_tour_base = false
	_tag_hot = true
	var full: Dictionary = SHOWS["stag_mantis"].duplicate(); full["seed"] = 99 # 打 22.7 秒、锹形虫赢（pair_scan 扫的）
	await _duel(full, "完整一场：绿锹形虫 对 大刀螳螂（斗虫馆）", "", true, "hall", "", 45.0)
	_tag_hot = false
	_reset_captions()


## 斗虫曲重写后（2026-11-11 用户：“这好像就是同一首旋律啊……配乐要完全不一样”）：8 个场合每首 15 秒，标题写场合、拍子、调式；
## 都用打得久的那场（种子 99，22.7 秒），免得 15 秒里打完、胜利乐句把曲子打断。
const MUSIC_TOUR2 := [["田园切磋（广场、田埂、草地）· 2/4 · D 大调五声 · 132", "spar", "plaza", ""], ["水边切磋（河边、沙滩）· 6/8 · A 多利亚 · 112", "spar", "river", ""],
	["林地切磋 · 4/4 · E 小调 · 120", "spar", "forest", ""], ["试炼之窟 · 4/4 · C 弗里几亚 · 96", "trial", "", ""], ["斗虫馆 · 4/4 · G 小调 · 140", "hall", "", ""],
	["夏斗虫大会 · 2/4 · F 大调 · 150", "festival", "", ""], ["斗虫大会·决赛 · 4/4 中段 7/8 · B♭ 小调 · 160", "festival", "", "final"], ["远古虫、强敌 · 5/4 · C♯ 和声小调 · 84", "trial", "", "boss"]]
func music_tour2() -> void:
	_tour_base = true
	for m in MUSIC_TOUR2:
		var d: Dictionary = SHOWS["stag_mantis"].duplicate(); d["seed"] = 99; d["tier"] = m[3]
		await _duel(d, m[0], "", true, m[1], m[2], 15.0)
	_tour_base = false
	_reset_captions()


## 和游戏里一样：画面要的曲子变了就换（交叉淡入淡出 1.6 秒，头一首 0.4 秒）。
func _follow_music(show) -> void:
	var tr: String = show.venue.music(show.music_tier) if _tour_base else show.music_track()
	if tr == _tune: return
	var first := _tune == ""
	_tune = tr
	print("换曲 %.1f 秒 → %s" % [frames / FPS, tr])
	var audio = root.get_node_or_null("Audio")
	if sound and audio != null: audio.music(tr, 0.4 if first else 1.6)


## 第三版新虫（2026-11-11 用户要“用新的那些虫子”，之前视频里出现过的不要）：四场、八种，种子是主管按 10～15 秒打完挑的
## （.test_runs/pair_scan_v3.gd）。骨架留空，按虫名从物品表找第三版骨架（rig_path）。看得清、大小、名牌这几条的验收也用这四场。
const NEW_SHOWS := [
	{"title": "盲蛛 对 蚰蜒", "venue": ["spar", "forest"], "seed": 1, "a": ["盲蛛", "盲蛛", ""], "b": ["蚰蜒", "蚰蜒", ""]},
	{"title": "巨脉蜻蜓 对 原蜚蠊", "venue": ["spar", "river"], "seed": 22, "a": ["巨脉蜻蜓", "巨脉蜻蜓", ""], "b": ["原蜚蠊", "原蜚蠊", ""]},
	{"title": "熔岩甲 对 蜈蚣", "venue": ["hall", ""], "seed": 14, "a": ["熔岩甲", "熔岩甲", ""], "b": ["蜈蚣", "蜈蚣", ""]},
	{"title": "奇虾 对 板足鲎", "venue": ["trial", ""], "seed": 4, "a": ["奇虾", "奇虾", ""], "b": ["板足鲎", "板足鲎", ""]},
]
## “打起来各不一样”（2026-11-12 主管：用户问斗虫新版做完没有）：8 场、每场两类各一只，正好 16 类；
## 种子挑的是打 10～15 秒、双方的招牌招和专属招都放得出来的（.test_runs/battle_audit/scan_classes.gd）。
## 画面顶上两行字幕写这场是哪两类、看点是什么（字幕是给用户看的说明，游戏画面本身照旧不写字）；倒下后录 4 秒就换下一场，全片 3 分钟以内。
const CLASS_SHOWS := [
	{"title": "第 1 场　角斗·独角仙 对 坚壳·长臂天牛", "kan": "看点：独角仙掀翻、叉角挑飞；长臂天牛缩壳反撞、长臂横扫", "venue": ["hall", ""], "seed": 3, "a": ["独角仙", "独角仙", ""], "b": ["长臂天牛", "长臂天牛", ""]},
	{"title": "第 2 场　疾走·虎甲 对 喷液·椿象", "kan": "看点：虎甲绕圈疾跑、追猎连咬；椿象拉开距离远喷、地上留臭气团", "venue": ["spar", "forest"], "seed": 1, "a": ["虎甲", "虎甲", ""], "b": ["椿象", "椿象", ""]},
	{"title": "第 3 场　飞猎·红蜻蜓 对 鸣跳·蝼蛄", "kan": "看点：红蜻蜓一直飞着、收翅俯冲；蝼蛄钻进土里、从脚下拱出", "venue": ["spar", "river"], "seed": 6, "a": ["红蜻蜓", "红蜻蜓", ""], "b": ["蝼蛄", "蝼蛄", ""]},
	{"title": "第 4 场　蛛·络新妇 对 蜂·胡蜂", "kan": "看点：络新妇远远吐丝、甩丝，再远跳扑上去；胡蜂绕到侧后连螫", "venue": ["practice", ""], "seed": 2, "a": ["络新妇", "络新妇", ""], "b": ["胡蜂", "胡蜂", ""]},
	{"title": "第 5 场　水虫·龙虱 对 毒螫·蜈蚣", "kan": "看点：龙虱憋气潜下去、抱住刺吸；蜈蚣钳住尾刺、毒颚缠身", "venue": ["spar", "river"], "seed": 28, "a": ["龙虱", "龙虱", ""], "b": ["蜈蚣", "蜈蚣", ""]},
	{"title": "第 6 场　萤光·狐火甲 对 卷甲·鼠妇", "kan": "看点：狐火甲隔着距离放磷火、射光；鼠妇卷成球滚过去撞", "venue": ["trial", ""], "seed": 4, "a": ["狐火甲", "狐火甲", ""], "b": ["鼠妇", "鼠妇", ""]},
	{"title": "第 7 场　蝶蛾·枯叶蝶 对 伏击·螳螂", "kan": "看点：枯叶蝶飘飞撒粉、合翅隐身；螳螂静伏突抓、举镰威吓", "venue": ["spar", "forest"], "seed": 4, "a": ["枯叶蝶", "枯叶蝶", ""], "b": ["螳螂", "螳螂", ""]},
	{"title": "第 8 场　蝉·金蝉 对 蚁·蚂蚁", "kan": "看点：金蝉趴着鸣叫、金声压攻防；蚂蚁贴上群咬、举重掀翻", "venue": ["hall", ""], "seed": 16, "a": ["金蝉", "金蝉", ""], "b": ["蚂蚁", "蚂蚁", ""]},
]
## 飞的对地面的、远程对近身的六场（2026-11-12 用户看第三版视频：还是基本近身搏斗，飞的和地面的看着没区别）。种子按“飞着的时间、拉开的时间”挑的。
const FLY_SHOWS := [
	{"title": "第 1 场　飞猎·红蜻蜓 对 角斗·独角仙", "kan": "看点：红蜻蜓一直飞着（虫身大一圈、影子落在下面），独角仙咬不着，只能等它俯冲下来还手", "venue": ["spar", "river"], "seed": 12, "a": ["红蜻蜓", "红蜻蜓", ""], "b": ["独角仙", "独角仙", ""]},
	{"title": "第 2 场　蜂·胡蜂 对 坚壳·长臂天牛", "kan": "看点：胡蜂飞在空中绕，俯冲螫一下就拉回空中", "venue": ["hall", ""], "seed": 6, "a": ["胡蜂", "胡蜂", ""], "b": ["长臂天牛", "长臂天牛", ""]},
	{"title": "第 3 场　蝶蛾·枯叶蝶 对 疾走·虎甲", "kan": "看点：枯叶蝶飘在空中撒粉，虎甲跑得再快也只能等它落下来", "venue": ["spar", "forest"], "seed": 13, "a": ["枯叶蝶", "枯叶蝶", ""], "b": ["虎甲", "虎甲", ""]},
	{"title": "第 4 场　喷液·椿象 对 角斗·独角仙", "kan": "看点：椿象倒退着拉开距离，边退边喷；独角仙一路追", "venue": ["practice", ""], "seed": 4, "a": ["椿象", "椿象", ""], "b": ["独角仙", "独角仙", ""]},
	{"title": "第 5 场　蛛·络新妇 对 疾走·虎甲", "kan": "看点：络新妇退开甩丝、吐丝，虎甲冲上来再跳扑", "venue": ["spar", "forest"], "seed": 14, "a": ["络新妇", "络新妇", ""], "b": ["虎甲", "虎甲", ""]},
	{"title": "第 6 场　萤光·狐火甲 对 角斗·锹形虫", "kan": "看点：狐火甲退开放狐火、射光，锹形虫追着夹", "venue": ["trial", ""], "seed": 10, "a": ["狐火甲", "狐火甲", ""], "b": ["锹形虫", "锹形虫", ""]},
]
## 完整一场（2026-11-12 用户：一场太快、BGM 还没听到就打完了；拉长到平均 45 秒左右后录一场完整的给用户看，带声音）。
const FULL_SHOW := [
	{"title": "完整一场　角斗·独角仙 对 坚壳·长臂天牛", "kan": "看点：开场对决画面起曲，开打正好进主段落；一场一分钟左右：先试探、拉开、回精力，残血时打得更急", "venue": ["hall", ""], "seed": 8, "a": ["独角仙", "独角仙", ""], "b": ["长臂天牛", "长臂天牛", ""]},
]
## 2026-11-14 用户要看斗虫：挑以前录像里没出过的四只，各打完整一场。
const PICK_SHOW := [
	{"title": "第 1 场　长戟大兜虫 对 兰花螳螂", "kan": "斗虫馆，完整一场", "venue": ["hall", ""], "seed": 5, "a": ["长戟大兜虫", "长戟大兜虫", ""], "b": ["兰花螳螂", "兰花螳螂", ""]},
	{"title": "第 2 场　鹿角锹甲 对 晶石蝎", "kan": "试炼之窟，完整一场", "venue": ["trial", ""], "seed": 9, "a": ["鹿角锹甲", "鹿角锹甲", ""], "b": ["晶石蝎", "晶石蝎", ""]},
]
## 2026-11-16 用户要看最新的斗虫：新画的特效图（臭气团、狐火、粪球、中毒、招式特效、对决和胜利底纹）接进来之后，挑会用到这些的虫各打完整一场。
const LATEST_SHOW := [
	{"title": "第 1 场　椿象 对 狐火甲", "kan": "斗虫馆，完整一场：臭气团、狐火", "venue": ["hall", ""], "seed": 3, "a": ["椿象", "椿象", ""], "b": ["狐火甲", "狐火甲", ""]},
	{"title": "第 2 场　圣甲虫 对 蜈蚣", "kan": "林地切磋，完整一场：推粪球、中毒", "venue": ["spar", "forest"], "seed": 7, "a": ["圣甲虫", "圣甲虫", ""], "b": ["蜈蚣", "蜈蚣", ""]},
	{"title": "第 3 场　透翅天蛾 对 骆驼蜘蛛", "kan": "试炼之窟，完整一场：飞的对地面的", "venue": ["trial", ""], "seed": 11, "a": ["透翅天蛾", "透翅天蛾", ""], "b": ["骆驼蜘蛛", "骆驼蜘蛛", ""]},
]
var kan: Label
var sub_band: ColorRect
var subs_bottom := false ## 字幕放画面最下面单独一条（用户 2026-11-12：顶上正中不写字，字幕别压在名牌上）
func class_showcase(from := 0, to := -1, list: Array = CLASS_SHOWS) -> void:
	subs_bottom = true
	if sub_band == null:
		sub_band = ColorRect.new(); sub_band.color = Color(0.1, 0.07, 0.04, 0.62)
		sub_band.position = Vector2(170, VIEW.y - 68); sub_band.size = Vector2(VIEW.x - 340, 62)
		layer.add_child(sub_band); layer.move_child(sub_band, 0)
	sub_band.visible = true
	if kan == null: kan = _label(17, Vector2(0, VIEW.y - 36))
	for n in range(from, list.size() if to < 0 else mini(to, list.size())):
		var d: Dictionary = list[n]
		kan.text = str(d.kan)
		await _duel(d, str(d.title), "", true, d.venue[0], d.venue[1], 130.0, 0.0, 4.0) # 2026-11-12 对局拉长到平均 45 秒，上限跟着放宽
	kan.text = ""
	sub_band.visible = false; subs_bottom = false
	_reset_captions()


func new_bugs_showcase() -> void:
	for n in NEW_SHOWS.size():
		var d: Dictionary = NEW_SHOWS[n]
		await _duel(d, "第 %d 场：%s" % [n + 1, d.title], "", true, d.venue[0], d.venue[1])
	_reset_captions()


## 约一分钟的总片：四场、七种虫，每场都有开打动画和终结动画，包含甲虫对螳螂。
func showcase() -> void:
	var n := 0
	for key in ["stag_mantis", "horn_spider", "dragonfly_butterfly", "mantis_ant"]:
		n += 1
		var d: Dictionary = SHOWS[key]
		await _duel(d, "第 %d 场：%s" % [n, d.title], "", true, d.venue[0], d.venue[1]) # 底下不写字（用户 2026-11-11 嫌打斗时底下有字）
	_reset_captions()


## 待机时大颚（2026-11-11 主管：待机基本合拢 0～5 度、隔几秒偶尔张合，威吓、夹击再张大）：锹形虫放大，待机 7 秒、威吓、夹击。
func jaw_idle() -> void:
	body_px = 300.0
	venue.visible = true
	await show_insect_part(INSECTS[0])
	body_px = BODY


func show_insect_part(bug: Dictionary) -> void:
	if rig != null: rig.queue_free()
	rig = Rig.new()
	rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(rig); root.move_child(rig, venue.get_index() + 1)
	rig.z_index = 10
	rig.setup({"rig": rig_path(str(bug.rig), str(bug.name)), "motion": str(bug.kind)})
	pos = VIEW * 0.5 + Vector2(0, 60); heading = 0.0
	title.text = "待机时大颚：%s" % v3_text(str(bug.name))
	await pose_for("待机：大颚基本合拢（0～5 度），每 5 秒左右张合一下；第 2～3.4 秒是待机小节目，最多张到约 24 度", "idle", 0.0, 7.0)
	await pose_for("威吓：大颚张到最大（约 44 度）", "threat", 0.0, 1.5)
	await strike("夹击", "pinch", "pinch", Fx.element_color(str(bug.element)))


func _hold(seconds: float) -> void:
	for k in int(seconds * FPS): await tick()


## 分场地擂台图轮流（2026-11-11 主管：10 张擂台图接进各场地后录一段有声短片）：每个场地打 6 秒，四场对战轮着用。
const TOUR := [["hall", "", "斗虫馆"], ["festival", "", "斗虫大会"], ["trial", "", "试炼之窟"], ["practice", "", "家里练习"],
	["spar", "plaza", "村民切磋·广场"], ["spar", "river", "村民切磋·河边"], ["spar", "field", "村民切磋·田埂"],
	["spar", "grass", "村民切磋·草地"], ["spar", "forest", "村民切磋·林地"], ["spar", "sand", "村民切磋·沙滩"]]
func venues_tour() -> void:
	for n in TOUR.size():
		var d: Dictionary = DUELS[n % DUELS.size()]
		await _duel(d, "场地：%s" % TOUR[n][2], "%s（正常数值，一倍速，每个场地 6 秒）" % d.title, Show.FEEL_NEW_DEFAULT, TOUR[n][0], TOUR[n][1], 6.0)
	_reset_captions()


func _duel(d: Dictionary, head: String, sub: String, feel: bool, kind := "hall", ground := "", limit := 32.0, tail := 0.0, hold := 8.0) -> void:
	head = v3_text(head); sub = v3_text(sub)
	if rig != null: rig.queue_free(); rig = null
	venue.visible = false
	var s = Session.new()
	# 虫种表里找不到这个虫名（多半是这个分支还没合进第三版名单，2026-11-12 声音会话碰到过）：说清楚是哪只，跳过这一场，不报错卡住。
	for who in [str(d.a[0]), str(d.b[0])]:
		if str(s.InsectLife.Catalog.species_id(v3_name(who))) == "":
			print("跳过「%s」：虫种表里没有「%s」。这一段用的是第三版名单的虫，先把 main 合进来再录。" % [head, v3_name(who)])
			return
	var me: Dictionary = s._rival_actor(s.InsectLife.Catalog.species_id(v3_name(str(d.a[0]))), 7, "showcase", "showcase|a")
	var them: Dictionary = s._rival_actor(s.InsectLife.Catalog.species_id(v3_name(str(d.b[0]))), 7, "showcase", "showcase|b")
	if me.is_empty() or them.is_empty():
		print("跳过「%s」：生成不出这两只虫的对战数据。" % head)
		return
	me.actor.id = "mine"; them.actor.id = "theirs"
	# 和游戏里开赛一样的场地参数（含攻防比指数和对局节奏，2026-11-12 起游戏用 battle_options）。
	var opts: Dictionary = s.Config.battle_options().duplicate(true)
	var arena = s.Arena.new()
	arena.configure(me.actor, them.actor, opts, int(d.seed))
	var show = Show.new(); show.size = VIEW
	root.add_child(show); root.move_child(show, 0)
	show.sound_enabled = sound
	show.feel_new = feel
	show.set_venue(kind, ground)
	show.music_tier = str(d.get("tier", ""))
	_tune = ""
	var hot_seen := false
	# 名牌上的体型和标记（2026-11-11）：体型、远古、传说照虫种资料。
	var tag_sizes := {}; var tag_badges := {}
	for pair in [["mine", str(d.a[0])], ["theirs", str(d.b[0])]]:
		var kind_meta: Dictionary = s.InsectLife.metadata(str(s.InsectLife.Catalog.species_id(v3_name(pair[1]))))
		tag_sizes[pair[0]] = float(s.Config.insect_size(v3_name(pair[1])))
		tag_badges[pair[0]] = preload("res://ui/components/insect_badges.gd").of({"ancient": kind_meta.get("ancient", false), "legendary": kind_meta.get("legendary", false)})
	show.set_content_visuals({"names": {"mine": v3_name(str(d.a[1])), "theirs": v3_name(str(d.b[1]))}, "rigs": {"mine": rig_path(str(d.a[2]), str(d.a[0])), "theirs": rig_path(str(d.b[2]), str(d.b[0]))}, "levels": {"mine": 7, "theirs": 7},
		"sizes": tag_sizes, "badges": tag_badges})
	show.arena_radius = float(opts.get("radius", 10.0)); show.melee_range = float(opts.get("melee_range", 1.0))
	show.time_scale = 1.0
	title.text = head
	# 录像的大标题放在两边名牌中间的空当里，字太长就缩小，不压名牌（主管 2026-11-11）。名牌各宽 min(画面三成, 380)，离边 18。
	var gap := VIEW.x - 2.0 * (minf(VIEW.x * 0.3, 380.0) + 18.0) - 24.0
	var title_px := 26
	var title_font: Font = load("res://assets/ChineseFont.ttc")
	while title_px > 14 and title_font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px).x > gap: title_px -= 2
	title.add_theme_font_size_override("font_size", title_px)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 8)
	if subs_bottom: # 字幕在最下面那一条里：第一行写这场是哪两类，第二行（kan）写看点
		title_px = 22
		while title_px > 14 and title_font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px).x > VIEW.x - 380: title_px -= 2
		title.add_theme_font_size_override("font_size", title_px)
		title.position = Vector2(0, VIEW.y - 66)
	caption.text = sub
	caption.add_theme_font_size_override("font_size", 16)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.position = Vector2(14, VIEW.y - 32)
	if tail > 0.0:
		# 只录结尾：先用同一种子另跑一遍找出几秒打完（核心按什么步长推进结果都一样），再不出画面、不出声地快进到打完前 tail 秒。
		var probe = s.Arena.new()
		probe.configure(me.actor.duplicate(true), them.actor.duplicate(true), opts.duplicate(true), int(d.seed))
		var end_t := 0.0
		while end_t < 60.0 and not probe.snapshot().get("actors", []).any(func(a3): return float(a3.get("hp", 1.0)) <= 0.0):
			probe.advance(1.0 / FPS); end_t += 1.0 / FPS
		show.sound_enabled = false
		show.set_skipping(true)
		var ff := 0.0
		while ff < end_t - tail:
			var r2: Dictionary = arena.advance(1.0 / FPS); ff += 1.0 / FPS
			show.present("battle", arena.snapshot(), false, r2.get("events", []))
		show.set_skipping(false); show.camera.enabled = true; show.fx.clear(true)
		show.sound_enabled = sound; show.fx.sound_enabled = sound
	var after := -1.0
	var start := frames
	for k in int(limit * FPS):
		var res: Dictionary = arena.advance(1.0 / FPS * show.time_scale * show.sim_scale())
		show.present("battle", arena.snapshot(), false, res.get("events", []))
		_follow_music(show)
		if show._hot and not hot_seen:
			hot_seen = true
			if _tag_hot: title.text += "　→ 体力低于三成，换成危急段"
		if _tagging: _tag_hits(res.get("events", []), arena.snapshot())
		await process_frame
		frames += 1
		var dead := false
		for a2 in arena.snapshot().get("actors", []): if float(a2.get("hp", 1.0)) <= 0.0: dead = true
		if dead and after < 0.0: after = 0.0
		if after >= 0.0:
			after += 1.0 / FPS
			if after > hold or show.phase in ["replay", "report"]: break # 录到胜利画面放完、回放开始为止（hold 秒，默认 8）
	print("%s：%.1f 秒" % [head, (frames - start) / FPS])
	show.queue_free() # 不再空等一帧：下一场的画面接着画，场与场之间不闪一帧黑


## 断肢演示（2026-11-11 用户要求）：每种能断的部位断一次——锹形虫一边大颚、独角仙一条足、菜粉蝶一边翅、碧伟蜓一边翅、大刀螳螂一边捕捉足。
## 和对战画面用同一套：骨架 cut_off 复制断块、特效 throw_piece 飞出落地，断口喷体液，之后那个部位一直不显示。
const CUTS := [
	{"name": "绿锹形虫", "rig": OLD_STAG, "kind": "stag", "part": "jaws", "key": "L", "say": "断了左边大颚"},
	{"name": "日本独角仙", "rig": TRIAL + "001/insect_001_rig.json", "kind": "horn", "part": "legs", "key": "R1", "say": "断了右边中足"},
	# 用户问甲虫的鞘翅能不能动、分开、被打掉（2026-11-11）：先威吓时鞘翅张开再合上、起飞一次，再打掉一边鞘翅（连同侧后翅）。
	{"name": "日本独角仙", "rig": TRIAL + "001/insect_001_rig.json", "kind": "horn", "part": "wings", "key": "L", "say": "被打掉左边鞘翅（连同后翅）", "elytra": true},
	{"name": "菜粉蝶", "rig": TRIAL + "028/insect_028_rig.json", "kind": "butterfly", "part": "wings", "key": "L", "say": "断了左边翅膀（前后翅一起）"},
	{"name": "碧伟蜓", "rig": TRIAL + "039/insect_039_rig.json", "kind": "dragonfly", "part": "wings", "key": "R", "say": "断了右边翅膀（前后翅一起）"},
	# 063 用手工拼骨架会话的最新版（manual-rigs 分支 bac2839e，录像前取到 .test_runs/rig063/，部件图在 assets/items/insect_parts/）。
	{"name": "大刀螳螂", "rig": "res://.test_runs/rig063/insect_063_rig.json", "dir": "res://assets/items/insect_parts", "kind": "mantis", "part": "jaws", "key": "L", "say": "断了左边捕捉足"},
]
func sever_demo() -> void:
	venue.visible = true
	# 和对战画面同一块场地（大树桩擂台，绳圈以内是打斗区），断块只落在圈里。
	venue.setup("practice", "", VIEW, Vector2(VIEW.x * 0.5, VIEW.y * 0.53), VIEW.y * 0.37)
	var center: Vector2 = venue.center
	var debris := Node2D.new(); debris.z_index = 5; root.add_child(debris); root.move_child(debris, venue.get_index() + 1)
	body_px = 150.0
	fx.unit = body_px * 0.5
	fx.bowl_center = center; fx.bowl_radius = venue.radius * venue.floor_k; fx.bowl_aspect = venue.aspect
	for cut in CUTS:
		if not FileAccess.file_exists(str(cut.rig)):
			print("没有骨架，跳过：", cut.name); continue
		if rig != null: rig.queue_free()
		fx.clear()
		rig = Rig.new()
		rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		root.add_child(rig)
		rig.z_index = 10
		var look := {"rig": rig_path(str(cut.rig), str(cut.name)), "motion": str(cut.kind)}
		if cut.has("dir") and look.rig == str(cut.rig): look["dir"] = str(cut.dir)
		rig.setup(look)
		pos = center + Vector2(0, 40); heading = 0.0; gait = 0.0
		if cut.get("elytra", false):
			title.text = v3_text("日本独角仙的鞘翅")
			await pose_for("威吓：鞘翅弹开再合上", "threat", 0.0, 1.8)
			await pose_for("起飞：鞘翅张开、后翅展开", "takeoff", 0.0, Rig.TAKEOFF)
			await pose_for("", "fly", 0.0, 1.0)
			await pose_for("落地：后翅收回鞘翅底下", "land", 0.0, Rig.LAND)
		title.text = "断肢演示：%s · %s" % [cut.name, cut.say]
		await pose_for("体液飞溅 · 断下的部件飞出去落地 · 之后这个部位一直不显示", "idle", 0.0, 1.2)
		var side := -1.0 if str(cut.key).begins_with("L") else 1.0
		var away := Vector2(side, -0.35).normalized()
		var piece: Node2D = rig.cut_off(str(cut.part), str(cut.key), debris)
		if piece != null:
			fx.play("sever", piece.position, {"dir": away, "scale": 1.2})
			fx.play("gore", piece.position, {"scale": 1.2})
			fx.play("heavy", piece.position, {"dir": away, "scale": 1.0})
			fx.throw_piece(piece, away, 1.2)
		else: print("没切下来：", cut.name, " ", cut.part, ":", cut.key)
		await pose_for("", "hit", 0.0, 0.6)
		await pose_for("", "idle", 0.0, 0.9)
		if str(cut.part) == "wings": await pose_for("断了翅还想飞：只剩一边在扇" if not cut.get("elytra", false) else "再起飞：只剩右边鞘翅和后翅", "fly", 0.0, 1.4)
		else: await walk("断了以后接着走：那个部位一直不显示", 1.6, 45.0, 0.4)
		await pose_for("", "idle", 2.0, 0.6)
	debris.queue_free()
