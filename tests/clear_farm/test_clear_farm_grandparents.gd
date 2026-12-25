extends "res://tests/clear_farm/test_clear_farm_main_story.gd"
## 祖父母线（2026-11-12，runtime/grandparents.gd，设计 docs/gameplay/祖父母线.md，暂定）：爷爷旧笔记的散页（拿到旧笔记后干活小几率掉、
## 有保底、每天最多一页）、夹着的照片和菜谱、谜题页挖掘点、种子袋背面的菜谱、村民聊天时讲起奶奶、成就“爷爷的笔记”、存档。
const Grandparents = preload("res://runtime/grandparents.gd")
const Achievements = preload("res://runtime/game_achievements.gd")
const HeartEvents = preload("res://runtime/heart_events.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_grand")


func _run_grand() -> void:
	test_grand_data()
	test_pages()
	test_digs()
	test_recipes_and_memories()
	test_keepsakes()
	test_tips_and_diary()
	print("Clear farm grandparents: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func owned(s) -> Dictionary:
	return s.main_story_status().get("read", {})


func test_grand_data() -> void:
	var kinds := {}
	for id in MainStory.LORE:
		var k := str(MainStory.LORE[id].kind)
		kinds[k] = int(kinds.get(k, 0)) + 1
		check(str(MainStory.LORE[id].text).length() >= 10, "旧记 %s 有正文" % id)
	var pages = range(1, 25).filter(func(i): return MainStory.LORE.has("note.grandpa_%d" % i))
	check(pages.size() == 24, "爷爷的散页一共 24 页")
	check(int(kinds.get("photo", 0)) == 12 and int(kinds.get("keepsake", 0)) == 6 and int(kinds.get("recipe", 0)) == 8 and int(kinds.get("memory", 0)) == 17, "照片 12、遗物 6、菜谱 8、回忆 17：%s" % kinds)
	var dropped := []
	for method in Grandparents.PAGES: dropped.append_array(Grandparents.PAGES[method])
	check(dropped.size() == 21 and dropped.all(func(id): return MainStory.LORE.has(id)), "干活会掉的是观察笔记·四～二十四")
	for id in Grandparents.RECIPES:
		check(MainStory.LORE.has(id) and Config.production().recipes.has(str(Grandparents.RECIPES[id])), "奶奶的菜谱 %s 对得上料理" % id)
	for row in Grandparents.MEMORIES:
		check(MainStory.LORE.has(str(row[2])) and row[3].all(func(id): return MainStory.LORE.has(str(id))), "回忆 %s 和顺带的东西都在旧记里" % str(row[2]))
	var s = new_session()
	for page in Grandparents.DIGS:
		var spot: Vector2 = s.grandpa_dig_spot(page)
		check(walkable(str(Grandparents.DIGS[page].area), spot), "谜题页 %s 的挖掘点站得上去：%s" % [page, spot])
	for id in Grandparents.LORE:
		check(not str(Grandparents.LORE[id].text).contains("泉水之神") and not str(Grandparents.LORE[id].text).contains("虫神造"), "祖父母的旧记 %s 不点破神明真相" % id)


func give_notebook(s) -> void:
	patch_game(s, func(g):
		var ms: Dictionary = g.get("main_story", {})
		var lore: Dictionary = ms.get("lore", {})
		lore[Grandparents.OLD_NOTEBOOK] = 1
		ms["lore"] = lore
		g["main_story"] = ms)


## 找一格能翻的地翻一下（翻过的、不能翻的跳过）。
var _tilled := {}
func till_once(s) -> Dictionary:
	for y in range(18, 26):
		for x in range(60, 76):
			var key := Vector2i(x, y)
			if _tilled.has(key): continue
			_tilled[key] = true
			var r: Dictionary = s.command("till", {"plot_id": at(s, key)})
			if r.get("ok", false): return r
	check(false, "找得到能翻的地")
	return {}


func set_luck(s, method: String, n: int) -> void:
	patch_game(s, func(g):
		var ms: Dictionary = g.get("main_story", {})
		var pages: Dictionary = ms.get("pages", {})
		var luck: Dictionary = pages.get("luck", {})
		luck[method] = n
		pages["luck"] = luck
		ms["pages"] = pages
		g["main_story"] = ms)


func test_pages() -> void:
	var s = new_session()
	# 还没拿到旧笔记，干活不掉散页（保底也不算）。
	set_luck(s, "dig", Grandparents.PAGE_PITY - 1)
	var first = till_once(s)
	check(not first.get("result", {}).has("grandparents") and not owned(s).has("note.grandpa_20"), "没拿到旧笔记前挖地不掉散页")
	give_notebook(s)
	set_luck(s, "dig", Grandparents.PAGE_PITY - 1)
	var got = till_once(s)
	var rows: Array = got.get("result", {}).get("grandparents", [])
	check(rows.size() == 1 and str(rows[0].id) == "note.grandpa_20" and owned(s).has("note.grandpa_20"), "保底到了，挖地掉下挖地那一类的第一页：%s" % str(rows))
	set_luck(s, "dig", Grandparents.PAGE_PITY - 1)
	var same_day = till_once(s)
	check(not same_day.get("result", {}).has("grandparents"), "一天最多掉一页")
	home(s); run(s, "sleep")
	set_luck(s, "dig", Grandparents.PAGE_PITY - 1)
	var next = till_once(s)
	var ids: Array = next.get("result", {}).get("grandparents", []).map(func(r): return str(r.id))
	check(ids == ["note.grandpa_21", "photo.10", "grandma_recipe.pumpkin_stew"], "第二页连着夹在里面的照片和菜谱一起出来：%s" % str(ids))
	check(next.result.grandparents[2].get("dish_name", "") == "南瓜炖菜", "夹着的是南瓜炖菜的菜谱：%s" % str(next.result.grandparents[2]))
	var learn = run(s, "grandma_recipe_learn", {"lore_id": "grandma_recipe.pumpkin_stew"})
	check(str(learn.get("result", {}).get("learned_name", "")) == "南瓜炖菜", "拿到奶奶的菜谱就学会南瓜炖菜")
	check(refused(s, "grandma_recipe_learn", {"lore_id": "grandma_recipe.pumpkin_stew"}, "学过的不再学") == "recipe_known", "学过的不再学")
	check(refused(s, "grandma_recipe_learn", {"lore_id": "grandma_recipe.zoni"}, "没拿到的菜谱学不了") == "recipe_not_found", "没拿到的学不了")
	check(int(s.main_story_status().pages) == 3, "算上抽屉里那页，一共 3 页")
	# 成就按散页数算。
	var facts: Dictionary = s._achievement_facts(s._snapshot(), s._domains())
	check(int(facts.grandpa_pages) == 3, "成就看到 3 页")
	# 存档：计数和拿到的旧记都进存档，读得回来；计数超出保底的存档读不进。
	var file = temp_root + "/grand_pages.json"
	check(s.save_game(file).ok, "存档")
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	var load_r = loaded.load_game(file)
	check(load_r.get("ok", false) and loaded.main_story_status().read.has("photo.10"), "读档后照片还在：%s" % str(load_r))
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(file))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.main_story.pages.luck["dig"] = Grandparents.PAGE_PITY + 5
	envelope.payload = JSON.stringify(payload); envelope.checksum = envelope.payload.sha256_text()
	var bad_file = temp_root + "/grand_bad.json"
	var f = FileAccess.open(bad_file, FileAccess.WRITE); f.store_string(JSON.stringify(envelope)); f.close()
	var bad = Session.new(); bad.configure_map("clear_farm")
	check(not bad.load_game(bad_file).get("ok", false), "散页计数不对的存档读不进")


