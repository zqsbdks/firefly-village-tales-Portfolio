extends "res://tools/art/items_20261108/process_step2.gd"
## 本批普通服装的单文件处理；覆盖父类入口，不读旧物品任务表、不写旧索引。
## Godot --headless --path . --script res://tools/art/style_variety_clothes/process_clothes.gd -- res://art_work/style_variety_formal_20261109/clothes/tasks/C15_male_walk.json
## 支持 top、bottom、full、shoes 和 accessory（围巾手套、发夹、挎包、发带、胸针，见 _accessory）；帽子用 process_hats.py。

const BATCH_RAW := "res://art_work/style_variety_formal_20261109/clothes/raw/"
## 2026-11-09 用户决定换装系统先不做、服饰整类取消：处理结果只存档在 art_work，不进 assets、不登记索引。
const BATCH_OUT := "res://art_work/style_variety_formal_20261109/clothes/processed/"
const BATCH_REPORT := "res://reports/style_variety_clothes_20261109/"
const BATCH_SLOTS := {"top": [2], "bottom": [3], "full": [2, 3], "shoes": [4], "accessory": []}
const DIRECTION_NAMES := ["down", "up", "left", "right"]
const VISIBLE_ALPHA := 0.05

var job: Dictionary = {}
var result: Dictionary = {}
var problems: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not str(args[0]).begins_with("res://") or str(args[0]).simplify_path() != str(args[0]) or "\\" in str(args[0]):
		push_error("请只传入一个位于本工作树的 res:// 单件任务 JSON 路径。")
		quit(1)
		return
	var json := JSON.new()
	var parse_error := json.parse(FileAccess.get_file_as_string(args[0]))
	if parse_error != OK or not json.data is Dictionary:
		push_error("任务 JSON 读取失败：%s（第 %d 行）" % [json.get_error_message(), json.get_error_line()])
		quit(1)
		return
	job = json.data
	_validate_job()
	if not problems.is_empty():
		for issue in problems:
			push_error(issue)
		quit(1)
		return
	result = {
		"schema_version": 1, "item_id": job.item_id, "name": job.name,
		"hero": job.hero, "motion": job.motion, "slot": job.slot,
		"source": job.source, "output": job.output, "output_written": false,
		"cell": [96, 128], "sheet_size": [384, 512], "foot_anchor": [48, 126],
		"body_height_target": 116, "directions": DIRECTION_NAMES,
		"frames_per_direction": 4, "frames": [], "issues": [],
		"visual_review": "待逐帧人工检查；处理成功不代表画风或身体对齐验收通过",
		"qa_columns": ["主角原身（标记色）", "独立服装层", "换装合成"],
		"qa_rows": "从上到下：朝下四帧、朝上四帧、朝左四帧、朝右四帧",
		"composite_order": ["body", "bottom", "shoes", "top"],
		"compatibility": "沿用现行主角 96×128/116；美术标准旧条目 96×120/104 未在本任务改动"
	}
	ch = load(SLICER).new()
	var source := Image.load_from_file(ProjectSettings.globalize_path(job.source))
	if source == null or source.is_empty():
		problems.append("无法读取原图：" + str(job.source))
		_finish_job()
		return
	source.convert(Image.FORMAT_RGBA8)
	result["source_size"] = [source.get_width(), source.get_height()]
	ch._key(source)
	var cells := _job_cells(source)
	if not problems.is_empty():
		_finish_job()
		return
	var heights: Array[int] = []
	for rect in cells:
		heights.append(rect.size.y)
	heights.sort()
	var scale_factor := float(CHAR_BODY_H) / float(heights[8])
	result["scale"] = scale_factor
	if scale_factor > 1.0:
		problems.append("原图有效像素不足：需要放大至 %.4f 倍，停止入库。" % scale_factor)
		_finish_job()
		return
	var normalized := Image.create(384, 512, false, Image.FORMAT_RGBA8)
	for frame in 16:
		var metrics := _paste_checked(normalized, source.get_region(cells[frame]), scale_factor, frame)
		metrics["source_rect"] = [cells[frame].position.x, cells[frame].position.y, cells[frame].size.x, cells[frame].size.y]
		result.frames.append(metrics)
	if not problems.is_empty():
		_finish_job()
		return
	var hero_id := "protagonist_female" if job.hero == "female" else "protagonist"
	var base_raw: Image = ch._load(hero_id, str(job.motion))
	if base_raw == null or ch._cells(base_raw, 4, 4).size() != 16:
		problems.append("对应主角原图缺失或不能切出 16 帧。")
		_finish_job()
		return
	var base: Dictionary = _base(str(job.hero), str(job.motion))
	var slots: Array = BATCH_SLOTS[job.slot]
	var layer := _accessory(normalized, base) if job.slot == "accessory" else _garment(normalized, base, slots, str(job.item_id))
	result["marker_pixels_removed"] = _strip_markers(layer)
	for frame in 16:
		_inspect_frame(normalized, base, layer, frame)
	var qa := _all_frames_qa(base, layer, slots)
	var qa_path := str(job.report_prefix) + "_qa.png"
	if _save_image(qa, qa_path):
		result["qa"] = qa_path
	if problems.is_empty() and _save_image(layer, str(job.output)):
		result["output_written"] = true
	_finish_job()


