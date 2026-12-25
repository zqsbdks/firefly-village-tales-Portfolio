extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 浅水不能走、地图摆设碰撞（用户 2026-11-09）：岸边一圈浅水挡路，站在岸上能钓、能补水；矮的摆设（灌木、大石、礁石）整个底面挡路，
## 走不到它们后面；装饰树只挡树干、树冠底下能走；房子屋顶那两成能走到后面；挡路表 walk_grids.json 和场景一致；
## 读档时站在浅水里的人挪到岸上（农场也查）；岸边对着浅水钓鱼算后面那片河。做法见 docs/systems/地图格式.md 第 13 节。
const TileMaps = preload("res://runtime/tile_maps.gd")
const LAYOUTS := "res://tools/art/map_grid/layouts/"
const FARM_LAYOUT := "res://tools/art/farm_formal/farm_formal_layout.json"
const BUILDING := "SJPKEx"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	test_shallow_blocked()
	test_walk_grids_match()
	for id in ["shop_street", "cicada_forest", "shiomi_harbor", "hinata_slope", "farm"]:
		test_objects_block(id)
	test_fishing_from_shore()
	test_reload_out_of_water()
	test_room_furniture()
	print("Clear farm collision: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## 户外 21 张图和农场的编号。
func _outdoor() -> Array:
	var out := ["farm"]
	for id in World.AREAS:
		if TileMaps.has(id) and not World.AREAS[id].get("interior", false) and FileAccess.file_exists(LAYOUTS + id + ".json"): out.append(id)
	return out


func _rows(id: String) -> Array:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FARM_LAYOUT if id == "farm" else LAYOUTS + id + ".json"))
	return d.rows


func _center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * 16.0


func _code(rows: Array, c: Vector2i) -> String:
	if c.y < 0 or c.y >= rows.size() or c.x < 0 or c.x >= String(rows[c.y]).length(): return ""
	return String(rows[c.y])[c.x]


func test_shallow_blocked() -> void:
	var total := 0
	var open := []
	for id in _outdoor():
		var rows := _rows(id)
		var shallow := "s" if id == "farm" else "h"
		for y in rows.size():
			for x in String(rows[y]).length():
				if String(rows[y])[x] != shallow: continue
				total += 1
				if TileMaps.walkable(id, _center(Vector2i(x, y))): open.append("%s %d,%d" % [id, x, y])
	check(total > 1500 and open.is_empty(), "shallow water is not walkable anywhere (%d cells, open: %s)" % [total, open.slice(0, 5)])


func test_walk_grids_match() -> void:
	var grids: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/walk_grids.json")).maps
	for id in _outdoor():
		var f := TileMaps.facts(id)
		var size: Vector2i = f.size
		var rows: Array = grids.get(id, [])
		var same := rows.size() == size.y
		for y in mini(rows.size(), size.y):
			for x in size.x:
				if same and (String(rows[y])[x] == "#") != (f.blocked[y * size.x + x] == 1): same = false
		check(same, "walk_grids.json matches the scene's blocked cells on " + id)


## 一张图上的摆设：矮的整块挡、走不到后面；装饰树树干挡、树冠下能走；房子墙脚挡、屋顶后面能走。
func test_objects_block(id: String) -> void:
	var rows := _rows(id)
	var map: Node2D = load(TileMaps.MAPS[id].scene).instantiate()
	var low := 0
	var behind := 0
	var tall_low := 0
	var bad := []
	var trees := 0
	var crowns := 0
	var houses := 0
	var roofs := 0
	for o in map.get_node("摆设").get_children():
		if not o is Sprite2D or not String(o.name).begins_with("美术_"): continue
		var kind := String(o.name).get_slice("_", 1)
		var foot: Vector2i = o.foot_cell()
		if kind in ["灌木", "大石", "礁石"]:
			low += 1
			var cells: Array = o.block_cells()
			if cells.is_empty() or TileMaps.walkable(id, _center(foot)): bad.append("%s %s" % [o.name, foot])
			for c in cells:
				if TileMaps.walkable(id, _center(c)) and _code(rows, c) != "B": bad.append("%s %s" % [o.name, c])
			# 图有 1.8 格高以上的（没缩小的灌木、石头都是两格多高）：脚下往上一格（它后面）也挡
			if o.texture.get_height() * o.scale.y >= 29.0:
				tall_low += 1
				if not TileMaps.walkable(id, _center(foot + Vector2i(0, -1))): behind += 1
		elif kind == "装饰树":
			trees += 1
			if TileMaps.walkable(id, _center(foot)): bad.append("trunk %s %s" % [o.name, foot])
			# 树冠底下（布局里还是装饰树、离树干两行的格）能走
			var up := foot + Vector2i(0, -2)
			if _code(rows, up) in ["T", "D"]:
				crowns += 1
				if not TileMaps.walkable(id, _center(up)): bad.append("crown %s %s" % [o.name, up])
		elif kind == "房子":
			if id == "farm" and _code(rows, foot) == "G": continue   # 农场旧温室：底下几行是露天苗床、门口，能走
			houses += 1
			if TileMaps.walkable(id, _center(foot)): bad.append("wall %s %s" % [o.name, foot])
			var top := foot
			while _code(rows, top + Vector2i(0, -1)) != "" and (_code(rows, top + Vector2i(0, -1)) in BUILDING or (id == "farm" and _code(rows, top + Vector2i(0, -1)) in "HG")): top += Vector2i(0, -1)
			if foot.y - top.y + 1 >= 5:
				roofs += 1
				if not TileMaps.walkable(id, _center(top)) and _reachable_side(id, top): bad.append("roof %s %s" % [o.name, top])
	map.free()
	check(low > 20 and bad.is_empty(), "%s: low objects block their whole base, trees only the trunk, houses the wall (%d low, %d trees, %d houses; bad %s)" % [id, low, trees, houses, bad.slice(0, 6)])
	check(tall_low > 0 and behind == tall_low, "%s: nothing walks behind a full-size bush or rock (%d of %d)" % [id, behind, tall_low])
	if crowns > 0: check(true, "%s: tree crowns released" % id)
	if roofs > 0: check(true, "%s: roof rows released" % id)


