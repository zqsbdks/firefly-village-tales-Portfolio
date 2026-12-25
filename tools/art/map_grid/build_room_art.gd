extends SceneTree
## 村民室内的美术（2026-11-09；设计见 docs/history/室内设计说明.md，新格局见 art_work/npc_interiors_20261109/格局设计.md）。
## 读室内场景（scenes/room_*.tscn，build_graybox.gd 按布局生成），按布局 JSON 里 maps_interiors.py 写的房间和家具只加画面，
## 不改挡路和点位（挡路是布局的“L”格），存回同一个场景：
## - 墙地：每间的后墙墙带（墙顶 1 格 + 墙面 2 格，最上一排房间的墙顶在地图外）铺这间的墙面竖条，地面铺这间的地板（map_room.gd 按“房间”层画，
##   种类在 map_defs.gd 的 WALLPAPERS、INDOOR_FLOORS，还没画的是色块占位图）；竖墙、外墙和屋外画暗色，每间墙脚一道淡影子（art_room_shade.gd）；
## - 家具：有图的按脚底摆（摆设层，按脚底排前后）；还没画的用色块占位（art_placeholder.gd，同样的占地和位置）；
##   墙上的窗、挂件、地毯、楼梯画在贴地层。村民屋里的摆设都没有物品编号：不能拾取、破坏、移动。
## 素材：旧家具和店面件在 assets/map_interior/（prepare_room_art.gd 处理），风格多样化新家具装饰图名写 "sv:f01_04"（朝下）、"sv:f01_02_left"（带方向）、
## "sv:D16"（装饰），读 assets/map_interior/style_variety/（prepare_room_art.gd style 从 assets/items/style_variety/ 原样复制，那边不导入），
## 锚点照索引 assets/items/style_variety/index_furniture.json、index_decor.json。每格 64 源像素。
## 可以反复跑：先清掉上次加的“美术_”节点。检查：每块挡路的家具格都有东西盖住，不对就报出来。
## Godot_console --headless --path . --script res://tools/art/map_grid/build_room_art.gd [-- map=room_xxx]

const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const MapObject := preload("res://tools/art/map_format/map_object.gd")
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const Shade := preload("res://tools/art/map_grid/art_room_shade.gd")
const Placeholder := preload("res://tools/art/map_grid/art_placeholder.gd")
const Light := preload("res://tools/art/map_grid/art_room_light.gd")
const LAYOUTS := "res://tools/art/map_grid/layouts/"
const SCENES := "res://tools/art/map_grid/scenes/"
const ART := "res://assets/map_interior/"
const SV := "res://assets/map_interior/style_variety/"
const SV_INDEX := "res://assets/items/style_variety/"
const NPC := "res://assets/map_interior/npc/"
const T := 16.0
## 升级与修复建筑的室内（2026-11-10，布局在 maps_upgrade_rooms.py，素材在 assets/map_interior/upgrade/）也在这里摆。
## 2026-11-23 加主角家 0～3 级与二楼（home_lv0..3、home_2f）。
const HOME_ROOMS := ["home_lv0", "home_lv1", "home_lv2", "home_lv3", "home_2f"]
const UPGRADE_ROOMS := ["greenhouse", "barn", "barn_big", "temple_haiden", "temple_honden", "temple_treasury", "museum_1f", "museum_2f", "museum_aquarium", "bug_tower_1f", "bug_tower_2f", "bug_tower_3f", "bug_tower_4f", "bug_tower_5f", "bug_tower_6f", "bug_tower_7f", "bug_tower_8f", "bug_tower_9f", "bug_tower_10f", "home_lv0", "home_lv1", "home_lv2", "home_lv3", "home_2f"]  # 2026-11-13 加博物馆两层、斗虫塔十层；2026-11-23 加主角家

