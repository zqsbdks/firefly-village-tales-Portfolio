extends RefCounted
## Trusted-local-host adapter. Pure plans only; never owns/pays a live ledger.
## UI commands call plan_intent; ONLY successful host outcomes call plan_observation.
const Checkpoint = preload("../core/progression_checkpoint.gd")
const Rules = preload("../core/progression_domain.gd")
const L = preload("../core/inventory_ledger.gd")
const VERSION = 1
## 做事给的技能经验在 config/balance.json 的 SKILLS 一节（2026-11-15 规则表统一），这里只按表算。
const RuleTables = preload("rule_tables.gd")
const FACTS = ["trial_depth", "chronicle_complete", "at_altar", "battle_wins", "fish_species", "insect_species"]
const CHAPTERS = ["weather", "festivals", "footprints", "friendship", "underground"]
var _config: Dictionary = {}
var _save_id = ""
var _window = 32
var _hash = ""

static func _fail(code: String) -> Dictionary:
	return {"ok": false, "error": code, "applied_now": false}
static func _exact(v: Variant, fields: Array) -> bool:
	return v is Dictionary and v.size() == fields.size() and L._keys(v, fields)

func configure(config: Variant, save_id: Variant, window: Variant = 32) -> Dictionary:
	if not _config.is_empty(): return _fail("already_configured")
	if not config is Dictionary or not config.size() in [3,4] or not L._keys(config,["rules","species","diary_templates","mutation_templates"]) or not L._json_safe(config): return _fail("invalid_bridge_config")
	for required in ["rules","species","diary_templates"]:
		if not config.has(required): return _fail("invalid_bridge_config")
	var p = Checkpoint.new()
	var r = p.configure(config.rules, save_id, 1, window)
	if not r.ok: return r
	for key in config.rules.facts:
		if not key in FACTS: return _fail("unsupported_fact_source")
	if not config.species is Dictionary or not config.diary_templates is Dictionary or not L._keys(config.diary_templates, ["harvest", "fish", "insect", "repair", "animal"]): return _fail("invalid_bridge_policy")
	for category in ["harvest", "fish", "insect", "repair"]:
		if not config.diary_templates.has(category): return _fail("invalid_bridge_policy")
	for id in config.species:
		var s = config.species[id]
		if not _exact(s, ["category", "rank"]) or not s.category in ["fish", "insect"] or not L._integer(s.rank, 1, 5): return _fail("invalid_species_policy")
		if config.rules.catalog.get(id) != s.category: return _fail("species_catalog_mismatch")
	for template in config.diary_templates.values():
		if not template is String or not config.rules.templates.has(template): return _fail("unknown_diary_template")
	if config.has("mutation_templates"):
		if not config.mutation_templates is Dictionary or config.mutation_templates.size()>1000: return _fail("invalid_mutation_templates")
		var used={}
		for id in config.mutation_templates:
			var rule=config.mutation_templates[id]
			if not id is String or config.rules.catalog.get(id)!="crop" or not id in config.rules.items or not _exact(rule,["quality","template"]): return _fail("invalid_mutation_templates")
			if not L._integer(rule.quality,0,3) or not rule.template is String or not config.rules.templates.has(rule.template) or rule.template in config.diary_templates.values() or used.has(rule.template): return _fail("invalid_mutation_templates")
			used[rule.template]=true
	# Missing optional policy stays missing: fixed old profiles retain exact hashes.
	_config = L._canonical(config.duplicate(true))
	_save_id = save_id
	_window = int(window)
	_hash = L._encode(_config).sha256_text()
	return {"ok": true}

func initial_snapshot() -> Dictionary:
	if _config.is_empty(): return {}
	var p = Checkpoint.new()
	p.configure(_config.rules, _save_id, 1, _window)
	return _wrap(p.snapshot(), 0)

