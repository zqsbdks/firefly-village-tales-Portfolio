extends RefCounted
## 整年自动试玩的记录与检查（tools/qa/year_bot）：每条命令的结果、每天的关键状态、问题清单、存档读档对照。
## 问题分七类（同任务单）：卡死或报错、物品拿不到、解锁走不通、委托/心愿/主线做不了、钱或体力不够、节日参加不了、存档读档不一致。

const KIND_ERROR := "卡死或报错"
const KIND_ITEM := "必需物品拿不到"
const KIND_UNLOCK := "解锁走不通"
const KIND_TASK := "委托心愿主线做不了"
const KIND_RESOURCE := "钱或体力不够"
const KIND_FESTIVAL := "节日参加不了"
const KIND_SAVE := "存档读档不一致"
const KIND_NAV := "走不到"

## 返回这些错误码说明会话内部状态出了问题（不是玩家条件不够），一律记成“报错”。
const INTERNAL_HINTS := ["mismatch", "sequence", "invalid_state", "corrupt", "ledger", "candidate", "schema", "_invalid", "no_game", "calendar_limit", "acquisition"]

var route := ""
var issues: Array = []
var daily: Array = []
var cmd_stats := {}
var fail_samples := {}
var obtained := {}
var needs := {}
var goals := {}
var festivals := []
var _issue_keys := {}
var cur_day := 1
var cur_minute := 360
var cur_area := "farm"
var cmd_count := 0
var repro_seed := ""


func clock_text(minute: int) -> String:
	return "%02d:%02d" % [minute / 60, minute % 60]


func day_text(day: int) -> String:
	var season: String = ["春", "夏", "秋", "冬"][((day - 1) / 28) % 4]
	return "第%d年%s%d日（总第%d天）" % [(day - 1) / 112 + 1, season, (day - 1) % 28 + 1, day]


func issue(kind: String, title: String, detail: String, repro: String = "", key: String = "") -> void:
	var k := key if key != "" else kind + "|" + title
	if _issue_keys.has(k):
		var e: Dictionary = issues[_issue_keys[k]]
		e.count = int(e.count) + 1
		e.last_day = cur_day
		return
	_issue_keys[k] = issues.size()
	issues.append({"kind": kind, "title": title, "detail": detail, "repro": repro, "day": cur_day, "when": day_text(cur_day) + " " + clock_text(cur_minute),
		"area": cur_area, "count": 1, "last_day": cur_day, "route": route})


func has_issue(key: String) -> bool:
	return _issue_keys.has(key)


func internal_code(code: String) -> bool:
	for h in INTERNAL_HINTS:
		if code.find(h) >= 0 and not code in ["invalid_plot", "invalid_capture_point", "invalid_festival_result", "invalid_session"]: return true
	return false


func command(action: String, args: Dictionary, r: Variant) -> void:
	cmd_count += 1
	var st: Dictionary = cmd_stats.get(action, {"ok": 0, "fail": 0, "errors": {}})
	if not r is Dictionary:
		st.fail = int(st.fail) + 1
		issue(KIND_ERROR, "命令 %s 没有返回结果（多半是脚本出错）" % action, "参数 %s" % JSON.stringify(args),
			"用 year_bot.gd 跑同一路线同一种子到这一天，看日志里这条命令前后的 SCRIPT ERROR")
	elif r.get("ok", false):
		st.ok = int(st.ok) + 1
	else:
		st.fail = int(st.fail) + 1
		var code := str(r.get("error", "unknown"))
		st.errors[code] = int(st.errors.get(code, 0)) + 1
		var sk := action + "|" + code
		if not fail_samples.has(sk): fail_samples[sk] = {"day": cur_day, "minute": cur_minute, "area": cur_area, "args": args.duplicate(true)}
		if internal_code(code):
			issue(KIND_ERROR, "命令 %s 报内部错误 %s" % [action, code], "参数 %s，返回 %s" % [JSON.stringify(args), JSON.stringify(r).substr(0, 300)],
				"新档按本路线玩到这一天，在%s 执行 %s" % [cur_area, action], "internal|" + action + "|" + code)
	cmd_stats[action] = st


## 记下物品第一次到手的日子（看背包，不看来源）。
func note_inventory(v: Dictionary) -> void:
	for e in v.get("inventory", []):
		var id := str(e.get("id", ""))
		if id != "" and not obtained.has(id): obtained[id] = cur_day


## 某个目标要这个物品（第一次记下的日子、哪些目标）。
func need(item_id: String, goal: String) -> void:
	if item_id == "" or item_id.begins_with("wish_"): return
	var e: Dictionary = needs.get(item_id, {"first_day": cur_day, "goals": []})
	if not goal in e.goals and e.goals.size() < 12: e.goals.append(goal)
	needs[item_id] = e


## 目标状态：started 第一次想做的日子、done 做成的日子、blocked 最近一次没做成的原因。
func goal(key: String, title: String, state: String, reason: String = "") -> void:
	var g: Dictionary = goals.get(key, {"title": title, "first_day": cur_day, "done_day": 0, "last_reason": "", "tries": 0, "reasons": {}})
	if state == "done":
		if int(g.done_day) == 0: g.done_day = cur_day
	else:
		g.tries = int(g.tries) + 1
		g.last_reason = reason
		g.last_day = cur_day
		if reason != "": g.reasons[reason] = int(g.reasons.get(reason, 0)) + 1
	goals[key] = g


func record_day(row: Dictionary) -> void:
	daily.append(row)


