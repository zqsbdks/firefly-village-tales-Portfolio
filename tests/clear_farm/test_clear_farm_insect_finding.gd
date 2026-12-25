extends "res://tests/clear_farm/test_clear_farm_insect_roster.gd"
## 虫子获取途径第 8 步（用户 2026-11-09 确认，见 docs/gameplay/虫子获取途径.md）：
## 岸边浅水、朽木、树洞三种新找法；落叶堆、朽木、树洞进近景，挪太快虫会被惊跑。

## 今天哪一处真能翻出虫（按存档、天气算，和会话一样）。
func _hiding(s, kind: String, spots: Array) -> Array:
	var d = s._domains(s._snapshot()); var day = int(s.view().day)
	var method = {"shallow": "shallow", "log": "log", "hollow": s._search_method("hollow_peek", d)}[kind]
	return spots.filter(func(sp): return str(sp.kind) == kind and s._found_species(method, str(sp.area), day, str(sp.id), d) != "")

func test_spots() -> void:
	var s = new_session()
	var spots: Array = s.view().search_spots
	var count = {}
	for sp in spots: count[sp.kind] = int(count.get(sp.kind, 0)) + 1
	check(int(count.get("shallow", 0)) > 0 and int(count.get("log", 0)) > 0 and int(count.get("hollow", 0)) > 0, "today's shallows, logs and hollow trees are on the map")
	check(int(count.get("hollow", 0)) <= s.HOLLOWS_PER_MAP * s.HOLLOW_AREAS.size() and int(count.get("log", 0)) <= s.LOGS_PER_MAP * s.WOOD_AREAS.size(), "a few per map")
	check(spots.all(func(sp): return World.walkable(str(sp.area), Vector2(float(sp.x), float(sp.y)))), "every spot can be stood at")
	check(spots.filter(func(sp): return sp.kind == "shallow").all(func(sp): return str(sp.area) in RosterLife.method_areas("shallow")), "shallows only on maps with water insects")

	# 浅滩：走到水边摸，2 点体力，每处每天一次。
	var shallow = spots.filter(func(sp): return sp.kind == "shallow")[0]
	reject(s, "shallow_search", {"spot_id": str(shallow.id)}, "the shallow must be reached")
	goto(s, str(shallow.area), Vector2(float(shallow.x), float(shallow.y)))
	var stamina = int(s.view().stamina); var hidden = not _hiding(s, "shallow", [shallow]).is_empty()
	var felt = run(s, "shallow_search", {"spot_id": str(shallow.id)})
	check(int(s.view().stamina) == stamina - 2, "feeling in the shallows costs 2 stamina")
	check(felt.result.has("found_insect") == hidden, "the shallow gives what the save rolls")
	reject(s, "shallow_search", {"spot_id": str(shallow.id)}, "each shallow once a day")

	# 朽木：挪太猛虫跑掉，慢慢挪露出虫再点。
	var logs = _hiding(s, "log", spots)
	check(logs.size() >= 2, "two logs hide an insect today")
	if logs.size() >= 2:
		goto(s, str(logs[0].area), Vector2(float(logs[0].x), float(logs[0].y)))
		var rough = run(s, "log_roll", {"log_id": str(logs[0].id), "careful": false})
		var box = s._snapshot().insects.bugs.size()
		check(rough.result.has("scared") and not rough.result.has("revealed") and s._snapshot().insects.bugs.size() == box, "rolling the log too fast scares the insect away")
		goto(s, str(logs[1].area), Vector2(float(logs[1].x), float(logs[1].y)))
		var slow = run(s, "log_roll", {"log_id": str(logs[1].id), "careful": true})
		check(slow.result.has("revealed"), "a careful roll reveals the insect")
		var caught = run(s, "investigate_catch", {})
		var uid = str(caught.result.get("insect_id", ""))
		check(uid != "" and str(s._snapshot().insect_ecology.origins[uid].method) == "log", "the insect from the log joins the box")

	# 树洞：老树往里看，每天一次；老树不能砍。
	var hollow = spots.filter(func(sp): return sp.kind == "hollow")[0]
	goto(s, str(hollow.area), Vector2(float(hollow.x), float(hollow.y)))
	run(s, "hollow_peek", {"tree_key": str(hollow.id), "careful": true})
	reject(s, "hollow_peek", {"tree_key": str(hollow.id)}, "each hollow once a day")
	check(s.command("wild_chop", {"tree_key": str(hollow.id)}).get("error", "") == "old_tree_protected", "a hollow tree cannot be felled")

	# 存档：翻过的记着，伪造的不认。
	var file = temp_root + "/finding.json"
	check(s.save_game(file).ok, "save after searching")
	var again = Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok, "searches re-validate on load")
	check(not again.view().search_spots.filter(func(sp): return sp.id == shallow.id)[0].available, "the searched shallow stays searched")
	var doc = JSON.parse_string(FileAccess.get_file_as_string(file)); var root = JSON.parse_string(doc.payload)
	root.state.domains.game["log_rolls"] = {"day": int(s.view().day), "used": ["nowhere|log|99999"]}
	doc.payload = JSON.stringify(root); doc.checksum = doc.payload.sha256_text()
	var out = FileAccess.open(file, FileAccess.WRITE); out.store_string(JSON.stringify(doc)); out.close()
	var forged = Session.new(); forged.configure_map("clear_farm")
	check(not forged.load_game(file).ok, "a made-up log is rejected")

