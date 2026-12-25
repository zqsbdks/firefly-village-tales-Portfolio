extends RefCounted
## 砍树、敲石头、割草的打击感（2026-11-15 用户：“砍树、敲石头、割草之类的，感觉手感不是很好，没有那种打击感”）。
## 写法照钓鱼手感（fishing_feel.gd）：反馈集中在这里，只管表现、不碰结算；数值在 config/hit_feel.json（经 runtime/rule_tables.gd），
## 说明见 docs/gameplay/工具交互规则.md“打击反馈”。
## 谁调谁：farm.gd 每条砍、敲、割的命令成功后（_impact_fx）调 hit(类, 是不是最后一下, 朝向)，这里定顿帧、震屏冲击量、工具回弹、材料层声音；
## 被打的东西晃、闪白、碎屑、倒下、裂开、草被割开倒下由 farm 按表的同一行调 ui/components/impact_fx.gd。
## farm 每帧调 tick()：顿帧期间返回 true（主角动作不往前播，impact_fx、hit_fx 的特效也停住），读 shake_offset() 给地图镜头、recoil_offset() 给主角工具。
## 声音分层：工具接触声照旧由声音管理器按命令放（chop、rock_hit、grass_cut，真实录音），这里叠材料层（hit_wood 木头闷响、hit_stone 石头清脆、hit_grass 草的唰），
## 最后一下换更重的一层（fin_wood 断开、fin_stone 碎开），树倒地那一刻 land_thud；同一层 sound_gap 秒内只响一次（镰刀一下割一片）。
## 设置：“震屏”关掉不震；“减少动态效果”打开时不震、不回弹（顿帧照留，同钓鱼）；“减少闪烁”打开时被打的东西不闪白。无界面运行（自动测试）不顿帧。
const ImpactFx = preload("res://ui/components/impact_fx.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const RuleTables = preload("res://runtime/rule_tables.gd")

var audio = null
var settings = null         ## GameSettings（每次现读，改了马上生效）
var live := true            ## 有画面（无界面运行时 false：不顿帧）
var hitstop := 0.0          ## 还要顿几秒
var impact := 0.0           ## 震屏冲击量 0～1，每秒衰减
var shake_dir := Vector2.RIGHT
var recoil := 0.0           ## 这一下工具回弹几个世界单位
var recoil_dir := Vector2.RIGHT
var _shake_t := 0.0
var _recoil_t := -1.0
var _sound_ms := {}
## 最近一下的结果（测试和录像检查用）：{target, final, hitstop, shake, recoil, sound}
var last := {}
var last_ms := -100000  ## 最近一下的时刻（毫秒），farm 用来判断这一下锄地是不是已经按别的东西出过打击感


func _init(audio_node = null, game_settings = null) -> void:
	audio = audio_node
	settings = game_settings
	live = DisplayServer.get_name() != "headless"


static func cfg() -> Dictionary:
	return RuleTables.hit_feel()


## 地上物件、野树阶段的种类名 → 表里的哪一类（tree、stump、young、twig、sapling、rock、boulder、grass），认不得为空。
static func target_of(kind: String) -> String:
	var targets: Dictionary = cfg().get("targets", {})
	for id in targets:
		if kind in targets[id].get("kinds", []): return str(id)
	return ""


func row(target: String) -> Dictionary:
	return cfg().get("targets", {}).get(target, {})


func _on(key: String, fallback: bool) -> bool:
	return bool(settings.get_value(key)) if settings != null else fallback


func shake_on() -> bool:
	return _on("screen_shake", true) and not UiMotion.reduced


func flash_on() -> bool:
	return not _on("reduce_flash", false)


## 打中一下：target 是表里的类，final 是不是最后一下（树倒、石头碎、草割掉），facing 是主角朝向（正四向）。
func hit(target: String, final: bool, facing: Vector2) -> Dictionary:
	var r := row(target)
	if r.is_empty(): return {}
	var i := 1 if final else 0
	var fps := maxf(1.0, float(cfg().get("fps", 60)))
	var stop := float(r.get("hitstop", [0, 0])[i]) / fps
	if live and stop > 0.0:
		hitstop = maxf(hitstop, stop)
		ImpactFx.hold(stop)
	var dir := facing.normalized() if facing != Vector2.ZERO else Vector2.RIGHT
	kick(float(r.get("shake", [0, 0])[i]), dir)
	var back := float(r.get("recoil", [0, 0])[i])
	if back > 0.0 and not UiMotion.reduced:
		recoil = back
		recoil_dir = dir
		_recoil_t = 0.0
	var sound := str(r.get("sound", ["", ""])[i])
	layer(sound, float(r.get("sound_db", [0, 0])[i]))
	var amount := float(r.get("shake", [0, 0])[i])
	var rb: Dictionary = cfg().get("rumble", {})
	if amount > 0.0: rumble(float(rb.get("weak", 0.15)) + amount * float(rb.get("weak_per_shake", 0.6)), amount * float(rb.get("strong_per_shake", 0.9)), float(rb.get("time", 0.05)) + amount * float(rb.get("time_per_shake", 0.12)))
	last = {"target": target, "final": final, "hitstop": stop if live else 0.0, "shake": impact, "recoil": recoil, "sound": sound}
	last_ms = Time.get_ticks_msec()
	return last


## 工具等级不够、弹回来（2026-11-16 用户照星露谷；数值表 bounce）：顿一下、轻震屏、工具往回弹一段、人左右抖几下、闷的反震声。
## target 是被打的东西在表里的类（石头、矿算硬的，别的算木头）。弹回和抖都折进 recoil_offset，不靠逐帧画的弹回图。
var _bounce_t := -1.0
var _bounce_dir := Vector2.RIGHT
func bounce(target: String, facing: Vector2) -> Dictionary:
	var b: Dictionary = cfg().get("bounce", {})
	var fps := maxf(1.0, float(cfg().get("fps", 60)))
	var stop := float(b.get("hitstop", 3)) / fps
	if live and stop > 0.0:
		hitstop = maxf(hitstop, stop)
		ImpactFx.hold(stop)
	var dir := facing.normalized() if facing != Vector2.ZERO else Vector2.RIGHT
	kick(float(b.get("shake", 0.12)), dir)
	_bounce_dir = dir
	_bounce_t = 0.0 if not UiMotion.reduced else -1.0
	var hard: bool = target in b.get("hard_targets", [])
	var sound := str(b.get("sound", {}).get("hard" if hard else "wood", ""))
	layer(sound, float(b.get("sound_db", {}).get("hard" if hard else "wood", 0.0)))
	rumble(0.3, 0.2, 0.12)
	last = {"target": target, "bounce": true, "hard": hard, "final": false, "hitstop": stop if live else 0.0, "shake": impact, "sound": sound}
	last_ms = Time.get_ticks_msec()
	return last


## 弹回这一下现在偏多少：先往回（背离打的方向）弹一段再回来，同时左右抖几下、越抖越小。
func bounce_offset() -> Vector2:
	if _bounce_t < 0.0: return Vector2.ZERO
	var b: Dictionary = cfg().get("bounce", {})
	var out := Vector2.ZERO
	var bt := maxf(0.01, float(b.get("back_time", 0.14)))
	if _bounce_t < bt: out -= _bounce_dir * float(b.get("back", 3.2)) * sin(PI * _bounce_t / bt)
	var st := maxf(0.01, float(b.get("shake_time", 0.22)))
	if _bounce_t < st: out.x += sin(_bounce_t / st * float(b.get("shakes", 3)) * TAU) * float(b.get("shake_px", 1.1)) * (1.0 - _bounce_t / st)
	return out


## 树倒地那一刻（impact_fx 的倒下动画落地时调）：闷响、地面一震。
func landed() -> void:
	var f: Dictionary = cfg().get("fell", {})
	kick(float(f.get("land_shake", 0.0)), Vector2.DOWN)
	layer(str(f.get("land_sound", "")), 0.0)
	var land: Array = cfg().get("rumble", {}).get("landed", [])
	if land.size() == 3: rumble(float(land[0]), float(land[1]), float(land[2]))
	last = {"target": "tree", "final": true, "landed": true, "shake": impact, "sound": str(f.get("land_sound", ""))}


## 手柄震动（2026-11-15 玩家体验，同钓鱼手感的 _rumble）：设置“手柄震动”关掉、无界面运行时不震；数值见表的 rumble。
var last_rumble := []
func rumble(weak: float, strong: float, seconds: float) -> void:
	if not _on("pad_rumble", true): return
	last_rumble = [clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds]
	if not live: return
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, last_rumble[0], last_rumble[1], seconds)


