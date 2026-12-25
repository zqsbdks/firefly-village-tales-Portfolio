extends SceneTree
## 举东西验收截图（2026-11-23 举东西图返工）：开真游戏新档，主角站着，朝下、朝上各拍一张“空手站着”和“举着种子袋站着”的近景。
## 用法：Godot_console --path . --position -6000,-6000 --resolution 1920x1080 --script res://tools/art/characters/capture_carry_game.gd -- out=<目录> gender=male|female
var farm
var out_dir := "res://.test_runs/carry_game/"
var gender := "male"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		if a.begins_with("gender="): gender = a.substr(7)
	call_deferred("_start")


func _frames(n: int) -> void:
	for i in n:
		root.size = Vector2i(1920, 1080)
		await process_frame


func _start() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	root.size = Vector2i(1920, 1080)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://carry_game_shot_%s/" % gender
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	await _frames(10)
	farm.guide.enabled = false
	farm.pending_profile = {"name": "小满", "gender": gender, "farm": ""}
	print("SHOT 开新档 ", farm.start_new_game().get("ok", false), " 在 ", farm.area)
	farm._close_modal()
	farm.insect_look_due = false
	farm.insect_look_asked = true
	await _frames(40)
	farm._close_modal()
	# 找一格种子袋（不是工具的东西）和一格工具（空手对比用：拿工具时不举东西）
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	var seed_i := -1
	var tool_i := -1
	for i in mini(12, slots.size()):
		var it = slots[i]
		if it == null: continue
		if bool(it.get("tool", false)):
			if tool_i < 0: tool_i = i
		elif seed_i < 0 and str(it.get("id", "")).contains("seed"):
			seed_i = i
	if seed_i < 0:  # 新档包里只有工具：在快捷栏第一个空格放一叠芜菁种子（只在截图用的临时档里）
		for i in mini(12, slots.size()):
			if slots[i] == null or (slots[i] is Dictionary and slots[i].is_empty()):
				slots[i] = {"id": "turnip_seed", "quantity": 10, "quality": 0}
				seed_i = i
				break
	print("SHOT 种子格 ", seed_i, " ", slots[seed_i].get("id", "") if seed_i >= 0 else "", " 工具格 ", tool_i)
	farm.set_process(false)  # 停掉镜头和走路更新，手动摆
	farm.camera.zoom *= 3.0
	for face in [["朝下", Vector2.DOWN], ["朝上", Vector2.UP]]:
		for hold in [["空手", tool_i], ["举种子袋", seed_i]]:
			farm._select_slot(int(hold[1]))
			farm._update_overhead(0.0)
			farm.player.facing = face[1]
			farm.player.moving = false if "moving" in farm.player else false
			farm.camera.position = farm.player.position + Vector2(0, -14)
			farm.player.queue_redraw()
			await _frames(12)
			var img := root.get_texture().get_image()
			var c := Vector2i(960, 540)
			var crop := img.get_region(Rect2i(c.x - 220, c.y - 300, 440, 440))
			var path := out_dir.path_join("%s_%s_%s.png" % ["男主" if gender == "male" else "女主", face[0], hold[0]])
			crop.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
			print("SHOT ", path, " 举着 ", farm.player.overhead != null, " 图 ", farm.player.sheet_now())
	quit()
