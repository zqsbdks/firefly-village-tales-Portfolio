extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 海运杂货船商久住航一全链路测试（docs/gameplay/船商.md）：
## 1. 排期与时段：第 1 年春 16 起每周二、四 8:30-16:30 停船、9:00-16:00 开摊，台风与节日停航且不顺延；
## 2. 航线与货单：同存档同日确定性分配北/南航线与限量现货（含种子、家具、鱼饵、30% 护身符、虫粮、15% 稀有虫卵）；
## 3. 订货系统：1.1 倍价、30% 定金、70% 余款、限购上限、限同时 1 单、次趟到来可取、满包拒取、退单退半、3 趟过期退半当面说明；
## 4. 旧档兼容：无 trader 字段的旧存档可正常读取；
## 5. 新物品玩法：鲱鱼籽团/椰丝团/罗盘吊坠/子安贝、黑麦过冬与镰刀收割、百香果攀援、虫粮喂食、货箱矮桌与挂画吊灯；
## 6. Harbor 现场、BoatTraderView 双页签弹窗与日历标记。

const BoatTraderDomain = preload("res://core/boat_trader_domain.gd")
const BoatTraderConfig = preload("res://runtime/boat_trader_config.gd")
const FarmFishing = preload("res://runtime/game_fishing.gd")
const Config = preload("res://runtime/game_config.gd")
const Names = preload("res://runtime/item_names.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const BoatTraderView = preload("res://ui/clear_farm/boat_trader_view.gd")


func _goto_harbor(s) -> void:
	var lay: Dictionary = BoatTraderConfig.harbor_layout()
	var pos: Array = lay.get("site_pos", [696, 800])
	goto(s, str(lay.get("area", "shiomi_harbor")), Vector2(float(pos[0]), float(pos[1])))


func _give(s, items: Dictionary, add_money: int = 0) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	if add_money != 0:
		doc.state.money = int(doc.state.money) + add_money
	for id in items:
		doc.state.slots.append({"id": str(id), "quantity": int(items[id]), "quality": 0})
	if not items.is_empty():
		var known = s._acquisition().observe(doc.state.domains[s.NS].acquisition_history, items.keys(), [])
		check(known.ok, "give items observe ok")
		doc.state.domains[s.NS].acquisition_history = known.candidate
	var patched = s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok", false), "give items fixture")
	s.ledger = patched


func _set_minute(s, minute: int) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	var clock = JSON.parse_string(doc.state.domains[s.NS].clock)
	clock.state.minute = minute
	clock.state.remainder = 0.0
	clock.state.stamina = 300
	clock.state.exhausted = false
	doc.state.domains[s.NS].clock = JSON.stringify(clock)
	doc.state.stamina = 300
	var patched = s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok", false), "patch clock minute=%d" % minute)
	s.ledger = patched


func _advance_to_day(s, target_day: int) -> void:
	while int(s.view().day) < target_day:
		home(s)
		var r: Dictionary = s.command("sleep", {})
		check(r.get("ok", false), "sleep to day %d: %s" % [int(s.view().day) + 1, str(r)])
		if not r.get("ok", false):
			return


func _next_arrival(s, skip_days: int = 0) -> int:
	for _i in range(40):
		var st: Dictionary = s.boat_trader_status()
		if bool(st.get("scheduled", false)) and int(st.get("day", 0)) >= skip_days:
			return int(st.day)
		home(s)
		var r: Dictionary = s.command("sleep", {})
		if not r.get("ok", false):
			check(false, "next_arrival sleep failed: %s" % str(r))
			return -1
	return -1


func _plant_tile() -> Vector2i:
	for y in range(26, 36):
		for x in range(56, 70):
			var tile := Vector2i(x, y)
			if Map.cultivable(tile) and Map.walkable(Map.tile_center(tile)) and Map.obstacle_at(tile) == "":
				return tile
	return Vector2i(-1, -1)


func test_schedule_and_hours() -> void:
	var s = new_session()
	var cfg: Dictionary = BoatTraderConfig.all()
	for early_day in [2, 4, 9, 11]:
		check(not BoatTraderDomain.is_scheduled_day(cfg, early_day, "sun", ""), "day %d before Spring 16 not scheduled" % early_day)
	check(BoatTraderDomain.is_scheduled_day(cfg, 16, "sun", ""), "day 16 (Tue) scheduled")
	check(BoatTraderDomain.is_scheduled_day(cfg, 18, "sun", ""), "day 18 (Thu) scheduled")
	check(not BoatTraderDomain.is_scheduled_day(cfg, 16, "storm", ""), "storm skips day 16")
	check(not BoatTraderDomain.is_scheduled_day(cfg, 17, "sun", ""), "Wednesday never scheduled")
	check(not BoatTraderDomain.is_scheduled_day(cfg, 19, "sun", ""), "Friday never postponed onto")
	check(not BoatTraderDomain.is_scheduled_day(cfg, 18, "rain", "spring_fest"), "festival day skipped")
	check(not BoatTraderDomain.is_docked(cfg, 16, 509, "sun", "") and BoatTraderDomain.is_docked(cfg, 16, 510, "sun", ""), "domain minute boundary 509 vs 510")
	check(not BoatTraderDomain.is_shop_open(cfg, 16, 539, "sun", "") and BoatTraderDomain.is_shop_open(cfg, 16, 540, "sun", ""), "domain shop open 539 vs 540")
	check(BoatTraderDomain.is_shop_open(cfg, 16, 959, "sun", "") and not BoatTraderDomain.is_shop_open(cfg, 16, 960, "sun", ""), "domain shop close 959 vs 960")
	check(BoatTraderDomain.is_docked(cfg, 16, 989, "sun", "") and not BoatTraderDomain.is_docked(cfg, 16, 990, "sun", ""), "domain undock 989 vs 990")

	_advance_to_day(s, 16)
	var first_day := _next_arrival(s, 16)
	check(first_day >= 16, "reached scheduled arrival day %d" % first_day)
	_set_minute(s, 500)  # 8:20
	_goto_harbor(s)
	var st_pre: Dictionary = s.boat_trader_status()
	check(bool(st_pre.scheduled) and not bool(st_pre.docked) and not bool(st_pre.open), "8:20 not docked yet")
	_set_minute(s, 510)  # 8:30
	var st_dock: Dictionary = s.boat_trader_status()
	check(bool(st_dock.docked) and not bool(st_dock.open), "8:30 docked but stall not open yet")
	var early_buy: Dictionary = s.command("trader_buy", {"item_id": str(st_dock.offers[0].item), "quantity": 1})
	check(not early_buy.get("ok", false) and str(early_buy.get("error", "")) == "shop_closed", "8:30 buy rejected with shop_closed")
	_set_minute(s, 540)  # 9:00
	var st_open: Dictionary = s.boat_trader_status()
	check(bool(st_open.docked) and bool(st_open.open) and bool(st_open.near), "9:00 docked and open at harbor pier")
	_set_minute(s, 960)  # 16:00
	var st_close: Dictionary = s.boat_trader_status()
	check(bool(st_close.docked) and not bool(st_close.open), "16:00 still docked for 30m grace, stall closed")
	var late_buy: Dictionary = s.command("trader_buy", {"item_id": str(st_close.offers[0].item), "quantity": 1})
	check(not late_buy.get("ok", false) and str(late_buy.get("error", "")) == "shop_closed", "16:00 buy rejected with shop_closed")
	_set_minute(s, 990)  # 16:30
	var st_gone: Dictionary = s.boat_trader_status()
	check(not bool(st_gone.docked) and not bool(st_gone.open), "16:30 departed cleanly")


func test_routes_stock_and_orders() -> void:
	var cfg: Dictionary = BoatTraderConfig.all()
	var seen_routes := {}
	var saw_charm := false
	var saw_egg := false
	for k in range(30):
		var sid := "seed_bt_%d" % k
		var d := 16 + k * 2
		var rt := BoatTraderDomain.route_for(cfg, sid, d)
		seen_routes[rt] = true
		var man := BoatTraderDomain.manifest_for(cfg, sid, d)
		for row in man:
			if str(row.category) == "charm":
				saw_charm = true
				check(not bool(row.orderable) and int(row.max_stock) == 1, "charm is non-orderable stock 1")
			elif str(row.category) == "egg":
				saw_egg = true
				check(not bool(row.orderable) and int(row.buy) == 2500 and int(row.max_stock) == 1, "rare_egg is 2500G non-orderable stock 1")
	check(seen_routes.has("north") and seen_routes.has("south"), "deterministic pool spans both north and south routes")
	check(saw_charm and saw_egg, "probabilistic charm (30%) and rare_egg (15%) appear across voyages")

	var s = new_session()
	_give(s, {}, 30000)
	_advance_to_day(s, 16)
	var d16 := _next_arrival(s, 16)
	check(d16 >= 16, "reached first non-festival arrival day")
	_goto_harbor(s)
	_set_minute(s, 540)
	var st: Dictionary = s.boat_trader_status()
	var save_path := temp_root + "/bt_reload.json"
	var seed_row := {}
	for o in st.offers:
		if str(o.category) == "seed" and seed_row.is_empty():
			seed_row = o
			break
	check(not seed_row.is_empty(), "manifest includes at least 1 seed row")
	var seed_id := str(seed_row.item)
	var max_s := int(seed_row.max_stock)
	check(s.command("trader_buy", {"item_id": seed_id, "quantity": max_s}).get("ok", false), "buy full seed stock succeeds")
	var over_buy: Dictionary = s.command("trader_buy", {"item_id": seed_id, "quantity": 1})
	check(not over_buy.get("ok", false) and str(over_buy.get("error", "")) == "trader_out_of_stock", "buying past stock limit fails cleanly")
	check(str(s.command("trader_buy", {"item_id": "turnip_seed", "quantity": 1}).get("error", "")) == "trader_offer_unavailable", "non-voyage item buy rejected")

	var ord_qty := mini(2, max_s)
	var expect_q := BoatTraderDomain.order_quote(cfg, int(seed_row.buy), ord_qty)
	check(int(expect_q.unit_price) == int(round(float(seed_row.buy) * 1.1)), "order unit price is 1.1x buy")
	check(str(s.command("trader_order", {"item_id": seed_id, "quantity": max_s + 1}).get("error", "")) == "trader_order_limit", "order over stock rejected")
	var money_before := int(s.view().money)
	var ord_res: Dictionary = s.command("trader_order", {"item_id": seed_id, "quantity": ord_qty})
	check(ord_res.get("ok", false), "order placement succeeds")
	check(int(s.view().money) == money_before - int(expect_q.deposit), "deposit deducted exactly on order")
	check(str(s.command("trader_order", {"item_id": seed_id, "quantity": 1}).get("error", "")) == "trader_order_exists", "second concurrent order rejected")
	check(str(s.command("trader_collect", {}).get("error", "")) == "trader_order_not_ready", "same-day collect rejected cleanly")

	check(s.save_game(save_path).ok, "save with active boat order")
	var rel = Session.new()
	rel.configure_map("clear_farm")
	check(rel.load_game(save_path).ok, "reload with boat state succeeds")
	var rel_st: Dictionary = rel.boat_trader_status()
	check(str(rel_st.route) == str(st.route) and int(rel_st.order.deposit) == int(expect_q.deposit), "reloaded route and order match identically")

	var old_doc = JSON.parse_string(s.ledger.to_json())
	old_doc.state.domains[s.NS].erase("trader")
	var old_ledger = s._ledger()
	check(old_ledger.load_json(JSON.stringify(old_doc)).get("ok", false), "build legacy ledger without trader")
	var legacy_path := temp_root + "/bt_legacy.json"
	check(s._write_save(old_ledger, legacy_path).get("ok", false), "write legacy save missing trader")
	var old_sess = Session.new()
	old_sess.configure_map("clear_farm")
	check(old_sess.load_game(legacy_path).ok, "legacy save missing trader key loads cleanly")

	var d_next := _next_arrival(s, d16 + 1)
	check(d_next > d16 and int(s.boat_trader_status().order.visits) == 1, "next arrival marks order visits=1 ready")
	_goto_harbor(s)
	_set_minute(s, 540)

	var full_doc = JSON.parse_string(s.ledger.to_json())
	var full_slots: Array = []
	for i in range(48):
		full_slots.append({"id": "stone", "quality": 0, "quantity": 99})
	full_doc.state.slots = full_slots
	var full_ledger = s._ledger()
	check(full_ledger.load_json(JSON.stringify(full_doc)).ok, "build full bag fixture")
	var saved_ledger = s.ledger
	s.ledger = full_ledger
	var pre_full_money := int(s.view().money)
	var col_full: Dictionary = s.command("trader_collect", {})
	check(not col_full.get("ok", false) and str(col_full.get("error", "")) == "inventory_full", "full bag rejects trader_collect cleanly")
	check(int(s.view().money) == pre_full_money and not s.boat_trader_status().order.is_empty(), "full bag leaves money and active order intact")
	s.ledger = saved_ledger

	var qty_before := int(s._quantity(seed_id))
	var pre_col_money := int(s.view().money)
	var col_ok: Dictionary = s.command("trader_collect", {})
	check(col_ok.get("ok", false), "trader_collect succeeds with bag room")
	check(int(s.view().money) == pre_col_money - int(expect_q.balance), "collect deducts 70% balance")
	check(int(s._quantity(seed_id)) == qty_before + ord_qty and s.boat_trader_status().order.is_empty(), "collected items enter bag and clear order")

	var st2: Dictionary = s.boat_trader_status()
	var item2 := ""
	for o in st2.offers:
		if bool(o.orderable):
			item2 = str(o.item)
			break
	var o2_res: Dictionary = s.command("trader_order", {"item_id": item2, "quantity": 1})
	check(o2_res.get("ok", false), "place cancellable order: " + str(o2_res))
	var dep2 := int(o2_res.get("result", {}).get("deposit", 0))
	var m_before_cancel := int(s.view().money)
	var cancel_res: Dictionary = s.command("trader_cancel", {})
	check(cancel_res.get("ok", false) and int(cancel_res.get("result", {}).get("refund", -1)) == maxi(1, dep2 / 2), "cancel returns half deposit")
	check(int(s.view().money) == m_before_cancel + maxi(1, dep2 / 2) and s.boat_trader_status().order.is_empty(), "money refunded and order erased")

	var o3_res: Dictionary = s.command("trader_order", {"item_id": item2, "quantity": 1})
	check(o3_res.get("ok", false), "place 3-visit expiry order: " + str(o3_res))
	var dep3 := int(o3_res.get("result", {}).get("deposit", 0))
	var v1 := _next_arrival(s, d_next + 1)
	var v2 := _next_arrival(s, v1 + 1)
	var v3 := _next_arrival(s, v2 + 1)
	check(int(s.boat_trader_status().get("order", {}).get("visits", -1)) == 3, "held order stays valid through 3rd arrival visit (day %d)" % v3)
	var pre_exp_money := int(s.view().money)
	var v4 := _next_arrival(s, v3 + 1)
	check(v4 > v3 and s.boat_trader_status().order.is_empty(), "order expires after 3rd visit leaves without pickup")
	var exp_notice: Dictionary = s.boat_trader_status().get("expired", {})
	check(not exp_notice.is_empty() and int(exp_notice.get("refund", -1)) == maxi(1, dep3 / 2), "expired stores half-deposit refund notice")
	check(int(s.view().money) == pre_exp_money + int(exp_notice.get("refund", 0)), "expired half deposit refunded cleanly on rollover")
	_goto_harbor(s)
	_set_minute(s, 540)
	check(s.command("trader_ack", {}).get("ok", false) and s.boat_trader_status().get("expired", {}).is_empty(), "trader_ack clears face-to-face notice")


func _sea_site_id() -> Array:
	var sites := FarmFishing.sites(3)
	for sid in sites:
		if str(sites[sid].get("source_location", "")) == "sea":
			return [str(sid), "shiomi_harbor"]
	return ["sea", "shiomi_harbor"]


func test_goods_mechanics() -> void:
	var s = new_session()
	var carbon := Names.id("碳素竿")
	var herring_bait := "herring_roe_bait"
	var coco_bait := "coconut_fiber_bait"
	var compass := "compass_pendant"
	var cowrie := "cowrie_charm"
	_give(s, {carbon: 1, herring_bait: 5, coco_bait: 5, compass: 1, cowrie: 1}, 5000)

	check(s.command("rod_equip", {"rod": carbon, "slot": "bait", "item_id": herring_bait}).get("ok", false), "equip herring_roe_bait")
	check(s.command("rod_equip", {"rod": carbon, "slot": "charm", "item_id": compass}).get("ok", false), "equip compass_pendant")
	var sea_pair := _sea_site_id()
	var sea_site := str(sea_pair[0])
	var sea_area := str(sea_pair[1])
	var first_species := str(FarmFishing.ecology().get("species", {}).keys()[0])
	var gear_sea := {"rod": carbon, "bait": herring_bait, "charm": compass}
	var host_base := {"runtime_map_id": "functional_farm", "site_id": sea_site, "area": sea_area, "day": 16, "season": "spring", "weather": "sun", "minute": 600, "player_position": [0, 0], "verified_gates": {"bridge_repaired": false}}
	var ctx_sea: Dictionary = FarmFishing.prepare_context(host_base,
		"bt_fish", 12, true, 0.0, 6, 3, 5, false, true, false, false, true,
		FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], gear_sea, FarmFishing.FISH_POOL_VERSION, FarmFishing.BITE_VERSION, [first_species])
	check(ctx_sea.get("ok", false), "prepare_context succeeds with herring_roe_bait and compass_pendant: " + str(ctx_sea.get("errors", [])))
	if ctx_sea.get("ok", false):
		check(is_equal_approx(float(ctx_sea.context.get("bait", {}).get("wait_multiplier", 1.0)), FarmFishing.BITE_BAIT_DEFAULT), "herring_roe_bait uses standard wait multiplier")
		check(ctx_sea.context.get("caught_fish", []) == [first_species], "compass_pendant persists caught_fish in context")
	var host_rain := host_base.duplicate(true)
	host_rain["weather"] = "rain"
	var ctx_wet: Dictionary = FarmFishing.prepare_context(host_rain,
		"bt_fish", 13, true, 0.0, 6, 3, 5, false, true, false, false, true,
		FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {"rod": carbon, "bait": coco_bait}, FarmFishing.FISH_POOL_VERSION, FarmFishing.BITE_VERSION, [])
	var ctx_dry: Dictionary = FarmFishing.prepare_context(host_base,
		"bt_fish", 14, true, 0.0, 6, 3, 5, false, true, false, false, true,
		FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {"rod": carbon, "bait": coco_bait}, FarmFishing.FISH_POOL_VERSION, FarmFishing.BITE_VERSION, [])
	check(ctx_wet.get("ok", false) and is_equal_approx(float(ctx_wet.context.bait.wait_multiplier), 0.35), "coconut_fiber_bait speeds rain wait to 0.35: " + str(ctx_wet.get("errors", [])))
	check(ctx_dry.get("ok", false) and is_equal_approx(float(ctx_dry.context.bait.wait_multiplier), 0.6), "coconut_fiber_bait uses 0.6 in sun: " + str(ctx_dry.get("errors", [])))

	var items_cowrie := FarmFishing.catch_items({"encounter": {"species_id": first_species}, "size_cm": 35.0, "start_seq": 15, "gear": {"charm": cowrie}, "treasure_pool": FarmFishing.TREASURE_POOL_VERSION}, {"treasure": true, "perfect": false}, "bt_cowrie")
	var items_plain := FarmFishing.catch_items({"encounter": {"species_id": first_species}, "size_cm": 35.0, "start_seq": 15, "gear": {}, "treasure_pool": FarmFishing.TREASURE_POOL_VERSION}, {"treasure": true, "perfect": false}, "bt_cowrie")
	check(items_cowrie.size() == items_plain.size() + 1, "cowrie_charm grants extra treasure item alongside chest")

	# 2. 新作物：黑麦过冬且可用镰刀收割；百香果属于攀援作物；新虫粮可喂虫
	_advance_to_day(s, 85)
	check(str(s.view().season) == "winter", "day 85 is winter")
	var tile := _plant_tile()
	var plot_id := Map.plot_id(tile)
	_give(s, {"rye_seed": 2, "passionfruit_seed": 1, "pine_resin_candy": 1}, 0)
	goto(s, "farm", Map.tile_center(tile))
	check(s.command("till", {"plot_id": plot_id}).get("ok", false), "till winter rye plot")
	check(s.command("sow", {"plot_id": plot_id, "crop_id": "rye"}).get("ok", false), "sow winter rye_seed")
	for _d in range(18):
		goto(s, "farm", Map.tile_center(tile))
		check(s.command("water", {"plot_id": plot_id}).get("ok", false), "water winter rye day %d" % int(s.view().day))
		home(s)
		check(s.command("sleep", {}).get("ok", false), "sleep winter rye day %d" % int(s.view().day))
	var ready_plot := plot(s, plot_id)
	check(str(ready_plot.get("crop", "")) == "rye" and str(ready_plot.get("stage", "")) == "harvest", "rye survives winter snow and matures: " + str(ready_plot))
	goto(s, "farm", Map.tile_center(tile))
	var harv: Dictionary = s.command("harvest", {"plot_id": plot_id})
	check(harv.get("ok", false) and int(s._quantity("rye")) >= 1, "rye harvests cleanly with sickle: " + str(harv))
	check("百香果" in Config.CLIMBING_CROPS and Config.decor_kind("nautical_crate") == "surface" and Config.decor_kind("coconut_lamp") == "top" and Config.decor_kind("helm_wall_decor") == "wall", "passionfruit climbing & boat furniture layers configured")
	var foods := Config.insect_foods()
	check(foods.has("pine_resin_candy") and foods.has("pear_honey") and foods.has("coconut_syrup") and foods.has("roasted_banana"), "all 4 boat insect foods registered in Config.insect_foods")

	# 3. 家具摆放（矮桌当桌面+桌面摆设放桌上+墙面+吊挂）
	home(s)
	check(s.enter_home().ok, "enter home for boat furniture placement")
	_give(s, {"nautical_crate": 1, "coconut_lamp": 1, "helm_wall_decor": 1, "glass_buoy_chandelier": 1}, 0)
	check(s.command("decor_place", {"item_id": "nautical_crate", "x": 6, "y": 6}).get("ok", false), "place nautical_crate floor low table")
	check(s.command("decor_place", {"item_id": "coconut_lamp", "x": 6, "y": 6}).get("ok", false), "place coconut_lamp onto nautical_crate surface")
	check(s.command("decor_place", {"item_id": "helm_wall_decor", "x": 11, "y": 2}).get("ok", false), "place helm_wall_decor on back wall")
	check(s.command("decor_place", {"item_id": "glass_buoy_chandelier", "x": 12, "y": 2}).get("ok", false), "place glass_buoy_chandelier hanging")


