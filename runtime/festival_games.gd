extends RefCounted
## 八场节日的小游戏（2026-11-07，简单版）：照原件《九场节日完整策划》（docs/design_source/festival_mail_v1_4/02）各场第 3 节做最小的玩法；
## 奖励照策划默认 0（不给金币、好感），只记成绩和名次。夏斗虫大会、秋丰收祭的玩法在会话里另有。
## 每场每年记一份（存档 festival_games 的“节日编号:第几年”），正式成绩每年一次。
## 清单 315～337 中的保留值及调整值为开发定（用户 2026-11-09 授权）；原件已定事项、交互距离和解锁条件不变。
## 逐年变化（2026-11-09，M2-07，docs/gameplay/节日逐年变化.md）：钓鱼大会、冬展的对手按三年循环加分，百鬼夜行三盏灯的图案逐年轮换，
## 主持按存档里真实的去年记录提成绩（开发定，用户 2026-11-09 授权）；小节目、台词、纪念页在 festival_years.gd。
const Village = preload("villagers.gd")
const FestivalYears = preload("festival_years.gd")
const Loc = preload("localization.gd")
const Routes = preload("villager_routes.gd")

const GAMES = {
	"festival.spring_circus": "circus", "festival.spring_stamp_rally": "stamps", "festival.spring_water_fireworks": "fireworks",
	"festival.sea_boat_banquet": "boat", "festival.autumn_fishing": "fishing", "festival.autumn_night_parade": "lanterns",
	"festival.winter_craft_exhibition": "craft", "festival.year_end_prayer": "prayer"}
## 规则文字里的 {interact}、{key:interact} 由界面换成玩家当前的键位（ui/clear_farm/input_bindings.gd 的 fill，2026-11-09）。
const RULES = {
	"circus": "三项挑战：软环（看准摆动的指针扔）、接球（喊“接”以后 1.5 秒内按）、纸花（盯住纸花在哪个杯子下）。每项 3 次、每次最多 10 分，共 90 分；正式成绩每年一次，之前可以随便练。",
	"stamps": "春山巡游盖章：五个盖章点顺序随意，走到跟前按 {interact} 盖章；五个盖齐回会场交卡停表，记用时。",
	"fireworks": "写一张花笺：选花纹和愿望（没有对错）。20:00 放花火，可以在会场等。",
	"boat": "坐船看夕阳：可以邀一位在场的大人同船，也可以一个人坐公共席；选一份拼盘，看你们怎么过这段时间。",
	"fishing": "钓鱼比赛：在会场开赛后限时 480 活动秒；移动、抛竿和搏鱼计时，菜单、加载、剧情、失焦暂停，比赛期间世界时间暂停。在这张图钓到的鱼按尺寸换成 0～100 分，取最好的三条相加；恰好到时钓上的鱼不计。",
	"lanterns": "百鬼夜行：沿路找三盏灯（商店街一盏、月影竹林两盏），{interact} 认出灯上的图案（叶、月、波），三盏都认对回会场交。",
	"craft": "冬物产与工艺展：交一件料理或加工品参展（不会收走），填材料和用途两栏；品质 ×20 + 真实制作记录 20 + 填好两栏 20，满分 100。没有同物品、同品质的制作记录，自制项为 0。",
	"prayer": "岁末祈福：在神社许一个愿，抽今年的年签（一年一张，抽了不重抽）。惊蛰宫完全修好后两社都能拜。"}

