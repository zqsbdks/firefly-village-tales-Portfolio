extends "res://tests/clear_farm/test_clear_farm_insect_roster.gd"
## 虫子养成（用户 2026-11-09 确认，见 docs/gameplay/虫子繁殖与融合.md、虫子喂养锻炼与远古虫.md）：
## 去掉幼虫和蜕变、体长、繁殖遗传、融合、升级学招、按食性喂养、琥珀碎块与远古虫。
const RearingSession = preload("res://runtime/game_session.gd")
## 虫子存档第 3 版的最后一版：main ae312d04（新物品总表、虫 98 种）。
const OLD_INSECTS_FINGERPRINT = "1f171feb573155e29d2dd9cffabae0c2f9165489708856956d4dc412b6d6d36c"

## 旧档（虫子存档第 3 版，新虫表已没有幼虫）：读档时每只虫补上体长、写明招表，旧档照样能读。
func test_old_save() -> void:
	var s = _roster_session("old_save"); var target = ""
	for point in s.view().capture_points:
		if not point.available: continue
		goto(s, point.area, Map.capture_spot(point.id))
		target = str(run(s, "capture", {"point_id": point.id}).result.get("insect_id", ""))
		if target != "": break
	check(target != "", "caught an insect for the old save")
	if target == "": return
	var caught = s._snapshot().insects.bugs[target].duplicate(true)
	var path = temp_root + "/old_save.json"
	check(s.save_game(path).ok, "save with the insect")
	var doc = JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload = JSON.parse_string(doc.payload)
	var game = payload.state.domains[s.NS]
	game.insects.version = 3
	game.insects.bugs[target].erase("length"); game.insects.bugs[target].skills = []
	doc.payload = JSON.stringify(payload); doc.checksum = doc.payload.sha256_text(); doc.config_hash = OLD_INSECTS_FINGERPRINT
	var file = FileAccess.open(path, FileAccess.WRITE); file.store_string(JSON.stringify(doc)); file.close()
	var loaded = RearingSession.new(); loaded.configure_map("clear_farm")
	var opened = loaded.load_game(path)
	check(opened.get("ok", false), "an old save still loads: " + str(opened.get("error", "")))
	if not opened.get("ok", false): return
	var now = loaded._snapshot().insects.bugs[target]
	check(int(loaded._snapshot().insects.version) == RosterInsects.VERSION and now.adult and str(now.species) == str(caught.species), "the old insect stays the same adult")
	check(int(now.get("length", 0)) == int(caught.length), "the old insect gets the same length its catch rolls")
	check(now.skills == RosterLife.skills_for(str(now.species), int(now.level)), "the old insect's skills are written out by level")
	check(not loaded.command("metamorphose", {"insect_id": target, "expected_species": str(now.species)}).get("ok", false), "no metamorphosis command")

## 体长（用户 2026-11-09）：每只虫在本种现实范围里取，野外多半中等个头；图鉴记最大纪录。
func test_length() -> void:
	var counts = [0, 0, 0]
	var ladybird = RosterLife.Catalog.species_id("瓢虫"); var span = RosterLife.length_range(ladybird)
	check(span == [50, 86], "seven-spot ladybird 5-8.6 mm")
	for n in 600:
		var b = RosterLife.generated("length_test", ladybird, "capture|%d|meadow_0|0" % n)
		var place = RosterLife.length_place(b)
		check(int(b.length) >= span[0] and int(b.length) <= span[1], "inside the real range")
		counts[0 if place < 0.25 else 2 if place > 0.75 else 1] += 1
	check(counts[1] > counts[0] * 3 and counts[1] > counts[2] * 3, "wild insects are mostly middle-sized")
	var beetle = RosterLife.generated("length_test", RosterLife.Catalog.species_id("独角仙"), "x")
	check(int(beetle.length) >= 300 and int(beetle.length) <= 550, "rhinoceros beetle 30-55 mm without the horn")
	var s = _roster_session("length")
	var caught = {}
	for point in s.view().capture_points:
		if not point.available: continue
		goto(s, point.area, Map.capture_spot(point.id))
		var got = run(s, "capture", {"point_id": point.id})
		var uid = str(got.result.get("insect_id", ""))
		if uid == "": continue
		var b = s._snapshot().insects.bugs[uid]
		caught[str(b.species)] = maxi(int(caught.get(str(b.species), 0)), int(b.length))
	check(not caught.is_empty(), "caught something to measure")
	var book = {}
	for row in s.view().progression.catalog: book[str(row.id)] = row
	for species in caught: check(book.has(species) and int(book[species].best_size) == int(caught[species]), "the codex keeps the longest one")

