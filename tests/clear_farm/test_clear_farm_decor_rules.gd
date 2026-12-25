extends SceneTree
## 背景和地面的规则（2026-11-15，用户问“规则表只有地上能碰的东西吗？背景什么的没有写吗？”）：背景装饰的规则表 config/decor_rules.json，
## 读表 runtime/map_rules.gd（地面、地砖、耕地照旧在 tools/art/map_format/map_defs.gd，同一个入口给出），说明 docs/gameplay/地上的东西总表.md 的“背景和地面的规则”。
## 查：① 表本身：每种的图都在、名字层规则认得、cells 和按规则算的一致、四季图对得上；
##     ② 88 张图摆的装饰都在表里（新摆的图没进表就在这里失败，信息里给出按节点类别推的一行）；
##     ③ 各图挡路和表一致：每件装饰按表该挡的格都挡着（表里的特例除外）、自己涂了 block 的和按表算的一样、特例都还用得上；
##     ④ 地面规则从同一个入口读；⑤ 新摆一件没涂挡路的装饰，地图按表的默认值挡路，关掉开关、特例格不挡；
##     ⑥ 能互动的都有代码入口，而且对得上地图上那几件（出货箱、邮筒挨着会话的位置，座位图在座位表里，有门的房子占地里有门……）。
const MapRules = preload("res://runtime/map_rules.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const Defs = preload("res://tools/art/map_format/map_defs.gd")
const MapObject = preload("res://tools/art/map_format/map_object.gd")
const LAYERS := ["摆设", "贴地"]
const OCCLUDE := ["前后", "前后·变淡", "前后·部分变淡", "地上"]
const SHADOW := ["有", "部分有", "无"]
const SEASONS := ["spring", "summer", "autumn", "winter"]
## 不算背景装饰的节点：按格铺的纹理（补地、山岩、遗址）、桥、温泉的地面和汽雾都算地面（全物品总览的“地板地面”）。
const NOT_DECOR := ["art_fill.gd", "art_bridge.gd", "onsen_fog.gd", "onsen_ground.gd", "onsen_steam.gd", "art_shadows.gd"]

var checks := 0
var failures := 0
var _seen := {}        # 种类 → {地图: [节点...]}（用完就放掉的节点只记位置）


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	test_table()
	test_maps()
	test_ground_entry()
	test_new_decor_default()
	test_interactions()
	print("Clear farm decor rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## ① 表本身。
func test_table() -> void:
	var kinds := MapRules.kinds()
	check(kinds.size() >= 500, "the decor table has a row for every kind placed on the maps (%d)" % kinds.size())
	var bad := []
	for id in kinds:
		var k: Dictionary = kinds[id]
		var art := str(k.get("art", ""))
		var rule := str(k.get("block", {}).get("rule", ""))
		if str(k.get("name", "")) == "" or str(k.get("node", "")) == "": bad.append("%s 没名字或节点类别" % id)
		if not ResourceLoader.exists(art): bad.append("%s 的图不在：%s" % [id, art])
		if not str(k.get("layer", "")) in LAYERS: bad.append("%s 的层认不得" % id)
		if not rule in MapRules.RULES: bad.append("%s 的挡路规则认不得：%s" % [id, rule])
		if not str(k.get("occlude", "")) in OCCLUDE or not str(k.get("shadow", "")) in SHADOW: bad.append("%s 的遮挡、影子认不得" % id)
		if not k.get("interact", null) is Array or not k.get("seasons", null) is Array: bad.append("%s 少了 interact 或 seasons" % id)
		if str(k.get("layer", "")) == "贴地" and rule != "none": bad.append("%s 贴在地上却挡路" % id)
		# 四季图：春天那张在 spring 目录的，表里写的季节就是有图的那几季
		if art.contains("/spring/"):
			var have := SEASONS.filter(func(s): return ResourceLoader.exists(art.replace("/spring/", "/%s/" % s)))
			if have != Array(k.get("seasons", [])): bad.append("%s 的四季图对不上：表 %s，文件 %s" % [id, k.get("seasons"), have])
		elif not k.get("seasons", []).is_empty(): bad.append("%s 不在 spring 目录却写了四季" % id)
		# cells 是按标准摆法（脚底在格子底边正中、不缩放）算出来的那一块
		if rule in ["foot", "base", "row", "trunk", "cells"] and ResourceLoader.exists(art):
			var tex: Texture2D = load(art)
			var got: Array[Vector2i] = MapRules.cells(id, Vector2(8, 15), Vector2(0.25, 0.25), false, Vector2(tex.get_width(), tex.get_height()))
			var want: Array = k.get("cells", [])
			if got.is_empty() or want.size() != 4 or _bbox(got) != Rect2i(int(want[0]), int(want[1]), int(want[2]), int(want[3])):
				bad.append("%s 的 cells %s 和按规则算的 %s 不一样" % [id, want, _bbox(got) if not got.is_empty() else "空"])
		if rule == "rect" and Array(k.get("cells", [])).size() != 4: bad.append("%s 的 rect 没写 cells" % id)
	check(bad.is_empty(), "every row of the decor table is well formed (%d bad: %s)" % [bad.size(), bad.slice(0, 8)])
	var exc := MapRules.exceptions()
	check(exc.all(func(e): return TileMaps.has(str(e.map)) and MapRules.has(str(e.kind)) and not e.cells.is_empty() and str(e.get("why", "")).length() >= 10),
		"every exception names a registered map, a kind in the table, its cells and why")


func _bbox(cells: Array) -> Rect2i:
	var r := Rect2i(cells[0], Vector2i.ONE)
	for c in cells: r = r.merge(Rect2i(c, Vector2i.ONE))
	return r


## ②③ 逐张图核对。
func test_maps() -> void:
	var missing := {}
	var leaks := []
	var differs := []
	var used_exc := {}
	var decor := 0
	for map_id in TileMaps.MAPS:
		var f := TileMaps.facts(map_id)
		var size: Vector2i = f.size
		var m: Node = load(TileMaps.MAPS[map_id].scene).instantiate()
		# 2026-11-21 室内四批：带缩放表的室内（build_room_art.gd 设 door_front）由布局逐格列出家具占地，关掉了按表默认挡路；
		# 这些图只核对“摆的都在表里”，挡路由室内测试按布局核对。
		var by_layout: bool = not m.decor_rules and m.has_meta("door_front")
		check(m.decor_rules or by_layout, "%s follows the decor table" % map_id)
		for layer in LAYERS:
			for o in m.get_node(layer).get_children():
				var tex = o.get("texture")
				if not tex is Texture2D: continue
				if o.get_script() != null and o.get_script().resource_path.get_file() in NOT_DECOR: continue
				if o.get_script() == MapObject and o.item_id != "": continue   # 能互动的东西（能砍的树……）的规则在 config/world_objects.json
				decor += 1
				var id := MapRules.kind_for(tex.resource_path, String(o.name))
				if id == "":
					missing[tex.resource_path] = _suggest(o, layer, m.indoor)
					continue
				if not _seen.has(id): _seen[id] = {}
				if not _seen[id].has(map_id): _seen[id][map_id] = []
				var size_px := Vector2(tex.get_width(), tex.get_height())
				var cells: Array[Vector2i] = []
				if o.get_script() == MapObject:
					cells = MapRules.cells(id, o.position, o.scale, o.flip_h, size_px)
				elif str(MapRules.rule(id).rule) == "strip":
					cells = MapRules.cells(id, o.position, Vector2.ONE, false, size_px, float(o.get("length_px")))
				_seen[id][map_id].append({"pos": o.position, "foot": Vector2i(floori(o.position.x / 16.0), floori((o.position.y - 1.0) / 16.0)),
					"half": size_px.x * absf(o.scale.x) * 0.38, "cells": cells})
				for c in ([] if by_layout else cells):
					if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y: continue
					if MapRules.excepted(map_id, id, c):
						used_exc["%s|%s|%d,%d" % [map_id, id, c.x, c.y]] = true
						continue
					if f.blocked[c.y * size.x + c.x] != 1: leaks.append("%s %s %s 该挡没挡 %s" % [map_id, o.name, id, c])
				# 自己涂了 block 的（摆图工具给矮摆设算的底面）和按表算的一样
				if o.get_script() == MapObject and o.block.size != Vector2i.ZERO:
					var mine := {}
					for c in o.block_cells(): mine[c] = true
					var want := {}
					for c in cells: want[c] = true
					if mine != want: differs.append("%s %s %s 涂的 %s，按表 %s" % [map_id, o.name, id, o.block, _bbox(cells) if not cells.is_empty() else "不挡"])
		m.free()
	check(decor > 15000, "decor on the 88 maps was scanned (%d pieces)" % decor)
	var lines := []
	for p in missing: lines.append(JSON.stringify(missing[p]))
	check(missing.is_empty(), "every decor kind on the maps is in config/decor_rules.json; add these rows (suggested): %s" % "\n".join(lines.slice(0, 10)))
	check(leaks.is_empty(), "every decor piece blocks the cells the table says (exceptions aside): %d leaks %s" % [leaks.size(), leaks.slice(0, 8)])
	check(differs.is_empty(), "painted blocks equal the table's rule: %d differ %s" % [differs.size(), differs.slice(0, 8)])
	# 特例都还用得上：记的格确实有这种装饰按默认要挡、地图上确实能走
	var stale := []
	for e in MapRules.exceptions():
		var f := TileMaps.facts(str(e.map))
		for c in e.cells:
			var cell := Vector2i(int(c[0]), int(c[1]))
			if not used_exc.has("%s|%s|%d,%d" % [e.map, e.kind, cell.x, cell.y]): stale.append("%s %s %s 没有这种装饰要挡" % [e.map, e.kind, cell])
			elif f.blocked[cell.y * f.size.x + cell.x] != 0: stale.append("%s %s %s 已经挡着了" % [e.map, e.kind, cell])
	check(stale.is_empty(), "every exception is still needed: %s" % str(stale.slice(0, 6)))
	# 主角家各级正式场景（2026-11-23/24 不在 TileMaps.MAPS，由 home_overlay 按等级切换）：把场景里实际摆上的表内种类（含祭坛四季花瓶）记进 _seen
	for hid in ["home_lv0", "home_lv1", "home_lv2", "home_lv3", "home_2f"]:
		var hpath := "res://tools/art/map_grid/scenes/%s.tscn" % hid
		if not ResourceLoader.exists(hpath): continue
		var hm: Node = load(hpath).instantiate()
		for layer in LAYERS:
			for o in hm.get_node(layer).get_children():
				var tex = o.get("texture")
				if tex is Texture2D:
					var id := MapRules.kind_for(tex.resource_path, String(o.name))
					if id != "":
						if not _seen.has(id): _seen[id] = {}
						if not _seen[id].has(hid): _seen[id][hid] = []
				var fx := o.get_node_or_null("祭坛分件")
				if fx != null and fx.has_method("ensure_built"):
					fx.ensure_built()
					for part in fx.get_children():
						var ptex = part.get("texture")
						if ptex is Texture2D:
							var pid := MapRules.kind_for(ptex.resource_path, String(part.name))
							if pid != "":
								if not _seen.has(pid): _seen[pid] = {}
								if not _seen[pid].has(hid): _seen[pid][hid] = []
		hm.free()
	# 2026-12-01 开局农场不再预摆牧棚，later_牧棚_1级 在森田木工坊建成牧棚后由 farm.gd (_sync_farm_barn) 动态挂入 farm 摆设层。
	if MapRules.has("later_牧棚_1级") and not _seen.has("later_牧棚_1级"):
		_seen["later_牧棚_1级"] = {"farm": []}
	# 表里的种类都还摆在图上（没人用的行删掉）
	var unused := MapRules.kinds().keys().filter(func(id): return not _seen.has(id))
	check(unused.is_empty(), "every kind in the table is still placed somewhere: unused %s" % str(unused.slice(0, 8)))
	# 用户问到的那几处（2026-11-15 核对时改的）：商店街两棵林子树、日向坡隐藏小路上那棵树的树干、御岳御神木树干两角现在挡路
	# 2026-11-15 地图修复：重出地图时林子里的树会重新摆，日向坡那棵可能不在原处了——这几格上有树（脚底落在这格）就必须挡路
	for at in [["shop_street", Vector2i(3, 52)], ["shop_street", Vector2i(3, 55)], ["hinata_slope", Vector2i(80, 6)], ["misake", Vector2i(46, 33)], ["misake", Vector2i(49, 33)]]:
		var root: Node = load(TileMaps.MAPS[at[0]].scene).instantiate()
		var trunk := false
		for o in root.get_node("摆设").get_children():
			if o is Sprite2D and (String(o.name).begins_with("美术_林子") or String(o.name).begins_with("美术_装饰树")) and Vector2i((o.position / 16.0).floor()) == at[1]: trunk = true
		root.free()
		check(not trunk or not TileMaps.walkable(at[0], (Vector2(at[1]) + Vector2(0.5, 0.5)) * 16.0), "%s %s: the tree trunk blocks now" % at)
	# 村口牌坊两根石墩之间能穿过，外侧能绕行。
	for x in range(28, 36):
		check(TileMaps.walkable("bus_stop", Vector2(x + 0.5, 13.5) * 16.0) == (x not in [29, 34]), "村口牌坊脚下 (%d,13)" % x)
	check(TileMaps.walkable("farm", Vector2(17.5, 12.5) * 16.0) and TileMaps.walkable("farm", Vector2(17.5, 14.5) * 16.0), "farm: the old greenhouse's open beds and its doorway stay walkable (exception)")


## 表里没有的图：按节点类别推一行（规则照摆图工具 build_map_art.gd 的矮摆设、细长摆设表），名字要人填。
func _suggest(o: Node, layer: String, indoor: bool) -> Dictionary:
	var c: Dictionary = load("res://tools/art/map_grid/build_map_art.gd").get_script_constant_map()
	var cat := MapRules.node_category(String(o.name))
	var file: String = o.texture.resource_path.get_file().get_basename()
	var rule := {"rule": "none"}
	if layer == "摆设" and indoor: rule = {"rule": "rect", "note": "写布局里的占地 cells"}
	elif layer == "摆设" and cat in c.LOW: rule = {"rule": "row", "w": 0.76} if c.THIN.any(func(p): return file.begins_with(p)) else {"rule": "base", "w": 0.76, "h": 0.8}
	elif layer == "摆设" and cat == "装饰树": rule = {"rule": "trunk", "left": 6.0, "right": 6.0, "rows": 1}
	elif layer == "摆设": rule = {"rule": "foot"}
	return {"id": file, "name": "？", "node": cat, "layer": layer, "art": o.texture.resource_path, "block": rule}


## ④ 地面规则从同一个入口读。
func test_ground_entry() -> void:
	check(MapRules.ground_kinds() == Defs.GROUND and MapRules.floor_kinds() == Defs.FLOOR and MapRules.tilled_kinds() == Defs.TILLED, "ground, floor and tilled rules come through map_rules.gd")
	check(MapRules.ground("grass").walk and not MapRules.ground("river").walk and MapRules.ground("pond").water == "池塘" and MapRules.ground("soil").till, "ground rules read: grass walks, river blocks, pond is water, soil tills")
	var g: Dictionary = MapRules.doc().get("ground", {})
	var consts: Dictionary = load(str(g.get("source", ""))).get_script_constant_map() if ResourceLoader.exists(str(g.get("source", ""))) else {}
	check(not consts.is_empty() and g.get("tables", {}).keys().all(func(t): return consts.has(t)), "the table points at where the ground rules live (%s)" % g.get("source", ""))


## ⑤ 新摆一件没涂挡路的装饰：按表挡；涂了 block 照涂的；关掉开关不挡；特例格不挡。
func test_new_decor_default() -> void:
	var m: Node = load(TileMaps.MAPS["interior_demo"].scene).instantiate()
	var blocked: PackedByteArray = m.blocked_grid()
	var W: int = m.size.x
	var spot := Vector2i(-1, -1)
	for y in range(3, m.size.y - 1):
		for x in range(2, W - 2):
			var free := true
			for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0)]:
				if blocked[(y + d.y) * W + x + d.x] == 1: free = false
			if free and spot.x < 0: spot = Vector2i(x, y)
	check(spot.x >= 0, "a free 3x2 spot on the demo room")
	var tex: Texture2D = load("res://assets/map_village_c/spring/shrub_round_h142.png")
	var s := Sprite2D.new()
	s.set_script(MapObject)
	s.name = "美术_灌木_999"
	s.texture = tex
	s.centered = false
	s.scale = Vector2(0.25, 0.25)
	s.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	s.position = Vector2(spot.x * 16.0 + 8.0, spot.y * 16.0 + 15.0)
	m.get_node("摆设").add_child(s)
	var want: Array[Vector2i] = MapRules.node_cells(s, "interior_demo")
	var after: PackedByteArray = m.blocked_grid()
	check(want.size() == 6 and want.all(func(c): return after[c.y * W + c.x] == 1), "a new shrub with nothing painted blocks its base by the table (3x2)")
	check(m.cell_info(spot)["能走"] == false and str(m.cell_info(spot)["物件"]).contains("美术_灌木_999"), "cell_info agrees with blocked_grid for the new shrub")
	s.block = Rect2i(0, 0, 1, 1)
	after = m.blocked_grid()
	check(after[spot.y * W + spot.x] == 1 and after[(spot.y - 1) * W + spot.x] == 0, "a painted block wins over the table")
	s.block = Rect2i()
	m.decor_rules = false
	check(m.blocked_grid()[spot.y * W + spot.x] == 0, "with decor_rules off the map keeps only what it painted")
	m.free()
	# 特例：农场旧温室的露天苗床按房子规则要挡，表里记了特例所以能走
	var farm: Node = load(TileMaps.MAPS["farm"].scene).instantiate()
	var house: Node = null
	for o in farm.get_node("摆设").get_children():
		if o is Sprite2D and o.texture != null and o.texture.resource_path.ends_with("house_旧温室.png"): house = o
	var id := MapRules.kind_for(house.texture.resource_path, String(house.name)) if house != null else ""
	var all: Array[Vector2i] = MapRules.cells(id, house.position) if house != null else []
	var kept: Array[Vector2i] = MapRules.node_cells(house, "farm") if house != null else []
	check(Vector2i(17, 12) in all and not Vector2i(17, 12) in kept and Vector2i(12, 12) in kept, "the greenhouse's open beds are an exception on the farm only")
	farm.free()


