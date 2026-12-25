extends SceneTree
## 防回退（2026-11-19，用户：以前修好的人物忽大忽小、上床动作又出现了）：
## ①各人物各动作表按程序缩放画出来以后，和走路图一样大（容差 6%）：村民跑步图、主角跑步（头宽和身高的几何平均，各自差不超过 12%）、
##   主角吃、喝、钓竿、收包（中线头顶到脚底的身高）；量法同 tools/art/characters/measure_sheet_scale.py。
##   新换一张图没重量缩放、或缩放被改回，这里就过不了。
##   2026-11-22 加⑤：男女主角四个方向站立、走路、跑步每一帧的头顶线和脚底线（test_hero_four_dirs）；其余动作表四个方向直立身高差 ≤2（test_hero_sheet_scale）。
##   11-19 的①只量朝下那一行、头宽比和身高比取几何平均、容差 6%（约 7 源像素），所以四个方向之间、各帧之间的差一直没被拦下。
## ②夜里各位村民走到自己的床边、侧坐，再把自己 pose.png 的闭眼头画到枕位。
## ③主角自家上床（黑一下换睡衣）：完全亮回以后还看得到坐床沿 lie_edge → 钻被子 lie_in → 躺好 lie，盖好才问睡不睡；
##   过渡帧时床的被子前挡不盖在人前面。
const TOL := 0.06
const CELL := Vector2i(96, 128)
const WORK := Vector2i(224, 224)
const HERO_LAYERS := ["body", "hairskin", "bottom", "top", "shoes", "hair", "face"]

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	call_deferred("_run")


func _run() -> void:
	test_villager_run_scale()
	test_hero_sheet_scale()
	test_hero_four_dirs()
	test_stand_heights()
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/regress_body_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	# 程序真的按表缩：主角画动作表、村民画跑步图都读这个数
	var hk: float = farm.player.body_scale()
	check(hk > 1.05 and is_equal_approx(farm.player.sheet_scale("walk"), hk) and farm.player.sheet_scale("work_eat") < hk * 0.95, "主角整体放大到成人基准、吃东西表再按 sheet_scale 缩")
	var chinatsu = farm.npc_nodes.get("npc.asakura_chinatsu")
	check(chinatsu != null and chinatsu.sheet_scale(chinatsu._run) < 0.95 and chinatsu.sheet_scale(chinatsu._walk) == 1.0, "朝仓千夏跑步图按 sheet_scale 缩、走路图不缩")
	var konagi = farm.npc_nodes.get("npc.hamano_konagi")
	check(konagi != null and konagi.body_k < 0.8 and konagi.body_xf().get_scale().x < 0.8, "滨野小凪（儿童）整体画小")
	test_hero_bed_after_blink()
	test_villager_own_beds()
	test_villager_bed_route()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame
	print("Clear farm regress body: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ---------- 量图（同 measure_sheet_scale.py） ----------

func _img(path: String) -> Image:
	var im := Image.load_from_file(ProjectSettings.globalize_path(path))
	if im != null: im.convert(Image.FORMAT_RGBA8)
	return im


func _bbox(im: Image, r: Rect2i, thr: float) -> Rect2i:
	var x0 := r.end.x
	var y0 := r.end.y
	var x1 := -1
	var y1 := -1
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if im.get_pixel(x, y).a * 255.0 > thr:
				x0 = mini(x0, x); x1 = maxi(x1, x); y0 = mini(y0, y); y1 = maxi(y1, y)
	return Rect2i() if x1 < 0 else Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


func _head_width(im: Image, r: Rect2i) -> float:
	var b := _bbox(im, r, 128.0)
	if b.size == Vector2i.ZERO: return 0.0
	var best := 0
	for y in range(b.position.y, b.position.y + maxi(1, int(b.size.y * 0.25))):
		var first := -1
		var last := -1
		for x in range(b.position.x, b.end.x):
			if im.get_pixel(x, y).a * 255.0 > 128.0:
				if first < 0: first = x
				last = x
		if first >= 0: best = maxi(best, last - first + 1)
	return float(best)


func _center_height(im: Image, r: Rect2i) -> float:
	var b := _bbox(im, r, 100.0)
	if b.size == Vector2i.ZERO: return 0.0
	var cx := b.position.x + b.size.x / 2
	var col := _bbox(im, Rect2i(cx - 8, r.position.y, 16, r.size.y), 100.0)
	return 0.0 if col.size == Vector2i.ZERO else float(b.end.y - col.position.y)


func _row0_median(im: Image, cell: Vector2i, fn: Callable) -> float:
	var vals: Array = []
	for i in im.get_width() / cell.x:
		var v: float = fn.call(im, Rect2i(i * cell.x, 0, cell.x, cell.y))
		if v > 0.0: vals.append(v)
	if vals.is_empty(): return 0.0
	vals.sort()
	var n := vals.size()
	return vals[n / 2] if n % 2 == 1 else (vals[n / 2 - 1] + vals[n / 2]) * 0.5


func _hero_comp(dir: String, sheet: String) -> Image:
	var base: Image = null
	for layer in HERO_LAYERS:
		var p := "%s%s_%s.png" % [dir, sheet, layer]
		if not FileAccess.file_exists(p): continue
		var im := _img(p)
		if base == null:
			base = im
		elif im.get_size() == base.get_size():
			base.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i.ZERO)
	return base


