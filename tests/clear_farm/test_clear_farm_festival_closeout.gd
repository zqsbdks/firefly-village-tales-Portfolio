extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 十场节日与联合祭典收口（2026-11-10，路线图 M1-07，docs/gameplay/节日收口核对.md）：
## 日期和开场散场照原件候选、每个时段 56 人到场、散场回家；预告信填充日期和会场，第 2、3 年接小节目附文，会场变了补通知。
## 读档不重复领奖（成绩、纪念页、纪念品信）；婚礼撞上节日两样都办；联合祭典 112 句在 test_clear_farm_villagers 里查。
const FestivalGames = preload("res://runtime/festival_games.gd")
const FestivalYears = preload("res://runtime/festival_years.gd")
const Villagers = preload("res://runtime/villagers.gd")
const Letters = preload("res://runtime/game_letters.gd")
const FestivalDecor = preload("res://runtime/festival_decor.gd")
const ClearWorld = preload("res://runtime/clear_world.gd")
const SEASONS := ["spring", "summer", "autumn", "winter"]
const SOURCE := "res://docs/design_source/festival_mail_v1_4/data/festivals/%s.json"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_calendar_matches_source()
	test_everyone_comes_and_goes()
	test_announce_letters()
	test_booth_art_registry()
	test_decor_art_and_blocks()
	test_harvest_scoring()
	test_reload_does_not_repeat_rewards()
	test_wedding_on_festival_day()
	test_registration_cutoff()
	test_exhibit_withdraw_and_lock()
	print("Clear farm festival closeout: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func minute_of(text: String) -> int:
	return int(text.get_slice(":", 0)) * 60 + int(text.get_slice(":", 1))


func day_of(f: Dictionary, year: int = 1) -> int:
	return (year - 1) * 112 + SEASONS.find(str(f.season)) * 28 + int(f.day)


## 九场有原件的：季节、日子、开场、散场和原件候选一致；盖章赛照补充规则的候选春 19。
func test_calendar_matches_source() -> void:
	var festivals: Dictionary = Villagers.config().festivals
	check(festivals.size() == 10, "十场年度节日")
	var compared := 0
	for fid in festivals:
		var f: Dictionary = festivals[fid]
		var path := SOURCE % str(fid).trim_prefix("festival.")
		if not FileAccess.file_exists(path): continue
		var calendar: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)).calendar
		var want_day := 28 if str(calendar.day_candidate) == "last_day" else int(calendar.day_candidate)
		check(str(f.season) == str(calendar.season) and int(f.day) == want_day, "%s 的日期照原件" % f.name)
		check(int(f.phases[0].from) == minute_of(str(calendar.open_time_candidate)) and int(f.phases[-1].to) == minute_of(str(calendar.close_time_candidate)), "%s 的开场散场照原件" % f.name)
		check(FestivalYears.core_minute(fid) == minute_of(str(calendar.show_time_candidate)), "%s 的核心开始照原件" % f.name)
		check(FestivalYears.cutoff_minute(fid) == minute_of(str(calendar.registration_cutoff_candidate)), "%s 的报名截止照原件" % f.name)
		compared += 1
	check(compared == 9, "九场都和原件对过")
	var rally: Dictionary = festivals["festival.spring_stamp_rally"]
	check(str(rally.season) == "spring" and int(rally.day) == 19, "盖章赛在春 19")
	check(FestivalYears.cutoff_minute("festival.spring_stamp_rally") == 720 and FestivalYears.cutoff_minute("main_story.joint") == -1, "盖章赛报名截止开发定 12:00，没有报名的为 -1")
	var days := {}
	for fid in festivals: days[day_of(festivals[fid])] = true
	check(days.size() == 10, "十场不撞日子")


## 每场每个时段 56 人都有位置；开场后全员在过节，散场后没人还在过节（含修复后换会场的版本）。
func test_everyone_comes_and_goes() -> void:
	var v = Villagers.new()
	check(v.configure().ok, "村民配置")
	var festivals: Dictionary = Villagers.config().festivals
	for fid in festivals:
		var f: Dictionary = festivals[fid]
		for repairs in [0, 11]:
			var phases: Array = Villagers.festival_phases(fid, repairs, [])
			check(phases.all(func(ph): return ph.positions.size() == 56), "%s 每个时段 56 人（修好 %d 处）" % [f.name, repairs])
		var day := day_of(f)
		var during := {"day": day, "minute": float(f.phases[0].from) + 20.0, "season": str(f.season), "weather": "sun", "festival": fid}
		var after := during.duplicate()
		after.minute = minf(1500.0, float(f.phases[-1].to) + 60.0)
		var here := 0
		var left := 0
		for npc in Villagers.ids():
			if str(v.where(npc, during).get("act", "")) == Villagers.FESTIVAL_ACT: here += 1
			if str(v.where(npc, after).get("act", "")) != Villagers.FESTIVAL_ACT: left += 1
		check(here == 56, "%s 开场后 56 人都在过节（实际 %d）" % [f.name, here])
		check(left == 56, "%s 散场后没人还在过节（实际 %d）" % [f.name, left])


