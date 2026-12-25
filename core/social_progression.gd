extends RefCounted
## Pure progression domain; resource ownership and atomic host commit are external.
## 好感：每 100 点一心。一般村民最多 10 心；可结婚对象 10 心（完成 9 心心愿）送确认物品开始交往，交往中最多 14 心，
## 14 心（完成 13 心心愿）求婚，3 天后结婚，婚后最多 20 心（NPC V4.1 规则，2026-11-02 取代旧的 15 星求婚）。
## 奇数心是心愿（没完成就停在这一心，多出的好感存着，完成后补上——用户 2026-11-02 已定），偶数心是剧情；
## 11、13 心心愿须交往中，15、17、19 心心愿须已婚；16、18、20 心剧情要婚后满 POST_DAYS 天。
## 送礼（开发定，用户 2026-11-09 授权）：每人每天最多 1 次；普通赠礼每周最多 2 次（V4.1）；生日那天另外能送 1 次，不占每周次数，
## 好感 ×3（档案 §16）。五档喜好 love/like/neutral/dislike/hate：最爱 +80、喜欢 +45、一般 +20、讨厌 -20（档案 §16），最讨厌 -40。
## 每人的档位在配置 npcs.<id>.preferences（物品 → 档），没列的看配置 universal（全村通用），再没有就是一般。
## 版本 1 的旧档：心愿在 2/4/6/8/10 星，读档时迁到新星数；版本 1、2 的按天赠礼记录读档时换成按周计数；
## 版本 3 没有“哪天送过礼”（gift_day），读档补 0。
## 名册换人：存档里有、配置里没有的角色，只有列在配置 retired 里的才接受，原样归档到 retired，不并入任何新角色；
## 配置里有、存档里没有的角色（新加入的 NPC）读档时从 0 建档。
const VERSION := 4
const MAX_POINTS := 2000
const DATING_CAP := 1400
const PROPOSAL_HEART := 14
const GIFTS_PER_WEEK := 2
const POST_DAYS := [7, 28, 56]
const GIFT_VALUES := {"love": 80, "like": 45, "neutral": 20, "dislike": -20, "hate": -40}
const BIRTHDAY_MULTIPLIER := 3.0
var _cfg: Dictionary = {}
var _s: Dictionary = {}

