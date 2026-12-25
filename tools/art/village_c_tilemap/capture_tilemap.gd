extends SceneTree
## 商店街 C 图块版：检查 + 截图。要窗口：
## Godot_console --path . --resolution 1920x1080 --script res://tools/art/village_c_tilemap/capture_tilemap.gd [-- --no-shots]
## 1. 检查（输出以 CHECK 开头）：门口和出口都走得到；举例列几格的全部属性；
##    改数据层一格（编辑器里画也是这样）显示层跟着变；补丁叠上、取下；换季；玩家改动存档再读回；地图指纹。
##    （原来还和转换用的布局源 source/village_c_grid.gd 逐格比挡路表、地面类型；布局源读的原图 11-13 删了、早已搭不起来，
##    2026-11-15 连转换器一起删了，这项去掉。村中心 C 以 village_c_map.tscn 为准。）
## 2. 截图到 reports/village_c_tilemap_20261105/：<名>_1080.png；debug_<名>.png 查看模式；patch_plaza.png 补丁叠上后；overview.png 全图；
##    icons_*.png 编辑器里画数据层用的图块。

const OUT := "res://reports/village_c_tilemap_20261105/"
const SCENE := "res://tools/art/village_c_tilemap/play_village_c_tilemap.tscn"
const PATCH := "res://tools/art/village_c_tilemap/patches/festival.tscn"
const SPRING := "res://assets/map_village_c/spring/"
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const SPOTS := [["plaza", Vector2(50, 45)], ["hall_front", Vector2(50, 38)], ["stairs", Vector2(46, 48)],
	["behind_hall", Vector2(50, 31)], ["upper_homes", Vector2(40, 17)], ["upper_stairs", Vector2(22, 28)],
	["lower_road", Vector2(30, 67)], ["school", Vector2(58, 68)], ["chimney", Vector2(60, 35)], ["park", Vector2(92, 42)],
	["river", Vector2(33, 80)], ["east_road", Vector2(88, 46)]]

var fails := 0


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func _ok(cond: bool, what: String) -> void:
	print("CHECK ", "通过 " if cond else "不通过 ", what)
	if not cond:
		fails += 1


func _new_game(path: String) -> Node:
	var game = load(path).instantiate()
	game.input_enabled = false
	root.add_child(game)
	return game


func _goto(game, cell: Vector2) -> void:
	game.player.position = (cell + Vector2(0.5, 0.9)) * 16.0
	game._walk_last = game.player.position
	game.camera.reset_smoothing()
	for i in 20:
		game.update_occlusion(1.0 / 30.0)
		await process_frame
	await _frames(2)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1920, 1080)
	var t0 := Time.get_ticks_msec()
	var game = _new_game(SCENE)
	await _frames(3)
	print("CHECK 打开地图用了 %d 毫秒" % (Time.get_ticks_msec() - t0))
	var map: Node2D = game.map
	_check_reach(game)
	_examples(game)
	await _check_paint(map)
	await _check_patch(game)
	_check_season(map)
	await _check_changes(game)
	_check_fingerprint(map)
	await _check_edit_keys(game)
	_check_no_stacking(game)
	_icons()
	if not OS.get_cmdline_user_args().has("--no-shots"):
		await _shots(game)
	print("CHECK 不通过 %d 项" % fails)
	quit()


# ---------- 检查 ----------

func _check_reach(game) -> void:
	var W: int = game.W
	var H: int = game.H
	var start := Vector2i(int(game.data.start[0]), int(game.data.start[1]))
	var seen := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if n.x >= 0 and n.y >= 0 and n.x < W and n.y < H and not seen.has(n) and game.blocked[n.y * W + n.x] == 0:
				seen[n] = true
				queue.append(n)
	var bad := []
	for b in game.data.buildings:
		if not seen.has(Vector2i(int(b.x) + int(b.w) / 2, int(b.y) + int(b.h))):
			bad.append(String(b.name))
	for e in game.data.exits:
		if not seen.has(Vector2i(int(e.x), int(e.y))):
			bad.append("出口 " + String(e.name))
	_ok(bad.is_empty(), "从终点站能走到 %d 格，门口和出口都走得到（走不到：%s）" % [seen.size(), bad])


