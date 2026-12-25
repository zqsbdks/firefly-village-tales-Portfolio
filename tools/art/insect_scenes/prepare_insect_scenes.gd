extends SceneTree
## 捉虫近景切图（2026-11-10）：把 art_work/insect_scenes_20261110/raw/ 里到了的原图切成游戏用的单件，没到的跳过。
## Godot_console --headless --path . --script res://tools/art/insect_scenes/prepare_insect_scenes.gd [-- --selftest]
## - 品红底的图：去底，按 LAYOUT 的排法（每排几件）切开，各自裁到实际大小、缩到 sheets.json 写的宽度（只缩不放）、去紫边，
##   名字照 sheets.json 的 name；use 以“地图”开头的存 assets/map_world/marks/，其余存 assets/minigames/investigate/。
## - 两张整屏背景：缩到和现有 bg.png 一样宽，存 assets/minigames/investigate/。
## - 物品批次画过的调查物母版（assets/items/survey/）另缩出地图版：落叶堆三季、朽木和带雪的朽木，存 assets/map_world/marks/。
## 切完跑一次导入（Godot_console --headless --path . --import），游戏里按文件名找图（investigate_view.gd 的 SCENE、farm.gd 的 _draw_mark），不用改代码。
## --selftest：自己造一套品红底假图（色块）走一遍，只写 .test_runs/ins_selftest/，检查每张都切出该有的件数。
const BATCH := "res://art_work/insect_scenes_20261110/"
const NEAR := "res://assets/minigames/investigate/"
const MARKS := "res://assets/map_world/marks/"
const SURVEY_DIR := "res://assets/items/survey/"
## 每张品红底原图的排法：从上到下每排几件。
const LAYOUT := {"ins_leaves_brown.png": [3, 3], "ins_leaves_autumn.png": [3, 3], "ins_leaves_soil.png": [1], "ins_bits.png": [3, 3],
	"ins_log_big.png": [1], "ins_log_soil.png": [1], "ins_hollow_cover.png": [2, 2], "ins_marks.png": [5]}
## 整屏背景（不是品红底）和存下来的宽度。
const FILL := ["ins_hollow_bg.png", "ins_bg_forest.png"]
const FILL_W := 1672
## 调查物母版 → 地图版：名字 → [母版, 宽（源像素，一格 64）]。
const SURVEY := {"leaf_pile_spring": ["map_03_1_master.png", 80], "leaf_pile_autumn": ["map_03_2_master.png", 80],
	"leaf_pile_winter": ["map_03_3_master.png", 80], "log": ["map_04_1_master.png", 120], "log_snow": ["map_04_2_master.png", 120]}


