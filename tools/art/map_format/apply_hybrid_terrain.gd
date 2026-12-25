extends SceneTree
## 给任意户外地图场景一键启用/更新混合地形系统（混合地面 + 混合水岸 + 1:1 混合土石崖，2026-11-30）。
## - 自动在“地面”下挂“混合地面”（map_hybrid_ground.gd）与“混合水岸”（map_hybrid_banks.gd），
##   移除旧版“交界块”（map_ground_overlay.gd），并烘焙 splatmap / lightmap 缓存。
## - 若“高台”原本使用 map_earth_cliff.gd（或涂了高台数据且要求换崖），自动切换为 map_hybrid_cliff.gd，
##   保证 blocked_cells()、fingerprint() 与玩法格子 100% 不变。
##
## 用法：
##   Godot --headless --path . --script res://tools/art/map_format/apply_hybrid_terrain.gd -- \
##     res://tools/art/map_grid/scenes/shop_street.tscn \
##     res://tools/art/farm_formal/farm_formal_graybox.tscn \
##     res://tools/art/map_grid/scenes/sea_slope.tscn

const HybridGround := preload("res://tools/art/map_format/map_hybrid_ground.gd")
const HybridBanks := preload("res://tools/art/map_format/map_hybrid_banks.gd")
const HybridCliff := preload("res://tools/art/map_format/map_hybrid_cliff.gd")
const EarthCliff := preload("res://tools/art/map_format/map_earth_cliff.gd")

const DEFAULT_TARGETS := [
	"res://tools/art/map_grid/scenes/shop_street.tscn",
	"res://tools/art/farm_formal/farm_formal_graybox.tscn",
	"res://tools/art/map_grid/scenes/sea_slope.tscn",
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var targets: Array[String] = []
	for a in args:
		if a.ends_with(".tscn"):
			targets.append(a)
	if targets.is_empty():
		for p in DEFAULT_TARGETS:
			targets.append(p)
	var ok := true
	for path in targets:
		if not _apply_to_scene(path):
			ok = false
	quit(0 if ok else 1)


func _apply_to_scene(path: String) -> bool:
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("无法加载地图场景：" + path)
		return false
	var map_root := packed.instantiate()
	if map_root == null:
		push_error("无法实例化地图场景：" + path)
		return false

	# 记录改造前的逻辑指纹、挡路表与可耕表，改造后逐字核对 100% 不变
	var fp_before: String = map_root.fingerprint()
	var blocked_before: PackedByteArray = map_root.blocked_grid()
	var till_before: PackedByteArray = map_root.till_grid()

	var ground := map_root.get_node_or_null("地面")
	if ground == null:
		push_error("场景缺少“地面”节点：" + path)
		map_root.free()
		return false

	# 1. 移除旧版交界块（map_ground_overlay.gd），避免盖在混合地面上
	var old_overlay := ground.get_node_or_null("交界块")
	if old_overlay != null:
		ground.remove_child(old_overlay)
		old_overlay.free()

	# 2. 创建或更新“混合地面”（放在“地面数据”之前/最前面，保证海面层与水岸层画在它上面）
	var hg := ground.get_node_or_null("混合地面")
	if hg == null:
		hg = Node2D.new()
		hg.name = "混合地面"
		hg.set_script(HybridGround)
		ground.add_child(hg)
		hg.owner = map_root
	else:
		hg.set_script(HybridGround)
		hg.owner = map_root
	# 保留特殊地貌泥路贴图（如海岸沙滩 ground_sand、温泉火山碎石 ground_volcanic_gravel）
	var g_dirt: Texture2D = ground.get("dirt_tex")
	if g_dirt != null and (g_dirt.resource_path.ends_with("ground_sand.png") or g_dirt.resource_path.ends_with("ground_volcanic_gravel.png")):
		hg.dirt_tex = g_dirt
	ground.move_child(hg, 0)

	# 3. 创建或更新“混合水岸”（放在“混合地面”之后）
	var hb := ground.get_node_or_null("混合水岸")
	if hb == null:
		hb = Node2D.new()
		hb.name = "混合水岸"
		hb.set_script(HybridBanks)
		ground.add_child(hb)
		hb.owner = map_root
	else:
		hb.set_script(HybridBanks)
		hb.owner = map_root
	if String(map_root.map_id) == "reed_boardwalk":
		hb.bank_density = 0.25
	ground.move_child(hb, 1)

	# 4. 如果“高台”原本用 map_earth_cliff.gd（土崖）或已经是 map_hybrid_cliff.gd，切换/重建为 1:1 混合土石崖
	var cliff := map_root.get_node_or_null("高台")
	var cliff_upgraded := false
	if cliff != null and (cliff.get_script() == EarthCliff or cliff.get_script() == HybridCliff):
		var c_data: TileMapLayer = cliff.data_layer()
		var keep_name := cliff.name
		cliff.set_script(HybridCliff)
		cliff.name = keep_name
		cliff.owner = map_root
		if c_data != null:
			c_data.owner = map_root
		cliff.rebuild()
		cliff_upgraded = true

	# 5. 烘焙混合地面与混合水岸缓存
	hg.rebuild()
	hb.rebuild()

	# 6. 严格自检：指纹、挡路表、可耕表必须 100% 逐字节一致！
	var fp_after: String = map_root.fingerprint()
	var blocked_after: PackedByteArray = map_root.blocked_grid()
	var till_after: PackedByteArray = map_root.till_grid()
	if fp_before != fp_after or blocked_before != blocked_after or till_before != till_after:
		push_error("逻辑校验失败（不应发生！）：%s fp_same=%s blocked_same=%s till_same=%s" % [
			path, str(fp_before == fp_after), str(blocked_before == blocked_after), str(till_before == till_after)
		])
		map_root.free()
		return false

	# 7. 打包保存场景（内部显示节点不会写入场景文件，只有数据与轻量烘焙缓存会保存）
	var out_scene := PackedScene.new()
	var err := out_scene.pack(map_root)
	if err != OK:
		push_error("打包场景失败 %s: %d" % [path, err])
		map_root.free()
		return false
	err = ResourceSaver.save(out_scene, path)
	if err != OK:
		push_error("保存场景失败 %s: %d" % [path, err])
		map_root.free()
		return false

	print("HYBRID_OK %s | map_id=%s | cliff=%s | splat=%dB | lm=%dB | fp=%s (unchanged)" % [
		path, map_root.map_id, "hybrid" if cliff_upgraded else "kept",
		hg.baked_splat.size(), hg.baked_lightmap.size(), fp_after.substr(0, 12)
	])
	map_root.free()
	return true
