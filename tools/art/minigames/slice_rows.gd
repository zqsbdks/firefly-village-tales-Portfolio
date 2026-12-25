extends SceneTree
## 按行切动画帧、粒子素材表（2026-11-08）：ChatGPT 出的品红底素材表，一行一种、从左到右按顺序排。
## Godot_console --headless --path . --script res://tools/art/minigames/slice_rows.gd -- <原图> <输出目录> <名字:帧数[:缩放],…>
## 例：… -- res://art_work/minigames_20261108/raw/11_x.png res://assets/minigames/battle fx_collide:6:0.5,fx_hit:4,fx_crit:5
## 行按横向投影里最宽的几段空白切开，每行再按纵向投影（先横向抹平 21 像素，碎火花不会被当成空隙）里最宽的空白切成几帧；
## 同一行的帧放进同样大小的格子、各自居中（动画放大缩小不跳），存成 <名字>_<序号>.png（序号从 1 起）。缩放默认 0.5。

var _label := PackedInt32Array()  ## 当前这一行每个粗分格归哪一帧（-1 不归）
var _g := 2
var _gw := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		print("ROWS 用法：<原图> <输出目录> <名字:帧数[:缩放[:t]],…>（t：每件按自己大小裁，不统一格子）")
		quit(1)
		return
	var src: String = args[0]
	var img := Image.load_from_file(ProjectSettings.globalize_path(src) if src.begins_with("res://") else src)
	img.convert(Image.FORMAT_RGBA8)
	var corner := img.get_pixel(2, 2)
	if corner.r + corner.g + corner.b < 0.3: _key_black(img)  # 黑底（烟花之类发光的）：亮度当透明度
	else: _key(img)
	var out_dir: String = args[1].trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var specs := []
	for s in args[2].split(","):
		var p := s.strip_edges().split(":")
		specs.append([p[0], int(p[1]), float(p[2]) if p.size() > 2 else 0.5, p.size() > 3 and p[3] == "t"])
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var rows := PackedInt32Array()
	rows.resize(h)
	for y in h:
		for x in w:
			if data[(y * w + x) * 4 + 3] > 25:
				rows[y] += 1
	var ycuts := _cuts(_smooth(rows, 5), specs.size())
	for r in specs.size():
		var name: String = specs[r][0]
		var count: int = specs[r][1]
		var scale: float = specs[r][2]
		var y0 := ycuts[r]
		var y1 := ycuts[r + 1]
		var boxes := _frames(data, w, Rect2i(0, y0, w, y1 - y0), count)
		var cell := Vector2i.ZERO
		for box in boxes:
			cell = Vector2i(maxi(cell.x, box.size.x), maxi(cell.y, box.size.y))
		for i in count:
			var box := boxes[i]
			var c := box.size if specs[r][3] and box.has_area() else cell
			var canvas := Image.create(c.x, c.y, false, Image.FORMAT_RGBA8)
			if box.has_area():  # 只拷贝归这一帧的块里的像素，旁边帧伸过来的碎片不带进来
				var off := (c - box.size) / 2
				for y in range(box.position.y, box.end.y):
					for x in range(box.position.x, box.end.x):
						var gi := ((y - y0) / _g) * _gw + x / _g
						if _label[gi] == i:
							canvas.set_pixel(x - box.position.x + off.x, y - box.position.y + off.y, img.get_pixel(x, y))
			var size := Vector2i(maxi(1, roundi(c.x * scale)), maxi(1, roundi(c.y * scale)))
			canvas.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
			canvas.save_png(ProjectSettings.globalize_path(out_dir + "%s_%d.png" % [name, i + 1]))
		print("ROWS %s：%d 帧，格子 %dx%d → 缩放 %.2f，行 %d～%d" % [name, count, cell.x, cell.y, scale, y0, y1])
	quit()


