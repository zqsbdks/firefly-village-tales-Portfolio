extends RefCounted
## Pure boat trader domain rules (docs/gameplay/船商.md). No IO, scenes, or state side effects.


static func weekday_of(day: int) -> int:
	return posmod(maxi(1, day) - 1, 7)


static func is_scheduled_day(cfg: Dictionary, day: int, weather: String, festival_id: String = "") -> bool:
	var sched: Dictionary = cfg.get("schedule", {})
	if day < int(sched.get("start_day", 16)):
		return false
	var weekdays: Array = sched.get("weekdays", [])
	if not weekday_of(day) in weekdays:
		return false
	if str(weather) in sched.get("skip_weathers", []):
		return false
	if bool(sched.get("skip_festivals", true)) and festival_id != "":
		return false
	return true


static func is_docked(cfg: Dictionary, day: int, minute: int, weather: String, festival_id: String = "") -> bool:
	if not is_scheduled_day(cfg, day, weather, festival_id):
		return false
	var sched: Dictionary = cfg.get("schedule", {})
	return minute >= int(sched.get("dock_start_minute", 510)) and minute < int(sched.get("dock_end_minute", 990))


static func is_shop_open(cfg: Dictionary, day: int, minute: int, weather: String, festival_id: String = "") -> bool:
	if not is_scheduled_day(cfg, day, weather, festival_id):
		return false
	var sched: Dictionary = cfg.get("schedule", {})
	return minute >= int(sched.get("stall_open_minute", 540)) and minute < int(sched.get("stall_close_minute", 960))


static func _hash_roll(save_id: String, day: int, tag: String) -> float:
	var h := ("%s|boat_trader|%d|%s" % [save_id, day, tag]).sha256_text().substr(0, 8).hex_to_int()
	return float(h) / 4294967296.0


static func _pick_subset(pool: Array, count: int, save_id: String, day: int, tag: String) -> Array:
	var indexed := []
	for i in pool.size():
		var h := ("%s|boat_pick|%d|%s|%d" % [save_id, day, tag, i]).sha256_text()
		indexed.append([h, pool[i]])
	indexed.sort_custom(func(a, b): return str(a[0]) < str(b[0]))
	var out := []
	for i in mini(count, indexed.size()):
		out.append(indexed[i][1])
	return out


static func route_for(cfg: Dictionary, save_id: String, day: int) -> String:
	var order: Array = cfg.get("route_order", ["north", "south"])
	if order.is_empty():
		return ""
	var h := ("%s|boat_route|%d" % [save_id, day]).sha256_text().substr(0, 8).hex_to_int()
	return str(order[posmod(h, order.size())])


static func manifest_for(cfg: Dictionary, save_id: String, day: int) -> Array:
	var rt := route_for(cfg, save_id, day)
	var routes: Dictionary = cfg.get("routes", {})
	if not routes.has(rt):
		return []
	var pool: Dictionary = routes[rt]
	var out := []
	var seed_range: Array = pool.get("seed_count_range", [1, 2])
	var seed_min := int(seed_range[0])
	var seed_max := int(seed_range[1]) if seed_range.size() > 1 else seed_min
	var seed_count := seed_min if seed_min >= seed_max or _hash_roll(save_id, day, "seed_count") < 0.5 else seed_max
	for row in _pick_subset(pool.get("seeds", []), seed_count, save_id, day, "seeds"):
		out.append(_offer(out.size(), row, "seed", true))
	for row in _pick_subset(pool.get("furniture", []), int(pool.get("furniture_count", 2)), save_id, day, "furniture"):
		out.append(_offer(out.size(), row, "furniture", true))
	for row in _pick_subset(pool.get("baits", []), int(pool.get("bait_count", 1)), save_id, day, "baits"):
		out.append(_offer(out.size(), row, "bait", true))
	var charms: Array = pool.get("charms", [])
	if not charms.is_empty() and _hash_roll(save_id, day, "charm") < float(cfg.get("charm_slot_chance", 0.3)):
		for row in _pick_subset(charms, 1, save_id, day, "charms"):
			out.append(_offer(out.size(), row, "charm", false))
	for row in _pick_subset(pool.get("insect_foods", []), int(pool.get("food_count", 1)), save_id, day, "foods"):
		out.append(_offer(out.size(), row, "insect_food", true))
	var egg: Dictionary = cfg.get("special_egg", {})
	if not egg.is_empty() and _hash_roll(save_id, day, "special_egg") < float(egg.get("chance", 0.15)):
		out.append(_offer(out.size(), egg, "egg", bool(egg.get("orderable", false))))
	return out


static func _offer(slot: int, row: Dictionary, category: String, orderable: bool) -> Dictionary:
	return {
		"slot": slot,
		"item": str(row.get("item", "")),
		"buy": int(row.get("buy", 0)),
		"max_stock": int(row.get("stock", 1)),
		"orderable": bool(row.get("orderable", orderable)),
		"category": category,
	}


