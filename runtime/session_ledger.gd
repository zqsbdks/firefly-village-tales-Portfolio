extends RefCounted
## Private application adapter. No legacy operation-ID commit entry point.
const SequenceEngine=preload("../core/sequenced_ledger.gd")
const WINDOW=64
var engine=SequenceEngine.new()
var save_id=""
func configure(definitions: Dictionary, options: Dictionary, identity: String) -> Dictionary:
	save_id=identity
	return engine.configure(definitions,options,save_id,1,WINDOW)
func snapshot() -> Dictionary: return engine.snapshot()
func domain_snapshot(key: String) -> Dictionary: return engine.domain_snapshot(key)
func domain_field(key: String, field: String, default_value: Variant = null) -> Variant: return engine.domain_field(key, field, default_value)
func resource_snapshot() -> Dictionary: return engine.resource_snapshot()
func to_json() -> String: return engine.to_json()
func load_json(raw: String) -> Dictionary: return engine.restore_json(raw)
## 照原样复制一份，换掉几项域数据（推进时间用，2026-11-07 卡顿修复）。
## 2026-11-15 存档越大越慢：不再整份深拷贝、整份规整，只换这几项、其余与这一版共用（见 sequenced_ledger.gd 的 with_fields_shared）。
func with_domain_fields(ns: String, fields: Dictionary) -> Dictionary:
	var r=engine.with_fields_shared(ns,fields)
	if not r.ok: return r
	var l=get_script().new()
	l.engine=r.engine
	l.save_id=save_id
	return {"ok":true,"ledger":l}
## 照原样复制一份当命令提交前的候选（2026-11-07 卡顿修复：原来转成文本再整份读回校验）。
func duplicated():
	var l=get_script().new()
	l.engine=engine.duplicate_engine()
	l.save_id=save_id
	return l
## 命令提交前的候选，和这一版共用状态、不深拷贝（2026-11-15，见 sequenced_ledger.gd 的 share_engine）。只能拿来提交，
## 不能再 with_domain_fields（那个原地改，要用 duplicated()）。
func shared():
	var l=get_script().new()
	l.engine=engine.share_engine()
	l.save_id=save_id
	return l
## 某个命名空间的只读引用（2026-11-15，轻量记账沿用没改的项用）：不复制，调用方不能改它。
func domain_ref(key: String) -> Variant: return engine._state.get("domains",{}).get(key)
## 背包格子的只读引用（2026-11-15，数物品用；resource_snapshot() 每次整份复制钱、体力、背包）：不复制，调用方不能改。
func slots_ref() -> Array: return engine._state.get("slots",[])
## 版本号和已提交序号（不复制背包）。
func counters() -> Dictionary: return {"revision":engine._state.get("revision",0),"committed_seq":engine._state.get("committed_seq",0)}
## owned：domains 是调用方刚解析出来、别处不再引用的，账本直接接过不再复制（2026-11-14 卡顿修复）；
## 传 SequenceEngine.OWNED_CANONICAL 表示还已经按 InventoryEngine._json_canonical(domains, 1) 规整好。
## 白天的轻量记账（SequenceEngine.LIGHT）：domains 已按 _json_canonical(domains, 1) 规整好且归账本所有，fingerprint 是命令指纹。
func commit_sequence_light(revision: int, seq: int, cost: Dictionary, reward: Dictionary, domains: Dictionary, fingerprint: String) -> Dictionary:
	return engine.commit_sequenced_light(revision,{"save_id":save_id,"epoch":1,"source":"host","seq":seq,"payload":{"cost":cost,"reward":reward,"domains":domains}},fingerprint)
## 报价试算（2026-11-15 买卖卡顿修复）：照轻量记账试一条只动钱、体力、背包的提交，不接过、不改账本；返回 {ok, money}。
func check_sequence_light(revision: int, seq: int, cost: Dictionary, reward: Dictionary) -> Dictionary:
	return engine.check_sequenced_light(revision,{"save_id":save_id,"epoch":1,"source":"host","seq":seq,"payload":{"cost":cost,"reward":reward,"domains":{}}})
func validate_for_save() -> Dictionary: return engine.validate_for_save()
## 空闲帧先配好提交用的空引擎（见 sequenced_ledger.gd 的 warm_resources），做了事返回 true。
func warm() -> bool: return engine.warm_resources()
func commit_sequence(revision: int, seq: int, cost: Dictionary, reward: Dictionary, domains: Dictionary, owned: Variant = false) -> Dictionary:
	return engine.commit_sequenced(revision,{"save_id":save_id,"epoch":1,"source":"host","seq":seq,"payload":{"cost":cost,"reward":reward,"domains":domains}},owned)

