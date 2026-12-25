extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 博物馆参观式展区（2026-11-16，水族馆试点，docs/gameplay/博物馆展区.md）：展区表把 60 种鱼各放进一个缸、不重复；
## 水族馆图 museum_aquarium 和鱼厅拱门互通，缸占的格挡路、缸前能站人；游动不出缸；
## 地图上捐了的鱼出现在对应缸里、铜牌亮；在缸前调查切到高清特写，点鱼出卡片，返回回地图。
const Exhibit = preload("res://core/museum_exhibit.gd")
const Swimmer = preload("res://core/museum_swimmer.gd")
const Museum = preload("res://runtime/museum.gd")
const Cat = preload("res://runtime/item_catalog.gd")
var TUNA := Cat.rid("fish_35_1")
var BREAM := Cat.rid("fish_26_1")
const MuseumView = preload("res://ui/clear_farm/museum_view.gd")
const ExhibitView = preload("res://ui/museum/exhibit_view.gd")


class OpenMuseum extends "res://tests/support/deterministic_session.gd":
	func _museum_built() -> bool: return true
	func _museum_reach(_hall: String) -> bool: return true


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(1))
	call_deferred("run_all")


func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_table()
	test_map()
	test_swim()
	await test_screen()
	print("Clear farm museum exhibits: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func test_table() -> void:
	for example in [[[2,8],0.5],[[30,45],0.8],[[100,200],1.2]]:
		check(absf(Exhibit.map_length(example[0])/(16.0*example[1])-1.0)<=float(Exhibit.SCALE.data.tolerance),"水族馆游鱼长边 "+str(example))
	var ruler = preload("res://ui/components/outdoor_scale.gd")
	for pair in [["relic","res://assets/items/icon/relic_01_1_map.png"],["exhibit","res://assets/items/insect_v3/insect_v3_001_map.png"]]:
		var source: Rect2i = ruler.bounds(load(pair[1]))
		var target: Vector2 = Vector2.ONE*(16.0 if pair[0]=="relic" else 12.8)
		var size: Vector2 = ruler.visible_size(source,ruler.frame_tiles(pair[0]))
		check(absf(maxf(size.x,size.y)/target.x-1)<=float(ruler.TABLE.data.tolerance) and is_equal_approx(size.aspect(),Vector2(source.size).aspect()),"展柜不挤扁实物且可见长边符合型号 "+pair[0])
	var s = new_session()
	var fish: Array = s.FarmFishing.MAP_IDS.map(func(x): return str(x))
	var cases := Exhibit.cases_in("museum_aquarium")
	var seen := {}
	for c in cases:
		for id in Exhibit.item_ids(c): seen[id] = int(seen.get(id, 0)) + 1
	check(cases.size() == 9, "nine tanks in the aquarium")
	check(seen.size() == 60 and seen.values().all(func(n): return n == 1), "every fish sits in exactly one tank")
	check(fish.all(func(id): return seen.has(id)) and seen.keys().all(func(id): return id in fish), "the tanks hold the same 60 fish the museum takes")
	check(Museum.hall_of(TUNA, fish, s.InsectLife.species().keys()) == "fish", "fish still belong to the fish hall")
	check(Exhibit.case_of(Cat.rid("fish_35_1")) == "ocean" and Exhibit.case_of(Cat.rid("fish_56_1")) == "hotspring", "tuna in the ocean wall, the hot spring master in its own tank")
	var motions := ["swim", "bottom", "crawl", "hover", "eel", "still"]
	check(cases.all(func(c): return c.items.all(func(it): return str(it[1]) in motions and float(it[2]) >= 0.0 and float(it[2]) <= 1.0)), "every item has a known motion and a depth in 0..1")
	var donated := {BREAM: 3, Cat.rid("fish_60_1"): 9}
	var reef := Exhibit.find_case("reef")
	check(Exhibit.shown(reef, donated).size() == 2 and Exhibit.plaques(reef, donated).count(true) == 2 and Exhibit.plaques(reef, donated).size() == 11, "two donated reef fish show and light two of eleven plaques")


func test_map() -> void:
	var s = new_session()
	check(s.TileMaps.has("museum_aquarium") and "museum_aquarium" in Museum.AREAS, "the aquarium map is registered as part of the museum")
	var facts: Dictionary = s.TileMaps.facts("museum_aquarium")
	var into := {}
	for e in s.TileMaps.facts("museum_1f").exits:
		if str(e.to) == "museum_aquarium": into = s.World.tile_target(e)
	var back := {}
	for e in facts.exits:
		if str(e.to) == "museum_1f": back = s.World.tile_target(e)
	check(str(into.get("area", "")) == "museum_aquarium" and into.get("position") is Vector2, "the fish hall arch leads into the aquarium")
	check(str(back.get("area", "")) == "museum_1f" and back.get("position") is Vector2, "the aquarium door leads back to the fish hall")
	check(not facts.points.keys().any(func(n): return str(n).begins_with("fish_")) and not s.TileMaps.facts("museum_1f").points.has("fish_01"), "the old single-cell fish tanks are gone")
	for c in Exhibit.cases_in("museum_aquarium"):
		var p: Variant = facts.points.get(Exhibit.point_name(str(c.id)))
		check(p is Vector2, "tank %s has its front point" % c.id)
		if not p is Vector2: continue
		var r := Exhibit.world_rect(c, p)
		var blocked := true
		for yy in int(r.size.y / 16):
			for xx in int(r.size.x / 16):
				blocked = blocked and not s.TileMaps.walkable("museum_aquarium", r.position + Vector2(xx * 16 + 8, yy * 16 + 8))
		check(blocked, "tank %s blocks its cells" % c.id)
		check(s.TileMaps.walkable("museum_aquarium", p), "one can stand in front of tank %s" % c.id)
		check(Exhibit.case_near("museum_aquarium", facts.points, p) == str(c.id), "standing at the front of %s looks at %s" % [c.id, c.id])


func test_swim() -> void:
	var water := Vector2(140, 36)
	for motion in ["swim", "bottom", "crawl", "hover", "eel"]:
		var sw = Swimmer.new("fish_test_" + motion, motion, 0.5, water, 12.0)
		var inside := true
		var turned := false
		var moved := 0.0
		var last: Vector2 = sw.pos
		for i in 1800:
			var f: float = sw.facing
			sw.step(1.0 / 30.0)
			turned = turned or sw.facing != f
			moved += sw.pos.distance_to(last)
			last = sw.pos
			inside = inside and sw.pos.x >= 0.0 and sw.pos.x <= water.x and sw.pos.y >= 0.0 and sw.pos.y <= water.y
			inside = inside and absf(sw.x_scale()) <= 1.0
		check(inside, motion + " stays inside the tank for a minute")
		check(moved > 6.0, motion + " moves about (%.1f)" % moved)
		if motion == "swim": check(turned, "a swimming fish turns around")
	var still = Swimmer.new("x", "still", 0.5, water, 12.0)
	var at: Vector2 = still.pos
	for i in 300: still.step(0.1)
	check(still.pos == at, "a still exhibit stays put")


func test_screen() -> void:
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = OpenMuseum.new()
	farm.session.fixture_seed = "museum_exhibits_ui"
	farm.session.quiet = true
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.save_root = temp_root + "/museum_exhibits_ui/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	check(farm.start_new_game().get("ok", false), "new game on the screen")
	farm.story_check = false
	fixture_resources(farm.session, 500, [{"id": BREAM, "quantity": 1, "quality": 0}, {"id": TUNA, "quantity": 1, "quality": 0}])
	run(farm.session, "museum_donate", {"item_id": BREAM})
	var points: Dictionary = farm.session.TileMaps.facts("museum_aquarium").points
	goto(farm.session, "museum_aquarium", points["exhibit_reef"])
	farm._sync_view()
	farm._apply_area()
	await process_frame
	var reef: Node = farm.find_child("exhibit_reef", true, false)
	var ocean: Node = farm.find_child("exhibit_ocean", true, false)
	check(reef != null and int(reef.get_meta("shown", -1)) == 1, "the donated red sea bream swims in the reef tank")
	check(ocean != null and int(ocean.get_meta("shown", -1)) == 0, "the ocean wall stays empty before the tuna is donated")
	check(reef != null and reef.plaque_states.count(true) == 1, "one plaque lit on the reef tank")
	# 捐一条新的（服务台流程不变），回到水族馆它就在缸里
	run(farm.session, "museum_donate", {"item_id": TUNA})
	goto(farm.session, "museum_1f", farm.session.TileMaps.facts("museum_1f").points[Museum.DESK_FRONT])
	farm._sync_view()
	farm._apply_area()
	await process_frame
	goto(farm.session, "museum_aquarium", points["exhibit_ocean"])
	farm._sync_view()
	farm._apply_area()
	await process_frame
	ocean = farm.find_child("exhibit_ocean", true, false)
	check(ocean != null and int(ocean.get_meta("shown", -1)) == 1, "after donating the tuna it shows in the ocean wall")
	# 调查：切高清特写
	var before: String = farm.session.ledger.to_json()
	var spot: String = MuseumView.spot_near(farm, "museum_aquarium", farm.session.player_position)
	check(spot == "exhibit:ocean", "standing at the ocean wall offers to look into it: " + spot)
	MuseumView.show_hall(farm, spot)
	check(farm.modal_kind == "exhibit" and farm.modal != null and farm.modal.name == "ExhibitCloseup", "looking switches to the close-up")
	var stage = farm.modal.get_node("Stage")
	stage.set_anchors_preset(Control.PRESET_TOP_LEFT)
	stage.size = Vector2(1280, 720)
	check(stage.items.size() == 1 and stage.items[0].tex != null, "the close-up shows the tuna with its big picture")
	await process_frame
	# 2026-11-16 用户改：特写按缸的实际大小，墙缸是好几屏宽的长卷；打开先看全缸，能拖、能缩放，不出界；鱼的大小不随缸变
	check(stage.world.x >= 1280.0 * 3.5 and is_equal_approx(stage.zoom, stage.min_zoom()), "the ocean wall close-up is a long scroll, opened showing the whole tank")
	var reef_world := Exhibit.closeup_world(Exhibit.find_case("reef"))
	var pond_world := Exhibit.closeup_world(Exhibit.find_case("pond"))
	check(reef_world.x > 1280.0 and pond_world == Vector2(1280, 720), "a large tank is wider than a screen, a medium one is one screen")
	check(stage.items[0].length == Exhibit.closeup_length(stage.items[0].size_cm), "fish keep their own size whatever the tank")
	stage.set_view(stage.fit_zoom(), Vector2(-9999, -9999))
	check(is_equal_approx(stage.center.x, 640.0 / stage.zoom) and stage.to_screen(Vector2.ZERO).x <= 0.001, "the view stops at the left edge")
	stage.pan(Vector2(-100000, 0))
	check(stage.to_screen(stage.world).x >= stage.size.x - 0.001, "dragging far right stops at the right edge")
	stage.zoom_at(Vector2(640, 360), 100.0)
	check(is_equal_approx(stage.zoom, stage.max_zoom()), "zooming in stops at the closest view")
	stage.zoom_at(Vector2(640, 360), 0.0001)
	check(is_equal_approx(stage.zoom, stage.min_zoom()), "zooming out stops at the whole tank")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = Vector2(640, 360)
	stage._gui_input(wheel)
	check(stage.zoom > stage.min_zoom(), "the mouse wheel zooms in")
	stage.set_view(stage.fit_zoom(), stage.to_world(Vector2.ZERO) + stage.items[0].swimmer.pos)
	stage.set_view(stage.fit_zoom(), Exhibit.closeup_world(Exhibit.find_case("ocean")) * 0.5)
	var at: Vector2 = stage.screen_pos(TUNA)
	stage.set_view(stage.zoom, stage.to_world(at))   # 把金枪鱼挪到画面中间再点
	at = stage.screen_pos(TUNA)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		stage._gui_input(click)
	var card = farm.modal.get_node("Card")
	check(card.visible and card.get_node("Col/Name").text == farm._item_name(TUNA), "clicking the tuna shows its card")
	check(card.get_node("Col/Where").text.find("海") >= 0, "the card says where it is caught: " + card.get_node("Col/Where").text)
	farm.cancel_action.call()
	await create_timer(0.8).timeout
	check(farm.modal_kind != "exhibit", "back closes the close-up")
	check(farm.session.ledger.to_json() == before, "looking at a tank changes nothing in the save")
	farm.queue_free()
	await process_frame
