extends RefCounted
## 北路石阶口试做第二关（2026-11-22，方法分析方案 C）：在第一关（north_stairs_trial.gd：高台数据、石阶通行、撤旧北坎）之上，
## 把画面换成新订的图块，碰撞照第一关（高台数据和石阶开通不变）：
## - 台地：米色石台地套件 assets/map_shop_street/spring/terrace_kit.png（terrace_kit.json），按接口约定逐格摆：
##   西南角＋loopW 往右排到石阶西挡墙，石阶五格（挡墙＋三格台阶＋挡墙），loopE 往左排到东南角；东西侧边每格一块竖向循环；
##   原崖套件那一层藏起来（只留它算的挡路）。
## - 墙脚投影：cliff_foot_shadow.gd 沿墙脚画，石阶处断开，东侧边背光面往东投。
## - 北池：北池专用石岸 north_pond_bank.png（对到水格上，每格 64），贴在地面之上。
## - 石阶口一对石灯笼挪到台上第 20 行，左右对称（同图同缩放不变）。

const T := 16.0
const KIT := "res://assets/map_shop_street/spring/terrace_kit.png"
const KIT_JSON := "res://assets/map_shop_street/spring/terrace_kit.json"
const BANK := "res://assets/map_shop_street/spring/stone_bank_edge.png"   # 通用石岸 16 态件（stone_bank_tiles.py）
const MUD := "res://assets/map_shop_street/spring/mud_bank_edge.png"      # 通用泥岸 16 态件（同一脚本）
## 河岸：和河连成一片的池塘水本来就跟着河画泥岸（map_ground.gd），所以换掉 water_edge 就是全图河岸换泥岸，单独的池塘照旧石岸。
## 两套岸块都是 4×6：前 16 块是 16 态，后 8 块是斜岸件（stone_bank_tiles.py）；水面遮罩同样 4×6（water_mask_ext.png）。
const MASK_EXT := "res://assets/map_shop_street/spring/water_mask_ext.png"
const WINTER_MUD := "res://assets/map_shop_street/winter/ground_dirt_mud.png"   # 冬天土路湿泥色
const DIAG := [8, 4, 2, 1, 7, 11, 13, 14]
const PARTNER := {8: 14, 14: 8, 4: 13, 13: 4, 2: 11, 11: 2, 1: 7, 7: 1}
const UP := Vector2i(0, -1)
const DOWN := Vector2i(0, 1)
const LEFT := Vector2i(-1, 0)
const RIGHT := Vector2i(1, 0)
## 试做范围里地面过渡层整块不画（主管 11-22：草—土、草—石交界回到原版图块自带的软边，即泥路、石板三态四角 81 项选块；
## 一条交界只能有一个来源，过渡层叠上去的虚边、残点不许有）；贴在旧过渡边上的“路边草沿”贴地件一起藏掉。
## 河岸由岸块画，过渡层在这两块也不用。范围：北台一带往南到杂货店、集会所那一排（含北路土路、茶垄、北池、阶下）和 t07 河弯、t12 桥头一带；
## 石板格照旧留给过渡层（广场整张石板和路缘石是它画的，关掉会半截变样）。
const TRIAL_AREAS := [Rect2i(0, 0, 66, 40), Rect2i(56, 0, 44, 80)]
const EDGE_DECALS := ["edge_grass", "sand_pebble_edge"]
const EXITS := {8: [UP, LEFT], 7: [UP, LEFT], 4: [UP, RIGHT], 11: [UP, RIGHT], 2: [DOWN, LEFT], 13: [DOWN, LEFT], 1: [DOWN, RIGHT], 14: [DOWN, RIGHT]}
const Defs := preload("res://tools/art/map_format/map_defs.gd")
## 北池（第三关返工，主管：正八边形像游泳池，乡下池子要不规则、一边宽一边窄、带个小湾）：新形状写在 bank_bake.py 的 POND，
## 烘焙时存进 bank_regions.json，这里照它改水格：池心是深水（河水种类，和原来一样），一圈是浅水（池塘种类）；框里别的地面不动。
## 岸和水面不再用逐格图块画，用 bank_bake.py 按平滑岸线烘的岸图和水面遮罩（北池一段石岸在长椅那侧，其余草坡和石头入水；河是土崖、泥坡和河湾沙滩）。
const BANK_JSON := "res://assets/map_shop_street/spring/bank_regions.json"
const POND_BOX := Rect2i(50, 11, 11, 7)
## 石阶下：原来那块灰石板（布局 x35～39、y24～26 的石板格）改成土路，阶脚铺同一套米色切石的落脚石板（stair_landing.png，3 格宽、约 2 格深，往南渐稀融进土路）
const LANDING_BOX := Rect2i(35, 24, 5, 3)
const LANDING := "res://assets/map_shop_street/spring/stair_landing.png"
const X0 := 4          # 台面西头一列
const X1 := 63         # 台面东头一列
const LIP := 21        # 南沿草唇那一行（下面 22、23 两行是石壁）
const TOP_Y := -1      # 台面往北到哪（图外）
const STAIR_X := 34    # 石阶五格（挡墙、三格台阶、挡墙）的最西一列
const LANTERNS := [Vector2(34.5, 20.95), Vector2(38.5, 20.95)]


