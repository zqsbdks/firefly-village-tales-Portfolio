extends Node2D
## 房子上会动的细节（2026-11-16，用户：灯笼、布帘、屋顶的猫、炉火都是静止的，要动起来）。清点和做法见 docs/art/房子动态细节_20261116.md。
## 切图（tools/art/house_motion/cut_parts.py）按 anim_parts.json 的部件框，从当季房子图和底图（parts_base/house_<名>.png）的差异里切出各层，
## 存 assets/map_world/<季节>/motion/（<房子>__<种类><序号>.png，位置和参数在 motion.json）。这个节点由 map_ambience.gd 扫描房子时挂在房子贴图下面：
## 有底图就把房子贴图换成底图、摆上各层；没底图就留整张图、各层只叠上去小幅摆（fixed，不收起）。按种类动——
## - swing（灯笼、吊灯）、cloth（布帘、暖帘、晾的衣服）：house_sway.gdshader，跟风力，雨天打湿；
## - fire（炉火）：叠加混合的火光一跳一跳，门口地上一圈忽明忽暗的光，偶尔飞火星；
## - water（水钵）轻晃；smoke（烟囱）用 house_fx.gd 冒烟；
## - cat（屋顶的猫）：assets/map_world/ambience/cat_01～12.png 逐帧，平时睡、甩尾巴、抬头、看人、伸懒腰、起身沿屋脊走两步再趴下、换姿势睡。
## 日夜和天气（2026-11-16 用户：可动的物体要考虑日夜和四季，晚上要有灯光；键见 docs/art/房子动态细节_20261116.md“配置格式”）：
## - hours 只在这几点之间出来（晾晒 6:00 晾、17:00 收，暖帘打烊收，猫夜里不在），rain = "hide" 雨雪天收起；进出都是淡入淡出；
##   某季不挂（seasons 写 hide）的部件切图时就不写进那一季的 motion.json；
## - light 到点亮灯（17:30 起渐亮到天亮）：本体按夜色倒数提亮、外面一团光，部件框底边中点正下方地上一圈暖光
##   （画法同 map_ambience.gd 的窗下光圈，画在地图“贴地”层）；炉火夜里压小，剩暗红光；
## - 猫 night = "sleep" 夜里只睡、"hide" 夜里不在。
## 换季：地图的 set_season 会把房子贴图换回那一季的原图，这里每帧看一眼，换成那一季补好的底并重摆各层（那一季没切就用原图、不摆层）；
## 自带贴图的部件（tex 里写 {季节}）换成当季那张，没有就用 spring 的。
## 只画东西，不挡路、不碰存档和结算；坐标都按房子原图的源像素（房子整体缩 0.25）。“减少动态效果”开着时全停住（猫只睡）。

const Env := preload("res://tools/art/map_format/map_env.gd")
const SHADER := preload("res://tools/art/map_format/house_sway.gdshader")
const HouseFx := preload("res://tools/art/map_format/house_fx.gd")
const DayNight := preload("res://tools/art/map_format/map_daynight.gd")
const LightKit := preload("res://tools/art/map_format/light_kit.gd")
const Villagers := preload("res://runtime/villagers.gd")
const ClearWorld := preload("res://runtime/clear_world.gd")
const Ruler = preload("res://ui/components/outdoor_scale.gd")
const CAT_DIR := "res://assets/map_world/ambience/"
## 猫的帧（cat_01～12）：1～3 趴着睡（尾巴不同）、4 抬头、5 看人、6 伸懒腰、7 坐、8 侧躺睡、9～12 走。
enum { SLEEP1 = 1, SLEEP2, SLEEP3, HEAD_UP, LOOK, STRETCH, SIT, SIDE_SLEEP, WALK1 }
## 猫帧画布里脚底中点的位置（源像素，见 cut_cat.py 的 CANVAS、BASE）。
const CAT_FOOT := Vector2(64, 98)

static var _json := {}   # 季节 → motion.json 的内容
static var _cat_tex := []
static var _glow_tex: Texture2D

var house: Sprite2D
var base_name := ""
var window_lit: Callable
var _season := ""
var _tex_path := ""
var _layers: Array = []   # {sp, mat, p 配置, a 现在的不透明度}
var _glow_share := 1.0
var _ground_share := 1.0
const USE_ADD_GROUND := false
var _closed: Array = []   # 打烊部件：{sp 门板的父节点, p, tex, a 拉上的程度 0～1, want, phase "" / keeper / move, kt, panels, keeper, shop, ...}
var _lights: Array = []   # {glow 光团（火没有）, body 本体层, p 灯的配置, at 光的中心（本节点坐标）, ph 相位, a 亮度, part 所属的层}
var _fires: Array = []    # {center, mouth, radius, acc}
var _ground: Node2D       # 房前地上的暖光（地图“贴地”层，叠加混合）
var _bottom := 0.0        # 房子图底边（本节点坐标）
var _sparks: Array = []   # [位置, 速度, 已过, 寿命]
var _cat: Sprite2D
var _cat_info := {}
var _cat_state := "sleep"
var _cat_t := 0.0         # 这个状态已过的秒数
var _cat_len := 10.0      # 这个状态要待多久
var _cat_x := 0.0         # 离原位横向偏多少（源像素）
var _cat_dir := -1.0      # 脸朝哪边（-1 左，帧是朝左画的）
var _cat_step := 0.0
var _cat_target := 0.0
var _cat_next := ""
var _wet := -1.0
var _motion := -1.0
var _t := 0.0
var _boost := Color.WHITE
var _rng := RandomNumberGenerator.new()


## map_ambience.gd 扫描时问：这张房子图有没有要动的细节（任一季有切层就算）。
static func covers(base: String) -> bool:
	for s in ["spring", "summer", "autumn", "winter"]:
		if _meta(s).has(base): return true
	return false


