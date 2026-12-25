@tool
extends Node2D
## 混合地形地面显示（2026-11-30）：挂在“地面”节点下面，读同一份“地面数据”（TileMapLayer），
## 自动生成平滑权重图（Splatmap）和低频全局光影图（Lightmap），在 hybrid_ground.gdshader 里以 1:1 原生分辨率
## （每格 16 世界单位 = 64 源像素）连续铺设草地、泥路、石板与河/池塘水面。
## - 玩法格子、挡路表、可耕表、存档指纹、海面层（map_sea.gd）、玩家地砖、耕地全部不动。
## - 烘焙的权重图与光影图随场景保存（约 10 KB），游戏加载时直接解码，不卡帧；编辑器里数据改动自动实时重建。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const Sea := preload("res://tools/art/map_format/map_sea.gd")
const SHADER := preload("res://tools/art/map_format/hybrid_ground.gdshader")

const DEFAULT_GRASS := "res://assets/map_format/hybrid/spring/tex_grass.png"
const DEFAULT_DIRT := "res://assets/map_format/hybrid/spring/tex_dirt.png"
const DEFAULT_STONE := "res://assets/map_format/hybrid/spring/tex_plaza.png"
const DEFAULT_WATER := "res://assets/map_village_c/spring/water_tile.png"

const SUB := 4   # Splatmap 每格 4×4 子像素（96×80 地图仅 384×320）
const LM_SUB := 2 # Lightmap 每格 2×2 子像素（低频氛围光影）

@export var grass_tex: Texture2D:
	set(v):
		grass_tex = v
		_sync_material()
@export var dirt_tex: Texture2D:
	set(v):
		dirt_tex = v
		_sync_material()
@export var stone_tex: Texture2D:
	set(v):
		stone_tex = v
		_sync_material()
@export var water_tex: Texture2D:
	set(v):
		water_tex = v
		_sync_material()
@export var lightmap_strength := 1.0:
	set(v):
		lightmap_strength = v
		_sync_material()

## 烘焙缓存（PNG 字节流，数据未变时运行时 1ms 内直接解码）
@export var baked_splat := PackedByteArray()
@export var baked_lightmap := PackedByteArray()
@export var baked_hash := 0

var _season := "spring"
var _poly: Polygon2D
var _mat: ShaderMaterial
var _splat_tex: ImageTexture
var _lm_tex: ImageTexture
var _last_data := PackedByteArray()
var _queued := false
var _visual_dirty := true


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	_ensure_defaults()
	_ensure_display()
	var data := _data()
	if not Engine.is_editor_hint() and not baked_splat.is_empty() and data != null and hash(data.tile_map_data) == baked_hash:
		_last_data = data.tile_map_data
		if _apply_baked():
			_visual_dirty = false
			return
	rebuild()


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 15 != 0:
		return
	var data := _data()
	if data != null and data.tile_map_data != _last_data:
		rebuild()


func _data() -> TileMapLayer:
	var g := get_parent()
	return g.data_layer() if g != null and g.has_method("data_layer") else null


func _map_size() -> Vector2i:
	var g := get_parent()
	if g != null and "size" in g:
		return g.size
	var d := _data()
	return d.get_used_rect().end if d != null else Vector2i(96, 76)


func _ensure_defaults() -> void:
	if grass_tex == null and ResourceLoader.exists(DEFAULT_GRASS):
		grass_tex = load(DEFAULT_GRASS)
	if dirt_tex == null and ResourceLoader.exists(DEFAULT_DIRT):
		dirt_tex = load(DEFAULT_DIRT)
	if stone_tex == null and ResourceLoader.exists(DEFAULT_STONE):
		stone_tex = load(DEFAULT_STONE)
	if water_tex == null and ResourceLoader.exists(DEFAULT_WATER):
		water_tex = load(DEFAULT_WATER)