var _profile := {}
var _sizes := {}
var _tex := {}
var _sv_anchor := {}
var _problems := []
## 加密样板（2026-11-22）：这几张图加程序光影（art_room_light.gd：墙根暗带、接地影、白天窗光、夜里窗暗）、墙线加粗；
## 夜里的灯光晕走 room_lights.gd。用户认可后再推到其他室内。
const LIGHT_MAPS := ["room_asakura", "room_asakura_2f",
	"room_katayama", "room_grocery", "room_grocery_2f", "room_kuno", "room_kuze", "room_saegusa", "room_boat",   # 第一批推广
	"room_forester", "room_hamano", "room_mayor", "room_shared", "room_shared_2f", "room_takahashi", "room_takahashi_2f", "room_nomura", "room_nomura_2f",   # 第二批
	"room_kashiwagi", "room_kashiwagi_2f", "room_research", "room_research_2f", "room_bug_shop", "room_repair", "room_repair_2f", "room_dyework", "room_dyework_2f", "room_ranch", "room_ranch_2f",   # 第三批
	"room_restaurant", "room_restaurant_2f", "room_smithy", "room_smithy_2f", "room_carpenter", "room_clinic", "room_clinic_2f", "room_school", "room_school_2f", "room_office", "room_office_2f",   # 第四批
	"room_post", "room_hall", "room_shrine_office", "room_onsen_bath", "room_onsen_men_change", "room_onsen_men", "room_onsen_women_change", "room_onsen_women",   # 第五批
	"home_lv0", "home_lv1", "home_lv2", "home_lv3", "home_2f",   # 主角家新做法（2026-11-23）
	"room_vacant_tailor", "room_vacant_book", "room_vacant_book_2f", "room_vacant_puppet", "room_fruit_store", "room_ranch_barn", "room_hay_shed"]   # 2026-11-23 补做室内
var _npc := {}        ## 色块占位画好的图："图名|占位名" 或 "占位名" → npc/ 里的文件名（prepare_room_art.gd batch 写的 index.json）
var _npc_left := {}   ## 还是色块的占位名 → 个数


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): OS.kill(OS.get_process_id()))
	var only := []   ## map=<图名>[,<图名>…]：只重搭这几张（不写就全搭）
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="): only = Array(a.substr(4).split(","))
	for n in ["furniture", "decor"]:
		var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SV_INDEX + "index_%s.json" % n))
		for f in index.files:
			if f.use == "map": _sv_anchor[SV + String(f.file).get_file()] = Vector2(f.anchor_px[0], f.anchor_px[1])
	_load_npc()
	for f in DirAccess.get_files_at(LAYOUTS):
		if not f.ends_with(".json") or not (f.begins_with("room_") or f.get_basename() in UPGRADE_ROOMS): continue
		var id := f.get_basename()
		if not only.is_empty() and not id in only: continue
		_build(id)
	var left := 0
	for k in _npc_left: left += int(_npc_left[k])
	print("PLACEHOLDERS 还是色块的占位 %d 种 %d 个" % [_npc_left.size(), left])
	print("PROBLEMS %d %s" % [_problems.size(), JSON.stringify(_problems)])
	quit(0 if _problems.is_empty() else 1)


## 图名 → 文件：旧的在 assets/map_interior/，"sv:" 开头的是风格多样化的地图版。
func _path(name: String) -> String:
	if not name.begins_with("sv:"): return ART + name + ".png"
	var key := name.substr(3)
	if key.begins_with("D"): return SV + "%s_down_map.png" % key
	return SV + "%s_map.png" % (key if key.count("_") == 2 else key + "_down")


## 脚底在图里的位置（像素）：新素材照索引，旧的是底边正中。
func _anchor(name: String, tex: Texture2D) -> Vector2:
	if name.begins_with("sv:"): return _sv_anchor.get(_path(name), Vector2(roundi(tex.get_width() / 2.0), tex.get_height()))
	return Vector2(roundi(tex.get_width() / 2.0), tex.get_height())


## 村民室内物件（2026-11-10）：色块占位（ph、wph）同名的图画好了就换成图，位置、占地不动。
## 先按“这张图 + 名字”找（懒人沙发、儿童小床两家各画了一张），再只按名字找。
func _load_npc() -> void:
	if not FileAccess.file_exists(NPC + "index.json"): return
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NPC + "index.json"))
	var ids := index.keys()
	ids.sort()
	for id in ids:
		var use := String(index[id].use)
		if not (use.begins_with("ph:") or use.begins_with("wph:")): continue
		for room in use.get_slice(":", 1).split(","):
			_npc["room_%s|%s" % [room, index[id].name]] = id
		if not _npc.has(index[id].name): _npc[index[id].name] = id


func _npc_tex(id: String, label: String) -> Texture2D:
	var file := String(_npc.get(id + "|" + label, _npc.get(label, "")))
	var path := NPC + file + ".png"
	if file != "" and ResourceLoader.exists(path): return load(path)
	_npc_left[label] = int(_npc_left.get(label, 0)) + 1
	return null


