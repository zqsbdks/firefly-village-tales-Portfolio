extends SceneTree
const Session = preload("res://core/fishing_session.gd")
var failures := 0
var checks := 0

# Explicit artificial fixture; NOT approved gameplay balancing or species data.
func fixture(overrides: Dictionary = {}) -> Dictionary:
	var c := {"style": "endurance", "wait_seconds": 0.02, "tease_seconds": 0.02, "tease_count": 1, "hook_window": 0.1, "start_x": 0.0, "start_depth": 0.5, "start_tension": 0.2, "swim_speed": 0.1, "escape_speed": 0.02, "control_speed": 0.2, "reel_speed": 0.1, "pause_reel_scale": 0.5, "tension_gain": 0.02, "release_rate": 0.1, "cycle_seconds": 2.0, "warning_seconds": 0.2, "surge_seconds": 0.3, "pause_seconds": 0.2, "surge_scale": 2.0, "treasure_chance": 1.0, "treasure_safe_limit": 0.7, "treasure_seconds": 0.1}
	c.merge(overrides, true)
	return c

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func start(overrides: Dictionary = {}, fight: bool = true):
	var s = Session.new()
	check(s.configure(fixture(overrides), 42, "test-cast").is_empty(), "valid config")
	if fight:
		while s.snapshot().state != "BITE":
			s.advance(0.01)
		check(s.pull_hook(), "hook in window")
	return s

func correct_step(s, dt: float = 0.01) -> void:
	var direction: int = s.snapshot().swim_direction
	s.advance(dt, direction >= 0, direction < 0)


## 拉扯手感（抛竿记录 bite 4，2026-11-14 钓鱼手感方案 3.2）：配置里有 tug 才用（上面的检查全是没有 tug 的老配置，照旧）；
## 拉力有起落、鱼一下一下地拽、技能猛跳、过载缓冲、完美看平滑后的张力；同一颗种子结果固定，切多少段推进都一样。
const TUG := {"rise": 0.15, "fall": 0.2, "gain_scale": 0.9, "power": 0.15, "power_period": [1.2, 2.0], "jerk_gap": [0.4, 0.9], "jerk_size": [0.02, 0.05], "jerk_half": 0.25,
	"jerk_release": 0.5, "surge_kick": 0.12, "turn_kick": 0.06, "feint_kick": 0.10, "overload_seconds": 0.25, "overload_drift": 0.05, "perfect_smooth": 0.15}

func tug(overrides: Dictionary = {}) -> Dictionary:
	var t := TUG.duplicate(true)
	t.merge(overrides, true)
	return t

## 招牌动作和水草（抛竿记录 bite 5，2026-11-15 钓鱼玩法深化第一版）：配置里有 signature（要和 precision、tug 一起）才用。
const PRECISION3 := {"version": 1, "difficulty": 3, "skills": ["quick_turn", "surge", "dive"], "rest_seconds": 2.0, "turn_seconds": 0.3, "warning_seconds": 0.3, "action_seconds": 0.35,
	"fatigue_seconds": 0.6, "feint_seconds": 0.7, "burst_reel": 0.08, "success_tension": 0.03, "miss_tension": 0.1, "fatigue_swim_scale": 0.35, "dive_speed": 0.09, "skill_swim_scale": 2.0}
const SIG := {"omen_seconds": 0.55, "first_rest": 2.0, "first_rest_easy": 0.8, "leap_seconds": 0.5, "leap_gain": 2.2, "run_seconds": 1.5, "run_speed": 0.03, "run_gain": 1.5,
	"spin_seconds": 1.4, "spin_gain": 1.8, "feint_seconds": 1.0, "burrow_seconds": 1.6, "burrow_swim": 7.0, "burrow_hold": 0.75, "opening_seconds": 0.6, "run_opening_scale": 1.5, "opening_reel": 2.0,
	"weed_edge": 0.78, "weed_chance": 0.5, "snag_rise": 0.12, "unsnag_seconds": 0.6, "snag_limit": 3.0, "snag_grace": 1.0}

func sig_config(kind: String, overrides: Dictionary = {}, sig_over: Dictionary = {}) -> Dictionary:
	var s := SIG.duplicate(true)
	s.kind = kind
	s.merge(sig_over, true)
	var c := {"tug": tug({"jerk_size": [0.0, 0.0]}), "precision": PRECISION3.duplicate(true), "signature": s, "escape_grace": 1.5}
	c.merge(overrides, true)
	return c

