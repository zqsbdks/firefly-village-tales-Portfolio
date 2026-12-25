extends "res://tests/clear_farm/test_clear_farm_trade_cost.gd"
## 存档越大越慢回归（2026-11-15）。整年试玩器第 281 天的存档（存档约 45 万字）上，改前锄地点的那一帧约 30 毫秒、之后最慢一帧约 20，
## 每过游戏内 10 分钟那一帧 10～20 毫秒，都随存档变大越来越慢。大头：①每记一条技能经验，进度整份复制、编码、读回、重放核对一遍；
## ②命令开头、取界面数据、田块、换图、主线状态、各种状态查询各自把整份存档深拷贝一遍；③命令末尾每个域整份复制存回、
## 空闲帧算域指纹又整份复制；④推进时间把整份账本深拷贝再整份规整。
## 这里查：进度可信采用和原办法逐值相同；只读路径不改账本、交出去的数据不夹带账本里的字典数组；推进时间、存回各域和原办法一样
## 且没改的部分共用；各店动作分帧；耗时按“尺子”倍数判、存档变大时不再成倍变慢。
const Progression = preload("res://runtime/game_progression.gd")
const ProgressCheckpoint = preload("res://core/progression_checkpoint.gd")
const SequenceEngine = preload("res://core/sequenced_ledger.gd")

## 2026-11-15 之前的 _finish（对照用）：每条事件 adopt_plan（整份复制、编码、读回、重放核对），满窗口 commit_checkpoint，候选整份复制。
class SlowProgression extends "res://runtime/game_progression.gd":
	func _finish(context: Dictionary, parent_seq: int, day: int, events: Array) -> Dictionary:
		var p = context.progress
		var cost = {"money": 0, "items": []}
		var reward = {"money": 0, "items": []}
		for i in events.size():
			var s = p.snapshot()
			if s.tail.size() >= _window:
				var checkpoint = p.commit_checkpoint(s.revision, s.committed_seq)
				if not checkpoint.ok: return checkpoint
				s = p.snapshot()
			var e = events[i].duplicate(true)
			e["event_id"] = "host:%d:%d" % [parent_seq, i]
			e["day"] = e.get("day", day)
			var envelope = {"save_id": _save_id, "epoch": 1, "source": "host", "seq": s.committed_seq + 1, "parent": "host:%d" % parent_seq, "event": e}
			var adopted = p.adopt_plan(s.revision, envelope, context.facts)
			if not adopted.ok: return adopted
			if adopted.replayed: return _fail("unexpected_domain_replay")
			for pair in [[cost, adopted.cost], [reward, adopted.reward]]:
				pair[0].money += int(pair[1].get("money", 0))
				pair[0].items.append_array(pair[1].get("items", []).duplicate(true))
		var candidate = _wrap(p.snapshot(), parent_seq)
		_next_loaded = {"ident": _ident(candidate), "progress": p}
		return {"ok": true, "applied_now": false, "candidate": candidate, "cost": cost, "reward": reward, "view": p.view()}

