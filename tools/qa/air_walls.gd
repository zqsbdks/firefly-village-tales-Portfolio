extends RefCounted
## 空气墙检查（2026-11-15，用户试玩：“蝉时雨森林很多地方有空气墙，明明什么东西都没有，却走不过去”）。
## 对一张图块地图逐格比“走不过去”（map_root.gd 的 blocked_grid，和游戏里 TileMaps.facts 的 blocked 同一算法）和
## “画面上这一格有没有东西挡着”（摆设、最前层不透明的像素，墙身、屋顶图块；贴地层、阴影不算——草花影子挡不住人）。
## 每个挡路格记来源：地图边界、地面（水……）、墙身、崖、东西（手涂 block / 能互动的 / 背景规则表默认值）、改写·走路（布局格）。
## 地面不能走（水）、崖、墙身、地图边界画面上本来就看得出，不查；其余挡路格画面上几乎没有不透明像素的就是空气墙。
## 用法：运行脚本 tools/qa/run_air_walls.gd（出报告）；测试 tests/clear_farm/test_clear_farm_air_walls.gd（新加装饰也会查）。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const MapRules := preload("res://runtime/map_rules.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const T := 16.0
## 22 张户外图。
const OUTDOOR := ["farm", "cicada_forest", "shop_street", "sakurazaka", "furinkoji", "tadokoro_ranch", "shiomi_harbor", "shionone_beach",
	"misake", "hinata_slope", "bamboo_grove", "cloud_onsen", "bus_stop", "sea_slope", "jizo_path", "kyokyoku_trail", "reed_boardwalk",
	"cedar_forest", "mirror_lake", "star_crater", "aoba_gorge", "underground_stream"]
## 一格按 8×8 个点取样；不透明（alpha ≥ 0.5）的点占几成以下算“看不见东西”。
const SAMPLES := 8
const EMPTY_BELOW := 0.1
## 画面上就看得出挡路的来源，不查画面。
const SELF_EVIDENT := ["地图边界", "地面", "墙身", "崖"]
## 写明理由、保留的空气墙：{地图: {"x,y": 理由}}。（修完后应只剩这里列的。）
const ALLOWED := {
	"shiomi_harbor": {"38,41": "渔网架两根脚中间露出沙地（遮盖约 5%），这一格在架子底下，算架子占地（手涂的 block）"},
}

static var _images := {}


## 一张图的检查结果：{map, size, blocked, cells: [{cell, source, detail, layout, cover}]}，cells 只列“挡路但画面上看不见东西”的格。
## all=true 时 cells 列出全部挡路格（含来源、遮盖比例），给报告和调试用。
static func scan(map_id: String, all := false) -> Dictionary:
	var scene: PackedScene = load(TileMaps.MAPS[map_id].scene)
	var root: Node = scene.instantiate()
	var out := {"map": map_id, "size": root.size, "blocked": 0, "cells": []}
	var W: int = root.size.x
	var H: int = root.size.y
	var src := _sources(root)
	var grid: PackedByteArray = root.blocked_grid()
	var layout := _layout(map_id)
	var buckets := _sprite_buckets(root, [root.WORLD, root.TOP, root.CLIFF])
	var decals := _sprite_buckets(root, [root.DECAL])   # 贴地层只记下来给报告看（草花、沉积……），不算挡着
	var walls := _wall_cells(root)
	for y in H:
		for x in W:
			if grid[y * W + x] == 0:
				continue
			out.blocked += 1
			var c := Vector2i(x, y)
			var s: Array = src.get(c, [["其他", ""]])
			var kinds: Array = s.map(func(e): return e[0])
			var evident := kinds.any(func(k): return k in SELF_EVIDENT)
			# 玩家碰得到：上下左右有一格能走（够不着的挡路格玩家感觉不到，只在 all 里列出来）
			var reach := false
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n: Vector2i = c + d
				if n.x >= 0 and n.y >= 0 and n.x < W and n.y < H and grid[n.y * W + n.x] == 0: reach = true
			if not all and (evident or not reach):
				continue
			var cover := 1.0 if walls.has(c) else _cover(c, buckets.get(c, []))
			if not all and cover >= EMPTY_BELOW:
				continue
			if not all and ALLOWED.get(map_id, {}).has("%d,%d" % [x, y]):
				continue
			var decal := _cover(c, decals.get(c, [])) if not evident and cover < EMPTY_BELOW else 0.0
			out.cells.append({"cell": c, "source": " + ".join(kinds), "detail": " + ".join(s.map(func(e): return str(e[1]))),
				"layout": layout.get(c, ""), "cover": snappedf(cover, 0.01), "decal": snappedf(decal, 0.01), "evident": evident, "reach": reach})
	root.free()
	return out