const STAMPS = {"s1": "shop_street/告示板前", "s2": "furinkoji/共用水井", "s3": "misake/拜殿前", "s4": "cicada_forest/古树下", "s5": "bamboo_grove/湖边空地"}
const LANTERNS = {"A": ["shop_street/早市", 0, "灯纸上印着一片叶子的脉络。"], "B": ["bamboo_grove/竹林深处的笋地", 1, "灯罩上缺了一角，像一弯细细的东西。"], "C": ["bamboo_grove/湖边空地", 2, "灯穗一圈圈荡开，像水面。"]}
const PATTERNS = ["叶", "月", "波"]
const CARD_PATTERNS = ["樱", "流水", "萤"]
const WISHES = ["平安", "丰收", "相处", "留白"]
const DISHES = ["清淡", "丰盛", "甜点"]
const TALKS = ["安静看夕阳", "继续聊天"]
const MATERIALS = ["自家田里的", "山里采的", "店里买的"]
const PURPOSES = ["自己吃", "送人", "过节"]
const FORTUNES = ["大吉", "吉", "中吉", "小吉", "末吉"]
const CRAFT_RIVALS = [["花井庄吾", 80], ["田所澄江", 60], ["花井结衣", 40]] # 开发定（用户 2026-11-09 授权）
const FISH_RIVALS = [["滨野庄吉", 210], ["滨野凑", 170], ["浦田实", 130]] # 开发定（用户 2026-11-09 授权）
## 对手逐年加分（三年循环的第 1/2/3 年），开发定（用户 2026-11-09 授权）。
const FISH_RIVAL_BONUS := [0, 15, 30]
const CRAFT_RIVAL_BONUS := [0, 10, 20]
## 展品（2026-11-10 主管定照原件：丰收祭第 4 条，冬展第 5 条“按丰收祭同一合同”）：交了只占用、不收走；
## 报名截止前在会场可撤回换一次，交了到散场这一份锁定，不能卖、做菜、送人。
const EXHIBIT_GAMES := ["harvest", "craft"]
const WITHDRAW_LIMIT := 1
## 只看展台、不参展（2026-11-11 主管定，照原件丰收祭、冬展第 4 节“观赏演出”的三段）：每年按第几年轮一段，开发定·暂定（文本会话统一措辞）。
const LOOKS := {
	"harvest": ["你沿着展台慢慢看了一圈：长的、圆的、歪着长的都有。田所仁先夸别人家的筐编得好，说完自己先笑了。",
		"评审在台前一份一份念展签，只讲这一份的来历和样子，不比谁高谁低。",
		"开餐了，大家各找各的座位。你在长桌边坐下，听邻座讲今年田里的事。"],
	"craft": ["木片与用途：森田哲夫请高矮不同的人试拿样品，森田真帆演示了两种握法。",
		"布色与金属小件：织部沙耶和黑川铃音各挑了自己喜欢的配色，谁也没替别人拿主意。",
		"旧物的声音：水泽透放了一段修好的旧广播，特意留下一声杂音，让大家自己听。"]}
const LOOK_PAGE := {"harvest": "纪念页上记下了今年的丰收祭。", "craft": "纪念页上记下了今年的冬物产与工艺展。"}

static func look_text(game: String, year: int) -> String:
	var lines: Array = LOOKS.get(game, [])
	if lines.is_empty(): return ""
	return "%s\n%s" % [str(lines[(maxi(year, 1) - 1) % lines.size()]), str(LOOK_PAGE.get(game, ""))]


## 今年这场开始参加了没有：报名截止后，开始了的能接着做完（盖章、认灯、钓鱼），交一次就完的截止后不能再交，祈福截止后就停。
static func started(game: String, record: Dictionary) -> bool:
	match game:
		"stamps": return not record.get("stamps", []).is_empty() or record.has("started")
		"lanterns": return not record.get("found", []).is_empty()
		"fishing": return record.has("started")
		"prayer": return false
	return record.get("done", false)
const FISHING_SECONDS := 480.0 # 开发定（用户 2026-11-09 授权），独立活动秒，不乘世界钟速。
# 原件五位候选选手。档位分配暂定，沿用 2026-11-09 复查登记的三档。
const STAMP_NPC_TIME_SCALES := [0.9, 1.0, 1.2]
const STAMP_RIVALS := {"npc.tadokoro_hiyori": 0, "npc.asakura_chinatsu": 1, "npc.hayase_itsuki": 2, "npc.matsubara_haruto": 2, "npc.tachibana_yuma": 2}
const POINT_REACH := 40.0


static var _adults := []
## 成年的村民（名册的 adult；舟宴同船只邀大人）。
static func adults() -> Array:
	if _adults.is_empty():
		var roster: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://config/npc_roster.json"))
		if roster is Dictionary:
			for p in roster.get("people", []):
				if p.get("adult", false): _adults.append(str(p.id))
	return _adults


