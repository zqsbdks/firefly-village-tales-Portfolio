extends Control
## Presentation only: positions, meters, hits and status effects are live domain data.
## Animation adds readable motion, never invented damage, skills or rewards.
const Loc = preload("res://runtime/localization.gd")
const ActivityAudio = preload("res://ui/components/activity_audio.gd")
const ContentSprite = preload("res://ui/components/content_sprite.gd")
const BattleFeedback = preload("res://ui/components/battle_feedback.gd")
const InsectRig = preload("res://ui/components/insect_rig.gd")
const Tactics = preload("res://core/battle_tactics.gd")
const BattleText = preload("res://ui/battle/battle_text.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const FishFx = preload("res://ui/components/fishing_fx.gd") ## 钓鱼水花序列帧（2026-11-11）
## 关键事件的醒目提示（2026-11-09）：被动触发、断肢、掀翻、体型压制、闪开、暴击等在画面正中上方停一会儿，
## 按真实时间消失（3 倍速也看得清）；对我方有利的青色、不利的橙色。只显示，不改任何结果。
var callouts: Array = []
const CALLOUT_TIME := 1.6
const MAX_CALLOUTS := 3
var kind := ""
var state: Dictionary = {}
var paused := false
var animation_time := 0.0
var phase_age := 0.0
var result_age := 0.0
var flashes: Array = []
var recent_events: Array[String] = []
var arena_radius := 10.0
const ARENA_ART := "res://assets/minigames/battle/arena.png"
const ARENA_RING_CENTER := Vector2(835, 425)  ## 擂台图上绳圈中心（源像素）
const ARENA_RING_RY := 365.0  ## 擂台图上绳圈内沿的竖向半径（源像素）
var _arena_art_cache = null
## 斗虫通用特效帧（2026-11-08，assets/minigames/battle/fx_<名字>_<序号>.png，原图和记录在 art_work/minigames_20261108/）：
## 相撞、命中、暴击、闪避、硬壳格挡、扬尘、落地冲击、翻倒晕眩、体液溅点；技能专属特效等技能定了再做。图缺了照旧画程序特效。
const FX_DIR := "res://assets/minigames/battle/"
const FX_FRAMES := {"collide": 6, "hit": 4, "crit": 5, "dodge": 3, "block": 4, "dust": 4, "shock": 4, "dizzy": 4, "fluid": 3,
	"gong": 4, "win": 6, "lose": 4, "charge": 4, "dash": 3}
var _fx_tex := {}
var _sfx: Array = []  ## {name, at, age, dur, size, rot, loop, [actor, off]}
var _actor_phase := {}
var _gong_pending := false


## 开局锣声、蓄势聚气、扑出/突击的速度线、分出胜负时的灰烟和纸屑（按状态变化放，和出手事件无关）。
func _phase_fx(old: Dictionary) -> void:
	if kind != "battle" or not _has_fx(): return
	var acts: Array = state.get("actors", [])
	var prev: Array = old.get("actors", [])
	var body: float = melee_range * arena_screen_radius() / arena_radius
	if _gong_pending:
		_gong_pending = false
		_spawn("gong", arena_center(), arena_screen_radius() * 1.3, 0.8)
	for i in acts.size():
		var ai: Dictionary = acts[i].get("ai", {})
		var phase := str(ai.get("phase", ""))
		if phase != str(_actor_phase.get(i, "")):
			_actor_phase[i] = phase
			if phase == "windup":
				var charge := _spawn("charge", actor_screen_position(acts[i]), body * 1.2, maxf(0.3, float(ai.get("windup", 0.4))), 0.0, true)
				if not charge.is_empty():
					charge["actor"] = i
					charge["off"] = Vector2.ZERO
			elif phase in ["leap", "strike"]:
				var heading := float(acts[i].get("heading", 0.0))
				var dash := _spawn("dash", actor_screen_position(acts[i]), body * 1.4, 0.35, heading)
				if not dash.is_empty():
					dash["actor"] = i
					dash["off"] = -Vector2.from_angle(heading) * body * 0.6
		if i < prev.size() and float(prev[i].get("hp", 1)) > 0.0 and float(acts[i].get("hp", 1)) <= 0.0:
			_spawn("lose", actor_screen_position(acts[i]) + Vector2(0, -body * 0.3), body * 1.6, 1.0)
			if acts.size() == 2:
				_spawn("win", actor_screen_position(acts[1 - i]) + Vector2(0, -body * 0.4), body * 2.2, 1.2)


func _fx_frame(name: String, i: int) -> Texture2D:
	var key := "%s_%d" % [name, i]
	if not _fx_tex.has(key):
		var path := FX_DIR + "fx_%s_%d.png" % [name, i]
		_fx_tex[key] = load(path) if ResourceLoader.exists(path) else null
	return _fx_tex[key]


func _has_fx() -> bool: return _fx_frame("hit", 1) != null


## 放一个特效：at 屏幕位置，size 画多宽，dur 播多久（帧平均分；loop 的按 0.4 秒一轮循环，dur 是总时长），rot 旋转。
func _spawn(name: String, at: Vector2, size: float, dur: float, rot: float = 0.0, loop: bool = false) -> Dictionary:
	if _fx_frame(name, 1) == null: return {}
	var f := {"name": name, "at": at, "age": 0.0, "dur": dur, "size": size, "rot": rot, "loop": loop}
	_sfx.append(f)
	if _sfx.size() > 24: _sfx.pop_front()
	return f


func _draw_sfx(actors: Array) -> void:
	for f in _sfx:
		var n: int = FX_FRAMES[f.name]
		var i := int(fmod(f.age / 0.4, 1.0) * n) if f.loop else int(f.age / f.dur * n)
		var tex := _fx_frame(f.name, clampi(i, 0, n - 1) + 1)
		if tex == null: continue
		var at: Vector2 = f.at
		if f.has("actor") and int(f.actor) < actors.size():
			at = actor_screen_position(actors[int(f.actor)]) + f.off
		var w: float = f.size
		var h := w * tex.get_height() / tex.get_width()
		var alpha := clampf((f.dur - f.age) / 0.3, 0.0, 1.0) if f.loop else 1.0
		_fx_top.draw_set_transform(at, f.rot, Vector2.ONE)
		_fx_top.draw_texture_rect(tex, Rect2(-Vector2(w, h) * 0.5, Vector2(w, h)), false, Color(1, 1, 1, alpha))
		_fx_top.draw_set_transform_matrix(Transform2D.IDENTITY)


## 按这次出手的结果放通用特效（落空、命中、暴击、近身相撞、硬壳减伤、掀翻）。
func _event_fx(event: Dictionary, actor: int, target: int) -> void:
	var acts: Array = state.get("actors", [])
	if not _has_fx() or actor >= acts.size() or target >= acts.size(): return
	var a := actor_screen_position(acts[actor])
	var b := actor_screen_position(acts[target])
	var body: float = melee_range * arena_screen_radius() / arena_radius
	var dir := (b - a).normalized() if (b - a).length() > 0.01 else Vector2.RIGHT
	var crit: bool = event.get("critical", false)
	_battle_sound(event)
	if event.get("miss", false):
		_spawn("dodge", b + dir.orthogonal() * body * 0.2, body * 1.1, 0.3, dir.angle())
	elif float(event.get("damage", 0)) > 0:
		var hit := b - dir * body * 0.25
		if crit: _spawn("crit", hit, body * 2.2, 0.5)
		else: _spawn("hit", hit, body * 1.0, 0.28)
		if a.distance_to(b) < body * 1.6 and str(event.get("kind", "physical")) == "physical":
			_spawn("collide", a.lerp(b, 0.5), body * (1.8 if crit else 1.3), 0.42)
		if not BattleFeedback.mitigation_for(event).is_empty():
			_spawn("block", b - dir * body * 0.1, body * 1.3, 0.4, (-dir).angle() + PI * 0.5)
	if event.has("flip"):
		var stars := _spawn("dizzy", b, body * 0.9, 1.6, 0.0, true)
		if not stars.is_empty():
			stars["actor"] = target
			stars["off"] = Vector2(0, -body * 0.55)


func _arena_tex() -> Texture2D:
	if _arena_art_cache == null:
		_arena_art_cache = load(ARENA_ART) if ResourceLoader.exists(ARENA_ART) else false
	return _arena_art_cache if _arena_art_cache is Texture2D else null
var sound_enabled := true
var audio_cues: Node
var input_left := false
var input_right := false
var input_known := false
var content_visuals: Dictionary = {}
var _last_phase := ""
var _last_teases := 0
var _danger_latched := false
var _result_seen := false
var _frame_motion: Dictionary = {}
var _hit_flash: Dictionary = {}
var _attack_flash: Dictionary = {}
var _background_style: StyleBoxFlat
## 部件骨架测试（用户 2026-11-01）：content_visuals "rigs" 给出 {actor_id: 布局 JSON}，该虫改由骨架节点表现。
var rigs: Dictionary = {}
var rig_scale := 0.12
const RIG_FRONT := 190.0 ## 骨架原点到大颚尖的距离（骨架单位）；两虫相距一个攻击距离时颚尖正好相碰
var melee_range := 1.0
var _down_age: Dictionary = {}
var _rig_act: Dictionary = {} ## 序号 → {action, age, len}：技能动作
var _rig_hurt: Dictionary = {}
var _shake := 0.0
var shake_scale := 1.0 ## 无障碍“关闭震屏”时为 0（2026-11-09）
## 鱼线张力条的“安全 / 危险”颜色，色弱模式换成蓝橙或青品红（2026-11-09）
var safe_color := Color("62c996")
var danger_color := Color("ed6655")
var time_scale := 1.0 ## 斗虫播放快慢：动画、特效跟着倍速走（钓鱼不用，保持 1）
var _step := 0.0
const RIG_LENGTHS := {"bite": 0.45, "charge": 0.7, "spit": 0.6, "cast": 0.75, "power": 0.85, "flurry": 0.55, "harden": 0.8, "rest": 1.2}
## 技能手法对应的骨架动作。
const MOVE_ACTIONS := {"bite": "bite", "sting": "bite", "slash": "bite", "ram": "charge", "horn": "charge", "leap": "charge",
	"clamp": "charge", "coil": "charge", "flurry": "flurry", "wing": "cast", "gust": "cast", "beam": "cast", "glow": "cast",
	"chirp": "cast", "dust": "cast", "acid": "spit", "silk": "spit", "mist": "spit", "harden": "harden", "rally": "power", "rest": "rest"}
var _dust: Array = [] ## 冲刺扬起的尘土：{p, age}
var _dust_clock: Dictionary = {}
var _fx_top: Node2D ## 画在虫身上方的一层：飞行物、命中、丝缠
## 断肢与体液（用户 2026-11-01）：地上的体液斑、飞出去落地的断肢、溅出的液滴、翻倒计时。
const FLUID := Color("9bd14a")
const FLUID_DARK := Color("5f8f2a")
var _splats: Array = [] ## {p, r, age}
var _debris: Array = [] ## {tex, xf, vel, spin, age}
var _drops: Array = [] ## {p, vel, age}
var _flip_age: Dictionary = {}
var _drip_clock: Dictionary = {}
var gore := true ## 设置里可关：关掉后不溅体液、断肢不飞出（部位照样消失）
var battle_feedback = BattleFeedback.new()
var precision_event_count := 0
var _precision_last_event_id := 0
var _precision_feedback: Dictionary = {}
var _precision_flash_remaining := 0.0
const PRECISION_FLASH_SECONDS := 0.65
var _drawing_transform := Transform2D.IDENTITY
static var _unit_ellipse := PackedVector2Array()

func _ready() -> void:
	custom_minimum_size = Vector2(0,270)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_background_style = StyleBoxFlat.new(); _background_style.bg_color = Color("142f35")
	_background_style.set_corner_radius_all(12)
	audio_cues = ActivityAudio.new(); add_child(audio_cues); audio_cues.set_enabled(sound_enabled)

func set_content_visuals(visuals: Dictionary) -> void:
	# The world resolves and caches the registry once. This renderer receives only
	# the actual fish/actor bindings; it never looks up or invents a species.
	if content_visuals == visuals: return
	content_visuals = visuals.duplicate(true)
	_gong_pending = true
	_actor_phase.clear()
	_sfx.clear()
	for id in rigs: rigs[id].queue_free()
	rigs.clear()
	for id in content_visuals.get("rigs",{}):
		var rig = InsectRig.new(); add_child(rig)
		rig.z_index = 10 ## 腿和影子是负层级，整体抬高免得被场地盖住
		rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS ## 大图缩小用平滑采样，不出锯齿
		rig.setup({"rig":str(content_visuals.rigs[id])})
		rigs[str(id)] = rig
		if content_visuals.get("shiny",{}).has(id): rig.material = shiny_material(float(content_visuals.shiny[id]))
	if not rigs.is_empty() and _fx_top == null:
		_fx_top = Node2D.new(); _fx_top.z_index = 20; add_child(_fx_top)
		_fx_top.draw.connect(_draw_top)
	queue_redraw()
## 异色虫（用户 2026-11-01）：整只转色相，转多少按虫种定。
static func shiny_material(turn: float) -> ShaderMaterial:
	var m = ShaderMaterial.new(); m.shader = load("res://ui/components/shiny.gdshader")
	m.set_shader_parameter("hue_turn", turn)
	return m
func fish_visual() -> Dictionary:
	var visual = content_visuals.get("fish",{})
	return visual if visual is Dictionary and visual.get("found",false) else {}
func actor_visual(actor_id: String) -> Dictionary:
	var actors = content_visuals.get("actors",{})
	if not actors is Dictionary: return {}
	var visual = actors.get(actor_id,{})
	return visual if visual is Dictionary and visual.get("found",false) else {}
func fish_visual_name() -> String: return str(fish_visual().get("name",""))
func actor_visual_name(actor_id: String) -> String: return str(actor_visual(actor_id).get("name",""))

func set_sound_enabled(value: bool) -> void:
	sound_enabled = value
	if is_instance_valid(audio_cues): audio_cues.set_enabled(value)
func set_fishing_input(left: bool, right: bool) -> void:
	input_left = left; input_right = right; input_known = true
func _cue(value: String) -> void:
	if is_instance_valid(audio_cues): audio_cues.play_cue(value)
	# 鱼咬钩水面一响、上钩收线声（2026-11-09，声音管理器 /root/Audio，没有就不响）。
	if value in ["bite", "hook"] and sound_enabled:
		var a = get_node_or_null("/root/Audio") if is_inside_tree() else null
		if a != null: a.sfx("puddle_splash" if value == "bite" else "reel", -6.0 if value == "bite" else -3.0)

## 斗虫出手的声音（2026-11-09）：落空呼地一声、命中、暴击、硬壳减伤、掀翻，和特效同一刻响。
func _battle_sound(event: Dictionary) -> void:
	if not sound_enabled or not is_inside_tree(): return
	var a = get_node_or_null("/root/Audio")
	if a == null: return
	if event.get("miss", false): a.sfx("battle_dodge")
	elif float(event.get("damage", 0)) > 0:
		a.sfx("battle_crit" if event.get("critical", false) else "battle_hit")
		if not BattleFeedback.mitigation_for(event).is_empty(): a.sfx("battle_block", -2.0)
	if event.has("flip"): a.sfx("battle_flip")

func present(activity: String, value: Dictionary, is_paused: bool, events: Array = []) -> void:
	var old = state
	kind = activity; state = value.duplicate(true); paused = is_paused
	if is_instance_valid(audio_cues): audio_cues.set_paused(paused)
	if kind == "fish":
		_consume_precision_event(state)
		var phase: String = state.get("state","WAIT")
		if phase != _last_phase:
			phase_age = 0.0
			if phase == "WAIT": _cue("cast")
			elif phase == "BITE": _cue("bite")
			elif phase == "FIGHT": _cue("hook")
			_last_phase = phase
		var teases = int(state.get("teases",0))
		if teases != _last_teases and phase == "TEASE": _cue("tease")
		_last_teases = teases
		if float(state.get("tension",0)) >= .75 and not _danger_latched:
			_danger_latched = true; _cue("danger")
		elif float(state.get("tension",0)) < .6: _danger_latched = false
	else:
		var previous: Array = old.get("actors",[])
		var actors: Array = state.get("actors",[])
		for i in actors.size():
			if i < previous.size():
				var now: Array = actors[i].get("position",[0,0]); var before: Array = previous[i].get("position",[0,0])
				_frame_motion[i] = Vector2(now[0],now[1]).distance_to(Vector2(before[0],before[1])) > .0001
	var feedback = battle_feedback.consume(events,state) if kind=="battle" else {"events":[],"cue":"","count":0}
	recent_events=battle_feedback.recent_events.duplicate()
	if kind=="battle":
		# 被动触发、不死这类不算出手的事件不经过出手记账，直接从原始事件里取。
		for event in events:
			if event is Dictionary and not event.has("attacker") and (event.has("passive_trigger") or event.has("last_stand") or event.has("fatigue")): _push_callout(callout_for(event))
	for event in feedback.events:
		var actor = int(event.get("attacker",0)); var target = int(event.get("target",1))
		# 浮字带上整条事件（断肢、掀翻、体型压制、闪开、反伤等都要写出来）。
		var flash: Dictionary = event.duplicate(true)
		flash.merge({"attacker":actor,"target":target,"life":0.72,"duration":0.72,"damage":float(event.get("damage",0)),"healing":float(event.get("healing",0)),"critical":event.get("critical",false),"back":event.get("back",false),"kind":str(event.get("kind","physical")),"skill":str(event.get("skill","basic")),"move":str(event.get("move","")),"mitigation":event.get("mitigation",{}).duplicate(true)},true)
		flashes.append(flash)
		if kind=="battle": _push_callout(callout_for(event))
		if flashes.size()>BattleFeedback.MAX_FLASHES: flashes.pop_front()
		_attack_flash[actor] = .22
		if float(event.get("damage",0)) > 0: _hit_flash[target] = .3
		if kind=="battle": _event_fx(event,actor,target)
		if not rigs.is_empty():
			var act = rig_action(event)
			_rig_act[actor] = {"action":act,"age":0.0,"len":RIG_LENGTHS[act]}
			if float(event.get("damage",0)) > 0: _rig_hurt[target] = 0.35
			_wound_fx(event)
			if event.get("critical",false): _shake = 0.3
			elif str(event.get("move","")) in ["horn","ram"] and float(event.get("damage",0))>0: _shake = 0.18
	if not str(feedback.cue).is_empty(): _cue(feedback.cue)
	var result: Dictionary = state.get("result",{})
	if not result.is_empty() and not _result_seen:
		_result_seen = true
		result_age = 0.0
		var actors: Array = state.get("actors",[])
		var success = result.get("caught",false) if kind == "fish" else (not actors.is_empty() and result.get("winner","") == actors[0].get("id",""))
		_cue("success" if success else "failure")
	_phase_fx(old)
	queue_redraw()

func event_name(event: Dictionary) -> String: return BattleFeedback.event_name(event)
func feedback_snapshot() -> Dictionary:
	var value = battle_feedback.snapshot()
	value.result_seen=_result_seen
	return value
func restore_feedback(value: Dictionary) -> bool:
	if not battle_feedback.restore(value): return false
	recent_events=battle_feedback.recent_events.duplicate()
	flashes.clear(); _hit_flash.clear(); _attack_flash.clear()
	# This API is for an already-seen result reopened after another panel.
	_result_seen=true; result_age=1.0
	if is_instance_valid(audio_cues): audio_cues.stop_all()
	queue_redraw()
	return true
func mitigation_summary_lines() -> Array[String]: return battle_feedback.summary_lines()
func impact_labels(event: Dictionary) -> Array[String]:
	var labels: Array[String] = []
	var first = ""
	if event.get("miss",false): first=Loc.t("battle.activity.miss")
	elif float(event.get("damage",0))>0: first=Loc.t("battle.activity.damage", {"val": "%.1f" % float(event.damage)})
	elif float(event.get("healing",0))>0: first=Loc.t("battle.activity.heal", {"val": "%.1f" % float(event.healing)})
	else: first=BattleFeedback.event_name(event)
	# 战术斗虫的技能写出招名。
	if event.has("move") and str(event.get("skill","basic"))!="basic": first = BattleText.skill(str(event.skill))+" · "+first
	var flags: Array[String] = []
	if event.has("evade"): flags.append(Loc.t("battle.activity.evade", {"name": BattleText.evade_name(str(event.evade))}))
	if event.get("blind",false): flags.append(Loc.t("battle.activity.blind"))
	if event.get("ambush",false): flags.append(Loc.t("battle.activity.ambush"))
	if event.get("scythe",false): flags.append(Loc.t("battle.activity.scythe"))
	if event.get("jaw",false): flags.append(Loc.t("battle.activity.jaw"))
	if event.get("flight",false): flags.append(Loc.t("battle.activity.flight"))
	if event.get("counter",false): flags.append(Loc.t("battle.activity.counter"))
	if event.get("tired",false): flags.append(Loc.t("battle.activity.tired"))
	if event.get("critical",false): flags.append(Loc.t("battle.activity.crit"))
	var cut: Dictionary = event.get("sever",{})
	if not cut.is_empty(): flags.append(Loc.t({"legs":"battle.activity.sever_legs","wings":"battle.activity.sever_wings","jaws":"battle.activity.sever_jaws"}.get(str(cut.get("part","")),"battle.activity.sever_other")))
	if event.get("overpower",false): flags.append(Loc.t("battle.activity.overpower"))
	if event.has("flip"): flags.append(Loc.t("battle.activity.flip"))
	if event.get("back",false): flags.append(Loc.t("battle.activity.back"))
	if event.get("venom",false): flags.append(Loc.t("battle.activity.venom"))
	if _number(event.get("reflect")): flags.append(Loc.t("battle.activity.reflect", {"val": "%.1f" % float(event.reflect)}))
	var guard = event.get("guard",{})
	if guard is Dictionary and not guard.is_empty() and str(guard.get("passive",""))!="hard_shell": flags.append(Loc.t("battle.activity.guard", {"name": BattleText.passive_name(str(guard.passive)), "val": "%.1f" % float(guard.get("prevented",0))}))
	if not flags.is_empty(): first += " · "+" · ".join(flags)
	labels.append(first)
	var mitigation=BattleFeedback.mitigation_for(event)
	if not mitigation.is_empty():
		labels.append(Loc.t("battle.activity.hard_shell"))
		labels.append(Loc.t("battle.activity.mitigation", {"val": "%.2f" % float(mitigation.prevented_damage)}))
	return labels

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>0.0
func _passive_of(side: int) -> String:
	var actors: Array = state.get("actors",[])
	return str(actors[side].get("passive","none")) if side>=0 and side<actors.size() else "none"

## 一条事件该不该在画面正中提示、写什么（每条最多一句，挑最要紧的）；good 为真表示对我方有利。
static func callout_for(event: Dictionary) -> Dictionary:
	return preload("res://ui/battle/battle_text.gd").callout(event)

func _push_callout(c: Dictionary) -> void:
	if c.is_empty(): return
	callouts.append({"text":str(c.text),"good":bool(c.get("good",true)),"life":CALLOUT_TIME})
	while callouts.size()>MAX_CALLOUTS: callouts.pop_front()

func _draw_callouts() -> void:
	var y := 96.0 if not wide_layout() else 112.0
	for c in callouts:
		var alpha := clampf(float(c.life)/0.35,0.0,1.0)
		var w := minf(size.x-40.0,maxf(160.0,float(str(c.text).length())*15.0+24.0))
		var x := (size.x-w)*0.5
		draw_rect(Rect2(x,y-16,w,24),Color(0.05,0.08,0.07,0.78*alpha))
		draw_rect(Rect2(x,y-16,3,24),Color("6fd2b4" if c.good else "f29a6b",alpha))
		_text(Vector2(x+12,y+1),str(c.text),Color(Color("bff2dc") if c.good else Color("ffd2b0"),alpha),15,w-16)
		y += 28.0

func _process(delta: float) -> void:
	if not paused:
		for c in callouts: c.life -= minf(maxf(delta,0),0.1)
		callouts = callouts.filter(func(c): return c.life > 0.0)
		var step = minf(maxf(delta,0),0.1)*time_scale
		_step = step
		animation_time += step; phase_age += step
		_precision_flash_remaining=maxf(0.0,_precision_flash_remaining-step)
		if _result_seen: result_age += step
		for flash in flashes: flash.life -= step
		flashes = flashes.filter(func(f): return f.life > 0.0)
		for f in _sfx: f.age += step
		_sfx = _sfx.filter(func(f): return f.age < f.dur)
		for i in _hit_flash: _hit_flash[i] = maxf(0,float(_hit_flash[i])-step)
		for i in _attack_flash: _attack_flash[i] = maxf(0,float(_attack_flash[i])-step)
	if kind=="fish" and not paused: _fish_thrash_tick(_step)
	if kind=="battle" and not rigs.is_empty() and not paused:
		var step = _step
		for i in _rig_act: _rig_act[i].age += step
		for i in _rig_hurt: _rig_hurt[i] = maxf(0.0,_rig_hurt[i]-step)
		_shake = maxf(0.0,_shake-step)
		for puff in _dust: puff.age += step
		for splat in _splats: splat.age += step
		for piece in _debris: piece.age += step
		for drop in _drops:
			drop.age += step
			if drop.age < 0.35: drop.p += drop.vel * step * (1.0 - drop.age / 0.35)
			elif not drop.get("landed", false):
				drop.landed = true; _splat(drop.p, 2.2)
		_drops = _drops.filter(func(drop): return drop.age < 0.4)
		_dust = _dust.filter(func(puff): return puff.age < 0.6)
		_pose_rigs()
		if _fx_top != null: _fx_top.queue_redraw()
	queue_redraw()

## 技能对应的动作：普通咬、物理技能冲撞夹击、毒喷吐、法术与减益扬翅施放、增益与治疗张翅蓄力。
static func rig_action(event: Dictionary) -> String:
	if event.has("move") and not str(event.move).is_empty(): return MOVE_ACTIONS.get(str(event.move),"bite")
	match str(event.get("kind","physical")):
		"poison": return "spit"
		"heal", "buff": return "power"
		"magic", "debuff": return "cast"
	return "bite" if str(event.get("skill","basic"))=="basic" else "charge"

## 骨架姿势全部跟着斗虫状态走：落败翻倒，被夹住或被丝缠住挣扎，夹住对方时甩头，出招按手法，
## 其余按 AI 当前行动（伏低蓄势、腾跃、角力、闪避、倒退撤步、观察）。
func _pose_rigs() -> void:
	var actors: Array = state.get("actors",[])
	var ppu = arena_screen_radius()/arena_radius
	rig_scale = melee_range*0.42*ppu/RIG_FRONT ## 虫身约等于最小间距，前后追咬时不叠在一起
	for i in actors.size():
		var actor: Dictionary = actors[i]
		var rig = rigs.get(str(actor.get("id","")))
		if rig == null: continue
		var ai: Dictionary = actor.get("ai",{})
		var heading = float(actor.get("heading",0))
		var forward = Vector2.from_angle(heading)
		var offset = Vector2.ZERO
		var lift = 0.0
		rig.rotation = heading+PI*.5
		var act: Dictionary = _rig_act.get(i,{})
		var acting = not act.is_empty() and act.age < act.len
		var other: Dictionary = actors[1-i].get("ai",{}) if actors.size()>1 else {}
		var holding = float(other.get("held",0.0))>0.0 and int(other.get("held_by",-1))==i and str(other.get("held_move",""))=="clamp"
		_drip(i,actor,ai,ppu)
		var down = float(actor.get("hp",0))<=0
		if down or float(ai.get("flipped",0.0))>0.0:
			# 被掀翻或落败：先被掀飞翻过去，落地扬尘，之后四脚朝天乱蹬（落败则蹬几下不动）。
			var age = float(_flip_age.get(i,0.0)); _flip_age[i] = age+_step
			if age<InsectRig.TOSS:
				rig.pose("toss",age)
				offset += Vector2(0,-sin(age/InsectRig.TOSS*PI)*10.0) # 往上抛起的高度
			elif down: rig.pose("dead",age-InsectRig.TOSS)
			else: rig.pose("on_back",age)
			if age<InsectRig.TOSS and age+_step>=InsectRig.TOSS: _land(i,actor)
		elif _flip_age.has(i) and float(_flip_age[i])>=0.0:
			_flip_age[i] = -InsectRig.RIGHT
			rig.pose("right",0.0)
		elif float(_flip_age.get(i,0.0))<0.0:
			_flip_age[i] = float(_flip_age[i])+_step
			rig.pose("right",InsectRig.RIGHT+float(_flip_age[i]))
			if float(_flip_age[i])>=0.0: _flip_age.erase(i)
		elif float(ai.get("held",0.0))>0.0: rig.pose("struggle",animation_time)
		elif holding: rig.pose("clamp",animation_time)
		elif acting:
			rig.pose(act.action,act.age)
			var u = act.age/act.len
			# 出招时往前扑：冲撞扑得远，普通咬一下扑得近。
			var reach = {"charge":0.3,"bite":0.16,"spit":0.05,"flurry":0.12}.get(act.action,0.0)*melee_range*ppu
			offset += forward*reach*(sin(clampf((u-0.25)/0.5,0,1)*PI) if act.action=="charge" else sin(u*PI))
		elif not ai.is_empty(): lift = _pose_intent(rig,ai,i)
		elif bool(_frame_motion.get(i,false)): rig.pose("crawl",animation_time*1.6)
		else: rig.pose("idle",animation_time)
		var hurt = float(_rig_hurt.get(i,0.0))
		if hurt>0 and float(actor.get("hp",0))>0:
			offset -= forward*hurt*10.0
			rig.body.modulate = Color(1.0+hurt*4.0,1.0+hurt*4.0,1.0+hurt*4.0)
		# 腾跃时身体放大一点，像离了地。各虫种按自己布局里的身长（原点到最前端）换算大小。
		rig.scale = Vector2.ONE*melee_range*0.42*ppu/float(rig.layout.get("front",RIG_FRONT))*float(actor.get("size",1.0))*(1.0+lift)
		rig.position = actor_screen_position(actor)+offset
		_kick_dust(i,actor,ai,forward,ppu)

func _pose_intent(rig, ai: Dictionary, i: int) -> float:
	var moving = bool(_frame_motion.get(i,false))
	match str(ai.get("intent","")):
		"pounce":
			if str(ai.get("phase",""))=="windup":
				rig.pose("crouch",animation_time); return 0.0
			rig.pose("leap",animation_time)
			return 0.2*sin(clampf((float(ai.age)-float(ai.windup))/0.45,0,1)*PI)
		"ambush":
			if str(ai.get("phase",""))=="strike": rig.pose("crawl",animation_time*3.0)
			else: rig.pose("crouch",animation_time*0.4)
		"shove": rig.pose("push",animation_time)
		"dodge", "flank": rig.pose("crawl",animation_time*2.4)
		"retreat": rig.pose("crawl",-animation_time*1.6) # 倒着退
		"feint": rig.pose("crawl",animation_time*2.0)
		_: rig.pose("crawl" if moving else "idle",animation_time*(1.6 if moving else 1.0))
	return 0.0

## 受伤溅出体液；断肢时那一块飞出去落在地上，伤口处一大摊体液。
func _wound_fx(event: Dictionary) -> void:
	var actors: Array = state.get("actors",[])
	if not gore:
		var cut0: Dictionary = event.get("sever",{})
		var t0 = int(event.get("target",1))
		if not cut0.is_empty() and t0 < actors.size() and rigs.has(str(actors[t0].get("id",""))):
			rigs[str(actors[t0].get("id",""))].severed[str(cut0.part)+":"+str(cut0.key)] = true
		return
	var target = int(event.get("target",1)); var attacker = int(event.get("attacker",0))
	if target>=actors.size() or float(event.get("damage",0))<=0: return
	var ppu = arena_screen_radius()/arena_radius
	var at = actor_screen_position(actors[target]); var from = actor_screen_position(actors[attacker])
	var away = (at-from).normalized() if (at-from).length()>0.01 else Vector2.RIGHT
	# 按这一下掉的血占血量上限的比例折算（×200），不同等级的虫轻伤重伤看起来一样：
	# 不到 1.5% 不溅，5%～10% 小溅，20% 以上爆一大团并在地上溅出一圈。
	var amount = float(event.damage)/maxf(1.0,float(actors[target].get("stats",{}).get("血量",1)))*200.0
	var hit = at-away*melee_range*ppu*0.15
	if amount >= 3.0:
		var size = sqrt(amount)
		_splat(hit,1.0+size*1.6)
		var count = int(minf(amount*0.5,40.0))+(6 if event.get("critical",false) else 0)
		for k in count:
			var dir = away.rotated((float((k*37)%13)/13.0-0.5)*(1.6+minf(amount/40.0,1.0)*2.4))
			_drops.append({"p":hit,"vel":dir*(40.0+size*8.0+float((k*53)%40)*2.0),"age":0.0})
		if amount >= 40.0:
			for k in 6: _splat(hit+Vector2.from_angle(k*TAU/6.0+amount)*size*2.2,size*0.7)
	var cut: Dictionary = event.get("sever",{})
	var rig = rigs.get(str(actors[target].get("id","")))
	if cut.is_empty() or rig == null: return
	var node = rig.part_node(str(cut.part),str(cut.key))
	if node != null and node.has_node("skin"):
		var skin: Sprite2D = node.get_node("skin")
		var xf: Transform2D = get_global_transform().affine_inverse()*skin.get_global_transform()
		var out = (xf.origin-at).normalized() if (xf.origin-at).length()>0.01 else away
		_debris.append({"tex":skin.texture,"xf":xf,"vel":out*melee_range*ppu*1.4,"spin":(7.0 if int(event.get("attacker",0))%2==0 else -7.0),"age":0.0})
		_splat(xf.origin,9.0)
		for k in 10: _drops.append({"p":xf.origin,"vel":out.rotated((k-4.5)*0.25)*(70.0+k*9.0),"age":0.0})
	rig.severed[str(cut.part)+":"+str(cut.key)] = true

## 翻倒落地：一圈扬尘，场地轻轻一震。
func _land(i: int, actor: Dictionary) -> void:
	var at = actor_screen_position(actor)
	if _has_fx(): _spawn("shock",at+Vector2(0,4),melee_range*arena_screen_radius()/arena_radius*1.8,0.42)
	else:
		for k in 7: _dust.append({"p":at+Vector2.from_angle(k*TAU/7.0+i)*12.0,"age":0.0})
	_shake = maxf(_shake,0.12)

func _splat(p: Vector2, r: float) -> void:
	if gore and _has_fx(): _spawn("fluid",p,r*3.2,0.24,randf()*TAU)
	_splats.append({"p":p,"r":r,"age":0.0})
	if _splats.size()>60: _splats.pop_front()

## 断了肢的虫走动时一路滴着体液。
func _drip(i: int, actor: Dictionary, ai: Dictionary, ppu: float) -> void:
	var hurt: Dictionary = actor.get("injuries",{})
	# 带着旧伤上场的虫：断掉的部位一开始就不显示。
	var rig = rigs.get(str(actor.get("id","")))
	if rig != null:
		for part in ["legs","wings","jaws"]:
			for key in hurt.get(part,[]): rig.severed[part+":"+str(key)] = true
	if not gore: return
	if hurt.is_empty() or (hurt.get("legs",[]).is_empty() and hurt.get("wings",[]).is_empty() and hurt.get("jaws",[]).is_empty()): return
	var clock = float(_drip_clock.get(i,0.0))+_step
	_drip_clock[i] = clock
	if clock<0.45 or not bool(_frame_motion.get(i,false)): return
	_drip_clock[i] = 0.0
	_splat(actor_screen_position(actor)+Vector2(sin(animation_time*13.0+i),cos(animation_time*7.0))*4.0,1.8)

## 跑得快时脚下扬尘。
func _kick_dust(i: int, actor: Dictionary, ai: Dictionary, forward: Vector2, ppu: float) -> void:
	if ai.is_empty(): return
	var vel = Vector2(float(ai.vel[0]),float(ai.vel[1]))
	var clock = float(_dust_clock.get(i,0.0))+_step
	_dust_clock[i] = clock
	if vel.length()*ppu<55.0 or clock<0.05: return
	_dust_clock[i] = 0.0
	var back = actor_screen_position(actor)-vel.normalized()*melee_range*ppu*0.45
	_dust.append({"p":back+Vector2(sin(animation_time*37.0+i),cos(animation_time*29.0))*3.0,"age":0.0})
	if _dust.size()>40: _dust.pop_front()

func _draw() -> void:
	_drawing_transform = Transform2D.IDENTITY
	if size.x < 20 or size.y < 100: return
	if _background_style != null: draw_style_box(_background_style,Rect2(Vector2.ZERO,size))
	if kind == "fish": _draw_fishing()
	elif kind == "battle": _draw_battle()
	if paused:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.03,0.07,0.10,0.70))
		_text(Vector2(18,size.y*0.5),Loc.t("ui.activity.paused"),Color("fff0bb"),20)

