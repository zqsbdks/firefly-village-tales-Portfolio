extends SceneTree
const Bridge = preload("res://runtime/game_progression.gd")
const SessionLedger = preload("res://runtime/session_ledger.gd")
const L = preload("res://core/inventory_ledger.gd")
var checks = 0
var failures = 0
var bridge = Bridge.new()
var cfg = Bridge.sample_configuration()
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ", label)
func definitions() -> Dictionary:
	var result = {}
	for id in cfg.rules.items: result[id] = {"stack_max": 999}
	return result
func fresh(capacity: int = 10, items: Array = []) -> RefCounted:
	var ledger = SessionLedger.new()
	check(ledger.configure(definitions(), {"capacity": capacity, "money": 100}, "bridge-test").ok, "ledger configure")
	check(ledger.commit_sequence(0, 1, {}, {"items": items}, {"game": {"progression": bridge.initial_snapshot(), "other": {"revision": 0}}}).ok, "ledger initial domain")
	return ledger
func saved(ledger: RefCounted) -> Dictionary: return ledger.domain_snapshot("game").progression
func state(ledger: RefCounted) -> Dictionary: return bridge.inspect(saved(ledger)).view
func commit(ledger: RefCounted, plan: Dictionary, extra_reward: Dictionary = {}) -> Dictionary:
	if not plan.ok: return plan
	var domain = ledger.domain_snapshot("game")
	domain.progression = plan.candidate
	domain.other.revision += 1
	var reward = plan.reward.duplicate(true)
	reward.items.append_array(extra_reward.get("items", []))
	return ledger.commit_sequence(ledger.snapshot().revision, ledger.snapshot().committed_seq + 1, plan.cost, reward, {"game": domain})
func intent(ledger: RefCounted, value: Dictionary, host: Dictionary = {"day": 1}) -> Dictionary:
	return commit(ledger, bridge.plan_intent(saved(ledger), ledger.snapshot().committed_seq + 1, value, host))
func observe(ledger: RefCounted, kind: String, value: Dictionary = {}, host: Dictionary = {"day": 1}) -> Dictionary:
	return commit(ledger, bridge.plan_observation(saved(ledger), ledger.snapshot().committed_seq + 1, kind, value, host))