func _first(map: Node2D, test: Callable) -> Vector2i:
	for y in map.size.y:
		for x in map.size.x:
			if test.call(Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _examples(game) -> void:
	var map: Node2D = game.map
	var cells := {"广场": Vector2i(50, 45), "河": Vector2i(30, 82), "村务所的门": Vector2i(50, 36), "林子": Vector2i(3, 3),
		"出口": Vector2i(0, 67),
		"桥": _first(map, func(c): return String(game.data.rows[c.y])[c.x] == "b"),
		"菜园": _first(map, func(c): return map.cell_info(c)["能耕"]),
		"池塘": _first(map, func(c): return map.cell_info(c)["水域"] == "池塘"),
		"标记": map.markers("forage")[0] if not map.markers("forage").is_empty() else Vector2i(-1, -1)}
	for k in cells:
		print("CHECK 例：%s\n%s" % [k, game.info_text(cells[k])])
	var counts := {}
	for e in Defs.MARKERS:
		counts[e.name] = map.markers(e.id).size()
	print("CHECK 标记数：", counts)
	print("CHECK 点位 %d 个、触发点 %d 个、能互动的物件 %d 件" % [map.get_node("点位").get_child_count(), map.get_node("触发点").get_child_count(),
		map.objects().filter(func(o): return o.item_id != "").size()])
	_ok(map.cell_info(Vector2i(30, 82))["能钓鱼"] and map.cell_info(Vector2i(30, 82))["水域"] == "河", "河里能钓鱼、水域是河")
	_ok(not map.cell_info(Vector2i(3, 3))["能走"] and map.cell_info(Vector2i(3, 3))["区域"] == "林地", "林子挡路、区域是林地")
	_ok(map.cell_info(cells["桥"])["能走"] and map.cell_info(cells["桥"])["脚步声"] == "木", "桥上能走、木头声")
	_ok(not map.cell_info(cells["村务所的门"])["触发"].is_empty(), "村务所门口有进门的触发点")


## 改数据层一格（编辑器里画也是改这一层）：下一帧地面显示层跟着变——这一格四周的 4 块显示图块换上石板形状。
func _check_paint(map: Node2D) -> void:
	var g: Node = map.ground()
	var data: TileMapLayer = g.data_layer()
	var open_grass := func(p: Vector2i) -> bool:
		if p.x <= 60 or p.y <= 20:
			return false
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if g.type_at(p + Vector2i(dx, dy)).get("id", "") != "grass":
					return false
		return true
	var c := _first(map, open_grass)
	var stone: TileMapLayer = g._layers.stone
	var before := stone.get_used_cells().size()
	var coords := data.get_cell_atlas_coords(c)
	data.set_cell(c, 0, Defs.atlas_coords(Defs.find(Defs.GROUND, "stone")))
	await create_timer(0.5).timeout
	await _frames(2)
	var got := []
	for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var at := stone.get_cell_atlas_coords(c + d)
		got.append(at.y * 4 + at.x if stone.get_cell_source_id(c + d) >= 0 else -1)
	_ok(got == [1, 2, 4, 8] and stone.get_used_cells().size() == before + 4, "改数据层一格（%d,%d 草→石板），石板显示层多了 4 块形状图块 %s" % [c.x, c.y, got])
	data.set_cell(c, 0, coords)
	await create_timer(0.5).timeout
	await _frames(2)
	_ok(stone.get_used_cells().size() == before, "改回草，显示层也还原")


func _check_patch(game) -> void:
	var map: Node2D = game.map
	var patch: Node = load(PATCH).instantiate()
	var world: Node = map.get_node("摆设")
	var n0 := world.get_child_count()
	var b0: int = Array(game.blocked).count(1)
	var pg: TileMapLayer = patch.get_node("地面数据")
	var cells := pg.get_used_cells()
	var pname: String = map.apply_patch(patch)
	await _frames(2)
	var paved := cells.all(func(c): return map.ground().type_at(c).get("id", "") == "stone")
	var hidden: bool = not map.get_node(NodePath(patch.remove[0])).visible
	_ok(paved and world.get_child_count() == n0 + 3 and hidden and Array(game.blocked).count(1) > b0,
		"补丁“%s”叠上：铺了 %d 格石板、加了 3 件摆设、藏起 1 张长椅、挡路多了 %d 格" % [pname, cells.size(), Array(game.blocked).count(1) - b0])
	if not OS.get_cmdline_user_args().has("--no-shots"):
		game.hud.visible = false
		await _goto(game, Vector2(53, 46))
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "patch_plaza.png"))
	map.remove_patch(pname)
	await _frames(2)
	var back := cells.all(func(c): return map.ground().type_at(c).get("id", "") != "stone")
	_ok(back and world.get_child_count() == n0 and map.get_node(NodePath(patch.remove[0])).visible and Array(game.blocked).count(1) == b0, "补丁取下，地图还原")
	patch.free()


