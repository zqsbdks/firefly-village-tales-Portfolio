extends SceneTree
## 整年自动试玩检查器（无界面）。用法见 tools/README.md；一般用 run_year_bot.py 同时跑三条路线并出报告。
##   Godot --headless --path . --script res://tools/qa/year_bot/year_bot.gd -- --route balanced --days 112 --out <目录> [--seed 文字] [--save-check 1]
##   被打断后加 --resume 1（同一个 --out）从最近的季末断点接着跑。
## 从新档开始，按一条年度路线每天玩：只用会话的正常命令，不改档、不给物品；走路和动作按正常速度过时间。
## 每天早上记关键状态，按 --save-check 天数做一次“存档→新会话读档→对照”；跑完把记录、问题和目标进度写成 result.json。

const BotSession = preload("bot_session.gd")
const Player = preload("bot_player.gd")
const LlmPlayer = preload("llm_bot.gd")
const Checks = preload("bot_checks.gd")
const Village = preload("res://runtime/villagers.gd")
const Economy = preload("res://runtime/game_economy.gd")
const Config = preload("res://runtime/game_config.gd")

var args := {"route": "balanced", "days": "112", "out": "", "seed": "20261109", "save-check": "1", "commit": "", "resume": "", "ckpt": "28"}


func _initialize() -> void:
	var raw := OS.get_cmdline_user_args()
	var i := 0
	while i < raw.size():
		var k := str(raw[i])
		if k.begins_with("--") and i + 1 < raw.size():
			args[k.trim_prefix("--")] = str(raw[i + 1])
			i += 2
		else:
			i += 1
	call_deferred("_run")


