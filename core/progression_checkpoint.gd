extends RefCounted
## Opt-in trusted-local-host checkpoint. No inheritance from writable v1 API.
const Rules = preload("progression_domain.gd")
const L = preload("inventory_ledger.gd")
const LIMIT = 1000000000
var _rules = Rules.new()
var _s: Dictionary = {}
var _v: Dictionary = {}
var _verified_rebuild: Dictionary = {}
## 2026-11-10 越玩越慢修复：内部计划（reuse_verified）除了上面那一份整份结果，再记两样“刚核对过的东西”。
## 进度视图里的日记和日记页每天各多一份、只增不减；原来每记一条事件（浇水记经验等）都要把整份进度从头核对两三遍：
## 逐天重算日记页、把尾部事件从检查点起整段重放（每放一条就深拷贝一次整份视图），玩的天数越多越慢。
## 两样都只留一份、不进存档、只有内部计划会用；直接的 rebuild / load_v2_snapshot 不看它们，照旧完整核对。
## - _verified_view：核对过合法的检查点，“规则指纹|检查点摘要”（摘要每次都重算核对，它覆盖 through_seq、generation 和整份视图）。
## - _verified_tail：{key, view}，key 是从“规则指纹|存档|纪元|检查点摘要”起把尾部每条的字节逐条接上去算的链式 sha256，
##   view 是重放到这一条之后的视图（只读：apply_event 自己先拷贝再改，交给调用方的都另拷一份）。
var _verified_view: String = ""
var _verified_tail: Dictionary = {}
## 宿主的自检专用：另一个实例刚核对过的东西带过来，随后 load_v2_snapshot(s, true) 遇到字节完全相同的输入不必重复核对。
func share_verified(from: RefCounted) -> void:
	_verified_rebuild = from._verified_rebuild.duplicate(true)
	_verified_view = from._verified_view
	_verified_tail = from._verified_tail.duplicate()
func fail(code: String) -> Dictionary:
	return {"ok": false, "error": code, "applied_now": false}
func exact(x: Variant, fields: Array) -> bool:
	return x is Dictionary and x.size() == fields.size() and L._keys(x, fields)
func configure(config: Variant, save_id: Variant, epoch: Variant = 1, window: Variant = 4) -> Dictionary:
	if not _s.is_empty(): return fail("already_configured")
	if not L._id(save_id) or not L._integer(epoch, 1) or not L._integer(window, 1, 2048): return fail("invalid_identity")
	var r = _rules.configure(config)
	if not r.ok: return r
	_v = _rules.initial_view()
	_s = {"version": 2, "config_hash": _rules.snapshot().config_hash, "save_id": save_id, "epoch": int(epoch), "window": int(window), "revision": 0, "committed_seq": 0, "checkpoint": make_checkpoint(0, 0, _v), "tail": []}
	return {"ok": true}
func make_checkpoint(seq: int, generation: int, v: Dictionary) -> Dictionary:
	var c = {"through_seq": seq, "generation": generation, "view": v.duplicate(true)}
	c["digest"] = L._encode(c).sha256_text()
	return c
func snapshot() -> Dictionary: return _s.duplicate(true)
func view() -> Dictionary: return _v.duplicate(true)
func save_json() -> String: return L._encode(_s)
# Validate every textual action operand before v1's String comparisons.
func safe_event(e: Variant, facts: Variant) -> bool:
	if not e is Dictionary or not L._json_safe(e) or not facts is Dictionary or not L._json_safe(facts): return false
	for field in ["event_id", "action", "skill", "tier", "choice", "id", "instance", "item", "category", "template"]:
		if e.has(field) and not e[field] is String: return false
	return true
func envelope_error(e: Variant) -> String:
	if not exact(e, ["save_id", "epoch", "source", "seq", "parent", "event"]) or not e.save_id is String or not e.source is String or not L._id(e.parent) or not L._integer(e.epoch, 1) or not L._integer(e.seq, 1): return "invalid_envelope"
	if e.save_id != _s.save_id: return "foreign_save"
	if e.epoch < _s.epoch: return "epoch_retired"
	if e.epoch != _s.epoch: return "epoch_mismatch"
	if e.source != "host": return "unknown_source"
	return ""