func _initialize() -> void:
	var selftest := OS.get_cmdline_user_args().has("--selftest")
	var raw := BATCH + "raw/"
	var near := NEAR
	var marks := MARKS
	var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BATCH + "sheets.json"))
	if selftest:
		raw = "res://.test_runs/ins_selftest/raw/"
		near = "res://.test_runs/ins_selftest/near/"
		marks = "res://.test_runs/ins_selftest/marks/"
		_make_test_sheets(raw, sheets)
	var done := 0
	var bad := 0
	var missing := []
	for file in sheets:
		var path := ProjectSettings.globalize_path(raw + file)
		if not FileAccess.file_exists(path):
			missing.append(file)
			continue
		var img := Image.load_from_file(path)
		img.convert(Image.FORMAT_RGBA8)
		var cells: Array = sheets[file]
		if file in FILL:
			if img.get_width() > FILL_W:
				img.resize(FILL_W, roundi(img.get_height() * float(FILL_W) / img.get_width()), Image.INTERPOLATE_LANCZOS)
			_save(img, near + str(cells[0].name) + ".png")
			done += 1
			continue
		_key(img)
		var rects := _split(img, LAYOUT[file])
		if rects.size() != cells.size():
			print("INSECT_SCENES 切不对 %s：要 %d 件，切出 %d 件" % [file, cells.size(), rects.size()])
			bad += 1
			continue
		# 一张图里各件要的大小一样的（几堆落叶、几帧碎屑、几块盖片）按同一个比例缩，帧之间不忽大忽小；大小不一样的（地图标记）各按各的
		var same := cells.all(func(c): return int(c.size[0]) == int(cells[0].size[0]))
		var widest := 0
		for r in rects: widest = maxi(widest, r.size.x)
		for i in rects.size():
			var piece := img.get_region(rects[i])
			if same: _shrink(piece, roundi(piece.get_width() * minf(1.0, float(cells[i].size[0]) / widest)))
			else: _shrink(piece, int(cells[i].size[0]))
			_despill(piece)
			_save(piece, (marks if str(cells[i].use).begins_with("地图") else near) + str(cells[i].name) + ".png")
		done += 1
	var derived := 0
	if not selftest:
		for name in SURVEY:
			var src := ProjectSettings.globalize_path(SURVEY_DIR + str(SURVEY[name][0]))
			if not FileAccess.file_exists(src): continue
			var master := Image.load_from_file(src)
			master.convert(Image.FORMAT_RGBA8)
			_shrink(master, int(SURVEY[name][1]))
			_save(master, marks + name + ".png")
			derived += 1
	print("INSECT_SCENES 切好 %d 张，切不对 %d 张，还没到 %d 张%s；母版缩出地图版 %d 件" % [done, bad, missing.size(), ("（" + "、".join(missing) + "）") if not missing.is_empty() else "", derived])
	quit(1 if bad > 0 or (selftest and not missing.is_empty()) else 0)


func _save(img: Image, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	img.save_png(ProjectSettings.globalize_path(path))
	print("INSECT_SCENES %s %dx%d" % [path, img.get_width(), img.get_height()])


## 缩到指定宽度（只缩不放）；先把透明处的颜色补成旁边的颜色，缩小后边缘不发黑。
func _shrink(img: Image, width: int) -> void:
	if img.get_width() <= width: return
	img.fix_alpha_edges()
	img.resize(width, maxi(1, roundi(img.get_height() * float(width) / img.get_width())), Image.INTERPOLATE_LANCZOS)


## 按排法切：先按横向投影里最宽的空白分排，每排再按纵向投影里最宽的空白分件，最后各自裁到实际大小。
func _split(img: Image, rows: Array) -> Array[Rect2i]:
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var per_row := PackedInt32Array()
	per_row.resize(h)
	for y in h:
		for x in w:
			if data[(y * w + x) * 4 + 3] > 25: per_row[y] += 1
	var ycuts := _cuts(_smooth(per_row, 5), rows.size())
	var out: Array[Rect2i] = []
	for r in rows.size():
		var per_col := PackedInt32Array()
		per_col.resize(w)
		for y in range(ycuts[r], ycuts[r + 1]):
			for x in w:
				if data[(y * w + x) * 4 + 3] > 25: per_col[x] += 1
		var xcuts := _cuts(_smooth(per_col, 12), int(rows[r]))
		for c in int(rows[r]):
			var box := _bbox(data, w, Rect2i(xcuts[c], ycuts[r], xcuts[c + 1] - xcuts[c], ycuts[r + 1] - ycuts[r]))
			if box.size.x > 0: out.append(box)
	return out


func _bbox(data: PackedByteArray, w: int, rect: Rect2i) -> Rect2i:
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-1, -1)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if data[(y * w + x) * 4 + 3] > 25:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0: return Rect2i()
	return Rect2i(lo, hi - lo + Vector2i.ONE).grow(3).intersection(rect)