func _run() -> void:
	var route := str(args.route)
	if not Player.PROFILES.has(route):
		printerr("未知路线 ", route, "，可选：", ", ".join(Player.PROFILES.keys()))
		quit(2)
		return
	var days := int(args.days)
	var out := str(args.out)
	if out == "": out = ProjectSettings.globalize_path("res://.test_runs/year_bot/manual/" + route)
	DirAccess.make_dir_recursive_absolute(out)
	var seed_text := "%s|%s" % [route, str(args.seed)]
	var t_start := Time.get_ticks_msec()
	var chk = Checks.new()
	chk.route = route
	chk.repro_seed = str(args.seed)
	var s = BotSession.new()
	s.bot_seed = seed_text
	s.configure_map("clear_farm")
	# 自动存档写到自动玩家自己的目录，绝不碰玩家的 user://clear_farm_v17/autosave.json。
	# 目录带上工作目录的短指纹（2026-11-15 系统-23）：各工作目录工程名一样、user:// 共用，两个会话同时跑同一路线不再互相覆盖。
	var save_dir := "user://year_bot/%s_%s_%s" % [route, str(args.seed), ProjectSettings.globalize_path("res://").md5_text().left(6)]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_dir))
	s.autosave_path = save_dir + "/autosave.json"
	if not str(s.autosave_path).begins_with("user://year_bot/"):
		printerr("自动存档路径不对，停止以免覆盖玩家存档：", s.autosave_path)
		quit(4)
		return
	var ck := load_checkpoint(out) if str(args.get("resume", "")) == "1" else {}
	if not ck.is_empty():
		var loaded: Dictionary = s.load_game(str(ck.dir).path_join("game.json"))
		if not loaded.get("ok", false):
			printerr("读断点存档失败 ", loaded)
			quit(5)
			return
	else:
		var started: Dictionary = s.new_game({"name": "自动玩家", "gender": "unspecified"})
		if not started.get("ok", false):
			started = s.new_game({})
		if not started.get("ok", false):
			printerr("开新档失败 ", started)
			quit(3)
			return
	# --llm 1：大模型当大脑的试玩（llm_bot.gd）；--brain stub|codex，--codex 命令行路径
	var bot = (LlmPlayer if str(args.get("llm", "")) == "1" else Player).new()
	bot.setup(s, chk, route, seed_text)
	if str(args.get("llm", "")) == "1":
		bot.brain = str(args.get("brain", "stub"))
		bot.codex_path = str(args.get("codex", ""))   # codex 或 claude 命令行的路径
		bot.claude_model = str(args.get("model", "sonnet"))
		bot.llm_out = out
	var every := maxi(0, int(args["save-check"]))
	var stuck := 0
	var years := []
	if ck.is_empty():
		bot.build_farm_plan()
	else:
		_set_vars(bot, ck.bot)
		bot.rng.state = int(ck.rng_state)
		_set_vars(chk, ck.chk)
		years = ck.years
		stuck = int(ck.stuck)
		t_start = Time.get_ticks_msec() - int(float(ck.elapsed) * 1000.0)
		print("从断点 %s 接着跑（%s 早上）" % [str(ck.dir).get_file(), chk.day_text(bot.today())])
	print("年度自动试玩开始：路线 %s（%s），%d 天，种子 %s" % [route, Player.PROFILES[route].name, days, str(args.seed)])
	while bot.today() <= days:
		var d: int = bot.today()
		chk.cur_day = d
		chk.cur_minute = bot.now()
		var t_day := Time.get_ticks_msec()
		var morning := row(s, bot, chk)
		chk.note_inventory(s.view())
		if every > 0 and d % every == 0:
			chk.save_load_check(s, BotSession, save_dir + "/check.json")
		printerr("@@ day=%d route=%s" % [d, route])
		if d % 112 == 1: bot.noon_check_day = d
		bot.play_day()
		chk.note_inventory(s.view())
		# 当天收获当天出货的东西背包里看不到，以存档的获得记录为准
		for id in s._snapshot().get("acquisition_history", {}).get("known_items", {}):
			if not chk.obtained.has(id): chk.obtained[id] = d
		morning["cmds"] = chk.cmd_count
		morning["day_ms"] = Time.get_ticks_msec() - t_day
		morning["end_stamina"] = bot.last_sleep_stamina
		morning["perf"] = bot.perf.duplicate()
		bot.perf.clear()
		chk.record_day(morning)
		if bot.today() == d:
			stuck += 1
			chk.issue(Checks.KIND_ERROR, "一天过不去（睡觉后还是同一天）", "第 %d 天" % d, "按本路线玩到这一天", "stuck_day")
			bot.pass_time(1600.0)
			if stuck >= 3:
				printerr("连续 3 天过不去，停止")
				break
		if d % 7 == 0:
			print("  %s 已玩到 %s，钱 %d，用时 %.0f 秒" % [route, chk.day_text(bot.today()), bot.money(), (Time.get_ticks_msec() - t_start) / 1000.0])
		if d % 28 == 0 and bot.today() > d:
			s.save_game(save_dir + "/season_end_day%d.json" % d)
		if d % 112 == 0 and bot.today() > d:
			years.append(year_snapshot(s, bot, chk, d / 112, t_start))
		if d % maxi(1, int(args.ckpt)) == 0 and bot.today() > d:
			# 每季末一个断点，同时写一份阶段结果（运行器拿它出阶段报告）
			save_checkpoint(out, s, bot, chk, years, stuck, (Time.get_ticks_msec() - t_start) / 1000.0)
			write_result(out, build_result(s, bot, chk, years.duplicate(), days, t_start, save_dir, true))
	var final_years := years.duplicate()
	if bot.today() > 1 and (bot.today() - 1) % 112 != 0:
		final_years.append(year_snapshot(s, bot, chk, (bot.today() - 2) / 112 + 1, t_start).merged({"partial": true}))
	var result := build_result(s, bot, chk, final_years, days, t_start, save_dir, false)
	write_result(out, result)
	print("年度自动试玩结束：路线 %s，%d 条问题，用时 %.0f 秒，结果 %s" % [route, chk.issues.size(), result.seconds, out.path_join("result.json")])
	quit(0)


func build_result(s, bot, chk, years: Array, days: int, t_start: int, save_dir: String, partial: bool) -> Dictionary:
	var result := {
		"route": str(chk.route), "route_name": Player.PROFILES[str(chk.route)].name, "seed": str(args.seed), "days": days, "commit": str(args.commit),
		"partial": partial, "played_through": bot.today() - 1,
		"seconds": (Time.get_ticks_msec() - t_start) / 1000.0, "final": row(s, bot, chk), "daily": chk.daily, "issues": chk.issues,
		"goals": chk.goals, "needs": chk.needs, "obtained": chk.obtained, "festivals": chk.festivals,
		"cmd_stats": chk.cmd_stats, "fail_samples": chk.fail_samples, "sources": item_sources(s, chk),
		"exhausted_days": bot.exhausted_days, "bag_full_days": bot.bag_full_days.keys(), "passed_out_days": bot.passed_out_days, "money_short": bot.money_short,
		"festival_calendar": festival_calendar(days), "save_dir": ProjectSettings.globalize_path(save_dir),
		"unlocks": s.unlock_status(), "chronicle": s.chronicle_status(), "main_story": s.main_story_status(),
		"years": years, "npc_noon": bot.npc_noon,
	}
	var ItemNames = load("res://runtime/item_names.gd")
	var names := {}
	for id in chk.needs.keys() + chk.obtained.keys(): names[id] = ItemNames.name_of(str(id))
	result["item_names"] = names
	return result