func letter_of(day: int, id: String, state: Variant = null) -> Dictionary:
	var facts := {"events": {}, "stars": {}, "achievements": {}}
	if state != null: facts["venue_state"] = state
	for l in Letters.delivered(day, facts, {}):
		if str(l.id) == id: return l
	return {}


func test_announce_letters() -> void:
	var circus := letter_of(7, "festival_spring_circus_y1")
	check(not str(circus.get("title", "")).strip_edges().is_empty() and int(circus.get("day", 0)) == 7 and circus.get("attachments") == {}, "马戏团预告信前一天寄到，标题非空，附件为空")
	var body := str(circus.get("body", ""))
	check(["春 8 日", "终点站", "10:00", "16:00"].all(func(token): return body.contains(token)), "正文按游戏日期、会场、入场和截止时间填充")
	check(str(letter_of(63, "festival_autumn_harvest_y1").get("body", "")).contains("12:00"), "丰收祭的信写 12:00 截止送展")
	check(str(circus.get("sender", "")) == "村务所" and str(circus.get("signoff", "")).contains("藤野宗平"), "村长的信由村务所寄、落款村长")
	var mail: Dictionary = FestivalYears.festival("festival.spring_circus").mail
	var circus_definition := Villagers.festival("festival.spring_circus")
	check(body == str(mail.body).format(Letters._festival_tokens("festival.spring_circus", circus_definition, "终点站")), "第 1 年只有预告正文")
	var b_text := str(FestivalYears.festival("festival.spring_circus").programs.B.mail_appendix)
	var c_text := str(FestivalYears.festival("festival.spring_circus").programs.C.mail_appendix)
	check(str(letter_of(119, "festival_spring_circus_y2").get("body", "")).ends_with(b_text), "第 2 年接 B 套预告附文（原件）")
	check(str(letter_of(231, "festival_spring_circus_y3").get("body", "")).ends_with(c_text), "第 3 年接 C 套预告附文（原件）")
	check(str(letter_of(343, "festival_spring_circus_y4").get("body", "")) == body, "第 4 年回到第 1 年的信")
	check(str(letter_of(71, "festival_autumn_fishing_y1").get("sender", "")) == "滨野庄吉", "钓鱼大会的信由主持滨野庄吉寄")
	# 备展通知（2026-11-11 主管定，开发定·暂定）：丰收祭秋 1、冬展冬 7 再寄一封，写要带什么、空手也能来看；一年一封，别的节日没有。
	var prep := letter_of(57, "festival_autumn_harvest_prep_y1")
	check(int(prep.get("day", 0)) == 57 and str(prep.get("sender", "")) == "村务所" and ["秋 8 日", "流萤商店街", "12:00"].all(func(token): return str(prep.get("body", "")).contains(token)), "丰收祭提前 7 天寄备展通知，填上日期、会场和截止时间")
	var craft_prep := letter_of(91, "festival_winter_craft_exhibition_prep_y1")
	check(str(craft_prep.get("sender", "")) == "高桥由纪" and str(craft_prep.get("body", "")).contains("13:00"), "冬展冬 7 由主持高桥由纪寄备展通知")
	check(not letter_of(169, "festival_autumn_harvest_prep_y2").is_empty() and letter_of(57, "festival_autumn_harvest_prep_y2").is_empty(), "每年一封")
	var preps := 0
	for l in Letters.delivered(112, {}, {}):
		if str(l.id).contains("_prep_"): preps += 1
	check(preps == 2, "一年只有丰收祭、冬展两封备展通知（实际 %d）" % preps)
	var rally := letter_of(18, "festival_spring_stamp_rally_y1")
	check(str(rally.get("title", "")).contains("春山巡游盖章赛") and not rally.has("body"), "盖章赛只有已填好节日名的标题")
	var festivals: Dictionary = Villagers.config().festivals
	var filled := 0
	for year in [1, 2, 3]:
		for fid in festivals:
			var l := letter_of(day_of(festivals[fid], year) - 1, "festival_%s_y%d" % [str(fid).trim_prefix("festival."), year])
			if l.is_empty() or str(l.get("body", "")).contains("{"): continue
			if fid != "festival.spring_stamp_rally" and str(l.get("body", "")) == "": continue
			filled += 1
	check(filled == 30, "三年十场的预告信都寄到、占位都填上了（实际 %d）" % filled)
	# 会场：修好惊蛰宫后斗虫大会的信写惊蛰宫；信寄出后才修好的，当天早上补一封原件的变更通知。
	var cup_day := 28 + 6
	check(str(letter_of(cup_day - 1, "festival_summer_insect_tournament_y1").get("body", "")).contains("流萤商店街"), "没修好时写商店街")
	var restored := func(_on: int) -> Array: return [11, []]
	check(str(letter_of(cup_day - 1, "festival_summer_insect_tournament_y1", restored).get("body", "")).contains("惊蛰宫"), "修好后写惊蛰宫")
	check(letter_of(cup_day, "festival_summer_insect_tournament_y1_venue", restored).is_empty(), "会场没变不发变更通知")
	var just_restored := func(on: int) -> Array: return [11 if on >= cup_day else 10, []]
	var moved := letter_of(cup_day, "festival_summer_insect_tournament_y1_venue", just_restored)
	check(int(moved.get("day", 0)) == cup_day and moved.get("sender") == "村务所" and moved.get("attachments") == {} and str(moved.get("body", "")).contains("惊蛰宫"), "预告后才换会场，当天早上补寄有新会场的通知")
	# Q10：打通天镜湖（cedar_log）记在 gate_days，预告信按寄出当天早上状态快照，不随之后开图变掉
	var fish_session = new_session()
	var fish_day := 28 * 2 + 16
	to_day(fish_session, fish_day - 1)
	var before_body := ""
	for l in fish_session.letters_status().letters:
		if str(l.id) == "festival_autumn_fishing_y1": before_body = str(l.get("body", ""))
	check(before_body.contains("汐见港") and not before_body.contains("天镜湖"), "秋 15 早上未打通天镜湖，钓鱼大会预告信写汐见港")
	# 同天（秋 15）下午打通 cedar_log，开启天镜湖
	set_tool_level(fish_session, "axe", 1)
	goto(fish_session, "cicada_forest", Vector2(115.5, 40.5) * 16.0)
	run(fish_session, "gate_open", {"gate_id": "cedar_log"})
	check(int(fish_session._snapshot().get("gate_days", {}).get("cedar_log", 0)) == fish_day - 1, "gate_open 记录打通日期 gate_days=71")
	var same_day_body := ""
	for l in fish_session.letters_status().letters:
		if str(l.id) == "festival_autumn_fishing_y1": same_day_body = str(l.get("body", ""))
	check(same_day_body == before_body, "同一天打通天镜湖后重读秋 15 预告信，会场仍保持寄出当天的汐见港码头")
	to_day(fish_session, fish_day)
	var after_body := ""
	var venue_notice := ""
	for l in fish_session.letters_status().letters:
		if str(l.id) == "festival_autumn_fishing_y1": after_body = str(l.get("body", ""))
		elif str(l.id) == "festival_autumn_fishing_y1_venue": venue_notice = str(l.get("body", ""))
	check(after_body == before_body, "第二天（秋 16）重读秋 15 预告信，会场仍保持寄出当天的汐见港码头")
	check(venue_notice.contains("天镜湖"), "秋 16 早上补发了会场变更通知（天镜湖）")
	check(fish_session.save_game(temp_root + "/gate_days_festival.json").ok, "含 gate_days 的存档可保存")
	var loaded_fish := Session.new()
	loaded_fish.configure_map("clear_farm")
	check(loaded_fish.load_game(temp_root + "/gate_days_festival.json").ok, "含 gate_days 的存档可读回")
	check(int(loaded_fish._snapshot().get("gate_days", {}).get("cedar_log", 0)) == fish_day - 1, "读档后 gate_days 保留")


