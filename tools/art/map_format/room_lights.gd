extends Node2D
## 村民屋里夜里的灯（2026-11-17 主管：村民家室内夜里没有灯光，只有玩家自己家有；照玩家家的做法加）。
## farm.gd 给每间村民屋子（clear_world 的室内图、villagers.json 的 rooms 里有这间）挂一个：
## - 天黑（同家具开关的 dark）起屋里亮灯：看不见的顶灯按地板铺开当基础照明，屋里的灯具（config/room_lights.json 的 textures、
##   家具开关规则里登记成灯和火的家具）各自照出一团平滑暖光（light_kit.gd 的光斑），火、电视会跳；
## - 按住户作息：这户人都上床了就熄灯，只剩门口垫子、楼梯处的小夜灯；早上最早起的人起床前也不亮；
## - 店面：靠近柜台、货架的顶灯算店里的灯，过了营业时间（villagers.gd 的 door_open）就关；没有住户的屋子（集会所这类）打烊就全关。
## 照亮靠点光源（同 area_view.gd 自家的做法）；所有地图在同一张画布上，点光源会照到别的图，所以只在这张图是当前地图时开着
## （地图不是当前图时 farm.gd 把它的 process_mode 设成 DISABLED，这个节点自己一直跑，看见就关灯）。屋里整屏的压暗在 farm.gd 的 _area_tint。