## 不按键走到 cond 成立（最多 seconds 秒），返回走到没有。
func until(s, cond: Callable, seconds: float, left := false, right := false) -> bool:
	for i in int(seconds * 100.0):
		if cond.call(s.snapshot()): return true
		if s.snapshot().state == "TERMINAL": return false
		s.advance(0.01, left, right)
	return cond.call(s.snapshot())

## 猛拽随机（抛竿记录 bite 6，2026-11-15 钓鱼难度分层）：tug 里可选 kick_spread，冲刺、急转、装死醒来、跃出那一下乘 [低, 高] 之间的随机数。
func _kick_spread_checks() -> void:
	check(Session.validate_config(fixture({"tug": tug({"kick_spread": [0.2, 1.8]})})).is_empty(), "tug 带 kick_spread 合法")
	for bad in [[1.8, 0.2], [-0.1, 1.0], [0.5], "x", [0.2, 11.0]]:
		check(not Session.validate_config(fixture({"tug": tug({"kick_spread": bad})})).is_empty(), "坏的 kick_spread 不收：" + str(bad))
	check(not Session.validate_config(fixture({"tug": tug({"kick_spread": [0.2, 1.8], "extra": 1.0})})).is_empty(), "带 kick_spread 时别的多余字段照样不收")
	# 装死醒来那一下（feint 的鱼）：同一颗种子同样大小；没有 kick_spread 时就是 feint_kick 本身，有了每次在范围里变
	var sizes := func(spread: Variant) -> Array:
		var over := {"jerk_size": [0.0, 0.0], "feint_kick": 0.2}
		if spread != null: over["kick_spread"] = spread
		var s = start(sig_config("feint", {"tug": tug(over)}))
		var out := []
		var last := -1
		for i in 3000:
			if s.snapshot().state == "TERMINAL": break
			s.advance(0.01, false, false)
			var ev: Dictionary = s.snapshot().get("tug", {}).get("event", {})
			if not ev.is_empty() and int(ev.id) != last:
				last = int(ev.id)
				if str(ev.kind) == "feint": out.append(snappedf(float(ev.size), 0.0001))
		return out
	var plain: Array = sizes.call(null)
	var spread_a: Array = sizes.call([0.2, 1.8])
	var spread_b: Array = sizes.call([0.2, 1.8])
	check(not plain.is_empty() and plain.all(func(x): return is_equal_approx(x, 0.1)), "没有 kick_spread：装死醒来的猛拽照旧（松手减半 0.1）：" + str(plain))
	check(spread_a == spread_b and not spread_a.is_empty(), "同一颗种子猛拽大小一样")
	check(spread_a.all(func(x): return x >= 0.02 - 0.0001 and x <= 0.18 + 0.0001) and spread_a != plain, "有 kick_spread：每次在 0.2～1.8 倍之间：" + str(spread_a))

