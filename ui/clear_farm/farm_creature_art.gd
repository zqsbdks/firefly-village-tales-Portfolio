extends RefCounted
## 果树、牲畜、宠物的图（2026-11-11，主管定：全部换成最新版）。只管取图和画，不碰玩法；图不在时调用方照旧画色块。
## 素材都在 assets/items/（处理索引 assets/items/index.json，做法见 art_work/items_20261108/README.md），每格 64 源像素，世界尺寸 = 像素 ÷ 4：
## - 果树 ftree_stages/<编号>_stages_<n>_map_<sprout|sapling|young|young_winter|stump>.png、
##   ftree_seasons/<编号>_seasons_<n>_map_<spring|summer|autumn|winter>.png（落叶树四季）或 map_<normal|snow>.png（常绿树平时、盖雪）；
##   编号取物品总表里树苗的 tree_art。结果不画“结满果子”的树：程序把水果图标贴在树冠上，结一个多一个（美术标准 §24）。
## - 牲畜、宠物：物品总表 livestock、pets 每种的 art：walk 是 4×4（行依次朝下、朝上、朝左、朝右，每行 4 帧），act 是两行动作（每行 4 格），
##   格子大小在 walk_cell、act_cell。牲畜的运行编号只有鸡、牛、羊三种（LIVESTOCK）；宠物存档里只记猫狗、不记品种，先都用开局可选的三花猫、柴犬（PET_BREED）。

const Ruler = preload("res://ui/components/outdoor_scale.gd")
const Catalog := preload("res://runtime/item_catalog.gd")
const MapObject := preload("res://tools/art/map_format/map_object.gd")
const ITEMS := "res://assets/items/"
const PIXEL := 0.25
const LIVESTOCK := {"chicken": "鸡", "cow": "奶牛", "sheep": "绵羊"}
const PET_BREED := {"cat": "三花猫", "dog": "柴犬"}
const SHADOW := Color(0.05, 0.12, 0.08, 0.25)
## 果子贴在树冠上的位置（相对树图的宽高，原点在树脚）和大小（世界单位，约三分之一格）。
const FRUIT_SPOTS := [Vector2(-0.2, -0.6), Vector2(0.18, -0.68), Vector2(0.0, -0.46)]
const FRUIT_SIZE := 6.0

static var _tex := {}
static var _tree_prefix := {}
static var _art := {}


