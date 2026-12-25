extends RefCounted
## 自己家各级的格局（2026-11-09，用户确认第一阶段草图：art_work/upgrade_interiors_20261109/README.md）。
## 数据 config/home_layouts.json 由 tools/art/map_grid/maps_upgrade_rooms.py 生成：0 级 20×14 一间；1 级东边加厨房 30×14；
## 2 级后面加一排后屋（主卧、配偶房、脱衣间、浴室）30×24，前屋往下挪 10 格；3 级再加楼梯和二楼（区域 home_2f，28×14）。
## 每格一个字：# 墙；. 地面（能摆家具）；, 地面（不能摆：门洞、门前、楼梯前，留着走路）；K 灶台（固定，挡路）；F 固定装修件（水槽、浴桶、洗手台等，固定，挡路）；S 楼梯；D 门。
## 用户 2026-11-09 定：只有灶台和墙不能动，床、书架、储物箱、制作台都是玩家能挪的家具（defaults 是默认位置，新档、旧档照这里放）。

const PATH := "res://config/home_layouts.json"
const UPSTAIRS := "home_2f"
const TILE := 16
static var _data := {}


static func data(level: int, area: String = "home") -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {}
	if area == UPSTAIRS:
		return _data.get("2f", {}) if level >= 3 else {}
	return _data.get(str(clampi(level, 0, 3)), {})


static func size(level: int, area: String = "home") -> Vector2i:
	var s: Array = data(level, area).get("size", [0, 0])
	return Vector2i(int(s[0]), int(s[1]))


## 一格是什么（见文件开头）；图外、没有这层为 "#"。
static func cell(level: int, area: String, c: Vector2i) -> String:
	var rows: Array = data(level, area).get("rows", [])
	if c.y < 0 or c.y >= rows.size() or c.x < 0 or c.x >= str(rows[c.y]).length(): return "#"
	return str(rows[c.y])[c.x]


static func floor_kind(level: int, area: String, c: Vector2i) -> String:
	var rows: Array = data(level, area).get("floors", [])
	if c.y < 0 or c.y >= rows.size() or c.x < 0 or c.x >= str(rows[c.y]).length(): return " "
	return str(rows[c.y])[c.x]


static func walkable(level: int, area: String, pos: Vector2) -> bool:
	if not pos.is_finite(): return false
	return cell(level, area, Vector2i((pos / TILE).floor())) in [".", ",", "D", "S"]


## 这块格子（左上角 + 占地）能不能摆家具：每格都是“.”。
static func placeable(level: int, area: String, spot: Rect2i) -> bool:
	if spot.size.x < 1 or spot.size.y < 1: return false
	for y in range(spot.position.y, spot.end.y):
		for x in range(spot.position.x, spot.end.x):
			if cell(level, area, Vector2i(x, y)) != ".": return false
	return true


static func _rect(value: Variant) -> Rect2:
	if not value is Array or value.size() != 4: return Rect2()
	return Rect2(float(value[0]) * TILE, float(value[1]) * TILE, float(value[2]) * TILE, float(value[3]) * TILE)


## 出门回农场的门（世界单位）。
static func door_rect(level: int) -> Rect2:
	return _rect(data(level).get("door"))


## 这层的楼梯（世界单位）；没有楼梯（3 级以前）为空。
static func stairs_rect(level: int, area: String = "home") -> Rect2:
	return _rect(data(level, area).get("stairs"))


## 从农场进门站的地方。
static func arrive(level: int) -> Vector2:
	var a: Array = data(level).get("arrive", [160, 190])
	return Vector2(float(a[0]), float(a[1]))


## 从楼梯上来、下来站的地方（这层的楼梯口）。
static func stairs_arrive(level: int, area: String) -> Vector2:
	var a: Variant = data(level, area).get("stairs_arrive")
	return Vector2(float(a[0]), float(a[1])) if a is Array else Vector2.ZERO


## 墙上的电视（世界单位，2 级起挂在起居室北边的隔墙上）。
static func tv(level: int) -> Rect2:
	var a: Array = data(level).get("tv", [216, 8, 32, 20])
	return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))


## 离电视多远能看天气预报（像素，离电视下沿正中）。
const TV_REACH := 30.0
static func tv_spot(level: int) -> Vector2:
	var r := tv(level)
	return r.get_center() + Vector2(0, r.size.y)


