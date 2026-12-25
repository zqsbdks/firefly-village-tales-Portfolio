extends RefCounted
## Opt-in trusted single-host protocol. Does not wrap or mutate a live v1 ledger.
const InventoryEngine = preload("inventory_ledger.gd")
const VERSION = 2
const LIMIT = 1000000000
const MAX_SAVE_CHARS = 16000000
var _config: Dictionary = {}
var _state: Dictionary = {}
var _restored = false

static func _fail(error: String) -> Dictionary:
	return {"ok": false, "error": error, "applied_now": false}

static func _exact(value: Variant, keys: Array) -> bool:
	return value is Dictionary and value.size() == keys.size() and InventoryEngine._keys(value, keys)

# Domain numbers retain v1 JSON compatibility; protocol counters are separately
# constrained to exact nonnegative integers <= LIMIT.
static func _safe(value: Variant, depth: int = 0) -> bool:
	return InventoryEngine._json_safe(value, depth)

func configure(definitions: Variant, options: Variant, save_id: Variant, epoch: Variant = 1, window: Variant = 4) -> Dictionary:
	if not _state.is_empty(): return _fail("already_configured")
	if not InventoryEngine._id(save_id) or not InventoryEngine._integer(epoch, 1) or not InventoryEngine._integer(window, 1, 10000): return _fail("invalid_protocol")
	if not _safe(definitions) or not _safe(options): return _fail("invalid_configuration")
	var engine = InventoryEngine.new()
	var result = engine.configure(definitions, options)
	if not result.ok: return result
	var root = JSON.parse_string(engine.to_json())
	_config = {"definitions": root.definitions, "options": root.options, "save_id": save_id, "epoch": int(epoch), "window": int(window)}
	_state = engine.snapshot()
	_state.erase("receipts")
	_state.merge({"committed_seq": 0, "compacted_through": 0, "recent_receipts": {}})
	return {"ok": true}

func snapshot() -> Dictionary:
	return _state.duplicate(true)

# Defensive narrow reads; no candidate adoption, memo, or validation bypass.
func resource_snapshot() -> Dictionary:
	var selected={}
	for key in ["money","stamina","slots","revision","committed_seq","compacted_through"]:
		if _state.has(key): selected[key]=_state[key]
	return selected.duplicate(true)

func domain_snapshot(key: String) -> Dictionary:
	return _state.get("domains",{}).get(key,{}).duplicate(true)

## 只取域里的一项（2026-11-13 性能：domain_snapshot 深拷整个域约 90 毫秒，只要一两项时用这个）。
func domain_field(key: String, field: String, default_value: Variant = null) -> Variant:
	var v = _state.get("domains",{}).get(key,{}).get(field, default_value)
	return v.duplicate(true) if v is Dictionary or v is Array else v

func _encode(state: Dictionary, normalized: bool = false) -> String:
	if normalized:
		return JSON.stringify({"version": VERSION, "config": InventoryEngine._canonical(_config), "state": state}, "", true, true)
	return InventoryEngine._encode({"version": VERSION, "config": _config, "state": state})

func to_json() -> String:
	return _encode(_state)

# New throwaway engine with zero history; only validates resources and performs
# one transaction. No old v1 receipt is deleted from an existing v1 object.
## trusted：会话里提交前用（状态已经校验过），配好一次的空引擎共用，状态直接交过去，不再编码成文本读回校验（2026-11-07 卡顿修复）。
var _resource_template = null
func _make_template() -> Dictionary:
	var template = InventoryEngine.new()
	var made = template.configure(_config.definitions, _config.options)
	if not made.ok: return made
	_resource_template = template
	return {"ok": true}
## 空闲时先把共用的空引擎配好（2026-11-15 剩下的卡顿）：读档以后账本是新的，第一条命令提交时才配（1600 多件物品定义，
## 第 278 天的存档约 8 毫秒）。配的东西和提交时现配的一样；配好返回 true，已有、没配置或配不成返回 false（提交时照旧现配、报错）。
func warm_resources() -> bool:
	if _resource_template != null or _config.is_empty(): return false
	return _make_template().ok
