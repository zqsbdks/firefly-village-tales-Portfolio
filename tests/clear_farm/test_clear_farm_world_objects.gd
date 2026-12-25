extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 地上的东西总表（2026-11-14 用户确认，config/world_objects.json，读表 runtime/world_objects.gd，说明 docs/gameplay/地上的东西总表.md）：
## 每次都核对总表：图在不在、工具名对不对、掉的东西在物品表里有没有、名字有没有文本；
## 各处规则都从表里读（开局障碍、每天补的杂物、野树、雷击焦木、矿洞石头、翻找点）；第二节合并建议落实了；
## 开局的树倒了留树桩、掉种子；高草割了留草茬几天长回（农场上的也一样）；刮大风在树旁补树枝；旧存档里表里没有的种类读档时去掉。
const WorldObjects = preload("res://runtime/world_objects.gd")
const WildDebris = preload("res://runtime/wild_debris.gd")
const OldMine = preload("res://runtime/old_mine.gd")
const Loc = preload("res://runtime/localization.gd")
const Config = preload("res://runtime/game_config.gd")
const CATALOG = "res://assets/clear_farm/standard_v1/catalog.json"
const HOWS = ["tool", "hand", "search", "mine"]
const AGAIN = ["never", "daily", "stubble", "stump", "regrow", "storm", "wind", "floor", "day"]
const WHERE = ["farm_start", "farm", "land", "beach", "cave", "gravel", "wild", "trial", "old_mine", "wind", "planted", "pasture"]
## 程序画的、按树种换图的、画物品图标的（不在图册里）；fruittree 是果树（按树种、长了几成取图，ui/clear_farm/farm_creature_art.gd）。
const CODE_ART = ["wildtree", "item", "ripple", "fruittree"]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	test_table()
	test_rules_from_table()
	test_merges()
	test_farm_tree_stump()
	test_big_stump_2x2()
	test_sapling_axe_only()
	test_farm_tallgrass_stubble()
	test_wind_twigs()
	test_old_save_cleanup()
	print("Clear farm world objects: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## 图在不在：图册里的图名、marks: 开头的捉虫标记图、scenery: 开头（或不写前缀的矿洞、焦木）的登记图（runtime/art_variants.gd 解析得出图）。
func _art_ok(name: String, catalog: Dictionary, variants) -> bool:
	if name in CODE_ART or catalog.has(name): return true
	if name.begins_with("marks:"): return ResourceLoader.exists("res://assets/map_world/marks/%s.png" % name.trim_prefix("marks:")) or ResourceLoader.exists("res://assets/map_world/marks/%s_spring.png" % name.trim_prefix("marks:"))
	var id := name if name.begins_with("scenery:") else "scenery:" + name
	return not variants.visual(id, {"usage": "map"}).is_empty()


func test_table() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG)).assets
	var variants = load("res://runtime/art_variants.gd").new()
	check(variants.load_default().get("ok", false), "登记图读得出")
	var objects := WorldObjects.objects()
	check(objects.size() >= 30, "总表有 %d 行" % objects.size())
	var stamina := WorldObjects.tool_stamina()
	for id in objects:
		var r: Dictionary = objects[id]
		var key := str(r.get("name", ""))
		check(key == "world." + str(id) and Loc.has(key), "%s 的名字有文本（%s）" % [id, key])
		check(str(r.get("how", "")) in HOWS, "%s 的处理方式认得：%s" % [id, r.get("how")])
		check(str(r.get("again", "")) in AGAIN, "%s 会不会再有认得：%s" % [id, r.get("again")])
		check(r.get("where", []) is Array and not r.where.is_empty() and r.where.all(func(w): return str(w) in WHERE), "%s 出现在哪认得：%s" % [id, r.get("where")])
		check(r.has("blocks"), "%s 写了挡不挡路" % id)
		if str(r.how) in ["tool", "mine"]:
			check(not r.get("tools", []).is_empty() and r.tools.all(func(t): return str(t) == "any" or stamina.has(str(t))), "%s 的工具名对：%s" % [id, r.get("tools")])
			check(r.get("hits") is Array and r.hits.size() == 5 and r.hits.all(func(n): return int(n) >= 0) and int(r.hits[4]) >= 1, "%s 写了五级各敲几下、满级打得动" % id)
		if str(r.how) == "search":
			check(int(r.get("stamina", 0)) >= 1, "%s 写了体力" % id)
		check(r.get("drops") is Array, "%s 写了掉落" % id)
		for d in r.get("drops", []):
			check(d is Array and d.size() == 3 and int(d[1]) <= int(d[2]) and int(d[1]) >= 0, "%s 的掉落格式对：%s" % [id, d])
			check(WorldObjects.item_id(str(d[0])) != "", "%s 掉的 %s 物品表里有" % [id, d[0]])
		if r.get("drops", []).is_empty() and str(r.how) in ["tool", "hand", "mine"]:
			check(str(r.get("drops_by", "")) != "", "%s 掉落写在别处要注明 drops_by" % id)
		check(not r.get("art", []).is_empty(), "%s 有图" % id)
		for a in r.get("art", []): check(_art_ok(str(a), catalog, variants), "%s 的图 %s 在" % [id, a])
		for zone in r.get("spawn", {}): check(str(zone) in ["farm", "land", "beach", "cave", "gravel"], "%s 的补杂物区认得：%s" % [id, zone])
	for item in WorldObjects.drops("tree_stump") + WorldObjects.row("tree_stump").get("hardwood", []):
		check(WorldObjects.item_id(str(item[0])) != "", "树桩掉的 %s 物品表里有" % item[0])
	var species := WorldObjects.species()
	check(species.size() == 10, "10 种野树")
	for kind in species:
		check(Loc.has(str(WorldObjects.doc().wild_species[kind].name)), "%s 的名字有文本" % kind)
		check(WorldObjects.item_id(str(species[kind].seed)) != "", "%s 的种子 %s 物品表里有" % [kind, species[kind].seed])
		check(ResourceLoader.exists("res://assets/map_world/spring/wildtree_%s.png" % species[kind].art), "%s 的图在" % kind)
		# 2026-11-15 芽、小苗、小树的图（界面 farm.gd 按 assets/map_world/<季节>/wildtree_<树种>_<阶段>.png 取；开局农场的树苗用小苗图）：
		# 四季都在，登记表 scenery:world_wildtree_<树种>_<阶段> 当季那条就是这张图（登记表按画布尺寸核对过），锚点是底边正中往上一行。
		for stage in ["sprout", "sapling", "young"]:
			var size := Vector2.ZERO
			for season in ["spring", "summer", "autumn", "winter"]:
				var path := "res://assets/map_world/%s/wildtree_%s_%s.png" % [season, species[kind].art, stage]
				var shown: Dictionary = variants.visual("scenery:world_wildtree_%s_%s" % [species[kind].art, stage], {"usage": "map", "season": season})
				var tex: Texture2D = shown.get("texture")
				check(ResourceLoader.exists(path) and tex != null and tex.resource_path == path, "%s 的%s %s 图在、登记对得上：%s" % [kind, stage, season, path])
				if tex == null: continue
				check(shown.get("anchor_px") == Vector2(tex.get_width() / 2.0, tex.get_height() - 1.0), "%s 的%s %s 锚点在底边正中" % [kind, stage, season])
				check(size == Vector2.ZERO or size == tex.get_size(), "%s 的%s 四季同尺寸" % [kind, stage])
				size = tex.get_size()
	# 浅滩找虫点 2026-11-15 有了约定的新图 shallow_pool（standard_v1 图册），画它，不再是程序画的水纹
	check(WorldObjects.art("shallow", catalog) == ["shallow_pool"] and ResourceLoader.exists(str(catalog.get("shallow_pool", {}).get("path", ""))), "浅滩用新图 shallow_pool，图册里有")
	for kind in WorldObjects.farm_trees():
		check(species.has(str(WorldObjects.farm_trees()[kind])), "开局的树 %s 是野树里的一种" % kind)
	check(WorldObjects.item_id("scallop") == "scallop" and Config.has_item("scallop"), "扇贝在物品表里")


