extends SceneTree
## 本批家具的离线图片处理；不加载场景、不导入资源、不运行测试。
## Godot --headless --path <空工具工程> --script <本脚本绝对路径> -- <manifest绝对路径>
## manifest: {"items":[{"id":"f01_01","name":"矮茶桌","set_id":"F01",
## "raw_file":"art_work/.../raw/f01_01.png","width_px":120,"footprint_tiles":[2,1],
## "anchor_mode":"bottom_center","layer":"摆设","direction":"down","format_reference":"assets/...png"}]}
## 可选 source_rect=[x,y,w,h] 在原稿上切件；mount_uv=[0.5,0] 指定挂点在有效图中的位置。
## 同 id 的所有方向共用 down 方向的像素比例；可用 reference_width_px 显式指定下向源图有效宽。
## 每次用完整 manifest 重建本批索引；PNG 先暂存，整批成功才更换本批目录和索引，旧输出保留在 .test_runs。

## 装饰等同类素材也用本脚本：manifest 顶层可给 out_dir、index、metrics、batch、category、kind 覆盖下面的默认值。
var OUT := "assets/items/style_variety/furniture/"
var INDEX := "assets/items/style_variety/index_furniture.json"
var METRICS := "reports/formal_furniture_20261109/image_metrics.json"
var BATCH := "style_variety_formal_20261109/furniture"
var CATEGORY := "室内家具"
var KIND := "furniture"
const PADDING := 4

var _root: String
var _files: Array = []
var _metrics: Array = []
var _failures: Array = []
var _prepared: Array = []
var _groups: Dictionary = {}
var _raw_cache: Dictionary = {}
var _stage: String


func _initialize() -> void:
	var script_path: String = get_script().resource_path
	if script_path.begins_with("res://"):
		script_path = ProjectSettings.globalize_path(script_path)
	_root = script_path.get_base_dir().get_base_dir().get_base_dir().get_base_dir().simplify_path()
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("需要一个完整 manifest 路径；不接受空清单。")
		quit(1)
		return
	var manifest_path := _path(args[0])
	if manifest_path.is_empty() or not FileAccess.file_exists(manifest_path):
		push_error("manifest 不在本工作树内或不存在。")
		quit(1)
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(manifest_path)) != OK or not parser.data is Dictionary:
		push_error("manifest 不是有效 JSON 对象。")
		quit(1)
		return
	var manifest: Dictionary = parser.data
	OUT = str(manifest.get("out_dir", OUT))
	INDEX = str(manifest.get("index", INDEX))
	METRICS = str(manifest.get("metrics", METRICS))
	BATCH = str(manifest.get("batch", BATCH))
	CATEGORY = str(manifest.get("category", CATEGORY))
	KIND = str(manifest.get("kind", KIND))
	if not manifest.get("items") is Array or manifest.items.is_empty():
		push_error("manifest.items 必须是非空数组。")
		quit(1)
		return
	_stage = ".test_runs/formal_furniture/processed_%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_path(_stage + "furniture/"))
	var seen := {}
	for value in manifest.items:
		if not value is Dictionary:
			_fail("未知", "清单项不是对象")
			continue
		var item: Dictionary = value
		var key := str(item.get("id", "")) + "_" + str(item.get("direction", ""))
		if seen.has(key):
			_fail(key, "重复的物件与朝向")
			continue
		seen[key] = true
		var prepared := _prepare_item(item)
		if not prepared.is_empty():
			_prepared.append(prepared)
			var id := str(item.id)
			if not _groups.has(id):
				_groups[id] = {"longest": 0, "reference_width": 0, "width_px": int(item.width_px)}
			var group: Dictionary = _groups[id]
			group.longest = maxi(int(group.longest), maxi(prepared.source.get_width(), prepared.source.get_height()))
			if item.direction in ["down", "any"]:
				group.reference_width = prepared.source.get_width()
			if item.has("reference_width_px"):
				group.reference_width = int(item.reference_width_px)
			if item.has("map_box_px") and item.direction in ["down", "any"]:
				# 装饰：地图版着色范围不超过 map_box_px（宽×高），按原图主体宽高比定宽
				var box: Array = item.map_box_px
				var src: Image = prepared.source
				group.width_px = int(floor(minf(float(box[0]), float(box[1]) * src.get_width() / src.get_height())))
				item.width_px = group.width_px
			if not item.has("map_box_px") and int(item.width_px) != int(group.width_px):
				_fail(id, "同件各方向的 width_px 必须一致；侧面按同倍率处理，不另定宽")
	_raw_cache.clear()
	for prepared in _prepared:
		var group: Dictionary = _groups[str(prepared.item.id)]
		if int(group.reference_width) <= 0:
			_fail(str(prepared.item.id), "同件缺少 down 主视图或 reference_width_px")
			continue
		_process_item(prepared, group)
	var index_data := {
		"date": "2026-11-09", "batch": BATCH,
		"source": manifest_path.trim_prefix(_root + "/"),
		"tool": "tools/art/style_variety/process_furniture.gd",
		"status": "图片处理完成，画风与比例需人工验收" if _failures.is_empty() else "部分图片处理失败",
		"integration": "未接入游戏；占地是本批素材摆放约定，不修改碰撞或存档",
		"source_px_per_tile": 64, "world_units_per_tile": 16,
		"import_settings": {"compress/mode": 0, "mipmaps/generate": false, "filter": "nearest"},
		"files": _files, "failures": _failures,
	}
	var saved_index := false
	if _failures.is_empty() and not _files.is_empty():
		saved_index = _publish(index_data)
	else:
		push_error("整批未完成，本次不写正式索引；已有索引仍对应此前批次，详情见 image_metrics.json。")
	var saved_metrics := _write_json(METRICS, {
		"scope": "离线 PNG 去底、裁切、缩放与透明指标；不是游戏测试或画风验收",
		"items": _metrics, "failures": _failures,
	})
	print("家具图片处理：%d 个文件，%d 项失败" % [_files.size(), _failures.size()])
	quit(0 if _failures.is_empty() and saved_index and saved_metrics else 1)