## 站在哪几格够得着电视（2026-11-12 主管定“电视前不能堵死”）：能走的格、格子正中在电视下沿以下（电视正面，
## 不算隔墙的门洞和墙背面）、离电视下沿正中不超过 TV_REACH。各级都是电视下面两排各 3 格。
static func tv_cells(level: int) -> Array:
	var out: Array = []
	var spot := tv_spot(level)
	var bottom := tv(level).end.y
	var from := Vector2i(((spot - Vector2(TV_REACH, TV_REACH)) / TILE).floor())
	var to := Vector2i(((spot + Vector2(TV_REACH, TV_REACH)) / TILE).floor())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var c := Vector2i(x, y)
			var mid := (Vector2(c) + Vector2(0.5, 0.5)) * TILE
			if cell(level, "home", c) in [".", ","] and mid.y >= bottom and mid.distance_to(spot) <= TV_REACH: out.append(c)
	return out


## 灶台（料理台、烤箱、甜品台）：[{rect: Rect2i 格子, name}]。
static func stoves(level: int, area: String = "home") -> Array:
	var out: Array = []
	for s in data(level, area).get("stoves", []):
		out.append({"rect": Rect2i(int(s.rect[0]), int(s.rect[1]), int(s.rect[2]), int(s.rect[3])), "name": str(s.name)})
	return out


## 房间之间的自动开关门（2026-11-23 主角家新做法）：[{key, cells, face, style, wall, gap_height?}]，均为 free 门不拦人。
static func doors(level: int, area: String = "home") -> Array:
	var out: Array = []
	for d in data(level, area).get("doors", []):
		if d is Dictionary: out.append(d)
	return out


## 固定装修件（水槽、浴桶、木制洗手台、祭坛等）：[{rect: Rect2i 格子, art, name}]。
static func fixtures(level: int, area: String = "home") -> Array:
	var out: Array = []
	for f in data(level, area).get("fixtures", []):
		if f is Dictionary:
			out.append({"rect": Rect2i(int(f.rect[0]), int(f.rect[1]), int(f.rect[2]), int(f.rect[3])), "art": str(f.get("art", "")), "name": str(f.get("name", ""))})
	return out


## 爷爷奶奶的祭坛分件对位配置（来自 config/home_layouts.json 的 altar_parts）。
const ALTAR_ART := "iv/butsudan_grandparents"
static func altar_parts() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {}
	var p: Variant = _data.get("altar_parts", {})
	return p if p is Dictionary else {}


## 爷爷奶奶的祭坛所在格子矩形；没有则返回空矩形。
static func altar_rect(level: int, area: String = "home") -> Rect2i:
	for f in fixtures(level, area):
		if str(f.get("art", "")) == ALTAR_ART:
			return f.rect
	return Rect2i()


## 站在祭坛旁边没有：离祭坛边不超过 16 像素（正前方一整格内）返回边距离，否则 INF。
const ALTAR_REACH := 16.0
static func altar_distance(level: int, area: String, pos: Vector2) -> float:
	var r := altar_rect(level, area)
	if r.size == Vector2i.ZERO or not pos.is_finite(): return INF
	var d := piece_distance(r, pos)
	return d if d <= ALTAR_REACH else INF


## 升到这一级时，原来摆的家具整体挪多少格（2 级：前屋往下 10 格）。
static func shift(level: int) -> Vector2i:
	var a: Array = data(level).get("shift", [0, 0])
	return Vector2i(int(a[0]), int(a[1]))


## 这一级的默认家具：{"x,y": 编号}。
static func defaults(level: int) -> Dictionary:
	var out := {}
	for e in data(level).get("defaults", []):
		out["%d,%d" % [int(e[1]), int(e[2])]] = str(e[0])
	return out


