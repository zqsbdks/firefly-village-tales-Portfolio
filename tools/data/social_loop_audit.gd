extends RefCounted
## 56 人社交闭环检查（2026-11-10，路线图 M1-06）：逐人核对生日、喜好、心愿（类别、要交的东西、谢礼）和原件对不对得上；
## 370 个心愿要交的东西拿不拿得到（第一年会碰到的 1、3 心要第一年拿得到、不卡季节），370 段好感剧情的地图去不去得了、
## 条件凑不凑得齐、最早哪天能演；1601 封来信寄不寄得出；交往和求婚的东西、约定地点、村民每天找不找得到人。
## 只读配置和设定原件，不跑游戏、不碰存档、不改任何定值。来源推导用 tools/data/content_sources.gd（说明见 docs/systems/内容与解锁依赖.md）。
## 共用：检查脚本 tools/data/check_social_loop.gd（写报告）、测试 tests/clear_farm/test_clear_farm_social_loop.gd（查硬问题为零）。
## 三类结果：errors 硬问题（演不了、拿不到、数据坏了）；mismatches 原件和现在游戏对不上的（含已经定下的开发决定）；notes 提醒（不卡，但要知道）。
const Sources = preload("res://tools/data/content_sources.gd")
const Config = preload("res://runtime/game_config.gd")
const Village = preload("res://runtime/villagers.gd")
const HeartEvents = preload("res://runtime/heart_events.gd")
const Mail = preload("res://runtime/npc_mail.gd")
const World = preload("res://runtime/clear_world.gd")
const ItemNames = preload("res://runtime/item_names.gd")
const Catalog = preload("res://runtime/item_catalog.gd")
const Social = preload("res://core/social_progression.gd")
const Clock = preload("res://core/world_clock.gd")
const WeatherCalendar = preload("res://runtime/weather_calendar.gd")
const Economy = preload("res://runtime/game_economy.gd")

const SOURCE_PEOPLE := "res://docs/design_source/npc_v4_1/source_v3_3/farm_npc_characters_v3_3.json"
const SOURCE_WISHES := "res://docs/design_source/npc_v4_1/all_npc_odd_heart_wishes_v4_1.json"
## 第一年会碰到的：1、3 心心愿，2、4 心剧情（和内容与依赖总账一个口径，Sources.FIRST_YEAR_HEART）。
const FIRST_YEAR_HEART := 4
const YEAR_DAYS := 112
## 剧情“最早哪天能演”往后找几年（天气按存档时钟的默认种子逐天算，和游戏里一样）。
const SEARCH_YEARS := 3
## 天天聊天、每周送两次最爱的东西、心愿一开就做，最快第 2 天到 2 心、第 8 天到 4 心；这里留两天余量。
const EARLIEST_2_HEARTS := 4
const EARLIEST_4_HEARTS := 10
## 不用买、开春就捡得到的东西（砍树挖树桩、清障、九曲旧矿第 1 段）：1 心心愿要交的只能是这些，或者店里开局就上架、四季都卖的。
const EARLY_BASIC := ["木材", "硬木", "石头", "纤维", "竹子", "黏土"]
const SEASON_NAMES := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
const TIER_NAMES := {"love": "最爱", "like": "喜欢", "neutral": "一般", "dislike": "讨厌", "hate": "最讨厌"}
const KIND_NAMES := {"give": "交物", "talk": "商量", "meet": "约定", "home": "在家"}
## 原件“礼物方向”里的说法 → 游戏里的礼物类别（这人自己的最爱、喜欢里要有这类东西）。只对得上类别的才列。
const DIRECTION_HINTS := [
	["米食", ["米食"]], ["茶点|茶食", ["甜点", "咸点", "茶"]], ["点心|甜点|糖点|果点|甜咸点", ["甜点", "咸点"]], ["咸味", ["咸点"]],
	["水果|果物|果实|花果", ["水果", "野果"]], ["果饮", ["饮品"]], ["布料", ["布料"]], ["纸工", ["纸工材料"]],
	["木制|木材|木工材料", ["木料"]], ["金属材料|金属|矿材", ["金属锭", "矿石"]], ["石类", ["奇石", "矿物"]],
	["鱼料理", ["鱼料理", "鱼"]], ["(?<!手)作物", ["蔬菜", "谷物"]], ["农用材料", ["饲料", "材料"]], ["采集", ["山野采集", "山菜", "菌菇", "野果"]],
	["养虫用品", ["虫食"]], ["食材", ["蔬菜", "调料", "畜产品", "鱼", "山野采集", "谷物"]],
	["料理|菜肴|家常饭|热食|便食|家常菜|饭菜|家常食", ["料理"]]]

var errors: Array = []
var mismatches: Array = []
var notes: Array = []
## 报告用的表：people 逐人一行；events 逐段；wishes 逐个；summary 概况数字。
var people: Array = []
var events: Array = []
var wishes: Array = []
var summary: Dictionary = {}
## 第一年的链（1 心心愿 → 2 心剧情 → 3 心心愿 → 4 心剧情）最早哪天走得完：编号 → {"first2": 天, "first4": 天}（0 是两年里走不到）。
var chain: Dictionary = {}