func _prepare_item(item: Dictionary) -> Dictionary:
	var id := str(item.get("id", ""))
	var direction := str(item.get("direction", ""))
	var key := id + "_" + direction
	if not _slug(id) or not direction in ["down", "up", "left", "right", "any"]:
		_fail(key, "编号或朝向不合法")
		return {}
	for field in ["name", "set_id", "raw_file", "width_px", "footprint_tiles", "anchor_mode", "layer", "format_reference"]:
		if not item.has(field):
			_fail(key, "缺少字段：" + field)
			return {}
	var footprint: Variant = item.footprint_tiles
	if not footprint is Array or footprint.size() != 2 or float(footprint[0]) < 0 or float(footprint[1]) < 0:
		_fail(key, "占地必须为两个非负数（墙挂、吊挂件为 0）")
		return {}
	var anchor_mode := str(item.anchor_mode)
	if not anchor_mode in ["bottom_center", "center", "mount"] or int(item.width_px) < 1:
		_fail(key, "锚点模式或地图宽度不合法")
		return {}
	var raw_path := _path(str(item.raw_file))
	var reference_path := _path(str(item.format_reference))
	if raw_path.is_empty() or not FileAccess.file_exists(raw_path):
		_fail(key, "原图缺失或越出当前工作树")
		return {}
	if reference_path.is_empty() or not FileAccess.file_exists(reference_path):
		_fail(key, "格式参考缺失或越出当前工作树")
		return {}
	if not _raw_cache.has(raw_path):
		var loaded := Image.load_from_file(raw_path)
		if loaded == null or loaded.is_empty():
			_fail(key, "原图无法解码")
			return {}
		loaded.convert(Image.FORMAT_RGBA8)
		var had_alpha := loaded.detect_alpha() != Image.ALPHA_NONE
		var removed := 0 if had_alpha else _clear_background(loaded)
		if not had_alpha and removed == 0:
			_fail(key, "不透明原图没有品红底；拒绝把未知底色当成家具")
			return {}
		_raw_cache[raw_path] = {"image": loaded, "had_alpha": had_alpha, "removed": removed}
	var raw: Image = _raw_cache[raw_path].image
	var raw_size := raw.get_size()
	var crop_rect := Rect2i(Vector2i.ZERO, raw_size)
	if item.has("source_rect"):
		var region: Variant = item.source_rect
		if not region is Array or region.size() != 4:
			_fail(key, "source_rect 必须是四个整数")
			return {}
		crop_rect = Rect2i(int(region[0]), int(region[1]), int(region[2]), int(region[3]))
		if crop_rect.size.x <= 0 or crop_rect.size.y <= 0 or not Rect2i(Vector2i.ZERO, raw_size).encloses(crop_rect):
			_fail(key, "裁切矩形超出原图")
			return {}
	var cut := raw.get_region(crop_rect)
	for corner in [Vector2i.ZERO, Vector2i(cut.get_width() - 1, 0), Vector2i(0, cut.get_height() - 1), cut.get_size() - Vector2i.ONE]:
		if cut.get_pixelv(corner).a > 0:
			_fail(key, "裁切后四角仍不透明，可能有未知背景或裁切越界")
			return {}
	var bbox := cut.get_used_rect()
	if bbox.size.x < 1 or bbox.size.y < 1:
		_fail(key, "去底后为空图")
		return {}
	var source := cut.get_region(bbox)
	var source_metrics := _alpha_stats(source)
	if int(source_metrics.magenta_pixels) > 0:
		_fail(key, "仍有明显品红像素，需重画或明确复核原图")
		return {}
	return {"item": item, "raw_path": raw_path, "reference_path": reference_path,
		"source": source, "raw_size": raw_size, "crop_rect": crop_rect, "bbox": bbox,
		"input_had_alpha": _raw_cache[raw_path].had_alpha, "removed": _raw_cache[raw_path].removed}