## 先写临时文件再换名，运行器随时读到的都是完整的一份。
func write_result(out: String, result: Dictionary) -> void:
	var tmp := out.path_join("result_tmp.json")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(JSON.stringify(result, " "))
	f.close()
	DirAccess.remove_absolute(out.path_join("result.json"))
	DirAccess.rename_absolute(tmp, out.path_join("result.json"))


# ---------------------------------------------------------------- 断点续跑（2026-11-10）

## 断点里不存的自动玩家变量：会话、检查器、随机数（另存状态）、路线资料和各种缓存（读档后自己重建）。
const BOT_SKIP := ["s", "chk", "rng", "prof", "route", "perf", "_vc", "_vc_key", "_lt", "_lt_id", "_gates", "_gates_id", "_bag_cap", "_bag_cap_id",
	"_grids", "_grid_gates", "_route_cache", "_chars", "_chars_key", "_fish_spots", "_entry_points"]


func _vars_of(obj: Object, skip: Array) -> Dictionary:
	var out := {}
	for p in obj.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) or str(p.name) in skip: continue
		var val = obj.get(p.name)
		if val is Object or val is Callable: continue
		out[str(p.name)] = val
	return out


func _set_vars(obj: Object, vars: Dictionary) -> void:
	for k in vars: obj.set(k, vars[k])


## 每季末睡下后存一次：游戏存档、自动玩家和检查器的全部记录、年末快照；只留最近两个，latest.txt 指向最新的。
func save_checkpoint(out: String, s, bot, chk, years: Array, stuck: int, elapsed: float) -> void:
	var root := out.path_join("checkpoint")
	var dir := root.path_join("day_%04d" % int(bot.today()))
	DirAccess.make_dir_recursive_absolute(dir)
	var saved: Dictionary = s.save_game(dir.path_join("game.json"))
	if not saved.get("ok", false):
		printerr("断点存档失败 ", saved)
		return
	var f := FileAccess.open(dir.path_join("state.bin"), FileAccess.WRITE)
	f.store_var({"bot": _vars_of(bot, BOT_SKIP), "rng_state": bot.rng.state, "chk": _vars_of(chk, []), "years": years, "stuck": stuck, "elapsed": elapsed, "day": bot.today()})
	f.close()
	var p := FileAccess.open(root.path_join("latest.txt"), FileAccess.WRITE)
	p.store_string(dir.get_file())
	p.close()
	var all := Array(DirAccess.get_directories_at(root))
	all.sort()
	for i in range(0, all.size() - 2):
		var old := root.path_join(str(all[i]))
		for fn in DirAccess.get_files_at(old): DirAccess.remove_absolute(old.path_join(fn))
		DirAccess.remove_absolute(old)


func load_checkpoint(out: String) -> Dictionary:
	var root := out.path_join("checkpoint")
	if not FileAccess.file_exists(root.path_join("latest.txt")): return {}
	var dir := root.path_join(FileAccess.get_file_as_string(root.path_join("latest.txt")).strip_edges())
	var f := FileAccess.open(dir.path_join("state.bin"), FileAccess.READ)
	if f == null: return {}
	var data = f.get_var()
	f.close()
	if not data is Dictionary: return {}
	data["dir"] = dir
	return data


## 每天早上的关键状态（报告画季度曲线用）。
func row(s, bot, chk) -> Dictionary:
	var v: Dictionary = s.view()
	var skills := {}
	var skill_sum := 0
	for k in v.get("progression", {}).get("skills", []):
		skills[str(k.id)] = int(k.level)
		skill_sum += int(k.level)
	var met := 0
	var points := 0
	var stars := 0
	var max_stars := 0
	for id in v.get("social", {}):
		var e: Dictionary = v.social[id]
		var p := int(e.get("npc", {}).get("points", 0))
		if p > 0: met += 1
		points += p
		stars += int(e.get("stars", 0))
		max_stars = maxi(max_stars, int(e.get("stars", 0)))
	var regions := 0
	for r in v.get("progression", {}).get("regions", []):
		if r.get("restored", false): regions += 1
	var tool_sum := 0
	for t in v.get("tool_levels", {}): tool_sum += int(v.tool_levels[t])
	var opened := 0
	var unlocks: Dictionary = s.unlock_status()
	for k in unlocks:
		if unlocks[k].get("open", false): opened += 1
	var planted := 0
	for p in v.get("plots", []):
		if str(p.get("crop", "")) != "": planted += 1
	var quests_done := 0
	var wishes_done := 0
	for g in chk.goals:
		if int(chk.goals[g].done_day) > 0:
			if str(g).begins_with("quest|"): quests_done += 1
			elif str(g).begins_with("wish|"): wishes_done += 1
	var ch: Dictionary = s.chronicle_status()
	return {"day": int(v.day), "season": str(v.season), "weather": str(v.get("weather", "")), "money": int(v.money), "stamina": int(round(float(v.stamina))),
		"max_stamina": int(round(float(v.max_stamina))), "hp": int(round(float(v.hp))), "skills": skills, "skill_sum": skill_sum,
		"met": met, "friend_points": points, "stars_sum": stars, "max_stars": max_stars, "regions": regions, "gates": v.get("gates", []).size(),
		"tool_sum": tool_sum, "house": int(v.get("kitchen", {}).get("house", 0)), "greenhouse": v.get("greenhouse", {}).get("repaired", false),
		"unlocks_open": opened, "bag": int(v.get("bag", {}).get("capacity", 0)), "planted": planted, "animals": v.get("livestock", {}).get("animals", []).size(),
		"insects": v.get("insects", []).size(), "catalog": v.get("progression", {}).get("catalog", []).size(), "items_seen": chk.obtained.size(),
		"festivals": int(ch.get("festivals", {}).get("attended", 0)), "footprints": ch.get("footprints", {}).get("visited", []).size(),
		"quests_done": quests_done, "wishes_done": wishes_done, "shipped_total": int(v.get("shipping", {}).get("shipped_total", 0))}