static func _load(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if path != "" and ResourceLoader.exists(path) else null
	return _tex[path]


## 果子的运行编号 → 树图编号（如 "ftree_01"）；没有返回空字符串。
static func _prefix(species: String) -> String:
	if _tree_prefix.is_empty():
		var items: Dictionary = Catalog.doc().get("items", {})
		for key in items:
			var e: Dictionary = items[key]
			if str(e.get("cls", "")) != "sapling" or not items.has(str(e.get("grows", ""))): continue
			_tree_prefix[str(items[e.grows].get("rid", ""))] = str(e.get("tree_art", "")).trim_suffix("_stages")
		_tree_prefix[""] = ""
	return str(_tree_prefix.get(species, ""))


static func _find(dir: String, prefix: String, kind: String, use: String) -> Texture2D:
	for n in range(1, 7):
		var tex := _load(ITEMS + "%s/%s_%s_%d_map_%s.png" % [dir, prefix, kind, n, use])
		if tex != null: return tex
	return null


## 这种果树砍倒后的树桩图（ftree_stages 的 map_stump）；没有返回 null。
static func stump_texture(species: String) -> Texture2D:
	var prefix := _prefix(species)
	return null if prefix == "" else _find("ftree_stages", prefix, "stages", "stump")


## 这棵果树现在的图：grown 是长了几成（0～1，1 是长成），season 是当季。没有图返回 null。
static func tree_texture(species: String, grown: float, season: String) -> Texture2D:
	var prefix := _prefix(species)
	if prefix == "": return null
	if grown >= 1.0:
		var tex := _find("ftree_seasons", prefix, "seasons", season)
		if tex == null: tex = _find("ftree_seasons", prefix, "seasons", "snow" if season == "winter" else "normal")
		return tex
	if grown >= 0.66:
		var young := _find("ftree_stages", prefix, "stages", "young_winter") if season == "winter" else null
		return young if young != null else _find("ftree_stages", prefix, "stages", "young")
	return _find("ftree_stages", prefix, "stages", "sapling" if grown >= 0.33 else "sprout")


static func tree_pixel_scale(tex: Texture2D, grown: float) -> float:
	var model := "mature" if grown >= 1.0 else ("young" if grown >= 0.66 else ("sapling" if grown >= 0.33 else "sprout"))
	return Ruler.texture_scale(tex,model)

## 画一棵果树（树脚在 canvas 原点），fruit 个果子贴在树冠上；fruit_icon 是这种水果的图标。画了返回 true。
static func draw_tree(canvas: CanvasItem, species: String, grown: float, season: String, fruit: int, fruit_icon: Texture2D) -> bool:
	var tex := tree_texture(species, grown, season)
	if tex == null: return false
	var pixel := tree_pixel_scale(tex,grown)
	var size := tex.get_size() * pixel
	_shadow(canvas, Vector2(0, -1), size.x * 0.55, 7.0 if grown >= 0.66 else 2.5)
	# 2026-11-15：按图里的树根摆（MapObject.root_of，同野树），原来按画布底边正中，有的图树根不在正中、底下留了空
	var top_left := -MapObject.root_of(tex) * pixel
	canvas.draw_texture_rect(tex, Rect2(top_left, size), false)
	var shift := top_left - Vector2(-size.x / 2.0, -size.y)  # 果子位置原来按底边正中算，跟着挪
	if fruit_icon != null and grown >= 1.0:
		for i in mini(fruit, FRUIT_SPOTS.size()):
			var at: Vector2 = FRUIT_SPOTS[i] * size + shift
			canvas.draw_texture_rect(fruit_icon, Rect2(at - Vector2(FRUIT_SIZE, FRUIT_SIZE) / 2.0, Vector2(FRUIT_SIZE, FRUIT_SIZE)), false)
	return true


static func _sheet(table: String, name: String) -> Dictionary:
	var key := table + "|" + name
	if not _art.has(key):
		var a: Dictionary = Catalog.doc().get(table, {}).get(name, {}).get("art", {})
		var out := {}
		for kind in ["walk", "act"]:
			var tex := _load("res://" + str(a.get(kind, "")))
			var cell: Array = a.get(kind + "_cell", [])
			if tex != null and cell.size() == 2:
				out[kind] = tex
				out[kind + "_cell"] = Vector2(cell[0], cell[1])
		if table == "pets" or name == LIVESTOCK.chicken:
			out["target"] = Ruler.frame_tiles("pet" if table == "pets" else "chicken")
		_art[key] = out if out.has("walk") else {}
	return _art[key]


## 牲畜（运行编号 chicken、cow、sheep）的图表：{walk, walk_cell, act, act_cell}；没有返回空。
static func animal(species: String) -> Dictionary:
	return _sheet("livestock", str(LIVESTOCK.get(species, "")))


## 宠物（cat、dog）的图表，同上。
static func pet(kind: String) -> Dictionary:
	return _sheet("pets", str(PET_BREED.get(kind, "")))


## 每帧去透明边后等比装进定稿框，脚底对齐。其它牲畜沿用原帧及锚点。
static func _source(art: Dictionary, kind: String, col: int, row: int) -> Rect2i:
	if not art.has(kind): return Rect2i()
	var cell := Vector2i(art[kind + "_cell"])
	var region := Rect2i(Vector2i(col,row) * cell,cell)
	if art.has("target"):
		var used := Ruler.bounds(art[kind],region)
		return Rect2i(region.position + used.position,used.size)
	return region

static func cell_size(art: Dictionary, kind: String = "walk", col := 0, row := 0) -> Vector2:
	var extent := Vector2(_source(art,kind,col,row).size)
	return extent * (Ruler.fit(extent, art.target) if art.has("target") else PIXEL)

static func footprint(foot: Vector2, extent: Vector2) -> Rect2:
	var depth := extent.y * 0.35
	return Rect2(foot - Vector2(extent.x * 0.5, depth),Vector2(extent.x, depth))

static func draw_cell(canvas: CanvasItem, art: Dictionary, kind: String, col: int, row: int, foot: Vector2, flip: bool = false, shadow: bool = true) -> void:
	if not art.has(kind): kind = "walk"
	var src := _source(art,kind,col,row)
	var size := cell_size(art,kind,col,row)
	if shadow: _shadow(canvas, foot, size.x * 0.6, 2.2)
	if flip: canvas.draw_set_transform(Vector2(foot.x * 2.0, 0), 0.0, Vector2(-1, 1))
	canvas.draw_texture_rect_region(art[kind], Rect2(foot + Vector2(-size.x / 2.0, -size.y), size), src)
	if flip: canvas.draw_set_transform(Vector2.ZERO)


static func _shadow(canvas: CanvasItem, at: Vector2, width: float, height: float) -> void:
	canvas.draw_set_transform(at, 0.0, Vector2(1.0, height / maxf(width, 0.01)))
	canvas.draw_circle(Vector2.ZERO, width / 2.0, SHADOW)
	canvas.draw_set_transform(Vector2.ZERO)
