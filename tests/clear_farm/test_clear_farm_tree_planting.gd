extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 种树照星露谷（2026-11-15 用户问“种树的规则和星露谷一样吧，三乘三”，核实和规则见 docs/gameplay/工具交互规则.md 的“种树”一节，
## 数值在总表 config/world_objects.json 的 fruit_tree 一行和 wild_growth）：
## 果树能种在农场任何空地上（六个果树位是默认位置）——这一格空着、四周两格内没有别的树、周围一圈八格都空才能种（空耕地不算占着）；
## 还没长成时周围一圈有东西，那一夜不长，第二天结算里提一句；野树种子能种在农场空地上（不查旁边），旁边八格有长成的大树就停在小树；
## 野树冬天不长、不冒芽，果树冬天照长；冒芽什么工具都能除掉、还回种子；种着树的格不能耕；存读档、旧指纹的存档照旧读得进。
const Names = preload("res://runtime/item_names.gd")
const WorldObjects = preload("res://runtime/world_objects.gd")
const Config = preload("res://runtime/game_config.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_rules_from_table()
	test_fruit_tree_anywhere()
	test_fruit_tree_needs_space()
	test_fruit_tree_growth_blocked()
	test_seed_on_farm()
	test_seed_blocked_by_big_tree()
	test_winter()
	test_old_fingerprint_save()
	print("Clear farm tree planting: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func give(s, item: String, n: int) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.slots.append({"id": item, "quantity": n, "quality": 0})
	var known = s._acquisition().observe(doc.state.domains[s.NS].acquisition_history, [item], [])
	check(known.ok, "背包补 %s" % item)
	doc.state.domains[s.NS].acquisition_history = known.candidate
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "背包补 %s 读得进" % item)
	s.ledger = candidate


## 农场上一块能种的空地（不是六个默认果树位、下面一格站得住、离 avoid 里的格都隔开 gap 格以上）；need 是另外要满足的条件。
func open_tile(s, kind: String, avoid: Array = [], gap: int = 4, need: Callable = Callable()) -> Vector2i:
	var snap: Dictionary = s._snapshot()
	var day := int(s.view().day)
	for y in range(18, 44):
		for x in range(16, 76):
			var t := Vector2i(x, y)
			if Map.fruit_plot_at(t) != Map.plot_id(t) or not Map.walkable(Map.tile_center(t + Vector2i(0, 1))): continue
			if avoid.any(func(a): return absi(a.x - t.x) <= gap and absi(a.y - t.y) <= gap): continue
			if need.is_valid() and not need.call(t): continue
			if s._tree_plant_error(snap, day, t, kind) == "": return t
	return Vector2i(-1, -1)


func tree_at(s, tile: Vector2i) -> Dictionary:
	for t in s.view().trees:
		if str(t.plot) == Map.fruit_plot_at(tile): return t
	return {}


func sleep(s) -> void:
	home(s)
	run(s, "sleep")


func test_rules_from_table() -> void:
	var rule := WorldObjects.fruit_tree()
	check(int(rule.clear) == 1 and int(rule.spacing) == 2, "果树：周围一圈要空、离别的树隔两格（总表 fruit_tree.plant）")
	check(bool(rule.winter) and bool(rule.needs_clear), "果树冬天照长、周围有东西那一夜不长（总表 fruit_tree.grow）")
	check(rule.dig_tools == ["axe", "hoe"] and is_equal_approx(float(rule.dig_before), 0.33) and int(rule.sapling_back) == 1, "刚种下的树苗斧头锄头挖起、砍倒还回一棵树苗（总表 fruit_tree）")
	var peach: Dictionary = Config.orchard().peach
	check(int(peach.durability) == int(rule.durability) and int(peach.wood_min) == int(rule.wood_min) and int(peach.wood_max) == int(rule.wood_max) and int(peach.max_fruit) == int(rule.max_fruit), "果园的砍几下、木材、最多挂几个从总表读：%s" % peach)
	check(rule.hits == [10, 8, 6, 4, 2] and int(peach.durability) == 120 and int(peach.wood_min) == 8 and int(peach.wood_max) == 12 and int(peach.daily_fruit) == 1 and int(peach.max_fruit) == 3, "数值照游戏档案 §4、§6 没变")
	var wild: Dictionary = Map.WILD_TREE
	check(not bool(wild.winter) and str(wild.blocked_stage) == "young" and wild.blocked_by == ["tree"] and int(wild.plant_spacing) == 0, "野树：冬天不长、旁边有大树停在小树、种子不查旁边（总表 wild_growth）")
	check(WorldObjects.wild_stage_rule("sprout").tools == ["axe", "tool_05_1"] and int(WorldObjects.wild_stage_rule("sprout").seed_back) == 1, "冒芽斧头、镰刀能除（用户 2026-11-16 定）、还回种子")
	check(WorldObjects.wild_stage_rule("young").tools == ["axe"] and WorldObjects.wild_stage_rule("tree").tools == ["axe"] and WorldObjects.wild_stage_rule("stump").tools == ["axe"], "小树、大树、树桩要斧头")
	check(WorldObjects.wild_stage_rule("sapling").row == "sapling", "小苗照开局树苗那一行（任何工具一下）")


func test_fruit_tree_anywhere() -> void:
	var s = new_session()
	var tile := open_tile(s, "fruit", [Vector2i(29, 24)], 5)
	check(tile.x >= 0, "农场上找得到一块能种果树的空地：%s" % tile)
	if tile.x < 0: return
	at(s, tile + Vector2i(0, 1))
	var orchard_tile := Vector2i(Map.ORCHARD_TILES.orchard_01[0], Map.ORCHARD_TILES.orchard_01[1])
	reject(s, "tree_plant", {"plot_id": Map.plot_id(orchard_tile), "species": "peach"}, "默认果树位那一格只认 orchard_01，不认格编号")
	run(s, "tree_plant", {"plot_id": Map.plot_id(tile), "species": "peach"})
	var tree := tree_at(s, tile)
	check(str(tree.get("plot", "")) == Map.plot_id(tile) and s._quantity("peach_sapling") == 0, "果树种在六个果树位以外的空地上")
	reject(s, "till", {"plot_id": Map.plot_id(tile)}, "种着树的格不能耕")
	check(s._debris_blocked(s._snapshot(), "farm|%d|%d" % [tile.x, tile.y]), "每天补的杂物不会长在树上")
	# 六个默认果树位照旧能种
	fixture_resources(s, int(s.view().money), [{"id": "peach_sapling", "quantity": 1, "quality": 0}])
	goto(s, "farm", Map.orchard_center("orchard_04") + Vector2(0, 16))
	run(s, "tree_plant", {"plot_id": "orchard_04", "species": "peach"})
	check(s.view().trees.size() == 2 and s.view().orchard_plots[3].occupied, "默认果树位照旧能种，照旧用 orchard_04")
	check(s.save_game(temp_root + "/anywhere.json").ok, "存档")
	var back = Session.new()
	back.configure_map("clear_farm")
	check(back.load_game(temp_root + "/anywhere.json").ok and back.view().trees.size() == 2 and not tree_at(back, tile).is_empty(), "种在空地上的果树存读档照旧")


func test_fruit_tree_needs_space() -> void:
	var s = new_session()
	fixture_resources(s, int(s.view().money), [{"id": "peach_sapling", "quantity": 2, "quality": 0}])
	var day := int(s.view().day)
	# 要一块旁边那格能耕的空地，下面先在旁边耕地、播种
	var tile := open_tile(s, "fruit", [Vector2i(29, 24)], 5, func(t): return Map.cultivable(t + Vector2i(1, 0)) and not Map.reserved(t + Vector2i(1, 0)) and Map.walkable(Map.tile_center(t + Vector2i(1, 1))))
	check(tile.x >= 0, "找得到一块旁边能耕的空地：%s" % tile)
	if tile.x < 0: return
	var side := tile + Vector2i(1, 0)
	at(s, side + Vector2i(0, 1))
	run(s, "till", {"plot_id": Map.plot_id(side)})
	check(s._tree_plant_error(s._snapshot(), day, tile, "fruit") == "", "旁边只是空耕地不算占着（同星露谷）")
	run(s, "sow", {"plot_id": Map.plot_id(side), "crop_id": "turnip"})
	check(s._tree_plant_error(s._snapshot(), day, tile, "fruit") == "tree_needs_space", "旁边种着作物：周围一圈不空")
	at(s, tile + Vector2i(0, 1))
	var refused: Dictionary = s.command("tree_plant", {"plot_id": Map.plot_id(tile), "species": "peach"})
	check(str(refused.get("error", "")) == "tree_needs_space" and tree_at(s, tile).is_empty(), "周围一圈八格不空就不能种：%s" % refused)
	at(s, side + Vector2i(0, 1))
	check(str(s.command("tree_plant", {"plot_id": Map.plot_id(side), "species": "peach"}).get("error", "")) == "tree_spot_taken", "耕地那一格本身不能种树")
	# 离别的树至少隔两格
	var first := open_tile(s, "fruit", [Vector2i(29, 24), tile], 5, func(t): return s._tree_plant_error(s._snapshot(), day, t + Vector2i(3, 0), "fruit") == "" and Map.walkable(Map.tile_center(t + Vector2i(2, 1))) and Map.walkable(Map.tile_center(t + Vector2i(3, 1))))
	check(first.x >= 0, "找得到一排能种的空地：%s" % first)
	if first.x < 0: return
	at(s, first + Vector2i(0, 1))
	run(s, "tree_plant", {"plot_id": Map.plot_id(first), "species": "peach"})
	at(s, first + Vector2i(2, 1))
	var near: Dictionary = s.command("tree_plant", {"plot_id": Map.plot_id(first + Vector2i(2, 0)), "species": "peach"})
	check(str(near.get("error", "")) == "tree_too_close", "两格以内有树不能种：%s" % near)
	at(s, first + Vector2i(3, 1))
	run(s, "tree_plant", {"plot_id": Map.plot_id(first + Vector2i(3, 0)), "species": "peach"})
	check(not tree_at(s, first + Vector2i(3, 0)).is_empty(), "隔开两格（第三格）就能种，同六个默认果树位的间距")


func test_fruit_tree_growth_blocked() -> void:
	var s = new_session()
	var acorn := Names.id("橡子")
	give(s, acorn, 2)
	var tile := open_tile(s, "fruit", [Vector2i(29, 24)], 5, func(t): return Map.tree_ground(t + Vector2i(1, 0)) and Map.walkable(Map.tile_center(t + Vector2i(1, 1))))
	check(tile.x >= 0, "找得到能种果树的空地：%s" % tile)
	if tile.x < 0: return
	at(s, tile + Vector2i(0, 1))
	run(s, "tree_plant", {"plot_id": Map.plot_id(tile), "species": "peach"})
	sleep(s)
	check(int(tree_at(s, tile).growth) == 1, "周围空着：一夜长一天")
	# 野树种子可以挨着果树种（种子不查旁边），但挡着还没长成的果树：那一夜果树不长
	var key := "farm|" + Map.plot_id(tile + Vector2i(1, 0))
	at(s, tile + Vector2i(1, 1))
	run(s, "wild_plant", {"tree_key": key, "item_id": acorn})
	sleep(s)
	check(int(tree_at(s, tile).growth) == 1, "周围一圈有东西（冒芽的橡树）：那一夜不长")
	var report: Dictionary = s.view().last_day_end
	var peach_name := str(Config.item_name("peach_sapling")).trim_suffix("苗")
	check(report.get("orchard_blocked", []) == ["peach"] and peach_name in report.get("orchard_blocked_names", []), "第二天结算里提一句哪棵果树没长：%s" % report.get("orchard_blocked_names", []))
	# 冒芽斧头、镰刀能除掉（用户 2026-11-16 定），还回种子
	at(s, tile + Vector2i(1, 1))
	var acorns: int = s._quantity(acorn)
	var removed: Dictionary = run(s, "wild_chop", {"tree_key": key, "tool_id": "tool_05_1"})
	check(removed.get("result", {}).get("wild", {}).get("felled", false) and not s._snapshot().get("wild_trees", {}).has(key), "镰刀一下除掉冒芽，农场上那一格空了")
	s.pick_ground_drops()
	check(s._quantity(acorn) == acorns + 1, "除掉冒芽还回橡子")
	sleep(s)
	check(int(tree_at(s, tile).growth) == 2 and not s.view().last_day_end.has("orchard_blocked"), "清空以后接着长")


func test_seed_on_farm() -> void:
	var s = new_session()
	var acorn := Names.id("橡子")
	give(s, acorn, 3)
	var tile := open_tile(s, "wild", [Vector2i(29, 24)], 5)
	check(tile.x >= 0, "农场上找得到能种树种子的空地：%s" % tile)
	if tile.x < 0: return
	var key := "farm|" + Map.plot_id(tile)
	var day := int(s.view().day)
	at(s, tile + Vector2i(0, 1))
	reject(s, "wild_plant", {"tree_key": key, "item_id": "wood"}, "木材不是树种子")
	run(s, "wild_plant", {"tree_key": key, "item_id": acorn})
	check(s._quantity(acorn) == 2, "种下用掉 1 颗橡子")
	var snap: Dictionary = s._snapshot()
	check(s._wild_stage(snap, key, day) == "sprout" and s._wild_stage(snap, key, day + 4) == "sapling" and s._wild_stage(snap, key, day + 9) == "young", "照阶段长成小苗、小树")
	check(s._wild_stage(snap, key, day + 15) == "tree" and s._wild_species(snap, key) == "oak", "旁边没有大树，15 天后长成橡树")
	check(str(s.view().get("wild", {}).get(key, {}).get("stage", "")) == "sprout" and str(s.view().wild[key].get("species", "")) == "oak", "视图里写着农场上这棵的段和树种（界面画图用）")
	reject(s, "wild_plant", {"tree_key": key, "item_id": acorn}, "同一格再种")
	reject(s, "till", {"plot_id": Map.plot_id(tile)}, "种着树种子的格不能耕")
	reject(s, "wild_chop", {"tree_key": key, "tool_id": "watering_can"}, "水壶除不掉冒芽")
	# 不能种的地：不是能耕的软地面（家门口的路）
	var door := Vector2i((Map.SPAWN / 16.0).floor())
	if not Map.tree_ground(door):
		goto(s, "farm", Map.SPAWN)
		check(str(s.command("wild_plant", {"tree_key": "farm|" + Map.plot_id(door), "item_id": acorn}).get("error", "")) == "placement_denied", "家门口的路上不能种")
	check(s.save_game(temp_root + "/seed_farm.json").ok, "存档")
	var back = Session.new()
	back.configure_map("clear_farm")
	check(back.load_game(temp_root + "/seed_farm.json").ok and back._wild_stage(back._snapshot(), key, day) == "sprout", "农场上种的树种子存读档照旧")
	check(not back._lightning_trees(back._snapshot(), {"day": day, "burnt": {}, "removed": {}}).has(key), "农场上种的野树还不进雷击名单（没做，见报告）")


func test_seed_blocked_by_big_tree() -> void:
	var s = new_session()
	var acorn := Names.id("橡子")
	give(s, acorn, 4)
	var tile := open_tile(s, "wild", [Vector2i(29, 24)], 5, func(t): return Map.tree_ground(t + Vector2i(1, 0)) and Map.walkable(Map.tile_center(t + Vector2i(1, 1))))
	check(tile.x >= 0, "找得到两格挨着的空地：%s" % tile)
	if tile.x < 0: return
	var a := "farm|" + Map.plot_id(tile)
	var b := "farm|" + Map.plot_id(tile + Vector2i(1, 0))
	var day := int(s.view().day)
	at(s, tile + Vector2i(0, 1))
	run(s, "wild_plant", {"tree_key": a, "item_id": acorn})
	sleep(s)
	at(s, tile + Vector2i(1, 1))
	run(s, "wild_plant", {"tree_key": b, "item_id": acorn})
	var snap: Dictionary = s._snapshot()
	check(s._wild_stage(snap, a, day + 15) == "tree" and s._wild_stage(snap, b, day + 15) == "young", "先种的先长成")
	check(s._wild_stage(snap, b, day + 16) == "young" and s._wild_stage(snap, b, day + 60) == "young", "旁边八格有长成的大树：后种的一直停在小树（照星露谷第 4 阶段）")
	var stumped: Dictionary = snap.duplicate(true)
	stumped.wild_trees[a] = {"state": "stump", "day": day + 20, "hits": 0, "species": "oak"}
	check(s._wild_stage(stumped, b, day + 20) == "tree", "挡着的大树砍成树桩，天数够了就长成（树桩不算大树）")
	# 同一天挨着种的两棵：按编号先后定一棵长成
	var both: Dictionary = snap.duplicate(true)
	both.wild_trees[b] = {"state": "planted", "day": day, "hits": 0, "species": "oak"}
	var stages: Dictionary = s._farm_wild_stages(both, day + 15)
	check([stages[a], stages[b]].count("tree") == 1 and [stages[a], stages[b]].count("young") == 1, "同一天挨着种的两棵只有一棵长成：%s" % stages)
	# 果树不算挡住野树的大树（星露谷只算野树）
	var fruit_next: Dictionary = snap.duplicate(true)
	fruit_next.wild_trees.erase(a)
	fruit_next.orchard.trees["tree:99"] = {"species": "peach", "plot": Map.fruit_plot_at(tile), "planted_day": 1, "growth": 28, "fruit": 0, "hp": 10}
	check(s._wild_stage(fruit_next, b, day + 16) == "tree", "旁边是长成的果树不挡野树长成")


func test_winter() -> void:
	var s = new_session()
	check(s._growing_days(80, 120) == 12, "秋 24 日种到第二年春 8 日：冬天 28 天不算，只长 12 天")
	check(s._growing_days(1, 16) == 15, "春天照常一天长一天")
	var tile := open_tile(s, "wild", [Vector2i(29, 24)], 5)
	if tile.x < 0: return
	var key := "farm|" + Map.plot_id(tile)
	var snap: Dictionary = s._snapshot()
	snap["wild_trees"] = {key: {"state": "planted", "day": 85, "hits": 0, "species": "oak"}}
	check(s._wild_stage(snap, key, 112) == "sprout", "冬天第一天种下，一整个冬天都是冒芽")
	check(s._wild_stage(snap, key, 117) == "sapling", "开春以后接着长（第 117 天长了 5 天，是小苗）")
	# 野外砍光的树坑冬天不冒芽
	var pit := "cicada_forest|%d" % int(World.wood("cicada_forest").keys()[0])
	snap["wild_trees"] = {pit: {"state": "empty", "day": 85, "hits": 0}}
	check(s._wild_stage(snap, pit, 112) == "empty", "野外的空树坑冬天不冒芽")
	# 果树冬天照长：周围空着的果树冬天不算挡着
	var plain: Dictionary = s._snapshot()
	plain.orchard.trees["tree:1"] = {"species": "peach", "plot": "orchard_02", "planted_day": 1, "growth": 3, "fruit": 0, "hp": 10}
	check(s._fruit_blocked(plain, 1, "winter").is_empty(), "果树冬天照样长（同星露谷）")


## 旧存档：改表以前的指纹（main 上的 baab0582…）走升级照旧读得进，默认果树位上的树还在。
func test_old_fingerprint_save() -> void:
	var s = new_session()
	goto(s, "farm", Map.orchard_center("orchard_01") + Vector2(0, 16))
	run(s, "tree_plant", {"plot_id": "orchard_01", "species": "peach"})
	var path := temp_root + "/old_print.json"
	check(s.save_game(path).ok, "存档")
	var doc = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(doc is Dictionary and doc.get("config_hash") == s._save_fingerprint(), "存档写的是现在的指纹")
	doc.config_hash = "baab0582099ab68a6695c80a5e2d5d4eb921e32ab000b80b167bb69ec9a62dd5"
	write_text(path, JSON.stringify(doc))
	var back = Session.new()
	back.configure_map("clear_farm")
	var loaded: Dictionary = back.load_game(path)
	check(loaded.get("ok", false) and back.view().trees.size() == 1 and str(back.view().trees[0].plot) == "orchard_01", "改表以前的存档走升级读得进，果树还在：%s" % loaded)