var _src
var _have_all: Dictionary = {}
var _have_y1: Dictionary = {}
var _can_all: Dictionary = {}
var _can_y1: Dictionary = {}
## 天气随存档（2026-11-11）：检查默认按种子 1 的日历算（含开春第一天、节日晴，惊蛰雷雨）；走满一年的测试换成会话自己的种子（use_weather_seed）。
var _clock = _weather_clock(1)
var _weather_cache: Dictionary = {}
var _round_cache: Dictionary = {}
var _open_offers: Dictionary = {}  # 店里开局就上架、四季都卖、不要解锁的东西
var _source_people: Dictionary = {}
var _source_wishes: Dictionary = {}
var _draft_wishes: Dictionary = {}
const DRAFT_WISHES := "res://data/villager_text/wishes.json"


func _err(text: String) -> void:
	errors.append(text)


func _mis(text: String) -> void:
	mismatches.append(text)


func _note(text: String) -> void:
	notes.append(text)


static func _json(path: String) -> Variant:
	if not FileAccess.file_exists(path): return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func day_text(day: int) -> String:
	if day <= 0: return "演不了"
	var season: String = ["春", "夏", "秋", "冬"][((day - 1) / 28) % 4]
	return "第 %d 年%s %d 日" % [(day - 1) / YEAR_DAYS + 1, season, (day - 1) % 28 + 1]


func item_name(id: String) -> String:
	var n := ItemNames.name_of(id)
	return n if n != "" else id


func bundle_text(need: Dictionary) -> String:
	var parts := []
	for id in need:
		if not str(id).begins_with("wish_"): parts.append("%s×%d" % [item_name(str(id)), int(need[id])])
	return "、".join(parts) if not parts.is_empty() else "—"


static func _weather_clock(seed_value: int):
	var clock = Clock.new()
	clock.configure(WeatherCalendar.config(seed_value))
	return clock


func use_weather_seed(seed_value: int) -> void:
	_clock = _weather_clock(seed_value)
	_weather_cache = {}


func weather_on(day: int) -> String:
	if not _weather_cache.has(day): _weather_cache[day] = _clock._weather_for(day)
	return _weather_cache[day]


static func season_of(day: int) -> String:
	return Clock.SEASONS[((day - 1) / 28) % 4]


static func festival_on(day: int) -> String:
	return Village.festival_on(season_of(day), (day - 1) % 28 + 1)


## 全部检查跑一遍。
func run() -> void:
	_src = Sources.new()
	_src.solve(false, false, false)
	_have_all = _src.have.duplicate()
	_can_all = _src.can.duplicate()
	_src.solve(true, false, false)
	_have_y1 = _src.have.duplicate()
	_can_y1 = _src.can.duplicate()
	for o in Economy.offers():
		if o.get("seasons", []).size() >= 4 and o.get("required_unlocks", []).is_empty() and o.get("required_host_gates", []).is_empty() and str(o.get("unlock_status", "open")) == "open":
			_open_offers[str(o.item)] = str(o.get("source_shop_name", o.shop))
	var sp: Variant = _json(SOURCE_PEOPLE)
	var sw: Variant = _json(SOURCE_WISHES)
	if not sp is Dictionary or not sw is Dictionary:
		_err("设定原件读不到：%s 或 %s" % [SOURCE_PEOPLE, SOURCE_WISHES])
		return
	for p in sp.people: _source_people[str(p.id)] = p
	for c in sw.characters: _source_wishes[str(c.npc_id)] = c
	var dw: Variant = _json(DRAFT_WISHES)
	if dw is Dictionary: _draft_wishes = dw.people
	else: _err("新稿心愿读不到：%s" % DRAFT_WISHES)
	check_people()
	check_wishes()
	check_events()
	check_mail()
	check_interlocks()


# ---------------------------------------------------------------- 人、生日、喜好
static func given_name(full: String) -> String:
	return full.substr(1) if full.substr(0, 1) in ["橘", "榊"] else full.substr(2)


