extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 10 种野树（2026-11-12 用户确认都能砍，主管派野外做）：杉、松、橡、枫、樱、银杏、栗、柳、榉、樟。
## 每棵野树按地图画的树定树种；大树倒下掉木材、纤维和自己的种子（0～1），橡、榉、樟的树桩出硬木（0～1）；
## 砍光的空地上种树种子，照现有阶段长成同一种树，存读档记得住。
const Names = preload("res://runtime/item_names.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	test_tables()
	test_decor_trees()
	test_species_match_art()
	test_chop_and_plant()
	print("Clear farm wild species: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func ids(rows: Array) -> Array:
	return rows.map(func(r): return str(r[0]))


func test_tables() -> void:
	check(Map.WILD_SPECIES.size() == 10, "10 种野树")
	for kind in Map.WILD_SPECIES:
		var seed_id := Map.WorldObjects.item_id(str(Map.WILD_SPECIES[kind].seed))
		check(seed_id != "" and Map.seed_species(seed_id) == kind, "%s 的种子 %s 在物品表里、认得回树种" % [kind, Map.WILD_SPECIES[kind].seed])
	for area in World.GRID_WOOD:
		for kind in World.GRID_WOOD[area]: check(Map.WILD_SPECIES.has(kind), "%s 的树种 %s 在表里" % [area, kind])
	var hard := Names.id("硬木")
	var acorn := Names.id("橡子")
	check(acorn in ids(Map.wild_drops("cicada_forest", "tree", "oak")), "橡树倒下可能掉橡子")
	check(Names.id("栗子") in ids(Map.wild_drops("cicada_forest", "tree", "chestnut")) and not acorn in ids(Map.wild_drops("cicada_forest", "tree", "chestnut")), "栗树掉栗子、不掉橡子")
	check(Names.id("白果") in ids(Map.wild_drops("jizo_path", "tree", "ginkgo")), "银杏掉白果")
	for kind in ["oak", "zelkova", "persimmon"]: check(hard in ids(Map.wild_drops("x", "stump", kind)), "%s 的树桩出硬木" % kind)
	for kind in ["maple", "cedar", "birch", "alder", "ginkgo"]: check(not hard in ids(Map.wild_drops("x", "stump", kind)), "%s 的树桩不出硬木" % kind)
	check(Names.id("藤") in ids(Map.wild_drops("cicada_forest", "tree", "oak")), "蝉时雨森林的大树照旧顺带掉藤")


## 每棵能砍的野树的树种和地图场景里画的那棵一样（地图会话 2026-11-12 起按位置挑树种、村里另摆能砍的柳、樟）。
func test_species_match_art() -> void:
	var total := 0
	var seen := {}
	for area in World.AREAS:
		var path := "res://tools/art/map_grid/scenes/%s.tscn" % area
		if World.wood(area).is_empty() or not ResourceLoader.exists(path): continue
		var scene: Node = load(path).instantiate()
		var bad := []
		var layer: Node = scene.get_node_or_null("摆设")
		for o in (layer.get_children() if layer != null else []):
			if not (o is Sprite2D and String(o.name).begins_with("美术_能砍的树")): continue
			var drawn := str(o.get("item_id")).trim_prefix("wild_tree_").replace("sawtooth_oak", "oak")
			var index := World.tree_index_at(area, Vector2(o.position.x, o.position.y - 1.0))
			if index < 0: continue
			total += 1
			seen[drawn] = true
			if str(World.wood(area).get(index, "")) != drawn: bad.append("%d:%s/%s" % [index, World.wood(area).get(index, ""), drawn])
		scene.free()
		check(bad.is_empty(), "%s：每棵野树的树种和画的一样 %s" % [area, bad.slice(0, 5)])
	check(total > 100, "核对了 %d 棵画出来的野树" % total)
	# 2026-11-12 晚主管定：能砍的樱、柳、樟换成柿树、桤木、白桦（和装饰树不同品种），旧种子删了
	for kind in ["persimmon", "alder", "birch", "ginkgo"]: check(seen.has(kind), "地图上有能砍的%s：%s" % [kind, seen.keys()])
	for kind in ["sakura", "willow", "camphor"]: check(not seen.has(kind) and not Map.WILD_SPECIES.has(kind), "能砍的树里没有和装饰树同品种的%s" % kind)
	check(World.wood("shop_street").is_empty() and World.wood("furinkoji").values().has("alder"), "商店街不放能砍的树，风铃巷河边是桤木林")
	check(Names.id("涩柿") in ids(Map.wild_drops("misake", "tree", "persimmon")) and Names.id("桤木果") in ids(Map.wild_drops("furinkoji", "tree", "alder"))
		and Names.id("桦树皮") in ids(Map.wild_drops("sea_slope", "tree", "birch")), "柿树掉涩柿、桤木掉桤木果、白桦掉桦树皮")
	for old in ["樱树种子", "柳枝", "樟树籽"]: check(Names.id(old) == "", "旧种子%s删了" % old)


## 装饰树不掉东西（用户 2026-11-12 定）：地图上“装饰树”格不算野树——不在野树列表里（砍、掉木材种子硬木、摇树、抹蜜、找虫、雷击都只认野树列表），
## 站在装饰树格上也对不上任何一棵野树。只有“能砍的树”格才是野树。
func test_decor_trees() -> void:
	var maps := 0
	for path in DirAccess.get_files_at(World.GRID_LAYOUT_DIR):
		if not path.ends_with(".json"): continue
		var area := path.get_basename()
		if not World.AREAS.has(area): continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(World.GRID_LAYOUT_DIR + path))
		if not data is Dictionary or not data.get("rows") is Array: continue
		var deco := ""
		for code in data.get("codes", {}):
			if str(data.codes[code].get("name", "")) == "装饰树": deco = str(code)
		if deco == "": continue
		var cells := []
		for y in data.rows.size():
			for x in str(data.rows[y]).length():
				if str(data.rows[y])[x] == deco: cells.append(Vector2i(x, y))
		if cells.is_empty(): continue
		maps += 1
		var tree_cells := {}
		for p in World.trees(area): tree_cells[Vector2i(int(p[0]) / 16, int(p[1]) / 16)] = true
		check(not cells.any(func(c): return tree_cells.has(c)), "%s：装饰树格不在野树列表里" % area)
		check(cells.all(func(c): return World.tree_index_at(area, Vector2(c) * 16.0 + Vector2(8, 8)) < 0), "%s：站在装饰树格上对不上野树（砍不了、不掉东西）" % area)
	check(maps > 0, "有装饰树的地图都查过了（%d 张）" % maps)


func give(s, item: String, n: int) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.slots.append({"id": item, "quantity": n, "quality": 0})
	var known = s._acquisition().observe(doc.state.domains[s.NS].acquisition_history, [item], [])
	check(known.ok, "背包补 %s" % item)
	doc.state.domains[s.NS].acquisition_history = known.candidate
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "背包补 %s 读得进" % item)
	s.ledger = candidate


