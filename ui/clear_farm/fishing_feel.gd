extends RefCounted
## 钓鱼手感（2026-11-14 用户确认“照方案做”，docs/gameplay/钓鱼手感方案.md 第三、五节）：搏鱼时的反馈集中在这里——
## 声音、屏幕晃（冲击量）、停帧、手柄震动、竿被拽一下的冲量、危险边框的浓淡。只管表现，不碰结算。
## 谁调谁：farm.gd 拉竿进小游戏时建一个（hookset），每帧把引擎快照交给 fight()；全屏画面（fishing_screen.gd 的 feel）
## 每帧调 tick() 走时钟，读 shake_offset()、frozen()、danger_alpha()、取走 rod_kick 来画；farm 在 frozen() 时不推进引擎。
## 收竿后 farm 放手（stop() 停掉持续声），全屏画面淡出那一小会儿照样拿着它，停帧和余震演完。
##
## 声音（第五节）：三条持续声由声音管理器的 hold() 每帧续一次（没人续自己停）——
## 收线齿轮声 fish_reel_loop 只在真收线（鱼在变近）时响，音量跟收线快慢，音高只在 0.92～1.12 倍之间变；
## 线被拽出去（鱼在变远、冲刺、下潜、顶在满格）时卸力器 fish_drag_loop“嗞——”，越快越响越高（0.85～1.3 倍），松手放线时轻一半；
## 张力过七成鱼线 fish_line_hum 细细地“唱”起来，越紧越响越高（0.9～1.25 倍）。
## 一次性的：鱼拽一下 fish_jerk（音量按拽的大小）、冲刺 fish_surge、精准收线成功 fish_burst_reel、按错时机和张力过八成五竿嘎吱响 fish_strain。
##
## 画面和手柄（第 3.3 节，数值暂定）：提竿停 0.06 秒、往前冲一下、手柄强震；鱼拽一下竿一顿（往前点 0.04～0.08 弧度再弹回）、手柄小脉冲；
## 冲刺、急转、装死后甩头竿被猛拽（大弯帧、往前压约 0.15 弧度）、屏幕轻晃；张力过八成五四边泛红橙（浓淡随张力，“减少闪烁”时不闪）、
## 手柄心跳式双脉冲；顶在满格竿梢抖、手柄持续强震；拉错方向手柄震（方向对时不震）；精准收线屏幕往前冲一下；
## 断线停 0.08 秒、晃（冲击量 0.6）、手柄最强一下；钓起停 0.15 秒、往前冲（0.5）。
## 屏幕晃按冲击量的平方、每秒衰减，不随机乱抖；设置“震屏”关掉不晃，“减少动态效果”时停帧照留、不晃不推；
## “手柄震动”关掉不震。无界面运行（自动测试）不停帧。

const LOOPS := ["fish_reel_loop", "fish_drag_loop", "fish_line_hum"]
const RATE_SMOOTH := 0.06   ## 收线、出线的快慢按 0.06 秒平滑（引擎每 0.01 秒走一步，高刷新率时有的画面帧一步没走）
const REEL_FULL := 0.10     ## 每秒收近这么多（远近 0～1）算收得最快（一星鱼收线 0.12/秒，五星 0.035；暂定）
const DRAG_FULL := 0.06     ## 每秒出线这么多算拽得最凶（暂定）
const SIDE_WEIGHT := 0.5    ## 鱼横着往外游算几成出线
const HUM_FROM := 0.7       ## 张力过七成鱼线开始“唱”
const HUM_FULL := 0.95
const STRAIN_FROM := 0.85   ## 张力过八成五竿嘎吱响，每 0.65 秒一下
const STRAIN_GAP := 0.65
const HITSTOP := {"hook": 0.06, "snap": 0.08, "catch": 0.15}  ## 停帧几秒
const SHAKE_PX := 10.0      ## 冲击量 1 时屏幕最多晃几像素（按冲击量的平方）
const SHAKE_DECAY := 2.0    ## 冲击量每秒掉多少
const PUSH_PX := 12.0       ## “往前冲一下”画面往前推几像素
const DANGER_FROM := 0.85   ## 张力过八成五四边开始泛红
## 四边红橙多浓（2026-11-14 第三轮主管看第二轮截图：顶满时几乎不透明，盖住画面边上一大块）：刚过八成五 DANGER_MIN，顶满 DANGER_MAX，
## 最浓时底下的水也看得清；顶在满格（快断线）时一下一下地闪，每 DANGER_BEAT 秒一下，闪的那一下最多到 DANGER_FLASH。
const DANGER_MIN := 0.22
const DANGER_MAX := 0.6
const DANGER_FLASH := 0.72
const DANGER_BEAT := 0.42
const BEAT_GAP := 0.7       ## 快断线时手柄心跳的间隔
const KICK_HARD := 0.7      ## 猛拽多大算“最狠”（引擎 tug.event.size：bite 6 起难度 60 的冲刺约 0.4，难度 110 可到 1.5 以上；暂定）
const JOLT_PER_JERK := 3.0  ## 甩头拽一下，张力条一顿多大（按拽的大小）
const JOLT_DECAY := 2.5

