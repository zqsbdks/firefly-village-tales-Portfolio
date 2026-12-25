extends SceneTree
## Real scene tests; display fixtures only replace the view, never player saves.
const Map = preload("res://runtime/clear_farm_map.gd")
var checks = 0
var failures = 0
var farm
var capture = "--capture" in OS.get_cmdline_user_args()
var before = "--before" in OS.get_cmdline_user_args()
var test_root = "user://clear_land_%d/" % OS.get_process_id()
var benchmark = []

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func key(code: int) -> InputEventKey:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event

func fixture(cells: Array, wet: Array = []) -> void:
	farm.plots.clear()
	for tile in cells:
		farm.plots[Map.plot_id(tile)] = {"cultivated":true,"crop":"","watering_coverage":{"covered_today":tile in wet}}
	farm.queue_redraw()
	if not before: farm._sync_soil()

func shoot(label: String) -> Image:
	farm._update_camera()
	farm.queue_redraw()
	if not before: farm._sync_soil()
	farm.hud.queue_redraw()
	for frame in 3: await process_frame
	if not capture: return null
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.save_png(test_root+label+".png")
	print("CAPTURE "+ProjectSettings.globalize_path(test_root+label+".png"))
	return image

func image_point(world: Vector2) -> Vector2i:
	return Vector2i((root.get_final_transform()*farm.get_global_transform_with_canvas()*world).floor())