func _ensure_display() -> void:
	if _poly != null and is_instance_valid(_poly):
		return
	_poly = Polygon2D.new()
	_poly.name = "混合地面网格"
	_poly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_poly.material = _mat
	add_child(_poly, false, Node.INTERNAL_MODE_FRONT)
	_sync_polygon()
	_sync_material()


func _sync_polygon() -> void:
	if _poly == null:
		return
	var sz := _map_size()
	var w := sz.x * float(Defs.TILE)
	var h := sz.y * float(Defs.TILE)
	var pad := float(Defs.TILE)
	_poly.polygon = PackedVector2Array([
		Vector2(-pad, -pad),
		Vector2(w + pad, -pad),
		Vector2(w + pad, h + pad),
		Vector2(-pad, h + pad),
	])
	if _mat != null:
		_mat.set_shader_parameter("map_world_size", Vector2(w, h))


func _sync_material() -> void:
	if _mat == null:
		return
	var g := get_parent()
	var d_tint: Color = g.dirt_tint if (g != null and "dirt_tint" in g) else Color.WHITE
	if grass_tex != null:
		_mat.set_shader_parameter("grass_tex", grass_tex)
		_mat.set_shader_parameter("grass_px", grass_tex.get_size())
	if dirt_tex != null:
		_mat.set_shader_parameter("dirt_tex", dirt_tex)
		_mat.set_shader_parameter("dirt_px", dirt_tex.get_size())
	if stone_tex != null:
		_mat.set_shader_parameter("stone_tex", stone_tex)
		_mat.set_shader_parameter("stone_px", stone_tex.get_size())
	if water_tex != null:
		_mat.set_shader_parameter("water_tex", water_tex)
		_mat.set_shader_parameter("water_px", water_tex.get_size())
	_mat.set_shader_parameter("dirt_tint", Vector3(d_tint.r, d_tint.g, d_tint.b))
	_mat.set_shader_parameter("lush_amount", 0.0 if _season == "winter" else 1.0)
	_mat.set_shader_parameter("winter_amount", 1.0 if _season == "winter" else 0.0)
	_mat.set_shader_parameter("lightmap_strength", lightmap_strength)
	if _splat_tex != null:
		_mat.set_shader_parameter("splat_tex", _splat_tex)
	if _lm_tex != null:
		_mat.set_shader_parameter("lightmap_tex", _lm_tex)


func queue_rebuild() -> void:
	_visual_dirty = true
	if _queued or not is_inside_tree() or not is_visible_in_tree():
		return
	_queued = true
	_flush_queued.call_deferred()


func _flush_queued() -> void:
	_queued = false
	if is_visible_in_tree():
		flush_visual_changes()


func flush_visual_changes() -> void:
	if _visual_dirty:
		rebuild()


func set_season(s: String) -> Vector2i:
	_season = s
	_ensure_defaults()
	var res := Vector2i.ZERO
	res += _swap_tex("grass_tex", DEFAULT_GRASS, s)
	res += _swap_tex("dirt_tex", DEFAULT_DIRT, s)
	res += _swap_tex("stone_tex", DEFAULT_STONE, s)
	res += _swap_tex("water_tex", DEFAULT_WATER, s)
	_sync_material()
	return res


func _swap_tex(prop: String, fallback_spring: String, s: String) -> Vector2i:
	var cur: Texture2D = get(prop)
	var key := "spring_" + prop
	var base: String = str(get_meta(key)) if has_meta(key) else (cur.resource_path if cur != null else fallback_spring)
	if not base.contains("/spring/"):
		base = fallback_spring
	set_meta(key, base)
	var path := base if s == "spring" else base.replace("/spring/", "/%s/" % s)
	var missing := 0
	if not ResourceLoader.exists(path):
		path = base
		missing = 1
	if cur == null or cur.resource_path != path:
		set(prop, load(path))
	return Vector2i(1 - missing if s != "spring" else 0, missing)