func _process_item(prepared: Dictionary, group: Dictionary) -> void:
	var item: Dictionary = prepared.item
	var id := str(item.id)
	var direction := str(item.direction)
	var key := id + "_" + direction
	var source: Image = prepared.source
	var raw_path := str(prepared.raw_path)
	var reference_path := str(prepared.reference_path)
	var raw_size: Vector2i = prepared.raw_size
	var crop_rect: Rect2i = prepared.crop_rect
	var bbox: Rect2i = prepared.bbox
	var footprint: Array = item.footprint_tiles
	var anchor_mode := str(item.anchor_mode)
	var master_scale := minf(1.0, 512.0 / float(group.longest))
	var master := _resize(source, master_scale)
	var source_to_map := float(group.width_px) / float(group.reference_width)
	if source_to_map > master_scale or maxi(master.get_width(), master.get_height()) < 112:
		_fail(key, "有效像素不足：地图或112像素图标需要放大，拒绝处理")
		return
	var map_scale := source_to_map / master_scale
	var map_piece := _resize(master, map_scale)
	var map_img := Image.create(map_piece.get_width() + PADDING * 2, map_piece.get_height() + PADDING * 2, false, Image.FORMAT_RGBA8)
	map_img.blit_rect(map_piece, Rect2i(Vector2i.ZERO, map_piece.get_size()), Vector2i(PADDING, PADDING))
	var icon_scale := 112.0 / float(maxi(master.get_width(), master.get_height()))
	var icon_piece := _resize(master, icon_scale)
	var icon := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	icon.blit_rect(icon_piece, Rect2i(Vector2i.ZERO, icon_piece.get_size()), (Vector2i(128, 128) - icon_piece.get_size()) / 2)
	var mount_value: Variant = item.get("mount_uv", [0.5, 0.0])
	if not mount_value is Array or mount_value.size() != 2:
		_fail(key, "mount_uv 必须为二维数组")
		return
	var mount_uv: Array = mount_value
	if float(mount_uv[0]) < 0 or float(mount_uv[0]) > 1 or float(mount_uv[1]) < 0 or float(mount_uv[1]) > 1:
		_fail(key, "mount_uv 必须为0～1之间的二维坐标")
		return
	var map_anchor := _anchor(map_piece.get_size(), anchor_mode, mount_uv) + Vector2(PADDING, PADDING)
	var images := {"master": master, "icon": icon, "map": map_img}
	var item_files: Array = []
	var checks := {}
	for usage in ["master", "icon", "map"]:
		var img: Image = images[usage]
		var path: String = OUT + key + "_" + str(usage) + ".png"
		var stats := _alpha_stats(img)
		if int(stats.magenta_pixels) > 0 or (usage != "master" and int(stats.border_nontransparent_pixels) > 0):
			_fail(key, usage + " 存在品红残色或不透明画布边缘")
			return
		var staged_path := _path(_stage + "furniture/" + path.get_file())
		if img.save_png(staged_path) != OK:
			_fail(key, "PNG 保存失败：" + path)
			return
		var anchor := map_anchor if usage == "map" else (_anchor(master.get_size(), anchor_mode, mount_uv) if usage == "master" else Vector2(64, 64))
		var entry := {
			"category": CATEGORY, "kind": KIND, "item": item.name,
			"id": id, "set_id": item.set_id, "n": int(item.get("n", 1)),
			"file": path.trim_prefix("assets/items/"), "sheet": raw_path.get_file(), "use": usage,
			"size": _xy(img.get_size()), "canvas_px": _xy(img.get_size()), "anchor_px": _xy(anchor),
			"direction": direction, "layer": item.layer, "anchor_mode": anchor_mode,
			"footprint_tiles": footprint, "raw_file": raw_path.trim_prefix(_root + "/"),
			"raw_sha256": FileAccess.get_sha256(raw_path), "raw_pixels": _xy(raw_size),
			"source_rect": _rect(crop_rect), "source_bbox_px": _rect(Rect2i(crop_rect.position + bbox.position, bbox.size)),
			"effective_source_px": _xy(source.get_size()), "master_pixels": _xy(master.get_size()),
			"master_scale": master_scale, "scale_from_master": map_scale if usage == "map" else (icon_scale if usage == "icon" else 1.0),
			"group_reference_width_px": group.reference_width, "group_longest_px": group.longest,
			"source_to_map_scale": source_to_map, "group_scale_note": "同 id 各方向统一倍率；width_px 是 down 主视图着色宽",
			"format_reference": item.format_reference, "format_reference_sha256": FileAccess.get_sha256(reference_path),
			"sha256": FileAccess.get_sha256(staged_path), "alpha": stats,
			"style_check": "待人工并排检查；像素指标不证明画风一致",
		}
		if usage == "map":
			entry.world_canvas = _xy(Vector2(img.get_size()) / 4.0)
			entry.world_anchor = _xy(anchor / 4.0)
			entry.padding_px = PADDING
			entry.body_bbox_px = _rect(map_img.get_used_rect())
		item_files.append(entry)
		checks[usage] = stats
	_files.append_array(item_files)
	_metrics.append({"id": id, "direction": direction, "status": "图片处理完成", "input_had_alpha": prepared.input_had_alpha,
		"keyed_pixels_in_raw": prepared.removed, "source_pixels": _xy(source.get_size()), "master_pixels": _xy(master.get_size()),
		"map_pixels": _xy(map_img.get_size()), "map_anchor_px": _xy(map_anchor), "alpha": checks})
	print("完成 %s %s：地图 %dx%d" % [key, item.name, map_img.get_width(), map_img.get_height()])


