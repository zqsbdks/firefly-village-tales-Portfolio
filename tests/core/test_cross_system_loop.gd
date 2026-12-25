extends SceneTree
const Loop = preload("res://examples/cross_system_loop.gd")
var checks=0
var failures=0
func check(value: bool,label: String) -> bool:
	checks+=1
	if not value:
		failures+=1
		printerr("CHECK_FAILED: ",label)
	return value
func run(h,op: String,action: String) -> bool:
	var r=h.execute(op,action)
	return check(r.get("ok",false),op+": "+str(r))
func fresh(cap: int=20):
	var h=Loop.new()
	var result=h.configure(cap)
	if not check(result.ok,"configure: "+str(result)): return null
	return h
func finish() -> void:
	print("cross_system_loop checks=",checks," failures=",failures)
	quit(1 if failures else 0)
func plant(h) -> void:
	run(h,"till","till"); run(h,"sow","sow")
func pass_day(h,day: int) -> void:
	run(h,"water:"+str(day),"water")
	run(h,"end:"+str(day),"end_day")
func _initialize() -> void:
	var args=OS.get_cmdline_user_args()
	if args.has("--write-checkpoint"):
		var h=fresh(); plant(h); pass_day(h,1)
		var file=FileAccess.open("user://cross_checkpoint.json",FileAccess.WRITE)
		check(file!=null,"checkpoint writable")
		if file: file.store_string(h.ledger.to_json()); file.close()
		finish(); return
	if args.has("--resume-checkpoint"):
		var h=Loop.new()
		if check(h.configure(20,FileAccess.get_file_as_string("user://cross_checkpoint.json")).ok,"separate process resume"):
			check(JSON.parse_string(h.snapshot().clock).state.day==2,"reopened day2")
			for day in range(2,4): pass_day(h,day)
			run(h,"harvest","harvest"); run(h,"cook","cook"); run(h,"gift","gift")
		finish(); return
	var h=fresh()
	if h==null: finish(); return
	var before=h.ledger.to_json()
	check(not h.execute("no_material","cook").ok,"missing recipe materials rejected")
	check(h.ledger.to_json()==before,"missing recipe rolls all state back")
	check(not h.execute("no_gift","gift").ok,"missing gift rejected")
	check(h.ledger.to_json()==before,"missing gift restores daily social chance")
	plant(h)
	run(h,"capture","capture"); run(h,"feed","feed"); run(h,"battle","battle")
	check(h.snapshot().insects.bugs.has(h.snapshot().uid),"capture UID registered")
	check(h.snapshot().battle.input.stats["攻击"]>0,"computed stats reach battle")
	check(h.snapshot().battle.snapshot.actors[0].hp<h.snapshot().battle.input.stats["血量"],"battle really advances and damages")
	var baseline=h.ledger.to_json()
	check(h.execute("capture","capture").get("replayed",false),"capture replay")
	check(h.ledger.to_json()==baseline,"capture replay no duplicate UID/catalog")
	check(not h.execute("capture","feed").ok,"conflicting ID rejected")
	check(not h.execute("second_feed","feed").ok,"same day feeding denied")
	for day in range(1,8):
		if day<=3: run(h,"water:"+str(day),"water")
		var fork=Loop.new()
		check(fork.configure(20,h.ledger.to_json()).ok,"restore before day-end candidate")
		run(fork,"end:"+str(day),"end_day")
		run(h,"end:"+str(day),"end_day")
		check(fork.ledger.to_json()==h.ledger.to_json(),"same continuation after JSON")
		var saved=h.ledger.to_json()
		var restored=Loop.new()
		if not check(restored.configure(20,saved).ok,"day %d JSON restore"%day): finish(); return
		check(restored.ledger.to_json()==saved,"exact ledger JSON day %d"%day)
		check(restored.snapshot().farm.day==day+1 and restored.snapshot().insects.day==day,"explicit date offsets day %d"%day)
		check(restored.execute("end:"+str(day),"end_day").get("replayed",false),"day-end replay")
		check(restored.ledger.to_json()==saved,"day replay immutable")
		h=restored
		if day==3:
			run(h,"harvest","harvest")
			check(h.ledger.snapshot().slots.any(func(s): return s.id=="raw" and s.quantity==2),"harvest in same bag")
			run(h,"cook","cook"); run(h,"gift","gift")
			check(h.snapshot().social.npcs.fixture_npc.points==80,"crafted meal changes affection")
			before=h.ledger.to_json()
			for action in ["harvest","cook","gift"]: check(h.execute(action,action).get("replayed",false),"chain replay "+action)
			check(h.ledger.to_json()==before,"no double XP or gift on replay")
			check(h.snapshot().progress.journal.size()==2,"exactly capture + harvest progression events")
	# Fill all spare slots after planting; failed harvest cannot consume crop or grant XP.
	var full=fresh(7); plant(full)
	for day in range(1,4): pass_day(full,day)
	var l=full.ledger
	check(l.commit(l.snapshot().revision,"fixture_fill",{},{"items":[{"id":"filler","quantity":99}]}).ok,"fixture fills seventh slot")
	before=l.to_json()
	check(not full.execute("blocked_harvest","harvest").ok,"capacity rejects harvest")
	check(l.to_json()==before,"capacity rolls crop and progression back")
	check(l.commit(l.snapshot().revision,"fixture_free",{"items":[{"id":"filler","quantity":99}]},{}).ok,"fixture frees slot")
	run(full,"blocked_harvest","harvest")
	check(full.snapshot().progress.journal.size()==1,"retry grants harvest XP exactly once")
	finish()
