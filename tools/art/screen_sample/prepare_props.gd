extends SceneTree
## 商店街样图的物件素材表切件：ChatGPT 原图（透明底，几列几行各一件）→ 按透明间隙分成几块 → 按行列顺序命名、裁到着色范围。
## 碎块（水花、挂着的桶）按 8 像素以内相连并进同一件；只留最大的 N 块，N 为名字个数。
## 运行：tools/godot/Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://tools/art/screen_sample/prepare_props.gd -- <原图> <输出 res:// 目录> <列>x<行> <名字1,名字2,...> [合并距离，默认 1]

const BLOCK := 8
var REACH := 1

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var img := Image.load_from_file(args[0])
	img.convert(Image.FORMAT_RGBA8)
	var out_dir: String = args[1]
	var grid: PackedStringArray = args[2].split("x")
	var cols := int(grid[0])
	var rows := int(grid[1])
	var names: PackedStringArray = args[3].split(",")
	if args.size() > 4: REACH = int(args[4])  # 第五个参数：碎块合并的距离（块数，一块 8 像素），件挨得近时给 0
	var w := img.get_width()
	var h := img.get_height()
	# 有时出的是白底或半透明白底：从四边往里按颜色去底（描边围住的白色部分不会被吃掉）。
	if img.get_pixel(2, 2).a > 0.4:
		# 半透明白底：物件本身不透明，被描边围住的空隙（柱子之间、衣服下面）四边填不到，半透明又发白的一律清掉。
		var semi_bg := img.get_pixel(2, 2).a < 0.9
		_key_out(img)
		if semi_bg:
			for y in h:
				for x in w:
					var c := img.get_pixel(x, y)
					if c.a > 0.0 and c.a < 0.92 and minf(c.r, minf(c.g, c.b)) > 0.75: img.set_pixel(x, y, Color(0, 0, 0, 0))
		for i in 2: _defringe(img)
	# 很淡的残色清掉（透明区常带彩色）。
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a < 0.4: img.set_pixel(x, y, Color(0, 0, 0, 0))
	# 按 8 像素一块记有没有着色，再向外扩一块，把挨得近的碎块连成一件。
	var bw := ceili(w / float(BLOCK))
	var bh := ceili(h / float(BLOCK))
	var filled := PackedByteArray()
	filled.resize(bw * bh)
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.0: filled[(y / BLOCK) * bw + x / BLOCK] = 1
	var grown := PackedByteArray()
	grown.resize(bw * bh)
	for by in bh:
		for bx in bw:
			if not filled[by * bw + bx]: continue
			for dy in range(-REACH, REACH + 1):
				for dx in range(-REACH, REACH + 1):
					var nx := bx + dx
					var ny := by + dy
					if nx >= 0 and ny >= 0 and nx < bw and ny < bh: grown[ny * bw + nx] = 1
	var label := PackedInt32Array()
	label.resize(bw * bh)
	var parts := []
	for i in bw * bh:
		if not grown[i] or label[i] != 0: continue
		var id := parts.size() + 1
		var rect := Rect2i(i % bw, i / bw, 1, 1)
		var count := 0
		var stack := [i]
		label[i] = id
		while not stack.is_empty():
			var j: int = stack.pop_back()
			if filled[j]:
				count += 1
				rect = rect.merge(Rect2i(j % bw, j / bw, 1, 1))
			for k in [j - 1 if j % bw > 0 else -1, j + 1 if j % bw < bw - 1 else -1, j - bw, j + bw]:
				if k >= 0 and k < bw * bh and grown[k] and label[k] == 0:
					label[k] = id
					stack.append(k)
		parts.append({"id": id, "count": count, "rect": Rect2i(rect.position * BLOCK, rect.size * BLOCK).intersection(Rect2i(0, 0, w, h))})
	parts.sort_custom(func(a, b): return a.count > b.count)
	parts = parts.slice(0, names.size())
	# 行列顺序：先按中心所在的行，再按横坐标。
	parts.sort_custom(func(a, b):
		var ra := int(a.rect.get_center().y / (h / float(rows)))
		var rb := int(b.rect.get_center().y / (h / float(rows)))
		return ra < rb if ra != rb else a.rect.get_center().x < b.rect.get_center().x)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	for n in parts.size():
		var p: Dictionary = parts[n]
		var piece := img.get_region(p.rect)
		# 框里别的件的像素清掉。
		for y in piece.get_height():
			for x in piece.get_width():
				var gx: int = (p.rect.position.x + x) / BLOCK
				var gy: int = (p.rect.position.y + y) / BLOCK
				if label[gy * bw + gx] != p.id: piece.set_pixel(x, y, Color(0, 0, 0, 0))
		piece = piece.get_region(piece.get_used_rect())
		var path := ProjectSettings.globalize_path(out_dir.path_join(names[n] + ".png"))
		piece.save_png(path)
		print(names[n], "：", piece.get_size())
	if cols * rows != names.size(): push_warning("名字个数与列×行不一致")
	quit()

## 去白边：贴着透明区、又发白（三通道都亮）的像素清掉；半透明白底抠完常留一圈。
func _defringe(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var clear: Array[Vector2i] = []
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := img.get_pixel(x, y)
			if c.a == 0.0 or minf(c.r, minf(c.g, c.b)) < 0.82: continue
			if img.get_pixel(x - 1, y).a == 0.0 or img.get_pixel(x + 1, y).a == 0.0 or img.get_pixel(x, y - 1).a == 0.0 or img.get_pixel(x, y + 1).a == 0.0:
				clear.append(Vector2i(x, y))
	for p in clear: img.set_pixelv(p, Color(0, 0, 0, 0))

## 同 prepare_house.gd：底色取四角平均，从四边往里填，越像底色越透明，边缘混色像素去掉底色成分。
func _key_out(img: Image) -> void:
	const TOLERANCE := 0.12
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
		var a := clampf((d - TOLERANCE) / TOLERANCE, 0.0, 1.0)
		if a > 0.0:
			var k := 1.0 - a
			img.set_pixelv(p, Color((c.r - bg.r * k) / a, (c.g - bg.g * k) / a, (c.b - bg.b * k) / a, a).clamp())
			continue
		img.set_pixelv(p, Color(0, 0, 0, 0))
		stack.append_array([p + Vector2i.RIGHT, p + Vector2i.LEFT, p + Vector2i.DOWN, p + Vector2i.UP])