func test_digs() -> void:
	var s = new_session()
	check(s.main_story_status().digs.is_empty(), "没拿到谜题页，没有挖掘点")
	patch_game(s, func(g):
		var ms: Dictionary = g.get("main_story", {})
		ms["lore"] = {"note.grandpa_1": 1, "note.grandpa_12": 1, "note.grandpa_23": 1}
		g["main_story"] = ms)
	check(s.main_story_status().digs.size() == 2, "拿到两张谜题页，就有两个挖掘点")
	refused(s, "grandpa_dig", {"page_id": "note.grandpa_15"}, "dig_unknown_spot")
	s._area = "farm"; s.set_player_position(s.grandpa_dig_spot("note.grandpa_23") + Vector2(80, 0))
	check(refused(s, "grandpa_dig", {"page_id": "note.grandpa_23"}, "离挖掘点太远挖不了") == "dig_out_of_reach", "离挖掘点太远")
	s.set_player_position(s.grandpa_dig_spot("note.grandpa_23"))
	var dug = run(s, "grandpa_dig", {"page_id": "note.grandpa_23"})
	check(owned(s).has("photo.12") and str(dug.result.dig.found).length() > 5, "水井东边挖出空相框")
	check(refused(s, "grandpa_dig", {"page_id": "note.grandpa_23"}, "挖过的不能再挖") == "dig_done", "每处只能挖一次")
	s._area = "shiomi_harbor"; s.set_player_position(s.grandpa_dig_spot("note.grandpa_12"))
	var before = s._quantity("relic_02_2")
	run(s, "grandpa_dig", {"page_id": "note.grandpa_12"})
	check(s._quantity("relic_02_2") == before + 3 and owned(s).has("photo.06"), "码头石缝里挖出旧铜钱和婚礼照片")
	check(s.main_story_status().digs.is_empty(), "挖完了挖掘点就没了")