func _resource_engine(state: Dictionary, trusted: bool = false) -> Dictionary:
	if trusted:
		if _resource_template == null:
			var made = _make_template()
			if not made.ok: return made
		var trusted_resources = {}
		for key in ["money", "stamina", "slots", "domains"]: trusted_resources[key] = state[key]
		trusted_resources.merge({"revision": 0, "receipts": {}})
		return {"ok": true, "engine": _resource_template.trusted_copy(trusted_resources)}
	var engine = InventoryEngine.new()
	var result = engine.configure(_config.definitions, _config.options)
	if not result.ok: return result
	var resources = {}
	for key in ["money", "stamina", "slots", "domains"]: resources[key] = state[key]
	resources.merge({"revision": 0, "receipts": {}})
	result = engine.load_json(InventoryEngine._encode({"version": 1, "definitions": _config.definitions, "options": _config.options, "state": resources}))
	if not result.ok: return result
	return {"ok": true, "engine": engine}

func preview_sequenced(expected_revision: Variant, envelope: Variant) -> Dictionary:
	return _preview_sequenced(expected_revision, envelope, 0)
const OWNED := 2
## 换进来的域调用方刚用 InventoryEngine._json_canonical(域, 1) 做好（已校验、已规整、别处不再引用），这里不再整份走一遍。
const OWNED_CANONICAL := 3
## 白天的轻量记账（2026-11-14 卡顿第一档，照星露谷“白天改内存、夜里整份写盘”）：同 OWNED_CANONICAL，另外
## 不再为这一条整份编码算指纹（收据指纹用调用方给的命令指纹，同样 64 位十六进制，只用于同一编号不重复结算），
## 也不再逐条做存档容量检查；整份合法性和容量在写盘前由 validate_for_save() 一次查完，不通过就不写盘。
const LIGHT := 4
## 报价试算（见 _check_commit）：同 LIGHT 的检查，不建候选。
const CHECK := 5
var _light_fingerprint := ""

