extends SceneTree
## Behavioral tests for the isolated clear-farm v15 session. Farm growth and
## resource depletion use real commands; explicit backpack fixtures are labeled.
const Session = preload("res://runtime/game_session.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")
const Inventory = preload("res://core/inventory_ledger.gd")
const FixedSession = preload("res://tests/support/deterministic_session.gd")
var checks := 0
var failures := 0
var serial := 0
var temp_root := "user://clear_farm_session_test_%d" % OS.get_process_id()
var legal: Array[Vector2i] = []

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

## 传入 s 时用它（比如自己设了场景名的固定测试身份）；不传就用固定测试身份，场景名 = 测试文件名#第几个会话
## （2026-11-10 起，主管要求：原来用随机存档号，捕虫点、配偶送礼、朽木藏虫这类按存档号掷骰的检查会偶发失败；
## 现在每次跑结果都一样，游戏规则没改）。某个身份碰巧不满足检查时，传一个换了场景名的会话。
func new_session(s = null):
	serial += 1
	if s == null:
		s = FixedSession.new()
		s.fixture_seed = "%s#%d" % [get_script().resource_path.get_file().get_basename(), serial]
		s.quiet = true
	check(s.configure_map("clear_farm").get("ok", false), "configure clear map")
	s.autosave_path = temp_root + "/auto_%d.json" % serial
	check(s.new_game().get("ok", false), "new clear farm")
	if old_start_kit: check(StartKit.give_old(s), "old start kit")
	if roomy_bag: largest_bag(s)
	return s

## 2026-11-12 起开局不给捕虫网、钓竿、鱼饵、种子（开局与玩法解锁）；这些测试照老开局写的，默认补回来。测真开局的测试关掉它。
const StartKit = preload("res://tests/support/start_kit.gd")
var old_start_kit = true

## Test fixture: most suites play with the 48-slot backpack so item counts, not the
## 12-slot starting bag, decide what they check. test_clear_farm_backpack turns it off.
var roomy_bag = true
func largest_bag(s) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains[s.NS]["backpack"] = 3
	# 2026-11-12 起新档的牧棚是旧的（要在森田木工坊修好才能买动物）；这些测试按修好的牧棚写，去掉旧牧棚标记（同旧存档）。
	doc.state.domains[s.NS].erase("barn_repair")
	# The pre-backpack starting kit, which these suites were written against.
	for pair in [["leaf_feed", 5], ["peach_sapling", 1], ["hay", 4]]: doc.state.slots.append({"id": pair[0], "quantity": pair[1], "quality": 0})
	var known = s._acquisition().observe(doc.state.domains[s.NS].acquisition_history, ["leaf_feed", "peach_sapling", "hay"], [])
	check(known.ok, "starting kit known")
	doc.state.domains[s.NS].acquisition_history = known.candidate
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "largest backpack fixture")
	s.ledger = candidate

func run(s, action: String, args: Dictionary = {}) -> Dictionary:
	var result: Dictionary = s.command(action, args)
	check(result.get("ok", false), action + ": " + str(result))
	return result

## 抛一竿，上钩的是鱼为止：2026-11-10 起每次上钩约 5% 是杂物（按存档号和第几竿定），要查鱼的测试用它——
## 是杂物就放弃重抛（最多 20 次）。默认在池塘、不用鱼饵。
func cast_for_fish(s, args: Dictionary = {}) -> Dictionary:
	if args.is_empty(): args = {"site_id": "pond", "bait": false}
	var start: Dictionary = run(s, "fish_start", args)
	for attempt in 20:
		if not start.get("ok", false) or str(s._snapshot().fishing_state.active.get("junk", "")) == "": break
		run(s, "activity_discard", {"session_id": start.session_id})
		start = run(s, "fish_start", args)
	return start

func goto(s, area: String, pos: Vector2) -> void:
	# Test placement only; players reach other areas through edge exits.
	s._area = area
	s.set_player_position(pos)

func at_site(s, id: String) -> void:
	goto(s, Map.SITES[id].area, Map.site_position(id) + Vector2(0, 14)) # 斗虫塔的点按地图点位放（2026-11-13）

func at(s, tile: Vector2i) -> String:
	s._area = "farm"
	s.set_player_position(Map.tile_center(tile))
	return Map.plot_id(tile)

## 2026-11-13 博物馆开馆后，博物笔记在馆里服务台前交、领。
func museum_desk(s) -> void:
	goto(s, "museum_1f", preload("res://runtime/tile_maps.gd").facts("museum_1f").points["服务台前"])

func home(s) -> void:
	s._area = "farm"
	s.set_player_position(Map.SPAWN)

func identified(s, args: Dictionary, label: String) -> Dictionary:
	var request := args.duplicate(true)
	request.operation_id = label
	request.request_seq = s.view().next_request_seq
	request.save_id = s.view().save_id
	return request

func reject(s, action: String, args: Dictionary, label: String) -> void:
	var before: String = s.ledger.to_json()
	var result: Dictionary = s.command(action, args)
	check(not result.get("ok", false), label + " rejected")
	check(s.ledger.to_json() == before, label + " preserves ledger")

func plot(s, id: String) -> Dictionary:
	for entry in s.view().plots:
		if entry.id == id: return entry
	return {}

func fixture_slots(s, slots: Array) -> void:
	# A deliberate capacity fixture; it is never presented as naturally earned inventory.
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.slots = slots.duplicate(true)
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "backpack fixture valid")
	s.ledger = candidate

func write_text(path: String, text: String) -> void:
	var file = FileAccess.open(path, FileAccess.WRITE)
	check(file != null, "open fixture file")
	if file != null:
		file.store_string(text)
		file.close()

func water_position() -> Vector2:
	for y in range(8, 64):
		for x in range(2, 79):
			var p = Map.tile_center(Vector2i(x, y))
			# 既能补水，也能钓鱼（2026-11-03 起钓鱼要四周两格内有水）。
			if Map.walkable(p) and Map.near_water(p) and preload("res://runtime/clear_world.gd").fishing_site_near("farm",p)!="": return p
	return Vector2(-100, -100)

