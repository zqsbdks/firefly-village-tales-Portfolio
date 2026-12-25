extends "res://tests/clear_farm/test_clear_farm_save_size.gd"
## 卡顿剩下的三处（2026-11-15，分支 claude/api-perf-leftovers）。整年试玩器第 278 天的存档上（机器较忙，无头）：
## ①读档后第一条命令点的那一帧 31～36 毫秒（第二条 14～18）：第一次记经验时进度整份编码量长度约 4 毫秒、第一次提交时现配
##   物品引擎的空引擎约 8 毫秒；睡觉醒来后第一条 18～25 毫秒（同样的进度编码）。读档后空闲帧里新手便签查信箱（letters_status
##   整份复制存档、逐封算补买价）一次 17～32 毫秒。
## ②森田木工坊窗口（约 250 行）：打开那一帧 150～460 毫秒；买一件后整窗重建，搭窗口一帧约 40 毫秒、之后二十来帧挂行、
##   撤旧窗口那一帧引擎侧 30～37 毫秒；点货、加减数量、翻面、换页签同样整窗重建（约 150 毫秒）。
## ③房屋升级后那一帧约 35～40 毫秒：查清是木工坊窗口重开（同②），房子本身（换农舍贴图、进家重画）不到 10 毫秒。
## 这里查：进度读入时记下的长度和整份编码一样；空闲帧配好空引擎、第一条命令不再现配；只数未读信和 letters_status 一样；
## 报价记忆和现算一样；商店、出货箱窗口就地改后和整窗重建逐行一样；耗时按“尺子”倍数判。
const L = preload("res://core/inventory_ledger.gd")

## 存一份睡了 days 天的档，再用新的农场界面读进来（读档后账本、域、进度对象都是新的）。
func saved_aged(name: String, days: int) -> String:
	var farm = await make_counting_farm(name)
	await age_farm(farm, days)
	var path: String = temp_root + "/%s/aged.json" % name
	check(farm.session.save_game(path).ok, "save the aged game for " + name)
	farm.queue_free()
	await process_frame
	return path

func load_farm(name: String, path: String):
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = FixedSession.new()
	farm.session.fixture_seed = name
	farm.session.quiet = true
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.save_root = temp_root + "/%s/" % name
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	var copy: String = farm.save_root + "loaded.json"
	DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(copy))
	check(farm._load_save(copy).get("ok", false), "load the aged game for " + name)
	farm.story_check = false
	farm._close_modal()
	farm.session.autosave_path = farm.save_root + "autosave.json"
	return farm

func free_farm_tiles(farm, n: int) -> Array:
	var out := []
	for y in range(8, 60):
		for x in range(20, 100):
			var t := Vector2i(x, y)
			if out.size() >= n: return out
			if Map.cultivable(t, farm.cleared) and not Map.reserved(t) and Map.obstacle_at(t, farm.cleared).is_empty() and not Map.greenhouse_tile(t) and not farm.plots.has(Map.plot_id(t)) and farm._debris_key(t) == "" and farm._machine_at(Map.plot_id(t)).is_empty() and Map.cultivable(t - Vector2i(1, 0), farm.cleared) and farm._debris_key(t - Vector2i(1, 0)) == "": out.append(t)
	return out

func till_click(farm, tile: Vector2i) -> Array:
	put(farm, "farm", Map.tile_center(tile - Vector2i(1, 0))); farm.player.facing = Vector2.RIGHT; farm.mouse_target = false
	return timed(farm, func():
		farm.tool = 2
		check(farm._swing_hit("hoe", tile, 0).get("ok", false), "till hits %s" % str(tile)), true)

