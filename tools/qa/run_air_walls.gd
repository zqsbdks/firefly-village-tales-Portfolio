extends SceneTree
## 空气墙检查的运行脚本：Godot --headless --path . -s res://tools/qa/run_air_walls.gd -- [地图 ...] [--out=<目录>] [--all]
## 不给地图就查 22 张户外图。每张图写一份 <目录>/<图>.json（空气墙格、来源、布局格、遮盖比例），终端打一张按来源分类的汇总。
const AirWalls := preload("res://tools/qa/air_walls.gd")


func _initialize() -> void:
	var maps := []
	var out_dir := "res://.test_runs/air_walls"
	var all := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		elif a == "--all": all = true
		else: maps.append(a)
	if maps.is_empty(): maps = AirWalls.OUTDOOR
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var total := 0
	for id in maps:
		var t0 := Time.get_ticks_msec()
		var r := AirWalls.scan(id, all)
		var by := {}
		var shown := 0
		for e in r.cells:
			if all and (e.evident or not e.reach or e.cover >= AirWalls.EMPTY_BELOW): continue
			shown += 1
			var k := "%s｜布局：%s%s" % [e.source, e.layout, "｜贴地层有图" if e.decal >= 0.5 else ""]
			by[k] = by.get(k, 0) + 1
		total += shown
		print("%s：挡路 %d 格，空气墙 %d 格（%d ms）" % [id, r.blocked, shown, Time.get_ticks_msec() - t0])
		var keys := by.keys()
		keys.sort_custom(func(a, b): return by[a] > by[b])
		for k in keys: print("    %4d  %s" % [by[k], k])
		var rows: Array = r.cells.map(func(e): return {"x": e.cell.x, "y": e.cell.y, "source": e.source, "detail": e.detail, "layout": e.layout, "cover": e.cover, "decal": e.decal, "evident": e.evident, "reach": e.reach})
		var f := FileAccess.open(out_dir.path_join(id + ".json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"map": id, "blocked": r.blocked, "cells": rows}, " "))
		f.close()
	print("合计空气墙 %d 格" % total)
	quit()
