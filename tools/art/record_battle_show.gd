extends SceneTree
## 斗虫画面展示录像（2026-11-09《斗虫场景与特效》）：先过一遍五种场地，再在斗虫馆里逐个演示全部特效（每个特效同时响音效），
## 最后五种场地各打一场真实对局（游戏真实的斗虫核心和战术 AI；为了视频短一些，伤害调高、两倍速）。
## 录像（带声音）：Godot --path . --write-movie <输出.avi> --fixed-fps 30 --resolution 1280x720 --script res://tools/art/record_battle_show.gd
## 再用 tools/art/battle_show_video.py 转成 MP4。只看画面不录像时去掉 --write-movie；加用户参数 -- gallery 只录特效一览。

const Show = preload("res://ui/battle/battle_show.gd")
const Session = preload("res://runtime/game_session.gd")
const RIGS := "res://assets/minigames/battle/rigs/"
const RIG_OF := {"大锹形虫": "stag_beetle_rig.json", "蝇虎": "jumping_spider_rig.json", "大刀螳螂": "mantis_rig.json", "日本弓背蚁": "ant_rig.json", "巨脉蜻蜓": "giant_dragonfly_rig.json"}
const BATTLES := [["hall", "", "大锹形虫", "大刀螳螂"], ["spar", "river", "蝇虎", "大锹形虫"], ["festival", "", "大锹形虫", "巨脉蜻蜓"], ["trial", "", "大刀螳螂", "日本弓背蚁"], ["practice", "", "大锹形虫", "蝇虎"]]
const FPS := 30.0
var show: Show
var caption: Label
var layer: CanvasLayer
var snap: Dictionary = {}
var ticks := 0
var frames := 0


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.position = Vector2i(-5000, -3000) # 窗口放到屏幕外，不打扰用户
	root.size = Vector2i(1280, 720)
	if root.get_node_or_null("Audio") == null:
		var audio = load("res://ui/audio/audio_manager.gd").new(); audio.name = "Audio"; root.add_child(audio)
	layer = CanvasLayer.new(); layer.layer = 50; root.add_child(layer)
	caption = Label.new()
	caption.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	caption.add_theme_font_size_override("font_size", 20)
	caption.add_theme_color_override("font_color", Color("fff6dc"))
	caption.add_theme_color_override("font_outline_color", Color("2a1a10")); caption.add_theme_constant_override("outline_size", 8)
	caption.position = Vector2(24, 116); layer.add_child(caption)
	var gallery_only := OS.get_cmdline_user_args().has("gallery")
	await tour()
	await gallery()
	if not gallery_only:
		for b in BATTLES: await real_battle(b[0], b[1], b[2], b[3])
	print("FRAMES ", frames)
	quit()


func wait(seconds: float) -> void:
	for k in int(seconds * FPS):
		await process_frame
		frames += 1


func new_show(venue: String, ground: String, mine: String, theirs: String) -> void:
	if show != null: show.queue_free()
	show = Show.new()
	show.size = Vector2(1280, 720)
	root.add_child(show)
	root.move_child(show, 0)
	show.set_venue(venue, ground)
	show.set_content_visuals({"names": {"mine": mine, "theirs": theirs}, "rigs": {"mine": RIGS + RIG_OF[mine], "theirs": RIGS + RIG_OF[theirs]}})


# ---------- 一、五种场地 ----------

func tour() -> void:
	var stops := [["hall", "", "斗虫馆：木斗盆台、观众席、墙上的段位榜"], ["spar", "plaza", "村民切磋（广场）：竹斗盆就地摆，背景是所在地点的地面"],
		["spar", "river", "村民切磋（河边）"], ["spar", "field", "村民切磋（田埂）"], ["festival", "", "斗虫大会：节日赛台、彩旗、满场观众"],
		["trial", "", "试炼之窟：古斗虫台，石刻纹路会发光"], ["practice", "", "练习赛：自己家里的斗盆"]]
	for s in stops:
		new_show(s[0], s[1], "大锹形虫", "大刀螳螂")
		caption.text = "场地（色块占位，正式图等出图）　" + s[2]
		_fake_start()
		for k in int(1.8 * FPS): await _fake_frame([])


func _fake_start() -> void:
	ticks = 0
	snap = {"ticks": 0, "result": {}, "actors": [
		_actor("mine", -3.4, 0.0, "甲"), _actor("theirs", 3.4, PI, "翅")]}


