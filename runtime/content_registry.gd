extends RefCounted
## Presentation catalog only: no unlocks, balance, drops, farming or save mutations.
## IDs and asset keys are stable. All returned records are defensive copies.
const DEFAULT_PATH = "res://config/content_registry.json"
const IMAGE_EXTENSIONS = ["png", "webp", "jpg", "jpeg", "svg", "avif"]
var _data: Dictionary = {}
var _entries: Dictionary = {}
var _texture_cache: Dictionary = {}
var _name_ids: Dictionary = {}
var revision := 0

func load_default() -> Dictionary:
	return load_file(DEFAULT_PATH)

func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "errors": ["registry_file_missing"]}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {"ok": false, "errors": ["registry_invalid_json"]}
	return load_data(parsed)

func load_data(data: Dictionary) -> Dictionary:
	var errors = validate(data)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}
	# Atomic replacement. Failed reloads leave a previously valid catalog usable.
	_data = data.duplicate(true)
	_entries.clear()
	_texture_cache.clear()
	_name_ids.clear()
	for entry in _data.entries:
		_entries[entry.id] = entry
		if not _name_ids.has(entry.name): _name_ids[entry.name] = []
		_name_ids[entry.name].append(entry.id)
	revision += 1
	return {"ok": true, "errors": [], "count": _entries.size()}

func snapshot() -> Dictionary:
	return _data.duplicate(true)

func entry(content_id: String) -> Dictionary:
	return _entries.get(content_id, {}).duplicate(true)

func get_entry(content_id: String) -> Dictionary:
	return entry(content_id)

func find_by_name(canonical_name: String, category: String = "") -> Array:
	var result: Array = []
	for id in _name_ids.get(canonical_name, []):
		var item: Dictionary = _entries[id]
		if category.is_empty() or category == item.category:
			result.append(item.duplicate(true))
	return result

func list_entries(category: String = "", tag: String = "", playable_only: bool = false) -> Array:
	var result: Array = []
	for item in _entries.values():
		if not category.is_empty() and item.category != category: continue
		if not tag.is_empty() and not item.tags.has(tag): continue
		# Means explicitly runtime-bound, not currently unlocked or world-spawned.
		if playable_only and item.runtime_bindings.is_empty(): continue
		result.append(item.duplicate(true))
	return result

## 绘制热路径只取身份，避免复制来源与阶段记录；歧义仍不猜测。
func unique_id_by_name(canonical_name: String, category: String = "") -> String:
	var found := ""
	for id in _name_ids.get(canonical_name, []):
		if not category.is_empty() and category != _entries[id].category: continue
		if not found.is_empty(): return ""
		found = str(id)
	return found

func id_for_runtime(kind: String, runtime_id: String) -> String:
	return str(_data.get("runtime_bindings", {}).get(kind, {}).get(runtime_id, ""))

func for_runtime(kind: String, runtime_id: String) -> Dictionary:
	return entry(id_for_runtime(kind, runtime_id))

func visual_for_runtime(kind: String, runtime_id: String, stage: String = "default") -> Dictionary:
	return visual_for(id_for_runtime(kind, runtime_id), stage)

func visual_for(content_id: String, requested_stage: String = "default") -> Dictionary:
	var item = entry(content_id)
	if item.is_empty():
		return {"found": false, "name": "未登记内容", "asset_key": "fallback/unknown", "asset_path": "", "texture": null,
			"use_placeholder": true, "stage": "default", "stage_fallback": true,
			"placeholder": {"shape": "block", "style": "pixel_blocks", "canvas_size": [16,16], "pixel_size": [16,16],
				"anchor": "bottom_center", "color": "#9b8aab", "accent_color": "#cebadf", "scale": 1.0,
				"blocks": [{"rect": [4,4,8,8], "color": "#9b8aab"}]}}
	var p: Dictionary = item.placeholder
	var canonical_stage = str(p.get("stage_aliases", {}).get(requested_stage, requested_stage))
	var selected: Dictionary = p.stages[0]
	var matched := false
	for candidate in p.stages:
		if candidate.id == canonical_stage:
			selected = candidate
			matched = true
			break
	p.blocks = selected.blocks.duplicate(true)
	p.scale = selected.get("scale", 1.0)
	var path: String = selected.get("asset_path", "")
	if path.is_empty(): path = item.asset_path
	var texture = _texture_for(path)
	return {"found": true, "id": item.id, "name": item.name, "category": item.category,
		"asset_key": item.asset_key, "asset_path": path, "texture": texture,
		"use_placeholder": texture == null, "placeholder": p, "stage": selected.id,
		"stage_record": selected, "requested_stage": requested_stage, "stage_fallback": not matched}

func _texture_for(path: String) -> Texture2D:
	if path.is_empty() or not _safe_asset_path(path): return null
	if _texture_cache.has(path): return _texture_cache[path]
	var resource = ResourceLoader.load(path, "Texture2D") if ResourceLoader.exists(path, "Texture2D") else null
	_texture_cache[path] = resource if resource is Texture2D else null
	return _texture_cache[path]

static func _safe_asset_path(path: String) -> bool:
	if path.is_empty(): return true
	return path.begins_with("res://") and not path.contains("..") and not path.contains("\\") and IMAGE_EXTENSIONS.has(path.get_extension().to_lower())

