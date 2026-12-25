extends SceneTree
const Host = preload("res://examples/domain_transaction_host.gd")
const Ledger = preload("res://core/inventory_ledger.gd")
const Capture = preload("res://core/capture_sources.gd")
var checks = 0
var failures = 0
func check(value: bool, label: String):
	checks += 1
	if not value:
		failures += 1; print("FAIL: ", label)
		quit(1)
func setup(capacity: int = 20, stamina: int = 100, bugs: int = 5) -> Dictionary:
	var l = Ledger.new()
	var defs = {"hoe": {"tool": true}, "net": {"tool": true}, "watering_can": {"tool": true}, "watering_water": {}, "seed": {}, "turnip": {}, "pebble": {}}
	check(l.configure(defs, {"capacity": capacity, "stamina": stamina}).ok, "ledger configure")
	check(l.commit(0,"starter",{}, {"items":[{"id":"hoe","quantity":1},{"id":"net","quantity":1},{"id":"watering_can","quantity":1},{"id":"watering_water","quantity":9},{"id":"seed","quantity":2}]}).ok, "starter inventory")
	var farm = {"crops":{"turnip":{"seed_item":"seed","product":"turnip","seasons":["spring"],"stage_days":[1,1,1],"yield":1}}, "fertilizers":{"none":{"quality":[1,0,0,0],"bonus_chance":0,"mutation_chance":0}}, "plots":{"farm:a":{"cultivable":true},"valley:a":{"cultivable":true}},"seed":71,"season":"spring"}
	var c = Capture.new(); var rules = Capture.defaults()
	for source in Capture.SOURCES:
		rules[source].chance = 1; rules[source].pool = [{"kind":"insect","id":"beetle","weight":1,"catch_chance":1}]
	rules.hollow.pool = [{"kind":"item","id":"pebble","weight":1}]
	var points = {"stone":{"source":"stone","map":"valley","x":1,"y":1},"net":{"source":"net","map":"farm","x":2,"y":1},"hollow":{"source":"hollow","map":"farm","x":3,"y":1}}
	check(c.configure(42,rules,points).ok and c.begin_day(1,"spring","sun").ok, "capture setup")
	var h = Host.new(); var hr = h.configure(l,farm,c.snapshot(),"gameplay",bugs); check(hr.ok,"host configure " + str(hr))
	return {"host":h,"ledger":l,"farm":farm,"capture":c.snapshot(),"defs":defs,"capacity":capacity,"stamina":stamina,"bugs":bugs}
func run_cmd(g: Dictionary, id: String, cmd: Dictionary) -> Dictionary:
	var r = g.host.execute(id,cmd); check(r.ok,"command " + id + ": " + str(r)); return r
func plant(g: Dictionary):
	run_cmd(g,"till",{"action":"till","plot":"farm:a"})
	run_cmd(g,"sow",{"action":"sow","plot":"farm:a","crop":"turnip"})
	for day in range(1,4):
		run_cmd(g,"water"+str(day),{"action":"water","plot":"farm:a"})
		run_cmd(g,"day"+str(day),{"action":"end_day","day":day,"season":"spring","weather":"sun","rain":false})
func reload(g: Dictionary) -> Dictionary:
	var l = Ledger.new()
	check(l.configure(g.defs,{"capacity":g.capacity,"stamina":g.stamina}).ok,"reload configure")
	check(l.load_json(g.ledger.to_json()).ok,"ledger JSON load")
	var h = Host.new(); check(h.configure(l,g.farm,g.capture,"gameplay",g.bugs).ok,"host resume")
	var out = g.duplicate(); out.ledger = l; out.host = h; return out