## 存档读档对照用的状态摘要：只取存档该保存的东西（不取村民走到哪、缓存之类）。
func state_digest(s) -> Dictionary:
	var v: Dictionary = s.view()
	var inv := {}
	for e in v.get("inventory", []): inv["%s:%d" % [e.id, int(e.quality)]] = int(inv.get("%s:%d" % [e.id, int(e.quality)], 0)) + int(e.quantity)
	var plots := {}
	for p in v.get("plots", []): plots[str(p.id)] = [str(p.get("crop", "")), str(p.get("stage", "")), bool(p.get("watered", false)), bool(p.get("tilled", false))]
	var social := {}
	for id in v.get("social", {}):
		var e: Dictionary = v.social[id]
		social[id] = [int(e.get("stars", 0)), int(e.get("npc", {}).get("points", 0)), e.get("npc", {}).get("wishes", []).duplicate()]
	var skills := {}
	for k in v.get("progression", {}).get("skills", []): skills[str(k.id)] = [int(k.level), int(k.xp)]
	var regions := []
	for r in v.get("progression", {}).get("regions", []):
		if r.get("restored", false): regions.append(str(r.id))
	var quests := []
	for q in v.get("progression", {}).get("quests", []): quests.append([str(q.get("instance_id", q.get("id", ""))), str(q.get("status", q.get("state", "")))])
	var insects := []
	for b in v.get("insects", []): insects.append([str(b.id), str(b.get("species", "")), int(b.get("level", 0))])
	insects.sort()
	var animals := []
	for a in v.get("livestock", {}).get("animals", []): animals.append([str(a.id), str(a.get("species", ""))])
	animals.sort()
	var letters := []
	for l in s.letters_status().get("letters", []): letters.append([str(l.id), bool(l.get("read", false))])
	return {"day": int(v.day), "minute": int(v.minute), "money": int(v.money), "stamina": int(round(float(v.stamina))), "max_stamina": int(round(float(v.max_stamina))),
		"hp": int(round(float(v.hp))), "area": str(v.get("area", "")), "inventory": inv, "plots": plots, "trees": v.get("trees", []).map(func(t): return [str(t.id), int(t.get("growth", 0)), int(t.get("fruit", 0))]),
		"animals": animals, "tool_levels": v.get("tool_levels", {}), "kitchen": v.get("kitchen", {}), "gates": v.get("gates", []), "wish_appointments": v.get("wish_appointments", {}),
		"insects": insects, "regions": regions, "quests": quests, "skills": skills, "social": social, "machines": v.get("machines", []).size(), "greenhouse": v.get("greenhouse", {}).get("repaired", false),
		"bag": int(v.get("bag", {}).get("capacity", 0)), "letters": letters, "footprints": s.chronicle_status().get("footprints", {}).get("visited", []),
		"festivals_attended": int(s.chronicle_status().get("festivals", {}).get("attended", 0)), "main_story": s.main_story_status().get("restored_day", -1),
		"unlocks": s.unlock_status().keys().filter(func(k): return s.unlock_status()[k].get("open", false)),
		"season_order": s.season_order_status().get("items", []).map(func(i): return int(i.get("delivered", 0))), "shipping_pending": int(v.get("shipping", {}).get("pending", 0))}


func _diff(a: Variant, b: Variant, path: String, out: Array) -> void:
	if out.size() >= 8: return
	if a is Dictionary and b is Dictionary:
		var keys := {}
		for k in a: keys[k] = true
		for k in b: keys[k] = true
		for k in keys:
			if not a.has(k): out.append("%s/%s 读档后多出 %s" % [path, str(k), JSON.stringify(b[k]).substr(0, 80)])
			elif not b.has(k): out.append("%s/%s 读档后丢了（原来 %s）" % [path, str(k), JSON.stringify(a[k]).substr(0, 80)])
			else: _diff(a[k], b[k], path + "/" + str(k), out)
	elif (a is int or a is float) and (b is int or b is float):
		# 整数在会话里可能是 65.0、读档后是 65：数值一样不算不一致
		if absf(float(a) - float(b)) > 0.0001: out.append("%s：存前 %s，读后 %s" % [path, str(a), str(b)])
	elif JSON.stringify(a) != JSON.stringify(b):
		out.append("%s：存前 %s，读后 %s" % [path, JSON.stringify(a).substr(0, 120), JSON.stringify(b).substr(0, 120)])


## 存一份、用新会话读回来，对照摘要。返回不一致的条目（空为一致）。
func save_load_check(s, session_script, path: String) -> Array:
	var before := state_digest(s)
	var saved: Dictionary = s.save_game(path)
	if not saved.get("ok", false):
		issue(KIND_SAVE, "存档失败", "save_game 返回 %s" % JSON.stringify(saved).substr(0, 200), "按本路线玩到这一天早上存档", "save_fail|" + str(saved.get("error", "")))
		return ["save_fail"]
	var t = session_script.new()
	t.bot_seed = s.bot_seed
	t.configure_map("clear_farm")
	t.autosave_path = path.get_base_dir() + "/reload_autosave.json"
	var loaded: Dictionary = t.load_game(path)
	if not loaded.get("ok", false):
		issue(KIND_SAVE, "读档失败：%s" % str(loaded.get("error", "")), "load_game 返回 %s" % JSON.stringify(loaded).substr(0, 200), "按本路线玩到这一天早上存档后马上读档", "load_fail|" + str(loaded.get("error", "")))
		return ["load_fail"]
	var after := state_digest(t)
	var out := []
	_diff(before, after, "", out)
	for line in out:
		var key: String = "save_diff|" + str(line).get_slice("：", 0).get_slice(" ", 0)
		issue(KIND_SAVE, "存档读档后不一致：%s" % line.get_slice("：", 0).get_slice(" 读档后", 0), line, "按本路线玩到这一天，早上存档后用新会话读回同一个文件，对照 view()", key)
	return out
