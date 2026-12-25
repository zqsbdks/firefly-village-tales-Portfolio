extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 强度阶梯和超自然虫（用户 2026-11-13 定，docs/gameplay/超自然虫.md，数值和条件暂定）：
## 融合虫 ×1.15、远古虫是同星级普通虫的 1.3 倍、超自然虫约 5 星普通虫的 1.8 倍（只乘在有效属性上，存档属性不动）；
## 10 种超自然虫普通来源不出；修好后山小祠后在各自的地方满足条件按互动键现身，每种一只、资质满，读档照常核对。
const Life = preload("res://runtime/game_insect_life.gd")
const Domain = preload("res://core/insect_domain.gd")
const Cat = preload("res://runtime/item_catalog.gd")
const Config = preload("res://runtime/game_config.gd")


class Unlocked extends "res://tests/support/deterministic_session.gd":
	func _spirit_unlocked(_d: Dictionary) -> bool: return true


func _initialize() -> void: call_deferred("run_all")


func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_power()
	test_pools()
	test_call()
	test_legacy()
	print("Clear farm supernatural: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func base_total(id: String) -> float:
	var total := 0.0
	for attr in Domain.ATTRS:
		var r: Array = Life.core_config().species_data[id].range[attr]
		total += (float(r[0]) + float(r[1])) / 2.0
	return total


func test_power() -> void:
	Life.species()
	var normal := {}
	var counts := {}
	var supernatural := []
	var ancient := []
	for id in Life.species():
		var meta: Dictionary = Life.metadata(id)
		if Life.supernatural(id): supernatural.append(id)
		elif meta.get("ancient", false): ancient.append(id)
		elif not meta.get("legendary", false):
			var star := int(meta.stars)
			normal[star] = float(normal.get(star, 0.0)) + base_total(id)
			counts[star] = int(counts.get(star, 0)) + 1
	check(supernatural.size() == 10, "ten supernatural insects: %d" % supernatural.size())
	var mean5: float = normal[5] / counts[5]
	check(supernatural.all(func(id): return absf(base_total(id) * Life.power(id) / mean5 - 1.8) < 0.03), "each supernatural insect is about 1.8x a 5-star common one")
	var by_star := {}
	for id in ancient:
		var star := int(Life.metadata(id).stars)
		by_star[star] = by_star.get(star, []) + [base_total(id) * Life.power(id)]
	var ok := true
	for star in by_star:
		var avg: float = by_star[star].reduce(func(a, b): return a + b, 0.0) / by_star[star].size()
		if absf(avg / (normal[star] / counts[star]) - 1.3) > 0.03: ok = false
	check(not by_star.is_empty() and ok, "ancient insects average 1.3x the common ones of their star")
	var plain_id: String = str(Life.species().keys().filter(func(id): return not Life.supernatural(id) and not Life.metadata(id).get("ancient", false))[0])
	check(Life.power(plain_id) == 1.0, "common insects are unchanged")
	var bug := Life.generated("power_test", plain_id, "power|1")
	var raw: Dictionary = Domain.stats_of(bug)
	var fused := bug.duplicate(true)
	fused["parts"] = {}
	check(absf(Domain.stats_of(fused)[Domain.ATTRS[0]] / raw[Domain.ATTRS[0]] - 1.15) < 0.001, "a fused insect's innate stats count 1.15x")


func test_pools() -> void:
	var s = new_session()
	var lantern := Life.Catalog.species_id("灯笼蛾")
	check(not s._rare_ok(lantern, "net", "", 1, 1200, "sun") and not s._rare_ok(lantern, "lamp", "", 1, 1200, "sun"), "the lantern moth no longer turns up from nets or lamps")
	var night: Array = Config.ALTARS.filter(func(a): return a[0] == "night")[0][2]
	check(not "灯笼蛾" in night and "透翅天蛾" in night, "the night altar asks for the hawk moth instead of the lantern moth")
	reject(s, "spirit_call", {}, "nothing before the back-hill shrine is restored")
	# 村民换虫：实时出价不再出超自然虫（读档核对旧记录不受影响）。
	var offered := false
	for week in 200:
		for npc in ["npc.a", "npc.b", "npc.c"]:
			var offer: Dictionary = Life.trade_offer("spirit_trade", npc, week, true)
			if not offer.is_empty() and (Life.supernatural(str(offer.want)) or Life.supernatural(str(offer.give))): offered = true
	check(not offered, "villagers no longer offer supernatural insects in trades")


func test_call() -> void:
	var s = Unlocked.new()
	s.fixture_seed = "spirit#1"
	s.quiet = true
	new_session(s)
	# 洞穴萤：深夜在伏流洞最大的洞厅（不用带东西）。
	var hall: Vector2 = s.TileMaps.facts("underground_stream").points["最大的洞厅"]
	goto(s, "underground_stream", hall)
	check(s.spirit_ready().is_empty(), "in the morning the cave firefly does not show")
	while int(s.view().minute) < 1320:
		s.advance_time(10.0, false)
	goto(s, "underground_stream", hall)
	var firefly := Life.Catalog.species_id("洞穴萤")
	check(str(s.spirit_ready().get("species", "")) == firefly, "late at night in the great cave hall the cave firefly is waiting")
	var got = run(s, "spirit_call", {})
	var bug: Dictionary = s._snapshot().insects.bugs.get(str(got.result.insect_id), {})
	var maxed := Domain.ATTRS.all(func(attr): return int(bug.stats[attr]) == int(Life.core_config().species_data[firefly].range[attr][1]))
	check(str(bug.get("species", "")) == firefly and maxed, "it is caught with top innate stats")
	check(s.spirit_ready().is_empty() and s.command("spirit_call", {}).get("error", "") == "nothing_here", "only one of each; it never shows again")
	var path: String = temp_root + "/spirit.json"
	check(s.save_game(path).ok, "save with a supernatural insect")
	var t = Session.new()
	t.configure_map("clear_farm")
	check(t.load_game(path).get("ok", false), "the supernatural insect passes the load check")
	# 狐火甲：夜里在风铃巷的地藏小祠，供掉一块炸豆腐。
	var tofu := Cat.by_name("炸豆腐")
	fixture_resources(s, 500, [{"id": tofu, "quantity": 2, "quality": 0}])
	goto(s, "furinkoji", s.TileMaps.facts("furinkoji").points["地藏小祠"])
	var fox = run(s, "spirit_call", {})
	check(str(fox.result.spirit.name) == "狐火甲" and s._quantity(tofu) == 1, "the fox-fire beetle takes one fried tofu")
	# 不能繁殖、融合、进养蛊瓮、押注：拿融合试一下（规则检查在前，碰到超自然虫直接拒）。
	var fox_id := str(fox.result.insect_id)
	check(Life.supernatural(str(s._snapshot().insects.bugs[fox_id].species)), "it is a supernatural insect")
	var firefly_id := str(got.result.insect_id)
	s.unlock_all = true
	goto(s, "temple_honden", Vector2(176,168))  # 本殿供品台前
	var fuse = s.command("insect_fuse", {"plot_id": "x", "insect_a": fox_id, "insect_b": firefly_id, "skills": [], "passive": ""})
	s.unlock_all = false
	check(fuse.get("error", "") == "spirit_insect_locked", "supernatural insects cannot be fused: %s" % str(fuse))
	check(Life.supernatural(str(s._snapshot().insects.bugs[firefly_id].species)) and not s._rare_ok(str(s._snapshot().insects.bugs[firefly_id].species), "stone", "", 1, 1400, "sun"), "and the wild never gives another")


## 旧存档（任务第 4 项）：改规则前按普通来历拿到的超自然虫照收、保留，界面标“旧档带来”。
## 用旧换虫规则（不带 live）那周村民会给超自然虫的记录模拟一只旧档换来的虫，存读档都要过。
func test_legacy() -> void:
	# 先按固定种子算出存档身份，挑一个第 0 周旧规则就会给超自然虫的（身份算法同 tests/support/deterministic_session.gd）。
	var npc := ""; var give := ""; var seed := ""
	for i in 2000:
		var identity := "save:" + ("legacy#%d:1" % i).sha256_text().substr(0, 32)
		for id in Config.VILLAGER_DUELS:
			var old: Dictionary = Life.trade_offer(identity, str(id), 0)
			if not old.is_empty() and Life.supernatural(str(old.give)): npc = str(id); give = str(old.give); seed = "legacy#%d" % i; break
		if npc != "": break
	var s = preload("res://tests/support/deterministic_session.gd").new()
	s.fixture_seed = seed
	s.quiet = true
	new_session(s)
	check(npc != "", "an old-rule trade in week 0 hands over a supernatural insect")
	if npc == "": return
	check(Life.trade_offer(s._save_id, npc, 0, true).is_empty(), "the live offer that week is withheld")
	var event := "trade|%s|0" % npc
	var bug: Dictionary = Life.generated("trade|" + npc, give, event)
	bug.level = 1
	patch_game(s, func(g: Dictionary) -> void:
		var box = Domain.new(Life.core_config(), 42)
		check(box.load_snapshot(g.insects).ok and box.register(bug).ok, "register the old-save insect")
		g.insects = box.snapshot()
		g.insect_ecology.origins[bug.id] = {"kind": "traded", "npc": npc, "week": 0, "species": give, "level": 1, "day": 1, "event": event, "metamorphosed_day": 0})
	check(s._snapshot().insects.bugs.has(bug.id), "an old save holding a traded supernatural insect is accepted")
	var row: Dictionary = {}
	for r in s.view().get("insects", []):
		if str(r.id) == str(bug.id): row = r
	check(row.get("legacy_spirit", false), "it is marked as brought over from an old save")
	var path: String = temp_root + "/spirit_legacy.json"
	check(s.save_game(path).ok, "save the old-save insect")
	var t = Session.new()
	t.configure_map("clear_farm")
	check(t.load_game(path).get("ok", false) and t._snapshot().insects.bugs.has(bug.id), "it loads again and is kept")
	var caught := false
	for r in s.view().get("insects", []):
		if Life.supernatural(str(r.species)) and not r.get("legacy_spirit", false): caught = true
	check(not caught, "only the called ones go unmarked")