# ---------- ① 动作表缩放 ----------

## 村民跑步图：头宽 × sheet_scale ≈ 同季节走路图头宽
func test_villager_run_scale() -> void:
	var anchors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/pose_anchors.json"))
	var dirs := DirAccess.get_directories_at("res://assets/characters")
	var tested := 0
	for who in dirs:
		if who.begins_with("protagonist"): continue
		for season in ["", "_summer", "_autumn", "_winter"]:
			var wp := "res://assets/characters/%s/walk%s.png" % [who, season]
			var rp := "res://assets/characters/%s/run%s.png" % [who, season]
			if not FileAccess.file_exists(wp) or not FileAccess.file_exists(rp): continue
			var k := float(anchors.get(who, {}).get("sheet_scale", {}).get("run" + season, 1.0))
			tested += 1
			_check_run(_img(wp), _img(rp), k, "%s run%s" % [who, season])
	check(tested >= 150, "量了 %d 张村民跑步图" % tested)


## 跑步图乘 sheet_scale 后：头宽比、身高比的几何平均差 ≤6%，各自差 ≤12%（跑步图是大头比例，同 measure_sheet_scale.py）
func _check_run(walk: Image, run: Image, k: float, label: String) -> void:
	var hw := _row0_median(walk, CELL, _head_width)
	var hr := _row0_median(run, CELL, _head_width) * k
	var tw := _row0_median(walk, CELL, _center_height)
	var tr := _row0_median(run, CELL, _center_height) * k
	if hw <= 0.0 or tw <= 0.0:
		check(false, label + " 量不出走路图")
		return
	var geo := sqrt(hr / hw * tr / tw)
	check(absf(geo - 1.0) <= TOL and absf(hr / hw - 1.0) <= 2.0 * TOL and absf(tr / tw - 1.0) <= 2.0 * TOL,
		"%s 画出来和走路图一样大（×%.3f 后头宽比 %.3f、身高比 %.3f）" % [label, k, hr / hw, tr / tw])