func check_people() -> void:
	var ids: Array = Village.ids()
	var have: Array = ids.duplicate()
	have.sort()
	var want: Array = _source_people.keys()
	want.sort()
	if have != want: _err("村民名单和原件 56 人对不上")
	var festival_days := {}
	for fid in Village.config().get("festivals", {}):
		var f: Dictionary = Village.festival(fid)
		festival_days[Clock.SEASONS.find(str(f.season)) * 28 + int(f.day)] = str(f.get("name", fid))
	var seen_birthdays := {}
	var per_season := [0, 0, 0, 0]
	var index: Dictionary = Village._gift_index()
	var unresolved := {}
	for id in ids:
		var p: Dictionary = Village.person(id)
		var s: Dictionary = _source_people.get(id, {})
		var row := {"id": id, "name": str(p.name)}
		if s.is_empty(): continue
		if str(s.name) != str(p.name): _err("%s：名字和原件不一样（原件 %s）" % [p.name, s.name])
		if bool(s.marriage_candidate) != Village.romance(id): _err("%s：能不能结婚和原件不一样" % p.name)
		if str(s.life_stage) in ["儿童", "青少年"] and Village.romance(id): _err("%s：儿童、青少年不能是婚恋对象" % p.name)
		# 生日：原件只说“全员有固定生日，统一排期后补具体日期”，日期是开发定；这里查每人一天、不撞节日和春 1 日。
		var day := int(p.get("birthday", 0))
		row["birthday"] = Village.birthday_text(id)
		if day < 2 or day > YEAR_DAYS: _err("%s：没有生日或生日在春 1 日" % p.name)
		elif festival_days.has(day): _err("%s：生日撞了节日（%s）" % [p.name, festival_days[day]])
		elif seen_birthdays.has(day): _err("%s：生日和%s同一天" % [p.name, seen_birthdays[day]])
		else:
			seen_birthdays[day] = str(p.name)
			per_season[(day - 1) / 28] += 1
		# 喜好：点名的东西都要在物品表里；最爱至少四样，里面要有不贵的。
		var g: Dictionary = Village.gifts(id)
		var cheapest := 1000000
		for tier in Village.GIFT_TIERS:
			for label in g.get(tier, []):
				var item := Village.item_by_name(str(label))
				if item == "":
					unresolved[str(label)] = true
					_err("%s：喜好里的“%s”物品表里没有" % [p.name, label])
				elif not Village.giftable(item): _err("%s：喜好里的“%s”不能当礼物送" % [p.name, label])
				elif tier == "love": cheapest = mini(cheapest, int(Catalog.item(item).get("price", 0)))
			for cat in g.get("categories", {}).get(tier, []):
				if not index.members.has(str(cat)): _err("%s：喜好里的类别“%s”没有定义" % [p.name, cat])
		for tier in ["love", "like", "dislike", "hate"]:
			if g.get(tier, []).is_empty() and g.get("categories", {}).get(tier, []).is_empty(): _err("%s：五档喜好缺“%s”" % [p.name, TIER_NAMES[tier]])
		if g.get("love", []).size() < 4: _err("%s：最爱不到四样" % p.name)
		if cheapest > 200: _mis("%s：最爱里最便宜的也要 %dG（原件多处写明不把贵东西设成唯一最爱）" % [p.name, cheapest])
		row["love"] = "、".join(g.get("love", []))
		# 原件“礼物方向”里说到的类别，这人自己的最爱、喜欢里要有。
		var direction := str(s.get("gift_direction", ""))
		row["direction"] = direction
		var mine: Dictionary = Village.gift_map(id)
		var missing := []
		for hint in DIRECTION_HINTS:
			var re := RegEx.new()
			re.compile(str(hint[0]))
			var hit := re.search(direction)
			if hit == null: continue
			var ok := false
			for cat in hint[1]:
				for item in index.members.get(str(cat), {}):
					if str(mine.get(item, "")) in ["love", "like"]:
						ok = true
						break
				if ok: break
			if not ok: missing.append(hit.get_string())
		row["direction_missing"] = missing
		if not missing.is_empty(): _mis("%s：原件礼物方向里的“%s”，他（她）自己的最爱、喜欢里没有对应的东西（礼物方向：%s）" % [p.name, "、".join(missing), direction])
		# 配偶送礼只给可婚对象，东西都在物品表里。
		if Village.romance(id):
			var raw: Array = p.get("spouse_gifts", [])
			if raw.size() < 3: _err("%s：配偶送礼不到三样" % p.name)
			for label in raw:
				if Village.item_by_name(str(label)) == "": _err("%s：配偶送礼里的“%s”物品表里没有" % [p.name, label])
		elif p.has("spouse_gifts"): _err("%s：不是可婚对象却有配偶送礼" % p.name)
		people.append(row)
	if per_season != [14, 14, 14, 14]: _mis("生日每季人数不是 14：%s" % str(per_season))
	# 好感剧情里说到某人过生日、又写明了季节的，生日要在那个季节。
	var all_events: Dictionary = HeartEvents.config().events
	for eid in all_events:
		var e: Dictionary = all_events[eid]
		var seasons: Array = e.trigger.get("seasons", [])
		if seasons.size() != 1: continue
		var text := ""
		for line in e.lines: text += str(line.get("text", "")) + "\n"
		if not "生日" in text: continue
		for id in e.cast:
			var short := given_name(Village.name_of(str(id)))
			if (short + "的生日") in text or (short + "生日") in text:
				var day := int(Village.person(str(id)).get("birthday", 0))
				if Clock.SEASONS[(day - 1) / 28] != str(seasons[0]):
					_err("%s：好感剧情 %s 写他（她）在%s天过生日，生日却是%s" % [Village.name_of(str(id)), eid, SEASON_NAMES[str(seasons[0])], Village.birthday_text(str(id))])
				else:
					_note("%s：好感剧情 %s《%s》演的是他（她）的生日（生日 %s），触发条件现在是整个%s季都行，不只生日那天（好感剧情数据，交 M2-06）" % [Village.name_of(str(id)), eid, e.title, Village.birthday_text(str(id)), SEASON_NAMES[str(seasons[0])]])
	summary["people"] = ids.size()
	summary["birthdays_per_season"] = per_season


# ---------------------------------------------------------------- 心愿
## 这件东西只在哪几季有（[] 是不分季节）：作物、果树、鱼、采集物看物品表写的季节；店里常年卖的不算。
func seasons_of(id: String) -> Array:
	var e: Dictionary = Catalog.item(id)
	if _open_offers.has(id): return []
	for key in ["crop", "tree", "fish", "forage"]:
		if e.get(key) is Dictionary and e[key].get("seasons") is Array:
			return [] if e[key].seasons.size() >= 4 else e[key].seasons
	return []


