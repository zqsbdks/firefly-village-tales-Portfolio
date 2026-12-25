extends SceneTree
## 生成图块版地图格式的通用图块表（map_defs.gd 改了就重跑）。要窗口（画图标要渲染），不能 --headless：
## Godot_console --path . --script res://tools/art/map_format/build_format_tilesets.gd
## 输出到 tools/art/map_format/tilesets/：
##   ground_data / floor_data / tilled_data / overrides / areas / rooms / markers / cliff_data.tres —— 编辑器里画数据层用的图块表，
##     每块是带字的色块（字是种类的头一两个字），自定义数据 id、name 记种类；
##   *_icons.res —— 这些图块表的图（无损压缩，不用导入就能读）；
##   shapes_16.res、shapes_81.res —— 地面显示层的形状图块；patch_16.res、soil_81.res —— 玩家地砖、耕地的圆角方块（见 map_ground.gd）。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const Ground := preload("res://tools/art/map_format/map_ground.gd")
const OUT := "res://tools/art/map_format/tilesets/"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for t in [["ground_data", Defs.GROUND], ["floor_data", Defs.FLOOR], ["tilled_data", Defs.TILLED],
			["areas", Defs.AREAS], ["rooms", Defs.ROOMS], ["markers", Defs.MARKERS], ["cliff_data", Defs.HIGHLAND]]:
		var entries := []
		for i in t[1].size():
			var e: Dictionary = t[1][i].duplicate()
			e["coords"] = Defs.atlas_coords(i)
			entries.append(e)
		await _tileset(t[0], entries)
	var over := []
	for r in Defs.OVERRIDES.size():
		for c in Defs.OVERRIDES[r].size():
			var e: Dictionary = Defs.OVERRIDES[r][c].duplicate()
			e["coords"] = Vector2i(c, r)
			over.append(e)
	await _tileset("overrides", over)
	for states in [2, 3]:
		var img := Ground.shape_image(states)
		_bake(img, OUT + ("shapes_16.res" if states == 2 else "shapes_81.res"))
	_bake(Ground.patch_image(), OUT + "patch_16.res")
	_bake(Ground.soil_image(), OUT + "soil_81.res")
	print("FORMAT 图块表完成")
	quit()


func _tileset(tname: String, entries: Array) -> void:
	var rows := 1
	for e in entries:
		rows = maxi(rows, e.coords.y + 1)
	var img: Image = await _icons(entries, Vector2i(Defs.COLS, rows))
	var tex := _bake(img, OUT + tname + "_icons.res")
	var ts := TileSet.new()
	ts.tile_size = Vector2i(Defs.PX, Defs.PX)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "id")
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(1, "name")
	ts.set_custom_data_layer_type(1, TYPE_STRING)
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(Defs.PX, Defs.PX)
	ts.add_source(src, 0)
	for e in entries:
		src.create_tile(e.coords)
		var td := src.get_tile_data(e.coords, 0)
		td.set_custom_data("id", e.id)
		td.set_custom_data("name", e.name)
	var err := ResourceSaver.save(ts, OUT + tname + ".tres")
	print("FORMAT ", tname, " ", entries.size(), " 块 ", error_string(err))


## 带字的色块：深色描边、半透明底色、白字黑边。用一个子视口画出来再读回图。
func _icons(entries: Array, grid: Vector2i) -> Image:
	var vp := SubViewport.new()
	vp.size = grid * Defs.PX
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	for e in entries:
		var at := Vector2(e.coords) * Defs.PX
		var edge := ColorRect.new()
		edge.color = Color(0.08, 0.08, 0.08, 0.9)
		edge.position = at + Vector2(1, 1)
		edge.size = Vector2(62, 62)
		vp.add_child(edge)
		var fill := ColorRect.new()
		fill.color = Color(e.color, 0.85)
		fill.position = at + Vector2(4, 4)
		fill.size = Vector2(56, 56)
		vp.add_child(fill)
		var lab := Label.new()
		lab.text = e.glyph
		lab.position = at
		lab.size = Vector2(64, 64)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lab.add_theme_font_size_override("font_size", 30 if String(e.glyph).length() == 1 else 19)
		lab.add_theme_color_override("font_color", Color.WHITE)
		lab.add_theme_color_override("font_outline_color", Color.BLACK)
		lab.add_theme_constant_override("outline_size", 7)
		vp.add_child(lab)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	vp.queue_free()
	return img


## 存成无损压缩的贴图资源（.res）：Godot 直接能读，不用先导入。
func _bake(img: Image, path: String) -> Texture2D:
	var t := PortableCompressedTexture2D.new()
	t.keep_compressed_buffer = true
	t.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var err := ResourceSaver.save(t, path)
	if err != OK:
		push_error("存不了 %s：%s" % [path, error_string(err)])
	# 从文件读回来，图块表就按路径引用这张图，不把图塞进 .tres。
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
