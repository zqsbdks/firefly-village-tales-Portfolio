extends RefCounted
## 每天补杂物（2026-11-13 用户确认、主管派野外做；规则照 docs/gameplay/物品重新设计.md 第 2 类“二、草”“三、石头”，数量、几率全是暂定）。
## 说明见 docs/gameplay/每天补杂物.md。
##
## 野外：每张图在“补杂物区”（地图会话在布局里标，见 zones）里每夜补杂草、高草、小石头、树枝；海边区补漂流木、贝壳、小石头，不补草。
## 农场：没开垦、没摆东西的空地上每夜零星补一点杂草和小石头，不长在耕地、建筑旁边；冬天不长草。
## 每张图有上限，补满就不再补。高草用镰刀割了留草茬，几天后原地长回。
## 存档（游戏域 debris）：{day: 补到哪天, spots: {"图|x|y": {kind, art, day}}, stubble: {"图|x|y": 割的那天}}，没有这个字段的旧档从空开始。
## 补的位置、种类按存档号、日子、图、第几件掷（advance），同一个存档同一天结果固定，读档、换图不重刷；会话每天第一条命令把补好的写进存档。
const World = preload("res://runtime/clear_world.gd")
const ClearMap = preload("res://runtime/clear_farm_map.gd")
const WorldObjects = preload("res://runtime/world_objects.gd")
const LAYOUT_DIR = "res://tools/art/map_grid/layouts/"
const SEASONS = ["spring", "summer", "autumn", "winter"]

## 种类和各区比例都在总表 config/world_objects.json（2026-11-14，runtime/world_objects.gd 读）：
## hand 用手捡（互动键，不用工具、不扣体力，直接进背包：漂流木、三种贝壳）；tools 能打它的工具，都是一下；drops [物品, 最少, 最多]；
## art 素材名（assets/clear_farm/standard_v1/catalog.json），按格子挑一张；草茬（stubble）只有高草有。都不挡路（免得把路、门口堵死）。
## art 是存档里记的底图名；画面（farm.gd 的 _debris_visual）再按季节、地方换成正式图（2026-11-13，art_work/debris_20261113/）。
static var KINDS: Dictionary = WorldObjects.debris_kinds()
## 各区补什么、各占几成（表里的 spawn；暂定）。洞里、火山砂砾地只补小石头。
static var MIX: Dictionary = WorldObjects.debris_mix()
const GRASS = ["weeds", "tallgrass"]  ## 冬天不长（暂定；冬天的草图也还没有）
const CELLS_PER_ITEM = 30  ## 野外每 30 格可补的地方最多 1 件（暂定）
const CAP_MIN = 3
const CAP_MAX = 24
const FARM_CAP = 30         ## 农场最多 30 件（暂定）
const FARM_PER_NIGHT = 2    ## 农场每夜最多补 2 件（暂定）
const PASTURE := "pasture_grass"
const PASTURE_START := Rect2i(68, 19, 6, 4)
const PASTURE_REGROW_DAYS := 3
const GRASS_SPREAD_PERCENT := 5
const NATURAL_GRASS_CAP_PERCENT := 10
static var STUBBLE_DAYS: int = WorldObjects.stubble_days()  ## 高草割了几天长回（暂定）
const CATCH_UP = 28         ## 好多天没补算（比如很久没进游戏）最多补算 28 天
## 野外补杂物区里这些格不补：名字里带这些字的（路、桥、门口、台阶、码头、水）。
const SKIP_NAMES = ["路", "桥", "门", "阶", "码头", "水", "海"]
const KEEP_AWAY := 24.0     ## 离出口、捕虫点、采集点至少这么远（世界单位）


static func season_of(day: int) -> String:
	return SEASONS[((maxi(day, 1) - 1) / 28) % 4]


static func key_of(area: String, cell: Vector2i) -> String:
	return "%s|%d|%d" % [area, cell.x, cell.y]


static func parse_key(key: String) -> Dictionary:
	var p := key.split("|")
	if p.size() != 3 or not p[1].is_valid_int() or not p[2].is_valid_int(): return {}
	return {"area": p[0], "cell": Vector2i(int(p[1]), int(p[2]))}


static func _hash(text: String) -> int:
	return text.sha256_text().substr(0, 8).hex_to_int()


static var _layouts := {}
static func _layout(area: String) -> Dictionary:
	if not _layouts.has(area):
		var path := LAYOUT_DIR + area + ".json"
		var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_layouts[area] = data if data is Dictionary else {}
	return _layouts[area]


