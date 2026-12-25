extends RefCounted
## 座位（2026-11-12 用户要求凳子、椅子、长椅、沙发能坐，床能躺；家园会话，方案 docs/gameplay/座位与坐下.md）：
## 只管“哪儿有座位、坐上去在哪、朝哪、哪几块画在人前面”，不管谁坐着（谁坐哪在会话 game_session.gd 的占座表）。
## 座位表 config/seats.json 由 tools/data/build_seats.py 生成：按家具地图图（“家族”）登记每个方向的坐点和前挡。
## 自家家具按 state.decor 的落地家具推出；地图上（村民家、店、长椅）按摆设层用的图认出，不用手标。
## 一个座位：{id, area, group, pose, face（dir 已换成方向；any 是跟人）, pos（坐点，世界坐标）, sort（人排前后用的 y）,
##   foot（家具脚底）, cells（家具占的格，Rect2i，点哪格算点到它）, art（家具图）, size（图源像素大小）, front（前挡，源像素矩形）, flip（图左右翻过）, key（自家家具的格子键）}。
## 姿势只有一套，所有家具套用（主管 2026-11-12 定）：chair 坐椅子、floor 坐地上（跪坐，只有朝下、朝上）、lie 躺、bath 泡汤。

const Config = preload("res://runtime/game_config.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const PATH := "res://config/seats.json"
## 桌椅画在一张图里的临时拆分表（2026-11-16，见表里的说明）：图名 → {size, table 几块, chairs 每件 {rect, seat, h, face}}
const COMBO_PATH := "res://config/seat_combos.json"
## 椅凳拉出来多远、人坐上去以后带着人往里收到多远（世界单位，都是顺着“背离坐下朝向”的方向量）
const CHAIR_PULL := 5.0
const CHAIR_TUCK := 2.5
## 离家具边多远能坐（像素，和家里的储物箱、制作台一样）。
const REACH := 14.0
const POSES := ["chair", "floor", "lie", "bath"]
const DIRS := ["down", "up", "left", "right"]
## 人排在家具后面一点点、前挡再后面一点点（同一件家具上的几个座位按坐点从北到南再错开）。
const SORT_SEAT := 0.1
const SORT_FRONT := 0.4

static var _table := {}
static var _arts := {}       # 完整贴图路径 -> [家族, 方向]
static var _arts_base := {}  # 图文件名（不带 .png）-> [家族, 方向]（兜底）
static var _maps := {}       # 地图编号 -> 座位（读一次记住）
static var _combos := {}
static var _combos_read := false


static func combos() -> Dictionary:
	if not _combos_read:
		_combos_read = true
		var f := FileAccess.open(COMBO_PATH, FileAccess.READ)
		var doc: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		_combos = doc.get("combos", {}) if doc is Dictionary else {}
	return _combos


## 一张图是不是桌椅画在一起的（拆分表里有）：返回那一条，不是返回 {}。
static func combo_of(path: String) -> Dictionary:
	return combos().get(path.get_file().get_basename(), {})


## 椅凳这件东西拉出来往哪边挪（单位向量）：背离坐下朝的方向（朝上坐的椅子往下拉）。
static func pull_dir(face: String) -> Vector2:
	return {"up": Vector2.DOWN, "down": Vector2.UP, "left": Vector2.RIGHT, "right": Vector2.LEFT}.get(face, Vector2.DOWN)


## 拆分表里一张图上的椅凳座位（同 make 的样子，多 chair：这件椅凳在图里的那一块；movable 能拉出来）。
static func make_combo(area: String, group: String, path: String, foot: Vector2, cells: Rect2i, prefix: String, flip := false) -> Array:
	var spec := combo_of(path)
	var out: Array = []
	if spec.is_empty(): return out
	var w := float(spec.size[0])
	var h := float(spec.size[1])
	var list: Array = spec.chairs
	for i in list.size():
		var c: Dictionary = list[i]
		var x := float(c.seat[0])
		var rect := Rect2(float(c.rect[0]), float(c.rect[1]), float(c.rect[2]), float(c.rect[3]))
		if flip:
			x = w - x
			rect.position.x = w - rect.position.x - rect.size.x
		var face := str(c.get("face", "up"))
		if flip: face = {"left": "right", "right": "left"}.get(face, face)
		var pos := foot + Vector2(x - w / 2.0, float(c.seat[1]) - h) / 4.0
		out.append({"id": "%s:%s#%d" % [area, prefix, i], "area": area, "group": group, "pose": "chair", "face": face,
			"pos": pos, "sort": foot.y + SORT_SEAT + float(c.seat[1]) / 1000.0, "foot": foot, "cells": cells,
			"art": path, "size": Vector2(w, h), "front": [rect] if face == "up" else [], "flip": flip, "height": float(c.get("h", 6.0)),
			"movable": true, "chair": rect, "combo": true})
	return out


## 一个座位的椅凳能不能拉出来：拆分表里的椅凳，或单独一件、占一格、坐一个人的椅子凳子（长椅、沙发、床、坐垫不动）。
static func movable(seat: Dictionary) -> bool:
	return bool(seat.get("movable", false))


## 离 pos 最近的座位（radius 以内，按坐点算）；没有返回 {}。村民日程的“座位”点靠它找到旁边那件椅凳。
static func near(seats: Array, pos: Vector2, radius: float) -> Dictionary:
	var best := {}
	var best_d := radius
	for seat in seats:
		var d := (seat.pos as Vector2).distance_to(pos)
		if d <= best_d:
			best = seat
			best_d = d
	return best


static func table() -> Dictionary:
	if _table.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		var doc: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		_table = doc.get("families", {}) if doc is Dictionary else {}
		for fam in _table:
			for d in _table[fam].dirs:
				var art_path := str(_table[fam].dirs[d].art)
				_arts[art_path] = [fam, d]
				_arts_base[art_path.get_file().get_basename()] = [fam, d]
	return _table


## 一张家具图是哪个家族、哪个方向的；不是座位返回 []。
static func art_family(path: String) -> Array:
	table()
	if _arts.has(path): return _arts[path]
	return _arts_base.get(path.get_file().get_basename(), [])


## 家族、方向、第几个座位 → 座位。foot 是家具脚底（世界坐标），cells 是家具占的格。flip：图左右翻过（地图上镜像摆的）。
static func make(area: String, group: String, fam: String, dir: String, foot: Vector2, cells: Rect2i, prefix: String, flip := false) -> Array:
	var spec: Dictionary = table().get(fam, {})
	var entry: Dictionary = spec.get("dirs", {}).get(dir, {})
	if entry.is_empty(): return []
	var w := float(entry.size[0])
	var h := float(entry.size[1])
	var out: Array = []
	var list: Array = entry.seats
	for i in list.size():
		var s: Dictionary = list[i]
		var x := float(s.at[0])
		if flip: x = w - x
		var face := str(s.get("face", spec.face))
		if face == "dir": face = dir
		if flip: face = {"left": "right", "right": "left"}.get(face, face)
		var front: Array = []
		for r in entry.front:
			front.append(Rect2(w - float(r[0]) - float(r[2]) if flip else float(r[0]), float(r[1]), float(r[2]), float(r[3])))
		var pos := foot + Vector2(x - w / 2.0, float(s.at[1]) - h) / 4.0
		out.append({"id": "%s:%s#%d" % [area, prefix, i], "area": area, "group": group, "pose": str(spec.pose), "face": face,
			"pos": pos, "sort": foot.y + SORT_SEAT + float(s.at[1]) / 1000.0, "foot": foot, "cells": cells,
			"art": str(entry.art), "size": Vector2(w, h), "front": front, "flip": flip, "height": float(s.h),
			"back": bool(spec.get("back", true)),  # 有没有靠背：没有的（凳子）人画在凳子前面、屁股落在凳面上
			# 单独一件、占一格、只坐一个人的椅子凳子能拉出来（2026-11-16）；长椅、沙发、卡座、床、坐垫不动，
			# 靠窗靠墙放的椅子（表里 fixed：窗边椅、摇椅、圈椅、编织凳）也不动
			"movable": str(spec.pose) == "chair" and list.size() == 1 and cells.size == Vector2i.ONE and not bool(spec.get("fixed", false))})
	return out


## 主角的坐卧类别（2026-11-16 主管：主角要换装，坐卧不按家具一张张画，改成“方向×类别”共用、按部件分层）：
## low 矮凳、mid 普通椅、high 高凳（按坐点离地多少源像素分：腿长画得下的范围）、bed 床；坐垫使用矮坐分件。
const CAT_LOW_MAX := 26.0   ## 坐点离地 ≤26 源像素：矮凳（学生椅、编织凳、矮扶手椅、摇椅……）
const CAT_MID_MAX := 40.0   ## 27～40：普通椅（木椅、办公椅、餐馆木凳……）；41 以上高凳（高背椅、沙发、以后的吧台凳）
static func category(seat: Dictionary) -> String:
	match str(seat.get("pose", "")):
		"lie": return "bed"
		"floor": return "low"
		"chair":
			var h := float(seat.get("height", 0.0)) * 4.0
			return "low" if h <= CAT_LOW_MAX else "mid" if h <= CAT_MID_MAX else "high"
	return ""


## 自家一件家具（state.decor 里的格子键和值）有哪些座位。
static func furniture_seats(area: String, key: String, value: String) -> Array:
	if key.get_slice_count(",") != 2: return []
	var found := art_family(Config.decor_art(value))
	if found.is_empty(): return []
	var at := Vector2i(int(key.get_slice(",", 0)), int(key.get_slice(",", 1)))
	var cells := Rect2i(at, Config.decor_size(value))
	var r := Rect2(Vector2(cells.position) * 16.0, Vector2(cells.size) * 16.0)
	var seats := make(area, area, str(found[0]), str(found[1]), Vector2(r.get_center().x, r.end.y), cells, key)
	for s in seats: s.key = key
	return seats


## 自家一层楼的全部座位。
static func home_seats(area: String, home: Variant) -> Array:
	var out: Array = []
	if not home is Dictionary: return out
	for key in home:
		out.append_array(furniture_seats(area, str(key), str(home[key])))
	return out


## 一张图块版地图摆设层里的座位（村民家、店里的椅子，长椅）：按图认，不用手标。座位组暂按整张图（以后地图会话的“座位”点位写组名）。
static func scan(area: String, root: Node) -> Array:
	var out: Array = []
	var layer := root.get_node_or_null("摆设")
	if layer == null: return out
	for o in layer.get_children():
		if not o is Sprite2D or o.texture == null: continue
		var found := art_family(o.texture.resource_path)
		var combo := combo_of(o.texture.resource_path) if found.is_empty() else {}
		if found.is_empty() and combo.is_empty(): continue
		var foot: Vector2 = o.position
		var cell := Vector2i(floori(foot.x / 16.0), floori((foot.y - 1.0) / 16.0))
		var cells := Rect2i(cell, Vector2i.ONE)
		var block: Variant = o.get("block")
		if block is Rect2i and block.size != Vector2i.ZERO: cells = Rect2i(cell + block.position, block.size)
		cells = o.get_meta("seat_cells", cells)
		var seats := make_combo(area, area, o.texture.resource_path, foot, cells, "%d,%d" % [cell.x, cell.y], o.flip_h) if not combo.is_empty() else make(area, area, str(found[0]), str(found[1]), foot, cells, "%d,%d" % [cell.x, cell.y], o.flip_h)
		if o.has_meta("seat_cells"):
			for seat in seats:
				var ratio: Vector2 = o.scale * 4.0
				seat["art_scale"] = ratio
				seat.pos = foot + (seat.pos - foot) * ratio
				seat.height *= ratio.y
		out.append_array(seats)
	return out


## 一张图块版地图的座位（实例化场景读一次，记住）。
## 界面开机时已经实例化了这张图：刚实例化、还没改动时直接扫它登记座位（2026-11-13 卡顿修复：
## 原来第一次进某张图找座位要再实例化一遍整张地图，约 75 毫秒）。结果和 map_seats 自己读场景一样。
static func prime(area: String, fresh_root: Node) -> void:
	if not _maps.has(area): _maps[area] = scan(area, fresh_root)


static func map_seats(area: String) -> Array:
	if _maps.has(area): return _maps[area]
	var out: Array = []
	if TileMaps.has(area) and ResourceLoader.exists(TileMaps.MAPS[area].scene):
		var root: Node = load(TileMaps.MAPS[area].scene).instantiate()
		out = scan(area, root)
		root.free()
	_maps[area] = out
	return out


## 人离座位那件家具多远（离家具占的格的边，像素）。
static func distance(seat: Dictionary, pos: Vector2) -> float:
	var c: Rect2i = seat.cells
	var r := Rect2(Vector2(c.position) * 16.0, Vector2(c.size) * 16.0)
	return (pos - pos.clamp(r.position, r.end)).length()


## 跟人朝向的座位（凳子、坐垫）坐下时朝哪；坐地上只有朝下、朝上。
static func face_for(seat: Dictionary, facing: String) -> String:
	var face := str(seat.face)
	if face == "any": face = facing if facing in DIRS else "down"
	if str(seat.pose) == "floor" and face in ["left", "right"]: face = "down"
	return face


## 座位编号所在的区域（编号是“区域:格子#序号”）。
static func area_of(seat_id: String) -> String:
	return seat_id.get_slice(":", 0)
