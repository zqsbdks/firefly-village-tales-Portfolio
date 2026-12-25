extends "res://tools/qa/year_bot/bot_player.gd"
## 大模型当大脑的试玩（2026-11-13，主管派）：自动玩家只当“手”（走路、捉虫、钓鱼、种田、交任务这些动作照旧），
## 每天早上由大模型看一段中文状态说明、从动作清单里挑当天的计划（JSON），晚上写 3～5 句试玩日记。
## 目的是找玩家会卡在哪、哪里无聊、哪里看不懂，不只是找崩溃。一天最多问两次（早上计划、晚上日记）。
## 只给玩家在界面上能看到的信息，不给隐藏数值和答案。
## 大脑可换：brain=stub（不问模型，用现成的每日安排，接线测试用）、codex（Codex 命令行 exec，只读沙箱，不改文件）。
## 用法见 tools/README.md“大模型试玩”。

const DIARY_FILE := "试玩日记.md"
const SEASON_ZH := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
const WEATHER_ZH := {"sun": "晴", "rain": "雨", "storm": "雷雨", "fog": "雾", "wind": "大风", "snow": "雪", "hail": "冰雹"}

## 动作清单：编号、说明（给大模型看的）。execute() 里按编号调现成的函数。
const MENU := [
	["eat", "吃背包里的东西恢复体力（可给 item=东西的名字，不给就吃回得最少的；可给 times=次数）"],
	["farm", "种田：浇水、收获、播种、补种（每天开头和傍晚已经自动做过一遍）"],
	["grocery", "去松原杂货店买种子"],
	["ship", "把能卖的东西放进出货箱"],
	["social", "串门聊天、送礼，涨好感"],
	["wishes", "办村民的心愿（交东西或做事）"],
	["board", "看委托板：接委托、交委托"],
	["forage", "采集野果、蘑菇、草药"],
	["fish", "钓鱼（可给 minutes，默认 60）"],
	["bugs", "去草丛捉虫（可给 minutes，默认 30）"],
	["hunt", "只捉现在缺的虫（祭坛、鸣虫任务、考验者要的）"],
	["wild", "翻树洞、浅滩、朽木找稀有虫"],
	["explore", "去还没去过的地图看看"],
	["wood", "去林子砍树、攒木材"],
	["mine", "下九曲旧矿挖矿"],
	["smelt", "用踏鞴炉炼锭"],
	["upgrades", "铁匠铺升级工具、升级房子"],
	["gates", "清开倒木、落石、断桥这些关卡"],
	["craft", "做料理和加工品"],
	["buy_needs", "去商店买手上缺的东西"],
	["gift", "去斗虫用品店领榊怜司的见面礼（只能领一次）"],
	["bag", "升级背包"],
	["repairs", "去惊蛰宫修下一处（材料、前置齐了才修得成）"],
	["story", "修复前置：看石刻、带会叫的虫给小澄、问捐灯人家、修船"],
	["altar", "去惊蛰宫祭坛供虫"],
	["trial", "下试炼之窟，到考验者那层就斗虫"],
	["duels", "找村民斗虫（赢三场是修庭院的前置）"],
	["grind", "去斗虫用品店找训练师练虫"],
	["train", "在家里用训练器材练虫"],
	["claims", "找村长领风物志奖励"],
	["naturalist", "把标本捐给风物志"],
]

var brain := "stub"          # stub | codex | claude
var claude_model := "sonnet"
var codex_path := ""
var llm_out := ""
var yesterday: Array = []     # 昨天做了什么（文字）
var today_log: Array = []     # 今天做了什么
var plan_reason := ""
var stam_cost := {}          # 动作 -> [累计耗的体力, 累计用的分钟]，本局实测，给大模型当参考
var llm_calls := 0
var llm_fail := 0


# ---------------------------------------------------------------- 一天的两头

## 没有节日的日子：早上问大模型要计划，照着做。
func run_blocks(d: int) -> void:
	today_log = []
	var plan := ask_plan(d)
	for step in plan:
		if today() != d or now() >= HOME_BY: break
		if appointment_soon(): t_wishes()
		execute(str(step.get("action", "")), step)


## 晚上睡觉前写日记，再睡。
func go_home_and_sleep(d: int) -> void:
	if today() == d: write_diary(d)
	super.go_home_and_sleep(d)
	yesterday = today_log.slice(1, 8)


# ---------------------------------------------------------------- 早上：状态说明和计划

func area_names() -> Array:
	var out := []
	for a in World.AREAS:
		if World.AREAS[a].get("interior", false) or not area_open(str(a)): continue
		out.append(str(World.AREAS[a].get("name", a)))
	return out


