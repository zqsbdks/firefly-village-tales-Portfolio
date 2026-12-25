extends SceneTree
## 整图渲染（2026-11-15 全面检查·地图）：每张图块版地图（户外、室内、楼层，共 87 张）整张画进视口（每格 16 像素），
## 给 analyze_render.py 查空气墙、紫块、灰盒色块露出来、换季没换。每张图出：
##   full_<季>.png  四季整图（照游戏里一样，数据层不显示）；
##   art.png        春天只留“东西”（墙身、高台、桥码头、摆设、屋顶、最前），地面、地砖、耕地、阴影、贴地、灰盒、室内墙地都藏起来，透明底；
##   gray.png       只留灰盒（没画美术、还是色块的格），透明底；
##   cells.json     每格：挡不挡、为什么挡（地面、墙身、高台、哪件东西、改写层）、地面能不能走、是不是水、是不是屋里的墙区、在不在镜头范围。
## 用法（要出画面，别加 --headless）：Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000
##   --script res://tools/qa/map_audit/render_maps.gd -- [map=<编号>] [out=<目录>]（默认 .test_runs/qa_maps/render/）
##   zoom=<倍数>：放大几倍渲染（默认 1，一格 16 像素；看室内家具细节用 4，一格 64 像素就是素材原样）

const TileMaps = preload("res://runtime/tile_maps.gd")
const World = preload("res://runtime/clear_world.gd")
const Defs = preload("res://tools/art/map_format/map_defs.gd")
const SEASONS := ["spring", "summer", "autumn", "winter"]
const ART_HIDE := ["地面", "灰盒", "玩家地砖", "耕地", "阴影", "贴地", "室内", "美术_暗边"]

var zoom := 1
var out_dir := "res://.test_runs/qa_maps/render/"
var only := ""
var queue := []
var vp: SubViewport
var map: Node2D
var current := ""
var scene_dir := ""
var steps := []  # 这张图还要拍的：[名字, 季, 模式]
var step: Array = []
var waiting := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		if a.begins_with("map="): only = a.substr(4)
		if a.begins_with("scenes="): scene_dir = a.substr(7)
		if a.begins_with("zoom="): zoom = maxi(1, int(a.substr(5)))
	for id in TileMaps.MAPS:
		if id == "interior_demo": continue
		if only != "" and not id in only.split(","): continue
		queue.append(id)
	vp = SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	_next_map()


func _next_map() -> void:
	if map != null:
		map.queue_free()
		map = null
	if queue.is_empty():
		print("RENDER 完")
		quit(0)
		return
	current = queue.pop_front()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir.path_join(current)))
	# scenes=<目录>：从这个目录读同名场景（2026-11-15 地图修复：渲染改动前的场景做前后对照）
	var path: String = TileMaps.MAPS[current].scene
	if scene_dir != "" and ResourceLoader.exists(scene_dir.path_join(current + ".tscn")): path = scene_dir.path_join(current + ".tscn")
	map = load(path).instantiate()
	vp.size = map.size * 16 * zoom
	vp.canvas_transform = Transform2D().scaled(Vector2(zoom, zoom))
	vp.add_child(map)
	_write_cells()
	steps = []
	for s in SEASONS: steps.append(["full_" + s, s, "full"])
	steps.append(["art", "spring", "art"])
	steps.append(["gray", "spring", "gray"])
	_next_step()


func _next_step() -> void:
	if steps.is_empty():
		print("RENDER ", current)
		_next_map()
		return
	step = steps.pop_front()
	if map.has_method("set_season"): map.set_season("spring" if World.AREAS.get(current, {}).get("seasonless", false) else step[1])  # 同游戏：洞里不换季
	var mode: String = step[2]
	vp.transparent_bg = mode != "full"
	for c in map.get_children():
		if not c is CanvasItem: continue
		var n := String(c.name)
		if n in ["属性", "区域", "房间", "标记", "点位", "触发点"]: continue
		if mode == "full": c.visible = true
		elif mode == "art": c.visible = not n in ART_HIDE
		else: c.visible = n == "灰盒"
	waiting = 6


func _process(_delta: float) -> bool:
	if waiting > 0:
		waiting -= 1
		if waiting == 0:
			var img := vp.get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path(out_dir.path_join(current).path_join(str(step[0]) + ".png")))
			_next_step()
	return false


## 每格的挡路原因（算法同 map_root.gd 的 blocked_grid，分开记）。
func _write_cells() -> void:
	var size: Vector2i = map.size
	var W := size.x
	var f: Dictionary = TileMaps.facts(current)
	var data: TileMapLayer = map.ground().data_layer()
	var types: Array = map.ground().types()
	var ground_walk := []
	var build := {}
	var cliff := {}
	var objs := {}
	var over := {}
	var wall_room := {}
	var bl: TileMapLayer = map.get_node("墙身")
	for c in bl.get_used_cells():
		if map.tile_bool(bl, c, "block"): build[c] = true
	if map.has_node("高台"):
		for c in map.get_node("高台").blocked_cells(): cliff[c] = true
	for o in map.objects():
		for c in map.object_cells(o):
			if not objs.has(c): objs[c] = []
			objs[c].append(String(o.name))
	var wl: TileMapLayer = map.get_node("属性/改写·走路")
	for c in wl.get_used_cells():
		var set_to: Dictionary = Defs.override_def(map.tile_id(wl, c)).get("set", {})
		if set_to.has("walk"): over[c] = bool(set_to.walk)
	var rl: TileMapLayer = map.get_node("房间")
	for c in rl.get_used_cells():
		if map.tile_id(rl, c).begins_with("wall"): wall_room[c] = true
	var rows := []
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			var walk := true
			var gname := ""
			if data.get_cell_source_id(c) >= 0:
				var i := Defs.index_of(data.get_cell_atlas_coords(c))
				if i < types.size():
					walk = types[i].walk
					gname = str(types[i].get("name", ""))
			rows.append({"b": int(f.blocked[y * W + x]), "gw": walk, "g": gname, "w": int(f.water[y * W + x]), "wall": build.has(c), "cliff": cliff.has(c),
				"o": objs.get(c, []), "ov": over.get(c, null), "room": wall_room.has(c), "cam": map.camera_rect.has_point(c)})
	var out := {"map": current, "size": [size.x, size.y], "indoor": map.indoor, "cells": rows}
	var fa := FileAccess.open(ProjectSettings.globalize_path(out_dir.path_join(current).path_join("cells.json")), FileAccess.WRITE)
	fa.store_string(JSON.stringify(out))