## 升级学招（用户 2026-11-09）：得到时按等级写好招表；升级后两个选项里学一个，招式格满了选忘掉哪招。
func test_learning() -> void:
	var s = _roster_session("learning"); var uid = ""
	for point in s.view().capture_points:
		if not point.available: continue
		goto(s, point.area, Map.capture_spot(point.id))
		uid = str(run(s, "capture", {"point_id": point.id}).result.get("insect_id", ""))
		if uid != "": break
	check(uid != "", "caught an insect to teach")
	if uid == "": return
	var bug = s._snapshot().insects.bugs[uid]
	check(bug.skills == RosterLife.skills_for(str(bug.species), 1) and not bug.skills.is_empty(), "a new insect knows its first table skill")
	reject(s, "insect_learn", {"insect_id": uid, "skill": "", "forget": ""}, "nothing to learn yet")
	var file = temp_root + "/learn.json"
	check(s.save_game(file).ok, "save before levelling")
	var doc = JSON.parse_string(FileAccess.get_file_as_string(file)); var root = JSON.parse_string(doc.payload)
	var raw = root.state.domains.game.insects.bugs[uid]
	raw["xp"] = RosterInsects.xp_for_level(3); raw.level = 3; raw["learn"] = 2
	doc.payload = JSON.stringify(root); doc.checksum = doc.payload.sha256_text()
	var out = FileAccess.open(file, FileAccess.WRITE); out.store_string(JSON.stringify(doc)); out.close()
	s = RearingSession.new(); s.configure_map("clear_farm")
	check(s.load_game(file).ok, "levelled insect loads")
	var row = s.view().insects.filter(func(x): return str(x.id) == uid)[0]
	var options: Array = row.learn_options
	check(options.size() >= 1 and options.size() <= 2 and options.all(func(o): return o in RosterLife.learnable(row) and not o in row.skill_names), "two new skills from its own table")
	if options.is_empty(): return
	reject(s, "insect_learn", {"insect_id": uid, "skill": "不存在的招", "forget": ""}, "only an offered skill")
	var learned = run(s, "insect_learn", {"insect_id": uid, "skill": str(options[0]), "forget": ""})
	check(str(options[0]) in s._snapshot().insects.bugs[uid].skills and int(s._snapshot().insects.bugs[uid].learn) == 1, "learned one, one chance left")
	run(s, "insect_learn", {"insect_id": uid, "skill": "", "forget": ""})
	check(not s._snapshot().insects.bugs[uid].has("learn"), "skipping uses the last chance")
	check(s.save_game(file).ok, "save after learning")
	var again = RearingSession.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok, "learned skills re-validate on load")
	var forged = JSON.parse_string(s.ledger.to_json()).state.domains.game
	forged.insects.bugs[uid].skills.append("毒针" if not "毒针" in RosterLife.learnable(forged.insects.bugs[uid]) else "不存在的招")
	check(not RosterLife.valid_state(forged.insect_ecology, forged.insects, forged.capture, s._save_id, int(s.view().day)), "a skill the species cannot learn is rejected")