## 一行里的 n 帧：不透明像素连成块（2×2 粗分），块中心按横坐标、以面积加权聚成 n 组，每组的块合成一帧的外框（左到右）。
func _frames(data: PackedByteArray, w: int, band: Rect2i, n: int) -> Array[Rect2i]:
	var g := 2
	var gw := ceili(band.size.x / float(g))
	var gh := ceili(band.size.y / float(g))
	var solid := PackedByteArray()
	solid.resize(gw * gh)
	for y in band.size.y:
		for x in band.size.x:
			if data[((band.position.y + y) * w + band.position.x + x) * 4 + 3] > 25:
				solid[(y / g) * gw + x / g] = 1
	var seen := PackedByteArray()
	seen.resize(gw * gh)
	var blob_of := PackedInt32Array()
	blob_of.resize(gw * gh)
	blob_of.fill(-1)
	var blobs := []  # [外框（行内坐标）, 格数]
	for i in gw * gh:
		if solid[i] == 0 or seen[i] == 1:
			continue
		var stack := [i]
		seen[i] = 1
		var lo := Vector2i(i % gw, i / gw)
		var hi := lo
		var cnt := 0
		var members := []
		while not stack.is_empty():
			var k: int = stack.pop_back()
			cnt += 1
			members.append(k)
			var p := Vector2i(k % gw, k / gw)
			lo = Vector2i(mini(lo.x, p.x), mini(lo.y, p.y))
			hi = Vector2i(maxi(hi.x, p.x), maxi(hi.y, p.y))
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + o
				if q.x >= 0 and q.y >= 0 and q.x < gw and q.y < gh and solid[q.y * gw + q.x] == 1 and seen[q.y * gw + q.x] == 0:
					seen[q.y * gw + q.x] = 1
					stack.append(q.y * gw + q.x)
		if cnt >= 3:
			for m in members:
				blob_of[m] = blobs.size()
			blobs.append([Rect2i(lo * g, (hi - lo + Vector2i.ONE) * g), cnt])
	var out: Array[Rect2i] = []
	if blobs.is_empty():
		return out
	var xs := []
	for b in blobs:
		xs.append(float(b[0].get_center().x))
	# 起点用“最远点”：先取最大的块，再依次取离已有中心最远的块，每帧都分到一个中心（均分起点会出现空组）
	var big_j := 0
	for j in blobs.size():
		if blobs[j][1] > blobs[big_j][1]:
			big_j = j
	var centers := [xs[big_j]]
	while centers.size() < n and centers.size() < blobs.size():
		var far_j := 0
		var far_d := -1.0
		for j in blobs.size():
			var d: float = absf(xs[j] - centers[_nearest(centers, xs[j])])
			if d > far_d:
				far_d = d
				far_j = j
		centers.append(xs[far_j])
	while centers.size() < n:
		centers.append(centers[-1])
	centers.sort()
	for it in 20:
		var sum := []
		var wsum := []
		for i in n:
			sum.append(0.0)
			wsum.append(0.0)
		for j in blobs.size():
			var k := _nearest(centers, xs[j])
			sum[k] += xs[j] * blobs[j][1]
			wsum[k] += blobs[j][1]
		for i in n:
			if wsum[i] > 0:
				centers[i] = sum[i] / wsum[i]
		centers.sort()
	# 大块（主体）按最近的中心分组，定出每帧主体的外框；小碎片归到离它最近的主体外框那一帧
	var first := []
	var biggest := {}  # 每组自己最大的块
	for j in blobs.size():
		var k := _nearest(centers, xs[j])
		first.append(k)
		biggest[k] = maxi(int(biggest.get(k, 0)), blobs[j][1])
	var core := {}
	for j in blobs.size():
		var k: int = first[j]
		if blobs[j][1] >= int(biggest[k]) * 0.3:
			core[k] = core[k].merge(blobs[j][0]) if core.has(k) else blobs[j][0]
	var group_of := []
	for j in blobs.size():
		var c: Vector2 = Vector2(blobs[j][0].get_center())
		var best := _nearest(centers, xs[j])
		var bd := INF
		for k in core:
			var r: Rect2i = core[k]
			var dx := maxf(0.0, maxf(r.position.x - c.x, c.x - r.end.x))
			var dy := maxf(0.0, maxf(r.position.y - c.y, c.y - r.end.y))
			var d := dx * dx + dy * dy
			if d < bd:
				bd = d
				best = k
		group_of.append(best)
	var groups := {}
	for j in blobs.size():
		var k: int = group_of[j]
		groups[k] = groups[k].merge(blobs[j][0]) if groups.has(k) else blobs[j][0]
	_g = g
	_gw = gw
	_label = PackedInt32Array()
	_label.resize(gw * gh)
	_label.fill(-1)
	for i in gw * gh:
		if blob_of[i] >= 0:
			_label[i] = group_of[blob_of[i]]
	for k in n:
		if groups.has(k):
			var r: Rect2i = groups[k]
			out.append(Rect2i(r.position + band.position, r.size).grow(3).intersection(band))
		else:
			out.append(Rect2i())
	return out


