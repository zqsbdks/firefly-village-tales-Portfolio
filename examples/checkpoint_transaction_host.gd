extends RefCounted
## Opt-in, trusted single-writer NEW SAVE fixture. No disk transaction or v1 migration.
const Ledger = preload("../core/sequenced_ledger.gd")
const Progress = preload("../core/progression_checkpoint.gd")
const JSONRules = preload("../core/inventory_ledger.gd")
var _ledger = Ledger.new()
var _config: Dictionary = {}
var _pending: Dictionary = {}
var _restored = false

func fail(code: String) -> Dictionary:
	return {"ok": false, "error": code, "applied_now": false}

func configure(config: Dictionary, definitions: Dictionary, options: Dictionary, save_id: String, epoch: int = 1, window: int = 4) -> Dictionary:
	if not _config.is_empty(): return fail("already_configured")
	var p = Progress.new()
	var r = p.configure(config, save_id, epoch, window)
	if not r.ok: return r
	r = _ledger.configure(definitions, options, save_id, epoch, window)
	if not r.ok: return r
	_config = {"progress": config.duplicate(true), "definitions": definitions.duplicate(true), "options": options.duplicate(true), "save_id": save_id, "epoch": epoch, "window": window}
	return {"ok": true}

func snapshot() -> Dictionary: return _ledger.snapshot()
func pending() -> Dictionary: return _pending.duplicate(true)

# There is NO mutable live progression cache and NO post-payment adopt_plan.
# Every operation rebuilds from the ledger's authoritative complete domain.
func _progress(state: Dictionary) -> Dictionary:
	var p = Progress.new()
	var r = p.configure(_config.progress, _config.save_id, _config.epoch, _config.window)
	if not r.ok: return r
	if state.domains.has("progress"):
		r = p.load_v2_snapshot(state.domains.progress)
		if not r.ok: return r
	return {"ok": true, "progress": p}

func view() -> Dictionary:
	var r = _progress(snapshot())
	if not r.ok: return r
	return {"ok": true, "view": r.progress.view(), "progress": r.progress.snapshot()}

func _envelope(payload: Dictionary, state: Dictionary) -> Dictionary:
	return {"save_id": _config.save_id, "epoch": _config.epoch, "source": "host", "seq": state.committed_seq + 1, "payload": payload.duplicate(true)}

func _plan_progress(event: Dictionary, facts: Dictionary, state: Dictionary) -> Dictionary:
	var loaded = _progress(state)
	if not loaded.ok: return loaded
	var p = loaded.progress
	var s = p.snapshot()
	if s.tail.size() == _config.window:
		# This mutates only a disposable candidate builder, never ledger authority.
		var maintenance = p.commit_checkpoint(s.revision, s.committed_seq)
		if not maintenance.ok: return maintenance
		s = p.snapshot()
	var parent = "host:" + str(int(state.committed_seq + 1))
	var e = {"save_id": _config.save_id, "epoch": _config.epoch, "source": "host", "seq": s.committed_seq + 1, "parent": parent, "event": event.duplicate(true)}
	var plan = p.plan_sequenced(s.revision, e, facts)
	if not plan.ok: return plan
	if plan.replayed: return fail("unexpected_domain_replay")
	return {"ok": true, "envelope": _envelope({"cost": plan.cost, "reward": plan.reward, "domains": {"progress": plan.candidate}}, state)}

func stage_progress(event: Dictionary, facts: Dictionary = {}) -> Dictionary:
	if not _pending.is_empty(): return fail("pending_request")
	var r = _plan_progress(event, facts, snapshot())
	if r.ok: _pending = r.envelope.duplicate(true)
	return r

func stage_resources(cost: Dictionary, reward: Dictionary) -> Dictionary:
	if not _pending.is_empty(): return fail("pending_request")
	_pending = _envelope({"cost": cost, "reward": reward, "domains": {}}, snapshot())
	return {"ok": true, "envelope": pending()}

func retry() -> Dictionary:
	if _pending.is_empty(): return fail("no_pending_request")
	var r = _ledger.commit_sequenced(snapshot().revision, _pending)
	if r.ok: _pending.clear()
	return r

# Only retry a previously issued sealed host envelope. Never re-plan old events.
# New submissions use stage_* + retry, not this replay endpoint.
func replay(envelope: Variant) -> Dictionary:
	if not envelope is Dictionary or not JSONRules._integer(envelope.get("seq"), 1): return fail("invalid_envelope")
	if envelope.seq > snapshot().committed_seq: return fail("sequence_gap")
	return _ledger.commit_sequenced(snapshot().revision, envelope)

func checkpoint() -> Dictionary:
	# Ledger maintenance cannot atomically replace domains with the current API.
	return fail("atomic_domain_maintenance_unsupported")

func to_json() -> String:
	return JSONRules._encode({"version": 1, "ledger": JSON.parse_string(_ledger.to_json()), "pending": _pending})

func restore_json(raw: String) -> Dictionary:
	if _restored or snapshot().revision != 0 or not _pending.is_empty(): return fail("fresh_instance_required")
	if raw.length() > 20000000: return fail("save_capacity")
	var root = JSON.parse_string(raw)
	if not Ledger._exact(root, ["version", "ledger", "pending"]) or not JSONRules._integer(root.version, 1, 1) or not root.pending is Dictionary: return fail("invalid_host_save")
	var candidate = Ledger.new()
	var r = candidate.configure(_config.definitions, _config.options, _config.save_id, _config.epoch, _config.window)
	if not r.ok: return r
	r = candidate.restore_json(JSONRules._encode(root.ledger))
	if not r.ok: return r
	var state = candidate.snapshot()
	if not JSONRules._keys(state.domains, ["progress"]): return fail("unknown_host_domain")
	r = _progress(state)
	if not r.ok: return r
	if r.progress.snapshot().committed_seq > state.committed_seq: return fail("domain_sequence_ahead")
	if not root.pending.is_empty():
		var e = root.pending
		if not Ledger._exact(e, ["save_id", "epoch", "source", "seq", "payload"]) or not Ledger._exact(e.payload, ["cost", "reward", "domains"]) or not e.payload.domains is Dictionary: return fail("invalid_pending")
		if e.save_id != _config.save_id or e.epoch != _config.epoch or e.source != "host" or not JSONRules._integer(e.seq, 1) or e.seq != state.committed_seq + 1: return fail("invalid_pending")
		if not JSONRules._json_safe(e): return fail("invalid_pending")
		if not e.payload.domains.is_empty():
			if not Ledger._exact(e.payload.domains, ["progress"]): return fail("invalid_pending")
			var loaded = _progress({"domains": e.payload.domains})
			if not loaded.ok: return loaded
			var tail = loaded.progress.snapshot().tail
			if tail.is_empty(): return fail("invalid_pending")
			var last = tail.back()
			var expected = _plan_progress(last.envelope.event, last.facts, state)
			if not expected.ok or JSONRules._encode(expected.envelope) != JSONRules._encode(e): return fail("invalid_pending")
		else:
			# Resource failures are legitimate pending states; malformed bundles are not.
			var engine = candidate._resource_engine(state)
			if not engine.ok: return engine
			if engine.engine._bundle(e.payload.cost, true) != "" or engine.engine._bundle(e.payload.reward, false) != "": return fail("invalid_pending")
	_ledger = candidate
	_pending = root.pending.duplicate(true)
	_restored = true
	return {"ok": true}
