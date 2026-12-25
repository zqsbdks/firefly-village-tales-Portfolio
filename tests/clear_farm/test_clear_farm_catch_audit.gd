extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 鱼和虫抓不抓得到（2026-11-15，主管派：鱼表 spot 还写着旧地名、云隐温泉一格水都没登记时温泉鱼“汤主”一直钓不到）。
## 跑核对库 tools/qa/catch_audit/catch_rules.gd：60 种鱼、100 种虫每种至少有一处、一个时间抓得到，或者有写明的特殊来源
## （琥珀复苏、珍虫之坛）；鱼表的 spot、虫表的出没地图写的都是现在世界里的地名。以后新加的鱼虫写错地名、出没的图上没有那种水或点位，这里会报。
## 核对库是照会话的读法重写的，这里另外拿游戏自己的挑鱼（candidate_pool）、挑虫（found_species、roaming_species）抽查，
## 免得核对库和游戏各说各的。
const Rules = preload("res://tools/qa/catch_audit/catch_rules.gd")
const InsectLife = preload("res://runtime/game_insect_life.gd")
const FishEcology = preload("res://runtime/fishing_ecology_catalog.gd")
const FarmFishing = preload("res://runtime/game_fishing.gd")
const Catalog = preload("res://runtime/item_catalog.gd")
const Loc = preload("res://runtime/localization.gd")

