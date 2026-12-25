extends RefCounted
## 逐句润色稿；只替换完整原句，不参与剧情条件、选项或存档计算。
## 开发定（用户 2026-11-09 授权）。原句同时留在数据中，便于核对事实与追溯。
const PATH := "res://data/dialogue_polish/story_text.json"
static var _texts: Dictionary = {}
static var _loaded := false


static func text(source: String) -> String:
	if not _loaded:
		_loaded = true
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			for row in parsed.get("entries", []):
				_texts[str(row.source)] = str(row.text)
	return str(_texts.get(source, source))