## Host-only day-end transaction. Slot indices refer to the unchanged pre-transaction
## backpack. Exact losses are bound into the normal hashed domain receipt. Staging
## on a fresh engine avoids id/quality aggregation taking twice from one stack.
func commit_day_end(revision: int, seq: int, cost: Dictionary, reward: Dictionary, domains: Dictionary, losses: Array) -> Dictionary:
	var Inventory=preload("../core/inventory_ledger.gd")
	var before=snapshot()
	if losses.size()>3: return {"ok":false,"error":"invalid_slot_loss"}
	if revision!=before.revision or seq!=before.committed_seq+1: return {"ok":false,"error":"day_end_sequence_mismatch"}
	if not domains.get("game") is Dictionary or not domains.game.get("last_day_end") is Dictionary or Inventory._encode(domains.game.last_day_end.get("losses"))!=Inventory._encode(losses): return {"ok":false,"error":"unbound_slot_losses"}
	var doc=JSON.parse_string(to_json()); var slots=doc.state.slots; var seen={}
	for loss in losses:
		if not loss is Dictionary or loss.size()!=5 or not Inventory._keys(loss,["slot_index","id","name","quality","quantity"]) or not Inventory._integer(loss.get("slot_index"),0,slots.size()-1) or not Inventory._integer(loss.get("quantity"),1,1): return {"ok":false,"error":"invalid_slot_loss"}
		var index=int(loss.slot_index); var slot=slots[index]
		if seen.has(index) or not loss.get("id") is String or loss.id!=slot.id or not loss.get("name") is String or loss.name!=doc.config.definitions[slot.id].name or not Inventory._integer(loss.get("quality"),0,3) or loss.quality!=slot.quality: return {"ok":false,"error":"invalid_slot_loss"}
		seen[index]=true; slot.quantity-=1
	doc.state.slots=slots.filter(func(slot): return slot.quantity>0)
	var staged=SequenceEngine.new()
	var r=staged.configure(doc.config.definitions,doc.config.options,save_id,1,WINDOW)
	if not r.ok: return r
	r=staged.restore_json(JSON.stringify(doc))
	if not r.ok: return r
	r=staged.commit_sequenced(revision,{"save_id":save_id,"epoch":1,"source":"host","seq":seq,"payload":{"cost":cost,"reward":reward,"domains":domains}})
	if not r.ok: return r
	engine=staged
	return r

## Disposable resource-only dry run using the SAME inventory engine and limits.
## It never adopts state, writes receipts, or bypasses the final full commit.
## `limit` (clear farm) caps visible stacks at the carried slots; an already overfull bag
## may still change, it just cannot gain another stack.
## 2026-11-15 买卖卡顿修复：原来每次另起一个物品引擎，把 1600 多件的物品定义整份编码、读回、再编码比对，预演完又为查存档
## 上限把定义整份编码一遍（买一件东西约 36 毫秒）。现在和提交一样走配好一次的空引擎（_resource_engine 的可信路径，账本里的
## 钱、体力、背包本来就校验过）；预演只带空的域，存档上限那道查不出别的结果（定义加背包远不到上限），用 checked 跳过。
## 余额、物品、堆叠、背包格数这些规则和错误码照旧。
const PREVIEW_CHECKED := "preview"
func preview_resources(cost:Dictionary,reward:Dictionary,limit:int=0)->Dictionary:
	var resources=resource_snapshot()
	var made=engine._resource_engine({"money":resources.money,"stamina":resources.stamina,"slots":resources.slots,"domains":{}},true)
	if not made.ok:return made
	var planned=made.engine.preview(0,"acquisition_preview",cost,reward,{},PREVIEW_CHECKED)
	if not planned.ok:return planned
	var Layout=preload("../core/inventory_layout.gd")
	var after=Layout.visible_count(planned.candidate.slots)
	if limit>0 and after>limit and after>Layout.visible_count(resources.slots):return {"ok":false,"error":"inventory_full"}
	return {"ok":true,"slots":planned.candidate.slots.duplicate(true)}

## Narrow host-only, exact full-stack disposal. The normal sequence receipt binds
## the selected pre-transaction stack; no external candidate or raw state is accepted.
func commit_fishing_discard(revision:int,seq:int,domains:Dictionary,discard:Dictionary)->Dictionary:
	var Inventory=preload("../core/inventory_ledger.gd")
	var before=resource_snapshot()
	if revision!=before.revision or seq!=before.committed_seq+1:return {"ok":false,"error":"discard_sequence_mismatch"}
	if discard.size()!=5 or not Inventory._keys(discard,["slot_index","id","name","quality","quantity"]) or not Inventory._integer(discard.get("slot_index"),0,before.slots.size()-1):return {"ok":false,"error":"invalid_discard_slot"}
	var index=int(discard.slot_index);var slot=before.slots[index]
	if not discard.get("id") is String or discard.id!=slot.id or not discard.get("name") is String or discard.name!=engine._config.definitions[slot.id].name or not Inventory._integer(discard.get("quality"),0,3) or discard.quality!=slot.quality or not Inventory._integer(discard.get("quantity"),1) or discard.quantity!=slot.quantity:return {"ok":false,"error":"stale_discard_slot"}
	var game=domains.get("game")
	if not game is Dictionary or not game.get("commands") is Dictionary:return {"ok":false,"error":"unbound_discard_slot"}
	var entry=game.commands.get("seq:%d"%seq)
	if not entry is Dictionary:return {"ok":false,"error":"unbound_discard_slot"}
	var receipt=entry.get("result")
	if not receipt is Dictionary or not receipt.get("action") is String or receipt.action!="fish_free_slot" or Inventory._encode(receipt.get("discarded"))!=Inventory._encode(discard):return {"ok":false,"error":"unbound_discard_slot"}
	var doc=JSON.parse_string(to_json());doc.state.slots.remove_at(index)
	var staged=SequenceEngine.new();var r=staged.configure(doc.config.definitions,doc.config.options,save_id,1,WINDOW)
	if not r.ok:return r
	r=staged.restore_json(JSON.stringify(doc))
	if not r.ok:return r
	r=staged.commit_sequenced(revision,{"save_id":save_id,"epoch":1,"source":"host","seq":seq,"payload":{"cost":{},"reward":{},"domains":domains}})
	if not r.ok:return r
	engine=staged
	return r
