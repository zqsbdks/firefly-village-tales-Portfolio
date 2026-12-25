extends RefCounted
## 博物馆参观式展区（2026-11-16，设计 docs/gameplay/博物馆展区.md）：读展区表 config/museum_exhibits.json，
## 算每个展柜在地图上的格子、该摆哪些展品、已捐几件（铜牌亮几枚）、展品画多大。纯规则，不碰场景和存档；
## 存档照旧是会话的 museum = {编号: 捐的日子}，这里只读它。以后虫子馆、作物与花展区加进同一张表就能用。

const PATH := "res://config/museum_exhibits.json"
const TILE := 16.0

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var text := FileAccess.get_file_as_string(PATH)
		var parsed: Variant = JSON.parse_string(text)
		_data = parsed if parsed is Dictionary else {"halls": [], "kinds": {}, "themes": {}}
	return _data


static func halls() -> Array:
	return data().get("halls", [])


## 这张图上的全部展柜（每个带上 hall 展厅编号）。
static func cases_in(area: String) -> Array:
	var out: Array = []
	for hall in halls():
		if str(hall.get("area", "")) != area: continue
		for c in hall.get("cases", []):
			var row: Dictionary = c.duplicate()
			row["hall"] = str(hall.get("id", ""))
			out.append(row)
	return out


static func areas() -> Array:
	var out: Array = []
	for hall in halls():
		if not str(hall.area) in out: out.append(str(hall.area))
	return out


static func find_case(case_id: String) -> Dictionary:
	for hall in halls():
		for c in hall.get("cases", []):
			if str(c.id) == case_id:
				var row: Dictionary = c.duplicate()
				row["hall"] = str(hall.get("id", ""))
				row["area"] = str(hall.get("area", ""))
				return row
	return {}


## 展柜里全部展品的编号（按表里的顺序，铜牌也按这个顺序排）。
static func item_ids(case: Dictionary) -> Array:
	return case.get("items", []).map(func(it): return str(it[0]))


## 某件展品在哪个展柜（没有返回 ""）。
static func case_of(item_id: String) -> String:
	for hall in halls():
		for c in hall.get("cases", []):
			if item_id in item_ids(c): return str(c.id)
	return ""


## 已捐、该摆出来的展品：[[编号, 动法, 深度], …]。
static func shown(case: Dictionary, donated: Dictionary) -> Array:
	return case.get("items", []).filter(func(it): return donated.has(str(it[0])))


## 铜牌：每件一枚，已捐的 true。
static func plaques(case: Dictionary, donated: Dictionary) -> Array:
	return item_ids(case).map(func(id): return donated.has(id))


## 展柜点位名（展柜正前方一排中间，地图上的到达点，maps_interiors.py 的 _exhibits 放）。
static func point_name(case_id: String) -> String:
	return "exhibit_" + case_id


## 展柜在地图上占的格子矩形（世界单位）：由点位反推（点在展柜下面一排、宽的一半处），不用知道房间在哪。
static func world_rect(case: Dictionary, point: Vector2) -> Rect2:
	var w := int(case.cell[2])
	var h := int(case.cell[3])
	var fx := floori(point.x / TILE)
	var fy := floori(point.y / TILE)
	return Rect2(Vector2(fx - int(w / 2), fy - h) * TILE, Vector2(w, h) * TILE)


## 站在哪个展柜前能调查：人在展柜正前方那一排（左右都算），或离展柜下沿不到 reach。
static func case_near(area: String, points: Dictionary, at: Vector2, reach: float = 14.0) -> String:
	var best := ""
	var best_d := INF
	for c in cases_in(area):
		var p: Variant = points.get(point_name(str(c.id)))
		if not p is Vector2: continue
		var r := world_rect(c, p)
		var front := Rect2(r.position.x - 4.0, r.end.y - 4.0, r.size.x + 8.0, TILE + 4.0 + reach * 0.25)
		if not front.has_point(at): continue
		var d := absf(at.x - r.get_center().x)
		if d < best_d:
			best_d = d
			best = str(c.id)
	return best


## 水族馆的地图长边。体长按物种范围中值分档，分界和目标在同一张比例表。
const SCALE = preload("../config/outdoor_scale.json")
static func map_length(size_cm: Array) -> float:
	var cm := (float(size_cm[0]) + float(size_cm[1])) * 0.5 if size_cm.size() == 2 else 30.0
	var breaks: Array = SCALE.data.fish_cm_breaks
	var grade := 0 if cm < breaks[0] else (1 if cm < breaks[1] else 2)
	return 16.0 * float(SCALE.data.fish_lengths_tiles[grade])


## 特写里的长度（1280×720 画面的像素，暂定）。
static func closeup_length(size_cm: Array) -> float:
	var cm := (float(size_cm[0]) + float(size_cm[1])) * 0.5 if size_cm.size() == 2 else 30.0
	return clampf(70.0 + cm * 1.5, 80.0, 400.0)


## 特写世界的大小（2026-11-16 用户：按缸的实际大小画，鱼不随缸缩放）：高一屏 720，宽按缸占的格数，至少一屏宽
## （每格 170：墙缸 30 格约 4 屏、大缸 10 格约 1.3 屏、中缸小缸一屏）。表里展柜写了 closeup_width 就用它。
static func closeup_world(case: Dictionary) -> Vector2:
	if case.has("closeup_width"): return Vector2(float(case.closeup_width), 720.0)
	return Vector2(maxf(1280.0, float(case.cell[2]) * 170.0), 720.0)


static func kind(case: Dictionary) -> Dictionary:
	return data().get("kinds", {}).get(str(case.get("kind", "")), {})


static func theme(case: Dictionary) -> Dictionary:
	return data().get("themes", {}).get(str(case.get("theme", "")), {})


## 缸里能游的水面（缸图里的比例 [左, 上, 右, 下]）。
static func water_box(case: Dictionary) -> Array:
	var box: Variant = kind(case).get("water", [0.05, 0.22, 0.95, 0.82])
	var theme_box: Variant = theme(case).get("water_box")
	return theme_box if theme_box is Array else box