## 展台和图样卡的登记：没画好时查不到图，登记了并且图在才给路径。
func test_booth_art_registry() -> void:
	var booths := 0
	var cards := 0
	for fid in FestivalYears.art().get("booths", {}):
		for v in ["B", "C"]:
			if FestivalYears.booth_texture(str(fid), v) != "": booths += 1
	for card in FestivalYears.art().get("cards", {}):
		var parts := str(card).split(".annual.")
		if FestivalYears.card_texture(parts[0], parts[1].get_slice(".", 0), parts[1].get_slice(".", 1)) != "": cards += 1
	check(booths == 18 and cards == 54, "2026-11-11 接入的展台图：九场节日 B、C 年 18 个展台、54 张图样卡都登记了、图都在")
	var kept_art: Dictionary = FestivalYears._art
	var kept_read: bool = FestivalYears._art_read
	FestivalYears._art = {}
	FestivalYears._art_read = true
	check(FestivalYears.booth_texture("festival.spring_circus", "B") == "" and FestivalYears.card_texture("festival.spring_circus", "B", "ring") == "", "没登记时没有图")
	var real := "res://assets/minigames/festival/cup.png"
	FestivalYears._art = {"booths": {"festival.spring_circus": {"B": {"texture": real}, "C": {"texture": "res://assets/minigames/festival/annual/not_there.png"}}},
		"cards": {"festival.spring_circus.annual.B.ring": real}}
	check(FestivalYears.booth_texture("festival.spring_circus", "B") == real and FestivalYears.card_texture("festival.spring_circus", "B", "ring") == real, "登记了、图在：给路径")
	check(FestivalYears.booth_texture("festival.spring_circus", "C") == "" and FestivalYears.card_texture("festival.spring_circus", "B", "bird") == "", "登记了但图不在、或没登记这一张：没有图")
	FestivalYears._art = kept_art
	FestivalYears._art_read = kept_read