func test_rules_from_table() -> void:
	check(Map.OBSTACLES.hash() == WorldObjects.obstacles().hash(), "开局障碍从总表读")
	check(WildDebris.KINDS.hash() == WorldObjects.debris_kinds().hash(), "每天补的杂物从总表读")
	check(WildDebris.MIX.hash() == WorldObjects.debris_mix().hash(), "各区比例从总表读")
	check(Map.WILD_TREE.hash() == WorldObjects.wild_tree().hash() and Map.WILD_SPECIES.hash() == WorldObjects.species().hash(), "野树从总表读")
	check(Map.BURNT_TREE.hash() == WorldObjects.burnt_tree().hash(), "雷击焦木从总表读")
	check(Config.MINE_NODE_RULES.hash() == WorldObjects.mine_nodes("trial").hash() and Config.MINE_NODE_RULES.has("stone") and Config.MINE_NODE_RULES.has("amber_stone"), "试炼之窟的石头从总表读")
	check(OldMine.NODE_RULES.hash() == WorldObjects.mine_nodes("old_mine").hash() and OldMine.NODE_RULES.size() == 6 and int(OldMine.NODE_RULES.big_stone.level) == 2, "九曲旧矿的矿点从总表读（大石头要铁镐，2026-11-16）")
	check(Map.TOOL_STAMINA.hash() == WorldObjects.tool_stamina().hash(), "工具体力从总表读")
	for zone in WildDebris.MIX:
		var total := 0
		for row in WildDebris.MIX[zone]: total += int(row[1])
		check(total == 100, "%s 区各种加起来十成：%d" % [zone, total])


