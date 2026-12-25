extends SceneTree
## 通用灰盒生成（2026-11-06）：读 tools/art/map_grid/layouts/<编号>.json（各图的布局脚本用 grid_layout.py 生成），
## 按地图格式（docs/systems/地图格式.md）搭场景，存到 tools/art/map_grid/scenes/<编号>.tscn。
## 地面、属性改写（挡路、桥能走、不能放东西；浅水 2026-11-09 起不能走）、区域、点位、出口、门都按正式的来；房子、林子等先用色块显示。
## 只有农场能锄地（布局里 farm 为真）；别的图 allow_till 关着。
## Godot_console --headless --path . --script res://tools/art/map_grid/build_graybox.gd [-- layout=res://...json]（不给就全部重建）

const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const LAYOUTS := "res://tools/art/map_grid/layouts/"
const SCENES := "res://tools/art/map_grid/scenes/"
const VIEW := "res://tools/art/farm_formal/graybox_view.gd"


func _initialize() -> void:
	var paths: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("layout="):
			paths.append(a.substr(7))
	if paths.is_empty():
		for f in DirAccess.get_files_at(LAYOUTS):
			if f.ends_with(".json"):
				paths.append(LAYOUTS + f)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCENES))
	for p in paths:
		_build(p)
	quit()


func _build(path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var size := Vector2i(int(data.size[0]), int(data.size[1]))
	var codes: Dictionary = data.codes
	var m: Node2D = Builder.empty_map(size, data.id, String(data.title) + "（灰盒）")
	m.allow_till = bool(data.farm)
	m.allow_place = true
	m.allow_build = bool(data.farm)
	var ground: TileMapLayer = m.get_node("地面/地面数据")
	var walk: TileMapLayer = m.get_node("属性/改写·走路")
	var use: TileMapLayer = m.get_node("属性/改写·用途")
	var areas: TileMapLayer = m.get_node("区域")
	var cells := PackedByteArray()
	for y in size.y:
		var row: String = data.rows[y]
		for x in size.x:
			var k := row[x]
			var info: Dictionary = codes[k]
			var c := Vector2i(x, y)
			cells.append(k.unicode_at(0))
			var gi := Defs.find(Defs.GROUND, info.ground)
			ground.set_cell(c, 0, Defs.atlas_coords(gi))
			if not info.walk:
				walk.set_cell(c, 0, Defs.override_coords("block"))
			elif not Defs.GROUND[gi].walk:
				walk.set_cell(c, 0, Defs.override_coords("pass"))   # 桥
			if info.till:
				use.set_cell(c, 0, Defs.override_coords("till"))
			elif not info.place:
				use.set_cell(c, 0, Defs.override_coords("none"))
			areas.set_cell(c, 0, Defs.atlas_coords(Defs.find(Defs.AREAS, info.area)))
	for e in data.exits:
		# 室内的出口（2026-11-07）：到达点叫“进门”，出去落在外面那扇门的“××门口”；别的图照旧“从××来”。
		Builder.point(m, "到达点", str(e.get("arrive_name", "从%s来" % e.text)), Vector2(e.arrive[0], e.arrive[1]) * Defs.TILE)
		Builder.trigger(m, "出口", Vector2i(int(e.at[0]), int(e.at[1])), Vector2i(int(e.size[0]), int(e.size[1])), e.to, str(e.get("point", "从%s来" % data.title)), e.text)
	for name in data.spots:
		var at: Array = data.spots[name]
		Builder.point(m, "地点", name, Vector2(at[0], at[1]) * Defs.TILE)
	for d in data.doors:
		Builder.trigger(m, "门", Vector2i(int(d.at[0]), int(d.at[1])), Vector2i.ONE, d.to, d.point, d.text)
		# 每扇门前一格的中心加一个“××门口”地点（游戏里店、村民去处按它摆；同名的只留第一个，布局里写了的不重复加）
		var front := Vector2i(int(d.at[0]), int(d.at[1]) + 1)
		if front.y >= size.y or not codes[String(data.rows[front.y])[front.x]].walk:
			front.y -= 2
		var pname := String(d.text) + "门口"
		if not data.spots.has(pname) and not m.get_node("点位").has_node("地点_" + pname):
			Builder.point(m, "地点", pname, (Vector2(front) + Vector2(0.5, 0.5)) * Defs.TILE)
	var view := Node2D.new()
	view.name = "灰盒"
	view.set_script(load(VIEW))
	view.cols = size.x
	view.cells = cells
	var palette := {}
	for k in codes:
		palette[String(k).unicode_at(0)] = Color(codes[k].color)
	view.palette = palette
	view.labels = data.labels
	view.dashed = data.dashed
	m.add_child(view)
	m.move_child(view, 1)
	print(Builder.save(m, SCENES + String(data.id) + ".tscn"))
	m.free()
