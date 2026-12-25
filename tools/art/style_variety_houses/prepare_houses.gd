extends SceneTree
## 只读现有布局／素材，仅写本批素材与报告；不加载游戏，不改碰撞，不运行测试。
## 在本目录的最小 project.godot 下运行（2026-11-09 已停用：嵌套 project.godot 让主项目冷导入报警告失败，改名成 project.godot.txt；要再跑先改回原名，跑完再改回去）：
## Godot_console --headless --path tools/art/style_variety_houses --script prepare_houses.gd -- process
## 原图门脚必须人工标注在 houses/raw_measurements.json，不能把提示词当测量值。

const BATCH := "art_work/style_variety_formal_20261109/houses/"
const OUT := "assets/map_world/style_variety_houses/"
const REPORT := "reports/style_variety_houses_20261109/"
var base: String
var failures: Array[String] = []
var image_cache: Dictionary = {}

func _initialize() -> void:
	base = ProjectSettings.globalize_path("res://").path_join("../../..").simplify_path().trim_suffix("/")
	if not FileAccess.file_exists(base.path_join("AGENTS.md")):
		push_error("处理工具必须留在项目 tools/art/style_variety_houses 下")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var mode := args[0] if not args.is_empty() else "process"
	for p in [OUT, REPORT]:
		DirAccess.make_dir_recursive_absolute(_abs(p))
	if mode == "process":
		_process_images(args.slice(1))
	elif mode == "preview":
		_make_previews(args.slice(1))
	elif mode == "baseline":
		_make_previews(args.slice(1), true)
	else:
		failures.append("未知命令：" + mode)
	for failure in failures:
		printerr(failure)
	quit(0 if failures.is_empty() else 1)

func _abs(path: String) -> String:
	var p := base.path_join(path.trim_prefix("res://")).simplify_path()
	assert(p.begins_with(base + "/"), "拒绝工作区以外的路径")
	return p

func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(_abs(path)): return {}
	var result = JSON.parse_string(FileAccess.get_file_as_string(_abs(path)))
	return result if result is Dictionary else {}

func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(_abs(path), FileAccess.WRITE)
	assert(f != null, "无法写文件：" + path)
	f.store_string(JSON.stringify(data, "\t", false) + "\n")

func _image(path: String) -> Image:
	if not image_cache.has(path):
		var img := Image.load_from_file(_abs(path))
		if img == null or img.is_empty(): return null
		img.convert(Image.FORMAT_RGBA8)
		image_cache[path] = img
	return image_cache[path]

func _vec(a: Array) -> Vector2i:
	return Vector2i(roundi(a[0]), roundi(a[1]))

func _rect(a: Array) -> Rect2i:
	return Rect2i(roundi(a[0]), roundi(a[1]), roundi(a[2]), roundi(a[3]))

func _array(v: Vector2i) -> Array:
	return [v.x, v.y]

func _rect_array(r: Rect2i) -> Array:
	return [r.position.x, r.position.y, r.size.x, r.size.y]

func _clear_background(img: Image) -> void:
	# 与 prepare_season_art.gd 相同的底色判定与邻边去溢色，保留内部粉紫物件。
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
			if cleared[y * w + x] == 1: continue
			var c := img.get_pixel(x, y)
			var s := minf(c.r, c.b) - c.g
			if s < 0.15 or not _near(cleared, w, h, x, y): continue
			var a := clampf(1.0 - s, 0.05, 1.0)
			img.set_pixel(x, y, Color(clampf((c.r - s) / a, 0, 1), clampf(c.g / a, 0, 1), clampf((c.b - s) / a, 0, 1), c.a * a))

func _near(mask: PackedByteArray, w: int, h: int, x: int, y: int) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var nx := x + dx
			var ny := y + dy
			if nx >= 0 and ny >= 0 and nx < w and ny < h and mask[ny * w + nx] == 1: return true
	return false

