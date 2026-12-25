extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 买卖、出货、牧场命令卡顿回归（2026-11-15 买卖卡顿修复，用户最早报“突然卡一下”）。
## 改前点一下按钮那一帧（无头、真实农场界面，含重开窗口）：牧场商店买 1 件约 200 毫秒、买动物 155、杂货店买 190、卖 152、出货 185、
## 放牧开关 28、放干草 30。大头：①命令里各域已被这条命令拿走，查钓鱼等级（_shop_unlocks）时又把全部域整份重建一遍（约 40 毫秒）；
## ②买东西预演背包时另起物品引擎、把 1600 多件物品定义整份编码读回（约 36 毫秒）；③重开窗口逐件报价，每件复制账本、整份校验编码
## 全部存档（成功的每件约 11 毫秒）、前后各算一遍域指纹；④同一帧里还整份重建界面数据、重开窗口。
## 这里查：命令和报价不再整份重建各域、报价结果和原办法一样且不改域、背包预演和原办法一样、界面分帧流程对、耗时有上限（留了余量）。
const Config = preload("res://runtime/game_config.gd")
const Economy = preload("res://runtime/game_economy.gd")
const Ledger = preload("res://core/inventory_ledger.gd")
const Clock = preload("res://core/world_clock.gd")
const Layout = preload("res://core/inventory_layout.gd")

## 数“整份重建各域”（_domains）的次数。
class CountingSession extends "res://tests/support/deterministic_session.gd":
	var builds := 0
	func _domains(s: Dictionary = {}, identity: String = "") -> Dictionary:
		builds += 1
		return super._domains(s, identity)

func counting_session(name: String):
	var s = CountingSession.new()
	s.fixture_seed = name
	s.quiet = true
	return new_session(s)

## 夹具：钱、要卖的东西、修好的牧棚，时间推到 9:20（牧场、杂货店都开着、店主在柜台）。
func trade_fixture(s) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.money = 900000
	doc.state.domains[s.NS].erase("barn_repair")
	var ids := []
	for pair in [["turnip", 60], ["potato", 40], ["hay", 60], ["wood", 50], ["stone", 50]]:
		doc.state.slots.append({"id": pair[0], "quantity": pair[1], "quality": 0})
		ids.append(pair[0])
	var known = s._acquisition().observe(doc.state.domains[s.NS].acquisition_history, ids, [])
	doc.state.domains[s.NS].acquisition_history = known.candidate
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "trade fixture loads")
	s.ledger = candidate
	while int(s.view().minute) < 560: s.advance_time(10.0, false)

func offer_of(s, shop: String, item: String) -> String:
	for m in s.view().merchants:
		if str(m.id) != shop: continue
		for o in m.offers:
			if str(o.item_id) == item: return str(o.offer_id)
	return ""

func pen_spot() -> Vector2:
	return Vector2(Map.pen_rect().get_center().x, Map.pen_rect().end.y + 6)

func same(a, b) -> bool:
	return Ledger._encode(a) == Ledger._encode(b)

## ①买、卖、出货、买动物、放牧、放干草这几条命令都直接用这一版账本已经建好的域，不再整份重建（改前前四条各重建一次，约 40 毫秒）。
func test_trade_commands_do_not_rebuild_domains() -> void:
	var s = counting_session("trade_cost_commands")
	trade_fixture(s)
	var hay := offer_of(s, "suhe_ranch", "hay")
	var seeds := offer_of(s, "mira_grocery", "turnip_seed")
	check(hay != "" and seeds != "", "the ranch sells hay and the grocery sells turnip seeds")
	var steps := [
		["suhe_ranch", "buy", {"offer_id": hay, "quantity": 1}],
		["suhe_ranch", "animal_buy", {"species": "chicken"}],
		["mira_grocery", "buy", {"offer_id": seeds, "quantity": 1}],
		["mira_grocery", "sell", {"shop_id": "mira_grocery", "item_id": "turnip", "quality": 0, "quantity": 1}],
		["shipping_bin", "ship", {"item_id": "potato", "quality": 0, "quantity": 1}],
		["pen", "animal_grazing", {"enabled": true}],
		["pen", "animal_feed", {"quantity": 1}],
	]
	for step in steps:
		if step[0] == "pen": goto(s, "farm", pen_spot())
		else: at_site(s, step[0])
		s.view()  # 界面平时先取过视图，这一版账本的域已经建好
		s.builds = 0
		var r: Dictionary = s.command(step[1], step[2])
		check(r.get("ok", false), "%s succeeds: %s" % [step[1], str(r).substr(0, 160)])
		check(s.builds == 0, "%s does not rebuild every domain (rebuilt %d times)" % [step[1], s.builds])

