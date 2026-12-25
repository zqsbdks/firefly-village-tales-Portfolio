extends RefCounted
## 鼠标右键与光标共用的只读选格。只查当前图、身边一圈；不构造全世界树表，不执行命令。
const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const Config = preload("res://runtime/game_config.gd")
const Seats = preload("res://runtime/seats.gd")
const Home = preload("res://runtime/home_layout.gd")
const Switch = preload("res://runtime/furniture_switch.gd")
const Boxes = preload("res://runtime/insect_box_layout.gd")
const Debris = preload("res://runtime/wild_debris.gd")
const Story = preload("res://runtime/main_story.gd")
const Loc = preload("res://runtime/localization.gd")
const MuseumView = preload("res://ui/clear_farm/museum_view.gd")
const FestivalGames = preload("res://runtime/festival_games.gd")
const Grandparents = preload("res://runtime/grandparents.gd")

static func pick(f, world: Vector2) -> Dictionary:
	var tile := Vector2i((world / 16.0).floor())
	if not f.started or f.player == null: return {}
	var errand: Dictionary = f.state.get("errand", {})
	var target: Dictionary = f._errand_hand_in()
	var errand_box := Rect2(Vector2(tile) * 16, Vector2(16, 16))
	if not target.is_empty() and _on(tile, Vector2(target.x, target.y)):
		return _result("hand", f._finish_errand, errand_box)
	if errand.has("find") and not errand.found and not errand.done and str(errand.find.area) == f.area and _near_on(f, tile, Vector2(errand.find.x, errand.find.y), 30):
		return _result("hand", f._search_errand, errand_box)
	# 村民按当前显示的位置选；睡着或不方便交谈时不报可对话。
	var npc := {}
	var npc_distance := 16.0
	for c in f.local_characters:
		if str(c.get("area", "farm")) != f.area or not c.get("visible", true): continue
		var feet := Vector2(c.position[0], c.position[1])
		var d := world.distance_to(feet + Vector2(0, -12))
		if f.player.position.distance_to(feet) <= Map.NPC_REACH and d <= npc_distance:
			var kind := ("gift" if f._hand_gift(str(c.id)) != "" else "talk") if c.get("available", false) else ""
			npc = _result(kind, f.show_npc.bind(str(c.id)), Rect2(feet + Vector2(-10, -34), Vector2(20, 36)))
			npc_distance = d
	if not npc.is_empty(): return npc
	# 村民上半身可跨出身边一格，交谈按脚下 NPC_REACH；其他物件仍按工具选格距离。
	if not f._within_reach(tile): return {}
	var box := Rect2(Vector2(tile) * 16, Vector2(16, 16))
	if f.area=="temple_honden" and Rect2i(8,9,6,1).has_point(tile) and f.session.near_fusion_altar(): return _result("hand",f.show_fusion.bind(""),box)
	var seat_pick := {}
	var distance := INF
	for seat in f.session.seats(f.area):
		if not (seat.cells as Rect2i).has_point(tile) or f.session.who_sits(str(seat.id)) != "": continue
		if Seats.distance(seat, f.player.position if f.player.seat_pose == "" else f.session.player_position) > Seats.REACH: continue
		var d := (seat.pos as Vector2).distance_to(box.get_center())
		if d < distance: seat_pick = seat; distance = d
	if not seat_pick.is_empty():
		return _result("hand", f._lie_down.bind(seat_pick) if str(seat_pick.pose) == "lie" else f._sit_on.bind(seat_pick), box)
	if f.area in ["home", "home_2f"]: return _home(f, tile, box)
	# 门用地图出口的实际占格；人物可达范围沿用进门判定，不把门旁的空地算成门。
	if TileMaps.has(f.area):
		for e in TileMaps.facts(f.area).get("exits", []):
			if e.kind != "门" or not TileMaps.exit_rect(e).has_point(box.get_center()): continue
			if not TileMaps.exit_rect(e).grow(12).has_point(f.player.position): continue
			var dest := World.tile_target(e)
			if not dest.is_empty() and TileMaps.has(str(dest.area)):
				return _result("hand", f._enter_door.bind(str(e.name)), box)
			if dest.is_empty(): return _result("hand", f.tell.bind(Loc.t(World.shut_door_hint(f.area, str(e.name)))), box)
	for id in Map.SITES:
		if Map.SITES[id].area != f.area: continue
		var at: Vector2 = f._site_position(id)
		if _on(tile, at) and f.player.position.distance_to(at) <= float(Map.SITES[id].reach):
			return _result("hand", f.show_shipping if id == "shipping_bin" else f.show_tower.bind(id) if str(id).begins_with("tower_") else f.show_shop.bind(id), box)
	if f._near_order_board() and _on(tile, Vector2(Map.ORDER_BOARD.position[0], Map.ORDER_BOARD.position[1])):
		return _result("hand", f.show_season_order, box)
	if f._tower_board_near() and _on(tile, f._tower_board_foot() + Vector2(0, 6)):
		return _result("hand", f.show_tower_board, box)
	var gate := World.gate_at(f.area, box.get_center())
	if gate != "" and not gate in f.state.get("gates", []) and World.gate_near(f.area, f.player.position) == gate: return _result("hand", f.show_gate.bind(gate), box)
	if f.area == str(World.BOAT.area):
		for end in ["dock", "island"]:
			if _near_on(f, tile, World.boat_at(end), World.BOAT_REACH): return _result("hand", f._boat.bind(end), box)
	if f._fortune_near() and _on(tile, f._fortune_at): return _result("hand", f.show_fortune, box)
	for id in Story.LORE:
		if Story.LORE[id].has("at") and str(Story.LORE[id].get("area", "")) == f.area and _on(tile, Story.lore_at(id)) and f.player.position.distance_to(Story.lore_at(id)) <= Story.REACH:
			return _result("inspect", f._read_lore.bind(id), box)
	if f.area == Story.RUIN_AREA:
		for id in Story.RUINS:
			if _on(tile, Story.board_at(id)) and f.player.position.distance_to(Story.board_at(id)) <= Story.REACH:
				return _result("hand", f.show_ruin.bind(id), box)
	if f.area == "greenhouse":
		var gplot := Map.machine_plot_id("greenhouse", tile)
		var gmachine: Dictionary = f._machine_at(gplot)
		if not gmachine.is_empty():
			return _result("hand", f._switch_use.bind("m:" + gplot) if Switch.saved(str(gmachine.device)) else f.show_machine.bind(gplot), box)
	if f.area == World.FARM:
		if _on(tile, Map.HOME_DOOR) and Map.near_home(f.player.position, f.cleared): return _result("hand", f._go_home, box)
		if _on(tile, Map.farm_point("邮筒")) and Map.near_mailbox(f.player.position): return _result("hand", f.show_mailbox, box)
		if _on(tile, Map.farm_point("宠物窝")) and Map.near_pet_bed(f.player.position): return _result("hand", f.show_pet, box)
		if Map.well_tile(tile) and Map.near_well(f.player.position) and f._quantity("watering_can") > 0: return _result("hand", f._command.bind("refill", {}), box)
		var machine: Dictionary = f._machine_at(Map.plot_id(tile))
		if not machine.is_empty():
			return _result("hand", f._switch_use.bind("m:" + Map.plot_id(tile)) if Switch.saved(str(machine.device)) else f.show_machine.bind(Map.plot_id(tile)), box)
		for id in f.orchard_nodes:
			if _on(tile, Map.orchard_center(id)) and f.player.position.distance_to(Map.orchard_center(id)) <= Map.REACH * 0.7: return _result("hand", f.tap_orchard.bind(id), box)
		if Map.pen_rect().has_point(box.get_center()) and Map.near_pen(f.player.position): return _result("hand", f.show_pen, box)
	if f.area == Map.TEMPLE_SITE.area and _on(tile, Vector2(Map.TEMPLE_SITE.position[0], Map.TEMPLE_SITE.position[1])) and Map.near_temple(f.player.position): return _result("hand", f.show_temple, box)
	if f.area == Map.OLD_MINE_SITE.area and _on(tile, Vector2(Map.OLD_MINE_SITE.position[0], Map.OLD_MINE_SITE.position[1])) and Map.near_old_mine(f.player.position): return _result("hand", f.show_old_mine, box)
	if f.area in World.BARNS:
		var points: Dictionary = TileMaps.facts(f.area).get("points", {})
		var animals: Array = f.state.get("livestock", {}).get("animals", [])
		for i in animals.size():
			var point := "栏位%d" % (i + 1)
			if not animals[i].get("outdoors", false) and points.has(point) and _on(tile, points[point]): return _result("hand", f.show_pen, box)
	# 收获仍可右键执行；需要工具的作物不换光标。
	if f.area == World.FARM or (f.area == "greenhouse" and Map.greenhouse_tile(tile)):
		var plot: Dictionary = f.plots.get(Map.plot_id(tile), {})
		if plot.get("stage", "") == "harvest":
			return _result("" if f.session.is_grain_crop(str(plot.get("crop", ""))) else "hand", _harvest.bind(f, plot), box)
		if plot.get("withered", false): return _result("hand", f._command.bind("clear_withered", {"plot_id": plot.id}), box)
	var key := Debris.key_of(f.area, tile)
	if f.player.position.distance_to(box.get_center()) <= Map.FORAGE_REACH and Debris.KINDS.get(str(f.state.get("debris", {}).get(key, {}).get("kind", "")), {}).get("hand", false):
		return _result("hand", f._hit_debris.bind(key, "hand"), box)
	for drop in f.state.get("wind_drops", []):
		if str(drop.area) == f.area and _near_on(f, tile, Vector2(drop.x, drop.y), Map.FORAGE_REACH): return _result("hand", f._command.bind("wind_pick", {"drop_id": str(drop.id)}), box)
	for id in Map.FORAGE_SPOTS:
		if Map.forage_area(id) == f.area and _near_on(f, tile, Map.forage_spot(id), Map.FORAGE_REACH) and f._forage_point(id).get("available", false):
			return _result("hand", f._command.bind("forage_gather", {"spot_id": id}), box)
	for id in Map.CAPTURE_SPOTS:
		if Map.capture_area(id) == f.area and _near_on(f, tile, Map.capture_spot(id), Map.CAPTURE_REACH) and f._capture_ready(id):
			return _result("hand", f._hero_play.bind("net", f._capture_bug.bind(id)), box)
	for id in Map.STONE_SPOTS:
		if Map.stone_area(id) == f.area and _near_on(f, tile, Map.stone_spot(id), Map.STONE_REACH) and f._stone_point(id).get("available", false): return _result("hand", f.investigate.bind("stone", id), box)
	for id in Map.BUSH_SPOTS:
		if Map.bush_area(id) == f.area and _near_on(f, tile, Map.bush_spot(id), Map.STONE_REACH) and f._bush_point(id).get("available", false): return _result("hand", f.investigate.bind("bush", id), box)
	for pile in f.state.get("leaf_piles", []):
		if str(pile.area) == f.area and pile.available and _near_on(f, tile, Vector2(pile.x, pile.y), Map.STONE_REACH): return _result("hand", f.investigate.bind("leaves", str(pile.id)), box)
	for spot in f.state.get("search_spots", []):
		if str(spot.area) != f.area or not spot.available or not _near_on(f, tile, Vector2(spot.x, spot.y), Map.STONE_REACH): continue
		return _result("hand", f._command.bind("shallow_search", {"spot_id": str(spot.id)}) if str(spot.kind) == "shallow" else f.investigate.bind(str(spot.kind), str(spot.id)), box)
	for b in World.big_obstacles(f.area):
		if not b.chest.is_empty() and Vector2i(b.chest.cell) == tile and str(b.id) in f.state.get("big_cleared", []) and not str(b.id) in f.state.get("big_chests", []):
			return _result("hand", f._command.bind("nook_chest", {"id": str(b.id)}), box)
	return _other_points(f, tile, box)

