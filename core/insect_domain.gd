class_name InsectDomain
extends RefCounted
## Isolated deterministic aggregate. Caller owns inventory/payment transactions.
## 档案 §11 (2026-11-01 用户改定): six attributes; each species rolls every attribute inside its own
## [min, max] range, levels stop at 10 and add the species growth, feeding adds attribute points.
const ATTRS = ["血量", "攻击", "防御", "耐久", "速度", "敏捷"]
const FED_CAP = 30
## 喂虫新规则（数值开发定（用户 2026-11-09 授权））：每只虫一生最多喂 FEED_LIMIT 次，每项最多喂 NOURISH_CAP 点，
## 1 点＝这项属性本种中间值的 2%（成长值是中间值的十分之一，所以＝成长值 × 0.2）。旧的 fed 只给旧地图和旧档用。
const FEED_LIMIT = 30
## 每项喂养加成上限：开发定·暂定（主管 2026-11-10）。7 点＝14%，是 7 种代表虫的最好喂法不再都是防御加血量的最大值，
## 见 reports/feed_cap_20261110/。
const NOURISH_CAP = 7
const NOURISH_RATE = 0.2
## 存档里每项最多记 30 点（加上限以前的旧档照样读得进，超出上限的部分不算属性）。
const NOURISH_SAVE_MAX = 30
## 养蛊瓮（用户 2026-11-02，暂定）：从瓮里活下来的虫带 gu＝1，之后每升一级的成长多 15%（不加别的）。
const GU_MAX = 1
const GU_GROWTH = 1.15
## 版本 4（用户 2026-11-09）：去掉幼虫和蜕变，所有虫都是成虫。
const VERSION = 4
var config: Dictionary
var state: Dictionary = {"version": VERSION, "day": 0, "bugs": {}, "pairs": {}, "serial": 0, "rng": 1}
func _init(settings: Dictionary = {}, seed_value: int = 1):
	config = settings.duplicate(true)
	state.rng = seed_value
func fail(code: String) -> Dictionary:
	return {"ok": false, "error": code}
func valid_bug(b: Dictionary) -> bool:
	if not valid_config(): return false
	for key in ["id", "species", "element", "adult", "level", "affection", "stars", "stats", "fed", "growth", "skills"]:
		if not b.has(key): return false
	if not b.id is String or b.id.is_empty() or not b.species is String or b.species.is_empty() or not b.adult is bool or not b.adult: return false
	for key in ["level", "affection", "stars"]:
		if not (b[key] is int or b[key] is float) or not is_finite(float(b[key])) or float(b[key]) != floor(float(b[key])): return false
	if b.affection < 0 or b.affection > config.get("affection_cap", 100) or b.stars < 1 or b.stars > 5: return false
	if not integer(b.level, 1, MAX_LEVEL): return false
	if b.has("xp") and (not integer(b.xp, 0) or level_for_xp(int(b.xp)) != int(b.level)): return false
	if not b.skills is Array or b.skills.size() > 4: return false
	if not b.element is String or b.element.is_empty() or (b.has("legendary") and not b.legendary is bool): return false
	var seen = {}
	for skill in b.skills:
		if not skill is String or skill.is_empty() or seen.has(skill): return false
		seen[skill] = true
	# A fused insect (融合) keeps both looks and a chosen passive; its skills are the chosen list.
	if b.has("parts") and (not b.parts is Array or b.parts.size() != 2 or not b.parts[0] is String or not b.parts[1] is String or b.parts[0].is_empty() or b.parts[1].is_empty()): return false
	if b.has("passive") and (not b.has("parts") or not b.passive is String or not b.passive in b.parts): return false
	if b.has("parts") != b.has("passive"): return false
	# 融合虫的外观（用户 2026-11-09）：每个部件从两只里随机选一只的。
	if b.has("looks"):
		if not b.has("parts") or not b.looks is Dictionary or b.looks.is_empty(): return false
		for part in b.looks:
			if not part in LOOK_PARTS or not b.looks[part] in b.parts: return false
	if not b.has("fusion_plan") and (b.has("fusion_passive") or b.has("harmony") or b.has("secondary_element")): return false
	if b.has("fusion_plan"):
		var plan = b.fusion_plan
		if not b.has("parts") or not plan is Dictionary or not integer(plan.get("body"),0,1) or not plan.get("parts") is Dictionary or not plan.get("parents") is Array or plan.parents.size()!=2: return false
	if b.has("injuries") and not valid_injuries(b.injuries): return false
	if b.has("regen") and (not b.has("injuries") or not integer(b.regen, 1, REGEN_NIGHTS)): return false
	if b.has("nourish"):
		if not b.nourish is Dictionary: return false
		for attr in b.nourish:
			if not attr in ATTRS or not integer(b.nourish[attr], 0, NOURISH_SAVE_MAX): return false
	if b.has("feeds") and not integer(b.feeds, 0, FEED_LIMIT): return false
	# 标记（用户 2026-11-01）：蛊王、精养等，以后可以再加；异色另记一个开关。
	if b.has("marks"):
		if not b.marks is Array or b.marks.is_empty() or b.marks.size() > 16: return false
		var marked = {}
		for mark in b.marks:
			if not mark is String or mark.is_empty() or marked.has(mark): return false
			marked[mark] = true
	if b.has("shiny") and not (b.shiny is bool and b.shiny): return false
	if b.has("gu") and not integer(b.gu, 1, GU_MAX): return false
	if b.has("length") and not integer(b.length, 1, LENGTH_MAX): return false
	if b.has("generation") and not integer(b.generation, 2, 100000): return false
	if b.has("learn") and not integer(b.learn, 1, MAX_LEVEL): return false
	for field in ["stats", "fed", "growth"]:
		if not b[field] is Dictionary or b[field].size() != ATTRS.size(): return false
		for attr in ATTRS:
			var value = b[field].get(attr, -1)
			if not (value is int or value is float) or not is_finite(float(value)) or value < 0: return false
			if field != "growth" and value != floor(value): return false
			if field == "fed" and value > FED_CAP: return false
			if field == "stats" and value > 100000: return false
	return true
