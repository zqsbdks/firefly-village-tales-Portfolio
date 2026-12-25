extends SceneTree
## 座位走查截图（2026-11-12，家园会话）：开新档进家，摆椅子、沙发、卡座、坐垫、床，主角依次坐、躺，每步一张，看对位和前挡。
## Godot_console --path . --resolution 1280x720 --position -6000,-6000 --script res://tools/qa/seats/capture_seats.gd [-- out=res://.test_runs/seats/shots/ gender=female]
## 图存 .test_runs/seats/shots/（不进仓库）。
const Map = preload("res://runtime/clear_farm_map.gd")
var farm
var s
var out_dir := "res://.test_runs/seats/shots/"
var gender := "male"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a.begins_with("gender="): gender = a.substr(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func frames(n: int) -> void:
	for i in n: await process_frame


func shot(name: String) -> void:
	await frames(20)
	if is_instance_valid(farm.area_banner): farm.area_banner.queue_free()
	if is_instance_valid(farm.tip_panel): farm.tip_panel.visible = false
	await frames(2)
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("SHOT ", name, " 坐=", s.seat_of("player"), " 姿势=", farm.player.seat_pose, farm.player.seat_face)


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_seats/"
	root.add_child(farm)
	await process_frame
	farm.start_new_game()
	if gender == "female": farm.player.set_hero_gender("female")
	farm._close_modal()
	farm.guide.enabled = false
	s = farm.session
	farm.story_check = false
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains[s.NS]["backpack"] = 3
	for id in ["furn_f01_02", "furn_f03_01", "furn_f07_05", "furn_f02_01", "furn_01_3", "furn_02_1", "furn_f04_01"]:
		doc.state.slots.append({"id": id, "quantity": 2, "quality": 0})
	var c = s._ledger(); c.load_json(JSON.stringify(doc)); s.ledger = c
	s._area = "farm"; s.set_player_position(Map.SPAWN); farm._enter_home()
	var plan := [["furn_f01_02", 6, 7, "down"], ["furn_f03_01", 9, 7, "up"], ["furn_f01_02", 12, 7, "left"], ["furn_f01_02", 15, 7, "right"],
		["furn_f07_05", 6, 11, "down"], ["furn_f02_01", 10, 11, "up"], ["furn_01_3", 13, 11, "down"], ["furn_02_1", 16, 11, "down"]]
	for p in plan:
		var r = s.command("decor_place", {"item_id": p[0], "x": p[1], "y": p[2], "dir": p[3]})
		print("PLACE ", p, " ", r.get("ok", false), " ", r.get("error", ""))
	farm._sync_view()
	print("SEATS ", s.seats("home").size(), " 区域=", s._area)
	await shot("0_room")
	for seat in s.seats("home"):
		var near: Vector2 = Vector2(seat.cells.position.x * 16 + seat.cells.size.x * 8, (seat.cells.position.y + seat.cells.size.y) * 16 + 6)
		if seat.face == "up": near.y = seat.cells.position.y * 16 - 6
		s.set_player_position(near)
		farm.player.position = near
		farm._sync_view()
		if s.sit(seat.id, "down").get("ok", false):
			farm._apply_seat()
			await shot("seat_%s_%s" % [str(seat.id).get_slice(":", 1).replace(",", "_").replace("#", "_"), seat.face])
			farm._stand_up()
	quit()
