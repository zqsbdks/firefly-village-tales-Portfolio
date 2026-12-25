extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 四种心愿（2026-11-07）：交物、商量、约定、在家（tools/data/build_villagers.py 按原件标题分类，会话 wish_complete、wish_accept 核对）。
## 约定的那天村民会在约好的时段走去约好的地方；在家要对方正在家里。
## 2026-11-09 起交物心愿要交的东西、370 个谢礼定了正式的（开发定，tools/data/wish_content.py）：资料写名字，读的时候换成当前物品表的编号。
const Villagers = preload("res://runtime/villagers.gd")
const Config = preload("res://runtime/game_config.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_wish_data()
	test_wish_rewards()
	test_wish_talk_and_meet()
	test_wish_home()
	test_wish_give_acquisition()
	print("Clear farm wishes: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _patch_social(s, id: String, fields: Dictionary) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	for k in fields: doc.state.domains.game.social.npcs[id][k] = fields[k]
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "social fixture valid")
	s.ledger = candidate


func _at(s, id: String) -> Dictionary:
	for c in s.live_characters():
		if str(c.id) == id: return c
	return {}


func approach(s, id: String) -> void:
	var c := _at(s, id)
	goto(s, str(c.area), Vector2(c.position[0], c.position[1]))


func to_minute(s, minute: int) -> void:
	while int(s.view().minute) < minute:
		check(s.advance_time(10.0, false).ok, "advance clock")


func test_wish_data() -> void:
	var kinds := {}
	var bad := []
	for id in Villagers.ids():
		var wishes: Dictionary = Villagers.person(id).wishes
		for star in wishes:
			var w: Dictionary = wishes[star]
			var kind := str(w.kind)
			kinds[kind] = int(kinds.get(kind, 0)) + 1
			var need: Dictionary = Session.Config.social().npcs[id].wishes[str(star)]
			if kind == "give":
				if need.is_empty() or need.keys().any(func(item): return not Session.Config.items().has(str(item))): bad.append(id + " " + star)
			elif need != {"wish_" + kind: 1}: bad.append(id + " " + star + " needs")
			if kind == "meet" and Villagers.place(str(w.meet)).is_empty(): bad.append(id + " meet place")
	# 2026-11-22 村民新稿：类型和数量以 data/villager_text/wishes.json 为准（到家类按资料包 05 婚前也能做）。
	var draft: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/villager_text/wishes.json")).people
	var expected := {}
	for id in draft:
		for star in draft[id].wishes:
			var k := str(draft[id].wishes[star].kind)
			expected[k] = int(expected.get(k, 0)) + 1
			if str(Villagers.person(id).wishes[star].kind) != k: bad.append(id + " " + star + " kind")
	check(kinds == expected and kinds.values().reduce(func(a, b): return a + b, 0) == 370, "370 wishes in four kinds: " + str(kinds))
	check(bad.is_empty(), "wish needs and places resolve: " + str(bad.slice(0, 5)))
	# 不再是交 1 个木材、石头、纤维的占位：只有黑川铃音 1 心照原件交 1 块普通石头。
	var placeholder := []
	# 2026-11-10（路线图 M1-06）：1 心要交的换成贴合各人那件事的东西，仍然是开春就有、一年四季都有的——
	# 店里常年卖的（物品表带买价），或者随手捡得到的木石竹。
	var early := ["木材", "硬木", "石头", "纤维", "黏土", "竹子"]
	var late_early := []
	for id in Villagers.ids():
		for star in Villagers.person(id).wishes:
			if str(Villagers.person(id).wishes[star].kind) != "give": continue
			var need: Dictionary = Session.Config.social().npcs[id].wishes[str(star)]
			var total := 0
			for item in need: total += int(need[item])
			if total == 1 and need.keys()[0] in ["wood", "stone", "fiber"] and id != "npc.kurokawa_suzune": placeholder.append(id + " " + star)
			# 1 心是刚认识的时候：只要开局就弄得到的东西
			if int(star) == 1 and id != "npc.kurokawa_suzune" and need.keys().any(func(item): return not str(Session.Config.items()[item].name) in early and not Session.Catalog.item(str(item)).has("buy")): late_early.append(id + " " + str(need))
	check(placeholder.is_empty(), "no one-wood placeholder wishes left: " + str(placeholder))
	check(late_early.is_empty(), "1-heart wishes only ask for things one has from the start or can buy all year: " + str(late_early.slice(0, 3)))
	# 2026-11-11 主管定（文本检查第 2 条，甲方案）：原件标题“整理”“小小试验”的心愿目标是给建议、帮忙核对，台词和心愿信也在说建议，
	# 改回商量类、不交东西；交物只剩原件写明要东西的黑川铃音 6 个。
	var reverted := []
	for id in Villagers.ids():
		for star in Villagers.person(id).wishes:
			var w: Dictionary = Villagers.person(id).wishes[star]
			if (str(w.title).ends_with("·整理") or str(w.title).ends_with("·小小试验")) and str(w.kind) != "talk": reverted.append(id + " " + star)
	check(reverted.is_empty(), "“整理”“小小试验”的心愿都是商量类: " + str(reverted.slice(0, 3)))
	var suzune: Dictionary = Session.Config.social().npcs["npc.kurokawa_suzune"].wishes
	var want: Dictionary = draft["npc.kurokawa_suzune"].wishes["1"].needs[0]
	check(suzune["1"].keys() == [Villagers.item_by_name(str(want.keys()[0]))], "黑川铃音 1 心照新稿交东西: " + str(suzune["1"]))


## 谢仪：按心级的钱，交物的补上所交东西的价钱，外加一样对方本行的东西；几位店主照档案的旧角色心愿谢礼（2026-11-09）。
func test_wish_rewards() -> void:
	var base := {1: 150, 3: 250, 5: 400, 7: 600, 9: 800, 11: 1000, 13: 1200, 15: 1500, 17: 1800, 19: 2000}
	var low := []
	var empty := []
	for id in Villagers.ids():
		for star in Config.WISH_INFO[id]:
			var prize: Dictionary = Config.WISH_INFO[id][star][1]
			if int(prize.money) < int(base[int(star)]): low.append(id + " " + star)
			if prize.items.is_empty() and str(prize.get("note", "")) == "" and int(prize.money) < 1000: empty.append(id + " " + star)
	check(low.is_empty(), "every wish pays at least the money for its heart: " + str(low.slice(0, 3)))
	check(empty.size() <= 2, "almost every wish gives a thing of the villager's trade too: " + str(empty))
	var genzo: Dictionary = Config.WISH_INFO["npc.kurokawa_genzo"]
	check(str(genzo["1"][1].get("unlock", "")) == "tool_discount" and str(genzo["3"][1].get("unlock", "")) == "gold_tools" and int(genzo["9"][1].get("stamina", 0)) == 30, "黑川源藏's wishes carry the old smith's rewards (档案 §11, §16)")
	var tetsuo: Dictionary = Config.WISH_INFO["npc.morita_tetsuo"]
	check(str(tetsuo["3"][1].get("unlock", "")) == "house_lv2" and str(tetsuo["7"][1].get("unlock", "")) == "house_lv3" and int(tetsuo["1"][1].items.get("wood", 0)) == 100, "森田哲夫 opens the house upgrades and gives 100 wood")
	var sohei: Dictionary = Config.WISH_INFO["npc.fujino_sohei"]
	check(int(sohei["1"][1].money) == 500 and int(sohei["9"][1].money) == 5000 and sohei["3"][1].items.has("cherry_sapling"), "藤野宗平's wishes carry the old mayor's rewards")
	for key in Config.WISH_UNLOCKS:
		var row: Array = Config.WISH_UNLOCKS[key]
		check(str(Config.WISH_INFO[str(row[0])][str(row[1])][1].get("unlock", "")) == key, key + " is the reward of " + str(row))


func test_wish_talk_and_meet() -> void:
	var s = new_session()
	var id := "npc.fujino_sohei"
	_patch_social(s, id, {"points": 100, "wishes": []})
	to_minute(s, 600)
	approach(s, id)
	# 心愿谢礼（2026-11-09 正式：按心级的钱和一样东西）：商量类不交东西，只领谢礼。2026-11-22 新稿藤野宗平 1 心是商量类。
	check(str(Villagers.person(id).wishes["1"].kind) == "talk", "藤野宗平 1 心是商量类")
	var prize: Dictionary = Config.WISH_INFO[id]["1"][1]
	var gift: String = str(prize.items.keys()[0]) if not prize.items.is_empty() else ""
	var had: int = s._quantity(gift) if gift != "" else 0
	var money: int = int(s.view().money)
	run(s, "wish_complete", {"npc_id": id, "star": 1})
	check(1 in s.view().social[id].npc.wishes.map(func(w): return int(w)) and (gift == "" or s._quantity(gift) == had + int(prize.items[gift])) and int(s.view().money) == money + int(prize.money), "a talk wish is one reply, nothing handed in, the reward given")
	_patch_social(s, id, {"points": 900, "wishes": [1, 3, 5, 7]})
	approach(s, id)
	reject(s, "wish_complete", {"npc_id": id, "star": 9}, "no appointment yet")
	var accepted = run(s, "wish_accept", {"npc_id": id, "star": 9})
	var ap: Dictionary = accepted.result.appointment
	check(int(ap.day) == int(s.view().day) + 1 and str(ap.place) == "sakurazaka/公园" and int(ap.from) == 960, "meet tomorrow 16:00 at 樱坂公园")
	reject(s, "wish_accept", {"npc_id": id, "star": 9}, "already agreed")
	while int(s.view().day) < int(ap.day):
		home(s)
		run(s, "sleep")
	to_minute(s, 900)
	approach(s, id)
	reject(s, "wish_complete", {"npc_id": id, "star": 9}, "too early for the appointment")
	to_minute(s, 1000)
	var mayor := _at(s, id)
	check(str(mayor.location_id) == "sakurazaka/公园" and str(mayor.activity) == "赴约", "the mayor waits at the park: " + str(mayor.location_id))
	approach(s, id)
	run(s, "wish_complete", {"npc_id": id, "star": 9})
	check(9 in s.view().social[id].npc.wishes.map(func(w): return int(w)) and not s._snapshot().get("wish_appointments", {}).has(id), "met at the park, appointment cleared")
	var path: String = temp_root + "/wishes.json"
	check(s.save_game(path).ok, "save after the wishes")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.wish_appointments = {id: {"star": 9, "day": 2, "from": 960, "to": 1080, "place": "nowhere/空地"}}
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var bad: String = temp_root + "/wishes_bad.json"
	var f := FileAccess.open(bad, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok and not loaded.load_game(bad).ok, "appointments re-validate on load")


func test_wish_home() -> void:
	var s = new_session()
	var id := "npc.matsubara_haruto"
	for i in 4:
		home(s)
		run(s, "sleep")
	_patch_social(s, id, {"points": 1500, "wishes": [1, 3, 5, 7, 9, 11, 13], "relationship": "married", "proposal_day": 1, "wedding_day": 4})
	to_minute(s, 720)
	approach(s, id)
	check(str(_at(s, id).area) == "room_grocery", "the spouse works at the grocery at noon")
	reject(s, "wish_complete", {"npc_id": id, "star": 15}, "a home wish waits until he is home")
	to_minute(s, 1260)
	check(str(_at(s, id).area) == "home", "in the evening he is home")
	approach(s, id)
	run(s, "wish_complete", {"npc_id": id, "star": 15})
	check(15 in s.view().social[id].npc.wishes.map(func(w): return int(w)), "the home wish is done at home")


## 交物心愿的获得记录（2026-11-09 整年自动试玩查出交的和谢礼同一种时报 invalid_acquisition_outcome，修成按净增核对）：
## 2026-11-11 “整理”“小小试验”改回商量后，交物只剩黑川铃音原件的 6 个，没有交的和谢礼同一种的了；
## 用她 1 心（交石头）核对：东西按“交出、拿回”净算，存档读回来重核通过；交的和谢礼同一种时才在结果里记交出数量（会话 _spent_also_received），
## 那时记错数量照样拒绝——现在的数据里没有这种心愿了，这两条只在数据里又出现时才查。
func test_wish_give_acquisition() -> void:
	var s = new_session()
	var id := "npc.kurokawa_suzune"
	var need: Dictionary = Config.social().npcs[id].wishes["1"]
	var prize: Dictionary = Config.WISH_INFO[id]["1"][1]
	check(need.size() == 1, "黑川铃音 1 心交一样东西: " + str(need))
	var item: String = str(need.keys()[0])
	fixture_resources(s, int(s.view().money), [{"id": item, "quantity": int(need[item]), "quality": 0}])
	_patch_social(s, id, {"points": 100})
	to_minute(s, 600)
	approach(s, id)
	var before: int = s._quantity(item)
	var r: Dictionary = run(s, "wish_complete", {"npc_id": id, "star": 1})
	check(r.get("ok", false) and s._quantity(item) == before - int(need[item]) + int(prize.items.get(item, 0)), "交物心愿能完成，东西按交出、拿回净算: " + str(r.get("error", "")))
	var same: bool = prize.items.has(item)
	check(r.get("result", {}).get("acquisition_spent", []) == ([{"id": item, "quantity": int(need[item])}] if same else []), "交的和谢礼同一种时才记交出数量")
	var path: String = temp_root + "/give_wish.json"
	check(s.save_game(path).get("ok", false), "完成后存档")
	var t = Session.new()
	t.configure_map("clear_farm")
	t.autosave_path = temp_root + "/give_wish_auto.json"
	check(t.load_game(path).get("ok", false), "读档时重核这条心愿的获得记录也通过")
	# 核对仍然严格：记的交出数量对不上照样拒绝
	if not same: return
	var forged: Dictionary = r.get("result", {}).duplicate(true)
	forged.acquisition_spent = [{"id": item, "quantity": int(need[item]) + 1}]
	check(not s._acquisition_source_matches(forged, s._save_id, s._acquisition(), int(r.request_seq), s._snapshot().fishing_state), "记的交出数量对不上就拒绝")
