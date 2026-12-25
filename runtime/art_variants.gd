extends RefCounted
## Presentation only: which picture a stable object uses for one usage/stage/season/direction/action.
## Never changes gameplay, collision authority, drops or saves. Missing art falls back step by step,
## finally to the registry's pixel blocks, so an object never disappears.
const ContentRegistry = preload("content_registry.gd")
## 2026-11-09 新物品（item:<key>）的图直接从新物品表和 assets/items/index.json 生成登记，不逐件写进 art_variants.json。
const ItemCatalog = preload("item_catalog.gd")
const DEFAULT_PATH = "res://config/art_variants.json"
const CATALOG_PATH = "res://assets/clear_farm/standard_v1/catalog.json"
const PIXELS_PER_UNIT = 4
const USAGES = ["map", "icon", "codex", "master", "raise", "battle", "showcase"]
## World usages derive their size from pixels ÷ 4; screen usages must register display_px.
const WORLD_USAGES = ["map", "showcase"]
const SCREEN_USAGES = ["icon", "codex", "master", "raise", "battle"]
const SEASONS = ["any", "spring", "summer", "autumn", "winter"]
const DIRECTIONS = ["any", "down", "up", "left", "right", "down_left", "down_right", "up_left", "up_right"]
## Ordered fallbacks. An icon is never a mechanically shrunk map picture; battle has its own top-down view.
const USAGE_FALLBACK = {"map": ["map"], "icon": ["icon"], "codex": ["codex", "map"], "raise": ["raise", "map"],
	"battle": ["battle"], "showcase": ["showcase", "icon", "map"]}
const MAP_TRAITS = ["interactive", "blocking", "occluding", "movable"]
var registry = ContentRegistry.new()
var _data: Dictionary = {"objects": {}}
var _catalog: Dictionary = {}
var _texture_cache: Dictionary = {}
var _visual_cache: Dictionary = {}
var _registry_revision := -1
var _registry_id := 0
var revision := 0

func load_default() -> Dictionary:
	var base = registry.load_default()
	if not base.ok: return base
	return load_file(DEFAULT_PATH)

func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {"ok": false, "errors": ["art_variants_file_missing"]}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary: return {"ok": false, "errors": ["art_variants_invalid_json"]}
	return load_data(parsed)

func load_data(data: Dictionary) -> Dictionary:
	if _catalog.is_empty(): _catalog = _read_catalog()
	var errors = validate(data, registry, _catalog)
	if not errors.is_empty(): return {"ok": false, "errors": errors}
	_data = data.duplicate(true)
	_texture_cache.clear()
	_visual_cache.clear()
	revision += 1
	return {"ok": true, "errors": [], "count": _data.objects.size()}

func _record(object_id: String) -> Dictionary:
	if _data.objects.has(object_id): return _data.objects[object_id]
	if object_id.begins_with("item:"): return ItemCatalog.art_record(object_id)
	return {}

func object_record(object_id: String) -> Dictionary:
	return _record(object_id).duplicate(true)

func map_traits(object_id: String) -> Dictionary:
	return _record(object_id).get("map_traits", {}).duplicate(true)

## query keys: usage, stage, season, direction, action. Returns the registry visual merged with variant data.
func visual(object_id: String, query: Dictionary = {}) -> Dictionary:
	return visual_cached(object_id, query).duplicate(true)

## 供表现层只读复用；调用者不得改写返回记录及其嵌套容器。
## 普通 visual() 仍给防御副本。重新载入基础登记或变体后，旧解析立即失效。
func visual_cached(object_id: String, query: Dictionary = {}) -> Dictionary:
	if _registry_id != registry.get_instance_id() or _registry_revision != registry.revision:
		_registry_id = registry.get_instance_id()
		_registry_revision = registry.revision
		_visual_cache.clear()
	var key := JSON.stringify([object_id, str(query.get("usage", "map")), str(query.get("stage", "default")),
		str(query.get("season", "any")), str(query.get("direction", "any")), str(query.get("action", "idle"))])
	if not _visual_cache.has(key):
		_visual_cache[key] = _resolve_visual(object_id, query)
	return _visual_cache[key]