static func attach(o: Sprite2D, base: String, window_check := Callable()) -> Node2D:
	var n := Node2D.new()
	n.set_script(load("res://tools/art/map_format/house_motion.gd"))
	n.name = "动静_房子细节"
	n.set("house", o)
	n.set("base_name", base)
	n.set("window_lit", window_check)
	o.add_child(n)
	return n


static func _meta(season: String) -> Dictionary:
	if not _json.has(season):
		var p := "res://assets/map_world/%s/motion/motion.json" % season
		var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		_json[season] = d if d is Dictionary else {}
	return _json[season]


func _ready() -> void:
	_rng.seed = hash(base_name) + hash(str(house.position))
	if _glow_tex == null:
		_glow_tex = DayNight.soft_glow()   # 平滑衰减的光斑（2026-11-17，原来 64 像素的线性渐变放大后有色阶）
	if _cat_tex.is_empty():
		for i in 12:
			var p := CAT_DIR + "cat_%02d.png" % (i + 1)
			_cat_tex.append(load(p) if ResourceLoader.exists(p) else null)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m   # 自己画的火光、火星用叠加；子节点（各层）不继承
	_check_season()


## 房子图左上角在本节点里的位置（源像素）：房子贴图 centered=false、offset 是脚底中点对齐。
func _origin() -> Vector2:
	if house.centered: return -house.texture.get_size() / 2.0
	return house.offset


func _check_season() -> void:
	var tex := house.texture
	if tex == null: return
	var path := tex.resource_path
	if path == _tex_path: return
	var season := path.get_base_dir().get_file()
	# 地图换季（map_root.gd 的 set_season）按 spring_texture 找那一季的图；先记下原来的整张图，换成底图后它照样按整张图换季
	if not house.has_meta("spring_texture") and season in ["spring", "summer", "autumn", "winter"]:
		house.set_meta("spring_texture", path.replace("/%s/" % season, "/spring/"))
	var info: Dictionary = _meta(season).get(base_name, {})
	_clear()
	_season = season
	var base := str(info.get("base", ""))
	if base != "" and ResourceLoader.exists(base):
		if path != base: house.texture = load(base)
		_tex_path = base
	else:
		_tex_path = path
	var parts: Array = info.get("parts", [])
	if not parts.is_empty(): _build(season, parts)


func _clear() -> void:
	for c in get_children(): c.queue_free()
	_layers.clear()
	_closed.clear()
	_lights.clear()
	_fires.clear()
	_sparks.clear()
	_cat = null
	_wet = -1.0
	_motion = -1.0


func _build(season: String, parts: Array) -> void:
	var o := _origin()
	_bottom = o.y + house.texture.get_height()
	for p in parts:
		var kind := str(p.get("kind", ""))
		if kind == "smoke":
			if house.get_node_or_null("动画_smoke") != null: continue   # 场景里已经烤了一份烟（build_map_art.gd 的 HOUSE_FX），不再冒第二股
			var fx := Node2D.new()
			fx.set_script(HouseFx)
			fx.name = "烟_" + str(p.name)
			fx.set("kind", "smoke")
			fx.set("spread", 24.0)
			fx.position = o + _v(p.point)
			add_child(fx)
			continue
		if kind == "fire":
			var f := {"center": o + _v(p.center), "mouth": o + _v(p.mouth), "radius": float(p.get("radius", 30)), "acc": 0.0}
			_fires.append(f)
			if p.has("light"): _lights.append({"glow": null, "body": null, "p": p.light, "at": f.center, "foot": _foot(o, p), "w": _box_w(p),
				"ph": _rng.randf() * TAU, "a": 0.0, "part": null, "gl": _ground_light(o, p)})
			continue
		if kind == "cat":
			_cat_info = {"foot": o + _v(p.foot), "range": p.get("range", [p.foot[0] - 30, p.foot[0] + 30]), "foot_x": float(p.foot[0]),
				"night": str(p.get("night", "sleep")), "rain": str(p.get("rain", "hide")), "hours": p.get("hours", [])}
			_cat = Sprite2D.new()
			_cat.name = "猫"
			_cat.centered = false
			_cat.offset = -CAT_FOOT
			_cat_frame(SLEEP1)
			add_child(_cat)
			_cat_go("sleep")
			continue
		var path := "res://assets/map_world/%s/motion/%s__%s.png" % [season, base_name, p.name]
		if p.has("tex"):   # 自带贴图的部件：当季那张，没有就用春天的
			path = str(p.tex).replace("{季节}", season)
			if not ResourceLoader.exists(path): path = str(p.tex).replace("{季节}", "spring")
		if not ResourceLoader.exists(path): continue
		var sp := Sprite2D.new()
		sp.name = str(p.name)
		sp.texture = load(path)
		sp.centered = false
		sp.position = o + _v(p.pos)
		if kind == "closed":
			_closed_add(sp, p, o)
			continue
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("mode", {"swing": 0, "cloth": 1, "water": 2}.get(kind, 0))
		mat.set_shader_parameter("speed", float(p.get("speed", 1.0)))
		mat.set_shader_parameter("pivot_px", _v(p.pivot))
		mat.set_shader_parameter("amp", float(p.get("amp", 0.06)))
		mat.set_shader_parameter("cloth_len", sp.texture.get_height() - float(p.get("pad", 12)) - float(p.pivot[1]))
		mat.set_shader_parameter("lift", float(p.get("lift", 0.0)))
		mat.set_shader_parameter("phase", _rng.randf() * TAU)
		sp.material = mat
		add_child(sp)
		var shown := _shown(p)
		var layer := {"sp": sp, "mat": mat, "p": p, "a": 1.0 if shown else 0.0}
		sp.modulate.a = layer.a
		sp.visible = shown
		_layers.append(layer)
		if p.has("light"):
			var g := Sprite2D.new()
			g.texture = _glow_tex
			var cm := CanvasItemMaterial.new()
			cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			g.material = cm
			g.scale = Vector2.ONE * 1.6 * float(p.light.get("glow", 1.0))
			g.position = sp.position + sp.texture.get_size() / 2.0 + Vector2(0, 4)
			g.visible = false
			add_child(g)
			_lights.append({"glow": g, "body": sp, "p": p.light, "at": g.position, "foot": _foot(o, p), "w": _box_w(p),
				"ph": _rng.randf() * TAU, "a": 0.0, "part": layer, "steady": "窗" in str(p.get("part", "")), "gl": _ground_light(o, p)})
	# 2026-11-17 地面的光改成点光源（_ground_light），不再在地上盖一层叠加的光（像白雾）；这层只留给以后要的时候开
	if USE_ADD_GROUND and not _lights.is_empty() and _ground == null:
		_ground = Node2D.new()
		_ground.name = "动静_房前灯光_" + base_name
		var gm := CanvasItemMaterial.new()
		gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_ground.material = gm
		_ground.draw.connect(_draw_ground)
		var map: Node = house.get_parent().get_parent() if house.get_parent() != null else null
		var flat: Node = map.get_node_or_null("贴地") if map != null else null
		(flat if flat != null else self).add_child.call_deferred(_ground)