## 换委托表时清掉已经退役的告示板委托。保留事件序号、父命令和其余进度，读档随后仍完整核对。
func migrate_board_requests(saved: Dictionary, legacy_indices: bool = false) -> void:
	var progress = saved.get("progress")
	if not progress is Dictionary: return
	var checkpoint = progress.get("checkpoint")
	if not checkpoint is Dictionary or not checkpoint.get("view") is Dictionary or not checkpoint.view.get("quests") is Dictionary or not progress.get("tail") is Array: return
	var dropped := {}
	var quests: Dictionary = checkpoint.view.quests
	var retired := func(id):
		if not id is String or not id.begins_with("board_"): return false
		return not _config.rules.quests.has(id) or (legacy_indices and id.get_slice_count("_") in [4,5] and id.get_slice("_",1).is_valid_int())
	for instance in quests:
		if quests[instance] is Dictionary and retired.call(quests[instance].get("id")): dropped[instance] = true
	if not dropped.is_empty():
		var copy: Dictionary = checkpoint.duplicate(false)
		copy.erase("digest")
		if L._encode(copy).sha256_text() != checkpoint.get("digest"): return
		for instance in dropped: quests.erase(instance)
		copy.view = checkpoint.view
		checkpoint.digest = L._encode(copy).sha256_text()
	for entry in progress.tail:
		if not entry is Dictionary or not entry.get("envelope") is Dictionary or not entry.envelope.get("event") is Dictionary: continue
		var event: Dictionary = entry.envelope.event
		var action = event.get("action")
		if action == "accept" and retired.call(event.get("id")) and event.get("instance") is String:
			dropped[event.instance] = true
		if action in ["accept","deliver","claim"] and dropped.has(event.get("instance")):
			# 旧委托已付出的物品和收到的报酬留在总账本。这里用当天的日历事件保留进度序号。
			entry.envelope.event = {"action":"day","day":event.get("day"),"event_id":event.get("event_id")}
			entry.cost = {"money":0,"items":[]}
			entry.reward = {"money":0,"items":[]}
	saved.config_hash = _hash
	progress.config_hash = initial_snapshot().progress.config_hash
## 认同一份进度用：父命令号、版本、序号、尾巴长度（数字按整数比，存档里读回的浮点数也一样）。
static func _ident(saved: Variant) -> Array:
	if not saved is Dictionary or not saved.get("progress") is Dictionary or not saved.progress.get("tail") is Array: return []
	var pr: Dictionary = saved.progress
	return [int(saved.get("last_parent_seq", -1)), int(pr.get("revision", -1)), int(pr.get("committed_seq", -1)), pr.tail.size(), str(saved.get("save_id", "")), str(saved.get("config_hash", ""))]
func _wrap(progress: Dictionary, parent_seq: int) -> Dictionary:
	return {"version": VERSION, "config_hash": _hash, "save_id": _save_id, "last_parent_seq": parent_seq, "progress": progress.duplicate(true)}
## verified_by：只有 _finish 的末尾自检会传，是刚核对过这同一份候选的那个实例；读回的字节和它核对过的完全相同时不重复整份核对。
func _load(saved: Variant, verified_by: RefCounted = null) -> Dictionary:
	if _config.is_empty(): return _fail("not_configured")
	if not _exact(saved, ["version", "config_hash", "save_id", "last_parent_seq", "progress"]) or not L._json_safe(saved): return _fail("invalid_bridge_snapshot")
	if not L._integer(saved.version, VERSION, VERSION) or not saved.config_hash is String or not saved.save_id is String or saved.config_hash != _hash or saved.save_id != _save_id: return _fail("bridge_identity_mismatch")
	if not L._integer(saved.last_parent_seq): return _fail("invalid_parent_sequence")
	var p = Checkpoint.new()
	var r = p.configure(_config.rules, _save_id, 1, _window)
	if not r.ok: return r
	if verified_by != null: p.share_verified(verified_by)
	r = p.load_v2_snapshot(saved.progress, verified_by != null)
	if not r.ok: return r
	if (saved.last_parent_seq == 0) != (p.snapshot().committed_seq == 0): return _fail("bridge_sequence_mismatch")
	# Every retained domain event is bound to a host command, never a client ID.
	var previous = 0
	for entry in p.snapshot().tail:
		var parent = entry.envelope.parent
		if not parent.begins_with("host:") or not parent.substr(5).is_valid_int(): return _fail("invalid_parent_link")
		var seq = int(parent.substr(5))
		if parent != "host:%d" % seq or seq < maxi(1, previous) or seq > saved.last_parent_seq: return _fail("invalid_parent_link")
		previous = seq
	if saved.last_parent_seq > 0 and previous == 0: return _fail("missing_parent_tail")
	if previous > 0 and previous != saved.last_parent_seq: return _fail("parent_tail_mismatch")
	return {"ok": true, "progress": p}