var audio = null
var settings = null         ## GameSettings：震屏、减少动态效果、减少闪烁、手柄震动（每次现读，改了马上生效）
var live := true            ## 有画面（无界面运行时 false：不停帧、不震）
var impact := 0.0
var push := 0.0
var hitstop := 0.0
var danger := 0.0           ## 四边红橙的浓淡 0～1（tick 里平滑跟 _danger_to）
var overloaded := false     ## 这一帧顶在满格（过载缓冲里，快断线）
var rod_kick := 0.0         ## 给全屏画面：竿被拽一下的冲量（画面取走后清零）
var rod_hold := 0.0         ## 给全屏画面：猛拽后大弯帧再留几秒
var wrong := false          ## 这一帧拉错方向
## 猛拽一顿（2026-11-15）：0～1，张力条往旁边一甩、线一抖，按 JOLT_DECAY 每秒回落；拽得越狠越大（fishing_screen.gd 读）
var jolt := 0.0
## 最近一帧算出来的声音音量（测试和录像检查用）：reel、drag、hum
var last := {}
var _prev := {}
var _reel := 0.0
var _out := 0.0
var _strain_clock := 0.0
var _danger_to := 0.0
var _t := 0.0
var _rumble_clock := 0.0
var _beat_clock := 0.0
var _seen_tug := 0


func _init(audio_node = null, game_settings = null) -> void:
	audio = audio_node
	settings = game_settings
	live = DisplayServer.get_name() != "headless"


func _on(key: String, fallback: bool) -> bool:
	return bool(settings.get_value(key)) if settings != null else fallback


## 拉竿进小游戏那一下：画面停一下再推进去，往前冲，手柄强震。
func hookset() -> void:
	_freeze(HITSTOP.hook)
	push = maxf(push, 0.35)
	_rumble(0.5, 1.0, 0.12)


