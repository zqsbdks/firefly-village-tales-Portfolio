extends SceneTree
## 2026-11-10 越玩越慢修复的约定：省掉的只是重复劳动，结论不变；直接的核对、读档照旧完整核对。
## 背景见 docs/systems/越玩越慢排查.md。
const FishSite=preload("res://tests/support/game_test_fishing.gd")
const Session=preload("res://runtime/game_session.gd")
const Checkpoint=preload("res://core/progression_checkpoint.gd")
const Rules=preload("res://core/progression_domain.gd")
const Sequenced=preload("res://core/sequenced_ledger.gd")
const Inventory=preload("res://core/inventory_ledger.gd")
const Config=preload("res://runtime/game_config.gd")
const L=preload("res://core/inventory_ledger.gd")
class CountedRules extends Rules:
	var applied=0
	func apply_event(current: Dictionary, e: Variant, facts: Variant) -> Dictionary:
		applied+=1
		return super.apply_event(current,e,facts)
class CountedCheckpoint extends Checkpoint:
	var checks=0
	func _init(): _rules=CountedRules.new()
	func valid_view(v: Variant) -> bool:
		checks+=1
		return super.valid_view(v)
class CountedSession extends Session:
	var rebuilds=0
	func _domains(s: Dictionary = {}, identity: String = "") -> Dictionary:
		rebuilds+=1
		return super._domains(s,identity)
var checks=0
var failures=0
func check(v: bool,label: String):
	checks+=1
	if not v: failures+=1; push_error(label); printerr("FAIL: ",label)
func envelope(p,day: int):
	var s=p.snapshot()
	return {"save_id":"save:growth","epoch":1,"source":"host","seq":s.committed_seq+1,"parent":"host:%d" % day,"event":{"event_id":"day:%d" % day,"action":"day","day":day}}
func counted() -> CountedCheckpoint:
	var p=CountedCheckpoint.new(); check(p.configure(Config.progression().rules,"save:growth",1,8).ok,"checkpoint configured")
	return p
func request(seq: int,cost: Dictionary,reward: Dictionary,domains: Dictionary) -> Dictionary:
	return {"save_id":"save:cap","epoch":1,"source":"host","seq":seq,"payload":{"cost":cost,"reward":reward,"domains":domains}}