## 换季：换成冬天，草地、樟树、房子换上 winter/ 里的同名图（缺冬天图的照用春天的）；再换回春天，全部用回原图。
func _check_season(map: Node2D) -> void:
	var r: Dictionary = map.set_season("winter")
	var g: Node = map.ground()
	_ok(g.grass_tex.resource_path == SPRING.replace("/spring/", "/winter/") + "ground_lawn.png" and r["换了"] >= 20, "换成冬天：有冬天图的换上（%s）" % r)
	var r2: Dictionary = map.set_season("spring")
	_ok(g.grass_tex.resource_path == SPRING + "ground_lawn.png" and r2["缺"] == 0, "换回春天：全部用回原图（%s）" % r2)


## 玩家改动：耕地、铺地砖、放一件东西、砍一棵能互动的树；存成字典，换一张新打开的同一地图放回去，再存一遍应该一样。
func _check_changes(game) -> void:
	var map: Node2D = game.map
	var tilled := _first(map, func(c): return map.cell_info(c)["能耕"])
	_ok(map.till(tilled), "菜园 %s 能耕" % tilled)
	_ok(not map.till(Vector2i(50, 45)), "广场不能耕")
	var floors := []
	var open := _first(map, func(c): return c.x > 64 and c.y > 30 and _grass_run(map, c, 4))
	for k in 3:
		var c := open + Vector2i(k, 0)
		if map.place_floor(c, "floor_stone", true):
			floors.append(c)
	_ok(floors.size() == 3, "铺了 3 格石板地砖 %s" % [floors])
	var crate = map.objects().filter(func(o): return o.texture.resource_path.get_file().begins_with("crates"))
	var spot := open + Vector2i(1, 2)
	var placed: Node2D = map.place_object(spot, "test_crate", crate[0].texture, -crate[0].offset, true)
	var tree = map.objects().filter(func(o): return o.item_id == "wild_tree")[0]
	var tree_cell: Vector2i = tree.foot_cell()
	var shrub = map.objects().filter(func(o): return o.item_id == "" and not o.block_cells().is_empty())[0]
	_ok(map.remove_object(String(tree.name)) and not map.remove_object(String(shrub.name)), "能互动的树能砍掉，装饰灌木拿不走")
	await _frames(1)
	_ok(game.blocked[spot.y * map.size.x + spot.x] == 1 and game.blocked[tree_cell.y * map.size.x + tree_cell.x] == 0, "放下的东西挡路，砍掉的树不再挡路")
	var d1: Dictionary = map.export_changes()
	print("CHECK 玩家改动存档：", JSON.stringify(d1).left(300))
	var fresh: Node2D = load("res://tools/art/village_c_tilemap/village_c_map.tscn").instantiate()
	root.add_child(fresh)
	await _frames(2)
	_ok(fresh.apply_changes(d1) == "", "新打开的同一地图读回改动")
	await _frames(1)
	var d2: Dictionary = fresh.export_changes()
	_ok(JSON.stringify(d1) == JSON.stringify(d2), "读回后再存一遍，内容相同")
	var bad := d1.duplicate()
	bad.fingerprint = "旧的"
	_ok(fresh.apply_changes(bad) != "", "指纹对不上时不读（%s）" % fresh.apply_changes(bad))
	fresh.queue_free()
	# 还原，免得影响后面的截图
	map.untill(tilled)
	for c in floors:
		map.remove_floor(c)
	map.remove_object(String(placed.name))
	tree.visible = true
	map._removed.clear()
	map.map_changed.emit()
	await _frames(2)