func test_merges() -> void:
	for gone in ["grass", "rock", "pine", "stump", "shell"]:
		check(not Map.OBSTACLES.has(gone) and not WildDebris.KINDS.has(gone), "合并后没有旧种类 %s" % gone)
	check(Map.OBSTACLES.tallgrass.tools == ["tool_05_1"] and Map.OBSTACLES.tallgrass.drops == [["fiber", 1, 3]], "开局草丛并进高草：只能镰刀、纤维 1～3")
	check(WildDebris.KINDS.tallgrass.get("stubble", false), "高草割了留草茬")
	check(WildDebris.KINDS[WildDebris.PASTURE].drops == [["hay",1,1]] and not WorldObjects.row(WildDebris.PASTURE).blocks, "牧草用总表规则，割取一份干草且不挡路")
	check(Map.OBSTACLES.pebble.tools == ["pickaxe"] and int(Map.OBSTACLES.pebble.durability) == 1 and Map.OBSTACLES.pebble.drops == [["stone", 1, 3]], "开局石头并进小石头：镐子 1 下、石头 1～3 个（掉落照档案 §6）")
	check(Map.OBSTACLES.twig.tools == ["axe"] and WildDebris.KINDS.twig.tools == ["axe"], "树枝都用斧头")
	check(WildDebris.KINDS.driftwood.hand and WildDebris.KINDS.driftwood.tools.is_empty() and "driftwood" in WildDebris.KINDS.driftwood.art and not "log" in WildDebris.KINDS.driftwood.art, "漂流木用手捡、用漂流木的图")
	var shells := {"shell_sakura": "forage_06_2", "shell_conch": "forage_05_5", "shell_scallop": "scallop"}
	for kind in shells:
		check(WildDebris.KINDS.has(kind) and WildDebris.KINDS[kind].hand and str(WildDebris.KINDS[kind].drops[0][0]) == shells[kind], "%s 用手捡、掉 %s" % [kind, shells[kind]])
	check(Map.TREE_KINDS == ["oak", "maple", "cedar"], "开局的树：橡树、枫树、杉树")
	# 2026-11-16 用户定：树苗按阶段——刚冒出来的小苗斧头、镰刀；树苗及以上只能斧头，镐子锄头都不行
	check(Map.OBSTACLES.sapling.tools == ["axe"] and int(Map.OBSTACLES.sapling.durability) == 1, "树苗只能斧头、一下除掉")
	check(not Map.tool_fits("sapling", "tool_05_1") and not Map.tool_fits("sapling", "hoe") and not Map.tool_fits("sapling", "pickaxe"), "镰刀、锄头、镐子弄不动树苗")
	check(WorldObjects.wild_stage_rule("sprout").tools == ["axe", "tool_05_1"], "刚冒出来的小苗斧头、镰刀都行")
	for stage in ["sapling", "young", "tree", "stump"]:
		check(WorldObjects.wild_stage_rule(stage).tools == ["axe"], "野树%s只能斧头" % stage)
	check(int(Map.OBSTACLES.big_stump.min_level) == 1 and int(Map.OBSTACLES.log.min_level) == 2, "大树桩要铜斧、大倒木要铁斧")
	# 用户 2026-11-16 定五级、照星露谷：大树 10/8/6/4/2，普通石头各级 1 下，满级大石头、树都是 2 下。
	check(WorldObjects.hits("tree") == [10, 8, 6, 4, 2] and WorldObjects.hits("pebble") == [1, 1, 1, 1, 1] and WorldObjects.hits("mine_stone") == [1, 1, 1, 1, 1] and WorldObjects.hits("trial_stone") == [1, 1, 1, 1, 1], "大树 10/8/6/4/2、普通石头都是 1 下")
	check(int(WorldObjects.hits("mine_big_stone")[4]) == 2 and WorldObjects.min_level("mine_big_stone") == 2 and int(WorldObjects.hits("log")[4]) == 2, "矿里大石头要铁镐、满级大石头和大木头 2 下")
	for id in ["tree", "big_stump", "mine_big_stone", "mine_gem"]:
		var table: Array = WorldObjects.hits(id)
		for lv in 5:
			var p := WorldObjects.power_of(table, lv)
			check((p == 0) == (int(table[lv]) == 0) and (p == 0 or int(ceil(float(WorldObjects.durability(id)) / p)) == int(table[lv])), "%s %d 级照表敲 %d 下" % [id, lv, int(table[lv])])
	check(WorldObjects.power_of(WorldObjects.hits("tree"), 0, 1) == int(ceil(120.0 / 9)), "镐子力气每点少敲一下")
	check(WorldObjects.name_of("bush_clump") == "灌木丛" and WorldObjects.name_of("tallgrass") == "高草", "找虫的草丛改名灌木丛，要镰刀割的叫高草")
	check(Map.tool_fits("tallgrass", "tool_05_1") and not Map.tool_fits("tallgrass", "axe") and not Map.tool_fits("pebble", "tool_05_1") and Map.tool_fits("weeds", "hoe"), "工具能打什么照总表")


