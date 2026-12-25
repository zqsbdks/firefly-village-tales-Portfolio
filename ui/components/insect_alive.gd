extends RefCounted
## 虫子物理活力层（方向 1 + 方向 2 合体）：
## 1) 二阶阻尼弹簧动力学（俯仰、侧倾、转头、双触角惯性、重心弹跳）
## 2) 解析 2-Bone 接地足底 IK + 三足交替踩地步态（脚尖钉地不打滑，抬身时前足离地抓空）
## 3) 共享坐标系 2.5D 透视 + 方向光影网格变形（Polygon2D 兄弟节点，零裂痕且 100% 兼容融合与断肢）


class Spring1D extends RefCounted:
	var val := 0.0
	var vel := 0.0
	var freq := 6.0
	var zeta := 0.6

	func _init(p_freq: float = 6.0, p_zeta: float = 0.6) -> void:
		freq = p_freq
		zeta = p_zeta

	func reset(v: float = 0.0) -> void:
		val = v
		vel = 0.0

	func impulse(dv: float) -> void:
		vel += dv

	func step(target: float, dt: float) -> float:
		var h: float = clampf(dt, 0.0, 0.1)
		if h <= 0.0:
			return val
		var w: float = TAU * freq
		var z: float = clampf(zeta, 0.05, 0.98)
		var wd: float = w * sqrt(1.0 - z * z)
		var decay: float = exp(-z * w * h)
		var a: float = val - target
		var b: float = (vel + z * w * a) / wd
		var c: float = cos(wd * h)
		var s: float = sin(wd * h)
		val = target + decay * (a * c + b * s)
		vel = decay * ((b * wd - a * z * w) * c - (a * wd + b * z * w) * s)
		return val


const GRID_N := 6
const CAM_D := 460.0
const Y_HINGE := 30.0
const STEP_DUR := 0.11
const DASH_STEP_DUR := 0.075
const STEP_TRIGGER := 16.0
const STEP_HEIGHT := 14.0
const STEP_SPEED_CAP := 160.0

var cam_d: float = CAM_D
var front_curve: float = 44.0
var rigid_horns: bool = false

var sp_pitch := Spring1D.new(5.2, 0.62)
var sp_roll := Spring1D.new(5.8, 0.58)
var sp_head_yaw := Spring1D.new(6.2, 0.52)
var sp_ant_l := Spring1D.new(4.1, 0.30)
var sp_ant_r := Spring1D.new(4.6, 0.33)
var sp_bounce_y := Spring1D.new(7.5, 0.50)

var _meshes := [] ## [{part: Node2D, skin: Sprite2D, poly: Polygon2D, rest: PackedVector2Array, is_horn: bool}]
var _horn_rest_scale := {} ## side -> Vector2
var _pre_proj_horns := {} ## side -> {p, r, s}
var _foot_world := {} ## leg_key -> Vector2
var _step_state := {} ## leg_key -> {active, t, dur, from, to}
var _has_prev_world := false
var _prev_world_pos := Vector2.ZERO
var _prev_world_rot := 0.0
var _prev_vel := Vector2.ZERO
var _prev_ang_vel := 0.0
var _initialized := false
var _planted := {} ## leg_key -> bool
var _last_pose_action := ""


func apply_preset(preset: String) -> void:
	match preset:
		"wide":
			cam_d = CAM_D
			front_curve = 44.0
			rigid_horns = false
		"soft_persp":
			cam_d = 880.0
			front_curve = 0.0
			rigid_horns = false
		"rigid_horns":
			cam_d = 880.0
			front_curve = 0.0
			rigid_horns = true


func setup(rig) -> void:
	_meshes.clear()
	_horn_rest_scale.clear()
	for s in rig.horns:
		_horn_rest_scale[s] = (rig.horns[s] as Node2D).scale
	_cache_rest_feet(rig)
	_build_meshes(rig)
	reset(rig)