## 主角：跑步同上、吃喝钓竿收包按身高，乘 sheet_scale 后和走路图一样大
## 主角：只量人体（头宽 = 头发层宽，身高 = 头发层顶到身体、鞋层底；举过头顶的手和物品、鱼竿、食物、工具都不算），
## 每张动作表乘 sheet_scale 后，头宽比、身高比的几何平均和走路图差 ≤6%（量法同 measure_sheet_scale.py）。
func _hero_body(dir: String, sheet: String, cell: Vector2i) -> Vector2:
	var hair := _img("%s%s_hair.png" % [dir, sheet]) if FileAccess.file_exists("%s%s_hair.png" % [dir, sheet]) else null
	if hair == null: return Vector2.ZERO
	var body: Array = []
	for l in ["body", "shoes", "bottom", "top"]:
		var p := "%s%s_%s.png" % [dir, sheet, l]
		if FileAccess.file_exists(p): body.append(_img(p))
	var ws: Array = []
	var hs: Array = []
	for i in hair.get_width() / cell.x:
		var r := Rect2i(i * cell.x, 0, cell.x, cell.y)
		var hb := _bbox(hair, r, 128.0)
		var bottom := -1
		for im in body:
			var bb := _bbox(im, r, 128.0)
			if bb.size != Vector2i.ZERO: bottom = maxi(bottom, bb.end.y)
		if hb.size != Vector2i.ZERO and bottom > 0:
			ws.append(float(hb.size.x))
			hs.append(float(bottom - hb.position.y))
	if ws.is_empty(): return Vector2.ZERO
	ws.sort()
	hs.sort()
	return Vector2(ws[ws.size() / 2] if ws.size() % 2 else (ws[ws.size() / 2 - 1] + ws[ws.size() / 2]) * 0.5,
		hs[hs.size() / 2] if hs.size() % 2 else (hs[hs.size() / 2 - 1] + hs[hs.size() / 2]) * 0.5)


## 一张表某一行的直立身高（同 measure_sheet_scale.py 的 hero_rows）：各帧身高（头发层顶到身体、鞋层底）从高到低前一半的中位数，弯腰、跳起的帧不算
func _row_upright(dir: String, sheet: String, cell: Vector2i, row: int) -> float:
	var hair := _img("%s%s_hair.png" % [dir, sheet])
	var body: Array = []
	for l in ["body", "shoes", "bottom", "top"]:
		var p := "%s%s_%s.png" % [dir, sheet, l]
		if FileAccess.file_exists(p): body.append(_img(p))
	var hs: Array = []
	for i in hair.get_width() / cell.x:
		var r := Rect2i(i * cell.x, row * cell.y, cell.x, cell.y)
		var hb := _bbox(hair, r, SEEN)
		var bottom := -1
		for im in body:
			var bb := _bbox(im, r, SEEN)
			if bb.size != Vector2i.ZERO: bottom = maxi(bottom, bb.end.y)
		if hb.size != Vector2i.ZERO and bottom > 0: hs.append(float(bottom - hb.position.y))
	if hs.is_empty(): return 0.0
	hs.sort()
	var top: Array = hs.slice(hs.size() / 2)
	return top[top.size() / 2] if top.size() % 2 else (top[top.size() / 2 - 1] + top[top.size() / 2]) * 0.5