func _validate_job() -> void:
	for key in ["item_id", "name", "hero", "motion", "slot", "source", "output", "report_prefix"]:
		if not job.get(key) is String or str(job.get(key, "")).is_empty():
			problems.append("任务缺少非空字符串字段：" + key)
	if int(job.get("schema_version", 0)) != 1:
		problems.append("schema_version 必须为 1。")
	if not str(job.get("hero", "")) in ["male", "female"]:
		problems.append("hero 只能为 male 或 female。")
	if not str(job.get("motion", "")) in ["walk", "run"]:
		problems.append("motion 只能为 walk 或 run。")
	if not BATCH_SLOTS.has(str(job.get("slot", ""))):
		problems.append("slot 只支持 top、bottom、full、shoes、accessory；帽子用 process_hats.py。")
	for spec in [["source", BATCH_RAW], ["output", BATCH_OUT], ["report_prefix", BATCH_REPORT]]:
		var path := str(job.get(spec[0], ""))
		if not path.begins_with(spec[1]) or path.simplify_path() != path or "\\" in path:
			problems.append("%s 必须是 %s 内的规范 res:// 路径。" % [spec[0], spec[1]])
	for key in ["source", "output"]:
		if not str(job.get(key, "")).ends_with(".png"):
			problems.append(key + " 必须以 .png 结尾。")


func _job_cells(source: Image) -> Array:
	var cells: Array = []
	if job.has("cell_rects"):
		if not job.cell_rects is Array or job.cell_rects.size() != 16:
			problems.append("cell_rects 必须包含按行排列的 16 个 [x,y,w,h]。")
			return cells
		for values in job.cell_rects:
			if not values is Array or values.size() != 4:
				problems.append("cell_rects 中存在非四元数组。")
				return []
			for value in values:
				if not (value is int or value is float) or float(value) != float(int(value)):
					problems.append("cell_rects 坐标必须为整数。")
					return []
			cells.append(Rect2i(int(values[0]), int(values[1]), int(values[2]), int(values[3])))
	else:
		cells = ch._cells(source, 4, 4)
	if cells.size() != 16:
		problems.append("必须切出 16 帧，实际 %d 帧；请修正原图或提供人工 cell_rects。" % cells.size())
		return cells
	var bounds := Rect2i(Vector2i.ZERO, source.get_size())
	for frame in cells.size():
		var rect: Rect2i = cells[frame]
		if rect.size.x <= 0 or rect.size.y <= 0 or not bounds.encloses(rect):
			problems.append("第 %d 帧切框为空或越过原图。" % frame)
			continue
		if source.get_region(rect).get_used_rect().size == Vector2i.ZERO:
			problems.append("第 %d 帧没有非透明像素。" % frame)
		for previous in frame:
			if rect.intersects(cells[previous]):
				problems.append("第 %d 帧和第 %d 帧切框重叠。" % [frame, previous])
	return cells