## 加一点震屏冲击量（最多到 1），方向是往哪边推。
func kick(amount: float, dir: Vector2) -> void:
	if amount <= 0.0 or not shake_on(): return
	impact = minf(1.0, impact + amount)
	shake_dir = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	_shake_t = 0.0


## 放一层声音（同一层 sound_gap 秒内只响一次）。
func layer(id: String, extra_db: float) -> void:
	if id == "" or audio == null or not is_instance_valid(audio): return
	var now := Time.get_ticks_msec()
	if now - int(_sound_ms.get(id, -100000)) < int(float(cfg().get("sound_gap", 0.06)) * 1000.0): return
	_sound_ms[id] = now
	audio.sfx(id, extra_db, 0.05)


## 每帧：顿帧期间返回 true（farm 这一帧不推进主角动作）。震屏一直走（顿帧时镜头也在震）。
func tick(delta: float) -> bool:
	var frozen := hitstop > 0.0
	if frozen: hitstop = maxf(0.0, hitstop - delta)
	if impact > 0.0:
		_shake_t += delta
		impact = maxf(0.0, impact - float(cfg().get("shake", {}).get("decay", 3.2)) * delta)
	if not frozen and _bounce_t >= 0.0:
		_bounce_t += delta
		var b: Dictionary = cfg().get("bounce", {})
		if _bounce_t >= maxf(float(b.get("back_time", 0.14)), float(b.get("shake_time", 0.22))): _bounce_t = -1.0
	if not frozen and _recoil_t >= 0.0:
		_recoil_t += delta
		if _recoil_t >= float(cfg().get("recoil", {}).get("time", 0.1)):
			_recoil_t = -1.0
			recoil = 0.0
	return frozen


## 地图镜头偏多少（世界单位）：顺着打的方向来回、带一点横向，幅度按冲击量的平方，不随机乱抖。
func shake_offset() -> Vector2:
	if impact <= 0.0 or not shake_on(): return Vector2.ZERO
	var s: Dictionary = cfg().get("shake", {})
	var amp := float(s.get("px", 1.6)) * impact * impact
	var w := float(s.get("freq", 46.0))
	var side := Vector2(-shake_dir.y, shake_dir.x)
	return (shake_dir * cos(_shake_t * w) + side * float(s.get("side", 0.35)) * sin(_shake_t * w * 1.3)) * amp


## 主角工具偏多少（世界单位）：顿帧时往前压一点，顿完往回弹一下再回原位。
func recoil_offset() -> Vector2:
	if recoil <= 0.0: return Vector2.ZERO
	var r: Dictionary = cfg().get("recoil", {})
	if hitstop > 0.0: return recoil_dir * recoil * float(r.get("press", 0.35))
	if _recoil_t < 0.0: return Vector2.ZERO
	var u := clampf(_recoil_t / maxf(0.01, float(r.get("time", 0.1))), 0.0, 1.0)
	return -recoil_dir * recoil * sin(PI * u)