## 每个挡路格的来源（同 map_root.gd 的 blocked_grid 一步步算，记下是哪一步挡的；改写·走路最后算，盖过前面的）。
static func _sources(root: Node) -> Dictionary:
	var out := {}
	var W: int = root.size.x
	var H: int = root.size.y
	var data: TileMapLayer = root.ground().data_layer()
	var t: Array = root.ground().types()
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			if not root.camera_rect.has_point(c):
				_add(out, c, "地图边界", "")
			if data.get_cell_source_id(c) >= 0:
				var i := Defs.index_of(data.get_cell_atlas_coords(c))
				if i < t.size() and not t[i].walk:
					_add(out, c, "地面", str(t[i].name))
	var build: TileMapLayer = root.get_node(root.BUILD)
	for c in build.get_used_cells():
		if root.tile_bool(build, c, "block"):
			_add(out, c, "墙身", "")
	if root.has_node(root.CLIFF):
		for c in root.get_node(root.CLIFF).blocked_cells():
			_add(out, c, "崖", "")
	for o in root.objects():
		var kind := ""
		var detail := String(o.name)
		if o.block.size != Vector2i.ZERO:
			kind = "手涂挡路"
		elif o.item_id != "":
			kind = "能互动的东西"
			detail += "（%s）" % o.item_id
		elif root.decor_rules:
			kind = "背景规则表"
			var id := MapRules.kind_for(o.texture.resource_path, String(o.name)) if o is Sprite2D and o.texture != null else ""
			detail = "%s（%s，%s）" % [String(o.name), id, str(MapRules.rule(id).get("rule", "none"))]
		else:
			kind = "手涂挡路"
		for c in root.object_cells(o):
			_add(out, c, kind, detail)
	var walk_layer: TileMapLayer = root.get_node(root.PROPS + "/改写·走路")
	for c in walk_layer.get_used_cells():
		var set_to: Dictionary = Defs.override_def(root.tile_id(walk_layer, c)).get("set", {})
		if set_to.has("walk"):
			if set_to.walk:
				out.erase(c)   # 改写成能走的：前面的都不算（地图边界除外，blocked_grid 也这样）
				if not root.camera_rect.has_point(c): _add(out, c, "地图边界", "")
			else:
				_add(out, c, "改写·走路", root.tile_id(walk_layer, c))
	return out


static func _add(out: Dictionary, c: Vector2i, kind: String, detail: String) -> void:
	if not out.has(c): out[c] = []
	for e in out[c]:
		if e[0] == kind and e[1] == detail: return
	out[c].append([kind, detail])


## 布局里这一格是什么（tools/art/map_grid/layouts/<图>.json 的 codes 名字），给报告看；农场没有布局为空。
static func _layout(map_id: String) -> Dictionary:
	var path := "res://tools/art/map_grid/layouts/%s.json" % map_id
	var out := {}
	if not FileAccess.file_exists(path): return out
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary: return out
	var rows: Array = d.get("rows", [])
	var codes: Dictionary = d.get("codes", {})
	for y in rows.size():
		var r := str(rows[y])
		for x in r.length():
			out[Vector2i(x, y)] = str(codes.get(r[x], {}).get("name", r[x]))
	return out


## 墙身、屋顶层画了图块的格（画面上是墙、屋顶）；贴地层按格铺的山岩顶面、洞里岩体、惊蛰宫遗址的旧石基
## （art_fill.gd，画面上是一块凸起、带深色边线和厚边的岩石或石基）。
const ROCK_FILLS := ["rock_top.png", "cave_rock.png", "ruin_floor.png"]
static func _wall_cells(root: Node) -> Dictionary:
	var out := {}
	for n in [root.BUILD, root.FRONT]:
		if root.has_node(n):
			for c in (root.get_node(n) as TileMapLayer).get_used_cells(): out[c] = true
	for n in [root.DECAL, root.DOCK]:
		if not root.has_node(n): continue
		for f in root.get_node(n).get_children():
			var tex = f.get("texture") if f.get("cells") is PackedVector2Array else null
			if tex is Texture2D and ROCK_FILLS.has(tex.resource_path.get_file()):
				for c in f.cells: out[Vector2i(c)] = true
	# 云隐温泉另画的地面（onsen_ground.gd）：硫磺沉积、钙华池边、泉池各一层，带边线，看得出是另一块地（“泛黄”只是能走的地调黄，不算）
	for n in root.get_children():
		if n.get("layers") is Array and String(n.name) == "美术_温泉地面":
			for l in n.layers:
				if str(l.get("name", "")) == "泛黄": continue
				for c in l.get("cells", PackedVector2Array()): out[Vector2i(c)] = true
	return out