func test_hero_sheet_scale() -> void:
	for who in ["protagonist", "protagonist_female"]:
		var dir := "res://assets/characters/%s/" % who
		var anchors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "anchors.json"))
		var scales: Dictionary = anchors.get("sheet_scale", {})
		check(not anchors.has("carry_scale"), "%s 不再有单独的 carry_scale（举东西并进 sheet_scale，别两套叠加）" % who)
		var walk := _hero_body(dir, "walk", CELL)
		var sheets := {"run": CELL, "carry": CELL, "pickup": CELL, "hold_low": CELL, "stash": WORK, "fishcast": WORK, "fishwait": WORK}
		for f in DirAccess.get_files_at(dir):
			if f.begins_with("work_") and f.ends_with("_hair.png"): sheets[f.trim_suffix("_hair.png")] = WORK
		for sheet in sheets:
			var b := _hero_body(dir, sheet, sheets[sheet])
			if b == Vector2.ZERO: continue
			var kv = scales.get(sheet, 1.0)
			var k := float(kv[0]) if kv is Array else float(kv)
			var geo := sqrt(b.x * k / walk.x * b.y * k / walk.y)
			check(absf(geo - 1.0) <= TOL, "%s %s 做动作时人体和站着一样大（×%.3f 后头宽比 %.3f、身高比 %.3f）" % [who, sheet, k, b.x * k / walk.x, b.y * k / walk.y])
			# 四个方向一样大（2026-11-22）：上面只量朝下那一行、容差 6%（约 7 源像素），四个方向之间差多少没人管。
			# 同一张表四行姿势一样：每行直立身高 × 这一行的缩放，和朝下那行差 ≤2 源像素
			if sheet == "run":
				# 跑步按头对齐（2026-11-23 用户：跑步头比站着大）：每个方向头的大小 × 缩放，和走路同方向差 ≤2%
				for row in 4:
					var hw := _row_head(dir, "walk", row) * _row_value(scales.get("walk", 1.0), row)
					var hr := _row_head(dir, "run", row) * _row_value(kv, row)
					check(hw > 0.0 and absf(hr / hw - 1.0) <= 0.02, "%s 跑步第 %d 行（下上左右）头大小 %.1f，站着 %.1f，差要 ≤2%%" % [who, row, hr, hw])
			elif _img("%s%s_hair.png" % [dir, sheet]).get_height() / sheets[sheet].y == 4:
				var base := _row_upright(dir, sheet, sheets[sheet], 0) * _row_value(kv, 0)
				for row in range(1, 4):
					var h := _row_upright(dir, sheet, sheets[sheet], row) * _row_value(kv, row)
					check(absf(h - base) <= FRAME_TOL, "%s %s 第 %d 行（下上左右）直立身高 %.1f，朝下那行 %.1f，差要 ≤2" % [who, sheet, row, h, base])


## ⑤四个方向、每一帧一样大（2026-11-22 用户：四个方向站着、跑步时大小都不一样；11-19 那次只量了朝下那一行，这里男女主角每个方向每一帧都量）。
## 量法：每一帧的头顶线 =（格子底 − 头发层顶）× sheet_scale 这一行 + sheet_foot 这一行；脚底线 =（格子底 − 身体、鞋层底）× 同样的缩放 + 抬高量。
## 都是离格子底多少源像素（画的时候以格子底为基准缩放，同 prop.gd），基准是走路图朝下的站立帧。
##   站立（走路、浴巾走路四个方向的站立帧）：身高、脚底线和基准差 ≤2。
##   走路（四个方向每一帧）：头顶线差 ≤2；脚不悬空（脚底线不高过基准 2）；迈出去的脚最多伸到基准线下 6（朝上走时后脚朝镜头伸得低，是透视，不是变大）。
##   跑步（四个方向每一帧）：腾空、屈膝的帧腿是蜷的，身高天然矮 5～10，不能逐帧卡身高，改成——
##     每一帧头顶线起伏 ≤7、脚不沉到基准线下 2；每个方向贴地帧（脚底线差 ≤2）至少 4 帧；直立帧身高（各帧从高到低前一半的中位数）差 ≤2。
const FRAME_TOL := 2.0
const SEEN := 127.5  # 透明度 128 及以上算看得见（同 measure_sheet_scale.py 的 HERO_THR）
const STRIDE_REACH := 6.0
const RUN_BOB := 7.0


## 一帧的 (头顶线, 脚底线)：离格子底多少源像素，已乘这一行的缩放、加上抬高量；量不到返回 (-1, -1)
func _frame_lines(hair: Image, body: Array, row: int, frame: int, k: float, lift: float) -> Vector2:
	var r := Rect2i(frame * CELL.x, row * CELL.y, CELL.x, CELL.y)
	var hb := _bbox(hair, r, SEEN)
	var bottom := -1
	for im in body:
		var bb := _bbox(im, r, SEEN)
		if bb.size != Vector2i.ZERO: bottom = maxi(bottom, bb.end.y)
	if hb.size == Vector2i.ZERO or bottom < 0: return Vector2(-1, -1)
	return Vector2(float(r.end.y - hb.position.y) * k + lift, float(r.end.y - bottom) * k + lift)