func test_placement_and_costs() -> void:
	var switching = Session.new()
	var default_auto: String = switching.autosave_path
	var default_position: Vector2 = switching.player_position
	check(switching.configure_map("clear_farm").get("ok", false), "pre-game clear map selection")
	check(switching.configure_map("functional_farm").get("ok", false), "pre-game return to original map")
	check(switching.autosave_path == default_auto, "original map restores original autosave namespace")
	check(switching.player_position == default_position, "original map restores original spawn")
	var s = new_session()
	check(s.view().plots.is_empty(), "new map has no empty per-tile records")
	check(s.player_position == Map.SPAWN, "new-map spawn")
	var initial_fingerprint: String = s._save_fingerprint()
	check(not s.configure_map("functional_farm").get("ok", false), "cannot switch map under active state")
	var chosen: Array[Vector2i] = []
	for i in range(30): chosen.append(legal[int(i * (legal.size() - 1) / 29.0)])
	for tile in chosen:
		var id = at(s, tile)
		run(s, "till", {"plot_id": id})
	check(s.view().plots.size() == 30, "more than 24 scattered plots persist")
	check(s.view().stamina == 240, "thirty till commands charge actual stamina")
	check(s._save_fingerprint() == initial_fingerprint, "cultivation does not change configuration identity")
	var id = at(s, chosen[0])
	reject(s, "till", {"plot_id": id}, "already tilled")
	s.set_player_position(Map.SPAWN)
	var far := legal[0]
	for tile in legal:
		if Map.tile_center(tile).distance_to(Map.SPAWN) > 500:
			far = tile
			break
	reject(s, "till", {"plot_id": Map.plot_id(far)}, "remote till")
	s.set_player_position(Map.tile_center(far))
	reject(s, "sleep", {}, "manual sleep away from home")
	var position_before: Vector2 = s.player_position
	s.set_player_position(Vector2(-100, -100))
	check(s.player_position == position_before, "invalid position does not move player")
	for invalid in ["plot_01", "clear_farm:tile:-1:0", "clear_farm:tile:80:0", "clear_farm:tile:1.5:3", "clear_farm:tile:01:3"]:
		reject(s, "till", {"plot_id": invalid}, "invalid grid id " + invalid)
	for tile in [Vector2i(0, 0), Vector2i(63, 10), Vector2i(73, 31), Vector2i(40, 55)]:
		if Map.cultivable(tile): continue
		s.set_player_position(Map.tile_center(tile))
		reject(s, "till", {"plot_id": Map.plot_id(tile)}, "blocked map tile " + str(tile))
	var occupied = Map.objects().keys()[0]
	s.set_player_position(Map.tile_center(occupied))
	reject(s, "till", {"plot_id": Map.plot_id(occupied)}, "landscape object blocks till")
	var exhausted = new_session()
	for i in 50:
		run(exhausted, "till", {"plot_id": at(exhausted, legal[i])})
	# 体力上限 300 后 50 块地耗不完：把时钟和账本一起调成只剩 1 点（两边保持一致），下一块就该因没体力被拒。
	var exhaust_doc = JSON.parse_string(exhausted.ledger.to_json())
	var exhaust_clock = Session.Clock.new()
	exhaust_clock.load_json(exhaust_doc.state.domains.game.clock)
	exhaust_clock.spend_stamina(exhaust_clock.snapshot().stamina - 1)
	exhaust_doc.state.domains.game.clock = exhaust_clock.to_json()
	exhaust_doc.state.stamina = 1
	var exhaust_ledger = exhausted._ledger()
	check(exhaust_ledger.load_json(JSON.stringify(exhaust_doc)).ok, "low stamina fixture valid")
	exhausted.ledger = exhaust_ledger
	var next_id = at(exhausted, legal[50])
	reject(exhausted, "till", {"plot_id": next_id}, "no stamina")
	check(plot(exhausted, next_id).is_empty(), "failed till creates no sparse state")
	var inventory = new_session()
	for i in 9:
		var plot_id = at(inventory, legal[i])
		run(inventory, "till", {"plot_id": plot_id})
		if i < 8: run(inventory, "sow", {"plot_id": plot_id, "crop_id": "turnip"})
		else: reject(inventory, "sow", {"plot_id": plot_id, "crop_id": "turnip"}, "no seeds")
	check(inventory._quantity("turnip_seed") == 0, "eight real turnip seeds consumed")
	var tools = new_session()
	var tool_id = at(tools, legal[0])
	var original_slots: Array = tools.ledger.resource_snapshot().slots
	fixture_slots(tools, original_slots.filter(func(entry): return entry.id != "hoe"))
	reject(tools, "till", {"plot_id": tool_id}, "missing hoe")
	check(tools.view().plots.is_empty(), "missing tool creates no plot")
	fixture_slots(tools, original_slots)
	run(tools, "till", {"plot_id": tool_id})
	fixture_slots(tools, original_slots.filter(func(entry): return entry.id != "watering_can"))
	reject(tools, "water", {"plot_id": tool_id}, "missing watering can")
	var water = new_session()
	for i in 21:
		var plot_id = at(water, legal[i])
		run(water, "till", {"plot_id": plot_id})
		if i < 20: run(water, "water", {"plot_id": plot_id})
		else: reject(water, "water", {"plot_id": plot_id}, "empty watering can")
	check(water._quantity("water") == 0, "20 real water charges consumed")
	home(water)
	reject(water, "refill", {}, "refill away from pond")
	var pond = water_position()
	check(pond.x >= 0, "reachable pond edge exists")
	water.set_player_position(pond)
	run(water, "refill")
	check(water._quantity("water") == 20, "pond refills real water")

