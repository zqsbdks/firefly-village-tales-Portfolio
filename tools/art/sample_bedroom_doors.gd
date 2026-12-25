extends SceneTree
## 卧室门样张（2026-11-16）：把各种门按门表装到它所在的那面墙上（真的室内场景 + ui/clear_farm/bedroom_door.gd），
## 每种门截“关、开一半、全开”三张拼成一排，存到 reports/bedroom_doors_20261116/样张_<种类>.png（4 倍，1 格 64 像素）。
## 用法：Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --script res://tools/art/sample_bedroom_doors.gd [-- only=shoji_front,…]
const Doors = preload("res://runtime/bedroom_doors.gd")
const DoorView = preload("res://ui/clear_farm/bedroom_door.gd")
const LIST := {"shoji_front": ["room_asakura_2f", 0], "fusuma_front": ["room_grocery_2f", 1], "plank_front": ["room_boat", 0],
	"panel_front": ["room_kashiwagi_2f", 1], "shoji_side": ["room_kuze", 0], "fusuma_side": ["room_saegusa", 0], "plank_side": ["room_forester", 0]}
var OUT := "res://reports/bedroom_doors_20261116/"  # 参数 out=res://… 可改输出目录（11-18 加，看门上挂饰用）


func _initialize() -> void:
	call_deferred("go")


func go() -> void:
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="): only = Array(a.substr(5).split(","))
		if a.begins_with("out="): OUT = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for key in LIST:
		if not only.is_empty() and not key in only: continue
		var area: String = LIST[key][0]
		var door: Dictionary = Doors.doors(area)[LIST[key][1]]
		var shots: Array = []
		for f in 3:
			var vp := SubViewport.new()
			vp.size = Vector2i(6 * 64, 8 * 64)
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(vp)
			var m: Node2D = load("res://tools/art/map_grid/scenes/%s.tscn" % area).instantiate()
			m.scale = Vector2(4, 4)
			var r: Rect2 = Doors.door_rect(door)
			m.position = -Vector2((r.get_center().x - 3 * 16) * 4, (r.end.y - 5 * 16) * 4)
			vp.add_child(m)
			var node = DoorView.new()
			node.face = str(door.face); node.style = str(door.style); node.wall = str(door.wall)
			var dec: Dictionary = Doors.door_decor(area, door)  # 11-18：门上挂饰按配置一起装上
			if not dec.is_empty(): node.decor_path = str(dec.get("texture", "")); node.decor_mount = str(dec.get("mount", "panel"))
			node.position = Vector2(r.get_center().x, r.end.y)
			m.get_node("摆设").add_child(node)
			node.open = f / 2.0
			node.queue_redraw()
			for k in 4: await process_frame
			shots.append(vp.get_texture().get_image())
			vp.queue_free()
		var sheet := Image.create(shots.size() * (6 * 64 + 16) - 16, 8 * 64, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.1, 0.1, 0.1))
		for i in shots.size():
			sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, shots[i].get_size()), Vector2i(i * (6 * 64 + 16), 0))
		sheet.save_png(OUT + "样张_%s.png" % key)
		print("样张 ", key)
	quit(0)