## 部件框底边中点正下方的地面（房子底边那一行），地上光圈画在这里；框宽给光圈定大小。
func _foot(o: Vector2, p: Dictionary) -> Vector2:
	var b: Array = p.get("box", [0, 0, 0, 0])
	return Vector2(o.x + (float(b[0]) + float(b[2])) * 0.5, _bottom)


## 照地面的灯（2026-11-17 用户：灯只照亮灯泡周围一圈像光球）：部件框底边中点正下方地上一盏点光源，
## 照亮路、墙脚和走过的人（照的是物件本身的颜色）；半径约 2.5～3 格，light.ground 调大小（0 不投）。
func _ground_light(o: Vector2, p: Dictionary) -> PointLight2D:
	var g := float(p.light.get("ground", 1.0))
	if g <= 0.0: return null
	return LightKit.ground_light(self, _foot(o, p) + Vector2(0, 16), 46.0 * g, Color(str(p.light.get("color", "#FFA050"))))


func _box_w(p: Dictionary) -> float:
	var b: Array = p.get("box", [0, 0, 0, 0])
	return float(b[2]) - float(b[0])


func _exit_tree() -> void:
	if _ground != null and is_instance_valid(_ground): _ground.queue_free()


## 现在几点（小时，带小数）在不在 [从, 到) 里；到比从小是跨半夜。
static func _in_hours(h: float, a: float, b: float) -> bool:
	return (h >= a and h < b) if a <= b else (h >= a or h < b)


## 这一件这会儿该不该出来：时段、雨雪。没底图的（fixed）收不起来，一直在。打烊部件是店不开的时候出来。
func _shown(p: Dictionary) -> bool:
	if str(p.get("kind", "")) == "closed": return not _shop_open(p)
	if p.get("shop_hours", false):   # “营业时挂，打烊收”（暖帘）
		if not p.has("room_id"): p["room_id"] = _room_of(p)
		if not _shop_open(p): return false
	if p.get("fixed", false): return true
	var h := Env.minute / 60.0
	var hrs: Array = p.get("hours", [])
	if hrs.size() == 2 and not _in_hours(h, float(hrs[0]), float(hrs[1])): return false
	if str(p.get("rain", "")) == "hide" and (Env.raining() or Env.weather == "snow"): return false
	return true


## 店这会儿开不开：写了 open [从, 到]（小时）就按它；否则按这家店的屋子（room，默认房子名对到的室内）
## 用 runtime/villagers.gd 的 door_open（营业时间、休息日、节日关门），和门口“打烊”提示同一套规则。
func _shop_open(p: Dictionary) -> bool:
	var op: Array = p.get("open", [])
	if op.size() == 2: return _in_hours(Env.minute / 60.0, float(op[0]), float(op[1]))
	var room := str(p.get("room_id", ""))
	if room == "" or Villagers.room(room).is_empty(): return true
	var weekday := (Env.day - 1) % 7 if Env.day > 0 else -1
	var festival := Env.day > 0 and Villagers.festival_on(Env.season, (Env.day - 1) % 28 + 1) != ""
	return Villagers.door_open(room, Env.minute, weekday, festival)


# ---------- 打烊部件（门板、雨户、拉门、卷帘） ----------
## 到点时这家店在屏幕里就播关门过程：店主先走到门口站一下（店主在的话）、回店里，然后门板一块块从一侧滑进来
## （slide_left 从左边、slide_right 从右边、split 两半从两边合拢，按 segments 分块，每块到位“咔嗒”一声），
## 卷帘类（drop）从上往下拉下来、配卷帘声；开门反过来，门开好后店主出来站一下。不在屏幕里到点的直接切成关好/开着的样子。
const CLOSE_TIME := 1.2      # 门板全部拉上的秒数（可在部件里写 time）
const KEEPER_TIME := 2.4     # 店主走出来、站一下、回去
const KEEPER_CELL := Vector2(96, 128)   # 村民走路图每格（4×4：朝下、朝上、朝左、朝右）