static func apply(m: Node2D) -> Dictionary:
	var info := {}
	var cliff: Node2D = m.get_node("高台")
	if cliff.get("_layer") != null: cliff._layer.visible = false
	var kit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KIT_JSON))
	var slots: Dictionary = kit.slots
	var loops: Dictionary = kit.loop
	var layer := TileMapLayer.new()
	layer.name = "台地崖面"
	var ts := TileSet.new()
	ts.tile_size = Vector2i(64, 64)
	var src := TileSetAtlasSource.new()
	src.texture = load(KIT)
	src.texture_region_size = Vector2i(64, 64)
	var size: Vector2i = Vector2i(src.texture.get_width(), src.texture.get_height()) / 64
	for y in size.y:
		for x in size.x:
			src.create_tile(Vector2i(x, y))
	ts.add_source(src, 0)
	layer.tile_set = ts
	layer.scale = Vector2.ONE / 4.0
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cliff.add_child(layer)
	var put := func(cell: Vector2i, slot: String, col: int, row: int) -> void:
		var s: Array = slots[slot]
		layer.set_cell(cell, 0, Vector2i(int(s[0]) + col, int(s[1]) + row))
	# 南面一行：西南角、loopW、石阶、loopE、东南角
	for r in 3:
		put.call(Vector2i(X0, LIP + r), "sw2", 0, r)
		put.call(Vector2i(X0 + 1, LIP + r), "sw2", 1, r)
		put.call(Vector2i(X1 - 1, LIP + r), "se2", 0, r)
		put.call(Vector2i(X1, LIP + r), "se2", 1, r)
		for i in 5:
			put.call(Vector2i(STAIR_X + i, LIP + r), "stair5", i, r)
	var lw := int(loops.loopW)
	for x in range(X0 + 2, STAIR_X):
		for r in 3: put.call(Vector2i(x, LIP + r), "loopW", (x - (X0 + 2)) % lw, r)
	var le := int(loops.loopE)
	for x in range(STAIR_X + 5, X1 - 1):
		for r in 3: put.call(Vector2i(x, LIP + r), "loopE", le - 1 - ((X1 - 2 - x) % le), r)
	# 东西侧边
	for y in range(TOP_Y, LIP):
		put.call(Vector2i(X0, y), "w1", 0, 0)
		put.call(Vector2i(X1, y), "e1", 0, 0)
	info["崖面格"] = layer.get_used_cells().size()
	# 北池：水格改圆（池塘水，石岸），地面的石岸图换成通用石岸 16 态件；地面过渡层在北池这块不画（它是按旧水格烘的）
	var ground: Node2D = m.get_node("地面")
	var data: TileMapLayer = ground.data_layer()
	var pond_i := Defs.find(Defs.GROUND, "pond")
	var river_i := Defs.find(Defs.GROUND, "river")
	var grass_i := Defs.find(Defs.GROUND, "grass")
	var bmeta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BANK_JSON))
	var wet := {}
	for k in bmeta.pond:
		for x in range(int(bmeta.pond[k][0]), int(bmeta.pond[k][1]) + 1): wet[Vector2i(x, int(k))] = true
	var changed := []
	for y in range(POND_BOX.position.y, POND_BOX.end.y):
		for x in range(POND_BOX.position.x, POND_BOX.end.x):
			var c := Vector2i(x, y)
			var was := Defs.index_of(data.get_cell_atlas_coords(c))
			var was_water: bool = Defs.GROUND[was].id in ["pond", "river"]
			var want := grass_i if was_water else was      # 只动水格和要变成水的格（框里的茶垄菜地 x50 原样留着）
			if wet.has(c):
				var inner := wet.has(c + UP) and wet.has(c + DOWN) and wet.has(c + LEFT) and wet.has(c + RIGHT)
				want = river_i if inner else pond_i
			if want == was: continue
			changed.append("%s%s" % ["深水" if want == river_i else ("浅水" if want == pond_i else "陆"), c])
			data.set_cell(c, 0, Defs.atlas_coords(want))
	info["北池改动的格"] = changed
	ground.stone_water_edge = load(BANK)
	ground.water_edge = load(MUD)
	ground.water_mask = load(MASK_EXT)
	ground.stone_water_mask = load(MASK_EXT)
	# 地图换季按节点上记的“春天原图”路径换（map_root.gd _season_swap），进图时记的是正式那几张，这里一起改成试做的，换季才不会换回去
	ground.set_meta("spring_water_mask", MASK_EXT)
	ground.set_meta("spring_water_edge", MUD)
	ground.rebuild()
	# 石阶下的灰石板格：石阶正下方三列（35～37，和南边土路同宽）改成土路，东边多出来的两列（38～39）改回草地
	var dirt_i := Defs.find(Defs.GROUND, "dirt")
	for y in range(LANDING_BOX.position.y, LANDING_BOX.end.y):
		for x in range(LANDING_BOX.position.x, LANDING_BOX.end.x):
			data.set_cell(Vector2i(x, y), 0, Defs.atlas_coords(dirt_i if x <= STAIR_X + 3 else grass_i))
	info["篱笆菜园"] = gardens_to_grass(m)
	ground.rebuild()
	info["换斜岸件的格"] = diag_banks(ground)
	info["烘焙岸"] = bake_banks(m)
	info["过渡层关掉"] = overlay_off(m)
	var smooth := ground.get_node_or_null("美术_地面过渡")
	if smooth != null and smooth.raw_mask != null:
		var img: Image = smooth.raw_mask.get_image()
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		for box in [POND_BOX.grow(1), LANDING_BOX.grow(1)]:
			for y in range(box.position.y, box.end.y):
				for x in range(box.position.x, box.end.x):
					var c := img.get_pixel(x, y)
					img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))      # A = 这格地面过渡层不画（它是按正式图烘的）
		smooth.raw_mask = ImageTexture.create_from_image(img)
		smooth._last = []
		# 水格上不再往上盖草（原来平滑后的草地边会伸进水格，盖住岸块），岸全交给岸块画
		(smooth.material as ShaderMaterial).set_shader_parameter("paint_over_water", false)
	var landing := Sprite2D.new()
	landing.name = "落脚石板"
	landing.texture = load(LANDING)
	landing.centered = false
	landing.scale = Vector2.ONE / 4.0
	landing.position = Vector2(STAIR_X + 1, LIP + 3) * T
	ground.add_child(landing)
	var sh := Node2D.new()
	sh.set_script(load("res://tools/art/map_grid/samples/cliff_foot_shadow.gd"))
	sh.name = "墙脚投影"
	sh.foot_y = (LIP + 3) * T
	sh.x0 = X0 * T + 3.0
	sh.x1 = (X1 + 1) * T - 2.0
	sh.east_top = TOP_Y * T
	var g: Array[Vector2] = [Vector2((STAIR_X + 1) * T, (STAIR_X + 4) * T)]
	sh.gaps = g
	ground.add_child(sh)
	# 石阶口一对石灯笼挪到台上第 20 行
	var moved := 0
	for o in m.get_node("摆设").get_children():
		if not (o is Sprite2D) or o.texture == null or not o.texture.resource_path.get_file().begins_with("lantern_stone"): continue
		var near_row := absf(o.position.y - 22.95 * T) <= 4.0 or absf(o.position.y - 20.95 * T) <= 4.0   # 正式图里去重叠可能把它们挪到第 20 行
		if not near_row or o.position.x < 33.0 * T or o.position.x > 41.0 * T: continue
		o.position = LANTERNS[moved] * T if moved < 2 else o.position
		moved += 1
	info["挪石灯笼"] = moved
	# 台地石壁占了第 21～23 行：原来摆在这几行草地上的草斑、小草、花草（正式图是草地）藏起来——按画面范围算，
	# 脚底在第 20 行、画面伸进草唇的深色草斑也算（主管指出草唇上那块方形暗斑就是 grass_dark_a 深色草斑）
	var cleared := []
	var wall := Rect2(Vector2(X0, LIP) * T, Vector2(X1 - X0 + 1, 3) * T)
	for lname in ["贴地", "摆设"]:
		for o in m.get_node(lname).get_children():
			if not (o is Sprite2D) or o.texture == null or not String(o.name).begins_with("美术_") or String(o.name).begins_with("美术_石垣"): continue
			if o.texture.resource_path.get_file().begins_with("lantern_stone"): continue
			var tl: Vector2 = o.position + (o.offset if not o.centered else -o.texture.get_size() / 2.0) * o.scale
			var rr := Rect2(tl, o.texture.get_size() * o.scale.abs())
			var foot := Vector2i((o.position / T).floor())
			var low: bool = foot.y >= LIP and foot.y <= LIP + 2 and foot.x >= X0 and foot.x <= X1
			var spill: bool = lname == "贴地" and rr.intersects(wall)
			if low or spill:
				o.visible = false
				cleared.append(o.texture.resource_path.get_file().get_basename())
	info["清掉石壁上的摆件"] = cleared
	return info


