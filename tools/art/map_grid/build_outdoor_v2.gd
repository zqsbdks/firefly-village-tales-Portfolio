extends SceneTree
## 通用户外地图第二版（v2）美术构建脚本（2026-11-24 从 build_shop_street_v2.gd 抽离）。
## 先跑 <图编号>_v2.py 出布局（layouts/<图编号>.json）和摆件清单（<图编号>_v2_art.json），再跑 build_graybox.gd 搭场景，最后跑本脚本：
##   Godot_console --headless --path . --script res://tools/art/map_grid/build_outdoor_v2.gd -- map=<图编号>
## 功能：
## - 地面：默认使用大贴图（assets/map_shop_street/v2/tex_*.png，支持 <图编号>_v2_art.json 的 ground 字段覆写贴图与参数），
##   挂地面交界块节点 map_ground_overlay.gd（按地面数据现拼，结果烘焙存进场景）。
## - 高台：若 heights 非空，替换为土崖节点 map_earth_cliff.gd，涂台子高度并烘焙存进场景。
## - 摆件：逐件摆进对应图层（摆设、桥码头、贴地等）；支持平桥接长（span）、横条接长（strip）、能砍野树（item_id + anchor_tree）、
##   装饰树微风摇曳（sway）、动件挂接（PARTS）、路灯夜灯（HouseFx）、矮件自动涂挡路格（灌木/大石/礁石）、海边礁石浪花（sea_rocks）。
## - 分组：支持早市等默认隐藏的子组（groups / 兼容旧字段 market）。
## - 影子：按摆件大小统一绘制椭圆影子（art_shadows.gd）。
## - 屋顶：按 roof_open 放开屋顶后方可走格。

const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const MapObject := preload("res://tools/art/map_format/map_object.gd")
const Shadows := preload("res://tools/art/map_grid/art_shadows.gd")
const HouseFx := preload("res://tools/art/map_format/house_fx.gd")
const MapRules := preload("res://runtime/map_rules.gd")
const ArtBridge := preload("res://tools/art/map_grid/art_bridge.gd")
const ArtStrip := preload("res://tools/art/map_grid/art_strip.gd")
const ArtFill := preload("res://tools/art/map_grid/art_fill.gd")

## 会动的部件单独一张图，挂在底座上：底座图名 → [[部件图名, 底座挂点(源像素), 部件转轴点(源像素), 转角(度)], ...]。
const PARTS := {
	"park_swing_frame": [["park_swing_seat_a", Vector2(76.2, 23), Vector2(34, 0), 0.0], ["park_swing_seat_b", Vector2(147.8, 23), Vector2(34, 0), 0.0]],
	"park_seesaw_base": [["park_seesaw_plank", Vector2(38.2, 16.8), Vector2(81.9, 34.6), 0.0]],
	"clock_post": [["clock_hand_hour", Vector2(31, 52.7), Vector2(1.5, 7.8), 305.0], ["clock_hand_minute", Vector2(31, 52.7), Vector2(2, 13.3), 60.0]],
	"drinking_fountain": [["drinking_fountain_water", Vector2(21.5, 2), Vector2(17.5, 29), 0.0]],
	"stone_trough": [["stone_trough_water", Vector2(13, 25.5), Vector2(2.5, 0), 0.0]],
	"dye_rack_frame": [["dye_cloth_indigo", Vector2(39.5, 24), Vector2(16.5, 0), 0.0], ["dye_cloth_madder", Vector2(70.0, 24), Vector2(16.5, 0), 0.0], ["dye_cloth_yellow", Vector2(100.5, 24), Vector2(16.5, 0), 0.0]],
	"fish_rack_frame": [["fish_dry_hang", Vector2(70.0, 23), Vector2(43.0, 0), 0.0]],
	"bamboo_spout": [["bamboo_spout_water", Vector2(85.0, 40.2), Vector2(5.4, 0), 0.0]],
}
const V2 := "res://assets/map_shop_street/v2/"
const VC := "res://assets/map_village_c/spring/"
const T := 16.0

var _sway := {}
var _hybrid := false


func _initialize() -> void:
	var map_id := "shop_street"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="):
			map_id = a.substr(4)
		elif a == "hybrid=1" or a == "hybrid=true":
			_hybrid = true
	build_map(map_id)
	quit()