func _apply_baked() -> bool:
	var sp_img := Image.new()
	if sp_img.load_png_from_buffer(baked_splat) != OK:
		return false
	var lm_img := Image.new()
	if not baked_lightmap.is_empty():
		if lm_img.load_png_from_buffer(baked_lightmap) != OK:
			lm_img = _neutral_lightmap()
	else:
		lm_img = _neutral_lightmap()
	_splat_tex = ImageTexture.create_from_image(sp_img)
	_lm_tex = ImageTexture.create_from_image(lm_img)
	_sync_polygon()
	_sync_material()
	return true


func _neutral_lightmap() -> Image:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 0.5, 1.0))
	return img


func rebuild() -> void:
	_queued = false
	_visual_dirty = false
	_ensure_defaults()
	_ensure_display()
	var data := _data()
	var g := get_parent()
	if data == null or g == null:
		return
	_last_data = data.tile_map_data
	var sz := _map_size()
	var W := sz.x
	var H := sz.y
	if W <= 0 or H <= 0:
		return

	# 1. 从地面数据读取每格的绘制类别与海水掩码（和 map_ground.gd 算法完全一致）
	var t: Array = g.types() if g.has_method("types") else Defs.GROUND
	var draw := PackedByteArray()
	draw.resize(W * H)
	var sea := PackedByteArray()
	sea.resize(W * H)
	var water := PackedByteArray()
	water.resize(W * H)
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			var k := 1 # base grass
			if data.get_cell_source_id(c) >= 0:
				var idx := Defs.index_of(data.get_cell_atlas_coords(c))
				if idx >= 0 and idx < t.size():
					var d_name: String = t[idx].draw
					k = 1 if d_name == "base" else (2 if d_name == "lush" else (3 if d_name == "dirt" else (4 if d_name == "stone" else 5)))
					if t[idx].id == "sea":
						sea[y * W + x] = 1
			draw[y * W + x] = k
			if k == 5:
				water[y * W + x] = 1

	var sea_r := Sea.render_mask(water, sea, W, H)

	# 2. 栅格化 Splatmap 四通道到 (W*SUB, H*SUB) 并做快速可分离盒式模糊
	var sw := W * SUB
	var sh := H * SUB
	var ch_r := PackedFloat32Array(); ch_r.resize(sw * sh)
	var ch_g := PackedFloat32Array(); ch_g.resize(sw * sh)
	var ch_b := PackedFloat32Array(); ch_b.resize(sw * sh)
	var ch_a := PackedFloat32Array(); ch_a.resize(sw * sh)

	for cy in H:
		for cx in W:
			var idx := cy * W + cx
			var k := draw[idx]
			var is_sea := (not sea_r.is_empty()) and sea_r[idx] == 1
			var near_dirt := false
			if k == 4:
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var nx: int = cx + dx
						var ny: int = cy + dy
						if nx >= 0 and ny >= 0 and nx < W and ny < H:
							var ni := ny * W + nx
							if draw[ni] == 3 or ((not sea_r.is_empty()) and sea_r[ni] == 1):
								near_dirt = true
								break
					if near_dirt:
						break
			var rv := 1.0 if (k == 3 or is_sea or near_dirt) else 0.0
			var gv := 1.0 if k == 4 else 0.0
			var bv := 1.0 if (k == 5 and not is_sea) else 0.0
			var av := 1.0 if k == 2 else 0.0
			if rv == 0.0 and gv == 0.0 and bv == 0.0 and av == 0.0:
				continue
			for sy in SUB:
				var row := (cy * SUB + sy) * sw + cx * SUB
				for sx in SUB:
					ch_r[row + sx] = rv
					ch_g[row + sx] = gv
					ch_b[row + sx] = bv
					ch_a[row + sx] = av

	# 泥路、水、深草用稍宽圆润平滑，石板广场用较紧平滑保持建筑感路缘
	ch_r = _blur_separable(ch_r, sw, sh, 3, 2)
	ch_g = _blur_separable(ch_g, sw, sh, 2, 2)
	ch_b = _blur_separable(ch_b, sw, sh, 3, 2)
	ch_a = _blur_separable(ch_a, sw, sh, 4, 2)

	var sp_bytes := PackedByteArray()
	sp_bytes.resize(sw * sh * 4)
	for i in sw * sh:
		var o := i * 4
		sp_bytes[o] = clampi(roundi(ch_r[i] * 255.0), 0, 255)
		sp_bytes[o + 1] = clampi(roundi(ch_g[i] * 255.0), 0, 255)
		sp_bytes[o + 2] = clampi(roundi(ch_b[i] * 255.0), 0, 255)
		sp_bytes[o + 3] = clampi(roundi(ch_a[i] * 255.0), 0, 255)
	var sp_img := Image.create_from_data(sw, sh, false, Image.FORMAT_RGBA8, sp_bytes)

	# 3. 生成低频全局光影图 Lightmap（建筑接地影 + 林缘林荫 + 暖阳草地/广场微光）
	var lm_img := _build_lightmap(W, H, draw)

	_splat_tex = ImageTexture.create_from_image(sp_img)
	_lm_tex = ImageTexture.create_from_image(lm_img)
	baked_splat = sp_img.save_png_to_buffer()
	baked_lightmap = lm_img.save_png_to_buffer()
	baked_hash = hash(data.tile_map_data)
	_sync_polygon()
	_sync_material()


