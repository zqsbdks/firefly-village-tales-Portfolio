extends SceneTree
## 钓鱼难度模拟（2026-11-15，见 docs/gameplay/钓鱼手感方案.md 第十节）。
## 用真引擎 core/fishing_session.gd 和抛竿时一样拼出来的引擎配置（竹竿、没吃料理、没装钓具、不带宝箱），
## 三档水平的自动玩家（新手、一般、熟练）和整年试玩器的拉法（tools/qa/year_bot/fish_hands.gd），
## 各星级照游戏里这一星级的鱼的性格轮流，各钓 N 竿，比较 bite 3 和 bite 4：
## 钓上率、断线率、跑掉率、钓上的平均用时、完美率、见红（张力过八成五）比例、每竿松手次数、每竿被拽次数。
## 同一竿的种子在各版本、各档之间都一样（配对比较，差别只来自版本）。
##
## 用法（表格打印到控制台，--out 给了就另存 JSON）：
##   Godot_console --headless --path . -s res://tools/qa/fishing_sim/fishing_sim.gd -- --n 300 --out .test_runs/fishing_sim/r.json
##   可选：--bites 5,6（默认，2026-11-15 难度分层起比 bite 5 和 bite 6）  --skills novice,average,skilled,perfect,bot,bot_old  --stars 1,2,3,4,5
##        --stages start,mid,late（玩家阶段，见 STAGES）  --late_tackle <钓具编号|none>
##        --tug '{"gain_scale":0.8}'（覆盖最新版的拉扯数值，调数值时用；不写就是 game_fishing.gd 现在的）
##        --fish '{"kick":[[0,0.6],[110,13]],"kick_spread":[0.2,1.8]}'、--growth '{"skill":{"window":0.03}}'（覆盖 bite 6 的难度换算表、成长表）
## 2026-11-15 难度分层起：五星鱼（都是传说鱼）按难度值分两组（组 5 不到 100、组 6 是 100 以上），每条鱼按物品表的难度值换算，
## 玩家阶段的竿、钓具、料理、技能走 Fishing.apply_player（和抛竿准备同一段代码）；结果另按鱼记 by_fish。

const Fishing = preload("res://runtime/game_fishing.gd")
const FishEngine = preload("res://core/fishing_session.gd")
const Hands = preload("res://tools/qa/year_bot/fish_hands.gd")
const STEP := 0.01

## 三档水平（暂定，按一般人的反应和读条习惯估的）：
## react 看到变化到手上动作的延迟；release/resume 张力到多少松手、降到多少再拉（release 每次随机 ±jitter）；
## guard 鱼冲刺、下潜前的预警时张力过这个先松手（2 = 不管）；anticipate 看鱼转身的预兆提前换手；
## burst 鱼累了的空当按双键收一截的机会；wrong 鱼换方向后拉反的机会、拉反多久。
## bite 5 的招牌动作（2026-11-15）：respond 看到跃出、长跑、打转（或预兆，anticipate 的人看预兆）就松手等它做完的机会；
## 不松的照样拉着（张力涨得猛）。破绽 opening 和累了一样按 burst 的机会双键收。
const PROFILES := {
	"novice": {"name": "新手", "react": 0.40, "release": 0.92, "resume": 0.60, "jitter": 0.05, "guard": 2.0, "anticipate": false, "burst": 0.25, "wrong": 0.10, "wrong_time": 0.35, "respond": 0.35},
	"average": {"name": "一般", "react": 0.28, "release": 0.82, "resume": 0.55, "jitter": 0.04, "guard": 0.75, "anticipate": false, "burst": 0.60, "wrong": 0.04, "wrong_time": 0.25, "respond": 0.70},
	"skilled": {"name": "熟练", "react": 0.18, "release": 0.74, "resume": 0.50, "jitter": 0.03, "guard": 0.60, "anticipate": true, "burst": 0.95, "wrong": 0.0, "wrong_time": 0.0, "respond": 0.95},
	"perfect": {"name": "熟练求完美", "react": 0.18, "release": 0.64, "resume": 0.45, "jitter": 0.02, "guard": 0.50, "anticipate": true, "burst": 0.95, "wrong": 0.0, "wrong_time": 0.0, "respond": 0.98},
	"bot": {"name": "试玩器"},  ## 2026-11-15 bite 9 起是 fish_hands.gd 的 ideal_keys（普通玩家的路数、零反应、不出错）
	"bot_v8": {"name": "试玩器（bite 8 以前的拉法）"},
	"casual": {"name": "普通玩家"},
	"sharp": {"name": "熟练玩家"},
	"calm": {"name": "沉得住气"},  ## 2026-11-15 bite 8：普通玩家的反应，但张力底子到 0.45（合起来 0.7）就松、降到 0.3 再拉  ## 2026-11-15 bite 8：同普通玩家的路数，反应 0.15～0.2 秒、一成破绽没抓、不拉反（对照“手上功夫有没有用”）  ## 2026-11-15 录像用的“普通玩家”拉法（fish_hands.gd 的 casual_keys：反应晚 0.3～0.4 秒、一成拉反、三成破绽没抓）
	"bot_old": {"name": "试玩器旧拉法"},
}

