extends "res://tools/qa/regression/reg_base.gd"
## 上床、起床（用户 11-19、11-20 反复反映上床动作又坏了）：新档第 1 天按真实日程走，镜头固定在床上：
## ①20:00 野村桃（小孩）上床；②21:00 片山辰夫（老人）上床；③主角回家走到床边→问睡不睡→是→黑一下→坐床沿→钻被子→躺好→睡→第 2 天早上起床；
## ④第 2 天 6:30 野村桃起床。
## 每当画的那一帧换了（村民整图 _edge/_in/躺好、主角 lie_edge/lie_in/lie、站起来）就存一张床附近的裁剪图，走路中每 2 秒存一张。
## 自动检查：村民按 _edge → _in → 躺好 的顺序换图、按时躺下；主角亮着的画面里看得到 lie_edge、lie_in、lie 三张（不在黑幕里演完）；
## 主角第二天早上起床看得到坐床沿再站起来；村民早上起来不再是躺着。
const Map := preload("res://runtime/clear_farm_map.gd")

class Follow extends Node:
	var farm
	var goal = null
	func _init() -> void:
		process_priority = 1000
	func _process(_d: float) -> void:
		if farm == null or goal == null: return
		farm.camera.position = farm._camera_clamped(goal - Vector2(0, 8))
		farm.camera.force_update_scroll()

var follow
var crop := Rect2i(320, 160, 640, 360)
var shot_no := 0
var last_key := ""
var last_shot := -999.0


func _who(id: String) -> Dictionary:
	for c in farm.session.live_characters():
		if str(c.id) == id: return c
	return {}


func _bed_pos(area: String, name: String) -> Vector2:
	var seat_id := str(farm.session.bed_plan(area).get("%s/床边·%s" % [area, name], ""))
	for s in farm.session.seats(area):
		if str(s.id) == seat_id: return s.pos
	return Vector2.ZERO


func _jump_to(minute: int) -> void:
	var now := int(farm.session.view().get("minute", 360))
	if minute > now: farm.session.advance_time(float(minute - now), false)
	await wait(0.1)


func _room(area: String, focus: Vector2) -> void:
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	var hide := Vector2(-4000, -4000)  # 主角放到图外，免得村民给他让路、卡在门口
	farm.session.set_player_position(hide)
	farm.player.position = hide
	farm.player.visible = false
	farm._set_zoom(farm.MAX_ZOOM)
	follow.goal = focus
	await wait(0.1)
	var scr := to_screen(focus)
	crop = Rect2i(clampi(int(scr.x) - 320, 0, 640), clampi(int(scr.y) - 200, 0, 360), 640, 360)


## 以游戏实际绘制的纹理和动作进度标记截图。
func _npc_key(id: String) -> String:
	var n = farm.npc_nodes.get(id)
	if n == null: return "不在"
	var part: Array = n.layer_part()
	if not part.is_empty():
		if part[0] == n._sit_sheet: return "坐床沿" if n._held == "lie" else "坐好"
		if n._held == "lie" and part[0] == n._pose_sheet:
			return "入被" if n._pose_amt < 0.85 else "躺好"
	return "走" if bool(_who(id).get("walking", false)) else "站"


## 换了帧就存一张；走路中每 2 秒存一张。
func _maybe_shot(seg: String, key: String) -> void:
	if key == last_key and (not key.begins_with("走") or now() - last_shot < 2.0): return
	last_key = key
	last_shot = now()
	shot_no += 1
	var img := (await grab()).get_region(crop)
	save(img, "上床_%s_%02d_%s" % [seg, shot_no, key])


func _villager(seg: String, area: String, id: String, name: String, minute: int, want_lie: bool, limit := 100.0) -> Array:
	await _jump_to(minute - 8)
	await _room(area, _bed_pos(area, name))
	shot_no = 0
	last_key = ""
	var seen: Array = []
	var t0 := now()
	var done_t := -1.0
	while now() - t0 < limit:
		await tick()
		var key := _npc_key(id)
		if seen.is_empty() or seen[-1] != key: seen.append(key)
		logline("%s,%.2f,%s,%s" % [seg, now(), id, key])
		await _maybe_shot(seg, key)
		var lying := str(_who(id).get("stance", "")) == "lie"
		if done_t < 0.0 and lying == want_lie and (not want_lie or key == "躺好"):
			done_t = now()
		if done_t >= 0.0 and now() - done_t > 3.0: break
	return [seen, done_t >= 0.0]


func _key_hold(code: int, on: bool) -> void:
	if on: farm.held_keys[code] = true
	else: farm.held_keys.erase(code)