func build_map(map_id: String) -> void:
	var art_path := "res://tools/art/map_grid/%s_v2_art.json" % map_id
	var scene_path := "res://tools/art/map_grid/scenes/%s.tscn" % map_id
	if not FileAccess.file_exists(art_path):
		push_error("找不到摆件清单：" + art_path)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(art_path))
	var m: Node2D = load(scene_path).instantiate()
	# 灰盒色块全透明（东西都有美术了）
	var view: Node2D = m.get_node_or_null("灰盒")
	if view != null:
		var cells: PackedByteArray = view.cells
		for i in cells.size(): cells[i] = 32
		view.cells = cells
		var pal: Dictionary = view.palette.duplicate()
		pal[32] = Color(0, 0, 0, 0)
		view.palette = pal
		view.labels = []
		view.dashed = []
		view.grid = false
	var gcfg: Dictionary = data.get("ground", {})
	_ground(m, gcfg)
	var heights: Array = data.get("heights", [])
	var has_cliff := _has_heights(heights)
	if has_cliff:
		_cliff(m, heights)
	var counts := {}
	var shapes := PackedVector4Array()
	var alphas := PackedFloat32Array()
	var reefs: Array = []
	for fl in data.get("fills", []):
		_add_fill(m.get_node(String(fl.get("layer", "贴地"))), fl)
	for it in data.get("items", []):
		var s := _add(m.get_node(String(it.layer)), it, counts, reefs)
		if s != null:
			_shadow(it, s, shapes, alphas)
	# 兼容旧字段 market 与通用 groups
	var market_items: Array = data.get("market", [])
	if not market_items.is_empty():
		var market := Node2D.new()
		market.name = "早市"
		market.y_sort_enabled = true
		market.visible = false
		m.get_node("摆设").add_child(market)
		for it in market_items:
			_add(market, it, counts, reefs)
	var groups: Dictionary = data.get("groups", {})
	for gname in groups:
		var ginfo: Dictionary = groups[gname]
		var gnode := Node2D.new()
		gnode.name = String(gname)
		gnode.y_sort_enabled = bool(ginfo.get("y_sort", true))
		gnode.visible = bool(ginfo.get("visible", false))
		m.get_node(String(ginfo.get("layer", "摆设"))).add_child(gnode)
		for it in ginfo.get("items", []):
			_add(gnode, it, counts, reefs)
	var sh := Node2D.new()
	sh.name = "美术_影子"
	sh.set_script(Shadows)
	sh.shapes = shapes
	sh.alphas = alphas
	m.get_node("阴影").add_child(sh)
	# 海边礁石底边椭圆（供 map_sea.gd 做浪拍礁石）
	if not reefs.is_empty():
		_apply_sea_rocks(m, reefs)
	# 房子最上面两成的行（屋顶）放开，人能走到屋顶后面
	var walk: TileMapLayer = m.get_node("属性/改写·走路")
	var opened := 0
	for c in data.get("roof_open", []):
		var cell := Vector2i(int(c[0]), int(c[1]))
		if walk.get_cell_source_id(cell) >= 0:
			walk.erase_cell(cell)
			opened += 1
	var lp := "res://tools/art/map_grid/layouts/%s.json" % map_id
	if FileAccess.file_exists(lp):
		var ld = JSON.parse_string(FileAccess.get_file_as_string(lp))
		if ld is Dictionary and ld.get("rows") is Array:
			for ly in ld.rows.size():
				var lrow := str(ld.rows[ly])
				for lx in lrow.length():
					if lrow[lx] == "c":
						var wc := Vector2i(lx, ly)
						if m.tile_id(walk, wc) == "block": walk.erase_cell(wc)
	# 交界块/混合地面、土崖先算好存进场景（游戏里数据没变就直接摆，不现算）
	var hg: Node = m.get_node_or_null("地面/混合地面")
	var hb: Node = m.get_node_or_null("地面/混合水岸")
	var ov: Node = m.get_node_or_null("地面/交界块")
	var ov_count := 0
	if hg != null:
		hg.rebuild()
		if hb != null: hb.rebuild()
	elif ov != null:
		ov.rebuild()
		ov_count = ov.baked.size() / 4
	var cliff_count := 0
	if has_cliff:
		var cl := m.get_node("高台")
		cl.rebuild()
		cliff_count = cl.baked_files.size() if "baked_files" in cl else cl.baked_blocked.size()
	print("[%s] 屋顶放开 %d 格；交界块 %d 块；崖件/挡路 %d；海礁 %d 块%s" % [map_id, opened, ov_count, cliff_count, reefs.size(), "（混合地形）" if hg != null else ""])
	print("[%s] 第二版：%s" % [map_id, JSON.stringify(counts)])
	print(Builder.save(m, scene_path))
	m.free()