func _process_images(selected: PackedStringArray) -> void:
	var geometry := _json(BATCH + "geometry.json")
	var measurements := _json(BATCH + "raw_measurements.json")
	if geometry.is_empty() or measurements.is_empty():
		failures.append("缺少 geometry.json 或 raw_measurements.json；未写任何素材")
		return
	var by_id := {}
	for row in geometry.get("houses", geometry.get("records", [])):
		by_id[str(row.id)] = row
	var old := _json(OUT + "index.json")
	var entries := {}
	for row in old.get("houses", []): entries[str(row.id)] = row
	var checks: Array = []
	for m in measurements.get("records", []):
		var id := str(m.id)
		if not selected.is_empty() and not id in selected: continue
		if not by_id.has(id):
			failures.append(id + "：缺少几何资料")
			continue
		var result := _process_house(by_id[id], m)
		checks.append(result)
		if result.get("ok", false): entries[id] = result.entry
	var sorted: Array = entries.keys()
	sorted.sort()
	var houses: Array = []
	for id in sorted: houses.append(entries[id])
	_write(OUT + "index.json", {"version": 1, "purpose": "21 户春季房屋独立素材索引；未接入地图", "season": "spring", "source_pixels_per_tile": 64, "world_units_per_tile": 16, "world_units_per_pixel": 0.25, "import_contract": {"compress/mode": 0, "mipmaps/generate": false, "texture_filter": "nearest", "备注": "后续接入时执行，本批未触发主项目导入"}, "collision_policy": "沿用现有布局，不依据新素材 alpha 重建碰撞", "houses": houses})
	_write(REPORT + "处理检查.json", {"说明": "图片处理检查；不是游戏测试或实机验收", "checks": checks, "errors": failures})
	print("完成处理：%d 项；独立索引 %d 户" % [checks.size(), houses.size()])

