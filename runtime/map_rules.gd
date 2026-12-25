extends RefCounted
## 背景和地面的规则：统一的读规则入口（2026-11-15，用户问“规则表只有地上能碰的东西吗？背景什么的没有写吗？”；写法同 runtime/world_objects.gd）。
## - 地面、玩家地砖、耕地的规则还在 tools/art/map_format/map_defs.gd 的 GROUND、FLOOR、TILLED（能不能走、能不能耕、是不是水……），这里原样给出；
## - 背景装饰（房子、栅栏、路灯、装饰树、林子、石头摆设、室内家具、墙上挂的……）的规则在 config/decor_rules.json：每种一行，
##   写挡不挡路、挡哪几格、人走到后面会不会被盖住、有没有影子、能不能互动（去哪段代码）、四季换不换图。种类按“节点名 + 图”分。
## - 地图格式（map_root.gd 的 blocked_grid、cell_info）按这里算摆设层东西的默认挡路：东西自己涂了 block 的照 block，没涂的按表，
##   再扣掉表里记的这张图的特例。新加一张图时没涂的格子按表来，不用再手涂。
## 全物品总览（tools/qa/world_catalog/build_overview.py，Python）读同一张表：地面那几张表的位置也写在表的 ground 一节里。
## 说明文档：docs/gameplay/地上的东西总表.md 的“背景和地面的规则”。

const PATH := "res://config/decor_rules.json"
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const T := 16.0
## 默认挡路规则的种类（表里 block.rule）。
const RULES := ["none", "foot", "rect", "cells", "base", "row", "trunk", "pillars", "strip"]
const SEASON_DIRS := ["/summer/", "/autumn/", "/winter/"]

static var _doc := {}
static var _by_art := {}     # 图 → [种类编号...]
static var _prefix := {}     # 几种共用的图 → [["美术_<类别>_", 种类编号], ...]（地图算挡路时按节点名前缀分，不切字符串）
static var _exc := {}
static var _rule_of := {}   # 种类编号 → 挡路规则名（地图算挡路时每件都要，先备好）


static func doc() -> Dictionary:
	if _doc.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_doc = data if data is Dictionary else {"kinds": {}, "exceptions": []}
		_by_art = {}
		_prefix = {}
		_exc = {}
		_rule_of = {}
		var kinds_: Dictionary = _doc.get("kinds", {})
		for id in kinds_:
			var art := str(kinds_[id].get("art", ""))
			if not _by_art.has(art): _by_art[art] = []
			_by_art[art].append(str(id))
			_rule_of[str(id)] = str(kinds_[id].get("block", {}).get("rule", "none"))
		for art in _by_art:
			if _by_art[art].size() > 1:
				_prefix[art] = _by_art[art].map(func(id): return ["美术_" + str(kinds_[id].get("node", "")) + "_", id])
		for e in _doc.get("exceptions", []):
			var m := str(e.get("map", ""))
			var k := str(e.get("kind", ""))
			if not _exc.has(m): _exc[m] = {}
			if not _exc[m].has(k): _exc[m][k] = {}
			for c in e.get("cells", []):
				_exc[m][k][Vector2i(int(c[0]), int(c[1]))] = true
	return _doc


## 重读表（测试改了表以后用）。
static func reload() -> void:
	_doc = {}
	doc()


# ---------------------------------------------------------------- 地面、地砖、耕地（map_defs.gd）

## 地面种类（草、深草、泥路、菜地、石板、河水、池塘、海水、温泉）：{id, name, walk, till, place, build, fish, water, soft, step……}。
static func ground_kinds() -> Array:
	return Defs.GROUND


static func ground(id: String) -> Dictionary:
	var i := Defs.find(Defs.GROUND, id)
	return Defs.GROUND[i] if i >= 0 else {}


## 玩家铺的地砖、耕地（存在存档里，地图文件里是空层）。
static func floor_kinds() -> Array:
	return Defs.FLOOR


static func tilled_kinds() -> Array:
	return Defs.TILLED


# ---------------------------------------------------------------- 背景装饰（config/decor_rules.json）

static func kinds() -> Dictionary:
	return doc().get("kinds", {})


static func has(id: String) -> bool:
	return kinds().has(id)