func inspect(saved: Variant) -> Dictionary:
	var loaded = _load(saved)
	if not loaded.ok: return loaded
	# 2026-11-15 存档越大越慢：读档时这里已经把整份进度完整核对、读进来了；留给下一次计划认同一份就接着用（见 _begin），
	# 读档后第一次记经验不必再完整读一遍（第 277 天的存档约 50 毫秒）。只有这个实例拿着它，用一次就清掉。
	_next_loaded = {"ident": _ident(saved), "progress": loaded.progress}
	var v = loaded.progress.view()
	var levels = {}
	for skill in Rules.SKILLS:
		levels[skill] = 0
		for threshold in _config.rules.skills[skill].thresholds:
			if v.xp.get(skill, 0) >= threshold: levels[skill] += 1
	return {"ok": true, "view": v, "levels": levels}

# This is a projection of authoritative host domains, NOT client args or arbitrary
# facts. Missing unavailable systems stay locked. It is validation, not attestation.
func _facts(host: Variant, view: Dictionary) -> Dictionary:
	if not host is Dictionary or not L._keys(host, ["day", "trial", "chronicle", "location", "battle"]) or not L._integer(host.get("day"), 1, Rules.MAX_DAY): return _fail("invalid_host_context")
	var facts = {"trial_depth": 0, "chronicle_complete": 0, "at_altar": 0, "battle_wins": 0, "fish_species": 0, "insect_species": 0}
	if host.has("trial"):
		if not _exact(host.trial, ["max_depth"]) or not L._integer(host.trial.max_depth, 0, 100): return _fail("invalid_trial_facts")
		facts.trial_depth = int(host.trial.max_depth)
	if host.has("chronicle"):
		if not _exact(host.chronicle, ["completed_chapters"]) or not host.chronicle.completed_chapters is Array: return _fail("invalid_chronicle_facts")
		var seen = {}
		for id in host.chronicle.completed_chapters:
			if not id is String or not id in CHAPTERS or seen.has(id): return _fail("invalid_chronicle_facts")
			seen[id] = true
		facts.chronicle_complete = int(seen.size() == CHAPTERS.size())
	if host.has("location"):
		if not _exact(host.location, ["map", "spot"]) or not L._id(host.location.map) or not L._id(host.location.spot): return _fail("invalid_location_facts")
		facts.at_altar = int(host.location.map == "temple" and host.location.spot == "altar")
	if host.has("battle"):
		if not _exact(host.battle, ["wins"]) or not L._integer(host.battle.wins): return _fail("invalid_battle_facts")
		facts.battle_wins = int(host.battle.wins)
	for id in view.catalog:
		var category = _config.rules.catalog[id]
		if category == "fish": facts.fish_species += 1
		if category == "insect": facts.insect_species += 1
	var registered = {}
	for key in _config.rules.facts: registered[key] = facts[key]
	return {"ok": true, "facts": registered}

## 上一次计划末尾自检时从存档文本重新读出来的进度（2026-11-07 卡顿修复）：下一次计划的存档就是它时直接拿来用，
## 省一次从头读取；拿走就清掉，不会两处共用同一个对象。
var _next_loaded = {}
func _begin(saved: Variant, parent_seq: Variant, host: Variant) -> Dictionary:
	var loaded = {}
	# 白天轻量记账（2026-11-14 卡顿第一档）：上一条命令刚由这个实例计划、采用过的进度，会话原样存回来又交给这里；
	# 按“父命令号、版本、序号、尾巴长度”认出是同一份就接着用内存里的进度对象，不再整份编码比对、重新加载核对。
	# 别的来路（读档、失败后旧的那份、别处改过）认不出来，照旧完整加载核对。
	if not _next_loaded.is_empty() and _ident(saved) == _next_loaded.ident:
		loaded = {"ok": true, "progress": _next_loaded.progress}
	else:
		loaded = _load(saved)
	_next_loaded = {}
	if not loaded.ok: return loaded
	if not L._integer(parent_seq, 1): return _fail("invalid_parent_sequence")
	# Recent retries belong to GameSession receipts. Never replan them as new awards.
	if parent_seq <= saved.last_parent_seq: return _fail("parent_request_already_applied")
	# 只读看视图（2026-11-15：原来 view() 每次整份复制视图，一次计划复制两三遍，日记越多越慢）。
	var facts = _facts(host, loaded.progress.peek_view())
	if not facts.ok: return facts
	if host.day < loaded.progress.peek_view().day: return _fail("host_day_rollback")
	return {"ok": true, "progress": loaded.progress, "facts": facts.facts}