## 朽木、落叶堆别刷在树冠底下（2026-11-11 虫子检查：蝉时雨森林 (126, 342) 那根整个压在南边树的树冠下，地图上看不见，
## 截图 reports/insect_audit_20261111/shots/12_朽木被树冠盖住_cicada_forest.jpg）。
func test_spots_clear_of_canopy() -> void:
	var s = new_session()
	check(s._under_canopy("cicada_forest", Vector2(126, 342)), "the reported log spot counts as under a canopy")
	var logs = s.view().search_spots.filter(func(sp): return sp.kind == "log")
	check(not logs.is_empty() and logs.all(func(sp): return not s._under_canopy(str(sp.area), Vector2(float(sp.x), float(sp.y)))), "today's logs lie in the open")
	var piles = s.view().leaf_piles
	check(not piles.is_empty() and piles.all(func(p): return not s._under_canopy(str(p.area), Vector2(float(p.x), float(p.y)))), "today's leaf piles lie in the open")
	for area in s.WOOD_AREAS:
		if World.trees(area).size() > 20: check(s._open_tree_spots(area, Vector2(-26, 14)).size() >= 10, "%s still has plenty of open log spots" % area)

## 落叶堆也进近景：翻开露出虫再点；挪太猛照样跑。
func test_leaves_closeup() -> void:
	var s = new_session(); var day = int(s.view().day); var d = s._domains(s._snapshot())
	var piles = s.view().leaf_piles.filter(func(p): return s._found_species("leaves", str(p.area), day, str(p.id), d) != "")
	check(not piles.is_empty(), "a leaf pile hides an insect today")
	if piles.is_empty(): return
	var place = s._leaf_pile(str(piles[0].id))
	goto(s, place.area, place.position)
	var done = run(s, "leaves_search", {"pile_id": str(piles[0].id), "careful": true})
	check(done.result.has("revealed") and not done.result.has("found_insect"), "the leaves reveal the insect in close-up")
	var caught = run(s, "investigate_catch", {})
	check(caught.result.has("found_insect"), "clicking it catches it")

