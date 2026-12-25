extends SceneTree
## 正式地图新画的素材（2026-11-08，ChatGPT 网页版出图，美术标准 §19）处理成 assets/map_world/spring/ 里的图。
## Godot_console --headless --path . --script res://tools/art/map_grid/prepare_world_art.gd -- <命令> …
## 命令：
##   object <原图> <名字> <宽度像素>：一件东西（房子、桥、大摆设）→ 去品红底、按不透明范围裁、等比缩到给的宽度（只缩不放）。
##   pieces <原图> <名字1,名字2,…> <最高那件的高度像素>：一排几件（从左到右按名字顺序，写 - 的跳过）→ 按不透明像素连成的块切开，
##     太小的碎点并进最近的大块；所有件按同一比例缩（最高那件缩到给的高度），各自裁边存。
##   texture <原图> <名字>：一块地面纹理 → 取中间最大的方块、缩到 512、四边交叉过渡成无缝。
##   strip <原图> <名字> <高度像素>：一段能左右接的横条（石垣、栏杆）→ 去底、裁边、缩到给的高度，左右两端交叉过渡成无缝。
##   despill <图> <名字>：已处理好的图整张去品红残色（网眼、缝隙里残留的粉色），存成给的名字。
## 背景认纯品红 #FF00FF；边上混了品红的像素按品红含量估出透明度再减掉（同 prepare_season_art.gd）。

const OUT := "res://assets/map_world/spring/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var raw := Image.load_from_file(ProjectSettings.globalize_path(args[1]))
	raw.convert(Image.FORMAT_RGBA8)
	match args[0]:
		"object":
			_clear_background(raw)
			var img := _crop(raw)
			var w := int(args[3])
			if img.get_width() > w: img.resize(w, maxi(1, roundi(img.get_height() * float(w) / img.get_width())), Image.INTERPOLATE_LANCZOS)
			_save(img, args[2])
		"pieces":
			_clear_background(raw)
			var names: PackedStringArray = args[2].split(",")
			var parts := _split(raw, names.size())
			var tallest := 1
			for p in parts: tallest = maxi(tallest, p.get_height())
			var f := minf(1.0, float(args[3]) / tallest)
			for i in mini(names.size(), parts.size()):
				if names[i] == "-": continue
				var p: Image = parts[i]
				# 名字后面写 @高度 的那件单独缩到这个高度（一张图里几件大小不成比例时用）。
				var name := names[i]
				var g := f
				if name.contains("@"):
					g = minf(1.0, float(name.get_slice("@", 1)) / p.get_height())
					name = name.get_slice("@", 0)
				if g < 1.0: p.resize(maxi(1, roundi(p.get_width() * g)), maxi(1, roundi(p.get_height() * g)), Image.INTERPOLATE_LANCZOS)
				_save(p, name)
		"texture":
			var n := mini(raw.get_width(), raw.get_height())
			var img := raw.get_region(Rect2i((raw.get_width() - n) / 2, (raw.get_height() - n) / 2, n, n))
			img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			_save(_seamless(img), args[2])
		"strip3":
			# 一段横条的夏、秋、冬三季（从左到右三段）→ 各自去底、裁边、缩到给的高度、左右无缝，存进 assets/map_world/<季节>/（美术标准 §15）。
			_clear_background(raw)
			var parts := _split(raw, 3)
			var h := int(args[3])
			for k in mini(3, parts.size()):
				var img: Image = parts[k]
				img.resize(maxi(1, roundi(img.get_width() * float(h) / img.get_height())), h, Image.INTERPOLATE_LANCZOS)
				var season: String = ["summer", "autumn", "winter"][k]
				var dir := "res://assets/map_world/%s/" % season
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
				_wrap_x(img).save_png(ProjectSettings.globalize_path(dir + args[2] + ".png"))
				print("PREP %s/%s %dx%d" % [season, args[2], img.get_width(), img.get_height()])
		"despill":
			# 已处理好的图里网眼、缝隙这类不挨着外面背景的地方还留着品红残色：整张按品红含量去掉（只用在没有粉紫色内容的图上）。
			for y in raw.get_height():
				for x in raw.get_width():
					var c := raw.get_pixel(x, y)
					var s := minf(c.r, c.b) - c.g
					if c.a == 0.0 or s < 0.12: continue
					var a := clampf(1.0 - s, 0.05, 1.0)
					raw.set_pixel(x, y, Color((c.r - s) / a, c.g / a, (c.b - s) / a, c.a * a) if a > 0.3 else Color(0, 0, 0, 0))
			_save(raw, args[2])
		"strip":
			_clear_background(raw)
			var img := _crop(raw)
			var h := int(args[3])
			img.resize(maxi(1, roundi(img.get_width() * float(h) / img.get_height())), h, Image.INTERPOLATE_LANCZOS)
			_save(_wrap_x(img), args[2])
	quit()


func _save(img: Image, name: String) -> void:
	var path := ProjectSettings.globalize_path(OUT + name + ".png")
	img.save_png(path)
	# 自查用的小预览（.test_runs/preview/，不进仓库）：最宽 360 像素，透明处垫浅灰。
	var pv := img.duplicate()
	if pv.get_width() > 360: pv.resize(360, maxi(1, roundi(pv.get_height() * 360.0 / pv.get_width())), Image.INTERPOLATE_BILINEAR)
	var bg := Image.create(pv.get_width(), pv.get_height(), false, Image.FORMAT_RGBA8)
	bg.fill(Color(0.85, 0.85, 0.85))
	bg.blend_rect(pv, Rect2i(Vector2i.ZERO, pv.get_size()), Vector2i.ZERO)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.test_runs/preview/"))
	bg.save_png(ProjectSettings.globalize_path("res://.test_runs/preview/" + name + ".png"))
	print("PREP %s %dx%d" % [name, img.get_width(), img.get_height()])


