extends RefCounted
## Cosmetic committed-receipt timeline. No inventory, discovery, time or save writes.
## First discoveries have a separate finite-catalog budget, never a repeat-queue cap.
const MAX_NUMBER = 1000000000
var paused := false
var repeat_limit := 12
var recent_identity_limit := 256
var durations := {"raise":0.18,"hold":0.70,"lower":0.15,"stash":0.22,"shrink":0.10}
var scope := ""
var save_id := ""
var generation := 0
var _catalog: Dictionary = {}
var _seen: Dictionary = {}
var _first_keys: Dictionary = {}
var _queue: Array[Dictionary] = []
var _active: Dictionary = {}
var _elapsed := 0.0
var _last_sequence := 0
var _recent_ids: Array[String] = []

static func whole(value: Variant, minimum: int=0, maximum: int=MAX_NUMBER) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floor(float(value)) and float(value)>=minimum and float(value)<=maximum

func configure_catalog(items: Dictionary, insects: Dictionary) -> void:
	_catalog.clear(); scope=""; save_id=""
	for pair in [["item",items],["insect",insects]]:
		for id in pair[1]:
			var metadata: Variant=pair[1][id]
			if not id is String or id.is_empty() or not metadata is Dictionary: continue
			if not metadata.get("name") is String or metadata.name.strip_edges().is_empty(): continue
			var content: Variant=metadata.get("content_id")
			if content!=null and not content is String: continue
			_catalog[pair[0]+":"+id]={"name":metadata.name,"content_id":content}
	cancel(); _seen.clear(); _first_keys.clear(); _recent_ids.clear(); _last_sequence=0

func begin_session(lease: String, identity: String) -> void:
	scope=lease; save_id=identity; paused=false; _seen.clear(); _first_keys.clear(); _recent_ids.clear(); _last_sequence=0; cancel()

func cancel() -> void:
	generation+=1; _queue.clear(); _active.clear(); _elapsed=0.0