## 走近要轻（用户 2026-11-09）：跑着靠近停着、地上爬的虫就跑了；飞的照旧。
func test_sneaking() -> void:
	var s = null; var ground = {}; var flyer = {}
	for attempt in 6:
		s = _roster_session("sneak_%d" % attempt); ground = {}; flyer = {}
		for p in s.view().capture_points:
			if not p.available or str(p.species) == "": continue
			if RosterLife.flies(str(p.species)): flyer = p
			elif ground.is_empty(): ground = p
		if not ground.is_empty() and not flyer.is_empty(): break
	check(not ground.is_empty() and not flyer.is_empty(), "today has a crawling and a flying insect on the map")
	if ground.is_empty() or flyer.is_empty(): return
	var at = Vector2(float(ground.position[0]), float(ground.position[1]))
	goto(s, str(ground.area), at + Vector2(s.SCARE_RADIUS + 30.0, 0))
	reject(s, "capture_scare", {"point_id": str(ground.id)}, "too far away to scare")
	goto(s, str(ground.area), at + Vector2(s.SCARE_RADIUS - 10.0, 0))
	var scared = run(s, "capture_scare", {"point_id": str(ground.id)})
	check(str(scared.result.fled.species) == str(ground.species), "running up scares the crawling insect")
	var now = s.view().capture_points.filter(func(p): return p.id == ground.id)[0]
	check(not now.available and str(now.species) == "", "the scared insect is gone for the day")
	goto(s, str(ground.area), at)
	reject(s, "capture", {"point_id": str(ground.id)}, "nothing left to net there")
	var fat = Vector2(float(flyer.position[0]), float(flyer.position[1]))
	goto(s, str(flyer.area), fat)
	reject(s, "capture_scare", {"point_id": str(flyer.id)}, "a flying insect is not scared off")
	var file = temp_root + "/sneak.json"
	check(s.save_game(file).ok, "save after scaring")
	var again = Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok and not again.view().capture_points.filter(func(p): return p.id == ground.id)[0].available, "the scared point stays empty after loading")
	var doc = JSON.parse_string(FileAccess.get_file_as_string(file)); var root = JSON.parse_string(doc.payload)
	root.state.domains.game.fled_points.used.append("no_such_point")
	doc.payload = JSON.stringify(root); doc.checksum = doc.payload.sha256_text()
	var out = FileAccess.open(file, FileAccess.WRITE); out.store_string(JSON.stringify(doc)); out.close()
	var forged = Session.new(); forged.configure_map("clear_farm")
	check(not forged.load_game(file).ok, "a made-up scared point is rejected")

## 听声找虫（用户 2026-11-09）：夜里鸣虫藏在草丛里只听得到叫声，拨开那丛草才抓得到；夜里拨草只出鸣虫。
func test_listening() -> void:
	var found = []
	for n in 400:
		var got = RosterLife.found_species("save:listen", "bush_night", "farm", 60, "bush|farm|%d" % n)
		if got != "": found.append(str(RosterLife.metadata(got).name))
	check(not found.is_empty() and found.all(func(name): return name in RosterLife.SINGERS), "autumn night grass hides only singing insects")
	var s = new_session()
	while int(s.view().day) < 29:
		home(s); run(s, "sleep")
	check(not s.view().bushes.any(func(b): return b.singing), "nothing sings in the daytime")
	# 2026-11-15 虫按图鉴时段出：蝈蝈白天叫（6～18 点），夜里藏着的是它就不出声；旧世界只有三丛草，夏天找个有叫声的晚上。
	var singing = []
	for night in 6:
		while int(s.view().minute) < RosterLife.NIGHT_MINUTE:
			check(s.advance_time(10.0, false).ok, "advance to the night")
		singing = s.view().bushes.filter(func(b): return b.singing)
		if not singing.is_empty(): break
		home(s); run(s, "sleep")
	check(not singing.is_empty(), "a summer night has a singing grass clump")
	if singing.is_empty(): return
	goto(s, str(singing[0].area), Vector2(float(singing[0].x), float(singing[0].y)))
	var parted = run(s, "bush_search", {"bush_id": str(singing[0].id), "careful": true})
	check(parted.result.has("revealed") and str(RosterLife.metadata(str(parted.result.revealed.species)).name) in RosterLife.SINGERS, "the singing clump hides a singer")
	# 每种鸣虫一种叫声（2026-11-10）：草丛放的就是藏着的那种虫的叫声，声音都在音效清单里、是循环的。
	check(parted.result.has("revealed") and str(singing[0].get("song", "")) == RosterLife.song_of(str(parted.result.revealed.species)), "the clump plays its own singer's song")
	check(not singing.any(func(b): return str(b.get("song", "")) == ""), "every singing clump has a song")
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/audio_manifest.json"))
	var songs = {}
	for name in RosterLife.SINGERS:
		var song = str(RosterLife.SONGS.get(name, ""))
		songs[song] = true
		check(song != "" and manifest.ambient.has(song) and bool(manifest.ambient[song].loop) and ResourceLoader.exists(str(manifest.ambient[song].path)), "%s has its own looping song" % name)
	check(songs.size() == RosterLife.SINGERS.size(), "no two singers share a song")
	var caught = run(s, "investigate_catch", {})
	var uid = str(caught.result.get("insect_id", ""))
	check(uid != "" and str(s._snapshot().insect_ecology.origins[uid].method) == "bush_night", "the singer is caught at night")
	var file = temp_root + "/listen.json"
	check(s.save_game(file).ok, "save after the night catch")
	var again = Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok, "the night catch re-validates")

