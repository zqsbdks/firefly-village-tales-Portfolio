extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 图块版地图接进正式会话（runtime/tile_maps.gd）：登记的指纹和地图一致；玩家改动走命令进存档、读档原样拿回、放回地图；
## 坏改动、过期指纹被拒；图块版地图之间按门和出口换图，读档后还在原图原处。正式农场的内容指纹不变。
## 2026-11-06 起世界是正式地图的色块灰盒：正式农场（farm）和村子三张；从农场西口进流萤商店街、商店街东口回农场，
## 店铺和村民在村里，泉川能钓鱼，算风物志足迹。灰盒里没有摆设，测试放东西用村里木箱的贴图。
const TileMaps = preload("res://runtime/tile_maps.gd")
const VILLAGE := "shop_street"
const CRATE := "res://assets/clear_farm/village_v1/crates.png"
const ROOM := "interior_demo"

func test_tile_map_registry() -> void:
	for id in TileMaps.MAPS:
		var f: Dictionary = TileMaps.facts(id)
		check(not f.is_empty(), id + " scene loads")
		check(f.get("fingerprint", "") == TileMaps.MAPS[id].fingerprint, id + " registered fingerprint matches the map (save-relevant cells changed: decide old saves first)")
		for e in f.get("exits", []):
			var stand: Array = e.cells if e.kind == "出口" else e.cells.map(func(c): return c + Vector2i.DOWN)
			check(stand.all(func(c): return TileMaps.walkable(id, (Vector2(c) + Vector2(0.5, 0.5)) * 16)), id + " " + e.name + " can be reached on foot")
	check(TileMaps.walkable(ROOM, Vector2(8.5, 8.5) * 16) and not TileMaps.walkable(ROOM, Vector2(8.5, 1.5) * 16), "room floor walkable, wall rows block")
	check(not TileMaps.walkable("nowhere", Vector2.ZERO) and TileMaps.facts("nowhere").is_empty(), "unregistered map has no facts")

## 每张图块地图的每扇门、每个出口、每个“××门口”点位都在同一片能走的地里（倒木、落石、断桥、石门按清开算）。
## 2026-11-11：风铃巷野村家门前被灌木围死，玩家和村民都进不去（村民寻路失败直接出现在目的地），加这条防再犯。
func test_every_door_reachable() -> void:
	var gates: Dictionary = load("res://runtime/clear_world.gd").GATES
	for id in TileMaps.MAPS:
		var f: Dictionary = TileMaps.facts(id)
		if f.is_empty(): continue
		var open := {}
		for g in gates.values():
			if str(g.area) != id: continue
			for r in g.cells:
				for y in range(int(r[1]), int(r[1]) + int(r[3])):
					for x in range(int(r[0]), int(r[0]) + int(r[2])):
						open[Vector2i(x, y)] = true
		var stands := {}
		for e in f.exits:
			var c: Vector2i = e.cells[0]
			if e.kind == "门":
				c = c + Vector2i.DOWN if _door_free(f, open, c + Vector2i.DOWN) else c + Vector2i.UP
			else:
				for k in e.cells:
					if _door_free(f, open, k): c = k; break
			stands[str(e.name)] = c
		for n in f.points:
			if str(n).ends_with("门口"): stands[str(n)] = Vector2i((Vector2(f.points[n]) / 16.0).floor())
		if stands.size() < 2: continue
		var label := {}
		var counts := {}
		for n in stands:
			var c: Vector2i = stands[n]
			if not _door_free(f, open, c) or label.has(c): continue
			var q: Array[Vector2i] = [c]
			label[c] = c
			while not q.is_empty():
				var p: Vector2i = q.pop_back()
				for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
					var m: Vector2i = p + d
					if label.has(m) or not _door_free(f, open, m): continue
					label[m] = c; q.append(m)
		for n in stands:
			var k = label.get(stands[n])
			if k != null: counts[k] = int(counts.get(k, 0)) + 1
		var main = null
		for k in counts:
			if main == null or counts[k] > counts[main]: main = k
		for n in stands:
			check(main != null and label.get(stands[n]) == main, "%s %s %s can be reached from the rest of the map" % [id, n, stands[n]])