## 这张图的补杂物区（地图会话在布局 json 顶层标 "debris_zones": [{"kind": "land"、"beach"、"cave" 或 "gravel", "rect": [x, y, 宽, 高]}]，格为单位）。
## 没标的图返回空，先不补。
static func zone_specs(area: String) -> Array:
	var raw = _layout(area).get("debris_zones", [])
	var out := []
	if not raw is Array: return out
	for z in raw:
		if not z is Dictionary or not str(z.get("kind", "")) in MIX and str(z.kind) != "farm" or not z.get("rect") is Array or z.rect.size() != 4: continue
		out.append({"kind": str(z.kind), "rect": Rect2i(int(z.rect[0]), int(z.rect[1]), int(z.rect[2]), int(z.rect[3]))})
	return out


static func _cell_name(area: String, cell: Vector2i) -> String:
	var data := _layout(area)
	var rows: Array = data.get("rows", [])
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= str(rows[cell.y]).length(): return ""
	var ch := str(rows[cell.y])[cell.x]
	return str(data.get("codes", {}).get(ch, {}).get("name", ch))


## 野外这一格能不能补：能走、不是路桥门口水边、离出口、捕虫点、采集点远一点。
static func _wild_cell_ok(area: String, cell: Vector2i, zone: String = "land") -> bool:
	var name := _cell_name(area, cell)
	if name == "": return false
	for w in SKIP_NAMES:
		# 洞里的地面在布局里就叫“土路”：洞里、砂砾区不按“路”字筛
		if w == "路" and zone in ["cave", "gravel"]: continue
		if name.contains(w): return false
	var at := Vector2(cell) * 16.0 + Vector2(8, 8)
	if not World.walkable(area, at): return false
	for id in World.EXITS:
		if str(World.EXITS[id].area) == area and World.exit_rect(id).grow(KEEP_AWAY).has_point(at): return false
	for id in ClearMap.CAPTURE_SPOTS:
		var c = ClearMap.CAPTURE_SPOTS[id]
		if str(c[0]) == area and at.distance_to(Vector2(float(c[1]), float(c[2]))) < KEEP_AWAY: return false
	for id in ClearMap.NEW_FORAGE_SPOTS:
		var f = ClearMap.NEW_FORAGE_SPOTS[id]
		if str(f[0]) == area and at.distance_to(Vector2(float(f[1]), float(f[2]))) < KEEP_AWAY: return false
	return true


## 每张图能补的格：{图: {"land": [格...], "beach": [格...]}}；农场是 "farm"。
static var _cells := {}
## 这一格属于哪种补杂物区（沙滩、洞里、砂砾地优先，其次野外、农场），不在任何区里是空字符串。画面按它给小石头挑图。
static var _zone_at := {}
static func zone_at(area: String, cell: Vector2i) -> String:
	if not _zone_at.has(area):
		var m := {}
		var groups := cells(area)
		for z in ["beach", "cave", "gravel", "land", "farm"]:
			for c in groups.get(z, []):
				if not m.has(c): m[c] = z
		_zone_at[area] = m
	return str(_zone_at[area].get(cell, ""))


static func cells(area: String) -> Dictionary:
	if _cells.has(area): return _cells[area]
	var out := {}
	if area == World.FARM:
		var list := []
		for y in range(2, 76):
			for x in range(2, 94):
				var t := Vector2i(x, y)
				if not ClearMap._cultivable(t) or ClearMap.reserved(t) or ClearMap._near_spot(t) or ClearMap.FREE_YARD.grow(1).has_point(t): continue
				list.append(t)
		if not list.is_empty(): out["farm"] = list
	else:
		for z in zone_specs(area):
			var seen := {}
			for c in out.get(z.kind, []): seen[c] = true
			for y in range(z.rect.position.y, z.rect.end.y):
				for x in range(z.rect.position.x, z.rect.end.x):
					var c := Vector2i(x, y)
					if seen.has(c) or not _wild_cell_ok(area, c, z.kind): continue
					seen[c] = true
					if not out.has(z.kind): out[z.kind] = []
					out[z.kind].append(c)
	_cells[area] = out
	return out


## 会补杂物的图：农场，加上布局里标了补杂物区的户外图。
static var _areas := []
static func areas() -> Array:
	if _areas.is_empty():
		_areas.append(World.FARM)
		for a in World.AREAS:
			if str(a) != World.FARM and not zone_specs(str(a)).is_empty(): _areas.append(str(a))
	return _areas


static func cap(area: String) -> int:
	if area == World.FARM: return FARM_CAP
	var n := 0
	for kind in cells(area): n += cells(area)[kind].size()
	return clampi(n / CELLS_PER_ITEM, CAP_MIN, CAP_MAX) if n > 0 else 0


