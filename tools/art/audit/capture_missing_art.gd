extends SceneTree
## 缺图补画的游戏内前后对比（2026-11-14）：开新档，在蝉时雨森林第 1 棵野树的位置记一棵雷击焦木（只改界面状态，不进存档），
## 站到它下面截图；焦木旁边按地图掉落物的画法摆涩柿、桦树皮、桤木果、雷击木的地图图。
## old：临时从登记表里拿掉 scenery:burnt_tree（看补画前画的占位），物品不摆。
## 用法：Godot_console --path . --position -6000,-6000 --script res://tools/art/audit/capture_missing_art.gd -- out=<png> [old] [area=<地图>]
const World := preload("res://runtime/clear_world.gd")
const DROPS := ["res://assets/items/icon/wildseed_1_map.png", "res://assets/items/icon/wildseed_2_map.png",
	"res://assets/items/icon/wildseed_3_map.png", "res://assets/items/icon/lightning_wood_map.png"]
var out := "res://.test_runs/missing_art.png"
var old := false
var area := "cicada_forest"
var farm


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("area="): area = a.substr(5)
		elif a == "old": old = true
	call_deferred("_start")


func _start() -> void:
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://missing_art_shot/"
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)
	for i in 5: await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(240.0)
	farm._sync_view()
	if old:
		farm.art._data.objects.erase("scenery:burnt_tree")
		farm.art._visual_cache.clear()
	var key := "%s|0" % area
	farm.state["lightning"] = {"burnt": {key: 1}, "removed": {}}
	var at = farm.session.tree_place(key)
	var stand: Vector2 = at.position + Vector2(0, 56)
	farm.session._area = area
	farm.session.player_position = stand
	farm.player.position = stand
	farm._arrive({"ok": true})
	farm.story_check = false
	farm._sync_burnt()
	if not old:
		var x := -36.0
		for path in DROPS:
			var s := Sprite2D.new()
			s.texture = load(path)
			s.scale = Vector2.ONE * 0.25
			s.offset = Vector2(0, -s.texture.get_height() / 2.0)
			s.position = at.position + Vector2(x + 40, 24)
			farm.area_roots[area].add_child(s)
			x += 16
	farm._update_camera()
	for i in 14: await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out))
	print("MISSING done ", out, " ", at)
	quit()