## 摆设、最前层所有看得见的精灵，按它盖到的格分桶：{格: [[精灵, 世界→图片像素的变换, 图, 区域]]}。
static func sprite_buckets(root: Node, layers: Array) -> Dictionary:
	return _sprite_buckets(root, layers)


static func _sprite_buckets(root: Node, layers: Array) -> Dictionary:
	var out := {}
	var list := []
	for n in layers:
		if root.has_node(n): _collect(root.get_node(n), list)
	for s in list:
		add_sprite(out, s, root)
	return out


## 把一个精灵（或石垣横条）按它盖到的格加进分桶（出图脚本补树时一棵棵加，见 build_map_art.gd 的 _bare_wild_trees）。
static func add_sprite(out: Dictionary, s: Node, root: Node) -> void:
	if not s is Sprite2D:
		# 石垣横条（art_strip.gd）：position 是左下角，往右 length_px、往上图高（都按 1/4），横条图整条不透明，按矩形算
		var h: float = s.texture.get_height() * 0.25
		var strip := Rect2(_xf(s, root).origin - Vector2(0, h), Vector2(float(s.length_px) * 0.25, h))
		for y in range(floori(strip.position.y / T), floori(strip.end.y / T) + 1):
			for x in range(floori(strip.position.x / T), floori(strip.end.x / T) + 1):
				var c := Vector2i(x, y)
				if not out.has(c): out[c] = []
				out[c].append([null, strip])
		return
	var img := _image(s.texture)
	if img == null: return
	var xf := _xf(s, root)
	var r: Rect2 = s.get_rect()
	var box := (xf * r)
	var inv := xf.affine_inverse()
	for y in range(floori(box.position.y / T), floori(box.end.y / T) + 1):
		for x in range(floori(box.position.x / T), floori(box.end.x / T) + 1):
			var c := Vector2i(x, y)
			if not out.has(c): out[c] = []
			out[c].append([s, inv, img, r])


static func _collect(n: Node, list: Array) -> void:
	if n is CanvasItem and not n.visible: return
	if n is Sprite2D and n.texture != null and n.modulate.a > 0.2 and n.self_modulate.a > 0.2:
		list.append(n)
	elif n is Node2D and n.get("length_px") != null and n.get("texture") is Texture2D:
		list.append(n)
	for ch in n.get_children(): _collect(ch, list)


static func _xf(n: Node, root: Node) -> Transform2D:
	var t := Transform2D.IDENTITY
	while n != null and n != root:
		if n is Node2D: t = n.transform * t
		n = n.get_parent()
	return t


static func _image(tex: Texture2D) -> Image:
	var path := tex.resource_path
	if path == "" : return null
	if _images.has(path): return _images[path]
	var img := Image.load_from_file(ProjectSettings.globalize_path(path)) if path.ends_with(".png") else null
	if img != null and img.is_compressed(): img.decompress()
	_images[path] = img
	return img


## 这一格画面上被不透明像素盖住几成（8×8 取样）。
static func cover_of(c: Vector2i, buckets: Dictionary) -> float:
	return _cover(c, buckets.get(c, []))


static func _cover(c: Vector2i, sprites: Array) -> float:
	if sprites.is_empty(): return 0.0
	var hit := 0
	for j in SAMPLES:
		for i in SAMPLES:
			var p := (Vector2(c) + Vector2((i + 0.5) / SAMPLES, (j + 0.5) / SAMPLES)) * T
			for e in sprites:
				if _alpha(e, p) >= 0.5:
					hit += 1
					break
	return float(hit) / float(SAMPLES * SAMPLES)


static func _alpha(e: Array, p: Vector2) -> float:
	if e[0] == null: return 1.0 if (e[1] as Rect2).has_point(p) else 0.0
	var s: Sprite2D = e[0]
	var r: Rect2 = e[3]
	var l: Vector2 = e[1] * p
	if not r.has_point(l): return 0.0
	var img: Image = e[2]
	var px := l - r.position
	var x := int(px.x)
	var y := int(px.y)
	if s.flip_h: x = int(r.size.x) - 1 - x
	if s.flip_v: y = int(r.size.y) - 1 - y
	if s.region_enabled:
		x += int(s.region_rect.position.x)
		y += int(s.region_rect.position.y)
	elif s.hframes > 1 or s.vframes > 1:
		x += int(r.size.x) * (s.frame % s.hframes)
		y += int(r.size.y) * (s.frame / s.hframes)
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height(): return 0.0
	return img.get_pixel(x, y).a * s.modulate.a * s.self_modulate.a
