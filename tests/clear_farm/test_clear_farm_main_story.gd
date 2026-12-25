extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 主线（2026-11-07，runtime/main_story.gd，设计见 docs/gameplay/主线设计.md）：11 处废墟前的木牌、修好给线索和奶奶的笔记、
## 修完后读档、联合祭典（修完第二天）、石刻旧记、风物志节令篇和地下篇、《风物志的最后一页》、三年生活评价、界面上的开场和木牌。
const TileMaps = preload("res://runtime/tile_maps.gd")
const MainStory = preload("res://runtime/main_story.gd")
const Config = preload("res://runtime/game_config.gd")
const Villagers = preload("res://runtime/villagers.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	test_main_data()
	var s = test_repairs()
	if s != null:
		test_joint(s)
		test_hidden(s)
		test_missed_joint()
	test_ruin_needs()
	test_treasury()
	test_lore()
	test_chronicle_chapters()
	test_evaluation()
	await test_main_ui()
	print("Clear farm main story: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func walkable(area: String, pos: Vector2) -> bool:
	return TileMaps.walkable(area, pos) if TileMaps.has(area) else World.walkable(area, pos, {})


func patch(s, edit: Callable, label: String) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	edit.call(doc.state.domains.game)
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), label)
	s.ledger = candidate


func deep(s, depth: int) -> void:
	patch(s, func(g): g["mine"] = {"deepest": depth, "floor": 0, "visit": 1, "broken": {}, "ladder": false}, "deep mine fixture")


func materials(s) -> void:
	var slots = []
	for pair in [["wood", 700], ["stone", 450], ["fiber", 170], ["quartz", 3], ["amber", 7], ["calcite", 10], ["pyrite", 10], ["moonstone", 3]]:
		var left = int(pair[1])
		while left > 0:
			var n = mini(left, 99)
			slots.append({"id": pair[0], "quantity": n, "quality": 0})
			left -= n
	fixture_resources(s, 20000, slots)


## 修复的额外前置（2026-11-12，MainStory.RUIN_NEEDS）一次办齐：四个考验者打赢、三座祭坛供齐、三处石刻和石灯笼底座看过、三件特殊任务办成。
func needs_done(s) -> void:
	patch(s, func(g):
		var beaten = g.get("trainers_beaten", {})
		for floor in [10, 20, 30, 50]: beaten["trial_%d" % floor] = 1
		g["trainers_beaten"] = beaten
		var altars = g.get("altars", {})
		for i in 3: altars[str(Config.ALTARS[i][0])] = Config.ALTARS[i][2].duplicate()
		g["altars"] = altars
		var ms = g.get("main_story", {})
		for k in ["seen", "lore", "evaluation", "tasks"]:
			if not ms.has(k): ms[k] = {}
		for k in ["stone.gate_stele", "stone.sacred_tree", "stone.spring_legend", MainStory.LAMP_CLUE]: ms.lore[k] = 1
		ms.tasks = {"cages": 1, "yard": MainStory.YARD_WINS, "lamp_matsubara": 1, "lamp_tadokoro": 1, "lamp_katayama": 1}
		g["main_story"] = ms, "ruin needs fixture")


## 命令被拒（账本不动），返回错误码。
func refused(s, action: String, args: Dictionary, label: String) -> String:
	var before: String = s.ledger.to_json()
	var result: Dictionary = s.command(action, args)
	check(not result.get("ok", false) and s.ledger.to_json() == before, label + " rejected")
	return str(result.get("error", ""))


## 走到一位村民跟前；返回他这会儿能不能搭话。
func meet(s, id: String) -> bool:
	for c in s.view().characters:
		if c.id == id:
			goto(s, str(c.area), Vector2(c.position[0], c.position[1]))
			return bool(c.available)
	return false


## 往存档里放几只指定种类的虫（和斗虫测试同法）。
func give_bugs(s, names: Array) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	var st = doc.state.domains[s.NS]
	var d = s._domains(st)
	for i in names.size():
		var got = s._dojo_prize_bug(st, d, "dojo_1", str(s.InsectLife.Catalog.species_id(str(names[i]))), 3, int(s.view().day), 900 + i, false)
		check(not got.is_empty(), "fixture insect exists: " + str(names[i]))
	st.insects = d.insects.snapshot()
	var patched = s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok", false), "insect fixture loads")
	s.ledger = patched


func at_mayor(s) -> void:
	# 2026-11-22 新稿村长 6:30 才起床：一早找他先等到 10 点（他在村务所）。
	if int(s.view().minute) < 600: until(s, 600)
	var npc = mayor(s)
	goto(s, npc.area, Vector2(npc.position[0], npc.position[1]))


func until(s, minute: int) -> void:
	for i in 300:
		if int(s.view().minute) >= minute: return
		s.advance_time(10.0, false)