static func game_of(festival_id: String) -> String:
	return str(GAMES.get(festival_id, ""))


static func key(festival_id: String, day: int) -> String:
	return "%s:%d" % [festival_id, (day - 1) / 112 + 1]


## 仅在取得真实同路线基准 T 后生成 NPC 三档成绩；未测量时没有排名基准。
static func stamp_npc_times(baseline_seconds: float) -> Array:
	if not is_finite(baseline_seconds) or baseline_seconds <= 0.0: return []
	return STAMP_NPC_TIME_SCALES.map(func(scale): return baseline_seconds * float(scale))


## 固定参考走法：公告板从西侧接近，绕开路牌；其余用现行地图的盖章点。
static func stamp_reference_course() -> Array:
	var venue: Array = Village.festival(STAMP_RALLY).phases[0].center
	var home := ["", str(venue[0]), Vector2(float(venue[1]), float(venue[2]))]
	var stamps := points("stamps")
	var course := [home]
	for id in ["s1", "s2", "s3", "s5", "s4"]:
		if not stamps.has(id): return []
		var at: Vector2 = stamps[id][1]
		if id == "s1": at.x -= 36.0
		course.append([id, stamps[id][0], at])
	course.append(home)
	return course


## 按正式地图的通路长度和正式跑速换算活动秒。路线回归以相同跑速从报名处走完，逐段核对。
static var _stamp_baseline := -1.0
static func stamp_baseline() -> float:
	if _stamp_baseline >= 0.0: return _stamp_baseline
	var course := stamp_reference_course()
	var feel = JSON.parse_string(FileAccess.get_file_as_string("res://config/control_feel.json"))
	var speed := float(feel.get("run_speed", 0.0)) if feel is Dictionary else 0.0
	if course.is_empty() or speed <= 0.0: return 0.0
	var distance := 0.0
	for i in range(1, course.size()):
		var from: Array = course[i - 1]
		var to: Array = course[i]
		var leg := Routes.route(from[1], from[2], to[1], to[2])
		if not leg.ok: return 0.0
		distance += float(leg.length) * Routes.TILE
	_stamp_baseline = distance / speed
	return _stamp_baseline


static func stamp_ranking(elapsed: float, baseline: float) -> Array:
	var times := stamp_npc_times(baseline)
	if times.is_empty(): return []
	var rows := [{"id": "player", "centis": roundi(elapsed * 100.0)}]
	for id in STAMP_RIVALS:
		rows.append({"id": id, "centis": roundi(float(times[STAMP_RIVALS[id]]) * 100.0)})
	rows.sort_custom(func(a, b): return a.centis < b.centis if a.centis != b.centis else a.id < b.id)
	var place := 1
	for i in rows.size():
		if i > 0 and rows[i].centis != rows[i - 1].centis: place = i + 1
		rows[i].place = place
	return rows


static func stamp_active(record: Dictionary) -> bool:
	return record.has("started") and not record.get("done", false)


static func stamp_elapsed(record: Dictionary, minute: int) -> float:
	return float(record.get("elapsed_seconds", maxi(0, minute - int(record.get("started", minute))) * 1.5))


static func stamp_result_text(record: Dictionary) -> String:
	var seconds := float(record.get("elapsed_seconds", 0.0))
	return Loc.t("ui.festival.stamp_elapsed", {"seconds": "%.2f" % seconds})


## 旧存档按原标准流速折算已经用掉的比赛时间；不重新给满 480 秒。
static func fishing_elapsed(record: Dictionary, minute: int) -> float:
	if record.has("elapsed_seconds"): return clampf(float(record.elapsed_seconds), 0.0, FISHING_SECONDS)
	return clampf(float(minute - int(record.get("started", minute))) * 1.5, 0.0, FISHING_SECONDS)


## 地图上的点：盖章点、灯（{编号: [区域, 位置]}）。
static func points(game: String) -> Dictionary:
	var out := {}
	var table: Dictionary = STAMPS if game == "stamps" else LANTERNS if game == "lanterns" else {}
	for id in table:
		var place_id: String = table[id] if table[id] is String else table[id][0]
		var p := Village.place(place_id)
		if not p.is_empty(): out[id] = [str(p.area), Vector2(float(p.at[0]), float(p.at[1]))]
	return out


