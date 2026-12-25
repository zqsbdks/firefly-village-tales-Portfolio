extends RefCounted
## Trusted host-only domain. Never expose plan/commit or facts to client commands.
const Ledger = preload("inventory_ledger.gd")
const MAX_EVENTS = 2048
const MAX_EVENT_LIMIT = 10000
const MAX_DAY = 1000000
## 越玩越慢（2026-11-11 主管定）：日记只留一年（112 天）以内的候选条目；更早的那些天只留合好的页。
const DIARY_KEEP_DAYS = 112
const SKILLS = ["farming", "foraging", "ranching", "catching", "raising", "fishing", "mining"]
var _config: Dictionary = {}
var _state: Dictionary = {}
var _view: Dictionary = {}

static func fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
static func integer(v: Variant, low: int = 0, high: int = 1000000000) -> bool:
	return Ledger._integer(v, low, high)
static func keys(v: Variant, allowed: Array) -> bool:
	return v is Dictionary and Ledger._keys(v, allowed)
func bundle(v: Variant) -> bool:
	if not keys(v, ["money", "items"]) or not integer(v.get("money", 0)) or not v.get("items", {}) is Dictionary: return false
	for id in v.get("items", {}):
		if not id in _config.items or not integer(v.items[id], 1): return false
	return true
func ledger_bundle(v: Dictionary, cost: bool) -> Dictionary:
	var out = {"money": v.get("money", 0), "items": []}
	for id in v.get("items", {}):
		var item = {"id": id, "quantity": v.items[id]}
		if cost: item["quality_policy"] = "lowest_first"
		else: item["quality"] = 0
		out.items.append(item)
	return out
func conditions(c: Variant) -> bool:
	if not c is Dictionary: return false
	for key in c:
		if not key in _config.facts or not integer(c[key]): return false
	return true
func satisfied(c: Dictionary, facts: Dictionary) -> bool:
	for key in c:
		if facts.get(key, -1) < c[key]: return false
	return true
## 一年以前、候选条目已去掉的页：按合页的规则核对页本身——平静的一天，或 1～2 条类别不同、按分数从高到低（同分按编号）排的条目。
func valid_archived_page(page: Variant) -> bool:
	if not page is Array or page.is_empty() or page.size() > 2: return false
	if page.size() == 1 and Ledger._encode(page[0]) == Ledger._encode({"id": "quiet", "category": "quiet", "score": 0, "template": "quiet"}): return true
	var categories = []
	for i in page.size():
		var entry = page[i]
		if not entry is Dictionary or entry.size() != 4 or not keys(entry, ["id", "category", "score", "template"]) or not Ledger._id(entry.id) or not Ledger._id(entry.category) or not integer(entry.score, 0, 1000000) or not entry.template is String or not _config.templates.has(entry.template): return false
		if entry.category in categories: return false
		categories.append(entry.category)
		if i > 0 and (page[i - 1].score < entry.score or (page[i - 1].score == entry.score and page[i - 1].id > entry.id)): return false
	return true
func configure_json(raw: String) -> Dictionary:
	if raw.length() > 4000000: return fail("config_too_large")
	var parser = JSON.new()
	if parser.parse(raw) != OK: return fail("invalid_json")
	return configure(parser.data)
func catalog_count(category: String) -> int:
	var count = 0
	for id in _view.get("catalog", {}):
		if _config.catalog[id] == category: count += 1
	return count
## 2026-11-13 卡顿修复：进度规则每次读进度都要重新配置校验一遍（约 17 毫秒，一次动作两遍），配置运行中不变。
## 按配置内容的哈希记下校验过的结果直接复用（配置读进来后没有任何地方改它，各实例共用同一份）；内容一变哈希就变，照常完整校验。
static var _configured_cache := {}
func configure(config: Variant) -> Dictionary:
	if not _config.is_empty(): return fail("already_configured")
	var cache_key = config.hash() if config is Dictionary else 0
	if config is Dictionary and _configured_cache.has(cache_key):
		var hit: Array = _configured_cache[cache_key]
		_config = hit[0]
		_state = {"version": 1, "config_hash": hit[1], "journal": []}
		_view = hit[2].duplicate(true)
		return {"ok": true}
	var result := _configure_checked(config)
	if result.ok and config is Dictionary: _configured_cache[cache_key] = [_config, _state.config_hash, _view.duplicate(true)]
	return result