## 一年四季都拿得到（第一年口径）：自己不分季节，做它的那条路上的原料也都不分季节。
func year_round(id: String, depth := 0) -> bool:
	if _round_cache.has(id): return _round_cache[id]
	if not _have_y1.has(id) or depth > 6: return false
	var ok := seasons_of(id).is_empty()
	if ok:
		var route: Dictionary = _have_y1[id]
		for need in route.get("items", {}):
			if str(need).begins_with("@") or str(need) in route.get("keep", []): continue
			if not year_round(str(need), depth + 1):
				ok = false
				break
	_round_cache[id] = ok
	return ok


func check_wishes() -> void:
	var counts := {}
	var draft_counts := {}
	var early_checked := 0
	var later_not_first_year := []
	var deviation_give := 0
	var seasonal := []
	var partial_rewards := []
	for id in Village.ids():
		var p: Dictionary = Village.person(id)
		var name := str(p.name)
		var source: Dictionary = _source_wishes.get(id, {})
		var by_heart := {}
		for w in source.get("wishes", []): by_heart[int(w.required_heart)] = w
		var game: Dictionary = p.get("wishes", {})
		var hearts: Array = game.keys().map(func(k): return int(k))
		hearts.sort()
		var want: Array = by_heart.keys()
		want.sort()
		if hearts != want: _err("%s：心愿的心级和原件不一样（游戏 %s，原件 %s）" % [name, str(hearts), str(want)])
		if hearts != Social.gates(Village.romance(id)): _err("%s：心愿的心级和好感核心的门槛不一样" % name)
		for star in hearts:
			var w: Dictionary = game[str(star)]
			var s: Dictionary = by_heart.get(star, {})
			var label := "%s %d 心《%s》" % [name, star, w.title]
			var kind := str(w.kind)
			counts[kind] = int(counts.get(kind, 0)) + 1
			var need: Dictionary = Config.social().npcs[id].wishes[str(star)]
			var prize: Dictionary = Config.WISH_INFO[id][str(star)][1]
			var row := {"npc": id, "name": name, "star": star, "title": str(w.title), "kind": kind, "need": bundle_text(need), "reward": _prize_text(prize),
				"first_year": true, "year_round": true}
			# 2026-11-22 村民新稿（用户 2026-11-21 定旧稿作废）：文字、类别、地点照 data/villager_text/wishes.json，不再对原件。
			var d: Dictionary = _draft_wishes.get(id, {}).get("wishes", {}).get(str(star), {})
			if d.is_empty(): _err("%s：新稿里没有这个心愿" % label)
			else:
				if str(w.get("source", "")) != str(d.source): _err("%s：编号和新稿不一样" % label)
				if str(w.title) != str(d.title): _err("%s：标题和新稿不一样" % label)
				if str(w.text) != "%s——%s" % [d.title, _joined(d.text)]: _err("%s：开口的话和新稿不一样" % label)
				if str(w.complete) != _joined(d.complete): _err("%s：完成时的话和新稿不一样" % label)
				if kind != str(d.kind): _err("%s：类别和新稿不一样" % label)
				var dk := str(d.kind)
				draft_counts[dk] = int(draft_counts.get(dk, 0)) + 1
			if star > 9 and not Village.romance(id): _err("%s：不是可婚对象却有 %d 心心愿" % [label, star])
			# 要交的东西：换得到编号、全年拿得到；1、3 心第一年拿得到，而且不卡季节。
			if kind == "give":
				var real := {}
				for item in need:
					if not str(item).begins_with("wish_"): real[str(item)] = int(need[item])
				if real.is_empty(): _err("%s：交物心愿却没有要交的东西（名字在物品表里找不到？）" % label)
				for item in real:
					if not ItemNames.known(item): _err("%s：要交的 %s 物品表里没有" % [label, item])
					elif not _have_all.has(item): _err("%s：要交的%s没有常规来源" % [label, item_name(item)])
					elif not _have_y1.has(item):
						row.first_year = false
						if star <= FIRST_YEAR_HEART: _err("%s：要交的%s第一年拿不到" % [label, item_name(item)])
					# 1 心是刚认识的时候：开春就要拿得到（店里开局上架四季都卖的，或随手捡得到的木石竹）。黑川铃音照原件。
					if star == 1 and not _open_offers.has(item) and not item_name(item) in EARLY_BASIC:
						_mis("%s：要交的%s不是开春就有的东西" % [label, item_name(item)])
					if star <= FIRST_YEAR_HEART and _have_y1.has(item) and not year_round(item):
						row.year_round = false
						seasonal.append("%s：%s只在%s季有" % [label, item_name(item), "、".join(seasons_of(item).map(func(x): return SEASON_NAMES.get(str(x), str(x))))])
				if star <= FIRST_YEAR_HEART: early_checked += 1
				elif not row.first_year: later_not_first_year.append("%s：%s" % [label, bundle_text(need)])
			elif need != {"wish_" + kind: 1}: _err("%s：%s心愿的条件写错了" % [label, KIND_NAMES.get(kind, kind)])
			# 约定的地方：有这个地方，去得了。
			if kind == "meet":
				var place: Dictionary = Village.place(str(w.meet))
				if place.is_empty(): _err("%s：约定的地方 %s 没有" % [label, w.meet])
				elif not _src.gates_of(str(place.area)).is_empty(): _err("%s：约定的地方在关卡后面（%s）" % [label, w.meet])
			# 谢礼：写的东西物品表里有；开放项登记过。
			var raw: Array = w.get("reward", {}).get("items", [])
			if not raw.is_empty():
				var first: Dictionary = raw[0]
				var full := true
				for nm in first:
					if ItemNames.id(str(nm)) == "": full = false
				if not full: partial_rewards.append("%s：写的是 %s，实际给 %s" % [label, _names_text(first), _prize_text(prize)])
			if prize.has("unlock") and not Config.WISH_UNLOCKS.has(str(prize.unlock)): _err("%s：谢礼开放的 %s 没登记" % [label, prize.unlock])
			if int(prize.get("money", 0)) <= 0 and prize.get("items", {}).is_empty() and str(prize.get("note", "")) == "": _err("%s：没有谢礼" % label)
			if star <= 3 and str(w.get("status", "")) != "开发定·暂定": _err("%s：第一年会碰到的心愿没标“开发定·暂定”" % label)
			wishes.append(row)
	if counts != draft_counts: _err("心愿四类的个数和新稿不一样：%s / %s" % [str(counts), str(draft_counts)])
	if false: _mis("心愿类别：原件 360 个模板心愿的目标都是“一起看看某样东西、给个建议”（11、13 心是“和恋人做一次简单决定”，15～19 心是“和配偶整理或欣赏”），没有一个要交东西；游戏 2026-11-07 按标题分成四类，其中 1 心“整理”、5 心“小小试验”共 %d 个做成了交物（要交什么是开发定），玩家交了东西，对方说的还是“这个办法挺好，谢谢你愿意听我说”。主管 2026-11-10 定放到 M2-06 再改（改成商量类、或者改完成时那句话），清单是除黑川铃音外 55 人的 1 心和 5 心。" % deviation_give)
	if false: _mis("心愿对白：原件每个心愿有开口、进行中、完成三句，游戏只接了开口和完成；370 句“进行中”的话（例如“棋盘还放在那里，不用特意赶时间。”）没有用上（接上要动村民窗口，交 M2-06）。")
	if false: _mis(("商量类心愿：%d 个都用同两句通用回答（“认真想了想，说了自己的办法”“先听对方说完，再一起拿主意”），选哪句结果一样；原件只给了目标语义，没有选项文字（交 M2-06）。") % int(counts.get("talk", 0)))
	for line in seasonal: _mis("第一年心愿卡季节——" + line)
	for line in partial_rewards: _mis("谢礼里有物品表没有的名字——" + line)
	if not later_not_first_year.is_empty():
		_note("5 心以上的交物心愿里，要交的东西第一年常规来源拿不到的 %d 个（按总账口径算后期，交 M2-06 验收）：%s" % [later_not_first_year.size(), "；".join(later_not_first_year)])
	summary["wishes"] = counts
	summary["wish_first_year_give"] = early_checked
	summary["wish_seasonal"] = seasonal.size()