static func point_near(game: String, area: String, pos: Vector2) -> String:
	var pts := points(game)
	for id in pts:
		if pts[id][0] == area and pos.distance_to(pts[id][1]) <= POINT_REACH: return id
	return ""


## 今年的对手分数（第 4 年起回到第 1 年）。
static func rivals(game: String, year: int) -> Array:
	var pos := FestivalYears.cycle_pos(year) - 1
	var base: Array = FISH_RIVALS if game == "fishing" else CRAFT_RIVALS if game == "craft" else []
	var bonus := int((FISH_RIVAL_BONUS if game == "fishing" else CRAFT_RIVAL_BONUS)[pos]) if not base.is_empty() else 0
	var cap := 300 if game == "fishing" else 100
	return base.map(func(r): return [r[0], mini(cap, int(r[1]) + bonus)])


## 这盏灯今年画的图案（第 1 年照 LANTERNS，之后每年轮换一位，第 4 年回到第 1 年）。
static func lantern_pattern(point: String, year: int) -> int:
	return (int(LANTERNS[point][1]) + FestivalYears.cycle_pos(year) - 1) % PATTERNS.size()


## 认错时的提示跟着图案走。
static func lantern_hint(point: String, year: int) -> String:
	var want := lantern_pattern(point, year)
	for id in LANTERNS:
		if int(LANTERNS[id][1]) == want: return str(LANTERNS[id][2])
	return ""


## 主持在节日窗口里说的话：原件欢迎句（往年真来过才说“今年也来了”）、去年真实成绩、逐年变化提示、第三年（开发定）。
## last：去年这场的记录（festival_games）；entry：纪念页（festival_album 这场）；cup_won_last：去年斗虫大会夺冠。
static func host_remarks(fid: String, year: int, last: Dictionary, entry: Dictionary, cup_won_last: bool = false) -> Array:
	var out := []
	var first := int(entry.get("first", 0))
	var greet := FestivalYears.host_line(fid, "repeat_year" if first > 0 and first < year else "welcome")
	if greet != "": out.append(greet)
	var d := FestivalYears.dev(fid)
	var said := ""
	match game_of(fid):
		"circus":
			if last.has("total"): said = str(d.get("last_year", "")).format({"total": int(last.total)})
		"stamps":
			if last.has("finished") and last.has("started"):
				var used := maxi(0, int(last.finished) - int(last.started))
				said = str(d.get("last_year", "")).format({"time": stamp_result_text(last) if last.has("elapsed_seconds") else duration_text(used)})
		"fireworks":
			if last.has("wish"): said = str(d.get("last_year", "")).format({"wish": WISHES[clampi(int(last.wish), 0, WISHES.size() - 1)]})
		"boat":
			if last.has("companion"):
				var with := str(last.companion)
				said = str(d.get("last_year_with", "")).format({"name": Village.name_of(with)}) if with != "" else str(d.get("last_year_alone", ""))
		"fishing", "craft":
			if last.has("place"): said = str(d.get("last_year", "")).format({"score": int(last.get("score", 0)), "place": int(last.place)})
		"prayer":
			if last.has("fortune"): said = str(d.get("last_year", "")).format({"fortune": FORTUNES[clampi(int(last.fortune), 0, FORTUNES.size() - 1)]})
	if fid == HARVEST and last.has("place"): said = str(d.get("last_year", "")).format({"score": int(last.get("score", 0)), "place": int(last.place)})
	if cup_won_last: said = str(d.get("last_year_win", ""))
	if said != "": out.append(said)
	var change := str(d.get("year_change", {}).get(str(FestivalYears.cycle_pos(year)), ""))
	if change != "": out.append(change)
	if year == 3 and d.has("third_year"): out.append(str(d.third_year))
	return out


