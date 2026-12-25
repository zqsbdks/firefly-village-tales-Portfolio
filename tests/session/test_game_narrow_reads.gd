extends SceneTree
const FishSite=preload("res://tests/support/game_test_fishing.gd")
const S=preload("res://runtime/game_session.gd")
const E=preload("res://core/sequenced_ledger.gd")
const C=preload("res://runtime/game_config.gd")
var checks=0
var failures=0
var folder="user://gg_v10_readers_"+Crypto.new().generate_random_bytes(12).hex_encode()
func check(ok:bool,label:String):
	checks+=1
	if not ok: failures+=1;printerr("FAIL: "+label)
func subset(full:Dictionary)->Dictionary:
	var selected={}
	for key in ["money","stamina","slots","revision","committed_seq","compacted_through"]:
		if full.has(key): selected[key]=full[key]
	return selected.duplicate(true)
func contract(s,label:String):
	var before=s.ledger.to_json();var full=s.ledger.snapshot();var resources=s.ledger.resource_snapshot();var domain=s.ledger.domain_snapshot("game")
	check(var_to_str(resources)==var_to_str(subset(full)),label+" exact resource values/types")
	check(var_to_str(domain)==var_to_str(full.domains.game),label+" exact domain values/types")
	resources.slots[0].quantity=999;resources.stamina=-1
	domain.insect_ecology.origins.clear();domain.commands.clear()
	full.domains.game.production.operations.clear();full.slots.clear()
	check(s.ledger.to_json()==before,label+" all returned nested objects isolated")
	for key in ["","game2","__proto__","money"]:
		var missing=s.ledger.domain_snapshot(key);check(missing.is_empty(),label+" missing "+key);missing.extra=[]
		check(s.ledger.domain_snapshot(key).is_empty() and s.ledger.to_json()==before,label+" fresh unknown "+key)
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	var empty=E.new();check(empty.resource_snapshot().is_empty() and empty.domain_snapshot("game").is_empty(),"unconfigured reads stay empty")
	var s=S.new();check(s.new_game().ok,"new v10");s.autosave_path=folder+"/auto.json";contract(s,"fresh")
	# 旧杂草（gather_hit）2026-11-14 删了，改用开垦当一次真实提交
	var req={"plot_id":"plot_01","operation_id":"reader_till","request_seq":s.view().next_request_seq,"save_id":s._save_id}
	check(s.command("till",req).ok,"actual till publish");contract(s,"till")
	var before=s.ledger.to_json();check(s.command("till",req).get("replayed",false),"exact till replay");check(s.ledger.to_json()==before,"replay unchanged");contract(s,"replay")
	check(not s.command("craft",{"recipe_id":"fertilizer_advanced"}).ok,"missing actual craft resources");check(s.ledger.to_json()==before,"failed craft unchanged");contract(s,"failed craft")
	var quote=s.quote_craft({"recipe_id":"fertilizer_advanced"});check(quote.ok and not quote.can_commit,"actual failed quote");check(s.ledger.to_json()==before,"quote no publication")
	check(s.advance_time(1.5).ok and s.save_game(folder+"/live.json").ok,"fractional save");check(s.load_game(folder+"/live.json").ok,"reload v10");contract(s,"reload")
	# Counter/domain/receipt checks must not disappear when read APIs become narrower.
	check(s.save_game(folder+"/current.json").ok,"saved current input");var raw=FileAccess.get_file_as_string(folder+"/current.json")
	check(FishSite.start(s).ok,"active real fish");var active=s.fishing_session;before=s.ledger.to_json()
	for change in [func(p):p.state.domains.game.commands={},func(p):p.state.recent_receipts={},func(p):p.state.domains.game.insect_ecology.origins={"forged":{}}]:
		var doc=JSON.parse_string(raw);var payload=JSON.parse_string(doc.payload);change.call(payload);doc.payload=JSON.stringify(payload);doc.checksum=doc.payload.sha256_text()
		var f=FileAccess.open(folder+"/bad.json",FileAccess.WRITE);f.store_string(JSON.stringify(doc));f.close()
		check(not s.load_game(folder+"/bad.json").ok,"full untrusted validation retained")
		check(s.ledger.to_json()==before and s.fishing_session==active,"bad input preserves active object/state")
	# Deliberately internal-only type/missing-key probe, never a supported save input.
	var engine=s.ledger.engine;var original=engine._state.duplicate(true)
	engine._state.money=1.0;engine._state.stamina=2.0;engine._state.slots=[{"nested":[{"x":3.0}]}]
	var selected=engine.resource_snapshot();check(var_to_str(selected)==var_to_str(subset(engine.snapshot())),"no numeric canonicalization")
	selected.slots[0].nested[0].x=7;check(engine._state.slots[0].nested[0].x==3.0,"deep array isolation")
	engine._state.erase("money");check(not engine.resource_snapshot().has("money"),"absent resource remains absent")
	engine._state.domains.test={"mixed":[1,1.0,{"a":[false,null,"s"]}]}
	var nested=engine.domain_snapshot("test");check(var_to_str(nested)==var_to_str(engine.snapshot().domains.test),"domain exact types")
	nested.mixed[2].a.clear();check(engine._state.domains.test.mixed[2].a.size()==3,"nested domain isolated")
	engine._state=original;contract(s,"restored test-only state")
	print("Game narrow readers: %d checks / %d failures"%[checks,failures]);quit(1 if failures else 0)