func _first(kind: String) -> Vector2i:
	var objects := Map.objects()
	for tile in objects:
		if str(objects[tile].kind) == kind: return tile
	return Vector2i(-1, -1)


func test_farm_tree_stump() -> void:
	Map.use_farm_debris(true)
	var tile := _first("oak")
	check(tile.x >= 0, "新农场开局有橡树")
	if tile.x < 0:
		Map.use_farm_debris(false)
		return
	var s = new_session()
	var plot := at(s, tile)
	var felled := {}
	for i in 10:  # 2026-11-16 五级：普通斧头砍大树 10 下
		felled = run(s, "clear_obstacle", {"plot_id": plot, "tool_id": "axe"})
		if felled.get("result", {}).get("clearing", {}).get("stump", false): break
	var c: Dictionary = felled.get("result", {}).get("clearing", {})
	check(c.get("stump", false) and not c.get("cleared", true), "开局的橡树砍倒留树桩")
	check(s.view().get("farm_stumps", {}).has(plot), "视图里有树桩")
	check(c.get("rewards", []).any(func(r): return str(r.id) == "wood"), "大树倒下掉木材：%s" % [c.get("rewards")])
	var seed := WorldObjects.item_id(str(Map.WILD_SPECIES.oak.seed))
	check(Map.wild_drops("farm", "tree", "oak").any(func(r): return str(r[0]) == seed), "开局的橡树会掉橡子")
	check(Map.obstacle_at(tile, s._cleared(s._snapshot())) == "oak", "树桩还挡着、不能耕")
	var done := {}
	for i in 6:
		done = run(s, "clear_obstacle", {"plot_id": plot, "tool_id": "axe"})
		if done.get("result", {}).get("clearing", {}).get("cleared", false): break
	check(done.get("result", {}).get("clearing", {}).get("cleared", false), "树桩砍掉才清空")
	check(not s.view().get("farm_stumps", {}).has(plot) and Map.obstacle_at(tile, s._cleared(s._snapshot())) == "", "清空后这格没东西了")
	var path: String = temp_root + "/world_objects_stump.json"
	var s2 = new_session()
	var plot2 := at(s2, tile)
	for i in 10:
		if run(s2, "clear_obstacle", {"plot_id": plot2, "tool_id": "axe"}).get("result", {}).get("clearing", {}).get("stump", false): break
	check(s2.save_game(path).get("ok", false), "有树桩的存档存得下")
	var s3 = new_session()
	check(s3.load_game(path).get("ok", false), "有树桩的存档读得回：%s" % [s3.load_game(path)])
	check(s3.view().get("farm_stumps", {}).has(plot2), "读回来树桩还在")
	Map.use_farm_debris(false)


