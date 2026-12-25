@tool
extends Node2D
## 地面交界块（2026-11-23 商店街第二版，用户：“直接换正式格式”，要能在编辑器里自己调）。挂在“地面”节点下面，读同一张“地面数据”，
## 每个显示块挑一块网页画的交界块盖在地面上（草—石板边石、草—土路、土路—石板、草—水石砌护岸）：
## 图集 assets/map_shop_street/v2/ground_overlay.png（一屏试做时 tiles.py 从网页样板切的，1477 块，每块 64 像素），
## 目录 ground_overlay.json：地形对 → 块号 → 拼法（直边 straight、圆角 pp、斜边 dd、一头斜 d_边）→ 图集里第几块。
## 挑法照试验图 compose_full.py（tilelogic.py 的块号、圆角斜边判断）：
## - 显示块错半格：块 (i, j) 的四角是数据格 (i, j)、(i+1, j)、(i, j+1)、(i+1, j+1) 的中心；块号 = 左上×8＋右上×4＋左下×2＋右下（1 = 第二种地形）。
## - 两层（照星露谷先铺草、再盖路面、最后盖石板）：第一层 草/水 对 路面（土路、石板都算路面）；第二层 石板 对 其余，
##   其余几格多数是土路就挑“土路—石板”块，否则“草—石板”块。只有石板没有土路的块，第一层不画（交给第二层）。
## - 同类块按位置挑，不和左边、上边那块重复。三种地形挤在一块、对角相接的块不画（露出底下的地面）。
## 编辑器里每 0.25 秒比一次地面数据，变了就重摆；显示层不存进场景文件。
## 挑好的块存在 baked（层、x、y、图集第几块，四个一组）和 baked_hash（当时地面数据的哈希）里跟着场景存：游戏里地面数据没变就直接摆，
## 不现算（现算一张商店街要几十毫秒，进图预备时会卡一帧，view_cost 测试查）。

const ATLAS := "res://assets/map_shop_street/v2/ground_overlay.png"
const CATALOG := "res://assets/map_shop_street/v2/ground_overlay.json"
const META := "res://assets/map_shop_street/v2/ground_overlay_meta.json"
const T := 16.0
const NEI := {"top": Vector2i(0, -1), "bottom": Vector2i(0, 1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0)}
const STRAIGHT := [3, 12, 5, 10]
const KIND := {"grass": "G", "lush": "G", "soil": "G", "dirt": "R", "stone": "P", "river": "W", "pond": "W", "sea": "S"}

var _cat := {}
var _sheet_of := {}
var _cols := 16
var _src: TileSetAtlasSource
var _layers: Array = []
var _last := PackedByteArray()
var _queued := false
## 水边不画石砌护岸（2026-11-24 樱坂池塘：要手绘那样的草泥岸）：开了以后水格当草地算，交界块不在水边摆块，
## 水边由地面层自己的土岸画，石块另外成组摆。默认关，别的图照旧。
@export var natural_water := false
@export var baked := PackedInt32Array()
@export var baked_hash := 0


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	var data := _data()
	if not Engine.is_editor_hint() and not baked.is_empty() and data != null and hash(data.tile_map_data) == baked_hash:
		_last = data.tile_map_data
		_apply_baked()
		return
	rebuild()


func _apply_baked() -> void:
	_ensure_layers()
	for l in _layers: l.clear()
	for i in range(0, baked.size(), 4):
		var k := baked[i + 3]
		var at := Vector2i(k % _cols, k / _cols)
		if not _src.has_tile(at):
			_src.create_tile(at)
		(_layers[baked[i]] as TileMapLayer).set_cell(Vector2i(baked[i + 1], baked[i + 2]), 0, at)


func _process(_d: float) -> void:
	if Engine.get_process_frames() % 15 == 0 and _data() != null and _data().tile_map_data != _last:
		rebuild()


func _data() -> TileMapLayer:
	var g := get_parent()
	return g.data_layer() if g != null and g.has_method("data_layer") else null


func queue_rebuild() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	_flush.call_deferred()


func _flush() -> void:
	_queued = false
	rebuild()


func _load() -> bool:
	if not _cat.is_empty():
		return true
	var f := FileAccess.open(CATALOG, FileAccess.READ)
	if f == null:
		push_warning("地面交界块：没有 " + CATALOG)
		return false
	_cat = JSON.parse_string(f.get_as_text())
	_cols = int(_cat.get("columns", 16))
	var mf := FileAccess.open(META, FileAccess.READ)
	if mf != null:
		for e in JSON.parse_string(mf.get_as_text()):
			_sheet_of[int(e.index)] = String(e.sheet)
	return true


func _ensure_layers() -> void:
	if _layers.size() == 2 and is_instance_valid(_layers[0]):
		return
	_src = TileSetAtlasSource.new()
	_src.texture = load(ATLAS)
	_src.texture_region_size = Vector2i(64, 64)
	var ts := TileSet.new()
	ts.tile_size = Vector2i(64, 64)
	ts.add_source(_src, 0)
	_layers.clear()
	for n in ["交界块·草路水", "交界块·石板"]:
		var l := TileMapLayer.new()
		l.name = n
		l.tile_set = ts
		l.scale = Vector2(0.25, 0.25)
		l.position = Vector2(T, T) * 0.5
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(l, false, Node.INTERNAL_MODE_FRONT)
		_layers.append(l)


static func _crossed(s: int) -> Array:
	var tl := (s >> 3) & 1
	var tr := (s >> 2) & 1
	var bl := (s >> 1) & 1
	var br := s & 1
	var e := []
	if tl != tr: e.append("top")
	if tr != br: e.append("right")
	if bl != br: e.append("bottom")
	if tl != bl: e.append("left")
	return e