## mode：0 公开预览（候选整份深拷贝，与当前状态互不相干）；1 提交用（候选只浅拷贝，没换的域与当前状态共用，
## 提交时直接接过，不再深拷贝；换进来的域深拷贝一份）；2 同 1，但调用方保证换进来的域是刚解析出来、别处不再引用的，直接接过。
## 2026-11-14 卡顿修复：原来一次提交把整份状态深拷贝七八遍（约 6 毫秒），结论和校验顺序不变。
func _preview_sequenced(expected_revision: Variant, envelope: Variant, mode: int) -> Dictionary:
	if _state.is_empty(): return _fail("not_configured")
	if not InventoryEngine._integer(expected_revision) or not _exact(envelope, ["save_id", "epoch", "source", "seq", "payload"]): return _fail("invalid_envelope")
	if not InventoryEngine._id(envelope.save_id) or not InventoryEngine._integer(envelope.epoch, 1) or not InventoryEngine._integer(envelope.seq, 1) or not envelope.source is String: return _fail("invalid_identity")
	if envelope.save_id != _config.save_id: return _fail("foreign_save")
	if envelope.epoch < _config.epoch: return _fail("epoch_retired")
	if envelope.epoch != _config.epoch: return _fail("epoch_mismatch")
	if envelope.source != "host": return _fail("foreign_source")
	# Retired payload is deliberately NOT compared, trusted or applied.
	if envelope.seq <= _state.compacted_through: return _fail("request_retired")
	if not _exact(envelope.payload, ["cost", "reward", "domains"]): return _fail("invalid_payload")
	# 合法性检查和编码前的规整一遍做完（结论、编码都和原来的 _safe + _encode 一样）。
	var canonical_payload
	if mode >= OWNED_CANONICAL and envelope.payload.domains is Dictionary:
		canonical_payload = {"cost": InventoryEngine._canonical_checked(envelope.payload.cost, 1), "reward": InventoryEngine._canonical_checked(envelope.payload.reward, 1), "domains": envelope.payload.domains}
		if is_same(canonical_payload.cost, InventoryEngine._BAD) or is_same(canonical_payload.reward, InventoryEngine._BAD): return _fail("invalid_payload")
	else:
		canonical_payload = InventoryEngine._canonical_checked(envelope.payload)
		if is_same(canonical_payload, InventoryEngine._BAD): return _fail("invalid_payload")
	var payload_text = "" if mode >= LIGHT else JSON.stringify(canonical_payload, "", true, true)
	var fingerprint = _light_fingerprint if mode >= LIGHT else payload_text.sha256_text()
	var key = str(int(envelope.seq))
	if envelope.seq <= _state.committed_seq:
		if not _state.recent_receipts.has(key): return _fail("missing_receipt")
		var receipt = _state.recent_receipts[key]
		if fingerprint != receipt.fingerprint: return _fail("sequence_conflict")
		return {"ok": true, "replayed": true, "applied_now": false, "receipt": receipt.duplicate(true)}
	if envelope.seq != _state.committed_seq + 1: return _fail("sequence_gap")
	if expected_revision != _state.revision: return _fail("revision_conflict")
	if _state.revision >= LIMIT or _state.committed_seq >= LIMIT: return _fail("counter_limit")
	var p = envelope.payload
	if mode == CHECK: return _check_commit(p, fingerprint)
	if mode != 0: return _preview_commit(p, fingerprint, key, -1 if mode == LIGHT else payload_text.length(), mode >= OWNED)
	var engine_result = _resource_engine(_state, true)
	if not engine_result.ok: return engine_result
	# 2026-11-10 越玩越慢修复：payload 上面刚整份查过合法性、算过指纹，物品引擎不再各重复一遍；容量由下面的 _within_capacity 把关。
	var result = engine_result.engine.commit(0, "single_step", p.cost, p.reward, p.domains, fingerprint)
	if not result.ok: return result
	var candidate = _state.duplicate(true)
	var resources = engine_result.engine.snapshot()
	for field in ["money", "stamina", "slots", "domains"]: candidate[field] = resources[field]
	candidate.revision += 1
	candidate.committed_seq += 1
	var receipt = {"seq": candidate.committed_seq, "revision": candidate.revision, "fingerprint": fingerprint}
	candidate.recent_receipts[key] = receipt
	_trim(candidate, maxi(candidate.compacted_through, candidate.committed_seq - int(_config.window)))
	if not _within_capacity(candidate, p.domains, payload_text.length()): return _fail("save_capacity")
	return {"ok": true, "replayed": false, "applied_now": false, "receipt": receipt.duplicate(true), "candidate": candidate}

## 候选合法且整份编码不超上限（2026-11-10 越玩越慢修复）。结论和原来的
## `_safe(candidate) and _encode(candidate).length() <= MAX_SAVE_CHARS` 一样，只是不再把这次换进来的域重走两遍：
## - 合法性：换进来的域刚随 payload 整份查过（在 payload 里和在候选里嵌套深度相同），这里把它们换成空表只查其余部分；
## - 长度：候选编码 = 其余部分的编码里把空表换回这些域的编码，这些域的编码都是 payload 编码的子串，
##   所以整份长度不超过“配置编码＋其余部分编码＋payload 编码”再加几十个字的包装；这个上界不超上限就一定没超，
##   上界超了再照原来的办法整份编码量一次。
var _config_chars := -1
## 整份编码长度的上界（2026-11-12 卡顿排查）：提交时容量检查已经算过（上界或整份编码的长度），读档时是文本长度，复制品原样带着。
## 换域字段（每过游戏内 10 分钟推进一次时间）时据此按“新旧字段编码长度之差”推算，不再为核对上限把整份状态重新编码一遍（约 9 毫秒）。
## -1 表示不知道，那就照原来的办法整份编码量一次。上界只会偏大不会偏小，所以只会多做整份检查，不会漏掉超限。
var _size_bound := -1
var _last_bound := -1
func _within_capacity(candidate: Dictionary, updated: Dictionary, payload_chars: int) -> bool:
	var rest = candidate.duplicate()
	rest.domains = candidate.domains.duplicate()
	for key in updated: rest.domains[key] = {}
	if not _safe(rest): return false
	if _config_chars < 0: _config_chars = InventoryEngine._encode(_config).length()
	var bound = _config_chars + InventoryEngine._encode(rest).length() + payload_chars + 64
	if bound <= MAX_SAVE_CHARS:
		_last_bound = bound
		return true
	var exact = _encode(candidate).length()
	_last_bound = exact
	return exact <= MAX_SAVE_CHARS

