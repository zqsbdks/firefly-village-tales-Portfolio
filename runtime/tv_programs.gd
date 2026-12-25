extends RefCounted
## 家里的电视（用户 2026-11-13 定；取代同日撤掉的村里广播）：
## - 当天第一次看：天气预报，今天和明天（口吻轻松）；明天是 clock.forecast()，按种子和日子算定。
## - 同一天再看：按星期播固定节目，七档各不相同，每周换内容，引导玩家去发现东西（讲到的东西去哪弄说清楚）：
##   周一 料理（一道菜、材料从哪来、菜谱哪儿学）；周二 虫（习性、季节地点时段天气、捉法）；周三 鱼（在哪、什么天气时段）；
##   周四 农事（当季作物、几天熟、种子哪儿买）；周五 山野与矿洞（单周采集物在哪、双周旧矿哪一段出什么矿石）；
##   周六 村里一周（这七天的节日、店铺歇业、村民生日、早市）；周日 斗虫（属性相克、培养窍门、这一系的虫哪儿捉）。
##   和星露谷的电视频道刻意不同：不算命运势，料理节目不送菜谱。
## - 选哪一期：同一季的四周各不一样（第几周 + 第几年轮着挑），一年不重样；候选都从现有的物品、虫鱼、作物、采集、旧矿表里来，不另编数值。
## 文字都在文本表 config/localization/tv.json（键 tv.*），这里只挑东西、填参数。
const Village = preload("villagers.gd")
const Loc = preload("localization.gd")
const Economy = preload("game_economy.gd")
const InsectEco = preload("insect_ecology_catalog.gd")
const FishEco = preload("fishing_ecology_catalog.gd")
const Arena = preload("res://core/battle_arena.gd")
const World = preload("clear_world.gd")

const SEASONS := ["spring", "summer", "autumn", "winter"]
const WEATHERS := ["sun", "rain", "storm", "snow", "hail", "wind", "fog"]
const SHOWS := ["cook", "bug", "fish", "farm", "mount", "week", "battle"]  ## 周一到周日；和声音会话的 Audio.TV_SHOWS 同名
const BATTLE_TIPS := 8  ## tv.battle.tip.0～7

static var _raw: Dictionary = {}


## 天气预报：{title, lines}
static func forecast(today: String, tomorrow: String) -> Dictionary:
	return {"title": Loc.t("tv.weather.title"), "lines": [
		Loc.t("tv.weather.today." + (today if today in WEATHERS else "sun")),
		Loc.t("tv.weather.tomorrow." + (tomorrow if tomorrow in WEATHERS else "sun"))]}


## 超自然虫的传说期（2026-11-13，主管派；条件见 docs/gameplay/超自然虫.md）：修好惊蛰宫后山小祠以后，周二虫节目隔一周讲一段，
## 每段只讲电视这一半（村民传说、爷爷残页讲另外的），已经见过的那种不再讲。虫名 → 文本 tv.legend.<编号>。
const LEGENDS := {"狐火甲": "fox", "河童水虫": "kappa", "雷兽蟋": "thunder", "霜蝶": "frost", "月光天蚕蛾": "moon",
	"灯笼蛾": "lantern", "熔岩甲": "lava", "洞穴萤": "cave", "晶石蝎": "crystal", "金蝉": "golden"}


## 这一天的节目：{show, title, lines, icon（物品编号，画面上的小图；没有为 ""）}
## ctx（会话的 tv_context）：{spirit: 后山小祠修好了, caught: 见过的超自然虫名}；不给就是没修好。
static func program(day: int, ctx: Dictionary = {}) -> Dictionary:
	var show: String = SHOWS[(day - 1) % 7]
	var season: String = SEASONS[((day - 1) / 28) % 4]
	var pick := ((day - 1) % 28) / 7 + 4 * ((day - 1) / 112)  # 这一季第几周 + 第几年
	var out: Dictionary = {"show": show, "title": Loc.t("tv.%s.title" % show), "lines": [], "icon": ""}
	match show:
		"cook": _cook(out, season, pick)
		"bug":
			if not _legend(out, day, ctx): _bug(out, season, pick)
		"fish": _fish(out, season, pick)
		"farm": _farm(out, season, pick)
		"mount": _mount(out, season, pick)
		"week": _week(out, day)
		"battle": _battle(out, season, pick)
	if out.lines.is_empty(): out.lines.append(Loc.t("tv.rerun"))
	return out


