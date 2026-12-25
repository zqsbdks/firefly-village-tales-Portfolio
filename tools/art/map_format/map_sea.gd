extends RefCounted
## 海面层（2026-11-16，用户试玩嫌海岸是拐直角的台阶、一圈整齐描边、浪花是一条贴着直线岸边的白边）：
## 有海的地图，海格不再用逐格的水面、水岸图块，地面层在海格下面铺沙（海底），再盖一整张海面（sea_surface.gdshader）：
## - 按格子算一张“到岸距离”小图（每格一个值），着色器里平滑插值再加噪声，岸线曲折、没有直角和描边；
## - 浅水半透明露出沙底、往外渐深；浪头一层层推上沙滩再退回，泡沫形状用画好的泡沫图（assets/map_world/sea/），
##   退下时沙上留湿痕慢慢变淡；浪头大小、时机沿岸错开。
## 能走不能走仍按格子（海格挡路），画面岸线只在格子边上下浮动零点几格。
## 码头、石堤这类石板地挨着海：岸线不加噪声、不上浪，只有贴墙的一圈泡沫。

const SHADER := preload("res://tools/art/map_format/sea_surface.gdshader")
const FOAM_DIR := "res://assets/map_world/sea/"
const NODE := "海面"
const NODE_FX := "海面·浪花"
const MAX_ROCKS := 128


## 哪些水格画成海：海水格，加上周围 7×7 里的水大半是海的河、池塘格（码头桩、桥在海里的那段、贴着海的潮池、河口）。
static func render_mask(water: PackedByteArray, sea: PackedByteArray, W: int, H: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(W * H)
	var any := false
	for i in W * H:
		if sea[i] == 1:
			out[i] = 1
			any = true
	if not any:
		return PackedByteArray()
	for y in H:
		for x in W:
			var i := y * W + x
			if water[i] == 0 or sea[i] == 1:
				continue
			var s := 0
			var w := 0
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var nx := x + dx
					var ny := y + dy
					if nx < 0 or ny < 0 or nx >= W or ny >= H:
						continue
					var j := ny * W + nx
					if water[j] == 1:
						w += 1
						s += sea[j]
			if s * 2 >= w:
				out[i] = 1
	return out


## 倒角距离（1、√2）：target 格是 0，其余是到最近 target 格的距离，最多 cap。
static func _chamfer(target: PackedByteArray, W: int, H: int, cap: float) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(W * H)
	for i in W * H:
		d[i] = 0.0 if target[i] == 1 else cap
	var r2 := sqrt(2.0)
	for y in H:
		for x in W:
			var i := y * W + x
			var v := d[i]
			if x > 0: v = minf(v, d[i - 1] + 1.0)
			if y > 0:
				v = minf(v, d[i - W] + 1.0)
				if x > 0: v = minf(v, d[i - W - 1] + r2)
				if x < W - 1: v = minf(v, d[i - W + 1] + r2)
			d[i] = v
	for y in range(H - 1, -1, -1):
		for x in range(W - 1, -1, -1):
			var i := y * W + x
			var v := d[i]
			if x < W - 1: v = minf(v, d[i + 1] + 1.0)
			if y < H - 1:
				v = minf(v, d[i + W] + 1.0)
				if x < W - 1: v = minf(v, d[i + W + 1] + r2)
				if x > 0: v = minf(v, d[i + W - 1] + r2)
			d[i] = v
	return d


## 每格四个数：R 到岸的有符号距离（水里为正，格），G 岸是石板（码头、石堤），B 这格的海面显不显（河、池塘格不显），
## A 离海多近（离海格 1～3 格内渐弱：河岸、池塘边不起浪）。
static func field_image(water: PackedByteArray, sea_r: PackedByteArray, hard: PackedByteArray, W: int, H: int) -> Image:
	var land := PackedByteArray()
	land.resize(W * H)
	for i in W * H:
		land[i] = 1 - water[i]
	var to_land := _chamfer(land, W, H, 12.0)
	var to_water := _chamfer(water, W, H, 6.0)
	var to_sea := _chamfer(sea_r, W, H, 6.0)
	var img := Image.create(W, H, false, Image.FORMAT_RGBAF)
	for y in H:
		for x in W:
			var i := y * W + x
			var sd := (to_land[i] - 0.5) if water[i] == 1 else -(to_water[i] - 0.5)
			var h := float(hard[i]) if water[i] == 0 else 0.0
			if water[i] == 1:
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var nx: int = x + dx
						var ny: int = y + dy
						if nx >= 0 and ny >= 0 and nx < W and ny < H and water[ny * W + nx] == 0:
							h = maxf(h, float(hard[ny * W + nx]))
			var zone := 1.0 if (water[i] == 0 or sea_r[i] == 1) else 0.0
			var gate := 1.0 - smoothstep(1.0, 3.0, to_sea[i])
			img.set_pixel(x, y, Color(clampf(sd, -4.0, 10.0), h, zone, gate))
	return img


static func _foam(file: String) -> Texture2D:
	var p := FOAM_DIR + file
	return load(p) if ResourceLoader.exists(p) else null


## 建或更新海面节点（地面节点的内部子节点，排在所有地面图块层之后）。sea_r 为空就删掉。
## 每格离它最近的礁石是第几块（+1；0 是附近没有）：着色器按格查，不用逐块比。看格子四角里最近的。
static func rock_index(rocks: Array, n: int, W: int, H: int, tile: float) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_R8)
	var best := PackedFloat32Array()
	best.resize(W * H)
	best.fill(3.6)
	for i in n:
		var r: Vector4 = rocks[i]
		var x0 := maxi(0, floori((r.x - r.z * 3.6) / tile))
		var x1 := mini(W - 1, floori((r.x + r.z * 3.6) / tile))
		var y0 := maxi(0, floori((r.y - r.w * 3.6) / tile))
		var y1 := mini(H - 1, floori((r.y + r.w * 3.6) / tile))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				# 格子里离椭圆中心最近的点
				var px := clampf(r.x, x * tile, (x + 1) * tile)
				var py := clampf(r.y, y * tile, (y + 1) * tile)
				var e := Vector2((px - r.x) / r.z, (py - r.y) / r.w).length()
				if e < best[y * W + x]:
					best[y * W + x] = e
					img.set_pixel(x, y, Color((i + 1) / 255.0, 0, 0))
	return img


