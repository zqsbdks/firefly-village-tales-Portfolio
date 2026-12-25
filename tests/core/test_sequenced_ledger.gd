extends SceneTree
const Ledger = preload("res://core/sequenced_ledger.gd")
const Host = preload("res://examples/sequenced_host.gd")
var checks = 0
var failures = 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)
func fresh():
	var ledger = Ledger.new()
	check(ledger.configure({"wood": {}}, {"money": 10, "capacity": 1}, "test-v2", 2, 4).ok, "configure")
	return ledger
func request(seq: Variant, reward: Dictionary = {"money": 1}, cost: Dictionary = {}, domains: Dictionary = {}) -> Dictionary:
	return {"save_id": "test-v2", "epoch": 2, "source": "host", "seq": seq, "payload": {"cost": cost, "reward": reward, "domains": domains}}
func rejected(ledger, envelope: Dictionary, error: String, revision: Variant = -1) -> void:
	var before = ledger.to_json()
	var result = ledger.commit_sequenced(ledger.snapshot().revision if revision == -1 else revision, envelope)
	check(not result.ok and result.error == error, error)
	check(ledger.to_json() == before, error + " atomic")
func bad_restore(_ledger, root: Dictionary, label: String) -> void:
	var target = fresh()
	var before = target.to_json()
	check(not target.restore_json(JSON.stringify(root)).ok, label)
	check(target.to_json() == before, label + " atomic")