## 体长（用户 2026-11-09）：每只虫出生就定，存 0.1 毫米的整数；喂养、锻炼都不改。
const LENGTH_MAX = 100000
## 体型倍率（用户 2026-11-09）：五档照旧（特小 0.55、小 0.75、中 1、大 1.25、特大 1.5），体长只决定在本档里的位置——
## 同种里最小的按本档下限、最大的按上限、平均的照原倍率；各档范围不重叠。[原倍率, 下限, 上限]。
const SIZE_BANDS = [[0.55, 0.50, 0.60], [0.75, 0.68, 0.82], [1.0, 0.90, 1.10], [1.25, 1.15, 1.35], [1.5, 1.40, 1.60]]
## tier 是这种虫的档（原倍率），place 是体长在本种范围里的位置（0 最小、1 最大）。认不出的档原样返回。
static func size_scale(tier: float, place: float) -> float:
	for band in SIZE_BANDS:
		if is_equal_approx(float(band[0]), tier): return lerpf(float(band[1]), float(band[2]), clampf(place, 0.0, 1.0))
	return tier
## 体长在本种范围 [最小, 最大]（同单位）里的位置；没有体长或范围只有一个值时按平均。
static func length_place(length: Variant, span: Variant) -> float:
	if not (length is int or length is float) or not span is Array or span.size() != 2 or float(span[1]) <= float(span[0]): return 0.5
	return clampf((float(length) - float(span[0])) / (float(span[1]) - float(span[0])), 0.0, 1.0)
## 个体经验曲线（开发定（用户 2026-11-09 授权））：L级累计10×L×(L−1)，等级上限10不变。
const MAX_LEVEL = 10
static func xp_for_level(level: int) -> int:
	return 10 * level * (level - 1)
static func level_for_xp(xp: int) -> int:
	var level = 1
	while level < MAX_LEVEL and xp >= xp_for_level(level + 1): level += 1
	return level
## Adds experience (battles, feeding); an insect without a record starts from its current level's total.
func gain_xp(id: String, amount: int) -> Dictionary:
	if not state.bugs.has(id) or amount < 0: return fail("invalid_xp")
	var b = state.bugs[id]
	var before = int(b.level)
	b["xp"] = mini(xp_for_level(MAX_LEVEL), int(b.get("xp", xp_for_level(before))) + amount)
	b.level = level_for_xp(int(b.xp))
	# 升级学招（用户 2026-11-09）：每升一级攒一次学招机会，玩家二选一（或跳过）时用掉。
	if int(b.level) > before: b["learn"] = mini(MAX_LEVEL, int(b.get("learn", 0)) + int(b.level) - before)
	return {"ok": true, "level": int(b.level), "gained_levels": int(b.level) - before}