func _resolve_visual(object_id: String, query: Dictionary) -> Dictionary:
	var usage = str(query.get("usage", "map"))
	var stage = str(query.get("stage", "default"))
	var base: Dictionary = registry.visual_for(object_id, stage) if object_id.begins_with("content:") else {}
	if base.is_empty():
		base = registry.visual_for("", stage)
	var stages = _stage_candidates(object_id, stage, base)
	var wanted = {"season": str(query.get("season", "any")), "direction": str(query.get("direction", "any")), "action": str(query.get("action", "idle"))}
	var rejected: Array = []
	for candidate_usage in USAGE_FALLBACK.get(usage, [usage]):
		var best: Dictionary = {}
		var best_score := 1 << 30
		for variant in _record(object_id).get("variants", []):
			if variant.usage != candidate_usage: continue
			var score = _match_score(variant, stages, wanted)
			if score < 0 or score >= best_score: continue
			if _variant_texture(variant) == null:
				rejected.append({"id": variant.id, "reason": "image_missing_or_size_mismatch"})
				continue
			best = variant
			best_score = score
		if best.is_empty(): continue
		var result = base.duplicate(true)
		var texture: Texture2D = _variant_texture(best)
		var canvas = _vec(best.canvas_px)
		result.merge({"found": true, "texture": texture, "use_placeholder": false, "usage": candidate_usage,
			"requested_usage": usage, "usage_fallback": candidate_usage != usage, "variant": best.duplicate(true),
			"relaxed": _relaxed(best, stages, wanted), "rejected": rejected, "canvas_px": canvas,
			"anchor_px": _vec(best.anchor_px), "display_size": display_size(best),
			"frame_count": int(best.get("animation", {}).get("frames", 1))}, true)
		return result
	base.merge({"usage": usage, "requested_usage": usage, "usage_fallback": false, "variant": {}, "relaxed": [],
		"rejected": rejected}, true)
	return base

## World usages: world units (pixels ÷ 4). Screen usages: registered UI pixels at 1280×720.
static func display_size(variant: Dictionary) -> Vector2:
	if variant.has("display_px"): return _vec(variant.display_px)
	return _vec(variant.canvas_px) / float(PIXELS_PER_UNIT)

## Source rectangle of the current frame inside a horizontal strip.
static func frame_rect(visual_data: Dictionary, time_sec: float) -> Rect2:
	var variant: Dictionary = visual_data.get("variant", {})
	var canvas: Vector2 = visual_data.get("canvas_px", Vector2.ZERO)
	var animation: Dictionary = variant.get("animation", {})
	if animation.is_empty(): return Rect2(Vector2.ZERO, canvas)
	var order: Array = animation.get("order", range(int(animation.frames)))
	var step = int(floor(maxf(time_sec, 0.0) * float(animation.fps)))
	step = step % order.size() if animation.loop else mini(step, order.size() - 1)
	return Rect2(Vector2(float(order[step]) * canvas.x, 0), canvas)

func _stage_candidates(object_id: String, stage: String, base: Dictionary) -> Array:
	var result: Array = [stage]
	var canonical = str(base.get("stage", stage))
	if object_id.begins_with("content:") and not base.get("stage_fallback", true) and not result.has(canonical): result.append(canonical)
	if not result.has("default"): result.append("default")
	return result

static func _match_score(variant: Dictionary, stages: Array, wanted: Dictionary) -> int:
	var stage_index = stages.find(str(variant.get("stage", "default")))
	if stage_index < 0: return -1
	var score = (8 if stage_index > 0 and str(variant.get("stage", "default")) == "default" else 0)
	var weights = {"action": 4, "season": 2, "direction": 1}
	var defaults = {"action": "idle", "season": "any", "direction": "any"}
	for key in weights:
		var value = str(variant.get(key, defaults[key]))
		if value == wanted[key]: continue
		if value != defaults[key]: return -1
		score += weights[key]
	return score