func _hero() -> Dictionary:
	follow.goal = null
	goto_area("farm", Map.SPAWN)
	farm._enter_home()
	farm._set_zoom(farm.MAX_ZOOM)
	var home: Dictionary = farm.state.get("decor", {}).get("home", {})
	var bed := ""
	for k in home:
		if str(home[k]) == "decor_bed": bed = str(k)
	var b := Vector2i(int(bed.get_slice(",", 0)), int(bed.get_slice(",", 1)))
	var side := (Vector2(b.x + 2, b.y + 1) + Vector2(0.5, 0.9)) * 16.0
	var start := side + Vector2(5 * 16, 0)
	farm.session.set_player_position(start)
	farm.player.position = farm.session.player_position
	farm.player.facing = Vector2.LEFT
	farm._update_camera()
	await wait(0.5)
	var scr := to_screen(side)
	crop = Rect2i(clampi(int(scr.x) - 360, 0, 640), clampi(int(scr.y) - 200, 0, 360), 640, 360)
	shot_no = 0
	last_key = ""
	var lit_frames := {}
	var seq := []
	_key_hold(KEY_LEFT, true)
	for i in 120:
		await tick()
		if farm.player.position.x <= side.x + 1.0: break
	_key_hold(KEY_LEFT, false)
	await wait(0.4)
	farm.context_action()
	var asked := false
	for i in 180:
		await tick()
		if is_instance_valid(farm.modal):
			asked = true
			break
	check("上床", asked and farm.player.seat_pose == "", "主角对着床先问睡不睡，人还站着")
	await _maybe_shot("主角", "问睡不睡")
	await wait(1.0)
	var yes = farm.modal.find_child("ConfirmYes", true, false) if is_instance_valid(farm.modal) else null
	if yes != null: yes.pressed.emit()
	var day := int(farm.session.view().get("day", 1))
	var t0 := now()
	while now() - t0 < 25.0:
		await tick()
		var cf: String = farm.player.cat_frame() if farm.player.seat_pose != "" else ""
		var key := cf if cf != "" else "站"
		if int(farm.session.view().get("day", 1)) > day: key = "第二天" + key
		var img := await grab()
		var bright := lum(mean_color(img, crop))
		if bright > 0.12 and cf != "": lit_frames[key] = true
		if seq.is_empty() or seq[-1] != key: seq.append(key)
		logline("主角,%.2f,%s,%.3f" % [now(), key, bright])
		if key != last_key and bright > 0.05:
			last_key = key
			shot_no += 1
			save(img.get_region(crop), "上床_主角_%02d_%s" % [shot_no, key])
		# 睡下去以后关掉换天的窗口
		if int(farm.session.view().get("day", 1)) > day:
			if is_instance_valid(farm.modal) or (farm.day_curtain != null and is_instance_valid(farm.day_curtain)): farm._close_modal()
			if farm.player.seat_pose == "" and now() - t0 > 6.0 and key == "第二天站": break
	check("上床", lit_frames.has("lie_edge") and lit_frames.has("lie_in") and lit_frames.has("lie"),
		"主角上床：亮着的画面里看得到坐床沿、钻被子、躺好（看到 %s）" % [lit_frames.keys()], seq)
	var woke: bool = seq.has("第二天站")
	var edge_morning := seq.has("第二天lie_edge") or seq.has("第二天lie_in")
	check("上床", woke, "主角第二天早上起得来（站起来）", seq)
	check("上床", edge_morning, "主角早上起床看得到坐床沿或掀被子的过渡帧", seq)
	return {}


func _main() -> void:
	print("REG 开新档 ", await new_farm("beds"))
	clean = true  # 界面层、提示页藏起来（床靠上墙时裁剪框会框进顶栏）
	follow = Follow.new()
	follow.farm = farm
	farm.add_child(follow)
	logline("段,时间,人,画的帧")
	for v in [["桃上床", "room_nomura_2f", "npc.nomura_momo", "野村桃", 20 * 60], ["辰夫上床", "room_katayama", "npc.katayama_tatsuo", "片山辰夫", 21 * 60]]:
		var r: Array = await _villager(v[0], v[1], v[2], v[3], v[4], true)
		var seen: Array = r[0]
		var beds := seen.filter(func(k): return str(k) in ["坐床沿", "入被", "躺好"])
		var order_ok := beds.slice(0, 3) == ["坐床沿", "入被", "躺好"]
		check("上床", r[1], "%s：按时躺好" % v[3], seen)
		check("上床", order_ok, "%s：依次 坐床沿(_edge) → 钻被子(_in) → 躺好" % v[3], beds)
	await _hero()
	var r2: Array = await _villager("桃起床", "room_nomura_2f", "npc.nomura_momo", "野村桃", 6 * 60 + 30, false, 40.0)
	check("上床", r2[1], "野村桃第二天早上起床（不再躺着）", r2[0])
