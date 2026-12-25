extends RefCounted
## 村民卧室的门（2026-11-16，用户：“NPC 每个人的房间都要有门，好感度到了才能进去”；照星露谷，开发定·暂定）。
## 资料 config/bedroom_doors.json（tools/data/build_bedroom_doors.py 从室内布局生成）：每扇门占哪几格、门朝哪、房间住的是谁。
## 门洞那几格在地图上照旧能走（挡路表、存档指纹、村民寻路都不变），锁不锁只在这里按好感算：
## 主角：任一住户好感到 rules.hearts 心（或和住户结了婚）能进，不够时走不进门那几格；村民：住户本人和同一户的家人不受限，
## 别家的村民日程本来不进别人卧室（测试 clear_farm_bedroom_doors 核对）。夜里村民睡着也照样能进（星露谷就是这样）。
const PATH := "res://config/bedroom_doors.json"
const DECOR_PATH := "res://config/bedroom_door_decor.json"
const TILE := 16.0
static var _cfg := {}
static var _decor_cfg := {}
static var _cells := {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary: _cfg = parsed
	return _cfg


## 卧室门挂饰配置（config/bedroom_door_decor.json）："图|房间代号" → {id, texture, mount, name}。
static func decor_config() -> Dictionary:
	if _decor_cfg.is_empty() and FileAccess.file_exists(DECOR_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DECOR_PATH))
		if parsed is Dictionary: _decor_cfg = parsed
	return _decor_cfg


static func door_key(area: String, door: Dictionary) -> String:
	return "%s|%s" % [area, str(door.get("key", ""))]


## 这扇卧室门的挂饰配置；没有配置或非卧室门时返回空字典。
static func door_decor(area: String, door: Dictionary) -> Dictionary:
	var item: Variant = decor_config().get("doors", {}).get(door_key(area, door), {})
	return item if item is Dictionary else {}


## 这张图的卧室门 [{cells, face, room, key, from, owners, households}]。
static func doors(area: String) -> Array:
	return config().get("doors", {}).get(area, [])


## 卧室以外的房门（2026-11-17 浴室、洗手间；2026-11-19 补齐书房、储藏、工作间等，docs/art/室内房门_20261119.md）：只有画面和开关，谁都能进，不进 door_at 的拦人判断。
static func free_doors(area: String) -> Array:
	return config().get("free", {}).get(area, [])


## 整张楼层都是卧室时的登记：{room, owners, households}；普通楼层返回空字典。
static func stair_room(area: String) -> Dictionary:
	return config().get("maps", {}).get(area, {})


## 这扇门要几颗心（special 按“图|房间代号”单独改，没写照 rules.hearts）。
static func hearts_needed(area: String, door: Dictionary) -> int:
	var sp: Dictionary = config().get("special", {}).get("%s|%s" % [area, str(door.get("key", ""))], {})
	return int(sp.get("hearts", config().get("rules", {}).get("hearts", 2)))


## 站在 pos 是不是在某扇卧室门那几格上：是就给那扇门，不是为空。
static func door_at(area: String, pos: Vector2) -> Dictionary:
	if not _cells.has(area):
		var m := {}
		for d in doors(area):
			for c in d.cells: m[Vector2i(int(c[0]), int(c[1]))] = d
		_cells[area] = m
	var cells: Dictionary = _cells[area]
	if cells.is_empty() or not pos.is_finite(): return {}
	return cells.get(Vector2i((pos / TILE).floor()), {})


## 人已经在这间卧室里或门洞上（剧情、读档、好感掉了）：往外走不拦，免得关在屋里。
static func inside(door: Dictionary, pos: Vector2) -> bool:
	if not pos.is_finite(): return false
	var c := Vector2i((pos / TILE).floor())
	for cell in door.get("cells", []):
		if c == Vector2i(int(cell[0]), int(cell[1])): return true
	var r: Array = door.get("rect", [])
	return r.size() == 4 and Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])).has_point(c)


## 主角能不能进：status(id) 给好感核心的 status（{stars, npc:{relationship}}）。door 也可以是 stair_room 那种只有 owners 的。
static func player_allowed(area: String, door: Dictionary, status: Callable) -> bool:
	var need := hearts_needed(area, door)
	var married_ok := bool(config().get("rules", {}).get("married_ok", true))
	for id in door.get("owners", []):
		var st: Dictionary = status.call(str(id))
		if int(st.get("stars", 0)) >= need: return true
		if married_ok and str(st.get("npc", {}).get("relationship", "")) == "married": return true
	return false


## 村民能不能进：住户本人、同一户的家人不受限。
static func villager_allowed(door: Dictionary, villager_id: String, household: String) -> bool:
	return villager_id in door.get("owners", []) or household in door.get("households", [])


## 提示里说“谁的房间”：一人写名字，两人写“甲和乙”。name_of(id) 给名字。
static func owner_text(door: Dictionary, name_of: Callable) -> String:
	return "和".join(door.get("owners", []).map(func(id): return str(name_of.call(str(id)))))


## 门的画面框（世界坐标）：front 门在门洞最下面两格墙面那里、站在下面房间的后墙线上；side 门是竖墙上那一格。
static func door_rect(door: Dictionary) -> Rect2:
	var c0: Array = door.cells[0]
	var c1: Array = door.cells[door.cells.size() - 1]
	var top := Vector2(float(c0[0]), float(c0[1])) * TILE
	var bottom := (Vector2(float(c1[0]), float(c1[1])) + Vector2.ONE) * TILE
	return Rect2(top, bottom - top)
