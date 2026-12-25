extends RefCounted
## Isolated in-memory fixture. NOT a durable queue or production save adapter.
const Ledger = preload("../core/sequenced_ledger.gd")
var ledger = Ledger.new()
var pending: Dictionary = {}

func configure() -> Dictionary:
	return ledger.configure({"wood": {}}, {"money": 10}, "fixture-v2", 1, 4)

func stage(payload: Dictionary) -> Dictionary:
	if not pending.is_empty(): return {"ok": false, "error": "pending_request"}
	pending = {"save_id": "fixture-v2", "epoch": 1, "source": "host", "seq": ledger.snapshot().committed_seq + 1, "payload": payload.duplicate(true)}
	return {"ok": true, "envelope": pending.duplicate(true)}

func retry() -> Dictionary:
	if pending.is_empty(): return {"ok": false, "error": "no_pending_request"}
	var result = ledger.commit_sequenced(ledger.snapshot().revision, pending)
	if result.ok: pending.clear()
	# Failure preserves identity and payload. No skip/cancel/repackaging API.
	return result
