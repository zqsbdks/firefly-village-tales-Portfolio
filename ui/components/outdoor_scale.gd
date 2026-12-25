extends RefCounted
## 世界物件按可见外框等比缩放。缓存纹理和帧的有效区域，换图后自然重算。
const TABLE = preload("res://config/outdoor_scale.json")
const TILE := 16.0
static var _bounds := {}

static func frame_tiles(key: String) -> Vector2:
	var cells: Array = TABLE.data[key + "_tiles"]
	return Vector2(cells[0], cells[1]) * TILE

static func bounds(tex: Texture2D, region := Rect2i()) -> Rect2i:
	if tex == null: return Rect2i()
	var frames: Dictionary = _bounds.get_or_add(tex, {})
	if not frames.has(region):
		var img := tex.get_image()
		if img.is_compressed(): img.decompress()
		frames[region] = img.get_used_rect() if not region.has_area() else img.get_region(region).get_used_rect()
	return frames[region]

static func fit(extent: Vector2, target: Vector2) -> float:
	if extent.x <= 0 or extent.y <= 0: return 1.0
	return minf(target.x / extent.x, target.y / extent.y)

## 严格宽高型号先按框贴边。若仅有轻微比例差，分摊两边误差，让两边都进入容差。
## 原图长宽比无法兼顾两边时仍完整装框，虫鱼的长边型号直接用 fit。
static func fit_model(extent: Vector2, target: Vector2) -> float:
	if extent.x <= 0 or extent.y <= 0: return 1.0
	var factors := target / extent
	var inside := minf(factors.x, factors.y)
	var outside := maxf(factors.x, factors.y)
	var tolerance := float(TABLE.data.tolerance)
	if inside / outside >= 1.0 - tolerance: return inside
	var balanced := 2.0 * inside * outside / (inside + outside)
	return balanced if balanced <= inside * (1.0 + tolerance) else inside

static func tree_scale(mature: Texture2D) -> float:
	var height := bounds(mature).size.y
	return TILE * float(TABLE.data.tree_height_tiles) / height if height > 0 else 0.25

## 返回去透明边后的等比可见尺寸；展柜使用原图的同一块区域绘制。
static func visible_size(src: Rect2i, target: Vector2) -> Vector2:
	return Vector2(src.size) * fit_model(Vector2(src.size),target)

static func texture_scale(tex: Texture2D, model: String) -> float:
	return fit_model(Vector2(bounds(tex).size), frame_tiles(model))

## 哪件装置按哪个型号画（物品表的键 → 型号，config/outdoor_scale.json 的 device_models，2026-11-23 从代码搬进表）；
## 储物箱、机器按编号前缀认。
static func device_model(key: String) -> String:
	for model in TABLE.data.get("device_models", {}):
		if key in TABLE.data.device_models[model]: return model
	if key.begins_with("equip_03_"): return "storage"
	if key.begins_with("machine_") or key.begins_with("equip_02_"): return "machine"
	return ""

static func festival_model(kind: String) -> String:
	for model in TABLE.data.festival_models:
		if kind in TABLE.data.festival_models[model]: return model
	return "festival_stand"

static func small_variant(visual: Dictionary) -> float:
	return variant_scale(visual, frame_tiles("small"), false)

static func variant_scale(visual: Dictionary, target: Vector2, rectangular := true) -> float:
	var tex: Texture2D = visual.get("texture")
	if tex == null: return 1.0
	var canvas: Vector2 = visual.canvas_px
	var region := Rect2i(Vector2i.ZERO, Vector2i(canvas))
	var extent := Vector2(bounds(tex, region).size) * Vector2(visual.display_size) / canvas
	return fit_model(extent,target) if rectangular else fit(extent,target)
