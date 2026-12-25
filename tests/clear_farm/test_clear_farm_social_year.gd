extends "res://tests/clear_farm/social_loop_base.gd"
## 56 人社交闭环（2026-11-10，路线图 M1-06）之二：第一年的链实走。
## 56 人的 1 心心愿 → 2 心剧情 → 3 心心愿 → 4 心剧情一个个用真命令做完；剧情要走进那张图、季节天气星期时段对上才演。
## 头两天真聊天、真送礼（最爱的东西 +80）：第一天 56 人都到 1 心、做完 1 心心愿，第二天都到 2 心。为了不让这一组跑太久，
## 第三天起好感直接放到 3 心、4 心的门槛（天天聊天送礼要再磨一个多星期，磨的那套别的测试和整年试玩在走），3 心心愿照样真做。
## 走满第一年：2 心剧情 56 段都要演到；检查脚本（social_loop_audit.gd）算出第一年走得完整条链的人，4 心剧情也要在第一年里真演到；
## 其余的人 4 心剧情排在第二年（检查脚本查过两年里接得上）。
## 要交的东西直接放进背包（来源另由 test_clear_farm_item_sources 和检查脚本查）。日子、时刻、天气都自己算，不每天取整份视图。
const WorldClock = preload("res://core/world_clock.gd")
const WeatherCalendar = preload("res://runtime/weather_calendar.gd")
const TALK_DAYS := 2
const WISH3_DAY := 3
const ROUNDS := [540, 660, 780, 900, 1020, 1140, 1260]
var _gift_of: Dictionary = {}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	_started = Time.get_ticks_msec()
	test_first_year_chains()
	print("Clear farm social year: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_first_year_chains() -> void:
	# 只算链（整份检查在 test_clear_farm_social_loop 跑）。
	var s = new_session()
	# 天气随存档（2026-11-11）：剧情最早哪天能演、每天的天气都按这个存档自己的天气日历算。
	var weather_seed := int(JSON.parse_string(str(s._snapshot().clock)).config.seed)
	var audit = Audit.new()
	audit.use_weather_seed(weather_seed)
	var chain_late: Array = audit.compute_chain()
	check(audit.errors.is_empty() and audit.chain.size() == 56, "56 人的 2 心、4 心剧情两年里接得上")
	_begin(s)
	var ids: Array = Villagers.ids()
	var pearl := ItemNames.id("珍珠")
	check(pearl != "", "珍珠在物品表里（全村通用的最爱，拿来送礼）")
	# 每人送的礼：珍珠是全村通用的最爱；自己把珍珠定成别的档的人（松原莉央“价高不自动最爱”），送他（她）自己最爱的第一样。
	_gift_of = {}
	for id in ids:
		_gift_of[id] = pearl
		if Villagers.gift_tier(id, pearl) != "love":
			var mine: Dictionary = Villagers.gift_map(id)
			var loved: Array = mine.keys().filter(func(item): return str(mine[item]) == "love")
			loved.sort()
			check(not loved.is_empty(), "%s 有自己最爱的东西" % Villagers.name_of(id))
			if not loved.is_empty(): _gift_of[id] = str(loved[0])
	var all_events: Dictionary = HeartEvents.config().events
	var weather_clock = WorldClock.new()
	weather_clock.configure(WeatherCalendar.config(weather_seed))
	var rest := {}
	for id in ids: rest[id] = Villagers.person(id).get("rest", [])
	var played := {}
	var wish_done := {}
	var gift_week := {}
	var first: Dictionary = s.view()
	check(int(first.day) == 1 and int(first.minute) == 360 and str(first.weather) == weather_clock._weather_for(1), "新档春 1 日早上 6 点，天气和时钟算的一样")
	while _day <= Audit.YEAR_DAYS:
		var season: String = WorldClock.SEASONS[((_day - 1) / 28) % 4]
		var weather: String = weather_clock._weather_for(_day)
		var festival := Villagers.festival_on(season, (_day - 1) % 28 + 1)
		var npcs: Dictionary = s._snapshot().social.npcs
		var talked := {}
		var visiting := _day <= WISH3_DAY
		if _day == WISH3_DAY:
			# 第三天：好感放到 3 心的门槛（3 心心愿没做完只能到这儿），这一天见到人就做 3 心心愿。
			var bump := {}
			for id in ids: bump[id] = {"points": 300}
			_patch_social(s, bump)
			npcs = s._snapshot().social.npcs
		if visiting: _restock(s, _stock(ids, wish_done, pearl))
		for minute in range(360, 1321, 30):
			# 这一刻有没有该演的剧情（和会话同一套判断）；头几天白天每两小时还要走一圈见人。
			var due_spots := []
			for id in ids:
				var heart := SocialCore.next_story(npcs[id], _day, HeartEvents.waiting.bind(id, npcs))
				if heart == 0 or heart > 4: continue
				var t: Dictionary = all_events[HeartEvents.id_for(id, heart)].trigger
				if HeartEvents.matches(t, str(t.area), {"day": _day, "minute": minute, "season": season, "weather": weather, "festival": festival}, rest[id]):
					due_spots.append([str(t.area), Vector2(float(t.at[0]), float(t.at[1]))])
			var visit_now: bool = visiting and minute in ROUNDS
			if due_spots.is_empty() and not visit_now: continue
			_to_minute(s, minute)
			for spot in due_spots:
				goto(s, str(spot[0]), spot[1])
				for guard in 60:
					var due := str(s.story_due().get("event_id", ""))
					if due == "": break
					var done = run(s, "story_finish", {"event_id": due, "choices": [0]})
					check(str(done.get("result", {}).get("story", {}).get("event_id", "")) == due, "演完 " + due)
					played[due] = _day
			if visit_now: _visit_everyone(s, ids, talked, gift_week, wish_done, pearl, _day <= TALK_DAYS)
			npcs = s._snapshot().social.npcs
		if _day == TALK_DAYS:
			var short := []
			for id in ids:
				# 正好 200；春 2 日过生日的水泽奈绪礼物 ×3，直接到了 3 心的门槛。
				if int(npcs[id].points) < 200 or not wish_done.has(id + "|1"): short.append(Villagers.name_of(id))
			check(short.is_empty(), "头两天真聊天、真送礼，56 人都做完 1 心心愿、到了 2 心：" + str(short))
			_lap("头两天聊天送礼做 1 心心愿，已演 %d 段" % played.size())
		if _day == WISH3_DAY:
			var undone: Array = ids.filter(func(id): return not wish_done.has(str(id) + "|3")).map(func(id): return Villagers.name_of(str(id)))
			check(undone.is_empty(), "第三天 56 人的 3 心心愿都做完：" + str(undone))
			# 再放到 4 心（5 心心愿没做完最多到 500）。
			var bump := {}
			for id in ids: bump[id] = {"points": 400}
			_patch_social(s, bump)
			_lap("第三天做完 3 心心愿，已演 %d 段" % played.size())
		_next_day(s)
	_lap("第一年走完，演了 %d 段" % played.size())
	var last: Dictionary = s.view()
	check(int(last.day) == Audit.YEAR_DAYS + 1 and str(last.season) == "spring" and str(last.weather) == weather_clock._weather_for(_day), "走到第二年春 1 日")
	# 结果：2 心剧情 56 段都演到；检查脚本说第一年走得完整条链的，4 心也演到；其余的 4 心剧情正等着（第二年接上）。
	var missing := []
	var late := []
	var waiting := 0
	var final: Dictionary = s._snapshot().social.npcs
	for id in ids:
		if not played.has(HeartEvents.id_for(id, 2)): missing.append(Villagers.name_of(id))
		var day4 := int(played.get(HeartEvents.id_for(id, 4), 0))
		if int(audit.chain[id].first4) <= Audit.YEAR_DAYS:
			if day4 == 0: late.append("%s（算的最早第 %d 天）" % [Villagers.name_of(id), int(audit.chain[id].first4)])
		elif day4 == 0 and (SocialCore.next_story(final[id], _day, HeartEvents.waiting.bind(id, final)) == 4 or HeartEvents.waiting(4, id, final)): waiting += 1  # 等别人剧情（跨人前置）的也算在等
	check(missing.is_empty(), "56 人的 2 心剧情第一年都演到了：" + str(missing))
	check(late.is_empty(), "检查脚本算出第一年走得完的人，4 心剧情第一年里真演到了：" + str(late))
	var expect: int = 56 - chain_late.size()
	check(played.size() >= 56 + expect and waiting == 56 - expect, "第一年演了 %d 段（2 心 56 段加 4 心 %d 段），另有 %d 人的 4 心剧情等第二年" % [played.size(), played.size() - 56, waiting])
	check(s._snapshot().get("mail", {}).get("box", {}).size() > 0, "这一年里来信照常寄到，不挡心愿和剧情")


## 走一圈：没见过的人见一面、聊天、送礼、做开出来的 1 心和 3 心心愿。
func _visit_everyone(s, ids: Array, talked: Dictionary, gift_week: Dictionary, wish_done: Dictionary, pearl: String, chat: bool) -> void:
	for c in s.live_characters():
		var id := str(c.id)
		if talked.has(id) or not c.available or not c.get("visible", true): continue
		talked[id] = true
		_approach(s, c)
		if chat:
			var said = run(s, "talk", {"npc_id": id})
			check(str(said.get("result", {}).get("text", "")) != "", "%s 说了话" % c.name)
		# 送礼：每周两次，生日另算；送的都是对方最爱的东西。
		var week := (_day - 1) / 7
		if not gift_week.has(id) or int(gift_week[id][0]) != week: gift_week[id] = [week, 0]
		var birthday := Villagers.is_birthday(id, _day)
		if chat and (birthday or int(gift_week[id][1]) < 2):
			var given = run(s, "gift", {"npc_id": id, "item_id": str(_gift_of[id]), "quality": 0})
			var value: int = SocialCore.GIFT_VALUES["love"] * (3 if birthday else 1)
			check(int(given.get("result", {}).get("gain", 0)) == value and str(given.get("result", {}).get("tier", "")) == "love", "%s 收到最爱的礼物 +%d" % [c.name, value])
			if not birthday: gift_week[id][1] = int(gift_week[id][1]) + 1
		# 心愿一开就做：1 心交东西，3 心商量一句（黑川铃音 3 心照原件交草莓）。
		for star in [1, 3]:
			var n: Dictionary = _npc(s, id)
			if int(n.points) / 100 < star or star in n.wishes.map(func(w): return int(w)): continue
			if s.ledger.resource_snapshot().slots.size() > 40:
				_restock(s, _stock(ids, wish_done, pearl))
				_approach(s, c)
			# 2026-11-22 村民新稿的 1、3 心有约见类和到家类：要隔天赴约、等本人在家，真实流程在 test_clear_farm_wishes、
			# test_clear_farm_social_ties 里测；这里只走剧情链，直接记成做完（不发谢礼）。
			if str(Villagers.person(id).wishes[str(star)].kind) in ["meet", "home"]:
				var done_list: Array = n.wishes.duplicate()
				done_list.append(star)
				_patch_social(s, {id: {"wishes": done_list}})
				wish_done["%s|%d" % [id, star]] = _day
				continue
			var money := _money(s)
			var prize: Dictionary = Config.WISH_INFO[id][str(star)][1]
			var got = run(s, "wish_complete", {"npc_id": id, "star": star})
			check(got.get("ok", false) and _money(s) == money + int(prize.get("money", 0)), "%s %d 心心愿做完，谢礼到手" % [c.name, star])
			var need := _wish_need(id, star)
			for item in prize.get("items", {}): check(s._quantity(str(item)) >= int(prize.items[item]) - int(need.get(str(item), 0)), "%s %d 心谢礼里的东西进了背包" % [c.name, star])
			wish_done["%s|%d" % [id, star]] = _day


## 今天背包里备的：送礼的珍珠，加所有还没做的 1、3 心心愿要交的东西。
func _stock(ids: Array, wish_done: Dictionary, pearl: String) -> Array:
	var bundle := {}
	for id in ids:
		bundle[_gift_of[id]] = 99
		for star in [1, 3]:
			if wish_done.has("%s|%d" % [id, star]): continue
			var need := _wish_need(id, star)
			for item in need: bundle[item] = int(bundle.get(item, 0)) + int(need[item])
	return _slots_of(bundle)