## 以下三个照 tools/art/minigames/slice_rows.gd：投影抹平、取最宽的 n-1 段空白下刀、去品红底。
func _smooth(p: PackedInt32Array, r: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(p.size())
	for i in p.size():
		var m := 0
		for j in range(maxi(0, i - r), mini(p.size(), i + r + 1)): m = maxi(m, p[j])
		out[i] = m
	return out


func _cuts(p: PackedInt32Array, n: int) -> PackedInt32Array:
	var lo := 0
	while lo < p.size() - 1 and p[lo] == 0: lo += 1
	var hi := p.size() - 1
	while hi > lo and p[hi] == 0: hi -= 1
	var runs := []  # [长度, 中点]
	var i := lo
	while i <= hi:
		if p[i] == 0:
			var j := i
			while j <= hi and p[j] == 0: j += 1
			runs.append([j - i, (i + j) / 2])
			i = j
		else:
			i += 1
	runs.sort_custom(func(a, b): return a[0] > b[0])
	var mids := []
	for k in mini(n - 1, runs.size()): mids.append(runs[k][1])
	mids.sort()
	var cuts := PackedInt32Array([0])
	for m in mids: cuts.append(m)
	cuts.append(p.size())
	return cuts


func _key(img: Image) -> void:
	var d := img.get_data()
	for i in range(0, d.size(), 4):
		var r := d[i] / 255.0
		var g := d[i + 1] / 255.0
		var b := d[i + 2] / 255.0
		var dist := sqrt((r - 1.0) * (r - 1.0) + g * g + (b - 1.0) * (b - 1.0))
		if dist < 0.18:
			d[i] = 0; d[i + 1] = 0; d[i + 2] = 0; d[i + 3] = 0
		elif dist < 0.58:
			var a := (dist - 0.18) / 0.4
			d[i] = clampi(roundi((r - (1.0 - a)) / a * 255.0), 0, 255)
			d[i + 1] = clampi(roundi(g / a * 255.0), 0, 255)
			d[i + 2] = clampi(roundi((b - (1.0 - a)) / a * 255.0), 0, 255)
			d[i + 3] = roundi(a * 255.0)
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)


## 去紫边（照 tools/art/minigames/despill.gd）：红、蓝都比绿高出的那部分减掉。
func _despill(img: Image) -> void:
	var d := img.get_data()
	for i in range(0, d.size(), 4):
		if d[i + 3] == 0: continue
		var excess := mini(d[i], d[i + 2]) - d[i + 1]
		if excess > 8:
			d[i] -= excess
			d[i + 2] -= excess
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)


## 自测用的假图：品红底上按排法画色块（每件一个椭圆，颜色各不相同），整屏背景画成纯色加中间一个深色洞。
func _make_test_sheets(raw: String, sheets: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(raw))
	for file in sheets:
		var img: Image
		if file in FILL:
			img = Image.create(1672, 941, false, Image.FORMAT_RGBA8)
			img.fill(Color("5a4630") if file == "ins_hollow_bg.png" else Color("4f4a2c"))
			if file == "ins_hollow_bg.png": _oval(img, Vector2(836, 470), Vector2(184, 141), Color("2a1d12"))
		else:
			img = Image.create(1536, 1024, false, Image.FORMAT_RGBA8)
			img.fill(Color(1, 0, 1))
			var rows: Array = LAYOUT[file]
			var n := 0
			for r in rows.size():
				for c in int(rows[r]):
					var cell := Vector2(1536.0 / int(rows[r]), 1024.0 / rows.size())
					var wide: bool = file in ["ins_leaves_soil.png", "ins_log_big.png", "ins_log_soil.png"]
					_oval(img, Vector2((c + 0.5) * cell.x, (r + 0.5) * cell.y), Vector2(cell.x * (0.42 if wide else 0.36), cell.y * (0.2 if wide else 0.3)), Color.from_hsv(fmod(0.08 + n * 0.07, 1.0), 0.55, 0.7))
					n += 1
		img.save_png(ProjectSettings.globalize_path(raw + file))


func _oval(img: Image, at: Vector2, r: Vector2, color: Color) -> void:
	for y in range(maxi(0, int(at.y - r.y)), mini(img.get_height(), int(at.y + r.y) + 1)):
		for x in range(maxi(0, int(at.x - r.x)), mini(img.get_width(), int(at.x + r.x) + 1)):
			var d := Vector2((x - at.x) / r.x, (y - at.y) / r.y)
			if d.length_squared() <= 1.0: img.set_pixel(x, y, color)