## ①-a 进度读入时记下的长度（_trusted_chars）就是整份编码的长度；读进来以后第一次记经验的结果和原办法逐字一样。
func test_progress_length_after_load() -> void:
	var cfg = Config.progression()
	var p = Progression.new(); p.configure(cfg, "save:frame_left", 32)
	var s = p.plan_observation(p.initial_snapshot(), 1, "day_started", {}, {"day": 1}).candidate
	var seq := 2
	for day in range(1, 12):
		for kind in ["till", "water", "sow"]: s = p.plan_observation(s, seq, kind, {}, {"day": day}).candidate; seq += 1
		s = p.plan_sleep(s, seq, {"day": day}, {"day": day + 1}).candidate; seq += 1
	var fresh = Progression.new(); fresh.configure(cfg, "save:frame_left", 32)
	var loaded = fresh.inspect(JSON.parse_string(JSON.stringify(s)))
	check(loaded.ok and not fresh._next_loaded.is_empty(), "inspect keeps the loaded progress for the next plan")
	var progress = fresh._next_loaded.progress
	check(progress._trusted_chars == L._encode(progress.peek_state()).length(), "the remembered length equals the full encoding (%d vs %d)" % [progress._trusted_chars, L._encode(progress.peek_state()).length()])
	var slow = SlowProgression.new(); slow.configure(cfg, "save:frame_left", 32)
	var a = fresh.plan_observation(JSON.parse_string(JSON.stringify(s)), seq, "till", {}, {"day": 12})
	var b = slow.plan_observation(JSON.parse_string(JSON.stringify(s)), seq, "till", {}, {"day": 12})
	check(a.ok and b.ok and L._encode(a.candidate) == L._encode(b.candidate) and L._encode(a.view) == L._encode(b.view), "the first plan after loading equals the old way")

## ①-b 读档后空闲帧先配好提交用的空引擎，第一条命令接着用（不再现配）；只数未读信和 letters_status 一样。
func test_first_command_after_load() -> void:
	var path: String = await saved_aged("frame_left_warm", 6)
	var farm = await load_farm("frame_left_warm_load", path)
	var s = farm.session
	check(s.ledger.engine._resource_template == null, "a freshly loaded ledger has no resource template yet")
	for i in 400: s.prepare_idle()
	var template = s.ledger.engine._resource_template
	check(template != null, "idle frames configure the resource template")
	var tiles := free_farm_tiles(farm, 2)
	check(tiles.size() >= 1, "found a free tile after loading")
	if tiles.is_empty(): return
	var prepared = s._debris_cache.get("canon")
	check(prepared is Dictionary, "idle frames prepare the day's debris after loading")
	var ledger_id: int = s.ledger.get_instance_id()
	s.advance_time(10.0, false)
	check(s.ledger.get_instance_id() != ledger_id, "a clock tick replaces the ledger before the first till")
	till_click(farm, tiles[0])
	settle(farm)
	check(is_same(s.ledger.engine._resource_template, template), "the first command after loading uses the prepared template")
	check(prepared is Dictionary and is_same(s._state_ro().debris, prepared), "the first till commits the prepared debris without replacing it")
	var unread_checks := 0
	for day in 4:
		var st: Dictionary = s.letters_status()
		check(s.unread_letters() == int(st.get("unread", 0)), "unread_letters equals letters_status().unread (day %d: %d vs %d)" % [int(farm.state.day), s.unread_letters(), int(st.get("unread", 0))])
		unread_checks += 1
		# 推进时间换了账本、寄信要看的那几项没变：沿用上次数的，结果照样一样
		s.advance_time(10.0, false)
		check(s.unread_letters() == int(s.letters_status().get("unread", 0)) and s._unread_cache.ledger == s.ledger.get_instance_id(), "after a clock tick the reused unread count still agrees")
		for letter in st.get("letters", []):
			if not letter.read:
				s.command("letter_read", {"letter_id": str(letter.id)})
				check(s.unread_letters() == int(s.letters_status().get("unread", 0)), "after reading a letter the counts still agree")
				break
		home(s)
		var d := int(s.view().day)
		s.command("sleep", {"expected_day": d, "operation_id": "day_end:%d" % d, "request_seq": s.ledger.resource_snapshot().committed_seq + 1, "save_id": s._save_id})
	check(unread_checks == 4, "unread counts compared over several days")
	farm.queue_free()
	await process_frame

