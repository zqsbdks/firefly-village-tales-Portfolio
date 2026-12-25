extends SceneTree
## 室内整间截图（2026-11-23 用户要看村中心每栋房子里面的样子）：只摆室内场景、不进游戏、不带界面，
## 整间屋子一张图拍全（每格 48 像素，屋子大的自动缩小到不超过 2400 像素宽），图上标中文名。
## Godot_console --path . --script res://tools/art/map_grid/room_full_shots.gd -- "out=<目录>/" rooms=room_a:名字,room_b:名字
const TileMaps := preload("res://runtime/tile_maps.gd")
const BedroomDoors := preload("res://runtime/bedroom_doors.gd")
const BedroomDoorView := preload("res://ui/clear_farm/bedroom_door.gd")
var out_dir := "res://.test_runs/room_full/"
var rooms := []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="): out_dir = arg.substr(4)
		if arg.begins_with("rooms="):
			for r in arg.substr(6).split(","): rooms.append(r.split(":"))
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for r in rooms:
		var id: String = r[0]
		if not TileMaps.MAPS.has(id):
			print("没有这张室内图 ", id)
			continue
		var m: Node2D = load(TileMaps.MAPS[id].scene).instantiate()
		var size_cells := Vector2(m.get("size")) if m.get("size") != null else Vector2(24, 16)
		var px := minf(48.0, 2400.0 / size_cells.x)
		var zoom := px / 16.0
		var vp := SubViewport.new()
		vp.size = Vector2i(size_cells * px)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.snap_2d_transforms_to_pixel = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		root.add_child(vp)
		vp.add_child(m)
		_doors(id, m)
		var cam := Camera2D.new()
		cam.zoom = Vector2(zoom, zoom)
		cam.position = size_cells * 8.0
		vp.add_child(cam)
		cam.make_current()
		for i in 10: await process_frame
		await RenderingServer.frame_post_draw
		var nm: String = r[1] if r.size() > 1 else id
		vp.get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))
		print("截图 ", nm, " ", vp.size)
		vp.queue_free()
		await process_frame
	quit()


## 房门是游戏运行时按门表加的（同 farm.gd 的 _build_bedroom_doors），场景文件里没有，截图时照样加上（关着的样子）。
func _doors(id: String, map: Node) -> void:
	for door in BedroomDoors.doors(id) + BedroomDoors.free_doors(id):
		var node = BedroomDoorView.new()
		node.face = str(door.face)
		node.display_size = map.get_meta("door_" + node.face, Vector2.ZERO)
		node.style = str(door.get("style", "shoji"))
		node.wall = str(door.get("wall", ""))
		var decor: Dictionary = BedroomDoors.door_decor(id, door) if door.has("owners") else {}
		node.decor_path = str(decor.get("texture", ""))
		node.decor_mount = str(decor.get("mount", "panel"))
		var r = BedroomDoors.door_rect(door)
		node.position = Vector2(r.get_center().x, r.end.y)
		map.get_node("摆设").add_child(node)