func _t(name: String) -> Texture2D:
	if not _tex.has(name):
		var path := _path(name)
		_tex[name] = load(path) if ResourceLoader.exists(path) else null
		if _tex[name] == null: _problems.append("缺图 " + name)
	return _tex[name]


func _build(id: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUTS + id + ".json"))
	_profile.clear()
	_sizes.clear()
	if data.has("scale_profile"):
		_profile = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/%s.json" % data.scale_profile))
		for family in _profile.by_art:
			for art in _profile.by_art[family]:
				_sizes[art] = _profile.targets[family]
	if not data.has("rooms"):
		_problems.append("%s 的布局没有房间（重跑 maps_interiors.py）" % id)
		return
	var path := SCENES + id + ".tscn"
	var m: Node2D = load(path).instantiate()
	var W := int(data.size[0])
	var H := int(data.size[1])
	var rows: Array = data.rows
	# 清掉上次加的
	for layer in ["摆设", "贴地", "阴影"]:
		for c in m.get_node(layer).get_children():
			if String(c.name).begins_with("美术"): c.free()
	for n in ["室内", "美术_暗边", "美术_光影", "美术_灯光"]:
		if m.has_node(n): m.get_node(n).free()
	m.indoor = true
	m.weather = false
	# 温室苗床的耕地（2026-11-11 家园走查：原来没设干土、湿土贴图，耕出来是白的）：和正式农场同一套土。
	if id == "greenhouse":
		m.get_node("耕地").soil_dry_tex = load("res://assets/map_village_c/spring/soil_dry_tile.png")
		m.get_node("耕地").soil_wet_tex = load("res://assets/map_village_c/spring/soil_wet_tile.png")
	# 墙地：每种墙面、地板一个区（房间层最多 4 种墙、4 种地）
	var rooms_layer: TileMapLayer = m.get_node("房间")
	rooms_layer.clear()
	var walls := []
	var floors := []
	var styles := {}
	var open: Array[Rect2i] = []
	var floor_rects: Array[Rect2i] = []
	var room_at := {}
	for R in data.rooms:
		if not R.wall in walls: walls.append(R.wall)
		if not R.floor in floors: floors.append(R.floor)
		var wr := "wall_%d" % (walls.find(R.wall) + 1)
		var fr := "floor_%d" % (floors.find(R.floor) + 1)
		styles[wr] = R.wall
		styles[fr] = R.floor
		var rect := Rect2i(int(R.rect[0]), int(R.rect[1]), int(R.rect[2]), int(R.rect[3]))
		var beam := int(R.beam)
		for y in range(beam, rect.position.y):
			for x in range(rect.position.x, rect.end.x):
				rooms_layer.set_cell(Vector2i(x, y), 0, Defs.atlas_coords(Defs.find(Defs.ROOMS, wr)))
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				rooms_layer.set_cell(Vector2i(x, y), 0, Defs.atlas_coords(Defs.find(Defs.ROOMS, fr)))
				room_at[Vector2i(x, y)] = fr
		open.append(Rect2i(rect.position.x, beam, rect.size.x, rect.position.y - beam))
		open.append(rect)
		floor_rects.append(rect)
	# 门洞、大门那格铺旁边房间的地板
	var extra: Array = data.gaps.duplicate()
	var door := Vector2i(-1, -1)
	var door_mid := Vector2.ZERO   # 门口地垫放在门的正中（两格宽的门在两格中间）
	for e in data.exits:
		# 通到外面的大门；最下一排通往别的屋子的出口（汤屋更衣室、浴场的南口，2026-11-16）也算门口：铺地面、放门垫；
		# 排除上下楼楼梯口与馆内拱门；主角家楼梯不算门口地垫
		if String(e.get("text", "")) in ["上楼", "下楼"] or String(e.to) == "museum_aquarium" or String(e.to) in ["home", "home_2f"]: continue
		if not String(e.to).begins_with("room_") or int(e.at[1]) == int(data.size[1]) - 1 or e.get("arrive_name", "") == "进门":
			door = Vector2i(int(e.at[0]), int(e.at[1]))
			door_mid = Vector2(float(e.at[0]) + float(e.size[0]) / 2.0, float(e.at[1]) + 0.5)
			extra.append([door.x, door.y])
	if id == "home_2f":
		# 二楼南沿是阳台远景与栏杆：露出最南一排，不画暗边
		open.append(Rect2i(1, H - 1, W - 2, 1))
	for g in extra:
		var c := Vector2i(int(g[0]), int(g[1]))
		var fr := ""
		for k in [1, 2, 3, -1]:
			if room_at.has(c + Vector2i(0, k)): fr = room_at[c + Vector2i(0, k)]; break
		if fr == "":
			for d in [Vector2i.LEFT, Vector2i.RIGHT]:
				if room_at.has(c + d): fr = room_at[c + d]; break
		if fr != "":
			rooms_layer.set_cell(c, 0, Defs.atlas_coords(Defs.find(Defs.ROOMS, fr)))
		open.append(Rect2i(c, Vector2i.ONE))
	m.room_styles = styles
	var room := Node2D.new()
	room.name = "室内"
	room.set_script(load("res://tools/art/map_format/map_room.gd"))
	m.add_child(room)
	m.move_child(room, 1)
	var shade := Node2D.new()
	shade.name = "美术_暗边"
	shade.set_script(Shade)
	shade.size = Vector2i(W, H)
	shade.open = open
	shade.rooms = floor_rects
	if not _profile.is_empty():
		# 两户样板的改写层已经逐格列出家具占地。
		m.decor_rules = false
		shade.trim = load("res://assets/map_format/interior/wall_boards.png")
		m.set_meta("door_front", Vector2(_profile.door_front[0], _profile.door_front[1]) * T)
		m.set_meta("door_side", Vector2(_profile.door_side[0], _profile.door_side[1]) * T)
	shade.door = door
	m.add_child(shade)
	m.move_child(shade, 2)
	# 灰盒色块全部透明（格子线、名字去掉）
	var view: Node2D = m.get_node("灰盒")
	var palette := {}
	for code in data.codes:
		palette[String(code).unicode_at(0)] = Color(0, 0, 0, 0)
	view.palette = palette
	view.labels = []
	view.dashed = []
	view.grid = false
	# 家具、挂件、楼梯
	var objects: Node2D = m.get_node("摆设")
	var flat: Node2D = m.get_node("贴地")
	var covered := {}
	var feet: Array[Rect2i] = []
	var windows := PackedVector3Array()
	var panes: Array[Rect2] = []
	for it in data.furniture:
		match String(it[0]):
			"f", "ph":
				var x0 := int(it[2])
				var y0 := int(it[3])
				var w := int(it[4])
				var h := int(it[5])
				var foot := Vector2((x0 + w / 2.0) * T, (y0 + h) * T - 0.5)
				if it[0] == "f":
					var tex := _t(it[1])
					if tex == null: continue
					var piece := _object(objects, tex, foot, it[1])
					if String(it[1]) == "iv/butsudan_grandparents":
						var fx := Node2D.new()
						fx.name = "祭坛分件"
						fx.set_script(load("res://ui/clear_farm/butsudan_fx.gd"))
						piece.add_child(fx)
					# 课桌收椅时仍露出桌面。排序脚点和拉椅配对留在原格。
					if it.size() > 6: piece.offset.y -= float(it[6]) * T / piece.scale.y
					if not _profile.is_empty():
						piece.set_meta("seat_cells", Rect2i(x0, y0, w, h))
					feet.append(Rect2i(x0, y0, w, h))
				else:
					var tex := _npc_tex(id, String(it[1]))
					if tex != null: _object(objects, tex, foot, String(it[1]))
					else: _placeholder(objects, foot, String(it[1]), String(it[6]), Vector2i(w, h))
				for yy in range(y0, y0 + h):
					for xx in range(x0, x0 + w):
						covered[Vector2i(xx, yy)] = true
			"stair":
				# 楼梯（2026-11-11 主管定）：复用自己家的楼梯图（upgrade/home_stairs_up、home_stairs_down），脚底在楼梯格下沿正中，
				# 和原来的色块占位同一位置；图不在才画色块。只是画面，挡路和上下楼的出口不变。
				var stair_name := "upgrade/home_stairs_%s" % ("down" if String(it[1]) == "下楼" else "up")
				if it.size() > 6: stair_name = String(it[6])  # 指定了楼梯图（2026-11-13 斗虫塔）
				var stair_h := int(it[5]) if id in HOME_ROOMS else 1
				var stair_foot := Vector2((int(it[2]) + int(it[4]) / 2.0) * T, (int(it[3]) + stair_h) * T)
				if _t(stair_name) != null: _object(flat, _t(stair_name), stair_foot, stair_name)
				else: _placeholder(flat, stair_foot, String(it[1]), "楼梯", Vector2i(int(it[4]), 1))
			"p":
				if _t(it[1]) != null:
					var piece := _object(objects, _t(it[1]), Vector2(it[2], it[3]) * T, it[1])
					if not _profile.is_empty() and String(it[1]).begins_with("seating/"):
						# 桌边凳不挡路，坐点和前挡仍需使用实景缩放。
						var cell := Vector2i(floori(piece.position.x / T), floori((piece.position.y - 1.0) / T))
						piece.set_meta("seat_cells", Rect2i(cell, Vector2i.ONE))
					if it.size() > 4:   # 摆在椅面上的小东西（靠垫、收音机）：画在原处，排前后按第 5 项（比椅子脚底靠前一点）
						var lift := (float(it[4]) - float(it[3])) * T
						piece.position.y += lift
						piece.offset.y -= lift / piece.scale.y
			"cell":
				# 一格里摆几件拆开的小件（maps_interiors.py 的 group）：这格挡路，画面是后面那几件 "p"
				for yy in range(int(it[3]), int(it[3]) + int(it[5])):
					for xx in range(int(it[2]), int(it[2]) + int(it[4])):
						covered[Vector2i(xx, yy)] = true
			"on":
				var tex := _t(it[1])
				var base := _t(it[2])
				if tex == null or base == null: continue
				var s := _object(objects, tex, Vector2(float(it[3]) * T, float(it[4]) * T - 0.25), it[1])
				# 摆在下面那件的顶上：往上挪那件的高度（扣掉顶面边沿 3 单位）
				var lift := float(it[5]) if it.size() > 5 else _anchor(it[2], base).y * _scale_for(it[2], base).y - 3.0
				s.offset.y -= lift / s.scale.y
			"w":
				var tex := _t(it[1])
				if tex == null: continue
				var hung := _flat(flat, tex, Vector2(float(it[2]) * T, float(it[3]) * T), it[1], true)
				if String(it[1]).contains("window"):
					var used := Rect2(tex.get_image().get_used_rect())
					panes.append(Rect2(hung.position + (hung.offset + used.position) * hung.scale, used.size * hung.scale))
					var col := floori(float(it[2]))
					var base_y := 9999
					for r in floor_rects:
						if col >= r.position.x and col < r.end.x and r.position.y >= float(it[3]) - 0.01: base_y = mini(base_y, r.position.y)
					var width: float = float(_sizes[it[1]][0]) if _sizes.has(it[1]) else 1.5
					if base_y < 9999: windows.append(Vector3(float(it[2]) * T, base_y * T, width * T * 0.9))
			"wph":
				var tex := _npc_tex(id, String(it[1]))
				if tex != null:
					_flat(flat, tex, Vector2(float(it[2]) * T, float(it[3]) * T), String(it[1]), true)
					continue
				var n := _placeholder(flat, Vector2(float(it[2]) * T, float(it[3]) * T).round(), String(it[1]), String(it[6]), Vector2i.ONE)
				n.wall = true
				n.wall_size = Vector2(float(it[4]), float(it[5]))
			"r":
				var tex := _t(it[1])
				if tex == null: continue
				_flat(flat, tex, Vector2(float(it[2]) * T, float(it[3]) * T), it[1], false)
	# 门口地垫
	if door.x >= 0 and _t("doormat") != null: _flat(flat, _t("doormat"), door_mid * T, "门口地垫", false)
	# 主角家二楼阳台远景与栏杆（2026-11-23）
	if id == "home_2f":
		var view_tex := _t("upgrade/balcony_view_3")
		if view_tex != null:
			var seg_w := float(view_tex.get_width()) / 4.0
			var x0 := T
			var x_end := float(W - 1) * T
			var idx := 0
			while x0 < x_end:
				var w_cur := minf(seg_w, x_end - x0)
				var sp := Sprite2D.new()
				sp.name = "美术_阳台远景_%d" % idx
				sp.texture = view_tex
				sp.centered = false
				sp.region_enabled = true
				sp.region_rect = Rect2(0, 0, w_cur * 4.0, view_tex.get_height())
				sp.scale = Vector2(0.25, 0.25)
				sp.position = Vector2(x0, float(H - 1) * T)
				flat.add_child(sp)
				x0 += seg_w
				idx += 1
		var rail_tex := _t("upgrade/home_rail")
		if rail_tex != null:
			var seg_w := float(rail_tex.get_width()) / 4.0
			var x0 := T
			var x_end := float(W - 1) * T
			var idx := 0
			while x0 < x_end:
				var w_cur := minf(seg_w, x_end - x0)
				var sp := Sprite2D.new()
				sp.set_script(MapObject)
				sp.name = "美术_阳台栏杆_%d" % idx
				sp.texture = rail_tex
				sp.centered = false
				sp.region_enabled = true
				sp.region_rect = Rect2(0, 0, w_cur * 4.0, rail_tex.get_height())
				sp.scale = Vector2(0.25, 0.25)
				sp.offset = Vector2(0, -rail_tex.get_height())
				sp.position = Vector2(x0, float(H) * T)
				objects.add_child(sp)
				x0 += seg_w
				idx += 1
	if id in LIGHT_MAPS:
		shade.trim_width = 7.5
		shade.trim_kit = "res://assets/map_interior/extra/trim/"   # 墙边木作收边件（2026-11-23 朝仓家试过、主管同意后推到全部有光影的室内）
		shade.bake()   # 建图时录好画法清单，运行时照单画（2026-11-23 卡顿修复）
		var under := Node2D.new()
		under.name = "美术_光影"
		under.set_script(Light)
		under.rooms = floor_rects
		under.feet = feet
		under.windows = windows
		under.panes = panes
		m.add_child(under)
		m.move_child(under, flat.get_index() + 1)
	# 检查：家具格（柜台“=”、家具“L”）都要有东西盖住
	for y in H:
		for x in W:
			if rows[y][x] in ["=", "L"] and not covered.has(Vector2i(x, y)):
				_problems.append("%s 的家具格 (%d,%d) 没摆东西" % [id, x, y])
	print(Builder.save(m, path))
	m.free()