func reset(rig = null) -> void:
	sp_pitch.reset(0.0)
	sp_roll.reset(0.0)
	sp_head_yaw.reset(0.0)
	sp_ant_l.reset(0.0)
	sp_ant_r.reset(0.0)
	sp_bounce_y.reset(0.0)
	_foot_world.clear()
	_step_state.clear()
	_planted.clear()
	_pre_proj_horns.clear()
	_has_prev_world = false
	_prev_vel = Vector2.ZERO
	_prev_ang_vel = 0.0
	_initialized = false
	_last_pose_action = ""
	for m in _meshes:
		var poly: Polygon2D = m.poly
		var skin: Sprite2D = m.skin
		if is_instance_valid(poly): poly.visible = false
		if is_instance_valid(skin): skin.self_modulate = Color.WHITE
	if rig != null:
		for s in _horn_rest_scale:
			if rig.horns.has(s):
				var horn: Node2D = rig.horns[s]
				if is_instance_valid(horn) and not horn.has_meta("rest_scale"):
					horn.scale = _horn_rest_scale[s]


func _cache_rest_feet(rig) -> void:
	if rig.thorax == null: return
	var thorax_rest: Vector2 = rig.thorax.position
	for key in rig.legs:
		var leg: Node2D = rig.legs[key]
		if not leg.has_meta("foot"): continue
		var foot_local: Vector2 = leg.get_meta("foot")
		var s: float = float(leg.get_meta("s", 1.0))
		var base_deg: float = rig._base(leg)
		var foot_in_thorax: Vector2 = leg.position + foot_local.rotated(deg_to_rad(base_deg)) * Vector2(s, 1.0)
		var foot_in_rig: Vector2 = thorax_rest + foot_in_thorax
		leg.set_meta("rest_foot", foot_in_rig)


func _build_meshes(rig) -> void:
	var candidates: Array = []
	var horn_set := {}
	for n in [rig.thorax, rig.head, rig.abdomen]:
		if n != null: candidates.append(n)
	if rig.abdomen != null and rig.abdomen.has_node("seg2"):
		candidates.append(rig.abdomen.get_node("seg2"))
	if rig.head != null:
		for mkey in ["mouth", "feeler_l", "feeler_r"]:
			if rig.head.has_meta(mkey) and rig.head.get_meta(mkey) is Node2D:
				candidates.append(rig.head.get_meta(mkey))
	for s in rig.wings: candidates.append(rig.wings[s])
	for s in rig.horns:
		var h: Node2D = rig.horns[s]
		candidates.append(h)
		horn_set[h] = true
		var h2 := h.get_node_or_null("seg2")
		if h2 is Node2D:
			candidates.append(h2)
			horn_set[h2] = true
			var h3 := h2.get_node_or_null("seg3")
			if h3 is Node2D:
				candidates.append(h3)
				horn_set[h3] = true

	var tris: Array = []
	for iy in GRID_N:
		for ix in GRID_N:
			var a: int = iy * (GRID_N + 1) + ix
			var b: int = a + 1
			var c: int = a + (GRID_N + 1)
			var d: int = c + 1
			tris.append(PackedInt32Array([a, b, d]))
			tris.append(PackedInt32Array([a, d, c]))

	for part in candidates:
		if part == null or not part.has_node("skin"): continue
		var skin: Sprite2D = part.get_node("skin")
		if skin.texture == null: continue
		var sz: Vector2 = skin.texture.get_size()
		var pts := PackedVector2Array()
		for iy in GRID_N + 1:
			var vy: float = sz.y * float(iy) / float(GRID_N)
			for ix in GRID_N + 1:
				var vx: float = sz.x * float(ix) / float(GRID_N)
				pts.append(Vector2(vx, vy))
		var poly := Polygon2D.new()
		poly.name = "mesh_skin"
		poly.texture = skin.texture
		poly.uv = pts
		poly.polygon = pts
		poly.polygons = tris
		poly.use_parent_material = true
		poly.visible = false
		poly.z_index = skin.z_index
		poly.transform = skin.transform
		part.add_child(poly)
		part.move_child(poly, skin.get_index() + 1)
		_meshes.append({"part": part, "skin": skin, "poly": poly, "rest": pts, "is_horn": horn_set.has(part)})


static func _to_ancestor(node: Node2D, ancestor: Node2D) -> Transform2D:
	var t := Transform2D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		t = (cur as Node2D).transform * t
		cur = cur.get_parent()
	return t