## 用一次学招机会：skill 是宿主给的两个选项之一（空字符串＝这次不学）；招式格满了要说忘掉哪一招（用户 2026-11-09：由玩家选）。
const SKILL_SLOTS = 4
func learn_skill(id: String, skill: String, forget: String, options: Array) -> Dictionary:
	if not state.bugs.has(id): return fail("unknown_insect")
	var b = state.bugs[id]
	if int(b.get("learn", 0)) < 1: return fail("no_skill_to_learn")
	var skills: Array = b.skills.duplicate()
	if skill != "":
		if not skill in options or skill in skills: return fail("invalid_skill_choice")
		if skills.size() >= SKILL_SLOTS:
			if not forget in skills: return fail("skill_slots_full")
			skills[skills.find(forget)] = skill
		else: skills.append(skill)
	b.skills = skills
	b.learn = int(b.learn) - 1
	if b.learn <= 0: b.erase("learn")
	return {"ok": true, "skills": skills.duplicate()}
## 宿主把虫当前会的招写成明确的招表（学招以后都按这张表）。
func set_skills(id: String, skills: Array) -> Dictionary:
	if not state.bugs.has(id) or skills.size() > SKILL_SLOTS: return fail("invalid_skills")
	var seen = {}
	for skill in skills:
		if not skill is String or skill.is_empty() or seen.has(skill): return fail("invalid_skills")
		seen[skill] = true
	state.bugs[id].skills = skills.duplicate()
	return {"ok": true}
func register(b: Dictionary) -> Dictionary:
	if not valid_bug(b) or state.bugs.has(b.id): return fail("invalid_or_duplicate_bug")
	var copy = b.duplicate(true)
	copy.last_feed = -1
	copy.reared = 0
	state.bugs[b.id] = copy
	return {"ok": true, "id": b.id}
func snapshot() -> Dictionary:
	return state.duplicate(true)
static func integer(value: Variant, minimum: int, maximum: int = 2147483647) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == floor(value) and value >= minimum and value <= maximum
## Species ranges are {attr: [min, max]}; growth is per level.
static func valid_species(data: Variant) -> bool:
	if not data is Dictionary: return false
	if data.has("element") and (not data.element is String or data.element.is_empty()): return false
	if data.has("stars") and not integer(data.stars, 1, 5): return false
	if data.has("length") and (not data.length is Array or data.length.size() != 2 or not integer(data.length[0], 1, LENGTH_MAX) or not integer(data.length[1], int(data.length[0]), LENGTH_MAX)): return false
	for field in ["range", "growth"]:
		if not data.has(field): continue
		if not data[field] is Dictionary: return false
		for attr in ATTRS:
			var value = data[field].get(attr)
			if field == "range":
				if not value is Array or value.size() != 2 or not integer(value[0], 0, 100000) or not integer(value[1], int(value[0]), 100000): return false
			elif not (value is int or value is float) or not is_finite(float(value)) or value < 0: return false
	return true
## 配置只在建对象时定（_init 深拷贝），校验一次就记下结果（2026-11-10：原来每校验一只虫都把 98 种虫的配置重查一遍，
## 后期存档 158 只虫，每条命令光这一步就要 160 毫秒）。
var _config_checked := false
var _config_ok := false
func valid_config() -> bool:
	if not _config_checked:
		_config_ok = _check_config()
		_config_checked = true
	return _config_ok
func _check_config() -> bool:
	if not integer(config.get("affection_cap", 100), 1, 100000): return false
	if config.has("species_data") and not config.species_data is Dictionary: return false
	for species in config.get("species_data", {}):
		if not species is String or species.is_empty() or not valid_species(config.species_data[species]): return false
	return true