func _door_free(f: Dictionary, open: Dictionary, c: Vector2i) -> bool:
	var w: int = f.size.x
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < f.size.y and (f.blocked[c.y * w + c.x] == 0 or open.has(c))

func _edited_village() -> Node2D:
	var map: Node2D = load(TileMaps.MAPS[VILLAGE].scene).instantiate()
	get_root().add_child(map)
	var crate: Texture2D = load(CRATE)
	var paved := 0
	for y in range(30, map.size.y):
		for x in range(64, map.size.x):
			var c := Vector2i(x, y)
			if paved < 2 and map.place_floor(c, "floor_stone", true): paved += 1
			elif paved == 2 and map.till(c, true): paved += 1
			elif paved == 3 and map.cell_info(c)["能走"] and map.place_object(c, "test_crate", crate, Vector2(0, -8), true) != null: paved += 1
			if paved == 4: break
		if paved == 4: break
	check(paved == 4, "village has room for floors, soil and a placed crate")
	return map

func test_tile_map_changes_save_and_load() -> void:
	var s = new_session()
	var content: String = s._save_fingerprint()
	var map := _edited_village()
	var changes: Dictionary = map.export_changes()
	check(s.tile_map_changes(VILLAGE).ok and s.tile_map_changes(VILLAGE).changes.is_empty(), "new game has no village changes")
	var bad := {
		"unknown map": changes.duplicate(true).merged({"map_id": "nowhere"}, true),
		"stale fingerprint": changes.duplicate(true).merged({"fingerprint": "0".repeat(64)}, true),
		"extra field": changes.duplicate(true).merged({"note": 1}, true),
		"cell outside map": changes.duplicate(true).merged({"floors": [[999, 0, "floor_stone"]]}, true),
		"unknown floor": changes.duplicate(true).merged({"floors": [[1, 1, "floor_gold"]]}, true),
		"floor over soil": changes.duplicate(true).merged({"floors": changes.floors + [changes.tilled[0]].map(func(e): return [e[0], e[1], "floor_gravel"])}, true),
		"two things on a cell": changes.duplicate(true).merged({"placed": changes.placed + changes.placed}, true),
		"texture outside project": changes.duplicate(true).merged({"placed": [[1, 1, "x", "C:/x.png", 0, 0]]}, true),
		"unknown wallpaper": changes.duplicate(true).merged({"rooms": {"wall_1": "wallpaper_gold"}}, true),
	}
	for label in bad:
		reject(s, "tile_map_save", {"changes": bad[label]}, "tile map " + label)
	var saved: Dictionary = s.command("tile_map_save", {"changes": changes})
	check(saved.get("ok", false) and saved.result.tile_map == VILLAGE, "village changes saved by command")
	check(s._save_fingerprint() == content, "tile maps leave the content fingerprint unchanged")
	check(s.save_game(temp_root + "/tile_maps.json").ok, "save with tile map changes")
	var restored = Session.new()
	restored.configure_map("clear_farm")
	check(restored.load_game(temp_root + "/tile_maps.json").ok, "reload tile map changes")
	var back: Dictionary = restored.tile_map_changes(VILLAGE)
	var fresh: Node2D = load(TileMaps.MAPS[VILLAGE].scene).instantiate()
	get_root().add_child(fresh)
	check(back.ok and fresh.apply_changes(back.changes) == "", "reloaded changes go back onto a fresh map")
	check(JSON.stringify(fresh.export_changes()) == JSON.stringify(changes), "fresh map matches the edited one after reload")
	map.queue_free()
	fresh.queue_free()

