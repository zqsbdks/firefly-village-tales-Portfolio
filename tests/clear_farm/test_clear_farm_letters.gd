extends "res://tests/clear_farm/test_clear_farm_festival.gd"
## 档案 §20 mailbox: dated, seasonal, event and reminder letters; attachments claimed once.

func ids(s) -> Array:
	return s.letters_status().letters.map(func(l): return l.id)

func test_letters() -> void:
	var s=new_session()
	# 村民生日（2026-11-09 开发定）：春 2 日生日的人（水泽奈绪）第 1 天就有村务所的生日提醒。
	var tomorrow=s.Village.ids().filter(func(n): return int(s.Village.person(n).birthday)==2)
	check(tomorrow.size()==1 and ids(s)==["birthday_%s_y1" % tomorrow[0],"ahu_intro"] and int(s.letters_status().unread)==2,"day 1 brings 榊怜司's letter and the reminder for tomorrow's birthday")
	goto(s,"farm",Vector2(1000,712))
	reject(s,"letter_read",{"letter_id":"ahu_intro"},"mailbox is at home")
	home(s)
	reject(s,"letter_read",{"letter_id":"mayor_welcome"},"tomorrow's letter not delivered yet")
	run(s,"letter_read",{"letter_id":"ahu_intro"})
	reject(s,"letter_read",{"letter_id":"ahu_intro"},"a letter opens once")
	to_day(s,2)
	home(s)
	var seeds=s._quantity("turnip_seed")
	var opened=run(s,"letter_read",{"letter_id":"mayor_welcome"})
	check(s._quantity("turnip_seed")==seeds+10 and opened.result.letter.title==str(preload("res://runtime/npc_mail.gd").system_template("mayor_welcome").get("subject","欢迎来到流萤村")),"welcome letter brings turnip seeds x10")
	to_day(s,12)
	var got=ids(s)
	# 2026-11-07 起节日是原件 V1.4 的 10 场，春巡回马戏团在春 8，前一天村务所来信提醒。
	for id in ["mira_hours","priest_welcome","festival_spring_circus_y1"]: check(got.has(id),"delivered "+id)
	check(not got.has("ahu_summer_y1"),"seasonal letter waits for summer")
	check(s.save_game(temp_root+"/letters.json").ok,"save with read letters")
	var again=Session.new()
	again.configure_map("clear_farm")
	check(again.load_game(temp_root+"/letters.json").ok and again.letters_status().letters.filter(func(l): return l.read).size()==2,"read letters persist")
	to_day(s,29)
	check(ids(s).has("ahu_summer_y1"),"summer letter on summer 1")
	# 村民的生日原件没给，2026-11-07 开发侧暂定（tools/data/build_villagers.py），生日前一天村务所来信提醒。
	to_day(s,28*2+21)
	var due=s.Village.ids().filter(func(n): return int(s.Village.person(n).birthday)<=28*2+22)
	check(ids(s).filter(func(id): return str(id).begins_with("birthday_")).size()==due.size(),"a reminder the day before each birthday so far")