func load_snapshot(data: Dictionary) -> Dictionary:
	if not valid_config(): return fail("invalid_config")
	if not integer(data.get("version"), VERSION, VERSION) or not data.get("bugs") is Dictionary or not data.get("pairs") is Dictionary: return fail("invalid_save")
	for key in ["day", "serial", "rng"]:
		if not integer(data.get(key), 0, 4294967295): return fail("invalid_save")
	var candidate = data.duplicate(true)
	for key in ["version", "day", "serial", "rng"]: candidate[key] = int(candidate[key])
	for id in candidate.bugs:
		var b = candidate.bugs[id]
		if not b is Dictionary or not valid_bug(b) or b.id != id: return fail("invalid_save")
		if not integer(b.get("last_feed"), -1, candidate.day) or not integer(b.get("reared"), 0, candidate.day): return fail("invalid_save")
		b.last_feed = int(b.last_feed)
		b.reared = int(b.reared)
	var occupied = {}
	for box in candidate.pairs:
		var pair = candidate.pairs[box]
		if not box is String or box.is_empty() or not pair is Dictionary: return fail("invalid_save")
		if not pair.get("a") is String or not pair.get("b") is String or not candidate.bugs.has(pair.a) or not candidate.bugs.has(pair.b) or pair.a == pair.b: return fail("invalid_save")
		if occupied.has(pair.a) or occupied.has(pair.b): return fail("duplicate_box_ownership")
		occupied[pair.a] = true
		occupied[pair.b] = true
		if pair.get("mode") != "breed" or not integer(pair.get("start"), 0, candidate.day) or not pair.get("done") is bool: return fail("invalid_save")
		pair.start = int(pair.start)
		var x = candidate.bugs[pair.a]
		var y = candidate.bugs[pair.b]
		# Completed pairs are history: later growth must not make a valid completed history impossible to load.
		if not pair.done and not breedable(x, y): return fail("invalid_parent_pair")
		if pair.done and candidate.day - pair.start < 2: return fail("premature_completion")
	if candidate.has("bag"):
		if not valid_bag(candidate.bag, candidate.bugs): return fail("invalid_bag")
		candidate.bag.slots = int(candidate.bag.slots)
	state = candidate
	return {"ok": true}
## Feeding (once a day): affection plus the food's attribute points (capped per attribute) and experience.
func feed(id: String, affection: float, gains: Dictionary, xp: int = 0) -> Dictionary:
	if not valid_config(): return fail("invalid_config")
	if not state.bugs.has(id) or not is_finite(affection) or affection < 0 or xp < 0: return fail("invalid_feed")
	for attr in gains:
		if not attr in ATTRS or not (gains[attr] is int or gains[attr] is float) or not is_finite(float(gains[attr])) or gains[attr] < 0: return fail("invalid_feed")
	var b = state.bugs[id]
	if b.last_feed == state.day: return fail("already_fed")
	# Clamp before converting to int: a finite but enormous gain must not
	# overflow the integer conversion and turn affection negative.
	var capped_gain = minf(affection, float(config.get("affection_cap", 100)))
	b.affection = int(minf(float(config.get("affection_cap", 100)), b.affection + capped_gain))
	for attr in gains: b.fed[attr] = int(minf(FED_CAP, b.fed[attr] + int(gains[attr])))
	b.last_feed = state.day
	if xp > 0: return gain_xp(id, xp)
	return {"ok": true, "level": int(b.level), "gained_levels": 0}
## 新规则喂食：每天一次；次数没用完时按点数加属性（每项封顶），用完后只加好感；六项都喂满时得「精养」标记。不给经验。
func nourish(id: String, affection: float, points: Dictionary) -> Dictionary:
	if not valid_config(): return fail("invalid_config")
	if not state.bugs.has(id) or not is_finite(affection) or affection < 0: return fail("invalid_feed")
	for attr in points:
		if not attr in ATTRS or not integer(points[attr], 0, 100): return fail("invalid_feed")
	var b = state.bugs[id]
	if b.last_feed == state.day: return fail("already_fed")
	var cap = float(config.get("affection_cap", 100))
	b.affection = int(minf(cap, b.affection + minf(affection, cap)))
	b.last_feed = state.day
	var gained = {}
	var used = int(b.get("feeds", 0))
	if used < FEED_LIMIT:
		var fed: Dictionary = b.get("nourish", {}).duplicate()
		for attr in points:
			var before = int(fed.get(attr, 0)); var after = maxi(before, mini(NOURISH_CAP, before + int(points[attr])))
			if after > before: gained[attr] = after - before
			if after > 0: fed[attr] = after
		b["nourish"] = fed
		b["feeds"] = used + 1
	var full = ATTRS.all(func(attr): return int(b.get("nourish", {}).get(attr, 0)) >= NOURISH_CAP)
	var marked = full and add_mark(id, "well_fed").ok
	return {"ok": true, "gained": gained, "feeds": int(b.get("feeds", 0)), "well_fed": marked}