func _validated(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.get("kind") is String or raw.kind not in ["item","insect"]: return {}
	var id: Variant=raw.get("item_id" if raw.kind=="item" else "species")
	if not id is String or not _catalog.has(raw.kind+":"+id): return {}
	var metadata: Dictionary=_catalog[raw.kind+":"+id]
	if not raw.get("name") is String or raw.name!=metadata.name or not raw.has("content_id"): return {}
	var content: Variant=raw.content_id
	if content!=null and not content is String: return {}
	if typeof(content)!=typeof(metadata.content_id) or content!=metadata.content_id: return {}
	if not raw.get("event_id") is String or raw.event_id.is_empty() or raw.event_id.length()>512: return {}
	if not raw.get("first") is bool or not whole(raw.get("quantity"),1) or not raw.get("qualities") is Array: return {}
	var quality_max=4 if raw.kind=="insect" else 3
	var groups={}; var total=0
	for group in raw.qualities:
		if not group is Dictionary or not whole(group.get("quality")) or int(group.quality)>quality_max or not whole(group.get("quantity"),1): return {}
		if groups.has(int(group.quality)) or total>MAX_NUMBER-int(group.quantity): return {}
		total+=int(group.quantity)
		groups[int(group.quality)]=int(groups.get(int(group.quality),0))+int(group.quantity)
	if total!=int(raw.quantity): return {}
	var qualities: Array=[]
	for quality in range(quality_max+1):
		if groups.has(quality): qualities.append({"quality":quality,"quantity":groups[quality]})
	return {"kind":raw.kind,"id":id,"name":metadata.name,"content_id":metadata.content_id,"quantity":total,"qualities":qualities,"first":raw.first,"event_ids":[raw.event_id],"key":raw.kind+":"+id,"destination":"insect_box" if raw.kind=="insect" else "bag"}

func _merge(target: Dictionary, incoming: Dictionary) -> bool:
	if target.quantity>MAX_NUMBER-incoming.quantity: return false
	var groups={}
	for group in target.qualities+incoming.qualities: groups[int(group.quality)]=int(groups.get(int(group.quality),0))+int(group.quantity)
	target.quantity+=incoming.quantity; target.qualities=[]
	for quality in range(5):
		if groups.has(quality): target.qualities.append({"quality":quality,"quantity":groups[quality]})
	# Keep event identities in the separate dedupe map, not an unbounded visual row.
	return true

func _remember_event(event_id: String) -> void:
	# Contract: one complete, synchronous, increasing-sequence host response.
	# The watermark rejects retired receipts; this small recent set additionally
	# rejects accidental reused IDs, without ever exhausting a long play session.
	var limit=clampi(recent_identity_limit,1,4096)
	while _recent_ids.size()>=limit: _seen.erase(_recent_ids.pop_front())
	_recent_ids.append(event_id); _seen[event_id]=true

func submit_receipt(response: Dictionary, lease: String) -> Dictionary:
	var report={"accepted":0,"merged":0,"dropped_repeats":0,"rejected":0,"reason":""}
	if lease!=scope or scope.is_empty() or save_id.is_empty() or not response.get("save_id") is String or response.save_id!=save_id:
		report.reason="identity"; return report
	if response.has("replayed") and not response.replayed is bool: report.reason="not_new_success"; return report
	if not response.get("ok") is bool or not response.get("applied_now") is bool or response.ok!=true or response.applied_now!=true or response.get("replayed",false)==true:
		report.reason="not_new_success"; return report
	if not whole(response.get("request_seq"),1,9007199254740991): report.reason="sequence"; return report
	var sequence=int(response.request_seq)
	# World commands are synchronous complete receipts, not partial event streams.
	# Older/same sequence deliveries cannot replay a visual after a scene rebind.
	if sequence<=_last_sequence: report.reason="old_sequence"; return report
	_last_sequence=sequence
	var result: Variant=response.get("result")
	if not result is Dictionary: report.reason="invalid_result"; return report
	var entries: Variant=result.get("acquisitions",[])
	if not entries is Array: report.reason="invalid_entries"; return report
	if entries.size()>_catalog.size()*5: report.reason="batch_bound"; return report
	var batch_seen: Dictionary={}
	for raw in entries:
		var entry=_validated(raw)
		if entry.is_empty(): report.rejected+=1; continue
		var event_id: String=entry.event_ids[0]
		if batch_seen.has(event_id): continue
		batch_seen[event_id]=true
		if _seen.has(event_id): continue
		if entry.first and _first_keys.has(entry.key): report.rejected+=1; continue
		_remember_event(event_id)
		if entry.first: _first_keys[entry.key]=true
		var merged=false
		# Preserve an active first/repeat's current pose; same-ID gains can share it.
		if not entry.first and not _active.is_empty() and _active.key==entry.key: merged=_merge(_active,entry)
		if not merged:
			for pending in _queue:
				if pending.key==entry.key and not entry.first:
					merged=_merge(pending,entry); break
		if merged: report.accepted+=1; report.merged+=1; continue
		if entry.first:
			# First-only capacity cannot exceed the finite configured catalogue.
			var insert_at=0
			while insert_at<_queue.size() and _queue[insert_at].first: insert_at+=1
			_queue.insert(insert_at,entry); report.accepted+=1
		else:
			var repeat_count=0 if _active.is_empty() or _active.first else 1
			for pending in _queue:
				if not pending.first: repeat_count+=1
			if repeat_count>=maxi(0,repeat_limit): report.dropped_repeats+=1
			else: _queue.append(entry); report.accepted+=1
	_start_next(); return report

func pending_count() -> int: return _queue.size()+(0 if _active.is_empty() else 1)
func first_pending_count() -> int:
	var count=1 if not _active.is_empty() and _active.first else 0
	for entry in _queue:
		if entry.first: count+=1
	return count
func _start_next() -> void:
	if _active.is_empty() and not _queue.is_empty(): _active=_queue.pop_front(); _elapsed=0.0
func _phases() -> Array: return ["raise","hold","lower","stash","shrink"] if _active.get("first",false) else ["stash","shrink"]
func _duration(phase: String) -> float:
	var value: Variant=durations.get(phase)
	return clampf(float(value),0.001,10.0) if (value is float or value is int) and is_finite(float(value)) else 0.01
func _total() -> float:
	var total=0.0
	for phase in _phases(): total+=_duration(phase)
	return total
func advance(delta: float) -> Dictionary:
	if paused or not is_finite(delta) or delta<=0: return snapshot()
	var remaining=minf(delta,3600.0)
	while not _active.is_empty():
		var left=maxf(0.0,_total()-_elapsed)
		if remaining+0.000000001<left: _elapsed+=remaining; break
		remaining=maxf(0.0,remaining-left); _active.clear(); _start_next()
	return snapshot()
func skip_current() -> void: _active.clear(); _elapsed=0.0; _start_next()
func snapshot() -> Dictionary:
	if _active.is_empty(): return {"visible":false,"generation":generation,"pending":pending_count(),"first_pending":first_pending_count()}
	var remaining=_elapsed; var phase: String="shrink"
	for candidate in _phases():
		phase=candidate
		if remaining+0.000000001<_duration(phase): break
		remaining-=_duration(phase)
	return {"visible":true,"generation":generation,"pending":pending_count(),"first_pending":first_pending_count(),"entry":_active.duplicate(true),"phase":phase,"progress":clampf(remaining/_duration(phase),0.0,1.0)}