func _process_house(g: Dictionary, m: Dictionary) -> Dictionary:
	var id := str(m.id)
	var raw_path := str(m.raw_file)
	var loaded := _image(raw_path)
	if loaded == null: return _failed(id, "原图无法读取")
	var raw: Image = loaded.duplicate()
	var raw_size := raw.get_size()
	_clear_background(raw)
	var bounds := raw.get_used_rect()
	if bounds.size.x == 0 or bounds.size.y == 0: return _failed(id, "去底后没有有效内容")
	if not m.has("door_bottom_px") or not m.has("door_height_px"): return _failed(id, "门脚和门高尚未人工标注")
	var canvas := _vec(g.formal_canvas_px)
	var target_door := _vec(g.formal_door_base_px)
	var source_door := _vec(m.door_bottom_px)
	var original_source_door := source_door
	var target_width: float = float(g.get("target_body_width_px", canvas.x))
	# 统一等比缩到原占地范围内，同时保持门脚坐标。不能只按总宽缩小后再裁左右边。
	var fit_scale: float = target_width / bounds.size.x
	var left_extent: int = source_door.x - bounds.position.x
	var right_extent: int = bounds.end.x - source_door.x
	var top_extent: int = source_door.y - bounds.position.y
	var bottom_extent: int = bounds.end.y - source_door.y
	if left_extent > 0: fit_scale = minf(fit_scale, float(target_door.x) / left_extent)
	if right_extent > 0: fit_scale = minf(fit_scale, float(canvas.x - target_door.x) / right_extent)
	if top_extent > 0: fit_scale = minf(fit_scale, float(target_door.y) / top_extent)
	var contact_tolerance_px := 0.0
	# 台阶旁固定盆器的底边可比门槛低几像素：整图上移保留盆器，明确记录门脚误差。
	# 最多4成品像素（1世界单位）；超出时不能继续假称门位相同。
	if bottom_extent > 0 and target_door.y == canvas.y:
		contact_tolerance_px = bottom_extent * fit_scale
		if contact_tolerance_px > 4.0: return _failed(id, "门脚以下仍有内容（%.1f成品像素；原图有效范围%s），请复核接地标注" % [contact_tolerance_px, bounds])
		source_door.y = bounds.end.y
		top_extent = source_door.y - bounds.position.y
		fit_scale = minf(fit_scale, float(target_door.y) / top_extent)
	elif bottom_extent > 0:
		fit_scale = minf(fit_scale, float(canvas.y - target_door.y) / bottom_extent)
	var f: float = float(m.get("scale_override", fit_scale))
	if f > 1.000001: return _failed(id, "有效像素不足，禁止放大：比例 %.4f" % f)
	if f <= 0: return _failed(id, "缩放比例不合法")
	var piece := raw.get_region(bounds)
	var new_size := Vector2i(maxi(1, roundi(bounds.size.x * f)), maxi(1, roundi(bounds.size.y * f)))
	if new_size != piece.get_size(): piece.resize(new_size.x, new_size.y, Image.INTERPOLATE_LANCZOS)
	var door_in_piece := Vector2i(roundi((source_door.x - bounds.position.x) * f), roundi((source_door.y - bounds.position.y) * f))
	var offset := target_door - door_in_piece
	if offset.x < 0 or offset.y < 0 or offset.x + new_size.x > canvas.x or offset.y + new_size.y > canvas.y:
		return _failed(id, "门位对齐后超出画布，禁止裁断：位置 %s，尺寸 %s，画布 %s；应重画或人工校准" % [offset, new_size, canvas])
	var img := Image.create(canvas.x, canvas.y, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	img.blit_rect(piece, Rect2i(Vector2i.ZERO, new_size), offset)
	var path := OUT + id + ".png"
	if img.save_png(_abs(path)) != OK: return _failed(id, "PNG 保存失败")
	var door_h: float = float(m.door_height_px) * f
	var warnings: Array[String] = []
	if door_h < 112 or door_h > 144: warnings.append("门高 %.1f 源像素，偏离约 2 格的 112～144 审核范围" % door_h)
	if contact_tolerance_px > 0: warnings.append("保留低于门槛的固定陈设，整图上移 %.1f 源像素（不超过4像素）" % contact_tolerance_px)
	var entry := {"id": id, "household_id": g.get("household_id", ""), "name": g.get("building_name", ""), "map_id": g.get("map_id", ""), "path": path, "usage": "map", "season": "spring", "canvas_px": _array(canvas), "world_canvas": [canvas.x / 4.0, canvas.y / 4.0], "anchor_px": g.formal_anchor_px, "door_bottom_px": _array(target_door), "door_height_px": snappedf(door_h, 0.1), "door_width_px": snappedf(float(m.get("door_width_px", 0)) * f, 0.1), "opaque_bbox_px": _rect_array(img.get_used_rect()), "raw_file": raw_path, "raw_sha256": FileAccess.get_sha256(_abs(raw_path)), "raw_pixels": _array(raw_size), "raw_opaque_bbox_px": _rect_array(bounds), "uniform_scale": f, "translation_px": _array(offset), "wall_rows": g.standard_wall_rows, "roof_rows": g.standard_roof_rows, "source_geometry": g, "warnings": warnings, "adoption": "已制作；未替换地图；画风由人工单独验收"}
	entry["measured_door_bottom_raw_px"] = _array(original_source_door)
	entry["door_contact_error_px"] = snappedf((source_door.y - original_source_door.y) * f, 0.1)
	print("已处理 %s %s 门高 %.1f，比例 %.4f" % [id, canvas, door_h, f])
	return {"id": id, "ok": true, "entry": entry}

func _failed(id: String, why: String) -> Dictionary:
	failures.append(id + "：" + why)
	return {"id": id, "ok": false, "reason": why}

func _make_previews(selected: PackedStringArray, baseline := false) -> void:
	var index := _json(OUT + "index.json")
	if baseline:
		index = {"houses": []}
		for g in _json(BATCH + "geometry.json").get("houses", []):
			index.houses.append({"id": g.id, "map_id": g.map_id, "source_geometry": g})
	if index.get("houses", []).is_empty():
		failures.append("尚无处理后的房屋可拼图")
		return
	var scenes := {}
	var replacement := {}
	for row in index.houses:
		var geo: Dictionary = row.source_geometry
		if not baseline: replacement[str(row.map_id) + "/" + str(geo.existing_scene_node)] = row
	var evidence: Array = []
	for row in index.houses:
		if not selected.is_empty() and not str(row.id) in selected: continue
		var geo: Dictionary = row.source_geometry
		var map_id := str(row.map_id)
		if not scenes.has(map_id): scenes[map_id] = _scene_sprites(str(geo.scene_file))
		var layout := _json(str(geo.layout_file))
		var footprint := _rect(geo.rect_tiles)
		# 20×16 格，PNG 中每格 64 像素；地图原点不变，只取门前局部。
		var origin := Vector2i((footprint.position.x + footprint.size.x / 2 - 10) * 64, (footprint.end.y - 12) * 64)
		origin.x = clampi(origin.x, 0, maxi(0, int(layout.size[0]) * 64 - 1280))
		origin.y = clampi(origin.y, 0, maxi(0, int(layout.size[1]) * 64 - 1024))
		var canvas := _ground_preview(layout, origin, Vector2i(1280, 1024))
		var objects: Array = scenes[map_id].duplicate(true)
		for obj in objects:
			var key := map_id + "/" + str(obj.name)
			if replacement.has(key):
				var repl: Dictionary = replacement[key]
				obj.texture = repl.path
				obj.offset = [-float(repl.anchor_px[0]), -float(repl.anchor_px[1])]
				obj.scale = [0.25, 0.25]
				obj.new_house = true
				obj.modulate = [1, 1, 1, 1]
		objects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.depth) < float(b.depth))
		for obj in objects: _draw_sprite(canvas, obj, origin)
		# 现有主角图按 104 源像素身高加在门前，纯作比例尺，不表示实际游戏站位。
		var actor := _image("assets/map_format/player/player_walk.png")
		if actor != null:
			actor = actor.get_region(Rect2i(0, 0, actor.get_width() / 4, actor.get_height() / 4))
			var used := actor.get_used_rect()
			actor = actor.get_region(used)
			var aw := roundi(actor.get_width() * 104.0 / actor.get_height())
			actor.resize(aw, 104, Image.INTERPOLATE_LANCZOS)
			var front := _vec(geo.door_front_tile) * 64 + Vector2i(96, 96) - origin
			canvas.blend_rect(actor, Rect2i(Vector2i.ZERO, actor.get_size()), front - Vector2i(aw / 2, 104))
		var image_path := REPORT + str(row.id) + ("_现有地图尺度参考.png" if baseline else "_地图局部_1比1.png")
		canvas.save_png(_abs(image_path))
		var guide: Image = canvas.duplicate()
		for x in range(0, 1280, 64): _line(guide, Vector2i(x, 0), Vector2i(x, 1023), Color(1, 1, 1, 0.25))
		for y in range(0, 1024, 64): _line(guide, Vector2i(0, y), Vector2i(1279, y), Color(1, 1, 1, 0.25))
		_outline(guide, Rect2i(footprint.position * 64 - origin, footprint.size * 64), Color(1, 0.65, 0.1, 0.9))
		_outline(guide, Rect2i(_vec(geo.door_tile) * 64 - origin, Vector2i(64, 64)), Color(0.1, 0.85, 1, 0.9))
		_outline(guide, Rect2i(_vec(geo.door_front_tile) * 64 - origin, Vector2i(64, 64)), Color(0.4, 1, 0.4, 0.9))
		var guide_path := REPORT + str(row.id) + ("_原图门位占地.png" if baseline else "_门位占地核对.png")
		guide.save_png(_abs(guide_path))
		evidence.append({"id": row.id, "map_id": map_id, "image": image_path, "geometry_overlay": guide_path, "source_pixel_origin": _array(origin), "source_pixels_per_tile": 64, "output_pixels": [1280, 1024], "layout_sha256": FileAccess.get_sha256(_abs(str(geo.layout_file))), "scene_sha256": FileAccess.get_sha256(_abs(str(geo.scene_file))), "说明": "现有布局与场景精灵的静态图像拼合；只在图片内换图，地图文件未改。地面采用现有纹理按原格种类铺排，未模拟实时着色器、昼夜、动画、遮挡与行走。主角是额外的104源像素比例参照。橙框为冻结占地，蓝框为门格，绿框为门前格。"})
		print("已拼图 %s，地图 %s，每格64源像素" % [row.id, map_id])
	_write(REPORT + ("原图拼图说明.json" if baseline else "地图拼图说明.json"), {"类型": "现有地图原图尺度参考" if baseline else "静态地图局部拼图，非实机截图、非测试", "evidence": evidence})