# ---------------------------------------------------------------- 各档节目
## 传说期：修好后山小祠以后，单数周（从开春第 1 周算）的周二讲一段还没见过的超自然虫传说；讲得出返回 true。
static func _legend(out: Dictionary, day: int, ctx: Dictionary) -> bool:
	if not ctx.get("spirit", false): return false
	var week := (day - 1) / 7
	if week % 2 == 0: return false
	var left := []
	for name in LEGENDS:
		if not name in ctx.get("caught", []): left.append(name)
	if left.is_empty(): return false
	var name: String = left[(week / 2) % left.size()]
	out.lines.append(Loc.t("tv.legend.intro"))
	out.lines.append(Loc.t("tv.legend." + str(LEGENDS[name])))
	out["legend"] = name
	return true


static func _cook(out: Dictionary, season: String, pick: int) -> void:
	var recipes: Dictionary = preload("game_config.gd").cooking_recipes()
	var crops_now := _crop_names(season)
	var ids: Array = recipes.keys()
	ids.sort()
	var good := []
	for id in ids:
		var cost: Dictionary = recipes[id].get("cost", {}).get("items", {})
		if cost.is_empty() or _name(id) == "": continue
		# 这一季有当季作物做材料的菜优先
		for k in cost:
			if _name(k) in crops_now: good.append(id); break
	if good.is_empty():
		for id in ids:
			if not recipes[id].get("cost", {}).get("items", {}).is_empty() and _name(id) != "": good.append(id)
	if good.is_empty(): return
	var dish: String = good[pick % good.size()]
	var cost: Dictionary = recipes[dish].cost.items
	var parts := []
	for k in cost: parts.append(Loc.t("tv.cook.part", {"item": _name(k), "n": int(cost[k])}))
	out.icon = dish
	out.lines.append(Loc.t("tv.cook.dish", {"dish": _name(dish), "parts": Loc.t("tv.sep").join(parts)}))
	for k in cost:
		var src := _source(k, season)
		if src != "": out.lines.append(Loc.t("tv.cook.source", {"item": _name(k), "where": src}))
	out.lines.append(Loc.t("tv.cook.basic") if recipes[dish].get("basic", false) else Loc.t("tv.cook.recipe", {"dish": _name(dish)}))


static func _bug(out: Dictionary, season: String, pick: int) -> void:
	var cfg: Dictionary = InsectEco.load_default().configuration
	var cands := []
	for id in cfg.get("wild_candidate_ids", []):
		var sp: Dictionary = cfg.species.get(id, {})
		for hab in sp.get("habitat_alternatives", []):
			if season in hab.get("seasons", []) and not _areas(hab.get("source_location_names", [])).is_empty():
				cands.append([id, hab]); break
	if cands.is_empty(): return
	cands.sort_custom(func(a, b): return str(a[0]) < str(b[0]))
	var row: Array = cands[pick % cands.size()]
	var sp: Dictionary = cfg.species[row[0]]
	out.icon = str(sp.get("content_id", "")).trim_prefix("item:")
	out.lines.append(Loc.t("tv.bug.who", {"name": str(sp.name), "places": Loc.t("tv.sep").join(_areas(row[1].source_location_names).slice(0, 3))}))
	out.lines.append(Loc.t("tv.bug.when", {"hours": _hours(sp.get("species_hours", [])), "weather": _weathers(sp.get("species_weather", []))}))
	var methods := []
	for m in sp.get("capture_methods", []): methods.append(Loc.t("tv.method." + str(m)))
	methods = methods.filter(func(x): return not str(x).begins_with("【"))
	if not methods.is_empty(): out.lines.append(Loc.t("tv.bug.how", {"methods": Loc.t("tv.sep").join(methods.slice(0, 3))}))


static func _fish(out: Dictionary, season: String, pick: int) -> void:
	var cfg: Dictionary = FishEco.load_default().configuration
	var cands := []
	var enabled: Array = cfg.get("enabled_species", [])
	for id in (enabled if not enabled.is_empty() else cfg.species.keys()):
		var sp: Dictionary = cfg.species.get(id, {})
		if season in sp.get("ecology", {}).get("seasons_any", []): cands.append(id)
	if cands.is_empty(): return
	cands.sort()
	var sp: Dictionary = cfg.species[cands[pick % cands.size()]]
	var eco: Dictionary = sp.ecology
	var places := []
	for loc in eco.get("locations_any", []): places.append(str(FishEco.LOCATION_NAMES.get(loc, loc)))
	out.icon = str(sp.get("content_id", "")).trim_prefix("item:")
	out.lines.append(Loc.t("tv.fish.who", {"name": str(sp.name), "places": Loc.t("tv.sep").join(places)}))
	var all_weather: bool = eco.get("weather_any", []).size() >= WEATHERS.size()
	out.lines.append(Loc.t("tv.fish.when", {"hours": _minutes(eco.get("minute_windows_any", [])), "weather": Loc.t("tv.any_weather") if all_weather else _weathers(eco.get("weather_any", []))}))
	var style := str(sp.get("engine_style", ""))
	if style != "": out.lines.append(Loc.t("tv.fish.style." + style))


