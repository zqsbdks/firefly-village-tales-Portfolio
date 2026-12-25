extends SceneTree
const Session=preload("res://runtime/game_session.gd")
var checks=0
var failures=0
var folder="user://gg_game_time_%d_%s" % [OS.get_process_id(),Crypto.new().generate_random_bytes(8).hex_encode()]
func check(value: bool,label: String):
	checks+=1
	if not value: failures+=1; push_error(label)
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	var s=Session.new(); check(s.new_game().ok,"new time game")
	s.autosave_path=folder+"/auto.json"
	check(s.advance_time(4).ok and s.view().minute==360,"partial tick buffered")
	check(s.save_game(folder+"/manual.json").ok,"partial tick save")
	var loaded=Session.new(); check(loaded.load_game(folder+"/manual.json").ok,"partial tick load")
	check(loaded.advance_time(6).ok and loaded.view().minute==370,"saved4 plus new6 advances at same boundary")
	check(s.advance_time(6).ok and s.view().minute==370,"uninterrupted4plus6")
	check(s._snapshot().clock==loaded._snapshot().clock,"save/load elapsed equivalence")
	var rev=loaded.ledger.snapshot().revision
	check(loaded.advance_time(.5).ok and loaded.advance_time(100,true).ok,"pause while fractional time buffered")
	check(loaded._elapsed==.5 and loaded.view().minute==370 and loaded.ledger.snapshot().revision==rev,"pause does not grow time or receipts")
	check(loaded.advance_time(9.5).ok and loaded.view().minute==380,"unpause completes existing fraction")
	# Timed day-end disk failure retains prior ledger AND elapsed for an explicit retry.
	var failed=Session.new(); failed.new_game(); failed.autosave_path=folder+"/missing/auto.json"
	check(failed.command("tree_plant",{"plot_id":"orchard_01"}).ok,"tree before time rollback")
	var before=failed.ledger.to_json(); var old_seq=failed.view().next_request_seq
	check(not failed.advance_time(1200).ok,"26h autosave fails")
	check(failed.ledger.to_json()==before and failed.view().day==1 and failed.view().trees[0].growth==0,"clock and orchard rollback")
	check(failed._elapsed==1200 and failed.view().next_request_seq==old_seq,"failed time and sequence retained")
	check(not failed.advance_time(0).ok and failed._elapsed==1200 and failed.ledger.to_json()==before,"unchanged failure retry no loss or duplication")
	failed.autosave_path=folder+"/recovered.json"
	check(failed.advance_time(0).ok,"zero-delta recover accumulated day")
	check(failed.view().day==2 and failed.view().trees[0].growth==1 and failed._elapsed==0 and failed.view().stamina==150,"exactly one timed settlement preserves timeout recovery")
	var after=failed.ledger.to_json()
	check(failed.advance_time(0).ok and failed.ledger.to_json()==after,"retry completion no extra settlement")
	var reopened=Session.new(); check(reopened.load_game(folder+"/recovered.json").ok and reopened.view().day==2,"recovered autosave durable")
	# A manual save during failure may hold pending26h; load must settle even with delta0.
	var pending=Session.new(); pending.new_game(); pending.autosave_path=folder+"/missing/auto.json"
	check(not pending.advance_time(1200).ok,"pending setup failed autosave")
	check(pending.save_game(folder+"/pending.json").ok,"save retained pending time")
	var retry=Session.new(); check(retry.load_game(folder+"/pending.json").ok,"load complete pending-day snapshot")
	retry.autosave_path=folder+"/pending_recovered.json"
	check(retry.advance_time(0).ok and retry.view().day==2 and retry.view().stamina==150,"loaded pending day settles without fresh10sec")
	# Failed ordinary save never clears runtime's partial time.
	var fraction=Session.new(); fraction.new_game(); fraction.advance_time(4)
	check(not fraction.save_game(folder+"/missing/manual.json").ok and fraction._elapsed==4,"failed manual save retains fraction")
	check(fraction.advance_time(6).ok and fraction.view().minute==370,"manual-save failure timing preserved")
	print("GAME_TIME_RECOVERY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