## 与上一批 _paste 相同的缩放和脚底位置，但逐像素核算裁切，不能默默裁掉帽檐或衣摆。
func _paste_checked(out: Image, piece: Image, k: float, frame: int) -> Dictionary:
	ch._shadow(piece)
	piece.resize(maxi(1, roundi(piece.get_width() * k)), maxi(1, roundi(piece.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var width := mini(piece.get_width(), CHAR_CELL.x)
	var height := mini(piece.get_height(), CHAR_CELL.y - 2)
	var inside := Rect2i((piece.get_width() - width) / 2, piece.get_height() - height, width, height)
	var visible := 0
	var lost := 0
	for y in piece.get_height():
		for x in piece.get_width():
			if piece.get_pixel(x, y).a >= VISIBLE_ALPHA:
				visible += 1
				if not inside.has_point(Vector2i(x, y)):
					lost += 1
	if visible == 0 or lost != 0:
		problems.append("第 %d 帧归一化有 %d 个可见像素、裁掉 %d 个像素，停止输出正式层。" % [frame, visible, lost])
	var at := Vector2i((frame % 4) * CHAR_CELL.x + (CHAR_CELL.x - width) / 2, (frame / 4) * CHAR_CELL.y + CHAR_CELL.y - height - 2)
	out.blend_rect(piece, inside, at)
	return {"frame": frame, "direction": DIRECTION_NAMES[frame / 4], "phase": frame % 4,
		"scaled_size": [piece.get_width(), piece.get_height()], "visible_pixels": visible, "clipped_pixels": lost}


## 成品服装用真实配色，不会有纯标记色；姿势稍有偏差时会把没换掉的标记色（红鞋、蓝裤、绿上衣）边角带进层里，这里去掉。
## 阈值只抓接近 #E00000、#0050FF、#00C040 的高饱和色，栗红、海蓝等真实配色不受影响。
func _strip_markers(layer: Image) -> int:
	var removed := 0
	for y in layer.get_height():
		for x in layer.get_width():
			var c := layer.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var red := c.r > 0.75 and c.g < 0.18 and c.b < 0.18
			var blue := c.b > 0.8 and c.r < 0.2 and c.g < 0.5
			var green := c.g > 0.6 and c.r < 0.2 and c.b < 0.45
			if red or blue or green:
				layer.set_pixel(x, y, Color.TRANSPARENT)
				removed += 1
	return removed


func _inspect_frame(normalized: Image, base: Dictionary, layer: Image, frame: int) -> void:
	var origin := Vector2i((frame % 4) * CHAR_CELL.x, (frame / 4) * CHAR_CELL.y)
	var neck := CHAR_CELL.y
	for y in CHAR_CELL.y:
		for x in CHAR_CELL.x:
			if base.cls[(origin.y + y) * 384 + origin.x + x] == 2:
				neck = mini(neck, y)
	var shift := _align(base.img, normalized, origin, neck)
	var common := 0
	var union := 0
	var pixels := 0
	var shift_lost := 0
	for y in CHAR_CELL.y:
		for x in CHAR_CELL.x:
			var p := origin + Vector2i(x, y)
			if layer.get_pixelv(p).a >= VISIBLE_ALPHA:
				pixels += 1
			var local_shifted := Vector2i(x, y) - shift
			if normalized.get_pixelv(p).a >= VISIBLE_ALPHA and not Rect2i(Vector2i.ZERO, CHAR_CELL).has_point(local_shifted):
				shift_lost += 1
			if y >= neck:
				continue
			var shifted := Vector2i(x, y) + shift
			var a: bool = base.img.get_pixelv(p).a > 0.5
			var b: bool = Rect2i(Vector2i.ZERO, CHAR_CELL).has_point(shifted) and normalized.get_pixelv(origin + shifted).a > 0.5
			if a or b:
				union += 1
			if a and b:
				common += 1
	result.frames[frame]["alignment_shift"] = [shift.x, shift.y]
	result.frames[frame]["head_alpha_iou"] = float(common) / maxi(1, union)
	result.frames[frame]["layer_pixels"] = pixels
	result.frames[frame]["alignment_clipped_pixels"] = shift_lost
	if pixels == 0 and job.slot != "accessory":
		problems.append("第 %d 帧服装层为空。" % frame)
	elif pixels == 0:
		result.frames[frame]["accessory_note"] = "本帧看不到配饰（被身体挡住或在背面），层为空"
	# 统计的是整帧人物（头发、脚尖也算）对齐后移出格子的像素；服装层只取格内像素。
	# 跑步帧贴近格边，少量（≤30）只记录、人工看 QA 图；更多则拒收。
	if shift_lost > 30:
		problems.append("第 %d 帧头部对齐后有 %d 个像素移出格子。" % [frame, shift_lost])
	elif shift_lost != 0:
		result.frames[frame]["alignment_clipped_note"] = "整帧人物有 %d 个像素对齐后移出格子（≤30，记录不拒收）" % shift_lost
	if absi(shift.x) == 4 or absi(shift.y) == 4:
		result.frames[frame]["alignment_note"] = "平移达到搜索边界，人工检查是否需要重画"


## 配饰：没有标记色可作种子。按头部对齐后，取“不是没换的标记色衣服、也和原身体（皮肤、头发）不一样”的像素，头部也算（发夹、发带）；
## 再去掉小碎块。重画的头发、脸的描边偏差由 _same_as_base 的 3×3 容差和去碎块挡掉，结果仍须逐帧人工看。
func _accessory(o: Image, b: Dictionary) -> Image:
	var w := o.get_width()
	ch.cell_size = CHAR_CELL
	var oc: PackedByteArray = ch._classes(o, true)[1]
	var bimg: Image = b.img
	var bc: PackedByteArray = b.cls
	var out := Image.create(o.get_width(), o.get_height(), false, Image.FORMAT_RGBA8)
	var cw := CHAR_CELL.x
	var chh := CHAR_CELL.y
	for f in 16:
		var origin := Vector2i((f % 4) * cw, (f / 4) * chh)
		var neck := chh
		for y in chh:
			for x in cw:
				if bc[(origin.y + y) * w + origin.x + x] == 2:
					neck = mini(neck, y)
		var shift := _align(bimg, o, origin, neck)
		var state := PackedByteArray()
		state.resize(cw * chh)
		for y in chh:
			for x in cw:
				var q := origin + Vector2i(x, y) + shift
				if q.x < origin.x or q.y < origin.y or q.x >= origin.x + cw or q.y >= origin.y + chh:
					continue
				var oq := o.get_pixelv(q)
				if oq.a < 0.5:
					continue
				var on := oc[q.y * w + q.x]
				if on >= 2 and on <= 4:
					continue
				if _same_as_base(bimg, bc, origin + Vector2i(x, y), oq):
					continue
				state[y * cw + x] = 1
		_drop_specks(state, cw, chh)
		for i in state.size():
			if state[i] == 1:
				var p := origin + Vector2i(i % cw, i / cw)
				out.set_pixelv(p, o.get_pixelv(p + shift))
	return out


func _all_frames_qa(base: Dictionary, layer: Image, slots: Array) -> Image:
	var gap := 8
	var qa := Image.create(CHAR_CELL.x * 3 + gap * 4, CHAR_CELL.y * 16 + gap * 17, false, Image.FORMAT_RGBA8)
	for y in qa.get_height():
		for x in qa.get_width():
			qa.set_pixel(x, y, Color(0.84, 0.85, 0.86) if (x / 8 + y / 8) % 2 == 0 else Color(0.96, 0.96, 0.96))
	var insert_at := 2 if slots.has(2) else (int(slots[0]) if not slots.is_empty() else 5)
	for frame in 16:
		var rect := Rect2i((frame % 4) * CHAR_CELL.x, (frame / 4) * CHAR_CELL.y, CHAR_CELL.x, CHAR_CELL.y)
		var garment := layer.get_region(rect)
		var worn := Image.create(CHAR_CELL.x, CHAR_CELL.y, false, Image.FORMAT_RGBA8)
		for number in [1, 3, 4, 2]:
			if slots.has(number):
				if number == insert_at:
					worn.blend_rect(garment, Rect2i(Vector2i.ZERO, CHAR_CELL), Vector2i.ZERO)
				continue
			var part := Image.create(CHAR_CELL.x, CHAR_CELL.y, false, Image.FORMAT_RGBA8)
			for y in CHAR_CELL.y:
				for x in CHAR_CELL.x:
					var p := rect.position + Vector2i(x, y)
					if base.cls[p.y * 384 + p.x] == number:
						part.set_pixel(x, y, base.img.get_pixelv(p))
			worn.blend_rect(part, Rect2i(Vector2i.ZERO, CHAR_CELL), Vector2i.ZERO)
		if slots.is_empty():
			worn.blend_rect(garment, Rect2i(Vector2i.ZERO, CHAR_CELL), Vector2i.ZERO)
		var images: Array = [base.img.get_region(rect), garment, worn]
		for column in 3:
			qa.blend_rect(images[column], Rect2i(Vector2i.ZERO, CHAR_CELL), Vector2i(gap + column * (CHAR_CELL.x + gap), gap + frame * (CHAR_CELL.y + gap)))
	return qa


func _save_image(img: Image, path: String) -> bool:
	var absolute := ProjectSettings.globalize_path(path)
	var error := DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())
	if error == OK:
		error = img.save_png(absolute)
	if error != OK:
		problems.append("保存图片失败（%s）：%s" % [error_string(error), path])
	return error == OK


func _finish_job() -> void:
	result["issues"] = problems
	result["processing_status"] = "processed_pending_visual_review" if problems.is_empty() and result.output_written else "rejected"
	var path := ProjectSettings.globalize_path(str(job.report_prefix) + "_processing.json")
	var error := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE) if error == OK else null
	if file == null:
		push_error("处理记录无法保存：" + path)
		problems.append("处理记录保存失败。")
	else:
		file.store_string(JSON.stringify(result, "\t"))
		file.close()
	for issue in problems:
		push_error(issue)
	print("服装处理：%s %s %s；%s" % [job.item_id, job.hero, job.motion, result.processing_status])
	if is_instance_valid(ch):
		ch.free()
	quit(0 if problems.is_empty() else 1)