func _prize_text(prize: Dictionary) -> String:
	var parts := []
	if int(prize.get("money", 0)) > 0: parts.append("%dG" % int(prize.money))
	for item in prize.get("items", {}): parts.append("%s×%d" % [item_name(str(item)), int(prize.items[item])])
	if str(prize.get("note", "")) != "": parts.append(str(prize.note))
	return "、".join(parts)


static func _names_text(group: Dictionary) -> String:
	var parts := []
	for nm in group: parts.append("%s×%d" % [str(nm), int(group[nm])])
	return "、".join(parts)


# ---------------------------------------------------------------- 好感剧情
## 这段剧情从 from_day 到 to_day 里最早哪天条件凑得齐（季节、天气、星期、日期、休息日、节日、时段都按游戏的判断）；没有为 0。
func first_day(t: Dictionary, rest: Array, from_day := 1, to_day := YEAR_DAYS * SEARCH_YEARS) -> int:
	var minute := maxi(int(t.get("from", 0)), 360)
	for day in range(from_day, to_day + 1):
		var c := {"day": day, "minute": minute, "season": season_of(day), "weather": weather_on(day), "festival": festival_on(day)}
		if HeartEvents.matches(t, str(t.area), c, rest): return day
	return 0


func check_events() -> void:
	var all: Dictionary = HeartEvents.config().events
	if all.size() != 370: _err("好感剧情不是 370 段（%d）" % all.size())
	var source_ids := {}
	var title_changed := 0
	var by_season := {"spring": 0, "summer": 0, "autumn": 0, "winter": 0, "any": 0}
	var first_year_late := []
	var story_door := []
	var gated := []
	var dawn := []
	var second_year := []
	var with_notes := 0
	for id in Village.ids():
		var s: Dictionary = _source_people.get(id, {})
		var name := Village.name_of(id)
		var rest: Array = Village.person(id).get("rest", [])
		for se in s.get("events", []):
			var eid := str(se.event_id)
			source_ids[eid] = true
			var e: Dictionary = all.get(eid, {})
			var heart := int(se.heart)
			var label := "%s %d 心《%s》" % [name, heart, e.get("title", se.title)]
			if e.is_empty():
				_err("%s：原件有这段剧情，游戏里没有（%s）" % [label, eid])
				continue
			if str(e.npc) != id or int(e.heart) != heart: _err("%s：人或心级和原件不一样" % label)
			if str(e.title) != str(se.title): title_changed += 1
			# 出场的人照原件；第一个是本人。
			var cast: Array = e.cast.duplicate()
			cast.sort()
			var want_cast: Array = se.get("cast_ids", []).duplicate()
			want_cast.sort()
			if cast != want_cast: _mis("%s：出场的人和原件不一样（游戏 %s，原件 %s）" % [label, "、".join(e.cast.map(func(x): return Village.name_of(str(x)))), "、".join(se.cast)])
			if str(e.cast[0]) != id: _err("%s：出场的第一个不是本人" % label)
			# 先后和关系：原件每段接上一段；12、14 心要交往或已婚，16～20 心要已婚。游戏由好感核心的心级上限和 next_story 保证。
			var prev: Variant = se.get("previous_event_id")
			if (heart == 2 and prev != null) or (heart > 2 and str(prev) != HeartEvents.id_for(id, heart - 2)): _err("%s：原件的前一段不是上一颗心的剧情" % label)
			var rel := str(se.get("required_relationship", ""))
			var expect: String = "any" if heart <= 10 else ("dating_or_married" if heart <= 14 else "married")
			if rel != expect: _err("%s：原件的关系条件 %s 和游戏按心级的做法（%s）对不上" % [label, rel, expect])
			if heart > 10 and not Village.romance(id): _err("%s：不是可婚对象却有 %d 心剧情" % [label, heart])
			# 触发：地图有、去得了；时段在一天里；三年里至少每年都有凑得齐条件的日子（原件：不设永久可错过的窗口）。
			var t: Dictionary = e.trigger
			var area := str(t.area)
			var row := {"id": eid, "npc": id, "name": name, "heart": heart, "title": str(e.title), "where": str(t.text), "when": "%s %s" % [str(t.when), str(t.time)],
				"first": 0, "notes": e.get("notes", [])}
			if not e.get("notes", []).is_empty(): with_notes += 1
			if not World.AREAS.has(area):
				_err("%s：剧情的地图 %s 没有" % [label, area])
				events.append(row)
				continue
			var gates: Array = _src.gates_of(area)
			for g in gates:
				if not _can_all.has(str(g)): _err("%s：地图在关卡 %s 后面，这道关卡清不开" % [label, g])
				elif heart <= FIRST_YEAR_HEART and not _can_y1.has(str(g)): _err("%s：第一年会碰到的剧情，地图在第一年清不开的关卡后面" % label)
			if not gates.is_empty(): gated.append(label)
			if int(t.from) >= int(t.to) or int(t.to) <= 360 or int(t.from) > 1559: _err("%s：时段不在一天里（%s）" % [label, t.time])
			var first := first_day(t, rest)
			row.first = first
			if first == 0: _err("%s：三年里没有一天条件凑得齐（%s %s）" % [label, t.when, t.time])
			elif first > YEAR_DAYS * 2: _err("%s：头两年都凑不齐条件，要等到%s（%s %s）" % [label, day_text(first), t.when, t.time])
			elif first > YEAR_DAYS:
				if heart <= FIRST_YEAR_HEART: first_year_late.append("%s（%s %s，最早%s）" % [label, t.when, t.time, day_text(first)])
				else: second_year.append("%s（%s %s，最早%s）" % [label, t.when, t.time, day_text(first)])
			var seasons: Array = t.get("seasons", [])
			if heart <= FIRST_YEAR_HEART: by_season[str(seasons[0]) if seasons.size() == 1 else "any"] += 1
			# 屋里的剧情：时段落在关门时间里的，靠“剧情该演时门为玩家开着”（会话 _story_due_in）。
			if not Village.room(area).is_empty():
				var open := false
				for weekday in 7:
					var allowed: Array = HeartEvents._ints(t.get("weekdays", []))
					if not allowed.is_empty() and not weekday in allowed: continue
					for minute in range(maxi(int(t.from), 360), int(t.to), 10):
						if Village.door_open(area, minute, weekday, false):
							open = true
							break
					if open: break
				if not open: story_door.append(label)
			if int(t.to) <= 480 and not area in ["home", "farm"]: dawn.append("%s（%s）" % [label, t.time])
			events.append(row)
	for eid in all:
		if not source_ids.has(eid): _err("游戏里多出一段原件没有的剧情：%s" % eid)
		if int(all[eid].trigger.to) - maxi(int(all[eid].trigger.from), 360) < 30: _err("剧情 %s 的时段不到半小时（%s）" % [eid, all[eid].trigger.time])
	var chain_late := compute_chain()
	if not chain_late.is_empty():
		_mis("第一年走不完“1 心心愿 → 2 心剧情 → 3 心心愿 → 4 心剧情”的有 %d 人——剧情要按先后演，2 心剧情的季节排在 4 心剧情后面，或者 4 心剧情只在年初某一天：%s。不卡死，主管 2026-11-10 定照原件、不调触发季节，第二年演完。" % [chain_late.size(), "；".join(chain_late)])
	summary["chain_first_year"] = chain.size() - chain_late.size()
	if title_changed > 0:
		_mis("好感剧情标题：370 段里 %d 段和原件 V3.3 的标题不一样——用户 2026-11-06 让先修原件梗概再写剧本，标题跟着修订稿（docs/gameplay/好感剧情修订/）走，编号、心级、出场的人没变。" % title_changed)
	_mis("好感剧情触发：原件每段都写“待地图与实际作息后配置，不设永久可错过窗口”，没有给地点和时段；现在的地图、季节、天气、时段是照剧本文字对的（开发定·暂定），其中 %d 段生成时留了“对不上”的备注（剧情数据的 notes），交 M2-06 逐段看。" % with_notes)
	if not first_year_late.is_empty():
		_mis("第一年会碰到的剧情（2、4 心）里，第一年没有一天凑得齐条件的 %d 段：%s" % [first_year_late.size(), "；".join(first_year_late)])
	if not second_year.is_empty():
		_note("6 心以上的剧情里，第一年没有一天凑得齐条件、第二年才有的 %d 段（天气是按日子定死的，窄日期加天气的条件会这样；交 M2-06）：%s" % [second_year.size(), "；".join(second_year)])
	if not story_door.is_empty():
		_note("剧情时段整段落在那间屋子关门时间里的 %d 段（靠“剧情该演时门为玩家开着”，会话 _story_due_in；测试实走过）：%s" % [story_door.size(), "；".join(story_door)])
	if not gated.is_empty(): _note("地图在关卡后面的剧情 %d 段：%s" % [gated.size(), "；".join(gated)])
	if not dawn.is_empty(): _note("早上 8 点前就结束、又不在农场的剧情 %d 段（玩家 6 点起床，要赶过去）：%s" % [dawn.size(), "；".join(dawn)])
	_note("第一年会碰到的剧情（2、4 心共 112 段）按季节：春 %d、夏 %d、秋 %d、冬 %d、不限季节或跨季 %d。只在一个季节演的要等到那个季节，不卡死，但 4 心在冬天的人第一年春天认识也得等到冬天才往下走。" % [by_season.spring, by_season.summer, by_season.autumn, by_season.winter, by_season.any])
	summary["events"] = all.size()
	summary["event_titles_changed"] = title_changed
	summary["event_first_year_by_season"] = by_season


