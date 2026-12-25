extends RefCounted
## NPC 日常对白选句器（内容接入阶段③，规则见 docs/systems/村民与日常对白接入设计.md 第 3 节、NPC V4.1 集成规范第 2～4 节）。
## 只负责“按真实状态挑一条现成台词”；交谈次数、好感、事件、关系都由各自的权威系统记录，这里只读传入的上下文。
## 上下文 ctx：npc、day、season、weather（游戏天气）、hearts、relationship（single/dating/engaged/married）、events（已看事件 ID 数组）、
## festival（bool）、seed（存档 ID）、recent（近 28 天已说 ID）、today（今天已选 ID）、shown_once（已显示的一次性反馈 ID）。
## 未知条件键一律不满足（拒绝该条），不靠运行时生成文字补缺。

const PATH = "res://config/npc_dialogues.json"
const RULES_PATH = "res://config/dialogue_selection.json"
const WEIGHTS = {"base": 30, "season": 25, "weather": 25, "relationship": 20}
const WEATHER = {"sun": "sunny", "rain": "rain", "storm": "rain", "snow": "snow", "hail": "snow", "fog": "cloudy", "wind": "cloudy"}
const RELATION = {"single": "unpartnered", "dating": "dating", "engaged": "dating", "married": "married"}
const TIERS = {"love": "love", "loved": "love", "like": "like", "liked": "like", "neutral": "neutral", "dislike": "dislike", "disliked": "dislike", "hate": "hate"}
const FOLLOWUP_CHANCE = 0.25  # 剧情后反馈句的出现概率：开发定（用户 2026-11-09 授权）
const LOW_FREQUENCY = 0.25  # 低频句在类别内的相对权重：开发定（用户 2026-11-09 授权）
const KNOWN = ["season", "weather", "heart_min", "relationship_status", "spouse_must_match_npc", "spouse_npc_id", "required_events", "forbidden_events",
	"festival_active", "npc_birthday", "birthday_today", "story_flags_required", "required_context_tags", "gift_tier", "romance_route", "game_weather", "time_band", "festival_phase"]

static var _cache: Dictionary = {}
static var _rules: Dictionary = {}

static func rules() -> Dictionary:
	if _rules.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
		if parsed is Dictionary: _rules = parsed
	return _rules

static func recent_days() -> int:
	return int(rules().get("recent_main_dialogue_cooldown_game_days", 28))

static func entries(npc: String) -> Array:
	if _cache.is_empty():
		_cache = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		# JSON 数字读进来是小数：槽位统一成整数，免得 1 和 1.0 比对不上。
		for id in _cache.get("npcs", {}):
			for e in _cache.npcs[id]: e.slots = e.slots.map(func(x): return int(x))
	return _cache.get("npcs", {}).get(npc, [])

## 硬条件：全部满足才可用（AND；数组内为 OR）。
static func allowed(e: Dictionary, ctx: Dictionary) -> bool:
	if e.get("enabled", true) == false: return false
	for key in e.conditions:
		var v = e.conditions[key]
		if v == null: continue
		var ok = true
		var list = v if v is Array else [v]
		if key == "season": ok = ctx.season in list
		elif key == "weather": ok = WEATHER.get(ctx.weather, "cloudy") in list
		# 补充台词（2026-11-07）按游戏天气细分：雷雨 storm、冰雹 hail、大风 wind、雾 fog（原件的 weather 只分晴、多云、雨、雪）。
		elif key == "game_weather": ok = str(ctx.weather) in list
		elif key == "time_band": ok = str(ctx.get("time_band", "")) in list
		elif key == "festival_phase": ok = str(ctx.get("festival_phase", "")) in list
		elif key == "heart_min": ok = int(ctx.hearts) >= int(v)
		elif key == "relationship_status": ok = RELATION.get(ctx.relationship, "unpartnered") in list
		elif key == "spouse_must_match_npc": ok = not bool(v) or ctx.relationship == "married"
		elif key == "spouse_npc_id": ok = v == ctx.npc and ctx.relationship == "married"
		elif key == "required_events": ok = list.all(func(x): return x in ctx.events)
		elif key == "forbidden_events": ok = not list.any(func(x): return x in ctx.events)
		elif key == "festival_active": ok = bool(v) == bool(ctx.get("festival", false))
		elif key in ["npc_birthday", "birthday_today"]: ok = bool(v) == bool(ctx.get("birthday", false))
		elif key == "story_flags_required": ok = list.all(func(x): return x in ctx.get("flags", []))
		elif key == "required_context_tags": ok = list.all(func(x): return x in ctx.get("tags", []))
		elif key == "gift_tier": ok = TIERS.get(str(ctx.get("gift_tier", "")), "") in list.map(func(x): return TIERS.get(str(x), ""))
		elif key == "romance_route": ok = v != "available" or bool(ctx.get("romance_route", false))
		else: ok = false
		if not ok: return false
	return true

