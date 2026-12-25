extends Node2D
## 一屏试做（2026-11-23，照一屏样张；不动商店街正式图）。读 assets/map.json 搭图：
##   会动的水垫底（只铺在水格）→ 底层地面（大张贴图按格子地形拼）→ 上层交界块（草—石板边、石砌护岸）
##   → 贴地的东西（桥、码头）→ 影子 → 按前后排序的房子、神木、摊子、灯、树、人；另建挡路。
## 美术根节点统一缩放 0.25（64 源像素一格），每件自己缩放 1.0，最近邻。

const T := 16.0
var dir := ""
var map_name := "map.json"


func build(asset_dir: String, ground_only := false) -> void:
	dir = asset_dir
	name = "一屏试做"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(map_name)))
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://tools/art/map_format/water_tile.gdshader")
	wmat.set_shader_parameter("water_tex", load("res://assets/map_village_c/spring/water_tile.png"))
	var ws := Sprite2D.new()
	ws.name = "水面垫底"
	ws.centered = false
	ws.material = wmat
	ws.texture = _tex(str(m.water_mask))
	ws.scale = Vector2(0.25, 0.25)
	add_child(ws)
	var art := Node2D.new()
	art.name = "美术"
	art.scale = Vector2(0.25, 0.25)
	add_child(art)
	art.add_child(_sprite(str(m.base), Vector2.ZERO, "底层地面"))
	art.add_child(_sprite(str(m.overlay), Vector2.ZERO, "上层交界块"))
	if ground_only: return
	var flat := Node2D.new()
	flat.name = "贴地"
	art.add_child(flat)
	for o in m.flat:
		flat.add_child(_sprite(str(o.file), Vector2(o.x, o.y), str(o.name)))
	if m.has("shadow"):
		art.add_child(_sprite(str(m.shadow), Vector2.ZERO, "影子"))
	var ys := Node2D.new()
	ys.name = "前后排序"
	ys.y_sort_enabled = true
	art.add_child(ys)
	for o in m.standing:
		ys.add_child(_standing(str(o.file), Vector2(o.x, o.y), bool(o.get("flip", false)), str(o.name)))
	var body := StaticBody2D.new()
	body.name = "挡路"
	add_child(body)
	for poly in m.get("collision", []):
		var pts := PackedVector2Array()
		for p in poly: pts.append(Vector2(p[0], p[1]))
		var cp := CollisionPolygon2D.new()
		cp.polygon = pts
		body.add_child(cp)


func _tex(f: String) -> Texture2D:
	return ImageTexture.create_from_image(Image.load_from_file(dir.path_join(f).simplify_path()))


func _sprite(f: String, pos: Vector2, nm := "") -> Sprite2D:
	var s := Sprite2D.new()
	if nm != "": s.name = nm
	s.texture = _tex(f)
	s.centered = false
	s.position = pos
	return s


func _standing(f: String, foot: Vector2, flip: bool, nm: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = nm
	s.texture = _tex(f)
	s.centered = false
	var sz := s.texture.get_size()
	s.offset = Vector2(-floorf(sz.x / 2.0), -sz.y)
	s.position = foot
	s.flip_h = flip
	return s