## 开局与玩法解锁的来信（2026-11-12）：第 1 天榊怜司叫玩家明天起去拿捕虫网，第 2 天滨野庄吉叫去拿钓竿，
## 第一次收获作物的第二天松原莉央来信教做菜，旧矿改由黑川源藏当面说、不再来信（2026-11-13）。
func test_opening_letters() -> void:
	var L = preload("res://runtime/game_letters.gd")
	var by_id := {}
	for l in L.delivered(8, {"events": {"first_harvest": 5}}, {}): by_id[str(l.id)] = l
	check(by_id.has("ahu_intro") and str(by_id.ahu_intro.get("body", "")).contains("明天") and str(by_id.ahu_intro.body).contains("网") and not str(by_id.ahu_intro.body).contains("10:00"), "第 1 天的信教捉虫、说今天店休明天再说（第 2 天另有领网信），不写开门时间")
	check(by_id.has("hamano_rod") and int(by_id.hamano_rod.day) == 2 and str(by_id.hamano_rod.sender) == "滨野庄吉" and str(by_id.hamano_rod.body).contains("渔具摊") and ["领","竿","晴","雾","风","周六","过节"].all(func(word): return str(by_id.hamano_rod.body).contains(word)) and by_id.hamano_rod.attachments.is_empty(), "第 2 天滨野庄吉来信交代可领竿的天气和日期，仍由他在柜台当面交付")
	check(by_id.has("matsubara_cooking") and int(by_id.matsubara_cooking.day) == 5 and str(by_id.matsubara_cooking.body).contains("灶台"), "第一次收获的第二天松原莉央来信教做菜")
	check(int(by_id.get("matsubara_cooking", {}).get("attachments", {}).get("recipe_food_09_5", 0)) == 1, "料理信附一张可乐饼菜谱")
	check(not by_id.has("laotie_note"), "黑川源藏不再来信说旧矿（改成第一次进铁匠铺当面说，2026-11-13）")
	check(L.delivered(8, {"events": {}}, {}).all(func(l): return str(l.id) != "matsubara_cooking"), "没收获过就没有料理信")
	# 2026-11-13 村民提示台词（和手记“想做的事”编号表对齐）：八句都在文本表，谁说对得上，说过的不再说
	var H = preload("res://runtime/villager_hints.gd")
	for id in H.SPEAKERS: check(H.line(id) != "" and not H.line(id).contains("hint."), "提示台词 %s 在文本表里" % id)
	check(H.pick("npc.sakaki_reiji", ["bug_tools", "breeding"], {}) == "bug_tools" and H.pick("npc.sakaki_reiji", ["bug_tools", "breeding"], {"bug_tools": 3}) == "breeding", "榊怜司先说找虫的门路，说过再说配对")
	check(H.pick("npc.hamano_shokichi", ["pet"], {}) == "", "条件没成立或不归他说的不说")
	var s = new_session()
	var crop: String = str(s.Config.crops().keys()[0])
	var d := {}
	s._festival_record_harvested(d, "harvest", {"items": [{"id": crop, "quality": 0}]}, 7)
	s._festival_record_harvested(d, "harvest", {"items": [{"id": crop, "quality": 1}]}, 9)
	check(int(d.get("first_harvest_day", 0)) == 7 and s._first_harvest_day(d) == 7, "记下第一次收获的日子，之后不改")
	check(s._first_harvest_day({"festival_harvested": {crop: {"0": 4, "1": 3}}}) == 3 and s._first_harvest_day({}) == 0, "旧档没记的取收获来源里最早的那天")

## 第 2 天榊怜司来信请玩家去斗虫用品店领捕虫网（用户 2026-11-13 要求新增，非原件）。
func test_net_hint_letter() -> void:
	var L = preload("res://runtime/game_letters.gd")
	var Loc = preload("res://runtime/localization.gd")
	var pick := func(facts: Dictionary) -> Dictionary:
		for l in L.delivered(3, facts, {}):
			if str(l.id) == "ahu_net": return l
		return {}
	var hint: Dictionary = pick.call({"net_day": 0})
	check(int(hint.get("day", 0)) == 2 and str(hint.get("sender", "")) == "榊怜司", "没网的第 2 天早上榊怜司来信")
	var body := str(hint.get("body", ""))
	check(body == Loc.t("mail.ahu_net.body") and str(hint.title) == Loc.t("mail.ahu_net.subject") and not body.begins_with("【"), "信的标题、正文取自文本表 mail.json")
	check(body.contains("商店街") and body.contains("十点") and body.contains("周一休息") and body.contains("网"), "信里写了店在哪、几点开、哪天休、去领网")
	check(pick.call({"net_day": 1}).is_empty(), "第 2 天以前就有网的（老存档开局自带）不来信")
	check(not pick.call({"net_day": 2}).is_empty() and not pick.call({"net_day": 5}).is_empty(), "第 2 天当天或以后才领网的，第 2 天早上照样有信")
	check(not pick.call({"net_day": 1, "read": {"ahu_net": 2}}).is_empty(), "读过的信不会因为后来有了网就消失")
	var s = new_session()
	var has_net: bool = s._quantity("net") > 0
	to_day(s, 2)
	check(ids(s).has("ahu_net") != has_net, "会话里按背包有没有网决定来不来信（有网：%s）" % str(has_net))

