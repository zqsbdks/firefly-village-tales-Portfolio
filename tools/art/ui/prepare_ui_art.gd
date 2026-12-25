extends SceneTree
## 界面美术（2026-11-08，用户：界面美术也要做）：ChatGPT 出的部件表（品红底，几行几件）切成单张存进 assets/ui/。
## Godot_console --headless --path . --script res://tools/art/ui/prepare_ui_art.gd -- <原图> <名字1:宽,名字2:宽,…> [grid=N] [merge=F] [out=res://目录]
## 按不透明像素连成的块切开，按行从上到下、每行从左到右排，依次对上名字（写 - 跳过）；“:宽”是存图的宽度像素（不写不缩）。
## 比最大块的 1% 还小的碎点并进最近的块。去品红底的做法同 prepare_world_art.gd（按品红含量估透明度，再把品红减掉）。

## 存到哪：默认 assets/ui/，参数 out=res://… 改到别的目录（小游戏素材用）。
var OUT := "res://assets/ui/"
## 粗分连通块的格子边长（像素）；挨得很近的件（如叠着的索引贴）用 grid=1 或 2。
var _grid := 4
## 比最大块的这个比例还小的块并进最近的块（风线、闪光点这类碎笔画）。
var _merge := 0.01


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("UI 用法：<原图> <名字1:宽,…>")
		quit(1)
		return
	var src := args[0]
	var img := Image.load_from_file(ProjectSettings.globalize_path(src) if src.begins_with("res://") else src)
	img.convert(Image.FORMAT_RGBA8)
	_key(img)
	for a in args:
		if a.begins_with("merge="):
			_merge = float(a.substr(6))
		if a.begins_with("grid="):
			_grid = maxi(1, int(a.substr(5)))
		if a.begins_with("out="):
			OUT = a.substr(4).trim_suffix("/") + "/"
	var boxes := _boxes(img)
	var names := args[1].split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	print("UI 块数 %d，名字 %d" % [boxes.size(), names.size()])
	var at := 0  # 名字前面带 + 的（如 +icon_wind:32）和下一块合成一件
	for raw_spec in names:
		if at >= boxes.size():
			break
		var spec := raw_spec.strip_edges()
		var rect := boxes[at]
		at += 1
		if spec.begins_with("+") and at < boxes.size():
			rect = rect.merge(boxes[at])
			at += 1
			spec = spec.substr(1)
		if spec == "-" or spec == "":
			continue
		var name := spec.get_slice(":", 0)
		var piece := img.get_region(rect.grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
		if spec.contains(":"):
			var w := int(spec.get_slice(":", 1))
			if w > 0 and w < piece.get_width():
				piece.resize(w, maxi(1, roundi(piece.get_height() * float(w) / piece.get_width())), Image.INTERPOLATE_LANCZOS)
		piece.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
		print("UI %s %dx%d（原块 %s）" % [name, piece.get_width(), piece.get_height(), rect])
	quit()


## 去品红底：离纯品红越近越透明，半透明的边减掉品红成分。
func _key(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var d := Vector3(c.r - 1.0, c.g, c.b - 1.0).length()
			if d < 0.18:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var a := clampf((d - 0.18) / 0.4, 0.0, 1.0)
			if a < 1.0:
				c = Color(clampf((c.r - (1.0 - a)) / a, 0, 1), clampf(c.g / a, 0, 1), clampf((c.b - (1.0 - a)) / a, 0, 1), a)
			img.set_pixel(x, y, c)


## 不透明块的外框：先按 4×4 格粗分连通块，碎点并进最近的大块，再按行排序。
func _boxes(img: Image) -> Array[Rect2i]:
	var gw := ceili(img.get_width() / float(_grid))
	var gh := ceili(img.get_height() / float(_grid))
	var solid := PackedByteArray()
	solid.resize(gw * gh)
	for gy in gh:
		for gx in gw:
			var on := 0
			for yy in range(gy * _grid, mini(gy * _grid + _grid, img.get_height())):
				for xx in range(gx * _grid, mini(gx * _grid + _grid, img.get_width())):
					if img.get_pixel(xx, yy).a > 0.1:
						on = 1
						break
				if on == 1:
					break
			solid[gy * gw + gx] = on
	var seen := PackedByteArray()
	seen.resize(gw * gh)
	var rects: Array = []  # [Rect2i, 格数]
	for i in gw * gh:
		if solid[i] == 0 or seen[i] == 1:
			continue
		var stack := [i]
		seen[i] = 1
		var lo := Vector2i(i % gw, i / gw)
		var hi := lo
		var n := 0
		while not stack.is_empty():
			var k: int = stack.pop_back()
			n += 1
			var p := Vector2i(k % gw, k / gw)
			lo = Vector2i(mini(lo.x, p.x), mini(lo.y, p.y))
			hi = Vector2i(maxi(hi.x, p.x), maxi(hi.y, p.y))
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + o
				if q.x < 0 or q.y < 0 or q.x >= gw or q.y >= gh:
					continue
				var j := q.y * gw + q.x
				if solid[j] == 1 and seen[j] == 0:
					seen[j] = 1
					stack.append(j)
		rects.append([Rect2i(lo * _grid, (hi - lo + Vector2i.ONE) * _grid), n])
	var biggest := 0
	for r in rects:
		biggest = maxi(biggest, r[1])
	var big: Array = []
	var small: Array = []
	for r in rects:
		(big if r[1] >= biggest * _merge else small).append(r)
	for s in small:
		var best := -1
		var bd := INF
		for j in big.size():
			var d := (Vector2(big[j][0].get_center()) - Vector2(s[0].get_center())).length()
			if d < bd:
				bd = d
				best = j
		if best >= 0:
			big[best][0] = big[best][0].merge(s[0])
	big.sort_custom(func(a, b): return a[0].position.y < b[0].position.y)
	var rows: Array = []
	for r in big:
		if rows.is_empty() or r[0].get_center().y > rows[-1][1]:
			rows.append([[r[0]], r[0].end.y])
		else:
			rows[-1][0].append(r[0])
			rows[-1][1] = maxi(rows[-1][1], r[0].end.y)
	var out: Array[Rect2i] = []
	for row in rows:
		var items: Array = row[0]
		# 从左到右；左边对齐的（同一列竖着排的）从上到下。
		items.sort_custom(func(a, b): return a.position.x < b.position.x - 12 or (absi(a.position.x - b.position.x) <= 12 and a.position.y < b.position.y))
		for it in items:
			out.append(it)
	return out