## 第一年的链：2 心剧情要先到 2 心（做完 1 心心愿），4 心剧情要先看过 2 心剧情、到 4 心（做完 3 心心愿）。
## 填好 chain，返回第一年走不完的人（说明文字）。只看剧情数据和日历，不读原件、不推来源，实走测试单独用它。
func compute_chain() -> Array:
	var all: Dictionary = HeartEvents.config().events
	var chain_late := []
	chain = {}
	for id in Village.ids():
		var rest: Array = Village.person(id).get("rest", [])
		var t2: Dictionary = all.get(HeartEvents.id_for(id, 2), {}).get("trigger", {})
		var t4: Dictionary = all.get(HeartEvents.id_for(id, 4), {}).get("trigger", {})
		if t2.is_empty() or t4.is_empty(): continue
		var first2 := first_day(t2, rest, EARLIEST_2_HEARTS, YEAR_DAYS * 2)
		var first4 := first_day(t4, rest, maxi(first2, EARLIEST_4_HEARTS), YEAR_DAYS * 2) if first2 > 0 else 0
		# 2026-11-22 新稿有跨人前置（trigger.after_events）：要先看别人 4 心以上的剧情，第一年只走到 4 心的链里排不到，算到第二年。
		var needs_later: Array = t4.get("after_events", []).filter(func(x): return int(all.get(str(x), {}).get("heart", 0)) > 4)
		if first4 > 0 and not needs_later.is_empty() and first4 <= YEAR_DAYS: first4 = YEAR_DAYS + 1
		chain[id] = {"first2": first2, "first4": first4}
		if first2 == 0 or first4 == 0: _err("%s：2 心、4 心剧情两年里接不上" % Village.name_of(id))
		elif first4 > YEAR_DAYS:
			chain_late.append("%s（2 心《%s》%s，最早%s；4 心《%s》%s，要等到%s）" % [Village.name_of(id), all[HeartEvents.id_for(id, 2)].title, t2.when, day_text(first2),
				all[HeartEvents.id_for(id, 4)].title, t4.when, day_text(first4)])
	return chain_late


