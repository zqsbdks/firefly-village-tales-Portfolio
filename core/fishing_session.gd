extends RefCounted
## Pure single-cast simulation. All tuning values must be supplied explicitly.
signal finished(result: Dictionary)

const STEP := 0.01
const PERFECT_LIMIT := 0.70
const STYLES := ["endurance", "rush", "cunning"]
const NUMBERS := ["wait_seconds", "tease_seconds", "hook_window", "start_x", "start_depth", "start_tension", "swim_speed", "escape_speed", "control_speed", "reel_speed", "pause_reel_scale", "tension_gain", "release_rate", "cycle_seconds", "warning_seconds", "surge_seconds", "pause_seconds", "surge_scale", "treasure_chance", "treasure_safe_limit", "treasure_seconds"]
var _config: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _state := "NEW"
var _id := ""
var _accumulator := 0.0
var _elapsed := 0.0
var _fight_time := 0.0
var _teases := 0
var _x := 0.0
var _depth := 0.0
var _tension := 0.0
var _peak := 0.0
var _direction := 1
var _phase := "steady"
var _cycle := -1
var _treasure := false
var _treasure_progress := 0.0
var _result: Dictionary = {}
var _claimed := false
# Explicit opt-in v14 mechanics. Absence preserves the original engine exactly.
const PRECISION_SKILLS = ["quick_turn", "surge", "dive", "zigzag", "feint"]
const PRECISION_NUMBERS = ["rest_seconds","turn_seconds","warning_seconds","action_seconds","fatigue_seconds","feint_seconds","burst_reel","success_tension","miss_tension","fatigue_swim_scale","dive_speed","skill_swim_scale"]
var _precision_enabled := false
var _precision_armed := false
var _precision_previous_both := false
var _precision_used_window := -1
var _precision_cycle := 0
var _precision_cycle_start := 0.0
var _precision_plan: Array = []
var _precision_stage_key := ""
var _precision_skill := ""
var _precision_remaining := 0.0
var _precision_event_id := 0
var _precision_event: Dictionary = {}
# 拉扯手感（2026-11-14，钓鱼手感方案 3.2，抛竿记录 bite 4 起）：配置里有 tug 才用，没有就照原来的 _fight 一字不改。
# 张力分成底子（_tension，拉着涨、松开降，涨速随鱼的力气起伏）和一下一下的拽（_jerk，猛跳后按半衰期回落）；
# 拉力按住时 rise 秒升满、松开 fall 秒卸完；合起来顶到 1.0 要连续 overload_seconds 秒才断，顶着时鱼往远处退。
const TUG_NUMBERS = ["rise","fall","gain_scale","power","jerk_half","jerk_release","surge_kick","turn_kick","feint_kick","overload_seconds","overload_drift","perfect_smooth"]
const TUG_RANGES = ["power_period","jerk_gap","jerk_size"]
var _tug_enabled := false
var _tug_rng := RandomNumberGenerator.new()
var _pull := 0.0
var _pull_side := 0
var _jerk := 0.0
var _jerk_clock := 0.0
var _tug_period := 1.0
var _tug_phase := 0.0
var _tug_seen_phase := ""
var _overload := 0.0
var _smooth := 0.0
var _peak_smooth := 0.0
var _tug_event_id := 0
var _tug_event: Dictionary = {}
# 招牌动作和水草（2026-11-15 钓鱼玩法深化第一版，抛竿记录 bite 5 起）：配置里有 signature（要和 precision、tug 一起）才用，没有就照 bite 4 一字不改。
# 每两轮行为里有一轮（第 0、2、4…轮）是这条鱼的招牌动作，另一轮照原来的技能；预兆是 warning 阶段，招牌动作完了有破绽 opening。
# 水草在左右边上（|x| ≥ weed_edge），鱼进去就缠住；往反方向拉够 unsnag_seconds 秒解开，缠满 snag_limit 秒磨断线。
const SIGNATURES = ["leap", "burrow", "run", "spin", "feint"]
const SIG_NUMBERS = ["omen_seconds","first_rest","first_rest_easy","leap_seconds","leap_gain","run_seconds","run_speed","run_gain","spin_seconds","spin_gain","feint_seconds","burrow_seconds","burrow_swim","burrow_hold","opening_seconds","run_opening_scale","opening_reel","weed_edge","weed_chance","snag_rise","unsnag_seconds","snag_limit","snag_grace"]
const SIG_ACTIONS = ["leap", "run", "spin", "burrow"]
const SNAG_DRIFT_CAP := 0.95   ## bite 7：缠住时鱼最远退到哪（和长跑一样不跑出画面）
var _sig_enabled := false
var _sig := ""
var _sig_rng := RandomNumberGenerator.new()
var _weeds := [false, false]   ## 左边、右边有没有水草
var _snag := 0                 ## 缠在哪边的水草里：-1 左、1 右、0 没缠
var _snag_time := 0.0
var _snag_free := 0.0
var _snag_cool := 0.0
var _snags := 0
var _plan_time := 0.0          ## 行为计划的时钟（缠住时停）
var _sig_event_id := 0
var _sig_event: Dictionary = {}
var _sig_seen_phase := ""

