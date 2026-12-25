extends SceneTree
## 性能改动的行为对照：缓存与索引不改变输出，脏地图恢复后与完整重建一致。
const Registry = preload("res://runtime/content_registry.gd")
const Art = preload("res://runtime/art_variants.gd")
const MapRoot = preload("res://tools/art/map_format/map_root.gd")
const Ground = preload("res://tools/art/map_format/map_ground.gd")
const Cliff = preload("res://tools/art/map_format/map_cliff.gd")
const Defs = preload("res://tools/art/map_format/map_defs.gd")
const Canvas = preload("res://ui/components/activity_canvas.gd")
const TURNIP := "content:crop:74f762873688a6ee86df"
var checks := 0
var failures := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("失败：", label)

func _initialize() -> void:
	call_deferred("run")

func test_registry_index() -> void:
	var registry = Registry.new()
	check(registry.load_default().ok, "内容登记加载")
	var before: Dictionary = registry.snapshot()
	for name in ["石头", "萝卜", "蟋蟀", "不存在的名字"]:
		for category in ["", "insect", "crop", "material"]:
			var expected: Array = []
			for entry in before.entries:
				if entry.name == name and (category == "" or entry.category == category):
					expected.append(entry)
			check(registry.find_by_name(name, category) == expected, "名字索引保留旧顺序与重名：%s/%s" % [name, category])
			var expected_id: String = str(expected[0].id) if expected.size() == 1 else ""
			check(registry.unique_id_by_name(name, category) == expected_id, "唯一身份不猜测歧义：%s/%s" % [name, category])
	for kind in before.runtime_bindings:
		for id in before.runtime_bindings[kind]:
			check(registry.id_for_runtime(kind, id) == registry.for_runtime(kind, id).id, "运行时身份与原查询一致：%s/%s" % [kind, id])
	var detached: Array = registry.find_by_name("萝卜", "crop")
	detached[0].placeholder.stages[0].blocks.clear()
	check(not registry.find_by_name("萝卜", "crop")[0].placeholder.stages[0].blocks.is_empty(), "名字查询仍返回深副本")
	var missing := "res://assets/not_yet_delivered.png"
	check(registry._texture_for(missing) == null and registry._texture_cache.has(missing), "缺图结果同样缓存")
	var old_revision: int = registry.revision
	check(not registry.load_data({}).ok and registry.revision == old_revision, "失败重载不改变登记版本")
	check(registry.load_data(before).ok and registry.revision == old_revision + 1 and registry._texture_cache.is_empty(), "成功重载重建索引并清除缺图缓存")
	check(registry.find_by_name("石头").size() == 2, "重载后跨类别同名仍保留")

func _art_data() -> Dictionary:
	return {"schema_version": 1, "purpose": "art_variants_presentation_only", "pixels_per_unit": 4,
		"objects": {TURNIP: {"variants": [
			{"id": "default", "usage": "map", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [43, 63], "version": 1},
			{"id": "winter", "usage": "map", "stage": "harvest", "season": "winter", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [43, 63], "version": 1},
			{"id": "walk", "usage": "map", "action": "walk", "direction": "down", "catalog_asset": "boulder", "canvas_px": [43, 64], "anchor_px": [21, 63], "version": 1, "animation": {"frames": 2, "fps": 4, "loop": true}}
		]}}}

func test_visual_cache() -> void:
	var art = Art.new()
	check(art.load_default().ok and art.load_data(_art_data()).ok, "变体缓存夹具加载")
	var queries: Array = [
		{}, {"usage": "icon"}, {"usage": "codex"}, {"stage": "harvest", "season": "winter"},
		{"stage": "harvestable", "season": "winter"}, {"stage": "harvest", "season": "spring"},
		{"action": "walk", "direction": "down"}, {"action": "walk", "direction": "left"}, {"stage": "withered"}
	]
	for id in [TURNIP, "content:missing", "scenery:missing"]:
		for query in queries:
			var cached: Dictionary = art.visual_cached(id, query)
			check(cached == art._resolve_visual(id, query), "缓存与原解析同值：%s/%s" % [id, str(query)])
			check(is_same(cached, art.visual_cached(id, query)), "相同组合复用记录")
	var winter: Dictionary = art.visual_cached(TURNIP, {"stage": "harvest", "season": "winter"})
	check(winter.variant.id == "winter", "季节与阶段键选择冬季成熟图")
	var walking: Dictionary = art.visual_cached(TURNIP, {"action": "walk", "direction": "down"})
	check(Art.frame_rect(walking, 0.0) != Art.frame_rect(walking, 0.3), "缓存身份不会冻结动画帧")
	var detached: Dictionary = art.visual(TURNIP)
	detached.variant.version = 999
	detached.placeholder.stages[0].blocks.clear()
	check(art.visual_cached(TURNIP).variant.version == 1 and not art.visual_cached(TURNIP).placeholder.stages[0].blocks.is_empty(), "普通变体接口继续返回完整防御副本")
	var before: int = art.revision
	check(not art.load_data({}).ok and art.revision == before and is_same(winter, art.visual_cached(TURNIP, {"stage": "harvest", "season": "winter"})), "失败重载保留可用显示缓存")
	var changed := _art_data()
	changed.objects[TURNIP].variants[0].version = 2
	check(art.load_data(changed).ok and art.revision == before + 1 and art.visual_cached(TURNIP).variant.version == 2, "成功重载立刻替换显示记录")
	var base: Dictionary = art.registry.snapshot()
	for entry in base.entries:
		if entry.id == TURNIP: entry.placeholder.color = "#010203"
	check(art.registry.load_data(base).ok and art.visual_cached(TURNIP).placeholder.color == "#010203", "基础登记重载也使变体缓存失效")
	var replacement = Registry.new()
	while replacement.revision < art.registry.revision:
		if not replacement.load_default().ok:
			check(false, "替换登记实例加载")
			return
	art.registry = replacement
	check(art.visual_cached(TURNIP).placeholder.color != "#010203", "更换同版本登记实例也不会复用旧缓存")