func _check_fingerprint(map: Node2D) -> void:
	var fp0: String = map.fingerprint()
	map.allow_place = true
	var fp1: String = map.fingerprint()
	var data: TileMapLayer = map.ground().data_layer()
	var c := Vector2i(70, 22)
	var coords := data.get_cell_atlas_coords(c)
	data.set_cell(c, 0, Defs.atlas_coords(Defs.find(Defs.GROUND, "pond")))
	var fp2: String = map.fingerprint()
	data.set_cell(c, 0, coords)
	map.allow_place = false
	_ok(fp0 != fp1 and fp1 != fp2 and map.fingerprint() == fp0, "地图指纹：存档相关的格一变就变，改回就复原（%s…）" % fp0.left(12))


## 试玩里的改地面按键（1 锄地、2 铺石板、3 铺碎石、4 恢复）：找一排 7 格能走的草地，主角从左往右边走边朝右改，
## 两格石板、两格碎石、两格锄地，截一张，再全部恢复。
func _check_edit_keys(game) -> void:
	var map: Node2D = game.map
	var start := _first(map, func(c): return c.x > 60 and c.y > 30 and _grass_run(map, c, 7))
	var kinds := [2, 2, 3, 3, 1, 1]
	var results := []
	game._walk_row = 3
	for k in 6:
		game.player.position = (Vector2(start + Vector2i(k, 0)) + Vector2(0.5, 0.9)) * 16.0
		results.append(game.edit_ground(kinds[k]))
	var cells := []
	for k in 6:
		cells.append(start + Vector2i(k + 1, 0))
	var got := cells.map(func(c): return map.cell_info(c)["地砖"] if map.cell_info(c)["地砖"] != "" else ("已耕" if map.cell_info(c)["已耕"] else ""))
	_ok(results.all(func(r): return r) and got == ["石板地砖", "石板地砖", "碎石路", "碎石路", "已耕", "已耕"], "改地面按键：在 %s 起一排铺石板、铺碎石、锄地都改成了 %s" % [start, got])
	game._walk_row = 1
	game.player.position = Vector2(50.5, 37.9) * 16.0
	_ok(not game.edit_ground(2), "面前是墙（村务所）时改不了")
	if not OS.get_cmdline_user_args().has("--no-shots"):
		game.hud.visible = false
		game._walk_row = 3
		await _goto(game, Vector2(start + Vector2i(0, 1)))
		await create_timer(0.3).timeout
		await _frames(2)
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "edit_demo.png"))
	for c in cells:
		map.remove_floor(c)
		map.untill(c)
	await _frames(2)
	_ok(cells.all(func(c): return map.cell_info(c)["地砖"] == "" and not map.cell_info(c)["已耕"]), "按 4 恢复原样")