## 玩家阶段（2026-11-15 钓鱼难度分层，用户定的三档）：钓鱼等级、竿（物品编号）、浮漂钓具（物品编号，空是没装）、料理的张力减幅。
## 后期的钓具用 --late_tackle 换（默认倒刺鱼钩：和鹿角钩、铅坠比过，对拉扯最有用）。
const STAGES := {
	"start": {"name": "开局", "level": 0, "rod": "rod", "tackle": "", "food": 0.0},
	"mid": {"name": "中期", "level": 5, "rod": "tool_06_3", "tackle": "tackle_bamboo_float", "food": 0.0},
	"late": {"name": "后期", "level": 10, "rod": "tool_06_4", "tackle": "farm_04_1", "food": 0.3},
}

var _profiles_cache := {}
var _trace := false  ## --trace：逐竿打印结果（查数值用）
var _fish_override := {}  ## --fish 覆盖 bite 6 的难度换算表（调数值时用）
var _growth_override := {}  ## --growth 覆盖 bite 6 的成长表
var _stages := {}

func _init() -> void:
	var args := _args()
	var n := int(args.get("n", "300"))
	_trace = args.has("trace")
	var bites: Array = Array(str(args.get("bites", "7,8")).split(",")).map(func(x): return int(x))
	var skills: Array = Array(str(args.get("skills", "novice,average,skilled,bot")).split(","))
	var stars_list: Array = Array(str(args.get("stars", "1,2,3,4,5")).split(",")).map(func(x): return int(x))
	var stages: Array = Array(str(args.get("stages", "start,mid,late")).split(","))
	_stages = STAGES.duplicate(true)
	if args.has("late_tackle"): _stages.late.tackle = "" if str(args.late_tackle) == "none" else str(args.late_tackle)
	for key in ["fish", "growth"]:
		if args.has(key):
			var parsed3: Variant = JSON.parse_string(str(args[key]))
			if parsed3 is Dictionary:
				if key == "fish": _fish_override = parsed3
				else: _growth_override = parsed3
	_apply_overrides()
	var tug_override: Dictionary = {}
	if args.has("tug"):
		var parsed: Variant = JSON.parse_string(str(args.tug))
		if parsed is Dictionary: tug_override = parsed
	# --sig 覆盖 bite 5 的招牌动作数值（调数值时用；reel1 是一星鱼收线速度）
	var sig_override: Dictionary = {}
	if args.has("sig"):
		var parsed2: Variant = JSON.parse_string(str(args.sig))
		if parsed2 is Dictionary: sig_override = parsed2
	var styles := _styles_by_star()
	# --grid leap,burrow,run,spin,feint --grid_d 60,80,95,105,110（2026-11-15 bite 8 校准用）：不按游戏里的鱼，
	# 每个“招牌动作×难度值”一格（星级按难度值取：90 以上五星、72 以上四星、50 以上三星、35 以上二星），性格三种轮流
	if args.has("grid"):
		var sigs: Array = Array(str(args.grid).split(","))
		var ds: Array = Array(str(args.get("grid_d", "60,80,95,105,110")).split(",")).map(func(x): return float(x))
		var grid_rows := []
		for stage in stages:
			for skill in skills:
				var line := "%s %s｜" % [_stages[stage].name, PROFILES[skill].name]
				for sg in sigs:
					line += " %s" % sg
					for d in ds:
						var st := 5 if d >= 90.0 else (4 if d >= 72.0 else (3 if d >= 50.0 else (2 if d >= 35.0 else 1)))
						var picks := [["rush", sg, d, "%s_%d" % [sg, d]], ["cunning", sg, d, "%s_%d" % [sg, d]], ["endurance", sg, d, "%s_%d" % [sg, d]]]
						var row := _run_cell(bites[-1], str(skill), st, n, str(stage), tug_override, picks, sig_override)
						row.grid = [sg, d]
						grid_rows.append(row)
						line += " %d:%d/%d" % [d, int(round(100.0 * row.caught / n)), int(round(100.0 * row.line_broken / n))]
				print(line)
		if args.has("out"):
			var gf := FileAccess.open(str(args.out), FileAccess.WRITE)
			gf.store_string(JSON.stringify({"rows": grid_rows}, "	"))
			gf.close()
		quit(0)
		return
	var out := {"n": n, "stages": _stages, "tug_override": tug_override, "fish_override": _fish_override, "growth_override": _growth_override, "styles": styles, "rows": []}
	print("各组的鱼（[性格, 招牌动作, 难度, 编号]，按种数轮流）：", JSON.stringify(styles))
	if not tug_override.is_empty(): print("拉扯数值覆盖：", JSON.stringify(tug_override))
	# 组：1～4 是星级；五星（都是传说鱼）按难度分两组：5 = 难度不到 100，6 = 难度 100 以上
	var groups := []
	for stars in stars_list:
		if int(stars) == 5:
			groups.append(5)
			groups.append(6)
		else: groups.append(int(stars))
	for stage in stages:
		for group in groups:
			if styles[group].is_empty(): continue
			for skill in skills:
				var line := []
				for bite in bites:
					var row := _run_cell(bite, str(skill), group, n, str(stage), tug_override, styles[group], sig_override)
					out.rows.append(row)
					line.append(_fmt(row))
				print("%s 组%d %s｜%s" % [_stages[stage].name, group, PROFILES[skill].name, "｜".join(line)])
	if args.has("out"):
		var path := str(args.out)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "\t"))
		f.close()
		print("写好 ", path)
	quit(0)