## sheet_scale、sheet_foot 四行的表是 4 个数（朝下、朝上、朝左、朝右），单行的是一个数
## 一行头有多大（同 measure_sheet_scale.py 的 hero_heads，2026-11-23）：头发层加额头皮肤层看得见的像素面积开方，各帧中位数
func _row_head(dir: String, sheet: String, row: int) -> float:
	var hair := _img(dir + sheet + "_hair.png")
	var skin: Image = _img(dir + sheet + "_hairskin.png") if FileAccess.file_exists(dir + sheet + "_hairskin.png") else null
	var vals: Array = []
	for f in hair.get_width() / CELL.x:
		var n := 0
		for y in CELL.y:
			for x in CELL.x:
				var px := Vector2i(f * CELL.x + x, row * CELL.y + y)
				if hair.get_pixelv(px).a * 255.0 > SEEN or (skin != null and skin.get_pixelv(px).a * 255.0 > SEEN): n += 1
		if n > 0: vals.append(sqrt(float(n)))
	vals.sort()
	return 0.0 if vals.is_empty() else (vals[vals.size() / 2] if vals.size() % 2 else (vals[vals.size() / 2 - 1] + vals[vals.size() / 2]) * 0.5)


func _row_value(v, row: int) -> float:
	return float(v[row]) if v is Array else float(v)


func test_hero_four_dirs() -> void:
	var dir_names := ["朝下", "朝上", "朝左", "朝右"]
	for who in ["protagonist", "protagonist_female"]:
		var dir := "res://assets/characters/%s/" % who
		var anchors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "anchors.json"))
		var scales: Dictionary = anchors.get("sheet_scale", {})
		var foots: Dictionary = anchors.get("sheet_foot", {})
		var ref := Vector2(-1, -1)
		for sheet in ["walk", "walk_towel", "run"]:
			var hair := _img(dir + sheet + "_hair.png")
			var body: Array = []
			for l in ["body", "shoes", "bottom", "top"]:
				if FileAccess.file_exists(dir + sheet + "_" + l + ".png"): body.append(_img(dir + sheet + "_" + l + ".png"))
			var n: int = hair.get_width() / CELL.x
			var stand_frame: int = n / 2 - 1  # 同 prop.gd 的 walk_frame：8 帧的表第 3 帧是站姿
			for row in 4:
				var k := _row_value(scales.get(sheet, 1.0), row)
				var lift := _row_value(foots.get(sheet, 0.0), row)
				var lines: Array = []
				for f in n: lines.append(_frame_lines(hair, body, row, f, k, lift))
				if ref.x < 0.0: ref = lines[stand_frame]  # 走路图朝下站立帧
				var ref_h := ref.x - ref.y
				var where := "%s %s %s" % [who, sheet, dir_names[row]]
				if sheet != "run":
					var st: Vector2 = lines[stand_frame]
					check(st.x >= 0.0 and absf((st.x - st.y) - ref_h) <= FRAME_TOL and absf(st.y - ref.y) <= FRAME_TOL, "%s 站立帧身高 %.1f、脚底线 %.1f，基准 %.1f、%.1f，差要 ≤2" % [where, st.x - st.y, st.y, ref_h, ref.y])
				if sheet == "walk":
					for f in n:
						var l: Vector2 = lines[f]
						check(l.x >= 0.0 and absf(l.x - ref.x) <= FRAME_TOL, "%s 第 %d 帧头顶线 %.1f，基准 %.1f，差要 ≤2" % [where, f, l.x, ref.x])
						check(l.y - ref.y <= FRAME_TOL and ref.y - l.y <= STRIDE_REACH, "%s 第 %d 帧脚底线 %.1f，基准 %.1f：悬空不能超过 2、迈出去的脚不能低过 6" % [where, f, l.y, ref.y])
				elif sheet == "run":
					var contact := 0
					var hs: Array = []
					for f in n:
						var l: Vector2 = lines[f]
						check(l.x >= 0.0 and absf(l.x - ref.x) <= RUN_BOB, "%s 第 %d 帧头顶线 %.1f，基准 %.1f，起伏要 ≤7" % [where, f, l.x, ref.x])
						check(ref.y - l.y <= FRAME_TOL, "%s 第 %d 帧脚底线 %.1f，基准 %.1f：脚不能沉到地面线下 2" % [where, f, l.y, ref.y])
						if absf(l.y - ref.y) <= FRAME_TOL: contact += 1
						hs.append(l.x - l.y)
					check(contact >= 4, "%s 贴地帧（脚底线和站姿差 ≤2）有 %d 帧，至少 4 帧" % [where, contact])
					hs.sort()
					var top: Array = hs.slice(hs.size() / 2)
					var h: float = top[top.size() / 2] if top.size() % 2 else (top[top.size() / 2 - 1] + top[top.size() / 2]) * 0.5
					# 2026-11-23 起跑步按头对齐，身子压低本来就比站着矮：直立身高只要不比站姿高、矮不超过一成
					check(h <= ref_h + 3.0 and h >= ref_h * 0.9, "%s 直立帧身高 %.1f，站姿 %.1f：最多高 3、矮不超过一成" % [where, h, ref_h])