func _t(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


func _sway_mat(amplitude: float) -> ShaderMaterial:
	if not _sway.has(amplitude):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://tools/art/map_format/tree_sway.gdshader")
		mat.set_shader_parameter("amplitude_px", amplitude)
		_sway[amplitude] = mat
	return _sway[amplitude]


func _has_heights(heights: Array) -> bool:
	for row in heights:
		var s := String(row)
		for i in s.length():
			if int(s[i]) > 0:
				return true
	return false


func _ground(m: Node2D, cfg: Dictionary) -> void:
	var g: Node = m.get_node("地面")
	g.grass_tex = _t(String(cfg.get("grass_tex", V2 + "tex_grass.png")))
	g.dirt_tex = _t(String(cfg.get("dirt_tex", V2 + "tex_dirt.png")))
	g.stone_tex = _t(String(cfg.get("stone_tex", V2 + "tex_plaza.png")))
	g.tex_world = float(cfg.get("tex_world", 256.0))
	g.tex_aspect = float(cfg.get("tex_aspect", 1.5))
	g.tex_mirror = bool(cfg.get("tex_mirror", true))
	if cfg.has("dirt_tex_world"):
		g.dirt_tex_world = float(cfg.dirt_tex_world)
	if cfg.has("dirt_tex_aspect"):
		g.dirt_tex_aspect = float(cfg.dirt_tex_aspect)
	g.water_tex = _t(String(cfg.get("water_tex", VC + "water_tile.png")))
	g.water_mask = _t(String(cfg.get("water_mask", VC + "water_mask.png")))
	g.water_edge = _t(String(cfg.get("water_edge", VC + "water_edge.png")))
	g.stone_water_mask = _t(String(cfg.get("stone_water_mask", VC + "stone_water_mask.png")))
	g.stone_water_edge = _t(String(cfg.get("stone_water_edge", VC + "stone_water_edge.png")))
	for n in ["玩家地砖", "耕地"]:
		var l: Node = m.get_node(n)
		l.grass_tex = g.grass_tex
		l.dirt_tex = g.dirt_tex
		l.stone_tex = g.stone_tex
		l.tex_world = g.tex_world
		l.tex_aspect = g.tex_aspect
		if cfg.has("dirt_tex_world"):
			l.dirt_tex_world = g.dirt_tex_world
		if cfg.has("dirt_tex_aspect"):
			l.dirt_tex_aspect = g.dirt_tex_aspect
		l.tex_mirror = g.tex_mirror
	var soil: Node = m.get_node("耕地")
	soil.soil_dry_tex = _t(VC + "soil_dry_tile.png")
	soil.soil_wet_tex = _t(VC + "soil_wet_tile.png")
	for old_n in ["交界块", "混合地面", "混合水岸"]:
		var old := g.get_node_or_null(old_n)
		if old != null: old.free()
	if _hybrid or bool(cfg.get("hybrid", false)):
		var hg := Node2D.new()
		hg.name = "混合地面"
		hg.set_script(load("res://tools/art/map_format/map_hybrid_ground.gd"))
		g.add_child(hg)
		g.move_child(hg, 0)
		var hb := Node2D.new()
		hb.name = "混合水岸"
		hb.set_script(load("res://tools/art/map_format/map_hybrid_banks.gd"))
		g.add_child(hb)
		g.move_child(hb, 1)
	elif bool(cfg.get("overlay", true)):
		var ov := Node2D.new()
		ov.name = "交界块"
		ov.set_script(load("res://tools/art/map_format/map_ground_overlay.gd"))
		ov.natural_water = bool(cfg.get("natural_water", false))
		g.add_child(ov)
		g.move_child(ov, 0)   # 在地面数据层前面：编辑器里涂数据时数据色块盖在交界块上面


func _cliff(m: Node2D, heights: Array) -> void:
	var c: Node2D = m.get_node("高台")
	c.set_script(load("res://tools/art/map_format/map_hybrid_cliff.gd" if _hybrid else "res://tools/art/map_format/map_earth_cliff.gd"))
	var d: TileMapLayer = null
	for ch in c.get_children():
		if ch is TileMapLayer: d = ch
	d.tile_set = load("res://tools/art/map_format/tilesets/earth_cliff_data.tres")
	d.clear()
	var n := 0
	for y in heights.size():
		var row: String = heights[y]
		for x in row.length():
			var lv := int(row[x])
			if lv > 0:
				d.set_cell(Vector2i(x, y), 0, Vector2i(lv - 1, 0))
				n += 1
	print("台子格 ", n)


func _add_fill(parent: Node2D, fl: Dictionary) -> void:
	var tex := _t(String(fl.file))
	if tex == null:
		print("缺铺地 ", fl.get("name", ""), " ", fl.file)
		return
	var f := Node2D.new()
	f.set_script(ArtFill)
	f.name = "美术_%s_%d" % [String(fl.get("name", "铺地")), parent.get_child_count()]
	f.texture = tex
	var cells := PackedVector2Array()
	for c in fl.get("cells", []):
		cells.append(Vector2(float(c[0]), float(c[1])))
	f.cells = cells
	f.period = float(fl.get("period", 64.0))
	f.edge_dark = float(fl.get("edge_dark", 0.15))
	if fl.has("edge_px"):
		f.edge_px = float(fl.edge_px)
	if fl.has("lip"):
		f.lip = float(fl.lip)
	parent.add_child(f)


func _add(parent: Node2D, it: Dictionary, counts: Dictionary, reefs: Array) -> Sprite2D:
	var tex := _t(String(it.file))
	if tex == null:
		print("缺图 ", it.name, " ", it.file)
		return null
	if it.has("span"):
		var br := Node2D.new()
		br.set_script(ArtBridge)
		br.name = "美术_%s_%d" % [String(it.get("node", it.name)), parent.get_child_count()]
		br.texture = tex
		br.vertical = bool(it.get("vertical", false))
		br.cap = int(it.get("cap", 40))
		br.length_px = float(it.get("length_px", float(it.span) * 64.0))
		if it.has("node_scale"):
			br.scale = Vector2.ONE * float(it.node_scale)
		if it.has("pos"):
			# 直接给节点左上角（格），配合 node_scale 照旧图原样摆
			br.position = Vector2(float(it.pos[0]), float(it.pos[1])) * T
		elif br.vertical:
			br.position = (Vector2(float(it.x) * T - tex.get_width() * 0.125, float(it.y) * T - br.length_px * 0.25)).round()
		else:
			br.position = (Vector2(float(it.x) * T - br.length_px * 0.125, float(it.y) * T - tex.get_height() * 0.25)).round()
		parent.add_child(br)
		return null
	if it.has("fill"):
		# 按格铺纹理（遗址地面、岩顶）：fill 是格坐标列表
		var f := Node2D.new()
		f.set_script(ArtFill)
		f.name = "美术_%s_%d" % [String(it.get("node", it.name)), parent.get_child_count()]
		f.texture = tex
		var cells := PackedVector2Array()
		for c in it.fill:
			cells.append(Vector2(float(c[0]), float(c[1])))
		f.cells = cells
		f.edge_dark = float(it.get("edge_dark", 0.18))
		f.edge_px = float(it.get("edge_px", 2.0))
		f.lip = float(it.get("lip", 0.0))
		if it.has("tint"):
			f.tint = Color(float(it.tint[0]), float(it.tint[1]), float(it.tint[2]))
		parent.add_child(f)
		counts["fill"] = int(counts.get("fill", 0)) + 1
		return null
	if bool(it.get("strip", false)):
		var st := Node2D.new()
		st.set_script(ArtStrip)
		st.name = "美术_%s_%d" % [String(it.get("node", it.name)), parent.get_child_count()]
		st.texture = tex
		st.length_px = float(it.get("length_px", float(tex.get_width())))
		st.start_px = float(it.get("start_px", 0.0))
		st.position = (Vector2(float(it.x), float(it.y)) * T).round()
		parent.add_child(st)
		counts[it.kind] = int(counts.get(it.kind, 0)) + 1
		return null
	var s := Sprite2D.new()
	s.set_script(MapObject)
	s.name = "美术_%s_%d" % [String(it.get("node", it.name)), parent.get_child_count()]
	s.texture = tex
	s.centered = false
	var sc := float(it.get("scale", 0.25))
	s.scale = Vector2(sc, sc)
	s.flip_h = bool(it.get("flip_h", false))
	if it.has("anchor"):
		var a: Array = it.anchor
		s.offset = Vector2(-float(a[0]), -float(a[1]))
	else:
		s.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	s.position = (Vector2(float(it.x), float(it.y)) * T).round()
	if bool(it.get("fade", false)):
		var w := tex.get_width() * sc
		var h := tex.get_height() * sc
		s.fade_rect = Rect2(s.offset.x * sc + w * 0.05, s.offset.y * sc, w * 0.9, h - 6.0)
	if it.has("sway") and float(it.sway) > 0.0:
		s.material = _sway_mat(float(it.sway))
	if it.has("item_id") and String(it.item_id) != "":
		s.item_id = String(it.item_id)
		if String(it.item_id).begins_with("wild_tree_"):
			MapObject.anchor_tree(s)
	parent.add_child(s)
	var node_type := String(it.get("node", ""))
	if node_type in ["灌木", "大石", "礁石"]:
		var id := MapRules.kind_for(tex.resource_path, String(s.name))
		var cells: Array = MapRules.cells(id, s.position, s.scale, s.flip_h, Vector2(tex.get_width(), tex.get_height())) if id != "" else []
		if not cells.is_empty():
			var r := Rect2i(cells[0], Vector2i.ONE)
			for c in cells: r = r.merge(Rect2i(c, Vector2i.ONE))
			s.block = Rect2i(r.position - s.foot_cell(), r.size)
	if it.has("block"):
		# 摆件自己涂的挡路格（相对脚下那格的 [x, y, 宽, 高]），盖过规则表默认的
		var bl: Array = it.block
		s.block = Rect2i(int(bl[0]), int(bl[1]), int(bl[2]), int(bl[3]))
	if node_type == "礁石" or bool(it.get("sea_rock", false)):
		reefs.append(s)
	var base_name := String(it.file).get_file().get_basename()
	var part_list: Array = []
	for p in PARTS.get(base_name, []):
		part_list.append(p)
	for p in it.get("parts", []):
		part_list.append([String(p[0]), Vector2(float(p[1][0]), float(p[1][1])), Vector2(float(p[2][0]), float(p[2][1])), float(p[3])])
	for part in part_list:
		var ptex := _t(String(it.file).get_base_dir().path_join(String(part[0]) + ".png"))
		if ptex == null: continue
		var ps := Sprite2D.new()
		ps.name = "动件_" + String(part[0])
		ps.texture = ptex
		ps.centered = false
		ps.offset = -Vector2(part[2])
		ps.position = s.offset + Vector2(part[1])
		ps.rotation_degrees = float(part[3])
		s.add_child(ps)
	if String(it.file).get_file().begins_with("iron_lamp"):
		var glow := Node2D.new()
		glow.set_script(HouseFx)
		glow.name = "动画_lamp"
		glow.set("kind", "lamp")
		glow.position = Vector2(0.0, (0.1 - 1.0) * tex.get_height())
		s.add_child(glow)
	counts[it.kind] = int(counts.get(it.kind, 0)) + 1
	return s


func _apply_sea_rocks(m: Node2D, reefs: Array) -> void:
	var g: Node = m.get_node("地面")
	var out := PackedVector4Array()
	for o in reefs:
		if not is_instance_valid(o): continue
		var w: float = o.texture.get_width() * o.scale.x
		var h: float = o.texture.get_height() * o.scale.y
		var fc := Vector2i(floori(o.position.x / T), floori((o.position.y - 1.0) / T))
		var wet := false
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var gid := String(g.type_at(fc + Vector2i(dx, dy)).get("id", ""))
				if gid in ["sea", "pond", "river"]:
					wet = true
		if wet:
			out.append(Vector4(o.position.x, o.position.y - h * 0.24, maxf(w * 0.40, 6.0), maxf(h * 0.22, 4.0)))
	g.sea_rocks = out


func _shadow(it: Dictionary, s: Sprite2D, shapes: PackedVector4Array, alphas: PackedFloat32Array) -> void:
	if it.has("shadow") and not bool(it.shadow):
		return
	var k := String(it.kind)
	if String(it.layer) != "摆设" or k in ["fence", "crop"]:
		return
	var w := s.texture.get_width() * s.scale.x
	var p := s.position
	if k == "house":
		shapes.append(Vector4(p.x, p.y - 1.5, w * 0.5, 7.5)); alphas.append(0.40)
	elif k in ["tree", "forest", "wild_tree"]:
		shapes.append(Vector4(p.x, p.y - 1.5, w * 0.36, 5.5)); alphas.append(0.32)
	else:
		shapes.append(Vector4(p.x, p.y - 1.0, w * 0.42, 3.5)); alphas.append(0.28)