func test_main_data() -> void:
	var expect = []
	for i in range(1, 12): expect.append("ruin_%02d" % i)
	check(MainStory.RUINS.keys() == expect, "eleven ruins in the source order")
	for id in MainStory.RUINS:
		check(walkable("misake", MainStory.board_at(id)) and MainStory.board_near("misake", MainStory.board_at(id)) == id, "the board in front of %s stands on open ground" % id)
		var bad = 0
		var cells = 0
		var ground: bool = MainStory.RUINS[id].get("ground", false)
		for r in MainStory.RUINS[id].cells:
			for x in range(int(r[0]), int(r[0]) + int(r[2])):
				for y in range(int(r[1]), int(r[1]) + int(r[3])):
					cells += 1
					if walkable("misake", Vector2((x + 0.5) * 16.0, (y + 0.5) * 16.0)) != ground: bad += 1
		# 盖房子的废墟整块都不能走；参道、庭院、石灯笼列是地面（石灯笼本身挡路，所以只要大部分能走）。
		check(bad == 0 if not ground else bad * 5 <= cells, "the colour block of %s covers the ruin (walking unchanged)" % id)
		check(MainStory.LORE.has(str(MainStory.RUIN_GIFTS[id])), "repairing %s hands a clue" % id)
	for id in MainStory.LORE:
		var row: Dictionary = MainStory.LORE[id]
		if row.has("area"): check(walkable(str(row.area), MainStory.lore_at(id)) and MainStory.lore_near(str(row.area), MainStory.lore_at(id)) == id, "the spot of %s can be stood on" % id)
	var notes = MainStory.LORE.keys().filter(func(k): return str(k).begins_with("note."))
	check(notes.size() == 27, "爷爷的散页 24 页、奶奶的巫女日记 3 篇（2026-11-12 祖父母线）")
	var text = JSON.stringify(MainStory.LORE)
	for id in MainStory.SCENES + MainStory.RUINS.keys().map(func(k): return "repair." + k): text += JSON.stringify(MainStory.scene(id, {"on_time": true, "spouse_id": "npc.kuze_kozumi", "spouse_name": "久世小澄", "bug_cup": true}))
	check(not text.contains("异虫"), "no strange insects anywhere (user 2026-11-07)")
	check(MainStory.date_text(336) == "第 3 年冬 28 日" and MainStory.date_text(337) == "第 4 年春 1 日", "deadline and evaluation dates")
	# 2026-11-11：第 336 天当天修完也算如期，那天修复牌不能说“期限已经过了”。
	check([MainStory.days_left(1), MainStory.days_left(335), MainStory.days_left(336), MainStory.days_left(337)] == [336, 2, 1, 0], "还剩几天含今天，期限最后一天还剩 1 天")
	check(MainStory.joint_day(33, {"summer:6": true}) == 35 and MainStory.joint_day(40, {}) == 41 and MainStory.joint_day(-1, {}) == -1, "the joint festival moves off a festival day")
	# 2026-11-11（暂定）：错过联合祭典那天，之后来御岳演“讲给你听”的版本，不再演“正在办”；期限内的仍有钟声段。
	var missed = JSON.stringify(MainStory.scene("joint", {"missed": true, "on_time": true}))
	check(missed.contains("没能赶来") and missed.contains("如期修复") and not missed.contains("一大早就热闹起来"), "错过祭典那天的补演是讲给你听的版本")
	check(not JSON.stringify(MainStory.scene("joint", {"missed": true, "on_time": false})).contains("如期修复"), "超期修完的补演没有钟声段")
	var none = MainStory.evaluate({})
	check(int(none.total) == 0 and int(none.tier) == 1, "nothing done is the first tier")
	var full = {}
	for row in MainStory.MILESTONES: full[str(row[2])] = maxi(int(full.get(str(row[2]), 0)), int(row[3]))
	var top = MainStory.evaluate(full)
	check(int(top.total) == 21 and int(top.tier) == 4 and top.categories.map(func(c): return int(c.max)) == [6, 4, 3, 3, 3, 2], "21 points in the source's six categories")
	check([1, 2, 2, 3, 3, 4] == [3, 4, 7, 8, 11, 12].map(func(n): return MainStory.tier_of(n)), "four tiers at 0-3, 4-7, 8-11, 12+")
	var page = MainStory.last_page({"days": 400, "harvested": 10, "fish_species": 3, "insect_species": 4, "restored_day": 300, "friends": 2, "spouse_name": "久世小澄", "festivals": 5})
	check(str(page[0]).contains("第 1 年春 1 日") and page.any(func(t): return str(t).contains("久世小澄")) and str(page[-1]).contains("全体村民"), "the last page writes down the player's life")
	for id in MainStory.TIER_REWARDS.values(): check(Config.DECOR.has(id) and Config.DECOR[id].get("reward", false), "keepsake %s is furniture that is not sold" % id)


func test_repairs():
	var s = new_session()
	materials(s)
	deep(s, 50)
	needs_done(s)
	goto(s, "misake", MainStory.board_at("ruin_02"))
	check(str(s.main_due().get("scene_id", "")) == "shrine", "第一次走进御岳演初到惊蛰宫")
	check(run(s, "main_story_finish", {"scene_id": "shrine"}).get("ok", false) and s.main_due().is_empty(), "初到的过场只演一次")
	reject(s, "temple_repair", {"id": "ruin_01"}, "a ruin is repaired at its own board or the altar")
	for id in MainStory.RUINS:
		goto(s, "misake", MainStory.board_at(id))
		var r = run(s, "temple_repair", {"id": id})
		if not r.get("ok", false): return null
		check(str(r.result.repair.scene) == "repair." + id and str(r.result.repair.gift) == str(MainStory.RUIN_GIFTS[id]), "repairing %s hands its clue" % id)
	var st = s.main_story_status()
	check(["note.grandma_1", "note.grandma_2", "note.grandma_3"].all(func(n): return st.read.has(n)), "grandma's notes come with 拜殿, 钟楼 and 后山小祠")
	# 2026-11-12：11 处各一条，加上修复前置要看的三处石刻，加上西回廊壁画下半截、后山小祠碑文两条新线索，共 16 条（石灯笼底座的名字既是地图上能看的，也是修好给的）。
	check(st.read.keys().filter(func(k): return MainStory.BASE_LORE.has(k)).size() == 16 and st.read.has("keepsake.kagura_bell") and int(st.restored_day) == int(s.view().day) and st.on_time, "sixteen clues, restored within the deadline; 修好钟楼守一交来奶奶的神乐铃（祖父母线）")
	check(st.read.has("clue.ruin_05_lower") and st.read.has("clue.ruin_11_stele") and st.needs.is_empty(), "修好西回廊、后山小祠多给一条线索；全修完不再列前置")
	var data = s.main_scene("repair.ruin_04")
	check(str(data.title) == "修好了本殿" and data.lines.size() >= 5, "the 本殿 scene")
	check(s.main_due().is_empty(), "nothing plays on the day of the last repair")
	var file = temp_root + "/main_restored.json"
	check(s.save_game(file).ok, "save after eleven repairs")
	var again = Session.new()
	again.configure_map("clear_farm")
	var loaded = again.load_game(file)
	check(loaded.get("ok", false), "a fully repaired temple loads again (refused before 2026-11-07): " + str(loaded))
	return s