## 把现在的游戏状态写成一段中文，只写玩家在界面上能看到的。
func describe_state(d: int, fest: Dictionary) -> String:
	var vw := v()
	var lines := []
	var season: String = SEASON_ZH.get(str(vw.get("season", "")), "")
	lines.append("【日期】第 %d 年%s季 %d 日（总第 %d 天），%s，现在 %02d:%02d。" % [(d - 1) / 112 + 1, season, (d - 1) % 28 + 1, d, WEATHER_ZH.get(str(vw.get("weather", "")), str(vw.get("weather", ""))), now() / 60, now() % 60])
	lines.append("【钱和体力】%d 金币；体力 %d / %d。" % [money(), int(stamina()), int(vw.get("max_stamina", 100))])
	var bag := []
	for e in vw.get("inventory", []):
		if bag.size() >= 12: break
		bag.append("%s×%d" % [str(e.name), int(e.quantity)])
	lines.append("【背包】%s（%d 格，用了 %d 格）。" % ["、".join(bag) if not bag.is_empty() else "空", _bag_cap, vw.get("inventory", []).size()])
	var foods := edible()
	var eats := []
	for e in vw.get("inventory", []):
		if foods.has(str(e.id)): eats.append("%s×%d（回 %d 体力）" % [str(e.name), int(e.quantity), int(foods[str(e.id)])])
	lines.append("【背包里能吃的】%s。" % ("、".join(eats.slice(0, 6)) if not eats.is_empty() else "没有"))
	var chest := []
	for e in chest_contents():
		if chest.size() >= 8: break
		chest.append("%s×%d" % [nm(str(e.id)), int(e.quantity)])
	lines.append("【家里的箱子】%s。" % ("、".join(chest) if not chest.is_empty() else "空"))
	var bugs := []
	for b in vw.get("insects", []):
		bugs.append("%s %d级%s%s" % [str(b.name), int(b.get("level", 1)), "" if b.get("adult", true) else "（幼虫）", "（在虫包）" if b.get("in_bag", false) else ""])
	var cage: Array = vw.get("insect_storage", [])
	lines.append("【虫】虫箱里 %d 只：%s；捕虫笼里 %d 只。" % [bugs.size(), "、".join(bugs) if not bugs.is_empty() else "没有", cage.size()])
	var altars := []
	for a in vw.get("altars", []):
		altars.append("%s %s" % [str(a.get("name", "")), "齐了" if a.get("complete", false) else "还缺 " + "、".join(a.get("species", []).filter(func(n): return not n in a.get("offered", [])))])
	if not altars.is_empty(): lines.append("【惊蛰宫祭坛】" + "；".join(altars))
	# 惊蛰宫修复
	for r in vw.get("progression", {}).get("regions", []):
		if r.get("restored", false): continue
		var need_txt := []
		for n in story().get("needs", {}).get(str(r.id), []):
			need_txt.append("%s（%s）" % [str(n.get("text", "")), "已做到" if n.get("done", false) else "还没做到：" + str(n.get("hint", ""))])
		var cost: Dictionary = r.get("cost", {})
		var items := []
		for id in cost.get("items", {}): items.append("%s %d/%d" % [nm(str(id)), total(str(id)), int(cost.items[id])])
		lines.append("【下一处修复：%s】材料 %s，钱 %d；前置：%s。" % [str(r.get("name", r.id)), "、".join(items), int(cost.get("money", 0)), "；".join(need_txt) if not need_txt.is_empty() else "无"])
		break
	var quests := []
	for q in vw.get("progression", {}).get("quests", []):
		if q.get("claimed", false) or q.get("expired", false): continue
		var needs := []
		for id in q.get("needs", {}): needs.append("%s×%d" % [nm(str(id)), int(q.needs[id])])
		quests.append("%s（要 %s）" % [str(q.get("title", "")), "、".join(needs)])
	if not quests.is_empty(): lines.append("【进行中的委托】" + "；".join(quests.slice(0, 4)))
	var wishes := []
	for npc in vw.get("social", {}):
		var w := next_wish(npc)
		if w.is_empty(): continue
		wishes.append("%s %d心：%s" % [Village.name_of(npc), int(w.get("star", 0)), str(w.get("title", ""))])
		if wishes.size() >= 4: break
	if not wishes.is_empty(): lines.append("【能办的心愿】" + "；".join(wishes))
	lines.append("【已经能去的地图】" + "、".join(area_names()) + "。")
	if not fest.is_empty(): lines.append("【今天是节日】%s" % str(fest.get("name", fest.get("id", ""))))
	var shops := []
	for m in vw.get("merchants", []):
		var st := "开着" if m.get("open", false) else "关着"
		var why := str(m.get("locked_reason", ""))
		if m.get("open", false) and why != "": st = "开着但" + str(error_text(why, "进不去"))
		shops.append("%s %02d:%02d–%02d:%02d（现在%s）" % [str(m.get("name", "")), int(m.get("open_minute", 0)) / 60, int(m.get("open_minute", 0)) % 60, int(m.get("close_minute", 0)) / 60, int(m.get("close_minute", 0)) % 60, st])
	if not shops.is_empty(): lines.append("【商店营业时间】" + "；".join(shops))
	var letters := 0
	for l in vw.get("letters", []):
		if not l.get("read", false): letters += 1
	if letters > 0: lines.append("【信箱】有 %d 封没读的信（会自动读）。" % letters)
	if not yesterday.is_empty(): lines.append("【昨天做了】" + "；".join(yesterday).substr(0, 360))
	return "\n".join(lines)