## 把一屋家具放进这一级的格局：摆得下的原地不动；压到墙、灶台、门口或和同一层的别的重叠的，就近找一块空地挪过去；
## 整屋都找不到地方的放进 left（调用的人还给背包）。sizes：编号 → [宽, 深]；kinds：编号 → 摆法（见 fits，没给的算 block）。
## 先摆落地的，再摆地毯、挂墙的、桌上小件；同一层按键排序，同样的输入结果一样。
## extra：最后再补的家具（旧档补默认家具用），先摆 home 里原有的，再按 extra 的位置就近塞进剩下的空地。
static func fit(level: int, area: String, home: Dictionary, sizes: Dictionary, extra: Dictionary = {}, kinds: Dictionary = {}) -> Dictionary:
	var kept := {}
	var pieces: Array = []
	var left: Array = []
	var waiting: Array = []
	var rank := func(key: Variant, item: String) -> int:
		return LAYER_RANK.get(layer_of(_kind_of(kinds, item)), 0) * 1000000 + _key_cell(key).y * 1000 + _key_cell(key).x
	var keys: Array = home.keys()
	keys.sort_custom(func(a, b): return rank.call(a, str(home[a])) < rank.call(b, str(home[b])))
	for key in keys:
		var item := str(home[key])
		var spot := Rect2i(_key_cell(key), _size_of(sizes, item))
		var kind := _kind_of(kinds, item)
		if fits(level, area, spot, kind, pieces) == "":
			kept[key] = item
			pieces.append({"rect": spot, "kind": kind})
		else:
			waiting.append([key, item])
	var extra_keys: Array = extra.keys()
	extra_keys.sort()
	for key in extra_keys: waiting.append([key, str(extra[key])])
	for pair in waiting:
		var dims := _size_of(sizes, pair[1])
		var kind := _kind_of(kinds, pair[1])
		var best := _nearest_spot(level, area, _key_cell(pair[0]), dims, kind, pieces)
		if best.x < 0:
			left.append(pair[1])
			continue
		kept[key_for(best, kind)] = pair[1]
		pieces.append({"rect": Rect2i(best, dims), "kind": kind})
	return {"home": kept, "left": left}


## 离 from 最近、摆得下（fits，落地的还要让开进门落脚格）的左上角；整屋都没有为 (-1, -1)。
static func _nearest_spot(level: int, area: String, from: Vector2i, dims: Vector2i, kind: String, pieces: Array) -> Vector2i:
	var room := size(level, area)
	var entries := entry_cells(level, area)
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in room.y:
		for x in room.x:
			var spot := Rect2i(Vector2i(x, y), dims)
			if fits(level, area, spot, kind, pieces) != "": continue
			if layer_of(kind) == "floor" and entries.any(func(c): return spot.has_point(c)): continue
			var dist := Vector2(from).distance_squared_to(Vector2(x, y))
			if dist < best_d:
				best_d = dist
				best = Vector2i(x, y)
	return best


## 只把 keys 这几件就近挪开，别的原地不动（2026-11-11 读档时把后屋最下一排的家具挪出来用）：挪不下的放进 left。
## 先挪落地的，再挪地毯、挂墙的、桌上小件，同样的输入结果一样。
static func move_out(level: int, area: String, home: Dictionary, keys: Array, sizes: Dictionary, kinds: Dictionary) -> Dictionary:
	var kept := home.duplicate()
	for k in keys: kept.erase(k)
	var pieces: Array = []
	for k in kept: pieces.append({"rect": Rect2i(_key_cell(k), _size_of(sizes, str(kept[k]))), "kind": _kind_of(kinds, str(kept[k]))})
	var order: Array = keys.duplicate()
	var rank := func(key: Variant) -> int:
		return LAYER_RANK.get(layer_of(_kind_of(kinds, str(home[key]))), 0) * 1000000 + _key_cell(key).y * 1000 + _key_cell(key).x
	order.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	var left: Array = []
	for k in order:
		var item := str(home[k])
		var dims := _size_of(sizes, item)
		var kind := _kind_of(kinds, item)
		var best := _nearest_spot(level, area, _key_cell(k), dims, kind, pieces)
		if best.x < 0:
			left.append(item)
			continue
		kept[key_for(best, kind)] = item
		pieces.append({"rect": Rect2i(best, dims), "kind": kind})
	return {"home": kept, "left": left}


## 家具分层（2026-11-10）：kind 是 GameConfig.decor_kind 的摆法。落地的（block、surface）互相不能叠，挡路；
## 地毯（rug）一层，能压在落地家具下面；挂墙的（wall）一层，这格上面要贴着墙；桌上小件（top）一层，整个要放在一件 surface（桌、柜）上。
## 同一格能同时有落地家具、地毯、挂墙的、小件，所以后三层的键带层后缀（“x,y,r”“x,y,w”“x,y,t”）。
const LAYER_SUFFIX := {"rug": ",r", "wall": ",w", "top": ",t"}
const LAYER_RANK := {"floor": 0, "rug": 1, "wall": 2, "top": 3}
static func layer_of(kind: String) -> String:
	return "floor" if kind in ["block", "surface"] else kind