## ⑥ 能互动的：代码入口都在，而且对得上地图上那几件。
func test_interactions() -> void:
	var ClearMap = load("res://runtime/clear_farm_map.gd")
	var MainStory = load("res://runtime/main_story.gd")
	var Seats = load("res://runtime/seats.gd")
	var Festival = load("res://runtime/festival_games.gd")
	var Insect = load("res://runtime/game_insect_life.gd")
	var World = load("res://runtime/clear_world.gd")
	var bad := []
	var n := 0
	for id in MapRules.kinds():
		for it in MapRules.interact(id):
			n += 1
			var code := str(it.get("code", ""))
			var entry := str(it.get("entry", ""))
			var script: Script = load(code) if ResourceLoader.exists(code) else null
			if script == null:
				bad.append("%s：代码 %s 不在" % [id, code])
				continue
			var head := entry.get_slice(".", 0)
			var consts: Dictionary = script.get_script_constant_map()
			var methods: Array = script.get_script_method_list().map(func(x): return str(x.name))
			var found: bool = methods.has(head) or consts.has(head) or (script.get_script_property_list().map(func(x): return str(x.name)).has(head)) or script.get(head) != null
			# 2026-11-15 规则表统一第二轮把一些常量改成从表读的静态变量（如 game_insect_life.gd 的 SUPERNATURAL），两种都认。
			if found and entry.contains("."):
				var holder = consts.get(head, script.get(head) if not consts.has(head) else null)
				found = holder is Dictionary and holder.has(entry.get_slice(".", 1))
			if not found:
				bad.append("%s：%s 里没有 %s" % [id, code, entry])
				continue
			for mid in it.get("maps", []):
				if not TileMaps.has(str(mid)): bad.append("%s：地图 %s 没登记" % [id, mid])
				elif not _seen.get(id, {}).has(mid): bad.append("%s：%s 上没摆这种" % [id, mid])
				elif not _hooked(id, str(mid), it, ClearMap, MainStory, Seats, Festival, Insect, World): bad.append("%s：%s 上的那件对不上 %s" % [id, mid, entry])
	check(n >= 50 and bad.is_empty(), "every interaction points at code that exists and at pieces on those maps (%d; bad %s)" % [n, bad.slice(0, 8)])
	# 用户问到的：出货箱、邮筒能互动（出货、看信）
	var bin := MapRules.kind_for("res://assets/map_farm/spring/shipping_bin.png")
	var mail := MapRules.kind_for("res://assets/map_village_c/spring/mailbox_h116.png")
	check(MapRules.interact(bin).any(func(x): return x.entry == "SITES.shipping_bin") and MapRules.interact(mail).any(func(x): return x.entry == "near_mailbox"),
		"the shipping bin ships and the mailbox reads letters")


