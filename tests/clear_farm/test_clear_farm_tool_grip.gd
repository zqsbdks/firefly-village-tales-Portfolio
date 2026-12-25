extends SceneTree
## 工具握点逐帧检查（2026-11-16 用户：镰刀挥的时候手和镰刀没对上，有时镰刀过去了手还停在原地、有时换手）。
## 每把程序转的工具（tool_swing.json 里写了 keys 的）、每个方向，按 240 帧每秒逐刻采样（含身体两帧之间的中间时刻）：
##   1 手心点必须是这一刻身体那一帧的手（不能在两帧之间插值：身体还停在上一帧时工具先扫过去）；
##   2 工具图的握点落在手心上（距离 ≤ GRIP_TOL 源像素）；
##   3 手心点要落在画面上露出来的拳头上：身体层的皮肤色、没被上衣下装盖住的像素，离手心最近的不超过 FIST_TOL 源像素
##     （工具画在身后的方向手常被身体挡住，附近看不到拳头时不查）。
## 用法（出逐帧报告）：godot --headless --path . --script res://tests/clear_farm/test_clear_farm_tool_grip.gd -- report=<目录>
const Prop = preload("res://ui/clear_farm/prop.gd")
const GRIP_TOL := 1.0
const FIST_TOL := 4.0
const FPS := 240.0
const ROWS := {"down": 0, "up": 1, "left": 2, "right": 3}

var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var report_dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("report="): report_dir = a.substr(7)
	var lines := ["# 工具握点逐帧检查（%d 帧每秒采样；距离单位：源像素，一格 224）" % int(FPS), "", "| 工具 | 方向 | 时刻(秒) | 身体帧 | 手心 | 握点离手心 | 手心离拳头 |", "|---|---|---|---|---|---|---|"]
	var worst := {}
	for gender in ["male", "female"]:
		_check_gender(gender, lines, worst)
	if report_dir != "":
		var head := ["# 每把工具每个方向的最大值", "", "| 工具 方向 | 握点离手心最大 | 手心离拳头最大 |", "|---|---|---|"]
		for k in worst: head.append("| %s | %.1f | %.1f |" % [k, worst[k][0], worst[k][1]])
		DirAccess.make_dir_recursive_absolute(report_dir)
		var fa := FileAccess.open(report_dir.path_join("工具握点逐帧检查.md"), FileAccess.WRITE)
		fa.store_string("\n".join(head + [""] + lines) + "\n")
		fa.close()
	print("Clear farm tool grip: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_gender(gender: String, lines: Array, worst: Dictionary) -> void:
	var p = Prop.new()
	p.kind = "farmer"
	p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	root.add_child(p)
	p.set_hero_gender(gender, {})
	var dir: String = p.hero_dir
	for tool_id in p.hero.get("tool_swing", {}):
		if not tool_id in Prop.WORK_TOOLS or tool_id == "rod": continue  # 钓竿按钓鱼图（fishcast/fishwait）分组，另查
		var sw: Dictionary = p.hero.tool_swing[tool_id]
		var fist := _fist_mask(dir, tool_id)
		if fist.is_empty(): continue
		var total: float = p.action_timing(tool_id).time.reduce(func(a, t): return a + float(t), 0.0)
		for face in ROWS:
			var row: Dictionary = sw.get("rows", {}).get(face, {})
			if not row.has("keys"):
				check(false, "%s %s：没有逐帧关键角度（keys），手会在两帧之间插值" % [tool_id, face])
				continue
			var hands: Array = row.hand
			var n := int(total * FPS)
			var key := "%s %s %s" % [gender, tool_id, face]
			worst[key] = [0.0, 0.0]
			for i in n + 1:
				var t := minf(float(i) / FPS, total - 0.0001)
				var pr: Dictionary = p.swing_probe(tool_id, ROWS[face], t)
				var f: int = pr.frame
				var want := Vector2(float(hands[mini(f, hands.size() - 1)][0]), float(hands[mini(f, hands.size() - 1)][1]))
				check(pr.hand.distance_to(want) < 0.01, "%s t=%.3f：手心不是身体第 %d 帧的手（%s ≠ %s）" % [key, t, f, pr.hand, want])
				var gd: float = pr.grip.distance_to(pr.hand)
				check(gd <= GRIP_TOL, "%s t=%.3f：工具握点离手心 %.1f 像素" % [key, t, gd])
				# 工具画在身后的方向（朝上）手常被身体挡住，看不到拳头不算错；其余方向手必须露在柄上
				var fd := _nearest(fist, f, ROWS[face], pr.hand)
				if not row.get("behind", false) or fd < 999.0 and fd <= 8.0:
					check(fd <= FIST_TOL, "%s t=%.3f 第 %d 帧：手心离拳头 %.1f 像素" % [key, t, f, fd])
				worst[key] = [maxf(worst[key][0], gd), maxf(worst[key][1], fd)]
				lines.append("| %s %s | %s | %.3f | %d | %d,%d | %.1f | %.1f |" % [gender, tool_id, face, t, f, int(pr.hand.x), int(pr.hand.y), gd, fd])


## 露出来的拳头：身体层是皮肤色、上衣和下装在那一点不盖（透明）的像素。返回 {"img": 身体层, "top": 上衣层, "bottom": 下装层}
func _fist_mask(dir: String, tool_id: String) -> Dictionary:
	var out := {}
	for layer in ["body", "top", "bottom"]:
		var path := dir + "work_%s_%s.png" % [tool_id, layer]
		if not ResourceLoader.exists(path): return {}
		out[layer] = (load(path) as Texture2D).get_image()
	for k in out:
		if (out[k] as Image).is_compressed(): (out[k] as Image).decompress()
	return out


func _nearest(fist: Dictionary, frame: int, row: int, hand: Vector2) -> float:
	var body: Image = fist.body
	var cell := Prop.WORK_CELL
	var base := Vector2(frame, row) * cell
	var best := 999.0
	var r := 14
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := hand + Vector2(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= cell.x or q.y >= cell.y: continue
			var at := Vector2i(base + q)
			var c := body.get_pixelv(at)
			if c.a < 0.6 or not _skin(c): continue
			if (fist.top as Image).get_pixelv(at).a > 0.5 or (fist.bottom as Image).get_pixelv(at).a > 0.5: continue
			best = minf(best, Vector2(dx, dy).length())
	return best


func _skin(c: Color) -> bool:
	return c.h >= 0.02 and c.h <= 0.12 and c.s >= 0.12 and c.s <= 0.55 and c.v > 0.75