func add_mark(id: String, mark: String) -> Dictionary:
	if not state.bugs.has(id) or mark.is_empty(): return fail("invalid_mark")
	var marks: Array = state.bugs[id].get("marks", []).duplicate()
	if mark in marks: return fail("already_marked")
	marks.append(mark)
	state.bugs[id]["marks"] = marks
	return {"ok": true}
## 养蛊瓮开瓮时把活下来的那只放回虫箱（原样，带着它的饲养记录）。
func put_back(b: Dictionary) -> Dictionary:
	if not valid_bug(b) or state.bugs.has(str(b.get("id", ""))): return fail("invalid_or_duplicate_bug")
	if not integer(b.get("last_feed"), -1, state.day) or not integer(b.get("reared"), 0, state.day): return fail("invalid_bug")
	var copy = b.duplicate(true)
	copy.last_feed = int(copy.last_feed); copy.reared = int(copy.reared)
	state.bugs[copy.id] = copy
	return {"ok": true}
func set_shiny(id: String) -> Dictionary:
	if not state.bugs.has(id): return fail("unknown_insect")
	state.bugs[id]["shiny"] = true
	return {"ok": true}
func advance_day(day: int) -> Dictionary:
	if not valid_config(): return fail("invalid_config")
	if day != state.day + 1: return fail("nonsequential_day")
	state.day = day
	for b in state.bugs.values():
		b.reared += 1
		if b.has("injuries"):
			_regrow(b)
			# 再生液：接下来几晚多长回一处。
			if b.has("regen"):
				if b.has("injuries"): _regrow(b)
				b.regen -= 1
				if b.regen <= 0 or not b.has("injuries"): b.erase("regen")
	return {"ok": true}