static func _relaxed(variant: Dictionary, stages: Array, wanted: Dictionary) -> Array:
	var result: Array = []
	if str(variant.get("stage", "default")) != stages[0] and str(variant.get("stage", "default")) == "default": result.append("stage")
	var defaults = {"action": "idle", "season": "any", "direction": "any"}
	for key in defaults:
		if str(variant.get(key, defaults[key])) != wanted[key]: result.append(key)
	return result

func _variant_texture(variant: Dictionary) -> Texture2D:
	var path = _variant_path(variant)
	var key = str(variant.id) + "|" + path
	if _texture_cache.has(key): return _texture_cache[key]
	var texture: Texture2D = null
	if not path.is_empty() and ContentRegistry._safe_asset_path(path) and ResourceLoader.exists(path, "Texture2D"):
		var loaded = ResourceLoader.load(path, "Texture2D")
		var frames = int(variant.get("animation", {}).get("frames", 1))
		var expected = _vec(variant.canvas_px) * Vector2(frames, 1)
		# A picture whose real size disagrees with its record is rejected, never stretched to fit.
		if loaded is Texture2D and loaded.get_size() == expected: texture = loaded
	_texture_cache[key] = texture
	return texture

## 这件东西这种用途（含回退用途）可能读到的图（2026-11-17：界面预热先在后台线程读这些图，主线程再挑，免得读盘卡一帧）。
func texture_paths(object_id: String, usage: String) -> Array:
	var out: Array = []
	var usages: Array = USAGE_FALLBACK.get(usage, [usage])
	for variant in _record(object_id).get("variants", []):
		if not variant.get("usage") in usages: continue
		var path := _variant_path(variant)
		if not path.is_empty() and not path in out: out.append(path)
	return out

func _variant_path(variant: Dictionary) -> String:
	if variant.has("catalog_asset"): return str(_catalog.get(variant.catalog_asset, {}).get("path", ""))
	return str(variant.get("path", ""))

static func _read_catalog() -> Dictionary:
	if not FileAccess.file_exists(CATALOG_PATH): return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	return parsed.get("assets", {}) if parsed is Dictionary else {}

static func _vec(value: Variant) -> Vector2:
	return Vector2(float(value[0]), float(value[1])) if value is Array and value.size() == 2 else Vector2.ZERO

static func _pair(value: Variant, allow_zero: bool = false) -> bool:
	if not value is Array or value.size() != 2: return false
	for n in value:
		if not (n is int or n is float) or not is_finite(float(n)) or float(n) < 0 or (not allow_zero and float(n) == 0): return false
	return true

