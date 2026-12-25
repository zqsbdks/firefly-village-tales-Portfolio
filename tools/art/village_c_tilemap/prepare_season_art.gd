extends SceneTree
## 把 ChatGPT 画的夏、秋、冬三季素材（和房子的冬天版、室内墙纸地板）处理成和春天那张同名、同尺寸的图，
## 放进 assets/map_village_c/<季节>/，地图换季时按名字换上（见 map_root.gd 的 set_season）。不用窗口也能跑：
## Godot_console --headless --path . --script res://tools/art/village_c_tilemap/prepare_season_art.gd -- <命令> <原图> <名字…>
## 命令：
##   texture <原图> <名字>：一张图里从左到右三块方形纹理（夏、秋、冬）→ 各取中间、缩到 512、四边交叉过渡成无缝。
##   seasons <原图> <名字>：一件东西画三季（从左到右夏、秋、冬）→ 各自缩到春天那张的高度、按脚底对齐放进同样大的画布。
##   row <原图> <季节> <名字1,名字2,…>：一季画好几件（从左到右按名字顺序，写 - 的那件跳过）→ 同上对齐。
##   house <原图> <名字> [季节]：房子的季节版（不写季节是冬天） → 缩到春天那张图块图里房子的大小，放在同一位置。
##   source <原图> <春天原图> <每季几件>：转换工具用的原图（崖直段、石阶、崖端头）画三季，三行从上到下夏、秋、冬，
##     每件缩到春天原图里对应那件的大小、放在同一位置，存进 art_work/village_c_tilemap_20261105/seasons/<季节>/（同名），
##     当时再跑转换工具的换季模式只重新合成崖的图块。转换工具 build_village_c_map.gd 2026-11-15 已删（村中心 C 已是图块版，
##     三季崖图块已在 assets/map_village_c/<季节>/），这个命令只留着说明那批原图怎么来的。
##   floors <原图> <名字1,名字2,名字3>：室内地板，一张图里从左到右三块 → 各取中间、缩到 512、四边交叉过渡成无缝，
##     再缩成 128×128（每世界单位 4 像素，2 格一循环，木板约四分之一格宽），存成 assets/map_format/interior/<名字>.png。
##   walls <原图> <名字1,名字2,名字3>：室内墙纸，三段竖条（上墙顶木线、中墙纸、下踢脚线）→ 各缩成 64×192、
##     左右两边交叉过渡（一列一列接起来无缝），存进同一目录。
## 背景认纯品红 #FF00FF 或透明；切件按不透明像素连成的块，太小的碎点并进最近的大块。
## 春天的图从 assets/map_village_c/spring/<名字>.png 读（当初是转换工具 build_village_c_map.gd 存在那里的，转换工具 11-15 已删）。