## 照片和遗物有图；遗物翻出来以后收进背包，是能摆在屋里的摆件；集齐散页的谢礼是旧放大镜。
func test_keepsakes() -> void:
	for id in MainStory.LORE:
		var row: Dictionary = MainStory.LORE[id]
		if str(row.kind) in ["photo", "keepsake"]: check(str(row.get("image", "")) != "" and ResourceLoader.exists(str(row.image)), "%s 有图：%s" % [id, str(row.get("image", ""))])
	for id in Grandparents.KEEPSAKE_ITEMS:
		var item := str(Grandparents.KEEPSAKE_ITEMS[id])
		check(Config.DECOR.has(item) and str(Config.DECOR[item].place) == "indoor" and ResourceLoader.exists(str(Config.DECOR[item].art)), "%s 是屋里能摆的摆件、有地图图" % item)
	check(Config.DECOR.has("keepsake_magnifier") and Config.items().has("keepsake_magnifier"), "旧放大镜进了物品表")
	var row = Achievements.LIST.filter(func(r): return str(r[0]) == Grandparents.ACHIEVEMENT)
	check(row.size() == 1 and row[0][5] == {"keepsake_magnifier": 1}, "成就“爷爷的笔记”谢礼是旧放大镜")  # 谢礼在主线与收集表里写编号（2026-11-15）
	var s = new_session()
	refused(s, "keepsake_take", {"lore_id": "keepsake.kagura_bell"}, "keepsake_not_found")
	patch_game(s, func(g):
		var ms: Dictionary = g.get("main_story", {})
		ms["lore"] = {"note.grandpa_1": 1, "keepsake.kagura_bell": 1, "photo.12": 1}
		g["main_story"] = ms)
	check(s.main_story_status().keepsakes.size() == 2, "翻出来的神乐铃和空相框等着收进背包")
	run(s, "keepsake_take", {"lore_id": "keepsake.kagura_bell"})
	check(s._quantity("keepsake_kagura_bell") == 1 and s.main_story_status().keepsakes.size() == 1, "神乐铃收进背包")
	check(refused(s, "keepsake_take", {"lore_id": "keepsake.kagura_bell"}, "收过的不能再收") == "keepsake_taken", "每件只收一次")
	run(s, "keepsake_take", {"lore_id": "photo.12"})
	check(s._quantity("keepsake_photo_frame") == 1, "空相框也是摆件")


## 2026-11-13 教程与引导第二步：爷爷的窍门页定点给，奶奶的日记每季一页。
func test_tips_and_diary() -> void:
	for id in ["tip.grandpa.farm", Grandparents.TIP_NET, Grandparents.TIP_ROD, Grandparents.TIP_STONE, "tip.grandpa.trial", "tip.grandpa.gu", "tip.grandpa.fusion"] + Grandparents.DIARY:
		check(MainStory.LORE.has(id) and str(MainStory.LORE[id].text) != "", "%s 有文字" % id)
	check(Grandparents.REPAIR.get("ruin_01", []).has("tip.grandpa.trial") and Grandparents.REPAIR.get("ruin_03", []).has("tip.grandpa.gu") and Grandparents.REPAIR.get("ruin_04", []).has("tip.grandpa.fusion"), "修好山门、拜殿、本殿各给一页窍门")
	check(Grandparents.DIARY.all(func(id): return str(MainStory.LORE[id].kind) == "diary"), "四季日记 kind 是 diary")
	check(Grandparents.pages_owned({"tip.grandpa.farm": 1, "diary.spring": 1}) == 0, "窍门页、日记不算 24 页散页")
	var s = new_session()
	patch_game(s, func(g):
		var ms: Dictionary = g.get("main_story", {})
		ms["seen"] = {"opening": 1}
		g["main_story"] = ms)
	home(s)
	run(s, "sleep")
	check(s.main_story_status().read.has("diary.spring"), "开场看过以后睡一觉，当季（春）的日记补上")
	# 超自然虫的残页：没修好后山小祠不给；修好以后每天醒来一页
	for id in Grandparents.SPIRIT_HINTS: check(MainStory.LORE.has(id) and str(MainStory.LORE[id].text) != "", "%s 有文字" % id)
	var names := ["熔岩甲", "狐火甲", "洞穴萤", "霜蝶", "灯笼蛾", "月光天蚕蛾", "金蝉", "河童水虫", "雷兽蟋", "晶石蝎"]
	check(Grandparents.SPIRIT_HINTS.all(func(id): return names.all(func(n): return not str(MainStory.LORE[id].text).contains(n))), "残页不写虫的名字")
	check(not s.main_story_status().read.has(Grandparents.SPIRIT_HINTS[1]), "后山小祠没修好，不翻怪虫的残页")
	check(Grandparents.REPAIR.get(Grandparents.SPIRIT_RUIN, []) == [Grandparents.SPIRIT_HINTS[0]], "修好后山小祠给第一页")