## 秋丰收祭评分（2026-11-10，原件 festivals/autumn_harvest.md 第 3 节）：品质档 0～3 ×20 + 这一季收的（有收获记录）20 + 自己种的（有收获记录）20，
## 满分 100，价格和稀有度不算；名次 = 1 + 分数严格高于自己的对手数。对手是原件候选的田所仁、田所澄江、浦田实、早濑梓，
## 展品按存档和年份固定（都是自己种、当季收的，品质 1～3 档；开发定·暂定）。记录存进 festival_games 的“节日编号:第几年”。
const HARVEST := "festival.autumn_harvest"
## 春山巡游盖章赛：主持（原样板藤野宗平）和用时的说法（不满一小时不说“0 小时”）。
const STAMP_RALLY := "festival.spring_stamp_rally"
const STAMP_HOST := "npc.fujino_sohei"


static func duration_text(minutes: int) -> String:
	minutes = maxi(0, minutes)
	return "%d 分" % minutes if minutes < 60 else ("%d 小时" % (minutes / 60) if minutes % 60 == 0 else "%d 小时 %d 分" % [minutes / 60, minutes % 60])


const HARVEST_RIVAL_NAMES := ["田所仁", "田所澄江", "浦田实", "早濑梓"]


static func harvest_rivals(seed: String, year: int) -> Array:
	var out := []
	for who in HARVEST_RIVAL_NAMES:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s|%d|harvest|%s" % [seed, year, who])
		out.append([who, rng.randi_range(1, 3) * 20 + 40])
	return out


static func harvest_record(item: String, quality: int, in_season: bool, grown: bool, seed: String, year: int) -> Dictionary:
	var score := clampi(quality, 0, 3) * 20 + (20 if in_season else 0) + (20 if grown else 0)
	return {"item_id": item, "quality": quality, "season": in_season, "grown": grown, "score": score, "place": place_among(score, harvest_rivals(seed, year)), "done": true}


static func harvest_text(record: Dictionary) -> String:
	var note := "" if record.get("grown", false) else "没有自己种的收获记录，这件只展示、不评档。"
	return "参展得 %d 分（品质 %d×20、这一季收的 %d、自己种的 %d），第 %d 名。%s作物看完还给你。" % [int(record.score), int(record.quality),
		20 if record.get("season", false) else 0, 20 if record.get("grown", false) else 0, int(record.place), note]


static func circus_rating(total: int) -> String:
	return "精彩" if total >= 70 else "熟练" if total >= 40 else "参与"


static func _int_in(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or (v is float and v == floorf(v))) and int(v) >= lo and int(v) <= hi


## 名次：和对手分数比（同分并列），返回第几名。
static func place_among(score: int, rivals: Array) -> int:
	var better := 0
	for r in rivals:
		if int(r[1]) > score: better += 1
	return better + 1