## 一格只能有一种铺面（用户 2026-11-05：地砖上能再铺地砖不对，星露谷木头小径上不能再铺鹅卵石小径）。
func _check_no_stacking(game) -> void:
	var map: Node2D = game.map
	var c := _first(map, func(p): return p.x > 60 and p.y > 30 and _grass_run(map, p, 2))
	_ok(map.place_floor(c, "floor_stone", true), "草地 %s 上能铺石板地砖" % c)
	_ok(not map.place_floor(c, "floor_gravel", true) and not map.place_floor(c, "floor_stone", true), "地砖上不能再铺地砖")
	_ok(not map.till(c, true), "地砖上不能锄地")
	map.remove_floor(c)
	_ok(map.till(c, true) and not map.place_floor(c, "floor_stone", true) and not map.till(c, true), "锄过的地上不能铺路、不能再锄")
	map.untill(c)
	_ok(map.place_floor(c, "floor_gravel", true), "恢复以后又能铺")
	# 东西和铺面是两层：地砖上、耕过的地上都能放东西（星露谷：小径上能放箱子），同一格不能放两件。
	var crate = map.objects().filter(func(o): return o.texture.resource_path.get_file().begins_with("crates"))[0]
	var box: Node2D = map.place_object(c, "crate", crate.texture, -crate.offset, true)
	_ok(box != null and map.place_object(c, "crate", crate.texture, -crate.offset, true) == null, "碎石路上能放木箱，同一格不能再放第二件")
	map.remove_object(String(box.name))
	map.remove_floor(c)
	_ok(map.till(c, true) and map.place_object(c, "crate", crate.texture, -crate.offset, true) != null, "锄过的地上也能放东西")
	_ok(map.water_soil(c) and map.cell_info(c)["已浇水"], "耕地浇水变湿")
	map.dry_all_soil()
	_ok(map.cell_info(c)["已耕"] and not map.cell_info(c)["已浇水"], "过一天湿耕地变回干的")
	map.remove_object("放置_%d_%d" % [c.x, c.y])
	map.untill(c)
	var water := _first(map, func(p): return map.cell_info(p)["水域"] == "河" and not map.cell_info(p)["能走"])
	var bridge := _first(map, func(p): return map.cell_info(p)["水域"] == "河" and map.cell_info(p)["能走"])
	_ok(map.place_object(water, "crate", crate.texture, -crate.offset, true) == null and map.place_object(bridge, "crate", crate.texture, -crate.offset, true) == null,
		"水面 %s、桥上 %s 都不能放东西" % [water, bridge])
	var plaza := Vector2i(50, 45)
	_ok(not map.place_floor(plaza, "floor_gravel", true) and not map.till(plaza, true) and not map.cell_info(plaza)["能铺路"], "广场石板地上不能铺路、不能锄地")
	_ok(not map.place_floor(Vector2i(30, 82), "floor_stone", true), "水面上不能铺路")


func _grass_run(map: Node2D, c: Vector2i, n: int) -> bool:
	for k in n:
		var i: Dictionary = map.cell_info(c + Vector2i(k, 0))
		if i["地面"] != "草" or not i["能走"] or i["区域"] != "草地" or map.get_node("屋顶").get_cell_source_id(c + Vector2i(k, 0)) >= 0:
			return false
	return true

func _icons() -> void:
	for n in ["ground_data", "overrides", "areas", "markers", "rooms", "floor_data"]:
		var t: Texture2D = load(Defs.TILESETS + n + "_icons.res")
		t.get_image().save_png(ProjectSettings.globalize_path(OUT + "icons_" + n + ".png"))


# ---------- 截图 ----------

func _shots(game) -> void:
	game.hud.visible = false
	for s in SPOTS:
		await _goto(game, s[1])
		var shot := root.get_texture().get_image()
		shot.save_png(ProjectSettings.globalize_path(OUT + s[0] + "_1080.png"))
	# 查看模式：属性、区域、标记、点位、触发点、挡路红格，左上角是脚下这一格的属性
	game.set_debug(true)
	game.hud.visible = false
	for s in [["plaza", Vector2(50, 45)], ["river", Vector2(33, 80)], ["upper_homes", Vector2(40, 17)]]:
		await _goto(game, s[1])
		game._info.text = game.info_text(Vector2i(s[1]))
		await _frames(2)
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "debug_" + s[0] + ".png"))
	game.set_debug(false)
	# 全图：镜头拉到每世界单位 2 像素，按 1920×1080 一块块截，拼成整张，再缩一半。
	game.player.visible = false
	var map_px := Vector2i(1760 * 2, 1376 * 2)
	var full := Image.create(map_px.x, map_px.y, false, Image.FORMAT_RGBA8)
	game.camera.zoom = Vector2(2, 2)
	game.camera.position_smoothing_enabled = false
	game.camera.limit_right = 100000
	game.camera.limit_bottom = 100000
	game.camera.top_level = true
	for ty in range(0, map_px.y, 1080):
		for tx in range(0, map_px.x, 1920):
			game.camera.global_position = (Vector2(tx, ty) + Vector2(960, 540)) / 2.0
			game.camera.force_update_scroll()
			await _frames(3)
			var shot := root.get_texture().get_image()
			full.blit_rect(shot, Rect2i(0, 0, mini(1920, map_px.x - tx), mini(1080, map_px.y - ty)), Vector2i(tx, ty))
	full.resize(map_px.x / 2, map_px.y / 2, Image.INTERPOLATE_LANCZOS)
	full.save_png(ProjectSettings.globalize_path(OUT + "overview.png"))
	print("CHECK 截图完成")