## 斜岸件：一个角的岸块，岸线穿出去的格边接的是对角搭档（斜着一格一阶）就换成直线版（岸块、水面遮罩的第 5、6 行）。
## 长方形的凸角、L 形的凹角两边接直岸，不换。地面每次重排都会排回 16 态，所以在最后一次 rebuild 之后调。
static func diag_banks(ground: Node2D) -> int:
	var layers: Dictionary = ground._layers
	var n := 0
	for pair in [["water", "shore", MUD], ["water_stone", "shore_stone", BANK]]:
		if not layers.has(pair[0]) or not layers.has(pair[1]): continue
		var wl: TileMapLayer = layers[pair[0]]
		var sl: TileMapLayer = layers[pair[1]]
		var wsrc := wl.tile_set.get_source(0) as TileSetAtlasSource
		var ssrc := sl.tile_set.get_source(0) as TileSetAtlasSource
		wsrc.texture = load(MASK_EXT)
		ssrc.texture = load(pair[2])
		for k in 8:
			var at := Vector2i(k % 4, 4 + k / 4)
			if not wsrc.has_tile(at):
				wsrc.create_tile(at)
				wsrc.get_tile_data(at, 0).material = wl.material
			if not ssrc.has_tile(at): ssrc.create_tile(at)
		var idx := func(c: Vector2i) -> int:
			if wl.get_cell_source_id(c) < 0: return 0
			var a := wl.get_cell_atlas_coords(c)
			return a.x + a.y * 4
		var todo := []
		for c in sl.get_used_cells():
			var i: int = idx.call(c)
			if not PARTNER.has(i): continue
			for d in EXITS[i]:
				if idx.call(c + d) == PARTNER[i]:
					todo.append([c, i])
					break
		for t in todo:
			var k: int = DIAG.find(t[1])
			var at := Vector2i(k % 4, 4 + k / 4)
			wl.set_cell(t[0], 0, at)
			sl.set_cell(t[0], 0, at)
		n += todo.size()
	return n