func menu_text() -> String:
	var out := []
	for m in MENU: out.append("- %s：%s" % [m[0], m[1]])
	return "\n".join(out)


func plan_prompt(d: int, fest: Dictionary) -> String:
	var refs := []
	for k in stam_cost:
		var c: Array = stam_cost[k]
		if float(c[1]) > 0: refs.append("%s 约 %d 体力/小时" % [k, int(round(float(c[0]) * 60.0 / float(c[1])))])
	var tip := "体力低于 10 几乎什么都做不了，先吃东西（动作 eat）或早点睡。"
	var ref_txt := "
" + tip
	if not refs.is_empty(): ref_txt = "
【你自己试出来的体力消耗】" + "；".join(refs) + "。" + tip
	return "你在玩一款原创农场游戏（种田、捉虫斗虫、修复一座荒废的神社）。你是第一次玩的普通玩家，只知道下面这些界面上看得到的信息，不知道隐藏规则和答案。\n" \
		+ "请决定今天（从现在到晚上 22 点）做什么。\n\n" + describe_state(d, fest) + ref_txt + "\n\n【可选动作】\n" + menu_text() \
		+ "\n\n只回答一个 JSON，不要别的文字：{\"plan\":[{\"action\":\"编号\"},{\"action\":\"fish\",\"minutes\":60}],\"reason\":\"一句话说为什么这样安排\"}\n" \
		+ "plan 按顺序最多 8 个动作；动作会一个个做，做不了的会被跳过。你不能改任何文件，只回答 JSON。
昨天做不成的事，今天换个办法或者先做别的，别照抄昨天的计划。"


## 解析大模型的回答；解析不了就退回现成的安排。
func ask_plan(d: int) -> Array:
	var fest: Dictionary = s.festival_status()
	var prompt := plan_prompt(d, fest)
	log_llm(d, "plan_prompt", prompt)
	var reply := ask_brain(d, "plan", prompt)
	log_llm(d, "plan_reply", reply)
	var parsed = parse_json_reply(reply)
	var plan := []
	if parsed is Dictionary and parsed.get("plan") is Array:
		for st in parsed.plan:
			if st is Dictionary and st.has("action") and menu_has(str(st.action)): plan.append(st)
		plan_reason = str(parsed.get("reason", ""))
	if plan.is_empty():
		plan = fallback_plan(d)
		plan_reason = "（大模型没给出可用计划，用现成的安排）"
		llm_fail += 1
	today_log.append("早上的计划：" + "、".join(plan.map(func(p): return str(p.action))) + "；理由：" + plan_reason)
	return plan.slice(0, 8)


func menu_has(id: String) -> bool:
	for m in MENU:
		if m[0] == id: return true
	return false


func parse_json_reply(text: String) -> Variant:
	var a := text.find("{")
	var b := text.rfind("}")
	if a < 0 or b <= a: return null
	return JSON.parse_string(text.substr(a, b - a + 1))


## 现成的每日安排（stub 大脑和大模型没给出可用计划时用）：按路线的 run_blocks 顺序。
func fallback_plan(d: int) -> Array:
	var wd := (d - 1) % 7
	var ids := ["gift", "bag"]
	if need_seeds(): ids.push_front("grocery")
	ids.append_array(["repairs", "board"])
	if wd in prof.wood_days: ids.append("wood")
	if wd in prof.mine_days: ids.append("mine")
	ids.append_array(["smelt", "altar", "story", "grind", "hunt", "duels", "train", "buy_needs", "social", "wishes", "forage", "bugs", "fish", "explore", "upgrades", "gates", "craft", "claims", "naturalist"])
	return ids.map(func(i): return {"action": i})


