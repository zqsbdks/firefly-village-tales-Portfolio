extends SceneTree
## 鱼和虫抓不抓得到的核对（2026-11-15）：跑 tools/qa/catch_audit/catch_rules.gd，写核对结果表和总览用的数据表。在项目根目录运行：
##   Godot_console --headless --path . -s res://tools/qa/catch_audit/run_catch_audit.gd [-- out=<目录>] [table=<总览数据表路径>] [--check]
## 写出：
##   <目录>/核对结果.md、<目录>/catch_audit.json（默认目录 reports/catch_audit_20261115/）；
##   tools/qa/catch_audit/catch_table.json：全物品总览（tools/qa/world_catalog/build_overview.py）的鱼、虫两页读它，
##   里面记着算的时候各个规则文件的 sha256，总览生成时对不上会提醒“核对结果过期，先重跑本脚本”。
## --check 只检查不写文件，有抓不到的退出码 1。改了鱼表、虫表、地图的水和点位、捕虫规则以后重跑。
const Rules = preload("res://tools/qa/catch_audit/catch_rules.gd")
const OUT_DIR := "res://reports/catch_audit_20261115"
const TABLE := "res://tools/qa/catch_audit/catch_table.json"
## 结果跟着这些文件变（总览拿它们的 sha256 判断表过期没有）。
const INPUTS := ["res://config/items_v2.json", "res://config/tile_map_facts.bin", "res://config/world_objects.json", "res://config/villagers.json", "res://config/weather.json", "res://config/fishing_feel.json", "res://config/reward_rules.json",
	"res://runtime/clear_world.gd", "res://runtime/clear_farm_map.gd", "res://runtime/game_session.gd", "res://runtime/game_insect_life.gd",
	"res://runtime/insect_ecology_catalog.gd", "res://runtime/fishing_ecology_catalog.gd", "res://runtime/game_fishing.gd", "res://runtime/weather_calendar.gd",
	"res://runtime/daily_spots.gd", "res://runtime/wild_debris.gd", "res://core/world_clock.gd", "res://core/capture_sources.gd", "res://tools/qa/catch_audit/catch_rules.gd"]


func _initialize() -> void:
	var out_dir := OUT_DIR
	var table := TABLE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		if a.begins_with("table="): table = a.substr(6)
	var check_only := "--check" in OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_msec()
	var r = Rules.new()
	r.run()
	var s: Dictionary = r.summary
	print("鱼 %d 种：能钓 %d、钓不到 %d；虫 %d 种：能捉 %d、另有来源 %d、捉不到 %d（超自然 %d 种）；抓不到的原因 %d 条，提醒 %d 条（%.1f 秒）" % [
		s.fish, s.fish_ok, s.fish_blocked, s.insects, s.insects_ok, s.insects_special, s.insects_blocked, s.spirit, s.problems, s.notes, (Time.get_ticks_msec() - t0) / 1000.0])
	for p in r.problems: print("  抓不到：%s %s【%s】%s" % ["鱼" if p.kind == "fish" else "虫", p.name, p.category, p.text])
	if not check_only:
		var data: Dictionary = r.to_dict()
		data["generated"] = Time.get_datetime_string_from_system(false, true)
		data["inputs"] = inputs()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
		_write(out_dir + "/catch_audit.json", JSON.stringify(data, "\t"))
		_write(out_dir + "/核对结果.md", report(r))
		_write(table, JSON.stringify(data, "\t"))
		print("写到 %s/核对结果.md、catch_audit.json 和 %s" % [out_dir, table])
	quit(1 if not r.problems.is_empty() else 0)


static func inputs() -> Dictionary:
	var out := {}
	for p in INPUTS: out[p.trim_prefix("res://")] = FileAccess.get_sha256(p)
	return out


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


static func _cell(text: Variant) -> String:
	return str(text).replace("|", "／").replace("\n", " ")


static func _ways_text(r, row: Dictionary) -> String:
	var lines := []
	for way in row.ways:
		var places := []
		for m in way.maps: places.append(r.maps[m].name + ("（要先%s）" % way.needs[m] if way.needs.has(m) else ""))
		var weather := []
		var same := true
		var first: Array = way.weather.get(way.seasons[0], [])
		for s in way.seasons:
			if str(way.weather[s]) != str(first): same = false
		if same: weather.append(Rules.weather_text(first))
		else:
			for s in way.seasons: weather.append("%s：%s" % [Rules.SEASON_CN[s], Rules.weather_text(way.weather[s])])
		var days := "，每季第 %s 天" % "、".join(way.days.map(func(d): return str(d))) if not way.days.is_empty() else ""
		var extra := ("；" + "；".join(way.notes)) if not way.notes.is_empty() else ""
		lines.append("**%s**：%s（%s%s，%s，%s）%s" % [way.label, "、".join(places), Rules.seasons_text(way.seasons), days, Rules.windows_text(way.windows), "；".join(weather), extra])
	return "<br>".join(lines)