## 篱笆围的菜园：正式图在菜地上盖一层草皮（build_map_art.gd _fences 的“补地_草场”），还往外多铺一圈，边是一格一格的直线，
## 压在土路图块的圆角上就是 t12 桥东那个方角（关掉过渡层后还在）。试做范围里改成地面数据直接画草、草皮藏掉，交界只由地面图块画。
## 只改画面用的地面种类（菜地→草）；接正式图要另定（加一种“画成草的菜地”，或在布局里把围起来的菜园格改成草）。
static func gardens_to_grass(m: Node2D) -> Dictionary:
	var data: TileMapLayer = m.get_node("地面").data_layer()
	var soil_i := Defs.find(Defs.GROUND, "soil")
	var grass_i := Defs.find(Defs.GROUND, "grass")
	var hidden := 0
	var cells := 0
	var stack: Array = [m]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		stack.append_array(nd.get_children())
		if not String(nd.name).begins_with("美术_补地_草场") or nd.get("cells") == null: continue
		var inside := false
		for c in nd.cells:
			for r in TRIAL_AREAS:
				if r.has_point(Vector2i(c)): inside = true
		if not inside: continue
		nd.visible = false
		hidden += 1
		for c in nd.cells:
			var ci := Vector2i(c)
			if Defs.index_of(data.get_cell_atlas_coords(ci)) == soil_i:
				data.set_cell(ci, 0, Defs.atlas_coords(grass_i))
				cells += 1
	return {"藏草皮": hidden, "菜地改画草": cells}


