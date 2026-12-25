extends "res://tools/art/map_grid/prepare_room_art.gd"
## 升级与修复建筑室内的切图（2026-11-10）：照 art_work/upgrade_interiors_20261109/sheets.json，把 raw/ 里已经到的原图去品红底、
## 按排切件、缩成正式大小（每格 64 源像素，只缩不放）：
## - 家具、固定件、配偶房摆设 → assets/map_interior/upgrade/<to>.png（脚底是底边正中）；
## - 墙面竖条（upg_walls.png）→ assets/map_format/interior/<to>.png，64×192、左右无缝；
## - 牧棚地面（upg_floor_straw.png，整张是纹理）→ assets/map_format/interior/floor_straw.png，无缝后缩成 128×128。
## 缩放：默认缩到“占地宽格 × 64 − 8”像素宽；清单里写了 px 的按 px；写了 tall 的按画面上的高（格 × 64）缩；写了 cap 的最高不超过 cap 格。
## 没到的图跳过并报出来；切出来的件数和清单对不上的整张不存，报出来重画或手工处理。
## Godot_console --headless --path . --script res://tools/art/upgrade_rooms/slice_upgrade_art.gd [-- only=<原图文件名>]
##   -- placeholders：新加的四种墙面、一种地面还没有图时先生成色块占位图（已经有图的不动）。
## 切完要 --import 一次，再照 tools/art/upgrade_rooms/apply_upgrade_art.py 重新摆进室内。
const BATCH := "res://art_work/upgrade_interiors_20261109/"
const SUB := "upgrade/"
const UPG_WALLS := {"wall_greenhouse": ["bcd8d2", "8a6a48", "pillars"], "wall_barn": ["8f4a36", "6e3626", "vboards"],
	"wall_jingzhe": ["5a4030", "e6dcc6", "wainscot"], "wall_azekura": ["5c4433", "40301f", "hboards"]}
const UPG_FLOORS := {"floor_straw": ["b79a5e", "d8bd72", "diag"]}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOM_OUT + SUB))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(INTERIOR_DIR))
	if "placeholders" in args:
		_upgrade_placeholders()
		quit()
		return
	var only := ""
	for a in args:
		if a.begins_with("only="): only = a.substr(5)
	var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BATCH + "sheets.json"))
	var done := 0
	var missing: Array = []
	var bad: Array = []
	for file in sheets:
		if only != "" and file != only: continue
		var path := ProjectSettings.globalize_path(BATCH + "raw/" + file)
		if not FileAccess.file_exists(path):
			missing.append(file)
			continue
		var items: Array = sheets[file]
		var ok := true
		if file == "upg_floor_straw.png": _floor_texture(path, str(items[0].to))
		elif file == "upg_walls.png": ok = _wall_strips(path, items)
		else: ok = _cut(path, items)
		if ok: done += 1
		else: bad.append(file)
	print("切好 %d 张；还没到 %d 张 %s；件数对不上 %d 张 %s" % [done, missing.size(), JSON.stringify(missing), bad.size(), JSON.stringify(bad)])
	quit()


## 一张图里的几件：按排从上到下、每排从左到右对上清单。
func _cut(path: String, items: Array) -> bool:
	var raw := _load(path)
	_clear_background(raw)
	_clear_shadow(raw)
	var ordered := _groups(raw, items)
	if ordered.size() != items.size():
		print("BAD %s 分出 %d 件，清单 %d 件" % [path.get_file(), ordered.size(), items.size()])
		return false
	for k in items.size():
		var it: Dictionary = items[k]
		var piece := raw.get_region(_tight(raw, ordered[k]))
		var name := SUB + str(it.to)
		if it.has("tall"):
			var h := roundi(float(it.tall) * 64.0)
			if h < piece.get_height(): piece.resize(maxi(1, roundi(piece.get_width() * float(h) / piece.get_height())), h, Image.INTERPOLATE_LANCZOS)
			else: print("WARN %s 原图只有 %d 高，要 %d，不放大" % [name, piece.get_height(), h])
			_save_piece(piece, name)
		else:
			var w := int(it.px) if it.has("px") else int(it.size[0]) * 64 - 8
			if it.has("cap") and piece.get_height() * float(w) / piece.get_width() > float(it.cap) * 64.0:
				w = roundi(piece.get_width() * float(it.cap) * 64.0 / piece.get_height())
			_save_piece(_scale_to(piece, w, name), name)
	return true