func _text(at: Vector2, value: String, color: Color = Color("f3ead1"), font_size: int = 16, width: float = -1) -> void:
	draw_string(get_theme_default_font(),at,value,HORIZONTAL_ALIGNMENT_LEFT,maxf(1,size.x-at.x-8) if width<0 else width,font_size,color)
func _meter(rect: Rect2, ratio: float, color: Color) -> void:
	draw_rect(rect,Color("0d242b")); draw_rect(Rect2(rect.position,Vector2(rect.size.x*clampf(ratio,0,1),rect.size.y)),color)
	draw_line(rect.position+Vector2(0,1),rect.position+Vector2(rect.size.x*clampf(ratio,0,1),1),color.lightened(.2),1)
	# 界面美术（assets/ui/）：够粗的条套木框，细条照旧描边。
	var frame: StyleBox = UiSkin.box("ui_hp_frame", 0) if rect.size.y >= 8 else null
	if frame != null: draw_style_box(frame, rect.grow(5))
	else: draw_rect(rect,Color("809c95"),false,1)
static func _ellipse_vertices() -> PackedVector2Array:
	if _unit_ellipse.is_empty():
		for i in 32: _unit_ellipse.append(Vector2(cos(TAU * i / 32.0), sin(TAU * i / 32.0)))
	return _unit_ellipse

