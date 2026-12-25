extends RefCounted
## 虫子骨架画多大（2026-11-11 用户看第三版录像：盲蛛在开场、打斗、胜利画面都几乎占满屏幕）。
## 原来只按身体长对齐体型档（头前缘到腹末），盲蛛身体小、腿特别长，按身体长放大后腿撑满画面。
## 现在按“整只外框”对齐：静止姿态下含腿、触角、尾须的外框最长边。同一档的虫整只看起来差不多大；
## 五档之间的大小关系（特小 0.55、小 0.75、中 1、大 1.25、特大 1.5）和斗虫视距规则不变，由调用方给的体长像素决定。
##   普通虫的外框最长边约是身体长的 OUTLINE_REF 倍（第三版 100 只骨架的中位数，量法见 tools/art/measure_insect_rigs.gd）。
##   外框比这长的缩小，短的放大，放大最多 BODY_CEIL 倍（瓢虫这类圆滚滚的不至于比同档的虫身子大太多）。
##   身体不能缩得太小：不低于按身体长算的 BODY_FLOOR（主管定六成）；
##   但整只也不能撑满场地：外框最多是同档标准外框的 OUTLINE_CAP 倍，超过了宁可身体再小一点（只有盲蛛碰到这一条）。
const OUTLINE_REF := 1.45
const BODY_FLOOR := 0.6
const BODY_CEIL := 1.3
const OUTLINE_CAP := 1.8


## 骨架现在这个姿势下，各部件图四个角在骨架自己坐标里的外框（不看骨架本身的位置、旋转、缩放）。
static func box(rig: Node2D) -> Rect2:
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for sp in rig.find_children("*", "Sprite2D", true, false):
		if not sp.visible or sp.texture == null: continue
		var tf: Transform2D = sp.transform
		var p: Node = sp.get_parent()
		var shown := true
		while p != null and p != rig:
			if p is CanvasItem and not p.visible: shown = false
			if p is Node2D: tf = p.transform * tf
			p = p.get_parent()
		if not shown: continue
		var r: Rect2 = sp.get_rect()
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var q: Vector2 = tf * c
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y)); hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	return Rect2(lo, hi - lo) if lo.x < INF else Rect2()


## 量一次静止姿态的外框，记在骨架上（之后摆别的姿势不重量）。刚 setup 完、还没摆别的动作时调用。
static func measure(rig: Node2D) -> void:
	rig.pose("idle", 0.0)
	var b := box(rig)
	rig.set_meta("fit_longest", maxf(b.size.x, b.size.y))
	var far := 0.0
	for c in [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]: far = maxf(far, c.length())
	rig.set_meta("fit_reach", far)


## 静止姿态外框的最长边（骨架自己的单位）。
static func longest(rig: Node2D) -> float:
	if not rig.has_meta("fit_longest"): measure(rig)
	return float(rig.get_meta("fit_longest"))


## 静止姿态下离骨架原点最远的外框角有多远（骨架自己的单位）：整只转到任何方向都在这个半径里。
static func reach(rig: Node2D) -> float:
	if not rig.has_meta("fit_reach"): measure(rig)
	return float(rig.get_meta("fit_reach"))


## 相对“按身体长对齐”要再乘多少（1 是普通虫；长腿长触角的小于 1，圆滚滚的大于 1）。
static func factor(rig: Node2D) -> float:
	var body: float = maxf(1.0, rig.body_length())
	var ratio := longest(rig) / body
	if ratio <= 0.01: return 1.0
	var by_outline := OUTLINE_REF / ratio
	return minf(BODY_CEIL, maxf(by_outline, minf(BODY_FLOOR, OUTLINE_CAP * by_outline)))


## 这一档的虫体长该画 body_px 像素时，骨架的缩放。
static func scale_for(rig: Node2D, body_px: float) -> float:
	return body_px / maxf(1.0, rig.body_length()) * factor(rig)


## 这一档的虫体长该画 body_px 像素时，整只外框最长边画出来多少像素。
static func outline_px(rig: Node2D, body_px: float) -> float:
	return longest(rig) * scale_for(rig, body_px)
