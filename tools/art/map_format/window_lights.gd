extends RefCounted
## 窗格与墙脚投光。日程从农场已有的实时村民投影读，画面只决定哪层亮。

const Env := preload("res://tools/art/map_format/map_env.gd")
const DayNight := preload("res://tools/art/map_format/map_daynight.gd")
const LightKit := preload("res://tools/art/map_format/light_kit.gd")
const WindowShader := preload("res://tools/art/map_format/window_glow.gdshader")
const World := preload("res://runtime/clear_world.gd")
const Villagers := preload("res://runtime/villagers.gd")
const Economy := preload("res://runtime/economy_rules.gd")
const PANES_PATH := "res://tools/art/house_motion/window_panes.json"
const ART_ROOT := "res://assets/map_world/"
const COLOR := Color(1.0, 0.84, 0.52)
const LIGHTS_OUT := {
	"house_滨野家": 1230, "house_村长家": 1260,
	"house_餐馆": 1380, "house_高桥家": 1380, "house_片山家": 1380, "house_久野家": 1380,
	"house_研究住处": 1440, "house_青年合租屋": 1440,
}

static var _panes: Dictionary
static var _shader_material: ShaderMaterial
static var _residents := {}
static var _shops := {}

var characters: Callable
var windows: Array[Dictionary] = []
var _last_update := -100000
var _last_day := -1
var _last_season := ""
var _holiday := false


static func panes() -> Dictionary:
	if _panes.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PANES_PATH))
		if data is Dictionary: _panes = data
	return _panes


static func _resident_ids(room: String) -> Array:
	if _residents.is_empty():
		for id in Villagers.ids():
			var key := str(Villagers.person(id).get("room", ""))
			if not _residents.has(key): _residents[key] = []
			_residents[key].append(id)
	return _residents.get(room, [])


static func _shop_id(room: String) -> String:
	if _shops.is_empty():
		for id in Villagers.config().shops:
			_shops[str(Villagers.config().shops[id].area)] = id
	return str(_shops.get(room, ""))


static func _floor_plan(room: String) -> String:
	return room.trim_suffix("_2f").trim_suffix("_3f")


static func _room_for(base: String) -> String:
	return str(World.TILE_TARGETS.get("room_" + base.trim_prefix("house_"), ""))


static func _dusk() -> bool:
	return Env.minute >= 1110 or (Env.minute >= 900 and DayNight.dark_factor(Env.minute, Env.season) >= 0.5)


func service_lit(base: String) -> bool:
	if not _dusk() or Env.minute >= 1440: return false
	var room := _room_for(base)
	var actors: Dictionary = characters.call() if characters.is_valid() else {}
	var weekday := (Env.day - 1) % 7 if Env.day > 0 else -1
	return _in_service(room, _shop_id(room), actors, characters.is_valid(), _is_holiday(), weekday)


func _is_holiday() -> bool:
	if _last_day != Env.day or _last_season != Env.season:
		_last_day = Env.day
		_last_season = Env.season
		_holiday = Env.day > 0 and Villagers.festival_on(Env.season, (Env.day - 1) % 28 + 1) != ""
	return _holiday


static func _is_home(room: String, residents: Array, actors: Dictionary) -> bool:
	for id in residents:
		var c: Dictionary = actors.get(id, {})
		if not c.is_empty() and _floor_plan(str(c.area)) == room and not c.asleep and not c.walking:
			return true
	return false


static func _in_service(room: String, shop_id: String, actors: Dictionary, has_projection: bool, holiday: bool, weekday: int) -> bool:
	if room == "room_onsen_bath":
		return Env.minute < 1380 # 汤屋未配柜台日程，保留现有 23:00 熄灯。
	if not Villagers.door_open(room, Env.minute, weekday, holiday): return false
	if shop_id.is_empty(): return true
	var hours: Dictionary = Economy.SHOPS[shop_id]
	var shop: Dictionary = Villagers.config().shops[shop_id]
	if holiday or weekday in shop.closed_weekdays or Env.minute < int(hours.open) or Env.minute >= int(hours.close):
		return false
	if shop.weather_closed and Env.raining(): return false
	if not has_projection: return true
	for keeper in shop.keepers:
		var c: Dictionary = actors.get(keeper, {})
		if not c.is_empty() and c.location_id == shop.keeper_place and not c.walking and not c.asleep:
			return true
	return false