func _set_draw_transform(at: Vector2, angle: float = 0.0, scale_by: Vector2 = Vector2.ONE) -> void:
	_set_draw_transform_matrix(Transform2D(angle, scale_by, 0.0, at))

func _set_draw_transform_matrix(value: Transform2D) -> void:
	_drawing_transform = value
	draw_set_transform_matrix(value)

func _ellipse_transform(center: Vector2, radius: Vector2) -> Transform2D:
	return _drawing_transform * Transform2D(Vector2(radius.x, 0), Vector2(0, radius.y), center)

func _ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	# 单位圆只建一次；保留上层鱼体/虫体的旋转与缩放，画完恢复。
	draw_set_transform_matrix(_ellipse_transform(center, radius))
	draw_colored_polygon(_ellipse_vertices(), color)
	draw_set_transform_matrix(_drawing_transform)
func _arrow(center: Vector2, direction: int, color: Color, length: float = 16.0) -> void:
	draw_line(center-Vector2(direction*length,0),center+Vector2(direction*length,0),color,3)
	draw_line(center+Vector2(direction*length,0),center+Vector2(direction*(length-7),-6),color,3)
	draw_line(center+Vector2(direction*length,0),center+Vector2(direction*(length-7),6),color,3)

func water_rect() -> Rect2:
	# The interaction surface excludes both the line-status column and footer.
	return Rect2(16,43,maxf(40,size.x-78),maxf(70,size.y-116))
