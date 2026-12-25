extends SceneTree
## 房子细节动起来的样例录像（2026-11-16）：商店街里集会所、木工坊、铁匠铺，演示随风摆、日夜（17:00 收晾晒、17:30 起点灯、地上一圈暖光、
## 炉火夜里压成暗红、猫傍晚离开、暖帘打烊收）、换季（同一栋四季轮一遍）、下雨（晾晒收起）。
## 不进游戏流程，直接摆地图场景和地图环境节点（map_ambience.gd → house_motion.gd），时间、天气、风写进 map_env.gd，
## 夜色照 ui/clear_farm/farm.gd 的 day_tint 自己压一层（CanvasModulate，分组 day_tint）。
## 录像：Godot_console --path . --resolution 1280x720 --script res://tools/art/house_motion/record_sample.gd --write-movie <输出.avi> --fixed-fps 30 -- [wind=1|3]
## 只录某几栋：加 -- only=杂货店,铁匠铺。
## 抽帧：加 -- shots=<目录>，每段快结束时存一张 PNG。原片放 .test_runs/，不进仓库。

const Env := preload("res://tools/art/map_format/map_env.gd")
const MapAmbience := preload("res://tools/art/map_format/map_ambience.gd")
const SCENE := "res://tools/art/map_grid/scenes/shop_street.tscn"
const DUSK := Color(0.98, 0.8, 0.66)
const NIGHT := Color(0.48, 0.55, 0.78)
## [房子图名, 秒, 镜头缩放, 开始分钟, 结束分钟, 季节, 下雨, 猫做什么]
const SHOTS := [
	# 2026-11-17 打烊：房子重新设计那边的新图和打烊图（6 家），主角站在店前看关门
	["house_铁匠铺", 8.0, 2.6, 957, 963, "spring", false, ""],      # 15:57→16:03：16:00 打烊，店主出来站一下，两扇门从两边合拢，门缝透暗红光
	["house_铁匠铺", 3.0, 2.6, 1230, 1235, "spring", false, ""],    # 20:30 夜里门缝光一闪一闪
	["house_铁匠铺", 4.0, 2.6, 1360, 1385, "spring", false, ""],    # 22:40→23:05 炉子熄火，门缝光暗下去
	["house_杂货店", 8.0, 2.6, 1017, 1023, "spring", false, ""],    # 17:00 卷帘拉下来
	["house_木工坊", 8.0, 2.3, 1017, 1023, "spring", false, ""],    # 17:00 两扇门合拢
	["house_集会所", 8.0, 2.6, 1257, 1263, "spring", false, ""],    # 21:00 拉门一扇扇滑进来
	["house_铁匠铺", 8.0, 2.6, 537, 543, "winter", false, ""],      # 冬天 9:00 开门，门往两边拉开、炉火露出来、店主出来站一下
]
var list: Array = SHOTS
var hero: Node2D   # 杂货店那两段：主角站在店前看

var map: Node2D
var cam: Camera2D
var dusk: CanvasModulate
var houses := {}
var shot := -1
var shot_t := 0.0
var shot_len := 1.0
var frame := 0
var shots_dir := ""
var wind := 1.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("wind="): wind = float(a.substr(5))
		if a.begins_with("shots="): shots_dir = a.substr(6)
		if a.begins_with("only="):
			var keep := Array(a.substr(5).split(",")).map(func(n): return "house_" + n)
			list = SHOTS.filter(func(x): return x[0] in keep)
	Env.wind = wind
	Env.minute = 600
	RenderingServer.global_shader_parameter_set("wind_strength", wind)
	map = load(SCENE).instantiate()
	root.add_child(map)
	var amb := MapAmbience.new()
	amb.name = "动静"
	amb.tags = ["shops"]
	map.add_child.call_deferred(amb)
	dusk = CanvasModulate.new()
	dusk.add_to_group("day_tint")
	map.add_child(dusk)
	cam = Camera2D.new()
	map.add_child(cam)
	cam.make_current()
	for o in map.get_node("摆设").get_children():
		if o is Sprite2D and o.texture != null:
			var b: String = o.texture.resource_path.get_file().get_basename()
			if SHOTS.any(func(x): return x[0] == b): houses[b] = o


## 同 farm.gd 的 day_tint：16:30～18:00 白天到傍晚，18:00～20:00 傍晚到夜里，05:00～06:00 渐亮。
static func tint(m: int) -> Color:
	return preload("res://tools/art/map_format/map_daynight.gd").outdoor_tint(m)


static func _old_tint(m: int) -> Color:
	m = m % 1440
	if m < 300: return NIGHT
	if m < 360: return NIGHT.lerp(Color.WHITE, (m - 300) / 60.0)
	if m < 990: return Color.WHITE
	if m < 1080: return Color.WHITE.lerp(DUSK, (m - 990) / 90.0)
	if m < 1200: return DUSK.lerp(NIGHT, (m - 1080) / 120.0)
	return NIGHT


func _process(delta: float) -> bool:
	frame += 1
	if frame < 3: return false   # 等地图环境节点扫完房子
	shot_t += delta
	if shot < 0 or shot_t >= shot_len:
		shot += 1
		if shot >= list.size(): return true
		var s: Array = list[shot]
		shot_t = 0.0
		shot_len = s[1]
		var h: Sprite2D = houses.get(s[0])
		if h == null:
			push_error("找不到 %s" % s[0])
			return true
		cam.zoom = Vector2.ONE * s[2]
		cam.position = h.position + Vector2(0, -h.texture.get_height() * h.scale.y * 0.45)
		if Env.season != s[5]:
			Env.season = s[5]
			map.set_season(s[5])
		Env.weather = "rain" if s[6] else "sun"
		if hero == null:
			hero = Node2D.new()
			for layer in ["body", "bottom", "top", "shoes"]:   # ui/clear_farm/prop.gd 的 HERO_LAYERS，走路图 8×4 格、第二行朝上
				var sp := Sprite2D.new()
				sp.texture = load("res://assets/characters/protagonist/walk_%s.png" % layer)
				sp.region_enabled = true
				sp.region_rect = Rect2(0, 128, 96, 128)
				sp.centered = false
				sp.offset = Vector2(-48, -126)
				hero.add_child(sp)
			hero.scale = Vector2.ONE * 0.25
			map.add_child(hero)
		if hero != null:
			hero.visible = true
			hero.position = h.position + Vector2(10, 22)
		var m := h.get_node_or_null("动静_房子细节")
		if m != null and s[7] != "": m.call("_cat_go", s[7])
		if shots_dir != "": _save_later.call_deferred("%s/%02d_%s_%s.png" % [shots_dir, shot, s[0], s[5]], s[1] * 0.85)
	var cur: Array = list[shot]
	Env.minute = int(lerpf(cur[3], cur[4], clampf(shot_t / shot_len, 0.0, 1.0)))
	dusk.color = tint(Env.minute)
	if shot_t == 0.0:   # 换镜头跳时间：各家打烊部件直接切到这个时间该有的样子，不播开关门
		for hh in houses.values():
			var mm: Node = hh.get_node_or_null("动静_房子细节")
			if mm != null: mm.call("snap_closed")
	return false


func _save_later(path: String, wait: float) -> void:
	await create_timer(wait).timeout
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	root.get_viewport().get_texture().get_image().save_png(path)