## 报价试算（CHECK，2026-11-15 剩下的卡顿）：和 _preview_commit 同一套物品引擎检查、同样的错误码，只是不建候选状态
## （不复制收据表、不整理、不再深拷贝物品引擎的结果），成功时返回 {ok, money}。报价不换域（domains 是空的），
## _preview_commit 在物品引擎之后的检查（域个数上限、轻量记账不查的容量）对它都不会失败，所以结论一样。
## 商店、出货箱窗口逐件报价，背包 30 件时原来这一步合计约 6 毫秒。
## 2026-11-15 逐件报价再省一步：同一版状态（没换状态、版本号、钱、体力、背包）下逐件试算共用同一个物品引擎副本
## （原来每件都把背包深拷贝、规整一遍再试算，约占每件报价的一半）。试算（preview）只建候选、不改引擎自己的状态，所以能共用。
var _check_engine = null
var _check_of := {}
func _check_commit(p: Dictionary, fingerprint: String) -> Dictionary:
	var shells = {}
	for domain_key in p.domains: shells[domain_key] = {} if p.domains[domain_key] is Dictionary else p.domains[domain_key]
	var check_key := [_state.revision, _state.money, _state.stamina, _state.slots.hash()]  # 背包按内容（引擎内建哈希），原地改了也认得出
	if _check_engine == null or not is_same(_check_of.get("state"), _state) or _check_of.get("key") != check_key:
		var engine_result = _resource_engine({"money": _state.money, "stamina": _state.stamina, "slots": _state.slots, "domains": {}}, true)
		if not engine_result.ok: return engine_result
		_check_engine = engine_result.engine
		_check_of = {"state": _state, "key": check_key}
	var result = _check_engine.preview(0, "single_step", p.cost, p.reward, shells, fingerprint)
	if not result.ok or result.get("replayed", false): return result
	var count = _state.domains.size()
	for domain_key in p.domains:
		if not _state.domains.has(domain_key): count += 1
	if count > 10000: return _fail("domain_capacity")
	return {"ok": true, "money": int(result.candidate.money)}

## 提交时的候选（见 _preview_sequenced 的 mode）：物品引擎只带钱、体力、背包和换进来的域的空壳
## （校验顺序、错误码和原来一样），没换的域原样共用；候选里的收据表单独复制，失败时当前状态不受影响。
func _preview_commit(p: Dictionary, fingerprint: String, key: String, payload_chars: int, owned: bool) -> Dictionary:
	var shells = {}
	for domain_key in p.domains: shells[domain_key] = {} if p.domains[domain_key] is Dictionary else p.domains[domain_key]
	var engine_result = _resource_engine({"money": _state.money, "stamina": _state.stamina, "slots": _state.slots, "domains": {}}, true)
	if not engine_result.ok: return engine_result
	var result = engine_result.engine.commit(0, "single_step", p.cost, p.reward, shells, fingerprint)
	if not result.ok: return result
	var domains = _state.domains.duplicate()
	for domain_key in p.domains: domains[domain_key] = p.domains[domain_key] if owned else p.domains[domain_key].duplicate(true)
	if domains.size() > 10000: return _fail("domain_capacity")
	var resources = engine_result.engine.snapshot()
	var candidate = _state.duplicate()
	for field in ["money", "stamina", "slots"]: candidate[field] = resources[field]
	candidate.domains = domains
	candidate.recent_receipts = _state.recent_receipts.duplicate(true)
	candidate.revision += 1
	candidate.committed_seq += 1
	var receipt = {"seq": candidate.committed_seq, "revision": candidate.revision, "fingerprint": fingerprint}
	candidate.recent_receipts[key] = receipt
	_trim(candidate, maxi(candidate.compacted_through, candidate.committed_seq - int(_config.window)))
	if payload_chars < 0: _last_bound = _size_bound  # 轻量记账：容量留到写盘前查（validate_for_save）
	elif not _within_capacity(candidate, p.domains, payload_chars): return _fail("save_capacity")
	return {"ok": true, "replayed": false, "applied_now": false, "receipt": receipt.duplicate(true), "candidate": candidate}

