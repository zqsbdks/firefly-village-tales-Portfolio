extends RefCounted
## Trusted local application-service transaction boundary, NOT a player command API.
const VERSION = 1
const LIMIT = 1000000000
const MAX_RECEIPTS = 10000
const MAX_SAVE_CHARS = 16000000
var _definitions: Dictionary = {}
var _options: Dictionary = {}
var _state: Dictionary = {}

static func _fail(error: String) -> Dictionary:
	return {"ok": false, "error": error}

static func _integer(value: Variant, lo: int = 0, hi: int = LIMIT) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= lo and value <= hi and float(value) == floor(float(value))

static func _id(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > 128: return false
	for c in value:
		if not (c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.:-"): return false
	return true

static func _keys(d: Dictionary, allowed: Array) -> bool:
	for k in d:
		if not k is String or not k in allowed: return false
	return true

static func _json_safe(v: Variant, depth: int = 0) -> bool:
	if depth > 32: return false
	if v == null or v is bool or v is String: return true
	if v is int or v is float: return is_finite(float(v)) and abs(float(v)) <= 9007199254740991.0
	if v is Array:
		if v.size() > 10000: return false
		for x in v:
			if not _json_safe(x, depth + 1): return false
		return true
	if v is Dictionary:
		if v.size() > 10000: return false
		for k in v:
			if not k is String or not _json_safe(v[k], depth + 1): return false
		return true
	return false

## 合法性检查（同 _json_safe）和规整（同 _canonical）一遍做完（2026-11-14 卡顿修复：提交时原来整份走两遍）。
## 不合法时返回 _BAD（用 is_same 判断）。
static var _BAD := RefCounted.new()
static func _canonical_checked(v: Variant, depth: int = 0) -> Variant:
	if depth > 32: return _BAD
	if v == null or v is bool or v is String: return v
	if v is int: return v if abs(float(v)) <= 9007199254740991.0 else _BAD
	if v is float:
		if not is_finite(v) or abs(v) > 9007199254740991.0: return _BAD
		return int(v) if v == floor(v) else v
	if v is Array:
		if v.size() > 10000: return _BAD
		var out = []
		for x in v:
			var c = _canonical_checked(x, depth + 1)
			if is_same(c, _BAD): return _BAD
			out.append(c)
		return out
	if v is Dictionary:
		if v.size() > 10000: return _BAD
		var out = {}
		for k in v:
			if not k is String: return _BAD
			var c = _canonical_checked(v[k], depth + 1)
			if is_same(c, _BAD): return _BAD
			out[k] = c
		return out
	return _BAD

## 等同于先 JSON.parse_string(JSON.stringify(v)) 再 _canonical_checked（2026-11-14 卡顿修复：会话提交时省掉整份转文本读回）：
## 非整数的浮点数单独照原样转一次文本（JSON.stringify 默认只留 15 位有效数字，取值和整份转一遍完全一样）；
## StringName 键和值换成同字的 String，和整份转文本读回的结果一样（2026-11-15：字典用点号新写一项，如 `result.events = …`，
## Godot 建的是 StringName 键；原来见到就退回整份转文本读回，用点号写结果的命令、捉到虫之后的每条命令都走了慢路）；
## 碰到别的 JSON 以外的类型（Vector2、整数键等，整份转文本会改写它们）返回 _BAD，调用方退回原来的做法。
static func _json_canonical(v: Variant, depth: int = 0) -> Variant:
	if depth > 32: return _BAD
	if v == null or v is bool or v is String: return v
	if v is StringName: return String(v)
	if v is int: return v if abs(float(v)) <= 9007199254740991.0 else _BAD
	if v is float:
		if not is_finite(v) or abs(v) > 9007199254740991.0: return _BAD
		if v == floor(v): return int(v)
		var r = JSON.parse_string(JSON.stringify(v))
		if not r is float or not is_finite(r) or abs(r) > 9007199254740991.0: return _BAD
		return int(r) if r == floor(r) else r
	if v is Array:
		if v.size() > 10000: return _BAD
		var out = []
		for x in v:
			var c = _json_canonical(x, depth + 1)
			if is_same(c, _BAD): return _BAD
			out.append(c)
		return out
	if v is Dictionary:
		if v.size() > 10000: return _BAD
		var out = {}
		for k in v:
			var key = k
			if not k is String:
				if not k is StringName: return _BAD
				key = String(k)
			var c = _json_canonical(v[k], depth + 1)
			if is_same(c, _BAD): return _BAD
			out[key] = c
		return out
	return _BAD

static func _canonical(value: Variant) -> Variant:
	if value is float and is_finite(value) and abs(value) <= 9007199254740991.0 and value == floor(value): return int(value)
	if value is Dictionary:
		var result = {}
		for key in value: result[key] = _canonical(value[key])
		return result
	if value is Array:
		var result = []
		for item in value: result.append(_canonical(item))
		return result
	return value

static func _encode(value: Variant) -> String:
	return JSON.stringify(_canonical(value), "", true, true)

func configure(definitions: Variant, options: Variant = {}) -> Dictionary:
	if not _state.is_empty(): return _fail("already_configured")
	if not definitions is Dictionary or definitions.is_empty() or definitions.size() > 10000 or not options is Dictionary: return _fail("invalid_configuration")
	if not _keys(options, ["capacity", "money_max", "stamina_max", "money", "stamina"]): return _fail("unknown_option")
	var defs: Dictionary = {}
	for id in definitions:
		var d = definitions[id]
		if not _id(id) or not d is Dictionary or not _keys(d, ["name", "tool", "stack_max"]): return _fail("invalid_definition")
		if not d.get("tool", false) is bool or not d.get("name", "") is String: return _fail("invalid_definition")
		if d.get("name", "").length() > 256: return _fail("invalid_name")
		var maximum = d.get("stack_max", 1 if d.get("tool", false) else 99)
		if not _integer(maximum, 1, 9999) or (d.get("tool", false) and maximum != 1): return _fail("invalid_stack_max")
		defs[id] = {"name": d.get("name", ""), "tool": d.get("tool", false), "stack_max": int(maximum)}
	var opts = {"capacity": options.get("capacity", 30), "money_max": options.get("money_max", LIMIT), "stamina_max": options.get("stamina_max", 100)}
	if not _integer(opts.capacity, 1, 10000) or not _integer(opts.money_max, 1) or not _integer(opts.stamina_max, 1): return _fail("invalid_limits")
	var money = options.get("money", 0)
	var stamina = options.get("stamina", opts.stamina_max)
	if not _integer(money, 0, opts.money_max) or not _integer(stamina, 0, opts.stamina_max): return _fail("invalid_initial_resources")
	_definitions = defs
	_options = opts
	_state = {"revision": 0, "money": int(money), "stamina": int(stamina), "slots": [], "domains": {}, "receipts": {}}
	return {"ok": true}

func snapshot() -> Dictionary:
	return _state.duplicate(true)

func domain_snapshot(domain_key: String) -> Dictionary:
	return _state.get("domains", {}).get(domain_key, {}).duplicate(true)

func _bundle(bundle: Variant, is_cost: bool) -> String:
	if not bundle is Dictionary or not _keys(bundle, ["money", "stamina", "items"]): return "invalid_bundle"
	for key in ["money", "stamina"]:
		if not _integer(bundle.get(key, 0)): return "invalid_" + key
	if not bundle.get("items", []) is Array or bundle.get("items", []).size() > 10000: return "invalid_items"
	for item in bundle.get("items", []):
		if not item is Dictionary or not _keys(item, ["id", "quantity", "quality", "quality_policy"]): return "invalid_item"
		if not item.get("id") is String or not _definitions.has(item.id) or not _integer(item.get("quantity"), 1): return "invalid_item"
		if not _integer(item.get("quality", 0), 0, 3): return "invalid_quality"
		if item.has("quality_policy"):
			if not is_cost or not item.quality_policy is String or item.quality_policy != "lowest_first" or item.has("quality"): return "invalid_quality_policy"
	return ""

## checked_fingerprint（2026-11-10 越玩越慢修复，只给有序账本的一步提交用，别的调用方不传、行为和原来一模一样）：
## 调用方已经对这同一份 {cost, reward, domains} 做过 _json_safe（嵌套还多算一层）、算过同样的指纹，
## 提交后还会对整份候选查合法性和容量上限（见 sequenced_ledger.gd 的 _within_capacity）。传进来时这里不再重复
## 那几遍整份遍历和编码（原来每条命令各做两遍，状态越大越慢）；余额、背包、命名空间、收据这些规则照旧。
func preview(expected_revision: Variant, operation_id: Variant, cost: Variant, reward: Variant, domain_updates: Variant = {}, checked_fingerprint: String = "") -> Dictionary:
	if _state.is_empty(): return _fail("not_configured")
	if not _integer(expected_revision) or not _id(operation_id): return _fail("invalid_operation")
	for pair in [[cost, true], [reward, false]]:
		var error := _bundle(pair[0], pair[1])
		if error != "": return _fail(error)
	var checked := checked_fingerprint != ""
	if not domain_updates is Dictionary or (not checked and not _json_safe(domain_updates)): return _fail("invalid_domains")
	for domain_key in domain_updates:
		if not _id(domain_key) or not domain_updates[domain_key] is Dictionary: return _fail("invalid_namespace")
	var fingerprint = checked_fingerprint if checked else _encode({"cost": cost, "reward": reward, "domains": domain_updates}).sha256_text()
	if _state.receipts.has(operation_id):
		var receipt = _state.receipts[operation_id]
		if receipt.fingerprint != fingerprint: return _fail("operation_id_conflict")
		return {"ok": true, "replayed": true, "receipt": receipt.duplicate(true)}
	if expected_revision != _state.revision: return _fail("revision_conflict")
	if _state.receipts.size() >= MAX_RECEIPTS: return _fail("receipt_capacity")
	if _state.revision >= LIMIT: return _fail("revision_limit")
	var candidate = _state.duplicate(true)
	for key in ["money", "stamina"]:
		var amount = int(cost.get(key, 0))
		if candidate[key] < amount: return _fail("insufficient_" + key)
		candidate[key] -= amount
		amount = int(reward.get(key, 0))
		if amount > int(_options[key + "_max"]) - int(candidate[key]): return _fail(key + "_overflow")
		candidate[key] += amount
	for item in cost.get("items", []):
		var remaining = int(item.quantity)
		var qualities = [int(item.get("quality", 0))]
		if item.get("quality_policy", "") == "lowest_first": qualities = [0, 1, 2, 3]
		for quality in qualities:
			for slot in candidate.slots:
				if slot.id == item.id and slot.quality == quality:
					var taken = mini(remaining, int(slot.quantity))
					slot.quantity -= taken
					remaining -= taken
		if remaining > 0: return _fail("insufficient_items")
	candidate.slots = candidate.slots.filter(func(s): return s.quantity > 0)
	for item in reward.get("items", []):
		var remaining = int(item.quantity)
		var quality = int(item.get("quality", 0))
		var maximum = int(_definitions[item.id].stack_max)
		for slot in candidate.slots:
			if slot.id == item.id and slot.quality == quality:
				var added = mini(remaining, maximum - int(slot.quantity))
				slot.quantity += added
				remaining -= added
		# Bound allocation before looping: malicious huge rewards cannot allocate huge arrays.
		if remaining > (int(_options.capacity) - candidate.slots.size()) * maximum: return _fail("inventory_full")
		while remaining > 0:
			var added = mini(remaining, maximum)
			candidate.slots.append({"id": item.id, "quality": quality, "quantity": added})
			remaining -= added
	for domain_key in domain_updates: candidate.domains[domain_key] = domain_updates[domain_key].duplicate(true)
	candidate.revision += 1
	var receipt = {"operation_id": operation_id, "fingerprint": fingerprint, "revision": candidate.revision}
	candidate.receipts[operation_id] = receipt
	if checked:
		# 原有的域早就查过，换进来的域调用方刚查过：合起来只可能是命名空间个数超限；容量上限由调用方对整份候选把关。
		if candidate.domains.size() > 10000: return _fail("domain_capacity")
		return {"ok": true, "replayed": false, "receipt": receipt.duplicate(true), "candidate": candidate}
	if not _json_safe(candidate.domains): return _fail("domain_capacity")
	if _encode({"version": VERSION, "definitions": _definitions, "options": _options, "state": candidate}).length() > MAX_SAVE_CHARS: return _fail("save_capacity")
	return {"ok": true, "replayed": false, "receipt": receipt.duplicate(true), "candidate": candidate}

func commit(expected_revision: Variant, operation_id: Variant, cost: Variant, reward: Variant, domain_updates: Variant = {}, checked_fingerprint: String = "") -> Dictionary:
	var result = preview(expected_revision, operation_id, cost, reward, domain_updates, checked_fingerprint)
	if not result.ok or result.get("replayed", false): return result
	_state = result.candidate.duplicate(true)
	result.erase("candidate")
	return result

func to_json() -> String:
	return _encode({"version": VERSION, "definitions": _definitions, "options": _options, "state": _state})

## 照同一份配置另起一个引擎并直接接过状态（2026-11-07 卡顿修复，只给已经校验过的会话账本提交前用）：
## 配置只读、共用；状态深拷贝并把整数字段规整好，和 load_json 读入后的样子一样。读档仍走 load_json 完整校验。
func trusted_copy(state: Dictionary):
	var copy = get_script().new()
	copy._definitions = _definitions
	copy._options = _options
	copy._state = state.duplicate(true)
	for key in ["revision", "money", "stamina"]: copy._state[key] = int(copy._state[key])
	for slot in copy._state.slots:
		slot.quantity = int(slot.quantity)
		slot.quality = int(slot.quality)
	return copy

func load_json(text: String) -> Dictionary:
	if _state.is_empty(): return _fail("not_configured")
	if text.length() > MAX_SAVE_CHARS: return _fail("save_too_large")
	var parser = JSON.new()
	if parser.parse(text) != OK: return _fail("invalid_json")
	var root = parser.data
	if not root is Dictionary or not _keys(root, ["version", "definitions", "options", "state"]) or root.size() != 4: return _fail("invalid_save")
	if not _integer(root.version, VERSION, VERSION): return _fail("unsupported_version")
	if _encode(root.definitions) != _encode(_definitions) or _encode(root.options) != _encode(_options): return _fail("configuration_mismatch")
	var s = root.state
	if not s is Dictionary or not _keys(s, ["revision", "money", "stamina", "slots", "domains", "receipts"]) or s.size() != 6: return _fail("invalid_state")
	if not _integer(s.revision) or not _integer(s.money, 0, _options.money_max) or not _integer(s.stamina, 0, _options.stamina_max): return _fail("invalid_resources")
	if not s.slots is Array or s.slots.size() > _options.capacity: return _fail("invalid_slots")
	for slot in s.slots:
		if not slot is Dictionary or not _keys(slot, ["id", "quantity", "quality"]) or slot.size() != 3: return _fail("invalid_slot")
		if not slot.id is String or not _definitions.has(slot.id) or not _integer(slot.quantity, 1, _definitions[slot.id].stack_max) or not _integer(slot.quality, 0, 3): return _fail("invalid_slot")
	if not s.domains is Dictionary or not _json_safe(s.domains): return _fail("invalid_domains")
	for domain_key in s.domains:
		if not _id(domain_key) or not s.domains[domain_key] is Dictionary: return _fail("invalid_namespace")
	if not s.receipts is Dictionary or s.receipts.size() != s.revision or s.receipts.size() > MAX_RECEIPTS: return _fail("invalid_receipts")
	var revisions = {}
	for op in s.receipts:
		var r = s.receipts[op]
		if not _id(op) or not r is Dictionary or not _keys(r, ["operation_id", "fingerprint", "revision"]) or r.size() != 3: return _fail("invalid_receipt")
		if not r.operation_id is String or r.operation_id != op or not _integer(r.revision, 1, int(s.revision)) or revisions.has(int(r.revision)): return _fail("invalid_receipt")
		if not r.fingerprint is String or r.fingerprint.length() != 64: return _fail("invalid_fingerprint")
		for c in r.fingerprint:
			if not c in "0123456789abcdef": return _fail("invalid_fingerprint")
		revisions[int(r.revision)] = true
	_state = s.duplicate(true)
	# JSON numbers become floats; normalize the inventory's integer fields.
	for key in ["revision", "money", "stamina"]: _state[key] = int(_state[key])
	for slot in _state.slots:
		slot.quantity = int(slot.quantity)
		slot.quality = int(slot.quality)
	return {"ok": true}
