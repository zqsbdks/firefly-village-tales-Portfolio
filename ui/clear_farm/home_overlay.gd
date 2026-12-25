extends Node2D
## 主角家新做法表现层控制器（2026-11-23）：挂载 0～3 级及二楼的正式室内地图场景（home_lv0..3.tscn、home_2f.tscn），
## 把玩家摆的家具、灶台/烤箱/甜品台、配偶房（婚前客房家具/婚后配偶摆设）、横向隔墙正面与挂件、房门、Ghost 预览、
## 家具灯光与点光源统一挂到当前场景的贴地层与摆设层。主角家不开 RoomMask（整层一次看全，便于布置家具）。
const World = preload("res://runtime/clear_world.gd")
const HomeLayout = preload("res://runtime/home_layout.gd")
const Config = preload("res://runtime/game_config.gd")
const FurnitureSwitch = preload("res://runtime/furniture_switch.gd")
const MapEnv = preload("res://tools/art/map_format/map_env.gd")
const GlowTex = preload("res://ui/clear_farm/glow_tex.gd")
const LightKit = preload("res://tools/art/map_format/light_kit.gd")
const Ruler = preload("res://ui/components/outdoor_scale.gd")
const RoomWall = preload("res://tools/art/map_format/map_room.gd")
const BedroomDoorView = preload("res://ui/clear_farm/bedroom_door.gd")
const BedroomDoors = preload("res://runtime/bedroom_doors.gd")

const HOME_SCENES := {
	0: "res://tools/art/map_grid/scenes/home_lv0.tscn",
	1: "res://tools/art/map_grid/scenes/home_lv1.tscn",
	2: "res://tools/art/map_grid/scenes/home_lv2.tscn",
	3: "res://tools/art/map_grid/scenes/home_lv3.tscn",
}
const UPSTAIRS_SCENE := "res://tools/art/map_grid/scenes/home_2f.tscn"

const HOME_WALLS := {"": "wall_earth", "wall_white": "wall_white", "wall_bamboo": "wallpaper_bamboo", "wall_sakura": "wall_sakura"}
const HOME_FLOORS := {"": "floor_wood_light", "floor_wood": "floor_wood_light", "floor_stone": "floor_slate", "floor_tatami": "floor_tatami_mat"}
const HOME_DECOR_ART := {
	"decor_table": "f_dtable", "decor_chair": "f_dchair", "decor_bed": "f_bed", "decor_shelf": "f_shelf_wide",
	"decor_rug": "f_rug_round", "decor_plant": "f_rubberplant", "decor_lamp": "f_lamp", "decor_bug_frame": "f_bugframe",
	"decor_village_painting": "f_painting_wide", "decor_memorial_clock": "f_grandclock",
	"decor_storage": "upgrade/decor_storage", "decor_workbench": "upgrade/decor_workbench"
}
const HOME_UPGRADE_ART := "res://assets/map_interior/upgrade/%s.png"
const HOME_PARTITION := Color("5a4636")
## 婚前配偶房作为客房时摆放的临时家具（床 + 小边柜），结婚后自动替换为配偶 3 件专属摆设。
const GUEST_PIECES := [
	{"rect": Rect2i(13, 2, 2, 3), "art": "res://assets/map_interior/iv/bed_wood_headshelf.png", "name": "客房木床", "color": "a87c52"},
	{"rect": Rect2i(16, 2, 1, 1), "art": "res://assets/map_interior/iv/side_table_drawer.png", "name": "客房小柜", "color": "8c6440"},
]

var area_id := ""
var font: Font
var decor := {}
var spouse_room: Array = []
var cookware: Array = []
var switches := {}
var ghost := {}
var occluders: Array = []

var _maps := {}            # int level -> Node2D（正式地图场景）；home_2f 只存 key 3
var _default_styles := {}  # int level -> {wall_1, floor_1}
var _door_views := {}      # int level -> [[BedroomDoorView, door_dict]]
var _active_level := -1
var active_map: Node2D
var active_objects: Node2D
var props_root: Node2D
var _flat_node: Node2D
var _ghost_node: Node2D
var _glow_node: Node2D