## owned：换进来的域是调用方刚解析出来、别处不再引用的（会话命令提交用），直接接过不再复制；
## 传 OWNED_CANONICAL 表示还已经按 _json_canonical 规整好。
func commit_sequenced(expected_revision: Variant, envelope: Variant, owned: Variant = false) -> Dictionary:
	var mode = OWNED_CANONICAL if owned is int and owned == OWNED_CANONICAL else (OWNED if owned is bool and owned else 1)
	var result = _preview_sequenced(expected_revision, envelope, mode)
	if not result.ok or result.get("replayed", false): return result
	_state = result.candidate
	_size_bound = _last_bound
	result.erase("candidate")
	result.applied_now = true
	return result

## 轻量记账的提交（见 LIGHT）：fingerprint 是这条命令自己的指纹（64 位十六进制）。
func commit_sequenced_light(expected_revision: Variant, envelope: Variant, fingerprint: String) -> Dictionary:
	if fingerprint.length() != 64: return _fail("invalid_fingerprint")
	_light_fingerprint = fingerprint
	var result = _preview_sequenced(expected_revision, envelope, LIGHT)
	_light_fingerprint = ""
	if not result.ok or result.get("replayed", false): return result
	_state = result.candidate
	_size_bound = _last_bound
	result.erase("candidate")
	result.applied_now = true
	return result

## 报价试算（2026-11-15 买卖卡顿修复）：和 commit_sequenced_light 同一套检查、同样的错误码，但不接过候选、不改状态；
## 成功时返回 {ok, money}（试算后的钱）。候选只浅拷贝，没换的域与当前状态共用，这里只读不改。
func check_sequenced_light(expected_revision: Variant, envelope: Variant) -> Dictionary:
	_light_fingerprint = "0".repeat(64)
	var result = _preview_sequenced(expected_revision, envelope, CHECK)
	_light_fingerprint = ""
	if not result.ok or result.get("replayed", false): return result
	return {"ok": true, "money": int(result.money)}

## 写盘前整份检查（轻量记账把逐条的检查挪到这里）：全部是合法的 JSON 数据、整份编码不超存档上限。
## 返回 {ok, chars}；chars 是整份编码长度，顺便把容量上界更新成准确值。
func validate_for_save() -> Dictionary:
	if _state.is_empty(): return _fail("not_configured")
	if not _safe(_state): return _fail("invalid_state")
	var chars = _encode(_state).length()
	if chars > MAX_SAVE_CHARS: return _fail("save_capacity")
	_size_bound = chars
	return {"ok": true, "chars": chars}

func _trim(candidate: Dictionary, through: int) -> void:
	for key in candidate.recent_receipts.keys():
		if int(key) <= through: candidate.recent_receipts.erase(key)
	candidate.compacted_through = through

