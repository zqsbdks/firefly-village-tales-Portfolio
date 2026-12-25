extends SceneTree
## 门前的方块土路（2026-11-17 房子重新设计，主管：几乎每栋门前都有一大块方形土路，是旧布局按旧房子占地留下的，看着突兀）。
## 每扇门（布局里名字是“门”的格）往下看 4 行：一行里的那段土路如果整段都在这栋房子的宽度以内（左右各放宽一格），
## 就只留门正前方 3 格，其余改成这张图的草地；伸出房子宽度以外的整段（横穿的主路）不动，所以路网不会断。
## 地面层（地面/地面数据）和布局 JSON 的 rows 一起改；能耕格变了就不存。跑完要重建地图资料缓存。
## Godot_console --headless --path . -s res://tools/qa/walls_hitch/narrow_door_aprons.gd -- 地图1 地图2 ...
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const ROWS_BELOW := 4


func _initialize() -> void:
	for id in OS.get_cmdline_user_args():
		_fix(id)
	quit()


func _fix(id: String) -> void:
	var lpath := "res://tools/art/map_grid/layouts/%s.json" % id
	if not FileAccess.file_exists(lpath):
		print(id, " 没有布局，跳过")
		return
	var lay: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(lpath))
	var rows: Array = lay.rows
	var codes: Dictionary = lay.codes
	var door := ""
	var dirt := []
	var grass := ""
	var road := ""
	for k in codes:
		var c: Dictionary = codes[k]
		if c.name == "门": door = k
		if road == "" and c.get("ground", "") == "dirt" and c.get("walk", false): road = k
		if c.get("ground", "") in ["dirt", "soil"] and c.get("walk", false) and not c.get("till", false): dirt.append(k)  # 土路，和门口一大块“别人家的菜园”（光泥地）
		if grass == "" and c.get("ground", "") == "grass" and c.get("walk", false) and str(c.name).contains("草"): grass = k
	if door == "" or grass == "" or dirt.is_empty():
		print(id, " 布局里找不到门／草地／土路编码，跳过")
		return
	var m: Node = load(TileMaps.MAPS[id].scene).instantiate()
	var g: TileMapLayer = m.get_node("地面/地面数据")
	var till_before: PackedByteArray = m.till_grid()
	var grass_at := Defs.atlas_coords(Defs.find(Defs.GROUND, "grass"))
	var dirt_at := Defs.atlas_coords(Defs.find(Defs.GROUND, "dirt"))
	var soil_at := Defs.atlas_coords(Defs.find(Defs.GROUND, "soil"))
	var H := rows.size()
	var n := 0
	for y in H:
		var row: String = rows[y]
		for x in row.length():
			if row[x] != door: continue
			# 这栋房子的宽度：门这一行左右连着的不能走的格（房子、门）
			var l := x
			var r := x
			while l - 1 >= 0 and not codes.get(row[l - 1], {}).get("walk", true): l -= 1
			while r + 1 < row.length() and not codes.get(row[r + 1], {}).get("walk", true): r += 1
			for yy in range(y + 1, mini(H, y + 1 + ROWS_BELOW)):
				var line: String = rows[yy]
				var xx := l - 1
				while xx <= r + 1:
					if xx < 0 or xx >= line.length() or not line[xx] in dirt:
						xx += 1
						continue
					var a := xx
					while a - 1 >= 0 and line[a - 1] in dirt: a -= 1
					var b := xx
					while b + 1 < line.length() and line[b + 1] in dirt: b += 1
					if a >= l - 1 and b <= r + 1:  # 整段在房子宽度以内：是门前空地，不是横穿的路
						for q in range(a, b + 1):
							if absi(q - x) <= 1:
								if road != "" and line[q] != "o" and codes.get(line[q], {}).get("ground", "") == "soil":  # 门正前方的菜地改成土路
									line = line.substr(0, q) + road + line.substr(q + 1)
									g.set_cell(Vector2i(q, yy), g.get_cell_source_id(Vector2i(q, yy)), dirt_at)
								continue
							if g.get_cell_atlas_coords(Vector2i(q, yy)) in [dirt_at, soil_at]:
								g.set_cell(Vector2i(q, yy), g.get_cell_source_id(Vector2i(q, yy)), grass_at)
							line = line.substr(0, q) + grass + line.substr(q + 1)
							n += 1
					xx = b + 1
				rows[yy] = line
	if m.till_grid() != till_before:
		push_error("%s 能耕格变了，不存" % id)
		m.free()
		return
	print(id, " 门前土路改草地 ", n, " 格")
	if n > 0:
		print(Builder.save(m, TileMaps.MAPS[id].scene))
		lay.rows = rows
		var f := FileAccess.open(lpath, FileAccess.WRITE)
		f.store_string(JSON.stringify(lay, " ", false) + "\n")
		f.close()
	m.free()