func _clear_background(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var cleared := PackedByteArray()
	cleared.resize(w * h)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a == 0.0 or (c.r > 0.75 and c.b > 0.75 and c.g < 0.35):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				cleared[y * w + x] = 1
	for y in h:
		for x in w:
			if cleared[y * w + x] == 1:
				continue
			var c := img.get_pixel(x, y)
			var s := minf(c.r, c.b) - c.g
			if s < 0.15 or not _near(cleared, w, h, x, y, 2):
				continue
			var a := clampf(1.0 - s, 0.05, 1.0)
			img.set_pixel(x, y, Color((c.r - s) / a, c.g / a, (c.b - s) / a, c.a * a))


func _near(mask: PackedByteArray, w: int, h: int, x: int, y: int, r: int) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var nx := x + dx
			var ny := y + dy
			if nx >= 0 and ny >= 0 and nx < w and ny < h and mask[ny * w + nx] == 1:
				return true
	return false


func _crop(img: Image) -> Image:
	var r := img.get_used_rect()
	return img.get_region(r) if r.size.x > 0 else img


## 按不透明像素（alpha > 0.1）连成的块切开，从左到右排；比最大块的 2% 还小的碎点并进最近的块。
func _split(img: Image, want: int) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var label := PackedInt32Array()
	label.resize(w * h)
	var boxes := []
	var sizes := []
	for y in h:
		for x in w:
			var i := y * w + x
			if label[i] != 0 or img.get_pixel(x, y).a <= 0.1: continue
			var id := boxes.size() + 1
			var stack := [i]
			label[i] = id
			var lo := Vector2i(x, y)
			var hi := Vector2i(x, y)
			var n := 0
			while not stack.is_empty():
				var j: int = stack.pop_back()
				n += 1
				var cx := j % w
				var cy := j / w
				lo = Vector2i(mini(lo.x, cx), mini(lo.y, cy))
				hi = Vector2i(maxi(hi.x, cx), maxi(hi.y, cy))
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = cx + d.x
					var ny: int = cy + d.y
					if nx < 0 or ny < 0 or nx >= w or ny >= h: continue
					var k := ny * w + nx
					if label[k] == 0 and img.get_pixel(nx, ny).a > 0.1:
						label[k] = id
						stack.append(k)
			boxes.append(Rect2i(lo, hi - lo + Vector2i.ONE))
			sizes.append(n)
	var biggest := 0
	for s in sizes: biggest = maxi(biggest, s)
	var keep := []
	for i in boxes.size():
		if sizes[i] >= biggest * 0.02: keep.append(i)
	# 碎点并进中心最近的大块
	var merged := {}
	for k in keep: merged[k] = boxes[k]
	for i in boxes.size():
		if i in keep: continue
		var best := -1
		var gap := INF
		for k in keep:
			var d: float = Vector2(boxes[i].get_center()).distance_to(Vector2(boxes[k].get_center()))
			if d < gap:
				gap = d
				best = k
		if best >= 0: merged[best] = merged[best].merge(boxes[i])
	var order := keep.duplicate()
	order.sort_custom(func(a, b): return merged[a].position.x < merged[b].position.x)
	var out := []
	for k in order:
		var r: Rect2i = merged[k]
		var piece := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
		for y in r.size.y:
			for x in r.size.x:
				var src := Vector2i(r.position.x + x, r.position.y + y)
				var lab := label[src.y * w + src.x]
				# 只拿属于这一块（或并进来的碎点）的像素，相邻件的边不混进来
				if lab != 0 and (lab - 1 == k or (not (lab - 1) in keep and r.has_point(src))):
					piece.set_pixel(x, y, img.get_pixel(src.x, src.y))
		out.append(_crop(piece))
	if out.size() != want: print("PREP 注意：切出 %d 件，要 %d 件" % [out.size(), want])
	return out


func _seamless(img: Image) -> Image:
	var n := img.get_width()
	var out := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var m := n / 4.0
	for y in n:
		for x in n:
			var wx := clampf(minf(x + 0.5, n - x - 0.5) / m, 0.0, 1.0)
			var wy := clampf(minf(y + 0.5, n - y - 0.5) / m, 0.0, 1.0)
			var w := smoothstep(0.0, 1.0, minf(wx, wy))
			out.set_pixel(x, y, img.get_pixel(x, y).lerp(img.get_pixel((x + n / 2) % n, (y + n / 2) % n), 1.0 - w))
	return out


## 横条左右无缝：和左右错开半张的自己混合，两端取错开那张的中间。
func _wrap_x(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var out := img.duplicate()
	var m := w / 4.0
	for y in h:
		for x in w:
			var t := smoothstep(0.0, 1.0, clampf(minf(x + 0.5, w - x - 0.5) / m, 0.0, 1.0))
			out.set_pixel(x, y, img.get_pixel((x + w / 2) % w, y).lerp(img.get_pixel(x, y), t))
	return out