func _initialize() -> void:
	var ledger = fresh()
	var start = Time.get_ticks_msec()
	var max_receipts = 0
	var max_bytes = 0
	for seq in range(1, 10006):
		var result = ledger.commit_sequenced(ledger.snapshot().revision, request(seq))
		check(result.ok and result.applied_now, "long commit " + str(seq))
		max_receipts = maxi(max_receipts, ledger.snapshot().recent_receipts.size())
		max_bytes = maxi(max_bytes, JSON.stringify(ledger.snapshot().recent_receipts).length())
	check(max_receipts == 4 and max_bytes < 1000, "bounded W4 receipts")
	check(ledger.snapshot().money == 10015 and ledger.snapshot().compacted_through == 10001, "actual resource commits")
	var before = ledger.to_json()
	var original = ledger.commit_sequenced(0, request(10005))
	check(original.ok and original.replayed and not original.applied_now, "old CAS replay")
	check(ledger.to_json() == before, "replay atomic")
	rejected(ledger, request(10005, {"money": 2}), "sequence_conflict")
	rejected(ledger, request(1), "request_retired")
	rejected(ledger, request(1, {"money": 999}), "request_retired")
	rejected(ledger, request(10007), "sequence_gap")
	rejected(ledger, request(10006), "revision_conflict", 0)
	for pair in [["save_id", "other", "foreign_save"], ["epoch", 1, "epoch_retired"], ["epoch", 3, "epoch_mismatch"], ["source", "client", "foreign_source"], ["seq", "10006", "invalid_identity"], ["seq", 10006.5, "invalid_identity"], ["seq", true, "invalid_identity"]]:
		var envelope = request(10006)
		envelope[pair[0]] = pair[1]
		rejected(ledger, envelope, pair[2])
	var file = FileAccess.open("user://sequenced_fixture.json", FileAccess.WRITE)
	check(file != null, "fixture persistence open")
	file.store_string(before)
	file.close()
	var revived = fresh()
	check(revived.restore_json(FileAccess.get_file_as_string("user://sequenced_fixture.json")).ok, "persisted JSON restore")
	check(revived.to_json() == before, "JSON exact canonical roundtrip")
	check(revived.commit_sequenced(0, request(10005)).receipt == original.receipt, "restored original receipt")
	rejected(revived, request(1), "request_retired")
	rejected(revived, request(1, {"money": 5}), "request_retired")
	check(not revived.restore_json(before).ok, "cannot rewind live")
	var root = JSON.parse_string(before)
	var bad = root.duplicate(true)
	bad.state.compacted_through = 10006
	bad_restore(ledger, bad, "future watermark")
	bad = root.duplicate(true)
	bad.state.compacted_through = 0
	bad_restore(ledger, bad, "unbounded interval")
	bad = root.duplicate(true)
	bad.state.recent_receipts.erase("10003")
	bad_restore(ledger, bad, "receipt hole")
	bad = root.duplicate(true)
	bad.state.recent_receipts["10003"].seq = 10004
	bad_restore(ledger, bad, "duplicate seq")
	bad = root.duplicate(true)
	bad.state.recent_receipts["10003"].revision = 10006
	bad_restore(ledger, bad, "future revision")
	for number in ["9007199254740993", "10005.5", "NaN", "1000000001"]:
		var target = fresh()
		var invalid = before.replace('"committed_seq":10005', '"committed_seq":' + number)
		check(invalid != before and not target.restore_json(invalid).ok, "strict numeric token " + number)
	before = revived.to_json()
	var preview = revived.prepare_checkpoint(revived.snapshot().revision, 10004)
	check(preview.ok and revived.to_json() == before, "maintenance preview pure")
	preview.candidate.money = 0
	check(not revived.commit_checkpoint(0, 10004).ok and revived.to_json() == before, "maintenance stale CAS atomic")
	check(not revived.commit_checkpoint(revived.snapshot().revision, 10006).ok and revived.to_json() == before, "maintenance bad watermark atomic")
	check(revived.commit_checkpoint(revived.snapshot().revision, 10004).ok, "maintenance commit")
	check(revived.snapshot().money == 10015 and revived.snapshot().committed_seq == 10005 and revived.snapshot().revision == 10006, "maintenance ignores forged candidate")
	rejected(revived, request(10004), "request_retired")
	check(revived.commit_sequenced(revived.snapshot().revision, request(10006)).ok, "next seq after maintenance")
	# At a full window, failure must not prune or consume the next seq.
	rejected(revived, request(10007, {}, {"money": 999999}), "insufficient_money")
	rejected(revived, request(10007, {}, {}, {"large": {"text": "x".repeat(16000000)}}), "save_capacity")
	var same_request = request(10007)
	rejected(revived, same_request, "revision_conflict", 0)
	check(revived.commit_sequenced(revived.snapshot().revision, same_request).ok, "identical envelope retry after CAS failure")
	ledger = fresh()
	var retry = request(1, {}, {"money": 11})
	rejected(ledger, retry, "insufficient_money")
	check(ledger.snapshot().committed_seq == 0 and ledger.snapshot().compacted_through == 0, "failed seq remains available")
	# Failed requests have no receipt and can be corrected under the same identity.
	retry.payload.cost.money = 10
	check(ledger.commit_sequenced(0, retry).ok, "failed identity retry")
	rejected(ledger, request(2, {"items": [{"id": "wood", "quantity": 100}]}), "inventory_full")
	rejected(ledger, request(2, {}, {}, {"bad": 2}), "invalid_namespace")
	rejected(ledger, request(2, {}, {}, {"bad": {"n": INF}}), "invalid_payload")
	rejected(ledger, request(2, {}, {}, {"bad": {"n": 9007199254740992}}), "invalid_payload")
	check(ledger.commit_sequenced(1, request(2, {"items": [{"id": "wood", "quantity": 99}]})).ok, "same next seq valid")
	var clock_domain = preload("res://core/world_clock.gd").new()
	check(clock_domain.spend_stamina(0.125).ok, "real clock fraction")
	var insect = preload("res://core/insect_domain.gd").new({}, 2147483646)
	var capture = preload("res://core/capture_sources.gd").new()
	var rules = capture.defaults()
	rules.net.pool = [{"id": "test_bug", "kind": "insect", "weight": 1, "catch_chance": 1.0}]
	check(capture.configure(123, rules, {"net": {"source": "net", "map": "forest", "x": 1, "y": 2}}).ok, "real capture configure")
	check(capture.begin_day(1, "summer", "rain").ok, "real capture candidate")
	check(capture.interact("net", 1100, "net", 0.125).ok, "real capture interaction")
	var payload = request(3, {}, {}, {"world_clock": clock_domain.snapshot(), "insect": insect.snapshot(), "capture": JSON.parse_string(JSON.stringify(capture.snapshot(), "", true, true)), "numeric": {"fraction": 0.12345678901234567, "exponent": 1e-10, "text": "quoted \"123e999\" and \\ slash"}})
	var domain_commit = ledger.commit_sequenced(2, payload)
	check(domain_commit.ok, "real domain snapshots commit")
	if not domain_commit.ok:
		quit(1)
		return
	var restored_domains = fresh()
	check(restored_domains.restore_json(ledger.to_json()).ok, "fractional domain JSON restore")
	check(restored_domains.to_json() == ledger.to_json(), "full precision JSON closure")
	check(restored_domains.commit_sequenced(0, payload).get("replayed", false), "fractional original envelope replay after JSON")
	check(preload("res://core/insect_domain.gd").new().load_snapshot(restored_domains.snapshot().domains.insect).ok, "insect restored high RNG valid")
	check(preload("res://core/capture_sources.gd").new().restore(restored_domains.snapshot().domains.capture).ok, "capture restored candidate valid")
	var host = Host.new()
	check(host.configure().ok and host.stage({"cost": {"money": 11}, "reward": {}, "domains": {}}).ok, "host stage")
	var pending = host.pending.duplicate(true)
	check(not host.retry().ok and host.pending == pending, "host preserves failed pending")
	check(not host.stage({}).ok, "host cannot bypass pending")
	print("SEQUENCED_LEDGER checks=%d failures=%d commits=10005 max_receipts=%d receipt_bytes=%d elapsed_ms=%d" % [checks, failures, max_receipts, max_bytes, Time.get_ticks_msec() - start])
	quit(1 if failures else 0)