## ④站姿身高分档：每人站姿身高 × 整体缩放 = 成人基准 × 阶段倍数 × 个人修正；成人之间差 ≤3%，儿童 ≤ 成人的 0.8，青少年在两者之间，老人略矮
func test_stand_heights() -> void:
	var H = load("res://runtime/character_heights.gd")
	var d: Dictionary = H.data()
	var adult := float(d.adult_src)
	var adults: Array = []
	for who in d.stand_src:
		var stage := str(d.life_stage.get(who, "成年人"))
		var shown: float = float(d.stand_src[who]) * float(H.body_scale(who))
		var want := adult * float(d.tiers[stage]) * float(d.personal.get(who, 1.0))
		check(absf(shown / want - 1.0) < 0.01, "%s（%s）站着 %.1f 源像素，应为 %.1f" % [who, stage, shown, want])
		match stage:
			"儿童": check(shown <= adult * 0.8, "%s 儿童明显比大人矮（%.1f）" % [who, shown])
			"青少年": check(shown > adult * 0.8 and shown <= adult * 0.9, "%s 少年介于儿童和大人之间（%.1f）" % [who, shown])
			"老年人": check(shown < adult and shown >= adult * 0.9, "%s 老人略矮（%.1f）" % [who, shown])
			_: adults.append(shown)
	adults.sort()
	check(adults.size() >= 40 and adults[-1] / adults[0] <= 1.07, "成人（含主角）身高差收在设定写明的高矮以内（%.1f～%.1f）" % [adults[0], adults[-1]])
	# 实测站姿身高和图一致（换了走路图忘了重量就过不了）
	for who in ["asakura_chinatsu", "hamano_konagi", "kurokawa_genzo"]:
		var im := _img("res://assets/characters/%s/walk.png" % who)
		var best := 0.0
		for i in im.get_width() / CELL.x: best = maxf(best, _center_height(im, Rect2i(i * CELL.x, 0, CELL.x, CELL.y)))
		check(absf(best - float(d.stand_src[who])) <= 1.0, "%s 表里的站姿身高和走路图一致" % who)


# ---------- ③ 主角上床 ----------