static func _project_body_point(p: Vector2, pitch_rad: float, roll_rad: float, p_cam_d: float = CAM_D, p_front_curve: float = 44.0) -> Array:
	var dy: float = p.y - Y_HINGE
	var y1: float = dy * cos(pitch_rad)
	var z1: float = -dy * sin(pitch_rad)
	# 前段（头胸/大颚）顺着俯仰多拱出一段立体曲率（可按预设关掉）。
	if p.y < -15.0 and p_front_curve != 0.0:
		var front_w: float = clampf((-p.y - 15.0) / 140.0, 0.0, 1.0)
		z1 += front_w * sin(pitch_rad) * p_front_curve
	var x2: float = p.x * cos(roll_rad) + z1 * sin(roll_rad)
	var z2: float = -p.x * sin(roll_rad) + z1 * cos(roll_rad)
	var persp: float = p_cam_d / maxf(140.0, p_cam_d - z2)
	var projected := Vector2(x2 * persp, (y1 + Y_HINGE) * persp)
	var shade: float = clampf(1.0 + (z2 / 240.0) * 0.30, 0.68, 1.26)
	return [projected, shade, z2]


func _restore_horn_scales(rig) -> void:
	for s in _horn_rest_scale:
		if rig.horns.has(s):
			var horn: Node2D = rig.horns[s]
			if is_instance_valid(horn) and not horn.has_meta("rest_scale"):
				horn.scale = _horn_rest_scale[s]


func _restore_pre_proj_horns(rig) -> void:
	if _pre_proj_horns.is_empty():
		return
	for s in _pre_proj_horns:
		if rig.horns.has(s):
			var horn: Node2D = rig.horns[s]
			if is_instance_valid(horn):
				var prev: Dictionary = _pre_proj_horns[s]
				horn.position = prev.p
				horn.rotation = float(prev.r)
				horn.scale = prev.s
	_pre_proj_horns.clear()


static func _set_horn_tint(horn: Node2D, tint: Color) -> void:
	var cur: Node = horn
	for _depth in 3:
		if cur == null: break
		if cur.has_node("skin"):
			(cur.get_node("skin") as Sprite2D).self_modulate = tint
		cur = cur.get_node_or_null("seg2" if _depth == 0 else "seg3")