func _initialize():
	# 一、进度检查点：内部计划只核对新来的那一条；直接核对、读档照旧从头来。
	var p=counted()
	for day in range(1,7):
		var st=p.snapshot(); var ev=envelope(p,day)
		var checks0=p.checks; var applied0=p._rules.applied
		var planned=p.plan_sequenced(st.revision,ev,{})
		var adopted=p.adopt_plan(st.revision,ev,{})
		check(planned.ok and adopted.ok and L._encode(adopted.get("cost"))==L._encode(planned.cost) and L._encode(adopted.get("reward"))==L._encode(planned.reward),"adoption hands back the cost and reward it recomputed")
		if day>1:
			check(p.checks==checks0,"internal plan on an unchanged checkpoint does not re-derive every diary page")
			# 计划、采用各自算一次这条事件，核对时只重放新来的这一条（采用时整份候选和刚才计划的一模一样，直接沿用）。
			check(p._rules.applied-applied0==3,"internal plan replays only the new tail entry, got %d" % (p._rules.applied-applied0))
	check(p.snapshot().tail.size()==6,"six events wait in the tail")
	var checks1=p.checks; var applied1=p._rules.applied
	check(p.rebuild(p.snapshot()).ok and p.checks==checks1+1 and p._rules.applied-applied1==6,"direct rebuild validates the view and replays the whole tail")
	checks1=p.checks; applied1=p._rules.applied
	check(p.load_v2_snapshot(p.snapshot()).ok and p.checks==checks1+1 and p._rules.applied-applied1==6,"direct load validates the view and replays the whole tail")
	# 改过前面任何一条，内部计划也不能跳过它。
	var tampered=p.snapshot(); tampered.tail[0].cost={"money":7,"items":[]}
	check(p.rebuild(tampered,true).get("error")=="tail_result_mismatch","internal reuse cannot skip a changed first tail entry")
	tampered=p.snapshot(); tampered.tail[5].reward={"money":7,"items":[]}
	check(p.rebuild(tampered,true).get("error")=="tail_result_mismatch","internal reuse cannot skip a changed last tail entry")
	tampered=p.snapshot(); tampered.tail[2].envelope.save_id="save:other"
	check(not p.rebuild(tampered,true).ok,"internal reuse cannot skip a foreign envelope")
	tampered=p.snapshot(); tampered.checkpoint.view.day=5
	check(p.rebuild(tampered,true).get("error")=="checkpoint_digest","digest is recomputed on every path")
	# 记着的东西被写坏，也不能让直接核对放行一份不合法的视图。
	var bad=p.snapshot(); bad.checkpoint.view.xp={"farming":-5}
	bad.checkpoint.digest=p.make_checkpoint(int(bad.checkpoint.through_seq),int(bad.checkpoint.generation),bad.checkpoint.view).digest
	var kept_view=p._verified_view; var kept_tail=p._verified_tail
	p._verified_view="%s|%s" % [bad.config_hash,bad.checkpoint.digest]
	check(p.rebuild(bad).get("error")=="invalid_view" and p.load_v2_snapshot(bad).get("error")=="invalid_view","poisoned view memo cannot authorize a direct load")
	p._verified_view=kept_view; p._verified_tail=kept_tail
	check(not p.snapshot().has("_verified_view") and not p.snapshot().has("_verified_tail"),"memos are not serialized")
	# 宿主的末尾自检：读回的字节和刚核对过的一模一样才沿用，差一点就完整核对。
	var st7=p.snapshot()
	check(p.adopt_plan(st7.revision,envelope(p,7),{}).ok,"seventh event adopted")
	var bytes=JSON.parse_string(L._encode(p.snapshot()))
	var fresh=counted(); fresh.share_verified(p)
	var c0=fresh.checks; var a0=fresh._rules.applied
	check(fresh.load_v2_snapshot(bytes,true).ok and fresh.checks==c0 and fresh._rules.applied==a0,"self-check reread of the exact verified bytes reuses the result")
	check(L._encode(fresh.view())==L._encode(p.view()) and fresh.save_json()==p.save_json(),"reread instance equals the planning instance")
	var other=counted(); other.share_verified(p)
	var changed=JSON.parse_string(L._encode(p.snapshot())); changed.tail[0].cost={"money":7,"items":[]}
	check(other.load_v2_snapshot(changed,true).get("error")=="tail_result_mismatch","shared memo cannot authorize different bytes")
	var plain=counted(); c0=plain.checks
	check(plain.load_v2_snapshot(bytes).ok and plain.checks==c0+1,"default load never reuses")
	# 接着记：新实例带着沿用来的记忆，下一条事件照样只核对新的一条。
	var st8=fresh.snapshot(); c0=fresh.checks; a0=fresh._rules.applied
	check(fresh.adopt_plan(st8.revision,envelope(fresh,8),{}).ok and fresh.checks==c0 and fresh._rules.applied-a0==2,"reread instance keeps planning incrementally")

	# 二、有序账本：容量把关的结论和整份编码量长度一样。
	var defs={"wood":{"name":"木材","stack_max":99}}
	var ledger=Sequenced.new(); check(ledger.configure(defs,{"capacity":8,"money":100},"save:cap",1,4).ok,"ledger configured")
	check(ledger.commit_sequenced(0,request(1,{},{"items":[{"id":"wood","quantity":3}]},{"game":{"n":1},"other":{"kept":[1,2,3]}})).ok,"plain commit")
	var preview=ledger.preview_sequenced(1,request(2,{"items":[{"id":"wood","quantity":1}]},{"money":5},{"game":{"n":2,"list":[1.0,2.5,"三"]}}))
	check(preview.ok and ledger._safe(preview.candidate) and ledger._encode(preview.candidate).length()<=Sequenced.MAX_SAVE_CHARS,"accepted candidate passes the full check")
	check(preview.candidate.domains.game.n==2 and preview.candidate.domains.other.kept.size()==3 and preview.candidate.money==105,"candidate carries the new and the untouched namespaces")
	var empty=ledger.preview_sequenced(1,request(2,{},{},{"big":{"text":""}}))
	var fit=Sequenced.MAX_SAVE_CHARS-ledger._encode(empty.candidate).length()
	var at_limit=ledger.preview_sequenced(1,request(2,{},{},{"big":{"text":"x".repeat(fit)}}))
	check(at_limit.ok and ledger._encode(at_limit.candidate).length()==Sequenced.MAX_SAVE_CHARS,"exactly at capacity is accepted through the exact fallback")
	at_limit={}
	check(ledger.preview_sequenced(1,request(2,{},{},{"big":{"text":"x".repeat(fit+1)}})).get("error")=="save_capacity","one character over capacity is rejected")
	check(ledger.preview_sequenced(1,request(2,{},{},{"big":{"number":INF}})).get("error")=="invalid_payload","unsafe payload is still rejected before the engine")
	var before=ledger.to_json()
	check(ledger.preview_sequenced(1,request(2,{"items":[{"id":"wood","quantity":9}]},{},{"game":{}})).get("error")=="insufficient_items" and ledger.to_json()==before,"resource rules unchanged")
	# 物品账本的“已查过”入口：命名空间个数上限照旧。
	var inv=Inventory.new(); check(inv.configure(defs,{"capacity":8}).ok,"inventory configured")
	var many={}
	for i in 10000: many["ns%d" % i]={}
	check(inv.commit(0,"fill",{},{},many).ok,"fill namespaces")
	check(inv.commit(1,"more",{},{},{"extra":{}},"f".repeat(64)).get("error")=="domain_capacity","checked entry keeps the namespace limit")
	check(inv.commit(1,"same",{},{},{"ns1":{"a":1}},"f".repeat(64)).ok and inv.domain_snapshot("ns1").a==1,"checked entry applies domain updates")

	# 三、会话：站在水边刷新视图，不再把全部系统整份重建。
	var s=CountedSession.new(); check(s.new_game().ok,"session started")
	FishSite.prepare(s)
	var first=s.view(); var pond={}
	for site in first.fishing_sites:
		if site.id=="farm_pond": pond=site
	check(pond.get("can_cast",false),"can cast at the pond "+str(pond.get("blocked_reason","")))
	var rebuilt=s.rebuilds
	var again=s.view()
	check(s.rebuilds==rebuilt and JSON.stringify(again.fishing_sites)==JSON.stringify(first.fishing_sites),"refreshing the view beside water rebuilds nothing")
	var started=FishSite.start(s)
	check(started.ok,"fishing still starts "+str(started.get("error","")))
	print("GAME_GROWTH_PERF: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
