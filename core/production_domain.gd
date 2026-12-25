extends RefCounted
## Pure candidate producer. Only load a candidate AFTER the ledger commits it.
const Ledger = preload("inventory_ledger.gd")
const LIMIT = 1000000000
const MAX_SAVE_CHARS = 4000000
var _config: Dictionary = {}
var _state: Dictionary = {}

static func fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
static func integer(v: Variant, lo: int = 0, hi: int = LIMIT) -> bool:
	return Ledger._integer(v, lo, hi)
static func keys(v: Variant, allowed: Array) -> bool:
	return v is Dictionary and Ledger._keys(v, allowed)
func bundle(v: Variant) -> bool:
	if not keys(v, ["money", "items"]) or not integer(v.get("money", 0)): return false
	if not v.get("items", {}) is Dictionary: return false
	for id in v.get("items", {}):
		if not id in _config.items or not integer(v.items[id], 1): return false
	return true
func ledger_bundle(v: Dictionary, cost: bool) -> Dictionary:
	var result = {"money": v.get("money", 0), "items": []}
	for id in v.get("items", {}):
		var item = {"id": id, "quantity": v.items[id]}
		if cost: item["quality_policy"] = "lowest_first"
		else: item["quality"] = 0
		result.items.append(item)
	return result
## 2026-11-13 性能：同商店，按配置内容的哈希复用校验过的结果（原来会话每次重建各域约 16 毫秒）。
static var _configured_cache := {}
func configure(config: Variant) -> Dictionary:
	if not _config.is_empty(): return fail("already_configured")
	var cache_key = config.hash() if config is Dictionary else 0
	if config is Dictionary and _configured_cache.has(cache_key):
		var hit: Array = _configured_cache[cache_key]
		_config = hit[0].duplicate(true)
		_state = {"version": 1, "config_hash": hit[1], "time": 0, "house": 0, "tools": {}, "kitchen": [], "learned": [], "devices": {}, "buff": {}, "operations": {}}
		for id in _config.tools: _state.tools[id] = 0
		return {"ok": true}
	var result := _configure_checked(config)
	if result.ok and config is Dictionary: _configured_cache[cache_key] = [_config.duplicate(true), _state.config_hash]
	return result

func _configure_checked(config: Variant) -> Dictionary:
	if not keys(config, ["items", "recipes", "kitchen", "devices", "foods", "house", "tools"]) or not Ledger._json_safe(config): return fail("invalid_config")
	for k in ["recipes", "kitchen", "devices", "foods", "tools"]:
		if not config.get(k) is Dictionary: return fail("invalid_config")
	if not config.get("items") is Array or config.items.is_empty() or not config.get("house") is Array or config.house.size() != 3: return fail("invalid_config")
	var checker = get_script().new()
	checker._config = config.duplicate(true)
	var error: String = checker.validate_config()
	if error != "": return fail(error)
	_config = Ledger._canonical(config.duplicate(true))
	_state = {"version": 1, "config_hash": Ledger._encode(_config).sha256_text(), "time": 0, "house": 0, "tools": {}, "kitchen": [], "learned": [], "devices": {}, "buff": {}, "operations": {}}
	for id in _config.tools: _state.tools[id] = 0
	return {"ok": true}
func validate_config() -> String:
	var seen = {}
	for id in _config.items:
		if not Ledger._id(id) or seen.has(id): return "invalid_item"
		seen[id] = true
	for group in ["recipes", "kitchen", "devices", "foods", "tools"]:
		for id in _config[group]:
			if not Ledger._id(id): return "invalid_id"
	for cost in _config.house:
		if not bundle(cost): return "invalid_house_cost"
	for id in _config.tools:
		if not _config.tools[id] is Array or _config.tools[id].is_empty() or _config.tools[id].size() > 20: return "invalid_tool"
		for cost in _config.tools[id]:
			if not bundle(cost): return "invalid_tool_cost"
	for id in _config.kitchen:
		var k = _config.kitchen[id]
		if not keys(k, ["level", "cost"]) or not integer(k.get("level"), 0, 3) or not bundle(k.get("cost")): return "invalid_kitchen"
	for id in _config.devices:
		var d = _config.devices[id]
		if not keys(d, ["item", "capacity"]) or not d.get("item") in _config.items or not integer(d.get("capacity"), 1, 100): return "invalid_device"
	for id in _config.recipes:
		var r = _config.recipes[id]
		if not keys(r, ["kind", "basic", "cost", "reward", "kitchen", "device", "minutes"]) or not r.get("kind") in ["craft", "cook", "process"] or not r.get("basic") is bool or not bundle(r.get("cost")) or not bundle(r.get("reward")): return "invalid_recipe"
		if r.kind == "cook":
			if not r.get("kitchen", "") is String or (r.get("kitchen", "") != "" and not _config.kitchen.has(r.kitchen)): return "unknown_kitchen"
		elif r.has("kitchen"): return "unexpected_kitchen"
		if r.kind == "process":
			if not _config.devices.has(r.get("device")) or not integer(r.get("minutes"), 1): return "invalid_process"
		elif r.has("device") or r.has("minutes"): return "unexpected_process_fields"
	for id in _config.foods:
		var f = _config.foods[id]
		if not id in _config.items or not keys(f, ["stamina", "buff"]) or not integer(f.get("stamina")) or not keys(f.get("buff"), ["effect", "value", "minutes"]): return "invalid_food"
		if not f.buff.is_empty():
			if not Ledger._id(f.buff.get("effect")) or not (f.buff.get("value") is int or f.buff.get("value") is float) or not is_finite(float(f.buff.value)) or absf(f.buff.value) > LIMIT or not integer(f.buff.get("minutes"), 1): return "invalid_buff"
	return ""