func plan_sequenced(expected_revision: Variant, envelope: Variant, facts: Variant = {}) -> Dictionary:
	if _s.is_empty(): return fail("not_configured")
	var error = envelope_error(envelope)
	if error != "": return fail(error)
	if not safe_event(envelope.event, facts): return fail("invalid_event")
	if envelope.seq <= _s.checkpoint.through_seq: return fail("request_retired")
	if envelope.seq <= _s.committed_seq:
		var old = _s.tail[int(envelope.seq - _s.checkpoint.through_seq - 1)]
		if L._encode(old.envelope) != L._encode(envelope) or L._encode(old.facts) != L._encode(facts): return fail("sequence_conflict")
		return {"ok": true, "replayed": true, "applied_now": false, "cost": old.cost.duplicate(true), "reward": old.reward.duplicate(true)}
	if envelope.seq != _s.committed_seq + 1: return fail("sequence_gap")
	if not L._integer(expected_revision) or expected_revision != _s.revision: return fail("revision_conflict")
	if _s.revision >= LIMIT or _s.committed_seq >= LIMIT: return fail("counter_capacity")
	if _s.tail.size() >= _s.window: return fail("checkpoint_required")
	var result = _rules.apply_event(_v, envelope.event, facts)
	if not result.ok: return result
	var c = snapshot()
	c.revision += 1
	c.committed_seq += 1
	c.tail.append({"envelope": envelope.duplicate(true), "facts": facts.duplicate(true), "cost": result.cost, "reward": result.reward})
	var checked = rebuild(JSON.parse_string(L._encode(c)), true)
	if not checked.ok: return checked
	return {"ok": true, "replayed": false, "candidate": c, "view": result.view, "cost": result.cost, "reward": result.reward}
# Host calls only AFTER external ledger accepts candidate in its atomic batch.
# Recompute instead of accepting caller-supplied candidate; single-writer host required.
func adopt_plan(revision: Variant, envelope: Variant, facts: Variant = {}) -> Dictionary:
	var p = plan_sequenced(revision, envelope, facts)
	if not p.ok or p.replayed: return p
	_s = L._canonical(p.candidate)
	_v = p.view.duplicate(true)
	_trusted_chars = -1
	# 2026-11-10：把这次重新计划算出的花费和奖励一并带回，宿主不必为了拿它们先单独计划一遍。
	return {"ok": true, "replayed": false, "cost": p.cost, "reward": p.reward}
## 宿主白天的可信采用（2026-11-15 存档越大越慢）。adopt_plan 每条事件要把整份进度（检查点里是整份视图：每天的日记页、
## 一年的日记候选，只增不减）复制、编码、读回、规整、重算检查点摘要、重放核对一遍，第 59 天的存档锄一下地约 10 毫秒，越玩越慢。
## 这里检查和 adopt_plan 一样（身份、序号、版本、上限、窗口、规则），采用后的 _s、_v 和 adopt_plan 之后逐值相同；
## 省掉的是“把刚算出来的候选整份读回再核对一遍”的自检（apply_event 是确定的，重放结果必然相同）。读档照旧完整核对。
## 新的 _s 只浅拷贝一层：检查点（含整份视图）和尾部已有各条与上一版共用；_s、_v 在本类里从不原地改，只整份换，共用是安全的。
## 进度大小上限（4000000 字，和 rebuild 同一道）：检查点的编码长度在结检查点时量好，尾部每条加上自己的编码长度，估的是上界。
var _trusted_chars := -1
var _rebuilt_chars := -1  # 上一次 rebuild 整份编码的长度（load_v2_snapshot 接着用）
func adopt_trusted(revision: Variant, envelope: Variant, facts: Variant = {}) -> Dictionary:
	if _s.is_empty(): return fail("not_configured")
	var error = envelope_error(envelope)
	if error != "": return fail(error)
	if not safe_event(envelope.event, facts): return fail("invalid_event")
	if envelope.seq <= _s.checkpoint.through_seq: return fail("request_retired")
	if envelope.seq <= _s.committed_seq: return adopt_plan(revision, envelope, facts)
	if envelope.seq != _s.committed_seq + 1: return fail("sequence_gap")
	if not L._integer(revision) or revision != _s.revision: return fail("revision_conflict")
	if _s.revision >= LIMIT or _s.committed_seq >= LIMIT: return fail("counter_capacity")
	if _s.tail.size() >= _s.window: return fail("checkpoint_required")
	var result = _rules.apply_event(_v, envelope.event, facts)
	if not result.ok: return result
	var entry = L._canonical({"envelope": envelope, "facts": facts, "cost": result.cost, "reward": result.reward})
	if _trusted_chars < 0: _trusted_chars = L._encode(_s).length()
	var chars = _trusted_chars + L._encode(entry).length() + 1
	if chars > 4000000: return fail("save_too_large")
	var c = _s.duplicate(false)
	c.revision = int(c.revision) + 1
	c.committed_seq = int(c.committed_seq) + 1
	c.tail = _s.tail.duplicate(false)
	c.tail.append(entry)
	_s = c
	_v = L._canonical(result.view) if not _canonical_view(result.view) else result.view
	_trusted_chars = chars
	_verified_rebuild = {}
	return {"ok": true, "replayed": false, "cost": result.cost, "reward": result.reward}
