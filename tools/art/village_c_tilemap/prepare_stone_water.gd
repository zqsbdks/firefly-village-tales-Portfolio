extends SceneTree
## 石岸的水岸交界图块（池塘用；河、海用泥岸）：复制自原插画版的 prepare_water_tiles.gd（2026-11-05 删插画版时一起删了，可从版本记录找回），只改了输出位置。
## ChatGPT 照同一张布局参考图（art_work/village_c_20261104/guides/water_edge_guide.png）画的 4×4 石岸原图 → 按白缝找出 16 格 →
## 每格缩到 64 像素 → 按颜色把每个像素分成草、岸、水三类，出两张图集（放 art_work/village_c_tilemap_20261105/tiles/，转换工具再存进 spring/）：
##   stone_water_edge.png  只留岸（石块、描边），草和水透明；
##   stone_water_mask.png  水的区域（白色不透明）。
## 第 i 块（第 i % 4 列、第 i / 4 行）四个角是不是水：i = 左上×8 + 右上×4 + 左下×2 + 右下（对偶网格）。
## 原图第 2 格和两个“鞍形”（6、9）照候选版的处理：2 用第 1 格左右镜像，6、9 用两个单角格合成。
## 运行：Godot --headless --path . --script res://tools/art/village_c_tilemap/prepare_stone_water.gd -- <原图>
const OUT_EDGE := "res://art_work/village_c_tilemap_20261105/tiles/stone_water_edge.png"
const OUT_MASK := "res://art_work/village_c_tilemap_20261105/tiles/stone_water_mask.png"
const TILE := 64
const NEAR_WATER := 16  # 岸只留离水这么近（像素）的部分，免得草丛里的花心、碎点被当成岸


func _initialize() -> void:
	var raw := Image.load_from_file(OS.get_cmdline_user_args()[0])
	raw.convert(Image.FORMAT_RGBA8)
	var cols := _runs(raw, true)
	var rows := _runs(raw, false)
	print("格子边框 列 ", cols, " 行 ", rows)
	var srcs := []
	for i in 16:
		var src := raw.get_region(Rect2i(cols[i % 4].x, rows[i / 4].x, cols[i % 4].y - cols[i % 4].x, rows[i / 4].y - rows[i / 4].x))
		src.resize(TILE, TILE, Image.INTERPOLATE_LANCZOS)
		srcs.append(src)
	srcs[2] = srcs[1].duplicate()
	srcs[2].flip_x()
	var parts := []
	for i in 16:
		parts.append(_split(srcs[i], i))
	parts[6] = _merge(parts[4], parts[2])
	parts[9] = _merge(parts[8], parts[1])
	var edge := Image.create(TILE * 4, TILE * 4, false, Image.FORMAT_RGBA8)
	var mask := Image.create(TILE * 4, TILE * 4, false, Image.FORMAT_RGBA8)
	for i in 16:
		var at := Vector2i((i % 4) * TILE, (i / 4) * TILE)
		edge.blit_rect(parts[i][0], Rect2i(0, 0, TILE, TILE), at)
		mask.blit_rect(parts[i][1], Rect2i(0, 0, TILE, TILE), at)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_EDGE).get_base_dir())
	edge.save_png(ProjectSettings.globalize_path(OUT_EDGE))
	mask.save_png(ProjectSettings.globalize_path(OUT_MASK))
	print("STONE_WATER ok ", raw.get_size())
	quit()