static func _farm(out: Dictionary, season: String, pick: int) -> void:
	var crops: Dictionary = Economy.crops()
	var ids := []
	for id in crops:
		if season in crops[id].get("seasons", []) and _name(str(crops[id].product)) != "": ids.append(id)
	if ids.is_empty(): return
	ids.sort()
	var c: Dictionary = crops[ids[pick % ids.size()]]
	var days := 0
	for d in c.get("stage_days", []): days += int(d)
	out.icon = str(c.product)
	out.lines.append(Loc.t("tv.farm.crop", {"crop": _name(str(c.product)), "days": days}))
	if int(c.get("regrow_days", 0)) > 0: out.lines.append(Loc.t("tv.farm.regrow", {"days": int(c.regrow_days)}))
	else: out.lines.append(Loc.t("tv.farm.once"))
	var seed := _name(str(c.get("seed_item", "")))
	var shop := _shop_selling(seed)
	out.lines.append(Loc.t("tv.farm.seed_shop", {"seed": seed, "shop": shop}) if shop != "" else Loc.t("tv.farm.seed_other", {"seed": seed}))


static func _mount(out: Dictionary, season: String, pick: int) -> void:
	if pick % 2 == 1:
		# 双周：旧矿第几段出什么矿石（升工具要的锭用的那种）
		var k := (pick / 2) % 6 + 1
		var ore := _name(str(preload("game_config.gd").tool_ore(k)))
		out.icon = preload("game_config.gd").tool_ore(k)
		out.lines.append(Loc.t("tv.mount.ore", {"ore": ore, "from": (k - 1) * 10 + 1, "to": k * 10}))
		out.lines.append(Loc.t("tv.mount.ore_tip"))
		return
	# 单周：这一季的采集物在哪几张图
	var spots: Dictionary = preload("game_config.gd").forage()
	var where := {}
	for key in spots:
		if not str(key).ends_with("." + season): continue
		var site := str(key).get_slice(".", 0).trim_prefix("forage_")
		var area := site.substr(0, site.rfind("_")) if site.rfind("_") > 0 else site
		if not World.AREAS.has(area): continue
		var item := str(spots[key].get("item", "")) if spots[key] is Dictionary else str(spots[key])
		if not where.has(item): where[item] = []
		var area_name := str(World.AREAS[area].name)
		if not area_name in where[item]: where[item].append(area_name)
	var items: Array = where.keys().filter(func(i): return _name(str(i)) != "")
	if items.is_empty(): return
	items.sort()
	var item: String = items[(pick / 2) % items.size()]
	out.icon = item
	out.lines.append(Loc.t("tv.mount.forage", {"item": _name(item), "places": Loc.t("tv.sep").join(where[item].slice(0, 3))}))
	out.lines.append(Loc.t("tv.mount.forage_tip"))


static func _week(out: Dictionary, day: int) -> void:
	var shops: Dictionary = Village.config().get("shops", {})
	for d in range(day, day + 7):
		var season: String = SEASONS[((d - 1) / 28) % 4]
		var date := (d - 1) % 28 + 1
		var when := Loc.t("tv.week.day", {"weekday": Loc.t("tv.weekday.%d" % ((d - 1) % 7)), "date": date})
		var fest := Village.festival_on(season, date)
		if fest != "": out.lines.append(Loc.t("tv.week.festival", {"when": when, "name": str(Village.festival(fest).get("name", ""))}))
		for id in Village.ids():
			if int(Village.person(id).get("birthday", 0)) == (d - 1) % 112 + 1:
				out.lines.append(Loc.t("tv.week.birthday", {"when": when, "name": Village.name_of(id)}))
	var closed := []
	for id in shops:
		if id in ["shrine", "saturday_market"]: continue
		for w in shops[id].get("closed_weekdays", []): closed.append(Loc.t("tv.week.closed_item", {"shop": str(shops[id].name), "weekday": Loc.t("tv.weekday.%d" % int(w))}))
	if not closed.is_empty(): out.lines.append(Loc.t("tv.week.closed", {"list": Loc.t("tv.sep").join(closed)}))
	out.lines.append(Loc.t("tv.week.market"))


