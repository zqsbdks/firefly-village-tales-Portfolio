extends SceneTree
const Domain = preload("res://core/livestock_domain.gd")
const Ledger = preload("res://core/inventory_ledger.gd")
var checks = 0
var failures = 0
var operation = 0
func check(ok: bool, label: String):
	checks += 1
	if not ok: failures += 1; print("FAIL: ", label)
func fresh(config: Dictionary = Domain.defaults()):
	var d = Domain.new(); check(d.configure(config, 33).ok, "configure"); return d
func apply(d, command: Dictionary, minute: int = 0, weather: String = "sunny") -> Dictionary:
	var p = d.plan(command, d.snapshot().day, minute, weather)
	if p.ok: check(d.load_snapshot(p.candidate).ok, "candidate valid")
	return p
func ledger():
	var l = Ledger.new(); var defs = {}
	for id in ["hay", "egg", "large_egg", "milk", "large_milk", "wool", "pet_food", "water", "wild_berry", "branch"]: defs[id] = {"stack_max": 99}
	for id in ["milker", "shears", "watering_can", "pet_toy"]: defs[id] = {"tool": true}
	check(l.configure(defs, {"money": 10000, "capacity": 20}).ok, "ledger configure")
	return l
func transact(d, l, p: Dictionary) -> Dictionary:
	if not p.ok: return p
	operation += 1
	var r = l.commit(l.snapshot().revision, "livestock_%d" % operation, p.cost, p.reward, p.domain_updates)
	if r.ok: check(d.load_snapshot(l.domain_snapshot("livestock")).ok, "synchronize committed domain")
	return r