## 原办法（2026-11-15 之前的 quote_trade）：整份复制存档、复制账本整份试提交，作对照。
func slow_quote(s, action: String, args: Dictionary) -> Dictionary:
	var normalized := {}
	for key in args: normalized[str(key)] = args[key]
	var snap: Dictionary = s._snapshot()
	if snap.active_fish != "" or snap.active_battle != "": return s._fail("session_active")
	var d: Dictionary = s._domains_for_tick()
	if not d.ok: return d
	if s._elapsed > 0:
		var effective = Clock.new(); var r = effective.load_json(d.clock.to_json())
		if not r.ok: return r
		r = effective.advance_real(minf(s._elapsed, 86400.0))
		if not r.ok: return r
		if not effective.snapshot().pending.is_empty(): return s._fail("day_end_pending")
	if not d.clock.snapshot().pending.is_empty(): return s._fail("day_end_pending")
	var sequence := int(s.ledger.resource_snapshot().committed_seq) + 1
	var planned: Dictionary = s._plan_trade(d, snap, "quote:%d" % sequence, action, normalized)
	if not planned.ok: return planned
	planned.cost = s._family_costs(planned.cost, s.ledger.resource_snapshot().slots)
	var candidate = s.ledger.duplicated()
	var checked: Dictionary = candidate.commit_sequence(candidate.resource_snapshot().revision, sequence, planned.cost, planned.reward, {})
	if checked.ok and candidate.resource_snapshot().money > Economy.Rules.LIMIT - int(planned.commerce.pending): checked = s._fail("wallet_pending_overflow")
	var quote: Dictionary = planned.quote.duplicate(true)
	quote.merge({"ok": true, "action": action, "cost": planned.cost.duplicate(true), "reward": planned.reward.duplicate(true), "can_commit": checked.ok, "commit_error": checked.get("error", "")}, true)
	return quote

## 每次轻量记账都把新办法（没改的项沿用账本里的）和原办法（整份规整）比一遍：逐值（含 int 和 float 之分）、编码逐字都要一样。
class CheckingSession extends "res://tests/support/deterministic_session.gd":
	var compared := 0
	var reused := 0
	var mismatches := []
	func _light_payload(s: Dictionary) -> Variant:
		var known: bool = int(_canon.get("ledger", -1)) == ledger.get_instance_id()
		var fast = super._light_payload(s)
		var slow = Ledger._json_canonical({NS: s}, 1)
		compared += 1
		if known: reused += 1
		var same_bad := is_same(fast, Ledger._BAD) and is_same(slow, Ledger._BAD)
		if not same_bad and not (fast is Dictionary and slow is Dictionary and fast == slow and Ledger._encode(fast) == Ledger._encode(slow)):
			mismatches.append(str(s.keys().size()))
		return fast