## 视图里改过的几块是 apply_event 用 int() 写的，本来就是规整的；保险起见只在顶层发现非整数的数值时整份规整一遍。
static func _canonical_view(v: Dictionary) -> bool:
	for k in ["day", "restored_day"]:
		if not v.get(k) is int: return false
	return true
## 可信结检查点（和 adopt_trusted 配套）：把尾部全部并进检查点。commit_checkpoint 要从检查点视图起把尾部每条重放一遍、
## 整份读回核对；尾部全是采用过的事件，重放到最后就是 _v，直接拿 _v 做新检查点（摘要照旧整份算），结果和 commit_checkpoint 逐值相同。
func commit_checkpoint_trusted(revision: Variant) -> Dictionary:
	if _s.is_empty(): return fail("not_configured")
	if not L._integer(revision) or revision != _s.revision: return fail("revision_conflict")
	if _s.revision >= LIMIT or _s.checkpoint.generation >= LIMIT: return fail("counter_capacity")
	var v = L._canonical(_v)
	# 同 make_checkpoint（摘要 = 规整编码的 sha256；v 刚规整过、是新建的，直接编码、不必再复制）。
	var cp = {"through_seq": int(_s.committed_seq), "generation": int(_s.checkpoint.generation) + 1, "view": v}
	var text = JSON.stringify(cp, "", true, true)
	cp["digest"] = text.sha256_text()
	var c = _s.duplicate(false)
	c.checkpoint = cp
	c.tail = []
	c.revision = int(c.revision) + 1
	# 整份编码长度的上界：检查点编码＋摘要＋其余几项（身份、计数、空尾巴）。
	var chars = text.length() + 600
	if chars > 4000000: return fail("save_too_large")
	_s = c
	_v = v
	_trusted_chars = chars
	_verified_rebuild = {}
	return {"ok": true}
## 只读取用（宿主可信路径用，调用方不能改）。
func peek_state() -> Dictionary: return _s
func peek_view() -> Dictionary: return _v
func prepare_checkpoint(revision: Variant, through_seq: Variant) -> Dictionary:
	if _s.is_empty(): return fail("not_configured")
	if not L._integer(revision) or revision != _s.revision: return fail("revision_conflict")
	if not L._integer(through_seq, _s.checkpoint.through_seq, _s.committed_seq): return fail("invalid_watermark")
	if _s.revision >= LIMIT or _s.checkpoint.generation >= LIMIT: return fail("counter_capacity")
	var c = snapshot()
	var v = c.checkpoint.view.duplicate(true)
	var count = int(through_seq - c.checkpoint.through_seq)
	for i in count:
		var t = c.tail[i]
		var r = _rules.apply_event(v, t.envelope.event, t.facts)
		if not r.ok: return r
		v = r.view
	c.checkpoint = make_checkpoint(int(through_seq), int(c.checkpoint.generation + 1), v)
	c.tail = c.tail.slice(count)
	c.revision += 1
	var checked = rebuild(JSON.parse_string(L._encode(c)), true)
	if not checked.ok: return checked
	return {"ok": true, "candidate": c, "view": checked.view}
