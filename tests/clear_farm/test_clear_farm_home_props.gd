extends SceneTree
## 自己家的画法和挡路（2026-11-11，家园走查）：立着的东西（落地家具连同上面的小件、灶台、配偶房摆设、隔墙墙面、栏杆）
## 各是一个节点，脚底在占地下沿，和人一起按 y 排序，高出占地大半格的人走到后面变淡；墙纸地板 40 种各有图；配偶房摆设挡路。
const AreaView = preload("res://ui/clear_farm/area_view.gd")
const HomeOverlay = preload("res://ui/clear_farm/home_overlay.gd")
const World = preload("res://runtime/clear_world.gd")
const HomeLayout = preload("res://runtime/home_layout.gd")
const Config = preload("res://runtime/game_config.gd")
const HomeDecor = preload("res://ui/clear_farm/home_decor.gd")
const Session = preload("res://runtime/game_session.gd")
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)


func pick(kind: String) -> String:
	var ids: Array = Config.DECOR.keys()
	ids.sort()
	for id in ids:
		if Config.DECOR[id].place == "indoor" and Config.decor_kind(id) == kind and Config.DECOR[id].size == ([2, 1] if kind == "surface" else Config.DECOR[id].size): return str(id)
	return ""


func test_props() -> void:
	World.set_home_level(3)
	var view = AreaView.new()
	view.build("home", null)
	var table := pick("surface")
	var small := pick("top")
	var rug := pick("rug")
	var wall := pick("wall")
	check(table != "" and small != "" and rug != "" and wall != "", "found a table, a small piece, a rug and a wall piece")
	var home := {"6,15": table, "6,15,t": small, "4,17,r": rug, "6,12,w": wall, "10,15": "decor_shelf", "12,18": "decor_bed@left"}
	view.decor = {"home": home}
	view.spouse_room = [{"name": "测量仪三脚架", "color": "8a8a7a", "art": "sp_kuno_saku_1", "rect": [12, 2, 2, 2]}]
	var props: Array = view.home_props()
	var feet: Array = props.map(func(p): return p.foot)
	var stoves: Array = HomeLayout.stoves(3)
	var standing: Array = props.filter(func(p): return p.fade)
	check(standing.size() == stoves.size() + 1 + 3, "stoves, the spouse piece and three floor pieces stand up; the rug stays on the floor layer")
	# 起居室北边的隔墙（第 11 排）：墙面一段段跟人排前后，脚底是墙格下沿；挂在上面的电视、挂件排在墙面后面一点
	var faces: Array = props.filter(func(p): return not p.fade and (p.rect as Rect2).position.y == 11 * 16 and (p.rect as Rect2).size.y == 16 and p.foot.y == 12 * 16)
	check(faces.size() >= 3 and faces.all(func(p): return (p.rect as Rect2).position.x >= 16), "the living room's north wall stands as wall segments")
	check(faces.any(func(p): return (p.rect as Rect2).encloses(Rect2(6 * 16, 11 * 16, 9 * 16, 16))), "one segment runs between the two back-room doors")
	check(props.any(func(p): return not p.fade and p.foot == Vector2(6.5 * 16, 12 * 16 + 0.5)), "the wall piece hangs on that wall, just in front of it")
	check(props.any(func(p): return not p.fade and is_equal_approx(p.foot.y, 194.5)), "the TV on that wall too")
	for st in stoves:
		check(feet.has(Vector2((st.rect.position.x + st.rect.size.x / 2.0) * 16, st.rect.end.y * 16)), "a stove stands on its bottom edge")
	check(feet.has(Vector2(7 * 16, 16 * 16)), "the table's foot is the bottom middle of its footprint")
	var table_prop: Array = props.filter(func(p): return p.foot == Vector2(7 * 16, 16 * 16))
	check(table_prop.size() == 1 and table_prop[0].parts.size() == 2, "the small piece is drawn with its table")
	check(feet.has(Vector2(13.5 * 16, 20 * 16)), "a turned bed is 3 wide, 2 deep: foot at its own bottom edge")
	check(feet.has(Vector2(13 * 16, 4 * 16)), "the spouse piece stands too")
	check(props.all(func(p): return p.parts.all(func(part): return (part.rect as Rect2).end.y <= 0.5)), "every picture sits on or above the foot line")
	view._sync_props(props)
	check(view.props_root != null and view.props_root.y_sort_enabled and view.props_root.get_child_count() == props.size(), "one y-sorted node per standing thing")
	check(view.props_root.get_children().map(func(n): return n.position) == feet, "nodes sit at the feet")
	check(view.y_sort_enabled, "the room view y-sorts with the player")
	var tall: Array = view.occluders.filter(func(o): return o[0].position == Vector2(11 * 16, 16 * 16))
	check(tall.size() == 1, "the tall shelf fades when you walk behind it")
	view._sync_props(view.home_props())
	check(view.props_root.get_child_count() == props.size(), "rebuilding replaces the old nodes")
	view.free()
	var upstairs = AreaView.new()
	upstairs.build(HomeLayout.UPSTAIRS, null)
	upstairs.decor = {"home": home, HomeLayout.UPSTAIRS: {"5,5": "decor_shelf"}}
	upstairs.spouse_room = [{"name": "x", "color": "000000", "rect": [12, 2, 2, 2]}]
	var up_props: Array = upstairs.home_props()
	check(up_props.filter(func(p): return p.fade).size() == 1, "upstairs only stands its own furniture (no stove, no spouse room)")
	check(up_props.any(func(p): return not p.fade and p.foot.y == HomeLayout.size(3, HomeLayout.UPSTAIRS).y * 16), "the balcony rail stands in front of whoever is on the balcony")
	upstairs.decor = {}
	World.set_home_level(0)
	var small_house = AreaView.new()
	small_house.build("home", null)
	check(not small_house._tv_on_face(0), "before level 2 the TV hangs on the outer north wall, drawn with the floor")
	small_house.free()
	upstairs.free()
	World.set_home_level(0)