## 交成绩前的核对和算分。facts：会话给的 record（今年已有的记录）、inventory（{物品: {品质: 数量}}）、
## present（在场的村民编号）、adults（成年人编号）、restored（惊蛰宫完全修好）、seed（存档编号）、day。
## 返回 {ok, record, text} 或 {ok:false, error}。
static func finish(game: String, result: Variant, facts: Dictionary) -> Dictionary:
	if not result is Dictionary: return {"ok": false, "error": "invalid_festival_result"}
	var record: Dictionary = facts.get("record", {}).duplicate(true)
	match game:
		"circus":
			var scores: Variant = result.get("scores")
			if not scores is Array or scores.size() != 9: return {"ok": false, "error": "invalid_festival_result"}
			for i in 9:
				var allowed := [0, 5, 10] if i < 3 else [0, 10]
				if not _int_in(scores[i], 0, 10) or not int(scores[i]) in allowed: return {"ok": false, "error": "invalid_festival_result"}
			var total := 0
			for v in scores: total += int(v)
			record = {"scores": scores.map(func(v): return int(v)), "total": total}
			return {"ok": true, "record": record, "text": "三项一共 %d 分，评价：%s。" % [total, circus_rating(total)]}
		"stamps":
			if not stamp_active(record) or not STAMPS.keys().all(func(id): return id in record.get("stamps", [])): return {"ok": false, "error": "stamps_missing"}
			record.elapsed_seconds = stamp_elapsed(record, int(facts.minute))
			record.finished = int(facts.minute)
			if facts.get("practice", false):
				return {"ok": true, "record": record, "text": Loc.t("ui.festival.stamp_practice_finish") + "\n" + stamp_result_text(record)}
			record.standings = stamp_ranking(record.elapsed_seconds, stamp_baseline())
			record.place = 0
			for row in record.standings:
				if row.id == "player": record.place = row.place
			var host := "\n".join([FestivalYears.host_line(STAMP_RALLY, "submit"), FestivalYears.host_line(STAMP_RALLY, "place_%d" % record.place if record.place in [1, 2, 3] else "finish")])
			return {"ok": true, "record": record, "text": "%s：%s\n%s" % [Village.name_of(STAMP_HOST), host, stamp_result_text(record)]}
		"fireworks":
			if not _int_in(result.get("pattern"), 0, CARD_PATTERNS.size() - 1) or not _int_in(result.get("wish"), 0, WISHES.size() - 1): return {"ok": false, "error": "invalid_festival_result"}
			record = {"pattern": int(result.pattern), "wish": int(result.wish)}
			return {"ok": true, "record": record, "text": "你在%s花纹的花笺上写下“%s”，挂到了竹枝上。" % [CARD_PATTERNS[int(result.pattern)], WISHES[int(result.wish)]]}
		"boat":
			var with: String = str(result.get("companion", ""))
			if with != "" and (not with in facts.get("present", []) or not with in facts.get("adults", [])): return {"ok": false, "error": "companion_unavailable"}
			if not _int_in(result.get("dish"), 0, DISHES.size() - 1) or not _int_in(result.get("talk"), 0, TALKS.size() - 1): return {"ok": false, "error": "invalid_festival_result"}
			record = {"companion": with, "dish": int(result.dish), "talk": int(result.talk)}
			var who := ("和" + Village.name_of(with)) if with != "" else "一个人"
			var end := "谁也没说话，看着太阳落进海里。" if int(result.talk) == 0 else "聊着今天看到的东西，船靠岸了才发现天黑了。"
			return {"ok": true, "record": record, "text": "你%s上了船，分了一份%s拼盘。%s" % [who, DISHES[int(result.dish)], end]}
		"fishing":
			if not record.has("started"): return {"ok": false, "error": "contest_not_started"}
			var fish: Array = record.get("fish", []).duplicate()
			fish.sort()
			fish.reverse()
			var score := 0
			for i in mini(3, fish.size()): score += int(fish[i])
			record.score = score
			record.place = place_among(score, rivals("fishing", int(facts.get("year", 1))))
			return {"ok": true, "record": record, "text": "钓到 %d 条，按尺寸算最好的三条共 %d 分，第 %d 名。" % [fish.size(), score, int(record.place)]}
		"lanterns":
			if record.get("found", []).size() < LANTERNS.size(): return {"ok": false, "error": "lanterns_missing"}
			record.finished = int(facts.minute)
			return {"ok": true, "record": record, "text": "三盏灯都认出来了。夜行的队伍从竹林边走过，纸面具在灯下一晃一晃。"}
		"craft":
			var item: String = str(result.get("item_id", ""))
			var quality: Variant = result.get("quality")
			if not _int_in(quality, 0, 3) or int(facts.get("inventory", {}).get(item, {}).get(int(quality), 0)) < 1: return {"ok": false, "error": "item_required"}
			if not str(facts.get("categories", {}).get(item, "")) in ["food", "processed_good"]: return {"ok": false, "error": "craft_not_eligible"}
			var filled := _int_in(result.get("material"), 0, MATERIALS.size() - 1) and _int_in(result.get("purpose"), 0, PURPOSES.size() - 1)
			var made := bool(facts.get("crafted", false))
			var score: int = int(quality) * 20 + (20 if made else 0) + (20 if filled else 0)
			record = {"item_id": item, "quality": int(quality), "crafted": made, "score": score, "place": place_among(score, rivals("craft", int(facts.get("year", 1))))}
			return {"ok": true, "record": record, "text": "参展得 %d 分（品质 %d×20、自制 %d、两栏 %d），加工品组第 %d 名。展品看完还给你。" % [score, int(quality), 20 if made else 0, 20 if filled else 0, int(record.place)]}
		"prayer":
			var shrine: String = str(result.get("shrine", ""))
			if not shrine in ["spring", "thunder"] or (shrine == "thunder" and not facts.get("restored", false)): return {"ok": false, "error": "shrine_unavailable"}
			if not _int_in(result.get("wish"), 0, WISHES.size() - 1): return {"ok": false, "error": "invalid_festival_result"}
			var prayed: Array = record.get("prayed", [])
			if shrine in prayed: return {"ok": false, "error": "already_prayed"}
			record.prayed = prayed + [shrine]
			if not record.has("fortune"):
				var rng := RandomNumberGenerator.new()
				rng.seed = hash("%s|%d|fortune" % [str(facts.get("seed", "")), (int(facts.day) - 1) / 112 + 1])
				record.fortune = rng.randi_range(0, FORTUNES.size() - 1)
			var where := "清源神社" if shrine == "spring" else "惊蛰宫"
			return {"ok": true, "record": record, "text": "你在%s许了“%s”的愿。今年的年签：%s。" % [where, WISHES[int(result.wish)], FORTUNES[int(record.fortune)]]}
	return {"ok": false, "error": "unknown_festival_game"}


