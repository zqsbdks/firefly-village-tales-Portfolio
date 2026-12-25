extends SceneTree
## 同一份展示夹具可在基线和当前版本重放，仅填充临时视图。参数是截图输出目录。
const Museum = preload("res://runtime/museum.gd")
const MuseumView = preload("res://ui/clear_farm/museum_view.gd")
const Exhibit = preload("res://core/museum_exhibit.gd")
const SpriteArt = preload("res://ui/components/content_sprite.gd")
var farm
var camera := Camera2D.new()
var out: String

func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	call_deferred("_capture")

func _go(area: String, at: Vector2) -> void:
	farm.session._area = area
	farm.session.set_player_position(at)
	farm._arrive({"ok": true})
	farm.player.position = at
	farm._sync_view(true)
	farm.canvas.hide()
	farm.grid_target.hide()
	farm.grid_overlay.hide()
	for node in farm.npc_nodes.values(): node.hide()

func _shot(label: String, center: Vector2, zoom: float) -> void:
	camera.make_current()
	camera.position = center
	camera.zoom = Vector2.ONE * zoom
	camera.force_update_scroll()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(out.path_join(label + ".png")) != OK: quit(1)
	print("CAPTURE ", label)

func _capture() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.save_root = "user://remaining_scale_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm.set_process(false)
	farm.guide.enabled = false
	farm.story_check = false
	farm.session.advance_time(240.0)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	root.add_child(camera)
	_go("farm", Vector2(480,408))
	farm.state.trees = []
	for i in 3:
		farm.state.trees.append({"plot":"orchard_0%d" % (i+1), "species":"persimmon", "growth":[1,7,10][i], "growth_days":10,"fruit":2})
		farm.orchard_nodes["orchard_0%d" % (i+1)].queue_redraw()
	farm.state.machines = []
	var devices := ["pickle_jar","decor_scarecrow","sprinkler","chest"]
	for i in devices.size():
		var device: String = devices[i]
		farm.state.machines.append({"plot_id":farm.Map.plot_id(Vector2i(25+i*2,26)), "device":device,"content_id":farm.session.item_content_id(device),"ready":false})
	farm._sync_machines()
	await _shot("农场", Vector2(466,382), 5.5)
	var grades := {}
	for e in farm.Config.Catalog.doc().items.values():
		if e.get("cls") == "insect" and e.has("map"):
			grades.get_or_add(str(e.insect.size),str(e.name))
	var i := 0
	for grade in ["tiny","small","medium","large","huge"]:
		var bug := Node2D.new()
		bug.position = Vector2(410+i*24,391)
		var shown: Array = farm._insect_map_visual(grades[grade])
		bug.draw.connect(func(): SpriteArt.draw_variant(bug,Vector2.ZERO,shown[0],0,shown[1]))
		farm.farm_root.add_child(bug)
		i += 1
	farm.player.position = Vector2(533,397)
	await _shot("地图虫五档", Vector2(470,391), 10)
	var obstacle: Dictionary = farm.World.big_obstacles("cedar_forest")[0]
	var foot: Vector2 = farm.World.big_foot(obstacle)
	_go("cedar_forest",foot+Vector2(0,24))
	await _shot("大型障碍",foot-Vector2(0,14),5)
	for area in ["museum_2f","museum_aquarium"]:
		var points: Dictionary = farm.session.TileMaps.facts(area).points
		var point: Vector2 = points["relic_01" if area=="museum_2f" else "exhibit_reef"]
		_go(area,point)
		var have := {}
		for h in Museum.HALLS:
			var ids := Museum.entries(h[0], MuseumView.fish_ids(farm), MuseumView.insect_ids(farm))
			for j in ids.size():
				if h[0]=="fish" or j % int(h[5]) == 0: have[ids[j]]=1
		farm.state.museum.donated = have
		farm._update_main_marks()
		await _shot("博物馆展柜" if area=="museum_2f" else "水族馆",point-Vector2(0,30),5.5)
	_go("shop_street",Vector2(45,48)*16)
	farm._festival_decor_marks({"festival_id":"festival.autumn_harvest","decor_areas":["shop_street"]})
	await _shot("节日会场",Vector2(45,44)*16,4.8)
	_go("room_katayama",Vector2(8,7)*16)
	await _shot("墙纸",Vector2(8,5)*16,6)
	quit()
