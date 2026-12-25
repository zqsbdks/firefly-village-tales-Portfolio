extends RefCounted
## 整年试玩器钓鱼的手法（2026-11-15 从 bot_player.gd 抽出来，钓鱼难度模拟 tools/qa/fishing_sim/fishing_sim.gd 也用它）。
## 每 0.01 秒按引擎快照给出这一步按不按左右键：[左, 右]。鱼往右游（swim_direction > 0）按左拉。

## 改之前的拉法（留给模拟器对照）：张力不到六成就拉（每步 93% 的机会），往鱼游的反方向。
static func old_keys(snap: Dictionary, rng: RandomNumberGenerator) -> Array:
	var pull: bool = float(snap.get("tension", 0.0)) < 0.6 and rng.randf() < 0.93
	var d := float(snap.get("swim_direction", 0))
	return [pull and d >= 0, pull and d < 0]

## 现在的拉法（2026-11-15 跟着 bite 4 调）：往鱼游的反方向拉，鱼转身的预兆一出来就先换手；
## 看张力底子（bite 4 快照的 tug.base，鱼拽一下的尖峰不算；bite 3 没有就看张力）不到 0.58、合起来不到 0.75、没顶在满格才拉，
## 所以全程平滑后的最高张力多半不过七成，钓上来照旧多半是“完美”；鱼累了的空当先松开一步、再两键一起按一步收一截。
## state 存跨步的东西：burst（下一步按双键）、tried（收过的空当）、last_dir、pulling、releases（因为张力松手的次数）。
## bite 5（2026-11-15 招牌动作）：跃出、长跑、打转的预兆一出来就松手、等它做完（破绽来了照旧双键收）；缠进水草照常往反方向拉就解开。
## bite 6（2026-11-15 难度分层）：所有预兆（冲刺、下潜、钻窝的预兆也算）和装死时都松手，躲开那一下猛拽。
## 2026-11-15 bite 9（主管定）：整年试玩器改用“普通玩家”的拉法（casual_keys：反应晚 0.3～0.4 秒、一成拉反、三成破绽没抓）；
## 下面原来的拉法改名 keys_v8 留作模拟器对照（--skills bot_v8）。模拟器的“试玩器”档和界面测试用 ideal_keys（同路数、零反应、不出错）。
static func keys(snap: Dictionary, state: Dictionary, rng: RandomNumberGenerator, dt: float = 0.01) -> Array:
	return casual_keys(snap, state, rng, dt)

## 同普通玩家的路数，但反应零延迟、破绽都抓、不拉反（模拟器“试玩器”档、界面测试要稳稳钓上时用）。
static func ideal_keys(snap: Dictionary, state: Dictionary, rng: RandomNumberGenerator, dt: float = 0.01) -> Array:
	if not state.has("react"):
		state.react = [0.0, 0.0]
		state.miss = 0.0
		state.wrong_p = 0.0
	return casual_keys(snap, state, rng, dt)

static func keys_v8(snap: Dictionary, state: Dictionary, rng: RandomNumberGenerator) -> Array:
	var pr: Dictionary = snap.get("precision", {})
	var tug: Dictionary = snap.get("tug", {})
	var sig: Dictionary = snap.get("signature", {})
	var t := float(snap.get("tension", 0.0))
	var base := float(tug.get("base", t))
	if int(state.get("burst", 0)) == 1:
		state.burst = 0
		return [true, true]
	if bool(pr.get("window_open", false)) and not bool(pr.get("window_used", false)) and int(pr.get("window_id", -1)) != int(state.get("tried", -1)) and t < 0.8:
		state.tried = int(pr.get("window_id", -1))
		state.burst = 1
		return [false, false]
	# bite 6（2026-11-15 难度分层）：难鱼冲刺、装死醒来、跃出那一下猛拽很大，拉着就容易断线，所以预兆（warning）和装死时都先松手
	var phase := str(snap.get("phase", ""))
	if int(sig.get("snag", 0)) == 0 and (phase in ["warning", "feint"] or str(sig.get("action", "")) in ["leap", "run", "spin"] or (bool(sig.get("omen", false)) and str(sig.get("kind", "")) in ["leap", "run", "spin"])):
		state.pulling = false
		return [false, false]
	var tight := base >= 0.58 or t >= 0.75 or float(tug.get("overload", 0.0)) > 0.0
	if tight and bool(state.get("pulling", false)): state.releases = int(state.get("releases", 0)) + 1
	var pull := not tight and rng.randf() < 0.95
	state.pulling = not tight
	var d := int(snap.get("swim_direction", 0))
	if str(snap.get("phase", "")) == "turning": d = int(pr.get("next_direction", d))
	if d == 0: d = int(state.get("last_dir", 1))
	state.last_dir = d
	return [pull and d > 0, pull and d < 0]