static func key_for(c: Vector2i, kind: String) -> String:
	return "%d,%d%s" % [c.x, c.y, LAYER_SUFFIX.get(kind, "")]


## 被隔墙墙面盖住的格（2026-11-11 主管定）：朝南的隔墙画两格高，盖住它北边那一排（2 级起后屋最下一排）。
## 人能站（站在那里只露出头），家具不能摆——摆了会被墙挡住看不见。
static func behind_wall(level: int, area: String, c: Vector2i) -> bool:
	return cell(level, area, c) in [".", ","] and cell(level, area, c + Vector2i.DOWN) == "#" and cell(level, area, c + Vector2i(0, 2)) != "#"


static func hidden_spot(level: int, area: String, spot: Rect2i) -> bool:
	for y in range(spot.position.y, spot.end.y):
		for x in range(spot.position.x, spot.end.x):
			if behind_wall(level, area, Vector2i(x, y)): return true
	return false


## 这块（spot、kind）摆进 pieces（[{rect: Rect2i, kind}]）旁边行不行：返回错误码，行为 ""。
static func fits(level: int, area: String, spot: Rect2i, kind: String, pieces: Array) -> String:
	if not placeable(level, area, spot): return "decor_out_of_room"
	if hidden_spot(level, area, spot): return "decor_behind_wall"
	if kind == "wall":
		for x in range(spot.position.x, spot.end.x):
			if cell(level, area, Vector2i(x, spot.position.y - 1)) != "#": return "decor_needs_wall"
	for p in pieces:
		if layer_of(str(p.kind)) == layer_of(kind) and p.rect.intersects(spot): return "decor_occupied"
	if kind == "top" and not pieces.any(func(p): return str(p.kind) == "surface" and p.rect.encloses(spot)): return "decor_needs_table"
	return ""


## 落地家具挡路：pos（世界单位）在不在哪件落地家具上。
static func furniture_blocks(pieces: Array, pos: Vector2) -> bool:
	if not pos.is_finite(): return false
	var c := Vector2i((pos / TILE).floor())
	return pieces.any(func(p): return layer_of(str(p.kind)) == "floor" and p.rect.has_point(c))


## 家具摆好以后从门口（二楼从楼梯口）还走得到每张床、每个灶台、电视和楼梯没有（走地面、门、楼梯格，不穿过落地家具）。
## beds：床的格子矩形。床、灶台要有一格挨着它的能走到；电视要有一格够得着的（tv_cells）能走到。
static func reachable(level: int, area: String, pieces: Array, beds: Array) -> bool:
	var blocked := {}
	for p in pieces:
		if layer_of(str(p.kind)) != "floor": continue
		for y in range(p.rect.position.y, p.rect.end.y):
			for x in range(p.rect.position.x, p.rect.end.x): blocked[Vector2i(x, y)] = true
	var room := size(level, area)
	var start := "S" if area == UPSTAIRS else "D"
	var seen := {}
	var queue: Array = []
	var targets: Array = beds.duplicate()
	for s in stoves(level, area): targets.append(s.rect)
	for y in room.y:
		for x in room.x:
			var here := cell(level, area, Vector2i(x, y))
			if here == start:
				seen[Vector2i(x, y)] = true
				queue.append(Vector2i(x, y))
			elif here == "S": targets.append(Rect2i(x, y, 1, 1))
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if seen.has(n) or blocked.has(n) or not cell(level, area, n) in [".", ",", "D", "S"]: continue
			seen[n] = true
			queue.append(n)
	for r in targets:
		var near := false
		for c in seen:
			if not r.has_point(c) and r.grow(1).has_point(c) and (c.x >= r.position.x and c.x < r.end.x or c.y >= r.position.y and c.y < r.end.y): near = true
		if not near and not (r.size == Vector2i.ONE and seen.has(r.position)): return false
	# 电视前要留一格走得到、够得着的地方（只有一楼有电视）。
	if area == "home":
		var front := tv_cells(level)
		if not front.is_empty() and not front.any(func(c): return seen.has(c)): return false
	return true