func test_hero_bed_after_blink() -> void:
	farm.session._area = "farm"
	farm.session.set_player_position(farm.Map.SPAWN)
	farm._enter_home()
	var home: Dictionary = farm.state.get("decor", {}).get("home", {})
	var bed: String = home.keys().filter(func(k): return str(home[k]) == "decor_bed")[0]
	var b := Vector2i(int(bed.get_slice(",", 0)), int(bed.get_slice(",", 1)))
	var pos := (Vector2(b.x + 2, b.y + 1) + Vector2(0.5, 0.9)) * 16.0
	farm.session.set_player_position(pos)
	farm.player.position = pos
	var seat: Dictionary = {}
	for f in [Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2.RIGHT]:
		farm.player.facing = f
		var s: Dictionary = farm._seat_target()
		if str(s.get("pose", "")) == "lie":
			seat = s
			break
	check(not seat.is_empty(), "自家床边找得到床")
	if seat.is_empty(): return
	farm.set_process(true)
	var prev: bool = farm.UiMotion.reduced
	farm.UiMotion.reduced = false
	# 先问（2026-11-19 用户定顺序）：对着床只弹“要睡觉吗？”，人还站着
	farm._lie_down(seat)
	check(farm.player.seat_pose == "" and is_instance_valid(farm.modal) and farm.modal_kind == "confirm", "先问要不要睡，还没上床")
	farm._close_modal()
	var day := int(farm.session.view().day)
	# 选是 → 黑一下：黑透时坐上床（_blink 的 at_dark），之后还要 BLINK_LIGHT 秒才完全亮回
	farm._lie_down_in_dark(seat)
	check(farm.player.seat_pose == "lie" and farm.player.sleepwear, "黑透时上床、换好睡衣")
	farm._tick_chairs(farm.BLINK_LIGHT - 0.02)
	check(farm.player.cat_frame() == "lie_edge" and not is_instance_valid(farm.modal), "完全亮回时还坐在床沿（lie_edge），过程没在黑幕里演完")
	check(farm._player_bed_moving(), "坐床沿时床的被子前挡不盖在人前面（不然只看见空床）")
	farm._tick_chairs(0.2)
	check(farm.player.cat_frame() == "lie_edge", "亮回后坐床沿还看得到一会儿")
	farm._tick_chairs(0.15)
	check(farm.player.cat_frame() == "lie_in" and int(farm.session.view().day) == day, "再钻被子（lie_in），还没睡")
	farm._tick_chairs(0.19)
	check(farm.player.cat_frame() == "lie" and not farm._player_bed_moving(), "躺好，被子前挡盖上")
	farm._tick_chairs(0.05)
	check(int(farm.session.view().day) == day + 1, "盖好被子就睡（问过了，不再弹窗）")
	farm.UiMotion.reduced = prev
	farm.set_process(false)


# ---------- ② 村民各用自己的床 ----------

func _ticks(n: int, dt := 0.02) -> void:
	for i in n:
		for who in farm.npc_nodes: farm.npc_nodes[who]._process(dt)
		farm._tick_chairs(dt)


func test_villager_own_beds() -> void:
	var now := int(farm.session.view().minute)
	farm.session.advance_time(float(25 * 60 - now), false)
	farm._sync_view()
	var rooms := {}
	for c in farm.characters:
		if str(c.get("seat", {}).get("pose", "")) == "lie": rooms[str(c.area)] = true
	var lying := 0
	var own := 0
	for area in rooms:
		farm.session._area = area
		farm._apply_area()
		farm._update_npcs()
		_ticks(2)
		for c in farm.characters:
			if str(c.area) != area or str(c.get("seat", {}).get("pose", "")) != "lie": continue
			var n = farm.npc_nodes.get(c.id)
			if n == null: continue
			lying += 1
			var id := str(c.id).trim_prefix("npc.")
			var dir := "res://assets/characters/%s/" % id
			n._held = "lie"
			n._lag = Vector2.ZERO
			n._pose_amt = 0.20
			check(n.layer_part()[0] == n._walk, "%s 在既定床边站定" % id)
			n._pose_amt = 0.45
			var edge: Array = n.layer_part()
			check(edge[0] == n._sit_sheet and edge[3].position.x == 192, "%s 在床边画本人的侧坐格" % id)
			n._pose_amt = 1.0
			var part: Array = n.layer_part()
			var ok: bool = part[0].resource_path == dir + "pose.png" and part[3].position.x >= 288 and part[3].end.x <= 384
			check(ok, "%s 的闭眼头来自自己的第四格" % id)
			if ok: own += 1
	check(lying >= 40, "凌晨一点 %d 个村民躺在床上" % lying)
	check(own == lying, "%d / %d 个躺床村民都用自己的分层睡头" % [own, lying])