## 诱捕照现实来（用户 2026-11-09）：发酵水果诱饵夜里去看；陷阱杯埋地放饵，第二天收地上爬的虫。
func test_traps() -> void:
	var s = new_session()
	var C = load("res://runtime/game_config.gd")
	var cup = s._trap_cup(); var bait = C.item_id_by_name("蚕蛹饵")
	check(cup != "" and bait != "" and s._lure_bait() == C.item_id_by_name("熟香蕉饵"), "the cup, the bait and the fruit lure are in the item table")
	# 诱饵：抹上当天 19 点后就能看（白天不行）。
	var trees = s._lightning_trees(s._snapshot(), {"burnt": {}, "removed": {}}).filter(func(k): return k.begins_with("cicada_forest|"))
	var tree = ""; var stand = Vector2.ZERO
	for key in trees:
		for offset in [Vector2(0, 20), Vector2(20, 0), Vector2(-20, 0), Vector2(0, -20)]:
			if tree == "" and World.walkable("cicada_forest", s.tree_place(key).position + offset): tree = key; stand = s.tree_place(key).position + offset
	check(tree != "", "a forest tree to bait")
	ingredients(s, {s._lure_bait(): 1, cup: 2, bait: 2}, 0)
	goto(s, "cicada_forest", stand)
	run(s, "honey_apply", {"tree_key": tree})
	reject(s, "honey_collect", {"tree_key": tree}, "not before night")
	while int(s.view().minute) < RosterLife.NIGHT_MINUTE:
		check(s.advance_time(10.0, false).ok, "advance to the night")
	goto(s, "cicada_forest", stand)
	check(s.view().honey_trees[0].ready, "the bait is ready the same night")
	run(s, "honey_collect", {"tree_key": tree})
	# 陷阱杯：户外地上埋，第二天收，碗拿回来。
	goto(s, "cicada_forest", stand + Vector2(0, 32) if World.walkable("cicada_forest", stand + Vector2(0, 32)) else stand)
	var placed = run(s, "trap_place", {})
	var trap_id = str(placed.result.get("trap_id", ""))
	check(trap_id != "" and s._quantity(cup) == 1 and s._quantity(bait) == 1 and s.view().traps.size() == 1, "a cup and a bait go into the ground")
	reject(s, "trap_collect", {"trap_id": trap_id}, "the trap needs a night")
	home(s); run(s, "sleep")
	var trap = s.view().traps[0]
	goto(s, str(trap.area), Vector2(float(trap.x), float(trap.y)))
	var got = run(s, "trap_collect", {"trap_id": trap_id})
	check(s._quantity(cup) == 2 and s.view().traps.is_empty(), "the cup comes back")
	if got.result.has("found_insect"):
		var meta = RosterLife.metadata(str(got.result.found_insect.species))
		check(meta.capture_methods.any(func(m): return m in RosterLife.TRAP_METHODS), "a trap catches a ground crawler")
	var file = temp_root + "/trap.json"
	check(s.save_game(file).ok, "save after the trap")
	var again = Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok, "trap catches re-validate")
	check(not s._valid_traps({"trap_1": {"area": "room_grocery", "x": 1, "y": 1, "day": 1}}, 5), "no trap indoors")