func plan_intent(saved: Variant, parent_seq: Variant, intent: Variant, host: Variant) -> Dictionary:
	var context = _begin(saved, parent_seq, host)
	if not context.ok: return context
	if not intent is Dictionary or not intent.get("action") is String: return _fail("invalid_intent")
	var fields = {"quest_accept": ["id"], "quest_deliver": ["instance", "item", "quantity"], "quest_claim": ["instance"], "choose_talent": ["skill", "tier", "choice"], "temple_repair": ["id"], "visit_altar": []}
	if not fields.has(intent.action) or not _exact(intent, ["action"] + fields[intent.action]): return _fail("invalid_intent_fields")
	var data = intent.duplicate(true)
	var events = []
	match intent.action:
		"quest_accept":
			data.action = "accept"
			data["instance"] = "quest:%d" % int(parent_seq)
		"quest_deliver": data.action = "deliver"
		"quest_claim": data.action = "claim"
		"choose_talent": data.action = "talent"
		"temple_repair": data.action = "restore"
		"visit_altar": data.action = "hidden"
	events.append(data)
	if intent.action == "temple_repair":
		events.append(_diary("repair", "repair:" + str(intent.id), 100))
	return _finish(context, parent_seq, int(host.day), events)

# 清单172～189的行动经验为开发定（用户 2026-11-09 授权）；矿洞、捕虫方法和历史传艺分支保持原样。
# Successful, host-validated outcomes ONLY. No economic rewards are accepted.
# Config owns rarity/difficulty; harvest quality/count come from the farm result.
func plan_observation(saved: Variant, parent_seq: Variant, kind: Variant, outcome: Variant, host: Variant) -> Dictionary:
	var context = _begin(saved, parent_seq, host)
	if not context.ok: return context
	if not kind is String or not outcome is Dictionary or not L._json_safe(outcome): return _fail("invalid_observation")
	var events = []
	# 繁殖成功 20 点养虫经验（档案 §22）。2026-11-09 去掉蜕变时开发定把蜕变的 15 挪到繁殖（35），2026-11-15 系统-07 照档案改回 20。
	var xp: Dictionary = RuleTables.balance().SKILLS
	var simple: Dictionary = xp.xp_actions
	if simple.has(kind):
		if not outcome.is_empty(): return _fail("invalid_observation_fields")
		events.append({"action": "xp", "skill": str(simple[kind][0]), "amount": int(simple[kind][1])})
		if kind == "animal_touch" and _config.diary_templates.has("animal"):
			events.append(_diary("animal", "animal_touch", 5))
	elif kind == "harvest" or kind == "orchard_harvest":
		if not _exact(outcome, ["id", "quality", "quantity", "mutated"]) or not outcome.id is String or _config.rules.catalog.get(outcome.id) != "crop" or not L._integer(outcome.quality, 0, 3) or not L._integer(outcome.quantity, 1, 1000) or not outcome.mutated is bool: return _fail("invalid_harvest_outcome")
		var amount = int(xp.xp_orchard_per_fruit) * int(outcome.quantity) if kind == "orchard_harvest" else int(xp.xp_harvest.base) + int(outcome.quality) * int(xp.xp_harvest.per_quality) + (int(xp.xp_harvest.mutated) if outcome.mutated else 0)
		events.append({"action": "xp", "skill": "farming", "amount": amount})
		events.append({"action": "catalog", "id": outcome.id, "size": 0})
		var note=_diary("harvest", "harvest:" + outcome.id, 50 if outcome.mutated else 10)
		if _config.has("mutation_templates"):
			var mapping=_config.mutation_templates
			if outcome.mutated:
				if kind!="harvest" or not mapping.has(outcome.id) or int(outcome.quality)!=int(mapping[outcome.id].quality) or int(outcome.quantity)!=1: return _fail("invalid_mutation_outcome")
				note.template=mapping[outcome.id].template
			elif mapping.has(outcome.id): return _fail("invalid_mutation_outcome")
		events.append(note)
	elif kind == "animal_collected":
		if not _exact(outcome, ["id", "touched"]) or not outcome.id is String or _config.rules.catalog.get(outcome.id) != "animal_product" or not outcome.touched is bool: return _fail("invalid_animal_outcome")
		events.append({"action": "xp", "skill": "ranching", "amount": int(xp.xp_animal_collected.base) + (int(xp.xp_animal_collected.touched) if outcome.touched else 0)})
		events.append({"action": "catalog", "id": outcome.id, "size": 0})
		if _config.diary_templates.has("animal"):
			events.append(_diary("animal", "animal:" + outcome.id, 10))
	elif kind == "fish_caught" or kind == "insect_caught":
		# 虫子带体长（0.1 毫米，用户 2026-11-09）：图鉴的最大纪录记体长；旧的事件没有体长。
		var expected = ["id", "size", "perfect"] if kind == "fish_caught" else ["id", "size"] if outcome.has("size") else ["id"]
		if not _exact(outcome, expected) or not outcome.id is String or not _config.species.has(outcome.id): return _fail("invalid_species_outcome")
		var category = "fish" if kind == "fish_caught" else "insect"
		var species = _config.species[outcome.id]
		if species.category != category: return _fail("species_category_mismatch")
		if category == "fish" and (not L._integer(outcome.size) or not outcome.perfect is bool): return _fail("invalid_fish_outcome")
		if category == "insect" and outcome.has("size") and not L._integer(outcome.size): return _fail("invalid_species_outcome")
		var first = not context.progress.peek_view().catalog.has(outcome.id)
		var rule: Dictionary = xp.xp_fish if category == "fish" else xp.xp_insect
		var amount = int(rule.base) + int(species.rank) * int(rule.per_star) + (int(rule.perfect) if category == "fish" and outcome.perfect else 0) + (int(rule.first) if category == "insect" and first else 0)
		events.append({"action": "xp", "skill": "fishing" if category == "fish" else "catching", "amount": amount})
		events.append({"action": "catalog", "id": outcome.id, "size": outcome.get("size", 0)})
		events.append(_diary(category, category + ":" + outcome.id, 40 if first else 10))
	elif kind == "insect_metamorphosed":
		# 成功蜕变统一在本事件发15养虫经验（开发定（用户 2026-11-09 授权）），外层事务重放不重复发奖。
		if not _exact(outcome, ["id"]) or not outcome.id is String or not _config.species.has(outcome.id) or _config.species[outcome.id].category != "insect": return _fail("invalid_species_outcome")
		events.append({"action": "catalog", "id": outcome.id, "size": 0})
		events.append({"action": "xp", "skill": "raising", "amount": int(xp.xp_metamorphosis)})
		events.append(_diary("insect", "metamorphosis:" + outcome.id, 10))
	elif kind == "day_started":
		if not outcome.is_empty(): return _fail("invalid_observation_fields")
		events.append({"action": "day"})
	elif kind == "day_closed":
		if not outcome.is_empty(): return _fail("invalid_observation_fields")
		events.append({"action": "close_diary"})
	elif kind == "daily_selected":
		# Selection is a host decision after eligibility/RNG. Core enforces once/day.
		if not _exact(outcome, ["id"]) or not outcome.id is String: return _fail("invalid_observation_fields")
		events.append({"action": "daily_roll", "id": outcome.id})
	else: return _fail("unknown_observation")
	return _finish(context, parent_seq, int(host.day), events)