## 每帧：delta 是画面帧的秒数，snap 是引擎快照，left、right 是这一帧按着的方向。
func fight(delta: float, snap: Dictionary, left: bool, right: bool) -> void:
	var dt := maxf(delta, 0.001)
	var state := str(snap.get("state", ""))
	var fighting := state == "FIGHT"
	var depth := float(snap.get("depth", 0.0))
	var side := absf(float(snap.get("x", 0.0)))
	var tension := clampf(float(snap.get("tension", 0.0)), 0.0, 1.0)
	var phase := str(snap.get("phase", ""))
	var tug: Dictionary = snap.get("tug", {})
	var overload := float(tug.get("overload", 0.0))
	var event: Dictionary = snap.get("precision", {}).get("event", {})
	var tug_event: Dictionary = tug.get("event", {})
	if _prev.is_empty():
		_prev = {"depth": depth, "side": side, "phase": phase, "event": int(event.get("id", 0)), "state": state}
		_seen_tug = int(tug_event.get("id", 0))
	var k := 1.0 - exp(-dt / RATE_SMOOTH)
	var inward := clampf((float(_prev.depth) - depth) / dt, 0.0, REEL_FULL * 1.5)
	var outward := maxf(0.0, (depth - float(_prev.depth)) / dt) + maxf(0.0, (side - float(_prev.side)) / dt) * SIDE_WEIGHT
	_reel = lerpf(_reel, inward, k)
	_out = lerpf(_out, minf(outward, DRAG_FULL * 2.0), k)
	var pulling := left != right
	var dir := int(snap.get("swim_direction", 0))
	wrong = fighting and pulling and dir != 0 and ((left and dir < 0) or (right and dir > 0))
	# 声音：收线只在拉着、鱼真的在变近时响；出线在鱼变远、冲刺、下潜、顶在满格时响，松手放线轻一半；张力过七成鱼线唱
	var reel := clampf(_reel / REEL_FULL, 0.0, 1.0) if fighting and pulling else 0.0
	var reel_level := 0.0 if reel < 0.05 else 0.55 + 0.45 * reel
	var drag := clampf(_out / DRAG_FULL, 0.0, 1.0)
	if phase in ["surge", "dive", "run"]: drag = maxf(drag, 0.8)  # 长跑（bite 5）线“嗞——”往外走
	if not pulling: drag *= 0.5
	if overload > 0.0: drag = 1.0
	if not fighting or drag < 0.06: drag = 0.0
	var hum := clampf((tension - HUM_FROM) / (HUM_FULL - HUM_FROM), 0.0, 1.0) if fighting else 0.0
	last = {"reel": reel_level, "drag": drag, "hum": hum}
	var sound := _audio_ok()
	if sound:
		audio.hold("fish_reel_loop", reel_level, 0.92 + 0.2 * reel)
		audio.hold("fish_drag_loop", drag, 0.85 + 0.45 * drag)
		audio.hold("fish_line_hum", hum, 0.9 + 0.35 * hum)
		if fighting and phase != str(_prev.phase) and phase == "surge": audio.sfx("fish_surge", -2.0)
	_signature_feedback(snap, sound, dt)
	# 精准收线（双键一起按）：成功快速收一截、屏幕往前冲；按错时机竿嘎吱
	if int(event.get("id", 0)) != int(_prev.event):
		if str(event.get("kind", "")) == "success":
			push = maxf(push, 0.3)
			_rumble(0.4, 0.5, 0.1)
			if sound: audio.sfx("fish_burst_reel")
		elif sound: audio.sfx("fish_strain", -2.0)
	# 鱼拽一下、技能那一下（bite 4 起引擎给）
	if int(tug_event.get("id", 0)) != _seen_tug:
		_seen_tug = int(tug_event.get("id", 0))
		var size := float(tug_event.get("size", 0.0))
		match str(tug_event.get("kind", "")):
			"jerk":
				rod_kick += clampf(0.8 + (size - 0.02) / 0.03 * 0.8, 0.4, 1.8)  # 竿梢往前点 0.04～0.08 弧度再弹回
				jolt = maxf(jolt, clampf(size * JOLT_PER_JERK, 0.0, 0.5))  # 难鱼甩头也大，张力条、线跟着一顿
				_rumble(0.25 + size * 4.0, 0.0, 0.08)
				if sound: audio.sfx("fish_jerk", lerpf(-12.0, -3.0, clampf((size - 0.01) / 0.05, 0.0, 1.0)))
			"surge", "feint", "turn", "leap":
				# 猛拽（2026-11-15 用户：“看你玩好像没什么难度”）：拽得越狠（size，难鱼大、松着手时减半）竿压得越低、屏幕晃得越厉害、
				# 张力条和线一顿越大，手柄越重；轻的照原来那么点。跃出那一下（bite 5 起的 leap）原来没接，一起接上。
				var heavy := str(tug_event.kind) != "turn"
				var hard := clampf(size / KICK_HARD, 0.0, 1.3)
				rod_kick += (3.0 if heavy else 1.5) + 3.0 * hard  # 猛拽：往前压约 0.15～0.3 弧度
				rod_hold = maxf(rod_hold, (0.2 if heavy else 0.1) + 0.25 * minf(1.0, hard))
				impact = maxf(impact, (0.3 if heavy else 0.15) + 0.5 * hard)
				jolt = maxf(jolt, minf(1.0, 0.25 + 0.75 * hard))
				_rumble(0.4 + 0.4 * minf(1.0, hard), minf(1.0, (0.75 if heavy else 0.4) + 0.3 * hard), 0.15 + 0.1 * minf(1.0, hard))
				if sound and not str(tug_event.kind) in ["surge", "leap"]: audio.sfx("fish_jerk", (-1.0 if heavy else -4.0) + 3.0 * minf(1.0, hard))
				elif sound and hard > 0.6: audio.sfx("fish_strain", -6.0 + 4.0 * minf(1.0, hard))  # 冲刺、跃出拽得狠时竿也嘎吱一声
	# 竿嘎吱
	_strain_clock -= dt
	if sound and fighting and tension >= STRAIN_FROM and _strain_clock <= 0.0:
		_strain_clock = STRAIN_GAP
		audio.sfx("fish_strain", -1.0)
	# 四边泛红：过八成五开始，顶在满格最浓
	_danger_to = 1.0 if overload > 0.0 else clampf((tension - DANGER_FROM) / (1.0 - DANGER_FROM), 0.0, 1.0)
	overloaded = fighting and overload > 0.0
	if not fighting: _danger_to = 0.0
	# 手柄：拉着时弱马达随张力轻震，拉错方向、顶在满格加强马达；快断线时心跳式双脉冲；鱼停顿、累了不震
	if fighting:
		_rumble_clock -= dt
		_beat_clock -= dt
		if _rumble_clock <= 0.0:
			_rumble_clock = 0.1
			var weak := 0.08 + 0.3 * tension if pulling and not phase in ["pause", "fatigue"] else 0.0
			var strong := 0.9 if overload > 0.0 else (0.35 if wrong else 0.0)
			if weak > 0.0 or strong > 0.0: _rumble(weak, strong, 0.12)
		if tension >= STRAIN_FROM and overload <= 0.0 and _beat_clock <= 0.0:
			_beat_clock = BEAT_GAP
			_rumble(0.0, 0.8, 0.06)
	# 结束那一下：断线停 0.08 秒、晃、手柄最强；钓起停 0.15 秒、往前冲
	if state == "TERMINAL" and str(_prev.state) != "TERMINAL":
		var reason := str(snap.get("result", {}).get("reason", ""))
		if reason == "line_broken":
			_freeze(HITSTOP.snap)
			impact = maxf(impact, 0.6)
			jolt = 1.0
			_rumble(1.0, 1.0, 0.25)
			if sound: audio.sfx("fish_line_snap", 0.0, 0.03)  # 断线“啪”（2026-11-15，全屏画面接着演断线弹开、鱼带着线游走）
		elif reason == "caught":
			# 鱼破水而出：手柄强短震；停帧和往前冲挪到鱼跃到最高点那一下（catch_apex，全屏画面钓起那一段调）
			_rumble(0.6, 0.8, 0.18)
	_prev = {"depth": depth, "side": side, "phase": phase, "event": int(event.get("id", 0)), "state": state}