var _tex_cache := {}
var _season := "spring"
var _dirty := true
var _dark := false
var _glow_t := 0.0
var _glows := []
var _glows_dirty := true
var _lights: Array = []
var _lights_on := false
var _lights_frame := -10
var _light_energy := 1.0


func build(id: String, label_font: Font) -> void:
	area_id = id
	font = label_font
	if area_id == HomeLayout.UPSTAIRS:
		_load_map(3, UPSTAIRS_SCENE)
		sync_level(3)
	else:
		for lv in 4:
			_load_map(lv, HOME_SCENES[lv])
		sync_level(World.home_level)


func _load_map(lv: int, path: String) -> void:
	if not ResourceLoader.exists(path): return
	var map: Node2D = load(path).instantiate()
	map.name = "HomeMap_%s_%d" % [area_id, lv]
	map.visible = false
	add_child(map)
	_maps[lv] = map
	var styles: Dictionary = map.get("room_styles") if map.get("room_styles") is Dictionary else {}
	_default_styles[lv] = {"wall_1": str(styles.get("wall_1", "wall_earth")), "floor_1": str(styles.get("floor_1", "floor_wood_light"))}
	# 房间之间的自动开关门（全部为 free 门，不拦人，挂在摆设层）
	var objects: Node2D = map.get_node("摆设")
	var list := []
	for door in HomeLayout.doors(lv, area_id):
		var node := BedroomDoorView.new()
		node.name = "房门_%s_%d_%d" % [str(door.key), int(door.cells[0][0]), int(door.cells[0][1])]
		node.face = str(door.face)
		node.style = str(door.get("style", "fusuma"))
		node.wall = str(door.get("wall", ""))
		if door.has("gap_height"): node.gap_height = float(door.gap_height)
		var r := BedroomDoors.door_rect(door)
		node.position = Vector2(r.get_center().x, r.end.y)
		objects.add_child(node)
		list.append([node, door])
	_door_views[lv] = list
	_apply_altar_season(map)


## 切换当前显示的房子等级场景（0～3 级）；等级有变化返回 true。
func sync_level(level: int) -> bool:
	var lv := 3 if area_id == HomeLayout.UPSTAIRS else clampi(level, 0, 3)
	if lv == _active_level and active_map != null: return false
	_active_level = lv
	for k in _maps:
		var m: Node2D = _maps[k]
		m.visible = (k == lv)
		m.process_mode = Node.PROCESS_MODE_INHERIT if k == lv else Node.PROCESS_MODE_DISABLED
	active_map = _maps.get(lv)
	active_objects = active_map.get_node("摆设") if active_map != null else null
	_ensure_overlay_nodes()
	_apply_room_styles()
	_dirty = true
	_glows_dirty = true
	_rebuild_now()
	return true


func door_views() -> Array:
	return _door_views.get(_active_level, [])


func _ensure_overlay_nodes() -> void:
	if active_map == null: return
	var flat: Node2D = active_map.get_node("贴地")
	_flat_node = flat.get_node_or_null("HomeFlatOverlay")
	if _flat_node == null:
		_flat_node = Node2D.new()
		_flat_node.name = "HomeFlatOverlay"
		_flat_node.draw.connect(_draw_flat)
		flat.add_child(_flat_node)
	props_root = active_objects.get_node_or_null("Props")
	if props_root == null:
		props_root = Node2D.new()
		props_root.name = "Props"
		props_root.y_sort_enabled = true
		active_objects.add_child(props_root)
	_ghost_node = active_map.get_node_or_null("Ghost")
	if _ghost_node == null:
		_ghost_node = Node2D.new()
		_ghost_node.name = "Ghost"
		_ghost_node.z_index = 50
		_ghost_node.draw.connect(_draw_ghost)
		active_map.add_child(_ghost_node)
	_glow_node = active_map.get_node_or_null("FurnitureGlow")
	if _glow_node == null:
		_glow_node = Node2D.new()
		_glow_node.name = "FurnitureGlow"
		_glow_node.z_index = 40
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_glow_node.material = mat
		_glow_node.draw.connect(_draw_glow)
		active_map.add_child(_glow_node)