# ---------------------------------------------------------------- 来信
func check_mail() -> void:
	var cfg: Dictionary = Mail.config()
	var letters: Array = cfg.get("letters", [])
	var kinds := {}
	var ids := {}
	for l in letters: ids[str(l.id)] = true
	var early_attachments := 0
	for l in letters:
		var kind := str(l.kind)
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		var npc := str(l.npc)
		var label := "来信 %s" % str(l.id)
		if not npc in Village.ids() and not npc in ["parent","mother","father","clinic","office"]:
			_err("%s：寄信人 %s 不在名单里" % [label, npc])
			continue
		var top := 20 if Village.romance(npc) else 10
		match kind:
			"social", "gift", "recipe", "seasonal_letter", "annual_letter":
				if int(l.get("hearts", 0)) > top: _err("%s：要 %d 心，%s到不了" % [label, int(l.hearts), Village.name_of(npc)])
				if l.has("season") and not str(l.season) in Clock.SEASONS: _err("%s：季节写错了" % label)
				if l.has("year") and (int(l.year) < 1 or int(l.year) > 3): _err("%s：年份写错了" % label)
			"service_notice":
				if not str(l.get("trigger", "")) in ["welcome", "mail_howto", "kitchen_tip", "wish_tip"]: _err("%s：说明信的条件不认识" % label)
			"wish_offer", "wish_progress", "wish_thanks": _err("%s：心愿信不能进入投递表" % label)
			"random_gift","news","family","rescue","unlock","shop_notice","dating","anniversary","spouse_away","story_invite","story_followup":
				if not l.get("new_format",false): _err("%s：缺少新格式标记" % label)
			"dating_letter", "married_letter":
				if not Village.romance(npc): _err("%s：%s不是可婚对象" % [label, Village.name_of(npc)])
				if not str(l.get("rel", "")) in ["dating", "married"]: _err("%s：关系条件写错了" % label)
				if l.has("after") and not ids.has(str(l.after)): _err("%s：要排在一封不存在的信后面" % label)
			_: _err("%s：信的种类 %s 不认识" % [label, kind])
		for item in l.get("attachments", {}):
			if not ItemNames.known(str(item)): _err("%s：附件 %s 物品表里没有" % [label, item])
		if not l.get("attachments", {}).is_empty() and int(l.get("hearts", 0)) <= FIRST_YEAR_HEART: early_attachments += 1
	if ids.size()!=letters.size() or kinds.size()!=cfg.kinds.size() or kinds.keys().any(func(k): return int(kinds[k])!=int(cfg.kinds.get(k,-1))): _err("来信编号重复或分类统计不符")
	_note("普通信每天最多 %d 封，季节与年度信每季合计 %d 封。准时信单独投递。" % [int(cfg.per_day),int(cfg.season_cap)])
	summary["mail"] = kinds
	summary["mail_early_attachments"] = early_attachments


