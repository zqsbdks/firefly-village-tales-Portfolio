extends RefCounted
## Local trusted application service; not a network/player authority boundary.
const Ledger = preload("../core/inventory_ledger.gd")
const Farm = preload("../core/farming_domain.gd")
const Capture = preload("../core/capture_sources.gd")
var _ledger
var _farm_setup: Dictionary
var _namespace: String
var _bug_capacity: int
var _ready := false

func _fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
func _canonical(v: Variant) -> Variant:
	if v is StringName: return str(v)
	if v is float and is_finite(v) and v == floor(v): return int(v)
	if v is Array:
		var out = []
		for x in v: out.append(_canonical(x))
		return out
	if v is Dictionary:
		var out = {}
		var keys = v.keys(); keys.sort()
		for k in keys: out[str(k)] = _canonical(v[k])
		return out
	return v
func _encode(v: Variant) -> String: return JSON.stringify(_canonical(v))
func _farm():
	var f = Farm.new()
	var r = f.configure(_farm_setup.crops, _farm_setup.fertilizers, _farm_setup.plots, _farm_setup.seed, _farm_setup.season)
	return f if r.get("ok", false) else null

## Setup is trusted authoring configuration, never supplied by the action UI.
## Capture must already have begun day 1; both domains share the calendar.
func configure(ledger, farm_setup: Dictionary, capture_snapshot: Dictionary, namespace_key: String = "gameplay", bug_capacity: int = 100) -> Dictionary:
	if _ready: return _fail("already_configured")
	if bug_capacity < 1 or bug_capacity > 10000: return _fail("invalid_bug_capacity")
	for k in ["crops", "fertilizers", "plots"]:
		if not farm_setup.get(k) is Dictionary: return _fail("invalid_farm_setup")
	if not farm_setup.get("seed") is int or not farm_setup.get("season") is String: return _fail("invalid_farm_setup")
	_farm_setup = farm_setup.duplicate(true)
	var f = _farm()
	var c = Capture.new()
	if f == null or not c.restore(capture_snapshot).get("ok", false): return _fail("invalid_domain_setup")
	if c.snapshot().day != 1 or c.snapshot().season != farm_setup.season or c.snapshot().settled: return _fail("calendar_mismatch")
	_ledger = ledger; _namespace = namespace_key; _bug_capacity = bug_capacity
	var current = _ledger.domain_snapshot(_namespace)
	if current.is_empty():
		current = {"version": 1, "farm": f.snapshot(), "capture": c.snapshot(), "bugs": {}, "commands": {}}
		var boot = _ledger.commit(_ledger.snapshot().revision, "bootstrap:" + _namespace, {}, {}, _canonical({_namespace: current}))
		if not boot.get("ok", false): return boot
	else:
		for field in ["seed", "rules", "points"]:
			if not current.get("capture") is Dictionary or _encode(current.capture.get(field)) != _encode(capture_snapshot.get(field)): return _fail("capture_configuration_mismatch")
		var valid = _validate(current)
		if not valid.get("ok", false): return valid
	_ready = true
	return {"ok": true}
func _validate(s: Dictionary) -> Dictionary:
	if not Ledger._integer(s.get("version"), 1, 1) or not s.get("farm") is Dictionary or not s.get("capture") is Dictionary or not s.get("bugs") is Dictionary or not s.get("commands") is Dictionary: return _fail("invalid_host_snapshot")
	var f = _farm(); var c = Capture.new()
	if not f.load_snapshot(s.farm).get("ok", false) or not c.restore(s.capture).get("ok", false): return _fail("invalid_domain_snapshot")
	if s.farm.day != s.capture.day or s.farm.season != s.capture.season or s.capture.settled: return _fail("calendar_mismatch")
	if s.bugs.size() > _bug_capacity: return _fail("bug_capacity")
	for uid in s.bugs:
		var b = s.bugs[uid]
		if not uid is String or not b is Dictionary or not b.get("uid") is String or b.uid != uid or not b.get("species") is String or not b.get("event_id") is String: return _fail("invalid_bug_record")
	for id in s.commands:
		var record = s.commands[id]
		if not record is Dictionary or not record.get("command") is String or not record.get("result") is Dictionary or not _ledger.snapshot().receipts.has(id): return _fail("invalid_command_receipt")
	return {"ok": true}
func snapshot() -> Dictionary: return _ledger.domain_snapshot(_namespace) if _ready else {}
func _has_tool(tool: String) -> bool:
	if tool == "": return true
	for slot in _ledger.snapshot().slots:
		if slot.id == tool and slot.quantity >= 1: return true
	return false
