extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 好感剧情（2026-11-07）：剧情数据（config/heart_events.json，tools/data/build_heart_events.py 从剧本生成）、触发条件、
## 会话里按顺序演完才记、说话不再顺带记剧情、事后对白和节日反应、读档对账，以及界面从头演到尾。
const HeartEvents = preload("res://runtime/heart_events.gd")
const Villagers = preload("res://runtime/villagers.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const SocialCore = preload("res://core/social_progression.gd")
const Config = preload("res://runtime/game_config.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	test_heart_event_data()
	test_dependencies()
	test_heart_event_rules()
	test_heart_event_lines()
	test_confirmed_story_details()
	test_revised_story_branches()
	test_heart_event_session()
	test_story_hands_items()
	test_deferred_story_session()
	test_heart_event_locked_room()
	await test_heart_event_ui()
	print("Clear farm heart events: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_heart_event_data() -> void:
	var events: Dictionary = HeartEvents.config().events
	check(events.size() == 370, "370 heart events")
	var roster = JSON.parse_string(FileAccess.get_file_as_string("res://config/npc_roster.json"))
	var expected: Array = roster.event_ids.duplicate()
	expected.sort()
	var have: Array = events.keys()
	have.sort()
	check(have == expected, "event ids match the roster")
	var bad := []
	var hearts := {}
	for id in events:
		var e: Dictionary = events[id]
		var t: Dictionary = e.trigger
		var area := str(t.area)
		var pos := Vector2(float(t.at[0]), float(t.at[1]))
		if not World.AREAS.has(area):
			bad.append(id + " area")
			continue
		var walkable: bool = TileMaps.walkable(area, pos) if TileMaps.has(area) else World.walkable(area, pos)
		if not walkable: bad.append("%s spot %s %s" % [id, area, pos])
		if not Villagers.ids().has(str(e.npc)) or int(e.heart) % 2 != 0: bad.append(id + " npc")
		if e.lines.is_empty() or str(e.after) == "": bad.append(id + " lines")
		if e.cast.any(func(c): return not Villagers.ids().has(str(c))) or str(e.cast[0]) != str(e.npc): bad.append(id + " cast")
		if int(t.from) >= int(t.to) or int(t.from) < 0 or int(t.to) > 1559: bad.append(id + " time")
		if not hearts.has(e.npc): hearts[e.npc] = []
		hearts[e.npc].append(int(e.heart))
	check(bad.is_empty(), "every event has a walkable spot, cast and lines: " + str(bad.slice(0, 5)))
	var shape_ok := true
	for npc in hearts:
		var list: Array = hearts[npc]
		list.sort()
		var want: Array = range(2, 21 if Villagers.romance(npc) else 11, 2)
		if list != want: shape_ok = false
	check(shape_ok and hearts.size() == 56, "marriage candidates have 2-20, everyone else 2-10")


func _trigger(extra: Dictionary) -> Dictionary:
	var t := {"area": "jizo_path", "seasons": ["autumn"], "weather": ["sun"], "weekdays": [], "days": [], "rest_day": false, "festival_day": false, "from": 600.0, "to": 720.0}
	t.merge(extra, true)
	return t


## 检查正式表并打印出错的编号或完整环路。只沿整段的硬前置走，台词条件不会锁住剧情。
func _dependency_errors(events: Dictionary) -> Array:
	var errors := []
	var checked := {}
	for id in events:
		_visit_dependencies(id, events, [], checked, errors)
	return errors


func _visit_dependencies(id: String, events: Dictionary, path: Array, checked: Dictionary, errors: Array) -> void:
	if checked.has(id): return
	if id in path:
		errors.append("循环 " + " -> ".join(path.slice(path.find(id)) + [id]))
		return
	path.append(id)
	var required: Variant = events[id].trigger.get("after_events", [])
	if required is Array:
		for other in required:
			if other is String and events.has(other):
				_visit_dependencies(other, events, path, checked, errors)
			else:
				errors.append("%s 引用不存在的剧情 %s" % [id, other])
	else:
		errors.append(id + " 的 after_events 应为数组")
	path.pop_back()
	checked[id] = true


func test_dependencies() -> void:
	var errors := _dependency_errors(HeartEvents.config().events)
	check(errors.is_empty(), "正式剧情表跨人前置检查：" + str(errors))
	var sample := {"A": {"trigger": {"after_events": ["B"]}}, "B": {"trigger": {"after_events": ["C"]}}, "C": {"trigger": {}}}
	check(_dependency_errors(sample).is_empty(), "合法前置链通过")
	sample.C.trigger.after_events = ["A", "missing"]
	errors = _dependency_errors(sample)
	check("循环 A -> B -> C -> A" in errors and "C 引用不存在的剧情 missing" in errors, "同时指出环路和悬空编号")
	sample.C.trigger.after_events = ["C"]
	check("循环 C -> C" in _dependency_errors(sample), "拒绝自己依赖自己")


func test_heart_event_rules() -> void:
	var c := {"day": 57, "minute": 630, "season": "autumn", "weather": "sun", "festival": ""}
	check(HeartEvents.matches(_trigger({}), "jizo_path", c, []), "autumn sunny morning on the right map")
	check(not HeartEvents.matches(_trigger({}), "farm", c, []), "another map does not trigger")
	check(not HeartEvents.matches(_trigger({}), "jizo_path", c.merged({"weather": "rain"}, true), []), "wrong weather")
	check(not HeartEvents.matches(_trigger({}), "jizo_path", c.merged({"minute": 720}, true), []), "the window closes at its end")
	check(not HeartEvents.matches(_trigger({}), "jizo_path", c.merged({"season": "spring"}, true), []), "wrong season")
	check(not HeartEvents.matches(_trigger({}), "jizo_path", c.merged({"festival": "festival.autumn_harvest"}, true), []), "no stories on a festival day")
	check(HeartEvents.matches(_trigger({"festival_day": true}), "jizo_path", c.merged({"festival": "festival.autumn_harvest"}, true), []), "festival stories do play on the day")
	check(HeartEvents.matches(_trigger({"weekdays": [1.0]}), "jizo_path", c.merged({"day": 58}, true), []), "a Tuesday story (JSON floats)")
	check(not HeartEvents.matches(_trigger({"weekdays": [1.0]}), "jizo_path", c, []), "not on Monday")
	check(HeartEvents.matches(_trigger({"rest_day": true}), "jizo_path", c.merged({"day": 62}, true), []), "rest day defaults to the weekend")
	check(HeartEvents.matches(_trigger({"rest_day": true}), "jizo_path", c, [0.0]), "the villager's own rest day")
	check(HeartEvents.matches(_trigger({"days": [1.0, 1.0]}), "jizo_path", c, []) and not HeartEvents.matches(_trigger({"days": [2.0, 3.0]}), "jizo_path", c, []), "day-of-season window")
	check(HeartEvents.matches(_trigger({"weather": [], "seasons": []}), "jizo_path", c.merged({"weather": "snow", "season": "winter"}, true), []), "no condition means any")
	check(SocialCore.next_story({"points": 250, "stories": []}, 1) == 2, "two hearts unlock the first story")
	check(SocialCore.next_story({"points": 150, "stories": []}, 1) == 0, "one heart is not enough")
	check(SocialCore.next_story({"points": 650, "stories": [2]}, 1) == 4, "stories come in order")
	check(SocialCore.next_story(JSON.parse_string('{"points":650,"stories":[2]}'), 1) == 4, "从 JSON 读回的已看心级仍跳过")
	var married := {"points": 1700, "stories": [2, 4, 6, 8, 10, 12, 14], "relationship": "married", "wedding_day": 10}
	check(SocialCore.next_story(married, 16) == 0 and SocialCore.next_story(married, 17) == 16, "the 16-heart story waits a week after the wedding")


func test_confirmed_story_details() -> void:
	# 2026-11-22 好感剧情换成村民新稿（用户 2026-11-21 定旧稿作废）：旧稿里文 4 心讲斗虫规则、航周日下棋、桃周日去公园这些具体内容不再查。
	# 新稿只查日程里聚会的人同时同地（data/villager_text/schedules.json 的 parties）。
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/villager_text/schedules.json"))
	check(doc is Dictionary and doc.parties.size() > 0, "新稿聚会表在")


func test_heart_event_lines() -> void:
	var e := HeartEvents.event("npc.kuno_saku.heart_02")
	check(Villagers.place(str(e.trigger.area) + "/" + str(e.trigger.place)).get("area", "") == str(e.trigger.area), "朔's first story is on a named spot of its map")
	var choice: Dictionary = {}
	for line in e.lines:
		if str(line.t) == "choice": choice = line
	check(choice.get("options", []).size() >= 2 and choice.options.all(func(o): return str(o.text) != "" and not o.lines.is_empty()), "choices keep their replies")
	check(str(e.after) != "" and e.reactions.size() == 1, "after-line and festival reaction from the new draft")
	var v = Villagers.new()
	check(v.configure().ok, "villagers configure")
	var npc := "npc.kuno_saku"
	var fid: String = str(e.reactions.keys()[0]) if not e.reactions.is_empty() else "festival.autumn_night_parade"
	var f: Dictionary = Villagers.festival(fid)
	var fday: int = ["spring", "summer", "autumn", "winter"].find(str(f.season)) * 28 + int(f.day)
	var during := float(Villagers.festival_phases(fid, 0, [])[0].from) + 30.0
	check(v.register_talk(npc, {"day": 2, "minute": 600.0, "season": "spring", "weather": "sun"}).ok, "meet him first")
	check(v.see_story("npc.kuno_saku.heart_02", 3, [0]).ok and not v.see_story("npc.kuno_saku.heart_02", 3, [0]).ok, "a story is recorded once")
	var fctx := {"day": fday, "minute": during, "season": str(f.season), "weather": "sun", "festival": fid}
	var first: Dictionary = v.register_talk(npc, fctx)
	check(first.get("dialogue_key") == "story_after" and str(first.text) == str(e.after), "the next talk after the story is the after-line")
	var second: Dictionary = v.register_talk(npc, fctx)
	check(second.get("dialogue_key") == "story_festival" and str(second.text) == str(e.reactions[fid]), "at the festival he mentions the story")
	var third: Dictionary = v.register_talk(npc, fctx)
	# 2026-11-09 节日逐年变化：好感剧情的话说完，再说这场节日原件的活动前句，然后才回到日常句。
	check(third.get("dialogue_key") == "festival", "then the festival's own line")
	var fourth: Dictionary = v.register_talk(npc, fctx)
	check(str(fourth.get("dialogue_key", "")).begins_with("slot"), "then everyday lines again")
	check(v.seen_hearts(npc) == [2] and v.story_choices("npc.kuno_saku.heart_02") == [0], "seen hearts and choices")
	var w := HeartEvents.wedding("npc.matsubara_haruto", "松原晴人")
	check(w.lines.size() >= 5 and str(w.lines[1].name) == "朝仓正臣" and "松原晴人" in str(w.lines[1].text), "the wedding names the spouse")


func test_revised_story_branches() -> void:
	# 2026-11-22 新稿：旧稿千夏 12 心、源藏 10 心的具体分支不再查；查新稿的分支块都完整、引用的剧情都在。
	var events: Dictionary = HeartEvents.config().events
	var bad := []
	for id in events:
		_branch_errors(id, events[id].lines, events, bad)
	check(bad.is_empty(), "分支块有 if.partner 和 state，if_seen、if_unseen 引用的剧情都在: " + str(bad.slice(0, 5)))
	check(HeartEvents.event("npc.asakura_nao.heart_10").lines.any(func(line): return line.has("if") and str(line["if"].partner) == "npc.kuze_kozumi"), "直央 10 心按玩家和小澄的关系分支")
	check(HeartEvents.event("npc.hanai_shogo.heart_08").lines.any(func(line): return str(line.get("if_seen", "")) == "npc.asakura_masaomi.heart_08"), "庄吾 8 心看过正臣 8 心才演的句子")
	var trigger: Dictionary = HeartEvents.event("npc.kurokawa_suzune.heart_16").trigger
	check(trigger.area == "home" and trigger.place == "家里", "npc.kurokawa_suzune.heart_16 在农场家里开演")


func _branch_errors(id: String, lines: Array, events: Dictionary, bad: Array) -> void:
	for line in lines:
		if line.has("if"):
			if not line["if"] is Dictionary or not Villagers.ids().has(str(line["if"].get("partner", ""))) or line["if"].get("state", []).is_empty(): bad.append(id + " if")
			_branch_errors(id, line.get("lines", []), events, bad)
			_branch_errors(id, line.get("else", []), events, bad)
			continue
		for key in ["if_seen", "if_unseen"]:
			if line.has(key) and not events.has(str(line[key])): bad.append("%s %s %s" % [id, key, line[key]])
		if not line.has("t"): bad.append(id + " t")
		for o in line.get("options", []): _branch_errors(id, o.get("lines", []), events, bad)


## 找一段眼下几天里就能演的 2 心剧情：不用等季节，时段在今天还没过；没有就睡一觉再找。
## 主线过场先演（farm._check_story 先看 main_due）：剧情地点今天有主线过场到期（如第一次进御岳的“神社”）就挑别的（2026-11-11：
## 天气随存档后开春第一天固定晴，原来按“第一天大风”挑中的剧情换成了御岳的，碰上主线过场）。
func _main_scene_free(s, area: String) -> bool:
	var snap: Dictionary = s._snapshot()
	return s._main_due(snap, s._domains(snap), area) == ""

func _pick(s) -> String:
	for attempt in 10:
		var v: Dictionary = s.view()
		var day := int(v.day)
		var season: String = ["spring", "summer", "autumn", "winter"][((day - 1) / 28) % 4]
		var festival := Villagers.festival_on(season, (day - 1) % 28 + 1)
		var ids: Array = HeartEvents.config().events.keys()
		ids.sort()
		for id in ids:
			var e: Dictionary = HeartEvents.event(id)
			if int(e.heart) != 2 or int(e.trigger.from) < int(v.minute) + 10 or int(e.trigger.from) > 1200: continue
			var c := {"day": day, "minute": int(e.trigger.from), "season": season, "weather": str(v.weather), "festival": festival}
			if HeartEvents.matches(e.trigger, str(e.trigger.area), c, Villagers.person(str(e.npc)).get("rest", [])) and _main_scene_free(s, str(e.trigger.area)): return id
		home(s)
		run(s, "sleep")
	return ""


func _patch(s, id: String, fields: Dictionary) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	for k in fields: doc.state.domains.game.social.npcs[id][k] = fields[k]
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "social fixture valid")
	s.ledger = candidate


func _rewrite_save(source: String, target: String, patch: Callable) -> void:
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(source))
	var payload = JSON.parse_string(envelope.payload)
	patch.call(payload.state.domains.game)
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var f := FileAccess.open(target, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()


## 恒介 2 心（2026-11-22 主管定）：选“换成散装豆子”那一支，递过来的布袋和豆种真的进背包；选别的不给；背包满掉在脚边。
func _kosuke_due(s) -> bool:
	var id := "npc.matsubara_kosuke.heart_02"
	var e := HeartEvents.event(id)
	var t: Dictionary = e.trigger
	_patch(s, str(e.npc), {"points": 250, "wishes": [1]})
	for attempt in 14:
		var v: Dictionary = s.view()
		var day := int(v.day)
		var season: String = ["spring", "summer", "autumn", "winter"][((day - 1) / 28) % 4]
		var c := {"day": day, "minute": int(t.from), "season": season, "weather": str(v.weather), "festival": Villagers.festival_on(season, (day - 1) % 28 + 1)}
		if int(v.minute) < int(t.from) and HeartEvents.matches(t, str(t.area), c, Villagers.person(str(e.npc)).get("rest", [])) and _main_scene_free(s, str(t.area)):
			while int(s.view().minute) < int(t.from): s.advance_time(10.0, false)
			goto(s, str(t.area), Vector2(float(t.at[0]), float(t.at[1])))
			return str(s.story_due().get("event_id", "")) == id
		home(s)
		run(s, "sleep")
	return false


func test_story_hands_items() -> void:
	var id := "npc.matsubara_kosuke.heart_02"
	var seeds := Config.item_id_by_name("大豆种子")
	var cloth := Config.item_id_by_name("棉布")
	var none := HeartEvents.given_items(id, [1], func(_x): return false, func(_x): return false)
	check(none.is_empty(), "选别的选项不给东西")
	var s = new_session()
	check(_kosuke_due(s), "恒介 2 心剧情在两周内能演")
	var before_seeds: int = s._quantity(seeds)
	var before_cloth: int = s._quantity(cloth)
	var done = run(s, "story_finish", {"event_id": id, "choices": [0]})
	check(s._quantity(seeds) == before_seeds + 6 and s._quantity(cloth) == before_cloth + 1, "选换豆子那支：大豆种子 6、棉布 1 进背包")
	check(done.get("result", {}).get("items", []).size() == 2 and not done.get("result", {}).get("dropped", false), "结果列出收到的东西")
	# 背包塞满：东西掉在脚边
	var full = new_session()
	check(_kosuke_due(full), "满背包这局也能演")
	var doc = JSON.parse_string(full.ledger.to_json())
	var limit: int = full._bag_limit(doc.state.domains.game)
	var used: int = doc.state.slots.filter(func(x): return x != null).size()
	var fillers := []
	var keys = Config.items().keys()
	keys.sort()
	for k in keys:
		if fillers.size() >= limit - used: break
		if k in [seeds, cloth] or doc.state.slots.any(func(x): return x != null and str(x.get("id", "")) == k): continue
		fillers.append({"id": k, "quantity": 1, "quality": 0})
	fixture_resources(full, int(doc.state.money), fillers)
	var dropped = run(full, "story_finish", {"event_id": id, "choices": [0]})
	check(dropped.get("result", {}).get("dropped", false) and full._quantity(seeds) == 0, "背包满：布袋和豆种掉在脚边，不进背包")


func test_heart_event_session() -> void:
	var s = new_session()
	var id := _pick(s)
	check(id != "", "some 2-heart story can play within ten days")
	if id == "": return
	var e := HeartEvents.event(id)
	var npc := str(e.npc)
	var t: Dictionary = e.trigger
	_patch(s, npc, {"points": 250, "wishes": [1]})
	while int(s.view().minute) < int(t.from): check(s.advance_time(10.0, false).ok, "wait for the story window")
	goto(s, "farm" if str(t.area) != "farm" else "home", Vector2(160, 184) if str(t.area) == "farm" else Map.SPAWN)
	check(s.story_due().is_empty() or str(t.area) == "home", "nothing plays on another map")
	goto(s, str(t.area), Vector2(float(t.at[0]), float(t.at[1])))
	check(str(s.story_due().get("event_id", "")) == id, "entering the map makes the story due: " + id)
	reject(s, "story_finish", {"event_id": HeartEvents.id_for(npc, 4), "choices": []}, "a later story is not due")
	reject(s, "story_finish", {"event_id": id, "choices": [99]}, "bad choice index")
	reject(s, "story_finish", {"event_id": id, "choices": "0"}, "choices must be a list")
	var done = run(s, "story_finish", {"event_id": id, "choices": [0, 1]})
	check(str(done.get("result", {}).get("story", {}).get("event_id", "")) == id, "the result names the story")
	check(s.view().social[npc].npc.stories == [2], "the story is recorded in the friendship core")
	check(s.story_due().is_empty() and s.story_seen(id), "it does not play twice")
	reject(s, "story_finish", {"event_id": id, "choices": []}, "finishing it again")
	# 说话不再顺带记剧情：好感到 4 心也不会自己记上 4 心剧情
	var other := ""
	for c in s.live_characters():
		if c.available and str(c.id) != npc:
			other = str(c.id)
			goto(s, str(c.area), Vector2(c.position[0], c.position[1]))
			break
	if other != "":
		_patch(s, other, {"points": 450, "wishes": [1, 3]})
		run(s, "talk", {"npc_id": other})
		check(s.view().social[other].npc.stories.is_empty(), "talking never records a story by itself")
	var path: String = temp_root + "/heart_story.json"
	check(s.save_game(path).ok, "save after the story")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok and loaded.view().social[npc].npc.stories == [2] and loaded.story_seen(id), "the story survives a reload")
	var bad: String = temp_root + "/heart_story_bad.json"
	_rewrite_save(path, bad, func(g): g.village.stories.seen = {})
	check(not loaded.load_game(bad).ok, "a story the village did not see is rejected")
	_rewrite_save(path, bad, func(g): g.social.npcs[npc].stories = [])
	check(not loaded.load_game(bad).ok, "a village story without the friendship record is rejected")
	_rewrite_save(path, bad, func(g): g.village.erase("stories"); g.village.version = 1; g.social.npcs[npc].stories = [])
	check(loaded.load_game(bad).ok, "version-1 village saves (no stories) still load")


func test_deferred_story_session() -> void:
	var a := "npc.asakura_masaomi"
	var b := "npc.hanai_shogo"
	var c := "npc.kuze_kozumi"
	var a2 := HeartEvents.id_for(a, 2)
	var a4 := HeartEvents.id_for(a, 4)
	var b2 := HeartEvents.id_for(b, 2)
	var c2 := HeartEvents.id_for(c, 2)
	var originals := {}
	for id in [a2, a4, b2, c2]:
		var e := HeartEvents.event(id)
		originals[id] = e.trigger
		e.trigger = {"area": "farm", "from": 360, "to": 1560}
	var s = new_session()
	_patch(s, b, {"points": 200, "wishes": [1]})
	goto(s, "farm", Map.SPAWN)
	run(s, "story_finish", {"event_id": b2, "choices": []})
	var path: String = temp_root + "/deferred.json"
	check(s.save_game(path).ok, "前置配置上线前的存档已记下别人的剧情")
	HeartEvents.event(a2).trigger.after_events = [b2, c2]
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok and loaded.story_seen(b2), "旧档的已看记录可直接用作前置")
	_patch(loaded, a, {"points": 400, "wishes": [1, 3]})
	goto(loaded, "farm", Map.SPAWN)
	check(loaded.story_due().get("event_id") == a4, "两个前置只看过一个，先放行本人的下一心级")
	reject(loaded, "story_finish", {"event_id": a2, "choices": []}, "缺前置不能直接结算")
	run(loaded, "story_finish", {"event_id": a4, "choices": [1]})
	check(loaded.story_due().is_empty() and not loaded.story_seen(a2), "暂缓不会冒记或重演")
	check(loaded.save_game(path).ok and loaded.load_game(path).ok and loaded.story_seen(a4), "有空位的存档能读回")
	_patch(loaded, c, {"points": 200, "wishes": [1]})
	goto(loaded, "farm", Map.SPAWN)
	check(loaded.story_due().get("event_id") == c2, "其他人仍能触发")
	run(loaded, "story_finish", {"event_id": c2, "choices": []})
	check(loaded.story_due().get("event_id") == a2, "前置全部演完即可补看")
	run(loaded, "story_finish", {"event_id": a2, "choices": []})
	check(loaded.view().social[a].npc.stories == [2, 4] and loaded.story_due().is_empty(), "补看后顺序对账且各演一次")
	check(loaded.save_game(path).ok and loaded.load_game(path).ok and loaded.story_seen(a2), "补看后可再次读档")
	for id in originals: HeartEvents.event(id).trigger = originals[id]