func _signature_checks() -> void:
	check(Session.validate_config(fixture(sig_config("leap"))).is_empty(), "signature 配置合法")
	check(Session.validate_config(JSON.parse_string(JSON.stringify(fixture(sig_config("run"))))).is_empty(), "signature 配置 JSON 来回一遍照样合法")
	var no_tug := sig_config("leap")
	no_tug.erase("tug")
	for bad in [sig_config("jump"), sig_config("leap", {}, {"extra": 1.0}), sig_config("leap", {}, {"weed_edge": 1.0}), sig_config("leap", {}, {"leap_seconds": 0.0}), no_tug]:
		check(not Session.validate_config(fixture(bad)).is_empty(), "坏的 signature 配置不收")
	# 没有 signature 照 bite 4：快照里没有 signature 一项
	var plain = start({"tug": tug(), "precision": PRECISION3.duplicate(true)})
	plain.advance(1.0, true, false)
	check(not plain.snapshot().has("signature"), "没有招牌动作的配置照 bite 4（快照不带 signature）")
	# 跃出：先预兆（warning、omen），再跃出（拉着张力涨得比平时猛），落水有破绽，两键一起收一大截
	var s = start(fixture(sig_config("leap", {"start_depth": 0.6, "escape_speed": 0.0, "swim_speed": 0.0})))
	check(s.snapshot().signature.kind == "leap" and s.snapshot().signature.weeds is Array, "快照带招牌动作和水草")
	check(until(s, func(v): return v.signature.omen, 3.0), "第一轮 2 秒左右先出预兆")
	check(s.snapshot().phase == "warning" and s.snapshot().signature.active, "预兆是 warning 阶段、是招牌动作那一轮")
	var t0 := float(s.snapshot().tug.base)
	for i in 20: s.advance(0.01, true, false)
	var calm_rise := float(s.snapshot().tug.base) - t0
	check(until(s, func(v): return v.phase == "leap", 1.0), "预兆后跃出")
	s.advance(0.15, true, false)  # 拉力升满
	t0 = float(s.snapshot().tug.base)
	for i in 20: s.advance(0.01, true, false)
	check(float(s.snapshot().tug.base) - t0 > calm_rise * 1.8, "跃出时拉着张力涨得猛（%.3f 对 %.3f）" % [float(s.snapshot().tug.base) - t0, calm_rise])
	check(until(s, func(v): return v.phase == "opening", 1.0) and s.snapshot().signature.opening and s.snapshot().precision.window_open, "落水有破绽")
	s.advance(0.02)
	var d0 := float(s.snapshot().depth)
	s.advance(0.02, true, true)
	var ev: Dictionary = s.snapshot().precision.event
	check(ev.get("kind") == "success" and ev.get("opening", false) and d0 - float(s.snapshot().depth) > 0.08 * 1.9, "破绽时两键一起收一大截（平时的 2 倍）")
	# 长跑：鱼自己往远处跑，拉着也收不回来
	s = start(fixture(sig_config("run", {"start_depth": 0.5, "escape_speed": 0.0, "swim_speed": 0.0})))
	check(until(s, func(v): return v.phase == "run", 4.0), "长跑")
	var dr := float(s.snapshot().depth)
	var dir: int = s.snapshot().swim_direction
	for i in 50: s.advance(0.01, dir >= 0, dir < 0)
	check(float(s.snapshot().depth) > dr, "长跑时拉着也收不回来，鱼往远处跑")
	check(until(s, func(v): return v.phase == "opening", 2.0) and is_equal_approx(float(s.snapshot().precision.window_duration), 0.9), "跑完有破绽，窗口长 1.5 倍")
	# 打转：原地翻，不算往哪边游
	s = start(fixture(sig_config("spin", {"escape_speed": 0.0})))
	check(until(s, func(v): return v.phase == "spin", 4.0) and int(s.snapshot().swim_direction) == 0, "打转时不算往哪边游")
	# 装死：先不动，醒来猛冲，冲完有破绽
	s = start(fixture(sig_config("feint", {"escape_speed": 0.0})))
	check(until(s, func(v): return v.phase == "feint" and v.signature.action == "feint", 4.0), "装死")
	check(until(s, func(v): return v.phase == "opening", 3.0), "装死醒来猛冲完有破绽")
	# 钻窝：两边都有水草，预兆时掉头往水草游；进去就缠住（收不动、张力涨），往反方向拉够 0.6 秒解开
	s = start(fixture(sig_config("burrow", {"start_depth": 0.5, "escape_speed": 0.0, "start_x": 0.5})))
	check(s.snapshot().signature.weeds == [true, true], "钻窝的鱼两边都有水草")
	check(until(s, func(v): return v.signature.omen, 3.0) and int(s.snapshot().swim_direction) == 1, "钻窝预兆：往近的那边水草掉头")
	check(until(s, func(v): return int(v.signature.snag) != 0, 4.0), "游进水草缠住")
	var sd := float(s.snapshot().depth)
	var st := float(s.snapshot().tug.base)
	s.advance(0.3)
	check(is_equal_approx(float(s.snapshot().depth), sd) and float(s.snapshot().tug.base) >= st - 0.0001 and absf(float(s.snapshot().x)) < 1.0, "缠着时不远也不近、不会跑出画面")
	var side: int = s.snapshot().signature.snag
	check(until(s, func(v): return int(v.signature.snag) == 0, 1.2, side > 0, side < 0), "往反方向拉解开")
	check(str(s.snapshot().signature.event.get("kind", "")) == "unsnag" and int(s.snapshot().swim_direction) == -side, "解开后鱼往回窜")
	# 缠满 3 秒磨断线
	s = start(fixture(sig_config("burrow", {"start_depth": 0.5, "escape_speed": 0.0, "start_x": 0.7, "tension_gain": 0.0})))
	until(s, func(v): return int(v.signature.snag) != 0, 5.0)
	check(until(s, func(v): return false, 3.2) == false and s.snapshot().result.get("reason") == "line_broken", "缠满 3 秒磨断线")
	# bite 7（2026-11-15）：缠住时鱼趁机往回跑（snag_drift 每秒退多少，最远 0.95），解开后照常收；没有这一项照旧不动
	s = start(fixture(sig_config("burrow", {"start_depth": 0.5, "escape_speed": 0.0, "start_x": 0.5}, {"snag_drift": 0.1})))
	check(until(s, func(v): return int(v.signature.snag) != 0, 4.0), "bite 7：游进水草缠住")
	var d7 := float(s.snapshot().depth)
	s.advance(0.5)
	check(absf(float(s.snapshot().depth) - minf(0.95, d7 + 0.05)) < 0.002 and absf(float(s.snapshot().x)) < 1.0, "bite 7：缠着时每秒往回退 snag_drift（0.5 秒退 0.05），不跑出画面")
	s = start(fixture(sig_config("burrow", {"start_depth": 0.93, "escape_speed": 0.0, "start_x": 0.5, "tension_gain": 0.0}, {"snag_drift": 0.5})))
	until(s, func(v): return int(v.signature.snag) != 0, 4.0)
	s.advance(1.0)
	check(float(s.snapshot().depth) <= 0.95 + 0.0001 and str(s.snapshot().state) == "FIGHT", "bite 7：往回退最远到 0.95，缠住本身不让鱼跑掉")
	var bad := sig_config("burrow", {}, {"snag_drift": -0.1})
	check(not Session.validate_config(fixture(bad)).is_empty(), "snag_drift 不能是负的")
	# bite 9（2026-11-15 开场别冤死、钻窝也给破绽）：first_scale 让第一轮的猛拽变小；burrow_opening = 1 时钻窝打完是破绽；累了的空当最短可到 0.25 秒
	var kicks := []
	for fs in [1.0, 0.5]:
		var over: Dictionary = {} if fs == 1.0 else {"first_scale": fs}
		s = start(fixture(sig_config("leap", {"start_depth": 0.6, "escape_speed": 0.0, "swim_speed": 0.0}, over)))
		until(s, func(v): return str(v.get("tug", {}).get("event", {}).get("kind", "")) == "leap", 4.0, true, false)
		kicks.append(float(s.snapshot().tug.event.get("size", 0.0)))
	check(kicks[0] > 0.0 and absf(kicks[1] - kicks[0] * 0.5) < 0.0001, "bite 9：first_scale 0.5 时第一招的猛拽只有一半（%.3f 对 %.3f）" % [kicks[1], kicks[0]])
	s = start(fixture(sig_config("burrow", {"start_depth": 0.5, "escape_speed": 0.0, "start_x": -0.2}, {"burrow_opening": 1})))
	check(until(s, func(v): return v.phase in ["opening", "fatigue"], 8.0, false, true) and s.snapshot().phase == "opening", "bite 9：钻窝打完是破绽（opening）")
	for pair in [[{"first_scale": 0.0}, "first_scale 不能是 0"], [{"first_scale": 1.5}, "first_scale 不能大于 1"], [{"burrow_opening": 0.5}, "burrow_opening 只能是 0 或 1"]]:
		check(not Session.validate_config(fixture(sig_config("burrow", {}, pair[0]))).is_empty(), pair[1])
	var short_cfg := fixture(sig_config("leap", {}))
	short_cfg.precision.fatigue_seconds = 0.25
	check(Session.validate_config(short_cfg).is_empty(), "累了的空当 0.25 秒引擎收")
	short_cfg.precision.fatigue_seconds = 0.2
	check(not Session.validate_config(short_cfg).is_empty(), "累了的空当短于 0.25 秒不收")
	# 别的鱼：水草有没有、在哪边按种子定，同一颗种子一样
	var seen := {}
	for seed_i in 40:
		var e = Session.new()
		e.configure(fixture(sig_config("leap")), seed_i, "w")
		seen[str(e.snapshot().signature.weeds)] = true
	check(seen.has("[false, false]") and seen.has("[true, false]") and seen.has("[false, true]") and not seen.has("[true, true]"), "别的鱼一边有水草或没有：" + str(seen.keys()))
	# 同一颗种子切多少段推进都一样
	var a = start(fixture(sig_config("burrow", {"start_x": 0.5})))
	var b = start(fixture(sig_config("burrow", {"start_x": 0.5})))
	a.advance(6.0, true, false)
	for i in 1200: b.advance(0.005, true, false)
	check(a.snapshot() == b.snapshot(), "招牌动作和水草：切多少段推进结果都一样")