static func integer(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floor(float(v)) and v >= lo and v <= hi

static func error(code: String) -> Dictionary:
	return {"ok": false, "error": code}

static func valid_config(c: Variant) -> bool:
	if not c is Dictionary or c.get("overflow_policy") not in ["bank", "discard"] or c.get("rounding") not in ["floor", "round"]: return false
	if c.get("loss_policy") not in ["bank_first", "points_first"]: return false
	for item_key in ["dating_item", "proposal_item"]:
		if not c.get(item_key) is String or c[item_key].is_empty(): return false
	if not c.get("npcs") is Dictionary or c.npcs.is_empty() or not c.get("quality") is Dictionary: return false
	if c.has("retired") and (not c.retired is Array or c.retired.any(func(x): return not x is String or c.npcs.has(x))): return false
	if c.has("universal") and not _valid_preferences(c.universal): return false
	if not c.quality.has("normal"): return false
	for q in c.quality:
		if not q is String or not (c.quality[q] is int or c.quality[q] is float) or not is_finite(float(c.quality[q])) or c.quality[q] <= 0 or c.quality[q] > 5: return false
	for id in c.npcs:
		var n: Variant = c.npcs[id]
		if not id is String or id.is_empty() or not n is Dictionary or not n.get("romance") is bool or not integer(n.get("birthday"), 1, 112): return false
		# Missing flag preserves existing configured birthdays. Unknown birthdays
		# explicitly disable the multiplier without inventing a canonical date.
		if n.has("birthday_enabled") and not n.birthday_enabled is bool: return false
		if not _valid_preferences(n.get("preferences")) or not n.get("wishes") is Dictionary: return false
		for star in gates(n.romance):
			var req: Variant = n.wishes.get(str(star))
			if not req is Dictionary or req.is_empty(): return false
			for key in req:
				if not key is String or key.is_empty() or not integer(req[key], 1, 1000000): return false
	return true

static func _valid_preferences(prefs: Variant) -> bool:
	if not prefs is Dictionary: return false
	for item in prefs:
		if not item is String or item.is_empty() or not GIFT_VALUES.has(prefs[item]): return false
	return true

static func gates(romance: bool) -> Array:
	return [1,3,5,7,9,11,13,15,17,19] if romance else [1,3,5,7,9]

func configure(config: Dictionary, day: int = 1) -> Dictionary:
	if not _s.is_empty(): return error("already_configured")
	if not valid_config(config) or day < 1 or day > 1000000: return error("invalid_config")
	_cfg = config.duplicate(true)
	_s = {"version": VERSION, "day": day, "npcs": {}, "retired": {}}
	for id in _cfg.npcs: _s.npcs[id] = _fresh()
	return {"ok": true}

static func _fresh() -> Dictionary:
	return {"points": 0, "bank": 0, "relationship": "single", "talk_day": 0, "gift_week": 0, "gift_count": 0, "gift_day": 0, "proposal_day": 0, "wedding_day": 0, "wishes": [], "stories": []}

static func week_of(day: int) -> int:
	return (day - 1) / 7 + 1

func known(id: String) -> bool:
	return not _s.is_empty() and _s.npcs.has(id)

func _cap(id: String, n: Dictionary) -> int:
	var cap := 1000
	if _cfg.npcs[id].romance: cap = 2000 if n.relationship == "married" else (DATING_CAP if n.relationship in ["dating", "engaged"] else 1000)
	for star in gates(_cfg.npcs[id].romance):
		if star * 100 > cap: break
		if not star in n.wishes: return star * 100
	return cap

func _gain(id: String, amount: int) -> void:
	var n: Dictionary = _s.npcs[id]
	if amount < 0:
		var remaining: int = -amount
		if _cfg.loss_policy == "bank_first":
			var bank_loss: int = mini(n.bank, remaining)
			n.bank -= bank_loss
			n.points = maxi(0, int(n.points) - (remaining - bank_loss))
		else:
			var point_loss: int = mini(n.points, remaining)
			n.points -= point_loss
			n.bank = maxi(0, int(n.bank) - (remaining - point_loss))
		return
	var desired: int = n.points + n.bank + amount
	var cap: int = _cap(id, n)
	n.points = mini(cap, desired)
	n.bank = mini(MAX_POINTS - int(n.points), maxi(0, desired - cap)) if _cfg.overflow_policy == "bank" else 0

## Festival goodwill (档案 §18): every villager gains the same amount, capped like any other gain.
## One villager's friendship from a host event (e.g. a finished request); never negative.
func gain(id: String, amount: int) -> Dictionary:
	if not known(id) or amount < 0: return error("invalid_amount")
	var before: int = int(_s.npcs[id].points) + int(_s.npcs[id].bank)
	_gain(id, amount)
	return {"ok": true, "gain": int(_s.npcs[id].points) + int(_s.npcs[id].bank) - before}
func gain_all(amount: int) -> Dictionary:
	if amount < 0: return error("invalid_amount")
	var gains := {}
	for id in _s.npcs:
		var before: int = int(_s.npcs[id].points) + int(_s.npcs[id].bank)
		_gain(id, amount)
		gains[id] = int(_s.npcs[id].points) + int(_s.npcs[id].bank) - before
	return {"ok": true, "gains": gains}

func status(id: String) -> Dictionary:
	if not known(id): return error("unknown_npc")
	var n: Dictionary = _s.npcs[id]
	return {"ok": true, "npc": n.duplicate(true), "stars": int(n.points / 100), "cap": _cap(id, n), "day": _s.day}

func _story(id: String) -> String:
	var n: Dictionary = _s.npcs[id]
	var star := next_story(n, int(_s.day))
	if star == 0: return ""
	return str(see_story(id, star).event_id)

## auto_story 为 false 时说话不顺带记剧情（正式游戏 2026-11-07 起剧情要走到剧情那张图演完才记，见 see_story）。
func talk(id: String, auto_story: bool = true) -> Dictionary:
	if not known(id): return error("unknown_npc")
	var n: Dictionary = _s.npcs[id]
	var gained := 0
	if n.talk_day != _s.day:
		_gain(id, 20)
		n.talk_day = _s.day
		gained = 20
	return {"ok": true, "gain": gained, "story_event": _story(id) if auto_story else ""}

## 从低到高挑未看的心级。只有宿主明确指出跨人前置未齐的段落可以暂缓。
static func next_story(n: Dictionary, day: int, waiting: Callable = Callable()) -> int:
	# 读 JSON 的调用方拿到浮点心级；Array.has 会区分 2 和 2.0。
	var seen: Array = n.get("stories", []).map(func(star): return int(star))
	for star in range(2, mini(20, int(n.get("points", 0)) / 100) + 1, 2):
		if star in seen: continue
		if star > 15 and (str(n.get("relationship", "")) != "married" or day - int(n.get("wedding_day", 0)) < POST_DAYS[(star - 16) / 2]): return 0
		if waiting.is_valid() and waiting.call(star): continue
		return star
	return 0

## 好感剧情演完（2026-11-07）：只认下一段。
func see_story(id: String, star: int, waiting: Callable = Callable()) -> Dictionary:
	if not known(id): return error("unknown_npc")
	var n: Dictionary = _s.npcs[id]
	if star < 2 or star != next_story(n, int(_s.day), waiting): return error("story_locked")
	n.stories.append(star)
	n.stories.sort()
	return {"ok": true, "event_id": "story:%s:%d" % [id, star]}

func gift(id: String, item: String, quality: String = "normal") -> Dictionary:
	if not known(id): return error("unknown_npc")
	if item.is_empty() or not _cfg.quality.has(quality): return error("invalid_gift")
	var blocked := gift_block(id)
	if blocked != "": return error(blocked)
	var n: Dictionary = _s.npcs[id]
	var pref := preference(id, item)
	var birthday := is_birthday(id)
	var value: float = GIFT_VALUES[pref] * float(_cfg.quality[quality])
	if birthday: value *= BIRTHDAY_MULTIPLIER
	var gain := int(floor(value)) if _cfg.rounding == "floor" else int(round(value))
	_gain(id, gain)
	n.gift_day = _s.day
	# 生日那天的礼物另算，不占每周两次。
	if not birthday:
		if int(n.gift_week) != week_of(_s.day):
			n.gift_week = week_of(_s.day)
			n.gift_count = 0
		n.gift_count = int(n.gift_count) + 1
	return {"ok":true, "gain":gain, "tier":pref, "birthday":birthday, "cost":{"item":item,"quality":quality,"count":1}, "event_id":"gift:%s:%d" % [id,_s.day]}

## 这件东西对这人是哪一档：个人的档位，没有看全村通用，再没有是一般。
func preference(id: String, item: String) -> String:
	if not known(id): return "neutral"
	return str(_cfg.npcs[id].preferences.get(item, _cfg.get("universal", {}).get(item, "neutral")))

## 今天是不是这人的生日（一年 112 天里的第几天；生日关掉的人永远不是）。
func is_birthday(id: String) -> bool:
	return known(id) and _cfg.npcs[id].get("birthday_enabled", true) and (int(_s.day) - 1) % 112 + 1 == int(_cfg.npcs[id].birthday)

## 现在为什么不能送礼（"" 是能送）：今天送过了；平时这周送满两次（生日那天不看每周次数）。
func gift_block(id: String) -> String:
	if not known(id): return "unknown_npc"
	if int(_s.npcs[id].get("gift_day", 0)) == int(_s.day): return "gift_daily_limit"
	if not is_birthday(id) and gifts_left(id) < 1: return "gift_weekly_limit"
	return ""

## 本周还能送几次普通礼物（每人每周 GIFTS_PER_WEEK 次）。
func gifts_left(id: String) -> int:
	if not known(id): return 0
	var n: Dictionary = _s.npcs[id]
	return GIFTS_PER_WEEK - (int(n.gift_count) if int(n.gift_week) == week_of(_s.day) else 0)

func complete_wish(id: String, star: int, facts: Dictionary) -> Dictionary:
	if not known(id): return error("unknown_npc")
	var n: Dictionary = _s.npcs[id]
	if not star in gates(_cfg.npcs[id].romance) or star in n.wishes: return error("invalid_or_completed_wish")
	if n.points < star * 100 or (star > 10 and n.relationship == "single") or (star > PROPOSAL_HEART and n.relationship != "married"): return error("wish_locked")
	var req: Dictionary = _cfg.npcs[id].wishes[str(star)]
	for key in req:
		if not integer(facts.get(key), int(req[key]), 1000000): return error("requirements_unmet")
	n.wishes.append(star)
	_gain(id, 0)
	return {"ok":true,"event_id":"wish:%s:%d" % [id,star],"requirements":req.duplicate(true)}

func start_dating(id: String) -> Dictionary:
	if not known(id): return error("unknown_npc")
	var n: Dictionary = _s.npcs[id]
	if not _cfg.npcs[id].romance or n.relationship != "single" or n.points < 1000 or not 9 in n.wishes: return error("dating_locked")
	n.relationship = "dating"
	_gain(id, 0)
	return {"ok":true,"cost":{"item":_cfg.dating_item,"count":1},"event_id":"dating:"+id}

func propose(id: String) -> Dictionary:
	if not known(id): return error("unknown_npc")
	var n: Dictionary = _s.npcs[id]
	if n.relationship != "dating" or n.points < PROPOSAL_HEART * 100 or not PROPOSAL_HEART - 1 in n.wishes: return error("proposal_locked")
	if _s.day > 1000000 - 3: return error("wedding_date_out_of_range")
	for other in _s.npcs.values():
		if other.relationship in ["engaged", "married"]: return error("existing_commitment")
	n.relationship = "engaged"
	n.proposal_day = _s.day
	return {"ok":true,"cost":{"item":_cfg.proposal_item,"count":1},"event_id":"proposal:"+id,"wedding_due":_s.day+3}

func advance_day(day: int) -> Dictionary:
	if _s.is_empty(): return error("not_configured")
	if day == _s.day: return {"ok":true,"already_applied":true,"events":[]}
	if day != _s.day + 1 or day > 1000000: return error("nonsequential_day")
	_s.day = day
	var events := []
	for id in _s.npcs:
		var n: Dictionary = _s.npcs[id]
		if n.relationship == "engaged" and day == n.proposal_day + 3:
			n.relationship = "married"
			n.wedding_day = day
			_gain(id, 0)
			events.append("wedding:"+id)
	return {"ok":true,"events":events}

func snapshot() -> Dictionary:
	return _s.duplicate(true)

func restore(value: Variant, host_day: int, can_defer: Callable = Callable()) -> Dictionary:
	if _cfg.is_empty(): return error("not_configured")
	if not value is Dictionary or not integer(value.get("version"),1,VERSION) or not integer(value.get("day"),1,1000000) or int(value.day) != host_day: return error("invalid_header")
	var old: bool = int(value.version) == 1
	var by_day: bool = int(value.version) < 3
	var v3: bool = int(value.version) == 3
	if host_day < int(_s.day): return error("day_rewind")
	if value.size() != (3 if by_day else 4): return error("unknown_header_fields")
	if not value.get("npcs") is Dictionary: return error("invalid_npcs")
	var candidate := {"version":VERSION,"day":host_day,"npcs":{},"retired":{}}
	if not by_day:
		if not value.get("retired") is Dictionary or value.retired.keys().any(func(k): return not k is String or _cfg.npcs.has(k)): return error("invalid_retired")
		candidate.retired = value.retired.duplicate(true)
	for id in value.npcs:
		if _cfg.npcs.has(id): continue
		if not id is String or not id in _cfg.get("retired", []) or not value.npcs[id] is Dictionary or candidate.retired.has(id): return error("unknown_saved_npc")
		candidate.retired[id] = value.npcs[id].duplicate(true)
	var commitments := 0
	for id in _cfg.npcs:
		if not value.npcs.has(id):
			candidate.npcs[id] = _fresh()
			continue
		var n: Variant = value.npcs.get(id)
		if not n is Dictionary: return error("missing_npc")
		if n.size() != (9 if by_day else (10 if v3 else 11)): return error("unknown_npc_fields")
		for key in ["points","bank"]:
			if not integer(n.get(key),0,MAX_POINTS): return error("invalid_points")
		if n.points + n.bank > MAX_POINTS or (_cfg.overflow_policy == "discard" and n.bank != 0): return error("invalid_bank")
		for key in ["talk_day","proposal_day","wedding_day"]+(["gift_day"] if by_day else (["gift_week"] if v3 else ["gift_week","gift_day"])):
			if not integer(n.get(key),0,host_day): return error("invalid_day")
		if not by_day and (not integer(n.get("gift_count"),0,GIFTS_PER_WEEK) or (int(n.gift_count) > 0) != (int(n.gift_week) > 0)): return error("invalid_gift_count")
		if n.get("relationship") not in ["single","dating","engaged","married"] or (not _cfg.npcs[id].romance and n.relationship != "single"): return error("invalid_relationship")
		if not n.get("wishes") is Array or not n.get("stories") is Array: return error("invalid_events")
		var copy: Dictionary = n.duplicate(true)
		for key in ["points","bank","talk_day","proposal_day","wedding_day"]: copy[key] = int(n[key])
		if by_day:
			# 旧档按天送礼：当天送过就记成本周已送 1 次；那一天照旧算“当天送过”。
			copy.gift_day = int(n.gift_day)
			copy.gift_week = week_of(int(n.gift_day)) if int(n.gift_day) > 0 else 0
			copy.gift_count = 1 if int(n.gift_day) > 0 else 0
		else:
			copy.gift_week = int(n.gift_week); copy.gift_count = int(n.gift_count)
			# 第 3 版没记哪天送过礼：补 0（读档当天可以再送一次，不影响每周两次）。
			copy.gift_day = 0 if v3 else int(n.gift_day)
		for key in ["wishes","stories"]:
			copy[key] = []
			for star in n[key]:
				if not integer(star,1,20) or int(star) in copy[key]: return error("invalid_event_star")
				var at: int = int(star)
				if old:
					# 旧档：2/4/6/8/10 星的心愿挪到 1/3/5/7/9 星；剧情只留偶数星；旧的婚后星（11～15）还没开放过，丢掉。
					if at > 10: continue
					if key == "wishes": at -= 1
					elif at % 2 == 1: continue
				if key == "wishes" and not at in gates(_cfg.npcs[id].romance): return error("invalid_wish_star")
				if key == "stories" and at % 2 == 1: return error("invalid_story_star")
				if at > 10 and n.relationship == "single": return error("postmarriage_event")
				if at > PROPOSAL_HEART and n.relationship != "married":
					# 旧规则交往中可到 15 星：15 星心愿不再属于交往阶段，读档时退回待完成。
					if by_day and key == "wishes" and at == 15: continue
					return error("postmarriage_event")
				copy[key].append(at)
		var ordered_gates: Array = gates(_cfg.npcs[id].romance)
		for index in range(copy.wishes.size()):
			if copy.wishes[index] != ordered_gates[index]: return error("wish_history_gap")
		var expected := 2
		for star in copy.stories:
			while expected < star and can_defer.is_valid() and can_defer.call(id, expected):
				expected += 2
			if star != expected: return error("story_history_gap")
			expected += 2
		if by_day and copy.relationship in ["dating","engaged"] and copy.points > DATING_CAP:
			# 旧规则交往上限 15 星：超出 14 心的部分按溢出规则存起或舍去，不倒扣已有心级以下的好感。
			if _cfg.overflow_policy == "bank": copy.bank += copy.points - DATING_CAP
			copy.points = DATING_CAP
		if copy.points > _cap(id, copy): return error("gate_bypass")
		if copy.relationship != "single" and not 9 in copy.wishes: return error("dating_gate_bypass")
		if copy.relationship in ["engaged","married"]:
			commitments += 1
			if not PROPOSAL_HEART - 1 in copy.wishes or copy.proposal_day < 1: return error("proposal_gate_bypass")
		if copy.relationship == "engaged" and (copy.wedding_day != 0 or copy.proposal_day > 1000000 - 3 or host_day >= copy.proposal_day + 3): return error("invalid_engagement")
		if copy.relationship == "married":
			if copy.wedding_day != copy.proposal_day + 3: return error("invalid_wedding")
			for star in copy.stories:
				if star > PROPOSAL_HEART + 1 and host_day-copy.wedding_day < POST_DAYS[(star-16)/2]: return error("story_too_early")
		elif copy.wedding_day != 0: return error("unexpected_wedding")
		if copy.relationship in ["single","dating"] and copy.proposal_day != 0: return error("unexpected_proposal")
		candidate.npcs[id] = copy
	if commitments > 1: return error("multiple_spouses")
	_s = candidate
	return {"ok":true}
