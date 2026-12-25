extends SceneTree
## 土崖高低数据的图块表（2026-11-23 商店街第二版）：tilesets/earth_cliff_data.tres，三块带字色块“台1”“台2”“台3”，
## 在“高台/高台数据”层里涂：哪片地高出一级、两级、三级（不涂 = 0 级）。map_earth_cliff.gd 按上下两格的级差摆朝南的土崖。
## 做法同 build_format_tilesets.gd（带字色块用子视口画出来再读回）。
## Godot_console --headless --path . --script res://tools/art/map_format/build_earth_cliff_tileset.gd

const OUT := "res://tools/art/map_format/tilesets/"
const LEVELS := [
	{"id": "earth1", "name": "高一级", "glyph": "台1", "color": Color("c9a36a")},
	{"id": "earth2", "name": "高两级", "glyph": "台2", "color": Color("a97c45")},
	{"id": "earth3", "name": "高三级", "glyph": "台3", "color": Color("7f5a2e")},
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(64 * LEVELS.size(), 64)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	for i in LEVELS.size():
		var e: Dictionary = LEVELS[i]
		var at := Vector2(i * 64, 0)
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
		lab.add_theme_font_size_override("font_size", 19)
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
	var t := PortableCompressedTexture2D.new()
	t.keep_compressed_buffer = true
	t.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	ResourceSaver.save(t, OUT + "earth_cliff_data_icons.res")
	var tex: Texture2D = load(OUT + "earth_cliff_data_icons.res")
	var ts := TileSet.new()
	ts.tile_size = Vector2i(64, 64)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "id")
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(1, "name")
	ts.set_custom_data_layer_type(1, TYPE_STRING)
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(64, 64)
	ts.add_source(src, 0)
	for i in LEVELS.size():
		var c := Vector2i(i, 0)
		src.create_tile(c)
		var td := src.get_tile_data(c, 0)
		td.set_custom_data("id", LEVELS[i].id)
		td.set_custom_data("name", LEVELS[i].name)
	var err := ResourceSaver.save(ts, OUT + "earth_cliff_data.tres")
	print("土崖高低图块表 ", LEVELS.size(), " 块 ", error_string(err))
	quit()