func snapshot() -> Dictionary:
	return _state.duplicate(true)
func save_json() -> String:
	return Ledger._encode(_state)
func load_json(raw: String) -> Dictionary:
	if raw.length() > MAX_SAVE_CHARS: return fail("save_too_large")
	var parser = JSON.new()
	if parser.parse(raw) != OK: return fail("invalid_json")
	return load_snapshot(parser.data)
func load_snapshot(s: Variant) -> Dictionary:
	if _config.is_empty() or not keys(s, ["version", "config_hash", "time", "house", "tools", "kitchen", "learned", "devices", "buff", "operations"]) or not Ledger._json_safe(s): return fail("invalid_state")
	if Ledger._encode(s).length() > MAX_SAVE_CHARS: return fail("save_too_large")
	if not integer(s.get("version"), 1, 1) or not s.get("config_hash") is String or s.config_hash != _state.config_hash or not integer(s.get("time")) or s.time < _state.time or not integer(s.get("house"), 0, 3): return fail("invalid_state_header")
	if not s.get("tools") is Dictionary or s.tools.size() != _config.tools.size(): return fail("invalid_tools")
	for id in s.tools:
		if not _config.tools.has(id) or not integer(s.tools[id], 0, _config.tools[id].size()): return fail("invalid_tools")
	for group in ["kitchen", "learned"]:
		if not s.get(group) is Array: return fail("invalid_unlocks")
		var seen = {}
		for id in s[group]:
			if not (_config.kitchen if group == "kitchen" else _config.recipes).has(id) or seen.has(id): return fail("invalid_unlocks")
			seen[id] = true
	if not s.get("devices") is Dictionary or s.devices.size() > 1000 or not s.get("operations") is Dictionary or s.operations.size() > 10000: return fail("invalid_records")
	for id in s.operations:
		if not Ledger._id(id) or not s.operations[id] is String or s.operations[id].length() != 64: return fail("invalid_operation")
	var job_ids = {}
	for id in s.devices:
		var d = s.devices[id]
		if not Ledger._id(id) or not keys(d, ["type", "queue"]) or not _config.devices.has(d.get("type")) or not d.get("queue") is Array or d.queue.size() > _config.devices[d.type].capacity: return fail("invalid_queue")
		var end = 0
		for j in d.queue:
			if not keys(j, ["id", "recipe", "start", "end"]) or not s.operations.has(j.get("id")) or not _config.recipes.has(j.get("recipe")): return fail("invalid_job")
			if job_ids.has(j.id): return fail("duplicate_job")
			job_ids[j.id] = true
			var r = _config.recipes[j.recipe]
			if r.kind != "process" or r.device != d.type or not integer(j.get("start")) or not integer(j.get("end")) or j.start < end or j.end != j.start + r.minutes: return fail("invalid_job_time")
			end = j.end
	if not keys(s.get("buff"), ["food", "end"]): return fail("invalid_buff")
	if not s.buff.is_empty():
		if not _config.foods.has(s.buff.get("food")) or _config.foods[s.buff.food].buff.is_empty() or not integer(s.buff.get("end")) or s.buff.end <= s.time: return fail("invalid_buff")
	_state = Ledger._canonical(s.duplicate(true))
	return {"ok": true}

## 随日结写入当前生产域候选，重放由宿主的日结事务处理。
func learn_delivered_recipe(id: String) -> Dictionary:
	if not _config.recipes.has(id) or _config.recipes[id].kind!="cook": return fail("cannot_learn")
	if not _config.recipes[id].basic and not id in _state.learned:
		_state.learned.append(id)
	return {"ok":true}