## 按食性喂（用户 2026-11-09）：合食性的全额加点、加好感；不合的减半、不加好感；属性果冻谁都能吃；喂前就看得到。
func test_diet() -> void:
	var C = load("res://runtime/game_config.gd")
	var lady = RosterLife.generated("diet", RosterLife.Catalog.species_id("瓢虫"), "x")
	var beetle = RosterLife.generated("diet", RosterLife.Catalog.species_id("独角仙"), "x")
	check(RosterLife.diet_of(lady) == "吃肉" and RosterLife.diet_of(beetle) == "吃果子和树汁", "diets follow real habits")
	var fish = C.feed_profile("fish", 3); var apple = C.feed_profile("apple", 3)
	var meat = RosterLife.feed_preview(lady, fish); var fruit = RosterLife.feed_preview(lady, apple)
	check(meat.likes and meat.points == fish.points and meat.affection == fish.affection, "the right food gives full points and affection")
	check(not fruit.likes and fruit.affection == 0 and fruit.points.keys().all(func(a): return int(fruit.points[a]) == maxi(1, int(apple.points[a]) / 2)), "the wrong food gives half, no affection")
	check(RosterLife.feed_preview(beetle, apple).likes and not RosterLife.feed_preview(beetle, fish).likes, "a rhinoceros beetle wants fruit")
	var jelly = C.feed_profile("power_jelly", 0)
	check(jelly["class"] == "果冻" and jelly.points == {"攻击": C.JELLY_POINTS} and RosterLife.feed_preview(lady, jelly).likes and RosterLife.feed_preview(beetle, jelly).likes, "stat jellies train one attribute, every diet eats them")
	var jellies = C.STAT_JELLIES.values() + C.ATTR_JELLIES.values()
	check(jellies.size() == 6 and RosterInsects.ATTRS.all(func(a): return a in jellies), "six jellies, one per attribute")
	check(C.feed_class("flower_01_1") == "花蜜" and C.feed_class(C.item_id_by_name("蜂蜜")) == "花蜜" and C.feed_class("life_jelly") == "果冻", "flowers and honey are nectar; honey water is a jelly")
	var s = _roster_session("diet"); var uid = ""
	for point in s.view().capture_points:
		if not point.available: continue
		goto(s, point.area, Map.capture_spot(point.id))
		uid = str(run(s, "capture", {"point_id": point.id}).result.get("insect_id", ""))
		if uid != "": break
	if uid == "": return
	ingredients(s, {"turnip": 1, "power_jelly": 1}, 0)
	var row = s.view().insects.filter(func(x): return str(x.id) == uid)[0]
	var turnip = s.view().insect_foods.filter(func(f): return str(f.item_id) == "turnip")[0]
	var expect = RosterLife.feed_preview(row, turnip)
	var before = int(row.affection)
	var fed = run(s, "feed", {"insect_id": uid, "item_id": "turnip", "quality": 0})
	var after = s.view().insects.filter(func(x): return str(x.id) == uid)[0]
	check(fed.result.food.likes == expect.likes and JSON.stringify(fed.result.food.gained) == JSON.stringify(expect.points), "the feed gives exactly the preview")
	check((int(after.affection) > before) == expect.likes, "affection only for food it likes")
	home(s); run(s, "sleep")
	var jellied = run(s, "feed", {"insect_id": uid, "item_id": "power_jelly", "quality": 0})
	check(jellied.result.food.likes and int(jellied.result.food.gained.get("攻击", 0)) == C.JELLY_POINTS, "a jelly works on any insect")

## 凑齐的一套也可以不复苏，做成标本（用户 2026-11-09；先给一个虫子标本框，暂定）。
func test_specimen() -> void:
	var s = _roster_session("specimen")
	var shrimp = RosterLife.ancient_id("奇虾"); var set = RosterLife.amber_set(shrimp)
	check(set.size() == 4 and RosterLife.amber_piece(set[0]).fossil and RosterLife.amber_piece(set[0]).name.ends_with("（化石块）"), "a big ancient leaves fossil pieces")
	var file = temp_root + "/specimen.json"
	check(s.save_game(file).ok, "save before the pieces")
	var doc = JSON.parse_string(FileAccess.get_file_as_string(file)); var root = JSON.parse_string(doc.payload)
	var pieces = {}
	for key in set: pieces[key] = 1
	root.state.domains.game["amber_pieces"] = pieces
	doc.payload = JSON.stringify(root); doc.checksum = doc.payload.sha256_text()
	var out = FileAccess.open(file, FileAccess.WRITE); out.store_string(JSON.stringify(doc)); out.close()
	s = RearingSession.new(); s.configure_map("clear_farm")
	check(s.load_game(file).ok, "a full set of fossil pieces loads")
	var frames = s._quantity("decor_bug_frame")
	run(s, "amber_specimen", {"species": shrimp})
	check(s._quantity("decor_bug_frame") == frames + 1 and int(s._snapshot().specimens[shrimp]) == 1 and not s._snapshot().has("amber_pieces"), "the set becomes a specimen frame")
	reject(s, "amber_specimen", {"species": shrimp}, "the set is used up")
	check(s.save_game(file).ok and RearingSession.new() != null, "save after the specimen")
	var again = RearingSession.new(); again.configure_map("clear_farm")
	check(again.load_game(file).ok, "specimens re-validate on load")

func _initialize() -> void:
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_old_save(); test_length(); test_learning(); test_diet(); test_specimen()
	print("Clear farm insect rearing: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