static func apply(ground: Node2D, water: PackedByteArray, sea_r: PackedByteArray, hard: PackedByteArray, W: int, H: int, tile: float, water_tex: Texture2D, sand_tex: Texture2D, sand_tint: Color, rocks: PackedVector4Array = PackedVector4Array()) -> void:
	var node: Polygon2D = null
	var fx: Polygon2D = null
	for c in ground.get_children(true):
		if c.name == NODE:
			node = c
		elif c.name == NODE_FX:
			fx = c
	if sea_r.is_empty() or rocks.is_empty():
		if fx != null:
			fx.queue_free()
			fx = null
	if sea_r.is_empty():
		if node != null:
			node.queue_free()
		return
	if node == null:
		node = Polygon2D.new()
		node.name = NODE
		var m := ShaderMaterial.new()
		m.shader = SHADER
		node.material = m
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ground.add_child(node, false, Node.INTERNAL_MODE_BACK)
	# 比地图大一格：地面显示层错半格，地图边上还有半格地面露在外面
	node.polygon = PackedVector2Array([Vector2(-tile, -tile), Vector2((W + 1) * tile, -tile), Vector2((W + 1) * tile, (H + 1) * tile), Vector2(-tile, (H + 1) * tile)])
	var mat: ShaderMaterial = node.material
	var tex := ImageTexture.create_from_image(field_image(water, sea_r, hard, W, H))
	mat.set_shader_parameter("field", tex)
	mat.set_shader_parameter("cells", Vector2(W, H))
	mat.set_shader_parameter("tile", tile)
	mat.set_shader_parameter("water_tex", water_tex)
	mat.set_shader_parameter("sand_tex", sand_tex)
	mat.set_shader_parameter("sand_tint", Vector3(sand_tint.r, sand_tint.g, sand_tint.b))
	mat.set_shader_parameter("foam_dense", _foam("foam_dense.png"))
	mat.set_shader_parameter("foam_lace", _foam("foam_lace.png"))
	mat.set_shader_parameter("foam_bubbles", _foam("foam_bubbles.png"))
	# 礁石底边椭圆（build_map_art 记的，见 map_ground.sea_rocks）：浪绕开石头、拍上去起白沫、退浪留湿痕、浅水里的波纹。
	var list := []
	for r in rocks:
		if list.size() >= MAX_ROCKS: break
		list.append(r)
	while list.size() < MAX_ROCKS: list.append(Vector4(-1e5, -1e5, 1.0, 1.0))
	mat.set_shader_parameter("rocks", list)
	mat.set_shader_parameter("rock_idx", ImageTexture.create_from_image(rock_index(list, mini(rocks.size(), MAX_ROCKS), W, H, tile)))
	mat.set_shader_parameter("rock_n", mini(rocks.size(), MAX_ROCKS))
	# 盖在石头图上面的一层：石脚的白沫、湿痕和溅起的水花（只在石头附近画，别处透明）。
	if not rocks.is_empty():
		if fx == null:
			fx = Polygon2D.new()
			fx.name = NODE_FX
			fx.z_as_relative = false
			fx.z_index = 1
			fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ground.add_child(fx, false, Node.INTERNAL_MODE_BACK)
		fx.polygon = node.polygon
		var fm: ShaderMaterial = mat.duplicate()
		fm.set_shader_parameter("overlay", true)
		fx.material = fm