func test_joint(s) -> void:
	home(s)
	run(s, "sleep")
	var day = int(s.view().day)
	var snap = s._snapshot()
	check(s._joint_day(snap) == day, "the joint festival is the next day")
	check(s._repaired_regions(snap, day).size() == 11, "the village sees all eleven repairs the next day (read from the progression core since 2026-11-07)")
	var fest = s.festival_status()
	check(str(fest.get("festival_id", "")) == MainStory.JOINT and str(fest.get("area", "")) == "misake", "the joint festival is held at 御岳")
	check(s.main_due().is_empty(), "the ending scene waits for 御岳")
	until(s, 600)
	var there = s.live_characters().filter(func(c): return str(c.area) == "misake")
	check(there.size() >= 50, "the whole village is at 御岳 (%d)" % there.size())
	check(Villagers.config().shops.keys().all(func(shop): return not s._keeper_here(shop)), "the shops are closed for the festival")
	goto(s, "misake", MainStory.board_at("ruin_01"))
	check(str(s.main_due().get("scene_id", "")) == "joint", "walking into 御岳 plays the joint festival")
	check(JSON.stringify(s.main_scene("joint")).contains("如期修复"), "repairs within the deadline get the bell scene")
	run(s, "main_story_finish", {"scene_id": "joint"})
	check(s.achievements_status().any(func(a): return a.id == "on_time" and int(a.done_day) > 0), "如期修复 achievement")
	reject(s, "main_story_finish", {"scene_id": "joint"}, "the joint festival plays once")
	at_mayor(s)
	var greeting := run(s, "talk", {"npc_id": Villagers.MAYOR})
	if greeting.get("result", {}).get("dialogue_key", "") == "first": greeting = run(s, "talk", {"npc_id": Villagers.MAYOR})
	check(greeting.get("result", {}).get("dialogue_key", "") == "festival" and greeting.result.text == "\n".join(Villagers.festival(MainStory.JOINT).dialogues[Villagers.MAYOR]), "正式会话talk命令把联合祭典台词交给普通聊天窗口")
	home(s)
	run(s, "sleep")
	check(str(s.festival_status().get("festival_id", "")) != MainStory.JOINT, "the joint festival is held only once")


func test_hidden(s) -> void:
	home(s)
	check(s.main_due().is_empty(), "no hidden ending before the chronicle is written")
	var day = int(s.view().day)
	patch(s, func(g): g["chronicle"] = {"footprints": day, "weather": day, "kinship": day, "festivals": day, "underground": day}, "chronicle written fixture")
	check(str(s.main_due().get("scene_id", "")) == "hidden", "with the chronicle written the mayor comes to the farm")
	goto(s, "misake", MainStory.board_at("ruin_01"))
	check(s.main_due().is_empty(), "the mayor looks for you at the farm")
	reject(s, "main_story_finish", {"scene_id": "hidden"}, "the last page is written at the farm")
	home(s)
	var text = JSON.stringify(s.main_scene("hidden"))
	var said = preload("res://runtime/story_text.gd")
	check(text.contains("最后一页") and ["这几年村子热闹起来，惊蛰宫又有人去参拜了。大家都说，多亏了你。", "大家你一言我一语，最后全都举起了手。"].all(func(line): return text.contains(JSON.stringify(said.text(line)).trim_prefix("\"").trim_suffix("\""))), "the mayor and the village agree to write you in")
	run(s, "main_story_finish", {"scene_id": "hidden"})
	var view = s._domains(s._snapshot()).progression_view
	check(view.hidden_ending and view.normal_ending, "both endings recorded in the progression core")
	check(s.main_due().is_empty(), "the hidden ending plays once")
	# 结局前后的日程（2026-11-07）：最后一页那天傍晚全村到商店街广场；修完后宗平工作日下午在樱坂公园下棋；第 337 天上午村长到农场。
	var today = int(s.view().day)
	check(s._village_facts(today).flags.has("last_page") and not s._village_facts(today + 1).flags.has("last_page"), "the last-page evening is that one day")
	check(s._village_facts(MainStory.EVALUATION_DAY).flags.has("evaluation_day") and not s._village_facts(today).flags.has("evaluation_day"), "the evaluation morning is flagged")
	until(s, 14 * 60 + 40)
	if str(s.view().weather) in ["sun", "fog"] and (today - 1) % 7 < 5:
		check(str(mayor(s).area) == "sakurazaka", "after the ending the mayor plays chess in the park on weekday afternoons")
	until(s, 18 * 60 + 20)
	var plaza = s.live_characters().filter(func(c): return str(c.area) == "shop_street")
	check(plaza.size() >= 40, "the village gathers at the plaza on the last-page evening (%d)" % plaza.size())
	var file = temp_root + "/main_hidden.json"
	check(s.save_game(file).ok, "save after the hidden ending")
	var again = Session.new()
	again.configure_map("clear_farm")
	check(again.load_game(file).get("ok", false), "a save after the hidden ending loads and play goes on")


## 2026-11-11（主管定按原件，原件没写的暂定）：修完后错过联合祭典那天，之后来御岳演“讲给你听”的版本；
## 隐藏结局要先看过联合祭典（NPC 集成规范 V4.1 补充：普通结局是修复＋祭典进度，main.joint_festival_seen 是“已观看”）。
func test_missed_joint() -> void:
	var s = Session.new()
	s.configure_map("clear_farm")
	s.autosave_path = temp_root + "/missed_auto.json"
	check(s.load_game(temp_root + "/main_restored.json").get("ok", false), "读修完 11 处那天的存档")
	var joint = s._joint_day(s._snapshot())
	for i in 6:
		if int(s.view().day) > joint and str(s.festival_status().get("festival_id", "")) == "": break
		home(s)
		run(s, "sleep")
	check(int(s.view().day) > joint, "联合祭典那天没去御岳，睡过去了")
	var day = int(s.view().day)
	patch(s, func(g): g["chronicle"] = {"footprints": day, "weather": day, "kinship": day, "festivals": day, "underground": day}, "chronicle written fixture")
	home(s)
	check(s.main_due().is_empty(), "隐藏结局要先看过联合祭典")
	goto(s, "misake", MainStory.board_at("ruin_01"))
	check(str(s.main_due().get("scene_id", "")) == "joint", "错过祭典那天，之后来御岳还会演联合祭典")
	var text = JSON.stringify(s.main_scene("joint"))
	check(text.contains("没能赶来") and not text.contains("一大早就热闹起来"), "错过了演讲给你听的版本，不演正在办")
	check(run(s, "main_story_finish", {"scene_id": "joint"}).get("ok", false), "补看的联合祭典记下")
	home(s)
	check(str(s.main_due().get("scene_id", "")) == "hidden", "看过联合祭典，回农场村长就来写最后一页")


