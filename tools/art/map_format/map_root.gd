@tool
extends Node2D
## 图块版地图的根节点：整张地图的属性在这里；各层是固定名字的子节点，排在前面的先画（见 地图格式.md）。
## 查询：cell_info 一格的全部属性，blocked_grid 挡路表，fingerprint 地图指纹（算法同正式游戏）。
## 改动：set_season 换季，apply_patch / remove_patch 补丁，place_floor / till / place_object / remove_object 玩家改动
## （export_changes / apply_changes 进出存档，不写进地图文件）。查看：编辑器里勾 show_data，游戏里 set_debug。

signal map_changed

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const MapObject := preload("res://tools/art/map_format/map_object.gd")
const DecorBatch := preload("res://tools/art/map_format/decor_batch.gd")
## 走不到的装饰合批（2026-11-22，见 docs/systems/地图格式.md）：只合这几类背景装饰
const BATCH_PREFIXES := ["美术_林子", "美术_林缘灌木", "美术_灌木", "美术_小草"]
const SWAY_SHADER := preload("res://tools/art/map_format/tree_sway.gdshader")
## 背景装饰的规则表（config/decor_rules.json）：摆设层里没涂 block 的东西按它的默认值挡路（2026-11-15）。
const MapRules := preload("res://runtime/map_rules.gd")

const GROUND := "地面"
const FLOOR := "玩家地砖"
const TILLED := "耕地"
const CLIFF := "高台"
const DOCK := "桥码头"
const SHADOW := "阴影"
const DECAL := "贴地"
const BUILD := "墙身"
const WORLD := "摆设"
const PLACED := "摆设/玩家放置"
const FRONT := "屋顶"
const TOP := "最前"
const PROPS := "属性"
const AREA := "区域"
const ROOM := "房间"
const MARK := "标记"
const POINTS := "点位"
const TRIGGERS := "触发点"
const DATA_NODES := [PROPS, AREA, ROOM, MARK, POINTS, TRIGGERS]
const DATA_ALPHA := {PROPS: 0.5, AREA: 0.2, ROOM: 0.6, MARK: 1.0, POINTS: 1.0, TRIGGERS: 1.0}
## 补丁里图块层的名字 → 原图里那一层；节点层里的东西加进原图同名的层。
const PATCH_TILES := {"地面数据": "地面/地面数据", "墙身": BUILD, "屋顶": FRONT, "区域": AREA, "房间": ROOM, "标记": MARK,
	"改写·走路": "属性/改写·走路", "改写·用途": "属性/改写·用途", "改写·声音": "属性/改写·声音", "改写·刷新": "属性/改写·刷新"}
const PATCH_NODES := [DOCK, SHADOW, DECAL, WORLD, POINTS, TRIGGERS]
## 属性改写里的键 → cell_info 里的名字。
const INFO_KEYS := {"walk": "能走", "till": "能耕", "place": "能放置", "build": "能盖房", "step": "脚步声", "spawn": "刷新"}

@export var map_id := ""
@export var map_name := ""
## 在屋里（不下雨，暂定）。
@export var indoor := false
## 下雨下雪会落在这张图上。
@export var weather := true
@export var music := ""
@export var size := Vector2i(110, 86)
## 镜头能移到哪（格），也是能走的范围。
@export var camera_rect := Rect2i(0, 0, 110, 86)
## 整张地图的开关：关着时只有属性改写里标了“可耕 / 可放置 / 可盖房”的格才行（商店街都关着，农场打开）。
@export var allow_till := false
@export var allow_place := false
@export var allow_build := false
## 摆设层里没涂 block 的装饰按背景规则表（config/decor_rules.json）的默认值挡路（2026-11-15）。正式世界的地图都开着；
## 退出世界的旧样例图（村中心 C、旧测试农场）关着，保持它们原来自己涂的挡路。
@export var decor_rules := true
## 屋里每个墙纸区、地板区当前用的墙纸、地板（区名 → 种类 id，见 map_defs.gd 的 WALLPAPERS、INDOOR_FLOORS）。
## 玩家换过的存进存档（export_changes 的 rooms），地图文件里是默认的。
@export var room_styles := {}
## 编辑器里显示数据层（地面数据半透明，属性、区域、房间、标记、点位、触发点）。不勾时数据层透明但照样能画。
@export var show_data := false:
	set(v):
		show_data = v
		_apply_data_visibility()

var season := "spring"
var _debug := false
var _patches := {}
var _removed := {}
## 游戏加载时设：调一次返回整张图人能站的格（PackedByteArray，size.x × size.y，1 = 玩家或村民能站）。设了才合批；
## 编辑器、出图工具、测试直接开场景时不合批。
var batch_reach := Callable()
var _reach := PackedByteArray()
## 合进批里的装饰各自挡的格：[{name, cells, batch, hidden}]（合批前用 object_cells 算好，挡路表、格子属性照算）
var _batched_cells: Array = []
var _overlay: Node2D


func _ready() -> void:
	_apply_data_visibility()
	if Engine.is_editor_hint(): return
	if get_node_or_null(WORLD) == null: return  # 没有摆设层的图（只有地面数据的小图）不用对位
	if indoor:
		for fixture in get_node(WORLD).get_children():
			if fixture.get_script() == MapObject: fixture.fit_fixture()
	else:
		_fit_wild_trees()
		if batch_reach.is_valid():
			_reach = batch_reach.call()
			_batch_decor(get_node(WORLD), true)
			_batch_decor(get_node(DECAL), false)


