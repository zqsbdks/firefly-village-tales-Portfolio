extends SceneTree
## 旧美术重画清单的游戏内前后对比（2026-11-14）：新农场上照开场 FARM_PROPS 的位置、缩放摆一遍农场门口的荒草、树桩、旧木桩、旧推车，
## 旁边按地图寻找点的画法（锚点在脚底、0.25 倍）摆一个街坊小事寻找点；old 用重画前的图（village_v1、placeholders），否则用现在的图。
## 只截图不改玩法。用法：Godot_console --path . --position -6000,-6000 --script res://tools/art/audit/capture_redraw.gd -- out=<png> [old]
const Opening := preload("res://ui/clear_farm/opening_village.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const OLD := {
	"res://assets/clear_farm/standard_v1/old_stakes.png": "res://assets/clear_farm/village_v1/old_stakes.png",
	"res://assets/clear_farm/standard_v1/handcart.png": "res://assets/clear_farm/village_v1/handcart.png",
}
var out := "res://.test_runs/redraw.png"
var old := false
var farm


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a == "old": old = true
	call_deferred("_start")


func _start() -> void:
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://redraw_shot/"
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)
	for i in 5: await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(240.0)
	farm._sync_view()
	var base := Vector2.ZERO
	for e in Opening.FARM_PROPS:
		var path: String = OLD.get(str(e[0]), str(e[0])) if old else str(e[0])
		var s := Sprite2D.new()
		s.texture = load(path)
		s.scale = Vector2.ONE * float(e[2])
		s.offset = Vector2(0, -s.texture.get_height() / 2.0)
		s.position = e[1]
		farm.area_roots["farm"].add_child(s)
		base += e[1]
	base /= Opening.FARM_PROPS.size()
	var spot := Sprite2D.new()
	spot.texture = load("res://assets/placeholders/errand_spot.png" if old else "res://assets/clear_farm/standard_v1/errand_spot.png")
	spot.scale = Vector2.ONE * 0.25
	spot.offset = Vector2(0, -spot.texture.get_height() / 2.0)
	spot.position = Vector2(740, 330)  # 门口小路右边的空地
	farm.area_roots["farm"].add_child(spot)
	# 站在这几件中间偏右，镜头里旧木桩、推车、寻找点都不被树和对话框挡住
	var stand := Vector2(700, 345)
	farm.session._area = "farm"
	farm.session.player_position = stand
	farm.player.position = stand
	farm._arrive({"ok": true})
	farm._update_camera()
	for i in 14: await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out))
	print("REDRAW done ", out)
	quit()
