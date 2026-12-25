extends RefCounted
## 档案 §20 mailbox letters. The source gives sender, title, condition and attachment only;
## letter bodies are not written yet (待补). 4-star letters of villagers who are not in the game
## yet are left out; the mayor's one waits for wishes, which cap friendship at 2 stars for now.
const SEASONS = ["spring", "summer", "autumn", "winter"]
const SEASON_NAMES = {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
## 节日前一天村务所来信提醒（2026-11-07 起是原件 V1.4 的 10 场年度节日，日期见 config/villagers.json）。
## 旧角色退役（2026-11-07）：白村长的信改由村务所寄，老神官的信改由惊蛰宫的久世守一寄。
const Village = preload("villagers.gd")
const Achievements = preload("game_achievements.gd")
const FestivalYears = preload("festival_years.gd")
const Loc = preload("localization.gd")
const RuleTables = preload("rule_tables.gd")
## 信的附件（2026-11-15 规则表统一第二轮）：在 config/story_rules.json 的 letters.ATTACHMENTS（信的编号 → {物品编号: 数量}），下面信里的附件一栏留空。
static var ATTACHMENTS: Dictionary = RuleTables.whole(RuleTables.story().letters.ATTACHMENTS)
# [id, sender, title, condition kind, condition value, attachments]
# 附件写物品名字（档案原件的写法在前，新物品表的写法在后；runtime/item_names.gd 按当前物品表取找得到的，2026-11-09）。
const LETTERS = [
	# 开局与玩法解锁（2026-11-12，主线会话协调；正文开发写·暂定）：开局没有捕虫网、钓竿、料理，靠这几封信叫玩家去拿。
	# 第 1 天斗虫用品店休息，信里只说“明天起”，不写几点。见面送网、送竿归虫子、野外会话。
	["ahu_intro", "榊怜司", "捉虫入门！", "day", 1, {}, "我是斗虫用品店的榊怜司。捉虫没什么难的：草丛边、石头底下、树干上都有，网从虫的背后扣下去，别对着它的脸挥。前提是你得有网——今天店休，明天再说。"],
	["hamano_rod", "滨野庄吉", "来港口坐坐", "day", 2, {}],
	# 第一次收获作物的第二天（facts.events.first_harvest，会话按存档的 first_harvest_day 算）；附可乐饼菜谱（农牧会话 11-12 建议：土豆 2、鸡蛋 1、面粉 1），灶台看这封信寄到才能用（农牧会话做）。
	["matsubara_cooking", "松原莉央", "光会种可不行", "event", "first_harvest", {}, "听说你收了第一茬菜。光会种不会做，可是会饿肚子的。附上一张家常菜的做法，照着做就行——不是特意给你写的，店里正好多一张。家里的灶台擦一擦就能用了，缺调料来杂货店。"],
	["mayor_welcome", "村务所", "欢迎来到流萤村", "day", 2, {}],
	["mira_hours", "松原莉央", "杂货店的营业时间", "day", 3, {}],
	["priest_welcome", "久世守一", "致新来的农场主人", "day", 4, {}],
	# 拜殿要 3 颗水晶（2026-11-13，28 天大模型试玩：矿里第一段宝石矿点很少，十几天只挖到 2 颗，游戏里也没说去哪找）：
	# 参道修好的第二天，久世守一来信附 2 颗（数量暂定），并说清差的那颗去旧矿哪里找。正文开发写·暂定。
	["kuze_quartz", "久世守一", "拜殿的水晶", "event", "ruin_02_restored", {}, "参道修好了，辛苦你。下一处是拜殿——从前殿里供着三颗水晶，后来碎的碎、丢的丢。神社的旧柜子里还剩两颗，附上。差的那一颗只能去九曲旧矿找：石壁上闪着光的那种矿点多敲几下，越往深处越常见。也听人说过，钓上来的旧箱子里翻出过水晶。"],
	["ahu_summer", "榊怜司", "夏天来了！！", "season", "summer", {}],
	["suhe_autumn", "田所澄江", "关于过冬的干草", "season", "autumn", {}],
	["laozhou_winter", "滨野庄吉", "冬天", "season", "winter", {}],
	["mayor_chronicle", "村务所", "风物志的新一页", "stars", ["npc.fujino_sohei", 4], {}],
	# 家具目录信（2026-11-10，开发定·暂定，用户 2026-11-09 授权）：好感到 4 心寄来，读过以后森田木工坊上架这一套
	#（物品表家具的 unlock 写 letter:编号）。好感条件里几个人谁到了都算；信文是开发写的暂定稿。
	["catalog_cafe", "花井佳乃", "店里那套桌椅", "stars", [["npc.hanai_kano", "npc.hanai_shogo"], 4], {}, "餐馆里那套弯木椅、小圆桌和杯碟柜，问的人多，我跟森田木工坊说好了照样做。你家里要是想摆，去木工坊订就行。"],
	["catalog_iron", "黑川源藏", "铁架子", "stars", ["npc.kurokawa_genzo", 4], {}, "铺子里打铁架、做铁框剩了料，跟森田那边合计了一套铁木家具。要的话去木工坊说一声。"],
	["catalog_retro", "榊怜司", "合租屋的旧家具", "stars", [["npc.sakaki_reiji", "npc.tachibana_yuma"], 4], {}, "合租屋那几件汽水色的旧家具，木工坊说能照着再做一套。喜欢的话去看看。"],
]

## 第 2 天早上榊怜司来信，请玩家去斗虫用品店领捕虫网（用户 2026-11-13 要求新增，非原件）：试玩发现玩家不知道网去哪领。
## 领网就是见面礼 ahu_welcome（Config.NPC_GIFTS，只给一次）。信的文字在文本表 config/localization/mail.json。
## 第 2 天以前就有网的（老存档开局自带网、第 1 天就领了）不来信；读过的照旧留着，不会因为后来领了网就消失。
## facts.net_day：拿到网的那天（会话按见面礼、捉虫套件、背包里有没有网算，没有为 0）；facts.read：读过的信。
const NET_HINT_DAY := 2
static func _net_hint_due(facts: Dictionary) -> bool:
	if facts.get("read", {}).has("ahu_net"): return true
	var got := int(facts.get("net_day", 0))
	return got == 0 or got >= NET_HINT_DAY

static func _net_hint_letter(day: int) -> Dictionary:
	return _letter("ahu_net", day, "榊怜司", Loc.t("mail.ahu_net.subject"), {}, Loc.t("mail.ahu_net.body"))

static func template_key(id: String) -> String:
	if id.begins_with("birthday_"): return "birthday"
	return id.get_slice("_y",0)


static func _letter(id: String, day: int, sender: String, title: String, attachments: Variant, body: String = "") -> Dictionary:
	if Loc.has("mail."+id+".subject"): title = Loc.t("mail."+id+".subject")
	if Loc.has("mail."+id+".body"): body = Loc.t("mail."+id+".body")
	var out := {"id": id, "day": day, "sender": sender, "title": title, "attachments": Village.ItemNames.pick(ATTACHMENTS[id] if ATTACHMENTS.has(id) else attachments)}
	if body != "": out["body"] = body
	return out

## 成就谢礼信（2026-11-09，开发定，用户 2026-11-09 授权）：达成后第二天早上村务所寄来，附上 game_achievements.gd 写的谢礼。
static func _achievement_letter(id: String, day: int) -> Dictionary:
	var row := Achievements.row_of(id)
	if row.is_empty(): return {}
	var key := "achievement_" + id
	var text := FestivalYears.letter_text(key)
	var out := _letter(key, day, "村务所", str(text.subject), row[5] if row.size() > 5 else {}, str(text.body))
	out["signoff"] = text.signoff
	return out

static func _clock(minute: int) -> String:
	return "%d:%02d" % [minute / 60, minute % 60]


## 这场节日在 day 这天的会场名：state 是会话给的 Callable(day) → [修好的处数, 打通的地图]，不给就按没修、没打通。
static func _festival_venue(fid: String, day: int, state: Variant) -> String:
	var known: Array = state.call(day) if state is Callable else [0, []]
	var phases: Array = Village.festival_phases(fid, int(known[0]), known[1])
	return str(phases[0].get("venue", "")) if not phases.is_empty() else ""


## 节日预告信（2026-11-10，原件 festival_mail_v1_4 各场第 8 节、09 的 B/C 预告附文）：前一天早上寄，一年一封。
## 占位按实际日期、会场、开场散场时间填；第 2、3 年接上当年小节目的预告附文。
## 春山巡游盖章赛沿用只有标题的预告信。
static func _festival_letter(fid: String, d: int, year: int, state: Variant) -> Dictionary:
	var f: Dictionary = Village.festival(fid)
	var id := "festival_%s_y%d" % [fid.trim_prefix("festival."), year]
	var mail: Dictionary = FestivalYears.festival(fid).get("mail", {})
	var tokens := _festival_tokens(fid, f, _festival_venue(fid, d, state))
	if mail.is_empty():
		var text := FestivalYears.letter_text("festival_spring_stamp_rally_y{year}")
		return _letter(id, d, "村务所", str(text.subject).format(tokens), {})
	var body := str(mail.body).format(tokens)
	var program := FestivalYears.program(fid, year)
	if not program.is_empty() and str(program.get("mail_appendix", "")) != "": body += "
" + str(program.mail_appendix)
	return _festival_signed(_letter(id, d, "", str(mail.subject).format(tokens), {}, body), str(mail.sender))


static func _festival_tokens(fid: String, f: Dictionary, venue: String) -> Dictionary:
	var phases: Array = f.get("phases", [])
	var from := int(phases[0].from) if not phases.is_empty() else 0
	var to := int(phases[-1].to) if not phases.is_empty() else 0
	var core := FestivalYears.core_minute(fid)
	var cutoff := FestivalYears.cutoff_minute(fid)
	return {"date_label": "%s %d 日" % [SEASON_NAMES.get(str(f.season), ""), int(f.day)], "venue_label": venue, "festival_name": str(f.name),
		"open_time": _clock(from), "close_time": _clock(to), "cutoff_time": _clock(cutoff if cutoff >= 0 else to), "show_time": _clock(core if core >= 0 else from)}


## 备展通知（2026-11-11 主管定，开发定·暂定，文字待文本会话统一）：丰收祭、冬展要带展品，前一天的预告信来不及种作物、做料理，
## 提前 PREP_DAYS 天由主持再寄一封，写清要带什么、怎么来得及、空手也能来看。一年一封，编号 festival_<节日>_prep_y<年>。
const PREP_DAYS := 7
const PREP := ["festival.autumn_harvest","festival.winter_craft_exhibition"]

static func _festival_prep_letter(fid: String, d: int, year: int, state: Variant) -> Dictionary:
	var f: Dictionary = Village.festival(fid)
	var prefix := "festival_%s_prep_y" % fid.trim_prefix("festival.")
	var text := FestivalYears.letter_text(prefix + "{year}")
	var tokens := _festival_tokens(fid, f, _festival_venue(fid, d, state))
	var letter := _letter(prefix + str(year), d, "", str(text.subject).format(tokens), {}, str(text.body).format(tokens))
	return _festival_signed(letter, str(text.sender))


## 村长寄的信照惯例由村务所发、落款村长；别的主持人用本人名字。
static func _festival_signed(letter: Dictionary, sender: String) -> Dictionary:
	if sender == Village.MAYOR:
		letter.sender = "村务所"
		letter["signoff"] = "流萤村村务所　%s" % Village.name_of(sender)
	else:
		letter.sender = Village.name_of(sender)
		letter["signoff"] = Village.name_of(sender)
	return letter


## 会场变更通知（原件 change_notice）：预告信寄出后会场因修复变了（前一天早上和当天早上不一样），当天早上补一封。标题原件没给，开发定·暂定。
static func _festival_change_letter(fid: String, d: int, year: int, state: Variant) -> Dictionary:
	var mail: Dictionary = FestivalYears.festival(fid).get("mail", {})
	if mail.is_empty() or not state is Callable: return {}
	var now := _festival_venue(fid, d, state)
	if now == "" or now == _festival_venue(fid, d - 1, state): return {}
	var f: Dictionary = Village.festival(fid)
	var tokens := _festival_tokens(fid, f, now)
	return _festival_signed(_letter("festival_%s_y%d_venue" % [fid.trim_prefix("festival."), year], d, "", str(mail.change_subject).format(tokens), {}, str(mail.change_notice).format(tokens)), str(mail.sender))


## Letters that have reached the mailbox by `day`, oldest first. facts: {"events": {name: day},
## "stars": {npc: stars}, "achievements": {成就: 达成的日子}, "venue_state": Callable(day) → [修好的处数, 打通的地图]（节日预告信写会场用，可省）}; birthdays: {npc: [day_of_year, name]} for villagers with a known birthday.
static func delivered(day: int, facts: Dictionary, birthdays: Dictionary) -> Array:
	var out = []
	if day >= 1:
		var by_day := {}
		var add_day := func(d: int, letter: Dictionary) -> void:
			if not by_day.has(d): by_day[d] = []
			by_day[d].append(letter)
		var max_year := (day - 1) / 112 + 1
		var events: Dictionary = facts.get("events", {})
		for row in LETTERS:
			match row[3]:
				"day":
					var d := int(row[4])
					if d >= 1 and d <= day:
						add_day.call(d, _letter(row[0], d, row[1], row[2], row[5], str(row[6]) if row.size() > 6 else ""))
				"season":
					var s_idx := SEASONS.find(str(row[4]))
					if s_idx >= 0:
						for year in range(1, max_year + 1):
							var d := (year - 1) * 112 + s_idx * 28 + 1
							if d <= day:
								add_day.call(d, _letter("%s_y%d" % [row[0], year], d, row[1], row[2], row[5]))
				"event":
					var d := int(events.get(row[4], 0))
					if d >= 1 and d <= day:
						add_day.call(d, _letter(row[0], d, row[1], row[2], row[5], str(row[6]) if row.size() > 6 else ""))
		var venue_state = facts.get("venue_state")
		for fid in Village.config().get("festivals", {}):
			var f: Dictionary = Village.festival(fid)
			var s_idx := SEASONS.find(str(f.get("season", "")))
			if s_idx < 0: continue
			var fd := int(f.get("day", 0))
			for year in range(1, max_year + 1):
				var base := (year - 1) * 112 + s_idx * 28
				if PREP.has(fid) and fd - PREP_DAYS >= 1 and fd - PREP_DAYS <= 28:
					var dp := base + fd - PREP_DAYS
					if dp <= day: add_day.call(dp, _festival_prep_letter(str(fid), dp, year, venue_state))
				if fd - 1 >= 1 and fd - 1 <= 28:
					var de := base + fd - 1
					if de <= day: add_day.call(de, _festival_letter(str(fid), de, year, venue_state))
				if fd >= 1 and fd <= 28:
					var df := base + fd
					if df <= day:
						var moved := _festival_change_letter(str(fid), df, year, venue_state)
						if not moved.is_empty(): add_day.call(df, moved)
		if NET_HINT_DAY >= 1 and NET_HINT_DAY <= day and _net_hint_due(facts):
			add_day.call(NET_HINT_DAY, _net_hint_letter(NET_HINT_DAY))
		for npc in birthdays:
			var bday_eve := int(birthdays[npc][0]) - 1
			if bday_eve < 1 or bday_eve > 112: continue
			for year in range(1, max_year + 1):
				var d := (year - 1) * 112 + bday_eve
				if d <= day:
					add_day.call(d, _letter("birthday_%s_y%d" % [npc, year], d, "村务所", Loc.t("mail.birthday.subject", {"name": Loc.content(str(birthdays[npc][1]))}), {}))
		var days := by_day.keys()
		days.sort()
		for d in days:
			out.append_array(by_day[d])
	for row in LETTERS:
		if row[3] != "stars": continue
		var who: Array = row[4][0] if row[4][0] is Array else [row[4][0]]
		if who.any(func(n): return int(facts.get("stars", {}).get(n, 0)) >= int(row[4][1])):
			out.append(_letter(row[0], day, row[1], row[2], row[5], str(row[6]) if row.size() > 6 else ""))
	var got: Dictionary = facts.get("achievements", {}) if facts.get("achievements", {}) is Dictionary else {}
	var rows := []
	for id in got: rows.append([int(got[id]) + 1, str(id)])
	rows.sort()
	for r in rows:
		if int(r[0]) <= day:
			var l := _achievement_letter(str(r[1]), int(r[0]))
			if not l.is_empty(): out.append(l)
	return out