## 屋顶最上面一行左右两边有能走的格（不然这几格走不到，会被封上，不算错）。
## 村民室内（用户 2026-11-09：按住户重做格局、两层的有二楼；村民家里的东西只能看，不能拾取也不能破坏）：屋里的摆设都没有物品编号
## （拿不走、砍不了、挪不动），新家具和色块占位脚下的格都挡路，从进门处（二楼从楼梯口）走得到每个点位、每格地面；
## 一楼、二楼的楼梯口互相连着，上下落点左右对齐；地图指纹和登记的一致。
func test_room_furniture() -> void:
	var rooms := 0
	var pieces := 0
	var holders := 0
	var bad := []
	for id in TileMaps.MAPS:
		if not String(id).begins_with("room_"): continue
		rooms += 1
		var map: Node2D = load(TileMaps.MAPS[id].scene).instantiate()
		var f := TileMaps.facts(id)
		var size: Vector2i = f.size
		if f.fingerprint != TileMaps.MAPS[id].fingerprint: bad.append("%s fingerprint" % id)
		for o in map.objects():
			if o.item_id != "": bad.append("%s %s item %s" % [id, o.name, o.item_id])
			if map.remove_object(String(o.name)): bad.append("%s %s removable" % [id, o.name])
			# 色块占位换成图的（2026-11-10 村民室内物件，assets/map_interior/npc/）照旧算占位，脚下那格也要挡路
			var npc := String(o.texture.resource_path).contains("/map_interior/npc/")
			if not npc and not String(o.texture.resource_path).contains("/style_variety/"): continue
			# 2026-11-17 村民室内特色物（ni_x17_）里摆在桌上、随手放在地上的小物件按设计不占格、不挡路（占格的那些在布局里是 ph 占位，走下面那条查）
			if npc and String(o.texture.resource_path).get_file().begins_with("ni_x17_"): continue
			if npc: holders += 1
			elif not o.has_meta("seat_cells"): pieces += 1
			var c: Vector2i = o.foot_cell()
			if f.blocked[c.y * size.x + c.x] != 1: bad.append("%s %s open at %s" % [id, o.name, c])
		for n in map.get_node("摆设").get_children():
			if n.get_script() != null and String(n.get_script().resource_path).ends_with("art_placeholder.gd"):
				holders += 1
				var c := Vector2i(floori(n.position.x / 16.0), floori((n.position.y - 1.0) / 16.0))
				if f.blocked[c.y * size.x + c.x] != 1: bad.append("%s %s open at %s" % [id, n.name, c])
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUTS + id + ".json"))
		# 重排后的墙挂和桌上小物不占格。按正式布局检查每件落地家具的完整占地。
		if d.has("scale_profile"):
			for piece in d.furniture:
				if piece[0] != "f": continue
				pieces += 1
				for y in range(int(piece[3]), int(piece[3]) + int(piece[5])):
					for x in range(int(piece[2]), int(piece[2]) + int(piece[4])):
						if d.rows[y][x] != "L" or f.blocked[y * size.x + x] != 1:
							bad.append("%s %s open at %d,%d" % [id, piece[1], x, y])
		var start := Vector2i(int(d.exits[0].arrive[0]), int(d.exits[0].arrive[1]))
		var seen := {start: true}
		var todo := [start]
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			for n in [c + Vector2i.RIGHT, c + Vector2i.LEFT, c + Vector2i.DOWN, c + Vector2i.UP]:
				if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y or seen.has(n) or f.blocked[n.y * size.x + n.x] == 1: continue
				seen[n] = true
				todo.append(n)
		for name in d.spots:
			# 汤屋浴池里的泡汤点（2026-11-12）在池子格上，只有村民能站（villager_routes.gd 的 villager_only），玩家本来走不到
			if str(name).begins_with("男汤·") or str(name).begins_with("女汤·"): continue
			if not seen.has(Vector2i(int(d.spots[name][0]), int(d.spots[name][1]))): bad.append("%s spot %s unreachable" % [id, name])
		for y in size.y:
			for x in size.x:
				if f.blocked[y * size.x + x] == 0 and not seen.has(Vector2i(x, y)): bad.append("%s floor %d,%d cut off" % [id, x, y])
		if String(id).ends_with("_2f"):
			var base := String(id).trim_suffix("_2f")
			var down: Array = f.exits.filter(func(e): return e.to == base and e.point == "楼梯下")
			var up: Array = TileMaps.facts(base).exits.filter(func(e): return e.to == id and e.point == "楼梯上")
			if down.size() != 1 or up.size() != 1 or absf(f.points.get("楼梯上", Vector2.ZERO).x - TileMaps.facts(base).points.get("楼梯下", Vector2(-99, 0)).x) > 0.1:
				bad.append("%s stairs" % id)
		map.free()
	# 55 间：原 48 间 + 2026-11-23 补做 5 处（7 张 room_ 室内：风铃巷裁缝/修书一二楼、汐见港木偶空屋、日向坡果仓、田所牧场大畜舍/干草棚）
	check(rooms == 55 and pieces >= 100 and holders >= 150 and bad.is_empty(), "villager rooms: furniture blocks, nothing can be taken, spots reachable, stairs linked (%d rooms, %d pieces, %d placeholders, %s)" % [rooms, pieces, holders, bad.slice(0, 6)])