# ---------------------------------------------------------------- 互锁
func check_interlocks() -> void:
	# 交往、求婚的东西拿得到（竹编手环森田木工坊卖；星石戒指要合成）。
	for token in [Village.DATING_ITEM, Village.PROPOSAL_ITEM]:
		if not ItemNames.known(token): _err("交往、求婚用的 %s 物品表里没有" % token)
		elif not _have_all.has(token): _err("交往、求婚用的%s没有常规来源" % item_name(token))
		elif not _have_y1.has(token): _note("%s第一年常规来源拿不到（求婚要 14 心，按口径算后期）" % item_name(token))
	# 心愿和剧情互相不卡：心愿只看心级和关系，不要求看过剧情（原件 event_independence）；剧情只看心级、前一段和婚后天数。
	# 好感在没做完的心愿那一心停住，所以 2 心剧情前必须做完 1 心心愿——顺序是 1 心愿 → 2 剧情 → 3 心愿 → 4 剧情，没有回头依赖。
	for id in Village.ids():
		var gates: Array = Social.gates(Village.romance(id))
		var top: int = 20 if Village.romance(id) else 10
		for heart in range(2, top + 1, 2):
			if HeartEvents.event(HeartEvents.id_for(id, heart)).is_empty(): _err("%s：缺 %d 心剧情" % [Village.name_of(id), heart])
			if not (heart - 1) in gates: _err("%s：%d 心剧情前面没有 %d 心心愿" % [Village.name_of(id), heart, heart - 1])
	# 每个人每天都找得到：按日程抽样（春天一周晴天、一周雨天，冬天一周雪天，6:00～23:00 每半小时），
	# 人醒着、在玩家进得去的地方（户外没被关卡挡着，或者屋子开着门）才算。
	var v = Village.new()
	if not v.configure().ok:
		_err("村民日程配置读不进来")
		return
	var worst := {}
	var samples := 0
	for variant in [[1, "spring", "sun"], [8, "spring", "rain"], [85, "winter", "snow"]]:
		for offset in 7:
			var day := int(variant[0]) + offset
			var festival := festival_on(day)
			var weekday := (day - 1) % 7
			var found := {}
			for minute in range(360, 1381, 30):
				var view: Dictionary = v.view({"day": day, "minute": minute, "season": str(variant[1]), "weather": str(variant[2]), "festival": festival})
				if not view.get("ok", false):
					_err("村民位置算不出来：第 %d 天 %d 分" % [day, minute])
					continue
				samples += 1
				for c in view.characters:
					if not c.available or not c.visible: continue
					var area := str(c.area)
					if not _src.gates_of(area).is_empty(): continue
					if not Village.room(area).is_empty() and not Village.door_open(area, minute, weekday, festival != ""): continue
					found[str(c.id)] = int(found.get(str(c.id), 0)) + 1
			for id in Village.ids():
				var n := int(found.get(id, 0))
				if n == 0: _err("%s：%s第 %d 天（%s，%s）整天找不到人" % [Village.name_of(id), SEASON_NAMES[str(variant[1])], (day - 1) % 28 + 1, Village.WEEKDAY_NAMES[weekday], str(variant[2])])
				if not worst.has(id) or n < int(worst[id]): worst[id] = n
	var low := []
	for id in worst:
		if int(worst[id]) <= 6: low.append("%s（最少的一天只有约 %d 小时找得到）" % [Village.name_of(str(id)), int(worst[id]) / 2])
	if not low.is_empty(): _note("一天里找得到的时间少的人：%s" % "、".join(low))
	summary["schedule_samples"] = samples


## 稿件里的句子数组连成一句（JSON 读回的是普通数组）。
func _joined(lines: Variant) -> String:
	var out := ""
	for x in (lines if lines is Array else [lines]): out += str(x)
	return out