## 节日会场布置的图（2026-11-12 接入）：59 种都登记了、图在、不比占地宽；有了图就挡路，
## 所以村民的节日站位不能落在挡路布置的占地里，也不能被布置隔在走不到的小块里。
func test_decor_art_and_blocks() -> void:
	var kinds: Dictionary = FestivalDecor.config().kinds
	var missing: Array = []
	var oversize: Array = []
	for k in kinds:
		var path: String = FestivalDecor.texture(str(k))
		if path == "":
			missing.append(k)
			continue
		var tex: Texture2D = load(path)
		if tex.get_width() > int(kinds[k].size[0]) * 64 + 1: oversize.append(k)
	check(kinds.size() == 59 and missing.is_empty(), "59 种节日布置的图都登记了、图都在：%s" % [missing])
	check(oversize.is_empty(), "布置的图不比占地宽（每格 64 源像素）：%s" % [oversize])
	var inside: Array = []
	var cut_off: Array = []
	for fid in FestivalDecor.config().festivals:
		var areas := {}
		for row in FestivalDecor.config().festivals[fid]: areas[str(row.map)] = true
		for area in areas:
			var blocks: Array = []
			for piece in FestivalDecor.pieces(str(fid), area):
				if piece.blocks: blocks.append(piece.rect)
			var spots: Array = []
			for ph in Villagers.festival(str(fid)).get("phases", []):
				for npc in ph.positions:
					if str(ph.positions[npc][0]) == area: spots.append([str(npc), Vector2(float(ph.positions[npc][1]), float(ph.positions[npc][2]))])
			if blocks.is_empty() or spots.is_empty(): continue
			var w := int(ClearWorld.size(area).x / 16.0)
			var h := int(ClearWorld.size(area).y / 16.0)
			var base := PackedByteArray()
			var open := PackedByteArray()
			base.resize(w * h)
			open.resize(w * h)
			for i in w * h:
				var pos := Vector2((i % w) * 16 + 8, (i / w) * 16 + 8)
				base[i] = 1 if ClearWorld.walkable(area, pos) else 0
				open[i] = base[i]
				for r in blocks:
					if (r as Rect2).has_point(pos): open[i] = 0
			var base_id := label_grid(base, w, h)
			var open_id := label_grid(open, w, h)
			# 原来连着的一片里，摆上布置以后最大的那块算“走得到”
			var sizes := {}
			for i in w * h:
				if open[i] == 0: continue
				var key := Vector2i(base_id[i], open_id[i])
				sizes[key] = int(sizes.get(key, 0)) + 1
			var biggest := {}
			for key in sizes:
				if not biggest.has(key.x) or int(sizes[key]) > int(sizes[Vector2i(key.x, biggest[key.x])]): biggest[key.x] = key.y
			for spot in spots:
				var i := int(spot[1].y / 16.0) * w + int(spot[1].x / 16.0)
				if base[i] == 1 and open[i] == 0: inside.append("%s %s" % [fid, spot[0]])
				elif open[i] == 1 and int(biggest[base_id[i]]) != open_id[i]: cut_off.append("%s %s" % [fid, spot[0]])
	check(inside.is_empty(), "村民的节日站位不落在挡路布置的占地里：%s" % [inside])
	check(cut_off.is_empty(), "节日布置没有把村民隔在走不到的地方：%s" % [cut_off])