## ①进度可信采用：同一串事件（锄地、浇水、播种、收获、捉虫、过夜，跨好几次结检查点）新旧两种办法每一步候选、视图、花费奖励逐字一样；
## 上一步的视图不被下一步改动；最后的候选完整核对读得回、视图一样。
func test_progression_trusted_matches() -> void:
	var cfg = Config.progression()
	var fast = Progression.new(); var slow = SlowProgression.new()
	check(fast.configure(cfg, "save:size_test", 32).ok and slow.configure(cfg, "save:size_test", 32).ok, "both progressions configure")
	var a = fast.initial_snapshot(); var b = slow.initial_snapshot()
	var start = fast.plan_observation(a, 1, "day_started", {}, {"day": 1})
	var start_b = slow.plan_observation(b, 1, "day_started", {}, {"day": 1})
	a = start.candidate; b = start_b.candidate
	var seq := 2
	var day := 1
	var crops: Array = cfg.rules.catalog.keys().filter(func(id): return cfg.rules.catalog[id] == "crop" and not cfg.get("mutation_templates", {}).has(id))
	var insects: Array = cfg.species.keys().filter(func(id): return cfg.species[id].category == "insect")
	var mismatches := 0; var steps := 0; var folds := 0
	var old_view = null; var old_text := ""
	for round in 260:
		var plan_a: Dictionary; var plan_b: Dictionary
		var k := round % 13
		if k == 12:
			plan_a = fast.plan_sleep(a, seq, {"day": day}, {"day": day + 1})
			plan_b = slow.plan_sleep(b, seq, {"day": day}, {"day": day + 1})
			day += 1
		elif k in [3, 7]:
			var outcome = {"id": crops[round % crops.size()], "quality": round % 3, "quantity": 1, "mutated": false}
			plan_a = fast.plan_observation(a, seq, "harvest", outcome, {"day": day})
			plan_b = slow.plan_observation(b, seq, "harvest", outcome, {"day": day})
		elif k == 9:
			var bug = {"id": insects[round % insects.size()], "size": 100 + round}
			plan_a = fast.plan_observation(a, seq, "insect_caught", bug, {"day": day})
			plan_b = slow.plan_observation(b, seq, "insect_caught", bug, {"day": day})
		else:
			var kind = ["till", "water", "sow"][round % 3]
			plan_a = fast.plan_observation(a, seq, kind, {}, {"day": day})
			plan_b = slow.plan_observation(b, seq, kind, {}, {"day": day})
		steps += 1
		if plan_a.ok != plan_b.ok or not plan_a.ok:
			mismatches += 1
			check(false, "step %d both plans succeed: %s / %s" % [round, str(plan_a.get("error", "")), str(plan_b.get("error", ""))])
			break
		if Ledger._encode(plan_a.candidate) != Ledger._encode(plan_b.candidate) or Ledger._encode(plan_a.view) != Ledger._encode(plan_b.view) or Ledger._encode([plan_a.cost, plan_a.reward]) != Ledger._encode([plan_b.cost, plan_b.reward]): mismatches += 1
		if old_view != null and Ledger._encode(old_view) != old_text: mismatches += 1
		old_view = plan_a.view; old_text = Ledger._encode(old_view)
		if int(plan_a.candidate.progress.tail.size()) == 1 and round > 0: folds += 1
		a = plan_a.candidate; b = plan_b.candidate
		seq += 1
	check(mismatches == 0 and steps == 260, "trusted adoption matches the old way at every step (%d steps, %d checkpoint folds, %d mismatches)" % [steps, folds, mismatches])
	check(folds >= 5, "the run crosses several checkpoint folds: %d" % folds)
	var fresh = Progression.new(); fresh.configure(cfg, "save:size_test", 32)
	var inspected = fresh.inspect(JSON.parse_string(JSON.stringify(a)))
	check(inspected.ok and Ledger._encode(inspected.view) == Ledger._encode(old_view), "the trusted candidate passes the full check on reload with the same view")

## 每条事件的进度活不随存档里的日记变多而变多（改前每条都整份复制、编码、读回，一年下来十几毫秒）：
## 先攒 120 天日记，再量一条锄地经验，和新开局量的比。
func test_progression_cost_flat() -> void:
	var cfg = Config.progression()
	var p = Progression.new(); p.configure(cfg, "save:size_flat", 32)
	var s = p.plan_observation(p.initial_snapshot(), 1, "day_started", {}, {"day": 1}).candidate
	var seq := 2
	var fresh := []
	for i in 6:
		var t := Time.get_ticks_usec()
		var r = p.plan_observation(s, seq, "till", {}, {"day": 1}); s = r.candidate; seq += 1
		fresh.append((Time.get_ticks_usec() - t) / 1000.0)
	var crops: Array = cfg.rules.catalog.keys().filter(func(id): return cfg.rules.catalog[id] == "crop" and not cfg.get("mutation_templates", {}).has(id))
	for day in range(1, 121):
		for j in 3:
			s = p.plan_observation(s, seq, "harvest", {"id": crops[(day + j) % crops.size()], "quality": 0, "quantity": 1, "mutated": false}, {"day": day}).candidate; seq += 1
		s = p.plan_sleep(s, seq, {"day": day}, {"day": day + 1}).candidate; seq += 1
	var aged := []
	for i in 6:
		var t := Time.get_ticks_usec()
		var r = p.plan_observation(s, seq, "till", {}, {"day": 121}); s = r.candidate; seq += 1
		aged.append((Time.get_ticks_usec() - t) / 1000.0)
	print("SAVE_SIZE 进度每条事件：新开局 %.3f ms，攒了 120 天日记 %.3f ms，进度 %d 字" % [median(fresh), median(aged), Ledger._encode(s).length()])
	check(median(aged) < maxf(median(fresh) * 4.0, 0.6), "one progression event stays flat as the diary grows: fresh %.3f ms, aged %.3f ms" % [median(fresh), median(aged)])

