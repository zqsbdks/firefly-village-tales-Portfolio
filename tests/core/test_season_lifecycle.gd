extends SceneTree
## Controlled mechanics fixture. Prices/weather/crops are NOT production balance.
const Loop = preload("res://examples/cross_system_loop.gd")
class YearLoop extends Loop:
	func _domains(s: Dictionary = {}) -> Dictionary:
		var d = super._domains()
		if not d.ok: return d
		var r = d.farm.configure({
			"fixture_crop":{"seed_item":"seed","product":"raw","seasons":Clock.SEASONS,"stage_days":[1,1,1],"regrow_days":2,"yield":2},
			"spring_witness":{"seed_item":"seed","product":"raw","seasons":["spring"],"stage_days":[1,1,1],"yield":2}},
			{"none":{"quality":[1,0,0,0],"bonus_chance":0,"mutation_chance":0}},
			{"fixture_plot":{"cultivable":true},"witness":{"cultivable":true}},71,"spring")
		if not r.ok: return r
		# A preplanted observation plot is explicit initial fixture state, not a player reward.
		d.farm.till("witness"); d.farm.sow("witness","spring_witness")
		var cfg = Clock.defaults()
		for season in Clock.SEASONS: cfg.weights[season]=[1,1,0,0,0,0,0]
		r=d.clock.configure(cfg)
		if not r.ok: return r
		# Base sample forces sun; rebuild source context for this fixture weather.
		var source=d.capture.snapshot()
		r=d.capture.configure(42,source.rules,source.points)
		if not r.ok: return r
		r=d.capture.begin_day(1,"spring",d.clock.snapshot().weather)
		if not r.ok: return r
		if not s.is_empty():
			for result in [d.farm.load_snapshot(s.farm),d.production.load_snapshot(s.production),d.clock.load_json(s.clock),d.capture.restore(s.capture),d.insects.load_snapshot(s.insects),d.progress.load_snapshot(s.progress)]:
				if not result.ok: return result
			r=d.social.restore(s.social,int(d.clock.snapshot().day))
			if not r.ok: return r
			if d.farm.snapshot().day!=d.clock.snapshot().day or d.capture.snapshot().day!=d.clock.snapshot().day or d.insects.snapshot().day!=d.clock.snapshot().day-1: return {"ok":false,"error":"calendar_mismatch"}
		return d
var checks=0
var failures=0
var harvested=0
var cooked=0
var sold=0
var watered=0
var rainy=0
var max_bytes=0
var started=0
func check(value: bool,label: String) -> bool:
	checks+=1
	if not value:
		failures+=1; printerr("CHECK_FAILED: ",label)
	return value
func action(h,op: String,a: String) -> bool:
	var r=h.execute(op,a)
	if not check(r.get("ok",false),op+": "+str(r)): return false
	var before=h.ledger.to_json()
	check(h.execute(op,a).get("replayed",false),op+" replay")
	check(h.ledger.to_json()==before,op+" replay unchanged")
	return true
func quantity(h,id: String) -> int:
	var n=0
	for slot in h.ledger.snapshot().slots:
		if slot.id==id: n+=int(slot.quantity)
	return n
func metadata() -> Dictionary:
	return {"harvested":harvested,"cooked":cooked,"sold":sold,"watered":watered,"rainy":rainy}