func test_big_stump_2x2() -> void:
	Map.use_farm_debris(true)
	var objects := Map.objects()
	var main := Vector2i(-1, -1)
	for tile in objects:
		if str(objects[tile].kind) == "big_stump" and not objects[tile].has("main"):
			main = tile
			break
	check(main.x >= 0, "新农场开局有大树桩")
	if main.x < 0:
		Map.use_farm_debris(false)
		return
	# 2026-11-16 用户试玩：图只有一格高（128×128 画布下半），原来占 2×2 上面一排是空气墙，改成占根部 2×1
	var parts := [main, main + Vector2i(1, 0)]
	check(parts.all(func(c): return Map.obstacle_at(c) == "big_stump" and Map.obstacle_main(c) == main), "大树桩占 2×1 格，两格都算这一件")
	check(not parts.any(func(c): return Map.cultivable(c)), "大树桩占的两格都不能耕")
	check(Map.obstacle_at(main + Vector2i(0, -1)) != "big_stump" and Map.obstacle_at(main + Vector2i(1, -1)) != "big_stump", "大树桩上面一排不挡路（图上那里是空的）")
	var s = new_session()
	set_tool_level(s, "axe", 1)
	var corner: Vector2i = parts[1]
	var plot := at(s, corner)
	var done := {}
	for i in 6:
		done = run(s, "clear_obstacle", {"plot_id": plot, "tool_id": "axe"})
		if done.get("result", {}).get("clearing", {}).get("cleared", false): break
	check(str(done.get("result", {}).get("clearing", {}).get("plot_id", "")) == Map.plot_id(main), "打右边那格也记在左边那格名下")
	var cleared: Dictionary = s._cleared(s._snapshot())
	check(parts.all(func(c): return Map.obstacle_at(c, cleared) == ""), "清掉以后两格都空了")
	Map.use_farm_debris(false)


## 2026-11-16 用户定：开局的树苗只能斧头（镰刀、锄头、镐子都弄不动）。
func test_sapling_axe_only() -> void:
	Map.use_farm_debris(true)
	var tile := _first("sapling")
	check(tile.x >= 0, "新农场开局有树苗")
	if tile.x < 0:
		Map.use_farm_debris(false)
		return
	var s = new_session()
	for tool in ["tool_05_1", "hoe", "pickaxe"]:
		check(not s.command("clear_obstacle", {"plot_id": at(s, tile), "tool_id": tool}).get("ok", false), "树苗用%s弄不动" % tool)
	var cut := run(s, "clear_obstacle", {"plot_id": at(s, tile), "tool_id": "axe"})
	check(cut.get("result", {}).get("clearing", {}).get("cleared", false), "树苗斧头一下除掉")
	Map.use_farm_debris(false)