## 账本状态整份设成只读（引擎内建，往里写会报错、写不进）；界面数据、状态查询里出现只读的字典数组就是夹带了账本里的东西。
static func deep_ro(v) -> void:
	if v is Dictionary:
		if v.is_read_only(): return
		for k in v: deep_ro(v[k])
		v.make_read_only()
	elif v is Array:
		if v.is_read_only(): return
		for x in v: deep_ro(x)
		v.make_read_only()
static func find_ro(v, path: String, out: Array) -> void:
	if out.size() > 5: return
	if v is Dictionary:
		if v.is_read_only(): out.append(path); return
		for k in v: find_ro(v[k], path + "." + str(k), out)
	elif v is Array:
		if v.is_read_only(): out.append(path); return
		for i in v.size(): find_ro(v[i], path + "[%d]" % i, out)

## ②只读路径：取界面数据（整份、分帧、时钟刻度三条路）、田块、主线状态、各店状态、换图检查不改账本，交出去的东西不夹带账本里的字典数组。
func test_readers_leave_ledger_alone() -> void:
	var farm = await make_farm("save_size_readers")
	var s = farm.session
	put(farm, "farm", Map.tile_center(Vector2i(64, 19)))
	farm.tool = 2; farm.player.facing = Vector2.RIGHT; farm.mouse_target = false
	farm._swing_hit("hoe", Vector2i(65, 19), 0)
	settle(farm)
	var before: String = s.ledger.to_json()
	deep_ro(s.ledger.domain_ref(s.NS))
	var leaks := []
	s._view_cache = {}
	find_ro(s.view(), "view", leaks)
	find_ro(s._view_cache, "_view_cache", leaks)
	find_ro(s.plots_view(), "plots_view", leaks)
	for name in ["main_story_status", "main_due", "decor_shelf", "fish_book_status", "mine_status", "old_mine_status", "greenhouse_status", "barn_repair_status", "barn_upgrade_status", "live_characters"]:
		find_ro(s.call(name), name, leaks)
	find_ro(s._village_facts(int(farm.state.day)), "_village_facts", leaks)
	# 时钟刻度那条路：推进时间换出新账本（没换的项还是只读的那些），再分两半取界面数据
	s.advance_time(8.0, false)
	s.view_tick_begin()
	find_ro(s.view(), "tick view", leaks)
	# 分帧那条路：一条命令之后 view_split_begin
	farm._swing_hit("hoe", Vector2i(65, 20), 0)
	deep_ro(s.ledger.domain_ref(s.NS))
	settle(farm)
	find_ro(farm.state, "farm.state", leaks)
	check(leaks.is_empty(), "UI data and status queries never hand out the ledger's own dictionaries/arrays: %s" % str(leaks))
	check(s.ledger.get_instance_id() != 0 and not s.ledger.to_json().is_empty() and before.length() > 0, "ledger still encodes after read-only passes")
	farm.queue_free()
	await process_frame