## 合批：摆设层里能合的装饰，按“同一行（脚底 y）+ 同样的层级、光照遮罩”分组，每组并成一个 DecorBatch 节点，放在组里第一件原来的位置。
## sorted：摆设层按 y 排序（同一行才能并，要看人走不走得到）；贴地层按先后顺序画在人下面（整层算一行，不看走不走得到）。
func _batch_decor(world: Node, sorted: bool) -> void:
	var groups := {}
	var mats := {}
	# 能拿掉的东西（能砍的树、倒木落石、采集点……有 item_id 的）占的格，拿掉以后人就能站，也算能站
	var later := {}
	for o in objects():
		if o.item_id != "":
			for c in o.block_cells(): later[c] = true
			later[o.foot_cell()] = true
	# 同一行（y 相同）的东西按先后顺序画。一件要并进已有的组，组里第一件之后、同一行里排在它前面又和它重叠的别的东西，
	# 原来盖在它下面、合批后会跑到它上面——这种情况另起一组（每组只记夹进来的东西的合并框，偏保守，快）。
	var seg := {}
	var open := {}   # 行 → [[组, 组里第一件之后夹进来的别的东西的合并框]]
	for o in world.get_children():
		if not (o is CanvasItem): continue
		var y: float = (o.position.y if o is Node2D else INF) if sorted else 0.0
		var row: Array = open.get_or_add(y, [])
		var rect := _draw_rect(o)
		var b: Node2D = null
		var key := ""
		if _batchable(o, later if sorted else {}, sorted):
			var spring: String = str(o.get_meta("spring_texture")) if o.has_meta("spring_texture") else o.texture.resource_path
			var base_key := "%s|%s|%d|%d|%s|%d|%d" % [str(o.position.y) if sorted else "", spring, o.material.get_instance_id() if o.material != null else 0, o.z_index, o.z_as_relative, o.light_mask, o.visibility_layer]
			key = "%s#%d" % [base_key, int(seg.get(base_key, 0))]
			b = groups.get(key)
			if b != null:
				for g in row:
					if g[0] == b and g[1] != null and g[1].intersects(rect):
						b = null
						break
				if b == null:
					seg[base_key] = int(seg.get(base_key, 0)) + 1
					key = "%s#%d" % [base_key, int(seg[base_key])]
		# 这一件对同一行别的组来说是“夹在中间的东西”
		for g in row:
			if g[0] != b: g[1] = rect if g[1] == null else g[1].merge(rect)
		if key == "": continue
		if b == null:
			b = DecorBatch.new()
			if o.material != null:
				# 摇树着色器：同一份材质复制一份打开 batched，相位改由实例自带数据传原来那件的位置
				if not mats.has(o.material): mats[o.material] = o.material.duplicate(); mats[o.material].set_shader_parameter("batched", true)
				b.material = mats[o.material]
			b.name = "合批_%d" % groups.size()
			b.position = Vector2(0.0, o.position.y)
			b.z_index = o.z_index
			b.z_as_relative = o.z_as_relative
			b.light_mask = o.light_mask
			b.visibility_layer = o.visibility_layer
			world.add_child(b)
			world.move_child(b, o.get_index())
			groups[key] = b
			row.append([b, null])
		_batched_cells.append({"name": String(o.name), "cells": object_cells(o) if sorted else [], "batch": b, "hidden": false})
		b.add_sprite(o)
		world.remove_child(o)
		o.free()
	for b in groups.values(): b.rebuild()


## 一件东西画出来大概占哪（排先后用）：精灵按目标框，别的不知道多大，当作整张图。
func _draw_rect(o: CanvasItem) -> Rect2:
	if o is Sprite2D and o.texture != null:
		var local: Rect2 = o.get_rect()
		return Rect2(o.position + local.position * o.scale, local.size * o.scale).abs()
	return Rect2(-1e6, -1e6, 2e6, 2e6)