## 按清单的排法分件（2026-11-11）：一件东西常由几块分开的部分组成（地球仪和凳子、铁砧和火钳、棋盘和坐垫），
## 所以不按“最大几块”挑，而是先把所有块按上下分成清单那么多排（在上下最大的空当处分开），
## 每排再按左右最大的空当分成这一排的件数。太小的碎点（少于 MIN_BLOB 个缩小格）不参加分组。
const MIN_BLOB := 12
func _groups(img: Image, items: Array) -> Array:
	var s := 4
	var w := img.get_width() / s
	var h := img.get_height() / s
	var solid := PackedByteArray()
	solid.resize(w * h)
	for y in h:
		for x in w:
			solid[y * w + x] = 1 if img.get_pixel(x * s + s / 2, y * s + s / 2).a > 0.5 else 0
	var seen := PackedByteArray()
	seen.resize(w * h)
	var blobs: Array = []
	for i in w * h:
		if solid[i] == 0 or seen[i] == 1: continue
		var lo := Vector2i(i % w, i / w)
		var hi := lo
		var count := 0
		var stack := [i]
		seen[i] = 1
		while not stack.is_empty():
			var c: int = stack.pop_back()
			count += 1
			var p := Vector2i(c % w, c / w)
			lo = lo.min(p)
			hi = hi.max(p)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and solid[q.y * w + q.x] == 1 and seen[q.y * w + q.x] == 0:
					seen[q.y * w + q.x] = 1
					stack.append(q.y * w + q.x)
		if count >= MIN_BLOB: blobs.append(Rect2i(lo * s, (hi - lo + Vector2i.ONE) * s))
	var rows := 0
	for it in items: rows = maxi(rows, int(it.row))
	var by_row := _split(blobs, rows, true)
	var out: Array = []
	for r in by_row.size():
		var count := items.filter(func(it): return int(it.row) == r + 1).size()
		for g in _split(by_row[r], count, false):
			var rect: Rect2i = g[0]
			for b in g: rect = rect.merge(b)
			out.append(rect.grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	return out


## 把一堆块分成 n 组：按上下（vertical）或左右排好，在 n-1 个最大的空当处切开（重叠的块空当是负的，不会被切开）。
func _split(blobs: Array, n: int, vertical: bool) -> Array:
	if n <= 0 or blobs.size() < n: return []
	var list := blobs.duplicate()
	var axis := func(r: Rect2i) -> int: return r.position.y if vertical else r.position.x
	var tail := func(r: Rect2i) -> int: return r.end.y if vertical else r.end.x
	list.sort_custom(func(a, b): return axis.call(a) < axis.call(b))
	var gaps: Array = []
	var reach: int = tail.call(list[0])
	for i in range(1, list.size()):
		gaps.append([axis.call(list[i]) - reach, i])
		reach = maxi(reach, tail.call(list[i]))
	gaps.sort_custom(func(a, b): return a[0] > b[0])
	var cuts: Array = gaps.slice(0, n - 1).map(func(g): return g[1])
	cuts.sort()
	var out: Array = []
	var start := 0
	for c in cuts + [list.size()]:
		out.append(list.slice(start, c))
		start = c
	return out


## 去掉 AI 画在品红底上的“暗品红阴影”（家具底下、柜子格子里、笼子里面那一圈，2026-11-11 第一批原图里很多）：
## 常规去底只认纯品红和混了品红的边，暗品红留下来就是紫边。从已经透明的地方往里扩，连着透明处的偏品红像素
## （绿很少、红蓝差不多）都变透明；花、紫色布这些被描边包着、碰不到透明处的不动。
func _clear_shadow(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var magenta := func(c: Color) -> bool:
		var lo := minf(c.r, c.b)
		return c.a > 0.0 and lo > 0.12 and c.g < 0.45 * lo and c.b > 0.45 * c.r and c.r > 0.45 * c.b
	var done := PackedByteArray()
	done.resize(w * h)
	var queue := PackedInt32Array()
	for y in h:
		for x in w:
			if not magenta.call(img.get_pixel(x, y)): continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				# 挨着透明或半透明的（去底留下的边一圈是半透明、颜色已经减掉品红，所以门槛放到 0.85）
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and img.get_pixel(q.x, q.y).a < 0.85:
					done[y * w + x] = 1
					queue.append(y * w + x)
					break
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		var p := Vector2i(c % w, c / w)
		img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or done[q.y * w + q.x] == 1: continue
			if not magenta.call(img.get_pixel(q.x, q.y)): continue
			done[q.y * w + q.x] = 1
			queue.append(q.y * w + q.x)


func _wall_strips(path: String, items: Array) -> bool:
	var raw := _load(path)
	_clear_background(raw)
	var parts := _pieces(raw, items.size())
	if parts.size() != items.size():
		print("BAD %s 找到 %d 条，清单 %d 条" % [path.get_file(), parts.size(), items.size()])
		return false
	parts.sort_custom(func(a, b): return a.position.x < b.position.x)
	for k in items.size():
		var img := _wall(raw.get_region(_tight(raw, parts[k])))
		img.save_png(ProjectSettings.globalize_path(INTERIOR_DIR + str(items[k].to) + ".png"))
		print("WALL %s %dx%d" % [items[k].to, img.get_width(), img.get_height()])
	return true


## 整张是地面纹理：取中间的正方形缩到 512，做无缝，再缩成 128×128（2 格一循环）。
func _floor_texture(path: String, name: String) -> void:
	var out := _seamless(_square(_load(path)))
	out.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	out.save_png(ProjectSettings.globalize_path(INTERIOR_DIR + name + ".png"))
	print("FLOOR %s %dx%d" % [name, out.get_width(), out.get_height()])


func _upgrade_placeholders() -> void:
	var made := 0
	for id in UPG_WALLS:
		var file := ProjectSettings.globalize_path(INTERIOR_DIR + id + ".png")
		if FileAccess.file_exists(file): continue
		var c: Array = UPG_WALLS[id]
		var img := Image.create(64, 192, false, Image.FORMAT_RGBA8)
		_pattern(img, Color(c[0]), Color(c[1]), c[2])
		img.fill_rect(Rect2i(0, 0, 64, 14), Color("6b4a33"))
		img.fill_rect(Rect2i(0, 14, 64, 3), Color("4a3222"))
		img.fill_rect(Rect2i(0, 178, 64, 14), Color("5a3d28"))
		img.save_png(file)
		made += 1
	for id in UPG_FLOORS:
		var file := ProjectSettings.globalize_path(INTERIOR_DIR + id + ".png")
		if FileAccess.file_exists(file): continue
		var c: Array = UPG_FLOORS[id]
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		_pattern(img, Color(c[0]), Color(c[1]), c[2])
		img.save_png(file)
		made += 1
	print("色块占位墙地 %d 张" % made)