## ③推进时间：新办法换出来的账本和原办法（整份深拷贝、换项、整份规整）写出的文本一样；没换的项和上一版是同一份。
## 存回各域：这条命令没改的域直接沿用账本那一份（锄地不改村民、社交），写出的文本和整份复制的一样。
func test_tick_and_domains_share() -> void:
	var s = counting_session("save_size_share")
	trade_fixture(s)
	var old = s.ledger
	var fields = {"clock": s._sfield("clock"), "livestock": s._sfield("livestock")}
	var made = old.with_domain_fields(s.NS, fields)
	var slow = old.duplicated(); var replaced = slow.engine.replace_domain_fields(s.NS, fields)
	check(made.ok and replaced.ok and made.ledger.to_json() == slow.to_json(), "the shared time ledger encodes exactly like the deep-copied one")
	check(is_same(made.ledger.domain_ref(s.NS).village, old.domain_ref(s.NS).village) and is_same(made.ledger.domain_ref(s.NS).progression, old.domain_ref(s.NS).progression), "untouched fields are shared, not copied")
	goto(s, "farm", Map.tile_center(Vector2i(64, 19)))
	s._tick_domains = {}
	s.view()
	# 夹具刚换的账本不知道规整过没有，第一条命令照旧整份规整；之后的命令才沿用。
	check(s.command("till", {"plot_id": Map.plot_id(Vector2i(65, 20))}).ok, "first till after the fixture")
	s.view()
	var before = s.ledger
	var r = s.command("till", {"plot_id": Map.plot_id(Vector2i(65, 19))})
	check(r.ok, "till for sharing check: " + str(r.get("error", "")))
	var now = s.ledger.domain_ref(s.NS); var was = before.domain_ref(s.NS)
	var copied := ["village", "social", "orchard", "commerce", "capture"].filter(func(k): return not is_same(now[k], was[k]))
	check(copied.is_empty(), "a till keeps the untouched domains as the same objects; copied anew: %s" % str(copied))
	check(Ledger._encode(now.farm) != Ledger._encode(was.farm), "the changed farm domain is stored anew")

## ⑤每天第一条命令补杂物：起床取界面数据时算过、空闲帧规整好，第一条命令直接用，存进账本的和现算的逐字一样；
## 中间推进时间（只换时钟、牧场）不影响；存档别的项变了就照旧现算。
func test_first_command_debris() -> void:
	var s = counting_session("save_size_debris")
	s.autosave_path = temp_root + "/debris_autosave.json"
	home(s)
	var day := int(s.view().day)
	check(s.command("sleep", {"expected_day": day, "operation_id": "day_end:%d" % day, "request_seq": s.ledger.resource_snapshot().committed_seq + 1, "save_id": s._save_id}).ok, "sleep to a new day")
	var ro = s._state_ro()
	check(int(ro.get("debris", {}).get("day", 0)) < int(s.view().day), "after waking the save still holds yesterday's debris")
	s.prepare_idle()
	check(s._debris_cache.has("canon"), "an idle frame canonicalizes today's debris")
	s.advance_time(8.0, false)
	var expected = Ledger._json_canonical(s._debris_now(s._snapshot(), int(s.view().day)), 3)
	goto(s, "farm", Map.tile_center(Vector2i(64, 19)))
	var r = s.command("till", {"plot_id": Map.plot_id(Vector2i(65, 19))})
	check(r.ok and not s._debris_cache.has("canon"), "the first command takes the prepared debris")
	check(Ledger._encode(s._state_ro().debris) == Ledger._encode(expected), "the stored debris equals a fresh recompute")
	# 存档别的项变了：不能用，照旧现算
	s.command("sleep", {"expected_day": int(s.view().day), "operation_id": "day_end:%d" % int(s.view().day), "request_seq": s.ledger.resource_snapshot().committed_seq + 1, "save_id": s._save_id})
	home(s); s.view(); s.prepare_idle()
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.money = int(doc.state.money) + 1
	var other = s._ledger(); check(other.load_json(JSON.stringify(doc)).ok, "reload with one change")
	s.ledger = other
	check(s._debris_ready(int(s.view().day)) == null, "a changed save does not reuse the prepared debris")