## 人进屋、上下楼落脚的那一格（2026-11-10，路线图 M1-03“不挡回家”）：落地家具不能摆在上面，免得一进门就站进家具里。
static func entry_cells(level: int, area: String = "home") -> Array:
	var out: Array = []
	if area == "home" and data(level).has("arrive"): out.append(Vector2i((arrive(level) / TILE).floor()))
	if data(level, area).has("stairs_arrive"): out.append(Vector2i((stairs_arrive(level, area) / TILE).floor()))
	return out


## 升级、旧档迁移挪过家具以后要是走不通了（门口走不到某张床、灶台或楼梯），把挡路的落地家具一件件拿掉直到走得通，
## 拿掉的放进 left（调用的人还给背包，不会丢）。pieces 是 GameConfig.decor_pieces(home)；is_bed 判断一件是不是床。
## 先试“拿掉一件就通”的（不是床的优先），没有就拿排在最前面的一件再试；结果只和输入有关。
static func open_path(level: int, area: String, home: Dictionary, pieces: Array, is_bed: Callable) -> Dictionary:
	var kept := home.duplicate()
	var left: Array = []
	var list: Array = pieces.duplicate()
	list.sort_custom(func(a, b): return str(a.key) < str(b.key))
	var beds := func(ps: Array) -> Array: return ps.filter(func(p): return is_bed.call(str(p.value))).map(func(p): return p.rect)
	for round in 64:
		if reachable(level, area, list, beds.call(list)): break
		var floor_pieces: Array = list.filter(func(p): return layer_of(str(p.kind)) == "floor" and not is_bed.call(str(p.value)))
		if floor_pieces.is_empty(): floor_pieces = list.filter(func(p): return layer_of(str(p.kind)) == "floor")
		if floor_pieces.is_empty(): break
		var pick: Dictionary = floor_pieces[0]
		for p in floor_pieces:
			var rest: Array = list.filter(func(q): return str(q.key) != str(p.key))
			if reachable(level, area, rest, beds.call(rest)):
				pick = p
				break
		list = list.filter(func(q): return str(q.key) != str(pick.key))
		kept.erase(pick.key)
		left.append(str(pick.value))
	return {"home": kept, "left": left}


## 升级送的家具（2026-11-11 主管定“升 3 级送二楼家具”；挑哪几件开发定·暂定）：升到这一级时直接摆好，
## {楼层: {"x,y": 编号（转向的带“@方向”）}}，位置被占就就近摆（HomeLayout.fit）。3 级：二楼东间靠后墙一张书桌、一把椅子、一盏壁灯（现代留白套，3 级起木工坊也上架）。
const UPGRADE_GIFTS := {3: {"home_2f": {"17,2": "furn_f09_02", "17,3": "furn_f09_01@up", "19,2": "furn_f09_06"}}}
static func upgrade_gifts(level: int) -> Dictionary:
	return UPGRADE_GIFTS.get(level, {}).duplicate(true)


## 升 2 级把床搬进新主卧（2026-11-11 主管定）：前屋整体下移后床还在起居室，新主卧空着。
## 返回 {moved: [原来的键], extra: {主卧里的位置: 床}}（给 fit 的 extra），一张床就摆在主卧默认床位，几张就往东排开。
static func beds_to_bedroom(level: int, home: Dictionary, is_bed: Callable) -> Dictionary:
	var out := {"moved": [], "extra": {}}
	if level != 2: return out
	var spot := Vector2i(-1, -1)
	for key in defaults(2):
		if str(defaults(2)[key]) == "decor_bed": spot = _key_cell(key)
	if spot.x < 0: return out
	var keys: Array = home.keys().filter(func(k): return is_bed.call(str(home[k])) and str(k).get_slice_count(",") == 2)
	keys.sort()
	for i in keys.size():
		out.moved.append(keys[i])
		out.extra["%d,%d" % [spot.x + 3 * i, spot.y]] = home[keys[i]]
	return out


## 整屋挪 offset 格（升 2 级时用）。
static func moved(home: Dictionary, offset: Vector2i) -> Dictionary:
	var out := {}
	for key in home:
		var c := _key_cell(key) + offset
		var k := str(key)
		out["%d,%d%s" % [c.x, c.y, ("," + k.get_slice(",", 2)) if k.get_slice_count(",") > 2 else ""]] = home[key]
	return out