## 招牌动作（2026-11-15 钓鱼玩法深化第一版，bite 5 快照的 signature）：每招的预兆一个短音（闭着眼也听得出是哪招），
## 跃出水、落水、破绽“叮”、缠进水草沙沙响、解开唰一下；跃出、缠住手柄震一下，破绽那一下画面往前冲一点。
## 专用声音（2026-11-15 第二步，方案 9.9，tools/audio/synth/sfx.mjs）：预兆 fish_leap（往上扬）、fish_burrow（往下沉带沙沙）、fish_run（咔哒越来越密）、
## fish_spin（一圈圈晃）、fish_feint（醒来前两下“咕嘟”，装死的鱼在醒来预兆时响），破绽 fish_chance（两个音往上跳的“叮”），各 3 个变体轮着放；
## 缠在水草里时水草沙沙 fish_weeds（两个循环变体，每次缠住挑一个）由 hold() 每帧续，缠得越久（snag_wear 0～1，满了磨断线）越响越高。
const SIG_OMEN_SOUND := {"leap": "fish_leap", "burrow": "fish_burrow", "run": "fish_run", "spin": "fish_spin", "feint": "fish_feint"}
const WEED_LOOPS := ["fish_weeds", "fish_weeds_1"]
const WEED_LEVEL := [0.45, 1.0]    ## 刚缠住、快磨断时水草沙沙的音量
const WEED_PITCH := [0.94, 1.08]
var _sig_phase := ""
var _sig_event := 0
var _weed_id := ""                 ## 这次缠住挑的水草循环
## 最近一帧水草沙沙的音量（测试和录像检查用，0 没缠）
var weed_level := 0.0
func _signature_feedback(snap: Dictionary, sound: bool, dt: float = 0.016) -> void:
	var sg: Dictionary = snap.get("signature", {})
	if sg.is_empty() or str(snap.get("state", "")) != "FIGHT":
		_weeds_sound(0, 0.0, sound)
		_fray_sound(0, 0.0, sound, dt)
		return
	_weeds_sound(int(sg.get("snag", 0)), float(sg.get("snag_wear", 0.0)), sound)
	_fray_sound(int(sg.get("snag", 0)), float(sg.get("snag_wear", 0.0)), sound, dt)
	var now := "opening" if bool(sg.get("opening", false)) else ("omen" if bool(sg.get("omen", false)) else str(sg.get("action", "")))
	var kind := str(sg.get("kind", ""))
	if now != _sig_phase:
		var was := _sig_phase
		_sig_phase = now
		match now:
			"omen":
				if sound and SIG_OMEN_SOUND.has(kind): audio.sfx(str(SIG_OMEN_SOUND[kind]), 0.0, 0.03)
			"leap":
				if sound: audio.sfx("fish_out", -2.0)
				_rumble(0.3, 0.55, 0.14)
				impact = maxf(impact, 0.2)
			"opening":
				if sound:
					if was == "leap": audio.sfx("fish_plop", -2.0)
					audio.sfx("fish_chance", -1.0, 0.02)
				push = maxf(push, 0.15)
	var ev: Dictionary = sg.get("event", {})
	if int(ev.get("id", 0)) != _sig_event:
		_sig_event = int(ev.get("id", 0))
		match str(ev.get("kind", "")):
			"snag":
				if sound: audio.sfx("fish_thud", -5.0)  # 沙沙是持续声（_weeds_sound）
				_rumble(0.3, 0.6, 0.2)
				impact = maxf(impact, 0.25)
			"unsnag":
				if sound:
					audio.sfx("leaves_rustle", -3.0)
					audio.sfx("fish_whip", -4.0)
				_rumble(0.4, 0.2, 0.1)