func fishing_line_color(tension: float) -> Color:
	# One continuous color across the ENTIRE line-status bar, not a fill meter.
	return safe_color.lerp(danger_color,clampf(tension,0,1))
func fishing_line_status() -> Dictionary:
	var water=water_rect()
	return {"rect":Rect2(size.x-39,water.position.y,18,water.size.y),"color":fishing_line_color(float(state.get("tension",0)))}
func fishing_phase_caption() -> String:
	if str(state.get("state","WAIT"))=="FIGHT" and not fishing_precision().is_empty(): return str(fishing_behavior_presentation().caption)
	return Loc.t({"WAIT":"ui.activity.fish.wait","TEASE":"ui.activity.fish.tease","BITE":"ui.activity.fish.bite","FIGHT":"ui.activity.fish.fight"}.get(str(state.get("state","WAIT")),"ui.activity.fish.end"))
func fishing_distance_text() -> String:
	return Loc.t("ui.activity.fish.dist", {"pct": roundi(float(state.get("depth",1))*100)}) if str(state.get("state","WAIT")) in ["FIGHT","TERMINAL"] else Loc.t("ui.activity.fish.dist_none")
func fishing_revealed_visual() -> Dictionary:
	# Presentation still requires a caught terminal; supplied metadata alone must
	# not reveal an active fish early. Identity selection remains host-owned.
	var result: Dictionary=state.get("result",{})
	return fish_visual() if result.get("caught") is bool and result.caught else {}
func fishing_identity_text() -> String:
	return str(fishing_revealed_visual().get("name",Loc.t("ui.activity.fish.unknown")))
func fishing_fish_position() -> Vector2:
	var water=water_rect()
	var x=clampf(float(state.get("x",0)),-1,1)
	var depth=clampf(float(state.get("depth",.5)),0,1)
	# Body padding keeps the silhouette inside the same visible water whose
	# edges represent the core's boundaries. It does not change x/depth.
	return Vector2(lerpf(water.position.x+26,water.end.x-26,(x+1)*.5),lerpf(water.end.y-21,water.position.y+27,depth))