func _tug_checks() -> void:
	check(Session.validate_config(fixture({"tug": tug()})).is_empty(), "tug 配置合法")
	check(Session.validate_config(JSON.parse_string(JSON.stringify(fixture({"tug": tug()})))).is_empty(), "tug 配置 JSON 来回一遍照样合法")
	var short := tug()
	short.erase("power")
	for bad in [tug({"rise": 0.0}), short, tug({"jerk_gap": [0.9, 0.4]}), tug({"power": 1.0}), tug({"overload_seconds": NAN}), tug({"extra": 1.0})]:
		check(not Session.validate_config(fixture({"tug": bad})).is_empty(), "坏的 tug 配置不收：%s" % str(bad).left(60))
	# 拉力有起落：按住第一步只拉一点，0.15 秒升满；松开慢慢卸，0.2 秒卸完
	var s = start({"tug": tug(), "swim_speed": 0.0})
	s.advance(0.01, true, false)
	check(absf(float(s.snapshot().tug.pull) - 0.01 / 0.15) < 0.001, "按住第一步只拉一点")
	s.advance(0.15, true, false)
	check(is_equal_approx(float(s.snapshot().tug.pull), 1.0), "0.15 秒升满")
	s.advance(0.1)
	check(float(s.snapshot().tug.pull) > 0.0 and float(s.snapshot().tug.pull) < 1.0, "松开慢慢卸")
	s.advance(0.15)
	check(float(s.snapshot().tug.pull) == 0.0, "0.2 秒卸完")
	# 鱼一下一下地拽：拉着 5 秒拽了好几下，每下张力猛跳一截；张力报的是底子加拽
	s = start({"tug": tug(), "start_depth": 0.9, "escape_speed": 0.0, "tension_gain": 0.01})
	var jerks := 0
	var last_id := 0
	var jumped := false
	var sum_ok := true
	for i in 500:
		var t0 := float(s.snapshot().tension)
		correct_step(s)
		var snap: Dictionary = s.snapshot()
		if snap.state != "FIGHT": break
		if absf(float(snap.tension) - minf(1.0, float(snap.tug.base) + float(snap.tug.jerk))) > 0.000001: sum_ok = false
		if int(snap.tug.event.get("id", 0)) != last_id:
			last_id = int(snap.tug.event.id)
			jerks += 1
			if float(snap.tension) - t0 > 0.015: jumped = true
	check(jerks >= 5 and jerks <= 13, "拉着 5 秒鱼拽了 %d 下（每 0.4～0.9 秒一下）" % jerks)
	check(jumped and sum_ok, "拽一下张力猛跳一截；张力 = 底子 + 拽")
	# 技能那一下：急冲型提示过后冲刺，张力猛跳 0.12
	s = start({"tug": tug(), "style": "rush", "tension_gain": 0.0})
	var surge := {}
	for i in 40:
		correct_step(s)
		if str(s.snapshot().tug.event.get("kind", "")) == "surge": surge = s.snapshot().tug.event
	check(not surge.is_empty() and is_equal_approx(float(surge.size), 0.12), "冲刺那一下张力猛跳 0.12（%s）" % str(surge))
	# 过载缓冲：顶到满格不立刻断，顶着时鱼往远处退，连续 0.25 秒才断
	s = start({"tug": tug({"jerk_size": [0.0, 0.0]}), "start_tension": 0.95, "tension_gain": 5.0, "reel_speed": 0.0, "escape_speed": 0.0, "swim_speed": 0.0})
	var first := -1.0
	var depth_at := 0.0
	var backed := false
	var steps := 0
	while s.snapshot().state == "FIGHT" and steps < 200:
		s.advance(0.01, true, false)
		steps += 1
		var snap: Dictionary = s.snapshot()
		if first < 0.0 and float(snap.tension) >= 1.0 and snap.state == "FIGHT":
			first = steps * 0.01
			depth_at = float(snap.depth)
		elif first >= 0.0 and snap.state == "FIGHT" and float(snap.depth) > depth_at + 0.004: backed = true
	var broke: Dictionary = s.snapshot().result
	check(first > 0.0 and str(broke.get("reason", "")) == "line_broken" and steps * 0.01 - first >= 0.24, "顶到满格 %.2f 秒才断（顶上是第 %.2f 秒，断在第 %.2f 秒）" % [steps * 0.01 - first, first, steps * 0.01])
	check(backed, "顶着的时候鱼往远处退")
	# 完美看 0.15 秒平滑后的最高张力：一下拽的尖峰（瞬时过七成）不算
	s = start({"tug": tug({"jerk_gap": [0.4, 0.4], "jerk_size": [0.15, 0.15]}), "start_depth": 0.05, "start_tension": 0.6, "tension_gain": 0.0, "swim_speed": 0.0})
	var spike := 0.0
	for i in 200:
		if s.snapshot().state != "FIGHT": break
		correct_step(s)
		spike = maxf(spike, float(s.snapshot().tension))
	var won: Dictionary = s.snapshot().result
	check(bool(won.get("caught", false)) and spike > 0.7 and float(won.get("peak_danger", 1.0)) <= 0.7 and bool(won.get("perfect", false)), "瞬时尖峰过七成（%.3f）但平滑后没过（记 %.3f）：照样完美" % [spike, float(won.get("peak_danger", 1.0))])
	# 同一颗种子固定；一次推进 3 秒和 0.005 秒一段段推进完全一样
	var a = start({"tug": tug(), "style": "rush"})
	var b = start({"tug": tug(), "style": "rush"})
	a.advance(3.0, true, false)
	for i in 600: b.advance(0.005, true, false)
	check(a.snapshot() == b.snapshot(), "拽的节奏按种子定，切多少段推进都一样")
	# 拽用另一串随机数：同一颗种子鱼往哪边游和没有 tug 时一样
	var plain = start({"style": "rush"})
	var tugged = start({"tug": tug(), "style": "rush"})
	var same := true
	for i in 600:
		plain.advance(0.01)
		tugged.advance(0.01)
		if plain.snapshot().swim_direction != tugged.snapshot().swim_direction: same = false
	check(same, "鱼往哪边游和没有 tug 时一样")

