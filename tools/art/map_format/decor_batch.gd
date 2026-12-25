extends MultiMeshInstance2D
## 合批的背景装饰（2026-11-22，规则见 docs/systems/地图格式.md“走不到的装饰合批”）：
## 同一张图摆设层里、同一行（脚底 y 相同）、同一张图（春天那张）、同一份材质的、玩家和村民都走不到旁边的林子、灌木（贴地层的小草整层算一行），
## 加载时并成这一个 MultiMesh 画：每件一个实例，变换把单位方块铺到 Sprite2D 原来的目标框（含偏移、居中、缩放、翻转），
## 实例颜色 = 原来的 modulate × self_modulate；摇树着色器的相位按原来那件的位置算（实例自带数据补上实例原点到它的差），摇法和单独画时一样。
## 节点放在组里第一件原来的位置，y 排序不变。场景文件不改；挡路格由 map_root 在合批前记下照算；换季、节日补丁藏物件都照常。

var items: Array = []   ## 每件：{name, pos, scale, centered, offset, flip_h, flip_v, color, hidden}
var base := ""          ## 春天那张图的路径（换季按它换）

static var _quad: ArrayMesh


static func _unit_quad() -> ArrayMesh:
	if _quad == null:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_quad = ArrayMesh.new()
		_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _quad


## 把一张精灵记进来（调用方之后把原节点删掉）。
func add_sprite(s: Sprite2D) -> void:
	if items.is_empty():
		texture = s.texture
		base = str(s.get_meta("spring_texture")) if s.has_meta("spring_texture") else s.texture.resource_path
	items.append({"name": String(s.name), "pos": s.position, "scale": s.scale, "centered": s.centered, "offset": s.offset,
		"flip_h": s.flip_h, "flip_v": s.flip_v, "color": s.modulate * s.self_modulate, "hidden": false, "covered": false,
		"cell": Vector2i(floori(s.position.x / 16.0), floori((s.position.y - 1.0) / 16.0))})


## 按 items 和当前贴图重排实例（加好、换季、藏起一件后调）。
func rebuild() -> void:
	if multimesh == null:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_2D
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		multimesh.mesh = _unit_quad()
	var shown := items.filter(func(it): return not it.hidden and not it.covered)
	multimesh.instance_count = shown.size()
	var frame: Vector2 = texture.get_size() if texture != null else Vector2.ONE
	for i in shown.size():
		var it: Dictionary = shown[i]
		var at: Vector2 = it.offset - (frame / 2.0 if it.centered else Vector2.ZERO)
		var size := frame
		if it.flip_h: at.x += size.x; size.x = -size.x
		if it.flip_v: at.y += size.y; size.y = -size.y
		var local: Vector2 = it.pos - position
		# 单位方块 → 目标框（Sprite2D 的 dst_rect），再乘精灵自己的缩放、移到它的位置
		var xf := Transform2D(Vector2(size.x * it.scale.x, 0.0), Vector2(0.0, size.y * it.scale.y), local + at * it.scale)
		multimesh.set_instance_transform_2d(i, xf)
		multimesh.set_instance_color(i, it.color)
		# 画实例时 MODEL_MATRIX 已乘上实例变换（原点 = local + at × 缩放），补上到原来那件位置的差
		var back: Vector2 = -at * it.scale
		multimesh.set_instance_custom_data(i, Color(back.x, back.y, 0.0, 0.0))


## 按名字藏起 / 放回一件（节日补丁的 remove 用）。找到返回 true。
func set_item_hidden(item_name: String, hidden: bool) -> bool:
	for it in items:
		if it.name == item_name:
			it.hidden = hidden
			rebuild()
			return true
	return false


## 贴地层：铺了地砖、耕过的格盖住这格上的草叶小花（map_root._cover_decals）。
func set_cell_covered(c: Vector2i, cover: bool) -> void:
	var changed := false
	for it in items:
		if it.cell == c and it.covered != cover:
			it.covered = cover
			changed = true
	if changed: rebuild()


## 换季：和 map_root._season_swap 同一规则（路径里的 /spring/ 换成季节名，没有那一季的图就用春天的）。返回 Vector2i(换了几件, 缺几件)。
func set_season(s: String) -> Vector2i:
	if not base.contains("/spring/"): return Vector2i.ZERO
	var path := base if s == "spring" else base.replace("/spring/", "/%s/" % s)
	var missing := 0
	if not ResourceLoader.exists(path):
		path = base
		missing = 1
	if texture == null or texture.resource_path != path:
		texture = load(path)
		rebuild()
	return Vector2i((1 - missing) * items.size() if s != "spring" else 0, missing * items.size())