## 给格子图的连通块编号（四向），不可走的格是 0。
func label_grid(grid: PackedByteArray, w: int, h: int) -> PackedInt32Array:
	var id := PackedInt32Array()
	id.resize(w * h)
	id.fill(0)
	var next := 0
	for start in w * h:
		if grid[start] == 0 or id[start] != 0: continue
		next += 1
		id[start] = next
		var stack: Array = [start]
		while not stack.is_empty():
			var i: int = stack.pop_back()
			for step in [1, -1, w, -w]:
				var j: int = i + step
				if j < 0 or j >= w * h or grid[j] == 0 or id[j] != 0: continue
				if absi(step) == 1 and j / w != i / w: continue
				id[j] = next
				stack.append(j)
	return id


## 秋丰收祭照原件评分：品质 ×20 + 这一季收的 20 + 自己种的 20；80 金穗、50 银穗，缺自种来源不给档；对手四位、按存档和年份固定。
func test_harvest_scoring() -> void:
	var best := FestivalGames.harvest_record("pumpkin", 3, true, true, "seed", 1)
	check(int(best.score) == 100 and int(best.place) == 1 and FestivalYears.marks_for("harvest", best) == ["harvest_gold"], "顶级、当季、自己种：100 分并列第一，金穗")
	var old := FestivalGames.harvest_record("pumpkin", 2, false, true, "seed", 1)
	check(int(old.score) == 60 and FestivalYears.marks_for("harvest", old) == ["harvest_silver"], "上一季自己种的：60 分，银穗")
	var bought := FestivalGames.harvest_record("pumpkin", 3, false, false, "seed", 1)
	check(int(bought.score) == 60 and FestivalYears.marks_for("harvest", bought).is_empty(), "买来的：只算品质分，不给档")
	var rivals := FestivalGames.harvest_rivals("seed", 1)
	check(rivals.map(func(r): return str(r[0])) == ["田所仁", "田所澄江", "浦田实", "早濑梓"] and rivals.all(func(r): return int(r[1]) in [60, 80, 100]), "对手是原件候选的四位，分数在 60～100")
	check(rivals == FestivalGames.harvest_rivals("seed", 1), "同一存档同一年对手不变")
	check(int(bought.place) == 1 + rivals.filter(func(r): return int(r[1]) > 60).size(), "名次 = 1 + 分数严格更高的对手数")
	check(FestivalGames.valid_record("festival.autumn_harvest:1", best) and not FestivalGames.valid_record("festival.autumn_harvest:1", {"grown": 1}), "丰收祭记录读档能认，类型不对的拒绝")
	check(FestivalGames.host_remarks("festival.autumn_harvest", 2, best, {"first": 1}).any(func(t): return str(t).contains("100")), "第二年主持提去年的丰收祭成绩")
	# 收获来源：只有收获成功才记；丰收祭当天按记录算“这一季收的”“自己种的”。
	var s = new_session()
	var snap: Dictionary = s._snapshot()
	s._festival_record_harvested(snap, "buy", {"items": [{"id": "pumpkin", "quantity": 1, "quality": 0}]}, 3)
	check(not snap.has("festival_harvested"), "买来的不记来源")
	s._festival_record_harvested(snap, "harvest", {"items": [{"id": "pumpkin", "quantity": 1, "quality": 2}]}, 60)
	check(int(snap.festival_harvested.pumpkin["2"]) == 60 and s._valid_festival_harvested(snap.festival_harvested), "收获成功记下作物、品质和日子")
	check(not s._valid_festival_harvested({"pumpkin": {"9": 1}}) and not s._valid_festival_harvested({"not_a_crop": {"0": 1}}), "读档拒绝错误的收获来源")
	to_day(s, 56 + 8)
	to_minute(s, 600)
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game["festival_harvested"] = {"pumpkin": {"2": 60, "1": 20}}
	var patched = s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok", false), "收获来源夹具有效")
	s.ledger = patched
	fixture_resources(s, int(s.view().money), [{"id": "pumpkin", "quantity": 1, "quality": 2}])
	at_venue(s)
	var money := int(s.view().money)
	var joined = run(s, "festival_join", {"item_id": "pumpkin", "quality": 2})
	check(int(joined.result.exhibit.score) == 80 and joined.result.album.new_marks == ["金穗展签"] and int(s.view().money) == money and s._quantity("pumpkin") == 1, "这一季自己种的金品质南瓜：80 分、金穗展签、不发钱、作物还在")
	var path: String = temp_root + "/closeout_harvest.json"
	check(s.save_game(path).ok, "丰收祭后存档")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok and int(loaded.festival_status().record.score) == 80, "读档后丰收祭成绩还在")
	at_venue(loaded)
	reject(loaded, "festival_join", {"item_id": "pumpkin", "quality": 2}, "读档后不能再参展一次")