func test_water_capacity_migration() -> void:
	var s=new_session()
	check(s.view().water_capacity==20 and s._quantity("water")==20,"ordinary can starts with source twenty charges")
	fixture_resources(s,2500,[{"id":"copper_ore","quantity":5,"quality":0}])
	check(s.advance_time(180.0,false).ok,"blacksmith opens for water upgrade")
	at_site(s,"laotie_blacksmith");run(s,"upgrade_tool",{"tool_id":"watering_can"})
	check(s.view().water_capacity==35 and s._quantity("water")==20,"铜水壶容量三十五，升级不凭空加水（档案五级工具表）")
	goto(s,"farm",water_position())
	run(s,"refill")
	check(s._quantity("water")==35,"铜水壶补满三十五份水")
	check(s.save_game(temp_root+"/water_capacity.json").ok,"save upgraded water inventory")
	check(s.load_game(temp_root+"/water_capacity.json").ok and s._quantity("water")==35 and s.view().water_capacity==35,"升级后的容量和水量经存读档保持")

func test_growth_and_saves() -> void:
	var s = new_session()
	var tile: Vector2i = legal[0]
	var id = at(s, tile)
	var till_request = identified(s, {"plot_id": id}, "clear_till_once")
	run(s, "till", till_request)
	var before: String = s.ledger.to_json()
	check(s.command("till", till_request).get("replayed", false), "till receipt replay")
	check(s.ledger.to_json() == before, "till replay does not charge again")
	run(s, "sow", {"plot_id": id, "crop_id": "turnip"})
	check(s._quantity("turnip_seed") == 7, "sowing uses one real seed")
	for day in 4:
		at(s, tile)
		run(s, "water", {"plot_id": id})
		var amount: int = s._quantity("water")
		run(s, "water", {"plot_id": id})
		check(s._quantity("water") == amount, "repeat watering has no water charge")
		home(s)
		run(s, "sleep", {"expected_day": day + 1})
		check(s.player_position == Map.SPAWN, "sleep returns to new-map home")
		if day == 1:
			var growing_path = temp_root + "/growing.json"
			check(s.save_game(growing_path).get("ok", false), "save growing crop")
			var continued = new_session()
			check(continued.load_game(growing_path).get("ok", false), "reload growing crop")
			check(plot(continued, id).crop == "turnip" and plot(continued, id).growth == 2, "growing crop age and identity restored")
			s = continued
	check(s.view().day == 5 and plot(s, id).stage == "harvest", "four real days mature turnip")
	var slots: Array = s.ledger.resource_snapshot().slots.duplicate(true)
	var packed: Array = []
	for entry in slots:
		if entry.id in ["hoe", "net", "watering_can", "rod"]: packed.append(entry)
	while packed.size() < 48: packed.append({"id": "turnip_seed", "quantity": 99, "quality": 0})
	fixture_slots(s, packed)
	at(s, tile)
	reject(s, "harvest", {"plot_id": id}, "full bag retains mature crop")
	check(plot(s, id).stage == "harvest", "failed harvest keeps crop")
	fixture_slots(s, slots)
	var request = identified(s, {"plot_id": id}, "clear_harvest_once")
	var harvested = run(s, "harvest", request)
	var reward: Dictionary = harvested.get("result", {}).get("harvest", {})
	check(not reward.is_empty(), "harvest has authoritative product result")
	if not reward.is_empty():
		check(s._quantity(reward.product) == int(reward.quantity), "harvest awarded actual inventory")
	before = s.ledger.to_json()
	check(s.command("harvest", request).get("replayed", false), "harvest replay acknowledged")
	check(s.ledger.to_json() == before, "harvest replay does not duplicate reward")
	reject(s, "harvest", {"plot_id": id}, "empty crop cannot harvest twice")
	var save_path = "user://clear_farm_v18/session_test_%d/manual.json" % OS.get_process_id()
	check(s.save_game(save_path).get("ok", false), "v18 creates isolated save directory")
	var save_text = FileAccess.get_file_as_string(save_path)
	var envelope = JSON.parse_string(save_text)
	check(envelope.version == 18, "clear farm writes v18")
	var loaded = new_session()
	check(loaded.load_game(save_path).get("ok", false), "v17 reload")
	check(loaded.player_position == s.player_position, "reload restores world position")
	# JSON restoration normalizes integral float fields to integers; compare values.
	check(loaded.view().day == 5 and Inventory._encode(loaded.view().plots) == Inventory._encode(s.view().plots), "reload restores calendar and all farmland")
	check(loaded.ledger.resource_snapshot().slots == s.ledger.resource_snapshot().slots, "reload restores inventory")
	var old = Session.new()
	check(old.new_game().get("ok", false), "original game still starts")
	before = old.ledger.to_json()
	check(not old.load_game(save_path).get("ok", false) and old.ledger.to_json() == before, "old scene rejects v16 atomically")
	var old_path = temp_root + "/old_v14.json"
	check(old.save_game(old_path).get("ok", false), "original v14 still saves")
	check(JSON.parse_string(FileAccess.get_file_as_string(old_path)).version == 14, "original scene keeps v14")
	before = loaded.ledger.to_json()
	check(not loaded.load_game(old_path).get("ok", false) and loaded.ledger.to_json() == before, "new scene rejects v14 atomically")
	check(FileAccess.get_file_as_string(save_path) == save_text, "cross-map attempts never rewrite original slot")
	var bad_path = temp_root + "/bad.json"
	write_text(bad_path, "{}")
	check(not loaded.load_game(bad_path).get("ok", false) and loaded.ledger.to_json() == before, "broken save preserves active game")
	var altered = envelope.duplicate(true)
	var payload = JSON.parse_string(altered.payload)
	var states: Dictionary = payload.state.domains.game.farm.plots
	var state = states[id]
	states.erase(id)
	states["clear_farm:tile:0:0"] = state
	altered.payload = JSON.stringify(payload)
	altered.checksum = altered.payload.sha256_text()
	write_text(bad_path, JSON.stringify(altered))
	check(not loaded.load_game(bad_path).get("ok", false) and loaded.ledger.to_json() == before, "checksum-valid forbidden soil save rejected")
	# A plain file used as the parent directory is a platform-stable write failure.
	var blocker = temp_root + "/not_a_directory"
	write_text(blocker, "keep")
	loaded.autosave_path = blocker + "/auto.json"
	home(loaded)
	before = loaded.ledger.to_json()
	var day_before: int = loaded.view().day
	check(not loaded.command("sleep").get("ok", false), "failed autosave rejects sleep")
	check(loaded.ledger.to_json() == before and loaded.view().day == day_before, "failed autosave rolls back entire day")
	check(not loaded.save_game(blocker + "/manual.json").get("ok", false), "unwritable manual save rejects")
	check(FileAccess.get_file_as_string(blocker) == "keep", "failed saves preserve blocking file")

