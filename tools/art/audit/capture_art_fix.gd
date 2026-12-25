extends SceneTree
## 美术检查补图接进游戏后的核对截图（2026-11-11，美术会话），1080p：
## 关卡四处（没清开、清开后）、九曲旧矿矿口、天镜湖旧船、爷爷笔记铁盒、试炼之窟和九曲旧矿的矿洞画面、本殿木栅、村民家楼梯；
## 再推到冬天 1 日看农场草地纹理、能拨开的草丛和带草石头。只截图，清开关卡只改界面里的状态（不进存档）。
## Godot_console --path . --position -6000,-6000 --script res://tools/art/audit/capture_art_fix.gd -- out=<目录> [gates]（gates 只截关卡）

const TileMaps := preload("res://runtime/tile_maps.gd")
const World := preload("res://runtime/clear_world.gd")
const Map := preload("res://runtime/clear_farm_map.gd")
const MainStory := preload("res://runtime/main_story.gd")

var farm
var out_dir := "res://.test_runs/art_fix/"
var only_gates := false
var only_mines := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a == "gates": only_gates = true
		elif a == "mines": only_mines = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_run")


func _run() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://art_fix/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://art_fix/"))
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(240.0)
	farm._sync_view()
	if only_mines:
		await _mines()
		quit()
		return
	# 倒木在蝉时雨森林最东边（镜头靠边），站到它西边 5 格
	var spots := {"cedar_log": Vector2(111.5, 42), "crater_rocks": Vector2(40, 7.5), "aoba_bridge": Vector2(9, 40), "stream_door": Vector2(26.5, 10.5)}
	for id in World.GATES:
		await _shot("gate_%s" % id, str(World.GATES[id].area), spots.get(id, Vector2.ZERO) * 16.0)
	farm.state["gates"] = World.GATES.keys()  # 只改界面状态，看清开后的样子
	for id in World.GATES:
		await _shot("gate_%s_opened" % id, str(World.GATES[id].area), spots.get(id, Vector2.ZERO) * 16.0)
	farm.state["gates"] = []
	if only_gates:
		quit()
		return
	if only_mines:
		await _mines()
		quit()
		return
	await _shot("old_mine", str(Map.OLD_MINE_SITE.area), Vector2(Map.OLD_MINE_SITE.position[0], Map.OLD_MINE_SITE.position[1]) + Vector2(0, 24))
	await _shot("boat", str(World.BOAT.area), World.boat_at("dock") + Vector2(0, 24))
	for id in MainStory.LORE:
		if MainStory.LORE[id].has("area"):
			await _shot("lore_%s" % id, str(MainStory.LORE[id].area), MainStory.lore_at(id) + Vector2(0, 24))
	await _shot("room_temple_honden", "temple_honden", Vector2.ZERO)
	await _shot("room_hamano", "room_hamano", Vector2.ZERO)
	await _shot("room_hamano", "room_hamano", Vector2.ZERO)
	await _mines()
	while int(farm.session.view().day) < 85:
		if not farm.session.advance_time(1200.0, false).get("ok", false): break
	farm.session.advance_time(240.0, false)
	farm._sync_view()
	print("ARTFIX 冬天 ", farm.state.get("season"), " 第 ", farm.session.view().day, " 天")
	await _shot("winter_farm", "farm", Vector2(TileMaps.facts("farm").size) * 8.0)
	for id in Map.BUSH_SPOTS:
		await _shot("winter_bush", Map.bush_area(id), Map.bush_spot(id) + Vector2(0, 20))
		break
	await _shot("winter_kyokyoku", "kyokyoku_trail", Vector2(TileMaps.facts("kyokyoku_trail").size) * 8.0)
	print("ARTFIX 完成")
	quit()


func _go(area: String, pos: Vector2) -> void:
	farm._close_modal()
	pos = _walkable_near(area, pos)
	farm.session._area = area
	farm.session.player_position = pos
	farm.player.position = pos
	farm._arrive({"ok": true})
	farm.story_check = false
	farm._update_camera()


func _shot(name: String, area: String, pos: Vector2) -> void:
	if pos == Vector2.ZERO: pos = Vector2(TileMaps.facts(area).size) * 8.0
	_go(area, pos)
	for i in 14: await process_frame
	_save(name)


func _save(name: String) -> void:
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("ARTFIX 截图 ", name, " ", farm.session.current_area(), " ", farm.player.position)


func _walkable_near(area: String, at: Vector2) -> Vector2:
	if TileMaps.walkable(area, at): return at
	for r in range(1, 14):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := at + Vector2(dx, dy) * 16.0
				if TileMaps.walkable(area, p): return p
	return at


func _mines() -> void:
	_go(str(Map.TEMPLE_SITE.area), Vector2(Map.TEMPLE_SITE.position[0], Map.TEMPLE_SITE.position[1]))  # 试炼之窟要站在遗址前进
	farm._enter_mine(1)
	for i in 12: await process_frame
	_save("mine_trial")
	if is_instance_valid(farm.investigate_view): farm.investigate_view.free()
	# 新档里试炼之窟还没解锁：直接拿矿洞画面喂一层假数据（只看背景和刻纹石、琥珀石、梯子的图，不进会话）
	var fake = load("res://ui/clear_farm/mine_view.gd").new()
	fake.farm = farm
	fake.cave = "trial"
	var nodes := []
	for i in 20: nodes.append({"index": i, "kind": "amber_stone" if i % 6 == 2 else "stone", "name": "琥珀石" if i % 6 == 2 else "刻纹石", "broken": i == 7, "hits": 0})
	fake.status = {"floor": 3, "title": "试炼之窟", "nodes": nodes, "ladder_index": 7}
	fake.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 50
	farm.add_child(layer)
	layer.add_child(fake)
	for i in 6: await process_frame
	_save("mine_trial_fake")
	layer.free()
	_go(str(Map.OLD_MINE_SITE.area), Vector2(Map.OLD_MINE_SITE.position[0], Map.OLD_MINE_SITE.position[1]))
	farm._enter_old_mine(1)
	for i in 12: await process_frame
	_save("mine_old")
	if is_instance_valid(farm.investigate_view): farm.investigate_view.free()