## ⑥读档以后：空闲帧分批把整份存档规整好，第一条命令拿它当底；和不预备、当场整份规整的结果逐字一样。
func test_canon_after_load() -> void:
	var src = counting_session("save_size_canon")
	trade_fixture(src)
	var path := temp_root + "/canon_after_load.json"
	check(src.save_game(path).ok, "save for the reload check")
	var a = new_session(); var b = new_session()
	check(a.load_game(path).ok and b.load_game(path).ok, "both sessions load the save")
	var rounds := 0
	while a._canon_ready_ns() == null and rounds < 400:
		a.prepare_idle(2000); rounds += 1
	check(a._canon_ready_ns() != null and rounds > 1, "idle frames canonicalize the loaded save in several slices (%d)" % rounds)
	# 推进一次时间（只换时钟、牧场）：预备的那份跟到新账本上，换了的两项重新规整
	var before_id: int = a.ledger.get_instance_id()
	var steps := 0
	while a.ledger.get_instance_id() == before_id and steps < 40:
		a.advance_time(2.0, false); b.advance_time(2.0, false); steps += 1
	check(a.ledger.get_instance_id() != before_id and a._canon_ready_ns() != null, "the prepared canonical copy follows a clock tick")
	var ready = a._canon_ready_ns()
	for s in [a, b]:
		goto(s, "farm", Map.tile_center(Vector2i(64, 19)))
		check(s.command("till", {"plot_id": Map.plot_id(Vector2i(65, 19))}).ok, "first till after loading")
	check(a.ledger.to_json() == b.ledger.to_json(), "the prepared base gives exactly the same ledger as canonicalizing on the spot")
	check(is_same(a._state_ro().village, ready.village), "untouched parts are the prepared canonical objects, adopted as they are")

## ④各店动作分帧：点的那一帧只提交命令，界面数据、提示、重开窗口在后面几帧；中途关窗口就不重开。
func test_split_shop_actions() -> void:
	var farm = await make_farm("save_size_shops")
	var s = farm.session
	put_at(farm, "azhu_workshop"); farm.show_shop("azhu_workshop")
	var item := ""
	for id in Config.DECOR:
		var info = Config.DECOR[id]
		if not info.get("reward", false) and not info.has("shop") and not info.has("unlock"): item = id; break
	var money := int(farm.state.money)
	var old_modal = farm.modal
	farm._trade("decor_buy", {"item_id": item}, farm.show_shop.bind("azhu_workshop"))
	check(farm._tick_sync_stage == 11 and int(farm.state.money) == money and farm.modal == old_modal, "decor click frame only commits")
	settle(farm)
	check(int(farm.state.money) < money and farm.modal_kind == "shop" and farm.modal == old_modal and farm.modal.is_inside_tree() and str(farm.modal_text.text).contains("现有 %d G" % int(farm.state.money)), "decor: data, wrap-up and the patched window come in later frames")
	full_view_matches(farm, "decor buy")
	# 宠物玩具：点完马上关窗口，不再重开
	put_at(farm, "suhe_ranch"); farm.show_shop("suhe_ranch")
	money = int(farm.state.money)
	farm._trade("pet_toy_buy", {"item_id": Config.PET_TOYS.keys()[0]}, farm.show_shop.bind("suhe_ranch"))
	farm._close_modal()
	settle(farm)
	check(not is_instance_valid(farm.modal) and int(farm.state.money) < money, "closing mid-refresh keeps it closed and the purchase shows")
	# 修牧棚（森田木工坊）：提示在收尾那一步出
	add_items(s, [["wood", 99]], {"barn_repair": {"old": true}})
	farm._sync_view()
	put_at(farm, "azhu_workshop"); farm.show_shop("azhu_workshop")
	var barn = s.barn_repair_status()
	if barn.get("can_commit", false):
		farm.message = ""
		farm._trade("repair_barn", {}, farm.show_shop.bind("azhu_workshop"))
		check(farm.message == "" and farm._tick_sync_stage == 11, "repair click frame says nothing yet")
		settle(farm)
		check(str(farm.message).contains(preload("res://runtime/localization.gd").t("ui.cmd.repair_barn")) and not bool(farm.state.barn_old), "repair wrap-up runs after the split refresh: " + str(farm.message))
	else: check(false, "barn repair should be affordable in the trade fixture: " + str(barn))
	farm.queue_free()
	await process_frame