func test_time_and_soil() -> void:
	var s = new_session()
	var id = at(s, legal[1])
	run(s, "till", {"plot_id": id})
	var slots=JSON.parse_string(s.ledger.to_json()).state.slots
	fixture_slots(s,slots.filter(func(entry): return entry.id!="hoe"))
	var before_stamina=int(s.view().stamina)
	run(s, "restore_soil", {"plot_id": id})
	check(s.view().plots.is_empty() and s.view().stamina==before_stamina-2, "pickaxe restores empty soil for two stamina without requiring hoe")
	fixture_slots(s,slots)
	run(s, "till", {"plot_id": id})
	for i in 3:
		home(s)
		run(s, "sleep")
	check(s.view().plots.is_empty(), "three empty nights return soil without zombie records")
	var timed = new_session()
	timed.set_player_position(Map.tile_center(legal[0]))
	check(timed.advance_time(50, true).get("ok", false), "paused time call")
	check(timed.view().minute == 360, "pause does not advance clock")
	check(timed.advance_time(1200).get("ok", false), "natural timeout outside home succeeds")
	check(timed.view().day == 2 and timed.player_position == Map.SPAWN, "timeout uses new-map home")
	var restored = new_session()
	check(restored.load_game(timed.autosave_path).get("ok", false), "natural timeout autosave reloads")
	check(restored.view().day == 2 and restored.view().money == timed.view().money, "timeout penalty not applied again on load")

func site_stand(id: String) -> Vector2:
	return Vector2(Map.SITES[id].position[0], Map.SITES[id].position[1]) + Vector2(0, 14)

func test_trade() -> void:
	var s = new_session()
	var merchants: Array = s.view().merchants
	var grocery = {}
	for entry in merchants:
		if entry.id == "mira_grocery": grocery = entry
	# 2026-11-11 花井餐馆、清源神社授与所接进来后是 9 家（原来 6 家店加早市）。
	check(merchants.size() == 9 and not grocery.is_empty(), "clear farm lists the eight shops and the Saturday market")
	var offer = ""
	var price = 0
	for entry in grocery.offers:
		if entry.item_id == "turnip_seed":
			offer = entry.offer_id
			price = int(entry.price)
	check(offer != "" and price > 0, "grocery sells turnip seeds")
	at_site(s, "mira_grocery")
	reject(s, "buy", {"offer_id": offer, "quantity": 1}, "grocery closed at 06:00")
	var guard = 0
	while int(s.view().minute) < 540 and guard < 400:
		s.advance_time(30.0, false)
		guard += 1
	check(int(s.view().minute) >= 540, "clock reaches grocery hours")
	home(s)
	reject(s, "buy", {"offer_id": offer, "quantity": 1}, "buy away from grocery")
	at_site(s, "mira_grocery")
	for entry in s.view().merchants:
		if entry.id == "mira_grocery": check(entry.nearby and entry.open, "grocery nearby and open")
	var money = int(s.view().money)
	var seeds = s._quantity("turnip_seed")
	run(s, "buy", {"offer_id": offer, "quantity": 2})
	check(int(s.view().money) == money - price * 2 and s._quantity("turnip_seed") == seeds + 2, "purchase spends money and adds seeds")
	var market_listed = false
	for entry in s._merchant_view(s._domains(s._snapshot()).clock):
		if entry.id == "saturday_market": market_listed = true
	check(market_listed, "placed Saturday market is listed")
	var slots: Array = JSON.parse_string(s.ledger.to_json()).state.slots
	slots.append({"id": "turnip", "quantity": 5, "quality": 0})
	fixture_slots(s, slots)
	var sale = s.quote_trade("sell", {"shop_id": "mira_grocery", "item_id": "turnip", "quality": 0, "quantity": 1})
	check(sale.get("ok", false) and int(sale.unit_price) > 0, "grocery quotes crop sale")
	money = int(s.view().money)
	run(s, "sell", {"shop_id": "mira_grocery", "item_id": "turnip", "quality": 0, "quantity": 1})
	check(int(s.view().money) == money + int(sale.total_price) and s._quantity("turnip") == 4, "sale pays immediately")
	reject(s, "ship", {"item_id": "turnip", "quality": 0, "quantity": 2}, "ship away from bin")
	at_site(s, "shipping_bin")
	check(s.view().shipping.available, "shipping bin reachable")
	run(s, "ship", {"item_id": "turnip", "quality": 0, "quantity": 2})
	var pending = int(s.view().shipping.pending)
	check(pending > 0 and s._quantity("turnip") == 2, "shipping holds payment until day end")
	money = int(s.view().money)
	home(s)
	run(s, "sleep", {"expected_day": 1})
	check(int(s.view().day) == 2 and int(s.view().money) == money + pending and int(s.view().shipping.pending) == 0, "shipment settles next morning")
	var path = temp_root + "/trade.json"
	check(s.save_game(path).get("ok", false), "trade save")
	var restored = Session.new()
	restored.configure_map("clear_farm")
	check(restored.load_game(path).get("ok", false) and int(restored.view().money) == int(s.view().money), "trade money survives reload")