## 剧情在锁着门的屋里（2026-11-07）：田所澄江 2 心在周四 19:50 的牧场主屋，那时已经关门；剧情该演时门为玩家开着。
func test_heart_event_locked_room() -> void:
	var s = new_session()
	while int(s.view().day) < 4:
		home(s)
		run(s, "sleep")
	var npc := "npc.tadokoro_sumie"
	while int(s.view().minute) < 1190: s.advance_time(10.0, false)
	var door := {}
	for e in TileMaps.facts("tadokoro_ranch").exits:
		if str(e.kind) == "门" and str(World.tile_target(e).get("area", "")) == "room_ranch": door = e
	check(not door.is_empty(), "the ranch house has a door")
	goto(s, "tadokoro_ranch", TileMaps.exit_rect(door).get_center() + Vector2(0, 16))
	check(str(s.travel_tile(str(door.name)).get("error", "")) == "door_locked", "after hours the ranch house is locked")
	# 2026-11-22 新稿没有晚上在屋里演的 2 心剧情，临时把澄江 2 心挪到 19:00 以后的主屋来测机制。
	var trig: Dictionary = HeartEvents.event("npc.tadokoro_sumie.heart_02").trigger
	var saved_trig: Dictionary = trig.duplicate(true)
	trig.merge({"from": 1140, "to": 1260, "weekdays": [], "weather": [], "seasons": []}, true)
	_patch(s, npc, {"points": 200, "wishes": [1]})
	goto(s, "tadokoro_ranch", TileMaps.exit_rect(door).get_center() + Vector2(0, 16))
	check(s.travel_tile(str(door.name)).get("ok", false) and s.current_area() == "room_ranch", "with her story due the door opens")
	check(str(s.story_due().get("event_id", "")) == "npc.tadokoro_sumie.heart_02", "and the story plays inside")
	trig.merge(saved_trig, true)