# ---------------------------------------------------------------- 执行动作

## 游戏里玩家实际看到的提示文字：界面（ui/clear_farm/farm.gd 的 _error_text_zh）里“错误码: 提示”的对照表，运行时从源码里读出来；
## 查不到的就是游戏没有给具体提示（界面会显示一句通用的话），返回 fallback。
var _hint_table := {}
func error_text(code: String, fallback: String = "") -> String:
	if _hint_table.is_empty():
		var src := FileAccess.get_file_as_string("res://ui/clear_farm/farm.gd")
		var i := src.find("func _error_text_zh")
		var j := src.find("func _new_modal", i)
		var re := RegEx.new()
		re.compile("\"([a-z_0-9]+)\"\\s*:\\s*\"([^\"]+)\"")
		for m in re.search_all(src.substr(i, j - i)):
			_hint_table[m.get_string(1)] = m.get_string(2)
		_hint_table["_loaded"] = "x"
	return str(_hint_table.get(code, fallback))


var action_errors := {}   # 当前这个动作里被游戏拒绝的命令：错误码 -> 次数
var no_hint_codes := {}   # 游戏没给具体提示的错误码（报告里单独列）


func act(action: String, args: Dictionary = {}, seconds: float = STEP_SECONDS) -> Dictionary:
	var r := super.act(action, args, seconds)
	if not r.get("ok", false) and str(r.get("error", "")) != "":
		var code := str(r.get("error", ""))
		action_errors[code] = int(action_errors.get(code, 0)) + 1
	return r


func goal_tries() -> Dictionary:
	var out := {}
	for k in chk.goals:
		out[k] = int(chk.goals[k].get("tries", 0))
	return out


## 做一个动作，记下用了多少时间、钱和背包的变化，做不了的记下原因（取这次动作里新增的“没做成”目标）。
func execute(action: String, step: Dictionary) -> void:
	var t0 := now()
	var m0 := money()
	var st0 := stamina()
	action_errors = {}
	var d := today()
	match action:
		"eat": eat_action(step)
		"farm": t_farm()
		"grocery": t_grocery()
		"ship": t_ship()
		"social": t_social(int(prof.talks))
		"wishes": t_wishes()
		"board": t_board()
		"forage": t_forage()
		"fish": t_fish(int(step.get("minutes", 60)))
		"bugs": t_bugs(int(step.get("minutes", 30)))
		"hunt": t_hunt()
		"wild": t_wild()
		"explore": t_explore()
		"wood": t_wood()
		"mine": t_mine()
		"smelt": t_smelt()
		"upgrades": t_upgrades()
		"gates": t_gates()
		"craft": t_craft()
		"buy_needs": t_buy_needs()
		"gift": t_gift()
		"bag": t_bag()
		"repairs": t_repairs()
		"story": t_story()
		"altar": t_altar()
		"trial": t_trial()
		"duels": t_duels()
		"grind": t_grind()
		"train": t_train()
		"claims": t_claims()
		"naturalist": t_naturalist()
		_:
			today_log.append("%s：不认识的动作" % action)
			return
	var spent := (now() - t0) if today() == d else 0
	var shown := []
	for code in action_errors:
		var hint := error_text(str(code))
		if hint == "":
			shown.append("游戏没有给出具体提示")
			no_hint_codes[str(code)] = int(no_hint_codes.get(str(code), 0)) + 1
		else:
			shown.append(hint)
	if spent >= 20 and stamina() < st0 and action != "eat":
		stam_cost[action] = [float(stam_cost.get(action, [0.0, 0.0])[0]) + (st0 - stamina()), float(stam_cost.get(action, [0.0, 0.0])[1]) + spent]
	var txt := "%s 用时 %d 分钟，钱 %+d" % [action, spent, money() - m0]
	if action != "eat" and stamina() < st0: txt += "，体力 -%d" % int(st0 - stamina())
	if not shown.is_empty(): txt += "，游戏提示：" + "；".join(shown.slice(0, 3))
	elif spent <= 0: txt += "，什么也没发生，游戏没有提示"
	today_log.append(txt)


# ---------------------------------------------------------------- 晚上：日记

func diary_prompt(d: int) -> String:
	return "你是刚才在玩那款原创农场游戏的普通玩家。下面是你今天一整天做的事和结果。\n\n" + "\n".join(today_log) \
		+ "\n\n现在的状态：\n" + describe_state(d, {}) \
		+ "\n\n请用 3～5 句中文写今天的试玩日记：今天做了什么、有什么看不懂或困惑的地方、想做但做不到的事、觉得无聊或有意思的地方。只写日记，不要别的。"