## 稀有虫靠条件（用户 2026-11-09）：4、5 星的野外虫要满足条件才出现；图鉴写条件，村民聊天透露。
func test_rare() -> void:
	var wild_rare = RosterLife.species().keys().filter(func(id): return int(RosterLife.metadata(id).stars) >= 4 and not RosterLife.metadata(id).habitat_alternatives.is_empty())
	check(not wild_rare.is_empty() and wild_rare.all(func(id): return RosterLife.rare_condition(id) != ""), "every wild 4-5 star insect has a condition")
	check(RosterLife.full_moon(15) and RosterLife.full_moon(43) and not RosterLife.full_moon(10), "full moon is days 14-16 of each season")
	var s = new_session()
	var id = func(name): return RosterLife.Catalog.species_id(name)
	check(not s._rare_ok(id.call("鹿角锹甲"), "hollow", "x", 1, 600, "sun") and s._rare_ok(id.call("鹿角锹甲"), "hollow", "x", 1, 1200, "sun"), "a night insect only at night")
	check(not s._rare_ok(id.call("鲎"), "lamp", "x", 10, 1200, "sun") and s._rare_ok(id.call("鲎"), "lamp", "x", 15, 1200, "sun"), "a full-moon insect only around the full moon")
	check(not s._rare_ok(id.call("胡蜂"), "net", "x", 1, 600, "sun") and s._rare_ok(id.call("胡蜂"), "honey", "x", 1, 600, "sun"), "a bait insect only on the bait")
	var oldest = s._oldest_trees()
	check(not oldest.is_empty() and s._rare_ok(id.call("叶䗛"), "tree", oldest[0], 1, 600, "sun") and not s._rare_ok(id.call("叶䗛"), "tree", "nowhere|1", 1, 600, "sun"), "an old-tree insect only on the oldest tree")
	check(s._rare_ok(id.call("瓢虫"), "net", "x", 1, 600, "rain"), "common insects need nothing")
	var hint = ""
	for day in range(1, 30):
		for npc in ["npc.a", "npc.b", "npc.c"]:
			if hint == "": hint = s._insect_hint(npc, day, s._domains(s._snapshot()))
	check(hint.begins_with(preload("res://runtime/localization.gd").t("insect.hint").get_slice("{", 0)) and RosterLife.RARE_CONDITIONS.keys().any(func(n): return n in hint), "villagers sometimes tell where a rare insect shows up")

## 找虫提示一天只在第一次说话时提（2026-11-23 主管验收：同一天再聊不再先报找虫提示，照星露谷）。
func test_hint_once_a_day() -> void:
	var s = new_session()
	while int(s.view().minute) < 600: s.advance_time(10.0, false)
	var talked := false
	for c in s.live_characters():
		if not str(c.id).begins_with("npc.") or s._insect_hint(str(c.id), int(s.view().day), s._domains(s._snapshot())) == "": continue
		goto(s, str(c.area), Vector2(c.position[0], c.position[1]))
		var first = s.command("talk", {"npc_id": c.id})
		if not first.get("ok", false): continue
		var second = run(s, "talk", {"npc_id": c.id})
		check(str(first.result.get("insect_hint", "")) != "", "当天第一次说话带找虫提示：" + str(c.id))
		check(not second.result.has("insect_hint"), "同一天再说话不再带找虫提示：" + str(c.id))
		talked = true
		break
	check(talked, "开局第一天能找到一位有找虫提示的村民")


