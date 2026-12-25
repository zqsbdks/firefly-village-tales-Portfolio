extends SceneTree
const FishSite=preload("res://tests/support/game_test_fishing.gd")
const Session=preload("res://runtime/game_session.gd")
const Bridge=preload("res://runtime/game_progression.gd")
const Checkpoint=preload("res://core/progression_checkpoint.gd")
const Config=preload("res://runtime/game_config.gd")
const L=preload("res://core/inventory_ledger.gd")
class CountedBridge extends Bridge:
	var calls=0
	func inspect(saved: Variant) -> Dictionary:
		calls+=1
		return super.inspect(saved)
class CountedCheckpoint extends Checkpoint:
	var checks=0
	func valid_view(v: Variant) -> bool:
		checks+=1
		return super.valid_view(v)
var checks=0
var failures=0
var folder="user://gg_perf_contract_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(v: bool,label: String):
	checks+=1
	if not v: failures+=1; push_error(label)
func envelope(p,day: int):
	var s=p.snapshot()
	return {"save_id":"save:cache","epoch":1,"source":"host","seq":s.committed_seq+1,"parent":"host:%d" % day,"event":{"event_id":"day:%d" % day,"action":"day","day":day}}
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	var s=Session.new(); check(s.new_game().ok,"new cache session"); s.autosave_path=folder+"/auto.json"
	var bridge=CountedBridge.new(); check(bridge.configure(Config.progression(),s._save_id,32).ok,"configure counted bridge")
	var saved=s._snapshot().progression; var checked=s._inspect_progression(bridge,saved)
	check(checked.ok and bridge.calls==1,"initial full inspect")
	checked.view.day=999999; var again=s._inspect_progression(bridge,saved)
	check(again.ok and again.view.day==1 and bridge.calls==1,"cache defensive copy")
	again=s._inspect_progression(bridge,saved,s._save_id)
	check(again.ok and bridge.calls==2,"explicit load identity always bypasses cache")
	var bad=saved.duplicate(true); bad.progress.checkpoint.digest="0".repeat(64)
	check(not s._inspect_progression(bridge,bad).ok and bridge.calls==3,"changed snapshot cannot reuse")
	bad=saved.duplicate(true); bad.progress.checkpoint.digest=Vector2.ZERO
	check(not s._inspect_progression(bridge,bad).ok and bridge.calls==4,"unsupported variant cannot canonical-alias cached input")
	var identity=s._save_id; s._save_id="save:different"
	check(s._inspect_progression(bridge,saved).ok and bridge.calls==5,"different host identity forces full inspector")
	s._save_id=identity
	var altered=CountedBridge.new(); var policy=Config.progression(); policy.species.fish.rank=2
	check(altered.configure(policy,identity,32).ok,"alternate valid bridge config")
	check(not s._inspect_progression(altered,saved).ok and altered.calls==1,"bridge config change does not reuse valid old result")
	check(s._progression_inspection_cache.size()==2,"one key/result only")
	check(s.save_game(folder+"/good.json").ok,"cache load fixture")
	# Poisoning private state is only a test: external load must bypass even an exact-key memo.
	s._inspect_progression(bridge,saved)
	s._progression_inspection_cache.result.view.day=999999
	check(s.load_game(folder+"/good.json").ok and s.view().day==1,"same-byte external load performs real validation not poisoned memo")
	var start=FishSite.start(s); check(start.ok,"active fish before bad-load tests")
	var original=s.ledger.to_json(); var fish=s.fishing_session
	for field in ["last_day_end","progression"]:
		var doc=JSON.parse_string(FileAccess.get_file_as_string(folder+"/good.json")); var payload=JSON.parse_string(doc.payload)
		if field=="last_day_end": payload.state.domains.game.last_day_end={"day":"bad"}
		else: payload.state.domains.game.progression.progress.checkpoint.digest="0".repeat(64)
		doc.payload=JSON.stringify(payload); doc.checksum=doc.payload.sha256_text()
		var f=FileAccess.open(folder+"/bad.json",FileAccess.WRITE); f.store_string(JSON.stringify(doc)); f.close()
		check(not s.load_game(folder+"/bad.json").ok and s.ledger.to_json()==original and s.fishing_session==fish,"failed load retains live activity and v7 validation "+field)
	# Checkpoint memo is nonserialized, one-entry, and only internal exact candidates reuse.
	var p=CountedCheckpoint.new(); check(p.configure(Config.progression().rules,"save:cache",1,2).ok,"checkpoint configured")
	for day in range(1,7):
		var state=p.snapshot()
		if state.tail.size()==2:
			var preparation=p.prepare_checkpoint(state.revision,state.committed_seq); check(preparation.ok,"prepare checkpoint")
			var prior=p.checks; check(p.commit_checkpoint(state.revision,state.committed_seq).ok and p.checks==prior,"commit reuses exactly checked checkpoint candidate")
			state=p.snapshot()
		var event=envelope(p,day); var plan=p.plan_sequenced(state.revision,event,{})
		check(plan.ok,"valid plan")
		var prior=p.checks; plan.view.day=999999; plan.candidate.tail.clear()
		check(p.adopt_plan(state.revision,event,{}).ok and p.checks==prior and p.view().day==day,"adoption recomputes intent and safely reuses exact validated memo")
		check(p._verified_rebuild.size()==2 and not p.snapshot().has("_verified_rebuild"),"bounded private memo not serialized")
		var rebuilt=p.rebuild(p.snapshot()); check(rebuilt.ok and p.checks==prior+1,"direct rebuild never bypasses full validation")
		prior=p.checks; check(p.load_v2_snapshot(p.snapshot()).ok and p.checks==prior+1,"load snapshot never bypasses full validation")
		var corrupted=p.snapshot(); corrupted.checkpoint.digest="0".repeat(64)
		p._verified_rebuild={"key":L._encode(corrupted),"result":{"ok":true,"view":p.view()}}
		check(not p.rebuild(corrupted).ok and not p.load_v2_snapshot(corrupted).ok,"poisoned memo cannot authorize malformed direct load")
		p._verified_rebuild={}
	print("GAME_PERF_CACHE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