static func _battle(out: Dictionary, season: String, pick: int) -> void:
	var els: Array = Arena.ELEMENTS
	var me: String = els[pick % els.size()]
	var good := ""
	var bad := ""
	for other in els:
		if Arena.element_multiplier(me, other) > 1.0: good = other
		if Arena.element_multiplier(me, other) < 1.0: bad = other
	out.lines.append(Loc.t("tv.battle.element", {"me": me, "good": good, "bad": bad}))
	out.lines.append(Loc.t("tv.battle.tip.%d" % (pick % BATTLE_TIPS)))
	# 这一系这一季在外面能捉到的一只
	var cfg: Dictionary = InsectEco.load_default().configuration
	var ids: Array = cfg.get("wild_candidate_ids", []).duplicate()
	ids.sort()
	for i in ids.size():
		var sp: Dictionary = cfg.species.get(ids[(i + pick) % ids.size()], {})
		if str(sp.get("element", "")) != me: continue
		for hab in sp.get("habitat_alternatives", []):
			var places := _areas(hab.get("source_location_names", []))
			if season in hab.get("seasons", []) and not places.is_empty():
				out.icon = str(sp.get("content_id", "")).trim_prefix("item:")
				out.lines.append(Loc.t("tv.battle.pick", {"name": str(sp.name), "me": me, "places": Loc.t("tv.sep").join(places.slice(0, 2))}))
				return


# ---------------------------------------------------------------- 小工具
static func _name(id: String) -> String:
	if id == "": return ""
	var it: Dictionary = Economy.item(id)
	if it.has("name"): return str(it.name)
	return str(_raw_items().get(id, {}).get("name", ""))

static func _raw_items() -> Dictionary:
	if _raw.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://config/items_v2.json"))
		_raw = parsed if parsed is Dictionary else {"items": {}, "shops": {}}
	return _raw.get("items", {})

## 哪家店卖这个名字的东西（按物品表的货单对名字）；没有为 ""。
static func _shop_selling(item_name: String) -> String:
	if item_name == "": return ""
	_raw_items()
	for sid in _raw.get("shops", {}):
		for id in _raw.shops[sid].get("offers", {}):
			if str(_raw.items.get(id, {}).get("name", "")) == item_name: return str(_raw.shops[sid].get("name", ""))
	return ""

static func _crop_names(season: String) -> Array:
	var out := []
	var crops: Dictionary = Economy.crops()
	for id in crops:
		if season in crops[id].get("seasons", []): out.append(_name(str(crops[id].product)))
	return out

## 料理材料去哪弄：店里有卖 → 哪家店；当季作物 → 自己种；采集物 → 山野里采；鱼 → 钓；牧场产物 → 牧场；都不是为 ""。
static func _source(id: String, season: String) -> String:
	var n := _name(id)
	var shop := _shop_selling(n)
	if shop != "": return Loc.t("tv.src.shop", {"shop": shop})
	var crops: Dictionary = Economy.crops()
	for c in crops:
		if _name(str(crops[c].product)) == n: return Loc.t("tv.src.farm")
	if n in preload("game_config.gd").forage().values().map(func(i): return _name(str(i.get("item", "")) if i is Dictionary else str(i))): return Loc.t("tv.src.forage")
	var fish: Dictionary = FishEco.load_default().configuration.species
	for f in fish:
		if str(fish[f].get("name", "")) == n: return Loc.t("tv.src.fish")
	for a in preload("game_config.gd").livestock().get("species", {}).values():
		if _name(str(a.get("product", ""))) == n: return Loc.t("tv.src.ranch")
	return ""

static func _areas(ids: Array) -> Array:
	var out := []
	for id in ids:
		if World.AREAS.has(str(id)) and str(id) != "farm": out.append(str(World.AREAS[str(id)].name))
		elif str(id) == "farm": out.append(Loc.t("tv.farm_place"))
	return out

static func _hours(windows: Array) -> String:
	if windows.is_empty(): return Loc.t("tv.all_day")
	var parts := []
	for w in windows:
		var to := int(w[1]) / 60
		parts.append(Loc.t("tv.hours_late" if to > 24 else "tv.hours", {"from": int(w[0]) / 60, "to": to % 24 if to > 24 else to}))
	return Loc.t("tv.sep").join(parts)

static func _minutes(windows: Array) -> String:
	return _hours(windows)

static func _weathers(list: Array) -> String:
	if list.size() >= 5: return Loc.t("tv.any_weather")  # 七种里认五种以上就不一样样念了
	var names := []
	for w in list:
		if str(w) in WEATHERS: names.append(Loc.t("tv.w." + str(w)))
	return Loc.t("tv.sep").join(names) if not names.is_empty() else Loc.t("tv.any_weather")