## ①-c 报价记住的结果和现算一样；交出去的是复制的；人走动、账本换了就重算。
func test_quote_memo() -> void:
	var s = new_session()
	trade_fixture(s)
	at_site(s, "mira_grocery")
	var args := {"shop_id": "mira_grocery", "item_id": "turnip", "quality": 0, "quantity": 1}
	var first: Dictionary = s.quote_trade("sell", args)
	first.unit_price = -1
	var again: Dictionary = s.quote_trade("sell", args)
	s._quote_memo = {}
	var fresh: Dictionary = s.quote_trade("sell", args)
	check(again.get("unit_price", -1) != -1 and L._encode(again) == L._encode(fresh), "a remembered quote equals a fresh one and callers cannot change it")
	var key = s._quote_memo.key
	goto(s, "farm", Map.SPAWN)
	s.quote_trade("sell", args)
	check(s._quote_memo.key != key, "moving away starts a new memo")
	at_site(s, "mira_grocery")
	s.command("sell", args)  # 杂货店有休息日，成不成都行：账本换了就该重算
	s.advance_time(10.0, false)
	var after: Dictionary = s.quote_trade("sell", args)
	s._quote_memo = {}
	check(L._encode(after) == L._encode(s.quote_trade("sell", args)), "after a sale the quote is recomputed on the new ledger")

## 窗口里每一行的样子：字、按钮（字、能不能点、按下没）、图（路径），按树的顺序。
func dump_rows(body: Node) -> Array:
	var out := []
	for row in body.get_children():
		if row.is_queued_for_deletion(): continue
		var parts := []
		var stack: Array = [row]
		while not stack.is_empty():
			var n: Node = stack.pop_front()
			if n is Button: parts.append("B:%s:%s:%s" % [n.text, str(n.disabled), str(n.button_pressed)])
			elif n is Label: parts.append("L:" + n.text)
			elif n is TextureRect and n.texture != null: parts.append("T:" + n.texture.resource_path)
			stack.append_array(n.get_children())
		out.append(" | ".join(parts))
	return out

func open_window(farm, kind: String, id: String) -> void:
	if kind == "shipping": farm.show_shipping()
	else: farm.show_shop(id)
	settle(farm)

## 就地改之后，和关掉窗口重新打开（整窗重建）逐行一样，说明那行也一样。
func same_as_rebuilt(farm, kind: String, id: String, label: String) -> void:
	var patched := dump_rows(farm.modal_body)
	var text: String = farm.modal_text.text
	var modal = farm.modal
	farm._close_modal()
	open_window(farm, kind, id)
	var rebuilt := dump_rows(farm.modal_body)
	var diff := []
	for i in maxi(patched.size(), rebuilt.size()):
		var a = patched[i] if i < patched.size() else "<none>"
		var b = rebuilt[i] if i < rebuilt.size() else "<none>"
		if a != b: diff.append("#%d patched %s / rebuilt %s" % [i, str(a).left(120), str(b).left(120)])
	check(diff.is_empty() and text == farm.modal_text.text, "%s: the patched window equals a fresh rebuild (%d rows, %d differ) %s" % [label, rebuilt.size(), diff.size(), str(diff.slice(0, 3))])
	check(is_instance_valid(modal) and modal.is_queued_for_deletion() or not is_instance_valid(modal), "%s: the old window was closed for the comparison" % label)