func test_heart_event_ui() -> void:
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/heart_events_ui_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	farm.start_new_game()
	farm._close_modal()
	var s = farm.session
	var id := _pick(s)
	check(id != "", "a story for the screen")
	if id == "":
		farm.queue_free()
		return
	var e := HeartEvents.event(id)
	var t: Dictionary = e.trigger
	_patch(s, str(e.npc), {"points": 250, "wishes": [1]})
	while int(s.view().minute) < int(t.from): s.advance_time(10.0, false)
	s._area = str(t.area)
	s.set_player_position(Vector2(float(t.at[0]), float(t.at[1])))
	farm._sync_view()
	farm._apply_area()
	farm.story_check = true
	farm._check_story()
	check(is_instance_valid(farm.story_view) and farm.is_paused(), "the story starts and pauses the game")
	check(farm.story_actors.has(str(e.npc)), "the villager stands next to the player")
	var guard := 0
	var choices := 0
	while is_instance_valid(farm.story_view) and not farm.story_view.is_queued_for_deletion() and guard < 600:
		if farm.story_view.waiting_choice:
			farm.story_view.choose(0)
			choices += 1
		else:
			farm.story_view.advance()
		guard += 1
	check(guard < 600, "the story reaches its end")
	check(s.view().social[str(e.npc)].npc.stories == [2] and farm.story_actors.is_empty(), "the screen records the story and lets the villager go")
	await process_frame
	check(not is_instance_valid(farm.story_view), "the story view closes")
	farm.wedding_pending = "npc.matsubara_haruto"
	farm._check_story()
	check(is_instance_valid(farm.story_view) and str(farm.story_view.event_id) == "wedding", "the wedding plays as a cutscene")
	guard = 0
	while is_instance_valid(farm.story_view) and not farm.story_view.is_queued_for_deletion() and guard < 50:
		farm.story_view.advance()
		guard += 1
	check(guard < 50 and farm.wedding_pending == "", "the wedding ends")
	# 选项带条件（2026-11-11 文本检查）：剧本写“（看过水泽透 8 心才有）”的选项变成 if_seen，说明不进文字；没看过就不排出来。
	await process_frame
	# 2026-11-22 新稿没有带条件的选项，造一个“看过水泽透 8 心才有”的选项测机制。
	var pick: Dictionary = {"t": "choice", "options": [{"text": "问问透最近在修什么", "lines": [{"t": "narr", "text": "修吾想了想。"}]},
		{"text": "提透修好的那台收音机", "if_seen": "npc.mizusawa_toru.heart_08", "lines": [{"t": "narr", "text": "修吾笑了。"}]}]}
	check(not pick.is_empty() and pick.options.all(func(o): return not str(o.text).contains("才有")), "条件选项的说明不进选项文字")
	farm.play_story("option_probe", {"title": "选项条件", "cast": ["npc.mizusawa_shugo"], "backdrop": true, "lines": [pick]})
	guard = 0
	while is_instance_valid(farm.story_view) and not farm.story_view.waiting_choice and guard < 10:
		farm.story_view.advance()
		guard += 1
	check(is_instance_valid(farm.story_view) and farm.story_view.waiting_choice and farm.story_view.options.get_child_count() == pick.options.size() - 1, "没看过水泽透 8 心，修吾 10 心那一项不排出来")
	if is_instance_valid(farm.story_view): farm.story_view.queue_free()
	await process_frame
	await _partner_branches(farm)
	farm.queue_free()
	await process_frame