func _closed_add(sp: Sprite2D, p: Dictionary, o: Vector2) -> void:
	var tex: Texture2D = sp.texture
	sp.texture = null   # 只当门板的父节点
	add_child(sp)
	var room := _room_of(p)
	p["room_id"] = room
	var shop := ""
	var keeper_dir := ""
	var shops: Dictionary = Villagers.config().get("shops", {})
	for id in shops:
		if str(shops[id].get("area", "")) == room:
			shop = str(id)
			var ks: Array = shops[id].get("keepers", [])
			if not ks.is_empty(): keeper_dir = "res://assets/characters/%s/" % str(ks[0]).trim_prefix("npc.")
			break
	var size := tex.get_size()
	var b: Array = p.get("box", [0, 0, size.x, size.y])
	var door: Vector2 = _v(p.door) if p.has("door") else Vector2((float(b[0]) + float(b[2])) * 0.5, float(b[3]))
	var shut := _shown(p)
	var cl := {"sp": sp, "p": p, "tex": tex, "a": 1.0 if shut else 0.0, "want": shut, "phase": "", "kt": 0.0, "panels": [],
		"mode": _slide_mode(p), "shop": shop, "keeper": null, "keeper_dir": keeper_dir, "door": o + door, "seen": true, "check": 0.0,
		"rect": Rect2(o + Vector2(float(b[0]), float(b[1])), Vector2(float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))), "gap": null,
		"static": null, "offset": Vector2.ZERO}
	if p.has("doors_pos"):   # 整块替换的：框里门以外的部分（static）开始关门时淡入，门那块（{名}门.png）分扇滑
		var st := Sprite2D.new()
		st.texture = tex
		st.centered = false
		sp.add_child(st)
		cl.static = st
		var dp := str(tex.resource_path).get_basename() + "门.png"
		if ResourceLoader.exists(dp):
			cl.tex = load(dp)
			cl.offset = _v(p.doors_pos)
	_closed_panels(cl)
	if p.has("gap"):   # 门缝透光（铁匠铺：关了门炉子还没熄，门缝透一道暗红光）：画在门板上面，叠加混合
		var g := Node2D.new()
		g.name = "门缝光"
		var gm := CanvasItemMaterial.new()
		gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		g.material = gm
		g.draw.connect(_draw_gap.bind(cl))
		add_child(g)
		cl.gap = g
	_closed_draw(cl, false)
	_closed.append(cl)


## 这栋房子对应的店铺屋子：部件写了 room 用它，否则按房子名对到室内（clear_world.gd 的 TILE_TARGETS）。
func _room_of(p: Dictionary) -> String:
	var room := str(p.get("room", ""))
	if room == "": room = str(ClearWorld.TILE_TARGETS.get("room_" + base_name.trim_prefix("house_"), ""))
	return room


## 切换方式：slide_left / slide_right / split / drop / fade（旧写法 side+from、down 也认）。
static func _slide_mode(p: Dictionary) -> String:
	var m := str(p.get("slide", "slide_left"))
	if m == "side": return "slide_right" if str(p.get("from", "left")) == "right" else "slide_left"
	if m == "down": return "drop"
	return m


## 按 segments 把打烊图切成门板：数字 = 等分几块，列表 = 从左到右每块宽（源像素，总和对不上按比例缩）；不写按约 80 像素一块。
## 每块记从哪边进来（side -1 左、1 右）、同一边第几个到（j，离进口最远的先到）、同一边几块（g）。
func _closed_panels(cl: Dictionary) -> void:
	var size: Vector2 = cl.tex.get_size()
	var widths: Array = []
	var sg = cl.p.get("segments", 0)
	if cl.mode == "drop" or cl.mode == "fade":
		widths = [size.x]
	elif sg is Array and not sg.is_empty():
		var total := 0.0
		for w in sg: total += float(w)
		for w in sg: widths.append(float(w) * size.x / total)
	else:
		var n := int(sg) if int(sg) > 0 else (2 if cl.mode == "split" else maxi(1, roundi(size.x / 80.0)))
		for i in n: widths.append(size.x / n)
	var x := 0.0
	var left: Array = []
	var right: Array = []
	for w in widths:
		var ps := Sprite2D.new()
		ps.texture = cl.tex
		ps.centered = false
		ps.region_enabled = true
		cl.sp.add_child(ps)
		var pn := {"sp": ps, "x": x, "w": float(w), "side": -1, "j": 0, "g": 1, "done": cl.a >= 1.0}
		var mid := x + float(w) * 0.5
		if cl.mode == "slide_right" or (cl.mode == "split" and mid > size.x * 0.5): pn.side = 1
		(right if pn.side > 0 else left).append(pn)
		cl.panels.append(pn)
		x += float(w)
	# 离进口最远的先到：从左边进来的，最右那块先到
	for grp in [left, right]:
		grp.sort_custom(func(a, b2): return a.x > b2.x if a.side < 0 else a.x < b2.x)
		for j in grp.size():
			grp[j].j = j
			grp[j].g = grp.size()


