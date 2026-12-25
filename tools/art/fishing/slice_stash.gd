extends SceneTree
## 钓鱼收鱼动作切图（2026-11-12，art_work/fishing_minigame_20261112，主管出图）：
## fm_stash_<m|f>.png「收鱼」4×4（朝下、朝上、朝左、朝右各 4 帧：举过头顶、捧到胸前、往身侧一收、拍手），标记色和走路图一样。
## 切法和 tools/art/fishing/slice_fishing.gd 完全相同（按裤子加鞋子高度对齐走路图、鞋底在 224×224 格子底往上 28 像素、拆身体、上衣、裤子、鞋子四层），
## 存 assets/characters/<主角>/stash_<层>.png，头顶位置并进 anchors.json 的 stash。原图不进 git。
## 用法：godot --headless --path . --script res://tools/art/fishing/slice_stash.gd [-- <原图目录>]
const SLICER := "res://tools/art/characters/slice_characters.gd"
const RAW := "res://art_work/fishing_minigame_20261112/raw/"
const CHAR_CELL := Vector2i(96, 128)
const CHAR_BODY_H := 116
const TOOL_CELL := Vector2i(224, 224)
const TOOL_FOOT := 28
const HEROES := [["m", "protagonist"], ["f", "protagonist_female"]]
const SHEETS := [["stash", "fm_stash_%s.png"]]
var ch


func _initialize() -> void:
	ch = load(SLICER).new()
	var raw_dir := RAW
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: raw_dir = str(args[0]).trim_suffix("/") + "/"
	for h in HEROES:
		var base := _base(str(h[1]))
		for sh in SHEETS:
			var path: String = raw_dir + str(sh[1]) % str(h[0])
			_sheet(path if path.begins_with("res://") or path.contains(":") else path, str(h[1]), str(sh[0]), base)
	quit()


## 主角走路原图按 slice_characters.gd 的缩法切好的整张（量腿高对齐用）。
func _base(id: String) -> Image:
	var raw = ch._load(id, "walk")
	var cells: Array = ch._cells(raw, 4, 4)
	var hs := cells.map(func(c): return c.size.y)
	hs.sort()
	var k := float(CHAR_BODY_H) / float(hs[8])
	var img := Image.create(CHAR_CELL.x * 4, CHAR_CELL.y * 4, false, Image.FORMAT_RGBA8)
	for i in 16:
		ch._paste(img, raw.get_region(cells[i]), k, i, CHAR_CELL)
	return img


func _sheet(path: String, id: String, kind: String, base: Image) -> void:
	var raw := Image.load_from_file(ProjectSettings.globalize_path(path))
	if raw == null:
		print("读不到 ", path)
		return
	raw.convert(Image.FORMAT_RGBA8)
	ch._key(raw)
	var cells: Array = ch._cells(raw, 4, 4)
	if cells.size() != 16:
		print("%s 只切出 %d 格" % [path, cells.size()])
		return
	var ks := []
	for row in 4:
		var bl := _legs_box(base, Rect2i(0, row * CHAR_CELL.y, CHAR_CELL.x, CHAR_CELL.y))
		for c in 4:
			var tl := _legs_box(raw, cells[row * 4 + c])
			if bl.size.y > 4 and tl.size.y > 4: ks.append(float(bl.size.y) / float(tl.size.y))
	if ks.is_empty():
		print("%s 找不到裤子和鞋子的标记色" % path)
		return
	ks.sort()
	var k: float = ks[ks.size() / 2]
	var out := Image.create(TOOL_CELL.x * 4, TOOL_CELL.y * 4, false, Image.FORMAT_RGBA8)
	var clipped := 0
	for i in 16:
		var legs := _legs_box(raw, cells[i])
		if legs.size.y <= 4: legs = cells[i]
		var piece := raw.get_region(cells[i])
		ch._shadow(piece)
		piece.resize(maxi(1, roundi(piece.get_width() * k)), maxi(1, roundi(piece.get_height() * k)), Image.INTERPOLATE_LANCZOS)
		var cx := roundi((legs.get_center().x - cells[i].position.x) * k)
		var foot := roundi((legs.end.y - cells[i].position.y) * k)
		var cellr := Rect2i((i % 4) * TOOL_CELL.x, (i / 4) * TOOL_CELL.y, TOOL_CELL.x, TOOL_CELL.y)
		var at := cellr.position + Vector2i(TOOL_CELL.x / 2 - cx, TOOL_CELL.y - TOOL_FOOT - foot)
		var dst := Rect2i(at, piece.get_size()).intersection(cellr)
		var lost := 0
		var total := 0
		for y in piece.get_height():
			for x in piece.get_width():
				if piece.get_pixel(x, y).a > 0.5:
					total += 1
					if not dst.has_point(at + Vector2i(x, y)): lost += 1
		if lost > total * 0.02: clipped += 1
		out.blend_rect(piece, Rect2i(dst.position - at, dst.size), dst.position)
	var dir := "res://assets/characters/%s/" % id
	ch.cell_size = TOOL_CELL
	ch.out_dir = dir
	ch._layers(out, kind, id)
	_int_anchors(dir + "anchors.json")
	print("%s %s：比例 %.3f%s" % [id, kind, k, "，有 %d 帧超出格子被裁掉" % clipped if clipped > 0 else ""])


