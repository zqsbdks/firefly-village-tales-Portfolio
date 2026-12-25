extends SceneTree
## Capture the production native rig at the same idle time on either side of the layer change.
const Rig = preload("res://ui/components/insect_rig.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--neutral":
		export_neutral(args[1])
		return
	var output := args[0]
	DirAccess.make_dir_recursive_absolute(output)
	var view := SubViewport.new()
	view.size = Vector2i(700, 350)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	for i in range(1, 101):
		var path := "res://assets/items/insect_parts_v3/insect_v3_%03d_rig.json" % i
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var pair := []
		var bounds := Rect2()
		for j in 2:
			var rig := Rig.new()
			view.add_child(rig)
			if j == 0: Rig.memory_layouts[path] = raw
			rig.setup({"rig":path})
			Rig.memory_layouts.erase(path)
			rig.pose("idle", 1.8)
			rig.shadow.hide()
			rig.effects.hide()
			pair.append(rig)
			for sprite in rig.body.find_children("*","Sprite2D",true,false):
				if sprite.is_visible_in_tree() and sprite.texture != null:
					bounds = bounds.merge(sprite.global_transform * sprite.get_rect())
		var zoom := minf(328.0/bounds.size.x, 328.0/bounds.size.y)
		for j in 2:
			pair[j].scale = Vector2.ONE * zoom
			pair[j].position = Vector2(175+j*350,175)-bounds.get_center()*zoom
		await process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		if image.save_png(output.path_join("%03d.png" % i)) != OK:
			quit(1)
			return
		for rig in pair: rig.free()
	print("Captured 100 native pairs")
	quit()

## Export the textures and neutral transforms actually loaded by the production rig.
func export_neutral(destination: String) -> void:
	DirAccess.make_dir_recursive_absolute(destination)
	var path_by_id := {}
	var manifest := {}
	for i in range(1,101):
		var rig := Rig.new()
		root.add_child(rig)
		var base := "res://assets/items/insect_parts_v3/insect_v3_%03d_rig" % i
		rig.setup({"rig":base+".json"})
		if not rig.layout.get("wings_spread",false):
			for wing in rig.hind.values(): wing.hide()
		var rows := []
		for node in rig.body.find_children("*","Sprite2D",true,false):
			var s := node as Sprite2D
			if s.texture == null or not s.is_visible_in_tree() or not s.has_meta("dorsal_z"): continue
			var id := s.texture.get_instance_id()
			if not path_by_id.has(id):
				var fname := "%03d_%04d.png" % [i,path_by_id.size()]
				var im := s.texture.get_image()
				if im.has_mipmaps(): im.clear_mipmaps()
				if im.save_png(destination.path_join(fname)) != OK:
					quit(1)
					return
				path_by_id[id] = fname
			var t := rig.body.global_transform.affine_inverse()*s.global_transform
			var origin := t*s.get_rect().position
			rows.append([s.get_meta("dorsal_z"),path_by_id[id],t.x.x,t.y.x,origin.x,t.x.y,t.y.y,origin.y])
		manifest["%03d" % i] = rows
		rig.free()
	var f:=FileAccess.open(destination.path_join("manifest.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest))
	f.close()
	print("native rest exported ",manifest.size())
	quit()