## ②-a 就地改的窗口和整窗重建逐行一样：木工坊买装饰、加减数量、点别的货、翻面、换页签；杂货店买、卖；牧场买动物；出货。
func test_patch_equals_rebuild() -> void:
	var farm = await make_farm("frame_left_patch")
	var s = farm.session
	put_at(farm, "azhu_workshop"); open_window(farm, "shop", "azhu_workshop")
	var modal = farm.modal
	# 最后一行是房屋升级卡，购买后卡片悬停显示的余额会变。选一行内容确实不变的标题。
	var keep: Node = null
	for row in farm.modal_body.get_children():
		if row.get_meta("row_sig", []) == ["label", farm.Loc.t("ui.shop.section_buy"), 12]:
			keep = row
			break
	farm._trade("decor_buy", {"item_id": first_decor()}, farm.show_shop.bind("azhu_workshop"))
	settle(farm)
	check(farm.modal == modal and is_instance_valid(keep) and keep.get_parent() == farm.modal_body, "buying decor patches the same window and keeps unchanged rows")
	same_as_rebuilt(farm, "shop", "azhu_workshop", "workshop decor buy")
	modal = farm.modal
	farm._shop_count_step("azhu_workshop", 5)
	check(farm.modal == modal, "the count step patches in place")
	same_as_rebuilt(farm, "shop", "azhu_workshop", "workshop count step")
	var grid = farm.modal_body.find_child("shop_grid", true, false)
	if grid != null and grid.get_child_count() > 1:
		grid.get_child(1).pressed.emit()
		same_as_rebuilt(farm, "shop", "azhu_workshop", "workshop pick")
	var next = farm.modal_body.find_child("shop_next", true, false)
	if next != null and not next.disabled:
		next.pressed.emit()
		same_as_rebuilt(farm, "shop", "azhu_workshop", "workshop page turn")
	var tab = farm.modal_body.find_child("shop_tab_1", true, false)
	if tab != null:
		tab.pressed.emit()
		same_as_rebuilt(farm, "shop", "azhu_workshop", "workshop tab")
	var seeds := offer_of(s, "mira_grocery", "turnip_seed")
	put_at(farm, "mira_grocery"); open_window(farm, "shop", "mira_grocery")
	farm.shop_count = 1
	farm._shop_buy("mira_grocery", seeds)
	settle(farm)
	same_as_rebuilt(farm, "shop", "mira_grocery", "grocery buy")
	farm._trade("sell", {"shop_id": "mira_grocery", "item_id": "turnip", "quality": 0, "quantity": 60}, farm.show_shop.bind("mira_grocery"))
	settle(farm)
	same_as_rebuilt(farm, "shop", "mira_grocery", "grocery sell all (a row disappears)")
	put_at(farm, "suhe_ranch"); open_window(farm, "shop", "suhe_ranch")
	farm._trade("animal_buy", {"species": "chicken"}, farm.show_shop.bind("suhe_ranch"))
	settle(farm)
	same_as_rebuilt(farm, "shop", "suhe_ranch", "ranch animal buy")
	put_at(farm, "shipping_bin"); open_window(farm, "shipping", "")
	modal = farm.modal
	farm._trade("ship", {"item_id": "potato", "quality": 0, "quantity": 1}, farm.show_shipping)
	settle(farm)
	check(farm.modal == modal, "shipping patches the same window")
	same_as_rebuilt(farm, "shipping", "", "shipping one")
	# 第一次打开还没挂完就买：排在后面的行照样之后几帧挂，最后和重建一样
	put_at(farm, "azhu_workshop"); farm._close_modal(); farm.show_shop("azhu_workshop")
	farm._process(1.0 / 60.0); farm._process(1.0 / 60.0)
	farm._trade("decor_buy", {"item_id": first_decor()}, farm.show_shop.bind("azhu_workshop"))
	settle(farm)
	same_as_rebuilt(farm, "shop", "azhu_workshop", "buy before the first open finished")
	farm.queue_free()
	await process_frame

func first_decor() -> String:
	for id in Config.DECOR:
		var info = Config.DECOR[id]
		if not info.get("reward", false) and not info.has("shop") and not info.has("unlock"): return id
	return ""

## 一段帧（每帧 _process，脚本时间），跑到分帧、挂行都做完；返回每帧毫秒。
func frames_ms(farm) -> Array:
	var out := []
	for i in 80:
		if not split_busy(farm): break
		var t := Time.get_ticks_usec()
		farm._process(1.0 / 60.0)
		out.append((Time.get_ticks_usec() - t) / 1000.0)
	check(not split_busy(farm), "the window work finishes within 80 frames")
	return out