func _ground_preview(layout: Dictionary, origin: Vector2i, size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.42, 0.55, 0.34))
	var grass := _image("assets/map_village_c/spring/ground_lawn.png")
	var dirt := _image("assets/map_village_c/spring/ground_dirt.png")
	var stone := _image("assets/map_village_c/spring/ground_paving_stone.png")
	var water := _image("assets/map_village_c/spring/water_tile.png")
	if str(layout.id) == "shiomi_harbor": dirt = _image("assets/map_world/spring/ground_sand.png")
	for yy in size.y / 64:
		for xx in size.x / 64:
			var world := origin + Vector2i(xx, yy) * 64
			var tile := Vector2i(floori(world.x / 64.0), floori(world.y / 64.0))
			if tile.x < 0 or tile.y < 0 or tile.x >= int(layout.size[0]) or tile.y >= int(layout.size[1]): continue
			var code: String = str(layout.rows[tile.y])[tile.x]
			var tex := grass
			if code in ["s", "t", "m"]: tex = stone
			if code in ["d", "a", "o", "v", "n"]: tex = dirt
			if code in ["w", "W", "h", "B", "O"]: tex = water
			if tex == null: continue
			var src := Vector2i(posmod(world.x, tex.get_width()), posmod(world.y, tex.get_height()))
			# 现有地面纹理均为64的整数倍；按世界位置取样，不每格重置纹理。
			img.blit_rect(tex, Rect2i(src, Vector2i(64, 64)), Vector2i(xx, yy) * 64)
	return img