func commit_checkpoint(revision: Variant, through_seq: Variant) -> Dictionary:
	var p = prepare_checkpoint(revision, through_seq)
	if not p.ok: return p
	_s = L._canonical(p.candidate)
	_v = p.view
	_trusted_chars = -1
	return {"ok": true}
func rebuild(s: Variant, reuse_verified: bool = false) -> Dictionary:
	if _s.is_empty() or not exact(s, ["version", "config_hash", "save_id", "epoch", "window", "revision", "committed_seq", "checkpoint", "tail"]) or not L._json_safe(s): return fail("invalid_snapshot")
	s = L._canonical(s)
	for field in ["config_hash", "save_id"]:
		if not s[field] is String or s[field] != _s[field]: return fail("configuration_mismatch")
	for field in ["epoch", "window", "version"]:
		if not L._integer(s[field], 1) or s[field] != _s[field]: return fail("configuration_mismatch")
	if not L._integer(s.revision) or not L._integer(s.committed_seq) or s.revision < s.committed_seq or not s.tail is Array or s.tail.size() > _s.window: return fail("invalid_counters")
	# s 上面刚规范化过：直接编码，结果和 L._encode(s) 一字不差（_encode 就是“规范化＋这样编码”），省一遍整份遍历。
	var encoded_snapshot = JSON.stringify(s, "", true, true)
	if encoded_snapshot.length() > 4000000: return fail("save_too_large")
	_rebuilt_chars = encoded_snapshot.length()
	# Only internal plans opt in. Identity, shape, types, counters and size were
	# checked above; exact bytes include every checkpoint/tail value and config.
	# External rebuild/load keeps the default and always validates the full input.
	if reuse_verified and _verified_rebuild.get("key", "") == encoded_snapshot:
		return _verified_rebuild.result.duplicate(true)
	var c = s.checkpoint
	if not exact(c, ["through_seq", "generation", "view", "digest"]) or not L._integer(c.through_seq, 0, s.committed_seq) or not L._integer(c.generation) or not c.digest is String or not c.view is Dictionary: return fail("invalid_checkpoint")
	if c.generation != s.revision - s.committed_seq or (c.through_seq > 0 and c.generation == 0): return fail("invalid_generation")
	# 和 make_checkpoint 算的是同一个摘要：这里的视图已经规范化过，不必先深拷贝一份再规范化一遍。
	if c.digest != JSON.stringify({"through_seq": int(c.through_seq), "generation": int(c.generation), "view": c.view}, "", true, true).sha256_text(): return fail("checkpoint_digest")
	# 摘要刚重算核对过：同一规则下同一摘要的检查点，视图合法性不变（valid_view 里有逐天重算日记页的循环）。
	var view_key = "%s|%s" % [s.config_hash, c.digest]
	if not (reuse_verified and _verified_view == view_key):
		if not valid_view(c.view) or (c.through_seq == 0 and c.view != _rules.initial_view()) or (c.through_seq > 0 and c.view.day == 0): return fail("invalid_view")
	if s.tail.size() != s.committed_seq - c.through_seq: return fail("tail_gap")
	# 尾部重放：前面若干条和刚核对过的一模一样（链式哈希对得上）时，内部计划从那里的视图接着放，
	# 不必从检查点起每条都深拷贝一次整份视图；直接核对照旧从头放。
	var chain = "%s|%s|%d|%s" % [s.config_hash, s.save_id, int(s.epoch), c.digest]
	var chain_keys = []
	for t in s.tail:
		chain = (chain + "|" + L._encode(t)).sha256_text()
		chain_keys.append(chain)
	var start = 0
	var v = c.view
	if reuse_verified and not _verified_tail.is_empty():
		var at = chain_keys.rfind(_verified_tail.key)
		if at >= 0:
			start = at + 1
			v = _verified_tail.view
	for i in range(start, s.tail.size()):
		var t = s.tail[i]
		if not exact(t, ["envelope", "facts", "cost", "reward"]) or envelope_error(t.envelope) != "" or t.envelope.seq != c.through_seq + i + 1 or not safe_event(t.envelope.event, t.facts): return fail("invalid_tail")
		var r = _rules.apply_event(v, t.envelope.event, t.facts)
		if not r.ok: return r
		if L._encode(r.cost) != L._encode(t.cost) or L._encode(r.reward) != L._encode(t.reward): return fail("tail_result_mismatch")
		v = r.view
	# 整份核对通过才记；v 是本函数自己那份规范化快照里的检查点视图、记着的视图或 apply_event 新做出来的视图，都不交给调用方。
	_verified_view = view_key
	if not s.tail.is_empty(): _verified_tail = {"key": chain_keys[s.tail.size() - 1], "view": v}
	var result = {"ok": true, "view": v.duplicate(true)}
	if reuse_verified: _verified_rebuild = {"key": encoded_snapshot, "result": result.duplicate(true)}
	return result