func _init():
	var g = setup(); plant(g)
	var harvest = run_cmd(g,"harvest",{"action":"harvest","plot":"farm:a"})
	check(harvest.result.product == "turnip", "harvest trusted product")
	check(g.ledger.snapshot().slots.any(func(s): return s.id == "turnip" and s.quantity == 1),"harvest in bag")
	var before = g.ledger.to_json()
	check(g.host.execute("harvest",{"action":"harvest","plot":"farm:a"}).replayed,"harvest replay")
	check(g.ledger.to_json() == before,"replay no mutation")
	check(not g.host.execute("harvest",{"action":"till","plot":"valley:a"}).ok,"operation collision")
	check(not g.host.execute("cheat",{"action":"harvest","plot":"farm:a","reward":{"money":999}}).ok,"reject injected reward")
	check(not g.host.execute("starter",{"action":"till","plot":"valley:a"}).ok,"global ledger collision")
	var search = run_cmd(g,"search",{"action":"interact","point":"stone","tool":"","minute":800,"now":1})
	var pending = search.result.event.pending_id
	g = reload(g)
	var caught = run_cmd(g,"catch",{"action":"catch","pending":pending,"now":2})
	check(g.host.snapshot().bugs.has(caught.result.bug_uid),"unique insect uid stored")
	check(g.ledger.snapshot().receipts.has("catch"),"capture ledger receipt")
	check(not g.ledger.snapshot().slots.any(func(s): return s.id == "beetle"),"insect not stack item")
	before = g.ledger.to_json()
	check(g.host.execute("catch",{"action":"catch","pending":pending,"now":2}).replayed,"capture replay")
	check(not g.host.execute("catch-again",{"action":"catch","pending":pending,"now":2}).ok,"new op cannot claim pending twice")
	check(g.ledger.to_json() == before,"capture replay unchanged")
	g = reload(g)
	check(g.host.execute("catch",{"action":"catch","pending":pending,"now":2}).replayed,"JSON replay")
	run_cmd(g,"other-map",{"action":"till","plot":"valley:a"})
	var low = setup(20,0)
	before = low.ledger.to_json()
	check(not low.host.execute("low-till",{"action":"till","plot":"farm:a"}).ok,"stamina rejected")
	check(not low.host.execute("low-search",{"action":"interact","point":"stone","tool":"","minute":800,"now":1}).ok,"search stamina rejected")
	check(low.ledger.to_json() == before,"no day rng pending mutation on insufficient stamina")
	# One spare seed remains: harvest adds a sixth unique stack to a five-slot backpack.
	var full = setup(5); plant(full)
	before = full.ledger.to_json()
	var failed = full.host.execute("full-harvest",{"action":"harvest","plot":"farm:a"})
	check(not failed.ok and failed.error == "inventory_full","full harvest rejected")
	check(full.ledger.to_json() == before,"full harvest preserves RNG serial and crop")
	failed = full.host.execute("full-item",{"action":"interact","point":"hollow","tool":"","minute":800,"now":1})
	check(not failed.ok and failed.error == "inventory_full","full capture item rejected")
	check(full.ledger.to_json() == before,"full capture preserves use clock event")
	check(full.ledger.commit(full.ledger.snapshot().revision,"clear-seed",{"items":[{"id":"seed","quantity":1}]},{}).ok,"free a slot via trusted fixture")
	run_cmd(full,"full-harvest",{"action":"harvest","plot":"farm:a"})
	var capped = setup(20,100,1)
	run_cmd(capped,"first-bug",{"action":"interact","point":"net","tool":"net","minute":800,"now":1})
	search = run_cmd(capped,"second-search",{"action":"interact","point":"stone","tool":"","minute":800,"now":2})
	before = capped.ledger.to_json()
	failed = capped.host.execute("capped-catch",{"action":"catch","pending":search.result.event.pending_id,"now":3})
	check(not failed.ok and failed.error == "bug_storage_full","bug storage capacity")
	check(capped.ledger.to_json() == before,"bug-full preserves pending and stamina")
	var poor = setup()
	run_cmd(poor,"poor-till",{"action":"till","plot":"farm:a"})
	check(poor.ledger.commit(poor.ledger.snapshot().revision,"empty-seeds",{"items":[{"id":"seed","quantity":2}]},{}).ok,"fixture removes seeds")
	before = poor.ledger.to_json()
	check(not poor.host.execute("poor-sow",{"action":"sow","plot":"farm:a","crop":"turnip"}).ok,"missing seed fails")
	check(poor.ledger.to_json() == before,"missing seed preserves tilled plot")
	check(poor.ledger.commit(poor.ledger.snapshot().revision,"empty-water",{"items":[{"id":"watering_water","quantity":9}]},{}).ok,"fixture removes water")
	before = poor.ledger.to_json()
	check(not poor.host.execute("poor-water",{"action":"water","plot":"farm:a"}).ok,"missing water fails")
	check(poor.ledger.to_json() == before,"missing water no stamina or wet flag change")
	var catch_low = setup(20,1)
	search = run_cmd(catch_low,"last-energy",{"action":"interact","point":"stone","tool":"","minute":800,"now":1})
	before = catch_low.ledger.to_json()
	check(not catch_low.host.execute("no-catch-energy",{"action":"catch","pending":search.result.event.pending_id,"now":2}).ok,"catch needs stamina")
	check(catch_low.ledger.to_json() == before,"catch failure preserves pending RNG and bug collection")
	var altered = g.capture.duplicate(true); altered.seed = 99
	var incompatible = Host.new()
	check(not incompatible.configure(g.ledger,g.farm,altered).ok,"capture setup cannot silently change")
	before = g.ledger.to_json()
	check(not g.host.execute("bad-day",{"action":"end_day","day":4,"season":"spring","weather":"purple","rain":false}).ok,"invalid weather rejects combined day")
	check(g.ledger.to_json() == before,"calendar failed capture rollback farm day")
	malformed_host_regressions()
	print("DOMAIN_TRANSACTION_HOST checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)

func malformed_host_regressions():
	var g = setup()
	var original = g.ledger.to_json()
	for value in [null, true, false, -1, 1.5, "bad", [], {}]:
		for target in ["version", "bug_uid", "farm_day", "capture_day", "farm_hash", "capture_version"]:
			var bad = g.host.snapshot()
			match target:
				"version": bad.version = value
				"bug_uid": bad.bugs = {"bug:a": {"uid": value, "species": "beetle", "event_id": "e"}}
				"farm_day": bad.farm.day = value
				"capture_day": bad.capture.day = value
				"farm_hash": bad.farm.config_hash = value
				"capture_version": bad.capture.version = value
			check(g.ledger.commit(g.ledger.snapshot().revision, "malformed", {}, {}, {"gameplay": bad}).ok, "install bad host fixture")
			var before = g.ledger.to_json()
			var h = Host.new(); var result = h.configure(g.ledger, g.farm, g.capture)
			check(result is Dictionary and result.get("ok") == false, "host malformed structured rejection " + target)
			check(h.snapshot().is_empty() and g.ledger.to_json() == before, "host malformed leaves ledger unchanged")
			check(g.ledger.load_json(original).ok, "reset fixture ledger")
		for field in ["action", "day", "season", "weather", "rain"]:
			var cmd = {"action": "end_day", "day": 1, "season": "spring", "weather": "sun", "rain": false}
			cmd[field] = value
			var before = g.ledger.to_json()
			var result = g.host.execute("bad-command", cmd)
			check(result is Dictionary and result.has("ok"), "command variant structured")
			if result.get("ok", false): check(g.ledger.load_json(original).ok, "reset valid variant command")
			else: check(g.ledger.to_json() == before, "bad command unchanged")