## 水草沙沙：缠着（snag 非 0）时每帧续这次挑的循环，音量、音高跟缠的程度；解开后不再续，声音管理器约 0.08 秒淡下去停掉。
func _weeds_sound(snag: int, wear: float, sound: bool) -> void:
	if snag == 0:
		weed_level = 0.0
		if sound and _weed_id != "": audio.hold(_weed_id, 0.0)
		_weed_id = ""
		return
	var w := clampf(wear, 0.0, 1.0)
	weed_level = lerpf(WEED_LEVEL[0], WEED_LEVEL[1], w)
	if not sound: return
	if _weed_id == "":
		_weed_id = str(audio._variant("fish_weeds")) if audio.has_method("_variant") else ""
		if not _weed_id in WEED_LOOPS: _weed_id = WEED_LOOPS[0]
	audio.hold(_weed_id, weed_level, lerpf(WEED_PITCH[0], WEED_PITCH[1], w))


## 磨线“吱吱”（2026-11-15，方案第十一节）：缠在水草里时线在草茎上磨，隔一会儿“吱”一声（fish_fray，3 个变体轮着放）；
## 磨得越久（snag_wear，满了断线）间隔越短（FRAY_GAP 0.55 → 0.12 秒）、越响（FRAY_DB）、越高（FRAY_PITCH）；快断时手柄跟着一下一下地震。
const FRAY_GAP := [0.55, 0.12]
const FRAY_DB := [-12.0, 0.0]
const FRAY_PITCH := [0.95, 1.25]
var _fray_clock := 0.0
var fray_count := 0                ## 这一竿“吱”了几声（测试和录像检查用）
var fray_level := 0.0              ## 磨了几成（0～1，0 没缠）
func _fray_sound(snag: int, wear: float, sound: bool, dt: float) -> void:
	if snag == 0:
		_fray_clock = 0.15  # 刚缠住先闷响一下，过一小会儿才开始吱
		fray_level = 0.0
		return
	var w := clampf(wear, 0.0, 1.0)
	fray_level = w
	_fray_clock -= dt
	if _fray_clock > 0.0: return
	_fray_clock = lerpf(FRAY_GAP[0], FRAY_GAP[1], w * w) * (0.85 + 0.3 * randf())
	fray_count += 1
	if sound:
		var id := str(audio._variant("fish_fray")) if audio.has_method("_variant") else "fish_fray"
		audio.sfx_pitch(id if id != "" else "fish_fray", lerpf(FRAY_PITCH[0], FRAY_PITCH[1], w) * (0.96 + 0.08 * randf()), lerpf(FRAY_DB[0], FRAY_DB[1], w))
	if w > 0.6: _rumble(0.2, 0.5 * w, 0.06)


