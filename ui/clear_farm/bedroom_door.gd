extends Node2D
## 村民卧室的门（2026-11-16，规则 runtime/bedroom_doors.gd）：放在图块版室内图的摆设层里，按世界坐标 y 和人一起排前后。
## 只管画面：open 0 关、1 开，farm.gd 每帧按门口有没有人（主角进得去、村民）给 target，门在 OPEN_TIME 里开完、人走了停一下再关。
## 2026-11-16 用户看录像后改：门按各家装修分四种（障子、隔扇、木板门、洋式木门，表在 docs/art/村民卧室门_20261116.md），
## 每种画了开门三帧（assets/map_interior/doors/<种类>_<front|side>_<0 关|1 开一半|2 全开>.png，tools/art/prepare_bedroom_doors.py），
## 开门按帧换、关门倒放，不再挪图、淡入淡出。
## 正面门（横墙门洞 1×3 格）：先把门洞整条画成下面那间房的墙纸（同一张墙纸竖条，墙顶木线、墙面、踢脚和两边墙接上），
## 再把门（门框、门楣、门板）贴地画在墙面那两格上，门上方不再露地板。侧面门：竖墙那一格里只画门的正侧面。
const DOORS := "res://assets/map_interior/doors/"
const WALLS := "res://assets/map_format/interior/"
const OPEN_TIME := 0.25
const HOLD_TIME := 0.35   # 人走开后停一下再关
const W := 16.0
const FRAMES := 3

var face := "front"
var style := "shoji"
var wall := ""            # 门所在那面墙的墙纸（下面那间房的），正面门用
var decor_path := ""      # 门上挂饰贴图路径（缺图时不显示、不报错）
var decor_mount := "panel" # "panel" 挂门板上半（随门板滑走/转走），"lintel" 挂门楣下（短暖帘，人过掀开）
var display_size := Vector2.ZERO
var gap_height := 48.0    # 门洞高（世界单位）：正面门 3 格
var open := 0.0
var target := 0.0
var rattle := 0.0         # 推不开时晃一下
var _hold := 0.0
var _frames: Array = []
var _wall_tex: Texture2D
var _decor_tex: Texture2D


func _ready() -> void:
	for i in FRAMES:
		var p := "%s%s_%s_%d.png" % [DOORS, style, face, i]
		_frames.append(load(p) if ResourceLoader.exists(p) else null)
	var wp := WALLS + wall + ".png"
	if face == "front" and wall != "" and ResourceLoader.exists(wp): _wall_tex = load(wp)
	set_decor(decor_path, decor_mount)


## 设置或刷新门上挂饰；路径为空或文件不存在时清掉贴图、不报错。
func set_decor(path: String, mount: String = "panel") -> void:
	decor_path = path
	decor_mount = mount if mount in ["panel", "lintel"] else "panel"
	_decor_tex = load(path) if path != "" and ResourceLoader.exists(path) else null
	queue_redraw()


func has_decor() -> bool:
	return _decor_tex != null


## 这一帧画第几张（0 关、1 开一半、2 全开）。
func frame_index() -> int:
	return clampi(int(round(open * float(FRAMES - 1))), 0, FRAMES - 1)


## 每帧调：want 门口有人要过。返回这一帧门的状态变化："opened" 刚开始开、"closed" 刚关上、"" 没变。
func step(delta: float, want: bool) -> String:
	var was := target
	if want:
		target = 1.0
		_hold = HOLD_TIME
	else:
		_hold -= delta
		if _hold <= 0.0: target = 0.0
	var before := frame_index()
	var before_open := open
	open = move_toward(open, target, delta / OPEN_TIME)
	if rattle > 0.0: rattle = maxf(0.0, rattle - delta)
	if frame_index() != before or rattle > 0.0: queue_redraw()
	if target > was: return "opened"
	if open == 0.0 and before_open > 0.0: return "closed"
	return ""


func push_locked() -> void:
	rattle = 0.3
	queue_redraw()


func _draw() -> void:
	var shake := sin(rattle * 70.0) * 0.5 if rattle > 0.0 else 0.0
	if face == "front" and _wall_tex != null:
		draw_texture_rect(_wall_tex, Rect2(-W / 2, -gap_height, W, gap_height), false)
	var idx := frame_index()
	var tex: Texture2D = _frames[idx] if idx < _frames.size() else null
	var door_size := Vector2(W, 30.0)
	if tex != null:
		door_size = display_size if display_size != Vector2.ZERO else tex.get_size() / 4.0   # 每世界单位 4 源像素
		draw_texture_rect(tex, Rect2(-door_size.x / 2 + shake, -door_size.y, door_size.x, door_size.y), false)
	if _decor_tex != null:
		var dr := decor_draw_rect(idx, door_size, shake)
		if dr.size.x > 0.0 and dr.size.y > 0.0:
			draw_texture_rect(_decor_tex, dr, false)


## 计算当前帧挂饰的世界坐标绘制框（返回空 Rect2 表示该帧隐藏，如拉门/平开门全开时）。
func decor_draw_rect(idx: int = -1, door_size: Vector2 = Vector2(W, 30.0), shake: float = 0.0) -> Rect2:
	if _decor_tex == null: return Rect2()
	if idx < 0: idx = frame_index()
	var ds := _decor_tex.get_size() / 4.0
	if ds.x <= 0.0 or ds.y <= 0.0: return Rect2()
	if face == "side":
		if decor_mount == "lintel":
			var lift := lerpf(1.0, 0.55, open)
			var h := ds.y * lift
			return Rect2(-ds.x * 0.5 + shake, -door_size.y + 3.0, ds.x, h)
		if idx >= FRAMES - 1: return Rect2()
		var side_x := -ds.x * 0.5 + shake + (1.0 if idx == 0 else 0.5)
		return Rect2(side_x, -door_size.y * 0.68 - ds.y * 0.5, ds.x, ds.y)
	if decor_mount == "lintel":
		var lift := lerpf(1.0, 0.55, open)
		var h := ds.y * lift
		return Rect2(-ds.x * 0.5 + shake, -door_size.y + 3.5, ds.x, h)
	if idx >= FRAMES - 1: return Rect2()
	var cy := -door_size.y * 0.62
	if idx == 0:
		return Rect2(-ds.x * 0.5 + shake, cy - ds.y * 0.5, ds.x, ds.y)
	if style in ["shoji", "fusuma"]:
		# 拉门向右侧滑进墙内，半开时挂饰跟着门板往右移
		return Rect2(door_size.x * 0.22 - ds.x * 0.5 + shake, cy - ds.y * 0.5, ds.x, ds.y)
	# 木板门、洋式木门左侧合页向内转开，半开时往左收窄
	var w := ds.x * 0.48
	return Rect2(-door_size.x * 0.24 - w * 0.5 + shake, cy - ds.y * 0.5, w, ds.y)
