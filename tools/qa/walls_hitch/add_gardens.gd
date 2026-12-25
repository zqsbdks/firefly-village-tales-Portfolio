extends SceneTree
## 村民家门口的小菜园（2026-11-17 房子重新设计，主管：房子旁边那块方形光泥地改成像样的小菜园）。
## 布局里“别人家的菜园”那一块：贴地层铺四季垄沟作物纹理（garden_furrow，art_fill 平铺），四周一圈矮竹篱
## （上下两行横段、左右两列竖段、四角角柱，下边正中一扇关着的竹门），里面靠右下角放一组农具。挡路按背景规则表（竹篱挡、里面围起来）。
## 布局数据不改；跑完要重建地图资料缓存、walk_grids.json。
## Godot_console --headless --path . -s res://tools/qa/walls_hitch/add_gardens.gd
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const MapObject := preload("res://tools/art/map_format/map_object.gd")
const Fill := preload("res://tools/art/map_grid/art_fill.gd")
const ART := "res://assets/map_world/spring/"
const T := 16.0
## 地图 → [[左, 上, 宽, 高], ...]（格），各图布局里房子旁边的“别人家的菜园”光泥方块
const GARDENS := {
	"furinkoji": [[32, 54, 6, 5]],
	"sakurazaka": [[7, 33, 6, 5], [14, 33, 6, 5]],
	"shop_street": [[6, 59, 9, 4, false]],  # 原来就有一圈木栅栏：只铺垄沟、放农具，不加竹篱
	"cicada_forest": [[46, 76, 14, 9, false]],  # 护林员家的苗圃，压在去千年杉林的路线上：只铺垄沟、不围竹篱
	"hinata_slope": [[10, 52, 16, 8]],
}
var _n := 0


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for id in GARDENS:
		if not only.is_empty() and not id in only: continue
		var path: String = TileMaps.MAPS[id].scene
		var m: Node = load(path).instantiate()
		var till_before: PackedByteArray = m.till_grid()
		for r in GARDENS[id]:
			_garden(m, r[0], r[1], r[2], r[3], r.size() < 5 or r[4])
		if m.till_grid() != till_before:
			push_error("%s 能耕格变了，不存" % id)
			m.free()
			continue
		print(id, " ", Builder.save(m, path))
		m.free()
	quit()


func _sprite(m: Node, art: String, foot: Vector2, cat: String) -> void:
	var tex: Texture2D = load(ART + art + ".png")
	var s := Sprite2D.new()
	s.set_script(MapObject)
	s.name = "美术_%s_菜园%d" % [cat, _n]
	_n += 1
	s.texture = tex
	s.scale = Vector2(0.25, 0.25)
	s.centered = false
	s.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	s.position = foot
	m.get_node("摆设").add_child(s)
	s.owner = m


func _row(m: Node, x0: int, x1: int, y: int, gate := false) -> void:
	# 2 格一段，横跨 x0..x1；单数宽最后一段和前一段叠一格。下边正中一段换成门
	var mid := (x0 + x1) / 2
	var x := x0
	while x <= x1:
		var cx: int = mini(x, x1 - 1)
		var art := "garden_fence_gate" if gate and cx <= mid and mid <= cx + 1 else "garden_fence_h"
		_sprite(m, art, Vector2((cx + 1) * T, (y + 1) * T - 1.0), "围栏")
		x += 2


func _col(m: Node, x: int, y0: int, y1: int) -> void:
	var y := y0 + 1
	while y <= y1:
		_sprite(m, "garden_fence_v", Vector2((x + 0.5) * T, (mini(y, y1 - 0) + 1) * T - 1.0), "围栏")
		y += 2


func _garden(m: Node, x0: int, y0: int, w: int, h: int, fence := true) -> void:
	var x1 := x0 + w - 1
	var y1 := y0 + h - 1
	var f := Node2D.new()
	f.set_script(Fill)
	f.name = "美术_菜园_%d_%d" % [x0, y0]
	f.texture = load(ART + "garden_furrow.png")
	var cells := PackedVector2Array()
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			cells.append(Vector2(x, y))
	f.cells = cells
	f.period = 64.0
	f.edge_dark = 0.15
	m.get_node("贴地").add_child(f)
	f.owner = m
	if not fence:
		_sprite(m, "garden_tools", Vector2((x1 - 1 + 0.5) * T, y1 * T - 1.0), "设施")
		return
	_col(m, x0, y0, y1 - 1)
	_col(m, x1, y0, y1 - 1)
	_row(m, x0 + 1, x1 - 1, y0)
	_row(m, x0 + 1, x1 - 1, y1, true)
	for c in [Vector2i(x0, y0), Vector2i(x1, y0), Vector2i(x0, y1), Vector2i(x1, y1)]:
		_sprite(m, "garden_fence_post", Vector2((c.x + 0.5) * T, (c.y + 1) * T - 1.0), "围栏")
	_sprite(m, "garden_tools", Vector2((x1 - 1 + 0.5) * T, y1 * T - 1.0), "设施")