# Sleep closes yesterday and opens today in ONE parent transaction. Caller also
# stages clock/farm changes in that transaction; failure adopts none of them.
func plan_sleep(saved: Variant, parent_seq: Variant, before: Variant, after: Variant) -> Dictionary:
	var context = _begin(saved, parent_seq, before)
	if not context.ok: return context
	var checked = _facts(after, context.progress.peek_view())
	if not checked.ok: return checked
	if after.day != before.day + 1: return _fail("invalid_sleep_day")
	return _finish(context, parent_seq, int(before.day), [{"action": "close_diary", "day": int(before.day)}, {"action": "day", "day": int(after.day)}])

func _diary(category: String, id: String, score: int) -> Dictionary:
	return {"action": "diary", "id": id, "category": category, "score": score, "template": _config.diary_templates[category]}
func _finish(context: Dictionary, parent_seq: int, day: int, events: Array) -> Dictionary:
	var p = context.progress
	var cost = {"money": 0, "items": []}
	var reward = {"money": 0, "items": []}
	# 2026-11-15 存档越大越慢：采用、结检查点走可信路径（progression_checkpoint.gd 的 adopt_trusted、commit_checkpoint_trusted，
	# 结果和原来逐值相同，不再每条事件把整份进度复制、编码、读回核对）；进度状态只读取用，不再每条事件整份复制两遍。
	for i in events.size():
		var s = p.peek_state()
		if s.tail.size() >= _window:
			var checkpoint = p.commit_checkpoint_trusted(s.revision)
			if not checkpoint.ok: return checkpoint
			s = p.peek_state()
		var e = events[i].duplicate(true)
		e["event_id"] = "host:%d:%d" % [parent_seq, i]
		e["day"] = e.get("day", day)
		var envelope = {"save_id": _save_id, "epoch": 1, "source": "host", "seq": s.committed_seq + 1, "parent": "host:%d" % parent_seq, "event": e}
		# 2026-11-10 越玩越慢修复：原来先计划一遍拿花费和奖励，采用时核心又从头计划一遍（每遍都要把整份进度拷贝、编码、核对）。
		# 采用本身就是按同样的输入重新计划，直接用它带回的花费和奖励；失败、重放的处理和原来一样。
		var adopted = p.adopt_trusted(s.revision, envelope, context.facts)
		if not adopted.ok: return adopted
		if adopted.replayed: return _fail("unexpected_domain_replay")
		for pair in [[cost, adopted.cost], [reward, adopted.reward]]:
			pair[0].money += int(pair[1].get("money", 0))
			pair[0].items.append_array(pair[1].get("items", []).duplicate(true))
	# 候选里的进度直接是 p 的状态（不复制）：p 的状态和视图只整份换、从不原地改（见 adopt_trusted），宿主拿去只读、规整后存进账本。
	var candidate = {"version": VERSION, "config_hash": _hash, "save_id": _save_id, "last_parent_seq": parent_seq, "progress": p.peek_state()}
	# 2026-11-14 卡顿第一档：不再把候选编码、读回、重新加载核对一遍（白天轻量记账；p 刚在 adopt_plan 里按规则采用过，
	# 读档时照旧完整核对）。下一条命令认出是这一份就直接接着用 p（见 _begin）。
	_next_loaded = {"ident": _ident(candidate), "progress": p}
	return {"ok": true, "applied_now": false, "candidate": candidate, "cost": cost, "reward": reward, "view": p.peek_view()}