func test_light_payload_equals_full_canonical() -> void:
	var s = CheckingSession.new()
	s.fixture_seed = "trade_cost_payload"
	s.quiet = true
	s = new_session(s)
	trade_fixture(s)
	var hay := offer_of(s, "suhe_ranch", "hay")
	var seeds := offer_of(s, "mira_grocery", "turnip_seed")
	for day in 3:
		for round in 3:
			at_site(s, "suhe_ranch"); run(s, "buy", {"offer_id": hay, "quantity": 1})
			if day == 0 and round == 0: run(s, "animal_buy", {"species": "chicken"})
			# 杂货店有休息日（店主不在就买卖不了），这两条成不成都行
			at_site(s, "mira_grocery"); s.command("buy", {"offer_id": seeds, "quantity": 2})
			s.command("sell", {"shop_id": "mira_grocery", "item_id": "turnip", "quality": 0, "quantity": 1})
			at_site(s, "shipping_bin"); run(s, "ship", {"item_id": "potato", "quality": 0, "quantity": 1})
			goto(s, "farm", pen_spot()); run(s, "animal_grazing", {"enabled": round % 2 == 0}); run(s, "animal_feed", {"quantity": 1})
			s.advance_time(10.0, false)  # 推进时间只换时钟、牧场两项，规整过的记录跟过去
			s._elapsed = 2.5  # 时钟刻度之间
		home(s); run(s, "sleep")  # 睡觉整份转文本读回，下一条命令照旧整份规整
		while int(s.view().minute) < 560: s.advance_time(10.0, false)
	check(s.compared >= 45 and s.reused >= 35, "light payloads were compared (%d) and most reused the ledger (%d)" % [s.compared, s.reused])
	check(s.mismatches.is_empty(), "the reusing payload equals the full canonical payload every time: %d mismatches" % s.mismatches.size())

## ②报价和原办法逐项一样；报价不改域（不再前后各算一遍域指纹）、不整份重建各域。
func test_quotes_match_the_slow_way() -> void:
	var s = counting_session("trade_cost_quotes")
	trade_fixture(s)
	s._elapsed = 3.5  # 时钟刻度之间：报价要先把时钟推到此刻再看有没有挂着的日结
	var cases := []
	for shop in ["mira_grocery", "suhe_ranch", "laozhou_fishing", "azhu_workshop"]:
		for slot in s.view().inventory:
			cases.append([shop, "sell", {"shop_id": shop, "item_id": str(slot.id), "quality": int(slot.quality), "quantity": 1}])
			cases.append([shop, "sell", {"shop_id": shop, "item_id": str(slot.id), "quality": int(slot.quality), "quantity": int(slot.quantity) + 1}])
		var listed := 0
		for m in s.view().merchants:
			if str(m.id) != shop: continue
			for o in m.offers:
				if listed >= 12: break
				listed += 1
				cases.append([shop, "buy", {"offer_id": str(o.offer_id), "quantity": 1}])
				cases.append([shop, "buy", {"offer_id": str(o.offer_id), "quantity": 99999}])
	for slot in s.view().inventory:
		cases.append(["shipping_bin", "ship", {"item_id": str(slot.id), "quality": int(slot.quality), "quantity": int(slot.quantity)}])
	for species in ["chicken", "cow", "sheep", "dragon"]:
		cases.append(["suhe_ranch", "animal_buy", {"species": species}])
	cases.append(["mira_grocery", "buy", {"offer_id": "offer:nowhere:none", "quantity": 1}])
	cases.append(["mira_grocery", "sell", {"shop_id": "mira_grocery", "item_id": "turnip", "quality": 7, "quantity": 1}])
	var seen := {}
	for case in cases:
		at_site(s, case[0])
		var d: Dictionary = s._domains_for_tick()
		var fp: int = s._domains_fingerprint(d)
		s.builds = 0
		var fast: Dictionary = s.quote_trade(case[1], case[2])
		check(s.builds == 0, "%s %s: the quote does not rebuild every domain" % [case[1], str(case[2])])
		check(s._domains_fingerprint(s._domains_for_tick()) == fp, "%s %s: the quote leaves the cached domains alone" % [case[1], str(case[2])])
		var slow: Dictionary = slow_quote(s, case[1], case[2])
		check(same(fast, slow), "%s %s: quote equals the old way\n fast %s\n slow %s" % [case[1], str(case[2]), Ledger._encode(fast).substr(0, 300), Ledger._encode(slow).substr(0, 300)])
		seen["%s:%s:%s" % [case[1], fast.get("ok", false), fast.get("can_commit", fast.get("error", ""))]] = true
	check(seen.has("sell:true:true") and seen.has("buy:true:true") and seen.has("buy:true:false") and seen.has("ship:true:true") and seen.has("animal_buy:true:true"), "the cases met sellable, buyable, unaffordable, shippable and animal quotes: " + str(seen.keys()))
	# 商品编号查店（原来每次深拷贝 570 条报价逐条找）：和“按顺序找第一条”一样。
	var first := {}
	for o in Economy.offers():
		if not first.has(o.reference_id): first[o.reference_id] = str(o.shop)
	var mismatched := first.keys().filter(func(id): return Economy.offer_shop(id) != first[id])
	check(mismatched.is_empty() and Economy.offer_shop("offer:nowhere:none") == "", "offer_shop equals the first-match scan: " + str(mismatched.slice(0, 5)))

