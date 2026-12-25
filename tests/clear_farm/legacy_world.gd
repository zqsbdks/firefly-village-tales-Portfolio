extends RefCounted
## 2026-11-03 用户要求地图上只留不可互动的东西：可砍的野树、可摇的树、抹蜜树、树洞、落叶堆、可搜的草丛、可翻的石块、水洼、
## 钓点标记、农场开局的障碍物和采集点都从地图上去掉了，但这些系统的规则还在。
## 测试在建会话、建场景之前调用 apply()，把删除前的点位临时放回（只在本测试进程里有效），继续检验这些规则和旧档兼容。
## 2026-11-05 农场和自己家以外的地图删了：那些地图上的采集点、石块、草丛（编号不变）挪到农场东南边的空地上，
## 那些地图的树不再放回去；要测树的规则用农场的树。

const World = preload("res://runtime/clear_world.gd")
const ClearMap = preload("res://runtime/clear_farm_map.gd")
const FIXTURE = "res://tests/fixtures/legacy_map_points_20261103.json"
## 删图前的采集点、石块、草丛、积水（2026-11-14 从 runtime/clear_farm_map.gd 的 LEGACY_* 挪来：旧存档已作废，只有测试还用）。
const FORAGE_SPOTS = {
	"forage_forest_1": ["forest", 180, 640, "seasonal"], "forage_forest_2": ["forest", 900, 640, "seasonal"],
	"forage_deep_forest_1": ["deep_forest", 400, 400, "seasonal"], "forage_deep_forest_2": ["deep_forest", 1700, 500, "seasonal"],
	"forage_deep_forest_3": ["deep_forest", 1000, 1300, "seasonal"],
	"forage_orchard_1": ["orchard", 300, 1000, "seasonal"], "forage_orchard_2": ["orchard", 1500, 300, "seasonal"],
	"forage_shrine_1": ["shrine", 250, 1000, "seasonal"], "forage_shrine_2": ["shrine", 1100, 1150, "seasonal"],
	"forage_lake_1": ["lake", 250, 1600, "seasonal"], "forage_lake_2": ["lake", 2100, 250, "seasonal"],
	"forage_valley_1": ["valley", 400, 400, "seasonal"], "forage_valley_2": ["valley", 1600, 1100, "seasonal"],
	"forage_valley_lingzhi": ["valley", 1800, 300, "lingzhi"],
}
const STONE_SPOTS = {"stone_forest_1": ["forest", 300, 300], "stone_forest_2": ["forest", 700, 250], "stone_forest_3": ["forest", 400, 740], "stone_forest_4": ["forest", 600, 600],
	"stone_deep_forest_1": ["deep_forest", 300, 300], "stone_deep_forest_2": ["deep_forest", 1100, 350], "stone_deep_forest_3": ["deep_forest", 800, 1000],
	"stone_deep_forest_4": ["deep_forest", 1300, 800], "stone_deep_forest_5": ["deep_forest", 1500, 300], "stone_deep_forest_6": ["deep_forest", 200, 1100]}
const BUSH_SPOTS = {"bush_farm_1": ["farm", 232, 344], "bush_farm_2": ["farm", 500, 320], "bush_farm_3": ["farm", 900, 300], "bush_farm_4": ["farm", 350, 700],
	"bush_forest_1": ["forest", 250, 250], "bush_forest_2": ["forest", 500, 320], "bush_forest_3": ["forest", 900, 300], "bush_forest_4": ["forest", 350, 700],
	"bush_deep_forest_1": ["deep_forest", 250, 250], "bush_deep_forest_2": ["deep_forest", 500, 320], "bush_deep_forest_3": ["deep_forest", 900, 300], "bush_deep_forest_4": ["deep_forest", 350, 700],
	"bush_residential_lane_1": ["residential_lane", 250, 298], "bush_residential_lane_2": ["residential_lane", 500, 320], "bush_residential_lane_3": ["residential_lane", 900, 300], "bush_residential_lane_4": ["residential_lane", 350, 700]}
const PUDDLE_SPOTS = {"puddle_1": [200, 504], "puddle_2": [408, 600], "puddle_3": [600, 456], "puddle_4": [808, 808], "puddle_5": [904, 872], "puddle_6": [696, 376], "puddle_7": [312, 600]}

static func apply() -> void:
	var doc = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	for area in doc.areas:
		if not World.AREAS.has(area): continue
		var layout: Dictionary = World.layout(area).duplicate(true)
		layout.points = doc.areas[area]
		World._layouts[area] = layout
	World._trees.clear()
	World._wood.clear()
	var keep := []
	for id in PUDDLE_SPOTS: keep.append(Vector2(PUDDLE_SPOTS[id][0], PUDDLE_SPOTS[id][1]))
	ClearMap.keep_clear = keep
	ClearMap.use_legacy_objects(true, true)
	var slots := _farm_slots(FORAGE_SPOTS.size() + STONE_SPOTS.size() + BUSH_SPOTS.size())
	ClearMap.FORAGE_SPOTS = _on_farm(FORAGE_SPOTS, slots)
	ClearMap.STONE_SPOTS = _on_farm(STONE_SPOTS, slots)
	ClearMap.BUSH_SPOTS = _on_farm(BUSH_SPOTS, slots)
	ClearMap.PUDDLE_SPOTS = PUDDLE_SPOTS.duplicate(true)
	ClearMap.reset_daily_cache()

## 地图已删的点挪到下一个空位（slots 用一个拿走一个）；农场上的点不动。
static func _on_farm(table: Dictionary, slots: Array) -> Dictionary:
	var out := {}
	for id in table:
		var row: Array = table[id].duplicate()
		if not World.AREAS.has(str(row[0])):
			var at: Vector2 = slots.pop_front()
			if row.size() == 4: row.append(row[0])  # 采集点记下原来在哪张图（按那张图挑东西）
			row[0] = World.FARM
			row[1] = int(at.x)
			row[2] = int(at.y)
		out[id] = row
	return out

## 农场东南边（x、y 都从 30 格起）能走、周围两格没有旧障碍物的格子中心，横竖各隔 3 格取（2026-11-06 正式农场上树多，挨着树按 E 会先去抹蜜）。
static func _farm_slots(count: int) -> Array:
	var clear := []
	var rest := []
	for y in range(30, ClearMap.HEIGHT - 4, 3):
		for x in range(30, ClearMap.WIDTH - 4, 3):
			var at := ClearMap.tile_center(Vector2i(x, y))
			if not (ClearMap.walkable(at) and ClearMap.walkable(at + Vector2(8, 0)) and ClearMap.walkable(at + Vector2(0, 14)) and ClearMap.water_kind_at(at) == "") or _near_other_point(at):
				continue
			(clear if _clear_around(Vector2i(x, y)) else rest).append(at)
	return (clear + rest).slice(0, count)


## 离捕虫点、水洼太近的不用：按 E 会先捉虫、捞水洼。
static func _near_other_point(at: Vector2) -> bool:
	for id in ClearMap.CAPTURE_SPOTS:
		if ClearMap.capture_area(id) == World.FARM and ClearMap.capture_spot(id).distance_to(at) < 64.0:
			return true
	for id in PUDDLE_SPOTS:
		if Vector2(PUDDLE_SPOTS[id][0], PUDDLE_SPOTS[id][1]).distance_to(at) < 64.0:
			return true
	return false


## 周围一格没有测试放回的旧障碍物（挨着树按 E 可能先去抹蜜）。
static func _clear_around(tile: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if ClearMap.legacy_obstacle_at(tile + Vector2i(dx, dy)) != "":
				return false
	return true
