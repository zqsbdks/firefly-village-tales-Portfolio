extends SceneTree
## 整张地图的总览截图（2026-11-11，“地图与世界”会话）：每张户外图块版地图整张画进一个视口存 PNG（每格 16 像素，即原图缩到四分之一），
## 叠上自动检查（world_audit.gd 的 world_audit.json）查出来的问题框：红框是走不到的空地、门、出口，橙框是够不着的互动点、村民站进挡路格。
## 用法（要出画面，别加 --headless）：Godot_console --path . --position -6000,-6000 --script res://tools/qa/world_audit/capture_overview.gd -- [map=<编号>] [season=<季>] [blocked] [out=<目录>]
## blocked：挡路格涂半透明红。默认存进 .test_runs/world_audit_shots/（PNG 很大，挑要的转 JPG 再放进报告目录）。

const TileMaps = preload("res://runtime/tile_maps.gd")
const World = preload("res://runtime/clear_world.gd")

var out_dir := "res://.test_runs/world_audit_shots/"
var only := ""
var season := "spring"
var show_blocked := false
var queue := []
var vp: SubViewport
var waiting := 0
var current := ""
var marks := {}


class Marks extends Node2D:
	var boxes := []  # [Rect2, Color]
	var fills := []  # 挡路格
	func _draw() -> void:
		for r in fills:
			draw_rect(r, Color(1, 0, 0, 0.32))
		for b in boxes:
			draw_rect(b[0], b[1], false, 2.0)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		if a.begins_with("map="): only = a.substr(4)
		if a.begins_with("season="): season = a.substr(7)
		if a == "blocked": show_blocked = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var js := FileAccess.get_file_as_string("res://reports/world_audit_20261111/auto/world_audit.json")
	var data: Variant = JSON.parse_string(js) if js != "" else null
	if data is Dictionary:
		for i in data.issues:
			if i.cell == null or str(i.map) == "": continue
			if not marks.has(i.map): marks[i.map] = []
			marks[i.map].append(i)
	for id in TileMaps.MAPS:
		if World.AREAS.get(id, {}).get("interior", false) or not World.AREAS.has(id): continue
		if only != "" and id != only: continue
		queue.append(id)
	vp = SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)
	_next()


func _next() -> void:
	for c in vp.get_children(): c.queue_free()
	if queue.is_empty():
		quit(0)
		return
	current = queue.pop_front()
	var map: Node2D = load(TileMaps.MAPS[current].scene).instantiate()
	var size: Vector2i = map.size
	vp.size = size * 16
	vp.add_child(map)
	if season != "spring" and map.has_method("set_season"): map.set_season(season)
	var m := Marks.new()
	if show_blocked:
		# 挡路格涂半透明红，看碰撞和画面对不对得上（看不见的墙、画了却能穿过去的东西）
		var f: Dictionary = TileMaps.facts(current)
		for y in size.y:
			for x in size.x:
				if f.blocked[y * size.x + x] != 0: m.fills.append(Rect2(Vector2(x, y) * 16, Vector2(16, 16)))
	for i in marks.get(current, []):
		var col := Color(1, 0.1, 0.1) if i.sev == "严重" else (Color(1, 0.6, 0.1) if i.sev == "中" else Color(1, 1, 0.2, 0.7))
		var cs := str(i.cell)
		var r: Rect2
		if "～" in cs:
			var a := cs.get_slice("～", 0).split(",")
			var b := cs.get_slice("～", 1).split(",")
			r = Rect2(Vector2(int(a[0]), int(a[1])) * 16, Vector2(int(b[0]) - int(a[0]) + 1, int(b[1]) - int(a[1]) + 1) * 16)
		else:
			var a := cs.split(",")
			if a.size() < 2: continue
			r = Rect2(Vector2(int(a[0]), int(a[1])) * 16, Vector2(16, 16))
		m.boxes.append([r.grow(3), col])
	m.z_index = 100
	vp.add_child(m)
	waiting = 8


func _process(_delta: float) -> bool:
	if waiting > 0:
		waiting -= 1
		if waiting == 0:
			var img := vp.get_texture().get_image()
			var path := out_dir.path_join("%s_%s%s.png" % [current, season, "_挡路" if show_blocked else ""])
			img.save_png(path)
			print("saved ", path)
			_next()
	return false