func test_recipes_and_memories() -> void:
	var s = new_session()
	s._area = "home"; s.set_player_position(Vector2(s.seed_bag_spot()) * 16.0 + Vector2(8, 8))
	var bag = run(s, "seed_bag_open")
	var recipe: Array = bag.get("result", {}).get("grandparents", [])
	check(recipe.size() == 2 and str(recipe[0].id) == "grandma_recipe.ume_juice" and recipe[0].get("dish_name", "") == "梅子汁", "种子袋纸条背面是奶奶的梅子汁菜谱：%s" % str(recipe))
	check(recipe.any(func(r): return str(r.id) == "tip.grandpa.farm"), "种子袋里还夹着爷爷种地的窍门页")
	check(str(run(s, "grandma_recipe_learn", {"lore_id": "grandma_recipe.ume_juice"}).get("result", {}).get("learned_name", "")) == "梅子汁", "学会梅子汁")
	# 村民好感够了，聊天时讲起奶奶（一次聊天最多一段）。
	wishes_done(s, "npc.fujino_harue", [1, 3])
	until(s, 600)  # 2026-11-22 新稿春枝 7:00 起床，一早去找见不到
	if meet(s, "npc.fujino_harue"):
		# 2026-11-22 起要先看过对照表里讲同一件往事的那段好感剧情（春枝 2 心）。
		var early = run(s, "talk", {"npc_id": "npc.fujino_harue"})
		check(not early.get("result", {}).has("grandparents"), "没看过春枝 2 心剧情，先不讲往事")
		patch_game(s, func(g): g.social.npcs["npc.fujino_harue"].stories = [2]; g.village.stories.seen["npc.fujino_harue.heart_02"] = {"day": 1, "choices": []})
		var talk = run(s, "talk", {"npc_id": "npc.fujino_harue"})
		var ids: Array = talk.get("result", {}).get("grandparents", []).map(func(r): return str(r.id))
		check(ids == ["memory.fujino_harue_1", "grandma_recipe.red_bean_rice"], "看过春枝 2 心剧情后讲起廊下吃米饼，给红豆饭菜谱：%s" % str(ids))
		var again = run(s, "talk", {"npc_id": "npc.fujino_harue"})
		check(not again.get("result", {}).has("grandparents"), "讲过的不再讲；6 星那段还没到")
	else:
		check(false, "春枝这时候见得到")
	# 钟楼修好后，守一那段要先修好钟楼才讲。
	check(Grandparents.MEMORIES.any(func(r): return str(r[2]) == "memory.kuze_moriichi_3" and str(r[4]) == "ruin_07"), "守一说神乐铃要先修好钟楼")
	check(Grandparents.MEMORIES.any(func(r): return str(r[2]) == "memory.kurokawa_genzo_1" and str(r[4]) == "npc.kurokawa_genzo.heart_04" and "keepsake.net_frame" in r[3]), "源藏看过 4 心剧情后说铁框、给遗物")
	check(Grandparents.MEMORIES.all(func(r): return not str(r[4]).begins_with("npc.") or HeartEvents.event(str(r[4])).get("npc", "") == str(r[0])), "回忆的前置剧情都是本人的")