var r
var _t0 := 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	r = Rules.new()
	r.run()
	print("  [核对] %.1f 秒" % ((Time.get_ticks_msec() - _t0) / 1000.0))
	test_everything_catchable()
	test_place_names()
	test_special_sources()
	test_onsen_and_spots()
	test_table_codex_game_agree()
	test_supernatural_codex_and_hatch()
	test_fish_matches_game()
	test_insects_match_game()
	print("Clear farm catch audit: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## 每种鱼、虫至少一处、一个时间抓得到（超自然虫按条件请出也算），远古虫、金蝉写清从哪来。
func test_everything_catchable() -> void:
	for p in r.problems: print("  抓不到：%s %s【%s】%s" % ["鱼" if p.kind == "fish" else "虫", p.name, p.category, p.text])
	check(r.fish.size() == 60 and r.insects.size() == 100, "60 种鱼、100 种虫都查到了（%d、%d）" % [r.fish.size(), r.insects.size()])
	check(r.problems.is_empty(), "每种鱼和虫都有地方、有时候抓得到（抓不到 %d 条，见上面）" % r.problems.size())
	var bad := []
	for row in r.fish + r.insects:
		if str(row.status) == "ok":
			for way in row.ways:
				if way.maps.is_empty() or way.seasons.is_empty() or way.windows.is_empty(): bad.append(row.name)
				for s in way.seasons:
					if way.weather.get(s, []).is_empty(): bad.append(row.name)
		elif str(row.status) == "special":
			if row.special.is_empty(): bad.append(row.name)
		else: bad.append(row.name)
	check(bad.is_empty(), "每条能抓的办法都有地方、季节、钟点和天气，另有来源的写了从哪来：" + str(bad))


## 地名：鱼表的 spot 直接写现在的户外图编号（2026-11-15 起，不再认 shrine 这类旧地名）；虫表的出没图是现在的户外图或认得的特殊来源。
func test_place_names() -> void:
	var bad := []
	var outdoor := {}
	for id in World.AREAS:
		if not World.spec(id).get("interior", false): outdoor[id] = true
	for key in Catalog.doc().items:
		var e: Dictionary = Catalog.doc().items[key]
		if e.get("cls") == "fish" and e.get("fish") is Dictionary and e.fish.has("spot"):
			if not outdoor.has(str(e.fish.spot)): bad.append("%s 的 spot=%s" % [e.name, e.fish.spot])
		if e.get("cls") == "insect" and e.get("insect") is Dictionary:
			for w in e.insect.get("where", []):
				if not outdoor.has(str(w)) and not str(w) in InsectLife.Catalog.SPECIAL_WHERE: bad.append("%s 的出没地 %s" % [e.name, w])
	check(bad.is_empty(), "鱼表 spot、虫表出没地都是现在世界里的地名：" + str(bad))
	# 鱼表三处只在一张图出的：萤鳟在御岳（清源神社泉水）、星纹鱼在落星山·星见湖、汤主在云隐温泉，那儿真有那种水。
	for pair in [["萤鳟", "misake", "stream"], ["星纹鱼", "star_crater", "lake"], ["汤主", "cloud_onsen", "hotspring"]]:
		var row := _row(r.fish, pair[0])
		check(not row.is_empty() and row.ways.size() == 1 and row.ways[0].maps == [pair[1]] and row.ways[0].key == pair[2], "%s只在%s的%s钓得到：%s" % [pair[0], pair[1], pair[2], str(row.get("ways", []).map(func(w): return [w.key, w.maps]))])


## 不在野外捉的：远古虫琥珀复苏、金蝉珍虫之坛、超自然虫按条件请出（每种都有地方、有时间）。
func test_special_sources() -> void:
	var ancient: Array = r.insects.filter(func(row): return str(row.source) == "amber")
	check(ancient.size() == InsectLife.ANCIENT_WEIGHTS.size() and ancient.all(func(row): return str(row.status) == "special" and "琥珀" in str(row.special)), "%d 种远古虫写着琥珀复苏" % ancient.size())
	var gold := _row(r.insects, "金蝉")
	check(str(gold.get("source", "")) == "altar" and str(gold.get("status", "")) == "special" and "珍虫之坛" in str(gold.special), "金蝉写着珍虫之坛，坛要供的虫都抓得到")
	var spirits: Array = r.insects.filter(func(row): return str(row.source) == "spirit")
	check(spirits.size() == InsectLife.SUPERNATURAL.size() - 1 and spirits.all(func(row): return str(row.status) == "ok" and row.ways.size() == 1 and row.ways[0].key == "spirit"), "9 种超自然虫都按条件请得出来")
	var kappa := _row(r.insects, "河童水虫")
	check(kappa.ways[0].maps == ["furinkoji"] and kappa.ways[0].weather.keys().all(func(s): return kappa.ways[0].weather[s].all(func(w): return w in ["rain", "storm"])), "河童水虫：下雨天在风铃巷")


## 2026-11-15 云隐温泉补了水面：温泉鱼在云隐温泉钓得到；捉法点位表里有该有的图。
func test_onsen_and_spots() -> void:
	check(r.waters.get("cloud_onsen", {}).has("hotspring"), "云隐温泉能站在岸上钓温泉")
	var boss := _row(r.fish, "汤主")
	check(boss.ways[0].seasons == ["winter"] and boss.ways[0].maps == ["cloud_onsen"], "汤主冬天在云隐温泉")
	for k in ["net", "stone", "bush", "tree", "honey", "hollow", "log", "leaves", "shallow", "lamp", "trap", "puddle", "grass", "hoe"]:
		check(not r.spots.get(k, {}).is_empty(), "捉法“%s”有能用的地方" % Rules.METHOD_CN[k])
	var net_maps: Array = r.spots.net.keys()
	net_maps.sort()
	# 2026-11-15 捕虫生态第 4 版：虫表写了能网捉的图都有捕虫点（原来只有农场、风铃巷和两片林子）。
	var want := ["aoba_gorge", "bamboo_grove", "cedar_forest", "cicada_forest", "farm", "furinkoji", "hinata_slope", "jizo_path", "kyokyoku_trail",
		"mirror_lake", "misake", "reed_boardwalk", "sakurazaka", "shop_street", "tadokoro_ranch", "underground_stream"]
	check(net_maps == want and r.spots.lamp.size() == Session.LAMP_AREAS.size(), "捕虫点在 16 张图、诱虫灯能放的图都走得到：%s" % str(net_maps))


## 表、图鉴、游戏三者一致（2026-11-15 主管定）：虫表写的每张图、每种捉法都有点位，图鉴写的出没时段就是游戏卡的时段；
## 只有写明理由的特例（EXCEPTIONS、稀有条件盖过的捉法）。以后加虫、改表、改点位对不上，这里报。
func test_table_codex_game_agree() -> void:
	for n in r.notes: print("  对不上：%s %s" % [n.name, n.text])
	check(r.notes.is_empty(), "表、图鉴、游戏三者一致（对不上 %d 条，见上面）" % r.notes.size())
	var odd: Array = r.exceptions.filter(func(e): return not ("稀有条件盖过" in str(e.text) or Rules.EXCEPTIONS.values().any(func(t): return str(t) in str(e.text))))
	check(odd.is_empty() and r.exceptions.size() <= 16, "特例都写了理由、没有多出来（%d 条）：%s" % [r.exceptions.size(), str(odd)])
	# 会话的时段把关：不在时段里不出，陷阱杯不看钟点（独角仙 19 点～次日 2 点，瓢虫 6～18 点）。
	var s = Session.new()
	s.configure_map("clear_farm")
	var beetle: String = InsectLife.Catalog.species_id("独角仙")
	var lady: String = InsectLife.Catalog.species_id("瓢虫")
	check(not s._rare_ok(beetle, "tree", "", 40, 600, "sun") and s._rare_ok(beetle, "tree", "", 40, 1200, "sun") and s._rare_ok(beetle, "tree", "", 40, 1500, "sun"), "独角仙白天摇树不出、夜里出")
	check(s._rare_ok(lady, "stone", "", 10, 600, "sun") and not s._rare_ok(lady, "stone", "", 10, 1200, "sun") and not s._rare_ok(lady, "net", "", 10, 1200, "sun"), "瓢虫白天出、夜里翻石块网捉都不出")
	check(s._rare_ok(beetle, "trap", "", 40, 600, "sun") and s._rare_ok(lady, "trap", "", 10, 1200, "sun"), "陷阱杯埋一整夜，不看收的钟点")
	# 每条能捉的办法（陷阱杯以外）的钟点都在图鉴写的时段里。
	var outside := []
	for row in r.insects:
		if str(row.source) != "wild": continue
		for way in row.ways:
			if str(way.key) == "trap": continue
			for w in way.windows:
				if not InsectLife.active_at(str(row.id), int(w[0])) or not InsectLife.active_at(str(row.id), int(w[1]) - 1): outside.append("%s/%s" % [row.name, way.key])
	check(outside.is_empty(), "捉的钟点都在图鉴写的时段里：" + str(outside.slice(0, 10)))


## 超自然虫：图鉴写请出条件（文本表），孵化池不出它们（2026-11-15 主管定；生态第 4 版以前放进去的蛋照旧按原来的池子）。
func test_supernatural_codex_and_hatch() -> void:
	var missing := []
	for name in InsectLife.SUPERNATURAL:
		if InsectLife.SUPERNATURAL[name].get("altar", false): continue
		var key: String = InsectLife.spirit_codex_key(InsectLife.Catalog.species_id(str(name)))
		if key == "" or not Loc.has(key) or Loc.t(key) == key: missing.append(name)
	check(missing.is_empty() and Loc.has("ui.notebook.codex.spirit_note"), "9 种超自然虫的图鉴都写着请出条件（文本表）：" + str(missing))
	check(InsectLife.spirit_codex_key(InsectLife.Catalog.species_id("独角仙")) == "", "普通虫不走请出条件")
	var spirit_new := 0
	var spirit_old := 0
	for n in 600:
		if InsectLife.supernatural(InsectLife.hatched_species("catch_audit_probe", "hatch_%d" % n, 5)): spirit_new += 1
		if InsectLife.supernatural(InsectLife.hatched_species("catch_audit_probe", "hatch_%d" % n, 5, true)): spirit_old += 1
	check(spirit_new == 0 and spirit_old > 0, "稀有蛋不再孵出超自然虫（旧池子 600 只里 %d 只，读旧档用）" % spirit_old)
	check(InsectLife.legacy_hatch({"version": 3}, 9) and InsectLife.legacy_hatch({"version": 4, "v4_transition": 10}, 9) and not InsectLife.legacy_hatch({"version": 4, "v4_transition": 10}, 10) and not InsectLife.legacy_hatch({"version": 4, "v4_transition": 0}, 1), "迁移那天以前放的蛋照旧按原来的池子")


## 鱼：核对库说能钓的那一刻（图、季、天气、钟点、日子），游戏的 candidate_pool 里真有这条鱼；反过来随便挑的时刻，候选里每条鱼核对库都说能钓。
func test_fish_matches_game() -> void:
	var eco: Dictionary = FarmFishing.ecology()
	var missing := []
	for row in r.fish:
		for way in row.ways:
			var s: String = way.seasons[0]
			var day := (Rules.SEASONS.find(s)) * 28 + (int(way.days[0]) if not way.days.is_empty() else 10)
			var minute := int(way.windows[0][0])
			var pool := FishEcology.candidate_pool(eco, {"location": way.key, "season": s, "weather": way.weather[s][0], "minute": minute, "day": day,
				"area": way.maps[0], "available_locations": [way.key], "enabled_species": eco.ordered_ids.duplicate(), "verified_gates": {}})
			if not pool.ok or not row.id in pool.candidate_ids: missing.append("%s@%s/%s" % [row.name, way.maps[0], way.key])
	check(missing.is_empty(), "核对库说能钓的时刻游戏里真能钓：" + str(missing))
	var extra := []
	var tried := 0
	for map in r.waters:
		for water in r.waters[map]:
			for s in Rules.SEASONS:
				for w in r.season_weathers(s):
					for minute in [400, 700, 1000, 1200, 1500]:
						var pool := FishEcology.candidate_pool(eco, {"location": water, "season": s, "weather": w, "minute": minute, "day": Rules.SEASONS.find(s) * 28 + 15,
							"area": map, "available_locations": [water], "enabled_species": eco.ordered_ids.duplicate(), "verified_gates": {}})
						tried += 1
						for id in pool.get("candidate_ids", []):
							if not _fish_way(id, map, water, s, w, minute): extra.append("%s@%s/%s/%s/%s/%d" % [eco.species[id].name, map, water, s, w, minute])
	check(tried > 1000 and extra.is_empty(), "游戏里能上钩的鱼（%d 个时刻）核对库都写着：%s" % [tried, str(extra.slice(0, 10))])


func _fish_way(id: String, map: String, water: String, season: String, weather: String, minute: int) -> bool:
	for row in r.fish:
		if row.id != id: continue
		for way in row.ways:
			if way.key == water and map in way.maps and season in way.seasons and weather in way.weather.get(season, []) and way.windows.any(func(w): return minute >= int(w[0]) and minute < int(w[1])): return true
	return false


## 虫：found_species 挑出来的虫都在核对库算的虫池里（捉法、图、季节）；网捉每个捕虫点每天游荡的虫，核对库都写着在那张图能网捉。
func test_insects_match_game() -> void:
	var odd := []
	var probes := 0
	for k in ["stone", "bush", "bush_night", "tree", "honey", "lamp", "shallow", "hollow", "log", "leaves", "trap", "grass"]:
		var method: String = {"bush": "bush", "bush_night": "bush_night", "puddle": "puddle_v2"}.get(k, k)
		for map in ["farm", "cicada_forest", "cedar_forest", "furinkoji", "hinata_slope", "aoba_gorge", "mirror_lake", "underground_stream", "shionone_beach", "bamboo_grove"]:
			for day in [3, 31, 59, 87]:
				var season: String = Rules.SEASONS[(day - 1) / 28]
				var pool := Rules.found_pool(k, map, season)
				for n in 12:
					var plot := "%s|probe_%s_%d" % [map, k, n]
					var got := InsectLife.found_species("catch_audit_probe", method, map, day, plot)
					probes += 1
					if got != "" and not got in pool: odd.append("%s/%s/%s→%s" % [k, map, season, InsectLife.metadata(got).get("name", got)])
	check(probes > 4000 and odd.is_empty(), "found_species 挑的虫都在核对库的虫池里（%d 次）：%s" % [probes, str(odd.slice(0, 10))])
	var rules: Dictionary = InsectLife.capture_rules(InsectLife.CAPTURE_VERSION)
	var points: Dictionary = InsectLife.capture_points(InsectLife.CAPTURE_VERSION)
	var lost := []
	for id in points:
		var map := str(points[id].map)
		for day in range(1, 113, 3):
			var season: String = Rules.SEASONS[((day - 1) / 28) % 4]
			for weather in ["sun", "rain", "fog", "snow"]:
				var bug := InsectLife.roaming_species(4242, day, id, rules, points, weather)
				if bug == "" or InsectLife.supernatural(bug) or InsectLife.rare_condition(bug) in ["bait", "old_tree"]: continue
				if not _insect_way(bug, "net", map, season): lost.append("%s@%s/%s" % [InsectLife.metadata(bug).name, map, season])
	check(lost.is_empty(), "捕虫点每天游荡的虫，核对库都写着在那张图能网捉：" + str(lost.slice(0, 10)))


func _insect_way(id: String, key: String, map: String, season: String) -> bool:
	for row in r.insects:
		if row.id != id: continue
		for way in row.ways:
			if way.key == key and map in way.maps and season in way.seasons: return true
	return false


func _row(list: Array, name: String) -> Dictionary:
	for row in list:
		if str(row.name) == name: return row
	return {}