static func _valid_signature(value: Variant) -> bool:
	# first_scale（bite 9 起可选，2026-11-15 主管定“开场别冤死”）：第一轮（上钩后第一招）的猛拽、拉着时张力涨得猛的倍数、长跑退线都乘它
	if value is Dictionary and value.has("first_scale"):
		var fs: Variant = value.first_scale
		if not (fs is int or fs is float) or not is_finite(float(fs)) or float(fs) <= 0.0 or float(fs) > 1.0: return false
		var rest0: Dictionary = value.duplicate()
		rest0.erase("first_scale")
		return _valid_signature(rest0)
	# burrow_opening（bite 9 起可选，0 或 1）：1 = 钻窝打完也给破绽（opening），不是平常的累了（原来累了的空当太短，反应慢的人一个都抓不到）
	if value is Dictionary and value.has("burrow_opening"):
		var bo: Variant = value.burrow_opening
		if not (bo is int or bo is float) or not float(bo) in [0.0, 1.0]: return false
		var rest1: Dictionary = value.duplicate()
		rest1.erase("burrow_opening")
		return _valid_signature(rest1)
	# snag_drift（bite 7 起可选，2026-11-15 用户反馈“缠住了看不出惩罚”）：缠在水草里时鱼每秒往远处退多少（已收的进度往回退）
	if value is Dictionary and value.has("snag_drift"):
		var sd: Variant = value.snag_drift
		if not (sd is int or sd is float) or not is_finite(float(sd)) or float(sd) < 0.0 or float(sd) > 1.0: return false
		var rest: Dictionary = value.duplicate()
		rest.erase("snag_drift")
		return _valid_signature(rest)
	if not value is Dictionary or value.size() != SIG_NUMBERS.size() + 1 or not str(value.get("kind", "")) in SIGNATURES: return false
	for key in SIG_NUMBERS:
		var v: Variant = value.get(key)
		if not (v is int or v is float) or not is_finite(float(v)) or float(v) < 0.0 or float(v) > 10.0: return false
	for key in ["omen_seconds", "first_rest", "leap_seconds", "run_seconds", "spin_seconds", "feint_seconds", "burrow_seconds", "opening_seconds", "unsnag_seconds", "snag_limit"]:
		if float(value[key]) < STEP: return false
	return float(value.weed_edge) > 0.0 and float(value.weed_edge) < 1.0 and float(value.weed_chance) <= 1.0 and float(value.opening_reel) >= 1.0 and float(value.burrow_hold) <= 1.0

static func _valid_tug(value: Variant) -> bool:
	# kick_spread（bite 6 起可选）：冲刺、急转、装死醒来、跃出那一下的猛拽每次乘一个 [低, 高] 之间的随机数
	if value is Dictionary and value.has("kick_spread"):
		var ks: Variant=value.kick_spread
		if not ks is Array or ks.size()!=2 or not (ks[0] is int or ks[0] is float) or not (ks[1] is int or ks[1] is float) or not is_finite(float(ks[0])) or not is_finite(float(ks[1])) or float(ks[0])<0.0 or float(ks[0])>float(ks[1]) or float(ks[1])>10.0:return false
		var rest: Dictionary=value.duplicate()
		rest.erase("kick_spread")
		return _valid_tug(rest)
	if not value is Dictionary or value.size()!=TUG_NUMBERS.size()+TUG_RANGES.size():return false
	for key in TUG_NUMBERS:
		var v: Variant=value.get(key)
		if not (v is int or v is float) or not is_finite(float(v)) or float(v)<0.0 or float(v)>10.0:return false
	for key in TUG_RANGES:
		var r: Variant=value.get(key)
		if not r is Array or r.size()!=2:return false
		for v in r:
			if not (v is int or v is float) or not is_finite(float(v)) or float(v)<0.0 or float(v)>10.0:return false
		if float(r[0])>float(r[1]):return false
	for key in ["rise","fall","jerk_half","perfect_smooth"]:
		if float(value[key])<STEP:return false
	return float(value.power_period[0])>=STEP and float(value.jerk_gap[0])>=STEP and float(value.power)<1.0 and float(value.jerk_release)<=1.0 and float(value.gain_scale)>0.0

static func _valid_precision(value: Variant) -> bool:
	if not value is Dictionary or value.size()!=PRECISION_NUMBERS.size()+3:return false
	if not (value.get("version") is int or value.get("version") is float) or value.version!=1 or not (value.get("difficulty") is int or value.get("difficulty") is float) or not is_finite(float(value.difficulty)) or value.difficulty!=floor(float(value.difficulty)) or value.difficulty<1 or value.difficulty>5:return false
	if not value.get("skills") is Array or value.skills.size()!=value.difficulty:return false
	var seen={}
	for skill in value.skills:
		if not skill is String or not skill in PRECISION_SKILLS or seen.has(skill):return false
		seen[skill]=true
	for key in PRECISION_NUMBERS:
		if not (value.get(key) is int or value.get(key) is float) or not is_finite(float(value[key])) or value[key]<=0.0 or value[key]>10.0:return false
	# 累了的空当最少 0.25 秒（2026-11-15 bite 9 起难鱼的破绽窗口按难度值缩到 0.25；原来 0.45，旧配置都在这之上）
	if value.turn_seconds<0.3 or value.warning_seconds<0.3 or value.fatigue_seconds<0.25 or value.rest_seconds<1.0:return false
	for key in ["burst_reel","success_tension","miss_tension","fatigue_swim_scale","dive_speed"]:
		if value[key]>1.0:return false
	return value.skill_swim_scale>=1.0