static func per_night(area: String) -> int:
	return FARM_PER_NIGHT if area == World.FARM else maxi(1, cap(area) / 4)


static func _pick(mix: Array, roll: int, season: String) -> String:
	var rows := mix.filter(func(r): return season != "winter" or not str(r[0]) in GRASS)
	if rows.is_empty(): return ""
	var total := 0
	for r in rows: total += int(r[1])
	var v := roll % total
	for r in rows:
		v -= int(r[1])
		if v < 0: return str(r[0])
	return str(rows[-1][0])


static func art_for(kind: String, key: String) -> String:
	var list: Array = KINDS[kind].art
	return str(list[_hash(key + "|art") % list.size()])


static func _grass_record(kind: String, key: String, day: int) -> Dictionary:
	return {"kind": kind, "art": art_for(kind, key), "day": day}


static func _seed_pasture(st: Dictionary, day: int, blocked: Callable) -> void:
	st["pasture_stubble"] = {}
	for y in range(PASTURE_START.position.y, PASTURE_START.end.y):
		for x in range(PASTURE_START.position.x, PASTURE_START.end.x):
			var key := key_of(World.FARM, Vector2i(x, y))
			if not st.spots.has(key) and not st.stubble.has(key) and not blocked.call(key):
				st.spots[key] = _grass_record(PASTURE, key, day)


static func _spread_grass(st: Dictionary, day: int, seed: String, blocked: Callable, fixed_tallgrass: Array) -> void:
	var candidates := {}
	var sources := fixed_tallgrass.duplicate()
	var grown := 0
	for key in st.spots:
		var kind := str(st.spots[key].kind)
		if not str(key).begins_with("farm|"): continue
		if kind in GRASS: grown+=1
		if kind in ["tallgrass", PASTURE]:
			sources.append([parse_key(key).cell, kind])
	for source in sources:
		for direction in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var cell: Vector2i = source[0] + direction
			var kind: String = source[1]
			var key := key_of(World.FARM, cell)
			if st.spots.has(key) or st.stubble.has(key) or st.get("pasture_stubble", {}).has(key): continue
			if kind == PASTURE:
				if not PASTURE_START.has_point(cell) and not ClearMap.pen_rect().grow(ClearMap.REACH * 0.6).has_point(ClearMap.tile_center(cell)): continue
			elif candidates.has(key) or ClearMap.reserved(cell) or not ClearMap._cultivable(cell): continue
			candidates[key] = kind
	for key in candidates:
		var kind: String = candidates[key]
		if kind=="tallgrass" and grown>=cells(World.FARM).get("farm",[]).size()*NATURAL_GRASS_CAP_PERCENT/100: continue
		if _hash("%s|grass|%d|%s" % [seed, day, key]) % 100 >= GRASS_SPREAD_PERCENT or blocked.call(key): continue
		st.spots[key] = _grass_record(kind, key, day)
		if kind=="tallgrass": grown+=1


## Each UID gets one distinct bunch. Return the UIDs that actually found food.
static func graze(st: Dictionary, day: int, hungry: Array) -> Array:
	if season_of(day) == "winter": return []
	var fed := []
	var keys: Array = st.spots.keys()
	keys.sort()
	for key in keys:
		if fed.size() >= hungry.size(): break
		if str(st.spots[key].kind) != PASTURE: continue
		st.spots.erase(key)
		st.pasture_stubble[key] = day
		fed.append(hungry[fed.size()])
	return fed


## 刮大风那天在树旁补的树枝（2026-11-14 总表：风吹落的树枝不再用手捡，改成在树旁多补几根要斧头的树枝）：
## wind.call(day) 给这一天该补的 [键, ...]（不刮风是空数组），补的时候不看上限。


