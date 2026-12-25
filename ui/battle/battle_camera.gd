extends RefCounted
## 斗虫镜头（2026-11-09《斗虫场景与特效》第二节）：从上往下看进斗盆；暴击、掀翻、断肢和最后一击时短暂慢放并推近，
## 结束后慢慢回到全景；震屏由特效层给强度。只算镜头，不碰对战：speed 是建议的对战推进倍率（慢放时小于 1），
## 画面和接入方都按它推进（见 docs/systems/斗虫画面.md）。

## 每种关键时刻：slow 慢放倍率、hold 持续多久（真实秒）、zoom 推近倍数、score 回放时的精彩程度。
const MOMENTS := {
	"crit": {"slow": 0.3, "hold": 0.5, "zoom": 1.35, "score": 3.0},
	"flip": {"slow": 0.35, "hold": 0.55, "zoom": 1.3, "score": 3.0},
	"sever": {"slow": 0.25, "hold": 0.6, "zoom": 1.45, "score": 4.0},
	"final": {"slow": 0.2, "hold": 1.1, "zoom": 1.6, "score": 5.0},
	"signature": {"slow": 0.3, "hold": 0.6, "zoom": 1.3, "score": 3.5}, ## 招牌招用出来：慢放特写，比会心略长（三层方案，2026-11-12）
	"brink": {"slow": 0.35, "hold": 0.6, "zoom": 1.2, "score": 0.0}, ## 最后一击前（快打完时对方蓄力）：先慢放推近一点（2026-11-11）
}
const EASE_BACK := 0.35 ## 慢放结束后回到正常速度和全景用多久

var speed := 1.0
var zoom := 1.0
var focus := Vector2.ZERO ## 推近的中心（舞台坐标）
var shake := 0.0
var _left := 0.0
var _hold := 0.0
var _slow := 1.0
var _target_zoom := 1.0
var _target_focus := Vector2.ZERO
var _clock := 0.0
var enabled := true ## 跳过、倍速很高时可关掉慢放
var shake_scale := 1.0 ## 设置里的“震屏”：关掉是 0（2026-11-11 接上，原来斗虫画面不听这个开关）
## 打击感新做法（用户 2026-11-11 同意试做，看对比视频再定；默认旧的）：震屏用“冲击量”，每次命中往 0～1 里累加，
## 实际偏移 = 冲击量² × TRAUMA_MAX，按秒衰减到 0，小招几乎不动、重击才明显。旧做法是 shake 取最大值、每秒减 40 像素。
var feel_new := false
var trauma := 0.0
const TRAUMA_MAX := 28.0 ## 2026-11-11 从 16 加大：原来新做法震得比旧做法还轻，看不出来
const TRAUMA_DECAY := 1.8 ## 每秒减多少冲击量
## 跟拍（2026-11-11 用户看第三版录像：小虫看不清；主管定改镜头，不改两只虫的相对大小）：镜头跟着两只虫的中点，
## 按两只的距离平滑拉近拉远。拉多近、看哪里由画面每帧算好给进来（follow），这里只管平滑和合成：
## 拉到最远是 1 倍（正好看到整个场地）；关键时刻的慢放推近叠在跟拍上面，已经拉近时少推一些。
const FOLLOW_EASE := 3.0 ## 跟拍追目标的快慢（每秒，指数靠近）
var follow_on := false
var _fz := 1.0 ## 跟拍现在的倍数
var _fz_to := 1.0
var _ff := Vector2.ZERO ## 跟拍现在看的点（舞台坐标）
var _ff_to := Vector2.ZERO
var _anchor := Vector2.ZERO ## 看的点摆在画面上的哪里
var _anchor_to := Vector2.ZERO