func _initialize() -> void:
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(fixture()))
	check(Session.validate_config(parsed).is_empty(), "JSON numeric roundtrip accepted")
	var json_session = Session.new()
	check(json_session.configure(parsed, 42, "json").is_empty(), "JSON config normalized")
	check(not Session.validate_config(fixture({"tease_count": 1.5})).is_empty(), "fractional tease count rejected")
	check(not Session.validate_config(fixture({"tease_count": INF})).is_empty(), "infinite tease count rejected")
	var invalid := fixture({"hook_window": -1.0})
	check(not Session.validate_config(invalid).is_empty(), "negative config rejected")
	check(not Session.validate_config(fixture({"swim_speed": NAN})).is_empty(), "NaN config rejected")
	check(not Session.validate_config(fixture({"style": "invented"})).is_empty(), "unknown behavior rejected")
	check(not Session.validate_config({}).is_empty(), "missing values rejected")
	var s = start({}, false)
	s.pull_hook()
	check(s.snapshot().result.reason == "early_pull", "early wait pull")
	s = start({}, false)
	s.advance(0.02)
	check(s.snapshot().state == "TEASE", "visible tease")
	s.pull_hook()
	check(s.snapshot().result.reason == "early_pull", "early tease pull")
	s = start({}, false)
	s.advance(0.14)
	check(s.snapshot().result.reason == "missed_bite", "hook deadline expires")
	check(not s.pull_hook(), "late hook rejected")
	s = start()
	var before: Dictionary = s.snapshot()
	var direction: int = before.swim_direction
	s.advance(0.1, direction < 0, direction > 0)
	check(s.snapshot().depth > before.depth, "wrong side cannot reel")
	check(s.snapshot().tension > before.tension, "wrong pull costs tension")
	s = start()
	before = s.snapshot()
	s.advance(0.1, true, true)
	check(s.snapshot().tension < before.tension and s.snapshot().depth > before.depth, "both buttons release")
	var free = start()
	free.advance(0.1)
	check(free.snapshot() == s.snapshot(), "both and no buttons identical")
	s = start({"style": "cunning"})
	check(s.snapshot().teases == 3 and s.snapshot().phase == "pause", "cunning extra teases and pause")
	before = s.snapshot()
	s.advance(0.1, false, true)
	check(is_equal_approx(s.snapshot().depth, before.depth - 0.005), "paused fish either button lightly reels")
	var pause_left = start({"style": "cunning"})
	pause_left.advance(0.1, true, false)
	check(pause_left.snapshot() == s.snapshot(), "paused left and right equivalent")
	s = start({"style": "rush"})
	check(s.snapshot().warning, "rush telegraph before surge")
	s.advance(0.2)
	check(s.snapshot().phase == "surge", "rush enters surge after warning")
	s = start({"tension_gain": 10.0})
	correct_step(s, 0.1)
	check(s.snapshot().result.reason == "line_broken", "full red breaks line")
	# Probe direction is seed-dependent and independent of start position.
	s = start()
	direction = s.snapshot().swim_direction
	s = start({"start_x": direction * 0.999, "swim_speed": 0.2})
	s.advance(0.01)
	check(s.snapshot().result.reason == "escaped", "crossing side boundary escapes without bounce")
	s = start({"start_x": direction * 0.999, "swim_speed": 0.2, "control_speed": 0.4})
	correct_step(s, 0.01)
	check(s.snapshot().state == "FIGHT" and absf(s.snapshot().x) < 0.999, "correct counter-pull recovers from edge")
	s = start({"start_depth": 0.999, "escape_speed": 0.2})
	s.advance(0.01)
	check(s.snapshot().result.reason == "escaped", "far water boundary escapes")
	s = start({"swim_speed": 0.0, "escape_speed": 0.0})
	s.advance(60.0)
	check(s.snapshot().state == "FIGHT" and s.snapshot().tension == 0.0, "no obsolete slack timeout or zero-tension failure")
	s = start({"start_depth": 0.02, "tension_gain": 0.0})
	var emissions := [0]
	s.finished.connect(func(_r): emissions[0] += 1)
	check(s.claim_result().is_empty(), "cannot claim running session")
	for i in range(30):
		correct_step(s)
	var reward: Dictionary = s.claim_result()
	check(reward.caught and reward.perfect and reward.treasure, "catch perfect and safe treasure")
	reward.reason = "tampered"
	check(s.snapshot().result.reason == "caught", "result copy isolation")
	s.cancel()
	s.pull_hook()
	s.advance(10.0)
	check(s.claim_result().is_empty() and emissions[0] == 1, "terminal emitted and claimed once")
	check(not s.configure(fixture(), 42, "again").is_empty(), "single-use prevents reset and duplicate claim")
	for tension in [0.7, 0.7001]:
		s = start({"start_depth": 0.001, "start_tension": tension, "tension_gain": 0.0})
		correct_step(s, 0.02)
		check(s.snapshot().result.perfect == (tension <= 0.7), "perfect exact 70 percent boundary")
	s = start({"start_depth": 0.001, "start_tension": 0.8, "tension_gain": 0.0})
	correct_step(s, 0.02)
	check(not s.snapshot().result.treasure, "unsafe pull cannot secure treasure")
	s = start()
	s.cancel()
	check(s.claim_result().reason == "cancelled" and s.claim_result().is_empty(), "cancel terminal without duplicate receipt")
	var a = start({"style": "cunning", "swim_speed": 0.01})
	var b = start({"style": "cunning", "swim_speed": 0.01})
	a.advance(5.0)
	for i in range(1000):
		b.advance(0.005)
	check(a.snapshot() == b.snapshot(), "fixed-step partition invariance including RNG behavior transitions")
	before = b.snapshot()
	check(not b.advance(INF) and not b.advance(-1.0) and not b.advance(61.0) and before == b.snapshot(), "invalid delta rejected without mutation")
	_tug_checks()
	_signature_checks()
	_kick_spread_checks()
	print("FISHING SESSION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