## 一行（只读，别改）。没有这一行返回空表。
static func kind(id: String) -> Dictionary:
	return kinds().get(id, {})


static func name_of(id: String) -> String:
	return str(kind(id).get("name", id))


## 换季的图（.../summer/xxx.png）换回春天那张的路径（表里登记的是春天的）。
static func spring_path(path: String) -> String:
	for s in SEASON_DIRS:
		path = path.replace(s, "/spring/")
	return path


## 节点名里的类别：摆图工具起的名字是“美术_<类别>_<序号>”（石垣横条是“美术_石垣_<x>_<y>”）。
static func node_category(node_name: String) -> String:
	var n := node_name.trim_prefix("美术_")
	var parts := n.split("_")
	if parts.size() > 1 and parts[-1].is_valid_int(): parts.remove_at(parts.size() - 1)
	if parts.size() > 1 and parts[0] == "石垣" and parts[-1].is_valid_int(): return "石垣"
	return "_".join(parts)


## 一张图（加上节点名）是哪种装饰，表里没有为 ""。同一张图有几种用法（林子和装饰树、灌木和大石……）时按节点名里的类别分，
## 对不上类别的用表里的第一种。
static func kind_for(art: String, node_name: String = "") -> String:
	doc()
	var ids: Array = _by_art.get(art, [])   # 春天的图直接查到；换季的图才换回春天那张再查（地图算挡路时每件都查，省掉字符串替换）
	if ids.is_empty():
		art = spring_path(art)
		ids = _by_art.get(art, [])
	if ids.is_empty(): return ""
	if ids.size() > 1 and node_name != "":
		# 摆图工具起的名字“美术_<类别>_<序号>”直接比前缀（林子里几千棵树都走这里）；别的名字再切出类别比
		for p in _prefix[art]:
			if node_name.begins_with(p[0]): return p[1]
		var cat := node_category(node_name)
		for id in ids:
			if str(kind(id).get("node", "")) == cat: return id
	return ids[0]


static func blocks(id: String) -> bool:
	return str(kind(id).get("block", {}).get("rule", "none")) != "none"


static func rule(id: String) -> Dictionary:
	return kind(id).get("block", {"rule": "none"})


## 能怎么互动：[{what, code, entry, maps?, note?}]；不能互动的是空数组。
static func interact(id: String) -> Array:
	return kind(id).get("interact", [])


static func seasons(id: String) -> Array:
	return kind(id).get("seasons", [])


## 这张图的特例：[{map, kind, cells, why}]。
static func exceptions(map_id: String = "") -> Array:
	var out := []
	for e in doc().get("exceptions", []):
		if map_id == "" or str(e.get("map", "")) == map_id: out.append(e)
	return out


## 这一格是不是这张图上这种装饰的特例（不按默认挡路）。
static func excepted(map_id: String, id: String, c: Vector2i) -> bool:
	doc()
	return _exc.get(map_id, {}).get(id, {}).has(c)


