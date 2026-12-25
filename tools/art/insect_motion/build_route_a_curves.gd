extends SceneTree
## 生成方向 1 + 方向 2（2.5D 俯仰透视 + 接地 IK + 强对比蓄力顿帧）所需的 .tres 曲线组资源。
## 运行：tools/godot/Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://tools/art/insect_motion/build_route_a_curves.gd

const MoveCurves = preload("res://ui/battle/move_curves.gd")
const OUT_DIR := "res://ui/battle/curves/"
const CURVE_PROPS := [
	"lunge_y", "body_lift", "squash_x", "body_twist",
	"head_yaw", "head_thrust", "jaw_left", "jaw_right",
	"leg_brace", "wing_flare", "antenna_pitch",
	"pitch_deg", "roll_deg", "front_leg_lift",
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var clamp_res := _build_stag_clamp()
	var butt_res := _build_stag_butt()
	var clamp_path := OUT_DIR + "stag_clamp.tres"
	var butt_path := OUT_DIR + "stag_butt.tres"
	var err1 := ResourceSaver.save(clamp_res, clamp_path)
	var err2 := ResourceSaver.save(butt_res, butt_path)
	if err1 != OK or err2 != OK:
		printerr("保存曲线资源失败：", err1, " ", err2)
		quit(1)
		return
	var loaded_clamp := ResourceLoader.load(clamp_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var loaded_butt := ResourceLoader.load(butt_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if loaded_clamp == null or loaded_butt == null:
		printerr("重新加载曲线资源失败")
		quit(1)
		return
	for res in [loaded_clamp, loaded_butt]:
		for k in 101:
			var u := float(k) / 100.0
			for prop in CURVE_PROPS:
				var c: Curve = res.get(prop)
				var v := MoveCurves.sample(c, u)
				if is_nan(v) or is_inf(v):
					printerr("采样出现非法数值：", prop, " u=", u)
					quit(1)
					return
	print("Route A+2.5D curves built and verified: ", clamp_path, ", ", butt_path)
	quit(0)


func _curve(min_v: float, max_v: float, specs: Array) -> Curve:
	var c := Curve.new()
	c.min_value = min_v
	c.max_value = max_v
	c.bake_resolution = 240
	var n := specs.size()
	for i in n:
		var item: Array = specs[i]
		var x := float(item[0])
		var y := float(item[1])
		var lt := 0.0
		var rt := 0.0
		if item.size() >= 4:
			lt = float(item[2])
			rt = float(item[3])
		elif i > 0 and i < n - 1:
			var prev: Array = specs[i - 1]
			var next: Array = specs[i + 1]
			var dy_prev := y - float(prev[1])
			var dy_next := float(next[1]) - y
			if dy_prev * dy_next > 0.0:
				var slope := (float(next[1]) - float(prev[1])) / maxf(float(next[0]) - float(prev[0]), 0.001)
				lt = slope
				rt = slope
		c.add_point(Vector2(x, y), lt, rt, Curve.TANGENT_FREE, Curve.TANGENT_FREE)
	c.bake()
	return c


func _build_stag_clamp() -> Resource:
	var m := MoveCurves.new()
	m.length = 0.9
	m.strike_at = 0.33
	# 0.00->0.32 深蹲铲地(+24px); 0.32->0.38 闪电扑咬(-34px); 0.38->0.43 撞击顿帧; 0.43->0.76 42°抬举猛拧; 0.76->1.00 甩抛砸地回弹
	m.lunge_y = _curve(-40.0, 30.0, [
		[0.00, 0.0, 0.0, 40.0],
		[0.18, 16.0],
		[0.32, 24.0, 0.0, -300.0],
		[0.38, -34.0, -700.0, 0.0],
		[0.43, -34.0, 0.0, 20.0],
		[0.56, -28.0],
		[0.74, -26.0, 0.0, 140.0],
		[0.90, 6.0],
		[1.00, 0.0],
	])
	m.body_lift = _curve(-0.12, 0.20, [
		[0.00, 0.0],
		[0.24, -0.07],
		[0.32, -0.06, 0.0, 0.5],
		[0.43, 0.04],
		[0.56, 0.14],
		[0.74, 0.12, 0.0, -0.6],
		[0.90, -0.05],
		[1.00, 0.0],
	])
	m.squash_x = _curve(-0.18, 0.20, [
		[0.00, 0.0],
		[0.26, 0.12],
		[0.32, 0.11, 0.0, -4.0],
		[0.35, -0.14, -2.0, 4.0],
		[0.39, 0.16, 4.0, 0.0],
		[0.43, 0.14, 0.0, -1.5],
		[0.52, 0.0],
		[0.76, 0.0],
		[0.90, 0.10],
		[1.00, 0.0],
	])
	m.body_twist = _curve(-0.65, 0.55, [
		[0.00, 0.0],
		[0.22, 0.10],
		[0.36, -0.04],
		[0.49, 0.34],
		[0.61, -0.38],
		[0.72, 0.26],
		[0.81, -0.56, -3.0, 2.0],
		[0.92, 0.08],
		[1.00, 0.0],
	])
	m.head_yaw = _curve(-0.30, 0.30, [
		[0.00, 0.0],
		[0.20, 0.16],
		[0.32, -0.08],
		[0.46, 0.24],
		[0.58, -0.26],
		[0.69, 0.18],
		[0.80, -0.22],
		[0.93, 0.04],
		[1.00, 0.0],
	])
	m.head_thrust = _curve(-6.0, 8.0, [
		[0.00, 0.0],
		[0.28, 4.0],
		[0.38, -3.5],
		[0.56, -3.5],
		[0.78, -1.5],
		[0.92, 2.0],
		[1.00, 0.0],
	])
	m.jaw_left = _curve(-50.0, 35.0, [
		[0.00, -4.0, 0.0, -180.0],
		[0.20, -42.0],
		[0.32, -47.0, 0.0, 900.0],
		[0.355, 30.0, 1200.0, 0.0],
		[0.43, 30.0],
		[0.58, 28.0],
		[0.74, 28.0, 0.0, -500.0],
		[0.83, -28.0],
		[0.92, -10.0],
		[1.00, -3.0],
	])
	m.jaw_right = _curve(-50.0, 35.0, [
		[0.00, -4.0, 0.0, -220.0],
		[0.18, -41.0],
		[0.30, -46.0, 0.0, 360.0],
		[0.33, -38.0, 300.0, 1100.0],
		[0.38, 30.0, 1000.0, 0.0],
		[0.43, 30.0],
		[0.60, 29.0],
		[0.75, 27.0, 0.0, -480.0],
		[0.84, -22.0],
		[0.93, -8.0],
		[1.00, -3.0],
	])
	m.leg_brace = _curve(-1.2, 1.2, [
		[0.00, 0.0],
		[0.28, -1.0],
		[0.38, 0.4],
		[0.56, 1.1],
		[0.74, 0.9],
		[0.90, -0.35],
		[1.00, 0.0],
	])
	m.wing_flare = _curve(0.0, 0.2, [
		[0.00, 0.0],
		[0.32, 0.02],
		[0.39, 0.14],
		[0.68, 0.08],
		[0.86, 0.0],
		[1.00, 0.0],
	])
	m.antenna_pitch = _curve(-45.0, 25.0, [
		[0.00, 0.0],
		[0.28, -28.0],
		[0.38, -38.0],
		[0.74, -20.0],
		[0.90, 10.0],
		[1.00, 0.0],
	])
	# 新增 2.5D 透视俯仰、侧倾、前足离地抓举
	m.pitch_deg = _curve(-40.0, 48.0, [
		[0.00, 0.0],
		[0.24, -30.0],
		[0.32, -32.0, 0.0, 220.0],
		[0.38, 4.0],
		[0.43, 18.0],
		[0.56, 42.0],
		[0.73, 38.0, 0.0, -260.0],
		[0.90, -12.0],
		[1.00, 0.0],
	])
	m.roll_deg = _curve(-38.0, 38.0, [
		[0.00, 0.0],
		[0.22, -10.0],
		[0.36, 6.0],
		[0.49, 28.0],
		[0.61, -30.0],
		[0.72, 22.0],
		[0.81, -32.0, -180.0, 120.0],
		[0.92, 6.0],
		[1.00, 0.0],
	])
	m.front_leg_lift = _curve(0.0, 1.1, [
		[0.00, 0.0],
		[0.42, 0.0],
		[0.53, 1.0],
		[0.74, 0.95],
		[0.88, 0.0],
		[1.00, 0.0],
	])
	return m


func _build_stag_butt() -> Resource:
	var m := MoveCurves.new()
	m.length = 0.65
	m.strike_at = 0.40
	m.lunge_y = _curve(-38.0, 28.0, [
		[0.00, 0.0, 0.0, 35.0],
		[0.28, 22.0],
		[0.40, 20.0, 0.0, -450.0],
		[0.47, -32.0, -450.0, 0.0],
		[0.64, -22.0],
		[0.88, 6.0],
		[1.00, 0.0],
	])
	m.body_lift = _curve(-0.12, 0.20, [
		[0.00, 0.0],
		[0.30, -0.07],
		[0.40, -0.05, 0.0, 1.5],
		[0.52, 0.13],
		[0.68, 0.09],
		[0.88, -0.05],
		[1.00, 0.0],
	])
	m.squash_x = _curve(-0.16, 0.18, [
		[0.00, 0.0],
		[0.30, 0.12],
		[0.40, 0.11, 0.0, -3.5],
		[0.44, -0.14, -1.5, 3.0],
		[0.50, 0.14],
		[0.72, 0.0],
		[0.88, 0.08],
		[1.00, 0.0],
	])
	m.body_twist = _curve(-0.25, 0.25, [
		[0.00, 0.0],
		[0.30, -0.08],
		[0.50, 0.16],
		[0.72, -0.06],
		[1.00, 0.0],
	])
	m.head_yaw = _curve(-0.25, 0.25, [
		[0.00, 0.0],
		[0.30, -0.10],
		[0.49, 0.18],
		[0.72, -0.08],
		[1.00, 0.0],
	])
	m.head_thrust = _curve(-6.0, 10.0, [
		[0.00, 0.0],
		[0.32, 7.0],
		[0.40, 6.0, 0.0, -180.0],
		[0.50, -4.0],
		[0.68, -2.5],
		[0.90, 2.0],
		[1.00, 0.0],
	])
	m.jaw_left = _curve(-45.0, 15.0, [
		[0.00, -4.0],
		[0.34, -18.0],
		[0.50, -36.0],
		[0.72, -20.0],
		[1.00, -3.0],
	])
	m.jaw_right = _curve(-45.0, 15.0, [
		[0.00, -4.0],
		[0.34, -15.0],
		[0.52, -35.0],
		[0.74, -18.0],
		[1.00, -3.0],
	])
	m.leg_brace = _curve(-1.2, 1.2, [
		[0.00, 0.0],
		[0.34, -1.0],
		[0.52, 0.95],
		[0.72, 0.45],
		[0.88, -0.30],
		[1.00, 0.0],
	])
	m.wing_flare = _curve(0.0, 0.2, [
		[0.00, 0.0],
		[0.40, 0.02],
		[0.52, 0.13],
		[0.76, 0.04],
		[1.00, 0.0],
	])
	m.antenna_pitch = _curve(-45.0, 25.0, [
		[0.00, 0.0],
		[0.32, -18.0],
		[0.50, -34.0],
		[0.86, 8.0],
		[1.00, 0.0],
	])
	m.pitch_deg = _curve(-42.0, 42.0, [
		[0.00, 0.0],
		[0.30, -36.0],
		[0.40, -38.0, 0.0, 320.0],
		[0.52, 36.0],
		[0.68, 22.0],
		[0.88, -10.0],
		[1.00, 0.0],
	])
	m.roll_deg = _curve(-25.0, 25.0, [
		[0.00, 0.0],
		[0.32, -10.0],
		[0.50, 18.0],
		[0.72, -8.0],
		[1.00, 0.0],
	])
	m.front_leg_lift = _curve(0.0, 1.1, [
		[0.00, 0.0],
		[0.42, 0.0],
		[0.52, 0.90],
		[0.68, 0.65],
		[0.86, 0.0],
		[1.00, 0.0],
	])
	return m
