extends SceneTree
## 房子的默认挡路去掉图上透明的格（2026-11-15 空气墙）：背景规则表里房子按占地长方形挡（rect，屋顶两成放开），
## 房子图比布局的占地窄、矮的地方（屋后、二楼两侧、塔身两边）画面上是草地却挡路。按 22 张户外图上实际的摆法，
## 逐格算这栋房子自己的图盖住几成（tools/qa/air_walls.gd 同一套取样），不到一成的格从默认挡路里去掉，改成逐格列出（cells）。
## 同一种房子摆了几处的，几处都透明才去掉。只输出 JSON（种类 → 留下的格，相对脚下那格），由 apply_house_cells.py 写回表里。
## Godot_console --headless --path . -s res://tools/qa/walls_hitch/fit_house_cells.gd -- out=<json>
const AirWalls := preload("res://tools/qa/air_walls.gd")
const MapRules := preload("res://runtime/map_rules.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")


func _initialize() -> void:
	var out_path := "res://.test_runs/house_cells.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_path = a.substr(4)
	var keep := {}   # 种类 → {相对格: true}（任一处画面上有东西就留）
	var all := {}    # 种类 → 原来按规则挡的相对格
	for id in AirWalls.OUTDOOR:
		var root: Node = load(TileMaps.MAPS[id].scene).instantiate()
		for o in root.get_node("摆设").get_children():
			if not o is Sprite2D or o.texture == null or not String(o.name).begins_with("美术_房子"): continue
			var kind := MapRules.kind_for(o.texture.resource_path, String(o.name))
			if kind == "" or not str(MapRules.rule(kind).rule) in ["rect", "cells"]: continue
			var fc := Vector2i(floori(o.position.x / 16.0), floori((o.position.y - 1.0) / 16.0))
			var b := {}
			AirWalls.add_sprite(b, o, root)
			if not keep.has(kind): keep[kind] = {}
			if not all.has(kind): all[kind] = {}
			for c in MapRules.cells(kind, o.position, o.scale, o.flip_h, Vector2(o.texture.get_width(), o.texture.get_height())):
				all[kind][c - fc] = true
				if AirWalls.cover_of(c, b) >= AirWalls.EMPTY_BELOW: keep[kind][c - fc] = true
		root.free()
	var res := {}
	for kind in all:
		var dropped: int = all[kind].size() - keep[kind].size()
		if dropped == 0: continue
		var list: Array = keep[kind].keys()
		list.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
		res[kind] = list.map(func(c): return [c.x, c.y])
		print("%s：%d 格里去掉 %d 格" % [kind, all[kind].size(), dropped])
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(res))
	f.close()
	quit()