## 数“整份复制存档”（_snapshot）的次数。
class SnapCountSession extends "res://tests/support/deterministic_session.gd":
	var snaps := 0
	var callers := {}
	func _snapshot() -> Dictionary:
		snaps += 1
		var st := get_stack()
		if st.size() > 1: callers[str(st[1].function)] = true
		return super._snapshot()

func make_counting_farm(name: String):
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = SnapCountSession.new()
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
	farm.session.autosave_path = temp_root + "/%s/autosave.json" % name
	return farm

## 连睡 days 天（每天锄一格、浇一下，让存档像玩过一样变大）。
func age_farm(farm, days: int) -> void:
	var s = farm.session
	for i in days:
		var tile := Vector2i(30 + i % 40, 40 + i / 40)
		goto(s, "farm", Map.tile_center(cur_tile - Vector2i(1, 0)))
		s.command("till", {"plot_id": Map.plot_id(tile)})
		home(s)
		var day := int(s.view().day)
		s.command("sleep", {"expected_day": day, "operation_id": "day_end:%d" % day, "request_seq": s.ledger.resource_snapshot().committed_seq + 1, "save_id": s._save_id})
	trade_fixture(s)
	farm._sync_view()
	for i in 400: s.prepare_idle()
	for i in 10: farm._process(1.0 / 60.0)

## 一帧（点的那一帧：click 之后同帧 _process；hit_after：先 _process 再打中），之后逐帧到分帧做完；返回 [点的那一帧, 之后最慢一帧]（毫秒，脚本时间）。
func timed(farm, click: Callable, hit_after: bool) -> Array:
	for i in 4: farm._process(1.0 / 60.0)
	var t := Time.get_ticks_usec()
	if hit_after:
		farm._process(1.0 / 60.0); click.call()
	else:
		click.call(); farm._process(1.0 / 60.0)
	var first := (Time.get_ticks_usec() - t) / 1000.0
	var after := settle(farm)
	return [first, after.max() if not after.is_empty() else 0.0]