func _quoted(text: String, key: String) -> String:
	var rx := RegEx.new()
	rx.compile(key + "=\"([^\"]+)\"")
	var found := rx.search(text)
	return found.get_string(1) if found != null else ""

func _numbers(text: String) -> Array:
	var start := text.find("(")
	var end := text.rfind(")")
	var out: Array = []
	for part in text.substr(start + 1, end - start - 1).split(","): out.append(float(part))
	return out

func _scene_sprites(path: String) -> Array:
	var text := FileAccess.get_file_as_string(_abs(path))
	var textures := {}
	for line in text.split("\n"):
		if line.begins_with("[ext_resource") and line.contains("type=\"Texture2D\""):
			textures[_quoted(line, "id")] = _quoted(line, "path").trim_prefix("res://")
	var out: Array = []
	for block in text.split("[node "):
		var header := block.get_slice("\n", 0)
		if not header.contains("type=\"Sprite2D\""): continue
		var parent := _quoted(header, "parent")
		if parent.contains("/"): continue # 子动画、局部挂件不当成世界坐标精灵。
		var obj := {"name": _quoted(header, "name"), "parent": parent, "position": [0, 0], "scale": [1, 1], "offset": [0, 0], "texture": "", "centered": true, "flip_h": false, "modulate": [1, 1, 1, 1], "new_house": false}
		for line in block.split("\n"):
			if not line.contains(" = "): continue
			var key := line.get_slice(" = ", 0)
			var value := line.get_slice(" = ", 1)
			if key in ["position", "scale", "offset", "modulate"]: obj[key] = _numbers(value)
			elif key in ["centered", "flip_h"]: obj[key] = value == "true"
			elif key == "texture": obj.texture = textures.get(value.get_slice("\"", 1), "")
		if str(obj.texture).is_empty(): continue
		var band := 3
		if parent == "贴地": band = 0
		if parent == "桥码头": band = 1
		if parent == "墙身": band = 2
		if parent == "屋顶": band = 4
		obj.depth = band * 100000 + float(obj.position[1])
		out.append(obj)
	return out