## 素材目录：默认村中心 C；命令末尾加 root=res://assets/<目录>/ 处理别的（2026-11-08：正式地图第二批 map_world、农场 map_farm）。
var OUT := "res://assets/map_village_c/"
const SOURCES := "res://art_work/village_c_tilemap_20261105/seasons/"
const INTERIOR := "res://assets/map_format/interior/"
const SEASONS := ["summer", "autumn", "winter"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("root="): OUT = a.substr(5)
	args = PackedStringArray(Array(args).filter(func(a): return not str(a).begins_with("root=")))
	var raw := Image.load_from_file(ProjectSettings.globalize_path(args[1]))
	raw.convert(Image.FORMAT_RGBA8)
	_clear_background(raw)
	match args[0]:
		"texture":
			var parts := _pieces(raw, 3)
			for k in 3:
				_save(_seamless(_square(raw.get_region(parts[k]))), SEASONS[k], args[2])
		"seasons":
			var parts := _pieces(raw, 3)
			for k in 3:
				_save(_fit(raw.get_region(parts[k]), _spring(args[2])), SEASONS[k], args[2])
		"row":
			var names := args[3].split(",")
			var parts := _pieces(raw, names.size())
			for k in names.size():
				if names[k] != "-":
					_save(_fit(raw.get_region(parts[k]), _spring(names[k])), args[2], names[k])
		"house":
			var parts := _pieces(raw, 1)
			# 第 4 个参数是季节（2026-11-08 房子也出夏秋冬），不写是冬天。
			_save(_house(raw.get_region(parts[0]), _spring(args[2])), args[3] if args.size() > 3 else "winter", args[2])
		"floors", "walls":
			var names: PackedStringArray = args[2].split(",")
			var parts := _pieces(raw, names.size())
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(INTERIOR))
			for k in names.size():
				var piece := raw.get_region(_tight(raw, parts[k]))
				var img := _seamless(_square(piece)) if args[0] == "floors" else _wall(piece)
				if args[0] == "floors":
					img.resize(128, 128, Image.INTERPOLATE_LANCZOS)
				img.save_png(ProjectSettings.globalize_path(INTERIOR + names[k] + ".png"))
				print("INTERIOR %s %dx%d" % [names[k], img.get_width(), img.get_height()])
		"source":
			var spring := Image.load_from_file(ProjectSettings.globalize_path(args[2]))
			spring.convert(Image.FORMAT_RGBA8)
			var k := int(args[3])
			var homes := _pieces(spring, k).map(func(r): return _tight(spring, r))
			var parts := _pieces(raw, 3 * k, 3)
			for i in 3:
				var out := Image.create(spring.get_width(), spring.get_height(), false, Image.FORMAT_RGBA8)
				for j in k:
					var art := raw.get_region(_tight(raw, parts[i * k + j]))
					art.resize(homes[j].size.x, homes[j].size.y, Image.INTERPOLATE_LANCZOS)
					out.blend_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), homes[j].position)
				var path: String = SOURCES + SEASONS[i] + "/" + args[2].get_file()
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
				out.save_png(ProjectSettings.globalize_path(path))
				print("SEASON %s %s %dx%d" % [SEASONS[i], path.get_file(), out.get_width(), out.get_height()])
	quit()


## 春天那张（同名），在 assets/map_village_c/spring/。
func _spring(name: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(OUT + "spring/" + name + ".png"))
	img.convert(Image.FORMAT_RGBA8)
	return img


func _save(img: Image, season: String, name: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + season))
	var path := OUT + season + "/" + name + ".png"
	img.save_png(ProjectSettings.globalize_path(path))
	print("SEASON %s %s %dx%d" % [season, name, img.get_width(), img.get_height()])


## 品红底（R、B 高，G 低）和接近品红的杂边都改成透明。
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
	# 边上混进品红的像素（细枝、雪边）：按品红含量估出透明度，再把品红减掉。只动挨着背景 2 格内的，粉花、紫花本身不动。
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


## 按不透明像素连成的块切件（先缩小 4 倍找块，快），取最大的 n 块，从左到右排（rows 行时先分行）。
func _pieces(img: Image, n: int, rows := 1) -> Array:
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
	var boxes := []
	for i in w * h:
		if solid[i] == 0 or seen[i] == 1:
			continue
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
		boxes.append({"count": count, "rect": Rect2i(lo * s, (hi - lo + Vector2i.ONE) * s)})
	boxes.sort_custom(func(a, b): return a.count > b.count)
	var big := boxes.slice(0, n)
	# 小碎块（叶子尖、草尖）并进离得最近的大块
	for b in boxes.slice(n):
		var best = null
		var bd := INF
		for g in big:
			var d: float = Vector2(g.rect.get_center()).distance_to(Vector2(b.rect.get_center()))
			if d < bd:
				bd = d
				best = g
		if best != null and bd < 200.0:
			best.rect = best.rect.merge(b.rect)
	# 排成 rows 行：先按上下分行，每行再从左到右
	big.sort_custom(func(a, b): return a.rect.get_center().y < b.rect.get_center().y)
	var ordered := []
	for r in rows:
		var line := big.slice(r * n / rows, (r + 1) * n / rows)
		line.sort_custom(func(a, b): return a.rect.position.x < b.rect.position.x)
		ordered.append_array(line)
	return ordered.map(func(g): return g.rect.grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))