func to_day(s, day: int) -> void:
	while int(s.view().day) < day:
		check(s.advance_time(1200.0, false).ok, "advance to day %d" % day)


func to_minute(s, minute: int) -> void:
	while int(s.view().minute) < minute:
		check(s.advance_time(10.0, false).ok, "advance clock")


func at_venue(s) -> void:
	var f = s.festival_status()
	goto(s, str(f.area), Vector2(float(f.center[0]), float(f.center[1])))


func letter_ids(s) -> Array:
	return s.letters_status().letters.map(func(l): return str(l.id))


## 马戏团交了成绩以后存档、读档：成绩还在、不能再交、纪念页不重发；第二天的纪念品信只领一次，读档后也不能再领。
func test_reload_does_not_repeat_rewards() -> void:
	var s = new_session()
	to_day(s, 7)
	check(letter_ids(s).has("festival_spring_circus_y1"), "前一天收到马戏团预告信")
	to_day(s, 8)
	to_minute(s, 600)
	at_venue(s)
	var first = run(s, "festival_game", {"result": {"scores": [10, 5, 10, 10, 10, 10, 10, 10, 0]}})
	check(first.result.album.page_new, "第一次交成绩记进纪念页")
	var path: String = temp_root + "/closeout_festival_day.json"
	check(s.save_game(path).ok, "节日当天存档")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok, "读节日当天的存档")
	var status = loaded.festival_status()
	check(status.joined and int(status.record.total) == 75 and int(status.album.first) == 1, "读档后成绩和纪念页都在")
	at_venue(loaded)
	reject(loaded, "festival_game", {"result": {"scores": [10, 10, 10, 10, 10, 10, 10, 10, 10]}}, "读档后不能再交一次成绩")
	var page: Dictionary = loaded._snapshot().festival_album["festival.spring_circus"]
	check(int(page.first) == 1 and page.marks.size() == 1, "纪念页和印记没有多出来")
	var prize := str(Session.Config.festival_prize("spring"))
	if prize == "":
		check(true, "这一版没有春季节日纪念品")
		return
	home(loaded)
	run(loaded, "sleep")
	check(letter_ids(loaded).has("festival_prize_spring_y1"), "第二天村务所寄来节日纪念品")
	home(loaded)
	var before := int(loaded._quantity(prize))
	run(loaded, "letter_read", {"letter_id": "festival_prize_spring_y1"})
	check(int(loaded._quantity(prize)) == before + 1, "读信领到一件纪念品")
	reject(loaded, "letter_read", {"letter_id": "festival_prize_spring_y1"}, "同一封信不能再领")
	var path2: String = temp_root + "/closeout_after_prize.json"
	check(loaded.save_game(path2).ok, "领完存档")
	var again = Session.new()
	again.configure_map("clear_farm")
	check(again.load_game(path2).ok and int(again._quantity(prize)) == before + 1, "读档后纪念品还是一件")
	home(again)
	reject(again, "letter_read", {"letter_id": "festival_prize_spring_y1"}, "读档后也不能再领")
	check(letter_ids(again).count("festival_prize_spring_y1") == 1, "纪念品信只有一封")


func _patch_social(s, id: String, fields: Dictionary) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	for k in fields: doc.state.domains.game.social.npcs[id][k] = fields[k]
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "social fixture valid")
	s.ledger = candidate


func _who(s, id: String) -> Dictionary:
	for c in s.live_characters():
		if str(c.id) == id: return c
	return {}