## 按拉上的程度 a 摆门板；sound 为 true 时门板到位/离开、卷帘起落放声音。
func _closed_draw(cl: Dictionary, sound: bool) -> void:
	var size: Vector2 = cl.tex.get_size()
	var a: float = cl.a
	cl.sp.visible = a > 0.0
	if cl.static != null: cl.static.modulate.a = clampf(a * 4.0, 0.0, 1.0)
	for pn in cl.panels:
		var ps: Sprite2D = pn.sp
		if cl.mode == "fade":
			ps.position = cl.offset
			ps.region_rect = Rect2(Vector2.ZERO, size)
			ps.modulate.a = a
			continue
		if cl.mode == "drop":
			var h := roundf(size.y * a)
			ps.visible = h > 0.0
			ps.region_rect = Rect2(0, 0, size.x, h)   # 卷帘从上沿往下展开（画在打烊图里的东西不跟着往下滑）
			ps.position = cl.offset
			var down := a >= 1.0
			if sound and down != pn.done: _sfx("hit_wood" if down else "blind_roll")
			pn.done = down
			continue
		var q := clampf(a * pn.g - pn.j, 0.0, 1.0)
		var e := q * q * (3.0 - 2.0 * q)
		var x: float = lerpf(-pn.w, pn.x, e) if pn.side < 0 else lerpf(size.x, pn.x, e)
		var l := maxf(x, 0.0)
		var r := minf(x + pn.w, size.x)   # 进口外面的那截裁掉（门板从墙里的戸袋滑出来）
		ps.visible = q > 0.0 and r > l
		ps.region_rect = Rect2(pn.x + (l - x), 0, r - l, size.y)
		ps.position = cl.offset + Vector2(l, 0)
		var arrived := q >= 1.0
		if sound and arrived != pn.done: _sfx("hit_wood" if arrived else "shoji_slide", -6.0)
		pn.done = arrived


func _sfx(id: String, db := -4.0) -> void:
	var audio: Node = get_tree().root.get_node_or_null("Audio") if is_inside_tree() else null
	if audio != null and audio.has_method("sfx"): audio.sfx(id, db)


## 这家店在不在屏幕里（房子贴图和镜头看到的范围有交集）。
func _on_screen() -> bool:
	if not is_visible_in_tree() or house.texture == null: return false
	var vp := get_viewport()
	var view := vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	var r := Rect2(house.global_position + _origin() * house.global_scale, house.texture.get_size() * house.global_scale)
	return view.intersects(r)


## 店主在不在：农场画面接了 map_env.gd 的 keeper_check（按村民日程）就问它，没接（单独录像）算在。
func _keeper_ok(cl: Dictionary) -> bool:
	if cl.keeper_dir == "" or not ResourceLoader.exists(cl.keeper_dir + "walk.png"): return false
	if cl.shop == "" or not Env.keeper_check.is_valid(): return true
	return bool(Env.keeper_check.call(cl.shop))


func _closed_step(cl: Dictionary, delta: float) -> void:
	var want := _shown(cl.p)
	if not want:   # 开着的时候每秒记一次店主在不在（到点关门那一刻日程上店主可能已经算下班了）
		cl.check -= delta
		if cl.check <= 0.0:
			cl.check = 1.0
			cl.seen = _keeper_ok(cl)
	if want != cl.want:
		cl.want = want
		if _on_screen() and not Env.reduced:
			if want and cl.seen and _keeper_ok_art(cl):
				_keeper_start(cl)
			else:
				cl.phase = "move"
		else:
			cl.phase = ""
			cl.a = 1.0 if want else 0.0
			_keeper_stop(cl)
			_closed_draw(cl, false)
	if cl.gap != null: cl.gap.queue_redraw()
	match cl.phase:
		"keeper":
			cl.kt += delta
			_keeper_draw(cl)
			if cl.kt >= KEEPER_TIME:
				_keeper_stop(cl)
				cl.phase = "move" if cl.want and cl.a < 1.0 else ""
		"move":
			var target := 1.0 if cl.want else 0.0
			cl.a = move_toward(cl.a, target, delta / float(cl.p.get("time", CLOSE_TIME)))
			_closed_draw(cl, true)
			if cl.a == target:
				cl.phase = ""
				if not cl.want and _keeper_ok(cl): _keeper_start(cl)   # 开好门店主出来站一下


## 不播过程，直接切成现在该有的样子（录像换镜头、跳时间时用）。
func snap_closed() -> void:
	for cl in _closed:
		cl.want = _shown(cl.p)
		cl.a = 1.0 if cl.want else 0.0
		cl.phase = ""
		_keeper_stop(cl)
		_closed_draw(cl, false)


## 这一点被关上的门板挡住多少（0 没挡～1 全挡）：炉火、火星、炉火的地上光按它减。
func _covered(pt: Vector2) -> float:
	var c := 0.0
	for cl in _closed:
		if cl.rect.has_point(pt): c = maxf(c, cl.a)
	return c


## 门缝光：门全关上以后、到 gap_until（炉子熄火，默认 23 点）前，gap 框里一道窄的暖红光，夜里一闪一闪；熄火前一小时慢慢暗下去。
func _draw_gap(cl: Dictionary) -> void:
	var h := Env.minute / 60.0
	var until := float(cl.p.get("gap_until", 23.0))
	var lv := clampf((cl.a - 0.85) / 0.15, 0.0, 1.0) * clampf(until - h, 0.0, 1.0) * (1.0 if h >= 12.0 else 0.0)
	if lv <= 0.0: return
	var c: Node2D = cl.gap
	var b: Array = cl.p.gap
	var o := _origin()
	var r := Rect2(o + Vector2(float(b[0]), float(b[1])), Vector2(float(b[2]) - float(b[0]), float(b[3]) - float(b[1])))
	var night := _night()
	var k := _flicker(r.position.x) if night else 0.85
	var bo := _boost
	var w := r.size.x
	# 外面一团散开的红光、门缝本身一道亮的、地上门槛前一小片
	c.draw_texture_rect(_glow_tex, Rect2(r.get_center() - Vector2(w * 7.0, r.size.y * 0.65), Vector2(w * 14.0, r.size.y * 1.3)), false,
		Color(0.85 * bo.r, 0.2 * bo.g, 0.05 * bo.b, (0.6 if night else 0.15) * lv * k))
	c.draw_texture_rect(_glow_tex, Rect2(r.get_center() - Vector2(w * 2.0, r.size.y * 0.55), Vector2(w * 4.0, r.size.y * 1.1)), false,
		Color(1.0 * bo.r, 0.3 * bo.g, 0.08 * bo.b, (0.6 if night else 0.15) * lv * k))
	c.draw_rect(Rect2(r.get_center().x - w * 0.2, r.position.y, w * 0.4, r.size.y), Color(1.0 * bo.r, 0.45 * bo.g, 0.15 * bo.b, (0.8 if night else 0.3) * lv * k))
	c.draw_set_transform(Vector2(r.get_center().x, r.end.y + 6.0), 0.0, Vector2(1.0, 0.35))
	c.draw_texture_rect(_glow_tex, Rect2(-60, -60, 120, 120), false, Color(0.9 * bo.r, 0.25 * bo.g, 0.08 * bo.b, (0.5 if night else 0.1) * lv * k))
	c.draw_set_transform(Vector2.ZERO)