func fishing_geometry() -> Dictionary:
	var water=water_rect(); var bar: Rect2=fishing_line_status().rect
	var font=get_theme_default_font()
	var distance=fishing_distance_text(); var identity=fishing_identity_text()
	var distance_at=Vector2(16,size.y-41)
	var name_width=minf(maxf(1,size.x-135),font.get_string_size(identity,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)
	var name_at=Vector2(size.x-16-name_width,distance_at.y)
	var label=Loc.t("ui.activity.fish.line"); var value="%d%%"%roundi(clampf(float(state.get("tension",0)),0,1)*100)
	return {"water":water,"line_status":bar,
		"rod_base":Vector2(water.get_center().x+28,water.end.y+7),"rod_tip":Vector2(water.get_center().x-18,water.end.y-58),
		"title_at":Vector2(16,27),"title_width":water.size.x,"title_font_size":15,
		"line_label_at":Vector2(bar.get_center().x-font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x*.5,18),
		"line_value_at":Vector2(bar.get_center().x-font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x*.5,33),"line_value":value,
		"distance_at":distance_at,"distance_text":distance,"distance_font_size":15,
		"identity_at":name_at,"identity_text":identity,"identity_width":name_width,"identity_font_size":12,
		"endpoints_at":Vector2(16,size.y-16),"endpoints_text":Loc.t("ui.activity.fish.endpoints"),"endpoints_font_size":12}
func fishing_precision() -> Dictionary:
	var value=state.get("precision",{})
	return value if value is Dictionary and value.get("enabled") is bool and value.enabled else {}
func _valid_precision_event(value: Variant) -> bool:
	if not value is Dictionary or not value.get("id") is int or value.id<1 or not value.get("window_id") is int or value.window_id<0: return false
	if value.get("kind") not in ["success","miss"]: return false
	for key in ["depth_gain","tension_cost"]:
		if not (value.get(key) is int or value.get(key) is float) or not is_finite(float(value[key])) or float(value[key])<0.0: return false
	return true
func _consume_precision_event(snapshot: Dictionary) -> void:
	var precision=snapshot.get("precision",{})
	if not precision is Dictionary or not precision.get("enabled") is bool or not precision.enabled: return
	var event=precision.get("event",{})
	if not _valid_precision_event(event) or int(event.id)<=_precision_last_event_id: return
	_precision_last_event_id=int(event.id); precision_event_count+=1
	_precision_feedback=event.duplicate(true); _precision_flash_remaining=PRECISION_FLASH_SECONDS
func mark_precision_event_seen(snapshot: Dictionary, retire_result_cue: bool=false) -> void:
	# Read-only history/reopened result: retire the existing event without replay.
	var precision=snapshot.get("precision",{})
	if precision is Dictionary and _valid_precision_event(precision.get("event",{})):
		_precision_last_event_id=maxi(_precision_last_event_id,int(precision.event.id))
	_precision_feedback.clear(); _precision_flash_remaining=0.0
	if retire_result_cue:
		_result_seen=true; result_age=1.0
		if is_instance_valid(audio_cues): audio_cues.stop_all()
func precision_feedback_snapshot() -> Dictionary:
	return {"event":_precision_feedback.duplicate(true),"remaining":_precision_flash_remaining,"last_id":_precision_last_event_id,"count":precision_event_count}
func precision_feedback_text() -> String:
	if _precision_flash_remaining<=0.0 or _precision_feedback.is_empty(): return ""
	var tension=roundi(float(_precision_feedback.tension_cost)*100)
	if _precision_feedback.kind=="success": return Loc.t("ui.activity.fish.prec_ok", {"gain": roundi(float(_precision_feedback.depth_gain)*100), "tension": tension})
	return Loc.t("ui.activity.fish.prec_miss", {"tension": tension})
func fishing_behavior_presentation() -> Dictionary:
	var phase=str(state.get("phase","steady")); var precision=fishing_precision()
	var out={"phase":phase,"caption":Loc.t("ui.activity.fish.steady_cap"),"cue":Loc.t("ui.activity.fish.steady_cue"),"accent":Color("cbeadf"),"tail_speed":12.0,"tail_amplitude":4.0,"tail_bias":0.0,"body_scale":Vector2.ONE,"tilt":0.0,"heading":int(state.get("swim_direction",0)),"preview_direction":0,"streak":false,"fatigue":false,"feint":false}
	if precision.is_empty():
		out.caption=Loc.t("ui.activity.fish.fight"); out.cue=Loc.t("ui.activity.fish.slack_cue") if input_left==input_right else fishing_feedback()
		if phase in ["warning","surge"]: out.cue=Loc.t("ui.activity.fish.warn_cue") if phase=="warning" else Loc.t("ui.activity.fish.surge_cue")
		return out
	match phase:
		"turning":
			out.caption=Loc.t("ui.activity.fish.zigzag_cap") if precision.get("skill")=="zigzag" else Loc.t("ui.activity.fish.tail_cap"); out.preview_direction=int(precision.get("next_direction",0)); out.cue=Loc.t("ui.activity.fish.turn_left") if out.preview_direction<0 else Loc.t("ui.activity.fish.turn_right")
			out.tail_speed=16.0; out.tail_amplitude=7.0; out.body_scale=Vector2(.90,1.10); out.tilt=sin(animation_time*13)*.12; out.accent=Color("f2d290")
		"quick_turn":
			out.caption=Loc.t("ui.activity.fish.zigzag_go") if precision.get("skill")=="zigzag" else Loc.t("ui.activity.fish.turn_go"); out.cue=Loc.t("ui.activity.fish.turned_cue"); out.tail_speed=32.0; out.tail_amplitude=6.0; out.body_scale=Vector2(1.08,.94); out.streak=true; out.accent=Color("edd79b")
		"warning":
			out.caption=Loc.t("ui.activity.fish.dive_warn_cap") if precision.get("skill")=="dive" else Loc.t("ui.activity.fish.surge_warn_cap"); out.cue=Loc.t("ui.activity.fish.dive_warn_cue") if precision.get("skill")=="dive" else Loc.t("ui.activity.fish.surge_warn_cue"); out.tail_speed=20.0; out.tail_amplitude=2.0; out.body_scale=Vector2(.86,1.12); out.tilt=sin(animation_time*19)*.045; out.accent=Color("f2b18d")
		"surge":
			out.caption=Loc.t("ui.activity.fish.surge_cap"); out.cue=Loc.t("ui.activity.fish.surging_cue"); out.tail_speed=28.0; out.tail_amplitude=6.0; out.body_scale=Vector2(1.12,.90); out.streak=true; out.accent=Color("f2aa8a")
		"dive":
			out.caption=Loc.t("ui.activity.fish.dive_cap"); out.cue=Loc.t("ui.activity.fish.dive_cue"); out.tail_speed=22.0; out.tail_amplitude=5.0; out.body_scale=Vector2(.92,1.08); out.tilt=.15; out.streak=true; out.accent=Color("a9cfe8")
		"feint":
			out.caption=Loc.t("ui.activity.fish.feint_cap"); out.cue=Loc.t("ui.activity.fish.feint_cue"); out.tail_speed=18.0; out.tail_amplitude=2.5; out.tail_bias=-2.0; out.body_scale=Vector2(.96,1.03); out.tilt=sin(animation_time*18)*.025; out.accent=Color("ded29c"); out.feint=true
		"fatigue":
			out.caption=Loc.t("ui.activity.fish.fatigue_cap"); out.tail_speed=4.0; out.tail_amplitude=1.5; out.tail_bias=4.0; out.body_scale=Vector2(1.02,.94); out.tilt=sin(animation_time*4)*.025; out.accent=Color("a8e7b7"); out.fatigue=true
			if precision.get("window_used",false): out.cue=Loc.t("ui.activity.fish.win_used")
			elif precision.get("window_open",false): out.cue=Loc.t("ui.activity.fish.win_armed") if precision.get("armed",false) else Loc.t("ui.activity.fish.win_arm")
			else: out.cue=Loc.t("ui.activity.fish.win_wait")
	return out
func fishing_behavior_text() -> String:
	var visual=fishing_behavior_presentation(); var precision=fishing_precision()
	var value=str(visual.caption)+" · "+str(visual.cue)
	if not precision.is_empty() and precision.get("window_open",false):
		var remaining=maxf(0,float(precision.get("window_remaining",0)))
		value=Loc.t("ui.activity.fish.rem_sec", {"base": value, "sec": "<0.1" if remaining>0 and remaining<.1 else "%.1f"%remaining})
	return value
func _draw_precision_feedback(water: Rect2) -> void:
	if _precision_flash_remaining<=0.0 or _precision_feedback.is_empty(): return
	var success=_precision_feedback.kind=="success"; var color=Color("b5f2bd") if success else Color("ffc69d")
	var caption=Loc.t("ui.activity.fish.prec_ok_short", {"gain": roundi(float(_precision_feedback.depth_gain)*100)}) if success else Loc.t("ui.activity.fish.prec_miss", {"tension": roundi(float(_precision_feedback.tension_cost)*100)})
	var y=water.position.y+48
	draw_rect(Rect2(water.position.x+4,y-15,water.size.x-8,25),Color(.04,.15,.18,.91))
	_text(Vector2(water.position.x+9,y+3),caption,Color(color,clampf(_precision_flash_remaining/.15,0,1)),12,water.size.x-18)
## 竹竿图 rod.png（2026-11-08，竿根在右下、竿梢穿线环在左上）：按这两点对到布局的 rod_base、rod_tip 贴上去。
const ROD_TIP := Vector2(4, 4)
const ROD_BUTT := Vector2(212, 136)
func _draw_fishing_rod(layout: Dictionary) -> void:
	var base: Vector2=layout.rod_base; var tip: Vector2=layout.rod_tip
	var rod := _fish_pic("rod")
	var bend := _rod_bend()
	if rod != null and bend > 0.01:
		_draw_bent_rod(rod, base, tip, bend)
		return
	if rod != null:
		var a := ROD_TIP-ROD_BUTT; var b := tip-base; var k := b.length()/a.length()
		_set_draw_transform(base,b.angle()-a.angle(),Vector2(k,k))
		draw_texture(rod,-ROD_BUTT)
		_set_draw_transform(Vector2.ZERO,0.0,Vector2.ONE)
		return
	draw_line(base+Vector2(1,1),tip+Vector2(1,1),Color("172e2c"),6,true)
	draw_line(base,tip,Color("c4a46e"),4,true)
	draw_line(base,base.lerp(tip,.35),Color("73513b"),7,true)
	draw_circle(tip,2.3,Color("eee4bc"))
## 钓鱼美术（2026-11-08，assets/minigames/fishing/，原图和记录在 art_work/minigames_20261108/）：手绘池塘水面 water、
## 浮漂 float_1～4（浮着、轻点、沉下一半、沉下只剩水花）、鱼影 fishshadow_1～3、水波纹 ripple_1～4、上钩水花 splash_1～4。
const FISH_DIR := "res://assets/minigames/fishing/"
## 这处水是哪一版（runtime/clear_world.gd 的 FISHING_SCENES：pond、river、lake、sea、stream、onsen、cave），用 water_<版>.png 竖版水面；空着或没有图就用旧的横版池塘 water.png。
var fishing_scene := ""
var _fish_tex := {}
func _fish_pic(name: String) -> Texture2D:
	if not _fish_tex.has(name):
		var path := FISH_DIR + name + ".png"
		_fish_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _fish_tex[name]
func _draw_water_edge(water: Rect2) -> void:
	var mask := StyleBoxFlat.new()
	mask.draw_center = false
	mask.border_color = _background_style.bg_color if _background_style is StyleBoxFlat else Color("142f35")
	mask.set_border_width_all(6)
	mask.set_corner_radius_all(14)
	draw_style_box(mask, water.grow(6))
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = Color(0.94, 0.89, 0.74, 0.55)
	line.set_border_width_all(1)
	line.set_corner_radius_all(9)
	draw_style_box(line, water.grow(1))
## 以 at 为中心画一张钓鱼贴图，宽 w。
func _fish_sprite(name: String, at: Vector2, w: float, alpha: float = 1.0, flip: bool = false) -> void:
	var t := _fish_pic(name)
	if t == null: return
	var sz := Vector2(w, w*t.get_height()/t.get_width())
	_set_draw_transform(at,0.0,Vector2(-1 if flip else 1,1))
	draw_texture_rect(t,Rect2(-sz*0.5,sz),false,Color(1,1,1,alpha))
	_set_draw_transform(Vector2.ZERO)
func _draw_fishing() -> void:
	var layout=fishing_geometry()
	var water: Rect2=layout.water
	var water_art := _fish_pic("water_" + fishing_scene) if fishing_scene != "" else null
	if water_art == null: water_art = _fish_pic("water")
	if water_art != null:
		# 按水面框的宽高比裁一块铺满：横向取中间，竖向贴着下边（保住画里的近岸）
		var src_size := water_art.get_size()
		var want := water.size.x/maxf(1.0,water.size.y)
		var crop := Vector2(src_size.x,src_size.x/want) if src_size.x/src_size.y < want else Vector2(src_size.y*want,src_size.y)
		crop = Vector2(minf(crop.x,src_size.x),minf(crop.y,src_size.y))
		draw_texture_rect_region(water_art,water,Rect2(Vector2((src_size.x-crop.x)*0.5,src_size.y-crop.y),crop))
	else:
		for row in 12:
			draw_rect(Rect2(water.position+Vector2(0,row*water.size.y/12.0),Vector2(water.size.x,water.size.y/12.0+1)),Color("255b70").lerp(Color("4a9294"),row/11.0))
		for i in 9:
			var p = water.position+Vector2(fmod(i*67.0+animation_time*(5+i%3),maxf(1,water.size.x-25)),12+i*water.size.y/10.0)
			draw_line(p,p+Vector2(18+sin(animation_time+i)*6,0),Color(.63,.86,.82,.22),1.5)
		# Shore edge and reeds give the pull a visible destination without moving the real fish.
		draw_line(Vector2(water.position.x,water.end.y),water.end,Color("c4b786"),4)
		for i in 5:
			var p = Vector2(water.position.x+7+i*7,water.end.y)
			draw_line(p,p+Vector2(sin(animation_time+i)*2,-10-(i%3)*4),Color("8fbd87"),2)
	var phase: String = state.get("state","WAIT")
	var caption=fishing_phase_caption()
	var title_color = Color("ffe4a1") if phase=="BITE" else Color("e9ead4")
	_text(layout.title_at,caption,title_color,layout.title_font_size,layout.title_width)
	var rod: Vector2=_rod_point(layout.rod_base,layout.rod_tip,1.0,_rod_bend())
	if phase in ["WAIT","TEASE","BITE"]:
		var bob = water.get_center()+Vector2(0,sin(animation_time*(11 if phase=="TEASE" else 3))*3)
		if phase=="BITE": bob.y += 14+sin(animation_time*18)*2
		_line_to_fish(rod,bob,0.1)
		if _fish_pic("float_1") != null:
			# 水波纹帧一圈圈散开（咬钩时三圈、更大），浮漂按状态换图
			for ring in (3 if phase=="BITE" else 1):
				var age = fmod(phase_age+ring*.18,.75)
				_fish_sprite("ripple_%d" % (1+mini(3,int(age/.75*4.0))),bob+Vector2(0,4),(40.0 if phase=="BITE" else 26.0)+age*40.0,(1-age/.75)*(.9 if phase=="BITE" else .5))
			_fish_sprite("float_3" if phase=="BITE" else ("float_2" if phase=="TEASE" else "float_1"),bob,30.0)
		else:
			for ring in (3 if phase=="BITE" else 1):
				var age = fmod(phase_age+ring*.18,.75)
				var radius = 8+age*(46 if phase=="BITE" else 12)
				draw_arc(bob,radius,0,TAU,40,Color(.85,.97,.85,(1-age/.75)*(.85 if phase=="BITE" else .35)),1.5)
			draw_line(bob-Vector2(0,10),bob+Vector2(0,7),Color("f3d5a0"),5)
			draw_circle(bob-Vector2(0,7),5,Color("ef795c"))
		if phase=="BITE":
			_text(bob+Vector2(23,-10),"!",Color("ffe493"),34)
			draw_rect(water,Color(1,.87,.48,.45+.25*sin(animation_time*10)),false,3)
	else:
		var x = clampf(float(state.get("x",0)),-1,1)
		var fish=fishing_fish_position()
		var direction = int(state.get("swim_direction",1))
		var tension = float(state.get("tension",0))
		var behavior: String = state.get("phase","steady")
		var pose=fishing_behavior_presentation()
		var tint=Color("90aeb2").lerp(pose.accent,.23)
		_line_to_fish(rod,fish,tension)
		_ellipse(fish+Vector2(0,8),Vector2(24,8),Color(0.03,.18,.24,.22))
		var visual = fishing_revealed_visual()
		var swim_pose=sin(animation_time*float(pose.tail_speed))
		if pose.fatigue: draw_arc(fish,28,0,TAU,32,Color(pose.accent,.55),2)
		if pose.streak:
			for index in 3:
				var streak_direction=Vector2(0,-1) if behavior=="dive" else Vector2(direction,0)
				var start=fish-streak_direction*(28+index*6)+Vector2(0,(index-1)*7)
				draw_line(start,start-streak_direction*10,Color(pose.accent,.5),2)
		if phase=="FIGHT" and phase_age<.45 and _fish_pic("splash_1") != null:  # 上钩那一下水花
			_fish_sprite("splash_%d" % (1+mini(3,int(phase_age/.45*4.0))),water.get_center()+Vector2(0,10),70.0)
		if visual.is_empty() and _fish_pic("fishshadow_2") != null:
			# 还没认出来的鱼：水下的一条鱼影，跟着游向翻面
			_fish_sprite("fishshadow_2",fish+Vector2(0,4),78.0*float(pose.body_scale.x),0.85,direction<0)
		_set_draw_transform(fish,float(pose.tilt)+(swim_pose*.035 if not visual.is_empty() else 0),Vector2(-1 if direction<0 else 1,1)*pose.body_scale)
		if visual.is_empty() and _fish_pic("fishshadow_2") != null:
			pass
		elif not visual.is_empty():
			var visual_tint = Color.WHITE.lerp(Color("ffd3b0"),.3 if behavior in ["warning","surge"] else 0)
			ContentSprite.draw_visual(self,Vector2(0,24+swim_pose*.7),visual,3.0,visual_tint)
		else:
			var tail=swim_pose*float(pose.tail_amplitude)+float(pose.tail_bias)
			draw_colored_polygon(PackedVector2Array([Vector2(-12,0),Vector2(-28,-9+tail),Vector2(-25,9+tail)]),tint.darkened(.14))
			_ellipse(Vector2.ZERO,Vector2(19,10),tint)
			draw_colored_polygon(PackedVector2Array([Vector2(-3,-7),Vector2(4,-17),Vector2(9,-6)]),tint.lightened(.12))
			draw_arc(Vector2(7,0),5,PI*.5,PI*1.5,12,tint.darkened(.3),1)
			draw_circle(Vector2(12,-3),2.3,Color("243f48")); draw_circle(Vector2(12.5,-4),.8,Color("fff5d6"))
		_set_draw_transform(Vector2.ZERO)
		for f in _thrash: FishFx.draw(self,"thrash",f.at,f.w,f.age/f.dur,f.flip,1.0-maxf(0.0,f.age/f.dur-0.7)/0.3,1.0 if FishFx.own("thrash") else 0.85)
		if direction!=0: _arrow(fish+Vector2(0,-29),direction,Color("ffe59d"))
		var cue = fishing_feedback()
		_text(water.position+Vector2(8,20),cue,Color("ffe2a0") if input_left!=input_right else Color("cbeadf"),12,water.size.x-16)
		if absf(x)>.8:
			draw_line(Vector2(water.position.x if x<0 else water.end.x,water.position.y),Vector2(water.position.x if x<0 else water.end.x,water.end.y),Color("fa9b7b"),5)
		_text(Vector2(water.position.x+8,water.end.y-8),str(pose.cue),pose.accent,12,water.size.x-16)
	# 水面不再套竹框（用户 2026-11-08 问有没有必要，去掉）：用面板底色描一圈圆角盖住图的直角，再描一道细边；鱼竿压在上面。
	_draw_water_edge(water)
	_draw_fishing_rod(layout)
	_draw_precision_feedback(water)
	if not state.get("result",{}).is_empty(): _result_banner(Loc.t("ui.activity.fish.caught") if state.result.get("caught",false) else Loc.t("ui.activity.fish.end"))
	var line_status=fishing_line_status()
	draw_rect(line_status.rect,line_status.color)
	var tube := UiSkin.box("ui_fish_meter", 0)
	if tube != null: draw_style_box(tube, line_status.rect.grow(5))
	else: draw_rect(line_status.rect,Color("c4d0bd"),false,1)
	_text(layout.line_label_at,Loc.t("ui.activity.fish.line"),Color("e9ead4"),11,40)
	_text(layout.line_value_at,layout.line_value,line_status.color,11,40)
	_text(layout.distance_at,layout.distance_text,Color("efe5c2"),layout.distance_font_size,100)
	_text(layout.identity_at,layout.identity_text,Color("dfe8cd"),layout.identity_font_size,layout.identity_width)
	_text(layout.endpoints_at,layout.endpoints_text,Color("bbd9ce"),layout.endpoints_font_size,size.x-32)
	if float(state.get("tension",0))>=.7:
		draw_rect(line_status.rect.grow(3),Color(1,.56,.4,.35+.25*sin(animation_time*9)),false,2)

func fishing_feedback() -> String:
	if not input_known: return Loc.t("ui.activity.fish.pull_guide")
	if input_left and input_right: return Loc.t("ui.activity.fish.slack_cue") if fishing_precision().is_empty() else Loc.t("ui.activity.fish.dual_hold")
	if not input_left and not input_right: return Loc.t("ui.activity.fish.slack_cue")
	var direction = int(state.get("swim_direction",0))
	var correct = direction==0 or (input_left and direction>0) or (input_right and direction<0)
	return Loc.t(("ui.activity.fish.pull_left_ok" if correct else "ui.activity.fish.pull_left_bad") if input_left else ("ui.activity.fish.pull_right_ok" if correct else "ui.activity.fish.pull_right_bad"))
## 搏鱼时竿子按张力弯（2026-11-11）：张力 0～1，只在 FIGHT；弯向鱼那边，张力高时竿尖跟着抖。
func _rod_bend() -> float:
	return clampf(float(state.get("tension",0)),0,1) if str(state.get("state",""))=="FIGHT" and state.get("result",{}).is_empty() else 0.0
## 竿上一点（s 从竿根 0 到竿尖 1）：竿根不动，越往竿尖越往鱼那边弯（二次曲线）。
func _rod_point(base: Vector2, tip: Vector2, s: float, bend: float) -> Vector2:
	var axis = tip-base
	if bend<=0.0: return base+axis*s
	var perp = Vector2(-axis.y,axis.x).normalized()
	if perp.dot(fishing_fish_position()-tip)<0: perp = -perp
	var shake = sin(animation_time*41.0)*maxf(0.0,bend-.75)*6.0
	return base+axis*s*(1.0-bend*.12*s)+perp*(bend*.30*axis.length()+shake)*s*s
## 把 rod.png 沿竿身切成一节节贴到弯过的曲线上。
func _draw_bent_rod(rod: Texture2D, base: Vector2, tip: Vector2, bend: float) -> void:
	var a := ROD_TIP-ROD_BUTT; var na := Vector2(-a.y,a.x).normalized(); var tex_size := rod.get_size()
	var k := (tip-base).length()/a.length(); var hw := 13.0
	var straight_normal := na.rotated((tip-base).angle()-a.angle())
	var n := 12
	var q := []; var normals := []
	for i in n+1:
		var s := lerpf(-0.03,1.03,float(i)/n)
		var p := _rod_point(base,tip,s,bend)
		var d := _rod_point(base,tip,s+0.01,bend)-p
		var nn := Vector2(-d.y,d.x).normalized()
		if nn.dot(straight_normal)<0: nn = -nn
		q.append(p); normals.append(nn)
	for i in n:
		var s0 := lerpf(-0.03,1.03,float(i)/n); var s1 := lerpf(-0.03,1.03,float(i+1)/n)
		var t0 := ROD_BUTT+a*s0; var t1 := ROD_BUTT+a*s1
		var pts := PackedVector2Array([q[i]+normals[i]*hw*k,q[i+1]+normals[i+1]*hw*k,q[i+1]-normals[i+1]*hw*k,q[i]-normals[i]*hw*k])
		var uvs := PackedVector2Array([(t0+na*hw)/tex_size,(t1+na*hw)/tex_size,(t1-na*hw)/tex_size,(t0-na*hw)/tex_size])
		draw_polygon(pts,PackedColorArray([Color.WHITE]),uvs,rod)
## 鱼挣扎溅水（2026-11-11）：猛冲、急转、下潜时密，张力高时偶尔；水花从鱼尾那边甩出去，配一声小水响。
var _thrash: Array = []
var _thrash_clock := 0.0
func _fish_thrash_tick(step: float) -> void:
	for f in _thrash: f.age += step
	_thrash = _thrash.filter(func(f): return f.age < f.dur)
	if str(state.get("state",""))!="FIGHT" or not state.get("result",{}).is_empty() or not FishFx.has("thrash"): return
	_thrash_clock -= step
	var wild = str(state.get("phase","steady")) in ["surge","quick_turn","dive","turning"]
	if _thrash_clock>0.0 or (not wild and float(state.get("tension",0))<.5): return
	_thrash_clock = randf_range(.32,.55) if wild else randf_range(.8,1.3)
	var dir := 1 if int(state.get("swim_direction",1))>=0 else -1
	_thrash.append({"at":fishing_fish_position()+Vector2(-dir*10,4),"age":0.0,"dur":.5,"flip":dir>0,"w":(48.0 if wild else 36.0)})
	if sound_enabled and is_inside_tree():
		var a = get_node_or_null("/root/Audio")
		if a != null: a.sfx("fish_thrash",-3.0 if wild else -6.0)
func _line_to_fish(from: Vector2, to: Vector2, tension: float) -> void:
	var points = PackedVector2Array()
	var bend = (1.0-tension)*16.0
	var pull_offset = (-10 if input_left else 10) if input_left!=input_right else 0
	var middle = (from+to)*.5+Vector2(bend+pull_offset,0)
	# 2026-11-11 钓鱼打磨：张力过七成鱼线慢慢发红变粗，过八成一抖一抖（快断了）
	var danger = clampf((tension-.7)/.3,0,1)
	var quiver = 0.0 if tension<.8 else (tension-.8)/.2*2.6
	for i in 17:
		var t = i/16.0
		var p = (1-t)*(1-t)*from+2*(1-t)*t*middle+t*t*to
		if quiver>0: p += Vector2(sin(animation_time*83.0+i*1.9),cos(animation_time*67.0+i*2.3))*quiver*sin(t*PI)
		points.append(p)
	draw_polyline(points,Color("eee8c9").lerp(Color("ff5638"),danger),1.4+danger*1.4,true)

## 全屏宽画面：场地占满高度，双方信息分列左右；窄画面仍是信息在上、场地在下。
func wide_layout() -> bool: return size.x>=600 and size.x>=size.y*1.5
func arena_screen_radius() -> float: return (size.y-24)*.5 if wide_layout() else minf(size.x*.39,(size.y-82)*.46)
func arena_center() -> Vector2:
	var shake = Vector2(sin(animation_time*83.0),cos(animation_time*71.0))*_shake*12.0*shake_scale
	return (size*.5 if wide_layout() else Vector2(size.x*.5,(size.y+82)*.5))+shake
func actor_screen_position(actor: Dictionary) -> Vector2:
	var p: Array = actor.get("position",[0,0])
	return arena_center()+Vector2(float(p[0]),float(p[1]))*(arena_screen_radius()/arena_radius)
func actor_phase(index: int) -> String:
	var actors: Array = state.get("actors",[])
	if index<0 or index>=actors.size(): return ""
	var actor: Dictionary = actors[index]
	if float(actor.get("hp",0))<=0: return Loc.t("battle.activity.phase.ko")
	if float(_attack_flash.get(index,0))>0: return Loc.t("battle.activity.phase.attack")
	if float(_hit_flash.get(index,0))>0: return Loc.t("battle.activity.phase.hit")
	if float(actor.get("cooldown",0))>.25: return Loc.t("battle.activity.phase.recover")
	if bool(_frame_motion.get(index,false)): return Loc.t("battle.activity.phase.move")
	return Loc.t("battle.activity.phase.ready")
func status_text(actor: Dictionary) -> String:
	var labels: Array[String] = []
	if actor.get("tired",false): labels.append(Loc.t("battle.activity.status.tired"))
	for effect in actor.get("effects",{}):
		if effect=="poison": labels.append(Loc.t("battle.activity.status.poison"))
		else:
			var value: Dictionary = actor.effects[effect]
			labels.append(str(effect)+("↑" if float(value.get("multiplier",1))>=1 else "↓"))
	return " ".join(labels)

func _draw_battle() -> void:
	var actors: Array = state.get("actors",[])
	var radius = arena_screen_radius()
	var center = arena_center()
	var arena_art := _arena_tex()
	if arena_art != null:
		# 斗虫擂台（2026-11-08，assets/minigames/battle/arena.png）：树墩切面加稻草绳圈，绳圈里面就是场地。
		# 绳圈中心在图上 ARENA_RING_CENTER，竖向半径 ARENA_RING_RY；按它缩放，让场地半径正好到绳圈内沿。
		var k: float = radius / ARENA_RING_RY
		draw_texture_rect(arena_art, Rect2(center - ARENA_RING_CENTER * k, arena_art.get_size() * k), false)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.02, 0.08))
	if arena_art == null:
		_ellipse(center+Vector2(0,7),Vector2(radius+7,radius+3),Color(0,0,0,.25))
	var tub := UiSkin.tex("ui_battle_tub") if arena_art == null else null
	if arena_art != null:
		pass
	elif tub != null:
		# 斗虫木盆（assets/ui/）：盆底直径约占整张图的 74%，让盆底正好是场地。
		var d: float = radius*2.0/0.74
		draw_texture_rect(tub,Rect2(center-Vector2(d,d)*0.5,Vector2(d,d)),false)
	else:
		draw_circle(center,radius,Color("6d6042")); draw_circle(center,radius-5,Color("aa9566")); draw_circle(center,radius-13,Color("b9a474"))
		for i in 28:
			var angle = i*2.39996
			var p = center+Vector2.from_angle(angle)*radius*(.2+.7*float(i%7)/7)
			draw_line(p,p+Vector2(3,1),Color("907c56"),1)
	if arena_art == null: draw_arc(center,radius*.72,0,TAU,64,Color("d1bd8a"),1.5)
	_text(Vector2(16,size.y-(30 if wide_layout() else 10)),Loc.t("battle.activity.elapsed", {"sec": "%.1f" % (int(state.get("ticks",0))*.01)}),Color("e2dec3"),13)
	for splat in _splats:
		var grow = minf(1.0,splat.age/0.25)
		var fade = clampf(1.0-splat.age/14.0,0.35,1.0)
		_ellipse(splat.p,Vector2(splat.r*grow,splat.r*grow*0.75),Color(FLUID_DARK,0.55*fade))
		_ellipse(splat.p+Vector2(-0.6,-0.6),Vector2(splat.r*grow*0.75,splat.r*grow*0.55),Color(FLUID,0.75*fade))
	for piece in _debris:
		if piece.age < 0.55: continue
		_set_draw_transform_matrix(_debris_xf(piece))
		draw_texture(piece.tex,Vector2.ZERO,Color(0.85,0.85,0.8))
		_set_draw_transform_matrix(Transform2D.IDENTITY)
	for puff in _dust:
		var u = puff.age/0.6
		var dust_tex := _fx_frame("dust",clampi(int(u*4.0),0,3)+1)
		if dust_tex != null:  # 土烟帧（扬尘素材），由小到大散开
			var dw = 14.0+u*12.0
			draw_texture_rect(dust_tex,Rect2(puff.p+Vector2(-dw*0.5,-dw*0.45-u*4),Vector2(dw,dw*dust_tex.get_height()/dust_tex.get_width())),false,Color(1,1,1,0.85*(1-u*0.6)))
		else:
			draw_circle(puff.p+Vector2(0,-u*4),3.0+u*6.0,Color(.82,.74,.55,.45*(1-u)))
	if arena_art != null:
		# 双方脚下画阵营色的圈（我方青、对手橙），同一种骨架的两只也分得清。
		var foot = melee_range*radius/arena_radius*0.62
		for i in actors.size():
			if float(actors[i].get("hp",0))<=0: continue
			var ring_at = actor_screen_position(actors[i])
			var ring_color = Color("6fd2b4") if i==0 else Color("f29a6b")
			_set_draw_transform(ring_at,0.0,Vector2(1.0,0.62))
			draw_arc(Vector2.ZERO,foot,0,TAU,40,Color(ring_color,0.85),2.0,true)
			draw_circle(Vector2.ZERO,foot,Color(ring_color,0.12))
			_set_draw_transform(Vector2.ZERO)
	for i in actors.size():
		var actor: Dictionary = actors[i]
		var tint = Color("8fceb6") if i==0 else Color("efa782")
		var column = 16+i*size.x*.5
		var column_width = size.x*.5-30
		var top = 0.0
		if wide_layout():
			column_width = size.x*.5-radius-36
			column = 16.0 if i==0 else size.x-16-column_width
			top = 14.0
		var max_hp = maxf(1,float(actor.get("stats",{}).get("血量",1)))
		if arena_art != null:  # 擂台图上信息栏垫一层半透明底，字看得清
			draw_rect(Rect2(column-8,8+top,column_width+16,62),Color(0.08,0.07,0.05,0.55))
		_text(Vector2(column,23+top),Loc.t("battle.activity.hp_bar", {"side": Loc.t("battle.side.mine" if i==0 else "battle.side.theirs"), "hp": "%.1f" % float(actor.get("hp",0)), "max": "%.1f" % max_hp}),tint,14,column_width)
		_meter(Rect2(column,30+top,column_width,12),float(actor.get("hp",0))/max_hp,tint)
		var energy_max = 20+float(actor.get("stats",{}).get("耐久",0))*.8
		_meter(Rect2(column,46+top,column_width,5),float(actor.get("energy",0))/energy_max,Color("e4ce87"))
		var status = status_text(actor)
		var doing = actor_phase(i)
		if actor.has("ai") and float(actor.get("hp",0))>0: doing = Tactics.label(actor.ai)
		var subtitle = status if not status.is_empty() else doing
		# 宽屏两侧栏：第一行虫种与当前行动，第二行状态。
		if wide_layout() and actor.has("ai"):
			subtitle = doing
			if not status.is_empty(): _text(Vector2(column,85+top),status,Color("c9d6b4"),12,column_width)
		var canonical_name = actor_visual_name(str(actor.get("id","")))
		if canonical_name.is_empty(): canonical_name = str(content_visuals.get("names",{}).get(str(actor.get("id","")),""))
		if not canonical_name.is_empty(): subtitle = canonical_name+" · "+subtitle
		_text(Vector2(column,69+top),subtitle,Color("d8d9bc"),13,column_width)
		_draw_insect(actor,i,tint)
	for flash in flashes: _draw_impact(flash,actors)
	_draw_callouts()
	if not state.get("result",{}).is_empty():
		_result_banner(battle_result_caption())
		_draw_final_feedback()