## 存档里一份记录的样子对不对（读档时核对，只查结构，不重算）。
static func valid_record(k: Variant, v: Variant) -> bool:
	if not k is String or not v is Dictionary or v.size() > 10: return false
	var stamp := str(k).begins_with(STAMP_RALLY + ":")
	if stamp and not _valid_stamp(v): return false
	if v.has("practice") and (not stamp or not v.practice is Dictionary or not _valid_stamp(v.practice) or not v.practice.has("started") or v.practice.has("done") or v.practice.has("practice") or v.practice.size() > 3): return false
	if v.has("looked") and not v.looked is bool: return false
	if not stamp and v.has("elapsed_seconds") and (not (v.elapsed_seconds is int or v.elapsed_seconds is float) or not is_finite(float(v.elapsed_seconds)) or float(v.elapsed_seconds) < 0.0 or float(v.elapsed_seconds) > FISHING_SECONDS): return false
	if v.has("crafted") and not v.crafted is bool: return false
	if (v.has("season") and not v.season is bool) or (v.has("grown") and not v.grown is bool): return false
	if v.has("withdrawn") and (not (v.withdrawn is int or v.withdrawn is float) or float(v.withdrawn) != floorf(float(v.withdrawn)) or float(v.withdrawn) < 0.0 or float(v.withdrawn) > WITHDRAW_LIMIT): return false
	var parts: PackedStringArray = str(k).split(":")
	return parts.size() == 2 and (GAMES.has(parts[0]) or parts[0] == HARVEST) and parts[1].is_valid_int() and int(parts[1]) >= 1


static func _valid_stamp(record: Dictionary) -> bool:
	if record.has("registered") and not record.registered is bool: return false
	if record.has("elapsed_seconds"):
		var elapsed = record.elapsed_seconds
		if not (elapsed is float or elapsed is int) or not is_finite(float(elapsed)) or elapsed < 0.0 or not record.has("started"): return false
	for key in ["started", "finished"]:
		if record.has(key) and not _int_in(record[key], 0, 1439): return false
	if record.has("stamps"):
		var stamps = record.stamps
		if not stamps is Array or stamps.size() > STAMPS.size(): return false
		for id in stamps:
			if not id is String or not STAMPS.has(id) or stamps.count(id) != 1: return false
	if record.has("standings"):
		if not record.get("done", false) or not record.has("elapsed_seconds") or not record.standings is Array or record.standings.size() > STAMP_RIVALS.size() + 1: return false
		var players := 0
		for row in record.standings:
			if not row is Dictionary or not (row.get("id") == "player" or STAMP_RIVALS.has(row.get("id"))) or not _int_in(row.get("centis"), 0, 2147483647) or not _int_in(row.get("place"), 1, STAMP_RIVALS.size() + 1): return false
			if row.id == "player":
				players += 1
				if row.place != record.get("place"): return false
		if players != 1 and not record.standings.is_empty(): return false
	return true