func _keeper_ok_art(cl: Dictionary) -> bool:
	return cl.keeper_dir != "" and ResourceLoader.exists(cl.keeper_dir + "walk.png")


func _keeper_start(cl: Dictionary) -> void:
	if cl.keeper == null:
		var k := Sprite2D.new()
		k.name = "店主"
		var path: String = cl.keeper_dir + "walk_%s.png" % _season
		k.texture = load(path if ResourceLoader.exists(path) else cl.keeper_dir + "walk.png")
		k.centered = false
		k.region_enabled = true
		k.offset = Vector2(-KEEPER_CELL.x * 0.5, -KEEPER_CELL.y + 2.0)
		add_child(k)
		cl.keeper = k
	cl.kt = 0.0
	cl.phase = "keeper"
	_keeper_draw(cl)


func _keeper_stop(cl: Dictionary) -> void:
	if cl.keeper != null:
		cl.keeper.queue_free()
		cl.keeper = null


## 店主：0～0.6 秒从门里走出来（朝下、渐显），站到 1.7 秒，再转身走回去（朝上、渐隐）。
func _keeper_draw(cl: Dictionary) -> void:
	var k: Sprite2D = cl.keeper
	if k == null: return
	var t: float = cl.kt
	var row := 0
	var frame := 0
	var dy := 0.0
	var alpha := 1.0
	if t < 0.6:
		dy = -20.0 * (1.0 - t / 0.6)
		alpha = t / 0.6
		frame = int(t * 8.0) % 4
	elif t > 1.7:
		var u := clampf((t - 1.7) / (KEEPER_TIME - 1.7), 0.0, 1.0)
		row = 1
		dy = -20.0 * u
		alpha = 1.0 - u
		frame = int(t * 8.0) % 4
	k.region_rect = Rect2(Vector2(frame, row) * KEEPER_CELL, KEEPER_CELL)
	k.position = cl.door + Vector2(0, dy)
	k.modulate.a = alpha


## 灯这会儿亮不亮：在 light 的时段里，或者常暗的地方（洞里）夜色已经压下来。全天（0～24）的一直亮。
func _lit(lp: Dictionary) -> bool:
	var a := float(lp.get("from", 17.5))
	var b := float(lp.get("to", 6.0))
	if a <= 0.0 and b >= 24.0: return true
	return _in_hours(Env.minute / 60.0, a, b) or _night()


func _light_on(l: Dictionary) -> bool:
	if l.part != null and l.part.a <= 0.0: return false
	if l.get("steady", false) and window_lit.is_valid(): return bool(window_lit.call())
	return _lit(l.p)