func make_map() -> Node2D:
	var map = MapRoot.new()
	var soil = Ground.new()
	soil.name = MapRoot.TILLED
	soil.table = "tilled"
	soil.size = Vector2i(5, 5)
	var soil_data := TileMapLayer.new()
	soil_data.tile_set = load("res://tools/art/map_format/tilesets/tilled_data.tres")
	soil.add_child(soil_data)
	map.add_child(soil)
	var cliff = Cliff.new()
	cliff.name = MapRoot.CLIFF
	var cliff_data := TileMapLayer.new()
	cliff_data.tile_set = load("res://tools/art/map_format/tilesets/cliff_data.tres")
	cliff.add_child(cliff_data)
	map.add_child(cliff)
	root.add_child(map)
	return map

func paint_map(map: Node2D) -> void:
	var soil: TileMapLayer = map.get_node(MapRoot.TILLED).data_layer()
	soil.set_cell(Vector2i(1, 1), 0, Defs.atlas_coords(0))
	soil.set_cell(Vector2i(2, 1), 0, Defs.atlas_coords(1))
	var cliff: TileMapLayer = map.get_node(MapRoot.CLIFF).data_layer()
	for y in range(1, 4):
		for x in range(1, 4): cliff.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)

func test_map_dirty() -> void:
	var actual := make_map()
	var reference := make_map()
	var soil = actual.get_node(MapRoot.TILLED)
	var cliff = actual.get_node(MapRoot.CLIFF)
	check(not soil.is_processing() and not cliff.is_processing(), "游戏地图不轮询地面数据")
	actual.visible = false
	actual.process_mode = Node.PROCESS_MODE_DISABLED
	paint_map(actual)
	actual.mark_visual_dirty([MapRoot.TILLED, MapRoot.CLIFF])
	await process_frame
	check(soil._visual_dirty and cliff._visual_dirty and soil._layers.till.get_used_cells().is_empty(), "隐藏地图积累脏数据，不后台重建")
	paint_map(reference)
	reference.get_node(MapRoot.TILLED).rebuild()
	reference.get_node(MapRoot.CLIFF).rebuild()
	actual.visible = true
	actual.process_mode = Node.PROCESS_MODE_INHERIT
	actual.flush_visual_changes()
	check(soil._layers.till.tile_map_data == reference.get_node(MapRoot.TILLED)._layers.till.tile_map_data, "恢复后干湿耕地显示与完整重建一致")
	check(cliff._layer.tile_map_data == reference.get_node(MapRoot.CLIFF)._layer.tile_map_data and cliff.blocked_cells() == reference.get_node(MapRoot.CLIFF).blocked_cells(), "恢复后高台显示和碰撞结果一致")
	soil.data_layer().erase_cell(Vector2i(1, 1))
	actual.mark_visual_dirty([MapRoot.TILLED])
	await process_frame
	check(not soil._visual_dirty and soil._last_data == soil.data_layer().tile_map_data, "显示中的地图修改在下一帧刷新")
	actual.free()
	reference.free()

func test_ellipse_geometry() -> void:
	var canvas = Canvas.new()
	var vertices: PackedVector2Array = Canvas._ellipse_vertices()
	check(vertices.size() == 32, "缓存保持原椭圆的 32 个顶点")
	for parent in [Transform2D.IDENTITY, Transform2D(0.7, Vector2(-1.5, 0.75), 0.0, Vector2(30, 50))]:
		canvas._drawing_transform = parent
		for radius in [Vector2.ZERO, Vector2(12, 8), Vector2(2.2, 1.65)]:
			var center := Vector2(-7, 3)
			var actual: Transform2D = canvas._ellipse_transform(center, radius)
			for i in 32:
				var before: Vector2 = parent * (center + Vector2(cos(TAU * i / 32.0) * radius.x, sin(TAU * i / 32.0) * radius.y))
				check((actual * vertices[i]).distance_to(before) < 0.0001, "椭圆顶点保持父旋转、镜像、缩放和退化状态")
	canvas.free()

func run() -> void:
	test_registry_index()
	test_visual_cache()
	test_ellipse_geometry()
	await test_map_dirty()
	print("表现缓存：%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
