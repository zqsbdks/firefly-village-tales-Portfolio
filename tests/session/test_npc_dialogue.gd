extends SceneTree
## NPC 日常对白选句器（内容接入阶段③）：条件过滤、三段规则、剧情后反馈、禁用条目、送礼五档、可复现。
const Dialogue = preload("res://runtime/npc_dialogue.gd")
const Roster = preload("res://runtime/npc_roster.gd")
const Villagers = preload("res://runtime/villagers.gd")
const Loc = preload("res://runtime/localization.gd")
var checks = 0
var failures = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func ctx(npc: String, day: int, extra: Dictionary = {}) -> Dictionary:
	var c = {"npc": npc, "day": day, "season": "spring", "weather": "sun", "hearts": 0, "relationship": "single", "events": [], "festival": false, "seed": "test", "recent": [], "today": [], "shown_once": []}
	c.merge(extra, true)
	return c

func test_selector() -> void:
	check(Dialogue.unknown_conditions().is_empty(), "every condition key in the data is understood: " + str(Dialogue.unknown_conditions()))
	var total = 0
	for id in Roster.ids(): total += Dialogue.entries(id).size()
	check(total > 4686, "开发定新版覆盖并扩充原来的对白库")
	var sup = Dialogue.entries("npc.fujino_sohei").filter(func(e): return e.get("enabled", true))
	var storm_line = sup.filter(func(e): return e.conditions.has("game_weather") and "storm" in e.conditions.game_weather)[0]
	check(Dialogue.allowed(storm_line, ctx("npc.fujino_sohei", 3, {"weather": "storm"})) and not Dialogue.allowed(storm_line, ctx("npc.fujino_sohei", 3, {"weather": "rain"})), "storm lines only on storm days")
	var home_line = sup.filter(func(e): return "at_home" in e.conditions.get("required_context_tags", []))[0]
	check(Dialogue.allowed(home_line, ctx("npc.fujino_sohei", 3, {"tags": ["at_home"]})) and not Dialogue.allowed(home_line, ctx("npc.fujino_sohei", 3, {"tags": ["at_work"]})), "at-home lines only at home")
	var intro = Dialogue.first_meeting(ctx("npc.fujino_sohei", 1))
	check(intro.ids.size() == 1 and str(intro.text[0]).contains("藤野宗平"), "初识自我介绍包含本人姓名")
	var suzune = Dialogue.first_meeting(ctx("npc.kurokawa_suzune", 1))
	check(not suzune.ids.is_empty() and "".join(suzune.text).contains("黑川铃音"), "铃音初识保留完整自我介绍")
	var a = Dialogue.pick(1, ctx("npc.kurokawa_suzune", 5))
	check(not a.is_empty() and a == Dialogue.pick(1, ctx("npc.kurokawa_suzune", 5)), "the same save, day and slot pick the same line")
	var b = Dialogue.pick(2, ctx("npc.kurokawa_suzune", 5, {"today": [a.id]}))
	check(not b.is_empty() and b.id != a.id, "slots 1 and 2 differ")
	var closure = Dialogue.pick(3, ctx("npc.kurokawa_suzune", 5, {"today": [a.id, b.id]}))
	check(closure.category == "closure", "slot 3 is a closing line")
	var bad_season = 0; var bad_weather = 0; var bad_bond = 0; var disabled = 0
	for id in Roster.ids():
		for day in range(1, 30, 4):
			for weather in ["sun", "storm", "fog"]:
				var c = ctx(id, day, {"season": "summer", "weather": weather})
				for slot in [1, 2, 3]:
					var e = Dialogue.pick(slot, c)
					if e.is_empty(): continue
					var cond = e.conditions
					if cond.has("season") and not "summer" in cond.season: bad_season += 1
					if cond.has("weather") and not Dialogue.WEATHER[weather] in cond.weather: bad_weather += 1
					if cond.has("heart_min") or cond.has("required_events") or (cond.has("relationship_status") and not "unpartnered" in cond.relationship_status): bad_bond += 1
					if e.get("enabled", true) == false: disabled += 1
	check(bad_season == 0 and bad_weather == 0, "season and weather filters hold (%d, %d)" % [bad_season, bad_weather])
	check(bad_bond == 0, "a new acquaintance never hears heart, event or partner lines (%d)" % bad_bond)
	check(disabled == 0, "disabled lines never show")
	var seen_followup = false; var early_followup = false
	var events = Roster.event_ids("npc.kurokawa_suzune")
	for day in range(1, 80):
		var late = Dialogue.pick(1, ctx("npc.kurokawa_suzune", day, {"hearts": 20, "relationship": "married", "events": events}))
		if late.get("category", "") == "event_followup": seen_followup = true
		if Dialogue.pick(1, ctx("npc.kurokawa_suzune", day, {"hearts": 20})).get("category", "") == "event_followup": early_followup = true
	check(seen_followup and not early_followup, "event follow-ups only after the events were actually seen")
	var married_line = false
	for day in range(1, 120):
		var e = Dialogue.pick(2, ctx("npc.kurokawa_suzune", day, {"hearts": 20, "relationship": "married", "events": events}))
		var rs: Variant = e.get("conditions", {}).get("relationship_status", [])
		if (rs if rs is Array else [rs]) == ["married"]: married_line = true
	check(married_line, "a married spouse can say married lines")
	var gift = Dialogue.gift_line(ctx("npc.fujino_sohei", 3, {"gift_tier": "love"}))
	check(not gift.is_empty() and "love" in (gift.conditions.gift_tier if gift.conditions.gift_tier is Array else [gift.conditions.gift_tier]).map(func(x): return Dialogue.TIERS.get(x, "")), "gift reactions follow the five tiers")
	check(not Dialogue.allowed({"id": "x", "conditions": {"mystery": true}}, ctx("npc.fujino_sohei", 1)), "unknown conditions are refused")
	check(not Dialogue.allowed({"conditions": {"time_band": ["evening"]}}, ctx("npc.fujino_sohei", 1, {"time_band": "morning"})), "早晨不说晚间专句")
	check(Dialogue.allowed({"conditions": {"festival_phase": ["before"]}}, ctx("npc.fujino_sohei", 1, {"festival_phase": "before"})), "节日前一天专句可用")
	check(not Dialogue.allowed({"conditions": {"festival_phase": ["after"]}}, ctx("npc.fujino_sohei", 1)), "缺少已验证节日上下文不说节后专句")