func _slow_delivered(L, day: int, facts: Dictionary, birthdays: Dictionary) -> Array:
	var out = []
	for d in range(1, day + 1):
		var season: String = L.SEASONS[((d - 1) / 28) % 4]
		var date: int = (d - 1) % 28 + 1
		var year: int = (d - 1) / 112 + 1
		for row in L.LETTERS:
			match row[3]:
				"day":
					if d == int(row[4]): out.append(L._letter(row[0], d, row[1], row[2], row[5], str(row[6]) if row.size() > 6 else ""))
				"season":
					if date == 1 and season == row[4]: out.append(L._letter("%s_y%d" % [row[0], year], d, row[1], row[2], row[5]))
				"event":
					if int(facts.get("events", {}).get(row[4], 0)) == d: out.append(L._letter(row[0], d, row[1], row[2], row[5], str(row[6]) if row.size() > 6 else ""))
		for fid in L.Village.config().get("festivals", {}):
			var f: Dictionary = L.Village.festival(fid)
			if L.PREP.has(fid) and str(f.season) == season and date == int(f.day) - L.PREP_DAYS:
				out.append(L._festival_prep_letter(str(fid), d, year, facts.get("venue_state")))
			if str(f.season) == season and date == int(f.day) - 1:
				out.append(L._festival_letter(str(fid), d, year, facts.get("venue_state")))
			elif str(f.season) == season and date == int(f.day):
				var moved: Dictionary = L._festival_change_letter(str(fid), d, year, facts.get("venue_state"))
				if not moved.is_empty(): out.append(moved)
		if d == L.NET_HINT_DAY and L._net_hint_due(facts):
			out.append(L._net_hint_letter(d))
		for npc in birthdays:
			if (d - 1) % 112 + 1 == int(birthdays[npc][0]) - 1:
				out.append(L._letter("birthday_%s_y%d" % [npc, year], d, "村务所", "明天是%s的生日" % birthdays[npc][1], {}))
	for row in L.LETTERS:
		if row[3] != "stars": continue
		var who: Array = row[4][0] if row[4][0] is Array else [row[4][0]]
		if who.any(func(n): return int(facts.get("stars", {}).get(n, 0)) >= int(row[4][1])):
			out.append(L._letter(row[0], day, row[1], row[2], row[5], str(row[6]) if row.size() > 6 else ""))
	var got: Dictionary = facts.get("achievements", {}) if facts.get("achievements", {}) is Dictionary else {}
	var rows := []
	for id in got: rows.append([int(got[id]) + 1, str(id)])
	rows.sort()
	for r in rows:
		if int(r[0]) <= day:
			var l: Dictionary = L._achievement_letter(str(r[1]), int(r[0]))
			if not l.is_empty(): out.append(l)
	return out

func test_delivered_day_index_equivalence() -> void:
	var L = preload("res://runtime/game_letters.gd")
	var s = new_session()
	var bdays: Dictionary = s._birthday_letters()
	var facts := {
		"events": {"first_harvest": 5, "ruin_02_restored": 42},
		"net_day": 0,
		"stars": {str(s.Village.ids()[0]): 5},
		"achievements": {"first_harvest": 4},
		"venue_state": func(on: int) -> Array: return [2 if on >= 50 else 0, ["clear_farm"]],
	}
	for day in [1, 2, 15, 112, 280]:
		var fast_json := JSON.stringify(L.delivered(day, facts, bdays))
		var slow_json := JSON.stringify(_slow_delivered(L, day, facts, bdays))
		check(fast_json == slow_json, "Letters.delivered(%d) matches sequential reference exactly" % day)

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_letters()
	test_opening_letters()
	test_net_hint_letter()
	test_delivered_day_index_equivalence()
	print("Clear farm letters: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