func test_chop_and_plant() -> void:
	var s = new_session()
	var area := "cicada_forest"
	var trees: Array = World.trees(area)
	var hollow: Array = s._hollow_trees()
	var key := ""
	var stand := Vector2.ZERO
	for i in trees.size():
		if hollow.has("%s|%d" % [area, i]): continue
		var c := Vector2(trees[i][0], trees[i][1])
		for d in [Vector2(0, 16), Vector2(16, 0), Vector2(-16, 0), Vector2(0, -16)]:
			if key == "" and World.walkable(area, c + d):
				key = "%s|%d" % [area, i]
				stand = c + d
		if key != "": break
	check(key != "", "找到站得到旁边的野树")
	if key == "": return
	goto(s, area, stand)
	var kind: String = s._wild_species(s._snapshot(), key)
	check(Map.WILD_SPECIES.has(kind), "这棵树的树种在表里：%s" % kind)
	var acorn := Names.id("橡子")
	give(s, acorn, 2)
	reject(s, "wild_plant", {"tree_key": key, "item_id": acorn}, "大树上种树")
	var r: Dictionary = {}
	for i in 12:
		r = run(s, "wild_chop", {"tree_key": key})
		if str(r.get("result", {}).get("wild", {}).get("state", "")) == "stump": break
	check(str(r.get("result", {}).get("wild", {}).get("species", "")) == kind, "砍倒结果里写着树种")
	var allowed := ids(Map.wild_drops(area, "tree", kind))
	check(r.get("result", {}).get("wild", {}).get("rewards", []).all(func(it): return str(it.id) in allowed), "掉的东西都在这种树的掉落表里")
	for i in 12:
		r = run(s, "wild_chop", {"tree_key": key})
		if str(r.get("result", {}).get("wild", {}).get("state", "")) == "empty": break
	reject(s, "wild_plant", {"tree_key": key, "item_id": "wood"}, "木材不是树种子")
	var day := int(s.view().day)
	run(s, "wild_plant", {"tree_key": key, "item_id": acorn})
	check(s._quantity(acorn) == 1, "种下用掉 1 颗橡子")
	var snap: Dictionary = s._snapshot()
	check(s._wild_stage(snap, key, day) == "sprout", "种下当天冒芽")
	check(s._wild_stage(snap, key, day + 4) == "sapling" and s._wild_stage(snap, key, day + 9) == "young", "照阶段长成小苗、小树")
	check(s._wild_stage(snap, key, day + 15) == "tree" and s._wild_species(snap, key) == "oak", "15 天后长成橡树")
	check(str(s.view().get("wild", {}).get(key, {}).get("species", "")) == "oak", "视图里写着种下的树种（界面换图用）")
	reject(s, "wild_plant", {"tree_key": key, "item_id": acorn}, "冒芽的地方再种")
	check(s.save_game(temp_root + "/wild_species.json").ok, "存档")
	var back = Session.new()
	back.configure_map("clear_farm")
	check(back.load_game(temp_root + "/wild_species.json").ok, "读档（种下的树过得了存档核对）")
	check(back._wild_species(back._snapshot(), key) == "oak", "读档后还是橡树")
	# 2026-11-16 用户定：刚冒出来的小苗斧头、镰刀都能除掉；镐子、锄头不行
	reject(s, "wild_chop", {"tree_key": key, "tool_id": "pickaxe"}, "镐子弄不动小苗")
	reject(s, "wild_chop", {"tree_key": key, "tool_id": "hoe"}, "锄头弄不动小苗")
	var cut: Dictionary = run(s, "wild_chop", {"tree_key": key, "tool_id": "tool_05_1"})
	check(s._wild_stage(s._snapshot(), key, day) == "empty", "镰刀割掉刚冒出来的小苗：%s" % str(cut.get("result", {}).get("wild", {})))