## 能不能合：纯装饰（没有 item_id）、不变淡、不掉叶子、没有子节点、材质只能是摇树着色器、没有旋转分帧取框、不是要按型号缩放的设施；
## 摆设层的还要画出来的框放大一圈（左右 1 格、上 0.5 格、下 2.5 格，人站在下面几格时身子会盖到它）以内没有人能站的格。
func _batchable(o: Node, later: Dictionary, sorted: bool) -> bool:
	if not (o is Sprite2D) or not o.visible or o.texture == null or o.get_child_count() > 0: return false
	if o.get_script() != MapObject and (sorted or o.get_script() != null): return false
	var n := String(o.name)
	if not BATCH_PREFIXES.any(func(p): return n.begins_with(p)): return false
	if o.get_script() == MapObject and (o.item_id != "" or o.fade_rect.has_area() or not o.leaves.is_empty()): return false
	if o.material != null and not (o.material is ShaderMaterial and o.material.shader == SWAY_SHADER): return false
	if o.region_enabled or o.hframes != 1 or o.vframes != 1 or o.rotation != 0.0 or o.skew != 0.0: return false
	if o.texture_filter != CanvasItem.TEXTURE_FILTER_PARENT_NODE or o.texture_repeat != CanvasItem.TEXTURE_REPEAT_PARENT_NODE: return false
	if MapObject.FIXTURE_MODELS.has(o.texture.resource_path.get_file().get_basename()): return false
	for m in o.get_meta_list():
		if m != "spring_texture": return false
	if not sorted: return true
	# 人在能站的格里随便站：脚在 (x, y) 时身子约占 x±8、y-30～y，手里工具、头上冒泡再多留一点
	var r := _draw_rect(o).grow_individual(16.0, 8.0, 16.0, 40.0)
	for cy in range(floori(r.position.y / Defs.TILE), floori(r.end.y / Defs.TILE) + 1):
		for cx in range(floori(r.position.x / Defs.TILE), floori(r.end.x / Defs.TILE) + 1):
			if later.has(Vector2i(cx, cy)) or (cx >= 0 and cy >= 0 and cx < size.x and cy < size.y and _reach[cy * size.x + cx] == 1): return false
	return true


## 在原碰撞格内错开树冠。阴影跟树脚走；地图树的编号及其存档位置仍由原格决定。
func _fit_wild_trees() -> void:
	var moves: Dictionary = preload("res://config/wild_tree_positions.json").data.get(map_id,{})
	var shadows := {}
	for tree in get_node(WORLD).get_children():
		if tree.get_script() != MapObject: continue
		if not str(tree.item_id).begins_with("wild_tree_"):
			tree.fit_fixture()
			continue
		var old := Vector2i(tree.position)
		var at: Array = moves.get("%d,%d" % [old.x,old.y],[])
		if not at.is_empty(): tree.position = Vector2(at[0],at[1])
		MapObject.anchor_tree(tree)
		shadows[old] = tree
	var shade = get_node_or_null(SHADOW + "/美术_影子")
	if shadows.is_empty() or shade == null: return
	var shapes: PackedVector4Array = shade.shapes
	for i in shapes.size():
		var v := shapes[i]
		if not is_equal_approx(v.w,7.0): continue
		var tree: Sprite2D = shadows.get(Vector2i(roundi(v.x),roundi(v.y+2)))
		if tree != null:
			shapes[i] = Vector4(tree.position.x,tree.position.y-2,tree.texture.get_width()*tree.scale.x*0.275,v.w)
	shade.shapes = shapes


# ---------- 查询 ----------

func ground() -> Node:
	return get_node(GROUND)