static func _other_points(f, tile: Vector2i, box: Rect2) -> Dictionary:
	for lamp in f.state.get("lamps", []):
		if str(lamp.area) == f.area and _near_on(f, tile, Vector2(lamp.x, lamp.y), 40): return _result("hand", f._use_lamp.bind(lamp), box)
	for trap in f.state.get("traps", []):
		if str(trap.area) == f.area and _near_on(f, tile, Vector2(trap.x, trap.y), 40):
			return _result("hand" if trap.get("ready", false) else "inspect", f._command.bind("trap_collect", {"trap_id": str(trap.id)}) if trap.get("ready", false) else f.tell.bind(preload("res://runtime/localization.gd").t("ui.cursor.trap_not_ready")), box)
	for tree in f.state.get("honey_trees", []):
		if str(tree.area) == f.area and tree.get("ready", false) and _near_on(f, tile, Vector2(tree.x, tree.y), 40): return _result("hand", f._command.bind("honey_collect", {"tree_key": str(tree.key)}), box)
	for id in Map.PUDDLE_SPOTS:
		if Map.puddle_area(id) == f.area and _near_on(f, tile, Map.puddle_spot(id), Map.STONE_REACH) and f._puddle_point(id).get("available", false): return _result("hand", f._command.bind("puddle_scoop", {"puddle_id": id}), box)
	if f.pet_task.get("kind", "") == "treasure" and _near_on(f, tile, f.pet_task.at, Map.FORAGE_REACH): return _result("hand", _pet_dig.bind(f), box)
	if f._pet_follows() and is_instance_valid(f.pet_node) and _near_on(f, tile, f.pet_node.position, Map.REACH): return _result("hand", f.show_pet, box)
	var festival: Dictionary = f.session.festival_status()
	if not festival.is_empty() and str(festival.get("area", "")) == f.area:
		if _near_on(f, tile, Vector2(festival.center[0], festival.center[1]), 40): return _result("hand", f.show_festival, box)
		if festival.get("open", false):
			var game := FestivalGames.game_of(str(festival.get("festival_id", "")))
			if game in ["stamps", "lanterns"]:
				var points := FestivalGames.points(game)
				for id in points:
					if points[id][0] == f.area and _near_on(f, tile, points[id][1], FestivalGames.POINT_REACH): return _result("hand", f._festival_point_action.bind(game, id), box)
	# 博物馆仅在点位格查服务台/展柜，空地不借附近展柜的判定。
	if f.area in MuseumView.Museum.AREAS:
		for at in TileMaps.facts(f.area).get("points", {}).values():
			if not _on(tile, at): continue
			var spot := MuseumView.spot_near(f, f.area, box.get_center())
			if spot != "" and spot == MuseumView.spot_near(f, f.area, f.player.position):
				return _result("hand", MuseumView.show_desk.bind(f) if spot == "desk" else MuseumView.show_hall.bind(f, spot), box)
	if f.area == Story.TREASURY_AREA and _near_on(f, tile, f.session.treasury_spot(), Story.REACH): return _result("inspect", f.show_treasury, box)
	for dig in f.session.grandpa_digs(f.area):
		if str(dig.area) == f.area and _near_on(f, tile, Vector2(dig.at), Grandparents.DIG_REACH): return _result("hand", f._command.bind("grandpa_dig", {"page_id": str(dig.page)}), box)
	# 树仍能右键摇/抹饵；按这一格查，不调用全图树候选表。能砍的树（野树、农场开局的树）提示图换斧头（2026-11-23 用户：
	# 能砍的树和装饰树要一眼分得出；装饰树不在这里，指上去照旧是笔尖）。
	var tree := _tree_at(f, tile)
	if tree != "": return _result("axe", _use_tree.bind(f, tree), box)
	return {}