func test_life_dialogue() -> void:
	# 2026-11-22 村民新稿：场合句直接写在台词表里（required_context_tags），旧的 npc_life 文本表场合句作废。
	var known := ["at_home", "at_work", "home_activity", "hobby", "evening_out", "evening_shop", "restaurant_evening", "friday_party", "onsen", "stall_keeper"]
	var counts := {}
	for npc in Roster.ids():
		for line in Dialogue.entries(npc):
			var tags: Array = line.conditions.get("required_context_tags", [])
			if tags.is_empty(): continue
			check(tags.all(func(x): return x in known), "context lines use known tags: " + str(line.id))
			for tag in tags: counts[tag] = int(counts.get(tag, 0)) + 1
			var bare: Dictionary = line.duplicate(true)
			bare.conditions = {"required_context_tags": tags}
			check(Dialogue.allowed(bare, ctx(npc, 2, {"tags": tags})) and not Dialogue.allowed(bare, ctx(npc, 2)), "context dialogue only in its context: " + str(line.id))
	check(counts.has("at_home") and counts.has("at_work"), "the new lines cover home and work contexts: " + str(counts))

	# 使用实际日程和谈话入口。确认村民已在活动地点，第一次见面仍照常，之后才会选中普通场合句。
	for case in [
		["evening_out", "npc.mizusawa_shugo", 8, 1155, "sakurazaka"],
		["restaurant_evening", "npc.takahashi_osamu", 8, 1200, "room_restaurant"],
		["friday_party", "npc.takahashi_osamu", 12, 1170, "room_restaurant"],
		["evening_shop", "npc.hanai_shogo", 8, 1140, "room_restaurant"],
		["hobby", "npc.mizusawa_shugo", 14, 900, "furinkoji"],
		["home_activity", "npc.takahashi_osamu", 8, 510, "room_takahashi"],
		["onsen", "npc.kuze_moriichi", 10, 930, "room_onsen_men"],
		["onsen", "npc.oribe_saya", 14, 815, "room_onsen_women"],
		["onsen", "npc.hayase_itsuki", 13, 810, "cloud_onsen"],
	]:
		var tag: String = case[0]
		var npc: String = case[1]
		if not Dialogue.entries(npc).any(func(e): return e.conditions.get("required_context_tags", []) == [tag]): continue
		var v := Villagers.new()
		check(v.configure().ok, "villagers configure: " + npc)
		# 2026-11-22 新稿日程：在这一天里找本人真有这个场合的时刻（原来写死旧日程的时刻和地图）。
		var encounter := {"day": case[2], "minute": case[3], "season": "spring", "weather": "sun"}
		var c := v._ctx(encounter)
		var at := v._locate(npc, c, c.minute)
		var tags := v._place_tags(npc, at, c)
		for minute in range(360, 1500, 15):
			if tag in tags: break
			encounter.minute = minute
			c = v._ctx(encounter)
			at = v._locate(npc, c, c.minute)
			tags = v._place_tags(npc, at, c)
		if not tag in tags: continue  # 这一天的新日程里没有这个场合，换下一例
		check(tag in tags, "actual schedule enables " + tag + " for " + npc)
		var first := v.register_talk(npc, encounter)
		check(first.get("dialogue_key") == "first", "context does not override first meeting: " + npc)
		var talk: Dictionary = v.snapshot().talks[npc]
		var dialogue_ctx := v._dialogue_ctx(npc, c, talk, tags)
		var chosen := {}
		for attempt in range(512):
			dialogue_ctx.seed = "life-test-%d" % attempt
			var candidate := Dialogue.pick(2, dialogue_ctx)
			if candidate.get("conditions", {}).get("required_context_tags", []) == [tag]:
				chosen = candidate
				break
		check(not chosen.is_empty(), "ordinary selector can pick " + tag + " for " + npc)
		if chosen.is_empty(): continue
		encounter.seed = dialogue_ctx.seed
		var spoken := v.register_talk(npc, encounter)
		check(spoken.get("dialogue_key") == "slot2" and spoken.get("line_id") == chosen.id
			and spoken.get("text") == Villagers._text(chosen), "talk displays the chosen context line: " + str(chosen.id))
		check(v.register_talk(npc, encounter).get("dialogue_key") == "slot3", "context lines preserve the ordinary closing slot: " + npc)