func _v(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _process(delta: float) -> void:
	_check_season()
	for cl in _closed: _closed_step(cl, delta)
	if not is_visible_in_tree(): return
	_t += delta
	var wet := 1.0 if Env.raining() else 0.0
	var motion := 0.0 if Env.reduced else 1.0
	if wet != _wet or motion != _motion:
		_wet = wet
		_motion = motion
		for l in _layers:
			if l.mat == null: continue
			l.mat.set_shader_parameter("wet", wet)
			l.mat.set_shader_parameter("motion", motion)
	_boost = _night_boost()
	var night := _night()
	var fade := delta / 0.8
	for l in _layers:
		var want := 1.0 if _shown(l.p) else 0.0
		if l.a != want:
			l.a = move_toward(l.a, want, fade)
			l.sp.modulate.a = l.a
			l.sp.visible = l.a > 0.0
	var bodies := 0
	for l in _lights: if l.glow != null and l.a > 0.0: bodies += 1
	_glow_share = 1.0 / sqrt(maxf(bodies, 1.0))
	var grounds := 0
	for l in _lights: if l.get("gl") != null and l.a > 0.0: grounds += 1
	_ground_share = 1.0 / sqrt(maxf(grounds, 1.0))
	for l in _lights:
		var on := _light_on(l)
		l.a = move_toward(l.a, 1.0 if on else 0.0, fade)
		var lv: float = l.a * (l.part.a if l.part != null else 1.0)
		var col := Color(str(l.p.get("color", "#FFA050")))
		# 纸灯笼里是烛火：按火的闪法轻轻跳（幅度是火的三成）；带“窗”的是电灯窗光，稳定不闪（2026-11-17 光照整改）
		var f := 0.0 if l.get("steady", false) else (LightKit.flicker(_t, l.ph) - 0.86) * 0.35
		l["f"] = f
		if l.body != null:
			# 点着的灯：本体按昼夜压暗的倒数提亮七成（压暗后看着还亮）
			var lit := Color.WHITE.lerp(_boost, 0.7 * lv)
			(l.body.material as ShaderMaterial).set_shader_parameter("lit", Vector3(lit.r, lit.g, lit.b))
		var gl: PointLight2D = l.get("gl")
		if gl != null:   # 地面那片光：一排挨着的灯按投地光的灯数开方摊薄；火跟着火苗跳、被关上的门挡住就没了
			var fire: bool = l.glow == null
			var k := LightKit.flicker(_t, l.ph) if fire else 1.0 + f
			var e := lv * k * _ground_share * (1.0 - _covered(l.at) if fire else 1.0) * (0.7 if fire and night else 1.0)
			gl.visible = e > 0.01
			gl.energy = e
		if l.glow != null:
			l.glow.visible = lv > 0.0
			# 一栋好几盏挨着的灯（斗虫塔、集会所一排）：本体外那团光按亮灯数开方摊薄，叠在一起不发白
			l.glow.modulate = Color(col.r * _boost.r, col.g * _boost.g, col.b * _boost.b, (0.68 + f) * lv * (1.0 if night else 0.5) * _glow_share)
	if _ground != null and is_instance_valid(_ground) and _ground.is_inside_tree():
		_ground.global_transform = get_global_transform()
		_ground.queue_redraw()
	if _cat != null: _cat_tick(delta)
	if not _fires.is_empty():
		_fire_tick(delta)
		queue_redraw()


## 天黑没有：到点（傍晚六点）就算，洞里这类常暗的地方看昼夜压暗的色调（同 house_fx.gd）。
func _night() -> bool:
	if Env.minute >= 1080 or Env.minute < 330: return true
	var t := get_tree().get_first_node_in_group("day_tint") as CanvasModulate
	return t != null and t.color.v < 0.9


## 昼夜压暗（farm.gd 的 CanvasModulate，分组 day_tint）的倒数：自己发光的东西乘上它，压暗以后还是原来的亮度。
func _night_boost() -> Color:
	var t := get_tree().get_first_node_in_group("day_tint") as CanvasModulate
	if t == null: return Color.WHITE
	return Color(1.0 / maxf(t.color.r, 0.2), 1.0 / maxf(t.color.g, 0.2), 1.0 / maxf(t.color.b, 0.2))


# ---------- 炉火 ----------

func _flicker(seed_: float) -> float:
	if Env.reduced: return 0.85
	# 几个不同快慢的起伏叠起来，再偶尔猛地一窜（风箱拉一下）
	var k := 0.72 + sin(_t * 9.1 + seed_) * 0.14 + sin(_t * 15.7 + seed_ * 2.3) * 0.1 + sin(_t * 23.0 + seed_ * 0.7) * 0.07
	var flare := maxf(sin(_t * 0.9 + seed_) * sin(_t * 2.3), 0.0)
	return k + flare * flare * 0.35


func _fire_tick(delta: float) -> void:
	for f in _fires:
		if Env.reduced: break
		f.acc += delta * (0.4 if _night() else 3.0)   # 白天每秒约三颗火星，夜里压了火偶尔一颗
		while f.acc >= 1.0:
			f.acc -= 1.0
			if _sparks.size() < 14 and _covered(f.center) < 0.5:
				_sparks.append([f.mouth + Vector2(_rng.randf_range(-12, 12), 0), Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-70, -40)), 0.0, _rng.randf_range(0.5, 1.0)])
	var keep: Array = []
	for s in _sparks:
		s[2] += delta
		if s[2] >= s[3]: continue
		s[1].x += (Env.wind - 1.0) * 20.0 * delta
		s[0] += s[1] * delta
		keep.append(s)
	_sparks = keep


func _draw() -> void:
	var night := _night()
	var b := _boost
	for f in _fires:
		var vis := 1.0 - _covered(f.center)   # 打烊关了门，炉火被门板挡住（门缝光另画）
		if vis <= 0.0: continue
		var k := _flicker(f.center.x) * vis
		# 白天营业：火光一跳一跳、亮黄；夜里压小，只剩暗红的一团照着炉口
		var r: float = f.radius * (0.9 + 0.15 * k) * (0.65 if night else 1.0)
		var outer := Color(0.8, 0.18, 0.06) if night else Color(1.0, 0.45, 0.12)
		var core := Color(0.9, 0.3, 0.1) if night else Color(1.0, 0.8, 0.35)
		draw_texture_rect(_glow_tex, Rect2(f.center - Vector2(r, r) * 2.0, Vector2(r, r) * 4.0), false,
			Color(outer.r * b.r, outer.g * b.g, outer.b * b.b, (0.45 if night else 0.28) * k))
		draw_texture_rect(_glow_tex, Rect2(f.center - Vector2(r, r) * 0.7, Vector2(r, r) * 1.4), false,
			Color(core.r * b.r, core.g * b.g, core.b * b.b, (0.5 if night else 0.6) * k))
		# 炉口里叠一层跳动的火苗（夜里压了火，火苗矮一半、暗一些）
		LightKit.flame(self, f.center + Vector2(0, f.radius * 0.45), f.radius * (0.6 if night else 1.1), _t, f.center.x, b, (0.55 if night else 0.9) * vis)
	for s in _sparks:
		var a: float = 1.0 - s[2] / s[3]
		draw_rect(Rect2(s[0] - Vector2(2, 2), Vector2(4, 4)), Color(1.0 * b.r, (0.7 * a + 0.2) * b.g, 0.2 * b.b, a))


