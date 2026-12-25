extends Control
## 虫箱纯表现：原尺寸地面平铺、木框、按箱子编号固定的摆件组，不参与输入和玩法状态。
const ROOT := "res://assets/minigames/insect_box/"
const RIM := 32.0
const COLORS := {"sand": Color("d9c08a"), "kuchiki": Color("6b4a2b"), "leaf": Color("7a9a4a"), "water": Color("7fb3b8"),
	"garden": Color("9cbf6a"), "cave": Color("8a8070"), "bamboo": Color("c9b27a"), "amber": Color("a07a40"), "old": Color("b89a6a")}
# 已逐张看过九种旧图：这块中央区域避开朽木、三叶草、叶片、岩石和箱壁。
const FALLBACK_REGION := Rect2(0.42, 0.40, 0.18, 0.23)
var texture: Texture2D
var source := Rect2()
var ground_mode := "color"
var ground_color := Color("b89a6a")
var placements: Array = []
var props_layer: Node2D


func configure(kind: String, box_id: String, world: Vector2, art_root: String = ROOT) -> void:
	size = world
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground_color = COLORS.get(kind, COLORS.old)
	texture = _texture(art_root.path_join("ground_%s.png" % kind))
	ground_mode = "ground"
	if texture == null:
		texture = _texture(art_root.path_join("inside_%s.png" % kind))
		ground_mode = "legacy" if texture != null else "color"
	source = Rect2()
	if texture != null:
		source = Rect2(Vector2.ZERO, texture.get_size())
		if ground_mode == "legacy":
			source = Rect2((texture.get_size() * FALLBACK_REGION.position).floor(), (texture.get_size() * FALLBACK_REGION.size).floor().max(Vector2.ONE))
	if is_instance_valid(props_layer):
		remove_child(props_layer)
		props_layer.queue_free()
	props_layer = Node2D.new()
	props_layer.name = "Props"
	props_layer.z_index = 1 # 虫身 5，腿相对 -3，最低是 2；摆件必须低于腿。
	add_child(props_layer)
	placements = layout(box_id, world, read_props(art_root.path_join("props_" + kind)))
	for item in placements:
		var sprite := Sprite2D.new()
		sprite.texture = item.texture
		sprite.position = item.position
		props_layer.add_child(sprite)
	queue_redraw()


static func _texture(path: String) -> Texture2D:
	if FileAccess.file_exists(path + ".import") and ResourceLoader.exists(path): return load(path) as Texture2D
	# 主管新放进来的 PNG 尚未导入时也能用；导出包仍优先走资源加载器。
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty(): return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(path): return load(path) as Texture2D
	return null


## 清单只接受本目录单件 PNG；缺图、缺清单、坏条目均跳过，不能把整张旧场景当摆件。
static func read_props(folder: String) -> Array:
	var path := folder.path_join("props.json")
	if not FileAccess.file_exists(path): return []
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK: return []
	var doc = json.data
	if not doc is Dictionary or doc.get("version") != 1 or not doc.get("props") is Array: return []
	var entries: Array = []
	var seen := {}
	for row in doc.props:
		if not row is Dictionary: continue
		var file := str(row.get("file", ""))
		var category := str(row.get("category", ""))
		var footprint = row.get("footprint", [])
		if file.get_file() != file or not file.ends_with(".png") or seen.has(file) or category.is_empty(): continue
		if not row.get("stackable") is bool or not footprint is Array or footprint.size() != 2: continue
		if not (footprint[0] is float or footprint[0] is int) or not (footprint[1] is float or footprint[1] is int): continue
		var extent := Vector2(float(footprint[0]), float(footprint[1]))
		if not extent.is_finite() or extent.x <= 0 or extent.y <= 0: continue
		var tex := _texture(folder.path_join(file))
		if tex == null: continue
		seen[file] = true
		entries.append({"file": file, "category": category, "stackable": row.stackable, "footprint": extent, "texture": tex})
	entries.sort_custom(func(a, b): return a.file < b.file)
	return entries


## 每屏一组；组内 2～4 件，组与组至少留 160 像素走廊。单件原尺寸放不下就略过，不缩图凑数。
static func layout(box_id: String, world: Vector2, entries: Array) -> Array:
	var out: Array = []
	if entries.is_empty(): return out
	var random := RandomNumberGenerator.new()
	random.seed = hash(box_id)
	var columns := maxi(1, roundi(world.x / 1280.0))
	var rows := maxi(1, roundi(world.y / 720.0))
	var cell := world / Vector2(columns, rows)
	for y in rows:
		for x in columns:
			var bounds := Rect2(Vector2(x, y) * cell, cell).grow(-80.0)
			var available := entries.filter(func(e): return e.texture.get_size().max(e.footprint).x <= bounds.size.x and e.texture.get_size().max(e.footprint).y <= bounds.size.y)
			if available.is_empty(): continue
			var cluster: Array = []
			var count := random.randi_range(2, 4)
			for attempt in 80:
				if cluster.size() >= count: break
				var entry: Dictionary = available[random.randi_range(0, available.size() - 1)]
				if available.size() > 1 and cluster.any(func(other): return other.file == entry.file): continue
				var extent: Vector2 = entry.texture.get_size().max(entry.footprint)
				var room := bounds.size - extent
				var at := bounds.get_center() + Vector2(random.randf_range(-0.5, 0.5), random.randf_range(-0.5, 0.5)) * room * 0.9
				# 宽朽木靠组的一侧，给其他单件留连续空间，避免第一件横在正中挤掉整组。
				if cluster.is_empty() and extent.x > bounds.size.x * 0.5:
					at.x = bounds.position.x + extent.x * 0.5 if random.randf() < 0.5 else bounds.end.x - extent.x * 0.5
				var occupied := Rect2(at - extent * 0.5, extent)
				if cluster.any(func(other): return occupied.grow(12.0).intersects(other.rect) and not (entry.stackable and other.stackable)): continue
				var piece := entry.duplicate()
				piece.merge({"position": at, "rect": occupied, "group": y * columns + x})
				cluster.append(piece)
			# 不完整的孤件不成组；素材超大时宁可留空。
			if cluster.size() >= 2: out.append_array(cluster)
	return out


func _draw() -> void:
	var inner := Rect2(Vector2.ONE * RIM, size - Vector2.ONE * RIM * 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color("583820"))
	draw_rect(inner, ground_color)
	if texture != null and source.has_area():
		# 每个目标矩形与源裁片等大，末行末列裁掉溢出部分，既不镜像也不拉伸。
		for y in ceili(inner.size.y / source.size.y):
			for x in ceili(inner.size.x / source.size.x):
				var at := inner.position + Vector2(x, y) * source.size
				var extent := source.size.min(inner.end - at)
				draw_texture_rect_region(texture, Rect2(at, extent), Rect2(source.position, extent))
	# 一圈固定宽度木框，整箱中间没有隔板。
	draw_rect(Rect2(Vector2.ONE * 12, size - Vector2.ONE * 24), Color("a96d39"), false, 20)
	draw_rect(Rect2(Vector2.ONE * 3, size - Vector2.ONE * 6), Color("d7a05e"), false, 3)
	draw_rect(inner.grow(2), Color("39291d"), false, 4)