static func _bits(s: int) -> int:
	return ((s >> 3) & 1) + ((s >> 2) & 1) + ((s >> 1) & 1) + (s & 1)


## 数据格类别（二维数组 rows[y][x]，字符）→ 每个显示块的信息（同 tilelogic.tile_grid）。
static func _grid(cls: Array, w: int, h: int, pairs: Array) -> Dictionary:
	var info := {}
	for j in h - 1:
		for i in w - 1:
			var c4 := [cls[j][i], cls[j][i + 1], cls[j + 1][i], cls[j + 1][i + 1]]
			var u := {}
			for c in c4: u[c] = true
			if u.size() == 1:
				info[Vector2i(i, j)] = {"fill": c4[0]}
				continue
			var pr: Array = []
			for p in pairs:
				if u.size() == 2 and u.has(p[0]) and u.has(p[1]):
					pr = p
					break
			if pr.is_empty():
				continue
			var s := 0
			for k in 4:
				if c4[k] == pr[1]: s |= 1 << (3 - k)
			var n := _bits(s)
			var kind := "outer" if n == 1 else ("inner" if n == 3 else ("straight" if s in STRAIGHT else "diagonal"))
			if kind == "diagonal":
				continue
			info[Vector2i(i, j)] = {"pair": pr, "state": s, "kind": kind}
	for key in info:
		var d: Dictionary = info[key]
		if d.get("kind", "") in ["outer", "inner"]:
			var links := []
			for e in _crossed(d.state):
				var nb: Dictionary = info.get(key + NEI[e], {})
				if nb.get("pair", []) == d.pair and nb.get("kind", "") in ["outer", "inner"] and nb.kind != d.kind:
					links.append(e)
			d["family"] = "chord" if links.size() == 2 else "round"
			d["pattern"] = "dd" if links.size() == 2 else ("pp" if links.is_empty() else "d_" + String(links[0]))
		elif d.has("state"):
			d["family"] = "straight"
			d["pattern"] = "straight"
	return info


func rebuild() -> void:
	_queued = false
	var data := _data()
	if data == null or not _load():
		return
	_last = data.tile_map_data
	_ensure_layers()
	for l in _layers: l.clear()
	var g := get_parent()
	var size: Vector2i = g.get("size") if g.get("size") != null else data.get_used_rect().end
	var w := size.x
	var h := size.y
	var cls := []        # 原样：G 草、R 土路、P 石板、W 水
	var road := []       # 第一层：土路、石板都算路面 R
	var pm := []         # 第二层：石板 P，其余 G
	for y in h:
		var r0 := []
		var r1 := []
		var r2 := []
		for x in w:
			var t: Dictionary = g.type_at(Vector2i(x, y))
			var k: String = KIND.get(String(t.get("id", "grass")), "G")
			if natural_water and k == "W":
				k = "G"
			r0.append(k)
			r1.append("R" if k == "P" else k)
			r2.append("P" if k == "P" else "G")
		cls.append(r0)
		road.append(r1)
		pm.append(r2)
	var info1 := _grid(road, w, h, [["W", "G"], ["G", "R"]])
	var info2 := _grid(pm, w, h, [["G", "P"]])
	for key in info2:
		var d: Dictionary = info2[key]
		if d.has("pair"):
			var nr := 0
			var ng := 0
			for c in [cls[key.y][key.x], cls[key.y][key.x + 1], cls[key.y + 1][key.x], cls[key.y + 1][key.x + 1]]:
				if c == "R": nr += 1
				elif c != "P": ng += 1
			d["pair"] = ["R", "P"] if nr > ng else ["G", "P"]
	var chosen := {}
	var bake := PackedInt32Array()
	var pairs: Dictionary = _cat.get("pairs", {})
	for li in 2:
		var info: Dictionary = info1 if li == 0 else info2
		for j in h - 1:
			for i in w - 1:
				var key := Vector2i(i, j)
				var d: Dictionary = info.get(key, {})
				if not d.has("pair"):
					continue
				if li == 0 and d.pair == ["G", "R"]:
					var has_r := false
					for c in [cls[j][i], cls[j][i + 1], cls[j + 1][i], cls[j + 1][i + 1]]:
						if c == "R": has_r = true
					if not has_r:
						continue
				var fam: Dictionary = pairs.get(String(d.pair[0]) + String(d.pair[1]), {}).get(str(d.state), {})
				var lst: Array = fam.get(d.pattern, fam.get(d.family, fam.get("pp", fam.get("straight", []))))
				if lst.is_empty():
					continue
				var keep := []
				for k in lst:
					if not String(_sheet_of.get(int(k), "")) in ["gw1", "gw2"]: keep.append(int(k))
				if not keep.is_empty(): lst = keep
				var avoid := [chosen.get(Vector3i(li, i - 1, j), -1), chosen.get(Vector3i(li, i, j - 1), -1)]
				var opts := []
				for k in lst:
					if not int(k) in avoid: opts.append(int(k))
				if opts.is_empty(): opts = lst
				var hsh := absi((i * 73856093) ^ (j * 19349663) ^ ((li + 1) * 83492791))
				var k: int = int(opts[hsh % opts.size()])
				chosen[Vector3i(li, i, j)] = k
				var at := Vector2i(k % _cols, k / _cols)
				if not _src.has_tile(at):
					_src.create_tile(at)
				(_layers[li] as TileMapLayer).set_cell(key, 0, at)
				bake.append_array([li, i, j, k])
	baked = bake
	baked_hash = hash(data.tile_map_data)