## 原办法（2026-11-15 之前的 preview_resources）：另起物品引擎、定义整份编码读回，作对照。
func slow_preview(l, cost: Dictionary, reward: Dictionary, limit: int = 0) -> Dictionary:
	var resources: Dictionary = l.resource_snapshot(); var preview = Ledger.new()
	var configured: Dictionary = preview.configure(l.engine._config.definitions, l.engine._config.options)
	if not configured.ok: return configured
	var state := {"revision": 0, "money": resources.money, "stamina": resources.stamina, "slots": resources.slots, "domains": {}, "receipts": {}}
	var loaded: Dictionary = preview.load_json(Ledger._encode({"version": 1, "definitions": l.engine._config.definitions, "options": l.engine._config.options, "state": state}))
	if not loaded.ok: return loaded
	var planned: Dictionary = preview.preview(0, "acquisition_preview", cost, reward)
	if not planned.ok: return planned
	var after := Layout.visible_count(planned.candidate.slots)
	if limit > 0 and after > limit and after > Layout.visible_count(resources.slots): return {"ok": false, "error": "inventory_full"}
	return {"ok": true, "slots": planned.candidate.slots.duplicate(true)}

## ③买东西前的背包预演和原办法一样（够不够钱、东西够不够、堆叠、背包满）。
func test_preview_resources_matches_the_slow_way() -> void:
	var s = new_session()
	trade_fixture(s)
	var bundles := [
		[{"money": 10}, {"items": [{"id": "hay", "quantity": 1, "quality": 0}]}],
		[{"money": 10}, {"items": [{"id": "hay", "quantity": 5000, "quality": 0}]}],
		[{"money": 99999999}, {"items": [{"id": "hay", "quantity": 1, "quality": 0}]}],
		[{"items": [{"id": "turnip", "quantity": 61, "quality": 0}]}, {"money": 5}],
		[{"items": [{"id": "turnip", "quantity": 3, "quality_policy": "lowest_first"}]}, {"items": [{"id": "potato", "quantity": 2, "quality": 2}]}],
		[{}, {"items": [{"id": "wood", "quantity": 200, "quality": 0}, {"id": "turnip_seed", "quantity": 7, "quality": 0}]}],
		[{}, {"items": [{"id": "no_such_item", "quantity": 1, "quality": 0}]}],
	]
	for limit in [0, s._bag_limit(s._snapshot()), 8]:
		for pair in bundles:
			var fast: Dictionary = s.ledger.preview_resources(pair[0].duplicate(true), pair[1].duplicate(true), limit)
			var slow: Dictionary = slow_preview(s.ledger, pair[0].duplicate(true), pair[1].duplicate(true), limit)
			check(same(fast, slow), "preview %s -> %s (limit %d) equals the old way: %s vs %s" % [str(pair[0]), str(pair[1]), limit, Ledger._encode(fast).substr(0, 200), Ledger._encode(slow).substr(0, 200)])

## 真实农场界面（同 view_cost 的写法：关掉帧处理，手动调 _process）。
func make_farm(name: String):
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = FixedSession.new()
	farm.session.fixture_seed = name
	farm.session.quiet = true
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.save_root = temp_root + "/%s/" % name
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	check(farm.start_new_game().get("ok", false), "new game for " + name)
	farm.story_check = false
	farm._close_modal()
	trade_fixture(farm.session)
	farm._sync_view()
	for i in 10: farm._process(1.0 / 60.0)
	return farm

func put(farm, area: String, pos: Vector2) -> void:
	farm.session._area = area
	farm.session.set_player_position(pos)
	farm.player.position = farm.session.player_position
	farm._arrive({"ok": true})
	farm._update_camera()