func _init():
	if "--verify-failure-exit" in OS.get_cmdline_user_args():
		check(false, "intentional harness failure")
		print("LIVESTOCK checks=", checks, " failures=", failures)
		quit(1); return
	var d = fresh(); var before = d.snapshot()
	var expansion=fresh();var old_barn=expansion.snapshot()
	var extension=expansion.plan({"action":"expand"},1,0,"sunny")
	check(extension.ok and extension.cost.money==4000 and extension.cost.items[0].quantity==100 and extension.cost.items[1].quantity==80 and expansion.snapshot()==old_barn,"source expansion cost and pure candidate")
	check(expansion.load_snapshot(extension.candidate).ok and expansion.capacity()==12,"expansion candidate changes capacity")
	check(not expansion.plan({"action":"expand"},1,0,"sunny").ok,"one expansion only")
	var restored_barn=fresh();check(restored_barn.load_snapshot(old_barn).ok and restored_barn.capacity()==8,"legacy snapshot defaults to eight")
	var invalid=extension.candidate.duplicate(true);invalid.expanded=1
	check(not restored_barn.load_snapshot(invalid).ok,"numeric expansion marker rejected")
	check(restored_barn.load_snapshot(extension.candidate).ok and restored_barn.capacity()==12,"expanded snapshot reloads")
	var p = d.plan({"action": "buy", "species": "chicken"}, 1, 0, "sunny")
	check(p.ok and p.cost.money == 800 and p.candidate.animals.has("animal_1") and d.snapshot() == before, "buy plan pure / stable uid")
	check(not d.plan({"action": "buy", "species": "sheep"}, 1, 0, "sunny").ok, "sheep unlock")
	var l = ledger(); check(transact(d, l, p).ok, "atomic buy")
	check(apply(d, {"action": "advance"}, 539).ok and not d.snapshot().animals.animal_1.outdoors, "before nine")
	apply(d, {"action": "advance"}, 540)
	check(d.snapshot().animals.animal_1.grazed and d.snapshot().animals.animal_1.outdoors, "nine grazing")
	apply(d, {"action": "advance"}, 1080)
	check(not d.snapshot().animals.animal_1.outdoors, "eighteen indoors")
	p = apply(d, {"action": "settle", "hay_uids": []}, 1439)
	check(p.cost.is_empty() and d.snapshot().animals.animal_1.ready and d.snapshot().animals.animal_1.affection == 5, "grass no hay +10 minus untouched5")
	before = d.snapshot()
	p = d.plan({"action": "settle", "hay_uids": []}, 1, 1439, "sunny")
	check(p.ok and p.already_settled and p.candidate == before and p.reward.is_empty(), "settlement idempotence")
	check(not d.plan({"action": "advance"}, 4, 0, "sunny").ok, "no skipped days")
	p = apply(d, {"action": "animal", "uid": "animal_1", "held": ""})
	check(p.reward.items[0].id == "egg" and d.snapshot().animals.animal_1.touched, "egg and touch together")
	p = apply(d, {"action": "animal", "uid": "animal_1", "held": ""})
	check(p.reward.is_empty() and p.events.is_empty(), "no duplicate product/touch")
	for weather in ["rain", "storm", "snow", "hail"]:
		var rain = fresh(); apply(rain, {"action": "buy", "species": "cow"}); apply(rain, {"action": "advance"}, 540, weather)
		check(not rain.snapshot().animals.animal_1.grazed and not rain.snapshot().animals.animal_1.outdoors, "unsafe " + weather)
		p = rain.plan({"action": "settle", "hay_uids": ["animal_1"]}, 1, 1439, weather)
		check(p.cost.items[0].quantity == 1 and p.candidate.animals.animal_1.ready, "hay feed " + weather)
		var empty_ledger = ledger(); before = rain.snapshot(); var inventory_before = empty_ledger.snapshot()
		check(not transact(rain, empty_ledger, p).ok and rain.snapshot() == before and empty_ledger.snapshot() == inventory_before, "hay failure atomic")
	var cfg = Domain.defaults(); cfg.sell_sheep = true; cfg.capacity = 12; cfg.auto_feed = true
	var herd = fresh(cfg)
	for i in range(12): check(apply(herd, {"action": "buy", "species": "sheep"}).ok, "expanded buy")
	check(not apply(herd, {"action": "buy", "species": "cow"}).ok, "capacity twelve")
	p = apply(herd, {"action": "settle", "hay_uids": []}, 1439, "rain")
	# 2026-11-11 羊照总表 3 天出一次毛：吃饱一天记一天。
	check(p.cost.is_empty() and not herd.snapshot().animals.animal_1.ready and int(herd.snapshot().animals.animal_1.since) == 1, "auto feeder no hay, wool not due yet")
	apply(herd, {"action": "settle", "hay_uids": []}, 1439, "rain")
	check(not herd.snapshot().animals.animal_1.ready and int(herd.snapshot().animals.animal_1.since) == 2, "second fed night counts")
	apply(herd, {"action": "settle", "hay_uids": []}, 1439, "rain")
	check(herd.snapshot().animals.animal_1.ready and not herd.snapshot().animals.animal_1.has("since"), "wool every third fed night")
	var bad_since = herd.snapshot(); bad_since.animals.animal_2["since"] = 3
	check(not fresh(cfg).load_snapshot(bad_since).ok, "since must stay below the interval")
	p = apply(herd, {"action": "animal", "uid": "animal_1", "held": ""})
	check(p.reward.is_empty() and herd.snapshot().animals.animal_1.touched, "sheep wrong tool touch")
	p = herd.plan({"action": "animal", "uid": "animal_1", "held": "shears"}, herd.snapshot().day, 0, "sunny")
	check(p.reward.items[0].id == "wool" and p.cost.items[0].id == "shears", "shears possession encoded without consumption")
	var pet = fresh(); check(not apply(pet, {"action": "adopt", "kind": "cat"}).ok, "day one adoption forbidden")
	apply(pet, {"action": "settle", "hay_uids": []}, 1439)
	apply(pet, {"action": "adopt", "kind": "cat"}, 0, "hail")
	check(pet.snapshot().pet.name == "小花" and pet.snapshot().pet.indoors, "adopt name and shelter")
	check(not apply(pet, {"action": "adopt", "kind": "dog"}).ok, "single pet")
	p = apply(pet, {"action": "pet", "held": "pet_food"})
	check(p.cost.items[0].id == "pet_food" and pet.snapshot().pet.affection == 20, "pet food")
	check(not apply(pet, {"action": "pet", "held": "pet_food"}).ok, "one food/day")
	p = apply(pet, {"action": "pet", "held": "watering_can"})
	check(p.cost.items[0].id == "water" and p.cost.items[0].quantity == 1, "water unit")
	p = apply(pet, {"action": "pet", "held": "pet_toy"})
	check(p.cost.stamina == 5 and p.reward.items[0].id == "pet_toy" and pet.snapshot().pet.training == 10, "toy training reusable")
	apply(pet, {"action": "pet", "held": "stone"})
	p = apply(pet, {"action": "pet", "held": ""})
	check(p.events[0].type == "pet_status" and pet.snapshot().pet.affection == 50, "fallback touch/status not panel")
	apply(pet, {"action": "rename", "name": "团团"})
	check(pet.snapshot().pet.name == "团团", "rename")
	apply(pet, {"action": "settle", "hay_uids": []}, 1439)
	apply(pet, {"action": "settle", "hay_uids": []}, 1439)
	# 用户 2026-11-05：宠物好感不会掉（档案原写一天没照顾 -10）。
	check(pet.snapshot().pet.affection == 50, "neglect keeps affection")
	var abilities = pet.pet_abilities()
	check(abilities.size() == 5 and not abilities[0].unlocked and abilities[1].id == null and abilities[4].id == null, "four placeholders")
	before = pet.snapshot()
	var bad = before.duplicate(true); bad.pet.training = 10.5
	check(not pet.load_snapshot(bad).ok and pet.snapshot() == before, "fractional training reject atomic")
	bad = before.duplicate(true); bad.extra = 1
	check(not pet.load_snapshot(bad).ok, "unknown state field")
	bad = before.duplicate(true); bad.rng = 0
	check(not pet.load_snapshot(bad).ok, "invalid rng")
	check(not pet.load_json("{oops").ok and pet.snapshot() == before, "invalid json atomic")
	var restored = fresh(); check(restored.load_json(pet.save_json()).ok and restored.snapshot() == before, "strict JSON roundtrip")
	check(not restored.plan({"action": "advance"}, 4, -1, "sunny").ok and not restored.plan({"action": "advance", "x": 1}, 4, 0, "sunny").ok, "time and command validation")
	cfg = Domain.defaults(); cfg.pet_pickup_chance = 1.0
	var pickup = fresh(cfg); apply(pickup, {"action": "settle", "hay_uids": []}, 1439); apply(pickup, {"action": "adopt", "kind": "dog"})
	bad = pickup.snapshot(); bad.pet.affection = 300; bad.pet.care.touch = true; check(pickup.load_snapshot(bad).ok, "pickup test fixture")
	before = pickup.snapshot(); p = pickup.plan({"action": "settle", "hay_uids": []}, 2, 1439, "sunny")
	check(p.reward.items.size() == 1 and pickup.snapshot() == before and pickup.plan({"action": "settle", "hay_uids": []}, 2, 1439, "sunny") == p, "pickup deterministic pure plan")
	var cow = fresh(); apply(cow, {"action": "buy", "species": "cow"}); bad = cow.snapshot(); bad.animals.animal_1.ready = true; bad.animals.animal_1.affection = 600; cow.load_snapshot(bad)
	before = cow.snapshot(); p = cow.plan({"action": "animal", "uid": "animal_1", "held": "milker"}, 1, 0, "sunny")
	var no_tool = ledger(); var no_tool_before = no_tool.snapshot()
	check(not transact(cow, no_tool, p).ok and cow.snapshot() == before and no_tool.snapshot() == no_tool_before, "missing milker preserves rng and inventory")
	check(no_tool.commit(no_tool.snapshot().revision, "give_milker", {}, {"items": [{"id": "milker", "quantity": 1, "quality": 0}]}).ok, "tool fixture")
	check(transact(cow, no_tool, p).ok and not cow.snapshot().animals.animal_1.ready, "milk commit")
	check(cow.plan({"action": "animal", "uid": "animal_1", "held": "milker"}, 1, 0, "sunny").reward.is_empty(), "milk exactly once")
	var normal = fresh()
	for i in range(8): apply(normal, {"action": "buy", "species": "chicken"})
	check(not apply(normal, {"action": "buy", "species": "chicken"}).ok, "normal capacity eight")
	apply(normal, {"action": "grazing", "enabled": false}, 0)
	apply(normal, {"action": "advance"}, 540)
	check(not normal.snapshot().animals.animal_1.grazed, "disabled grazing")
	check(not normal.plan({"action": "settle", "hay_uids": ["animal_1", "animal_1"]}, 1, 1439, "rain").ok, "duplicate hay rejected")
	apply(normal, {"action": "settle", "hay_uids": []}, 1439, "rain")
	check(not normal.snapshot().animals.animal_1.ready, "unfed no product")
	check(not normal.plan({"action": "settle", "hay_uids": [7]}, 1, 1439, "rain").ok, "malformed repeated settlement rejected")
	for key in ["capacity", "animal_touch", "affection_multiplier"]:
		cfg = Domain.defaults(); cfg[key] = 1.5
		check(not Domain.new().configure(cfg).ok, "invalid config " + key)
	cfg = Domain.defaults(); cfg.pet_pickup_chance = NAN
	check(not Domain.new().configure(cfg).ok, "nonfinite config")
	before = pet.snapshot()
	for field in ["day", "minute", "next_uid", "rng"]:
		bad = before.duplicate(true); bad[field] = "bad"
		check(not pet.load_snapshot(bad).ok and pet.snapshot() == before, "invalid header " + field)
	bad = before.duplicate(true); bad.day -= 1
	check(not pet.load_snapshot(bad).ok, "save time rollback")
	bad = before.duplicate(true); bad.pet.training = 99; bad.pet.affection = 999
	pet.load_snapshot(bad)
	p = apply(pet, {"action": "pet", "held": "pet_toy"})
	check(pet.snapshot().pet.training == 100 and pet.snapshot().pet.affection == 1000, "training and affection caps")
	var poor = Ledger.new()
	check(poor.configure({"pet_toy": {"tool": true}}, {"stamina": 0}).ok, "zero stamina ledger")
	poor.commit(0, "fixture", {}, {"items": [{"id": "pet_toy", "quantity": 1, "quality": 0}]})
	before = poor.snapshot()
	check(not poor.commit(before.revision, "train", p.cost, p.reward, p.domain_updates).ok and poor.snapshot() == before, "training stamina atomically required")
	var packed = Ledger.new()
	check(packed.configure({"milker": {"tool": true}, "milk": {}, "large_milk": {}}, {"capacity": 1}).ok, "packed inventory fixture")
	packed.commit(0, "tool", {}, {"items": [{"id": "milker", "quantity": 1, "quality": 0}]})
	bad = cow.snapshot(); bad.animals.animal_1.ready = true; cow.load_snapshot(bad)
	before = cow.snapshot(); var packed_before = packed.snapshot()
	p = cow.plan({"action": "animal", "uid": "animal_1", "held": "milker"}, 1, 0, "sunny")
	check(not transact(cow, packed, p).ok and packed.snapshot() == packed_before and cow.snapshot() == before, "full bag failure preserves ready and rng")
	check(p == cow.plan({"action": "animal", "uid": "animal_1", "held": "milker"}, 1, 0, "sunny"), "failed reward deterministic retry")
	for seed_value in [33, 30000]:
		var quality = Domain.new(); quality.configure(Domain.defaults(), seed_value)
		apply(quality, {"action": "buy", "species": "chicken"})
		bad = quality.snapshot(); bad.animals.animal_1.ready = true; bad.animals.animal_1.affection = 600; quality.load_snapshot(bad)
		p = quality.plan({"action": "animal", "uid": "animal_1", "held": ""}, 1, 0, "sunny")
		check(p.reward.items[0].id in ["egg", "large_egg"], "a loved hen lays an egg or a large one")
		bad = quality.snapshot(); bad.animals.animal_1.affection = 299; quality.load_snapshot(bad)
		p = quality.plan({"action": "animal", "uid": "animal_1", "held": ""}, 1, 0, "sunny")
		check(p.reward.items[0].id == "egg" and int(p.reward.items[0].quality) == 0 and p.candidate.rng == seed_value, "below300 plain egg, no draw")
	# 2026-11-11 大号产物照原件恢复（主管定）：好感 600 以上一半机会出大鸡蛋、大牛奶；599 不出；“牧场主”天赋 300 就出。
	var large = {"600": 0, "599": 0, "300_rancher": 0}
	for i in range(1, 201):
		for row in [[600, 600], [599, 600], [300, 300]]:
			var hen = Domain.new(); hen.configure(Domain.defaults(), (i * 104729 * 7919) % 2147483645 + 1)
			apply(hen, {"action": "buy", "species": "chicken"})
			bad = hen.snapshot(); bad.animals.animal_1.ready = true; bad.animals.animal_1.affection = row[0]; hen.load_snapshot(bad)
			var laid = hen.plan({"action": "animal", "uid": "animal_1", "held": ""}, 1, 0, "sunny", {"large_at": row[1]})
			if laid.reward.items[0].id == "large_egg": large["300_rancher" if row[1] == 300 else str(row[0])] += 1
	check(large["600"] > 70 and large["600"] < 130 and large["599"] == 0 and large["300_rancher"] > 70, "large eggs about half the time from 600 (or 300 with the rancher talent) " + str(large))
	# 2026-11-11 产物品质随好感（主管定）：好感 900 以上银星以上占八成、紫星一成；300 以下全是普通。
	var grades = [0, 0, 0, 0]
	for i in range(1, 401):
		var loved = Domain.new(); loved.configure(Domain.defaults(), (i * 104729 * 7919) % 2147483645 + 1)
		apply(loved, {"action": "buy", "species": "chicken"})
		bad = loved.snapshot(); bad.animals.animal_1.ready = true; bad.animals.animal_1.affection = 1000; loved.load_snapshot(bad)
		grades[int(loved.plan({"action": "animal", "uid": "animal_1", "held": ""}, 1, 0, "sunny").reward.items[0].quality)] += 1
	check(grades[0] < 140 and grades[3] > 15 and grades[1] + grades[2] > 200, "loved hens lay better eggs " + str(grades))
	# JSON-shaped heterogeneous fields must reject before comparing to strings.
	for value in [null, true, 1, 1.5, [], {}]:
		before = pet.snapshot(); bad = before.duplicate(true); bad.config_hash = value
		check(not pet.load_snapshot(bad).ok and pet.snapshot() == before, "hash type rejected atomically")
		for field in ["large", "tool"]:
			cfg = Domain.defaults(); cfg.species.chicken[field] = value
			var malformed_domain = Domain.new()
			check(not malformed_domain.configure(cfg).ok and malformed_domain.snapshot().is_empty(), "species string type rejected atomically")
			check(malformed_domain.configure(Domain.defaults()).ok, "invalid configure leaves retry possible")
	var bonus = fresh(); var bought = bonus.plan({"action": "buy", "species": "chicken"}, 1, 0, "sunny")
	var state = bought.candidate.duplicate(true); state.animals.animal_1.ready = true
	check(bonus.load_snapshot(state).ok, "bonus fixture loads")
	var collected = bonus.plan({"action": "animal", "uid": "animal_1", "held": ""}, 1, 0, "sunny", {"care_add": 2, "care_mult": 2, "extra_chance": 1.0})
	check(collected.ok and int(collected.reward.items[0].quantity) == 2 and collected.candidate.animals.animal_1.affection == 34, "skill mods: one more product, touch (15+2)x2")
	check(bonus.plan({"action": "animal", "uid": "animal_1", "held": ""}, 1, 0, "sunny").candidate.animals.animal_1.affection == 15, "no mods keeps source touch")
	# 2026-11-11 牧场心愿（主管定补上原件苏禾心愿）：自动喂食器不用干草；好感翻倍、送一头小牛。
	var wished = fresh(); apply(wished, {"action": "buy", "species": "chicken"})
	p = wished.plan({"action": "ranch_wish", "wish": "feeder"}, wished.snapshot().day, 0, "sunny")
	check(p.ok and p.cost.items[0].id == "wool" and int(p.cost.items[0].quantity) == 3, "the feeder costs three wool")
	check(wished.load_snapshot(p.candidate).ok and not wished.plan({"action": "ranch_wish", "wish": "feeder"}, wished.snapshot().day, 0, "sunny").ok, "the feeder wish only once")
	check(not wished.plan({"action": "settle", "hay_uids": ["animal_1"]}, wished.snapshot().day, 1439, "rain").ok, "no hay with a feeder")
	apply(wished, {"action": "settle", "hay_uids": []}, 1439, "rain")
	check(wished.snapshot().animals.animal_1.ready, "the feeder feeds on a rainy day")
	p = wished.plan({"action": "ranch_wish", "wish": "love"}, wished.snapshot().day, 0, "sunny")
	check(p.ok and p.cost.items.size() == 2 and p.candidate.animals.size() == 2 and p.candidate.animals.animal_2.species == "cow", "love costs a large egg and a large milk and brings a calf")
	check(wished.load_snapshot(p.candidate).ok, "love candidate valid")
	var cared = wished.plan({"action": "animal", "uid": "animal_2", "held": "care"}, wished.snapshot().day, 0, "sunny")
	check(cared.ok and cared.candidate.animals.animal_2.affection == 30, "doubled care gives 30")
	check(fresh().load_snapshot(wished.snapshot()).ok, "wish flags reload")
	var bad_wish = wished.snapshot(); bad_wish.feeder = 1
	check(not fresh().load_snapshot(bad_wish).ok, "a numeric wish flag is rejected")
	print("LIVESTOCK checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