func battle_result_caption() -> String:
	var result: Dictionary = state.get("result",{})
	var winner: String = result.get("winner","")
	var actors: Array = state.get("actors",[])
	if result.get("reason","") == "cancelled": return Loc.t("battle.activity.res.cancelled")
	if winner == "draw": return Loc.t("battle.activity.res.draw")
	if not actors.is_empty() and winner == actors[0].get("id",""): return Loc.t("battle.activity.res.win")
	if actors.size()>1 and winner == actors[1].get("id",""): return Loc.t("battle.activity.res.lose")
	return Loc.t("battle.activity.res.end")

func _draw_insect(actor: Dictionary, index: int, tint: Color) -> void:
	var p = actor_screen_position(actor)
	if _result_seen and state.get("result",{}).get("winner","") == actor.get("id",""):
		var reveal = clampf(result_age/.6,0,1)
		draw_arc(p,28+reveal*7,-PI,PI,48,Color(1,.87,.5,reveal*.9),2.5)
	var heading = float(actor.get("heading",0))
	var moving = bool(_frame_motion.get(index,false)) and not paused
	var attack = float(_attack_flash.get(index,0))/.22
	var hurt = float(_hit_flash.get(index,0))/.3
	var gait = sin(animation_time*(21 if moving else 7)+index*PI)
	# Attack/recoil offsets are short local body poses, not simulated movement.
	var windup = anticipation(index)
	var pose = Vector2.from_angle(heading)*(sin(attack*PI)*5-hurt*3-windup*2)
	_ellipse(p+Vector2(0,6),Vector2(22,9),Color(0.04,.12,.11,.22))
	if actor.get("effects",{}).has("poison"):
		draw_arc(p,25+sin(animation_time*5)*2,0,TAU,40,Color(.62,.43,.82,.75),2)
	if not actor.get("effects",{}).is_empty() and not actor.get("effects",{}).has("poison"):
		draw_arc(p,26,-PI*.9,PI*.3,30,Color(.76,.86,.5,.65),2)
	var color = tint.lerp(Color("fff4c8"),hurt*.8)
	if float(actor.get("hp",0))<=0: color = color.darkened(.45)
	var visual = actor_visual(str(actor.get("id","")))
	if rigs.has(str(actor.get("id",""))): pass
	elif not visual.is_empty():
		# Registry insect blocks/native replacements face up at rest. The quarter
		# turn aligns their local forward with the arena's true heading vector.
		draw_arc(p,23,0,TAU,32,Color(tint,.65),1.5)
		var gait_pose = gait*(.045 if moving else .012)
		_set_draw_transform(p+pose,heading+PI*.5+gait_pose,Vector2(1.0+windup*.06,1.0-windup*.08))
		var visual_tint = Color.WHITE.lerp(Color("fff4c8"),hurt*.8)
		if float(actor.get("hp",0))<=0: visual_tint=visual_tint.darkened(.45)
		if not visual.get("variant",{}).is_empty():
			# Registered battle art: idle picture at rest, walk strip while moving; turns, lunges and
			# hit flashes stay with the transforms above.
			var walk = content_visuals.get("actors_walk",{}).get(str(actor.get("id","")),{})
			ContentSprite.draw_variant(self,Vector2.ZERO,walk if moving and not walk.is_empty() else visual,animation_time,1.0,visual_tint)
		else: ContentSprite.draw_visual(self,Vector2(0,20),visual,2.5,visual_tint)
	else:
		_set_draw_transform(p+pose,heading,Vector2(1.0-windup*.08,1.0+windup*.06))
		for side in [-1,1]:
			for leg in 3:
				var x = -11+leg*8
				var flex = gait*(4 if moving else 1.2)*(1 if leg%2==0 else -1)
				var joint = Vector2(x-3,side*(11+flex))
				draw_line(Vector2(x,side*4),joint,Color("283b2e"),2.5)
				draw_line(joint,Vector2(x-13,side*(18+flex)),Color("283b2e"),2)
		_ellipse(Vector2(-7,0),Vector2(15,10),color.darkened(.12))
		_ellipse(Vector2(-8,-2),Vector2(11,6),color.lightened(.08))
		draw_line(Vector2(-18,0),Vector2(3,0),color.darkened(.35),1.5)
		for segment in [-13,-8,-3]: draw_line(Vector2(segment,-7),Vector2(segment,7),color.darkened(.2),1)
		draw_circle(Vector2(7,0),8,color)
		draw_circle(Vector2(11,-4),2.2,Color("1c3030")); draw_circle(Vector2(11,4),2.2,Color("1c3030"))
		draw_line(Vector2(12,-4),Vector2(24,-11+gait*1.5),Color("283b2e"),1.3)
		draw_line(Vector2(12,4),Vector2(24,11-gait*1.5),Color("283b2e"),1.3)
		draw_line(Vector2(12,-2),Vector2(18,-3-attack*3),Color("5a4c2e"),2)
		draw_line(Vector2(12,2),Vector2(18,3+attack*3),Color("5a4c2e"),2)
	_set_draw_transform(Vector2.ZERO)