## 婚礼撞上节日（规则：婚礼是早上的过场，节日 9 点以后才开场，两样都办）：春 5 求婚、春 8 结婚，当天马戏团照开，
## 配偶在会场过节，说原件的婚后同行句。
func test_wedding_on_festival_day() -> void:
	var s = new_session()
	var id := str(Villagers.id_by_name("松原晴人"))
	to_day(s, 5)
	_patch_social(s, id, {"points": 1000, "wishes": [1, 3, 5, 7, 9]})
	fixture_resources(s, 1000, [{"id": "bamboo_bracelet", "quantity": 1, "quality": 0}, {"id": "star_ring", "quantity": 1, "quality": 0}])
	to_minute(s, 600)
	var at := _who(s, id)
	goto(s, str(at.area), Vector2(at.position[0], at.position[1]))
	run(s, "talk", {"npc_id": id})
	run(s, "dating_start", {"npc_id": id})
	_patch_social(s, id, {"points": 1400, "wishes": [1, 3, 5, 7, 9, 11, 13]})
	at = _who(s, id)
	goto(s, str(at.area), Vector2(at.position[0], at.position[1]))
	var proposed = run(s, "propose", {"npc_id": id})
	check(int(proposed.result.romance.wedding_day) == 8, "春 5 求婚，婚礼定在春 8（马戏团那天）")
	for i in 3:
		home(s)
		run(s, "sleep")
	check(int(s.view().day) == 8 and str(s.view().social[id].npc.relationship) == "married", "春 8 早上照常结婚")
	check(str(s.festival_status().festival_id) == "festival.spring_circus", "同一天马戏团照常办")
	to_minute(s, 620)
	check(s.festival_status().open, "马戏团照常开场")
	var spouse := _who(s, id)
	check(str(spouse.activity) == Villagers.FESTIVAL_ACT and str(spouse.area) == str(s.festival_status().area), "配偶当天也在会场过节")
	goto(s, str(spouse.area), Vector2(spouse.position[0], spouse.position[1]))
	var said = run(s, "talk", {"npc_id": id}).result
	check(str(said.dialogue_key) == "festival" and str(said.line_id).contains(":married:"), "配偶在会场说原件的婚后同行句")


func error_of(s, action: String, args: Dictionary) -> String:
	return str(s.command(action, args).get("error", ""))


## 报名截止（2026-11-10 主管定照原件候选）：截止后没开始参加的不能再报，开始了的能做完；斗虫大会按今年排过签表算开始。
func test_registration_cutoff() -> void:
	check(FestivalGames.started("stamps", {"stamps": ["s1"]}) and not FestivalGames.started("stamps", {}), "盖过一个章就算开始")
	check(FestivalGames.started("lanterns", {"found": ["A"]}) and FestivalGames.started("fishing", {"started": 540}) and not FestivalGames.started("fishing", {}), "认过一盏灯、开过赛就算开始")
	check(not FestivalGames.started("prayer", {"done": true}) and FestivalGames.started("circus", {"done": true}) and not FestivalGames.started("circus", {}), "祈福截止就停；交一次就完的交过才算")
	var s = new_session()
	var rally := {"id": "festival.spring_stamp_rally", "festival_id": "festival.spring_stamp_rally", "game": "", "cutoff": 720}
	var stamped := {"festival_games": {FestivalGames.key("festival.spring_stamp_rally", 19): {"stamps": ["s1"]}}}
	check(s._festival_registration_open({}, rally, 700, 19) and not s._festival_registration_open({}, rally, 730, 19), "盖章赛 12:00 前能开始，之后不能")
	check(s._festival_registration_open(stamped, rally, 730, 19), "12:00 前盖过章的，截止后能接着盖完")
	var cup := {"id": "bug_cup", "festival_id": "festival.summer_insect_tournament", "game": "bug_cup", "cutoff": 720}
	check(s._festival_registration_open({"dojo": {"cup": {"year": 1}}}, cup, 800, 34) and not s._festival_registration_open({"dojo": {"cup": {"year": 1}}}, cup, 800, 146), "斗虫大会今年排过签表的截止后能比完，去年的不算")
	to_day(s, 8)
	to_minute(s, 970)
	at_venue(s)
	var status = s.festival_status()
	check(status.open and int(status.cutoff) == 960 and not status.registration_open, "马戏团 16:00 截止报名，会场还开着")
	check(error_of(s, "festival_game", {"result": {"scores": [10, 10, 10, 10, 10, 10, 10, 10, 10]}}) == "festival_registration_closed", "马戏团 16:00 后不能交正式成绩")
	to_day(s, 28 + 6)
	to_minute(s, 730)
	at_venue(s)
	check(error_of(s, "match_start", {"mode": "cup"}) == "festival_registration_closed", "斗虫大会 12:00 后不能检录")
	to_day(s, 56 + 8)
	to_minute(s, 730)
	at_venue(s)
	fixture_resources(s, int(s.view().money), [{"id": "turnip", "quantity": 1, "quality": 0}])
	check(error_of(s, "festival_join", {"item_id": "turnip", "quality": 0}) == "festival_registration_closed", "丰收祭 12:00 后不能送展")


