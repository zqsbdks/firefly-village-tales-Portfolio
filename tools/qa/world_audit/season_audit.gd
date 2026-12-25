extends SceneTree
## 换季、天气的自动检查（2026-11-11，“地图与世界”会话）：
## 1. 每张图块版地图换到夏、秋、冬时有多少张贴图没有季节版（照用春天的），列出缺的文件；
## 2. 地图根节点的 indoor、weather 开关和世界登记的室内、室外是否一致；
## 3. 头四年每天的天气：各季分布、节日和惊蛰日是什么天气、冬天以外有没有雪、第 1、2 年重复多少天。
##    有 runtime/weather_calendar.gd（每档种子不同、固定天气日）就按它抽三个存档号算，没有就按旧的默认时钟算。
## 用法：Godot_console --headless --path . --script res://tools/qa/world_audit/season_audit.gd [-- out=<目录>]

const TileMaps = preload("res://runtime/tile_maps.gd")
const World = preload("res://runtime/clear_world.gd")
const Clock = preload("res://core/world_clock.gd")
const Villagers = preload("res://runtime/villagers.gd")

var out_dir := "res://reports/world_audit_20261111/auto/"
var lines := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
	call_deferred("_run")


func _run() -> void:
	lines.append("# 换季和天气自动检查")
	lines.append("")
	_seasons()
	_weather()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var f := FileAccess.open(out_dir.path_join("season_audit.md"), FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("season audit written")
	quit(0)


func _textures(root: Node) -> Array:
	var out := []
	for gp in ["地面", "玩家地砖", "耕地"]:
		var g := root.get_node_or_null(gp)
		if g == null: continue
		for prop in ["grass_tex", "dirt_tex", "stone_tex", "water_tex", "water_mask", "water_edge"]:
			var t = g.get(prop)
			if t is Texture2D and t.resource_path != "": out.append(t.resource_path)
	var b := root.get_node_or_null("墙身")
	if b != null and b.tile_set != null:
		for i in b.tile_set.get_source_count():
			var s = b.tile_set.get_source(b.tile_set.get_source_id(i))
			if "texture" in s and s.texture != null: out.append(s.texture.resource_path)
	for cont in ["桥码头", "阴影", "贴地", "摆设"]:
		var c := root.get_node_or_null(cont)
		if c == null: continue
		for o in c.get_children():
			if o is CanvasItem and "texture" in o and o.texture is Texture2D: out.append(o.texture.resource_path)
	return out


func _seasons() -> void:
	lines.append("## 一、换季贴图（夏、秋、冬缺季节版、照用春天的）")
	lines.append("")
	lines.append("| 地图 | 春天贴图数 | 缺夏 | 缺秋 | 缺冬 | 缺的文件（最多 6 个） |")
	lines.append("| --- | --- | --- | --- | --- | --- |")
	var flags := []
	for id in TileMaps.MAPS:
		var spec: Dictionary = World.AREAS.get(id, {})
		var root: Node = load(TileMaps.MAPS[id].scene).instantiate()
		var interior: bool = spec.get("interior", false)
		if "indoor" in root and bool(root.indoor) != interior and World.AREAS.has(id):
			flags.append("- %s：地图写的 indoor=%s，世界登记 interior=%s" % [id, root.indoor, interior])
		if "weather" in root and bool(root.weather) == interior and World.AREAS.has(id):
			flags.append("- %s：地图写的 weather=%s（%s）" % [id, root.weather, "室内却下雨" if interior else "室外却不下雨"])
		if interior:
			root.free()
			continue
		var spring := {}
		for p in _textures(root):
			if "/spring/" in p: spring[p] = true
		var miss := {"summer": [], "autumn": [], "winter": []}
		for p in spring:
			for s in miss:
				if not ResourceLoader.exists(p.replace("/spring/", "/%s/" % s)): miss[s].append(p.get_file())
		var names := {}
		for s in miss:
			for n in miss[s]: names[n] = true
		lines.append("| %s | %d | %d | %d | %d | %s |" % [id, spring.size(), miss.summer.size(), miss.autumn.size(), miss.winter.size(), "、".join(names.keys().slice(0, 6))])
		root.free()
	lines.append("")
	lines.append("室内室外开关：" + ("全部一致" if flags.is_empty() else ""))
	lines.append_array(flags)
	lines.append("")


## 天气日历（2026-11-11 找 bug 会话加的 runtime/weather_calendar.gd：每档种子不同、固定天气日）在不在；不在就按旧的默认时钟算。
const CALENDAR := "res://runtime/weather_calendar.gd"


## 某个种子某天的天气：有天气日历用它（和存档自己的时钟一样），没有就用默认时钟（旧算法，所有存档一样）。
func _weather_on(cal, clock, seed_value: int, day: int) -> String:
	return str(cal.weather_on(seed_value, day)) if cal != null else str(clock._weather_for(day))


func _weather() -> void:
	var cal = load(CALENDAR) if ResourceLoader.exists(CALENDAR) else null
	var clock = Clock.new()
	# 有天气日历时抽三个存档号看（每档天气不同）；没有时只有默认时钟一种
	var seeds := [1]
	if cal != null:
		seeds = [int(cal.seed_for("world_audit_a")), int(cal.seed_for("world_audit_b")), int(cal.seed_for("world_audit_c"))]
	lines.append("## 二、天气（头四年）")
	lines.append("")
	lines.append("算法：" + ("天气日历 `runtime/weather_calendar.gd`（每档种子不同，开春第一天、节日、惊蛰日固定天气），抽 %d 个存档号" % seeds.size() if cal != null else "默认存档时钟（所有存档同一个种子，没有固定天气日）"))
	lines.append("")
	var year1 := {}
	for seed_value in seeds:
		var count := {}
		var bad := []
		var fest := []
		var fest_all := {}
		var first_days := []
		var jingzhe := []
		var same := 0
		var days := PackedStringArray()
		for day in range(1, 449):
			var w := _weather_on(cal, clock, seed_value, day)
			days.append(w)
			var season: String = Clock.SEASONS[((day - 1) / 28) % 4]
			var key := season + "|" + w
			count[key] = int(count.get(key, 0)) + 1
			if w == "snow" and season != "winter": bad.append("第 %d 天 %s 下雪" % [day, season])
			var dom := (day - 1) % 28 + 1
			var fid := Villagers.festival_on(season, dom)
			if fid != "":
				var fname := str(Villagers.festival(fid).get("name", fid))
				if not fest_all.has(fname): fest_all[fname] = {}
				fest_all[fname][w] = true
				if w in ["rain", "storm", "hail"]: fest.append("第 %d 年 %s %d 日 %s：%s" % [(day - 1) / 112 + 1, season, dom, fname, w])
			if dom == 1 and season == "spring": first_days.append(w)
			if dom == 6 and season == "spring": jingzhe.append(w)
			if day > 112 and day <= 224 and days[day - 113] == w: same += 1
		year1[seed_value] = days.slice(0, 112)
		lines.append("### 种子 %d" % seed_value)
		lines.append("")
		lines.append("| 季 | sun | rain | storm | snow | hail | wind | fog |")
		lines.append("| --- | --- | --- | --- | --- | --- | --- | --- |")
		for s in Clock.SEASONS:
			var row := [s]
			for w in Clock.WEATHER: row.append(str(count.get(s + "|" + w, 0)))
			lines.append("| " + " | ".join(row) + " |")
		lines.append("")
		lines.append("- 冬天以外下雪：" + ("没有" if bad.is_empty() else "、".join(bad)))
		lines.append("- 四年的开春第一天：" + "、".join(first_days) + "；春 6 日（惊蛰日）：" + "、".join(jingzhe))
		lines.append("- 第 1、2 年同一天天气相同：%d / 112 天" % same)
		var fest_rows := []
		for fname in fest_all: fest_rows.append("%s %s" % [fname, "/".join(fest_all[fname].keys())])
		lines.append("- 各节日四年里的天气：" + "；".join(fest_rows))
		lines.append("- 节日碰上雨、雷雨、冰雹：%d 次%s" % [fest.size(), "" if fest.is_empty() else "（" + "；".join(fest) + "）"])
		lines.append("")
	if seeds.size() >= 2:
		var a: PackedStringArray = year1[seeds[0]]
		var b: PackedStringArray = year1[seeds[1]]
		var same2 := 0
		for i in a.size():
			if a[i] == b[i]: same2 += 1
		lines.append("头两个存档号第一年天气相同的：%d / 112 天" % same2)
		lines.append("")