func test_farm_tallgrass_stubble() -> void:
	Map.use_farm_debris(true)
	var tile := _first("tallgrass")
	check(tile.x >= 0, "新农场开局有高草（原来的草丛）")
	if tile.x < 0:
		Map.use_farm_debris(false)
		return
	var s = new_session()
	var cut := run(s, "clear_obstacle", {"plot_id": at(s, tile), "tool_id": "tool_05_1"})
	var got: Array = cut.get("result", {}).get("clearing", {}).get("rewards", [])
	check(got.all(func(r): return str(r.id) in ["fiber", "hay"]) and got.any(func(r): return str(r.id) == "fiber" and int(r.quantity) >= 1 and int(r.quantity) <= 3), "开局高草出纤维 1～3：%s" % [got])
	var key := WildDebris.key_of("farm", tile)
	check(s.view().get("debris_stubble", {}).has(key), "农场上的高草割了留草茬")
	for i in WildDebris.STUBBLE_DAYS:
		home(s)
		run(s, "sleep")
	var back: Dictionary = s.view().get("debris", {}).get(key, {})
	check(str(back.get("kind", "")) == "tallgrass" or WildDebris.season_of(int(s.view().calendar.get("day", 1))) == "winter", "%d 天后农场上的高草长回来：%s" % [WildDebris.STUBBLE_DAYS, back])
	Map.use_farm_debris(false)


func test_wind_twigs() -> void:
	var s = new_session()
	var snap: Dictionary = s._snapshot()
	var windy := -1
	var keys: Array = []
	for day in range(1, 225):
		keys = s._wind_twig_keys(snap, day)
		if not keys.is_empty():
			windy = day
			break
	check(windy > 0, "两年里有刮大风的日子")
	check(keys.all(func(k): return not WildDebris.parse_key(str(k)).is_empty()), "刮风补的树枝是杂物的位置：%s" % [keys.slice(0, 3)])
	var st: Dictionary = WildDebris.advance({"day": windy - 1, "spots": {}, "stubble": {}}, windy, "wind_test", func(_k): return false, func(d): return keys if d == windy else [])
	var twigs := 0
	for k in keys:
		if str(st.spots.get(k, {}).get("kind", "")) == "twig": twigs += 1
	check(twigs > 0, "刮大风那天在树旁补了 %d 根要斧头的树枝" % twigs)
	check(s._wind_drops_for(snap, s._domains(snap).clock).all(func(d): return str(d.kind) != "branch"), "风吹落的树枝不再用手捡")


func test_old_save_cleanup() -> void:
	var s = new_session()
	var game := {"debris": {"day": 1, "spots": {"shionone_beach|3|4": {"kind": "shell", "art": "shell", "day": 1}, "farm|30|30": {"kind": "pebble", "art": "rock", "day": 1},
		"farm|31|30": {"kind": "weeds", "art": "weeds", "day": 1}}, "stubble": {}},
		"clearing": {"cleared": {"clear_farm:tile:0:0": true}, "damage": {}}}
	s._clean_world_objects(game)
	check(not game.debris.spots.has("shionone_beach|3|4"), "旧存档里表里没有的种类（旧贝壳）读档时去掉")
	check(str(game.debris.spots.get("farm|30|30", {}).get("art", "")) in WildDebris.KINDS.pebble.art, "旧图名换成表里的图")
	check(game.debris.spots.has("farm|31|30"), "表里有的照留")
	check(WildDebris.valid(game.debris, 1), "去掉以后存档合规矩")
	check(game.clearing.cleared.is_empty(), "不是开局障碍的清理记录去掉")