func run_days(h,first: int,last: int):
	for day in range(first,last+1):
		var day_started=Time.get_ticks_msec()
		var d=h._domains(h.snapshot())
		if not check(d.ok,"domains day "+str(day)): return h
		check(d.clock.snapshot().day==day,"real sequential clock")
		check(d.capture.snapshot().weather==d.clock.snapshot().weather,"source weather matches clock")
		check(d.clock.calendar().season==Loop.Clock.SEASONS[int((day-1)/28)%4],"calendar season")
		if day==28: check(d.farm.stage("witness")=="harvest","rain-only spring witness matured")
		var wet=d.clock.effects().water_crops
		if wet: rainy+=1
		if d.farm.stage("fixture_plot")=="harvest":
			if action(h,"harvest:%d"%day,"harvest"): harvested+=2
			var after=h.ledger.to_json()
			check(not h.execute("second_harvest:%d"%day,"harvest").ok,"regrowing not harvestable twice")
			check(h.ledger.to_json()==after,"second harvest atomic")
			if action(h,"cook:%d"%day,"cook"): cooked+=1
			var sale=h.ledger.commit(h.ledger.snapshot().revision,"sell:%d"%day,{"items":[{"id":"meal","quantity":1}]},{"money":7})
			if check(sale.ok,"fixture sale"): sold+=1
			var sale_state=h.ledger.to_json()
			check(h.ledger.commit(h.ledger.snapshot().revision,"sell:%d"%day,{"items":[{"id":"meal","quantity":1}]},{"money":7}).ok,"sale replay")
			check(h.ledger.to_json()==sale_state,"sale replay no extra income")
		if not wet:
			if action(h,"water:%d"%day,"water"): watered+=1
		# Different operation ID repeats watering on the same day: no extra deduction.
			var water_before=quantity(h,"water")
			action(h,"water_again:%d"%day,"water")
			check(quantity(h,"water")==water_before,"same-day watering free")
		var before=h.ledger.to_json()
		check(not h.execute("missing_material:%d"%day,"cook").ok,"insufficient material")
		check(h.ledger.to_json()==before,"resource failure retains all domains")
		# Fork before settlement checks weather, RNG and date continuation after JSON.
		var fork=YearLoop.new()
		if not check(fork.configure(20,before).ok,"pre-settlement restore"): return h
		action(fork,"end:%d"%day,"end_day")
		var settle_started=Time.get_ticks_msec()
		action(h,"end:%d"%day,"end_day")
		var settle_ms=Time.get_ticks_msec()-settle_started
		check(fork.ledger.to_json()==h.ledger.to_json(),"restored deterministic continuation")
		var saved=h.ledger.to_json()
		max_bytes=maxi(max_bytes,saved.length())
		var file=FileAccess.open("user://season_daily.json",FileAccess.WRITE)
		if not check(file!=null,"daily disk save"): return h
		file.store_string(saved); file.close()
		var restored=YearLoop.new()
		if not check(restored.configure(20,FileAccess.get_file_as_string("user://season_daily.json")).ok,"daily disk JSON restore"): return h
		check(restored.ledger.to_json()==saved,"exact daily JSON")
		h=restored
		var state=h.snapshot()
		check(state.farm.day==day+1 and state.capture.day==day+1 and state.insects.day==day,"domain dates")
		check(JSON.parse_string(state.clock).state.day==day+1,"clock date")
		check(state.farm.season==Loop.Clock.SEASONS[int(day/28)%4],"clock-derived farm season")
		if day>=28: check(state.farm.plots.witness.withered,"spring crop withered at real summer transition")
		check(quantity(h,"raw")==harvested-cooked*2,"raw material conservation")
		check(quantity(h,"meal")==cooked-sold,"meal conservation")
		check(quantity(h,"water")==130-watered,"water conservation")
		check(quantity(h,"seed")==1,"one sow seed cost")
		check(h.ledger.snapshot().money==sold*7,"income conservation")
		check(state.progress.journal.size()==harvested/2,"exact one progression event per harvest")
		check(h.execute("end:%d"%day,"end_day").get("replayed",false),"durable end-day replay")
		check(h.ledger.to_json()==saved,"durable replay unchanged")
		if day%28==0:
			print("season_checkpoint settled_day=",day," save_bytes=",saved.length()," receipts=",h.ledger.snapshot().receipts.size()," progression_events=",state.progress.journal.size()," day_qa_ms=",Time.get_ticks_msec()-day_started," settlement_plus_replay_ms=",settle_ms)
	return h
func finish(h) -> void:
	print("season_lifecycle checks=",checks," failures=",failures," counters=",metadata()," receipts=",h.ledger.snapshot().receipts.size()," max_save_bytes=",max_bytes," elapsed_ms=",Time.get_ticks_msec()-started," final_sha256=",h.ledger.to_json().sha256_text())
	quit(1 if failures else 0)
func _initialize() -> void:
	started=Time.get_ticks_msec()
	var args=OS.get_cmdline_user_args()
	var h=YearLoop.new()
	if args.has("--resume-year"):
		var packet=JSON.parse_string(FileAccess.get_file_as_string("user://season_restart.json"))
		if not check(packet is Dictionary,"restart packet"): quit(1); return
		if not check(h.configure(20,packet.saved).ok,"new process restore"): quit(1); return
		for key in packet.counters: set(key,int(packet.counters[key]))
		h=run_days(h,57,112)
	else:
		if not check(h.configure().ok,"new fixture"): quit(1); return
		check(h.ledger.commit(h.ledger.snapshot().revision,"fixture_water",{},{"items":[{"id":"water","quantity":120}]}).ok,"explicit fixture supplies")
		action(h,"till","till"); action(h,"sow","sow")
		h=run_days(h,1,56 if args.has("--write-year") else 112)
		if args.has("--write-year"):
			var f=FileAccess.open("user://season_restart.json",FileAccess.WRITE)
			if check(f!=null,"restart disk checkpoint"):
				f.store_string(JSON.stringify({"saved":h.ledger.to_json(),"counters":metadata()})); f.close()
			finish(h); return
	check(JSON.parse_string(h.snapshot().clock).state.day==113,"full 112 day year completed")
	check(h.snapshot().farm.season=="spring","year two spring")
	check(rainy>0 and watered>0 and harvested>20,"rain/manual water/multiple regrowth exercised")
	finish(h)