## 钓起那一段鱼跃到最高点（2026-11-15，fishing_screen.gd 的 _catch_tick 调）：停 0.15 秒、往前冲一下、手柄再短震一下。
func catch_apex() -> void:
	_freeze(HITSTOP.catch)
	push = maxf(push, 0.5)
	_rumble(0.4, 0.6, 0.12)


## 全屏画面每帧调：停帧、冲击量、往前冲、大弯帧都按真实时间走（停帧时也走，不然停不完）。
func tick(delta: float) -> void:
	_t += delta
	hitstop = maxf(0.0, hitstop - delta)
	impact = maxf(0.0, impact - SHAKE_DECAY * delta)
	push = move_toward(push, 0.0, delta * 3.5)
	rod_hold = maxf(0.0, rod_hold - delta)
	jolt = maxf(0.0, jolt - JOLT_DECAY * delta)
	danger = move_toward(danger, _danger_to, delta * 3.0)


## 停帧中（引擎不推进、画面不动）。无界面运行不停。
func frozen() -> bool:
	return live and hitstop > 0.0


## 世界（水、鱼、线、竿）这一刻往哪偏：冲击量的平方乘最大幅度，方向按几条正弦走（不随机乱抖），加上往前冲。
## 张力条、宝箱、按钮不晃。设置“震屏”关掉、“减少动态效果”打开时不晃不推。
func shake_offset() -> Vector2:
	if not live or not _on("screen_shake", true) or _on("reduce_motion", false): return Vector2.ZERO
	var a := impact * impact * SHAKE_PX
	var off := Vector2(sin(_t * 47.0) + 0.5 * sin(_t * 89.0 + 1.3), cos(_t * 53.0) + 0.5 * cos(_t * 97.0 + 0.7)) / 1.5 * a
	return off + Vector2(0.0, -push * PUSH_PX)


## 四边红橙这一刻多浓：张力越高越浓（DANGER_MIN～DANGER_MAX，刚冒出来从 0 淡入），平时轻轻一跳一跳；
## 顶在满格（快断线）时一下一下地闪；“减少闪烁”时不跳不闪，只变浓淡。
func danger_alpha() -> float:
	if danger <= 0.001: return 0.0
	var a := lerpf(DANGER_MIN, DANGER_MAX, danger) * minf(1.0, danger * 6.0)
	if _on("reduce_flash", false): return a
	if overloaded:
		var beat := exp(-fmod(_t, DANGER_BEAT) / DANGER_BEAT * 5.0)  # 每一下猛地亮起来再落回顶满时的浓度附近
		return lerpf(a * 0.85, DANGER_FLASH, beat)
	return a * (0.9 + 0.1 * sin(_t * 9.0))


## 画面取走竿的冲量（取一次清零）。
func take_rod_kick() -> float:
	var k := rod_kick
	rod_kick = 0.0
	return k


## 钓完、放弃、换图：持续声立刻停，手柄停。
func stop() -> void:
	if _audio_ok():
		for id in LOOPS + WEED_LOOPS: audio.hush(id)
	_weed_id = ""
	weed_level = 0.0
	fray_level = 0.0
	jolt = 0.0
	if live:
		for pad in Input.get_connected_joypads(): Input.stop_joy_vibration(pad)
	_prev = {}
	_reel = 0.0
	_out = 0.0
	_danger_to = 0.0
	overloaded = false
	last = {}


func _freeze(seconds: float) -> void:
	if live: hitstop = maxf(hitstop, seconds)


## 手柄震动：所有接着的手柄一起震（弱马达、强马达 0～1，几秒）。设置里“手柄震动”关掉不震。以后别的玩法要震也调这一套。
func _rumble(weak: float, strong: float, seconds: float) -> void:
	if not live or not _on("pad_rumble", true): return
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds)


func _audio_ok() -> bool:
	return audio != null and is_instance_valid(audio)