func _args() -> Dictionary:
	var out := {}
	var raw := OS.get_cmdline_user_args()
	var i := 0
	while i < raw.size():
		var a := str(raw[i])
		if a.begins_with("--"):
			var key := a.substr(2)
			if i + 1 < raw.size() and not str(raw[i + 1]).begins_with("--"):
				out[key] = str(raw[i + 1])
				i += 1
			else:
				out[key] = "1"
		i += 1
	return out

## 每组在游戏里有哪些鱼：[性格, 招牌动作, 难度值, 编号]（一种鱼算一次；bite 5 起按招牌动作，bite 6 起按难度值）。
## 组 1～4 是星级，五星按难度分：5 = 不到 100，6 = 100 以上。
func _styles_by_star() -> Dictionary:
	var eco: Dictionary = Fishing.ecology()
	var out := {1: [], 2: [], 3: [], 4: [], 5: [], 6: []}
	for id in Fishing.MAP_IDS:
		var sp: Dictionary = eco.species[id]
		var stars := int(sp.difficulty_stars)
		var d := Fishing.difficulty_of(str(id), stars)
		var group := 6 if stars == 5 and d >= 100.0 else stars
		out[group].append([str(sp.engine_style), Fishing.signature_of(str(id)), d, str(id)])
	return out

## bite 6 的换算表覆盖（--fish、--growth），直接改 Fishing.BITE6（只在这个进程里）。
## bite 8 起改的是 bite8 那一节（table6 拿它盖 bite6），只影响 bite 8；omen_seconds、omen_min 写在 --fish 里也认（改的是 bite8 的预兆秒数）。
func _apply_overrides() -> void:
	var t: Dictionary = Fishing.BITE9 if not Fishing.BITE9.is_empty() else (Fishing.BITE8 if not Fishing.BITE8.is_empty() else Fishing.BITE6)
	if not t.has("fish"): t.fish = {}
	if not t.has("growth"): t.growth = {}
	for k in _fish_override:
		if k == "kick_spread": t.kick_spread = _fish_override[k]
		elif t != Fishing.BITE6 and k in ["omen_seconds_abs", "omen_min", "vigor", "sig_offset", "window_min", "signature", "burst_scale"]: t[k.trim_suffix("_abs")] = _fish_override[k]
		else: t.fish[k] = _fish_override[k]
	for part in _growth_override:
		if not t.growth.has(part): t.growth[part] = {}
		for k in _growth_override[part]: t.growth[part][k] = _growth_override[part][k]

