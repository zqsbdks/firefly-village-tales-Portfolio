extends SceneTree
## 全村房子会动的部件走查录像（2026-11-17，主管：房子重画 44 栋合进 main 后把组件接到全村，录白天、黄昏关店、夜里亮灯、换一季）。
## 不进游戏流程：一段一段地摆地图场景和地图环境节点（map_ambience.gd → house_motion.gd），时间、天气、季节写进 map_env.gd，
## 夜色照 farm.gd 的 day_tint 自己压一层；镜头从一栋房子平移到另一栋，主角在镜头下方跟着走。
## 录像：Godot_console --path . --resolution 1280x720 --script res://tools/art/house_motion/record_village.gd --write-movie <输出.avi> --fixed-fps 30
## 原片放 .test_runs/，不进仓库。

const Env := preload("res://tools/art/map_format/map_env.gd")
const MapAmbience := preload("res://tools/art/map_format/map_ambience.gd")
const Rec := preload("res://tools/art/house_motion/record_sample.gd")
const SCENES := "res://tools/art/map_grid/scenes/%s.tscn"
## [地图, 从哪栋, 到哪栋, 秒, 镜头缩放, 开始分钟, 结束分钟, 季节, 天气]
const SHOTS := [
	["shop_street", "house_杂货店", "house_餐馆", 7.0, 2.4, 600, 610, "spring", "sun"],          # 白天：晾衣、暖帘、灯笼随风
	["shop_street", "house_铁匠铺", "house_铁匠铺", 8.0, 2.4, 957, 963, "spring", "sun"],        # 16:00 铁匠铺打烊：店主出来、两扇门合拢
	["shop_street", "house_杂货店", "house_杂货店", 7.0, 2.4, 1018, 1022, "spring", "sun"],      # 17:00 杂货店卷帘拉下、晾衣收起
	["shop_street", "house_集会所", "house_斗虫塔", 7.0, 2.4, 1250, 1265, "spring", "sun"],      # 夜里：灯笼亮、地上暖光，21:00 集会所拉门关上
	["sakurazaka", "house_村务所", "house_村务所", 7.0, 2.4, 1170, 1180, "spring", "sun"],         # 樱坂傍晚到夜里亮灯
	["misake", "house_拜殿", "house_拜殿", 7.0, 2.4, 1200, 1210, "spring", "sun"],           # 神社夜里
	["furinkoji", "house_久野家", "house_久野家", 7.0, 2.4, 660, 670, "summer", "sun"],          # 换季：夏天风铃挂出来
	["shiomi_harbor", "house_滨野家", "house_滨野家", 4.0, 2.4, 600, 605, "summer", "rain"],     # 下雨晾的鱼干、衣服收起
	["shiomi_harbor", "house_滨野家", "house_滨野家", 5.0, 2.4, 610, 620, "summer", "sun"],        # 雨停又晾出来
	["shop_street", "house_铁匠铺", "house_铁匠铺", 8.0, 2.4, 537, 543, "winter", "sun"],        # 冬天 9:00 铁匠铺开门
	["shop_street", "house_杂货店", "house_木工坊", 6.0, 2.4, 700, 710, "autumn", "sun"],        # 秋天的商店街
]
## 夜景（2026-11-17 用户：路灯光一圈一圈、御岳拜殿灯笼光被裁成长方形；改完录夜里商店街、御岳、樱坂）：加 -- night
const NIGHT_SHOTS := [
	["shop_street", "house_集会所", "house_斗虫塔", 7.0, 2.4, 1350, 1360, "spring", "sun"],
	["shop_street", "house_杂货店", "house_餐馆", 7.0, 2.4, 1420, 1430, "spring", "sun"],
	["misake", "house_拜殿", "house_拜殿", 6.0, 3.0, 1350, 1360, "spring", "sun"],
	["misake", "house_社务所", "house_神官住处", 6.0, 2.4, 1420, 1430, "spring", "sun"],
	["sakurazaka", "house_村务所", "house_村务所", 6.0, 2.4, 1350, 1360, "spring", "sun"],
	["sakurazaka", "house_诊所", "house_诊所", 5.0, 2.4, 1420, 1430, "spring", "sun"],
]
var list: Array = SHOTS