func prepare_checkpoint(expected_revision: Variant, through_seq: Variant) -> Dictionary:
	if _state.is_empty(): return _fail("not_configured")
	if not InventoryEngine._integer(expected_revision) or not InventoryEngine._integer(through_seq): return _fail("invalid_checkpoint")
	if expected_revision != _state.revision: return _fail("revision_conflict")
	if through_seq < _state.compacted_through or through_seq > _state.committed_seq: return _fail("invalid_watermark")
	if _state.revision >= LIMIT: return _fail("counter_limit")
	var candidate = _state.duplicate(true)
	_trim(candidate, int(through_seq))
	candidate.revision += 1
	if not _safe(candidate) or _encode(candidate).length() > MAX_SAVE_CHARS: return _fail("save_capacity")
	return {"ok": true, "candidate": candidate}

func commit_checkpoint(expected_revision: Variant, through_seq: Variant) -> Dictionary:
	# Accept only a watermark, never a caller-generated resource candidate.
	var result = prepare_checkpoint(expected_revision, through_seq)
	if not result.ok: return result
	_state = result.candidate.duplicate(true)
	_size_bound = -1
	return {"ok": true, "revision": _state.revision}

## 会话里照原样复制一份当提交前的候选（2026-11-07 卡顿修复）：同一份配置（只读，共用），状态深拷贝；
## 原账本已经校验过，复制品不再重复校验。读档仍走 restore_json。
func duplicate_engine():
	var copy = get_script().new()
	copy._config = _config
	copy._state = _state.duplicate(true)
	copy._restored = _restored
	copy._resource_template = _resource_template
	copy._config_chars = _config_chars
	copy._size_bound = _size_bound
	return copy

## 会话命令提交前的候选（2026-11-15 买卖卡顿修复，原来照 duplicate_engine 整份深拷贝，第 113 天的存档约 2 毫秒）：新引擎直接共用
## 这一版的状态。提交都是另建候选再整份换上（_preview_commit；会话账本的 commit_day_end、commit_fishing_discard 另起引擎），
## 不原地改状态，失败时这一版原样不动；只有 replace_domain_fields 原地改，它照旧在 duplicate_engine 深拷贝出来的副本上做。
func share_engine():
	var copy = get_script().new()
	copy._config = _config
	copy._state = _state
	copy._restored = _restored
	copy._resource_template = _resource_template
	copy._config_chars = _config_chars
	copy._size_bound = _size_bound
	return copy

## 换掉某个命名空间里的几项域数据（2026-11-07 卡顿修复，只给会话推进时间用：时钟、牧场随时间走，不是经济操作，不记收据）。
## 只能用在 duplicate_engine 得到的复制品上；新数据要是合法的 JSON 数据，整份大小照旧受上限约束。
func replace_domain_fields(ns: String, fields: Dictionary) -> Dictionary:
	if _state.is_empty(): return _fail("not_configured")
	if not _state.get("domains", {}).get(ns) is Dictionary: return _fail("invalid_namespace")
	if not _safe(fields): return _fail("invalid_domains")
	# 容量：按新旧字段编码长度之差推算整份大小的上界（见 _size_bound），上界不超上限就不再整份编码。
	var delta := 0
	for key in fields:
		var old = _state.domains[ns].get(key)
		delta += InventoryEngine._encode(fields[key]).length() - (InventoryEngine._encode(old).length() if old != null else -(str(key).length() + 4))
	for key in fields: _state.domains[ns][key] = fields[key].duplicate(true) if fields[key] is Dictionary or fields[key] is Array else fields[key]
	# 命令提交可带整数值的浮点域，不能假设旧状态已规范化；只做一遍全状态规范化，编码时复用。
	_state = InventoryEngine._canonical(_state)
	if _size_bound >= 0 and _size_bound + delta <= MAX_SAVE_CHARS:
		_size_bound += maxi(delta, 0)  # 只增不减：上界只会偏大
		return {"ok": true}
	var exact = _encode(_state, true).length()
	if exact > MAX_SAVE_CHARS: return _fail("save_capacity")
	_size_bound = exact
	return {"ok": true}