## 和 Fishing.prepare_context 拼法一样（bite 3 起：从远处 0.8 开始、开头 1.5 秒不逃；bite 4 起带拉扯数值；bite 6 起按难度值和玩家阶段换算）。
## 玩家阶段的竿、钓具、料理、技能用 Fishing.apply_player（和抛竿准备同一段代码）。
func cast_config(stars: int, style: String, bite: int, stage: String, tug_override: Dictionary, sig: String = "", sig_override: Dictionary = {}, difficulty: float = 0.0, vigor_roll: float = 0.5) -> Dictionary:
	if not _profiles_cache.has(style):
		_profiles_cache[style] = Fishing.configuration(3).profiles[style].engine_config.duplicate(true)
	var cfg: Dictionary = _profiles_cache[style].duplicate(true)
	cfg.precision = Fishing.precision_profile(stars, style)
	cfg.reel_speed = Fishing.reel_for(stars, bite)
	if bite >= 5 and sig_override.has("reel1") and stars == 1: cfg.reel_speed = float(sig_override.reel1)
	cfg.start_depth = Fishing.BITE3_START_DEPTH
	cfg.escape_grace = Fishing.BITE3_ESCAPE_GRACE
	cfg.treasure_decay = Fishing.BITE3_TREASURE_DECAY
	if bite >= 4:
		cfg.tug = Fishing.tug_for(bite)
		if bite == Fishing.BITE_VERSION:
			for k in tug_override: cfg.tug[k] = tug_override[k]
	var s := Fishing.signature_for(bite, sig)
	if not s.is_empty():
		for k in sig_override:
			if s.has(k): s[k] = sig_override[k]
		cfg.signature = s
	var st: Dictionary = _stages[stage]
	var rod_spec: Dictionary = Fishing.rods().get(str(st.rod), {}) if str(st.rod) != Fishing.plain_rod() else {}
	var rod_level := int(Fishing.rods()[str(st.rod)].level)
	var tackle_spec: Dictionary = Fishing.tackles().get(str(st.tackle), {})
	Fishing.tune_bite6(cfg, bite, difficulty, int(st.level), rod_level, float(st.food), vigor_roll)
	Fishing.apply_player(cfg, bite, float(st.food), rod_level, rod_level > 0, int(st.level), false, rod_spec, tackle_spec)
	return cfg

func _run_cell(bite: int, skill: String, stars: int, n: int, stage: String, tug_override: Dictionary, styles: Array, sig_override: Dictionary = {}) -> Dictionary:
	var row := {"bite": bite, "skill": skill, "stars": stars, "stage": stage, "n": n, "caught": 0, "line_broken": 0, "escaped": 0, "other": 0,
		"caught_seconds": 0.0, "all_seconds": 0.0, "perfect": 0, "red": 0, "releases": 0, "jerks": 0, "bursts": 0, "misses": 0, "swing": 0.0, "snags": 0, "by_fish": {}}
	for i in n:
		var pick: Array = styles[i % styles.size()]
		# 这一竿鱼的劲头（bite 8 起）：和游戏里一样是 0～1 的均匀随机，按竿号派生（各版本、各档配对）
		var vigor := float(("sim|vigor|%d|%d" % [stars, i]).sha256_text().substr(0, 8).hex_to_int()) / 4294967296.0
		var cfg := cast_config(mini(stars, 5), str(pick[0]), bite, stage, tug_override, str(pick[1]), sig_override, float(pick[2]), vigor)
		var seed := ("sim|%d|%d" % [stars, i]).hash()
		var r := run_cast(cfg, seed, skill, ("hands|%d|%d|%s" % [stars, i, skill]).hash())
		var reason := str(r.reason)
		if _trace: print("trace ", stars, " ", skill, " ", pick, " ", reason, " ", snappedf(float(r.seconds), 0.1), " snags=", r.get("snags", 0), " t_end=", snappedf(float(r.get("t_end", 0)), 0.01), " phase_end=", r.get("phase_end", ""))
		if row.has(reason) and reason != "other": row[reason] += 1
		else: row.other += 1
		row.all_seconds += float(r.seconds)
		if reason == "caught":
			row.caught_seconds += float(r.seconds)
			if r.perfect: row.perfect += 1
		if r.red: row.red += 1
		row.releases += int(r.releases)
		row.jerks += int(r.jerks)
		row.bursts += int(r.bursts)
		row.misses += int(r.misses)
		row.swing += float(r.swing)
		row.snags += int(r.get("snags", 0))
		# 按招牌动作分开记：[竿数, 钓上, 断线, 跑掉, 钓上用时合计]
		var sk := str(pick[1]) if bite >= 5 else "-"
		if not row.has("by_sig"): row.by_sig = {}
		if not row.by_sig.has(sk): row.by_sig[sk] = [0, 0, 0, 0, 0.0]
		var b: Array = row.by_sig[sk]
		b[0] += 1
		if reason == "caught":
			b[1] += 1
			b[4] += float(r.seconds)
		elif reason == "line_broken": b[2] += 1
		elif reason == "escaped": b[3] += 1
		# 按鱼分开记：[竿数, 钓上, 断线]
		var fid := str(pick[3])
		if not row.by_fish.has(fid): row.by_fish[fid] = [0, 0, 0]
		row.by_fish[fid][0] += 1
		if reason == "caught": row.by_fish[fid][1] += 1
		elif reason == "line_broken": row.by_fish[fid][2] += 1
	return row