func add(building: Sprite2D, base: String, ground: Node2D) -> void:
	var groups: Dictionary = panes().get(base, {})
	if groups.is_empty(): return
	if _shader_material == null:
		_shader_material = ShaderMaterial.new()
		_shader_material.shader = WindowShader
	var room := _room_for(base)
	var first := true
	for kind in groups:
		var glow := Sprite2D.new()
		glow.name = "动静_窗光_" + kind
		glow.centered = building.centered
		glow.offset = building.offset
		glow.material = _shader_material
		glow.visible = false
		building.add_child(glow)
		var spills: Array[PointLight2D] = []
		var footprints: Array[Rect2] = []
		var size := building.texture.get_size()
		var top := building.get_rect().position
		for pane: Array in groups[kind]:
			if float(pane[3]) < size.y * 0.62: continue # 高处的窗只亮窗格。
			var x := (float(pane[0]) + float(pane[2])) * 0.5
			var wall_foot := ground.to_local(building.to_global(top + Vector2(x, size.y))) + Vector2(0, 3)
			var radius := maxf((float(pane[2]) - float(pane[0])) * absf(building.global_scale.x) * 1.5, 20.0)
			var center := wall_foot + Vector2(0, radius * 0.95)
			var half := Vector2(radius, radius)
			spills.append(LightKit.ground_light(ground, center, radius, COLOR, LightKit.WINDOW_SPILL))
			footprints.append(Rect2(center - half, half * 2.0))
		windows.append({"base": base, "kind": kind, "room": room, "shop": _shop_id(room), "residents": _resident_ids(room),
			"out": int(LIGHTS_OUT.get(base, 1320)), "glow": glow, "spills": spills, "footprints": footprints, "level": 0.0,
			"mask": base if first else base + "_" + kind, "art": null})
		first = false


func update(delta: float, view := Rect2()) -> void:
	if windows.is_empty(): return
	var now := Time.get_ticks_msec()
	var snap := now - _last_update > 500
	_last_update = now
	var at_dusk := _dusk()
	var weekday := (Env.day - 1) % 7 if Env.day > 0 else -1
	var holiday := _is_holiday()
	var has_projection := characters.is_valid()
	var actors: Dictionary = characters.call() if has_projection else {}
	for w in windows:
		var glow: Sprite2D = w.glow
		var building := glow.get_parent() as Sprite2D
		if building.texture != w.art:
			w.art = building.texture
			_retarget(glow, building, w)
		var lit := false
		if at_dusk and Env.minute < 1440 and building.visible:
			if w.kind == "service":
				lit = _in_service(w.room, w.shop, actors, has_projection, holiday, weekday)
			elif Env.minute < w.out:
				lit = not has_projection or _is_home(w.room, w.residents, actors)
		var target := 1.0 if lit else 0.0
		var level := target if snap else move_toward(float(w.level), target, delta * 0.5)
		var changed := float(w.level) != level
		if changed:
			w.level = level
			glow.visible = glow.texture != null and level > 0.01
			glow.self_modulate = Color(COLOR, level)
		if not changed and not glow.visible: continue
		for i in w.spills.size():
			var light: PointLight2D = w.spills[i]
			var on: bool = glow.visible and (not view.has_area() or view.intersects(w.footprints[i], true))
			if light.visible != on: light.visible = on
			if on and light.energy != level * 0.85: light.energy = level * 0.85
			elif not on and light.energy != 0.0: light.energy = 0.0


func _retarget(glow: Sprite2D, building: Sprite2D, w: Dictionary) -> void:
	var folder := building.texture.resource_path.get_base_dir()
	if folder.get_file() == "parts_base": folder = folder.get_base_dir()
	var path := folder.path_join("glow").path_join(str(w.mask) + ".png")
	if not ResourceLoader.exists(path):
		path = ART_ROOT + "spring/glow/" + str(w.mask) + ".png"
	glow.texture = load(path) if ResourceLoader.exists(path) else null
	if glow.texture != null and glow.texture.get_size() != building.texture.get_size(): glow.texture = null
	glow.offset = building.offset
	glow.visible = glow.texture != null and float(w.level) > 0.01