## 一块里真正有画的范围（整张图里的坐标）。
func _tight(img: Image, r: Rect2i) -> Rect2i:
	var u := img.get_region(r).get_used_rect()
	return Rect2i(r.position + u.position, u.size)


## 纹理：去掉四边 6% 再取中间最大的正方形，缩到 512。
func _square(img: Image) -> Image:
	var m := int(minf(img.get_width(), img.get_height()) * 0.06)
	var n := mini(img.get_width(), img.get_height()) - 2 * m
	var sq := img.get_region(Rect2i((img.get_width() - n) / 2, (img.get_height() - n) / 2, n, n))
	sq.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	return sq


## 无缝：原图和错开半张的自己按权重混合，权重在中间为 1、往四边过渡到 0（过渡带占边长的四分之一），
## 四边取的是错开那张的中间部分，所以上下左右接起来连续；错开那张自己的接缝落在中间，被原图盖住。
func _seamless(img: Image) -> Image:
	var n := img.get_width()
	var out := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var m := n / 4.0
	for y in n:
		for x in n:
			var wx := clampf(minf(x + 0.5, n - x - 0.5) / m, 0.0, 1.0)
			var wy := clampf(minf(y + 0.5, n - y - 0.5) / m, 0.0, 1.0)
			var w := smoothstep(0.0, 1.0, minf(wx, wy))
			var a := img.get_pixel(x, y)
			var b := img.get_pixel((x + n / 2) % n, (y + n / 2) % n)
			out.set_pixel(x, y, a.lerp(b, 1.0 - w))
	return out


## 墙纸竖条：缩成 64×192（一格宽、三格高），同地面的无缝做法但只做左右：和左右错开半张的自己混合，
## 两边取错开那张的中间，一列列并排时接得上。
func _wall(piece: Image) -> Image:
	var img := piece.duplicate()
	img.resize(64, 192, Image.INTERPOLATE_LANCZOS)
	var out := img.duplicate()
	for y in 192:
		for x in 64:
			var w := smoothstep(0.0, 1.0, clampf(minf(x + 0.5, 63.5 - x) / 16.0, 0.0, 1.0))
			out.set_pixel(x, y, img.get_pixel((x + 32) % 64, y).lerp(img.get_pixel(x, y), w))
	return out


## 单件：缩到春天那张里东西的高度（按不透明范围），底边中点对齐春天那张的底边中点，放进同样大的画布。
func _fit(piece: Image, spring: Image) -> Image:
	var sb := _bbox(spring)
	var pb := _bbox(piece)
	var art := piece.get_region(pb)
	var k := float(sb.size.y) / art.get_height()
	art.resize(maxi(1, roundi(art.get_width() * k)), sb.size.y, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(spring.get_width(), spring.get_height(), false, Image.FORMAT_RGBA8)
	var cx := sb.position.x + sb.size.x / 2.0
	out.blend_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), Vector2i(roundi(cx - art.get_width() / 2.0), sb.end.y - art.get_height()))
	return out


## 房子：缩到春天图块图里房子的不透明范围那么大，放在同一位置（门、墙身、挡路都对得上）。
func _house(piece: Image, spring: Image) -> Image:
	var sb := _bbox(spring)
	var art := piece.get_region(_bbox(piece))
	art.resize(sb.size.x, sb.size.y, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(spring.get_width(), spring.get_height(), false, Image.FORMAT_RGBA8)
	out.blend_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), sb.position)
	return out


func _bbox(img: Image) -> Rect2i:
	var r := img.get_used_rect()
	return r if r.size != Vector2i.ZERO else Rect2i(Vector2i.ZERO, img.get_size())