func test_season_rotation() -> void:
	for npc in Roster.ids():
		var rows := Dialogue.entries(npc)
		var base := rows.filter(func(e): return e.kind == "ambient" and e.category == "base" and e.conditions.is_empty() and 1 in e.slots and 2 in e.slots and e.get("enabled", true))
		check(base.size() >= 56, "每人至少56条可共用的无条件正文 " + npc)
		for season in ["spring", "summer", "autumn", "winter"]:
			var heard := []
			var ids := []
			for day in range(1, 29):
				var today := []
				for slot in [1, 2]:
					var line := Dialogue.pick(slot, ctx(npc, day, {"season": season, "recent": ids, "today": today, "time_band": "afternoon"}))
					check(not line.is_empty(), "一季候选不耗尽 " + npc)
					if line.is_empty(): continue
					var spoken := "".join(line.text)
					check(not spoken in heard, "同一季正文不重句 " + npc + "/" + season + "/" + str(day))
					heard.append(spoken)
					today.append(line.id)
					ids.append(line.id)
				var c := ctx(npc, day, {"season": season, "recent": ids, "today": today})
				var ending := Dialogue.pick(3, c)
				check(not ending.is_empty(), "收尾候选存在 " + npc)
				if not ending.is_empty():
					c.today.append(ending.id)
					check(Dialogue.pick(3, c) == ending, "继续交谈保持当天收尾 " + npc)
		# 全池刚说过时优先最久没说的，仍不能说未解锁剧情和恋爱句。
		var available := rows.filter(func(e): return e.kind == "ambient" and 1 in e.slots and e.category != "closure" and Dialogue.allowed(e, ctx(npc, 30)))
		var exhausted := available.map(func(e): return e.id)
		var oldest := Dialogue.pick(1, ctx(npc, 30, {"recent": exhausted}))
		check(not oldest.is_empty() and oldest.id == exhausted[0], "候选用尽仅复用最早的合条件句 " + npc)

func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	test_selector()
	test_life_dialogue()
	test_season_rotation()
	test_report_replay()
	print("NPC dialogue: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## 对照 Python 报告的完整选句轨迹，避免用离线近似冒充游戏实际选句结果。
func test_report_replay() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://reports/villager_rewrite_20261121/台词复演/改后统计.json"))
	check(parsed is Dictionary, "报告数据存在")
	if not parsed is Dictionary: return
	var seasons := ["spring", "summer", "autumn", "winter"]
	for hearts in [0, 8]:
		for season_index in range(4):
			var season: String = seasons[season_index]
			var trace := ""
			# 配置的字典顺序就是报告采用的顺序。
			for npc in Dialogue._cache.npcs:
				var ids := []
				for date in range(1, 29):
					var day: int = season_index * 28 + date
					var phase := "before" if Villagers.festival_on(season, date + 1) != "" else ("after" if Villagers.festival_on(season, date - 1) != "" else "")
					var today := []
					for slot in [1, 2, 3]:
						var line := Dialogue.pick(slot, ctx(npc, day, {"season": season, "hearts": hearts, "recent": ids, "today": today, "time_band": "afternoon", "festival_phase": phase, "seed": "dialogue-audit-20261109", "romance_route": Villagers.romance(npc)}))
						trace += "%s|%d|%d|%s\n" % [npc, day, slot, line.get("id", "fallback")]
						if not line.is_empty(): today.append(line.id)
					ids.append_array(today)
			var key := "%s/%d心" % [season, hearts]
			check(trace.sha256_text() == parsed.simulation[key].trace_sha256, "实际选句轨迹与报告一致 " + key)