func put_at(farm, site: String) -> void:
	put(farm, str(Map.SITES[site].area), Map.site_position(site) + Vector2(0, 14))

func split_busy(farm) -> bool:
	return farm._tick_sync_stage != 0 or not farm._split_after.is_empty() or not farm._split_then.is_empty() or not farm._modal_next.is_empty() \
		or not farm._rows_open.is_empty() or not farm._rows_fill.is_empty() or not farm._rows_pending.is_empty()

## 跑到分帧做完，返回之后每一帧 _process 的毫秒数。
func settle(farm) -> Array:
	var out := []
	# 2026-11-15 起行多的新窗口按时间分几帧挂（木工坊一百多行要十几帧；第一次打开要读图标，二三十帧以上）。
	# 机器忙时一帧只来得及挂一行，两百多行的窗口 200 帧挂不完（系统-09），最多等 1000 帧。
	for i in 1000:
		if not split_busy(farm): break
		var t := Time.get_ticks_usec()
		farm._process(1.0 / 60.0)
		out.append((Time.get_ticks_usec() - t) / 1000.0)
	check(not split_busy(farm), "the split refresh finishes within 1000 frames (stage %d, after %s, then %s, next %s, open %s, fill %s, pending %s)" % [farm._tick_sync_stage, str(not farm._split_after.is_empty()), str(not farm._split_then.is_empty()), str(not farm._modal_next.is_empty()), str(not farm._rows_open.is_empty()), str(farm._rows_fill.get("rest", []).size()) + " rows, " + str(farm.modal_kind), str(not farm._rows_pending.is_empty())])
	return out

func differing_keys(a: Dictionary, b: Dictionary) -> Array:
	var out := []
	for k in a:
		if not same(a[k], b.get(k)): out.append(k)
	for k in b:
		if not a.has(k): out.append(k)
	return out

func full_view_matches(farm, label: String) -> void:
	var cache = farm.session._view_cache
	farm.session._view_cache = {}
	var full: Dictionary = farm.session.view()
	farm.session._view_cache = cache
	var diff := differing_keys(farm.state, full)
	check(diff.is_empty(), "%s: after the split refresh the UI data equals a full recompute; differing keys %s" % [label, str(diff)])