func _build_lightmap(W: int, H: int, draw: PackedByteArray) -> Image:
	var lw := W * LM_SUB
	var lh := H * LM_SUB
	var lr := PackedFloat32Array(); lr.resize(lw * lh)
	var lg := PackedFloat32Array(); lg.resize(lw * lh)
	var lb := PackedFloat32Array(); lb.resize(lw * lh)
	lr.fill(0.5)
	lg.fill(0.5)
	lb.fill(0.5)

	# 低频暖阳起伏（广场与开阔草坪微暖，边缘林区微凉，范围极克制 ±4%）
	for y in lh:
		var fy := float(y) / float(lh)
		for x in lw:
			var fx := float(x) / float(lw)
			var sun := sin(fx * 5.2 + 0.6) * cos(fy * 4.4 - 0.3) * 0.5 + sin((fx + fy) * 8.1) * 0.25
			var idx := y * lw + x
			var gx := clampi(x / LM_SUB, 0, W - 1)
			var gy := clampi(y / LM_SUB, 0, H - 1)
			var k := draw[gy * W + gx]
			var warm := 0.018 * sun + (0.014 if k == 4 else 0.0)
			lr[idx] = 0.5 + warm * 1.15
			lg[idx] = 0.5 + warm * 0.95
			lb[idx] = 0.5 + warm * 0.55

	# 扫描“摆设”层的房屋和林木，给地面铺设柔和接地暗影与林荫
	var map_root := get_parent().get_parent() if get_parent() != null else null
	var world := map_root.get_node_or_null("摆设") if map_root != null else null
	if world != null:
		var scale_xy := float(LM_SUB) / float(Defs.TILE)
		for o in world.get_children():
			if not (o is Sprite2D):
				continue
			var sp: Sprite2D = o
			if not sp.visible or sp.texture == null:
				continue
			var rect: Rect2 = sp.get_rect()
			var w_px: float = absf(rect.size.x * sp.scale.x)
			var h_px: float = absf(rect.size.y * sp.scale.y)
			if w_px < 20.0:
				continue
			var is_building := w_px >= 56.0
			var is_tree := (not is_building) and (h_px >= 34.0 or String(sp.name).contains("树") or String(sp.name).contains("林"))
			if not is_building and not is_tree:
				continue
			# 脚底中心偏右下（左上光源）
			var foot: Vector2 = sp.position + Vector2(3.5 if is_building else 2.0, 2.5 if is_building else 1.0)
			var rx: float = (w_px * (0.44 if is_building else 0.36)) * scale_xy
			var ry: float = (minf(w_px * 0.20, 22.0) if is_building else minf(w_px * 0.24, 10.0)) * scale_xy
			if rx < 0.8 or ry < 0.6:
				continue
			var cx: float = foot.x * scale_xy
			var cy: float = foot.y * scale_xy
			var x0 := maxi(0, floori(cx - rx - 1.0))
			var x1 := mini(lw - 1, ceili(cx + rx + 1.0))
			var y0 := maxi(0, floori(cy - ry - 1.0))
			var y1 := mini(lh - 1, ceili(cy + ry + 1.0))
			var str_r := 0.085 if is_building else 0.048
			var str_g := 0.070 if is_building else 0.036
			var str_b := 0.055 if is_building else 0.025
			for py in range(y0, y1 + 1):
				var dy := (float(py) + 0.5 - cy) / ry
				var dy2 := dy * dy
				if dy2 >= 1.0:
					continue
				for px in range(x0, x1 + 1):
					var dx := (float(px) + 0.5 - cx) / rx
					var d2 := dx * dx + dy2
					if d2 >= 1.0:
						continue
					var falloff := (1.0 - d2) * (1.0 - d2)
					var pi := py * lw + px
					lr[pi] = maxf(0.37, lr[pi] - str_r * falloff)
					lg[pi] = maxf(0.39, lg[pi] - str_g * falloff)
					lb[pi] = maxf(0.41, lb[pi] - str_b * falloff)

	lr = _blur_separable(lr, lw, lh, 3, 2)
	lg = _blur_separable(lg, lw, lh, 3, 2)
	lb = _blur_separable(lb, lw, lh, 3, 2)

	var bytes := PackedByteArray()
	bytes.resize(lw * lh * 4)
	for i in lw * lh:
		var o := i * 4
		bytes[o] = clampi(roundi(lr[i] * 255.0), 0, 255)
		bytes[o + 1] = clampi(roundi(lg[i] * 255.0), 0, 255)
		bytes[o + 2] = clampi(roundi(lb[i] * 255.0), 0, 255)
		bytes[o + 3] = 255
	return Image.create_from_data(lw, lh, false, Image.FORMAT_RGBA8, bytes)


