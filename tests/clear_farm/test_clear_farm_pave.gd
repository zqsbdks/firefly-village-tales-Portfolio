extends SceneTree
## 玩家铺地正式入口（拿地砖/木板路物品铺地、扣物品、存档读档保留、用镐拆回物品）与温室修复前后外观切换回归测试。

const Map = preload("res://runtime/clear_farm_map.gd")
const MapDefs = preload("res://tools/art/map_format/map_defs.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const Config = preload("res://runtime/game_config.gd")

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		push_error("test_clear_farm_pave timed out after 300s")
		quit(1)
	)
	call_deferred("_run_all")


func _find_soft_tile(exclude: Array = []) -> Vector2i:
	var f: Dictionary = TileMaps.facts("farm")
	var cleared: Dictionary = farm.session._cleared(farm.session._snapshot())
	var center := Vector2i((farm.player.position / 16.0).floor())
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var c := center + Vector2i(dx, dy)
			if c in exclude:
				continue
			if c.x < 0 or c.y < 0 or c.x >= f.size.x or c.y >= f.size.y:
				continue
			if Map.greenhouse_tile(c) or Map.reserved(c):
				continue
			if not Map.obstacle_at(c, cleared).is_empty():
				continue
			var idx := c.y * int(f.size.x) + c.x
			if f.blocked[idx] == 0:
				var g: Dictionary = MapDefs.GROUND[f.ground[idx]]
				if g.get("soft", false) and g.get("place", false) and Map.cultivable(c, cleared) and not farm.plots.has(Map.plot_id(c)):
					return c
	return Vector2i(-1, -1)


func _select_item(item_id: String) -> void:
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	for i in slots.size():
		if slots[i] is Dictionary and str(slots[i].get("id", "")) == item_id:
			farm.hotbar_row = i / 12
			farm._select_slot(i % 12)
			return
	push_error("item not in inventory: " + item_id)


func _grant(items: Dictionary, money: int = 0) -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	var slots: Array = doc.state.slots.filter(func(slot): return slot != null)
	for id in items:
		var left := int(items[id])
		while left > 0:
			var amount := mini(left, 99)
			slots.append({"id": str(id), "quantity": amount, "quality": 0})
			left -= amount
	doc.state.slots = slots
	if money != 0:
		doc.state.money = int(doc.state.money) + money
	var candidate = s._ledger()
	var loaded: Dictionary = candidate.load_json(JSON.stringify(doc))
	check(loaded.get("ok", false), "resource fixture valid: " + str(loaded))
	s.ledger = candidate
	farm._sync_view(true)


func _test_pave_unpave_and_save() -> void:
	var tile := _find_soft_tile()
	check(tile.x >= 0, "found open soft tile near player on farm")
	if tile.x < 0:
		return
	_grant({"decor_path": 3, "tile_11_3": 2})
	check(farm._quantity("decor_path") == 3 and farm._quantity("tile_11_3") == 2, "granted paving items")

	# 拿着石板路（decor_path）对地面使用：铺下并扣物品
	var stand_pos: Vector2 = Map.tile_center(tile) + Vector2(0, 16)
	farm.player.position = stand_pos
	farm.session.set_player_position(stand_pos)
	_select_item("decor_path")
	check(farm.tool < 0 and farm.held_id == "decor_path", "holding decor_path in hand")
	check(farm.session.can_pave_at(tile) and farm._can_pave_tile(tile), "preview uses the farm paving rule")
	var r1: Dictionary = farm.act(tile)
	check(r1.get("ok", false), "paving decor_path succeeds")
	farm._sync_view(true)
	check(farm._quantity("decor_path") == 2, "paving consumes 1 decor_path")
	var fl: TileMapLayer = farm.tile_maps["farm"].get_node("玩家地砖/地砖数据")
	check(fl.get_cell_source_id(tile) >= 0 and MapDefs.FLOOR[MapDefs.index_of(fl.get_cell_atlas_coords(tile))].id == "floor_stone", "floor_stone appears on tile map")

	# 同一格不能重复铺、不能再锄地
	var r_dup: Dictionary = farm.act(tile)
	check(not r_dup.get("ok", false) and r_dup.get("error", "") == "already_paved", "cannot pave twice on same tile")
	check(not farm._can_pave_tile(tile), "the same rule disables preview on a placed path")
	_select_item("hoe")
	var r_till: Dictionary = farm.act(tile)
	check(not r_till.get("ok", false) and r_till.get("error", "") == "already_paved", "cannot till paved tile: " + str(r_till))

	# 拿木板路（tile_11_3）铺在另一格
	var tile2 := _find_soft_tile([tile])
	check(tile2.x >= 0, "found second open soft tile")
	if tile2.x >= 0:
		var stand2: Vector2 = Map.tile_center(tile2) + Vector2(0, 16)
		farm.player.position = stand2
		farm.session.set_player_position(stand2)
		_select_item("tile_11_3")
		var r2: Dictionary = farm.act(tile2)
		check(r2.get("ok", false), "paving tile_11_3 succeeds")
		farm._sync_view(true)
		check(farm._quantity("tile_11_3") == 1, "paving consumes 1 tile_11_3")
		check(fl.get_cell_source_id(tile2) >= 0 and MapDefs.FLOOR[MapDefs.index_of(fl.get_cell_atlas_coords(tile2))].id == "tile_11_3", "tile_11_3 appears on tile map")
		var ground = fl.get_parent()
		ground.flush_visual_changes()
		var wood: TileMapLayer = ground.get_node("tile_11_3")
		var material := wood.material as ShaderMaterial
		check(material != null and material.get_shader_parameter("stone_tex") == load("res://assets/items/tile/tile_11_3_texture.png"),
			"wood paving samples the original plank grain and nail texture")
		var west := tile2 + Vector2i.LEFT
		var north := tile2 + Vector2i.UP
		var previous_west := fl.get_cell_atlas_coords(west)
		var previous_north := fl.get_cell_atlas_coords(north)
		var wood_data := fl.get_cell_atlas_coords(tile2)
		check(wood.position == Vector2.ZERO and wood.get_cell_atlas_coords(tile2) == Vector2i.ZERO,
			"isolated wood uses mask zero on the data cell even beside other paving")
		fl.set_cell(west, 0, wood_data)
		fl.set_cell(north, 0, wood_data)
		ground.rebuild()
		check(wood.get_cell_atlas_coords(tile2) == Vector2i(1, 2)
			and wood.get_cell_atlas_coords(west) == Vector2i(2, 0)
			and wood.get_cell_atlas_coords(north) == Vector2i(0, 1),
			"wood elbow and the two exposed ends use the cardinal masks")
		fl.set_cell(west, 0, previous_west)
		fl.set_cell(north, 0, previous_north)
		ground.rebuild()
		check(wood.get_cell_atlas_coords(tile2) == Vector2i.ZERO, "removing neighboring planks restores the isolated tile")

	# 存档并读档：地砖和物品数量都保留
	farm.player.position = stand_pos
	farm.session.set_player_position(stand_pos)
	var save_path: String = farm.save_root + "pave_test.json"
	check(farm.session.save_game(save_path).ok, "save game with paved tiles")
	check(farm._load_save(save_path).get("ok", false), "load game with paved tiles")
	farm._close_modal()
	farm._sync_view(true)
	fl = farm.tile_maps["farm"].get_node("玩家地砖/地砖数据")
	check(fl.get_cell_source_id(tile) >= 0, "paved decor_path survives save and load")
	check(farm._quantity("decor_path") == 2, "remaining decor_path quantity survives save and load")

	# 用镐拆回：地砖消失并退回 1 个物品
	_select_item("pickaxe")
	var r_unpave: Dictionary = farm.act(tile)
	check(r_unpave.get("ok", false), "pickaxe unpaves decor_path: " + str(r_unpave))
	farm._sync_view(true)
	check(fl.get_cell_source_id(tile) < 0, "floor removed from tile map after unpave")
	check(farm._quantity("decor_path") == 3, "unpaving refunds 1 decor_path")