## reuse_verified 只给宿主的自检用（先 share_verified 再读回同一份字节）；默认照旧完整核对。
func load_v2_snapshot(s: Variant, reuse_verified: bool = false) -> Dictionary:
	var r = rebuild(s, reuse_verified)
	if not r.ok: return r
	if _s.revision > 0:
		if s.revision < _s.revision or L._encode(s.checkpoint) != L._encode(_s.checkpoint) or s.tail.size() < _s.tail.size(): return fail("live_history_conflict")
		for i in _s.tail.size():
			if L._encode(s.tail[i]) != L._encode(_s.tail[i]): return fail("live_history_conflict")
	_s = L._canonical(s)  # _canonical 自己新建整份结构，不必先深拷贝一份
	_v = L._canonical(r.view)
	# 2026-11-15 剩下的卡顿：rebuild 刚把同一份规整过的状态整份编码过（长度就是 L._encode(_s) 的长度），直接记下；
	# 原来留成 -1，读档、醒来后第一次记经验时 adopt_trusted 再整份编码一遍量长度（第 278 天的存档约 4 毫秒）。
	_trusted_chars = _rebuilt_chars
	return {"ok": true}
func load_json(raw: String) -> Dictionary:
	if raw.length() > 4000000: return fail("save_too_large")
	var j = JSON.new()
	if j.parse(raw) != OK: return fail("invalid_json")
	return load_v2_snapshot(j.data)
func import_v1(s: Variant) -> Dictionary:
	if _s.is_empty() or _s.revision != 0: return fail("fresh_instance_required")
	if not s is Dictionary or not s.get("journal") is Array: return fail("invalid_legacy")
	for t in s.journal:
		if not exact(t, ["event", "facts"]) or not safe_event(t.event, t.facts): return fail("invalid_legacy")
	var r = _rules.rebuild(s)
	if not r.ok: return r
	var c = snapshot()
	c.committed_seq = s.journal.size()
	c.revision = c.committed_seq + 1
	c.checkpoint = make_checkpoint(c.committed_seq, 1, r.view)
	return load_v2_snapshot(c)