## 推进时间换几项域数据（2026-11-15 存档越大越慢，代替 duplicate_engine + replace_domain_fields）：新状态只浅拷贝
## 状态、域表、这个命名空间三层，换进来的几项规整后放进去，其余与当前状态共用（状态从不原地改）。原来整份深拷贝再整份规整，
## 第 280 天的存档每过游戏内 10 分钟要十来毫秒。没换的项不再顺手规整（写盘编码时照样规整，写出的文本一样）。
## 合法性、容量检查和 replace_domain_fields 一样。返回 {ok, engine}（新引擎），当前引擎不动。
func with_fields_shared(ns: String, fields: Dictionary) -> Dictionary:
	if _state.is_empty(): return _fail("not_configured")
	if not _state.get("domains", {}).get(ns) is Dictionary: return _fail("invalid_namespace")
	if not _safe(fields): return _fail("invalid_domains")
	var delta := 0
	for key in fields:
		var old = _state.domains[ns].get(key)
		delta += InventoryEngine._encode(fields[key]).length() - (InventoryEngine._encode(old).length() if old != null else -(str(key).length() + 4))
	var state = _state.duplicate(false)
	state.domains = _state.domains.duplicate(false)
	state.domains[ns] = _state.domains[ns].duplicate(false)
	for key in fields: state.domains[ns][key] = InventoryEngine._canonical(fields[key])
	var copy = share_engine()
	copy._state = state
	if _size_bound >= 0 and _size_bound + delta <= MAX_SAVE_CHARS:
		copy._size_bound = _size_bound + maxi(delta, 0)
		return {"ok": true, "engine": copy}
	var exact = _encode(state).length()
	if exact > MAX_SAVE_CHARS: return _fail("save_capacity")
	copy._size_bound = exact
	return {"ok": true, "engine": copy}

func restore_json(text: String) -> Dictionary:
	# Trusted recovery only, never an in-session state replacement API.
	if _state.is_empty(): return _fail("not_configured")
	if _restored or _state.revision != 0: return _fail("restore_requires_fresh_instance")
	if text.length() > MAX_SAVE_CHARS: return _fail("save_too_large")
	var parser = JSON.new()
	if parser.parse(text) != OK: return _fail("invalid_json")
	var root = parser.data
	if not _exact(root, ["version", "config", "state"]) or not _safe(root): return _fail("invalid_save")
	if not InventoryEngine._integer(root.version, VERSION, VERSION): return _fail("unsupported_version")
	if InventoryEngine._encode(root.config) != InventoryEngine._encode(_config): return _fail("configuration_mismatch")
	var s = root.state
	if not _exact(s, ["revision", "money", "stamina", "slots", "domains", "committed_seq", "compacted_through", "recent_receipts"]): return _fail("invalid_state")
	if not InventoryEngine._integer(s.revision) or not InventoryEngine._integer(s.committed_seq, 0, int(s.revision)) or not InventoryEngine._integer(s.compacted_through, maxi(0, int(s.committed_seq) - int(_config.window)), int(s.committed_seq)): return _fail("invalid_watermark")
	if not s.recent_receipts is Dictionary or s.recent_receipts.size() != s.committed_seq - s.compacted_through: return _fail("invalid_receipts")
	var last_revision = int(s.compacted_through)
	for seq in range(int(s.compacted_through) + 1, int(s.committed_seq) + 1):
		var receipt = s.recent_receipts.get(str(seq))
		if not _exact(receipt, ["seq", "revision", "fingerprint"]): return _fail("missing_receipt")
		if not InventoryEngine._integer(receipt.seq, seq, seq) or not InventoryEngine._integer(receipt.revision, last_revision + 1, int(s.revision)): return _fail("invalid_receipt")
		if not receipt.fingerprint is String or receipt.fingerprint.length() != 64: return _fail("invalid_fingerprint")
		for c in receipt.fingerprint:
			if not c in "0123456789abcdef": return _fail("invalid_fingerprint")
		last_revision = int(receipt.revision)
	var resource_result = _resource_engine(s)
	if not resource_result.ok: return resource_result
	_state = InventoryEngine._canonical(s)
	_restored = true
	_size_bound = text.length() + 64
	return {"ok": true}