static func order_quote(cfg: Dictionary, buy_price: int, qty: int) -> Dictionary:
	var rules: Dictionary = cfg.get("order_rules", {})
	var rn := maxi(1, int(rules.get("rate_num", 11)))
	var rd := maxi(1, int(rules.get("rate_den", 10)))
	var dn := maxi(1, int(rules.get("deposit_num", 3)))
	var dd := maxi(1, int(rules.get("deposit_den", 10)))
	var rfn := maxi(1, int(rules.get("refund_num", 1)))
	var rfd := maxi(1, int(rules.get("refund_den", 2)))
	var unit_price := (buy_price * rn + rd / 2) / rd
	var total := unit_price * qty
	var deposit := maxi(1, (total * dn + dd / 2) / dd)
	var balance := maxi(0, total - deposit)
	var refund := maxi(1, (deposit * rfn) / rfd)
	return {"unit_price": unit_price, "total": total, "deposit": deposit, "balance": balance, "refund": refund}


static func effective_bought(state: Variant, day: int) -> Dictionary:
	if not state is Dictionary or int(state.get("visit_day", 0)) != day:
		return {}
	return state.get("bought", {}).duplicate(true) if state.get("bought") is Dictionary else {}


static func normalized_state(state: Variant) -> Dictionary:
	if not state is Dictionary:
		return {}
	var out := {}
	var vday := int(state.get("visit_day", 0))
	var bought = state.get("bought", {})
	if vday > 0 and bought is Dictionary and not bought.is_empty():
		out["visit_day"] = vday
		out["bought"] = bought.duplicate(true)
	var order = state.get("order", {})
	if order is Dictionary and not order.is_empty():
		out["order"] = order.duplicate(true)
	var expired = state.get("expired", {})
	if expired is Dictionary and not expired.is_empty():
		out["expired"] = expired.duplicate(true)
	return out


static func _valid_int(v: Variant, lo: int, hi: int = 1000000000) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floor(float(v)) and int(v) >= lo and int(v) <= hi


static func _all_pool_items(cfg: Dictionary) -> Dictionary:
	var out := {}
	for rt in cfg.get("routes", {}).values():
		for sec in ["seeds", "furniture", "baits", "charms", "insect_foods"]:
			for row in rt.get(sec, []):
				out[str(row.item)] = row
	var egg: Dictionary = cfg.get("special_egg", {})
	if egg.has("item"):
		out[str(egg.item)] = egg
	return out


static func valid_state(cfg: Dictionary, value: Variant, today: int) -> bool:
	if not value is Dictionary or value.is_empty():
		return false
	for k in value.keys():
		if not str(k) in ["visit_day", "bought", "order", "expired"]:
			return false
	var pool := _all_pool_items(cfg)
	var has_content := false
	if value.has("visit_day") or value.has("bought"):
		if not value.has("visit_day") or not value.has("bought"):
			return false
		if not _valid_int(value.visit_day, int(cfg.get("schedule", {}).get("start_day", 16)), today):
			return false
		var b = value.bought
		if not b is Dictionary or b.is_empty():
			return false
		for id in b:
			if not id is String or not pool.has(id) or not _valid_int(b[id], 1, int(pool[id].get("stock", 1))):
				return false
		has_content = true
	if value.has("order"):
		var o = value.order
		if not o is Dictionary or o.is_empty():
			return false
		var hold := int(cfg.get("order_rules", {}).get("hold_visits", 3))
		for rk in ["item", "qty", "unit_price", "total", "deposit", "balance", "ordered_day", "arrived_day", "visits"]:
			if not o.has(rk):
				return false
		if o.size() != 9 or not o.item is String or not pool.has(o.item):
			return false
		var cap := int(pool[o.item].get("stock", 1))
		if not _valid_int(o.qty, 1, cap):
			return false
		var q := order_quote(cfg, int(pool[o.item].buy), int(o.qty))
		if not _valid_int(o.unit_price, q.unit_price, q.unit_price) or not _valid_int(o.total, q.total, q.total) or not _valid_int(o.deposit, q.deposit, q.deposit) or not _valid_int(o.balance, q.balance, q.balance):
			return false
		if not _valid_int(o.ordered_day, int(cfg.get("schedule", {}).get("start_day", 16)), today):
			return false
		if not _valid_int(o.visits, 0, hold):
			return false
		if int(o.visits) == 0 and int(o.arrived_day) != 0:
			return false
		if int(o.visits) > 0 and not _valid_int(o.arrived_day, int(o.ordered_day) + 1, today):
			return false
		has_content = true
	if value.has("expired"):
		var ex = value.expired
		if not ex is Dictionary or ex.size() != 3 or not ex.get("item") is String or not pool.has(ex.item):
			return false
		if not _valid_int(ex.get("qty"), 1, int(pool[ex.item].get("stock", 1))):
			return false
		var q2 := order_quote(cfg, int(pool[ex.item].buy), int(ex.qty))
		if not _valid_int(ex.get("refund"), q2.refund, q2.refund):
			return false
		has_content = true
	return has_content


static func _find_offer(offers: Array, item_id: String) -> Dictionary:
	for row in offers:
		if str(row.item) == item_id:
			return row
	return {}


