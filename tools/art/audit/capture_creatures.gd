extends SceneTree
## 果树、牲畜、宠物换图后的核对截图（2026-11-11，美术会话），1080p。
## 开新档后只往界面的 state 里塞样例（6 个果树位各一种、各个阶段；畜栏和牧棚里鸡牛羊；跟着走的狗和猫），不进会话、不存档，
## 停掉界面的帧处理免得被真实状态盖回去，再截图：果园春夏秋冬、畜栏、牧棚、宠物（坐着、走路四个方向、刨土）。
## Godot_console --path . --position -6000,-6000 --script res://tools/art/audit/capture_creatures.gd -- out=<目录>

const TileMaps := preload("res://runtime/tile_maps.gd")
const Map := preload("res://runtime/clear_farm_map.gd")

var farm
var out_dir := "res://.test_runs/creatures/"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_run")


func _run() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_creatures/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_creatures/"))
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(240.0)
	farm._sync_view()
	# 果园：6 个果树位（3 格一棵），各种阶段
	var trees := [
		{"id": "t1", "plot": "orchard_01", "species": "persimmon", "growth": 28, "growth_days": 28, "fruit": 3},
		{"id": "t2", "plot": "orchard_02", "species": "apple", "growth": 28, "growth_days": 28, "fruit": 2},
		{"id": "t3", "plot": "orchard_03", "species": "fruit_02_2", "growth": 28, "growth_days": 28, "fruit": 3},
		{"id": "t4", "plot": "orchard_04", "species": "peach", "growth": 22, "growth_days": 28, "fruit": 0},
		{"id": "t5", "plot": "orchard_05", "species": "cherry", "growth": 12, "growth_days": 28, "fruit": 0},
		{"id": "t6", "plot": "orchard_06", "species": "fruit_01_2", "growth": 3, "growth_days": 28, "fruit": 0}]
	var animals := []
	for i in 7:
		var sp: String = ["chicken", "cow", "sheep", "chicken", "cow", "chicken", "sheep"][i]
		animals.append({"id": "a%d" % i, "species": sp, "outdoors": true, "ready": i % 3 == 0, "name": sp})
	_go("farm", Vector2(29.5, 28.5) * 16.0)
	for i in 8: await process_frame
	farm.set_process(false)
	for season in ["spring", "summer", "autumn", "winter"]:
		farm.state["season"] = season
		farm.state["trees"] = trees
		if farm.tile_maps.has("farm") and farm.tile_maps["farm"].has_method("set_season"): farm.tile_maps["farm"].set_season(season)
		for n in farm.orchard_nodes.values(): n.queue_redraw()
		for i in 5: await process_frame
		_save("orchard_%s" % season)
	farm.state["season"] = "spring"
	if farm.tile_maps.has("farm") and farm.tile_maps["farm"].has_method("set_season"): farm.tile_maps["farm"].set_season("spring")
	# 畜栏
	farm.set_process(true)
	var pen: Rect2 = Map.pen_rect()
	_go("farm", Vector2(pen.get_center().x, pen.end.y + 40.0))
	for i in 8: await process_frame
	farm.set_process(false)
	var stock: Dictionary = farm.state.get("livestock", {}).duplicate(true)
	stock["animals"] = animals
	stock["pet"] = {"kind": "dog", "name": "阿黄", "follow": true, "affection": 0, "training": 0, "indoors": false}
	farm.state["livestock"] = stock
	farm.pen_node.queue_redraw()
	# 宠物：狗坐着
	farm.pet_node.visible = true
	farm.pet_node.position = farm.player.position + Vector2(-26, 2)
	farm.pet_node.queue_redraw()
	for i in 5: await process_frame
	_save("pen_and_dog_sit")
	# 宠物走路四个方向、刨土（狗、猫）
	for kind in ["dog", "cat"]:
		farm.state["livestock"]["pet"]["kind"] = kind
		var k := 0
		for step in [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]:
			farm.pet_node.position = farm.player.position + Vector2(-60 + k * 40, 26)
			farm.pet_node.set_meta("last_pos", farm.pet_node.position - step)
			farm.pet_node.queue_redraw()
			for i in 3: await process_frame
			_save("pet_%s_walk_%d" % [kind, k])
			k += 1
		farm.pet_node.position = farm.player.position + Vector2(-26, 2)
		farm.pet_node.set_meta("last_pos", farm.pet_node.position)
		farm.pet_node.set_meta("moving_until", 0.0)
		farm.pet_task = {"kind": "treasure", "id": "x", "at": farm.pet_node.position}
		farm.pet_node.queue_redraw()
		for i in 3: await process_frame
		_save("pet_%s_dig" % kind)
		farm.pet_task = {}
		farm.pet_node.queue_redraw()
		for i in 3: await process_frame
		_save("pet_%s_sit" % kind)
	# 牧棚里
	farm.set_process(true)
	_go("barn", Vector2(TileMaps.facts("barn").size) * 8.0)
	for i in 8: await process_frame
	farm.set_process(false)
	for a in animals: a["outdoors"] = false
	stock = farm.state.get("livestock", {}).duplicate(true)
	stock["animals"] = animals
	farm.state["livestock"] = stock
	for n in farm.barn_nodes.values(): n.queue_redraw()
	for i in 5: await process_frame
	_save("barn")
	print("CREATURES 完成")
	quit()


func _go(area: String, pos: Vector2) -> void:
	farm._close_modal()
	if not TileMaps.walkable(area, pos):
		for r in range(1, 14):
			var found := false
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if not found and TileMaps.walkable(area, pos + Vector2(dx, dy) * 16.0):
						pos += Vector2(dx, dy) * 16.0
						found = true
			if found: break
	farm.session._area = area
	farm.session.player_position = pos
	farm.player.position = pos
	farm._arrive({"ok": true})
	farm.story_check = false
	farm._update_camera()


func _save(name: String) -> void:
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("CREATURES 截图 ", name)