## ②-b ③ 耗时（按尺子倍数判）：木工坊打开那一帧和之后每帧、买一件那一帧和之后每帧、加减数量、房屋升级那一帧和之后每帧。
## 2026-11-15 机器较忙（一把尺子约 13～15 毫秒）时：打开 3.6～5 毫秒、算各行 8～10、挂行每帧 7～8、买一件之后最慢一帧 9～14、
## 加减数量 11～14；改前打开 150～190、买一件之后搭窗口一帧约 40、加减数量约 150。
const WINDOW_RULERS := 2.0
func test_window_frame_cost() -> void:
	var farm = await make_farm("frame_left_window")
	var s = farm.session
	put_at(farm, "azhu_workshop")
	open_window(farm, "shop", "azhu_workshop")  # 预热（第一次读图标）
	farm._close_modal()
	var worst := {}; var rulers := []
	for round in 4:
		var ruler := ruler_ms()
		var t := Time.get_ticks_usec()
		farm.show_shop("azhu_workshop")
		var open := [(Time.get_ticks_usec() - t) / 1000.0] + frames_ms(farm)
		t = Time.get_ticks_usec()
		farm._trade("decor_buy", {"item_id": first_decor()}, farm.show_shop.bind("azhu_workshop"))
		farm._process(1.0 / 60.0)
		var buy := [(Time.get_ticks_usec() - t) / 1000.0] + frames_ms(farm)
		t = Time.get_ticks_usec()
		farm._shop_count_step("azhu_workshop", 1)
		var step := [(Time.get_ticks_usec() - t) / 1000.0]
		farm._close_modal()
		if round == 0: continue
		rulers.append(ruler)
		for pair in [["open", open], ["buy", buy], ["step", step]]:
			if not worst.has(pair[0]): worst[pair[0]] = []
			worst[pair[0]].append(pair[1].max() / ruler)
	# 房屋升级（0 → 1 级），窗口开着
	add_items(s, [["wood", 99], ["wood", 99]])
	farm._sync_view()
	put_at(farm, "azhu_workshop"); open_window(farm, "shop", "azhu_workshop")
	for i in 4: await process_frame  # 先把前面攒下的排版、释放做掉
	var modal = farm.modal
	var ruler := ruler_ms()
	var level := int(farm.state.get("kitchen", {}).get("house", 0))
	# 真走帧，每帧从这一帧开头量到下一帧开头（含帧开头的延后调用、_process、帧末释放节点）：升级后翻出的旧记窗口原来那一帧里
	# 学奶奶的菜整份同步、约 25 毫秒，就是原来记的“房屋升级后引擎侧约 35 毫秒”；开着木工坊时还要在同一帧撤掉两百多行（约 10 毫秒）。
	await process_frame
	var last := Time.get_ticks_usec()
	farm._trade("upgrade_house", {}, farm.show_shop.bind("azhu_workshop"))
	farm._process(1.0 / 60.0)
	check(farm.modal == modal, "the window is still the workshop one on the click frame")
	var house := []
	var seen_records := false
	for i in 80:
		await process_frame
		var now := Time.get_ticks_usec()
		house.append((now - last) / 1000.0)
		last = now
		if i > 2 and not split_busy(farm): break
		farm._process(1.0 / 60.0)
		seen_records = seen_records or is_instance_valid(farm.records_toast)
	check(seen_records and int(farm.state.get("kitchen", {}).get("house", 0)) == level + 1, "the house upgrade went through and the old records slip showed (no window since 2026-11-16)")
	print("FRAME_LEFTOVERS 房屋升级各帧（毫秒，含引擎）：" + str(house.map(func(x): return snappedf(x, 0.1))))
	worst["house"] = [house.max() / ruler]
	rulers.append(ruler)
	var ruler_now := median(rulers)
	for name in worst:
		var x := median(worst[name])
		print("FRAME_LEFTOVERS 木工坊 %s：最慢一帧 %.2f 把尺子（约 %.1f ms）；尺子 %.1f ms" % [name, x, x * ruler_now, ruler_now])
		check(x < WINDOW_RULERS, "workshop %s: the slowest frame stays under %.1f rulers (%.2f)" % [name, WINDOW_RULERS, x])
	farm.queue_free()
	await process_frame

