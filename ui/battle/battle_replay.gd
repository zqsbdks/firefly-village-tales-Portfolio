extends RefCounted
## 斗虫回放（2026-11-09《斗虫场景与特效》第二节“打完回放最精彩的一下”）：边打边记最近几秒的快照和事件；
## 每个关键时刻（暴击、掀翻、断肢、最后一击、大伤害）按分数记一段前后的片段，打完挑分最高的一段慢放重播。
## 只存画面要的数据（快照副本），不影响对战。

const BEFORE := 1.3 ## 片段从关键时刻前多久开始
const AFTER := 0.9 ## 到关键时刻后多久结束
const KEEP := 3 ## 最多留几段候选

var frames: Array = [] ## {t, state, events}，只留最近 BEFORE+AFTER+0.5 秒
var clips: Array = [] ## {t, score, kind, focus, frames}
var _pending: Array = [] ## 还没录完后半段的关键时刻


func record(t: float, state: Dictionary, events: Array) -> void:
	frames.append({"t": t, "state": state, "events": events})
	while not frames.is_empty() and float(frames[0].t) < t - (BEFORE + AFTER + 0.5): frames.pop_front()
	var done: Array = []
	for m in _pending:
		if t >= float(m.t) + AFTER:
			m.frames = frames.filter(func(f): return float(f.t) >= float(m.t) - BEFORE and float(f.t) <= float(m.t) + AFTER).duplicate()
			clips.append(m)
			done.append(m)
	for m in done: _pending.erase(m)
	if clips.size() > KEEP:
		clips.sort_custom(func(a, b): return float(a.score) > float(b.score))
		clips.resize(KEEP)


## 标一个关键时刻。score 越高越精彩；同分取后发生的（最后一击优先）。
func mark(t: float, kind: String, score: float, focus: Vector2 = Vector2.ZERO) -> void:
	for m in _pending:
		if absf(float(m.t) - t) < 0.4:
			if score > float(m.score): m.score = score; m.kind = kind; m.focus = focus
			return
	_pending.append({"t": t, "score": score, "kind": kind, "focus": focus, "frames": []})


## 对局结束时把还没录满后半段的也收下（最后一击之后可能没有更多帧）。
func finish() -> void:
	for m in _pending:
		m.frames = frames.filter(func(f): return float(f.t) >= float(m.t) - BEFORE).duplicate()
		clips.append(m)
	_pending.clear()


func best() -> Dictionary:
	var top := {}
	for c in clips:
		if c.frames.is_empty(): continue
		if top.is_empty() or float(c.score) > float(top.score) or (float(c.score) == float(top.score) and float(c.t) > float(top.t)): top = c
	return top


func clear() -> void:
	frames.clear(); clips.clear(); _pending.clear()
