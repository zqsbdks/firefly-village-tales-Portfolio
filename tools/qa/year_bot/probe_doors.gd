extends SceneTree
## 每张图块地图：从每个出口的“人要走到的位置”做连通，看各出口是不是落在同一片能走的地里（2026-11-11 第三轮试玩查“走不到野村家”用）。
## 用法：godot --headless --path . --script res://tools/qa/year_bot/probe_doors.gd
## 倒木、落石、断桥三个关卡本来就挡着，会列出来；其余“断开”都是门口被围死。
const TileMaps = preload("res://runtime/tile_maps.gd")
const Routes = preload("res://runtime/villager_routes.gd")
func comp(f: Dictionary, start: Vector2i) -> Dictionary:
	var w: int = f.size.x; var h: int = f.size.y
	var seen := {}
	if start.x < 0 or start.y < 0 or start.x >= w or start.y >= h or f.blocked[start.y * w + start.x] != 0: return seen
	var q := [start]; seen[start] = true
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h or seen.has(n) or f.blocked[n.y * w + n.x] != 0: continue
			seen[n] = true; q.append(n)
	return seen
func _initialize():
	var bad := 0
	for area in TileMaps.MAPS.keys():
		var f: Dictionary = TileMaps.facts(area)
		var ps: Array = Routes.portals(area)
		if ps.size() == 0: continue
		var sizes := []
		var comps := []
		for p in ps:
			var c := comp(f, Vector2i((p.at / 16.0).floor()))
			comps.append(c); sizes.append(c.size())
		var biggest := 0
		for i in sizes.size(): if sizes[i] > sizes[biggest]: biggest = i
		for i in ps.size():
			var cell := Vector2i((ps[i].at / 16.0).floor())
			if not comps[biggest].has(cell):
				bad += 1
				print("断开 ", area, " → ", ps[i].to, " 门口格", cell, " 所在连通块 ", sizes[i], " 格（最大块 ", sizes[biggest], " 格）")
	print("共 ", bad, " 处")
	quit(0)