func anticipation(index: int) -> float:
	var actors: Array = state.get("actors",[])
	if actors.size()!=2 or index not in [0,1] or not state.get("result",{}).is_empty(): return 0.0
	var actor: Dictionary = actors[index]; var other: Dictionary = actors[1-index]
	var position: Array = actor.get("position",[0,0]); var other_position: Array = other.get("position",[0,0])
	var difference = Vector2(other_position[0]-position[0],other_position[1]-position[1])
	if difference.length()>1.0 or absf(angle_difference(float(actor.get("heading",0)),difference.angle()))>deg_to_rad(50): return 0.0
	return clampf((.28-float(actor.get("cooldown",0)))/.28,0,1)

## 画在虫身上方：各手法的飞行物与命中，以及被丝缠住、被夹住时的样子。
func _draw_top() -> void:
	if kind!="battle": return
	var actors: Array = state.get("actors",[])
	var ppu = arena_screen_radius()/arena_radius
	_draw_sfx(actors)
	for flash in flashes:
		if flash.attacker<0 or flash.target<0 or flash.attacker>=actors.size() or flash.target>=actors.size(): continue
		var color = Color("dbc4fa") if flash.kind=="poison" else (Color("b8edd0") if flash.kind in ["heal","buff"] else (Color("a8dce9") if flash.skill!="basic" else Color("ffe0a0")))
		_fx(_fx_top,flash,actor_screen_position(actors[flash.attacker]),actor_screen_position(actors[flash.target]),flash.duration-flash.life,color,ppu)
	for piece in _debris:
		if piece.age >= 0.55: continue
		_fx_top.draw_set_transform_matrix(_debris_xf(piece))
		_fx_top.draw_texture(piece.tex,Vector2.ZERO)
		_fx_top.draw_set_transform_matrix(Transform2D.IDENTITY)
	for drop in _drops:
		if drop.age < 0.35: _fx_top.draw_circle(drop.p,1.8,FLUID if int(drop.p.x)%2==0 else FLUID_DARK)
	for i in actors.size():
		var ai: Dictionary = actors[i].get("ai",{})
		var at = actor_screen_position(actors[i])
		var body = melee_range*ppu
		if float(ai.get("held",0.0))>0.0 and str(ai.get("held_move","")) in ["silk","coil"]:
			# 一圈圈白丝缠在身上，慢慢转。
			for k in 6:
				var angle = k*PI/3.0+animation_time*0.6
				var from = at+Vector2.from_angle(angle)*body*0.42
				var to = at+Vector2.from_angle(angle+2.3)*body*0.38
				_fx_top.draw_line(from,to,Color(1,1,1,.85),1.4,true)
			_fx_top.draw_arc(at,body*0.36,0,TAU,24,Color(1,1,1,.5),1.2,true)
		elif actors[i].get("effects",{}).has("速度") and float(actors[i].effects["速度"].get("multiplier",1))<1.0:
			# 被减速：身后拖着几缕残丝。
			var back = Vector2.from_angle(float(actors[i].get("heading",0))+PI)
			for k in 3:
				var root = at+back.rotated((k-1)*0.5)*body*0.25
				_fx_top.draw_line(root,root+back.rotated((k-1)*0.7+sin(animation_time*3.0+k)*0.2)*body*0.45,Color(1,1,1,.4),1.0,true)