func _fmt(row: Dictionary) -> String:
	var n := float(row.n)
	var c := maxf(1.0, float(row.caught))
	return "b%d 钓上%5.1f%% 断%5.1f%% 跑%5.1f%% 其他%4.1f%% 用时%5.1fs 完美%5.1f%% 见红%5.1f%% 松手%4.1f 拽%5.1f 起伏%4.2f" % [row.bite,
		100.0 * row.caught / n, 100.0 * row.line_broken / n, 100.0 * row.escaped / n, 100.0 * row.other / n, row.caught_seconds / c,
		100.0 * row.perfect / c, 100.0 * row.red / n, row.releases / n, row.jerks / n, row.swing / n]

## 钓一竿：等到咬钩马上提竿，之后每 0.01 秒按这一档的手法拉。
func run_cast(cfg: Dictionary, seed: int, skill: String, hand_seed: int) -> Dictionary:
	var e = FishEngine.new()
	var errors: PackedStringArray = e.configure(cfg, seed, "sim:%d" % seed)
	if not errors.is_empty():
		push_error("引擎配置不对：%s" % ", ".join(errors))
		return {"reason": "bad_config", "seconds": 0.0, "perfect": false, "red": false, "releases": 0, "jerks": 0, "bursts": 0, "misses": 0, "swing": 0.0}
	var guard := 0
	while str(e.snapshot().state) != "BITE" and guard < 6000:
		e.advance(STEP)
		guard += 1
	e.pull_hook()
	var rng := RandomNumberGenerator.new()
	rng.seed = hand_seed
	var red := false
	var releases := 0
	var bursts := 0
	var misses := 0
	var last_event := -1
	var swing := 0.0
	var last_t := -1.0
	if skill in ["bot", "bot_old", "bot_v8", "casual", "sharp", "calm"]:
		var hands := {}
		if skill == "sharp": hands = {"react": [0.15, 0.2], "miss": 0.1, "wrong_p": 0.0}
		elif skill == "calm": hands = {"tight": [0.45, 0.7], "ease": 0.3}
		for tick in 9000:
			var snap: Dictionary = e.snapshot()
			if str(snap.state) == "TERMINAL": break
			if float(snap.tension) >= 0.85: red = true
			if last_t >= 0.0: swing += absf(float(snap.tension) - last_t)
			last_t = float(snap.tension)
			var keys: Array = Hands.old_keys(snap, rng) if skill == "bot_old" else (Hands.casual_keys(snap, hands, rng) if skill in ["casual", "sharp", "calm"] else (Hands.ideal_keys(snap, hands, rng) if skill == "bot" else Hands.keys_v8(snap, hands, rng)))
			e.advance(STEP, keys[0], keys[1])
			var ev: Dictionary = e.snapshot().get("precision", {}).get("event", {})
			if int(ev.get("id", 0)) != last_event and not ev.is_empty():
				last_event = int(ev.id)
				if str(ev.kind) == "success": bursts += 1
				else: misses += 1
		releases = int(hands.get("releases", 0))
	else:
		var prof: Dictionary = PROFILES[skill]
		var delay := int(round(float(prof.react) / STEP))
		var hist: Array = []
		var last_dir := 0
		var wrong_left := 0.0
		var releasing := false
		var threshold: float = float(prof.release) + rng.randf_range(-float(prof.jitter), float(prof.jitter))
		var tried_window := -1
		var sig_window := -2
		var sig_wait := false
		var burst_stage := 0
		var burst_left := 0.0
		for tick in 9000:
			var snap: Dictionary = e.snapshot()
			if str(snap.state) == "TERMINAL": break
			var t_now := float(snap.tension)
			if t_now >= 0.85: red = true
			if last_t >= 0.0: swing += absf(t_now - last_t)
			last_t = t_now
			var tug: Dictionary = snap.get("tug", {})
			var pr: Dictionary = snap.get("precision", {})
			var sg: Dictionary = snap.get("signature", {})
			var big_move := str(sg.get("kind", "")) in ["leap", "run", "spin"]
			hist.append([int(snap.swim_direction), str(snap.phase), t_now, float(tug.get("overload", 0.0)), bool(pr.get("window_used", false)), int(pr.get("next_direction", snap.swim_direction)), int(pr.get("window_id", -1)),
				big_move and str(sg.get("action", "")) in ["leap", "run", "spin"], big_move and bool(sg.get("omen", false))])
			if hist.size() > delay + 1: hist.pop_front()
			var seen: Array = hist[0]
			var dir: int = seen[0]
			var phase: String = seen[1]
			var t: float = seen[2]
			if prof.anticipate and phase == "turning": dir = seen[5]
			if dir != 0 and dir != last_dir:
				if last_dir != 0 and rng.randf() < float(prof.wrong): wrong_left = float(prof.wrong_time)
				last_dir = dir
			var side := 0
			if last_dir != 0: side = 1 if last_dir > 0 else -1
			if wrong_left > 0.0:
				side = -side
				wrong_left -= STEP
			var guard_now: bool = phase == "warning" and t >= float(prof.guard)
			if not releasing and (t >= threshold or float(seen[3]) > 0.0 or guard_now):
				releasing = true
				releases += 1
			elif releasing and t <= float(prof.resume) and not guard_now and float(seen[3]) <= 0.0:
				releasing = false
				threshold = float(prof.release) + rng.randf_range(-float(prof.jitter), float(prof.jitter))
			var wid: int = seen[6]
			# 招牌动作（bite 5）：这一轮要不要松手等它做完，看到动作（会看预兆的看到预兆）时定一次
			var sig_cue: bool = seen[7] or (prof.anticipate and seen[8])
			if sig_cue and wid != sig_window:
				sig_window = wid
				sig_wait = rng.randf() < float(prof.respond)
			var sig_hold: bool = sig_cue and sig_wait
			if (phase == "fatigue" or phase == "opening") and not seen[4] and wid != tried_window and burst_stage == 0:
				tried_window = wid
				if rng.randf() < float(prof.burst):
					burst_stage = 1
					burst_left = 0.05
			var left := false
			var right := false
			if burst_stage == 1:
				# 先两键都松开（引擎要“松开过”才认双键）
				burst_left -= STEP
				if burst_left <= 0.0:
					burst_stage = 2
					burst_left = 0.08
			elif burst_stage == 2:
				left = true
				right = true
				burst_left -= STEP
				if burst_left <= 0.0: burst_stage = 0
			elif not releasing and side != 0 and not sig_hold:
				left = side > 0
				right = side < 0
			e.advance(STEP, left, right)
			var ev: Dictionary = e.snapshot().get("precision", {}).get("event", {})
			if int(ev.get("id", 0)) != last_event and not ev.is_empty():
				last_event = int(ev.id)
				if str(ev.kind) == "success": bursts += 1
				else: misses += 1
	var final: Dictionary = e.snapshot()
	var result: Dictionary = final.get("result", {})
	if result.is_empty():
		e.cancel()
		result = e.snapshot().get("result", {})
	var jerks := int(final.get("tug", {}).get("event", {}).get("id", 0))
	return {"reason": str(result.get("reason", "timeout")) if str(final.state) == "TERMINAL" else "timeout", "seconds": float(result.get("fight_seconds", 0.0)),
		"perfect": bool(result.get("perfect", false)), "red": red, "releases": releases, "jerks": jerks, "bursts": bursts, "misses": misses, "snags": int(final.get("signature", {}).get("snags", 0)), "phase_end": str(final.get("phase", "")) + "/" + str(final.get("tug", {}).get("event", {}).get("kind", "")) + "%.2f" % float(final.get("tug", {}).get("event", {}).get("size", 0.0)) + "/" + str(final.get("signature", {}).get("snag", 0)) + " 深%.2f 横%.2f" % [float(final.get("depth", 0.0)), float(final.get("x", 0.0))],
		"swing": swing / maxf(0.5, float(result.get("fight_seconds", 0.0)))}
