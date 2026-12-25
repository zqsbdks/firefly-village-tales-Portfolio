extends RefCounted
## 每天随机刷新的点位（用户 2026-11-08：野菜、小石块、草丛、积水、捕虫点像星露谷的采集物那样，每天在空地上随机出现）。
## 点的编号不变（存档和配置里记的还是原来的编号），每天的位置按存档种子和日子在那张图的空地上重新挑：
## 同一天读档、换图回来位置不变；捡过、翻过的当天照旧不再出（各自的“今天用过”记录不变）。
## 空地：能走、不是水、四周一圈也能走（不贴墙、树、水边），离出口、门、到达点三格以外；不出在别人的田里（农场上没开垦的地可以）。
## 野菜、草丛、捕虫点只出在草地上，小石块、积水草地泥地都行；同一张图今天的点互相隔开两格以上。
const TileMaps = preload("res://runtime/tile_maps.gd")
const Defs = preload("res://tools/art/map_format/map_defs.gd")

## 落叶堆（2026-11-15）：没有野树的图上的落叶堆（ClearMap.LEAF_SPOTS），草地泥地都行；排在最后，不挪别的点。
const KINDS = {"capture": ["grass", "lush"], "forage": ["grass", "lush"], "bush": ["grass", "lush"], "stone": ["grass", "lush", "dirt"], "puddle": ["grass", "dirt"],
	"leaves": ["grass", "lush", "dirt"]}
## 先排的先挑格子，后排的避开先挑的。
const ORDER = ["capture", "forage", "bush", "stone", "puddle", "leaves"]

static var _base := {}     # 地图 -> PackedByteArray，1 = 这格能刷东西（不看地面种类）
static var _ground := {}   # "地图|种类" -> [Vector2i]
static var _layout := {}   # "种子|日子|地图" -> {"种类|编号": Vector2}


static func ground_index(id: String) -> int:
	for i in Defs.GROUND.size():
		if Defs.GROUND[i].id == id: return i
	return -1


static func clear_cache() -> void:
	_layout.clear()


## 一张图今天的全部点位：{"种类|编号": 位置}。groups：{种类: [编号…]}（编号按顺序排好）；avoid：{格子: true} 这些格不出（农场上的障碍物）。
static func layout(area: String, groups: Dictionary, seed_value: int, day: int, avoid: Dictionary = {}) -> Dictionary:
	var key := "%d|%d|%s|%d" % [seed_value, day, area, avoid.size()]
	if _layout.has(key): return _layout[key]
	if _layout.size() > 96: _layout.clear()
	var out := {}
	var taken := {}
	for kind in ORDER:
		var ids: Array = groups.get(kind, [])
		if ids.is_empty(): continue
		var cells := ground(area, kind)
		if cells.is_empty(): continue
		for id in ids:
			var start := int(("%d|%d|%s|%s" % [seed_value, day, kind, id]).sha256_text().substr(0, 8).hex_to_int())
			for k in 96:
				var c: Vector2i = cells[(start + k * 7919) % cells.size()]
				if _near(taken, c) or avoid.has(c): continue
				taken[c] = true
				out["%s|%s" % [kind, id]] = Vector2((c.x + 0.5) * Defs.TILE, (c.y + 0.5) * Defs.TILE)
				break
	_layout[key] = out
	return out


static func _near(taken: Dictionary, c: Vector2i) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if taken.has(c + Vector2i(dx, dy)): return true
	return false


## 这张图上这类点能出的格子（读一次记住）。
static func ground(area: String, kind: String) -> Array:
	var key := area + "|" + kind
	if _ground.has(key): return _ground[key]
	var out := []
	var f: Dictionary = TileMaps.facts(area)
	if f.is_empty() or not f.has("ground"):
		_ground[key] = out
		return out
	var size: Vector2i = f.size
	var mask := _open(area, f)
	var allowed := []
	for id in KINDS.get(kind, []): allowed.append(ground_index(id))
	for i in mask.size():
		if mask[i] == 1 and int(f.ground[i]) in allowed: out.append(Vector2i(i % size.x, i / size.x))
	_ground[key] = out
	return out


## 不看地面种类时这张图哪些格能刷东西。
static func _open(area: String, f: Dictionary) -> PackedByteArray:
	if _base.has(area): return _base[area]
	var size: Vector2i = f.size
	var mask := PackedByteArray()
	mask.resize(size.x * size.y)
	var away := PackedByteArray()
	away.resize(size.x * size.y)
	var marks := []
	for e in f.exits:
		for cell in e.cells: marks.append(cell)
	for p in f.points.values(): marks.append(Vector2i((p / Defs.TILE).floor()))
	for m in marks:
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var x: int = m.x + dx
				var y: int = m.y + dy
				if x >= 0 and y >= 0 and x < size.x and y < size.y: away[y * size.x + x] = 1
	for y in range(1, size.y - 1):
		for x in range(1, size.x - 1):
			var i := y * size.x + x
			# 农场大半都能耕，没开垦的地照样能出（开垦过的由会话跳过）；别的图上能耕的是村民的田，不出。
			if f.blocked[i] != 0 or f.water[i] != 0 or (f.till[i] != 0 and area != "farm") or away[i] == 1: continue
			if f.blocked[i - 1] != 0 or f.blocked[i + 1] != 0 or f.blocked[i - size.x] != 0 or f.blocked[i + size.x] != 0: continue
			if f.water[i - 1] != 0 or f.water[i + 1] != 0 or f.water[i - size.x] != 0 or f.water[i + size.x] != 0: continue
			mask[i] = 1
	_base[area] = mask
	return mask