# A standable spot next to an obstacle tile, within command reach.
func beside(s, tile: Vector2i) -> Vector2:
	for offset in [Vector2(0, 16), Vector2(0, -16), Vector2(16, 0), Vector2(-16, 0), Vector2(0, 24), Vector2(20, 12), Vector2(-20, 12)]:
		var p = Map.tile_center(tile) + offset
		if Map.walkable(p, s.view().get("cleared", {})): return p
	return Vector2(-1, -1)

func find_obstacle(s, kinds: Array, terrain_ok: bool) -> Vector2i:
	var objects = Map.objects()
	for tile in objects:
		if objects[tile].kind in kinds and beside(s, tile).x >= 0 and (not terrain_ok or Map.terrain_cultivable(tile)): return tile
	return Vector2i(-1, -1)

func hit(s, tile: Vector2i, tool: String) -> Dictionary:
	return s.command("clear_obstacle", {"plot_id": Map.plot_id(tile), "tool_id": tool})

func test_clearing() -> void:
	var s = new_session()
	# 2026-11-14 总表：开局的石头并进小石头（普通镐子 1 下、石头 1 个）
	var rock = find_obstacle(s, ["pebble"], true)
	check(rock.x >= 0, "reachable pebble on cultivable terrain")
	s.set_player_position(beside(s, rock))
	var id = Map.plot_id(rock)
	reject(s, "till", {"plot_id": id}, "till under uncleared pebble")
	reject(s, "clear_obstacle", {"plot_id": id, "tool_id": "axe"}, "axe on pebble")
	var stamina = int(s.view().stamina)
	var last = hit(s, rock, "pickaxe")
	check(int(s.view().stamina) == stamina - 2, "each hit costs tool stamina")
	check(s._quantity("stone") == 0 and not s.view().ground_drops.is_empty(), "pebble drops land on the ground first")
	check(s.pick_ground_drops().get("ok", false), "pick up pebble drops")
	var stone = s._quantity("stone")
	check(last.get("ok", false) and last.result.clearing.cleared and stone == 1, "one pickaxe hit clears a pebble for one stone")
	check(s.view().cleared.has(id) and not s.view().obstacle_damage.has(id), "cleared rock recorded")
	reject(s, "clear_obstacle", {"plot_id": id, "tool_id": "pickaxe"}, "cleared rock cannot be hit again")
	s.set_player_position(Map.tile_center(rock))
	check(s.player_position == Map.tile_center(rock), "cleared rock tile walkable")
	run(s, "till", {"plot_id": id})
	var tree = find_obstacle(s, ["oak", "maple", "cedar"], false)
	check(tree.x >= 0, "reachable tree")
	s.set_player_position(beside(s, tree))
	reject(s, "clear_obstacle", {"plot_id": Map.plot_id(tree), "tool_id": "hoe"}, "hoe on tree")
	# 档案 §11 五级工具：普通斧砍树十下、树桩五下；少一击仍不能完成。
	for index in 9: hit(s, tree, "axe")
	check(not s.view().farm_stumps.has(Map.plot_id(tree)) and not s.view().cleared.has(Map.plot_id(tree)), "普通斧第九下树仍未倒")
	hit(s, tree, "axe")
	s.pick_ground_drops()
	var wood = s._quantity("wood")
	check(s.view().farm_stumps.has(Map.plot_id(tree)) and not s.view().cleared.has(Map.plot_id(tree)) and wood >= 4 and wood <= 7, "普通斧十下砍倒树，掉四至七木材并留下树桩")
	for index in 4: hit(s, tree, "axe")
	check(s.view().farm_stumps.has(Map.plot_id(tree)) and not s.view().cleared.has(Map.plot_id(tree)), "普通斧砍树桩第四下仍未清掉")
	hit(s, tree, "axe")
	s.pick_ground_drops()
	check(s.view().cleared.has(Map.plot_id(tree)) and s._quantity("wood") >= wood + 3 and s._quantity("wood") <= wood + 5, "再砍五下清掉树桩，追加三至五木材")
	var weeds = find_obstacle(s, ["weeds", "tallgrass"], false)
	s.set_player_position(beside(s, weeds))
	check(hit(s, weeds, "hoe").get("ok", false) and s.view().cleared.has(Map.plot_id(weeds)), "hoe clears weeds in one hit")
	var path = temp_root + "/cleared.json"
	check(s.save_game(path).get("ok", false), "clearing save")
	var restored = Session.new()
	restored.configure_map("clear_farm")
	check(restored.load_game(path).get("ok", false), "clearing reload")
	check(restored.view().cleared.size() == 3 and restored._quantity("stone") == stone, "cleared tiles and drops survive reload")
	var doc = JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload = JSON.parse_string(doc.payload)
	payload.state.domains.game.clearing.cleared[Map.plot_id(Vector2i(0, 0))] = true
	doc.payload = JSON.stringify(payload)
	doc.checksum = doc.payload.sha256_text()
	write_text(temp_root + "/bad_clearing.json", JSON.stringify(doc))
	check(not Session.new().load_game(temp_root + "/bad_clearing.json").get("ok", false), "forged clearing of empty tile rejected")