## ④界面分帧：点的那一帧只提交命令；之后几帧补上界面数据、收尾，重开的窗口在树外搭好、下一帧换上；中途关窗口就不重开；连点照样都算上。
func test_split_trade_ui() -> void:
	var farm = await make_farm("trade_cost_split")
	var s = farm.session
	var seeds := offer_of(s, "mira_grocery", "turnip_seed")
	put_at(farm, "mira_grocery"); farm.show_shop("mira_grocery")
	settle(farm)  # 2026-11-15 起第一次打开分几帧：先挂窗口框，下一帧算各行，之后几帧挂行
	var old_modal = farm.modal
	var money := int(farm.state.money)
	var have: int = s._quantity("turnip_seed")
	var head_label = farm.modal_body.get_child(0)
	var old_shelf = farm.modal_body.find_child("ShopShelf", false, false)
	farm.shop_count = 1
	farm._shop_buy("mira_grocery", seeds)
	check(s._quantity("turnip_seed") == have + 1, "the click commits the purchase at once")
	check(int(farm.state.money) == money and farm._tick_sync_stage == 11 and farm.modal == old_modal, "the click frame leaves the UI data and the window for the next frames")
	settle(farm)
	# 2026-11-15 起同一个窗口就地改：窗口还是那一个，没变的行原样留着，变了的（货架：钱变了）换新
	check(farm.modal_kind == "shop" and farm.modal == old_modal and farm.modal.is_inside_tree() and farm._modal_next.is_empty(), "the shop window is patched in place, no second window is built")
	check(is_instance_valid(head_label) and head_label.get_parent() == farm.modal_body and is_instance_valid(old_shelf) and old_shelf.is_queued_for_deletion() and farm.modal_body.find_child("ShopShelf", false, false) != old_shelf, "unchanged rows stay, the changed shelf is replaced")
	check(int(farm.state.money) < money and str(farm.modal_text.text).contains("现有 %d G" % int(farm.state.money)), "the patched window shows the new money: " + str(farm.modal_text.text))
	# 2026-11-16 走查：买东西不再出“购买成功。”这句（钱和物品条已经看得出来）；收尾跑没跑看分帧同步是不是做完了
	check(farm._tick_sync_stage == 0 and not str(farm.message).contains("购买成功"), "the purchase wrap-up ran, without a filler message: " + str(farm.message))
	full_view_matches(farm, "grocery buy")
	# 卖：点完马上关窗口，窗口不再重开，界面数据照样更新
	var turnips: int = s._quantity("turnip")
	farm._trade("sell", {"shop_id": "mira_grocery", "item_id": "turnip", "quality": 0, "quantity": 1}, farm.show_shop.bind("mira_grocery"))
	farm._close_modal()
	settle(farm)
	check(not is_instance_valid(farm.modal) and s._quantity("turnip") == turnips - 1 and farm._quantity("turnip") == turnips - 1, "closing the window mid-refresh keeps it closed and the sale still shows")
	# 连点两下（中间没有一帧）：第二下先把第一下的同步、收尾、重开做掉，两件都买到，最后窗口是新的
	farm.show_shop("mira_grocery")
	money = int(farm.state.money); have = s._quantity("turnip_seed")
	farm.shop_count = 1
	farm._shop_buy("mira_grocery", seeds)
	farm.shop_count = 1
	farm._shop_buy("mira_grocery", seeds)
	settle(farm)
	check(s._quantity("turnip_seed") == have + 2 and farm._quantity("turnip_seed") == have + 2 and farm.modal_kind == "shop" and farm.modal.is_inside_tree(), "two quick clicks buy two and end with a fresh window")
	full_view_matches(farm, "double click")
	# 第 5 步算好的行、还没换上时按取消：窗口撤掉，算好的行不再换（2026-11-15 起就地改，第 6 步才换行）
	farm.show_shop("mira_grocery")
	farm.shop_count = 1
	farm._shop_buy("mira_grocery", seeds)
	for i in 14:
		if farm._tick_sync_stage == 6: break
		farm._process(1.0 / 60.0)
	check(farm._tick_sync_stage == 6 and not farm._rows_pending.is_empty() and farm._modal_next.is_empty() and farm.modal.is_inside_tree(), "the computed rows wait one frame while the window keeps its rows")
	farm._cancel_modal()
	settle(farm)
	check(not is_instance_valid(farm.modal) and farm._rows_pending.is_empty() and farm._modal_next.is_empty(), "cancel drops the waiting rows too")
	# 出货箱、买动物、畜栏两个按钮
	put_at(farm, "shipping_bin"); farm.show_shipping()
	var pending := int(farm.state.shipping.pending)
	farm._trade("ship", {"item_id": "potato", "quality": 0, "quantity": 1}, farm.show_shipping)
	settle(farm)
	check(farm.modal_kind == "shipping" and int(farm.state.shipping.pending) > pending and str(farm.modal_text.text).contains("%d G" % int(farm.state.shipping.pending)), "the shipping window reopens with the new pending total")
	put_at(farm, "suhe_ranch"); farm.show_shop("suhe_ranch")
	var animals: int = farm.state.livestock.animals.size()
	farm._trade("animal_buy", {"species": "chicken"}, farm.show_shop.bind("suhe_ranch"))
	settle(farm)
	check(farm.state.livestock.animals.size() == animals + 1 and farm.modal_kind == "shop", "buying a chicken shows in the pen data and the ranch window reopens")
	put(farm, "farm", pen_spot()); farm.show_pen()
	var hay := int(farm.state.livestock.hay)
	farm._close_modal(); farm._split_command("animal_feed", {"quantity": 1})
	settle(farm)
	check(int(farm.state.livestock.hay) == hay + 1 and str(farm.message).contains(preload("res://runtime/localization.gd").t("ui.cmd.animal_feed")), "feeding hay updates the trough and says so")
	var grazing: bool = farm.state.livestock.grazing
	farm.show_pen(); farm._close_modal(); farm._split_command("animal_grazing", {"enabled": not grazing})
	settle(farm)
	check(bool(farm.state.livestock.grazing) == (not grazing), "the grazing switch flips")
	farm.queue_free()
	await process_frame