## 整批成功后再换目录；此前输出保留为本次暂存目录中的备份，失败则恢复。
func _publish(data: Dictionary) -> bool:
	if not _write_json(_stage + "index_furniture.json", data):
		return false
	var final_dir := _path(OUT.trim_suffix("/"))
	var staged_dir := _path(_stage + "furniture")
	var backup_dir := _path(_stage + "previous_furniture")
	var final_index := _path(INDEX)
	var backup_index := _path(_stage + "previous_index.json")
	var staged_index := _path(_stage + "index_furniture.json")
	DirAccess.make_dir_recursive_absolute(final_dir.get_base_dir())
	var had_dir := DirAccess.dir_exists_absolute(final_dir)
	var had_index := FileAccess.file_exists(final_index)
	if had_dir and DirAccess.rename_absolute(final_dir, backup_dir) != OK:
		_fail("入库", "不能备份旧家具目录")
		return false
	if had_index and DirAccess.rename_absolute(final_index, backup_index) != OK:
		if had_dir:
			DirAccess.rename_absolute(backup_dir, final_dir)
		_fail("入库", "不能备份旧索引")
		return false
	var moved_dir := DirAccess.rename_absolute(staged_dir, final_dir) == OK
	var moved_index := moved_dir and DirAccess.rename_absolute(staged_index, final_index) == OK
	if not moved_index:
		if moved_dir:
			DirAccess.rename_absolute(final_dir, staged_dir)
		if had_dir:
			DirAccess.rename_absolute(backup_dir, final_dir)
		if had_index:
			DirAccess.rename_absolute(backup_index, final_index)
		_fail("入库", "目录或索引更换失败，已尝试恢复旧版本")
		return false
	return true