func test_tile_map_travel() -> void:
	var s = new_session()
	var room: Dictionary = TileMaps.facts(ROOM)
	var village: Dictionary = TileMaps.facts(VILLAGE)
	s._area = ROOM
	s.set_player_position(Vector2(8.5, 4.5) * 16)
	check(s.current_area() == ROOM and s.player_position == Vector2(8.5, 4.5) * 16, "player stands in the room")
	s.set_player_position(Vector2(8.5, 1.5) * 16)
	check(s.player_position == Vector2(8.5, 4.5) * 16, "room wall is not walkable")
	var out: Dictionary = room.exits[0]
	check(not s.travel_tile(out.name).get("ok", false), "room exit too far")
	check(not s.travel_tile("门_0_0").get("ok", false), "unknown exit")
	s.set_player_position(TileMaps.exit_rect(out).get_center())
	check(s.travel_tile(out.name).get("error", "") == "unknown_map" and s.current_area() == ROOM, "the sample room's exit leads to the retired test village: stays put")
	s._area = VILLAGE
	s.set_player_position(village.points["从农场来"])
	check(s.current_area() == VILLAGE and s.player_position == village.points["从农场来"], "player stands in the village")
	check(s.view().get("area", "") == VILLAGE, "view works on a tile map")
	check(s.save_game(temp_root + "/tile_travel.json").ok, "save on a tile map")
	var restored = Session.new()
	restored.configure_map("clear_farm")
	check(restored.load_game(temp_root + "/tile_travel.json").ok and restored.current_area() == VILLAGE and restored.player_position == s.player_position, "tile map and position persist")
	# 2026-11-23 补做室内后：风铃巷所有门（含两栋空屋）均已接上各自室内，能正常进出。
	var lane: Dictionary = TileMaps.facts("furinkoji")
	check(lane.exits.filter(func(e): return e.kind == "门").all(func(e): return not World.tile_target(e).is_empty()), "every furinkoji door (including both vacant houses) leads into its room")
	var tailor_door: Dictionary = lane.exits.filter(func(e): return str(e.to) == "room_裁缝空屋")[0]
	var book_door: Dictionary = lane.exits.filter(func(e): return str(e.to) == "room_修书空屋")[0]
	restored._area = "furinkoji"
	restored.set_player_position(TileMaps.exit_rect(tailor_door).get_center() + Vector2(0, 16))
	check(restored.travel_tile(tailor_door.name).ok and restored.current_area() == "room_vacant_tailor", "tailor vacant house door leads into room_vacant_tailor")
	restored._area = "furinkoji"
	restored.set_player_position(TileMaps.exit_rect(book_door).get_center() + Vector2(0, 16))
	check(restored.travel_tile(book_door.name).ok and restored.current_area() == "room_vacant_book", "book vacant house door leads into room_vacant_book")
	restored._area = VILLAGE
	# 2026-11-13 斗虫塔的门（36,30）室内等斗虫会话定，先锁着，不算
	check(village.exits.filter(func(e): return e.kind == "门" and str(e.to) != "bug_tower_1f").all(func(e): return not World.tile_target(e).is_empty()), "every shop street door leads into its room")
	check(restored._visited.has(VILLAGE), "the village counts as a chronicle footprint (a world area since 2026-11-05)")

