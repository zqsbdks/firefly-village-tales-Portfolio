extends RefCounted
## 节日会场布置（2026-11-11 主管定排进出图；样子开发定·暂定）：节日当天从早上到散场，会场上摆出帐篷、摊位、长凳、牌子……
## 摆在哪、用哪种图：config/festival_decor.json（tools/data/build_festival_decor.py 从各场分布草图和 festival_decor_kinds.py 生成）。
## 画好的图：config/festival_decor_art.json（切图脚本 tools/art/festival_decor/cut_decor.py 写，{图种: 图路径}）。
## 有图才画、才挡路，没图的不画（不用色块占位）。只是摆设：不进存档、不改村民站位（站位本来就避开会挡路的布置）。
const PATH := "res://config/festival_decor.json"
const ART_PATH := "res://config/festival_decor_art.json"
const TILE := 16.0

static var _cfg := {}
static var _art := {}
static var _art_read := false


static func config() -> Dictionary:
	if _cfg.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_cfg = parsed if parsed is Dictionary and parsed.get("festivals") is Dictionary else {"kinds": {}, "festivals": {}}
	return _cfg


## 图种的资料：{name, size: [宽, 深], tall, ground（画在人脚下）, blocks（有图时挡路）}；没有为 {}。
static func kind(id: String) -> Dictionary:
	return config().kinds.get(id, {})


## 这场节日在这张图上的布置：[{kind, name, at: 脚底正中（世界单位）, rect: 占的格（世界单位）, ground, blocks}]。
static func pieces(festival_id: String, area: String) -> Array:
	var out := []
	for row in config().festivals.get(festival_id, []):
		if str(row.map) != area: continue
		var k := kind(str(row.kind))
		out.append({"kind": str(row.kind), "name": str(row.name), "at": Vector2(float(row.at[0]), float(row.at[1])) * TILE,
			"rect": Rect2(float(row.rect[0]) * TILE, float(row.rect[1]) * TILE, float(row.rect[2]) * TILE, float(row.rect[3]) * TILE),
			"ground": bool(k.get("ground", false)), "blocks": bool(k.get("blocks", false))})
	return out


## 这种图画好了没有：登记了、文件也在就给路径，没有为 ""。
static func texture(id: String) -> String:
	if not _art_read:
		_art_read = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ART_PATH)) if FileAccess.file_exists(ART_PATH) else null
		_art = parsed.get("art", {}) if parsed is Dictionary and parsed.get("art") is Dictionary else {}
	var path := str(_art.get(id, ""))
	return path if path != "" and ResourceLoader.exists(path) else ""
