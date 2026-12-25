extends SceneTree

## 录像：开场门口村长交信和本子（夹爷爷纸条）、提奶奶手记、第一晚抽屉两本、第一次种地翻开奶奶手记那一页、手账“奶奶的手记”分区。
var farm
var t_idle := 0.0

func _initialize() -> void:
	call_deferred("_start")

func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await process_frame
		t += 1.0 / 30.0
		_drive()

func _drive() -> void:
	var sv = farm.story_view if farm != null else null
	if sv != null and is_instance_valid(sv) and not sv.is_queued_for_deletion():
		if sv.typing: t_idle = 0.0
		else:
			t_idle += 1.0 / 30.0
			if t_idle > 2.6:
				t_idle = 0.0
				sv.advance()
	else: t_idle = 0.0

func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://rec_notebooks/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rec_notebooks/"))
	root.add_child(farm)
	await process_frame
	print("REC 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	var ov = load("res://tools/qa/three_notebooks/short_opening.gd").new()
	farm.opening_village = ov
	farm.add_child(ov)
	ov.run_short(farm)
	var t := 0.0
	while farm.opening_village != null and t < 240.0:
		if ov.journal_open and farm.book_page == "flyleaf":
			await _wait(6.0)
			print("REC 扉页")
			farm._journal_intro_close()
		await _wait(0.2)
		t += 0.2
	print("REC 开场演完 ", t)
	farm.insect_look_due = false
	var t2 := 0.0
	while farm._title_card_on and t2 < 20.0:
		await _wait(0.2)
		t2 += 0.2
	farm.insect_look_due = false
	farm.insect_look_asked = true
	await _wait(1.0)
	# 出门到农场，第一次种地：翻开奶奶手记那一页
	farm.guide.seen["day1_seedbag"] = true
	farm.session._area = farm.World.FARM
	farm._apply_area()
	farm.player.position = farm.Map.farm_point("家门口") + Vector2(0, 40)
	farm.session.set_player_position(farm.player.position)
	farm.tool = 2
	await _wait(1.0)
	farm._show_tip("day1_farm")
	await _wait(6.0)
	farm._hide_tip()
	# 手账“奶奶的手记”分区
	farm.show_menu("handbook")
	farm._book_pick("handbook", "day1_farm")
	await _wait(4.0)
	farm._book_pick("handbook", "day1_seedbag")
	await _wait(3.0)
	farm._close_modal()
	await _wait(0.5)
	print("REC 完")
	quit()