func _draw_sprite(canvas: Image, obj: Dictionary, origin: Vector2i) -> void:
	var source := _image(str(obj.texture))
	if source == null: return
	var scaled := Vector2(float(obj.scale[0]) * 4.0, float(obj.scale[1]) * 4.0)
	var at := Vector2(float(obj.position[0]) * 4, float(obj.position[1]) * 4) - Vector2(origin)
	at += Vector2(float(obj.offset[0]) * scaled.x, float(obj.offset[1]) * scaled.y)
	var image_size := Vector2i(roundi(source.get_width() * scaled.x), roundi(source.get_height() * scaled.y))
	if bool(obj.centered): at -= Vector2(image_size) / 2.0
	var pos := Vector2i(roundi(at.x), roundi(at.y))
	if not Rect2i(pos, image_size).intersects(Rect2i(Vector2i.ZERO, canvas.get_size())): return
	var pic: Image = source.duplicate()
	if image_size != pic.get_size(): pic.resize(image_size.x, image_size.y, Image.INTERPOLATE_LANCZOS)
	if bool(obj.flip_h): pic.flip_x()
	var tint := Color(float(obj.modulate[0]), float(obj.modulate[1]), float(obj.modulate[2]), float(obj.modulate[3]))
	if tint != Color.WHITE:
		for y in pic.get_height():
			for x in pic.get_width(): pic.set_pixel(x, y, pic.get_pixel(x, y) * tint)
	if bool(obj.new_house): _contact_shadow(canvas, pic, pos)
	canvas.blend_rect(pic, Rect2i(Vector2i.ZERO, pic.get_size()), pos)

func _contact_shadow(canvas: Image, house: Image, at: Vector2i) -> void:
	# 仅拼图时按墙脚轮廓生成，正式PNG没有地面投影；不增加地图节点。
	var bottom := house.get_used_rect().end.y
	for x in house.get_width():
		var ground := -1
		for y in range(bottom - 1, maxi(-1, bottom - 128), -1):
			if house.get_pixel(x, y).a > 0.5:
				ground = y + 1
				break
		if ground < 0: continue
		for d in 14:
			var p := at + Vector2i(x, ground + d)
			if p.x < 0 or p.y < 0 or p.x >= canvas.get_width() or p.y >= canvas.get_height(): continue
			var alpha := 0.6 * (1.0 - smoothstep(0.0, 5.0, float(d))) + 0.16 * (1.0 - smoothstep(0.0, 13.0, float(d)))
			canvas.set_pixelv(p, canvas.get_pixelv(p).blend(Color(0.05, 0.12, 0.08, alpha)))

func _line(img: Image, a: Vector2i, b: Vector2i, color: Color) -> void:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in n + 1:
		var p := Vector2i(Vector2(a).lerp(Vector2(b), float(i) / maxi(1, n)))
		if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height(): img.set_pixelv(p, img.get_pixelv(p).blend(color))

func _outline(img: Image, rect: Rect2i, color: Color) -> void:
	for d in 2:
		var a := rect.position + Vector2i(d, d)
		var b := rect.end - Vector2i(1 + d, 1 + d)
		_line(img, a, Vector2i(b.x, a.y), color)
		_line(img, a, Vector2i(a.x, b.y), color)
		_line(img, b, Vector2i(b.x, a.y), color)
		_line(img, b, Vector2i(a.x, b.y), color)
