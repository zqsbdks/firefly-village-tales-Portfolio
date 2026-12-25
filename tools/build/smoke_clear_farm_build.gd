extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.position=Vector2i(-5000,-3000)
	root.size=Vector2i(1920,1080)
	var farm=load("res://clear_farm.tscn").instantiate()
	farm.save_root="user://packaged_art_smoke_"+str(Time.get_ticks_usec())+"/"
	DirAccess.make_dir_recursive_absolute(farm.save_root)
	root.add_child(farm)
	await process_frame
	var result=farm.start_new_game()
	if not result.get("ok",false): push_error(str(result)); quit(1); return
	farm.set_process(false)
	farm.focused=true
	var tile=Vector2i(65,19)
	farm.player.position=Vector2(tile)*16+Vector2(8,8)
	farm.session.set_player_position(farm.player.position)
	for command in ["till","sow","water"]:
		var args={"plot_id":"clear_65_19"}
		args.plot_id=farm.Map.plot_id(tile)
		if command=="sow": args.crop_id="turnip"
		result=farm._command(command,args)
		if not result.get("ok",false): push_error(command+str(result)); quit(1); return
	var saved=farm._save_slot(1)
	var loaded=farm._load_slot(1) if saved.ok else {}
	if not saved.ok or not loaded.get("ok",false): push_error("packaged save/load "+str(saved)+str(loaded)); quit(1); return
	farm._set_zoom(1.0)
	farm.queue_redraw()
	farm.hud.queue_redraw()
	for frame in 5: await process_frame
	await RenderingServer.frame_post_draw
	var destination=OS.get_environment("CLEAR_FARM_SMOKE_SCREENSHOT")
	if not destination.is_empty(): root.get_texture().get_image().save_png(destination)
	print("PACKAGED SMOKE PASS: native assets, new game, till, sow, water, save/load, rendered viewport")
	farm.queue_free()
	await process_frame
	quit()