## 一种装饰按默认挡哪几格（不扣特例）。foot 是脚底（世界坐标，节点的 position），scale 是节点缩放（正常 0.25），
## flip 是左右翻过，tex_size 是图的源像素大小；strip 横条另给 length_px（横条长度，源像素）。
static func cells(id: String, foot: Vector2, scale := Vector2(0.25, 0.25), flip := false, tex_size := Vector2.ZERO, length_px := 0.0) -> Array[Vector2i]:
	var r: Dictionary = rule(id)
	var out: Array[Vector2i] = []
	var fc := Vector2i(floori(foot.x / T), floori((foot.y - 1.0) / T))
	match str(r.get("rule", "none")):
		"foot":
			out.append(fc)
		"rect":
			var b: Array = kind(id).get("cells", [0, 0, 1, 1])
			for y in int(b[3]):
				for x in int(b[2]):
					var dx := int(b[0]) + x
					out.append(fc + Vector2i(-dx if flip else dx, int(b[1]) + y))
		"cells":
			for c in r.get("list", []):
				out.append(fc + Vector2i(-int(c[0]) if flip else int(c[0]), int(c[1])))
		"base", "row":
			# 同摆图工具 build_map_art.gd 的 _foot_rect：格心落在图宽中间 w、图高下面 h 里的格（row 只算脚下一行）。
			var tw := tex_size.x * absf(scale.x)
			var th := tex_size.y * absf(scale.y)
			var f := foot.round()
			var half := tw * float(r.get("w", 0.76)) / 2.0
			var x0 := ceili((f.x - half - T / 2.0) / T)
			var x1 := floori((f.x + half - T / 2.0) / T)
			var up := T if str(r.rule) == "row" else th * float(r.get("h", 0.8))
			var y0 := ceili((f.y - up - T / 2.0) / T)
			var y1 := floori((f.y - T / 2.0) / T)
			for y in range(y0, y1 + 1):
				for x in range(x0, x1 + 1):
					out.append(Vector2i(x, y))
		"trunk":
			# 同 build_map_art.gd 的 _collide：树干往左、往右各多少单位，和一格重叠 6 单位以上就挡；脚底那格总挡，
			# 脚底正好在两格交界上时左边那格也挡。
			var left := float(r.get("right" if flip else "left", 6.0))
			var right := float(r.get("left" if flip else "right", 6.0))
			var rows := int(r.get("rows", 1))
			for y in range(fc.y - rows + 1, fc.y + 1):
				for x in range(floori((foot.x - left) / T) - 1, floori((foot.x + right) / T) + 2):
					if minf((x + 1) * T, foot.x + right) - maxf(x * T, foot.x - left) >= 6.0: out.append(Vector2i(x, y))
			if not fc in out: out.append(fc)
			if is_zero_approx(fposmod(foot.x, T)) and not fc + Vector2i(-1, 0) in out: out.append(fc + Vector2i(-1, 0))
		"pillars":
			# 鸟居只挡柱子：脚底往左右这几段（单位），和一格重叠 6 单位以上就挡，只挡脚下一行。
			for p in r.get("spans", []):
				var a := foot.x + float(p[0])
				var b2 := foot.x + float(p[1])
				for x in range(floori(a / T), floori(b2 / T) + 1):
					if minf((x + 1) * T, b2) - maxf(x * T, a) >= 6.0: out.append(Vector2i(x, fc.y))
		"strip":
			# 石垣横条：挂在一排坎格的底边，挡这一排（横条从脚底往右 length_px 源像素，两头各多出 8 像素）。
			var n := roundi((length_px - 16.0) / (T * 4.0))
			var x0 := floori((foot.x + 2.0) / T)
			var y := roundi(foot.y / T) - 1
			for i in n:
				out.append(Vector2i(x0 + i, y))
	return out


## 摆设层一个节点（map_object.gd）没涂 block 时按表挡哪几格，扣掉这张图的特例。表里没有这种、不挡路的都是空数组。
static func node_cells(o: Node, map_id: String = "") -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not o is Sprite2D or o.texture == null: return out
	var id := kind_for(o.texture.resource_path, String(o.name))
	if id == "": return out
	var rule_name: String = _rule_of.get(id, "none")
	if rule_name == "none": return out
	var got: Array[Vector2i] = []
	if rule_name == "foot":   # 林子的树（几千棵）走这条，不进 cells
		got.append(Vector2i(floori(o.position.x / T), floori((o.position.y - 1.0) / T)))
	else:
		got = cells(id, o.position, o.scale, o.flip_h, Vector2(o.texture.get_width(), o.texture.get_height()))
	var exc: Dictionary = _exc.get(map_id, {}).get(id, {})
	if exc.is_empty(): return got
	for c in got:
		if not exc.has(c): out.append(c)
	return out


## 表的指纹（整张表）。
static func fingerprint() -> String:
	return JSON.stringify(doc()).sha256_text()


## 只和挡路有关的部分的指纹：各种的图、节点类别、层、挡路规则、cells，加上特例。地图资料缓存 config/tile_map_facts.bin 的全局键带上它
## （runtime/tile_maps.gd 的 source_key）：改了挡路规则、特例就得重建缓存；只改名字、互动、说明、四季这些不用。
static func block_fingerprint() -> String:
	var parts := {}
	var k := kinds()
	for id in k:
		parts[id] = [k[id].get("art", ""), k[id].get("node", ""), k[id].get("layer", ""), k[id].get("block", {}), k[id].get("cells", [])]
	return JSON.stringify({"kinds": parts, "exceptions": doc().get("exceptions", [])}, "", true).sha256_text()