## 地上的暖光：每盏亮着的灯在部件框底边中点正下方的地上投一圈（画法同 map_ambience.gd 的窗下光圈：
## 压扁成 0.45 的圆斑、乘夜色倒数、叠加混合）；一排灯按投地光的灯数开方摊薄，不会叠成一条亮带。炉火夜里压小。
func _draw_ground() -> void:
	var night := _night()
	var n := 0
	for l in _lights: if float(l.p.get("ground", 0.0)) > 0.0: n += 1
	var share := 1.0 / sqrt(maxf(n, 1.0))
	for l in _lights:
		var lv: float = l.a * (l.part.a if l.part != null else 1.0) * share * (1.0 - _covered(l.at) if l.glow == null else 1.0)
		var g := float(l.p.get("ground", 0.0))
		if lv <= 0.0 or g <= 0.0: continue
		var col := Color(str(l.p.get("color", "#FFA050")))
		var fire: bool = l.glow == null
		var k := _flicker(l.ph) if fire else 1.0 + float(l.get("f", 0.0)) * 1.5   # 灯笼的地上光圈跟着烛火轻轻跳
		var a := (0.9 if night else 0.08) * lv * k * (0.6 if fire and night else 1.0)
		var r := maxf(float(l.w) * 0.75, 48.0) * g * (0.7 if fire and night else 1.0) * 1.9   # 2026-11-17 夜色更深后调亮一档
		var c: Vector2 = l.foot + Vector2(0, 12)
		_ground.draw_set_transform(c, 0.0, Vector2(1.0, 0.45))
		_ground.draw_texture_rect(_glow_tex, Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(col.r * _boost.r, col.g * _boost.g, col.b * _boost.b, a))
	_ground.draw_set_transform(Vector2.ZERO)


# ---------- 屋顶的猫 ----------

func _cat_go(state: String) -> void:
	_cat_state = state
	_cat_t = 0.0
	match state:
		"sleep", "side_sleep": _cat_len = _rng.randf_range(12.0, 24.0)
		"head_up": _cat_len = _rng.randf_range(2.5, 4.5)
		"look": _cat_len = _rng.randf_range(1.5, 3.0)
		"stretch": _cat_len = 1.6
		"sit": _cat_len = _rng.randf_range(1.5, 3.0)
		"walk":
			var r: Array = _cat_info.range
			var here: float = _cat_info.foot_x + _cat_x
			var to := clampf(here + _rng.randf_range(18.0, 34.0) * (1.0 if _rng.randf() < 0.5 else -1.0), float(r[0]), float(r[1]))
			if absf(to - here) < 8.0: to = clampf(here - (to - here) * 3.0, float(r[0]), float(r[1]))
			_cat_target = to - _cat_info.foot_x
			_cat_dir = signf(_cat_target - _cat_x) if _cat_target != _cat_x else _cat_dir
			_cat_len = 99.0
	_cat_step = 0.0


func _cat_frame(i: int) -> void:
	var t: Texture2D = _cat_tex[i - 1]
	if t == null: return
	_cat.texture = t
	_cat.scale = Vector2.ONE * Ruler.fit(Ruler.bounds(t).size,Ruler.frame_tiles("pet")) / absf(house.scale.x)


func _cat_tick(delta: float) -> void:
	# 下雨躲起来、夜里不在（night = hide）或只睡（sleep）、时段和季节外不在；“减少动态效果”时一直趴着睡
	var away: bool = (_cat_info.rain == "hide" and Env.raining()) or (_cat_info.night == "hide" and _night()) \
		or not _shown({"hours": _cat_info.hours, "rain": _cat_info.rain})
	_cat.visible = not away
	if away and _cat_state not in ["sleep", "side_sleep"]: _cat_go("sleep")
	_cat.position = _cat_info.foot + Vector2(_cat_x, 0)
	_cat.flip_h = _cat_dir > 0.0
	if Env.reduced:
		_cat_frame(SLEEP1)
		return
	_cat_t += delta
	var near := Env.player != Vector2.INF and house.is_inside_tree() and \
		(house.global_position + Vector2(0, -house.texture.get_height() * house.scale.y * 0.5)).distance_to(Env.player) < 70.0
	match _cat_state:
		"sleep", "side_sleep":
			var side := _cat_state == "side_sleep"
			var f := SIDE_SLEEP if side else SLEEP1
			if not side:
				# 隔几秒甩一下尾巴：1→2→1→3→1，每帧 0.22 秒
				var cyc := fmod(_cat_t, 6.5)
				if cyc > 5.4: f = [SLEEP2, SLEEP1, SLEEP3, SLEEP1, SLEEP1][int((cyc - 5.4) / 0.22) % 5]
			_cat_frame(f)
			# 呼吸：轻轻一起一伏
			_cat.scale.y *= 1.0 + sin(_cat_t * 2.4) * 0.018
			if _cat_t >= _cat_len:
				if _night(): _cat_go("side_sleep" if _rng.randf() < 0.4 else "sleep")
				else:
					var r := _rng.randf()
					_cat_go("head_up" if r < 0.45 else "stretch" if r < 0.8 else "side_sleep" if not side else "sleep")
			elif near and _cat_t > 1.0 and _rng.randf() < delta * 0.5:
				_cat_go("head_up")
		"head_up":
			_cat_frame(HEAD_UP)
			if near and _cat_t > 0.6: _cat_go("look")
			elif _cat_t >= _cat_len: _cat_go("sleep")
		"look":
			_cat_frame(LOOK)
			if _cat_t >= _cat_len: _cat_go("head_up" if near else "sleep")
		"stretch":
			_cat_frame(HEAD_UP if _cat_t < 0.4 else STRETCH)
			if _cat_t >= _cat_len: _cat_go("sit")
		"sit":
			_cat_frame(SIT)
			if _cat_t >= _cat_len:
				if _cat_next == "lie":
					_cat_next = ""
					_cat_go("sleep" if _rng.randf() < 0.6 else "side_sleep")
				else:
					_cat_next = "lie"
					_cat_go("walk")
		"walk":
			_cat_step += delta
			_cat_frame(WALK1 + int(_cat_step / 0.16) % 4)
			var speed := 22.0
			var d := _cat_target - _cat_x
			if absf(d) <= speed * delta:
				_cat_x = _cat_target
				_cat_go("sit")
			else:
				_cat_x += signf(d) * speed * delta