## 计时用的几个场景：open 打开窗口（站到地方），click 点按钮。
var timing_farm
var timing_offers := {}
func open_scenario(name: String) -> void:
	var farm = timing_farm
	match name:
		"ranch_buy", "animal_buy": put_at(farm, "suhe_ranch"); farm.show_shop("suhe_ranch")
		"grocery_buy", "grocery_sell": put_at(farm, "mira_grocery"); farm.show_shop("mira_grocery")
		"ship": put_at(farm, "shipping_bin"); farm.show_shipping()
		"hay_feed": put(farm, "farm", pen_spot()); farm.show_pen()

func click_scenario(name: String) -> void:
	var farm = timing_farm
	match name:
		"ranch_buy":
			farm.shop_count = 1
			farm._shop_buy("suhe_ranch", timing_offers.hay)
		"grocery_buy":
			farm.shop_count = 1
			farm._shop_buy("mira_grocery", timing_offers.seeds)
		"grocery_sell": farm._trade("sell", {"shop_id": "mira_grocery", "item_id": "turnip", "quality": 0, "quantity": 1}, farm.show_shop.bind("mira_grocery"))
		"ship": farm._trade("ship", {"item_id": "potato", "quality": 0, "quantity": 1}, farm.show_shipping)
		"animal_buy": farm._trade("animal_buy", {"species": "chicken"}, farm.show_shop.bind("suhe_ranch"))
		"hay_feed":
			farm._close_modal()
			farm._split_command("animal_feed", {"quantity": 1})

func median(values: Array) -> float:
	var v := values.duplicate(); v.sort()
	return 0.0 if v.is_empty() else float(v[v.size() / 2])

## 尺子：一段固定的纯脚本活（规整、编码一份固定的大字典，不碰游戏），紧挨着被测的活量三遍取中位。机器忙时两者一起变慢，
## 按“几把尺子长”判，几套回归同时跑也不误报（2026-11-15 第一次完整回归时两套回归同时跑，命令本身从 6.6 毫秒涨到 41 毫秒，固定门槛被顶穿）。
var _ruler_doc := {}
func ruler_ms() -> float:
	if _ruler_doc.is_empty():
		for i in 1200: _ruler_doc["k%04d" % i] = {"n": i, "f": i * 0.25, "list": [i, i + 1, "x%d" % i, {"deep": i % 5}], "on": i % 2 == 0}
	var runs := []
	for k in 3:
		var t := Time.get_ticks_usec()
		var text := JSON.stringify(Ledger._json_canonical(_ruler_doc, 0), "", true)
		runs.append((Time.get_ticks_usec() - t) / 1000.0 + (0.0 if text.length() > 0 else 1.0))
	return median(runs)

## 耗时门槛（几把尺子长，见 ruler_ms、test_trade_frame_cost）。2026-11-15 机器八成忙时一把尺子约 19.5 毫秒，量出来：
## 点的那一帧 0.30～0.47、之后最慢一帧 0.46～0.67、命令 0.44、报价每件 0.022、背包预演 0.010；
## 改前同一把尺子约：点的那一帧十几把、命令七八把（命令里整份重建各域就要三四把）、报价约一把、预演三把多。门槛取常值的四倍左右。
const CLICK_RULERS := 2.0
const AFTER_RULERS := 2.5
const COMMAND_RULERS := 2.0
const QUOTE_RULERS := 0.25
const PREVIEW_RULERS := 0.5