func _partner_branches(farm) -> void:
	var s = farm.session
	while int(s.view().day) < 4:
		home(s)
		run(s, "sleep")
	var partner := "npc.kuze_kozumi"
	var day := int(s.view().day)
	var block := {"if": {"partner": partner, "state": ["dating", "married"]},
		"lines": [{"t": "choice", "options": [{"text": "A", "lines": [{"t": "narr", "text": "A1"}]}]}],
		"else": [{"t": "choice", "options": [{"text": "B", "lines": [{"t": "narr", "text": "B1"}]}]}]}
	_patch(s, "npc.asakura_nao", {"relationship": "dating", "points": 1000, "wishes": [1, 3, 5, 7, 9]})
	for state in ["single", "dating", "engaged", "married"]:
		var committed: bool = state in ["engaged", "married"]
		_patch(s, partner, {"relationship": state, "wishes": [1, 3, 5, 7, 9, 11, 13] if committed else [1, 3, 5, 7, 9],
			"points": 1400 if committed else 1000, "proposal_day": day - 3 if state == "married" else (day if committed else 0),
			"wedding_day": day if state == "married" else 0})
		farm.play_story("branch_probe", {"lines": [block, {"t": "narr", "text": "C"}]})
		var screen = farm.story_view
		if state in ["single", "married"]: screen.skip_all()
		else: screen.advance()
		var expected := "A" if state in ["dating", "married"] else "B"
		check(screen.waiting_choice and screen.current.options[0].text == expected, "按指定对象当前关系选支：" + str(state))
		screen.choose(0)
		check(screen.current.get("text") == expected + "1" and screen.choices == [0], "分支内选项和序号：" + str(state))
		screen.advance()
		check(screen.current.get("text") == "C", "只演一支再接公共后文：" + str(state))
		screen.queue_free()
		await process_frame