func _valid_command(cmd: Dictionary) -> bool:
	var fields = {"till": ["action", "plot"], "sow": ["action", "plot", "crop"], "water": ["action", "plot"], "harvest": ["action", "plot"], "interact": ["action", "point", "tool", "minute", "now"], "catch": ["action", "pending", "now"], "end_day": ["action", "day", "season", "weather", "rain"]}
	if not cmd.get("action") is String or not fields.has(cmd.action): return false
	if cmd.size() != fields[cmd.action].size(): return false
	for key in fields[cmd.action]:
		if not cmd.has(key): return false
		if key in ["minute", "day"]:
			if not (cmd[key] is int or cmd[key] is float) or not is_finite(float(cmd[key])) or cmd[key] != floor(float(cmd[key])) or cmd[key] < 0 or cmd[key] > 1000000: return false
		elif key == "now":
			if not (cmd[key] is int or cmd[key] is float) or not is_finite(float(cmd[key])) or cmd[key] < 0 or cmd[key] > 1e12: return false
		elif key == "rain":
			if not cmd[key] is bool: return false
		elif not cmd[key] is String: return false
	return true

## Operation IDs are globally unique in this ledger. Only committed actions get receipts.
func execute(operation_id: String, command: Dictionary) -> Dictionary:
	if not _ready: return _fail("not_configured")
	if not _valid_command(command): return _fail("invalid_command")
	var s = snapshot()
	var encoded = _encode(command)
	if s.commands.has(operation_id):
		var old = s.commands[operation_id]
		if old.command != encoded: return _fail("operation_id_conflict")
		return {"ok": true, "replayed": true, "result": old.result.duplicate(true), "receipt": _ledger.snapshot().receipts[operation_id].duplicate(true)}
	if _ledger.snapshot().receipts.has(operation_id): return _fail("operation_id_conflict")
	var f = _farm(); var c = Capture.new()
	if not f.load_snapshot(s.farm).get("ok", false) or not c.restore(s.capture).get("ok", false): return _fail("invalid_domain_snapshot")
	var cost = {}; var reward = {}; var r = {}
	match command.action:
		"till":
			if not _has_tool("hoe"): return _fail("missing_tool")
			r = f.till(command.plot)
		"sow": r = f.sow(command.plot, command.crop)
		"water":
			if not _has_tool("watering_can"): return _fail("missing_tool")
			r = f.water(command.plot)
		"harvest": r = f.harvest(command.plot)
		"interact":
			if not _has_tool(command.tool): return _fail("missing_tool")
			r = c.interact(command.point, int(command.minute), command.tool, float(command.now), 0)
		"catch":
			if not _has_tool("net"): return _fail("missing_tool")
			r = c.catch_pending(command.pending, 0, float(command.now))
		"end_day":
			# This endpoint is for the trusted calendar, not a player-provided weather reward.
			if command.day != s.farm.day: return _fail("nonsequential_day")
			r = f.settle_day(int(command.day), command.season, command.rain)
			if r.get("ok", false): r = c.settle_day(int(command.day))
			if r.get("ok", false): r = c.begin_day(int(command.day) + 1, command.season, command.weather)
	if not r.get("ok", false): return r
	if r.has("costs"):
		cost.stamina = r.costs.get("stamina", 0)
		cost.items = []
		for id in r.costs.get("items", {}): cost.items.append({"id": id, "quantity": r.costs.items[id]})
		# Demo adapter: water charges are inventory units. Replace with a reservoir namespace in the real host.
		if r.costs.get("water", 0) > 0: cost.items.append({"id": "watering_water", "quantity": r.costs.water})
	if command.action == "harvest": reward.items = [{"id": r.product, "quantity": r.quantity, "quality": r.quality}]
	if r.has("event"):
		var e = r.event
		cost.stamina = e.stamina
		cost.items = []
		for id in e.consume: cost.items.append({"id": id, "quantity": e.consume[id]})
		var found = e.get("result", {})
		if not found.is_empty():
			if found.kind == "item": reward.items = [{"id": found.id, "quantity": found.quantity}]
			else:
				if s.bugs.size() >= _bug_capacity: return _fail("bug_storage_full")
				var uid = "bug:" + (_namespace + ":" + e.event_id).sha256_text()
				if s.bugs.has(uid): return _fail("duplicate_bug")
				s.bugs[uid] = {"uid": uid, "species": found.id, "event_id": e.event_id}
				r["bug_uid"] = uid
	s.farm = f.snapshot(); s.capture = c.snapshot()
	s.commands[operation_id] = {"command": encoded, "result": r.duplicate(true)}
	var committed = _ledger.commit(_ledger.snapshot().revision, operation_id, _canonical(cost), _canonical(reward), _canonical({_namespace: s}))
	if not committed.get("ok", false): return committed
	committed.result = r
	return committed