## ⑤耗时上限（防回退）：按尺子的倍数判（见 ruler_ms），机器多忙都一起变慢，不误报；量的是脚本时间（同 view_cost）。
## 机器较空时（2026-11-15）：点的那一帧 6～11 毫秒，之后每帧不超过 11 毫秒（重开窗口拆成搭和挂两帧）；
## 改前点的那一帧 150～330 毫秒（含重开窗口）。命令本身约 7 毫秒（改前 50～95），报价每件约 0.3 毫秒（改前成功的约 11），背包预演约 0.1 毫秒（改前约 36）。
func test_trade_frame_cost() -> void:
	var farm = await make_farm("trade_cost_frames")
	var s = farm.session
	timing_farm = farm
	timing_offers = {"hay": offer_of(s, "suhe_ranch", "hay"), "seeds": offer_of(s, "mira_grocery", "turnip_seed")}
	var seeds: String = timing_offers.seeds
	var clicks := {}; var worst := {}; var rulers := []
	for round in 5:
		for name in ["ranch_buy", "grocery_buy", "grocery_sell", "ship", "animal_buy", "hay_feed"]:
			open_scenario(name)
			for i in 4: farm._process(1.0 / 60.0)
			var ruler := ruler_ms()
			var t := Time.get_ticks_usec()
			click_scenario(name)
			farm._process(1.0 / 60.0)
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			var after := settle(farm)
			if round == 0: continue  # 第一轮预热
			if not clicks.has(name): clicks[name] = []; worst[name] = []
			clicks[name].append(ms / ruler); worst[name].append((after.max() if not after.is_empty() else 0.0) / ruler)
			rulers.append(ruler)
	var ruler_now := median(rulers)
	for name in clicks:
		var click_x := median(clicks[name]); var after_x := median(worst[name])
		print("TRADE_COST %s：点的那一帧 %.2f 把尺子（约 %.1f ms），之后最慢的一帧 %.2f 把尺子（约 %.1f ms）；尺子 %.1f ms" % [name, click_x, click_x * ruler_now, after_x, after_x * ruler_now, ruler_now])
		check(click_x < CLICK_RULERS, "%s: the click frame stays under %.1f rulers (median %.2f)" % [name, CLICK_RULERS, click_x])
		check(after_x < AFTER_RULERS, "%s: every following frame stays under %.1f rulers (median of the slowest %.2f)" % [name, AFTER_RULERS, after_x])
	# 会话层：命令本身、报价每件、背包预演（都按紧挨着量的尺子算）
	put_at(farm, "mira_grocery"); farm._sync_view()
	var cmd := []
	for i in 6:
		var ruler := ruler_ms()
		var t := Time.get_ticks_usec()
		check(s.command("buy", {"offer_id": seeds, "quantity": 1}).get("ok", false), "timed buy %d" % i)
		cmd.append((Time.get_ticks_usec() - t) / 1000.0 / ruler)
		s.view()
	put_at(farm, "shipping_bin"); s.view()
	var quotes := []
	for slot in s.view().inventory:
		var ruler := ruler_ms()
		var t := Time.get_ticks_usec()
		s.quote_trade("ship", {"item_id": str(slot.id), "quality": int(slot.quality), "quantity": 1})
		quotes.append((Time.get_ticks_usec() - t) / 1000.0 / ruler)
	var previews := []
	for i in 6:
		var ruler := ruler_ms()
		var t := Time.get_ticks_usec()
		s.ledger.preview_resources({"money": 10}, {"items": [{"id": "hay", "quantity": 1, "quality": 0}]}, 48)
		previews.append((Time.get_ticks_usec() - t) / 1000.0 / ruler)
	print("TRADE_COST 会话命令（买）%.2f 把尺子，报价每件 %.3f，背包预演 %.3f" % [median(cmd), median(quotes), median(previews)])
	check(median(cmd) < COMMAND_RULERS, "a buy command stays under %.1f rulers: %.2f" % [COMMAND_RULERS, median(cmd)])
	check(median(quotes) < QUOTE_RULERS, "a shipping quote stays under %.2f rulers: %.3f" % [QUOTE_RULERS, median(quotes)])
	check(median(previews) < PREVIEW_RULERS, "a backpack preview stays under %.2f rulers: %.3f" % [PREVIEW_RULERS, median(previews)])
	farm.queue_free()
	await process_frame

func _initialize() -> void: call_deferred("run_all")

func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_trade_commands_do_not_rebuild_domains()
	test_light_payload_equals_full_canonical()
	test_quotes_match_the_slow_way()
	test_preview_resources_matches_the_slow_way()
	await test_split_trade_ui()
	await test_trade_frame_cost()
	print("Clear farm trade cost: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