## 墙纸 20 种、地板 20 种换上都有自己的图（2026-11-11：原来只对上 4 种，别的换上画面不变）。
func test_styles() -> void:
	var view = AreaView.new()
	view.build("home", null)
	var seen := {}
	for id in Config.DECOR:
		var place := str(Config.DECOR[id].place)
		if not place in ["wall", "floor"]: continue
		view.decor = {place: id}
		var path: String = view.style_art(place)
		check(ResourceLoader.exists(path), "%s %s has a picture (%s)" % [place, id, path])
		check(not seen.has(path), "%s %s does not borrow another style's picture" % [place, id])
		seen[path] = id
	check(seen.size() == 40, "20 wallpapers and 20 floors")
	view.decor = {}
	check(view.style_art("wall").ends_with("/wall_earth.png") and view.style_art("floor").ends_with("/floor_wood_light.png"), "the default walls and floor")
	view.free()


## 配偶房的摆设挡路（2026-11-11：原来人能走进三脚架、背包架里）。
func test_spouse_blocks() -> void:
	var pieces: Array = HomeLayout.spouse_pieces(2, "npc.kuno_saku").map(func(p): return {"rect": [p.rect.position.x, p.rect.position.y, p.rect.size.x, p.rect.size.y]})
	check(pieces.size() == 3, "three spouse pieces")
	for p in pieces:
		var r: Array = p.rect
		check(HomeLayout.spouse_blocks(pieces, (Vector2(r[0], r[1]) + Vector2(0.5, 0.5)) * 16) and HomeLayout.spouse_blocks(pieces, (Vector2(r[0] + r[2], r[1] + r[3]) - Vector2(0.5, 0.5)) * 16), "you cannot walk into a spouse piece")
	check(not HomeLayout.spouse_blocks(pieces, Vector2(15.5, 6.5) * 16) and not HomeLayout.spouse_blocks([], Vector2(12.5, 2.5) * 16), "the middle of the room and an unmarried house stay open")
	# 挡住以后配偶房的门口到房间中间还走得通
	var blocked: Array = pieces.map(func(p): return {"rect": Rect2i(int(p.rect[0]), int(p.rect[1]), int(p.rect[2]), int(p.rect[3])), "kind": "block"})
	check(HomeLayout.reachable(2, "home", blocked, [Rect2i(14, 5, 2, 2)]), "the spouse room stays reachable from the front door")


