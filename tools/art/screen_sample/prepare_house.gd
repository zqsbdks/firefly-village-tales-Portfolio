extends SceneTree
## 一屏样张的房子处理：ChatGPT 原图（透明底或纯色底）→ 去底、裁到着色范围 → art_work/screen_sample_20261104/house_after.png。
## 纯色底从四边按颜色相近程度往里填（底色取四角平均），挨着房子的一圈按相近程度给半透明，不会吃进同色的白墙（墙被描边围住）。
## 运行：tools/godot/Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://tools/art/screen_sample/prepare_house.gd -- <原图> [输出 res:// 路径] [left|right]
## 一张图左右并排两栋时，第三个参数只取左半或右半。

const OUT := "res://art_work/screen_sample_20261104/house_after.png"
const TOLERANCE := 0.22

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var img := Image.load_from_file(args[0])
	img.convert(Image.FORMAT_RGBA8)
	if not _has_alpha(img): _key_out(img)
	if args.size() > 2:
		var cut := _gap_column(img)
		img = img.get_region(Rect2i(0, 0, cut, img.get_height()) if args[2] == "left" else Rect2i(cut, 0, img.get_width() - cut, img.get_height()))
	_keep_main(img)
	var used := img.get_used_rect()
	var out := img.get_region(used)
	var dst: String = args[1] if args.size() > 1 else OUT
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dst).get_base_dir())
	out.save_png(ProjectSettings.globalize_path(dst))
	print("房子：", out.get_size(), " ← ", img.get_size(), " ", ProjectSettings.globalize_path(dst))
	quit()

## 透明底原图常带零星色点和偏色的淡边：很淡的像素清掉，只留最大的一块（房子本身）。
func _keep_main(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var label := PackedInt32Array()
	label.resize(w * h)
	var sizes := [0]
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a < 0.4:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				label[y * w + x] = -1
	for i in w * h:
		if label[i] != 0: continue
		var id := sizes.size()
		var count := 0
		var stack := [i]
		label[i] = id
		while not stack.is_empty():
			var j: int = stack.pop_back()
			count += 1
			var x := j % w
			for k in [j - 1 if x > 0 else -1, j + 1 if x < w - 1 else -1, j - w, j + w]:
				if k >= 0 and k < w * h and label[k] == 0:
					label[k] = id
					stack.append(k)
		sizes.append(count)
	var main := sizes.find(sizes.max())
	for i in w * h:
		if label[i] > 0 and label[i] != main: img.set_pixel(i % w, i / w, Color(0, 0, 0, 0))

## 两栋之间的分界：在 10%～90% 范围里找完全透明的列连成的缝，取离图片中线最近的那条缝的中间；
## 找不到整条透明的缝才退回“不透明像素最少的一列”。（原来只在中间 30% 里找最少的一列，瞭望塔和水车屋的缝在 32% 处，
## 结果切在了水车上，水车左边被截掉一块。）
func _gap_column(img: Image) -> int:
	var w := img.get_width()
	var counts := PackedInt32Array()
	counts.resize(w)
	for x in w:
		var count := 0
		for y in range(0, img.get_height(), 2):
			if img.get_pixel(x, y).a > 0.4: count += 1
		counts[x] = count
	var best := -1
	var best_dist := 1 << 30
	var x := int(w * 0.1)
	while x < int(w * 0.9):
		if counts[x] == 0:
			var start := x
			while x < int(w * 0.9) and counts[x] == 0: x += 1
			var mid := (start + x - 1) / 2
			if absi(mid - w / 2) < best_dist:
				best_dist = absi(mid - w / 2)
				best = mid
		x += 1
	if best >= 0: return best
	best = w / 2
	var least := 1 << 30
	for i in range(int(w * 0.25), int(w * 0.75)):
		if counts[i] < least:
			least = counts[i]
			best = i
	push_warning("两栋之间没有整条透明的缝，按最少像素的一列切：%d" % best)
	return best

func _has_alpha(img: Image) -> bool:
	for p in [Vector2i(0, 0), Vector2i(img.get_width() - 1, 0), Vector2i(0, img.get_height() - 1), Vector2i(img.get_width() - 1, img.get_height() - 1)]:
		if img.get_pixelv(p).a < 0.5: return true
	return false

func _key_out(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var bg := Color(0, 0, 0)
	for p in [Vector2i(2, 2), Vector2i(w - 3, 2), Vector2i(2, h - 3), Vector2i(w - 3, h - 3)]: bg += img.get_pixelv(p) * 0.25
	var seen := PackedByteArray()
	seen.resize(w * h)
	var stack: Array[Vector2i] = []
	for x in w: stack.append_array([Vector2i(x, 0), Vector2i(x, h - 1)])
	for y in h: stack.append_array([Vector2i(0, y), Vector2i(w - 1, y)])
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or seen[p.y * w + p.x]: continue
		seen[p.y * w + p.x] = 1
		var c := img.get_pixelv(p)
		var d := Vector3(c.r - bg.r, c.g - bg.g, c.b - bg.b).length()
		if d > TOLERANCE * 2.0: continue
		# 越像底色越透明；边缘的混色像素去掉底色成分。
		var a := clampf((d - TOLERANCE) / TOLERANCE, 0.0, 1.0)
		if a > 0.0:
			var k := 1.0 - a
			c = Color((c.r - bg.r * k) / a, (c.g - bg.g * k) / a, (c.b - bg.b * k) / a, a).clamp()
			img.set_pixelv(p, c)
			continue
		img.set_pixelv(p, Color(0, 0, 0, 0))
		stack.append_array([p + Vector2i.RIGHT, p + Vector2i.LEFT, p + Vector2i.DOWN, p + Vector2i.UP])