func test_fishing() -> void:
	var s = new_session()
	# 2026-11-11：竹竿挂不了饵，要和竿以上（滨野渔具摊按钓鱼等级买）；这里直接给一根和竿。
	# 2026-11-12：开局不再送鱼饵，这里一并给 5 个。
	fixture_resources(s, 500, [{"id": preload("res://runtime/item_names.gd").id("和竿"), "quantity": 1, "quality": 0}, {"id": "bait", "quantity": 5, "quality": 0}])
	# 2026-11-12：饵装在竿上，先把 5 个饵挂到和竿上。
	var rod_id = preload("res://runtime/item_names.gd").id("和竿")
	check(s.command("rod_equip", {"rod": rod_id, "slot": "bait", "item_id": "bait", "quantity": 5}).get("ok", false), "hang the bait on the rod")
	var on_rod = func() -> int: return int(s._snapshot().get("rod_gear", {}).get(rod_id, {}).get("bait", {}).get("count", 0))
	home(s)
	reject(s, "fish_start", {"site_id": "pond", "bait": true}, "fishing away from water")
	s.set_player_position(water_position())
	var bait = on_rod.call()
	var stamina = int(s.view().stamina)
	var started = s.command("fish_start", {"site_id": "pond", "bait": true})
	check(started.get("ok", false) and s.fishing_session != null, "cast from clear-farm shoreline: " + str(started))
	if s.fishing_session == null: return
	check(on_rod.call() == bait - 1 and int(s.view().stamina) == stamina - 2, "cast spends bait on the rod and stamina")
	check(not s.save_game(temp_root + "/fishing.json").get("ok", false), "cannot save mid-cast")
	s.fishing_session.cancel()
	var finished = s.command("fish_finish", {"session_id": started.session_id})
	check(finished.get("ok", false) and not finished.result.caught and s.fishing_session == null, "cancelled cast settles without fish")
	var again = s.command("fish_start", {"site_id": "pond", "bait": false})
	check(again.get("ok", false), "second cast without bait")
	var dropped = s.command("activity_discard", {"session_id": again.get("session_id", "")})
	check(dropped.get("ok", false) and s.fishing_session == null and on_rod.call() == bait - 2, "abandon cast keeps the bait it already used")
	check(s.save_game(temp_root + "/after_fishing.json").get("ok", false), "save after fishing")

func test_villagers() -> void:
	var s = new_session()
	var people: Array = s.view().characters
	# 2026-11-07 换成 56 名村民：每人在自己那张图（屋里、街上；出海的看不到），站的格子能走。
	check(people.size() == 56, "56 villagers in the world")
	var target = {}
	for c in people:
		var at = Vector2(c.position[0], c.position[1])
		var placed = c.area == "" or (World.AREAS.has(c.area) and (c.walking or World.walkable(c.area, at)))
		check(placed, "villager stands on a walkable cell " + str(c.id))
		if c.available and c.area != "" and target.is_empty(): target = c
	check(not target.is_empty(), "a villager is available at dawn")
	if target.is_empty(): return
	home(s)
	reject(s, "talk", {"npc_id": target.id}, "talk from far away")
	goto(s, target.area, Vector2(target.position[0], target.position[1]))
	var talked = s.command("talk", {"npc_id": target.id})
	check(talked.get("ok", false) and str(talked.result.get("text", "")) != "", "talk returns dialogue")
	var slots: Array = JSON.parse_string(s.ledger.to_json()).state.slots
	slots.append({"id": "turnip", "quantity": 2, "quality": 0})
	fixture_slots(s, slots)
	var candidates = s.gift_candidates(target.id)
	check(candidates.get("available", false), "gift candidates open beside villager")
	var gift = s.command("gift", {"npc_id": target.id, "item_id": "turnip", "quality": 0})
	check(gift.get("ok", false) and s._quantity("turnip") == 1, "gift consumes one turnip")
	# 2026-11-09 起每人每天只能送一次（每周两次、生日另一次在送礼测试里核对）。
	check(str(s.command("gift", {"npc_id": target.id, "item_id": "turnip", "quality": 0}).get("error", "")) == "gift_daily_limit", "a second gift the same day is refused")
	slots.append({"id": "turnip", "quantity": 1, "quality": 0})
	fixture_slots(s, s.ledger.resource_snapshot().slots + [{"id": "turnip", "quantity": 1, "quality": 0}])
	reject(s, "gift", {"npc_id": target.id, "item_id": "turnip", "quality": 0}, "no more gifts today")
	check(s.save_game(temp_root + "/villagers.json").get("ok", false), "save after talk and gift")
	var restored = Session.new()
	restored.configure_map("clear_farm")
	check(restored.load_game(temp_root + "/villagers.json").get("ok", false), "reload after talk and gift")

func fixture_resources(s, money: int, extra: Array) -> void:
	# Explicit money/backpack fixture for farmstead actions, never presented as earned.
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.money = money
	doc.state.slots.append_array(extra)
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "resource fixture valid")
	s.ledger = candidate

## 夹具：改账本里的游戏状态（patch 收到 game 域）。
func patch_game(s, patch: Callable) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	patch.call(doc.state.domains.game)
	# 11-18：会话记了每道关口哪天打通（gate_days），夹具直接改 gates 时把已不在名单里的日子一起去掉，跟真游戏一致
	var g: Dictionary = doc.state.domains.game
	if g.get("gate_days") is Dictionary and g.get("gates") is Array:
		for k in g.gate_days.keys():
			if not k in g.gates: g.gate_days.erase(k)
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "patched game state valid")
	s.ledger = candidate

## 夹具：工具升到几级（2026-11-09，关卡要铜斧、铜镐）。
func set_tool_level(s, tool: String, level: int) -> void:
	patch_game(s, func(g): g.production.tools[tool] = level)

func _wishes_patch(g: Dictionary, id: String, stars: Array) -> void:
	g.social.npcs[id].wishes = stars
	g.social.npcs[id].points = maxi(int(g.social.npcs[id].points), 100 * int(stars.max()))

## 夹具：某位村民这几颗心的心愿算完成（好感给到最高那颗心）。
func wishes_done(s, id: String, stars: Array) -> void:
	patch_game(s, _wishes_patch.bind(id, stars))