func _nearest(centers: Array, v: float) -> int:
	var best := 0
	for i in centers.size():
		if absf(centers[i] - v) < absf(centers[best] - v):
			best = i
	return best


## 不透明像素的外框（在 rect 里找）。
func _bbox(data: PackedByteArray, w: int, rect: Rect2i) -> Rect2i:
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-1, -1)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if data[(y * w + x) * 4 + 3] > 25:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return Rect2i()
	return Rect2i(lo, hi - lo + Vector2i.ONE).grow(3).intersection(rect)


## 投影抹平：每格取左右 r 格里的最大值，挨得近的碎块连成一片。
func _smooth(p: PackedInt32Array, r: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(p.size())
	for i in p.size():
		var m := 0
		for j in range(maxi(0, i - r), mini(p.size(), i + r + 1)):
			m = maxi(m, p[j])
		out[i] = m
	return out


## 切成 n 段：取有内容范围里最宽的 n-1 段空白，各从中间下刀；空白不够就按等分点附近最空处补。
func _cuts(p: PackedInt32Array, n: int) -> PackedInt32Array:
	var lo := 0
	while lo < p.size() - 1 and p[lo] == 0:
		lo += 1
	var hi := p.size() - 1
	while hi > lo and p[hi] == 0:
		hi -= 1
	var runs := []  # [长度, 中点]
	var i := lo
	while i <= hi:
		if p[i] == 0:
			var j := i
			while j <= hi and p[j] == 0:
				j += 1
			runs.append([j - i, (i + j) / 2])
			i = j
		else:
			i += 1
	runs.sort_custom(func(a, b): return a[0] > b[0])
	var mids := []
	for k in mini(n - 1, runs.size()):
		mids.append(runs[k][1])
	var seg := float(hi - lo + 1) / n
	var k2 := 1
	while mids.size() < n - 1:  # 空白不够：在等分点附近找最空处
		var want := int(lo + seg * k2)
		if not mids.any(func(m): return absi(m - want) < seg * 0.5):
			mids.append(want)
		k2 += 1
		if k2 > n * 3:
			break
	mids.sort()
	var cuts := PackedInt32Array([0])
	for m in mids:
		cuts.append(m)
	cuts.append(p.size())
	return cuts


## 去品红底（同 slice_characters.gd）。
func _key(img: Image) -> void:
	var d := img.get_data()
	for i in range(0, d.size(), 4):
		var r := d[i] / 255.0
		var g := d[i + 1] / 255.0
		var b := d[i + 2] / 255.0
		var dist := sqrt((r - 1.0) * (r - 1.0) + g * g + (b - 1.0) * (b - 1.0))
		if dist < 0.18:
			d[i] = 0
			d[i + 1] = 0
			d[i + 2] = 0
			d[i + 3] = 0
		elif dist < 0.58:
			var a := (dist - 0.18) / 0.4
			d[i] = clampi(roundi((r - (1.0 - a)) / a * 255.0), 0, 255)
			d[i + 1] = clampi(roundi(g / a * 255.0), 0, 255)
			d[i + 2] = clampi(roundi((b - (1.0 - a)) / a * 255.0), 0, 255)
			d[i + 3] = roundi(a * 255.0)
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)


## 黑底发光图：最亮的通道当透明度、颜色除回去，正常叠加时接近“加亮”的效果。
func _key_black(img: Image) -> void:
	var d := img.get_data()
	for i in range(0, d.size(), 4):
		var m := maxi(d[i], maxi(d[i + 1], d[i + 2]))
		if m <= 14:
			d[i] = 0
			d[i + 1] = 0
			d[i + 2] = 0
			d[i + 3] = 0
			continue
		d[i] = mini(255, d[i] * 255 / m)
		d[i + 1] = mini(255, d[i + 1] * 255 / m)
		d[i + 2] = mini(255, d[i + 2] * 255 / m)
		d[i + 3] = (m - 14) * 255 / 241
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)