func _actor(id: String, x: float, heading: float, element: String) -> Dictionary:
	return {"id": id, "position": [x, 0.0], "heading": heading, "hp": 100.0, "energy": 40.0, "stats": {"血量": 100.0}, "element": element,
		"size": 1.25, "style": "brawler", "ai": {},
		"skills": [{"id": "挑角", "element": "甲"}, {"id": "镰斩", "element": "刃"}, {"id": "毒液", "element": "毒"}, {"id": "疾风", "element": "翅"}]}


func _fake_frame(events: Array) -> void:
	ticks += int(100.0 / FPS)
	snap.ticks = ticks
	show.present("battle", snap.duplicate(true), false, events)
	await process_frame
	frames += 1


# ---------- 二、特效一览 ----------

func ev(a: int, extra: Dictionary) -> Dictionary:
	var e := {"attacker": a, "target": 1 - a, "skill": "basic", "kind": "physical", "move": "bite", "damage": 5.0, "critical": false, "back": false}
	e.merge(extra, true)
	return e


func step(title: String, seconds: float, events: Array = [], each: Callable = Callable()) -> void:
	caption.text = "特效一览（每个都配音效）　" + title
	for k in int(seconds * FPS):
		if each.is_valid(): each.call(k)
		await _fake_frame(events if k == 0 else [])


func gallery() -> void:
	new_show("hall", "", "大锹形虫", "巨脉蜻蜓")
	_fake_start()
	await step("开打：锣声", 1.6)
	await step("引草：草茎撩动，斗志像火苗燃起来", 2.0, [], _h_tease)
	await step("夹：钳子合拢的弧光", 1.4, [ev(0, {"move": "clamp", "skill": "夹摔"})])
	await step("顶：向上的冲击波", 1.4, [ev(0, {"move": "horn", "skill": "挑角"})])
	await step("刺：直线刺光", 1.3, [ev(1, {"move": "sting", "skill": "毒刺"})])
	await step("斩：弧形刀光", 1.3, [ev(1, {"move": "slash", "skill": "镰斩"})])
	await step("扇翅：风纹（远程招）", 1.5, [ev(1, {"move": "wing", "skill": "疾风", "kind": "magic"})])
	await step("喷液：液滴飞出去再溅开", 1.5, [ev(0, {"move": "acid", "skill": "喷热液", "kind": "magic"})])
	await step("吐丝：丝线缠绕", 1.6, [ev(1, {"move": "silk", "skill": "喷丝", "kind": "magic"})])
	await step("发光：闪光圈", 1.5, [ev(1, {"move": "glow", "skill": "闪光", "kind": "magic"})])
	await step("鸣叫：声波圈", 1.5, [ev(0, {"move": "chirp", "skill": "鸣叫", "kind": "magic"})])
	await step("中毒：冒紫泡", 1.6, [ev(0, {"move": "acid", "skill": "毒液", "kind": "poison", "damage": 0.0})])
	await step("加益：上升箭头和光环", 1.4, [{"attacker": 0, "target": 0, "skill": "硬化", "kind": "buff", "move": "harden"}])
	await step("减益：下降箭头", 1.4, [ev(0, {"move": "chirp", "skill": "威吓", "kind": "debuff", "damage": 0.0})])
	await step("回复：绿光", 1.5, [{"attacker": 1, "target": 1, "skill": "休息", "kind": "heal", "move": "rest", "healing": 8.0}])
	await step("打击：命中火花、冲击圈、受击闪白", 1.2, [ev(0, {"damage": 4.0})])
	await step("重击：震屏、甲壳碎屑", 1.4, [ev(0, {"move": "ram", "skill": "冲撞", "damage": 18.0})])
	await step("硬壳减伤", 1.2, [ev(1, {"move": "bite", "damage": 4.0, "mitigation": {"passive": "hard_shell"}})])
	await step("暴击：定格、光芒爆开、会心大字、震屏更重、慢放推近", 2.4, [ev(0, {"move": "clamp", "skill": "夹摔", "damage": 14.0, "critical": true})])
	await step("属性克制：命中特效加强、带系的颜色、克制字样", 1.8, [ev(0, {"move": "horn", "skill": "挑角", "damage": 9.0})], _h_adv)
	await step("闪躲：残影一闪、空挥的风纹、闪字", 1.5, [ev(0, {"move": "bite", "miss": true, "damage": 0.0})])
	await step("快速移动：拖出残影、冲刺扬尘", 1.6, [], _h_dash)
	await step("急转身：尘圈", 1.2, [], _h_turn)
	await step("飞行：翅膀残影", 1.8, [], _h_fly)
	await step("掀翻：翻转扬尘、眩晕星星（慢放推近）", 2.6, [ev(1, {"move": "ram", "skill": "冲撞", "damage": 8.0, "flip": true})], _h_flip)
	await step("翻倒后起身", 1.2)
	await step("引草翻身：草茎一挑", 2.2, [ev(1, {"move": "ram", "damage": 6.0, "flip": true})], _h_right)
	await step("断肢和体液飞溅（设置里可关；慢放推近）", 2.4, [ev(0, {"move": "clamp", "skill": "夹摔", "damage": 12.0, "sever": {"part": "legs", "key": "R1"}})])
	await step("疲劳：喘气的白气、汗滴，动作变慢", 3.0, [], _h_tired)
	await step("最后一击：定格、胜者亮相、观众欢呼 → 回放最精彩的一下 → 榊怜司的战报", 1.0, [ev(0, {"move": "horn", "skill": "挑角", "damage": 30.0, "critical": true})], _h_final)
	for k in int(14 * FPS):
		await _fake_frame([])
		if show.phase == "report" and k > 9 * FPS: break
	await wait(3.0)