func test_farmstead() -> void:
	var s = new_session()
	fixture_resources(s, 5000, [{"id": "wood", "quantity": 3, "quality": 0}])
	var orchard_tile = Vector2i(Map.ORCHARD_TILES.orchard_01[0], Map.ORCHARD_TILES.orchard_01[1])
	s.set_player_position(Map.orchard_center("orchard_01") + Vector2(0, 16))
	reject(s, "till", {"plot_id": Map.plot_id(orchard_tile)}, "orchard site reserved from tilling")
	home(s)
	reject(s, "tree_plant", {"plot_id": "orchard_01", "species": "peach"}, "plant from far away")
	s.set_player_position(Map.orchard_center("orchard_01") + Vector2(0, 16))
	run(s, "tree_plant", {"plot_id": "orchard_01", "species": "peach"})
	check(s.view().trees.size() == 1 and s._quantity("peach_sapling") == 0, "sapling planted on orchard site")
	reject(s, "tree_plant", {"plot_id": "orchard_01", "species": "peach"}, "occupied orchard site")
	reject(s, "tree_harvest", {"tree_id": s.view().trees[0].id}, "young tree has no fruit")
	home(s)
	# 2026-11-09 新物品：开局就会的肥料是草木灰（木材 3 → 5 份），堆肥改用堆肥箱做。
	var ash = Session.Config.item_id_by_name("草木灰")
	run(s, "craft", {"recipe_id": ash})
	check(s._quantity(ash) == 5 and s._quantity("wood") == 0, "craft fertilizer at home")
	var field = legal[0]
	at(s, field)
	run(s, "till", {"plot_id": Map.plot_id(field)})
	run(s, "fertilize", {"plot_id": Map.plot_id(field), "fertilizer_id": "ash"})
	check(s._quantity(ash) == 4 and plot(s, Map.plot_id(field)).get("fertilizer", "") == "ash", "fertilize consumes crafted fertilizer")
	home(s)
	# 2026-11-09：练习委托是临时内容，手册里不再列出（委托都在广场告示板，见 test_clear_farm_mine 的 test_board）。
	check(not s.view().progression.available_quests.any(func(q): return str(q.id).begins_with("practice_")), "practice requests are no longer listed")
	var guard = 0
	while int(s.view().minute) < 540 and guard < 400:
		s.advance_time(30.0, false)
		guard += 1
	at_site(s, "suhe_ranch")
	var quote = s.quote_trade("animal_buy", {"species": "chicken"})
	check(quote.get("can_commit", false), "ranch quotes chicken: " + str(quote))
	run(s, "animal_buy", {"species": "chicken"})
	var animals: Array = s.view().livestock.animals
	check(animals.size() == 1 and int(s.view().money) == 5000 - 800, "chicken bought for 800")
	home(s)
	reject(s, "animal_care", {"animal_id": animals[0].id}, "care away from pen")
	var pen = Map.pen_rect()
	# 2026-11-05 新农场的畜栏南边是一排篱笆（挡路），站在篱笆外面一格
	s.set_player_position(Vector2(pen.get_center().x, pen.end.y + 24))
	run(s, "animal_care", {"animal_id": animals[0].id})
	run(s, "animal_feed", {"quantity": 4})
	run(s, "animal_grazing", {"enabled": true})
	check(int(s.view().livestock.hay) == 4 and s.view().livestock.grazing, "hay stored and grazing on")
	check(s.save_game(temp_root + "/farmstead.json").get("ok", false), "farmstead save")
	var restored = Session.new()
	restored.configure_map("clear_farm")
	check(restored.load_game(temp_root + "/farmstead.json").get("ok", false) and restored.view().trees.size() == 1 and restored.view().livestock.animals.size() == 1, "farmstead reload")

func test_insects() -> void:
	# 2026-11-10 固定测试身份：捕虫点每天按存档号随机生成，随机存档号约 1% 第一天一个点都不开（规则允许，不改），
	# 原来这条会偶发失败。这个身份第一天开 4 个点，能走完挥网、捉到成虫、练习斗虫和存档；改了捕虫规则或虫表后
	# 如果这里第一天没有点，换一个场景名（fixture_seed）再挑。
	var fixed = FixedSession.new()
	fixed.fixture_seed = "clear_farm_session_insects"
	var s = new_session(fixed)
	var point = {}
	for entry in s.view().capture_points:
		if entry.available and point.is_empty(): point = entry
	check(not point.is_empty(), "an insect point is active on day one")
	if point.is_empty(): return
	home(s)
	reject(s, "capture", {"point_id": point.id}, "capture away from grass")
	var at = Map.capture_spot(point.id)
	check(Vector2(point.position[0], point.position[1]) == at and World.walkable(point.area, at), "capture point mapped onto walkable grass")
	goto(s, point.area, at)
	var caught = s.command("capture", {"point_id": point.id})
	check(caught.get("ok", false), "net swing at mapped point: " + str(caught))
	reject(s, "capture", {"point_id": point.id}, "same point once per day")
	if not caught.get("ok", false) or not caught.result.capture.caught: return
	var bug = str(caught.insect_id)
	check(s.view().insects.size() == 1, "caught insect joins the box")
	if not s.view().insects[0].get("adult", true): return # 抓到幼虫：幼虫不能斗虫
	var started = s.command("battle_start", {"insect_id": bug})
	check(started.get("ok", false) and s.battle_arena != null, "practice battle starts " + str(started.get("error", "")))
	if s.battle_arena == null: return
	var guard = 0
	while s.battle_arena.snapshot().get("result", {}).is_empty() and guard < 20000:
		s.battle_arena.advance(0.1)
		guard += 1
	var finished = s.command("battle_finish", {"session_id": started.session_id})
	check(finished.get("ok", false) and s.battle_arena == null, "practice battle settles")
	check(s.save_game(temp_root + "/insects.json").get("ok", false), "save with insect")