func _legs_box(img: Image, r: Rect2i) -> Rect2i:
	var blue := PackedInt32Array()
	var red := PackedInt32Array()
	blue.resize(r.size.y)
	red.resize(r.size.y)
	var xs := 0.0
	var nx := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if c.s > 0.45 and c.h > 0.55 and c.h < 0.72:
				blue[y - r.position.y] += 1
			elif c.s > 0.55 and c.v > 0.3 and (c.h < 0.04 or c.h > 0.94) and y > r.position.y + r.size.y / 2:
				red[y - r.position.y] += 1
	var most := 0
	for v in blue:
		most = maxi(most, v)
	var need := maxi(3, int(most * 0.15))
	# 裤子：够多的行里最长的一段
	var top := -1
	var best := 0
	var run_start := -1
	for y in r.size.y + 1:
		var ok := y < r.size.y and blue[y] >= need
		if ok and run_start < 0:
			run_start = y
		elif not ok and run_start >= 0:
			if y - run_start > best:
				best = y - run_start
				top = run_start
			run_start = -1
	if top < 0:
		return Rect2i()
	var bottom := top + best - 1
	for y in range(top, r.size.y):
		if red[y] >= 3:
			bottom = maxi(bottom, y)
	for y in range(top, bottom + 1):
		for x in range(r.position.x, r.end.x):
			var c := img.get_pixel(x, r.position.y + y)
			if c.a >= 0.5 and ((c.s > 0.45 and c.h > 0.55 and c.h < 0.72) or (c.s > 0.55 and c.v > 0.3 and (c.h < 0.04 or c.h > 0.94))):
				xs += x
				nx += 1
	var cx := roundi(xs / maxi(1, nx))
	return Rect2i(cx - 10, r.position.y + top, 21, bottom - top + 1)


## Godot 读回 anchors.json 时整数都变成小数，写回去会把 rod_tips.py 量的竿尖（fishcast_tip、fishwait_tip，原来是整数）改成 142.0 这样；这里把竿尖改回整数，头顶位置本来就是小数写法，不动。
func _int_anchors(res_path: String) -> void:
	var path := ProjectSettings.globalize_path(res_path)
	var doc = JSON.parse_string(FileAccess.get_file_as_string(path))
	for k in doc:
		if str(k).ends_with("_tip"): doc[k] = _ints(doc[k])
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(doc, " "))


func _ints(v):
	if v is Dictionary:
		var d := {}
		for k in v: d[k] = _ints(v[k])
		return d
	if v is Array: return v.map(func(x): return _ints(x))
	if v is float and v == floorf(v): return int(v)
	return v