static func _tree_at(f, tile: Vector2i) -> String:
	var key := ""
	if f.area == World.FARM:
		var plot := Map.plot_id(tile)
		if not Map.TREE_KINDS.has(Map.obstacle_at(tile, f.cleared)) or f.state.get("farm_stumps", {}).has(plot): return ""
		key = "farm|" + plot
	else:
		var index := World.tree_index_at(f.area, Map.tile_center(tile))
		if index < 0 or not World.active_wild_tree(f.area, index): return ""
		key = "%s|%d" % [f.area, index]
		if str(f.state.get("wild", {}).get(key, {}).get("stage", "tree")) != "tree": return ""
	var lightning: Dictionary = f.state.get("lightning", {})
	if lightning.get("burnt", {}).has(key) or lightning.get("removed", {}).has(key): return ""
	return key if f.player.position.distance_to(Map.tile_center(tile)) <= f.session.HONEY_REACH else ""

static func _use_tree(f, key: String) -> void:
	for tree in f.state.get("honey_trees", []):
		if str(tree.key) == key: return
	if f._quantity(f.session._lure_bait()) > 0:
		if f._command("honey_apply", {"tree_key": key}).get("ok", false): f.tell(preload("res://runtime/localization.gd").t("ui.cursor.honey_applied"))
	else: f._shake_tree(key)