## 丰收祭展品（2026-11-10 主管定照原件第 4 条）：交了只占用，截止前能撤回换一次（今年这件的展签收回），到散场这一份不能送人、卖、做菜；读档记着撤回过。
func test_exhibit_withdraw_and_lock() -> void:
	var s = new_session()
	to_day(s, 56 + 8)
	to_minute(s, 600)
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game["festival_harvested"] = {"turnip": {"2": 60}}
	var patched = s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok", false), "收获来源夹具有效")
	s.ledger = patched
	fixture_resources(s, int(s.view().money), [{"id": "turnip", "quantity": 1, "quality": 2}, {"id": "turnip", "quantity": 2, "quality": 0}])
	at_venue(s)
	var joined = run(s, "festival_join", {"item_id": "turnip", "quality": 2})
	check(int(joined.result.exhibit.score) == 80 and joined.result.album.new_marks == ["金穗展签"], "金品质萝卜 80 分，金穗展签")
	check(s.festival_status().withdraw, "截止前可以撤回")
	var host: Dictionary = _who(s, "npc.fujino_sohei")
	goto(s, str(host.area), Vector2(float(host.position[0]), float(host.position[1])))
	check(error_of(s, "gift", {"npc_id": "npc.fujino_sohei", "item_id": "turnip", "quality": 2}) == "exhibit_locked", "展着的那一份不能送人")
	run(s, "gift", {"npc_id": "npc.fujino_sohei", "item_id": "turnip", "quality": 0})
	check(s._quantity_at("turnip", 2) == 1 and s._quantity_at("turnip", 0) == 1, "别的品质照常能送")
	at_venue(s)
	var back = run(s, "festival_point", {"point": "withdraw", "choice": 0})
	check(str(back.result.exhibit_withdrawn.item_id) == "turnip" and int(back.result.exhibit_withdrawn.left) == 0, "撤回展品，只能换这一次")
	var status = s.festival_status()
	check(not status.joined and status.record.size() == 1 and int(status.record.get("withdrawn", 0)) == 1 and not status.withdraw,"撤回后今年没有展品，记着撤回过")
	var page: Dictionary = s._snapshot().festival_album["festival.autumn_harvest"]
	check(int(page.first) == 1 and not page.get("marks", {}).has("harvest_gold"), "今年这件的金穗展签收回，纪念页留着")
	var again = run(s, "festival_join", {"item_id": "turnip", "quality": 0})
	check(int(again.result.exhibit.score) == 0 and int(s.festival_status().record.withdrawn) == 1 and not s.festival_status().withdraw, "换一件再交，撤回次数用完了")
	check(error_of(s, "festival_point", {"point": "withdraw", "choice": 0}) == "exhibit_withdrawn", "不能撤回第二次")
	var held: Dictionary = s._festival_exhibit_held(s._snapshot(), s._domains_for_tick().clock)
	check(str(held.get("item_id", "")) == "turnip" and int(held.get("quality", -1)) == 0, "新交的那一份锁定")
	var path: String = temp_root + "/closeout_withdraw.json"
	check(s.save_game(path).ok, "撤回换展后存档")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok and loaded.festival_status().joined and int(loaded.festival_status().record.withdrawn) == 1, "读档后展品和撤回次数都在")
	to_minute(loaded, 730)
	at_venue(loaded)
	check(error_of(loaded, "festival_point", {"point": "withdraw", "choice": 0}) == "festival_registration_closed", "截止后不能撤回")
	to_minute(loaded, 1030)
	check(loaded._festival_exhibit_held(loaded._snapshot(), loaded._domains_for_tick().clock).is_empty(), "散场后不再锁定")
