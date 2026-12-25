extends SceneTree
const Progression = preload("res://core/progression_domain.gd")
const CP = preload("res://core/progression_checkpoint.gd")
const L = preload("res://core/inventory_ledger.gd")
var checks = 0
var failures = 0
var max_tail = 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ", label)
func fixture() -> Dictionary:
	# Mechanics-only task/talent/template fixture. NOT final narrative or balance.
	var cfg = {"items": ["wood", "stone", "fiber", "quartz", "amber", "limestone", "moonstone"], "facts": ["trial_depth", "chronicle_complete", "at_altar", "test_victories"], "skills": {}, "catalog": {"test_fish": "fish", "test_bug": "insect"}, "quests": {}, "regions": [], "hidden": {"chronicle_complete": 1, "at_altar": 1}, "templates": {"quiet": "测试平淡模板", "test_a": "测试事件模板A", "test_b": "测试事件模板B"}}
	for id in Progression.SKILLS:
		cfg.skills[id] = {"thresholds": [100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200, 4000], "talents": {"5": ["test_a", "test_b"], "10": ["test_c", "test_d"]}}
	cfg.quests.test_order = {"kind": "seasonal", "days": 27, "needs": {"wood": 5}, "conditions": {}, "reward": {"money": 10, "items": {"stone": 1}}}
	cfg.quests.test_commission = {"kind": "commission", "days": 2, "needs": {}, "conditions": {"test_victories": 2}, "reward": {"money": 3}}
	cfg.quests.test_daily = {"kind": "daily", "days": 0, "needs": {}, "conditions": {}, "reward": {"money": 2}}
	# All ELEVEN source shrine costs/gates, with explicit fixture item-ID mapping.
	var gates = [0, 0, 0, 10, 0, 20, 0, 30, 0, 0, 50]
	for i in 11:
		var needs = {"wood": 20 + i * 8, "stone": 15 + i * 5, "fiber": 5 + i * 2}
		if i == 2: needs.quartz = 3
		if i == 3: needs.amber = 2
		if i == 4 or i == 6: needs.limestone = 10
		if i == 7: needs.moonstone = 1
		if i == 10:
			needs.amber = 5
			needs.moonstone = 2
		cfg.regions.append({"id": "ruin_%02d" % (i + 1), "requires": [] if i == 0 else ["ruin_%02d" % i], "cost": {"money": 100 + i * 150, "items": needs}, "trial_depth": gates[i]})
	return JSON.parse_string(JSON.stringify(cfg))
func event(id: String, action: String, data: Dictionary = {}, day: int = 1) -> Dictionary:
	var e = {"event_id": id, "action": action, "day": day}
	e.merge(data)
	return e
func fresh(config: Dictionary = fixture()) -> RefCounted:
	var p = CP.new()
	var configured = p.configure(config, "save", 1, 4)
	check(configured.ok, "configure " + str(configured))
	return p
func env(p: RefCounted, e: Variant, seq: int = -1) -> Dictionary:
	return {"save_id": "save", "epoch": 1, "source": "host", "seq": p.snapshot().committed_seq + 1 if seq == -1 else seq, "parent": "ledger:request", "event": e}
func submit(p: RefCounted, e: Dictionary, facts: Dictionary = {}) -> Dictionary:
	if p.snapshot().tail.size() == 4:
		check(p.commit_checkpoint(p.snapshot().revision, p.snapshot().committed_seq).ok, "checkpoint")
	var r = p.adopt_plan(p.snapshot().revision, env(p, e), facts)
	max_tail = maxi(max_tail, p.snapshot().tail.size())
	return r
func reject(p: RefCounted, s: Variant, label: String) -> void:
	var before = p.save_json()
	check(not p.load_v2_snapshot(s).ok and p.save_json() == before, label)