## ①-d 耗时：读档后、睡觉醒来后第一条命令点的那一帧（按尺子），和第二条差不多。睡了 20 天的存档。
## 2026-11-15 第 278 天的存档（机器较忙）：读档后第一条 31～36 → 15.8 毫秒，醒来后第一条 18～25 → 14.2（第二条 13～18）。
const FIRST_RULERS := 2.0
func test_first_command_cost() -> void:
	var path: String = await saved_aged("frame_left_first", 20)
	var farm = await load_farm("frame_left_first_load", path)
	var s = farm.session
	for i in 240: farm._process(1.0 / 60.0)  # 空闲帧：规整存档、杂物、配空引擎
	var tiles := free_farm_tiles(farm, 4)
	check(tiles.size() >= 4, "found free tiles on the loaded aged farm")
	if tiles.size() < 4: return
	var r1 := ruler_ms()
	var first := till_click(farm, tiles[0])
	settle(farm)
	var second := till_click(farm, tiles[1])
	settle(farm)
	put(farm, "farm", Map.SPAWN)
	var d := int(s.view().day)
	var slept: Dictionary = farm._command("sleep")
	check(slept.get("ok", false), "sleep to the next day: " + str(slept.get("error", "")))
	farm._close_modal()
	for i in 240: farm._process(1.0 / 60.0)
	tiles = free_farm_tiles(farm, 2)
	var r2 := ruler_ms()
	var woke := till_click(farm, tiles[0])
	settle(farm)
	print("FRAME_LEFTOVERS 第一条命令：读档后 %.1f ms（%.2f 把尺子），第二条 %.1f，醒来后 %.1f（%.2f 把尺子）；尺子 %.1f / %.1f ms" % [first[0], first[0] / r1, second[0], woke[0], woke[0] / r2, r1, r2])
	check(first[0] / r1 < FIRST_RULERS, "the first command after loading stays under %.1f rulers (%.2f)" % [FIRST_RULERS, first[0] / r1])
	check(woke[0] / r2 < FIRST_RULERS, "the first command after waking stays under %.1f rulers (%.2f)" % [FIRST_RULERS, woke[0] / r2])
	check(int(farm.state.day) == d + 1, "the day advanced")
	farm.queue_free()
	await process_frame

## 第一次开店（2026-11-15 第二轮，排查第十节）：会话空闲活做完以后，界面在空闲帧里按时间先读好皮肤、界面音效、背包和各家店货单的
## 物品图标，再在看不见的一层里搭一次货架画两帧：做完、每帧不超时、不改界面数据（数量、选中的货、页签）、不留节点。
func test_ui_warm() -> void:
	var farm = await make_farm("frame_left_warm")
	farm._ui_warm_wait_all()
	farm._ui_warm_done = false
	farm._ui_warm = []
	farm.shop_count = 3
	var before := [farm.shop_count, farm.shop_pick.duplicate(), farm.shop_page.duplicate(), farm.shop_tabs.duplicate(), farm.modal_kind, L._encode(farm.state)]
	var worst := 0.0
	var steps := 0
	while not farm._ui_warm_done and steps < 400:
		await process_frame
		var t := Time.get_ticks_usec()
		farm._process(1.0 / 60.0)
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		steps += 1
	for i in 3: await process_frame
	var layers := farm.get_children().filter(func(n): return n is CanvasLayer and n.layer == -100 and not n.is_queued_for_deletion())
	var after := [farm.shop_count, farm.shop_pick, farm.shop_page, farm.shop_tabs, farm.modal_kind, L._encode(farm.state)]
	print("FRAME_LEFTOVERS 空闲预读：%d 帧，剩余 %d 项，最慢一帧 %.1f ms" % [steps, farm._ui_warm.size(), worst])
	check(farm._ui_warm_done and steps < 400, "the idle warm-up finishes (%d frames)" % steps)
	var turnip_art: String = farm._art_id("item", "turnip")
	var masters: Array = farm.art.texture_paths(turnip_art, "master")
	var icons: Array = farm.art.texture_paths(turnip_art, "icon")
	check(not masters.is_empty() and not icons.is_empty() and masters.all(func(path): return path not in icons and not ResourceLoader.has_cached(path)), "the turnip in the bag only prefetches its small icon")
	check(not farm.art._texture_cache.keys().any(func(key): return str(key).ends_with("_master.png")), "idle shop warm-up leaves item masters for the codex detail page")
	check(var_to_str(before) == var_to_str(after), "the warm-up leaves the shop count, picks, pages, tabs, window and view data as they were")
	check(layers.is_empty(), "the hidden shelf layer is freed")
	farm.queue_free()
	await process_frame

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	call_deferred("run_leftovers")

func run_leftovers() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	OS.low_processor_usage_mode_sleep_usec = 0
	test_progress_length_after_load()
	await test_first_command_after_load()
	test_quote_memo()
	await test_patch_equals_rebuild()
	await test_window_frame_cost()
	await test_first_command_cost()
	await test_ui_warm()
	print("Clear farm frame leftovers: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