func _resize(source: Image, scale: float) -> Image:
	var result := source.duplicate() as Image
	if scale < 1.0:
		result.premultiply_alpha()
		result.resize(maxi(1, roundi(source.get_width() * scale)), maxi(1, roundi(source.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
		# 预乘后插值，恢复直通 alpha，避免透明边被黑色污染。
		for y in result.get_height():
			for x in result.get_width():
				var c := result.get_pixel(x, y)
				result.set_pixel(x, y, Color(clampf(c.r / c.a, 0, 1), clampf(c.g / c.a, 0, 1), clampf(c.b / c.a, 0, 1), c.a) if c.a > 0 else Color.TRANSPARENT)
	return result


## 沿用 prepare_season_art.gd 的色键和两像素邻域消溢色算法。
func _clear_background(img: Image) -> int:
	var w := img.get_width()
	var h := img.get_height()
	var cleared := PackedByteArray()
	cleared.resize(w * h)
	var removed := 0
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a == 0.0 or _magenta(c):
				img.set_pixel(x, y, Color.TRANSPARENT)
				cleared[y * w + x] = 1
				removed += 1
	for y in h:
		for x in w:
			if cleared[y * w + x] == 1:
				continue
			var c := img.get_pixel(x, y)
			var spill := minf(c.r, c.b) - c.g
			if spill < 0.15:
				continue
			var near := false
			for ny in range(maxi(0, y - 2), mini(h, y + 3)):
				for nx in range(maxi(0, x - 2), mini(w, x + 3)):
					if cleared[ny * w + nx] == 1:
						near = true
			if near:
				var alpha := clampf(1.0 - spill, 0.05, 1.0)
				img.set_pixel(x, y, Color(clampf((c.r - spill) / alpha, 0, 1), clampf(c.g / alpha, 0, 1), clampf((c.b - spill) / alpha, 0, 1), c.a * alpha))
	return removed


func _alpha_stats(img: Image) -> Dictionary:
	var stats := {"transparent_pixels": 0, "partial_pixels": 0, "opaque_pixels": 0, "magenta_pixels": 0, "border_nontransparent_pixels": 0}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a == 0:
				stats.transparent_pixels += 1
			elif c.a < 1:
				stats.partial_pixels += 1
			else:
				stats.opaque_pixels += 1
			if c.a > 0.1 and _magenta(c):
				stats.magenta_pixels += 1
			if c.a > 0 and (x == 0 or y == 0 or x == img.get_width() - 1 or y == img.get_height() - 1):
				stats.border_nontransparent_pixels += 1
	return stats


func _anchor(size: Vector2i, mode: String, mount_uv: Array) -> Vector2:
	if mode == "center":
		return Vector2(size) / 2.0
	if mode == "mount":
		return Vector2(size.x * float(mount_uv[0]), size.y * float(mount_uv[1]))
	return Vector2(float(size.x) / 2.0, size.y)


func _magenta(c: Color) -> bool:
	return c.r > 0.75 and c.b > 0.75 and c.g < 0.35


func _slug(value: String) -> bool:
	return not value.is_empty() and value.validate_filename() == value and not value.contains(".") and not value.contains(" ")


func _path(value: String) -> String:
	var path := value.replace("\\", "/")
	if path.begins_with("res://"):
		path = _root.path_join(path.trim_prefix("res://"))
	elif not path.is_absolute_path():
		path = _root.path_join(path)
	path = path.simplify_path()
	return path if path.to_lower().begins_with((_root + "/").to_lower()) else ""


func _xy(value: Variant) -> Array:
	return [value.x, value.y]


func _rect(value: Rect2i) -> Array:
	return [value.position.x, value.position.y, value.size.x, value.size.y]


func _write_json(relative_path: String, data: Dictionary) -> bool:
	var path := _path(relative_path)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("不能写入：" + relative_path)
		return false
	file.store_string(JSON.stringify(data, "  ", false) + "\n")
	return true


func _fail(id: String, reason: String) -> void:
	_failures.append({"id": id, "reason": reason})
	push_error(id + "：" + reason)
