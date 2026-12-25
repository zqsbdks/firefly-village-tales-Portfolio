extends RefCounted
## 家具图左上角为 (0,0)，右下角为 (1,1)。只算画面，坐点、朝向和占位仍由 Seats 决定。
const Seats = preload("res://runtime/seats.gd")
const PATH := "res://config/seat_layers.json"
const CELL := Vector2i(96, 128)
const HEAD_WIDTH := 0.85 * 16.0
static var _data := {}
static var _fronts := {}
static var _frames := {}


static func _table() -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


## 相对家具底边的床边站点，保留每位住户原有的靠床路线。
static func bed_stands(who: String, bed: Dictionary) -> Dictionary:
	var family := Seats.art_family(str(bed.get("art", "")))
	if family.is_empty(): return {}
	return _table().bed_stands.get(who.trim_prefix("npc."), {}).get(family[0], {})


static func bind(seat: Dictionary, who: String) -> Dictionary:
	if seat.is_empty(): return {}
	var data := _table()
	if seat.pose != "lie" and who.trim_prefix("npc.") not in data.sitters: return {}
	var family := Seats.art_family(seat.art)
	if family.is_empty(): return {}
	var view: Dictionary = data.furniture.get(family[0], {}).get(family[1], {})
	if view.is_empty(): return {}
	var i := int(str(seat.id).get_slice("#", 1))
	var xy: Array = view.points[i]
	var size: Vector2 = seat.size * seat.get("art_scale", Vector2.ONE) / 4.0
	var rect := Rect2(seat.foot - size * Vector2(0.5, 1), size)
	var p := Vector2(xy[0], xy[1])
	if seat.flip: p.x = 1.0 - p.x
	var layer := {"sort": seat.sort, "view": view, "rect": rect, "point": rect.position + p * size, "art": seat.art, "flip": seat.flip}
	if view.has("inner"):
		var inner := float(view.inner)
		layer.inner = rect.position.x + (1.0 - inner if seat.flip else inner) * size.x
	if view.has("edge"):
		var toward := str(view.toward)
		if seat.flip: toward = {"left": "right", "right": "left"}.get(toward, toward)
		var axis: Vector2 = {"down": Vector2.DOWN, "up": Vector2.UP, "right": Vector2.RIGHT, "left": Vector2.LEFT}[toward]
		var edge := float(view.edge)
		layer.axis = axis
		var cut: Vector2 = layer.point
		if axis.x != 0.0: cut.x = rect.position.x + (1.0 - edge if seat.flip else edge) * size.x
		else: cut.y = rect.position.y + edge * size.y
		layer.cut = cut
	return layer


## 只量这套人体/衣物自己的可见像素；换装后共用同一变换。用于侧坐的后背边和睡头外框。
static func metrics(textures: Array, src: Rect2i, back_row := -1) -> Dictionary:
	var key := [textures, src, back_row]
	if _frames.has(key): return _frames[key]
	var used := Rect2i()
	var left := src.size.x
	var right := 0
	for tex: Texture2D in textures:
		var im := tex.get_image()
		if im == null or im.is_empty(): continue
		if im.is_compressed(): im.decompress()
		var frame := im.get_region(src)
		var bounds := frame.get_used_rect()
		if bounds.has_area(): used = used.merge(bounds) if used.has_area() else bounds
		if back_row >= 0:
			for x in frame.get_width():
				if frame.get_pixel(x, clampi(back_row, 0, frame.get_height()-1)).a8 > 60:
					left = mini(left, x)
					right = maxi(right, x + 1)
	var result := {"bounds": used, "left": left, "right": right}
	_frames[key] = result
	return result


## 返回 [人物源像素 → 世界坐标的变换, 画布矩形, 取图矩形]。镜像作用于人物，不翻家具。
## floor：坐在地上的坐垫上（村民没有跪坐图，借坐椅子的格）。任何朝向都只画到屁股，腿收在坐垫里不露出来（2026-11-21 主管定）。
static func seated(layer: Dictionary, face: String, textures: Array, src: Rect2i, hip: Vector2, scale_px: float, mirrored: bool, chair: bool, floor := false) -> Array:
	var target: Vector2 = layer.point
	var pivot := hip
	if chair and face in ["left", "right"] and layer.has("inner"):
		var back := metrics(textures, src, roundi(hip.y - 3.5 / scale_px))
		var use_right := (face == "left") != mirrored
		pivot.x = float(back.right if use_right else back.left)
		target.x = layer.inner + (-0.5 if face == "left" else 0.5)
	var scale_xy := Vector2(-scale_px if mirrored else scale_px, scale_px)
	var region := Rect2(src)
	if chair and (face == "up" or floor): region.size.y = minf(region.size.y, hip.y)
	return [Transform2D(0, scale_xy, 0, target), Rect2(-pivot, region.size), region]


static func sleeping(layer: Dictionary, textures: Array, body_scale: float) -> Array:
	var src := Rect2i(Vector2i(CELL.x * 3, 0), CELL)
	var used: Rect2i = metrics(textures, src).bounds
	if not used.has_area(): return []
	var px := HEAD_WIDTH * body_scale / used.size.x
	var axis: Vector2 = layer.axis
	var chin: Vector2 = layer.cut + axis * 1.5 * body_scale
	# 原格下端有少量领口。下巴压进被沿，衣领留在被子下面。
	var pivot := Vector2(used.size.x * 0.5, used.size.y * 0.88)
	return [Transform2D(axis.angle() - PI / 2, Vector2.ONE * px, 0, chin), Rect2(-pivot, used.size), Rect2(src.position + used.position, used.size)]


static func _pixels(r: Array, size: Vector2i) -> Rect2i:
	var start := Vector2i(roundi(r[0] * size.x), roundi(r[1] * size.y))
	var end := Vector2i(roundi(r[2] * size.x), roundi(r[3] * size.y))
	return Rect2i(start, end-start)


## 按本朝向的矩形复制原像素。背椅把座垫留空，沙发只取近侧扶手；不生成磁盘资源。
static func foreground(layer: Dictionary) -> Texture2D:
	var path := str(layer.art)
	if _fronts.has(path): return _fronts[path]
	var spec: Dictionary = layer.view
	if not spec.has("front"): return null
	var original: Image = load(path).get_image()
	_fronts[path] = ImageTexture.create_from_image(cut_foreground(original, spec))
	return _fronts[path]


static func cut_foreground(original: Image, spec: Dictionary) -> Image:
	if original.is_compressed(): original.decompress()
	original.convert(Image.FORMAT_RGBA8)
	var size := original.get_size()
	var mask := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for bounds in spec.front:
		var r := _pixels(bounds, size)
		mask.blit_rect(original, r, r.position)
	for points in spec.get("polygons", []):
		var polygon := PackedVector2Array()
		for xy in points: polygon.append(Vector2(xy[0]*size.x, xy[1]*size.y))
		for y in size.y:
			for x in size.x:
				if Geometry2D.is_point_in_polygon(Vector2(x+0.5,y+0.5),polygon):
					mask.set_pixel(x,y,original.get_pixel(x,y))
	for hole in spec.get("holes", []): mask.fill_rect(_pixels(hole, size), Color.TRANSPARENT)
	if spec.has("cushion"):
		for y in size.y:
			for x in size.x:
				var c := mask.get_pixel(x, y)
				if spec.cushion == "cream" and c.r8 > 205 and c.g8 > 190 and c.b8 > 150 or spec.cushion == "red" and c.r > c.g * 1.6 and c.b > c.g * 1.25:
					mask.set_pixel(x, y, Color.TRANSPARENT)
	return mask
