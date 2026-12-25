extends SceneTree
## 升级与修复建筑室内出图用的第四张参考图（2026-11-10）：把已采用的室内家具、墙面竖条和地板拼成两张 JPG，
## 放进 art_work/upgrade_interiors_20261109/refs/（upg_furn.jpg、upg_wallref.jpg），代表现在的画法和细节量。只读素材，不改游戏。
## Godot_console --headless --path . --script res://tools/art/upgrade_rooms/make_refs.gd
const OUT := "res://art_work/upgrade_interiors_20261109/refs/"
const FURN := ["f_kamado", "f_bed", "f_bookshelf", "f_cupboard", "f_dtable", "f_plantstand", "ema_rack", "f_wardrobe", "f_bugcage",
	"carpenter_bench", "specimen_cabinet", "prop_tripod", "f_teacab", "f_ricejar"]
const WALLS := ["wall_earth", "wall_plaster", "wall_boards", "wall_washi", "wall_kitchen"]
const FLOORS := ["floor_wood_light", "floor_doma", "floor_tatami_mat"]
const BG := Color("f7f1e3")


func _initialize() -> void:
	var furn: Array = []
	for n in FURN: furn.append(_load("res://assets/map_interior/%s.png" % n, 2))
	_sheet(furn, 1500, "upg_furn.jpg")
	var walls: Array = []
	for n in WALLS: walls.append(_load("res://assets/map_format/interior/%s.png" % n, 3))
	for n in FLOORS: walls.append(_load("res://assets/map_format/interior/%s.png" % n, 3))
	_sheet(walls, 1500, "upg_wallref.jpg")
	quit()


func _load(path: String, scale: int) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	assert(img != null, path)
	img.convert(Image.FORMAT_RGBA8)
	img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
	return img


## 一排排往下摆，每排底边对齐。
func _sheet(images: Array, width: int, file: String) -> void:
	var gap := 36
	var rows: Array = [[]]
	var x := gap
	for img in images:
		if x + img.get_width() + gap > width and not rows[-1].is_empty():
			rows.append([])
			x = gap
		rows[-1].append(img)
		x += img.get_width() + gap
	var height := gap
	for row in rows:
		var tall := 0
		for img in row: tall = maxi(tall, img.get_height())
		height += tall + gap
	var sheet := Image.create(width, height, false, Image.FORMAT_RGBA8)
	sheet.fill(BG)
	var y := gap
	for row in rows:
		var tall := 0
		var total := gap
		for img in row:
			tall = maxi(tall, img.get_height())
			total += img.get_width() + gap
		x = gap + (width - total) / 2
		for img in row:
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, y + tall - img.get_height()))
			x += img.get_width() + gap
		y += tall + gap
	sheet.convert(Image.FORMAT_RGB8)
	sheet.save_jpg(ProjectSettings.globalize_path(OUT + file), 0.9)
	print(file, " ", sheet.get_size())