func _initialize() -> void:
	var configured = bridge.configure(cfg, "bridge-test", 8)
	check(configured.ok, "bridge configure " + str(configured))
	if not configured.ok:
		quit(1)
		return
	check(not bridge.configure(cfg, "bridge-test").ok, "bridge configure immutable")
	var bad_cfg = cfg.duplicate(true)
	bad_cfg.rules.facts.append("client_complete")
	check(not Bridge.new().configure(bad_cfg, "bad").ok, "unsupported fact source rejected")
	bad_cfg = cfg.duplicate(true)
	bad_cfg.species.sample_fish.rank = 6
	check(not Bridge.new().configure(bad_cfg, "bad").ok, "species rank bounded")
	var animal_cfg = Bridge.sample_configuration()
	animal_cfg.rules.catalog["egg"] = "animal_product"
	animal_cfg.rules.templates["sample_animal"] = "[示例] 今天照顾了动物。"
	animal_cfg.diary_templates["animal"] = "sample_animal"
	var animal_bridge = Bridge.new()
	check(animal_bridge.configure(animal_cfg, "animal-test", 2).ok, "optional animal policy")
	var animal_initial = animal_bridge.initial_snapshot()
	var animal = animal_bridge.plan_observation(animal_initial, 2, "animal_collected", {"id": "egg", "touched": true}, {"day": 1})
	check(animal.ok and animal.view.xp.ranching == 8 and animal.view.catalog.egg.count == 1 and animal.view.diary["1"].size() == 1, "combined animal collection touch XP catalog diary one parent")
	check(animal.candidate.progress.tail.size() <= 2 and animal.candidate.last_parent_seq == 2, "multi-event animal crosses checkpoint atomically")
	check(not animal_bridge.plan_observation(animal.candidate, 2, "animal_collected", {"id": "egg", "touched": true}, {"day": 1}).ok, "combined animal parent replay blocked")
	var animal_second = animal_bridge.plan_observation(animal.candidate, 3, "animal_collected", {"id": "egg", "touched": false}, {"day": 1})
	check(animal_second.ok and animal_second.view.xp.ranching == 13 and animal_second.view.catalog.egg.count == 2, "untouched animal collection adds only five XP")
	check(not animal_bridge.plan_observation(animal_initial, 2, "animal_collected", {"id": "turnip", "touched": true}, {"day": 1}).ok, "animal product category required")
	check(not animal_bridge.plan_observation(animal_initial, 2, "animal_collected", {"id": "egg", "touched": 1}, {"day": 1}).ok, "animal touched strictly boolean")
	check(not animal_bridge.plan_observation(animal_initial, 2, "animal_collected", {"id": "egg", "touched": false, "xp": 8}, {"day": 1}).ok, "animal XP not caller supplied")
	var touched = animal_bridge.plan_observation(animal_initial, 2, "animal_touch", {}, {"day": 1})
	check(touched.ok and touched.view.xp.ranching == 3 and touched.view.diary["1"].has("animal_touch"), "optional animal touch diary")
	animal_cfg.diary_templates.erase("animal")
	var animal_no_diary = Bridge.new()
	check(animal_no_diary.configure(animal_cfg, "animal-no-diary").ok, "four-template backward compatibility")
	var no_diary = animal_no_diary.plan_observation(animal_no_diary.initial_snapshot(), 1, "animal_collected", {"id": "egg", "touched": false}, {"day": 1})
	check(no_diary.ok and no_diary.view.xp.ranching == 5 and no_diary.view.diary.is_empty(), "animal diary optional not fabricated")
	var initial = bridge.initial_snapshot()
	var copy = initial.duplicate(true)
	var plan = bridge.plan_observation(initial, 2, "harvest", {"id": "turnip", "quality": 2, "quantity": 3, "mutated": true}, {"day": 1})
	check(plan.ok and initial == copy and plan.view.xp.farming == 21, "harvest source provisional XP and pure plan")
	check(plan.cost.items.is_empty() and plan.reward.items.is_empty() and not plan.applied_now, "observation pays no host economic reward")
	check(plan.view.catalog.turnip.count == 1 and plan.view.diary["1"].size() == 1, "catalog and diary same candidate")
	check(bridge.plan_observation(initial, 2, "harvest", {"id": "turnip", "quality": 2, "quantity": 3, "mutated": true}, {"day": 1}) == plan, "same-input deterministic pure plan")
	check(not bridge.plan_observation(plan.candidate, 2, "water", {}, {"day": 1}).ok, "host replay cannot mint another observation")
	for host in [null, true, [], {}, {"day": 0}, {"day": 1.5}, {"day": 1, "facts": {"trial_depth": 100}}, {"day": 1, "trial": {"max_depth": "10"}}, {"day": 1, "trial": {"max_depth": 101}}, {"day": 1, "chronicle": {"completed_chapters": ["weather", "weather"]}}, {"day": 1, "chronicle": {"completed_chapters": ["invented_story"]}}, {"day": 1, "location": {"map": true, "spot": "altar"}}, {"day": 1, "battle": {"wins": -1}}]:
		check(not bridge.plan_observation(initial, 2, "water", {}, host).ok and initial == copy, "invalid host projection rejected without mutation")
	for request in [{"action": "xp", "amount": 100}, {"action": "quest_claim", "instance": "x", "reward": {"money": 100}}, {"action": "quest_accept", "id": "sample_delivery", "instance": "client"}, {"action": "temple_repair", "id": 1}, {"action": "visit_altar", "chronicle_complete": true}]:
		check(not bridge.plan_intent(initial, 2, request, {"day": 1}).ok, "UI cannot provide awards facts or identity")
	for payload in [{"id": "turnip", "quality": 0, "quantity": 1, "mutated": false, "xp": 1000}, {"id": "turnip", "quality": 4, "quantity": 1, "mutated": false}, {"id": "missing", "quality": 0, "quantity": 1, "mutated": false}]:
		check(not bridge.plan_observation(initial, 2, "harvest", payload, {"day": 1}).ok, "invalid host harvest result")
	check(not bridge.plan_observation(initial, 2, "fish_caught", {"id": "sample_fish", "size": 12, "perfect": true, "difficulty": 5}, {"day": 1}).ok, "difficulty config-owned")
	check(not bridge.plan_observation(initial, 2, "insect_caught", {"id": "sample_fish"}, {"day": 1}).ok, "catalog category enforced")
	var unmeasured = bridge.plan_observation(initial, 2, "fish_caught", {"id": "sample_fish", "size": 0, "perfect": false}, {"day": 1})
	check(unmeasured.ok and unmeasured.view.catalog.sample_fish.best == 0 and unmeasured.view.catalog.sample_fish.records == 0, "unmeasured fish does not fabricate a size record")
	var ledger = fresh(10, [{"id": "turnip", "quantity": 2}, {"id": "wood", "quantity": 20}])
	var accepted = intent(ledger, {"action": "quest_accept", "id": "sample_delivery"})
	check(accepted.ok, "accept derives instance from host sequence " + str(accepted))
	if not accepted.ok:
		quit(1)
		return
	check(state(ledger).quests.has("quest:2"), "stable quest instance")
	var before = ledger.to_json()
	check(not intent(ledger, {"action": "quest_claim", "instance": "quest:2"}).ok and ledger.to_json() == before, "incomplete claim atomic")
	check(intent(ledger, {"action": "quest_deliver", "instance": "quest:2", "item": "turnip", "quantity": 1}).ok, "partial delivery")
	before = ledger.to_json()
	check(not intent(ledger, {"action": "quest_deliver", "instance": "quest:2", "item": "turnip", "quantity": 2}).ok and ledger.to_json() == before, "overdelivery no payment")
	check(intent(ledger, {"action": "quest_deliver", "instance": "quest:2", "item": "turnip", "quantity": 1}).ok, "remaining delivery")
	var seq = ledger.snapshot().committed_seq + 1
	plan = bridge.plan_intent(saved(ledger), seq, {"action": "quest_claim", "instance": "quest:2"}, {"day": 1})
	check(plan.ok and plan.reward.money == 20 and plan.reward.items[0].id == "stone", "quest reward from immutable config")
	var domain = ledger.domain_snapshot("game")
	domain.progression = plan.candidate
	domain.other.revision += 1
	var sealed = {"game": domain}
	check(ledger.commit_sequence(ledger.snapshot().revision, seq, plan.cost, plan.reward, sealed).ok and ledger.snapshot().money == 120, "same-transaction reward and quest")
	before = ledger.to_json()
	var replay = ledger.commit_sequence(0, seq, plan.cost, plan.reward, sealed)
	check(replay.ok and replay.replayed and not replay.applied_now and ledger.to_json() == before, "sealed reward replay pays nothing")
	check(not intent(ledger, {"action": "quest_claim", "instance": "quest:2"}).ok and ledger.to_json() == before, "new-ID reward replay rejected")
	var tampered = plan.reward.duplicate(true)
	tampered.money += 1
	check(not ledger.commit_sequence(ledger.snapshot().revision, seq, plan.cost, tampered, sealed).ok and ledger.to_json() == before, "replay payload conflict rejected")
	check(observe(ledger, "fish_caught", {"id": "sample_fish", "size": 25, "perfect": true}).ok, "fish observation")
	check(state(ledger).xp.fishing == 20 and state(ledger).catalog.sample_fish.best == 25, "host fishing result and config difficulty")
	check(observe(ledger, "fish_caught", {"id": "sample_fish", "size": 10, "perfect": false}).ok and state(ledger).catalog.sample_fish.records == 1, "smaller fish not new record")
	check(observe(ledger, "insect_caught", {"id": "sample_insect"}).ok and state(ledger).xp.catching == 30, "first insect catalog XP bonus")
	check(observe(ledger, "insect_caught", {"id": "sample_insect"}).ok and state(ledger).xp.catching == 40, "duplicate species no first-entry bonus")
	check(intent(ledger, {"action": "quest_accept", "id": "sample_collection"}).ok, "collection quest")
	var collection = "quest:%d" % ledger.snapshot().committed_seq
	check(intent(ledger, {"action": "quest_claim", "instance": collection}).ok, "collection completion derived from persisted catalog")
	check(not intent(ledger, {"action": "quest_accept", "id": "sample_collection"}).ok, "collection cannot reward twice")
	# Full bag failure keeps all candidate state and host domain changes uncommitted.
	var small = fresh(1, [{"id": "wood", "quantity": 1}])
	before = small.to_json()
	plan = bridge.plan_observation(saved(small), 2, "harvest", {"id": "turnip", "quality": 0, "quantity": 1, "mutated": false}, {"day": 1})
	check(plan.ok and not commit(small, plan, {"items": [{"id": "turnip", "quantity": 1}]}).ok and small.to_json() == before, "fullbag atomic harvest XP catalog diary rollback")
	check(observe(small, "fish_caught", {"id": "sample_fish", "size": 1, "perfect": false}).ok, "fullbag fixture observed fact")
	check(intent(small, {"action": "quest_accept", "id": "sample_collection"}).ok, "fullbag accept")
	var small_instance = "quest:%d" % small.snapshot().committed_seq
	before = small.to_json()
	plan = bridge.plan_intent(saved(small), small.snapshot().committed_seq + 1, {"action": "quest_claim", "instance": small_instance}, {"day": 1})
	check(plan.ok and not commit(small, plan).ok and small.to_json() == before and not state(small).quests[small_instance].claimed, "fullbag reward leaves quest claimable")
	check(small.commit_sequence(small.snapshot().revision, small.snapshot().committed_seq + 1, {"items": [{"id": "wood", "quantity": 1}]}, {}, {}).ok, "free capacity in own transaction")
	check(intent(small, {"action": "quest_claim", "instance": small_instance}).ok and state(small).quests[small_instance].claimed, "retry after fullbag repaired")
	# Repair dependencies/trial facts and close+advance are one pure parent plan.
	check(not intent(ledger, {"action": "temple_repair", "id": "temple_02"}).ok, "temple dependency")
	for i in 11:
		if i == 3: check(not intent(ledger, {"action": "temple_repair", "id": "temple_04"}).ok, "missing trial data does not fabricate unlock")
		check(intent(ledger, {"action": "temple_repair", "id": "temple_%02d" % (i + 1)}, {"day": 1, "trial": {"max_depth": 50}}).ok, "temple repair " + str(i))
	check(state(ledger).regions.size() == 11 and not state(ledger).normal_ending, "all eleven repairs no afternoon ending")
	check(not intent(ledger, {"action": "visit_altar"}).ok, "missing chronicle/location locked")
	plan = bridge.plan_sleep(saved(ledger), ledger.snapshot().committed_seq + 1, {"day": 1}, {"day": 2})
	check(plan.ok and commit(ledger, plan).ok and state(ledger).pages["1"].size() <= 2 and state(ledger).normal_ending and state(ledger).day == 2, "sleep diary and next-morning ending flag")
	check(not observe(ledger, "day_closed", {}, {"day": 1}).ok, "old diary cannot be altered")
	check(not bridge.plan_sleep(saved(ledger), ledger.snapshot().committed_seq + 1, {"day": 2}, {"day": 4}).ok, "sleep cannot skip calendar")
	check(intent(ledger, {"action": "visit_altar"}, {"day": 2, "chronicle": {"completed_chapters": Bridge.CHAPTERS.duplicate()}, "location": {"map": "temple", "spot": "altar"}}).ok and state(ledger).hidden_ending, "host-only complete chapter set and altar gate flag, no story text")
	check(observe(ledger, "daily_selected", {"id": "sample_daily"}, {"day": 2}).ok, "host daily selection")
	check(not observe(ledger, "daily_selected", {"id": ""}, {"day": 2}).ok, "daily cannot reroll")
	check(intent(ledger, {"action": "quest_claim", "instance": "daily:2"}, {"day": 2}).ok, "daily reward once")
	# Isolated command sandboxes can share PID2 and /tmp: include a random nonce.
	var path = "user://test-game-progression-%d-%s.json" % [OS.get_process_id(), Crypto.new().generate_random_bytes(8).hex_encode()]
	var file = FileAccess.open(path, FileAccess.WRITE)
	check(file != null, "save file open")
	file.store_string(ledger.to_json()); file.close()
	var restored = SessionLedger.new()
	check(restored.configure(definitions(), {"capacity": 10, "money": 100}, "bridge-test").ok and restored.load_json(FileAccess.get_file_as_string(path)).ok, "outer ledger disk restore")
	DirAccess.remove_absolute(path)
	var new_bridge = Bridge.new()
	check(new_bridge.configure(cfg, "bridge-test", 8).ok and new_bridge.inspect(saved(restored)) == bridge.inspect(saved(ledger)), "checkpoint view restore")
	check(not new_bridge.plan_intent(saved(restored), restored.snapshot().committed_seq + 1, {"action": "quest_claim", "instance": "quest:2"}, {"day": 2}).ok, "restored reward cannot replay")
	var corrupt = saved(restored)
	corrupt.last_parent_seq += 1
	check(not new_bridge.inspect(corrupt).ok, "save parent tail mismatch")
	corrupt = saved(restored)
	corrupt.progress.tail.back().reward.money += 1
	check(not new_bridge.inspect(corrupt).ok, "corrupt historical reward rejected")
	# Past the old 2048 event cap; replay journals remain bounded, state persists.
	for i in 2100:
		check(observe(restored, "water", {}, {"day": 2}).ok, "long progression " + str(i))
	check(saved(restored).progress.tail.size() <= 8 and saved(restored).progress.checkpoint.generation > 200, "bounded progression journal")
	check(restored.snapshot().recent_receipts.size() <= SessionLedger.WINDOW, "bounded outer ledger retry window")
	before = restored.to_json()
	check(not restored.commit_sequence(0, seq, plan.get("cost", {}), plan.get("reward", {}), sealed).ok and restored.to_json() == before, "retired reward replay rejected")
	check(state(restored).quests["quest:2"].claimed and state(restored).pages.has("1") and state(restored).xp.farming == 2100, "long-lived quests diary and skills retained")
	var late = SessionLedger.new()
	check(late.configure(definitions(), {"capacity": 10, "money": 100}, "bridge-test").ok and late.load_json(restored.to_json()).ok and bridge.inspect(saved(late)) == bridge.inspect(saved(restored)), "late bounded save restore")
	print("Game progression bridge: ", checks, " checks, ", failures, " failures; tail=", saved(restored).progress.tail.size(), "; save_chars=", restored.to_json().length())
	quit(1 if failures else 0)