static func _pet_dig(f) -> void:
	if f._command("pet_dig", {"treasure_id": str(f.pet_task.id)}).get("ok", false): f.pet_task = {}

static func _home(f, tile: Vector2i, box: Rect2) -> Dictionary:
	if f.area == "home":
		if World.home_tv().has_point(box.get_center()) and f.player.position.distance_to(Home.tv_spot(World.home_level)) <= World.HOME_TV_REACH: return _result("hand", f._tv_use.bind("tv"), box)
		for stove in Home.stoves(World.home_level, f.area):
			if (stove.rect as Rect2i).has_point(tile) and Home.stove_distance(World.home_level, f.area, f.player.position) <= Home.PIECE_REACH: return _result("hand", f.show_cooking, box)
		var altar := Home.altar_rect(World.home_level, f.area)
		if altar.has_point(tile) and Home.altar_distance(World.home_level, f.area, f.player.position) <= Home.ALTAR_REACH: return _result("inspect", f.tell.bind(preload("res://runtime/localization.gd").t("ui.home.altar_look")), box)
		if f.state.get("seed_bag", false) and tile == f.session.seed_bag_spot(): return _result("hand", f._command.bind("seed_bag_open", {}), box)
		if f.state.get("drawer", false) and f.session.drawer_spot().has_point(tile) and f.session.main_story_status().get("seen", {}).has("opening"): return _result("hand", f._open_drawer, box)
	var decor: Dictionary = f.state.get("decor", {}).get(f.area, {})
	for key in decor:
		var item := Config.decor_item(str(decor[key]))
		var cells := Rect2i(Vector2i(int(str(key).get_slice(",", 0)), int(str(key).get_slice(",", 1))), Config.decor_size(decor[key]))
		if not cells.has_point(tile): continue
		var distance := Home.piece_distance(cells, f.player.position)
		if Switch.kind(item) != "" and distance <= float(Switch.rules().get("reach", 22)): return _result("hand", f._switch_use.bind(f.area + ":" + str(key)), box)
		if distance > Home.PIECE_REACH: continue
		var action: String = preload("res://runtime/rule_tables.gd").presentation().home_piece_actions.get(item, "")
		if action == "storage": return _result("hand", f.show_home_storage, box)
		if action == "craft": return _result("hand", f.show_menu.bind("craft"), box)
		if action == "collection": return _result("inspect", f.show_naturalist, box)
		if not Boxes.parse(item).is_empty(): return _result("hand", f.show_insect_box.bind(f.area + ":" + str(key)), box)
	return {}

static func _harvest(f, plot: Dictionary) -> void:
	if f.session.is_grain_crop(str(plot.get("crop", ""))) and f.held_id != f.SICKLE:
		f.tell(preload("res://runtime/localization.gd").t("ui.cursor.grain_sickle"))
		return
	f._split_next = true
	f._command("harvest", {"plot_id": plot.id})
	f._split_next = false

static func _on(tile: Vector2i, at: Vector2) -> bool:
	return tile == Vector2i((at / 16.0).floor())

static func _near_on(f, tile: Vector2i, at: Vector2, reach: float) -> bool:
	return _on(tile, at) and f.player.position.distance_to(at) <= reach

static func _result(kind: String, run: Callable, box: Rect2) -> Dictionary:
	return {"kind": kind, "run": run, "box": box}