## “普通玩家”拉法（2026-11-15 用户看录像说“好像没什么难度”，主管定：录一段真实难度的录像、模拟器也跑）。
## 和上面的试玩器一样的路数（反着拉、看预兆松手、破绽双键收、张力高了松），但人手慢、会出错：
## - 看到的画面晚 CASUAL_REACT 秒（每次鱼换动作、换方向、出预兆、缠住都重新随机一次），所有判断都按晚到的画面做；
## - 鱼换方向后有 CASUAL_WRONG 的机会先拉反 CASUAL_WRONG_TIME 秒；
## - 破绽和累了的空当有 CASUAL_MISS 的机会没抓（没按或按晚了）；张力看到过 CASUAL_TIGHT 才松、降到 CASUAL_EASE 再拉。
const CASUAL_REACT := [0.3, 0.4]
const CASUAL_WRONG := 0.1
const CASUAL_WRONG_TIME := 0.4
const CASUAL_MISS := 0.3
const CASUAL_TIGHT := [0.62, 0.8]   ## 底子、合起来的张力看到过这么高就松
const CASUAL_EASE := 0.5
## state 里可预先放 react（[低, 高]）、miss、wrong_p、tight（[底子, 合起来]）、ease 换成别的水平（模拟器的“熟练玩家”sharp：反应 0.15～0.2 秒、一成破绽没抓、不拉反）。
## dt：这一次调用和上一次隔几秒（模拟器每 0.01 秒一次；录像每画面帧一次，传帧时长）。
static func casual_keys(snap: Dictionary, state: Dictionary, rng: RandomNumberGenerator, dt: float = 0.01) -> Array:
	var now := float(state.get("now", 0.0)) + dt
	state.now = now
	if not state.has("hist"):
		state.hist = []
		state.delay = rng.randf_range(float(state.get("react", CASUAL_REACT)[0]), float(state.get("react", CASUAL_REACT)[1]))
		state.seen_at = 0.0
		state.cue = ""
	var hist: Array = state.hist
	hist.append([now, snap])
	while hist.size() > 2 and float(hist[1][0]) < now - 0.6: hist.pop_front()
	var sig: Dictionary = snap.get("signature", {})
	var pr_live: Dictionary = snap.get("precision", {})
	# 画面上一有变化（动作、方向、预兆、缠住、空当）就重新随机这次的反应时间
	var cue := "%s|%d|%s|%s|%d|%s" % [str(snap.get("phase", "")), int(snap.get("swim_direction", 0)), str(sig.get("omen", false)), str(sig.get("action", "")), int(sig.get("snag", 0)), str(pr_live.get("window_open", false))]
	if cue != str(state.cue):
		state.cue = cue
		state.delay = rng.randf_range(float(state.get("react", CASUAL_REACT)[0]), float(state.get("react", CASUAL_REACT)[1]))
	# 看到的那一刻：晚 delay 秒，只往前走不倒回
	var want := maxf(float(state.seen_at), now - float(state.delay))
	state.seen_at = want
	var seen: Dictionary = hist[0][1]
	for h in hist:
		if float(h[0]) <= want + 0.000001: seen = h[1]
	dt = maxf(dt, 0.0001)
	var pr: Dictionary = seen.get("precision", {})
	var tug: Dictionary = seen.get("tug", {})
	var sg: Dictionary = seen.get("signature", {})
	var t := float(seen.get("tension", 0.0))
	var base := float(tug.get("base", t))
	# 破绽、累了：看到空当开着就试一次（CASUAL_MISS 的机会没抓），先松一步再两键一起按几步
	# 双键：先松 0.02 秒，再两键一起按 0.06 秒
	if float(state.get("burst", 0.0)) > 0.0:
		state.burst = float(state.burst) - dt
		return [true, true] if float(state.burst) < 0.06 else [false, false]
	if bool(pr.get("window_open", false)) and not bool(pr_live.get("window_used", false)) and int(pr.get("window_id", -1)) != int(state.get("tried", -1)):
		state.tried = int(pr.get("window_id", -1))
		if rng.randf() >= float(state.get("miss", CASUAL_MISS)):
			state.burst = 0.08
			return [false, false]
	var phase := str(seen.get("phase", ""))
	# bite 8 起（2026-11-15）急转前的转身也算预兆（至少 0.6 秒），普通玩家看到也先松手，转过来再按新方向拉；
	# 钻窝的预兆照规则“反着拉、拦住”，不松手（鱼掉头冲向水草，看到就往反方向拉）
	var burrow_omen := bool(sg.get("omen", false)) and str(sg.get("kind", "")) == "burrow"
	if int(sg.get("snag", 0)) == 0 and not burrow_omen and (phase in ["warning", "feint", "turning"] or str(sg.get("action", "")) in ["leap", "run", "spin"] or (bool(sg.get("omen", false)) and str(sg.get("kind", "")) in ["leap", "run", "spin"])):
		return [false, false]
	var tight: Array = state.get("tight", CASUAL_TIGHT)
	if base >= float(tight[0]) or t >= float(tight[1]) or float(tug.get("overload", 0.0)) > 0.0: state.resting = true
	elif t < float(state.get("ease", CASUAL_EASE)): state.resting = false
	if bool(state.get("resting", false)): return [false, false]
	var d := int(seen.get("swim_direction", 0))
	if d == 0: d = int(state.get("last_dir", 1))
	if d != int(state.get("last_dir", d)) and rng.randf() < float(state.get("wrong_p", CASUAL_WRONG)): state.wrong = CASUAL_WRONG_TIME
	state.last_dir = d
	if float(state.get("wrong", 0.0)) > 0.0:
		state.wrong = float(state.wrong) - dt
		d = -d
	return [d > 0, d < 0]