func _home_art(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if path != "" and ResourceLoader.exists(path) else null
	return _tex_cache[path]


## 换上的墙纸、地板画哪张图（支持全部 20 种墙纸 + 20 种地板）。
func style_art(slot: String) -> String:
	var id := str(decor.get(slot, ""))
	var table: Dictionary = HOME_WALLS if slot == "wall" else HOME_FLOORS
	var name := str(table.get(id, ""))
	if name == "" and id != "" and ResourceLoader.exists("res://assets/map_format/interior/home_%s.png" % id):
		name = "home_" + id
	if name == "":
		name = str(table[""])
	return "res://assets/map_format/interior/%s.png" % name


func _style_id(slot: String) -> String:
	return style_art(slot).get_file().get_basename()


func _style_tex(slot: String) -> Texture2D:
	return _home_art(style_art(slot))


func _wall_column(base: Texture2D, x: int) -> Texture2D:
	return _home_art(RoomWall.column_path(base.resource_path, area_id, floori(x / 16.0)))


func _apply_room_styles() -> void:
	if active_map == null or not active_map.has_method("set_room_style"): return
	var defs: Dictionary = _default_styles.get(_active_level, {"wall_1": "wall_earth", "floor_1": "floor_wood_light"})
	var wall_id: String = _style_id("wall") if str(decor.get("wall", "")) != "" else str(defs.wall_1)
	var floor_id: String = _style_id("floor") if str(decor.get("floor", "")) != "" else str(defs.floor_1)
	if active_map.room_style("wall_1") != wall_id:
		active_map.set_room_style("wall_1", wall_id)
	if active_map.room_style("floor_1") != floor_id:
		active_map.set_room_style("floor_1", floor_id)
	# 同步起居室正面门上的墙纸条
	for pair in door_views():
		var node: Node2D = pair[0]
		var door: Dictionary = pair[1]
		if str(door.get("face", "")) == "front" and str(door.get("wall", "")) == "wall_earth":
			node.wall = wall_id
			var wp := "res://assets/map_format/interior/%s.png" % wall_id
			if ResourceLoader.exists(wp):
				node.set("_wall_tex", load(wp))
				node.queue_redraw()


func set_decor(value: Dictionary) -> void:
	if decor == value: return
	decor = value.duplicate(true)
	_apply_room_styles()
	_dirty = true
	_glows_dirty = true
	_rebuild_now()


func set_spouse_room(value: Array) -> void:
	if spouse_room == value: return
	spouse_room = value.duplicate(true)
	if area_id == "home":
		_dirty = true
		_rebuild_now()


func set_kitchen(value: Array) -> void:
	if cookware == value: return
	cookware = value.duplicate()
	if area_id == "home":
		_dirty = true
		_rebuild_now()


## 同步游戏季节到主角家固定祭坛的四季供花（2026-11-24）。
func set_season(season: String) -> void:
	var s := season if season in ["spring", "summer", "autumn", "winter"] else "spring"
	if _season == s: return
	_season = s
	for m in _maps.values():
		_apply_altar_season(m)


func _apply_altar_season(map: Node2D) -> void:
	if map == null or not map.has_node("摆设"): return
	for o in map.get_node("摆设").get_children():
		var fx := o.get_node_or_null("祭坛分件")
		if fx != null and fx.has_method("set_season"):
			fx.set_season(_season)


func altar_fx() -> Node:
	if active_map == null or not active_map.has_node("摆设"): return null
	for o in active_map.get_node("摆设").get_children():
		var fx := o.get_node_or_null("祭坛分件")
		if fx != null: return fx
	return null


func set_ghost(value: Dictionary) -> void:
	if ghost == value: return
	ghost = value.duplicate()
	if _ghost_node != null: _ghost_node.queue_redraw()


func set_switches(value: Dictionary) -> void:
	var dark := FurnitureSwitch.dark(MapEnv.minute)
	if switches == value and dark == _dark: return
	switches = value.duplicate()
	_dark = dark
	_glows_dirty = true
	_dirty = true
	_rebuild_now()
	if _glow_node != null: _glow_node.queue_redraw()


func _rebuild_now() -> void:
	if not _dirty or active_map == null: return
	_dirty = false
	_ensure_overlay_nodes()
	if _flat_node != null: _flat_node.queue_redraw()
	_sync_props(home_props())


func fade_behind(p: Vector2, delta: float) -> void:
	if area_id == "home" and World.home_level != _active_level:
		sync_level(World.home_level)
	if FurnitureSwitch.dark(MapEnv.minute) != _dark:
		set_switches(switches)
	if _glows_dirty:
		_glows_dirty = false
		_glows = glows()
		if _glow_node != null: _glow_node.queue_redraw()
		_sync_lights()
	_lights_frame = Engine.get_process_frames()
	if not _lights_on and not _lights.is_empty(): _set_lights(true)
	if not _glows.is_empty():
		_glow_t += delta
		if _glows.any(func(g): return g.kind == "fire") and not MapEnv.reduced:
			if _glow_node != null: _glow_node.queue_redraw()
			for i in _lights.size():
				var g: Dictionary = _glows[i]
				if g.kind == "fire": _lights[i].energy = _light_energy * LightKit.flicker(_glow_t, g.at.x * 0.37 + g.at.y)
	var body := p - Vector2(0, 14)
	for item in occluders:
		var node: Node2D = item[0]
		if not is_instance_valid(node): continue
		var target: float = item[2] if (item[1] as Rect2).has_point(body) and p.y < node.position.y - 2.0 else 1.0
		if node.modulate.a != target: node.modulate.a = move_toward(node.modulate.a, target, delta * 3.0)


func _process(_delta: float) -> void:
	if _lights_on and Engine.get_process_frames() - _lights_frame > 1:
		_set_lights(false)


func _sync_lights() -> void:
	for l in _lights:
		if is_instance_valid(l): l.queue_free()
	_lights.clear()
	if active_map == null: return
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
		active_map.add_child(l)
		_lights.append(l)


func _set_lights(on: bool) -> void:
	_lights_on = on
	for l in _lights:
		if is_instance_valid(l): l.enabled = on


func _switch_key(p: Dictionary) -> String:
	return "%s:%s" % [area_id, str(p.get("key", ""))]


func _switch_on(p: Dictionary) -> bool:
	if FurnitureSwitch.kind(str(p.id)) in ["tv", "radio"]:
		return bool(switches.get(_switch_key(p), false))
	return FurnitureSwitch.is_on(switches, _switch_key(p), str(p.id))


func _draw_glow() -> void:
	if _glow_node == null: return
	var t := get_tree().get_first_node_in_group("day_tint") if is_inside_tree() else null
	var boost := Color(1, 1, 1)
	if t != null and t is CanvasItem:
		boost = Color(1.0 / maxf(t.color.r, 0.3), 1.0 / maxf(t.color.g, 0.3), 1.0 / maxf(t.color.b, 0.3))
	for g in _glows:
		var c := Color(str(g.color))
		var fire := str(g.kind) == "fire"
		var seed_ := float(g.at.x) * 0.37 + float(g.at.y)
		var f := LightKit.flicker(_glow_t, seed_) if fire else 1.0
		GlowTex.draw(_glow_node, g.at, float(g.r) * 0.6 * (0.9 + 0.12 * f), Color(c.r * boost.r, c.g * boost.g, c.b * boost.b), 0.35 * f)
		if fire:
			var s := float(g.r) * 0.22
			LightKit.flame(_glow_node, g.at + Vector2(0, s * 0.35), s, _glow_t, seed_, boost, 0.8)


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
		var offset := Vector2(float(at[0]), float(at[1]))
		var model := Ruler.device_model(Config.Catalog.key_of(str(p.id)))
		if model != "":
			var tex := _decor_tex(p)
			if tex != null: offset *= Ruler.texture_scale(tex, model) * 4.0
		out.append({"at": foot + offset, "r": float(rule.glow.get("r", 30)), "color": str(rule.glow.get("color", "ffd88a")), "kind": FurnitureSwitch.kind(str(p.id))})
	return out


func _draw_ghost() -> void:
	if _ghost_node == null or ghost.is_empty(): return
	var cells: Rect2i = ghost.rect
	var r := Rect2(Vector2(cells.position) * 16.0, Vector2(cells.size) * 16.0)
	var color := Color(0.35, 0.85, 0.45) if ghost.get("ok", false) else Color(0.95, 0.35, 0.3)
	_ghost_node.draw_rect(r, Color(color, 0.28))
	_ghost_node.draw_rect(r, Color(color, 0.9), false, 1.0)
	var value := str(ghost.get("value", ""))
	var tex := _decor_tex({"id": Config.decor_item(value), "value": value})
	if tex == null: return
	var s := Vector2(tex.get_width(), tex.get_height()) / 4.0
	var foot := Vector2(r.get_center().x, r.end.y)
	match Config.decor_kind(value):
		"wall": foot = Vector2(r.get_center().x, r.position.y - 6)
		"rug": foot = r.get_center() + Vector2(0, tex.get_height() / 8.0)
		"top": foot = r.get_center() + Vector2(0, 2)
	_ghost_node.draw_texture_rect(tex, Rect2(foot - Vector2(s.x / 2.0, s.y), s), false, Color(1, 1, 1, 0.6))


## 贴地层动态件：0/1 级外北墙上的电视、玩家地毯、挂在外北墙上的玩家挂件。
func _draw_flat() -> void:
	if _flat_node == null: return
	var level: int = _active_level if _active_level >= 0 else World.home_level
	if area_id == "home" and not _tv_on_face(level):
		var tv: Rect2 = HomeLayout.tv(level)
		var tv_tex := _home_art(_wall_tv_art())
		if tv_tex != null: _draw_foot(_flat_node, tv_tex, _tv_foot(level))
		else:
			_flat_node.draw_rect(tv, Color("2b2a2e"))
			_flat_node.draw_rect(tv.grow(-3), Color("8fb8c8"))
	var pieces: Array = Config.decor_pieces(decor.get(area_id, {}))
	for p in pieces: p.order = _decor_order(p, pieces)
	pieces.sort_custom(func(a, b): return a.order < b.order)
	for p in pieces:
		if not str(p.kind) in ["rug", "wall"] or (str(p.kind) == "wall" and _hangs_on_face(level, p.rect)): continue
		var info: Dictionary = Config.DECOR.get(p.id, {})
		var rect := Rect2(Vector2(p.rect.position) * 16, Vector2(p.rect.size) * 16)
		var art := _decor_tex(p)
		if art != null:
			if str(p.kind) == "wall": _draw_foot(_flat_node, art, Vector2(rect.get_center().x, rect.position.y - 6))
			else: _draw_foot(_flat_node, art, rect.get_center() + Vector2(0, art.get_height() / 8.0))
			continue
		_flat_node.draw_rect(rect.grow(-1), Color(str(info.get("color", "9a7a4a"))))
		_flat_node.draw_rect(rect.grow(-1), Color(str(info.get("color", "9a7a4a"))).darkened(0.35), false, 1)
		if font != null:
			_flat_node.draw_string(font, rect.position + Vector2(2, 10), str(info.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 2, 7, Color("2b2418"))


func _decor_tex(p: Dictionary) -> Texture2D:
	var art := _home_art(_switch_art(p, "res://assets/map_interior/%s.png" % HOME_DECOR_ART[p.id])) if HOME_DECOR_ART.has(p.id) else null
	if art == null and Config.decor_art(p.value) != "":
		art = _home_art(_switch_art(p, Config.decor_art(p.value)))
	return art


func _switch_art(p: Dictionary, path: String) -> String:
	if not p.has("key") or FurnitureSwitch.rule(str(p.id)).is_empty(): return path
	return FurnitureSwitch.art_path(str(p.id), path, FurnitureSwitch.shows_on(str(p.id), _switch_on(p), MapEnv.minute))


func _wall_tv_art() -> String:
	var base := str(FurnitureSwitch.wall_tv().get("art", "res://assets/map_interior/f_tv_home.png"))
	if not bool(switches.get("tv", false)) or str(FurnitureSwitch.wall_tv().get("base", "off")) == "on": return base
	var other := base.get_basename() + "_on." + base.get_extension()
	return other if ResourceLoader.exists(other) else base


## 摆设层动态立式件（与主角按脚底 y 排序）。
func home_props() -> Array:
	var out: Array = []
	var level: int = _active_level if _active_level >= 0 else World.home_level
	# 1. 灶台、烤箱（未装为空台面）、甜品台（未装为空台面）
	for stove in HomeLayout.stoves(level, area_id):
		var sr := Rect2(Vector2(stove.rect.position) * 16.0, Vector2(stove.rect.size) * 16.0)
		var art := str({"灶台": "home_stove_%d" % mini(level, 2), "烤箱": "home_oven", "甜品台": "home_dessert"}.get(str(stove.name), ""))
		if (art == "home_oven" and not "oven" in cookware) or (art == "home_dessert" and not "dessert_table" in cookware):
			art = "home_counter_%d" % clampi(stove.rect.size.x, 2, 3)
		var tex := _home_art(HOME_UPGRADE_ART % art)
		out.append(_prop(sr, [_part(tex, sr, Vector2(sr.get_center().x, sr.end.y), Color("6e4a32"), str(stove.name), Color("f3e6d2"), "stove" if str(stove.name) == "灶台" else "")]))
	# 2. 配偶房：婚后摆配偶 3 件专属摆设；婚前（2 级起）摆客房床 + 小边柜（若该格已有玩家家具则避让）
	var pieces: Array = Config.decor_pieces(decor.get(area_id, {}))
	if area_id == "home":
		if not spouse_room.is_empty():
			for piece in spouse_room:
				var at := Rect2(float(piece.rect[0]) * 16, float(piece.rect[1]) * 16, float(piece.rect[2]) * 16, float(piece.rect[3]) * 16)
				var tex := _home_art(HOME_UPGRADE_ART % str(piece.get("art", "")))
				out.append(_prop(at, [_part(tex, at, Vector2(at.get_center().x, at.end.y), Color(str(piece.color)), str(piece.name))]))
		elif level >= 2:
			for gp in GUEST_PIECES:
				var gr: Rect2i = gp.rect
				var occupied := pieces.any(func(p): return HomeLayout.layer_of(str(p.kind)) == "floor" and (p.rect as Rect2i).intersects(gr))
				if occupied: continue
				var at := Rect2(Vector2(gr.position) * 16.0, Vector2(gr.size) * 16.0)
				var tex := _home_art(str(gp.art))
				out.append(_prop(at, [_part(tex, at, Vector2(at.get_center().x, at.end.y), Color(str(gp.color)), str(gp.name))]))
	# 3. 朝南横向隔墙（2/3 级第 11 排）的 2 格高正面墙面：起居室段随玩家墙纸，厨房段用厨房瓷砖墙
	var living_wall_tex := _style_tex("wall")
	var kitchen_wall_tex := _home_art("res://assets/map_format/interior/wall_kitchen.png")
	for seg in _face_segments(level):
		var face := Rect2(seg.position - Vector2(0, 16), Vector2(seg.size.x, 32))
		var parts: Array = []
		for x in range(int(face.position.x), int(face.end.x), 16):
			var col := floori(x / 16.0)
			var wtex: Texture2D = kitchen_wall_tex if (col >= 20 and kitchen_wall_tex != null) else living_wall_tex
			var cell := Rect2(x, face.position.y, 16, 32)
			# 墙纸图 64×192（3 格：墙顶、墙面、踢脚）；横向隔墙 2 格高，取墙面 + 踢脚（下 128px）加顶部木梁线
			if wtex != null:
				var col_tex := _wall_column(wtex, x)
				parts.append({"tex": col_tex, "rect": cell, "src": Rect2(0, 64, 64, 128)})
			else:
				parts.append({"fill": Color(str(Config.HOME_DEFAULT.wall)), "rect": cell})
		parts.append({"fill": HOME_PARTITION, "rect": Rect2(face.position.x, face.position.y, face.size.x, 3)})
		parts.append({"fill": HOME_PARTITION, "rect": Rect2(face.position.x, face.end.y - 2, face.size.x, 2)})
		out.append(_prop(seg, parts, NAN, false))
	# 4. 挂在横向隔墙上的电视与玩家挂件（排在墙面前面一点，仍在南侧主角后面）
	if area_id == "home" and _tv_on_face(level):
		var tv: Rect2 = HomeLayout.tv(level)
		var foot := _tv_foot(level)
		var tv_tex := _home_art(_wall_tv_art())
		var tv_part := _part(tv_tex, tv, foot, Color("2b2a2e"), "")
		out.append(_prop(Rect2(foot.x - 1, foot.y - 1, 2, 1), [tv_part], foot.y + 0.5, false))
	for p in pieces:
		if str(p.kind) != "wall" or not _hangs_on_face(level, p.rect): continue
		var rect := Rect2(Vector2(p.rect.position) * 16, Vector2(p.rect.size) * 16)
		var info: Dictionary = Config.DECOR.get(p.id, {})
		var part := _part(_decor_tex(p), rect, Vector2(rect.get_center().x, rect.position.y - 6), Color(str(info.get("color", "9a7a4a"))), str(info.get("name", "")))
		out.append(_prop(rect, [part], rect.position.y + 0.5, false))
	# 5. 玩家摆的落地家具（连同摆在上面的桌上小件）
	for p in pieces: p.order = _decor_order(p, pieces)
	pieces.sort_custom(func(a, b): return a.order < b.order)
	for p in pieces:
		if not str(p.kind) in ["block", "surface"]: continue
		var rect := Rect2(Vector2(p.rect.position) * 16, Vector2(p.rect.size) * 16)
		var info: Dictionary = Config.DECOR.get(p.id, {})
		var model := "bug_box" if info.get("box", false) else Ruler.device_model(Config.Catalog.key_of(str(p.id)))
		var parts: Array = [_part(_decor_tex(p), rect, Vector2(rect.get_center().x, rect.end.y), Color(str(info.get("color", "8a5a3a"))), str(info.get("name", "")), Color("2b2418"), model)]
		for q in pieces:
			if str(q.kind) != "top" or not p.rect.encloses(q.rect): continue
			var qr := Rect2(Vector2(q.rect.position) * 16, Vector2(q.rect.size) * 16)
			var qi: Dictionary = Config.DECOR.get(q.id, {})
			parts.append(_part(_decor_tex(q), qr, qr.get_center() + Vector2(0, 2), Color(str(qi.get("color", "9a7a4a"))), str(qi.get("name", ""))))
		out.append(_prop(rect, parts))
	return out


func _prop(rect: Rect2, parts: Array, sort_y: float = NAN, fade: bool = true) -> Dictionary:
	var foot := Vector2(rect.get_center().x, rect.end.y if is_nan(sort_y) else sort_y)
	for part in parts:
		part.rect = Rect2((part.rect as Rect2).position - foot, (part.rect as Rect2).size)
	return {"foot": foot, "rect": rect, "parts": parts, "fade": fade}


func _bounds(level: int) -> Rect2:
	var tiles := HomeLayout.size(level, area_id)
	return Rect2(16, 32, (tiles.x - 2) * 16, (tiles.y - 3) * 16)


func _is_face(level: int, c: Vector2i) -> bool:
	var r := Rect2(Vector2(c) * 16.0, Vector2(16, 16))
	if HomeLayout.cell(level, area_id, c) != "#" or not _bounds(level).has_point(r.get_center()): return false
	if HomeLayout.cell(level, area_id, c + Vector2i.DOWN) == "#": return false
	return HomeLayout.cell(level, area_id, c + Vector2i.LEFT) == "#" or HomeLayout.cell(level, area_id, c + Vector2i.RIGHT) == "#"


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


func _hangs_on_face(level: int, rect: Rect2i) -> bool:
	return _is_face(level, Vector2i(rect.position.x, rect.position.y - 1))


func _tv_foot(level: int) -> Vector2:
	var tv: Rect2 = HomeLayout.tv(level)
	return Vector2(tv.get_center().x, tv.position.y - 6 + 32.0)


func _tv_on_face(level: int) -> bool:
	var foot := _tv_foot(level)
	return _is_face(level, Vector2i(int(foot.x / 16.0), int((foot.y - 4.0) / 16.0)))


func _part(tex: Texture2D, rect: Rect2, foot: Vector2, color: Color, title: String, ink: Color = Color("2b2418"), model := "") -> Dictionary:
	if tex != null:
		var s := tex.get_size() * (0.25 if model == "" else Ruler.texture_scale(tex, model))
		return {"tex": tex, "rect": Rect2(foot - Vector2(s.x / 2.0, s.y), s)}
	return {"tex": null, "rect": rect.grow(0), "color": color, "name": title, "ink": ink}


func _sync_props(items: Array) -> void:
	if props_root == null: return
	occluders.clear()
	for c in props_root.get_children():
		props_root.remove_child(c)
		c.free()
	for it in items:
		var n := Node2D.new()
		n.position = it.foot
		var arts := []
		for part in it.parts:
			if part.get("tex") != null: arts.append(str((part.tex as Texture2D).resource_path))
		n.set_meta("arts", arts)
		n.draw.connect(_draw_prop.bind(n, it.parts))
		props_root.add_child(n)
		var art := Rect2()
		for part in it.parts:
			var r: Rect2 = part.rect
			r.position += it.foot
			art = r if not art.has_area() else art.merge(r)
		if it.fade and art.has_area() and art.position.y < (it.rect as Rect2).position.y - 12.0:
			occluders.append([n, art, 0.55])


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
		if font != null:
			node.draw_string(font, r.position + Vector2(2, 10), str(part.name), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 2, 7, part.ink)


func _decor_order(p: Dictionary, pieces: Array) -> float:
	var r: Rect2i = p.rect
	match str(p.kind):
		"rug": return -100000.0 + r.position.y * 16.0 + r.position.x * 0.01
		"wall": return r.position.y * 16.0 - 1.0 + r.position.x * 0.001
		"top":
			for q in pieces:
				if str(q.kind) == "surface" and q.rect.encloses(r):
					return q.rect.end.y * 16.0 + 0.5 + r.position.y * 0.01 + r.position.x * 0.001
	return r.end.y * 16.0 + r.position.x * 0.001


func _draw_foot(node: Node2D, tex: Texture2D, foot: Vector2) -> void:
	var s := Vector2(tex.get_width(), tex.get_height()) / 4.0
	node.draw_texture_rect(tex, Rect2(foot - Vector2(s.x / 2.0, s.y), s), false)