static func validate(data: Dictionary, base_registry, catalog: Dictionary) -> Array:
	var errors: Array = []
	if data.get("schema_version") != 1 or data.get("purpose") != "art_variants_presentation_only" or data.get("pixels_per_unit") != PIXELS_PER_UNIT:
		errors.append("unsupported_art_variants_schema")
	if not data.get("objects") is Dictionary:
		errors.append("invalid_art_variant_objects")
		return errors
	for object_id in data.objects:
		var record = data.objects[object_id]
		if not record is Dictionary or not record.get("variants") is Array:
			errors.append("invalid_object_record:" + str(object_id))
			continue
		if str(object_id).begins_with("content:"):
			if base_registry.entry(object_id).is_empty(): errors.append("unknown_content_id:" + object_id)
		elif not str(object_id).begins_with("scenery:"):
			errors.append("invalid_object_id:" + str(object_id))
		if record.has("map_traits"):
			var traits = record.map_traits
			if not traits is Dictionary or traits.size() != MAP_TRAITS.size():
				errors.append("invalid_map_traits:" + object_id)
			else:
				for key in MAP_TRAITS:
					if not traits.get(key) is bool: errors.append("invalid_map_traits:" + object_id)
		var ids: Dictionary = {}
		var combos: Dictionary = {}
		for variant in record.variants:
			if not variant is Dictionary or not variant.get("id") is String or str(variant.get("id", "")).is_empty():
				errors.append("invalid_variant_id:" + object_id)
				continue
			var label = object_id + "#" + variant.id
			if ids.has(variant.id): errors.append("duplicate_variant_id:" + label)
			ids[variant.id] = true
			var usage = variant.get("usage")
			if not USAGES.has(usage):
				errors.append("invalid_usage:" + label)
				continue
			if not SEASONS.has(variant.get("season", "any")): errors.append("invalid_season:" + label)
			if not DIRECTIONS.has(variant.get("direction", "any")): errors.append("invalid_direction:" + label)
			for key in ["stage", "action"]:
				if variant.has(key) and (not variant[key] is String or variant[key].is_empty()): errors.append("invalid_" + key + ":" + label)
			var combo = "%s|%s|%s|%s|%s" % [usage, variant.get("stage", "default"), variant.get("season", "any"), variant.get("direction", "any"), variant.get("action", "idle")]
			if combos.has(combo): errors.append("duplicate_variant_combination:" + label)
			combos[combo] = true
			if variant.has("path") == variant.has("catalog_asset"): errors.append("variant_needs_one_source:" + label)
			elif variant.has("path") and (not variant.path is String or variant.path.is_empty() or not ContentRegistry._safe_asset_path(variant.path)): errors.append("unsafe_variant_path:" + label)
			elif variant.has("catalog_asset") and not catalog.has(str(variant.catalog_asset)): errors.append("unknown_catalog_asset:" + label)
			if not _pair(variant.get("canvas_px")): errors.append("invalid_canvas_px:" + label)
			if not _pair(variant.get("anchor_px"), true): errors.append("invalid_anchor_px:" + label)
			if not variant.get("version") is float and not variant.get("version") is int: errors.append("missing_version:" + label)
			if SCREEN_USAGES.has(usage) and not _pair(variant.get("display_px")): errors.append("screen_usage_needs_display_px:" + label)
			# One source of truth for world size: pixels ÷ 4, never a second hand-written size.
			if WORLD_USAGES.has(usage) and variant.has("display_px"): errors.append("world_usage_derives_size:" + label)
			if usage != "map":
				for key in ["collision", "sort_offset_px", "shadow"]:
					if variant.has(key): errors.append("map_only_field:" + key + ":" + label)
			if variant.has("collision") and (not variant.collision is Array or variant.collision.size() != 4): errors.append("invalid_collision:" + label)
			if variant.has("sort_offset_px") and not (variant.sort_offset_px is float or variant.sort_offset_px is int): errors.append("invalid_sort_offset:" + label)
			if variant.has("shadow") and (not variant.shadow is Dictionary or not _pair(variant.shadow.get("size"))): errors.append("invalid_shadow:" + label)
			if variant.has("points"):
				if not variant.points is Dictionary: errors.append("invalid_points:" + label)
				else:
					for point in variant.points.values():
						if not point is Array or point.size() != 2: errors.append("invalid_points:" + label)
			if variant.has("animation"):
				var a = variant.animation
				var frames = int(a.get("frames", 0)) if a is Dictionary and (a.get("frames") is int or a.get("frames") is float) else 0
				if frames < 1 or not (a.get("fps") is int or a.get("fps") is float) or float(a.get("fps", 0)) <= 0 or not a.get("loop") is bool:
					errors.append("invalid_animation:" + label)
				elif a.has("order"):
					if not a.order is Array or a.order.is_empty(): errors.append("invalid_animation_order:" + label)
					else:
						for n in a.order:
							if not (n is int or n is float) or int(n) < 0 or int(n) >= frames: errors.append("invalid_animation_order:" + label)
	return errors