func click_grid() -> void:
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = root.get_final_transform()*farm.grid_button.get_global_rect().get_center()
	event.global_position = event.position
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await process_frame

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_root))
	if capture:
		root.position = Vector2i(-5000,-3000)
		root.size = Vector2i(1920,1080)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = test_root
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	check(farm.start_new_game().ok,"new isolated game")
	farm.message_time = 0
	# Center the fixture away from HUD panels, including at 300% zoom.
	farm.player.position = Vector2(1024,360)
	var six = [Vector2i(60,20),Vector2i(61,20),Vector2i(62,20),Vector2i(60,21),Vector2i(61,21),Vector2i(62,21)]
	for tile in six: check(Map.cultivable(tile),"screenshot soil uses legal courtyard land")
	fixture(six)
	farm._set_zoom(2.0)
	await shoot("soil_before" if before else "soil_joined")
	if before:
		farm.queue_free()
		await process_frame
		print("CLEAR LAND BEFORE: %d checks, %d failures" % [checks,failures])
		quit(1 if failures else 0)
		return
	check(not farm.grid_enabled and not farm.grid_overlay.visible,"grid defaults off")
	await check_tile_soil()
	var ledger = farm.session.ledger.to_json()
	var center = Vector2i(40,40)
	var cases = [
		{"name":"single","cells":[center],"mask":0},
		{"name":"horizontal","cells":[center,center+Vector2i.RIGHT],"mask":2},
		{"name":"vertical","cells":[center,center+Vector2i.DOWN],"mask":4},
		{"name":"2x2","cells":[center,center+Vector2i.RIGHT,center+Vector2i.DOWN,center+Vector2i.ONE],"mask":70},
		{"name":"L concave","cells":[center,center+Vector2i.UP,center+Vector2i.LEFT],"mask":9},
		{"name":"diagonal only","cells":[center,center+Vector2i.ONE],"mask":64},
	]
	for example in cases:
		fixture(example.cells)
		check(farm._soil_neighbors(center)==example.mask,"topology "+example.name)
	var ring = []
	for y in range(-1,2):
		for x in range(-1,2):
			if x!=0 or y!=0: ring.append(center+Vector2i(x,y))
	fixture(ring)
	check((farm._soil_neighbors(center+Vector2i.UP)&4)==0,"ring preserves empty center edge")
	var courtyard = Vector2i(61,20)
	fixture([courtyard,courtyard+Vector2i.UP,courtyard+Vector2i.LEFT])
	await shoot("soil_L_corner")
	var visible_ring = []
	for cell in ring: visible_ring.append(cell-center+courtyard)
	fixture(visible_ring)
	await shoot("soil_ring_hole")
	fixture([courtyard,courtyard+Vector2i.ONE])
	await shoot("soil_diagonal")
	# Cull only drawing: a neighbor outside the view must still connect.
	farm._set_zoom(3.0)
	var boundary = farm._visible_tiles().position+Vector2i(0,2)
	fixture([boundary,boundary+Vector2i.LEFT])
	check((farm._soil_neighbors(boundary)&8)!=0,"offscreen neighbor connects")
	fixture(six,[six[1]])
	farm._set_zoom(2.0)
	var soil = await shoot("soil_mixed_water")
	if capture:
		var edge = image_point(Vector2(61*16,20*16+8))
		var wet = soil.get_pixelv(edge+Vector2i(2,0))
		var dry = soil.get_pixelv(edge-Vector2i(2,0))
		check(wet.r<dry.r-0.1,"wet and dry remain visibly distinct")
	fixture(six)
	for zoom in [0.5,1.0,3.0]:
		farm._set_zoom(zoom)
		var ground: Image
		if capture:
			farm.tile_maps.farm.get_node("耕地").visible = false
			for frame in 3: await process_frame
			await RenderingServer.frame_post_draw
			ground = root.get_texture().get_image()
			farm.tile_maps.farm.get_node("耕地").visible = true
		var picture = await shoot("soil_%d" % roundi(zoom*100))
		if capture:
			var seam_point = image_point(Vector2(61*16,20*16+8))
			var seam = picture.get_pixelv(seam_point)
			var underlying = ground.get_pixelv(seam_point)
			check(underlying.g-seam.g>0.12,"shared soil edge covers the ground at zoom %s" % zoom)
		farm._unhandled_input(key(KEY_G))
		await shoot("grid_%d" % roundi(zoom*100))
		check(farm.grid_enabled and farm.grid_overlay.visible,"G enables grid at zoom %s" % zoom)
		check(farm.grid_overlay.transform==farm.get_global_transform_with_canvas(),"grid follows camera transform")
		check(farm.last_grid_cell_count==farm._visible_tiles().get_area(),"grid only draws visible cells")
		farm._unhandled_input(key(KEY_G))
		check(not farm.grid_enabled and farm.last_grid_cell_count==0,"off skips drawing")
	farm._set_zoom(1.0)
	await click_grid()
	check(farm.grid_enabled and farm.grid_button.text.contains("开"),"real button enables grid")
	check(farm.session.ledger.to_json()==ledger,"planning button never tills or changes ledger")
	farm._unhandled_input(key(KEY_H))
	check(not farm.hud.visible and farm.grid_overlay.visible,"H leaves planning layer visible")
	farm._unhandled_input(key(KEY_G))
	check(not farm.grid_enabled,"G works with HUD hidden")
	farm._unhandled_input(key(KEY_H))
	farm.show_inventory()
	farm._unhandled_input(key(KEY_G))
	farm._toggle_grid()
	check(not farm.grid_enabled,"modal blocks keyboard and button toggle")
	farm._close_modal()
	farm._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	farm._toggle_grid()
	check(not farm.grid_enabled,"unfocused toggle rejected")
	farm._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	farm._unhandled_input(key(KEY_M))
	check(farm.overview,"overview active")
	farm.hud.visible = false
	var off = await shoot("map_without_grid")
	farm._unhandled_input(key(KEY_G))
	var on = await shoot("map_grid")
	check(farm.last_grid_cell_count==Map.WIDTH*Map.HEIGHT,"full map draws all cells")
	check(not farm.grid_target.visible,"overview hides target marker")
	if capture:
		var mismatches = 0
		for y in Map.HEIGHT:
			for x in Map.WIDTH:
				var tile = Vector2i(x,y)
				var point = image_point(Map.tile_center(tile))
				var base = off.get_pixelv(point)
				var color = Color(0.16,0.75,0.35) if Map.cultivable(tile) else Color(0.9,0.20,0.18)
				var expected = base.lerp(color,0.13)
				var actual = on.get_pixelv(point)
				if absf(expected.r-actual.r)>0.025 or absf(expected.g-actual.g)>0.025 or absf(expected.b-actual.b)>0.025: mismatches += 1
		check(mismatches==0,"rendered map cell colors match rules: %d mismatches" % mismatches)
	farm.hud.visible = true
	await shoot("map_grid_legend")
	farm._unhandled_input(key(KEY_M))
	check(farm.grid_enabled and not farm.overview,"grid survives overview exit")
	# Real operations with the overlay on still address exactly one tile at every zoom.
	farm._sync_view()
	var first = Vector2i(65,19)
	var middle = first+Vector2i.RIGHT
	var last = middle+Vector2i.RIGHT
	farm.player.position = Map.tile_center(middle)
	farm.session.set_player_position(farm.player.position)
	farm.tool = 2
	for tile in [first,middle,last]: check(farm.act(tile).ok,"real row till")
	check((farm._soil_neighbors(first)&2)!=0,"row connected after command")
	check(farm.session.save_game(farm._slot_path(1)).ok,"save connected row (slot fixture)")
	check(farm._command("restore_soil",{"plot_id":Map.plot_id(middle)}).ok,"restore middle")
	check((farm._soil_neighbors(first)&2)==0 and (farm._soil_neighbors(last)&8)==0,"row splits immediately")
	check(farm._load_slot(1).ok and (farm._soil_neighbors(first)&2)!=0,"load restores row connectivity")
	for zoom in [0.5,1.0,3.0]:
		check(farm._command("restore_soil",{"plot_id":Map.plot_id(middle)}).ok,"prepare overlay click")
		farm._set_zoom(zoom)
		var mouse = InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = true
		mouse.position = root.get_final_transform()*farm.get_global_transform_with_canvas()*Map.tile_center(middle)
		mouse.global_position = mouse.position
		root.push_input(mouse)
		mouse = mouse.duplicate()
		mouse.pressed = false
		root.push_input(mouse)
		await process_frame
		farm.finish_hero_action()  # 锄地动作落下那一帧才结算（2026-11-10）
		check(farm.plots.has(Map.plot_id(middle)) and farm.plots.size()==3,"grid does not intercept target at %s" % zoom)
	if capture: await measure_frames()
	farm.queue_free()
	await process_frame
	var fresh = load("res://clear_farm.tscn").instantiate()
	root.add_child(fresh)
	await process_frame
	check(not fresh.grid_enabled,"new scene resets display-only toggle")
	fresh.queue_free()
	await process_frame
	print("CLEAR FARM LAND: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## 2026-11-05 起农场是图块版地图（tools/art/farm_tilemap/farm_map.tscn）：耕地写进地图的耕地层（干、湿两种），
## 锄过的格上的草叶藏起来；树的摇动由地图自己的着色器画（旧农场的耕地画法、草叶点缀、风吹动画都删了）。
func check_tile_soil() -> void:
	var map = farm.tile_maps.farm
	var soil: TileMapLayer = map.get_node("耕地/耕地数据")
	check(farm.farm_root==map.get_node("摆设"),"the farm is the farm tile map; props stand in its object layer")
	var rule_hash = Map.fingerprint()
	fixture([Vector2i(60,20),Vector2i(61,20)],[Vector2i(61,20)])
	check(soil.get_cell_source_id(Vector2i(60,20))>=0 and soil.get_cell_atlas_coords(Vector2i(61,20))!=soil.get_cell_atlas_coords(Vector2i(60,20)),"dry and wet soil written into the map's tilled layer")
	fixture([])
	check(soil.get_used_cells().is_empty(),"clearing the plots clears the tilled layer")
	# 2026-11-06 农场换成色块灰盒：没有草叶点缀和会摇的树，这两条等正式农场出图后再验。
	if map.get_node("贴地").get_child_count() > 0:
		var tuft: Node2D = null
		for d in map.get_node("贴地").get_children():
			var cell = Vector2i(floori(d.position.x/16.0),floori((d.position.y-1.0)/16.0))
			if tuft==null and Map.cultivable(cell) and cell.y>24: tuft = d
		check(tuft!=null,"grass tufts lie on farmable ground")
		var tile = Vector2i(floori(tuft.position.x/16.0),floori((tuft.position.y-1.0)/16.0))
		farm.player.position = Map.tile_center(tile)
		farm.session.set_player_position(farm.player.position)
		farm.tool = 2
		check(farm.act(tile).ok and not tuft.visible,"tilling hides the tuft on that tile")
		check(farm.session.save_game(farm._slot_path(2)).ok,"tuft-covered soil saves (slot fixture)")
		check(farm._command("restore_soil",{"plot_id":Map.plot_id(tile)}).ok and tuft.visible,"restoring soil reveals the tuft")
		check(farm._load_slot(2).ok and not tuft.visible,"load hides the tuft on cultivated tile")
		check(Map.fingerprint()==rule_hash,"display-only soil preserves map rules")
		var swaying = map.get_node("摆设").get_children().filter(func(o): return o is Sprite2D and o.material is ShaderMaterial and o.material.shader.resource_path.ends_with("tree_sway.gdshader"))
		check(swaying.size()>100,"forest trees sway with the map's shader")
	farm.start_new_game()
	farm.player.position = Vector2(1024,360)
	farm.message_time = 0

func measure_frames() -> void:
	for full_map in [false,true]:
		farm.overview = full_map
		farm.view_zoom = 1.0
		for enabled in [false,true]:
			farm.grid_enabled = enabled
			farm._update_camera()
			for frame in 10: await process_frame
			for redraw in [false,true]:
				var samples = []
				for frame in 60:
					var start = Time.get_ticks_usec()
					farm.queue_redraw()
					if enabled and redraw: farm.grid_overlay.queue_redraw()
					await RenderingServer.frame_post_draw
					samples.append((Time.get_ticks_usec()-start)/1000.0)
					await process_frame
				samples.sort()
				benchmark.append({"overview":full_map,"grid":enabled,"force_grid_redraw":redraw,"samples":60,"frame_wait_p50_ms":samples[30],"frame_wait_p95_ms":samples[57]})
	var file = FileAccess.open(test_root+"render_timing.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"note":"Vsync disabled; warmed scene; timings include scheduling/render completion, not isolated GPU cost.","results":benchmark},"\t"))
	print("TIMING "+ProjectSettings.globalize_path(test_root+"render_timing.json"))