func _configure_checked(config: Variant) -> Dictionary:
	if not keys(config, ["items", "facts", "skills", "catalog", "quests", "regions", "hidden", "templates", "event_limit"]) or config.size() < 8 or config.size() > 9 or not Ledger._json_safe(config): return fail("invalid_config")
	for required in ["items", "facts", "skills", "catalog", "quests", "regions", "hidden", "templates"]:
		if not config.has(required): return fail("missing_config_field")
	var checker = get_script().new()
	checker._config = config.duplicate(true)
	var error: String = checker.validate_config()
	if error != "": return fail(error)
	_config = Ledger._canonical(config.duplicate(true))
	_state = {"version": 1, "config_hash": Ledger._encode(_config).sha256_text(), "journal": []}
	_view = initial_view()
	return {"ok": true}
func validate_config() -> String:
	if not integer(_config.get("event_limit", MAX_EVENTS), 1, MAX_EVENT_LIMIT): return "invalid_event_limit"
	for field in ["items", "facts"]:
		if not _config[field] is Array or _config[field].size() > 10000: return "invalid_registry"
		var seen = {}
		for id in _config[field]:
			if not Ledger._id(id) or seen.has(id): return "invalid_registry_id"
			seen[id] = true
	for id in ["trial_depth", "chronicle_complete", "at_altar"]:
		if not id in _config.facts: return "missing_fact"
	for field in ["skills", "catalog", "quests", "templates"]:
		if not _config[field] is Dictionary: return "invalid_dictionary"
		for id in _config[field]:
			if not Ledger._id(id): return "invalid_id"
	if _config.skills.size() != 7: return "seven_skills_required"
	for id in SKILLS:
		if not _config.skills.has(id): return "missing_skill"
		var s = _config.skills[id]
		if not keys(s, ["thresholds", "talents"]) or not s.get("thresholds") is Array or s.thresholds.size() != 10 or not keys(s.get("talents"), ["5", "10"]) or s.talents.size() != 2: return "invalid_skill"
		var previous = 0
		for threshold in s.thresholds:
			if not integer(threshold, previous + 1): return "invalid_threshold"
			previous = int(threshold)
		for tier in ["5", "10"]:
			if not s.talents[tier] is Array or s.talents[tier].size() != 2 or s.talents[tier][0] == s.talents[tier][1]: return "invalid_talents"
			for talent in s.talents[tier]:
				if not Ledger._id(talent): return "invalid_talent"
	for id in _config.catalog:
		if not Ledger._id(_config.catalog[id]): return "invalid_catalog_category"
	for id in _config.templates:
		if not _config.templates[id] is String or _config.templates[id].length() > 1000: return "invalid_template"
	if not _config.templates.has("quiet"): return "quiet_template_required"
	for id in _config.quests:
		var q = _config.quests[id]
		if not keys(q, ["kind", "days", "needs", "conditions", "reward"]) or not q.get("kind") in ["commission", "seasonal", "daily", "collection"] or not integer(q.get("days"), 0, 336) or not bundle({"items": q.get("needs")}) or not conditions(q.get("conditions")) or not bundle(q.get("reward")): return "invalid_quest"
		if q.kind == "daily" and q.days != 0: return "daily_deadline"
	if not _config.regions is Array or _config.regions.size() != 11: return "eleven_regions_required"
	var seen = {}
	for r in _config.regions:
		if not keys(r, ["id", "requires", "cost", "trial_depth"]) or not Ledger._id(r.get("id")) or seen.has(r.id) or not r.get("requires") is Array or not bundle(r.get("cost")) or not integer(r.get("trial_depth"), 0, 100): return "invalid_region"
		var dependencies = {}
		for dep in r.requires:
			if not seen.has(dep) or dependencies.has(dep): return "invalid_dependency_order"
			dependencies[dep] = true
		seen[r.id] = true
	if not conditions(_config.hidden) or _config.hidden.get("chronicle_complete", 0) != 1 or _config.hidden.get("at_altar", 0) != 1: return "invalid_hidden_conditions"
	return ""