func _update_meshes(rig, pitch_deg: float, roll_deg: float) -> void:
	var active: bool = not rig.ventral and (absf(pitch_deg) > 0.15 or absf(roll_deg) > 0.15)
	if not active:
		for m in _meshes:
			var poly: Polygon2D = m.poly
			var skin: Sprite2D = m.skin
			poly.visible = false
			skin.self_modulate = Color.WHITE
		_restore_horn_scales(rig)
		_pre_proj_horns.clear()
		return

	_restore_horn_scales(rig)
	var pitch_rad: float = deg_to_rad(pitch_deg)
	var roll_rad: float = deg_to_rad(roll_deg)
	for m in _meshes:
		var part: Node2D = m.part
		var skin: Sprite2D = m.skin
		var poly: Polygon2D = m.poly
		if not part.visible or not skin.visible or skin.texture == null:
			poly.visible = false
			skin.self_modulate = Color.WHITE
			continue
		if bool(m.get("is_horn", false)) and rigid_horns:
			poly.visible = false
			continue
		poly.texture = skin.texture
		poly.transform = skin.transform
		poly.z_index = skin.z_index
		var to_body: Transform2D = _to_ancestor(part, rig.body) * poly.transform
		var inv_body: Transform2D = to_body.affine_inverse()
		var rest: PackedVector2Array = m.rest
		var count: int = rest.size()
		var out_pts := PackedVector2Array()
		var out_cols := PackedColorArray()
		out_pts.resize(count)
		out_cols.resize(count)
		for idx in count:
			var pb: Vector2 = to_body * rest[idx]
			var proj: Array = _project_body_point(pb, pitch_rad, roll_rad, cam_d, front_curve)
			out_pts[idx] = inv_body * (proj[0] as Vector2)
			var sh: float = float(proj[1])
			out_cols[idx] = Color(sh, sh * 0.99, sh * 0.98, 1.0)
		poly.polygon = out_pts
		poly.vertex_colors = out_cols
		poly.visible = true
		skin.self_modulate = Color(1.0, 1.0, 1.0, 0.0)

	if rigid_horns:
		_pre_proj_horns.clear()
		for s in rig.horns:
			var horn: Node2D = rig.horns[s]
			if horn == null or not horn.visible:
				continue
			_pre_proj_horns[s] = {"p": horn.position, "r": horn.rotation, "s": horn.scale}
			var parent: Node2D = horn.get_parent() as Node2D
			var parent_to_body: Transform2D = _to_ancestor(parent, rig.body)
			var parent_inv: Transform2D = parent_to_body.affine_inverse()
			var root_body: Vector2 = parent_to_body * horn.position
			var proj_root: Array = _project_body_point(root_body, pitch_rad, roll_rad, cam_d, front_curve)
			var root_proj_body: Vector2 = proj_root[0] as Vector2
			var sh_h: float = float(proj_root[1])
			var z2_h: float = float(proj_root[2])
			var fwd_body: Vector2 = parent_to_body * (horn.position + Vector2(0.0, -24.0))
			var fwd_proj_body: Vector2 = _project_body_point(fwd_body, pitch_rad, roll_rad, cam_d, front_curve)[0] as Vector2
			var delta_ang: float = angle_difference((fwd_body - root_body).angle(), (fwd_proj_body - root_proj_body).angle())
			horn.position = parent_inv * root_proj_body
			horn.rotation += delta_ang
			var persp_root: float = clampf(cam_d / maxf(140.0, cam_d - z2_h), 0.88, 1.14)
			horn.scale = horn.scale * persp_root
			_set_horn_tint(horn, Color(sh_h, sh_h * 0.99, sh_h * 0.98, 1.0))
	else:
		_pre_proj_horns.clear()

	# 把腿接点贴回投影后的前胸位置，避免大幅度仰俯时脱开。
	if rig.thorax != null:
		var thx_inv: Transform2D = rig.thorax.transform.affine_inverse()
		for leg in rig.legs.values():
			var sock_body: Vector2 = rig.thorax.transform * leg.position
			var sock_proj: Array = _project_body_point(sock_body, pitch_rad, roll_rad, cam_d, front_curve)
			leg.position = thx_inv * (sock_proj[0] as Vector2)