## 后屋最下一排（被起居室北墙墙面盖住的那排）不能摆家具（2026-11-11 主管定）；人照旧能站。
func test_behind_wall() -> void:
	for level in [0, 1]:
		var none := true
		for y in HomeLayout.size(level).y:
			for x in HomeLayout.size(level).x:
				if HomeLayout.behind_wall(level, "home", Vector2i(x, y)): none = false
		check(none, "level %d has no hidden row" % level)
	var hidden: Array = []
	for y in HomeLayout.size(2).y:
		for x in HomeLayout.size(2).x:
			if HomeLayout.behind_wall(2, "home", Vector2i(x, y)): hidden.append(Vector2i(x, y))
	check(hidden.size() > 10 and hidden.all(func(c): return c.y == 10), "level 2: the hidden cells are the back rooms' bottom row")
	check(not HomeLayout.behind_wall(2, "home", Vector2i(5, 10)) and HomeLayout.walkable(2, "home", Vector2(3.5, 10.5) * 16), "doorways stay open, and you can still stand there")
	check(HomeLayout.fits(2, "home", Rect2i(3, 9, 1, 2), "block", []) == "decor_behind_wall" and HomeLayout.fits(2, "home", Rect2i(3, 9, 1, 1), "block", []) == "", "nothing reaches into the hidden row")
	check(HomeLayout.fits(3, "home", Rect2i(12, 10, 2, 1), "rug", []) == "decor_behind_wall", "not even a rug")
	var sizes := {"decor_plant": [1, 1], "decor_shelf": [2, 1]}
	var moved: Dictionary = HomeLayout.move_out(2, "home", {"3,10": "decor_plant", "6,12": "decor_shelf"}, ["3,10"], sizes, {"decor_plant": "block", "decor_shelf": "surface"})
	var plant_key: String = moved.home.keys().filter(func(k): return moved.home[k] == "decor_plant")[0]
	check(moved.left.is_empty() and moved.home.get("6,12") == "decor_shelf" and plant_key != "3,10" and HomeLayout.fits(2, "home", Rect2i(int(plant_key.get_slice(",", 0)), int(plant_key.get_slice(",", 1)), 1, 1), "block", []) == "", "only the hidden piece moves, to the nearest free spot")
	check(Vector2i(int(plant_key.get_slice(",", 0)), int(plant_key.get_slice(",", 1))).distance_to(Vector2i(3, 10)) <= 1.5, "and it stays in the same room")


## 烤箱、甜品台没装进厨房时那块画空台面（2026-11-11 主管定）。
func test_empty_counter() -> void:
	World.set_home_level(3)
	var view = AreaView.new()
	view.build("home", null)
	var art_at := func(foot: Vector2) -> String:
		for p in view.home_props():
			if p.foot == foot and p.parts[0].tex != null: return str(p.parts[0].tex.resource_path).get_file()
		return ""
	var oven := Vector2(27.5 * 16, 14 * 16)
	var dessert := Vector2(21 * 16, 22 * 16)
	check(art_at.call(oven) == "home_counter_3.png" and art_at.call(dessert) == "home_counter_2.png", "no oven or dessert table bought: empty counters")
	check(art_at.call(Vector2(23.5 * 16, 14 * 16)) == "home_stove_2.png", "the stove itself is always there")
	view.set_kitchen(["oven"])
	check(art_at.call(oven) == "home_oven.png" and art_at.call(dessert) == "home_counter_2.png", "the oven appears once installed")
	view.set_kitchen(["oven", "dessert_table"])
	check(art_at.call(dessert) == "home_dessert.png", "and the dessert table")
	view.free()
	World.set_home_level(0)