## 和村民换虫（用户 2026-11-09）：会斗虫的村民每周偶尔想换虫，拿他的 3 星虫换你的常见虫，同级；每人每周一次。
func test_trade() -> void:
	var Cfg = load("res://runtime/game_config.gd")
	for attempt in 24:
		# 2026-11-15 虫按图鉴时段出，早上能捉的虫少了：每局把今天能捉的点都捉一遍，再看有没有村民要其中一只。
		var s = _roster_session("trade_%d" % attempt); var caught = []
		for point in s.view().capture_points:
			if not point.available: continue
			goto(s, point.area, Map.capture_spot(point.id))
			var got_id = str(s.command("capture", {"point_id": point.id}).get("result", {}).get("insect_id", ""))
			if got_id != "": caught.append(got_id)
		var uid = ""; var species = ""; var npc = ""
		for one in caught:
			for id in Cfg.VILLAGER_DUELS:
				if npc == "" and RosterLife.trade_offer(s._save_id, id, 0, true).get("want", "") == str(s._snapshot().insects.bugs[one].species):
					for c in s.view().characters:
						if c.id == id and c.available: npc = id; uid = one; species = str(s._snapshot().insects.bugs[one].species)
		if npc == "": continue
		var offer = RosterLife.trade_offer(s._save_id, npc, 0, true)
		check(int(RosterLife.metadata(offer.give).stars) == 3 and int(RosterLife.metadata(offer.want).stars) <= 2, "a three-star insect for a common one")
		for c in s.view().characters:
			if c.id == npc: goto(s, str(c.area), Vector2(c.position[0], c.position[1]))
		var talk = run(s, "talk", {"npc_id": npc})
		check(str(talk.result.get("trade_offer", {}).get("want", "")) == species, "the villager asks for the trade while chatting")
		var level = int(s._snapshot().insects.bugs[uid].level)
		var done = run(s, "insect_trade", {"npc_id": npc, "insect_id": uid})
		var got = str(done.result.get("insect_id", ""))
		check(not s._snapshot().insects.bugs.has(uid) and got != "" and str(s._snapshot().insects.bugs[got].species) == str(offer.give) and int(s._snapshot().insects.bugs[got].level) == level, "the insect is swapped for his, at the same level")
		check(str(s._snapshot().insect_ecology.origins[got].kind) == "traded", "the new insect remembers the trade")
		reject(s, "insect_trade", {"npc_id": npc, "insect_id": got}, "once a week per villager")
		var file = temp_root + "/trade.json"
		check(s.save_game(file).ok, "save after the trade")
		var again = Session.new(); again.configure_map("clear_farm")
		check(again.load_game(file).ok, "the traded insect re-validates")
		var doc = JSON.parse_string(FileAccess.get_file_as_string(file)); var root = JSON.parse_string(doc.payload)
		root.state.domains.game.insect_ecology.origins[got].week = 1
		doc.payload = JSON.stringify(root); doc.checksum = doc.payload.sha256_text()
		var out = FileAccess.open(file, FileAccess.WRITE); out.store_string(JSON.stringify(doc)); out.close()
		var forged = Session.new(); forged.configure_map("clear_farm")
		check(not forged.load_game(file).ok, "a trade from another week is rejected")
		return
	check(false, "a villager wants a caught insect within the tries")

func _initialize() -> void:
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_spots(); test_leaves_closeup(); test_sneaking(); test_listening(); test_traps(); test_rare(); test_hint_once_a_day(); test_trade()
	print("Clear farm insect finding: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
