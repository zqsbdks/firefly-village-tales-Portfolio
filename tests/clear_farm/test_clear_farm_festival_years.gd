extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 节日逐年变化（2026-11-09，M2-07，docs/gameplay/节日逐年变化.md）：第 1/2/3 年对应原件 A/B/C、第 4 年回 A；
## B、C 年的小节目、56 人年度句、交往婚后句、修复前后句；对手逐年加分、灯笼图案轮换；主持只按真实去年记录提成绩；
## 纪念页和印记只记一次；B、C 年站位只挪小节目主持和两位观看的人。会话部分从第 1 年马戏团走到第 2 年马戏团。
const FestivalGames = preload("res://runtime/festival_games.gd")
const FestivalYears = preload("res://runtime/festival_years.gd")
const Villagers = preload("res://runtime/villagers.gd")
const CIRCUS := "festival.spring_circus"
const MASAOMI := "npc.asakura_masaomi"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_year_cycle()
	test_npc_lines()
	test_rules_by_year()
	test_host_remarks()
	test_album_once()
	test_layout_by_year()
	test_venue_art()
	test_two_circus_years()
	print("Clear farm festival years: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func configured_text(festival: String, npc: String, key: String) -> String:
	return "\n".join(FestivalYears.festival(festival).npc[npc][key])


func test_year_cycle() -> void:
	check(FestivalYears.year_of(1) == 1 and FestivalYears.year_of(112) == 1 and FestivalYears.year_of(113) == 2 and FestivalYears.year_of(225) == 3 and FestivalYears.year_of(337) == 4, "一年 112 天")
	check([1, 2, 3, 4, 5].map(func(y): return FestivalYears.variant(y)) == ["A", "B", "C", "A", "B"], "第 1/2/3 年对应 A/B/C，第 4 年回 A")
	check(FestivalYears.program(CIRCUS, 1).is_empty() and FestivalYears.program(CIRCUS, 4).is_empty(), "A 年没有小节目")
	check(str(FestivalYears.program(CIRCUS, 2).title) == "纸环与影子" and str(FestivalYears.program(CIRCUS, 3).title) == "倒序谢幕", "马戏团 B 纸环与影子、C 倒序谢幕（原件）")
	var count := 0
	for fid in FestivalYears.data().festivals:
		for y in [2, 3]:
			var p := FestivalYears.program(fid, y)
			if not p.is_empty() and p.options.size() >= 4 and str(p.options[-1].id) == "leave_blank": count += 1
	check(count == 18, "九场各有 B、C 两套小节目，最后一项是留白")
	check(FestivalYears.core_minute(CIRCUS) == 960 and FestivalYears.core_minute("festival.spring_stamp_rally") == -1, "核心开始照原件 16:00；盖章赛没有原件节目")
	check(FestivalYears.before_core(CIRCUS, 959.0) and not FestivalYears.before_core(CIRCUS, 960.0), "16:00 起是核心之后")


func test_npc_lines() -> void:
	var y1 := FestivalYears.npc_lines(CIRCUS, MASAOMI, 8, 600.0, "single", false)
	check(y1.size() == 1 and y1[0].id == "%s:pre:%s" % [CIRCUS, MASAOMI] and not "\n".join(y1[0].text).strip_edges().is_empty(), "第 1 年核心前只有非空活动前句")
	var y2 := FestivalYears.npc_lines(CIRCUS, MASAOMI, 120, 600.0, "single", false)
	check(y2.size() == 2 and y2[1].id == "%s:annual_B:%s" % [CIRCUS, MASAOMI] and not "\n".join(y2[1].text).strip_edges().is_empty(), "第 2 年多一句 B 年度句")
	var y3 := FestivalYears.npc_lines(CIRCUS, MASAOMI, 232, 600.0, "single", false)
	check(y3.size() == 2 and y3[1].id == "%s:annual_C:%s" % [CIRCUS, MASAOMI] and not "\n".join(y3[1].text).strip_edges().is_empty(), "第 3 年换 C 年度句")
	check(FestivalYears.npc_lines(CIRCUS, MASAOMI, 344, 600.0, "single", false).size() == 1, "第 4 年回到 A，没有年度句")
	var after := FestivalYears.npc_lines(CIRCUS, MASAOMI, 120, 1000.0, "single", false)
	check(after.size() == 1 and after[0].id == "%s:post:%s" % [CIRCUS, MASAOMI] and not "\n".join(after[0].text).strip_edges().is_empty(), "核心之后说活动后句，年度句收起")
	var nao := "npc.asakura_nao"
	check(not FestivalYears.npc_lines(CIRCUS, nao, 8, 600.0, "single", false).any(func(l): return str(l.id).contains(":dating:") or str(l.id).contains(":married:")), "没交往不说同行句")
	check(str(FestivalYears.npc_lines(CIRCUS, nao, 8, 600.0, "dating", false)[0].id).contains(":dating:"), "交往对象先说原件交往句")
	check(str(FestivalYears.npc_lines(CIRCUS, nao, 8, 600.0, "engaged", false)[0].id).contains(":dating:"), "订婚按交往")
	check(str(FestivalYears.npc_lines(CIRCUS, nao, 8, 600.0, "married", false)[0].id).contains(":married:"), "配偶说原件婚后句")
	var cup := "festival.summer_insect_tournament"
	var kozumi := "npc.kuze_kozumi"
	check(FestivalYears.npc_lines(cup, kozumi, 34, 600.0, "single", false).any(func(l): return str(l.id).contains(":ruined:")), "惊蛰宫没修好说修复前的话")
	check(FestivalYears.npc_lines(cup, kozumi, 34, 600.0, "single", true).any(func(l): return str(l.id).contains(":restored:")), "完全修好后换修复后的话")
	var all_years := 0
	for fid in FestivalYears.data().festivals:
		for npc in FestivalYears.festival(fid).npc:
			if FestivalYears.npc_lines(fid, npc, 113 + 7, 0.0, "single", false).size() >= 2: all_years += 1
	check(all_years == 9 * 56, "九场 56 人第 2 年核心前都有活动前句和年度句")


func test_rules_by_year() -> void:
	check(FestivalGames.rivals("fishing", 1) == FestivalGames.FISH_RIVALS, "第 1 年钓鱼对手照旧")
	check(FestivalGames.rivals("fishing", 2).map(func(r): return int(r[1])) == [225, 185, 145] and FestivalGames.rivals("fishing", 3).map(func(r): return int(r[1])) == [240, 200, 160], "钓鱼对手第 2、3 年各加 15、30")
	check(FestivalGames.rivals("fishing", 4) == FestivalGames.FISH_RIVALS, "第 4 年回到第 1 年")
	check(FestivalGames.rivals("craft", 3).map(func(r): return int(r[1])) == [100, 80, 60], "冬展对手第 3 年加 20，最高 100")
	var facts := {"record": {"started": 540, "fish": [90, 70, 60]}, "year": 1}
	check(int(FestivalGames.finish("fishing", {}, facts).record.place) == 1, "220 分第 1 年第一")
	facts.year = 2
	check(int(FestivalGames.finish("fishing", {}, facts).record.place) == 2, "同样 220 分第 2 年只排第二")
	var entry := {"item_id": "baked_potato", "quality": 3, "material": 0, "purpose": 0}
	var craft_facts := {"inventory": {"baked_potato": {3: 1}}, "categories": {"baked_potato": "food"}, "crafted": true, "year": 3}
	check(int(FestivalGames.finish("craft", entry, craft_facts).record.place) == 1 and int(FestivalGames.finish("craft", entry, craft_facts).record.score) == 100, "满分 100 和第 3 年最强对手并列第一")
	craft_facts.crafted = false
	check(int(FestivalGames.finish("craft", entry, craft_facts).record.place) == 2, "80 分第 3 年排第二")
	check(["A", "B", "C"].map(func(p): return FestivalGames.lantern_pattern(p, 1)) == [0, 1, 2], "第 1 年三盏灯照旧：叶、月、波")
	check(["A", "B", "C"].map(func(p): return FestivalGames.lantern_pattern(p, 2)) == [1, 2, 0] and ["A", "B", "C"].map(func(p): return FestivalGames.lantern_pattern(p, 3)) == [2, 0, 1], "图案每年轮换一位")
	check(FestivalGames.lantern_pattern("A", 4) == 0, "第 4 年回到第 1 年")
	check(FestivalGames.lantern_hint("A", 2) == str(FestivalGames.LANTERNS.B[2]), "提示跟着图案走（第 2 年灯 A 是月）")


func test_host_remarks() -> void:
	var welcome := FestivalYears.host_line(CIRCUS, "welcome")
	var again := FestivalYears.host_line(CIRCUS, "repeat_year")
	check(FestivalGames.host_remarks(CIRCUS, 1, {}, {}) == [welcome], "第一次来只说原件欢迎句")
	var fresh := FestivalGames.host_remarks(CIRCUS, 2, {}, {})
	check(fresh == [welcome], "第 2 年第一次来只说欢迎词")
	var back := FestivalGames.host_remarks(CIRCUS, 2, {"total": 55, "done": true}, {"first": 1})
	check(back[0] == again and back.any(func(t): return str(t).contains("55")), "往年来过：复访句和去年的正式成绩")
	check(FestivalGames.host_remarks(CIRCUS, 3, {}, {"first": 1}).has(str(FestivalYears.dev(CIRCUS).third_year)), "第 3 年主持说第三年的话")
	check(not FestivalGames.host_remarks(CIRCUS, 6, {}, {"first": 1}).has(str(FestivalYears.dev(CIRCUS).third_year)), "第三年的话只在第 3 年")
	var fish := FestivalGames.host_remarks("festival.autumn_fishing", 2, {"score": 220, "place": 1, "done": true}, {"first": 1})
	check(fish.has(str(FestivalYears.dev("festival.autumn_fishing").last_year).format({"score":220, "place":1})) and fish.has(str(FestivalYears.dev("festival.autumn_fishing").year_change["2"])), "钓鱼大会填去年分数名次，并给第 2 年提示")
	var boat := FestivalGames.host_remarks("festival.sea_boat_banquet", 2, {"companion": "npc.hamano_minato", "dish": 0, "talk": 0, "done": true}, {"first": 1})
	check(boat.any(func(t): return str(t).contains(Villagers.name_of("npc.hamano_minato"))), "舟宴提去年同船的人")
	check(FestivalGames.host_remarks("festival.summer_insect_tournament", 2, {}, {}, true).has(str(FestivalYears.dev("festival.summer_insect_tournament").last_year_win)), "去年夺冠被提起")
	check(FestivalGames.host_remarks("festival.autumn_night_parade", 2, {}, {}).has(str(FestivalYears.dev("festival.autumn_night_parade").year_change["2"])), "百鬼夜行第 2 年提醒灯的图案换了")


func test_album_once() -> void:
	check(FestivalYears.marks_for("circus", {"total": 75}) == ["circus_brilliant"] and FestivalYears.marks_for("circus", {"total": 45}) == ["circus_skilled"] and FestivalYears.marks_for("circus", {"total": 30}).is_empty(), "马戏团 40/70 分档，只给达到的那一档")
	check(FestivalYears.marks_for("fishing", {"place": 2}) == ["fish_silver"] and FestivalYears.marks_for("fishing", {"place": 4}).is_empty(), "钓鱼前三名鱼纹")
	check(FestivalYears.marks_for("craft", {"score": 85}) == ["craft_fine"] and FestivalYears.marks_for("craft", {"score": 60}) == ["craft_good"], "冬展 80 佳作、50 匠心（原件）")
	var a := FestivalYears.album_add({}, CIRCUS, 1, true, ["circus_skilled"])
	check(a.page_new and a.new_marks == ["circus_skilled"] and int(a.album[CIRCUS].first) == 1, "第一次：纪念页和熟练印记")
	var b := FestivalYears.album_add(a.album, CIRCUS, 2, true, ["circus_skilled"])
	check(not b.page_new and b.new_marks.is_empty() and int(b.album[CIRCUS].first) == 1 and int(b.album[CIRCUS].marks.circus_skilled) == 1, "第二年同样成绩不再发纪念页和印记")
	var c := FestivalYears.album_add(b.album, CIRCUS, 2, true, ["circus_brilliant"])
	check(c.new_marks == ["circus_brilliant"] and int(c.album[CIRCUS].marks.circus_brilliant) == 2, "新的一档第一次达到时记下")
	check(FestivalYears.valid_album(c.album), "纪念页结构有效")
	check(not FestivalYears.valid_album({CIRCUS: {"first": 0}}) and not FestivalYears.valid_album({CIRCUS: {"marks": {"gold_cup": 1}}}) and not FestivalYears.valid_album({"x": {}}), "读档拒绝错误的纪念页")


func test_layout_by_year() -> void:
	var f := Villagers.festival(CIRCUS)
	var display: Dictionary = f.get("annual_display", {})
	check(display.has("B") and display.has("C") and str(display.B.art) == FestivalYears.booth_texture(CIRCUS, "B") and str(display.C.art) == FestivalYears.booth_texture(CIRCUS, "C") and str(display.B.art) != "", "B、C 年各有一个小节目展台，记的是登记的展台图")
	var host := str(display.B.host)
	var base: Array = Villagers.festival_phases(CIRCUS, 0, [], "A")[0].positions[host]
	var moved: Array = Villagers.festival_phases(CIRCUS, 0, [], "B")[0].positions[host]
	var rect: Array = display.B.rect
	var board := Vector2((float(rect[0]) + 1.0) * 16.0, (float(rect[1]) + 0.5) * 16.0)
	check(Vector2(moved[1], moved[2]).distance_to(board) <= 48.0, "B 年主持站到展台旁")
	var changed := 0
	var b_pos: Dictionary = Villagers.festival_phases(CIRCUS, 0, [], "B")[0].positions
	var a_pos: Dictionary = Villagers.festival_phases(CIRCUS, 0, [], "A")[0].positions
	for id in a_pos:
		if a_pos[id] != b_pos[id]: changed += 1
	check(changed >= 1 and changed <= 3 and a_pos.size() == 56 and b_pos.size() == 56, "只挪主持和两位观看的人，56 人都在")
	check(Villagers.festival_phases(CIRCUS, 0, [], "A")[0].positions[host] == base, "合并年度站位不改基础站位")
	check(str(Villagers.festival_phases("festival.summer_insect_tournament", 11, [], "B")[0].center[0]) == "misake", "修好惊蛰宫后换会场优先于年度站位")

func test_venue_art() -> void:
	var ids := ["summer_insect_tournament", "spring_water_fireworks", "autumn_fishing", "year_end_prayer"]
	var world := preload("res://runtime/clear_world.gd")
	for id in ids:
		var fid := "festival." + str(id)
		var phase: Dictionary = Villagers.festival_phases(fid, 11, ["mirror_lake"], "B")[0]
		var area := str(phase.center[0])
		var booth := FestivalYears.venue_booth(fid, area, true)
		check(not booth.is_empty(), "换场展台存在 " + fid)
		if booth.is_empty(): continue
		var tex: Texture2D = load(str(booth.texture))
		var foot := Vector2(float(booth.foot_tile[0]), float(booth.foot_tile[1])) * 16.0
		check(tex.get_width() == 128 and tex.get_height() <= 176, "换场展台按两格画布 " + fid)
		check(world.walkable(area, foot + Vector2(-8, -8)) and world.walkable(area, foot + Vector2(8, -8)), "换场展台落在现有地面 " + fid)
		check(phase.positions.values().all(func(p): return p[0] != area or absf(float(p[1]) - foot.x) >= 16.0 or absf(float(p[2]) - foot.y + 8.0) >= 8.0), "展台落脚与村民站位分开 " + fid)
		var old_area := str(Villagers.festival_phases(fid, 0, [], "B")[0].center[0])
		check(FestivalYears.venue_booth(fid, old_area, false).is_empty(), "基础会场不读换场展台 " + fid)
	for choice in ["start", "turn", "stop"]:
		var path := FestivalYears.card_texture("festival.summer_insect_tournament", "B", choice)
		var card: Texture2D = load(path) if path.ends_with("_v2.png") else null
		check(card != null and card.get_size() == Vector2(96, 128), "动作观察册更新卡片 " + choice)


func _who(s, id: String) -> Dictionary:
	for c in s.live_characters():
		if str(c.id) == id: return c
	return {}


func to_day(s, day: int) -> void:
	while int(s.view().day) < day:
		check(s.advance_time(1200.0, false).ok, "advance to day %d" % day)


func to_minute(s, minute: int) -> void:
	while int(s.view().minute) < minute:
		check(s.advance_time(10.0, false).ok, "advance clock")


func at_venue(s) -> void:
	var f = s.festival_status()
	goto(s, str(f.area), Vector2(float(f.center[0]), float(f.center[1])))


func talk_lines(s, id: String, times: int) -> Array:
	var who := _who(s, id)
	goto(s, str(who.area), Vector2(who.position[0], who.position[1]))
	var out := []
	for i in times: out.append(run(s, "talk", {"npc_id": id}).result)
	return out


func test_two_circus_years() -> void:
	var s = new_session()
	to_day(s, 8)
	to_minute(s, 600)
	at_venue(s)
	var status = s.festival_status()
	check(int(status.year) == 1 and str(status.variant) == "A" and status.annual.is_empty(), "第 1 年马戏团是 A 版，没有小节目")
	check(status.remarks == [FestivalYears.host_line(CIRCUS, "welcome")], "第一次来主持说欢迎句")
	reject(s, "festival_point", {"point": "annual", "choice": 0}, "第 1 年没有小节目")
	var talks := talk_lines(s, MASAOMI, 3)
	check(str(talks[0].dialogue_key) == "first" and str(talks[1].dialogue_key) == "festival" and str(talks[1].text) == configured_text(CIRCUS, MASAOMI, "pre"), "第 1 年会场上说配置表的活动前句")
	check(str(talks[2].dialogue_key) != "festival", "第 1 年没有年度句，接着是普通聊天")
	at_venue(s)
	var money := int(s.view().money)
	var first = run(s, "festival_game", {"result": {"scores": [10, 5, 10, 10, 10, 10, 10, 10, 0]}})
	check(first.result.album.page_new and first.result.album.new_marks == ["精彩印记"] and int(s.view().money) == money, "第一次 75 分：纪念页和精彩印记，不给钱")
	to_day(s, 112 + 8)
	to_minute(s, 600)
	at_venue(s)
	status = s.festival_status()
	check(int(status.year) == 2 and str(status.variant) == "B" and str(status.annual.title) == "纸环与影子" and status.annual.open, "第 2 年马戏团有小节目“纸环与影子”")
	check(status.remarks[0] == FestivalYears.host_line(CIRCUS, "repeat_year") and status.remarks.any(func(t): return str(t).contains("75")), "主持说复访句并填去年成绩 75")
	var display: Dictionary = Villagers.festival(CIRCUS).annual_display.B
	var host := _who(s, str(display.host))
	var board := Vector2((float(display.rect[0]) + 1.0) * 16.0, (float(display.rect[1]) + 0.5) * 16.0)
	check(str(host.area) == str(display.area) and Vector2(host.position[0], host.position[1]).distance_to(board) <= 48.0, "第 2 年主持站在小节目展台旁")
	check(str(status.annual.display.area) == str(display.area) and status.annual.display.rect.map(func(n): return int(n)) == display.rect.map(func(n): return int(n)) and str(status.annual.option_ids[0]) == "ring", "节日状态给出展台位置和选项编号（画展台、图样卡用）")
	reject(s, "festival_point", {"point": "annual", "choice": 9}, "没有这个选项")
	money = int(s.view().money)
	var picked = run(s, "festival_point", {"point": "annual", "choice": 0})
	check(str(picked.result.festival_annual.option) == "ring" and str(picked.result.festival_annual.response) == "\n".join(FestivalYears.program(CIRCUS, 2).options[0].response) and int(s.view().money) == money, "选择编号 ring 得到配置表的确认句，金钱保持原值")
	reject(s, "festival_point", {"point": "annual", "choice": 1}, "选了就定，不能改")
	check(str(s.festival_status().annual.chosen) == "ring", "今年选的图样记在纪念页")
	talks = talk_lines(s, MASAOMI, 2)
	check(str(talks[0].text) == configured_text(CIRCUS, MASAOMI, "pre") and str(talks[1].text) == configured_text(CIRCUS, MASAOMI, "B"), "第 2 年先说活动前句，再说 B 年度句")
	at_venue(s)
	var again = run(s, "festival_game", {"result": {"scores": [10, 5, 10, 10, 10, 10, 10, 10, 0]}})
	check(not again.result.has("album"), "第二年同样成绩不再发纪念页和印记")
	var album: Dictionary = s._snapshot().festival_album[CIRCUS]
	check(int(album.first) == 1 and int(album.marks.circus_brilliant) == 1 and str(album.annual["2"]) == "ring", "纪念页仍是第 1 年起，印记不重复")
	var path: String = temp_root + "/festival_years.json"
	check(s.save_game(path).ok, "保存两年的节日")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok, "读两年的节日存档")
	var kept: Dictionary = loaded._snapshot().get("festival_album", {}).get(CIRCUS, {})
	check(int(kept.get("first", 0)) == 1 and int(kept.get("marks", {}).get("circus_brilliant", 0)) == 1 and str(kept.get("annual", {}).get("2", "")) == "ring", "读档保留纪念页和小节目选择")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.festival_album[CIRCUS].marks["gold_cup"] = 1
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var bad: String = temp_root + "/festival_years_bad.json"
	var f := FileAccess.open(bad, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
	check(not loaded.load_game(bad).ok, "读档拒绝不认识的印记")