static func overlay_off(m: Node2D) -> Dictionary:
	var ground: Node2D = m.get_node("地面")
	var smooth := ground.get_node_or_null("美术_地面过渡")
	var n := 0
	if smooth != null and smooth.raw_mask != null:
		var img: Image = smooth.raw_mask.get_image()
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var data: TileMapLayer = ground.data_layer()
		var stone_i := Defs.find(Defs.GROUND, "stone")
		for r in TRIAL_AREAS:
			for y in range(maxi(r.position.y, 0), mini(r.end.y, img.get_height())):
				for x in range(maxi(r.position.x, 0), mini(r.end.x, img.get_width())):
					if Defs.index_of(data.get_cell_atlas_coords(Vector2i(x, y))) == stone_i: continue
					var c := img.get_pixel(x, y)
					img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))      # A = 这格地面过渡层不画
					n += 1
		smooth.raw_mask = ImageTexture.create_from_image(img)
		smooth._last = []
	var hidden := 0
	for o in m.get_node("贴地").get_children():
		if not (o is Sprite2D) or o.texture == null: continue
		var f: String = o.texture.resource_path.get_file()
		var hit := false
		for k in EDGE_DECALS:
			if f.begins_with(k): hit = true
		if not hit: continue
		var c := Vector2i((o.position / T).floor())
		for r in TRIAL_AREAS:
			if r.has_point(c):
				o.visible = false
				hidden += 1
				break
	return {"格": n, "藏路边草沿": hidden}