## 断肢飞出：0.55 秒内甩出去、打着转、跳一下落地，之后留在原处。
func _debris_xf(piece: Dictionary) -> Transform2D:
	var u = minf(1.0,piece.age/0.55)
	var hop = Vector2(0,-sin(u*PI)*10.0)
	var origin: Vector2 = piece.xf.origin+piece.vel*(1.0-pow(1.0-u,2.0))*0.55+hop
	return Transform2D(piece.spin*u,origin)*Transform2D(piece.xf.x,piece.xf.y,Vector2.ZERO)

func _burst(c: CanvasItem, at: Vector2, size: float, color: Color, u: float, width: float = 1.8) -> void:
	for ray in 8:
		var angle = ray*TAU/8.0+0.2
		c.draw_line(at+Vector2.from_angle(angle)*(0.2+u*0.6)*size,at+Vector2.from_angle(angle)*(0.5+u*1.3)*size,Color(color,1-u),width,true)

## 各手法的特效。a、b 为出手方与目标的位置；age 为出手后的秒数。
func _fx(c: CanvasItem, flash: Dictionary, a: Vector2, b: Vector2, age: float, color: Color, ppu: float) -> void:
	var body = melee_range*ppu
	var dir = (b-a).normalized() if (b-a).length()>0.01 else Vector2.RIGHT
	var mouth = a+dir*body*0.45
	var hit = b-dir*body*0.3
	var crit = 1.6 if flash.critical else 1.0
	match str(flash.get("move","")):
		"silk":
			if age<0.2: c.draw_line(mouth,mouth.lerp(b,age/0.2),Color(1,1,1,.95),1.6,true)
			elif age<0.6: c.draw_line(mouth,b,Color(1,1,1,.9*(1-(age-.2)/.4)),1.2,true)
		"acid":
			if age<.3:
				var u = age/.3
				var at = mouth.lerp(b,u)+Vector2(0,-sin(u*PI)*body*0.25)
				c.draw_circle(at,body*0.07,Color("b8d94a")); c.draw_circle(at+Vector2(-1,-1),body*0.03,Color("f0ffb0"))
			elif age<.7:
				for k in 7: c.draw_circle(b+Vector2.from_angle(k*0.9+0.3)*body*(0.1+(age-.3)*0.9),body*0.035*(1-(age-.3)/.4),Color("b8d94a"))
		"mist":
			if age<.7:
				for k in 7: c.draw_circle(b+Vector2.from_angle(k*0.9+age*2.0)*body*(0.15+age*0.5),body*0.13*(1+age),Color(.66,.45,.85,.35*(1-age/.7)))
		"gust", "wing":
			var span = 0.6 if flash.move=="gust" else 0.35
			for k in 3:
				var u = clampf(age/span-k*0.15,0,1)
				if u>0 and u<1: c.draw_arc(a.lerp(b,u),body*0.35,dir.angle()-0.9,dir.angle()+0.9,14,Color(1,1,1,.7*(1-u)),2.0,true)
		"beam":
			if age<.35:
				var fade = 1-age/.35
				c.draw_line(mouth,b,Color(color,.35*fade),body*0.22,true); c.draw_line(mouth,b,Color(1,1,1,.9*fade),body*0.06,true)
		"glow":
			if age<.5: c.draw_circle(a,body*(0.4+age),Color(1,.95,.6,.45*(1-age/.5)))
		"chirp":
			for k in 3:
				var r = age-k*0.12
				if r>0 and r<.45: c.draw_arc(a,body*(0.4+r*4.0),dir.angle()-0.6,dir.angle()+0.6,16,Color(1,.9,.6,.8*(1-r/.45)),2.0,true)
		"dust":
			if age<.6:
				for k in 10:
					var spread = dir.rotated((k-4.5)*0.12)
					c.draw_circle(mouth+spread*body*(0.3+age*2.2)*(0.7+0.3*float((k*7)%5)/5.0),body*0.03,Color(.95,.85,1,1-age/.6))
		"slash":
			if age<.3: c.draw_arc(hit,body*0.45,dir.angle()-1.3+age*4.0,dir.angle()+0.3+age*4.0,16,Color(1,1,1,1-age/.3),3.0*crit,true)
		"flurry":
			for k in 3:
				var u = (age-k*0.15)/0.15
				if u>0 and u<1: _burst(c,hit+dir.orthogonal()*body*0.12*(k-1),body*0.3,color,u)
		"harden":
			if age<.8: c.draw_arc(a,body*0.55,age*6.0,age*6.0+1.6,16,Color(.9,.95,1,.8*(1-age/.8)),3.0,true)
		"rally":
			if age<.9:
				for k in 5: c.draw_circle(a+Vector2.from_angle(k*1.26+0.4)*body*(1.3-age*1.2),body*0.05,Color(.35,.22,.12,1-age/.9))
				c.draw_arc(a,body*0.6,0,TAU,24,Color(1,.7,.3,.5*(1-age/.9)),2.0,true)
		"rest":
			if age<1.0:
				for k in 3:
					var at = a+Vector2((k-1)*body*0.25,-body*(0.3+age*0.6+k*0.1))
					c.draw_line(at-Vector2(4,0),at+Vector2(4,0),Color(.6,1,.7,1-age),2); c.draw_line(at-Vector2(0,4),at+Vector2(0,4),Color(.6,1,.7,1-age),2)
		"horn", "ram", "leap", "clamp", "coil":
			if age<.3 and not _has_fx(): _burst(c,hit,body*0.55*crit,color,age/.3,2.6)
		_:
			if flash.kind in ["heal","buff"]:
				if age<.7: c.draw_arc(a,body*(.35+age*.5),0,TAU,40,Color(color,1-age/.7),3)
			elif age<.25 and not _has_fx(): _burst(c,hit,body*0.4*crit,color,age/.25,2.5 if flash.critical else 1.8)

func _draw_impact(flash: Dictionary, actors: Array) -> void:
	if flash.attacker<0 or flash.target<0 or flash.attacker>=actors.size() or flash.target>=actors.size(): return
	var a = actor_screen_position(actors[flash.attacker]); var b = actor_screen_position(actors[flash.target])
	var age = flash.duration-flash.life
	var alpha = clampf(flash.life/flash.duration,0,1)
	var special = flash.skill!="basic"
	var color = Color("dbc4fa") if flash.kind=="poison" else (Color("b8edd0") if flash.kind in ["heal","buff"] else (Color("a8dce9") if special else Color("ffe0a0")))
	if not rigs.is_empty(): pass
	elif age<.22:
		draw_line(a,b,Color(color,1-age/.22),3 if not flash.critical else 5)
		for ray in 7:
			var angle = ray*TAU/7.0+age*2
			var inner = b+Vector2.from_angle(angle)*(4+age*18)
			var outer = b+Vector2.from_angle(angle)*(12+age*35)
			draw_line(inner,outer,Color(color,1-age/.22),2)
	var labels=impact_labels(flash)
	var width=minf(200,size.x-20)
	var label_x=clampf(b.x+12,8,maxf(8,size.x-width-8))
	for i in labels.size():
		_text(Vector2(label_x,b.y-34-age*22+i*15),labels[i],Color(color,alpha),13,width)
func _draw_final_feedback() -> void:
	if battle_feedback.last_event.is_empty(): return
	var event: Dictionary=battle_feedback.last_event
	var labels=impact_labels(event)
	var height=20+labels.size()*15
	var y=size.y-height-21
	draw_rect(Rect2(8,y,size.x-16,height),Color(.05,.13,.16,.94))
	var source=Loc.t("battle.side.mine" if int(event.get("attacker",0))==0 else "battle.side.theirs")
	_text(Vector2(16,y+15),Loc.t("battle.activity.final_event", {"side": source, "event": event_name(event)}),Color("d8d9bd"),12,size.x-32)
	for i in labels.size():
		_text(Vector2(16,y+31+i*15),labels[i],Color("ffe3ad") if i==0 else Color("c7e1c8"),12,size.x-32)

func _result_banner(text: String) -> void:
	var reveal = clampf(result_age/.35,0,1)
	var y = size.y*.5-17+(1-reveal)*10
	draw_rect(Rect2(8,y-14,size.x-16,44),Color(.07,.17,.19,reveal*.88))
	_text(Vector2(24,y+17),text,Color(1,.88,.64,reveal),24)
