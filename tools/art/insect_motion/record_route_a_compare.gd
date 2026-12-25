extends SceneTree
## 方向 1 + 方向 2 合体（2-Bone 接地 IK + 二阶弹簧惯性 + 2.5D 网格透视 + 蓄力顿帧）对比测试、分镜与对比视频工具。
## 用法：
##   校验：tools/godot/Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://tools/art/insect_motion/record_route_a_compare.gd -- mode=verify
##   分镜：tools/godot/Godot_v4.6.3-stable_win64_console.exe --path . --rendering-method gl_compatibility --position -6000,-6000 --script res://tools/art/insect_motion/record_route_a_compare.gd -- mode=storyboard
##   视频：tools/godot/Godot_v4.6.3-stable_win64_console.exe --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720 --write-movie reports/insect_alive_demo_20261202/stag_alive_compare.avi --fixed-fps 30 --script res://tools/art/insect_motion/record_route_a_compare.gd -- mode=video

const Rig = preload("res://ui/components/insect_rig.gd")
const Alive = preload("res://ui/components/insect_alive.gd")
const RigMoves = preload("res://ui/battle/rig_moves.gd")
const MoveCurves = preload("res://ui/battle/move_curves.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")

const STAG_RIG := "res://assets/items/insect_parts_v3/insect_v3_003_rig.json"
const OUT_DIR := "res://reports/insect_alive_demo_20261202/"
const VIEW := Vector2(1280, 720)
const FPS := 30.0
const RIG_PX := 230.0