## 把补杂物推到 today：从存档记的那天往后每夜补一次。blocked(key) 为 true 的格（农场上已经开垦、摆了东西的）不补，已经在那的也收掉。
## wind（可省）给刮大风那天在树旁补的树枝的键（见上）。
static func advance(state: Variant, today: int, seed: String, blocked: Callable, wind: Callable = Callable(), fixed_tallgrass: Array = [], farm_grass: bool = false, pasture_ok: bool = true) -> Dictionary:
	var st := {"day": 0, "spots": {}, "stubble": {}}
	if state is Dictionary:
		st.day = int(state.get("day", 0))
		st.spots = state.get("spots", {}).duplicate(true)
		st.stubble = state.get("stubble", {}).duplicate(true)
		if state.has("pasture_stubble"): st["pasture_stubble"] = state.pasture_stubble.duplicate()
	var seed_pasture := farm_grass and pasture_ok and not st.has("pasture_stubble")
	if seed_pasture: st["pasture_stubble"]={}  # 新键要用字符串写入，点号写入是 StringName，账本判不合法
	if st.day >= today:
		if seed_pasture: _seed_pasture(st, today, blocked)
		return st
	for key in st.spots.keys():
		if blocked.call(str(key)): st.spots.erase(key)
	var start := maxi(int(st.day) + 1, today - CATCH_UP + 1)
	for day in range(start, today + 1):
		var season := season_of(day)
		if farm_grass and season != "winter":
			if day > 1: _spread_grass(st, day, seed, blocked, fixed_tallgrass)
			for key in st.get("pasture_stubble", {}).keys():
				if day - int(st.pasture_stubble[key]) < PASTURE_REGROW_DAYS: continue
				st.pasture_stubble.erase(key)
				if not st.spots.has(key) and not blocked.call(key): st.spots[key] = _grass_record(PASTURE, key, day)
		# 草茬长回高草（冬天不长，等开春）
		for key in st.stubble.keys():
			if day - int(st.stubble[key]) < STUBBLE_DAYS or season == "winter": continue
			st.stubble.erase(key)
			if not st.spots.has(key) and not blocked.call(str(key)): st.spots[key] = {"kind": "tallgrass", "art": art_for("tallgrass", str(key)), "day": day}
		for area in areas():
			var have := 0
			for key in st.spots:
				if str(key).begins_with(area + "|") and not (farm_grass and area == World.FARM and str(st.spots[key].kind) in [PASTURE, "tallgrass"]): have += 1
			var want := mini(per_night(area), cap(area) - have)
			if want <= 0: continue
			var groups: Dictionary = cells(area)
			var kinds := groups.keys()
			var made := 0
			for k in want * 6:
				if made >= want: break
				var roll := _hash("%s|debris|%d|%s|%d" % [seed, day, area, k])
				var zone: String = kinds[roll % kinds.size()]
				var list: Array = groups[zone]
				var cell: Vector2i = list[(roll / 7) % list.size()]
				var key := key_of(area, cell)
				if st.spots.has(key) or st.stubble.has(key) or st.get("pasture_stubble",{}).has(key) or blocked.call(key): continue
				var kind := _pick(MIX[zone], roll / 131, season)
				if kind == "": continue
				st.spots[key] = {"kind": kind, "art": art_for(kind, key), "day": day}
				made += 1
		if wind.is_valid():
			for key in wind.call(day):
				if st.spots.has(key) or st.stubble.has(key) or st.get("pasture_stubble",{}).has(key) or blocked.call(str(key)): continue
				st.spots[key] = {"kind": "twig", "art": art_for("twig", str(key)), "day": day}
	st.day = today
	if seed_pasture: _seed_pasture(st, today, blocked)
	return st


## 旧存档升级用：去掉总表里已经没有的种类、图名对不上的（2026-11-14 合并后贝壳分三种、小石头和树枝换了图名等），不报错。
static func clean(value: Variant) -> Variant:
	if not value is Dictionary or not value.get("spots") is Dictionary: return value
	var out: Dictionary = value.duplicate(true)
	for key in out.spots.keys():
		var rec = out.spots[key]
		if not rec is Dictionary or not KINDS.has(str(rec.get("kind", ""))): out.spots.erase(key)
		elif not str(rec.get("art", "")) in KINDS[str(rec.kind)].art: rec["art"] = art_for(str(rec.kind), str(key))
	return out


## 存档里的 debris 合不合规矩（读档核对）。
static func valid(value: Variant, today: int) -> bool:
	if not value is Dictionary: return false
	if not value.get("day") is int and not value.get("day") is float: return false
	if int(value.day) < 0 or int(value.day) > today: return false
	if not value.get("spots", {}) is Dictionary or not value.get("stubble", {}) is Dictionary: return false
	for key in value.get("spots", {}):
		var rec = value.spots[key]
		if parse_key(str(key)).is_empty() or not rec is Dictionary or not KINDS.has(str(rec.get("kind", ""))): return false
		if not str(rec.get("art", "")) in KINDS[str(rec.kind)].art: return false
		if int(rec.get("day", 0)) < 1 or int(rec.get("day", 0)) > today: return false
	for field in ["stubble", "pasture_stubble"]:
		var pending = value.get(field, {})
		if not pending is Dictionary: return false
		for key in pending:
			if parse_key(str(key)).is_empty() or int(pending[key]) < 1 or int(pending[key]) > today: return false
	return true