func test_temple() -> void:
	var s = new_session()
	var regions: Array = s.view().progression.regions
	check(regions.size() == 11 and regions[0].name == "山门" and int(regions[0].cost.money) == 100 and int(regions[0].cost.items.wood) == 20 and int(regions[10].trial_depth) == 50, "source restoration table")
	fixture_resources(s, 1000, [{"id": "wood", "quantity": 60, "quality": 0}, {"id": "stone", "quantity": 40, "quality": 0}, {"id": "fiber", "quantity": 15, "quality": 0}])
	reject(s, "temple_repair", {"id": "ruin_01"}, "repair away from ruins")
	goto(s, Map.TEMPLE_SITE.area, Vector2(Map.TEMPLE_SITE.position[0], Map.TEMPLE_SITE.position[1]) + Vector2(0, 12))
	reject(s, "temple_repair", {"id": "ruin_02"}, "repairs follow strict order")
	run(s, "temple_repair", {"id": "ruin_01"})
	check(int(s.view().money) == 900 and s._quantity("wood") == 40 and s._quantity("stone") == 25 and s._quantity("fiber") == 10, "mountain gate payment")
	check(s.view().progression.regions[0].restored and not s.view().progression.has("popularity"), "gate restored (popularity removed 2026-11-05)")
	reject(s, "temple_repair", {"id": "ruin_01"}, "gate cannot be restored twice")
	run(s, "temple_repair", {"id": "ruin_02"})
	reject(s, "temple_repair", {"id": "ruin_03"}, "worship hall needs quartz")
	check(s.view().progression.regions[1].restored, "two restorations")
	check(s.save_game(temp_root + "/temple.json").get("ok", false), "temple save")
	var restored = Session.new()
	restored.configure_map("clear_farm")
	check(restored.load_game(temp_root + "/temple.json").get("ok", false) and restored.view().progression.regions[1].restored, "restorations survive reload")

func test_tool_upgrade() -> void:
	var s = new_session()
	fixture_resources(s, 3000, [{"id": "copper_ore", "quantity": 10, "quality": 0}])
	var guard = 0
	while int(s.view().minute) < 540 and guard < 400:
		s.advance_time(30.0, false)
		guard += 1
	home(s)
	reject(s, "upgrade_tool", {"tool_id": "pickaxe"}, "upgrade away from blacksmith")
	at_site(s, "laotie_blacksmith")
	reject(s, "upgrade_tool", {"tool_id": "sword"}, "unknown tool")
	run(s, "upgrade_tool", {"tool_id": "pickaxe"})
	check(int(s.view().tool_levels.pickaxe) == 1 and int(s.view().money) == 1000 and s._quantity("copper_ore") == 5, "copper pickaxe costs 2000G and 5 copper ore")
	reject(s, "upgrade_tool", {"tool_id": "axe"}, "second copper upgrade lacks money")
	var rock = find_obstacle(s, ["pebble"], false)
	goto(s, "farm", beside(s, rock))
	var second = hit(s, rock, "pickaxe")
	check(second.get("ok", false) and second.result.clearing.cleared, "copper pickaxe breaks a pebble in one hit")
	check(s.save_game(temp_root + "/tools.json").get("ok", false), "save with upgraded tool")
	var restored = Session.new()
	restored.configure_map("clear_farm")
	check(restored.load_game(temp_root + "/tools.json").get("ok", false) and int(restored.view().tool_levels.pickaxe) == 1, "tool level survives reload")

func test_areas() -> void:
	var s = new_session()
	check(s.current_area() == "farm" and s.view().area == "farm", "new game starts on the farm")
	# 2026-11-06 22 张正式地图（都是色块灰盒，走地图边上的出口来回）和自己家（走回农场的门）；2026-11-07 加了 28 间村民的屋子（从门进）。
	# 2026-11-09 升级与修复建筑的室内：自己家二楼（楼梯上下）、温室、牧棚扩建前后、惊蛰宫三殿。
	# 2026-11-12 云隐温泉汤屋的室内三间（大堂、男汤、女汤）：47 间 room_；2026-11-13 博物馆两层、斗虫塔十层：89 个区域；2026-11-16 汤屋男女更衣室两间：49 间 room_；2026-11-16 博物馆水族馆进来时实际 92 个（之前已加了汤屋更衣室等，原写的 89 没跟上）
	check(World.AREAS.size() == 98 and World.AREAS.has("home") and World.AREAS.has("home_2f") and World.EXITS.keys() == ["home_to_farm", "home_up", "home_down"], "the 22 world maps, 55 room_ interiors, the home with its upstairs and upgrade/repair/museum/tower rooms")
	check(World.AREAS.keys().filter(func(a): return a.begins_with("room_")).size() == 55 and World.AREAS.keys().all(func(a): return not a.begins_with("room_") or World.AREAS[a].get("interior", false)), "all 55 room_ maps are interiors")
	check(World.AREAS.keys().all(func(a): return a in ["home", "home_2f"] or (World.AREAS[a].get("tile", false) and preload("res://runtime/tile_maps.gd").has(a))), "every area but the home is a registered tile map")
	reject_travel(s, "farm_to_village", "deleted exit (the farm's west exit is a tile map trigger now)")
	# 2026-11-05 农场换成新农场图块版，旧存档作废：存档版本升到 16，v15 的存档读不进来（样本留着就为验这一条）；2026-11-07 又升到 17。
	var older = Session.new()
	older.configure_map("clear_farm")
	check(older.load_game("res://tests/fixtures/clear_farm_v15_pre_temple.json").get("error", "") == "unsupported_save_version", "v15 saves are rejected since the farm was rebuilt")

func reject_travel(s, exit_id: String, label: String) -> void:
	check(not s.travel(exit_id).get("ok", false), label + " rejected")

func _initialize() -> void:
	# 2026-11-03 地图上已去掉可破坏、可拾取的点；这里临时放回删除前的点位，继续检验这些系统的规则。
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	for y in 65:
		for x in 80:
			var tile := Vector2i(x, y)
			if Map.cultivable(tile) and Map.walkable(Map.tile_center(tile)) and not Map.reserved(tile) and not Map.greenhouse_tile(tile): legal.append(tile)
	check(legal.size() > 100, "map has ample cultivable scattered land")
	if legal.size() <= 100:
		quit(1)
		return
	test_placement_and_costs()
	test_water_capacity_migration()
	test_growth_and_saves()
	test_time_and_soil()
	test_trade()
	test_clearing()
	test_fishing()
	test_villagers()
	test_farmstead()
	test_insects()
	test_temple()
	test_tool_upgrade()
	test_areas()
	print("Clear farm session: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