static func _blocks_valid(blocks: Variant) -> bool:
	if not blocks is Array: return false
	for block in blocks:
		if not block is Dictionary or not block.get("rect") is Array or block.rect.size() != 4: return false
		for n in block.rect:
			if not (n is int or n is float) or not is_finite(float(n)): return false
		if block.rect[0] < 0 or block.rect[1] < 0 or block.rect[2] <= 0 or block.rect[3] <= 0: return false
		if block.rect[0] + block.rect[2] > 16 or block.rect[1] + block.rect[3] > 16: return false
		if not block.get("color") is String or not Color.html_is_valid(block.color): return false
	return true

static func validate(data: Dictionary) -> Array:
	var errors: Array = []
	if data.get("schema_version") != 1 or data.get("purpose") != "presentation_registry_not_gameplay_rules":
		errors.append("unsupported_registry_schema")
	if not data.get("entries") is Array or not data.get("runtime_bindings") is Dictionary:
		errors.append("invalid_registry_collections")
		return errors
	var ids: Dictionary = {}
	var asset_keys: Dictionary = {}
	var canonical_keys: Dictionary = {}
	for value in data.entries:
		if not value is Dictionary:
			errors.append("entry_not_dictionary")
			continue
		var item: Dictionary = value
		var required := ["id", "name", "original_name", "category", "asset_key", "asset_path"]
		var invalid := false
		for field in required:
			if not item.get(field) is String or (field != "asset_path" and item[field].is_empty()): invalid = true
		if invalid:
			errors.append("invalid_entry_identity")
			continue
		var id: String = item.id
		if ids.has(id): errors.append("duplicate_content_id:" + id)
		if asset_keys.has(item.asset_key): errors.append("duplicate_asset_key:" + item.asset_key)
		var name_key: String = item.category + "\u001f" + item.name
		if canonical_keys.has(name_key): errors.append("duplicate_canonical_name:" + name_key)
		ids[id] = item
		asset_keys[item.asset_key] = true
		canonical_keys[name_key] = true
		var expected_id: String = "content:" + item.category + ":" + (item.category + "\u001f" + item.original_name).sha256_text().substr(0, 20)
		if id != expected_id or item.name != item.original_name: errors.append("invalid_canonical_identity:" + id)
		if item.asset_key != id.replace(":", "/"): errors.append("invalid_stable_asset_key:" + id)
		if not _safe_asset_path(item.asset_path): errors.append("unsafe_asset_path:" + id)
		if not item.get("tags") is Array or not item.get("runtime_bindings") is Array or not item.get("omissions") is Array:
			errors.append("invalid_entry_metadata:" + id)
		if not item.get("source_records") is Array or item.source_records.is_empty():
			errors.append("missing_source_records:" + id)
		else:
			for evidence in item.source_records:
				if not evidence is Dictionary or not evidence.get("source") is Dictionary:
					errors.append("invalid_source_record:" + id)
					continue
				var source: Dictionary = evidence.source
				var raw: String = str(source.get("raw_row", source.get("raw_text", "")))
				if not source.get("relative_file") is String or str(source.get("relative_file", "")).is_empty() or not (source.get("line") is float or source.get("line") is int) or source.get("line", 0) < 1 or not raw.contains(item.original_name):
					errors.append("invalid_source_provenance:" + id)
		if not item.get("placeholder") is Dictionary:
			errors.append("missing_placeholder:" + id)
			continue
		var p: Dictionary = item.placeholder
		if not p.get("canvas_size") is Array or p.canvas_size.size() != 2 or p.canvas_size[0] != 16 or p.canvas_size[1] != 16 or p.get("anchor") != "bottom_center" or not _blocks_valid(p.get("blocks")):
			errors.append("invalid_placeholder_geometry:" + id)
		if not p.get("stages") is Array or p.stages.is_empty():
			errors.append("missing_stages:" + id)
			continue
		var stages: Dictionary = {}
		for stage in p.stages:
			if not stage is Dictionary or not stage.get("id") is String or stage.get("id", "").is_empty():
				errors.append("invalid_stage:" + id)
				continue
			if stages.has(stage.id): errors.append("duplicate_stage:" + id)
			stages[stage.id] = true
			if not _blocks_valid(stage.get("blocks")) or not stage.has("duration_days") or stage.get("duration_days") != null:
				errors.append("invalid_stage_data:" + id)
			if not (stage.get("scale") is int or stage.get("scale") is float) or not is_finite(float(stage.get("scale", 0))) or stage.get("scale", 0) <= 0:
				errors.append("invalid_stage_scale:" + id)
			if not stage.get("asset_path") is String or not _safe_asset_path(str(stage.get("asset_path", ""))):
				errors.append("unsafe_stage_asset_path:" + id)
		if not stages.has("default"): errors.append("missing_default_stage:" + id)
		if not p.get("stage_aliases") is Dictionary:
			errors.append("invalid_stage_aliases:" + id)
		else:
			for target in p.stage_aliases.values():
				if not stages.has(target): errors.append("missing_stage_alias_target:" + id)
	for kind in data.runtime_bindings:
		var bindings = data.runtime_bindings[kind]
		if not bindings is Dictionary:
			errors.append("invalid_runtime_kind")
			continue
		for runtime_id in bindings:
			var target = bindings[runtime_id]
			if not target is String or not ids.has(target):
				errors.append("dangling_runtime_binding:" + str(runtime_id))
			elif not ids[target].get("runtime_bindings", []).has({"kind": kind, "id": runtime_id}):
				errors.append("asymmetric_runtime_binding:" + str(runtime_id))
	return errors