func in_map(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y


## 一格的全部属性：地面类型的默认值 → 整张地图的开关 → 墙身、物件挡路 → 属性改写（最后算，盖过前面的）。
func cell_info(c: Vector2i) -> Dictionary:
	var g: Dictionary = ground().type_at(c)
	if g.is_empty() and in_map(c):
		g = Defs.GROUND[0]
	var info := {"格": c, "地面": g.get("name", "地图外"), "能走": bool(g.get("walk", false)) and camera_rect.has_point(c),
		"能耕": allow_till and bool(g.get("till", false)), "能放置": allow_place and bool(g.get("place", false)),
		"能盖房": allow_build and bool(g.get("build", false)), "能钓鱼": bool(g.get("fish", false)), "水域": g.get("water", ""),
		"脚步声": g.get("step", ""), "刷新": true, "区域": "", "墙纸区": "", "地板区": "", "标记": "", "地砖": "", "已耕": false,
		"已浇水": false, "墙身": false, "物件": [], "触发": [], "点位": []}
	var fl: Dictionary = get_node(FLOOR).type_at(c)
	if not fl.is_empty():
		info["地砖"] = fl.name
		info["脚步声"] = fl.step
	var soil: Dictionary = get_node(TILLED).type_at(c)
	info["已耕"] = not soil.is_empty()
	info["已浇水"] = soil.get("id", "") == "tilled_wet"
	if tile_bool(get_node(BUILD), c, "block"):
		info["墙身"] = true
		info["能走"] = false
	if has_node(CLIFF) and get_node(CLIFF).blocked_cells().has(c):
		info["墙身"] = true
		info["能走"] = false
	for o in objects():
		if object_cells(o).has(c):
			info["能走"] = false
			info["物件"].append(String(o.name) + ("（%s）" % o.item_id if o.item_id != "" else "（装饰）"))
	for e in _batched_cells:
		if not e.hidden and e.cells.has(c):
			info["能走"] = false
			info["物件"].append(String(e.name) + "（装饰）")
	for ln in Defs.OVERRIDE_LAYERS:
		var id := tile_id(get_node(PROPS + "/" + ln), c)
		if id != "":
			var set_to: Dictionary = Defs.override_def(id).get("set", {})
			for k in set_to:
				info[INFO_KEYS[k]] = set_to[k]
	var area := tile_id(get_node(AREA), c)
	if area != "":
		info["区域"] = Defs.AREAS[Defs.find(Defs.AREAS, area)].name
	var room := tile_id(get_node(ROOM), c)
	if room != "":
		info["墙纸区" if room.begins_with("wall") else "地板区"] = Defs.ROOMS[Defs.find(Defs.ROOMS, room)].name
	var mark := tile_id(get_node(MARK), c)
	if mark != "":
		info["标记"] = Defs.MARKERS[Defs.find(Defs.MARKERS, mark)].name
	for t in get_node(TRIGGERS).get_children():
		if t.cells().has(c):
			info["触发"].append({"种类": t.kind, "去哪张图": t.target_map, "到哪个点": t.target_point, "文字": t.text})
	for p in get_node(POINTS).get_children():
		if Vector2i((p.position / Defs.TILE).floor()) == c:
			info["点位"].append("%s·%s" % [p.kind, p.point_name])
	# 一格只能有一种铺面（星露谷：木头小径上不能再铺鹅卵石小径）：软地面上、还没铺地砖也没耕过的格才能铺路、锄地。
	info["能铺路"] = info["能走"] and bool(g.get("soft", false)) and info["地砖"] == "" and not info["已耕"]
	return info


## 脚下这一格的地面（游戏里走路放脚步声用，2026-11-15）：只算 cell_info 里的“脚步声、地砖、区域、地板区”，算法相同。
## cell_info 还要把整张图的摆设逐件算挡哪几格（蝉时雨森林约 9 毫秒），原来每踩一步调一次，走着走着就卡一下。
func surface_info(c: Vector2i) -> Dictionary:
	var g: Dictionary = ground().type_at(c)
	if g.is_empty() and in_map(c):
		g = Defs.GROUND[0]
	var info := {"脚步声": g.get("step", ""), "地砖": "", "区域": "", "地板区": ""}
	var fl: Dictionary = get_node(FLOOR).type_at(c)
	if not fl.is_empty():
		info["地砖"] = fl.name
		info["脚步声"] = fl.step
	for ln in Defs.OVERRIDE_LAYERS:
		var id := tile_id(get_node(PROPS + "/" + ln), c)
		if id != "":
			var set_to: Dictionary = Defs.override_def(id).get("set", {})
			if set_to.has("step"):
				info["脚步声"] = set_to.step
	var area := tile_id(get_node(AREA), c)
	if area != "":
		info["区域"] = Defs.AREAS[Defs.find(Defs.AREAS, area)].name
	var room := tile_id(get_node(ROOM), c)
	if room != "" and not room.begins_with("wall"):
		info["地板区"] = Defs.ROOMS[Defs.find(Defs.ROOMS, room)].name
	return info


## 挡路表（每格 1 挡、0 能走），和 cell_info 的“能走”算法相同，整张一起算。
func blocked_grid() -> PackedByteArray:
	var W := size.x
	var H := size.y
	var out := PackedByteArray()
	out.resize(W * H)
	var data: TileMapLayer = ground().data_layer()
	var t: Array = ground().types()
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			var walk := true
			if data.get_cell_source_id(c) >= 0:
				var i := Defs.index_of(data.get_cell_atlas_coords(c))
				if i < t.size():
					walk = t[i].walk
			out[y * W + x] = 0 if walk and camera_rect.has_point(c) else 1
	var build: TileMapLayer = get_node(BUILD)
	for c in build.get_used_cells():
		if in_map(c) and tile_bool(build, c, "block"):
			out[c.y * W + c.x] = 1
	if has_node(CLIFF):
		for c in get_node(CLIFF).blocked_cells():
			if in_map(c):
				out[c.y * W + c.x] = 1
	for o in objects():
		for c in object_cells(o):
			if in_map(c):
				out[c.y * W + c.x] = 1
	for e in _batched_cells:
		if e.hidden: continue
		for c in e.cells:
			if in_map(c):
				out[c.y * W + c.x] = 1
	var walk_layer: TileMapLayer = get_node(PROPS + "/改写·走路")
	for c in walk_layer.get_used_cells():
		if in_map(c):
			var set_to: Dictionary = Defs.override_def(tile_id(walk_layer, c)).get("set", {})
			if set_to.has("walk"):
				out[c.y * W + c.x] = 0 if set_to.walk and camera_rect.has_point(c) else 1
	return out


## 场景里实际摆着可砍野树（wild_tree_*）的脚底格（按 y*W+x 排好）：布局里同片树丛边缘未摆树、只算走道边空草地的格子不列入。
func wild_tree_cells() -> PackedInt32Array:
	var W := size.x
	var H := size.y
	var seen := {}
	var cells: Array[int] = []
	for o in objects():
		if o.get_script() == MapObject and str(o.item_id).begins_with("wild_tree_"):
			var fc: Vector2i = o.foot_cell()
			if fc.x >= 0 and fc.y >= 0 and fc.x < W and fc.y < H:
				var idx := fc.y * W + fc.x
				if not seen.has(idx):
					seen[idx] = true
					cells.append(idx)
	cells.sort()
	return PackedInt32Array(cells)


## 能耕的格（每格 1 能耕），整张一起算：地面类型和整张地图的开关，再按“改写·用途”盖过；挡路的格不能耕。
## 正式游戏的农场按它定哪些格能开垦（runtime/clear_farm_map.gd）。
func till_grid() -> PackedByteArray:
	var W := size.x
	var out := PackedByteArray()
	out.resize(W * size.y)
	var data: TileMapLayer = ground().data_layer()
	var t: Array = ground().types()
	for y in size.y:
		for x in W:
			var c := Vector2i(x, y)
			var g: Dictionary = Defs.GROUND[0]
			if data.get_cell_source_id(c) >= 0:
				g = t[Defs.index_of(data.get_cell_atlas_coords(c))]
			out[y * W + x] = 1 if allow_till and g.till else 0
	var use: TileMapLayer = get_node(PROPS + "/改写·用途")
	for c in use.get_used_cells():
		if in_map(c):
			var set_to: Dictionary = Defs.override_def(tile_id(use, c)).get("set", {})
			if set_to.has("till"):
				out[c.y * W + c.x] = 1 if set_to.till else 0
	var blocked := blocked_grid()
	for i in out.size():
		if blocked[i] == 1:
			out[i] = 0
	return out


## 能耕或能放置的格（玩家能在这格留下改动），整张一起算。
func _use_grid() -> PackedByteArray:
	var W := size.x
	var till := PackedByteArray()
	till.resize(W * size.y)
	var place := till.duplicate()
	var data: TileMapLayer = ground().data_layer()
	var t: Array = ground().types()
	for y in size.y:
		for x in W:
			var c := Vector2i(x, y)
			var g: Dictionary = Defs.GROUND[0]
			if data.get_cell_source_id(c) >= 0:
				g = t[Defs.index_of(data.get_cell_atlas_coords(c))]
			till[y * W + x] = 1 if allow_till and g.till else 0
			place[y * W + x] = 1 if allow_place and g.place else 0
	var use: TileMapLayer = get_node(PROPS + "/改写·用途")
	for c in use.get_used_cells():
		if in_map(c):
			var set_to: Dictionary = Defs.override_def(tile_id(use, c)).get("set", {})
			if set_to.has("till"):
				till[c.y * W + c.x] = 1 if set_to.till else 0
			if set_to.has("place"):
				place[c.y * W + c.x] = 1 if set_to.place else 0
	for i in till.size():
		till[i] = 1 if till[i] == 1 or place[i] == 1 else 0
	return till


## 地图指纹：算法同正式游戏的 ClearMap.fingerprint()（地图编号、宽高、格子大小、逐格 0/1，取 sha256），
## 逐格那一位记“玩家能不能在这格留下改动”（能耕或能放置为 0）。地图改到存档相关的格，指纹就变，旧存档能发现。
func fingerprint() -> String:
	var use := _use_grid()
	var rows := []
	for y in size.y:
		var row := ""
		for x in size.x:
			row += "0" if use[y * size.x + x] == 1 else "1"
		rows.append(row)
	return JSON.stringify({"map_id": map_id, "width": size.x, "height": size.y, "tile_size": int(Defs.TILE), "blocked_rows": rows}).sha256_text()


## 一件东西挡哪几格（2026-11-15）：自己涂了 block 的照 block；能互动的（item_id 有值，规则在 config/world_objects.json）只看 block；
## 别的（纯装饰）按背景规则表 config/decor_rules.json 的默认值，扣掉表里这张图的特例（runtime/map_rules.gd 的 node_cells）。
## 新摆的装饰不用手涂挡路；要和默认不一样的，涂 block、在“改写·走路”层画，或者在表里记这张图的特例。
func object_cells(o: Node) -> Array[Vector2i]:
	if o.block.size != Vector2i.ZERO:
		return o.block_cells()
	if str(o.item_id).begins_with("wild_tree_"):
		return [o.foot_cell()]
	if o.item_id != "" or not decor_rules:
		return o.block_cells()
	return MapRules.node_cells(o, map_id)


func objects() -> Array:
	var out := []
	for parent in [get_node(WORLD), get_node(PLACED)]:
		for o in parent.get_children():
			if o.get_script() == MapObject and (o.visible or bool(o.get_meta("baked_in_backdrop", false))) and not _removed.has(String(o.name)):
				out.append(o)
	return out


static func tile_id(layer: TileMapLayer, c: Vector2i) -> String:
	var td := layer.get_cell_tile_data(c)
	return String(td.get_custom_data("id")) if td != null else ""


static func tile_bool(layer: TileMapLayer, c: Vector2i, key: String) -> bool:
	var td := layer.get_cell_tile_data(c)
	return td != null and layer.tile_set.get_custom_data_layer_by_name(key) >= 0 and bool(td.get_custom_data(key))


func room_style(region: String) -> String:
	return String(room_styles.get(region, ""))


## 换某个墙纸区或地板区的墙纸、地板（种类 id）。不认识的种类返回 false。
func set_room_style(region: String, style: String) -> bool:
	var table: Array = Defs.WALLPAPERS if region.begins_with("wall") else Defs.INDOOR_FLOORS
	if Defs.find(table, style) < 0:
		return false
	room_styles[region] = style
	if has_node("室内"):
		get_node("室内").queue_rebuild()
	map_changed.emit()
	return true


func markers(id: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var layer: TileMapLayer = get_node(MARK)
	for c in layer.get_used_cells():
		if tile_id(layer, c) == id:
			out.append(c)
	return out


func point(point_name: String) -> Node2D:
	for p in get_node(POINTS).get_children():
		if p.point_name == point_name:
			return p
	return null


# ---------- 季节 ----------

## 换季：凡是 .../spring/ 里的贴图（地面纹理、水岸、墙身屋顶图块图、高台套件、单件小图），有同名的 .../<季节>/ 就换上，
## 没有照用春天的。返回换了几张、缺几张。
func set_season(s: String) -> Dictionary:
	season = s
	var n := Vector2i.ZERO
	for gp in [GROUND, FLOOR, TILLED]:
		for prop in ["grass_tex", "dirt_tex", "stone_tex", "water_tex", "water_mask", "water_edge"]:
			n += _season_swap(get_node(gp), prop, s)
		if "lush_amount" in get_node(gp): get_node(gp).lush_amount = 0.0 if s == "winter" else 1.0  # 冬天雪盖住深草（地图-04）
	var ts: TileSet = get_node(BUILD).tile_set
	for i in (ts.get_source_count() if ts != null else 0):   # 色块灰盒没有墙身屋顶图块
		n += _season_swap(ts.get_source(ts.get_source_id(i)), "texture", s)
	if has_node(CLIFF):
		n += get_node(CLIFF).set_season(s)
	for cont in [GROUND, DOCK, SHADOW, DECAL, WORLD]:
		for o in get_node(cont).get_children():
			# 单件小图（Sprite2D），和自己画的按格铺纹理、横条、桥（有 texture 属性的节点，2026-11-08）。
			if o.get_script() == DecorBatch:   # 合批节点也有 texture 属性，要先认出来，换图后重排实例
				n += o.set_season(s)
			elif o.has_method("set_season"):
				n += o.set_season(s)
			elif o is CanvasItem and "texture" in o:
				n += _season_swap(o, "texture", s)
	return {"换了": n.x, "缺": n.y}


func _season_swap(obj: Object, prop: String, s: String) -> Vector2i:
	var tex = obj.get(prop)
	var key := "spring_" + prop
	var base: String = obj.get_meta(key) if obj.has_meta(key) else (tex.resource_path if tex != null else "")
	if not base.contains("/spring/"):
		return Vector2i.ZERO
	obj.set_meta(key, base)
	var path := base
	if s != "spring":
		path = base.replace("/spring/", "/%s/" % s)
	var missing := 0
	if not ResourceLoader.exists(path):
		path = base
		missing = 1
	if tex == null or tex.resource_path != path:
		obj.set(prop, load(path))
		if obj.get_script() == MapObject:
			if str(obj.item_id).begins_with("wild_tree_"): MapObject.anchor_tree(obj)
			else: obj.fit_fixture()
		if obj is CanvasItem: obj.queue_redraw()
	return Vector2i(1 - missing if s != "spring" else 0, missing)


# ---------- 补丁 ----------

## 叠上补丁（节日布置、修好的桥……）：补丁的图块层盖掉原图对应层的格，节点层里的东西复制进原图，
## erase 里列的格删掉，remove 里列的原图节点藏起来。原图文件不改；remove_patch 还原。
func apply_patch(patch: Node) -> String:
	var pname: String = patch.patch_name if patch.patch_name != "" else String(patch.name)
	if _patches.has(pname):
		return pname
	var undo := {"cells": [], "nodes": [], "hidden": []}
	for child in patch.get_children():
		var key := String(child.name)
		if child is TileMapLayer and PATCH_TILES.has(key):
			var base: TileMapLayer = get_node(PATCH_TILES[key])
			for c in child.get_used_cells():
				undo.cells.append([base, c, base.get_cell_source_id(c), base.get_cell_atlas_coords(c), base.get_cell_alternative_tile(c)])
				base.set_cell(c, child.get_cell_source_id(c), child.get_cell_atlas_coords(c), child.get_cell_alternative_tile(c))
		elif PATCH_NODES.has(key):
			var base := get_node(key)
			for n in child.get_children():
				var copy := n.duplicate()
				base.add_child(copy)
				undo.nodes.append(copy)
	for key in patch.erase:
		var base: TileMapLayer = get_node(PATCH_TILES[key])
		for c in patch.erase[key]:
			undo.cells.append([base, c, base.get_cell_source_id(c), base.get_cell_atlas_coords(c), base.get_cell_alternative_tile(c)])
			base.erase_cell(c)
	for path in patch.remove:
		var n := get_node_or_null(NodePath(path))
		if n != null and n.visible:
			n.visible = false
			undo.hidden.append(n)
		elif n == null:
			for e in _batched_cells:
				if e.name == String(path).get_file() and not e.hidden and e.batch.set_item_hidden(e.name, true):
					e.hidden = true
					undo.hidden.append(e)
	_patches[pname] = undo
	_dirty()
	return pname


func remove_patch(pname: String) -> bool:
	if not _patches.has(pname):
		return false
	var undo: Dictionary = _patches[pname]
	for i in range(undo.cells.size() - 1, -1, -1):
		var e: Array = undo.cells[i]
		var base: TileMapLayer = e[0]
		if e[2] < 0:
			base.erase_cell(e[1])
		else:
			base.set_cell(e[1], e[2], e[3], e[4])
	for n in undo.nodes:
		n.get_parent().remove_child(n)
		n.queue_free()
	for n in undo.hidden:
		if n is Dictionary:
			n.batch.set_item_hidden(n.name, false)
			n.hidden = false
		else:
			n.visible = true
	_patches.erase(pname)
	_dirty()
	return true


# ---------- 玩家改动（存档里，不进地图文件） ----------

## 一格只能有一种铺面：已经铺了地砖或耕过的格、石板地、水面都不能再铺，要先拿掉（remove_floor / untill）。
## 铺地砖、耕地会盖掉这一格上的草叶小花（贴地层），拿掉以后再露出来。
## force：试玩里用，不看整张地图的“能放置”开关（商店街关着）；读档放回时也用它。
func place_floor(c: Vector2i, id: String, force := false) -> bool:
	var i := Defs.find(Defs.FLOOR, id)
	if i < 0 or not in_map(c):
		return false
	if not cell_info(c)["能铺路"] or not _may(c, "place", force):
		return false
	get_node(FLOOR).data_layer().set_cell(c, 0, Defs.atlas_coords(i))
	_cover_decals(c, true)
	_dirty([FLOOR, TILLED])
	return true


## 这格能不能放置（或耕）：force 时只跳过整张地图的开关，地面类型自己的规定和属性改写照算（水面、桥上不能放）。
func _may(c: Vector2i, key: String, force: bool) -> bool:
	if cell_info(c)[INFO_KEYS[key]]:
		return true
	if not force:
		return false
	var g: Dictionary = ground().type_at(c)
	var v: bool = g.get(key, false)
	var use := tile_id(get_node(PROPS + "/改写·用途"), c)
	if use != "":
		var set_to: Dictionary = Defs.override_def(use).get("set", {})
		if set_to.has(key):
			v = set_to[key]
	return v


func remove_floor(c: Vector2i) -> void:
	get_node(FLOOR).data_layer().erase_cell(c)
	_cover_decals(c, false)
	_dirty([FLOOR])


## force：试玩里改地面用，不看地图开关，只要是能铺路的软地面就能耕。铺了地砖、已经耕过的格不能耕。
func till(c: Vector2i, force := false) -> bool:
	var info := cell_info(c)
	if info["地砖"] != "" or info["已耕"]:
		return false
	if not ((info["能耕"] and info["能走"]) or (force and info["能铺路"])):
		return false
	get_node(TILLED).data_layer().set_cell(c, 0, Defs.atlas_coords(0))
	_cover_decals(c, true)
	_dirty([FLOOR, TILLED])
	return true


## 浇水：干耕地变湿（换湿土贴图）；不是耕地返回 false。
func water_soil(c: Vector2i) -> bool:
	var info := cell_info(c)
	if not info["已耕"]:
		return false
	get_node(TILLED).data_layer().set_cell(c, 0, Defs.atlas_coords(Defs.find(Defs.TILLED, "tilled_wet")))
	_dirty([TILLED])
	return true


## 新的一天：湿耕地全部变回干的。
func dry_all_soil() -> void:
	var layer: TileMapLayer = get_node(TILLED).data_layer()
	for c in layer.get_used_cells():
		layer.set_cell(c, 0, Defs.atlas_coords(Defs.find(Defs.TILLED, "tilled")))
	_dirty([TILLED])


func untill(c: Vector2i) -> void:
	get_node(TILLED).data_layer().erase_cell(c)
	_cover_decals(c, false)
	_dirty([TILLED])


func _cover_decals(c: Vector2i, cover: bool) -> void:
	if not cover and (get_node(FLOOR).data_layer().get_cell_source_id(c) >= 0 or get_node(TILLED).data_layer().get_cell_source_id(c) >= 0):
		return
	for d in get_node(DECAL).get_children():
		if d is Sprite2D and Vector2i(floori(d.position.x / Defs.TILE), floori((d.position.y - 1.0) / Defs.TILE)) == c:
			d.visible = not cover
		elif d.get_script() == DecorBatch:
			d.set_cell_covered(c, cover)


## 放一件东西（挡脚下这一格）。东西和地面铺面是两层：铺了地砖、耕过的地上照样能放（星露谷：小径上能放箱子、洒水器、栅栏），
## 只是这格要能走（已经放了东西、墙、树、水面都不行），还要整张地图允许放置（force 不看这个开关，试玩和读档用）。放不了返回 null。
## 贴图由调用的系统按物品给；这里记下贴图路径，读档时照着放回。
func place_object(c: Vector2i, item_id: String, tex: Texture2D, anchor: Vector2, force := false) -> Node2D:
	if not in_map(c) or not cell_info(c)["能走"] or not _may(c, "place", force):
		return null
	var o := Sprite2D.new()
	o.set_script(MapObject)
	o.name = "放置_%d_%d" % [c.x, c.y]
	o.texture = tex
	o.centered = false
	o.offset = -anchor
	o.scale = Vector2.ONE / Defs.PPU
	o.position = (Vector2(c) + Vector2(0.5, 1.0)) * Defs.TILE
	o.item_id = item_id
	o.block = Rect2i(0, 0, 1, 1)
	get_node(PLACED).add_child(o)
	map_changed.emit()
	return o


## 拿走一件：玩家放的直接删；原图里的只有能互动的（有物品编号）才能拿走（砍树、敲石头），记进存档。
func remove_object(oname: String) -> bool:
	var placed := get_node(PLACED).get_node_or_null(NodePath(oname))
	if placed != null:
		placed.get_parent().remove_child(placed)
		placed.queue_free()
		map_changed.emit()
		return true
	var o := get_node(WORLD).get_node_or_null(NodePath(oname))
	if o == null or o.get_script() != MapObject or o.item_id == "":
		return false
	o.visible = false
	_removed[oname] = true
	map_changed.emit()
	return true


func export_changes() -> Dictionary:
	var floors := []
	var fl: TileMapLayer = get_node(FLOOR).data_layer()
	for c in fl.get_used_cells():
		floors.append([c.x, c.y, Defs.FLOOR[Defs.index_of(fl.get_cell_atlas_coords(c))].id])
	var tilled := []
	var tl: TileMapLayer = get_node(TILLED).data_layer()
	for c in tl.get_used_cells():
		tilled.append([c.x, c.y, Defs.TILLED[Defs.index_of(tl.get_cell_atlas_coords(c))].id])
	var placed := []
	for o in get_node(PLACED).get_children():
		var c: Vector2i = o.foot_cell()
		placed.append([c.x, c.y, o.item_id, o.texture.resource_path, -o.offset.x, -o.offset.y])
	for arr in [floors, tilled, placed]:
		arr.sort_custom(func(a, b): return str(a) < str(b))
	var removed := _removed.keys()
	removed.sort()
	return {"map_id": map_id, "fingerprint": fingerprint(), "floors": floors, "tilled": tilled, "placed": placed, "removed": removed,
		"rooms": room_styles.duplicate()}


## 读档时把玩家改动放回。地图编号或指纹对不上就不放，返回原因（空字符串 = 成功）。
func apply_changes(d: Dictionary) -> String:
	if d.get("map_id", "") != map_id:
		return "不是这张地图"
	if d.get("fingerprint", "") != fingerprint():
		return "地图改过了，指纹对不上"
	for e in d.floors:
		place_floor(Vector2i(e[0], e[1]), e[2], true)
	for e in d.tilled:
		var kind: String = e[2] if e.size() > 2 else "tilled"
		get_node(TILLED).data_layer().set_cell(Vector2i(e[0], e[1]), 0, Defs.atlas_coords(Defs.find(Defs.TILLED, kind)))
	for e in d.placed:
		place_object(Vector2i(e[0], e[1]), e[2], load(e[3]), Vector2(e[4], e[5]), true)
	for oname in d.removed:
		remove_object(oname)
	for region in d.get("rooms", {}):
		set_room_style(region, d.rooms[region])
	_dirty()
	return ""


## 地面类的数据改了：对应的显示层立刻重画（下一帧），再通知挡路表等重算。
func _dirty(groups: Array = [GROUND, FLOOR, TILLED]) -> void:
	mark_visual_dirty(groups)
	map_changed.emit()

## 直接写地面数据层后调用，只影响显示，不重新发权威地图变更信号。
func mark_visual_dirty(groups: Array = [GROUND, FLOOR, TILLED, CLIFF]) -> void:
	for gp in groups:
		var layer := get_node_or_null(NodePath(gp))
		if layer != null and layer.has_method("queue_rebuild"):
			layer.queue_rebuild()

## 换回地图时同步隐藏期间积累的显示变化。
func flush_visual_changes() -> void:
	for gp in [GROUND, FLOOR, TILLED, CLIFF]:
		var layer := get_node_or_null(NodePath(gp))
		if layer != null and layer.has_method("flush_visual_changes"):
			layer.flush_visual_changes()


# ---------- 查看 ----------

func set_debug(on: bool) -> void:
	_debug = on
	_apply_data_visibility()
	if on and _overlay == null:
		_overlay = BlockedOverlay.new()
		_overlay.z_index = 20
		add_child(_overlay)
	if _overlay != null:
		_overlay.visible = on
		if on:
			_overlay.refresh(blocked_grid(), size)


func _apply_data_visibility() -> void:
	if not is_inside_tree() and get_child_count() == 0:
		return
	var editor := Engine.is_editor_hint()
	for n in DATA_NODES:
		var node := get_node_or_null(n) as CanvasItem
		if node == null:
			continue
		if editor:
			node.visible = true
			node.modulate.a = DATA_ALPHA[n] if show_data else 0.0
		else:
			node.visible = _debug
			node.modulate.a = DATA_ALPHA[n]
	for gp in [GROUND, FLOOR, TILLED, CLIFF]:
		var g := get_node_or_null(gp)
		if g == null or g.data_layer() == null:
			continue
		var data: TileMapLayer = g.data_layer()
		data.visible = editor
		data.self_modulate.a = 0.55 if show_data else 0.0


class BlockedOverlay extends Node2D:
	var cells := PackedByteArray()
	var grid := Vector2i.ZERO

	func refresh(blocked: PackedByteArray, size: Vector2i) -> void:
		cells = blocked
		grid = size
		queue_redraw()

	func _draw() -> void:
		for y in grid.y:
			for x in grid.x:
				if cells[y * grid.x + x] == 1:
					draw_rect(Rect2(Vector2(x, y) * 16.0, Vector2(16, 16)), Color(0.9, 0.1, 0.1, 0.3))
