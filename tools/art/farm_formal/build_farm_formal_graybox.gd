extends SceneTree
## 正式农场灰盒（2026-11-05）：用户定下第六版设计图后，按地图格式（docs/systems/地图格式.md）搭一张 96×80 的正式农场。
## 读 farm_formal_layout.json（farm_formal_layout.py 按设计图生成），地面、属性改写、区域、点位、触发点都按正式的来；
## 房子、林子、灌木、出货箱这些先用色块（“灰盒”节点，graybox_view.gd）代替，以后出图再换。
## 2026-11-06 接进正式世界（地图编号 farm，换掉测试农场 tools/art/farm_tilemap/）：游戏用到的位置（开场、家门口、出货箱、果树位、畜栏、
## 温室苗床、池塘边）按 runtime/clear_farm_map.gd 的表加成点位，测试核对两边一致。
## 旧温室在灰盒里先做成露天苗床（GREENHOUSE_BEDS 能走能耕，门和门内一格能走），室内做好后再改。
## Godot_console --headless --path . --script res://tools/art/farm_formal/build_farm_formal_graybox.gd

const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const LAYOUT := "res://tools/art/farm_formal/farm_formal_layout.json"
const OUT := "res://tools/art/farm_formal/farm_formal_graybox.tscn"
## 格子代码：g 草地 d 泥路 l 野草地（深草） p 开局牧草 o 门前格 e 出口格 s 浅水 w 深水 f 林子 b 灌木 r 石头
## H 房子 G 旧温室 N 牧棚（2026-11-11）S 小祠 X 出货箱、邮筒、水井 P 柴垛、晒衣竿 D 装饰樟树 q 宠物窝位置 h 隐藏小路 v 看海台、树洞空地
const BLOCK := "fbrHGNSXPD"
const TILLABLE := "gdlp"
const NO_USE := "oeqhv"
const WOOD := "fbrhv"
const GREENHOUSE_BEDS := Rect2i(14, 11, 8, 3)
## 游戏用到的位置（世界单位，和 runtime/clear_farm_map.gd 的表一致）
const GAME_POINTS := {
	"开场·家门口": Vector2(744, 282), "家门口": Vector2(744, 272), "从家里出来": Vector2(744, 288), "出货箱": Vector2(816, 310),
	"池塘边": Vector2(232, 1112), "温室苗床": Vector2(288, 200), "畜栏": Vector2(1136, 328),
	"果树位1": Vector2(424, 376), "果树位2": Vector2(472, 376), "果树位3": Vector2(520, 376),
	"果树位4": Vector2(424, 424), "果树位5": Vector2(472, 424), "果树位6": Vector2(520, 424),
}


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var size := Vector2i(int(data.size[0]), int(data.size[1]))
	var rows: Array = data.rows
	for y in range(GREENHOUSE_BEDS.position.y, GREENHOUSE_BEDS.end.y):
		var row: String = rows[y]
		rows[y] = row.substr(0, GREENHOUSE_BEDS.position.x) + "g".repeat(GREENHOUSE_BEDS.size.x) + row.substr(GREENHOUSE_BEDS.end.x)
	for c: Vector2i in [Vector2i(17, 14), Vector2i(17, 15)]:
		rows[c.y] = String(rows[c.y]).substr(0, c.x) + "o" + String(rows[c.y]).substr(c.x + 1)
	var m: Node2D = Builder.empty_map(size, "farm", "流萤村农场（正式版灰盒）")
	m.allow_till = true
	m.allow_place = true
	m.allow_build = true
	var ground: TileMapLayer = m.get_node("地面/地面数据")
	var walk: TileMapLayer = m.get_node("属性/改写·走路")
	var use: TileMapLayer = m.get_node("属性/改写·用途")
	var areas: TileMapLayer = m.get_node("区域")
	var cells := PackedByteArray()
	for y in size.y:
		for x in size.x:
			var k: String = rows[y][x]
			var c := Vector2i(x, y)
			cells.append(k.unicode_at(0))
			ground.set_cell(c, 0, Defs.atlas_coords(Defs.find(Defs.GROUND, _ground(k))))
			# 池塘边一圈浅水（s）地面是池塘，本来就不能走（用户 2026-11-09 改：浅水不能走，原来这里放行）。
			if k in BLOCK:
				walk.set_cell(c, 0, Defs.override_coords("block"))
			if k in TILLABLE:
				use.set_cell(c, 0, Defs.override_coords("till"))
			elif k in NO_USE:
				use.set_cell(c, 0, Defs.override_coords("none"))
			areas.set_cell(c, 0, Defs.atlas_coords(Defs.find(Defs.AREAS, _area(k, rows, x, y))))
	# 点位：各出口进来站的地方、出门、出温室，和几个有名字的地点
	for e in data.exits:
		Builder.point(m, "到达点", "从%s来" % e.text, Vector2(e.arrive[0], e.arrive[1]) * Defs.TILE)
		Builder.trigger(m, "出口", Vector2i(int(e.at[0]), int(e.at[1])), Vector2i(int(e.size[0]), int(e.size[1])), e.to, "从农场来", e.text)
	for name in GAME_POINTS:
		Builder.point(m, "到达点" if name == "从家里出来" else "地点", name, GAME_POINTS[name])
	for name in data.spots:
		if GAME_POINTS.has(name):
			continue
		var at: Array = data.spots[name]
		Builder.point(m, "到达点" if name in ["出门", "出温室"] else "地点", name, Vector2(at[0], at[1]) * Defs.TILE)
	for d in data.doors:
		Builder.trigger(m, "门", Vector2i(int(d.at[0]), int(d.at[1])), Vector2i.ONE, d.to, d.point, d.text)
		if d.to != "greenhouse":
			cells[int(d.at[1]) * size.x + int(d.at[0])] = "O".unicode_at(0)   # 灰盒里门画成黑格（数据上还是房子，挡路）
	# 灰盒显示：放在“地面”之后（玩家地砖、耕地之前）
	var view := Node2D.new()
	view.name = "灰盒"
	view.set_script(load("res://tools/art/farm_formal/graybox_view.gd"))
	view.cols = size.x
	view.cells = cells
	var palette := {}
	for code in data.palette:
		palette[String(code).unicode_at(0)] = Color(data.palette[code])
	palette["O".unicode_at(0)] = Color("2b1d12")
	view.palette = palette
	view.labels = data.labels
	view.dashed = data.dashed
	m.add_child(view)
	m.move_child(view, 1)
	print(Builder.save(m, OUT))
	quit()


func _ground(k: String) -> String:
	match k:
		"w", "s":
			return "pond"
		"d":
			return "dirt"
		"l":
			return "lush"
	return "grass"


## 区域（刷虫、刷采集物、环境声按区域分）：野草地是草地，林子和林边是林地，挨着水的是水边，其余是田地。
func _area(k: String, rows: Array, x: int, y: int) -> String:
	if k == "l":
		return "meadow"
	if k in "ws":
		return "waterside"
	if k in WOOD:
		return "forest"
	for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx := x + o.x
		var ny := y + o.y
		if ny >= 0 and ny < rows.size() and nx >= 0 and nx < String(rows[ny]).length() and String(rows[ny][nx]) in "ws":
			return "waterside"
	return "field"