func valid_view(v: Variant) -> bool:
	if not exact(v, _rules.initial_view().keys()) or not L._integer(v.day, 0, Rules.MAX_DAY) or not v.normal_ending is bool or not v.hidden_ending is bool or not L._integer(v.restored_day, -1, Rules.MAX_DAY): return false
	for f in ["xp", "talents", "catalog", "quests", "daily_rolls", "diary", "pages", "regions"]:
		if not v[f] is Dictionary: return false
	var cfg = _rules._config
	for skill in v.xp:
		if not cfg.skills.has(skill) or not L._integer(v.xp[skill], 1, int(cfg.skills[skill].thresholds[9])): return false
	for key in v.talents:
		var parts = key.split(":")
		if parts.size() != 2 or not cfg.skills.has(parts[0]) or not parts[1] in ["5", "10"] or not v.talents[key] is String: return false
		if not v.talents[key] in cfg.skills[parts[0]].talents[parts[1]] or _rules.level(parts[0], v) < int(parts[1]): return false
	for id in v.catalog:
		var r = v.catalog[id]
		if not cfg.catalog.has(id) or not exact(r, ["count", "best", "records"]) or not L._integer(r.count, 1) or not L._integer(r.best) or not L._integer(r.records, 0, int(r.count)): return false
		if (r.best == 0) != (r.records == 0) or r.records > r.best: return false
	var collections = {}
	var active_commissions = 0
	for instance in v.quests:
		var q = v.quests[instance]
		if not L._id(instance) or not exact(q, ["id", "deadline", "delivered", "claimed"]) or not q.id is String or not cfg.quests.has(q.id) or not L._integer(q.deadline, 1, Rules.MAX_DAY) or not q.delivered is Dictionary or not q.claimed is bool: return false
		var def = cfg.quests[q.id]
		if def.kind == "commission" and not q.claimed and v.day <= q.deadline:
			active_commissions += 1
			if active_commissions > 3: return false
		var accepted = int(q.deadline - def.days)
		if accepted < 1 or accepted > v.day: return false
		if def.kind == "collection":
			if collections.has(q.id): return false
			collections[q.id] = true
		if def.kind == "daily" and (instance != "daily:" + str(accepted) or v.daily_rolls.get(str(accepted)) != q.id): return false
		for item in q.delivered:
			if not def.needs.has(item) or not L._integer(q.delivered[item], 1, int(def.needs[item])): return false
		if q.claimed:
			for item in def.needs:
				if q.delivered.get(item, 0) != def.needs[item]: return false
	for day in v.daily_rolls:
		if not day_key(day, int(v.day)) or int(day) < 2 or not v.daily_rolls[day] is String: return false
		var id = v.daily_rolls[day]
		if id != "":
			if not cfg.quests.has(id) or cfg.quests[id].kind != "daily" or not v.quests.has("daily:" + day) or v.quests["daily:" + day].id != id: return false
	for day in v.diary:
		if not day_key(day, int(v.day)) or not v.diary[day] is Dictionary or v.diary[day].is_empty(): return false
		for id in v.diary[day]:
			var entry = v.diary[day][id]
			if not exact(entry, ["id", "category", "score", "template"]) or not L._id(entry.id) or entry.id != id or not L._id(entry.category) or not L._integer(entry.score, 0, 1000000) or not entry.template is String or not cfg.templates.has(entry.template): return false
	for day in v.pages:
		if not day_key(day, int(v.day)) or not v.pages[day] is Array: return false
		# 一年以前、候选条目已去掉的页按页本身核对（progression_domain.DIARY_KEEP_DAYS，2026-11-11）。
		if not v.diary.has(day) and int(day) <= int(v.day) - Rules.DIARY_KEEP_DAYS:
			if not _rules.valid_archived_page(v.pages[day]): return false
			continue
		var base = _rules.initial_view()
		# Each archived page depends only on that day's already-validated entries.
		# Keep validating every day/page; avoid copying unrelated diary history for
		# each close_diary projection (apply_event makes its own defensive copy).
		if v.diary.has(day): base.diary = {day: v.diary[day]}
		var closed = _rules.apply_event(base, {"event_id": "validate", "action": "close_diary", "day": int(day)}, {})
		if not closed.ok or L._encode(closed.view.pages[day]) != L._encode(v.pages[day]): return false
	var max_restore = -1
	for id in v.regions:
		var region = {}
		for r in cfg.regions:
			if r.id == id: region = r
		if region.is_empty() or not L._integer(v.regions[id], 1, int(v.day)): return false
		for dep in region.requires:
			if not v.regions.has(dep) or v.regions[dep] > v.regions[id]: return false
		max_restore = maxi(max_restore, int(v.regions[id]))
	if v.regions.size() == 11:
		if v.restored_day != max_restore: return false
	elif v.restored_day != -1: return false
	if v.normal_ending and (v.regions.size() != 11 or v.day <= v.restored_day): return false
	if v.hidden_ending and not v.normal_ending: return false
	if v.day == 0 and v != _rules.initial_view(): return false
	return true
func day_key(key: String, maximum: int) -> bool:
	return key.is_valid_int() and str(int(key)) == key and int(key) >= 1 and int(key) <= maximum