func _test_public_map_stays_clear() -> void:
	var s = farm.session
	s._area = "shop_street"
	var tile := Vector2i(45, 43)
	s.set_player_position(Map.tile_center(tile))
	check(not s.can_pave_at(tile), "public plaza never previews a player path")
	check(s.command("pave", {"plot_id": Map.plot_id(tile), "item_id": "decor_path"}).get("error", "") == "wrong_area",
		"the public plaza rejects player paths")
	check(s.command("decor_place", {"item_id": "decor_path", "x": tile.x, "y": tile.y, "dir": "down"}).get("error", "") == "home_inside_required",
		"the public plaza rejects home furniture")
	s._area = "farm"


func _test_greenhouse_exterior() -> void:
	check(not farm.greenhouse_nodes.is_empty(), "farm has greenhouse exterior sprite")
	if farm.greenhouse_nodes.is_empty():
		return
	var node: Sprite2D = farm.greenhouse_nodes[0]
	check(node.texture != null and node.texture.resource_path.ends_with("house_旧温室.png"), "unrepaired greenhouse shows ruined exterior")
	# 解锁温室钥匙并修复温室
	_grant({
		"wood": 100,
		"stone": 100,
		"iron_ore": 10,
		"wild_onion": 1,
		"wild_berry": 1,
		"mushroom": 1,
		Config.item_id_by_name("松茸"): 1,
	}, 9000)
	farm.session._area = "museum_1f"
	farm.session.set_player_position(TileMaps.facts("museum_1f").points["服务台前"])
	for item in ["wild_onion", "wild_berry", "mushroom", Config.item_id_by_name("松茸")]:
		check(farm.session.command("naturalist_donate", {"item_id": item}).get("ok", false), "donate " + item)
	check(farm.session.command("naturalist_claim", {"chapter": "wild"}).get("ok", false), "claim greenhouse_key")
	farm.session._area = Map.SITES.azhu_workshop.area
	farm.session.set_player_position(Vector2(Map.SITES.azhu_workshop.position[0], Map.SITES.azhu_workshop.position[1]))
	for i in 500:
		if int(farm.session.view().minute) >= 540:
			break
		farm.session.advance_time(10.0, false)
	check(farm.session.command("repair_greenhouse", {}).get("ok", false), "repair greenhouse")
	farm._sync_view(true)
	check(node.texture != null and node.texture.resource_path.ends_with("house_tiles_greenhouse.png"), "repaired greenhouse switches to repaired exterior texture")


func _run_all() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/pave_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.guide.enabled = false
	farm.start_new_game()
	farm._close_modal()
	_test_pave_unpave_and_save()
	_test_public_map_stays_clear()
	_test_greenhouse_exterior()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "pave_test.json"))
	farm.queue_free()
	await process_frame
	print("Clear farm pave: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