func initial_view() -> Dictionary:
	return {"day": 0, "xp": {}, "talents": {}, "catalog": {}, "quests": {}, "daily_rolls": {}, "diary": {}, "pages": {}, "regions": {}, "normal_ending": false, "hidden_ending": false, "restored_day": -1}
func snapshot() -> Dictionary:
	return _state.duplicate(true)
func view() -> Dictionary:
	return _view.duplicate(true)
func save_json() -> String:
	return Ledger._encode(_state)
func load_json(raw: String) -> Dictionary:
	if raw.length() > 4000000: return fail("save_too_large")
	var parser = JSON.new()
	if parser.parse(raw) != OK: return fail("invalid_json")
	return load_snapshot(parser.data)
func rebuild(s: Variant) -> Dictionary:
	if _config.is_empty() or not keys(s, ["version", "config_hash", "journal"]) or s.size() != 3 or not integer(s.get("version"), 1, 1) or not s.get("config_hash") is String or s.get("config_hash") != _state.config_hash or not s.get("journal") is Array or s.journal.size() > _config.get("event_limit", MAX_EVENTS) or not Ledger._json_safe(s): return fail("invalid_snapshot")
	if Ledger._encode(s).length() > 4000000: return fail("save_too_large")
	var v = initial_view()
	var ids = {}
	for entry in s.journal:
		if not keys(entry, ["event", "facts"]) or entry.size() != 2: return fail("invalid_entry")
		var result = apply_event(v, entry.get("event"), entry.get("facts"))
		if not result.ok: return result
		if ids.has(entry.event.event_id): return fail("duplicate_event")
		ids[entry.event.event_id] = true
		v = result.view
	return {"ok": true, "view": v}
func load_snapshot(s: Variant) -> Dictionary:
	var result = rebuild(s)
	if not result.get("ok", false): return result if result.has("error") else fail("invalid_snapshot")
	# Live rollback forbidden. Load an older save into a newly configured instance.
	if s.journal.size() < _state.journal.size(): return fail("rollback")
	for i in _state.journal.size():
		if Ledger._encode(s.journal[i]) != Ledger._encode(_state.journal[i]): return fail("history_conflict")
	_state = Ledger._canonical(s.duplicate(true))
	_view = result.view
	return {"ok": true}
func level(skill: String, v: Dictionary = _view) -> int:
	if not _config.skills.has(skill): return 0
	var result = 0
	for threshold in _config.skills[skill].thresholds:
		if v.xp.get(skill, 0) >= threshold: result += 1
	return result
func plan(event: Variant, trusted_facts: Variant = {}) -> Dictionary:
	if _config.is_empty(): return fail("not_configured")
	if not event is Dictionary or not Ledger._json_safe(event): return fail("invalid_event")
	for entry in _state.journal:
		if entry.event.event_id == event.get("event_id"):
			if Ledger._encode(entry.event) != Ledger._encode(event): return fail("event_id_conflict")
			return {"ok": true, "replayed": true}
	if _state.journal.size() >= _config.get("event_limit", MAX_EVENTS): return fail("event_capacity")
	var result = apply_event(_view, event, trusted_facts)
	if not result.ok: return result
	var candidate = snapshot()
	candidate.journal.append({"event": event.duplicate(true), "facts": trusted_facts.duplicate(true)})
	# Ensure every emitted candidate is JSON round-trip loadable before any payment.
	var checked = rebuild(JSON.parse_string(Ledger._encode(candidate)))
	if not checked.ok: return checked
	return {"ok": true, "replayed": false, "candidate": candidate, "view": result.view, "cost": result.cost, "reward": result.reward}
func commit(ledger: RefCounted, event: Dictionary, trusted_facts: Dictionary = {}) -> Dictionary:
	var saved: Dictionary = ledger.domain_snapshot("progression")
	if not saved.is_empty():
		var loaded = load_snapshot(saved)
		if not loaded.ok: return loaded
	elif not _state.journal.is_empty(): return fail("ledger_domain_missing")
	var result = plan(event, trusted_facts)
	if not result.ok or result.replayed: return result
	var paid: Dictionary = ledger.commit(ledger.snapshot().revision, "progression:" + event.event_id, result.cost, result.reward, {"progression": result.candidate})
	if not paid.ok: return paid
	var loaded = load_snapshot(result.candidate)
	if not loaded.ok: return loaded
	return {"ok": true, "replayed": paid.get("replayed", false), "view": view()}