## 两户按非透明像素外框计格。其他布局沿用每世界单位四源像素。
func _scale_for(art: String, tex: Texture2D) -> Vector2:
	if _profile.is_empty(): return Vector2.ONE / 4.0
	if art.begins_with("iv/") and not _sizes.has(art): return Vector2.ONE / 4.0   # 第二批素材（2026-11-22）按每格 64 源像素原尺寸画
	if _sizes.has(art):
		var target: Array = _sizes[art]
		var pixels := Vector2(tex.get_image().get_used_rect().size)
		return Vector2(target[0], target[1]) * T / pixels
	return Vector2.ONE * float(_profile.multipliers.get(art, _profile.default_multiplier)) / 4.0


func _object(parent: Node2D, tex: Texture2D, foot: Vector2, name: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.set_script(MapObject)
	s.name = "美术_%s_%d" % [name.replace(":", "_"), parent.get_child_count()]
	s.texture = tex
	s.centered = false
	s.scale = _scale_for(name, tex)
	s.offset = -_anchor(name, tex)
	s.position = foot
	parent.add_child(s)
	return s


## 还没画的：色块占位（art_placeholder.gd），position 是脚底（墙上的是底边正中）。
func _placeholder(parent: Node2D, foot: Vector2, label: String, kind: String, cells: Vector2i) -> Node2D:
	var n := Node2D.new()
	n.set_script(Placeholder)
	n.name = "美术_占位_%s_%d" % [label, parent.get_child_count()]
	n.cells = cells
	n.kind = kind
	n.label = label
	n.position = foot
	parent.add_child(n)
	return n


## 贴地层的单件：墙上挂的按底边中点，地上平放的按中心。
func _flat(parent: Node2D, tex: Texture2D, at: Vector2, name: String, bottom: bool) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = "美术_%s_%d" % [name.replace(":", "_"), parent.get_child_count()]
	s.texture = tex
	s.centered = false
	s.scale = _scale_for(name, tex)
	s.offset = Vector2(-roundi(tex.get_width() / 2.0), -tex.get_height() if bottom else -roundi(tex.get_height() / 2.0))
	s.position = at.round()
	parent.add_child(s)
	return s
