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
	_rng.seed = random_seed
	_id = session_id
	_x = config.start_x
	_depth = config.start_depth
	_tension = config.start_tension
	_peak = _tension
	_treasure = _rng.randf() < config.treasure_chance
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
			if _elapsed + 0.000000001 >= _config.tease_seconds:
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

func _fight(left: bool, right: bool) -> void:
	_update_behavior()
	var swim_direction := 0 if _phase == "pause" else _direction
	var correct := left != right and (swim_direction == 0 or (left and swim_direction > 0) or (right and swim_direction < 0))
	var scale: float = _config.surge_scale if _phase == "surge" else 1.0
	var velocity: float = swim_direction * _config.swim_speed * scale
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
	_tension = clampf(_tension, 0.0, 1.0)
	_peak = maxf(_peak, _tension)
	if _treasure and correct and _tension <= _config.treasure_safe_limit:
		_treasure_progress += STEP
	_fight_time += STEP
	# Failure wins if a discrete step simultaneously crosses catch and danger limits.
	if _tension >= 1.0:
		_finish("line_broken")
	elif absf(_x) > 1.0 or _depth > 1.0:
		_finish("escaped")
	elif _depth <= 0.0:
		_finish("caught")
	else:
		_update_behavior()

func _finish(reason: String) -> void:
	if _state == "TERMINAL":
		return
	_state = "TERMINAL"
	_result = {"session_id": _id, "reason": reason, "caught": reason == "caught", "perfect": reason == "caught" and _peak <= PERFECT_LIMIT, "treasure": reason == "caught" and _treasure and _treasure_progress + 0.000000001 >= _config.treasure_seconds, "peak_danger": _peak, "fight_seconds": _fight_time}
	finished.emit(_result.duplicate(true))

func snapshot() -> Dictionary:
	return {"state": _state, "x": _x, "depth": _depth, "tension": _tension, "peak_danger": _peak, "swim_direction": 0 if _phase == "pause" else _direction, "phase": _phase, "warning": _phase == "warning", "teases": _teases, "treasure_visible": _treasure and _state == "FIGHT", "treasure_progress": _treasure_progress, "result": _result.duplicate(true)}

## This is a one-shot handoff, not an inventory transaction or durable receipt.
func claim_result() -> Dictionary:
	if _state != "TERMINAL" or _claimed:
		return {}
	_claimed = true
	return _result.duplicate(true)
