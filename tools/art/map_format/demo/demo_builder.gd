## 样例地图用的小工具：搭一张空的图块版地图（各层齐全、名字和顺序同地图格式第 2 节），加点位、触发点，存成场景。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const TS := "res://tools/art/map_format/tilesets/"


static func empty_map(size: Vector2i, id: String, title: String) -> Node2D:
	var m := Node2D.new()
	m.name = title
	m.set_script(load("res://tools/art/map_format/map_root.gd"))
	m.map_id = id
	m.map_name = title
	m.size = size
	m.camera_rect = Rect2i(Vector2i.ZERO, size)
	m.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for g in [["地面", "ground", "地面数据", "ground_data.tres"], ["玩家地砖", "floor", "地砖数据", "floor_data.tres"],
			["耕地", "tilled", "耕地数据", "tilled_data.tres"]]:
		var gn := Node2D.new()
		gn.name = g[0]
		gn.set_script(load("res://tools/art/map_format/map_ground.gd"))
		gn.size = size
		gn.table = g[1]
		gn.grass_tex = load("res://assets/map_village_c/spring/ground_lawn.png") if ResourceLoader.exists("res://assets/map_village_c/spring/ground_lawn.png") else null
		gn.add_child(_layer(g[2], load(TS + g[3])))
		m.add_child(gn)
	var cliff := Node2D.new()
	cliff.name = "高台"
	cliff.set_script(load("res://tools/art/map_format/map_cliff.gd"))
	cliff.add_child(_layer("高台数据", load(TS + "cliff_data.tres")))
	m.add_child(cliff)
	for n in ["桥码头", "阴影", "贴地"]:
		m.add_child(_node(n))
	m.add_child(_layer("墙身", null))
	var world := _node("摆设")
	world.y_sort_enabled = true
	m.add_child(world)
	var placed := _node("玩家放置")
	placed.y_sort_enabled = true
	world.add_child(placed)
	m.add_child(_layer("屋顶", null))
	var top := _node("最前")
	top.z_index = 5
	m.add_child(top)
	var props := _node("属性")
	m.add_child(props)
	for ln in Defs.OVERRIDE_LAYERS:
		props.add_child(_layer(ln, load(TS + "overrides.tres")))
	m.add_child(_layer("区域", load(TS + "areas.tres")))
	m.add_child(_layer("房间", load(TS + "rooms.tres")))
	m.add_child(_layer("标记", load(TS + "markers.tres")))
	m.add_child(_node("点位"))
	m.add_child(_node("触发点"))
	return m


static func point(m: Node2D, kind: String, pname: String, at: Vector2) -> Node2D:
	var p := Node2D.new()
	p.set_script(load("res://tools/art/map_format/map_point.gd"))
	p.name = "%s_%s" % [kind, pname]
	p.kind = kind
	p.point_name = pname
	p.position = at
	m.get_node("点位").add_child(p)
	return p


static func trigger(m: Node2D, kind: String, at: Vector2i, size: Vector2i, target_map: String, target_point: String, text: String) -> Node2D:
	var t := Node2D.new()
	t.set_script(load("res://tools/art/map_format/map_trigger.gd"))
	t.name = "%s_%d_%d" % [kind, at.x, at.y]
	t.kind = kind
	t.size = size
	t.target_map = target_map
	t.target_point = target_point
	t.text = text
	t.position = Vector2(at) * Defs.TILE
	m.get_node("触发点").add_child(t)
	return t


static func save(m: Node, path: String) -> String:
	_own(m, m)
	var ps := PackedScene.new()
	var err := ps.pack(m)
	if err == OK:
		err = ResourceSaver.save(ps, path)
	return "%s %s" % [path, error_string(err)]


static func _own(n: Node, owner: Node) -> void:
	for c in n.get_children():
		c.owner = owner
		_own(c, owner)


static func _node(n: String) -> Node2D:
	var node := Node2D.new()
	node.name = n
	return node


static func _layer(n: String, ts: TileSet) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.name = n
	l.tile_set = ts
	l.scale = Vector2.ONE / Defs.PPU
	return l