## 升级的成就感（2026-11-11 主管定）：每级有预告、升级提示和回家镜头；升 2 级床搬进主卧；升 3 级送的二楼家具摆得下。
func test_upgrade_extras() -> void:
	for level in [1, 2, 3]:
		check(HomeDecor.UPGRADE_PREVIEW.has(level) and HomeDecor.UPGRADE_TEXT.has(level) and HomeDecor.TOUR.has(level), "level %d has a preview, a message and a tour" % level)
		var house := Rect2(Vector2.ZERO, Vector2(HomeLayout.size(level)) * 16)
		check(HomeDecor.TOUR[level].stops.all(func(p): return house.has_point(p)), "level %d: the tour stays inside the house" % level)
	var beds: Dictionary = HomeLayout.beds_to_bedroom(2, {"1,12": "decor_bed", "6,12": "decor_shelf", "4,15": "furn_f01_04@left"}, func(v): return Config.is_bed(v))
	check(beds.moved.size() == 2 and beds.extra.get("1,2") == "decor_bed" and beds.extra.get("4,2") == "furn_f01_04@left", "level 2: every bed goes to the master bedroom")
	check(HomeLayout.beds_to_bedroom(3, {"1,12": "decor_bed"}, func(v): return true).moved.is_empty(), "only the level-2 upgrade carries beds")
	var gifts: Dictionary = HomeLayout.upgrade_gifts(3)
	check(gifts.keys() == [HomeLayout.UPSTAIRS] and HomeLayout.upgrade_gifts(2).is_empty(), "the gifts come with level 3, upstairs")
	var fitted: Dictionary = HomeLayout.fit(3, HomeLayout.UPSTAIRS, {}, Session._decor_sizes(), gifts[HomeLayout.UPSTAIRS], Session._decor_kinds())
	check(fitted.left.is_empty() and fitted.home.get("17,2") == "furn_f09_02" and fitted.home.get("17,3") == "furn_f09_01@up" and fitted.home.get("19,2,w") == "furn_f09_06", "the desk, chair and wall lamp fit where they are meant to")
	check(gifts[HomeLayout.UPSTAIRS].values().all(func(v): return Config.DECOR.has(Config.decor_item(v)) and str(Config.DECOR[Config.decor_item(v)].get("art", "")) != ""), "the gifts are real furniture with art")


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	test_wall_columns()
	test_upgrade_extras()
	test_behind_wall()
	test_empty_counter()
	test_props()
	test_spouse_blocks()
	test_styles()
	test_home_new_scenes()
	print("Clear farm home props: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## 主角家新做法（2026-11-23）：5 张正式场景、自动开关房门、婚前客房家具/婚后配偶摆设、换墙纸地板同步、旧档压固定件迁移不丢件。
func test_home_new_scenes() -> void:
	World.set_home_level(0)
	var ov := HomeOverlay.new()
	ov.build("home", null)
	check(ov.active_map != null and ov.active_objects != null and ov.door_views().is_empty(), "lv0 loads formal scene with no interior doors")
	ov.sync_level(1)
	check(ov.door_views().is_empty(), "lv1 keeps living-kitchen passage open without a door")
	ov.sync_level(2)
	check(ov.door_views().size() == 4, "lv2 has 4 automatic doors (master, spouse, change, bath)")
	# 婚前配偶房作为客房摆一张床和一个小柜
	var before_marry: Array = ov.home_props()
	var guest_arts := []
	for p in before_marry:
		for part in p.parts:
			if part.get("tex") != null: guest_arts.append(str((part.tex as Texture2D).resource_path).get_file())
	check("bed_wood_headshelf.png" in guest_arts and "side_table_drawer.png" in guest_arts, "unmarried spouse room shows guest bed and cabinet")
	# 结婚后换成配偶 3 件专属摆设，撤掉客房临时家具
	ov.set_spouse_room([{"name": "测量仪三脚架", "color": "8a8a7a", "art": "sp_kuno_saku_1", "rect": [12, 2, 2, 2]}])
	var after_marry: Array = ov.home_props()
	var spouse_arts := []
	for p in after_marry:
		for part in p.parts:
			if part.get("tex") != null: spouse_arts.append(str((part.tex as Texture2D).resource_path).get_file())
	check("sp_kuno_saku_1.png" in spouse_arts and not ("bed_wood_headshelf.png" in spouse_arts), "married spouse room replaces guest furniture with spouse pieces")
	# 换墙纸地板同步到正式地图的房间样式
	ov.set_decor({"wall": "wall_bamboo", "floor": "floor_stone"})
	check(ov.active_map.room_style("wall_1") == "wallpaper_bamboo" and ov.active_map.room_style("floor_1") == "floor_slate", "decor_style updates formal scene wall_1 and floor_1")
	ov.sync_level(3)
	check(ov.door_views().size() == 4, "lv3 keeps 4 automatic doors")
	ov.free()
	var up := HomeOverlay.new()
	up.build(HomeLayout.UPSTAIRS, null)
	check(up.active_map != null and up.door_views().size() == 1, "home_2f loads formal scene with 1 study door")
	up.free()
	# 旧档家具压在新加固定装修件（2 级浴室桧木浴桶 F 格 26,2）上：读档整理自动挪到空地，不丢件
	var s := Session.new()
	s.configure_map("clear_farm")
	var fake_root := {"state": {"slots": []}}
	var fake_game := {"area": "home", "position": [26.5 * 16, 2.5 * 16], "production": {"house": 2},
		"decor": {"home": {"26,2": "decor_plant", "6,12": "decor_shelf"}}}
	s._settle_home_fixtures(fake_root, fake_game)
	check(not fake_game.decor.home.has("26,2") and (fake_game.decor.home.values().has("decor_plant") or fake_root.state.slots.any(func(sl): return sl.id == "decor_plant")), "old save decor on new bath fixture is relocated or returned to bag, never lost")
	check(fake_game.decor.home.get("6,12") == "decor_shelf", "untouched furniture stays put")
	check(HomeLayout.walkable(2, "home", Vector2(fake_game.position[0], fake_game.position[1])), "player standing on new fixture is moved to walkable spot")
	World.set_home_level(0)

func test_wall_columns() -> void:
	var room_script = preload("res://tools/art/map_format/map_room.gd")
	var base: String = room_script.ART + "wallpaper_bamboo.png"
	var home := AreaView.new()
	home.area_id = "home"
	home.decor = {"wall":"wall_bamboo"}
	var pattern := []
	for x in 32: pattern.append(home._wall_column(home._style_tex("wall"),x*16).resource_path)
	var variants := {}
	for path in pattern: variants[path] = true
	check(variants.size()==3,"玩家换上竹墙纸用齐三条")
	# 玩家能买的 17 种墙纸（home_tile_<编号>，2026-11-22 补变体）也各有 _v2、_v3，铺一面墙三条都用上
	for id in ["tile_01_2","tile_01_3","tile_01_4","tile_02_2","tile_02_3","tile_02_4","tile_03_1","tile_03_2","tile_03_4","tile_04_1","tile_04_2","tile_04_3","tile_04_4","tile_05_1","tile_05_2","tile_05_3","tile_05_4"]:
		home.decor = {"wall": id}
		var wp_used := {}
		for x in 32: wp_used[home._wall_column(home._style_tex("wall"), x * 16).resource_path] = true
		check(home.style_art("wall").ends_with("home_%s.png" % id) and wp_used.size() == 3, "玩家墙纸 %s 有两条变体、铺墙三条都用上" % id)
	home.decor.wall = "wall_white"
	check(home._wall_column(home._style_tex("wall"),0).resource_path.contains("wall_white"),"更换墙纸的列来自新的款式")
	home.free()
	var room = load("res://tools/art/map_grid/scenes/room_katayama.tscn").instantiate()
	var renderer = room.get_node("室内")
	check(room.set_room_style("wall_1","wall_tiny_floral"),"新增墙纸可选择")
	renderer.rebuild()
	var ids := {}
	var used := {}
	for cell in renderer._walls.get_used_cells():
		if room.tile_id(room.get_node("房间"),cell)!="wall_1": continue
		var id: int = renderer._walls.get_cell_source_id(cell)
		var tex: Texture2D = renderer._walls.tile_set.get_source(id).texture
		used[tex.resource_path] = true
		if ids.has(cell.x): check(ids[cell.x]==id,"墙顶、墙面和踢脚线同列同图")
		ids[cell.x]=id
	check(used.size()==3,"正式房间的同一面墙混用三款")
	var reload_view := AreaView.new()
	reload_view.area_id="home"
	reload_view.decor=JSON.parse_string(JSON.stringify({"wall":"wall_bamboo"}))
	for x in 32: check(reload_view._wall_column(reload_view._style_tex("wall"),x*16).resource_path==pattern[x],"重建屋子保持列 "+str(x))
	check(room_script.column_path(base,"home",4)==pattern[4],"两套墙面渲染共用选择规则")
	var single: String = room_script.ART+"home_wall_01_1.png"
	check(room_script.column_path(single,"home",4)==single,"缺变体沿用原图")
	reload_view.free()
	room.free()