static func report(r) -> String:
	var s: Dictionary = r.summary
	var out := []
	out.append("# 鱼和虫抓不抓得到：核对结果")
	out.append("")
	out.append("由 `tools/qa/catch_audit/run_catch_audit.gd` 生成（%s），别手改；怎么查的见 `tools/qa/catch_audit/catch_rules.gd` 开头。" % Time.get_date_string_from_system())
	out.append("")
	out.append("- 钓鱼要有钓竿（第 2 天起滨野渔具摊送竹竿）；捉虫要有捕虫网（第一次去斗虫用品店，榊怜司送）。下面不再逐条写。")
	out.append("- 时段是游戏实际卡的钟点（一天 6 点到次日 2 点）；天气只列那个季节真会出现的；“要先……”是去那儿要先打通的关卡。")
	out.append("- 虫子图鉴写的“出没时段”就是规则（2026-11-15 起）：每种捉法都只在虫的出没时段里出它（陷阱杯埋一整夜，不看收的钟点）；诱虫灯、夜里拨草丛 19 点后，白天拨草丛 19 点前。")
	out.append("- 虫表写的每张图、每种捉法，那张图上都要有这种点位；对不上的记在“提醒”里（测试会报），按规划就没有的写在“特例”里并写明理由。")
	out.append("")
	out.append("## 一、概况")
	out.append("")
	out.append("- 鱼 %d 种：能钓到 %d 种，钓不到 %d 种。" % [s.fish, s.fish_ok, s.fish_blocked])
	out.append("- 虫 %d 种：野外能捉 %d 种（其中超自然虫 %d 种要按条件请出），不在野外捉、另有来源 %d 种（琥珀复苏、珍虫之坛），捉不到 %d 种。" % [s.insects, s.insects_ok, s.spirit, s.insects_special, s.insects_blocked])
	out.append("- 抓不到的原因 %d 条：%s。" % [s.problems, "、".join(Rules.CATEGORIES.map(func(c): return "%s %d" % [c, int(s.by_category.get(c, 0))]))])
	out.append("- 提醒（抓得到，但表、图鉴和游戏有对不上的地方）%d 条；写明理由的特例 %d 条。" % [s.notes, int(s.get("exceptions", 0))])
	out.append("")
	out.append("## 二、抓不到的")
	out.append("")
	if r.problems.is_empty(): out.append("没有。")
	else:
		out.append("| 种类 | 名字 | 原因分类 | 原因 |")
		out.append("|---|---|---|---|")
		for p in r.problems: out.append("| %s | %s | %s | %s |" % ["鱼" if p.kind == "fish" else "虫", p.name, p.category, _cell(p.text)])
	out.append("")
	out.append("## 三、地图要先打通什么")
	out.append("")
	out.append("| 地图 | 去之前要 |")
	out.append("|---|---|")
	for id in r.maps: out.append("| %s | %s |" % [r.maps[id].name, _cell(r.maps[id].req_text)])
	out.append("")
	out.append("## 四、鱼（%d 种）" % r.fish.size())
	out.append("")
	out.append("| 鱼 | 星 | 在哪、什么时候能钓 | 特殊条件 | 状态 |")
	out.append("|---|---|---|---|---|")
	for row in r.fish:
		out.append("| %s | %d | %s | %s | %s |" % [row.name, row.stars, _ways_text(r, row) if not row.ways.is_empty() else "—", _cell("；".join(row.special)) if not row.special.is_empty() else "—", _status_text(row)])
	out.append("")
	out.append("## 五、虫（%d 种）" % r.insects.size())
	out.append("")
	out.append("| 虫 | 星 | 在哪、什么时候、怎么捉 | 特殊条件 | 状态 |")
	out.append("|---|---|---|---|---|")
	for row in r.insects:
		out.append("| %s | %d | %s | %s | %s |" % [row.name, row.stars, _ways_text(r, row) if not row.ways.is_empty() else "—", _cell("；".join(row.special)) if not row.special.is_empty() else "—", _status_text(row)])
	out.append("")
	out.append("## 六、提醒（抓得到，但表、图鉴和游戏对不上的）")
	out.append("")
	if r.notes.is_empty(): out.append("没有。")
	for n in r.notes: out.append("- %s %s：%s" % ["鱼" if n.kind == "fish" else "虫", n.name, n.text])
	out.append("")
	out.append("### 特例（写明理由，不算对不上）")
	out.append("")
	if r.exceptions.is_empty(): out.append("没有。")
	for n in r.exceptions: out.append("- %s %s：%s" % ["鱼" if n.kind == "fish" else "虫", n.name, n.text])
	out.append("")
	return "\n".join(out)


static func _status_text(row: Dictionary) -> String:
	match str(row.status):
		"ok": return "能抓到"
		"special": return "另有来源"
	return "**抓不到**：" + _cell("；".join(row.problems.map(func(p): return p.text)))