## 画面每帧给跟拍目标：倍数、看的点（舞台坐标）、这个点摆在画面的哪里（屏幕坐标）。
func follow(zoom_to: float, focus_to: Vector2, anchor: Vector2) -> void:
	if not follow_on and _fz <= 1.001:
		_ff = focus_to; _anchor = anchor # 刚开始跟：从全景原地拉近，不从别处甩过来
	follow_on = true
	_fz_to = maxf(1.0, zoom_to); _ff_to = focus_to; _anchor_to = anchor


func unfollow() -> void:
	follow_on = false; _fz_to = 1.0


## 现在一共放大了几倍（跟拍 × 关键时刻推近）。已经拉近时关键时刻少推一些，免得虫子冲出画面。
func total_zoom() -> float:
	return _fz * (1.0 + (zoom - 1.0) * lerpf(1.0, 0.5, clampf(_fz - 1.0, 0.0, 1.0)))


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


## 触发一个关键时刻；返回 true 表示这次真的开始慢放（画面据此放慢放音效）。
func trigger(kind: String, at: Vector2) -> bool:
	if not enabled or not MOMENTS.has(kind): return false
	var m: Dictionary = MOMENTS[kind]
	var fresh := _left <= 0.0
	_slow = minf(_slow if not fresh else 1.0, float(m.slow))
	_hold = maxf(_left, float(m.hold))
	_left = _hold
	_target_zoom = maxf(_target_zoom if not fresh else 1.0, float(m.zoom))
	_target_focus = at
	return fresh


func busy() -> bool: return _left > 0.0


## 按真实时间推进（慢放本身不能被慢放拖长）。
func step(real_dt: float) -> void:
	_clock += real_dt
	if _left > 0.0:
		_left -= real_dt
		speed = move_toward(speed, _slow, real_dt * 8.0)
		if _left <= 0.0: _target_zoom = 1.0
	else:
		speed = move_toward(speed, 1.0, real_dt / EASE_BACK)
		_target_zoom = 1.0
	zoom = lerpf(zoom, _target_zoom, 1.0 - exp(-real_dt * 9.0))
	focus = focus.lerp(_target_focus, 1.0 - exp(-real_dt * 9.0))
	var ease := 1.0 - exp(-real_dt * FOLLOW_EASE)
	_fz = lerpf(_fz, _fz_to if follow_on else 1.0, ease)
	_ff = _ff.lerp(_ff_to, ease); _anchor = _anchor.lerp(_anchor_to, ease)
	shake = maxf(0.0, shake - real_dt * 40.0)
	trauma = maxf(0.0, trauma - real_dt * TRAUMA_DECAY)


## 舞台变换：以 focus 为中心推近，推近的同时把 focus 往画面中心拉；再叠上震屏。
func transform(view_center: Vector2) -> Transform2D:
	var k := clampf((zoom - 1.0) / 0.6, 0.0, 1.0)
	# 没跟拍时照旧：以关键时刻的位置为中心推近，同时把它往画面中心拉。跟拍时：看的点摆在 _anchor，关键时刻往出事的位置偏一些。
	var w := clampf((_fz - 1.0) / 0.25, 0.0, 1.0)
	var pivot := focus.lerp(_ff.lerp(focus, k * 0.6), w)
	var target := focus.lerp(view_center, k * 0.7).lerp(_anchor, w)
	var z := total_zoom()
	var amount := (trauma * trauma * TRAUMA_MAX) if feel_new else shake
	var jitter := Vector2(sin(_clock * 83.0), cos(_clock * 71.0)) * amount * shake_scale
	var origin := target - pivot * z
	# 推近时舞台始终盖满画面，不露出背景外面。
	var view := view_center * 2.0
	origin = origin.clamp(view - view * z, Vector2.ZERO)
	return Transform2D(0.0, Vector2.ONE * z, 0.0, origin + jitter)


func reset() -> void:
	speed = 1.0; zoom = 1.0; shake = 0.0; trauma = 0.0; _left = 0.0; _slow = 1.0; _target_zoom = 1.0
	follow_on = false; _fz = 1.0; _fz_to = 1.0