func run_ui_integration() -> void:
	var dir := "user://bt_ui_test_%s/" % Crypto.new().generate_random_bytes(6).hex_encode()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.session.fixture_seed = "bt_ui_spec"
	farm.save_root = dir
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	check(farm.start_new_game().ok, "UI farm started")
	var target := _next_arrival(farm.session, 16)
	check(target >= 16, "UI session reached ship arrival day %d" % target)
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	var clock = JSON.parse_string(doc.state.domains[farm.session.NS].clock)
	clock.state.minute = 540
	doc.state.domains[farm.session.NS].clock = JSON.stringify(clock)
	doc.state.money = 20000
	var patched = farm.session._ledger()
	check(patched.load_json(JSON.stringify(doc)).ok, "patch UI session to 9:00 and 20000G")
	farm.session.ledger = patched
	var pos_arr: Array = BoatTraderConfig.harbor_layout().get("site_pos", [696, 800])
	farm.session._area = "shiomi_harbor"
	farm.session.set_player_position(Vector2(float(pos_arr[0]), float(pos_arr[1])))
	farm._sync_view(true)
	farm._apply_area()
	farm.player.position = farm.session.player_position

	var harbor_root: Node = farm.area_roots["shiomi_harbor"]
	var ship := harbor_root.get_node_or_null("BoatTrader_Ship")
	var flag := ship.get_node_or_null("BoatTrader_Flag") if ship != null else null
	var stall := harbor_root.get_node_or_null("BoatTrader_Stall")
	var npc := harbor_root.get_node_or_null("BoatTrader_NPC")
	check(ship != null and ship.visible and flag != null and stall != null and stall.visible and npc != null and npc.visible, "harbor boat, flag, stall, and Kusumi visible when docked")
	check(farm._nearby_site() == "boat_trader", "nearby_site detects boat_trader when docked")
	check(farm._walkable(Vector2(678, 782)) and not farm._walkable(Vector2(696, 782)), "pier side lane walkable while stall counter blocks center")

	farm.show_shop("boat_trader")
	check(is_instance_valid(farm.modal) and farm.modal_kind == "shop" and bool(farm.modal.get_meta("boat_trader_view", false)), "show_shop(boat_trader) opens BoatTraderView")
	var tab_order: Button = farm.modal.find_child("boat_tab_order", true, false)
	var buy_btn: Button = farm.modal.find_child("boat_buy_btn", true, false)
	check(tab_order != null and buy_btn != null and not buy_btn.disabled, "shop tab displays offers and active Buy button")
	buy_btn.pressed.emit()
	tab_order = farm.modal.find_child("boat_tab_order", true, false)
	tab_order.pressed.emit()
	var order_btn: Button = farm.modal.find_child("boat_order_btn", true, false)
	check(order_btn != null and not order_btn.disabled, "order tab allows placing order on active voyage")
	order_btn.pressed.emit()
	check(not farm.session.boat_trader_status().order.is_empty(), "pressing order button creates active order")

	var season_start := ((int(farm.state.day) - 1) / 28) * 28 + 1
	var marks := Notebook.day_marks(farm, season_start)
	var bcal: Dictionary = farm.session.boat_trader_calendar(season_start)
	check(not bcal.is_empty() and marks.has(target), "calendar day_marks and boat_trader_calendar mark voyage days")
	var has_pkg := false
	for d in bcal:
		if bool(bcal[d].get("package", false)):
			has_pkg = true
			break
	check(has_pkg, "calendar marks pending order parcel on next arrival")

	farm._close_modal()
	var doc2 = JSON.parse_string(farm.session.ledger.to_json())
	var clock2 = JSON.parse_string(doc2.state.domains[farm.session.NS].clock)
	clock2.state.minute = 990
	doc2.state.domains[farm.session.NS].clock = JSON.stringify(clock2)
	var p2 = farm.session._ledger()
	p2.load_json(JSON.stringify(doc2))
	farm.session.ledger = p2
	farm._sync_view(true)
	check(not ship.visible and not stall.visible and not npc.visible and farm._nearby_site() == "", "harbor sprites hide and site disables at 16:30 departure")

	farm.queue_free()
	await process_frame


func _run_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	BoatTraderView.reset_session()
	test_schedule_and_hours()
	test_routes_stock_and_orders()
	test_goods_mechanics()
	await run_ui_integration()
	print("Boat trader: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _initialize() -> void:
	create_timer(600.0).timeout.connect(func(): push_error("Boat trader test timed out"); quit(1))
	call_deferred("_run_all")
