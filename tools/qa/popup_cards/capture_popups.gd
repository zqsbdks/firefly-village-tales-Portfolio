extends SceneTree
## 使用 Windows 渲染驱动，将窗口移到屏幕外；headless 的 dummy 驱动不会生成图像。
## Godot_console --path . --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --position -6000,-6000 --fixed-fps 60 --script res://tools/qa/popup_cards/capture_popups.gd -- before
## 已修改时可传 before res://.test_runs/popup_baseline_farm.gd，读取从基准提交提取的农场界面脚本。

const Map = preload("res://runtime/clear_farm_map.gd")
const Loc = preload("res://runtime/localization.gd")
const OUT := "res://reports/popup_cards_20261118/"

var farm
var phase: String
var baseline_path := ""
var failed := false


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): push_error("Capture timed out"); quit(1))
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] not in ["before", "after"] or args.size() > (2 if args[0] == "before" else 1):
		push_error("Expected before [baseline script path] or after")
		quit(1)
		return
	phase = "改前" if args[0] == "before" else "改后"
	if args.size() == 2: baseline_path = args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_start")


func _start() -> void:
	if not await _setup():
		return

	_place(Map.TEMPLE_SITE, Vector2(0, 18))
	farm.show_temple()
	await _shot("神社", "temple")

	farm._close_modal()
	if not _open_machine():
		push_error("Could not set up the processing device")
		quit(1)
		return
	await _shot("加工", "machine")

	farm._close_modal()
	var keeper: Dictionary = Map.SITES["tower_keeper_1"]
	_place(keeper, Vector2(0, 18))
	farm.show_tower("tower_keeper_1")
	await _shot("斗虫塔", "shop")
	quit(1 if failed else 0)


func _setup() -> bool:
	if not baseline_path.is_empty():
		var baseline := load(baseline_path) as GDScript
		if baseline == null or not baseline.can_instantiate():
			push_error("Could not load the baseline farm script")
			quit(1)
			return false
		baseline.take_over_path("res://ui/clear_farm/farm.gd")
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "res://.test_runs/popup_cards_save/%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	await process_frame
	Loc.set_language("zh")
	if not farm.start_new_game().get("ok", false):
		push_error("Could not start the capture save")
		quit(1)
		return false
	farm._close_modal()
	farm.insect_look_due = false
	farm.insect_look_asked = true
	farm.set_process(false)
	farm.session.advance_time(600.0, false)
	farm._sync_view()
	return true


func _place(site: Dictionary, offset: Vector2) -> void:
	farm.session._area = str(site.area)
	farm._apply_area()
	farm.player.position = Vector2(site.position[0], site.position[1]) + offset
	farm.session.set_player_position(farm.player.position)
	farm._sync_view()
	farm._update_camera()


func _open_machine() -> bool:
	farm.session._area = "farm"
	farm._apply_area()
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	for item in [["pickle_jar", 1, 0], ["turnip", 2, 0], ["turnip", 2, 1]]:
		doc.state.slots.append({"id": item[0], "quantity": item[1], "quality": item[2]})
	var ledger = farm.session._ledger()
	if not ledger.load_json(JSON.stringify(doc)).ok: return false
	farm.session.ledger = ledger
	var state: Dictionary = farm.session._snapshot()
	var cleared = farm.session._cleared(state)
	for y in range(15, 40):
		for x in range(50, 75):
			var tile := Vector2i(x, y)
			var plot := Map.plot_id(tile)
			var pos := Map.tile_center(tile)
			if Map.reserved(tile) or Map.greenhouse_tile(tile) or not Map.walkable(pos, cleared): continue
			if state.farm.plots.has(plot) or state.get("machines", {}).has(plot) or not Map.obstacle_at(tile, cleared).is_empty(): continue
			farm.player.position = pos
			farm.session.set_player_position(pos)
			if not farm.session.command("machine_place", {"plot_id": plot, "item_id": "pickle_jar"}).get("ok", false): continue
			farm._sync_view()
			farm._update_camera()
			farm.show_machine(plot)
			return true
	return false


func _shot(label: String, kind: String, relative_path: String = "", scroll_to_end := false) -> void:
	if farm.modal_kind != kind or not is_instance_valid(farm.modal):
		push_error("Could not open %s (expected %s, got %s)" % [label, kind, farm.modal_kind])
		failed = true
		return
	for i in 24:
		farm._process(0.0)
		await process_frame
	if scroll_to_end:
		farm.modal_scroll.scroll_vertical = int(farm.modal_scroll.get_v_scroll_bar().max_value)
		await process_frame
	# 窗口在屏幕外时可能被系统标成遮挡，要显式要求渲染一帧。
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var filename := label + "_" + phase + ".png" if relative_path.is_empty() else relative_path
	var path := ProjectSettings.globalize_path(OUT.path_join(filename))
	var frame := root.get_texture().get_image()
	if frame == null or frame.is_empty() or frame.save_png(path) != OK:
		push_error("Could not capture " + path)
		failed = true
		return
	print(path)