var map: Node2D
var map_name := ""
var cam: Camera2D
var dusk: CanvasModulate
var hero: Node2D
var houses := {}
var shot := -1
var shot_t := 0.0
var shot_len := 0.0
var a_pos := Vector2.ZERO
var b_pos := Vector2.ZERO


func _initialize() -> void:
	if "night" in OS.get_cmdline_user_args(): list = NIGHT_SHOTS
	Env.wind = 1.0
	RenderingServer.global_shader_parameter_set("wind_strength", 1.0)


func _load_map(name: String) -> void:
	if map != null:
		map.queue_free()
	map_name = name
	map = load(SCENES % name).instantiate()
	root.add_child(map)
	var amb := MapAmbience.new()
	amb.name = "动静"
	map.add_child.call_deferred(amb)
	dusk = CanvasModulate.new()
	dusk.add_to_group("day_tint")
	map.add_child(dusk)
	cam = Camera2D.new()
	map.add_child(cam)
	cam.make_current.call_deferred()
	houses.clear()
	for o in map.get_node("摆设").get_children():
		if o is Sprite2D and o.texture != null:
			houses[o.texture.resource_path.get_file().get_basename()] = o
	hero = Node2D.new()
	for layer in ["body", "bottom", "top", "shoes"]:   # ui/clear_farm/prop.gd 的 HERO_LAYERS，走路图 8×4 格：朝下、朝上、朝左、朝右
		var sp := Sprite2D.new()
		sp.texture = load("res://assets/characters/protagonist/walk_%s.png" % layer)
		sp.region_enabled = true
		sp.centered = false
		sp.offset = Vector2(-48, -126)
		hero.add_child(sp)
	hero.scale = Vector2.ONE * 0.25
	map.add_child(hero)


func _focus(h: Sprite2D) -> Vector2:
	return h.position + Vector2(0, -h.texture.get_height() * h.scale.y * 0.4)


func _process(delta: float) -> bool:
	shot_t += delta
	if shot < 0 or shot_t >= shot_len:
		shot += 1
		if shot >= list.size(): return true
		var s: Array = list[shot]
		shot_t = 0.0
		shot_len = s[3]
		if s[0] != map_name: _load_map(s[0])
		var a: Sprite2D = houses.get(s[1])
		var b: Sprite2D = houses.get(s[2])
		if a == null or b == null:
			push_error("%s 里找不到 %s / %s" % [s[0], s[1], s[2]])
			return true
		a_pos = _focus(a)
		b_pos = _focus(b)
		cam.zoom = Vector2.ONE * s[4]
		Env.weather = s[8]
		if Env.season != s[7] or map.get_meta("rec_season", "") != s[7]:
			Env.season = s[7]
			map.set_season(s[7])
			map.set_meta("rec_season", s[7])
	var s: Array = list[shot]
	var u := clampf(shot_t / shot_len, 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	cam.position = a_pos.lerp(b_pos, e)
	Env.minute = int(lerpf(s[5], s[6], u))
	Env.player = cam.position + Vector2(0, 70)
	dusk.color = Rec.tint(Env.minute)
	# 主角在镜头下方：镜头在动就朝那边走，停着就朝上看房子
	var moving := a_pos.distance_to(b_pos) > 4.0 and u < 0.98
	var row := 1
	if moving: row = 3 if b_pos.x > a_pos.x else 2
	var frame := int(shot_t * 8.0) % 8 if moving else 0
	for sp in hero.get_children():
		sp.region_rect = Rect2(frame * 96, row * 128, 96, 128)
	hero.position = cam.position + Vector2(0, 62)
	if shot_t == 0.0 or shot_t <= delta:   # 换镜头跳时间：打烊部件直接切到这个时间该有的样子
		for hh in houses.values():
			var mm: Node = hh.get_node_or_null("动静_房子细节")
			if mm != null: mm.call("snap_closed")
	return false