## 每年最后一天睡下后（第二年第 1 天早上）的状态：主线、结局、三年评价、来信、商店、累计命令统计（报告按年相减）。
func year_snapshot(s, bot, chk, year: int, t_start: int) -> Dictionary:
	var v: Dictionary = s.view()
	var ms: Dictionary = s.main_story_status()
	var d: Dictionary = s._domains_for_tick()
	var pv: Dictionary = d.get("progression_view", {}) if d.get("ok", false) else {}
	var lt: Dictionary = s.letters_status()
	var letters: Array = lt.get("letters", [])
	var shops := {}
	for m in v.get("merchants", []): shops[str(m.get("name", m.get("id", "")))] = m.get("offers", []).size()
	var regions := 0
	for r in v.get("progression", {}).get("regions", []):
		if r.get("restored", false): regions += 1
	return {"year": year, "day": int(v.day), "money": int(v.money), "regions": regions,
		"restored_day": int(ms.get("restored_day", -1)), "joint_day": int(ms.get("joint_day", -1)), "on_time": ms.get("on_time", false),
		"seen": ms.get("seen", {}), "evaluation": ms.get("evaluation", {}), "normal_ending": pv.get("normal_ending", false), "hidden_ending": pv.get("hidden_ending", false),
		"letters": letters.size(), "letters_unread": int(lt.get("unread", 0)), "letter_days": letters.map(func(l): return int(l.get("day", 0))),
		"shops": shops, "cmd_stats": chk.cmd_stats.duplicate(true), "issues": chk.issues.size(), "seconds": (Time.get_ticks_msec() - t_start) / 1000.0}


## 需要的物品有哪些正常来源（静态查：商店货架、作物、野外采集点；报告给“拿不到”的物品写线索）。
func item_sources(s, chk) -> Dictionary:
	var out := {}
	var v: Dictionary = s.view()
	for m in v.get("merchants", []):
		for o in m.get("offers", []):
			var id := str(o.get("item_id", ""))
			if chk.needs.has(id): out[id] = out.get(id, []) + ["%s有卖（%s）" % [str(m.get("name", m.id)), "、".join(o.get("seasons", []))]]
	for c in Config.crops():
		if chk.needs.has(str(c)): out[str(c)] = out.get(str(c), []) + ["作物"]
	for p in v.get("forage_points", []):
		var id := str(p.get("item", ""))
		if chk.needs.has(id) and not ("采集点·" + str(p.area)) in out.get(id, []): out[id] = out.get(id, []) + ["采集点·" + str(p.area)]
	var OldMine = load("res://runtime/old_mine.gd")
	var mine_ids: Array = OldMine.TABLE.ore_art.keys() + ["stone"]
	for g in OldMine.TABLE.gems: mine_ids.append(str(g.item))
	for id in mine_ids:
		if chk.needs.has(id): out[id] = out.get(id, []) + ["旧矿"]
	for id in chk.needs:
		var meta: Dictionary = Economy.item_metadata(str(id))
		out[id] = out.get(id, []) + ["类别 %s" % str(meta.get("category", "未登记"))]
	return out


func festival_calendar(days: int) -> Array:
	var out := []
	for d in range(1, days + 1):
		var season: String = ["spring", "summer", "autumn", "winter"][((d - 1) / 28) % 4]
		var f := Village.festival_on(season, (d - 1) % 28 + 1)
		if f != "": out.append({"day": d, "id": f, "name": str(Village.festival(f).get("name", f))})
	return out
