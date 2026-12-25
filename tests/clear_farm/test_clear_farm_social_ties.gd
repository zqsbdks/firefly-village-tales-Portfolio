extends "res://tests/clear_farm/social_loop_base.gd"
## 56 人社交闭环（2026-11-10，路线图 M1-06）之二：约定、在家、婚恋、节日之间不互相卡死。链的实走在 test_clear_farm_social_loop。
## 一、约定：55 个 9 心约定在节日前一天答应，约在节日过后那天，节日当天没人去赴约，到时候人都在约好的地方；
##    18 位可婚对象交往后的 11 心约定（商店街广场）同样赴得成。
## 二、婚后：求婚后第三天的婚礼正好撞上节日，照样结婚、配偶照样过节、散场回农场的家；
##    18 位配偶逐个查“在家”心愿（15、19 心）晚上在家做得成、17 心约定（看海的长椅）赴得了。黑川铃音这几个心愿原件另写（交东西、试扣子），照做。


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	_started = Time.get_ticks_msec()
	test_appointment_route()
	test_meetings()
	_lap("约定")
	test_married_life()
	_lap("婚后")
	print("Clear farm social ties: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## 三枝航周二从片山家回家再赴约，室内重做后绕路会迟到；约定按原有 arrive_by 优先。
func test_appointment_route() -> void:
	var v = Villagers.new()
	check(v.configure().ok, "建立三枝航赴约日程")
	var id := "npc.saegusa_wataru"
	var ctx := {"day": 9, "minute": 960, "season": "spring", "weather": "sun"}
	var normal: Array = v._plan(id, v._ctx(ctx))
	# 2026-11-22 换成村民新稿日程：不再查旧日程“周二从片山家回家做账”，只查没约定时不去约定地点、约定后接回原安排。
	check(not normal.is_empty() and v._locate(id, v._ctx(ctx), 960).place != "hinata_slope/捕虫草地", "没有约定时照原日程，不去约定地点")
	ctx.appointments = {id: {"place": "hinata_slope/捕虫草地", "from": 960, "to": 1080}}
	var c: Dictionary = v._ctx(ctx)
	var plan: Array = v._plan(id, c)
	var at: Dictionary = v._locate(id, c, 960)
	check(at.place == "hinata_slope/捕虫草地" and at.act == "赴约" and not at.walking, "三枝航十六点已走到约定地点")
	var route_ok := true
	for i in range(1, plan.size()):
		var leg: Dictionary = plan[i]
		var prev: Dictionary = plan[i - 1]
		if leg.route.is_empty(): continue
		var start: Dictionary = Villagers.Routes.along(leg.route, 0.0)
		route_ok = route_ok and leg.dep >= prev.arr and start.area == prev.area and start.position.is_equal_approx(prev.pos)
		route_ok = route_ok and float(leg.speed) <= float(Villagers.config().run) and is_equal_approx(leg.arr - leg.dep, leg.route.length / leg.speed)
	check(route_ok, "赴约沿原路线连续行走，不瞬移、不加快原跑速、不倒排时间")
	var after_normal: Dictionary = v._locate(id, v._ctx({"day": 9, "minute": 1200, "season": "spring", "weather": "sun"}), 1200)
	check(v._locate(id, c, 1200).place == after_normal.place, "约定结束后恢复原有安排")


## 白天每个整点走一圈，找到 wanted 里还没约的人就答应他（她）这颗心的约定。返回 编号 → [约在哪天, 约在哪]。
func _accept_all(s, wanted: Array, star: int) -> Dictionary:
	var booked := {}
	for minute in range(540, 1201, 60):
		if booked.size() >= wanted.size(): break
		_to_minute(s, minute)
		for c in s.live_characters():
			var id := str(c.id)
			if booked.has(id) or not id in wanted or not c.available: continue
			_approach(s, c)
			var ap: Dictionary = run(s, "wish_accept", {"npc_id": id, "star": star}).get("result", {}).get("appointment", {})
			booked[id] = [int(ap.get("day", 0)), str(ap.get("place", ""))]
	return booked


func test_meetings() -> void:
	var s = new_session()
	_begin(s)
	var ids: Array = Villagers.ids()
	# 春 7 日（春 8 日是春巡回马戏团）：55 人 9 心约定（黑川铃音 9 心是起名字，不约）。
	_to_day(s, 7)
	var patch := {}
	for id in ids: patch[id] = {"points": 900, "wishes": [1, 3, 5, 7]}
	_patch_social(s, patch)
	# 2026-11-22 村民新稿：9 心、11 心约见类的个数照新稿（不再是旧稿的 55、17 个）。
	var nine: Array = ids.filter(func(id): return str(Villagers.person(id).wishes["9"].kind) == "meet")
	var asked := _accept_all(s, nine, 9)
	check(not nine.is_empty() and asked.size() == nine.size(), "%d 个 9 心约定都答应下来了（%d）" % [nine.size(), asked.size()])
	check(asked.values().all(func(row): return int(row[0]) == 9), "春 7 日答应的约定都排在节日过后的春 9 日")
	_next_day(s)
	check(_day == 8 and Villagers.festival_on("spring", 8) != "", "春 8 日是节日")
	_to_minute(s, 990)
	check(not s.live_characters().any(func(c): return str(c.activity) == "赴约"), "节日那天没有人去赴约")
	_next_day(s)
	_to_minute(s, 990)
	var met := 0
	for c in s.live_characters():
		var id := str(c.id)
		if not asked.has(id): continue
		check(str(c.location_id) == str(asked[id][1]) and c.available, "%s 16:30 在约好的地方等（%s）" % [c.name, c.location_id])
		_approach(s, c)
		if s.command("wish_complete", {"npc_id": id, "star": 9}).get("ok", false): met += 1
	check(met == nine.size(), "%d 个约定都赴成了（%d）" % [nine.size(), met])
	# 回归（这一步实走查出来的两个卡死）：黑川源藏 9 心谢礼把体力上限加到 330。原来 ① 之后只要有一条命令失败，
	# 当天所有命令都报 invalid_day_end_report；② 睡觉恢复体力超过账本写死的 100，报 stamina_overflow，这一天永远结束不了。
	check(int(s.view().max_stamina) == 330, "黑川源藏 9 心谢礼：体力上限 +30")
	check(str(s.command("gift", {"npc_id": "npc.kurokawa_genzo", "item_id": "hoe", "quality": 0}).get("error", "")) == "invalid_gift", "一条失败的命令（送锄头）")
	var genzo := _who(s, "npc.kurokawa_genzo")
	_approach(s, genzo)
	check(s.command("talk", {"npc_id": "npc.kurokawa_genzo"}).get("ok", false), "失败之后别的命令照常能用")
	_next_day(s)
	var rested: Dictionary = s.view()
	check(int(rested.day) == _day and int(rested.stamina) == 330 and int(rested.max_stamina) == 330, "加了体力上限以后照常睡觉，第二天体力回满到 330")
	var path: String = temp_root + "/stamina_raised.json"
	check(s.save_game(path).get("ok", false), "体力 330 的存档能存")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	loaded.autosave_path = temp_root + "/stamina_raised_auto.json"
	check(loaded.load_game(path).get("ok", false) and int(loaded.view().stamina) == 330, "体力 330 的存档能读")
	# 交往后的 11 心“一起挑选”（约在商店街广场）：18 位可婚对象里黑川铃音 11 心是交苹果，其余 17 位是约定。
	patch = {}
	var dating := []
	for id in ids:
		if not Villagers.romance(id): continue
		patch[id] = {"points": 1100, "wishes": [1, 3, 5, 7, 9], "relationship": "dating"}
		if str(Villagers.person(id).wishes["11"].kind) == "meet": dating.append(id)
	_patch_social(s, patch)
	var booked := _accept_all(s, dating, 11)
	check(not dating.is_empty() and booked.size() == dating.size(), "%d 个交往后的约定都答应下来了（%d）" % [dating.size(), booked.size()])
	_next_day(s)
	_to_minute(s, 990)
	met = 0
	for c in s.live_characters():
		var id := str(c.id)
		if not booked.has(id): continue
		check(int(booked[id][0]) == _day and str(c.location_id) == str(booked[id][1]), "%s 在广场等（%s）" % [c.name, c.location_id])
		_approach(s, c)
		if s.command("wish_complete", {"npc_id": id, "star": 11}).get("ok", false): met += 1
	check(met == dating.size(), "%d 个交往后的约定都赴成了（%d）" % [dating.size(), met])


## 这位配偶此刻在不在农场的家（已经走到、不在路上）、叫不叫得应。
func _home_now(s, id: String) -> Dictionary:
	var c := _who(s, id)
	return c if c.get("available", false) and str(c.get("area", "")) == "home" and not c.get("walking", false) else {}


## 这一天晚些时候等配偶在家（17:00 起每半小时看一次，到 23:30）。
func _wait_home(s, id: String) -> Dictionary:
	for minute in range(maxi(_minute, 1020), 1411, 30):
		_to_minute(s, minute)
		var c := _home_now(s, id)
		if not c.is_empty(): return c
	return {}


func _do_wish(s, id: String, star: int, c: Dictionary) -> bool:
	_restock(s, _slots_of(_wish_need(id, star)))
	_approach(s, c)
	return s.command("wish_complete", {"npc_id": id, "star": star}).get("ok", false)


func test_married_life() -> void:
	var s = new_session()
	_begin(s)
	var partners: Array = Villagers.ids().filter(func(id): return Villagers.romance(id))
	check(partners.size() == 18, "18 位可婚对象")
	var married_wishes := [1, 3, 5, 7, 9, 11, 13]
	# 春 5 日求婚（订婚状态直接放好），春 8 日婚礼正好是春巡回马戏团。
	_to_day(s, 5)
	var first := str(partners[0])
	_patch_social(s, {first: {"points": 1400, "wishes": married_wishes, "relationship": "engaged", "proposal_day": 5}})
	_to_day(s, 8)
	var n: Dictionary = _npc(s, first)
	check(str(n.relationship) == "married" and int(n.wedding_day) == 8, "婚礼在节日那天照样办成")
	var fest: Dictionary = s.festival_status()
	check(str(fest.get("festival_id", "")) == "festival.spring_circus" and bool(fest.get("available", false)), "婚礼那天节日照常：" + str(fest.get("festival_id", "")))
	_to_minute(s, int(fest.get("from", 600)) + 30)
	check(str(_who(s, first).activity) == Villagers.FESTIVAL_ACT, "新婚的配偶也去过节")
	check(not _wait_home(s, first).is_empty(), "节日散场后配偶回到农场的家")
	_next_day(s)
	# 逐个配偶：前一位改回单身，这一位放成已婚（昨天婚礼）；晚上在家做 15 心，约 17 心，第二天赴约，晚上做 19 心。
	var previous := first
	for index in partners.size():
		var id := str(partners[index])
		var patch := {}
		if previous != id: patch[previous] = {"points": 900, "wishes": [1, 3, 5, 7, 9], "relationship": "single", "proposal_day": 0, "wedding_day": 0}
		patch[id] = {"points": 1500, "wishes": married_wishes, "relationship": "married", "proposal_day": _day - 4, "wedding_day": _day - 1}
		_patch_social(s, patch)
		previous = id
		var name := Villagers.name_of(id)
		var rows: Dictionary = Villagers.person(id).wishes
		var c := _wait_home(s, id)
		check(not c.is_empty(), "%s 婚后晚上在家、叫得应" % name)
		if c.is_empty():
			_next_day(s)
			continue
		check(_do_wish(s, id, 15, c), "%s 的 15 心心愿（%s）做得成" % [name, rows["15"].kind])
		_patch_social(s, {id: {"points": 1700}})
		var meet := str(rows["17"].kind) == "meet"
		var on := _day + 1
		if meet:
			_approach(s, _who(s, id))
			var ap: Dictionary = run(s, "wish_accept", {"npc_id": id, "star": 17}).get("result", {}).get("appointment", {})
			on = int(ap.get("day", on))
		_to_day(s, on)
		if meet:
			_to_minute(s, 990)
			var at := _who(s, id)
			check(str(at.get("location_id", "")) == str(rows["17"].meet) and at.get("available", false), "%s 16:30 在约好的地方（%s）" % [name, at.get("location_id", "")])
			_approach(s, at)
			check(s.command("wish_complete", {"npc_id": id, "star": 17}).get("ok", false), "%s 的 17 心约定赴成了" % name)
		else:
			var at := {}
			for minute in range(600, 1321, 60):
				_to_minute(s, minute)
				at = _who(s, id)
				if at.get("available", false): break
			check(_do_wish(s, id, 17, at), "%s 的 17 心心愿（%s）做得成" % [name, rows["17"].kind])
		_patch_social(s, {id: {"points": 1900}})
		c = _wait_home(s, id)
		check(not c.is_empty() and _do_wish(s, id, 19, c), "%s 的 19 心心愿（%s）晚上在家做得成" % [name, rows["19"].kind])
		_next_day(s)
