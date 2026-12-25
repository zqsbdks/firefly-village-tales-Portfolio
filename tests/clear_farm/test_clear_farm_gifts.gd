extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 生日、礼物喜好、配偶送礼（开发定，用户 2026-11-09 授权；资料 tools/data/villager_gifts.py → config/villagers.json）：
## 56 人生日各不相同、错开节日和春 1 日、每季 14 人；五档喜好写新物品总表里的名字，按名字换编号，找不到的按类别规则兜底；
## 每人每天送一次、每周两次，生日那天另送一次（×3，不占每周次数）；生日那天第一次说话说生日的话；生日前一天村务所来信；
## 婚后大约每 7 天配偶留一样自己那几样里的东西。心愿奖励归委托与解锁那一步（核对在 test_clear_farm_wishes）。
const Villagers = preload("res://runtime/villagers.gd")
const Config = preload("res://runtime/game_config.gd")
const NAO := "npc.mizusawa_nao"  # 水泽奈绪，生日春 2 日


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_gift_data()
	test_gift_reaction_lines()
	test_gift_session()
	test_birthday_session()
	print("Clear farm gifts: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_gift_data() -> void:
	var festival_days = {}
	for id in Villagers.config().festivals:
		var f = Villagers.festival(id)
		festival_days[["spring", "summer", "autumn", "winter"].find(str(f.season)) * 28 + int(f.day)] = true
	var names = {}
	var table = JSON.parse_string(FileAccess.get_file_as_string("res://config/items_v2.json"))
	for key in table.items: names[str(table.items[key].name)] = true
	var rules = Villagers.gift_rules()
	check(rules.get("categories", {}).has("料理") and rules.get("universal", {}).get("love", []).size() >= 3 and "垃圾" in rules.get("universal", {}).get("categories", {}).get("hate", []), "gift rules carry categories and village-wide tastes")
	# 新装饰小件（2026-11-10）：D01～D06 能送，几位村民喜欢；家具和别的装饰照旧不能送。
	check(Villagers.giftable("decor_d03") and Villagers.gift_tier("npc.saegusa_wataru", "decor_d03") == "love" and Villagers.gift_tier("npc.mizusawa_nao", "decor_d05") == "love", "the glass bookend and table runner are favorites")
	check(Villagers.gift_tier(Villagers.id_by_name("森田文枝"), "decor_d01") == "like" and Villagers.gift_tier(Villagers.id_by_name("织部沙耶"), "decor_d06") == "like", "a few villagers like the small decorations")
	check(not Villagers.giftable("furn_f01_01") and not Villagers.giftable("decor_d25"), "furniture and the other decorations are not gifts")
	var values = {}
	for tier in rules.get("values", {}): values[tier] = int(rules.values[tier])
	check(values == Villagers.Social.GIFT_VALUES and float(rules.get("birthday_multiplier", 0)) == Villagers.Social.BIRTHDAY_MULTIPLIER and int(rules.get("per_week", 0)) == Villagers.Social.GIFTS_PER_WEEK, "the written gift values match the friendship core")
	var seen = {}
	var per_season = [0, 0, 0, 0]
	for id in Villagers.ids():
		var p = Villagers.person(id)
		var day = int(p.get("birthday", 0))
		check(day >= 2 and day <= 112 and not festival_days.has(day) and not seen.has(day), "%s has a birthday of their own off festival days" % p.name)
		seen[day] = true
		per_season[(day - 1) / 28] += 1
		var g: Dictionary = Villagers.gifts(id)
		for tier in ["love", "like", "dislike", "hate"]:
			check(not g.get(tier, []).is_empty() or not g.get("categories", {}).get(tier, []).is_empty(), "%s has a %s tier" % [p.name, tier])
		var named = []
		for tier in ["love", "like", "neutral", "dislike", "hate"]: named.append_array(g.get(tier, []))
		check(named.all(func(n): return names.has(str(n))) and g.get("love", []).size() >= 4, "%s's tastes name things from the new item table" % p.name)
		check(str(g.get("status", "")).begins_with("开发定"), "%s's tastes are marked as a development decision" % p.name)
		check(Config.social().npcs[id].birthday_enabled and Config.social().npcs[id].preferences is Dictionary, "the friendship core knows %s's tastes and birthday" % p.name)
		if Villagers.romance(id):
			var spouse: Array = p.get("spouse_gifts", [])
			check(spouse.size() >= 3 and spouse.all(func(n): return names.has(str(n))) and not Villagers.spouse_gift_items(id).is_empty(), "%s has things to leave as a spouse" % p.name)
		else:
			check(not p.has("spouse_gifts"), "%s never leaves spouse gifts" % p.name)
	check(per_season == [14, 14, 14, 14], "fourteen birthdays a season %s" % str(per_season))
	check(Villagers.birthday_text("npc.hayase_itsuki").begins_with("夏") and Villagers.birthday_text("npc.tadokoro_jin").begins_with("夏"), "the two birthdays in summer heart events fall in summer")
	check(Villagers.birthday_text("npc.fujino_sohei") == "冬 27 日" and Villagers.birthday_text(NAO) == "春 2 日", "birthdays read as season and day")
	# 名字对得上就按点名定档，对不上按类别，再看全村通用。
	check(Villagers.gift_tier("npc.matsubara_yota", Villagers.item_by_name("苦瓜")) == "hate" and Villagers.gift_tier("npc.matsubara_yota", Villagers.item_by_name("弹珠汽水")) == "love", "a child loves marble soda and hates bitter melon")
	check(Villagers.gift_tier("npc.kurokawa_genzo", Villagers.item_by_name("煤")) == "love" and Villagers.gift_tier("npc.tadokoro_jin", Villagers.item_by_name("腌菜")) == "love", "the smith loves coal, the farmer loves pickles")
	check(Villagers.gift_tier("npc.asakura_masaomi", Villagers.item_by_name("关东煮")) == "like" and Villagers.gift_tier("npc.asakura_masaomi", Villagers.item_by_name("石头")) == "dislike", "village-wide: dishes are liked, raw materials disliked")
	check(Villagers.gift_tier("npc.hayase_seiichi", Villagers.item_by_name("石头")) == "like", "a forester's own taste for materials beats the village-wide dislike")
	check(Villagers.gift_tier("npc.asakura_masaomi", "hoe") == "neutral" and not Villagers.giftable("hoe") and Villagers.giftable(Villagers.item_by_name("关东煮")), "tools are not gifts, dishes are")
	var preferences: Dictionary = Config.social().npcs["npc.kurokawa_genzo"].preferences
	check(preferences.get(Villagers.item_by_name("煤"), "") == "love" and Config.social().universal.get(Villagers.item_by_name("关东煮"), "") == "like", "the friendship core gets personal and village-wide tables")


## 物品表里第一件这人觉得是这一档、能送的东西。
## 送礼反应补词（2026-11-11，开发定·暂定）：每人每档至少 3 句轮着说；点礼物名的句子（{item}）只在最爱、喜欢两档，每人这两档各有一句。
func test_gift_reaction_lines() -> void:
	var Dialogue = preload("res://runtime/npc_dialogue.gd")
	var thin := []
	var misplaced := []
	var unnamed := []
	for id in Villagers.ids():
		var by_tier := {}
		var named := {}
		for e in Dialogue.entries(id):
			if str(e.category) != "gift" or not e.conditions.has("gift_tier") or not e.get("enabled", true): continue
			var tier := str(e.conditions.gift_tier)
			by_tier[tier] = int(by_tier.get(tier, 0)) + 1
			if "{item}" in "".join(e.text):
				named[tier] = true
				if not tier in ["love", "like"]: misplaced.append(str(e.id))
		for tier in ["love", "like", "neutral", "dislike", "hate"]:
			if int(by_tier.get(tier, 0)) < 3: thin.append(id + " " + tier)
		if not named.has("love") or not named.has("like"): unnamed.append(id)
	check(thin.is_empty(), "每人每档至少 3 句送礼反应: " + str(thin.slice(0, 3)))
	check(misplaced.is_empty(), "点礼物名的句子只在最爱、喜欢两档: " + str(misplaced.slice(0, 3)))
	check(unnamed.is_empty(), "每人最爱、喜欢两档各有一句点礼物名的: " + str(unnamed.slice(0, 3)))


func _item_with(s, id: String, tier: String) -> String:
	var keys = Config.items().keys()
	keys.sort()
	for item in keys:
		if s._gift_allowed(item) and not str(item).begins_with("mutant_") and Villagers.gift_tier(id, str(item)) == tier: return str(item)
	return ""


func _who(s, id: String) -> Dictionary:
	for c in s.live_characters():
		if c.id == id: return c
	return {}


func test_gift_session() -> void:
	# 2026-11-10 固定测试身份：配偶留东西按存档号每天掷一次（约 1/7），随机存档号约 0.65% 59 天里不到 3 次（规则允许，不改），
	# 原来最后一条会偶发失败。这个身份 59 天留 9 次（期望约 8.4）；改了配偶送礼规则后如果次数不在范围里，换一个场景名（fixture_seed）再挑。
	var fixed = FixedSession.new()
	fixed.fixture_seed = "clear_farm_gifts_married"
	var s = new_session(fixed)
	var fp: String = s._save_fingerprint()
	check(fp == CURRENT_FINGERPRINT, "the save fingerprint is the current one (%s)" % fp)
	while int(s.view().minute) < 600: s.advance_time(10.0, false)
	var sohei := "npc.fujino_sohei"
	var like := _item_with(s, sohei, "like")
	var plain := _item_with(s, sohei, "neutral")
	check(like != "" and plain != "", "the mayor likes something and finds something plain (%s, %s)" % [like, plain])
	fixture_resources(s, 500, [{"id": like, "quantity": 1, "quality": 0}, {"id": plain, "quantity": 1, "quality": 0}])
	var m = mayor(s)
	goto(s, str(m.area), Vector2(m.position[0], m.position[1]))
	check(s.gift_candidates(sohei).available, "the mayor can take a gift")
	var given = run(s, "gift", {"npc_id": sohei, "item_id": like, "quality": 0})
	check(int(given.result.gain) == 45 and str(given.result.get("tier", "")) == "like" and not given.result.birthday, "something the mayor likes gives +45")
	check(str(given.result.get("text", "")) != "" and not str(given.result.text).contains("{"), "送礼时说的话里占位符都换掉了: " + str(given.result.get("text", "")))
	var again = s.command("gift", {"npc_id": sohei, "item_id": plain, "quality": 0})
	check(not again.get("ok", false) and str(again.get("error", "")) == "gift_daily_limit" and s.gift_candidates(sohei).blocked_reason == "gift_daily_limit", "one gift a day")
	# 送过的礼物（2026-11-11 主管定，手账用的接口）：记下送过什么、现在哪一档；没送成的不记；存读档保留，坏数据读档拒绝。
	var given_log: Dictionary = s.gift_log(sohei)
	check(given_log.ok and given_log.gifts.size() == 1 and str(given_log.gifts[0].item_id) == like and str(given_log.gifts[0].tier) == "like" and str(given_log.gifts[0].tier_name) == "喜欢" and int(given_log.gifts[0].day) == int(s.view().day) and int(given_log.tiers.get("like", 0)) == 1, "the notebook can list what the mayor got and how he took it")
	check(s.gift_log("npc.asakura_nao").gifts.is_empty() and not s.gift_log("nobody").ok, "nothing given to others; unknown villagers are refused")
	var log_path: String = temp_root + "/gift_log.json"
	check(s.save_game(log_path).ok, "save with a gift log")
	var reloaded = Session.new()
	reloaded.configure_map("clear_farm")
	check(reloaded.load_game(log_path).ok and reloaded.gift_log(sohei).gifts.size() == 1, "the gift log survives a reload")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(log_path))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.gift_log[sohei][like] = 0
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var bad_path: String = temp_root + "/gift_log_bad.json"
	var bad_file := FileAccess.open(bad_path, FileAccess.WRITE)
	bad_file.store_string(JSON.stringify(envelope))
	bad_file.close()
	var refuse = Session.new()
	refuse.configure_map("clear_farm")
	check(not refuse.load_game(bad_path).get("ok", true), "a broken gift log is refused")
	var snap = s._snapshot()
	var d = s._domains(snap)
	var birthday = int(Villagers.person(sohei).birthday)
	var letters = s._letters_delivered(snap, d, birthday - 1)
	check(letters.any(func(l): return str(l.id) == "birthday_%s_y1" % sohei and str(l.sender) == "村务所"), "the village office writes the day before the mayor's birthday")
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game["mail"] = {"box": {}, "open": {}, "rel": {"npc.kuze_kozumi": ["married", 1]}}
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "married to 小澄 (fixture)")
	s.ledger = candidate
	snap = s._snapshot()
	var gifts = s._letters_delivered(snap, s._domains(snap), 60).filter(func(l): return str(l.id).begins_with("spouse_gift_"))
	var hers = Villagers.spouse_gift_items("npc.kuze_kozumi")
	check(gifts.size() >= 3 and gifts.size() <= 20 and gifts.all(func(l): return str(l.attachments.keys()[0]) in hers and str(l.body).begins_with(Villagers.item_name(str(l.attachments.keys()[0])))), "the spouse sometimes leaves one of her own things (%d in 59 days)" % gifts.size())