## 一格分成 [岸, 水遮罩]。全草（0）给空图，全水（15）给满水。
func _split(src: Image, i: int) -> Array:
	var edge := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
	var mask := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
	if i == 15:
		mask.fill(Color.WHITE)
		return [edge, mask]
	if i == 0:
		return [edge, mask]
	var kind := PackedByteArray()  # 0 草 1 岸 2 水
	kind.resize(TILE * TILE)
	for y in TILE:
		for x in TILE:
			var c := src.get_pixel(x, y)
			kind[y * TILE + x] = 2 if _watery(c) else (0 if _grassy(c) else 1)
	# 水面里的白色高光、草丛里的零碎点：按周围八格多数归类，两遍。
	for n in 2:
		var next := kind.duplicate()
		for y in TILE:
			for x in TILE:
				var counts := [0, 0, 0]
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var xx := clampi(x + dx, 0, TILE - 1)
						var yy := clampi(y + dy, 0, TILE - 1)
						counts[kind[yy * TILE + xx]] += 1
				if counts[2] >= 6:
					next[y * TILE + x] = 2
				elif counts[0] >= 7:
					next[y * TILE + x] = 0
		kind = next
	# 离水太远的“岸”像素（花心、草丛描边）不要。
	var dist := _distance_to(kind, 2)
	for y in TILE:
		for x in TILE:
			var k := kind[y * TILE + x]
			if k == 2:
				mask.set_pixel(x, y, Color.WHITE)
			elif k == 1 and dist[y * TILE + x] <= NEAR_WATER:
				var c := src.get_pixel(x, y)
				edge.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	return [edge, mask]


func _merge(a: Array, b: Array) -> Array:
	var edge: Image = a[0].duplicate()
	edge.blend_rect(b[0], Rect2i(0, 0, TILE, TILE), Vector2i.ZERO)
	var mask: Image = a[1].duplicate()
	mask.blend_rect(b[1], Rect2i(0, 0, TILE, TILE), Vector2i.ZERO)
	return [edge, mask]


## 每个像素到最近的某类像素的距离（棋盘距离，两遍扫描）。
func _distance_to(kind: PackedByteArray, target: int) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(TILE * TILE)
	for i in TILE * TILE:
		d[i] = 0 if kind[i] == target else 9999
	for y in TILE:
		for x in TILE:
			var v := d[y * TILE + x]
			if x > 0: v = mini(v, d[y * TILE + x - 1] + 1)
			if y > 0: v = mini(v, d[(y - 1) * TILE + x] + 1)
			if x > 0 and y > 0: v = mini(v, d[(y - 1) * TILE + x - 1] + 1)
			if x < TILE - 1 and y > 0: v = mini(v, d[(y - 1) * TILE + x + 1] + 1)
			d[y * TILE + x] = v
	for y in range(TILE - 1, -1, -1):
		for x in range(TILE - 1, -1, -1):
			var v := d[y * TILE + x]
			if x < TILE - 1: v = mini(v, d[y * TILE + x + 1] + 1)
			if y < TILE - 1: v = mini(v, d[(y + 1) * TILE + x] + 1)
			if x < TILE - 1 and y < TILE - 1: v = mini(v, d[(y + 1) * TILE + x + 1] + 1)
			if x > 0 and y < TILE - 1: v = mini(v, d[(y + 1) * TILE + x - 1] + 1)
			d[y * TILE + x] = v
	return d


## 沿一个方向找四段“不是白缝”的区间（按列或按行的平均亮度，接近纯白的是缝）。
func _runs(img: Image, by_column: bool) -> Array:
	var n := img.get_width() if by_column else img.get_height()
	var m := img.get_height() if by_column else img.get_width()
	var white := []
	for k in n:
		var s := 0.0
		var cnt := 0
		for j in range(0, m, 4):
			var c := img.get_pixel(k, j) if by_column else img.get_pixel(j, k)
			s += minf(minf(c.r, c.g), c.b)
			cnt += 1
		white.append(s / cnt > 0.93)
	var out := []
	var k := 0
	while k < n:
		if not white[k]:
			var start := k
			while k < n and not white[k]:
				k += 1
			if k - start > n / 8:
				out.append(Vector2i(start, k))
		k += 1
	return out


func _grassy(c: Color) -> bool:
	return c.g > c.r + 0.03 and c.g > c.b + 0.03


func _watery(c: Color) -> bool:
	return c.b > c.r + 0.05 and c.b >= c.g - 0.12