func test_village_in_world() -> void:
	var s = new_session()
	var village: Dictionary = TileMaps.facts(VILLAGE)
	check(World.AREAS.has(VILLAGE) and World.size(VILLAGE) == Vector2(village.size) * 16.0, "the village is a world area sized by its tile map")
	var farm: Dictionary = TileMaps.facts("farm")
	var west: Dictionary = farm.exits.filter(func(e): return e.kind == "出口")[0]
	check(farm.size == Vector2i(Map.WIDTH, Map.HEIGHT) and World.AREAS.farm.get("tile", false), "the farm is a 96x80 tile map")
	s._area = "farm"
	s.set_player_position(TileMaps.exit_rect(west).get_center())
	check(World.tile_exit_at("farm", s.player_position) == west.name, "walking into the farm west exit finds it")
	check(s.travel_tile(west.name).ok and s.current_area() == VILLAGE and World.walkable(VILLAGE, s.player_position), "the farm west exit leads into the village")
	check(World.tile_exit_at(VILLAGE, s.player_position) == "", "arriving does not stand in the way back")
	var east: Dictionary = village.exits.filter(func(e): return e.to == "farm_formal")[0]
	check(World.tile_exit_at(VILLAGE, TileMaps.exit_rect(east).get_center()) == east.name, "walking into the east exit finds it")
	s.set_player_position(TileMaps.exit_rect(east).get_center() - Vector2(8, 0))
	check(s.travel_tile(east.name).ok and s.current_area() == "farm" and s.player_position == farm.points["从流萤商店街来"] and World.tile_exit_at("farm", s.player_position) == "", "the village east exit leads back to the farm, clear of the way out")
	check(Map.SITES.shipping_bin.area == "farm" and World.walkable("farm", Vector2(Map.SITES.shipping_bin.position[0], Map.SITES.shipping_bin.position[1]) + Vector2(0, 14)), "the shipping bin stands on the new farm")
	# 2026-11-07 五家店挪进各自屋里的柜台前（营业时间店主站在柜台后面）；渔具摊在汐见港的摊前、早市在商店街。
	for id in ["mira_grocery", "laotie_blacksmith", "ahu_insect_shop", "azhu_workshop", "suhe_ranch"]:
		var site: Dictionary = Map.SITES[id]
		check(str(site.area).begins_with("room_") and Vector2(site.position[0], site.position[1]).distance_to(TileMaps.facts(site.area).points["柜台前"]) < 1.0 and World.walkable(site.area, Vector2(site.position[0], site.position[1])), id + " stands at its counter")
	for pair in [["laozhou_fishing", "shiomi_harbor", "鱼具摊"], ["saturday_market", VILLAGE, "早市"]]:
		var site: Dictionary = Map.SITES[pair[0]]
		check(site.area == pair[1] and Vector2(site.position[0], site.position[1]) == TileMaps.facts(site.area).points[pair[2]], pair[0] + " stands at " + pair[2])
	check(Vector2(Map.SITES.shipping_bin.position[0], Map.SITES.shipping_bin.position[1]) == farm.points["出货箱"] and Map.SPAWN.distance_to(farm.points["开场·家门口"]) < 1.0 and Map.HOME_DOOR == farm.points["家门口"], "farm sites match the map points")
	check(Map.water_kind_at(farm.points["池塘边"] - Vector2(0, 40)) == "pond" and World.fishing_site_near("farm", farm.points["池塘边"] - Vector2(0, 40)) == "pond" and World.fishing_scene_near("farm", farm.points["池塘边"] - Vector2(0, 40)) == "pond", "the farm pond can be fished")
	var lake_shore := World.fishing_shore("mirror_lake", "lake")
	var sea_shore := World.fishing_shore("shionone_beach", "sea")
	check(World.fishing_scene_near("mirror_lake", lake_shore) == "lake" and World.fishing_scene_near("shionone_beach", sea_shore) == "sea" and World.fishing_scene_near("farm", Vector2(-50, -50)) == "", "fishing shows the lake art at the lake and the sea art at the beach")
	check(Vector2(Map.ORDER_BOARD.position[0], Map.ORDER_BOARD.position[1]) == village.points["告示板前"] and Map.npc_spot("village_square") == village.points["广场"], "board and square at their village points")
	check(World.walkable(VILLAGE, Vector2(1080, 120)) and World.fishing_site_near(VILLAGE, Vector2(1080, 120)) == "river", "the spring river in the village can be fished")   # 2026-11-23 商店街第二版：北边泉川西岸
	# 旧的三个暂定村民的站点（2026-11-07 起村民按 config/villagers.json 的地点走，这些点只留着不用）。
	for id in ["mayor_home", "village_office", "priest_home", "maiden_home", "temple_gate", "temple_garden", "meadow_path"]:
		check(World.AREAS.has(Map.npc_area(id)) and World.walkable(Map.npc_area(id), Map.npc_spot(id)), id + " stands on a world map")
	check(World.walkable(Map.TEMPLE_SITE.area, Vector2(Map.TEMPLE_SITE.position[0], Map.TEMPLE_SITE.position[1])), "the temple gateway stands on a world map")