## UI lifecycle neutralization: never advances, rearms or synthesizes an edge.
func reset_input() -> void:
	_precision_armed=false
	_precision_previous_both=false


static func validate_config(config: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	for key in NUMBERS:
		if not config.has(key) or not (config[key] is float or config[key] is int):
			errors.append("Missing/non-numeric: " + key)
		elif not is_finite(float(config[key])):
			errors.append("Non-finite: " + key)
	if not errors.is_empty():
		return errors
	if not config.get("style", "") in STYLES:
		errors.append("Unknown style")
	var tease_value: Variant = config.get("tease_count")
	if not (tease_value is int or tease_value is float) or not is_finite(float(tease_value)) or float(tease_value) < 1.0 or float(tease_value) > 1000000.0 or float(tease_value) != floor(float(tease_value)):
		errors.append("tease_count must be a positive integer")
	for key in NUMBERS:
		if key != "start_x" and float(config[key]) < 0.0:
			errors.append("Negative: " + key)
	for key in ["wait_seconds", "tease_seconds", "hook_window", "cycle_seconds", "treasure_seconds"]:
		if float(config[key]) < STEP:
			errors.append("Must be >= STEP: " + key)
	for key in ["start_tension", "treasure_chance", "treasure_safe_limit", "pause_reel_scale"]:
		if float(config[key]) > 1.0:
			errors.append("Must be <= 1: " + key)
	if absf(config.start_x) > 1.0 or config.start_depth <= 0.0 or config.start_depth > 1.0 or config.start_tension >= 1.0:
		errors.append("Initial fish must be in water with unbroken line")
	if config.warning_seconds + config.surge_seconds + config.pause_seconds >= config.cycle_seconds:
		errors.append("Behavior phases must fit cycle")
	# 每次试探各自的间隔（2026-11-12 咬钩随机）：可选，没有就照旧每次都用 tease_seconds。
	if config.has("tease_gaps"):
		var gaps: Variant = config.tease_gaps
		var need := int(float(config.get("tease_count", 1))) + (2 if config.get("style") == "cunning" else 0)
		if not gaps is Array or gaps.size() < need:
			errors.append("tease_gaps must cover every tease")
		else:
			for gap in gaps:
				if not (gap is float or gap is int) or not is_finite(float(gap)) or float(gap) < STEP:
					errors.append("tease_gaps must be >= STEP")
					break
	# 开头几秒不会逃、宝箱进度会退（2026-11-12）：可选，没有就照旧。
	if config.has("escape_grace") and (not (config.escape_grace is float or config.escape_grace is int) or not is_finite(float(config.escape_grace)) or float(config.escape_grace) < 0.0 or float(config.escape_grace) > 10.0):
		errors.append("escape_grace must be 0..10 seconds")
	if config.has("treasure_decay") and (not (config.treasure_decay is float or config.treasure_decay is int) or not is_finite(float(config.treasure_decay)) or float(config.treasure_decay) < 0.0 or float(config.treasure_decay) > 1.0):
		errors.append("treasure_decay must be 0..1")
	if config.has("precision") and not _valid_precision(config.precision):
		errors.append("Invalid precision profile")
	if config.has("tug") and not _valid_tug(config.tug):
		errors.append("Invalid tug profile")
	if config.has("signature") and (not _valid_signature(config.signature) or not config.has("tug") or not config.has("precision")):
		errors.append("Invalid signature profile")
	return errors

func configure(config: Dictionary, random_seed: int, session_id: String) -> PackedStringArray:
	var errors := validate_config(config)
	if _state != "NEW":
		errors.append("Session is single-use")
	if session_id.strip_edges().is_empty():
		errors.append("session_id required for external settlement")
	if not errors.is_empty():
		return errors
	_config = config.duplicate(true)
	_config.tease_count = int(_config.tease_count)
	_precision_enabled=_config.has("precision")
	if _precision_enabled:
		_config.precision.version=int(_config.precision.version)
		_config.precision.difficulty=int(_config.precision.difficulty)
	_rng.seed = random_seed
	_id = session_id
	_x = config.start_x
	_depth = config.start_depth
	_tension = config.start_tension
	_peak = _tension
	_treasure = _rng.randf() < config.treasure_chance
	_tug_enabled = _config.has("tug")
	if _tug_enabled:
		# 拽的节奏用另一个随机数（同一竿的种子派生），不动原来那串随机数：同一颗种子鱼往哪边游和 bite 3 一样
		_tug_rng.seed = (random_seed + 0x9E3779B9) & 0x7FFFFFFFFFFFFFFF
		_tug_period = _tug_rng.randf_range(float(_config.tug.power_period[0]), float(_config.tug.power_period[1]))
		_tug_phase = _tug_rng.randf() * TAU
		_jerk_clock = _tug_rng.randf_range(float(_config.tug.jerk_gap[0]), float(_config.tug.jerk_gap[1]))
		_smooth = _tension
		_peak_smooth = _tension
	_sig_enabled = _config.has("signature")
	if _sig_enabled:
		# 水草放哪边用第三串随机数（同一竿种子派生），不动前两串：鱼往哪边游、拽的节奏和 bite 4 一样
		var sg: Dictionary = _config.signature
		_sig = str(sg.kind)
		_sig_rng.seed = (random_seed + 0x2545F491) & 0x7FFFFFFFFFFFFFFF
		if _sig == "burrow": _weeds = [true, true]
		elif _sig_rng.randf() < float(sg.weed_chance): _weeds = [true, false] if _sig_rng.randf() < 0.5 else [false, true]
	_state = "WAIT"
	return errors

func pull_hook() -> bool:
	if _state == "WAIT" or _state == "TEASE":
		_finish("early_pull")
		return false
	if _state != "BITE":
		return false
	_state = "FIGHT"
	_elapsed = 0.0
	_accumulator = 0.0
	_update_behavior()
	return true

func cancel() -> void:
	if _state != "NEW" and _state != "TERMINAL":
		_finish("cancelled")

## Inputs are held constant throughout this interval. Split intervals at input edges.
## A bound prevents accidental multi-hour loops; rejected calls do not mutate state.
func advance(delta: float, left: bool = false, right: bool = false) -> bool:
	if not is_finite(delta) or delta < 0.0 or delta > 60.0:
		return false
	if _state == "NEW" or _state == "TERMINAL":
		return false
	_accumulator += delta
	while _accumulator + 0.000000001 >= STEP and _state != "TERMINAL":
		_accumulator = maxf(0.0, _accumulator - STEP)
		_tick(left, right)
	return true

func _tick(left: bool, right: bool) -> void:
	_elapsed += STEP
	match _state:
		"WAIT":
			if _elapsed + 0.000000001 >= _config.wait_seconds:
				_state = "TEASE"
				_elapsed = 0.0
		"TEASE":
			var gap: float = float(_config.tease_gaps[_teases]) if _config.has("tease_gaps") else float(_config.tease_seconds)
			if _elapsed + 0.000000001 >= gap:
				_teases += 1
				_elapsed = 0.0
				if _teases >= _config.tease_count + (2 if _config.style == "cunning" else 0):
					_state = "BITE"
		"BITE":
			if _elapsed + 0.000000001 >= _config.hook_window:
				_finish("missed_bite")
		"FIGHT":
			_fight(left, right)

func _update_behavior() -> void:
	if _precision_enabled:
		_update_precision_behavior()
		return
	var cycle := int(floor((_fight_time + 0.000000001) / _config.cycle_seconds))
	if cycle != _cycle:
		_cycle = cycle
		_direction = -1 if _rng.randi_range(0, 1) == 0 else 1
	var local: float = fmod(_fight_time + 0.000000001, _config.cycle_seconds)
	_phase = "steady"
	if _config.style == "endurance":
		return
	var pause: float = _config.pause_seconds if _config.style == "cunning" else 0.0
	if local < pause:
		_phase = "pause"
	elif local < pause + _config.warning_seconds:
		_phase = "warning"
	elif local < pause + _config.warning_seconds + _config.surge_seconds:
		_phase = "surge"

func _build_precision_plan() -> void:
	var p=_config.precision
	if _sig_enabled and _precision_cycle%2==0:
		_build_signature_plan()
		return
	_precision_skill=p.skills[(_precision_cycle/2 if _sig_enabled else _precision_cycle)%p.skills.size()]
	_precision_plan=[{"phase":"steady","seconds":p.rest_seconds}]
	match _precision_skill:
		"quick_turn":
			_precision_plan.append({"phase":"turning","seconds":p.turn_seconds})
			_precision_plan.append({"phase":"quick_turn","seconds":p.action_seconds,"flip":true})
		"surge","dive":
			_precision_plan.append({"phase":"warning","seconds":p.warning_seconds})
			_precision_plan.append({"phase":_precision_skill,"seconds":p.action_seconds})
		"zigzag":
			for i in 2:
				_precision_plan.append({"phase":"turning","seconds":p.turn_seconds})
				_precision_plan.append({"phase":"quick_turn","seconds":p.action_seconds,"flip":true})
		"feint":
			_precision_plan.append({"phase":"feint","seconds":p.feint_seconds})
			_precision_plan.append({"phase":"warning","seconds":p.warning_seconds})
			_precision_plan.append({"phase":"surge","seconds":p.action_seconds})
	_precision_plan.append({"phase":"fatigue","seconds":p.fatigue_seconds})
## 招牌动作那一轮：先缓一会儿（第一轮 first_rest 秒），预兆，动作，破绽（钻窝完了是平常的累了）。
func _build_signature_plan() -> void:
	var p=_config.precision
	var sg: Dictionary=_config.signature
	_precision_skill="sig_"+_sig
	var first:=float(sg.first_rest_easy) if int(p.difficulty)<=1 else float(sg.first_rest)
	_precision_plan=[{"phase":"steady","seconds":first if _precision_cycle==0 else float(p.rest_seconds)}]
	var opening:={"phase":"opening","seconds":float(sg.opening_seconds)}
	match _sig:
		"leap":
			_precision_plan.append({"phase":"warning","seconds":float(sg.omen_seconds)})
			_precision_plan.append({"phase":"leap","seconds":float(sg.leap_seconds)})
		"run":
			_precision_plan.append({"phase":"warning","seconds":float(sg.omen_seconds)})
			_precision_plan.append({"phase":"run","seconds":float(sg.run_seconds)})
			opening.seconds=float(sg.opening_seconds)*float(sg.run_opening_scale)
		"spin":
			_precision_plan.append({"phase":"warning","seconds":float(sg.omen_seconds)})
			_precision_plan.append({"phase":"spin","seconds":float(sg.spin_seconds)})
		"feint":
			_precision_plan.append({"phase":"feint","seconds":float(sg.feint_seconds)})
			_precision_plan.append({"phase":"warning","seconds":float(sg.omen_seconds)})
			_precision_plan.append({"phase":"surge","seconds":float(p.action_seconds)})
		"burrow":
			_precision_plan.append({"phase":"warning","seconds":float(sg.omen_seconds),"aim":true})
			_precision_plan.append({"phase":"burrow","seconds":float(sg.burrow_seconds)})
			if float(sg.get("burrow_opening", 0.0)) < 0.5: opening={"phase":"fatigue","seconds":float(p.fatigue_seconds)}
	_precision_plan.append(opening)
## 钻窝的预兆：鱼掉头往有水草的一边（两边都有挑近的那边）。
func _aim_weeds() -> void:
	var side:=1 if _x>=0.0 else -1
	if not _weeds[0 if side<0 else 1] and _weeds[1 if side<0 else 0]: side=-side
	_direction=side
func _update_precision_behavior() -> void:
	var clock:=_plan_time if _sig_enabled else _fight_time
	if _precision_plan.is_empty():
		_direction=-1 if _rng.randi_range(0,1)==0 else 1
		_build_precision_plan()
	var duration=0.0
	for stage in _precision_plan:duration+=stage.seconds
	while clock-_precision_cycle_start+0.000000001>=duration:
		_precision_cycle_start+=duration;_precision_cycle+=1;_build_precision_plan()
		duration=0.0
		for stage in _precision_plan:duration+=stage.seconds
	var local=clock-_precision_cycle_start
	for i in _precision_plan.size():
		var stage=_precision_plan[i]
		if local+0.000000001<stage.seconds or i==_precision_plan.size()-1:
			_phase=stage.phase;_precision_remaining=maxf(0.0,stage.seconds-local)
			var key=str(_precision_cycle)+":"+str(i)
			if key!=_precision_stage_key:
				_precision_stage_key=key
				if stage.get("flip",false):_direction=-_direction
				if stage.get("aim",false):_aim_weeds()
			return
		local-=stage.seconds
func _precision_input(left:bool,right:bool) -> void:
	var both=left and right
	if not left and not right:_precision_armed=true
	if both and not _precision_previous_both and _precision_armed:
		var success=(_phase=="fatigue" or _phase=="opening") and _precision_used_window!=_precision_cycle
		var depth_gain=0.0;var tension_cost=float(_config.precision.success_tension if success else _config.precision.miss_tension)
		if success:
			# 招牌动作的破绽（bite 5）收一大截：平时的 opening_reel 倍
			var reel:=float(_config.precision.burst_reel)*(float(_config.signature.opening_reel) if _phase=="opening" else 1.0)
			depth_gain=minf(maxf(_depth,0.0),reel)
			_depth-=reel;_precision_used_window=_precision_cycle
		_tension=clampf(_tension+tension_cost,0.0,1.0);_peak=maxf(_peak,_tension)
		_precision_event_id+=1
		_precision_event={"id":_precision_event_id,"kind":"success" if success else "miss","window_id":_precision_cycle,"depth_gain":depth_gain,"tension_cost":tension_cost}
		if success and _phase=="opening": _precision_event.opening=true
		_precision_armed=false
	_precision_previous_both=both

func _fight(left: bool, right: bool) -> void:
	if _tug_enabled:
		_fight_tug(left, right)
		return
	_update_behavior()
	if _precision_enabled:_precision_input(left,right)
	var precision_broken=_precision_enabled and _tension>=1.0
	var swim_direction := 0 if _phase == "pause" else _direction
	var correct := left != right and (swim_direction == 0 or (left and swim_direction > 0) or (right and swim_direction < 0))
	var scale: float = _config.surge_scale if _phase == "surge" else 1.0
	var velocity: float = swim_direction * _config.swim_speed * scale
	if _precision_enabled:
		if _phase=="surge":velocity=swim_direction*_config.swim_speed*_config.precision.skill_swim_scale
		elif _phase=="fatigue":velocity*=_config.precision.fatigue_swim_scale
		elif _phase in ["turning","warning","feint"]:velocity*=0.5
		if _phase=="dive":_depth+=_config.precision.dive_speed*STEP
	if correct:
		# Counter-pull can reverse drift, not a boundary clamp or automatic bounce.
		if swim_direction != 0:
			velocity -= swim_direction * _config.control_speed
		_depth -= _config.reel_speed * (_config.pause_reel_scale if swim_direction == 0 else 1.0) * STEP
		_tension += _config.tension_gain * scale * STEP
	elif left != right:
		_depth += _config.escape_speed * STEP
		_tension += _config.tension_gain * scale * STEP
	else:
		_depth += _config.escape_speed * STEP
		_tension -= _config.release_rate * STEP
	_x += velocity * STEP
	_tension = 1.0 if precision_broken else clampf(_tension, 0.0, 1.0)
	_peak = maxf(_peak, _tension)
	if _treasure and correct and _tension <= _config.treasure_safe_limit:
		_treasure_progress += STEP
	elif _treasure and _treasure_progress + 0.000000001 < _config.treasure_seconds and (( left != right and not correct) or _tension > _config.treasure_safe_limit):
		# 拉错方向或张力过线时宝箱进度慢慢退（满了就不退；两键都松不算拉错）
		_treasure_progress = maxf(0.0, _treasure_progress - STEP * float(_config.get("treasure_decay", 0.0)))
	_fight_time += STEP
	# Failure wins if a discrete step simultaneously crosses catch and danger limits.
	if _tension >= 1.0:
		_finish("line_broken")
	elif (absf(_x) > 1.0 or _depth > 1.0) and _fight_time + 0.000000001 >= float(_config.get("escape_grace", 0.0)):
		_finish("escaped")
	elif _depth <= 0.0:
		_finish("caught")
	else:
		# 开头 escape_grace 秒里鱼冲到边上也不算跑：按在边上
		_x = clampf(_x, -1.0, 1.0)
		_depth = minf(_depth, 1.0)
		_update_behavior()

## bite 4 的一步（规则不变：鱼往哪边游就按住反方向拉，松开是放线，鱼游出画面脱钩；只改张力怎么变）。
func _fight_tug(left: bool, right: bool) -> void:
	_update_behavior()
	var tug: Dictionary = _config.tug
	if _precision_enabled:_precision_input(left,right)
	var held := left != right
	if held: _pull_side = -1 if left else 1
	# 拉力有起落：按住 rise 秒升满，松开 fall 秒卸完（卸的时候还按刚才那边拉着）
	_pull = move_toward(_pull, 1.0 if held else 0.0, STEP / float(tug.rise if held else tug.fall))
	var p := _pull
	var swim_direction := 0 if _phase == "pause" or (_sig_enabled and _phase == "spin") else _direction
	var correct := p > 0.0 and (swim_direction == 0 or swim_direction == -_pull_side)
	var scale: float = _config.surge_scale if _phase == "surge" else 1.0
	var velocity: float = swim_direction * _config.swim_speed * scale
	if _precision_enabled:
		if _phase=="surge":velocity=swim_direction*_config.swim_speed*_config.precision.skill_swim_scale
		elif _phase=="fatigue" or _phase=="opening":velocity*=_config.precision.fatigue_swim_scale
		elif _phase in ["turning","warning","feint"]:velocity*=0.5
		if _phase=="dive":_depth+=_config.precision.dive_speed*STEP
	# 招牌动作（bite 5）：跃出时横着慢、拉着张力涨得猛；长跑往远处跑、收不回来；钻窝游得快；打转原地翻（上面已当成不游）
	var sig_gain := 1.0
	var depth_before := _depth
	var first := _first_scale()
	if _sig_enabled:
		var sg: Dictionary = _config.signature
		match _phase:
			"leap": velocity *= 0.5; sig_gain = 1.0 + (float(sg.leap_gain) - 1.0) * first
			"run": velocity *= 0.3; sig_gain = 1.0 + (float(sg.run_gain) - 1.0) * first
			"spin": sig_gain = 1.0 + (float(sg.spin_gain) - 1.0) * first
			"burrow":
				# 钻窝：往水草猛冲；往反方向拉着能把它拖慢 burrow_hold（赶在钻进去前拉开）
				var held_back := float(sg.burrow_hold) * p if correct else 0.0
				velocity = swim_direction * _config.swim_speed * float(sg.burrow_swim) * (1.0 - held_back)
		if _snag != 0:
			velocity = 0.0
			sig_gain = maxf(sig_gain, 1.0)
	if correct and not (_sig_enabled and _phase == "run"):
		if swim_direction != 0:
			velocity -= swim_direction * _config.control_speed * p
		_depth -= _config.reel_speed * (_config.pause_reel_scale if swim_direction == 0 else 1.0) * p * STEP
		_depth += _config.escape_speed * (1.0 - p) * STEP
	else:
		_depth += _config.escape_speed * STEP
	if _sig_enabled and _phase == "run":
		# 长跑：鱼自己往远处跑，跑到 0.95 为止（跑本身不会跑出画面，跑完必累）
		_depth = maxf(_depth, minf(0.95, depth_before + float(_config.signature.run_speed) * first * STEP))
	if _snag != 0:
		# 缠在水草里：收不动；bite 7 起鱼趁机往回跑（每秒退 snag_drift，最远退到 SNAG_DRIFT_CAP，缠住本身不会让鱼跑掉，磨断线才算输）
		_depth = depth_before
		var drift := float(_config.signature.get("snag_drift", 0.0))
		if drift > 0.0 and _depth < SNAG_DRIFT_CAP: _depth = minf(SNAG_DRIFT_CAP, _depth + drift * STEP)
	# 张力底子：拉着涨（涨速 ×gain_scale，随鱼的力气在 1±power 之间起伏），松开降
	var power := 1.0 + float(tug.power) * sin(TAU * _fight_time / _tug_period + _tug_phase)
	_tension += (_config.tension_gain * scale * sig_gain * float(tug.gain_scale) * power * p - _config.release_rate * (1.0 - p)) * STEP
	if _snag != 0: _tension += float(_config.signature.snag_rise) * STEP  # 线磨着水草，张力一直涨
	_tension = clampf(_tension, 0.0, 1.0)
	# 鱼一下一下地拽：隔 jerk_gap 秒甩一下头，张力猛跳一截再按半衰期回落；松手时减半，停顿、累了不拽
	_jerk *= pow(0.5, STEP / float(tug.jerk_half))
	_jerk_clock -= STEP
	var ease_off := lerpf(float(tug.jerk_release), 1.0, p)
	if _jerk_clock <= 0.0:
		_jerk_clock = _tug_rng.randf_range(float(tug.jerk_gap[0]), float(tug.jerk_gap[1]))
		var size := _tug_rng.randf_range(float(tug.jerk_size[0]), float(tug.jerk_size[1]))
		if not _phase in ["pause", "fatigue", "opening"]: _kick(size * ease_off, "jerk")
	# 技能那一下：冲刺、急转、装死后甩头；跃出水甩头（bite 5）
	if _phase != _tug_seen_phase:
		if _phase == "surge" and _tug_seen_phase != "feint": _kick(float(tug.surge_kick) * ease_off * _kick_spread() * first, "surge")
		elif _phase == "quick_turn": _kick(float(tug.turn_kick) * ease_off * _kick_spread() * first, "turn")
		elif _tug_seen_phase == "feint": _kick(float(tug.feint_kick) * ease_off * _kick_spread() * first, "feint")
		elif _sig_enabled and _phase == "leap": _kick(float(tug.surge_kick) * ease_off * _kick_spread() * first, "leap")
		_tug_seen_phase = _phase
	var total := minf(1.0, _tension + _jerk)
	# 过载缓冲：顶在 1.0 要连续 overload_seconds 秒才断；顶着时线从卷线器往外放，鱼往远处退
	if total >= 1.0:
		_overload += STEP
		if _snag == 0: _depth += float(tug.overload_drift) * STEP
	else:
		_overload = 0.0
	_x += velocity * STEP
	var snag_broke := _sig_enabled and _snag_step(correct, p)
	_peak = maxf(_peak, total)
	_smooth = lerpf(_smooth, total, 1.0 - exp(-STEP / float(tug.perfect_smooth)))
	_peak_smooth = maxf(_peak_smooth, _smooth)
	if _treasure and correct and total <= _config.treasure_safe_limit:
		_treasure_progress += STEP * p
	elif _treasure and _treasure_progress + 0.000000001 < _config.treasure_seconds and ((held and not correct) or total > _config.treasure_safe_limit):
		_treasure_progress = maxf(0.0, _treasure_progress - STEP * float(_config.get("treasure_decay", 0.0)))
	_fight_time += STEP
	if _sig_enabled and _snag == 0: _plan_time += STEP
	if _overload + 0.000000001 >= float(tug.overload_seconds) or snag_broke:
		_finish("line_broken")
	elif (absf(_x) > 1.0 or _depth > 1.0) and _fight_time + 0.000000001 >= float(_config.get("escape_grace", 0.0)):
		_finish("escaped")
	elif _depth <= 0.0:
		_finish("caught")
	else:
		_x = clampf(_x, -1.0, 1.0)
		_depth = minf(_depth, 1.0)
		_update_behavior()

## 水草（bite 5）每一步：鱼游进有水草的一边就缠住；缠着时按在水草里、往反方向拉攒解开的进度（拉错、松手慢慢退），
## 攒够解开（鱼往回窜一点、掉头），缠满 snag_limit 秒磨断线（返回 true）。招牌动作换阶段也在这里记事件给画面和声音。
func _snag_step(correct: bool, p: float) -> bool:
	var sg: Dictionary = _config.signature
	var edge := float(sg.weed_edge)
	if _phase != _sig_seen_phase:
		if _phase in SIG_ACTIONS or _phase == "opening" or (_phase == "warning" and _precision_skill.begins_with("sig_")) or (_phase == "feint" and _precision_skill.begins_with("sig_")):
			_sig_emit("omen" if _phase == "warning" else _phase)
		_sig_seen_phase = _phase
	_snag_cool = maxf(0.0, _snag_cool - STEP)
	if _snag == 0:
		if _snag_cool > 0.0: return false
		for side in [-1, 1]:
			if _weeds[0 if side < 0 else 1] and _x * side >= edge:
				_snag = side
				_snag_time = 0.0
				_snag_free = 0.0
				_snags += 1
				_direction = side
				_sig_emit("snag")
				break
		return false
	_x = clampf(_x * _snag, edge, minf(0.99, edge + 0.08)) * _snag
	_direction = _snag
	_snag_time += STEP
	# 解开的进度：往反方向拉着攒，松手不退（新手松一下再拉也解得开），拉错方向慢慢退
	if correct: _snag_free += STEP * p
	elif p > 0.0: _snag_free = maxf(0.0, _snag_free - STEP * 0.5 * p)
	if _snag_free + 0.000000001 >= float(sg.unsnag_seconds):
		_x = _snag * (edge - 0.12)
		_direction = -_snag
		_snag = 0
		_snag_cool = float(sg.snag_grace)
		_sig_emit("unsnag")
		return false
	return _snag_time + 0.000000001 >= float(sg.snag_limit)

func _sig_emit(kind: String) -> void:
	_sig_event_id += 1
	_sig_event = {"id": _sig_event_id, "kind": kind}

## 猛拽的随机倍数（bite 6 起 tug.kick_spread；没有就是 1，不动拽的那串随机数，bite 4、5 照旧）。
func _kick_spread() -> float:
	if not _config.tug.has("kick_spread"): return 1.0
	return _tug_rng.randf_range(float(_config.tug.kick_spread[0]), float(_config.tug.kick_spread[1]))

## 第一轮（上钩后第一招）的力度倍数：bite 9 起 signature.first_scale；没有就是 1（bite 8 以前照旧）。
func _first_scale() -> float:
	if not _sig_enabled or _precision_cycle != 0: return 1.0
	return float(_config.signature.get("first_scale", 1.0))

func _kick(amount: float, kind: String) -> void:
	_jerk += amount
	_tug_event_id += 1
	_tug_event = {"id": _tug_event_id, "kind": kind, "size": amount}

func _finish(reason: String) -> void:
	if _state == "TERMINAL":
		return
	_state = "TERMINAL"
	# bite 4 起“完美”和记下的最高张力都用 0.15 秒平滑后的（拽一下的尖峰不算），收据照旧是“完美 = 最高张力不过七成”
	var peak := _peak_smooth if _tug_enabled else _peak
	_result = {"session_id": _id, "reason": reason, "caught": reason == "caught", "perfect": reason == "caught" and peak <= PERFECT_LIMIT, "treasure": reason == "caught" and _treasure and _treasure_progress + 0.000000001 >= _config.treasure_seconds, "peak_danger": peak, "fight_seconds": _fight_time}
	finished.emit(_result.duplicate(true))

func snapshot() -> Dictionary:
	var value={"state": _state, "x": _x, "depth": _depth, "tension": _tension, "peak_danger": _peak, "swim_direction": 0 if _phase == "pause" or (_sig_enabled and _phase == "spin") else _direction, "phase": _phase, "warning": _phase == "warning", "teases": _teases, "treasure_visible": _treasure and _state == "FIGHT", "treasure_progress": _treasure_progress, "result": _result.duplicate(true)}
	if _config.has("treasure_decay"): value["treasure_ratio"] = clampf(_treasure_progress / maxf(STEP, float(_config.treasure_seconds)), 0.0, 1.0)  # 全屏小游戏左下角宝箱圈
	if _tug_enabled:
		# 张力报合起来的（底子＋拽）；画面、声音、手柄要的拉力、拽、过载另给
		value.tension = minf(1.0, _tension + _jerk)
		value.tug = {"pull": _pull, "side": _pull_side, "base": _tension, "jerk": _jerk, "overload": clampf(_overload / float(_config.tug.overload_seconds), 0.0, 1.0), "event": _tug_event.duplicate()}
	if _precision_enabled:
		value.precision={"enabled":true,"difficulty_stars":_config.precision.difficulty,"skill":_precision_skill,"armed":_precision_armed,"window_id":_precision_cycle,"window_open":_state=="FIGHT" and (_phase=="fatigue" or _phase=="opening"),"window_used":_precision_used_window==_precision_cycle,"window_remaining":_precision_remaining if _phase=="fatigue" or _phase=="opening" else 0.0,"window_duration":_config.precision.fatigue_seconds,"next_direction":-_direction if _phase=="turning" else _direction,"event":_precision_event.duplicate(true)}
	if _sig_enabled:
		# 招牌动作和水草（bite 5）：这条鱼的招、现在是不是它的那一轮（omen 预兆、action 动作中、opening 破绽）、水草在哪边、缠住没有
		var sg: Dictionary = _config.signature
		var mine := _precision_skill.begins_with("sig_")
		value.signature = {"kind": _sig, "active": mine, "omen": mine and _phase == "warning", "action": _phase if _phase in SIG_ACTIONS or (mine and _phase in ["feint", "surge"]) else "",
			"opening": _phase == "opening", "weeds": _weeds.duplicate(), "weed_edge": float(sg.weed_edge), "snag": _snag,
			"snag_free": clampf(_snag_free / float(sg.unsnag_seconds), 0.0, 1.0) if _snag != 0 else 0.0,
			"snag_wear": clampf(_snag_time / float(sg.snag_limit), 0.0, 1.0) if _snag != 0 else 0.0, "snags": _snags, "left": _precision_remaining, "event": _sig_event.duplicate()}
		if value.has("precision"): value.precision.window_duration = float(sg.opening_seconds) * (float(sg.run_opening_scale) if _sig == "run" else 1.0) if _phase == "opening" else float(_config.precision.fatigue_seconds)
	return value

## This is a one-shot handoff, not an inventory transaction or durable receipt.
func claim_result() -> Dictionary:
	if _state != "TERMINAL" or _claimed:
		return {}
	_claimed = true
	return _result.duplicate(true)