## 水泽奈绪春 2 日生日：前一天来信；那天第一次说话说生日的话（不占三段），送礼 ×3、不占每周两次，当天只能送一次；
## 这一周平常日子照样只能送两次（第 1、3 天），第 4 天被每周两次挡住。
func test_birthday_session() -> void:
	var s = new_session()
	var snap = s._snapshot()
	check(s._letters_delivered(snap, s._domains(snap), 1).any(func(l): return str(l.id) == "birthday_%s_y1" % NAO), "day one brings the reminder for 奈绪's birthday tomorrow")
	while int(s.view().minute) < 600: s.advance_time(10.0, false)
	var nao = _who(s, NAO)
	goto(s, str(nao.area), Vector2(nao.position[0], nao.position[1]))
	check(str(run(s, "talk", {"npc_id": NAO}).result.dialogue_key) == "first", "meet 奈绪 on day one")
	var like := _item_with(s, NAO, "like")
	# 这里过夜是熬到深夜算晕倒，每晚随机丢 3 格各 1 个（按存档号挑，每局不同），三晚最多丢 3 个，所以多给几个。
	fixture_resources(s, 500, [{"id": like, "quantity": 8, "quality": 0}])
	var plain_day = run(s, "gift", {"npc_id": NAO, "item_id": like, "quality": 0})
	check(int(plain_day.result.gain) == 45 and not plain_day.result.birthday, "an ordinary day: +45")
	_visit(s, 2)
	var hello = run(s, "talk", {"npc_id": NAO}).result
	# 2026-11-22 村民新稿的生日话不一定写“生日”两字（生辰、又大一岁），按是不是生日类台词核对。
	check(str(hello.dialogue_key) == "birthday" and preload("res://runtime/npc_dialogue.gd").entries(NAO).any(func(e): return str(e.id) == str(hello.line_id) and str(e.category) == "birthday"), "on her birthday the first words are about it: " + str(hello.text))
	check(str(run(s, "talk", {"npc_id": NAO}).result.dialogue_key) == "slot1", "the birthday words do not use up a talk slot")
	var cake = run(s, "gift", {"npc_id": NAO, "item_id": like, "quality": 0})
	check(cake.result.birthday and int(cake.result.gain) == 135 and str(cake.result.tier) == "like", "a liked birthday gift triples to +135")
	var social = s.ledger.domain_snapshot("game").social.npcs[NAO]
	check(int(social.gift_count) == 1 and int(social.gift_day) == 2, "the birthday gift leaves the week's count at one")
	var twice = s.command("gift", {"npc_id": NAO, "item_id": like, "quality": 0})
	check(not twice.get("ok", false) and str(twice.get("error", "")) == "gift_daily_limit", "still one gift on the birthday")
	_visit(s, 3)
	check(int(run(s, "gift", {"npc_id": NAO, "item_id": like, "quality": 0}).result.gain) == 45, "the week's second ordinary gift")
	_visit(s, 4)
	check(s.gift_candidates(NAO).blocked_reason == "gift_weekly_limit" and str(s.command("gift", {"npc_id": NAO, "item_id": like, "quality": 0}).get("error", "")) == "gift_weekly_limit", "two ordinary gifts a week")


## 到第几天上午 10 点，走到奈绪跟前。
func _visit(s, day: int) -> void:
	while int(s.view().day) < day: check(s.advance_time(1200.0, false).ok, "advance to day %d" % day)
	while int(s.view().minute) < 600: s.advance_time(10.0, false)
	var nao = _who(s, NAO)
	goto(s, str(nao.area), Vector2(nao.position[0], nao.position[1]))