func _reachable_side(id: String, top: Vector2i) -> bool:
	var x := top.x
	while not TileMaps.walkable(id, _center(Vector2i(x, top.y - 1))) and x > top.x - 12: x -= 1
	return TileMaps.walkable(id, _center(Vector2i(x, top.y - 1)))


func test_fishing_from_shore() -> void:
	# 农场池塘边（池塘北岸往下一格是浅水）对着池塘照旧钓农场池塘的鱼、能补水。
	var pond := Vector2(232, 1112)
	# 2026-11-09 钓场改按水域分（池塘 pond、溪流 stream……，见 clear_world.gd 的 FISHING_POOLS）。
	check(TileMaps.walkable("farm", pond) and World.fishing_site_near("farm", pond, Vector2.UP) == "pond", "farm pond fished from the bank")
	check(Map.near_water(pond), "watering can refills from the farm pond bank")
	# 御岳的小溪：岸上对着岸边浅水，后面是深水的，算溪流（原来站进浅水里对着深水钓）。
	var rows := _rows("misake")
	var found := Vector2(-1, -1)
	for y in rows.size() - 3:
		for x in String(rows[y]).length():
			if found.x < 0 and TileMaps.walkable("misake", _center(Vector2i(x, y))) and _code(rows, Vector2i(x, y + 1)) == "h" and _code(rows, Vector2i(x, y + 2)) == "w":
				found = _center(Vector2i(x, y))
	check(found.x >= 0, "a misake bank facing shallow water then the stream")
	check(World.fishing_scene_near("misake", found, Vector2.DOWN) == "stream" and World.fishing_site_near("misake", found, Vector2.DOWN) == "stream", "fishing the stream from the bank shows the stream")


func test_reload_out_of_water() -> void:
	var s = new_session()
	var path: String = temp_root + "/collision.json"
	check(s.save_game(path).ok, "save for the water reload test")
	for id in ["farm", "cicada_forest"]:
		var rows := _rows(id)
		var shallow := "s" if id == "farm" else "h"
		# 挨着岸的一格浅水（上下左右有能走的格）
		var wet := Vector2i(-1, -1)
		for y in rows.size():
			for x in String(rows[y]).length():
				if wet.x >= 0 or String(rows[y])[x] != shallow: continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if TileMaps.walkable(id, _center(Vector2i(x, y) + d)): wet = Vector2i(x, y)
		var bad: String = temp_root + "/collision_%s.json" % id
		var spot := _center(wet)
		var patch := func(g):
			g.area = id
			g.position = [spot.x, spot.y]
		_write_patched(path, bad, patch)
		var loaded = Session.new()
		loaded.configure_map("clear_farm")
		var ok: bool = loaded.load_game(bad).get("ok", false)
		var at: Vector2 = loaded.player_position
		check(wet.x >= 0 and ok and loaded.current_area() == id and TileMaps.walkable(id, at) and at.distance_to(spot) <= 32.0, "standing in shallow water on %s: moved to the nearest bank on load (%s)" % [id, at])


func _write_patched(source: String, target: String, patch: Callable) -> void:
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(source))
	var payload = JSON.parse_string(envelope.payload)
	patch.call(payload.state.domains.game)
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var f := FileAccess.open(target, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
