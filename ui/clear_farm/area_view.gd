extends Node2D
## Pixel-block placeholder for a non-farm area (ground, plaza, buildings, trees, exit
## signs). Replaced by real map art later; geometry comes from runtime/clear_world.gd.
const World = preload("res://runtime/clear_world.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const HomeLayout = preload("res://runtime/home_layout.gd")
const Config = preload("res://runtime/game_config.gd")
const FurnitureSwitch = preload("res://runtime/furniture_switch.gd")
const MapEnv = preload("res://tools/art/map_format/map_env.gd")
const GlowTex = preload("res://ui/clear_farm/glow_tex.gd")
const LightKit = preload("res://tools/art/map_format/light_kit.gd")
var area_id = ""
var font: Font
var decor := {} ## 自己家的墙纸、地板与室内装饰（色块占位）
var ground_node: Node2D
## 人走到树冠、屋顶、大件后面时把它们调成半透明（星露谷的做法）：[节点, 画面范围（世界坐标）, 淡到多少]。2026-11-11 起自己家的高家具、灶台登记在这里（_sync_props）。
var occluders: Array = []

func fade_behind(p: Vector2, delta: float) -> void:
	# 房子升级后家里的格局变了（home_layout.gd），回到家里时重画墙和地板。
	if area_id in ["home", HomeLayout.UPSTAIRS] and ground_node != null and World.home_level != _home_level_drawn: ground_node.queue_redraw()
	if area_id in ["home", HomeLayout.UPSTAIRS]:
		if FurnitureSwitch.dark(MapEnv.minute) != _dark: set_switches(switches)
		if glow_node == null:
			glow_node = Node2D.new()
			glow_node.name = "FurnitureGlow"
			glow_node.z_index = 40
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			glow_node.material = m
			glow_node.draw.connect(_draw_glow)
			add_child(glow_node)
		if _glows_dirty:
			_glows_dirty = false
			_glows = glows()
			glow_node.queue_redraw()
			_sync_lights()
		_lights_frame = Engine.get_process_frames()
		if not _lights_on and not _lights.is_empty(): _set_lights(true)
		if not _glows.is_empty():
			_glow_t += delta
			if _glows.any(func(g): return g.kind == "fire") and not MapEnv.reduced:
				glow_node.queue_redraw()
				for i in _lights.size():
					var g: Dictionary = _glows[i]
					if g.kind == "fire": _lights[i].energy = _light_energy * LightKit.flicker(_glow_t, g.at.x * 0.37 + g.at.y)   # 照亮的范围跟着火苗跳
	var body := p - Vector2(0, 14)
	for item in occluders:
		var node: Node2D = item[0]
		var target: float = item[2] if (item[1] as Rect2).has_point(body) and p.y < node.position.y - 2.0 else 1.0
		if node.modulate.a != target: node.modulate.a = move_toward(node.modulate.a, target, delta * 3.0)
var _home_level_drawn := -1
## 配偶房的摆设（2026-11-09，开发定·暂定，色块占位；会话 view().spouse_room 给出：[{name, color, rect: [x, y, 宽, 深]}]）。
var spouse_room: Array = []
func set_spouse_room(value: Array) -> void:
	if spouse_room == value: return
	spouse_room = value.duplicate(true)
	if ground_node != null and area_id == "home": ground_node.queue_redraw()

## 拿在手上的家具（2026-11-11 主管定）：要摆的位置画占地框（能摆绿、不能摆红），家具图半透明画在那里。
## {rect: Rect2i 格子, ok: bool, value: 家具（转向的带“@方向”）}；空字典不画。
var ghost := {}
var ghost_node: Node2D
func set_ghost(value: Dictionary) -> void:
	if ghost == value: return
	ghost = value.duplicate()
	if ghost_node == null:
		ghost_node = Node2D.new()
		ghost_node.name = "Ghost"
		ghost_node.z_index = 50
		ghost_node.draw.connect(_draw_ghost)
		add_child(ghost_node)
	ghost_node.queue_redraw()

func _draw_ghost() -> void:
	if ghost.is_empty(): return
	var cells: Rect2i = ghost.rect
	var r := Rect2(Vector2(cells.position) * 16.0, Vector2(cells.size) * 16.0)
	var color := Color(0.35, 0.85, 0.45) if ghost.get("ok", false) else Color(0.95, 0.35, 0.3)
	ghost_node.draw_rect(r, Color(color, 0.28))
	ghost_node.draw_rect(r, Color(color, 0.9), false, 1.0)
	var value := str(ghost.get("value", ""))
	var tex := _decor_tex({"id": Config.decor_item(value), "value": value})
	if tex == null: return
	var s := Vector2(tex.get_width(), tex.get_height()) / 4.0
	var foot := Vector2(r.get_center().x, r.end.y)
	match Config.decor_kind(value):
		"wall": foot = Vector2(r.get_center().x, r.position.y - 6)
		"rug": foot = r.get_center() + Vector2(0, tex.get_height() / 8.0)
		"top": foot = r.get_center() + Vector2(0, 2)
	ghost_node.draw_texture_rect(tex, Rect2(foot - Vector2(s.x / 2.0, s.y), s), false, Color(1, 1, 1, 0.6))

## 厨房里装了哪些厨具（会话 view().kitchen.cookware）：没装烤箱、甜品台时那块画空台面（2026-11-11）。
var cookware: Array = []
func set_kitchen(value: Array) -> void:
	if cookware == value: return
	cookware = value.duplicate()
	if ground_node != null and area_id == "home": ground_node.queue_redraw()

## 家具开关（2026-11-16，runtime/furniture_switch.gd）：键是“区域:家具格子键”，墙上电视是“tv”；值 1／0 或留声机曲子。
## 电视、收音机开着没有只在界面里（farm.gd 并进来），别的来自存档 furniture_on。
var switches := {}
var _dark := false
var glow_node: Node2D
var _glow_t := 0.0
var _glows := []  ## 正在发光的（开关、家具、天黑天亮变了才重算）
## 屋里开着的灯、火的点光源（一件一个，和 _glows 同顺序）。只在这层是当前地图时开着：别的图在同一画布上，
## 点光源不管父节点透明不透明都会照，离开这层的下一帧就关掉（_process）。
var _lights: Array = []
var _lights_on := false
var _lights_frame := -10
var _light_energy := 1.0
func _sync_lights() -> void:
	for l in _lights: l.queue_free()
	_lights.clear()
	var r: Dictionary = FurnitureSwitch.rules()
	_light_energy = float(r.get("home_light_energy", 1.1))
	for g in _glows:
		var l := PointLight2D.new()
		l.texture = LightKit.light_texture()
		l.texture_scale = float(g.r) * float(r.get("home_light_scale", 2.4)) * 2.0 / float(l.texture.get_width())
		l.color = Color(str(g.color))
		l.energy = _light_energy
		l.position = g.at
		l.enabled = _lights_on
		add_child(l)
		_lights.append(l)
func _set_lights(on: bool) -> void:
	_lights_on = on
	for l in _lights: l.enabled = on
func _process(_delta: float) -> void:
	if _lights_on and Engine.get_process_frames() - _lights_frame > 1: _set_lights(false)
var _glows_dirty := true
func set_switches(value: Dictionary) -> void:
	var dark := FurnitureSwitch.dark(MapEnv.minute)
	if switches == value and dark == _dark: return
	switches = value.duplicate()
	_dark = dark
	_glows_dirty = true
	if ground_node != null and area_id in ["home", HomeLayout.UPSTAIRS]: ground_node.queue_redraw()
	if glow_node != null: glow_node.queue_redraw()

func _switch_key(p: Dictionary) -> String: return "%s:%s" % [area_id, str(p.get("key", ""))]
func _switch_on(p: Dictionary) -> bool:
	if FurnitureSwitch.kind(str(p.id)) in ["tv", "radio"]: return bool(switches.get(_switch_key(p), false))
	return FurnitureSwitch.is_on(switches, _switch_key(p), str(p.id))

## 开着、在发光的家具画光晕（加亮混合，盖在家具上面）：灯天黑才亮，火、被炉点着就亮。火光一跳一跳。
func _draw_glow() -> void:
	if not area_id in ["home", HomeLayout.UPSTAIRS]: return
	var t := get_tree().get_first_node_in_group("day_tint") if is_inside_tree() else null
	var boost := Color(1, 1, 1)
	if t != null and t is CanvasItem: boost = Color(1.0 / maxf(t.color.r, 0.3), 1.0 / maxf(t.color.g, 0.3), 1.0 / maxf(t.color.b, 0.3))
	for g in _glows:
		var c := Color(str(g.color))
		var fire := str(g.kind) == "fire"
		var seed_ := float(g.at.x) * 0.37 + float(g.at.y)
		var f := LightKit.flicker(_glow_t, seed_) if fire else 1.0
		# 屋里地板本来就亮，光晕淡一些（强度 0.45），不然叠成一团白
		# 照亮周围靠点光源（_sync_lights），这里只画灯泡、火苗处一小团淡光；火再叠一层跳动的火苗（2026-11-17）
		GlowTex.draw(glow_node, g.at, float(g.r) * 0.6 * (0.9 + 0.12 * f), Color(c.r * boost.r, c.g * boost.g, c.b * boost.b), 0.35 * f)
		if fire:
			var s := float(g.r) * 0.22
			LightKit.flame(glow_node, g.at + Vector2(0, s * 0.35), s, _glow_t, seed_, boost, 0.8)

## 正在发光的家具：[{at 世界坐标, r, color, kind}]。
func glows() -> Array:
	var out: Array = []
	var pieces: Array = Config.decor_pieces(decor.get(area_id, {}))
	for p in pieces:
		var rule := FurnitureSwitch.rule(str(p.id))
		if rule.is_empty() or not rule.get("glow") is Dictionary: continue
		if not FurnitureSwitch.lit(str(p.id), _switch_on(p), MapEnv.minute): continue
		var rect := Rect2(Vector2(p.rect.position) * 16, Vector2(p.rect.size) * 16)
		var foot := Vector2(rect.get_center().x, rect.end.y)
		match str(p.kind):
			"wall": foot = Vector2(rect.get_center().x, rect.position.y - 6)
			"top": foot = rect.get_center() + Vector2(0, 2)
			"rug": foot = rect.get_center()
		var at: Array = rule.glow.get("at", [0, -10])
		var offset := Vector2(float(at[0]),float(at[1]))
		var model := Ruler.device_model(Config.Catalog.key_of(str(p.id)))
		if model!="":
			var tex := _decor_tex(p)
			if tex!=null: offset *= Ruler.texture_scale(tex,model)*4.0
		out.append({"at": foot + offset, "r": float(rule.glow.get("r", 30)), "color": str(rule.glow.get("color", "ffd88a")), "kind": FurnitureSwitch.kind(str(p.id))})
	return out

func set_decor(value: Dictionary) -> void:
	if decor == value: return
	decor = value.duplicate(true)
	_glows_dirty = true
	if ground_node != null: ground_node.queue_redraw()

func build(id: String, label_font: Font) -> void:
	area_id = id
	font = label_font
	y_sort_enabled = true
	var ground = Node2D.new()
	ground.name = "Ground"
	ground.z_index = -10
	ground.draw.connect(_draw_ground.bind(ground))
	add_child(ground)
	ground_node = ground
	var spec = World.spec(id)
	for building in spec.buildings:
		var rect = Rect2(building.rect[0],building.rect[1],building.rect[2],building.rect[3])
		var node = Node2D.new()
		node.position = Vector2(rect.position.x,rect.end.y)
		node.draw.connect(_draw_building.bind(node,rect.size,Color(str(building.color)),str(building.name)))
		add_child(node)
	var trees = spec.get("trees",[])
	for index in trees.size():
		var tree = trees[index]
		var node = Node2D.new()
		node.name = "Tree_%d" % index
		node.position = Vector2(tree[0],tree[1])
		node.draw.connect(_draw_tree.bind(node))
		add_child(node)

## 自己家（2026-11-09 换美术，docs/history/室内设计说明.md）：墙三格高（地图外多画一排，同村民屋里），按玩家选的墙纸、地板画贴图；
## 墙上的电视、玩家摆的家具用家具母版缩的图（assets/map_interior/），对不上图的家具照旧画色块和名字。屋外画暗色。
const HOME_WALLS := {"": "wall_earth", "wall_white": "wall_white", "wall_bamboo": "wallpaper_bamboo", "wall_sakura": "wall_sakura"}
const HOME_FLOORS := {"": "floor_wood_light", "floor_wood": "floor_wood_light", "floor_stone": "floor_slate", "floor_tatami": "floor_tatami_mat"}
const HOME_DECOR_ART := {"decor_table": "f_dtable", "decor_chair": "f_dchair", "decor_bed": "f_bed", "decor_shelf": "f_shelf_wide",
	"decor_rug": "f_rug_round", "decor_plant": "f_rubberplant", "decor_lamp": "f_lamp", "decor_bug_frame": "f_bugframe",
	"decor_village_painting": "f_painting_wide", "decor_memorial_clock": "f_grandclock",
	"decor_storage": "upgrade/decor_storage", "decor_workbench": "upgrade/decor_workbench"}
## 升级与修复建筑室内的素材（2026-11-10，tools/art/upgrade_rooms/slice_upgrade_art.gd 切进 assets/map_interior/upgrade/）：
## 灶台各级、烤箱、甜品台、楼梯、阳台栏杆、配偶房摆设；图没到的照旧画色块。
const HOME_UPGRADE_ART := "res://assets/map_interior/upgrade/%s.png"
## 格局里各种地面借用现成的地板图（土间、浴室白瓷砖、榻榻米、阳台深色木板）；n 新木地板照玩家选的地板提亮一点。
const HOME_FLOOR_ART := {"e": "floor_doma", "b": "floor_tile_white", "t": "floor_tatami_mat", "y": "floor_wood_dark"}
## 平放在地上的（地毯）按格子中心画，其余按脚底（格子下沿正中）。
const HOME_FLAT := ["decor_rug"]
const HOME_VOID := Color(0.075, 0.06, 0.055)
## 格局里的隔墙、各种地面的色块（2026-11-09，正式美术以后换）：e 土间、b 浴室、t 榻榻米、y 阳台、n 新木（老木地板上提亮一点）。
const HOME_PARTITION := Color("5a4636")
const HOME_FLOOR_TINT := {"e": Color("b9a27e"), "b": Color("a8c3cb"), "t": Color(0.81, 0.81, 0.58, 0.85), "y": Color("d8c39a"), "n": Color(1, 1, 1, 0.12)}
var _home_tex := {}

func _home_art(path: String) -> Texture2D:
	if not _home_tex.has(path): _home_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _home_tex[path]

## 换上的墙纸、地板画哪张图（2026-11-11 家园走查）：物品表有 20 种墙纸、20 种地板，原来只对上上面 4 种，别的换上画面不变。
## 先查 HOME_WALLS / HOME_FLOORS，再找 assets/map_format/interior/home_<编号>.png（prepare_room_art.gd 的 strip、floors 从物品贴图做），都没有画默认的。
func style_art(slot: String) -> String:
	var id := str(decor.get(slot, ""))
	var table: Dictionary = HOME_WALLS if slot == "wall" else HOME_FLOORS
	var name := str(table.get(id, ""))
	if name == "" and id != "" and ResourceLoader.exists("res://assets/map_format/interior/home_%s.png" % id): name = "home_" + id
	if name == "": name = str(table[""])
	return "res://assets/map_format/interior/%s.png" % name

const Ruler = preload("res://ui/components/outdoor_scale.gd")
const RoomWall = preload("res://tools/art/map_format/map_room.gd")

func _wall_column(base: Texture2D, x: int) -> Texture2D:
	return _home_art(RoomWall.column_path(base.resource_path, area_id, floori(x / 16.0)))

func _style_tex(slot: String) -> Texture2D:
	return _home_art(style_art(slot))

func _draw_home(node: Node2D, spec: Dictionary) -> void:
	var level: int = World.home_level
	_home_level_drawn = level
	var tiles := HomeLayout.size(level, area_id)
	var b: Array = spec.bounds
	var floor_rect = Rect2(b[0],b[1],b[2],b[3])
	var wall_tex = _style_tex("wall")
	var floor_tex = _style_tex("floor")
	node.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	node.draw_rect(Rect2(-400,-400,size_px().x+800,size_px().y+800),HOME_VOID)
	# 贴图每格 64 像素：按 1/4 缩画，地板按世界坐标平铺（2 格一循环），墙一列列竖条（墙顶在地图外一排）。
	node.draw_set_transform(Vector2.ZERO,0.0,Vector2(0.25,0.25))
	if floor_tex != null: node.draw_texture_rect(floor_tex,Rect2(floor_rect.position*4.0,floor_rect.size*4.0),true)
	if wall_tex != null:
		for x in range(int(b[0]),int(b[0]+b[2]),16): node.draw_texture_rect(_wall_column(wall_tex, x),Rect2(x*4,-64,64,192),false)
	node.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
	if floor_tex == null: node.draw_rect(floor_rect,Color(str(Config.HOME_DEFAULT.floor)))
	# 格局（2026-11-09，home_layout.gd）：土间、浴室、榻榻米、阳台的地面，屋里的隔墙、灶台、楼梯先画色块（正式美术以后画）。
	for y in tiles.y:
		for x in tiles.x:
			var c := Vector2i(x, y)
			var r := Rect2(Vector2(c) * 16.0, Vector2(16, 16))
			if HomeLayout.cell(level, area_id, c) == "#":
				# 朝南的隔墙墙面跟人排前后（home_props）；这里只画竖隔墙的墙顶。
				# 2026-11-15 换成画好的木梁顶面 partition_top_<1～3>（竖直无缝，一格一块往下接；按房子等级取，1 最浅 3 最深），没图才画色块
				var top_tex = _home_art(HOME_UPGRADE_ART % ("partition_top_%d" % clampi(level, 1, 3)))
				if floor_rect.has_point(r.get_center()) and not _is_face(level, c):
					if top_tex != null: node.draw_texture_rect(top_tex, r, false)
					else: node.draw_rect(r, HOME_PARTITION)
				continue
			var kind := HomeLayout.floor_kind(level, area_id, c)
			var kind_tex = _home_art("res://assets/map_format/interior/%s.png" % HOME_FLOOR_ART[kind]) if HOME_FLOOR_ART.has(kind) else null
			# 地板图 128 像素 2 格一循环：按格子在世界里的位置取那四分之一块
			if kind_tex != null: node.draw_texture_rect_region(kind_tex, r, Rect2((x % 2) * 64, (y % 2) * 64, 64, 64))
			elif HOME_FLOOR_TINT.has(kind): node.draw_rect(r, HOME_FLOOR_TINT[kind])
	var stairs := HomeLayout.stairs_rect(level, area_id)
	var stairs_tex = _home_art(HOME_UPGRADE_ART % ("home_stairs_down" if area_id == HomeLayout.UPSTAIRS else "home_stairs_up")) if stairs.has_area() else null
	if stairs_tex != null: _draw_foot(node, stairs_tex, Vector2(stairs.get_center().x, stairs.end.y))
	elif stairs.has_area():
		node.draw_rect(stairs, Color("a07850"))
		for i in range(1, 4): node.draw_rect(Rect2(stairs.position + Vector2(0, stairs.size.y * i / 4.0), Vector2(stairs.size.x, 1)), Color("6e4a32"))
		node.draw_string(font, stairs.position + Vector2(2, 10), preload("res://runtime/localization.gd").t("ui.area.stairs"), HORIZONTAL_ALIGNMENT_LEFT, stairs.size.x - 2, 7, Color("fff2cc"))
	if area_id == HomeLayout.UPSTAIRS:
		# 阳台最下一排是栏杆不是墙，栏杆外是农场远景（2026-11-15 换成画好的 balcony_view_<1～3>：高 64、左右无缝，按 1/4 横着重复铺；
		# 按房子等级取，原来是一条深绿色块）；栏杆本身跟人排前后（home_props）。
		var view_rect := Rect2(16, (tiles.y - 1) * 16, (tiles.x - 2) * 16, 16)
		var view_tex = _home_art(HOME_UPGRADE_ART % ("balcony_view_%d" % clampi(level, 1, 3)))
		if view_tex != null:
			var seg := view_tex.get_width() / 4.0
			var x0 := 0.0
			while x0 < view_rect.size.x:
				var w := minf(seg, view_rect.size.x - x0)
				node.draw_texture_rect_region(view_tex, Rect2(view_rect.position + Vector2(x0, 0), Vector2(w, 16)), Rect2(0, 0, w * 4.0, view_tex.get_height()))
				x0 += seg
		else: node.draw_rect(view_rect, Color("3d4a3a"))
	# 地板贴着墙的地方一道淡影子（程序画）
	for i in 6: node.draw_rect(Rect2(b[0],b[1]+i,b[2],1),Color(0.05,0.03,0.02,0.28*(1.0-i/6.0)))
	# 墙上的电视（黑白电视那件家具，脚落在墙脚）：挂在北墙上的在这里画；2 级起挂在起居室北边的隔墙上，跟隔墙一起排前后（home_props）。
	if area_id == "home" and not _tv_on_face(level):
		var tv: Rect2 = World.home_tv()
		var tv_tex = _home_art(_wall_tv_art())
		if tv_tex != null: _draw_foot(node,tv_tex,_tv_foot())
		else:
			node.draw_rect(tv,Color("2b2a2e"))
			node.draw_rect(tv.grow(-3),Color("8fb8c8"))
	# 家具按层和前后画（2026-11-10）：地毯最先，挂墙的贴着后墙（这两层在地面层画）；落地的连同桌上小件、灶台、配偶房摆设见 home_props（跟人排前后）。
	var pieces: Array = Config.decor_pieces(decor.get(area_id,{}))
	for p in pieces: p.order = _decor_order(p,pieces)
	pieces.sort_custom(func(a,b): return a.order < b.order)
	for p in pieces:
		if not str(p.kind) in ["rug","wall"] or (str(p.kind) == "wall" and _hangs_on_face(level, p.rect)): continue
		var info = Config.DECOR.get(p.id,{})
		var rect = Rect2(Vector2(p.rect.position)*16,Vector2(p.rect.size)*16)
		var art = _decor_tex(p)
		if art != null:
			if str(p.kind) == "wall": _draw_foot(node,art,Vector2(rect.get_center().x,rect.position.y-6))
			else: _draw_foot(node,art,rect.get_center()+Vector2(0,art.get_height()/8.0))
			continue
		node.draw_rect(rect.grow(-1),Color(str(info.color)))
		node.draw_rect(rect.grow(-1),Color(str(info.color)).darkened(0.35),false,1)
		node.draw_string(font,rect.position+Vector2(2,10),str(info.name),HORIZONTAL_ALIGNMENT_LEFT,rect.size.x-2,7,Color("2b2418"))
	call_deferred("_sync_props", home_props())

func _decor_tex(p: Dictionary) -> Texture2D:
	var art = _home_art(_switch_art(p, "res://assets/map_interior/%s.png" % HOME_DECOR_ART[p.id])) if HOME_DECOR_ART.has(p.id) else null
	if art == null and Config.decor_art(p.value) != "": art = _home_art(_switch_art(p, Config.decor_art(p.value)))
	return art

## 能开关的家具按状态换图（亮／暗、有火／熄、开机／关机……；另一张没画好时照旧用原图）。拿在手上的那件（没有 key）照原图。
func _switch_art(p: Dictionary, path: String) -> String:
	if not p.has("key") or FurnitureSwitch.rule(str(p.id)).is_empty(): return path
	return FurnitureSwitch.art_path(str(p.id), path, FurnitureSwitch.shows_on(str(p.id), _switch_on(p), MapEnv.minute))

## 墙上电视的图：开着换开机图（没有就照旧）。
func _wall_tv_art() -> String:
	var base := str(FurnitureSwitch.wall_tv().get("art", "res://assets/map_interior/f_tv_home.png"))
	if not bool(switches.get("tv", false)) or str(FurnitureSwitch.wall_tv().get("base", "off")) == "on": return base
	var other := base.get_basename() + "_on." + base.get_extension()
	return other if ResourceLoader.exists(other) else base

## 立着的东西跟人排前后（2026-11-11，家园走查）：落地家具（连同摆在它上面的小件）、灶台、配偶房摆设各是一个节点，
## 节点位置是占地下沿正中（脚底），和人一起按 y 排序——人站在它北边被它挡住，站在南边挡住它（以前全画在地面层，人总盖在家具上）。
## 地毯、挂墙的、楼梯、电视照旧画在地面层。返回 [{foot, rect（占地，世界单位）, parts: [{tex, rect（相对脚底）, color, name, ink}]}]。
func home_props() -> Array:
	var out: Array = []
	if not area_id in ["home", HomeLayout.UPSTAIRS]: return out
	var level: int = World.home_level
	for stove in HomeLayout.stoves(level, area_id):
		var sr := Rect2(Vector2(stove.rect.position) * 16.0, Vector2(stove.rect.size) * 16.0)
		var art := str({"灶台": "home_stove_%d" % mini(level, 2), "烤箱": "home_oven", "甜品台": "home_dessert"}.get(str(stove.name), ""))
		# 烤箱、甜品台是买了才装进厨房的厨具（档案 §8）：没装时那块画空台面（2026-11-11 主管定；图由 make_empty_counter.py 从灶台图改出）
		if (art == "home_oven" and not "oven" in cookware) or (art == "home_dessert" and not "dessert_table" in cookware):
			art = "home_counter_%d" % clampi(stove.rect.size.x, 2, 3)
		var tex = _home_art(HOME_UPGRADE_ART % art)
		out.append(_prop(sr, [_part(tex, sr, Vector2(sr.get_center().x, sr.end.y), Color("6e4a32"), str(stove.name), Color("f3e6d2"), "stove" if str(stove.name)=="灶台" else "")]))
	if area_id == "home":
		for piece in spouse_room:
			var at := Rect2(float(piece.rect[0])*16, float(piece.rect[1])*16, float(piece.rect[2])*16, float(piece.rect[3])*16)
			var tex = _home_art(HOME_UPGRADE_ART % str(piece.get("art", "")))
			out.append(_prop(at, [_part(tex, at, Vector2(at.get_center().x, at.end.y), Color(str(piece.color)), str(piece.name))]))
	# 朝南的隔墙墙面（2 级起起居室北边那道等）：两格高，盖住后屋最下一排——人站在那排时被墙挡住下半身。一排连着的一段一个节点。
	var wall_tex := _style_tex("wall")
	for seg in _face_segments(level):
		var face := Rect2(seg.position - Vector2(0, 16), Vector2(seg.size.x, 32))
		var parts: Array = []
		for x in range(int(face.position.x), int(face.end.x), 16):
			var cell := Rect2(x, face.position.y, 16, 32)
			parts.append({"tex": _wall_column(wall_tex, x), "rect": cell} if wall_tex != null else {"fill": Color(str(Config.HOME_DEFAULT.wall)), "rect": cell})
		parts.append({"fill": HOME_PARTITION, "rect": Rect2(face.position.x, face.end.y - 3, face.size.x, 3)})
		out.append(_prop(seg, parts, NAN, false))
	# 挂在这些隔墙上的电视、挂墙家具：排在墙面后面一点（画在墙面上，仍在墙南边的人后面）
	if area_id == "home" and _tv_on_face(level):
		var tv: Rect2 = World.home_tv()
		var foot := _tv_foot()
		var tv_tex = _home_art(_wall_tv_art())
		var tv_part := _part(tv_tex, tv, foot, Color("2b2a2e"), "")
		out.append(_prop(Rect2(foot.x - 1, foot.y - 1, 2, 1), [tv_part], foot.y + 0.5, false))
	for p in Config.decor_pieces(decor.get(area_id, {})):
		if str(p.kind) != "wall" or not _hangs_on_face(level, p.rect): continue
		var rect := Rect2(Vector2(p.rect.position) * 16, Vector2(p.rect.size) * 16)
		var info: Dictionary = Config.DECOR.get(p.id, {})
		var part := _part(_decor_tex(p), rect, Vector2(rect.get_center().x, rect.position.y - 6), Color(str(info.get("color", "9a7a4a"))), str(info.get("name", "")))
		out.append(_prop(rect, [part], rect.position.y + 0.5, false))
	# 二楼阳台的栏杆：人站在阳台上时栏杆挡住脚
	if area_id == HomeLayout.UPSTAIRS:
		var tiles := HomeLayout.size(level, area_id)
		var rail := Rect2(16, (tiles.y - 1) * 16, (tiles.x - 2) * 16, 16)
		var rail_tex = _home_art(HOME_UPGRADE_ART % "home_rail")
		var parts: Array = []
		if rail_tex != null:
			# 一段 4 格宽，一段接一段排满，底边贴着栏杆那一排的下沿
			var seg := Vector2(rail_tex.get_width(), rail_tex.get_height()) / 4.0
			var rx := rail.position.x
			while rx < rail.end.x:
				var wide := minf(seg.x, rail.end.x - rx)
				parts.append({"tex": rail_tex, "rect": Rect2(rx, rail.end.y - seg.y, wide, seg.y), "src": Rect2(0, 0, wide * 4.0, rail_tex.get_height())})
				rx += seg.x
		else:
			parts.append({"fill": Color("8a6a48"), "rect": Rect2(rail.position, Vector2(rail.size.x, 3))})
			for x in range(int(rail.position.x), int(rail.end.x), 8): parts.append({"fill": Color("8a6a48"), "rect": Rect2(x, rail.position.y, 2, 10)})
		out.append(_prop(rail, parts, NAN, false))
	var pieces: Array = Config.decor_pieces(decor.get(area_id, {}))
	for p in pieces: p.order = _decor_order(p, pieces)
	pieces.sort_custom(func(a, b): return a.order < b.order)
	for p in pieces:
		if not str(p.kind) in ["block", "surface"]: continue
		var rect := Rect2(Vector2(p.rect.position) * 16, Vector2(p.rect.size) * 16)
		var info: Dictionary = Config.DECOR.get(p.id, {})
		var model := "bug_box" if info.get("box",false) else Ruler.device_model(Config.Catalog.key_of(str(p.id)))
		var parts: Array = [_part(_decor_tex(p), rect, Vector2(rect.get_center().x, rect.end.y), Color(str(info.get("color", "8a5a3a"))), str(info.get("name", "")), Color("2b2418"), model)]
		# 摆在这张桌柜上的小件跟着它画（排在桌柜后面）
		for q in pieces:
			if str(q.kind) != "top" or not p.rect.encloses(q.rect): continue
			var qr := Rect2(Vector2(q.rect.position) * 16, Vector2(q.rect.size) * 16)
			var qi: Dictionary = Config.DECOR.get(q.id, {})
			parts.append(_part(_decor_tex(q), qr, qr.get_center() + Vector2(0, 2), Color(str(qi.get("color", "9a7a4a"))), str(qi.get("name", ""))))
		out.append(_prop(rect, parts))
	return out

## 一件立着的东西：脚底是占地下沿正中（sort_y 给了就用它排前后），各块画面的 rect 换成相对脚底。fade：人走到后面会不会变淡。
func _prop(rect: Rect2, parts: Array, sort_y: float = NAN, fade: bool = true) -> Dictionary:
	var foot := Vector2(rect.get_center().x, rect.end.y if is_nan(sort_y) else sort_y)
	for part in parts: part.rect = Rect2((part.rect as Rect2).position - foot, (part.rect as Rect2).size)
	return {"foot": foot, "rect": rect, "parts": parts, "fade": fade}

## 朝南的隔墙墙面格：屋里（墙线以内）的墙格、下面一格不是墙（北边外墙在地图外画，不算）。
func _is_face(level: int, c: Vector2i) -> bool:
	var b: Array = World.spec(area_id).bounds
	var r := Rect2(Vector2(c) * 16.0, Vector2(16, 16))
	return HomeLayout.cell(level, area_id, c) == "#" and Rect2(b[0], b[1], b[2], b[3]).has_point(r.get_center()) and HomeLayout.cell(level, area_id, c + Vector2i.DOWN) != "#"

## 隔墙墙面按排连成段（世界单位，墙格本身那一排）。
func _face_segments(level: int) -> Array:
	var out: Array = []
	var tiles := HomeLayout.size(level, area_id)
	for y in tiles.y:
		var start := -1
		for x in tiles.x + 1:
			var on := x < tiles.x and _is_face(level, Vector2i(x, y))
			if on and start < 0: start = x
			elif not on and start >= 0:
				out.append(Rect2(start * 16, y * 16, (x - start) * 16, 16))
				start = -1
	return out

## 挂墙的那件挂在隔墙墙面上（不是北边外墙）。
func _hangs_on_face(level: int, rect: Rect2i) -> bool:
	return _is_face(level, Vector2i(rect.position.x, rect.position.y - 1))

func _tv_foot() -> Vector2:
	var tv: Rect2 = World.home_tv()
	var b: Array = World.spec(area_id).bounds
	return Vector2(tv.get_center().x, tv.position.y - 6 + float(b[1]))

func _tv_on_face(level: int) -> bool:
	var foot := _tv_foot()
	return _is_face(level, Vector2i(int(foot.x / 16.0), int((foot.y - 4.0) / 16.0)))

## 一块画面（世界单位）：有图按 foot 底边正中摆（每格 64 像素缩到 16），没图画占地色块和名字。
func _part(tex: Texture2D, rect: Rect2, foot: Vector2, color: Color, title: String, ink: Color = Color("2b2418"), model := "") -> Dictionary:
	if tex != null:
		var s := tex.get_size() * (0.25 if model=="" else Ruler.texture_scale(tex,model))
		return {"tex": tex, "rect": Rect2(foot - Vector2(s.x / 2.0, s.y), s)}
	return {"tex": null, "rect": rect.grow(0), "color": color, "name": title, "ink": ink}

var props_root: Node2D
func _sync_props(items: Array) -> void:
	if props_root == null:
		props_root = Node2D.new()
		props_root.name = "Props"
		props_root.y_sort_enabled = true
		add_child(props_root)
	occluders.clear()
	for c in props_root.get_children():
		props_root.remove_child(c)
		c.free()
	for it in items:
		var n := Node2D.new()
		n.position = it.foot
		# 这件用了哪些图：farm 按图找到椅凳那一件（坐下时拉出来、推回去），同一格的地毯不算
		var arts := []
		for part in it.parts:
			if part.get("tex") != null: arts.append(str((part.tex as Texture2D).resource_path))
		n.set_meta("arts", arts)
		n.draw.connect(_draw_prop.bind(n, it.parts))
		props_root.add_child(n)
		# 画面比占地高出大半格以上的（书架、衣柜、灶台），人走到它后面时淡到 0.55（同图块版地图）
		var art := Rect2()
		for part in it.parts:
			var r: Rect2 = part.rect
			r.position += it.foot
			art = r if not art.has_area() else art.merge(r)
		if it.fade and art.has_area() and art.position.y < (it.rect as Rect2).position.y - 12.0: occluders.append([n, art, 0.55])

func _draw_prop(node: Node2D, parts: Array) -> void:
	for part in parts:
		var r: Rect2 = part.rect
		if part.has("fill"):
			node.draw_rect(r, part.fill)
			continue
		if part.tex != null:
			if part.has("src"): node.draw_texture_rect_region(part.tex, r, part.src)
			else: node.draw_texture_rect(part.tex, r, false)
			continue
		node.draw_rect(r.grow(-1), part.color)
		node.draw_rect(r.grow(-1), (part.color as Color).darkened(0.35), false, 1)
		node.draw_string(font, r.position + Vector2(2, 10), str(part.name), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 2, 7, part.ink)

func _decor_order(p: Dictionary, pieces: Array) -> float:
	var r: Rect2i = p.rect
	match str(p.kind):
		"rug": return -100000.0 + r.position.y * 16.0 + r.position.x * 0.01
		"wall": return r.position.y * 16.0 - 1.0 + r.position.x * 0.001
		"top":
			for q in pieces:
				if str(q.kind) == "surface" and q.rect.encloses(r): return q.rect.end.y * 16.0 + 0.5 + r.position.y * 0.01 + r.position.x * 0.001
	return r.end.y * 16.0 + r.position.x * 0.001

## 按脚底（底边中点）画一张每格 64 像素的图。
func _draw_foot(node: Node2D, tex: Texture2D, foot: Vector2) -> void:
	var s = Vector2(tex.get_width(),tex.get_height())/4.0
	node.draw_texture_rect(tex,Rect2(foot-Vector2(s.x/2.0,s.y),s),false)

func size_px() -> Vector2:
	return World.size(area_id)

func _draw_ground(node: Node2D) -> void:
	var spec = World.spec(area_id)
	var size = World.size(area_id)
	var ground = Color(str(spec.ground))
	node.draw_rect(Rect2(Vector2.ZERO,size),ground.darkened(0.25))
	node.draw_rect(Rect2(spec.bounds[0],spec.bounds[1],spec.bounds[2],spec.bounds[3]),ground)
	if spec.get("interior",false): _draw_home(node,spec)
	for water in spec.get("water",[]):
		var deep = Rect2(water[0],water[1],water[2],water[3])
		node.draw_rect(deep.grow(16),Color("9fc7c4"))
		node.draw_rect(deep,Color("4f8fa8"))
	if spec.has("plaza"):
		node.draw_circle(Vector2(spec.plaza[0],spec.plaza[1]),float(spec.plaza[2]),Color("bfb6a2"))
		node.draw_arc(Vector2(spec.plaza[0],spec.plaza[1]),float(spec.plaza[2]),0,TAU,48,Color("8d8678"),2)
	for id in World.EXITS:
		var exit = World.EXITS[id]
		if exit.area!=area_id: continue
		var rect = World.exit_rect(id)
		if not rect.has_area(): continue
		# 自己家的门口（2026-11-09）：露出地板、铺一块门口草垫，不写“前往”；楼梯在 _draw_home 里画。
		if spec.get("interior",false):
			if id != "home_to_farm": continue
			var mat = _home_art("res://assets/map_interior/doormat.png")
			var fl = _style_tex("floor")
			if fl != null:
				node.draw_set_transform(Vector2.ZERO,0.0,Vector2(0.25,0.25))
				node.draw_texture_rect(fl,Rect2(rect.position*4.0,rect.size*4.0),true)
				node.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
			if mat != null: _draw_foot(node,mat,rect.get_center()+Vector2(0,mat.get_height()/8.0))
			continue
		node.draw_rect(rect.grow(6),ground.lightened(0.2))
		var title = preload("res://runtime/localization.gd").t("ui.area.exit_to", {"area": World.area_name(exit.to)})
		var width = font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x
		var at = rect.get_center()+Vector2(-width/2,-14)
		at.x = clampf(at.x,4,World.size(area_id).x-width-4)
		at.y = clampf(at.y,12,World.size(area_id).y-4)
		node.draw_string(font,at,title,HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color("fff2cc"))


func _draw_building(node: Node2D, size: Vector2, color: Color, title: String) -> void:
	var body = Rect2(Vector2(0,-size.y),size)
	node.draw_rect(body,color)
	node.draw_rect(Rect2(body.position,Vector2(size.x,size.y*0.35)),color.darkened(0.3))
	node.draw_rect(Rect2(Vector2(size.x/2-8,-18),Vector2(16,18)),Color("4a3524"))
	node.draw_rect(body,Color("3a2c22"),false,2)
	var width = font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x
	node.draw_string(font,Vector2(size.x/2-width/2,-size.y*0.5),title,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("fff2cc"))

func _draw_tree(node: Node2D) -> void:
	node.draw_rect(Rect2(-3,-14,6,14),Color("6b4a2b"))
	node.draw_circle(Vector2(0,-24),16,Color("3f7a3a"))