## 精确解析 2-Bone IK：把 leg 的脚尖稳稳踩到 rig 空间的 target_in_rig。
static func solve_leg_ik(rig, leg: Node2D, target_in_rig: Vector2, lift_visual: float = 0.0) -> void:
	if not leg.has_meta("foot") or not leg.has_node("knee"): return
	var knee: Node2D = leg.get_node("knee")
	var thigh: Vector2 = knee.position
	var foot_local: Vector2 = leg.get_meta("foot")
	var shin: Vector2 = foot_local - thigh
	var l1: float = thigh.length()
	var l2: float = shin.length()
	if l1 < 0.5 or l2 < 0.5: return

	var body_thorax_inv: Transform2D = (rig.body.transform * rig.thorax.transform).affine_inverse()
	var v_thorax: Vector2 = body_thorax_inv * target_in_rig - leg.position
	var s: float = float(leg.get_meta("s", 1.0))
	var flex: float = float(leg.get_meta("flex", 1.0))
	var target_canon := Vector2(s * v_thorax.x, v_thorax.y)

	var min_r: float = absf(l1 - l2) + 2.0
	var max_r: float = maxf(min_r + 1.0, l1 + l2 - 1.5)
	var d: float = clampf(target_canon.length(), min_r, max_r)
	var cos_theta: float = clampf((d * d - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0)
	var bend_angle: float = acos(cos_theta)

	var rest_delta: float = angle_difference(thigh.angle(), shin.angle())
	var k_canon: float = angle_difference(rest_delta, flex * bend_angle)
	var foot_bent: Vector2 = thigh + shin.rotated(k_canon)
	var r_canon: float = angle_difference(foot_bent.angle(), target_canon.angle())

	leg.rotation = s * r_canon
	knee.rotation = k_canon
	leg.scale = Vector2(s * (1.0 - 0.05 * clampf(lift_visual, 0.0, 1.0)), 1.0)


func apply_stateless_25d(rig) -> void:
	if rig.ventral:
		_update_meshes(rig, 0.0, 0.0)
		return
	var p_deg: float = rig._curve_25d.x
	var r_deg: float = rig._curve_25d.y
	var front_lift: float = rig._curve_25d.z
	_update_meshes(rig, p_deg, r_deg)
	if absf(p_deg) <= 0.15 and absf(r_deg) <= 0.15 and front_lift <= 0.05:
		return
	_apply_shadow_25d(rig, p_deg, r_deg)
	if front_lift > 0.05:
		for key in rig.legs:
			var leg: Node2D = rig.legs[key]
			if int(leg.get_meta("i", 1)) == 0:
				rig.leg_set(leg, -16.0 * front_lift, 28.0 * front_lift, 0.75 * front_lift)


func _apply_shadow_25d(rig, pitch_deg: float, roll_deg: float) -> void:
	var up_k: float = clampf(pitch_deg / 42.0, 0.0, 1.0)
	var roll_k: float = clampf(roll_deg / 35.0, -1.0, 1.0)
	if up_k > 0.01:
		rig.shadow.position.y = maxf(rig.shadow.position.y, 18.0 * up_k)
		rig.shadow.scale = Vector2.ONE * minf(rig.shadow.scale.x, 1.0 - 0.30 * up_k)
		rig.shadow.modulate.a = minf(rig.shadow.modulate.a, 1.0 - 0.36 * up_k)
	rig.shadow.position.x -= 6.0 * roll_k


func _action_targets(rig, action: String, t: float) -> Vector3:
	if rig._curve_25d != Vector3.ZERO:
		return rig._curve_25d
	match action:
		"threat":
			return Vector3(26.0 + 3.0 * sin(TAU * t / 0.6), 7.0 * sin(TAU * t / 1.4), 0.45)
		"pose":
			return Vector3(34.0 + 4.0 * sin(TAU * t * 1.2), 9.0 * sin(TAU * t * 0.9), 0.85)
		"hit":
			var u: float = clampf(fmod(t, 0.6) / 0.35, 0.0, 1.0)
			var imp: float = exp(-6.0 * u)
			return Vector3(28.0 * imp, 24.0 * sin(u * 20.0) * imp, 0.35 * imp)
		"dodge":
			var u2: float = clampf(t / 0.35, 0.0, 1.0)
			var k: float = sin(u2 * PI)
			return Vector3(-14.0 * k, 30.0 * k, 0.0)
		"crawl", "dash":
			var turn_val: float = float(rig.get_meta("turn", 0.0))
			var freq: float = 6.4 if action == "dash" else 2.0
			var sway: float = sin(TAU * t * freq)
			return Vector3(4.0 * cos(TAU * t * 2.0), 7.0 * sway + turn_val * 18.0, 0.0)
		"fired_up":
			return Vector3(20.0 + 6.0 * absf(sin(TAU * t * 2.2)), 10.0 * sin(TAU * t * 3.0), 0.55)
		"tired":
			return Vector3(-12.0 - 4.0 * sin(TAU * t * 1.8), 3.0 * sin(TAU * t * 0.9), 0.0)
		"idle":
			return Vector3(3.0 * sin(TAU * t / 1.6), 0.0, 0.0)
		_:
			return Vector3.ZERO


static func _rig_to_world(rig, world_pos: Vector2, world_rot: float) -> Transform2D:
	return Transform2D(world_rot, world_pos).scaled_local(rig.scale)


func _world_to_rig(rig, world_pos: Vector2, world_rot: float) -> Transform2D:
	return _rig_to_world(rig, world_pos, world_rot).affine_inverse()


func _step_gait(rig, action: String, world_pos: Vector2, world_rot: float, vel_world: Vector2, ang_vel: float, dt: float, front_lift: float, moving_gait: bool) -> void:
	var to_world: Transform2D = _rig_to_world(rig, world_pos, world_rot)
	var to_rig: Transform2D = to_world.affine_inverse()
	var step_dur: float = DASH_STEP_DUR if action == "dash" else STEP_DUR
	var body_rot_xf: Transform2D = Transform2D(rig.body.rotation, Vector2.ZERO)

	# 1. 初始化脚尖地面锚点
	if not _initialized:
		_initialized = true
		for key in rig.legs:
			var leg: Node2D = rig.legs[key]
			if not leg.has_meta("rest_foot"): continue
			var rf: Vector2 = leg.get_meta("rest_foot")
			_foot_world[key] = to_world * (body_rot_xf * rf)
			_planted[key] = true

	# 2. 更新正在迈步的腿
	var group_stepping := [false, false]
	for key in rig.legs:
		if _step_state.has(key):
			var st: Dictionary = _step_state[key]
			st.t = float(st.t) + dt
			var u: float = clampf(float(st.t) / maxf(float(st.dur), 0.01), 0.0, 1.0)
			var ease_u: float = u * u * (3.0 - 2.0 * u)
			_foot_world[key] = (st.from as Vector2).lerp(st.to as Vector2, ease_u)
			if u >= 1.0:
				_step_state.erase(key)
				_planted[key] = true
				sp_bounce_y.impulse(-12.0)
			else:
				_planted[key] = false
				var leg_n: Node2D = rig.legs[key]
				var grp: int = (int(leg_n.get_meta("i", 0)) + (1 if int(leg_n.get_meta("s", 1)) > 0 else 0)) % 2
				group_stepping[grp] = true

	# 3. 检查每条腿是否需要触地或迈步
	var turn_val: float = float(rig.get_meta("turn", 0.0))
	var scale_px: float = maxf(absf(rig.scale.x), 0.05)
	var trig_world: float = STEP_TRIGGER * scale_px
	for key in rig.legs:
		var leg: Node2D = rig.legs[key]
		if not leg.has_meta("rest_foot"): continue
		var idx: int = int(leg.get_meta("i", 0))
		var side: int = int(leg.get_meta("s", 1))
		var rf: Vector2 = leg.get_meta("rest_foot")
		# 前足抬高抓空时不踩地，改为平滑抬起抓取目标，等落下再重置锚点
		if idx == 0 and front_lift > 0.02:
			_step_state.erase(key)
			_planted[key] = false
			var ground_rig: Vector2 = to_rig * (_foot_world[key] as Vector2) if _foot_world.has(key) else (rig.body.transform * rf)
			var air_rig: Vector2 = rig.body.transform * (rf + Vector2(-side * 16.0, -34.0))
			solve_leg_ik(rig, leg, ground_rig.lerp(air_rig, clampf(front_lift, 0.0, 1.0)), front_lift)
			continue

		var ideal_rig: Vector2 = body_rot_xf * rf
		var ideal_world: Vector2 = to_world * ideal_rig
		if not _foot_world.has(key):
			_foot_world[key] = ideal_world
			_planted[key] = true

		# 如果上一帧刚落下前足，重新钉回当前自然位置
		if idx == 0 and not bool(_planted.get(key, true)) and not _step_state.has(key):
			_foot_world[key] = ideal_world
			_planted[key] = true

		var cur_w: Vector2 = _foot_world[key]
		var dist_w: float = cur_w.distance_to(ideal_world)
		var grp: int = (idx + (1 if side > 0 else 0)) % 2

		# 瞬移保护（开场、回放切帧距离过大直接归位）
		if dist_w > 110.0 * scale_px:
			_foot_world[key] = ideal_world
			_step_state.erase(key)
			_planted[key] = true
			continue

		if moving_gait:
			if not _step_state.has(key) and dist_w > trig_world and not group_stepping[1 - grp]:
				var tangent: Vector2 = (ideal_world - world_pos).orthogonal() * (ang_vel * 0.11)
				var turn_bias: Vector2 = Vector2.UP.rotated(world_rot) * (turn_val * (-side) * 8.0 * scale_px)
				var lead_world: Vector2 = ideal_world + vel_world * (step_dur * 0.65) + tangent + turn_bias
				_step_state[key] = {"t": 0.0, "dur": step_dur, "from": cur_w, "to": lead_world}
				_planted[key] = false
				group_stepping[grp] = true
		else:
			# 招式/站桩时脚尖钉死地面；仅在超最大伸展或动作后刚松开时顺滑收回。
			var sock_body: Vector2 = rig.thorax.transform * leg.position
			var sock_rig: Vector2 = rig.body.transform * sock_body
			var tgt_rig: Vector2 = to_rig * cur_w
			var foot_local: Vector2 = leg.get_meta("foot")
			var knee: Node2D = leg.get_node_or_null("knee")
			var max_len: float = 140.0
			if knee != null:
				max_len = knee.position.length() + (foot_local - knee.position).length()
			if sock_rig.distance_to(tgt_rig) > max_len * 0.96:
				_foot_world[key] = cur_w.move_toward(ideal_world, dist_w * 0.45)

		# 4. 用精确 2-Bone IK 解算并写回大腿/小腿关节
		if _step_state.has(key):
			var st2: Dictionary = _step_state[key]
			var u2: float = clampf(float(st2.t) / maxf(float(st2.dur), 0.01), 0.0, 1.0)
			var lift_sin: float = sin(u2 * PI)
			var tgt_rig2: Vector2 = to_rig * (_foot_world[key] as Vector2) - Vector2(0.0, STEP_HEIGHT * lift_sin)
			solve_leg_ik(rig, leg, tgt_rig2, lift_sin)
		else:
			var tgt_rig3: Vector2 = to_rig * (_foot_world[key] as Vector2)
			solve_leg_ik(rig, leg, tgt_rig3, 0.0)


func get_foot_world_positions(rig) -> Array:
	var out := []
	for key in _foot_world:
		if not rig.legs.has(key): continue
		var is_planted: bool = bool(_planted.get(key, false))
		if not is_planted and not _step_state.has(key): continue
		out.append({"key": key, "pos": _foot_world[key], "planted": is_planted})
	return out


func apply(rig, action: String, t: float, dt: float) -> void:
	_restore_pre_proj_horns(rig)
	var world_pos: Vector2 = rig.get_meta("alive_world_pos", rig.position)
	var world_rot: float = rig.rotation
	var vel_world := Vector2.ZERO
	var ang_vel := 0.0
	var acc_local := Vector2.ZERO
	var ang_acc := 0.0
	if _has_prev_world and dt > 0.0:
		var delta_pos: Vector2 = world_pos - _prev_world_pos
		if delta_pos.length() < STEP_SPEED_CAP * maxf(absf(rig.scale.x), 0.25):
			vel_world = delta_pos / dt
			ang_vel = angle_difference(_prev_world_rot, world_rot) / dt
			var acc_world: Vector2 = (vel_world - _prev_vel) / dt
			acc_local = acc_world.rotated(-world_rot) / maxf(absf(rig.scale.x), 0.1)
			ang_acc = (ang_vel - _prev_ang_vel) / dt
		else:
			_initialized = false
	_has_prev_world = true
	_prev_world_pos = world_pos
	_prev_world_rot = world_rot
	_prev_vel = vel_world
	_prev_ang_vel = ang_vel

	# 把急启、急停、猛甩头部的惯性冲量注进触角与身体俯仰弹簧。
	var fwd_acc: float = clampf(-acc_local.y, -1200.0, 1200.0)
	var side_acc: float = clampf(acc_local.x, -1200.0, 1200.0)
	if absf(fwd_acc) > 40.0 or absf(ang_acc) > 4.0:
		sp_ant_l.impulse((fwd_acc * 0.18 + ang_acc * 9.0 + side_acc * 0.08) * dt)
		sp_ant_r.impulse((fwd_acc * 0.18 - ang_acc * 9.0 - side_acc * 0.08) * dt)
		sp_pitch.impulse(-fwd_acc * 0.045 * dt)
		sp_roll.impulse((side_acc * 0.04 + ang_acc * 4.5) * dt)

	# 1. 先按原骨架过渡算主姿势（此时暂时屏蔽无状态 2.5D，避免双层重算）
	var had_look: bool = rig.has_meta("look")
	var raw_look: float = float(rig.get_meta("look", 0.0)) if had_look else 0.0
	var head_tgt: float = clampf(raw_look, -rig.Motion.head_turn(rig), rig.Motion.head_turn(rig)) if had_look else 0.0
	var smooth_look: float = sp_head_yaw.step(head_tgt, dt)
	if had_look:
		rig.set_meta("look", smooth_look)

	var switched: bool = rig._last_action != "" and action != rig._last_action
	if switched:
		var dur: float = rig._transition_duration(rig._last_action, action)
		if dur > 0.0:
			rig._blend_from = rig._snapshot_pose()
			rig._blend_len = dur
			rig._blend_elapsed = 0.0
		else:
			rig._blend_from.clear(); rig._blend_len = 0.0; rig._blend_elapsed = 0.0

	rig._alive_bypass = true
	rig.pose(action, t)
	rig._alive_bypass = false
	if had_look:
		rig.set_meta("look", raw_look)

	if not rig._blend_from.is_empty() and rig._blend_len > 0.0:
		if rig.ventral != rig._last_ventral:
			rig._blend_from.clear(); rig._blend_len = 0.0; rig._blend_elapsed = 0.0
		else:
			rig._blend_elapsed += dt
			var u: float = clampf(rig._blend_elapsed / rig._blend_len, 0.0, 1.0)
			var w: float = 1.0 - pow(1.0 - u, 3.0)
			rig._apply_blend(w)
			if u >= 1.0:
				rig._blend_from.clear(); rig._blend_len = 0.0; rig._blend_elapsed = 0.0

	rig._last_action = action
	rig._last_ventral = rig.ventral

	# 2. 翻倒 / 空中飞行保留原有专用翻面与翼展逻辑
	var aerial_or_flip: bool = rig.ventral or action in ["toss", "on_back", "right", "dead", "flip", "fly", "takeoff", "land"]
	if aerial_or_flip:
		sp_pitch.reset(0.0)
		sp_roll.reset(0.0)
		_update_meshes(rig, 0.0, 0.0)
		_foot_world.clear()
		_planted.clear()
		_step_state.clear()
		_initialized = false
		_last_pose_action = action
		return

	# 3. 动作切换冲击与二阶弹簧步进
	if switched and action == "hit":
		sp_pitch.impulse(190.0)
		sp_roll.impulse(220.0)
		sp_ant_l.impulse(280.0)
		sp_ant_r.impulse(-250.0)
	elif switched and action in ["stag_clamp", "butt", "pinch", "shove"]:
		sp_ant_l.impulse(-160.0)
		sp_ant_r.impulse(-140.0)

	var tgt25d: Vector3 = _action_targets(rig, action, t)
	var use_curve: bool = rig._curve_25d != Vector3.ZERO
	var pitch_deg: float = tgt25d.x if use_curve else sp_pitch.step(tgt25d.x, dt)
	var roll_deg: float = tgt25d.y if use_curve else sp_roll.step(tgt25d.y, dt)
	if use_curve:
		sp_pitch.reset(pitch_deg)
		sp_roll.reset(roll_deg)

	var bounce_y: float = sp_bounce_y.step(0.0, dt)
	rig.body.position.y += bounce_y

	var ant_l_off: float = sp_ant_l.step(0.0, dt)
	var ant_r_off: float = sp_ant_r.step(0.0, dt)
	if rig.head != null:
		if rig.head.has_meta("feeler_l"):
			var fl: Node2D = rig.head.get_meta("feeler_l")
			fl.rotation += -deg_to_rad(clampf(ant_l_off, -42.0, 42.0))
		if rig.head.has_meta("feeler_r"):
			var fr: Node2D = rig.head.get_meta("feeler_r")
			fr.rotation += deg_to_rad(clampf(ant_r_off, -42.0, 42.0))

	# 4. 2.5D 透视网格变形 + 阴影同步
	_update_meshes(rig, pitch_deg, roll_deg)
	_apply_shadow_25d(rig, pitch_deg, roll_deg)

	# 5. 2-Bone 接地足底 IK
	var moving_gait: bool = action in ["crawl", "dash", "about", "retreat"] or vel_world.length() > 8.0 * maxf(absf(rig.scale.x), 0.25)
	_step_gait(rig, action, world_pos, world_rot, vel_world, ang_vel, dt, tgt25d.z, moving_gait)
	_last_pose_action = action