## O(W*H) 滑动窗口可分离盒式模糊（重复 2 次逼近高斯模糊，边沿钳位）。
static func _blur_separable(src: PackedFloat32Array, w: int, h: int, radius: int, passes: int) -> PackedFloat32Array:
	if radius <= 0 or w <= 0 or h <= 0:
		return src
	var cur := src
	var tmp := PackedFloat32Array()
	tmp.resize(w * h)
	var inv := 1.0 / float(radius * 2 + 1)
	for _p in passes:
		# 水平方向
		for y in h:
			var row := y * w
			var acc := cur[row] * float(radius + 1)
			for k in range(1, radius + 1):
				acc += cur[row + mini(k, w - 1)]
			for x in w:
				tmp[row + x] = acc * inv
				var add_x := mini(x + radius + 1, w - 1)
				var sub_x := maxi(x - radius, 0)
				acc += cur[row + add_x] - cur[row + sub_x]
		# 垂直方向
		var nxt := PackedFloat32Array()
		nxt.resize(w * h)
		for x in w:
			var acc := tmp[x] * float(radius + 1)
			for k in range(1, radius + 1):
				acc += tmp[mini(k, h - 1) * w + x]
			for y in h:
				nxt[y * w + x] = acc * inv
				var add_y := mini(y + radius + 1, h - 1)
				var sub_y := maxi(y - radius, 0)
				acc += tmp[add_y * w + x] - tmp[sub_y * w + x]
		cur = nxt
	return cur