func _initialize() -> void:
	var cfg = fixture()
	cfg.quests.collection = {"kind": "collection", "days": 27, "needs": {}, "conditions": {}, "reward": {"money": 1}}
	cfg = JSON.parse_string(JSON.stringify(cfg))
	var p = fresh(cfg)
	var v1 = Progression.new()
	check(v1.configure(cfg).ok, "v1 configure")
	var events = [event("xp", "xp", {"skill": "farming", "amount": 4000}), event("talent", "talent", {"skill": "farming", "tier": "5", "choice": "test_a"}), event("talent10", "talent", {"skill": "farming", "tier": "10", "choice": "test_c"}), event("order", "accept", {"id": "test_order", "instance": "o1"}), event("deliver", "deliver", {"instance": "o1", "item": "wood", "quantity": 5}), event("claim", "claim", {"instance": "o1"}), event("collection", "accept", {"id": "collection", "instance": "once"}), event("collection_claim", "claim", {"instance": "once"}), event("diary", "diary", {"id": "fishing", "category": "fish", "score": 100, "template": "test_a"}), event("close", "close_diary")]
	for e in events:
		check(submit(p, e).ok, "v2 event " + e.event_id)
		var r = v1.plan(e)
		check(r.ok and v1.load_snapshot(r.candidate).ok, "v1 event")
	check(p.view() == v1.view(), "v1 equivalent")
	var imported = fresh(cfg)
	var old = v1.save_json()
	check(imported.import_v1(v1.snapshot()).ok and imported.view() == v1.view() and v1.save_json() == old, "explicit readonly v1 import equivalent")
	check(not v1.load_snapshot(p.snapshot()).ok, "v1 rejects v2")
	for e in [event("again", "claim", {"instance": "o1"}), event("again", "accept", {"id": "collection", "instance": "twice"}), event("again", "close_diary"), event("again", "talent", {"skill": "farming", "tier": "5", "choice": "test_b"})]:
		var before = p.save_json()
		check(not p.plan_sequenced(p.snapshot().revision, env(p, e)).ok and before == p.save_json(), "one time rule preserved")
	for i in 11:
		check(submit(p, event("restore%d" % i, "restore", {"id": "ruin_%02d" % (i+1)}), {"trial_depth": 100}).ok, "restore")
	check(submit(p, event("morning", "day", {}, 2)).ok and p.view().normal_ending, "next morning normal")
	check(submit(p, event("hidden", "hidden", {}, 2), {"chronicle_complete": 1, "at_altar": 1}).ok and p.view().hidden_ending, "hidden ending")
	check(submit(p, event("roll", "daily_roll", {"id": "test_daily"}, 2)).ok, "daily roll")
	check(submit(p, event("dailyclaim", "claim", {"instance": "daily:2"}, 2)).ok, "daily claim")
	# Real XP + tasks + diary across >2048 old default cap. No limit increase.
	for i in 2100:
		var e = event("long%d" % i, "xp", {"skill": "fishing", "amount": 1}, 2)
		check(submit(p, e).ok and p.snapshot().tail.size() <= 4, "long real xp %d" % i)
	check(p.view().xp.fishing == 2100 and p.view().quests.o1.claimed and p.view().pages["1"].size() == 1 and p.view().hidden_ending, "long view facts retained")
	var loaded = fresh(cfg)
	check(loaded.load_json(p.save_json()).ok and loaded.view() == p.view(), "long JSON restore")
	var retired = env(p, events[0], 1)
	var before = p.save_json()
	check(p.plan_sequenced(0, retired).error == "request_retired" and p.save_json() == before, "retired no rewards")
	var last = p.snapshot().tail.back()
	check(p.plan_sequenced(0, last.envelope, last.facts).replayed, "recent replay stale CAS")
	last.envelope.event.amount = 99
	check(p.plan_sequenced(0, last.envelope, last.facts).error == "sequence_conflict", "recent conflict")
	check(not p.commit_checkpoint(0, p.snapshot().committed_seq).ok and p.save_json() == before, "checkpoint CAS atomic")
	var preview = p.prepare_checkpoint(p.snapshot().revision, p.snapshot().committed_seq)
	check(preview.ok and p.save_json() == before, "checkpoint preview pure")
	preview.candidate.checkpoint.view.xp.fishing = 999
	check(p.commit_checkpoint(p.snapshot().revision, p.snapshot().committed_seq).ok and p.view().xp.fishing == 2100, "caller candidate ignored")
	var bad = p.snapshot()
	bad.checkpoint.view.xp.fishing = "bad"
	bad.checkpoint = p.make_checkpoint(bad.checkpoint.through_seq, bad.checkpoint.generation, bad.checkpoint.view)
	reject(fresh(cfg), bad, "bad checkpoint view with recomputed digest")
	for value in [null, 3, [], "bad", true]:
		bad = p.snapshot()
		bad.checkpoint.view = value
		reject(fresh(cfg), bad, "heterogeneous view")
		var e = event("bad", "restore", {"id": value}, 2)
		check(not p.plan_sequenced(p.snapshot().revision, env(p, e)).ok, "typed restore operand")
	bad = p.snapshot()
	bad.config_hash = "wrong"
	reject(fresh(cfg), bad, "config binding")
	bad = p.snapshot()
	bad.epoch = 2
	reject(fresh(cfg), bad, "epoch binding")
	check(submit(p, event("tail", "xp", {"skill": "fishing", "amount": 1}, 2)).ok, "tail seed")
	bad = p.snapshot()
	bad.tail[0].envelope.seq += 1
	reject(fresh(cfg), bad, "tail sequence hole")
	# Candidate is not adopted when external ledger fails payment.
	check(submit(p, event("order2", "accept", {"id": "test_order", "instance": "o2"}, 2)).ok, "second order")
	before = p.save_json()
	var delivery = env(p, event("pay", "deliver", {"instance": "o2", "item": "wood", "quantity": 5}, 2))
	var planned = p.plan_sequenced(p.snapshot().revision, delivery)
	var ledger = L.new()
	check(ledger.configure({"wood": {"stack_max": 99}}).ok, "ledger setup")
	check(planned.ok and not ledger.commit(0, "pay", planned.cost, planned.reward, {"progress": planned.candidate}).ok and p.save_json() == before, "failed ledger leaves seq watermark view untouched")
	check(ledger.commit(0, "seed", {}, {"items": [{"id": "wood", "quantity": 5}]}).ok, "fix funds")
	check(ledger.commit(1, "pay", planned.cost, planned.reward, {"progress": planned.candidate}).ok and p.adopt_plan(p.snapshot().revision, delivery).ok, "same envelope succeeds once after repair")
	# New gameplay after old v1 capacity remains functional, not only old state readable.
	check(submit(p, event("lateclaim", "claim", {"instance": "o2"}, 2)).ok, "late quest reward")
	check(submit(p, event("latediary", "diary", {"id": "late", "category": "skill", "score": 1, "template": "test_b"}, 2)).ok, "late diary candidate")
	check(submit(p, event("lateclose", "close_diary", {}, 2)).ok, "late diary page")
	check(p.commit_checkpoint(p.snapshot().revision, p.snapshot().committed_seq).ok, "late facts checkpoint")
	var late = fresh(cfg)
	check(late.load_json(p.save_json()).ok and late.view() == p.view() and late.view().quests.o2.claimed and late.view().pages["2"][0].id == "late", "late gameplay persisted")
	for field in ["xp", "talents", "catalog", "quests", "diary", "pages", "regions"]:
		bad = p.snapshot()
		bad.checkpoint.view[field] = []
		bad.checkpoint = p.make_checkpoint(bad.checkpoint.through_seq, bad.checkpoint.generation, bad.checkpoint.view)
		reject(fresh(cfg), bad, "heterogeneous " + field)
	bad = p.snapshot()
	bad.checkpoint.view.quests.o1.delivered.wood = 4
	bad.checkpoint = p.make_checkpoint(bad.checkpoint.through_seq, bad.checkpoint.generation, bad.checkpoint.view)
	reject(fresh(cfg), bad, "claimed must be delivered")
	bad = p.snapshot()
	bad.checkpoint.view.pages["2"][0].template = "quiet"
	bad.checkpoint = p.make_checkpoint(bad.checkpoint.through_seq, bad.checkpoint.generation, bad.checkpoint.view)
	reject(fresh(cfg), bad, "page must match retained diary selection")
	before = p.save_json()
	for field in ["epoch", "source", "save_id", "seq"]:
		var wrong = env(p, event("invalid", "day", {}, 2))
		wrong[field] = {"epoch": 2, "source": "client", "save_id": "foreign", "seq": p.snapshot().committed_seq + 2}[field]
		check(not p.plan_sequenced(p.snapshot().revision, wrong).ok and p.save_json() == before, "invalid identity atomic " + field)
	var wrong = env(p, event("invalid", "day", {}, 2))
	wrong.epoch = 0
	check(not p.plan_sequenced(p.snapshot().revision, wrong).ok, "epoch lower bound")
	check(not p.load_json("{bad json").ok and p.save_json() == before, "invalid JSON atomic")
	bad = p.snapshot()
	bad.checkpoint.view = p._rules.initial_view()
	bad.checkpoint = p.make_checkpoint(bad.checkpoint.through_seq, bad.checkpoint.generation, bad.checkpoint.view)
	reject(fresh(cfg), bad, "nonzero checkpoint must reflect positive day")
	bad = p.snapshot()
	for index in 4:
		bad.checkpoint.view.quests["commission%d" % index] = {"id": "test_commission", "deadline": 4, "delivered": {}, "claimed": false}
	bad.checkpoint = p.make_checkpoint(bad.checkpoint.through_seq, bad.checkpoint.generation, bad.checkpoint.view)
	reject(fresh(cfg), bad, "active commission limit checkpoint")
	for e in [event("no_reroll", "daily_roll", {"id": "test_daily"}, 2), event("no_reclaim", "claim", {"instance": "daily:2"}, 2), event("no_reuse", "accept", {"id": "test_order", "instance": "o1"}, 2), event("no_talent10", "talent", {"skill": "farming", "tier": "10", "choice": "test_d"}, 2)]:
		check(not p.plan_sequenced(p.snapshot().revision, env(p, e)).ok, "post checkpoint irreversible " + e.event_id)
	var ep = CP.new()
	check(ep.configure(cfg, "save", 2, 4).ok, "new epoch instance")
	check(ep.plan_sequenced(0, env(ep, event("epoch", "day"))).error == "epoch_retired", "past positive epoch retired")
	check(not p.plan_sequenced(p.snapshot().revision, event("legacy", "day", {}, 2)).ok, "legacy interface envelope rejected")
	for value in [null, true, "1", [], {}, 1.5, -1]:
		check(not CP.new().configure(cfg, "save", value, 4).ok, "strict config epoch type")
		check(not CP.new().configure(cfg, "save", 1, value).ok, "strict config window type")
	var timed = fresh(cfg)
	var start = Time.get_ticks_usec()
	var timing_result = timed.load_json(p.save_json())
	var elapsed = Time.get_ticks_usec() - start
	check(timing_result.ok and max_tail == 4, "bounded tail final restore")
	print("Checkpoint metrics: seq=", p.snapshot().committed_seq, " generations=", p.snapshot().checkpoint.generation, " max_tail=", max_tail, " save_chars=", p.save_json().length(), " reload_usec=", elapsed)
	test_diary_archive()
	print("Progression checkpoint: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

## 越玩越慢（2026-11-11 主管定）：日记一年以前的条目压缩存——合页时把 112 天以前那些天的候选条目去掉，只留当天合好的页；
## 页一页不少，读档核对照样通过；一年以前的页没有候选条目时按页本身的规则核对（最多两条、类别不同、按分数排）。
func test_diary_archive() -> void:
	var p = fresh()
	var days := 130
	for d in range(1, days + 1):
		check(submit(p, event("diary_a%d" % d, "diary", {"id": "skill", "category": "skill", "score": 10 + d % 7, "template": "test_a"}, d)).ok, "diary a %d" % d)
		check(submit(p, event("diary_b%d" % d, "diary", {"id": "fish", "category": "fish", "score": 5, "template": "test_b"}, d)).ok, "diary b %d" % d)
		check(submit(p, event("diary_c%d" % d, "diary", {"id": "other", "category": "skill", "score": 1, "template": "test_b"}, d)).ok, "diary c %d" % d)
		check(submit(p, event("close%d" % d, "close_diary", {}, d)).ok, "close diary %d" % d)
		check(submit(p, event("morning%d" % d, "day", {}, d + 1)).ok, "next morning %d" % d)
	var v = p.view()
	var oldest := days + 1
	for key in v.diary: oldest = mini(oldest, int(key))
	check(v.diary.size() <= Progression.DIARY_KEEP_DAYS and oldest > days - Progression.DIARY_KEEP_DAYS, "only the last year's diary candidates are kept: %d days, oldest day %d" % [v.diary.size(), oldest])
	check(v.pages.size() == days and v.pages["1"].size() == 2 and v.pages["1"][0].id == "skill" and v.pages["1"][1].id == "fish", "every day's page stays, the oldest one intact")
	var again = fresh()
	check(again.load_json(p.save_json()).ok and again.view() == v, "the archived diary reloads through full validation")
	# 一年以前的页被改坏（同类两条）照样读不进；对照：只重算检查点摘要、不改页的能读。
	var doc = JSON.parse_string(p.save_json())
	var control = fresh()
	check(control.load_json(JSON.stringify(redigest(doc))).ok, "control: a re-digested untouched checkpoint loads")
	doc.checkpoint.view.pages["1"] = [{"id": "skill", "category": "skill", "score": 13, "template": "test_a"}, {"id": "other", "category": "skill", "score": 1, "template": "test_b"}]
	var tampered = fresh()
	check(not tampered.load_json(JSON.stringify(redigest(doc))).ok, "an archived page with two entries of one category is refused")

## 测试夹具：改过检查点视图后照 make_checkpoint 重算摘要（只为测视图本身的核对）。
func redigest(doc: Dictionary) -> Dictionary:
	var c: Dictionary = doc.checkpoint
	c.erase("digest")
	c["digest"] = L._encode(c).sha256_text()
	return doc