## 崖套件（tools/art/map_format/map_cliff.gd）：样例地图里每种件摆在该摆的格上，挡路对；在“高台数据”上新涂一块
## （编辑器里涂也是改这一层），显示和挡路跟着变。
func test_tile_map_cliff_kit() -> void:
	var map: Node2D = load("res://tools/art/map_format/demo/cliff_demo.tscn").instantiate()
	get_root().add_child(map)
	var cliff = map.get_node("高台")
	cliff.rebuild()
	var kit: Dictionary = cliff.KIT
	var shown := func(c: Vector2i) -> Vector2i: return cliff._layer.get_cell_atlas_coords(c)
	check(shown.call(Vector2i(2, 2)) == kit.nw.at, "north-west corner")
	check(shown.call(Vector2i(12, 2)) == kit.ne.at, "north-east corner")
	check(shown.call(Vector2i(7, 4)) == kit.cw.at and shown.call(Vector2i(7, 6)) == kit.cw.at + Vector2i(0, 2), "face tucked under the lower block: west inner corner")
	check(shown.call(Vector2i(6, 5)) == kit.e_c.at, "east rim beside the inner corner")
	check(shown.call(Vector2i(2, 7)) == kit.sw.at and shown.call(Vector2i(6, 7)) == kit.se.at, "outer corners of the lower block")
	check(shown.call(Vector2i(21, 5)) == kit.ce.at and shown.call(Vector2i(22, 6)) == kit.w_c.at, "mirrored L: east inner corner and its rim")
	var blocked: PackedByteArray = map.blocked_grid()
	var at := func(c: Vector2i) -> int: return blocked[c.y * map.size.x + c.x]
	check(at.call(Vector2i(4, 3)) == 0 and at.call(Vector2i(4, 2)) == 1 and at.call(Vector2i(7, 5)) == 1 and at.call(Vector2i(7, 7)) == 0, "plateau top walkable, rim and face blocked, ground below free")
	var before := Array(blocked).count(1)
	var data: TileMapLayer = cliff.data_layer()
	for y in range(13, 16):
		for x in range(20, 24):
			data.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	var after: PackedByteArray = map.blocked_grid()
	check(shown.call(Vector2i(20, 13)) == kit.nw.at and shown.call(Vector2i(23, 17)) == kit.se.at + Vector2i(0, 2), "newly painted plateau gets its kit pieces")
	check(Array(after).count(1) > before and after[14 * map.size.x + 21] == 0, "newly painted plateau blocks its rim and faces, top stays walkable")
	for part in [
		[Vector2i(5, 14), cliff.NORTH_INSIDE_NE],
		[Vector2i(10, 14), cliff.NORTH_INSIDE_NW],
		[Vector2i(16, 12), cliff.NARROW_NORTH],
		[Vector2i(16, 14), cliff.NARROW_MIDDLE],
		[Vector2i(16, 18), cliff.NARROW_SOUTH + Vector2i(0, 2)],
		[Vector2i(11, 18), cliff.STAIR_SOUTH + Vector2i(0, 2)],
	]:
		check(cliff._layer.get_cell_source_id(part[0]) == 1 and shown.call(part[0]) == part[1], "extra cliff piece at " + str(part[0]))
	check(after[16 * map.size.x + 11] == 0 and after[18 * map.size.x + 11] == 0
		and after[17 * map.size.x + 10] == 1 and after[14 * map.size.x + 16] == 1,
		"demo stair opens only its own column; the face and narrow cliff still block")
	cliff.set_season("winter")
	cliff.flush_visual_changes()
	check(cliff._layer.tile_set.get_source(1).texture.resource_path.ends_with("/winter/cliff_extra.png"),
		"cliff extensions switch along with the main atlas")
	check(map.blocked_grid() == after, "seasonal cliff art preserves collision")
	map.queue_free()

## 沿大石阶下沿和原路口抽查实际接面。仅查贴图尺寸会漏掉整条露草的缝。
func test_farmhouse_path_join() -> void:
	var map: Node2D = load(TileMaps.MAPS["farm"].scene).instantiate()
	get_root().add_child(map)
	var join: Sprite2D = map.get_node("地面/农舍门前土路接面")
	for season in ["spring", "summer", "autumn", "winter"]:
		map.set_season(season)
		var path := join.texture.resource_path
		var img := Image.new()
		var decoded := img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK
		var covered := decoded and path.ends_with("/%s/farmhouse_dirt_join.png" % season)
		for point in [Vector2(726, 271), Vector2(744, 272), Vector2(761, 271), Vector2(738, 279), Vector2(737, 289)]:
			var px := Vector2i(join.to_local(point) - join.get_rect().position)
			covered = covered and Rect2i(Vector2i.ZERO, img.get_size()).has_point(px) and img.get_pixelv(px).a > 0.95
		check(covered, season + " dirt covers the space between the stone threshold and the lane")
	map.free()

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(124))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_tile_map_registry()
	test_farmhouse_path_join()
	test_every_door_reachable()
	test_tile_map_changes_save_and_load()
	test_tile_map_travel()
	test_village_in_world()
	test_tile_map_cliff_kit()
	print("Clear farm tile maps: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