## 特效一览每一步每帧调的小钩子（k 是这一步的第几帧）。
func _h_tease(k: int) -> void: if k == 0: show.play_tease(0, "spirit")
func _h_adv(k: int) -> void: if k == 0: snap.actors[1].element = "刃"
func _h_dash(k: int) -> void: snap.actors[0].position = [-3.4 - 3.5 * sin(k / FPS * PI * 1.25), 2.0 * sin(k / FPS * PI * 2.5)]
func _h_turn(k: int) -> void: snap.actors[0].heading = (0.0 if k < 6 else PI * 0.9) if k < 20 else 0.0
func _h_fly(k: int) -> void: snap.actors[1].ai = {"intent": "pounce", "phase": "leap", "age": k / FPS, "windup": 0.0} if k < 40 else {}
func _h_flip(k: int) -> void: snap.actors[0].ai = {"flipped": 1.0} if k < 70 else {}
func _h_right(k: int) -> void:
	snap.actors[0].ai = {"flipped": 1.0} if k < 36 else {}
	if k == 30: show.play_tease(0, "right")
func _h_tired(_k: int) -> void: snap.actors[1].energy = 2.0
func _h_final(k: int) -> void: if k == 0: snap.actors[1].hp = 0.0


# ---------- 三、真实对局 ----------

func real_battle(venue: String, ground: String, mine: String, theirs: String) -> void:
	var s = Session.new()
	var me: Dictionary = s._rival_actor(s.InsectLife.Catalog.species_id(mine), 7, "showcase", "showcase|" + mine)
	var them: Dictionary = s._rival_actor(s.InsectLife.Catalog.species_id(theirs), 7, "showcase", "showcase|" + theirs)
	if me.is_empty() or them.is_empty():
		push_error("生成对手失败 " + mine + " " + theirs); return
	me.actor.id = "mine"; them.actor.id = "theirs"
	var opts: Dictionary = s.Config.arena().duplicate(true)
	opts["hp_scale"] = 2.0 ## 演示用：伤害翻倍，打得快一些（不是游戏数值）
	var arena = s.Arena.new()
	var ok: Dictionary = arena.configure(me.actor, them.actor, opts, hash(venue) % 1000 + 7)
	if not ok.get("ok", false):
		push_error("对局配置失败 " + str(ok)); return
	new_show(venue, ground, mine, theirs)
	show.arena_radius = float(opts.get("radius", 10.0)); show.melee_range = float(opts.get("melee_range", 1.0))
	show.time_scale = 2.0
	show.set_roster([{"name": mine, "hp": 1.0}], 0)
	var label: String = {"hall": "斗虫馆", "spar": "村民切磋（河边）", "festival": "斗虫大会", "trial": "试炼之窟", "practice": "练习赛"}[venue]
	caption.text = "真实对局　%s：%s 对 %s（演示：伤害调高、两倍速）" % [label, mine, theirs]
	var teased := false
	for k in int(120 * FPS):
		if not teased and k == 20: show.play_tease(0, "spirit"); teased = true
		var res: Dictionary = arena.advance(1.0 / FPS * show.time_scale * show.sim_scale())
		show.present("battle", arena.snapshot(), false, res.get("events", []))
		await process_frame
		frames += 1
		if show.phase == "report": break
	await wait(4.0)