static func _key_cell(key: Variant) -> Vector2i:
	var k := str(key)
	return Vector2i(int(k.get_slice(",", 0)), int(k.get_slice(",", 1)))


## 转了向的（“编号@left”）左右宽深对调。
static func _size_of(sizes: Dictionary, item: String) -> Vector2i:
	var s: Variant = sizes.get(item.get_slice("@", 0), [1, 1])
	var v := Vector2i(int(s[0]), int(s[1])) if s is Array and s.size() == 2 else Vector2i.ONE
	return Vector2i(v.y, v.x) if item.contains("@") and item.get_slice("@", 1) in ["left", "right"] else v


static func _kind_of(kinds: Dictionary, item: String) -> String:
	return str(kinds.get(item.get_slice("@", 0), "block"))


## 家里的储物箱（2026-11-11 主管定：储物箱做成能存东西）：内容存在存档 chests 里这个编号下，
## 格数开发定·暂定同农场的基础木箱；储物箱里还有东西时不能收起。
const STORAGE := "home_storage"
const STORAGE_SLOTS := 24
## 站在储物箱、制作台旁边多远能用（像素，离家具的边）。
const PIECE_REACH := 14.0
## pos（世界单位）离一件家具（格子矩形）的边多远，站在上面为 0。
static func piece_distance(cells: Rect2i, pos: Vector2) -> float:
	var r := Rect2(Vector2(cells.position) * TILE, Vector2(cells.size) * TILE)
	return (pos - pos.clamp(r.position, r.end)).length()


## 站在灶台旁边没有（2026-11-09：灶台按互动键做料理）：离哪个灶台的边不到 reach 像素就算。返回那个灶台的边距离，不在旁边为 INF。
const STOVE_REACH := 14.0
## 床边多远能睡（像素，离床的边）。
const BED_REACH := 12.0
static func stove_distance(level: int, area: String, pos: Vector2) -> float:
	var best := INF
	for s in stoves(level, area):
		var r := Rect2(Vector2(s.rect.position) * TILE, Vector2(s.rect.size) * TILE)
		var d := (pos - pos.clamp(r.position, r.end)).length()
		if d <= STOVE_REACH and d < best: best = d
	return best


## 配偶房的摆设（2026-11-09，开发定·暂定：原件没写配偶房，按各人的职业和爱好各定三件，没图先用色块；资料 config/spouse_rooms.json）。
## 只在 2 级起的一楼后屋配偶房里（婚前是空客房）；返回 [{rect: Rect2i 格子, name, color}]，没有配偶或房子不到 2 级为空。
const SPOUSE_PATH := "res://config/spouse_rooms.json"
static var _spouse := {}
static func spouse_config() -> Dictionary:
	if _spouse.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPOUSE_PATH))
		_spouse = parsed if parsed is Dictionary else {}
	return _spouse


## 配偶房的摆设挡不挡这一点（2026-11-11 家园走查：原来不挡路，人能走进三脚架、背包架里；和落地家具一样挡）。
## pieces 是会话 view().spouse_room（[{rect: [x, y, 宽, 深]}]），pos 是世界单位。只在界面走路时查，会话的位置核对不变。
static func spouse_blocks(pieces: Array, pos: Vector2) -> bool:
	if not pos.is_finite(): return false
	var c := Vector2i((pos / TILE).floor())
	for p in pieces:
		var r: Array = p.get("rect", [])
		if r.size() == 4 and Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])).has_point(c): return true
	return false


static func spouse_pieces(level: int, npc: String) -> Array:
	var cfg := spouse_config()
	var out: Array = []
	if level < 2 or npc == "" or not cfg.get("people", {}).has(npc): return out
	var slots: Array = cfg.get("slots", [])
	var pieces: Array = cfg.people[npc]
	for i in mini(slots.size(), pieces.size()):
		var s: Array = slots[i]
		# art：素材名（assets/map_interior/upgrade/sp_<人>_<第几件>.png，图没到时界面画色块）
		out.append({"rect": Rect2i(int(s[0]), int(s[1]), int(s[2]), int(s[3])), "name": str(pieces[i].name), "color": str(pieces[i].color),
			"art": "sp_%s_%d" % [npc.trim_prefix("npc."), i + 1]})
	return out