func plan(operation_id: Variant, command: Variant, minute: Variant) -> Dictionary:
	if _state.is_empty() or not Ledger._id(operation_id) or not keys(command, ["action", "id", "device", "stamina", "stamina_max"]) or not Ledger._json_safe(command) or not integer(minute): return fail("invalid_request")
	var fingerprint = Ledger._encode({"command": command, "minute": minute}).sha256_text()
	if _state.operations.has(operation_id):
		if _state.operations[operation_id] != fingerprint: return fail("operation_conflict")
		return {"ok": true, "replayed": true}
	if minute < _state.time: return fail("time_rollback")
	if _state.operations.size() >= 10000: return fail("operation_capacity")
	var s = snapshot()
	s.time = int(minute)
	if not s.buff.is_empty() and s.buff.end <= minute: s.buff = {}
	var cost = {}; var reward = {}
	var id = command.get("id", "")
	if not id is String or not command.get("action") is String: return fail("invalid_command")
	match command.action:
		"advance": pass
		"sleep": s.buff = {}
		"learn":
			if not _config.recipes.has(id) or _config.recipes[id].basic or id in s.learned: return fail("cannot_learn")
			s.learned.append(id)
		"buy_kitchen":
			if not _config.kitchen.has(id) or id in s.kitchen: return fail("cannot_buy_kitchen")
			cost = _config.kitchen[id].cost; s.kitchen.append(id)
		"upgrade_house":
			if s.house >= 3: return fail("house_max")
			cost = _config.house[s.house]; s.house += 1
		"upgrade_tool":
			if not s.tools.has(id) or s.tools[id] >= _config.tools[id].size(): return fail("tool_max_or_unknown")
			cost = _config.tools[id][s.tools[id]]; s.tools[id] += 1
		"place_device":
			if not _config.devices.has(id) or not Ledger._id(command.get("device")) or s.devices.has(command.device) or s.devices.size() >= 1000: return fail("invalid_device")
			cost = {"items": {_config.devices[id].item: 1}}; s.devices[command.device] = {"type": id, "queue": []}
		"make", "enqueue":
			if not _config.recipes.has(id): return fail("unknown_recipe")
			var r = _config.recipes[id]
			if not r.basic and not id in s.learned: return fail("recipe_not_learned")
			if r.kind == "cook" and r.get("kitchen", "") != "":
				if not r.kitchen in s.kitchen: return fail("kitchen_not_owned")
				if s.house < _config.kitchen[r.kitchen].level: return fail("kitchen_level")
			cost = r.cost
			if command.action == "enqueue":
				if r.kind != "process" or not s.devices.has(command.get("device")): return fail("wrong_device")
				var d = s.devices[command.device]
				if d.type != r.device or d.queue.size() >= _config.devices[d.type].capacity: return fail("queue_full_or_wrong_device")
				var start = minute if d.queue.is_empty() else maxi(minute, d.queue[-1].end)
				if start > LIMIT - r.minutes: return fail("time_overflow")
				d.queue.append({"id": operation_id, "recipe": id, "start": start, "end": start + r.minutes})
			else:
				if r.kind == "process": return fail("process_requires_queue")
				reward = r.reward
		"collect":
			if not s.devices.has(command.get("device")): return fail("unknown_device")
			var q = s.devices[command.device].queue
			if q.is_empty() or q[0].id != id or q[0].end > minute: return fail("job_not_ready")
			reward = _config.recipes[q[0].recipe].reward; q.pop_front()
		"eat":
			if not _config.foods.has(id) or not integer(command.get("stamina")) or not integer(command.get("stamina_max"), 1) or command.stamina > command.stamina_max: return fail("invalid_food_or_stamina")
			var f = _config.foods[id]
			if f.buff.is_empty() and command.stamina == command.stamina_max: return fail("stamina_full")
			cost = {"items": {id: 1}}
			reward = {"stamina": mini(f.stamina, command.stamina_max - command.stamina)}
			if not f.buff.is_empty():
				if minute > LIMIT - f.buff.minutes: return fail("time_overflow")
				s.buff = {"food": id, "end": minute + f.buff.minutes}
		_: return fail("unknown_action")
	s.operations[operation_id] = fingerprint
	if Ledger._encode(s).length() > MAX_SAVE_CHARS: return fail("save_capacity")
	var rewards = ledger_bundle(reward, false)
	if reward.has("stamina"): rewards["stamina"] = reward.stamina
	return {"ok": true, "replayed": false, "operation_id": operation_id, "cost": ledger_bundle(cost, true), "reward": rewards, "candidate": s, "domain_updates": {"production": s.duplicate(true)}}
func active_buff() -> Dictionary:
	if _state.is_empty() or _state.buff.is_empty(): return {}
	var result = _config.foods[_state.buff.food].buff.duplicate(true)
	result["remaining_minutes"] = _state.buff.end - _state.time
	return result