## 伤势（用户 2026-11-01）：斗虫里断掉的足（"L0"、"R2"）、翅与颚（"L"/"R"），存在虫子身上；
## 每晚长回一处（先颚、再翅、后足）；用了再生液的虫接下来 REGEN_NIGHTS 晚每晚长回两处。全好了就去掉这些字段。
const REGEN_NIGHTS = 3
static func valid_injuries(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 3: return false
	var count := 0
	for key in ["legs", "wings", "jaws"]:
		var list = value.get(key)
		if not list is Array or list.size() > 12: return false
		var seen := {}
		for item in list:
			if not item is String or seen.has(item): return false
			seen[item] = true
			if key == "legs":
				if item.length() != 2 or not item[0] in ["L", "R"] or not item[1].is_valid_int(): return false
			elif not item in ["L", "R"]: return false
		count += list.size()
	return count > 0
func set_injuries(id: String, hurt: Dictionary) -> Dictionary:
	if not state.bugs.has(id): return fail("unknown_insect")
	var clean := {"legs": hurt.get("legs", []).duplicate(), "wings": hurt.get("wings", []).duplicate(), "jaws": hurt.get("jaws", []).duplicate()}
	if clean.legs.is_empty() and clean.wings.is_empty() and clean.jaws.is_empty():
		state.bugs[id].erase("injuries")
		return {"ok": true}
	if not valid_injuries(clean): return fail("invalid_injuries")
	state.bugs[id]["injuries"] = clean
	return {"ok": true}
## 再生液（用户 2026-11-01 改为加快恢复）：不立刻治好，接下来几晚每晚多长回一处；再用只重新计 3 晚，不叠加。
func regen(id: String) -> Dictionary:
	if not state.bugs.has(id) or not state.bugs[id].has("injuries"): return fail("not_injured")
	state.bugs[id]["regen"] = REGEN_NIGHTS
	return {"ok": true}
static func _regrow(b: Dictionary) -> void:
	var hurt: Dictionary = b.injuries
	for key in ["jaws", "wings", "legs"]:
		if not hurt[key].is_empty():
			hurt[key].pop_back()
			break
	if hurt.legs.is_empty() and hurt.wings.is_empty() and hurt.jaws.is_empty():
		b.erase("injuries"); b.erase("regen")
## An attribute keeps its place inside the range when the species changes (旧档幼虫换成成虫时用).
static func rescale(stats: Dictionary, from_range: Dictionary, to_range: Dictionary) -> Dictionary:
	var out = {}
	for attr in ATTRS:
		var a = from_range[attr]; var t = to_range[attr]
		var place = 0.5 if int(a[1]) == int(a[0]) else clampf((float(stats[attr]) - a[0]) / float(a[1] - a[0]), 0.0, 1.0)
		out[attr] = int(round(t[0] + place * (t[1] - t[0])))
	return out
## Rolled value + growth × (level − 1) + feeding points.
## 强度阶梯（用户 2026-11-13 定，“先这么定，做完实际玩再调”，数值暂定）：天生底子（出生属性和每级成长）按类别乘一个倍率——
## 融合虫 ×1.15（两种每项取高后再乘）、远古虫是同星级普通虫的 1.3 倍、超自然虫约 5 星普通虫的 1.8 倍；喂养、滋补加的不乘。
## 存档里的属性不动（读档按出生记录重算核对），倍率只在这里算；按物种的倍率由 runtime/game_insect_life.gd 算好填进 POWER。
const FUSION_POWER := 1.15
static var POWER := {}


static func power_of(b: Dictionary) -> float:
	if b.has("parts"): return FUSION_POWER
	return float(POWER.get(str(b.get("species", "")), 1.0))


static func stats_of(b: Dictionary) -> Dictionary:
	var result = {}
	var gu = int(b.get("gu", 0))
	var rise = GU_GROWTH if gu > 0 else 1.0
	var power = power_of(b)
	for attr in ATTRS: result[attr] = (float(b.stats[attr]) + float(b.growth[attr]) * (int(b.level) - 1) * rise) * power + float(b.fed[attr]) + float(mini(NOURISH_CAP, int(b.get("nourish", {}).get(attr, 0)))) * NOURISH_RATE * float(b.growth[attr]) 
	return result
func stats(id: String) -> Dictionary:
	if not valid_config(): return fail("invalid_config")
	if not state.bugs.has(id): return fail("unknown_bug")
	var values = stats_of(state.bugs[id])
	for attr in ATTRS:
		if not is_finite(float(values[attr])) or values[attr] > 1e9: return fail("stat_overflow")
	return {"ok": true, "values": values}
func breedable(x: Dictionary, y: Dictionary) -> bool:
	return x.adult and y.adult and x.species == y.species and not x.has("parts") and not y.has("parts") and min(x.affection, y.affection) >= 30
func start_pair(box: String, a: String, b: String, mode: String = "breed") -> Dictionary:
	if not valid_config(): return fail("invalid_config")
	if mode != "breed": return fail("invalid_mode")
	if box.is_empty() or state.pairs.has(box): return fail("replacement_pending_confirmation")
	if a == b or not state.bugs.has(a) or not state.bugs.has(b): return fail("invalid_pair")
	for p in state.pairs.values():
		if a in [p.a, p.b] or b in [p.a, p.b]: return fail("already_owned_by_box")
	if not breedable(state.bugs[a], state.bugs[b]): return fail("breeding_requirements")
	state.pairs[box] = {"a": a, "b": b, "mode": "breed", "start": state.day, "done": false}
	return {"ok": true}
## `bonus` (育种家, provisional) adds points to each attribute, never past the species maximum.
func resolve_pair(box: String, breed_days: int = 3, bonus: int = 0) -> Dictionary:
	if not valid_config(): return fail("invalid_config")
	if not state.pairs.has(box): return fail("unknown_box")
	var p = state.pairs[box]
	if p.done: return fail("already_resolved")
	if state.day - p.start < breed_days: return fail("not_ready")
	return birth(p, breed_days, bonus)

## Removes an insect that leaves the player (a lost wager, an offering, a fusion). Not while it is in a box.
func remove_bug(id: String) -> Dictionary:
	if not state.bugs.has(id): return fail("unknown_bug")
	for p in state.pairs.values():
		if id in [p.a, p.b]: return fail("already_owned_by_box")
	state.bugs.erase(id)
	if state.has("bag"): state.bag.ids.erase(id)
	return {"ok": true}

## 斗虫虫包（用户 2026-11-01）：和普通背包分开，只放斗虫用的虫，格数由买到的虫包决定。
## 没有虫包时（还没抓到虫、旧档）不限制谁上场。
const BAG_MAX = 12
static func valid_bag(value: Variant, bugs: Dictionary) -> bool:
	if not value is Dictionary or value.size() != 2 or not integer(value.get("slots"), 1, BAG_MAX) or not value.get("ids") is Array: return false
	if value.ids.size() > int(value.slots): return false
	var seen := {}
	for id in value.ids:
		if not id is String or seen.has(id) or not bugs.has(id): return false
		seen[id] = true
	return true
## 换成更大的虫包，已放的虫留着。
func bag_resize(slots: int) -> Dictionary:
	if not integer(slots, 1, BAG_MAX): return fail("invalid_bag")
	var bag: Dictionary = state.get("bag", {"slots": 0, "ids": []})
	if slots <= int(bag.slots): return fail("bag_not_larger")
	state["bag"] = {"slots": slots, "ids": bag.ids.duplicate()}
	return {"ok": true, "slots": slots}
func bag_put(id: String) -> Dictionary:
	if not state.has("bag"): return fail("no_insect_bag")
	if not state.bugs.has(id): return fail("unknown_insect")
	if id in state.bag.ids: return fail("already_in_bag")
	if state.bag.ids.size() >= int(state.bag.slots): return fail("insect_bag_full")
	state.bag.ids.append(id)
	return {"ok": true}
func bag_take(id: String) -> Dictionary:
	if not state.has("bag") or not id in state.bag.ids: return fail("not_in_bag")
	state.bag.ids.erase(id)
	return {"ok": true}
## Frees a box whose pair already finished, so it can be used again.
func clear_pair(box: String) -> Dictionary:
	if not state.pairs.has(box) or not state.pairs[box].done: return fail("pair_not_finished")
	state.pairs.erase(box)
	return {"ok": true}

## 繁殖（用户 2026-11-09，比例暂定）：每项七成随父母里高的一方、三成随低的一方；另有一成小幅变异，
## 上下最多本种这项范围宽度的一成（至少 1 点），不出本种上下限。血统记代数，第 5 代起算「名门」（只是名号）。
const BREED_HIGH = 0.7
const BREED_MUTATION = 0.1
const PEDIGREE_GENERATION = 5
## 异色遗传（用户 2026-11-09）：父母一只异色 10%，两只都是 25%，都不是按平常的概率（由宿主给，现在 0.5%）。
static func breed_shiny_chance(x: Dictionary, y: Dictionary, usual: float) -> float:
	var shiny = int(x.get("shiny", false)) + int(y.get("shiny", false))
	return [usual, 0.10, 0.25][shiny]
static func generation_of(b: Dictionary) -> int:
	return int(b.get("generation", 1))
## 繁殖、融合用的随机数：按存档种子、出生序号和用途定，读档重放结果一样。
func _rng(salt: String) -> RandomNumberGenerator:
	var rng = RandomNumberGenerator.new()
	rng.seed = ("%d|%d|%s" % [int(state.rng), int(state.serial), salt]).sha256_text().substr(0, 15).hex_to_int()
	return rng
## 档案 §11 繁殖（用户 2026-11-09 改：遗传带运气，见 BREED_HIGH）。
func birth(pair: Dictionary, breed_days: int = 3, bonus: int = 0) -> Dictionary:
	if not valid_config(): return fail("invalid_config")
	# Public GDScript methods cannot be truly private: validate identity and lifecycle.
	var registered = false
	for owned in state.pairs.values():
		if is_same(owned, pair): registered = true
	if not registered or pair.get("mode") != "breed": return fail("unowned_pair")
	if pair.get("done", true): return fail("already_resolved")
	if breed_days < 1 or not integer(pair.get("start"), 0, state.day) or state.day - pair.start < breed_days: return fail("not_ready")
	if not state.bugs.has(pair.get("a")) or not state.bugs.has(pair.get("b")) or pair.a == pair.b: return fail("invalid_parent_pair")
	var x = state.bugs[pair.a]
	var y = state.bugs[pair.b]
	if not breedable(x, y): return fail("breeding_requirements")
	var template = config.get("species_data", {}).get(x.species, {})
	if not template.has("range"): return fail("birth_species_pending_confirmation")
	var id = "born_%d" % (state.serial + 1)
	if state.bugs.has(id): return fail("stable_id_collision")
	var genes = _rng("genes"); var best = {}
	for attr in ATTRS:
		var low = int(template.range[attr][0]); var high = int(template.range[attr][1])
		var value = maxi(int(x.stats[attr]), int(y.stats[attr])) if genes.randf() < BREED_HIGH else mini(int(x.stats[attr]), int(y.stats[attr]))
		if genes.randf() < BREED_MUTATION:
			var step = genes.randi_range(1, maxi(1, int(round((high - low) * 0.1))))
			value += step if genes.randf() < 0.5 else -step
		best[attr] = clampi(value + bonus, low, high)
	var child = {"id": id, "species": x.species, "element": x.element, "adult": true, "level": 1, "affection": 0, "stars": int(x.stars), "stats": best, "fed": {}, "growth": x.growth.duplicate(true), "skills": [], "last_feed": -1, "reared": 0, "generation": maxi(generation_of(x), generation_of(y)) + 1}
	for attr in ATTRS: child.fed[attr] = 0
	# 体长（用户 2026-11-09）：在父母平均值附近上下浮动本种范围的一成（暂定），不出范围；父母都大，小虫也偏大。
	var span = template.get("length", [])
	if x.has("length") and y.has("length") and span is Array and span.size() == 2:
		var spread = (float(span[1]) - float(span[0])) * 0.1
		child["length"] = clampi(int(round((float(x.length) + float(y.length)) / 2.0 + _rng("length").randf_range(-spread, spread))), int(span[0]), int(span[1]))
	# 用户 2026-11-09：繁殖直接生出成虫，没有幼虫。
	if not valid_bug(child): return fail("invalid_child")
	state.bugs[id] = child
	state.serial += 1
	pair.done = true
	return {"ok": true, "id": id}

## 档案 融合 (用户 2026-11-01): any two insects become one new level-1 insect. It keeps the higher of each
## attribute and growth, the chosen (≤4) active skills and one of the two passives; looks come from both.
## 用户 2026-11-09：a 是玩家选的主体，种类、系、体型、体长跟主体走；外观每个部件从两只里随机（looks 由宿主按体型规则给）；
## 融合虫只能融合一次，不能再融合，也不能繁殖。
const LOOK_PARTS = ["body", "head", "jaws", "wings", "legs"]
func fuse(a: String, b: String, skills: Array, passive_from: String, id: String, looks: Dictionary = {}, plan: Dictionary = {}, elements: Array = [], fallback: String = "", harmony: Dictionary = {}) -> Dictionary:
	if not valid_config(): return fail("invalid_config")
	if a == b or not state.bugs.has(a) or not state.bugs.has(b): return fail("invalid_pair")
	if state.bugs.has(id): return fail("stable_id_collision")
	for p in state.pairs.values():
		if a in [p.a, p.b] or b in [p.a, p.b]: return fail("already_owned_by_box")
	var x = state.bugs[a]; var y = state.bugs[b]
	if x.has("parts") or y.has("parts"): return fail("fused_cannot_fuse")
	if not passive_from in [a, b]: return fail("invalid_passive")
	var child = {"id": id, "species": x.species, "element": x.element, "adult": true, "level": 1, "affection": 0, "stars": maxi(int(x.stars), int(y.stars)), "stats": {}, "fed": {}, "growth": {}, "skills": skills.duplicate(), "parts": [_look(x), _look(y)], "passive": _look(state.bugs[passive_from]), "last_feed": -1, "reared": 0}
	for attr in ATTRS:
		child.stats[attr] = maxi(int(x.stats[attr]), int(y.stats[attr]))
		child.growth[attr] = maxf(float(x.growth[attr]), float(y.growth[attr]))
		child.fed[attr] = 0
	if x.has("length"): child["length"] = int(x.length)
	if not plan.is_empty():
		child.fusion_plan = plan.duplicate(true)
		child.harmony = harmony.duplicate(true)
		child.species = child.parts[int(plan.body)]
		child.length = maxi(1,roundi(float(plan.length_mm)*10))
		child.element = elements[0]
		if elements.size() == 2: child.secondary_element = elements[1]
		if fallback != "": child.fusion_passive = fallback
	if not looks.is_empty(): child["looks"] = looks.duplicate()
	if not valid_bug(child): return fail("invalid_fusion")
	state.bugs.erase(a); state.bugs.erase(b)
	state.bugs[id] = child
	# 虫包里的那只（或两只）融合后，新虫接替它的位置。
	if state.has("bag") and (a in state.bag.ids or b in state.bag.ids):
		var at: int = state.bag.ids.find(a) if a in state.bag.ids else state.bag.ids.find(b)
		state.bag.ids.erase(a); state.bag.ids.erase(b)
		state.bag.ids.insert(mini(at, state.bag.ids.size()), id)
	return {"ok": true, "id": id}
## The species an insect's looks (and passive) come from; a fused insect passes on its first part.
static func _look(b: Dictionary) -> String:
	return str(b.parts[0]) if b.has("parts") else str(b.species)