static func sample_configuration() -> Dictionary:
	# SAMPLE ONLY: not a complete source import, final quests, narrative, or balance.
	var rules = {"items": ["turnip", "wood", "stone", "fiber", "quartz", "amber", "limestone", "moonstone"], "facts": FACTS.duplicate(), "skills": {}, "catalog": {"turnip": "crop", "sample_fish": "fish", "sample_insect": "insect"}, "quests": {}, "regions": [], "hidden": {"chronicle_complete": 1, "at_altar": 1}, "templates": {"quiet": "[示例] 平静的一天。", "sample_harvest": "[示例] 今天收获了作物。", "sample_fish": "[示例] 今天钓到了鱼。", "sample_insect": "[示例] 今天捉到了虫。", "sample_repair": "[示例] 修好了一处建筑。"}}
	for skill in Rules.SKILLS:
		rules.skills[skill] = {"thresholds": [100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200, 4000], "talents": {"5": ["sample_a", "sample_b"], "10": ["sample_c", "sample_d"]}}
	rules.quests.sample_delivery = {"kind": "commission", "days": 2, "needs": {"turnip": 2}, "conditions": {}, "reward": {"money": 20, "items": {"stone": 1}}}
	rules.quests.sample_collection = {"kind": "collection", "days": 336, "needs": {}, "conditions": {"fish_species": 1}, "reward": {"items": {"stone": 1}}}
	rules.quests.sample_daily = {"kind": "daily", "days": 0, "needs": {}, "conditions": {}, "reward": {"money": 2}}
	var gates = [0, 0, 0, 10, 0, 20, 0, 30, 0, 0, 50]
	for i in 11:
		# Sequence/gates reflect the source's provisional design; tiny costs are tests.
		rules.regions.append({"id": "temple_%02d" % (i + 1), "requires": [] if i == 0 else ["temple_%02d" % i], "cost": {"money": 1, "items": {"wood": 1}}, "trial_depth": gates[i]})
	return JSON.parse_string(JSON.stringify({"rules": rules, "species": {"sample_fish": {"category": "fish", "rank": 1}, "sample_insect": {"category": "insect", "rank": 1}}, "diary_templates": {"harvest": "sample_harvest", "fish": "sample_fish", "insect": "sample_insect", "repair": "sample_repair"}}))