## 多动作演示序列：覆盖真实地面位移踩地、急停惯性、2.5D 爆发招式、翻身飞行与 0.35x 慢放特写。
const TIMELINE := [
	# 第一幕：真实走位、转弯与急停（左右在同一地面网格移动，直接对比冰面漂移 vs 脚底踩死地面）
	{"act": "第一幕 · 真实踩地走位、压弯与急停", "title": "原地待机呼吸 (idle)", "action": "idle", "dur": 0.60, "speed": 1.0, "motion": "static", "p0": [-41.0, 56.0], "p1": [-41.0, 56.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": true},
	{"act": "第一幕 · 真实踩地走位、压弯与急停", "title": "直线爬行：观察脚尖踩死网格不打滑 (crawl)", "action": "crawl", "dur": 1.35, "speed": 1.0, "motion": "line", "p0": [-41.0, 56.0], "p1": [-41.0, -56.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": true},
	{"act": "第一幕 · 真实踩地走位、压弯与急停", "title": "弧线右转弯 + 车身向内压弯 (crawl + roll)", "action": "crawl", "dur": 1.25, "speed": 1.0, "motion": "arc_top", "p0": [-41.0, -56.0], "p1": [41.0, -56.0], "h0": 0.0, "h1": PI, "turn": 0.85, "look0": 0.0, "look1": 22.0, "loop": true},
	{"act": "第一幕 · 真实踩地走位、压弯与急停", "title": "急刹站稳：惯性前倾 + 触角甩动回弹 (brake)", "action": "idle", "dur": 0.70, "speed": 1.0, "motion": "static", "p0": [41.0, -56.0], "p1": [41.0, -56.0], "h0": PI, "h1": PI, "turn": 0.0, "look0": 22.0, "look1": 0.0, "loop": true},
	{"act": "第一幕 · 真实踩地走位、压弯与急停", "title": "贴地极速冲刺 (dash)", "action": "dash", "dur": 0.85, "speed": 1.0, "motion": "line", "p0": [41.0, -56.0], "p1": [41.0, 56.0], "h0": PI, "h1": PI, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": true},
	{"act": "第一幕 · 真实踩地走位、压弯与急停", "title": "弧线回正至擂台中心 (crawl + turn)", "action": "crawl", "dur": 1.25, "speed": 1.0, "motion": "arc_bot", "p0": [41.0, 56.0], "p1": [-41.0, 56.0], "h0": PI, "h1": TAU, "turn": 0.85, "look0": 0.0, "look1": 0.0, "loop": true},
	{"act": "第一幕 · 真实踩地走位、压弯与急停", "title": "归位中央并站稳 (crawl -> idle)", "action": "crawl", "dur": 0.75, "speed": 1.0, "motion": "line", "p0": [-41.0, 56.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": -0.25, "look0": 0.0, "look1": 0.0, "loop": true},

	# 第二幕：2.5D 立体威吓与爆发招式连段
	{"act": "第二幕 · 2.5D 立体透视与蓄力爆发招式", "title": "26° 立体抬身威吓 + 弹簧盯敌 (threat)", "action": "threat", "dur": 1.15, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 26.0, "look1": -26.0, "loop": false},
	{"act": "第二幕 · 2.5D 立体透视与蓄力爆发招式", "title": "招牌颚夹：-32° 铲地 -> 猛扑顿帧 -> +42° 抬举猛拧", "action": "stag_clamp", "dur": 1.05, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": -10.0, "look1": 0.0, "loop": false},
	{"act": "第二幕 · 2.5D 立体透视与蓄力爆发招式", "title": "受击立体仰倾 + 触角弹簧甩振 (hit)", "action": "hit", "dur": 0.60, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "第二幕 · 2.5D 立体透视与蓄力爆发招式", "title": "30° 侧倾压弯闪躲 (dodge)", "action": "dodge", "dur": 0.50, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "第二幕 · 2.5D 立体透视与蓄力爆发招式", "title": "蓄力顶撞：-38° 深蹲铲地 -> +36° 爆发挑飞 (butt)", "action": "butt", "dur": 0.80, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "第二幕 · 2.5D 立体透视与蓄力爆发招式", "title": "34° 昂首胜利亮相 (pose)", "action": "pose", "dur": 1.00, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": true},

	# 第三幕：翻倒、飞行与败退（验证腹面切换与飞行零穿帮）
	{"act": "第三幕 · 掀翻翻身 / 飞行 / 败退兼容", "title": "被掀翻翻滚 (toss)", "action": "toss", "dur": 0.60, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "第三幕 · 掀翻翻身 / 飞行 / 败退兼容", "title": "四脚朝天仰面蹬腿 (on_back · 自动切回原版腹面)", "action": "on_back", "dur": 0.85, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": true},
	{"act": "第三幕 · 掀翻翻身 / 飞行 / 败退兼容", "title": "借翅侧滚翻身 (right)", "action": "right", "dur": 0.78, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "第三幕 · 掀翻翻身 / 飞行 / 败退兼容", "title": "展翅起飞 -> 飞行 -> 落地 (takeoff/fly/land)", "action": "takeoff", "dur": 0.45, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "第三幕 · 掀翻翻身 / 飞行 / 败退兼容", "title": "空中高频振翅悬飞 (fly)", "action": "fly", "dur": 0.75, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": true},
	{"act": "第三幕 · 掀翻翻身 / 飞行 / 败退兼容", "title": "收翅落地踩稳 (land)", "action": "land", "dur": 0.48, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "第三幕 · 掀翻翻身 / 飞行 / 败退兼容", "title": "原地掉头 180° (about)", "action": "about", "dur": 0.85, "speed": 1.0, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": false},

	# 第四幕：0.35x 慢放看清 2.5D、接地 IK、蓄力顿帧与弹簧回弹
	{"act": "第四幕 · 0.35× 慢放细节特写", "title": "慢放爬行踩地 (crawl · 0.35x)", "action": "crawl", "dur": 0.85, "speed": 0.35, "motion": "line", "p0": [0.0, 34.0], "p1": [0.0, -24.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": true},
	{"act": "第四幕 · 0.35× 慢放细节特写", "title": "慢放急停：弹簧前倾 + 触角过冲 (brake · 0.35x)", "action": "idle", "dur": 0.42, "speed": 0.35, "motion": "static", "p0": [0.0, -24.0], "p1": [0.0, -24.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": true},
	{"act": "第四幕 · 0.35× 慢放细节特写", "title": "慢放招牌颚夹：铲地 / 顿帧 / 42° 立体抬举 (stag_clamp)", "action": "stag_clamp", "dur": 0.96, "speed": 0.35, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "第四幕 · 0.35× 慢放细节特写", "title": "慢放顶撞挑飞：-38° 低头铲地 -> +36° 挑飞 (butt)", "action": "butt", "dur": 0.72, "speed": 0.35, "motion": "static", "p0": [0.0, 4.0], "p1": [0.0, 4.0], "h0": 0.0, "h1": 0.0, "turn": 0.0, "look0": 0.0, "look1": 0.0, "loop": false},
]

const HORN_TIMELINE := [
	{"act": "常规倍速 · 大颚与俯仰/侧倾形变对比", "title": "26° 抬身威吓 + 甩头盯敌 (threat)", "action": "threat", "dur": 1.10, "speed": 1.0, "look0": 26.0, "look1": -26.0, "loop": false},
	{"act": "常规倍速 · 大颚与俯仰/侧倾形变对比", "title": "招牌颚夹：-32° 铲地 -> 顿帧 -> +42° 抬举猛拧 (stag_clamp)", "action": "stag_clamp", "dur": 1.05, "speed": 1.0, "look0": -10.0, "look1": 0.0, "loop": false},
	{"act": "常规倍速 · 大颚与俯仰/侧倾形变对比", "title": "受击立体仰倾 + 弹簧回弹 (hit)", "action": "hit", "dur": 0.65, "speed": 1.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "常规倍速 · 大颚与俯仰/侧倾形变对比", "title": "30° 大幅侧倾闪躲 (dodge)", "action": "dodge", "dur": 0.55, "speed": 1.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "常规倍速 · 大颚与俯仰/侧倾形变对比", "title": "蓄力顶撞：-38° 低头铲地 -> +36° 爆发挑飞 (butt)", "action": "butt", "dur": 0.85, "speed": 1.0, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "常规倍速 · 大颚与俯仰/侧倾形变对比", "title": "34° 昂首胜利亮相 (pose)", "action": "pose", "dur": 0.95, "speed": 1.0, "look0": 0.0, "look1": 0.0, "loop": true},
	{"act": "0.30× 慢放特写 · 逐帧看清夹子轮廓差异", "title": "慢放招牌颚夹：对比铲地压扁与抬举拉伸 (stag_clamp · 0.30x)", "action": "stag_clamp", "dur": 0.96, "speed": 0.30, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "0.30× 慢放特写 · 逐帧看清夹子轮廓差异", "title": "慢放顶撞挑飞：极深低头 vs 高抬头 (butt · 0.30x)", "action": "butt", "dur": 0.72, "speed": 0.30, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "0.30× 慢放特写 · 逐帧看清夹子轮廓差异", "title": "慢放 30° 侧倾闪躲：斜向透视压扁 vs 刚体夹角 (dodge · 0.30x)", "action": "dodge", "dur": 0.45, "speed": 0.30, "look0": 0.0, "look1": 0.0, "loop": false},
	{"act": "兼容校验 · 腹面翻倒自动退回原版贴图", "title": "四脚朝天仰面蹬腿 (on_back · 自动切回腹面)", "action": "on_back", "dur": 0.65, "speed": 1.0, "look0": 0.0, "look1": 0.0, "loop": true},
]

var _mode := "verify"
var _font: Font
var _v_checks := 0
var _v_failures := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var clean := str(arg).trim_prefix("--")
		if clean.begins_with("mode="):
			_mode = clean.substr(5)
	if Engine.get_write_movie_path() != "" and _mode == "verify":
		_mode = "video"
	_font = UiSkin.packed_font()
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	match _mode:
		"verify":
			_run_verify()
		"storyboard":
			await _run_storyboard()
			quit(0)
		"video":
			await _run_video()
			quit(0)
		"horn_storyboard":
			await _run_horn_storyboard()
			quit(0)
		"horn_video":
			await _run_horn_video()
			quit(0)
		_:
			printerr("未知 mode：", _mode)
			quit(1)


func _make_rig(enable_alive: bool, enable_curves: bool) -> Node2D:
	var rig := Rig.new()
	rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rig.setup({"rig": STAG_RIG})
	rig.blend_enabled = enable_alive
	rig.alive_enabled = enable_alive
	rig.curves_enabled = enable_curves
	if not enable_alive and rig._alive != null:
		rig._alive.reset(rig)
	return rig


func _check(ok: bool, msg: String) -> void:
	_v_checks += 1
	if not ok:
		_v_failures += 1
		printerr("FAIL: ", msg)


func _run_verify() -> void:
	_v_checks = 0
	_v_failures = 0

	var old_rig := _make_rig(false, false)
	var new_rig := _make_rig(true, true)
	root.add_child(old_rig)
	root.add_child(new_rig)

	# 1. JSON 启用 alive_rig 与曲线
	_check(new_rig.alive_enabled and new_rig._alive != null, "JSON 启用 alive_rig=true 并初始化 InsectAlive")
	_check(new_rig.blend_enabled and is_equal_approx(new_rig.blend_duration, 0.12), "JSON 启用 pose_blend=0.12")
	_check(is_equal_approx(new_rig._alive.cam_d, 880.0) and is_equal_approx(new_rig._alive.front_curve, 0.0) and not new_rig._alive.rigid_horns,
		"JSON 默认启用方案 A（alive_preset=soft_persp）")

	# 2. 精确 2-Bone IK 校验：可达目标下脚尖与目标误差 < 1px
	new_rig.pose("idle", 0.0)
	for key in new_rig.legs:
		var leg: Node2D = new_rig.legs[key]
		var knee: Node2D = leg.get_node("knee")
		var rf: Vector2 = leg.get_meta("rest_foot")
		var tgt: Vector2 = rf + Vector2(-10.0 * float(leg.get_meta("s", 1.0)), 14.0)
		Alive.solve_leg_ik(new_rig, leg, tgt, 0.0)
		var foot_local: Vector2 = leg.get_meta("foot")
		var shin: Vector2 = foot_local - knee.position
		var actual: Vector2 = new_rig.body.transform * new_rig.thorax.transform * leg.transform * knee.transform * shin
		var err: float = actual.distance_to(tgt)
		_check(err < 1.0, "2-Bone IK %s 脚尖精准命中目标 (err=%.3f px)" % [key, err])

	# 3. 2.5D 透视网格变形 + 方向光影检查（stag_clamp u=0.56 时 pitch=+42°）
	new_rig.pose("stag_clamp", 0.56 * 0.90)
	var jaw_poly: Polygon2D = new_rig.horns[-1].get_node_or_null("mesh_skin")
	var abd_poly: Polygon2D = new_rig.abdomen.get_node_or_null("mesh_skin")
	var jaw_skin: Sprite2D = new_rig.horns[-1].get_node("skin")
	_check(jaw_poly != null and jaw_poly.visible and abd_poly != null and abd_poly.visible, "42° 抬举时激活 2.5D mesh_skin")
	_check(jaw_skin.self_modulate.a < 0.01, "激活 mesh_skin 时原 Sprite2D self_modulate.a 透明")
	var max_jaw_col := 0.0
	for c in jaw_poly.vertex_colors: max_jaw_col = maxf(max_jaw_col, c.r)
	var min_abd_col := 2.0
	for c in abd_poly.vertex_colors: min_abd_col = minf(min_abd_col, c.r)
	_check(max_jaw_col > 1.08 and min_abd_col < 0.90, "3D 方向光影使抬起的大颚提亮(%.2f)且下沉的腹部变暗(%.2f)" % [max_jaw_col, min_abd_col])
	for pt in jaw_poly.polygon:
		_check(not is_nan(pt.x) and not is_nan(pt.y) and not is_inf(pt.x) and not is_inf(pt.y), "2.5D 网格顶点无 NaN/Inf")

	# 4. 二阶弹簧急停惯性超调检查
	new_rig.reset_blend()
	new_rig.position = Vector2(0, 100)
	for f in 10:
		new_rig.position.y -= 10.0
		new_rig.pose_blended("crawl", float(f) * 0.03, 0.03)
	# 急停！速度从 -333 px/s 突降至 0 -> 注入正加速度冲量到弹簧
	new_rig.pose_blended("idle", 0.30, 0.03)
	_check(absf(new_rig._alive.sp_ant_l.vel) > 1.0 or absf(new_rig._alive.sp_ant_l.val) > 0.1,
		"急刹时触角弹簧收到真实加速度冲量并产生超调摆动")

	# 5. 翻倒 ventral 保护：隐藏 mesh_skin、恢复 Sprite2D 腹面图、不压扁虫身
	new_rig.pose_blended("on_back", 0.5, 0.03)
	_check(new_rig.ventral and not jaw_poly.visible and jaw_skin.self_modulate.a > 0.99 and absf(new_rig.body.scale.x + 1.0) < 0.05,
		"翻倒时切回腹面原图并隐藏 2.5D 网格")

	# 6. 曲线资源全区间无 NaN
	for res_path in ["res://ui/battle/curves/stag_clamp.tres", "res://ui/battle/curves/stag_butt.tres"]:
		var res := ResourceLoader.load(res_path)
		_check(res != null, "加载曲线 " + res_path)
		for k in 101:
			var u := float(k) / 100.0
			new_rig.pose("stag_clamp" if "clamp" in res_path else "butt", u * float(res.length))
			_check(not is_nan(new_rig.body.position.y) and not is_nan(new_rig.body.scale.x), "%s u=%.2f 无 NaN" % [res_path, u])

	# 7. 方案 A（收透视 + 去弯折）与方案 B（夹子刚体 + 柔透视）对比校验
	var rig_w := _make_rig(true, true)
	var rig_a := _make_rig(true, true)
	var rig_b := _make_rig(true, true)
	rig_w._alive.apply_preset("wide")
	rig_a._alive.apply_preset("soft_persp")
	rig_b._alive.apply_preset("rigid_horns")
	root.add_child(rig_w)
	root.add_child(rig_a)
	root.add_child(rig_b)

	rig_w.pose("stag_clamp", 0.56 * 0.90)
	rig_a.pose("stag_clamp", 0.56 * 0.90)
	rig_b.pose("stag_clamp", 0.56 * 0.90)

	var jaw_poly_w: Polygon2D = rig_w.horns[-1].get_node_or_null("mesh_skin")
	var jaw_poly_a: Polygon2D = rig_a.horns[-1].get_node_or_null("mesh_skin")
	var jaw_skin_a: Sprite2D = rig_a.horns[-1].get_node("skin")
	_check(jaw_poly_a != null and jaw_poly_a.visible and jaw_skin_a.self_modulate.a < 0.01, "方案 A 抬举时启用大颚 mesh_skin")
	for pt_a in jaw_poly_a.polygon:
		_check(not is_nan(pt_a.x) and not is_nan(pt_a.y) and not is_inf(pt_a.x) and not is_inf(pt_a.y), "方案 A 顶点无 NaN/Inf")

	var jaw_to_body_w: Transform2D = Alive._to_ancestor(rig_w.horns[-1], rig_w.body) * jaw_poly_w.transform
	var jaw_to_body_a: Transform2D = Alive._to_ancestor(rig_a.horns[-1], rig_a.body) * jaw_poly_a.transform
	var span_w := _poly_span(jaw_poly_w.polygon, jaw_to_body_w)
	var span_a := _poly_span(jaw_poly_a.polygon, jaw_to_body_a)
	_check(span_a.y < span_w.y and span_a.x < span_w.x,
		"方案 A 收敛透视拉伸：body 空间跨度 (%.1f, %.1f) 小于广角版 (%.1f, %.1f)" % [span_a.x, span_a.y, span_w.x, span_w.y])

	var jaw_poly_b: Polygon2D = rig_b.horns[-1].get_node_or_null("mesh_skin")
	var jaw_skin_b: Sprite2D = rig_b.horns[-1].get_node("skin")
	var head_poly_b: Polygon2D = rig_b.head.get_node_or_null("mesh_skin")
	var horn_b: Node2D = rig_b.horns[-1]
	_check(jaw_poly_b != null and not jaw_poly_b.visible and jaw_skin_b.self_modulate.a > 0.99, "方案 B 抬举时大颚保持刚体贴图而非 mesh_skin")
	_check(jaw_skin_b.self_modulate.r > 1.02, "方案 B 抬举时刚体大颚同步定向提亮 (%.2f)" % jaw_skin_b.self_modulate.r)
	_check(head_poly_b != null and head_poly_b.visible, "方案 B 头部仍保持 2.5D 透视变形")
	_check(absf(absf(horn_b.scale.x) - absf(horn_b.scale.y)) < 0.001, "方案 B 刚体大颚保持严格等比缩放 (%.3f, %.3f)" % [horn_b.scale.x, horn_b.scale.y])

	for k in 30:
		rig_b.pose_blended("stag_clamp", float(k) * 0.03, 0.03)
	_check(absf(horn_b.scale.y) < 1.20, "方案 B 连续 30 帧 pose_blended 无大颚缩放累乘发散 (%.3f)" % horn_b.scale.y)

	rig_b.pose_blended("on_back", 0.5, 0.03)
	_check(absf(horn_b.scale.y - 1.0) < 0.001 and jaw_skin_b.self_modulate.is_equal_approx(Color.WHITE),
		"方案 B 翻倒后完整还原大颚缩放与颜色 (scale=%.3f)" % horn_b.scale.y)

	# 8. 图层树序锁定与颈部贴合检查
	for m in new_rig._alive._meshes:
		var m_poly: Polygon2D = m.poly
		var m_skin: Sprite2D = m.skin
		_check(m_poly.get_index() == m_skin.get_index() + 1 and m_poly.z_index == m_skin.z_index,
			"%s mesh_skin 紧贴原 skin 树序且 z_index 一致" % str((m.part as Node).name))
	var thorax_poly: Polygon2D = new_rig.thorax.get_node("mesh_skin")
	var thorax_skin: Sprite2D = new_rig.thorax.get_node("skin")
	_check((thorax_poly.get_index() < new_rig.head.get_index()) == (thorax_skin.get_index() < new_rig.head.get_index()),
		"thorax mesh_skin 与 skin 相对 head 的绘制先后完全一致")
	new_rig.reset_blend()
	new_rig.pose("stag_clamp", 0.56 * 0.90)
	var head_rest_y: float = (new_rig.head.get_meta("rest") as Vector2).y
	_check(new_rig.head.position.y - head_rest_y >= -5.5,
		"42° 抬举时头部前探偏移 (%.2f px) 不脱节" % (new_rig.head.position.y - head_rest_y))

	rig_w.queue_free()
	rig_a.queue_free()
	rig_b.queue_free()
	old_rig.queue_free()
	new_rig.queue_free()
	print("INSECT_ALIVE_VERIFY %d checks, %d failures" % [_v_checks, _v_failures])
	quit(1 if _v_failures > 0 else 0)


static func _poly_span(pts: PackedVector2Array, xf: Transform2D) -> Vector2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in pts:
		var q: Vector2 = xf * p
		lo.x = minf(lo.x, q.x)
		lo.y = minf(lo.y, q.y)
		hi.x = maxf(hi.x, q.x)
		hi.y = maxf(hi.y, q.y)
	return hi - lo


class StoryboardRowBg extends Node2D:
	var label_w := 220
	var cell := 210
	var frames := 8
	var show_grid := false
	var foot_markers := [] ## [[cell_idx, Vector2_world, planted_bool], ...]

	func _draw() -> void:
		var w := float(label_w + frames * cell)
		var h := float(cell)
		draw_rect(Rect2(0, 0, w, h), Color("efe6cf"))
		draw_rect(Rect2(label_w - 2, 0, 2, h), Color("d5c7a7"))
		draw_rect(Rect2(0, h - 2, w, 2), Color("d5c7a7"))
		for k in frames:
			var x0 := float(label_w + k * cell)
			draw_line(Vector2(x0, 0), Vector2(x0, h), Color("dfd3b8"), 1.0)
			if show_grid:
				for gy in range(44, int(h), 26):
					draw_line(Vector2(x0 + 8, float(gy)), Vector2(x0 + cell - 8, float(gy)), Color(0.55, 0.45, 0.30, 0.28), 1.0)
				for gx in range(28, int(cell), 34):
					draw_line(Vector2(x0 + float(gx), 28), Vector2(x0 + float(gx), h - 8), Color(0.55, 0.45, 0.30, 0.18), 1.0)
		for m in foot_markers:
			var pt: Vector2 = m[1]
			var planted: bool = m[2]
			var col := Color(0.18, 0.65, 0.42, 0.85) if planted else Color(0.90, 0.56, 0.15, 0.85)
			draw_circle(pt, 4.0, col)


func _run_storyboard() -> void:
	const LABEL := 220
	const CELL := 210
	const FRAMES := 8
	root.size = Vector2i(LABEL + FRAMES * CELL, CELL)

	var bg := StoryboardRowBg.new()
	bg.label_w = LABEL; bg.cell = CELL; bg.frames = FRAMES
	root.add_child(bg)

	var label := Label.new(); label.position = Vector2(12, 34); label.size = Vector2(LABEL - 22, CELL - 44)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _font != null: label.add_theme_font_override("font", _font)
	label.add_theme_color_override("font_color", Color("3a2f25")); label.add_theme_font_size_override("font_size", 16)
	root.add_child(label)

	var rigs := []
	var marks := []
	for k in FRAMES:
		var rig := _make_rig(false, false)
		root.add_child(rig)
		rig.position = Vector2(LABEL + (k + 0.5) * CELL, CELL * 0.63)
		rig.z_index = 10
		rig.scale = Vector2.ONE * (CELL * 0.38) / rig.body_length()
		rigs.append(rig)
		var mark := Label.new()
		mark.position = Vector2(LABEL + k * CELL + 6, 6)
		if _font != null: mark.add_theme_font_override("font", _font)
		mark.add_theme_color_override("font_color", Color("6d5a47")); mark.add_theme_font_size_override("font_size", 13)
		root.add_child(mark)
		marks.append(mark)

	var clamp_us := [0.00, 0.24, 0.32, 0.38, 0.43, 0.56, 0.81, 0.90]
	var clamp_notes := ["起势", "铲地蓄力", "发力前", "扑咬顿帧", "抬举起势", "42°抬举", "侧倾甩抛", "砸地回弹"]

	var sheet := Image.create(root.size.x, 4 * CELL, false, Image.FORMAT_RGBA8)
	for row_idx in 4:
		bg.show_grid = row_idx >= 2
		bg.foot_markers.clear()
		match row_idx:
			0:
				label.text = "1. 旧版 stag_clamp\n（纯 2D 平面缩放，脚随身飘）"
				for k in FRAMES:
					var rig = rigs[k]
					rig.reset_blend(); rig.blend_enabled = false; rig.alive_enabled = false; rig.curves_enabled = false
					rig.position = Vector2(LABEL + (k + 0.5) * CELL, CELL * 0.63)
					rig.pose("stag_clamp", float(clamp_us[k]) * 0.90)
					marks[k].text = "u=%.2f %s" % [clamp_us[k], clamp_notes[k]]
			1:
				label.text = "2. 新版 stag_clamp\n（-32°铲地 / +42°立体透视与高光 / ±30°侧倾）"
				for k in FRAMES:
					var rig = rigs[k]
					rig.reset_blend(); rig.blend_enabled = true; rig.alive_enabled = true; rig.curves_enabled = true
					rig.position = Vector2(LABEL + (k + 0.5) * CELL, CELL * 0.63)
					rig.pose("stag_clamp", float(clamp_us[k]) * 0.90)
					marks[k].text = "u=%.2f %s" % [clamp_us[k], clamp_notes[k]]
			2:
				label.text = "3. 旧版移动位移（crawl）\n（参考网格上脚底打滑漂移）"
				for k in FRAMES:
					var rig = rigs[k]
					rig.reset_blend(); rig.blend_enabled = false; rig.alive_enabled = false; rig.curves_enabled = false
					rig.position = Vector2(LABEL + (k + 0.5) * CELL, CELL * 0.72 - float(k) * 7.5)
					rig.pose("crawl", float(k) * 0.08)
					marks[k].text = "t=%.2fs" % (float(k) * 0.08)
			3:
				label.text = "4. 新版移动踩地（2-Bone IK）\n（绿点=脚尖钉死网格不打滑，橙点=迈步抬脚）"
				for k in FRAMES:
					var rig = rigs[k]
					rig.reset_blend(); rig.blend_enabled = true; rig.alive_enabled = true; rig.curves_enabled = true
					rig.position = Vector2(LABEL + (k + 0.5) * CELL, CELL * 0.72)
					rig.pose_blended("crawl", 0.0, 0.04)
					for step_i in range(1, k + 1):
						rig.position.y -= 7.5
						rig.pose_blended("crawl", float(step_i) * 0.08, 0.08)
					for fp in rig._alive.get_foot_world_positions(rig):
						bg.foot_markers.append([k, fp.pos, fp.planted])
					marks[k].text = "t=%.2fs" % (float(k) * 0.08)

		bg.queue_redraw()
		for _w in 3:
			await process_frame
		var img := root.get_texture().get_image()
		sheet.blit_rect(img, Rect2i(0, 0, root.size.x, CELL), Vector2i(0, row_idx * CELL))

	var out_png := OUT_DIR + "stag_alive_storyboard.png"
	sheet.save_png(out_png)
	print("Saved storyboard: ", out_png)


class CompareStage extends Node2D:
	var progress := 0.0
	var total_progress := 0.0
	var switch_flash := 0.0
	var blend_active := false
	var curve_active := false
	var is_25d := false
	var foot_markers := [] ## [{pos, planted}]

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color("231d17"))
		draw_rect(Rect2(Vector2(18, 94), Vector2(610, 562)), Color("efe6cf"))
		draw_rect(Rect2(Vector2(652, 94), Vector2(610, 562)), Color("efe6cf"))
		draw_rect(Rect2(Vector2(18, 94), Vector2(610, 562)), Color("9e8768"), false, 3.0)
		draw_rect(Rect2(Vector2(652, 94), Vector2(610, 562)), Color("2f8264"), false, 3.0)

		# 左右比武垫与地面参考网格（直接映出“脚有没有踩死地面”）
		for cx in [323.0, 957.0]:
			var c := Vector2(cx, 396.0)
			draw_circle(c, 204.0, Color("d8c7a3"))
			for off in range(-150, 180, 50):
				var half := sqrt(maxf(0.0, 200.0 * 200.0 - float(off * off)))
				draw_line(Vector2(cx - half, c.y + float(off)), Vector2(cx + half, c.y + float(off)), Color(0.55, 0.44, 0.30, 0.28), 1.5)
				draw_line(Vector2(cx + float(off), c.y - half), Vector2(cx + float(off), c.y + half), Color(0.55, 0.44, 0.30, 0.28), 1.5)
			draw_arc(c, 204.0, 0.0, TAU, 72, Color("9d8560"), 4.0)

		# 右侧脚底落点微标（绿=踩死在地上，橙=正在抬脚迈步）
		for fm in foot_markers:
			var col := Color(0.16, 0.68, 0.44, 0.85) if bool(fm.planted) else Color(0.92, 0.56, 0.14, 0.90)
			draw_circle(fm.pos, 5.0, col)
			draw_arc(fm.pos, 7.5, 0.0, TAU, 16, col, 1.5)

		# 顶部标题与进度
		draw_rect(Rect2(0, 0, VIEW.x, 82), Color("18130f"))
		draw_rect(Rect2(24, 72, VIEW.x - 48, 5), Color("3c3329"))
		draw_rect(Rect2(24, 72, (VIEW.x - 48) * clampf(progress, 0.0, 1.0), 5), Color("e6a947"))

		# 底部进度
		draw_rect(Rect2(0, VIEW.y - 46, VIEW.x, 46), Color("18130f"))
		draw_rect(Rect2(24, VIEW.y - 14, VIEW.x - 48, 6), Color("3c3329"))
		draw_rect(Rect2(24, VIEW.y - 14, (VIEW.x - 48) * clampf(total_progress, 0.0, 1.0), 6), Color("68c49a"))

		if switch_flash > 0.0:
			draw_rect(Rect2(Vector2(980, 16), Vector2(276, 44)), Color(0.86, 0.34, 0.24, 0.92))
		var left_badge := Color(0.82, 0.32, 0.24, 0.95) if switch_flash > 0.0 else Color("5c4b3b")
		draw_rect(Rect2(Vector2(42, 606), Vector2(562, 38)), left_badge)
		var right_badge := Color("217a58") if is_25d else (Color("b57b24") if curve_active else (Color("2f8264") if blend_active else Color("3a5a4e")))
		draw_rect(Rect2(Vector2(676, 606), Vector2(562, 38)), right_badge)


func _make_label(text: String, pos: Vector2, sz: int, col: Color, w: float = 600.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(w, 44)
	l.horizontal_alignment = align as HorizontalAlignment
	if _font != null: l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _sample_motion(seg: Dictionary, u: float) -> Array:
	var mode: String = str(seg.get("motion", "static"))
	var p0 := Vector2(float(seg.p0[0]), float(seg.p0[1]))
	var p1 := Vector2(float(seg.p1[0]), float(seg.p1[1]))
	var h0: float = float(seg.h0)
	var h1: float = float(seg.h1)
	if mode == "arc_top":
		var a := PI + PI * u
		var pos := Vector2(41.0 * cos(a), -56.0 + 41.0 * sin(a))
		return [pos, lerpf(h0, h1, u)]
	if mode == "arc_bot":
		var a2 := PI * u
		var pos2 := Vector2(41.0 * cos(a2), 56.0 + 41.0 * sin(a2))
		return [pos2, lerpf(h0, h1, u)]
	return [p0.lerp(p1, u), lerpf(h0, h1, u)]


func _run_video() -> void:
	root.size = Vector2i(VIEW)
	var stage := CompareStage.new()
	root.add_child(stage)

	var left_center := Vector2(323.0, 396.0)
	var right_center := Vector2(957.0, 396.0)

	var old_rig := _make_rig(false, false)
	var new_rig := _make_rig(true, true)
	old_rig.z_index = 10
	new_rig.z_index = 10
	var s: float = RIG_PX / old_rig.body_length()
	old_rig.scale = Vector2.ONE * s
	new_rig.scale = Vector2.ONE * s
	stage.add_child(old_rig)
	stage.add_child(new_rig)

	var lbl_act := _make_label("", Vector2(24, 8), 16, Color("e6c88a"), 920.0)
	var lbl_title := _make_label("", Vector2(24, 32), 25, Color("fff7e6"), 920.0)
	var lbl_switch := _make_label("动作切换！", Vector2(980, 21), 22, Color.WHITE, 276.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_left_hdr := _make_label("旧版（硬切 + 2D 纸片 + 脚底随身飘）", Vector2(34, 106), 21, Color("4a3728"), 578.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_right_hdr := _make_label("新版（2-Bone 接地 IK + 弹簧惯性 + 2.5D 透视）", Vector2(668, 106), 21, Color("194f39"), 578.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_left_stat := _make_label("", Vector2(42, 611), 17, Color("fff7e6"), 562.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_right_stat := _make_label("", Vector2(676, 611), 17, Color("fff7e6"), 562.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_footer := _make_label("", Vector2(24, VIEW.y - 44), 16, Color("d7ccb8"), VIEW.x - 48.0)

	for l in [lbl_act, lbl_title, lbl_switch, lbl_left_hdr, lbl_right_hdr, lbl_left_stat, lbl_right_stat, lbl_footer]:
		l.z_index = 20
		stage.add_child(l)

	var total_video_sec := 0.0
	for seg in TIMELINE:
		total_video_sec += float(seg.dur) / float(seg.speed)

	var elapsed_video := 0.0
	var anim_clock := 0.0
	var dt_frame := 1.0 / FPS

	for seg_idx in TIMELINE.size():
		var seg: Dictionary = TIMELINE[seg_idx]
		var action := str(seg.action)
		var dur := float(seg.dur)
		var spd := float(seg.speed)
		var seg_video_dur := dur / spd
		var frames := maxi(1, int(round(seg_video_dur * FPS)))
		var is_curve_move := action in ["stag_clamp", "pinch", "butt", "shove"]

		lbl_act.text = "%s（%d / %d）" % [str(seg.act), seg_idx + 1, TIMELINE.size()]
		lbl_title.text = "当前动作：" + str(seg.title)

		for f in frames:
			var seg_u := float(f) / float(maxi(1, frames - 1))
			var step := dt_frame * spd
			var action_t := f * step
			var switch_age := float(f) * dt_frame
			anim_clock += step
			elapsed_video += dt_frame

			var mv := _sample_motion(seg, seg_u)
			var off_pos: Vector2 = mv[0]
			var heading: float = float(mv[1])
			old_rig.position = left_center + off_pos
			new_rig.position = right_center + off_pos
			old_rig.rotation = heading
			new_rig.rotation = heading
			new_rig.set_meta("alive_world_pos", new_rig.position)

			var look_deg := lerpf(float(seg.look0), float(seg.look1), seg_u)
			for r in [old_rig, new_rig]:
				r.set_meta("turn", float(seg.turn))
				r.set_meta("look", look_deg)

			var sample_t := anim_clock if bool(seg.loop) else action_t
			old_rig.pose(action, sample_t)
			new_rig.pose_blended(action, sample_t, step)

			stage.foot_markers = new_rig._alive.get_foot_world_positions(new_rig) if new_rig._alive != null else []
			stage.progress = float(f + 1) / float(frames)
			stage.total_progress = elapsed_video / maxf(total_video_sec, 0.01)
			stage.switch_flash = clampf(1.0 - switch_age / 0.25, 0.0, 1.0) if seg_idx > 0 and switch_age < 0.25 else 0.0
			stage.blend_active = new_rig.is_blending()
			stage.curve_active = is_curve_move
			stage.is_25d = new_rig._alive != null and (absf(new_rig._alive.sp_pitch.val) > 6.0 or absf(new_rig._alive.sp_roll.val) > 6.0)
			stage.queue_redraw()

			lbl_switch.visible = stage.switch_flash > 0.0
			lbl_left_stat.text = "[硬切] 无过渡：第 1 帧瞬间跳变" if stage.switch_flash > 0.0 else ("旧版 2D 放大缩扁（无透视、脚随身飘）" if is_curve_move else "常规 2D（脚底随身体漂移）")

			if new_rig.ventral or action in ["toss", "on_back", "right", "takeoff", "fly", "land"]:
				lbl_right_stat.text = "[兼容] 腹面翻倒/飞行自动切回原版贴图"
			elif stage.is_25d:
				lbl_right_stat.text = "[2.5D+IK] 俯仰 %+.0f° 侧倾 %+.0f° | 足底钉地" % [new_rig._alive.sp_pitch.val, new_rig._alive.sp_roll.val]
			elif str(seg.motion) != "static":
				lbl_right_stat.text = "[IK步态] 绿点=足底锁地不打滑 · 橙点=三足抬腿迈步"
			else:
				lbl_right_stat.text = "[弹簧惯性] 急停回弹 + 触角甩振 + 足底钉地"

			lbl_footer.text = "同步控制：锹形虫 (insect_v3_003)   |   倍速：%.2fx   |   时间：%.1fs / %.1fs" % [spd, elapsed_video, total_video_sec]
			await process_frame

	print("Recorded alive comparison video for segments: ", TIMELINE.size())


func _run_horn_storyboard() -> void:
	const LABEL := 240
	const CELL := 225
	const FRAMES := 8
	root.size = Vector2i(LABEL + FRAMES * CELL, CELL)

	var bg := StoryboardRowBg.new()
	bg.label_w = LABEL
	bg.cell = CELL
	bg.frames = FRAMES
	root.add_child(bg)

	var label := Label.new()
	label.position = Vector2(14, 38)
	label.size = Vector2(LABEL - 24, CELL - 50)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _font != null: label.add_theme_font_override("font", _font)
	label.add_theme_color_override("font_color", Color("3a2f25"))
	label.add_theme_font_size_override("font_size", 16)
	root.add_child(label)

	var rigs := []
	var marks := []
	for k in FRAMES:
		var rig := _make_rig(true, true)
		root.add_child(rig)
		rig.position = Vector2(LABEL + (k + 0.5) * CELL, CELL * 0.67)
		rig.z_index = 10
		rig.scale = Vector2.ONE * (CELL * 0.35) / rig.body_length()
		rigs.append(rig)
		var mark := Label.new()
		mark.position = Vector2(LABEL + k * CELL + 8, 6)
		if _font != null: mark.add_theme_font_override("font", _font)
		mark.add_theme_color_override("font_color", Color("6d5a47"))
		mark.add_theme_font_size_override("font_size", 13)
		root.add_child(mark)
		marks.append(mark)

	var clamp_us := [0.00, 0.24, 0.32, 0.38, 0.43, 0.56, 0.81, 0.90]
	var clamp_notes := ["起势", "铲地蓄力", "发力前", "扑咬顿帧", "抬举起势", "42°抬举", "侧倾甩抛", "砸地回弹"]
	var row_titles := [
		"1. 原 2.5D\n（广角 460 + 前段弯折）",
		"2. 方案 A\n（收透视 880 + 去弯折）",
		"3. 方案 B\n（夹子刚体 + 柔透视 880）",
	]
	var row_presets := ["wide", "soft_persp", "rigid_horns"]

	var sheet := Image.create(root.size.x, 3 * CELL, false, Image.FORMAT_RGBA8)
	for row_idx in 3:
		bg.show_grid = false
		bg.foot_markers.clear()
		label.text = row_titles[row_idx]
		var preset: String = row_presets[row_idx]
		for k in FRAMES:
			var rig = rigs[k]
			rig.reset_blend()
			rig.blend_enabled = true
			rig.alive_enabled = true
			rig.curves_enabled = true
			rig._alive.apply_preset(preset)
			rig.position = Vector2(LABEL + (k + 0.5) * CELL, CELL * 0.67)
			rig.pose("stag_clamp", float(clamp_us[k]) * 0.90)
			marks[k].text = "u=%.2f %s" % [clamp_us[k], clamp_notes[k]]

		bg.queue_redraw()
		for _w in 3:
			await process_frame
		var img := root.get_texture().get_image()
		sheet.blit_rect(img, Rect2i(0, 0, root.size.x, CELL), Vector2i(0, row_idx * CELL))

	var out_png := OUT_DIR + "stag_horn_modes_storyboard.png"
	sheet.save_png(out_png)
	print("Saved horn modes storyboard: ", out_png)


class HornCompareStage extends Node2D:
	var progress := 0.0
	var total_progress := 0.0
	var is_ventral := false
	var is_25d := false
	var foot_markers := [] ## [{pos, planted}]

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color("231d17"))
		var centers := [218.0, 640.0, 1062.0]
		var borders := [Color("9e8768"), Color("2e6e9e"), Color("2f8264")]
		for i in 3:
			var cx: float = centers[i]
			var rect := Rect2(Vector2(cx - 202.0, 94.0), Vector2(404.0, 562.0))
			draw_rect(rect, Color("efe6cf"))
			draw_rect(rect, borders[i], false, 3.0)
			var c := Vector2(cx, 398.0)
			draw_circle(c, 170.0, Color("d8c7a3"))
			for off in range(-135, 180, 45):
				var half := sqrt(maxf(0.0, 166.0 * 166.0 - float(off * off)))
				draw_line(Vector2(cx - half, c.y + float(off)), Vector2(cx + half, c.y + float(off)), Color(0.55, 0.44, 0.30, 0.26), 1.5)
				draw_line(Vector2(cx + float(off), c.y - half), Vector2(cx + float(off), c.y + half), Color(0.55, 0.44, 0.30, 0.26), 1.5)
			draw_arc(c, 170.0, 0.0, TAU, 64, Color("9d8560"), 3.5)

		for fm in foot_markers:
			var col := Color(0.16, 0.68, 0.44, 0.85) if bool(fm.planted) else Color(0.92, 0.56, 0.14, 0.90)
			draw_circle(fm.pos, 4.5, col)
			draw_arc(fm.pos, 7.0, 0.0, TAU, 16, col, 1.5)

		draw_rect(Rect2(0, 0, VIEW.x, 82), Color("18130f"))
		draw_rect(Rect2(24, 72, VIEW.x - 48, 5), Color("3c3329"))
		draw_rect(Rect2(24, 72, (VIEW.x - 48) * clampf(progress, 0.0, 1.0), 5), Color("e6a947"))

		draw_rect(Rect2(0, VIEW.y - 46, VIEW.x, 46), Color("18130f"))
		draw_rect(Rect2(24, VIEW.y - 14, VIEW.x - 48, 6), Color("3c3329"))
		draw_rect(Rect2(24, VIEW.y - 14, (VIEW.x - 48) * clampf(total_progress, 0.0, 1.0), 6), Color("68c49a"))

		draw_rect(Rect2(Vector2(944, 18), Vector2(312, 42)), Color("2c241d"))
		var badge_cols := [
			Color("5c4b3b"),
			Color("2e6e9e"),
			Color("3a5a4e") if is_ventral else (Color("217a58") if is_25d else Color("2f8264")),
		]
		for i in 3:
			draw_rect(Rect2(Vector2(centers[i] - 186.0, 606.0), Vector2(372.0, 38.0)), badge_cols[i])


func _run_horn_video() -> void:
	root.size = Vector2i(VIEW)
	var stage := HornCompareStage.new()
	root.add_child(stage)

	var centers := [218.0, 640.0, 1062.0]
	var presets := ["wide", "soft_persp", "rigid_horns"]
	var col_rigs := []
	for i in 3:
		var rig := _make_rig(true, true)
		rig._alive.apply_preset(presets[i])
		rig.z_index = 10
		rig.scale = Vector2.ONE * (215.0 / rig.body_length())
		rig.position = Vector2(centers[i], 398.0)
		stage.add_child(rig)
		col_rigs.append(rig)

	var lbl_act := _make_label("", Vector2(24, 8), 16, Color("e6c88a"), 900.0)
	var lbl_title := _make_label("", Vector2(24, 32), 24, Color("fff7e6"), 900.0)
	var lbl_ang := _make_label("", Vector2(944, 24), 19, Color("ffe2a8"), 312.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_hdr_l := _make_label("旧 2.5D（广角 460 + 弯折）", Vector2(24, 104), 19, Color("4a3728"), 388.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_hdr_m := _make_label("方案 A：收透视 + 去弯折", Vector2(446, 104), 19, Color("1d4a6e"), 388.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_hdr_r := _make_label("方案 B：夹子刚体 + 柔透视", Vector2(868, 104), 19, Color("194f39"), 388.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_b_l := _make_label("", Vector2(32, 612), 16, Color("fff7e6"), 372.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_b_m := _make_label("", Vector2(454, 612), 16, Color("fff7e6"), 372.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_b_r := _make_label("", Vector2(876, 612), 16, Color("fff7e6"), 372.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_footer := _make_label("", Vector2(24, VIEW.y - 44), 16, Color("d7ccb8"), VIEW.x - 48.0)

	for l in [lbl_act, lbl_title, lbl_ang, lbl_hdr_l, lbl_hdr_m, lbl_hdr_r, lbl_b_l, lbl_b_m, lbl_b_r, lbl_footer]:
		l.z_index = 20
		stage.add_child(l)

	var total_video_sec := 0.0
	for seg in HORN_TIMELINE:
		total_video_sec += float(seg.dur) / float(seg.speed)

	var elapsed_video := 0.0
	var anim_clock := 0.0
	var dt_frame := 1.0 / FPS

	for seg_idx in HORN_TIMELINE.size():
		var seg: Dictionary = HORN_TIMELINE[seg_idx]
		var action := str(seg.action)
		var dur := float(seg.dur)
		var spd := float(seg.speed)
		var seg_video_dur := dur / spd
		var frames := maxi(1, int(round(seg_video_dur * FPS)))

		lbl_act.text = "%s（%d / %d）" % [str(seg.act), seg_idx + 1, HORN_TIMELINE.size()]
		lbl_title.text = "当前动作：" + str(seg.title)

		for f in frames:
			var seg_u := float(f) / float(maxi(1, frames - 1))
			var step := dt_frame * spd
			var action_t := f * step
			anim_clock += step
			elapsed_video += dt_frame

			var look_deg := lerpf(float(seg.look0), float(seg.look1), seg_u)
			var sample_t := anim_clock if bool(seg.loop) else action_t
			var all_marks := []
			for i in 3:
				var rig = col_rigs[i]
				rig.position = Vector2(centers[i], 398.0)
				rig.set_meta("alive_world_pos", rig.position)
				rig.set_meta("look", look_deg)
				rig.pose_blended(action, sample_t, step)
				for fp in rig._alive.get_foot_world_positions(rig):
					all_marks.append(fp)

			var ref_rig = col_rigs[2]
			var p_deg: float = ref_rig._alive.sp_pitch.val
			var r_deg: float = ref_rig._alive.sp_roll.val
			stage.foot_markers = all_marks
			stage.progress = float(f + 1) / float(frames)
			stage.total_progress = elapsed_video / maxf(total_video_sec, 0.01)
			stage.is_ventral = ref_rig.ventral
			stage.is_25d = not ref_rig.ventral and (absf(p_deg) > 6.0 or absf(r_deg) > 6.0)
			stage.queue_redraw()

			lbl_ang.text = "俯仰 %+4.0f°   侧倾 %+4.0f°" % [p_deg, r_deg]
			if ref_rig.ventral:
				lbl_b_l.text = "[兼容] 腹面翻倒自动切回原版贴图"
				lbl_b_m.text = "[兼容] 腹面翻倒自动切回原版贴图"
				lbl_b_r.text = "[兼容] 腹面翻倒自动切回原版贴图"
			else:
				lbl_b_l.text = "CAM_D=460 | 弯折=44 | 夹子变形大"
				lbl_b_m.text = "CAM_D=880 | 弯折=0 | 夹子平面透视"
				lbl_b_r.text = "CAM_D=880 | 弯折=0 | 夹子刚体不拉伸"
			lbl_footer.text = "同步控制：锹形虫 (insect_v3_003)   |   倍速：%.2fx   |   时间：%.1fs / %.1fs" % [spd, elapsed_video, total_video_sec]
			await process_frame

	print("Recorded horn modes comparison video for segments: ", HORN_TIMELINE.size())