func apply_event(current: Dictionary, e: Variant, facts: Variant) -> Dictionary:
	if not e is Dictionary or not Ledger._id(e.get("event_id")) or e.event_id.length() > 100 or not integer(e.get("day"), 1, MAX_DAY) or e.day < current.day or not e.get("action") is String: return fail("invalid_event_header")
	if not facts is Dictionary or not conditions(facts): return fail("unregistered_facts")
	var fields = {"day": [], "xp": ["skill", "amount"], "talent": ["skill", "tier", "choice"], "catalog": ["id", "size"], "accept": ["id", "instance"], "daily_roll": ["id"], "deliver": ["instance", "item", "quantity"], "claim": ["instance"], "diary": ["id", "category", "score", "template"], "close_diary": [], "restore": ["id"], "hidden": []}
	if not fields.has(e.action) or not Ledger._keys(e, ["event_id", "day", "action"] + fields[e.action]) or e.size() != 3 + fields[e.action].size(): return fail("invalid_event_fields")
	var string_fields = {"day": [], "xp": ["skill"], "talent": ["skill", "tier", "choice"], "catalog": ["id"], "accept": ["id", "instance"], "daily_roll": ["id"], "deliver": ["instance", "item"], "claim": ["instance"], "diary": ["id", "category", "template"], "close_diary": [], "restore": ["id"], "hidden": []}
	for key in string_fields[e.action]:
		if not e[key] is String: return fail("invalid_event_field_type")
	# 2026-11-15 存档越大越慢：原来每条事件先把整份视图（含每天的日记页、一年的日记候选）深拷贝一遍；现在只浅拷贝一层，
	# 要改的那几块先各自复制再改（写时复制），没改的与 current 共用。视图在别处都只读、整份换（见 progression_checkpoint.gd）。
	var v = current.duplicate(false)
	v.day = int(e.day)
	var day_key = str(int(e.day))
	var cost = {}
	var reward = {}
	match e.action:
		"day":
			if v.regions.size() == 11 and e.day > v.restored_day: v.normal_ending = true
		"xp":
			if not _config.skills.has(e.skill) or not integer(e.amount, 1): return fail("invalid_xp")
			v.xp = v.xp.duplicate()
			v.xp[e.skill] = mini(int(v.xp.get(e.skill, 0)) + int(e.amount), int(_config.skills[e.skill].thresholds[9]))
		"talent":
			if not _config.skills.has(e.skill) or not e.tier in ["5", "10"] or not e.choice in _config.skills[e.skill].talents[e.tier] or level(e.skill, v) < int(e.tier): return fail("talent_locked")
			var key = e.skill + ":" + e.tier
			if v.talents.has(key): return fail("talent_already_chosen")
			v.talents = v.talents.duplicate()
			v.talents[key] = e.choice
		"catalog":
			if not _config.catalog.has(e.id) or not integer(e.size): return fail("invalid_catalog_record")
			var record = v.catalog.get(e.id, {"count": 0, "best": 0, "records": 0}).duplicate()
			if record.count >= 1000000000: return fail("count_capacity")
			record.count += 1
			if e.size > record.best:
				record.best = int(e.size)
				record.records += 1
			v.catalog = v.catalog.duplicate()
			v.catalog[e.id] = record
		"accept", "daily_roll":
			if e.action == "daily_roll":
				if e.day < 2 or v.daily_rolls.has(day_key) or v.pages.has(day_key): return fail("daily_already_rolled_or_closed")
				if not e.id is String: return fail("invalid_daily_id")
				v.daily_rolls = v.daily_rolls.duplicate()
				v.daily_rolls[day_key] = e.id
				if e.id == "": return {"ok": true, "view": v, "cost": {}, "reward": {}}
			if not _config.quests.has(e.id): return fail("unknown_quest")
			var q = _config.quests[e.id]
			if (e.action == "daily_roll") != (q.kind == "daily"): return fail("wrong_accept_path")
			var instance = "daily:" + day_key if e.action == "daily_roll" else e.instance
			if not Ledger._id(instance) or v.quests.has(instance): return fail("duplicate_instance")
			if q.kind == "collection":
				for old in v.quests.values():
					if old.id == e.id: return fail("collection_already_accepted")
			if q.kind == "commission":
				var active = 0
				for old in v.quests.values():
					if _config.quests[old.id].kind == "commission" and not old.claimed and e.day <= old.deadline: active += 1
				if active >= 3: return fail("commission_limit")
			if e.day + q.days > MAX_DAY: return fail("deadline_overflow")
			v.quests = v.quests.duplicate()
			v.quests[instance] = {"id": e.id, "deadline": int(e.day + q.days), "delivered": {}, "claimed": false}
		"deliver", "claim":
			if not v.quests.has(e.instance): return fail("unknown_instance")
			v.quests = v.quests.duplicate()
			var task = v.quests[e.instance].duplicate(true)
			v.quests[e.instance] = task
			var q = _config.quests[task.id]
			if task.claimed or e.day > task.deadline or (q.kind == "daily" and v.pages.has(day_key)): return fail("quest_closed")
			if e.action == "deliver":
				if not q.needs.has(e.item) or not integer(e.quantity, 1) or e.quantity > q.needs[e.item] - task.delivered.get(e.item, 0): return fail("invalid_delivery")
				task.delivered[e.item] = task.delivered.get(e.item, 0) + int(e.quantity)
				cost = {"items": {e.item: int(e.quantity)}}
			else:
				for item in q.needs:
					if task.delivered.get(item, 0) != q.needs[item]: return fail("incomplete_delivery")
				if not satisfied(q.conditions, facts): return fail("conditions_not_met")
				task.claimed = true
				reward = q.reward
		"diary":
			if v.pages.has(day_key) or not Ledger._id(e.id) or not Ledger._id(e.category) or not integer(e.score, 0, 1000000) or not _config.templates.has(e.template): return fail("invalid_diary")
			v.diary = v.diary.duplicate()
			v.diary[day_key] = v.diary.get(day_key, {}).duplicate()
			var old = v.diary[day_key].get(e.id, {})
			if not old.is_empty() and old.category != e.category: return fail("diary_identity_conflict")
			if old.is_empty() or e.score > old.score:
				v.diary[day_key][e.id] = {"id": e.id, "category": e.category, "score": int(e.score), "template": e.template}
		"close_diary":
			if v.pages.has(day_key): return fail("diary_already_closed")
			var entries = v.diary.get(day_key, {}).values()
			entries.sort_custom(func(a, b): return a.score > b.score if a.score != b.score else a.id < b.id)
			var selected = []
			var categories = []
			for entry in entries:
				if not entry.category in categories:
					selected.append(entry)
					categories.append(entry.category)
				if selected.size() == 2: break
			if selected.is_empty(): selected.append({"id": "quiet", "category": "quiet", "score": 0, "template": "quiet"})
			v.pages = v.pages.duplicate()
			v.pages[day_key] = selected
			v.diary = v.diary.duplicate()
			# 一年以前那些天的候选条目去掉，只留合好的页（日记只增不减曾是越玩越慢的主因，2026-11-11）。
			for old in v.diary.keys():
				if int(old) <= int(e.day) - DIARY_KEEP_DAYS: v.diary.erase(old)
		"restore":
			var region = {}
			for r in _config.regions:
				if r.id == e.id: region = r
			if region.is_empty() or v.regions.has(e.id): return fail("unknown_or_restored_region")
			for dep in region.requires:
				if not v.regions.has(dep): return fail("region_dependency")
			if facts.get("trial_depth", 0) < region.trial_depth: return fail("trial_gate")
			v.regions = v.regions.duplicate()
			v.regions[e.id] = int(e.day)
			cost = region.cost
			if v.regions.size() == 11: v.restored_day = int(e.day)
		"hidden":
			if not v.normal_ending or v.hidden_ending or not satisfied(_config.hidden, facts): return fail("hidden_locked")
			v.hidden_ending = true
	return {"ok": true, "view": v, "cost": ledger_bundle(cost, true), "reward": ledger_bundle(reward, false)}