## 这件东西在这张图上真的挂着这个互动：挨着会话的位置、在座位表里、占地里有门……
func _hooked(id: String, map_id: String, it: Dictionary, ClearMap, MainStory, Seats, Festival, Insect, World) -> bool:
	var pieces: Array = _seen[id][map_id]
	var entry := str(it.entry)
	var near := func(p: Vector2, reach: float) -> bool:
		return pieces.any(func(x): return Rect2(x.pos.x - x.half, x.pos.y - 16.0, x.half * 2.0, 16.0).grow(reach).has_point(p))
	if entry.begins_with("SITES."):
		var sid := entry.get_slice(".", 1)
		return str(ClearMap.SITES[sid].area) == map_id and near.call(ClearMap.site_position(sid), float(ClearMap.SITES[sid].reach) + 8.0)
	match entry:
		"ORDER_BOARD", "TEMPLE_SITE":
			var site: Dictionary = ClearMap.get_script_constant_map()[entry]
			return str(site.area) == map_id and near.call(Vector2(site.position[0], site.position[1]), float(site.reach) + 8.0)
		"near_home":
			return map_id == "farm" and near.call(ClearMap.HOME_DOOR, ClearMap.REACH)
		"near_mailbox":
			return map_id == "farm" and near.call(ClearMap.farm_point("邮筒"), ClearMap.OBJECT_REACH)
		"near_well":
			return map_id == "farm" and near.call(ClearMap.farm_point("水井"), ClearMap.OBJECT_REACH)
		"map_seats":
			return not Seats.art_family(str(MapRules.kind(id).art)).is_empty()
		"travel_tile", "tile_shut_door_at":
			# 门在房子占地里（最下一排），楼梯口挨着出口
			var exits: Array = TileMaps.facts(map_id).exits
			for x in pieces:
				var cells: Array = x.cells if not x.cells.is_empty() else [x.foot]
				for e in exits:
					for c in e.cells:
						var hit: bool = c in cells if str(MapRules.kind(id).node) == "房子" else (absi(c.x - x.foot.x) <= 1 and absi(c.y - x.foot.y) <= 1)
						if not hit: continue
						var shut: bool = str(World.tile_shut_door_at(map_id, (Vector2(c) + Vector2(0.5, 1.5)) * 16.0)) != ""
						if (entry == "tile_shut_door_at") == shut: return true
			return false
		"lore_near":
			return pieces.any(func(x): return str(MainStory.lore_near(map_id, (Vector2(x.foot) + Vector2(0.5, 1.5)) * 16.0)).begins_with("stone."))
		"STAMPS":
			for spot in Festival.STAMPS.values():
				if str(spot).get_slice("/", 0) != map_id: continue
				var p = TileMaps.facts(map_id).points.get(str(spot).get_slice("/", 1))
				if p is Vector2 and near.call(p, 24.0): return true
			return false
		"SUPERNATURAL":
			for k in Insect.SUPERNATURAL:
				if str(Insect.SUPERNATURAL[k].get("area", "")) != map_id: continue
				var p = TileMaps.facts(map_id).points.get(str(Insect.SUPERNATURAL[k].get("point", "")))
				if p is Vector2 and near.call(p, 24.0): return true
			return false
	return false