## 换季（第三关四季版）：地图自己的换季（地面纹理、泥岸 water_edge、落脚石板这类单件图按同名换）之外，
## 台地崖面图集和石岸（stone_water_edge，地图换季不管它）照同名换；缺的照用春天的。崖套件换季会重建自己那一层，调完等两帧再藏一次。
static func season(m: Node2D, s: String) -> Dictionary:
	var r: Dictionary = m.set_season(s)
	var layer: TileMapLayer = m.get_node("高台").get_node_or_null("台地崖面")
	var kp := KIT.replace("/spring/", "/%s/" % s)
	if layer != null:
		(layer.tile_set.get_source(0) as TileSetAtlasSource).texture = load(kp if ResourceLoader.exists(kp) else KIT)
	var bp := BANK.replace("/spring/", "/%s/" % s)
	m.get_node("地面").stone_water_edge = load(bp if ResourceLoader.exists(bp) else BANK)
	r["台地"] = kp if ResourceLoader.exists(kp) else "照用春天"
	r["石岸"] = bp if ResourceLoader.exists(bp) else "照用春天"
	# 冬天（主管：雪地上露出绿色草斑、土路成了一片片橙色）：土路换湿泥色（春天土路纹理按亮度换成暗褐泥色，只换颜色），
	# 深色草斑没有冬天版，冬天藏掉；别的季节照常。没有冬天版的贴地件列出来备查。
	if s == "winter":
		m.get_node("地面").dirt_tex = load(WINTER_MUD)
	var no_winter := {}
	for o in m.get_node("贴地").get_children():
		if not (o is Sprite2D) or o.texture == null: continue
		var f: String = o.texture.resource_path
		if f.get_file().begins_with("grass_dark") or f.get_file().begins_with("lily_pads"):
			o.visible = s != "winter"
		elif s == "winter" and f.contains("/spring/") and not ResourceLoader.exists(f.replace("/spring/", "/winter/")):
			no_winter[f.get_file().get_basename()] = true
	if s == "winter": r["没有冬天版的贴地件"] = no_winter.keys()
	return r


static func hide_old_cliff(m: Node2D) -> void:
	var cliff: Node2D = m.get_node("高台")
	if cliff.get("_layer") != null: cliff._layer.visible = false


## 烘焙岸（bank_bake.py）：每个区域把它负责的水格周围的逐格水面、水岸、深水图块撤掉，换成一张水面遮罩（用地面的水面材质，水纹照世界坐标流）
## 和一张岸图，插在墙脚投影前面。岸图按季节同名放在 <季节>/，地图换季会自己换。
static func bake_banks(m: Node2D) -> Dictionary:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BANK_JSON))
	var ground: Node2D = m.get_node("地面")
	var layers: Dictionary = ground._layers
	var wmat: Material = layers.water.material if layers.has("water") else null
	var shadow := ground.get_node_or_null("墙脚投影")
	var info := {}
	for r in meta.regions:
		var cells := {}
		for c in r.cells: cells[Vector2i(int(c[0]), int(c[1]))] = true
		var erased := 0
		for lname in ["water", "water_stone", "shore", "shore_stone", "deep"]:
			if not layers.has(lname): continue
			var L: TileMapLayer = layers[lname]
			for dc in L.get_used_cells():
				for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:   # 显示格的四个角是这四个数据格
					if cells.has(dc + d):
						L.erase_cell(dc)
						erased += 1
						break
		var origin := Vector2(float(r.box[0]), float(r.box[1])) * T
		var made := []
		for kind in ["water", "bank"]:
			var sp := Sprite2D.new()
			sp.name = ("烘焙水面_" if kind == "water" else "烘焙岸_") + r.name
			sp.texture = load("res://assets/map_shop_street/spring/%s_%s.png" % [kind, r.name])
			sp.centered = false
			sp.scale = Vector2.ONE / 4.0
			sp.position = origin
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if kind == "water": sp.material = wmat
			ground.add_child(sp)
			made.append(sp)
		if shadow != null:
			for sp in made: ground.move_child(sp, shadow.get_index())
		info[r.name] = erased
	return info