func write_diary(d: int) -> void:
	var prompt := diary_prompt(d)
	log_llm(d, "diary_prompt", prompt)
	var reply := ask_brain(d, "diary", prompt).strip_edges()
	log_llm(d, "diary_reply", reply)
	if llm_out == "": return
	var path := llm_out.path_join(DIARY_FILE)
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null: return
	f.seek_end()
	f.store_string("## 第 %d 天（%s）\n\n- 计划：%s\n- 过程：%s\n\n%s\n\n" % [d, str(chk.day_text(d)), plan_reason, "；".join(today_log.slice(1)), reply])
	f.close()


# ---------------------------------------------------------------- 大脑

func log_llm(d: int, kind: String, text: String) -> void:
	if llm_out == "": return
	var dir := llm_out.path_join("llm")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("day%03d_%s.txt" % [d, kind]), FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()


## 问一次。stub 不问模型，直接给现成安排和一句固定日记；codex 走命令行（只读沙箱，一问一答）。
func ask_brain(d: int, kind: String, prompt: String) -> String:
	llm_calls += 1
	if brain == "codex":
		var out_file := ProjectSettings.globalize_path(llm_out.path_join("llm/day%03d_%s_raw.txt" % [d, kind])) if llm_out != "" else OS.get_temp_dir().path_join("llm_raw.txt")
		DirAccess.make_dir_recursive_absolute(out_file.get_base_dir())
		if FileAccess.file_exists(out_file): DirAccess.remove_absolute(out_file)
		var output := []
		var code := OS.execute(codex_path, ["exec", "--skip-git-repo-check", "-s", "read-only", "-o", out_file, prompt], output, true)
		if code == 0 and FileAccess.file_exists(out_file): return FileAccess.get_file_as_string(out_file)
		llm_fail += 1
		return "（大模型没回答：退出码 %d %s）" % [code, str(output).substr(0, 200)]
	if brain == "claude":
		return ask_claude(d, kind, prompt)
	if kind == "plan":
		return JSON.stringify({"plan": fallback_plan(d), "reason": "（假大脑：用现成的每日安排）"})
	return "（假大脑）今天照现成的安排做了一遍：" + "；".join(today_log.slice(1, 4)) + "。"


## 本机 Claude 命令行（Sonnet）：一问一答，不给工具、不读设置、不留会话；提示写进文件用标准输入喂，免得中文被命令行吃掉。
func ask_claude(d: int, kind: String, prompt: String) -> String:
	var dir := ProjectSettings.globalize_path(llm_out.path_join("llm")) if llm_out != "" else OS.get_temp_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var in_file := dir.path_join("day%03d_%s_in.txt" % [d, kind])
	var out_file := dir.path_join("day%03d_%s_raw.txt" % [d, kind])
	var f := FileAccess.open(in_file, FileAccess.WRITE)
	f.store_string(prompt)
	f.close()
	var work := OS.get_temp_dir().replace("/", "\\")
	var cmd := 'cd /d "%s" && "%s" -p --model %s --tools "" --no-session-persistence --disable-slash-commands --setting-sources "" --strict-mcp-config --system-prompt "You are a game player. Answer in Simplified Chinese." < "%s" > "%s" 2>nul' % [work, codex_path, claude_model, in_file.replace("/", "\\"), out_file.replace("/", "\\")]
	var output := []
	var code := OS.execute("cmd", ["/c", cmd], output, true)
	if code == 0 and FileAccess.file_exists(out_file):
		var text := FileAccess.get_file_as_string(out_file)
		if text.strip_edges() != "": return text
	llm_fail += 1
	return "（大模型没回答：退出码 %d）" % code


## 吃东西：给了名字就吃那样，不给吃背包里回得最少的；一次最多 5 下。
func eat_action(step: Dictionary) -> void:
	var foods := edible()
	var want_name := str(step.get("item", ""))
	for _i in clampi(int(step.get("times", 1)), 1, 5):
		var best := ""
		var best_q := 0
		for e in v().get("inventory", []):
			var id := str(e.id)
			if not foods.has(id): continue
			if want_name != "" and str(e.name) != want_name: continue
			if best == "" or foods[id] < foods[best]:
				best = id
				best_q = int(e.quality)
		if best == "": return
		if not act("eat", {"item_id": best, "quality": best_q}, 2.0).get("ok", false): return
