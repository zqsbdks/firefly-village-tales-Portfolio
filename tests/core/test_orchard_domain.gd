extends SceneTree
const Orchard = preload("res://core/orchard_domain.gd")
const Ledger = preload("res://core/inventory_ledger.gd")
var checks = 0
var failures = 0
func check(value: bool, label: String):
	checks += 1
	if not value:
		failures += 1
		print("FAIL: ",label)
func trees() -> Dictionary:
	return {"cherry":{"sapling":"cherry_sapling","fruit":"cherry","wood":"wood","seasons":["spring"]}}.duplicate(true)
func points() -> Dictionary:
	return {"host_point_1":{"item":"wild_onion","seasons":["spring"]}}.duplicate(true)
func fresh():
	var d = Orchard.new()
	check(d.configure(trees(),points(),42).ok,"configure")
	return d
func placement() -> Dictionary:
	return {"plot":"host_plot_1","farm_empty_ground":true,"spacing_clear":true}
func apply(d, plan: Dictionary):
	check(plan.ok,"plan succeeds")
	if plan.ok: check(d.load_snapshot(plan.candidate).ok,"candidate load closure")
func _init():
	var d = fresh()
	var before = d.snapshot()
	check(not d.plan_plant("unknown",placement()).ok,"unknown species")
	check(not d.plan_plant("cherry",{"plot":"p","farm_empty_ground":true,"spacing_clear":false}).ok,"spacing denied")
	check(not d.plan_plant("cherry",{"plot":"p","farm_empty_ground":1,"spacing_clear":true}).ok,"placement bool strict")
	var p = d.plan_plant("cherry",placement())
	check(p.ok and d.snapshot() == before and p.cost.items[0].quantity == 1,"plant pure")
	apply(d,p)
	check(not d.plan_plant("cherry",placement()).ok,"occupied")
	check(not d.plan_shake("tree:1").ok,"sapling no fruit")
	check(not d.plan_day(2,"spring").ok,"skip day rejected")
	for day in range(1,28): apply(d,d.plan_day(day,"spring"))
	check(d.snapshot().trees["tree:1"].growth == 27,"no watering required")
	check(not d.plan_shake("tree:1").ok,"not mature early")
	apply(d,d.plan_day(28,"spring"))
	check(d.snapshot().trees["tree:1"].fruit == 1,"maturity after 28 nights")
	apply(d,d.plan_day(29,"spring"))
	apply(d,d.plan_day(30,"spring"))
	apply(d,d.plan_day(31,"spring"))
	check(d.snapshot().trees["tree:1"].fruit == 3,"hanging fruit cap")
	p = d.plan_shake("tree:1")
	check(p == d.plan_shake("tree:1"),"deterministic retry")
	check(p.reward.items.size() == 3,"shake all fruit")
	apply(d,p)
	check(not d.plan_shake("tree:1").ok,"no duplicate fruit")
	apply(d,d.plan_day(32,"summer"))
	check(not d.plan_shake("tree:1").ok,"no off season growth")
	check(not d.plan_gather("host_point_1").ok,"seasonal forage")
	var other = fresh()
	p = other.plan_gather("host_point_1")
	check(p == other.plan_gather("host_point_1"),"forage fixed retry")
	apply(other,p)
	check(not other.plan_gather("host_point_1").ok,"forage daily claim")
	apply(other,other.plan_day(1,"spring"))
	check(other.plan_gather("host_point_1").ok,"daily respawn")
	before = d.snapshot()
	check(not d.plan_chop("tree:1",{"kind":"pickaxe","level":10,"damage":10}).ok and d.snapshot() == before,"wrong tool atomic")
	p = d.plan_chop("tree:1",{"kind":"axe","level":0,"damage":9})
	check(p.reward.is_empty() and p.cost.stamina == 2,"partial hit no reward")
	apply(d,p)
	p = d.plan_chop("tree:1",{"kind":"axe","level":0,"damage":1})
	check(p.reward.items[0].quantity >= 8 and p.reward.items[0].quantity <= 12,"wood range")
	apply(d,p)
	check(not d.plan_chop("tree:1",{"kind":"axe","level":0,"damage":1}).ok,"no duplicate wood")
	apply(d,d.plan_plant("cherry",placement()))
	check(d.snapshot().trees.has("tree:2"),"uid never reused")
	var copy = fresh()
	check(copy.load_snapshot(JSON.parse_string(JSON.stringify(d.snapshot()))).ok and copy.snapshot() == d.snapshot(),"JSON roundtrip")
	before = copy.snapshot()
	for bad in [null,[],{}, {"version":1}]: check(not copy.load_snapshot(bad).ok and copy.snapshot() == before,"malformed load atomic")
	for field in ["growth","fruit","hp","planted_day"]:
		var bad = before.duplicate(true)
		bad.trees["tree:2"][field] = NAN
		check(not copy.load_snapshot(bad).ok and copy.snapshot() == before,"nonfinite reject "+field)
	var bad = before.duplicate(true)
	bad.trees["tree:2"].extra = Vector2.ONE
	check(not copy.load_snapshot(bad).ok,"unknown nested reject")
	bad = before.duplicate(true)
	bad.claimed = {"host_point_1":1}
	check(not copy.load_snapshot(bad).ok,"stale claims rejected")
	bad = before.duplicate(true)
	bad.day = Orchard.MAX_DAY
	check(copy.load_snapshot(bad).ok,"maxday accepted")
	check(not copy.plan_day(Orchard.MAX_DAY,"spring").ok,"maxday advance rejected")
	p = copy.plan_plant("cherry",{"plot":"terminal_plot","farm_empty_ground":true,"spacing_clear":true})
	apply(copy,p)
	check(copy.load_snapshot(JSON.parse_string(JSON.stringify(copy.snapshot()))).ok,"maxday mutation JSON closure")
	var invalid = trees()
	invalid.cherry["quality"] = [1,0,0,Vector2.ZERO]
	check(not Orchard.new().configure(invalid,points()).ok,"bad nested config")
	invalid = trees()
	invalid.cherry["axe_level"] = 2
	var high = Orchard.new()
	check(high.configure(invalid,points()).ok,"configurable tool level")
	apply(high,high.plan_plant("cherry",placement()))
	check(not high.plan_chop("tree:1",{"kind":"axe","level":1,"damage":10}).ok,"low tool level rejected")
	# End-to-end transaction: failures leave BOTH inventory and domain unchanged.
	var ledger = Ledger.new()
	check(ledger.configure({"cherry_sapling":{},"cherry":{},"wood":{},"wild_onion":{}},{"capacity":1}).ok,"ledger configured")
	var domain = fresh()
	p = domain.plan_plant("cherry",placement())
	var lb = ledger.snapshot()
	check(not ledger.commit(0,"plant",p.cost,p.reward,{"orchard":p.candidate}).ok and ledger.snapshot() == lb and domain.snapshot().trees.is_empty(),"missing sapling no partial plant")
	check(ledger.commit(0,"seed",{},{"items":[{"id":"cherry_sapling","quantity":2}]}).ok,"seed fixture")
	check(ledger.commit(1,"plant",p.cost,p.reward,{"orchard":p.candidate}).ok,"atomic plant")
	check(domain.load_snapshot(ledger.domain_snapshot("orchard")).ok,"hydrate committed state")
	p = domain.plan_chop("tree:1",{"kind":"axe","level":0,"damage":10})
	lb = ledger.snapshot()
	check(not ledger.commit(2,"chop",p.cost,p.reward,{"orchard":p.candidate}).ok and ledger.snapshot() == lb,"full bag no stamina/tree loss")
	check(ledger.commit(2,"free",{"items":[{"id":"cherry_sapling","quantity":1}]},{}).ok,"free slot")
	check(ledger.commit(3,"chop",p.cost,p.reward,{"orchard":p.candidate}).ok,"atomic chop")
	lb = ledger.snapshot()
	check(ledger.commit(3,"chop",p.cost,p.reward,{"orchard":p.candidate}).get("replayed",false) and ledger.snapshot() == lb,"same operation replay idempotent")
	check(not ledger.commit(3,"different-chop",p.cost,p.reward,{"orchard":p.candidate}).ok,"stale plan revision denied")
	check(domain.load_snapshot(ledger.domain_snapshot("orchard")).ok and domain.snapshot().trees.is_empty(),"committed removal")
	# Strict malformed nested data must return errors, never runtime exceptions.
	for value in [null, true, "bad", [], {}, Vector2.ZERO]:
		for key in ["version","config_hash","day","season","seed","serial","trees","claimed"]:
			var malformed = before.duplicate(true)
			malformed[key] = value
			var prior = d.snapshot()
			var result = d.load_snapshot(malformed)
			# Empty trees/claims can be valid trusted snapshots; any accepted input must roundtrip.
			if result.ok:
				check(d.load_snapshot(JSON.parse_string(JSON.stringify(d.snapshot()))).ok,"accepted malformed-shape value closes over JSON")
			else: check(d.snapshot() == prior,"bad header atomic")
		for key in ["species","plot","planted_day","growth","fruit","hp"]:
			var malformed = before.duplicate(true)
			malformed.trees["tree:2"][key] = value
			var result = d.load_snapshot(malformed)
			check(not result.ok or (key == "plot" and value is String and d.load_snapshot(JSON.parse_string(JSON.stringify(d.snapshot()))).ok),"bad tree nested field")
		check(not d.plan_chop("tree:2",{"kind":value,"level":0,"damage":1}).ok,"bad tool type")
	var custom = trees()
	custom.cherry["growth_days"] = 1
	custom.cherry["quality"] = [0,0,0,1]
	var fast = Orchard.new()
	check(fast.configure(custom,points(),99).ok,"growth quality seed replaceable")
	apply(fast,fast.plan_plant("cherry",placement()))
	apply(fast,fast.plan_day(1,"spring"))
	check(fast.plan_shake("tree:1").reward.items[0].quality == 3,"forced purple fruit")
	var same = Orchard.new()
	check(same.configure(custom,points(),99).ok and same.load_snapshot(JSON.parse_string(JSON.stringify(fast.snapshot()))).ok,"same configured restore")
	check(same.plan_shake("tree:1") == fast.plan_shake("tree:1"),"seed load replay exact")
	print("ORCHARD_DOMAIN checks=",checks," failures=",failures)
	quit(1 if failures else 0)