const LightKit := preload("res://tools/art/map_format/light_kit.gd")
const Env := preload("res://tools/art/map_format/map_env.gd")
const Villagers := preload("res://runtime/villagers.gd")
const FurnitureSwitch := preload("res://runtime/furniture_switch.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const PATH := "res://config/room_lights.json"
const TILE := 16.0

var room_id := ""        ## 地图编号（room_grocery、room_grocery_2f……）
var _rules: Dictionary
var _lights: Array = []  ## {at, r, color, kind, shop, night, node(PointLight2D), lv}
var _glow: Node2D
var _active := false
var _t := 0.0
var _household := []     ## [最早起床, 最晚上床]（分钟），空 = 没有住户
var _room := ""          ## villagers.json 的 rooms 编号（二楼按一楼算）
var _scanned := false    ## 第一次成为当前地图时才扫描摆设、排灯（开机时 49 间屋子一起排太费）
var _swaps: Array = []   ## 有亮版贴图的灯（2026-11-22 室内变体 *_on.png）：{sprite, off, on, light}，亮灯时换成亮版


static func rules() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed if parsed is Dictionary else {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rules = rules()
	_room = room_id.trim_suffix("_2f").trim_suffix("_3f")
	var r: Dictionary = Villagers.room(_room)
	var hh := str(r.get("household", ""))
	if hh != "":
		var wake := 1440
		var sleep := 0
		for p in Villagers.config().get("people", {}).values():
			if str(p.get("household", "")) != hh: continue
			wake = mini(wake, int(p.get("wake", 360)))
			sleep = maxi(sleep, int(p.get("sleep", 1320)))
		if sleep > 0: _household = [wake, sleep]
	_glow = Node2D.new()
	_glow.name = "屋里灯光晕"
	_glow.z_index = 40
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = m
	_glow.draw.connect(_draw_glow)
	add_child(_glow)


func _scan() -> void:
	var map := get_parent()
	var objects: Node = map.get_node_or_null("摆设")
	if objects == null: return
	var sprites: Array = objects.get_children()
	var flat: Node = map.get_node_or_null("贴地")   # 墙上的壁灯摆在贴地层（2026-11-22）
	if flat != null: sprites += flat.get_children().filter(func(o): return o is Sprite2D and String(o.name).contains("lamp_"))
	var tex_rules: Dictionary = _rules.get("textures", {})
	var shop_words: Array = _rules.get("shop_words", [])
	var shop_spots: Array = []
	for o in sprites:
		if not o is Sprite2D or o.texture == null: continue
		var name: String = (o as Sprite2D).texture.resource_path.get_file().get_basename()
		var base := name
		for suf in ["_down_map", "_up_map", "_left_map", "_right_map", "_map"]: base = base.trim_suffix(suf)
		var foot: Vector2 = o.position
		for w in shop_words:
			if str(w) in name:
				shop_spots.append(foot)
				break
		if base == "doormat" or base.begins_with("home_stairs"):
			var nl: Dictionary = _rules.get("night_light", {})
			_add(foot + Vector2(0, -6), float(nl.get("r", 20)), Color(str(nl.get("color", "ffc890"))), "night", float(nl.get("energy", 0.55)))
			continue
		var g: Dictionary = {}
		if tex_rules.has(base):
			g = tex_rules[base]
		else:   # 家具开关规则里登记的灯、火（贴图 f02_06 → furn_f02_06，D11 → decor_d11）
			for item in ["furn_" + base, "decor_" + base.to_lower(), base]:
				var fr := FurnitureSwitch.rule(item)
				if fr.get("glow") is Dictionary and str(fr.get("kind", "")) in ["light", "fire", "kotatsu"]:
					g = {"kind": {"light": "lamp"}.get(str(fr.kind), str(fr.kind)), "at": fr.glow.at, "r": fr.glow.get("r", 30), "color": fr.glow.get("color", "ffd88a")}
					break
		if g.is_empty(): continue
		var at: Array = g.get("at", [0, -10])
		var lift := Vector2.ZERO
		if g.has("lift_from_sprite"):   # 摆在家具上的小灯：光晕跟着图走（图的竖向 at 处），不按脚底
			var used := (o as Sprite2D).texture.get_image().get_used_rect()
			lift = Vector2(0, (o.offset.y + used.position.y + used.size.y * float(g.lift_from_sprite)) * o.scale.y)
			at = [0, 0]
		_add(foot + lift + Vector2(float(at[0]), float(at[1])), float(g.get("r", 30)), Color(str(g.get("color", "ffd88a"))), str(g.get("kind", "lamp")), float(_rules.get("energy", 1.05)))
		var on_path: String = (o as Sprite2D).texture.resource_path.get_basename() + "_on.png"
		if ResourceLoader.exists(on_path):
			_swaps.append({"sprite": o, "off": (o as Sprite2D).texture, "on": load(on_path), "light": _lights[-1]})
	# 顶灯：地板上每 spacing 格一盏（看不见，只照亮）
	var c: Dictionary = _rules.get("ceiling", {})
	var f: Dictionary = TileMaps.facts(room_id) if TileMaps.MAPS.has(room_id) else {}
	if f.is_empty(): return
	var size: Vector2i = f.size
	var step := int(c.get("spacing", 7))
	for y in range(step / 2, size.y, step):
		for x in range(step / 2, size.x, step):
			var best := Vector2i(-1, -1)
			for dy in range(-step / 2, step / 2 + 1):   # 这一格挡着就在附近找一格能走的
				for dx in range(-step / 2, step / 2 + 1):
					var p := Vector2i(x + dx, y + dy)
					if p.x < 0 or p.y < 0 or p.x >= size.x or p.y >= size.y: continue
					if f.blocked[p.y * size.x + p.x] == 1: continue
					if best.x < 0 or Vector2(p - Vector2i(x, y)).length() < Vector2(best - Vector2i(x, y)).length(): best = p
			if best.x < 0: continue
			var at := (Vector2(best) + Vector2(0.5, 0.5)) * TILE
			var shop: bool = shop_spots.any(func(s): return s.distance_to(at) < step * TILE * 0.7)
			_add(at, float(c.get("r", 52)), Color(str(c.get("color", "ffd9a0"))), "ceiling", float(c.get("energy", 0.9)), shop)


func _add(at: Vector2, r: float, color: Color, kind: String, energy: float, shop := false) -> void:
	_lights.append({"at": at, "r": r, "color": color, "kind": kind, "shop": shop, "node": null, "lv": 0.0, "base": energy,
		"seed": at.x * 0.37 + at.y})


## 点光源只在这间是当前地图时建着（离开就删），场景里不长期挂着几百盏关着的灯。
func _make_nodes() -> void:
	for l in _lights:
		var n := PointLight2D.new()
		n.texture = LightKit.light_texture()
		n.texture_scale = float(l.r) * float(_rules.get("light_scale", 2.4)) * 2.0 / float(n.texture.get_width())
		n.color = l.color
		n.energy = 0.0
		n.enabled = false
		n.position = l.at
		add_child(n)
		l.node = n


func _free_nodes() -> void:
	for l in _lights:
		if l.node != null: (l.node as Node).queue_free()
		l.node = null


## 住户醒着没有（没有住户的屋子按营业时间）。
func _awake(m: int) -> bool:
	if _household.is_empty(): return _open(m)
	var wake: int = _household[0]
	var sleep: int = _household[1]
	return m >= wake and m < sleep if wake <= sleep else (m >= wake or m < sleep)


func _open(m: int) -> bool:
	var weekday := (Env.day - 1) % 7 if Env.day > 0 else -1
	var festival := Env.day > 0 and Villagers.festival_on(Env.season, (Env.day - 1) % 28 + 1) != ""
	return Villagers.door_open(_room, m, weekday, festival)


## 这一盏这会儿该亮多少（0～1）。
func _want(l: Dictionary, m: int, dark: bool) -> float:
	if not dark and l.kind != "fire" and l.kind != "tv": return 0.0
	match str(l.kind):
		"night": return 1.0 if dark else 0.0
		"tv":
			var h: Array = _rules.get("tv_hours", [1140, 1320])
			return 1.0 if _awake(m) and m >= int(h[0]) and m < int(h[1]) else 0.0
		"fire":
			return (1.0 if dark else 0.0) if _awake(m) else 0.0
	if not _awake(m): return 0.0
	if l.shop and not _open(m): return 0.0
	return 1.0


func _process(delta: float) -> void:
	var active: bool = get_parent().process_mode != Node.PROCESS_MODE_DISABLED and get_parent().is_visible_in_tree()
	if not active:
		if _active:
			_active = false
			_free_nodes()
			_glow.queue_redraw()
		return
	var first := not _active
	if first:
		if not _scanned:
			_scanned = true
			_scan()
		_make_nodes()
	_active = true
	_t += delta
	var m := Env.minute
	var dark := FurnitureSwitch.dark(m)
	for l in _lights:
		var want := _want(l, m, dark)
		l.lv = want if first else move_toward(float(l.lv), want, delta / 0.6)
		var k := 1.0
		if l.kind == "fire": k = LightKit.flicker(_t, l.seed)
		elif l.kind == "tv": k = 0.75 + 0.25 * absf(sin(_t * 3.1 + l.seed)) * absf(sin(_t * 7.7))   # 电视画面一闪一闪
		var node: PointLight2D = l.node
		node.enabled = l.lv > 0.01
		node.energy = float(l.base) * float(l.lv) * k
	for sw in _swaps:
		var sp: Sprite2D = sw.sprite
		if is_instance_valid(sp): sp.texture = sw.on if float(sw.light.lv) > 0.5 else sw.off
	_glow.queue_redraw()


## 灯具本身那一团光、火苗（顶灯和小夜灯不画，只照亮）。
func _draw_glow() -> void:
	if not _active: return
	var boost := LightKit.boost_of(get_tree(), 0.3)
	for l in _lights:
		if l.lv <= 0.01 or l.kind == "ceiling": continue
		var c: Color = l.color
		var cc := Color(c.r * boost.r, c.g * boost.g, c.b * boost.b)
		match str(l.kind):
			"fire":
				var f := LightKit.flicker(_t, l.seed)
				LightKit.glow(_glow, l.at, float(l.r) * 0.7 * (0.9 + 0.12 * f), cc, 0.35 * f * float(l.lv))
				LightKit.flame(_glow, l.at + Vector2(0, float(l.r) * 0.12), float(l.r) * 0.3, _t, l.seed, boost, 0.8 * float(l.lv))
			"night":
				LightKit.glow(_glow, l.at, float(l.r), cc, 0.18 * float(l.lv), 0.5)
			"tv":   # 电视屏幕那团光淡一些（太亮在墙上看着像个白点）
				LightKit.glow(_glow, l.at, float(l.r) * 0.5, cc, 0.16 * float(l.lv))
			_:
				LightKit.glow(_glow, l.at, float(l.r) * 0.6, cc, 0.35 * float(l.lv))