## ⑤村民上床不穿床、不瞬移（2026-11-19 用户）：从床的另一侧来时先绕到床尾外面、再到坐床沿那一侧的站点；一路每一段都不进床的范围；
## 到了站点才坐上床。早上站起来以后从站点绕回去。
func test_villager_bed_route() -> void:
	var tested := 0
	for area in ["room_asakura_2f", "room_smithy_2f", "room_grocery_2f", "room_restaurant_2f"]:
		farm.session._area = area
		farm._apply_area()
		farm._update_npcs()
		_ticks(2)
		tested += _route_room()
	check(tested >= 6, "验了 %d 个村民的上床走法" % tested)


func _route_room() -> int:
	var tested := 0
	for who in farm.npc_nodes:
		var n = farm.npc_nodes[who]
		if not n.visible or n.seat_id == "" or n.seat_pose != "lie": continue
		var bed: Dictionary = farm.session._seat_by_id(n.seat_id)
		var stand: Vector2 = farm._bed_stand(who, bed)
		if bed.is_empty() or stand == Vector2.INF: continue
		tested += 1
		check(load("res://runtime/villager_routes.gd").walkable(n.area_id, n.position), "%s 的床边站点能站（不在墙里、家具里；靠墙时换侧）" % who)
		var foot: Vector2 = bed.foot
		var art_scale: Vector2 = bed.get("art_scale", Vector2.ONE)
		var half := float(bed.size.x) * art_scale.x / 8.0
		var tall := float(bed.size.y) * art_scale.y / 4.0
		var goal := (foot + stand).round()
		check(absf(goal.x - foot.x) > half * 0.8, "%s 的床边站点在床外侧（离中线 %.1f，床半宽 %.1f）" % [who, absf(goal.x - foot.x), half])
		var start := Vector2(foot.x - signf(stand.x) * (half + 10.0), foot.y - tall * 0.5)  # 从另一侧床边来
		farm._bed_route.erase(who)
		var path: Array = [start]
		var arrived := false
		for i in 80:
			arrived = farm._bed_walk(who, n, bed, goal, start if i == 0 else n.position)  # 之后每帧：画面上走到了上一个路点
			if path[-1] != n.position: path.append(n.position)
			n._lag = Vector2.ZERO  # 画面上走到了
			if arrived: break
		check(arrived and n.position == goal, "%s 最后停在自己那一侧的站点" % who)
		var crossed := false
		for i in path.size() - 1:
			for t in 21:
				var q: Vector2 = (path[i] as Vector2).lerp(path[i + 1], t / 20.0)
				if absf(q.x - foot.x) < half - 1.0 and q.y > foot.y - tall + 1.0 and q.y < foot.y - 1.0: crossed = true
		var max_step := 0.0
		for i in path.size() - 1: max_step = maxf(max_step, (path[i] as Vector2).distance_to(path[i + 1]))
		check(max_step <= farm.BED_WALK * farm.NpcSprite.TICK + 1.0, "%s 一步步走过去，不瞬移（最大一步 %.1f）" % [who, max_step])
		check(not crossed and path.size() >= 3, "%s 从另一侧来时绕床尾走，不穿过床（%s）" % [who, path])
		farm._bed_route.erase(who)
	return tested