static func _roll(ctx: Dictionary, salt: String) -> float:
	return float(("%s|talk|%s|%d|%s" % [ctx.get("seed", ""), ctx.npc, int(ctx.day), salt]).sha256_text().substr(0, 8).hex_to_int()) / 4294967296.0

static func _weighted(pool: Array, ctx: Dictionary, salt: String) -> Dictionary:
	if pool.is_empty(): return {}
	var total = 0.0
	for e in pool: total += LOW_FREQUENCY if e.get("priority", "") == "low_frequency" else 1.0
	var pick = _roll(ctx, salt) * total
	for e in pool:
		pick -= LOW_FREQUENCY if e.get("priority", "") == "low_frequency" else 1.0
		if pick < 0: return e
	return pool[-1]

## 首次见面：按顺序播放全部 first_meeting 条目，整段算当天第 1 段。
static func first_meeting(ctx: Dictionary) -> Dictionary:
	var frames = []; var ids = []
	for e in entries(ctx.npc):
		if e.kind == "first_meeting" and allowed(e, ctx):
			frames.append_array(e.text); ids.append(e.id)
	return {} if ids.is_empty() else {"id": ids[0], "ids": ids, "text": frames, "category": "introduction"}

## 第 slot 段（1～3）的台词；第 3 段只从收尾句里选。返回 {} 表示没有可用句（调用方用通用退路）。
static func pick(slot: int, ctx: Dictionary) -> Dictionary:
	# 当天收尾只选一次，反复按交谈、换图和读档都保留该句，也不继续膨胀存档记录。
	if slot == 3:
		for e in entries(ctx.npc):
			if e.category == "closure" and e.id in ctx.get("today", []) and allowed(e, ctx): return e
	var pool = entries(ctx.npc).filter(func(e): return e.kind == "ambient" and slot in e.slots and allowed(e, ctx) and not e.id in ctx.get("today", []))
	pool = pool.filter(func(e): return (e.category == "closure") == (slot == 3))
	var fresh = pool.filter(func(e): return not e.id in ctx.get("recent", []))
	if not fresh.is_empty():
		pool = fresh
	elif not pool.is_empty():
		# 候选耗尽才复用最久没说的；任何情况下都不放宽人设、剧情和关系硬条件。
		var recent: Array = ctx.get("recent", [])
		var oldest: int = recent.size()
		for e in pool: oldest = mini(oldest, recent.rfind(e.id))
		pool = pool.filter(func(e): return recent.rfind(e.id) == oldest)
	if slot == 3: return _weighted(pool, ctx, "slot3")
	var followups = pool.filter(func(e): return e.category == "event_followup" and not e.id in ctx.get("shown_once", []))
	if not followups.is_empty() and _roll(ctx, "followup%d" % slot) < FOLLOWUP_CHANCE: return _weighted(followups, ctx, "fu%d" % slot)
	var weights = {}
	var configured: Dictionary = rules().get("ordinary_category_initial_weights", WEIGHTS)
	for category in configured:
		if pool.any(func(e): return e.category == category): weights[category] = configured[category]
	if weights.is_empty(): return _weighted(pool, ctx, "any%d" % slot)
	var total = 0.0
	for c in weights: total += weights[c]
	var roll = _roll(ctx, "cat%d" % slot) * total
	for c in weights:
		roll -= weights[c]
		if roll < 0: return _weighted(pool.filter(func(e): return e.category == c), ctx, "line%d" % slot)
	return _weighted(pool, ctx, "any%d" % slot)

## 送礼反应：按五档喜好选一条礼物台词（独立入口，不占三段）。
## 没写档位、只写了生日的那几句（“你记得今天啊……”）只在送的是最爱、喜欢的东西时用。
static func gift_line(ctx: Dictionary) -> Dictionary:
	var warm: bool = TIERS.get(str(ctx.get("gift_tier", "")), "") in ["love", "like"]
	return _weighted(entries(ctx.npc).filter(func(e): return e.category == "gift" and allowed(e, ctx) and (warm or e.conditions.has("gift_tier"))), ctx, "gift")

## 生日那天的话（独立入口，当天说过就不再说）。
static func birthday_line(ctx: Dictionary) -> Dictionary:
	return _weighted(entries(ctx.npc).filter(func(e): return e.category == "birthday" and allowed(e, ctx) and not e.id in ctx.get("today", [])), ctx, "birthday")

## 数据里出现但选句器不认识的条件键（用于测试与诊断）。
static func unknown_conditions() -> Array:
	var out = {}
	if _cache.is_empty(): entries("")
	for npc in _cache.get("npcs", {}):
		for e in _cache.npcs[npc]:
			for key in e.conditions:
				if not key in KNOWN: out[key] = true
	return out.keys()
