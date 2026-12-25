extends SceneTree
## 录“状态在虫身上的效果”的近景演示（2026-11-16 用户：“这只虫子中毒了，身上有没有中毒的效果？……只是一个图标吗？”）：
## 两场真实对局（真实的斗虫核心和斗虫画面），打着的时候由脚本依次给我方那只虫加上中毒、减速、减益、定身（丝缠、颚夹）、
## 护壳、强化、闪躲、累了，最后几种一起加；每段底下一行字幕写这是哪种状态。为了每段都演得完，两只虫的体力放大了 8 倍、
## 每段开头回满——所以这是演示，不是正常对局的数值。镜头在斗虫画面自己的镜头之外再推近（只放大擂台那一层，状态栏不动）。
## 用法（真实窗口放在屏幕外，带声音；写 .avi 再用 ffmpeg 压成 mp4）：
##   Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##     --write-movie <目录>/status.avi --fixed-fps 30 --script res://tools/art/insect_motion/record_status_fx.gd [-- calm]
## 加 calm：打开“减少动态效果”再录一遍（只留染色和不动的标记）。不加 --write-movie 时只在屏幕外跑一遍检查流程，不出声。
const Show = preload("res://ui/battle/battle_show.gd")
const Session = preload("res://runtime/game_session.gd")
const Trial = preload("res://tools/art/insect_motion/record_trial.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const FPS := 30.0
const VIEW := Vector2(1280, 720)
var frames := 0
var sound := false
var layer: CanvasLayer
var caption: Label
var show
var arena
var _tune := ""
var _zoom := 1.0
var _focus := Vector2.ZERO


func _initialize() -> void: call_deferred("run")


func run() -> void:
	root.size = Vector2i(VIEW)
	sound = Engine.get_write_movie_path() != ""
	UiMotion.reduced = Array(OS.get_cmdline_user_args()).has("calm")
	layer = CanvasLayer.new(); layer.layer = 50; root.add_child(layer)
	var band := ColorRect.new(); band.color = Color(0.1, 0.07, 0.04, 0.66)
	band.position = Vector2(150, VIEW.y - 52); band.size = Vector2(VIEW.x - 300, 44)
	layer.add_child(band)
	caption = Label.new()
	caption.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	caption.add_theme_font_size_override("font_size", 20)
	caption.add_theme_color_override("font_color", Color("fff6dc"))
	caption.add_theme_color_override("font_outline_color", Color("2a1a10")); caption.add_theme_constant_override("outline_size", 7)
	caption.position = Vector2(0, VIEW.y - 48); caption.size = Vector2(VIEW.x, 36)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(caption)
	RenderingServer.frame_pre_draw.connect(_closeup)
	var calm_note := "（“减少动态效果”打开）" if UiMotion.reduced else ""
	await duel("独角仙", "络新妇", ["practice", ""], 4, [
		{"say": "中毒%s：虫身染紫、缓缓明暗，身上冒紫色毒泡；毒伤每跳一下，虫抖一下、毒泡迸开" % calm_note, "t": 7.0, "do": func(a): a.effects["poison"] = {"remaining": 6.5, "multiplier": 1.0}},
		{"say": "减速%s：虫身偏蓝灰，步子和招式放慢" % calm_note, "t": 7.0, "do": func(a): a.effects["速度"] = {"remaining": 6.5, "multiplier": 0.55}},
		{"say": "减益%s：往下的小箭头一直跟着——橙是攻击、黄是防御、绿是敏捷" % calm_note, "t": 6.5, "do": func(a):
			for key in ["攻击", "防御", "敏捷"]: a.effects[key] = {"remaining": 6.0, "multiplier": 0.8}},
		{"say": "定身·丝缠%s：一圈丝一松一紧绕在身上，虫挣扎着抖、来回拧，直到挣脱" % calm_note, "t": 4.5, "do": func(a):
			a.ai.held = 3.6; a.ai.held_by = 1; a.ai.held_move = "silk"; a.ai.bind = true; a.ai.vel = [0.0, 0.0]},
	])
	# 后面几段换成虎甲：有一对大颚能夹人，又不会像锹形虫那样把我方掀翻、盖掉要看的状态。
	await duel("独角仙", "虎甲", ["spar", "forest"], 13, [
		{"say": "定身·颚夹%s：一对颚一紧一松夹在身上，从夹它的那只那边伸过来" % calm_note, "t": 4.5, "close": true, "do": func(a):
			a.ai.held = 3.6; a.ai.held_by = 1; a.ai.held_move = "clamp"; a.ai.bind = false; a.ai.vel = [0.0, 0.0]},
		{"say": "护壳%s：轮廓一道青白描边、身上罩一层半透明的壳罩；挨打时壳罩和描边亮一下" % calm_note, "t": 7.0, "do": func(a): a.effects["护壳"] = {"remaining": 6.5, "multiplier": 0.6}},
		{"say": "强化%s：往上的光点、一圈按属性染色的光（橙是攻击）" % calm_note, "t": 6.5, "do": func(a): a.effects["攻击"] = {"remaining": 6.0, "multiplier": 1.3}},
		{"say": "闪躲%s：身子两侧带着淡残影，真闪开那一下残影更实" % calm_note, "t": 6.5, "do": func(a): a.effects["闪避"] = {"remaining": 6.0, "multiplier": 0.6}},
		{"say": "累了%s：喘气之外，身子缩下去一点、略发暗、动作变慢" % calm_note, "t": 4.5, "do": func(a): a.energy = 0.0},
		{"say": "几种一起%s：染色只取最要紧的一种（这里是中毒的紫），粒子各放各的位置" % calm_note, "t": 7.0, "do": func(a):
			a.effects["poison"] = {"remaining": 6.5, "multiplier": 1.0}; a.effects["速度"] = {"remaining": 6.5, "multiplier": 0.6}
			a.effects["攻击"] = {"remaining": 6.5, "multiplier": 1.3}; a.effects["防御"] = {"remaining": 6.5, "multiplier": 0.8}
			a.effects["护壳"] = {"remaining": 6.5, "multiplier": 0.6}},
	])
	print("FRAMES ", frames, " 约 %.1f 秒" % (frames / FPS))
	quit()


## 一场真实对局：parts 里每段 {say 字幕, t 几秒, do 给我方那只虫加状态, close 等两只贴近了再加}。
func duel(mine: String, theirs: String, venue: Array, seed_n: int, parts: Array) -> void:
	var s = Session.new()
	var ids := [str(s.InsectLife.Catalog.species_id(mine)), str(s.InsectLife.Catalog.species_id(theirs))]
	if ids.has(""):
		print("虫种表里没有 %s 或 %s，这一场不录" % [mine, theirs])
		return
	var me: Dictionary = s._rival_actor(ids[0], 7, "showcase", "showcase|a")
	var them: Dictionary = s._rival_actor(ids[1], 7, "showcase", "showcase|b")
	me.actor.id = "mine"; them.actor.id = "theirs"
	var opts: Dictionary = s.Config.battle_options().duplicate(true)
	arena = s.Arena.new()
	arena.configure(me.actor, them.actor, opts, seed_n)
	for a in arena._actors:
		a.stats["血量"] = float(a.stats["血量"]) * 8.0; a.hp = a.stats["血量"]
	show = Show.new(); show.size = VIEW
	root.add_child(show); root.move_child(show, 0)
	show.sound_enabled = sound
	show.set_venue(str(venue[0]), str(venue[1]))
	var sizes := {"mine": float(s.Config.insect_size(mine)), "theirs": float(s.Config.insect_size(theirs))}
	show.set_content_visuals({"names": {"mine": mine, "theirs": theirs}, "rigs": {"mine": Trial.rig_path("", mine), "theirs": Trial.rig_path("", theirs)},
		"levels": {"mine": 7, "theirs": 7}, "sizes": sizes})
	show.arena_radius = float(opts.get("radius", 10.0)); show.melee_range = float(opts.get("melee_range", 1.0))
	_tune = ""; _zoom = 1.0
	caption.text = "%s 对 %s" % [mine, theirs]
	show.present("battle", arena.snapshot(), false, [])
	show.skip_intro()
	for k in int(6.0 * FPS):
		await step()
		if show.phase == "fight" and show.sim_scale() > 0.0: break
	for k in int(2.5 * FPS): await step() # 先正常打两下
	for part in parts:
		if bool(part.get("close", false)):
			# 等两只贴近了再加（被夹住得是贴着的）。
			for k in int(6.0 * FPS):
				var acts: Array = arena.snapshot().actors
				if Vector2(acts[0].position[0], acts[0].position[1]).distance_to(Vector2(acts[1].position[0], acts[1].position[1])) <= show.melee_range * 1.6: break
				await step()
		for a in arena._actors: a.hp = a.stats["血量"]
		caption.text = str(part.say)
		(part["do"] as Callable).call(arena._actors[0])
		print("%.1f 秒：%s" % [frames / FPS, str(part.say)])
		for k in int(float(part.t) * FPS):
			await step()
			if k == int(FPS): print("    身上的标记：", show._status_marks.get(0, []).map(func(m): return str(m.name)), "　染色：", str(show._status_look.get(0, {}).get("tint", "")))
		caption.text = ""
		for k in int(0.8 * FPS): await step()
	show.queue_free(); show = null


func step() -> void:
	var res: Dictionary = arena.advance(1.0 / FPS * show.time_scale * show.sim_scale())
	show.present("battle", arena.snapshot(), false, res.get("events", []))
	var tr: String = show.music_track()
	if tr != _tune:
		var audio = root.get_node_or_null("Audio")
		if sound and audio != null: audio.music(tr, 0.4 if _tune == "" else 1.6)
		_tune = tr
	await process_frame
	frames += 1


## 每帧画之前：在斗虫画面自己的镜头之外再推近，对着我方那只虫（偏向对手一点），只放大擂台那一层。
func _closeup() -> void:
	if show == null or not is_instance_valid(show) or show.rigs.size() < 2 or show.phase != "fight": return
	var p0: Vector2 = show.rigs[0].position; var p1: Vector2 = show.rigs[1].position
	var focus_to := p0.lerp(p1, 0.35)
	var zoom_to := clampf(400.0 / maxf(p0.distance_to(p1), 1.0), 1.4, 1.9)
	_focus = focus_to if _zoom <= 1.0 else _focus.lerp(focus_to, 0.08)
	_zoom = lerpf(maxf(_zoom, 1.01), zoom_to, 0.05)
	show.stage.transform = Transform2D(0.0, Vector2(_zoom, _zoom), 0.0, Vector2(VIEW.x * 0.5, VIEW.y * 0.56) - _focus * _zoom)