static func plan_buy(cfg: Dictionary, state: Variant, save_id: String, day: int, item_id: String, qty: int) -> Dictionary:
	if qty < 1:
		return {"ok": false, "error": "invalid_quantity"}
	var offer := _find_offer(manifest_for(cfg, save_id, day), item_id)
	if offer.is_empty():
		return {"ok": false, "error": "trader_offer_unavailable"}
	var bought := effective_bought(state, day)
	var already := int(bought.get(item_id, 0))
	if already + qty > int(offer.max_stock):
		return {"ok": false, "error": "trader_out_of_stock"}
	bought[item_id] = already + qty
	var next := normalized_state(state)
	next["visit_day"] = day
	next["bought"] = bought
	next.erase("expired")
	return {"ok": true, "cost_money": int(offer.buy) * qty, "item": item_id, "qty": qty, "next_state": normalized_state(next)}


static func plan_order(cfg: Dictionary, state: Variant, save_id: String, day: int, item_id: String, qty: int) -> Dictionary:
	if qty < 1:
		return {"ok": false, "error": "invalid_quantity"}
	var cur := normalized_state(state)
	if cur.has("order"):
		return {"ok": false, "error": "trader_order_exists"}
	var offer := _find_offer(manifest_for(cfg, save_id, day), item_id)
	if offer.is_empty():
		return {"ok": false, "error": "trader_offer_unavailable"}
	if not bool(offer.orderable):
		return {"ok": false, "error": "trader_order_unavailable"}
	if qty > int(offer.max_stock):
		return {"ok": false, "error": "trader_order_limit"}
	var q := order_quote(cfg, int(offer.buy), qty)
	var order := {
		"item": item_id,
		"qty": qty,
		"unit_price": int(q.unit_price),
		"total": int(q.total),
		"deposit": int(q.deposit),
		"balance": int(q.balance),
		"ordered_day": day,
		"arrived_day": 0,
		"visits": 0,
	}
	cur["order"] = order
	cur.erase("expired")
	return {"ok": true, "cost_money": int(q.deposit), "order": order.duplicate(true), "next_state": normalized_state(cur)}


static func plan_collect(state: Variant) -> Dictionary:
	var cur := normalized_state(state)
	if not cur.has("order"):
		return {"ok": false, "error": "trader_no_order"}
	var order: Dictionary = cur.order
	if int(order.visits) < 1:
		return {"ok": false, "error": "trader_order_not_ready"}
	var item_id := str(order.item)
	var qty := int(order.qty)
	var balance := int(order.balance)
	cur.erase("order")
	cur.erase("expired")
	return {"ok": true, "cost_money": balance, "item": item_id, "qty": qty, "next_state": normalized_state(cur)}


static func plan_cancel(cfg: Dictionary, state: Variant) -> Dictionary:
	var cur := normalized_state(state)
	if not cur.has("order"):
		return {"ok": false, "error": "trader_no_order"}
	var order: Dictionary = cur.order
	var rules: Dictionary = cfg.get("order_rules", {})
	var rfn := maxi(1, int(rules.get("refund_num", 1)))
	var rfd := maxi(1, int(rules.get("refund_den", 2)))
	var refund := maxi(1, (int(order.deposit) * rfn) / rfd)
	var item_id := str(order.item)
	var qty := int(order.qty)
	cur.erase("order")
	cur.erase("expired")
	return {"ok": true, "refund_money": refund, "item": item_id, "qty": qty, "next_state": normalized_state(cur)}


static func plan_ack(state: Variant) -> Dictionary:
	var cur := normalized_state(state)
	var notice: Dictionary = cur.get("expired", {}).duplicate(true)
	cur.erase("expired")
	return {"ok": true, "expired": notice, "next_state": normalized_state(cur)}


static func on_day_advance(cfg: Dictionary, state: Variant, ended_day: int, ended_weather: String, ended_festival: String, next_day: int, next_weather: String, next_festival: String) -> Dictionary:
	var cur := normalized_state(state)
	cur.erase("visit_day")
	cur.erase("bought")
	var refund_money := 0
	var expired_order := {}
	if cur.has("order"):
		var order: Dictionary = cur.order
		var hold := int(cfg.get("order_rules", {}).get("hold_visits", 3))
		var rules: Dictionary = cfg.get("order_rules", {})
		var rfn := maxi(1, int(rules.get("refund_num", 1)))
		var rfd := maxi(1, int(rules.get("refund_den", 2)))
		if is_scheduled_day(cfg, ended_day, ended_weather, ended_festival) and int(order.ordered_day) < ended_day and int(order.visits) >= hold:
			refund_money = maxi(1, (int(order.deposit) * rfn) / rfd)
			expired_order = {"item": str(order.item), "qty": int(order.qty), "refund": refund_money}
			cur.erase("order")
			cur["expired"] = expired_order.duplicate(true)
		elif is_scheduled_day(cfg, next_day, next_weather, next_festival) and int(order.ordered_day) < next_day:
			order["visits"] = int(order.visits) + 1
			if int(order.arrived_day) == 0:
				order["arrived_day"] = next_day
			cur["order"] = order
	return {"state": normalized_state(cur), "refund_money": refund_money, "expired": expired_order}