## ⑦不整份复制存档：锄地、浇水、出货、推进时间、换图，连同之后的分帧补算，一次都不调 _snapshot()（原来一条命令前后六七次）。
## 再在睡了 20 天的存档上按“尺子”倍数量各帧（机器多忙都一起变慢，不误报）。
## 2026-11-15 整年试玩器第 277 天的存档（game 域 26 万字）上机器较空时：锄地点的那一帧改前 43～49 毫秒 → 改后 12～16，之后最慢一帧 18～21 → 8～12；
## 时钟刻度那一帧 16 → 0.5；换图 26～30 → 9～10。
var cur_tile := Vector2i.ZERO
const AGED_CLICK_RULERS := 2.0
const AGED_AFTER_RULERS := 2.0
func test_no_full_copies_and_aged_cost() -> void:
	var farm = await make_counting_farm("save_size_copies")
	var s = farm.session
	await age_farm(farm, 20)
	print("SAVE_SIZE 睡了 20 天：game 域 %d 字" % JSON.stringify(s._state_ro()).length())
	var free := []
	for y in range(8, 60):
		for x in range(20, 100):
			var t := Vector2i(x, y)
			if free.size() >= 6: break
			if Map.cultivable(t, farm.cleared) and not Map.reserved(t) and Map.obstacle_at(t, farm.cleared).is_empty() and not Map.greenhouse_tile(t) and not farm.plots.has(Map.plot_id(t)) and farm._debris_key(t) == "" and farm._machine_at(Map.plot_id(t)).is_empty() and Map.cultivable(t - Vector2i(1, 0), farm.cleared): free.append(t)
	check(free.size() >= 4, "found free farm tiles for the timing rounds")
	cur_tile = free[0]
	var scenes := {
		"till": [func():
			put(farm, "farm", Map.tile_center(cur_tile - Vector2i(1, 0))); farm.player.facing = Vector2.RIGHT; farm.mouse_target = false,
			func():
				farm.tool = 2
				check(farm._swing_hit("hoe", cur_tile, 0).get("ok", false), "timed till hits %s" % str(cur_tile)), true],
		"water": [func():
			put(farm, "farm", Map.tile_center(cur_tile - Vector2i(1, 0))); farm.player.facing = Vector2.RIGHT; farm.mouse_target = false,
			func():
				farm.tool = 3
				check(farm._swing_hit("watering_can", cur_tile, 0).get("ok", false), "timed water hits %s" % str(cur_tile)), true],
		"ship": [func(): put_at(farm, "shipping_bin"); farm.show_shipping(),
			func(): farm._trade("ship", {"item_id": "potato", "quality": 0, "quantity": 1}, farm.show_shipping), false],
		"tick": [func(): farm._close_modal(),
			func(): farm._tick_clock(8.0), false],
		"travel": [func():
			farm._close_modal()
			put(farm, "farm", Vector2(200, 200)),
			func():
				for e in preload("res://runtime/tile_maps.gd").facts("farm").exits:
					var tg = World.tile_target(e)
					if not tg.is_empty() and str(tg.area) == "shop_street":
						put(farm, "farm", preload("res://runtime/tile_maps.gd").exit_rect(e).get_center())
						farm._travel_tile(str(e.name))
						break, false],
	}
	var clicks := {}; var worst := {}; var rulers := []
	for round in 4:
		for name in scenes:
			if name == "till" or name == "water": cur_tile = free[round]
			scenes[name][0].call()
			s.snaps = 0; s.callers = {}
			var ruler := ruler_ms()
			var r := timed(farm, scenes[name][1], scenes[name][2])
			check(s.snaps == 0, "%s: no full save copy in the click frame or the split refresh (%d, from %s)" % [name, s.snaps, str(s.callers.keys())])
			if round == 0: continue
			if not clicks.has(name): clicks[name] = []; worst[name] = []
			clicks[name].append(r[0] / ruler); worst[name].append(r[1] / ruler); rulers.append(ruler)
	var ruler_now := median(rulers)
	for name in clicks:
		var c := median(clicks[name]); var w := median(worst[name])
		print("SAVE_SIZE %s：点的那一帧 %.2f 把尺子（约 %.1f ms），之后最慢一帧 %.2f 把尺子（约 %.1f ms）；尺子 %.1f ms" % [name, c, c * ruler_now, w, w * ruler_now, ruler_now])
		check(c < AGED_CLICK_RULERS, "%s on an aged save: the click frame stays under %.1f rulers (%.2f)" % [name, AGED_CLICK_RULERS, c])
		check(w < AGED_AFTER_RULERS, "%s on an aged save: every following frame stays under %.1f rulers (%.2f)" % [name, AGED_AFTER_RULERS, w])
	farm.queue_free()
	await process_frame

func add_items(s, pairs: Array, game: Dictionary = {}) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	for k in game: doc.state.domains[s.NS][k] = game[k]
	for pair in pairs: doc.state.slots.append({"id": pair[0], "quantity": pair[1], "quality": 0})
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "extra items load")
	s.ledger = candidate

func _initialize() -> void: call_deferred("run_all")

func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	OS.low_processor_usage_mode_sleep_usec = 0
	test_progression_trusted_matches()
	test_progression_cost_flat()
	await test_readers_leave_ledger_alone()
	test_tick_and_domains_share()
	test_first_command_debris()
	test_canon_after_load()
	await test_split_shop_actions()
	await test_no_full_copies_and_aged_cost()
	print("Clear farm save size: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