## 修复的额外前置（2026-11-12 主管定，暂定）：古代遗物（打赢考验者）、献祭、历史线索、特殊任务，一条没办齐就不能修；木牌状态逐条说明还差什么。
func test_ruin_needs() -> void:
	var s = new_session()
	materials(s)
	deep(s, 50)
	goto(s, "misake", MainStory.board_at("ruin_02"))
	run(s, "main_story_finish", {"scene_id": "shrine"})
	for id in ["ruin_01", "ruin_02", "ruin_03"]:
		goto(s, "misake", MainStory.board_at(id))
		check(run(s, "temple_repair", {"id": id}).get("ok", false), "前三处不加前置：%s" % id)
	var needs: Dictionary = s.main_story_status().needs
	check(needs.size() == 8 and needs.ruin_04.size() == 2 and not needs.ruin_04[0].done and str(needs.ruin_04[0].text).contains("木雕虫神像") and str(needs.ruin_04[0].hint).contains("第 10 层"), "本殿的前置写清要木雕虫神像、去哪拿")
	check(str(needs.ruin_04[0].hint).contains("只用甲系") and str(needs.ruin_08[0].hint).contains("只用刃系") and str(needs.ruin_11[0].hint).contains("大型"), "古代遗物的提示带着那一层斗虫台的上场条件：%s" % str(needs.ruin_04[0].hint))
	check(MainStory.relic_of(10) == "木雕虫神像" and MainStory.relic_of(20) == "虫纹铜铃" and MainStory.relic_of(30) == "古祭器" and MainStory.relic_of(50) == "碑文拓片" and MainStory.relic_of(40) == "", "四件古代遗物对上四层考验者")
	var relic_names = Config.TRIAL_RELICS.map(func(id): return Config.ItemNames.name_of(str(id)))
	for id in MainStory.RUIN_NEEDS:
		for need in MainStory.RUIN_NEEDS[id]:
			if str(need.kind) == "relic": check(str(need.name) in relic_names and Config.TRAINERS.has("trial_%d" % int(need.trial)), "%s 的古代遗物是试炼之窟的古物、那一层有考验者" % id)
	# 本殿：古代遗物＋草虫之坛。
	goto(s, "misake", MainStory.board_at("ruin_04"))
	check(refused(s, "temple_repair", {"id": "ruin_04"}, "本殿没有木雕虫神像不能修") == "ruin_need_missing", "差前置时报 ruin_need_missing")
	patch(s, func(g): g["trainers_beaten"] = {"trial_10": 1}, "打赢第 10 层考验者")
	reject(s, "temple_repair", {"id": "ruin_04"}, "本殿还要供齐草虫之坛")
	patch(s, func(g): g["altars"] = {"grass": Config.ALTARS[0][2].duplicate()}, "草虫之坛供齐")
	check(run(s, "temple_repair", {"id": "ruin_04"}).get("ok", false), "遗物和献祭都办齐，本殿修好")
	# 西回廊：看过御岳的三处石刻。
	goto(s, "misake", MainStory.board_at("ruin_05"))
	reject(s, "temple_repair", {"id": "ruin_05"}, "西回廊要先看过三处石刻")
	for stone in ["stone.gate_stele", "stone.sacred_tree", "stone.spring_legend"]:
		goto(s, "misake", MainStory.lore_at(stone))
		run(s, "lore_read", {"lore_id": stone})
	goto(s, "misake", MainStory.board_at("ruin_05"))
	var west = run(s, "temple_repair", {"id": "ruin_05"})
	check(west.get("ok", false) and west.result.repair.more == ["clue.ruin_05_lower"] and s.main_story_status().read.has("clue.ruin_05_lower"), "石刻看全，西回廊修好，壁画下半截补出来")
	# 东回廊：带三种会叫的虫给小澄看（不收走）。
	goto(s, "misake", MainStory.board_at("ruin_06"))
	reject(s, "temple_repair", {"id": "ruin_06"}, "东回廊要先给小澄看鸣虫")
	until(s, 600)
	check(meet(s, MainStory.MIKO), "上午找得到小澄")
	check(refused(s, "ruin_task", {"task": "cages", "npc_id": MainStory.MIKO}, "没带鸣虫，小澄没得看") == "task_not_ready", "没带够报 task_not_ready")
	give_bugs(s, ["金钟儿", "纺织娘", "蝈蝈", "蚂蚁"])
	check(s.main_story_status().singers.size() == 3, "带着三种会叫的虫（蚂蚁不算）")
	reject(s, "ruin_task", {"task": "cages", "npc_id": MainStory.MAYOR}, "这件事只能找小澄")
	check(meet(s, MainStory.MIKO), "回到小澄跟前")
	var bugs_before = s.view().insects.size()
	var cages = run(s, "ruin_task", {"task": "cages", "npc_id": MainStory.MIKO})
	check(cages.get("ok", false) and cages.result.ruin_task.lines.size() == 2 and str(cages.result.ruin_task.lines[1]).contains("金钟儿") and s.view().insects.size() == bugs_before, "小澄看过三种鸣虫，虫不收走")
	reject(s, "ruin_task", {"task": "cages", "npc_id": MainStory.MIKO}, "看过一次就够了")
	goto(s, "misake", MainStory.board_at("ruin_06"))
	check(run(s, "temple_repair", {"id": "ruin_06"}).get("ok", false), "东回廊修好")
	check(MainStory.cage_of_week(1) == MainStory.cage_of_week(7) and MainStory.cage_of_week(7) != MainStory.cage_of_week(8) and MainStory.cage_of_week(8) in MainStory.CAGE_SINGERS, "回廊的虫笼每周一换")
	# 钟楼、宝物殿：第 20、30 层考验者交出的古代遗物。
	for pair in [["ruin_07", 20], ["ruin_08", 30]]:
		goto(s, "misake", MainStory.board_at(pair[0]))
		reject(s, "temple_repair", {"id": pair[0]}, "%s 要先打赢第 %d 层考验者" % pair)
		patch(s, func(g): g.trainers_beaten["trial_%d" % int(pair[1])] = 1, "打赢第 %d 层考验者" % int(pair[1]))
		check(run(s, "temple_repair", {"id": pair[0]}).get("ok", false), "%s 修好" % pair[0])
	# 庭院：赢三场村民斗虫（两条斗虫流程的结算都调 _count_yard_win）。
	goto(s, "misake", MainStory.board_at("ruin_09"))
	var counted = {"main_story": {"tasks": {"yard": 1}}}
	s._count_yard_win(counted)
	check(int(counted.main_story.tasks.yard) == 2, "赢一场村民斗虫记一场")
	patch(s, func(g): g.main_story["tasks"]["yard"] = MainStory.YARD_WINS - 1, "赢了两场")
	reject(s, "temple_repair", {"id": "ruin_09"}, "庭院要赢够三场村民斗虫")
	check(str(s.main_story_status().needs.ruin_09[0].text).contains("现在 2 场"), "木牌写着现在赢了几场")
	patch(s, func(g): g.main_story["tasks"]["yard"] = MainStory.YARD_WINS, "赢了三场")
	check(run(s, "temple_repair", {"id": "ruin_09"}).get("ok", false), "庭院修好")
	# 石灯笼列：先看底座上的名字，再问松原、田所、片山三户各一人。
	goto(s, "misake", MainStory.board_at("ruin_10"))
	reject(s, "temple_repair", {"id": "ruin_10"}, "石灯笼列要先问过三户捐灯人家")
	check(str(s.main_story_status().needs.ruin_10[0].hint).contains("底座"), "没看过底座时提示先去看")
	var asked = {}
	for round in 2:
		if round == 1:
			goto(s, "misake", MainStory.lore_at(MainStory.LAMP_CLUE))
			check(run(s, "lore_read", {"lore_id": MainStory.LAMP_CLUE}).result.lore.first, "石灯笼底座的名字修复前就能在地图上看")
		for c in s.view().characters:
			var family = MainStory.lamp_family(str(c.id))
			if family == "" or asked.has(family) or not c.available: continue
			meet(s, str(c.id))
			if round == 0:
				check(refused(s, "ruin_task", {"task": "lamps", "npc_id": str(c.id)}, "没看过底座问不出口") == "task_locked", "没看过底座报 task_locked")
				break
			var answer = run(s, "ruin_task", {"task": "lamps", "npc_id": str(c.id)})
			check(answer.get("ok", false) and str(answer.result.ruin_task.lines[0]).contains(str(MainStory.LAMP_FAMILIES[family])), "%s家答应重新点灯" % str(MainStory.LAMP_FAMILIES[family]))
			reject(s, "ruin_task", {"task": "lamps", "npc_id": str(c.id)}, "同一户问一次就够")
			asked[family] = true
	check(asked.size() == 3, "三户都问到了：" + str(asked.keys()))
	check(meet(s, MainStory.MAYOR), "找到村长")
	check(refused(s, "ruin_task", {"task": "lamps", "npc_id": MainStory.MAYOR}, "村长家没捐过灯") == "unknown_task", "不是捐灯人家报 unknown_task")
	goto(s, "misake", MainStory.board_at("ruin_10"))
	check(run(s, "temple_repair", {"id": "ruin_10"}).get("ok", false), "石灯笼列修好")
	# 后山小祠：碑文拓片＋五座祭坛里供齐三座。
	goto(s, "misake", MainStory.board_at("ruin_11"))
	patch(s, func(g): g.trainers_beaten["trial_50"] = 1, "打赢第 50 层考验者")
	reject(s, "temple_repair", {"id": "ruin_11"}, "后山小祠还要供齐三座祭坛")
	check(str(s.main_story_status().needs.ruin_11[1].text).contains("现在 1 座"), "木牌写着现在供齐几座")
	patch(s, func(g):
		for i in 3: g.altars[str(Config.ALTARS[i][0])] = Config.ALTARS[i][2].duplicate(), "供齐三座祭坛")
	var last = run(s, "temple_repair", {"id": "ruin_11"})
	check(last.get("ok", false) and last.result.repair.more == ["clue.ruin_11_stele"] and int(s.main_story_status().restored_day) == int(s.view().day), "11 处全修好，小祠碑文补出来")
	# 特殊任务的记录进存档；不认识的记录读不进。
	# （上面那份存档带着测试塞进去的虫，读档核对来历时不认，所以另起一份不带虫的。）
	var plain = new_session()
	needs_done(plain)
	var file = temp_root + "/main_tasks.json"
	check(plain.save_game(file).ok, "save with ruin tasks")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	var task_load = loaded.load_game(file)
	check(task_load.get("ok", false) and loaded.main_story_status().tasks.has("cages") and int(loaded.main_story_status().tasks.yard) == MainStory.YARD_WINS, "特殊任务的记录读档后还在：" + str(task_load))
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(file))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.main_story.tasks["nothing"] = 1
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var bad_file = temp_root + "/main_tasks_bad.json"
	var f = FileAccess.open(bad_file, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
	var bad = Session.new()
	bad.configure_map("clear_farm")
	check(not bad.load_game(bad_file).get("ok", false), "不认识的特殊任务记录读不进")


## 宝物殿展陈台（2026-11-12 主管定要做，暂定）：宝物殿修好后在室内台座前放试炼之窟的古物，每种一件，放进去的有佐伯史郎的说明牌。
func test_treasury() -> void:
	var relic_names = Config.TRIAL_RELICS.map(func(id): return Config.ItemNames.name_of(str(id)))
	check(relic_names.all(func(n): return str(MainStory.RELIC_NOTES.get(n, "")).length() >= 10) and MainStory.RELIC_NOTES.size() == relic_names.size(), "试炼之窟的 %d 种古物都有说明牌" % relic_names.size())
	check(not JSON.stringify(MainStory.RELIC_NOTES).contains("泉"), "说明牌不碰泉的来历")
	var s = new_session()
	materials(s)
	deep(s, 50)
	needs_done(s)
	goto(s, "misake", MainStory.board_at("ruin_02"))
	run(s, "main_story_finish", {"scene_id": "shrine"})
	var shelf = s.treasury_status()
	check(not shelf.open and int(shelf.total) == relic_names.size() and int(shelf.placed) == 0, "宝物殿没修好时陈列没开，共 %d 格" % relic_names.size())
	for id in ["ruin_01", "ruin_02", "ruin_03", "ruin_04", "ruin_05", "ruin_06", "ruin_07", "ruin_08"]:
		goto(s, "misake", MainStory.board_at(id))
		run(s, "temple_repair", {"id": id})
	var first = str(shelf.rows[0].id)
	fixture_resources(s, 1000, [{"id": first, "quantity": 2, "quality": 0}])
	check(s.enter_hall("ruin_08").get("ok", false), "进宝物殿")
	goto(s, MainStory.TREASURY_AREA, s.treasury_spot())
	# 2026-11-13 主管定、主线会话同意：古物陈列搬到村里的博物馆，宝物殿台座不再收古物；旧档里已放的照旧读得进、算已经呈给博物馆摆出来了。
	check(refused(s, "relic_place", {"item_id": first}, "宝物殿不再收古物") == "relics_moved_to_museum", "古物陈列搬到博物馆了")
	patch_game(s, func(game):
		var ms: Dictionary = game.main_story
		ms.relics = {first: 1}
		game.main_story = ms)
	var file = temp_root + "/main_treasury.json"
	check(s.save_game(file).ok, "save an old file with a relic on display")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(file).get("ok", false) and int(loaded.treasury_status().placed) == 1 and loaded._snapshot().get("museum", {}).has(first), "旧档的陈列读得进，算已经呈给博物馆摆出来了")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(file))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.main_story.relics["wood"] = 1
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var bad_file = temp_root + "/main_treasury_bad.json"
	var f = FileAccess.open(bad_file, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
	var bad = Session.new()
	bad.configure_map("clear_farm")
	check(not bad.load_game(bad_file).get("ok", false), "陈列里混进别的东西读不进")


func test_lore() -> void:
	var s = new_session()
	goto(s, "misake", MainStory.lore_at("stone.gate_stele"))
	var r = run(s, "lore_read", {"lore_id": "stone.gate_stele"})
	check(r.result.lore.first and str(r.result.lore.text).contains("惊蛰宫"), "the old stele outside the gate")
	var again = run(s, "lore_read", {"lore_id": "stone.gate_stele"})
	check(not again.result.lore.first, "reading again keeps the first day")
	goto(s, "misake", MainStory.board_at("ruin_01"))
	reject(s, "lore_read", {"lore_id": "stone.gate_stele"}, "a stone is read only at its spot")
	reject(s, "lore_read", {"lore_id": "note.grandma_1"}, "handed-over notes are not on the map")
	goto(s, "underground_stream", MainStory.lore_at("stone.tunnels"))
	var before = run(s, "lore_read", {"lore_id": "stone.tunnels"})
	check(not str(before.result.lore.text).contains("爷爷"), "the cave scratches before grandpa's note")
	goto(s, "aoba_gorge", MainStory.lore_at("note.grandpa_2"))
	run(s, "lore_read", {"lore_id": "note.grandpa_2"})
	goto(s, "underground_stream", MainStory.lore_at("stone.tunnels"))
	var after = run(s, "lore_read", {"lore_id": "stone.tunnels"})
	check(str(after.result.lore.text).contains("爷爷笔记"), "after grandpa's note the scratches look familiar")
	check(s.main_story_status().lore.size() == 3, "three clues listed")
	var file = temp_root + "/main_lore.json"
	check(s.save_game(file).ok, "save with clues")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(file).get("ok", false) and loaded.main_story_status().lore.size() == 3, "clues survive a reload")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(file))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.main_story.lore["stone.nowhere"] = 1
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var bad_file = temp_root + "/main_lore_bad.json"
	var f = FileAccess.open(bad_file, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
	var bad = Session.new()
	bad.configure_map("clear_farm")
	check(not bad.load_game(bad_file).get("ok", false), "an unknown clue in the save is refused")


func test_chronicle_chapters() -> void:
	var s = new_session()
	at_mayor(s)
	reject(s, "chronicle_claim", {"chapter": "festivals"}, "节令篇 needs four festivals")
	reject(s, "chronicle_claim", {"chapter": "underground"}, "地下篇 needs floor 100")
	patch(s, func(g): g["festivals"] = [8, 19, 34, 44], "four festivals attended fixture")
	check(int(s.chronicle_status().festivals.attended) == 4, "spring circus, stamp rally, insect tournament and fireworks count as four")
	var money = int(s.view().money)
	at_mayor(s)
	run(s, "chronicle_claim", {"chapter": "festivals"})
	check(int(s.view().money) == money + 2000, "节令篇 pays 2000G (provisional; the firefly festival is gone)")
	deep(s, 100)
	at_mayor(s)
	run(s, "chronicle_claim", {"chapter": "underground"})
	check(int(s.view().money) == money + 7000 and int(s.chronicle_status().underground.claimed_day) > 0, "地下篇 pays 5000G")


func test_evaluation() -> void:
	var s = new_session()
	home(s)
	reject(s, "main_story_finish", {"scene_id": "evaluation"}, "the evaluation waits for year four")
	reject(s, "evaluation_request", {}, "no re-evaluation before the first one")
	var snap = s._snapshot()
	var d = s._domains(snap)
	var clock = s.Clock.new()
	var cj = JSON.parse_string(snap.clock)
	cj.state.day = 337
	if clock.load_json(JSON.stringify(cj)).get("ok", false):
		var fake = d.duplicate()
		fake.clock = clock
		check(s._main_due(snap, fake, "farm") == "evaluation" and s._main_due(snap, fake, "misake") == "shrine", "on the first day of year four the mayor comes to the farm (御岳 only has the first-visit greeting, nothing repaired)")
	var plan = s._evaluation_plan(snap, d, s._main_state(snap))
	check(int(plan.result.tier) == 1 and plan.ids == ["decor_village_painting"] and not plan.stored, "a fresh farm is in the first tier: the village painting")
	patch(s, func(g): g["main_story"] = {"seen": {"evaluation": 1}, "lore": {}, "evaluation": {"first": 1, "day": 1, "best": 0, "last": 0, "tier": 1, "claimed": [], "stored": []}}, "first evaluation done fixture")
	reject(s, "evaluation_request", {}, "re-evaluation happens at the village office")
	var found = false
	for i in 90:
		var m = mayor(s)
		if str(m.get("area", "")) == "room_office" and m.get("available", true):
			found = true
			break
		s.advance_time(10.0, false)
	check(found, "the mayor is at the village office some time today")
	if not found: return
	at_mayor(s)
	var r = run(s, "evaluation_request", {})
	check(r.get("ok", false) and r.result.evaluation.rewards == ["村庄纪念画"] and s._quantity("decor_village_painting") == 1, "re-evaluation hands the first-tier keepsake")
	var twice = run(s, "evaluation_request", {})
	check(twice.get("ok", false) and twice.result.evaluation.rewards.is_empty(), "each tier is handed once")
	patch(s, func(g): g.main_story.evaluation.stored = ["decor_village_bench"]; g.main_story.evaluation.claimed = [1, 2], "keepsake stored at the office fixture")
	at_mayor(s)
	run(s, "evaluation_claim", {})
	check(s._quantity("decor_village_bench") == 1 and s.main_story_status().stored.is_empty(), "the stored bench is collected at the office")
	reject(s, "evaluation_claim", {}, "nothing left to collect")
	at_site(s, "azhu_workshop")
	reject(s, "decor_buy", {"item_id": "decor_harvest_monument"}, "keepsakes are not sold")


func test_main_ui() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/main_ui_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm._start_with_opening()
	# 2026-11-12 开场重做：到村子以后在游戏里演（opening_village.gd，无界面不演），开新游戏直接记下开场看过。
	check(farm.session.main_story_status().seen.has("opening"), "a new game from the menu records the arrival (2026-11-12 opening redo)")
	for i in 40:
		if not is_instance_valid(farm.story_view) or farm.story_view.is_queued_for_deletion(): break
		farm.story_view.advance()
	await process_frame
	check(not farm.session.main_story_status().read.has("note.grandpa_1"), "the arrival leaves grandpa's first notebook in the desk drawer for day 1 (2026-11-16)")
	# 2026-11-11：剧情开演收起小提示（演剧情时暂停，提示计时也停，原来一直压在对白上）。
	farm._show_tip("day1_ship")
	check(farm.tip_panel.visible, "小提示先出来")
	farm.play_story("main.shrine", farm.session.main_scene("shrine"))
	check(is_instance_valid(farm.story_view) and not farm.tip_panel.visible, "剧情开演时小提示收起")
	farm.story_view.queue_free()
	await process_frame
	# 图块版御岳上祭坛是手绘的：只写遗址名和修了几处，不画灰色占位石门。
	var temple = farm.area_roots[farm.Map.TEMPLE_SITE.area].get_node_or_null("TempleRuins")
	check(temple != null and temple.draw.get_connections().size() == 1 and farm.World.AREAS[farm.Map.TEMPLE_SITE.area].get("tile", false), "御岳的遗址牌照常画字（占位石门只在色块地图上画）")
	farm.session._area = "misake"
	farm.session.set_player_position(MainStory.board_at("ruin_01"))
	farm._apply_area()
	check(farm.main_marks.size() >= 4, "ruins, boards and stones are drawn at 御岳")
	farm.context_action()
	check(farm.modal_kind == "ruin", "E at a board opens the ruin")
	farm._close_modal()
	# 要层数的木牌写清还要到第几层（2026-11-12 起试炼之窟修好山门就开，不再提示供祭坛 方开门）。
	farm.show_ruin("ruin_04")
	var said = farm.modal_body.find_children("repair_need_*", "PanelContainer", true, false).map(func(n): return str(n.tooltip_text))  # 2026-11-16 前置是条件签，完整原话在悬停里
	check(said.any(func(t): return t.contains("试炼之窟第 10 层")) and not said.any(func(t): return t.contains("试炼之窟还没打开")), "本殿木牌写还要到第 10 层：%s" % str(said))
	# 2026-11-12：木牌逐条写修复的额外前置，没办齐时“修复”按不了。
	check(said.any(func(t): return t.contains("古代遗物：木雕虫神像") and t.contains("尚待办")) and said.any(func(t): return t.contains("第 10 层")), "本殿木牌写着要木雕虫神像、去哪拿：%s" % str(said))
	var fix_buttons = farm.modal_body.get_children().filter(func(n): return n is Button and n.icon != null and n.tooltip_text == farm.Loc.t("ui.temple.repair_btn"))
	check(fix_buttons.size() == 1 and fix_buttons[0].disabled, "前置没办齐，修复按不了")
	farm._close_modal()
	farm.show_ruin("ruin_10")
	said = farm.modal_body.find_children("repair_need_*", "PanelContainer", true, false).map(func(n): return str(n.tooltip_text))
	check(said.any(func(t): return t.contains("问过三户捐灯人家")) and said.any(func(t): return t.contains("底座")), "石灯笼列木牌写着要问三户人家、先看底座：%s" % str(said))
	farm._close_modal()
	# 村民菜单：小澄跟前有“给她看带来的鸣虫”（没带够按不了）；看过底座以后，捐灯人家跟前有“问问石灯笼底座上的名字”。
	# 2026-11-16：村民面板去掉了，这些事在对话说完以后作为选项出现（_show_dialogue 的 extras）
	farm._show_dialogue(MainStory.MIKO, {"text": "……", "gain": 0}, true)
	var miko_buttons = farm.dialogue_buttons().filter(func(n): return n is Button and str(n.text).begins_with("给她看带来的鸣虫"))
	check(miko_buttons.size() == 1 and miko_buttons[0].disabled, "和小澄说完话有给她看鸣虫的选项，没带够按不了")
	farm._close_modal()
	farm._show_dialogue("npc.tadokoro_sumie", {"text": "……", "gain": 0}, true)
	check(not farm.dialogue_buttons().any(func(n): return n is Button and str(n.text).begins_with("问问石灯笼")), "没看过底座，和田所家的人说完话没有问灯笼")
	farm._close_modal()
	farm.session.set_player_position(MainStory.lore_at(MainStory.LAMP_CLUE))
	check(farm.session.command("lore_read", {"lore_id": MainStory.LAMP_CLUE}).get("ok", false), "界面测试：看石灯笼底座")
	farm._show_dialogue("npc.tadokoro_sumie", {"text": "……", "gain": 0}, true)
	check(farm.dialogue_buttons().any(func(n): return n is Button and str(n.text).begins_with("问问石灯笼")), "看过底座，和田所家的人说完话能问灯笼")
	farm._close_modal()
	farm.session.set_player_position(MainStory.board_at("ruin_01"))
	# 2026-11-11：修好的建筑换成画好的修好图（不再画红方块），废墟的遗址地面和碎片修好后藏起来；石灯笼列修好后夜里亮；钟楼修好后傍晚敲钟。
	var map = farm.tile_maps[MainStory.RUIN_AREA]
	var hall = map.get_node("摆设").get_node_or_null("修好_ruin_03")
	var debris = farm.get_tree().get_nodes_in_group("ruin_art").filter(func(n): return str(n.get_meta("ruin")) == "ruin_03" and str(n.get_meta("ruin_show")) == "ruin")
	check(hall != null and hall.texture.resource_path.contains("later_惊蛰宫拜殿") and not hall.visible, "拜殿的修好图在、没修好时藏着")
	check(debris.size() >= 10 and debris.all(func(n): return n.visible), "没修好时拜殿的遗址地面和断柱碎瓦都在（%d 件）" % debris.size())
	var arts = farm.get_tree().get_nodes_in_group("ruin_art").filter(func(n): return str(n.get_meta("ruin_show")) == "restored" and n is Sprite2D and String(n.name).begins_with("修好_"))
	check(arts.size() == 8, "八座建筑都有修好图（参道、庭院、石灯笼列是地面，没有）：%d" % arts.size())
	# 2026-11-12：参道、庭院、石灯笼列没修好时盖废墟地面图（不再盖灰）；石灯笼列的六盏没修好时换成断的，修好后换回来。
	var grounds = {}
	for n in map.get_node("贴地").get_children():
		if String(n.name).begins_with("废墟_"): grounds[String(n.name).trim_prefix("废墟_")] = n
	check(grounds.keys().size() == 3 and ["ruin_02", "ruin_09", "ruin_10"].all(func(k): return grounds.has(k) and grounds[k].visible and grounds[k].texture.resource_path.contains("ruin_惊蛰宫" + str(MainStory.RUINS[k].name))), "三处地面都盖着自己的废墟图：%s" % str(grounds.keys()))
	check(grounds["ruin_10"].position == Vector2(99, 36) * 16.0 - Vector2(4, 4) and grounds["ruin_10"].texture.get_size() / 4.0 == Vector2(18, 4) * 16.0 + Vector2(8, 8), "石灯笼列的废墟图盖住占地、四周各多 4 个世界单位")
	var broken = map.get_node("摆设").get_children().filter(func(n): return String(n.name).begins_with("断石灯笼_"))
	var whole = farm.get_tree().get_nodes_in_group("ruin_art").filter(func(n): return n is Sprite2D and n.texture != null and n.texture.resource_path.get_file().begins_with("prop_石灯笼"))
	check(broken.size() == 6 and broken.all(func(n): return n.visible) and whole.size() == 6 and whole.all(func(n): return not n.visible), "没修好时六盏石灯笼换成断的")
	check(broken.map(func(n): return n.texture.resource_path.get_file()).filter(func(f): return f == "ruin_石灯笼_1.png").size() == 2, "三种断石灯笼轮流用")
	var kept = farm.state.duplicate(true)
	for r in farm.state.progression.regions:
		if str(r.id) in ["ruin_03", "ruin_07", "ruin_10"]: r.restored = true
	farm.state.minute = 1200
	farm._sync_ruins()
	check(hall.visible and debris.all(func(n): return not n.visible), "修好拜殿：修好图出来，废墟藏起来")
	check(farm.ruin_lights.size() == 6 and farm.ruin_lights.all(func(l): return l.visible), "石灯笼列修好后夜里六盏灯亮")
	check(not grounds["ruin_10"].visible and grounds["ruin_02"].visible and broken.all(func(n): return not n.visible) and whole.all(func(n): return n.visible), "石灯笼列修好：废墟图撤掉、石灯笼换回完好的；参道没修还盖着")
	var today = int(farm.state.get("day", 1))
	farm._ruin_bell(true, today, 1070)
	var bells = farm.ruin_bells
	farm._ruin_bell(true, today, 1085)
	check(farm.ruin_bells == bells + 1, "钟楼修好后在御岳傍晚六点敲一声钟")
	farm.state = kept
	farm._sync_ruins()
	check(not hall.visible and farm.ruin_lights.all(func(l): return not l.visible), "没修好就还是废墟、灯不亮")
	check(grounds["ruin_10"].visible and broken.all(func(n): return n.visible), "没修好又换回废墟图和断石灯笼")
	# 2026-11-13：古物陈列搬到村里的博物馆，宝物殿台座前只说一句、不再列古物。
	farm.show_treasury()
	check(farm.modal_kind == "treasury" and farm.modal_body.get_children().filter(func(n): return n is Button).is_empty(), "宝物殿台座前只说古物搬到博物馆了")
	farm._close_modal()
	farm.session.set_player_position(MainStory.lore_at("stone.gate_stele"))
	farm.player.position = farm.session.player_position
	farm.context_action()
	check(farm.modal_kind == "lore" and farm.session.main_story_status().read.has("stone.gate_stele"), "E at the stele reads it")
	farm._close_modal()
	# 周六傍晚庭院斗虫会（ruin_09 修复后，周六 16:00-18:00 晴天四名村民到御岳庭院，玩家可直接发起村民斗虫）。
	var sat = new_session()
	deep(sat, 50)
	needs_done(sat)
	materials(sat)
	for rid in range(1, 10):
		var rname := "ruin_%02d" % rid
		goto(sat, MainStory.RUIN_AREA, MainStory.board_at(rname))
		sat.command("temple_repair", {"id": rname})
	for _i in 28:
		var v: Dictionary = sat.view()
		if (int(v.day) - 1) % 7 == 5 and str(v.weather) in ["sun", "fog", "wind"]: break
		home(sat)
		sat.command("sleep", {})
	until(sat, 1040)
	give_bugs(sat, ["独角仙", "凤蝶", "金钟儿", "纺织娘"])
	var yard_npcs := ["npc.hayase_itsuki", "npc.tadokoro_hiyori", "npc.matsubara_yota", "npc.katayama_fumi"]
	for nid in yard_npcs:
		var rules: Array = Villagers.config().people[nid].rules
		check(rules.any(func(r): return str(r.get("place", "")) == "misake/惊蛰宫庭院" and "ruin_09" in r.get("if", {}).get("repaired", []) and r.get("if", {}).get("weekdays", []).any(func(w): return int(w) == 6)), "周六傍晚庭院修好后 %s 配置了御岳庭院日程" % nid)
	var chars: Array = sat.view().characters
	var found_itsuki := chars.filter(func(c): return str(c.id) == "npc.hayase_itsuki")
	check(found_itsuki.size() == 1 and str(found_itsuki[0].area) == "misake", "周六傍晚庭院修好后 npc.hayase_itsuki 到御岳庭院：%s 第 %d 天 %s" % [str(found_itsuki), int(sat.view().day), str(sat.view().weather)])
	var itsuki: Dictionary = found_itsuki[0]
	goto(sat, "misake", Vector2(itsuki.position[0], itsuki.position[1]))
	var duel_r: Dictionary = sat.command("match_start", {"mode": "duel", "npc_id": "npc.hayase_itsuki"})
	check(duel_r.get("ok", false), "周六傍晚在御岳庭院可直接向树发起斗虫：%s" % str(duel_r))
	if duel_r.get("ok", false):
		sat.command("match_concede", {})
	farm.queue_free()
	await process_frame
